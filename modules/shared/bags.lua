--==========================================================================--
-- ElvUI_A-UI - Taschen: Kategorien & freie Plaetze (v1.10 - Layout zwischen Rucksack und Bank uebernehmen)
-- Erweitert ElvUIs Taschen: Gegenstaende werden in Abschnitte mit Ueberschrift gruppiert
-- (wie ArkInventory), freie Plaetze werden zu einem einzigen Platz mit Zaehler zusammengefasst.
-- Zuordnung ueber Gegenstandsklassen (sprachunabhaengig) plus eigene Kategorien und
-- Einzelzuordnung per Alt+Linksklick.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
-- Kompatibilitaet: neuere Clients (Forever, Retail) haben die Gegenstands-Funktionen nur noch in C_Item
local GetItemInfo        = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemCount       = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemSpell       = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local BC = E:NewModule('AUI_BagCategories', 'AceEvent-3.0', 'AceHook-3.0')
local AUI = E:GetModule('A-UI')

local IC = Enum and Enum.ItemClass or {}
local CLASS = {
    consumable = IC.Consumable or 0,
    container  = IC.Container or 1,
    weapon     = IC.Weapon or 2,
    gem        = IC.Gem or 3,
    armor      = IC.Armor or 4,
    reagent    = IC.Reagent or 5,
    tradegoods = IC.Tradegoods or 7,
    recipe     = IC.Recipe or 9,
    projectile = IC.Projectile or 6,
    quest      = IC.Questitem or 12,
    key        = IC.Key or 13,
}

-- Eingebaute Kategorien in Pruef-Reihenfolge (erste passende gewinnt)
local BUILTIN = { 'new', 'keys', 'junk', 'quest', 'camping', 'fishing', 'ammo', 'elixirs', 'potions', 'equipment', 'consumable', 'recipes', 'tradegoods', 'other' }
local BUILTIN_TITLES = {
    camping    = 'Camping',
    keys       = 'Keys',
    ammo       = 'Ammunition',
    recipes    = 'Recipes',
    fishing    = 'Fishing',
    elixirs    = 'Elixirs & Flasks',
    potions    = 'Potions',
    new        = 'New Items',
    junk       = 'Junk',
    quest      = 'Quest Items',
    equipment  = 'Equipment',
    consumable = 'Consumables',
    tradegoods = 'Trade Goods & Reagents',
    other      = 'Miscellaneous',
}

--==========================================================================--
-- EINSTELLUNGEN (E.db.AUI.bagcats)
--==========================================================================--
P.AUI = P.AUI or {}
P.AUI.bagcats = {
    enable      = true,
    scope       = { bags = true, bank = true, warband = false },   -- wo die Kategorien gelten
    collapseFree = true,       -- freie Plaetze zu einem Platz mit Zaehler zusammenfassen
    ammoHighlight = true,      -- Munition: gruener Rahmen im Koecher/Munitionsbeutel, oranger ausserhalb
    columns     = 10,          -- Breite der Tasche in Plaetzen (0 = wie in ElvUI eingestellt)
    slotSize    = 0,           -- Groesse der Plaetze in px (0 = wie in ElvUI)
    slotSpacing = -1,          -- Abstand zwischen Plaetzen (-1 = wie in ElvUI)
    headerSize  = 12,
    sectionGap  = 6,
    tradeSplit  = false,
    editShowEmpty = true,      -- Bearbeitungsmodus: leere Abschnitte zeigen
    -- Bank: eigenes Layout (Spalten, Breite, Anordnung). Nicht gesetzte Werte kommen vom Rucksack.
    bank        = { own = true, place = {}, order = {} },       -- Handwerkswaren & Reagenzien: zusammen (false) oder nach Beruf/Typ getrennt
    iconZoom    = 0.08,        -- Symbol-Zuschnitt (0 = voller Rand, 0.08 = ElvUI-Standard)
    layoutCols  = 1,           -- Anzahl der Abschnitt-Spalten im Fenster
    columnGap   = 10,          -- Abstand zwischen den Abschnitt-Spalten
    layoutButton = true,       -- Layout-Knopf im Taschenfenster
    freeOrder   = 0,           -- Position des Abschnitts "Frei"
    place       = {},          -- [Kategorie] = { col = n } (aus dem Layout-Editor)
    categories  = {            -- an/aus und Reihenfolge der eingebauten Kategorien
        new = { enable = true, order = 1 },
        keys = { enable = true, order = 12 },
        junk = { enable = true, order = 70 },
        quest = { enable = true, order = 10 },
        equipment = { enable = true, order = 20 },
        consumable = { enable = true, order = 30 },
        tradegoods = { enable = true, order = 40 },
        other = { enable = true, order = 60 },
        camping = { enable = true, order = 25 },
        ammo    = { enable = true, order = 27 },
        recipes = { enable = true, order = 41 },
        fishing = { enable = true, order = 26 },
        elixirs = { enable = true, order = 31 },
        potions = { enable = true, order = 32 },
    },
    custom      = {},          -- [key] = { name = '...', order = 50, items = { [itemID] = true } }
    customCount = 0,
    assign      = {},          -- [itemID] = Kategorie-Schluessel (Einzelzuordnung, hat Vorrang)
}

local function MergeDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == 'table' then
            if type(dst[k]) ~= 'table' then dst[k] = {} end
            MergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function DB()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.bagcats = E.db.AUI.bagcats or {}
    local db = E.db.AUI.bagcats
    MergeDefaults(db, P.AUI.bagcats)
    for _, c in pairs(db.custom) do c.items = c.items or {}; c.order = c.order or 50 end
    return db
end

-- Handwerkswaren getrennt nach Beruf/Typ: Schluessel "tg_<Unterklasse>", "tg_reagent", "tg_gem".
-- Namen kommen lokalisiert vom Client (Stoff, Leder, Kraeuter, Metall & Stein ...).
local TG_SUBS = { 5, 6, 7, 9, 8, 10, 12, 4, 1, 2, 3, 13, 0, 11 }   -- Reihenfolge im Fenster
local function TradeIndex(key)
    if key == 'tg_reagent' then return #TG_SUBS + 1 end
    if key == 'tg_gem' then return #TG_SUBS + 2 end
    local sub = tonumber(key:match('^tg_(%d+)$'))
    for i, v in ipairs(TG_SUBS) do if v == sub then return i end end
    return #TG_SUBS + 3
end

-- Unterklasse brauchbar? Veraltete ("OBSOLETE") oder namenlose Typen landen bei "Sonstige" (11)
local validSub = {}
local function SubValid(sub)
    if validSub[sub] ~= nil then return validSub[sub] end
    local GetSubInfo = (C_Item and C_Item.GetItemSubClassInfo) or GetItemSubClassInfo
    local name = sub and GetSubInfo and GetSubInfo(CLASS.tradegoods, sub)
    local ok = type(name) == 'string' and name ~= '' and not name:upper():find('OBSOLETE', 1, true)
        and not name:find('^%s*$')
    -- nur der Klassen-Name ohne eigenen Typ (z.B. "Handwerkswaren") ist ebenfalls nicht hilfreich
    local GetClassInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
    local cname = GetClassInfo and GetClassInfo(CLASS.tradegoods)
    if ok and cname and name == cname and sub ~= 0 then ok = false end
    validSub[sub] = ok and true or false
    return validSub[sub]
end

local function GemValid()
    local GetClassInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
    local n = GetClassInfo and GetClassInfo(CLASS.gem)
    return type(n) == 'string' and n ~= '' and not n:upper():find('OBSOLETE', 1, true)
end

local function TradeTitle(key)
    local GetSubInfo = (C_Item and C_Item.GetItemSubClassInfo) or GetItemSubClassInfo
    local GetClassInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
    if key == 'tg_reagent' then return (GetClassInfo and GetClassInfo(CLASS.reagent)) or L['Reagents'] end
    if key == 'tg_gem' then return (GetClassInfo and GetClassInfo(CLASS.gem)) or L['Gems'] end
    local sub = tonumber(key:match('^tg_(%d+)$'))
    local name = sub and GetSubInfo and GetSubInfo(CLASS.tradegoods, sub)
    if not name or name == '' then name = L['Trade Goods'] .. ' ' .. tostring(sub) end
    return name
end

local function CategoryTitle(key)
    if BUILTIN_TITLES[key] then return L[BUILTIN_TITLES[key]] end
    if key:match('^tg_') then return TradeTitle(key) end
    local c = DB().custom[key]
    return c and c.name or key
end

-- Layout-Kontext: 'bags' (Rucksack) oder 'bank' (eigenes Bank-Layout). Wird je Fenster gesetzt.
local CTX = 'bags'
local function BankLT() local db = DB(); return (CTX == 'bank') and db.bank or nil end
local function LGet(field)
    local bt = BankLT()
    if bt and bt[field] ~= nil then return bt[field] end
    return DB()[field]
end
local function LSet(field, v)
    local bt = BankLT()
    if bt then bt[field] = v else DB()[field] = v end
end
local function Place(key)
    local bt = BankLT()
    return (bt and bt.place[key]) or DB().place[key]
end
local function SetPlace(key, col, span)
    local bt = BankLT()
    local t = bt and bt.place or DB().place
    if not t[key] then
        local old = Place(key)
        t[key] = { col = old and old.col, span = old and old.span }
    end
    if col then t[key].col = col end
    if span then t[key].span = span end
end

local function CategoryOrder(key)
    local db = DB()
    local bt = BankLT()
    if bt and bt.order[key] then return bt.order[key] end
    if db.categories[key] then return db.categories[key].order or 50 end
    local c = db.custom[key]
    return c and c.order or 50
end

local function CategoryEnabled(key)
    local db = DB()
    if db.categories[key] then return db.categories[key].enable ~= false end
    return db.custom[key] ~= nil
end

local function CategoryColumn(key)
    local p = Place(key)
    return (p and p.col) or 1
end

local function CategorySpan(key)
    local p = Place(key)
    return (p and p.span) or 1
end

-- Unter-Kategorie anlegen (Reihenfolge direkt hinter "Handwerkswaren")
local function EnsureTradeCat(key)
    local db = DB()
    if not db.categories[key] then
        local base = (db.categories.tradegoods and db.categories.tradegoods.order) or 40
        db.categories[key] = { enable = true, order = base + TradeIndex(key) / 100 }
    end
    return key
end

local function EnsureAllTradeCats()
    for _, sub in ipairs(TG_SUBS) do if SubValid(sub) then EnsureTradeCat('tg_' .. sub) end end
    EnsureTradeCat('tg_reagent')
    if GemValid() then EnsureTradeCat('tg_gem') end
end

local function AllCategoryKeys()
    local keys = {}
    local split = LGet('tradeSplit')
    for _, k in ipairs(BUILTIN) do
        if not (split and k == 'tradegoods') then table.insert(keys, k) end
    end
    if split then
        EnsureAllTradeCats()
        for k in pairs(DB().categories) do
            local sub = tonumber(k:match('^tg_(%d+)$'))
            local ok = sub and SubValid(sub) or (k == 'tg_reagent') or (k == 'tg_gem' and GemValid())
            if k:match('^tg_') and ok then table.insert(keys, k) end
        end
    end
    for k in pairs(DB().custom) do table.insert(keys, k) end
    table.sort(keys, function(a, b)
        local oa, ob = CategoryOrder(a), CategoryOrder(b)
        if oa ~= ob then return oa < ob end
        return a < b
    end)
    return keys
end

--==========================================================================--
-- ZUORDNUNG EINES GEGENSTANDS
--==========================================================================--
local GetInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function SlotInfo(bagID, slotID)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bagID, slotID)
        if info then return info.itemID, info.quality, info.hyperlink, info.stackCount end
        return nil
    end
    if GetContainerItemInfo then
        local _, count, _, quality, _, _, link, _, _, id = GetContainerItemInfo(bagID, slotID)
        return id, quality, link, count
    end
end

local function IsNewItem(bagID, slotID)
    if not (bagID and slotID) then return false end
    return C_NewItems and C_NewItems.IsNewItem and C_NewItems.IsNewItem(bagID, slotID) or false
end

local function IsQuestItem(bagID, slotID, classID)
    if classID == CLASS.quest then return true end
    if not (bagID and slotID) then return false end
    if C_Container and C_Container.GetContainerItemQuestInfo then
        local q = C_Container.GetContainerItemQuestInfo(bagID, slotID)
        return q and (q.isQuestItem or q.questID) and true or false
    end
    if GetContainerItemQuestInfo then
        local isQuest, questID = GetContainerItemQuestInfo(bagID, slotID)
        return (isQuest or questID) and true or false
    end
    return false
end

-- Tooltip-Suche fuer Kategorien ohne eigene Gegenstandsklasse (Camping, Angel-Zubehoer).
-- Suchbegriffe: englisch fest + weitere Sprachen aus den Locales (durch ";" getrennt).
local scanTip
local tipCache = {}
local function TooltipText(itemID)
    if tipCache[itemID] ~= nil then return tipCache[itemID] end
    if not scanTip then scanTip = CreateFrame('GameTooltip', 'AUI_BagCatScanner', nil, 'GameTooltipTemplate') end
    scanTip:SetOwner(WorldFrame, 'ANCHOR_NONE')
    scanTip:ClearLines()
    scanTip:SetItemByID(itemID)
    local n = scanTip:NumLines() or 0
    if n < 2 then scanTip:Hide() return nil end   -- noch nicht geladen
    local parts = {}
    for i = 1, n do
        local fs = _G['AUI_BagCatScannerTextLeft' .. i]
        local t = fs and fs:GetText()
        if type(t) == 'string' then table.insert(parts, string.lower(t)) end
    end
    scanTip:Hide()
    local text = table.concat(parts, ' \n ')
    tipCache[itemID] = text
    return text
end

local function TooltipHas(itemID, english, key)
    local text = TooltipText(itemID)
    if not text then return false end
    for term in string.gmatch(english, '[^;]+') do
        if string.find(text, term, 1, true) then return true end
    end
    for term in string.gmatch(string.lower(L[key] or ''), '[^;]+') do
        if term ~= '' and string.find(text, term, 1, true) then return true end
    end
    return false
end

local WEAPON_FISHINGPOLE = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
local SUB_POTION, SUB_ELIXIR, SUB_FLASK = 1, 2, 3

local KEYRING_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER or -2

local function Categorize(bagID, slotID, itemID, quality)
    local db = DB()
    -- 1. Einzelzuordnung
    local a = db.assign[itemID]
    if a and CategoryEnabled(a) then return a end
    -- 2. eigene Kategorien
    for key, c in pairs(db.custom) do
        if c.items[itemID] then return key end
    end
    -- 3. eingebaute Regeln
    local _, _, _, _, _, classID, subclassID = GetInfoInstant(itemID)
    local cats = db.categories
    if cats.new.enable and IsNewItem(bagID, slotID) then return 'new' end
    -- Schluessel: alles im Schluesselbund sowie Gegenstaende der Klasse "Schluessel"
    if cats.keys.enable and (bagID == KEYRING_BAG or classID == CLASS.key) then return 'keys' end
    if cats.junk.enable and quality == 0 then return 'junk' end
    if cats.quest.enable and IsQuestItem(bagID, slotID, classID) then return 'quest' end
    -- Camping (Forever): Lagerfeuer-Sets und Camp-Objekte der Berufe
    if cats.camping.enable and TooltipHas(itemID, 'campfire;campsite;camp object', 'BAGCATS_CAMPING_MATCH') then return 'camping' end
    -- Angeln: Angelruten, Koeder und Angel-Zubehoer
    if cats.fishing.enable and ((classID == CLASS.weapon and subclassID == WEAPON_FISHINGPOLE)
        or ((classID == CLASS.consumable or classID == CLASS.tradegoods) and TooltipHas(itemID, 'fishing', 'BAGCATS_FISHING_MATCH'))) then
        return 'fishing'
    end
    if cats.ammo.enable and classID == CLASS.projectile then return 'ammo' end
    if cats.recipes.enable and classID == CLASS.recipe then return 'recipes' end
    if classID == CLASS.consumable then
        if cats.elixirs.enable and (subclassID == SUB_ELIXIR or subclassID == SUB_FLASK) then return 'elixirs' end
        if cats.potions.enable and subclassID == SUB_POTION then return 'potions' end
    end
    if cats.equipment.enable and (classID == CLASS.weapon or classID == CLASS.armor) then return 'equipment' end
    if cats.consumable.enable and classID == CLASS.consumable then return 'consumable' end
    if cats.tradegoods.enable and (classID == CLASS.tradegoods or classID == CLASS.reagent or classID == CLASS.gem) then
        if LGet('tradeSplit') then
            local key
            if classID == CLASS.reagent then key = 'tg_reagent'
            elseif classID == CLASS.gem then key = GemValid() and 'tg_gem' or 'tg_11'
            elseif SubValid(subclassID or 0) then key = 'tg_' .. tostring(subclassID or 0)
            else key = 'tg_11' end
            EnsureTradeCat(key)
            if CategoryEnabled(key) then return key end
            return 'other'
        end
        return 'tradegoods'
    end
    return 'other'
end

-- Fuer andere Module (z. B. Alts-Fenster): Kategorie eines gespeicherten Gegenstands ohne Taschenplatz.
-- ctx = 'bags' oder 'bank' (eigenes Bank-Layout), fromKeyring = lag im Schluesselbund.
-- Rueckgabe: Schluessel, Titel, Reihenfolge
function AUI.BagCategory(itemID, quality, ctx, fromKeyring)
    local old = CTX
    CTX = (ctx == 'bank') and 'bank' or 'bags'
    local key = 'other'
    if itemID then
        local ok, k = pcall(Categorize, fromKeyring and KEYRING_BAG or nil, nil, itemID, quality)
        if ok and k then key = k end
    end
    local okT, title = pcall(CategoryTitle, key)
    local order = CategoryOrder(key)
    CTX = old
    return key, okT and title or key, order
end

--==========================================================================--
-- LAYOUT: ElvUIs Plaetze nach dem ElvUI-Layout in Abschnitte umsortieren
--==========================================================================--
local B
local headers = {}       -- [frame] = { fontstrings }

local function FrameScope(f)
    -- Welcher Bereich ist dieses Fenster? Zuerst ueber ElvUIs Fenster selbst
    -- (Forever nutzt fuer die Bank teils hohe Taschen-IDs, die sonst als Kriegsmeute-Bank gelten wuerden)
    if B then
        if f == B.BagFrame then return 'bags' end
        if f == B.BankFrame then return 'bank' end
        if (B.WarbandFrame and f == B.WarbandFrame) or (B.AccountBankFrame and f == B.AccountBankFrame) then return 'warband' end
    end
    -- sonst anhand der Taschen-IDs
    local hasBag, hasWarband = false, false
    for _, id in ipairs(f.BagIDs or {}) do
        if id == 0 then hasBag = true end
        if id >= 13 then hasWarband = true end
    end
    if hasBag then return 'bags' end
    if hasWarband then return 'warband' end
    return 'bank'
end

local function GetHeader(f, index)
    headers[f] = headers[f] or {}
    local h = headers[f][index]
    if not h then
        h = f.holderFrame:CreateFontString(nil, 'OVERLAY')
        headers[f][index] = h
    end
    h:FontTemplate(nil, DB().headerSize, 'OUTLINE')
    return h
end

local function HideHeaders(f)
    if headers[f] then for _, h in ipairs(headers[f]) do h:Hide() end end
end

-- Taschenart: normale Taschen = 0, Spezialtaschen (Koecher, Munitionsbeutel, Berufstaschen,
-- Seelentaschen ...) liefern eine eigene Familie. Die Reagenzientasche (Retail) wird extra gefuehrt.
local REAGENT_BAG = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
local function BagFamily(bagID)
    if REAGENT_BAG and bagID == REAGENT_BAG then return 'reagent' end
    if bagID == KEYRING_BAG then return 'keyring' end
    local fam
    if C_Container and C_Container.GetContainerNumFreeSlots then
        local _, f = C_Container.GetContainerNumFreeSlots(bagID); fam = f
    elseif GetContainerNumFreeSlots then
        local _, f = GetContainerNumFreeSlots(bagID); fam = f
    end
    return fam or 0
end

-- Icon und Art (z.B. "Koecher") der angelegten Tasche, aus dem Client
local function BagItemInfo(bagID)
    if bagID == 0 or bagID == -1 then return nil end
    local toInv = (C_Container and C_Container.ContainerIDToInventoryID) or ContainerIDToInventoryID
    if not toInv then return nil end
    local ok, inv = pcall(toInv, bagID)
    if not ok or not inv then return nil end
    local itemID = GetInventoryItemID('player', inv)
    if not itemID then return nil end
    local _, _, subType, _, icon = GetInfoInstant(itemID)
    return icon, subType or GetItemInfo(itemID)
end

local function FreeSlotDecor(btn)
    if not btn.auiFreeIcon then
        btn.auiFreeIcon = btn:CreateTexture(nil, 'ARTWORK', nil, 7)
        btn.auiFreeIcon:SetPoint('TOPLEFT', btn, 'TOPLEFT', 3, -3)
        btn.auiFreeIcon:SetPoint('BOTTOMRIGHT', btn, 'BOTTOMRIGHT', -3, 3)
        btn.auiFreeIcon:SetAlpha(0.35)
        btn.auiFreeIcon:SetDesaturated(true)
        btn.auiFreeIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if not btn.auiFreeLabel then
        local layer = btn.auiFreeLayer
        btn.auiFreeLabel = (layer or btn):CreateFontString(nil, 'OVERLAY')
        btn.auiFreeLabel:FontTemplate(nil, 9, 'OUTLINE')
        btn.auiFreeLabel:SetPoint('TOP', btn, 'TOP', 0, -2)
        btn.auiFreeLabel:SetWidth(btn:GetWidth() + 6)
        btn.auiFreeLabel:SetWordWrap(false)
    end
    return btn.auiFreeIcon, btn.auiFreeLabel
end

local function ClearFreeDecor(btn)
    if btn.auiFreeText then btn.auiFreeText:Hide() end
    if btn.auiFreeIcon then btn.auiFreeIcon:Hide() end
    if btn.auiFreeLabel then btn.auiFreeLabel:Hide() end
end

local function FreeCountText(btn)
    if not btn.auiFreeText then
        local layer = CreateFrame('Frame', nil, btn)
        layer:SetAllPoints(btn)
        layer:SetFrameLevel(btn:GetFrameLevel() + 5)
        btn.auiFreeText = layer:CreateFontString(nil, 'OVERLAY')
        btn.auiFreeText:FontTemplate(nil, 14, 'OUTLINE')
        btn.auiFreeText:SetPoint('CENTER', btn, 'CENTER', 0, 0)
        btn.auiFreeLayer = layer
    end
    return btn.auiFreeText
end

-- Munition: liegt sie in einem Koecher bzw. Munitionsbeutel (Tempo-Bonus) oder in einer normalen Tasche?
local function IsAmmoBag(bagID)
    local fam = BagFamily(bagID)
    if type(fam) ~= 'number' or fam == 0 then return false end
    local band = (bit and bit.band) or (bit32 and bit32.band)
    if band then return band(fam, 3) ~= 0 end   -- 1 = Pfeile (Koecher), 2 = Kugeln (Munitionsbeutel)
    return fam == 1 or fam == 2 or fam == 3
end

local function SetAmmoBorder(btn, state)
    if not state then
        if btn.auiAmmoBorder then btn.auiAmmoBorder:Hide() end
        return
    end
    local b = btn.auiAmmoBorder
    if not b then
        b = CreateFrame('Frame', nil, btn, 'BackdropTemplate')
        b:SetAllPoints(btn)
        b:SetFrameLevel(btn:GetFrameLevel() + 4)
        b:SetBackdrop({ edgeFile = E.media and E.media.blankTex or [[Interface\Buttons\WHITE8X8]], edgeSize = (E.mult or 1) * 2 })
        btn.auiAmmoBorder = b
    end
    if state == 'quiver' then b:SetBackdropBorderColor(0.2, 0.9, 0.3, 1) else b:SetBackdropBorderColor(1, 0.55, 0.1, 1) end
    b:Show()
end

function BC:LayoutFrame(f)
    if not f or not f.Bags or not f.holderFrame then return end
    local db = DB()
    CTX = BC:CtxFor(f)
    if not db.enable or not db.scope[FrameScope(f)] then
        HideHeaders(f)
        if f.auiLayoutBtn then f.auiLayoutBtn:Hide() end
        return
    end
    if InCombatLockdown() then self.pending = true return end

    -- Platzgroesse und Spalten aus ElvUIs Layout uebernehmen
    local sample
    for _, bagID in ipairs(f.BagIDs) do
        local bag = f.Bags[bagID]
        if bag and bag[1] then sample = bag[1] break end
    end
    if not sample then return end
    local size = (db.slotSize and db.slotSize > 0) and db.slotSize or sample:GetWidth()
    local spacing = (db.slotSpacing and db.slotSpacing >= 0) and db.slotSpacing or ((E.db.bags and E.db.bags.bagButtonSpacing) or 2)
    -- eigene Platzgroesse auf alle Plaetze anwenden (Symbol, Zaehler usw. folgen der Groesse)
    if db.slotSize and db.slotSize > 0 then
        for _, bagID in ipairs(f.BagIDs) do
            local bag = f.Bags[bagID]
            if bag then
                for _, btn in pairs(bag) do
                    if type(btn) == 'table' and btn.SetSize then btn:SetSize(size, size) end
                end
            end
        end
    end
    -- Symbole zuschneiden: nur ElvUIs Rahmen, nicht zusaetzlich der eingebaute Rand des Symbols
    local zoom = db.iconZoom or 0.08
    for _, bagID in ipairs(f.BagIDs) do
        local bag = f.Bags[bagID]
        if bag then
            for _, btn in pairs(bag) do
                if type(btn) == 'table' and btn.GetObjectType then
                    local name = btn.GetName and btn:GetName()
                    local icon = btn.icon or btn.IconTexture or (name and _G[name .. 'IconTexture'])
                    -- Blizzards Platz-Rahmen (runder grauer Innenrahmen) ausblenden, ElvUIs Rahmen bleibt
                    local nt = btn.GetNormalTexture and btn:GetNormalTexture()
                    if nt then nt:SetAlpha(0) end
                    if btn.NormalTexture and btn.NormalTexture.SetAlpha then btn.NormalTexture:SetAlpha(0) end
                    -- Blizzards Qualitaetsrahmen (Interface\Common\WhiteIconFrame, runder Innenrahmen):
                    -- ElvUI faerbt bereits den eigenen Rahmen nach Qualitaet, daher ausblenden
                    local ib = btn.IconBorder
                    if ib and ib.SetAlpha then
                        ib:SetAlpha(0)
                        if not ib.auiHooked then
                            ib.auiHooked = true
                            hooksecurefunc(ib, 'SetAlpha', function(t, a) if a ~= 0 then t:SetAlpha(0) end end)
                        end
                    end
                    if not btn.auiNormalHooked and btn.SetNormalTexture then
                        btn.auiNormalHooked = true
                        local function hideNormal(b)
                            local t = b:GetNormalTexture()
                            if t then t:SetAlpha(0) end
                        end
                        hooksecurefunc(btn, 'SetNormalTexture', hideNormal)
                        if btn.SetNormalAtlas then hooksecurefunc(btn, 'SetNormalAtlas', hideNormal) end
                    end
                    if icon and icon.SetTexCoord then
                        icon:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
                        if icon.SetInside and not icon.auiInside then
                            icon:ClearAllPoints()
                            icon:SetInside(btn)
                            icon.auiInside = true
                        end
                    end
                end
            end
        end
    end

    local holderWidth = f.holderFrame:GetWidth()
    local cols = math.max(1, math.floor((holderWidth + spacing) / (size + spacing)))
    -- ElvUIs Spaltenzahl einmal merken, solange A-UI die Breite noch nicht veraendert hat
    if not f.auiResized then f.auiElvCols = cols end
    local nCols = math.max(1, math.min(6, LGet('layoutCols') or 1))
    local lcols = LGet('columns')
    local colGap = db.columnGap or 10
    local function ResizeTo(newW)
        local deltaW = newW - holderWidth
        if math.abs(deltaW) > 0.5 then
            f.holderFrame:SetWidth(newW)
            f:SetWidth((f:GetWidth() or 0) + deltaW)
        end
    end
    if nCols > 1 then
        -- mehrere Spalten: jede Spalte ist "Breite (Plaetze pro Zeile)" breit
        cols = (lcols and lcols > 0) and lcols or (f.auiElvCols or cols)
        ResizeTo(nCols * (cols * (size + spacing) - spacing) + (nCols - 1) * colGap)
        f.auiResized = true
    elseif (lcols and lcols > 0) or (db.slotSize or 0) > 0 or (db.slotSpacing or -1) >= 0 then
        if lcols and lcols > 0 then cols = lcols else cols = f.auiElvCols or cols end
        ResizeTo(cols * (size + spacing) - spacing)
        f.auiResized = true
    elseif f.auiResized and f.auiElvCols then
        -- zurueck auf ElvUIs Breite
        cols = f.auiElvCols
        ResizeTo(cols * (size + spacing) - spacing)
        f.auiResized = nil
    end
    local colW = cols * (size + spacing) - spacing

    -- Plaetze einsammeln und zuordnen
    local groups, empty = {}, {}
    for _, bagID in ipairs(f.BagIDs) do
        local bag = f.Bags[bagID]
        local numSlots = bag and bag.numSlots or (bag and #bag) or 0
        -- nur echte Plaetze zaehlen: ElvUI haelt in Forever auch Platz-Knoepfe fuer nicht gekaufte bzw.
        -- leere Bankfaecher vor (sonst z.B. "602 frei")
        local getSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
        local real = getSlots and getSlots(bagID)
        if type(real) == 'number' then
            if bag then
                for slotID = real + 1, (bag.numSlots or #bag) do
                    local b = bag[slotID]
                    if b then b:SetAlpha(0); b.auiCatHidden = true; b:Hide(); ClearFreeDecor(b) end
                end
            end
            numSlots = math.min(numSlots, real)
        end
        if bag then
            for slotID = 1, numSlots do
                local btn = bag[slotID]
                if btn and btn:IsShown() or (btn and btn.auiCatHidden) then
                    local itemID, quality, link = SlotInfo(bagID, slotID)
                    if itemID then
                        local key = Categorize(bagID, slotID, itemID, quality)
                        groups[key] = groups[key] or {}
                        local name, _, _, ilvl = GetItemInfo(link or itemID)
                        table.insert(groups[key], { btn = btn, q = quality or 0, ilvl = ilvl or 0, name = name or '', id = itemID, bag = bagID })
                    else
                        table.insert(empty, btn)
                        btn.auiEmptyBag = bagID
                        SetAmmoBorder(btn, nil)
                    end
                end
            end
        end
    end

    HideHeaders(f)
    local headerH = (db.headerSize or 12) + 4
    local hIndex = 0
    local colY = {}
    for c = 1, nCols do colY[c] = 0 end

    local function place(list, x, y, perRow)
        perRow = perRow or cols
        for i, e in ipairs(list) do
            local idx = i - 1
            local col, row = idx % perRow, math.floor(idx / perRow)
            e.btn:ClearAllPoints()
            e.btn:SetPoint('TOPLEFT', f.holderFrame, 'TOPLEFT', x + col * (size + spacing), -(y + row * (size + spacing)))
            e.btn:SetAlpha(1)
            e.btn.auiCatHidden = nil
            e.btn:Show()
        end
        return y + math.ceil(#list / perRow) * (size + spacing) - spacing
    end

    -- Freie Plaetze, getrennt nach Taschenart (normale Taschen, Koecher, Berufstaschen ...).
    -- Freie Schluesselbund-Plaetze stehen ebenfalls unter "Frei" (eigener Zaehler mit Schluessel-Symbol).
    local shownFree = {}
    local keysOn = db.categories.keys and db.categories.keys.enable
    local freeRow, keyFree = {}, {}
    if #empty > 0 then
        local fams, order = {}, {}
        for _, b in ipairs(empty) do
            local fam = BagFamily(b.auiEmptyBag or 0)
            if not fams[fam] then fams[fam] = { list = {}, bag = b.auiEmptyBag }; table.insert(order, fam) end
            table.insert(fams[fam].list, b)
        end
        table.sort(order, function(x, z)
            if x == 0 then return z ~= 0 end
            if z == 0 then return false end
            return tostring(x) < tostring(z)
        end)
        for _, fam in ipairs(order) do
            local grp = fams[fam]
            local row = freeRow
            if db.collapseFree then
                local first = grp.list[1]
                table.insert(row, { btn = first })
                shownFree[first] = true
                local txt = FreeCountText(first)
                txt:SetText(#grp.list)
                txt:Show()
                local icon, label = FreeSlotDecor(first)
                if fam == 'keyring' then
                    icon:SetTexture("Interface\\Icons\\INV_Misc_Key_14"); icon:Show()
                    label:SetText(KEYRING or L['Keyring']); label:Show()
                elseif fam ~= 0 then
                    local bagIcon, bagType = BagItemInfo(grp.bag)
                    icon:SetTexture(bagIcon); icon:SetShown(bagIcon ~= nil)
                    label:SetText(bagType or ''); label:Show()
                else
                    -- normale Taschen: ausgegrautes Rucksack-Symbol wie bei den Spezialtaschen
                    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08"); icon:Show()
                    label:SetText(L['Bags']); label:Show()
                end
                for i = 2, #grp.list do
                    local b = grp.list[i]
                    b:SetAlpha(0)
                    b.auiCatHidden = true
                    b:Hide()
                    ClearFreeDecor(b)
                end
            else
                for _, b in ipairs(grp.list) do
                    table.insert(row, { btn = b })
                    shownFree[b] = true
                    ClearFreeDecor(b)
                end
            end
        end
    end

    -- Abschnitte sammeln: { key, list, title }
    local sections = {}
    if #freeRow > 0 then
        table.insert(sections, { key = 'free', list = freeRow, title = L['Free'] })
    end
    for _, key in ipairs(AllCategoryKeys()) do
        local list = groups[key]
        if key == 'keys' and #keyFree > 0 then list = list or {} end
        if list and (#list > 0 or (key == 'keys' and #keyFree > 0)) then
            table.sort(list, function(a, b)
                if a.q ~= b.q then return a.q > b.q end
                if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
                if a.name ~= b.name then return a.name < b.name end
                return a.id < b.id
            end)
            -- Munition: Hinweis-Rahmen (gruen im Koecher, orange in normalen Taschen)
            local outside = 0
            for _, e in ipairs(list) do
                if key == 'ammo' and db.ammoHighlight then
                    local inQuiver = IsAmmoBag(e.bag)
                    if not inQuiver then outside = outside + 1 end
                    SetAmmoBorder(e.btn, inQuiver and 'quiver' or 'outside')
                else
                    SetAmmoBorder(e.btn, nil)
                end
            end
            local count = #list
            if key == 'keys' then for _, e in ipairs(keyFree) do table.insert(list, e) end end
            local extra = (key == 'ammo' and outside > 0) and ('  |cffff8c1a' .. string.format(L['%d outside the quiver'], outside) .. '|r') or ''
            table.insert(sections, { key = key, list = list, title = string.format('%s |cff888888(%d)|r', CategoryTitle(key), count) .. extra })
        end
    end

    -- Bearbeitungsmodus: auch leere Abschnitte zeigen, damit man sie platzieren kann
    local editing = BC.editFrame == f
    if editing and db.editShowEmpty then
        local have = {}
        for _, s in ipairs(sections) do have[s.key] = true end
        if not have.free then table.insert(sections, { key = 'free', list = {}, title = '|cff888888' .. L['Free'] .. ' (0)|r' }) end
        for _, key in ipairs(AllCategoryKeys()) do
            if not have[key] and CategoryEnabled(key) then
                table.insert(sections, { key = key, list = {}, title = '|cff888888' .. CategoryTitle(key) .. ' (0)|r' })
            end
        end
    end

    -- Spalte und Reihenfolge je Abschnitt (aus dem Bearbeitungsmodus bzw. "Position")
    for _, s in ipairs(sections) do
        s.col = math.min(nCols, CategoryColumn(s.key))
        s.span = math.max(1, math.min(nCols - s.col + 1, CategorySpan(s.key)))
        s.order = (s.key == 'free') and (LGet('freeOrder') or 0) or CategoryOrder(s.key)
    end
    table.sort(sections, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)

    -- Freies Raster: Abschnitte der Reihe nach in ihre Spalte(n) legen. Ein Abschnitt beginnt
    -- unter allem, was in seinen Spalten schon liegt, aber nie oberhalb des vorherigen Abschnitts.
    -- So stehen z.B. Traenke (Spalte 2) direkt neben Elixieren (Spalte 1).
    local prevTop = 0
    for _, s in ipairs(sections) do
        local x = (s.col - 1) * (colW + colGap)
        local w = s.span * colW + (s.span - 1) * colGap
        local perRow = math.max(1, math.floor((w + spacing) / (size + spacing)))
        local top = prevTop
        for c = s.col, s.col + s.span - 1 do if colY[c] > top then top = colY[c] end end
        hIndex = hIndex + 1
        local h = GetHeader(f, hIndex)
        h:ClearAllPoints()
        h:SetPoint('TOPLEFT', f.holderFrame, 'TOPLEFT', x + 2, -top)
        h:SetWidth(w - 2)
        h:SetJustifyH('LEFT')
        h:SetWordWrap(false)
        h:SetText(s.title)
        h:Show()
        s.x, s.y, s.w = x, top, w
        local y = top + headerH
        if #s.list > 0 then y = place(s.list, x, y, perRow) else y = y + 2 end
        s.bottom = y
        s.nextY = y + (db.sectionGap or 6) + spacing
        for c = s.col, s.col + s.span - 1 do colY[c] = s.nextY end
        prevTop = top
    end
    local y = 0
    for c = 1, nCols do if colY[c] > y then y = colY[c] end end

    -- Zaehler von Plaetzen entfernen, die inzwischen belegt sind
    for _, bagID in ipairs(f.BagIDs) do
        local bag = f.Bags[bagID]
        if bag then
            for _, btn in pairs(bag) do
                if type(btn) == 'table' and not shownFree[btn] then ClearFreeDecor(btn) end
            end
        end
    end

    -- Fensterhoehe an den neuen Inhalt anpassen
    local newH = math.max(y, size)
    local oldH = f.holderFrame:GetHeight() or newH
    local delta = newH - oldH
    if math.abs(delta) > 0.5 then
        f.holderFrame:SetHeight(newH)
        f:SetHeight((f:GetHeight() or 0) + delta)
    end
    BC:EnsureLayoutButton(f)
    BC:DecorateEditMode(f, sections, { sections = sections, nCols = nCols, colW = colW, colGap = colGap, cols = cols, headerH = headerH, height = newH })
end

function BC:LayoutAll()
    if not B then return end
    for _, f in ipairs({ B.BagFrame, B.BankFrame, B.WarbandFrame, B.AccountBankFrame }) do
        if f and f:IsShown() then self:LayoutFrame(f) end
    end
    CTX = 'bags'
end

--==========================================================================--
-- ALT+LINKSKLICK: Gegenstand einer Kategorie zuweisen
--==========================================================================--
local picker
local function ShowPicker(itemID, anchor)
    if not picker then
        picker = CreateFrame('Frame', 'AUI_BagCategoryPicker', E.UIParent, 'BackdropTemplate')
        if picker.SetTemplate then picker:SetTemplate('Transparent') end
        picker:SetFrameStrata('DIALOG')
        picker:EnableMouse(true)
        picker.title = picker:CreateFontString(nil, 'OVERLAY')
        picker.title:FontTemplate(nil, 12, 'OUTLINE')
        picker.title:SetPoint('TOPLEFT', 8, -8)
        picker.buttons = {}
        picker:SetScript('OnHide', function(self) self.itemID = nil end)
        tinsert(UISpecialFrames, 'AUI_BagCategoryPicker')
    end
    picker.itemID = itemID
    local name = GetItemInfo(itemID) or ('#' .. itemID)
    picker.title:SetText(L['Category for:'] .. ' ' .. name)
    local entries = { { key = false, text = L['Automatic (rules)'] } }
    for _, key in ipairs(AllCategoryKeys()) do
        if key ~= 'new' then table.insert(entries, { key = key, text = CategoryTitle(key) }) end
    end
    local width = math.max(160, picker.title:GetStringWidth() + 16)
    for i, e in ipairs(entries) do
        local b = picker.buttons[i]
        if not b then
            b = CreateFrame('Button', nil, picker)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, 'OVERLAY')
            b.text:FontTemplate(nil, 12, 'OUTLINE')
            b.text:SetPoint('LEFT', 6, 0)
            b.hl = b:CreateTexture(nil, 'HIGHLIGHT')
            b.hl:SetAllPoints(b)
            b.hl:SetColorTexture(1, 1, 1, 0.15)
            picker.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', picker, 'TOPLEFT', 4, -24 - (i - 1) * 18)
        b:SetPoint('RIGHT', picker, 'RIGHT', -4, 0)
        local current = DB().assign[itemID]
        local mark = ((e.key == false and not current) or (e.key and e.key == current)) and '|cff00ffd2> |r' or '   '
        b.text:SetText(mark .. e.text)
        b:SetScript('OnClick', function()
            DB().assign[itemID] = e.key or nil
            picker:Hide()
            BC:LayoutAll()
        end)
        b:Show()
        width = math.max(width, b.text:GetStringWidth() + 20)
    end
    for i = #entries + 1, #picker.buttons do picker.buttons[i]:Hide() end
    picker:SetSize(width, 30 + #entries * 18)
    picker:ClearAllPoints()
    picker:SetPoint('TOPLEFT', anchor, 'BOTTOMRIGHT', 4, 0)
    picker:Show()
end

local function HookSlot(btn, bagID, slotID)
    if btn.auiCatHooked then return end
    btn.auiCatHooked = true
    btn:HookScript('OnMouseDown', function(self, button)
        if button ~= 'LeftButton' or not IsAltKeyDown() then return end
        if not DB().enable then return end
        local bag = self.BagID or self.bagID or bagID
        local slot = self.SlotID or self.slotID or slotID
        local itemID = SlotInfo(bag, slot)
        if not itemID then return end
        -- Alt+Klick hebt den Gegenstand sonst auf: wieder loslassen
        C_Timer.After(0, function() if CursorHasItem and CursorHasItem() then ClearCursor() end end)
        ShowPicker(itemID, self)
    end)
end

local function HookFrameSlots(f)
    if not f or not f.Bags then return end
    for _, bagID in ipairs(f.BagIDs or {}) do
        local bag = f.Bags[bagID]
        if bag then
            for slotID, btn in pairs(bag) do
                if type(slotID) == 'number' and type(btn) == 'table' and btn.HookScript then HookSlot(btn, bagID, slotID) end
            end
        end
    end
end

--==========================================================================--
-- START
--==========================================================================--
function BC:Initialize()
    DB()
    if not DB().enable then return end
    if E.private and E.private.bags and E.private.bags.enable == false then return end   -- ElvUI-Taschen aus (z.B. Baganator)
    B = E:GetModule('Bags', true)
    if not B or not B.Layout then return end

    local queued = false
    local function Queue()
        if queued then return end
        queued = true
        C_Timer.After(0.05, function() queued = false; BC:LayoutAll() end)
    end

    -- Nach jedem ElvUI-Layout unsere Abschnitte setzen
    local shownHooked = {}
    local function HookShow(f)
        if f and not shownHooked[f] then
            shownHooked[f] = true
            f:HookScript('OnShow', function() HookFrameSlots(f); Queue() end)
        end
    end
    self:SecureHook(B, 'Layout', function(_, isBank)
        local f = isBank and B.BankFrame or B.BagFrame
        HookFrameSlots(f)
        HookShow(f)
        C_Timer.After(0, function() BC:LayoutFrame(f) end)
    end)
    pcall(self.RegisterEvent, self, 'BANKFRAME_OPENED', function()
        C_Timer.After(0.1, function() HookShow(B.BankFrame); HookFrameSlots(B.BankFrame); Queue() end)
    end)
    if B.UpdateAllSlots then self:SecureHook(B, 'UpdateAllSlots', function() Queue() end) end
    if B.UpdateSlot then self:SecureHook(B, 'UpdateSlot', function() Queue() end) end

    self:RegisterEvent('BAG_UPDATE_DELAYED', Queue)
    self:RegisterEvent('PLAYER_REGEN_ENABLED', function() if BC.pending then BC.pending = false; Queue() end end)
    pcall(self.RegisterEvent, self, 'ITEM_LOCK_CHANGED', Queue)
    pcall(self.RegisterEvent, self, 'BAG_NEW_ITEMS_UPDATED', Queue)
    pcall(self.RegisterEvent, self, 'GET_ITEM_INFO_RECEIVED', Queue)

    HookShow(B.BagFrame)
    HookShow(B.BankFrame)
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Taschen
--==========================================================================--
local function Refresh()
    BC:LayoutAll()
    if B and B.Layout and not InCombatLockdown() then
        if B.BagFrame and B.BagFrame:IsShown() then B:Layout() end
        if B.BankFrame and B.BankFrame:IsShown() then B:Layout(true) end
    end
end

--==========================================================================--
-- BEARBEITUNGSMODUS: Abschnitte direkt im Rucksack per Drag & Drop anordnen
-- (Ueberschrift greifen und in eine andere Spalte bzw. Position ziehen; Vorschau = echtes Fenster)
--==========================================================================--
local MAX_LAYOUT_COLS = 6

local function EditorKeys()
    local keys = { 'free' }
    for _, k in ipairs(AllCategoryKeys()) do
        if CategoryEnabled(k) then table.insert(keys, k) end
    end
    return keys
end

local function KeyOrder(k)
    if k == 'free' then return LGet('freeOrder') or 0 end
    return CategoryOrder(k)
end

local function SetKeyOrder(k, v)
    local db = DB()
    local bt = BankLT()
    if bt then
        if k == 'free' then bt.freeOrder = v else bt.order[k] = v end
        return
    end
    if k == 'free' then db.freeOrder = v
    elseif db.categories[k] then db.categories[k].order = v
    elseif db.custom[k] then db.custom[k].order = v end
end

local function KeyTitle(k)
    if k == 'free' then return L['Free'] end
    return CategoryTitle(k)
end

local function NumLayoutCols()
    return math.max(1, math.min(MAX_LAYOUT_COLS, LGet('layoutCols') or 1))
end

-- alle Abschnitte in globaler Reihenfolge
local function OrderedKeys()
    local keys = EditorKeys()
    table.sort(keys, function(a, b)
        local oa, ob = KeyOrder(a), KeyOrder(b)
        if oa ~= ob then return oa < ob end
        return a < b
    end)
    return keys
end

local function MoveKey(key, col, index, span)
    local db = DB()
    local keys = OrderedKeys()
    for i = #keys, 1, -1 do if keys[i] == key then table.remove(keys, i) end end
    index = math.max(1, math.min(#keys + 1, index))
    table.insert(keys, index, key)
    SetPlace(key, math.max(1, col), span)
    for i, k in ipairs(keys) do SetKeyOrder(k, i) end
    Refresh()
end

local function SkinButton(b)
    local S = E:GetModule('Skins', true)
    if S and S.HandleButton then pcall(S.HandleButton, S, b) end
end

local function MakeButton(parent, text, width, onClick)
    local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    b:SetSize(width, 20)
    b:SetText(text)
    b:SetScript('OnClick', onClick)
    SkinButton(b)
    return b
end

local function MakeLabel(parent, size)
    local t = parent:CreateFontString(nil, 'OVERLAY')
    t:FontTemplate(nil, size or 12, 'OUTLINE')
    return t
end

-- Layout eines Fensters (wirksame Werte) als Kopie lesen bzw. in ein anderes schreiben
local function SnapshotLayout(ctx)
    local old = CTX
    CTX = ctx
    local db = DB()
    local snap = {
        layoutCols = LGet('layoutCols'), columns = LGet('columns'), tradeSplit = LGet('tradeSplit'),
        freeOrder = LGet('freeOrder'), place = {}, order = {},
    }
    local keys = { 'free' }
    for k in pairs(db.categories) do keys[#keys + 1] = k end
    for k in pairs(db.custom) do keys[#keys + 1] = k end
    for _, k in ipairs(keys) do
        if k ~= 'free' then snap.order[k] = CategoryOrder(k) end
        local p = Place(k)
        if p then snap.place[k] = { col = p.col, span = p.span } end
    end
    CTX = old
    return snap
end

local function ApplyLayout(ctx, snap)
    local db = DB()
    if ctx == 'bank' then
        local b = db.bank
        b.own = true
        b.layoutCols, b.columns, b.tradeSplit, b.freeOrder = snap.layoutCols, snap.columns, snap.tradeSplit, snap.freeOrder
        b.place, b.order = snap.place, snap.order
    else
        db.layoutCols, db.columns, db.tradeSplit, db.freeOrder = snap.layoutCols, snap.columns, snap.tradeSplit, snap.freeOrder or 0
        db.place = snap.place
        for k, o in pairs(snap.order) do
            if db.categories[k] then db.categories[k].order = o
            elseif db.custom[k] then db.custom[k].order = o end
        end
    end
end

-- Werkzeugleiste neben dem Rucksack (nur im Bearbeitungsmodus)
local function EditBar(f)
    local bar = f.auiEditBar
    if bar then return bar end
    bar = CreateFrame('Frame', nil, f, 'BackdropTemplate')
    if bar.SetTemplate then bar:SetTemplate('Transparent') end
    bar:SetSize(200, 250)
    bar:SetFrameLevel(f:GetFrameLevel() + 20)
    bar:EnableMouse(true)

    bar.title = MakeLabel(bar, 13)
    bar.title:SetPoint('TOPLEFT', 8, -8)
    bar.title:SetText('|cff00ffd2A-UI|r ' .. L['Bag layout'])

    bar.hint = MakeLabel(bar, 11)
    bar.hint:SetPoint('TOPLEFT', 8, -28)
    bar.hint:SetWidth(184)
    bar.hint:SetJustifyH('LEFT')
    bar.hint:SetTextColor(0.8, 0.8, 0.8)
    bar.hint:SetText(L['Drag a section header into the desired column and position.'])

    local function Row(y, label, minus, plus)
        local t = MakeLabel(bar, 12)
        t:SetPoint('TOPLEFT', 8, y)
        t:SetText(label)
        local m = MakeButton(bar, '-', 22, minus)
        m:SetPoint('TOPLEFT', 8, y - 16)
        local v = MakeLabel(bar, 13)
        v:SetPoint('LEFT', m, 'RIGHT', 4, 0)
        v:SetWidth(40)
        v:SetJustifyH('CENTER')
        local p = MakeButton(bar, '+', 22, plus)
        p:SetPoint('LEFT', v, 'RIGHT', 4, 0)
        return v
    end
    bar.colText = Row(-72, L['Section columns'], function()
        CTX = BC:CtxFor(f); LSet('layoutCols', math.max(1, NumLayoutCols() - 1)); Refresh()
    end, function()
        CTX = BC:CtxFor(f); LSet('layoutCols', math.min(MAX_LAYOUT_COLS, NumLayoutCols() + 1)); Refresh()
    end)
    local function CurWidth()
        local db = DB()
        CTX = BC:CtxFor(f)
        local c = LGet('columns')
        return (c and c > 0) and c or (f.auiCols or 10)
    end
    bar.widthText = Row(-114, L['Slots per column'], function()
        local v = math.max(1, CurWidth() - 1); LSet('columns', v); Refresh()
    end, function()
        local v = math.min(24, CurWidth() + 1); LSet('columns', v); Refresh()
    end)

    -- Handwerkswaren getrennt nach Beruf/Typ
    local cb = CreateFrame('CheckButton', nil, bar, 'UICheckButtonTemplate')
    cb:SetSize(22, 22)
    cb:SetPoint('TOPLEFT', 6, -158)
    local S = E:GetModule('Skins', true)
    if S and S.HandleCheckBox then pcall(S.HandleCheckBox, S, cb) end
    cb.label = MakeLabel(bar, 11)
    cb.label:SetPoint('LEFT', cb, 'RIGHT', 4, 0)
    cb.label:SetWidth(160)
    cb.label:SetJustifyH('LEFT')
    cb.label:SetText(L['Trade goods by profession / type'])
    cb:SetScript('OnClick', function(self) CTX = BC:CtxFor(f); LSet('tradeSplit', self:GetChecked() and true or false); Refresh() end)
    bar.tradeSplit = cb

    -- leere Abschnitte zeigen (zum Einsortieren) oder fuer eine kompakte Vorschau ausblenden
    local ce = CreateFrame('CheckButton', nil, bar, 'UICheckButtonTemplate')
    ce:SetSize(22, 22)
    ce:SetPoint('TOPLEFT', 6, -182)
    if S and S.HandleCheckBox then pcall(S.HandleCheckBox, S, ce) end
    ce.label = MakeLabel(bar, 11)
    ce.label:SetPoint('LEFT', ce, 'RIGHT', 4, 0)
    ce.label:SetWidth(160)
    ce.label:SetJustifyH('LEFT')
    ce.label:SetText(L['Show empty sections'])
    ce:SetScript('OnClick', function(self) DB().editShowEmpty = self:GetChecked() and true or false; Refresh() end)
    bar.showEmpty = ce

    if B and f == B.BankFrame then
        local co = CreateFrame('CheckButton', nil, bar, 'UICheckButtonTemplate')
        co:SetSize(22, 22)
        co:SetPoint('TOPLEFT', 6, -206)
        if S and S.HandleCheckBox then pcall(S.HandleCheckBox, S, co) end
        co.label = MakeLabel(bar, 11)
        co.label:SetPoint('LEFT', co, 'RIGHT', 4, 0)
        co.label:SetWidth(160)
        co.label:SetJustifyH('LEFT')
        co.label:SetText(L['Own layout for the bank'])
        co:SetScript('OnClick', function(self) DB().bank.own = self:GetChecked() and true or false; Refresh() end)
        bar.bankOwn = co
    end

    -- Layout des anderen Fensters uebernehmen
    local isBank = B and f == B.BankFrame
    bar.copy = MakeButton(bar, isBank and L['Copy layout from bags'] or L['Copy layout from bank'], 184, function()
        if isBank then ApplyLayout('bank', SnapshotLayout('bags'))
        else
            local db = DB()
            -- ohne eigenes Bank-Layout ist die Bank ohnehin wie der Rucksack
            if db.bank.own then ApplyLayout('bags', SnapshotLayout('bank')) end
        end
        Refresh()
    end)
    bar.copy:SetPoint('TOPLEFT', 8, isBank and -234 or -210)
    bar:SetHeight(isBank and 298 or 274)

    bar.reset = MakeButton(bar, L['Reset'], 90, function()
        local db = DB()
        CTX = BC:CtxFor(f)
        if CTX == 'bank' then
            -- Bank: wieder wie der Rucksack
            wipe(db.bank.place); wipe(db.bank.order)
            db.bank.freeOrder, db.bank.layoutCols, db.bank.columns, db.bank.tradeSplit = nil, nil, nil, nil
            Refresh()
            return
        end
        wipe(db.place)
        db.freeOrder = 0
        for k, c in pairs(P.AUI.bagcats.categories) do
            if db.categories[k] then db.categories[k].order = c.order end
        end
        for k, c in pairs(db.categories) do
            if k:match('^tg_') then c.order = (db.categories.tradegoods.order or 40) + TradeIndex(k) / 100 end
        end
        for _, c in pairs(db.custom) do c.order = 50 end
        Refresh()
    end)
    bar.reset:SetPoint('BOTTOMLEFT', 8, 8)
    bar.done = MakeButton(bar, L['Done'], 80, function() BC:SetEditMode(false) end)
    bar.done:SetPoint('BOTTOMRIGHT', -8, 8)

    f.auiEditBar = bar
    return bar
end

-- Ziel (Spalte, Position in der Reihenfolge, Vorschau-Linie) fuer den Mauszeiger berechnen
local function DropTarget(f, key)
    local holder = f.holderFrame
    local info = f.auiEditInfo
    if not info then return 1, 1, 0, 0, 1 end
    local scale = holder:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    local off = (holder:GetTop() or 0) - cy          -- Abstand von oben im Inhalt
    local span = 1
    for _, s in ipairs(info.sections) do if s.key == key then span = s.span end end
    span = math.min(span, info.nCols)
    local col = math.floor((cx - (holder:GetLeft() or 0) + info.colGap / 2) / (info.colW + info.colGap)) + 1
    col = math.max(1, math.min(info.nCols - span + 1, col))
    -- einsortieren hinter allen Abschnitten, deren Ueberschrift oberhalb des Mauszeigers liegt
    local index, prevTop, colY = 1, 0, 0
    for _, s in ipairs(info.sections) do
        if s.key ~= key then
            if s.y < off - 4 then
                index = index + 1
                prevTop = s.y
                if s.col <= col + span - 1 and s.col + s.span - 1 >= col and s.nextY > colY then colY = s.nextY end
            end
        end
    end
    local predY = math.max(prevTop, colY)
    return col, index, (col - 1) * (info.colW + info.colGap), -predY, span
end

local ghost
local function Ghost()
    if ghost then return ghost end
    ghost = CreateFrame('Frame', nil, E.UIParent, 'BackdropTemplate')
    if ghost.SetTemplate then ghost:SetTemplate('Transparent') end
    ghost:SetFrameStrata('TOOLTIP')
    ghost:SetSize(160, 20)
    ghost.text = MakeLabel(ghost, 12)
    ghost.text:SetPoint('LEFT', 6, 0)
    ghost:Hide()
    return ghost
end

local function DropLine(f)
    if not f.auiDropLine then
        f.auiDropLine = f.holderFrame:CreateTexture(nil, 'OVERLAY', nil, 7)
        f.auiDropLine:SetColorTexture(0, 1, 0.82, 0.9)
        f.auiDropLine:SetHeight(2)
    end
    return f.auiDropLine
end

local function GetHandle(f, i)
    f.auiHandles = f.auiHandles or {}
    local h = f.auiHandles[i]
    if h then return h end
    h = CreateFrame('Button', nil, f.holderFrame, 'BackdropTemplate')
    h:SetBackdrop({ bgFile = E.media and E.media.blankTex or [[Interface\Buttons\WHITE8X8]], edgeFile = E.media and E.media.blankTex or [[Interface\Buttons\WHITE8X8]], edgeSize = E.mult or 1 })
    h:SetBackdropColor(0, 1, 0.82, 0.12)
    h:SetBackdropBorderColor(0, 1, 0.82, 0.6)
    h:EnableMouse(true)
    h:RegisterForDrag('LeftButton')
    local hl = h:CreateTexture(nil, 'HIGHLIGHT')
    hl:SetAllPoints(h)
    hl:SetColorTexture(0, 1, 0.82, 0.2)
    -- Griff am rechten Rand: ziehen = Abschnitt ueber mehrere Spalten verbreitern
    local grip = CreateFrame('Button', nil, h)
    grip:SetPoint('TOPRIGHT', 0, 0)
    grip:SetPoint('BOTTOMRIGHT', 0, 0)
    grip:SetWidth(16)
    grip.tex = grip:CreateTexture(nil, 'OVERLAY')
    grip.tex:SetAllPoints(grip)
    grip.tex:SetColorTexture(0, 1, 0.82, 0.35)
    grip.text = MakeLabel(grip, 12)
    grip.text:SetPoint('CENTER', 0, 0)
    grip.text:SetText('|cffffffff>|r')
    grip:SetScript('OnEnter', function(self)
        self.tex:SetColorTexture(0, 1, 0.82, 0.7)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(L['Drag to the right or left to stretch the section over several columns.'], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript('OnLeave', function(self) self.tex:SetColorTexture(0, 1, 0.82, 0.35); GameTooltip:Hide() end)
    local function SpanAtCursor()
        local inf = f.auiEditInfo
        local scale = f.holderFrame:GetEffectiveScale()
        local cx = GetCursorPosition() / scale
        local left = (f.holderFrame:GetLeft() or 0) + (h.col - 1) * (inf.colW + inf.colGap)
        local sp = math.floor((cx - left + inf.colGap / 2) / (inf.colW + inf.colGap)) + 1
        return math.max(1, math.min(inf.nCols - h.col + 1, sp))
    end
    grip:SetScript('OnMouseDown', function(self, button)
        if button ~= 'LeftButton' or not f.auiEditInfo then return end
        self.sizing = true
        self:SetScript('OnUpdate', function()
            local inf = f.auiEditInfo
            local sp = SpanAtCursor()
            h:SetWidth(sp * inf.colW + (sp - 1) * inf.colGap)
        end)
    end)
    grip:SetScript('OnMouseUp', function(self)
        if not self.sizing then return end
        self.sizing = nil
        self:SetScript('OnUpdate', nil)
        CTX = BC:CtxFor(f)
        SetPlace(h.key, h.col, SpanAtCursor())
        Refresh()
    end)
    h.grip = grip
    h:SetScript('OnDragStart', function(self)
        local g = Ghost()
        g.text:SetText(KeyTitle(self.key))
        g:SetWidth(math.max(120, g.text:GetStringWidth() + 16))
        g:Show()
        local line = DropLine(f)
        g:SetScript('OnUpdate', function(gf)
            local scale = gf:GetEffectiveScale()
            local x, y = GetCursorPosition()
            gf:ClearAllPoints()
            gf:SetPoint('BOTTOMLEFT', E.UIParent, 'BOTTOMLEFT', x / scale + 12, y / scale - 10)
            local _, _, lx, ly, sp = DropTarget(f, self.key)
            local inf = f.auiEditInfo
            line:ClearAllPoints()
            line:SetPoint('TOPLEFT', f.holderFrame, 'TOPLEFT', lx, ly)
            line:SetWidth(inf and (sp * inf.colW + (sp - 1) * inf.colGap) or 100)
            line:Show()
        end)
        self:SetAlpha(0.4)
    end)
    h:SetScript('OnDragStop', function(self)
        local g = Ghost()
        g:SetScript('OnUpdate', nil)
        g:Hide()
        if f.auiDropLine then f.auiDropLine:Hide() end
        self:SetAlpha(1)
        local col, index, _, _, span = DropTarget(f, self.key)
        CTX = BC:CtxFor(f)
        MoveKey(self.key, col, index, span)
    end)
    h:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(KeyTitle(self.key), 1, 1, 1)
        GameTooltip:AddLine(L['Drag into another column or position.'], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    h:SetScript('OnLeave', function() GameTooltip:Hide() end)
    f.auiHandles[i] = h
    return h
end

local function GetGuide(f, c)
    f.auiGuides = f.auiGuides or {}
    local g = f.auiGuides[c]
    if g then return g end
    g = f.holderFrame:CreateTexture(nil, 'BACKGROUND', nil, -7)
    g:SetColorTexture(0, 1, 0.82, 0.05)
    f.auiGuides[c] = g
    return g
end

-- Wird am Ende von LayoutFrame aufgerufen: Griffe, Spalten-Flaechen und Werkzeugleiste
function BC:DecorateEditMode(f, sections, info)
    f.auiEditInfo = info
    f.auiCols = info.cols
    local on = BC.editFrame == f
    for _, h in ipairs(f.auiHandles or {}) do h:Hide() end
    for _, g in ipairs(f.auiGuides or {}) do g:Hide() end
    if f.auiEditBar then f.auiEditBar:SetShown(on) end
    if not on then return end

    for c = 1, info.nCols do
        local g = GetGuide(f, c)
        g:ClearAllPoints()
        g:SetPoint('TOPLEFT', f.holderFrame, 'TOPLEFT', (c - 1) * (info.colW + info.colGap) - 2, 2)
        g:SetSize(info.colW + 4, info.height + 4)
        g:Show()
    end
    local level = f.holderFrame:GetFrameLevel() + 15
    for i, s in ipairs(sections) do
        local h = GetHandle(f, i)
        h.key, h.col = s.key, s.col
        h:ClearAllPoints()
        h:SetPoint('TOPLEFT', f.holderFrame, 'TOPLEFT', s.x, -s.y + 1)
        h:SetSize(s.w, info.headerH)
        h:SetFrameLevel(level)
        h:Show()
    end

    local bar = EditBar(f)
    bar.colText:SetText(info.nCols)
    if bar.tradeSplit then bar.tradeSplit:SetChecked(LGet('tradeSplit') and true or false) end
    if bar.bankOwn then bar.bankOwn:SetChecked(DB().bank.own and true or false) end
    bar.title:SetText('|cff00ffd2A-UI|r ' .. ((B and f == B.BankFrame) and L['Bank layout'] or L['Bag layout']))
    if bar.showEmpty then bar.showEmpty:SetChecked(DB().editShowEmpty and true or false) end
    -- hohe Vorschau: Fenster im Bildschirm halten
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    bar.widthText:SetText(info.cols)
    -- links neben den Rucksack, rechts falls links kein Platz ist
    bar:ClearAllPoints()
    if (f:GetLeft() or 0) > bar:GetWidth() + 10 then
        bar:SetPoint('TOPRIGHT', f, 'TOPLEFT', -4, 0)
    else
        bar:SetPoint('TOPLEFT', f, 'TOPRIGHT', 4, 0)
    end
    bar:Show()
end

-- Bank mit eigenem Layout -> 'bank', sonst 'bags'
function BC:CtxFor(f)
    if B and f and f == B.BankFrame and DB().bank.own then return 'bank' end
    return 'bags'
end

function BC:SetEditMode(on, f)
    f = f or (B and B.BagFrame)
    BC.editFrame = on and f or nil
    BC.editMode = BC.editFrame ~= nil
    if on and B and f == B.BagFrame and not f:IsShown() then
        if B.OpenBags then pcall(B.OpenBags, B) end
    end
    Refresh()
end

function BC:ToggleLayoutEditor(f)
    f = f or (B and B.BagFrame)
    BC:SetEditMode(BC.editFrame ~= f, f)
end

-- Knopf oben links im Taschenfenster
function BC:EnsureLayoutButton(f)
    if not DB().layoutButton or not B or (f ~= B.BagFrame and f ~= B.BankFrame) then
        if f.auiLayoutBtn then f.auiLayoutBtn:Hide() end
        return
    end
    local b = f.auiLayoutBtn
    if not b then
        b = CreateFrame('Button', nil, f)
        b:SetSize(18, 18)
        b:SetPoint('TOPLEFT', f, 'TOPLEFT', 6, -6)
        b.icon = b:CreateTexture(nil, 'ARTWORK')
        b.icon:SetAllPoints(b)
        b.icon:SetTexture('Interface\\Icons\\INV_Misc_Gear_01')
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local hl = b:CreateTexture(nil, 'HIGHLIGHT')
        hl:SetAllPoints(b)
        hl:SetColorTexture(1, 1, 1, 0.25)
        b:SetScript('OnClick', function() BC:ToggleLayoutEditor(f) end)
        b:SetScript('OnEnter', function(self)
            GameTooltip:SetOwner(self, 'ANCHOR_TOPLEFT')
            GameTooltip:AddLine('A-UI: ' .. L['Bag layout'], 1, 1, 1)
            GameTooltip:AddLine(L['Click to switch the bag into edit mode and arrange the sections via drag & drop.'], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript('OnLeave', function() GameTooltip:Hide() end)
        f:HookScript('OnHide', function() if BC.editFrame == f then BC.editFrame = nil; BC.editMode = false end end)
        f.auiLayoutBtn = b
    end
    b:SetFrameLevel(f:GetFrameLevel() + 10)
    local on = BC.editFrame == f
    b.icon:SetVertexColor(on and 0 or 1, 1, on and 0.82 or 1)
    b:Show()
end

local function ItemIDFromInput(text)
    if not text or text == '' then return nil end
    local id = tonumber(text) or tonumber(string.match(text, 'item:(%d+)'))
    if id then return id end
    local _, link = GetItemInfo(text)
    return link and tonumber(string.match(link, 'item:(%d+)'))
end

local function ItemLabel(id)
    local name = GetItemInfo(id)
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    return (icon and ('|T' .. icon .. ':14:14|t ') or '') .. (name or ('#' .. id))
end

function BC:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end
    local function Off() return not DB().enable end

    local cats = {
        order = 20, type = 'group', name = L['Categories'], guiInline = true, disabled = Off,
        args = {
            info = { order = 0, type = 'description', width = 'full', name = L['BAGCATS_ORDER_INFO'] .. '\n' },
        },
    }
    for i, key in ipairs(BUILTIN) do
        cats.args[key] = {
            order = i, type = 'group', name = L[BUILTIN_TITLES[key]], guiInline = true,
            args = {
                enable = {
                    order = 1, type = 'toggle', name = L['Enable'], disabled = function() return Off() or key == 'other' end,
                    get = function() return DB().categories[key].enable end,
                    set = function(_, v) DB().categories[key].enable = v; Refresh() end,
                },
                order = {
                    order = 2, type = 'range', name = L['Position'], min = 1, max = 99, step = 1,
                    get = function() return DB().categories[key].order end,
                    set = function(_, v) DB().categories[key].order = v; Refresh() end,
                },
            },
        }
    end

    local custom = {
        order = 30, type = 'group', name = L['Own categories'], guiInline = true, disabled = Off,
        args = {
            new = {
                order = 1, type = 'input', name = L['New category'], width = 'double',
                get = function() return '' end,
                set = function(_, v)
                    if not v or v == '' then return end
                    local db = DB()
                    db.customCount = (db.customCount or 0) + 1
                    db.custom['custom' .. db.customCount] = { name = v, order = 50, items = {} }
                    BC:InsertOptions(); Refresh()
                end,
            },
        },
    }
    local i = 10
    for key, c in pairs(DB().custom) do
        i = i + 1
        custom.args[key] = {
            order = i, type = 'group', name = c.name, guiInline = true,
            args = {
                name = {
                    order = 1, type = 'input', name = L['Name'],
                    get = function() return DB().custom[key].name end,
                    set = function(_, v) if v and v ~= '' then DB().custom[key].name = v; BC:InsertOptions(); Refresh() end end,
                },
                order = {
                    order = 2, type = 'range', name = L['Position'], min = 1, max = 99, step = 1,
                    get = function() return DB().custom[key].order end,
                    set = function(_, v) DB().custom[key].order = v; Refresh() end,
                },
                add = {
                    order = 3, type = 'input', name = L['Add item (ID, name or Shift-click link)'], width = 'double',
                    get = function() return '' end,
                    set = function(_, v)
                        local id = ItemIDFromInput(v)
                        if id then DB().custom[key].items[id] = true; Refresh()
                        else print('|cff00ffd2A-UI:|r ' .. L['Item not found:'] .. ' ' .. tostring(v)) end
                    end,
                },
                remove = {
                    order = 4, type = 'select', name = L['Remove item'], width = 'double',
                    values = function()
                        local t = {}
                        for id in pairs(DB().custom[key].items) do t[id] = ItemLabel(id) end
                        return t
                    end,
                    get = function() return nil end,
                    set = function(_, id) DB().custom[key].items[id] = nil; Refresh() end,
                },
                delete = {
                    order = 5, type = 'execute', name = L['Delete category'], confirm = true,
                    confirmText = L['Really delete this category?'],
                    func = function()
                        DB().custom[key] = nil
                        for id, k in pairs(DB().assign) do if k == key then DB().assign[id] = nil end end
                        BC:InsertOptions(); Refresh()
                    end,
                },
            },
        }
    end

    E.Options.args.AUI.args.bagcats = {
        order = 8, type = 'group', name = L['Bags'],
        args = {
            intro = { order = 1, type = 'description', width = 'full', name = L['BAGCATS_INTRO'] .. '\n' },
            enable = {
                order = 2, type = 'toggle', name = L['Enable'], desc = L['Requires a UI reload.'],
                get = function() return DB().enable end,
                set = function(_, v) DB().enable = v; E:StaticPopup_Show('CONFIG_RL') end,
            },
            scope = {
                order = 3, type = 'multiselect', name = L['Use for'], disabled = Off,
                values = function()
                    local t = { bags = L['Bags'], bank = L['Bank'] }
                    if WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then t.warband = L['Warband bank'] end
                    return t
                end,
                get = function(_, k) return DB().scope[k] end,
                set = function(_, k, v) DB().scope[k] = v; Refresh() end,
            },
            ammoHighlight = {
                order = 3.95, type = 'toggle', name = L['Highlight ammunition'], disabled = Off,
                desc = L['Green border: in a quiver or ammo pouch (speed bonus). Orange border: in a normal bag - move it into the quiver.'],
                get = function() return DB().ammoHighlight end,
                set = function(_, v) DB().ammoHighlight = v; Refresh() end,
            },
            slotSize = {
                order = 3.91, type = 'range', name = L['Slot size'], min = 0, max = 60, step = 1, disabled = Off,
                desc = L['0 = as set in ElvUI.'],
                get = function() return DB().slotSize or 0 end,
                set = function(_, v) DB().slotSize = v; Refresh() end,
            },
            slotSpacing = {
                order = 3.92, type = 'range', name = L['Slot spacing'], min = -1, max = 20, step = 1, disabled = Off,
                desc = L['-1 = as set in ElvUI.'],
                get = function() return DB().slotSpacing or -1 end,
                set = function(_, v) DB().slotSpacing = v; Refresh() end,
            },
            columns = {
                order = 3.9, type = 'range', name = L['Width (slots per row)'], min = 0, max = 24, step = 1, disabled = Off,
                desc = L['0 = as set in ElvUI.'],
                get = function() return DB().columns end,
                set = function(_, v) DB().columns = v; Refresh() end,
            },
            layoutCols = {
                order = 3.93, type = 'range', name = L['Section columns'], min = 1, max = 6, step = 1, disabled = Off,
                desc = L['Number of columns the sections are arranged in. Each column is "Width (slots per row)" wide.'],
                get = function() return DB().layoutCols or 1 end,
                set = function(_, v) DB().layoutCols = v; Refresh() end,
            },
            columnGap = {
                order = 3.94, type = 'range', name = L['Gap between columns'], min = 0, max = 40, step = 1, disabled = Off,
                get = function() return DB().columnGap or 10 end,
                set = function(_, v) DB().columnGap = v; Refresh() end,
            },
            layoutButton = {
                order = 3.96, type = 'toggle', name = L['Layout button in the bag'], disabled = Off,
                desc = L['Arrange the sections in columns via drag & drop.'],
                get = function() return DB().layoutButton end,
                set = function(_, v) DB().layoutButton = v; Refresh() end,
            },
            layoutEditor = {
                order = 3.97, type = 'execute', name = L['Bag layout'], disabled = Off,
                func = function() BC:ToggleLayoutEditor() end,
            },
            iconZoom = {
                order = 3.925, type = 'range', name = L['Icon zoom'], min = 0, max = 0.2, step = 0.01, isPercent = true, disabled = Off,
                desc = L['Crops the built-in edge of the item icons so only the ElvUI border remains.'],
                get = function() return DB().iconZoom or 0.08 end,
                set = function(_, v) DB().iconZoom = v; Refresh() end,
            },
            tradeSplit = {
                order = 3.98, type = 'select', name = L['Trade goods & reagents'], disabled = Off,
                desc = L['Combined in one section, or one section per profession/type (cloth, leather, herbs, metal & stone ...).'],
                values = function() return { combined = L['Combined'], split = L['By profession / type'] } end,
                get = function() return DB().tradeSplit and 'split' or 'combined' end,
                set = function(_, v) DB().tradeSplit = (v == 'split'); Refresh() end,
            },
            collapseFree = {
                order = 4, type = 'toggle', name = L['Combine free slots'], disabled = Off,
                desc = L['Shows only one empty slot with the number of free slots.'],
                get = function() return DB().collapseFree end,
                set = function(_, v) DB().collapseFree = v; Refresh() end,
            },
            headerSize = {
                order = 5, type = 'range', name = L['Header font size'], min = 8, max = 20, step = 1, disabled = Off,
                get = function() return DB().headerSize end,
                set = function(_, v) DB().headerSize = v; Refresh() end,
            },
            sectionGap = {
                order = 6, type = 'range', name = L['Gap between sections'], min = 0, max = 30, step = 1, disabled = Off,
                get = function() return DB().sectionGap end,
                set = function(_, v) DB().sectionGap = v; Refresh() end,
            },
            assignInfo = { order = 7, type = 'description', width = 'full', name = '\n' .. L['BAGCATS_ASSIGN_INFO'] .. '\n' },
            categories = cats,
            custom = custom,
        },
    }
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
end

do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiBagCatsOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            BC:InsertOptions()
        end
        AUI.auiBagCatsOptionsHooked = true
    end
end

-- /auislot: listet die Texturen des Platzes unter der Maus (zur Fehlersuche bei Rahmen)
SLASH_AUISLOT1 = '/auislot'
SlashCmdList.AUISLOT = function()
    local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
    local btn = foci and foci[1]
    if not btn then print('|cff00ffd2A-UI:|r Maus ueber einen Taschenplatz halten.') return end
    print('|cff00ffd2A-UI:|r ' .. tostring(btn:GetName() or btn:GetObjectType()))
    for _, r in ipairs({ btn:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == 'Texture' and r:IsShown() and r:GetAlpha() > 0 then
            local key
            for k, v in pairs(btn) do if v == r then key = k break end end
            print(string.format('  %s  tex=%s atlas=%s layer=%s', tostring(key or r:GetName() or '?'),
                tostring(r:GetTexture()), tostring(r.GetAtlas and r:GetAtlas()), tostring(r:GetDrawLayer())))
        end
    end
end

E:RegisterModule(BC:GetName())
