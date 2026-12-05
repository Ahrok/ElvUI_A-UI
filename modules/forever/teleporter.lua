local E, L, V, P, G = unpack(ElvUI)
-- Kompatibilitaet: neuere Clients (Forever, Retail) haben die Gegenstands-Funktionen nur noch in C_Item
local GetItemInfo        = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemCount       = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemSpell       = (C_Item and C_Item.GetItemSpell) or GetItemSpell
local AUI = E:GetModule('A-UI')

-- =====================================================================
-- 1. DATENBANK (Forever / Classic Era)
-- =====================================================================
local TeleportList = {
    {
        name = L["Hearthstones"],
        icon = "Interface\\Icons\\INV_Misc_Rune_01",
        items = {
            { id = 6948, type = "item" },    -- Ruhestein
        }
    },
    {
        name = L["Engineering"],
        icon = "Interface\\Icons\\Trade_Engineering",
        items = {
            { id = 18986, type = "item" },   -- Dimensionszerfetzer: Ewige Warte
            { id = 18984, type = "item" },   -- Ultrasicherer Transporter: Gadgetzan
            { id = 22589, type = "item" },   -- Atiesh, Hohestab des Wächters
            { id = 22630, type = "item" },   -- Atiesh (Druide)
            { id = 22631, type = "item" },   -- Atiesh (Priester)
            { id = 22632, type = "item" },   -- Atiesh (Hexenmeister)
        }
    },
    {
        name = L["Druid"],
        icon = "Interface\\Icons\\ClassIcon_Druid",
        class = "DRUID",
        items = {
            { id = 18960, type = "spell" },  -- Teleportation: Mondlichtung
        }
    },
    {
        name = L["Shaman"],
        icon = "Interface\\Icons\\ClassIcon_Shaman",
        class = "SHAMAN",
        items = {
            { id = 556, type = "spell" },    -- Astraler Rückruf
        }
    },
    {
        name = L["Mage Teleports"],
        icon = "Interface\\Icons\\Spell_Arcane_TeleportDalaran",
        class = "MAGE",
        items = {
            { id = 3561, type = "spell" },  -- Teleport: Sturmwind
            { id = 3562, type = "spell" },  -- Teleport: Eisenschmiede
            { id = 3565, type = "spell" },  -- Teleport: Darnassus
            { id = 3567, type = "spell" },  -- Teleport: Orgrimmar
            { id = 3563, type = "spell" },  -- Teleport: Unterstadt
            { id = 3566, type = "spell" },  -- Teleport: Donnerfels
        }
    },
    {
        name = L["Mage Portals"],
        icon = "Interface\\Icons\\Spell_Arcane_PortalDalaran",
        class = "MAGE",
        items = {
            { id = 10059, type = "spell" }, -- Portal: Sturmwind
            { id = 11416, type = "spell" }, -- Portal: Eisenschmiede
            { id = 11419, type = "spell" }, -- Portal: Darnassus
            { id = 11417, type = "spell" }, -- Portal: Orgrimmar
            { id = 11418, type = "spell" }, -- Portal: Unterstadt
            { id = 11420, type = "spell" }, -- Portal: Donnerfels
        }
    }
}

-- =====================================================================
-- 2. HELFER & CLIENT-ABFRAGEN
-- =====================================================================
local function PlayerHasItemInBags(itemID)
    if not itemID then return false end

    if GetItemCount and GetItemCount(itemID) > 0 then
        return true
    end

    local getNumSlots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local getContainerID = C_Container and C_Container.GetContainerItemID or GetContainerItemID

    if getNumSlots and getContainerID then
        for bag = 0, 4 do
            local numSlots = getNumSlots(bag) or 0
            for slot = 1, numSlots do
                if getContainerID(bag, slot) == itemID then
                    return true
                end
            end
        end
    end

    return false
end

local function SafeGetSpellInfo(spellID)
    if not spellID then return nil, nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info then return info.name, info.iconID end
    elseif C_Spell and C_Spell.GetSpellName then
        return C_Spell.GetSpellName(spellID), (C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID) or nil)
    elseif GetSpellInfo then
        local name, _, icon = GetSpellInfo(spellID)
        return name, icon
    end
    return nil, nil
end

local function GetSafeName(id, itemType)
    local name, icon
    if itemType == "item" then
        if C_Item and C_Item.GetItemInfo then
            name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
        elseif GetItemInfo then
            name, _, _, _, _, _, _, _, _, icon = GetItemInfo(id)
        end
        if not name then
            if C_Item and C_Item.RequestLoadItemDataByID then
                pcall(C_Item.RequestLoadItemDataByID, id)
            elseif GetItemInfo then
                pcall(GetItemInfo, id)
            end
        end
    elseif itemType == "spell" then
        name, icon = SafeGetSpellInfo(id)
    end
    return name, icon
end

local function GetSafeCooldown(id, itemType)
    local start, duration = 0, 0
    if itemType == "item" then
        if C_Item and C_Item.GetItemCooldown then
            start, duration = C_Item.GetItemCooldown(id)
        elseif GetItemCooldown then
            start, duration = GetItemCooldown(id)
        end
    elseif itemType == "spell" then
        if C_Spell and C_Spell.GetSpellCooldown then
            local info = C_Spell.GetSpellCooldown(id)
            if info then start, duration = info.startTime, info.duration end
        elseif GetSpellCooldown then
            start, duration = GetSpellCooldown(id)
        end
    end
    return start or 0, duration or 0
end

local function ClassMatches(categoryClass)
    if not categoryClass then return true end
    local _, myClass = UnitClass("player")
    return myClass == categoryClass or (E.myclass and string.upper(E.myclass) == categoryClass)
end

local function ScanTeleports()
    local available = {}
    local _, playerRace = UnitRace("player")

    for _, category in ipairs(TeleportList) do
        if ClassMatches(category.class) then
            local catData = { name = category.name, icon = category.icon, buttons = {} }
            for _, itemData in ipairs(category.items) do
                local id = itemData.id
                local isRaceAllowed = true

                if itemData.races then
                    isRaceAllowed = false
                    for _, allowedRace in ipairs(itemData.races) do
                        if allowedRace == playerRace then
                            isRaceAllowed = true
                            break
                        end
                    end
                end

                if isRaceAllowed then
                    local isAvailable = false
                    if itemData.type == "item" then
                        if PlayerHasItemInBags(id) then
                            isAvailable = true
                        end
                    elseif itemData.type == "spell" then
                        if (IsSpellKnown and IsSpellKnown(id)) or (IsPlayerSpell and IsPlayerSpell(id)) then
                            isAvailable = true
                        end
                    end

                    if isAvailable then
                        local name, icon = GetSafeName(id, itemData.type)
                        table.insert(catData.buttons, {
                            type = itemData.type,
                            id = id,
                            name = name,
                            icon = icon or "Interface\\Icons\\INV_Misc_Rune_01"
                        })
                    end
                end
            end
            if #catData.buttons > 0 then
                table.insert(available, catData)
            end
        end
    end
    return available
end

-- =====================================================================
-- 3. KASKADEN-MENÜ
-- =====================================================================
local menuFrame = nil
local hideTimer = nil

local function HideMenu()
    if InCombatLockdown() then return end
    if menuFrame then
        menuFrame:Hide()
        for _, sm in ipairs(menuFrame.subPool or {}) do sm:Hide() end
    end
end

local function CancelHideTimer()
    if hideTimer then hideTimer:Cancel(); hideTimer = nil end
end

local function CheckMouseLeave()
    CancelHideTimer()
    hideTimer = C_Timer.NewTicker(0.2, function()
        if not menuFrame then return end
        local isOverAny = menuFrame:IsMouseOver()
        for _, sm in ipairs(menuFrame.subPool or {}) do
            if sm:IsShown() and sm:IsMouseOver() then isOverAny = true end
        end
        if not isOverAny then HideMenu(); CancelHideTimer() end
    end)
end

function AUI:UpdateTeleportMenu()
    if not menuFrame then
        menuFrame = CreateFrame("Frame", "AUI_TeleportMenuFrame", E.UIParent, "BackdropTemplate")
        menuFrame:SetTemplate("Transparent")
        menuFrame:SetFrameStrata("DIALOG")
        menuFrame:Hide()

        menuFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
        menuFrame:SetScript("OnEvent", function(self) HideMenu() end)
        menuFrame:SetScript("OnEnter", function() CancelHideTimer() end)
        menuFrame:SetScript("OnLeave", function() CheckMouseLeave() end)

        menuFrame.catPool = {}
        menuFrame.subPool = {}
        menuFrame.btnPool = {}

        menuFrame.emptyText = menuFrame:CreateFontString(nil, "OVERLAY")
        menuFrame.emptyText:FontTemplate(nil, 12, "NONE")
        menuFrame.emptyText:SetPoint("TOP", menuFrame, "TOP", 0, -10)
        menuFrame.emptyText:SetText(L["No items found."])
        menuFrame.emptyText:Hide()
    end

    local availableCats = ScanTeleports()
    local catWidth, subWidth = 200, 240
    local yOffset = -5

    for _, f in ipairs(menuFrame.catPool) do f:Hide() end
    for _, f in ipairs(menuFrame.subPool) do f:Hide() end
    for _, f in ipairs(menuFrame.btnPool) do f:Hide() end
    menuFrame.emptyText:Hide()

    local catIndex = 0
    local btnIndex = 0
    for _, category in ipairs(availableCats) do
        catIndex = catIndex + 1

        local catBtn = menuFrame.catPool[catIndex]
        if not catBtn then
            catBtn = CreateFrame("Button", nil, menuFrame, "BackdropTemplate")
            catBtn:SetTemplate("Default")

            catBtn.icon = catBtn:CreateTexture(nil, "ARTWORK")
            catBtn.icon:SetSize(18, 18)
            catBtn.icon:SetPoint("LEFT", catBtn, "LEFT", 4, 0)
            catBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            catBtn.arrow = catBtn:CreateFontString(nil, "OVERLAY")
            catBtn.arrow:FontTemplate(nil, 12, "NONE")
            catBtn.arrow:SetPoint("RIGHT", catBtn, "RIGHT", -6, 0)
            catBtn.arrow:SetText(">")

            catBtn.text = catBtn:CreateFontString(nil, "OVERLAY")
            catBtn.text:FontTemplate(nil, 12, "NONE")
            catBtn.text:SetPoint("LEFT", catBtn.icon, "RIGHT", 6, 0)
            catBtn.text:SetPoint("RIGHT", catBtn.arrow, "LEFT", -4, 0)
            catBtn.text:SetJustifyH("LEFT")
            catBtn.text:SetWordWrap(false)

            menuFrame.catPool[catIndex] = catBtn
        end

        catBtn:ClearAllPoints()
        catBtn:SetSize(catWidth - 10, 26)
        catBtn:SetPoint("TOP", menuFrame, "TOP", 0, yOffset)
        catBtn.icon:SetTexture(category.icon)
        catBtn.text:SetText("|cff00ffd2" .. category.name .. "|r")
        catBtn:Show()

        local subMenu = menuFrame.subPool[catIndex]
        if not subMenu then
            subMenu = CreateFrame("Frame", nil, menuFrame, "BackdropTemplate")
            subMenu:SetTemplate("Transparent")
            subMenu:SetScript("OnEnter", function() CancelHideTimer() end)
            subMenu:SetScript("OnLeave", function() CheckMouseLeave() end)
            menuFrame.subPool[catIndex] = subMenu
        end

        subMenu:Hide()
        subMenu:ClearAllPoints()
        subMenu:SetPoint("TOPLEFT", catBtn, "TOPRIGHT", 2, 0)
        subMenu:SetClampedToScreen(true)

        local subY = -5
        for _, tp in ipairs(category.buttons) do
            btnIndex = btnIndex + 1
            local btn = menuFrame.btnPool[btnIndex]
            if not btn then
                btn = CreateFrame("Button", nil, menuFrame, "SecureActionButtonTemplate, BackdropTemplate")
                btn:SetTemplate("Default")
                btn:RegisterForClicks("AnyDown")

                btn:SetScript("PostClick", function() HideMenu() end)
                btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(E.media.rgbvaluecolor)); CancelHideTimer() end)
                btn:SetScript("OnLeave", function(self) self:SetTemplate("Default"); CheckMouseLeave() end)

                btn.icon = btn:CreateTexture(nil, "ARTWORK")
                btn.icon:SetSize(18, 18)
                btn.icon:SetPoint("LEFT", btn, "LEFT", 4, 0)
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                btn.text = btn:CreateFontString(nil, "OVERLAY")
                btn.text:FontTemplate(nil, 12, "NONE")
                btn.text:SetPoint("LEFT", btn.icon, "RIGHT", 6, 0)
                btn.text:SetPoint("RIGHT", btn, "RIGHT", -5, 0)
                btn.text:SetJustifyH("LEFT")
                btn.text:SetWordWrap(false)

                menuFrame.btnPool[btnIndex] = btn
            end

            local displayName = tp.name or (tp.type == "spell" and SafeGetSpellInfo(tp.id)) or (GetItemInfo and GetItemInfo(tp.id)) or (L["Item"] .. " " .. tp.id)

            if not InCombatLockdown() then
                if tp.type == "spell" then
                    btn:SetAttribute("type1", "spell")
                    btn:SetAttribute("spell1", displayName)
                else
                    btn:SetAttribute("type1", "macro")
                    btn:SetAttribute("macrotext1", "/use item:" .. tostring(tp.id))
                end
            end

            btn:SetParent(subMenu)
            btn:ClearAllPoints()
            btn:SetSize(subWidth - 10, 24)
            btn:SetPoint("TOP", subMenu, "TOP", 0, subY)

            btn.icon:SetTexture(tp.icon)
            btn.text:SetText(displayName)

            local start, duration = GetSafeCooldown(tp.id, tp.type)
            if start and start > 0 and duration > 1.5 then
                btn.icon:SetDesaturated(true)
                btn.icon:SetVertexColor(0.5, 0.5, 0.5)
                btn.text:SetTextColor(0.5, 0.5, 0.5)
            else
                btn.icon:SetDesaturated(false)
                btn.icon:SetVertexColor(1, 1, 1)
                btn.text:SetTextColor(1, 1, 1)
            end

            btn:Show()
            subY = subY - 26
        end
        subMenu:SetSize(subWidth, math.abs(subY) + 5)

        catBtn:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(unpack(E.media.rgbvaluecolor))
            CancelHideTimer()
            for _, sm in ipairs(menuFrame.subPool) do sm:Hide() end
            subMenu:Show()
        end)
        catBtn:SetScript("OnLeave", function(self)
            self:SetTemplate("Default")
            CheckMouseLeave()
        end)

        yOffset = yOffset - 28
    end

    if #availableCats == 0 then
        menuFrame.emptyText:Show()
        yOffset = -30
    end
    menuFrame:SetSize(catWidth, math.abs(yOffset) + 5)
end

-- =====================================================================
-- 4. ÖFFNEN / SCHLIESSEN & ALIASE
-- =====================================================================
function AUI:ToggleTeleportMenu(parentButton)
    if InCombatLockdown() then return end

    if AUI_TeleportMenuFrame and AUI_TeleportMenuFrame:IsShown() then
        HideMenu()
    else
        AUI:UpdateTeleportMenu()
        if GameTooltip and GameTooltip:IsShown() then
            GameTooltip:Hide()
        end
        if parentButton and AUI_TeleportMenuFrame then
            AUI_TeleportMenuFrame:ClearAllPoints()
            AUI_TeleportMenuFrame:SetPoint("BOTTOM", parentButton, "TOPRIGHT", 2, 0)
            AUI_TeleportMenuFrame:Show()
        end
    end
end

AUI.ToggleTeleport = AUI.ToggleTeleportMenu
AUI.ToggleTeleporterMenu = AUI.ToggleTeleportMenu
AUI.OpenTeleportMenu = AUI.ToggleTeleportMenu
AUI.OpenTeleporter = AUI.ToggleTeleportMenu

-- =====================================================================
-- 5. PRE-CACHE & EVENT LISTENER
-- =====================================================================
local preloadFrame = CreateFrame("Frame")
preloadFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
preloadFrame:RegisterEvent("BAG_UPDATE_DELAYED")
preloadFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
preloadFrame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        for _, category in ipairs(TeleportList) do
            for _, itemData in ipairs(category.items) do
                if itemData.type == "item" then
                    if C_Item and C_Item.RequestLoadItemDataByID then
                        pcall(C_Item.RequestLoadItemDataByID, itemData.id)
                    elseif GetItemInfo then
                        pcall(GetItemInfo, itemData.id)
                    end
                end
            end
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "BAG_UPDATE_DELAYED" then
        if menuFrame and menuFrame:IsShown() and not InCombatLockdown() then
            AUI:UpdateTeleportMenu()
        end
    end
end)

-- =====================================================================
-- 6. TOOLTIP ERWEITERUNG
-- =====================================================================
local function FormatCooldown(seconds)
    if seconds >= 3600 then
        return string.format("%dh %02dm", math.floor(seconds / 3600), math.floor((seconds % 3600) / 60))
    elseif seconds >= 60 then
        return string.format("%dm %02ds", math.floor(seconds / 60), math.floor(seconds % 60))
    else
        return string.format("%ds", math.floor(seconds))
    end
end

if AUI.ShowMicroButtonTooltip then
    hooksecurefunc(AUI, "ShowMicroButtonTooltip", function(self, wrapper, btnName, data)
        if btnName == "AUI_TeleportButton" then
            if not GameTooltip or not GameTooltip:IsShown() then return end

            local bindLoc = GetBindLocation and GetBindLocation()
            if bindLoc and bindLoc ~= "" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine((L["Bind Location"]), 0, 1, 0.82)
                GameTooltip:AddLine(bindLoc, 1, 1, 1)
            end

            local cooldowns = {}
            local activeCDs = {}
            local currentTime = GetTime()
            local _, playerRace = UnitRace("player")

            for _, category in ipairs(TeleportList) do
                if ClassMatches(category.class) then
                    for _, itemData in ipairs(category.items) do
                        local isRaceAllowed = true
                        if itemData.races then
                            isRaceAllowed = false
                            for _, allowedRace in ipairs(itemData.races) do
                                if allowedRace == playerRace then
                                    isRaceAllowed = true
                                    break
                                end
                            end
                        end

                        if isRaceAllowed then
                            local owns = false
                            if itemData.type == "item" and PlayerHasItemInBags(itemData.id) then
                                owns = true
                            elseif itemData.type == "spell" and ((IsSpellKnown and IsSpellKnown(itemData.id)) or (IsPlayerSpell and IsPlayerSpell(itemData.id))) then
                                owns = true
                            end

                            if owns then
                                local start, duration = GetSafeCooldown(itemData.id, itemData.type)
                                if start and start > 0 and duration > 1.5 then
                                    local remaining = (start + duration) - currentTime
                                    if remaining > 0 then
                                        local name = GetSafeName(itemData.id, itemData.type)
                                        if name then
                                            local endTime = math.floor(start + duration)
                                            if not activeCDs[endTime] then
                                                activeCDs[endTime] = true
                                                table.insert(cooldowns, { name = name, remaining = remaining })
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end

            if #cooldowns > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine((L["Cooldowns"]), 1, 0.2, 0.2)
                table.sort(cooldowns, function(a, b) return a.remaining < b.remaining end)
                for _, cd in ipairs(cooldowns) do
                    GameTooltip:AddDoubleLine(cd.name, FormatCooldown(cd.remaining), 1, 1, 1, 1, 1, 1)
                end
            end
            GameTooltip:Show()
        end
    end)
end