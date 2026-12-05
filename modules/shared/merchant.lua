local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local S = E:GetModule('Skins')

-- =====================================================================
-- 1. DEFAULTS
-- =====================================================================
P["AUI"] = P["AUI"] or {}
P["AUI"]["merchant"] = {
    enable = true,
    cols = 4,   -- Wird in 2er Schritten (ganze Seitenblöcke) gerechnet
    rows = 5,
    autoRepair = true,      -- beim Händler automatisch reparieren
    guildRepair = false,    -- dabei zuerst die Gildenbank verwenden
    repairMessage = true,   -- Kosten im Chat ausgeben
    bulkBuy = true,         -- Shift-Klick oeffnet den A-UI-Mehrfachkauf (beliebige Menge, in Stapeln gekauft)
    stackPresets = "1, 2, 5", -- Schnellknoepfe in Stapeln
    warnGold = 10,          -- ab diesem Betrag (Gold) nachfragen, 0 = nie
    warnSingle = true,      -- auch beim normalen Kauf per Rechtsklick nachfragen
}

local ITEM_WIDTH = 153
local ITEM_HEIGHT = 44
local SPACING_X = 12
local SPACING_Y = 16
local START_X = 22
local START_Y = -68

-- =====================================================================
-- 2. GRID SETTINGS & MULTI-VERSION API HELFER
-- =====================================================================
local function GetGridSettings()
    local isBuyback = (_G.MerchantFrame and _G.MerchantFrame.selectedTab == 2)
    local COLS = (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.cols) or 4
    if COLS % 2 ~= 0 then COLS = COLS + 1 end
    local ROWS = (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.rows) or 5

    -- Dynamisches Schrumpfen für den Rückkauf-Reiter
    if isBuyback then
        COLS = 2
        ROWS = 6 -- Rückkauf braucht immer exakt 6 Reihen für 12 Items
    end

    return COLS, ROWS, isBuyback
end

local function SafeGetMerchantItemName(index)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(index)
        if info then return info.name end
    end
    if GetMerchantItemInfo then
        local name = GetMerchantItemInfo(index)
        return name
    end
    return nil
end

local function SafeGetBuybackItemName(index)
    if GetBuybackItemInfo then
        local name = GetBuybackItemInfo(index)
        return name
    end
    return nil
end

-- =====================================================================
-- 3. SUCHFUNKTION (Sicher für Classic Era/Forever, TBC & Retail)
-- =====================================================================
local function UpdateSearch()
    if not (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.enable) then return end
    if not _G.AUI_MerchantSearchBox then return end

    local searchText = _G.AUI_MerchantSearchBox:GetText():lower()
    local COLS, ROWS, isBuyback = GetGridSettings()
    local TOTAL_ITEMS = isBuyback and (_G.BUYBACK_ITEMS_PER_PAGE or 12) or (COLS * ROWS)
    local currentPage = (_G.MerchantFrame and _G.MerchantFrame.page) or 1
    local numMerchantItems = GetMerchantNumItems and GetMerchantNumItems() or 0

    for i = 1, TOTAL_ITEMS do
        local itemFrame = _G["MerchantItem" .. i]
        local itemBtn = _G["MerchantItem" .. i .. "ItemButton"] or (itemFrame and itemFrame.ItemButton)
        if itemFrame and itemFrame:IsShown() then
            local itemName = nil
            if isBuyback then
                itemName = SafeGetBuybackItemName(i)
            else
                local itemIndex = ((currentPage - 1) * TOTAL_ITEMS) + i
                if itemIndex <= numMerchantItems then
                    itemName = SafeGetMerchantItemName(itemIndex)
                end
            end

            local icon = itemBtn and (itemBtn.icon or itemBtn.Icon or _G["MerchantItem" .. i .. "ItemButtonIconTexture"])
            if itemName and searchText ~= "" then
                if itemName:lower():find(searchText, 1, true) then
                    itemFrame:SetAlpha(1)
                    if icon then icon:SetDesaturated(false) end
                else
                    itemFrame:SetAlpha(0.25)
                    if icon then icon:SetDesaturated(true) end
                end
            else
                itemFrame:SetAlpha(1)
                if icon then icon:SetDesaturated(false) end
            end
        end
    end
end

local function CreateSearchBox()
    if _G.AUI_MerchantSearchBox or not _G.MerchantFrame then return end

    local searchBox = CreateFrame("EditBox", "AUI_MerchantSearchBox", _G.MerchantFrame, "SearchBoxTemplate")
    searchBox:SetSize(145, 20)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(40)
    searchBox:SetFrameLevel(_G.MerchantFrame:GetFrameLevel() + 10)

    if S and S.HandleEditBox then
        S:HandleEditBox(searchBox)
    end

    searchBox:SetScript("OnTextChanged", function(self)
        if SearchBoxTemplate_OnTextChanged then
            SearchBoxTemplate_OnTextChanged(self)
        end
        UpdateSearch()
    end)

    searchBox:SetScript("OnHide", function(self)
        self:SetText("")
    end)
end

-- =====================================================================
-- 4. BUTTON ERSTELLUNG & SKINNING (ElvUI-kompatibel)
-- =====================================================================
local function SkinMerchantButton(index)
    local btn = _G["MerchantItem" .. index]
    if not btn or btn.AUI_Skinned then return end

    local itemBtn = _G["MerchantItem" .. index .. "ItemButton"] or btn.ItemButton
    local nameFrame = _G["MerchantItem" .. index .. "NameFrame"]
    local slotTexture = _G["MerchantItem" .. index .. "SlotTexture"]

    if S then
        if btn.StripTextures then btn:StripTextures(true) end
        if nameFrame and nameFrame.Hide then nameFrame:Hide() end
        if slotTexture and slotTexture.Hide then slotTexture:Hide() end

        if btn.CreateBackdrop and not btn.backdrop then
            btn:CreateBackdrop("Transparent")
            if btn.backdrop then
                btn.backdrop:Point("TOPLEFT", -2, 2)
                btn.backdrop:Point("BOTTOMRIGHT", 2, -3)
            end
        end

        if itemBtn then
            if itemBtn.StripTextures then itemBtn:StripTextures() end
            if itemBtn.StyleButton then itemBtn:StyleButton() end
            if itemBtn.SetTemplate then itemBtn:SetTemplate("Default", true) end

            itemBtn:ClearAllPoints()
            itemBtn:Point("TOPLEFT", btn, "TOPLEFT", 4, -4)

            local icon = itemBtn.icon or itemBtn.Icon or _G["MerchantItem" .. index .. "ItemButtonIconTexture"]
            if icon then
                icon:SetTexCoord(unpack(E.TexCoords))
                if icon.SetInside then icon:SetInside() end
            end
            if itemBtn.IconBorder then
                itemBtn.IconBorder:SetAlpha(0)
            end
        end

        local money = _G["MerchantItem" .. index .. "MoneyFrame"]
        local altCurrency = _G["MerchantItem" .. index .. "AltCurrencyFrame"]
        if money and itemBtn then
            money:ClearAllPoints()
            money:Point("BOTTOMLEFT", itemBtn, "BOTTOMRIGHT", 3, 0)
        end
        if altCurrency and itemBtn then
            altCurrency:ClearAllPoints()
            altCurrency:Point("BOTTOMLEFT", itemBtn, "BOTTOMRIGHT", 3, 0)
        end
    end

    btn.AUI_Skinned = true
end

local function EnsureMerchantButtons(totalNeeded)
    if not _G.MerchantFrame then return end
    for i = 1, totalNeeded do
        local btn = _G["MerchantItem" .. i]
        if not btn then
            btn = CreateFrame("Frame", "MerchantItem" .. i, _G.MerchantFrame, "MerchantItemTemplate")
            btn:SetID(i)
            local itemBtn = _G["MerchantItem" .. i .. "ItemButton"] or btn.ItemButton
            if itemBtn then
                itemBtn:SetID(i)
            end
        end
        -- Skinne alle neu angelegten Buttons (ab Index 13, bzw. falls noch nicht von ElvUI geskinnt)
        if i > 12 or (not btn.backdrop and not btn.AUI_Skinned) then
            SkinMerchantButton(i)
        end
    end
end

-- =====================================================================
-- 5. HÄNDLER-ITEMS POSITIONIEREN (Hybrid-System)
-- =====================================================================
function AUI:PositionMerchantItems()
    if not (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.enable) then return end
    if not _G.MerchantFrame then return end

    local COLS, ROWS, isBuyback = GetGridSettings()
    local TOTAL_ITEMS = isBuyback and (_G.BUYBACK_ITEMS_PER_PAGE or 12) or (COLS * ROWS)

    local PAGE_COLS = 2
    local ITEMS_PER_PAGE = PAGE_COLS * ROWS

    local currentPage = _G.MerchantFrame.page or 1
    local numMerchantItems = GetMerchantNumItems and GetMerchantNumItems() or 0
    local numBuybackItems = GetNumBuybackItems and GetNumBuybackItems() or 0

    for i = 1, TOTAL_ITEMS do
        local itemFrame = _G["MerchantItem" .. i]
        if itemFrame then
            itemFrame:ClearAllPoints()

            local absCol, absRow
            if isBuyback then
                -- Rückkauf: Zeilenweise (2 Spalten x 6 Reihen)
                absCol = (i - 1) % COLS
                absRow = math.floor((i - 1) / COLS)
            else
                -- Händler: 2xRows Blöcke nebeneinander (Seite für Seite)
                local blockIndex = math.floor((i - 1) / ITEMS_PER_PAGE)
                local indexInBlock = (i - 1) % ITEMS_PER_PAGE

                local colInBlock = indexInBlock % PAGE_COLS
                local rowInBlock = math.floor(indexInBlock / PAGE_COLS)

                absCol = (blockIndex * PAGE_COLS) + colInBlock
                absRow = rowInBlock
            end

            local xOffset = START_X + (absCol * (ITEM_WIDTH + SPACING_X))
            local yOffset = START_Y - (absRow * (ITEM_HEIGHT + SPACING_Y))

            itemFrame:SetPoint("TOPLEFT", _G.MerchantFrame, "TOPLEFT", xOffset, yOffset)

            -- Sichtbarkeit korrekt anhand der tatsächlichen Händler-Items steuern
            if isBuyback then
                if i <= numBuybackItems then
                    itemFrame:Show()
                else
                    itemFrame:Show() -- Im Buyback-Tab zeigt WoW leere Slots standardmäßig an
                end
            else
                local itemIndex = ((currentPage - 1) * TOTAL_ITEMS) + i
                if itemIndex <= numMerchantItems then
                    itemFrame:Show()
                else
                    itemFrame:Hide()
                end
            end
        end
    end

    -- Überschüssige Buttons zuverlässig ausblenden
    local maxPossible = math.max(24, (E.db.AUI.merchant.cols or 4) * (E.db.AUI.merchant.rows or 5)) + 10
    for i = TOTAL_ITEMS + 1, maxPossible do
        local extraFrame = _G["MerchantItem" .. i]
        if extraFrame then
            extraFrame:Hide()
        end
    end

    local lastColX = START_X + ((COLS - 1) * (ITEM_WIDTH + SPACING_X))

    -- Rückkauf-Button im Händler-Tab: Bündig unter der letzten Spalte (rechts unten)
    if _G.MerchantBuyBackItem then
        _G.MerchantBuyBackItem:ClearAllPoints()
        if isBuyback then
            _G.MerchantBuyBackItem:Hide()
        else
            _G.MerchantBuyBackItem:Show()
            _G.MerchantBuyBackItem:SetPoint("BOTTOMLEFT", _G.MerchantFrame, "BOTTOMLEFT", lastColX, 45)

            if not _G.MerchantBuyBackItem.AUI_Label then
                _G.MerchantBuyBackItem.AUI_Label = _G.MerchantBuyBackItem:CreateFontString(nil, "OVERLAY")
                _G.MerchantBuyBackItem.AUI_Label:SetFont(E.media.normFont or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
                _G.MerchantBuyBackItem.AUI_Label:SetPoint("BOTTOMLEFT", _G.MerchantBuyBackItem, "TOPLEFT", 0, 5)
            end
            _G.MerchantBuyBackItem.AUI_Label:SetText("|cffffd100" .. (L["Buyback"]) .. "|r")
            if _G.BuyBackItemName then
                _G.BuyBackItemName:SetWidth(90)
            end
        end
    end

    -- Reparatur-Buttons: Bündig unter der ersten Spalte (links unten)
    local repairAll = _G.MerchantRepairAllButton
    local repairItem = _G.MerchantRepairItemButton
    local repairGuild = _G.MerchantGuildBankRepairButton
    local sellJunk = _G.MerchantSellAllJunkButton

    if repairAll and not isBuyback and CanMerchantRepair and CanMerchantRepair() then
        repairAll:ClearAllPoints()
        repairAll:SetPoint("BOTTOMLEFT", _G.MerchantFrame, "BOTTOMLEFT", START_X, 45)
        repairAll:SetSize(36, 36)

        if not repairAll.AUI_Label then
            repairAll.AUI_Label = repairAll:CreateFontString(nil, "OVERLAY")
            repairAll.AUI_Label:SetFont(E.media.normFont or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
            repairAll.AUI_Label:SetPoint("BOTTOMLEFT", repairAll, "TOPLEFT", 0, 5)
        end
        repairAll.AUI_Label:SetText("|cffffd100" .. (L["Repair"]) .. "|r")
        repairAll.AUI_Label:Show()

        if _G.MerchantRepairText then _G.MerchantRepairText:Hide() end

        local anchorBtn = repairAll
        if repairItem then
            repairItem:ClearAllPoints()
            repairItem:SetPoint("LEFT", anchorBtn, "RIGHT", 6, 0)
            repairItem:SetSize(36, 36)
            anchorBtn = repairItem
        end

        if repairGuild then
            repairGuild:ClearAllPoints()
            repairGuild:SetPoint("LEFT", anchorBtn, "RIGHT", 6, 0)
            repairGuild:SetSize(36, 36)
            anchorBtn = repairGuild
        end

        if sellJunk then
            sellJunk:ClearAllPoints()
            sellJunk:SetPoint("LEFT", anchorBtn, "RIGHT", 12, 0)
            sellJunk:SetSize(36, 36)
        end
    elseif repairAll and repairAll.AUI_Label then
        repairAll.AUI_Label:Hide()
    end

    -- Schrott verkaufen: immer mit Beschriftung; bei Haendlern ohne Reparatur (z. B. Gastwirte)
    -- allein links unten statt an Blizzards Standardplatz
    if sellJunk then
        local canRepair = repairAll and not isBuyback and CanMerchantRepair and CanMerchantRepair()
        if not isBuyback and not canRepair then
            sellJunk:ClearAllPoints()
            sellJunk:SetPoint("BOTTOMLEFT", _G.MerchantFrame, "BOTTOMLEFT", START_X, 45)
            sellJunk:SetSize(36, 36)
        end
        if not sellJunk.AUI_Label then
            sellJunk.AUI_Label = sellJunk:CreateFontString(nil, "OVERLAY")
            sellJunk.AUI_Label:SetFont(E.media.normFont or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
            sellJunk.AUI_Label:SetPoint("BOTTOMLEFT", sellJunk, "TOPLEFT", 0, 5)
        end
        sellJunk.AUI_Label:SetText("|cffffd100" .. (L["Sell junk"]) .. "|r")
        sellJunk.AUI_Label:SetShown(not isBuyback and sellJunk:IsShown())
    end

    -- Filter-Dropdown (Retail) und Suchleiste überlappungsfrei oben positionieren
    local filterDropdown = _G.MerchantFrameLootFilter or (_G.MerchantFrame and _G.MerchantFrame.FilterDropdown)
    if filterDropdown then
        filterDropdown:ClearAllPoints()
        filterDropdown:SetPoint("TOPRIGHT", _G.MerchantFrame, "TOPRIGHT", -24, -34)
    end

    if _G.AUI_MerchantSearchBox then
        _G.AUI_MerchantSearchBox:ClearAllPoints()
        if filterDropdown and filterDropdown:IsShown() then
            _G.AUI_MerchantSearchBox:SetPoint("RIGHT", filterDropdown, "LEFT", -12, 0)
        else
            _G.AUI_MerchantSearchBox:SetPoint("TOPRIGHT", _G.MerchantFrame, "TOPRIGHT", -24, -34)
        end
    end

    -- Blättern-Buttons & Seitenzahl mittig unten halten
    if _G.MerchantPrevPageButton and _G.MerchantNextPageButton and _G.MerchantPageText then
        _G.MerchantPageText:ClearAllPoints()
        _G.MerchantPageText:SetPoint("BOTTOM", _G.MerchantFrame, "BOTTOM", 0, 58)

        _G.MerchantPrevPageButton:ClearAllPoints()
        _G.MerchantPrevPageButton:SetPoint("RIGHT", _G.MerchantPageText, "LEFT", -12, -2)

        _G.MerchantNextPageButton:ClearAllPoints()
        _G.MerchantNextPageButton:SetPoint("LEFT", _G.MerchantPageText, "RIGHT", 12, -2)
    end

    UpdateSearch()
end

-- =====================================================================
-- 6. HÄNDLER-FRAME DYNAMISCH BERECHNEN & BAUEN
-- =====================================================================
function AUI:ExpandMerchantFrame()
    if not (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.enable) or not _G.MerchantFrame then
        if _G.AUI_MerchantSearchBox then _G.AUI_MerchantSearchBox:Hide() end
        return
    end

    CreateSearchBox()
    if _G.AUI_MerchantSearchBox then _G.AUI_MerchantSearchBox:Show() end

    local COLS, ROWS, isBuyback = GetGridSettings()
    local TOTAL_ITEMS = isBuyback and (_G.BUYBACK_ITEMS_PER_PAGE or 12) or (COLS * ROWS)

    EnsureMerchantButtons(TOTAL_ITEMS)

    if not isBuyback then
        _G.MERCHANT_ITEMS_PER_PAGE = TOTAL_ITEMS
    end

    local paddingBottom = isBuyback and 75 or 125
    local frameWidth = (COLS * ITEM_WIDTH) + ((COLS - 1) * SPACING_X) + (START_X * 2)
    local frameHeight = (ROWS * ITEM_HEIGHT) + ((ROWS - 1) * SPACING_Y) + math.abs(START_Y) + paddingBottom

    _G.MerchantFrame:SetWidth(frameWidth)
    _G.MerchantFrame:SetHeight(math.max(435, frameHeight))

    -- Sicherstellen, dass das ElvUI-Backdrop existiert und mitwächst
    if S and not _G.MerchantFrame.backdrop and _G.MerchantFrame.CreateBackdrop then
        _G.MerchantFrame:CreateBackdrop("Transparent")
    end
    if _G.MerchantFrame.backdrop then
        _G.MerchantFrame.backdrop:ClearAllPoints()
        _G.MerchantFrame.backdrop:SetAllPoints(_G.MerchantFrame)
    end

    -- Verhindere, dass der Standard-Buyback-Hintergrund im erweiterten Fenster stört
    if _G.BuybackBG then
        _G.BuybackBG:SetAlpha(0)
    end
end

-- =====================================================================
-- 7. OPTIONEN-MENÜ
-- =====================================================================
local function InsertMerchantOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end

    E.Options.args.AUI.args.merchant = {
        type = "group",
        name = L["Merchant"],
        order = 8,
        get = function(info) return E.db.AUI.merchant[info[#info]] end,
        set = function(info, value)
            E.db.AUI.merchant[info[#info]] = value
            if E.db.AUI.merchant.enable then
                local total = (E.db.AUI.merchant.cols or 4) * (E.db.AUI.merchant.rows or 5)
                _G.MERCHANT_ITEMS_PER_PAGE = total
                EnsureMerchantButtons(total)
                if _G.MerchantFrame and _G.MerchantFrame:IsShown() then
                    AUI:ExpandMerchantFrame()
                    if _G.MerchantFrame_Update then
                        _G.MerchantFrame_Update()
                    end
                    AUI:PositionMerchantItems()
                end
            end
        end,
        args = {
            header = {
                order = 1,
                type = "header",
                name = "|cff00ffd2" .. (L["Merchant Frame"]) .. "|r",
            },
            enable = {
                order = 2,
                type = "toggle",
                name = L["Enable"],
                set = function(info, value)
                    E.db.AUI.merchant.enable = value
                    E:StaticPopup_Show("PRIVATE_RL")
                end
            },
            spacer = { order = 3, type = "description", name = "\n", width = "full" },
            cols = {
                order = 4,
                type = "range",
                name = L["Columns"],
                desc = L["Default Blizzard: 2 columns (1 page). Extends the window by whole pages (4, 6, 8)."],
                min = 2, max = 8, step = 2,
                disabled = function() return not E.db.AUI.merchant.enable end,
            },
            rows = {
                order = 5,
                type = "range",
                name = L["Rows"],
                desc = L["Default Blizzard: 5 Rows."],
                min = 5, max = 15, step = 1,
                disabled = function() return not E.db.AUI.merchant.enable end,
            },
            repairHeader = { order = 10, type = "header", name = "|cff00ffd2" .. L["Auto repair"] .. "|r" },
            repairInfo = { order = 11, type = "description", width = "full",
                name = function()
                    local elv = E.db.general and E.db.general.autoRepair
                    local warn = (elv and elv ~= "NONE") and ("\n|cffffd100" .. L["ElvUI's own auto repair is also active (General). Turn one of them off to avoid double chat messages."] .. "|r") or ""
                    return L["Repairs all items automatically when you open a merchant who can repair."] .. warn .. "\n"
                end },
            autoRepair = { order = 12, type = "toggle", name = L["Auto repair"],
                set = function(_, v) E.db.AUI.merchant.autoRepair = v end },
            guildRepair = { order = 13, type = "toggle", name = L["Guild auto repair"],
                desc = L["Uses the guild bank first (if your rank allows it and the daily limit is enough); otherwise your own gold."],
                disabled = function() return not E.db.AUI.merchant.autoRepair end,
                set = function(_, v) E.db.AUI.merchant.guildRepair = v end },
            repairMessage = { order = 14, type = "toggle", name = L["Chat message with the costs"],
                disabled = function() return not E.db.AUI.merchant.autoRepair end,
                set = function(_, v) E.db.AUI.merchant.repairMessage = v end },
            bulkHeader = { order = 20, type = "header", name = "|cff00ffd2" .. L["Bulk buying"] .. "|r" },
            bulkInfo = { order = 21, type = "description", width = "full", name = L["BULKBUY_INFO"] .. "\n" },
            bulkBuy = { order = 22, type = "toggle", name = L["Shift-click opens bulk buying"], width = "full",
                set = function(_, v) E.db.AUI.merchant.bulkBuy = v end },
            stackPresets = { order = 23, type = "input", name = L["Quick buttons (stacks)"],
                desc = L["Up to 5 numbers separated by commas, e.g. 1, 2, 5, 10"],
                disabled = function() return not E.db.AUI.merchant.bulkBuy end,
                set = function(_, v) E.db.AUI.merchant.stackPresets = v end },
            warnGold = { order = 24, type = "range", name = L["Confirm purchases from (gold)"],
                desc = L["0 = never ask"], min = 0, max = 5000, softMax = 500, step = 1,
                set = function(_, v) E.db.AUI.merchant.warnGold = v end },
            warnSingle = { order = 25, type = "toggle", name = L["Also for single purchases (right-click)"], width = "full",
                disabled = function() return (E.db.AUI.merchant.warnGold or 0) <= 0 end,
                set = function(_, v) E.db.AUI.merchant.warnSingle = v end },
        }
    }
end

-- =====================================================================
-- 8. INITIALISIERUNG (Hooks & Events für Retail, TBC & Forever)
-- =====================================================================
local isHooked = false

function AUI:InitMerchantModule()
    if not (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.enable) then return end
    if not _G.MerchantFrame or isHooked then return end
    isHooked = true

    -- Buttons und MERCHANT_ITEMS_PER_PAGE VOR dem ersten Öffnen bereitstellen,
    -- damit Blizzards erstes MerchantFrame_Update sofort alle 20 Slots befüllt!
    local initCols = E.db.AUI.merchant.cols or 4
    if initCols % 2 ~= 0 then initCols = initCols + 1 end
    local initRows = E.db.AUI.merchant.rows or 5
    local initTotal = initCols * initRows

    _G.MERCHANT_ITEMS_PER_PAGE = initTotal
    EnsureMerchantButtons(initTotal)

    local function RefreshLayout()
        if not (E.db and E.db.AUI and E.db.AUI.merchant and E.db.AUI.merchant.enable) then return end
        if not _G.MerchantFrame or not _G.MerchantFrame:IsShown() then return end
        AUI:ExpandMerchantFrame()
        AUI:PositionMerchantItems()
    end

    -- Hooks auf Blizzards Update-Funktionen stellen sicher, dass unser Raster
    -- IMMER nach Blizzard und nach ElvUIs eigenem Merchant-Skin angewendet wird.
    if _G.MerchantFrame_UpdateMerchantInfo then
        hooksecurefunc("MerchantFrame_UpdateMerchantInfo", RefreshLayout)
    end
    if _G.MerchantFrame_UpdateBuybackInfo then
        hooksecurefunc("MerchantFrame_UpdateBuybackInfo", RefreshLayout)
    end
    if _G.MerchantFrame_Update then
        hooksecurefunc("MerchantFrame_Update", RefreshLayout)
    end

    _G.MerchantFrame:HookScript("OnShow", function()
        RefreshLayout()
        if _G.MerchantFrame_Update then
            _G.MerchantFrame_Update()
        end
    end)
end

-- =====================================================================
-- 9. AUTOMATISCH REPARIEREN (eigenes Gold oder Gildenbank)
-- =====================================================================
-- Betrag mit Gold-/Silber-/Kupfer-Symbolen (GetCoinTextureString fehlt in manchen Clients)
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:%d:%d:2:0|t"
local function Coins(c, size)
    c = math.max(0, math.floor(tonumber(c) or 0))
    size = size or 12
    local g, sv, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local out = {}
    if g > 0 then out[#out + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or g) .. COIN:format("Gold", size, size) end
    if sv > 0 or (g > 0 and cu > 0) then out[#out + 1] = sv .. COIN:format("Silver", size, size) end
    if cu > 0 or #out == 0 then out[#out + 1] = cu .. COIN:format("Copper", size, size) end
    return table.concat(out, " ")
end
AUI.FormatCoins = Coins

local function MoneyText(c) return Coins(c) end

local function RepairCost()
    if not GetRepairAllCost then return 0, false end
    local cost, can = GetRepairAllCost()
    return cost or 0, can
end

local function GuildCanPay(cost)
    if not (IsInGuild and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair()) then return false end
    local limit = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney()
    local bank = GetGuildBankMoney and GetGuildBankMoney()
    if limit and limit ~= -1 and limit < cost then return false end      -- -1 = unbegrenzt
    if bank and bank > 0 and bank < cost then return false end
    return true
end

local function AutoRepair()
    local db = E.db.AUI and E.db.AUI.merchant
    if not (db and db.autoRepair) then return end
    if not (CanMerchantRepair and CanMerchantRepair()) then return end
    local cost, can = RepairCost()
    if not can or cost <= 0 then return end
    local function say(msg) if db.repairMessage then print("|cff00ffd2A-UI:|r " .. msg) end end
    local function PayOwn()
        if GetMoney() < cost then
            say("|cffff5050" .. string.format(L["Not enough gold to repair (%s)."], MoneyText(cost)) .. "|r")
            return
        end
        RepairAllItems()
        say(string.format(L["Repaired for %s."], MoneyText(cost)))
    end
    if db.guildRepair and GuildCanPay(cost) then
        RepairAllItems(true)
        -- Kontrolle: hat die Gilde bezahlt? Sonst selbst bezahlen
        C_Timer.After(0.5, function()
            local left = RepairCost()
            if left and left > 0 then PayOwn()
            else say(string.format(L["Repaired for %s (guild bank)."], MoneyText(cost))) end
        end)
        return
    end
    PayOwn()
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("MERCHANT_SHOW")
    f:SetScript("OnEvent", function()
        -- kurz warten, bis die Reparaturkosten bekannt sind
        C_Timer.After(0.1, AutoRepair)
    end)
end


-- =====================================================================
-- 10. MEHRFACHKAUF & KAUFWARNUNG
-- Shift-Klick auf eine Ware oeffnet statt Blizzards Teiler (max. 1 Stapel) ein A-UI-Fenster:
-- beliebige Menge, Schnellknoepfe in Stapeln, Gesamtpreis, Taschenplatz. Gekauft wird nacheinander
-- in Haendler-Stapeln. Ab einem einstellbaren Betrag wird vor dem Kauf nachgefragt.
-- =====================================================================
local function MDB() return E.db.AUI.merchant end
-- GetItemInfo/GetItemFamily liegen in neueren Clients (Forever, Retail) nur noch unter C_Item
local ItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local ItemFamily = (C_Item and C_Item.GetItemFamily) or _G.GetItemFamily
local buyFrame

local function ItemData(index)
    local name, texture, price, quantity, numAvailable, isPurchasable, isUsable, extendedCost
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        name = C_MerchantFrame.GetItemInfo(index)
    elseif GetMerchantItemInfo then
        name, texture, price, quantity, numAvailable, isPurchasable, isUsable, extendedCost = GetMerchantItemInfo(index)
    end
    if type(name) == "table" then        -- neuere Clients: Info-Tabelle
        local t = name
        name, texture, price, quantity, numAvailable, isPurchasable, extendedCost =
            t.name, t.texture, t.price, t.stackCount, t.numAvailable, t.isPurchasable, t.hasExtendedCost
    end
    local link = GetMerchantItemLink(index)
    local stack = link and ItemInfo and select(8, ItemInfo(link)) or 1
    local maxBuy = GetMerchantItemMaxStack and GetMerchantItemMaxStack(index) or stack
    quantity = math.max(1, quantity or 1)
    return {
        index = index, name = name, texture = texture, link = link,
        price = price or 0, batch = quantity, numAvailable = numAvailable or -1,
        extended = extendedCost, stack = math.max(1, stack or 1), maxBuy = math.max(1, maxBuy or 1),
        purchasable = isPurchasable ~= false,
    }
end

-- Menge auf ganze Kaeufe (z. B. 5er-Pakete) aufrunden, Kosten berechnen
local function Normalize(d, n)
    n = math.max(0, math.floor(n or 0))
    local buys = math.ceil(n / d.batch)
    return buys * d.batch, buys * d.price
end

local function FreeSpace(d)
    local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if not getFree then return nil end
    local family = (ItemFamily and d.link and ItemFamily(d.link)) or 0
    local free = 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local n, bagFamily = getFree(bag)
        if n and (not bagFamily or bagFamily == 0 or (family ~= 0 and bit and bit.band(family, bagFamily) > 0)) then free = free + n end
    end
    return free
end

local function MaxAffordable(d)
    local m = d.price > 0 and math.floor(GetMoney() / d.price) * d.batch or 100000
    if d.numAvailable and d.numAvailable >= 0 then m = math.min(m, d.numAvailable * d.batch) end
    local free = FreeSpace(d)
    if free then m = math.min(m, free * d.stack) end
    return math.max(0, m)
end

local function Presets()
    local out = {}
    for n in tostring(MDB().stackPresets or ""):gmatch("%d+") do
        n = tonumber(n)
        if n and n > 0 and #out < 5 then out[#out + 1] = n end
    end
    return out
end

-- Kauft n Gegenstaende nacheinander in Haendler-Stapeln
local buying
local function DoBuy(d, n)
    n = Normalize(d, n)
    if n <= 0 then return end
    local chunk = math.max(d.batch, math.floor(d.maxBuy / d.batch) * d.batch)
    local left, spent = n, 0
    buying = C_Timer.NewTicker(0.25, function(t)
        if not (_G.MerchantFrame and _G.MerchantFrame:IsShown()) or GetMerchantItemLink(d.index) ~= d.link or left <= 0 then
            t:Cancel(); buying = nil
            if spent > 0 then
                print("|cff00ffd2A-UI:|r " .. string.format(L["Bought %dx %s for %s."], n - left, d.link or d.name or "?", Coins(spent)))
            end
            return
        end
        local c = math.min(chunk, left)
        local _, cost = Normalize(d, c)
        if GetMoney() < cost then left = 0 return end
        BuyMerchantItem(d.index, c)
        left, spent = left - c, spent + cost
    end)
end

local function Confirm(cost, text, onYes)
    local limit = (MDB().warnGold or 0) * 10000
    if limit <= 0 or cost < limit then onYes() return end
    StaticPopupDialogs.AUI_MERCHANT_CONFIRM = StaticPopupDialogs.AUI_MERCHANT_CONFIRM or {
        button1 = YES, button2 = NO, timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1,
        OnAccept = function(self) if self.data and self.data.fn then self.data.fn() end end,
    }
    StaticPopupDialogs.AUI_MERCHANT_CONFIRM.text = text .. "\n\n" .. Coins(cost, 14)
    local dlg = StaticPopup_Show("AUI_MERCHANT_CONFIRM")
    if dlg then dlg.data = { fn = onYes } end
end

local function Btn(parent, text, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 60, 20)
    b:SetText(text)
    if S and S.HandleButton then pcall(S.HandleButton, S, b) end
    return b
end

local function BuildBuyFrame()
    local W, PAD = 300, 12
    local cr, cg, cb = 1, 0.82, 0
    if E.myclass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[E.myclass] then
        local c = RAID_CLASS_COLORS[E.myclass]; cr, cg, cb = c.r, c.g, c.b
    end
    local f = CreateFrame("Frame", "AUI_MerchantBuyFrame", UIParent)
    f:SetSize(W, 196)
    f:SetFrameStrata("DIALOG")
    f:SetTemplate("Transparent")
    f:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "AUI_MerchantBuyFrame")
    f:Hide()

    local function Text(size, flags, r, g, b)
        local t = f:CreateFontString(nil, "OVERLAY")
        t:FontTemplate(nil, size, flags)
        if r then t:SetTextColor(r, g, b) end
        return t
    end
    local function Line(y)
        local l = f:CreateTexture(nil, "ARTWORK")
        l:SetColorTexture(cr, cg, cb, 0.35)
        l:SetHeight(1)
        l:SetPoint("TOPLEFT", PAD, y)
        l:SetPoint("TOPRIGHT", -PAD, y)
        return l
    end

    -- Kopf: Symbol, Name, Einzelpreis / Stapel
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(32, 32)
    f.icon:SetPoint("TOPLEFT", PAD, -PAD)
    f.icon:SetTexCoord(unpack(E.TexCoords))
    f.name = Text(13, "OUTLINE")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)
    f.name:SetPoint("RIGHT", -30, 0)
    f.name:SetJustifyH("LEFT")
    f.unit = Text(11, nil, 0.75, 0.75, 0.75)
    f.unit:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 8, 1)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    if S and S.HandleCloseButton then pcall(S.HandleCloseButton, S, close) end
    Line(-PAD - 32 - 8)

    -- Zeile 1: Menge
    local ROW1, ROW2 = -64, -92
    local lblAmount = Text(12, nil, 1, 0.82, 0)
    lblAmount:SetText(L["Amount"])
    lblAmount:SetPoint("TOPLEFT", PAD, ROW1 - 4)
    f.minus = Btn(f, "-", 22)
    f.minus:SetPoint("TOPLEFT", 74, ROW1)
    f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.edit:SetSize(84, 20)
    f.edit:SetPoint("LEFT", f.minus, "RIGHT", 6, 0)
    f.edit:SetAutoFocus(false)
    f.edit:SetNumeric(true)
    f.edit:SetMaxLetters(6)
    f.edit:SetJustifyH("CENTER")
    if S and S.HandleEditBox then pcall(S.HandleEditBox, S, f.edit) end
    f.plus = Btn(f, "+", 22)
    f.plus:SetPoint("LEFT", f.edit, "RIGHT", 6, 0)
    f.maxBtn = Btn(f, L["Max"], 50)
    f.maxBtn:SetPoint("TOPRIGHT", -PAD, ROW1)

    -- Zeile 2: Stapel-Schnellknoepfe
    local lblStacks = Text(12, nil, 1, 0.82, 0)
    lblStacks:SetText(L["Stacks"])
    lblStacks:SetPoint("TOPLEFT", PAD, ROW2 - 4)
    f.presets = {}
    local avail = W - 74 - PAD
    local bw = math.floor((avail - 4 * 6) / 5)
    for i = 1, 5 do
        local b = Btn(f, "", bw)
        b:SetPoint("TOPLEFT", 74 + (i - 1) * (bw + 6), ROW2)
        f.presets[i] = b
    end
    Line(ROW2 - 30)

    -- Zusammenfassung
    f.split = Text(11, nil, 0.85, 0.85, 0.85)
    f.split:SetPoint("TOPLEFT", PAD, ROW2 - 40)
    f.space = Text(11, nil, 0.85, 0.85, 0.85)
    f.space:SetPoint("TOPRIGHT", -PAD, ROW2 - 40)
    f.space:SetJustifyH("RIGHT")
    f.note = Text(10, nil, 1, 0.82, 0)
    f.note:SetPoint("TOPLEFT", f.split, "BOTTOMLEFT", 0, -3)
    local lblTotal = Text(13, "OUTLINE", 1, 1, 1)
    lblTotal:SetText(L["Total"])
    lblTotal:SetPoint("TOPLEFT", PAD, ROW2 - 64)
    f.total = Text(13, "OUTLINE", 1, 1, 1)
    f.total:SetPoint("TOPRIGHT", -PAD, ROW2 - 64)
    f.total:SetJustifyH("RIGHT")

    -- Knoepfe
    f.buy = Btn(f, PURCHASE or L["Buy"], 100)
    f.buy:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.cancel = Btn(f, CANCEL, 100)
    f.cancel:SetPoint("RIGHT", f.buy, "LEFT", -8, 0)
    f.cancel:SetScript("OnClick", function() f:Hide() end)

    function f:Amount() return tonumber(self.edit:GetText()) or 0 end
    function f:SetAmount(n)
        n = math.max(0, math.floor(n or 0))
        self.edit:SetText(tostring(n))
        self:Refresh()
    end
    function f:Refresh()
        local d = self.data
        if not d then return end
        local n, cost = Normalize(d, self:Amount())
        local full, rest = math.floor(n / d.stack), n % d.stack
        local parts = {}
        if full > 0 then parts[#parts + 1] = string.format("%d × %d", full, d.stack) end
        if rest > 0 then parts[#parts + 1] = tostring(rest) end
        self.split:SetText(#parts > 0 and (table.concat(parts, " + ") .. " = " .. n .. " " .. L["pcs."]) or ("0 " .. L["pcs."]))
        local free = FreeSpace(d)
        local need = math.ceil(n / d.stack)
        if free then
            self.space:SetText(string.format(L["Bag slots: %d / %d"], need, free))
            if need > free then self.space:SetTextColor(1, 0.3, 0.3) else self.space:SetTextColor(0.85, 0.85, 0.85) end
        else
            self.space:SetText("")
        end
        self.note:SetText(n ~= self:Amount() and string.format(L["Sold in packs of %d"], d.batch) or "")
        local enough = GetMoney() >= cost
        self.total:SetText(Coins(cost, 14))
        if enough then self.total:SetTextColor(1, 1, 1) else self.total:SetTextColor(1, 0.3, 0.3) end
        self.buy:SetText(enough and (PURCHASE or L["Buy"]) or L["Not enough gold"])
        self.buy:SetEnabled(n > 0 and enough)
    end

    f.edit:SetScript("OnTextChanged", function() f:Refresh() end)
    f.edit:SetScript("OnEnterPressed", function() f.buy:Click() end)
    f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.minus:SetScript("OnClick", function() f:SetAmount(f:Amount() - f.data.batch) end)
    f.plus:SetScript("OnClick", function() f:SetAmount(f:Amount() + f.data.batch) end)
    f.maxBtn:SetScript("OnClick", function() f:SetAmount(MaxAffordable(f.data)) end)
    f.maxBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Max"], 1, 1, 1)
        GameTooltip:AddLine(L["As much as gold, stock and bag space allow."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.maxBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.buy:SetScript("OnClick", function()
        local d = f.data
        local n, cost = Normalize(d, f:Amount())
        if n <= 0 then return end
        f:Hide()
        Confirm(cost, string.format(L["Really buy %dx %s?"], n, d.link or d.name or "?"), function() DoBuy(d, n) end)
    end)
    f:SetScript("OnShow", function(self) self.edit:SetFocus(); self.edit:HighlightText() end)
    return f
end

function AUI:OpenMerchantBuy(index, anchor)
    if buying then return end
    local d = ItemData(index)
    if not d.name or d.extended or not d.purchasable then return false end
    buyFrame = buyFrame or BuildBuyFrame()
    local f = buyFrame
    f.data = d
    f.icon:SetTexture(d.texture)
    local q = d.link and ItemInfo and select(3, ItemInfo(d.link))
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    f.name:SetText(d.name)
    if c then f.name:SetTextColor(c.r, c.g, c.b) else f.name:SetTextColor(1, 1, 1) end
    local per = d.batch > 1 and string.format(L["per %d"], d.batch) or L["each"]
    f.unit:SetText(Coins(d.price, 11) .. " " .. per .. "   |cff666666·|r   " .. string.format(L["Stack %d"], d.stack))
    local presets = Presets()
    for i, b in ipairs(f.presets) do
        local nStacks = presets[i]
        if nStacks then
            b:SetText(tostring(nStacks))
            b:SetScript("OnClick", function() f:SetAmount(nStacks * d.stack) end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(string.format(L["%d stacks = %d items"], nStacks, nStacks * d.stack), 1, 1, 1)
                GameTooltip:AddLine(Coins(math.ceil(nStacks * d.stack / d.batch) * d.price), 1, 1, 1)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:Show()
        else
            b:Hide()
        end
    end
    f:ClearAllPoints()
    if anchor then f:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4) else f:SetPoint("CENTER") end
    f:Show()
    f:SetAmount(d.stack)
    return true
end

-- Shift-Klick: nach Blizzards Handler den kleinen Teiler schliessen und den Mehrfachkauf oeffnen
local function HookModifiedClick()
    if not _G.MerchantItemButton_OnModifiedClick or AUI.auiBulkHooked then return end
    AUI.auiBulkHooked = true
    hooksecurefunc("MerchantItemButton_OnModifiedClick", function(self, button)
        local db = MDB()
        if not (db and db.bulkBuy) or not IsModifiedClick("SPLITSTACK") then return end
        if _G.MerchantFrame.selectedTab ~= 1 then return end
        if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then return end   -- Link in den Chat
        if AUI:OpenMerchantBuy(self:GetID(), self) and _G.StackSplitFrame then _G.StackSplitFrame:Hide() end
    end)
end

-- Rechtsklick-Kauf: ab dem Schwellwert nachfragen
local function WrapBuyButton(itemBtn)
    if not itemBtn or itemBtn.auiBuyWrapped then return end
    local orig = itemBtn:GetScript("OnClick")
    if not orig then return end
    itemBtn.auiBuyWrapped = true
    itemBtn:SetScript("OnClick", function(self, button, ...)
        local db = MDB()
        if button == "RightButton" and not IsModifiedClick() and db and db.warnSingle and (db.warnGold or 0) > 0
            and _G.MerchantFrame and _G.MerchantFrame.selectedTab == 1 then
            local d = ItemData(self:GetID())
            if not d.extended and d.price >= db.warnGold * 10000 then
                local args = { ... }
                Confirm(d.price, string.format(L["Really buy %dx %s?"], d.batch, d.link or d.name or "?"),
                    function() orig(self, button, unpack(args)) end)
                return
            end
        end
        return orig(self, button, ...)
    end)
end
AUI.WrapMerchantBuyButton = WrapBuyButton

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("MERCHANT_CLOSED")
    f:RegisterEvent("MERCHANT_SHOW")
    f:SetScript("OnEvent", function(_, ev)
        if ev == "MERCHANT_CLOSED" then
            if buyFrame then buyFrame:Hide() end
            if buying then buying:Cancel(); buying = nil end
        else
            HookModifiedClick()
            for i = 1, (_G.MERCHANT_ITEMS_PER_PAGE or 12) do
                WrapBuyButton(_G["MerchantItem" .. i .. "ItemButton"] or (_G["MerchantItem" .. i] and _G["MerchantItem" .. i].ItemButton))
            end
        end
    end)
    f:RegisterEvent("MERCHANT_UPDATE")
    f:HookScript("OnEvent", function(_, ev) if ev == "MERCHANT_UPDATE" and buyFrame and buyFrame:IsShown() then buyFrame:Refresh() end end)
end

hooksecurefunc(AUI, "Initialize", function()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.merchant = E.db.AUI.merchant or { enable = true, cols = 4, rows = 5 }
    -- Kurze Verzögerung, damit ElvUIs eigener Merchant-Skin zuerst initialisiert wird
    C_Timer.After(0.1, function()
        AUI:InitMerchantModule()
    end)
end)

hooksecurefunc(AUI, "InsertOptions", InsertMerchantOptions)