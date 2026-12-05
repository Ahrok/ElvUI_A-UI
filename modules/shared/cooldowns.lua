--==========================================================================--
-- ElvUI_A-UI - Cooldown Manager (v1.17 - keine Blizzard-Item-Methoden mehr aufrufen)
-- Retail:  Blizzards Cooldown Manager (Essential / Utility / Buff-Icons / Buff-Leisten) im A-UI-Stil,
--          frei platzierbar ueber ElvUI-Mover, mit Glow und Ton. Die Daten liefert Blizzard
--          (Midnight: Kampfwerte sind "geheim", eigene Logik darauf ist nicht moeglich).
-- Classic: Eigener Viewer in derselben Optik (Classic Era, TBC). Liest Zauberbuch und Auren selbst
--          aus, automatisch mit manuellem Ein-/Ausblenden, plus Debuffs auf dem Ziel.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local CD = E:NewModule('AUI_Cooldowns', 'AceEvent-3.0')

local IS_RETAIL_CLIENT = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)
-- USE_BLIZZ: Blizzards Cooldown Manager vorhanden (Retail, inzwischen auch Classic Era).
-- Wird in Initialize ermittelt; ohne Blizzard-Viewer laeuft der eigene Viewer.
local USE_BLIZZ = IS_RETAIL_CLIENT

-- Midnight: Groessen/Skalierung mancher Blizzard-Frames sind "geheim" und duerfen nicht verglichen
-- oder verrechnet werden. Num() liefert dann den Ersatzwert.
local function Num(v, fallback)
    if v == nil then return fallback end
    if issecretvalue and issecretvalue(v) then return fallback end
    return v
end
local LCG = (E.Libs and E.Libs.CustomGlow) or (LibStub and LibStub('LibCustomGlow-1.0', true))
local LSM = E.LSM or (LibStub and LibStub('LibSharedMedia-3.0', true))

local TEX_PATH = [[Interface\AddOns\ElvUI_A-UI\media\Textures\]]
local TEX = {
    IconMask        = TEX_PATH .. 'IconMask.tga',
    IconBorder      = TEX_PATH .. 'IconBorder.tga',
    IconBorderNoOutline      = TEX_PATH .. 'IconBorder_NoOutline.tga',
    BarBorderNoOutline       = TEX_PATH .. 'PowerBorder_NoOutline.tga',
    BarBorderThinNoOutline   = TEX_PATH .. 'PowerBorder_Thin_NoOutline.tga',
    BarMask         = TEX_PATH .. 'PowerMask.tga',
    BarBorder       = TEX_PATH .. 'PowerBorder.tga',
    BarMaskThin     = TEX_PATH .. 'PowerMask_Thin.tga',
    BarBorderThin   = TEX_PATH .. 'PowerBorder_Thin.tga',
    IconSmoke       = TEX_PATH .. 'IconSmoke.tga',
    IconSmokeOuter  = TEX_PATH .. 'IconSmokeOuter.tga',   -- Icon (64x64) mittig auf 128x128
    BarSmoke        = TEX_PATH .. 'PowerSmoke.tga',
    BarSmokeOuter   = TEX_PATH .. 'PowerSmokeOuter.tga',  -- Leiste 896x112 mittig auf 1024x256
}

-- Gruppen: Reihenfolge = Reihenfolge im Menue
local GROUPS = { 'essential', 'utility', 'buffs', 'bars', 'debuffs' }
local RETAIL_VIEWERS = {
    essential = 'EssentialCooldownViewer',
    utility   = 'UtilityCooldownViewer',
    buffs     = 'BuffIconCooldownViewer',
    bars      = 'BuffBarCooldownViewer',
}

--==========================================================================--
-- EINSTELLUNGEN (E.db.AUI.cooldowns)
--==========================================================================--
local function GroupDefaults(t)
    local d = {
        enable    = true,
        useMover  = true,
        style     = 'global',  -- global, blizzard, elvui, aui
        size      = 36,        -- (alt) Icon-Groesse, wird nach iconWidth/iconHeight uebernommen
        iconWidth  = 36,       -- Icon-Breite in px
        iconHeight = 36,       -- Icon-Hoehe in px
        customLayout = false,  -- Retail: Anordnung selbst uebernehmen statt Blizzards Layout
        scale     = 1,         -- Skalierung (Retail: ganze Blizzard-Gruppe)
        spacing   = 4,
        perRow    = 8,
        growth    = 'RIGHT',   -- RIGHT, LEFT, UP, DOWN
        glow      = true,
        glowType  = 'button',  -- button, pixel, autocast
        glowTime  = 2,         -- Sekunden; 0 = solange aktiv (nur Auren)
        sound     = false,
        soundName = 'None',
        maxDuration = 0,       -- Auren: nur bis zu dieser Dauer (Sekunden, 0 = alle)
        onlyMine  = true,      -- Auren: nur eigene (vom Spieler/Begleiter)
        minCooldown = 0,       -- Cooldowns: Untergrenze (Sekunden)
        maxCooldown = 0,       -- Cooldowns: Obergrenze (Sekunden, 0 = keine)
        barWidth  = 200,
        barHeight = 16,
        smoke     = true,      -- Smoke dieser Gruppe (nur im A-UI-Stil)
    }
    for k, v in pairs(t or {}) do d[k] = v end
    return d
end

P.AUI = P.AUI or {}
P.AUI.cooldowns = {
    enable = true,
    style  = 'aui',            -- Stil fuer alle Gruppen: blizzard, elvui, aui
    smoke = {                       -- Smoke im A-UI-Stil (Farben wie bei den Unitframes)
        inner = true, innerAlpha = 0.45, innerColor = { r = 15 / 255, g = 20 / 255, b = 28 / 255 }, innerClass = false,
        outer = true, outerAlpha = 0.85, outerColor = { r = 0.55, g = 0.60, b = 0.65 }, outerClass = false,
    },
    borderOutline = false,         -- schwarze Aussenkontur der A-UI-Rahmen
    borderColorMode = 'default',   -- default, class, custom
    borderColor = { r = 0.55, g = 0.59, b = 0.65 },
    groups = {
        essential = GroupDefaults({ size = 40, iconWidth = 40, iconHeight = 40, maxCooldown = 180 }),
        utility   = GroupDefaults({ size = 32, iconWidth = 32, iconHeight = 32, minCooldown = 180.01 }),
        buffs     = GroupDefaults({ size = 34, iconWidth = 34, iconHeight = 34, maxDuration = 30, glowTime = 0, glow = false }),
        bars      = GroupDefaults({ growth = 'UP', perRow = 1, maxDuration = 120, glow = false, spacing = 3 }),
        debuffs   = GroupDefaults({ size = 30, iconWidth = 30, iconHeight = 30, maxDuration = 60, glow = false }),
    },
    hidden = { essential = {}, utility = {}, buffs = {}, bars = {}, debuffs = {} },   -- [spellID] = true
    added  = { essential = {}, utility = {}, buffs = {}, bars = {}, debuffs = {} },   -- [spellID] = true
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
    E.db.AUI.cooldowns = E.db.AUI.cooldowns or {}
    local db = E.db.AUI.cooldowns
    -- v1.0 hatte nur "shape" (an/aus): aus -> Blizzard-Stil, an -> globaler Stil
    if type(db.groups) == 'table' then
        for _, g in pairs(db.groups) do
            if type(g) == 'table' and g.iconWidth == nil and g.size then
                g.iconWidth, g.iconHeight = g.size, g.size
            end
            if type(g) == 'table' and g.shape ~= nil then
                if g.style == nil then g.style = (g.shape == false) and 'blizzard' or 'global' end
                g.shape = nil
            end
        end
    end
    MergeDefaults(db, P.AUI.cooldowns)
    return db
end

local function GDB(group) return DB().groups[group] end

local GROUP_TITLES = {
    essential = 'Essential Cooldowns',
    utility   = 'Utility Cooldowns',
    buffs     = 'Buff Icons',
    bars      = 'Buff Bars',
    debuffs   = 'Target Debuffs',
}

--==========================================================================--
-- GEMEINSAME HELFER: Optik, Glow, Ton
--==========================================================================--
local function PlayGroupSound(group, owner)
    local g = GDB(group)
    if not g.sound or not g.soundName or g.soundName == 'None' or not LSM then return end
    owner = owner or {}
    local now = GetTime()
    if owner.auiLastSound and now - owner.auiLastSound < 1 then return end   -- nicht doppelt
    owner.auiLastSound = now
    local file = LSM:Fetch('sound', g.soundName, true)
    if file then PlaySoundFile(file, 'Master') end
end

local function GlowStop(frame)
    if not LCG or not frame then return end
    if frame.auiGlowType == 'pixel' then LCG.PixelGlow_Stop(frame, 'AUI')
    elseif frame.auiGlowType == 'autocast' then LCG.AutoCastGlow_Stop(frame, 'AUI')
    elseif frame.auiGlowType == 'button' then LCG.ButtonGlow_Stop(frame) end
    frame.auiGlowType = nil
    if frame.auiGlowTimer then frame.auiGlowTimer:Cancel(); frame.auiGlowTimer = nil end
end

local function GlowStart(group, frame, seconds)
    local g = GDB(group)
    if not LCG or not frame or not g.glow then return end
    GlowStop(frame)
    local t = g.glowType or 'button'
    if t == 'pixel' then LCG.PixelGlow_Start(frame, nil, 8, 0.25, nil, 2, 0, 0, false, 'AUI')
    elseif t == 'autocast' then LCG.AutoCastGlow_Start(frame, nil, 8, 0.25, 1, 0, 0, 'AUI')
    else LCG.ButtonGlow_Start(frame) end
    frame.auiGlowType = t
    if seconds and seconds > 0 and C_Timer and C_Timer.NewTimer then
        frame.auiGlowTimer = C_Timer.NewTimer(seconds, function() GlowStop(frame) end)
    end
end

-- Rahmenfarbe: Standard (Textur-/ElvUI-Farbe), Klassenfarbe oder eigene Farbe
local function BorderColor()
    local db = DB()
    if db.borderColorMode == 'class' then
        local cc = (E.ClassColor and E:ClassColor(E.myclass, true)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[E.myclass])
        if cc then return cc.r, cc.g, cc.b, true end
    elseif db.borderColorMode == 'custom' and db.borderColor then
        return db.borderColor.r or 1, db.borderColor.g or 1, db.borderColor.b or 1, true
    end
    return 1, 1, 1, false
end

-- Die A-UI-Rahmentexturen sind grau mit schwarzer Kontur: Einfaerben per Vertexfarbe.
-- Damit Farben kraeftig werden, wird das Grau (~0.6) ausgeglichen.
local function ColorBorderTexture(tex)
    if not tex then return end
    local r, g, b, custom = BorderColor()
    if custom then
        tex:SetVertexColor(math.min(1, r * 1.6), math.min(1, g * 1.6), math.min(1, b * 1.6))
    else
        tex:SetVertexColor(1, 1, 1)
    end
end

-- Fremde Deko (ElvUI-Skin, WindTools-/ElvUI-Schatten) ausblenden, solange A-UI zeichnet
local function SuppressDecor(f, suppress)
    if type(f) ~= 'table' or not f.SetAlpha then return end
    f.auiSuppressed = suppress and true or nil
    f:SetAlpha(suppress and 0 or 1)
    if suppress and not f.auiSuppressHooked and f.Show then
        hooksecurefunc(f, 'Show', function(self) if self.auiSuppressed then self:SetAlpha(0) end end)
        if f.SetAlpha then
            hooksecurefunc(f, 'SetAlpha', function(self, a)
                if self.auiSuppressed and a and ((issecretvalue and issecretvalue(a)) or a > 0) and not self.auiAlphaLock then
                    self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil
                end
            end)
        end
        f.auiSuppressHooked = true
    end
end

local function SuppressForeign(obj, suppress)
    if type(obj) ~= 'table' then return end
    SuppressDecor(obj.backdrop, suppress)
    SuppressDecor(obj.shadow, suppress)
    SuppressDecor(obj.windShadowBackdrop, suppress)
end

-- Abgeschraegtes Icon: Maske aufs Icon, Rahmen darueber (Frame "owner" haelt beides)
local function ShapeIcon(owner, icon, enable)
    if not owner or not icon or not icon.AddMaskTexture then return end
    if not owner.auiIconMask then
        local m = owner:CreateMaskTexture()
        m:SetTexture(TEX.IconMask, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
        owner.auiIconMask = m
        local bf = CreateFrame('Frame', nil, owner)
        local bt = bf:CreateTexture(nil, 'OVERLAY', nil, 7)
        bt:SetAllPoints(bf)
        bt:SetTexture(TEX.IconBorder)
        bf.tex = bt
        owner.auiIconBorder = bf
    end
    local m, bf = owner.auiIconMask, owner.auiIconBorder
    m:ClearAllPoints(); m:SetAllPoints(icon)
    bf:ClearAllPoints(); bf:SetAllPoints(icon)
    bf:SetFrameLevel((owner.GetFrameLevel and owner:GetFrameLevel() or 1) + 5)
    bf.tex:SetTexture(DB().borderOutline and TEX.IconBorder or TEX.IconBorderNoOutline)
    ColorBorderTexture(bf.tex)
    if enable then
        if not icon.auiMasked then icon:AddMaskTexture(m); icon.auiMasked = true end
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        bf:Show()
    else
        if icon.auiMasked then icon:RemoveMaskTexture(m); icon.auiMasked = nil end
        bf:Hide()
    end
end

-- Leiste in Power-Form: Maske auf die Fuellung, Rahmen darueber
local function ShapeBar(bar, enable)
    if not bar or not bar.GetStatusBarTexture then return end
    local h = Num(bar:GetHeight(), 16)
    local maskPath = (h <= 16) and TEX.BarMaskThin or TEX.BarMask
    local outline = DB().borderOutline
    local borderPath
    if h <= 16 then borderPath = outline and TEX.BarBorderThin or TEX.BarBorderThinNoOutline
    else borderPath = outline and TEX.BarBorder or TEX.BarBorderNoOutline end
    if not bar.auiBarMask then
        bar.auiBarMask = bar:CreateMaskTexture()
        bar.auiBarMask:SetAllPoints(bar)
        local bf = CreateFrame('Frame', nil, bar)
        bf:SetAllPoints(bar)
        bf.tex = bf:CreateTexture(nil, 'OVERLAY', nil, 7)
        bf.tex:SetAllPoints(bf)
        -- eigener dunkler Hintergrund in Leistenform (ersetzt Blizzards Leistenhintergrund)
        bar.auiBarBg = bar:CreateTexture(nil, 'BACKGROUND', nil, -7)
        bar.auiBarBg:SetAllPoints(bar)
        bar.auiBarBg:SetColorTexture(0.05, 0.06, 0.08, 0.85)
        bar.auiBarBg:AddMaskTexture(bar.auiBarMask)
        bar.auiBarBg.auiOwn = true
        bar.auiBarBorder = bf
    end
    bar.auiBarMask:SetTexture(maskPath, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
    bar.auiBarBorder.tex:SetTexture(borderPath)
    ColorBorderTexture(bar.auiBarBorder.tex)
    bar.auiBarBorder:SetFrameLevel(bar:GetFrameLevel() + 3)
    local fill = bar:GetStatusBarTexture()
    if enable then
        if fill and fill ~= bar.auiMaskedFill then
            if bar.auiMaskedFill then pcall(bar.auiMaskedFill.RemoveMaskTexture, bar.auiMaskedFill, bar.auiBarMask) end
            fill:AddMaskTexture(bar.auiBarMask)
            bar.auiMaskedFill = fill
        end
        bar.auiBarBorder:Show()
        if bar.auiBarBg then bar.auiBarBg:Show() end
    else
        if bar.auiBarBg then bar.auiBarBg:Hide() end
        if bar.auiMaskedFill then pcall(bar.auiMaskedFill.RemoveMaskTexture, bar.auiMaskedFill, bar.auiBarMask); bar.auiMaskedFill = nil end
        bar.auiBarBorder:Hide()
    end
end

-- Stil einer Gruppe (eigener oder globaler)
local function GroupStyle(group)
    local st = GDB(group).style
    if not st or st == 'global' then st = DB().style or 'aui' end
    return st
end

-- Original-Texturkoordinaten merken, damit der Blizzard-Stil sie wiederherstellen kann
local function RememberTexCoord(icon)
    if icon.auiOrigTC == nil and icon.GetTexCoord then icon.auiOrigTC = { icon:GetTexCoord() } end
end

-- ElvUI-Stil: Pixelrahmen per Template um ein Objekt (Icon oder Leiste)
local function ElvUIBorder(owner, target, enable)
    if not owner or not target then return end
    local bd = owner.auiElvBorder
    if enable then
        if not bd then
            bd = CreateFrame('Frame', nil, owner, 'BackdropTemplate')
            if bd.SetTemplate then bd:SetTemplate() end
            owner.auiElvBorder = bd
        end
        bd:ClearAllPoints()
        if bd.SetOutside then bd:SetOutside(target) else bd:SetAllPoints(target) end
        bd:SetFrameLevel(math.max(0, (owner.GetFrameLevel and owner:GetFrameLevel() or 1) - 1))
        if bd.SetBackdropBorderColor then
            local r, g, b, custom = BorderColor()
            if custom then bd:SetBackdropBorderColor(r, g, b)
            else
                local bc = E.media and E.media.bordercolor
                if bc then bd:SetBackdropBorderColor(bc[1] or 0, bc[2] or 0, bc[3] or 0) end
            end
        end
        bd:Show()
    elseif bd then
        bd:Hide()
    end
end

-- Smoke: Farbe aus Einstellungen oder Klassenfarbe
local function SmokeColor(c, useClass)
    if useClass then
        local cc = (E.ClassColor and E:ClassColor(E.myclass, true)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[E.myclass])
        if cc then return cc.r, cc.g, cc.b end
    end
    c = c or {}
    return c.r or 1, c.g or 1, c.b or 1
end

local function SmokeWanted(group)
    return group and GroupStyle(group) == 'aui' and GDB(group).smoke and true or false
end

-- Innen-Smoke: Textur direkt im Element (ARTWORK, oberste Unterebene) mit eigener Maske.
-- So liegt sie ueber Icon/Fuellung, aber unter Texten (OVERLAY) und dem Abklingzeit-Wischer (Kind-Frame).
-- Aussen-Smoke: eigener Frame hinter dem Element, ragt ueber es hinaus
local function ApplySmoke(owner, target, kind, enable)
    if not owner or not target then return end
    local sdb = DB().smoke
    local isBar = (kind == 'bar')
    local holder = isBar and target or owner      -- Frame, in dem die Innen-Textur liegt
    local inner, outer = holder.auiSmokeInner, owner.auiSmokeOuter
    if not inner then
        inner = {}
        inner.tex = holder:CreateTexture(nil, 'ARTWORK', nil, 7)
        inner.tex.auiOwn = true
        inner.mask = holder:CreateMaskTexture()
        inner.tex:AddMaskTexture(inner.mask)
        holder.auiSmokeInner = inner
    end
    if not outer then
        outer = CreateFrame('Frame', nil, owner)
        outer.tex = outer:CreateTexture(nil, 'BACKGROUND')
        outer.tex:SetAllPoints(outer)
        owner.auiSmokeOuter = outer
    end
    local lvl = owner.GetFrameLevel and owner:GetFrameLevel() or 1

    -- innen
    if enable and sdb.inner then
        inner.tex:ClearAllPoints(); inner.tex:SetAllPoints(target)
        inner.tex:SetTexture(isBar and TEX.BarSmoke or TEX.IconSmoke)
        local h = target.GetHeight and Num(target:GetHeight(), 16) or 16
        inner.mask:SetTexture(isBar and ((h <= 16) and TEX.BarMaskThin or TEX.BarMask) or TEX.IconMask, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
        inner.mask:ClearAllPoints(); inner.mask:SetAllPoints(target)
        inner.tex:SetVertexColor(SmokeColor(sdb.innerColor, sdb.innerClass))
        inner.tex:SetAlpha(sdb.innerAlpha or 0.45)
        inner.tex:Show()
    else
        inner.tex:Hide()
    end

    -- aussen
    if enable and sdb.outer then
        local w, h = target:GetSize()
        w = Num(w, isBar and 200 or 36)
        h = Num(h, isBar and 16 or 36)
        if w > 0 and h > 0 then
            local px, py
            if isBar then px, py = w * (64 / 896), h * (72 / 112) else px, py = w * 0.5, h * 0.5 end
            outer:ClearAllPoints()
            outer:SetPoint('TOPLEFT', target, 'TOPLEFT', -px, py)
            outer:SetPoint('BOTTOMRIGHT', target, 'BOTTOMRIGHT', px, -py)
        end
        outer:SetFrameLevel(math.max(0, lvl - 1))
        outer.tex:SetTexture(isBar and TEX.BarSmokeOuter or TEX.IconSmokeOuter)
        outer.tex:SetVertexColor(SmokeColor(sdb.outerColor, sdb.outerClass))
        outer.tex:SetAlpha(sdb.outerAlpha or 0.85)
        outer:Show()
    else
        outer:Hide()
    end
end

-- Icon in einem der drei Stile darstellen
local function StyleIcon(owner, icon, style, group)
    if not owner or not icon then return end
    ApplySmoke(owner, icon, 'icon', style == 'aui' and SmokeWanted(group))
    RememberTexCoord(icon)
    ShapeIcon(owner, icon, style == 'aui')
    ElvUIBorder(owner, icon, style == 'elvui')
    if style == 'elvui' then
        icon:SetTexCoord(unpack(E.TexCoords or { 0.08, 0.92, 0.08, 0.92 }))
    elseif style == 'blizzard' and icon.auiOrigTC then
        icon:SetTexCoord(unpack(icon.auiOrigTC))
    end
end

-- Leiste in einem der drei Stile darstellen
local function StyleBar(bar, style, group)
    if not bar then return end
    ApplySmoke(bar, bar, 'bar', style == 'aui' and SmokeWanted(group))
    ShapeBar(bar, style == 'aui')
    ElvUIBorder(bar, bar, style == 'elvui')
end

-- Gemeinsame Anordnung fuer Icons und Leisten (Retail und Classic):
-- perRow Elemente pro Linie; RIGHT/LEFT = Linien waagerecht (Umbruch nach unten),
-- UP/DOWN = Linien senkrecht (Umbruch nach rechts). Liefert die Gesamtgroesse.
local function PlaceCells(container, frames, w, h, perRow, sp, growth)
    local n = #frames
    perRow = math.max(1, perRow or 1)
    sp = sp or 0
    local lines = math.max(1, math.ceil(math.max(n, 1) / perRow))
    local inLine = math.min(math.max(n, 1), perRow)
    local horizontal = (growth == 'RIGHT' or growth == 'LEFT')
    for i, f in ipairs(frames) do
        local idx = i - 1
        local pos, line = idx % perRow, math.floor(idx / perRow)
        f:ClearAllPoints()
        if growth == 'RIGHT' then
            f:SetPoint('TOPLEFT', container, 'TOPLEFT', pos * (w + sp), -line * (h + sp))
        elseif growth == 'LEFT' then
            f:SetPoint('TOPRIGHT', container, 'TOPRIGHT', -pos * (w + sp), -line * (h + sp))
        elseif growth == 'UP' then
            f:SetPoint('BOTTOMLEFT', container, 'BOTTOMLEFT', line * (w + sp), pos * (h + sp))
        else
            f:SetPoint('TOPLEFT', container, 'TOPLEFT', line * (w + sp), -pos * (h + sp))
        end
    end
    if horizontal then
        return inLine * w + (inLine - 1) * sp, lines * h + (lines - 1) * sp
    end
    return lines * w + (lines - 1) * sp, inLine * h + (inLine - 1) * sp
end

-- Leisten-Element: Icon links (quadratisch, Hoehe der Leiste), Leiste rechts daneben
local function LayoutBarItem(item, iconObj, bar, h)
    if iconObj and iconObj.ClearAllPoints and (not iconObj.IsShown or iconObj:IsShown()) then
        iconObj:ClearAllPoints()
        iconObj:SetPoint('LEFT', item, 'LEFT', 0, 0)
        iconObj:SetSize(h, h)
        if bar then
            bar:ClearAllPoints()
            bar:SetPoint('TOPLEFT', iconObj, 'TOPRIGHT', 2, 0)
            bar:SetPoint('BOTTOMRIGHT', item, 'BOTTOMRIGHT', 0, 0)
        end
    elseif bar then
        bar:ClearAllPoints()
        bar:SetAllPoints(item)
    end
end

-- Holder + ElvUI-Mover je Gruppe
local holders = {}
local function GetHolder(group, defaultPoint)
    if holders[group] then return holders[group] end
    local h = CreateFrame('Frame', 'AUI_Cooldowns_' .. group .. 'Holder', E.UIParent)
    h:SetSize(200, 40)
    h:SetPoint(unpack(defaultPoint))
    E:CreateMover(h, 'AUI_Cooldowns_' .. group .. 'Mover', 'A-UI ' .. L[GROUP_TITLES[group]], nil, nil, nil, 'ALL,GENERAL', nil, 'AUI,cooldowns')
    holders[group] = h
    return h
end

local DEFAULT_POINTS = {
    essential = { 'BOTTOM', E.UIParent, 'BOTTOM', 0, 360 },
    utility   = { 'BOTTOM', E.UIParent, 'BOTTOM', 0, 315 },
    buffs     = { 'BOTTOM', E.UIParent, 'BOTTOM', 0, 410 },
    bars      = { 'BOTTOM', E.UIParent, 'BOTTOM', -330, 360 },
    debuffs   = { 'BOTTOM', E.UIParent, 'BOTTOM', 330, 410 },
}

--==========================================================================--
-- RETAIL: Blizzards Cooldown-Viewer skinnen und an die Mover haengen
--==========================================================================--
local function GetItemFrames(viewer)
    -- Nur Kind-Frames durchgehen (kein Aufruf von Blizzards Viewer-Methoden, siehe IsForeignAura)
    local out = {}
    for _, c in ipairs({ viewer:GetChildren() }) do
        if c.Icon or c.Bar then table.insert(out, c) end
    end
    return out
end

local function GetItemIcon(item)
    local ic = item.Icon
    if type(ic) ~= 'table' or not ic.GetObjectType then return nil end
    if ic:GetObjectType() == 'Texture' then return ic end
    if ic.Icon and ic.Icon.GetObjectType and ic.Icon:GetObjectType() == 'Texture' then return ic.Icon end
end

-- Blizzards eckige Rahmen im Item ausblenden (Icon bekommt unseren Rahmen):
-- Atlanten bzw. Dateien mit "border"/"debuff" im Namen und Felder wie DebuffBorder, IconBorder ...
-- Deko-Texturen von Blizzard (Rahmen, Schatten, Overlays, Hintergruende), die eckig um das Icon liegen
local DECOR_WORDS = { 'border', 'debuff', 'shadow', 'overlay', 'backdrop', 'background' }
local function HasDecorWord(text)
    text = string.lower(text)
    for _, w in ipairs(DECOR_WORDS) do
        if string.find(text, w, 1, true) then return true end
    end
    return false
end

local function IsBorderTexture(r, key)
    if key and type(key) == 'string' and not string.find(string.lower(key), 'aui', 1, true) and HasDecorWord(key) then
        return true
    end
    local name = (r.GetAtlas and r:GetAtlas()) or (r.GetTexture and r:GetTexture())
    if type(name) == 'string' and not string.find(name, 'ElvUI_A-UI', 1, true) then
        return HasDecorWord(name)
    end
    return false
end

local function SetBorderAlpha(r, enable)
    r.auiHiddenBorder = enable and true or nil
    r:SetAlpha(enable and 0 or 1)
    if enable and not r.auiBorderAlphaHooked then
        -- Blizzard faerbt/zeigt den Debuff-Rahmen bei jedem Update neu
        hooksecurefunc(r, 'SetAlpha', function(self, a)
            if self.auiHiddenBorder and a and ((issecretvalue and issecretvalue(a)) or a > 0) and not self.auiAlphaLock then
                self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil
            end
        end)
        hooksecurefunc(r, 'Show', function(self) if self.auiHiddenBorder then self:SetAlpha(0) end end)
        r.auiBorderAlphaHooked = true
    end
end

local function HideSquareBorders(obj, enable)
    if not obj or not obj.GetRegions then return end
    local keyed = {}
    for k, v in pairs(obj) do
        if type(v) == 'table' and v.GetObjectType and v:GetObjectType() == 'Texture' then keyed[v] = k end
    end
    for _, r in ipairs({ obj:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == 'Texture' and IsBorderTexture(r, keyed[r]) then
            SetBorderAlpha(r, enable)
        end
    end
end

-- Stack-/Ladungszahlen liegen in Kind-Frames oder direkt im Item: ueber den Rahmen heben
local function RaiseTexts(item, owner)
    local border = owner and owner.auiIconBorder
    local top = (border and border:GetFrameLevel() or item:GetFrameLevel() + 5) + 1
    for _, c in ipairs({ item:GetChildren() }) do
        if c ~= border and c ~= item.Cooldown and c.GetObjectType and c:GetObjectType() ~= 'Cooldown' then
            for _, r in ipairs({ c:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == 'FontString' then
                    if c:GetFrameLevel() < top then c:SetFrameLevel(top) end
                    break
                end
            end
        end
    end
    -- FontStrings direkt im Item in eine Text-Ebene ueber dem Rahmen verschieben
    local layer = item.auiTextLayer
    for _, r in ipairs({ item:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == 'FontString' then
            if not layer then
                layer = CreateFrame('Frame', nil, item)
                layer:SetAllPoints(item)
                item.auiTextLayer = layer
            end
            r:SetParent(layer)
        end
    end
    if layer then layer:SetFrameLevel(top) end
end

-- Im A-UI-/ElvUI-Stil ersetzt A-UI die komplette Optik: alle Blizzard-Texturen des Items
-- (Rahmen, Schatten, Hintergruende, Overlays) ausblenden. Ausgenommen: Icon, Leistenfuellung,
-- Spark ("Pip") und A-UI-eigene Texturen.
local StripBlizzardDecor

local function StripRegions(obj, keep, enable)
    if not obj or not obj.GetRegions then return end
    local keyOf = {}
    for k, v in pairs(obj) do if type(v) == 'table' then keyOf[v] = k end end
    for _, r in ipairs({ obj:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == 'Texture' and not r.auiOwn and not keep[r] and keyOf[r] ~= 'Pip' then
            SetBorderAlpha(r, enable)
        end
    end
end

StripBlizzardDecor = function(item, icon, enable)
    local keep = {}
    if icon then keep[icon] = true end
    StripRegions(item, keep, enable)
    if item.Icon and item.Icon ~= icon and item.Icon.GetRegions then StripRegions(item.Icon, keep, enable) end
    local bar = item.Bar
    if bar and bar.GetStatusBarTexture then
        local fill = bar:GetStatusBarTexture()
        if fill then keep[fill] = true end
        StripRegions(bar, keep, enable)
        -- Hintergrund-Unterframes der Leiste (z.B. BarBG) ebenfalls
        for _, c in ipairs({ bar:GetChildren() }) do
            if c ~= bar.auiBarBorder and c ~= bar.auiSmokeOuter and c ~= bar.auiElvBorder and c.GetRegions then
                local hasText = false
                for _, r in ipairs({ c:GetRegions() }) do if r.GetObjectType and r:GetObjectType() == 'FontString' then hasText = true end end
                if not hasText then StripRegions(c, keep, enable) end
            end
        end
    end
end

local function StyleRetailItem(group, item)
    local icon = GetItemIcon(item)
    if icon then
        local owner = (item.Icon and item.Icon ~= icon) and item.Icon or item
        local style = GroupStyle(group)
        local custom = (style ~= 'blizzard')
        StyleIcon(owner, icon, style, group)
        StripBlizzardDecor(item, icon, custom)
        -- Schatten/Backdrops von ElvUI-Skin oder WindTools: bei A-UI weg, bei ElvUI-Stil nur unseren nutzen
        local suppress = (style ~= 'blizzard')
        SuppressForeign(item, suppress)
        SuppressForeign(icon, suppress)
        if owner ~= item then SuppressForeign(owner, suppress) end
        -- Abklingzeit-Wischer in Form der Maske (A-UI) bzw. Standard
        if item.Cooldown and item.Cooldown.SetSwipeTexture then
            if style == 'aui' then item.Cooldown:SetSwipeTexture(TEX.IconMask) else item.Cooldown:SetSwipeTexture('Interface\\Buttons\\WHITE8X8') end
        end
        if style ~= 'blizzard' then RaiseTexts(item, owner) end
        -- Icon neu gesetzt (Pool, neuer Zauber): Form sofort wieder anwenden
        if not icon.auiTexHooked then
            hooksecurefunc(icon, 'SetTexture', function()
                local st = GroupStyle(group)
                if st ~= 'blizzard' and owner.auiIconMask then
                    owner.auiIconMask:ClearAllPoints(); owner.auiIconMask:SetAllPoints(icon)
                    StyleIcon(owner, icon, st, group)
                end
            end)
            icon.auiTexHooked = true
        end
    end
    if item.Bar then
        StyleBar(item.Bar, GroupStyle(group), group)
        if not icon then StripBlizzardDecor(item, nil, GroupStyle(group) ~= 'blizzard') end
    end

    if item.auiHooked then return end
    item.auiHooked = true
    -- Item aus dem Pool wiederverwendet: neu stylen
    item:HookScript('OnShow', function(self) C_Timer.After(0, function() StyleRetailItem(group, self) end) end)

    -- Cooldown bereit: Glow + Ton. Die Werte selbst sind "geheim", aber Start und Ende
    -- des Cooldowns sind beobachtbar. Kurze Laufzeiten (globale Abklingzeit) werden ignoriert.
    local cdf = item.Cooldown
    if cdf and (group == 'essential' or group == 'utility') then
        local function started() cdf.auiStart = GetTime(); GlowStop(item) end
        hooksecurefunc(cdf, 'SetCooldown', started)
        if cdf.SetCooldownFromDurationObject then hooksecurefunc(cdf, 'SetCooldownFromDurationObject', started) end
        cdf:HookScript('OnCooldownDone', function()
            local st = cdf.auiStart
            cdf.auiStart = nil
            if not st or (GetTime() - st) < 2 then return end
            if not DB().enable or not GDB(group).enable then return end
            GlowStart(group, item, GDB(group).glowTime)
            PlayGroupSound(group, item)
        end)
    end

    -- Buff erscheint (Proc): das Item wird sichtbar
    if group == 'buffs' or group == 'bars' then
        item:HookScript('OnShow', function(self)
            if not DB().enable or not GDB(group).enable then return end
            local gt = GDB(group).glowTime
            GlowStart(group, self, gt)
            PlayGroupSound(group, self)
        end)
        item:HookScript('OnHide', function(self) GlowStop(self) end)
    end
end

local SkinRetailViewerSafe

-- Retail: Aura eines Items stammt nicht vom Spieler? (nur pruefbar, wenn die Daten nicht "geheim" sind)
local function IsForeignAura(item)
    -- Nur gespeicherte Felder lesen, KEINE Blizzard-Methoden des Items aufrufen: deren Code arbeitet in
    -- Midnight mit geheimen Werten und bricht ab, wenn ein Addon ihn aufruft ("tainted execution").
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByAuraInstanceID then return false end
    local unit = rawget(item, 'auraDataUnit') or 'player'
    local id = rawget(item, 'auraInstanceID')
    if not unit or not id then return false end
    if issecretvalue and (issecretvalue(id) or issecretvalue(unit)) then return false end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
    if not ok or type(aura) ~= 'table' then return false end
    local fromMe = aura.isFromPlayerOrPlayerPet
    if fromMe ~= nil and not (issecretvalue and issecretvalue(fromMe)) then return not fromMe end
    local src = aura.sourceUnit
    if src == nil or (issecretvalue and issecretvalue(src)) then return false end
    return not (src == 'player' or src == 'pet' or src == 'vehicle')
end

local function ApplyOwnFilter(group, item)
    local g = GDB(group)
    local hide = (group == 'buffs' or group == 'bars') and g.onlyMine ~= false and DB().enable and g.enable and IsForeignAura(item)
    item.auiForeign = hide or nil
    item:SetAlpha(hide and 0 or 1)
    if not item.auiForeignHooked then
        hooksecurefunc(item, 'SetAlpha', function(self, a)
            if self.auiForeign and a and ((issecretvalue and issecretvalue(a)) or a > 0) and not self.auiAlphaLock then
                self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil
            end
        end)
        item.auiForeignHooked = true
    end
end

local function RetailLayout(group)
    local g = GDB(group)
    local viewer = _G[RETAIL_VIEWERS[group]]
    if not viewer or not g.customLayout or not (DB().enable and g.enable) then return end
    if viewer.auiLayouting then return end
    viewer.auiLayouting = true
    local isBar = (group == 'bars')
    local items = {}
    for _, it in ipairs(GetItemFrames(viewer)) do
        if it:IsShown() and not it.auiForeign then table.insert(items, it) end
    end
    -- Blizzards Reihenfolge beibehalten, falls bekannt
    table.sort(items, function(a, b)
        local ia, ib = a.layoutIndex, b.layoutIndex
        if ia and ib and ia ~= ib then return ia < ib end
        return false
    end)
    local w = isBar and g.barWidth or g.iconWidth
    local h = isBar and g.barHeight or g.iconHeight
    for _, it in ipairs(items) do
        it:SetSize(w, h)
        if isBar then
            LayoutBarItem(it, it.Icon, it.Bar, h)
            if it.Icon and it.Icon.Icon and it.Icon.Icon.SetAllPoints then it.Icon.Icon:SetAllPoints(it.Icon) end
        else
            local icon = GetItemIcon(it)
            if icon then
                icon:ClearAllPoints()
                icon:SetAllPoints(it)
                if it.Cooldown then it.Cooldown:ClearAllPoints(); it.Cooldown:SetAllPoints(icon) end
            end
        end
    end
    local tw, th = PlaceCells(viewer, items, w, h, g.perRow, g.spacing, g.growth)
    local setSize = viewer.SetSizeBase or viewer.SetSize
    setSize(viewer, math.max(tw, 1), math.max(th, 1))
    viewer.auiLayouting = nil
end

local function QueueRetailLayout(group, viewer)
    if not viewer or viewer.auiLayoutQueued then return end
    viewer.auiLayoutQueued = true
    C_Timer.After(0, function()
        viewer.auiLayoutQueued = nil
        RetailLayout(group)
        SkinRetailViewerSafe(group)
    end)
end

local function SkinRetailViewer(group)
    local viewer = _G[RETAIL_VIEWERS[group]]
    if not viewer then return end
    for _, item in ipairs(GetItemFrames(viewer)) do
        StyleRetailItem(group, item)
        if group == 'buffs' or group == 'bars' then ApplyOwnFilter(group, item) end
        -- Items erscheinen/verschwinden ohne komplettes Layout (Buffs): eigenes Layout nachziehen
        if not item.auiLayoutHooked then
            item:HookScript('OnShow', function() if GDB(group).customLayout then QueueRetailLayout(group, viewer) end end)
            item:HookScript('OnHide', function() if GDB(group).customLayout then QueueRetailLayout(group, viewer) end end)
            item.auiLayoutHooked = true
        end
    end
end
SkinRetailViewerSafe = function(group) SkinRetailViewer(group) end

local function AnchorRetailViewer(group)
    local viewer = _G[RETAIL_VIEWERS[group]]
    if not viewer then return end
    local g = GDB(group)
    local holder = GetHolder(group, DEFAULT_POINTS[group])
    -- Skalierung: ueber SetScaleBase, falls der Bearbeitungsmodus SetScale ueberschreibt
    local scale = (DB().enable and g.enable) and (g.scale or 1) or 1
    if math.abs(Num(viewer:GetScale(), 1) - scale) > 0.001 then
        local setScale = viewer.SetScaleBase or viewer.SetScale
        viewer.auiAnchoring = true
        setScale(viewer, scale)
        viewer.auiAnchoring = nil
    end
    local w, h = viewer:GetSize()
    w, h = Num(w, 0), Num(h, 0)
    if w > 1 and h > 1 then holder:SetSize(w * scale, h * scale) end
    if not (DB().enable and g.enable and g.useMover) then return end
    if InCombatLockdown() and viewer:IsProtected() then return end
    -- Bearbeitungsmodus-Frames ersetzen SetPoint/ClearAllPoints durch eigene Varianten und positionieren
    -- intern ueber die *Base-Funktionen. Wir setzen den Anker deshalb ebenfalls ueber die Base-Funktionen.
    local clear = viewer.ClearAllPointsBase or viewer.ClearAllPoints
    local setp = viewer.SetPointBase or viewer.SetPoint
    viewer.auiAnchoring = true
    clear(viewer)
    setp(viewer, 'CENTER', holder, 'CENTER', 0, 0)
    viewer.auiAnchoring = nil
end

-- Mehrere Positions-Aenderungen in einem Frame zu einem Neu-Anker zusammenfassen
local function QueueReanchor(group, viewer)
    if viewer.auiAnchoring or viewer.auiReanchorQueued then return end
    local g = GDB(group)
    if not (DB().enable and g.enable and g.useMover) then return end
    viewer.auiReanchorQueued = true
    C_Timer.After(0, function()
        viewer.auiReanchorQueued = nil
        AnchorRetailViewer(group)
    end)
end

local auraWatch
local function WatchAurasRetail()
    if auraWatch then return end
    auraWatch = CreateFrame('Frame')
    auraWatch:RegisterUnitEvent('UNIT_AURA', 'player')
    auraWatch:SetScript('OnEvent', function()
        for _, group in ipairs({ 'buffs', 'bars' }) do
            local viewer = _G[RETAIL_VIEWERS[group]]
            if viewer and GDB(group).onlyMine ~= false then
                local changed = false
                for _, item in ipairs(GetItemFrames(viewer)) do
                    local was = item.auiForeign
                    ApplyOwnFilter(group, item)
                    if was ~= item.auiForeign then changed = true end
                end
                if changed and GDB(group).customLayout then RetailLayout(group) end
            end
        end
    end)
end

function CD:SetupRetail()
    WatchAurasRetail()
    for group, name in pairs(RETAIL_VIEWERS) do
        local viewer = _G[name]
        if viewer and not viewer.auiSetup then
            viewer.auiSetup = true
            GetHolder(group, DEFAULT_POINTS[group])
            -- Neue Items (Pool) nach jedem Layout stylen
            for _, fn in ipairs({ 'RefreshLayout', 'Layout', 'RefreshData' }) do
                if type(viewer[fn]) == 'function' then
                    hooksecurefunc(viewer, fn, function()
                        SkinRetailViewer(group)
                        if GDB(group).customLayout then QueueRetailLayout(group, viewer) end
                    end)
                end
            end
            viewer:HookScript('OnShow', function() SkinRetailViewer(group); AnchorRetailViewer(group) end)
            viewer:HookScript('OnSizeChanged', function(self, w, h)
                local holder = holders[group]
                local sc = Num(self:GetScale(), 1)
                w, h = Num(w, 0), Num(h, 0)
                if holder and w > 1 and h > 1 then holder:SetSize(w * sc, h * sc) end
            end)
            -- Bearbeitungsmodus oder Blizzard setzen die Position neu: wieder an den Mover haengen
            -- Blizzard positioniert ueber SetPoint, SetPointBase oder ApplySystemAnchor neu
            for _, fn in ipairs({ 'SetPoint', 'SetPointBase', 'ApplySystemAnchor', 'UpdateSystem', 'SetScale', 'SetScaleBase' }) do
                if type(viewer[fn]) == 'function' then
                    hooksecurefunc(viewer, fn, function(self) QueueReanchor(group, self) end)
                end
            end
        end
        if viewer then
            SkinRetailViewer(group)
            RetailLayout(group)
            AnchorRetailViewer(group)
        end
    end
end

--==========================================================================--
-- CLASSIC: eigener Viewer
--==========================================================================--
local BOOK = BOOKTYPE_SPELL or 'spell'

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end
local function SpellTexture(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
end
local function SpellCooldown(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local i = C_Spell.GetSpellCooldown(id)
        if i then return i.startTime or 0, i.duration or 0 end
    end
    if GetSpellCooldown then
        local s, d = GetSpellCooldown(id)
        return s or 0, d or 0
    end
    return 0, 0
end
local function SpellIDFromInput(text)
    if not text or text == '' then return nil end
    local id = tonumber(text)
    if id then return SpellName(id) and id or nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(text)
        return info and info.spellID
    end
    if GetSpellInfo then return select(7, GetSpellInfo(text)) end
end

-- Auren lesen (neue und alte API)
local function ForEachAura(unit, filter, fn)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local a = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
            if not a then break end
            fn(a.spellId, a.icon, a.applications or 0, a.duration or 0, a.expirationTime or 0, a.sourceUnit, a.name)
        end
    elseif UnitAura then
        for i = 1, 40 do
            local name, icon, count, _, duration, expires, source, _, _, spellId = UnitAura(unit, i, filter)
            if not name then break end
            fn(spellId, icon, count or 0, duration or 0, expires or 0, source, name)
        end
    end
end

-- Zauberbuch: alle aktiven Zauber mit Abklingzeit (hoechster Rang je Name)
local knownCooldowns = {}       -- [spellID] = Basis-Abklingzeit in Sekunden (oder beobachtet)
local observedCD = {}           -- [spellID] = laengste beobachtete Abklingzeit
-- Zauberbuch lesen: alte API (GetSpellTabInfo ...) oder neue (C_SpellBook), je nach Client-Version
local function ForEachSpellbookSpell(fn)
    local CSB = C_SpellBook
    if CSB and CSB.GetNumSpellBookSkillLines and CSB.GetSpellBookSkillLineInfo and CSB.GetSpellBookItemInfo then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        for line = 1, CSB.GetNumSpellBookSkillLines() do
            local info = CSB.GetSpellBookSkillLineInfo(line)
            if info and not info.shouldHide then
                local offset, num = info.itemIndexOffset or 0, info.numSpellBookItems or 0
                for i = offset + 1, offset + num do
                    local item = CSB.GetSpellBookItemInfo(i, bank)
                    if item then
                        local isSpell = (Enum and Enum.SpellBookItemType and item.itemType == Enum.SpellBookItemType.Spell) or item.itemType == 1
                        local id = item.actionID or item.spellID
                        if isSpell and id and not item.isPassive and not item.isOffSpec then fn(id) end
                    end
                end
            end
        end
        return true
    end
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(tab)
            for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
                local spellType, id = GetSpellBookItemInfo(i, BOOK)
                local passive = IsPassiveSpell and IsPassiveSpell(i, BOOK)
                if spellType == 'SPELL' and id and not passive then fn(id) end
            end
        end
        return true
    end
    return false
end

local function ScanSpellbook()
    wipe(knownCooldowns)
    local byName = {}
    do
        local function handle(id)
            do
                local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
                local secs = (base and base > 0) and (base / 1000) or observedCD[id]
                local name = SpellName(id)
                if name and secs and secs > 1.5 then byName[name] = { id = id, cd = secs } end
                if name and not secs then byName[name] = byName[name] or { id = id, cd = nil, candidate = true } end
            end
        end
        ForEachSpellbookSpell(handle)
    end
    for _, v in pairs(byName) do
        if v.cd then knownCooldowns[v.id] = v.cd end
    end
    CD.candidates = byName
end

-- Zauber ohne Basis-Abklingzeit lernen, sobald sie eine echte Abklingzeit zeigen
local function LearnObservedCooldowns()
    if not CD.candidates then return end
    for _, v in pairs(CD.candidates) do
        if v.candidate then
            local _, dur = SpellCooldown(v.id)
            if dur and dur > 1.5 then
                observedCD[v.id] = math.max(observedCD[v.id] or 0, dur)
                knownCooldowns[v.id] = observedCD[v.id]
                v.candidate = nil
            end
        end
    end
end

-- Icon-/Leistenpools je Gruppe
local pools = {}
local function CreateIcon(group, parent)
    local f = CreateFrame('Frame', nil, parent)
    f.icon = f:CreateTexture(nil, 'ARTWORK')
    f.icon:SetAllPoints(f)
    f.cd = CreateFrame('Cooldown', nil, f, 'CooldownFrameTemplate')
    f.cd:SetAllPoints(f)
    f.cd:SetDrawEdge(false)
    if E.RegisterCooldown then E:RegisterCooldown(f.cd) end
    f.textLayer = CreateFrame('Frame', nil, f)
    f.textLayer:SetAllPoints(f)
    f.textLayer:SetFrameLevel(f:GetFrameLevel() + 8)
    f.count = f.textLayer:CreateFontString(nil, 'OVERLAY')
    f.count:FontTemplate(nil, 13, 'OUTLINE')
    f.count:SetPoint('BOTTOMRIGHT', f, 'BOTTOMRIGHT', -1, 2)
    f:EnableMouse(true)
    f:SetScript('OnEnter', function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOMRIGHT')
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:Show()
    end)
    f:SetScript('OnLeave', function() GameTooltip:Hide() end)
    return f
end

local function CreateBar(group, parent)
    local f = CreateFrame('Frame', nil, parent)
    f.iconFrame = CreateFrame('Frame', nil, f)
    f.icon = f.iconFrame:CreateTexture(nil, 'ARTWORK')
    f.icon:SetAllPoints(f.iconFrame)
    f.bar = CreateFrame('StatusBar', nil, f)
    f.bar:SetStatusBarTexture(E.media.normTex)
    f.bar.bg = f.bar:CreateTexture(nil, 'BACKGROUND')
    f.bar.bg:SetAllPoints(f.bar)
    f.bar.bg:SetColorTexture(0, 0, 0, 0.5)
    f.name = f.bar:CreateFontString(nil, 'OVERLAY')
    f.name:FontTemplate(nil, 12, 'OUTLINE')
    f.name:SetPoint('LEFT', f.bar, 'LEFT', 6, 0)
    f.time = f.bar:CreateFontString(nil, 'OVERLAY')
    f.time:FontTemplate(nil, 12, 'OUTLINE')
    f.time:SetPoint('RIGHT', f.bar, 'RIGHT', -6, 0)
    return f
end

local function Acquire(group, index)
    pools[group] = pools[group] or {}
    local f = pools[group][index]
    if not f then
        local holder = GetHolder(group, DEFAULT_POINTS[group])
        f = (group == 'bars') and CreateBar(group, holder) or CreateIcon(group, holder)
        pools[group][index] = f
    end
    return f
end

local function LayoutGroup(group, count)
    local g = GDB(group)
    local holder = GetHolder(group, DEFAULT_POINTS[group])
    local isBar = (group == 'bars')
    local w = isBar and g.barWidth or g.iconWidth or g.size
    local h = isBar and g.barHeight or g.iconHeight or g.size
    local frames = {}
    for i = 1, count do
        local f = pools[group][i]
        f:SetSize(w, h)
        frames[i] = f
    end
    local tw, th = PlaceCells(holder, frames, w, h, g.perRow, g.spacing, g.growth)
    holder:SetSize(math.max(tw, 1), math.max(th, 1))
    local st = GroupStyle(group)
    for i = 1, count do
        local f = frames[i]
        if isBar then
            LayoutBarItem(f, f.iconFrame, f.bar, h)
            StyleIcon(f.iconFrame, f.icon, st, group)
            StyleBar(f.bar, st, group)
        else
            StyleIcon(f, f.icon, st, group)
            f.cd:SetSwipeTexture(st == 'aui' and TEX.IconMask or 'Interface\\Buttons\\WHITE8X8')
            f.textLayer:SetFrameLevel(f:GetFrameLevel() + 8)
        end
    end
    if pools[group] then
        for i = count + 1, #pools[group] do
            GlowStop(pools[group][i])
            pools[group][i]:Hide()
        end
    end
end

-- Daten je Gruppe sammeln
local function CollectCooldowns(group)
    local g = GDB(group)
    local hidden, added = DB().hidden[group], DB().added[group]
    local list = {}
    local function consider(id, base)
        if hidden[id] then return end
        if not added[id] then
            if g.minCooldown and g.minCooldown > 0 and base < g.minCooldown then return end
            if g.maxCooldown and g.maxCooldown > 0 and base > g.maxCooldown then return end
        end
        table.insert(list, { id = id, base = base })
    end
    for id, base in pairs(knownCooldowns) do consider(id, base) end
    for id in pairs(added) do
        if not knownCooldowns[id] and SpellName(id) then table.insert(list, { id = id, base = observedCD[id] or 0 }) end
    end
    table.sort(list, function(a, b)
        if a.base ~= b.base then return a.base < b.base end
        return a.id < b.id
    end)
    return list
end

local function CollectAuras(group)
    local g = GDB(group)
    local hidden, added = DB().hidden[group], DB().added[group]
    local unit, filter = 'player', 'HELPFUL'
    if group == 'debuffs' then unit, filter = 'target', 'HARMFUL' end
    local list = {}
    if not UnitExists(unit) then return list end
    ForEachAura(unit, filter, function(id, icon, count, duration, expires, source, name)
        if not id or hidden[id] then return end
        local mine = (source == 'player' or source == 'pet' or source == 'vehicle')
        if g.onlyMine ~= false and not mine and not added[id] then return end
        if not added[id] then
            if duration <= 0 then return end
            if g.maxDuration and g.maxDuration > 0 and duration > g.maxDuration then return end
        end
        table.insert(list, { id = id, icon = icon, count = count, duration = duration, expires = expires, name = name })
    end)
    table.sort(list, function(a, b) return (a.expires or 0) < (b.expires or 0) end)
    return list
end

-- Zustand fuer "wird bereit" / "neu erschienen"
local lastState = { essential = {}, utility = {}, buffs = {}, bars = {}, debuffs = {} }

local function UpdateCooldownGroup(group)
    local g = GDB(group)
    if not (DB().enable and g.enable) then
        if pools[group] then for _, f in ipairs(pools[group]) do f:Hide() end end
        return
    end
    local list = CollectCooldowns(group)
    local state = lastState[group]
    for i, e in ipairs(list) do
        local f = Acquire(group, i)
        f.spellID = e.id
        f.icon:SetTexture(SpellTexture(e.id))
        local start, dur = SpellCooldown(e.id)
        local onCD = dur and dur > 1.5
        if onCD then
            if f.cdStart ~= start or f.cdDur ~= dur then
                f.cd:SetCooldown(start, dur)
                f.cdStart, f.cdDur = start, dur
            end
            f.icon:SetDesaturated(true)
            GlowStop(f)
        else
            if f.cdStart then f.cd:Clear(); f.cdStart, f.cdDur = nil, nil end
            f.icon:SetDesaturated(false)
        end
        if state[e.id] and not onCD then
            -- gerade bereit geworden
            GlowStart(group, f, g.glowTime)
            PlayGroupSound(group, f)
        end
        state[e.id] = onCD or nil
        f.count:SetText('')
        f:Show()
    end
    LayoutGroup(group, #list)
end

local function UpdateAuraGroup(group)
    local g = GDB(group)
    if not (DB().enable and g.enable) then
        if pools[group] then for _, f in ipairs(pools[group]) do f:Hide() end end
        return
    end
    local list = CollectAuras(group)
    local state, seen = lastState[group], {}
    for i, a in ipairs(list) do
        local f = Acquire(group, i)
        f.spellID = a.id
        f.icon:SetTexture(a.icon)
        f.expires, f.duration = a.expires, a.duration
        if group == 'bars' then
            f.name:SetText(a.name or '')
            f.bar:SetMinMaxValues(0, a.duration > 0 and a.duration or 1)
            local r, gg, b = 0.2, 0.6, 1
            local cc = E.myclass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[E.myclass]
            if cc then r, gg, b = cc.r, cc.g, cc.b end
            f.bar:SetStatusBarColor(r, gg, b)
        else
            local st = a.expires - a.duration
            if a.duration > 0 then
                if f.cdStart ~= st or f.cdDur ~= a.duration then
                    f.cd:SetCooldown(st, a.duration)
                    f.cdStart, f.cdDur = st, a.duration
                end
            elseif f.cdStart then
                f.cd:Clear(); f.cdStart, f.cdDur = nil, nil
            end
            f.count:SetText((a.count and a.count > 1) and a.count or '')
        end
        if not state[a.id] then
            if g.glowTime and g.glowTime > 0 then GlowStart(group, f, g.glowTime)
            elseif g.glow then GlowStart(group, f, 0) end
            PlayGroupSound(group, f)
        elseif not g.glow then
            GlowStop(f)
        end
        seen[a.id] = true
        f:Show()
    end
    lastState[group] = seen
    LayoutGroup(group, #list)
end

-- Restzeit der Leisten fluessig aktualisieren
local function UpdateBarTimers()
    if not pools.bars then return end
    local now = GetTime()
    for _, f in ipairs(pools.bars) do
        if f:IsShown() and f.expires and f.duration and f.duration > 0 then
            local left = math.max(0, f.expires - now)
            f.bar:SetValue(left)
            f.time:SetText(left >= 60 and string.format('%dm', math.floor(left / 60)) or string.format('%.1f', left))
        end
    end
end

function CD:UpdateClassic()
    UpdateCooldownGroup('essential')
    UpdateCooldownGroup('utility')
    UpdateAuraGroup('buffs')
    UpdateAuraGroup('bars')
    UpdateAuraGroup('debuffs')
end

function CD:SetupClassic()
    ScanSpellbook()
    for _, g in ipairs(GROUPS) do GetHolder(g, DEFAULT_POINTS[g]) end

    local dirty, elapsed = true, 0
    local driver = CreateFrame('Frame')
    for _, ev in ipairs({ 'SPELL_UPDATE_COOLDOWN', 'SPELL_UPDATE_CHARGES', 'UNIT_AURA', 'PLAYER_TARGET_CHANGED',
                          'PLAYER_ENTERING_WORLD', 'SPELLS_CHANGED', 'LEARNED_SPELL_IN_TAB', 'CHARACTER_POINTS_CHANGED' }) do
        pcall(driver.RegisterEvent, driver, ev)
    end
    driver:SetScript('OnEvent', function(_, event, unit)
        if event == 'UNIT_AURA' and unit ~= 'player' and unit ~= 'target' then return end
        if event == 'SPELLS_CHANGED' or event == 'LEARNED_SPELL_IN_TAB' or event == 'CHARACTER_POINTS_CHANGED' then
            ScanSpellbook()
        elseif event == 'SPELL_UPDATE_COOLDOWN' then
            LearnObservedCooldowns()
        end
        dirty = true
    end)
    driver:SetScript('OnUpdate', function(_, el)
        elapsed = elapsed + el
        UpdateBarTimers()
        if (dirty and elapsed > 0.1) or elapsed > 0.5 then
            dirty, elapsed = false, 0
            CD:UpdateClassic()
        end
    end)
end

--==========================================================================--
-- AKTUALISIEREN / START
--==========================================================================--
function CD:Refresh()
    if USE_BLIZZ then
        self:SetupRetail()
    else
        self:UpdateClassic()
    end
end

local function DetectBlizzardViewer()
    if not _G.EssentialCooldownViewer then
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        if load then pcall(load, 'Blizzard_CooldownViewer') end
    end
    if not _G.EssentialCooldownViewer then return false end
    if C_CooldownViewer and C_CooldownViewer.IsCooldownViewerAvailable then
        local ok, available = pcall(C_CooldownViewer.IsCooldownViewerAvailable)
        if ok and available == false then return false end
    end
    return true
end

function CD:Initialize()
    DB()
    USE_BLIZZ = IS_RETAIL_CLIENT or DetectBlizzardViewer()
    if not DB().enable then return end
    if USE_BLIZZ then
        -- Blizzards Viewer kommen aus einem Load-on-Demand-Addon und dem Bearbeitungsmodus
        self:RegisterEvent('PLAYER_ENTERING_WORLD', function() C_Timer.After(1, function() CD:SetupRetail() end) end)
        pcall(self.RegisterEvent, self, 'EDIT_MODE_LAYOUTS_UPDATED', function() C_Timer.After(0.2, function() CD:SetupRetail() end) end)
        self:RegisterEvent('ADDON_LOADED', function(_, name)
            if name == 'Blizzard_CooldownViewer' then C_Timer.After(0.2, function() CD:SetupRetail() end) end
        end)
        C_Timer.After(2, function() CD:SetupRetail() end)
    else
        self:SetupClassic()
    end
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Cooldowns
--==========================================================================--
local function Refresh() CD:Refresh() end

-- ElvUI-Optionen schliessen, damit Blizzards Fenster nicht dahinter verschwindet
local function CloseElvUIOptions()
    local ACD = (E.Libs and E.Libs.AceConfigDialog) or (LibStub and LibStub('AceConfigDialog-3.0', true))
    if ACD and ACD.OpenFrames and ACD.OpenFrames.ElvUI then ACD:Close('ElvUI') end
end

-- Blizzards Cooldown-Einstellungen (welche Zauber in welcher Gruppe) oeffnen
function CD:OpenBlizzardSettings()
    if not USE_BLIZZ then return end
    if InCombatLockdown() then print('|cff00ffd2A-UI:|r ' .. L['Not possible in combat.']) return end
    if not _G.CooldownViewerSettings then
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        if load then pcall(load, 'Blizzard_CooldownViewer') end
    end
    local f = _G.CooldownViewerSettings
    if not f then print('|cff00ffd2A-UI:|r ' .. L['The Blizzard Cooldown Manager is not available.']) return end
    CloseElvUIOptions()
    if f.TogglePanel then f:TogglePanel()
    elseif ShowUIPanel then ShowUIPanel(f)
    else f:Show() end
end

-- Blizzards Bearbeitungsmodus (Groesse/Anordnung, wenn kein eigenes Layout aktiv ist)
function CD:OpenEditMode()
    if not USE_BLIZZ then return end
    if InCombatLockdown() then print('|cff00ffd2A-UI:|r ' .. L['Not possible in combat.']) return end
    local f = _G.EditModeManagerFrame
    if not f then return end
    CloseElvUIOptions()
    if ShowUIPanel then ShowUIPanel(f) else f:Show() end
end

SLASH_AUICDM1 = '/auicdm'
SlashCmdList.AUICDM = function() CD:OpenBlizzardSettings() end

local GROWTH_VALUES = function()
    return { RIGHT = L['Right'], LEFT = L['Left'], UP = L['Up'], DOWN = L['Down'] }
end

local function SoundValues()
    local t = { None = NONE or L['None'] }
    if LSM then for k in pairs(LSM:HashTable('sound')) do t[k] = k end end
    return t
end

local function GroupOptions(group, order)
    local isAura = (group == 'buffs' or group == 'bars' or group == 'debuffs')
    local isBar = (group == 'bars')
    local function G() return GDB(group) end
    local function Off() return not DB().enable or not G().enable end
    local args = {
        enable = { order = 1, type = 'toggle', name = L['Enable'], width = 'full', disabled = function() return not DB().enable end },
        useMover = {
            order = 2, type = 'toggle', name = L['Position via mover'], disabled = Off,
            desc = L['Places the group with an ElvUI mover (/moveui). Off: position stays with Blizzard Edit Mode.'],
            hidden = function() return not USE_BLIZZ end,
        },
        scale = {
            order = 2.5, type = 'range', name = L['Scale'], min = 0.5, max = 2, step = 0.01, bigStep = 0.05, isPercent = true,
            desc = L['Scales the whole Blizzard group. Icon count and order stay with the Blizzard settings.'],
            disabled = Off, hidden = function() return not USE_BLIZZ end,
        },
        smoke = {
            order = 3.5, type = 'toggle', name = L['Smoke'],
            desc = L['Smoke on and around the icons/bars of this group (A-UI style only).'],
            disabled = function() return Off() or GroupStyle(group) ~= 'aui' end,
        },
        style = {
            order = 3, type = 'select', name = L['Style'], disabled = Off,
            values = function()
                return { global = L['Like global setting'], blizzard = L['Blizzard (default)'], elvui = L['ElvUI'], aui = L['A-UI (beveled)'] }
            end,
            sorting = { 'global', 'blizzard', 'elvui', 'aui' },
        },
        customLayout = {
            order = 9, type = 'toggle', name = L['Own layout'], width = 'full', disabled = Off,
            desc = L['A-UI arranges the icons/bars itself (size in px, rows/columns, direction) instead of the Blizzard layout. The spells shown still come from the Blizzard settings.'],
            hidden = function() return not USE_BLIZZ end,
        },
        layout = {
            order = 10, type = 'group', name = L['Layout'], guiInline = true,
            disabled = function() return Off() or (USE_BLIZZ and not G().customLayout) end,
            args = {
                iconWidth  = { order = 1, type = 'range', name = L['Width (px)'], min = 12, max = 128, step = 1, hidden = function() return isBar end },
                iconHeight = { order = 2, type = 'range', name = L['Height (px)'], min = 12, max = 128, step = 1, hidden = function() return isBar end },
                barWidth   = { order = 1, type = 'range', name = L['Width (px)'], min = 40, max = 600, step = 1, hidden = function() return not isBar end },
                barHeight  = { order = 2, type = 'range', name = L['Height (px)'], min = 6, max = 60, step = 1, hidden = function() return not isBar end },
                spacing    = { order = 3, type = 'range', name = L['Spacing'], min = 0, max = 30, step = 1 },
                perRow     = { order = 4, type = 'range', name = L['Per line'], min = 1, max = 30, step = 1,
                               desc = L['How many icons/bars per line before a new line starts.'] },
                growth     = { order = 5, type = 'select', name = L['Direction'], values = function()
                                   return { RIGHT = L['Horizontal, to the right'], LEFT = L['Horizontal, to the left'],
                                            UP = L['Vertical, upwards'], DOWN = L['Vertical, downwards'] }
                               end },
            },
        },
        filter = {
            order = 20, type = 'group', name = L['Filter'], guiInline = true, disabled = Off,
            hidden = function() return USE_BLIZZ and not isAura end,
            args = {
                minCooldown = { order = 1, type = 'range', name = L['Min. cooldown (sec)'], min = 0, max = 600, step = 1, bigStep = 15, hidden = function() return isAura or USE_BLIZZ end },
                maxCooldown = { order = 2, type = 'range', name = L['Max. cooldown (sec, 0 = none)'], min = 0, max = 1800, step = 1, bigStep = 30, hidden = function() return isAura or USE_BLIZZ end },
                maxDuration = { order = 3, type = 'range', name = L['Max. duration (sec, 0 = all)'], min = 0, max = 1800, step = 1, bigStep = 15, hidden = function() return not isAura or USE_BLIZZ end },
                onlyMine = { order = 4, type = 'toggle', name = L['Only my own auras'], hidden = function() return not isAura end,
                             desc = L['Hides auras from other players (e.g. their HoTs). In Retail only possible where the aura source is not secret.'] },
            },
        },
        alerts = {
            order = 30, type = 'group', name = L['Alerts'], guiInline = true, disabled = Off,
            args = {
                glow     = { order = 1, type = 'toggle', name = isAura and L['Glow when gained'] or L['Glow when ready'] },
                glowType = { order = 2, type = 'select', name = L['Glow type'], values = { button = L['Proc glow'], pixel = L['Pixel'], autocast = L['Sparkles'] },
                             disabled = function() return Off() or not G().glow end },
                glowTime = { order = 3, type = 'range', name = L['Glow duration (sec)'], min = 0, max = 10, step = 0.5,
                             desc = isAura and L['0 = as long as the aura is active.'] or nil,
                             disabled = function() return Off() or not G().glow end },
                sound    = { order = 4, type = 'toggle', name = L['Play sound'] },
                soundName = { order = 5, type = 'select', dialogControl = 'LSM30_Sound', name = L['Sound'], values = SoundValues,
                              disabled = function() return Off() or not G().sound end },
            },
        },
        lists = {
            order = 40, type = 'group', name = L['Spells'], guiInline = true, disabled = Off,
            hidden = function() return USE_BLIZZ end,
            args = {
                info = { order = 0, type = 'description', width = 'full',
                         name = isAura and L['Auras are tracked automatically. Hide single auras or add auras that should always be shown.']
                                        or L['Cooldowns are taken from your spellbook automatically. Hide single spells or add spells manually.'] },
                hide = {
                    order = 1, type = 'multiselect', name = L['Hidden'], width = 'full',
                    values = function()
                        local t = {}
                        local list = isAura and (lastState[group] or {}) or knownCooldowns
                        for id in pairs(list) do local n = SpellName(id); if n then t[id] = n end end
                        for id in pairs(DB().hidden[group]) do local n = SpellName(id); if n then t[id] = n end end
                        return t
                    end,
                    get = function(_, id) return DB().hidden[group][id] and true or false end,
                    set = function(_, id, v) DB().hidden[group][id] = v or nil; Refresh() end,
                },
                add = {
                    order = 2, type = 'input', name = L['Add spell (ID or name)'], width = 'double',
                    get = function() return '' end,
                    set = function(_, v)
                        local id = SpellIDFromInput(v)
                        if id then DB().added[group][id] = true; DB().hidden[group][id] = nil; Refresh()
                        else print('|cff00ffd2A-UI:|r ' .. L['Spell not found:'] .. ' ' .. tostring(v)) end
                    end,
                },
                remove = {
                    order = 3, type = 'select', name = L['Remove added spell'], width = 'double',
                    values = function()
                        local t = {}
                        for id in pairs(DB().added[group]) do t[id] = SpellName(id) or tostring(id) end
                        return t
                    end,
                    get = function() return nil end,
                    set = function(_, id) DB().added[group][id] = nil; Refresh() end,
                },
            },
        },
    }
    return {
        order = order, type = 'group', name = L[GROUP_TITLES[group]],
        hidden = function() return USE_BLIZZ and group == 'debuffs' end,
        get = function(info) return G()[info[#info]] end,
        set = function(info, v) G()[info[#info]] = v; Refresh() end,
        args = args,
    }
end

function CD:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end
    local groups = {}
    for i, g in ipairs(GROUPS) do groups[g] = GroupOptions(g, 10 + i) end
    groups.intro = {
        order = 1, type = 'description', width = 'full',
        name = (USE_BLIZZ and L['CD_INTRO_RETAIL'] or L['CD_INTRO_CLASSIC']) .. '\n',
    }
    groups.enable = {
        order = 2, type = 'toggle', name = L['Enable'], width = 'full',
        desc = L['Requires a UI reload.'],
        get = function() return DB().enable end,
        set = function(_, v) DB().enable = v; E:StaticPopup_Show('CONFIG_RL') end,
    }
    groups.style = {
        order = 2.5, type = 'select', name = L['Style'], width = 'double',
        desc = L['Look of all groups. Each group can override it.'],
        values = function() return { blizzard = L['Blizzard (default)'], elvui = L['ElvUI'], aui = L['A-UI (beveled)'] } end,
        sorting = { 'blizzard', 'elvui', 'aui' },
        get = function() return DB().style end,
        set = function(_, v) DB().style = v; Refresh() end,
    }
    groups.borderColorMode = {
        order = 2.6, type = 'select', name = L['Border color'],
        values = function() return { default = L['Default'], class = L['Class color'], custom = L['Custom color'] } end,
        sorting = { 'default', 'class', 'custom' },
        get = function() return DB().borderColorMode end,
        set = function(_, v) DB().borderColorMode = v; Refresh() end,
    }
    groups.borderOutline = {
        order = 2.65, type = 'toggle', name = L['Black outline'],
        desc = L['Dark outer contour of the A-UI borders. Off: only the colored border line.'],
        get = function() return DB().borderOutline end,
        set = function(_, v) DB().borderOutline = v; Refresh() end,
    }
    groups.borderColor = {
        order = 2.7, type = 'color', name = L['Custom color'],
        disabled = function() return DB().borderColorMode ~= 'custom' end,
        get = function() local c = DB().borderColor; return c.r, c.g, c.b, 1 end,
        set = function(_, r, g, b) local c = DB().borderColor; c.r, c.g, c.b = r, g, b; Refresh() end,
    }
    local function SmokeColorOpt(order, name, field, classField)
        return {
            order = order, type = 'color', name = name,
            disabled = function() return DB().smoke[classField] end,
            get = function() local c = DB().smoke[field]; return c.r, c.g, c.b, 1 end,
            set = function(_, r, g, b) local c = DB().smoke[field]; c.r, c.g, c.b = r, g, b; Refresh() end,
        }
    end
    groups.smoke = {
        order = 2.8, type = 'group', name = L['Smoke (A-UI style)'], guiInline = true,
        get = function(info) return DB().smoke[info[#info]] end,
        set = function(info, v) DB().smoke[info[#info]] = v; Refresh() end,
        args = {
            inner      = { order = 1, type = 'toggle', name = L['Inner (on the icon)'] },
            innerAlpha = { order = 2, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                           disabled = function() return not DB().smoke.inner end },
            innerClass = { order = 3, type = 'toggle', name = L['Class color'], disabled = function() return not DB().smoke.inner end },
            innerColor = SmokeColorOpt(4, L['Color'], 'innerColor', 'innerClass'),
            outer      = { order = 5, type = 'toggle', name = L['Outer (around the border)'] },
            outerAlpha = { order = 6, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                           disabled = function() return not DB().smoke.outer end },
            outerClass = { order = 7, type = 'toggle', name = L['Class color'], disabled = function() return not DB().smoke.outer end },
            outerColor = SmokeColorOpt(8, L['Color'], 'outerColor', 'outerClass'),
        },
    }
    groups.blizzSettings = {
        order = 2.1, type = 'execute', name = L['Blizzard cooldown settings'],
        desc = L['Opens Blizzard\'s Cooldown Manager settings (which spells appear in which group). Also: /auicdm'],
        hidden = function() return not USE_BLIZZ end,
        func = function() CD:OpenBlizzardSettings() end,
    }
    groups.editMode = {
        order = 2.2, type = 'execute', name = L['Edit Mode'],
        desc = L['Opens Blizzard Edit Mode (size and arrangement when "Own layout" is off).'],
        hidden = function() return not USE_BLIZZ end,
        func = function() CD:OpenEditMode() end,
    }
    groups.movers = {
        order = 3, type = 'execute', name = L['Toggle movers'],
        func = function() E:ToggleMoveMode() end,
    }
    E.Options.args.AUI.args.cooldowns = {
        order = 6, type = 'group', name = L['Cooldowns'], childGroups = 'tab',
        args = groups,
    }
end

do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiCDOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            CD:InsertOptions()
        end
        AUI.auiCDOptionsHooked = true
    end
end

--==========================================================================--
-- Diagnose: /auicd  (zeigt, ob Icon/Name der Buff-Leisten leer oder nur verdeckt sind)
--==========================================================================--
local function SafeStr(v)
    if issecretvalue and issecretvalue(v) then return '<secret>' end
    local ok, str = pcall(tostring, v)
    return ok and str or '?'
end

local function DescribeRegion(label, r)
    if not r then return label .. '=nil' end
    local shown = r.IsShown and r:IsShown()
    local alpha = r.GetAlpha and r:GetAlpha() or 1
    local eff = r.GetEffectiveAlpha and r:GetEffectiveAlpha() or alpha
    local extra = ''
    if r.GetObjectType and r:GetObjectType() == 'Texture' then
        extra = ' tex=' .. SafeStr(r:GetTexture())
        local _, _, w = r:GetRect()
        extra = extra .. ' w=' .. SafeStr(Num(w, nil) and math.floor(Num(w, 0) + 0.5) or '<secret>')
    elseif r.GetObjectType and r:GetObjectType() == 'FontString' then
        local txt = r.GetText and r:GetText()
        extra = ' text=' .. (txt == nil and 'nil' or (issecretvalue and issecretvalue(txt) and '<secret>' or ('"' .. SafeStr(txt) .. '"')))
        local p = r:GetParent()
        extra = extra .. ' parentLvl=' .. SafeStr(p and p.GetFrameLevel and p:GetFrameLevel())
    end
    return string.format('%s shown=%s a=%.2f eff=%.2f%s', label, SafeStr(shown), alpha or 0, eff or 0, extra)
end

SLASH_AUICD1 = '/auicd'
SlashCmdList.AUICD = function()
    if not USE_BLIZZ then
        -- Classic: was erfasst der eigene Viewer?
        local api = (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines) and 'C_SpellBook' or (GetSpellTabInfo and 'GetSpellTabInfo' or 'keine')
        local nKnown, nCand = 0, 0
        for _ in pairs(knownCooldowns) do nKnown = nKnown + 1 end
        if CD.candidates then for _, v in pairs(CD.candidates) do if v.candidate then nCand = nCand + 1 end end end
        print(string.format('|cff00ffd2A-UI|r Classic-Viewer: Zauberbuch-API=%s  Cooldowns=%d  noch unbekannt=%d  BaseCooldown-API=%s',
            api, nKnown, nCand, tostring(GetSpellBaseCooldown ~= nil)))
        for _, g in ipairs(GROUPS) do
            local n = 0
            if pools[g] then for _, f in ipairs(pools[g]) do if f:IsShown() then n = n + 1 end end end
            local h = holders[g]
            print(string.format('  %s: an=%s  sichtbar=%d  Holder=%s', g, tostring(GDB(g).enable), n,
                h and string.format('%.0fx%.0f', Num(h:GetWidth(), 0), Num(h:GetHeight(), 0)) or '-'))
        end
        return
    end
    local viewer = _G[RETAIL_VIEWERS.bars]
    if not viewer then print('|cff00ffd2A-UI:|r BuffBarCooldownViewer = nil') return end
    print('|cff00ffd2A-UI|r Buff-Leisten:')
    for i, item in ipairs(GetItemFrames(viewer)) do
        if item:IsShown() then
            local icon = GetItemIcon(item)
            local bar = item.Bar
            print(string.format(' #%d item lvl=%s  iconFrame lvl=%s  bar lvl=%s  border lvl=%s', i,
                SafeStr(item:GetFrameLevel()), SafeStr(item.Icon and item.Icon.GetFrameLevel and item.Icon:GetFrameLevel()),
                SafeStr(bar and bar:GetFrameLevel()), SafeStr(bar and bar.auiBarBorder and bar.auiBarBorder:GetFrameLevel())))
            print('    ' .. DescribeRegion('icon', icon))
            if item.Icon and item.Icon.GetObjectType and item.Icon:GetObjectType() ~= 'Texture' then
                print('    ' .. DescribeRegion('iconFrame', item.Icon))
            end
            print('    ' .. DescribeRegion('name', bar and (bar.Name or bar.Text)))
            print('    ' .. DescribeRegion('duration', bar and (bar.Duration or bar.Time)))
        end
    end
end

E:RegisterModule(CD:GetName())
