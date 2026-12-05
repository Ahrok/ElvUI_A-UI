local E, L, V, P, G = unpack(ElvUI)
-- Kompatibilitaet: neuere Clients (Forever, Retail) haben die Gegenstands-Funktionen nur noch in C_Item
local GetItemInfo        = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemCount       = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemSpell       = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local AUI = E:GetModule('A-UI')

local isRetail = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)
local AltTracker = CreateFrame("Frame")

AUI.AltSortBy = "level"
AUI.AltSortAsc = false

-- =====================================================================
-- 0. POPUPS (NOTIZEN & LÖSCHEN)
-- =====================================================================
local function ShowAltNoteEditor(charKey)
    local data = AUI.AltDB and AUI.AltDB.Characters and AUI.AltDB.Characters[charKey]
    if not data then return end
    if not AUI.AltNoteEditor then
        local f = CreateFrame("Frame", "AUI_AltNoteEditor", UIParent, "BackdropTemplate")
        f:SetSize(420, 270)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        if f.SetTemplate then f:SetTemplate("Transparent") end
        if f.SetTemplate then f:SetTemplate("Transparent") end
        f.title = f:CreateFontString(nil, "OVERLAY")
        f.title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "OUTLINE")
        f.title:SetPoint("TOP", f, "TOP", 0, -14)
        f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -48)
        f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 54)
        f.editFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
        f.editFrame:SetPoint("TOPLEFT", f.scroll, "TOPLEFT", 2, -2)
        f.editFrame:SetPoint("BOTTOMRIGHT", f.scroll, "BOTTOMRIGHT", -2, 2)
        if f.editFrame.SetTemplate then f.editFrame:SetTemplate("Transparent") end
        if f.editFrame.SetBackdropBorderColor then f.editFrame:SetBackdropBorderColor(unpack(E.media and E.media.bordercolor or {0.25, 0.25, 0.25, 1})) end
        f.edit = CreateFrame("EditBox", nil, f.editFrame)
        f.edit:SetMultiLine(true)
        f.edit:SetAutoFocus(false)
        f.edit:EnableKeyboard(true)
        f.edit:SetFontObject(GameFontHighlight)
        if f.edit.SetBlinkSpeed then f.edit:SetBlinkSpeed(0.5) end
        if f.edit.SetTextColor then f.edit:SetTextColor(1, 1, 1) end
        f.edit:SetTextInsets(6, 6, 6, 6)
        f.edit:SetWidth(340)
        f.edit:SetHeight(150)
        f.edit:SetMaxLetters(500)
        f.edit:SetPoint("TOPLEFT", f.editFrame, "TOPLEFT", 6, -6)
        f.edit:SetPoint("TOPRIGHT", f.editFrame, "TOPRIGHT", -6, -6)
        f.edit:SetScript("OnTextChanged", function(self)
            local text = self:GetText() or ""
            local lines = 1
            for _ in string.gmatch(text, "\n") do lines = lines + 1 end
            self:SetHeight(math.max(150, lines * 18))
        end)
        -- Some Classic-era clients do not render the native EditBox caret reliably.
        -- Draw a bright blinking caret at the actual OnCursorChanged coordinates.
        f.caret = f.editFrame:CreateTexture(nil, "OVERLAY")
        f.caret:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.caret:SetVertexColor(1, 0.82, 0.15, 1)
        f.caret:SetSize(2, 16)
        f.caret:Hide()
        f.edit:SetScript("OnCursorChanged", function(self, x, y, width, height)
            if type(x) == "number" and type(y) == "number" then
                f.caret:ClearAllPoints()
                f.caret:SetPoint("TOPLEFT", self, "TOPLEFT", x + 6, y - 6)
                f.caret:SetHeight((type(height) == "number" and height > 0) and height or 16)
                f.caret:Show()
            end
        end)
        f.edit:SetScript("OnEditFocusGained", function() f.caret:Show() end)
        f.edit:SetScript("OnEditFocusLost", function() f.caret:Hide() end)
        f.caret.elapsed = 0
        -- Textures do not support OnUpdate scripts in this Classic client.
        -- Blink from the parent frame, which is a ScriptRegion.
        f.editFrame:SetScript("OnUpdate", function(self, elapsed)
            if not f.edit or not f.edit:HasFocus() then f.caret:Hide(); self.elapsed = 0; return end
            self.elapsed = (self.elapsed or 0) + elapsed
            if self.elapsed >= 0.5 then
                self.elapsed = 0
                if f.caret:IsShown() then f.caret:Hide() else f.caret:Show() end
            end
        end)
        f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
        f.scroll:SetScrollChild(f.edit)
        local skin = E:GetModule("Skins", true)
        if skin and skin.HandleScrollBar and f.scroll.ScrollBar then skin:HandleScrollBar(f.scroll.ScrollBar) end
        f.save = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.save:SetSize(110, 24); f.save:SetPoint("BOTTOM", f, "BOTTOM", -62, 14); f.save:SetText(ACCEPT)
        f.cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.cancel:SetSize(110, 24); f.cancel:SetPoint("LEFT", f.save, "RIGHT", 12, 0); f.cancel:SetText(CANCEL)
        if skin and skin.HandleButton then skin:HandleButton(f.save); skin:HandleButton(f.cancel) end
        f.cancel:SetScript("OnClick", function() f:Hide() end)
        f.save:SetScript("OnClick", function()
            local entry = AUI.AltDB and AUI.AltDB.Characters and AUI.AltDB.Characters[f.charKey]
            if entry then
                local value = f.edit:GetText() or ""
                entry.note = value ~= "" and value or nil
                if AUI.UpdateAltUI then AUI:UpdateAltUI() end
            end
            f:Hide()
        end)
        AUI.AltNoteEditor = f
    end
    local f = AUI.AltNoteEditor
    f.charKey = charKey
    local classColor = data.class and type(GetClassHexColor) == "function" and GetClassHexColor(data.class) or "ffffff"
    f.title:SetText("|cff" .. classColor .. (data.name or L["Alt"]) .. "|r - " .. (L["Notes / Details"]))
    f:Show()
    f.edit:SetText(data.note or "")
    f.edit:EnableKeyboard(true)
    f.edit:SetFocus()
    if f.edit.SetCursorPosition then f.edit:SetCursorPosition(string.len(data.note or "")) end
    if f.edit.SetBlinkSpeed then f.edit:SetBlinkSpeed(0.5) end
    f.edit:SetScript("OnCursorChanged", f.edit:GetScript("OnCursorChanged"))
end


StaticPopupDialogs["AUI_DELETE_ALT"] = {
    text = "|cff00ffd2A-UI:|r " .. (L["Delete %s from Alt Dashboard?"]),
    button1 = YES,
    button2 = NO,
    OnAccept = function(self, data)
        if data and data.charKey and AUI.AltDB and AUI.AltDB.Characters then
            AUI.AltDB.Characters[data.charKey] = nil
            if AUI.UpdateAltUI then AUI:UpdateAltUI() end
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- =====================================================================
-- 1. KONFIGURATION & ICON-LOOKUP FÜR CLASSIC
-- =====================================================================
local AUI_CONFIG = {
    IlvlEpic = isRetail and 250 or 115,
    IlvlRare = isRetail and 230 or 100,
    IlvlUncommon = isRetail and 200 or 85
}

local CLASSIC_PROF_ICONS = {
    ["Alchemie"]          = "Interface\\Icons\\Trade_Alchemy",
    ["Alchimie"]          = "Interface\\Icons\\Trade_Alchemy",
    ["Alchemy"]           = "Interface\\Icons\\Trade_Alchemy",
    ["Schmiedekunst"]     = "Interface\\Icons\\Trade_BlackSmithing",
    ["Blacksmithing"]     = "Interface\\Icons\\Trade_BlackSmithing",
    ["Verzauberkunst"]    = "Interface\\Icons\\Trade_Engraving",
    ["Enchanting"]        = "Interface\\Icons\\Trade_Engraving",
    ["Ingenieurskunst"]   = "Interface\\Icons\\Trade_Engineering",
    ["Engineering"]       = "Interface\\Icons\\Trade_Engineering",
    ["Lederverarbeitung"] = "Interface\\Icons\\Trade_LeatherWorking",
    ["Leatherworking"]    = "Interface\\Icons\\Trade_LeatherWorking",
    ["Schneidern"]        = "Interface\\Icons\\Trade_Tailoring",
    ["Schneiderei"]       = "Interface\\Icons\\Trade_Tailoring",
    ["Tailoring"]         = "Interface\\Icons\\Trade_Tailoring",
    ["Bergbau"]           = "Interface\\Icons\\Trade_Mining",
    ["Mining"]            = "Interface\\Icons\\Trade_Mining",
    ["Kräuterkunde"]      = "Interface\\Icons\\Trade_Herbalism",
    ["Herbalism"]         = "Interface\\Icons\\Trade_Herbalism",
    ["Kürschnerei"]       = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    ["Skinning"]          = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    ["Juwelenschleifen"]  = "Interface\\Icons\\INV_Misc_Gem_01",
    ["Jewelcrafting"]     = "Interface\\Icons\\INV_Misc_Gem_01",
    ["Kochkunst"]         = "Interface\\Icons\\INV_Misc_Food_15",
    ["Kochen"]            = "Interface\\Icons\\INV_Misc_Food_15",
    ["Cooking"]           = "Interface\\Icons\\INV_Misc_Food_15",
    ["Erste Hilfe"]       = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    ["First Aid"]         = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    ["Angeln"]            = "Interface\\Icons\\Trade_Fishing",
    ["Fishing"]           = "Interface\\Icons\\Trade_Fishing",
    ["Schlösserknacken"]  = "Interface\\Icons\\Spell_Nature_MoonKey",
    ["Lockpicking"]       = "Interface\\Icons\\Spell_Nature_MoonKey",
}

local function GetClassicProfessionIcon(name)
    if not name then return "Interface\\Icons\\INV_Misc_QuestionMark" end
    return CLASSIC_PROF_ICONS[name] or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- =====================================================================
-- 2. DYNAMISCHER WÄHRUNGSSCANNER (RETAIL)
-- =====================================================================
local function GetDynamicCurrencyIDs()
    if not isRetail then return {} end
    if AUI.CurrencyCache and AUI.CurrencyCache.Catalyst then return AUI.CurrencyCache end
    AUI.CurrencyCache = AUI.CurrencyCache or {}

    -- Suchbegriffe je Waehrung: englisch fest, weitere Sprachen ueber die Locales (durch ";" getrennt)
    local function NameHas(n, key, english)
        if string.find(n, english, 1, true) then return true end
        for frag in string.gmatch(string.lower(L[key] or ""), "[^;]+") do
            if frag ~= "" and string.find(n, frag, 1, true) then return true end
        end
        return false
    end
    local function ParseCurrencyName(curID, name)
        local n = string.lower(name)
        if NameHas(n, "CURRENCY_MATCH_SHARD", "coffer key shard") then AUI.CurrencyCache.Shard = curID
        elseif NameHas(n, "CURRENCY_MATCH_KEY", "restored coffer key") or NameHas(n, "CURRENCY_MATCH_KEY_SHORT", "coffer key") then AUI.CurrencyCache.Key = curID
        elseif NameHas(n, "CURRENCY_MATCH_CREST_VET", "veteran's dawning crest") then AUI.CurrencyCache.CrestVet = curID
        elseif NameHas(n, "CURRENCY_MATCH_CREST_CHAMP", "champion's dawning crest") then AUI.CurrencyCache.CrestChamp = curID
        elseif NameHas(n, "CURRENCY_MATCH_CREST_HERO", "hero's dawning crest") then AUI.CurrencyCache.CrestHero = curID
        elseif NameHas(n, "CURRENCY_MATCH_CREST_MYTH", "mythic dawning crest") then AUI.CurrencyCache.CrestMyth = curID
        elseif NameHas(n, "CURRENCY_MATCH_CATALYST", "catalyst") or string.find(n, "manaflux", 1, true) then
            if not AUI.CurrencyCache.Catalyst or curID > AUI.CurrencyCache.Catalyst then
                AUI.CurrencyCache.Catalyst = curID
            end
        end
    end

    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize then
        local listSize = C_CurrencyInfo.GetCurrencyListSize()
        for i = 1, listSize do
            local link = C_CurrencyInfo.GetCurrencyListLink(i)
            if link then
                local curID = tonumber(string.match(link, "currency:(%d+)"))
                if curID then
                    local info = C_CurrencyInfo.GetCurrencyInfo(curID)
                    if info and info.name then ParseCurrencyName(curID, info.name) end
                end
            end
        end
    end

    if not AUI.CurrencyCache.CrestVet then
        for i = 2800, 3600 do
            local info = C_CurrencyInfo.GetCurrencyInfo(i)
            if info and info.name then ParseCurrencyName(i, info.name) end
        end
    end

    if not AUI.CurrencyCache.Key then AUI.CurrencyCache.Key = 3028 end
    if not AUI.CurrencyCache.Shard then AUI.CurrencyCache.Shard = 3027 end
    if not AUI.CurrencyCache.Catalyst then AUI.CurrencyCache.Catalyst = 3116 end

    return AUI.CurrencyCache
end

-- =====================================================================
-- 3. HILFSFUNKTIONEN & ROLLEN-ERKENNUNG (CLASSIC HEURISTIK)
-- =====================================================================
local function DetectClassicRole(class, t1, t2, t3)
    if class == "MAGE" or class == "WARLOCK" or class == "ROGUE" or class == "HUNTER" then
        return "DPS"
    elseif class == "WARRIOR" then
        if (t3 or 0) > (t1 or 0) and (t3 or 0) > (t2 or 0) and (t3 or 0) > 0 then
            return "Tank"
        else
            return "DPS"
        end
    elseif class == "PALADIN" then
        if (t1 or 0) >= (t2 or 0) and (t1 or 0) >= (t3 or 0) and (t1 or 0) > 0 then
            return "Heal"
        elseif (t2 or 0) >= (t1 or 0) and (t2 or 0) >= (t3 or 0) and (t2 or 0) > 0 then
            return "Tank"
        else
            return "DPS"
        end
    elseif class == "PRIEST" then
        if (t3 or 0) > (t1 or 0) and (t3 or 0) > (t2 or 0) and (t3 or 0) > 0 then
            return "DPS"
        else
            return "Heal"
        end
    elseif class == "SHAMAN" then
        if (t3 or 0) > (t1 or 0) and (t3 or 0) > (t2 or 0) and (t3 or 0) > 0 then
            return "Heal"
        else
            return "DPS"
        end
    elseif class == "DRUID" then
        if (t3 or 0) >= (t1 or 0) and (t3 or 0) >= (t2 or 0) and (t3 or 0) > 0 then
            return "Heal"
        elseif (t1 or 0) > (t2 or 0) and (t1 or 0) > (t3 or 0) and (t1 or 0) > 0 then
            return "DPS"
        elseif (t2 or 0) > 0 then
            return "Tank"
        else
            return "DPS"
        end
    end
    return "DPS"
end

local function GetForeverTalentData(class)
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return "-", "DPS" end
    local configID = C_ClassTalents.GetActiveConfigID()
    local config = configID and C_Traits.GetConfigInfo(configID)
    if not config or not config.treeIDs then return "-", "DPS" end
    local pointsByTree = {}
    for _, treeID in ipairs(config.treeIDs) do
        local points, info = 0, C_Traits.GetTreeInfo and C_Traits.GetTreeInfo(configID, treeID)
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            if node then points = points + (node.ranksPurchased or node.activeRank or node.currentRank or 0) end
        end
        local title = string.lower((info and (info.titleText or info.name)) or "")
        pointsByTree[#pointsByTree+1] = {points=points,title=title}
    end
    -- Classic class-tree order in this client can differ from retail IDs; normalize Paladin by tree name.
    local counts = {0, 0, 0}
    if class == "PALADIN" then
        for _, t in ipairs(pointsByTree) do
            if t.title:find("holy",1,true) or t.title:find("heilig",1,true) then counts[1]=t.points
            elseif t.title:find("protection",1,true) or t.title:find("schutz",1,true) then counts[2]=t.points
            elseif t.title:find("retribution",1,true) or t.title:find("vergelt",1,true) then counts[3]=t.points end
        end
        -- If this client exposes no tree titles, fall back to its known legacy layout: Protection/Holy/Retribution.
        if counts[1] == 0 and counts[2] == 0 and counts[3] == 0 then
            counts[1] = pointsByTree[2] and pointsByTree[2].points or 0
            counts[2] = pointsByTree[1] and pointsByTree[1].points or 0
            counts[3] = pointsByTree[3] and pointsByTree[3].points or 0
        end
    else
        for i=1, math.min(3,#pointsByTree) do counts[i]=pointsByTree[i].points end
    end
    -- Rolle nach dem Baum mit den meisten Punkten (nicht "irgendein Punkt in Schutz = Tank")
    local role = DetectClassicRole(class, counts[1], counts[2], counts[3])
    return string.format("%d / %d / %d", counts[1], counts[2], counts[3]), role
end

-- Verteilung "a / b / c" und Rolle aus den aufgeteilten Baeumen (wie auf der Talente-Seite)
local function SpecFromTrees(class, trees)
    if not (trees and #trees >= 3) then return nil end
    local c = {}
    for i = 1, 3 do
        local spent = 0
        for _, n in ipairs(trees[i].nodes or {}) do spent = spent + (n.rank or 0) end
        c[i] = math.max(spent, trees[i].spent or 0)
    end
    local role = (c[1] + c[2] + c[3] > 0) and DetectClassicRole(class, c[1], c[2], c[3]) or "DPS"
    return string.format("%d / %d / %d", c[1], c[2], c[3]), role
end
AUI.AltSpecFromTrees = SpecFromTrees

local function GetCurrencyAmount(id)
    if not id or not C_CurrencyInfo or not C_CurrencyInfo.GetCurrencyInfo then return 0 end
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    return info and info.quantity or 0
end

local function GetCurrencyDetails(id)
    if not id or not C_CurrencyInfo or not C_CurrencyInfo.GetCurrencyInfo then return 0, 0, 0 end
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    if not info then return 0, 0, 0 end
    local qty = info.quantity or 0
    local maxQty = info.maxQuantity or 0
    
    if maxQty == 0 and info.maxWeeklyQuantity and info.maxWeeklyQuantity > 0 then
        maxQty = info.maxWeeklyQuantity
    end
    
    local earned = info.useTotalEarnedForMaxQty and info.totalEarned or info.quantityEarnedThisWeek or qty
    return qty, earned, maxQty
end

local function GetCurrencyIcon(id)
    if not id then return 134400 end
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        return info and info.iconFileID or 134400
    end
    return 134400
end

local function FormatGold(money)
    money = money or 0
    local g = math.floor(money / 10000)
    local sv = math.floor((money % 10000) / 100)
    -- Gold und Silber (Kupfer ist in der Uebersicht unerheblich)
    return BreakUpLargeNumbers(g) .. " |TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t  "
        .. sv .. " |TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t"
end

-- Ruleset (Forever): Normal (PvE), PvP, Rollenspiel, Hardcore. Forever hat pro Ruleset einen Realm.
-- Erkennung: Hardcore ueber die Spielregeln des Clients, sonst ueber den Realmnamen.
-- Abweichungen lassen sich pro Realm festlegen: /auiruleset pve | pvp | rp | hc
local RULESET_STYLE = {
    NORMAL = { label = "PvE",      color = "ff3fd03f" },
    PVP    = { label = "PvP",      color = "ffff4040" },
    RP     = { label = "RP",       color = "ffb070ff" },
    HC     = { label = "Hardcore", color = "ffff8c1a" },
}

local function DetectRuleset(realm)
    local db = AUI.AltDB
    if db and db.RulesetOverride and db.RulesetOverride[realm] then return db.RulesetOverride[realm] end
    if C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() then return "HC" end
    local r = string.upper(realm or "")
    if r:find("HARDCORE") or r:find("%f[%w]HC%f[%W]") then return "HC" end
    if r:find("PVP") then return "PVP" end
    if r:find("ROLEPLAY") or r:find("%f[%w]RP%f[%W]") then return "RP" end
    return "NORMAL"
end

local function FormatRuleset(key)
    local st = RULESET_STYLE[key or "NORMAL"] or RULESET_STYLE.NORMAL
    return "|c" .. st.color .. L[st.label] .. "|r"
end

SLASH_AUIRULESET1 = "/auiruleset"
SlashCmdList.AUIRULESET = function(msg)
    local map = { pve = "NORMAL", normal = "NORMAL", pvp = "PVP", rp = "RP", hc = "HC", hardcore = "HC", auto = false }
    local key = map[string.lower(msg or "")]
    local realm = GetRealmName()
    if key == nil then
        E:Print("|cff00ffd2A-UI:|r /auiruleset pve | pvp | rp | hc | auto")
        return
    end
    AUI.AltDB.RulesetOverride = AUI.AltDB.RulesetOverride or {}
    AUI.AltDB.RulesetOverride[realm] = key or nil
    for _, data in pairs(AUI.AltDB.Characters or {}) do
        if data.realm == realm then data.ruleset = DetectRuleset(realm) end
    end
    E:Print(string.format("|cff00ffd2A-UI:|r %s: %s", realm, FormatRuleset(DetectRuleset(realm))))
    if AUI.UpdateAltUI then AUI:UpdateAltUI() end
end

local function FormatPlayed(seconds)
    if not seconds or seconds == 0 then return "-" end
    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    if d > 0 then
        return string.format("%dd %dh", d, h)
    else
        return string.format("%dh", h)
    end
end

local function GetClassHexColor(class)
    local color = E:ClassColor(class) or RAID_CLASS_COLORS[class]
    if color then
        return string.format("%02x%02x%02x", color.r * 255, color.g * 255, color.b * 255)
    end
    return "ffffff"
end

-- =====================================================================
-- 4. DATENBANK & TRACKING
-- =====================================================================
function AUI:InitAltDatabase()
    if not _G["ElvUI_AUIDB"] then _G["ElvUI_AUIDB"] = {} end
    local DB = _G["ElvUI_AUIDB"]
    DB.Alts = DB.Alts or {}
    DB.Alts.Characters = DB.Alts.Characters or {}
    DB.Alts.WarbandGold = DB.Alts.WarbandGold or 0
    
    AUI.AltDB = DB.Alts
end

-- Primaerberufe in der Sprache des Clients: Name des Berufszaubers = Name der Fertigkeit.
-- Berufe ohne passenden Zauber (Kraeuterkunde, Inschriftenkunde) ueber Suchbegriffe aus den Locales.
local PRIMARY_PROF_SPELLS = { 2259, 2018, 7411, 4036, 2108, 3908, 2575, 8613, 25229, 45357 }
local primaryProfNames
local function IsPrimaryProfessionName(profName)
    if not primaryProfNames then
        primaryProfNames = {}
        for _, id in ipairs(PRIMARY_PROF_SPELLS) do
            local n = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id))
            if n and n ~= "" then primaryProfNames[string.lower(n)] = true end
        end
        for _, en in ipairs({ "alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring",
                              "mining", "skinning", "jewelcrafting", "herbalism", "inscription" }) do
            primaryProfNames[en] = true
        end
        for frag in string.gmatch(string.lower(L["PROF_PRIMARY_EXTRA"] or ""), "[^;]+") do
            if frag ~= "" then primaryProfNames[frag] = true end
        end
    end
    return primaryProfNames[string.lower(profName)] or false
end

-- Ruf aller bekannten Fraktionen einlesen. Eingeklappte Gruppen werden kurz aufgeklappt
-- und danach wieder eingeklappt, damit nichts fehlt.
local function ReadReputations()
    if InCombatLockdown() then return nil end
    if ReputationFrame and ReputationFrame:IsShown() then return nil end
    local useC = C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex
    local numF = useC and C_Reputation.GetNumFactions or GetNumFactions
    if not numF then return nil end
    local function info(i)
        if useC then
            local d = C_Reputation.GetFactionDataByIndex(i)
            if not d then return nil end
            return d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding,
                   d.isHeader, d.isCollapsed, d.isHeaderWithRep, d.isChild
        end
        local name, _, standing, bMin, bMax, val, _, _, isHeader, isCollapsed, hasRep, _, isChild = GetFactionInfo(i)
        return name, standing, bMin, bMax, val, isHeader, isCollapsed, hasRep, isChild
    end
    -- Auf- und Zuklappen loest selbst UPDATE_FACTION aus: das ignorieren, sonst endlose Schleife
    AUI.repReading = true
    C_Timer.After(1, function() AUI.repReading = false end)
    local expand = (useC and C_Reputation.ExpandFactionHeader) or ExpandFactionHeader
    local collapse = (useC and C_Reputation.CollapseFactionHeader) or CollapseFactionHeader
    -- aufklappen
    local collapsed = {}
    local i, guard = 1, 0
    while i <= (numF() or 0) and guard < 500 do
        guard = guard + 1
        local name, _, _, _, _, isHeader, isCollapsed = info(i)
        if isHeader and isCollapsed and expand then
            collapsed[name] = true
            expand(i)
        end
        i = i + 1
    end
    -- lesen
    local reps, header = {}, nil
    for j = 1, (numF() or 0) do
        local name, standing, bMin, bMax, val, isHeader, _, hasRep = info(j)
        if name then
            if isHeader then header = name end
            if (not isHeader or hasRep) and standing then
                table.insert(reps, { name = name, group = (not isHeader) and header or nil, standing = standing,
                                     cur = (val or 0) - (bMin or 0), max = (bMax or 0) - (bMin or 0) })
            end
        end
    end
    -- wieder einklappen (von hinten, damit die Positionen stimmen)
    if collapse then
        for j = (numF() or 0), 1, -1 do
            local name, _, _, _, _, isHeader, isCollapsed = info(j)
            if isHeader and not isCollapsed and collapsed[name] then collapse(j) end
        end
    end
    return reps
end

-- =====================================================================
-- LEGACY (Forever): vergebene Punkte je Charakter
-- Forever hat (noch) keine dokumentierte Schnittstelle dafuer. Die Legacy-Baeume laufen sehr
-- wahrscheinlich ueber Blizzards Talentsystem fuer Zusatzbaeume (C_Traits). A-UI sucht dort eine
-- Konfiguration, deren Name nach "Legacy" klingt, oder nimmt die per /auilegacy use <ID> gewaehlte.
-- =====================================================================
local function LegacyNameMatch(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    if n:find("legacy", 1, true) then return true end
    for term in string.gmatch(string.lower(L["ALTS_LEGACY_MATCH"] or ""), "[^;]+") do
        if term ~= "" and n:find(term, 1, true) then return true end
    end
    return false
end

local function ScanTraitSystems()
    local found = {}
    if not (C_Traits and C_Traits.GetConfigIDBySystemID and C_Traits.GetConfigInfo) then return found end
    for sys = 1, 300 do
        local ok, cfg = pcall(C_Traits.GetConfigIDBySystemID, sys)
        if ok and cfg and cfg ~= 0 then
            local ok2, info = pcall(C_Traits.GetConfigInfo, cfg)
            table.insert(found, { system = sys, config = cfg, info = ok2 and info or nil })
        end
    end
    return found
end

local function TraitEntryNameIcon(cfg, entryID)
    local okE, ei = pcall(C_Traits.GetEntryInfo, cfg, entryID)
    if not (okE and ei and ei.definitionID) then return nil end
    local okD, di = pcall(C_Traits.GetDefinitionInfo, ei.definitionID)
    if not (okD and di) then return nil end
    local sid = di.spellID or di.overriddenSpellID
    local name, icon = di.overrideName, di.overrideIcon
    if not name and sid then
        if C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(sid) elseif GetSpellInfo then name = GetSpellInfo(sid) end
    end
    if not icon and sid then
        if C_Spell and C_Spell.GetSpellTexture then icon = C_Spell.GetSpellTexture(sid) elseif GetSpellTexture then icon = GetSpellTexture(sid) end
    end
    return name, icon, sid
end

local function ReadTraitConfig(cfg, info)
    local trees, spent, available = {}, 0, nil
    for ti, treeID in ipairs(info.treeIDs or {}) do
        local tree = { index = ti, id = treeID, perks = {}, nodes = {}, spent = 0 }
        if C_Traits.GetTreeCurrencyInfo and not available then
            local okC, cur = pcall(C_Traits.GetTreeCurrencyInfo, cfg, treeID, false)
            if okC and type(cur) == "table" and cur[1] then available = cur[1].quantity end
        end
        local okN, nodes = pcall(C_Traits.GetTreeNodes, treeID)
        -- Manche Clients markieren alle Knoten als unsichtbar: dann alle verwenden
        local anyVisible = false
        for _, nodeID in ipairs(okN and nodes or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, cfg, nodeID)
            if okI and ni and ni.ID and ni.ID ~= 0 and ni.isVisible ~= false then anyVisible = true break end
        end
        for _, nodeID in ipairs(okN and nodes or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, cfg, nodeID)
            if okI and ni and ni.ID and ni.ID ~= 0 and (ni.isVisible ~= false or not anyVisible) then
                local rank = ni.ranksPurchased or ni.activeRank or ni.currentRank or 0
                local entryID = (ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1])
                local name, icon, sid
                if entryID then name, icon, sid = TraitEntryNameIcon(cfg, entryID) end
                local edges = {}
                for _, e in ipairs(ni.visibleEdges or {}) do if e.targetNode then table.insert(edges, e.targetNode) end end
                local node = { id = nodeID, name = name or ("#" .. nodeID), icon = icon, spell = sid, rank = rank,
                               max = ni.maxRanks or 1, x = ni.posX or 0, y = ni.posY or 0, edges = edges, sub = ni.subTreeID }
                table.insert(tree.nodes, node)
                if rank > 0 then
                    table.insert(tree.perks, node)
                    tree.spent = tree.spent + rank
                end
            end
        end
        spent = spent + tree.spent
        if #tree.nodes > 0 then table.insert(trees, tree) end
    end
    return { spent = spent, available = available, trees = trees, name = info.name }
end

-- In Forever ist der Vermaechtnisbaum Talent-Zusatzsystem 45 (per /auilegacy ermittelt, ohne Namen).
local LEGACY_SYSTEM_ID = 45

local function ReadLegacy()
    if not (C_Traits and C_Traits.GetConfigIDBySystemID) then return nil end
    local chosen = (AUI.AltDB and AUI.AltDB.LegacySystemID) or LEGACY_SYSTEM_ID
    -- direkt ueber die System-ID
    local ok, cfg = pcall(C_Traits.GetConfigIDBySystemID, chosen)
    if ok and cfg and cfg ~= 0 then
        local okI, info = pcall(C_Traits.GetConfigInfo, cfg)
        if okI and info then
            local okR, res = pcall(ReadTraitConfig, cfg, info)
            if okR then return res end
        end
    end
    -- Rueckfall: ein System, dessen Name nach "Legacy" klingt
    for _, sys in ipairs(ScanTraitSystems()) do
        if sys.info and LegacyNameMatch(sys.info.name) then
            local okR, res = pcall(ReadTraitConfig, sys.config, sys.info)
            if okR then return res end
        end
    end
    return nil
end

-- Baumnamen aus Blizzards Vermaechtnis-Fenster merken: Solange es offen ist, wird der Titel des
-- gerade gezeigten Baums (groesste Schrift ohne Ziffern) der Baum-ID zugeordnet.
local function CaptureLegacyTreeName()
    local frame = _G.LegacySystemFrame
    local page = frame and frame.TreePage
    if not (page and page:IsVisible()) then return end
    local treeID
    for _, src in ipairs({ page, page.LegacyTreeTraitPanel or page }) do
        if src and src.GetTalentTreeID then
            local ok, id = pcall(src.GetTalentTreeID, src)
            if ok and id then treeID = id break end
        end
    end
    if not treeID then return end
    local best, bestSize
    local function scan(obj, depth)
        if depth > 3 or not obj then return end
        if obj.GetRegions then
            for _, r in ipairs({ obj:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() then
                    local t = r:GetText()
                    if type(t) == "string" and t ~= "" and not t:find("%d") and #t <= 30 then
                        local _, size = r:GetFont()
                        if size and (not bestSize or size > bestSize) then best, bestSize = t, size end
                    end
                end
            end
        end
        if obj.GetChildren then
            for _, c in ipairs({ obj:GetChildren() }) do
                if c:IsVisible() and c ~= page.LegacyTreeTraitPanel then scan(c, depth + 1) end
            end
        end
    end
    pcall(scan, page, 0)
    if best then
        AUI.AltDB.LegacyTreeNames = AUI.AltDB.LegacyTreeNames or {}
        AUI.AltDB.LegacyTreeNames[treeID] = best
    end
end

do
    local ticker
    local w = CreateFrame("Frame")
    w:RegisterEvent("ADDON_LOADED")
    w:SetScript("OnEvent", function()
        local frame = _G.LegacySystemFrame
        if frame and not frame.auiHooked then
            frame:HookScript("OnShow", function()
                if ticker then ticker:Cancel() end
                ticker = C_Timer.NewTicker(0.5, function()
                    if not frame:IsShown() then ticker:Cancel(); ticker = nil return end
                    CaptureLegacyTreeName()
                end)
            end)
            frame.auiHooked = true
        end
    end)
end

-- Diagnose: /auitalents (Talentbaum des aktuellen Charakters)
local MarkUnpositioned   -- wird weiter unten definiert
SLASH_AUITALENTS1 = "/auitalents"
SlashCmdList.AUITALENTS = function()
    E:Print("|cff00ffd2A-UI:|r Talent-Diagnose")
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID) then E:Print("  C_ClassTalents fehlt") return end
    local cfg = C_ClassTalents.GetActiveConfigID()
    E:Print("  Aktive Konfig: " .. tostring(cfg))
    local info = cfg and C_Traits.GetConfigInfo(cfg)
    if not info then E:Print("  Keine Konfig-Info") return end
    E:Print("  Baeume: " .. #(info.treeIDs or {}))
    for _, treeID in ipairs(info.treeIDs or {}) do
        local nodes = C_Traits.GetTreeNodes(treeID) or {}
        local vis, invis, ranks = 0, 0, 0
        for _, nodeID in ipairs(nodes) do
            local ni = C_Traits.GetNodeInfo(cfg, nodeID)
            if ni and ni.ID and ni.ID ~= 0 then
                if ni.isVisible == false then invis = invis + 1 else vis = vis + 1 end
                ranks = ranks + (ni.ranksPurchased or ni.activeRank or ni.currentRank or 0)
            end
        end
        local ti = C_Traits.GetTreeInfo and C_Traits.GetTreeInfo(cfg, treeID)
        E:Print(string.format("  Baum %d '%s': %d Knoten (%d sichtbar, %d unsichtbar), Raenge %d", treeID,
            tostring(ti and (ti.titleText or ti.name)), #nodes, vis, invis, ranks))
        -- Positionen: sichtbar/unsichtbar getrennt, gestapelte Stellen
        local posCount, zeroV, zeroI, minX, maxX = {}, 0, 0, nil, nil
        for _, nodeID in ipairs(nodes) do
            local ni = C_Traits.GetNodeInfo(cfg, nodeID)
            if ni and ni.ID and ni.ID ~= 0 then
                local x, y = ni.posX or 0, ni.posY or 0
                local k = x .. ":" .. y
                posCount[k] = (posCount[k] or 0) + 1
                if x == 0 and y == 0 then
                    if ni.isVisible == false then zeroI = zeroI + 1 else zeroV = zeroV + 1 end
                else
                    minX = math.min(minX or x, x); maxX = math.max(maxX or x, x)
                end
            end
        end
        local stacks = {}
        for k, c in pairs(posCount) do if c >= 3 then stacks[#stacks + 1] = k .. " (" .. c .. "x)" end end
        E:Print(string.format("  Positionen: 0/0 sichtbar %d, 0/0 unsichtbar %d, X von %s bis %s", zeroV, zeroI, tostring(minX), tostring(maxX)))
        E:Print("  Gestapelt: " .. (#stacks > 0 and table.concat(stacks, ", ") or "keine"))
        -- Ausreisser (Abstand zum naechsten Knoten > 4x Median)
        local list = {}
        for _, nodeID in ipairs(nodes) do
            local ni = C_Traits.GetNodeInfo(cfg, nodeID)
            if ni and ni.ID and ni.ID ~= 0 then list[#list + 1] = { id = nodeID, x = ni.posX or 0, y = ni.posY or 0 } end
        end
        MarkUnpositioned(list)
        local iso = {}
        for _, n in ipairs(list) do if n.isolated then iso[#iso + 1] = string.format("%d (%d/%d)", n.id, n.x, n.y) end end
        E:Print("  Ausreisser: " .. (#iso > 0 and table.concat(iso, ", ") or "keine"))
        -- Unterbaum-IDs
        local subs = {}
        for _, nodeID in ipairs(nodes) do
            local ni = C_Traits.GetNodeInfo(cfg, nodeID)
            local sid = ni and ni.subTreeID
            if sid and sid ~= 0 then subs[sid] = (subs[sid] or 0) + 1 end
        end
        local sl = {}
        for k, c in pairs(subs) do sl[#sl + 1] = k .. "=" .. c end
        E:Print("  Unterbaeume: " .. (#sl > 0 and table.concat(sl, ", ") or "keine"))
    end
    local r = AUI.lastTalentRead
    if r then E:Print(string.format("  Letztes Einlesen: ok=%s, gelesen %d Baeume%s", tostring(r.ok), r.read or 0, r.err and (", Fehler: " .. r.err) or "")) end
    local d = AUI.CurrentCharKey and AUI.AltDB.Characters[AUI.CurrentCharKey]
    E:Print("  Gespeichert: " .. ((d and d.talentTrees) and (#d.talentTrees .. " Baeume") or "nichts"))
    for label, err in pairs(AUI.altStepErrors or {}) do E:Print("  Fehler (" .. label .. "): " .. err) end
end

-- Diagnose: /auilegacy  |  /auilegacy use <System-ID>  |  /auilegacy auto
SLASH_AUILEGACY1 = "/auilegacy"
SlashCmdList.AUILEGACY = function(msg)
    local cmd, arg = (msg or ""):match("^(%S*)%s*(.-)$")
    if cmd == "use" and tonumber(arg) then
        AUI.AltDB.LegacySystemID = tonumber(arg)
        E:Print("|cff00ffd2A-UI:|r Legacy-System-ID = " .. arg)
        return
    elseif cmd == "auto" then
        AUI.AltDB.LegacySystemID = nil
        E:Print("|cff00ffd2A-UI:|r Legacy: automatische Erkennung")
        return
    end
    E:Print("|cff00ffd2A-UI:|r Legacy-Diagnose")
    local names = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and (k:find("^C_") and k:lower():find("legacy")) and type(v) == "table" then
            table.insert(names, k)
        end
    end
    E:Print("  Namensraeume mit 'Legacy': " .. (#names > 0 and table.concat(names, ", ") or "keine"))
    local systems = ScanTraitSystems()
    if #systems == 0 then E:Print("  Keine Talent-Zusatzsysteme (C_Traits) gefunden.") end
    for _, sys in ipairs(systems) do
        local info = sys.info or {}
        local res = info.treeIDs and select(2, pcall(ReadTraitConfig, sys.config, info))
        E:Print(string.format("  System %d: Konfig %d, Name '%s', Baeume %d, vergeben %s%s", sys.system, sys.config,
            tostring(info.name), #(info.treeIDs or {}), type(res) == "table" and tostring(res.spent) or "?",
            (sys.system == ((AUI.AltDB and AUI.AltDB.LegacySystemID) or LEGACY_SYSTEM_ID) or LegacyNameMatch(info.name)) and "  <- verwendet" or ""))
    end
end

-- Verzauberung eines angelegten Gegenstands. Nur wenn der Link eine Verzauberungs-ID traegt,
-- wird der Tooltip nach der gruenen Verzauberungszeile durchsucht.
local enchTip
local function SlotEnchant(slot, link)
    local enchantID = link and link:match("item:%d+:(%d*)")
    if not enchantID or enchantID == "" or enchantID == "0" then return nil end
    if AUI.GetSlotEnchant then
        local ok, txt = pcall(AUI.GetSlotEnchant, slot, link)
        if ok and txt and txt ~= "" then return txt end
    end
    if not enchTip then enchTip = CreateFrame("GameTooltip", "AUI_AltEnchantScanner", nil, "GameTooltipTemplate") end
    enchTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    enchTip:ClearLines()
    if not enchTip:SetInventoryItem("player", slot) then enchTip:Hide() return nil end
    local skip = { ITEM_SPELL_TRIGGER_ONEQUIP, ITEM_SPELL_TRIGGER_ONUSE, ITEM_SPELL_TRIGGER_ONPROC, "Equip:", "Use:", "Anlegen:", "Benutzen:" }
    local result
    for i = 2, enchTip:NumLines() do
        local fs = _G["AUI_AltEnchantScannerTextLeft" .. i]
        local text = fs and fs:GetText()
        if text and text ~= "" then
            local r, g, b = fs:GetTextColor()
            local isGreen = g and g > 0.65 and (r or 1) < 0.4 and (b or 1) < 0.4
            local skipLine = false
            for _, pre in ipairs(skip) do
                if pre and text:sub(1, #pre) == pre then skipLine = true break end
            end
            if text:find("^%(%d+%)") or text:find("^Set:") then skipLine = true end   -- Set-Boni
            if isGreen and not skipLine then
                result = text:gsub("^" .. (ENCHANTED_TOOLTIP_LINE and ENCHANTED_TOOLTIP_LINE:gsub("%%s", "") or "Enchanted: "), "")
                break
            end
        end
    end
    enchTip:Hide()
    return result
end

-- Fuehrt einen Sammelschritt abgesichert aus: Ergebnis nur bei Erfolg, sonst Fehler merken
local function SafeStep(label, fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    AUI.altStepErrors = AUI.altStepErrors or {}
    AUI.altStepErrors[label] = tostring(res)
    return nil
end

-- Spezialisierungs-Namen (links nach rechts). Classic-Spezialisierungen stehen je Klasse fest;
-- Blizzards Abfrage liefert in Forever nur teilweise brauchbare Namen.
local SPEC_KEYS = {
    WARRIOR = { "SPEC_ARMS", "SPEC_FURY", "SPEC_PROTECTION" },
    PALADIN = { "SPEC_HOLY", "SPEC_PROTECTION", "SPEC_RETRIBUTION" },
    HUNTER  = { "SPEC_BEASTMASTERY", "SPEC_MARKSMANSHIP", "SPEC_SURVIVAL" },
    ROGUE   = { "SPEC_ASSASSINATION", "SPEC_COMBAT", "SPEC_SUBTLETY" },
    PRIEST  = { "SPEC_DISCIPLINE", "SPEC_HOLY", "SPEC_SHADOW" },
    SHAMAN  = { "SPEC_ELEMENTAL", "SPEC_ENHANCEMENT", "SPEC_RESTORATION" },
    MAGE    = { "SPEC_ARCANE", "SPEC_FIRE", "SPEC_FROST" },
    WARLOCK = { "SPEC_AFFLICTION", "SPEC_DEMONOLOGY", "SPEC_DESTRUCTION" },
    DRUID   = { "SPEC_BALANCE", "SPEC_FERAL", "SPEC_RESTORATION" },
}

local function SpecNames()
    local _, class = UnitClass("player")
    local keys = SPEC_KEYS[class]
    if keys then
        return { L[keys[1]], L[keys[2]], L[keys[3]] }
    end
    local names = {}
    for i = 1, 3 do
        local n
        if C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo then
            local ok, _, nm = pcall(C_SpecializationInfo.GetSpecializationInfo, i)
            if ok then n = nm end
        end
        if not n and GetSpecializationInfo then
            local ok, _, nm = pcall(GetSpecializationInfo, i)
            if ok then n = nm end
        end
        if not n and GetTalentTabInfo then
            local ok, a, b = pcall(GetTalentTabInfo, i)
            if ok then n = (type(a) == "number") and b or a end
        end
        names[i] = n
    end
    return names
end

-- Forever legt alle drei Spezialisierungen in EINEN Baum: hier in drei Spalten aufteilen.
-- Zuerst ueber die Unterbaum-ID, sonst ueber die zwei groessten Luecken in der X-Position.
-- Knoten ohne echte Position: 0/0 oder ein Haufen von 3+ Knoten auf (fast) derselben Stelle.
-- Toleranz = ein Drittel des typischen Abstands zwischen benachbarten Talenten (Median).
-- So funktioniert es unabhaengig davon, wie weit die Baeume auseinanderliegen (Jaeger: X bis ~100000).
MarkUnpositioned = function(nodes)
    local pts = {}
    for _, n in ipairs(nodes) do
        if not (n.x == 0 and n.y == 0) then pts[#pts + 1] = n end
    end
    local nn, nnOf = {}, {}
    for i, a in ipairs(pts) do
        local best
        for j, b in ipairs(pts) do
            if i ~= j then
                local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
                if d > 0 and (not best or d < best) then best = d end
            end
        end
        if best then nn[#nn + 1] = best; nnOf[a] = best end
    end
    table.sort(nn)
    local median = nn[math.max(1, math.floor(#nn / 2))] or 1
    -- Ausreisser: weit von allen anderen entfernt (Blizzard zeigt solche Knoten nicht an)
    for _, a in ipairs(nodes) do
        a.isolated = (nnOf[a] or 0) > median * 4 or nil
    end
    local tol = median / 3
    local bad = 0
    for _, a in ipairs(nodes) do
        if a.x == 0 and a.y == 0 then
            a.nopos = true
        else
            local close = 0
            for _, b in ipairs(pts) do
                if b ~= a and math.abs(a.x - b.x) <= tol and math.abs(a.y - b.y) <= tol then close = close + 1 end
            end
            a.nopos = close >= 2
        end
        if a.nopos then bad = bad + 1 end
    end
    return bad
end

local function SplitTalentTree(tree)
    local _, class = UnitClass("player")
    MarkUnpositioned(tree.nodes)
    do
        local keep = {}
        for _, n in ipairs(tree.nodes) do if not n.isolated then keep[#keep + 1] = n end end
        tree = { id = tree.id, nodes = keep }
    end
    AUI.AltDB.TalentLayout = AUI.AltDB.TalentLayout or {}
    local layout = AUI.AltDB.TalentLayout[class]
    -- Knoten ohne Position (0/0): bei niedrigen Charakteren liefert der Client fuer gesperrte Baeume keine
    -- Positionen. Gemerkte Anordnung der Klasse verwenden, sonst diese Knoten weglassen.
    local complete = (MarkUnpositioned(tree.nodes) == 0)
    if not complete then
        local keep = {}
        for _, n in ipairs(tree.nodes) do
            local L2 = layout and layout[n.id]
            if n.nopos then
                if L2 then n.x, n.y, n.group, n.nopos = L2.x, L2.y, L2.g, nil; table.insert(keep, n) end
            else
                if L2 then n.group = L2.g end
                table.insert(keep, n)
            end
        end
        tree = { id = tree.id, nodes = keep }
    end
    -- gemerkte Gruppen-Zuordnung direkt verwenden
    if not complete and layout then
        local names = SpecNames()
        local out = {}
        for i = 1, 3 do out[i] = { id = tree.id * 10 + i, nodes = {}, spent = 0, title = names[i] } end
        for _, n in ipairs(tree.nodes) do
            local g = n.group or 1
            table.insert(out[g].nodes, n)
            out[g].spent = out[g].spent + (n.rank or 0)
        end
        return out
    end
    local groups = {}
    local subs, subOrder = {}, {}
    for _, n in ipairs(tree.nodes) do
        if n.sub and n.sub ~= 0 then
            if not subs[n.sub] then subs[n.sub] = {}; table.insert(subOrder, n.sub) end
            table.insert(subs[n.sub], n)
        end
    end
    if #subOrder >= 2 then
        for _, sid in ipairs(subOrder) do table.insert(groups, subs[sid]) end
    else
        local xs = {}
        for _, n in ipairs(tree.nodes) do xs[#xs + 1] = n.x end
        table.sort(xs)
        local gaps = {}
        for i = 2, #xs do gaps[#gaps + 1] = { gap = xs[i] - xs[i - 1], at = (xs[i] + xs[i - 1]) / 2 } end
        table.sort(gaps, function(a, b) return a.gap > b.gap end)
        local cuts = {}
        for i = 1, math.min(2, #gaps) do cuts[#cuts + 1] = gaps[i].at end
        table.sort(cuts)
        for i = 1, #cuts + 1 do groups[i] = {} end
        for _, n in ipairs(tree.nodes) do
            local gi = 1
            for ci, c in ipairs(cuts) do if n.x > c then gi = ci + 1 end end
            table.insert(groups[gi], n)
        end
    end
    -- links nach rechts sortieren (nach mittlerer X-Position)
    local function midX(g) local sum = 0 for _, n in ipairs(g) do sum = sum + n.x end return #g > 0 and sum / #g or 0 end
    table.sort(groups, function(a, b) return midX(a) < midX(b) end)
    local names = SpecNames()
    local out = {}
    local newLayout = complete and #groups == 3 and {} or nil
    for i, g in ipairs(groups) do
        local spent = 0
        for _, n in ipairs(g) do
            spent = spent + (n.rank or 0)
            if newLayout then newLayout[n.id] = { x = n.x, y = n.y, g = i } end
        end
        table.insert(out, { id = tree.id * 10 + i, nodes = g, spent = spent, title = names[i] })
    end
    if newLayout and class then AUI.AltDB.TalentLayout[class] = newLayout end
    return out
end
-- auch fuer den Talentplaner (gleiche Aufteilung inkl. gemerkter Anordnung bei niedrigen Charakteren)
AUI.SplitTalentTree = SplitTalentTree

-- TBC: klassisches Talentsystem (GetTalentInfo) in dasselbe Baumformat wie Forever umwandeln:
-- x = Spalte, y = Reihe, Kanten aus den Voraussetzungen
local function ReadClassicTalents(group)
    if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return nil end
    local trees = {}
    for t = 1, GetNumTalentTabs() do
        local a, b, c, d, e = GetTalentTabInfo(t)
        local title = (type(a) == "string") and a or b
        local tree = { index = t, id = t, title = title, nodes = {}, perks = {}, spent = 0 }
        local byPos = {}
        for i = 1, (GetNumTalents(t) or 0) do
            local name, icon, tier, col, rank, maxRank = GetTalentInfo(t, i, false, false, group)
            if name and tier and col then
                local node = { id = t * 1000 + i, name = name, icon = icon, rank = rank or 0, max = maxRank or 1,
                               x = col * 10, y = tier * 10, edges = {}, tab = t, index = i }
                table.insert(tree.nodes, node)
                byPos[tier .. ":" .. col] = node
                if node.rank > 0 then table.insert(tree.perks, node); tree.spent = tree.spent + node.rank end
            end
        end
        if GetTalentPrereqs then
            for _, node in ipairs(tree.nodes) do
                local pre = { GetTalentPrereqs(t, node.index, false, false, group) }
                for k = 1, #pre, 3 do
                    local src = byPos[tostring(pre[k]) .. ":" .. tostring(pre[k + 1])]
                    if src then table.insert(src.edges, node.id) end
                end
            end
        end
        if #tree.nodes > 0 then table.insert(trees, tree) end
    end
    return #trees > 0 and trees or nil
end
AUI.ReadClassicTalents = ReadClassicTalents

local function ReadClassTalents()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
        local group = GetActiveTalentGroup and GetActiveTalentGroup() or nil
        local trees = ReadClassicTalents(group)
        AUI.lastTalentRead = { ok = trees ~= nil, read = trees and #trees or 0 }
        return trees
    end
    local cfgID = C_ClassTalents.GetActiveConfigID()
    local cfgInfo = cfgID and C_Traits.GetConfigInfo(cfgID)
    if not cfgInfo then
        AUI.lastTalentRead = { ok = false, err = "keine Konfiguration", read = 0 }
        return nil
    end
    local res = ReadTraitConfig(cfgID, cfgInfo)
    local trees = res and res.trees or {}
    -- ein einziger Baum mit allen Spezialisierungen -> aufteilen
    if #trees == 1 then trees = SplitTalentTree(trees[1]) end
    AUI.lastTalentRead = { config = cfgID, trees = cfgInfo.treeIDs and #cfgInfo.treeIDs or 0, ok = true, read = #trees }
    return #trees > 0 and trees or nil
end

-- ---------------------------------------------------------------------
-- Inventar und Bank: Gegenstaende je Behaelter zusammengefasst (Item-ID -> Anzahl)
-- ---------------------------------------------------------------------
local CC = C_Container or {}
local function ContainerSlots(bag)
    local f = CC.GetContainerNumSlots or _G.GetContainerNumSlots
    if not f then return 0 end
    local ok, n = pcall(f, bag)
    return (ok and tonumber(n)) or 0
end

local function ContainerItem(bag, slot)
    if CC.GetContainerItemInfo then
        local ok, info = pcall(CC.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" then
            return info.itemID, info.hyperlink, info.iconFileID, info.stackCount, info.quality
        end
        return nil
    end
    if _G.GetContainerItemInfo then
        local ok, icon, count, _, quality, _, _, link, _, _, id = pcall(_G.GetContainerItemInfo, bag, slot)
        if ok and icon then return id, link, icon, count, quality end
    end
end

local function InventoryBags()
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local bags = {}
    for b = 0, last do bags[#bags + 1] = b end
    local key = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER
    if key then bags[#bags + 1] = key end
    return bags
end

local function BankBags()
    local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    local bags = { (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1 }
    for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do bags[#bags + 1] = b end
    return bags
end

local KEYRING_ID = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER or -2
local function ReadContainers(bags)
    local items, byID, used, total = {}, {}, 0, 0
    for _, bag in ipairs(bags) do
        local n = ContainerSlots(bag)
        total = total + n
        for slot = 1, n do
            local id, link, icon, count, q = ContainerItem(bag, slot)
            if id or link then
                used = used + 1
                local k = id or link
                local e = byID[k]
                if not e then
                    local name = link and link:match("%[(.-)%]")
                    e = { id = id, link = link, icon = icon, q = q or -1, n = 0, name = name, kr = (bag == KEYRING_ID) or nil }
                    byID[k] = e
                    items[#items + 1] = e
                end
                e.n = e.n + (count or 1)
            end
        end
    end
    if total == 0 then return nil end
    return { items = items, used = used, total = total, time = time() }
end

local bankOpen = false
local function UpdateBankData()
    if not bankOpen then return end
    local key = AUI.CurrentCharKey
    local entry = key and AUI.AltDB and AUI.AltDB.Characters[key]
    local data = ReadContainers(BankBags())
    if entry and data then entry.bank = data end
    if AUI.RefreshAltDetail then AUI:RefreshAltDetail() end
end
AUI.AltBankRefresh = UpdateBankData

local function UpdateCurrentAltInfo()
    if not AUI.AltDB then AUI:InitAltDatabase() end
    
    local name, surname = UnitName("player")
    if surname and surname ~= "" then name = name .. " " .. surname end
    local realm = GetRealmName()
    local charKey = name .. "-" .. realm
    
    local _, class = UnitClass("player")
    local level = UnitLevel("player")
    local gold = GetMoney()
    local faction = UnitFactionGroup("player") or "Neutral"
    
    local guildNameRaw, guildRankName = GetGuildInfo("player")
    local guildName = guildNameRaw or "-"
    local guildRank = guildRankName or "-"
    
    local ilvl = 0
    if GetAverageItemLevel then
        ilvl = math.floor(select(2, GetAverageItemLevel()) or select(1, GetAverageItemLevel()) or 0)
    end
    
    -- Forever: active trait config (the API reports the class tree, e.g. 1100).
    local specName, roleName = GetForeverTalentData(class)

    -- Berufe
    local p1Name, p1Icon, p1Skill, p1Max, p1Mod
    local p2Name, p2Icon, p2Skill, p2Max, p2Mod
    
    local found,seen={},{}
    local PRIMARY_PROFESSION_LINES = {
        [164]=true, -- Blacksmithing
        [165]=true, -- Leatherworking
        [171]=true, -- Alchemy
        [182]=true, -- Herbalism
        [186]=true, -- Mining
        [197]=true, -- Tailoring
        [202]=true, -- Engineering
        [333]=true, -- Enchanting
        [393]=true, -- Skinning
        [755]=true, -- Jewelcrafting
        [773]=true, -- Inscription
    }
    local function AddProfession(profName, skill, maximum, icon, skillLine)
        skill = tonumber(skill) or 0
        skillLine = tonumber(skillLine)
        local primary = skillLine and PRIMARY_PROFESSION_LINES[skillLine]
        if not primary and profName then
            primary = IsPrimaryProfessionName(profName)
        end
        if profName and profName ~= "" and skill > 0 and primary and not seen[profName] then
            seen[profName] = true
            found[#found+1] = {name=profName, skill=skill, max=tonumber(maximum) or 0, icon=icon or GetClassicProfessionIcon(profName)}
        end
    end
    -- Primary profession slots are authoritative: they only contain professions actually learned.
    -- Ignore empty/zero placeholders, which some Classic clients expose as phantom API entries.
    if GetProfessions and GetProfessionInfo then
        local ids = {GetProfessions()}
        for _, profIndex in ipairs(ids) do
            if profIndex then
                local profName, _, skill, maxSkill = GetProfessionInfo(profIndex)
                skill, maxSkill = tonumber(skill) or 0, tonumber(maxSkill) or 0
                if profName and profName ~= "" and (skill > 0 or maxSkill > 0) then
                    AddProfession(profName, skill, maxSkill)
                end
            end
        end
    end
    -- TradeSkillUI is only a fallback when primary slots are unavailable/empty;
    -- do not scan the general skill list, which can include stale or non-learned skills.
    if #found == 0 and C_TradeSkillUI and C_TradeSkillUI.GetAllProfessionTradeSkillLines and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        for _, skillLineID in pairs(C_TradeSkillUI.GetAllProfessionTradeSkillLines() or {}) do
            local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLineID)
            local profName = info and (info.professionName or info.parentProfessionName or info.name)
            local skill = info and tonumber(info.skillLevel or info.skill or info.currentSkillLevel) or 0
            local maximum = info and tonumber(info.maxSkillLevel or info.maxSkill or info.max) or 0
            if profName and profName ~= "" and (skill > 0 or maximum > 0) then
                AddProfession(profName, skill, maximum, info.icon or info.iconID)
            end
        end
    end
    table.sort(found,function(x,y) return tostring(x.name)<tostring(y.name) end)
    if found[1] then p1Name,p1Icon,p1Skill,p1Max=found[1].name,found[1].icon,found[1].skill,found[1].max end
    if found[2] then p2Name,p2Icon,p2Skill,p2Max=found[2].name,found[2].icon,found[2].skill,found[2].max end

    local cdb = AUI.AltDB.Characters[charKey] or {}

    -- Zusatzdaten fuer das Detailfenster
    local raceName, raceFile = UnitRace("player")
    local xp, xpMax = UnitXP("player") or 0, UnitXPMax("player") or 0
    local rested = GetXPExhaustion and GetXPExhaustion() or 0
    local zone = (GetRealZoneText and GetRealZoneText()) or GetZoneText() or ""
    local subZone = GetSubZoneText and GetSubZoneText() or ""
    local freeSlots, totalSlots = 0, 0
    local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    local getNum = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local free, family = getFree(bag)
        local num = getNum(bag) or 0
        if (family or 0) == 0 then
            freeSlots = freeSlots + (free or 0)
            totalSlots = totalSlots + num
        end
    end
    local riding, ridingMax
    if GetNumSkillLines and GetSkillLineInfo then
        local names = { riding = true, reiten = true }
        for term in string.gmatch(string.lower(L["ALTS_RIDING_MATCH"] or ""), "[^;]+") do names[term] = true end
        for i = 1, GetNumSkillLines() do
            local sName, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if sName and not isHeader and names[string.lower(sName)] then
                riding, ridingMax = rank, maxRank
                break
            end
        end
    end
    local hasMail = HasNewMail and HasNewMail() or false

    -- Alle Berufe fuer die Detailansicht: Hauptberufe und Nebenberufe (Kochkunst, Erste Hilfe, Angeln ...)
    local professions = {}
    do
        local seenP = {}
        local function add(name, icon, rank, maxRank, primary)
            rank, maxRank = tonumber(rank) or 0, tonumber(maxRank) or 0
            if not name or name == "" or seenP[name] or (rank == 0 and maxRank == 0) then return end
            seenP[name] = true
            table.insert(professions, { name = name, icon = icon or GetClassicProfessionIcon(name), skill = rank, max = maxRank, primary = primary })
        end
        if GetProfessions and GetProfessionInfo then
            local p1, p2, arch, fish, cook, aid = GetProfessions()
            for i, idx in ipairs({ p1 or false, p2 or false, arch or false, fish or false, cook or false, aid or false }) do
                if idx then
                    local name, icon, rank, maxRank = GetProfessionInfo(idx)
                    add(name, icon, rank, maxRank, i <= 2)
                end
            end
        end
        -- Rueckfall bzw. Ergaenzung ueber die Fertigkeitenliste (Ueberschriften "Berufe" / "Sekundaere Fertigkeiten")
        if GetNumSkillLines and GetSkillLineInfo then
            local section
            for i = 1, GetNumSkillLines() do
                local sName, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
                if isHeader then
                    if sName == TRADE_SKILLS then section = "primary"
                    elseif sName == SECONDARY_SKILLS then section = "secondary"
                    else section = nil end
                elseif section and sName then
                    add(sName, nil, rank, maxRank, section == "primary")
                end
            end
        end
        table.sort(professions, function(a, b)
            if a.primary ~= b.primary then return a.primary and true or false end
            return (a.skill or 0) > (b.skill or 0)
        end)
    end

    -- Ausruestung (Armory): Link, Symbol, Qualitaet, Stufe und Verzauberung je Platz
    local equipment = {}
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        if link then
            local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
            local _, _, q, il, _, _, _, _, _, icon
            if getInfo then _, _, q, il, _, _, _, _, _, icon = getInfo(link) end
            local ench = SafeStep("enchant", SlotEnchant, slot, link)
            equipment[slot] = { link = link, q = q, ilvl = il, icon = icon or GetInventoryItemTexture("player", slot), ench = ench }
        end
    end

    -- Talente: Forever nutzt das moderne Talentsystem (C_ClassTalents + C_Traits)
    local talentTrees
    do
        local ok, res = pcall(ReadClassTalents)
        if ok then talentTrees = res
        else AUI.lastTalentRead = { ok = false, err = tostring(res), read = 0 } end
    end

    -- je Talentgruppe (Primaer/Sekundaer) merken
    local activeGroup = (GetActiveTalentGroup and GetActiveTalentGroup())
        or (C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup()) or 1
    local talentGroups = cdb.talentGroups or {}
    if talentTrees then talentGroups[activeGroup] = talentTrees end

    -- Talentverteilung und Rolle aus denselben (aufgeteilten) Baeumen wie die Talente-Seite ermitteln,
    -- damit Spalte, Rolle und Detailansicht immer uebereinstimmen (z. B. Schutz -> Vergeltung umgeskillt)
    do
        local sp, ro = SpecFromTrees(class, talentTrees)
        if sp then specName, roleName = sp, ro end
    end

    -- Talente (klassischer Talentbaum, falls vorhanden)
    local talents
    if not talentTrees and GetNumTalentTabs and GetTalentTabInfo and GetNumTalents and GetTalentInfo then
        talents = {}
        for t = 1, GetNumTalentTabs() do
            local a, b, c, d, e, f = GetTalentTabInfo(t)
            local tabName, tabIcon, tabSpent, tabBg
            if type(a) == "number" then tabName, tabIcon, tabSpent, tabBg = b, d, e, f
            else tabName, tabIcon, tabSpent, tabBg = a, b, c, d end
            local tab = { name = tabName, icon = tabIcon, spent = tonumber(tabSpent) or 0, bg = tabBg, list = {} }
            for i = 1, (GetNumTalents(t) or 0) do
                local tn, ti, tier, col, rank, maxRank = GetTalentInfo(t, i)
                if tn then table.insert(tab.list, { n = tn, i = ti, t = tier, c = col, r = rank or 0, m = maxRank or 1 }) end
            end
            table.insert(talents, tab)
        end
    end

    local currentPlayed = cdb.played or 0
    if cdb.playedTotal and cdb.playedSessionStart then
        currentPlayed = cdb.playedTotal + (GetTime() - cdb.playedSessionStart)
    end
    
    local charEntry = {
        name = name,
        realm = realm,
        ruleset = DetectRuleset(realm),
        faction = faction,
        guild = guildName,
        guildRank = guildRank,
        class = class,
        level = level,
        gold = gold,
        ilvl = ilvl,
        spec = specName,
        role = roleName,
        note = cdb.note,
        p1Name = p1Name, p1Icon = p1Icon, p1Skill = p1Skill, p1Max = p1Max, p1Mod = p1Mod,
        p2Name = p2Name, p2Icon = p2Icon, p2Skill = p2Skill, p2Max = p2Max, p2Mod = p2Mod,
        playedTotal = cdb.playedTotal,
        playedSessionStart = cdb.playedSessionStart,
        played = currentPlayed,
        lastUpdate = time(),
        race = raceName, raceFile = raceFile,
        -- EP nur uebernehmen, wenn das Spiel gueltige Werte liefert (sonst die gespeicherten behalten)
        xp = (xpMax and xpMax > 0) and xp or cdb.xp,
        xpMax = (xpMax and xpMax > 0) and xpMax or cdb.xpMax,
        rested = (xpMax and xpMax > 0) and rested or cdb.rested,
        zone = zone, subZone = subZone,
        freeSlots = freeSlots, totalSlots = totalSlots,
        riding = riding, ridingMax = ridingMax,
        hasMail = hasMail,
        reps = (AUI.repsDirty ~= false and SafeStep("reps", ReadReputations)) or cdb.reps,
        legacy = nil,   -- Vermaechtnis gibt es nur in Forever
        equipment = equipment,
        professions = (#professions > 0) and professions or cdb.professions,
        talents = talents or cdb.talents,
        inventory = ReadContainers(InventoryBags()) or cdb.inventory,
        bank = cdb.bank,
        talentTrees = talentTrees or cdb.talentTrees,
        talentGroups = talentGroups,
        activeTalentGroup = activeGroup,
        mailCount = cdb.mailCount,          -- wird beim Oeffnen des Briefkastens aktualisiert
        mailChecked = cdb.mailChecked,
        profCDs = cdb.profCDs,              -- Berufs-Cooldowns (modules/shared/profcd.lua)
    }
    
    if isRetail then
        local ids = GetDynamicCurrencyIDs()
        local shardQty, shardEarned, shardMax = GetCurrencyDetails(ids.Shard)
        local crestV_qty, crestV_earned, crestV_max = GetCurrencyDetails(ids.CrestVet)
        local crestC_qty, crestC_earned, crestC_max = GetCurrencyDetails(ids.CrestChamp)
        local crestH_qty, crestH_earned, crestH_max = GetCurrencyDetails(ids.CrestHero)
        local crestM_qty, crestM_earned, crestM_max = GetCurrencyDetails(ids.CrestMyth)
        
        local ksLevel = C_MythicPlus and C_MythicPlus.GetOwnedKeystoneLevel and C_MythicPlus.GetOwnedKeystoneLevel() or 0
        local ksMapID = C_MythicPlus and C_MythicPlus.GetOwnedKeystoneChallengeMapID and C_MythicPlus.GetOwnedKeystoneChallengeMapID()
        local ksString = "-"
        if ksLevel > 0 and ksMapID and C_ChallengeMode then
            local mapName = C_ChallengeMode.GetMapUIInfo(ksMapID)
            if mapName then
                local shortName = string.utf8sub(mapName, 1, 12)
                if string.len(mapName) > 12 then shortName = shortName .. "." end
                ksString = string.format("%s (+%d)", shortName, ksLevel)
            else
                ksString = "+" .. ksLevel
            end
        end
        
        charEntry.cofferKeys = GetCurrencyAmount(ids.Key)
        charEntry.cofferShardQty = shardQty
        charEntry.cofferShardEarned = shardEarned
        charEntry.cofferShardMax = shardMax
        charEntry.catalyst = GetCurrencyAmount(ids.Catalyst)
        charEntry.crestV = crestV_qty; charEntry.crestV_earned = crestV_earned; charEntry.crestV_max = crestV_max
        charEntry.crestC = crestC_qty; charEntry.crestC_earned = crestC_earned; charEntry.crestC_max = crestC_max
        charEntry.crestH = crestH_qty; charEntry.crestH_earned = crestH_earned; charEntry.crestH_max = crestH_max
        charEntry.crestM = crestM_qty; charEntry.crestM_earned = crestM_earned; charEntry.crestM_max = crestM_max
        charEntry.mplusScore = C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore and C_ChallengeMode.GetOverallDungeonScore() or 0
        charEntry.keystone = ksString
        charEntry.keystoneLevel = ksLevel
    else
        charEntry.honor = (GetHonorCurrency and GetHonorCurrency()) or 0
        charEntry.pvpRank = (UnitPVPRank and UnitPVPRank("player")) or 0
    end
    
    if charEntry.reps and charEntry.reps ~= cdb.reps then AUI.repsDirty = false end
    AUI.AltDB.Characters[charKey] = charEntry
    AUI.CurrentCharKey = charKey
    if AUI.RefreshAltDetail then AUI:RefreshAltDetail() end
end

local function UpdateWarbandGold()
    if not isRetail then return end
    if not AUI.AltDB then AUI:InitAltDatabase() end
    if C_Bank and C_Bank.FetchDepositedMoney then
        local wbGold = C_Bank.FetchDepositedMoney(Enum.BankType.Account)
        if wbGold and wbGold >= 0 then
            AUI.AltDB.WarbandGold = wbGold
        end
    end
end

ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(self, event, msg)
    if AUI.IsFetchingPlayed then return true end
    return false
end)

local function OnEvent(self, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        AUI:InitAltDatabase()
        C_Timer.After(2.0, UpdateCurrentAltInfo)
        
        C_Timer.After(4.0, function()
            AUI.IsFetchingPlayed = true
            RequestTimePlayed()
            C_Timer.After(1.0, function() AUI.IsFetchingPlayed = false end)
        end)
        
    elseif event == "TIME_PLAYED_MSG" then
        local totalTime = ...
        if AUI.AltDB then
            local playerName, playerSurname = UnitName("player")
            if playerSurname and playerSurname ~= "" then playerName = playerName .. " " .. playerSurname end
            local charKey = playerName .. "-" .. GetRealmName()
            if AUI.AltDB.Characters[charKey] then
                AUI.AltDB.Characters[charKey].playedTotal = totalTime
                AUI.AltDB.Characters[charKey].playedSessionStart = GetTime()
                AUI.AltDB.Characters[charKey].played = totalTime
            end
        end
        
    elseif event == "UPDATE_FACTION" then
        if AUI.repReading then return end
        AUI.repsDirty = true
        if not AUI.altUpdatePending then
            AUI.altUpdatePending = true
            C_Timer.After(1.5, function() AUI.altUpdatePending = false; UpdateCurrentAltInfo(); if AUI.AltBankRefresh then AUI.AltBankRefresh() end end)
        end

    elseif event == "PLAYER_LOGOUT" then
        -- beim Ausloggen liefert das Spiel teils schon leere Werte: nur Zeitpunkt und Spielzeit sichern
        local entry = AUI.CurrentCharKey and AUI.AltDB and AUI.AltDB.Characters[AUI.CurrentCharKey]
        if entry then
            entry.lastUpdate = time()
            if entry.playedTotal and entry.playedSessionStart then
                entry.played = entry.playedTotal + (GetTime() - entry.playedSessionStart)
            end
        end

    elseif event == "MAIL_INBOX_UPDATE" or event == "MAIL_CLOSED" then
        -- Anzahl Briefe merken (nur am Briefkasten bekannt)
        if AUI.AltDB and GetInboxNumItems then
            local playerName, playerSurname = UnitName("player")
            if playerSurname and playerSurname ~= "" then playerName = playerName .. " " .. playerSurname end
            local entry = AUI.AltDB.Characters[playerName .. "-" .. GetRealmName()]
            if entry then
                entry.mailCount = GetInboxNumItems() or 0
                entry.mailChecked = time()
                entry.hasMail = HasNewMail and HasNewMail() or false
            end
        end
        if AUI.RefreshAltDetail then AUI:RefreshAltDetail() end

    elseif event == "BANKFRAME_CLOSED" then
        UpdateBankData()
        bankOpen = false
    elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED" then
        if bankOpen and not AUI.altBankPending then
            AUI.altBankPending = true
            C_Timer.After(0.5, function() AUI.altBankPending = false; UpdateBankData() end)
        end
    elseif event == "BANKFRAME_OPENED" or event == "ACCOUNT_MONEY" then
        if event == "BANKFRAME_OPENED" then
            bankOpen = true
            C_Timer.After(0.5, UpdateBankData)
        end
        UpdateWarbandGold()
        if event == "ACCOUNT_MONEY" and AUI_AltInfoFrame and AUI_AltInfoFrame:IsShown() then
            AUI:UpdateAltUI()
        end
    else
        -- gebuendelt: viele Ereignisse kurz hintereinander loesen nur eine Aktualisierung aus
        if not AUI.altUpdatePending then
            AUI.altUpdatePending = true
            C_Timer.After(1.5, function() AUI.altUpdatePending = false; UpdateCurrentAltInfo(); if AUI.AltBankRefresh then AUI.AltBankRefresh() end end)
        end
    end
end

AltTracker:RegisterEvent("PLAYER_ENTERING_WORLD")
AltTracker:RegisterEvent("TIME_PLAYED_MSG")
AltTracker:RegisterEvent("PLAYER_MONEY")
AltTracker:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
AltTracker:RegisterEvent("PLAYER_LEVEL_UP")
AltTracker:RegisterEvent("SKILL_LINES_CHANGED")
for _, ev in ipairs({ "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_TREE_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "CHARACTER_POINTS_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "UPDATE_FACTION", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "UPDATE_PENDING_MAIL",
                      "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_LOGOUT",
                      "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED" }) do
    pcall(AltTracker.RegisterEvent, AltTracker, ev)
end
if isRetail then
    pcall(function() AltTracker:RegisterEvent("CHALLENGE_MODE_MAPS_UPDATE") end)
    pcall(function() AltTracker:RegisterEvent("CURRENCY_DISPLAY_UPDATE") end)
    pcall(function() AltTracker:RegisterEvent("BANKFRAME_OPENED") end)
    pcall(function() AltTracker:RegisterEvent("ACCOUNT_MONEY") end)
end
AltTracker:SetScript("OnEvent", OnEvent)

-- =====================================================================
-- 4b. DETAILFENSTER (dockt links an das Alts-Fenster an)
-- =====================================================================
local Detail

local function FormatAgo(ts)
    if not ts then return "-" end
    local diff = time() - ts
    if diff < 120 then return L["just now"] end
    local days = math.floor(diff / 86400)
    if days >= 1 then return string.format(L["%d days ago"], days) end
    local hours = math.floor(diff / 3600)
    if hours >= 1 then return string.format(L["%d hours ago"], hours) end
    return string.format(L["%d minutes ago"], math.floor(diff / 60))
end

-- Aufbau: breites Fenster mit Kopf (Name, Stufe, Rasse, Klasse) und vier Reitern:
-- Armory (Ausruestung mit Verzauberungen), Charakter (Details + Ruf), Talente, Legacy (Vermaechtnisbaeume)
local DETAIL_W, DETAIL_H = 720, 640
local FONT = function() return E.Libs.LSM:Fetch("font", "Expressway") end

local function FS(parent, size, justify)
    local t = parent:CreateFontString(nil, "OVERLAY")
    t:FontTemplate(FONT(), size or 13, "NONE")
    if justify then t:SetJustifyH(justify) end
    return t
end

local function QualityColor(q)
    local c = q and BAG_ITEM_QUALITY_COLORS and BAG_ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- Symbol-Knopf mit Rahmen und Tooltip (fuer Ausruestung, Talente, Legacy)
local function IconButton(parent, size)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(size, size)
    b:SetTemplate("Default")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetInside(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.rank = b:CreateFontString(nil, "OVERLAY")
    b.rank:FontTemplate(FONT(), 11, "OUTLINE")
    b.rank:SetJustifyH("RIGHT")
    b.rank:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, 1)
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.tip.link then
            GameTooltip:SetHyperlink(self.tip.link)
        else
            if self.tip.spell and GameTooltip.SetSpellByID then
                GameTooltip:SetSpellByID(self.tip.spell)
            else
                GameTooltip:SetText(self.tip.title or "?")
            end
            if self.tip.line then GameTooltip:AddLine(self.tip.line, 1, 0.82, 0) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- ---------------------------------------------------------------------
-- Seite: Charakter (Details + Ruf)
-- ---------------------------------------------------------------------
local DETAIL_ROWS = { "Class", "Race", "Specialization", "Location", "Level", "Experience", "Rested", "Item Level",
                      "Mail", "Free bag slots", "Last login", "Riding skill" }

local function BuildDetailsPage(p)
    p.rows = {}
    local colW = (DETAIL_W - 40) / 2
    local y = -6
    for _, key in ipairs(DETAIL_ROWS) do
        local lbl = FS(p, 13, "LEFT")
        lbl:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y)
        lbl:SetTextColor(1, 0.82, 0)
        lbl:SetText(L[key])
        local val = FS(p, 13, "RIGHT")
        val:SetPoint("TOPLEFT", p, "TOPLEFT", 120, y)
        val:SetWidth(colW - 120)
        val:SetWordWrap(key == "Last login")
        p.rows[key] = val
        y = y - (key == "Last login" and 34 or 22)
        if key == "Experience" then
            local bar = CreateFrame("StatusBar", nil, p)
            bar:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y + 2)
            bar:SetSize(colW - 6, 8)
            bar:SetStatusBarTexture(E.media.normTex)
            bar:SetStatusBarColor(0.58, 0, 0.55)
            bar:CreateBackdrop("Default")
            bar.rest = bar:CreateTexture(nil, "ARTWORK", nil, -1)
            bar.rest:SetTexture(E.media.normTex)
            bar.rest:SetVertexColor(0, 0.39, 0.88, 0.6)
            bar.rest:SetPoint("TOPLEFT", bar:GetStatusBarTexture(), "TOPRIGHT")
            bar.rest:SetPoint("BOTTOMLEFT", bar:GetStatusBarTexture(), "BOTTOMRIGHT")
            p.xpBar = bar
            y = y - 14
        end
    end
    -- Berufe (unter der Reitfertigkeit)
    p.profTitle = FS(p, 15, "LEFT")
    p.profTitle:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y - 12)
    p.profTitle:SetText("|cff00ffd2" .. L["Professions"] .. "|r")
    p.profTop, p.profW, p.profLines = y - 34, colW - 6, {}

    p.hint = FS(p, 12, "LEFT")
    p.hint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 6, 4)
    p.hint:SetWidth(colW - 6)
    p.hint:SetTextColor(1, 0.55, 0.1)

    -- Ruf: rechte Spalte mit Scrollliste
    local title = FS(p, 15, "LEFT")
    title:SetPoint("TOPLEFT", p, "TOP", 10, -6)
    title:SetText("|cff00ffd2" .. L["Reputation"] .. "|r")
    local scroll = CreateFrame("ScrollFrame", "AUI_AltDetailRepScroll", p, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", p, "TOP", 6, -28)
    scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -24, 4)
    local S = E:GetModule("Skins")
    if S and S.HandleScrollBar and scroll.ScrollBar then S:HandleScrollBar(scroll.ScrollBar) end
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(colW - 24, 10)
    scroll:SetScrollChild(content)
    p.repScroll, p.repContent, p.repLines, p.repW = scroll, content, {}, colW - 24
end

local function RepLine(p, i)
    local l = p.repLines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, p.repContent)
    l:SetSize(p.repW - 10, 18)
    l.name = FS(l, 12, "LEFT")
    l.name:SetWordWrap(false)
    l.value = FS(l, 12, "RIGHT")
    l.value:SetPoint("RIGHT", l, "RIGHT", -2, 0)
    l.bar = CreateFrame("StatusBar", nil, l)
    l.bar:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 4, 0)
    l.bar:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", -2, 0)
    l.bar:SetHeight(2)
    l.bar:SetStatusBarTexture(E.media.normTex)
    p.repLines[i] = l
    return l
end

local function FitLine(l)
    local v = l.value:GetText()
    l.name:ClearAllPoints()
    l.name:SetPoint("LEFT", l, "LEFT", 4, 0)
    l.name:SetPoint("RIGHT", l, "RIGHT", (v and v ~= "") and -120 or -2, 0)
end

local function FillReputation(p, reps, profs)
    for _, l in ipairs(p.repLines) do l:Hide() end
    local y, idx = 0, 0
    local function Header(text, color)
        idx = idx + 1
        local h = RepLine(p, idx)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", p.repContent, "TOPLEFT", 0, -y)
        h.name:SetText("|cff" .. (color or "00ffd2") .. text .. "|r")
        h.value:SetText(""); h.bar:Hide(); h:Show(); FitLine(h)
        y = y + 18
    end
    local function Info(text)
        idx = idx + 1
        local l = RepLine(p, idx)
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", p.repContent, "TOPLEFT", 8, -y)
        l.name:SetText("|cffaaaaaa" .. text .. "|r"); l.value:SetText(""); l.bar:Hide(); l:Show(); FitLine(l)
        y = y + 18
    end

    -- Berufe (nur wenn uebergeben; in der Detailansicht stehen sie links)
    if profs ~= nil then
    Header(L["Professions"])
    if profs and #profs > 0 then
        local lastPrimary
        for _, pr in ipairs(profs) do
            if pr.primary ~= lastPrimary then
                lastPrimary = pr.primary
                Header(pr.primary and L["Primary professions"] or L["Secondary professions"], "ffd100")
            end
            idx = idx + 1
            local l = RepLine(p, idx)
            l:ClearAllPoints(); l:SetPoint("TOPLEFT", p.repContent, "TOPLEFT", 8, -y)
            l.name:SetText("|T" .. (pr.icon or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14:0:0:64:64:5:59:5:59|t " .. pr.name)
            local full = (pr.max or 0) > 0 and (pr.skill or 0) >= pr.max
            l.value:SetText(string.format("%s%d|r |cffaaaaaa/ %d|r", full and "|cff00ff00" or "|cffffffff", pr.skill or 0, pr.max or 0))
            l.bar:SetStatusBarColor(0.2, 0.6, 1, 0.8)
            l.bar:SetMinMaxValues(0, math.max(1, pr.max or 1)); l.bar:SetValue(pr.skill or 0); l.bar:Show()
            l:Show(); FitLine(l)
            y = y + 20
        end
    else
        Info(L["No data yet - log in with this character."])
    end
    y = y + 6
    -- Ruf-Ueberschrift nur, wenn darueber Berufe stehen
    Header(L["Reputation"])
    end
    if not reps or #reps == 0 then
        Info(L["No data yet - log in with this character."])
        p.repContent:SetHeight(math.max(20, y))
        return
    end
    local lastGroup = false
    for _, r in ipairs(reps) do
        if r.group ~= lastGroup then
            lastGroup = r.group
            if r.group then
                idx = idx + 1
                local h = RepLine(p, idx)
                h:ClearAllPoints(); h:SetPoint("TOPLEFT", p.repContent, "TOPLEFT", 0, -y)
                h.name:SetText("|cffffd100" .. r.group .. "|r")
                h.value:SetText(""); h.bar:Hide(); h:Show(); FitLine(h)
                y = y + 18
            end
        end
        idx = idx + 1
        local l = RepLine(p, idx)
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", p.repContent, "TOPLEFT", r.group and 8 or 0, -y)
        local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[r.standing] or { r = 1, g = 1, b = 1 }
        local label = _G["FACTION_STANDING_LABEL" .. (r.standing or 4)] or "?"
        l.name:SetText(r.name)
        local prog = (r.max and r.max > 0) and string.format(" |cffaaaaaa%s/%s|r", BreakUpLargeNumbers(r.cur or 0), BreakUpLargeNumbers(r.max)) or ""
        l.value:SetText(string.format("|cff%02x%02x%02x%s|r%s", c.r * 255, c.g * 255, c.b * 255, label, prog))
        l.bar:SetStatusBarColor(c.r, c.g, c.b, 0.8)
        l.bar:SetMinMaxValues(0, math.max(1, r.max or 1)); l.bar:SetValue(r.cur or 0); l.bar:Show()
        l:Show(); FitLine(l)
        y = y + 20
    end
    p.repContent:SetHeight(math.max(20, y))
end

local function ProfLine(p, i)
    local l = p.profLines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, p)
    l:SetSize(p.profW, 20)
    l.name = FS(l, 13, "LEFT")
    l.name:SetPoint("LEFT", l, "LEFT", 0, 1)
    l.name:SetWordWrap(false)
    l.value = FS(l, 13, "RIGHT")
    l.value:SetPoint("RIGHT", l, "RIGHT", 0, 1)
    l.name:SetPoint("RIGHT", l.value, "LEFT", -6, 0)
    l.bar = CreateFrame("StatusBar", nil, l)
    l.bar:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 0, -1)
    l.bar:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", 0, -1)
    l.bar:SetHeight(2)
    l.bar:SetStatusBarTexture(E.media.normTex)
    l.bar:SetStatusBarColor(0.2, 0.6, 1, 0.8)
    l:EnableMouse(true)
    l:SetScript("OnEnter", function(self)
        if not self.cdList or #self.cdList == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Profession cooldowns"], 0, 1, 0.82)
        for _, e in ipairs(self.cdList) do
            GameTooltip:AddDoubleLine("|T" .. (e.icon or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14:0:0:64:64:5:59:5:59|t " .. e.name,
                AUI.ProfCooldownText(e), 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.profLines[i] = l
    return l
end

local function FillProfessions(p, profs, cds)
    for _, l in ipairs(p.profLines) do l:Hide() end
    local y, idx = p.profTop, 0
    local function Line(text, value, skill, max, indent)
        idx = idx + 1
        local l = ProfLine(p, idx)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", p, "TOPLEFT", 6 + (indent or 0), y)
        l:SetWidth(p.profW - (indent or 0))
        l.name:SetText(text); l.value:SetText(value or ""); l.cdList = nil
        if skill then
            l.bar:SetMinMaxValues(0, math.max(1, max or 1)); l.bar:SetValue(skill); l.bar:Show()
        else
            l.bar:Hide()
        end
        l:Show()
        y = y - 22
    end
    if not profs or #profs == 0 then
        Line("|cffaaaaaa" .. L["No data yet - log in with this character."] .. "|r")
        return
    end
    local lastPrimary
    local usedCD = {}
    for _, pr in ipairs(profs) do
        if pr.primary ~= lastPrimary then
            lastPrimary = pr.primary
            Line("|cffffd100" .. (pr.primary and L["Primary professions"] or L["Secondary professions"]) .. "|r")
        end
        local full = (pr.max or 0) > 0 and (pr.skill or 0) >= pr.max
        local cdText, cdList
        if AUI.ProfCooldownInline then cdText, cdList = AUI.ProfCooldownInline(cds, pr.name) end
        if cdText then usedCD[pr.name] = true end
        Line("|T" .. (pr.icon or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":16:16:0:0:64:64:5:59:5:59|t " .. pr.name
             .. (cdText and ("  " .. cdText) or ""),
             string.format("%s%d|r |cffaaaaaa/ %d|r", full and "|cff00ff00" or "|cffffffff", pr.skill or 0, pr.max or 0),
             pr.skill or 0, pr.max or 0, 8)
        p.profLines[idx].cdList = cdList
    end
    -- Berufs-Cooldowns, die keinem angezeigten Beruf zugeordnet sind (Rueckfall)
    local list = {}
    for _, e in ipairs(AUI.ProfCooldownList and AUI.ProfCooldownList(cds) or {}) do
        if not (e.prof and usedCD[e.prof]) then list[#list + 1] = e end
    end
    if #list > 0 then
        y = y - 6
        Line("|cffffd100" .. L["Profession cooldowns"] .. "|r")
        for _, e in ipairs(list) do
            Line("|T" .. (e.icon or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":16:16:0:0:64:64:5:59:5:59|t " .. e.name,
                 AUI.ProfCooldownText(e), nil, nil, 8)
        end
    end
end

local function RefreshDetailsPage(p, d, isCurrent)
    local r = p.rows
    local color = GetClassHexColor(d.class)
    r["Class"]:SetText("|cff" .. color .. ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[d.class]) or d.class or "-") .. "|r")
    r["Race"]:SetText(d.race or "-")
    r["Specialization"]:SetText((d.spec and d.spec ~= "" and d.spec) or "-")
    local loc = d.zone or "-"
    if d.subZone and d.subZone ~= "" and d.subZone ~= d.zone then loc = loc .. " |cffaaaaaa- " .. d.subZone .. "|r" end
    r["Location"]:SetText(loc)
    r["Level"]:SetText(tostring(d.level or "-"))
    local maxLevel = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    if (d.level or 0) >= maxLevel or not d.xpMax or d.xpMax == 0 then
        r["Experience"]:SetText(L["Max level"]); r["Rested"]:SetText("-")
        p.xpBar:SetMinMaxValues(0, 1); p.xpBar:SetValue(1); p.xpBar.rest:SetWidth(0.01)
    else
        r["Experience"]:SetText(string.format("%.0f%%  |cffaaaaaa(%s / %s)|r", (d.xp or 0) / d.xpMax * 100, BreakUpLargeNumbers(d.xp or 0), BreakUpLargeNumbers(d.xpMax)))
        r["Rested"]:SetText((d.rested or 0) > 0 and string.format("|cff4da6ff%.0f%%|r", (d.rested or 0) / d.xpMax * 100) or "-")
        p.xpBar:SetMinMaxValues(0, d.xpMax); p.xpBar:SetValue(d.xp or 0)
        local w = p.xpBar:GetWidth() or 0
        p.xpBar.rest:SetWidth(math.max(0.01, math.min(d.rested or 0, d.xpMax - (d.xp or 0)) / d.xpMax * w))
    end
    r["Item Level"]:SetText(d.ilvl and d.ilvl > 0 and tostring(math.floor(d.ilvl)) or "-")
    local mail
    if d.mailCount and d.mailCount > 0 then mail = string.format("|cff00ff00" .. L["Yes (%d)"] .. "|r", d.mailCount)
    elseif d.hasMail then mail = "|cff00ff00" .. L["Yes (new)"] .. "|r"
    elseif d.mailCount == 0 then mail = L["No"]
    else mail = "|cffaaaaaa" .. L["unknown"] .. "|r" end
    r["Mail"]:SetText(mail)
    if d.totalSlots and d.totalSlots > 0 then
        local col = (d.freeSlots or 0) <= 3 and "|cffff4040" or ((d.freeSlots or 0) <= 8 and "|cffffd100" or "|cff00ff00")
        r["Free bag slots"]:SetText(string.format("%s%d|r / %d", col, d.freeSlots or 0, d.totalSlots))
    else r["Free bag slots"]:SetText("-") end
    r["Last login"]:SetText(isCurrent and ("|cff00ff00" .. L["online"] .. "|r") or
        ((d.lastUpdate and date("%d.%m.%Y %H:%M", d.lastUpdate) or "-") .. "\n|cffaaaaaa" .. FormatAgo(d.lastUpdate) .. "|r"))
    r["Riding skill"]:SetText(d.riding and string.format("%d / %d", d.riding, d.ridingMax or d.riding) or L["not learned"])
    local days = d.lastUpdate and math.floor((time() - d.lastUpdate) / 86400) or 0
    p.hint:SetText((not isCurrent and days > 30) and string.format(L["ALTS_LONG_OFFLINE_HINT"], days) or "")
    FillReputation(p, d.reps, nil)
    FillProfessions(p, d.professions, d.profCDs)
end

-- ---------------------------------------------------------------------
-- Seite: Armory (Ausruestung)
-- ---------------------------------------------------------------------
local ARMORY_LEFT  = { 1, 2, 3, 15, 5, 4, 19, 9 }
local ARMORY_RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local ARMORY_BOTTOM = { 16, 17, 18 }
local SLOT_EMPTY_TEX = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrists", [10] = "Hands", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket", [15] = "Chest",
    [16] = "MainHand", [17] = "SecondaryHand", [18] = "Ranged", [19] = "Tabard",
}

local function BuildArmoryPage(p)
    p.slots = {}
    local size, gap = 34, 7
    local function make(slot, side)
        local b = IconButton(p, size)
        b.slot = slot
        b.name = FS(p, 12, side == "R" and "RIGHT" or "LEFT")
        b.name:SetWordWrap(false); b.name:SetWidth(200)
        b.sub = FS(p, 11, side == "R" and "RIGHT" or "LEFT")
        b.sub:SetWordWrap(false); b.sub:SetWidth(200)
        if side == "L" then
            b.name:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, -3)
            b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 8, 3)
        elseif side == "R" then
            b.name:SetPoint("TOPRIGHT", b, "TOPLEFT", -8, -3)
            b.sub:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -8, 3)
        else
            b.name:SetPoint("TOP", b, "BOTTOM", 0, -3); b.name:SetJustifyH("CENTER"); b.name:SetWidth(120)
            b.sub:SetPoint("TOP", b.name, "BOTTOM", 0, -1); b.sub:SetJustifyH("CENTER"); b.sub:SetWidth(120)
        end
        p.slots[slot] = b
        return b
    end
    for i, slot in ipairs(ARMORY_LEFT) do
        make(slot, "L"):SetPoint("TOPLEFT", p, "TOPLEFT", 6, -6 - (i - 1) * (size + gap))
    end
    for i, slot in ipairs(ARMORY_RIGHT) do
        make(slot, "R"):SetPoint("TOPRIGHT", p, "TOPRIGHT", -6, -6 - (i - 1) * (size + gap))
    end
    for i, slot in ipairs(ARMORY_BOTTOM) do
        make(slot, "B"):SetPoint("BOTTOM", p, "BOTTOM", (i - 2) * 140, 40)
    end
    p.avg = FS(p, 14, "CENTER")
    p.avg:SetPoint("TOP", p, "TOP", 0, -10)
end

local function RefreshArmoryPage(p, d)
    local eq = d.equipment or {}
    for slot, b in pairs(p.slots) do
        local it = eq[slot]
        if it then
            b.icon:SetTexture(it.icon)
            b.icon:SetDesaturated(false)
            local r, g, bl = QualityColor(it.q)
            b:SetBackdropBorderColor(r, g, bl)
            local name = it.link and it.link:match("%[(.-)%]") or "?"
            b.name:SetText(name); b.name:SetTextColor(r, g, bl)
            b.rank:SetText(it.ilvl and tostring(it.ilvl) or "")
            b.rank:SetTextColor(r, g, bl)
            b.sub:SetText((it.ench and it.ench ~= "") and ("|cff00ff00" .. it.ench .. "|r") or "")
            b.tip = { link = it.link }
        else
            b.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (SLOT_EMPTY_TEX[slot] or "Chest"))
            b.icon:SetDesaturated(true)
            b:SetBackdropBorderColor(0.3, 0.3, 0.3)
            b.name:SetText(""); b.sub:SetText(""); b.rank:SetText("")
            b.tip = nil
        end
    end
    if d.equipment then
        p.avg:SetText(string.format("%s: |cffffd100%s|r", L["Item Level"], d.ilvl and d.ilvl > 0 and math.floor(d.ilvl) or "-"))
    else
        p.avg:SetText("|cffaaaaaa" .. L["No data yet - log in with this character."] .. "|r")
    end
end

-- ---------------------------------------------------------------------
-- Gemeinsame Baum-Darstellung fuer Talente und Legacy: drei Spalten, Knoten an ihrer
-- Position aus Blizzards Baum, mit Verbindungslinien
-- ---------------------------------------------------------------------
local function BuildTreeColumns(p, top)
    p.trees = {}
    for t = 1, 3 do
        local tf = CreateFrame("Frame", nil, p, "BackdropTemplate")
        tf:SetTemplate("Transparent")
        -- Ebene fuer den Titel (liegt ueber dem Hintergrundbild)
        tf.top = CreateFrame("Frame", nil, tf)
        tf.top:SetAllPoints(tf)
        tf.top:SetFrameLevel(tf:GetFrameLevel() + 4)
        tf.title = FS(tf.top, 13, "CENTER")
        tf.title:SetPoint("TOP", tf, "TOP", 0, -6)
        tf.title:SetPoint("LEFT", tf, "LEFT", 4, 0)
        tf.title:SetPoint("RIGHT", tf, "RIGHT", -4, 0)
        tf.title:SetWordWrap(false)
        tf.canvas = CreateFrame("Frame", nil, tf)
        tf.canvas:SetFrameLevel(tf:GetFrameLevel() + 3)
        tf.canvas:SetPoint("TOPLEFT", tf, "TOPLEFT", 8, -28)
        tf.canvas:SetPoint("BOTTOMRIGHT", tf, "BOTTOMRIGHT", -8, 8)
        tf.buttons, tf.lines = {}, {}
        p.trees[t] = tf
    end
    -- Spalten gleichmaessig auf die Seitenbreite verteilen
    p:SetScript("OnSizeChanged", function(self, w)
        local colW = (w - 12) / 3
        for t, tf in ipairs(self.trees) do
            tf:ClearAllPoints()
            tf:SetPoint("TOPLEFT", self, "TOPLEFT", (t - 1) * (colW + 6), -top)
            tf:SetPoint("BOTTOM", self, "BOTTOM", 0, 0)
            tf:SetWidth(colW)
        end
    end)
    -- erste Anordnung sofort (Seitenbreite = Fensterbreite minus Rand)
    p:GetScript("OnSizeChanged")(p, DETAIL_W - 28)
    p.empty = FS(p, 12, "CENTER")
    p.empty:SetPoint("CENTER", p, "CENTER")
    p.empty:SetWidth(DETAIL_W - 60)
    p.empty:SetWordWrap(true)
end

local function RenderTreeColumns(p, trees, titleFn, artClass)
    for t, tf in ipairs(p.trees) do
        -- Hintergrundbild der Spezialisierung (nur Talente, aus dem Talentplaner-Modul)
        if artClass and AUI.ApplyTalentArt then
            local w, h = tf:GetWidth(), tf:GetHeight()
            if not w or w < 10 then w = ((p:GetWidth() or DETAIL_W) - 12) / 3 end
            if not h or h < 10 then h = (p:GetHeight() or DETAIL_H) - 32 end
            AUI.ApplyTalentArt(tf, artClass, t, w - 2, h - 2, 0.55)
        elseif AUI.HideTalentArt then
            AUI.HideTalentArt(tf)
        end
        local tree = trees and trees[t]
        for _, b in ipairs(tf.buttons) do b:Hide() end
        for _, ln in ipairs(tf.lines) do ln:Hide() end
        local shown = {}
        if tree and tree.nodes then
            MarkUnpositioned(tree.nodes)
            for _, n in ipairs(tree.nodes) do if not n.nopos and not n.isolated then shown[#shown + 1] = n end end
        end
        if tree and #shown > 0 then
            tree = { id = tree.id, spent = tree.spent, title = tree.title, nodes = shown }
            tf:Show()
            tf.title:SetText(titleFn(tree, t))
            local minX, maxX, minY, maxY
            for _, n in ipairs(tree.nodes) do
                minX = math.min(minX or n.x, n.x); maxX = math.max(maxX or n.x, n.x)
                minY = math.min(minY or n.y, n.y); maxY = math.max(maxY or n.y, n.y)
            end
            local cw, ch = tf.canvas:GetWidth(), tf.canvas:GetHeight()
            if not cw or cw < 10 then cw = ((p:GetWidth() or DETAIL_W) - 12) / 3 - 16 end
            if not ch or ch < 10 then ch = (p:GetHeight() or DETAIL_H) - 60 end
            local spanX, spanY = math.max(1, maxX - minX), math.max(1, maxY - minY)
            -- Knotengroesse an den Platz anpassen
            local size = math.max(18, math.min(30, math.floor(math.min(cw / 5, ch / 8))))
            local w, h = cw - size, ch - size
            local scale = math.min(w / spanX, h / spanY)
            local offX = (w - spanX * scale) / 2
            local pos, byId = {}, {}
            for i, n in ipairs(tree.nodes) do
                local x = offX + (n.x - minX) * scale
                local y = (n.y - minY) * scale
                pos[n.id] = { x + size / 2, y + size / 2 }
                byId[n.id] = n
                local b = tf.buttons[i]
                if not b then b = IconButton(tf.canvas, size); tf.buttons[i] = b end
                b:SetSize(size, size)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", tf.canvas, "TOPLEFT", x, -y)
                b:SetFrameLevel(tf.canvas:GetFrameLevel() + 3)
                b.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                local learned = (n.rank or 0) > 0
                local full = learned and (n.rank or 0) >= (n.max or 1)
                b.icon:SetDesaturated(not learned)
                b.icon:SetAlpha(learned and 1 or 0.45)
                if full then b:SetBackdropBorderColor(1, 0.82, 0)
                elseif learned then b:SetBackdropBorderColor(0.2, 0.9, 0.3)
                else b:SetBackdropBorderColor(0.3, 0.3, 0.3) end
                b.rank:SetText(learned and string.format("%d/%d", n.rank, n.max or 1) or "")
                b.rank:SetTextColor(full and 1 or 0.3, full and 0.82 or 1, full and 0 or 0.4)
                b.tip = { spell = n.spell, title = n.name, line = string.format("%d / %d", n.rank or 0, n.max or 1) }
                b:Show()
            end
            local li = 0
            for _, n in ipairs(tree.nodes) do
                for _, target in ipairs(n.edges or {}) do
                    local a, c = pos[n.id], pos[target]
                    if a and c then
                        li = li + 1
                        local ln = tf.lines[li]
                        if not ln then
                            ln = tf.canvas:CreateLine(nil, "BACKGROUND")
                            ln:SetThickness(2)
                            tf.lines[li] = ln
                        end
                        local tgt = byId[target]
                        local active = (n.rank or 0) > 0 and tgt and (tgt.rank or 0) > 0
                        ln:SetColorTexture(active and 1 or 0.4, active and 0.82 or 0.4, active and 0 or 0.4, active and 1 or 0.6)
                        ln:SetStartPoint("TOPLEFT", tf.canvas, a[1], -a[2])
                        ln:SetEndPoint("TOPLEFT", tf.canvas, c[1], -c[2])
                        ln:Show()
                    end
                end
            end
        else
            tf:Hide()
        end
    end
end

-- Seite: Talente (mit Umschalter Primaer/Sekundaer)
local function BuildTalentPage(p)
    BuildTreeColumns(p, 32)
    p.groupBtns = {}
    for g = 1, 2 do
        local b = CreateFrame("Button", nil, p, "BackdropTemplate")
        b:SetSize(120, 22)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", (g - 1) * 126, -2)
        b:SetTemplate("Default")
        b.text = FS(b, 12, "CENTER")
        b.text:SetPoint("CENTER")
        b.text:SetText(g == 1 and L["Primary"] or L["Secondary"])
        b:SetScript("OnClick", function() p.selGroup = g; AUI:RefreshAltDetail() end)
        p.groupBtns[g] = b
    end
    p.note = FS(p, 11, "RIGHT")
    p.note:SetPoint("TOPLEFT", p, "TOPLEFT", 260, -2)
    p.note:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, -2)
    p.note:SetWordWrap(true)
    p.note:SetTextColor(1, 0.55, 0.1)
end

local function RefreshTalentPage(p, d)
    local active = d.activeTalentGroup or 1
    if p.charKey ~= d.name then p.charKey = d.name; p.selGroup = active end
    local sel = p.selGroup or active
    for g, b in ipairs(p.groupBtns) do
        local has = d.talentGroups and d.talentGroups[g]
        local label = (g == 1 and L["Primary"] or L["Secondary"]) .. ((g == active) and " |cff00ff00*|r" or "")
        b.text:SetText(label)
        if g == sel then b:SetBackdropBorderColor(0, 1, 0.82); b.text:SetTextColor(0, 1, 0.82)
        else b:SetBackdropBorderColor(0.3, 0.3, 0.3); b.text:SetTextColor(has and 1 or 0.5, has and 1 or 0.5, has and 1 or 0.5) end
    end
    local trees = (d.talentGroups and d.talentGroups[sel]) or (sel == active and d.talentTrees) or nil
    if not trees or #trees == 0 then
        for _, tf in ipairs(p.trees) do tf:Hide() end
        p.note:SetText("")
        p.empty:SetText("|cffaaaaaa" .. ((sel ~= active) and L["Activate this talent group once to record it."]
            or L["No data yet - log in with this character."]) .. "|r")
        return
    end
    p.empty:SetText("")
    local partial = (d.level or 0) < 10 and not (AUI.AltDB.TalentLayout and AUI.AltDB.TalentLayout[d.class])
    p.note:SetText(partial and L["ALTS_TALENTS_LOWLEVEL_SHORT"] or "")
    local keys = SPEC_KEYS[d.class]
    RenderTreeColumns(p, trees, function(tree, t)
        local title = (keys and #trees == 3 and L[keys[t]]) or tree.title or (L["Tree"] .. " " .. t)
        return string.format("|cffffd100%s|r  |cffffffff%d|r", title, tree.spent or 0)
    end, #trees == 3 and d.class or nil)
end

-- Legacy-Baumnamen: ueber die Namen der Vorteile zuordnen (die interne Reihenfolge ist nicht fest)
local LEGACY_KEYWORDS = {
    professions = { "cook", "fish", "lure", "harvest", "craft", "gather", "mining", "herb", "skinn", "recipe",
                    "koch", "angel", "köder", "koeder", "ernte", "herstell", "sammel", "bergbau", "kräuter", "kürschner", "rezept", "beruf" },
    adventure   = { "rest", "experience", "mount", "speed", "ausgeruht", "ruhe", "erfahrung", "reit", "tempo", "abenteuer" },
}
local function LegacyTreeKind(tree)
    local score = { professions = 0, adventure = 0 }
    for _, n in ipairs(tree.nodes or {}) do
        local name = string.lower(n.name or "")
        for kind, words in pairs(LEGACY_KEYWORDS) do
            for _, w in ipairs(words) do
                if name:find(w, 1, true) then score[kind] = score[kind] + 1 break end
            end
        end
    end
    if score.professions > score.adventure and score.professions > 0 then return "professions" end
    if score.adventure > 0 then return "adventure" end
    return nil
end

local function LegacyTreeNames(trees)
    local names, used = {}, {}
    for i, tree in ipairs(trees) do
        local kind = LegacyTreeKind(tree)
        if kind and not used[kind] then names[i] = kind; used[kind] = true end
    end
    -- uebrige Baeume: zuerst noch fehlende bekannte Art, dann Einfallsreichtum
    for i in ipairs(trees) do
        if not names[i] then
            if not used.adventure then names[i] = "adventure"; used.adventure = true
            elseif not used.professions then names[i] = "professions"; used.professions = true
            else names[i] = "resourcefulness" end
        end
    end
    local label = { adventure = L["LEGACY_TREE_ADVENTURE"], professions = L["LEGACY_TREE_PROFESSIONS"], resourcefulness = L["LEGACY_TREE_RESOURCEFULNESS"] }
    for i, k in pairs(names) do names[i] = label[k] end
    return names
end

-- Seite: Legacy
local function BuildLegacyPage(p)
    BuildTreeColumns(p, 30)
    p.header = FS(p, 14, "LEFT")
    p.header:SetPoint("TOPLEFT", p, "TOPLEFT", 6, -6)
end

local function RefreshLegacyPage(p, d)
    local lg = d.legacy
    if not lg or not lg.trees or #lg.trees == 0 then
        p.header:SetText("")
        p.empty:SetText("|cffaaaaaa" .. L["No Legacy data (see /auilegacy)."] .. "|r")
        for _, tf in ipairs(p.trees) do tf:Hide() end
        return
    end
    p.empty:SetText("")
    local avail = lg.available and string.format("%s: |cff00ff00%d|r   ", L["Available Legacy points"], lg.available) or ""
    p.header:SetText(avail .. string.format("%s: |cffffd100%d|r |cffaaaaaa/ 16|r", L["Spent"], lg.spent or 0))
    local names = LegacyTreeNames(lg.trees)
    RenderTreeColumns(p, lg.trees, function(tree, t)
        return string.format("|cffffd100%s|r  |cffffffff%d|r", names[t] or (L["Tree"] .. " " .. t), tree.spent or 0)
    end)
end

-- ---------------------------------------------------------------------
-- Seiten: Inventar und Bank (Gegenstaende als Symbolraster mit Suche)
-- ---------------------------------------------------------------------
local ITEM_SIZE, ITEM_GAP = 34, 4

local function BuildItemPage(p)
    p.info = FS(p, 12, "LEFT")
    p.info:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -6)
    p.info:SetPoint("RIGHT", p, "RIGHT", -190, 0)
    p.info:SetWordWrap(false)
    local sb = CreateFrame("EditBox", nil, p, "SearchBoxTemplate")
    sb:SetSize(170, 20)
    sb:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, -2)
    sb:SetAutoFocus(false)
    local S = E:GetModule("Skins", true)
    if S and S.HandleEditBox then pcall(S.HandleEditBox, S, sb) end
    sb:HookScript("OnTextChanged", function() AUI:RefreshAltDetail() end)
    p.search = sb
    local sf = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -30)
    sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -24, 0)
    if S and S.HandleScrollBar and sf.ScrollBar then pcall(S.HandleScrollBar, S, sf.ScrollBar) end
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(DETAIL_W - 60, 10)
    sf:SetScrollChild(child)
    p.scroll, p.child, p.buttons = sf, child, {}
    p.empty = FS(p, 12, "CENTER")
    p.empty:SetPoint("CENTER", p, "CENTER")
    p.empty:SetWidth(DETAIL_W - 80)
    p.empty:SetWordWrap(true)
end

-- Gegenstaende nach den Kategorien des Taschen-Moduls gruppieren (Reihenfolge wie im Rucksack/in der Bank)
local function GroupItems(list, ctx)
    local groups, byKey = {}, {}
    for _, e in ipairs(list) do
        local key, title, order = "other", OTHER or L["Other"], 999
        if AUI.BagCategory then key, title, order = AUI.BagCategory(e.id, e.q, ctx, e.kr) end
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, order = order or 999, items = {} }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = e
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    for _, g in ipairs(groups) do
        table.sort(g.items, function(a, b)
            if (a.q or -1) ~= (b.q or -1) then return (a.q or -1) > (b.q or -1) end
            return (a.name or "") < (b.name or "")
        end)
    end
    return groups
end

local function SectionHeader(p, i)
    p.headers = p.headers or {}
    local h = p.headers[i]
    if not h then
        h = p.child:CreateFontString(nil, "OVERLAY")
        h:FontTemplate(FONT(), 13, "OUTLINE")
        h:SetJustifyH("LEFT")
        h.line = p.child:CreateTexture(nil, "ARTWORK")
        h.line:SetHeight(1)
        h.line:SetColorTexture(0, 1, 0.82, 0.35)
        p.headers[i] = h
    end
    return h
end

local function RefreshItemPage(p, store, emptyText, ctx)
    for _, b in ipairs(p.buttons) do b:Hide() end
    for _, h in ipairs(p.headers or {}) do h:Hide(); h.line:Hide() end
    if not (store and store.items) then
        p.info:SetText("")
        p.empty:SetText("|cffaaaaaa" .. emptyText .. "|r")
        return
    end
    p.empty:SetText("")
    local filter = (p.search and p.search:GetText() or ""):lower()
    local list = {}
    for _, e in ipairs(store.items) do
        if filter == "" or (e.name and e.name:lower():find(filter, 1, true)) then list[#list + 1] = e end
    end
    p.info:SetText(string.format("|cffffd100%s|r %d / %d   |cff888888|||r   |cffffd100%s|r %d   |cff888888|||r   |cffaaaaaa%s|r",
        L["Slots:"], store.used or 0, store.total or 0, L["Items:"], #store.items, FormatAgo(store.time)))
    local w = p.scroll:GetWidth()
    if not w or w < 50 then w = DETAIL_W - 60 end
    local cols = math.max(1, math.floor((w + ITEM_GAP) / (ITEM_SIZE + ITEM_GAP)))
    local step = ITEM_SIZE + ITEM_GAP
    local y, bi = 0, 0
    for gi, g in ipairs(GroupItems(list, ctx)) do
        local h = SectionHeader(p, gi)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", p.child, "TOPLEFT", 2, -y)
        h:SetText("|cffffd100" .. tostring(g.title) .. "|r  |cff888888(" .. #g.items .. ")|r")
        h:Show()
        h.line:ClearAllPoints()
        h.line:SetPoint("LEFT", h, "RIGHT", 6, 0)
        h.line:SetPoint("RIGHT", p.child, "RIGHT", -4, 0)
        h.line:Show()
        y = y + 20
        for i, e in ipairs(g.items) do
            bi = bi + 1
            local b = p.buttons[bi]
            if not b then b = IconButton(p.child, ITEM_SIZE); p.buttons[bi] = b end
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", p.child, "TOPLEFT", col * step, -(y + row * step))
            b.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            if e.q and e.q >= 2 then b:SetBackdropBorderColor(QualityColor(e.q)) else b:SetBackdropBorderColor(0.3, 0.3, 0.3) end
            local n = e.n or 1
            b.rank:SetText(n > 1 and (n >= 10000 and (math.floor(n / 1000) .. "k") or tostring(n)) or "")
            b.rank:SetTextColor(1, 1, 1)
            b.tip = e.link and { link = e.link } or { title = e.name or ("#" .. tostring(e.id)) }
            b:Show()
        end
        y = y + math.ceil(#g.items / cols) * step + 8
    end
    p.child:SetWidth(w)
    p.child:SetHeight(math.max(10, y))
end

local function RefreshInventoryPage(p, d)
    RefreshItemPage(p, d.inventory, L["No data yet - log in with this character."], "bags")
end

local function RefreshBankPage(p, d)
    RefreshItemPage(p, d.bank, L["Bank not recorded yet - open the bank once with this character."], "bank")
end

-- ---------------------------------------------------------------------
-- Fenster mit Reitern
-- ---------------------------------------------------------------------
local TABS = {
    { key = "armory",  title = "Armory",            build = BuildArmoryPage,  refresh = RefreshArmoryPage },
    { key = "details", title = "Character details", build = BuildDetailsPage, refresh = RefreshDetailsPage },
    { key = "talents", title = "Talents",           build = BuildTalentPage,  refresh = RefreshTalentPage },
    { key = "inventory", title = "Inventory",       build = BuildItemPage,    refresh = RefreshInventoryPage },
    { key = "bank",    title = "Bank",              build = BuildItemPage,    refresh = RefreshBankPage },
}

local function CreateDetailFrame()
    local f = CreateFrame("Frame", "AUI_AltDetailFrame", E.UIParent, "BackdropTemplate")
    f:SetSize(DETAIL_W, DETAIL_H)
    f:SetTemplate("Transparent")
    f:SetFrameStrata("HIGH")
    f:Hide()

    f.title = FS(f, 20, "LEFT")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    f.subtitle = FS(f, 13, "LEFT")
    f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    local S = E:GetModule("Skins")
    if S and S.HandleCloseButton then S:HandleCloseButton(f.close) end

    f.tabs, f.pages = {}, {}
    local tabW = (DETAIL_W - 28 - (#TABS - 1) * 4) / #TABS
    for i, def in ipairs(TABS) do
        local b = CreateFrame("Button", nil, f, "BackdropTemplate")
        b:SetSize(tabW, 24)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * (tabW + 4), -60)
        b:SetTemplate("Default")
        b.text = FS(b, 13, "CENTER")
        b.text:SetPoint("CENTER")
        b.text:SetText(L[def.title])
        b:SetScript("OnClick", function() f:SelectTab(def.key) end)
        f.tabs[def.key] = b
        local page = CreateFrame("Frame", nil, f)
        page:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -94)
        page:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
        page:Hide()
        def.build(page)
        f.pages[def.key] = page
    end

    function f:SelectTab(key)
        self.activeTab = key
        AUI.AltDB.DetailTab = key
        for k, page in pairs(self.pages) do page:SetShown(k == key) end
        for k, b in pairs(self.tabs) do
            if k == key then b:SetBackdropBorderColor(0, 1, 0.82); b.text:SetTextColor(0, 1, 0.82)
            else b:SetBackdropBorderColor(0.3, 0.3, 0.3); b.text:SetTextColor(1, 1, 1) end
        end
        AUI:RefreshAltDetail()
    end
    return f
end

function AUI:RefreshAltDetail()
    if not Detail or not Detail:IsShown() or not Detail.charKey then return end
    local d = AUI.AltDB and AUI.AltDB.Characters[Detail.charKey]
    if not d then Detail:Hide() return end
    local color = GetClassHexColor(d.class)
    Detail.title:SetText("|cff" .. color .. (d.name or "?") .. "|r")
    local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[d.class]) or d.class or ""
    local factionText = ""
    if d.faction == "Horde" then
        factionText = "  |TInterface\\FriendsFrame\\PlusManz-Horde:16:16|t |cffff4040" .. (FACTION_HORDE or "Horde") .. "|r"
    elseif d.faction == "Alliance" then
        factionText = "  |TInterface\\FriendsFrame\\PlusManz-Alliance:16:16|t |cff4d8cff" .. (FACTION_ALLIANCE or "Alliance") .. "|r"
    end
    Detail.subtitle:SetText(string.format("%s %s  |cffaaaaaa%s|r  |cff%s%s|r", L["Level"], d.level or "?", d.race or "", color, className) .. factionText)
    local isCurrent = Detail.charKey == AUI.CurrentCharKey
    for _, def in ipairs(TABS) do
        if def.key == Detail.activeTab then def.refresh(Detail.pages[def.key], d, isCurrent) end
    end
end

function AUI:ToggleAltDetail(charKey)
    if not Detail then Detail = CreateDetailFrame() end
    if Detail:IsShown() and Detail.charKey == charKey then Detail:Hide() return end
    Detail.charKey = charKey
    Detail:ClearAllPoints()
    Detail:SetPoint("TOPRIGHT", AUI_AltInfoFrame, "TOPLEFT", -4, 0)
    Detail:SetPoint("BOTTOMRIGHT", AUI_AltInfoFrame, "BOTTOMLEFT", -4, 0)
    Detail:Show()
    if AUI.UpdateBorderColors and not Detail.auiBorderApplied then
        pcall(AUI.UpdateBorderColors, AUI)
        Detail.auiBorderApplied = true
    end
    Detail:SelectTab(Detail.activeTab or AUI.AltDB.DetailTab or "armory")
end

-- =====================================================================
-- 5. FRONTEND (DASHBOARD)
-- =====================================================================
local UI = CreateFrame("Frame", "AUI_AltInfoFrame", E.UIParent, "BackdropTemplate")
UI:SetSize(1480, 640) 
UI:SetPoint("CENTER", E.UIParent, "CENTER", 0, 0)
UI:SetTemplate("Transparent")
UI:SetMovable(true)
UI:EnableMouse(true)
UI:RegisterForDrag("LeftButton")
UI:SetScript("OnDragStart", UI.StartMoving)
UI:SetScript("OnDragStop", UI.StopMovingOrSizing)
UI:SetFrameStrata("HIGH")
UI:Hide()

tinsert(UISpecialFrames, "AUI_AltInfoFrame")
UI:HookScript("OnHide", function() if Detail then Detail:Hide() end end)

UI.Title = UI:CreateFontString(nil, "OVERLAY")
UI.Title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 18, "SHADOWOUTLINE")
UI.Title:SetPoint("TOP", UI, "TOP", 0, -15)
UI.Title:SetText("|cff00ffd2A-UI|r " .. L["Alts"] .. " (TBC Classic)")

UI.CloseButton = CreateFrame("Button", nil, UI, "UIPanelCloseButton")
UI.CloseButton:SetPoint("TOPRIGHT", UI, "TOPRIGHT", -4, -4)
E:GetModule("Skins"):HandleCloseButton(UI.CloseButton)

UI.HeaderFrame = CreateFrame("Frame", nil, UI, "BackdropTemplate")
UI.HeaderFrame:SetPoint("RIGHT", UI, "RIGHT", -50, 0)
UI.HeaderFrame:SetHeight(24)
UI.HeaderFrame:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, -50)

UI.ScrollFrame = CreateFrame("ScrollFrame", "AUI_AltScrollFrame", UI, "UIPanelScrollFrameTemplate")
UI.ScrollFrame:SetPoint("TOPLEFT", UI.HeaderFrame, "BOTTOMLEFT", 0, -5)
UI.ScrollFrame:SetPoint("BOTTOMRIGHT", UI, "BOTTOMRIGHT", -50, 50) 

UI.ScrollChild = CreateFrame("Frame", nil, UI.ScrollFrame)
UI.ScrollChild:SetSize(UI.ScrollFrame:GetWidth(), 100)
UI.ScrollFrame:SetScrollChild(UI.ScrollChild)
UI.ScrollFrame:SetScript("OnSizeChanged", function(self, width)
    UI.ScrollChild:SetWidth(width)
    UI.HeaderFrame:SetWidth(width)
    if hCol3 and hGold and hDel then
        hCol3:SetWidth(math.max(150, width - 945 - 168))
    end
end)

if AUI_AltScrollFrameScrollBar and E:GetModule("Skins").HandleScrollBar then
    E:GetModule("Skins"):HandleScrollBar(AUI_AltScrollFrameScrollBar)
end

UI.BottomLine = CreateFrame("Frame", nil, UI, "BackdropTemplate")
UI.BottomLine:SetSize(1410, 2)
UI.BottomLine:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 20, 40)
UI.BottomLine:SetTemplate("Default")

UI.TotalGoldText = UI:CreateFontString(nil, "OVERLAY")
UI.TotalGoldText:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
UI.TotalGoldText:SetPoint("BOTTOMRIGHT", UI, "BOTTOMRIGHT", -50, 15)
UI.TotalGoldText:SetText("...")

UI.RoleCountText = UI:CreateFontString(nil, "OVERLAY")
UI.RoleCountText:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
UI.RoleCountText:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 25, 15)
UI.RoleCountText:SetText("")

-- =====================================================================
-- 6. SORTIERUNG & HEADER
-- =====================================================================
local function CreateHeaderBtn(text, width, anchor, sortKey)
    local btn = CreateFrame("Button", nil, UI.HeaderFrame, "BackdropTemplate")
    btn:SetSize(width, 24)
    btn:SetTemplate("Transparent")
    if type(anchor) == "table" then btn:SetPoint("LEFT", anchor, "RIGHT", 0, 0) else btn:SetPoint("LEFT", UI.HeaderFrame, "LEFT", anchor or 0, 0) end
    
    btn.text = btn:CreateFontString(nil, "OVERLAY")
    btn.text:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 12, "NONE")
    btn.text:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.text:SetText(text)
    btn.text:SetTextColor(1, 0.82, 0)
    
    btn:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    btn:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
    
    btn:SetScript("OnClick", function()
        if sortKey == "none" then return end
        if AUI.AltSortBy == sortKey then
            AUI.AltSortAsc = not AUI.AltSortAsc
        else
            AUI.AltSortBy = sortKey
            AUI.AltSortAsc = false
        end
        AUI:UpdateAltUI()
    end)
    
    return btn
end

local hFac = CreateHeaderBtn("", 20, 0, "faction")
local hClass = CreateHeaderBtn(L["Class"], 40, hFac, "class")
local hName = CreateHeaderBtn(L["Name"], 130, hClass, "name")
local hRealm = CreateHeaderBtn(L["Realm"], 130, hName, "realm")
local hGuild = CreateHeaderBtn(L["Guild"], 130, hRealm, "guild")
local hSpec = CreateHeaderBtn(isRetail and (L["Spec"]) or (L["Talents"]), 110, hGuild, "spec")
local hRole = CreateHeaderBtn(L["Role"], 45, hSpec, "role")
local hLvl = CreateHeaderBtn(L["Lvl"], 35, hRole, "level")
local hGS = CreateHeaderBtn(isRetail and (L["Avg. iLvl"]) or (L["iLvl"]), 45, hLvl, "ilvl")
local hProf = CreateHeaderBtn(L["Professions"], 95, hGS, "none")
local hPlayed = CreateHeaderBtn(L["Playtime"], 65, hProf, "played")
local hCol1 = CreateHeaderBtn(L["Honor"], 70, hPlayed, "honor")
local hCol2 = CreateHeaderBtn(L["PvP Rank"], 80, hCol1, "pvpRank")
local hDel = CreateHeaderBtn(L["Delete"], 48, UI.HeaderFrame, "none")
hDel:ClearAllPoints(); hDel:SetPoint("RIGHT", UI.HeaderFrame, "RIGHT", 0, 0)
local hGold = CreateHeaderBtn(L["Gold"], 130, hDel, "gold")
hGold:ClearAllPoints(); hGold:SetPoint("RIGHT", hDel, "LEFT", 0, 0)
local hCol3 = CreateHeaderBtn(L["Note"], 55, hCol2, "none")
hCol3:ClearAllPoints(); hCol3:SetPoint("LEFT", hCol2, "RIGHT", 0, 0); hCol3:SetPoint("RIGHT", hGold, "LEFT", 0, 0)


local altLines = {}

-- =====================================================================
-- 7. UI UPDATE LOGIK
-- =====================================================================
local function GetSpecTooltipLines(data)
    local specText = tostring(data.spec or "")
    local values = {}
    for n in string.gmatch(specText, "%d+") do
        values[#values+1] = tonumber(n)
        if #values == 3 then break end
    end
    -- Talent data is serialized as "Arms / Fury / Protection". Build all
    -- three rows, even when a stored rank is zero or omitted.
    for i = #values + 1, 3 do values[i] = 0 end
    local names = {
        WARRIOR={"Arms","Fury","Protection"}, PALADIN={"Holy","Protection","Retribution"},
        HUNTER={"Beast Mastery","Marksmanship","Survival"}, ROGUE={"Assassination","Combat","Subtlety"},
        PRIEST={"Discipline","Holy","Shadow"}, SHAMAN={"Elemental","Enhancement","Restoration"},
        MAGE={"Arcane","Fire","Frost"}, WARLOCK={"Affliction","Demonology","Destruction"},
        DRUID={"Balance","Feral Combat","Restoration"},
    }
    local classNames = names[data.class]
    if not classNames then return {} end
    local lines, best, bestPoints = {}, nil, -1
    for i = 1, 3 do
        local name = classNames[i]
        lines[i] = L[name] .. ": " .. tostring(values[i])
        if values[i] > bestPoints then best, bestPoints = name, values[i] end
    end
    if best then lines[4] = L["Main specialization:"] .. " " .. L[best] end
    return lines
end

function AUI:UpdateAltUI()
    if not AUI.AltDB or not AUI.AltDB.Characters then return end
    
    UpdateCurrentAltInfo() 
    UpdateWarbandGold()
    
    hCol1.text:SetText(L["Honor"])
    hCol2.text:SetText(L["PvP Rank"])
    hCol3.text:SetText(L["Note"])
    
    for _, line in ipairs(altLines) do line:Hide() end
    
    local sortedAlts = {}
    local totalGold = (isRetail and AUI.AltDB.WarbandGold) or 0
    local totalPlayedSeconds = 0
    local countTank, countHeal, countDPS = 0, 0, 0
    
    for charKey, data in pairs(AUI.AltDB.Characters) do
        data.charKey = charKey
        -- gespeicherte Verteilung/Rolle aus den gespeicherten Baeumen nachziehen (auch fuer Charaktere,
        -- die seit dem Update nicht eingeloggt waren)
        local trees = (data.talentGroups and data.talentGroups[data.activeTalentGroup or 1]) or data.talentTrees
        local sp, ro = SpecFromTrees(data.class, trees)
        if sp then data.spec, data.role = sp, ro end
        table.insert(sortedAlts, data)
        totalGold = totalGold + (data.gold or 0)
        totalPlayedSeconds = totalPlayedSeconds + (data.played or 0)
        
        if data.role == "Tank" then countTank = countTank + 1
        elseif data.role == "Heal" then countHeal = countHeal + 1
        elseif data.role == "DPS" then countDPS = countDPS + 1 end
    end
    
    local sortCol = AUI.AltSortBy
    local asc = AUI.AltSortAsc
    
    table.sort(sortedAlts, function(a, b)
        local valA = a[sortCol] or 0
        local valB = b[sortCol] or 0
        
        if type(valA) ~= type(valB) then
            valA = tostring(valA)
            valB = tostring(valB)
        end
        
        if type(valA) == "string" and type(valB) == "string" then
            if asc then return valA < valB else return valA > valB end
        end
        if asc then return valA < valB else return valA > valB end
    end)
    
    local yOffset = 0
    for i, data in ipairs(sortedAlts) do
        local line = altLines[i]
        if not line then
            line = CreateFrame("Button", nil, UI.ScrollChild, "BackdropTemplate")
            line:SetSize(UI.ScrollChild:GetWidth(), 26)
            line:SetTemplate("Transparent")
            line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            
            line.factionIcon = line:CreateTexture(nil, "ARTWORK")
            line.factionIcon:SetSize(16, 16)
            line.factionIcon:SetPoint("LEFT", line, "LEFT", 2, 0)
            
            line.classIcon = line:CreateTexture(nil, "ARTWORK")
            line.classIcon:SetSize(16, 16)
            line.classIcon:SetPoint("CENTER", line, "LEFT", 40, 0)
            
            line.name = line:CreateFontString(nil, "OVERLAY")
            line.name:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.name:SetPoint("LEFT", line, "LEFT", 60, 0)
            line.name:SetWidth(126)
            line.name:SetJustifyH("CENTER")
            line.name:SetWordWrap(false)
            
            line.realm = line:CreateFontString(nil, "OVERLAY")
            line.realm:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.realm:SetPoint("LEFT", line, "LEFT", 190, 0)
            line.realm:SetWidth(126)
            line.realm:SetJustifyH("CENTER")
            line.realm:SetWordWrap(false)
            line.realm:SetTextColor(0.6, 0.6, 0.6)
            
            line.guild = line:CreateFontString(nil, "OVERLAY")
            line.guild:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.guild:SetPoint("LEFT", line, "LEFT", 320, 0)
            line.guild:SetWidth(130)
            line.guild:SetJustifyH("CENTER")
            line.guild:SetWordWrap(false)
            line.guild:SetTextColor(0.4, 0.8, 0.2)
            
            line.spec = line:CreateFontString(nil, "OVERLAY")
            line.spec:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.spec:SetPoint("LEFT", line, "LEFT", 450, 0)
            line.spec:SetWidth(110)
            line.spec:SetJustifyH("CENTER")
            line.spec:EnableMouse(true)
            line.spec:SetScript("OnEnter", function(self)
                local rowData = self.rowData
                if not rowData then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                local title = L and L["AUI_ALT_SPEC_TOOLTIP_TITLE"]
                if title == true or title == "AUI_ALT_SPEC_TOOLTIP_TITLE" then title = L["Talent Specialization"] end
                local specLines = GetSpecTooltipLines(rowData)
                GameTooltip:SetText(title, 1, 0.82, 0)
                for i = 1, #specLines do
                    GameTooltip:AddLine(specLines[i], 1, 1, 1, true)
                end
                GameTooltip:Show()
            end)
            line.spec:SetScript("OnLeave", function() GameTooltip:Hide() end)
            
            line.role = line:CreateFontString(nil, "OVERLAY")
            line.role:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.role:SetPoint("LEFT", line, "LEFT", 560, 0)
            line.role:SetWidth(45)
            line.role:SetJustifyH("CENTER")
            
            line.level = line:CreateFontString(nil, "OVERLAY")
            line.level:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.level:SetPoint("LEFT", line, "LEFT", 605, 0)
            line.level:SetWidth(35)
            line.level:SetJustifyH("CENTER")
            
            line.ilvl = line:CreateFontString(nil, "OVERLAY")
            line.ilvl:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.ilvl:SetPoint("LEFT", line, "LEFT", 640, 0)
            line.ilvl:SetWidth(45)
            line.ilvl:SetJustifyH("CENTER")
            
            line.prof = line:CreateFontString(nil, "OVERLAY")
            line.prof:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.prof:SetPoint("LEFT", line, "LEFT", 685, 0)
            line.prof:SetWidth(95)
            line.prof:SetJustifyH("CENTER")
            
            line.profBtn = CreateFrame("Button", nil, line)
            line.profBtn:SetAllPoints(line.prof)
            line.profBtn:SetScript("OnEnter", function(self)
                local key = self:GetParent().charKey
                if key and AUI.AltDB.Characters[key] then
                    local d = AUI.AltDB.Characters[key]
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:ClearLines()
                    GameTooltip:AddLine(string.format(L["Primary Professions of %s"], d.name or (L["Unknown"])), 1, 0.82, 0)
                    
                    local found = false
                    if d.p1Name or d.p1Icon then
                        local n = d.p1Name or (L["Professions"])
                        local iStr = d.p1Icon and ("|T"..d.p1Icon..":16|t ") or ""
                        local bonusStr = (d.p1Mod and d.p1Mod > 0) and (" |cff00ff00(+"..d.p1Mod..")|r") or ""
                        GameTooltip:AddDoubleLine(iStr .. n, (d.p1Skill or 0) .. bonusStr .. " / " .. (d.p1Max or 0), 1, 1, 1, 1, 1, 1)
                        found = true
                    end
                    if d.p2Name or d.p2Icon then
                        local n = d.p2Name or (L["Professions"])
                        local iStr = d.p2Icon and ("|T"..d.p2Icon..":16|t ") or ""
                        local bonusStr = (d.p2Mod and d.p2Mod > 0) and (" |cff00ff00(+"..d.p2Mod..")|r") or ""
                        GameTooltip:AddDoubleLine(iStr .. n, (d.p2Skill or 0) .. bonusStr .. " / " .. (d.p2Max or 0), 1, 1, 1, 1, 1, 1)
                        found = true
                    end
                    
                    if not found then
                        GameTooltip:AddLine(L["No primary professions learned."], 0.5, 0.5, 0.5)
                    end
                    
                    GameTooltip:Show()
                end
            end)
            line.profBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            
            line.played = line:CreateFontString(nil, "OVERLAY")
            line.played:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.played:SetPoint("LEFT", line, "LEFT", 780, 0)
            line.played:SetWidth(65)
            line.played:SetJustifyH("CENTER")
            line.played:SetTextColor(0.8, 0.8, 0.8)
            
            line.col1 = line:CreateFontString(nil, "OVERLAY")
            line.col1:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.col1:SetJustifyH("CENTER")
            
            line.col2 = line:CreateFontString(nil, "OVERLAY")
            line.col2:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.col2:SetJustifyH("CENTER")
            
            line.col3 = line:CreateFontString(nil, "OVERLAY")
            line.col3:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
            line.col3:SetJustifyH("CENTER")
            
            line.col4 = line:CreateFontString(nil, "OVERLAY")
            line.col4:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.col4:SetJustifyH("CENTER")
            
            line.col5 = line:CreateFontString(nil, "OVERLAY")
            line.col5:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.col5:SetJustifyH("CENTER")

            line.noteBtn = CreateFrame("Button", nil, line)
            line.noteBtn:SetScript("OnEnter", function(self)
                local parent = self:GetParent()
                local key = parent and parent.charKey
                if key and AUI.AltDB.Characters[key] then
                    local d = AUI.AltDB.Characters[key]
                    if d.note and d.note ~= "" then
                        GameTooltip:SetOwner(self, "ANCHOR_TOP")
                        GameTooltip:ClearLines()
                        GameTooltip:AddLine(d.name or L["Alt"], 1, 1, 1)
                        GameTooltip:AddLine("|cff00ffd2" .. (L["Notes / Details"]) .. ":|r " .. d.note, 1, 1, 0.8, true)
                        GameTooltip:Show()
                    end
                end
            end)
            line.noteBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            line.noteBtn:SetScript("OnClick", function(self)
                local parent = self:GetParent()
                local key = parent and parent.charKey
                if key and AUI.AltDB.Characters[key] then
                    ShowAltNoteEditor(key)
                end
            end)
            
            line.gold = line:CreateFontString(nil, "OVERLAY")
            line.gold:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
            line.gold:ClearAllPoints()
            line.gold:SetPoint("CENTER", line, "RIGHT", -113, 0)
            line.gold:SetWidth(130)
            line.gold:SetJustifyH("CENTER")
            
            line.delBtn = CreateFrame("Button", nil, line)
            line.delBtn:SetSize(16, 16)
            line.delBtn:SetPoint("RIGHT", line, "RIGHT", -16, 0)
            line.delBtn.tex = line.delBtn:CreateTexture(nil, "ARTWORK")
            line.delBtn.tex:SetAllPoints()
            line.delBtn.tex:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-NotReady")
            line.delBtn:SetScript("OnEnter", function(self) self.tex:SetVertexColor(1, 0, 0) end)
            line.delBtn:SetScript("OnLeave", function(self) self.tex:SetVertexColor(1, 1, 1) end)
            line.delBtn:SetScript("OnClick", function(self)
                local key = self:GetParent().charKey
                if key and AUI.AltDB.Characters[key] then
                    StaticPopup_Show("AUI_DELETE_ALT", AUI.AltDB.Characters[key].name or L["Alt"], nil, { charKey = key })
                end
            end)

            line:SetScript("OnClick", function(self, btn)
                if btn == "RightButton" and self.charKey and AUI.AltDB.Characters[self.charKey] then
                    ShowAltNoteEditor(self.charKey)
                elseif btn == "LeftButton" and self.charKey and AUI.AltDB.Characters[self.charKey] then
                    AUI:ToggleAltDetail(self.charKey)
                end
            end)
            
            altLines[i] = line
        end
        
        if data.faction == "Horde" then
            line.factionIcon:SetTexture("Interface\\FriendsFrame\\PlusManz-Horde")
        elseif data.faction == "Alliance" then
            line.factionIcon:SetTexture("Interface\\FriendsFrame\\PlusManz-Alliance")
        else
            line.factionIcon:SetTexture("Interface\\Icons\\INV_BannerPVP_03")
        end
        
        local classColor = GetClassHexColor(data.class)
        line.classIcon:SetTexture("Interface\\WorldStateFrame\\ICONS-CLASSES")
        line.classIcon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[data.class] or {0, 1, 0, 1}))
        line.name:SetText("|cff" .. classColor .. data.name .. "|r")
        line.realm:SetText(data.realm or "")
        line.guild:SetText(data.guild == "-" and "-" or "<" .. data.guild .. ">")
        line.spec:SetText(data.spec or "-")
        line.spec.rowData = data
        
        local roleStr = "-"
        if data.role == "Tank" then
            roleStr = "|cff00aaff" .. L["Tank"] .. "|r"
        elseif data.role == "Heal" then
            roleStr = "|cff00ff00" .. L["Heal"] .. "|r"
        elseif data.role == "DPS" then
            roleStr = "|cffff4444" .. L["DPS"] .. "|r"
        end
        line.role:SetText(roleStr)
        
        line.level:SetText(data.level or "?")
        
        local ilvl = data.ilvl or 0
        local colorStr = "|cffffffff"
        if ilvl >= AUI_CONFIG.IlvlEpic then colorStr = "|cffa335ee"
        elseif ilvl >= AUI_CONFIG.IlvlRare then colorStr = "|cff0070dd"
        elseif ilvl >= AUI_CONFIG.IlvlUncommon then colorStr = "|cff1eff00" end
        line.ilvl:SetText(ilvl > 0 and (colorStr .. ilvl .. "|r") or "-")
        
        local profStr = ""
        if data.p1Icon then profStr = profStr .. "|T" .. data.p1Icon .. ":14|t " .. (data.p1Skill or 0) end
        if data.p2Icon then profStr = profStr .. "  |T" .. data.p2Icon .. ":14|t " .. (data.p2Skill or 0) end
        line.prof:SetText(profStr == "" and "-" or profStr)
        
        line.played:SetText(FormatPlayed(data.played))
        
        if isRetail then
            line.noteBtn:Hide()
            local ids = GetDynamicCurrencyIDs()
            line.col1:SetPoint("LEFT", line, "LEFT", 845, 0); line.col1:SetWidth(40)
            line.col1:SetText(data.cofferKeys or 0)
            
            local catCol = (data.catalyst or 0) > 0 and "|cff00ff00" or "|cff888888"
            line.col2:SetPoint("LEFT", line, "LEFT", 835, 0); line.col2:SetWidth(40)
            line.col2:SetText(catCol .. (data.catalyst or 0) .. "|r")
            
            local mScore = data.mplusScore or 0
            local cScore = (mScore > 2000 and "|cffff8000") or (mScore > 1000 and "|cffa335ee") or "|cffffffff"
            line.col3:SetPoint("LEFT", line, "LEFT", 875, 0); line.col3:SetWidth(60)
            line.col3:SetText(cScore .. mScore .. "|r")
            
            line.col4:SetPoint("LEFT", line, "LEFT", 935, 0); line.col4:SetWidth(120)
            line.col4:SetText(data.keystone or "-")
            
            local cV, cC, cH, cM = data.crestV or 0, data.crestC or 0, data.crestH or 0, data.crestM or 0
            line.col5:SetPoint("LEFT", line, "LEFT", 1055, 0); line.col5:SetWidth(230)
            line.col5:SetText(string.format("|T%s:14|t %d | |T%s:14|t %d | |T%s:14|t %d | |T%s:14|t %d", 
                GetCurrencyIcon(ids.CrestVet), cV, 
                GetCurrencyIcon(ids.CrestChamp), cC, 
                GetCurrencyIcon(ids.CrestHero), cH, 
                GetCurrencyIcon(ids.CrestMyth), cM))
        else
            line.col1:SetPoint("LEFT", line, "LEFT", 845, 0); line.col1:SetWidth(70)
            line.col1:SetText("|cff00ffd2" .. (data.honor or 0) .. "|r")
            line.col2:SetPoint("LEFT", line, "LEFT", 915, 0); line.col2:SetWidth(80)
            line.col2:SetText((data.pvpRank and data.pvpRank > 0) and (L["Rank"] .. " " .. data.pvpRank) or "-")
            line.col3:SetPoint("LEFT", line, "LEFT", 995, 0); line.col3:SetPoint("RIGHT", line, "RIGHT", -178, 0)
            line.noteBtn:SetAllPoints(line.col3); line.noteBtn:Show()
            line.col3:SetText((data.note and data.note ~= "") and "|cffffff99...|r" or "|cff666666-|r")
        end
        
        line.gold:SetText(FormatGold(data.gold or 0))
        line.charKey = data.charKey
        
        line:SetWidth(UI.ScrollChild:GetWidth())
        line:ClearAllPoints()
        line:SetPoint("TOP", UI.ScrollChild, "TOP", 0, yOffset)
        line:Show()
        
        yOffset = yOffset - 30
    end
    
    UI.ScrollChild:SetHeight(math.abs(yOffset))
    
    local playedStr = FormatPlayed(totalPlayedSeconds)
    if isRetail then
        local warbandStr = FormatGold(AUI.AltDB.WarbandGold or 0)
        UI.TotalGoldText:SetText(string.format(L["ALTS_SUMMARY_RETAIL"], playedStr, warbandStr, FormatGold(totalGold)))
        UI.RoleCountText:SetText(string.format(L["ALTS_ROLES"], countTank, countHeal, countDPS))
    else
        UI.TotalGoldText:SetText(string.format(L["Playtime (Account): |cffdddddd%s|r   |   Total Gold: |cff00ffd2%s|r"], playedStr, FormatGold(totalGold)))
        UI.RoleCountText:SetText(string.format(L["ALTS_ROLES_CHARS"], #sortedAlts, countTank, countHeal, countDPS))
    end

    if AUI.UpdateBorderColors then
        AUI:UpdateBorderColors()
    end
end

E:RegisterChatCommand("alts", function()
    if AUI_AltInfoFrame:IsShown() then
        AUI_AltInfoFrame:Hide()
    else
        AUI:UpdateAltUI()
        AUI_AltInfoFrame:Show()
    end
end)