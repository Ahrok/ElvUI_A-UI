local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local LCG = LibStub('LibCustomGlow-1.0', true)
local isRetail = AUI.isRetail or (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)

-----------------------------------------------------------------------
-- HELPER FUNKTIONEN
-----------------------------------------------------------------------
local function AUIPrint(msg)
    print("|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI.tga:16:16|t |cff00ffd2A-UI:|r " .. msg)
end

local function GetButtonData(btnName)
    if not AUI.buttons then return nil end
    for _, data in ipairs(AUI.buttons) do
        if data.btn and data.btn:GetName() == btnName then
            return data
        end
    end
    return nil
end

local function StartGlow(frame, style)
    if not frame then return end
    if style == "pixel" and LCG then
        LCG.PixelGlow_Start(frame, {1, 0.82, 0, 0.95}, 8, 0.25, 6, 2)
    elseif style == "autocast" and LCG then
        LCG.AutoCastGlow_Start(frame, {1, 0.82, 0, 1}, 4, 0.25, 1)
    elseif style == "blizzard" and LCG then
        LCG.ButtonGlow_Start(frame, {1, 0.82, 0, 1})
    else
        if ActionButton_ShowOverlayGlow then ActionButton_ShowOverlayGlow(frame) end
    end
end

local function StopGlow(frame)
    if not frame then return end
    if LCG then
        LCG.PixelGlow_Stop(frame)
        LCG.AutoCastGlow_Stop(frame)
        LCG.ButtonGlow_Stop(frame)
    end
    if ActionButton_HideOverlayGlow then ActionButton_HideOverlayGlow(frame) end
end

-----------------------------------------------------------------------
-- ALLE GLOW UPDATES
-----------------------------------------------------------------------
function AUI:UpdateTalentGlow()
    local data = GetButtonData("PlayerSpellsMicroButton") or GetButtonData("TalentMicroButton")
    if not data or not data.texFrame then return end
    StopGlow(data.texFrame)
    
    local unspent = false
    if isRetail and C_ClassTalents and C_ClassTalents.HasUnspentTalentPoints then
        unspent = (C_ClassTalents.HasUnspentTalentPoints() or (C_ClassTalents.HasUnspentHeroTalentPoints and C_ClassTalents.HasUnspentHeroTalentPoints()))
    elseif GetNumUnspentTalents then
        unspent = (GetNumUnspentTalents() or 0) > 0
    elseif UnitCharacterPoints then
        unspent = (UnitCharacterPoints("player") or 0) > 0
    end
    
    if E.db.AUI.microbar.talentGlow and unspent then
        StartGlow(data.texFrame, E.db.AUI.microbar.glowType or "pixel")
        data.isGlowing = true
    else
        data.isGlowing = false
    end
end

function AUI:UpdateMailGlow()
    local data = GetButtonData("AUI_MailButton")
    if not data or not data.texFrame then return end
    StopGlow(data.texFrame)
    
    local hasMail = HasNewMail()
    if E.db.AUI.microbar.showMailButton and E.db.AUI.microbar.mailGlow and hasMail then
        StartGlow(data.texFrame, E.db.AUI.microbar.glowType or "pixel")
        data.isMailGlowing = true
    else
        data.isMailGlowing = false
    end
    
    if E.db.AUI.microbar.mailColorEnable and hasMail then
        data.iconTex:SetDesaturated(false)
        data.iconTex:SetVertexColor(E.db.AUI.microbar.mailColor.r, E.db.AUI.microbar.mailColor.g, E.db.AUI.microbar.mailColor.b)
    else
        AUI:UpdateIcons()
    end
    
    if E.db.AUI.microbar.hideMailEmpty and AUI.UpdateMicrobar then AUI:UpdateMicrobar() end
end

-- Post-Symbol an der Minimap ausblenden (Classic: MiniMapMailFrame, Retail: IndicatorFrame.MailFrame)
local function MinimapMailFrames()
    local list = {}
    if _G.MiniMapMailFrame then list[#list + 1] = _G.MiniMapMailFrame end
    local mc = _G.MinimapCluster
    local mf = mc and ((mc.IndicatorFrame and mc.IndicatorFrame.MailFrame) or mc.MailFrame)
    if mf and mf ~= _G.MiniMapMailFrame and mf.SetAlpha then list[#list + 1] = mf end
    return list
end

function AUI:UpdateMinimapMail()
    local hide = E.db.AUI and E.db.AUI.microbar and E.db.AUI.microbar.hideMinimapMail
    for _, f in ipairs(MinimapMailFrames()) do
        f.auiHideMail = hide and true or nil
        f:SetAlpha(hide and 0 or 1)
        if f.EnableMouse then f:EnableMouse(not hide) end
        if not f.auiMailHooked then
            -- Blizzard/ElvUI blendet das Symbol bei neuer Post wieder ein
            hooksecurefunc(f, 'SetAlpha', function(self, a)
                if self.auiHideMail and a and a > 0 and not self.auiMailLock then
                    self.auiMailLock = true; self:SetAlpha(0); self.auiMailLock = nil
                end
            end)
            f:HookScript('OnShow', function(self) if self.auiHideMail then self:SetAlpha(0) end end)
            f.auiMailHooked = true
        end
    end
end

do
    local ev = CreateFrame('Frame')
    ev:RegisterEvent('PLAYER_ENTERING_WORLD')
    ev:RegisterEvent('UPDATE_PENDING_MAIL')
    ev:SetScript('OnEvent', function() C_Timer.After(0.5, function() AUI:UpdateMinimapMail() end) end)
end

function AUI:UpdateVaultGlow()
    if not isRetail then return end
    local data = GetButtonData("EJMicroButton")
    if not data or not data.texFrame then return end
    StopGlow(data.texFrame)
    if E.db.AUI.microbar.vaultGlow and C_WeeklyRewards and C_WeeklyRewards.HasAvailableRewards() then
        StartGlow(data.texFrame, E.db.AUI.microbar.glowType or "pixel")
    end
end

function AUI:UpdateCalendarGlow()
    local data = GetButtonData("AUI_CalendarButton")
    if not data or not data.texFrame then return end
    StopGlow(data.texFrame)
    local pending = (C_Calendar and C_Calendar.GetNumPendingInvites and C_Calendar.GetNumPendingInvites()) or 0
    if E.db.AUI.microbar.calendarGlow and pending > 0 then
        StartGlow(data.texFrame, E.db.AUI.microbar.glowType or "pixel")
    end
end

function AUI:UpdateCollectionsGlow()
    if not isRetail then return end
    local data = GetButtonData("CollectionsMicroButton")
    if not data or not data.texFrame then return end
    StopGlow(data.texFrame)
    local needsFanfare = false
    if C_MountJournal and C_MountJournal.GetNumMountsNeedingFanfare and C_MountJournal.GetNumMountsNeedingFanfare() > 0 then needsFanfare = true end
    if C_PetJournal and C_PetJournal.GetNumPetsNeedingFanfare and C_PetJournal.GetNumPetsNeedingFanfare() > 0 then needsFanfare = true end
    
    if E.db.AUI.microbar.collectionsGlow and needsFanfare then
        StartGlow(data.texFrame, E.db.AUI.microbar.glowType or "pixel")
    end
end

function AUI:UpdateAllGlows()
    AUI:UpdateTalentGlow()
    AUI:UpdateMailGlow()
    if isRetail then
        AUI:UpdateVaultGlow()
        AUI:UpdateCollectionsGlow()
    end
    AUI:UpdateCalendarGlow()
end

-----------------------------------------------------------------------
-- FISH-EYE HOVER
-----------------------------------------------------------------------
function AUI:SetupFisheye()
    if not AUI.buttons then return end
    for _, data in ipairs(AUI.buttons) do
        local wrapper = data.wrapper
        local texFrame = data.texFrame
        local blizzBtn = data.btn
        
        if blizzBtn and not blizzBtn.fisheyeHooked then
            blizzBtn:HookScript("OnEnter", function()
                if E.db.AUI.microbar.fisheye then
                    texFrame:SetScale(1.2) 
                    wrapper:SetFrameLevel(20) 
                end
            end)
            blizzBtn:HookScript("OnLeave", function()
                texFrame:SetScale(1) 
                wrapper:SetFrameLevel(10)
            end)
            blizzBtn.fisheyeHooked = true
        end
    end
end

-----------------------------------------------------------------------
-- INITIALISIERUNG DER FEATURES
-----------------------------------------------------------------------
local function SafeRegister(event, handler)
    pcall(function() AUI:RegisterEvent(event, handler) end)
end

function AUI:InitFeatures()
    SafeRegister("TRAIT_CONFIG_UPDATED", "UpdateTalentGlow")
    SafeRegister("PLAYER_TALENT_UPDATE", "UpdateTalentGlow")
    SafeRegister("CHARACTER_POINTS_CHANGED", "UpdateTalentGlow")
    
    SafeRegister("UPDATE_PENDING_MAIL", "UpdateMailGlow")
    SafeRegister("MAIL_SHOW", "UpdateMailGlow")
    SafeRegister("MAIL_CLOSED", "UpdateMailGlow")
    
    if isRetail then
        SafeRegister("WEEKLY_REWARDS_UPDATE", "UpdateVaultGlow")
        SafeRegister("CALENDAR_UPDATE_PENDING_INVITES", "UpdateCalendarGlow")
        SafeRegister("PET_JOURNAL_LIST_UPDATE", "UpdateCollectionsGlow")
        SafeRegister("MOUNT_JOURNAL_USABILITY_CHANGED", "UpdateCollectionsGlow")
        SafeRegister("HEIRLOOMS_UPDATED", "UpdateCollectionsGlow")
    end
    
    AUI:SetupFisheye()
    
    E:Delay(3, function() 
        AUI:UpdateAllGlows()
    end)
end

-----------------------------------------------------------------------
-- ACE-GUI TRANSFER FENSTER
-----------------------------------------------------------------------
function AUI:ShowTransferWindow(isExport, exportString, onImport)
    local AceGUI = LibStub("AceGUI-3.0", true)
    if not AceGUI then return end
    
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(isExport and "|cff1784d1ElvUI|r |cff00ffd2A-UI|r - Export" or "|cff1784d1ElvUI|r |cff00ffd2A-UI|r - Import")
    frame:SetWidth(500)
    frame:SetHeight(isExport and 350 or 250)
    frame.frame:SetFrameStrata("FULLSCREEN_DIALOG")
    
    if isExport then
        frame:SetLayout("Fill")
        local editBox = AceGUI:Create("MultiLineEditBox")
        editBox:SetFullWidth(true)
        editBox:SetLabel(L["Profile:"] .. " |cff00ffd2" .. E.data:GetCurrentProfile() .. "|r\n\n" .. L["Copy the text with Ctrl+C:"])
        editBox:SetText(exportString)
        if editBox.DisableButton then editBox:DisableButton(true) end
        frame:AddChild(editBox)
    else
        frame:SetLayout("Flow")
        local editBox = AceGUI:Create("MultiLineEditBox")
        editBox:SetFullWidth(true)
        editBox:SetLabel(L["1. Paste the profile text here (Ctrl+V):"])
        if editBox.button then editBox.button:Hide() end 
        frame:AddChild(editBox)
        
        local spacer = AceGUI:Create("Heading")
        spacer:SetText("")
        spacer:SetFullWidth(true)
        frame:AddChild(spacer)
        
        local importBtn = AceGUI:Create("Button")
        importBtn:SetText(L["Import"])
        importBtn:SetRelativeWidth(0.48)
        importBtn:SetCallback("OnClick", function()
            local text = editBox:GetText()
            if onImport then onImport(text) else AUI:ImportProfile(text) end
            frame:Release()
        end)
        frame:AddChild(importBtn)
        
        local cancelBtn = AceGUI:Create("Button")
        cancelBtn:SetText(L["Cancel"])
        cancelBtn:SetRelativeWidth(0.48)
        cancelBtn:SetCallback("OnClick", function() frame:Release() end)
        frame:AddChild(cancelBtn)
    end
end

-----------------------------------------------------------------------
-- PROFIL EXPORT / IMPORT LOGIK
-----------------------------------------------------------------------
function AUI:ExportProfile()
    local profileData = E.db.AUI.microbar
    local LibSerialize = LibStub("LibSerialize", true)
    local LibDeflate = LibStub("LibDeflate", true)
    
    local exportString
    if LibSerialize and LibDeflate then
        local serialized = LibSerialize:Serialize(profileData)
        local compressed = LibDeflate:CompressDeflate(serialized)
        exportString = LibDeflate:EncodeForPrint(compressed)
    else
        AUIPrint(L["Warning: LibDeflate not found. Using default export."])
        local serialData = E:Serialize(profileData)
        exportString = E:Config_Encode(serialData)
    end
    
    if exportString then
        AUI:ShowTransferWindow(true, exportString)
    else
        AUIPrint(L["Critical error while exporting."])
    end
end

-- Profiltext -> Tabelle (nil bei ungueltigem Text). Wird auch vom Installer genutzt.
function AUI:DecodeProfileString(importString)
    if type(importString) ~= "string" or importString == "" then return nil end
    importString = importString:gsub("%s+", "")
    local LibSerialize = LibStub("LibSerialize", true)
    local LibDeflate = LibStub("LibDeflate", true)
    local success, profile = false, nil
    if LibSerialize and LibDeflate then
        local decoded = LibDeflate:DecodeForPrint(importString)
        if decoded then
            local decompressed = LibDeflate:DecompressDeflate(decoded)
            if decompressed then success, profile = LibSerialize:Deserialize(decompressed) end
        end
    end
    if not success or not profile then
        local ok, decSuccess, data = pcall(E.Config_Decode, E, importString)
        if ok and decSuccess and data then success, profile = E:Deserialize(data) end
    end
    if success and type(profile) == "table" then return profile end
    return nil
end

function AUI:ImportProfile(importString)
    if not importString or importString == "" then 
        AUIPrint(L["Error: The text field is empty."])
        return 
    end
    local profile = AUI:DecodeProfileString(importString)
    local success = profile ~= nil
    
    if success and profile then
        AUIPrint(L["Settings were successfully imported into the current profile."])
        E.db.AUI.microbar = profile
        E:StaticPopup_Show("PRIVATE_RL")
    else
        AUIPrint("|cffff0000" .. L["Critical error while importing!"] .. "|r")
        AUIPrint(L["The pasted text is invalid or not from A-UI."])
    end
end

-- =====================================================================
-- "Flug abbrechen"-Knopf im ElvUI-Stil (Rahmen wie Aktionsknoepfe, eigenes Symbol)
-- =====================================================================
P.AUI = P.AUI or {}
P.AUI.taxiButton = { enable = true, colorMode = "CLASS", color = { r = 1, g = 0.3, b = 0.25 } }

local TAXI_ICON = "Interface\\AddOns\\ElvUI_A-UI\\media\\Textures\\TaxiExit.tga"

local function TaxiDB()
    E.db.AUI = E.db.AUI or {}
    local db = E.db.AUI.taxiButton
    if type(db) ~= "table" then db = {}; E.db.AUI.taxiButton = db end
    for k, v in pairs(P.AUI.taxiButton) do if db[k] == nil then db[k] = (type(v) == "table") and CopyTable(v) or v end end
    return db
end

local function TaxiButtons()
    local list = {}
    for _, n in ipairs({ "MainMenuBarVehicleLeaveButton", "ElvUI_VehicleLeaveButton", "LeaveVehicleButton" }) do
        local b = _G[n]
        if b and b.GetObjectType and not list[b] then list[#list + 1] = b; list[b] = true end
    end
    return list
end

local function TaxiColor()
    local db = TaxiDB()
    if db.colorMode == "CLASS" then
        local cc = E:ClassColor(E.myclass, true)
        if cc then return cc.r, cc.g, cc.b end
    elseif db.colorMode == "CUSTOM" and db.color then
        return db.color.r, db.color.g, db.color.b
    end
    return 1, 0.3, 0.25
end

local function ClearBlizzTextures(b)
    for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = b[fn] and b[fn](b)
        if t and t ~= b.auiTaxiHL then t:SetAlpha(0) end
    end
end

-- Landung angefordert: Knopf bleibt hervorgehoben (pulsierend), Text darueber, Hinweis im Chat
local function SetLanding(b, on)
    if on then
        if not b.auiLand then
            local o = b:CreateTexture(nil, "OVERLAY", nil, 6)
            o:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
            o:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
            o:SetTexture("Interface\\Buttons\\WHITE8X8")
            o:SetBlendMode("ADD")
            local ag = o:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(0.08); a:SetToAlpha(0.4); a:SetDuration(0.7)
            o.anim = ag
            b.auiLand = o
            local t = b:CreateFontString(nil, "OVERLAY")
            t:FontTemplate(nil, 12, "OUTLINE")
            t:SetPoint("BOTTOM", b, "TOP", 0, 3)
            b.auiLandText = t
        end
        local r, g, bl = TaxiColor()
        b.auiLand:SetVertexColor(r, g, bl)
        b.auiLand:Show(); b.auiLand.anim:Play()
        b.auiLandText:SetText(string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, bl * 255, L["Landing..."]))
        b.auiLandText:Show()
        if b.SetBackdropBorderColor then b:SetBackdropBorderColor(r, g, bl) end
        b.auiLanding = true
    elseif b.auiLand then
        b.auiLand.anim:Stop(); b.auiLand:Hide()
        b.auiLandText:Hide()
        b.auiLanding = nil
        local bc = E.media and E.media.bordercolor
        if b.SetBackdropBorderColor and bc then b:SetBackdropBorderColor(unpack(bc)) end
    end
end

local function LandingClicked(b)
    if not (UnitOnTaxi and UnitOnTaxi("player")) or b.auiLanding then return end
    SetLanding(b, true)
    local msg = L["Flight will be cut short - you land at the next flight point."]
    print("|cff00ffd2A-UI:|r " .. msg)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(msg, 0, 1, 0.82) end
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
end

function AUI:ResetTaxiLanding()
    for _, b in ipairs(TaxiButtons()) do SetLanding(b, false) end
end

function AUI:SkinTaxiButton()
    local db = TaxiDB()
    for _, b in ipairs(TaxiButtons()) do
        if db.enable then
            if not b.auiTaxi then
                if b.SetTemplate then b:SetTemplate("Default", true) end
                b.auiTaxiIcon = b:CreateTexture(nil, "ARTWORK", nil, 7)
                b.auiTaxiIcon:SetTexture(TAXI_ICON)
                b.auiTaxiIcon:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
                b.auiTaxiIcon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
                b.auiTaxiHL = b:CreateTexture(nil, "HIGHLIGHT")
                b.auiTaxiHL:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
                b.auiTaxiHL:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
                b.auiTaxiHL:SetColorTexture(1, 1, 1, 0.15)
                -- Blizzard/ElvUI setzen ihre Texturen neu: wieder ausblenden
                for _, fn in ipairs({ "SetNormalTexture", "SetPushedTexture", "SetHighlightTexture", "SetNormalAtlas", "SetPushedAtlas", "SetHighlightAtlas" }) do
                    if b[fn] then hooksecurefunc(b, fn, function(self) if self.auiTaxi then ClearBlizzTextures(self) end end) end
                end
                b:HookScript("OnShow", function(self) if self.auiTaxi then ClearBlizzTextures(self); AUI:SkinTaxiButton() end end)
                b:HookScript("OnMouseDown", function(self) if self.auiTaxiIcon then self.auiTaxiIcon:SetPoint("TOPLEFT", self, "TOPLEFT", 5, -5); self.auiTaxiIcon:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -3, 3) end end)
                b:HookScript("OnMouseUp", function(self) if self.auiTaxiIcon then self.auiTaxiIcon:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -4); self.auiTaxiIcon:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -4, 4) end end)
                b:HookScript("OnEnter", function(self)
                    if not self.auiTaxi then return end
                    local r, g, bl = TaxiColor()
                    if self.SetBackdropBorderColor then self:SetBackdropBorderColor(r, g, bl) end
                end)
                b:HookScript("OnClick", function(self) if self.auiTaxi then LandingClicked(self) end end)
                b:HookScript("OnHide", function(self) SetLanding(self, false) end)
                b:HookScript("OnLeave", function(self)
                    if not self.auiTaxi or self.auiLanding then return end
                    local bc = E.media and E.media.bordercolor
                    if self.SetBackdropBorderColor and bc then self:SetBackdropBorderColor(unpack(bc)) end
                end)
            end
            b.auiTaxi = true
            ClearBlizzTextures(b)
            b.auiTaxiIcon:SetVertexColor(TaxiColor())
            b.auiTaxiIcon:Show()
            b.auiTaxiHL:Show()
        elseif b.auiTaxi then
            b.auiTaxi = nil
            for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
                local t = b[fn] and b[fn](b)
                if t then t:SetAlpha(1) end
            end
            b.auiTaxiIcon:Hide()
            b.auiTaxiHL:Hide()
        end
    end
end

do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_CONTROL_LOST")
    ev:RegisterEvent("PLAYER_CONTROL_GAINED")
    pcall(ev.RegisterEvent, ev, "UPDATE_BONUS_ACTIONBAR")
    ev:SetScript("OnEvent", function(_, event)
        -- gelandet bzw. wieder Kontrolle: Hervorhebung zuruecksetzen
        if event == "PLAYER_CONTROL_GAINED" or (event == "PLAYER_ENTERING_WORLD") then AUI:ResetTaxiLanding() end
        C_Timer.After(0.2, function() AUI:SkinTaxiButton() end)
    end)
end

-- Optionen: A-UI -> Flug-Knopf
do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiTaxiOptionsHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            local root = E.Options and E.Options.args and E.Options.args.AUI
            if not (root and root.args) then return end
            root.args.taxiButton = {
                order = 95, type = "group", name = L["Exit flight button"],
                get = function(info) return TaxiDB()[info[#info]] end,
                set = function(info, v) TaxiDB()[info[#info]] = v; AUI:SkinTaxiButton() end,
                args = {
                    info = { order = 0, type = "description", width = "full", name = L["The button to end a flight early, in ElvUI style with its own symbol."] .. "\n" },
                    enable = { order = 1, type = "toggle", name = L["Enable"] },
                    colorMode = { order = 2, type = "select", name = L["Color Mode"],
                        disabled = function() return not TaxiDB().enable end,
                        values = function() return { CLASS = L["Class Color"], RED = L["Red"], CUSTOM = L["Custom"] } end },
                    color = { order = 3, type = "color", name = L["Color"], hasAlpha = false,
                        disabled = function() return not TaxiDB().enable or TaxiDB().colorMode ~= "CUSTOM" end,
                        get = function() local c = TaxiDB().color; return c.r, c.g, c.b end,
                        set = function(_, r, g, b) TaxiDB().color = { r = r, g = g, b = b }; AUI:SkinTaxiButton() end },
                },
            }
        end
        AUI.auiTaxiOptionsHooked = true
    end
end

-- =====================================================================
-- Addon-Compartment (Minimap-Addon-Liste): Logo, Klick oeffnet die A-UI-Optionen
-- =====================================================================
function AUI_AddonCompartmentClick()
    if E.ToggleOptions then pcall(E.ToggleOptions, E, 'AUI') end
end

function AUI_AddonCompartmentEnter(_, button)
    local owner = (type(button) == 'table' and button.GetObjectType) and button or nil
    if not owner then return end
    GameTooltip:SetOwner(owner, 'ANCHOR_LEFT')
    GameTooltip:AddLine('|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI:16:16|t |cff00ffd2A-UI|r ' .. (AUI.version or ''), 1, 1, 1)
    GameTooltip:AddLine(L["Click to open the A-UI options."], 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

function AUI_AddonCompartmentLeave()
    GameTooltip:Hide()
end

-- =====================================================================
-- Titel der ElvUI-Optionen: "Version: 16.01  +  <Logo> A-UI 1.5.0"
-- =====================================================================
local function AppendVersionToTitle()
    local opts = E.Options
    if not opts or type(opts.name) ~= 'string' then return end
    if opts.name:find('A%-UI', 1) then return end
    opts.name = opts.name .. '  +  |TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI:14:14|t |cff00ffd2A-UI|r |cff99ff33' .. (AUI.version or '?') .. '|r'
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then pcall(ACR.NotifyChange, ACR, 'ElvUI') end
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiTitleHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            AppendVersionToTitle()
            C_Timer.After(0, AppendVersionToTitle)
        end
        AUI.auiTitleHooked = true
    end
    if E.ToggleOptions then hooksecurefunc(E, 'ToggleOptions', function() C_Timer.After(0, AppendVersionToTitle) end) end
end
