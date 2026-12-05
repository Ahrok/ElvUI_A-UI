local E, L, V, P, G = unpack(ElvUI)
-- Kompatibilitaet: neuere Clients (Forever, Retail) haben die Gegenstands-Funktionen nur noch in C_Item
local GetItemInfo        = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemCount       = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemSpell       = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local AUI = E:GetModule('A-UI')
local S = E:GetModule('Skins')

-- =====================================================================
-- 1. DEFAULTS (WOW FOREVER / CLASSIC ERA)
-- =====================================================================
P["AUI"] = P["AUI"] or {}
P["AUI"]["characterStats"] = {
    enable = true,
    hideBlizzardStats = true,
    showItemLevel = true,
    showDurability = true,
    showRepairCost = true,
    showEnchants = true,
    showMissingEnchants = true,
    missingEnchantGlow = true,
    armory = true,             -- Armory-Ansicht: grosses Modell, Plaetze am Rand, Texte daneben
    smoothSwitch = true,       -- weicher Uebergang beim Wechsel Armory <-> schmale Ansicht
    showItemNames = true,      -- Gegenstandsname neben dem Platz (Qualitaetsfarbe)
    itemNameSmoke = true,      -- leichter Rauch-Hintergrund in Qualitaetsfarbe hinter den Texten
    showAvgItemLevel = true,   -- durchschnittliche (angelegte) Gegenstandsstufe ueber dem Modell
    fontSizes = {
        statText = 11,
        enchantText = 10,
        itemLevelText = 14,
        durabilityText = 10,
        repairCostText = 10,
    },
    categories = {
        general = true,
        attributes = true,
        melee = true,
        ranged = true,
        spell = true,
        defense = true,
        resistances = true,
    }
}

-- =====================================================================
-- 2. STATS FRAME & EXTERNE SCROLLBAR
-- =====================================================================
-- Kind des Charakterfensters: andere Addons (z. B. Camelot) docken rechts daneben an, weil sie die
-- Kinder des Charakterfensters mitmessen. Beim Uebergang wird weder umgehaengt noch abgeschnitten.
local StatsFrame = CreateFrame("Frame", "AUI_CharacterStatsFrame", _G.CharacterFrame or UIParent, "BackdropTemplate")
StatsFrame:SetWidth(245)
StatsFrame:SetTemplate("Transparent")
StatsFrame:Hide()

local scrollFrame = CreateFrame("ScrollFrame", "AUI_StatsScrollFrame", StatsFrame)
scrollFrame:SetPoint("TOPLEFT", StatsFrame, "TOPLEFT", 6, -52)
scrollFrame:SetPoint("BOTTOMRIGHT", StatsFrame, "BOTTOMRIGHT", -6, 6)

local scrollChild = CreateFrame("Frame", nil, scrollFrame)
scrollChild:SetSize(233, 1)
scrollFrame:SetScrollChild(scrollChild)

local scrollBar = CreateFrame("Slider", "AUI_StatsScrollBar", StatsFrame, "BackdropTemplate")
scrollBar:SetPoint("TOPLEFT", StatsFrame, "TOPRIGHT", 1, 0)
scrollBar:SetPoint("BOTTOMLEFT", StatsFrame, "BOTTOMRIGHT", 1, 0)
scrollBar:SetWidth(4)
scrollBar:SetTemplate("Transparent")

local thumb = scrollBar:CreateTexture(nil, "OVERLAY")
thumb:SetTexture(E.media.normTex)
thumb:SetVertexColor(0.35, 0.35, 0.35, 1)
thumb:SetSize(4, 30)
scrollBar:SetThumbTexture(thumb)
scrollBar:SetOrientation("VERTICAL")
scrollBar:SetMinMaxValues(0, 1)
scrollBar:SetValue(0)

local isUpdatingScroll = false
scrollFrame:SetScript("OnScrollRangeChanged", function(_, xrange, yrange)
    scrollBar:SetMinMaxValues(0, math.max(1, yrange))
    if yrange <= 0 then
        scrollBar:Hide()
    else
        scrollBar:Show()
    end
end)

scrollFrame:SetScript("OnVerticalScroll", function(_, offset)
    if not isUpdatingScroll then
        isUpdatingScroll = true
        scrollBar:SetValue(offset)
        isUpdatingScroll = false
    end
end)

scrollBar:SetScript("OnValueChanged", function(_, value)
    if not isUpdatingScroll then
        isUpdatingScroll = true
        scrollFrame:SetVerticalScroll(value)
        isUpdatingScroll = false
    end
end)

StatsFrame:EnableMouseWheel(true)
StatsFrame:SetScript("OnMouseWheel", function(_, delta)
    local cur = scrollFrame:GetVerticalScroll()
    local maxScroll = scrollFrame:GetVerticalScrollRange()
    local step = 25
    if delta > 0 then
        local newScroll = math.max(0, cur - step)
        scrollFrame:SetVerticalScroll(newScroll)
        scrollBar:SetValue(newScroll)
    else
        local newScroll = math.min(maxScroll, cur + step)
        scrollFrame:SetVerticalScroll(newScroll)
        scrollBar:SetValue(newScroll)
    end
end)

local scanTooltip = CreateFrame("GameTooltip", "AUI_StatsScanTooltip", UIParent, "GameTooltipTemplate")
scanTooltip:SetOwner(UIParent, "ANCHOR_NONE")

-- =====================================================================
-- 3. HILFSFUNKTIONEN FÜR ROWS, TOOLTIPS & TAINT-SCHUTZ
-- =====================================================================
local rows = {}
local rowIndex = 0
local font = E.media.normFont or "Interface\\AddOns\\ElvUI\\Core\\Media\\Fonts\\Expressway.ttf"

local function SafeNumber(val, default)
    if val == nil then return default or 0 end
    local ok, num = pcall(function() return val + 0 end)
    if ok and type(num) == "number" then
        return num
    end
    return default or 0
end

-- =====================================================================
-- TREFFERCHANCE: Blizzards GetHitModifier() liefert in Forever nicht immer alles (Talente bzw.
-- Ausruestung fehlen je nach Client). Deshalb zusaetzlich selbst zaehlen: "Anlegen:"- und aktive
-- "Set:"-Zeilen der angelegten Gegenstaende sowie die aktuellen Talentraenge. Angezeigt wird der
-- groessere Wert aus API und eigener Summe, der Tooltip zeigt die Aufschluesselung.
-- =====================================================================
local hitCache
local function Plain(t)
    if t == nil then return nil end
    if issecretvalue and issecretvalue(t) then return nil end
    return type(t) == "string" and t or nil
end
-- Liefert Art ("hit" oder "crit"), Prozentwert und Geltung { melee, ranged, spell } oder nil
local function ParseStat(text)
    text = Plain(text)
    if not text then return end
    local low = string.lower(text)
    -- Chance, getroffen zu werden (Verteidigung) zaehlt nicht
    if low:find("getroffen") or low:find("be hit") or low:find("chance to be") or low:find("be critically") or low:find("gegen euch") or low:find("against you") then return end
    local stat
    if low:find("kritische") or low:find("critical") then stat = "crit"
    elseif low:find("trefferchance") or low:find("zu treffen") or low:find("chance to hit") then stat = "hit" end
    if not stat then return end
    -- Zahlen auch mit Nachkommastellen ("1.0%", "1,5%")
    local num = low:match("um ([%d]+[%.,]?%d*)%s*%%") or low:match("by ([%d]+[%.,]?%d*)%s*%%") or low:match("([%d]+[%.,]?%d*)%s*%%")
    local pct = num and tonumber((num:gsub(",", ".")))
    if not pct then return end
    local spell = low:find("zauber") or low:find("spell")
    local melee = low:find("nahkampf") or low:find("melee")
    local ranged = low:find("fernkampf") or low:find("ranged")
    local scope = { spell = spell and true, melee = melee and true, ranged = ranged and true }
    if not (spell or melee or ranged) then scope.melee, scope.ranged = true, true end
    return stat, pct, scope
end
-- Kompatibel zur bisherigen Auswertung (nur Treffer)
local function ParseHit(text)
    local stat, pct, scope = ParseStat(text)
    if stat ~= "hit" then return end
    return pct, scope
end

local scanTip
local function ScanLines(setter, ...)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "AUI_StatsHitScan", nil, "GameTooltipTemplate")
    end
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:ClearLines()
    local ok = pcall(scanTip[setter], scanTip, ...)
    if not ok then return {} end
    local out = {}
    for i = 1, scanTip:NumLines() do
        local fs = _G["AUI_StatsHitScanTextLeft" .. i]
        local t = fs and Plain(fs:GetText())
        if t then out[#out + 1] = t end
    end
    return out
end

local function Add(res, src, stat, pct, scope, label)
    local t = res[src][stat]
    for _, k in ipairs({ "melee", "ranged", "spell" }) do
        if scope[k] then t[k] = t[k] + pct end
    end
    res.list[#res.list + 1] = { src = src, stat = stat, pct = pct, scope = scope, label = label }
end

local function NewBucket() return { hit = { melee = 0, ranged = 0, spell = 0 }, crit = { melee = 0, ranged = 0, spell = 0 } } end

local function HitSources()
    if hitCache then return hitCache end
    local res = { gear = NewBucket(), talent = NewBucket(), list = {} }
    local onEquip = Plain(ITEM_SPELL_TRIGGER_ONEQUIP) or "Equip:"
    local setPrefix = (Plain(ITEM_SET_BONUS) or "Set: %s"):gsub("%%s", "")
    local seenSet = {}
    for slot = 1, 18 do
        if GetInventoryItemLink("player", slot) then
            local name
            for i, line in ipairs(ScanLines("SetInventoryItem", "player", slot)) do
                if i == 1 then name = line end
                local isEquip = line:sub(1, #onEquip) == onEquip
                local isSet = line:sub(1, #setPrefix) == setPrefix
                if (isEquip or (isSet and not seenSet[line])) then
                    local stat, pct, scope = ParseStat(line)
                    if stat then
                        if isSet then seenSet[line] = true end
                        Add(res, "gear", stat, pct, scope, isSet and line or name)
                    end
                end
            end
        end
    end
    -- Talente: Beschreibung des aktuellen Rangs (ohne "Naechster Rang"). Nur Trefferchance: Krit-Talente
    -- gelten oft nur fuer bestimmte Faehigkeiten oder Waffen und stecken ohnehin im Spielwert.
    local nextRank = Plain(TOOLTIP_TALENT_NEXT_RANK) or "Next rank:"
    local function FromLines(lines, label)
        for _, line in ipairs(lines) do
            if line:find(nextRank, 1, true) or line:lower():find("next rank") or line:lower():find("chster rang") then break end
            local pct, scope = ParseHit(line)
            if pct and pct > 0 then Add(res, "talent", "hit", pct, scope, label) return true end
        end
    end
    local modern = false
    -- Forever: modernes Talentsystem (C_ClassTalents + C_Traits)
    local okC, cfg = pcall(function() return C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID() end)
    if okC and cfg and C_Traits and C_Traits.GetConfigInfo then
        local okI, info = pcall(C_Traits.GetConfigInfo, cfg)
        for _, treeID in ipairs(okI and info and info.treeIDs or {}) do
            local okN, ids = pcall(C_Traits.GetTreeNodes, treeID)
            for _, id in ipairs(okN and ids or {}) do
                local ok, ni = pcall(C_Traits.GetNodeInfo, cfg, id)
                local rank = ok and ni and (ni.ranksPurchased or ni.activeRank or ni.currentRank) or 0
                if rank > 0 then
                    modern = true
                    local entryID = (ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1])
                    local sid, label
                    local okE, ei = pcall(C_Traits.GetEntryInfo, cfg, entryID or 0)
                    if okE and ei and ei.definitionID then
                        local okD, di = pcall(C_Traits.GetDefinitionInfo, ei.definitionID)
                        if okD and di then
                            sid = di.spellID or di.overriddenSpellID
                            label = Plain(sid and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or (GetSpellInfo and GetSpellInfo(sid)))) or Plain(di.overrideName)
                        end
                    end
                    label = label or "?"
                    local found = false
                    -- 1) Tooltip des Talents auf dem gelernten Rang
                    if entryID and C_TooltipInfo and C_TooltipInfo.GetTraitEntry then
                        local okT, ti = pcall(C_TooltipInfo.GetTraitEntry, entryID, rank)
                        if okT and ti and ti.lines then
                            local lines = {}
                            for _, l in ipairs(ti.lines) do lines[#lines + 1] = Plain(l.leftText) end
                            found = FromLines(lines, label)
                        end
                    end
                    if not found and entryID and GameTooltip.SetTraitEntry then
                        found = FromLines(ScanLines("SetTraitEntry", entryID, rank), label)
                    end
                    -- 2) Zauberbeschreibung (gilt je Rang -> mal gelernte Raenge, wenn mehrere Raenge)
                    if not found and sid then
                        local desc = Plain((C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(sid)) or (GetSpellDescription and GetSpellDescription(sid)))
                        local pct, scope = ParseHit(desc)
                        if pct and pct > 0 then
                            local maxR = ni.maxRanks or 1
                            if maxR > 1 and rank > 1 and pct * maxR <= 10 then pct = pct * rank end
                            Add(res, "talent", "hit", pct, scope, label)
                        end
                    end
                end
            end
        end
    end
    if not modern and GetNumTalentTabs and GetTalentInfo then
        for tab = 1, GetNumTalentTabs() do
            for i = 1, (GetNumTalents(tab) or 0) do
                local tname, _, _, _, rank = GetTalentInfo(tab, i)
                if rank and SafeNumber(rank, 0) > 0 then
                    for _, line in ipairs(ScanLines("SetTalent", tab, i)) do
                        if line:find(nextRank, 1, true) then break end
                        local pct, scope = ParseHit(line)
                        if pct then Add(res, "talent", "hit", pct, scope, Plain(tname) or "?") break end
                    end
                end
            end
        end
    end
    hitCache = res
    return res
end
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function() hitCache = nil end)
end

-- Diagnose: /auihit listet gefundene Quellen und alle gelernten Talente mit ihrem Text
SLASH_AUIHIT1 = "/auihit"
SlashCmdList.AUIHIT = function()
    hitCache = nil
    local res = HitSources()
    print("|cff00ffd2A-UI|r Treffer/Krit-Quellen:")
    for _, e in ipairs(res.list) do
        print(string.format("  %s %s %+g%% %s%s%s  %s", e.src, e.stat, e.pct, e.scope.melee and "M" or "", e.scope.ranged and "R" or "", e.scope.spell and "S" or "", e.label))
    end
    print(string.format("  API: Treffer %.2f / Zauber %.2f", SafeNumber(GetHitModifier and GetHitModifier(), 0), SafeNumber(GetSpellHitModifier and GetSpellHitModifier(), 0)))
    local okC, cfg = pcall(function() return C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID() end)
    print("  Talentsystem: " .. ((okC and cfg) and ("modern, Config " .. tostring(cfg)) or "klassisch"))
    if okC and cfg and C_Traits then
        local okI, info = pcall(C_Traits.GetConfigInfo, cfg)
        for _, treeID in ipairs(okI and info and info.treeIDs or {}) do
            local okN, ids = pcall(C_Traits.GetTreeNodes, treeID)
            for _, id in ipairs(okN and ids or {}) do
                local ok, ni = pcall(C_Traits.GetNodeInfo, cfg, id)
                local rank = ok and ni and (ni.ranksPurchased or ni.activeRank or ni.currentRank) or 0
                if rank > 0 then
                    local entryID = (ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1])
                    local okE, ei = pcall(C_Traits.GetEntryInfo, cfg, entryID or 0)
                    local di = okE and ei and ei.definitionID and select(2, pcall(C_Traits.GetDefinitionInfo, ei.definitionID))
                    local sid = type(di) == "table" and (di.spellID or di.overriddenSpellID)
                    local name = sid and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or (GetSpellInfo and GetSpellInfo(sid))) or "?"
                    local desc = sid and ((C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(sid)) or (GetSpellDescription and GetSpellDescription(sid))) or ""
                    print(string.format("  [%d/%d] %s (Zauber %s): %s", rank, ni.maxRanks or 0, tostring(name), tostring(sid), tostring(Plain(desc) or "?"):sub(1, 120)))
                end
            end
        end
    end
end

-- Summe aus Ausruestung und Talenten fuer einen Wert ("hit"/"crit") und Bereich ("melee"/"ranged"/"spell")
local function OwnValue(stat, scope)
    local hs = HitSources()
    return hs.gear[stat][scope], hs.talent[stat][scope]
end

-- Tooltip-Aufschluesselung
local function HitBreakdown(tt, api, stat, scope, showTalents)
    local gear, talent = OwnValue(stat, scope)
    tt:AddLine(" ")
    tt:AddDoubleLine(L["Equipment"], string.format("%.2f%%", gear), 1, 0.82, 0, 1, 1, 1)
    for _, e in ipairs(HitSources().list) do
        if e.src == "gear" and e.stat == stat and e.scope[scope] then
            tt:AddDoubleLine("   " .. e.label, string.format("+%g%%", e.pct), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        end
    end
    if showTalents then
        tt:AddDoubleLine(L["Talents"], string.format("%.2f%%", talent), 1, 0.82, 0, 1, 1, 1)
        for _, e in ipairs(HitSources().list) do
            if e.src == "talent" and e.stat == stat and e.scope[scope] then
                tt:AddDoubleLine("   " .. e.label, string.format("+%g%%", e.pct), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
            end
        end
        if math.abs(api - (gear + talent)) > 0.01 then
            tt:AddDoubleLine(L["Game value (API)"], string.format("%.2f%%", api), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
        end
    else
        -- Krit: Rest stammt aus Grundwert, Beweglichkeit/Intelligenz und Talenten
        tt:AddDoubleLine(L["Base, attributes & talents"], string.format("%.2f%%", math.max(0, api - gear)), 1, 0.82, 0, 1, 1, 1)
    end
end

local function SafeFloor(val, default)
    local num = SafeNumber(val, default or 0)
    return math.floor(num)
end

local function SafeCeil(val, default)
    local num = SafeNumber(val, default or 0)
    return math.ceil(num)
end

local function IsPositive(val)
    return SafeNumber(val, 0) > 0
end

local function IsNegative(val)
    return SafeNumber(val, 0) < 0
end

local function SafeSetFont(fs, size, outline)
    if not fs then return end
    pcall(function()
        if fs.FontTemplate then
            fs:FontTemplate(font, size, outline)
        end
        if fs.SetFont then
            fs:SetFont(font, size, outline)
        end
    end)
end

local function GetStatFontSize()
    return E and E.db and E.db.AUI and E.db.AUI.characterStats and E.db.AUI.characterStats.fontSizes and E.db.AUI.characterStats.fontSizes.statText or 11
end

local function GetEnchantFontSize()
    return E and E.db and E.db.AUI and E.db.AUI.characterStats and E.db.AUI.characterStats.fontSizes and E.db.AUI.characterStats.fontSizes.enchantText or 10
end

local function GetILvlFontSize()
    return E and E.db and E.db.AUI and E.db.AUI.characterStats and E.db.AUI.characterStats.fontSizes and E.db.AUI.characterStats.fontSizes.itemLevelText or 14
end

local function GetDurFontSize()
    return E and E.db and E.db.AUI and E.db.AUI.characterStats and E.db.AUI.characterStats.fontSizes and E.db.AUI.characterStats.fontSizes.durabilityText or 10
end

local function GetRepFontSize()
    return E and E.db and E.db.AUI and E.db.AUI.characterStats and E.db.AUI.characterStats.fontSizes and E.db.AUI.characterStats.fontSizes.repairCostText or 9
end

local function ResetRows()
    rowIndex = 0
    for _, r in ipairs(rows) do
        r:Hide()
        r.tooltipFunc = nil
        r.tooltipTitle = nil
        r.tooltipDesc = nil
        if r.headerBg then r.headerBg:Hide() end
        if r.zebraBg then r.zebraBg:Hide() end
    end
end

-- Beschriftung vergleichbar machen: Farbcodes, Doppelpunkt, Leerzeichen, Gross/Klein egal
local function NormLabel(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("[:%s]+$", ""):gsub("^%s+", "")
    return string.lower(text)
end

local function FrameLabel(f)
    local fs = f.Label or (f.GetName and f:GetName() and _G[f:GetName() .. "Label"])
    if fs and fs.GetText then return fs:GetText() end
end

-- Alle Statuszeilen in Blizzards Charakterfenster einsammeln (neues und altes Fenster)
local function CollectBlizzStatFrames()
    local map = {}
    local function scan(frame, depth)
        if not frame or depth > 6 or not frame.GetChildren then return end
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= _G.AUI_CharacterStatsFrame then
                local label = NormLabel(FrameLabel(child))
                if label and label ~= "" and child.GetScript and child:GetScript("OnEnter") and not map[label] then
                    map[label] = child
                end
                scan(child, depth + 1)
            end
        end
    end
    -- neues Fenster (Classic Era/Retail): Zeilen liegen in der ScrollBox am CharacterFrame
    scan(_G.CharacterStatsPaneScrollBox, 0)
    scan(_G.CharacterStatsPane, 0)
    scan(_G.CharacterAttributesFrame, 0)
    scan(_G.PaperDollFrame, 0)
    return map
end

-- Die ScrollBox erzeugt nur fuer sichtbare Zeilen Rahmen. Fuer alle anderen: die Daten der Liste
-- durchgehen, zur Zeile scrollen, ihren Rahmen holen und die Beschriftung pruefen.
-- Die eigentliche ScrollBox steckt in CharacterStatsPaneScrollBox als Unterelement ".ScrollBox"
local function GetStatsScrollBox()
    local c = _G.CharacterStatsPaneScrollBox
    if not c then return nil end
    if c.ScrollBox and c.ScrollBox.GetDataProvider then return c.ScrollBox end
    if c.GetDataProvider then return c end
    for _, child in ipairs({ c:GetChildren() }) do
        if child.GetDataProvider then return child end
    end
end

local notInBlizzard = {}       -- Beschriftungen, die Blizzards Liste nicht hat (nicht jedes Mal suchen)

local function FindInScrollBox(keys, cacheKey)
    if cacheKey and notInBlizzard[cacheKey] then return nil end
    local sb = GetStatsScrollBox()
    if not (sb and sb.GetDataProvider and sb.ScrollToElementData and sb.FindFrame) then return nil end
    local provider = sb:GetDataProvider()
    if not (provider and provider.Enumerate) then return nil end
    local align = ScrollBoxConstants and ScrollBoxConstants.AlignCenter
    local oldPct = sb.GetScrollPercentage and sb:GetScrollPercentage()
    for _, elementData in provider:Enumerate() do
        local ok = pcall(sb.ScrollToElementData, sb, elementData, align, true)
        if ok then
            local f = sb:FindFrame(elementData)
            local label = f and NormLabel(FrameLabel(f))
            if label and keys[label] and f:GetScript("OnEnter") then return f end
        end
    end
    -- nicht gefunden: Blizzards Liste wieder dorthin, wo sie war
    if oldPct and sb.SetScrollPercentage then pcall(sb.SetScrollPercentage, sb, oldPct, true) end
    if cacheKey then notInBlizzard[cacheKey] = true end
end

-- Beim erneuten Oeffnen des Charakterfensters neu suchen (Talente/Ausruestung koennen Zeilen aendern)
if _G.CharacterFrame then _G.CharacterFrame:HookScript("OnShow", function() wipe(notInBlizzard) end) end

local function FindBlizzStatFrame(labels)
    if not labels then return nil end
    local keys = {}
    for _, l in ipairs(labels) do local k = NormLabel(l); if k then keys[k] = true end end
    local map = CollectBlizzStatFrames()
    for _, l in ipairs(labels) do
        local key = NormLabel(l)
        if key and map[key] then return map[key] end
    end
    return nil
end

-- ===== Zuordnung ueber Blizzards Kennungen (STRENGTH, CRITCHANCE, SPELLPOWER ...) =====
local function StatElements()
    local sb = GetStatsScrollBox()
    local provider = sb and sb.GetDataProvider and sb:GetDataProvider()
    if not (provider and provider.Enumerate) then return nil end
    return provider
end

-- 1. sichtbarer Blizzard-Rahmen mit dieser Kennung
local function VisibleFrameForKey(key)
    local sb = GetStatsScrollBox()
    if not sb then return nil end
    local found
    local function scan(frame, depth)
        if found or not frame or depth > 4 or not frame.GetChildren then return end
        for _, c in ipairs({ frame:GetChildren() }) do
            local data = c.GetElementData and c:GetElementData()
            if type(data) == "table" and data.name == key and c:IsVisible() and c:GetScript("OnEnter") then
                found = c
                return
            end
            scan(c, depth + 1)
        end
    end
    scan(sb, 0)
    return found
end

-- 2. Blizzards Update-Funktion fuer diese Kennung auf einen eigenen (unsichtbaren) Rahmen anwenden
local dummy
local function DummyFrame()
    if dummy then return dummy end
    dummy = CreateFrame("Frame", "AUI_StatTooltipDummy", UIParent)
    dummy:SetSize(200, 16)
    dummy:Hide()
    dummy.Label = dummy:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dummy.Value = dummy:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    return dummy
end

local function StatInfoTable()
    return _G.PAPERDOLL_STATINFO or _G.PAPERDOLL_STATINFO_CLASSIC or _G.CHARACTER_STAT_INFO
end

local function ShowTooltipFromDummy(row, key)
    local info = StatInfoTable()
    local entry = info and info[key]
    if not (entry and entry.updateFunc) then return false end
    local d = DummyFrame()
    d.tooltip, d.tooltip2, d.tooltip3, d.onEnterFunc, d.numericValue = nil, nil, nil, nil, nil
    if not pcall(entry.updateFunc, d, "player") then return false end
    if d.onEnterFunc then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        if pcall(d.onEnterFunc, d) and GameTooltip:IsShown() then
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("TOPLEFT", row, "TOPRIGHT", 6, 0)
            return true
        end
    end
    if d.tooltip then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(d.tooltip, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
        if d.tooltip2 then GameTooltip:AddLine(d.tooltip2, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true) end
        if d.tooltip3 then GameTooltip:AddLine(d.tooltip3, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true) end
        GameTooltip:Show()
        return true
    end
    return false
end

-- 3. Tooltip-Text direkt aus Blizzards Listendaten (z.B. Widerstaende)
local function ShowTooltipFromData(row, key, labelText)
    local provider = StatElements()
    if not provider then return false end
    local want = labelText and NormLabel(labelText)
    for _, data in provider:Enumerate() do
        if type(data) == "table" and data.tooltip and ((key and data.name == key) or (want and NormLabel(data.labelText) == want)) then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(data.tooltip, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
            if data.tooltip2 then GameTooltip:AddLine(data.tooltip2, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true) end
            GameTooltip:Show()
            return true
        end
    end
    return false
end

-- Diagnose: /auistats  (zeigt, wie Blizzards Statusfenster aufgebaut ist und was A-UI findet)
local statsDebugHover = false
local function DescribeFrame(f)
    local n = f.GetName and f:GetName()
    local parentKey = f.GetParentKey and f:GetParentKey()
    return (n or ('<' .. (parentKey or tostring(f.GetObjectType and f:GetObjectType())) .. '>'))
end

SLASH_AUISTATS1 = "/auistats"
SlashCmdList.AUISTATS = function(msg)
    -- /auistats list: alle Zeilen aus Blizzards Statusliste mit Beschriftung und Wert
    if msg and msg:lower():match("list") then
        local sb = GetStatsScrollBox()
        local provider = sb and sb.GetDataProvider and sb:GetDataProvider()
        if not (provider and provider.Enumerate and sb.ScrollToElementData and sb.FindFrame) then
            print("|cff00ffd2A-UI|r Blizzards Statusliste nicht gefunden (Charakterfenster offen?)")
            return
        end
        local oldPct = sb.GetScrollPercentage and sb:GetScrollPercentage()
        local align = ScrollBoxConstants and ScrollBoxConstants.AlignCenter
        print("|cff00ffd2A-UI|r Blizzards Statuszeilen:")
        local i = 0
        for _, elementData in provider:Enumerate() do
            i = i + 1
            pcall(sb.ScrollToElementData, sb, elementData, align, true)
            local f = sb:FindFrame(elementData)
            local label = f and FrameLabel(f)
            local value = f and f.Value and f.Value.GetText and f.Value:GetText()
            local hasEnter = f and f.GetScript and f:GetScript("OnEnter") ~= nil
            local dkeys = {}
            if type(elementData) == "table" then
                for k, v in pairs(elementData) do
                    if type(v) ~= "table" and type(v) ~= "function" then table.insert(dkeys, tostring(k) .. "=" .. tostring(v)) end
                end
            end
            print(string.format("  %d. %s  =  %s  (OnEnter: %s)  [%s]", i, tostring(label), tostring(value), tostring(hasEnter), table.concat(dkeys, ", ")))
        end
        if oldPct and sb.SetScrollPercentage then pcall(sb.SetScrollPercentage, sb, oldPct, true) end
        return
    end
    statsDebugHover = not statsDebugHover
    print("|cff00ffd2A-UI|r Stats-Diagnose " .. (statsDebugHover and "AN (Maus ueber A-UI-Zeilen fahren)" or "AUS"))
    if not statsDebugHover then return end
    -- 1. Was findet die Suche?
    local map = CollectBlizzStatFrames()
    local n, shown = 0, 0
    for label, f in pairs(map) do
        n = n + 1
        if shown < 12 then print("  gefunden: '" .. label .. "' -> " .. DescribeFrame(f)); shown = shown + 1 end
    end
    print("  Blizzard-Zeilen mit Beschriftung + OnEnter: " .. n)
    -- 2. Wo steht "Staerke" wirklich? Elternkette der Schrift ausgeben
    local target = string.lower(SPELL_STAT1_NAME or "strength")
    local found = false
    local function scan(frame, depth)
        if found or not frame or depth > 10 or not frame.GetRegions then return end
        for _, r in ipairs({ frame:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" then
                local t = r:GetText()
                if type(t) == "string" and string.find(string.lower(t), target, 1, true) and frame ~= _G.AUI_CharacterStatsFrame then
                    found = true
                    local chain, cur = {}, frame
                    while cur and #chain < 8 do table.insert(chain, DescribeFrame(cur)); cur = cur.GetParent and cur:GetParent() end
                    print("  '" .. t .. "' in: " .. table.concat(chain, " < "))
                    local keys = {}
                    for k, v in pairs(frame) do if type(k) == "string" and type(v) == "table" and v.GetObjectType then table.insert(keys, k .. "=" .. v:GetObjectType()) end end
                    print("  Felder der Zeile: " .. table.concat(keys, ", "))
                    print("  OnEnter: " .. tostring(frame.GetScript and frame:GetScript("OnEnter") ~= nil) .. "  Maus: " .. tostring(frame.IsMouseEnabled and frame:IsMouseEnabled()))
                    return
                end
            end
        end
        if frame.GetChildren then for _, c in ipairs({ frame:GetChildren() }) do if c ~= _G.AUI_CharacterStatsFrame then scan(c, depth + 1) end end end
    end
    scan(_G.CharacterFrame, 0)
    if not found then print("  Keine Blizzard-Zeile mit '" .. target .. "' gefunden.") end
end

local function Row_OnEnter(self)
    -- 1. Original-Tooltip ueber Blizzards Kennung: sichtbare Zeile, Blizzards Update-Funktion, Listendaten
    local key = self.blizzKey
    if key then
        local vf = VisibleFrameForKey(key)
        if statsDebugHover then
            print("|cff00ffd2A-UI|r Zeile: " .. tostring(self.leftText and self.leftText:GetText()) .. "  Kennung: " .. key ..
                "  sichtbar: " .. tostring(vf ~= nil) .. "  STATINFO: " .. tostring(StatInfoTable() and StatInfoTable()[key] ~= nil))
        end
        if vf and pcall(vf:GetScript("OnEnter"), vf) and GameTooltip:IsShown() then
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT", 6, 0)
            return
        end
        if ShowTooltipFromDummy(self, key) then return end
        if ShowTooltipFromData(self, key) then return end
    end
    if self.blizzResLabel and ShowTooltipFromData(self, nil, self.blizzResLabel) then return end

    -- 2. aelteres Fenster: Zeile per Beschriftung
    local bf = FindBlizzStatFrame(self.blizzLabels)
    if statsDebugHover then
        print("|cff00ffd2A-UI|r Zeile: " .. tostring(self.leftText and self.leftText:GetText()) ..
            "  Suchbegriffe: " .. (self.blizzLabels and table.concat(self.blizzLabels, " | ") or "-") ..
            "  Treffer: " .. (bf and DescribeFrame(bf) or "keiner"))
    end
    if bf then
        local handler = bf:GetScript("OnEnter")
        local ok = handler and pcall(handler, bf)
        if ok and GameTooltip:IsShown() then
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT", 6, 0)
            return
        end
    end
    if not self.tooltipFunc and not self.tooltipTitle then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.tooltipFunc then
        self.tooltipFunc(GameTooltip)
    elseif self.tooltipTitle then
        GameTooltip:AddLine(self.tooltipTitle, 1, 1, 1)
        if self.tooltipDesc then
            GameTooltip:AddLine(self.tooltipDesc, 1, 0.82, 0, true)
        end
    end
    GameTooltip:Show()
end

local function Row_OnLeave()
    GameTooltip:Hide()
end

-- =====================================================================
-- BLIZZARDS ORIGINAL-TOOLTIPS
-- Unter jede Zeile kommt ein unsichtbarer Blizzard-Statusrahmen ("Probe", StatFrameTemplate).
-- Blizzards eigene PaperDollFrame_Set*-Funktion fuellt ihn: Werte, Tooltip-Texte und ggf. ein
-- eigenes OnEnter (z.B. Schaden, Zauberschaden). Faehrt die Maus ueber die Zeile, zeigt der
-- Probe-Rahmen den originalen Blizzard-Tooltip.
-- =====================================================================
local probeCount = 0

local function FindFn(names)
    for _, n in ipairs(names) do
        if type(_G[n]) == "function" then return _G[n] end
    end
end

local function GetProbe(row)
    if row.probe == false then return nil end
    if row.probe then return row.probe end
    probeCount = probeCount + 1
    local ok, p = pcall(CreateFrame, "Frame", "AUI_StatProbe" .. probeCount, row, "StatFrameTemplate")
    if not ok or not p then row.probe = false return nil end   -- neues Fenster: Tooltip kommt aus Blizzards Zeilen
    p:SetAllPoints(row)
    p:SetFrameLevel(row:GetFrameLevel() + 2)
    p.auiLabel = _G[p:GetName() .. "Label"] or p.Label
    p.auiText = _G[p:GetName() .. "StatText"] or p.Value
    -- alles vom Template unsichtbar machen, nur die Maus-Flaeche bleibt
    for _, r in ipairs({ p:GetRegions() }) do r:SetAlpha(0) end
    if p.auiLabel then p.auiLabel:SetAlpha(0) end
    if p.auiText then p.auiText:SetAlpha(0) end
    p:EnableMouse(true)
    row.probe = p
    return p
end

local function ProbeDefaultEnter(self)
    if not self.tooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tooltip, 1, 1, 1)
    if self.tooltip2 then
        GameTooltip:AddLine(self.tooltip2, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true)
    end
    if self.tooltipSubtext then
        GameTooltip:AddLine(self.tooltipSubtext, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true)
    end
    GameTooltip:Show()
end

-- Blizzard-Funktion auf den Probe-Rahmen anwenden; liefert Blizzards Anzeigetext
local function RunSetter(row, spec)
    local p = GetProbe(row)
    if not p then return nil end
    local fn = FindFn(spec.fn)
    if not fn then p:Hide() return nil end
    p.tooltip, p.tooltip2, p.tooltipSubtext = nil, nil, nil
    if p.auiText then p.auiText:SetText("") end
    local args = spec.args or {}
    -- Signaturen unterscheiden sich je nach Client: (frame, ...) oder (frame, "player", ...)
    local ok = pcall(fn, p, unpack(args))
    local txt = p.auiText and p.auiText:GetText()
    if not ok or ((txt == nil or txt == "") and not p.tooltip) then
        ok = pcall(fn, p, "player", unpack(args))
        txt = p.auiText and p.auiText:GetText()
    end
    if not ok then p:Hide() return nil end
    if not p:GetScript("OnEnter") then
        p:SetScript("OnEnter", ProbeDefaultEnter)
        p:SetScript("OnLeave", Row_OnLeave)
    end
    -- Blizzard-Funktionen koennen den Rahmen selbst ausblenden (z.B. Parieren ohne Faehigkeit)
    p:Show()
    for _, r in ipairs({ p:GetRegions() }) do r:SetAlpha(0) end
    return txt
end

local function GetRow()
    rowIndex = rowIndex + 1
    if not rows[rowIndex] then
        local row = CreateFrame("Frame", nil, scrollChild)
        row:SetSize(233, 16)
        row:EnableMouse(true)
        row:SetScript("OnEnter", Row_OnEnter)
        row:SetScript("OnLeave", Row_OnLeave)

        row.headerBg = row:CreateTexture(nil, "BACKGROUND")
        row.headerBg:SetAllPoints()
        row.headerBg:SetTexture(E.media.normTex)
        row.headerBg:SetVertexColor(0.18, 0.18, 0.18, 0.95)
        row.headerBg:Hide()

        row.zebraBg = row:CreateTexture(nil, "BACKGROUND")
        row.zebraBg:SetAllPoints()
        row.zebraBg:SetColorTexture(1, 1, 1, 0.02)
        row.zebraBg:Hide()

        row.leftText = row:CreateFontString(nil, "OVERLAY")
        row.leftText:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.leftText:SetJustifyH("LEFT")

        row.rightText = row:CreateFontString(nil, "OVERLAY")
        row.rightText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.rightText:SetJustifyH("RIGHT")

        rows[rowIndex] = row
    end
    local row = rows[rowIndex]
    SafeSetFont(row.leftText, GetStatFontSize(), "OUTLINE")
    SafeSetFont(row.rightText, GetStatFontSize(), "OUTLINE")
    return row
end

-- Zeilen der letzten gueltigen Anzeige merken (fuer den Kampf, wenn die Werte geheim sind)
local statsRecording, lastStatRows

local function AddCategoryHeader(title)
    if statsRecording then table.insert(statsRecording, { header = true, a = { title } }) end
    local row = GetRow()
    row:SetSize(233, 18)
    row.headerBg:Show()
    row.zebraBg:Hide()
    SafeSetFont(row.leftText, GetStatFontSize(), "OUTLINE")
    row.leftText:SetTextColor(1, 0.82, 0)
    row.leftText:SetText(title:upper())
    row.rightText:SetText("")
    row.tooltipFunc = nil
    if row.probe then row.probe:Hide() end
    row:Show()
end

local function AddStatLine(name, value, isEven, r, g, b, tooltipData, blizz, useBlizzValue)
    if statsRecording then
        table.insert(statsRecording, { a = { name, value, isEven, r, g, b, tooltipData, blizz, useBlizzValue } })
    end
    local row = GetRow()
    row:SetSize(233, 15)
    row.headerBg:Hide()
    if isEven then row.zebraBg:Show() else row.zebraBg:Hide() end

    SafeSetFont(row.leftText, GetStatFontSize(), "OUTLINE")
    row.leftText:SetTextColor(r or 0.8, g or 0.8, b or 0.8)
    row.leftText:SetText(name)

    row.rightText:FontTemplate(font, GetStatFontSize(), "OUTLINE")
    row.rightText:SetTextColor(1, 1, 1)
    row.rightText:SetText(value or "-")

    row.tooltipTitle, row.tooltipDesc = nil, nil
    if type(tooltipData) == "function" then
        row.tooltipFunc = tooltipData
    elseif type(tooltipData) == "table" then
        row.tooltipFunc = nil
        row.tooltipTitle = tooltipData.title
        row.tooltipDesc = tooltipData.desc
    else
        row.tooltipFunc = nil
    end

    -- Beschriftungen, unter denen Blizzard diese Zeile fuehrt (fuer den Original-Tooltip)
    if blizz then
        local labels = { name }
        -- Luecken (nicht vorhandene Blizzard-Globals) ueberspringen
        local list = blizz.labels or {}
        for i = 1, 8 do if list[i] then table.insert(labels, list[i]) end end
        row.blizzLabels = labels
        row.blizzKey = blizz.key
        row.blizzResLabel = blizz.resLabel
    else
        row.blizzLabels = nil
        row.blizzKey = nil
        row.blizzResLabel = nil
    end

    -- Original-Tooltip (und ggf. Blizzards Wert) ueber den Probe-Rahmen (alte Fenster-Vorlage)
    if blizz then
        local txt = RunSetter(row, blizz)
        if useBlizzValue and txt and txt ~= "" then row.rightText:SetText(txt) end
    elseif row.probe then
        row.probe:Hide()
    end

    row:Show()
end

local function FormatCostShort(money)
    local m = SafeNumber(money, 0)
    if m <= 0 then return "" end
    local g = math.floor(m / 10000)
    local s = math.floor((m % 10000) / 100)
    local c = m % 100
    if g > 0 then
        return string.format("|cffffd100%dg|r", g)
    elseif s > 0 then
        return string.format("|cffe0e0e0%ds|r", s)
    else
        return string.format("|cffeda55f%dc|r", c)
    end
end

local function FormatCostFull(money)
    local m = SafeNumber(money, 0)
    if m <= 0 then return "0 |cffeda55fc|r" end
    local g = math.floor(m / 10000)
    local s = math.floor((m % 10000) / 100)
    local c = m % 100
    local str = ""
    if g > 0 then str = str .. string.format("|cffffd100%d|r|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t ", g) end
    if s > 0 or g > 0 then str = str .. string.format("|cffe0e0e0%d|r|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t ", s) end
    str = str .. string.format("|cffeda55f%d|r|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t", c)
    return str
end

-- Sprachunabhaengige Erkennung von Tooltip-Zeilen: Blizzards globale Strings (ITEM_*, INVTYPE_*, ...)
-- liefert der Client in seiner Sprache, damit funktioniert die Erkennung in jedem Client.
local function GlobalPrefix(g)
    if type(g) ~= "string" or g == "" then return nil end
    local p = g:match("^(.-)%%") or g
    p = p:gsub("^%s+", ""):gsub("%s+$", "")
    if p == "" then return nil end
    return p:lower()
end

local NON_ENCHANT_PREFIXES
local function GetNonEnchantPrefixes()
    if NON_ENCHANT_PREFIXES then return NON_ENCHANT_PREFIXES end
    NON_ENCHANT_PREFIXES = {}
    local list = {
        ITEM_SPELL_TRIGGER_ONEQUIP, ITEM_SPELL_TRIGGER_ONUSE, ITEM_SPELL_TRIGGER_ONPROC, ITEM_SET_BONUS, ITEM_SET_BONUS_GRAY,
        ITEM_SOULBOUND, ITEM_BIND_ON_EQUIP, ITEM_BIND_ON_PICKUP, ITEM_BIND_ON_USE, ITEM_BIND_TO_ACCOUNT,
        ITEM_BIND_TO_BNETACCOUNT, ITEM_ACCOUNTBOUND, ITEM_CREATED_BY, ITEM_MIN_LEVEL, ITEM_REQ_SKILL,
        ITEM_REQ_REPUTATION, DURABILITY_TEMPLATE, ITEM_CLASSES_ALLOWED, ITEM_RACES_ALLOWED, ITEM_UNIQUE,
        ITEM_UNIQUE_EQUIPPABLE, ITEM_UNIQUE_MULTIPLE, ITEM_LEVEL,
        INVTYPE_HEAD, INVTYPE_NECK, INVTYPE_SHOULDER, INVTYPE_CLOAK, INVTYPE_CHEST, INVTYPE_ROBE, INVTYPE_BODY,
        INVTYPE_TABARD, INVTYPE_WRIST, INVTYPE_HAND, INVTYPE_WAIST, INVTYPE_LEGS, INVTYPE_FEET, INVTYPE_FINGER,
        INVTYPE_TRINKET, INVTYPE_HOLDABLE, INVTYPE_2HWEAPON, INVTYPE_WEAPON, INVTYPE_WEAPONMAINHAND,
        INVTYPE_WEAPONOFFHAND, INVTYPE_SHIELD, INVTYPE_RANGED, INVTYPE_RANGEDRIGHT, INVTYPE_THROWN, INVTYPE_RELIC,
    }
    for _, g in ipairs(list) do
        local p = GlobalPrefix(g)
        if p then table.insert(NON_ENCHANT_PREFIXES, p) end
    end
    -- Ruestungsarten (Stoff, Leder, Kette, Platte, Schild ...) aus der Item-Datenbank des Clients
    local getSub = (C_Item and C_Item.GetItemSubClassInfo) or GetItemSubClassInfo
    if getSub then
        for i = 1, 6 do
            local n = getSub(4, i)
            if type(n) == "string" and n ~= "" then table.insert(NON_ENCHANT_PREFIXES, n:lower()) end
        end
    end
    return NON_ENCHANT_PREFIXES
end

local function StartsWithAny(lower, list)
    for _, p in ipairs(list) do
        if lower:sub(1, #p) == p then return true end
    end
    return false
end

local ARMOR_PATTERN
local function IsArmorLine(text)
    if not ARMOR_PATTERN then
        local t = (ARMOR_TEMPLATE or "%s Armor"):lower()
        t = t:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%[sd]", "%%d+")
        ARMOR_PATTERN = "^%s*" .. t
    end
    return text:lower():match(ARMOR_PATTERN) ~= nil
end

local ENCHANT_PREFIX = GlobalPrefix(ENCHANTED_TOOLTIP_LINE)

local function CleanEnchantString(text)
    if not text then return nil end
    if ENCHANT_PREFIX and text:lower():sub(1, #ENCHANT_PREFIX) == ENCHANT_PREFIX then
        text = text:sub(#ENCHANT_PREFIX + 1):gsub("^%s*", "")
    end
    local val = text:match("%((%+?%d+%s*[^%)]+)%)")
    if val then return val end
    return text
end

local function GetSlotRepairCost(slotID)
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slotID)
        if ok and data and data.repairCost then
            local c = SafeNumber(data.repairCost, 0)
            if c > 0 then return c end
        end
    end

    if scanTooltip then
        local ok, hasItem, _, rawCost = pcall(function()
            scanTooltip:ClearLines()
            return scanTooltip:SetInventoryItem("player", slotID)
        end)

        if ok and hasItem and rawCost then
            local c = SafeNumber(rawCost, 0)
            if c > 0 then return c end
        end
    end

    return 0
end

local function GetSlotEnchant(slotID, itemLink)
    if not itemLink then return nil end

    local function ParseTooltipLine(text, r, g, b)
        if not text or text == "" then return nil end
        local lower = text:lower()

        -- Bekannte Nicht-Verzauberungs-Zeilen (Anlegen, Benutzen, Haltbarkeit, Slot, Ruestungsart ...)
        if StartsWithAny(lower, GetNonEnchantPrefixes()) or IsArmorLine(text) then
            return nil
        end

        -- "Verzaubert: ..." in der Sprache des Clients
        if ENCHANT_PREFIX and lower:sub(1, #ENCHANT_PREFIX) == ENCHANT_PREFIX then
            return CleanEnchantString(text)
        end

        -- Gruen gefaerbte Zeile mit Zahl (Verzauberung/Ruestungsset ohne Praefix)
        local sR, sG, sB = SafeNumber(r, 0), SafeNumber(g, 0), SafeNumber(b, 0)
        if sG > 0.65 and sR < 0.4 and sB < 0.4 and text:find("%d") then
            return CleanEnchantString(text)
        end

        return nil
    end

    if scanTooltip then
        scanTooltip:ClearLines()
        local hasItem = scanTooltip:SetInventoryItem("player", slotID)
        if hasItem then
            local numLines = scanTooltip:NumLines()
            for i = 2, numLines do
                local line = _G["AUI_StatsScanTooltipTextLeft" .. i]
                if line then
                    local text = line:GetText()
                    local r, g, b = line:GetTextColor()
                    local ench = ParseTooltipLine(text, r, g, b)
                    if ench and ench ~= "" then
                        return ench
                    end
                end
            end
        end
    end

    return nil
end

-- =====================================================================
-- 4. ITEM OVERLAYS
-- =====================================================================
local slotNames = {
    "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot",
    "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "Finger0Slot", "Finger1Slot",
    "Trinket0Slot", "Trinket1Slot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot"
}

local enchantableSlots = {
    HeadSlot = true, ShoulderSlot = true, BackSlot = true, ChestSlot = true,
    WristSlot = true, HandsSlot = true, WaistSlot = true, LegsSlot = true, FeetSlot = true,
    MainHandSlot = true, SecondaryHandSlot = true, RangedSlot = true
}

local leftSideSlots = {
    HeadSlot = true, NeckSlot = true, ShoulderSlot = true, BackSlot = true,
    ChestSlot = true, ShirtSlot = true, TabardSlot = true, WristSlot = true
}

local rightSideSlots = {
    HandsSlot = true, WaistSlot = true, LegsSlot = true, FeetSlot = true,
    Finger0Slot = true, Finger1Slot = true, Trinket0Slot = true, Trinket1Slot = true
}

function AUI:UpdateItemOverlays()
    if not _G.CharacterFrame or not _G.CharacterFrame:IsShown() then return end
    local db = E.db.AUI.characterStats
    if AUI.UpdateAvgItemLevel then AUI:UpdateAvgItemLevel() end

    for _, slotName in ipairs(slotNames) do
        local slot = _G["Character" .. slotName]
        if slot then
            local elvEnchant = nil
            if slot.enchantText then
                local t = slot.enchantText:GetText()
                if t and t ~= "" and not t:find("Missing") and not t:find("Fehlt") then
                    elvEnchant = t
                end
                slot.enchantText:SetAlpha(0)
            end
            if slot.EnchantText then
                local t = slot.EnchantText:GetText()
                if t and t ~= "" and not t:find("Missing") and not t:find("Fehlt") then
                    elvEnchant = elvEnchant or t
                end
                slot.EnchantText:SetAlpha(0)
            end

            if not slot.auiOverlayFrame then
                slot.auiOverlayFrame = CreateFrame("Frame", nil, slot)
                slot.auiOverlayFrame:SetAllPoints()
                slot.auiOverlayFrame:SetFrameLevel(slot:GetFrameLevel() + 10)

                slot.auiILvlText = slot.auiOverlayFrame:CreateFontString(nil, "OVERLAY")
                SafeSetFont(slot.auiILvlText, GetILvlFontSize(), "THICKOUTLINE")
                slot.auiILvlText:SetPoint("BOTTOM", slot, "BOTTOM", 2, 2)
                slot.auiILvlText:SetShadowOffset(1, -1)
                slot.auiILvlText:SetShadowColor(0, 0, 0, 1)

                slot.auiDurText = slot.auiOverlayFrame:CreateFontString(nil, "OVERLAY")
                SafeSetFont(slot.auiDurText, GetDurFontSize(), "OUTLINE")

                slot.auiRepText = slot.auiOverlayFrame:CreateFontString(nil, "OVERLAY")
                SafeSetFont(slot.auiRepText, GetRepFontSize(), "OUTLINE")

                slot.auiEnchantText = slot.auiOverlayFrame:CreateFontString(nil, "OVERLAY")
                SafeSetFont(slot.auiEnchantText, GetEnchantFontSize(), "OUTLINE")
                slot.auiEnchantText:SetWidth(130)
                slot.auiEnchantText:SetWordWrap(false)

                slot.auiNameText = slot.auiOverlayFrame:CreateFontString(nil, "OVERLAY")
                SafeSetFont(slot.auiNameText, GetEnchantFontSize() + 1, "OUTLINE")
                slot.auiNameText:SetWidth(150)
                slot.auiNameText:SetWordWrap(false)
                slot.auiNameText:Hide()

                slot.auiMissingBorder = CreateFrame("Frame", nil, slot, "BackdropTemplate")
                slot.auiMissingBorder:SetAllPoints()
                slot.auiMissingBorder:SetBackdrop({ edgeFile = E.media.blankTex, edgeSize = 2 })
                slot.auiMissingBorder:SetBackdropBorderColor(1, 0.15, 0.15, 0.95)
                slot.auiMissingBorder:SetFrameLevel(slot:GetFrameLevel() + 11)
                slot.auiMissingBorder:Hide()

                if leftSideSlots[slotName] then
                    slot.auiEnchantText:SetPoint("LEFT", slot, "RIGHT", 6, 0)
                    slot.auiEnchantText:SetJustifyH("LEFT")
                    slot.auiDurText:SetPoint("TOPLEFT", slot, "TOPRIGHT", 6, 0)
                    slot.auiDurText:SetJustifyH("LEFT")
                    slot.auiRepText:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 6, 0)
                    slot.auiRepText:SetJustifyH("LEFT")
                elseif rightSideSlots[slotName] then
                    slot.auiEnchantText:SetPoint("RIGHT", slot, "LEFT", -6, 0)
                    slot.auiEnchantText:SetJustifyH("RIGHT")
                    slot.auiDurText:SetPoint("TOPRIGHT", slot, "TOPLEFT", -6, 0)
                    slot.auiDurText:SetJustifyH("RIGHT")
                    slot.auiRepText:SetPoint("BOTTOMRIGHT", slot, "BOTTOMLEFT", -6, 0)
                    slot.auiRepText:SetJustifyH("RIGHT")
                else
                    slot.auiDurText:SetPoint("BOTTOM", slot, "TOP", 11, 14)
                    slot.auiDurText:SetJustifyH("RIGHT")
                    slot.auiRepText:SetPoint("BOTTOM", slot, "TOP", -11, 14)
                    slot.auiRepText:SetJustifyH("LEFT")
                    slot.auiEnchantText:SetPoint("BOTTOM", slot, "TOP", 0, 3)
                    slot.auiEnchantText:SetJustifyH("CENTER")
                end
            end

            SafeSetFont(slot.auiILvlText, GetILvlFontSize(), "THICKOUTLINE")
            SafeSetFont(slot.auiDurText, GetDurFontSize(), "OUTLINE")
            SafeSetFont(slot.auiRepText, GetRepFontSize(), "OUTLINE")
            SafeSetFont(slot.auiEnchantText, GetEnchantFontSize(), "OUTLINE")
            if slot.auiNameText then SafeSetFont(slot.auiNameText, GetEnchantFontSize() + 1, "OUTLINE") end
            AUI:LayoutSlotTexts(slot, slotName)

            local slotID = slot:GetID()
            local itemLink = GetInventoryItemLink("player", slotID)

            -- 1. ItemLevel
            if db.showItemLevel and itemLink then
                local iLvl, quality
                if C_Item and C_Item.GetDetailedItemLevelInfo then
                    iLvl = C_Item.GetDetailedItemLevelInfo(itemLink)
                end
                if C_Item and C_Item.GetItemQualityByID then
                    quality = C_Item.GetItemQualityByID(itemLink)
                end
                if not iLvl or not quality then
                    local _, _, q, lvl
                    if C_Item and C_Item.GetItemInfo then
                        _, _, q, lvl = C_Item.GetItemInfo(itemLink)
                    elseif GetItemInfo then
                        _, _, q, lvl = GetItemInfo(itemLink)
                    end
                    quality = quality or q
                    iLvl = iLvl or lvl
                end

                local sILvl = SafeNumber(iLvl, 0)
                if sILvl > 1 then
                    local r, g, b = 1, 1, 1
                    if quality and BAG_ITEM_QUALITY_COLORS and BAG_ITEM_QUALITY_COLORS[quality] then
                        r, g, b = BAG_ITEM_QUALITY_COLORS[quality].r, BAG_ITEM_QUALITY_COLORS[quality].g, BAG_ITEM_QUALITY_COLORS[quality].b
                    elseif quality and GetItemQualityColor then
                        r, g, b = GetItemQualityColor(quality)
                    end
                    slot.auiILvlText:SetText(sILvl)
                    slot.auiILvlText:SetTextColor(r, g, b)
                    slot.auiILvlText:Show()
                else
                    slot.auiILvlText:Hide()
                end
            else
                slot.auiILvlText:Hide()
            end

            -- 1b. Gegenstandsname (Armory-Ansicht)
            if slot.auiNameText then
                if AUI.armoryActive and db.showItemNames and itemLink and (leftSideSlots[slotName] or rightSideSlots[slotName]) then
                    local name, _, q
                    if C_Item and C_Item.GetItemInfo then name, _, q = C_Item.GetItemInfo(itemLink)
                    elseif GetItemInfo then name, _, q = GetItemInfo(itemLink) end
                    if name then
                        local r, g, b = 1, 1, 1
                        if q and BAG_ITEM_QUALITY_COLORS and BAG_ITEM_QUALITY_COLORS[q] then
                            r, g, b = BAG_ITEM_QUALITY_COLORS[q].r, BAG_ITEM_QUALITY_COLORS[q].g, BAG_ITEM_QUALITY_COLORS[q].b
                        end
                        slot.auiNameText:SetText(name)
                        slot.auiNameText:SetTextColor(r, g, b)
                        slot.auiNameText:Show()
                        AUI:SetSlotSmoke(slot, slotName, db.itemNameSmoke ~= false and (q or 1) >= 1, r, g, b)
                    else
                        slot.auiNameText:Hide()
                        AUI:SetSlotSmoke(slot, slotName, false)
                    end
                else
                    slot.auiNameText:Hide()
                    AUI:SetSlotSmoke(slot, slotName, false)
                end
            end

            -- 2. Haltbarkeit
            if db.showDurability and itemLink then
                local curDur, maxDur = GetInventoryItemDurability(slotID)
                local sCur = SafeNumber(curDur, 0)
                local sMax = SafeNumber(maxDur, 0)
                if sMax > 0 then
                    local pct = (sCur / sMax) * 100
                    if pct < 100 then
                        local r, g, b = E:ColorGradient(pct * 0.01, 1, 0, 0, 1, 1, 0, 0, 1, 0)
                        slot.auiDurText:SetFormattedText("|cff%02x%02x%02x%.0f%%|r", r * 255, g * 255, b * 255, pct)
                        slot.auiDurText:Show()
                    else
                        slot.auiDurText:Hide()
                    end
                else
                    slot.auiDurText:Hide()
                end
            else
                slot.auiDurText:Hide()
            end

            -- 3. Reparaturkosten mit Taint-Schutz
            if db.showRepairCost and itemLink and not (AUI.armoryActive and (leftSideSlots[slotName] or rightSideSlots[slotName])) then
                local cost = GetSlotRepairCost(slotID)
                if cost > 0 then
                    slot.auiRepText:SetText(FormatCostShort(cost))
                    slot.auiRepText:Show()
                else
                    slot.auiRepText:Hide()
                end
            else
                slot.auiRepText:Hide()
            end

            -- 4. Verzauberungen & Rüstungssets
            local isEnchanted = false
            if itemLink then
                local enchant = elvEnchant or GetSlotEnchant(slotID, itemLink)
                if enchant and enchant ~= "" then
                    isEnchanted = true
                    if db.showEnchants then
                        slot.auiEnchantText:SetTextColor(0, 1, 0)
                        slot.auiEnchantText:SetText(enchant)
                        slot.auiEnchantText:Show()
                    else
                        slot.auiEnchantText:Hide()
                    end
                end
            end

            local isEnchantable = enchantableSlots[slotName]
            if itemLink and isEnchantable and not isEnchanted then
                if db.showMissingEnchants then
                    slot.auiEnchantText:SetTextColor(1, 0.2, 0.2)
                    slot.auiEnchantText:SetText(L["Missing"])
                    slot.auiEnchantText:Show()
                else
                    slot.auiEnchantText:Hide()
                end

                if db.missingEnchantGlow then
                    slot.auiMissingBorder:Show()
                else
                    slot.auiMissingBorder:Hide()
                end
            else
                slot.auiMissingBorder:Hide()
                if not isEnchanted then
                    slot.auiEnchantText:Hide()
                end
            end

            -- Ausruestungsmanager/Titel/Begleiter: Verzauberung und Haltbarkeit stoeren dort nur
            if AUI.sidebarViewOpen then
                for _, k in ipairs({ "auiEnchantText", "auiDurText", "auiRepText", "auiMissingBorder" }) do
                    if slot[k] then slot[k]:Hide() end
                end
            end
        end
    end
end

-- =====================================================================
-- 4b. ARMORY-ANSICHT
-- Blizzards Werte-Liste wird ausgeblendet (A-UI-Stats-Panel zeigt die Werte). Die rechte
-- Platz-Spalte rueckt an den rechten Rand, das Modell fuellt die Mitte, neben jedem Platz stehen
-- Name, Verzauberung (bzw. "fehlt") und auf dem Icon Gegenstandsstufe und Haltbarkeit.
-- Titel und Ausruestungsmanager bleiben ueber Blizzards Reiter erreichbar: Solange einer davon
-- offen ist, gilt die normale Ansicht.
-- =====================================================================
local armoryOrig = {}

local function SavePoints(f)
    if not f or armoryOrig[f] then return end
    local t = {}
    for i = 1, f:GetNumPoints() do t[i] = { f:GetPoint(i) } end
    armoryOrig[f] = t
end

local function RestorePoints(f)
    local t = f and armoryOrig[f]
    if not t then return end
    f:ClearAllPoints()
    for _, pt in ipairs(t) do f:SetPoint(unpack(pt)) end
end

local function ModelFrame()
    return _G.CharacterModelScene or _G.CharacterModelFrame
end

-- Seitenleisten ausser den Werten (Titel, Ausruestungsmanager): alle bekannten Namen der Clients
local function SidebarPanes()
    local list, seen = {}, {}
    local function add(f) if f and not seen[f] and f ~= _G.CharacterStatsPane then seen[f] = true; list[#list + 1] = f end end
    local pdf = _G.PaperDollFrame
    add(_G.PaperDollTitlesPane); add(_G.PaperDollEquipmentManagerPane); add(_G.GearManagerDialog)
    if pdf then add(pdf.TitleManagerPane); add(pdf.EquipmentManagerPane); add(pdf.TitlesPane) end
    if type(_G.PAPERDOLL_SIDEBARS) == 'table' then
        for _, sb in ipairs(_G.PAPERDOLL_SIDEBARS) do
            local f = sb and sb.frame and (type(sb.frame) == 'string' and _G[sb.frame] or sb.frame)
            if type(f) == 'table' then add(f) end
        end
    end
    return list
end

local function SidebarSkip(t)
    for _, f in ipairs(SidebarPanes()) do t[f] = true end
    return t
end

local function StatsListFrames()
    local cf = _G.CharacterFrame
    local list = { _G.CharacterStatsPaneScrollBox, _G.CharacterStatsPane, _G.CharacterStatsPaneScrollBar }
    local sb = _G.CharacterStatsPaneScrollBox
    if sb and sb.backdrop then table.insert(list, sb.backdrop) end
    -- Hintergrund des rechten Inset-Rahmens: nur seine Grafik, nicht den Rahmen selbst
    -- (Blizzards Reiter koennen darin liegen und muessen sichtbar bleiben)
    local inset = _G.CharacterFrameInsetRight or (cf and cf.InsetRight)
    if inset then
        for _, k in ipairs({ 'backdrop', 'NineSlice', 'Bg', 'Background' }) do
            if inset[k] then table.insert(list, inset[k]) end
        end
        for _, r in ipairs({ inset:GetRegions() }) do table.insert(list, r) end
    end

    -- Allgemein: jeder Rahmen, der die Werte-Liste umschliesst (aber nicht das ganze Fenster ist),
    -- verliert seine Grafik. Ausgenommen: Plaetze, Modell, Reiter, Titel/Ausruestungsmanager, A-UI-Panel.
    if sb and cf and sb.GetLeft and sb:GetLeft() then
        local L, Rr, T, B = sb:GetLeft(), sb:GetRight(), sb:GetTop(), sb:GetBottom()
        local cfw = cf:GetWidth() or 1
        local skip = SidebarSkip({
            [_G.PaperDollTitlesPane or 0] = true, [_G.PaperDollEquipmentManagerPane or 0] = true,
            [_G.PaperDollSidebarTabs or 0] = true, [_G.AUI_CharacterStatsFrame or 0] = true,
            [_G.CharacterModelScene or 0] = true, [_G.CharacterModelFrame or 0] = true,
        })
        local function scan(f, depth)
            if depth > 4 or not f.GetChildren then return end
            for _, c in ipairs({ f:GetChildren() }) do
                local name = c.GetName and c:GetName() or ''
                if not skip[c] and not name:find('Slot$') and c.GetLeft and c:GetLeft() then
                    local cl, cr, ct, cb = c:GetLeft(), c:GetRight(), c:GetTop(), c:GetBottom()
                    if cl <= L + 3 and cr >= Rr - 3 and ct >= T - 3 and cb <= B + 3 and (cr - cl) < cfw * 0.7 then
                        for _, r in ipairs({ c:GetRegions() }) do
                            if r.GetObjectType and r:GetObjectType() == 'Texture' then table.insert(list, r) end
                        end
                        for _, k in ipairs({ 'backdrop', 'NineSlice', 'Bg', 'Background' }) do
                            if c[k] then table.insert(list, c[k]) end
                        end
                    end
                    scan(c, depth + 1)
                end
            end
        end
        scan(cf, 0)
    end
    return list
end

local function SidebarTabs()
    return _G.PaperDollSidebarTabs or (_G.PaperDollFrame and _G.PaperDollFrame.SidebarTabs)
end

-- Ist gerade Titel oder Ausruestungsmanager offen?
-- Begleiter-Reiter erkennen. In Forevers neuem Charakterfenster ist der Begleiter kein eigenes Fenster,
-- sondern ein Reiter im selben Fenster: dann steht die Begleiter-Familie in der Stufen-Zeile
-- (z. B. "Stufe 8 Fuchs (Treuestufe 1) Rebellisch").
-- Blizzards klassische Begleiter-Elemente; Forever baut sie in den Begleiter-Reiter ein
local PET_ELEMENTS = { "PetPaperDollFrame", "PetModelFrame", "PetLevelText", "PetNameText",
                       "PetPaperDollFrameExpBar", "PetPaperDollFramePetFrame", "PetAttributesFrame" }

-- Andere Reiter (Begleiter, Ruf, Waehrungen ...): Forever blendet dort die Ausruestungsplaetze aus.
-- Dann gilt die normale Blizzard-Ansicht, A-UI veraendert nichts.
local function NonCharacterView()
    local cf, head = _G.CharacterFrame, _G.CharacterHeadSlot
    return (cf and cf:IsShown() and head and not head:IsVisible()) and true or false
end

-- Begleiter-Ansicht: nur mit aktivem Begleiter und sichtbarem Begleiter-Merkmal
local function OtherTabVisible()
    local cf = _G.CharacterFrame
    for _, f in ipairs({ _G.ReputationFrame, _G.TokenFrame, _G.SkillFrame, _G.HonorFrame,
                         cf and cf.ReputationFrame, cf and cf.TokenFrame }) do
        if f and f.IsVisible and f:IsVisible() then return true end
    end
    return false
end

local function PetViewActive()
    if not UnitExists("pet") then return false end
    -- Begleiter-Reiter: Ausruestungsplaetze aus, Modell aber sichtbar. Fertigkeiten, Ruf, PvP, Waehrungen
    -- und Statistiken zeigen kein Modell.
    local model = _G.CharacterModelScene or _G.CharacterModelFrame
    if NonCharacterView() and model and model:IsVisible() then return true end
    for _, n in ipairs(PET_ELEMENTS) do
        local f = _G[n]
        if f and f.IsVisible and f:IsVisible() then return true end
    end
    if not UnitExists("pet") then return false end
    local lt = _G.CharacterLevelText
    local text = lt and lt:GetText()
    if type(text) ~= "string" then return false end
    local fam = UnitCreatureFamily and UnitCreatureFamily("pet")
    if fam and fam ~= "" and text:find(fam, 1, true) then return true end
    local loyalty = GetPetLoyalty and GetPetLoyalty()
    if type(loyalty) == "string" and loyalty ~= "" and text:find(loyalty, 1, true) then return true end
    return false
end

-- Gehoert f zur Werte-Liste (oder enthaelt sie)? Dann ist es keine "andere" Seitenleiste.
local function IsStatsContainer(f)
    local sb = _G.CharacterStatsPaneScrollBox or _G.CharacterStatsPane
    local p = sb
    while p do
        if p == f then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

-- Diagnose: /auisidebar (welche Seitenleisten A-UI kennt und ob sie sichtbar sind)
SLASH_AUISIDEBAR1 = "/auisidebar"
SlashCmdList.AUISIDEBAR = function()
    for _, f in ipairs(SidebarPanes()) do
        print(string.format("|cff00ffd2A-UI:|r %s  shown=%s visible=%s stats=%s", tostring(f.GetName and f:GetName() or f),
            tostring(f:IsShown()), tostring(f:IsVisible()), tostring(IsStatsContainer(f))))
    end
end

local function OtherSidebarOpen()
    -- Titel oder Ausruestungsmanager offen: Armory aus, damit die Liste und ihre Knoepfe frei sind.
    -- Nur wirklich sichtbare Bereiche zaehlen, die nicht die Werte-Liste selbst sind.
    for _, f in ipairs(SidebarPanes()) do
        if f.IsVisible and f:IsVisible() and not IsStatsContainer(f) then return true end
    end
    return PetViewActive()
end

-- Texte neben einem Platz anordnen (Armory: Name oben, Verzauberung unten; Haltbarkeit aufs Icon)
function AUI:LayoutSlotTexts(slot, slotName)
    if not slot.auiOverlayFrame then return end
    local armory = AUI.armoryActive
    local side = leftSideSlots[slotName] and 'L' or (rightSideSlots[slotName] and 'R') or 'B'
    local key = (armory and 'A' or 'N') .. side .. tostring(math.floor(AUI.armoryTextWidth or 0))
    if slot.auiTextLayout == key then return end
    slot.auiTextLayout = key
    local en, dur, rep, nm = slot.auiEnchantText, slot.auiDurText, slot.auiRepText, slot.auiNameText
    en:ClearAllPoints(); dur:ClearAllPoints(); rep:ClearAllPoints()
    if nm then nm:ClearAllPoints() end
    if armory and side ~= 'B' then
        local tw = AUI.armoryTextWidth or 150
        if nm then nm:SetWidth(tw) end
        en:SetWidth(tw)
        if side == 'L' then
            nm:SetPoint("TOPLEFT", slot, "TOPRIGHT", 7, -2);   nm:SetJustifyH("LEFT")
            en:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 7, 3); en:SetJustifyH("LEFT")
        else
            nm:SetPoint("TOPRIGHT", slot, "TOPLEFT", -7, -2);  nm:SetJustifyH("RIGHT")
            en:SetPoint("BOTTOMRIGHT", slot, "BOTTOMLEFT", -7, 3); en:SetJustifyH("RIGHT")
        end
        dur:SetPoint("TOP", slot, "TOP", 0, -2); dur:SetJustifyH("CENTER")
        rep:SetPoint("TOP", slot, "BOTTOM", 0, -1); rep:SetJustifyH("CENTER")
        return
    end
    -- normale Ansicht (wie bisher)
    en:SetWidth(130)
    if side == 'L' then
        en:SetPoint("LEFT", slot, "RIGHT", 6, 0); en:SetJustifyH("LEFT")
        dur:SetPoint("TOPLEFT", slot, "TOPRIGHT", 6, 0); dur:SetJustifyH("LEFT")
        rep:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 6, 0); rep:SetJustifyH("LEFT")
    elseif side == 'R' then
        en:SetPoint("RIGHT", slot, "LEFT", -6, 0); en:SetJustifyH("RIGHT")
        dur:SetPoint("TOPRIGHT", slot, "TOPLEFT", -6, 0); dur:SetJustifyH("RIGHT")
        rep:SetPoint("BOTTOMRIGHT", slot, "BOTTOMLEFT", -6, 0); rep:SetJustifyH("RIGHT")
    else
        dur:SetPoint("BOTTOM", slot, "TOP", 11, 14); dur:SetJustifyH("RIGHT")
        rep:SetPoint("BOTTOM", slot, "TOP", -11, 14); rep:SetJustifyH("LEFT")
        en:SetPoint("BOTTOM", slot, "TOP", 0, 3); en:SetJustifyH("CENTER")
    end
end

-- Sehr leichter "Rauch" in Qualitaetsfarbe hinter Name und Verzauberung (Armory): weicher Verlauf vom
-- Platz nach aussen; oben und unten duennere Baender, damit die Kanten weich auslaufen.
local SMOKE_ALPHA = 0.21
local SMOKE_BANDS = { { 0.00, 0.18, 0.30 }, { 0.18, 0.36, 0.65 }, { 0.36, 0.64, 1.00 }, { 0.64, 0.82, 0.65 }, { 0.82, 1.00, 0.30 } }
local function Grad(tex, orient, r, g, b, a1, a2)
    if tex.SetGradient and CreateColor then
        tex:SetGradient(orient, CreateColor(r, g, b, a1), CreateColor(r, g, b, a2))
    elseif tex.SetGradientAlpha then
        tex:SetGradientAlpha(orient, r, g, b, a1, r, g, b, a2)
    end
end
function AUI:SetSlotSmoke(slot, slotName, on, r, g, b)
    local sm = slot.auiSmoke
    local side = leftSideSlots[slotName] and 'L' or (rightSideSlots[slotName] and 'R')
    if not on or not side then if sm then sm:Hide() end return end
    if not sm then
        sm = CreateFrame("Frame", nil, slot)
        sm.bands = {}
        for i = 1, #SMOKE_BANDS do
            local t = sm:CreateTexture(nil, "BACKGROUND")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            sm.bands[i] = t
        end
        slot.auiSmoke = sm
    end
    sm:SetFrameLevel(math.max(0, (slot:GetFrameLevel() or 1) - 1))
    local h = (slot:GetHeight() or 37) + 4
    sm:ClearAllPoints()
    if side == 'L' then
        sm:SetPoint("TOPLEFT", slot, "TOPRIGHT", 0, 2)
    else
        sm:SetPoint("TOPRIGHT", slot, "TOPLEFT", 0, 2)
    end
    sm:SetSize((AUI.armoryTextWidth or 150) + 24, h)
    for i, band in ipairs(SMOKE_BANDS) do
        local t = sm.bands[i]
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", sm, "TOPLEFT", 0, -band[1] * h)
        t:SetPoint("BOTTOMRIGHT", sm, "TOPRIGHT", 0, -band[2] * h)
        local a = SMOKE_ALPHA * band[3]
        if side == 'L' then Grad(t, "HORIZONTAL", r, g, b, a, 0) else Grad(t, "HORIZONTAL", r, g, b, 0, a) end
    end
    sm:Show()
end

-- Durchschnittliche angelegte Gegenstandsstufe oben hinter der Stufen-Zeile
function AUI:UpdateAvgItemLevel()
    local cf, model = _G.CharacterFrame, ModelFrame()
    if not (cf and model) then return end
    local db = E.db.AUI.characterStats
    local fs = cf.auiAvgILvl
    if not (db.enable and db.showAvgItemLevel ~= false and GetAverageItemLevel) then
        if fs then fs.holder:Hide() end
        return
    end
    if not fs then
        local holder = CreateFrame("Frame", nil, _G.PaperDollFrame or cf)
        holder:SetSize(1, 1)
        fs = holder:CreateFontString(nil, "OVERLAY")
        fs.holder = holder
        cf.auiAvgILvl = fs
    end
    SafeSetFont(fs, GetEnchantFontSize() + 3, "OUTLINE")
    -- oben in der Kopfzeile: rechts hinter "Stufe xx, Klasse" (gleiche Schrift wie die Stufen-Zeile)
    local lt = AUI.CharLevelText and AUI.CharLevelText()
    fs.holder:SetFrameLevel((cf:GetFrameLevel() or 1) + 20)
    fs:ClearAllPoints()
    if lt then
        local f, sz, fl = lt:GetFont()
        if f then fs:SetFont(f, sz or 12, fl) end
        local w = lt:GetStringWidth() or 0
        if issecretvalue and issecretvalue(w) then w = 120 end
        fs:SetPoint("LEFT", lt, "LEFT", w + 14, 0)
    else
        fs:SetPoint("TOPLEFT", cf, "TOPLEFT", 200, -30)
    end
    fs:SetJustifyH("LEFT")
    if PetViewActive() or (cf.auiPetName and cf.auiPetName:IsShown()) then fs.holder:Hide() return end   -- Begleiter-Ansicht
    local _, equipped = GetAverageItemLevel()
    if issecretvalue and issecretvalue(equipped) then fs.holder:Hide() return end
    if not equipped or equipped <= 0 then fs.holder:Hide() return end
    fs:SetText(string.format("|cff888888·|r  |cffffffff%s|r |cffffd100%.1f|r", L["Item Level:"], equipped))
    fs.holder:Show()
end

-- Name (inkl. Titel) und Stufen-Zeile: groesser und linksbuendig, damit lange Titel Platz haben
local function NameText()
    local cf = _G.CharacterFrame
    return _G.CharacterNameText or _G.CharacterFrameTitleText
        or (cf and cf.TitleContainer and cf.TitleContainer.TitleText) or (cf and cf.TitleText)
end
local function LevelText()
    return _G.CharacterLevelText
end
AUI.CharLevelText = LevelText

-- Blizzards Ein-/Ausklapp-Schaltflaeche ("<") fuer die Werte-Liste: in der Armory-Ansicht unnoetig
local function ExpandButtons()
    local cf = _G.CharacterFrame
    local list = {}
    for _, n in ipairs({ 'CharacterFrameRightPaneToggleButton', 'CharacterFrameExpandButton', 'CharacterFrameCollapseButton' }) do
        if _G[n] then table.insert(list, _G[n]) end
    end
    if cf then
        for _, k in ipairs({ 'RightPaneToggleButton', 'ExpandButton', 'CollapseButton' }) do
            if cf[k] then table.insert(list, cf[k]) end
        end
        -- Rueckfall: Schaltflaechen mit "Expand"/"Collapse" im Namen oder mit Pfeil-Grafik (ElvUI-Skin),
        -- ausserhalb von Modell, Listen und A-UI-Panel
        local skip = SidebarSkip({
            [_G.CharacterModelScene or 0] = true, [_G.CharacterModelFrame or 0] = true,
            [_G.CharacterStatsPaneScrollBox or 0] = true, [_G.AUI_CharacterStatsFrame or 0] = true,
            [_G.PaperDollTitlesPane or 0] = true, [_G.PaperDollEquipmentManagerPane or 0] = true,
            [_G.PaperDollSidebarTabs or 0] = true,
        })
        local function hasArrow(b)
            for _, r in ipairs({ b:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == 'Texture' then
                    local t = r:GetTexture()
                    local a = r.GetAtlas and r:GetAtlas()
                    local str = string.lower(tostring(type(t) == 'string' and t or '') .. ' ' .. tostring(a or ''))
                    if str:find('arrow', 1, true) or str:find('collapse', 1, true) or str:find('expand', 1, true) then return true end
                end
            end
            return false
        end
        local function scan(f, depth)
            if depth > 3 or not f.GetChildren then return end
            for _, c in ipairs({ f:GetChildren() }) do
                if not skip[c] then
                    local n = (c.GetName and c:GetName()) or ''
                    if c.GetObjectType and c:GetObjectType() == 'Button' and c ~= _G.CharacterFrameCloseButton and not n:find('Slot$')
                       and not n:find('Tab') and not n:find('Slot') and not n:find('Popout') and not n:find('Flyout')
                       and not (c.GetParent and c:GetParent() and c:GetParent().GetName and (c:GetParent():GetName() or ''):find('Slot'))
                       and (n:find('Expand') or n:find('Collapse') or hasArrow(c)) then
                        table.insert(list, c)
                    end
                    scan(c, depth + 1)
                end
            end
        end
        scan(cf, 0)
    end
    return list
end

local function SetExpandButtonsHidden(hide)
    for _, b in ipairs(ExpandButtons()) do
        b.auiArmoryHideBtn = hide or nil
        b:SetAlpha(hide and 0 or 1)
        b:EnableMouse(not hide)
        if not b.auiArmoryBtnHooked then
            b:HookScript('OnShow', function(self) if self.auiArmoryHideBtn then self:SetAlpha(0); self:EnableMouse(false) end end)
            b.auiArmoryBtnHooked = true
        end
    end
end

-- Charakterfenster breit (mit rechtem Bereich) oder schmal (Begleiter). Blizzards eigenes Ein-/Ausklappen:
-- Methoden Expand/Collapse, sonst die Ein-/Ausklapp-Schaltflaeche. Breite merken, um den Zustand zu erkennen.
local wideWidth
local function IsWide(cf)
    if cf.Expanded ~= nil then return cf.Expanded and true or false end
    local w = cf:GetWidth() or 0
    if not wideWidth or w > wideWidth then wideWidth = w end
    return w >= (wideWidth or w) - 40
end

local function SetCharacterFrameWide(wide)
    local cf = _G.CharacterFrame
    if not cf or InCombatLockdown() then return end
    if IsWide(cf) == wide then return end
    if wide and cf.Expand then cf:Expand() return end
    if not wide and cf.Collapse then cf:Collapse() return end
    local btn = _G.CharacterFrameRightPaneToggleButton or cf.RightPaneToggleButton
    if btn and btn.Click then btn:Click() end
end
AUI.SetCharacterFrameWide = SetCharacterFrameWide

-- Begleiter-Ansicht: Name des Begleiters und "Stufe 14, Fuchs - Treuestufe 6 - Bester Freund" an genau
-- derselben Stelle wie Name/Stufe des Charakters (eigene Texte, Blizzards Zeilen werden dafuer ausgeblendet)
local PET_TEXTS = { "PetNameText", "PetLevelText", "PetLoyaltyText" }
-- Blizzard setzt die Begleiter-Zeile beim Reiterwechsel neu: sofort reagieren (kein kurzes Aufblitzen)
local function PetTextHook(fs, text)
    if not (E.db.AUI.characterStats.enable and E.db.AUI.characterStats.armory) then return end
    if not UnitExists("pet") or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
    local fam = UnitCreatureFamily and UnitCreatureFamily("pet")
    if fam and fam ~= "" and text:find(fam, 1, true) then AUI:UpdatePetHeader(true) end
end
local function HookPetText(fs)
    if fs and not fs.auiPetTextHooked and fs.SetText then
        fs.auiPetTextHooked = true
        hooksecurefunc(fs, "SetText", PetTextHook)
    end
end

-- full = auch die reinen Begleiter-Zeilen wieder einblenden (Armory-Option aus)
function AUI:UpdatePetHeader(on, full)
    local cf = _G.CharacterFrame
    local nt, lt = NameText(), LevelText()
    if not (cf and nt and lt) then return end
    HookPetText(lt)
    local hidden = { nt, lt }
    cf.auiPetExtra = cf.auiPetExtra or {}
    for _, n in ipairs(PET_TEXTS) do if _G[n] then hidden[#hidden + 1] = _G[n]; cf.auiPetExtra[_G[n]] = true end end
    for r in pairs(cf.auiPetExtra) do hidden[#hidden + 1] = r; HookPetText(r) end
    cf.auiPetBand = cf.auiPetBand or {}
    if not on then
        for r in pairs(cf.auiPetBand) do r:SetAlpha(1) end
        wipe(cf.auiPetBand)
        if cf.auiPetName then cf.auiPetName:Hide(); cf.auiPetLevel:Hide() end
        for _, f in ipairs(hidden) do
            -- Name/Stufe des Charakters wieder zeigen; reine Begleiter-Zeilen bleiben aus (sonst blitzen sie
            -- beim naechsten Wechsel kurz auf), ausser die Armory-Option wird ausgeschaltet
            if f.auiPetHidden and (full or f == nt or f == lt) then f.auiPetHidden = nil; f:SetAlpha(1) end
        end
        return
    end
    if not cf.auiPetName then
        local holder = CreateFrame("Frame", nil, cf)
        holder:SetAllPoints(cf)
        cf.auiPetName = holder:CreateFontString(nil, "OVERLAY")
        cf.auiPetLevel = holder:CreateFontString(nil, "OVERLAY")
        cf.auiPetHolder = holder
    end
    cf.auiPetHolder:SetFrameLevel((cf:GetFrameLevel() or 1) + 20)
    local pn, pl = cf.auiPetName, cf.auiPetLevel
    -- Sofort alle fremden Texte in der Kopfzeile ausblenden (auch noch leere): Blizzards Begleiter-Zeile
    -- wird oft erst nach dem Umschalten gefuellt und waere sonst kurz zu sehen
    do
        local top = cf:GetTop()
        local skip = { [cf.auiPetHolder] = true, [_G.AUI_CharacterStatsFrame or 0] = true,
                       [cf.auiAvgILvl and cf.auiAvgILvl.holder or 0] = true }
        local function band(fr, depth)
            if depth > 5 or skip[fr] then return end
            for _, r in ipairs({ fr:GetRegions() }) do
                if r ~= nt and r ~= lt and r.GetObjectType and r:GetObjectType() == "FontString" and r.GetTop then
                    local rt, rb = r:GetTop(), r:GetBottom()
                    if top and rt and rb and rt <= top + 2 and rb >= top - 60 and r:GetAlpha() > 0 then
                        r:SetAlpha(0)
                        cf.auiPetBand[r] = true
                    end
                end
            end
            for _, c in ipairs({ fr:GetChildren() }) do band(c, depth + 1) end
        end
        if top then band(cf, 0) end
    end
    local f, sz, fl = nt:GetFont(); if f then pn:SetFont(f, sz, fl) end
    f, sz, fl = lt:GetFont(); if f then pl:SetFont(f, sz, fl) end
    -- exakt auf Name/Stufe des Charakters: gleiche Hoehe und vertikale Ausrichtung wie Blizzards Zeilen
    -- (die A-UI in jeder Ansicht an dieselbe Stelle setzt), Breite frei
    pn:ClearAllPoints(); pn:SetPoint("TOPLEFT", nt, "TOPLEFT", 0, 0); pn:SetPoint("BOTTOMLEFT", nt, "BOTTOMLEFT", 0, 0)
    pl:ClearAllPoints(); pl:SetPoint("TOPLEFT", lt, "TOPLEFT", 0, 0); pl:SetPoint("BOTTOMLEFT", lt, "BOTTOMLEFT", 0, 0)
    if nt.GetJustifyV then pn:SetJustifyV(nt:GetJustifyV()) end
    if lt.GetJustifyV then pl:SetJustifyV(lt:GetJustifyV()) end
    if nt.GetShadowOffset then pn:SetShadowOffset(nt:GetShadowOffset()); pn:SetShadowColor(nt:GetShadowColor()) end
    if lt.GetShadowOffset then pl:SetShadowOffset(lt:GetShadowOffset()); pl:SetShadowColor(lt:GetShadowColor()) end
    pn:SetJustifyH("LEFT"); pl:SetJustifyH("LEFT")
    pl:SetWordWrap(false); pn:SetWordWrap(false)
    pn:SetTextColor(1, 1, 1)
    pn:SetText(UnitName("pet") or "")
    -- Blizzards eigene Begleiter-Stufenzeile suchen (z. B. "Stufe 14 Fuchs ((Treuestufe 6) Bester Freund)"),
    -- ausblenden und ihren Treue-Teil uebernehmen
    local fam = UnitCreatureFamily("pet") or ""
    local blizzLine
    if fam ~= "" then
        local function scan(fr, depth)
            if depth > 5 or blizzLine then return end
            for _, r in ipairs({ fr:GetRegions() }) do
                if r ~= pl and r ~= pn and r.GetObjectType and r:GetObjectType() == "FontString" and r.GetText then
                    local t = r:GetText()
                    if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t:find(fam, 1, true) and t:find("%d") then
                        blizzLine = r
                        if r ~= lt then hidden[#hidden + 1] = r; cf.auiPetExtra[r] = true end
                        return
                    end
                end
            end
            for _, c in ipairs({ fr:GetChildren() }) do
                if c ~= cf.auiPetHolder and c ~= _G.AUI_CharacterStatsFrame then scan(c, depth + 1) end
            end
        end
        scan(cf, 0)
    end
    local function plain(t) return (t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    local btext = blizzLine and plain(blizzLine:GetText()) or ""
    -- "Stufe" wie in Blizzards Zeile (Forevers LEVEL ist teils abgekuerzt)
    local levelWord = btext:match("^%s*([^%d%s]+)%s*%d") or L["Level"] or LEVEL or "Level"
    local parts = { string.format("|cffffd100%s %d,|r |cffffffff%s|r", levelWord, UnitLevel("pet") or 0, fam) }
    local loyal = GetPetLoyalty and GetPetLoyalty()
    if (type(loyal) ~= "string" or loyal == "") and btext ~= "" then
        local i = btext:find(fam, 1, true)
        loyal = i and btext:sub(i + #fam) or ""
    end
    loyal = plain(loyal)
    if loyal ~= "" then
        -- z. B. "((Treuestufe 6) Bester Freund)": Teil mit Zahl in Klammern + Rest ohne Klammern
        local inner = loyal:match("%(([^()]*%d[^()]*)%)")
        local rest = loyal
        if inner then rest = rest:gsub("%(([^()]*%d[^()]*)%)", "", 1) end
        rest = rest:gsub("[()]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if inner and inner ~= "" then parts[#parts + 1] = inner:gsub("^%s+", ""):gsub("%s+$", "") end
        if rest ~= "" then parts[#parts + 1] = rest end
    end
    pl:SetText(table.concat(parts, " |cff888888-|r "))
    pn:Show(); pl:Show()
    if cf.auiAvgILvl then cf.auiAvgILvl.holder:Hide() end
    -- Erster Wechsel nach dem Einloggen: Blizzard fuellt seine Begleiter-Zeile evtl. erst einen Moment
    -- spaeter - dann kurz danach erneut suchen (und ab dann ueber den SetText-Haken sofort reagieren)
    if not blizzLine and not cf.auiPetRetry then
        cf.auiPetRetry = true
        for _, t in ipairs({ 0, 0.1, 0.3, 0.6 }) do
            C_Timer.After(t, function()
                if cf.auiPetName and cf.auiPetName:IsShown() then AUI:UpdatePetHeader(true) end
            end)
        end
        C_Timer.After(0.7, function() cf.auiPetRetry = nil end)
    end
    for _, t in ipairs(hidden) do t.auiPetHidden = true; t:SetAlpha(0) end
end

local nameFontOrig, nameLayoutOn
-- Kopfzeile (Begleiter oder Charakter) und Gegenstandsstufe immer gemeinsam umschalten
AUI.SyncPetHeader = function()
    local pdf = _G.PaperDollFrame
    if not nameLayoutOn or (pdf and not pdf:IsVisible()) then return end
    AUI:UpdatePetHeader(PetViewActive())
    if AUI.UpdateAvgItemLevel then AUI:UpdateAvgItemLevel() end
end
local function ApplyNameLayout(active)
    local cf = _G.CharacterFrame
    local nt, lt = NameText(), LevelText()
    if not (cf and nt) then return end
    if not active and not nameLayoutOn then return end   -- nie verschoben: Blizzard nicht dazwischenfunken
    nameLayoutOn = active and true or nil
    SavePoints(nt); if lt then SavePoints(lt) end
    if not nameFontOrig then
        local f, sz, fl = nt:GetFont()
        nameFontOrig = { f, sz, fl, nt:GetJustifyH(), nt:GetWidth() }
    end
    if active then
        local f, sz, fl = nameFontOrig[1], nameFontOrig[2] or 12, nameFontOrig[3]
        if f then nt:SetFont(f, sz + 4, fl) end
        -- Fraktionslogo (wie im Charakter-Tooltip der Mikroleiste) vor Name und Stufe
        local fac = UnitFactionGroup("player")
        local atlas = (fac == "Horde" and "bfa-landingbutton-horde-up") or (fac == "Alliance" and "bfa-landingbutton-alliance-up")
        local nameX = 14
        if atlas then
            if not cf.auiFactionLogo then
                local holder = CreateFrame("Frame", nil, cf)
                holder:SetSize(46, 46)
                cf.auiFactionLogo = holder
                holder.tex = holder:CreateTexture(nil, "ARTWORK")
                holder.tex:SetAllPoints()
            end
            local fl = cf.auiFactionLogo
            fl:SetFrameLevel((cf:GetFrameLevel() or 1) + 5)
            fl:ClearAllPoints()
            fl:SetPoint("TOPLEFT", cf, "TOPLEFT", 6, -2)
            fl.tex:SetAtlas(atlas)
            fl:Show()
            nameX = 6 + 46 + 4
        elseif cf.auiFactionLogo then
            cf.auiFactionLogo:Hide()
        end
        AUI.headerNameX = nameX
        nt:ClearAllPoints()
        nt:SetPoint("TOPLEFT", cf, "TOPLEFT", nameX, -8)
        -- Breite bis vor Blizzards Reiter bzw. die Schliessen-Schaltflaeche
        -- feste Breite (unabhaengig von Ansicht und Reiter-Position), damit nichts springt
        nt:SetWidth(220)
        nt:SetJustifyH("LEFT")
        nt:SetWordWrap(false)
        if lt then
            lt:ClearAllPoints()
            lt:SetPoint("TOPLEFT", nt, "BOTTOMLEFT", 0, -3)
            lt:SetJustifyH("LEFT")
        end
        AUI:UpdatePetHeader(PetViewActive())
    else
        AUI:UpdatePetHeader(false, true)
        RestorePoints(nt); if lt then RestorePoints(lt) end
        if cf.auiFactionLogo then cf.auiFactionLogo:Hide() end
        if nameFontOrig[1] then nt:SetFont(nameFontOrig[1], nameFontOrig[2], nameFontOrig[3]) end
        if nameFontOrig[4] then nt:SetJustifyH(nameFontOrig[4]) end
        if nameFontOrig[5] and nameFontOrig[5] > 0 then nt:SetWidth(nameFontOrig[5]) end
    end
end

local armoryPending = false
-- Weicher Uebergang ("einrollen und ausrollen"): Beim Wechsel zwischen Armory- und schmaler Ansicht
-- (Titel, Ausruestungsmanager, Begleiter) rollt ein Vorhang im Fensterhintergrund von rechts ueber den
-- Inhalt, darunter wird umgebaut, dann rollt er nach rechts wieder auf und gibt die neue Ansicht frei.
-- Das Fenster selbst wird weder abgeschnitten noch umgehaengt; andere Addons bleiben unberuehrt.
local animFrame, animating = CreateFrame("Frame"), false
local ROLL_IN, ROLL_OUT = 0.20, 0.32
local function Smooth(a) return a * a * (3 - 2 * a) end

local curtain
local function Curtain(cf)
    if not curtain then
        curtain = CreateFrame("Frame", "AUI_CharacterCurtain", cf)
        curtain.bg = curtain:CreateTexture(nil, "BACKGROUND")
        curtain.bg:SetAllPoints()
        curtain.edge = curtain:CreateTexture(nil, "ARTWORK")
        curtain.edge:SetWidth(2)
        curtain:EnableMouse(true)          -- waehrend des Uebergangs keine Klicks auf halbe Inhalte
        curtain:Hide()
    end
    local r, g, b = 0.06, 0.06, 0.06
    if E.media and E.media.backdropcolor then r, g, b = unpack(E.media.backdropcolor) end
    curtain.bg:SetColorTexture(r, g, b, 1)
    local cr, cg, cb = 0, 1, 0.82
    if E.media and E.media.rgbvaluecolor then cr, cg, cb = unpack(E.media.rgbvaluecolor) end
    curtain.edge:SetColorTexture(cr, cg, cb, 0.9)
    curtain:SetFrameStrata(cf:GetFrameStrata() or "MEDIUM")
    curtain:SetFrameLevel(math.min(9000, (cf:GetFrameLevel() or 1) + 200))
    return curtain
end

-- Vorhang: Anteil 0 (offen) .. 1 (ganz zu). fromRight = Kante kommt von rechts (einrollen),
-- sonst haengt er rechts und die Kante wandert nach rechts (ausrollen).
local INSET_TOP, INSET = 47, 3            -- Name/Stufe/Klasse bleiben oben sichtbar
local function SetCurtain(cf, k, closing)
    local c = Curtain(cf)
    local full = (cf:GetWidth() or 0) - 2 * INSET
    local w = math.max(0.01, full * k)
    c:ClearAllPoints()
    c:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -INSET, -INSET_TOP)
    c:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -INSET, INSET)
    c:SetWidth(w)
    c.edge:ClearAllPoints()
    c.edge:SetPoint("TOPLEFT"); c.edge:SetPoint("BOTTOMLEFT")
    c:SetShown(k > 0)
end

local function Animate(dur, step, done)
    local t = 0
    animFrame:SetScript("OnUpdate", function(self, el)
        t = t + el
        if InCombatLockdown() then t = dur end      -- Kampf: sofort fertig
        step(Smooth(math.min(1, t / dur)))
        if t >= dur then
            self:SetScript("OnUpdate", nil)
            if done then done() end
        end
    end)
end

-- Panel rechts an das Charakterfenster haengen (Sichtbarkeit bleibt unangetastet: andere Addons
-- wie Camelot blenden es selbst aus, wenn sie ihren eigenen Bereich zeigen)
local function SyncPanel()
    local sf, cf = _G.AUI_CharacterStatsFrame, _G.CharacterFrame
    if not (sf and cf) then return end
    sf:ClearAllPoints()
    sf:SetPoint("TOPLEFT", cf, "TOPRIGHT", 2, 0)
    sf:SetPoint("BOTTOMLEFT", cf, "BOTTOMRIGHT", 2, 0)
    sf:SetFrameLevel(cf:GetFrameLevel() or 1)
end
AUI.SyncStatsPanel = SyncPanel

-- aktuelle Ansicht (Armory, Begleiter, Ausruestungsmanager, Titel ...): auch Wechsel zwischen zwei
-- schmalen Ansichten bekommen den Uebergang
local lastView
local function ViewKey(want)
    if want then return 'armory' end
    if PetViewActive() then return 'pet' end
    for _, f in ipairs(SidebarPanes()) do
        if f.IsVisible and f:IsVisible() and not IsStatsContainer(f) then return (f.GetName and f:GetName()) or tostring(f) end
    end
    return 'narrow'
end
if _G.CharacterFrame then _G.CharacterFrame:HookScript("OnShow", function() lastView = nil end) end
if _G.PaperDollFrame then
    -- zurueck auf die Ausruestungsseite: ohne Uebergang sauber neu aufbauen
    _G.PaperDollFrame:HookScript("OnShow", function()
        lastView = nil
        C_Timer.After(0, function() if AUI.ApplyArmoryLayout then AUI:ApplyArmoryLayout() end end)
    end)
    _G.PaperDollFrame:HookScript("OnHide", function()
        if AUI.CancelCurtain then AUI.CancelCurtain() end
        if AUI.UpdatePetHeader then AUI:UpdatePetHeader(false) end   -- Ruf, Fertigkeiten ...: wieder Blizzards Titel
    end)
end

local animStarted = 0
local function FinishAnimation()
    animFrame:SetScript("OnUpdate", nil)
    animating = false
    AUI.curtainReveal = nil
    if curtain then curtain:Hide() end
end

-- Nur auf der Ausruestungsseite umbauen: auf Ruf, Fertigkeiten usw. sind Blizzards Seitenleisten
-- versteckt - ein Umbau dort wuerde beim Zurueckkehren Armory und Ausruestungsmanager/Begleiter
-- uebereinanderlegen
local function OnPaperDollPage()
    local pdf = _G.PaperDollFrame
    return not pdf or pdf:IsVisible()
end

AUI.CancelCurtain = function() FinishAnimation(); lastView = nil end

function AUI:ApplyArmoryLayout()
    local cf = _G.CharacterFrame
    local db = E.db.AUI.characterStats
    if not OnPaperDollPage() then return end
    if animating and (GetTime() - animStarted) < 2 then
        -- Aufdecken zwischen zwei schmalen Ansichten: Inhalt (z. B. Begleiter-Kopfzeile) sofort nachziehen
        if AUI.curtainReveal and cf and cf:IsShown() and not InCombatLockdown() then
            AUI:ApplyArmoryLayoutNow()
            lastView = ViewKey((db.enable and db.armory and not OtherSidebarOpen()) and true or false)
        end
        return   -- ein Armory-Wechsel baut am Ende ohnehin neu auf
    end
    if animating then FinishAnimation() end                          -- haengengeblieben: aufraeumen
    if not (cf and cf:IsShown()) or InCombatLockdown() or not (db and db.smoothSwitch ~= false) then
        return AUI:ApplyArmoryLayoutNow()
    end
    local want = (db.enable and db.armory and not OtherSidebarOpen()) and true or false
    local isActive = AUI.armoryActive and true or false
    local view, prevView = ViewKey(want), lastView
    lastView = view
    if want == isActive then
        -- Wechsel zwischen zwei schmalen Ansichten (z. B. Begleiter <-> Ausruestungsmanager): Blizzard hat
        -- den Inhalt schon getauscht - Vorhang sofort zu und nach rechts ausrollen
        if prevView and view ~= prevView and db.enable and db.armory and (cf:GetWidth() or 0) >= 100 then
            AUI:ApplyArmoryLayoutNow()
            animating = true
            AUI.curtainReveal = true
            animStarted = GetTime()
            SetCurtain(cf, 1)
            Animate(ROLL_OUT, function(a) SetCurtain(cf, 1 - a) end, function()
                FinishAnimation()
                AUI:ApplyArmoryLayoutNow()
            end)
            return
        end
        return AUI:ApplyArmoryLayoutNow()
    end
    if (cf:GetWidth() or 0) < 100 then return AUI:ApplyArmoryLayoutNow() end

    animating = true
    animStarted = GetTime()
    -- 1) Vorhang von rechts einrollen
    Animate(ROLL_IN, function(a) SetCurtain(cf, a) end, function()
        -- 2) unter dem Vorhang umbauen
        local ok = pcall(AUI.ApplyArmoryLayoutNow, AUI)
        if AUI.UpdateCharacterStats then pcall(AUI.UpdateCharacterStats, AUI) end
        if not ok then FinishAnimation() return end
        SetCurtain(cf, 1)
        -- 3) nach rechts wieder ausrollen
        Animate(ROLL_OUT, function(a) SetCurtain(cf, 1 - a) end, function()
            FinishAnimation()
            local want2 = (db.enable and db.armory and not OtherSidebarOpen()) and true or false
            if want2 ~= (AUI.armoryActive and true or false) then AUI:ApplyArmoryLayout() end
        end)
    end)
end

local narrowHidden, narrowBg = {}, nil
function AUI:ApplyArmoryLayoutNow()
    local cf = _G.CharacterFrame
    if not cf or not cf:IsShown() then return end
    if not OnPaperDollPage() then return end
    local db = E.db.AUI.characterStats
    local combat = InCombatLockdown()
    -- Im Kampf laesst sich die Fensterbreite nicht aendern (geschuetzt). Dann die Armory nur zeigen, wenn
    -- das Fenster schon breit ist, sonst sauber die normale Ansicht - und nach dem Kampf nachholen.
    if combat then
        armoryPending = true
    else
        armoryPending = false
        if db.enable and db.armory then SetCharacterFrameWide(true) end
    end
    local sidebarOpen = OtherSidebarOpen()
    AUI.sidebarViewOpen = (db.enable and db.armory and sidebarOpen) and true or nil
    local want = db.enable and db.armory and not sidebarOpen
    if want and combat and not IsWide(cf) then want = false end

    local head, hands, trinket = _G.CharacterHeadSlot, _G.CharacterHandsSlot, _G.CharacterTrinket1Slot
    local mh, model = _G.CharacterMainHandSlot, ModelFrame()
    local list = _G.CharacterStatsPaneScrollBox
    if not (head and hands and trinket and mh and model and list) then
        AUI.armoryActive = false
        return
    end
    local tabs = SidebarTabs()
    for _, f in ipairs({ hands, mh, model, tabs }) do if f then SavePoints(f) end end

    if want then
        -- Blizzards Werte-Liste aus
        for _, f in ipairs(StatsListFrames()) do
            if f then
                f:SetAlpha(0)
                if f.EnableMouse and f.GetObjectType and f:GetObjectType() ~= 'Texture' then f:EnableMouse(false) end
                f.auiArmoryHidden = true
            end
        end
        -- rechte Spalte an den rechten Rand (bisher Platz der Werte-Liste), gleiche Hoehe wie links
        local listRight = list:GetRight() or (hands:GetRight() or 0)
        local yOff = (head:GetTop() or 0) - (cf:GetTop() or 0)
        hands:ClearAllPoints()
        hands:SetPoint("TOPRIGHT", cf, "TOPLEFT", (listRight - (cf:GetLeft() or 0)) - 14, yOff)
        -- Modell fuellt die Mitte - oben und unten exakt so hoch wie in der schmalen Ansicht,
        -- damit beim Wechsel nichts springt: Blizzards Lage kurz herstellen und messen
        RestorePoints(model)
        local cTop = cf:GetTop() or 0
        local mTop = (model:GetTop() or cTop) - cTop
        local mBot = (model:GetBottom() or cTop) - cTop
        AUI.modelTopOffset = mTop
        model:ClearAllPoints()
        model:SetPoint("TOPLEFT", head, "TOPRIGHT", 6, mTop - ((head:GetTop() or cTop) - cTop))
        model:SetPoint("BOTTOMRIGHT", trinket, "BOTTOMLEFT", -6, mBot - ((trinket:GetBottom() or cTop) - cTop))
        -- Textbreite neben den Plaetzen: halbe Modellbreite abzueglich Abstand
        local gap = ((trinket:GetLeft() or 0) - (head:GetRight() or 0))
        AUI.armoryTextWidth = math.max(90, gap / 2 - 18)
        -- Waffen mittig unter dem Modell
        local w = mh:GetWidth() or 37
        local bottomOff = (mh:GetBottom() or 0) - (cf:GetBottom() or 0)
        mh:ClearAllPoints()
        mh:SetPoint("BOTTOM", cf, "BOTTOMLEFT", ((head:GetRight() or 0) + (trinket:GetLeft() or 0)) / 2 - (cf:GetLeft() or 0) - (w + 5), bottomOff)
        -- Blizzards drei Reiter (Werte, Titel, Ausruestungsmanager) nach oben ueber das Modell
        if tabs and armoryOrig[tabs] and armoryOrig[tabs][1] then
            local p1 = armoryOrig[tabs][1]
            tabs:ClearAllPoints()
            tabs:SetPoint(p1[1], p1[2], p1[3], p1[4] or 0, (p1[5] or 0) + 24)
            tabs:SetFrameLevel(model:GetFrameLevel() + 10)
            -- Lage relativ zur oberen rechten Fensterecke merken: dort stehen die Reiter auch in den
            -- schmalen Ansichten (Titel, Ausruestungsmanager, Begleiter)
            local tr, tt, cr, ct = tabs:GetRight(), tabs:GetTop(), cf:GetRight(), cf:GetTop()
            if tr and tt and cr and ct then AUI.sidebarTabsOffset = { tr - cr, tt - ct } end
        end
        SetExpandButtonsHidden(true)
        AUI.armoryActive = true
    elseif AUI.armoryActive then
        -- Nur EINMAL beim Verlassen der Armory-Ansicht zuruecksetzen. Danach nichts mehr anfassen:
        -- Blizzard blendet auf anderen Reitern (Fertigkeiten, PvP, Waehrungen ...) selbst Teile aus,
        -- ein erneutes Einblenden durch A-UI wuerde sich mit Blizzards Inhalt ueberlagern.
        for _, f in ipairs({ hands, mh, model, tabs }) do if f then RestorePoints(f) end end
        for _, f in ipairs(StatsListFrames()) do
            if f and f.auiArmoryHidden then
                f.auiArmoryHidden = nil
                f:SetAlpha(1)
                if f.EnableMouse and f.GetObjectType and f:GetObjectType() ~= 'Texture' then f:EnableMouse(true) end
            end
        end
        AUI.armoryActive = false
    end
    -- Rechter Hintergrund in den schmalen Ansichten oben buendig mit der Modell-Vorschau.
    -- Blizzards/ElvUIs Hintergrund laesst sich nicht verschieben, ohne den Inhalt mitzuziehen:
    -- die zu hohen Hintergrund-Teile werden ausgeblendet und durch einen eigenen ersetzt.
    for f in pairs(narrowHidden) do
        if not f.auiArmoryHidden then f:SetAlpha(1) end
        narrowHidden[f] = nil
    end
    if not want and db.enable and db.armory then
        local mt = model:GetTop()
        local L, R, B
        if mt then
            local skip = { [list] = true, [_G.CharacterStatsPane or 0] = true, [_G.CharacterStatsPaneScrollBar or 0] = true }
            for _, f in ipairs(StatsListFrames()) do
                if f and not skip[f] and f.GetTop and f.SetAlpha then
                    local t, h = f:GetTop(), f:GetHeight() or 0
                    if t and t > mt + 2 and h > 100 and f:GetLeft() then
                        f:SetAlpha(0)
                        narrowHidden[f] = true
                        -- Schnittmenge: der innerste Hintergrund bestimmt die Kanten
                        L = math.max(L or f:GetLeft(), f:GetLeft())
                        R = math.min(R or f:GetRight(), f:GetRight())
                        B = math.max(B or f:GetBottom(), f:GetBottom())
                    end
                end
            end
        end
        if L and R and B and R - L > 50 then
            if not narrowBg then
                narrowBg = CreateFrame("Frame", "AUI_CharacterRightPaneBg", _G.PaperDollFrame or cf, "BackdropTemplate")
                narrowBg:SetTemplate("Transparent")
            end
            local cl, cb = cf:GetLeft() or 0, cf:GetBottom() or 0
            narrowBg:ClearAllPoints()
            narrowBg:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", L - cl, mt - cb)
            narrowBg:SetPoint("BOTTOMRIGHT", cf, "BOTTOMLEFT", R - cl, B - cb)
            narrowBg:SetFrameLevel((cf:GetFrameLevel() or 1) + 1)
            narrowBg:Show()
        elseif narrowBg then
            narrowBg:Hide()
        end
    elseif narrowBg then
        narrowBg:Hide()
    end
    -- Werte/Titel/Ausruestung/Begleiter-Reiter in den schmalen Ansichten an dieselbe Stelle wie in der Armory
    if tabs and not want and db.enable and db.armory then
        local o = AUI.sidebarTabsOffset or { -75, -41 }
        tabs:ClearAllPoints()
        tabs:SetPoint("TOPRIGHT", cf, "TOPRIGHT", o[1], o[2])
        tabs:SetFrameLevel((cf:GetFrameLevel() or 1) + 30)
    end
    -- Ein-/Ausklapp-Pfeil grundsaetzlich weg, solange die Armory an ist (Einklappen zerreisst das Layout)
    SetExpandButtonsHidden(db.enable and db.armory and true or false)
    -- Name, Stufe und Klasse in jeder Ansicht (Werte, Titel, Ausruestungsmanager, Begleiter) an derselben Stelle
    ApplyNameLayout(db.enable and db.armory and true or false)
    SyncPanel()
    AUI:UpdateItemOverlays()
end

do
    local w = CreateFrame("Frame")
    w:RegisterEvent("PLAYER_REGEN_ENABLED")
    w:RegisterEvent("ADDON_LOADED")
    w:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_REGEN_ENABLED" and armoryPending then AUI:ApplyArmoryLayout() end
    end)
    -- Werte/Titel/Ausruestung/Begleiter-Reiter gehoeren nur zur Ausruestungsseite: auf Ruf, Fertigkeiten,
    -- PvP usw. ausblenden (dort lagen sie ueber dem Inhalt)
    local function TabsVisibility()
        local tabs, pdf = SidebarTabs(), _G.PaperDollFrame
        if not (tabs and pdf) then return end
        local onPaperDoll = pdf:IsVisible() and true or false
        if not onPaperDoll and E.db.AUI.characterStats.enable then
            if tabs:IsShown() then tabs.auiHiddenOffPage = true; tabs:Hide() end
        elseif tabs.auiHiddenOffPage then
            tabs.auiHiddenOffPage = nil
            tabs:Show()
        end
    end
    local function hookTabsVisibility()
        local tabs, pdf = SidebarTabs(), _G.PaperDollFrame
        if not (tabs and pdf) or tabs.auiVisHook then return end
        tabs.auiVisHook = true
        pdf:HookScript("OnShow", TabsVisibility)
        pdf:HookScript("OnHide", TabsVisibility)
        tabs:HookScript("OnShow", function()
            if not pdf:IsVisible() and E.db.AUI.characterStats.enable then TabsVisibility() end
        end)
        if _G.CharacterFrame then _G.CharacterFrame:HookScript("OnShow", TabsVisibility) end
    end
    hookTabsVisibility()
    -- Reiter unten im Charakterfenster: schon beim Klick ausblenden, bevor die neue Seite gezeichnet wird
    for i = 1, 6 do
        local b = _G["CharacterFrameTab" .. i]
        if b and not b.auiTabsVisHook then
            b.auiTabsVisHook = true
            b:HookScript("OnClick", TabsVisibility)
        end
    end
    if _G.CharacterFrame_ShowSubFrame then hooksecurefunc("CharacterFrame_ShowSubFrame", TabsVisibility) end
    local function hookPane(name)
        local f = _G[name]
        if f and not f.auiArmoryHook then
            f:HookScript("OnShow", function() C_Timer.After(0, function() AUI:ApplyArmoryLayout(); AUI:UpdateCharacterStats() end) end)
            f:HookScript("OnHide", function() C_Timer.After(0, function() AUI:ApplyArmoryLayout(); AUI:UpdateCharacterStats() end) end)
            f.auiArmoryHook = true
        end
    end
    -- Begleiter-Elemente: Ein-/Ausblenden = Reiterwechsel
    local function petChanged()
        if AUI.SyncPetHeader then AUI.SyncPetHeader() end   -- Kopfzeile sofort, ohne Ueberlagerung
        C_Timer.After(0.05, function()
            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                AUI:ApplyArmoryLayout()
                AUI:UpdateCharacterStats()
            end
        end)
    end
    for _, n in ipairs({ "CharacterHeadSlot", "PaperDollItemsFrame", "PetPaperDollFrame", "PetModelFrame", "PetPaperDollFrameExpBar" }) do
        local f = _G[n]
        if f and f.HookScript and not f.auiPetViewHook then
            f:HookScript("OnShow", petChanged)
            f:HookScript("OnHide", petChanged)
            f.auiPetViewHook = true
        end
    end

    -- Reiterwechsel Charakter <-> Begleiter: Blizzard schreibt die Stufen-Zeile neu
    local lvl = _G.CharacterLevelText
    if lvl and not lvl.auiPetHook then
        local pending = false
        local function onLevelText()
            if AUI.SyncPetHeader then AUI.SyncPetHeader() end
            if pending then return end
            pending = true
            C_Timer.After(0.05, function()
                pending = false
                if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                    AUI:ApplyArmoryLayout()
                    AUI:UpdateCharacterStats()
                end
            end)
        end
        hooksecurefunc(lvl, "SetText", onLevelText)
        if lvl.SetFormattedText then hooksecurefunc(lvl, "SetFormattedText", onLevelText) end
        lvl.auiPetHook = true
    end
    -- Seitenleisten-Wechsel ueber Blizzards Reiter
    if _G.PaperDollFrame_SetSidebar then
        hooksecurefunc("PaperDollFrame_SetSidebar", function()
            C_Timer.After(0, function()
                if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                    AUI:ApplyArmoryLayout(); AUI:UpdateCharacterStats()
                end
            end)
        end)
    end
    local cf = _G.CharacterFrame
    if cf then
        cf:HookScript("OnShow", function()
            hookPane("PaperDollTitlesPane"); hookPane("PaperDollEquipmentManagerPane"); hookPane("PetPaperDollFrame")
            hookPane("GearManagerDialog")
            for _, f in ipairs(SidebarPanes()) do
                if not f.auiArmoryHook and f.HookScript then
                    f:HookScript("OnShow", function() C_Timer.After(0, function() AUI:ApplyArmoryLayout(); AUI:UpdateCharacterStats() end) end)
                    f:HookScript("OnHide", function() C_Timer.After(0, function() AUI:ApplyArmoryLayout(); AUI:UpdateCharacterStats() end) end)
                    f.auiArmoryHook = true
                end
            end
            C_Timer.After(0.05, function() AUI:ApplyArmoryLayout() end)
        end)
    end
end

do
    local pe = CreateFrame("Frame")
    for _, ev in ipairs({ "UNIT_PET", "UNIT_HAPPINESS", "PET_UI_UPDATE", "UNIT_PET_EXPERIENCE", "UNIT_STATS", "UNIT_RESISTANCES", "PET_BAR_UPDATE" }) do
        pcall(pe.RegisterEvent, pe, ev)
    end
    pe:SetScript("OnEvent", function(_, ev, unit)
        if (ev == "UNIT_STATS" or ev == "UNIT_RESISTANCES") and unit ~= "pet" then return end
        if PetViewActive() then AUI:UpdateCharacterStats() end
    end)
end

-- Diagnose: /auichar (welche Rahmen das Charakterfenster in diesem Client hat)
SLASH_AUICHAR1 = "/auichar"
SlashCmdList.AUICHAR = function()
    local names = { "CharacterModelScene", "CharacterModelFrame", "CharacterStatsPane", "CharacterStatsPaneScrollBox",
        "CharacterStatsPaneScrollBar", "PaperDollTitlesPane", "PaperDollEquipmentManagerPane", "PaperDollSidebarTabs",
        "PaperDollSidebarTab1", "CharacterHeadSlot", "CharacterHandsSlot", "CharacterTrinket1Slot", "CharacterMainHandSlot" }
    print("|cff00ffd2A-UI|r Charakterfenster (Armory aktiv: " .. tostring(AUI.armoryActive) .. ")")
    print("  Begleiter-Ansicht: " .. tostring(AUI.PetViewActive and AUI.PetViewActive()) .. "  Stufen-Zeile: " .. tostring(_G.CharacterLevelText and _G.CharacterLevelText:GetText())
        .. "  Familie: " .. tostring(UnitCreatureFamily and UnitCreatureFamily("pet")) .. "  Breite: " .. tostring(_G.CharacterFrame and math.floor(_G.CharacterFrame:GetWidth())))
    for _, n in ipairs({ "PetPaperDollFrame", "PetModelFrame", "PetLevelText", "PetNameText", "PetPaperDollFrameExpBar" }) do
        local f = _G[n]
        print("  " .. n .. ": " .. (f and (f:IsVisible() and "sichtbar" or "versteckt") or "fehlt"))
    end
    for _, b in ipairs(ExpandButtons()) do
        print("  Ein-/Ausklapp-Schaltflaeche: " .. tostring(b:GetName() or b:GetDebugName()) .. "  ausgeblendet=" .. tostring(b.auiArmoryHideBtn ~= nil))
    end
    for _, n in ipairs(names) do
        local f = _G[n]
        print(string.format("  %s: %s", n, f and (f:IsShown() and "da, sichtbar" or "da, versteckt") or "fehlt"))
    end
end

-- =====================================================================
-- 5. STATS RENDERN (WOW FOREVER / CLASSIC)
-- =====================================================================
-- Index der Zauberschulen fuer Blizzards SPELL_SCHOOLn_NAME (in jeder Client-Sprache)
local SCHOOL_GLOBAL = { Holy = 1, Fire = 2, Nature = 3, Frost = 4, Shadow = 5, Arcane = 6 }

local function Cap(str)
    if type(str) ~= "string" then return str end
    return (str:gsub("^%l", string.upper))
end

-- Ruestungs-Schadensreduktion gegen einen Gegner der eigenen Stufe (wie Blizzards Tooltip)
local function ArmorReduction(armor, level)
    if type(PaperDollFrame_GetArmorReduction) == "function" then
        local ok, v = pcall(PaperDollFrame_GetArmorReduction, armor, level)
        if ok and type(v) == "number" then return v end
    end
    local dr
    if level < 60 then
        dr = armor / (armor + 400 + 85 * level)
    else
        dr = armor / (armor - 22167.5 + 467.5 * level)
    end
    return math.max(0, math.min(0.75, dr)) * 100
end

-- Geheime Kampfwerte: Neuere Clients liefern Werte wie Primaerattribute oder Angriffskraft im Kampf
-- teils als "geheim". Rechnen damit ist nicht erlaubt (Ergebnis waere 0). Dann bleibt die letzte
-- Anzeige stehen und wird nach dem Kampf aktualisiert.
local function IsSecretValue(v)
    if v == nil then return false end
    if issecretvalue then return issecretvalue(v) and true or false end
    return not pcall(function() return v + 0 end)
end

local function StatsAreSecret()
    local _, stat = UnitStat("player", 1)
    if IsSecretValue(stat) then return true end
    local base = UnitAttackPower and UnitAttackPower("player")
    if IsSecretValue(base) then return true end
    local hp = UnitHealthMax("player")
    return IsSecretValue(hp)
end

local statsPendingAfterCombat = false
local regenWatcher = CreateFrame("Frame")
regenWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")

local function UpdateClassicStats()
    if StatsAreSecret() then
        if not statsPendingAfterCombat then
            statsPendingAfterCombat = true
            regenWatcher:SetScript("OnEvent", function()
                statsPendingAfterCombat = false
                C_Timer.After(0.2, function() UpdateClassicStats() end)
            end)
        end
        return
    end
    local cfg = E.db.AUI.characterStats.categories or {}
    local lineCount = 0
    local _, playerClass = UnitClass("player")
    local playerLevel = UnitLevel("player")

    -- 1. ALLGEMEIN (GENERAL)
    if cfg.general ~= false then
        AddCategoryHeader(L["General"])
        lineCount = 0

        -- Gesundheit (Health)
        local curHP = UnitHealth("player")
        local maxHP = UnitHealthMax("player")
        local sCurHP = SafeNumber(curHP, 0)
        local sMaxHP = SafeNumber(maxHP, 0)
        lineCount = lineCount + 1
        AddStatLine(L["Health"], BreakUpLargeNumbers and BreakUpLargeNumbers(sMaxHP) or tostring(sMaxHP), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = {}, key = "HEALTH", labels = { HEALTH } })

        -- Mana / Ressource
        local maxPower = UnitPowerMax("player")
        local sMaxPower = SafeNumber(maxPower, 0)
        if sMaxPower > 0 then
            local _, powerToken = UnitPowerType("player")
            local powerName = _G[powerToken] or L["Mana"]
            lineCount = lineCount + 1
            AddStatLine(powerName, BreakUpLargeNumbers and BreakUpLargeNumbers(sMaxPower) or tostring(sMaxPower), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = {}, key = "POWER", labels = { powerName, MANA } })
        end

        -- Bewegungsgeschwindigkeit (Movement Speed)
        local curSpeed, runSpeed = GetUnitSpeed("player")
        local rawS = SafeNumber(runSpeed or curSpeed or 7, 7)
        local speedPct = (rawS / 7) * 100
        lineCount = lineCount + 1
        AddStatLine(L["Movement Speed"], string.format("%.0f%%", speedPct), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = {}, key = "MOVESPEED", labels = { STAT_MOVEMENT_SPEED, SPEED } })

        -- Haltbarkeit & Reparaturkosten
        local curDur, maxDur = 0, 0
        local totalRepairCost = 0
        for slot = 1, 18 do
            if slot ~= 4 and slot ~= 19 then
                local v1, v2 = GetInventoryItemDurability(slot)
                local sV1, sV2 = SafeNumber(v1, 0), SafeNumber(v2, 0)
                if sV2 > 0 then
                    curDur = curDur + sV1
                    maxDur = maxDur + sV2
                end

                local slotCost = GetSlotRepairCost(slot)
                if slotCost > 0 then
                    totalRepairCost = totalRepairCost + slotCost
                end
            end
        end

        local durPercent = (maxDur > 0) and (curDur / maxDur * 100) or 100
        local rD, gD, bD = E:ColorGradient(durPercent * 0.01, 1, 0, 0, 1, 1, 0, 0, 1, 0)
        lineCount = lineCount + 1
        AddStatLine((DURABILITY or L["Durability"]), string.format("|cff%02x%02x%02x%.0f%%|r", rD * 255, gD * 255, bD * 255, durPercent), lineCount % 2 == 0, nil, nil, nil, nil)
        
        lineCount = lineCount + 1
        AddStatLine(L["Repair Cost"], FormatCostFull(totalRepairCost), lineCount % 2 == 0, nil, nil, nil, nil)
    end

    -- 2. ATTRIBUTE
    if cfg.attributes ~= false then
        AddCategoryHeader((STAT_CATEGORY_ATTRIBUTES or L["Attributes"]))
        lineCount = 0

        -- Stärke
        lineCount = lineCount + 1
        local _, strStat, strPos, strNeg = UnitStat("player", 1)
        local sStat, sPos, sNeg = SafeNumber(strStat, 0), SafeNumber(strPos, 0), SafeNumber(strNeg, 0)
        local strValStr = tostring(sStat)
        if sPos > 0 then strValStr = strValStr .. " |cff00ff00(+" .. sPos .. ")|r" end
        if sNeg < 0 then strValStr = strValStr .. " |cffff0000(" .. sNeg .. ")|r" end
        AddStatLine((SPELL_STAT1_NAME or L["Strength"]), strValStr, lineCount % 2 == 0, nil, nil, nil, nil, { fn = { "PaperDollFrame_SetStat" }, args = { 1 }, key = "STRENGTH" })

        -- Beweglichkeit
        lineCount = lineCount + 1
        local _, agiStat, agiPos, agiNeg = UnitStat("player", 2)
        local sAgiStat, sAgiPos, sAgiNeg = SafeNumber(agiStat, 0), SafeNumber(agiPos, 0), SafeNumber(agiNeg, 0)
        local agiValStr = tostring(sAgiStat)
        if sAgiPos > 0 then agiValStr = agiValStr .. " |cff00ff00(+" .. sAgiPos .. ")|r" end
        if sAgiNeg < 0 then agiValStr = agiValStr .. " |cffff0000(" .. sAgiNeg .. ")|r" end
        AddStatLine((SPELL_STAT2_NAME or L["Agility"]), agiValStr, lineCount % 2 == 0, nil, nil, nil, nil, { fn = { "PaperDollFrame_SetStat" }, args = { 2 }, key = "AGILITY" })

        -- Ausdauer
        lineCount = lineCount + 1
        local _, staStat, staPos, staNeg = UnitStat("player", 3)
        local sStaStat, sStaPos, sStaNeg = SafeNumber(staStat, 0), SafeNumber(staPos, 0), SafeNumber(staNeg, 0)
        local staValStr = tostring(sStaStat)
        if sStaPos > 0 then staValStr = staValStr .. " |cff00ff00(+" .. sStaPos .. ")|r" end
        if sStaNeg < 0 then staValStr = staValStr .. " |cffff0000(" .. sStaNeg .. ")|r" end
        AddStatLine((SPELL_STAT3_NAME or L["Stamina"]), staValStr, lineCount % 2 == 0, nil, nil, nil, nil, { fn = { "PaperDollFrame_SetStat" }, args = { 3 }, key = "STAMINA" })

        -- Intelligenz
        lineCount = lineCount + 1
        local _, intStat, intPos, intNeg = UnitStat("player", 4)
        local sIntStat, sIntPos, sIntNeg = SafeNumber(intStat, 0), SafeNumber(intPos, 0), SafeNumber(intNeg, 0)
        local intValStr = tostring(sIntStat)
        if sIntPos > 0 then intValStr = intValStr .. " |cff00ff00(+" .. sIntPos .. ")|r" end
        if sIntNeg < 0 then intValStr = intValStr .. " |cffff0000(" .. sIntNeg .. ")|r" end
        AddStatLine((SPELL_STAT4_NAME or L["Intellect"]), intValStr, lineCount % 2 == 0, nil, nil, nil, nil, { fn = { "PaperDollFrame_SetStat" }, args = { 4 }, key = "INTELLECT" })

        -- Willenskraft
        lineCount = lineCount + 1
        local _, spiStat, spiPos, spiNeg = UnitStat("player", 5)
        local sSpiStat, sSpiPos, sSpiNeg = SafeNumber(spiStat, 0), SafeNumber(spiPos, 0), SafeNumber(spiNeg, 0)
        local spiValStr = tostring(sSpiStat)
        if sSpiPos > 0 then spiValStr = spiValStr .. " |cff00ff00(+" .. sSpiPos .. ")|r" end
        if sSpiNeg < 0 then spiValStr = spiValStr .. " |cffff0000(" .. sSpiNeg .. ")|r" end
        AddStatLine((SPELL_STAT5_NAME or L["Spirit"]), spiValStr, lineCount % 2 == 0, nil, nil, nil, nil, { fn = { "PaperDollFrame_SetStat" }, args = { 5 }, key = "SPIRIT" })
    end

    -- 3. NAHKAMPF
    if cfg.melee ~= false then
        AddCategoryHeader((STAT_CATEGORY_MELEE or L["Melee"]))
        lineCount = 0
        local minDmg, maxDmg = UnitDamage("player")
        local speed = UnitAttackSpeed("player")
        local ap, posAP, negAP = UnitAttackPower("player")
        local critApi = SafeNumber(GetCritChance(), 0)
        local crit = math.max(critApi, (OwnValue("crit", "melee")))
        local hitApi = SafeNumber(GetHitModifier and GetHitModifier(), 0)
        local gH, tH = OwnValue("hit", "melee")
        local hit = math.max(hitApi, gH + tH)

        lineCount = lineCount + 1
        local safeMin = SafeFloor(minDmg, 0)
        local safeMax = SafeCeil(maxDmg, 0)
        AddStatLine((DAMAGE or L["Damage"]), string.format("%d - %d", safeMin, safeMax), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = { "PaperDollFrame_SetDamage" }, key = "MAINHAND_DAMAGE", labels = { MAINHANDSLOT, DAMAGE } }, true)

        lineCount = lineCount + 1
        local mhSpeed, ohSpeed = UnitAttackSpeed("player")
        AddStatLine((ATTACK_SPEED or L["Attack Speed"]), string.format("%.2f", SafeNumber(speed, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine((ATTACK_SPEED or L["Attack Speed"]), 1, 1, 1)
            tt:AddDoubleLine(MAINHANDSLOT or L["Main Hand"], string.format(L["%.2f sec"], SafeNumber(mhSpeed, 0)), 1, 0.82, 0, 1, 1, 1)
            if ohSpeed and SafeNumber(ohSpeed, 0) > 0 then
                tt:AddDoubleLine(SECONDARYHANDSLOT or L["Off Hand"], string.format(L["%.2f sec"], SafeNumber(ohSpeed, 0)), 1, 0.82, 0, 1, 1, 1)
            end
            tt:AddLine(L["Time between two weapon swings. Lower is faster."], 1, 0.82, 0, true)
        end,
            { fn = { "PaperDollFrame_SetAttackSpeed" }, labels = { ATTACK_SPEED, WEAPON_SPEED, STAT_ATTACK_SPEED } }, true)

        lineCount = lineCount + 1
        local totalAP = SafeNumber(ap, 0) + SafeNumber(posAP, 0) + SafeNumber(negAP, 0)
        AddStatLine((STAT_ATTACK_POWER or L["Attack Power"]), tostring(totalAP), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = { "PaperDollFrame_SetAttackPower" }, key = "ATTACK_AP", labels = { STAT_ATTACK_POWER, ATTACK_POWER, ATTACK_POWER_TOOLTIP } }, true)

        lineCount = lineCount + 1
        AddStatLine((STAT_HIT_CHANCE or L["Hit Chance"]), string.format("%.2f%%", SafeNumber(hit, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine(STAT_HIT_CHANCE or L["Hit Chance"], 1, 1, 1)
            tt:AddLine(string.format(L["HIT_TOOLTIP"], SafeNumber(hit, 0)), 1, 0.82, 0, true)
            HitBreakdown(tt, hitApi, "hit", "melee", true)
        end)

        lineCount = lineCount + 1
        AddStatLine((CRIT_CHANCE or L["Crit Chance"]), string.format("%.2f%%", SafeNumber(crit, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine(CRIT_CHANCE or L["Crit Chance"], 1, 1, 1)
            tt:AddLine(string.format(L["CRIT_TOOLTIP"], crit), 1, 0.82, 0, true)
            HitBreakdown(tt, critApi, "crit", "melee", false)
        end)
    end

    -- 4. FERNKAMPF
    if cfg.ranged ~= false then
        local rangedAP, rPos, rNeg = UnitRangedAttackPower("player")
        local totalRAP = SafeNumber(rangedAP, 0) + SafeNumber(rPos, 0) + SafeNumber(rNeg, 0)
        -- nur mit angelegter Fernkampfwaffe (Platz 18: Bogen, Gewehr, Armbrust, Wurfwaffe, Zauberstab)
        local hasRanged = GetInventoryItemID and GetInventoryItemID("player", 18)
        if hasRanged then
            AddCategoryHeader((STAT_CATEGORY_RANGED or L["Ranged"]))
            lineCount = 0
            local rSpeed, rMin, rMax = UnitRangedDamage("player")
            local rCritApi = SafeNumber(GetRangedCritChance(), 0)
            local rCrit = math.max(rCritApi, (OwnValue("crit", "ranged")))
            local rHitApi = SafeNumber((GetRangedHitModifier and GetRangedHitModifier()) or (GetHitModifier and GetHitModifier()), 0)
            local gR, tR = OwnValue("hit", "ranged")
            local rHit = math.max(rHitApi, gR + tR)

            lineCount = lineCount + 1
            local safeRMin = SafeFloor(rMin, 0)
            local safeRMax = SafeCeil(rMax, 0)
            AddStatLine((DAMAGE or L["Damage"]), string.format("%d - %d", safeRMin, safeRMax), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = { "PaperDollFrame_SetRangedDamage" }, labels = { RANGEDSLOT, RANGED_DAMAGE, DAMAGE } }, true)

            lineCount = lineCount + 1
            AddStatLine((ATTACK_SPEED or L["Attack Speed"]), string.format("%.2f", SafeNumber(rSpeed, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
                tt:AddLine((ATTACK_SPEED or L["Attack Speed"]) .. " (" .. (RANGEDSLOT or L["Ranged"]) .. ")", 1, 1, 1)
                tt:AddLine(L["Time between two weapon swings. Lower is faster."], 1, 0.82, 0, true)
            end,
                { fn = { "PaperDollFrame_SetRangedAttackSpeed" }, labels = { RANGED_ATTACK_SPEED, ATTACK_SPEED } }, true)

            lineCount = lineCount + 1
            AddStatLine((STAT_ATTACK_POWER or L["Attack Power"]), tostring(totalRAP), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = { "PaperDollFrame_SetRangedAttackPower" }, labels = { RANGED_ATTACK_POWER, STAT_ATTACK_POWER } }, true)

            lineCount = lineCount + 1
            AddStatLine((STAT_HIT_CHANCE or L["Hit Chance"]), string.format("%.2f%%", SafeNumber(rHit, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
                tt:AddLine((STAT_HIT_CHANCE or L["Hit Chance"]) .. " (" .. (RANGEDSLOT or L["Ranged"]) .. ")", 1, 1, 1)
                tt:AddLine(string.format(L["HIT_TOOLTIP"], SafeNumber(rHit, 0)), 1, 0.82, 0, true)
                HitBreakdown(tt, rHitApi, "hit", "ranged", true)
            end)

            lineCount = lineCount + 1
            AddStatLine((CRIT_CHANCE or L["Crit Chance"]), string.format("%.2f%%", SafeNumber(rCrit, 0)), lineCount % 2 == 0, nil, nil, nil, function(tt)
                tt:AddLine((CRIT_CHANCE or L["Crit Chance"]) .. " (" .. (RANGEDSLOT or L["Ranged"]) .. ")", 1, 1, 1)
                tt:AddLine(string.format(L["CRIT_TOOLTIP"], SafeNumber(rCrit, 0)), 1, 0.82, 0, true)
                HitBreakdown(tt, rCritApi, "crit", "ranged", false)
            end)
        end
    end

    -- 5. ZAUBER
    if cfg.spell ~= false then
        AddCategoryHeader((STAT_CATEGORY_SPELL or L["Spell"]))
        lineCount = 0

        local healBonus = SafeNumber(GetSpellBonusHealing(), 0)
        -- Zauberkrit: hoechster Wert ueber alle Magieschulen (wie Blizzards Anzeige)
        local spellCrit = 0
        for sid = 2, 7 do spellCrit = math.max(spellCrit, SafeNumber(GetSpellCritChance(sid), 0)) end
        local spellCritApi = spellCrit
        spellCrit = math.max(spellCrit, (OwnValue("crit", "spell")))
        local spellHitApi = SafeNumber(GetSpellHitModifier and GetSpellHitModifier(), 0)
        local gS, tS = OwnValue("hit", "spell")
        local spellHit = math.max(spellHitApi, gS + tS)
        -- Manaregeneration pro Sekunde: ausserhalb / waehrend des Zauberns
        local regenBase, regenCasting = GetManaRegen()
        local manaRegen = SafeNumber(regenBase, 0)
        local manaRegenCast = SafeNumber(regenCasting, 0)

        local spellSchools = {
            { id = 2, key = "Holy", fallback = "Heilig" },
            { id = 3, key = "Fire", fallback = "Feuer" },
            { id = 4, key = "Nature", fallback = "Natur" },
            { id = 5, key = "Frost", fallback = "Frost" },
            { id = 6, key = "Shadow", fallback = "Schatten" },
            { id = 7, key = "Arcane", fallback = "Arkan" },
        }

        for _, school in ipairs(spellSchools) do
            lineCount = lineCount + 1
            local dmg = SafeNumber(GetSpellBonusDamage(school.id), 0)
            local schoolName = _G["SPELL_SCHOOL" .. (SCHOOL_GLOBAL[school.key] or 0) .. "_NAME"] or L[school.key]
            local name = L["%s Damage"]:format(Cap(schoolName))
            AddStatLine(name, tostring(dmg), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = { "PaperDollFrame_SetSpellBonusDamage" }, key = "SPELLPOWER", labels = { STAT_SPELLDAMAGE, BONUS_DAMAGE, SPELL_BONUS } })
        end

        lineCount = lineCount + 1
        AddStatLine((BONUS_HEALING or L["Bonus Healing"]), tostring(healBonus), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine((BONUS_HEALING or L["Bonus Healing"]) .. " " .. healBonus, 1, 1, 1)
            tt:AddLine(string.format(L["HEALING_TOOLTIP"], healBonus), 1, 0.82, 0, true)
        end,
            { fn = { "PaperDollFrame_SetSpellBonusHealing" }, labels = { STAT_SPELLHEALING, BONUS_HEALING } })

        lineCount = lineCount + 1
        AddStatLine((SPELL_CRIT_CHANCE or L["Spell Crit"]), string.format("%.2f%%", spellCrit), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine(SPELL_CRIT_CHANCE or L["Spell Crit"], 1, 1, 1)
            for sid = 2, 7 do
                local key = ({ "Holy", "Fire", "Nature", "Frost", "Shadow", "Arcane" })[sid - 1]
                local nm = Cap(_G["SPELL_SCHOOL" .. (SCHOOL_GLOBAL[key] or 0) .. "_NAME"] or L[key])
                tt:AddDoubleLine(nm, string.format("%.2f%%", SafeNumber(GetSpellCritChance(sid), 0)), 1, 0.82, 0, 1, 1, 1)
            end
            HitBreakdown(tt, spellCritApi, "crit", "spell", false)
        end)

        lineCount = lineCount + 1
        AddStatLine(L["Spell Hit"], string.format("%.2f%%", spellHit), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine(L["Spell Hit"], 1, 1, 1)
            tt:AddLine(string.format(L["SPELLHIT_TOOLTIP"], spellHit), 1, 0.82, 0, true)
            HitBreakdown(tt, spellHitApi, "hit", "spell", true)
        end)

        if UnitPowerType("player") == 0 or manaRegen > 0 then
            lineCount = lineCount + 1
            -- MP5 ausserhalb / waehrend des Zauberns (5-Sekunden-Regel)
            AddStatLine(L["Mana Regen (MP5)"], string.format("%.0f |cff888888/ %.0f|r", manaRegen * 5, manaRegenCast * 5), lineCount % 2 == 0, nil, nil, nil, function(tt)
                tt:AddLine(L["Mana Regen (MP5)"], 1, 1, 1)
                tt:AddDoubleLine(L["Not casting"], string.format(L["%d mana per 5 sec"], math.floor(manaRegen * 5 + 0.5)), 1, 0.82, 0, 1, 1, 1)
                tt:AddDoubleLine(L["While casting"], string.format(L["%d mana per 5 sec"], math.floor(manaRegenCast * 5 + 0.5)), 1, 0.82, 0, 1, 1, 1)
                tt:AddLine(L["Spirit-based regeneration pauses for 5 seconds after you spend mana."], 1, 0.82, 0, true)
            end,
                { fn = { "PaperDollFrame_SetManaRegen" }, labels = { MANA_REGEN, MANA_REGEN_ABBR } })
        end
    end

    -- 6. VERTEIDIGUNG
    if cfg.defense ~= false then
        AddCategoryHeader((STAT_CATEGORY_DEFENSE or L["Defense"]))
        lineCount = 0

        local _, armor = UnitArmor("player")
        local sArmor = SafeNumber(armor, 0)
        local armorReduction = ArmorReduction(sArmor, playerLevel)
        local armorStr = string.format("%d |cff00ff00(%.2f%%)|r", sArmor, armorReduction)

        local def, posDef = 0, 0
        if UnitDefense then
            local b, p = UnitDefense("player")
            def, posDef = b or 0, p or 0
        else
            def = playerLevel * 5
        end
        local totalDef = SafeNumber(def, 0) + SafeNumber(posDef, 0)
        local extraDef = math.max(0, totalDef - (playerLevel * 5))

        local dodge = SafeNumber(GetDodgeChance(), 0)
        local parry = SafeNumber(GetParryChance(), 0)
        local block = SafeNumber(GetBlockChance(), 0)
        -- Verfehlen gegen einen Gegner der eigenen Stufe: 5% + 0,04% je Verteidigungspunkt ueber Stufe*5
        local missChance = math.max(0, 5 + (totalDef - playerLevel * 5) * 0.04)
        local totalAvoidance = missChance + dodge + parry + block

        lineCount = lineCount + 1
        AddStatLine((ARMOR or L["Armor"]), armorStr, lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = { "PaperDollFrame_SetArmor" }, key = "ARMOR", labels = { ARMOR, STAT_ARMOR } })

        lineCount = lineCount + 1
        AddStatLine((DEFENSE or L["Defense"]), tostring(totalDef), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = { "PaperDollFrame_SetDefense" }, key = "DEFENSE", labels = { DEFENSE, STAT_DEFENSE } })

        lineCount = lineCount + 1
        AddStatLine((DODGE or L["Dodge"]), string.format("%.2f%%", dodge), lineCount % 2 == 0, nil, nil, nil, nil,
            { fn = { "PaperDollFrame_SetDodge" }, key = "DODGE", labels = { STAT_DODGE, DODGE } })

        if parry > 0 then
            lineCount = lineCount + 1
            AddStatLine((PARRY or L["Parry"]), string.format("%.2f%%", parry), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = { "PaperDollFrame_SetParry" }, key = "PARRY", labels = { STAT_PARRY, PARRY } })
        end

        if block > 0 then
            lineCount = lineCount + 1
            AddStatLine((BLOCK or L["Block"]), string.format("%.2f%%", block), lineCount % 2 == 0, nil, nil, nil, nil,
                { fn = { "PaperDollFrame_SetBlock" }, key = "BLOCK", labels = { STAT_BLOCK, BLOCK } })
        end

        lineCount = lineCount + 1
        AddStatLine(L["Total Avoidance"], string.format("%.2f%%", totalAvoidance), lineCount % 2 == 0, nil, nil, nil, function(tt)
            tt:AddLine(L["Total Avoidance"], 1, 1, 1)
            tt:AddDoubleLine(L["Miss (same level)"], string.format("%.2f%%", missChance), 1, 0.82, 0, 1, 1, 1)
            tt:AddDoubleLine((DODGE or L["Dodge"]), string.format("%.2f%%", dodge), 1, 0.82, 0, 1, 1, 1)
            if parry > 0 then tt:AddDoubleLine((PARRY or L["Parry"]), string.format("%.2f%%", parry), 1, 0.82, 0, 1, 1, 1) end
            if block > 0 then tt:AddDoubleLine((BLOCK or L["Block"]), string.format("%.2f%%", block), 1, 0.82, 0, 1, 1, 1) end
        end)
    end

    -- 7. RESISTENZEN
    if cfg.resistances ~= false then
        AddCategoryHeader((STAT_CATEGORY_RESISTANCE or L["Resistance"]))
        lineCount = 0

        local resSchools = {
            { id = 2, key = "Fire", fallback = "Feuer" },
            { id = 3, key = "Nature", fallback = "Natur" },
            { id = 4, key = "Frost", fallback = "Frost" },
            { id = 5, key = "Shadow", fallback = "Schatten" },
            { id = 6, key = "Arcane", fallback = "Arkan" },
            { id = 1, key = "Holy", fallback = "Heilig" },
        }

        for _, school in ipairs(resSchools) do
            lineCount = lineCount + 1
            local _, total, bonus, minus = UnitResistance("player", school.id)
            local sTotal = SafeNumber(total, 0)
            local sBonus = SafeNumber(bonus, 0)
            local sMinus = SafeNumber(minus, 0)

            local valStr = tostring(sTotal)
            if sBonus > 0 then valStr = valStr .. " |cff00ff00(+" .. sBonus .. ")|r" end
            if sMinus < 0 then valStr = valStr .. " |cffff0000(" .. sMinus .. ")|r" end
            
            local resName = Cap(_G["SPELL_SCHOOL" .. (SCHOOL_GLOBAL[school.key] or 0) .. "_NAME"] or L[school.key])
            local resFrame
            for fi = 1, 7 do
                local f = _G["MagicResFrame" .. fi]
                if f and f.GetID and f:GetID() == school.id then resFrame = f break end
            end
            local tip = nil
            if resFrame then
                tip = function(tt)
                    if resFrame.tooltip then
                        tt:SetText(resFrame.tooltip, 1, 1, 1)
                        if resFrame.tooltipSubtext then tt:AddLine(resFrame.tooltipSubtext, 1, 0.82, 0, true) end
                    else
                        tt:AddLine(resName, 1, 1, 1)
                    end
                end
            end
            AddStatLine(resName, valStr, lineCount % 2 == 0, nil, nil, nil, tip,
                { fn = {}, resLabel = resName, labels = { _G["RESISTANCE" .. school.id .. "_NAME"] } })
        end
    end
end

-- Begleiter-Werte (Jaeger/Hexenmeister) fuer das A-UI-Stats-Panel
AUI.PetViewActive = PetViewActive

local function UpdatePetStats()
    if not UnitExists("pet") then
        AddCategoryHeader(PET or L["Pet"])
        AddStatLine(L["No pet active"], "", false)
        return
    end
    local function num(v) if IsSecretValue(v) then return nil end return SafeNumber(v, 0) end
    local function fmt(v) return v and (BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v)) or "?" end
    local n = 0
    local function line(label, value, r, g, b) n = n + 1; AddStatLine(label, value, n % 2 == 0, r, g, b) end

    -- Allgemein
    AddCategoryHeader(L["General"]); n = 0
    line(L["Health"], fmt(num(UnitHealthMax("pet"))))
    local pType, pToken = UnitPowerType("pet")
    local pMax = num(UnitPowerMax("pet", pType))
    if pMax and pMax > 0 then line(_G[pToken or ""] or L["Power"], fmt(pMax)) end
    if GetPetHappiness then
        local happy, dmgPct = GetPetHappiness()
        if happy then
            local colors = { { 1, 0.2, 0.2 }, { 1, 0.82, 0 }, { 0.2, 1, 0.2 } }
            local c = colors[happy] or { 1, 1, 1 }
            local label = _G["PET_HAPPINESS" .. happy] or tostring(happy)
            line(L["Happiness"], label .. (dmgPct and string.format(" (%d%%)", dmgPct) or ""), c[1], c[2], c[3])
        end
    end
    if GetPetLoyalty then
        local loyalty = GetPetLoyalty()
        if loyalty and loyalty ~= "" then line(L["Loyalty"], loyalty) end
    end
    if GetPetTrainingPoints then
        local total, spent = GetPetTrainingPoints()
        if total then line(L["Training points"], tostring((total or 0) - (spent or 0)) .. " / " .. tostring(total or 0)) end
    end
    if GetPetExperience then
        local cur, max = GetPetExperience()
        if max and max > 0 then line(L["Experience"], string.format("%s / %s (%.0f%%)", fmt(cur), fmt(max), (cur or 0) / max * 100)) end
    end

    -- Attribute
    AddCategoryHeader(L["Attributes"]); n = 0
    local statNames = { SPELL_STAT1_NAME, SPELL_STAT2_NAME, SPELL_STAT3_NAME, SPELL_STAT4_NAME, SPELL_STAT5_NAME }
    for i = 1, 5 do
        local _, eff, pos, neg = UnitStat("pet", i)
        eff, pos, neg = num(eff), num(pos) or 0, num(neg) or 0
        local bonus = (pos or 0) + (neg or 0)
        local value = fmt(eff)
        if eff and bonus ~= 0 then value = value .. (bonus > 0 and string.format(" |cff00ff00(+%d)|r", bonus) or string.format(" |cffff4040(%d)|r", bonus)) end
        line(statNames[i] or ("Stat " .. i), value)
    end

    -- Nahkampf
    AddCategoryHeader(L["Melee"]); n = 0
    local minD, maxD = UnitDamage("pet")
    minD, maxD = num(minD), num(maxD)
    if minD and maxD then line(L["Damage"], string.format("%d - %d", minD, maxD)) end
    local speed = num(UnitAttackSpeed("pet"))
    if speed then line(L["Attack Speed"], string.format("%.2f", speed)) end
    local base, posAP, negAP = UnitAttackPower("pet")
    base, posAP, negAP = num(base), num(posAP) or 0, num(negAP) or 0
    if base then line(L["Attack Power"], fmt(base + (posAP or 0) + (negAP or 0))) end

    -- Verteidigung
    AddCategoryHeader(L["Defense"]); n = 0
    local _, armor = UnitArmor("pet")
    line(L["Armor"], fmt(num(armor)))

    -- Widerstaende
    AddCategoryHeader(L["Resistances"]); n = 0
    local schools = { [2] = L["Fire"], [3] = L["Nature"], [4] = L["Frost"], [5] = L["Shadow"], [6] = L["Arcane"] }
    for i = 2, 6 do
        local _, total = UnitResistance("pet", i)
        line(schools[i], fmt(num(total)))
    end
end

-- Werte auch bei geschlossenem Fenster merken (ausserhalb des Kampfs), damit ein im Kampf geoeffnetes
-- Fenster sofort etwas Sinnvolles zeigt
function AUI:CacheCharacterStats()
    if not E.db.AUI.characterStats.enable or InCombatLockdown() or StatsAreSecret() then return end
    if _G.CharacterFrame and _G.CharacterFrame:IsShown() then return end
    if PetViewActive() then return end
    ResetRows()
    statsRecording = {}
    local ok = pcall(UpdateClassicStats)
    if ok and #statsRecording > 0 then lastStatRows = statsRecording end
    statsRecording = nil
    ResetRows()
end

do
    local cacheFrame, pending = CreateFrame("Frame"), false
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "UNIT_STATS", "PLAYER_REGEN_ENABLED" }) do
        pcall(cacheFrame.RegisterEvent, cacheFrame, e)
    end
    cacheFrame:SetScript("OnEvent", function(_, ev, unit)
        if ev == "UNIT_STATS" and unit ~= "player" then return end
        if pending then return end
        pending = true
        C_Timer.After(ev == "PLAYER_ENTERING_WORLD" and 3 or 1, function()
            pending = false
            AUI:CacheCharacterStats()
        end)
    end)
end

function AUI:UpdateCharacterStats()
    if not E.db.AUI.characterStats.enable or not (_G.CharacterFrame and _G.CharacterFrame:IsShown()) then return end
    ResetRows()

    -- Begleiter-Reiter: Werte des Begleiters statt der eigenen
    if PetViewActive() then
        UpdatePetStats()
    elseif StatsAreSecret() and lastStatRows then
        -- Kampf: Werte geheim - die zuletzt gueltige Anzeige wieder aufbauen
        AddCategoryHeader(L["In combat - last known values"])
        for _, e in ipairs(lastStatRows) do
            if e.header then AddCategoryHeader(unpack(e.a, 1, 1))
            else AddStatLine(unpack(e.a, 1, 9)) end
        end
        UpdateClassicStats()   -- plant die Aktualisierung nach dem Kampf ein
    else
        statsRecording = {}
        UpdateClassicStats()
        if not StatsAreSecret() and #statsRecording > 0 then lastStatRows = statsRecording end
        statsRecording = nil
    end

    local yOffset = 0
    for i = 1, rowIndex do
        local r = rows[i]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, yOffset)
        yOffset = yOffset - (r:GetHeight() + 1)
    end
    scrollChild:SetHeight(math.abs(yOffset) + 25)

    AUI:UpdateItemOverlays()
end

-- =====================================================================
-- 6. BLIZZARD STATS HIDING
-- =====================================================================
local function HideDropDownCompletely(ddFrame)
    if not ddFrame then return end
    ddFrame:Hide()
    ddFrame:SetAlpha(0)
    ddFrame:EnableMouse(false)

    local name = ddFrame:GetName()
    if name then
        local left = _G[name .. "Left"]
        local mid = _G[name .. "Middle"]
        local right = _G[name .. "Right"]
        local btn = _G[name .. "Button"]
        local txt = _G[name .. "Text"]
        if left then left:SetAlpha(0) end
        if mid then mid:SetAlpha(0) end
        if right then right:SetAlpha(0) end
        if btn then btn:Hide(); btn:EnableMouse(false) end
        if txt then txt:SetText("") end
    end
end

local function ShowDropDownCompletely(ddFrame)
    if not ddFrame then return end
    ddFrame:SetAlpha(1)
    ddFrame:EnableMouse(true)
    ddFrame:Show()

    local name = ddFrame:GetName()
    if name then
        local left = _G[name .. "Left"]
        local mid = _G[name .. "Middle"]
        local right = _G[name .. "Right"]
        local btn = _G[name .. "Button"]
        if left then left:SetAlpha(1) end
        if mid then mid:SetAlpha(1) end
        if right then right:SetAlpha(1) end
        if btn then btn:Show(); btn:EnableMouse(true) end
    end
end

local function ApplyBlizzardStatsVisibility()
    local hide = E.db.AUI.characterStats.hideBlizzardStats

    local dropDowns = {
        _G.PlayerStatFrameLeftDropDown,
        _G.PlayerStatFrameRightDropDown,
        _G.PlayerStatDropdown1,
        _G.PlayerStatDropdown2,
        _G.CharacterAttributesFrame and _G.CharacterAttributesFrame.PlayerStatFrameLeftDropDown,
        _G.CharacterAttributesFrame and _G.CharacterAttributesFrame.PlayerStatFrameRightDropDown,
    }

    if _G.CharacterFrame then
        table.insert(dropDowns, _G.CharacterFrame.LeftDropDown)
        table.insert(dropDowns, _G.CharacterFrame.RightDropDown)
    end
    if _G.PaperDollFrame then
        table.insert(dropDowns, _G.PaperDollFrame.LeftDropDown)
        table.insert(dropDowns, _G.PaperDollFrame.RightDropDown)
    end

    for _, dd in ipairs(dropDowns) do
        if hide then
            HideDropDownCompletely(dd)
        else
            ShowDropDownCompletely(dd)
        end
    end

    for i = 1, 12 do
        local leftStat = _G["PlayerStatFrameLeft" .. i]
        local rightStat = _G["PlayerStatFrameRight" .. i]
        local dropStat = _G["PlayerStatDropdown" .. i]

        if hide then
            if leftStat then leftStat:Hide(); leftStat:SetAlpha(0) end
            if rightStat then rightStat:Hide(); rightStat:SetAlpha(0) end
            if dropStat then HideDropDownCompletely(dropStat) end
        else
            if leftStat then leftStat:SetAlpha(1); leftStat:Show() end
            if rightStat then rightStat:SetAlpha(1); rightStat:Show() end
            if dropStat then ShowDropDownCompletely(dropStat) end
        end
    end

    if _G.CharacterAttributesFrame then
        if hide then
            _G.CharacterAttributesFrame:Hide()
            _G.CharacterAttributesFrame:SetAlpha(0)
        else
            _G.CharacterAttributesFrame:SetAlpha(1)
            _G.CharacterAttributesFrame:Show()
        end
    end

    if _G.CharacterModelFrame and _G.PaperDollFrame then
        _G.CharacterModelFrame:ClearAllPoints()
        if hide then
            _G.CharacterModelFrame:SetPoint("TOPLEFT", _G.PaperDollFrame, "TOPLEFT", 60, -55)
            _G.CharacterModelFrame:SetPoint("BOTTOMRIGHT", _G.PaperDollFrame, "BOTTOMRIGHT", -60, 30)
        else
            _G.CharacterModelFrame:SetPoint("TOPLEFT", _G.PaperDollFrame, "TOPLEFT", 65, -70)
            _G.CharacterModelFrame:SetPoint("BOTTOMRIGHT", _G.PaperDollFrame, "BOTTOMRIGHT", -65, 115)
        end
    end
end

-- =====================================================================
-- =====================================================================
-- 7. HORIZONTALE ANORDNUNG & ELVUI-RAHMEN FÜR CAMELOT-MODETABS
-- =====================================================================
local function GetStatsBorderColor()
    local src = StatsFrame
    if src and src.backdrop and src.backdrop.GetBackdropBorderColor then
        local r, g, b, a = src.backdrop:GetBackdropBorderColor()
        if r and (r > 0 or g > 0 or b > 0) then return r, g, b, a end
    end
    if src and src.GetBackdropBorderColor then
        local r, g, b, a = src:GetBackdropBorderColor()
        if r and (r > 0 or g > 0 or b > 0) then return r, g, b, a end
    end
    local cf = _G.CharacterFrame
    if cf and cf.backdrop and cf.backdrop.GetBackdropBorderColor then
        local r, g, b, a = cf.backdrop:GetBackdropBorderColor()
        if r and (r > 0 or g > 0 or b > 0) then return r, g, b, a end
    end
    if cf and cf.GetBackdropBorderColor then
        local r, g, b, a = cf:GetBackdropBorderColor()
        if r and (r > 0 or g > 0 or b > 0) then return r, g, b, a end
    end
    if E and E.media and E.media.bordercolor then
        return unpack(E.media.bordercolor)
    end
    return 1, 0.4, 0.7, 1 -- Fallback
end

local function InheritStatsFrameStyle(targetFrame)
    if not targetFrame then return end
    pcall(function()
        targetFrame:SetTemplate("Transparent")
        local r, g, b, a = GetStatsBorderColor()
        if r then
            if targetFrame.SetBackdropBorderColor then
                targetFrame:SetBackdropBorderColor(r, g, b, a or 1)
            end
            if targetFrame.backdrop and targetFrame.backdrop.SetBackdropBorderColor then
                targetFrame.backdrop:SetBackdropBorderColor(r, g, b, a or 1)
            end
            if targetFrame.iborder and targetFrame.iborder.SetVertexColor then
                targetFrame.iborder:SetVertexColor(r, g, b, a or 1)
            end
            if targetFrame.oborder and targetFrame.oborder.SetVertexColor then
                targetFrame.oborder:SetVertexColor(r, g, b, a or 1)
            end
        end
    end)
end

local TabsBar = CreateFrame("Frame", "AUI_CamelotTabsBar", StatsFrame, "BackdropTemplate")
TabsBar:SetTemplate("Transparent")
TabsBar:Hide()

local function UpdateCharacterTabsLayout()
    if not _G.CharacterFrame or not _G.CharacterFrame:IsShown() then 
        if TabsBar then TabsBar:Hide() end
        return 
    end

    local tabs = {}
    for i = 1, 8 do
        local tab = _G["CharacterFrameModeTab" .. i]
                 or (_G.CharacterFrame and _G.CharacterFrame["ModeTab" .. i])
                 or (_G.CharacterFrame and _G.CharacterFrame.ModeTabs and _G.CharacterFrame.ModeTabs[i])
        if tab then
            table.insert(tabs, tab)
        end
    end

    if #tabs == 0 and _G.CharacterFrame and _G.CharacterFrame.modeTabs then
        for _, tab in ipairs(_G.CharacterFrame.modeTabs) do
            table.insert(tabs, tab)
        end
    end

    local visibleTabs = {}
    for _, tab in ipairs(tabs) do
        if tab and tab.IsShown and tab:IsShown() then
            table.insert(visibleTabs, tab)
        end
    end

    if #visibleTabs == 0 and #tabs > 0 then
        for _, tab in ipairs(tabs) do
            table.insert(visibleTabs, tab)
        end
    end

    if #visibleTabs == 0 then
        TabsBar:Hide()
        return
    end

    -- Exakt mittig über StatsFrame ausrichten
    local spacing = 3
    local tabWidth = visibleTabs[1]:GetWidth() or 28
    if tabWidth <= 0 then tabWidth = 28 end

    local totalTabsWidth = (#visibleTabs * tabWidth) + ((#visibleTabs - 1) * spacing)
    local startX = math.max(2, math.floor((StatsFrame:GetWidth() - totalTabsWidth) / 2))

    local prevTab = nil
    for _, tab in ipairs(visibleTabs) do
        tab:ClearAllPoints()
        if not prevTab then
            tab:SetPoint("TOPLEFT", StatsFrame, "TOPLEFT", startX, -8)
        else
            tab:SetPoint("LEFT", prevTab, "RIGHT", spacing, 0)
        end
        tab:SetFrameStrata(StatsFrame:GetFrameStrata())
        tab:SetFrameLevel(StatsFrame:GetFrameLevel() + 10)
        prevTab = tab
    end

    -- TabsBar schmiegt sich exakt und schlank (mit nur 3px Rand) um die Tabs
    TabsBar:SetFrameStrata(StatsFrame:GetFrameStrata())
    TabsBar:SetFrameLevel(StatsFrame:GetFrameLevel() + 1)
    TabsBar:ClearAllPoints()
    TabsBar:SetPoint("TOPLEFT", visibleTabs[1], "TOPLEFT", -3, 3)
    TabsBar:SetPoint("BOTTOMRIGHT", visibleTabs[#visibleTabs], "BOTTOMRIGHT", 3, -3)
    InheritStatsFrameStyle(TabsBar)
    TabsBar:Show()

    -- Auch für CharacterAttributesFrame den pinken ElvUI-Rahmen & Hintergrund übernehmen
    if _G.CharacterAttributesFrame and not E.db.AUI.characterStats.hideBlizzardStats then
        InheritStatsFrameStyle(_G.CharacterAttributesFrame)
    end
end

-- 8. ANDOCK-LOGIK & EVENT-WATCHER
-- =====================================================================
function AUI:InitStatsModule()
    local function AnchorStatsFrame()
        if _G.CharacterFrame and _G.CharacterFrame:IsShown() then SyncPanel() end
    end

    if _G.PaperDollFrame_UpdateStats then
        hooksecurefunc("PaperDollFrame_UpdateStats", function()
            if E.db.AUI.characterStats.hideBlizzardStats then
                ApplyBlizzardStatsVisibility()
            end
        end)
    end

    if _G.PaperDollFrame then
        _G.PaperDollFrame:HookScript("OnShow", function()
            ApplyBlizzardStatsVisibility()
            if E.db.AUI.characterStats.enable then
                AnchorStatsFrame()
                StatsFrame:Show()
                UpdateCharacterTabsLayout()
                C_Timer.After(0, function()
                    if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                        AUI:UpdateCharacterStats()
                    end
                end)
            else
                StatsFrame:Hide()
            end
            AUI:UpdateItemOverlays()
        end)
    end

    if _G.CharacterFrame then
        _G.CharacterFrame:HookScript("OnShow", function()
            ApplyBlizzardStatsVisibility()
            if E.db.AUI.characterStats.enable then
                AnchorStatsFrame()
                StatsFrame:Show()
                UpdateCharacterTabsLayout()
                C_Timer.After(0, function()
                    if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                        AUI:UpdateCharacterStats()
                        UpdateCharacterTabsLayout()
                    end
                end)
            else
                StatsFrame:Hide()
            end
            AUI:UpdateItemOverlays()
        end)

        if _G.CharacterFrame_UpdateTabs then
            hooksecurefunc("CharacterFrame_UpdateTabs", UpdateCharacterTabsLayout)
        end
        if _G.CharacterFrame_UpdateModeTabs then
            hooksecurefunc("CharacterFrame_UpdateModeTabs", UpdateCharacterTabsLayout)
        end
        if _G.PetTab_Update then
            hooksecurefunc("PetTab_Update", UpdateCharacterTabsLayout)
        end

        _G.CharacterFrame:HookScript("OnHide", function()
            StatsFrame:Hide()
            if TabsBar then TabsBar:Hide() end
        end)
    end

    local statWatcher = CreateFrame("Frame")
    statWatcher:RegisterEvent("UNIT_INVENTORY_CHANGED")
    statWatcher:RegisterEvent("UNIT_STATS")
    statWatcher:RegisterEvent("UNIT_DAMAGE")
    statWatcher:RegisterEvent("UNIT_RESISTANCES")
    statWatcher:RegisterEvent("UNIT_ATTACK_SPEED")
    statWatcher:RegisterEvent("UNIT_ATTACK_POWER")
    statWatcher:RegisterEvent("PLAYER_DAMAGE_DONE_MODS")
    statWatcher:RegisterEvent("UPDATE_INVENTORY_DURABILITY")

    statWatcher:SetScript("OnEvent", function(_, _, unit)
        if unit == "player" or not unit then
            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                C_Timer.After(0, function()
                    if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                        if StatsFrame:IsShown() then
                            AUI:UpdateCharacterStats()
                        end
                        AUI:UpdateItemOverlays()
                    end
                end)
            end
        end
    end)
end

-- =====================================================================
-- 9. MENÜ
-- =====================================================================
local function InsertStatsOptions()
    if not E.Options.args.AUI or not E.Options.args.AUI.args then return end

    local categoryArgs = {
        general = {
            order = 1,
            type = "toggle",
            name = L["Show General"],
        },
        attributes = {
            order = 2,
            type = "toggle",
            name = L["Show Attributes"],
        },
        melee = {
            order = 3,
            type = "toggle",
            name = L["Show Melee"],
        },
        ranged = {
            order = 4,
            type = "toggle",
            name = L["Show Ranged"],
        },
        spell = {
            order = 5,
            type = "toggle",
            name = L["Show Spell"],
        },
        defense = {
            order = 6,
            type = "toggle",
            name = L["Show Defense"],
        },
        resistances = {
            order = 7,
            type = "toggle",
            name = L["Show Resistances"],
        },
    }

    E.Options.args.AUI.args.characterStats = {
        type = "group",
        name = L["Character-Stats Panel"],
        order = 7,
        get = function(info) return E.db.AUI.characterStats[info[#info]] end,
        set = function(info, value)
            E.db.AUI.characterStats[info[#info]] = value
            local charShown = _G.CharacterFrame and _G.CharacterFrame:IsShown()
            
            if not E.db.AUI.characterStats.enable then 
                StatsFrame:Hide() 
            elseif charShown then 
                AUI:UpdateCharacterStats()
                StatsFrame:Show() 
            end
            
            if charShown then
                ApplyBlizzardStatsVisibility()
                AUI:UpdateItemOverlays()
            end
        end,
        args = {
            header = {
                order = 1,
                type = "header",
                name = "|cff00ffd2" .. (L["Character-Stats Panel"]) .. "|r",
            },
            desc = {
                order = 2,
                type = "description",
                name = (L["Displays a seamless ElvUI overview for all stats next to the character frame."]) .. "\n",
                fontSize = "medium",
            },
            enable = {
                order = 3,
                type = "toggle",
                name = L["Enable"],
                width = "full",
            },
            hideBlizzardStats = {
                order = 4,
                type = "toggle",
                name = L["Hide Blizzard Stats"],
                desc = L["Hides the default Classic character stat dropdowns and stat text lines."],
                width = "full",
            },
                        fontsGroup = {
                order = 5,
                type = "group",
                guiInline = true,
                name = L["Font Sizes"],
                args = {
                    statText = {
                        order = 1,
                        type = "range",
                        name = L["Stat Text"],
                        min = 8, max = 20, step = 1,
                        get = function(info) return E.db.AUI.characterStats.fontSizes.statText end,
                        set = function(info, value)
                            E.db.AUI.characterStats.fontSizes.statText = value
                            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                                AUI:UpdateCharacterStats()
                            end
                        end,
                    },
                    enchantText = {
                        order = 2,
                        type = "range",
                        name = L["Enchant / Missing"],
                        min = 8, max = 16, step = 1,
                        get = function(info) return E.db.AUI.characterStats.fontSizes.enchantText end,
                        set = function(info, value)
                            E.db.AUI.characterStats.fontSizes.enchantText = value
                            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                                AUI:UpdateItemOverlays()
                            end
                        end,
                    },
                    itemLevelText = {
                        order = 3,
                        type = "range",
                        name = L["Item Level"],
                        min = 8, max = 24, step = 1,
                        get = function(info) return E.db.AUI.characterStats.fontSizes.itemLevelText end,
                        set = function(info, value)
                            E.db.AUI.characterStats.fontSizes.itemLevelText = value
                            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                                AUI:UpdateItemOverlays()
                            end
                        end,
                    },
                    durabilityText = {
                        order = 4,
                        type = "range",
                        name = L["Durability"],
                        min = 8, max = 16, step = 1,
                        get = function(info) return E.db.AUI.characterStats.fontSizes.durabilityText end,
                        set = function(info, value)
                            E.db.AUI.characterStats.fontSizes.durabilityText = value
                            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                                AUI:UpdateItemOverlays()
                            end
                        end,
                    },
                    repairCostText = {
                        order = 5,
                        type = "range",
                        name = L["Repair Cost"],
                        min = 8, max = 16, step = 1,
                        get = function(info) return E.db.AUI.characterStats.fontSizes.repairCostText end,
                        set = function(info, value)
                            E.db.AUI.characterStats.fontSizes.repairCostText = value
                            if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                                AUI:UpdateItemOverlays()
                            end
                        end,
                    },
                }
            },
            overlaysGroup = {
                order = 6,
                type = "group",
                guiInline = true,
                name = L["Equipment Overlays"],
                args = {
                    showItemLevel = {
                        order = 1,
                        type = "toggle",
                        name = L["Item Level on Equipment"],
                        desc = L["Displays the item level of each equipment slot in quality color."],
                        width = "full",
                    },
                    armory = {
                        order = 0.1,
                        type = "toggle",
                        name = L["Armory view"],
                        desc = L["Large model in the middle, equipment slots at the edges with item name and enchant next to them. Titles and equipment manager stay available through the tabs."],
                        width = "full",
                        set = function(_, v) E.db.AUI.characterStats.armory = v; AUI:ApplyArmoryLayout() end,
                    },
                    smoothSwitch = {
                        order = 0.15,
                        type = "toggle",
                        name = L["Smooth transition when switching views"],
                        desc = L["The character window contracts and rolls out again when it changes between the wide armory view and the narrow view (titles, equipment manager, pet)."],
                        width = "full",
                        disabled = function() return not E.db.AUI.characterStats.armory end,
                    },
                    showItemNames = {
                        order = 0.2,
                        type = "toggle",
                        name = L["Item names (armory view)"],
                        width = "full",
                        disabled = function() return not E.db.AUI.characterStats.armory end,
                        set = function(_, v) E.db.AUI.characterStats.showItemNames = v; AUI:UpdateItemOverlays() end,
                    },
                    itemNameSmoke = {
                        order = 0.25,
                        type = "toggle",
                        name = L["Light smoke background in item quality color"],
                        width = "full",
                        disabled = function() return not (E.db.AUI.characterStats.armory and E.db.AUI.characterStats.showItemNames) end,
                        set = function(_, v) E.db.AUI.characterStats.itemNameSmoke = v; AUI:UpdateItemOverlays() end,
                    },
                    showAvgItemLevel = {
                        order = 0.3,
                        type = "toggle",
                        name = L["Average equipped item level"],
                        width = "full",
                        set = function(_, v) E.db.AUI.characterStats.showAvgItemLevel = v; AUI:UpdateItemOverlays() end,
                    },
                    showDurability = {
                        order = 2,
                        type = "toggle",
                        name = L["Durability on Equipment"],
                        desc = L["Displays durability percentage on equipment icons with dynamic color."],
                        width = "full",
                    },
                    showRepairCost = {
                        order = 3,
                        type = "toggle",
                        name = L["Repair Cost on Equipment"],
                        desc = L["Displays repair costs on equipment icons."],
                        width = "full",
                    },
                    showEnchants = {
                        order = 4,
                        type = "toggle",
                        name = L["Show Enchants on Equipment"],
                        desc = L["Displays the applied enchant name next to enchanted items."],
                        width = "full",
                    },
                    showMissingEnchants = {
                        order = 5,
                        type = "toggle",
                        name = L["Missing Enchant Warning"],
                        desc = L["Displays a warning text next to items missing an enchant."],
                        width = "full",
                    },
                    missingEnchantGlow = {
                        order = 6,
                        type = "toggle",
                        name = L["Missing Enchant Border"],
                        desc = L["Colors the equipment slot border red if the item lacks an enchant."],
                        width = "full",
                    },
                }
            },
            categoriesGroup = {
                order = 7,
                type = "group",
                guiInline = true,
                name = L["Categories"],
                disabled = function() return not E.db.AUI.characterStats.enable end,
                get = function(info) 
                    local cat = info[#info]
                    if E.db.AUI.characterStats.categories[cat] == nil then return true end
                    return E.db.AUI.characterStats.categories[cat] 
                end,
                set = function(info, value)
                    local cat = info[#info]
                    E.db.AUI.characterStats.categories[cat] = value
                    if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
                        AUI:UpdateCharacterStats()
                    end
                end,
                args = categoryArgs,
            }
        },
    }
end

-- =====================================================================
-- 10. INITIALISIERUNG
-- =====================================================================
hooksecurefunc(AUI, "Initialize", function()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.characterStats = E.db.AUI.characterStats or {
        enable = true,
        hideBlizzardStats = true,
        showItemLevel = true,
        showDurability = true,
        showRepairCost = true,
        showEnchants = true,
        showMissingEnchants = true,
        missingEnchantGlow = true,
        armory = true,
        showItemNames = true,
        itemNameSmoke = true,
        showAvgItemLevel = true,
        fontSizes = {
            statText = 11,
            enchantText = 10,
            itemLevelText = 14,
            durabilityText = 10,
            repairCostText = 9,
        },
        categories = {
            general = true,
            attributes = true,
            melee = true,
            ranged = true,
            spell = true,
            defense = true,
            resistances = true,
        }
    }
    AUI:InitStatsModule()
end)

hooksecurefunc(AUI, "InsertOptions", InsertStatsOptions)

-- fuer andere Module (z. B. Alts-Armory)
AUI.GetSlotEnchant = GetSlotEnchant
