local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local buttons = {}
local ignoreList = {
    ["minimaptrackingframe"] = true, ["minimapvoicechatframe"] = true,
    ["minimapworldmapbutton"] = true, ["minimapzoomin"] = true, 
    ["minimapzoomout"] = true, ["minimapmailframe"] = true, 
    ["battlefieldminimap"] = true, ["minimapbattlefieldframe"] = true, ["minimapbackdrop"] = true, 
    ["gametimeframe"] = true, ["timemanagerclockbutton"] = true, 
    ["feedbackuibutton"] = true, ["helpopenticketbutton"] = true, 
    ["garrisonlandingpageminimapbutton"] = true, ["expansionlandingpageminimapbutton"] = true,
    ["elvconfigtoggle"] = true, ["aui_minimapbagbutton"] = true,
    ["queuestatusminimapbutton"] = true, ["minimplfgframe"] = true, ["miniMaplfgframe"] = true,
}

local BagButton, BagFrame, BagBackdrop, IconContainer
local isBagOpen = false

-- =====================================================================
-- 1. DEFAULTS
-- =====================================================================
P["AUI"] = P["AUI"] or {}
P["AUI"]["minimapBag"] = {
    orientation = "LEFT",
    textMode = "MB",
    colorMode = "DEFAULT",
    customColor = { r = 1, g = 1, b = 1 },
    layoutMode = "BUTTON",
    iconSize = 30,       -- Groesse der Symbole in der Tasche
    spacing = 4,         -- Abstand zwischen den Symbolen
    perLine = 5,         -- Symbole pro Reihe bzw. Spalte
    fill = "ROWS",       -- ROWS = zeilenweise fuellen, COLUMNS = spaltenweise
    buttonSize = 32,     -- Groesse des Taschen-Knopfs
    barHeight = 20,      -- Hoehe im Leisten-Modus
}

-- =====================================================================
-- 2. GRÖSSE, FARBEN & TEXT AKTUALISIEREN
-- =====================================================================
local function UpdateButtonSizeAndText()
    if not BagButton or not BagButton.Text then return end
    local db = E.db.AUI and E.db.AUI.minimapBag or { layoutMode = "BUTTON", orientation = "LEFT", textMode = "MB" }
    
    local minimapWidth = Minimap and Minimap:GetWidth() or 220
    
    if db.layoutMode == "BAR" then
        BagButton:SetSize(minimapWidth, db.barHeight or 20)
        local orient = db.orientation
        if orient == "LEFT" then
            BagButton.Text:SetText(isBagOpen and ">" or "<")
        elseif orient == "RIGHT" then
            BagButton.Text:SetText(isBagOpen and "<" or ">")
        elseif orient == "UP" then
            BagButton.Text:SetText(isBagOpen and "v" or "^")
        elseif orient == "DOWN" then
            BagButton.Text:SetText(isBagOpen and "^" or "v")
        else
            BagButton.Text:SetText(isBagOpen and "<" or ">")
        end
    else
        BagButton:SetSize(db.buttonSize or 32, db.buttonSize or 32)
        BagButton.Text:SetText(db.textMode or "MB")
    end
    
    local colorDb = E.db.AUI and E.db.AUI.minimapBag or { colorMode = "DEFAULT", customColor = {r=1,g=1,b=1} }
    local r, g, b = 1, 1, 1
    if colorDb.colorMode == "AUI" then
        r, g, b = 0, 1, 0.82
    elseif colorDb.colorMode == "CLASS" then
        local classColor = E:ClassColor(E.myclass, true)
        if classColor then r, g, b = classColor.r, classColor.g, classColor.b end
    elseif colorDb.colorMode == "CUSTOM" then
        r, g, b = colorDb.customColor.r, colorDb.customColor.g, colorDb.customColor.b
    else
        r, g, b = 1, 1, 1
    end
    BagButton.Text:SetTextColor(r, g, b)
end

-- =====================================================================
-- 3. RASTER DYNAMISCH BERECHNEN & ORIENTIERUNG
-- =====================================================================
local function UpdateBagLayout()
    if not BagFrame or not IconContainer then return end

    local numButtons = #buttons
    local db = E.db.AUI and E.db.AUI.minimapBag or { orientation = "LEFT" }
    local orientation = db.orientation or "LEFT"

    if numButtons > 0 then
        local perLine = math.max(1, db.perLine or 5)
        local byCols = (db.fill == "COLUMNS")
        local cols, rows
        if byCols then
            rows = math.min(numButtons, perLine)
            cols = math.ceil(numButtons / rows)
        else
            cols = math.min(numButtons, perLine)
            rows = math.ceil(numButtons / cols)
        end
        local size = db.iconSize or 30
        local spacing = db.spacing or 4
        
        local width = (cols * size) + (spacing * (cols + 1))
        local height = (rows * size) + (spacing * (rows + 1))
        
        BagFrame:SetSize(width, height)
        if BagBackdrop then BagBackdrop:SetSize(width, height) end
        IconContainer:SetSize(width, height)
        
        BagBackdrop:ClearAllPoints()
        if orientation == "LEFT" then
            BagBackdrop:SetPoint("TOPRIGHT", BagButton, "TOPLEFT", -5, 0)
        elseif orientation == "RIGHT" then
            BagBackdrop:SetPoint("TOPLEFT", BagButton, "TOPRIGHT", 5, 0)
        elseif orientation == "UP" then
            BagBackdrop:SetPoint("BOTTOMLEFT", BagButton, "TOPLEFT", 0, 5)
        elseif orientation == "DOWN" then
            BagBackdrop:SetPoint("TOPLEFT", BagButton, "BOTTOMLEFT", 0, -5)
        else
            BagBackdrop:SetPoint("TOPRIGHT", BagButton, "TOPLEFT", -5, 0)
        end
        
        BagFrame:SetPoint("TOPLEFT", BagBackdrop, "TOPLEFT", 0, 0)

        for i, btn in ipairs(buttons) do
            btn:ClearAllPoints()
            local col, row
            if byCols then
                row = (i - 1) % rows
                col = math.floor((i - 1) / rows)
            else
                col = (i - 1) % cols
                row = math.floor((i - 1) / cols)
            end
            
            btn:SetParent(IconContainer)
            btn:SetPoint("TOPLEFT", IconContainer, "TOPLEFT", spacing + (col * (size + spacing)), -(spacing + (row * (size + spacing))))
            btn:SetSize(size, size)
            
            btn:SetFrameStrata("HIGH")
            btn:SetFrameLevel(IconContainer:GetFrameLevel() + i)
            btn:SetAlpha(1)
            btn:SetShown(true)
            
            if btn.auiBackdrop then
                btn.auiBackdrop:Hide()
            end
            
            if isBagOpen then
                btn:Show()
            end
        end
    else
        BagFrame:SetSize(38, 38)
        if BagBackdrop then BagBackdrop:SetSize(38, 38) end
        IconContainer:SetSize(38, 38)
    end
end

local function ResetRegion(region)
    if not region or not region.GetObjectType then return end
    if region:IsObjectType("Texture") then
        if region.SetAlpha then region:SetAlpha(1) end
        if region.SetDesaturated then region:SetDesaturated(false) end
        if region.SetVertexColor then region:SetVertexColor(1, 1, 1, 1) end
    end
end

local reassertTicker = CreateFrame("Frame")
reassertTicker:Hide()
reassertTicker:SetScript("OnUpdate", function(self, elapsed)
    self.timer = (self.timer or 0) + elapsed
    if self.timer > 0.2 then
        self.timer = 0
        for _, btn in ipairs(buttons) do
            if btn then
                btn:SetAlpha(1)
                btn:SetFrameStrata("HIGH")
                if btn.auiBackdrop then
                    btn.auiBackdrop:Hide()
                end
                btn:Show()

                for _, region in ipairs({btn:GetRegions()}) do
                    ResetRegion(region)
                end

                for _, child in ipairs({btn:GetChildren()}) do
                    if child then
                        if child.SetAlpha then child:SetAlpha(1) end
                        for _, region in ipairs({child:GetRegions()}) do
                            ResetRegion(region)
                        end
                    end
                end
            end
        end
    end
end)

-- =====================================================================
-- 4. SCANNER
-- =====================================================================
-- Kartenmarkierungen (Wegpunkte, Pins, Pfeile) gehoeren auf die Minimap, nicht in die Tasche.
-- 1) Pins von HereBeDragons (TomTom, HandyNotes, GatherMate, Questie ...)
-- 2) Namen mit typischen Begriffen
-- 3) eigene Ausnahmen aus den Einstellungen
local PIN_WORDS = { "waypoint", "wegpunkt", "tomtom", "arrow", "crazy", "hbd", "herebedragons", "pin", "poi", "dot",
                    "blip", "marker", "node", "note", "gathermate", "gatherer", "handynotes", "questie", "routes",
                    "corpse", "flightmap", "vignette", "minimapmarker" }

local function IsHBDPin(child)
    if not LibStub then return false end
    for _, lib in ipairs({ "HereBeDragons-Pins-2.0", "HereBeDragons-Pins-1.0" }) do
        local hbd = LibStub(lib, true)
        local list = hbd and (hbd.minimapPins or hbd.activeMinimapPins)
        if type(list) == "table" and list[child] ~= nil then return true end
    end
    return false
end

local function UserExcluded(n)
    local db = E.db.AUI and E.db.AUI.minimapBag
    local ex = db and db.exclude
    if type(ex) ~= "string" or ex == "" then return false end
    for word in string.gmatch(string.lower(ex), "[^,;%s]+") do
        if n:find(word, 1, true) then return true end
    end
    return false
end

local function IsMapMarker(child, n)
    if IsHBDPin(child) then return true end
    if UserExcluded(n) then return true end
    if n:find("libdbicon") then return false end          -- echte Addon-Knoepfe
    for _, w in ipairs(PIN_WORDS) do
        if n:find(w, 1, true) then return true end
    end
    -- sehr kleine Knoepfe ohne Namen-Hinweis sind fast immer Markierungen
    local w, h = child:GetSize()
    if w and h and w > 0 and w < 18 and h < 18 then return true end
    return false
end

-- Bereits eingesammelte Markierungen zurueck auf die Minimap geben
local function ReleaseButton(btn)
    for i = #buttons, 1, -1 do
        if buttons[i] == btn then table.remove(buttons, i) end
    end
    btn.isGrabbed = nil
    btn.auiReleased = true
    btn:SetParent(btn.auiOrigParent or Minimap)
    if btn.auiOrigPoints then
        btn:ClearAllPoints()
        for _, pt in ipairs(btn.auiOrigPoints) do pcall(btn.SetPoint, btn, unpack(pt)) end
    end
    if btn.auiOrigDragStart then btn:SetScript("OnDragStart", btn.auiOrigDragStart) end
    if btn.auiOrigDragStop then btn:SetScript("OnDragStop", btn.auiOrigDragStop) end
    btn:Show()
end

local function ReleaseMarkers()
    local changed = false
    for i = #buttons, 1, -1 do
        local b = buttons[i]
        local n = b and b:GetName() and string.lower(b:GetName()) or ""
        if b and IsMapMarker(b, n) then ReleaseButton(b); changed = true end
    end
    if changed and BagFrame and isBagOpen then UpdateBagLayout() end
end
AUI.MinimapBagReleaseMarkers = ReleaseMarkers

local function GrabMinimapButtons()
    local parentsToScan = { Minimap, _G.MinimapBackdrop, _G.MinimapCluster }
    local grabbedNew = false
    
    for _, parent in ipairs(parentsToScan) do
        if parent and parent.GetChildren then
            for _, child in ipairs({ parent:GetChildren() }) do
                if child and child:IsObjectType("Button") and not child.isGrabbed and not child.auiReleased then
                    local name = child:GetName()
                    local n = name and string.lower(name) or ""
                    
                    local isBadPortrait = n:find("character") or n:find("portrait") or n:find("player")
                    local isAddon = false
                    local isBlacklisted = false
                    
                    if n == "" or isBadPortrait then
                        isBlacklisted = true
                    else
                        if n:find("libdbicon") or n:find("minimapbutton") or n:find("wim") then
                            isAddon = true
                        else
                            for _, word in ipairs({"mail", "track", "zoom", "time", "garrison", "help", "feedback", "pin", "poi", "node", "note", "gathermate", "gatherer", "handynotes", "worldmap", "questieframe", "questienote", "queue", "lfg"}) do
                                if n:find(word) then isBlacklisted = true; break end
                            end
                        end
                    end
                    
                    if not isBlacklisted and IsMapMarker(child, n) then isBlacklisted = true; isAddon = false end
                    if (isAddon or not isBlacklisted) and child:GetNumRegions() > 0 and not ignoreList[n] then
                        child.isGrabbed = true
                        -- Ursprung merken (zum Zurueckgeben)
                        child.auiOrigParent = child:GetParent()
                        child.auiOrigPoints = {}
                        for i = 1, child:GetNumPoints() do child.auiOrigPoints[i] = { child:GetPoint(i) } end
                        child.auiOrigDragStart = child:GetScript("OnDragStart")
                        child.auiOrigDragStop = child:GetScript("OnDragStop")
                        child:SetScript("OnDragStart", nil)
                        child:SetScript("OnDragStop", nil)

                        if IconContainer then
                            child:SetParent(IconContainer)
                        end
                        child:Hide()

                        table.insert(buttons, child)
                        grabbedNew = true
                    end
                end
            end
        end
    end
    
    if grabbedNew and BagFrame and isBagOpen then 
        UpdateBagLayout() 
    end
end

-- =====================================================================
-- 5. INITIALISIERUNG
-- =====================================================================
function AUI:InitMinimapBag()
    BagButton = CreateFrame("Button", "AUI_MinimapBagButton", UIParent, "BackdropTemplate")
    BagButton:SetSize(32, 32)
    BagButton:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
    BagButton:SetTemplate("Default")
    BagButton:SetFrameStrata("MEDIUM")   -- unter Taschen & Dialogen
    BagButton:SetFrameLevel(50)

    BagButton.Text = BagButton:CreateFontString(nil, "OVERLAY")
    BagButton.Text:FontTemplate(E.media.normFont, 14, "OUTLINE")
    BagButton.Text:SetPoint("CENTER", BagButton, "CENTER", 0, 0)
    
    UpdateButtonSizeAndText()

    E:CreateMover(BagButton, "AUI_MinimapBagMover", L["A-UI Minimap Button"], nil, nil, nil, "ALL,SOLO")

    BagBackdrop = CreateFrame("Frame", "AUI_MinimapBagBackdrop", UIParent, "BackdropTemplate")
    BagBackdrop:SetTemplate("Transparent")
    BagBackdrop:Hide()
    BagBackdrop:SetFrameStrata("LOW")
    BagBackdrop:SetFrameLevel(1)

    BagFrame = CreateFrame("Frame", "AUI_MinimapBagFrame", UIParent)
    BagFrame:SetSize(38, 38)
    BagFrame:Hide()
    BagFrame:SetFrameStrata("HIGH")
    BagFrame:SetFrameLevel(10)

    IconContainer = CreateFrame("Frame", "AUI_MinimapBagIconContainer", BagFrame)
    IconContainer:SetAllPoints(BagFrame)
    IconContainer:Hide()
    IconContainer:SetFrameStrata("HIGH")
    IconContainer:SetFrameLevel(20)

    BagButton:SetScript("OnClick", function()
        if isBagOpen then
            isBagOpen = false
            BagBackdrop:Hide()
            BagFrame:Hide()
            IconContainer:Hide()
            reassertTicker:Hide()
            for _, btn in ipairs(buttons) do
                if btn then btn:Hide() end
            end
        else
            isBagOpen = true
            GrabMinimapButtons()
            BagBackdrop:Show()
            BagFrame:Show()
            IconContainer:Show()
            UpdateBagLayout()
            reassertTicker:Show()
        end
        UpdateButtonSizeAndText()
    end)

    GrabMinimapButtons()

    C_Timer.After(1, GrabMinimapButtons)
    C_Timer.After(3, GrabMinimapButtons)
    C_Timer.After(6, GrabMinimapButtons)

    local scanTicker = CreateFrame("Frame")
    scanTicker:SetScript("OnUpdate", function(self, elapsed)
        self.timer = (self.timer or 0) + elapsed
        if self.timer > 2 then
            GrabMinimapButtons()
            self.timer = 0
        end
    end)
end

SLASH_AUIBAG1 = "/auibag"
SlashCmdList.AUIBAG = function()
    print("|cff00ffd2A-UI|r Minimap-Tasche: " .. #buttons .. " Knoepfe")
    for _, b in ipairs(buttons) do
        local w, h = b:GetSize()
        print(string.format("  %s (%dx%d)", tostring(b:GetName() or "<ohne Namen>"), w or 0, h or 0))
    end
    print("  Ausnahme hinzufuegen: /ec -> A-UI -> Minimap Button Bag -> Ausnahmen")
end

function AUI:UpdateMinimapBagSettings()
    ReleaseMarkers()
    UpdateButtonSizeAndText()
    UpdateBagLayout()
end

-- =====================================================================
-- 6. MENÜ-INTEGRATION (DIREKT IM MODUL)
-- =====================================================================
local function InsertMinimapBagOptions()
    if not E.Options.args.AUI or not E.Options.args.AUI.args then return end

    E.Options.args.AUI.args.minimapBag = {
        type = "group",
        name = L["Minimap Button Bag"],
        order = 8,
        get = function(info) return E.db.AUI.minimapBag[info[#info]] end,
        set = function(info, value) 
            E.db.AUI.minimapBag[info[#info]] = value
            if AUI.UpdateMinimapBagSettings then AUI:UpdateMinimapBagSettings() end
        end,
        args = {
            header = {
                order = 1,
                type = "header",
                name = "|cff00ffd2" .. L["Minimap Button Bag"] .. "|r",
            },
            desc = {
                order = 2,
                type = "description",
                name = L["Manages minimap buttons in a clean, expandable bag."] .. "\n",
                fontSize = "medium",
            },
            gridHeader = { order = 10, type = "header", name = L["Size & Layout"] },
            iconSize = { order = 11, type = "range", name = L["Icon size"], min = 16, max = 48, step = 1 },
            spacing = { order = 12, type = "range", name = L["Spacing"], min = 0, max = 16, step = 1 },
            perLine = { order = 13, type = "range", name = L["Icons per row/column"], min = 1, max = 20, step = 1 },
            fill = { order = 14, type = "select", name = L["Fill"],
                values = function() return { ROWS = L["Row by row"], COLUMNS = L["Column by column"] } end },
            buttonSize = { order = 15, type = "range", name = L["Bag button size"], min = 16, max = 64, step = 1,
                disabled = function() return E.db.AUI.minimapBag.layoutMode == "BAR" end },
            barHeight = { order = 16, type = "range", name = L["Bar height"], min = 8, max = 40, step = 1,
                disabled = function() return E.db.AUI.minimapBag.layoutMode ~= "BAR" end },
            exclude = {
                order = 20, type = "input", width = "full",
                name = L["Exceptions (stay on the minimap)"],
                desc = L["Parts of button names, separated by commas. Use /auibag to list the collected buttons."],
            },
            layoutMode = {
                order = 3,
                type = "select",
                name = L["Layout Mode"],
                values = {
                    ["BUTTON"] = L["Button (Static)"],
                    ["BAR"] = L["Bar (With Arrow)"],
                },
            },
            textMode = {
                order = 4,
                type = "input",
                name = L["Button Text"],
                disabled = function() return E.db.AUI.minimapBag.layoutMode == "BAR" end,
            },
            orientation = {
                order = 5,
                type = "select",
                name = L["Expand Direction"],
                values = {
                    ["LEFT"] = L["Left"],
                    ["RIGHT"] = L["Right"],
                    ["UP"] = L["Up"],
                    ["DOWN"] = L["Down"],
                },
            },
            colorHeader = {
                order = 6,
                type = "header",
                name = L["Button Coloring"],
            },
            colorMode = {
                order = 7,
                type = "select",
                name = L["Color Mode"],
                values = {
                    ["DEFAULT"] = L["ElvUI Default (White)"],
                    ["AUI"] = L["A-UI Colors"],
                    ["CLASS"] = L["Class Colored"],
                    ["CUSTOM"] = L["Custom Color"],
                },
            },
            customColor = {
                order = 8,
                type = "color",
                name = L["Custom Color"],
                hasAlpha = false,
                disabled = function() return E.db.AUI.minimapBag.colorMode ~= "CUSTOM" end,
                get = function() 
                    local t = E.db.AUI.minimapBag.customColor 
                    return t.r, t.g, t.b, 1 
                end,
                set = function(_, r, g, b) 
                    E.db.AUI.minimapBag.customColor.r = r
                    E.db.AUI.minimapBag.customColor.g = g
                    E.db.AUI.minimapBag.customColor.b = b
                    AUI:UpdateMinimapBagSettings() 
                end,
            },
        },
    }
end

hooksecurefunc(AUI, "Initialize", function()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.minimapBag = E.db.AUI.minimapBag or {
        orientation = "LEFT",
        textMode = "MB",
        colorMode = "DEFAULT",
        customColor = { r = 1, g = 1, b = 1 },
        layoutMode = "BUTTON",
    }
    AUI:InitMinimapBag()
end)

hooksecurefunc(AUI, "InsertOptions", InsertMinimapBagOptions)