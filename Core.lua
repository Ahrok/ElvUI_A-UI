local addonName, Engine = ...
addonName = addonName or "ElvUI_A-UI"

local E, L, V, P, G = unpack(ElvUI)
local AUI = E:NewModule('A-UI', 'AceEvent-3.0', 'AceHook-3.0')
local EP = LibStub("LibElvUIPlugin-1.0")

-- =====================================================================
-- 0. GLOBALE VERSIONS-ERKENNUNG (FÜR ALLE MODULE VERFÜGBAR)
-- =====================================================================
local tocVersion = tonumber((select(4, GetBuildInfo()))) or 0
AUI.tocVersion = tocVersion
AUI.isRetail   = (tocVersion >= 100000)
AUI.isTBC      = (tocVersion >= 20000 and tocVersion < 30000)
AUI.isForever  = (tocVersion < 20000)

AUI.loginTime = GetTime()

-- Version dynamisch aus der .toc ermitteln
AUI.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(addonName, "Version"))
    or "1.8.0"

-- =====================================================================
-- 1. DEFAULTS IN ELVUI'S P-TABLE
-- =====================================================================
P["AUI"] = {
    microbar = {
        enable = true,
        size = 21,
        spacing = 13,
        buttonsPerRow = 17,
        reverseOrder = false,
        mouseover = false,
        visibilityStr = "[petbattle] hide; [vehicleui] hide; show",
        showMailButton = true,
        hideMailEmpty = false,
        hideMinimapMail = false,   -- Post-Symbol an der Minimap ausblenden (Microbar zeigt die Post)
        showCalendarButton = true,
        showTeleportButton = true,
        showAltsButton = true,
        showDelveButton = true,
        showLFGButton = true,
        
        extendedGuildTooltip = true,
        extendedSystemTooltip = true,
        extendedCharacterTooltip = true,
        extendedProfessionTooltip = true,
        extendedTalentTooltip = true,
        extendedAdventureTooltip = true,
        extendedLFDTooltip = true,
        
        tooltipBackdropAlpha = 0.8,
        tooltipBackdropColorEnable = false,
        tooltipBackdropColor = { r = 0.1, g = 0.1, b = 0.1 },
        tooltipBorderColorEnable = false,
        tooltipBorderClassColor = false,
        tooltipBorderColor = { r = 1, g = 1, b = 1 },

        titleFontSize = 16,
        titleColorMode = "CLASS",
        titleColor = { r = 1, g = 0.82, b = 0 },

        barPadding = 4,
        barBackdrop = true,
        barBackdropAlpha = 0.5,
        barBackdropColorEnable = false,
        barBackdropClassColor = false,
        barBackdropColor = { r = 0.1, g = 0.1, b = 0.1 },
        barBorder = true,
        barBorderColorEnable = false,
        barBorderClassColor = true,
        barBorderColor = { r = 1, g = 1, b = 1 },
        buttonBackdrop = true,
        buttonBackdropAlpha = 0.5,
        buttonBackdropColorEnable = false,
        buttonBackdropClassColor = false,
        buttonBackdropColor = { r = 0.1, g = 0.1, b = 0.1 },
        buttonBorder = true,
        buttonBorderColorEnable = false,
        buttonBorderClassColor = true,
        buttonBorderColor = { r = 1, g = 1, b = 1 },
        customIcons = {},
        desaturateAll = false,
        colorAll = false,
        globalClassColor = false,
        globalIconColor = { r = 1, g = 1, b = 1 },
        individualIconColors = {},
        
        glowEnable = true,
        glowType = "pixel",
        talentGlow = true,
        mailGlow = true,
        vaultGlow = true,
        calendarGlow = true,
        collectionsGlow = true,
        
        mailColorEnable = true,
        mailColor = { r = 0, g = 1, b = 0 },
        fisheye = true,
    },
    map = {
        enablePins = true,
        pinSize = 12,
        pinScaleMin = 1,
        pinScaleMax = 1,
        delvePins = true,
    },
    coloring = {
        gradients = {
            enable = false,
            mode = "CLASS",
            orientation = "HORIZONTAL",
            customColor1 = { r = 0, g = 0.8, b = 1, a = 1 },
            customColor2 = { r = 0, g = 0.2, b = 0.5, a = 1 },
            player = true,
            target = true,
            focus = true,
            group = true,
            castbars = true,
            powerbars = true,
            nameplates = true,
            details = true,
        },
        datatexts = {
            enable = true,
            colorMode = "CLASS", 
            customColor = { r = 1, g = 0.82, b = 0 }, 
            gradientColor = { r = 1, g = 0.2, b = 0 },
        },
        borders = {
            topBottom = { enable = false, colorMode = "CLASS_GRADIENT", color1 = {r=1,g=0.82,b=0}, color2 = {r=1,g=0.2,b=0}, color3 = {r=0.5,g=0,b=0} },
            minimap = { enable = false, colorMode = "CLASS_GRADIENT", color1 = {r=1,g=0.82,b=0}, color2 = {r=1,g=0.2,b=0}, orientation = "HORIZONTAL" },
            leftChat = { enable = false, colorMode = "CLASS_GRADIENT", color1 = {r=1,g=0.82,b=0}, color2 = {r=1,g=0.2,b=0}, invert = false },
            rightChat = { enable = false, colorMode = "CLASS_GRADIENT", color1 = {r=1,g=0.82,b=0}, color2 = {r=1,g=0.2,b=0}, invert = false },
        }
    }
}

-- =====================================================================
-- 2. HILFSFUNKTIONEN
-- =====================================================================
local function InsertDefaults(db, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if db[k] == nil then db[k] = {} end
            InsertDefaults(db[k], v)
        else
            if db[k] == nil then db[k] = v end
        end
    end
end

local function IsAddonActive(id)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(id)
    elseif IsAddonLoaded then
        return IsAddonLoaded(id)
    end
    return false
end

function AUI:InitDelveDatabase()
    if not AUI.isRetail then return end
    _G["ElvUI_AUIDB"] = _G["ElvUI_AUIDB"] or {}
    local DB = _G["ElvUI_AUIDB"]
    
    DB.DelveStats = DB.DelveStats or {
        history = {},
        bestTimes = {},
        totalRuns = 0
    }
    
    AUI.DB = DB
end

-- =====================================================================
-- 3. PROFIL-UPDATE CALLBACK
-- =====================================================================
function AUI:ProfileUpdate()
    if InCombatLockdown() then return end
    E.db.AUI = E.db.AUI or {}
    InsertDefaults(E.db.AUI, P.AUI)
    
    if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end
    if AUI.UpdateIcons then AUI:UpdateIcons() end
    if AUI.RefreshMapPins then AUI:RefreshMapPins() end
    if AUI.ColorDatatextFonts then AUI:ColorDatatextFonts() end
    if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end
    if AUI.UpdateGradients then AUI:UpdateGradients() end
end

-- =====================================================================
-- 4. OPTIONEN MENÜ-GENERATOR (RAHMEN)
-- =====================================================================
local function GetBorderOptions(name, order, dbKey, isThreeColor)
    local group = {
        order = order, type = "group", name = name,
        get = function(info) return E.db.AUI.coloring.borders[dbKey][info[#info]] end,
        set = function(info, value) E.db.AUI.coloring.borders[dbKey][info[#info]] = value; if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end end,
        args = {
            enable = { order = 1, type = "toggle", name = L["Enable"], width = "full" },
            colorMode = {
                order = 2, type = "select", name = L["Color Mode"],
                disabled = function() return not E.db.AUI.coloring.borders[dbKey].enable end,
                values = { 
                    ["CLASS"] = L["Class Color"], 
                    ["CUSTOM"] = L["Custom Color"], 
                    ["GRADIENT"] = "Farbverlauf", 
                    ["CLASS_GRADIENT"] = "Klassenverlauf" 
                }
            },
            color1 = {
                order = 3, type = "color", name = isThreeColor and L["Color 1 (Left)"] or L["Color 1 (Start)"], hasAlpha = false,
                disabled = function() local m = E.db.AUI.coloring.borders[dbKey].colorMode; return not E.db.AUI.coloring.borders[dbKey].enable or m == "CLASS" or m == "CLASS_GRADIENT" end,
                get = function() local t = E.db.AUI.coloring.borders[dbKey].color1; return t.r, t.g, t.b, 1 end,
                set = function(_, r, g, b) local t = E.db.AUI.coloring.borders[dbKey].color1; t.r, t.g, t.b = r, g, b; if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end end,
            },
            color2 = {
                order = 4, type = "color", name = isThreeColor and L["Color 2 (Middle)"] or L["Color 2 (End)"], hasAlpha = false,
                disabled = function() local m = E.db.AUI.coloring.borders[dbKey].colorMode; return not E.db.AUI.coloring.borders[dbKey].enable or m == "CLASS" or m == "CLASS_GRADIENT" or m == "CUSTOM" end,
                get = function() local t = E.db.AUI.coloring.borders[dbKey].color2; return t.r, t.g, t.b, 1 end,
                set = function(_, r, g, b) local t = E.db.AUI.coloring.borders[dbKey].color2; t.r, t.g, t.b = r, g, b; if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end end,
            },
            color3 = isThreeColor and {
                order = 5, type = "color", name = L["Color 3 (Right)"], hasAlpha = false,
                disabled = function() local m = E.db.AUI.coloring.borders[dbKey].colorMode; return not E.db.AUI.coloring.borders[dbKey].enable or m == "CLASS" or m == "CLASS_GRADIENT" or m == "CUSTOM" end,
                get = function() local t = E.db.AUI.coloring.borders[dbKey].color3; return t.r, t.g, t.b, 1 end,
                set = function(_, r, g, b) local t = E.db.AUI.coloring.borders[dbKey].color3; t.r, t.g, t.b = r, g, b; if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end end,
            } or nil,
        }
    }
    
    if dbKey == "leftChat" or dbKey == "rightChat" then
        group.args.invert = {
            order = 6, type = "toggle", name = L["Invert Gradient"],
            disabled = function() local m = E.db.AUI.coloring.borders[dbKey].colorMode; return not E.db.AUI.coloring.borders[dbKey].enable or m == "CLASS" or m == "CUSTOM" end,
        }
    elseif dbKey == "minimap" then
        group.args.orientation = {
            order = 6, type = "select", name = L["Gradient Direction"], width = "double",
            disabled = function() local m = E.db.AUI.coloring.borders[dbKey].colorMode; return not E.db.AUI.coloring.borders[dbKey].enable or m == "CLASS" or m == "CUSTOM" end,
            values = {
                ["HORIZONTAL"] = L["Left to Right"],
                ["HORIZONTAL_REV"] = L["Right to Left"],
                ["VERTICAL"] = L["Bottom to Top"],
                ["VERTICAL_REV"] = L["Top to Bottom"]
            }
        }
    end
    
    return group
end

-- =====================================================================
-- 5. OPTIONEN
-- =====================================================================
function AUI:InsertOptions()
    E.Options.args.AUI = {
        type = "group",
        name = "|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI.tga:16:16|t |cff00ffd2A-UI|r",
        args = {
            installer = {
                type = "group", 
                name = L["A-UI Installer"], 
                order = 1,
                args = {
                    header = {
                        order = 1,
                        type = "header",
                        name = "|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI.tga:16:16|t |cff00ffd2" .. L["A-UI Installation & Profile"] .. "|r",
                    },
                    welcome = {
                        order = 2,
                        type = "description",
                        name = function()
                            local name = UnitName("player") or ""
                            return string.format(L["AUI_WELCOME"], "|cff00ffd2" .. name .. "|r", "|cff00ffd2" .. tostring(AUI.version or "") .. "|r") .. "\n"
                        end,
                        fontSize = "medium",
                    },
                    addonList = {
                        order = 2.5,
                        type = "description",
                        -- nur anzeigen, wenn eines der Plugins tatsaechlich aktiv ist
                        hidden = function()
                            for _, id in ipairs({ "ElvUI_EltreumUI", "ElvUI_WindTools", "ElvUI_NutsAndBolts" }) do
                                if IsAddonActive(id) then return false end
                            end
                            return true
                        end,
                        name = function()
                            local text = L["A-UI uses synergies with the following ElvUI plugins:"] .. "\n\n"
                            local plugins = {
                                { id = "ElvUI_EltreumUI", name = "Eltreum UI" },
                                { id = "ElvUI_WindTools", name = "WindTools" },
                                { id = "ElvUI_NutsAndBolts", name = "Nuts & Bolts" },
                            }
                            for _, p in ipairs(plugins) do
                                if IsAddonActive(p.id) then
                                    text = text .. "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t |cff00ff00" .. p.name .. "|r\n"
                                end
                            end
                            return text .. "\n"
                        end,
                        fontSize = "medium",
                    },
                    installGroup = {
                        name = L["Layout Installation"],
                        type = "group", order = 3, guiInline = true,
                        args = {
                            desc1 = { order = 1, type = "description", name = L["AUI_INSTALL_DESC"], width = "full" },
                            installBtn = { order = 2, type = "execute", name = L["Run Installer"], func = function() if AUI.RunInstaller then AUI:RunInstaller() end end },
                        },
                    },
                    transferGroup = {
                        name = L["Profile Transfer"],
                        type = "group", order = 4, guiInline = true,
                        args = {
                            desc2 = { order = 1, type = "description", name = L["AUI_TRANSFER_DESC"], width = "full" },
                            exportBtn = { order = 2, type = "execute", name = L["Export"], func = function() if AUI.ExportProfile then AUI:ExportProfile() end end },
                            importBtn = { order = 3, type = "execute", name = L["Import"], func = function() if AUI.ShowTransferWindow then AUI:ShowTransferWindow(false) end end },
                        },
                    },
                },
            },
            microbar = {
                type = "group", name = L["Microbar"], order = 2,
                get = function(info) return E.db.AUI.microbar[info[#info]] end,
                set = function(info, value) 
                    E.db.AUI.microbar[info[#info]] = value
                    if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end
                    if AUI.UpdateIcons then AUI:UpdateIcons() end 
                end,
                args = {
                    enable = { 
                        order = 1, type = "toggle", name = L["Enable"],
                        set = function(info, value)
                            E.db.AUI.microbar.enable = value
                            E:StaticPopup_Show("PRIVATE_RL")
                        end
                    },
                    barGroup = {
                        order = 2, type = "group", name = L["Main Bar"], guiInline = true,
                        args = {
                            barPadding = { order = 1, type = "range", name = L["Padding"], min = 0, max = 30, step = 1 },
                            barBackdropGroup = {
                                order = 2, type = "group", name = L["Backdrop"], guiInline = true,
                                args = {
                                    barBackdrop = { order = 1, type = "toggle", name = L["Enable"] },
                                    barBackdropAlpha = { order = 2, type = "range", name = L["Alpha"], min = 0, max = 1, step = 0.05, disabled = function() return not E.db.AUI.microbar.barBackdrop end },
                                    barBackdropColorEnable = { order = 3, type = "toggle", name = L["Colorize"], disabled = function() return not E.db.AUI.microbar.barBackdrop end },
                                    barBackdropClassColor = { order = 4, type = "toggle", name = L["Class Color"], disabled = function() return not E.db.AUI.microbar.barBackdrop or not E.db.AUI.microbar.barBackdropColorEnable end },
                                    barBackdropColor = { order = 5, type = "color", name = L["Color"], hasAlpha = false, disabled = function() return not E.db.AUI.microbar.barBackdrop or not E.db.AUI.microbar.barBackdropColorEnable or E.db.AUI.microbar.barBackdropClassColor end, get = function() local t = E.db.AUI.microbar.barBackdropColor; return t.r, t.g, t.b, 1 end, set = function(_, r, g, b) local t = E.db.AUI.microbar.barBackdropColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end end },
                                }
                            },
                            barBorderGroup = {
                                order = 3, type = "group", name = L["Border"], guiInline = true,
                                args = {
                                    barBorder = { order = 1, type = "toggle", name = L["Enable"] },
                                    barBorderColorEnable = { order = 2, type = "toggle", name = L["Colorize"], disabled = function() return not E.db.AUI.microbar.barBorder end },
                                    barBorderClassColor = { order = 3, type = "toggle", name = L["Class Color"], disabled = function() return not E.db.AUI.microbar.barBorder or not E.db.AUI.microbar.barBorderColorEnable end },
                                    barBorderColor = { order = 4, type = "color", name = L["Color"], hasAlpha = false, disabled = function() return not E.db.AUI.microbar.barBorder or not E.db.AUI.microbar.barBorderColorEnable or E.db.AUI.microbar.barBorderClassColor end, get = function() local t = E.db.AUI.microbar.barBorderColor; return t.r, t.g, t.b, 1 end, set = function(_, r, g, b) local t = E.db.AUI.microbar.barBorderColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end end },
                                }
                            }
                        }
                    },
                    buttonGroup = {
                        order = 3, type = "group", name = L["Buttons"], guiInline = true,
                        args = {
                            size = { order = 1, type = "range", name = L["Size"], min = 12, max = 50, step = 1 },
                            spacing = { order = 2, type = "range", name = L["Spacing"], min = -5, max = 50, step = 1 },
                            buttonsPerRow = { order = 3, type = "range", name = L["Per Row"], min = 1, max = 30, step = 1 },
                            reverseOrder = { order = 4, type = "toggle", name = L["Reverse Order"] },
                            btnBackdropGroup = {
                                order = 5, type = "group", name = L["Backdrop"], guiInline = true,
                                args = {
                                    buttonBackdrop = { order = 1, type = "toggle", name = L["Enable"] },
                                    buttonBackdropAlpha = { order = 2, type = "range", name = L["Alpha"], min = 0, max = 1, step = 0.05, disabled = function() return not E.db.AUI.microbar.buttonBackdrop end },
                                    buttonBackdropColorEnable = { order = 3, type = "toggle", name = L["Colorize"], disabled = function() return not E.db.AUI.microbar.buttonBackdrop end },
                                    buttonBackdropClassColor = { order = 4, type = "toggle", name = L["Class Color"], disabled = function() return not E.db.AUI.microbar.buttonBackdrop or not E.db.AUI.microbar.buttonBackdropColorEnable end },
                                    buttonBackdropColor = { order = 5, type = "color", name = L["Color"], hasAlpha = false, disabled = function() return not E.db.AUI.microbar.buttonBackdrop or not E.db.AUI.microbar.buttonBackdropColorEnable or E.db.AUI.microbar.buttonBackdropClassColor end, get = function() local t = E.db.AUI.microbar.buttonBackdropColor; return t.r, t.g, t.b, 1 end, set = function(_, r, g, b) local t = E.db.AUI.microbar.buttonBackdropColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end end },
                                }
                            },
                            btnBorderGroup = {
                                order = 6, type = "group", name = L["Border"], guiInline = true,
                                args = {
                                    buttonBorder = { order = 1, type = "toggle", name = L["Enable"] },
                                    buttonBorderColorEnable = { order = 2, type = "toggle", name = L["Colorize"], disabled = function() return not E.db.AUI.microbar.buttonBorder end },
                                    buttonBorderClassColor = { order = 3, type = "toggle", name = L["Class Color"], disabled = function() return not E.db.AUI.microbar.buttonBorder or not E.db.AUI.microbar.buttonBorderColorEnable end },
                                    buttonBorderColor = { order = 4, type = "color", name = L["Color"], hasAlpha = false, disabled = function() return not E.db.AUI.microbar.buttonBorder or not E.db.AUI.microbar.buttonBorderColorEnable or E.db.AUI.microbar.buttonBorderClassColor end, get = function() local t = E.db.AUI.microbar.buttonBorderColor; return t.r, t.g, t.b, 1 end, set = function(_, r, g, b) local t = E.db.AUI.microbar.buttonBorderColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end end },
                                }
                            }
                        }
                    },
                    tooltips = {
                        order = 10, type = "group", name = L["Icon Tooltips"],
                        args = {
                            info = { order = 0, type = "description", name = L["AUI_ICON_TOOLTIPS_DESC"], fontSize = "medium" },
                            extendedGuildTooltip = { order = 1, type = "toggle", name = L["Guild Roster"], width = "full" },
                            extendedSystemTooltip = { order = 2, type = "toggle", name = L["System Stats"], width = "full" },
                            extendedCharacterTooltip = { order = 3, type = "toggle", name = L["Character Stats"], width = "full" },
                            extendedProfessionTooltip = { order = 4, type = "toggle", name = L["Profession Stats"], width = "full" },
                            extendedTalentTooltip = { order = 5, type = "toggle", name = L["Talent Stats"], width = "full" },
                            extendedAdventureTooltip = AUI.isRetail and { order = 6, type = "toggle", name = L["Adventure Guide Stats"], width = "full" } or nil,
                            extendedLFDTooltip = { order = 7, type = "toggle", name = L["Group Finder Stats"], width = "full" },
                            
                            appearanceGroup = {
                                order = 10, type = "group", name = L["Appearance"], guiInline = true,
                                args = {
                                    bgHeader = { order = 1, type = "header", name = L["Backdrop"] },
                                    tooltipBackdropAlpha = { order = 2, type = "range", name = L["Alpha"], min = 0, max = 1, step = 0.05 },
                                    tooltipBackdropColorEnable = { order = 3, type = "toggle", name = L["Colorize"] },
                                    tooltipBackdropColor = {
                                        order = 4, type = "color", name = L["Color"], hasAlpha = false,
                                        disabled = function() return not E.db.AUI.microbar.tooltipBackdropColorEnable end,
                                        get = function() local t = E.db.AUI.microbar.tooltipBackdropColor; return t.r, t.g, t.b, 1 end,
                                        set = function(_, r, g, b) local t = E.db.AUI.microbar.tooltipBackdropColor; t.r, t.g, t.b = r, g, b; end,
                                    },
                                    borderHeader = { order = 5, type = "header", name = L["Border"] },
                                    tooltipBorderColorEnable = { order = 6, type = "toggle", name = L["Colorize"] },
                                    tooltipBorderClassColor = { 
                                        order = 7, type = "toggle", name = L["Class Color"], 
                                        disabled = function() return not E.db.AUI.microbar.tooltipBorderColorEnable end 
                                    },
                                    tooltipBorderColor = {
                                        order = 8, type = "color", name = L["Color"], hasAlpha = false,
                                        disabled = function() return not E.db.AUI.microbar.tooltipBorderColorEnable or E.db.AUI.microbar.tooltipBorderClassColor end,
                                        get = function() local t = E.db.AUI.microbar.tooltipBorderColor; return t.r, t.g, t.b, 1 end,
                                        set = function(_, r, g, b) local t = E.db.AUI.microbar.tooltipBorderColor; t.r, t.g, t.b = r, g, b; end,
                                    },
                                    titleHeader = { order = 10, type = "header", name = L["Headers"] },
                                    titleFontSize = { order = 11, type = "range", name = L["Font Size"], min = 8, max = 24, step = 1 },
                                    titleColorMode = { 
                                        order = 12, type = "select", name = L["Coloring"], 
                                        values = { ["DEFAULT"] = L["Default (Gold)"], ["CLASS"] = L["Class Color"], ["CUSTOM"] = L["Custom Color"] } 
                                    },
                                    titleColor = {
                                        order = 13, type = "color", name = L["Custom Color"], hasAlpha = false,
                                        disabled = function() return E.db.AUI.microbar.titleColorMode ~= "CUSTOM" end,
                                        get = function() local t = E.db.AUI.microbar.titleColor; return t.r, t.g, t.b, 1 end,
                                        set = function(_, r, g, b) local t = E.db.AUI.microbar.titleColor; t.r, t.g, t.b = r, g, b; end,
                                    },
                                }
                            }
                        }
                    },
                    visibilityGroup = {
                        order = 15, type = "group", name = L["Visibility"], guiInline = true,
                        args = {
                            mouseover = { order = 1, type = "toggle", name = L["Show on Mouseover"] },
                            showMailButton = { order = 2, type = "toggle", name = L["Show Mail Button"], set = function(_, v) E.db.AUI.microbar.showMailButton = v; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end; end },
                            hideMailEmpty = { order = 3, type = "toggle", name = L["Hide if Empty"], disabled = function() return not E.db.AUI.microbar.showMailButton end },
                            hideMinimapMail = { order = 3.5, type = "toggle", name = L["Hide minimap mail icon"],
                                desc = L["Hides the mail icon at the minimap; the microbar already shows new mail."],
                                set = function(_, v) E.db.AUI.microbar.hideMinimapMail = v; if AUI.UpdateMinimapMail then AUI:UpdateMinimapMail() end end },
                            showCalendarButton = { order = 4, type = "toggle", name = L["Show Calendar Button"], set = function(_, v) E.db.AUI.microbar.showCalendarButton = v; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end; end },
                            showTeleportButton = { order = 5, type = "toggle", name = L["Show Teleport Button"], set = function(_, v) E.db.AUI.microbar.showTeleportButton = v; if AUI.UpdateMicrobar then AUI:UpdateMicrobar() end; end },
                            spacerVis = { order = 6, type = "description", name = " ", width = "full" },
                            visibilityStr = { order = 7, type = "input", width = "full", name = L["Macro Conditionals"], desc = "[combat] hide; [vehicleui] hide; show" },
                        }
                    },
                    iconEffects = {
                        order = 20, type = "group", name = L["Icon Effects"],
                        args = {
                            headerGlows = { order = 1, type = "header", name = L["Notifications"] },
                            talentGlow = { order = 2, type = "toggle", name = L["Talent Glow"], width = 1.0, disabled = function() return not E.db.AUI.microbar.glowEnable end },
                            vaultGlow = AUI.isRetail and { order = 3, type = "toggle", name = L["Vault Glow"], width = 1.0, disabled = function() return not E.db.AUI.microbar.glowEnable end } or nil,
                            calendarGlow = { order = 4, type = "toggle", name = L["Calendar Glow"], width = 1.0, disabled = function() return not E.db.AUI.microbar.glowEnable end },
                            collectionsGlow = AUI.isRetail and { order = 5, type = "toggle", name = L["Collections Glow"], width = 1.5, disabled = function() return not E.db.AUI.microbar.glowEnable end } or nil,
                            mailGlow = { order = 6, type = "toggle", name = L["Mail Glow"], width = 1.0, disabled = function() return not E.db.AUI.microbar.glowEnable end },
                            spacer1 = { order = 7, type = "description", name = "\n", width = "full" },
                            glowEnable = {
                                order = 8, type = "toggle", name = "|cff00ffd2" .. (L["Enable Glow Effects"]) .. "|r",
                                width = 1.2,
                            },
                            glowStyle = {
                                order = 9, type = "select", name = L["Global Glow Effect"],
                                width = 1.3,
                                disabled = function() return not E.db.AUI.microbar.glowEnable end,
                                values = { ["pixel"] = L["Pixel Glow"], ["autocast"] = L["AutoCast Glow"], ["blizzard"] = L["Blizzard Standard"] },
                                get = function() return E.db.AUI.microbar.glowType or "pixel" end,
                                set = function(_, v) E.db.AUI.microbar.glowType = v; if AUI.UpdateIcons then AUI:UpdateIcons() end end,
                            },
                            spacer2 = { order = 10, type = "description", name = "\n", width = "full" },
                            mailColorEnable = { order = 11, type = "toggle", name = L["Colorize on Mail"], width = 1.2 },
                            mailColor = { 
                                order = 12, type = "color", name = L["Color"], width = 0.5,
                                disabled = function() return not E.db.AUI.microbar.mailColorEnable end,
                                get = function() local t = E.db.AUI.microbar.mailColor; return t.r, t.g, t.b, 1 end,
                                set = function(_, r, g, b) local t = E.db.AUI.microbar.mailColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateIcons then AUI:UpdateIcons() end end 
                            },
                            headerAnims = { order = 20, type = "header", name = L["Animations"] },
                            fisheye = { order = 21, type = "toggle", name = L["Fish-Eye Hover"], width = "full" },
                        }
                    },
                    iconSelection = {
                        order = 30, type = "group", name = L["Icon Selection"],
                        args = {
                            headerColors = { order = 1, type = "header", name = L["Colors"] },
                            desaturateAll = { order = 2, type = "toggle", name = L["Desaturate All"], set = function(_, v) E.db.AUI.microbar.desaturateAll = v; if AUI.UpdateIcons then AUI:UpdateIcons() end end },
                            colorAll = { order = 3, type = "toggle", name = L["Color All"], set = function(_, v) E.db.AUI.microbar.colorAll = v; if AUI.UpdateIcons then AUI:UpdateIcons() end end },
                            globalClassColor = { order = 4, type = "toggle", name = L["Class Color"], disabled = function() return not E.db.AUI.microbar.colorAll end, set = function(_, v) E.db.AUI.microbar.globalClassColor = v; if AUI.UpdateIcons then AUI:UpdateIcons() end end },
                            globalIconColor = { order = 5, type = "color", name = L["Color"], disabled = function() return not E.db.AUI.microbar.colorAll or E.db.AUI.microbar.globalClassColor end, get = function() local t = E.db.AUI.microbar.globalIconColor; return t.r, t.g, t.b, 1 end, set = function(_, r, g, b) local t = E.db.AUI.microbar.globalIconColor; t.r, t.g, t.b = r, g, b; if AUI.UpdateIcons then AUI:UpdateIcons() end end },
                            spacerGlobal = { order = 6, type = "description", name = " ", width = "full" },
                            headerIndividuals = { order = 7, type = "header", name = L["Icon Customization"] },
                            info = { order = 8, type = "description", name = L["Choose icons and individual colors below."], fontSize = "medium", width = "full" }
                        }
                    },
                },
            },
            map = {
                type = "group", name = L["World Map"], order = 3,
                get = function(info) return E.db.AUI.map[info[#info]] end,
                set = function(info, value) E.db.AUI.map[info[#info]] = value; if AUI.RefreshMapPins then AUI:RefreshMapPins() end end,
                args = {
                    header = { order = 1, type = "header", name = L["Custom Map Pins"] },
                    enablePins = { order = 2, type = "toggle", name = L["Enable Pins"], width = "full" },
                    pinSize = { 
                        order = 3, type = "range", name = L["Pin Size"], min = 8, max = 30, step = 1,
                        disabled = function() return not E.db.AUI.map.enablePins end 
                    },
                    spacer = { order = 4, type = "description", name = "\n", width = "full" },  
                    pinScaleMin = { 
                        order = 5, type = "range", name = L["Zoom-Out Factor"], min = 0.75, max = 1.5, step = 0.05,
                        disabled = function() return not E.db.AUI.map.enablePins end 
                    },
                    pinScaleMax = { 
                        order = 6, type = "range", name = L["Zoom-In Factor"], min = 0.75, max = 1.5, step = 0.05,
                        disabled = function() return not E.db.AUI.map.enablePins end 
                    },
                }
            },
            coloring = {
                type = "group", name = L["Coloring"], order = 4, childGroups = "tab",
                args = {
                    gradients = {
                        order = 1, type = "group", name = L["Gradients"],
                        args = {
                            generalGradient = {
                                order = 1, type = "group", name = L["Gradient Settings"], guiInline = true,
                                args = {
                                    enable = {
                                        order = 1, type = "toggle", name = L["Enable Gradients"],
                                        desc = L["Enables color gradients for status bars and unitframes."],
                                        get = function() return E.db.AUI.coloring.gradients.enable end,
                                        set = function(_, val)
                                            E.db.AUI.coloring.gradients.enable = val
                                            if AUI.UpdateGradients then AUI:UpdateGradients() end
                                        end,
                                    },
                                    mode = {
                                        order = 2, type = "select", name = L["Gradient Mode"],
                                        values = {
                                            ["CLASS"] = L["Class Color -> Dark"],
                                            ["CUSTOM"] = L["Custom Colors"],
                                            ["HEALTH"] = L["Dynamic by Health (Green/Yellow/Red)"],
                                        },
                                        disabled = function() return not E.db.AUI.coloring.gradients.enable end,
                                        get = function() return E.db.AUI.coloring.gradients.mode end,
                                        set = function(_, val)
                                            E.db.AUI.coloring.gradients.mode = val
                                            if AUI.UpdateGradients then AUI:UpdateGradients() end
                                        end,
                                    },
                                    orientation = {
                                        order = 3, type = "select", name = L["Gradient Direction"],
                                        values = {
                                            ["HORIZONTAL"] = L["Horizontal (Left -> Right)"],
                                            ["VERTICAL"] = L["Vertical (Top -> Bottom)"],
                                        },
                                        disabled = function() return not E.db.AUI.coloring.gradients.enable end,
                                        get = function() return E.db.AUI.coloring.gradients.orientation end,
                                        set = function(_, val)
                                            E.db.AUI.coloring.gradients.orientation = val
                                            if AUI.UpdateGradients then AUI:UpdateGradients() end
                                        end,
                                    },
                                    customColor1 = {
                                        order = 4, type = "color", name = L["Start Color"], hasAlpha = true,
                                        disabled = function() return not E.db.AUI.coloring.gradients.enable or E.db.AUI.coloring.gradients.mode ~= "CUSTOM" end,
                                        get = function()
                                            local c = E.db.AUI.coloring.gradients.customColor1
                                            return c.r, c.g, c.b, c.a
                                        end,
                                        set = function(_, r, g, b, a)
                                            E.db.AUI.coloring.gradients.customColor1 = {r=r, g=g, b=b, a=a}
                                            if AUI.UpdateGradients then AUI:UpdateGradients() end
                                        end,
                                    },
                                    customColor2 = {
                                        order = 5, type = "color", name = L["End Color"], hasAlpha = true,
                                        disabled = function() return not E.db.AUI.coloring.gradients.enable or E.db.AUI.coloring.gradients.mode ~= "CUSTOM" end,
                                        get = function()
                                            local c = E.db.AUI.coloring.gradients.customColor2
                                            return c.r, c.g, c.b, c.a
                                        end,
                                        set = function(_, r, g, b, a)
                                            E.db.AUI.coloring.gradients.customColor2 = {r=r, g=g, b=b, a=a}
                                            if AUI.UpdateGradients then AUI:UpdateGradients() end
                                        end,
                                    },
                                },
                            },
                            unitframeGradients = {
                                order = 2, type = "group", name = L["UnitFrames & Bars"], guiInline = true,
                                args = {
                                    player = {
                                        order = 1, type = "toggle", name = PLAYER or L["Player"],
                                        get = function() return E.db.AUI.coloring.gradients.player end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.player = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    target = {
                                        order = 2, type = "toggle", name = TARGET or L["Target"],
                                        get = function() return E.db.AUI.coloring.gradients.target end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.target = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    focus = {
                                        order = 3, type = "toggle", name = FOCUS or L["Focus"],
                                        get = function() return E.db.AUI.coloring.gradients.focus end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.focus = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    group = {
                                        order = 4, type = "toggle", name = L["Party & Raid"],
                                        get = function() return E.db.AUI.coloring.gradients.group end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.group = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    castbars = {
                                        order = 5, type = "toggle", name = L["Castbars"],
                                        get = function() return E.db.AUI.coloring.gradients.castbars end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.castbars = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    powerbars = {
                                        order = 6, type = "toggle", name = L["Power Bars"],
                                        get = function() return E.db.AUI.coloring.gradients.powerbars end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.powerbars = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                },
                            },
                            nameplateGradients = {
                                order = 3, type = "group", name = L["Nameplates & Addons"], guiInline = true,
                                args = {
                                    nameplates = {
                                        order = 1, type = "toggle", name = L["Gradient Nameplate Health"],
                                        get = function() return E.db.AUI.coloring.gradients.nameplates end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.nameplates = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                    details = {
                                        order = 2, type = "toggle", name = L["Gradient Details"],
                                        get = function() return E.db.AUI.coloring.gradients.details end,
                                        set = function(_, val) E.db.AUI.coloring.gradients.details = val; if AUI.UpdateGradients then AUI:UpdateGradients() end end,
                                    },
                                },
                            },
                        },
                    },
                    datatexts = {
                        order = 2, type = "group", name = L["Datatexts"],
                        get = function(info) return E.db.AUI.coloring.datatexts[info[#info]] end,
                        set = function(info, value) 
                            E.db.AUI.coloring.datatexts[info[#info]] = value
                            if AUI.ColorDatatextFonts then AUI:ColorDatatextFonts() end 
                            local DT = E:GetModule('DataTexts')
                            if DT and DT.LoadDataTexts then DT:LoadDataTexts() end
                        end,
                        args = {
                            enable = { order = 1, type = "toggle", name = L["Enable"], width = "full" },
                            colorMode = {
                                order = 2, type = "select", name = L["Color Mode"],
                                disabled = function() return not E.db.AUI.coloring.datatexts.enable end,
                                values = { 
                                    ["CLASS"] = L["Class Color"], 
                                    ["CUSTOM"] = L["Custom Color"], 
                                    ["GRADIENT"] = "Farbverlauf", 
                                    ["CLASS_GRADIENT"] = "Klassenverlauf" 
                                }
                            },
                            customColor = {
                                order = 3, type = "color", name = L["Color 1 (Start)"], hasAlpha = false,
                                disabled = function() local m = E.db.AUI.coloring.datatexts.colorMode; return not E.db.AUI.coloring.datatexts.enable or m == "CLASS" or m == "CLASS_GRADIENT" end,
                                get = function() local t = E.db.AUI.coloring.datatexts.customColor; return t.r, t.g, t.b, 1 end,
                                set = function(_, r, g, b) 
                                    local t = E.db.AUI.coloring.datatexts.customColor; 
                                    t.r, t.g, t.b = r, g, b; 
                                    if AUI.ColorDatatextFonts then AUI:ColorDatatextFonts() end 
                                    local DT = E:GetModule('DataTexts'); if DT and DT.LoadDataTexts then DT:LoadDataTexts() end 
                                end,
                            },
                            gradientColor = {
                                order = 4, type = "color", name = L["Color 2 (End)"], hasAlpha = false,
                                disabled = function() local m = E.db.AUI.coloring.datatexts.colorMode; return not E.db.AUI.coloring.datatexts.enable or m == "CLASS" or m == "CUSTOM" end,
                                get = function() local t = E.db.AUI.coloring.datatexts.gradientColor; return t.r, t.g, t.b, 1 end,
                                set = function(_, r, g, b) 
                                    local t = E.db.AUI.coloring.datatexts.gradientColor; 
                                    t.r, t.g, t.b = r, g, b; 
                                    if AUI.ColorDatatextFonts then AUI:ColorDatatextFonts() end 
                                    local DT = E:GetModule('DataTexts'); if DT and DT.LoadDataTexts then DT:LoadDataTexts() end 
                                end,
                            }
                        }
                    },
                    topBottom = GetBorderOptions(L["Top & Bottom Panels"], 3, "topBottom", true),
                    leftChat = GetBorderOptions(L["Left Chat"], 4, "leftChat", false),
                    rightChat = GetBorderOptions(L["Right Chat"], 5, "rightChat", false),
                    minimap = GetBorderOptions("Minimap", 6, "minimap", false),
                }
            }
        },
    }
    
    if AUI.MicroIcons then
        for i, data in ipairs(AUI.MicroIcons) do
            local dropValues = {}
            if AUI.CuratedIconsList and AUI.CuratedIconsList[i] then
                for path, label in pairs(AUI.CuratedIconsList[i]) do
                    if path == "dynamic_a" or path == "dynamic_b" or path == "dynamic_c" then
                        local day, prefix = date("%d"), (path == "dynamic_a" and "a" or (path == "dynamic_b" and "b" or "c"))
                        local realPath = "Interface\\AddOns\\ElvUI_A-UI\\media\\calendar\\" .. prefix .. day .. ".tga"
                        dropValues[path] = "|T"..realPath..":18:18:0:0:64:64:4:60:4:60|t  "..label
                    elseif path ~= "" and path ~= "portrait" then
                        dropValues[path] = "|T"..path..":18:18:0:0:64:64:4:60:4:60|t  "..label
                    else dropValues[path] = label end
                end
            end
            
            local iconKey = data.blizzBtn
            E.Options.args.AUI.args.microbar.args.iconSelection.args["icon"..i] = {
                order = 10 + (i * 2), type = "select", name = data.name, values = dropValues, width = 1.2,
                get = function() 
                    local icons = E.db.AUI.microbar.customIcons
                    local val = icons[iconKey]
                    if data.blizzBtn == "AUI_CalendarButton" and (not val or val == "") then return "dynamic_a" end 
                    return tostring(val or "") 
                end,
                set = function(_, v) 
                    if data.blizzBtn == "AUI_CalendarButton" and (not v or v == "") then v = "dynamic_a" end 
                    local icons = E.db.AUI.microbar.customIcons
                    icons[iconKey] = (v == "") and nil or v
                    if AUI.UpdateIcons then AUI:UpdateIcons() end 
                end,
            }
            E.Options.args.AUI.args.microbar.args.iconSelection.args["color"..i] = {
                order = 10 + (i * 2) + 1, type = "color", name = "", width = 0.2, disabled = function() return E.db.AUI.microbar.colorAll end, 
                get = function() local c = E.db.AUI.microbar.individualIconColors[i] or {r=1, g=1, b=1}; return c.r, c.g, c.b, 1 end,
                set = function(_, r, g, b) E.db.AUI.microbar.individualIconColors[i] = {r=r, g=g, b=b}; if AUI.UpdateIcons then AUI:UpdateIcons() end end,
            }
        end
    end
end

-- =====================================================================
-- 6. INITIALISIERUNG (Taint-Safe Event Handling)
-- =====================================================================
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
initFrame:SetScript("OnEvent", function(self, event, isLogin, isReload)
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    
    if InCombatLockdown() then return end
    
    -- Sichere Initialisierung nach Abschluss des Ladebildschirms
    if AUI.CreateMicrobar and E.db.AUI.microbar.enable then
        AUI:CreateMicrobar()
    end
    
    if not E.db.AUI.install_version and AUI.RunInstaller then
        AUI:RunInstaller()
    end
    
    if AUI.UpdateBorderColors then AUI:UpdateBorderColors() end
    if AUI.ColorDatatextFonts then AUI:ColorDatatextFonts() end
    if AUI.InitGradients then AUI:InitGradients() end
end)

function AUI:Initialize()
    E.db.AUI = E.db.AUI or {}
    InsertDefaults(E.db.AUI, P.AUI)
    
    -- Hook nur ausführen, wenn nicht im Kampf
    hooksecurefunc(E, "UpdateAll", function() 
        if not InCombatLockdown() then
            AUI:ProfileUpdate()
        end
    end)
    
    EP:RegisterPlugin(addonName, AUI.InsertOptions, nil, AUI.version)
end

E:RegisterModule(AUI:GetName())

_G.ElvUI_AUI_CompartmentClick = function()
    if E.ToggleOptions then E:ToggleOptions() end
    if E.Libs and E.Libs.AceConfigDialog then
        C_Timer.After(0.1, function()
            E.Libs.AceConfigDialog:SelectGroup("ElvUI", "AUI")
        end)
    end
end