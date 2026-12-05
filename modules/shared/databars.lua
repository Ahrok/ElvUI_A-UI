--==========================================================================--
-- ElvUI_A-UI - Erfahrungsleiste (v1.5 - Begleiter-Stufe auf der Begleiter-Erfahrungsleiste)
-- Erweitert ElvUIs Datenleisten (Erfahrung, Ruf, Ehre, Begleiter-Erfahrung):
--   * Ausblenden mit einstellbarer Deckkraft statt nur "Mouseover" oder "immer sichtbar"
--   * kurz voll sichtbar, wenn Erfahrung/Ruf dazukommt
--   * Stil: Farbverlauf + Glanz, leuchtende Spitze, Segmente und Erholt-Markierung (angelehnt an Forever)
-- Alle Einstellungen gibt es global; jede Leiste kann sie mit "Eigene Einstellungen" ueberschreiben.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local XB = E:NewModule('AUI_XPBar', 'AceEvent-3.0')

-- Einstellungen, die global gelten und je Leiste ueberschrieben werden koennen
local SETTING_DEFAULTS = {
    fade        = true,
    alphaOut    = 0.35,     -- Deckkraft ohne Maus
    alphaIn     = 1,        -- Deckkraft mit Maus
    fadeTime    = 0.3,
    flashOnGain = true,     -- bei Zuwachs kurz voll sichtbar
    flashTime   = 3,
    combatAlpha = -1,       -- -1 = wie ohne Maus
    style       = true,
    -- Fuellung: 'elvui' (ElvUI-Farbe), 'class' (Klassenfarbe), 'classGradient' (Klassen-Verlauf),
    -- 'custom' (eine eigene Farbe), 'gradient' (eigener Verlauf aus 2 oder 3 Farben)
    colorMode   = 'elvui',
    numColors   = 2,
    color1      = { r = 0.13, g = 0.33, b = 0.80 },
    color2      = { r = 0.35, g = 0.65, b = 1.00 },
    color3      = { r = 0.70, g = 0.90, b = 1.00 },
    gradient    = true,       -- nur ElvUI-Farbe: dunkel -> hell
    gradientStrength = 0.35,  -- wie stark abgedunkelt / aufgehellt wird (ElvUI- und Klassen-Verlauf)
    -- Textfarbe: 'default' (weiss), 'class' (Klassenfarbe), 'custom' (eigene Farbe)
    textColorMode = 'default',
    textColor   = { r = 1, g = 0.82, b = 0 },
    -- Rahmen (gleiche Verlaeufe wie Alts, Minimap usw.)
    border      = false,
    borderMode  = 'CLASS_GRADIENT',   -- CLASS, CLASS_GRADIENT, CUSTOM, GRADIENT
    borderThree = false,              -- 3 Farben (links - Mitte - rechts)
    borderOrientation = 'HORIZONTAL',
    borderInvert = false,
    bColor1     = { r = 1, g = 0.82, b = 0 },
    bColor2     = { r = 1, g = 0.2, b = 0 },
    bColor3     = { r = 0.5, g = 0, b = 0 },
    gloss       = true,
    glossAlpha  = 0.16,
    spark       = true,
    segments    = true,
    segmentCount = 20,
    restMarker  = true,
}

local BAR_ORDER = { 'experience', 'reputation', 'honor', 'petExperience' }

P.AUI = P.AUI or {}
P.AUI.xpbar = {
    enable = true,
    petLevel = true,    -- Begleiter-Stufe vor dem Text der Begleiter-Erfahrungsleiste
    bars   = { experience = true, reputation = false, honor = false, petExperience = false },
    global = CopyTable and CopyTable(SETTING_DEFAULTS) or SETTING_DEFAULTS,
    perBar = {
        experience    = { override = false },
        reputation    = { override = false },
        honor         = { override = false },
        petExperience = { override = false },
    },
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
    E.db.AUI.xpbar = E.db.AUI.xpbar or {}
    local db = E.db.AUI.xpbar
    -- v1.0 hatte die Einstellungen direkt in xpbar: einmalig nach "global" uebernehmen
    if not db.global then
        db.global = {}
        for k in pairs(SETTING_DEFAULTS) do
            if db[k] ~= nil then db.global[k] = db[k]; db[k] = nil end
        end
    end
    MergeDefaults(db, P.AUI.xpbar)
    MergeDefaults(db.global, SETTING_DEFAULTS)
    -- v1.1: 'custom' mit Verlauf heisst jetzt 'gradient'
    for _, t in pairs({ db.global, db.perBar.experience, db.perBar.reputation, db.perBar.honor, db.perBar.petExperience }) do
        if t and t.colorMode == 'custom' and t.gradient and not t.auiV12 then t.colorMode = 'gradient' end
        if t then t.auiV12 = true end
    end
    return db
end

-- Wirksamer Wert fuer eine Leiste: eigene Einstellung, falls aktiv und gesetzt, sonst global
local function S(key, field)
    local db = DB()
    local pb = db.perBar[key]
    if pb and pb.override and pb[field] ~= nil then return pb[field] end
    return db.global[field]
end

-- ElvUI-Schluessel -> Leiste
local BAR_KEYS = {
    experience    = { 'Experience', 'ElvUI_ExperienceBar' },
    reputation    = { 'Reputation', 'ElvUI_ReputationBar' },
    honor         = { 'Honor', 'ElvUI_HonorBar' },
    petExperience = { 'PetExperience', 'ElvUI_PetExperienceBar' },
}

local DBmod
local ready = false   -- erst nach dem Laden (Ladebildschirm) etwas an den Leisten aendern
local function GetBar(key)
    local names = BAR_KEYS[key]
    if not names then return nil end
    local bar = DBmod and DBmod.StatusBars and DBmod.StatusBars[names[1]]
    return bar or _G[names[2]]
end

local function Holder(bar) return bar and (bar.holder or bar:GetParent()) end
local function Active(key) local db = DB(); return db.enable and db.bars[key] end

--==========================================================================--
-- AUSBLENDEN MIT DECKKRAFT
--==========================================================================--
local flashUntil = {}

local function TargetAlpha(key, holder)
    if not S(key, 'fade') then return 1 end
    if holder:IsMouseOver() then return S(key, 'alphaIn') or 1 end
    if S(key, 'flashOnGain') and flashUntil[key] and GetTime() < flashUntil[key] then return 1 end
    local ca = S(key, 'combatAlpha')
    if InCombatLockdown() and ca and ca >= 0 then return ca end
    return S(key, 'alphaOut') or 0.35
end

local function FadeTick(holder, elapsed)
    local key = holder.auiXPKey
    if not key then return end
    local want = TargetAlpha(key, holder)
    local a = holder:GetAlpha()
    if math.abs(a - want) > 0.005 then
        local speed = 1 / math.max(0.05, S(key, 'fadeTime') or 0.3)
        local step = (elapsed or 0.02) * speed
        if a < want then a = math.min(want, a + step) else a = math.max(want, a - step) end
        holder:SetAlpha(a)
    end
end

local function SetupFade(key, bar)
    local holder = Holder(bar)
    if not holder then return end
    if Active(key) and S(key, 'fade') then
        -- ElvUIs eigenes Mouseover (blendet auf 0) uebernimmt A-UI
        local edb = E.db.databars and E.db.databars[key]
        if edb and edb.mouseover then
            edb.mouseover = false
            if DBmod and DBmod.UpdateAll then pcall(DBmod.UpdateAll, DBmod) end
        end
        holder.auiXPKey = key
        if not holder.auiFadeDriver then
            local drv = CreateFrame('Frame', nil, holder)
            drv:SetScript('OnUpdate', function(_, el) FadeTick(holder, el) end)
            holder.auiFadeDriver = drv
        end
        holder.auiFadeDriver:Show()
    else
        holder.auiXPKey = nil
        if holder.auiFadeDriver then holder.auiFadeDriver:Hide() end
        local edb = E.db.databars and E.db.databars[key]
        if not (edb and edb.mouseover) then holder:SetAlpha(1) end
    end
end

--==========================================================================--
-- FARBEN
--==========================================================================--
-- ElvUI-Farbe der Leiste. Ruf/Ehre setzen ihre Farbe per SetStatusBarColor (Ruf: je Ansehen),
-- die wird beim Aufruf mitgeschrieben. Erfahrung kommt aus ElvUIs Farbeinstellungen.
local function ElvColor(key, bar)
    if bar.auiBaseColor then return unpack(bar.auiBaseColor) end
    local c = E.db.databars and E.db.databars.colors
    local map = { experience = 'experience', honor = 'honor', petExperience = 'petExperience' }
    local cc = c and map[key] and c[map[key]]
    if cc and cc.r then return cc.r, cc.g, cc.b end
    local r, g, b = bar:GetStatusBarColor()
    if r then return r, g, b end
    return 0.2, 0.4, 0.9
end

local function Clamp(v) return math.max(0, math.min(1, v)) end
local function RGB(r, g, b) return { r = Clamp(r), g = Clamp(g), b = Clamp(b) } end
local function Dark(c, k) return RGB(c.r * (1 - k), c.g * (1 - k), c.b * (1 - k)) end
local function Light(c, k) return RGB(c.r + (1 - c.r) * k * 0.5, c.g + (1 - c.g) * k * 0.5, c.b + (1 - c.b) * k * 0.5) end
local function ClassRGB()
    local cc = E:ClassColor(E.myclass, true)
    return cc and RGB(cc.r, cc.g, cc.b) or RGB(0.5, 0.5, 0.5)
end

-- Farbstopps von links nach rechts (1 bis 3 Farben)
local function Stops(key, bar)
    local mode = S(key, 'colorMode')
    local k = S(key, 'gradientStrength') or 0.35
    local three = (S(key, 'numColors') or 2) >= 3
    if mode == 'class' then return { ClassRGB() } end
    if mode == 'classGradient' then
        local c = ClassRGB()
        if three then return { Dark(c, k + 0.2), c, Light(c, k + 0.3) } end
        return { Dark(c, k + 0.2), c }
    end
    if mode == 'custom' then local c = S(key, 'color1'); return { RGB(c.r, c.g, c.b) } end
    if mode == 'gradient' then
        local c1, c2, c3 = S(key, 'color1'), S(key, 'color2'), S(key, 'color3')
        if three then return { RGB(c1.r, c1.g, c1.b), RGB(c2.r, c2.g, c2.b), RGB(c3.r, c3.g, c3.b) } end
        return { RGB(c1.r, c1.g, c1.b), RGB(c2.r, c2.g, c2.b) }
    end
    local r, g, b = ElvColor(key, bar)
    local c = RGB(r, g, b)
    if S(key, 'gradient') then return { Dark(c, k), Light(c, k) } end
    return { c }
end

-- Farbe an Position t (0..1) entlang der Stopps
local function ColorAt(stops, t)
    local n = #stops
    if n == 1 then return stops[1] end
    local seg = math.min(n - 1, math.floor(t * (n - 1)) + 1)
    local lt = t * (n - 1) - (seg - 1)
    local a, b = stops[seg], stops[seg + 1]
    return RGB(a.r + (b.r - a.r) * lt, a.g + (b.g - a.g) * lt, a.b + (b.b - a.b) * lt)
end

local function SetTexGradient(tex, orient, c1, c2)
    if tex.SetGradient and CreateColor then
        local ok = pcall(tex.SetGradient, tex, orient, CreateColor(c1.r, c1.g, c1.b, 1), CreateColor(c2.r, c2.g, c2.b, 1))
        if ok then return end
    end
    if tex.SetGradientAlpha then
        tex:SetGradientAlpha(orient, c1.r, c1.g, c1.b, 1, c2.r, c2.g, c2.b, 1)
    else
        tex:SetVertexColor((c1.r + c2.r) / 2, (c1.g + c2.g) / 2, (c1.b + c2.b) / 2)
    end
end

-- Eigene Fuellung: der Verlauf haengt an der Position in der Leiste (nicht an der Fuellbreite),
-- wie bei Forever. Bis zu 2 Teilstuecke fuer 3 Farben. ElvUIs Fuellung wird dafuer unsichtbar.
local function DrawFill(key, bar)
    local fill = bar:GetStatusBarTexture()
    if not fill then return end
    local stops = Stops(key, bar)
    local vertical = bar.GetOrientation and bar:GetOrientation() == 'VERTICAL'
    local w, h = bar:GetWidth() or 0, bar:GetHeight() or 0
    local len = vertical and h or w
    local mn, mx = bar:GetMinMaxValues()
    local v = bar:GetValue() or 0
    local frac = (mx and mn and mx > mn) and Clamp((v - mn) / (mx - mn)) or 0
    local fillLen = len * frac
    local file = fill:GetTexture() or (E.media and E.media.normTex)

    bar.auiFill = bar.auiFill or {}
    local nSeg = math.max(1, #stops - 1)
    for i = 1, math.max(nSeg, #bar.auiFill) do
        local t = bar.auiFill[i]
        if i <= nSeg then
            if not t then
                t = bar:CreateTexture(nil, 'ARTWORK', nil, 2)
                bar.auiFill[i] = t
            end
            local segStart = len * (i - 1) / nSeg
            local segLen = len / nSeg
            local visible = math.max(0, math.min(segLen, fillLen - segStart))
            if visible > 0.5 then
                t:SetTexture(file)
                t:ClearAllPoints()
                local c1 = ColorAt(stops, segStart / math.max(1, len))
                local c2 = ColorAt(stops, (segStart + visible) / math.max(1, len))
                if vertical then
                    t:SetPoint('BOTTOMLEFT', bar, 'BOTTOMLEFT', 0, segStart)
                    t:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', 0, segStart)
                    t:SetHeight(visible)
                    SetTexGradient(t, 'VERTICAL', c1, c2)
                else
                    t:SetPoint('TOPLEFT', bar, 'TOPLEFT', segStart, 0)
                    t:SetPoint('BOTTOMLEFT', bar, 'BOTTOMLEFT', segStart, 0)
                    t:SetWidth(visible)
                    SetTexGradient(t, 'HORIZONTAL', c1, c2)
                end
                t:Show()
            else
                t:Hide()
            end
        elseif t then
            t:Hide()
        end
    end
    fill:SetAlpha(0)
    bar.auiColored = true
end

local function RestoreElvFill(bar)
    if not bar.auiColored then return end
    bar.auiColored = nil
    if bar.auiFill then for _, t in ipairs(bar.auiFill) do t:Hide() end end
    local fill = bar:GetStatusBarTexture()
    if fill then fill:SetAlpha(1) end
end

-- Rahmen mit Farbverlauf (dieselbe Funktion wie Alts, Minimap usw.)
local function ApplyBorder(key, bar)
    local AUI = E:GetModule('A-UI', true)
    if not (AUI and AUI.ApplyGradientBorder) then return end
    local on = Active(key) and S(key, 'border')
    if not on and not bar.auiBordered then return end
    bar.auiBordered = on or nil
    local three = S(key, 'borderThree') and true or false
    local cfg = {
        enable = on, colorMode = S(key, 'borderMode'),
        orientation = S(key, 'borderOrientation'), invert = S(key, 'borderInvert'),
        color1 = S(key, 'bColor1'), color2 = S(key, 'bColor2'), color3 = S(key, 'bColor3'),
    }
    -- 3 Farben: Mitte = Klassenfarbe hell, aussen dunkel (wie die Leisten oben/unten)
    pcall(AUI.ApplyGradientBorder, bar, cfg, three)
end

--==========================================================================--
-- STIL
--==========================================================================--
local function StyleParts(bar)
    if bar.auiStyle then return bar.auiStyle end
    local st = CreateFrame('Frame', nil, bar)
    st:SetAllPoints(bar)
    st:SetFrameLevel(bar:GetFrameLevel() + 3)

    st.gloss = st:CreateTexture(nil, 'OVERLAY', nil, 1)
    st.gloss:SetPoint('TOPLEFT', bar, 'TOPLEFT', 0, 0)
    st.gloss:SetPoint('TOPRIGHT', bar, 'TOPRIGHT', 0, 0)
    st.gloss:SetColorTexture(1, 1, 1, 1)

    st.spark = st:CreateTexture(nil, 'OVERLAY', nil, 3)
    st.spark:SetTexture('Interface\\CastingBar\\UI-CastingBar-Spark')
    st.spark:SetBlendMode('ADD')

    st.rest = st:CreateTexture(nil, 'OVERLAY', nil, 4)
    st.rest:SetColorTexture(0.4, 1, 0.55, 0.9)
    st.rest:SetWidth(2)

    st.ticks = {}
    -- Text ueber Glanz und Segmente heben
    if bar.text and bar.text.SetParent then
        local th = CreateFrame('Frame', nil, bar)
        th:SetAllPoints(bar)
        th:SetFrameLevel(bar:GetFrameLevel() + 6)
        bar.text:SetParent(th)
        st.textHolder = th
    end
    bar.auiStyle = st
    return st
end

local function UpdateGloss(st, alpha)
    if st.gloss.SetGradient and CreateColor then
        local ok = pcall(st.gloss.SetGradient, st.gloss, 'VERTICAL', CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, alpha))
        if ok then st.gloss:SetAlpha(1) return end
    end
    st.gloss:SetVertexColor(1, 1, 1)
    st.gloss:SetAlpha(alpha * 0.5)
end

local function UpdateTicks(bar, st, on, count)
    local w = bar:GetWidth() or 0
    for i = 1, math.max(#st.ticks, count - 1) do
        local t = st.ticks[i]
        if i < count and on and w > 0 then
            if not t then
                t = st:CreateTexture(nil, 'OVERLAY', nil, 2)
                t:SetColorTexture(0, 0, 0, 0.45)
                t:SetWidth(1)
                st.ticks[i] = t
            end
            t:ClearAllPoints()
            t:SetPoint('TOP', bar, 'TOPLEFT', w * i / count, 0)
            t:SetPoint('BOTTOM', bar, 'BOTTOMLEFT', w * i / count, 0)
            t:Show()
        elseif t then
            t:Hide()
        end
    end
end

local function Values(key, bar)
    if key == 'experience' then
        return UnitXP('player'), UnitXPMax('player'), (GetXPExhaustion and GetXPExhaustion()) or 0
    end
    if bar.GetMinMaxValues and bar.GetValue then
        local mn, mx = bar:GetMinMaxValues()
        return (bar:GetValue() or 0) - (mn or 0), (mx or 1) - (mn or 0), 0
    end
    return 0, 1, 0
end

local function ApplyTextColor(key, bar)
    local fs = bar.text
    if not (fs and fs.SetTextColor) then return end
    local mode = Active(key) and S(key, 'textColorMode') or 'default'
    if mode == 'class' then
        local c = ClassRGB(); fs:SetTextColor(c.r, c.g, c.b)
    elseif mode == 'custom' then
        local c = S(key, 'textColor') or { r = 1, g = 1, b = 1 }; fs:SetTextColor(c.r, c.g, c.b)
    else
        fs:SetTextColor(1, 1, 1)
    end
end

local function UpdateStyle(key, bar)
    if not ready or not bar.auiXBHooked then return end
    ApplyTextColor(key, bar)
    local on = Active(key) and S(key, 'style')
    local st = bar.auiStyle
    ApplyBorder(key, bar)
    if not on then
        if st then st:Hide() end
        RestoreElvFill(bar)
        return
    end
    st = StyleParts(bar)
    st:Show()
    local w, h = bar:GetWidth() or 0, bar:GetHeight() or 0

    DrawFill(key, bar)

    st.gloss:SetHeight(math.max(1, h * 0.5))
    if S(key, 'gloss') then UpdateGloss(st, S(key, 'glossAlpha') or 0.16); st.gloss:Show() else st.gloss:Hide() end

    local cur, max, rested = Values(key, bar)
    local frac = (max and max > 0) and math.min(1, math.max(0, cur / max)) or 0
    local vertical = bar.GetOrientation and bar:GetOrientation() == 'VERTICAL'
    if S(key, 'spark') and frac > 0 and frac < 1 and w > 0 and not vertical then
        st.spark:ClearAllPoints()
        st.spark:SetPoint('CENTER', bar, 'LEFT', w * frac, 0)
        st.spark:SetSize(math.max(10, h * 0.9), h * 2.2)
        st.spark:Show()
    else
        st.spark:Hide()
    end

    UpdateTicks(bar, st, S(key, 'segments') and not vertical, math.max(2, S(key, 'segmentCount') or 20))

    if key == 'experience' and S(key, 'restMarker') and rested and rested > 0 and max > 0 and w > 0 and not vertical then
        local rf = math.min(1, (cur + rested) / max)
        st.rest:ClearAllPoints()
        st.rest:SetPoint('TOP', bar, 'TOPLEFT', w * rf, 0)
        st.rest:SetPoint('BOTTOM', bar, 'BOTTOMLEFT', w * rf, 0)
        st.rest:SetShown(rf < 1)
    else
        st.rest:Hide()
    end
end

--==========================================================================--
-- ABLAUF
--==========================================================================--
function XB:UpdateAll()
    if not ready then return end
    for key in pairs(BAR_KEYS) do
        local bar = GetBar(key)
        -- Leisten, die A-UI nicht nutzen soll (z.B. Begleiter-Erfahrung beim Jaeger), gar nicht anfassen
        if bar and bar.GetStatusBarTexture and not Active(key) and not bar.auiXBHooked then
            bar = nil
        end
        if bar and bar.GetStatusBarTexture then
            if not bar.auiXBHooked then
                -- ElvUI faerbt die Leiste neu (z.B. Ruf je Ansehen): Farbe merken, eigene Faerbung wieder drauf
                hooksecurefunc(bar, 'SetStatusBarColor', function(self, r, g, b)
                    if self.auiColorLock then return end
                    if r then self.auiBaseColor = { r, g, b } end
                    if Active(key) and S(key, 'style') then DrawFill(key, self) end
                end)
                bar:HookScript('OnSizeChanged', function(self) UpdateStyle(key, self) end)
                bar:HookScript('OnValueChanged', function(self) UpdateStyle(key, self) end)
                bar.auiXBHooked = true
            end
            SetupFade(key, bar)
            UpdateStyle(key, bar)
        end
    end
end

-- Begleiter-Stufe: nur den Text der Leiste ergaenzen (sonst wird die Leiste nicht angefasst)
local petTextLock = false
local function PetLevelText()
    local bar = GetBar('petExperience')
    local fs = bar and bar.text
    if not (fs and fs.GetText and fs.SetText) then return end
    if not fs.auiPetHooked then
        hooksecurefunc(fs, 'SetText', function(self) if not petTextLock then C_Timer.After(0, PetLevelText) end end)
        fs.auiPetHooked = true
    end
    if not (DB().enable and DB().petLevel) then return end
    local txt = fs:GetText()
    local lvl = UnitExists('pet') and UnitLevel('pet')
    if not txt or txt == '' or not lvl or lvl <= 0 then return end
    local prefix = string.format('%s %d : ', LEVEL or L['Level'], lvl)
    if txt:sub(1, #prefix) == prefix then return end
    petTextLock = true
    fs:SetText(prefix .. txt)
    petTextLock = false
end

local lastXP
function XB:OnXP()
    if not ready then return end
    local xp = UnitXP('player')
    if lastXP and xp ~= lastXP then flashUntil.experience = GetTime() + (S('experience', 'flashTime') or 3) end
    lastXP = xp
    local bar = GetBar('experience')
    if bar then UpdateStyle('experience', bar) end
end

function XB:Initialize()
    DB()
    DBmod = E:GetModule('DataBars', true)
    lastXP = UnitXP('player')
    self:RegisterEvent('PLAYER_XP_UPDATE', 'OnXP')
    self:RegisterEvent('UPDATE_EXHAUSTION', function() local b = GetBar('experience'); if b then UpdateStyle('experience', b) end end)
    self:RegisterEvent('PLAYER_LEVEL_UP', function() C_Timer.After(0.5, function() XB:UpdateAll() end) end)
    self:RegisterEvent('UPDATE_FACTION', function()
        flashUntil.reputation = GetTime() + (S('reputation', 'flashTime') or 3)
        local b = GetBar('reputation'); if b then UpdateStyle('reputation', b) end
    end)
    pcall(self.RegisterEvent, self, 'HONOR_XP_UPDATE', function()
        flashUntil.honor = GetTime() + (S('honor', 'flashTime') or 3)
    end)
    pcall(self.RegisterEvent, self, 'UNIT_PET_EXPERIENCE', function()
        flashUntil.petExperience = GetTime() + (S('petExperience', 'flashTime') or 3)
        if ready then C_Timer.After(0, PetLevelText) end
    end)
    pcall(self.RegisterEvent, self, 'UNIT_PET', function() if ready then C_Timer.After(0.2, PetLevelText) end end)
    pcall(self.RegisterEvent, self, 'UNIT_LEVEL', function(_, unit) if ready and unit == 'pet' then C_Timer.After(0, PetLevelText) end end)
    self:RegisterEvent('PLAYER_ENTERING_WORLD', function()
        C_Timer.After(3, function() ready = true; XB:UpdateAll(); PetLevelText() end)
    end)
    if DBmod and DBmod.UpdateAll then
        hooksecurefunc(DBmod, 'UpdateAll', function() C_Timer.After(0, function() XB:UpdateAll() end) end)
    end
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Erfahrungsleiste (Reiter: Global + je Leiste)
--==========================================================================--
local BAR_NAMES = { experience = 'Experience', reputation = 'Reputation', honor = 'Honor', petExperience = 'Pet experience' }

-- Einstellungs-Gruppen fuer einen Bereich: scope = 'global' oder ein Leisten-Schluessel
local function SettingsArgs(scope)
    local function T() local db = DB(); return scope == 'global' and db.global or db.perBar[scope] end
    -- je Leiste ohne eigenen Wert: globalen Wert anzeigen
    local function val(f) local t = T(); if t[f] ~= nil then return t[f] end return DB().global[f] end
    local function Off()
        local db = DB()
        if not db.enable then return true end
        if scope ~= 'global' then return not db.perBar[scope].override end
        return false
    end
    local function get(info) return val(info[#info]) end
    local function set(info, v)
        local t = T()
        t[info[#info]] = v
        XB:UpdateAll()
    end
    local function color(f)
        return {
            type = 'color', name = '', hasAlpha = false,
            get = function() local c = val(f); return c.r, c.g, c.b end,
            set = function(_, r, g, b) T()[f] = { r = r, g = g, b = b }; XB:UpdateAll() end,
        }
    end
    local function styleOff() return Off() or not val('style') end

    local args = {
        fadeGroup = {
            order = 10, type = 'group', inline = true, name = L['Fading'], disabled = Off, get = get, set = set,
            args = {
                fade = { order = 1, type = 'toggle', name = L['Fade out'],
                    desc = L['Replaces ElvUI\'s mouseover (which fades to 0) with an adjustable opacity.'] },
                alphaOut = { order = 2, type = 'range', name = L['Opacity without mouse'], min = 0, max = 1, step = 0.05, isPercent = true,
                    disabled = function() return Off() or not val('fade') end },
                alphaIn = { order = 3, type = 'range', name = L['Opacity with mouse'], min = 0.1, max = 1, step = 0.05, isPercent = true,
                    disabled = function() return Off() or not val('fade') end },
                fadeTime = { order = 4, type = 'range', name = L['Fade duration (seconds)'], min = 0.05, max = 2, step = 0.05,
                    disabled = function() return Off() or not val('fade') end },
                combatAlpha = { order = 5, type = 'range', name = L['Opacity in combat'], min = -1, max = 1, step = 0.05,
                    desc = L['-1 = same as without mouse.'],
                    disabled = function() return Off() or not val('fade') end },
                flashOnGain = { order = 6, type = 'toggle', name = L['Show briefly on gain'],
                    desc = L['Shows the bar fully for a few seconds when you gain experience or reputation.'],
                    disabled = function() return Off() or not val('fade') end },
                flashTime = { order = 7, type = 'range', name = L['Duration (seconds)'], min = 1, max = 10, step = 0.5,
                    disabled = function() return Off() or not val('fade') or not val('flashOnGain') end },
            },
        },
        colorGroup = {
            order = 20, type = 'group', inline = true, name = L['Fill color'], disabled = styleOff, get = get, set = set,
            args = {
                colorMode = { order = 1, type = 'select', name = L['Color Mode'],
                    values = function() return {
                        elvui = L['ElvUI color of the bar'], class = L['Class Color'], classGradient = L['Class Gradient'],
                        custom = L['Custom'], gradient = L['Color Gradient'],
                    } end },
                numColors = { order = 2, type = 'select', name = L['Number of colors'],
                    values = function() return { [2] = '2', [3] = '3' } end,
                    disabled = function() local m = val('colorMode'); return styleOff() or (m ~= 'gradient' and m ~= 'classGradient') end },
                gradient = { order = 3, type = 'toggle', name = L['Gradient'],
                    hidden = function() return val('colorMode') ~= 'elvui' end },
                gradientStrength = { order = 4, type = 'range', name = L['Gradient strength'], min = 0, max = 1, step = 0.05, isPercent = true,
                    desc = L['How much darker/brighter the ends are (ElvUI color and class gradient).'],
                    disabled = function() local m = val('colorMode'); return styleOff() or not ((m == 'elvui' and val('gradient')) or m == 'classGradient') end },
                color1 = (function()
                    local c = color('color1'); c.order = 5; c.name = L['Color 1']
                    c.disabled = function() local m = val('colorMode'); return styleOff() or (m ~= 'custom' and m ~= 'gradient') end
                    return c
                end)(),
                color2 = (function()
                    local c = color('color2'); c.order = 6; c.name = L['Color 2']
                    c.disabled = function() return styleOff() or val('colorMode') ~= 'gradient' end
                    return c
                end)(),
                color3 = (function()
                    local c = color('color3'); c.order = 7; c.name = L['Color 3']
                    c.disabled = function() return styleOff() or val('colorMode') ~= 'gradient' or (val('numColors') or 2) < 3 end
                    return c
                end)(),
            },
        },
        textGroup = {
            order = 22, type = 'group', inline = true, name = L['Text color'], disabled = Off, get = get, set = set,
            args = {
                textColorMode = { order = 1, type = 'select', name = L['Color Mode'],
                    values = function() return { default = L['Default (white)'], class = L['Class Color'], custom = L['Custom'] } end },
                textColor = (function()
                    local c = color('textColor'); c.order = 2; c.name = L['Color']
                    c.disabled = function() return Off() or val('textColorMode') ~= 'custom' end
                    return c
                end)(),
            },
        },
        borderGroup = {
            order = 25, type = 'group', inline = true, name = L['Border'], disabled = Off, get = get, set = set,
            args = {
                border = { order = 1, type = 'toggle', name = L['Gradient border'],
                    desc = L['Border with color gradient, like the alts window, minimap and panels.'] },
                borderMode = { order = 2, type = 'select', name = L['Color Mode'],
                    values = function() return { CLASS = L['Class Color'], CLASS_GRADIENT = L['Class Gradient'], CUSTOM = L['Custom'], GRADIENT = L['Color Gradient'] } end,
                    disabled = function() return Off() or not val('border') end },
                borderThree = { order = 3, type = 'toggle', name = L['3 colors (left - center - right)'],
                    disabled = function() return Off() or not val('border') end },
                borderOrientation = { order = 4, type = 'select', name = L['Gradient Orientation'],
                    values = function() return { HORIZONTAL = L['Horizontal'], VERTICAL = L['Vertical'] } end,
                    disabled = function() local m = val('borderMode'); return Off() or not val('border') or val('borderThree') or (m ~= 'GRADIENT' and m ~= 'CLASS_GRADIENT') end },
                borderInvert = { order = 5, type = 'toggle', name = L['Invert Gradient'],
                    disabled = function() local m = val('borderMode'); return Off() or not val('border') or val('borderThree') or (m ~= 'GRADIENT' and m ~= 'CLASS_GRADIENT') end },
                bColor1 = (function()
                    local c = color('bColor1'); c.order = 6; c.name = L['Color 1']
                    c.disabled = function() local m = val('borderMode'); return Off() or not val('border') or (m ~= 'CUSTOM' and m ~= 'GRADIENT') end
                    return c
                end)(),
                bColor2 = (function()
                    local c = color('bColor2'); c.order = 7; c.name = L['Color 2']
                    c.disabled = function() return Off() or not val('border') or val('borderMode') ~= 'GRADIENT' end
                    return c
                end)(),
                bColor3 = (function()
                    local c = color('bColor3'); c.order = 8; c.name = L['Color 3']
                    c.disabled = function() return Off() or not val('border') or val('borderMode') ~= 'GRADIENT' or not val('borderThree') end
                    return c
                end)(),
            },
        },
        styleGroup = {
            order = 30, type = 'group', inline = true, name = L['Style'], disabled = Off, get = get, set = set,
            args = {
                style = { order = 1, type = 'toggle', name = L['A-UI style'],
                    desc = L['Without A-UI style the bar keeps ElvUI\'s look; only the fading applies.'] },
                gloss = { order = 2, type = 'toggle', name = L['Gloss'], disabled = styleOff },
                glossAlpha = { order = 3, type = 'range', name = L['Gloss strength'], min = 0.02, max = 0.5, step = 0.02, isPercent = true,
                    disabled = function() return styleOff() or not val('gloss') end },
                spark = { order = 4, type = 'toggle', name = L['Glowing tip'], disabled = styleOff },
                segments = { order = 5, type = 'toggle', name = L['Segments'],
                    desc = L['Thin dividers like the Blizzard/Forever experience bar. Turn off ElvUI\'s "bubbles" to avoid double lines.'],
                    disabled = styleOff },
                segmentCount = { order = 6, type = 'range', name = L['Number of segments'], min = 2, max = 40, step = 1,
                    disabled = function() return styleOff() or not val('segments') end },
                restMarker = { order = 7, type = 'toggle', name = L['Rested marker'],
                    desc = L['Green line where the rested experience ends.'], disabled = styleOff,
                    hidden = function() return scope ~= 'global' and scope ~= 'experience' end },
            },
        },
    }
    return args
end

function XB:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end
    local root = {
        order = 9, type = 'group', name = L['Experience bar'], childGroups = 'tab',
        args = {
            intro = { order = 1, type = 'description', width = 'full', name = L['XPBAR_INTRO'] .. '\n' },
            enable = { order = 2, type = 'toggle', name = L['Enable'],
                get = function() return DB().enable end, set = function(_, v) DB().enable = v; XB:UpdateAll() end },
            bars = {
                order = 3, type = 'multiselect', name = L['Use for'], disabled = function() return not DB().enable end,
                values = function() local t = {}; for k, n in pairs(BAR_NAMES) do t[k] = L[n] end; return t end,
                get = function(_, k) return DB().bars[k] end,
                set = function(_, k, v) DB().bars[k] = v; XB:UpdateAll() end,
            },
            petLevel = { order = 4, type = 'toggle', name = L['Pet level on the pet experience bar'],
                desc = L['Shows the level of your pet in front of the text of ElvUI\'s pet experience bar.'],
                disabled = function() return not DB().enable end,
                get = function() return DB().petLevel end,
                set = function(_, v) DB().petLevel = v; if DBmod and DBmod.UpdateAll then pcall(DBmod.UpdateAll, DBmod) end; PetLevelText() end },
            global = { order = 10, type = 'group', name = L['Global'], args = SettingsArgs('global') },
        },
    }
    for i, key in ipairs(BAR_ORDER) do
        local args = SettingsArgs(key)
        args.override = {
            order = 1, type = 'toggle', name = L['Own settings for this bar'], width = 'full',
            desc = L['Off: this bar uses the global settings.'],
            disabled = function() return not DB().enable or not DB().bars[key] end,
            get = function() return DB().perBar[key].override end,
            set = function(_, v)
                local pb = DB().perBar[key]
                pb.override = v
                -- beim Einschalten mit den globalen Werten beginnen
                if v then for f, gv in pairs(DB().global) do if pb[f] == nil then pb[f] = type(gv) == 'table' and CopyTable(gv) or gv end end end
                XB:UpdateAll()
            end,
        }
        root.args[key] = { order = 10 + i, type = 'group', name = L[BAR_NAMES[key]], args = args,
            hidden = function() return not DB().bars[key] end }
    end
    E.Options.args.AUI.args.xpbar = root
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
end

do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiXPBarOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            XB:InsertOptions()
        end
        AUI.auiXPBarOptionsHooked = true
    end
end

E:RegisterModule(XB:GetName())
