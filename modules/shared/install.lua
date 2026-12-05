local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local PI = E:GetModule('PluginInstaller')

local isRetail = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)

-- A-UI-Profiltransfer (Microbar: Knoepfe, Symbole, Farben, Tooltips) - wird beim Installieren importiert
AUI.DefaultTransferString = [[Tw1YUTXnuuBOMnDLZehBN6nUiBkqrnKLTtZJffJKFcyJOA5SkUidNHxPHWCgsqYroQl9QU2Fc(liizrx2c)jOVGafGUil1pGkjNxskbDZ0vCe5LhEUN75E1I)rZrYq2vNIi0Mjkfl279bjsfl64awS8Fg5(QJFt5H8NDCSceDrbWfUy8lJLxSpTVoe3F6vhFreGjOlIq6iiiAXhBT7MQEiUJbQZbkWzcvfGRXwg4gAq7KdoScaTZtT86b60l(uio5usGGvb8Q)Ku8(1eqQoH1RQ4TDdlE3)CefIvvfT6)SfTL6OycOYGTJbmR5WLQKvaPTtnhl3kejqb69Qk12kv1wXniKa9HO)pKoRJBSjBBM0TBvs3DTSB8raLxvw1OEAb9WecfxvWQNvg6Wbk1NXUSQa2Wc4TkR39qk7kVMsYVd)i)b(irtMadIwuKu2IrzcVHkIIchWIvD0b99J8TpCtuWLybJhYFO5sz)Q8AHdnJUkgc4nUhL5JOMjx2ZFIJ4OF5tF4d)9clSUtVYp9l(Cy6djBdIZyx94rLCl7(1C6vZXVMDgzPt3JVmjgt6tWjt9CYV9AnbU68bC4mo5Ta9oH2akKWlnigYF0SzL9o7hJ8PqOqYrbK4ERpoKG1DNXKie3m217wdKPr5nedsKkrOLyxknKV00QsgHBxR(MB50lDX3U8(PclCO9b0iVFexniKVAgPkZ6mkXxzMtkRv8Lvmgvr45y6s5HiZl9mUd8wfeJb8jhS35Pr5XFy(MPdYk2FT89DX917NiGIJCm6Dlt4yn3Z18zRo58CTC68voAofFkNtFIK4tOe1Gokb)hEnhu(iL2e(BByuOxSXR7dHKakKqY3XWPBIyjsGPlRH3ePvXCzFrRpzXXbmkfcueTNYA6hzn22OoLHHZADIBNo6EGz4vHaUBAIp7Fs6DtrERlxZMSLj01bMfJTWhsDl8hLRVTfSUGuQjvUal6sKHWaDqlL2ZmfsCNVuql7ekRAftSZb9UGScMnZ5lNhODavrPDE3tzN6FU6QBSWc3Z0P(X39U)AYKpB6u)8ZF(BMmzYTArOncJ1nj3BgJVv8QnVK(F0oC30(6WXgbFpG2hYTzRmFxvUB67(Amp7WXfMHSEv(9)IgRsr8At0wv6M(OeA68XBlTkPr2(BQV5tBODvLDqDgivquUw(V]]

local function IsAddonActive(id)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(id)
    elseif IsAddOnLoaded then
        return IsAddOnLoaded(id)
    end
    return false
end

-- Unterstuetzte ElvUI-Plugins (nur erwaehnt, wenn sie wirklich aktiv sind)
local function ActivePlugins()
    local list = {}
    local plugins = { { id = "ElvUI_EltreumUI", name = "Eltreum UI" }, { id = "ElvUI_NutsAndBolts", name = "Nuts & Bolts" } }
    if isRetail then table.insert(plugins, 2, { id = "ElvUI_WindTools", name = "WindTools" }) end
    for _, p in ipairs(plugins) do if IsAddonActive(p.id) then list[#list + 1] = p end end
    return list
end

-- =====================================================================
-- SEITE 1: BEGRÜSSUNG
-- =====================================================================
local function Step1()
    PluginInstallFrame.SubTitle:Show()
    PluginInstallFrame.SubTitle:SetText(L["Welcome to A-UI"])
    
    PluginInstallFrame.Desc1:Show()
    PluginInstallFrame.Desc1:SetText(L["Thank you for choosing A-UI!"])
    
    PluginInstallFrame.Desc2:Show()
    PluginInstallFrame.Desc2:SetText(L["This short setup configures your interface with the A-UI layout."])
    
    PluginInstallFrame.Desc3:Show()
    PluginInstallFrame.Desc3:SetText(L["Click 'Continue' below to proceed, or 'Close' to abort."])
    
    PluginInstallFrame.Option1:Hide()
    PluginInstallFrame.Option2:Hide()
    PluginInstallFrame.Option3:Hide()
    PluginInstallFrame.Option4:Hide()
end

-- =====================================================================
-- SEITE 2: PLUGIN-CHECKER
-- =====================================================================
local function Step2()
    PluginInstallFrame.SubTitle:Show()
    PluginInstallFrame.SubTitle:SetText(L["System and Plugin Check"])
    
    PluginInstallFrame.Desc1:Show()
    PluginInstallFrame.Desc1:SetText(L["These ElvUI plugins are active; A-UI also applies matching settings for them:"])

    local statusText = ""
    for _, p in ipairs(ActivePlugins()) do
        statusText = statusText .. "|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t |cff00ff00" .. p.name .. "|r\n"
    end

    PluginInstallFrame.Desc2:Show()
    PluginInstallFrame.Desc2:SetText(statusText)

    PluginInstallFrame.Desc3:Hide()
    
    PluginInstallFrame.Option1:Hide()
    PluginInstallFrame.Option2:Hide()
end

-- =====================================================================
-- SEITE 3: DAS SMARTE LAYOUT
-- =====================================================================
local function InstallLayout()
    local hasEltruism = IsAddonActive("ElvUI_EltreumUI")
    local hasWindTools = isRetail and IsAddonActive("ElvUI_WindTools")
    local hasNutsAndBolts = IsAddonActive("ElvUI_NutsAndBolts")
    
    -- =====================================================================
    -- 1. DATATEXT PANELS ERSCHAFFEN (ACCOUNTWEIT / GLOBAL)
    -- =====================================================================
    E.global.datatexts = E.global.datatexts or {}
    E.global.datatexts.customPanels = E.global.datatexts.customPanels or {}
    
    -- Panel: A-UI_Bot-Mid_L (2 Slots)
    if not E.global.datatexts.customPanels["A-UI_Bot-Mid_L"] then
        E.global.datatexts.customPanels["A-UI_Bot-Mid_L"] = {
            ["name"] = "A-UI_Bot-Mid_L",
            ["numPoints"] = 2,
            ["width"] = 440,
            ["height"] = 24,
            ["frameStrata"] = "LOW",
            ["frameLevel"] = 1,
            ["backdrop"] = false,
            ["panelTransparency"] = false,
            ["fonts"] = {
                ["enable"] = true,
                ["fontOutline"] = "SHADOWOUTLINE",
                ["fontSize"] = 14,
            },
            ["border"] = false,
        }
    end

    -- Panel: A-UI_Bot-Mid_R (2 Slots)
    if not E.global.datatexts.customPanels["A-UI_Bot-Mid_R"] then
        E.global.datatexts.customPanels["A-UI_Bot-Mid_R"] = {
            ["name"] = "A-UI_Bot-Mid_R",
            ["numPoints"] = 2,
            ["width"] = 440,
            ["height"] = 24,
            ["frameStrata"] = "LOW",
            ["frameLevel"] = 1,
            ["backdrop"] = false,
            ["panelTransparency"] = false,
            ["fonts"] = {
                ["enable"] = true,
                ["fontOutline"] = "SHADOWOUTLINE",
                ["fontSize"] = 14,
            },
            ["border"] = false,
        }
    end

    -- Panel: A-UI_Bot-Mid_Time (1 Slot)
    if not E.global.datatexts.customPanels["A-UI_Bot-Mid_Time"] then
        E.global.datatexts.customPanels["A-UI_Bot-Mid_Time"] = {
            ["name"] = "A-UI_Bot-Mid_Time",
            ["numPoints"] = 1,
            ["width"] = 100,
            ["height"] = 20,
            ["frameStrata"] = "LOW",
            ["frameLevel"] = 1,
            ["backdrop"] = false,
            ["panelTransparency"] = false,
            ["fonts"] = {
                ["enable"] = true,
                ["fontOutline"] = "SHADOWOUTLINE",
                ["fontSize"] = 26,
            },
            ["border"] = false,
        }
    end

    -- Panel: A-UI_Bot-R (4 Slots)
    if not E.global.datatexts.customPanels["A-UI_Bot-R"] then
        E.global.datatexts.customPanels["A-UI_Bot-R"] = {
            ["name"] = "A-UI_Bot-R",
            ["numPoints"] = 4,
            ["width"] = 457,
            ["height"] = 24,
            ["frameStrata"] = "LOW",
            ["frameLevel"] = 1,
            ["backdrop"] = false,
            ["panelTransparency"] = false,
            ["fonts"] = {
                ["enable"] = true,
                ["fontOutline"] = "SHADOWOUTLINE",
                ["fontSize"] = 14,
            },
            ["border"] = false,
        }
    end

    -- Panel: A-UI_MM (Koordinaten an der Minimap, 1 Slot)
    if not E.global.datatexts.customPanels["A-UI_MM"] then
        local base = (G and G.datatexts and G.datatexts.newPanelInfo) and E:CopyTable({}, G.datatexts.newPanelInfo) or {}
        base.name = "A-UI_MM"
        base.numPoints = 1
        base.width = 222
        base.height = base.height or 23
        base.frameStrata = "HIGH"
        base.frameLevel = base.frameLevel or 1
        base.backdrop = false
        base.border = false
        base.panelTransparency = false
        base.fonts = base.fonts or {}
        base.fonts.enable = true
        base.fonts.font = "Wildu"
        E.global.datatexts.customPanels["A-UI_MM"] = base
    end

    -- =====================================================================
    -- 2. PROFIL-EXPORT BEFÜLLUNG (Stand: aktuelles A-UI Profil)
    -- S() legt fehlende Untertabellen selbst an, damit kein Eintrag an einem nil scheitert.
    -- =====================================================================
    local function S(root, ...)
        local n = select("#", ...)
        local t = root
        for i = 1, n - 2 do
            local k = select(i, ...)
            if type(t[k]) ~= "table" then t[k] = {} end
            t = t[k]
        end
        t[select(n - 1, ...)] = select(n, ...)
    end

    -- 2a. Accountweite Einstellungen (Datatext-Panels und Datatexte)
    for _, name in ipairs({ "A-UI_Bot-Mid_L", "A-UI_Bot-Mid_R", "A-UI_Bot-Mid_Time", "A-UI_Bot-R" }) do
        S(E.global, "datatexts", "customPanels", name, "backdrop", false)
        S(E.global, "datatexts", "customPanels", name, "border", false)
        S(E.global, "datatexts", "customPanels", name, "fonts", "enable", true)
        S(E.global, "datatexts", "customPanels", name, "fonts", "fontOutline", "SHADOWOUTLINE")
        S(E.global, "datatexts", "customPanels", name, "name", name)
    end
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_L", "fonts", "fontSize", 14)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_L", "height", 24)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_L", "numPoints", 2)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_L", "width", 440)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_R", "fonts", "fontSize", 14)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_R", "height", 24)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_R", "numPoints", 2)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_R", "width", 440)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_Time", "fonts", "fontSize", 26)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_Time", "height", 20)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_Time", "numPoints", 1)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-Mid_Time", "width", 100)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-R", "fonts", "fontSize", 14)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-R", "height", 24)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-R", "numPoints", 4)
    S(E.global, "datatexts", "customPanels", "A-UI_Bot-R", "width", 457)
    -- Panel an der Minimap (Koordinaten)
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "backdrop", false)
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "border", false)
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "fonts", "enable", true)
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "fonts", "font", "Wildu")
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "frameStrata", "HIGH")
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "name", "A-UI_MM")
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "numPoints", 1)
    S(E.global, "datatexts", "customPanels", "A-UI_MM", "width", 222)

    S(E.global, "datatexts", "settings", "Bags", "NoLabel", true)
    S(E.global, "datatexts", "settings", "Bags", "includeReagents", true)
    S(E.global, "datatexts", "settings", "Gold", "goldCoins", false)
    S(E.global, "datatexts", "settings", "System", "latency", "HOME")

    -- 2b. Charakter-Einstellungen (E.private, wirken nach dem Reload am Ende des Installers)
    -- ElvUI-Taschen nur abschalten, wenn Baganator die Taschen uebernimmt
    if IsAddonActive("Baganator") then S(E.private, "bags", "enable", false) end
    S(E.private, "general", "blizzardFontSize", true)
    S(E.private, "general", "minimap", "hideTracking", true)
    S(E.private, "general", "nameplateFontSize", 18)
    S(E.private, "general", "nameplateLargeFontSize", 22)
    S(E.private, "general", "noFontScale", true)
    S(E.private, "general", "replaceCombatText", true)
    S(E.private, "skins", "blizzard", "bgscore", false)
    S(E.private, "skins", "parchmentRemoverEnable", true)
    S(E.private, "theme", "default")
    -- ElvUIs eigener Installer gilt damit als erledigt
    S(E.private, "install_complete", E.version)

    -- 2b2. A-UI-Profiltransfer (Microbar) zuerst uebernehmen; die Profilwerte danach ergaenzen ihn
    if AUI.DecodeProfileString then
        local mb = AUI:DecodeProfileString(AUI.DefaultTransferString)
        if mb then
            E.db.AUI = E.db.AUI or {}
            E.db.AUI.microbar = mb
        end
    end

    -- 2c. ElvUI-Profil (Stand: A-UI 1.6.0)

    -- AKTIONSLEISTEN
    S(E.db, "actionbar", "bar1", "buttonSize", 38)
    S(E.db, "actionbar", "bar1", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar13", "buttonSize", 39)
    S(E.db, "actionbar", "bar13", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar13", "enabled", true)
    S(E.db, "actionbar", "bar13", "mouseover", true)
    S(E.db, "actionbar", "bar2", "buttonSize", 38)
    S(E.db, "actionbar", "bar2", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar2", "buttonsPerRow", 6)
    S(E.db, "actionbar", "bar2", "enabled", true)
    S(E.db, "actionbar", "bar2", "mouseover", true)
    S(E.db, "actionbar", "bar2", "visibility", "[petbattle] hide; show")
    S(E.db, "actionbar", "bar3", "buttonSize", 39)
    S(E.db, "actionbar", "bar3", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar3", "buttons", 12)
    S(E.db, "actionbar", "bar3", "buttonsPerRow", 12)
    S(E.db, "actionbar", "bar3", "mouseover", true)
    S(E.db, "actionbar", "bar3", "visibility", "[petbattle] hide; show")
    S(E.db, "actionbar", "bar4", "mouseover", true)
    S(E.db, "actionbar", "bar4", "visibility", "[petbattle] hide; show")
    S(E.db, "actionbar", "bar5", "buttonSize", 38)
    S(E.db, "actionbar", "bar5", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar5", "buttons", 12)
    S(E.db, "actionbar", "bar5", "mouseover", true)
    S(E.db, "actionbar", "bar5", "visibility", "[petbattle] hide; show")
    S(E.db, "actionbar", "bar6", "buttonSize", 38)
    S(E.db, "actionbar", "bar6", "buttonSpacing", 1)
    S(E.db, "actionbar", "bar6", "enabled", true)
    S(E.db, "actionbar", "bar6", "paging", "DRUID", "[bonusbar:1] 13; [bonusbar:3] 14; 6")
    S(E.db, "actionbar", "bar6", "visibility", "[petbattle] hide; show")
    S(E.db, "actionbar", "barPet", "buttonSize", 28)
    S(E.db, "actionbar", "barPet", "buttonsPerRow", 10)
    S(E.db, "actionbar", "extraActionButton", "clean", true)
    S(E.db, "actionbar", "extraActionButton", "scale", 0.97)
    S(E.db, "actionbar", "flashAnimation", true)
    S(E.db, "actionbar", "font", "Expressway")
    S(E.db, "actionbar", "microbar", "buttonHeight", 20)
    S(E.db, "actionbar", "microbar", "buttonSize", 23)
    S(E.db, "actionbar", "microbar", "buttonSpacing", 3)
    S(E.db, "actionbar", "microbar", "keepSizeRatio", true)
    S(E.db, "actionbar", "stanceBar", "buttonSpacing", 1)
    S(E.db, "actionbar", "stanceBar", "point", "BOTTOMLEFT")
    S(E.db, "actionbar", "transparent", true)
    S(E.db, "actionbar", "vehicleExitButton", "size", 31)

    -- AUREN
    S(E.db, "auras", "buffs", "countFont", "Expressway")
    S(E.db, "auras", "buffs", "countFontSize", 14)
    S(E.db, "auras", "buffs", "size", 40)
    S(E.db, "auras", "buffs", "smoothbars", true)
    S(E.db, "auras", "debuffs", "countFont", "Expressway")
    S(E.db, "auras", "debuffs", "countFontSize", 14)
    S(E.db, "auras", "debuffs", "size", 40)

    -- TASCHEN
    S(E.db, "bags", "bagSize", 40)
    S(E.db, "bags", "bagWidth", 660)
    S(E.db, "bags", "bankCombined", true)
    S(E.db, "bags", "bankSize", 36)
    S(E.db, "bags", "countFont", "Expressway")
    S(E.db, "bags", "countFontSize", 14)
    S(E.db, "bags", "itemLevelCustomColorEnable", true)
    S(E.db, "bags", "itemLevelFont", "Expressway")
    S(E.db, "bags", "itemLevelFontSize", 14)
    S(E.db, "bags", "junkDesaturate", true)
    S(E.db, "bags", "junkIcon", true)
    S(E.db, "bags", "moneyCoins", false)
    S(E.db, "bags", "moneyFormat", "BLIZZARD")
    S(E.db, "bags", "scrapIcon", true)
    S(E.db, "bags", "split", "bag5", true)
    S(E.db, "bags", "split", "bagSpacing", 7)
    S(E.db, "bags", "split", "bank", true)
    S(E.db, "bags", "split", "player", true)
    S(E.db, "bags", "transparent", true)
    S(E.db, "bags", "vendorGrays", "details", true)
    S(E.db, "bags", "vendorGrays", "enable", true)

    -- CHAT
    S(E.db, "chat", "copyChatLines", true)
    S(E.db, "chat", "editBoxPosition", "ABOVE_CHAT")
    S(E.db, "chat", "fadeTabsNoBackdrop", false)
    S(E.db, "chat", "font", "Expressway")
    S(E.db, "chat", "fontSize", 14)
    S(E.db, "chat", "historySize", 500)
    S(E.db, "chat", "lfgIcons", false)
    S(E.db, "chat", "panelHeight", 236)
    S(E.db, "chat", "panelTabBackdrop", true)
    S(E.db, "chat", "panelWidth", 472)
    S(E.db, "chat", "tabFont", "Expressway")
    S(E.db, "chat", "tabFontSize", 14)
    S(E.db, "chat", "tabSelector", "BOX")
    S(E.db, "chat", "tabSelectorColor", "b", 0.82)
    S(E.db, "chat", "tabSelectorColor", "g", 0.51)
    S(E.db, "chat", "tabSelectorColor", "r", 0.09)
    S(E.db, "chat", "timeStampFormat", "%H:%M ")

    -- CONVERTPAGES
    S(E.db, "convertPages", true)

    -- DATENLEISTEN
    S(E.db, "databars", "azerite", "enable", false)
    S(E.db, "databars", "customTexture", true)
    S(E.db, "databars", "experience", "font", "Wildu")
    S(E.db, "databars", "experience", "fontOutline", "SHADOWOUTLINE")
    S(E.db, "databars", "experience", "frameStrata", "HIGH")
    S(E.db, "databars", "experience", "height", 24)
    S(E.db, "databars", "experience", "showBubbles", true)
    S(E.db, "databars", "experience", "showLevel", true)
    S(E.db, "databars", "experience", "textFormat", "CURPERCREM")
    S(E.db, "databars", "experience", "width", 330)
    S(E.db, "databars", "petExperience", "font", "Wildu")
    S(E.db, "databars", "petExperience", "fontOutline", "SHADOWOUTLINE")
    S(E.db, "databars", "petExperience", "fontSize", 10)
    S(E.db, "databars", "petExperience", "height", 15)
    S(E.db, "databars", "petExperience", "textFormat", "CURPERCREM")
    S(E.db, "databars", "petExperience", "width", 266)
    S(E.db, "databars", "reputation", "enable", true)
    S(E.db, "databars", "reputation", "font", "Wildu")
    S(E.db, "databars", "reputation", "fontOutline", "SHADOWOUTLINE")
    S(E.db, "databars", "reputation", "fontSize", 10)
    S(E.db, "databars", "reputation", "height", 24)
    S(E.db, "databars", "reputation", "textFormat", "CURPERCREM")
    S(E.db, "databars", "reputation", "width", 330)
    S(E.db, "databars", "statusbar", "Minimalist")
    S(E.db, "databars", "threat", "enable", false)
    S(E.db, "databars", "threat", "height", 24)
    S(E.db, "databars", "threat", "width", 472)

    -- INFOTEXTE
    S(E.db, "datatexts", "font", "Expressway")
    S(E.db, "datatexts", "fontSize", 14)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_L", 1, "LDB_WIM")
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_L", 2, "Durability")
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_L", "battleground", false)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_L", "enable", true)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_R", 1, "Friends")
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_R", 2, "Guild")
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_R", "battleground", false)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_R", "enable", true)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_Time", 1, "Time")
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_Time", "battleground", false)
    S(E.db, "datatexts", "panels", "A-UI_Bot-Mid_Time", "enable", true)
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", 1, "System")
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", 2, "A-UI")
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", 3, "Bags")
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", 4, "Gold")
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", "battleground", false)
    S(E.db, "datatexts", "panels", "A-UI_Bot-R", "enable", true)
    S(E.db, "datatexts", "panels", "A-UI_MM", 1, "Coords")
    S(E.db, "datatexts", "panels", "A-UI_MM", "battleground", false)
    S(E.db, "datatexts", "panels", "A-UI_MM", "enable", true)
    S(E.db, "datatexts", "panels", "LeftChatDataPanel", 3, "QuickJoin")
    S(E.db, "datatexts", "panels", "LeftChatDataPanel", "enable", false)
    S(E.db, "datatexts", "panels", "LeftChatDataPanel", "panelTransparency", true)
    S(E.db, "datatexts", "panels", "MinimapPanel", "enable", false)
    S(E.db, "datatexts", "panels", "RightChatDataPanel", "enable", false)
    S(E.db, "datatexts", "panels", "RightChatDataPanel", "panelTransparency", true)

    -- ALLGEMEIN
    S(E.db, "general", "addonCompartment", "hide", true)
    S(E.db, "general", "autoTrackReputation", true)
    S(E.db, "general", "backdropfadecolor", "b", 0.054)
    S(E.db, "general", "backdropfadecolor", "g", 0.054)
    S(E.db, "general", "backdropfadecolor", "r", 0.054)
    S(E.db, "general", "bottomPanelSettings", "height", 26)
    S(E.db, "general", "font", "Expressway")
    S(E.db, "general", "fontSize", 14)
    S(E.db, "general", "fontStyle", "SHADOW")
    S(E.db, "general", "fonts", "cooldown", "outline", "SHADOW")
    S(E.db, "general", "minimap", "icons", "mail", "xOffset", -3)
    S(E.db, "general", "minimap", "icons", "mail", "yOffset", -3)
    S(E.db, "general", "minimap", "resetZoom", "enable", true)
    S(E.db, "general", "minimap", "resetZoom", "time", 10)
    S(E.db, "general", "minimap", "size", 220)
    S(E.db, "general", "objectiveFrameAutoHide", false)
    S(E.db, "general", "objectiveFrameHeight", 400)
    S(E.db, "general", "smoothingAmount", 0.5)
    S(E.db, "general", "talkingHeadFrameScale", 1)
    S(E.db, "general", "totems", "growthDirection", "HORIZONTAL")
    S(E.db, "general", "totems", "size", 50)
    S(E.db, "general", "totems", "spacing", 8)

    -- ANKERPUNKTE
    S(E.db, "movers", "AUI_AutoBar_bandagesMover", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-478,28")
    S(E.db, "movers", "AUI_AutoBar_buffFoodMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-577,28")
    S(E.db, "movers", "AUI_AutoBar_campingMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-676,28")
    S(E.db, "movers", "AUI_AutoBar_drinkMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-511,28")
    S(E.db, "movers", "AUI_AutoBar_flasksMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-544,28")
    S(E.db, "movers", "AUI_AutoBar_foodMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-610,28")
    S(E.db, "movers", "AUI_AutoBar_openableMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-708,28")
    S(E.db, "movers", "AUI_AutoBar_potionsMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-643,28")
    S(E.db, "movers", "AUI_AutoBar_recipesMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-741,28")
    S(E.db, "movers", "AUI_BuffBarMover", "TOP,ElvUIParent,TOP,0,0")
    S(E.db, "movers", "AUI_Cooldowns_barsMover", "TOP,UIParent,TOP,-403,-502")
    S(E.db, "movers", "AUI_Cooldowns_buffsMover", "BOTTOM,UIParent,BOTTOM,0,421")
    S(E.db, "movers", "AUI_Cooldowns_essentialMover", "BOTTOM,UIParent,BOTTOM,0,462")
    S(E.db, "movers", "AUI_Cooldowns_utilityMover", "BOTTOM,UIParent,BOTTOM,0,392")
    S(E.db, "movers", "AUI_MicrobarMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,0,0")
    S(E.db, "movers", "AUI_MinimapBagMover", "TOPRIGHT,UIParent,TOPRIGHT,-4,-227")
    S(E.db, "movers", "AdditionalPowerMover", "BOTTOM,UIParent,BOTTOM,-258,517")
    S(E.db, "movers", "AddonCompartmentMover", "TOPRIGHT,UIParent,TOPRIGHT,-4,-250")
    S(E.db, "movers", "AlertFrameMover", "TOP,ElvUIParent,TOP,0,-20")
    S(E.db, "movers", "ArenaHeaderMover", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-329,374")
    S(E.db, "movers", "BNETMover", "TOPRIGHT,UIParent,TOPRIGHT,-781,-4")
    S(E.db, "movers", "BelowMinimapContainerMover", "TOPRIGHT,ElvUIParent,TOPRIGHT,-41,-247")
    S(E.db, "movers", "BossHeaderMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-303,309")
    S(E.db, "movers", "BuffsMover", "TOPRIGHT,UIParent,TOPRIGHT,-225,-4")
    S(E.db, "movers", "ClassBarMover", "BOTTOM,ElvUIParent,BOTTOM,-400,559")
    S(E.db, "movers", "DTPanelA-UI_Bot-Mid_LMover", "BOTTOM,ElvUIParent,BOTTOM,-600,0")
    S(E.db, "movers", "DTPanelA-UI_Bot-Mid_RMover", "BOTTOM,ElvUIParent,BOTTOM,600,0")
    S(E.db, "movers", "DTPanelA-UI_Bot-Mid_TimeMover", "BOTTOM,ElvUIParent,BOTTOM,0,0")
    S(E.db, "movers", "DTPanelA-UI_Bot-RMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-4,0")
    S(E.db, "movers", "DTPanelA-UI_MMMover", "TOPRIGHT,UIParent,TOPRIGHT,-4,-203")
    S(E.db, "movers", "DebuffsMover", "TOPRIGHT,ElvUIParent,TOPRIGHT,-227,-171")
    S(E.db, "movers", "DurabilityFrameMover", "TOPLEFT,ElvUIParent,TOPLEFT,141,-4")
    S(E.db, "movers", "ElvAB_1", "BOTTOM,UIParent,BOTTOM,0,280")
    S(E.db, "movers", "ElvAB_13", "BOTTOMLEFT,UIParent,BOTTOMLEFT,4,266")
    S(E.db, "movers", "ElvAB_2", "BOTTOM,ElvUIParent,BOTTOM,345,280")
    S(E.db, "movers", "ElvAB_3", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-4,266")
    S(E.db, "movers", "ElvAB_4", "RIGHT,ElvUIParent,RIGHT,-4,0")
    S(E.db, "movers", "ElvAB_5", "BOTTOM,ElvUIParent,BOTTOM,-345,280")
    S(E.db, "movers", "ElvAB_6", "BOTTOM,UIParent,BOTTOM,0,318")
    S(E.db, "movers", "ElvUF_AssistMover", "BOTTOM,UIParent,BOTTOM,-418,127")
    S(E.db, "movers", "ElvUF_FocusCastbarMover", "BOTTOM,UIParent,BOTTOM,312,429")
    S(E.db, "movers", "ElvUF_FocusMover", "BOTTOM,ElvUIParent,BOTTOM,335,452")
    S(E.db, "movers", "ElvUF_PartyMover", "BOTTOMLEFT,UIParent,BOTTOMLEFT,778,26")
    S(E.db, "movers", "ElvUF_PetCastbarMover", "TOPLEFT,ElvUF_Pet,BOTTOMLEFT,0,-1")
    S(E.db, "movers", "ElvUF_PetMover", "BOTTOM,UIParent,BOTTOM,-400,447")
    S(E.db, "movers", "ElvUF_PlayerCastbarMover", "BOTTOM,ElvUIParent,BOTTOM,-400,485")
    S(E.db, "movers", "ElvUF_PlayerMover", "BOTTOM,ElvUIParent,BOTTOM,-400,519")
    S(E.db, "movers", "ElvUF_Raid1Mover", "BOTTOM,UIParent,BOTTOM,-274,26")
    S(E.db, "movers", "ElvUF_Raid2Mover", "BOTTOMLEFT,UIParent,BOTTOMLEFT,778,26")
    S(E.db, "movers", "ElvUF_Raid3Mover", "BOTTOMLEFT,UIParent,BOTTOMLEFT,778,26")
    S(E.db, "movers", "ElvUF_TankMover", "BOTTOM,UIParent,BOTTOM,-418,192")
    S(E.db, "movers", "ElvUF_TargetCastbarMover", "BOTTOM,ElvUIParent,BOTTOM,400,485")
    S(E.db, "movers", "ElvUF_TargetMover", "BOTTOM,ElvUIParent,BOTTOM,400,519")
    S(E.db, "movers", "ElvUF_TargetTargetMover", "BOTTOM,UIParent,BOTTOM,476,452")
    S(E.db, "movers", "ElvUF_TargetTargetTargetMover", "BOTTOM,ElvUIParent,BOTTOM,476,430")
    S(E.db, "movers", "ElvUIBagMover", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-4,264")
    S(E.db, "movers", "ElvUIBankMover", "BOTTOMLEFT,UIParent,BOTTOMLEFT,4,266")
    S(E.db, "movers", "ExperienceBarMover", "BOTTOM,ElvUIParent,BOTTOM,-215,0")
    S(E.db, "movers", "GMMover", "TOPLEFT,ElvUIParent,TOPLEFT,251,-5")
    S(E.db, "movers", "LeftChatMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,4,28")
    S(E.db, "movers", "LootFrameMover", "TOPLEFT,ElvUIParent,TOPLEFT,419,-187")
    S(E.db, "movers", "LossControlMover", "TOP,UIParent,TOP,0,-238")
    S(E.db, "movers", "MicrobarMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,4,1")
    S(E.db, "movers", "MinimapMover", "TOPRIGHT,ElvUIParent,TOPRIGHT,-3,-3")
    S(E.db, "movers", "MirrorTimer1Mover", "TOP,ElvUIParent,TOP,-1,-96")
    S(E.db, "movers", "ObjectiveFrameMover", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-42,309")
    S(E.db, "movers", "PetAB", "BOTTOM,UIParent,BOTTOM,83,357")
    S(E.db, "movers", "PetExperienceBarMover", "BOTTOM,UIParent,BOTTOM,0,258")
    S(E.db, "movers", "PlayerPowerBarMover", "BOTTOM,UIParent,BOTTOM,-400,505")
    S(E.db, "movers", "ReputationBarMover", "BOTTOM,ElvUIParent,BOTTOM,214,0")
    S(E.db, "movers", "RightChatMover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-4,28")
    S(E.db, "movers", "ShardTransferMover", "BOTTOMLEFT,UIParent,BOTTOMLEFT,4,336")
    S(E.db, "movers", "ShiftAB", "BOTTOM,ElvUIParent,BOTTOM,-149,356")
    S(E.db, "movers", "TargetPowerBarMover", "BOTTOM,ElvUIParent,BOTTOM,400,504")
    S(E.db, "movers", "ThreatBarMover", "BOTTOM,UIParent,BOTTOM,487,58")
    S(E.db, "movers", "TooltipMover", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-4,308")
    S(E.db, "movers", "TotemTrackerMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,477,25")
    S(E.db, "movers", "VehicleLeaveButton", "BOTTOM,UIParent,BOTTOM,214,247")

    -- NAMENSPLAKETTEN
    S(E.db, "nameplates", "colors", "selection", 0, "b", 0.25)
    S(E.db, "nameplates", "colors", "selection", 0, "g", 0.25)
    S(E.db, "nameplates", "colors", "selection", 0, "r", 0.78)
    S(E.db, "nameplates", "colors", "selection", 2, "b", 0.36)
    S(E.db, "nameplates", "colors", "selection", 2, "g", 0.76)
    S(E.db, "nameplates", "colors", "selection", 2, "r", 0.85)
    S(E.db, "nameplates", "colors", "selection", 3, "b", 0.3)
    S(E.db, "nameplates", "colors", "selection", 3, "g", 0.67)
    S(E.db, "nameplates", "colors", "selection", 3, "r", 0.29)
    S(E.db, "nameplates", "colors", "threat", "badColor", "b", 0.25)
    S(E.db, "nameplates", "colors", "threat", "badColor", "g", 0.25)
    S(E.db, "nameplates", "colors", "threat", "badColor", "r", 0.78)
    S(E.db, "nameplates", "colors", "threat", "goodColor", "b", 0.3)
    S(E.db, "nameplates", "colors", "threat", "goodColor", "g", 0.67)
    S(E.db, "nameplates", "colors", "threat", "goodColor", "r", 0.29)
    S(E.db, "nameplates", "colors", "threat", "goodTransition", "b", 0.36)
    S(E.db, "nameplates", "colors", "threat", "goodTransition", "g", 0.76)
    S(E.db, "nameplates", "colors", "threat", "goodTransition", "r", 0.85)
    S(E.db, "nameplates", "font", "Expressway")
    S(E.db, "nameplates", "threat", "badScale", 1.5)
    S(E.db, "nameplates", "threat", "beingTankedByPet", false)
    S(E.db, "nameplates", "threat", "goodScale", 1.05)
    S(E.db, "nameplates", "threat", "indicator", true)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "buffs", "countFontSize", 18)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "castbar", "iconPosition", "LEFT")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "castbar", "showIcon", false)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "debuffs", "attachTo", "BUFFS")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "eliteIcon", "enable", true)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "eliteIcon", "position", "LEFT")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "eliteIcon", "xOffset", -4)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "eliteIcon", "yOffset", 1)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "health", "text", "format", "[perhp<%]")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "health", "width", 160)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "level", "fontSize", 12)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "level", "xOffset", 7)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "level", "yOffset", -21)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "name", "format", "[reactioncolor][name:abbrev:short]")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "name", "xOffset", -7)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "name", "yOffset", -8)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "smartAuraPosition", "FLUID_DEBUFFS_ON_BUFFS")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "enable", true)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "fontSize", 12)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "format", "[threat]")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "position", "TOPLEFT")
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "xOffset", -3)
    S(E.db, "nameplates", "units", "ENEMY_NPC", "title", "yOffset", -21)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "buffs", "countFontSize", 18)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "health", "height", 14)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "health", "text", "format", "[perhp<%]")
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "health", "width", 160)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "name", "format", "[namecolor][name][realm:dash]")
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "portrait", "classicon", false)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "portrait", "enable", true)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "portrait", "position", "LEFT")
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "portrait", "xOffset", 0)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "portrait", "yOffset", 0)
    S(E.db, "nameplates", "units", "ENEMY_PLAYER", "title", "format", "[namecolor][guild:brackets]")
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "buffs", "countFontSize", 18)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "castbar", "smoothbars", true)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "health", "height", 14)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "health", "text", "format", "[perhp<%]")
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "health", "width", 140)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "name", "format", "[namecolor][name]")
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "power", "enable", true)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "title", "enable", true)
    S(E.db, "nameplates", "units", "FRIENDLY_NPC", "title", "format", "[namecolor][npctitle:brackets]")
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "buffs", "countFontSize", 18)
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "health", "height", 14)
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "health", "text", "format", "[perhp<%]")
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "name", "format", "[namecolor][name:title][realm:dash]")
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "pvpindicator", "enable", true)
    S(E.db, "nameplates", "units", "FRIENDLY_PLAYER", "title", "format", "[namecolor][guild:brackets]")
    S(E.db, "nameplates", "units", "PLAYER", "health", "smoothbars", true)
    S(E.db, "nameplates", "units", "PLAYER", "name", "enable", true)
    S(E.db, "nameplates", "units", "PLAYER", "visibility", "showAlways", true)
    S(E.db, "nameplates", "visibility", "showAll", false)

    -- TOOLTIP
    S(E.db, "tooltip", "allowTagFaction", true)
    S(E.db, "tooltip", "allowTagPVP", true)
    S(E.db, "tooltip", "alwaysShowRealm", true)
    S(E.db, "tooltip", "font", "Expressway")
    S(E.db, "tooltip", "gender", true)
    S(E.db, "tooltip", "headerFont", "Expressway")
    S(E.db, "tooltip", "headerFontSize", 14)
    S(E.db, "tooltip", "healthBar", "font", "Expressway")
    S(E.db, "tooltip", "healthBar", "short", true)
    S(E.db, "tooltip", "itemCount", "bank", true)
    S(E.db, "tooltip", "itemCount", "stack", true)
    S(E.db, "tooltip", "itemQuality", true)
    S(E.db, "tooltip", "showElvUIUsers", true)
    S(E.db, "tooltip", "smallTextFontSize", 14)
    S(E.db, "tooltip", "textFontSize", 14)

    -- EINHEITENFENSTER
    S(E.db, "unitframe", "colors", "auraBarBuff", "b", 0.1)
    S(E.db, "unitframe", "colors", "auraBarBuff", "g", 0.1)
    S(E.db, "unitframe", "colors", "auraBarBuff", "r", 0.1)
    S(E.db, "unitframe", "colors", "castColor", "a", 1)
    S(E.db, "unitframe", "colors", "castColor", "b", 0.1)
    S(E.db, "unitframe", "colors", "castColor", "g", 0.1)
    S(E.db, "unitframe", "colors", "castColor", "r", 0.1)
    S(E.db, "unitframe", "colors", "classbackdrop", true)
    S(E.db, "unitframe", "colors", "disconnected", "b", 0.65098041296005)
    S(E.db, "unitframe", "colors", "disconnected", "g", 0.74901962280273)
    S(E.db, "unitframe", "colors", "disconnected", "r", 0.83921575546265)
    S(E.db, "unitframe", "colors", "frameGlow", "mainGlow", "class", true)
    S(E.db, "unitframe", "colors", "frameGlow", "mouseoverGlow", "class", true)
    S(E.db, "unitframe", "colors", "healPrediction", "maxOverflow", 0.01)
    S(E.db, "unitframe", "colors", "healPrediction", "personal", "b", 0.50196078431373)
    S(E.db, "unitframe", "colors", "health", "b", 0.1)
    S(E.db, "unitframe", "colors", "health", "g", 0.1)
    S(E.db, "unitframe", "colors", "health", "r", 0.1)
    S(E.db, "unitframe", "colors", "healthMultiplier", 0.5)
    S(E.db, "unitframe", "colors", "health_backdrop", "b", 0)
    S(E.db, "unitframe", "colors", "health_backdrop", "g", 0)
    S(E.db, "unitframe", "colors", "health_backdrop", "r", 0)
    S(E.db, "unitframe", "colors", "healthbackdropbyvalue", true)
    S(E.db, "unitframe", "colors", "tapped", "b", 0.63921570777893)
    S(E.db, "unitframe", "colors", "tapped", "g", 0.63921570777893)
    S(E.db, "unitframe", "colors", "tapped", "r", 0.63921570777893)
    S(E.db, "unitframe", "colors", "transparentAurabars", true)
    S(E.db, "unitframe", "colors", "transparentHealth", true)
    S(E.db, "unitframe", "colors", "transparentPower", true)
    S(E.db, "unitframe", "colors", "useDeadBackdrop", true)
    S(E.db, "unitframe", "font", "Expressway")
    S(E.db, "unitframe", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "fontSize", 14)
    S(E.db, "unitframe", "statusbar", "ElvUI Gloss")
    S(E.db, "unitframe", "units", "arena", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "arena", "height", 54)
    S(E.db, "unitframe", "units", "arena", "width", 260)
    S(E.db, "unitframe", "units", "assist", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "assist", "height", 22)
    S(E.db, "unitframe", "units", "assist", "targetsGroup", "height", 22)
    S(E.db, "unitframe", "units", "boss", "buffs", "maxDuration", 300)
    S(E.db, "unitframe", "units", "boss", "buffs", "sizeOverride", 27)
    S(E.db, "unitframe", "units", "boss", "buffs", "yOffset", 16)
    S(E.db, "unitframe", "units", "boss", "castbar", "width", 246)
    S(E.db, "unitframe", "units", "boss", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "boss", "debuffs", "maxDuration", 300)
    S(E.db, "unitframe", "units", "boss", "debuffs", "sizeOverride", 27)
    S(E.db, "unitframe", "units", "boss", "debuffs", "yOffset", -16)
    S(E.db, "unitframe", "units", "boss", "health", "text_format", "[healthcolor][health:current-percent]")
    S(E.db, "unitframe", "units", "boss", "height", 54)
    S(E.db, "unitframe", "units", "boss", "infoPanel", "height", 17)
    S(E.db, "unitframe", "units", "boss", "width", 260)
    S(E.db, "unitframe", "units", "focus", "castbar", "width", 90)
    S(E.db, "unitframe", "units", "focus", "height", 22)
    S(E.db, "unitframe", "units", "focus", "name", "text_format", "[namecolor][name:medium]")
    S(E.db, "unitframe", "units", "focus", "width", 140)
    S(E.db, "unitframe", "units", "party", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "enable", true)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "font", "Expressway")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "justifyH", "RIGHT")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "size", 14)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "text_format", "[difficultycolor][smartlevel]")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "xOffset", -10)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Level", "yOffset", 8)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "enable", true)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "font", "Expressway")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "justifyH", "CENTER")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "size", 14)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "text_format", "[status]")
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "xOffset", 0)
    S(E.db, "unitframe", "units", "party", "customTexts", "A-UI_Status", "yOffset", -8)
    S(E.db, "unitframe", "units", "party", "healPrediction", "enable", true)
    S(E.db, "unitframe", "units", "party", "health", "position", "BOTTOMLEFT")
    S(E.db, "unitframe", "units", "party", "health", "smoothbars", true)
    S(E.db, "unitframe", "units", "party", "health", "xOffset", 10)
    S(E.db, "unitframe", "units", "party", "health", "yOffset", 6)
    S(E.db, "unitframe", "units", "party", "height", 38)
    S(E.db, "unitframe", "units", "party", "name", "text_format", "[classcolor][name]")
    S(E.db, "unitframe", "units", "party", "name", "yOffset", 9)
    S(E.db, "unitframe", "units", "party", "petsGroup", "height", 38)
    S(E.db, "unitframe", "units", "party", "petsGroup", "width", 200)
    S(E.db, "unitframe", "units", "party", "power", "height", 13)
    S(E.db, "unitframe", "units", "party", "power", "onlyHealer", true)
    S(E.db, "unitframe", "units", "party", "power", "position", "BOTTOMRIGHT")
    S(E.db, "unitframe", "units", "party", "power", "xOffset", -8)
    S(E.db, "unitframe", "units", "party", "power", "yOffset", 6)
    S(E.db, "unitframe", "units", "party", "raidRoleIcons", "scale", 1.8)
    S(E.db, "unitframe", "units", "party", "raidRoleIcons", "xOffset", -10)
    S(E.db, "unitframe", "units", "party", "rdebuffs", "font", "Expressway")
    S(E.db, "unitframe", "units", "party", "roleIcon", "attachTo", "Frame")
    S(E.db, "unitframe", "units", "party", "roleIcon", "damager", false)
    S(E.db, "unitframe", "units", "party", "roleIcon", "position", "TOPRIGHT")
    S(E.db, "unitframe", "units", "party", "roleIcon", "size", 20)
    S(E.db, "unitframe", "units", "party", "roleIcon", "xOffset", 17)
    S(E.db, "unitframe", "units", "party", "roleIcon", "yOffset", 3)
    S(E.db, "unitframe", "units", "party", "targetsGroup", "height", 38)
    S(E.db, "unitframe", "units", "party", "targetsGroup", "width", 200)
    S(E.db, "unitframe", "units", "party", "verticalSpacing", 10)
    S(E.db, "unitframe", "units", "party", "width", 200)
    S(E.db, "unitframe", "units", "pet", "castbar", "height", 12)
    S(E.db, "unitframe", "units", "pet", "castbar", "iconSize", 32)
    S(E.db, "unitframe", "units", "pet", "castbar", "smoothbars", true)
    S(E.db, "unitframe", "units", "pet", "castbar", "width", 140)
    S(E.db, "unitframe", "units", "pet", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "pet", "debuffs", "enable", true)
    S(E.db, "unitframe", "units", "pet", "disableTargetGlow", false)
    S(E.db, "unitframe", "units", "pet", "height", 22)
    S(E.db, "unitframe", "units", "pet", "infoPanel", "height", 14)
    S(E.db, "unitframe", "units", "pet", "width", 140)
    S(E.db, "unitframe", "units", "player", "CombatIcon", "size", 32)
    S(E.db, "unitframe", "units", "player", "CombatIcon", "texture", "Eltruism16")
    S(E.db, "unitframe", "units", "player", "CombatIcon", "xOffset", 8)
    S(E.db, "unitframe", "units", "player", "RestIcon", "size", 26)
    S(E.db, "unitframe", "units", "player", "aurabar", "enable", false)
    S(E.db, "unitframe", "units", "player", "buffs", "attachTo", "FRAME")
    S(E.db, "unitframe", "units", "player", "castbar", "displayTargetClass", false)
    S(E.db, "unitframe", "units", "player", "castbar", "insideInfoPanel", false)
    S(E.db, "unitframe", "units", "player", "castbar", "nameLength", 17)
    S(E.db, "unitframe", "units", "player", "castbar", "smoothbars", true)
    S(E.db, "unitframe", "units", "player", "castbar", "width", 223)
    S(E.db, "unitframe", "units", "player", "castbar", "xOffsetText", 9)
    S(E.db, "unitframe", "units", "player", "castbar", "xOffsetTime", -6)
    S(E.db, "unitframe", "units", "player", "classAdditional", "height", 55)
    S(E.db, "unitframe", "units", "player", "classAdditional", "orientation", "VERTICAL")
    S(E.db, "unitframe", "units", "player", "classAdditional", "width", 20)
    S(E.db, "unitframe", "units", "player", "classbar", "detachFromFrame", true)
    S(E.db, "unitframe", "units", "player", "classbar", "detachedWidth", 220)
    S(E.db, "unitframe", "units", "player", "classbar", "fill", "spaced")
    S(E.db, "unitframe", "units", "player", "classbar", "height", 12)
    S(E.db, "unitframe", "units", "player", "classbar", "smoothbars", true)
    S(E.db, "unitframe", "units", "player", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "enable", true)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "justifyH", "LEFT")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "size", 16)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "text_format", "[classcolor][curhp< || ][perhp<%]")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "xOffset", 11)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_HP", "yOffset", -6)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "enable", true)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "justifyH", "RIGHT")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "size", 16)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "text_format", "[factioncolor][level]")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "xOffset", -21)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Level", "yOffset", 10)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "enable", true)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "justifyH", "LEFT")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "size", 16)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "text_format", "[classcolor][name:first]")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "xOffset", 33)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Name", "yOffset", 12)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "enable", true)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "font", "Expressway")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "justifyH", "CENTER")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "size", 14)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "text_format", "||cFFB04F4F[pvptimer][mouseover]||r")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "xOffset", 0)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_PVP", "yOffset", -5)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "attachTextTo", "Power")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "enable", true)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "fontOutline", "OUTLINE")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "justifyH", "CENTER")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "size", 12)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "text_format", "[powercolor][curpp< || ][perpp<%]||r")
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "xOffset", 0)
    S(E.db, "unitframe", "units", "player", "customTexts", "A-UI_Power", "yOffset", 0)
    S(E.db, "unitframe", "units", "player", "debuffs", "attachTo", "BUFFS")
    S(E.db, "unitframe", "units", "player", "disableMouseoverGlow", true)
    S(E.db, "unitframe", "units", "player", "healPrediction", "absorbStyle", "NORMAL")
    S(E.db, "unitframe", "units", "player", "health", "position", "RIGHT")
    S(E.db, "unitframe", "units", "player", "health", "smoothbars", true)
    S(E.db, "unitframe", "units", "player", "health", "text_format", "")
    S(E.db, "unitframe", "units", "player", "health", "xOffset", -2)
    S(E.db, "unitframe", "units", "player", "name", "position", "TOPRIGHT")
    S(E.db, "unitframe", "units", "player", "name", "xOffset", -2)
    S(E.db, "unitframe", "units", "player", "name", "yOffset", -2)
    S(E.db, "unitframe", "units", "player", "portrait", "overlayAlpha", 0.3)
    S(E.db, "unitframe", "units", "player", "power", "attachTextTo", "Power")
    S(E.db, "unitframe", "units", "player", "power", "detachFromFrame", true)
    S(E.db, "unitframe", "units", "player", "power", "detachedWidth", 220)
    S(E.db, "unitframe", "units", "player", "power", "height", 14)
    S(E.db, "unitframe", "units", "player", "power", "position", "LEFT")
    S(E.db, "unitframe", "units", "player", "power", "powerPrediction", true)
    S(E.db, "unitframe", "units", "player", "power", "smoothbars", true)
    S(E.db, "unitframe", "units", "player", "power", "text_format", "")
    S(E.db, "unitframe", "units", "player", "power", "xOffset", 2)
    S(E.db, "unitframe", "units", "player", "pvp", "text_format", "")
    S(E.db, "unitframe", "units", "player", "pvpIcon", "anchorPoint", "BOTTOMRIGHT")
    S(E.db, "unitframe", "units", "player", "pvpIcon", "enable", true)
    S(E.db, "unitframe", "units", "player", "pvpIcon", "scale", 0.95)
    S(E.db, "unitframe", "units", "player", "pvpIcon", "xOffset", 14)
    S(E.db, "unitframe", "units", "player", "pvpIcon", "yOffset", -10)
    S(E.db, "unitframe", "units", "player", "raidRoleIcons", "scale", 1.4)
    S(E.db, "unitframe", "units", "player", "raidRoleIcons", "xOffset", 8)
    S(E.db, "unitframe", "units", "player", "raidRoleIcons", "yOffset", -3)
    S(E.db, "unitframe", "units", "player", "width", 260)
    S(E.db, "unitframe", "units", "raid1", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "enable", true)
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "font", "Expressway")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "justifyH", "CENTER")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "size", 14)
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "text_format", "[group]")
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "xOffset", 38)
    S(E.db, "unitframe", "units", "raid1", "customTexts", "A-UI_GrpNR", "yOffset", 6)
    S(E.db, "unitframe", "units", "raid1", "disableMouseoverGlow", true)
    S(E.db, "unitframe", "units", "raid1", "growthDirection", "RIGHT_UP")
    S(E.db, "unitframe", "units", "raid1", "health", "position", "CENTER")
    S(E.db, "unitframe", "units", "raid1", "height", 24)
    S(E.db, "unitframe", "units", "raid1", "infoPanel", "enable", true)
    S(E.db, "unitframe", "units", "raid1", "name", "attachTextTo", "InfoPanel")
    S(E.db, "unitframe", "units", "raid1", "name", "position", "BOTTOMLEFT")
    S(E.db, "unitframe", "units", "raid1", "name", "text_format", "[classcolor][name:abbrev:short]")
    S(E.db, "unitframe", "units", "raid1", "name", "xOffset", 2)
    S(E.db, "unitframe", "units", "raid1", "numGroups", 8)
    S(E.db, "unitframe", "units", "raid1", "power", "enable", false)
    S(E.db, "unitframe", "units", "raid1", "power", "onlyHealer", true)
    S(E.db, "unitframe", "units", "raid1", "rdebuffs", "font", "Expressway")
    S(E.db, "unitframe", "units", "raid1", "rdebuffs", "size", 30)
    S(E.db, "unitframe", "units", "raid1", "rdebuffs", "xOffset", 30)
    S(E.db, "unitframe", "units", "raid1", "rdebuffs", "yOffset", 25)
    S(E.db, "unitframe", "units", "raid1", "readycheckIcon", "size", 23)
    S(E.db, "unitframe", "units", "raid1", "resurrectIcon", "attachTo", "BOTTOMRIGHT")
    S(E.db, "unitframe", "units", "raid1", "roleIcon", "attachTo", "InfoPanel")
    S(E.db, "unitframe", "units", "raid1", "roleIcon", "damager", false)
    S(E.db, "unitframe", "units", "raid1", "roleIcon", "size", 18)
    S(E.db, "unitframe", "units", "raid1", "roleIcon", "xOffset", 0)
    S(E.db, "unitframe", "units", "raid1", "width", 150)
    S(E.db, "unitframe", "units", "raid2", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "raid2", "disableMouseoverGlow", true)
    S(E.db, "unitframe", "units", "raid2", "height", 30)
    S(E.db, "unitframe", "units", "raid2", "name", "text_format", "[classcolor][name:abbrev:veryshort]")
    S(E.db, "unitframe", "units", "raid2", "name", "yOffset", 8)
    S(E.db, "unitframe", "units", "raid2", "power", "onlyHealer", true)
    S(E.db, "unitframe", "units", "raid2", "rdebuffs", "font", "Expressway")
    S(E.db, "unitframe", "units", "raid2", "roleIcon", "damager", false)
    S(E.db, "unitframe", "units", "raid2", "roleIcon", "enable", true)
    S(E.db, "unitframe", "units", "raid2", "width", 110)
    S(E.db, "unitframe", "units", "raid3", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "raid3", "health", "xOffset", 0)
    S(E.db, "unitframe", "units", "raid3", "health", "yOffset", -1)
    S(E.db, "unitframe", "units", "raid3", "height", 30)
    S(E.db, "unitframe", "units", "raid3", "name", "position", "TOP")
    S(E.db, "unitframe", "units", "raid3", "name", "text_format", "[classcolor][name:abbrev:veryshort]")
    S(E.db, "unitframe", "units", "raid3", "rdebuffs", "font", "Expressway")
    S(E.db, "unitframe", "units", "raid3", "width", 110)
    S(E.db, "unitframe", "units", "raidpet", "health", "position", "RIGHT")
    S(E.db, "unitframe", "units", "raidpet", "health", "xOffset", -2)
    S(E.db, "unitframe", "units", "raidpet", "health", "yOffset", 0)
    S(E.db, "unitframe", "units", "raidpet", "height", 18)
    S(E.db, "unitframe", "units", "raidpet", "name", "position", "LEFT")
    S(E.db, "unitframe", "units", "raidpet", "name", "xOffset", 3)
    S(E.db, "unitframe", "units", "raidpet", "power", "enable", false)
    S(E.db, "unitframe", "units", "raidpet", "width", 105)
    S(E.db, "unitframe", "units", "tank", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "tank", "healPrediction", "enable", true)
    S(E.db, "unitframe", "units", "tank", "height", 22)
    S(E.db, "unitframe", "units", "tank", "name", "text_format", "[namecolor][name:medium]")
    S(E.db, "unitframe", "units", "tank", "targetsGroup", "height", 22)
    S(E.db, "unitframe", "units", "target", "CombatIcon", "size", 32)
    S(E.db, "unitframe", "units", "target", "CombatIcon", "texture", "Eltruism16")
    S(E.db, "unitframe", "units", "target", "CombatIcon", "xOffset", -8)
    S(E.db, "unitframe", "units", "target", "aurabar", "enable", false)
    S(E.db, "unitframe", "units", "target", "auras", "anchorPoint", "TOPLEFT")
    S(E.db, "unitframe", "units", "target", "auras", "enable", false)
    S(E.db, "unitframe", "units", "target", "auras", "filter", "HELPFUL")
    S(E.db, "unitframe", "units", "target", "auras", "perrow", 8)
    S(E.db, "unitframe", "units", "target", "auras", "priority", "")
    S(E.db, "unitframe", "units", "target", "auras", "sizeOverride", 0)
    S(E.db, "unitframe", "units", "target", "auras", "xOffset", 0)
    S(E.db, "unitframe", "units", "target", "buffs", "anchorPoint", "TOPLEFT")
    S(E.db, "unitframe", "units", "target", "buffs", "growthX", "RIGHT")
    S(E.db, "unitframe", "units", "target", "buffs", "numrows", 2)
    S(E.db, "unitframe", "units", "target", "buffs", "perrow", 6)
    S(E.db, "unitframe", "units", "target", "buffs", "priority", "Blacklist,Whitelist,blockNoDuration,Personal,NonPersonal")
    S(E.db, "unitframe", "units", "target", "buffs", "sizeOverride", 30)
    S(E.db, "unitframe", "units", "target", "buffs", "xOffset", 14)
    S(E.db, "unitframe", "units", "target", "castbar", "insideInfoPanel", false)
    S(E.db, "unitframe", "units", "target", "castbar", "smoothbars", true)
    S(E.db, "unitframe", "units", "target", "castbar", "width", 220)
    S(E.db, "unitframe", "units", "target", "castbar", "xOffsetText", 9)
    S(E.db, "unitframe", "units", "target", "castbar", "xOffsetTime", -6)
    S(E.db, "unitframe", "units", "target", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "enable", true)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "justifyH", "RIGHT")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "size", 16)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "text_format", "[classcolor][curhp< || ][perhp<%]")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "xOffset", -11)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_HP", "yOffset", -6)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "enable", true)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "justifyH", "LEFT")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "size", 16)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "text_format", "[difficulty][level]")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "xOffset", 21)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Level", "yOffset", 10)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "enable", true)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "justifyH", "RIGHT")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "size", 16)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "text_format", "[classcolor][name:abbrev:medium]")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "xOffset", -33)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Name", "yOffset", 12)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "attachTextTo", "Power")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "enable", true)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "fontOutline", "OUTLINE")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "justifyH", "CENTER")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "size", 12)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "text_format", "[powercolor][curpp< || ][perpp<%]||r")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "xOffset", 0)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Power", "yOffset", 0)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "attachTextTo", "Health")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "enable", true)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "font", "PT Sans Narrow")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "fontOutline", "SHADOW")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "justifyH", "LEFT")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "size", 16)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "text_format", "[threat]")
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "xOffset", 14)
    S(E.db, "unitframe", "units", "target", "customTexts", "A-UI_Threat", "yOffset", -14)
    S(E.db, "unitframe", "units", "target", "debuffs", "anchorPoint", "TOPLEFT")
    S(E.db, "unitframe", "units", "target", "debuffs", "growthX", "RIGHT")
    S(E.db, "unitframe", "units", "target", "debuffs", "maxDuration", 0)
    S(E.db, "unitframe", "units", "target", "debuffs", "perrow", 6)
    S(E.db, "unitframe", "units", "target", "debuffs", "priority", "Blacklist,Personal,NonPersonal")
    S(E.db, "unitframe", "units", "target", "debuffs", "sizeOverride", 36)
    S(E.db, "unitframe", "units", "target", "debuffs", "sourceText", "class", false)
    S(E.db, "unitframe", "units", "target", "disableMouseoverGlow", true)
    S(E.db, "unitframe", "units", "target", "healPrediction", "absorbStyle", "NORMAL")
    S(E.db, "unitframe", "units", "target", "health", "smoothbars", true)
    S(E.db, "unitframe", "units", "target", "health", "text_format", "")
    S(E.db, "unitframe", "units", "target", "name", "position", "TOPRIGHT")
    S(E.db, "unitframe", "units", "target", "name", "text_format", "")
    S(E.db, "unitframe", "units", "target", "name", "xOffset", -2)
    S(E.db, "unitframe", "units", "target", "name", "yOffset", -2)
    S(E.db, "unitframe", "units", "target", "orientation", "LEFT")
    S(E.db, "unitframe", "units", "target", "portrait", "overlayAlpha", 0.3)
    S(E.db, "unitframe", "units", "target", "power", "attachTextTo", "Power")
    S(E.db, "unitframe", "units", "target", "power", "detachFromFrame", true)
    S(E.db, "unitframe", "units", "target", "power", "detachedWidth", 220)
    S(E.db, "unitframe", "units", "target", "power", "height", 14)
    S(E.db, "unitframe", "units", "target", "power", "powerPrediction", true)
    S(E.db, "unitframe", "units", "target", "power", "smoothbars", true)
    S(E.db, "unitframe", "units", "target", "power", "text_format", "")
    S(E.db, "unitframe", "units", "target", "raidRoleIcons", "yOffset", 0)
    S(E.db, "unitframe", "units", "target", "resurrectIcon", "size", 34)
    S(E.db, "unitframe", "units", "target", "width", 260)
    S(E.db, "unitframe", "units", "targettarget", "colorOverride", "FORCE_OFF")
    S(E.db, "unitframe", "units", "targettarget", "debuffs", "enable", false)
    S(E.db, "unitframe", "units", "targettarget", "disableMouseoverGlow", true)
    S(E.db, "unitframe", "units", "targettarget", "health", "smoothbars", true)
    S(E.db, "unitframe", "units", "targettarget", "height", 22)
    S(E.db, "unitframe", "units", "targettarget", "name", "text_format", "[classcolor][name:medium:status]")
    S(E.db, "unitframe", "units", "targettarget", "power", "enable", false)
    S(E.db, "unitframe", "units", "targettarget", "raidicon", "attachTo", "LEFT")
    S(E.db, "unitframe", "units", "targettarget", "raidicon", "enable", false)
    S(E.db, "unitframe", "units", "targettarget", "raidicon", "xOffset", 2)
    S(E.db, "unitframe", "units", "targettarget", "raidicon", "yOffset", 0)
    S(E.db, "unitframe", "units", "targettarget", "threatStyle", "GLOW")
    S(E.db, "unitframe", "units", "targettarget", "width", 140)
    S(E.db, "unitframe", "units", "targettargettarget", "debuffs", "enable", false)
    S(E.db, "unitframe", "units", "targettargettarget", "enable", true)
    S(E.db, "unitframe", "units", "targettargettarget", "health", "smoothbars", true)
    S(E.db, "unitframe", "units", "targettargettarget", "height", 22)
    S(E.db, "unitframe", "units", "targettargettarget", "name", "text_format", "[classcolor][name:medium:status]")
    S(E.db, "unitframe", "units", "targettargettarget", "power", "enable", false)
    S(E.db, "unitframe", "units", "targettargettarget", "width", 140)

    -- A-UI MODULE
    S(E.db, "AUI", "autobar", "bars", "bandages", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "buffFood", "growth", "UP")
    S(E.db, "AUI", "autobar", "bars", "buffFood", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "camping", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "drink", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "flasks", "growth", "UP")
    S(E.db, "AUI", "autobar", "bars", "flasks", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "food", "growth", "UP")
    S(E.db, "AUI", "autobar", "bars", "food", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "openable", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "potions", "growth", "UP")
    S(E.db, "AUI", "autobar", "bars", "potions", "mode", "flyout")
    S(E.db, "AUI", "autobar", "bars", "recipes", "mode", "flyout")
    S(E.db, "AUI", "bagcats", "categories", "ammo", "order", 3)
    S(E.db, "AUI", "bagcats", "categories", "camping", "order", 7)
    S(E.db, "AUI", "bagcats", "categories", "consumable", "order", 11)
    S(E.db, "AUI", "bagcats", "categories", "elixirs", "order", 9)
    S(E.db, "AUI", "bagcats", "categories", "equipment", "order", 6)
    S(E.db, "AUI", "bagcats", "categories", "fishing", "order", 8)
    S(E.db, "AUI", "bagcats", "categories", "junk", "order", 15)
    S(E.db, "AUI", "bagcats", "categories", "keys", "order", 2)
    S(E.db, "AUI", "bagcats", "categories", "new", "order", 4)
    S(E.db, "AUI", "bagcats", "categories", "other", "order", 14)
    S(E.db, "AUI", "bagcats", "categories", "potions", "order", 10)
    S(E.db, "AUI", "bagcats", "categories", "quest", "order", 5)
    S(E.db, "AUI", "bagcats", "categories", "recipes", "order", 13)
    S(E.db, "AUI", "bagcats", "categories", "tradegoods", "order", 12)
    S(E.db, "AUI", "bagcats", "columns", 6)
    S(E.db, "AUI", "bagcats", "freeOrder", 1)
    S(E.db, "AUI", "bagcats", "layoutCols", 2)
    S(E.db, "AUI", "bagcats", "slotSpacing", 0)
    S(E.db, "AUI", "bagcats", "tradeSplit", true)
    S(E.db, "AUI", "buffFach", "countColor", "AUI")
    S(E.db, "AUI", "characterStats", "missingEnchantGlow", false)
    S(E.db, "AUI", "characterStats", "showMissingEnchants", false)
    S(E.db, "AUI", "characterStats", "showRepairCost", false)
    S(E.db, "AUI", "coloring", "borders", "alts", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "calendar", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "character", "colorMode", "CLASS_GRADIENT")
    S(E.db, "AUI", "coloring", "borders", "character", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "inspect", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "leftChat", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "leftChat", "invert", true)
    S(E.db, "AUI", "coloring", "borders", "minimap", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "minimapBag", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "rightChat", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "statsPanel", "colorMode", "CLASS_GRADIENT")
    S(E.db, "AUI", "coloring", "borders", "statsPanel", "enable", true)
    S(E.db, "AUI", "coloring", "borders", "statsPanel", "invert", true)
    S(E.db, "AUI", "coloring", "borders", "topBottom", "enable", true)
    S(E.db, "AUI", "coloring", "datatexts", "customColor", "b", 0.26666668057442)
    S(E.db, "AUI", "coloring", "datatexts", "customColor", "g", 0)
    S(E.db, "AUI", "cooldowns", "borderColorMode", "class")
    S(E.db, "AUI", "cooldowns", "smoke", "inner", false)
    S(E.db, "AUI", "cooldowns", "smoke", "outer", false)
    S(E.db, "AUI", "map", "pinScaleMax", 1.2)
    S(E.db, "AUI", "microbar", "barBackdrop", false)
    S(E.db, "AUI", "microbar", "barBackdropAlpha", 1)
    S(E.db, "AUI", "microbar", "barBorder", false)
    S(E.db, "AUI", "microbar", "barPadding", 2)
    S(E.db, "AUI", "microbar", "buttonBackdrop", false)
    S(E.db, "AUI", "microbar", "buttonBorder", false)
    S(E.db, "AUI", "microbar", "globalIconColor", "b", 0.61568629741669)
    S(E.db, "AUI", "microbar", "globalIconColor", "g", 0.61568629741669)
    S(E.db, "AUI", "microbar", "globalIconColor", "r", 0.61568629741669)
    S(E.db, "AUI", "microbar", "hideMinimapMail", true)
    S(E.db, "AUI", "microbar", "tooltipBackdropAlpha", 0.9)
    S(E.db, "AUI", "microbar", "tooltipBackdropColor", "b", 0.81960791349411)
    S(E.db, "AUI", "microbar", "tooltipBackdropColor", "g", 0.52156865596771)
    S(E.db, "AUI", "microbar", "tooltipBackdropColor", "r", 0.090196080505848)
    S(E.db, "AUI", "minimapBag", "colorMode", "AUI")
    S(E.db, "AUI", "minimapBag", "iconSize", 32)
    S(E.db, "AUI", "minimapBag", "layoutMode", "BAR")
    S(E.db, "AUI", "minimapBag", "orientation", "DOWN")
    S(E.db, "AUI", "minimapBag", "perLine", 6)
    S(E.db, "AUI", "unitframes", "castbar", "fillMode", "CLASS_GRADIENT")
    S(E.db, "AUI", "unitframes", "castbar", "hideIconBackdrop", true)
    S(E.db, "AUI", "unitframes", "castbar", "ownTexture", true)
    S(E.db, "AUI", "unitframes", "castbar", "smoke", false)
    S(E.db, "AUI", "unitframes", "castbar", "texture", "ElvUI Gloss")
    S(E.db, "AUI", "unitframes", "classification", "capScale", 0.76)
    S(E.db, "AUI", "unitframes", "smokeAnim", "mode", "flip")
    S(E.db, "AUI", "unitframes", "smokeAnim", "speed", 0.45)
    S(E.db, "AUI", "unitframes", "thirdPowerBg", "alpha", 0.6)
    S(E.db, "AUI", "unitframes", "thirdPowerBg", "capScale", 0.78)
    S(E.db, "AUI", "unitframes", "units", "arena", "smoke", "outer", false)
    S(E.db, "AUI", "unitframes", "units", "boss", "smoke", "outer", false)
    S(E.db, "AUI", "unitframes", "units", "party", "power", "healer")
    S(E.db, "AUI", "unitframes", "units", "party", "smoke", "outer", false)
    S(E.db, "AUI", "unitframes", "units", "pet", "smoke", "outerClassColor", true)
    S(E.db, "AUI", "unitframes", "units", "player", "smoke", "alpha", 0.7)
    S(E.db, "AUI", "unitframes", "units", "player", "smoke", "outerClassColor", true)
    S(E.db, "AUI", "unitframes", "units", "player", "smoke", "outerGradientDir", "HORIZONTAL")
    S(E.db, "AUI", "unitframes", "units", "player", "smoke", "outerGradientMode", "CUSTOM")
    S(E.db, "AUI", "unitframes", "units", "raid1", "power", "healer")
    S(E.db, "AUI", "unitframes", "units", "raid2", "power", "healer")
    S(E.db, "AUI", "unitframes", "units", "raid3", "power", "healer")
    S(E.db, "AUI", "unitframes", "units", "target", "smoke", "outerClassColor", true)
    S(E.db, "AUI", "xpbar", "bars", "honor", true)
    S(E.db, "AUI", "xpbar", "bars", "petExperience", true)
    S(E.db, "AUI", "xpbar", "bars", "reputation", true)
    S(E.db, "AUI", "xpbar", "global", "alphaOut", 0.5)
    S(E.db, "AUI", "xpbar", "global", "border", true)
    S(E.db, "AUI", "xpbar", "global", "borderThree", true)
    S(E.db, "AUI", "xpbar", "global", "fadeTime", 0.5)
    S(E.db, "AUI", "xpbar", "global", "flashTime", 5.5)
    S(E.db, "AUI", "xpbar", "global", "gradientStrength", 0.45)
    S(E.db, "AUI", "xpbar", "global", "textColor", "b", 0.80000001192093)
    S(E.db, "AUI", "xpbar", "global", "textColor", "g", 0.32941177487373)
    S(E.db, "AUI", "xpbar", "global", "textColor", "r", 0.1294117718935)
    S(E.db, "AUI", "xpbar", "global", "textColorMode", "custom")
    S(E.db, "AUI", "xpbar", "perBar", "petExperience", "override", true)
    S(E.db, "AUI", "xpbar", "perBar", "reputation", "override", true)

    if hasEltruism then
        S(E.db, "ElvUI_EltreumUI", "borders", "alternativeclassbar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "altpowerbar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "arenaborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "auraborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "aurabordernp", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "auraborderuf", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar1borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar2borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar3borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar4borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar5borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bar6borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "bossborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "chatborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "comboclassbar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "experiencebar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "focusborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "focuscastborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "focuspowerborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "minimapborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "partyborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "petactionborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "petborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "playercastborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "playerpower", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "playerpowersizex", 229.3)
        S(E.db, "ElvUI_EltreumUI", "borders", "playerpowersizey", 23.8)
        S(E.db, "ElvUI_EltreumUI", "borders", "raid2borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "raid40borders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "raidborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "reputationbar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "staggerclassbar", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "stanceborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "tankassistborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "targetcastborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "targetpower", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "targettargetborder", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "texture", "RenFade")
        S(E.db, "ElvUI_EltreumUI", "borders", "tooltipborders", false)
        S(E.db, "ElvUI_EltreumUI", "borders", "tooltipsize", 4)
        S(E.db, "ElvUI_EltreumUI", "borders", "tooltipsizex", 5)
        S(E.db, "ElvUI_EltreumUI", "borders", "tooltipsizey", 6)
        S(E.db, "ElvUI_EltreumUI", "borders", "universalborderssettings", "thickness", 5)
        S(E.db, "ElvUI_EltreumUI", "borders", "xplayer", 230)
        S(E.db, "ElvUI_EltreumUI", "borders", "xtarget", 230)
        S(E.db, "ElvUI_EltreumUI", "borders", "yplayer", 50)
        S(E.db, "ElvUI_EltreumUI", "borders", "ytarget", 50)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "bagProfessionIcons", true)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "datatextclasscolorbar", false)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "dctagicon", "6")
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "deadtagicon", "4")
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "minimapcardinaldirections", "enable", true)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "minimapcardinaldirections", "fontsize", 16)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "minimapcardinaldirections", "offset", 15)
        S(E.db, "ElvUI_EltreumUI", "otherstuff", "worldmapscale", false)
        S(E.db, "ElvUI_EltreumUI", "skins", "auctionator", true)
        S(E.db, "ElvUI_EltreumUI", "skins", "clique", true)
        S(E.db, "ElvUI_EltreumUI", "skins", "details", true)
        S(E.db, "ElvUI_EltreumUI", "skins", "groupfinderSpecIcons", false)
        S(E.db, "ElvUI_EltreumUI", "skins", "questsettings", "objectiveFrameHeight", 800)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "UFmodifications", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "blizzardraidframes", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "darkpowercolor", true)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "models", "ufalphadark", 0.25)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "models", "ufdesaturation", 0.1)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "models", "unitframe", true)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "portraits", "party", "enable", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "portraits", "player", "enable", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "portraits", "shadow", "enable", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "portraits", "shadow", "inner", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "portraits", "target", "enable", false)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "sparkcustomcolor", "enable", true)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "thinmodeaurabars", true)
        S(E.db, "ElvUI_EltreumUI", "unitframes", "uftextureversion", "V2")
    end

    if hasWindTools then
        S(E.global, "WT", "core", "elvUIVersionPopup", false)
        S(E.global, "WT", "core", "loginMessage", false)
        S(E.private, "WT", "item", "extendMerchantPages", "enable", true)
        S(E.private, "WT", "item", "extendMerchantPages", "numberOfPages", 3)
        S(E.private, "WT", "maps", "minimapButtons", "enable", false)
        S(E.private, "WT", "skins", "addons", "worldQuestTab", false)
        S(E.private, "WT", "skins", "blizzard", "inspect", false)
        S(E.private, "WT", "tooltips", "titleIcon", "enable", false)
        S(E.private, "WT", "unitFrames", "roleIcon", "enable", false)
        S(E.db, "WT", "announcement", "enable", false)
        S(E.db, "WT", "announcement", "keystone", "enable", false)
        S(E.db, "WT", "announcement", "utility", "enable", false)
        S(E.db, "WT", "combat", "combatAlert", "animation", false)
        S(E.db, "WT", "combat", "combatAlert", "enable", false)
        S(E.db, "WT", "combat", "combatAlert", "text", false)
        S(E.db, "WT", "combat", "raidMarkers", "backdrop", false)
        S(E.db, "WT", "combat", "raidMarkers", "enable", false)
        S(E.db, "WT", "combat", "raidMarkers", "readyCheck", false)
        S(E.db, "WT", "item", "extraItemsBar", "bar1", "anchor", "BOTTOMLEFT")
        S(E.db, "WT", "item", "extraItemsBar", "bar1", "buttonWidth", 32)
        S(E.db, "WT", "item", "extraItemsBar", "bar1", "buttonsPerRow", 1)
        S(E.db, "WT", "item", "extraItemsBar", "bar1", "numButtons", 7)
        S(E.db, "WT", "item", "extraItemsBar", "bar2", "anchor", "BOTTOMLEFT")
        S(E.db, "WT", "item", "extraItemsBar", "bar2", "buttonWidth", 32)
        S(E.db, "WT", "item", "extraItemsBar", "bar2", "buttonsPerRow", 1)
        S(E.db, "WT", "item", "extraItemsBar", "bar2", "numButtons", 7)
        S(E.db, "WT", "item", "extraItemsBar", "bar3", "anchor", "BOTTOMLEFT")
        S(E.db, "WT", "item", "extraItemsBar", "bar3", "buttonWidth", 32)
        S(E.db, "WT", "item", "extraItemsBar", "bar3", "buttonsPerRow", 1)
        S(E.db, "WT", "item", "extraItemsBar", "bar3", "numButtons", 7)
        S(E.db, "WT", "item", "trade", "enable", false)
        S(E.db, "WT", "item", "trade", "thanksButton", false)
        S(E.db, "WT", "misc", "gameBar", "backdrop", false)
        S(E.db, "WT", "misc", "gameBar", "enable", false)
        S(E.db, "WT", "quest", "turnIn", "enable", false)
        S(E.db, "WT", "social", "chatBar", "backdrop", true)
        S(E.db, "WT", "social", "chatBar", "backdropSpacing", 2)
        S(E.db, "WT", "social", "chatBar", "buttonHeight", 6)
        S(E.db, "WT", "social", "chatBar", "buttonWidth", 56)
        S(E.db, "WT", "social", "chatBar", "enable", false)
        S(E.db, "WT", "social", "chatBar", "spacing", 3)
        S(E.db, "WT", "social", "chatText", "abbreviation", "DEFAULT")
        S(E.db, "WT", "social", "emote", "size", 14)
        S(E.db, "WT", "unitFrames", "absorb", "enable", true)
        S(E.db, "movers", "WTChatBarMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,4,264")
        S(E.db, "movers", "WTCustomEmoteFrameMover", "BOTTOMLEFT,ElvUIParent,BOTTOMLEFT,478,62")
        S(E.db, "movers", "WTExitPhaseDivingButtonMover", "BOTTOM,ElvUIParent,BOTTOM,141,358")
        S(E.db, "movers", "WTExtraItemsBar1Mover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-556,28")
        S(E.db, "movers", "WTExtraItemsBar2Mover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-478,28")
        S(E.db, "movers", "WTExtraItemsBar3Mover", "BOTTOMRIGHT,ElvUIParent,BOTTOMRIGHT,-517,28")
        S(E.db, "movers", "WTExtraItemsBar4Mover", "TOPRIGHT,ElvUIParent,TOPRIGHT,-1044,-46")
        S(E.db, "movers", "WTExtraItemsBar5Mover", "TOPRIGHT,UIParent,TOPRIGHT,-1044,-4")
        S(E.db, "movers", "WTGameBarAnchor", "TOPLEFT,UIParent,TOPLEFT,682,-68")
        S(E.db, "movers", "WTMinimapButtonBarAnchor", "TOPRIGHT,UIParent,TOPRIGHT,-4,-264")
        S(E.db, "movers", "WTRaidMarkersBarAnchor", "BOTTOMRIGHT,UIParent,BOTTOMRIGHT,-4,264")
        S(E.db, "movers", "WTSwitchButtonBarMover", "TOPRIGHT,UIParent,TOPRIGHT,-4,-245")
    end

    if hasNutsAndBolts and E.db["NutsAndBolts"] then
        E.db["NutsAndBolts"]["ElvUIPanels"] = E.db["NutsAndBolts"]["ElvUIPanels"] or {}
        E.db["NutsAndBolts"]["ElvUIPanels"]["bottom"] = E.db["NutsAndBolts"]["ElvUIPanels"]["bottom"] or {}
        E.db["NutsAndBolts"]["ElvUIPanels"]["bottom"]["height"] = 26
        E.db["NutsAndBolts"]["ElvUIPanels"]["bottom"]["shadows"] = true
        E.db["NutsAndBolts"]["ObjectiveTracker"] = E.db["NutsAndBolts"]["ObjectiveTracker"] or {}
        E.db["NutsAndBolts"]["ObjectiveTracker"]["enable"] = true
    end


    -- =====================================================================
    -- 3. SMARTE FALLBACKS (Korrektur, falls Plugins fehlen)
    -- =====================================================================
    if not hasEltruism then
        if E.db.unitframe.units.boss and E.db.unitframe.units.boss.health then 
            E.db.unitframe.units.boss.health.text_format = "[healthcolor][health:current-percent]" 
        end
        if E.db.unitframe.units.focus and E.db.unitframe.units.focus.name then 
            E.db.unitframe.units.focus.name.text_format = "[namecolor][name:medium]" 
        end
        if E.db.unitframe.units.party and E.db.unitframe.units.party.customTexts and E.db.unitframe.units.party.customTexts["A-UI_Status"] then
            E.db.unitframe.units.party.customTexts["A-UI_Status"].text_format = "[status]"
        end
        if E.db.unitframe.units.raid3 and E.db.unitframe.units.raid3.customTexts and E.db.unitframe.units.raid3.customTexts["EltreumRaid3Name"] then
            E.db.unitframe.units.raid3.customTexts["EltreumRaid3Name"] = nil
        end
        if E.db.unitframe.units.tank and E.db.unitframe.units.tank.name then 
            E.db.unitframe.units.tank.name.text_format = "[namecolor][name:medium]" 
        end
    end

    -- 4. ElvUI zwingen, das neue Profil live zu updaten
    E:UpdateAll(true)
    
    -- Setze den Installations-Marker
    E.db.AUI.install_version = "1.7"
    
    -- 5. Automatisch auf den Endscreen wechseln (letzte Seite)
    PI:SetPage(#AUI.InstallerData.Pages)
end

local function Step3()
    PluginInstallFrame.SubTitle:Show()
    PluginInstallFrame.SubTitle:SetText(L["Layout Installation"])
    
    PluginInstallFrame.Desc1:Show()
    PluginInstallFrame.Desc1:SetText(L["Click the button below to install the A-UI main profile."])
    
    PluginInstallFrame.Desc2:Show()
    PluginInstallFrame.Desc2:SetText(L["Profile tags are calculated live and adjusted to your installed addons."])
    
    PluginInstallFrame.Desc3:Hide()
    
    PluginInstallFrame.Option1:Show()
    PluginInstallFrame.Option1:SetText(L["Install Layout"])
    PluginInstallFrame.Option1:SetScript("OnClick", InstallLayout)
    
    PluginInstallFrame.Option2:Hide()
end

-- =====================================================================
-- SEITE 4: ENDSCREEN
-- =====================================================================
local function Step4()
    PluginInstallFrame.SubTitle:Show()
    PluginInstallFrame.SubTitle:SetText(L["Installation Complete"])
    
    PluginInstallFrame.Desc1:Show()
    PluginInstallFrame.Desc1:SetText(L["Your A-UI layout has been successfully configured!"])
    
    PluginInstallFrame.Desc2:Show()
    PluginInstallFrame.Desc2:SetText(L["Your interface is now ready. Every module can be adjusted in /ec under A-UI."])
    
    PluginInstallFrame.Desc3:Show()
    PluginInstallFrame.Desc3:SetText(L["Have fun and good loot!"])
    
    PluginInstallFrame.Option1:Show()
    PluginInstallFrame.Option1:SetText(L["Close"])
    PluginInstallFrame.Option1:SetScript("OnClick", function()
        PluginInstallFrame:Hide()
        ReloadUI()
    end)
    PluginInstallFrame.Option2:Hide()
end

-- =====================================================================
-- INSTALLER REGISTRIEREN
-- =====================================================================
AUI.InstallerData = {
    Title = "|cff00ffd2A-UI|r " .. (L["Installation"] or "Installation"),
    Name = "A-UI",
    Pages = {
        [1] = Step1,
        [2] = Step2,
        [3] = Step3,
        [4] = Step4,
    },
    Step1 = Step1,
    Step2 = Step2,
    Step3 = Step3,
    Step4 = Step4
}

-- Seite "Plugins" nur, wenn ein unterstuetztes Plugin aktiv ist
local function BuildPages()
    local pages = { Step1 }
    if #ActivePlugins() > 0 then pages[#pages + 1] = Step2 end
    pages[#pages + 1] = Step3
    pages[#pages + 1] = Step4
    AUI.InstallerData.Pages = pages
end

function AUI:RunInstaller()
    BuildPages()
    PI:Queue(AUI.InstallerData)
end

E:RegisterChatCommand("aui", function() AUI:RunInstaller() end)