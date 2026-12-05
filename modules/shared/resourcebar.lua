--==========================================================================--
-- ElvUI_A-UI - Klassenressourcen-Leiste (v1.0)
-- Frei konfigurierbare Leiste fuer Leben, Primaerressource (Mana/Wut/Energie ...) und Kombopunkte
-- bzw. Klassenressourcen (Retail: Heilige Kraft, Chi, Seelensplitter ...), mit Energie-Tick und
-- 5-Sekunden-Regel. Eigener Mover oder angeheftet an den Cooldown Manager. Rahmen ueber Faerbung.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local function Color(r, g, b) return { r = r, g = g, b = b } end
P.AUI = P.AUI or {}
P.AUI.resourceBar = {
    enable = true,
    style = 'aui',             -- aui (Power-Form mit Smoke), elvui (Pixelrahmen)
    borderOutline = true,      -- A-UI: Rahmen mit dunkler Kontur
    smoke = true,              -- A-UI: Smoke-Schein
    smokeInner = true,
    smokeOuter = true,
    smokeClass = true,         -- Smoke in Klassenfarbe (sonst Farbe unten)
    smokeColor = Color(1, 0.82, 0),
    smokeInnerAlpha = 0.35,
    smokeOuterAlpha = 0.8,
    attach = 'mover',          -- mover, cooldowns
    attachSide = 'BELOW',      -- ABOVE, BELOW (am Cooldown Manager)
    attachOffset = 4,
    width = 240,
    spacing = 3,
    texture = '',              -- '' = ElvUI-Textur
    bgAlpha = 0.6,
    fontSize = 11,
    visibility = 'always',     -- always, combat, fade (ausserhalb gedimmt), combatFull (nach dem Kampf bis Ressource voll)
    oocAlpha = 0.35,           -- Deckkraft ausserhalb des Kampfes bei "fade"
    health = { enable = false, order = 1, height = 10, colorMode = 'CLASS', color = Color(0.2, 0.8, 0.2), color2 = Color(0.05, 0.3, 0.05),
               text = 'percent', textPos = 'CENTER', textColorMode = 'WHITE', textColor = Color(1, 1, 1) },
    power  = { enable = true,  order = 2, height = 14, colorMode = 'POWER', color = Color(0.2, 0.4, 1), color2 = Color(0.05, 0.1, 0.4),
               text = 'current', textPos = 'CENTER', textColorMode = 'WHITE', textColor = Color(1, 1, 1), tick = true },
    combo  = { enable = true,  order = 3, height = 10,  colorMode = 'ELVUI', color = Color(1, 0.82, 0), color2 = Color(1, 0.3, 0),
               gap = 3, onlyRelevant = true, text = 'none', textPos = 'CENTER', textColorMode = 'WHITE', textColor = Color(1, 1, 1) },
}
-- Rahmenfarbe ueber das Faerbung-Modul
if P.AUI.coloring and P.AUI.coloring.borders and P.AUI.coloring.borders.resourceBar == nil then
    P.AUI.coloring.borders.resourceBar = { enable = false, colorMode = 'CLASS_GRADIENT', color1 = Color(1, 0.82, 0), color2 = Color(1, 0.2, 0), color3 = Color(0.5, 0, 0) }
end

local function Merge(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then dst[k] = type(v) == 'table' and CopyTable(v) or v
        elseif type(v) == 'table' and type(dst[k]) == 'table' then Merge(dst[k], v) end
    end
end
local function DB()
    local db = E.db.AUI.resourceBar
    if not db then E.db.AUI.resourceBar = CopyTable(P.AUI.resourceBar); db = E.db.AUI.resourceBar end
    Merge(db, P.AUI.resourceBar)
    if not db.v2 then                         -- frueherer Standard "eigene Farbe" -> wie Einheitenfenster
        if db.combo.colorMode == 'CUSTOM' then db.combo.colorMode = 'ELVUI' end
        db.v2 = true
    end
    if db.visibility == 'combatTarget' then db.visibility = 'fade' end
    if db.hideFullOOC ~= nil then                -- fruehere Zusatzoption -> eigener Modus
        if db.hideFullOOC and db.visibility ~= 'combat' then db.visibility = 'combatFull' end
        db.hideFullOOC = nil
    end
    return db
end
local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

--==========================================================================--
-- KLASSENRESSOURCE
--==========================================================================--
local PT = Enum and Enum.PowerType or {}
local CLASS_POWER = {             -- Retail-Klassenressourcen (Classic/Forever: nur Kombopunkte)
    PALADIN = PT.HolyPower, MONK = PT.Chi, WARLOCK = PT.SoulShards, EVOKER = PT.Essence,
}
local function ComboInfo()
    local class = E.myclass
    local ptype = CLASS_POWER[class]
    if ptype and UnitPowerMax('player', ptype) and UnitPowerMax('player', ptype) > 0 then
        return Plain(UnitPower('player', ptype)) or 0, Plain(UnitPowerMax('player', ptype)) or 5, true
    end
    local cur, max
    if PT.ComboPoints and UnitPower then
        cur, max = Plain(UnitPower('player', PT.ComboPoints)), Plain(UnitPowerMax('player', PT.ComboPoints))
    end
    if (not cur or (cur == 0 and GetComboPoints)) and GetComboPoints then
        cur = Plain(GetComboPoints('player', 'target')) or cur
    end
    max = (max and max > 0) and max or 5
    local _, token = UnitPowerType('player')
    local relevant = class == 'ROGUE' or (class == 'DRUID' and token == 'ENERGY') or (cur or 0) > 0
    return cur or 0, max, relevant
end

--==========================================================================--
-- AUFBAU
--==========================================================================--
local holder, bars = nil, {}
local ResourceFull
local lastPowerChange = 0           -- letzter Zeitpunkt, an dem sich die Ressource veraendert hat
local LSM = E.Libs and E.Libs.LSM
local function Texture()
    local db = DB()
    if db.texture ~= '' and LSM then
        local t = LSM:Fetch('statusbar', db.texture, true)
        if t then return t end
    end
    return (E.media and E.media.normTex) or 'Interface\\TargetingFrame\\UI-StatusBar'
end
local function SetFont(fs, size)
    if fs.FontTemplate then fs:FontTemplate(nil, size, 'OUTLINE') else fs:SetFont(STANDARD_TEXT_FONT, size, 'OUTLINE') end
end

local function NewBar(key)
    local b = CreateFrame('Frame', nil, holder)
    b.key = key
    b.bd = CreateFrame('Frame', nil, b)
    b.bd:SetAllPoints()
    b.bd:SetFrameLevel(b:GetFrameLevel())
    if b.bd.SetTemplate then b.bd:SetTemplate('Transparent') end
    b.sb = CreateFrame('StatusBar', nil, b)
    b.sb:SetPoint('TOPLEFT', 1, -1)
    b.sb:SetPoint('BOTTOMRIGHT', -1, 1)
    b.sb:SetFrameLevel(b:GetFrameLevel() + 1)
    b.over = CreateFrame('Frame', nil, b)           -- Text ueber Leiste und Segmenten
    b.over:SetAllPoints()
    b.over:SetFrameLevel(b:GetFrameLevel() + 10)
    b.text = b.over:CreateFontString(nil, 'OVERLAY')
    b.spark = b.sb:CreateTexture(nil, 'OVERLAY')
    b.spark:SetTexture('Interface\\CastingBar\\UI-CastingBar-Spark')
    b.spark:SetBlendMode('ADD')
    b.spark:Hide()
    b.segs = {}
    bars[key] = b
    return b
end

local function Seg(b, i)
    local s = b.segs[i]
    if s then return s end
    s = CreateFrame('Frame', nil, b)
    if s.SetTemplate then s:SetTemplate('Transparent') end
    s.fill = s:CreateTexture(nil, 'ARTWORK')
    s.fill:SetPoint('TOPLEFT', 1, -1)
    s.fill:SetPoint('BOTTOMRIGHT', -1, 1)
    b.segs[i] = s
    return s
end

--==========================================================================--
-- FARBEN
--==========================================================================--
local function ClassC()
    local c = E:ClassColor(E.myclass, true)
    return c and c.r or 1, c and c.g or 1, c and c.b or 1
end
local function PowerC()
    local _, token = UnitPowerType('player')
    local c = token and PowerBarColor and PowerBarColor[token]
    if c then return c.r, c.g, c.b end
    return 0.2, 0.4, 1
end
local function Gradient(tex, r1, g1, b1, r2, g2, b2)
    if not tex then return end
    if CreateColor and tex.SetGradient then
        local ok = pcall(tex.SetGradient, tex, 'HORIZONTAL', CreateColor(r1, g1, b1, 1), CreateColor(r2, g2, b2, 1))
        if ok then return true end
    end
    if tex.SetGradient then return pcall(tex.SetGradient, tex, 'HORIZONTAL', r1, g1, b1, r2, g2, b2) end
end
-- Farbe einer Leiste nach Modus: POWER, CLASS, CLASS_GRADIENT, CUSTOM, GRADIENT
local function ApplyFill(tex, cfg, isPower)
    if not tex then return end
    local mode = cfg.colorMode
    local r, g, b
    if mode == 'POWER' then r, g, b = PowerC()
    elseif mode == 'CLASS' or mode == 'CLASS_GRADIENT' then r, g, b = ClassC()
    else r, g, b = cfg.color.r, cfg.color.g, cfg.color.b end
    if mode == 'CLASS_GRADIENT' then
        tex:SetVertexColor(1, 1, 1, 1)
        if Gradient(tex, r * 0.45, g * 0.45, b * 0.45, r, g, b) then return end
    elseif mode == 'GRADIENT' then
        tex:SetVertexColor(1, 1, 1, 1)
        if Gradient(tex, cfg.color2.r, cfg.color2.g, cfg.color2.b, r, g, b) then return end
    end
    if tex.SetGradient and CreateColor then pcall(tex.SetGradient, tex, 'HORIZONTAL', CreateColor(r, g, b, 1), CreateColor(r, g, b, 1)) end
    tex:SetVertexColor(r, g, b, 1)
end

-- Kombopunkt-/Klassenressourcen-Farbe wie in den Einheitenfenstern (ElvUI: Farben -> Klassenressourcen)
local function ElvComboColor(i, max)
    local cr = E.db.unitframe and E.db.unitframe.colors and E.db.unitframe.colors.classResources
    if not cr then return nil end
    local t
    if CLASS_POWER[E.myclass] then t = cr[E.myclass] end
    t = t or cr.comboPoints
    if type(t) ~= 'table' then return nil end
    if t.r then return t.r, t.g, t.b end
    local c = t[i] or t[#t]
    if type(c) == 'table' and c.r then return c.r, c.g, c.b end
end

--==========================================================================--
-- TEXT
--==========================================================================--
local function Short(v)
    if E.ShortValue then return E:ShortValue(v) end
    if v >= 1e6 then return string.format('%.1fm', v / 1e6) elseif v >= 1e4 then return string.format('%.1fk', v / 1e3) end
    return tostring(v)
end
local function FormatText(mode, cur, max)
    if mode == 'none' or not cur or not max then return '' end
    local pct = max > 0 and math.floor(cur / max * 100 + 0.5) or 0
    if mode == 'current' then return Short(cur)
    elseif mode == 'percent' then return pct .. '%'
    elseif mode == 'curmax' then return Short(cur) .. ' | ' .. Short(max)
    elseif mode == 'curmaxpct' then return Short(cur) .. ' | ' .. Short(max) .. ' | ' .. pct .. '%'
    elseif mode == 'both' then return Short(cur) .. ' | ' .. pct .. '%' end
    return ''
end
-- Text auch bei "geheimen" Werten (Forever): rechnen ist dann nicht erlaubt, aber SetFormattedText
-- darf geheime Zahlen anzeigen, und UnitHealthPercent/UnitPowerPercent liefern den Prozentwert.
local function SetValueText(fs, mode, cur, max, pctFn)
    local pc, pm = Plain(cur), Plain(max)
    if pc and pm then fs:SetText(FormatText(mode, pc, pm)) return end
    if mode == 'none' then fs:SetText('') return end
    local pct
    if pctFn then
        local scale = CurveConstants and CurveConstants.ScaleTo100
        local ok, v = pcall(pctFn, scale)
        if ok then pct = v end
    end
    local ok = false
    if mode == 'current' then ok = pcall(fs.SetFormattedText, fs, '%d', cur)
    elseif mode == 'curmax' then ok = pcall(fs.SetFormattedText, fs, '%d | %d', cur, max)
    elseif mode == 'percent' and pct ~= nil then ok = pcall(fs.SetFormattedText, fs, '%.0f%%', pct)
    elseif mode == 'both' then
        ok = pct ~= nil and pcall(fs.SetFormattedText, fs, '%d | %.0f%%', cur, pct) or pcall(fs.SetFormattedText, fs, '%d', cur)
    elseif mode == 'curmaxpct' then
        ok = pct ~= nil and pcall(fs.SetFormattedText, fs, '%d | %d | %.0f%%', cur, max, pct) or pcall(fs.SetFormattedText, fs, '%d | %d', cur, max)
    end
    if not ok then fs:SetText('') end
end

local function PlaceText(b, pos)
    b.text:ClearAllPoints()
    if pos == 'LEFT' then b.text:SetPoint('LEFT', b, 'LEFT', 4, 0); b.text:SetJustifyH('LEFT')
    elseif pos == 'RIGHT' then b.text:SetPoint('RIGHT', b, 'RIGHT', -4, 0); b.text:SetJustifyH('RIGHT')
    else b.text:SetPoint('CENTER', b, 'CENTER', 0, 0); b.text:SetJustifyH('CENTER') end
end

--==========================================================================--
-- A-UI-STIL: Power-Form (Maske), Formrahmen und Smoke wie bei den A-UI-Einheitenfenstern
--==========================================================================--
local TEX_PATH = [[Interface\AddOns\ElvUI_A-UI\media\Textures\]]
local TEX = {
    Mask = TEX_PATH .. 'PowerMask.tga', MaskThin = TEX_PATH .. 'PowerMask_Thin.tga',
    Border = TEX_PATH .. 'PowerBorder.tga', BorderThin = TEX_PATH .. 'PowerBorder_Thin.tga',
    BorderNO = TEX_PATH .. 'PowerBorder_NoOutline.tga', BorderThinNO = TEX_PATH .. 'PowerBorder_Thin_NoOutline.tga',
    Smoke = TEX_PATH .. 'PowerSmoke.tga', SmokeOuter = TEX_PATH .. 'PowerSmokeOuter.tga',
    ComboMask = TEX_PATH .. 'ComboMask.tga', ComboBorder = TEX_PATH .. 'ComboBorder.tga',
    ComboMaskFirst = TEX_PATH .. 'ComboMask_First.tga', ComboBorderFirst = TEX_PATH .. 'ComboBorder_First.tga',
    ComboMaskLast = TEX_PATH .. 'ComboMask_Last.tga', ComboBorderLast = TEX_PATH .. 'ComboBorder_Last.tga',
    Glow = TEX_PATH .. 'PowerGlow.tga', GlowThin = TEX_PATH .. 'PowerGlow_Thin.tga',   -- weicher Schein entlang der Form
}
local function BorderColorFor(tex)
    local cfg = E.db.AUI.coloring and E.db.AUI.coloring.borders and E.db.AUI.coloring.borders.resourceBar
    if not (cfg and cfg.enable) then tex:SetVertexColor(1, 1, 1, 1) return end
    local mode = cfg.colorMode or 'CLASS'
    local r, g, b
    if mode == 'CLASS' or mode == 'CLASS_GRADIENT' then r, g, b = ClassC() else r, g, b = cfg.color1.r, cfg.color1.g, cfg.color1.b end
    if (mode == 'GRADIENT' or mode == 'CLASS_GRADIENT') and cfg.color3 then
        local r2, g2, b2 = cfg.color3.r, cfg.color3.g, cfg.color3.b
        if mode == 'CLASS_GRADIENT' then r2, g2, b2 = r * 0.4, g * 0.4, b * 0.4 end
        tex:SetVertexColor(1, 1, 1, 1)
        if Gradient(tex, math.min(1, r * 1.4), math.min(1, g * 1.4), math.min(1, b * 1.4), r2, g2, b2) then return end
    end
    tex:SetVertexColor(math.min(1, r * 1.6), math.min(1, g * 1.6), math.min(1, b * 1.6), 1)
end

-- Ein Element (Leiste oder Segment) in Power-Form bringen. fillTex = zu maskierende Fuellung.
local function ShapeAUI(owner, fillTex, h, enable, isSegment)
    local db = DB()
    if not owner.auiMask then
        owner.auiMask = owner:CreateMaskTexture()
        owner.auiMask:SetAllPoints(owner)
        owner.auiBg = owner:CreateTexture(nil, 'BACKGROUND', nil, -7)
        owner.auiBg:SetAllPoints(owner)
        owner.auiBg:AddMaskTexture(owner.auiMask)
        local bf = CreateFrame('Frame', nil, owner)
        bf:SetAllPoints(owner)
        bf.tex = bf:CreateTexture(nil, 'OVERLAY', nil, 7)
        bf.tex:SetAllPoints(bf)
        owner.auiBorder = bf
        -- Smoke innen (ueber der Fuellung) und aussen (Schein hinter der Leiste)
        owner.auiSmokeIn = owner:CreateTexture(nil, 'ARTWORK', nil, 7)
        owner.auiSmokeIn:SetAllPoints(owner)
        owner.auiSmokeIn:AddMaskTexture(owner.auiMask)
        owner.auiSmokeOut = CreateFrame('Frame', nil, owner)
        owner.auiSmokeOut.tex = owner.auiSmokeOut:CreateTexture(nil, 'BACKGROUND')
        owner.auiSmokeOut.tex:SetAllPoints()
    end
    local thin = h <= 16
    owner.auiMask:SetTexture(thin and TEX.MaskThin or TEX.Mask, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
    if not enable then
        owner.auiBg:Hide(); owner.auiBorder:Hide(); owner.auiSmokeIn:Hide(); owner.auiSmokeOut:Hide()
        if owner.auiMaskedFill then pcall(owner.auiMaskedFill.RemoveMaskTexture, owner.auiMaskedFill, owner.auiMask); owner.auiMaskedFill = nil end
        return
    end
    if fillTex and fillTex ~= owner.auiMaskedFill then
        if owner.auiMaskedFill then pcall(owner.auiMaskedFill.RemoveMaskTexture, owner.auiMaskedFill, owner.auiMask) end
        fillTex:AddMaskTexture(owner.auiMask)
        owner.auiMaskedFill = fillTex
    end
    owner.auiBg:SetColorTexture(0.05, 0.06, 0.08, math.max(0.3, db.bgAlpha))
    owner.auiBg:Show()
    local bt = thin and (db.borderOutline and TEX.BorderThin or TEX.BorderThinNO) or (db.borderOutline and TEX.Border or TEX.BorderNO)
    owner.auiBorder.tex:SetTexture(bt)
    BorderColorFor(owner.auiBorder.tex)
    owner.auiBorder:SetFrameLevel(owner:GetFrameLevel() + 6)
    owner.auiBorder:Show()
    -- Smoke
    local sr, sg, sb
    if db.smokeClass then sr, sg, sb = ClassC() else sr, sg, sb = db.smokeColor.r, db.smokeColor.g, db.smokeColor.b end
    if db.smoke and db.smokeInner and not isSegment then
        owner.auiSmokeIn:SetTexture(TEX.Smoke)
        owner.auiSmokeIn:SetVertexColor(sr, sg, sb)
        owner.auiSmokeIn:SetAlpha(db.smokeInnerAlpha)
        owner.auiSmokeIn:Show()
    else
        owner.auiSmokeIn:Hide()
    end
    -- Aussen: eigener weicher Schein, der der Power-Form folgt (innen leer, kein Durchscheinen)
    if db.smoke and db.smokeOuter and not isSegment then
        local w = owner:GetWidth() or 200
        local px, py = w * (64 / 896), h * (72 / 112)
        local so = owner.auiSmokeOut
        -- Zu Nachbarleisten hin den Schein abschneiden (sonst scheint er in deren Luecken)
        local top, bot = owner.auiCropTop and 0 or py, owner.auiCropBottom and 0 or py
        so:ClearAllPoints()
        so:SetPoint('TOPLEFT', owner, 'TOPLEFT', -px, top)
        so:SetPoint('BOTTOMRIGHT', owner, 'BOTTOMRIGHT', px, -bot)
        so:SetFrameLevel(math.max(0, owner:GetFrameLevel() - 1))
        so.tex:SetTexture(thin and TEX.GlowThin or TEX.Glow)
        so.tex:SetTexCoord(0, 1, owner.auiCropTop and (72 / 256) or 0, owner.auiCropBottom and (184 / 256) or 1)
        so.tex:SetVertexColor(sr, sg, sb)
        so.tex:SetAlpha(db.smokeOuterAlpha)
        so:Show()
    else
        owner.auiSmokeOut:Hide()
    end
end

-- Kombopunkte: ein gemeinsamer Schein fuer die ganze Reihe (ruhiger als einer je Segment)
local function RowGlow(b, h, enable)
    local db = DB()
    if not b.rowGlow then
        b.rowGlow = CreateFrame('Frame', nil, b)
        b.rowGlow.tex = b.rowGlow:CreateTexture(nil, 'BACKGROUND')
        b.rowGlow.tex:SetAllPoints()
    end
    local g = b.rowGlow
    -- Unterbau in den Luecken zwischen den Segmenten: deckt den Schein der Nachbarleiste ab
    if not b.rowBack then
        b.rowBack = CreateFrame('Frame', nil, b)
        b.rowBack:SetAllPoints(b)
        b.rowBack.tex = b.rowBack:CreateTexture(nil, 'BACKGROUND')
        b.rowBack.tex:SetAllPoints()
    end
    b.rowBack:Hide()                            -- (Unterbau nicht mehr noetig: Schein wird zu Nachbarn abgeschnitten)
    g:Hide()                                    -- kein eigener Schein fuer die Kombopunkte (wirkte unruhig)
    do return end
    if not (enable and db.smoke and db.smokeOuter) then g:Hide() return end
    local w = b:GetWidth() or 200
    local px, py = w * (64 / 896), h * (72 / 112)
    g:ClearAllPoints()
    g:SetPoint('TOPLEFT', b, 'TOPLEFT', -px, py)
    g:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', px, -py)
    g:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
    g.tex:SetTexture(h <= 16 and TEX.GlowThin or TEX.Glow)
    local sr, sg, sb
    if db.smokeClass then sr, sg, sb = ClassC() else sr, sg, sb = db.smokeColor.r, db.smokeColor.g, db.smokeColor.b end
    g.tex:SetVertexColor(sr, sg, sb)
    g.tex:SetAlpha(db.smokeOuterAlpha * 0.8)
    g:Show()
end

--==========================================================================--
-- LAYOUT
--==========================================================================--
local ORDERED = { 'health', 'power', 'combo' }
local function Visible(key)
    local db = DB()
    local cfg = db[key]
    if not cfg.enable then return false end
    if key == 'combo' then
        local _, _, relevant = ComboInfo()
        if cfg.onlyRelevant and not relevant then return false end
    end
    return true
end

local function Layout()
    if not holder then return end
    local db = DB()
    local list = {}
    for _, k in ipairs(ORDERED) do if Visible(k) then list[#list + 1] = k end end
    table.sort(list, function(a, b) return (db[a].order or 0) < (db[b].order or 0) end)
    local y, tex = 0, Texture()
    for _, k in ipairs(ORDERED) do if bars[k] then bars[k]:Hide() end end
    for idx, k in ipairs(list) do
        local cfg = db[k]
        local b = bars[k] or NewBar(k)
        b.sb.auiCropTop = idx > 1
        b.sb.auiCropBottom = idx < #list
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', holder, 'TOPLEFT', 0, -y)
        b:SetSize(db.width, cfg.height)
        if b.bd.SetBackdropColor then
            local c = (E.media and E.media.backdropfadecolor) or { 0.06, 0.06, 0.06 }
            b.bd:SetBackdropColor(c[1] or c.r or 0.06, c[2] or c.g or 0.06, c[3] or c.b or 0.06, db.bgAlpha)
        end
        SetFont(b.text, db.fontSize)
        PlaceText(b, cfg.textPos)
        do  -- Schriftfarbe
            local m, r, g, bb = cfg.textColorMode or 'WHITE'
            if m == 'CLASS' then r, g, bb = ClassC()
            elseif m == 'POWER' then r, g, bb = PowerC()
            elseif m == 'GOLD' then r, g, bb = 1, 0.82, 0
            elseif m == 'CUSTOM' then r, g, bb = cfg.textColor.r, cfg.textColor.g, cfg.textColor.b
            else r, g, bb = 1, 1, 1 end
            b.text:SetTextColor(r, g, bb)
        end
        local aui = db.style == 'aui'
        if k == 'combo' then
            b.sb:Hide(); b.bd:Hide()
        else
            b.sb:Show()
            b.bd:SetShown(not aui)
            b.sb:ClearAllPoints()
            if aui then b.sb:SetAllPoints(b) else b.sb:SetPoint('TOPLEFT', 1, -1); b.sb:SetPoint('BOTTOMRIGHT', -1, 1) end
            b.sb:SetStatusBarTexture(tex)
            ApplyFill(b.sb:GetStatusBarTexture(), cfg, k == 'power')
            ShapeAUI(b.sb, b.sb:GetStatusBarTexture(), cfg.height, aui)
            b.spark:SetSize(12, cfg.height * 2.2)
        end
        b:Show()
        y = y + cfg.height + db.spacing
    end
    holder:SetSize(db.width, math.max(1, y - db.spacing))
    if holder.auiGroupSmoke then holder.auiGroupSmoke:Hide() end
    if bars.combo then RowGlow(bars.combo, db.combo.height, db.style == 'aui' and Visible('combo')) end
    -- Rahmenfarbe
    if db.style ~= 'aui' and AUI.ApplyGradientBorder and E.db.AUI.coloring and E.db.AUI.coloring.borders then
        local cfg = E.db.AUI.coloring.borders.resourceBar
        if cfg then
            for _, k in ipairs(list) do
                local b = bars[k]
                if k == 'combo' then
                    for _, s in ipairs(b.segs) do if s:IsShown() then AUI.ApplyGradientBorder(s, cfg, true) end end
                else
                    AUI.ApplyGradientBorder(b.bd, cfg, true)
                end
            end
        end
    end
end

--==========================================================================--
-- WERTE
--==========================================================================--
local tick = { last = 0, prevEnergy = nil, fsr = 0, prevMana = nil }
local function SetBar(b, cur, max)
    pcall(b.sb.SetMinMaxValues, b.sb, 0, max or 1)
    pcall(b.sb.SetValue, b.sb, cur or 0)
end

local function UpdateHealth()
    local b = bars.health
    if not (b and b:IsShown()) then return end
    local cfg = DB().health
    local cur, max = UnitHealth('player'), UnitHealthMax('player')
    SetBar(b, cur, max)
    SetValueText(b.text, cfg.text, cur, max, UnitHealthPercent and function(scale) return UnitHealthPercent('player', true, scale) end)
end

local function UpdatePower()
    local b = bars.power
    if not (b and b:IsShown()) then return end
    local cfg = DB().power
    local cur, max = UnitPower('player'), UnitPowerMax('player')
    SetBar(b, cur, max)
    local pc, pm = Plain(cur), Plain(max)
    SetValueText(b.text, cfg.text, cur, max, UnitPowerPercent and function(scale) return UnitPowerPercent('player', nil, false, scale) end)
    if cfg.colorMode == 'POWER' then ApplyFill(b.sb:GetStatusBarTexture(), cfg, true) end
    -- Energie-Tick bzw. 5-Sekunden-Regel erkennen
    local _, token = UnitPowerType('player')
    if pc then
        if token == 'ENERGY' then
            if tick.prevEnergy and pc > tick.prevEnergy and pc - tick.prevEnergy <= 25 then tick.last = GetTime() end
            tick.prevEnergy = pc
        elseif token == 'MANA' then
            if tick.prevMana and pc < tick.prevMana then tick.fsr = GetTime() end
            tick.prevMana = pc
        end
    end
end

local function UpdateCombo()
    local b = bars.combo
    if not (b and b:IsShown()) then return end
    local db = DB()
    local cfg = db.combo
    local cur, max = ComboInfo()
    local gap = cfg.gap or 3
    local w = (db.width - gap * (max - 1)) / max
    for i = 1, math.max(max, #b.segs) do
        local s = Seg(b, i)
        if i <= max then
            s:ClearAllPoints()
            s:SetPoint('TOPLEFT', b, 'TOPLEFT', (i - 1) * (w + gap), 0)
            s:SetSize(w, cfg.height)
            -- A-UI: abgeschraegte Kaestchen (eigene Maske + Rahmen) wie die Kombopunkte im Spielerfenster
            local aui = db.style == 'aui'
            if not s.auiCombo then
                s.auiCombo = s:CreateMaskTexture()
                s.auiCombo:SetAllPoints(s)
                s.auiCombo:SetTexture(TEX.ComboMask, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
                s.auiBgTex = s:CreateTexture(nil, 'BACKGROUND', nil, -6)
                s.auiBgTex:SetAllPoints(s)
                s.auiBgTex:AddMaskTexture(s.auiCombo)
                s.auiBorderTex = s:CreateTexture(nil, 'OVERLAY', nil, 7)
                s.auiBorderTex:SetAllPoints(s)
                s.auiBorderTex:SetTexture(TEX.ComboBorder)
            end
            s.fill:ClearAllPoints()
            -- erstes Segment mit Spitze links, letztes mit Spitze rechts (folgt der Power-Form)
            local mk, bk = TEX.ComboMask, TEX.ComboBorder
            if i == 1 then mk, bk = TEX.ComboMaskFirst, TEX.ComboBorderFirst
            elseif i == max then mk, bk = TEX.ComboMaskLast, TEX.ComboBorderLast end
            if s.auiComboKind ~= mk then
                s.auiCombo:SetTexture(mk, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
                s.auiBorderTex:SetTexture(bk)
                s.auiComboKind = mk
            end
            if aui then
                if s.SetBackdropColor then s:SetBackdropColor(0, 0, 0, 0) end
                if s.SetBackdropBorderColor then s:SetBackdropBorderColor(0, 0, 0, 0) end
                s.fill:SetAllPoints(s)
                if not s.auiFillMasked then s.fill:AddMaskTexture(s.auiCombo); s.auiFillMasked = true end
                s.fill:SetTexture(db.texture ~= '' and Texture() or 'Interface\\Buttons\\WHITE8X8')
                s.auiBgTex:SetColorTexture(0.05, 0.06, 0.08, math.max(0.75, db.bgAlpha))
                s.auiBgTex:Show()
                local bc = E.db.AUI.coloring and E.db.AUI.coloring.borders and E.db.AUI.coloring.borders.resourceBar
                if bc and bc.enable then
                    local r, g, bb
                    if bc.colorMode == 'CLASS' or bc.colorMode == 'CLASS_GRADIENT' then r, g, bb = ClassC() else r, g, bb = bc.color1.r, bc.color1.g, bc.color1.b end
                    s.auiBorderTex:SetVertexColor(r, g, bb, 1)
                else
                    s.auiBorderTex:SetVertexColor(0.43, 0.45, 0.5, 1)
                end
                s.auiBorderTex:Show()
            else
                if s.auiFillMasked then pcall(s.fill.RemoveMaskTexture, s.fill, s.auiCombo); s.auiFillMasked = nil end
                s.auiBgTex:Hide(); s.auiBorderTex:Hide()
                if s.SetBackdropColor then s:SetBackdropColor(0.06, 0.06, 0.06, db.bgAlpha) end
                local c = E.media and E.media.bordercolor
                if s.SetBackdropBorderColor and c then s:SetBackdropBorderColor(c[1] or 0, c[2] or 0, c[3] or 0, 1) end
                s.fill:SetPoint('TOPLEFT', 1, -1); s.fill:SetPoint('BOTTOMRIGHT', -1, 1)
                s.fill:SetTexture(Texture())
            end
            if i <= cur then
                local er, eg, eb
                if cfg.colorMode == 'ELVUI' then er, eg, eb = ElvComboColor(i, max) end
                if er then
                    if s.fill.SetGradient and CreateColor then pcall(s.fill.SetGradient, s.fill, 'HORIZONTAL', CreateColor(er, eg, eb, 1), CreateColor(er, eg, eb, 1)) end
                    s.fill:SetVertexColor(er, eg, eb, 1)
                else
                    ApplyFill(s.fill, cfg, false)
                end
                -- volle Punkte: letzter Punkt in Farbe 2 bei Verlaufsmodus "CUSTOM" hervorheben
                if cur == max and cfg.colorMode == 'CUSTOM' then s.fill:SetVertexColor(cfg.color2.r, cfg.color2.g, cfg.color2.b, 1) end
                s.fill:Show()
            else
                s.fill:Hide()
            end
            s:Show()
        else
            s:Hide()
        end
    end
    b.text:SetText(cfg.text ~= 'none' and FormatText(cfg.text, cur, max) or '')

end

local function UpdateAll()
    if not holder then return end
    Layout()
    UpdateHealth(); UpdatePower(); UpdateCombo()
end
AUI.UpdateResourceBar = function() UpdateAll() end

--==========================================================================--
-- SICHTBARKEIT & ANIMATION
--==========================================================================--
-- Ressource "voll" (Wut/Runenmacht: leer)? In Forever sind die Werte teils geheim und lassen sich nicht
-- vergleichen - dann wird erkannt, ob sich die Ressource noch veraendert (siehe unten).
ResourceFull = function()
    local _, token = UnitPowerType('player')
    local emptyIsRest = token == 'RAGE' or token == 'RUNIC_POWER' or token == 'LUNAR_POWER' or token == 'INSANITY'
    local cur, max = Plain(UnitPower('player')), Plain(UnitPowerMax('player'))
    if cur and max then
        if emptyIsRest then return cur == 0 end
        return max > 0 and cur >= max
    end
    -- Rueckfall bei geheimen Werten: Energie/Mana regenerieren in Ticks, Wut baut ab - solange die
    -- Ressource nicht voll (bzw. leer) ist, aendert sie sich laufend. Tut sich eine Weile nichts,
    -- ist sie im Ruhezustand.
    local idle = GetTime() - lastPowerChange
    return idle > ((token == 'MANA') and 6.5 or 3.5)
end

-- Ziel-Deckkraft: immer 1 / nur im Kampf (sonst 0) / ausserhalb des Kampfes gedimmt
local function TargetAlpha()
    local db = DB()
    local combat = InCombatLockdown() or UnitAffectingCombat('player')
    if combat then return 1 end
    if db.visibility == 'combat' then return 0 end
    if db.visibility == 'combatFull' then return ResourceFull() and 0 or 1 end
    if db.visibility == 'fade' then return db.oocAlpha or 0.35 end
    return 1
end

local alpha = 1
local function OnUpdate(_, el)
    local db = DB()
    local target = TargetAlpha()
    if alpha ~= target then
        local step = el / 0.3
        alpha = alpha < target and math.min(target, alpha + step) or math.max(target, alpha - step)
        holder:SetAlpha(alpha)
    end
    -- Funken: Energie-Tick (2 s) bzw. 5-Sekunden-Regel
    local b = bars.power
    if b and b:IsShown() and db.power.tick then
        local _, token = UnitPowerType('player')
        local now = GetTime()
        local w = b.sb:GetWidth() or 0
        local cur, max = Plain(UnitPower('player')), Plain(UnitPowerMax('player'))
        if token == 'ENERGY' and tick.last > 0 and cur and max and cur < max then
            local p = ((now - tick.last) % 2) / 2
            b.spark:ClearAllPoints(); b.spark:SetPoint('CENTER', b.sb, 'LEFT', w * p, 0)
            b.spark:SetVertexColor(1, 1, 1, 0.9); b.spark:Show()
        elseif token == 'MANA' and now - tick.fsr < 5 then
            local p = (now - tick.fsr) / 5
            b.spark:ClearAllPoints(); b.spark:SetPoint('CENTER', b.sb, 'LEFT', w * p, 0)
            b.spark:SetVertexColor(0.6, 0.8, 1, 0.9); b.spark:Show()
        else
            b.spark:Hide()
        end
    elseif b then
        b.spark:Hide()
    end
end

--==========================================================================--
-- POSITION
--==========================================================================--
local function CooldownAnchor()
    return _G.AUI_Cooldowns_essentialHolder or _G.EssentialCooldownViewer
end
local function Position()
    if not holder then return end
    local db = DB()
    local mover = (type(holder.mover) == 'table' and holder.mover) or _G.AUI_ResourceBarMover
    holder:ClearAllPoints()
    local cd = db.attach == 'cooldowns' and CooldownAnchor()
    if cd then
        if db.attachSide == 'ABOVE' then holder:SetPoint('BOTTOM', cd, 'TOP', 0, db.attachOffset)
        else holder:SetPoint('TOP', cd, 'BOTTOM', 0, -db.attachOffset) end
    else
        if mover then holder:SetPoint('TOPLEFT', mover, 'TOPLEFT', 0, 0); mover:SetSize(holder:GetWidth(), holder:GetHeight())
        else holder:SetPoint('CENTER', E.UIParent, 'CENTER', 0, -220) end
    end
end

local function Build()
    if holder then return end
    local db = DB()
    holder = CreateFrame('Frame', 'AUI_ResourceBar', E.UIParent)
    holder:SetSize(db.width, 30)
    holder:SetPoint('CENTER', E.UIParent, 'CENTER', 0, -220)
    holder:SetFrameStrata('LOW')
    E:CreateMover(holder, 'AUI_ResourceBarMover', L['Class resource bar'], nil, nil, nil, 'ALL,SOLO,PARTY,RAID', function() return DB().attach ~= 'mover' end, 'AUI,resourceBar')
    holder:SetScript('OnUpdate', OnUpdate)
end

local function Refresh()
    local db = DB()
    if not db.enable then if holder then holder:Hide() end return end
    Build()
    holder:Show()
    UpdateAll()
    Position()
end
AUI.RefreshResourceBar = Refresh

--==========================================================================--
-- EREIGNISSE
--==========================================================================--
local ev = CreateFrame('Frame')
local pending = false
ev:SetScript('OnEvent', function(_, event, unit)
    if event == 'PLAYER_ENTERING_WORLD' then C_Timer.After(1, Refresh) return end
    if event == 'PLAYER_REGEN_ENABLED' or event == 'UNIT_DISPLAYPOWER' then lastPowerChange = GetTime() end
    if not (holder and DB().enable) then return end
    if unit and unit ~= 'player' and event ~= 'PLAYER_TARGET_CHANGED' then return end
    if event == 'UNIT_HEALTH' or event == 'UNIT_MAXHEALTH' then UpdateHealth()
    elseif event == 'UNIT_POWER_FREQUENT' or event == 'UNIT_MAXPOWER' then
        lastPowerChange = GetTime()
        UpdatePower(); UpdateCombo()
    elseif event == 'UNIT_POWER_UPDATE' or event == 'PLAYER_TARGET_CHANGED' then UpdateCombo()
    else
        if pending then return end
        pending = true
        C_Timer.After(0.1, function() pending = false; UpdateAll(); Position() end)
    end
end)
for _, e in ipairs({ 'PLAYER_ENTERING_WORLD', 'UNIT_HEALTH', 'UNIT_MAXHEALTH', 'UNIT_POWER_FREQUENT', 'UNIT_MAXPOWER',
                     'UNIT_POWER_UPDATE', 'UNIT_DISPLAYPOWER', 'UPDATE_SHAPESHIFT_FORM', 'PLAYER_TARGET_CHANGED',
                     'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED', 'PLAYER_SPECIALIZATION_CHANGED' }) do
    pcall(ev.RegisterEvent, ev, e)
end

--==========================================================================--
-- OPTIONEN
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    local function Off() return not DB().enable end
    local COLOR_MODES = function()
        return { POWER = L['Resource color'], CLASS = L['Class color'], CLASS_GRADIENT = L['Class gradient'], CUSTOM = L['Custom color'], GRADIENT = L['Gradient'] }
    end
    local TEXT_MODES = function()
        return { none = L['Hide text'], current = L['Current'], both = L['Current | %'], curmax = L['Current | max'], curmaxpct = L['Current | max | %'], percent = L['Percent'] }
    end
    local POS = function() return { LEFT = L['Left'], CENTER = L['Center'], RIGHT = L['Right'] } end
    local function Part(key, title, order, extra)
        local g = {
            order = order, type = 'group', name = title, guiInline = true, disabled = Off,
            get = function(info)
                local v = DB()[key][info[#info]]
                if type(v) == 'table' and v.r then return v.r, v.g, v.b end
                return v
            end,
            set = function(info, a, b, c)
                local cfg = DB()[key]
                if type(cfg[info[#info]]) == 'table' then cfg[info[#info]] = { r = a, g = b, b = c } else cfg[info[#info]] = a end
                Refresh()
            end,
            args = {
                enable = { order = 1, type = 'toggle', name = L['Show'] },
                order = { order = 2, type = 'range', name = L['Order'], desc = L['Smaller numbers are placed further up.'], min = 1, max = 3, step = 1 },
                height = { order = 3, type = 'range', name = L['Height'], min = 2, max = 40, step = 1 },
                colorMode = { order = 4, type = 'select', name = L['Color'],
                              values = function()
                                  local v = COLOR_MODES()
                                  if key == 'combo' then v.ELVUI = L['Like the unit frames'] end
                                  return v
                              end },
                color = { order = 5, type = 'color', name = L['Color 1'],
                          hidden = function() local m = DB()[key].colorMode; return m ~= 'CUSTOM' and m ~= 'GRADIENT' end },
                color2 = { order = 6, type = 'color', name = L['Color 2'],
                           hidden = function() local m = DB()[key].colorMode; return m ~= 'GRADIENT' and not (key == 'combo' and m == 'CUSTOM') end },
                text = { order = 7, type = 'select', name = L['Text'], values = TEXT_MODES,
                         sorting = { 'current', 'both', 'curmax', 'curmaxpct', 'percent', 'none' } },
                textPos = { order = 8, type = 'select', name = L['Text position'], values = POS,
                            disabled = function() return Off() or DB()[key].text == 'none' end },
                textColorMode = { order = 8.1, type = 'select', name = L['Font color'],
                                  values = function() return { WHITE = L['White'], GOLD = L['Gold'], CLASS = L['Class color'], POWER = L['Resource color'], CUSTOM = L['Custom color'] } end,
                                  disabled = function() return Off() or DB()[key].text == 'none' end },
                textColor = { order = 8.2, type = 'color', name = L['Custom font color'],
                              hidden = function() return DB()[key].textColorMode ~= 'CUSTOM' end },
            },
        }
        for k, v in pairs(extra or {}) do g.args[k] = v end
        return g
    end
    root.args.resourceBar = {
        order = 68, type = 'group', name = L['Class resource bar'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; Refresh() end,
        args = {
            info = { order = 0, type = 'description', name = L['RESOURCEBAR_INFO'] .. '\n' },
            enable = { order = 1, type = 'toggle', name = L['Enable'] },
            mover = { order = 2, type = 'execute', name = L['Toggle movers'], func = function() E:ToggleMoveMode() end },
            styleGroup = {
                order = 5, type = 'group', name = L['Style'], guiInline = true, disabled = Off,
                get = function(info)
                    local v = DB()[info[#info]]
                    if type(v) == 'table' and v.r then return v.r, v.g, v.b end
                    return v
                end,
                set = function(info, a, b, c)
                    local db = DB()
                    if type(db[info[#info]]) == 'table' then db[info[#info]] = { r = a, g = b, b = c } else db[info[#info]] = a end
                    Refresh()
                end,
                args = {
                    style = { order = 1, type = 'select', name = L['Style'],
                              values = function() return { aui = 'A-UI', elvui = 'ElvUI' } end },
                    borderOutline = { order = 2, type = 'toggle', name = L['Border with outline'],
                                      disabled = function() return Off() or DB().style ~= 'aui' end },
                    smoke = { order = 3, type = 'toggle', name = L['Smoke'],
                              disabled = function() return Off() or DB().style ~= 'aui' end },
                    smokeInner = { order = 4, type = 'toggle', name = L['Inner smoke'],
                                   disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke end },
                    smokeOuter = { order = 5, type = 'toggle', name = L['Outer smoke'],
                                   disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke end },
                    smokeClass = { order = 6, type = 'toggle', name = L['Smoke in class color'],
                                   disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke end },
                    smokeColor = { order = 7, type = 'color', name = L['Smoke color'],
                                   disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke or DB().smokeClass end },
                    smokeInnerAlpha = { order = 8, type = 'range', name = L['Inner smoke opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                        disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke end },
                    smokeOuterAlpha = { order = 9, type = 'range', name = L['Outer smoke opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                        disabled = function() return Off() or DB().style ~= 'aui' or not DB().smoke end },
                },
            },
            general = {
                order = 10, type = 'group', name = L['General'], guiInline = true, disabled = Off,
                args = {
                    attach = { order = 1, type = 'select', name = L['Position'],
                               values = function() return { mover = L['Own mover'], cooldowns = L['At the Cooldown Manager'] } end },
                    attachSide = { order = 2, type = 'select', name = L['Side'],
                                   values = function() return { ABOVE = L['Above'], BELOW = L['Below'] } end,
                                   disabled = function() return Off() or DB().attach ~= 'cooldowns' end },
                    attachOffset = { order = 3, type = 'range', name = L['Distance'], min = 0, max = 40, step = 1,
                                     disabled = function() return Off() or DB().attach ~= 'cooldowns' end },
                    width = { order = 4, type = 'range', name = L['Width'], min = 60, max = 600, step = 1 },
                    spacing = { order = 5, type = 'range', name = L['Spacing'], min = 0, max = 20, step = 1 },
                    texture = { order = 6, type = 'select', dialogControl = 'LSM30_Statusbar', name = L['Texture'],
                                values = function()
                                    local t = { [''] = L['ElvUI texture'] }
                                    if LSM then for k, v in pairs(LSM:HashTable('statusbar')) do t[k] = v end end
                                    return t
                                end },
                    bgAlpha = { order = 7, type = 'range', name = L['Background opacity'], min = 0, max = 1, step = 0.01, isPercent = true },
                    fontSize = { order = 8, type = 'range', name = L['Font size'], min = 6, max = 24, step = 1 },
                },
            },
            visibilityGroup = {
                order = 20, type = 'group', name = L['Visibility'], guiInline = true, disabled = Off,
                args = {
                    visibility = { order = 1, type = 'select', name = L['Show'],
                                   values = function() return { always = L['Always'], combat = L['Only in combat'], fade = L['Out of combat with reduced opacity'],
                                                                combatFull = L['In combat, hide only when the resource is full'] } end,
                                   sorting = { 'always', 'combat', 'fade', 'combatFull' }, width = 'double' },
                    oocAlpha = { order = 2, type = 'range', name = L['Opacity out of combat'], min = 0, max = 1, step = 0.05, isPercent = true,
                                 disabled = function() return Off() or DB().visibility ~= 'fade' end },
                    fullInfo = { order = 3, type = 'description', name = L['RESOURCEBAR_HIDEFULL_DESC'],
                                 hidden = function() return DB().visibility ~= 'combatFull' end },
                },
            },
            health = Part('health', L['Health'], 30),
            power = Part('power', L['Primary resource'], 31, {
                tick = { order = 9, type = 'toggle', name = L['Energy tick / 5-second rule'], desc = L['RESOURCEBAR_TICK_DESC'], width = 'full' },
            }),
            combo = Part('combo', L['Combo points / class resource'], 32, {
                gap = { order = 9, type = 'range', name = L['Segment gap'], min = 0, max = 12, step = 1 },
                onlyRelevant = { order = 10, type = 'toggle', name = L['Only when relevant (e.g. cat form)'], width = 'full' },
            }),
        },
    }
    -- gemischte get/set fuer die Unterbereiche (Werte liegen direkt in DB())
    for _, k in ipairs({ 'general', 'visibilityGroup' }) do
        root.args.resourceBar.args[k].get = function(info) return DB()[info[#info]] end
        root.args.resourceBar.args[k].set = function(info, v) DB()[info[#info]] = v; Refresh() end
    end
    if AUI.GetBorderInlineGroup and E.db.AUI.coloring and E.db.AUI.coloring.borders then
        local grp = AUI.GetBorderInlineGroup('resourceBar', L['Border color'], 40, function() Refresh() end, true)
        grp.disabled = Off
        root.args.resourceBar.args.borderColor = grp
    end
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiResourceBarHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiResourceBarHooked = true
    end
end

-- Diagnose: /auires zeigt, was die Leiste vom Spiel bekommt
SLASH_AUIRES1 = '/auires'
SlashCmdList.AUIRES = function()
    local cur, max = UnitPower('player'), UnitPowerMax('player')
    local sec = issecretvalue and (issecretvalue(cur) or issecretvalue(max))
    local b = bars.power
    print('|cff00ffd2A-UI|r Ressourcenleiste: Wert ' .. (sec and 'GEHEIM' or tostring(cur) .. '/' .. tostring(max))
        .. ', Textmodus ' .. tostring(DB().power.text)
        .. ', Text "' .. tostring(b and b.text and (Plain(b.text:GetText()) or '?')) .. '"'
        .. ', sichtbar ' .. tostring(b and b.text and b.text:IsVisible()))
end
