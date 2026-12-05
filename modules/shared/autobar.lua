--==========================================================================--
-- ElvUI_A-UI - AutoBar (v1.6 - Buff-Food-Erkennung)
-- Leisten, die sich automatisch mit Verbrauchsguetern aus den Taschen fuellen.
-- Kategorien: Essen & Trinken (normal), Essen & Trinken (Buff-Food), Traenke, Elixiere & Flaschen,
-- plus eigene Kategorien mit frei gewaehlten Gegenstaenden.
-- Kompatibel mit Retail, TBC Anniversary und Classic Era.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
-- Kompatibilitaet: neuere Clients (Forever, Retail) haben die Gegenstands-Funktionen nur noch in C_Item
local GetItemInfo        = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemCount       = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemSpell       = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local AB = E:NewModule('AUI_AutoBar', 'AceEvent-3.0')

local LCG = (E.Libs and E.Libs.CustomGlow) or (LibStub and LibStub('LibCustomGlow-1.0', true))

local TEX_PATH = [[Interface\AddOns\ElvUI_A-UI\media\Textures\]]
local TEX = {
    IconMask   = TEX_PATH .. 'IconMask.tga',
    IconBorder = TEX_PATH .. 'IconBorder_NoOutline.tga',
}

-- Gegenstandsklasse "Verbrauchbar" und ihre Unterklassen (in allen Clients gleich nummeriert)
local CLASS_CONSUMABLE = (Enum and Enum.ItemClass and Enum.ItemClass.Consumable) or 0
local SUB_POTION, SUB_ELIXIR, SUB_FLASK, SUB_FOOD, SUB_BANDAGE = 1, 2, 3, 5, 7

-- Eingebaute Kategorien
local BUILTIN = { 'food', 'drink', 'buffFood', 'potions', 'bandages', 'flasks', 'weapon', 'camping', 'recipes', 'openable' }
local BUILTIN_TITLES = {
    food     = 'Food',
    drink    = 'Drink',
    buffFood = 'Food & Drink (Buff Food)',
    potions  = 'Potions',
    bandages = 'Bandages',
    flasks   = 'Elixirs & Flasks',
    weapon   = 'Weapon enhancements',
    camping  = 'Camping',
    recipes  = 'Learnable recipes',
    openable = 'Containers & clams',
}

--==========================================================================--
-- EINSTELLUNGEN (E.db.AUI.autobar)
--==========================================================================--
local function BarDefaults(t)
    local d = {
        enable     = true,
        mode       = 'all',     -- all = alle passenden Gegenstaende, best = nur der beste
        maxButtons = 8,
        size       = 32,
        spacing    = 3,
        perRow     = 12,
        growth     = 'RIGHT',
        showCount  = true,
        flyoutDir  = 'UP',      -- Ausklapp-Modus: Richtung des Menues
        mouseover  = false,     -- nur bei Mausberuehrung sichtbar
        mouseoverAlpha = 0,     -- Deckkraft, wenn die Maus nicht drueber ist
        backdrop   = false,     -- Hintergrund wie bei ElvUI-Aktionsleisten
        transparent = true,
        border     = true,
        backdropSpacing = 2,
        hidden     = {},        -- [itemID] = true
        attachTo   = '',        -- an eine andere AutoBar-Leiste heften ('' = frei, eigener Mover)
        attachSide = 'RIGHT',   -- Seite der Zielleiste: RIGHT, LEFT, TOP, BOTTOM
        attachGap  = 3,
    }
    for k, v in pairs(t or {}) do d[k] = v end
    return d
end

P.AUI = P.AUI or {}
P.AUI.autobar = {
    enable = true,
    style  = 'aui',             -- blizzard, elvui, aui
    bars = {
        food     = BarDefaults(),
        drink    = BarDefaults(),
        buffFood = BarDefaults(),
        potions  = BarDefaults(),
        bandages = BarDefaults(),
        flasks   = BarDefaults(),
        weapon   = BarDefaults(),
        camping  = BarDefaults(),
        recipes  = BarDefaults(),
        openable = BarDefaults(),
    },
    combined = false,           -- true = eine Kombi-Leiste: je Kategorie ein Knopf zum Ausklappen
    combo = BarDefaults({ mode = 'flyout', size = 36, spacing = 4, growth = 'RIGHT', flyoutDir = 'UP' }),
    custom = {},                -- [key] = { name = '...', items = { [itemID] = true }, bar = BarDefaults() }
    customCount = 0,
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
    E.db.AUI.autobar = E.db.AUI.autobar or {}
    local db = E.db.AUI.autobar
    MergeDefaults(db, P.AUI.autobar)
    for _, c in pairs(db.custom) do
        c.items = c.items or {}
        c.bar = c.bar or {}
        MergeDefaults(c.bar, BarDefaults())
    end
    return db
end

-- Leisten-Einstellungen einer Kategorie (eingebaut oder eigene)
local function BarDB(key)
    local db = DB()
    if db.bars[key] then return db.bars[key] end
    local c = db.custom[key]
    return c and c.bar
end

-- Wirksame Einstellungen: in der Kombi-Leiste gelten Groesse, Abstand, Ausklappen, Sichtbarkeit und
-- Hintergrund der Kombi-Leiste; Aktiv, ausgeblendete Gegenstaende und "zuletzt benutzt" je Kategorie
local COMBO_KEYS = { mode = true, size = true, spacing = true, flyoutDir = true, showCount = true,
                     mouseover = true, mouseoverAlpha = true, backdrop = true, transparent = true,
                     border = true, backdropSpacing = true }
local proxies = {}
local function EffDB(key)
    local cat = BarDB(key)
    local db = DB()
    if not (cat and db.combined) then return cat end
    local p = proxies[key]
    if not p or p.cat ~= cat then
        p = setmetatable({}, {
            __index = function(_, k)
                if k == 'mode' then return 'flyout' end
                if COMBO_KEYS[k] then return DB().combo[k] end
                return cat[k]
            end,
            __newindex = function(_, k, v) cat[k] = v end,
        })
        rawset(p, 'cat', cat)
        proxies[key] = p
    end
    return p
end

local function CategoryTitle(key)
    if BUILTIN_TITLES[key] then return L[BUILTIN_TITLES[key]] end
    local c = DB().custom[key]
    return c and c.name or key
end

local function AllCategories()
    local list = {}
    for _, k in ipairs(BUILTIN) do table.insert(list, k) end
    local customs = {}
    for k in pairs(DB().custom) do table.insert(customs, k) end
    table.sort(customs)
    for _, k in ipairs(customs) do table.insert(list, k) end
    return list
end

--==========================================================================--
-- GEGENSTAENDE: Info, Buff-Food-Erkennung, Taschen
--==========================================================================--
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local IsUsableItem = (C_Item and C_Item.IsUsableItem) or IsUsableItem
local GetItemCooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown

local function ItemLevelAndReq(itemID)
    local _, _, _, ilvl, minLevel = GetItemInfo(itemID)
    return ilvl or 0, minLevel or 0
end

-- Buff-Food ("Satt"/"Well Fed") per Tooltip erkennen. Begriffe: Name des Satt-Buffs aus dem Client
-- plus Suchbegriffe aus den Locales. Ergebnis wird gespeichert, sobald der Tooltip geladen ist.
local scanner
local buffFoodCache = {}
local wellFedTerms

local function WellFedTerms()
    if wellFedTerms then return wellFedTerms end
    wellFedTerms = { 'well fed' }
    local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(19705)) or (GetSpellInfo and GetSpellInfo(19705))
    if name and name ~= '' then table.insert(wellFedTerms, string.lower(name)) end
    for frag in string.gmatch(string.lower(L['AUTOBAR_BUFFFOOD_MATCH'] or ''), '[^;]+') do
        if frag ~= '' then table.insert(wellFedTerms, frag) end
    end
    return wellFedTerms
end

-- Werte-Buff im "Benutzen:"-Text (z.B. "erhoeht Eure Ausdauer", "gain 20 Stamina"), auch ohne "Satt"
local STAT_TERMS_EN = 'increase;increasing;gain ;improve;boost;stamina;strength;agility;intellect;spirit;spell damage;spell power;healing;attack power;hit rating;crit;mana per 5;mp5;resistance;armor'
local STAT_TERMS_DE = 'erhöht;erhoeht;steigert;verbessert;erhaltet;ausdauer;stärke;beweglichkeit;intelligenz;willenskraft;zauberschaden;zaubermacht;heilung;angriffskraft;trefferwertung;kritische;mana alle 5;widerstand;rüstung'
local statTerms
local function StatTerms()
    if statTerms then return statTerms end
    statTerms = {}
    for _, list in ipairs({ STAT_TERMS_EN, STAT_TERMS_DE, string.lower(L['AUTOBAR_BUFFFOOD_STATS'] or '') }) do
        for frag in string.gmatch(list, '[^;]+') do if frag ~= '' then statTerms[#statTerms + 1] = frag end end
    end
    return statTerms
end

local buffFoodTries = {}
local buffFoodRetryQueued = false
local function RetryBuffFoodLater()
    if buffFoodRetryQueued then return end
    buffFoodRetryQueued = true
    C_Timer.After(1.5, function()
        buffFoodRetryQueued = false
        if AB.Rebuild and not InCombatLockdown() then AB:Rebuild() end
    end)
end

local function IsBuffFood(itemID)
    local cached = buffFoodCache[itemID]
    if cached ~= nil then return cached end
    if not scanner then
        scanner = CreateFrame('GameTooltip', 'AUI_AutoBarScanner', nil, 'GameTooltipTemplate')
    end
    scanner:SetOwner(WorldFrame, 'ANCHOR_NONE')
    scanner:ClearLines()
    scanner:SetItemByID(itemID)
    local lines = scanner:NumLines() or 0
    local usePrefix = string.lower(ITEM_SPELL_TRIGGER_ONUSE or 'Use:')
    local found, useText = false, nil
    for i = 2, lines do
        local fs = _G['AUI_AutoBarScannerTextLeft' .. i]
        local text = fs and fs:GetText()
        if type(text) == 'string' then
            text = string.lower(text)
            for _, term in ipairs(WellFedTerms()) do
                if string.find(text, term, 1, true) then found = true break end
            end
            if string.find(text, usePrefix, 1, true) then useText = (useText or '') .. ' ' .. text end
        end
        if found then break end
    end
    scanner:Hide()
    -- Kein "Satt": den "Benutzen:"-Text auf Werte-Buffs pruefen
    if not found and useText then
        for _, term in ipairs(StatTerms()) do
            if string.find(useText, term, 1, true) then found = true break end
        end
    end
    -- Der "Benutzen:"-Text (Zauberbeschreibung) laedt oft erst verzoegert. Ohne ihn nichts merken
    -- und spaeter erneut pruefen, sonst landet Buff-Food dauerhaft beim normalen Essen.
    if not found and not useText then
        buffFoodTries[itemID] = (buffFoodTries[itemID] or 0) + 1
        if buffFoodTries[itemID] <= 5 then
            RetryBuffFoodLater()
            return false
        end
    end
    buffFoodCache[itemID] = found
    return found
end

-- Benutzungs-Zauber eines Gegenstands (z.B. "Essen", "Trinken", "Erste Hilfe")
local GetItemSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local function SpellNameByID(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end
local NAME_DRINK, NAME_FOOD, NAME_FIRSTAID
local function UseSpellNames()
    if not NAME_DRINK then
        NAME_DRINK = SpellNameByID(430)       -- "Trinken"
        NAME_FOOD = SpellNameByID(433)        -- "Essen"
        NAME_FIRSTAID = SpellNameByID(746)    -- "Erste Hilfe" (Verbaende)
    end
end

-- Essen oder Trinken? Ueber den Benutzungs-Zauber des Gegenstands (sprachunabhaengig)
local drinkCache = {}
local function IsDrink(itemID)
    if drinkCache[itemID] ~= nil then return drinkCache[itemID] end
    UseSpellNames()
    local spellName = GetItemSpell and GetItemSpell(itemID)
    if not spellName then return false end        -- noch nicht geladen: vorerst Essen
    local drink = (NAME_DRINK and spellName == NAME_DRINK) or false
    drinkCache[itemID] = drink
    return drink
end

local function IsBandage(itemID, subclassID)
    if subclassID == SUB_BANDAGE then return true end
    UseSpellNames()
    local spellName = GetItemSpell and GetItemSpell(itemID)
    return spellName ~= nil and NAME_FIRSTAID ~= nil and spellName == NAME_FIRSTAID
end

-- Tooltip-Zeilen eines Gegenstands (klein geschrieben) und ob eine Zeile rot ist (Anforderung nicht erfuellt)
local tipCache = {}
local function ItemTooltip(itemID)
    local c = tipCache[itemID]
    if c then return c end
    if not scanner then scanner = CreateFrame('GameTooltip', 'AUI_AutoBarScanner', nil, 'GameTooltipTemplate') end
    scanner:SetOwner(WorldFrame, 'ANCHOR_NONE')
    scanner:ClearLines()
    scanner:SetItemByID(itemID)
    local n = scanner:NumLines() or 0
    if n < 2 then scanner:Hide() return nil end
    local texts, red = {}, false
    for i = 2, n do
        local fs = _G['AUI_AutoBarScannerTextLeft' .. i]
        local t = fs and fs:GetText()
        if type(t) == 'string' then
            texts[#texts + 1] = string.lower(t)
            local r, g, b = fs:GetTextColor()
            if r and r > 0.9 and g < 0.2 and b < 0.2 then red = true end
        end
    end
    scanner:Hide()
    c = { text = table.concat(texts, '\n'), red = red }
    tipCache[itemID] = c
    return c
end

local function TipHas(itemID, english, key)
    local tip = ItemTooltip(itemID)
    if not tip then return false end
    for term in string.gmatch(english, '[^;]+') do
        if string.find(tip.text, term, 1, true) then return true end
    end
    for term in string.gmatch(string.lower(L[key] or ''), '[^;]+') do
        if term ~= '' and string.find(tip.text, term, 1, true) then return true end
    end
    return false
end

-- Oeffenbare Gegenstaende (Muscheln, Kisten, Beutel): vom Taschen-Scan markiert
local openableIDs = {}
local CLASS_RECIPE = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9

-- Waffenverbesserungen (Wetz-/Gewichtssteine, Zauber-/Manaoele, Gifte ...): "Benutzen:"-Zeile nennt eine Waffe
local CLASS_WEAPON = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local CLASS_ARMOR = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4
local function IsWeaponEnhancement(itemID, classID)
    if classID == CLASS_WEAPON or classID == CLASS_ARMOR or classID == CLASS_RECIPE then return false end
    local tip = ItemTooltip(itemID)
    if not tip then return false end
    local trig = string.lower(ITEM_SPELL_TRIGGER_ONUSE or 'use:')
    local i = string.find(tip.text, trig, 1, true) or string.find(tip.text, 'use:', 1, true)
    if not i then return false end
    local use = string.sub(tip.text, i)
    for term in string.gmatch('weapon;waffe;' .. string.lower(L['WEAPON_ENH_MATCH'] or ''), '[^;]+') do
        if term ~= '' and term ~= 'weapon_enh_match' and string.find(use, term, 1, true) then return true end
    end
    return false
end

-- Gehoert ein Gegenstand zu einer eingebauten Kategorie?
local function MatchesBuiltin(key, itemID)
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(itemID)
    if key == 'weapon' then return IsWeaponEnhancement(itemID, classID) end
    if key == 'openable' then return openableIDs[itemID] or false end
    if key == 'camping' then return TipHas(itemID, 'campfire;campsite;camp object', 'BAGCATS_CAMPING_MATCH') end
    if key == 'recipes' then
        if classID ~= CLASS_RECIPE then return false end
        local tip = ItemTooltip(itemID)
        if not tip then return false end
        -- schon gelernt oder Anforderung (Beruf/Fertigkeit) nicht erfuellt -> nicht anzeigen
        local known = ITEM_SPELL_KNOWN and string.find(tip.text, string.lower(ITEM_SPELL_KNOWN), 1, true)
        return not known and not tip.red
    end
    if classID ~= CLASS_CONSUMABLE then return false end
    if key == 'potions' then return subclassID == SUB_POTION end
    if key == 'bandages' then return IsBandage(itemID, subclassID) end
    if key == 'flasks' then return subclassID == SUB_ELIXIR or subclassID == SUB_FLASK end
    if subclassID ~= SUB_FOOD then return false end
    local buff = IsBuffFood(itemID)
    if key == 'buffFood' then return buff end
    if buff then return false end
    if key == 'drink' then return IsDrink(itemID) end
    if key == 'food' then return not IsDrink(itemID) end
    return false
end

-- Alle Gegenstaende in den Taschen (itemID -> Anzahl)
local function BagItems()
    local items = {}
    local numBags = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)
    local getSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    for bag = 0, numBags do
        local slots = getSlots and getSlots(bag) or 0
        for slot = 1, slots do
            local id
            if C_Container and C_Container.GetContainerItemInfo then
                local info = C_Container.GetContainerItemInfo(bag, slot)
                id = info and info.itemID
                if id and info.hasLoot and not info.isLocked then openableIDs[id] = true end
            elseif GetContainerItemID then
                id = GetContainerItemID(bag, slot)
                local _, _, _, _, _, lootable = GetContainerItemInfo(bag, slot)
                if id and lootable then openableIDs[id] = true end
            end
            -- Rueckfall: "<Rechtsklick zum Oeffnen>" im Tooltip
            if id and not openableIDs[id] and ITEM_OPENABLE then
                local tip = ItemTooltip(id)
                if tip and string.find(tip.text, string.lower(ITEM_OPENABLE), 1, true) then openableIDs[id] = true end
            end
            if id then items[id] = true end
        end
    end
    return items
end

-- Gegenstaende einer Kategorie, sortiert (hoechste Stufe zuerst, dann groesste Anzahl)
local function CollectCategory(key, bagItems)
    local bar = BarDB(key)
    local list = {}
    local custom = DB().custom[key]
    local playerLevel = UnitLevel('player') or 1
    for id in pairs(bagItems) do
        local match
        if custom then match = custom.items[id] else match = MatchesBuiltin(key, id) end
        if match and not bar.hidden[id] then
            local ilvl, req = ItemLevelAndReq(id)
            if req <= playerLevel then
                table.insert(list, { id = id, ilvl = ilvl, count = GetItemCount(id) or 0 })
            end
        end
    end
    table.sort(list, function(a, b)
        if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
        if a.count ~= b.count then return a.count > b.count end
        return a.id < b.id
    end)
    if bar.mode == 'best' then
        while #list > 1 do table.remove(list) end
    end
    while #list > (bar.maxButtons or 8) do table.remove(list) end
    return list
end

--==========================================================================--
-- LEISTEN UND KNOEPFE
--==========================================================================--
local bars = {}     -- [key] = holder mit .buttons / .flyoutButtons

local function StyleButton(btn)
    local style = DB().style
    local icon = btn.icon
    -- A-UI: Maske + Rahmen
    if not btn.auiMask then
        btn.auiMask = btn:CreateMaskTexture()
        btn.auiMask:SetTexture(TEX.IconMask, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
        btn.auiMask:SetAllPoints(icon)
        btn.auiBorder = btn:CreateTexture(nil, 'OVERLAY', nil, 6)
        btn.auiBorder:SetAllPoints(icon)
        btn.auiBorder:SetTexture(TEX.IconBorder)
    end
    if style == 'aui' then
        if not btn.auiMasked then icon:AddMaskTexture(btn.auiMask); btn.auiMasked = true end
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.auiBorder:Show()
        btn.cooldown:SetSwipeTexture(TEX.IconMask)
    else
        if btn.auiMasked then icon:RemoveMaskTexture(btn.auiMask); btn.auiMasked = nil end
        btn.auiBorder:Hide()
        btn.cooldown:SetSwipeTexture('Interface\\Buttons\\WHITE8X8')
        if style == 'elvui' then icon:SetTexCoord(unpack(E.TexCoords or { 0.08, 0.92, 0.08, 0.92 }))
        else icon:SetTexCoord(0, 1, 0, 1) end
    end
    if style == 'elvui' then
        if not btn.auiElv then
            btn.auiElv = CreateFrame('Frame', nil, btn, 'BackdropTemplate')
            if btn.auiElv.SetTemplate then btn.auiElv:SetTemplate() end
            btn.auiElv:SetFrameLevel(math.max(0, btn:GetFrameLevel() - 1))
        end
        if btn.auiElv.SetOutside then btn.auiElv:SetOutside(icon) else btn.auiElv:SetAllPoints(icon) end
        btn.auiElv:Show()
    elseif btn.auiElv then
        btn.auiElv:Hide()
    end
end

local pendingRebuild = false

local function CreateButton(key, parent, name)
    local btn = CreateFrame('Button', name, parent, 'SecureActionButtonTemplate')
    btn:RegisterForClicks('AnyUp', 'AnyDown')
    btn:SetAttribute('type', 'item')
    btn.icon = btn:CreateTexture(nil, 'ARTWORK')
    btn.icon:SetAllPoints(btn)
    btn.cooldown = CreateFrame('Cooldown', nil, btn, 'CooldownFrameTemplate')
    btn.cooldown:SetAllPoints(btn)
    btn.cooldown:SetDrawEdge(false)
    if E.RegisterCooldown then E:RegisterCooldown(btn.cooldown) end
    btn.textLayer = CreateFrame('Frame', nil, btn)
    btn.textLayer:SetAllPoints(btn)
    btn.textLayer:SetFrameLevel(btn:GetFrameLevel() + 6)
    btn.count = btn.textLayer:CreateFontString(nil, 'OVERLAY')
    btn.count:FontTemplate(nil, 12, 'OUTLINE')
    btn.count:SetPoint('BOTTOMRIGHT', btn, 'BOTTOMRIGHT', -1, 2)
    btn.highlight = btn:CreateTexture(nil, 'HIGHLIGHT')
    btn.highlight:SetAllPoints(btn.icon)
    btn.highlight:SetColorTexture(1, 1, 1, 0.2)
    btn:SetScript('OnEnter', function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOMRIGHT')
        GameTooltip:SetItemByID(self.itemID)
        if self.key == 'weapon' then
            GameTooltip:AddLine(' ')
            GameTooltip:AddLine(L['Left-click: main hand, right-click: off hand'], 0, 1, 0.82)
        end
        GameTooltip:Show()
    end)
    btn:SetScript('OnLeave', function() GameTooltip:Hide() end)
    -- Zuletzt benutzt merken (fuer den Ausklapp-Modus)
    btn:HookScript('PostClick', function(self)
        local bdb = self.key and EffDB(self.key)
        if bdb and self.itemID and bdb.lastUsed ~= self.itemID then
            bdb.lastUsed = self.itemID
            if bdb.mode == 'flyout' then
                if InCombatLockdown() then pendingRebuild = true else C_Timer.After(0.2, function() AB:Rebuild() end) end
            end
        end
    end)
    return btn
end

-- Hintergrund wie bei ElvUI-Aktionsleisten
local function ApplyBackdrop(frame, bdb)
    if not frame.auiBg then
        frame.auiBg = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
        frame.auiBg:SetAllPoints(frame)
        frame.auiBg:SetFrameLevel(math.max(0, frame:GetFrameLevel()))
    end
    local bg = frame.auiBg
    if bdb.backdrop then
        if bg.SetTemplate then bg:SetTemplate(bdb.transparent and 'Transparent' or nil) end
        if not bdb.border and bg.SetBackdropBorderColor then bg:SetBackdropBorderColor(0, 0, 0, 0) end
        bg:Show()
    else
        bg:Hide()
    end
end

-- Mouseover: Leiste nur sichtbar, wenn die Maus darueber ist (inkl. ausgeklapptem Menue)
local function MouseOverHolder(h)
    return h:IsShown() and (h:IsMouseOver() or (h.flyout and h.flyout:IsShown() and h.flyout:IsMouseOver()))
end
local function UpdateFade(holder)
    local bdb = EffDB(holder.key)
    if not bdb or not bdb.mouseover then
        if holder.auiFaded then holder:SetAlpha(1); holder.auiFaded = nil end
        return
    end
    local over = MouseOverHolder(holder)
    if DB().combined and not over then
        -- Kombi-Leiste: alle Knoepfe zusammen ein-/ausblenden
        for _, h in pairs(bars) do if h ~= holder and MouseOverHolder(h) then over = true break end end
    end
    local target = over and 1 or (bdb.mouseoverAlpha or 0)
    if holder.auiFadeTarget ~= target then
        holder.auiFadeTarget = target
        local cur = holder:GetAlpha()
        if target > cur then UIFrameFadeIn(holder, 0.2, cur, target) else UIFrameFadeOut(holder, 0.3, cur, target) end
        holder.auiFaded = true
    end
end

local DEFAULT_POINT_Y = 220
local function GetBar(key)
    if bars[key] then return bars[key] end
    -- Secure-Handler: das Ausklapp-Menue wird auch im Kampf per Maus ein-/ausgeblendet
    local holder = CreateFrame('Frame', 'AUI_AutoBar_' .. key, E.UIParent, 'SecureHandlerEnterLeaveTemplate')
    holder:SetSize(100, 32)
    holder:EnableMouse(true)
    holder.key = key
    local idx = 0
    for i, k in ipairs(AllCategories()) do if k == key then idx = i end end
    holder:SetPoint('BOTTOMLEFT', E.UIParent, 'BOTTOMLEFT', 420, DEFAULT_POINT_Y + idx * 40)
    holder.buttons, holder.flyoutButtons = {}, {}

    local flyout = CreateFrame('Frame', 'AUI_AutoBar_' .. key .. 'Flyout', holder, 'SecureHandlerEnterLeaveTemplate')
    flyout:EnableMouse(true)
    flyout:Hide()
    holder.flyout = flyout
    holder:SetFrameRef('flyout', flyout)
    flyout:SetFrameRef('holder', holder)
    holder:SetAttribute('_onenter', [[
        if self:GetAttribute('useFlyout') then self:GetFrameRef('flyout'):Show() end
    ]])
    holder:SetAttribute('_onleave', [[
        local fly = self:GetFrameRef('flyout')
        if not self:IsUnderMouse(true) and not fly:IsUnderMouse(true) then fly:Hide() end
    ]])
    flyout:SetAttribute('_onleave', [[
        local h = self:GetFrameRef('holder')
        if not self:IsUnderMouse(true) and not h:IsUnderMouse(true) then self:Hide() end
    ]])

    holder.auiElapsed = 0
    holder:SetScript('OnUpdate', function(self, el)
        self.auiElapsed = self.auiElapsed + el
        if self.auiElapsed > 0.1 then self.auiElapsed = 0; UpdateFade(self) end
    end)
    E:CreateMover(holder, 'AUI_AutoBar_' .. key .. 'Mover', 'A-UI AutoBar: ' .. CategoryTitle(key), nil, nil, nil, 'ALL,ACTIONBARS', nil, 'AUI,autobar')
    bars[key] = holder
    return holder
end

-- Anordnung mit Innenabstand (pad) fuer den Hintergrund
local function PlaceButtons(container, buttons, count, size, perRow, sp, growth, pad)
    perRow = math.max(1, perRow or 1)
    pad = pad or 0
    for i = 1, count do
        local b = buttons[i]
        local idx = i - 1
        local pos, line = idx % perRow, math.floor(idx / perRow)
        b:ClearAllPoints()
        if growth == 'RIGHT' then b:SetPoint('TOPLEFT', container, 'TOPLEFT', pad + pos * (size + sp), -pad - line * (size + sp))
        elseif growth == 'LEFT' then b:SetPoint('TOPRIGHT', container, 'TOPRIGHT', -pad - pos * (size + sp), -pad - line * (size + sp))
        elseif growth == 'UP' then b:SetPoint('BOTTOMLEFT', container, 'BOTTOMLEFT', pad + line * (size + sp), pad + pos * (size + sp))
        else b:SetPoint('TOPLEFT', container, 'TOPLEFT', pad + line * (size + sp), -pad - pos * (size + sp)) end
    end
    local n = math.max(count, 1)
    local inLine = math.min(n, perRow)
    local lines = math.ceil(n / perRow)
    local w, h
    if growth == 'RIGHT' or growth == 'LEFT' then
        w, h = inLine * size + (inLine - 1) * sp, lines * size + (lines - 1) * sp
    else
        w, h = lines * size + (lines - 1) * sp, inLine * size + (inLine - 1) * sp
    end
    return w + 2 * pad, h + 2 * pad
end

-- Sichtbare Werte (Anzahl, Abklingzeit, nutzbar) - auch im Kampf erlaubt
local function UpdateButtonState(btn)
    local id = btn.itemID
    if not id then return end
    local count = GetItemCount(id) or 0
    btn.count:SetText((EffDB(btn.key).showCount and count > 1) and count or '')
    local start, dur, enable = GetItemCooldown(id)
    if start and dur and dur > 0 and enable ~= 0 and enable ~= false then
        if btn.cdStart ~= start or btn.cdDur ~= dur then
            btn.cooldown:SetCooldown(start, dur)
            btn.cdStart, btn.cdDur = start, dur
        end
    elseif btn.cdStart then
        btn.cooldown:Clear(); btn.cdStart, btn.cdDur = nil, nil
    end
    local usable = IsUsableItem(id)
    btn.icon:SetDesaturated(count == 0 or not usable)
end

local function AssignButton(btn, key, itemID, size)
    btn.key, btn.itemID = key, itemID
    btn:SetAttribute('item', 'item:' .. itemID)
    -- Waffenverbesserung: Linksklick auf die Waffenhand, Rechtsklick auf die Schildhand anwenden
    local weapon = (key == 'weapon') or nil
    btn:SetAttribute('target-slot1', weapon and 16 or nil)
    btn:SetAttribute('target-slot2', weapon and 17 or nil)
    btn.icon:SetTexture(GetItemIcon(itemID))
    btn:SetSize(size, size)
    StyleButton(btn)
    UpdateButtonState(btn)
    btn:Show()
end

local function ClearButtons(list, from)
    for i = from, #list do
        local btn = list[i]
        btn.itemID = nil
        btn:SetAttribute('item', nil)
        btn:Hide()
    end
end

-- Inhalte neu aufbauen: setzt sichere Attribute, deshalb nur ausserhalb des Kampfes
function AB:Rebuild()
    if InCombatLockdown() then pendingRebuild = true return end
    pendingRebuild = false
    local db = DB()
    local bag = BagItems()
    local active = {}
    for _, key in ipairs(AllCategories()) do
        local bdb = EffDB(key)
        local holder = GetBar(key)
        active[key] = true
        if not (db.enable and bdb and bdb.enable) then
            holder:SetAttribute('useFlyout', false)
            holder.flyout:Hide()
            holder:Hide()
        else
            local pad = bdb.backdrop and (bdb.backdropSpacing or 2) or 0
            local list = CollectCategory(key, bag)
            if bdb.mode == 'flyout' and #list > 0 then
                -- Hauptknopf: zuletzt benutzt (falls vorhanden), sonst der beste
                local mainIdx = 1
                for i, e in ipairs(list) do if e.id == bdb.lastUsed then mainIdx = i break end end
                local main = table.remove(list, mainIdx)
                holder.buttons[1] = holder.buttons[1] or CreateButton(key, holder, 'AUI_AutoBar_' .. key .. '_1')
                local mainBtn = holder.buttons[1]
                AssignButton(mainBtn, key, main.id, bdb.size)
                -- Ausklappen direkt am Hauptknopf (der Knopf bekommt die Maus, nicht der Holder darunter).
                -- WrapScript laeuft in Blizzards geschuetzter Umgebung und funktioniert deshalb auch im Kampf.
                if not mainBtn.auiWrapped then
                    holder:SetFrameRef('main', mainBtn)
                    holder:WrapScript(mainBtn, 'OnEnter', [[
                        if owner:GetAttribute('useFlyout') then owner:GetFrameRef('flyout'):Show() end
                    ]])
                    holder:WrapScript(mainBtn, 'OnLeave', [[
                        local fly = owner:GetFrameRef('flyout')
                        if not fly:IsUnderMouse(true) then fly:Hide() end
                    ]])
                    mainBtn.auiWrapped = true
                end
                ClearButtons(holder.buttons, 2)
                holder.buttons[1]:ClearAllPoints()
                holder.buttons[1]:SetPoint('TOPLEFT', holder, 'TOPLEFT', pad, -pad)
                holder:SetSize(bdb.size + 2 * pad, bdb.size + 2 * pad)

                -- Menue mit den uebrigen Gegenstaenden
                local fly = holder.flyout
                for i, e in ipairs(list) do
                    local b = holder.flyoutButtons[i] or CreateButton(key, fly, 'AUI_AutoBar_' .. key .. '_F' .. i)
                    holder.flyoutButtons[i] = b
                    if not b.auiWrapped then
                        holder:WrapScript(b, 'OnLeave', [[
                            local fly = owner:GetFrameRef('flyout')
                            local main = owner:GetFrameRef('main')
                            if not fly:IsUnderMouse(true) and not (main and main:IsUnderMouse(true)) then fly:Hide() end
                        ]])
                        b.auiWrapped = true
                    end
                    AssignButton(b, key, e.id, bdb.size)
                end
                ClearButtons(holder.flyoutButtons, #list + 1)
                local dir = bdb.flyoutDir or 'UP'
                -- alle in einer Linie in Ausklapprichtung
                local flyPad = math.max(pad, bdb.spacing or 0)
                local w, h = PlaceButtons(fly, holder.flyoutButtons, #list, bdb.size, 99, bdb.spacing, dir, flyPad)
                fly:SetSize(math.max(w, 1), math.max(h, 1))
                fly:ClearAllPoints()
                if dir == 'UP' then fly:SetPoint('BOTTOM', holder, 'TOP', 0, 0)
                elseif dir == 'DOWN' then fly:SetPoint('TOP', holder, 'BOTTOM', 0, 0)
                elseif dir == 'LEFT' then fly:SetPoint('RIGHT', holder, 'LEFT', 0, 0)
                else fly:SetPoint('LEFT', holder, 'RIGHT', 0, 0) end
                ApplyBackdrop(fly, bdb)
                holder:SetAttribute('useFlyout', #list > 0)
                fly:Hide()
            else
                holder:SetAttribute('useFlyout', false)
                holder.flyout:Hide()
                ClearButtons(holder.flyoutButtons, 1)
                for i, entry in ipairs(list) do
                    local btn = holder.buttons[i] or CreateButton(key, holder, 'AUI_AutoBar_' .. key .. '_' .. i)
                    holder.buttons[i] = btn
                    AssignButton(btn, key, entry.id, bdb.size)
                end
                ClearButtons(holder.buttons, #list + 1)
                local w, h = PlaceButtons(holder, holder.buttons, #list, bdb.size, bdb.perRow, bdb.spacing, bdb.growth, pad)
                holder:SetSize(math.max(w, 1), math.max(h, 1))
            end
            ApplyBackdrop(holder, bdb)
            local any = (holder.buttons[1] and holder.buttons[1].itemID) and true or false
            holder:SetShown(any)
            holder.auiFadeTarget = nil
            UpdateFade(holder)
        end
    end
    for key, holder in pairs(bars) do
        if not active[key] then holder:Hide() end
    end
    AB:ApplyAttachments()
end

-- Verketten: eine Leiste haengt an einer ANDEREN AUTOBAR-LEISTE (nichts anderes ist moeglich).
-- Wird die erste Leiste der Kette verschoben, wandern die angehefteten mit.
local SIDE_POINTS = {
    RIGHT  = { 'LEFT', 'RIGHT', 1, 0 },
    LEFT   = { 'RIGHT', 'LEFT', -1, 0 },
    TOP    = { 'BOTTOM', 'TOP', 0, 1 },
    BOTTOM = { 'TOP', 'BOTTOM', 0, -1 },
}

-- Ziel gueltig? Muss eine aktive AutoBar-Leiste sein und darf keinen Kreis bilden
local function AttachTarget(key)
    local bdb = BarDB(key)
    local target = bdb and bdb.attachTo
    if not target or target == '' or target == key or not bars[target] then return nil end
    local tdb = BarDB(target)
    if not tdb or not tdb.enable then return nil end
    local seen, cur = { [key] = true }, target
    while cur and cur ~= '' do
        if seen[cur] then return nil end          -- Kreis
        seen[cur] = true
        local c = BarDB(cur)
        cur = c and c.attachTo
    end
    return target
end

-- Anker der Kombi-Leiste (eigener Mover)
local comboAnchor
local function ComboAnchor()
    if comboAnchor then return comboAnchor end
    comboAnchor = CreateFrame('Frame', 'AUI_AutoBar_Combo', E.UIParent)
    comboAnchor:SetSize(36, 36)
    comboAnchor:SetPoint('BOTTOMLEFT', E.UIParent, 'BOTTOMLEFT', 420, DEFAULT_POINT_Y)
    E:CreateMover(comboAnchor, 'AUI_AutoBar_ComboMover', 'A-UI AutoBar: ' .. L['Combined bar'], nil, nil, nil, 'ALL,ACTIONBARS', nil, 'AUI,autobar')
    return comboAnchor
end

local COMBO_STEP = {
    RIGHT = { 'LEFT', 'RIGHT', 1, 0 }, LEFT = { 'RIGHT', 'LEFT', -1, 0 },
    UP = { 'BOTTOM', 'TOP', 0, 1 }, DOWN = { 'TOP', 'BOTTOM', 0, -1 },
}
local function ApplyCombined()
    local db = DB()
    local c = db.combo
    local anchor = ComboAnchor()
    if E.EnableMover then E:EnableMover('AUI_AutoBar_ComboMover') end
    local step = COMBO_STEP[c.growth or 'RIGHT'] or COMBO_STEP.RIGHT
    local gap = c.spacing or 4
    local prev, count = nil, 0
    for _, key in ipairs(AllCategories()) do
        local holder = bars[key]
        if holder then
            local moverName = 'AUI_AutoBar_' .. key .. 'Mover'
            if _G[moverName] and E.DisableMover then E:DisableMover(moverName) end
            holder.auiAttached = true
            if holder:IsShown() then
                holder:ClearAllPoints()
                if prev then
                    holder:SetPoint(step[1], prev, step[2], step[3] * gap, step[4] * gap)
                else
                    local first = step[1]
                    holder:SetPoint(first, anchor, first, 0, 0)
                end
                prev, count = holder, count + 1
            end
        end
    end
    -- Mover so gross wie die ganze Leiste
    local size = (c.size or 36) + 2 * (c.backdrop and (c.backdropSpacing or 2) or 0)
    local len = math.max(1, count) * size + math.max(0, count - 1) * gap
    if c.growth == 'UP' or c.growth == 'DOWN' then anchor:SetSize(size, len) else anchor:SetSize(len, size) end
end

function AB:ApplyAttachments()
    if InCombatLockdown() then pendingRebuild = true return end
    if DB().combined then ApplyCombined() return end
    if comboAnchor and E.DisableMover then E:DisableMover('AUI_AutoBar_ComboMover') end
    for key, holder in pairs(bars) do
        local moverName = 'AUI_AutoBar_' .. key .. 'Mover'
        local mover = _G[moverName]
        local target = AttachTarget(key)
        if target then
            local bdb = BarDB(key)
            local sp = SIDE_POINTS[bdb.attachSide or 'RIGHT'] or SIDE_POINTS.RIGHT
            local gap = bdb.attachGap or 3
            holder:ClearAllPoints()
            holder:SetPoint(sp[1], bars[target], sp[2], sp[3] * gap, sp[4] * gap)
            holder.auiAttached = true
            if mover and E.DisableMover then E:DisableMover(moverName) end
        elseif holder.auiAttached then
            holder.auiAttached = nil
            if mover then
                if E.EnableMover then E:EnableMover(moverName) end
                holder:ClearAllPoints()
                holder:SetPoint('CENTER', mover, 'CENTER')
            end
        end
    end
end

function AB:UpdateStates()
    for _, holder in pairs(bars) do
        if holder:IsShown() then
            for _, btn in ipairs(holder.buttons) do
                if btn:IsShown() then UpdateButtonState(btn) end
            end
            for _, btn in ipairs(holder.flyoutButtons) do
                if btn.itemID then UpdateButtonState(btn) end
            end
        end
    end
end

function AB:Initialize()
    DB()
    if not DB().enable then return end
    local queued = false
    local function Queue()
        if queued then return end
        queued = true
        C_Timer.After(0.3, function() queued = false; AB:Rebuild() end)
    end
    self:RegisterEvent('PLAYER_ENTERING_WORLD', Queue)
    self:RegisterEvent('BAG_UPDATE_DELAYED', Queue)
    self:RegisterEvent('PLAYER_LEVEL_UP', Queue)
    -- Rezept gelernt / Beruf verbessert: Tooltip-Daten neu lesen (bekannt, Anforderung)
    local function ResetTips() wipe(tipCache); Queue() end
    pcall(self.RegisterEvent, self, 'NEW_RECIPE_LEARNED', ResetTips)
    pcall(self.RegisterEvent, self, 'LEARNED_SPELL_IN_TAB', ResetTips)
    pcall(self.RegisterEvent, self, 'SKILL_LINES_CHANGED', ResetTips)
    self:RegisterEvent('GET_ITEM_INFO_RECEIVED', Queue)
    self:RegisterEvent('PLAYER_REGEN_ENABLED', function() if pendingRebuild then AB:Rebuild() end end)
    self:RegisterEvent('BAG_UPDATE_COOLDOWN', function() AB:UpdateStates() end)
    self:RegisterEvent('SPELL_UPDATE_USABLE', function() AB:UpdateStates() end)
    pcall(self.RegisterEvent, self, 'BAG_UPDATE', function() AB:UpdateStates() end)
    Queue()
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> AutoBar
--==========================================================================--
local function Refresh()
    AB:Rebuild()
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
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
    local icon = GetItemIcon(id)
    return (icon and ('|T' .. icon .. ':14:14|t ') or '') .. (name or ('#' .. id))
end

local function BarOptions(key, order)
    local function B() return BarDB(key) end
    local function Off() return not DB().enable or not B() or not B().enable end
    local isCustom = DB().custom[key] ~= nil
    local function Combined() return DB().combined end
    local args = {
        enable = { order = 1, type = 'toggle', name = L['Enable'], width = 'full' },
        mode = {
            order = 2, type = 'select', name = L['Show'], disabled = Off, hidden = Combined,
            values = function() return { all = L['All matching items'], best = L['Only the best item'], flyout = L['One button, expands on mouseover'] } end,
            sorting = { 'all', 'best', 'flyout' },
            desc = L['Expanding: the button shows the last used item; on mouseover the other items of the category fold out.'],
        },
        flyoutDir = {
            order = 2.5, type = 'select', name = L['Expand direction'], disabled = Off,
            hidden = function() return Combined() or B().mode ~= 'flyout' end,
            values = function() return { UP = L['Up'], DOWN = L['Down'], LEFT = L['Left'], RIGHT = L['Right'] } end,
        },
        visibility = {
            order = 15, type = 'group', name = L['Visibility & backdrop'], guiInline = true, disabled = Off, hidden = Combined,
            args = {
                mouseover = { order = 1, type = 'toggle', name = L['Mouseover'], desc = L['Only visible while the mouse is over the bar.'] },
                mouseoverAlpha = { order = 2, type = 'range', name = L['Alpha without mouse'], min = 0, max = 1, step = 0.05, isPercent = true,
                                   disabled = function() return Off() or not B().mouseover end },
                backdrop = { order = 3, type = 'toggle', name = L['Backdrop'] },
                transparent = { order = 4, type = 'toggle', name = L['Transparent backdrop'], disabled = function() return Off() or not B().backdrop end },
                border = { order = 5, type = 'toggle', name = L['Border'], disabled = function() return Off() or not B().backdrop end },
                backdropSpacing = { order = 6, type = 'range', name = L['Backdrop spacing'], min = 0, max = 10, step = 1,
                                    disabled = function() return Off() or not B().backdrop end },
            },
        },
        maxButtons = { order = 3, type = 'range', name = L['Max. buttons'], min = 1, max = 24, step = 1, disabled = Off },
        showCount = { order = 4, type = 'toggle', name = L['Show count'], disabled = Off, hidden = Combined },
        layout = {
            order = 10, type = 'group', name = L['Layout'], guiInline = true, disabled = Off, hidden = Combined,
            args = {
                size    = { order = 1, type = 'range', name = L['Size (px)'], min = 16, max = 64, step = 1 },
                spacing = { order = 2, type = 'range', name = L['Spacing'], min = 0, max = 20, step = 1 },
                perRow  = { order = 3, type = 'range', name = L['Per line'], min = 1, max = 24, step = 1 },
                growth  = { order = 4, type = 'select', name = L['Direction'], values = function()
                    return { RIGHT = L['Horizontal, to the right'], LEFT = L['Horizontal, to the left'],
                             UP = L['Vertical, upwards'], DOWN = L['Vertical, downwards'] }
                end },
            },
        },
        attach = {
            order = 12, type = 'group', name = L['Attach to another AutoBar bar'], guiInline = true, disabled = Off, hidden = Combined,
            args = {
                attachTo = { order = 1, type = 'select', name = L['Attach to'],
                    desc = L['Only AutoBar bars can be chosen. The attached bar follows when the first bar of the chain is moved.'],
                    values = function()
                        local t = { [''] = L['Not attached (own mover)'] }
                        for _, k in ipairs(AllCategories()) do
                            if k ~= key then t[k] = CategoryTitle(k) end
                        end
                        return t
                    end },
                attachSide = { order = 2, type = 'select', name = L['Side'],
                    disabled = function() return Off() or (B().attachTo or '') == '' end,
                    values = function() return { RIGHT = L['Right'], LEFT = L['Left'], TOP = L['Top'], BOTTOM = L['Bottom'] } end },
                attachGap = { order = 3, type = 'range', name = L['Gap'], min = 0, max = 30, step = 1,
                    disabled = function() return Off() or (B().attachTo or '') == '' end },
            },
        },
        hidden = {
            order = 20, type = 'multiselect', name = L['Hidden items'], width = 'full', disabled = Off,
            desc = L['Items that should not appear on this bar.'],
            values = function()
                local t = {}
                local bag = BagItems()
                for id in pairs(bag) do
                    local custom = DB().custom[key]
                    local match = custom and custom.items[id] or (not custom and MatchesBuiltin(key, id))
                    if match then t[id] = ItemLabel(id) end
                end
                for id in pairs(B().hidden) do t[id] = ItemLabel(id) end
                return t
            end,
            get = function(_, id) return B().hidden[id] and true or false end,
            set = function(_, id, v) B().hidden[id] = v or nil; Refresh() end,
        },
    }
    if isCustom then
        args.items = {
            order = 30, type = 'group', name = L['Items of this category'], guiInline = true,
            args = {
                name = {
                    order = 1, type = 'input', name = L['Name'],
                    get = function() return DB().custom[key].name end,
                    set = function(_, v) if v and v ~= '' then DB().custom[key].name = v; AB:InsertOptions(); Refresh() end end,
                },
                add = {
                    order = 2, type = 'input', name = L['Add item (ID, name or Shift-click link)'], width = 'double',
                    get = function() return '' end,
                    set = function(_, v)
                        local id = ItemIDFromInput(v)
                        if id then DB().custom[key].items[id] = true; Refresh()
                        else print('|cff00ffd2A-UI:|r ' .. L['Item not found:'] .. ' ' .. tostring(v)) end
                    end,
                },
                remove = {
                    order = 3, type = 'select', name = L['Remove item'], width = 'double',
                    values = function()
                        local t = {}
                        for id in pairs(DB().custom[key].items) do t[id] = ItemLabel(id) end
                        return t
                    end,
                    get = function() return nil end,
                    set = function(_, id) DB().custom[key].items[id] = nil; Refresh() end,
                },
                delete = {
                    order = 4, type = 'execute', name = L['Delete category'],
                    confirm = true, confirmText = L['Really delete this category?'],
                    func = function()
                        DB().custom[key] = nil
                        AB:InsertOptions()
                        Refresh()
                    end,
                },
            },
        }
    end
    return {
        order = order, type = 'group', name = CategoryTitle(key),
        get = function(info) return B()[info[#info]] end,
        set = function(info, v) B()[info[#info]] = v; Refresh() end,
        args = args,
    }
end

function AB:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end
    local args = {
        intro = { order = 1, type = 'description', width = 'full', name = L['AUTOBAR_INTRO'] .. '\n' },
        enable = {
            order = 2, type = 'toggle', name = L['Enable'], desc = L['Requires a UI reload.'],
            get = function() return DB().enable end,
            set = function(_, v) DB().enable = v; E:StaticPopup_Show('CONFIG_RL') end,
        },
        style = {
            order = 3, type = 'select', name = L['Style'],
            values = function() return { blizzard = L['Blizzard (default)'], elvui = L['ElvUI'], aui = L['A-UI (beveled)'] } end,
            sorting = { 'blizzard', 'elvui', 'aui' },
            get = function() return DB().style end,
            set = function(_, v) DB().style = v; Refresh() end,
        },
        movers = { order = 4, type = 'execute', name = L['Toggle movers'], func = function() E:ToggleMoveMode() end },
        combined = {
            order = 4.5, type = 'select', name = L['Arrangement'], width = 'double',
            values = function() return { separate = L['Each category as its own bar'], combined = L['One combined bar (one button per category, expands)'] } end,
            sorting = { 'separate', 'combined' },
            get = function() return DB().combined and 'combined' or 'separate' end,
            set = function(_, v) DB().combined = (v == 'combined'); Refresh() end,
        },
        comboGroup = {
            order = 6, type = 'group', name = L['Combined bar'], guiInline = true,
            hidden = function() return not DB().combined end,
            get = function(info) return DB().combo[info[#info]] end,
            set = function(info, v) DB().combo[info[#info]] = v; Refresh() end,
            args = {
                info = { order = 0, type = 'description', width = 'full', name = L['AUTOBAR_COMBO_INFO'] },
                size = { order = 1, type = 'range', name = L['Size (px)'], min = 16, max = 64, step = 1 },
                spacing = { order = 2, type = 'range', name = L['Spacing'], min = 0, max = 20, step = 1 },
                growth = { order = 3, type = 'select', name = L['Direction'], values = function()
                    return { RIGHT = L['Horizontal, to the right'], LEFT = L['Horizontal, to the left'],
                             UP = L['Vertical, upwards'], DOWN = L['Vertical, downwards'] }
                end },
                flyoutDir = { order = 4, type = 'select', name = L['Expand direction'],
                    values = function() return { UP = L['Up'], DOWN = L['Down'], LEFT = L['Left'], RIGHT = L['Right'] } end },
                showCount = { order = 5, type = 'toggle', name = L['Show count'] },
                mouseover = { order = 6, type = 'toggle', name = L['Mouseover'], desc = L['Only visible while the mouse is over the bar.'] },
                mouseoverAlpha = { order = 7, type = 'range', name = L['Alpha without mouse'], min = 0, max = 1, step = 0.05, isPercent = true,
                                   disabled = function() return not DB().combo.mouseover end },
                backdrop = { order = 8, type = 'toggle', name = L['Backdrop'] },
                transparent = { order = 9, type = 'toggle', name = L['Transparent backdrop'], disabled = function() return not DB().combo.backdrop end },
                border = { order = 10, type = 'toggle', name = L['Border'], disabled = function() return not DB().combo.backdrop end },
                backdropSpacing = { order = 11, type = 'range', name = L['Backdrop spacing'], min = 0, max = 10, step = 1,
                                    disabled = function() return not DB().combo.backdrop end },
            },
        },
        newCategory = {
            order = 5, type = 'input', name = L['New category'], width = 'double',
            desc = L['Name of a new bar with items of your choice.'],
            get = function() return '' end,
            set = function(_, v)
                if not v or v == '' then return end
                local db = DB()
                db.customCount = (db.customCount or 0) + 1
                local key = 'custom' .. db.customCount
                db.custom[key] = { name = v, items = {}, bar = BarDefaults() }
                AB:InsertOptions()
                Refresh()
            end,
        },
    }
    for i, key in ipairs(AllCategories()) do
        args[key] = BarOptions(key, 10 + i)
    end
    E.Options.args.AUI.args.autobar = {
        order = 7, type = 'group', name = L['AutoBar'], childGroups = 'tab',
        args = args,
    }
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
end

do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiAutoBarOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            AB:InsertOptions()
        end
        AUI.auiAutoBarOptionsHooked = true
    end
end

E:RegisterModule(AB:GetName())
