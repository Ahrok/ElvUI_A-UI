--==========================================================================--
-- ElvUI_A-UI - UnitFrames Custom Shapes & Smoke Border (v11.46 - Castbar: Farbe/Text auch bei Oeffnen/Aufheben)
-- Kompatibel mit: Retail (11.x), TBC Anniversary (2.5.x), Classic Era (1.15.x)
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local UF = E:GetModule('UnitFrames')

local CustomShapes = E:NewModule('AUI_CustomShapes', 'AceHook-3.0', 'AceEvent-3.0')

local TEX_PATH = [[Interface\AddOns\ElvUI_A-UI\media\Textures\]]

local TEXTURES = {
    HealthNotchedMask   = TEX_PATH .. 'HealthMask_Notched.tga',
    HealthNotchedBorder = TEX_PATH .. 'HealthBorder_Notched.tga',
    HealthFlatMask      = TEX_PATH .. 'HealthMask_Flat.tga',
    HealthFlatBorder    = TEX_PATH .. 'HealthBorder_Flat.tga',
    RaidMask            = TEX_PATH .. 'HealthMask_Raid.tga',
    RaidBorder          = TEX_PATH .. 'HealthBorder_Raid.tga',
    PowerMask           = TEX_PATH .. 'PowerMask.tga',
    PowerBorder         = TEX_PATH .. 'PowerBorder.tga',
    ClassMask           = TEX_PATH .. 'ClassSegmentMask.tga',
    ClassBorder         = TEX_PATH .. 'ClassSegmentBorder.tga',
    HealthFlatSmoke     = TEX_PATH .. 'HealthSmoke_Flat.tga',
    -- Rahmen-Erweiterung fuer Elite/Rar/Boss (rechts bzw. gespiegelt links)
    RoleTank            = TEX_PATH .. 'Role_Tank.tga',
    RoleHealer          = TEX_PATH .. 'Role_Healer.tga',
    RoleDPS             = TEX_PATH .. 'Role_DPS.tga',
    RoleLeader          = TEX_PATH .. 'Role_Leader.tga',
    RoleAssist          = TEX_PATH .. 'Role_Assist.tga',
    CombatIcon          = TEX_PATH .. 'CombatIcon.tga',
    ClassCapBorder      = TEX_PATH .. 'ClassCap_Border.tga',
    ClassCapFill        = TEX_PATH .. 'ClassCap_Fill.tga',
    ClassCapBorderL     = TEX_PATH .. 'ClassCap_Border_L.tga',
    ClassCapFillL       = TEX_PATH .. 'ClassCap_Fill_L.tga',
    HealthNotchedSmoke  = TEX_PATH .. 'HealthSmoke_Notched.tga',
    PowerSmoke          = TEX_PATH .. 'PowerSmoke.tga',
    -- Schmale Leisten (Castbar, duenne Power): eigenes Seitenverhaeltnis, damit der Rahmen
    -- bei ~9 px Hoehe nicht durch die starke Verkleinerung verschwimmt
    PowerMaskThin           = TEX_PATH .. 'PowerMask_Thin.tga',
    PowerBorderThin         = TEX_PATH .. 'PowerBorder_Thin.tga',
    -- Hintergrund und Deckellinie fuer die Kerbe (gleiche Leinwand wie HealthMask_Notched)
    NotchPocketFill         = TEX_PATH .. 'NotchPocket_Fill.tga',
    NotchPocketLine         = TEX_PATH .. 'NotchPocket_Line.tga',
    -- Schein/Rauch ueber vollen ClassBar-Segmenten, drei Varianten im Wechsel.
    -- Segment liegt unten mittig (64x32 auf 128x256): 6,5 Hoehen Platz fuer die Faeden nach oben.
    ClassSegmentGlow1       = TEX_PATH .. 'ClassSegmentGlow1.tga',
    ClassSegmentGlow2       = TEX_PATH .. 'ClassSegmentGlow2.tga',
    ClassSegmentGlow3       = TEX_PATH .. 'ClassSegmentGlow3.tga',
    ClassSegmentHalo        = TEX_PATH .. 'ClassSegmentHalo.tga',   -- nur der Schein direkt um das Segment
    -- Zauber-Icon der Castbar (abgeschraegtes Quadrat)
    IconMask                = TEX_PATH .. 'IconMask.tga',
    IconBorder              = TEX_PATH .. 'IconBorder.tga',
    -- Rauch rund um den Rahmen (groessere Leinwand, ragt ueber die Bar hinaus)
    HealthFlatSmokeOuter    = TEX_PATH .. 'HealthSmokeOuter_Flat.tga',
    HealthNotchedSmokeOuter = TEX_PATH .. 'HealthSmokeOuter_Notched.tga',
    PowerSmokeOuter         = TEX_PATH .. 'PowerSmokeOuter.tga',
    -- Senkrechte Leisten (z.B. Zusaetzliche Kraft): um 90 Grad gedrehte Power-Form
    PowerMaskVertical         = TEX_PATH .. 'PowerMask_Vertical.tga',
    PowerBorderVertical       = TEX_PATH .. 'PowerBorder_Vertical.tga',
    PowerMaskThinVertical     = TEX_PATH .. 'PowerMask_Thin_Vertical.tga',
    PowerBorderThinVertical   = TEX_PATH .. 'PowerBorder_Thin_Vertical.tga',
    PowerSmokeVertical        = TEX_PATH .. 'PowerSmoke_Vertical.tga',
    PowerSmokeOuterVertical   = TEX_PATH .. 'PowerSmokeOuter_Vertical.tga',
    -- Invertierte Masken (aussen sichtbar, innen transparent) fuer den Aggro-Ring
    HealthFlatMaskInv    = TEX_PATH .. 'HealthMask_Flat_Inv.tga',
    HealthNotchedMaskInv = TEX_PATH .. 'HealthMask_Notched_Inv.tga',
    PowerMaskInv         = TEX_PATH .. 'PowerMask_Inv.tga',
    RaidMaskInv          = TEX_PATH .. 'HealthMask_Raid_Inv.tga',
}

-- Aeusserer Rauch je Innen-Smoke: Textur + Ueberstand relativ zur Bargroesse.
-- Die Form liegt in der Rauch-Textur 1,75-fach skaliert mittig: Health 896x224 auf 1024x512,
-- Power 896x112 auf 1024x256.
local OUTER_SMOKE = {
    [TEXTURES.HealthFlatSmoke]    = { tex = TEXTURES.HealthFlatSmokeOuter,    x = 64 / 896, y = 144 / 224 },
    [TEXTURES.HealthNotchedSmoke] = { tex = TEXTURES.HealthNotchedSmokeOuter, x = 64 / 896, y = 144 / 224 },
    [TEXTURES.PowerSmoke]         = { tex = TEXTURES.PowerSmokeOuter,         x = 64 / 896, y = 72 / 112 },
    [TEXTURES.PowerSmokeVertical] = { tex = TEXTURES.PowerSmokeOuterVertical, x = 72 / 112, y = 64 / 896 },
}

local INV_MASK = {
    [TEXTURES.HealthFlatMask]    = TEXTURES.HealthFlatMaskInv,
    [TEXTURES.HealthNotchedMask] = TEXTURES.HealthNotchedMaskInv,
    [TEXTURES.PowerMask]         = TEXTURES.PowerMaskInv,
    [TEXTURES.RaidMask]          = TEXTURES.RaidMaskInv,
}

--==========================================================================--
-- EINSTELLUNGEN
-- Alle Werte werden im ElvUI-Profil gespeichert (E.db.AUI.unitframes) und ueber
-- /ec -> A-UI -> Unitframes eingestellt. Die Tabellen hier sind nur der Laufzeit-Cache,
-- SyncConfig() fuellt sie aus dem Profil.
--==========================================================================--
-- Smoke-Standard pro Einheit (Texturen sind weiss, die Farbe kommt von hier)
local function SmokeDefaults(on)
    return {
        enable          = on,                                           -- innen (auf der Leiste)
        alpha           = 1,
        color           = { r = 15 / 255, g = 20 / 255, b = 28 / 255 },
        classColor      = false,
        outer           = on,                                           -- aussen (um den Rahmen)
        outerAlpha      = 1,
        outerColor      = { r = 0.55, g = 0.60, b = 0.65 },
        outerClassColor = false,
        -- Farbverlauf zu einer zweiten Farbe (innen / aussen)
        gradient        = false, gradientMode = 'DARK', gradientDir = 'VERTICAL', color2 = { r = 0.6, g = 0.1, b = 0.1 },
        outerGradient   = false, outerGradientMode = 'DARK', outerGradientDir = 'VERTICAL', outerColor2 = { r = 0.6, g = 0.1, b = 0.1 },
    }
end

P.AUI = P.AUI or {}
P.AUI.unitframes = {
    enable  = true,
    notched = true,
    pocket  = {                  -- Hintergrund in der Kerbe hinter der ClassBar
        enable = true,
        alpha  = 0.9,
        color  = { r = 0.05, g = 0.06, b = 0.08 },
        line   = true,           -- Kerbe oben mit einer Rahmenlinie schliessen
        smoke      = true,       -- Smoke im Slot
        smokeAlpha = 0.6,
        smokeColor = { r = 0.40, g = 0.45, b = 0.52 },
    },
    smokeAnim = {                -- Animation des aeusseren Smoke um die Frames
        mode  = 'static',        -- static = fixiert, drift = ressourcensparend, flip = smokey (16 Bilder)
        speed = 1,
    },
    roleIcons = {                -- eigene Rollen-, Leiter- und Assistenten-Symbole
        enable = true,
        leader = true,
        combat = true,           -- Kampf-Symbol im A-UI-Stil
        combatPulse = true,      -- sanftes Pulsieren
        combatSize = 0,          -- Groesse des Kampf-Symbols in Pixeln (0 = ElvUI-Einstellung)
    },
    classification = {           -- Abzeichen fuer Elite, Rar, Rar-Elite und Boss (Ziel/Fokus)
        enable  = true,
        focus   = true,
        style   = 'cap',         -- cap = Rahmen-Erweiterung, badge = Abzeichen, both = beides
        side    = 'RIGHT',       -- Seite der Rahmen-Erweiterung
        smokeAlpha = 0.75,
        capScale = 0.82,         -- Groesse der Rahmen-Erweiterung (um die Spitze skaliert)
        pvp      = true,         -- PvP-markierte Spieler (feindlich) anzeigen
        pvpFriendly = true,      -- auch freundliche PvP-markierte Spieler
        pvpFaction  = true,      -- Farbe nach Fraktion (Horde rot, Allianz blau) statt einheitlich
        pvpSelf     = true,      -- eigene PvP-Markierung am Spieler-Frame
        playerSide  = 'LEFT',    -- Seite der Erweiterung am Spieler-Frame
        hideElvPvP  = true,      -- ElvUIs PvP-Symbol am Spieler ausblenden, solange die Erweiterung zeigt
        point   = 'TOPRIGHT',    -- TOPLEFT, TOP, TOPRIGHT
        x       = -18,
        y       = 6,
        width   = 72,
        height  = 14,
        fontSize = 10,
    },
    restIcon = {                 -- animiertes "zZZ" statt ElvUIs Ruhe-Symbol
        enable     = true,
        size       = 16,
        classColor = true,
        color      = { r = 1, g = 0.82, b = 0 },
    },
    thirdPowerBg = {             -- Hintergrund in Form fuer die Zusaetzliche Kraft
        enable = true,
        alpha  = 0.85,
        color  = { r = 0.05, g = 0.06, b = 0.08 },
        matchTexture = true,     -- Fuellungstextur der Power-Leiste uebernehmen
        capMode = true,          -- Spieler: als ">"-Kappe rechts am Frame (fuellt sich von unten)
        capScale = 0.82,
    },
    classGlow = {                -- Schein und Rauch ueber vollen ClassBar-Segmenten
        enable      = true,
        halo        = true,      -- Schein direkt um das Segment
        smoke       = true,      -- aufsteigender Rauch
        alpha       = 1,
        useBarColor = true,      -- Farbe der Klassenressource uebernehmen
        color       = { r = 1, g = 0.8, b = 0.25 },
    },
    power = {
        widthPct = 57,   -- Breite der abgesetzten Power-Leiste in % der Health-Leiste
        yOffset  = 6,    -- vertikaler Versatz zur Health-Leiste
    },
    thinHeight = 16,     -- Leisten bis zu dieser Hoehe (px) nutzen die schmale Form
    highlight = {
        enable   = true,
        alpha    = 0.2,
        useElvUI = true,
        color    = { r = 1, g = 1, b = 1 },
    },
    threat = {
        enable = true,   -- Aggro als Ring ausserhalb der Form (statt ElvUIs eckigem Glow)
        size   = 3,      -- Breite des Rings in Bildschirmpixeln (inkl. ~1 px unter der schwarzen Kontur)
        test   = false,  -- Ring dauerhaft anzeigen (zum Pruefen)
        scope  = 'player', -- 'player' = nur eigener Spieler-Frame, 'all' = alle Frames
    },
    castbar = {
        enable           = true,
        smoke            = true,
        outerSmoke       = false,   -- Rauch um den Rahmen (bei schmalen Castbars wirkt er wie ein Strich)
        iconShape        = true,    -- Zauber-Icon abgeschraegt mit passendem Rahmen
        hideIconBackdrop = false,   -- nur ohne iconShape: eckigen Rahmen ausblenden
        fillMode         = 'CLASS', -- Fuellfarbe: 'ELVUI', 'CLASS', 'CLASS_GRADIENT', 'CUSTOM', 'GRADIENT'
        fillColor        = { r = 0.09, g = 0.52, b = 0.84 },
        fillColor2       = { r = 0.45, g = 0.80, b = 1.00 },
        fillStrength     = 0.5,     -- Klassen-Verlauf: wie dunkel der Anfang ist
        ownTexture       = false,   -- eigene Textur fuer Fuellung und Hintergrund
        texture          = 'ElvUI Norm',
    },
    -- Pro Einheit: skin = Formen anwenden, style = large/compact/raid,
    -- power (nur Gruppen-Einheiten) = style/all/none/healer
    units = {
        player             = { skin = true, style = 'large',   smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        target             = { skin = true, style = 'large',   smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        focus              = { skin = true, style = 'large',   smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        targettarget       = { skin = true, style = 'compact', smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        targettargettarget = { skin = true, style = 'compact', smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        pet                = { skin = true, style = 'compact', smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        party              = { skin = true, style = 'large',   power = 'style', smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        raid1              = { skin = true, style = 'raid',    power = 'style', smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        raid2              = { skin = true, style = 'raid',    power = 'style', smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        raid3              = { skin = true, style = 'raid',    power = 'style', smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        raidpet            = { skin = true, style = 'raid',    smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        tank               = { skin = true, style = 'raid',    power = 'style', smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        assist             = { skin = true, style = 'raid',    power = 'style', smoke = SmokeDefaults(false), powerSmoke = SmokeDefaults(false) },
        arena              = { skin = true, style = 'large',   power = 'style', smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
        boss               = { skin = true, style = 'large',   smoke = SmokeDefaults(true), powerSmoke = SmokeDefaults(true) },
    },
    raidBorder = {
        mode             = 'texture',   -- 'texture' oder 'lines'
        colorMode        = 'elvui',     -- 'elvui' oder 'custom'
        color            = { r = 0.55, g = 0.59, b = 0.65 },
        thickness        = 1,
        outlineThickness = 0,
        outlineColor     = { r = 0, g = 0, b = 0, a = 0.6 },
    },
}

-- Laufzeit-Cache (wird von SyncConfig ueberschrieben)
local NOTCH     = { enable = true, pocket = true, pocketAlpha = 0.9, pocketColor = { 0.05, 0.06, 0.08 }, pocketLine = true,
                    pocketSmoke = true, pocketSmokeAlpha = 0.6, pocketSmokeColor = { 0.40, 0.45, 0.52 } }
local SMOKEANIM = { mode = 'static', speed = 1 }
local ROLEICON  = { enable = true, leader = true, combat = true, combatPulse = true, combatSize = 0 }
local CLASSIF   = { enable = true, focus = true, style = 'cap', side = 'RIGHT', smokeAlpha = 0.75, capScale = 0.82, pvp = true, pvpFriendly = true, pvpFaction = true, pvpSelf = true, playerSide = 'LEFT', hideElvPvP = true, point = 'TOPRIGHT', x = -18, y = 6, width = 72, height = 14, fontSize = 10 }
local RESTICON  = { enable = true, size = 16, classColor = true, color = { 1, 0.82, 0 } }
local THIRDBG   = { enable = true, alpha = 0.85, color = { 0.05, 0.06, 0.08 }, matchTexture = true, capMode = true, capScale = 0.82 }
local GLOW      = { enable = true, halo = true, smoke = true, alpha = 1, useBarColor = true, color = { 1, 0.8, 0.25 } }
local POWER     = { widthPct = 0.57, yOffset = 6, thinHeight = 16 }
local HIGHLIGHT = { enable = true, alpha = 0.2, color = { 1, 1, 1 }, useElvUI = true }
local CASTBAR   = { enable = true, smoke = true, outerSmoke = false, iconShape = true, hideIconBackdrop = false, ownTexture = false, texture = 'ElvUI Norm', fillMode = 'CLASS', fillColor = { 0.09, 0.52, 0.84 }, fillColor2 = { 0.45, 0.8, 1 }, fillStrength = 0.5 }
local THREAT    = { enable = true, size = 3, test = false, scope = 'player' }
local RAID_BORDER = {
    mode             = 'texture',
    color            = 'elvui',
    thickness        = 1,
    outlineColor     = { 0, 0, 0, 0.6 },
    outlineThickness = 0,
}

-- Stile: welche Form die Health-Leiste bekommt und ob die Power standardmaessig abgesetzt angezeigt wird
local STYLES = {
    large   = { usePowerShape = false, detachedPower = true,  isRaid = false },
    compact = { usePowerShape = true,  detachedPower = false, isRaid = false },
    raid    = { usePowerShape = false, detachedPower = false, isRaid = true  },
}

-- Aeltere ElvUI-Namen auf die Profil-Schluessel abbilden
local UNIT_DB_KEY = { raid = 'raid1', raid40 = 'raid3' }

local UNIT_CFG = {}   -- [unitKey] = { skin, style, power }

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

local function GetDB()
    if not E.db then return P.AUI.unitframes end
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.unitframes = E.db.AUI.unitframes or {}
    local db = E.db.AUI.unitframes

    -- Einmalige Uebernahme der frueheren globalen Smoke-Einstellungen in jede Einheit
    if type(db.smoke) == 'table' and not db.smokeMigrated then
        local g = db.smoke
        local function col(c) return c and { r = c.r, g = c.g, b = c.b } or nil end
        db.units = db.units or {}
        for key, def in pairs(P.AUI.unitframes.units) do
            db.units[key] = db.units[key] or {}
            if not db.units[key].smoke then
                local allowed = (g.enable ~= false) and (def.style ~= 'raid' or g.raid == true)
                db.units[key].smoke = {
                    enable = allowed, alpha = g.alpha, color = col(g.color), classColor = g.classColor,
                    outer = allowed and g.outer ~= false, outerAlpha = g.outerAlpha,
                    outerColor = col(g.outerColor), outerClassColor = g.outerClassColor,
                }
            end
        end
        db.smokeMigrated = true
    end

    -- Power-Smoke war frueher an den Health-Smoke gekoppelt: beim ersten Mal dessen Werte uebernehmen
    if type(db.units) == 'table' then
        for _, u in pairs(db.units) do
            if type(u) == 'table' and type(u.smoke) == 'table' and u.powerSmoke == nil then
                local function copy(t)
                    if type(t) ~= 'table' then return t end
                    local c = {}
                    for k, v in pairs(t) do c[k] = copy(v) end
                    return c
                end
                u.powerSmoke = copy(u.smoke)
            end
        end
    end

    MergeDefaults(db, P.AUI.unitframes)
    return db
end

local function ResolveColor(c, useClass)
    if useClass then
        local cc = (E.ClassColor and E:ClassColor(E.myclass, true))
            or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[select(2, UnitClass('player'))])
        if cc then return { cc.r, cc.g, cc.b } end
    end
    c = c or {}
    return { c.r or 1, c.g or 1, c.b or 1 }
end

local function SyncConfig()
    local db = GetDB()

    NOTCH.enable = db.notched and true or false
    NOTCH.pocket      = db.pocket.enable and true or false
    NOTCH.pocketAlpha = db.pocket.alpha or 0.9
    NOTCH.pocketColor = { db.pocket.color.r or 0, db.pocket.color.g or 0, db.pocket.color.b or 0 }
    NOTCH.pocketLine  = db.pocket.line and true or false
    NOTCH.pocketSmoke      = db.pocket.smoke and true or false
    NOTCH.pocketSmokeAlpha = db.pocket.smokeAlpha or 0.6
    NOTCH.pocketSmokeColor = { db.pocket.smokeColor.r or 0.4, db.pocket.smokeColor.g or 0.45, db.pocket.smokeColor.b or 0.52 }

    -- einmalig: freundliche PvP-Spieler standardmaessig mit anzeigen (frueher aus)
    if not db.classification.auiPvPFriendlyV2 then
        db.classification.pvpFriendly = true
        db.classification.auiPvPFriendlyV2 = true
    end
    for k, v in pairs(db.classification) do CLASSIF[k] = v end
    SMOKEANIM.mode  = db.smokeAnim.mode or 'static'
    SMOKEANIM.speed = db.smokeAnim.speed or 1
    ROLEICON.enable = db.roleIcons.enable and true or false
    ROLEICON.leader = db.roleIcons.leader and true or false
    ROLEICON.combat = db.roleIcons.combat ~= false
    ROLEICON.combatPulse = db.roleIcons.combatPulse ~= false
    ROLEICON.combatSize = tonumber(db.roleIcons.combatSize) or 0

    RESTICON.enable     = db.restIcon.enable and true or false
    RESTICON.size       = db.restIcon.size or 16
    RESTICON.classColor = db.restIcon.classColor and true or false
    RESTICON.color      = { db.restIcon.color.r or 1, db.restIcon.color.g or 0.82, db.restIcon.color.b or 0 }

    THIRDBG.enable = db.thirdPowerBg.enable and true or false
    THIRDBG.alpha  = db.thirdPowerBg.alpha or 0.85
    THIRDBG.matchTexture = db.thirdPowerBg.matchTexture ~= false
    THIRDBG.capMode = db.thirdPowerBg.capMode ~= false
    THIRDBG.capScale = db.thirdPowerBg.capScale or 0.82
    THIRDBG.color  = { db.thirdPowerBg.color.r or 0, db.thirdPowerBg.color.g or 0, db.thirdPowerBg.color.b or 0 }

    GLOW.enable      = db.classGlow.enable and true or false
    GLOW.halo        = db.classGlow.halo ~= false
    GLOW.smoke       = db.classGlow.smoke ~= false
    GLOW.alpha       = db.classGlow.alpha or 1
    GLOW.useBarColor = db.classGlow.useBarColor and true or false
    GLOW.color       = { db.classGlow.color.r or 1, db.classGlow.color.g or 0.8, db.classGlow.color.b or 0.25 }

    POWER.widthPct = (db.power.widthPct or 57) / 100
    POWER.yOffset  = db.power.yOffset or 6
    POWER.thinHeight = db.thinHeight or 16

    local hc = db.highlight.color
    HIGHLIGHT.enable   = db.highlight.enable and true or false
    HIGHLIGHT.alpha    = db.highlight.alpha or 0.2
    HIGHLIGHT.useElvUI = db.highlight.useElvUI and true or false
    HIGHLIGHT.color    = { hc.r or 1, hc.g or 1, hc.b or 1 }

    THREAT.enable = db.threat.enable and true or false
    THREAT.size   = db.threat.size or 3
    THREAT.test   = db.threat.test and true or false
    THREAT.scope  = (db.threat.scope == 'all') and 'all' or 'player'

    CASTBAR.enable           = db.castbar.enable and true or false
    CASTBAR.smoke            = db.castbar.smoke and true or false
    CASTBAR.hideIconBackdrop = db.castbar.hideIconBackdrop and true or false
    CASTBAR.iconShape        = db.castbar.iconShape and true or false
    CASTBAR.outerSmoke       = db.castbar.outerSmoke and true or false
    CASTBAR.ownTexture       = db.castbar.ownTexture and true or false
    CASTBAR.fillMode         = db.castbar.fillMode or 'CLASS'
    do local c = db.castbar.fillColor or {}; CASTBAR.fillColor = { c.r or 0.09, c.g or 0.52, c.b or 0.84 } end
    do local c = db.castbar.fillColor2 or {}; CASTBAR.fillColor2 = { c.r or 0.45, c.g or 0.8, c.b or 1 } end
    CASTBAR.fillStrength = db.castbar.fillStrength or 0.5
    CASTBAR.texture          = db.castbar.texture or 'ElvUI Norm'

    wipe(UNIT_CFG)
    for key, u in pairs(db.units) do
        local function ResolveSmoke(sm)
            sm = sm or {}
            return {
                enable     = sm.enable and true or false,
                alpha      = sm.alpha or 1,
                color      = ResolveColor(sm.color, sm.classColor),
                outer      = sm.outer and true or false,
                outerAlpha = sm.outerAlpha or 1,
                outerColor = ResolveColor(sm.outerColor, sm.outerClassColor),
                grad       = sm.gradient and { mode = sm.gradientMode or 'DARK', dir = sm.gradientDir or 'VERTICAL',
                                               color = ResolveColor(sm.color2) } or nil,
                outerGrad  = sm.outerGradient and { mode = sm.outerGradientMode or 'DARK', dir = sm.outerGradientDir or 'VERTICAL',
                                                    color = ResolveColor(sm.outerColor2) } or nil,
            }
        end
        UNIT_CFG[key] = {
            skin       = u.skin and true or false,
            style      = STYLES[u.style] and u.style or 'large',
            power      = u.power or 'style',
            smoke      = ResolveSmoke(u.smoke),        -- Health-Leiste
            powerSmoke = ResolveSmoke(u.powerSmoke),   -- Power-Leiste und Castbar
        }
    end

    local rb = db.raidBorder
    RAID_BORDER.mode = (rb.mode == 'lines') and 'lines' or 'texture'
    if rb.colorMode == 'custom' then
        RAID_BORDER.color = { rb.color.r or 1, rb.color.g or 1, rb.color.b or 1, 1 }
    else
        RAID_BORDER.color = 'elvui'
    end
    RAID_BORDER.thickness        = rb.thickness or 1
    RAID_BORDER.outlineThickness = rb.outlineThickness or 0
    local oc = rb.outlineColor
    RAID_BORDER.outlineColor = { oc.r or 0, oc.g or 0, oc.b or 0, oc.a or 0.6 }
end

-- Eckpunkte der Raid-Form als Anteil der Bargroesse (exakt aus HealthMask_Raid.tga, 512x64)
local RAID_SHAPE = {
    { 16 / 512,  4 / 64 },   -- oben links
    { 496 / 512, 4 / 64 },   -- oben rechts
    { 508 / 512, 32 / 64 },  -- Spitze rechts
    { 496 / 512, 60 / 64 },  -- unten rechts
    { 16 / 512,  60 / 64 },  -- unten links
    { 4 / 512,   32 / 64 },  -- Spitze links
}

-- Die neuen Border-Texturen liegen 1:1 auf derselben Leinwand wie die Masken -> kein Padding.
-- (Werte > 0 nur noetig, wenn ein Border ueber die Maske hinausragt.)
local BORDER_PAD = {
    Health = { x = 0, y = 0 },
    Raid   = { x = 0, y = 0 },
    Power  = { x = 0, y = 0 },
    Class  = { x = 0, y = 0 },
}

-- Bekannte ElvUI-Einheitentypen (fuer die Erkennung). Die Form kommt aus den Einstellungen.
local UNIT_SHAPES = {
    player = true, target = true, focus = true, party = true,
    targettarget = true, targettargettarget = true, pet = true,
    raid = true, raid1 = true, raid2 = true, raid3 = true, raid40 = true,
    raidpet = true, tank = true, assist = true, arena = true, boss = true,
}

-- Form-Konfiguration fuer einen Einheitentyp; nil = nicht skinnen
local function GetShapeCfg(unitType)
    if not unitType then return nil end
    local u = UNIT_CFG[UNIT_DB_KEY[unitType] or unitType]
    if not u or not u.skin then return nil end
    return STYLES[u.style] or STYLES.large, u
end


-- Einheit eines Unitframes. ElvUI 16 belegt frame.unit nicht immer; das Secure-Attribut
-- 'unit' ist bei allen oUF-Frames gesetzt. Bei Einzel-Frames ist der ElvUI-Typ selbst die Einheit.
local SINGLE_UNITS = { player = true, target = true, focus = true, pet = true, targettarget = true, targettargettarget = true }

local function GetFrameUnit(frame)
    if not frame then return nil end
    local unit = frame.unit or frame.__unit or frame.realUnit
    if not unit and frame.GetAttribute then
        unit = frame:GetAttribute('unit')
    end
    if not unit and frame.unitframeType and SINGLE_UNITS[frame.unitframeType] then
        unit = frame.unitframeType
    end
    return unit
end

local function GetUnitType(frame)
    if not frame then return nil end

    local ufType = frame.unitframeType
    if ufType and UNIT_SHAPES[ufType] then
        return ufType
    end

    local parent = frame:GetParent()
    if parent then
        if parent.unitframeType and UNIT_SHAPES[parent.unitframeType] then
            return parent.unitframeType
        end
        if parent.groupName and UNIT_SHAPES[parent.groupName] then
            return parent.groupName
        end
        local grandParent = parent:GetParent()
        if grandParent then
            if grandParent.unitframeType and UNIT_SHAPES[grandParent.unitframeType] then
                return grandParent.unitframeType
            end
            if grandParent.groupName and UNIT_SHAPES[grandParent.groupName] then
                return grandParent.groupName
            end
        end
    end

    local name = frame.frameName or (frame.GetName and frame:GetName())
    if name then
        if name:find('Arena') then return 'arena' end
        if name:find('Boss') then return 'boss' end
        if name:find('TargetTargetTarget') then return 'targettargettarget' end
        if name:find('TargetTarget') then return 'targettarget' end
        if name:find('Player') then return 'player' end
        if name:find('Target') then return 'target' end
        if name:find('Focus') then return 'focus' end
        if name:find('Pet') and not name:find('Raid') then return 'pet' end
        if name:find('Party') then return 'party' end
        if name:find('Raid1') then return 'raid1' end
        if name:find('Raid2') then return 'raid2' end
        if name:find('Raid3') then return 'raid3' end
        if name:find('Raid40') then return 'raid40' end
        if name:find('RaidPet') then return 'raidpet' end
        if name:find('Raid') then return 'raid' end
        if name:find('Tank') then return 'tank' end
        if name:find('Assist') then return 'assist' end
    end

    local u = GetFrameUnit(frame)
    if u then
        if u:match('^party%d+$') then return 'party' end
        if u:match('^raidpet%d+$') then return 'raidpet' end
        if u:match('^raid%d+$') then return 'raid1' end
        if u:match('^arena%d+$') then return 'arena' end
        if u:match('^boss%d+$') then return 'boss' end
        if UNIT_SHAPES[u] then return u end
    end

    return ufType
end

local function GetLiveFrameMetrics(frame, unitType)
    local db = frame and frame.db
    if not db and unitType and E.db and E.db.unitframe and E.db.unitframe.units then
        db = E.db.unitframe.units[unitType]
    end

    local w = (db and db.width) or (frame and frame:GetWidth()) or 220
    local h = (db and db.height) or (frame and frame:GetHeight()) or 40
    local pH = (db and db.power and db.power.height) or 14

    return w, h, pH, (GetShapeCfg(unitType))
end

local CLASSBAR_ELEMENTS = { 'ClassPower', 'Runes', 'Stagger', 'AdditionalPower', 'HolyPower', 'ComboPoints' }

local function GetClassBarElement(frame)
    if not frame then return nil end
    if frame.ClassBar and frame[frame.ClassBar] then
        return frame[frame.ClassBar]
    end
    for _, key in ipairs(CLASSBAR_ELEMENTS) do
        local el = frame[key]
        if el and el.IsShown and el:IsShown() then return el end
    end
    return frame.ClassPower or frame.Runes
end

local function BindMaskToTexture(tex, mask)
    if not tex or not mask then return end
    if tex.appliedCustomMask and tex.appliedCustomMask ~= mask and tex.RemoveMaskTexture then
        pcall(tex.RemoveMaskTexture, tex, tex.appliedCustomMask)
        tex.appliedCustomMask = nil
    end
    if tex.appliedCustomMask ~= mask and tex.AddMaskTexture then
        pcall(tex.AddMaskTexture, tex, mask)
        tex.appliedCustomMask = mask
    end
end

-- Maske hart neu setzen, auch wenn sie laut Merker schon gebunden ist
-- (der Client verliert Masken, wenn ElvUI die Textur einer StatusBar neu setzt)
local function ForceBindMask(tex, mask)
    if not tex or not mask or not tex.AddMaskTexture then return end
    if tex.RemoveMaskTexture then pcall(tex.RemoveMaskTexture, tex, mask) end
    pcall(tex.AddMaskTexture, tex, mask)
    tex.appliedCustomMask = mask
end

local function UnbindMaskFromTexture(tex)
    if not tex or not tex.appliedCustomMask then return end
    if tex.RemoveMaskTexture then
        pcall(tex.RemoveMaskTexture, tex, tex.appliedCustomMask)
    end
    tex.appliedCustomMask = nil
end

-- Maske im Frame "owner", die exakt ueber "anchor" liegt (Maske und Textur muessen im selben Frame sein)
local function GetMaskOn(owner, anchor, path)
    if not owner or not anchor or not path or not owner.CreateMaskTexture then return nil end
    owner.auiMasks = owner.auiMasks or {}
    local m = owner.auiMasks[path]
    if not m then
        m = owner:CreateMaskTexture()
        m:SetTexture(path, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
        owner.auiMasks[path] = m
    end
    m:ClearAllPoints()
    m:SetAllPoints(anchor)
    return m
end

-- Eckige Deko-Frames (Backdrops, Schatten, Threat-Glows) dauerhaft ausblenden.
-- owner.auiSkinned == false (Einheit nicht geskinnt) laesst sie wieder zu.
local function SuppressFrame(f, owner)
    if not f or type(f) ~= 'table' or not f.Hide then return end
    f.auiSuppressOwner = owner
    f:SetAlpha(0)
    f:Hide()
    if f.auiSuppressed then return end
    f.auiSuppressed = true

    local function active(self)
        local o = self.auiSuppressOwner
        return not (o and o.auiSkinned == false)
    end
    hooksecurefunc(f, 'Show', function(self) if active(self) then self:Hide() end end)
    if f.SetShown then
        hooksecurefunc(f, 'SetShown', function(self, shown) if shown and active(self) then self:Hide() end end)
    end
    hooksecurefunc(f, 'SetAlpha', function(self, alpha)
        if alpha and alpha > 0 and active(self) and not self.auiAlphaLock then
            self.auiAlphaLock = true
            self:SetAlpha(0)
            self.auiAlphaLock = nil
        end
    end)
end

-- Rechteckige Schatten von ElvUI und Plugins (WindTools: windShadowBackdrop) ausblenden
local function KillShadows(obj, owner)
    if not obj or type(obj) ~= 'table' then return end
    SuppressFrame(obj.windShadowBackdrop, owner)
    SuppressFrame(obj.shadow, owner)
end

-- Backdrop eines ElvUI-Template-Frames dauerhaft entfernen (der Frame selbst bleibt sichtbar).
-- ElvUI setzt Templates bei Medien-/Profil-Updates neu, deshalb wird SetBackdrop nachgehakt.
local function ClearBackdrop(f, owner)
    if not f or type(f) ~= 'table' then return end
    f.auiClearOwner = owner
    local function active(self)
        local o = self.auiClearOwner
        return not (o and o.auiSkinned == false)
    end
    if f.SetBackdrop then
        f.auiClearLock = true
        f:SetBackdrop(nil)
        f.auiClearLock = nil
        if not f.auiClearHooked then
            hooksecurefunc(f, 'SetBackdrop', function(self, bd)
                if bd and active(self) and not self.auiClearLock then
                    self.auiClearLock = true
                    self:SetBackdrop(nil)
                    self.auiClearLock = nil
                end
            end)
            f.auiClearHooked = true
        end
    end
    -- Pixel-Rahmen (ElvUI Thin-Border-Modus) und Schatten
    SuppressFrame(f.iborder, owner)
    SuppressFrame(f.oborder, owner)
    SuppressFrame(f.shadow, owner)
    SuppressFrame(f.backdrop, owner)
end

local function LayoutOuterSmoke(bar)
    local of, info = bar.auiOuterSmoke, bar.auiOuterInfo
    if not of or not info then return end
    local w, h = bar:GetSize()
    if not w or not h or w <= 0 or h <= 0 then return end
    local px, py = w * info.x, h * info.y
    of:ClearAllPoints()
    of:SetPoint('TOPLEFT', bar, 'TOPLEFT', -px, py)
    of:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', px, -py)
end

-- Rauch rund um den Rahmen: eigener Frame HINTER der Bar, ragt ueber sie hinaus.
-- Innen ist die Textur bereits ausgeschnitten, die Fuellung bleibt also unberuehrt.
-- =====================================================================
-- SMOKE-FARBE: einfarbig oder Verlauf zu einer zweiten Farbe
--   Modus der zweiten Farbe: CUSTOM (eigene), CLASS (eigene Klasse), UNIT (Klasse der Einheit,
--   bei NPCs Reaktionsfarbe), DARK (dunklere Variante der ersten Farbe)
--   Senkrecht: erste Farbe unten, zweite oben (zu den Rauchspitzen hin)
-- =====================================================================
local function SecondColor(grad, c1, unit)
    local m = grad.mode
    if m == 'CUSTOM' then return grad.color end
    if m == 'CLASS' then
        local cc = E.ClassColor and E:ClassColor(E.myclass, true)
        if cc then return { cc.r, cc.g, cc.b } end
    elseif m == 'UNIT' and unit and UnitExists(unit) then
        if UnitIsPlayer(unit) then
            local _, cls = UnitClass(unit)
            local cc = cls and E.ClassColor and E:ClassColor(cls, true)
            if cc then return { cc.r, cc.g, cc.b } end
        else
            local r = UnitReaction(unit, 'player')
            local fc = r and FACTION_BAR_COLORS and FACTION_BAR_COLORS[r]
            if fc then return { fc.r, fc.g, fc.b } end
        end
    end
    return { c1[1] * 0.35, c1[2] * 0.35, c1[3] * 0.35 }
end

local function PaintSmoke(tex, c1, grad, unit)
    if not tex then return end
    -- nur bei Aenderung neu setzen (haeufige Aufrufe sonst teuer: neue Farb-Objekte, Speichermuell)
    local c2 = grad and SecondColor(grad, c1, unit)
    local key = string.format("%.3f%.3f%.3f", c1[1], c1[2], c1[3])
    if c2 then key = key .. string.format("|%.3f%.3f%.3f|%s", c2[1], c2[2], c2[3], grad.dir or "V") end
    if tex.auiPaintKey == key then return end
    tex.auiPaintKey = key
    if not grad then
        if tex.SetGradient and tex.auiGradient then
            -- Verlauf zuruecksetzen: einfarbig
            if CreateColor then tex:SetGradient('VERTICAL', CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
            else tex:SetGradient('VERTICAL', 1, 1, 1, 1, 1, 1) end
            tex.auiGradient = nil
        end
        tex:SetVertexColor(c1[1], c1[2], c1[3])
        return
    end
    tex:SetVertexColor(1, 1, 1)
    local ok = false
    if tex.SetGradient then
        if CreateColor then
            ok = pcall(tex.SetGradient, tex, grad.dir or 'VERTICAL', CreateColor(c1[1], c1[2], c1[3], 1), CreateColor(c2[1], c2[2], c2[3], 1))
        end
        if not ok then
            ok = pcall(tex.SetGradient, tex, grad.dir or 'VERTICAL', c1[1], c1[2], c1[3], c2[1], c2[2], c2[3])
        end
    end
    if ok then tex.auiGradient = true else tex:SetVertexColor(c1[1], c1[2], c1[3]) end
end

local function BarUnit(bar)
    local owner = bar and bar.__owner
    return owner and (owner.unit or (owner.GetAttribute and owner:GetAttribute('unit'))) or nil
end

-- Farben neu anwenden (z. B. nach Zielwechsel fuer den Modus "Klasse der Einheit")
local function RecolorSmoke(bar)
    if not bar then return end
    local unit = BarUnit(bar)
    local sf, of = bar.auiSmokeFrame, bar.auiOuterSmoke
    if sf and sf.auiCfg and sf:IsShown() then PaintSmoke(sf.tex, sf.auiCfg.color, sf.auiCfg.grad, unit) end
    if of and of.auiCfg and of:IsShown() then
        PaintSmoke(of.tex, of.auiCfg.outerColor, of.auiCfg.outerGrad, unit)
        if of.tex2 then PaintSmoke(of.tex2, of.auiCfg.outerColor, of.auiCfg.outerGrad, unit) end
    end
end

-- =====================================================================
-- SMOKE-ANIMATION (aeusserer Smoke)
--   static: unbewegt
--   drift : zwei Ebenen wandern sanft und blenden gegeneinander (WoW-Animationsgruppen, kaum Last)
--   flip  : Bildfolge mit 16 Bildern (4x4), alle Frames teilen sich einen Taktgeber
-- =====================================================================
local FLIP_COLS, FLIP_ROWS, FLIP_FRAMES = 4, 4, 16
local FLIP_FPS = 2                 -- Grundtempo "Smokey": 2 Bilder/Sek. = eine Runde in 8 Sekunden
local flipFrames = {}              -- [Smoke-Frame] = true (Smokey)
local flipDriver

local function FlipPath(path) return path and path:gsub('%.tga$', '_Flip.tga') end

local function SetFlipFrame(tex, index)
    index = index % FLIP_FRAMES
    local c = index % FLIP_COLS
    local r = math.floor(index / FLIP_COLS) % FLIP_ROWS
    local l, t = c / FLIP_COLS, r / FLIP_ROWS
    tex:SetTexCoord(l, l + 1 / FLIP_COLS, t, t + 1 / FLIP_ROWS)
end

-- Ein Taktgeber fuer alle Frames. Zwischen zwei Bildern wird stufenlos ueberblendet,
-- dadurch bleibt es auch bei langsamem Tempo fluessig.
local function EnsureFlipDriver()
    if flipDriver then return end
    flipDriver = CreateFrame('Frame')
    local pos = 0
    flipDriver:SetScript('OnUpdate', function(_, el)
        pos = (pos + el * FLIP_FPS * (SMOKEANIM.speed or 1)) % FLIP_FRAMES
        local i = math.floor(pos)
        local f = pos - i
        for of in pairs(flipFrames) do
            if of:IsVisible() then
                local base = i + (of.auiFlipOffset or 0)
                local a = of.auiAlpha or 1
                if of.auiFlipIndex ~= base then
                    SetFlipFrame(of.tex, base)
                    SetFlipFrame(of.tex2, base + 1)
                    of.auiFlipIndex = base
                end
                -- Wurzel-Kurve: in der Mitte beide Ebenen kraeftiger, kein "Ausduennen" beim Wechsel
                of.tex:SetAlpha(a * math.sqrt(1 - f))
                of.tex2:SetAlpha(a * math.sqrt(f))
            end
        end
    end)
end

local function EnsureSecondLayer(of)
    if not of.tex2 then
        of.tex2 = of:CreateTexture(nil, 'BACKGROUND', nil, 1)
        of.tex2:SetAllPoints(of)
    end
    return of.tex2
end

local function StopFade(of)
    if of.auiFadeA then of.auiFadeA:Stop() end
    if of.auiFadeB then of.auiFadeB:Stop() end
end

-- Animation fuer einen aeusseren Smoke-Rahmen einrichten
local function SetupSmokeAnim(of, info, alpha)
    local mode = SMOKEANIM.mode or 'static'
    local speed = math.max(0.1, SMOKEANIM.speed or 1)
    -- Nichts geaendert und Animation laeuft: nicht neu starten (sonst springt sie bei jedem Aufruf)
    local key = mode .. "|" .. speed .. "|" .. alpha .. "|" .. tostring(info.tex)
    if of.auiAnimKey == key then
        if mode ~= 'drift' or (of.auiFadeA and of.auiFadeA:IsPlaying()) then return end
    end
    of.auiAnimKey = key
    of.auiAlpha = alpha

    -- Fixiert
    if mode ~= 'drift' and mode ~= 'flip' then
        flipFrames[of] = nil
        StopFade(of)
        if of.tex2 then of.tex2:Hide() end
        of.tex:SetTexture(info.tex)
        of.tex:SetTexCoord(0, 1, 0, 1)
        of.tex:SetAlpha(alpha)
        return
    end

    local flip = FlipPath(info.tex)
    local t2 = EnsureSecondLayer(of)
    of.tex:SetTexture(flip)
    t2:SetTexture(flip)
    t2:Show()
    of.auiFlipIndex = nil

    -- Smokey: fortlaufende Bildfolge mit stufenlosem Ueberblenden
    if mode == 'flip' then
        StopFade(of)
        of.auiFlipOffset = of.auiFlipOffset or math.random(0, FLIP_FRAMES - 1)
        flipFrames[of] = true
        EnsureFlipDriver()
        return
    end
    flipFrames[of] = nil

    -- Ressourcensparend: zwei Ebenen blenden gegenlaeufig (eine ein, die andere aus).
    -- Getauscht wird nur die Ebene, die gerade bei 0 % steht - dadurch ohne Spruenge.
    of.auiFrameA = of.auiFrameA or math.random(0, FLIP_FRAMES - 1)
    of.auiFrameB = of.auiFrameB or (of.auiFrameA + 6)
    SetFlipFrame(of.tex, of.auiFrameA)
    SetFlipFrame(t2, of.auiFrameB)
    of.tex:SetAlpha(alpha)
    t2:SetAlpha(0)

    local dur = 6 / speed
    -- Kurven: Ebene 1 haelt sich lange und faellt spaet ("IN"), Ebene 2 steigt frueh ("OUT").
    -- Rueckwaerts gespielt kehrt sich das passend um - die Gesamtdichte bleibt so nahezu gleich.
    local function MakeFade(tex, smoothing)
        local ag = tex:CreateAnimationGroup()
        ag:SetLooping('BOUNCE')
        local fade = ag:CreateAnimation('Alpha')
        fade:SetSmoothing(smoothing)
        ag.fade = fade
        return ag
    end
    if not of.auiFadeA then
        of.auiFadeA = MakeFade(of.tex, 'IN')
        of.auiFadeB = MakeFade(t2, 'OUT')
        of.auiFadeB:SetScript('OnLoop', function(_, state)
            if state == 'REVERSE' then
                -- Ebene 2 voll, Ebene 1 bei 0 %: Ebene 1 bekommt ein neues Bild
                of.auiFrameA = of.auiFrameB + math.random(4, 8)
                SetFlipFrame(of.tex, of.auiFrameA)
            else
                -- Ebene 1 voll, Ebene 2 bei 0 %: Ebene 2 bekommt ein neues Bild
                of.auiFrameB = of.auiFrameA + math.random(4, 8)
                SetFlipFrame(of.tex2, of.auiFrameB)
            end
        end)
    end
    of.auiFadeA.fade:SetFromAlpha(alpha); of.auiFadeA.fade:SetToAlpha(0); of.auiFadeA.fade:SetDuration(dur)
    of.auiFadeB.fade:SetFromAlpha(0);     of.auiFadeB.fade:SetToAlpha(alpha); of.auiFadeB.fade:SetDuration(dur)
    -- beide gleichzeitig starten, damit sie gegenlaeufig bleiben
    of.auiFadeA:Stop(); of.auiFadeB:Stop()
    of.auiFadeA:Play(); of.auiFadeB:Play()
end

local function ApplyOuterSmoke(bar, smokePath, cfg)
    local info = smokePath and cfg and cfg.outer and OUTER_SMOKE[bar.auiOuterKey or smokePath]
    if not info then
        if bar.auiOuterSmoke then bar.auiOuterSmoke:Hide() end
        return
    end

    local parent = bar.auiBorderParent or bar:GetParent() or bar
    local of = bar.auiOuterSmoke
    if not of then
        of = CreateFrame('Frame', nil, parent)
        local tex = of:CreateTexture(nil, 'BACKGROUND')
        tex:SetAllPoints(of)
        of.tex = tex
        bar.auiOuterSmoke = of
        bar:HookScript('OnSizeChanged', function(self) LayoutOuterSmoke(self) end)
    end
    if of:GetParent() ~= parent then of:SetParent(parent) end
    of:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
    of.auiCfg = cfg
    bar.auiOuterInfo = info
    LayoutOuterSmoke(bar)
    of:Show()
    SetupSmokeAnim(of, info, cfg.outerAlpha or 1)
    -- Farbe/Verlauf auf beide Ebenen (zweite Ebene der Animation)
    PaintSmoke(of.tex, cfg.outerColor, cfg.outerGrad, BarUnit(bar))
    if of.tex2 then PaintSmoke(of.tex2, cfg.outerColor, cfg.outerGrad, BarUnit(bar)) end
end

local function ApplySmoke(bar, maskPath, smokePath, cfg)
    ApplyOuterSmoke(bar, smokePath, cfg)
    if not smokePath or not cfg or not cfg.enable then
        if bar.auiSmokeFrame then bar.auiSmokeFrame:Hide() end
        return
    end

    local sf = bar.auiSmokeFrame
    if not sf then
        sf = CreateFrame('Frame', nil, bar)
        sf:SetAllPoints(bar)
        local tex = sf:CreateTexture(nil, 'ARTWORK', nil, 0)
        tex:SetAllPoints(sf)
        tex:SetBlendMode('BLEND')
        sf.tex = tex
        bar.auiSmokeFrame = sf
    end
    -- ueber Fuellung und Prediction-Bars, unter dem Rahmen (+8) und den Texten
    sf:SetFrameLevel(bar:GetFrameLevel() + 3)
    sf.tex:SetTexture(smokePath)
    sf.tex:SetAlpha(cfg.alpha or 1)
    sf.auiCfg = cfg
    PaintSmoke(sf.tex, cfg.color, cfg.grad, BarUnit(bar))

    local m = GetMaskOn(sf, bar, maskPath)
    if m then BindMaskToTexture(sf.tex, m) end
    sf:Show()
end

local function GetHighlightColor()
    local c = HIGHLIGHT.color
    if HIGHLIGHT.useElvUI then
        local colors = E.db and E.db.unitframe and E.db.unitframe.colors
        local mg = colors and colors.frameGlow and colors.frameGlow.mouseoverGlow
        local mc = mg and mg.color
        if mc and mc.r then
            return mc.r, mc.g, mc.b, HIGHLIGHT.alpha
        end
    end
    return c[1], c[2], c[3], HIGHLIGHT.alpha
end

local function EnsureMouseHighlight(frame)
    local health = frame and frame.Health
    if not HIGHLIGHT.enable or not health or not health.customMaskPath then return end

    local hf = health.auiHighlightFrame
    if not hf then
        hf = CreateFrame('Frame', nil, health)
        hf:SetAllPoints(health)
        local t = hf:CreateTexture(nil, 'ARTWORK')
        t:SetAllPoints(hf)
        hf.tex = t
        hf:Hide()
        health.auiHighlightFrame = hf
    end
    -- ueber Fuellung und Smoke (+3), unter dem Rahmen (+8)
    hf:SetFrameLevel(health:GetFrameLevel() + 4)
    hf.tex:SetColorTexture(GetHighlightColor())
    hf.tex:SetBlendMode('ADD')

    local m = GetMaskOn(hf, health, health.customMaskPath)
    if m then BindMaskToTexture(hf.tex, m) end

    if not frame.auiHighlightHooked then
        frame:HookScript('OnEnter', function(self)
            local h = self.Health and self.Health.auiHighlightFrame
            if h and HIGHLIGHT.enable then h:Show() end
        end)
        frame:HookScript('OnLeave', function(self)
            local h = self.Health and self.Health.auiHighlightFrame
            if h then h:Hide() end
        end)
        frame.auiHighlightHooked = true
    end

    hf:SetShown((frame.IsMouseOver and frame:IsMouseOver()) and true or false)
end

local function GetPixelSize()
    return (E.mult and E.mult > 0) and E.mult or 1
end

-- Groesse eines echten Bildschirmpixels im Koordinatensystem dieses Frames
local function GetPixelSizeFor(frame)
    local _, physH = GetPhysicalScreenSize()
    local scale = frame and frame:GetEffectiveScale()
    if physH and physH > 0 and scale and scale > 0 then
        return 768 / (physH * scale)
    end
    return GetPixelSize()
end

local function EnsureRaidLines(bf)
    if bf.auiLines then return end
    bf.auiLines = { outline = {}, inner = {} }
    for i = 1, #RAID_SHAPE do
        local o = bf:CreateLine(nil, 'OVERLAY', nil, 6)
        local l = bf:CreateLine(nil, 'OVERLAY', nil, 7)
        bf.auiLines.outline[i] = o
        bf.auiLines.inner[i] = l
    end
end

local function SetRaidLinesShown(bf, shown)
    if not bf.auiLines then return end
    local showOutline = shown and (RAID_BORDER.outlineThickness or 0) > 0
    for i = 1, #RAID_SHAPE do
        bf.auiLines.outline[i]:SetShown(showOutline)
        bf.auiLines.inner[i]:SetShown(shown)
    end
end

local function LayoutRaidLines(bar)
    local bf = bar.customBorderFrame
    if not bf or not bf.auiLines then return end
    local w, h = bar:GetSize()
    if not w or not h or w <= 0 or h <= 0 then return end

    local px = GetPixelSizeFor(bf)
    local t = math.max(1, math.floor((RAID_BORDER.thickness or 1) + 0.5))
    local o = math.max(0, math.floor((RAID_BORDER.outlineThickness or 0) + 0.5))

    -- Auf das echte Pixelraster einrasten: ungerade Dicke -> Pixelmitte, gerade -> Pixelkante.
    -- Sonst liegt eine 1px-Linie zwischen zwei Pixelreihen und wird verschmiert/"rau".
    local left, top = bf:GetLeft(), bf:GetTop()
    left, top = left or 0, top or 0
    local half = (t % 2 == 1) and 0.5 or 0
    local function snap(origin, rel)
        local abs = origin + rel
        return (math.floor(abs / px + (half == 0 and 0.5 or 0)) + half) * px - origin
    end

    local c, oc = RAID_BORDER.color, RAID_BORDER.outlineColor
    if c == 'elvui' or type(c) ~= 'table' then
        local bc = E.media and E.media.bordercolor
        c = { (bc and bc[1]) or 0, (bc and bc[2]) or 0, (bc and bc[3]) or 0, 1 }
    end
    local n = #RAID_SHAPE
    for i = 1, n do
        local a = RAID_SHAPE[i]
        local b = RAID_SHAPE[(i % n) + 1]
        local ax, ay = snap(left, a[1] * w), snap(top, -a[2] * h)
        local bx, by = snap(left, b[1] * w), snap(top, -b[2] * h)

        local l = bf.auiLines.inner[i]
        l:SetColorTexture(c[1], c[2], c[3], c[4])
        l:SetThickness(t * px)
        l:SetStartPoint('TOPLEFT', bf, ax, ay)
        l:SetEndPoint('TOPLEFT', bf, bx, by)
        if l.SetSnapToPixelGrid then l:SetSnapToPixelGrid(false) end
        if l.SetTexelSnappingBias then l:SetTexelSnappingBias(0) end

        local ol = bf.auiLines.outline[i]
        if o > 0 then
            ol:SetColorTexture(oc[1], oc[2], oc[3], oc[4])
            ol:SetThickness((t + 2 * o) * px)
            ol:SetStartPoint('TOPLEFT', bf, ax, ay)
            ol:SetEndPoint('TOPLEFT', bf, bx, by)
            if ol.SetSnapToPixelGrid then ol:SetSnapToPixelGrid(false) end
            if ol.SetTexelSnappingBias then ol:SetTexelSnappingBias(0) end
        end
    end
end

local function UpdateBorderFramePoints(bar)
    if not bar or not bar.customBorderFrame or not bar.customPadInfo then return end
    local bf = bar.customBorderFrame

    -- Raid: Anker direkt an der Bar, keine Groesse noetig (Bar kann beim ersten Aufruf noch 0x0 sein)
    if bar.customIsRaid then
        bf:ClearAllPoints()
        bf:SetPoint('TOPLEFT', bar, 'TOPLEFT', 0, 0)
        bf:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', 0, 0)
        LayoutRaidLines(bar)
        return
    end

    local w, h = bar:GetSize()
    if not w or not h or w <= 0 or h <= 0 then return end

    local padX = w * bar.customPadInfo.x
    local padY = h * bar.customPadInfo.y
    bf:ClearAllPoints()
    bf:SetPoint('TOPLEFT', bar, 'TOPLEFT', -padX, padY)
    bf:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', padX, -padY)
end

-- Aggro-Ring: Die Form wird als Vollflaeche um THREAT.size Pixel vergroessert in der
-- Aggro-Farbe gezeichnet und mit der invertierten Maske der Health-Leiste ausgeschnitten.
-- Uebrig bleibt ein Ring genau ausserhalb der Form, auch bei transparenter Health-Leiste.
local THREAT_FRAMES = setmetatable({}, { __mode = 'k' })

local function LayoutThreatRing(frame)
    local health = frame.Health
    local ring = health and health.auiThreatRing
    if not ring then return end

    local maskPath = health.customMaskPath
    if health.auiPocketShown then maskPath = TEXTURES.HealthFlatMask end
    local invPath = maskPath and INV_MASK[maskPath]
    if not invPath then ring:Hide(); return end

    local px = GetPixelSizeFor(ring)
    local e = (THREAT.size or 3) * px
    ring:ClearAllPoints()
    ring:SetPoint('TOPLEFT', health, 'TOPLEFT', -e, e)
    ring:SetPoint('BOTTOMRIGHT', health, 'BOTTOMRIGHT', e, -e)
    ring:SetFrameLevel(health:GetFrameLevel() + 7)   -- unter dem Rahmen (+8)

    ring.tex:SetTexture(maskPath)                     -- Maske = weisse Vollflaeche der Form

    -- invertierte Maske exakt ueber der Health-Leiste, CLAMP: ausserhalb bleibt sichtbar
    ring.auiInv = ring.auiInv or {}
    local inv = ring.auiInv[invPath]
    if not inv then
        inv = ring:CreateMaskTexture()
        inv:SetTexture(invPath, 'CLAMP', 'CLAMP')
        ring.auiInv[invPath] = inv
    end
    inv:ClearAllPoints()
    inv:SetAllPoints(health)
    BindMaskToTexture(ring.tex, inv)
end

local function GetFrameThreat(frame)
    local unit = GetFrameUnit(frame)
    if not unit or not UnitExists(unit) then return nil end
    if frame.db and frame.db.threatStyle == 'NONE' then return nil end

    if UnitIsFriend('player', unit) then
        return UnitThreatSituation(unit)              -- hoechste Bedrohung dieses Mitspielers
    end
    return UnitThreatSituation('player', unit)        -- eigene Bedrohung auf diesen Gegner
end

local function UpdateThreatRing(frame)
    local ring = frame.Health and frame.Health.auiThreatRing
    if not ring then return end

    -- Standard: nur als Warnung am eigenen Spieler-Frame
    if THREAT.scope ~= 'all' and GetUnitType(frame) ~= 'player' then
        ring:Hide()
        return
    end

    if THREAT.test and frame.auiSkinned then
        ring.tex:SetVertexColor(1, 0, 0, 1)
        ring:Show()
        return
    end

    local status = THREAT.enable and frame.auiSkinned and frame:IsVisible() and GetFrameThreat(frame)
    if status and status > 0 and GetThreatStatusColor then
        local r, g, b = GetThreatStatusColor(status)
        ring.tex:SetVertexColor(r, g, b, 1)
        ring:Show()
    else
        ring:Hide()
    end
end

local function UpdateAllThreatRings()
    for frame in pairs(THREAT_FRAMES) do
        UpdateThreatRing(frame)
    end
end

-- Diagnose: /auiadd listet alle Leisten des Spieler-Frames (fuer Zusatz-Leisten, die noch keine Form haben)
SLASH_AUIADD1 = '/auiadd'
SlashCmdList.AUIADD = function()
    local frame = UF.player
    if not frame then return end
    print('|cff00ffd2A-UI|r Spieler-Leisten:')
    for k, v in pairs(frame) do
        if type(k) == 'string' and type(v) == 'table' and v.GetObjectType and v:GetObjectType() == 'StatusBar' then
            local w, h = v:GetSize()
            print(string.format('  %s  shown=%s  %dx%d  A-UI=%s', k, tostring(v:IsShown()), w or 0, h or 0,
                tostring(v.customMaskPath and v.customMaskPath:match('[^\\]+$') or '-')))
        end
    end
end

-- Diagnose: /auiparty  (Leiter-Symbol und grosse Flaechen am eigenen Gruppen-Frame)
SLASH_AUIPARTY1 = '/auiparty'
SlashCmdList.AUIPARTY = function()
    local frame
    for i = 1, 5 do
        local b = _G['ElvUF_PartyGroup1UnitButton' .. i]
        local u = b and GetFrameUnit(b)
        if u and UnitIsUnit(u, 'player') then frame = b break end
    end
    frame = frame or UF.player
    if not frame then print('|cff00ffd2A-UI|r kein Frame gefunden') return end
    local function key(obj, parent)
        if obj.GetName and obj:GetName() then return obj:GetName() end
        if parent then for k, v in pairs(parent) do if v == obj and type(k) == 'string' then return k end end end
        return '<' .. obj:GetObjectType() .. '>'
    end
    print('|cff00ffd2A-UI|r Frame: ' .. (frame:GetName() or '?') .. '  ROLEICON.leader=' .. tostring(ROLEICON.leader))
    for _, name in ipairs({ 'LeaderIndicator', 'AssistantIndicator', 'GroupRoleIndicator' }) do
        local el = frame[name]
        if el then
            print(string.format('  %s: shown=%s tex=%s atlas=%s gepinnt=%s', name, tostring(el:IsShown()),
                tostring(el.GetTexture and el:GetTexture()), tostring(el.GetAtlas and el:GetAtlas()), tostring(el.auiPinned ~= nil)))
        else
            print('  ' .. name .. ': nicht vorhanden')
        end
    end
    -- grosse sichtbare Flaechen (mindestens 80% der Frame-Breite)
    local fw = frame:GetWidth() or 0
    local found = 0
    -- Sichtbarkeit sicher abfragen (Blizzard-Aura-Buttons liefern geheime Werte bzw. sind verboten)
    local function Vis(o)
        if o.IsForbidden and o:IsForbidden() then return false end
        local ok, v = pcall(o.IsVisible, o)
        if not ok or (issecretvalue and issecretvalue(v)) then return false end
        return v
    end
    local function scan(obj, parent, depth, path)
        if depth > 4 or found > 15 then return end
        if obj.GetRegions then
            for _, r in ipairs({ obj:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == 'Texture' and Vis(r) then
                    local w = r:GetWidth() or 0
                    if issecretvalue and issecretvalue(w) then w = 0 end
                    local a = r.GetEffectiveAlpha and r:GetEffectiveAlpha() or 1
                    if issecretvalue and issecretvalue(a) then a = 1 end
                    if w >= fw * 0.7 and a > 0.03 then
                        found = found + 1
                        local _, _, _, ca = r:GetVertexColor()
                        print(string.format('  Flaeche: %s > %s  %dx%d  alpha=%.2f  tex=%s  layer=%s  masken=%d', path, key(r, obj),
                            w, r:GetHeight() or 0, a * (ca or 1), tostring(r:GetTexture() or (r.GetAtlas and r:GetAtlas())),
                            tostring(r:GetDrawLayer()), r.GetNumMaskTextures and r:GetNumMaskTextures() or -1))
                    end
                end
            end
        end
        if obj.GetChildren then
            for _, c in ipairs({ obj:GetChildren() }) do
                if Vis(c) then scan(c, obj, depth + 1, path .. '>' .. key(c, obj)) end
            end
        end
    end
    local ok, err = pcall(scan, frame, nil, 0, 'Frame')
    if not ok then print('  Suche abgebrochen: ' .. tostring(err)) end
    if found == 0 then print('  keine grossen Flaechen gefunden') end
end

SLASH_AUITHREAT1 = '/auithreat'
SlashCmdList.AUITHREAT = function()
    print('|cff00ffd2A-UI|r ' .. L['Threat ring diagnostics'] .. ' (enable=' .. tostring(THREAT.enable) .. ', test=' .. tostring(THREAT.test) .. ')')
    for _, key in ipairs({ 'player', 'target', 'focus', 'pet' }) do
        local frame = UF[key]
        if frame then
            local health = frame.Health
            local ring = health and health.auiThreatRing
            local unit = GetFrameUnit(frame)
            local exists = unit and UnitExists(unit)
            local status = exists and GetFrameThreat(frame)
            local inv = ring and ring.auiInv and health.customMaskPath and ring.auiInv[INV_MASK[health.customMaskPath] or '']
            local w, h = 0, 0
            if ring then w, h = ring:GetSize() end
            print(string.format('  %s: unit=%s skinned=%s status=%s ring=%s shown=%s visible=%s size=%.1fx%.1f lvl=%s',
                key, tostring(unit), tostring(frame.auiSkinned), tostring(status),
                ring and (YES or 'yes') or (NO or 'NO'), ring and tostring(ring:IsShown()) or '-', ring and tostring(ring:IsVisible()) or '-',
                w, h, ring and tostring(ring:GetFrameLevel()) or '-'))
            print(string.format('     mask=%s inv=%s tex=%s invtex=%s threatStyle=%s',
                tostring(health and health.customMaskPath and health.customMaskPath:match('[^\\]+$')),
                tostring(health and health.customMaskPath and INV_MASK[health.customMaskPath] and INV_MASK[health.customMaskPath]:match('[^\\]+$')),
                tostring(ring and ring.tex:GetTexture()), tostring(inv and inv:GetTexture()),
                tostring(frame.db and frame.db.threatStyle)))
        end
    end
end

local function EnsureThreatHook(frame)
    -- ElvUIs eckige Threat-Glows (Schatten um Frame und Power) unterdruecken
    SuppressFrame(frame.shadow, frame)
    if frame.Power then SuppressFrame(frame.Power.shadow, frame) end
    local threat = frame.ThreatIndicator
    if threat then
        SuppressFrame(threat.MainGlow, frame)
        SuppressFrame(threat.PowerGlow, frame)
    end

    local health = frame.Health
    if not health then return end
    if not health.auiThreatRing then
        local ring = CreateFrame('Frame', nil, frame)   -- nicht an Health: die clippt ihre Kinder
        local tex = ring:CreateTexture(nil, 'ARTWORK')
        tex:SetAllPoints(ring)
        ring.tex = tex
        ring:Hide()
        health.auiThreatRing = ring
    end
    THREAT_FRAMES[frame] = true
    LayoutThreatRing(frame)
    UpdateThreatRing(frame)
end

-- Ereignisgesteuerte Aktualisierung (gedrosselt), unabhaengig von ElvUIs Threat-Element
do
    local driver = CreateFrame('Frame')
    local dirty, elapsedSince = true, 0
    for _, ev in ipairs({
        'UNIT_THREAT_SITUATION_UPDATE', 'UNIT_THREAT_LIST_UPDATE', 'PLAYER_TARGET_CHANGED',
        'PLAYER_FOCUS_CHANGED', 'PLAYER_REGEN_ENABLED', 'PLAYER_REGEN_DISABLED', 'GROUP_ROSTER_UPDATE',
        'INSTANCE_ENCOUNTER_ENGAGE_UNIT', 'ARENA_OPPONENT_UPDATE', 'UNIT_TARGET',
    }) do
        pcall(driver.RegisterEvent, driver, ev)
    end
    driver:SetScript('OnEvent', function() dirty = true end)
    driver:SetScript('OnUpdate', function(_, elapsed)
        elapsedSince = elapsedSince + elapsed
        if (dirty and elapsedSince > 0.1) or elapsedSince > 1 then
            dirty, elapsedSince = false, 0
            UpdateAllThreatRings()
        end
    end)
end

-- Power-Form passend zur Hoehe: schmale Leisten bekommen die Thin-Variante
local function PickPowerShape(height)
    if height and height > 0 and height <= (POWER.thinHeight or 16) then
        return TEXTURES.PowerMaskThin, TEXTURES.PowerBorderThin
    end
    return TEXTURES.PowerMask, TEXTURES.PowerBorder
end

local function ApplyShapeToBar(bar, maskPath, borderPath, padInfo, isRaid, smokePath, smokeCfg)
    if not bar or not bar.CreateMaskTexture then return end

    bar.customPadInfo = padInfo or BORDER_PAD.Health
    bar.customMaskPath = maskPath
    bar.customIsRaid = isRaid and true or false

    bar.customMasks = bar.customMasks or {}
    local activeMask = bar.customMasks[maskPath]
    if not activeMask then
        activeMask = bar:CreateMaskTexture()
        activeMask:SetAllPoints(bar)
        activeMask:SetTexture(maskPath, 'CLAMPTOBLACK', 'CLAMPTOBLACK')
        bar.customMasks[maskPath] = activeMask
    end

    local statusTex = bar:GetStatusBarTexture()
    for path, m in pairs(bar.customMasks) do
        if path ~= maskPath then
            if statusTex and statusTex.RemoveMaskTexture then
                pcall(statusTex.RemoveMaskTexture, statusTex, m)
            end
            if bar.bg and bar.bg.RemoveMaskTexture then
                pcall(bar.bg.RemoveMaskTexture, bar.bg, m)
            end
        end
    end

    bar.customMask = activeMask

    if statusTex then
        statusTex:SetDrawLayer('ARTWORK', 1)
        ForceBindMask(statusTex, activeMask)
    end

    -- Hintergrund(e) der Bar maskieren. Liegt eine Textur in einem anderen Frame (ElvUI legt den
    -- Hintergrund teils ins Backdrop), braucht sie eine eigene Maske in genau diesem Frame.
    -- Hart neu binden: der Client verliert Masken, wenn ElvUI die Textur neu setzt.
    function bar:auiMaskBackgrounds()
        local m = self.customMask
        if not m then return end
        for _, key in ipairs({ 'bg', 'backdropTex' }) do
            local t = self[key]
            if t and t.GetObjectType and t:GetObjectType() == 'Texture' then
                local owner = t:GetParent()
                local mask = (owner == self) and m or GetMaskOn(owner, self, self.customMaskPath)
                if mask then ForceBindMask(t, mask) end
                if not t.auiBgHooked then
                    local bar2 = self
                    local function rebind()
                        if bar2.auiBgLock then return end
                        bar2.auiBgLock = true
                        bar2:auiMaskBackgrounds()
                        bar2.auiBgLock = nil
                    end
                    hooksecurefunc(t, 'SetTexture', rebind)
                    if t.SetColorTexture then hooksecurefunc(t, 'SetColorTexture', rebind) end
                    if t.SetAtlas then hooksecurefunc(t, 'SetAtlas', rebind) end
                    hooksecurefunc(t, 'SetParent', rebind)
                    t.auiBgHooked = true
                end
            end
        end
    end
    if bar.bg then bar.bg:SetDrawLayer('BACKGROUND', 0) end
    bar:auiMaskBackgrounds()

    if not bar.customTexHooked then
        hooksecurefunc(bar, 'SetStatusBarTexture', function(self)
            local t = self:GetStatusBarTexture()
            if t and self.customMask then
                t:SetDrawLayer('ARTWORK', 1)
                ForceBindMask(t, self.customMask)
            end
            if self.auiMaskBackgrounds then self:auiMaskBackgrounds() end
        end)
        bar.customTexHooked = true
    end

    -- Eckiges Backdrop und Schatten (ElvUI/Plugins) der Bar ausblenden
    local ownerFrame = bar.auiOwnerFrame or bar:GetParent()
    SuppressFrame(bar.backdrop, ownerFrame)
    KillShadows(bar, ownerFrame)

    ApplySmoke(bar, maskPath, smokePath, smokeCfg)

    if borderPath then
        local parentFrame = bar.auiBorderParent or bar:GetParent() or bar
        if not bar.customBorderFrame then
            local bf = CreateFrame('Frame', nil, parentFrame)
            bf:SetFrameLevel(bar:GetFrameLevel() + 8)

            local borderTex = bf:CreateTexture(nil, 'OVERLAY', nil, 7)
            borderTex:SetAllPoints(bf)
            borderTex:SetBlendMode('BLEND')
            bf.tex = borderTex
            bar.customBorderFrame = bf

            bar:HookScript('OnSizeChanged', function(self)
                UpdateBorderFramePoints(self)
            end)
        end
        bar.customBorderFrame:SetParent(parentFrame)
        bar.customBorderFrame:SetFrameLevel(bar:GetFrameLevel() + 8)
        bar.customBorderFrame.tex:SetTexture(borderPath)

        local useLines = isRaid and RAID_BORDER.mode == 'lines' and bar.customBorderFrame.CreateLine
        if useLines then
            EnsureRaidLines(bar.customBorderFrame)
            SetRaidLinesShown(bar.customBorderFrame, true)
            bar.customBorderFrame.tex:Hide()
        else
            SetRaidLinesShown(bar.customBorderFrame, false)
            bar.customBorderFrame.tex:Show()
        end
        UpdateBorderFramePoints(bar)

        -- Border wird nie maskiert (Maske gehoert zur Health-Bar, Linie liegt exakt auf der Maskenkante)
        UnbindMaskFromTexture(bar.customBorderFrame.tex)

        bar.customBorderFrame:Show()
    end
end

-- Eigene Maske pro Owner-Frame (Maske liegt im selben Frame wie die Textur, deckt aber die Health-Bar ab)
local function GetOwnerMask(owner, health)
    return GetMaskOn(owner, health, health and health.customMaskPath)
end

local function MaskStatusBarTo(sb, health)
    local m = GetOwnerMask(sb, health)
    if not m then return end
    local t = sb:GetStatusBarTexture()
    if t then BindMaskToTexture(t, m) end
    if sb.bg and sb.bg.GetObjectType and sb.bg:GetObjectType() == 'Texture' then
        BindMaskToTexture(sb.bg, m)
    end
    if not sb.auiPredHooked then
        hooksecurefunc(sb, 'SetStatusBarTexture', function(self)
            local mm = GetOwnerMask(self, health)
            local tt = self:GetStatusBarTexture()
            if tt and mm then BindMaskToTexture(tt, mm) end
        end)
        sb.auiPredHooked = true
    end
end

local function MaskTextureTo(tex, health)
    local owner = tex:GetParent()
    local m = GetOwnerMask(owner, health)
    if m then BindMaskToTexture(tex, m) end
end

local function MaskAnything(obj, health)
    if type(obj) ~= 'table' or not obj.GetObjectType then return end
    local ot = obj:GetObjectType()
    if ot == 'StatusBar' then
        MaskStatusBarTo(obj, health)
    elseif ot == 'Texture' then
        MaskTextureTo(obj, health)
    end
end

-- Alte und neue oUF-Namen der Ueberlauf-Glows (werden ausgeblendet)
local PRED_HIDE = {
    overAbsorb = true, overHealAbsorb = true,
    overDamageAbsorbIndicator = true, overHealAbsorbIndicator = true,
}

local function MaskExtraFrameElements(frame)
    local health = frame and frame.Health
    if not health or not health.customMaskPath then return end

    if health.SetClipsChildren then
        health:SetClipsChildren(true)
    end

    -- HealthPrediction: alle Elemente, egal wie oUF/ElvUI sie benennt
    local hp = frame.HealthPrediction
    if hp then
        for key, obj in pairs(hp) do
            if type(obj) == 'table' and obj ~= frame and obj ~= health and obj.GetObjectType then
                if PRED_HIDE[key] then
                    obj:SetAlpha(0)
                else
                    MaskAnything(obj, health)
                end
            end
        end
    end

    -- ClipFrame der Health-Bar (ElvUI parkt dort Prediction-/Absorb-Bars)
    local cf = health.ClipFrame
    if cf then
        for _, r in ipairs({ cf:GetRegions() }) do MaskAnything(r, health) end
        for _, c in ipairs({ cf:GetChildren() }) do
            MaskAnything(c, health)
            if c.GetRegions then
                for _, r in ipairs({ c:GetRegions() }) do
                    if r ~= (c.GetStatusBarTexture and c:GetStatusBarTexture()) then
                        MaskAnything(r, health)
                    end
                end
            end
        end
    end

    -- Debuff-Hervorhebung (Krankheit, Gift, Fluch, Magie) in die Health-Form schneiden.
    -- ElvUI 16 (Retail) baut sie aus Blizzards Aura-Containern: Die Fuellung ist die Textur "highlight"
    -- in jedem Aura-Button. Deren Sichtbarkeit/Farbe ist in Midnight geheim und darf nicht gelesen
    -- werden - wir lesen deshalb nichts, sondern haengen nur die Health-Maske an alle Texturen.
    local ah = frame.AuraHighlight
    if type(ah) == 'table' and ah.GetObjectType then
        local function MaskTree(obj, depth)
            if not obj or depth > 4 then return end
            -- Blizzards Aura-Buttons sind in Midnight "verbotene" Objekte: nicht anfassen
            if obj.IsForbidden and obj:IsForbidden() then return end
            local ot = obj.GetObjectType and obj:GetObjectType()
            if ot == 'Texture' then
                if obj.auiAuraMaskPath ~= health.customMaskPath then
                    MaskTextureTo(obj, health)
                    obj.auiAuraMaskPath = health.customMaskPath
                end
                return
            end
            -- Glow-Rahmen (Modus "Glow") liegen absichtlich ausserhalb: nicht beschneiden
            if obj.GetRegions then
                for _, r in ipairs({ obj:GetRegions() }) do
                    if r.GetObjectType and r:GetObjectType() == 'Texture' then MaskTree(r, depth + 1) end
                end
            end
            if obj.GetChildren then
                for _, c in ipairs({ obj:GetChildren() }) do
                    if c ~= obj.glowAnchor and c ~= obj.glow then MaskTree(c, depth + 1) end
                end
            end
        end
        pcall(MaskTree, ah, 0)
        -- Neue Aura-Buttons entstehen bei Bedarf: regelmaessig nachziehen (liest keine geheimen Werte)
        if not ah.auiMaskPoll then
            ah.auiMaskPoll = CreateFrame('Frame', nil, health)
            local acc = 0
            ah.auiMaskPoll:SetScript('OnUpdate', function(_, el)
                acc = acc + el
                if acc > 0.5 then acc = 0; pcall(MaskTree, ah, 0) end
            end)
        end
    end
end

local function KillExtraGlows(frame)
    if not frame then return end
    local glowFrames = {
        frame.TargetGlow,
        frame.FocusGlow,
        frame.MouseGlow,        -- ElvUIs eckiger Mouseover-Schein (A-UI hat eine eigene, geformte Hervorhebung)
        frame.TargetIndicator,
        frame.Highlight,
        frame.FrameGlow,
        frame.Health and frame.Health.Highlight,
    }
    for _, gf in pairs(glowFrames) do
        if gf then
            gf:SetAlpha(0)
            gf:Hide()
            if not gf.auiGlowKilled then
                hooksecurefunc(gf, 'Show', function(self)
                    if frame.auiSkinned == false then return end
                    self:SetAlpha(0)
                    self:Hide()
                end)
                if gf.SetShown then
                    hooksecurefunc(gf, 'SetShown', function(self, shown)
                        if frame.auiSkinned == false or not shown then return end
                        self:SetAlpha(0)
                        self:Hide()
                    end)
                end
                -- ElvUI blendet manche Scheine per Alpha (Fade) ein: Alpha dauerhaft auf 0 halten
                if gf.SetAlpha then
                    hooksecurefunc(gf, 'SetAlpha', function(self, a)
                        if frame.auiSkinned == false or self.auiAlphaLock then return end
                        if a and ((issecretvalue and issecretvalue(a)) or a > 0) then
                            self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil
                        end
                    end)
                end
                gf.auiGlowKilled = true
            end
            -- Fuell-Texturen im Schein (z.B. Mouseover-Fuellung) ebenfalls unsichtbar
            if gf.GetRegions then
                for _, r in ipairs({ gf:GetRegions() }) do
                    if r.SetAlpha then r:SetAlpha(0) end
                end
            end
            if gf.texture and gf.texture.SetAlpha then gf.texture:SetAlpha(0) end
        end
    end
end

-- Spec-Pruefung (nur Retail): Klassen, die nur in manchen Specs eine Class Power haben
-- Spec-API: seit 11.2/12.0 unter C_SpecializationInfo, aeltere Clients global
-- Nur in Retail: Classic-Clients (TBC Anniversary, Classic Era) kennen die Funktionen teils als Platzhalter,
-- der beim Aufruf mit "API unsupported in this version" abbricht.
local IS_RETAIL = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)
local GetSpec = IS_RETAIL and ((C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization) or nil
local GetSpecRole = IS_RETAIL and ((C_SpecializationInfo and C_SpecializationInfo.GetSpecializationRole) or GetSpecializationRole) or nil

-- Notched nur, wenn die Klasse eine Class Power hat UND ElvUI dafuer wirklich eine ClassBar angelegt hat
-- Notched genau dann, wenn ElvUI fuer den Spieler gerade eine ClassBar zeigt.
-- Keine Klassen-/Spec-Liste mehr: Frost-/Feuer-Magier (keine Arkanladungen), Verstaerker-Schamanen
-- (Maelstrom), Druiden-Formen usw. folgen automatisch dem, was ElvUI tatsaechlich anzeigt.
local function UsesNotchedHealth(frame)
    local cfg = GetShapeCfg(GetUnitType(frame))
    if not cfg or cfg.isRaid or cfg.usePowerShape then return false end
    if not NOTCH.enable then return false end
    if GetUnitType(frame) ~= 'player' then return false end

    if frame.db and frame.db.classbar and frame.db.classbar.enable == false then return false end
    if frame.USE_CLASSBAR == false then return false end

    local classBar = GetClassBarElement(frame)
    if not classBar then return false end
    if frame.CLASSBAR_SHOWN == false then return false end
    return classBar:IsShown() and true or false
end

-- Power-Bar dauerhaft verstecken (Raid/ToT/Pet). ElvUI zeigt sie sonst nach Updates wieder an,
-- inkl. Backdrop -> das war die schwarze Linie unter den Raid-1-Frames.
local function ForceHidePower(power)
    if not power then return end
    power.auiForceHidden = true
    power:Hide()
    power:SetAlpha(0)
    if power.backdrop then power.backdrop:Hide() end
    -- Der Custom-Border der Power-Bar ist ans Unitframe geparentet und wird von Power:Hide() NICHT
    -- mit versteckt. Wurde er einmal angelegt (z.B. beim ersten Configure, bevor der Raid-Typ
    -- erkannt war), bleibt er als dunkler Streifen am unteren Rand stehen.
    if power.customBorderFrame then power.customBorderFrame:Hide() end
    if power.auiOuterSmoke then power.auiOuterSmoke:Hide() end

    if not power.auiHideHooked then
        hooksecurefunc(power, 'Show', function(self)
            if self.auiForceHidden then self:Hide() end
        end)
        hooksecurefunc(power, 'SetShown', function(self, shown)
            if shown and self.auiForceHidden then self:Hide() end
        end)
        hooksecurefunc(power, 'SetAlpha', function(self, alpha)
            if self.auiForceHidden and alpha and alpha > 0 and not self.auiAlphaLock then
                self.auiAlphaLock = true
                self:SetAlpha(0)
                self.auiAlphaLock = nil
            end
        end)
        if power.backdrop then
            hooksecurefunc(power.backdrop, 'Show', function(b)
                if power.auiForceHidden then b:Hide() end
            end)
            hooksecurefunc(power.backdrop, 'SetShown', function(b, shown)
                if shown and power.auiForceHidden then b:Hide() end
            end)
        end
        power.auiHideHooked = true
    end
end

local function ReleasePower(power)
    if not power or not power.auiForceHidden then return end
    power.auiForceHidden = nil
end

-- InfoPanel (z.B. Raid 1, Name haengt daran): sein schwarzes Backdrop liegt UNTER der Health-Bar
-- und schaut am unteren Rand heraus, wo die Maske transparent ist -> die schwarze Linie.
-- Nur das Backdrop wird versteckt, das Panel selbst (und die daran verankerten Texte) bleiben.
local function HideInfoPanelBackdrop(frame)
    local ip = frame and frame.InfoPanel
    if not ip then return end
    local bd = ip.backdrop
    if bd then
        bd:SetAlpha(0)
        bd:Hide()
        if not bd.auiHideHooked then
            hooksecurefunc(bd, 'Show', function(b) b:Hide() end)
            hooksecurefunc(bd, 'SetShown', function(b, shown) if shown then b:Hide() end end)
            bd.auiHideHooked = true
        end
    end
    -- falls das Panel selbst als Backdrop-Frame gestylt ist
    if ip.SetBackdropColor then
        ip:SetBackdropColor(0, 0, 0, 0)
        if ip.SetBackdropBorderColor then ip:SetBackdropBorderColor(0, 0, 0, 0) end
    end
end

-- Rolle eines Frames: Gruppe/Raid ueber die Rollenzuweisung, Arena ueber die Gegner-Spec
local function GetFrameRole(frame)
    local unit = GetFrameUnit(frame)
    if not unit then return nil end

    local arenaIdx = unit:match('^arena(%d+)$')
    if arenaIdx then
        if IS_RETAIL and GetArenaOpponentSpec and GetSpecializationInfoByID then
            local ok, spec = pcall(GetArenaOpponentSpec, tonumber(arenaIdx))
            if ok and spec and spec > 0 then
                local ok2, _, _, _, _, role = pcall(GetSpecializationInfoByID, spec)
                if ok2 then return role end
            end
        end
        return nil
    end

    if UnitGroupRolesAssigned then
        local role = UnitGroupRolesAssigned(unit)
        if role and role ~= 'NONE' then return role end
    end

    -- Solo bzw. ohne Zuweisung: eigene Spec-Rolle
    if UnitIsUnit and UnitIsUnit(unit, 'player') and GetSpec and GetSpecRole then
        local ok, spec = pcall(GetSpec)
        if ok and spec then
            local ok2, role = pcall(GetSpecRole, spec)
            if ok2 then return role end
        end
    end
    return nil
end

-- Soll die Power-Leiste dieses Frames sichtbar sein?
local function ShouldShowPower(frame, unitCfg, shapeCfg)
    -- ElvUI muss die Power-Leiste fuer diese Einheit aktiviert haben, sonst gibt es keine Daten
    if frame.USE_POWERBAR == false then return false end
    if frame.db and frame.db.power and frame.db.power.enable == false then return false end

    local mode = unitCfg and unitCfg.power or 'style'
    if mode == 'all' then return true end
    if mode == 'none' then return false end
    if mode == 'healer' then return GetFrameRole(frame) == 'HEALER' end
    return shapeCfg.detachedPower and true or false
end

function CustomShapes:SyncHealthPoints(frame)
    if not frame or not frame.Health or InCombatLockdown() then return end
    frame.Health:ClearAllPoints()
    frame.Health:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, 0)
    frame.Health:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 0, 0)
end

-- Hintergrund in der Kerbe: dunkle Flaeche + Deckellinie, liegt 1:1 ueber der Health-Leiste.
-- Die Kerbe wirkt dadurch wie ein eingelassener Slot fuer die ClassBar.
local function UpdateNotchPocket(frame, show)
    local health = frame.Health
    if not health then return end
    local pf = health.auiPocket
    if not show then
        if pf then pf:Hide() end
        return
    end
    if not pf then
        pf = CreateFrame('Frame', nil, frame)            -- nicht an Health (clippt Kinder)
        pf.fill = pf:CreateTexture(nil, 'BACKGROUND')
        pf.fill:SetAllPoints(pf)
        pf.fill:SetTexture(TEXTURES.NotchPocketFill)
        pf.smoke = pf:CreateTexture(nil, 'ARTWORK', nil, 0)
        pf.smoke:SetAllPoints(pf)
        pf.smoke:SetTexture(TEXTURES.HealthNotchedSmoke)
        pf.line = pf:CreateTexture(nil, 'ARTWORK', nil, 2)
        pf.line:SetAllPoints(pf)
        pf.line:SetTexture(TEXTURES.NotchPocketLine)
        health.auiPocket = pf
    end
    -- Smoke im Slot: mit der Slot-Form maskiert
    local sm = GetMaskOn(pf, health, TEXTURES.NotchPocketFill)
    if sm then BindMaskToTexture(pf.smoke, sm) end
    local scol = NOTCH.pocketSmokeColor
    pf.smoke:SetVertexColor(scol[1], scol[2], scol[3])
    pf.smoke:SetAlpha(NOTCH.pocketSmokeAlpha or 0.6)
    pf.smoke:SetShown(NOTCH.pocketSmoke)
    pf:ClearAllPoints()
    pf:SetAllPoints(health)
    pf:SetFrameLevel(health:GetFrameLevel() + 6)          -- ueber Smoke, unter Rahmen (+8) und ClassBar (+10)
    local c = NOTCH.pocketColor
    pf.fill:SetVertexColor(c[1], c[2], c[3])
    pf.fill:SetAlpha(NOTCH.pocketAlpha or 0.9)
    pf.line:SetShown(NOTCH.pocketLine)
    pf:Show()
end

local EnsureRoleIcons   -- wird weiter unten definiert

function CustomShapes:UpdateHealthShape(_, frame)
    if not frame or not frame.Health then return end

    local unitType = GetUnitType(frame)
    local shapeCfg, unitCfg = GetShapeCfg(unitType)
    if not shapeCfg then
        frame.auiSkinned = false
        return
    end
    local sc = unitCfg and unitCfg.smoke
    frame.auiSkinned = true

    KillExtraGlows(frame)
    HideInfoPanelBackdrop(frame)
    KillShadows(frame, frame)
    KillShadows(frame.InfoPanel, frame)
    KillShadows(frame.Power, frame)
    self:SyncHealthPoints(frame)

    if shapeCfg.isRaid or shapeCfg.usePowerShape then
        frame.Health.auiPocketShown = false
        frame.Health.auiOuterKey = nil
        UpdateNotchPocket(frame, false)
    end

    if shapeCfg.isRaid then
        ApplyShapeToBar(frame.Health, TEXTURES.RaidMask, TEXTURES.RaidBorder, BORDER_PAD.Raid, true,
            TEXTURES.PowerSmoke, sc)
    elseif shapeCfg.usePowerShape then
        ApplyShapeToBar(frame.Health, TEXTURES.PowerMask, TEXTURES.PowerBorder, BORDER_PAD.Power, false, TEXTURES.PowerSmoke, sc)
    else
        local useNotch = UsesNotchedHealth(frame)
        local maskPath = useNotch and TEXTURES.HealthNotchedMask or TEXTURES.HealthFlatMask
        local borderPath = useNotch and TEXTURES.HealthNotchedBorder or TEXTURES.HealthFlatBorder
        local smokePath = useNotch and TEXTURES.HealthNotchedSmoke or TEXTURES.HealthFlatSmoke
        -- Gefuellte Kerbe: aussen wirkt der Frame flach -> Aussen-Rauch und Aggro-Ring der Flat-Form
        local pocket = useNotch and NOTCH.pocket
        frame.Health.auiPocketShown = pocket and true or false
        frame.Health.auiOuterKey = pocket and TEXTURES.HealthFlatSmoke or nil
        ApplyShapeToBar(frame.Health, maskPath, borderPath, BORDER_PAD.Health, false, smokePath, sc)
        UpdateNotchPocket(frame, pocket)
    end

    MaskExtraFrameElements(frame, frame.Health.customMask)
    EnsureMouseHighlight(frame)
    EnsureThreatHook(frame)
    self:UpdatePowerShape(nil, frame)

    if unitType == 'player' then
        self:StylePlayerClassBar(frame)
        self:HookClassBarVisibility(frame)
        self:UpdateAdditionalPowerShape(frame)
        self:UpdateRestIcon(frame)
    end
    if unitType == 'target' or unitType == 'focus' or unitType == 'player' then
        self:UpdateClassification(frame)
    end
    self:ApplyRoleTextures()
    EnsureRoleIcons(frame)
end

-- Wechselt ElvUI die ClassBar (Spec, Form, Talente), muss die Form zwischen Notched und Flat wechseln
function CustomShapes:HookClassBarVisibility(frame)
    for _, key in ipairs(CLASSBAR_ELEMENTS) do
        local el = frame[key]
        if el and el.HookScript and not el.auiVisHooked then
            local function changed()
                if frame.auiNotchPending then return end
                frame.auiNotchPending = true
                E:Delay(0.05, function()
                    frame.auiNotchPending = nil
                    local want = UsesNotchedHealth(frame)
                    local has = frame.Health and frame.Health.customMaskPath == TEXTURES.HealthNotchedMask
                    if want ~= has then
                        CustomShapes:UpdateHealthShape(nil, frame)
                    elseif want then
                        CustomShapes:StylePlayerClassBar(frame)
                    end
                end)
            end
            el:HookScript('OnShow', changed)
            el:HookScript('OnHide', changed)
            el.auiVisHooked = true
        end
    end
end

function CustomShapes:UpdatePowerShape(_, frame)
    if not frame or not frame.Power or not frame.Health then return end

    local unitType = GetUnitType(frame)
    local healthWidth, _, powerHeight = GetLiveFrameMetrics(frame, unitType)
    local shapeCfg, unitCfg = GetShapeCfg(unitType)
    if not shapeCfg then return end

    if not ShouldShowPower(frame, unitCfg, shapeCfg) then
        ForceHidePower(frame.Power)
        return
    end

    ReleasePower(frame.Power)
    frame.Power:SetAlpha(1)
    frame.Power:Show()
    local pMask, pBorder = PickPowerShape(powerHeight)
    ApplyShapeToBar(frame.Power, pMask, pBorder, BORDER_PAD.Power, false, TEXTURES.PowerSmoke,
        unitCfg and unitCfg.powerSmoke)

    -- Sichtbare Power-Leiste sitzt immer abgesetzt unter der Health-Leiste, egal welcher Stil
    if not InCombatLockdown() then
        frame.Power:ClearAllPoints()
        frame.Power:SetPoint('TOP', frame.Health, 'BOTTOM', 0, POWER.yOffset)
        frame.Power:SetWidth(healthWidth * POWER.widthPct)
        frame.Power:SetHeight(powerHeight)
        frame.Power:SetFrameLevel(frame.Health:GetFrameLevel() + 3)
    end
end

function CustomShapes:UpdateHealCommShape(_, frame)
    if not frame or not frame.Health or not frame.Health.customMask then return end
    MaskExtraFrameElements(frame, frame.Health.customMask)
    EnsureMouseHighlight(frame)
end

-- Glow ueber vollen Segmenten: eigener Frame hinter dem Segment, ragt nach oben heraus
local function UpdateSegmentGlow(segment)
    local g = segment and segment.auiGlow
    if not g then return end
    local full = false
    if GLOW.enable and (GLOW.halo or GLOW.smoke) and segment.auiGlowActive and segment:IsShown() and segment.GetValue then
        local v = segment:GetValue()
        local _, maxV = segment:GetMinMaxValues()
        full = v and maxV and maxV > 0 and v >= maxV
    end
    if not full then g:Hide() return end

    local r, gg, b
    if GLOW.useBarColor and segment.GetStatusBarColor then r, gg, b = segment:GetStatusBarColor() end
    if not r then r, gg, b = GLOW.color[1], GLOW.color[2], GLOW.color[3] end
    g.tex:SetVertexColor(r, gg, b)
    g.tex:SetAlpha(GLOW.alpha or 1)
    g.tex:SetShown(GLOW.smoke)
    g.halo:SetVertexColor(r, gg, b)
    g.halo:SetAlpha(GLOW.alpha or 1)
    g.halo:SetShown(GLOW.halo)
    g:Show()
end

local GLOW_VARIANTS = { TEXTURES.ClassSegmentGlow1, TEXTURES.ClassSegmentGlow2, TEXTURES.ClassSegmentGlow3 }

local function EnsureSegmentGlow(segment, index)
    local g = segment.auiGlow
    if not g then
        g = CreateFrame('Frame', nil, segment)
        local t = g:CreateTexture(nil, 'BACKGROUND')
        t:SetAllPoints(g)
        t:SetBlendMode('ADD')
        g.tex = t
        local h = g:CreateTexture(nil, 'BACKGROUND', nil, 1)
        h:SetAllPoints(g)
        h:SetBlendMode('ADD')
        h:SetTexture(TEXTURES.ClassSegmentHalo)
        g.halo = h
        g:Hide()
        segment.auiGlow = g
        hooksecurefunc(segment, 'SetValue', UpdateSegmentGlow)
        if segment.SetStatusBarColor then hooksecurefunc(segment, 'SetStatusBarColor', UpdateSegmentGlow) end
        if segment.SetMinMaxValues then hooksecurefunc(segment, 'SetMinMaxValues', UpdateSegmentGlow) end
        segment:HookScript('OnShow', UpdateSegmentGlow)
    end
    g.tex:SetTexture(GLOW_VARIANTS[((index or 1) - 1) % #GLOW_VARIANTS + 1])
    -- Leinwand 128x256, Segment unten mittig (x 32-96, y 208-240): 0,5 Breite seitlich, 6,5 Hoehen oben, 0,5 unten
    local w, h = segment:GetSize()
    g:ClearAllPoints()
    g:SetPoint('TOPLEFT', segment, 'TOPLEFT', -0.5 * w, 6.5 * h)
    g:SetPoint('BOTTOMRIGHT', segment, 'BOTTOMRIGHT', 0.5 * w, -0.5 * h)
    g:SetFrameLevel(math.max(0, segment:GetFrameLevel() - 1))
    UpdateSegmentGlow(segment)
end

function CustomShapes:StylePlayerClassBar(frame)
    if not frame or not frame.Health or GetUnitType(frame) ~= 'player' then return end
    if not GetShapeCfg('player') then return end

    if not UsesNotchedHealth(frame) then return end

    local classBar = GetClassBarElement(frame)
    if not classBar then return end
    KillShadows(classBar, frame)

    if classBar.backdrop then
        classBar.backdrop:Hide()
        classBar.backdrop:SetAlpha(0)
        if not classBar.backdropHooked then
            hooksecurefunc(classBar.backdrop, 'Show', function(s) s:Hide() end)
            classBar.backdropHooked = true
        end
    end

    -- Echte Groesse der Health-Leiste (sie ist auf den ganzen Frame gezogen)
    local healthWidth, healthHeight = frame.Health:GetSize()
    if not healthWidth or healthWidth <= 0 or not healthHeight or healthHeight <= 0 then
        healthWidth, healthHeight = GetLiveFrameMetrics(frame, 'player')
    end

    -- Kerbe aus HealthMask_Notched.tga (512x128): Waende laufen schraeg von x=200/430 (oben, y=7)
    -- auf x=226/404 (Boden, y=47). Die Segmente liegen innerhalb der Kerbe, mit Abstand zu
    -- den Rahmenlinien an Waenden und Boden.
    local POCKET_LEFT, POCKET_RIGHT = 230 / 512, 400 / 512
    local POCKET_TOP, POCKET_BOTTOM = 11 / 128, 41 / 128

    local pocketX      = healthWidth * POCKET_LEFT
    local pocketWidth  = healthWidth * (POCKET_RIGHT - POCKET_LEFT)
    local pocketY      = healthHeight * POCKET_TOP
    local pocketHeight = healthHeight * (POCKET_BOTTOM - POCKET_TOP)

    classBar:ClearAllPoints()
    classBar:SetPoint('TOPLEFT', frame.Health, 'TOPLEFT', pocketX, -pocketY)
    classBar:SetSize(pocketWidth, pocketHeight)
    classBar:SetFrameLevel(frame.Health:GetFrameLevel() + 10)

    -- Nur die aktuell genutzten Segmente verteilen (Arkan: 4, Schurke: 5-7, ...)
    local activeBars = frame.MAX_CLASS_BAR or 0
    if activeBars < 1 then
        activeBars = 0
        for i = 1, #classBar do
            if classBar[i] and classBar[i]:IsShown() then activeBars = activeBars + 1 end
        end
    end
    if activeBars < 1 then activeBars = math.max(1, #classBar) end

    -- Die Segment-Textur (64x32) hat schraege Kanten und links/rechts transparenten Rand.
    -- Nachbarn ueberlappen sich deshalb um einen Teil ihrer Breite, damit die Schraegen ineinander greifen.
    local OVERLAP = 0.18
    local segmentWidth = pocketWidth / (1 + (1 - OVERLAP) * (activeBars - 1))
    local step = segmentWidth * (1 - OVERLAP)

    -- Einzelne Leiste statt Segmente (z.B. Stagger, Zusatz-Mana): als Power-Form in die Kerbe
    if #classBar == 0 and classBar.GetStatusBarTexture then
        classBar.auiBorderParent = classBar
        local sMask, sBorder = PickPowerShape(pocketHeight)
        ApplyShapeToBar(classBar, sMask, sBorder, BORDER_PAD.Power, false)
        return
    end

    for i = 1, #classBar do
        local segment = classBar[i]
        if segment then
            -- Rahmen an das Segment haengen, damit er mit ungenutzten Segmenten verschwindet
            segment.auiBorderParent = segment
            ApplyShapeToBar(segment, TEXTURES.ClassMask, TEXTURES.ClassBorder, BORDER_PAD.Class, false)
            segment:ClearAllPoints()
            segment:SetSize(segmentWidth, pocketHeight)
            if i <= activeBars then
                segment:SetPoint('TOPLEFT', classBar, 'TOPLEFT', (i - 1) * step, 0)
                segment.auiGlowActive = true
            else
                segment:SetPoint('TOPLEFT', classBar, 'TOPLEFT', 0, 0)
                if segment.customBorderFrame then segment.customBorderFrame:Hide() end
                segment.auiGlowActive = false
            end
            if segment.GetValue then EnsureSegmentGlow(segment, i) end
        end
    end
end

-- Rollen- und Leiter-Symbole im A-UI-Stil (Achteck mit farbigem Rahmen)
local ROLE_TEX = { TANK = TEXTURES.RoleTank, HEALER = TEXTURES.RoleHealer, DAMAGER = TEXTURES.RoleDPS }
local origRoleTextures

-- ElvUI holt die Rollen-Texturen aus UF.RoleIconTextures: dort eintragen bzw. wiederherstellen
function CustomShapes:ApplyRoleTextures()
    local t = UF.RoleIconTextures
    if type(t) ~= 'table' then return end
    if not origRoleTextures then
        origRoleTextures = {}
        for k, v in pairs(t) do origRoleTextures[k] = v end
    end
    for role, tex in pairs(ROLE_TEX) do
        if t[role] ~= nil or origRoleTextures[role] ~= nil then
            t[role] = ROLEICON.enable and tex or origRoleTextures[role]
        end
    end
end

-- PostUpdate eines oUF-Elements erweitern (ElvUIs eigenes PostUpdate bleibt erhalten)
local function WrapPostUpdate(el, fn)
    if not el or el.auiPostWrapped then return end
    local orig = el.PostUpdate
    el.PostUpdate = function(self, ...)
        if orig then orig(self, ...) end
        fn(self, ...)
    end
    el.auiPostWrapped = true
end

EnsureRoleIcons = function(frame)
    local role = frame.GroupRoleIndicator
    if role and role.SetTexture then
        WrapPostUpdate(role, function(self, r)
            if ROLEICON.enable and r and ROLE_TEX[r] then
                self:SetTexture(ROLE_TEX[r])
                self:SetTexCoord(0, 1, 0, 1)
            end
        end)
    end
    -- Leiter/Assistent: oUF bzw. ElvUI setzen das Symbol bei jeder Aktualisierung neu (teils per Atlas).
    -- Jeden Wechsel abfangen und sofort durch das A-UI-Symbol ersetzen.
    local function Pin(el, tex)
        if not el or el.auiPinned then return end
        el.auiPinned = tex
        local function reapply(self)
            if self.auiPinLock or not ROLEICON.leader then return end
            self.auiPinLock = true
            self:SetTexture(self.auiPinned)
            self:SetTexCoord(0, 1, 0, 1)
            self.auiPinLock = nil
        end
        hooksecurefunc(el, 'SetTexture', reapply)
        if el.SetAtlas then hooksecurefunc(el, 'SetAtlas', reapply) end
        hooksecurefunc(el, 'SetTexCoord', function(self)
            if self.auiPinLock or not ROLEICON.leader then return end
            self.auiPinLock = true
            self:SetTexCoord(0, 1, 0, 1)
            self.auiPinLock = nil
        end)
    end
    Pin(frame.LeaderIndicator, TEXTURES.RoleLeader)
    Pin(frame.AssistantIndicator, TEXTURES.RoleAssist)

    local leader = frame.LeaderIndicator
    if leader and leader.SetTexture then
        WrapPostUpdate(leader, function(self)
            if ROLEICON.leader then
                self:SetTexture(TEXTURES.RoleLeader)
                self:SetTexCoord(0, 1, 0, 1)
            end
        end)
        if ROLEICON.leader then leader:SetTexture(TEXTURES.RoleLeader); leader:SetTexCoord(0, 1, 0, 1) end
    end
    local assist = frame.AssistantIndicator
    if assist and assist.SetTexture then
        WrapPostUpdate(assist, function(self)
            if ROLEICON.leader then
                self:SetTexture(TEXTURES.RoleAssist)
                self:SetTexCoord(0, 1, 0, 1)
            end
        end)
        if ROLEICON.leader then assist:SetTexture(TEXTURES.RoleAssist); assist:SetTexCoord(0, 1, 0, 1) end
    end
    -- Kampf-Symbol: ElvUI faerbt und setzt die Textur je nach Einstellung -> jeden Wechsel abfangen
    local combat = frame.CombatIndicator
    if combat and combat.SetTexture then
        if not combat.auiCombatHooked then
            local function reapply(self)
                if self.auiLock or not ROLEICON.combat then return end
                self.auiLock = true
                self:SetTexture(TEXTURES.CombatIcon)
                self:SetTexCoord(0, 1, 0, 1)
                self:SetVertexColor(1, 1, 1, 1)
                if self.SetDesaturated then self:SetDesaturated(false) end
                self.auiLock = nil
            end
            hooksecurefunc(combat, 'SetTexture', reapply)
            if combat.SetAtlas then hooksecurefunc(combat, 'SetAtlas', reapply) end
            hooksecurefunc(combat, 'SetTexCoord', reapply)
            hooksecurefunc(combat, 'SetVertexColor', reapply)
            -- Eigene Groesse: ElvUI setzt die Groesse bei jedem Update neu -> nachziehen
            hooksecurefunc(combat, 'SetSize', function(self)
                if self.auiSizeLock or (ROLEICON.combatSize or 0) <= 0 then return end
                self.auiSizeLock = true
                self:SetSize(ROLEICON.combatSize, ROLEICON.combatSize)
                self.auiSizeLock = nil
            end)
            -- Pulsieren
            local ag = combat:CreateAnimationGroup()
            ag:SetLooping('BOUNCE')
            local a = ag:CreateAnimation('Alpha')
            a:SetFromAlpha(1); a:SetToAlpha(0.55); a:SetDuration(0.8); a:SetSmoothing('IN_OUT')
            combat.auiPulse = ag
            hooksecurefunc(combat, 'Show', function(self)
                if ROLEICON.combat and ROLEICON.combatPulse and self.auiPulse and not self.auiPulse:IsPlaying() then self.auiPulse:Play() end
            end)
            hooksecurefunc(combat, 'Hide', function(self) if self.auiPulse then self.auiPulse:Stop() end end)
            combat.auiCombatHooked = reapply
        end
        if (ROLEICON.combatSize or 0) > 0 then
            if not combat.auiOrigW then combat.auiOrigW, combat.auiOrigH = combat:GetSize() end
            combat.auiSizeLock = true; combat:SetSize(ROLEICON.combatSize, ROLEICON.combatSize); combat.auiSizeLock = nil
        elseif combat.auiOrigW then
            combat.auiSizeLock = true; combat:SetSize(combat.auiOrigW, combat.auiOrigH); combat.auiSizeLock = nil
            combat.auiOrigW = nil
        end
        if ROLEICON.combat then
            combat.auiCombatHooked(combat)
            if ROLEICON.combatPulse and combat:IsShown() then combat.auiPulse:Play() else combat.auiPulse:Stop() end
        else
            combat.auiPulse:Stop()
        end
    end

    -- sofort aktualisieren
    for _, el in ipairs({ role, leader, assist }) do
        if el and el.ForceUpdate then pcall(el.ForceUpdate, el) end
    end
end

-- Klassifizierung des Gegners als Abzeichen in A-UI-Form ueber dem Frame
-- Farben: Elite gold, Rar silber, Rar-Elite silber mit goldener Schrift, Boss rot
local CLASSIF_STYLE = {
    elite     = { text = 'Elite',      border = { 1, 0.78, 0.2 },    textColor = { 1, 0.82, 0.2 } },
    rare      = { text = 'Rare',       border = { 0.78, 0.82, 0.9 }, textColor = { 0.85, 0.88, 0.95 } },
    rareelite = { text = 'Rare Elite', border = { 0.78, 0.82, 0.9 }, textColor = { 1, 0.82, 0.2 } },
    worldboss = { text = 'Boss',       border = { 0.9, 0.2, 0.15 },  textColor = { 1, 0.35, 0.3 } },
}

-- PvP-Markierung: Farben je Fraktion bzw. einheitlich
local PVP_STYLE = {
    Horde    = { text = 'PvP', border = { 0.85, 0.15, 0.1 },  textColor = { 1, 0.3, 0.25 } },
    Alliance = { text = 'PvP', border = { 0.2, 0.45, 1 },     textColor = { 0.4, 0.6, 1 } },
    other    = { text = 'PvP', border = { 0.75, 0.2, 0.85 },  textColor = { 0.85, 0.4, 0.95 } },
}

local function Safe(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function PvPStyle(unit)
    if not CLASSIF.pvp or not UnitExists(unit) then return nil end
    local flagged = Safe(UnitIsPVP, unit) or Safe(UnitIsPVPFreeForAll, unit)
    if not flagged then return nil end
    local hostile = Safe(UnitCanAttack, 'player', unit)
    if not hostile and not CLASSIF.pvpFriendly then return nil end
    if not CLASSIF.pvpFaction then return PVP_STYLE.other end
    local faction = Safe(UnitFactionGroup, unit)
    return PVP_STYLE[faction] or PVP_STYLE.other
end

local function OwnPvPStyle()
    if not (CLASSIF.pvp and CLASSIF.pvpSelf) then return nil end
    local flagged = Safe(UnitIsPVP, 'player') or Safe(UnitIsPVPFreeForAll, 'player')
    if not flagged then return nil end
    if Safe(UnitIsPVPFreeForAll, 'player') or not CLASSIF.pvpFaction then return PVP_STYLE.other end
    return PVP_STYLE[Safe(UnitFactionGroup, 'player')] or PVP_STYLE.other
end

-- ElvUIs PvP-Symbol am Spieler ausblenden, solange die Erweiterung die Markierung zeigt
local function SetElvPvPHidden(frame, hide)
    local el = frame.PvPIndicator
    if not el or not el.SetAlpha then return end
    el.auiHidePvP = hide or nil
    el:SetAlpha(hide and 0 or 1)
    if not el.auiPvPHooked then
        hooksecurefunc(el, 'SetAlpha', function(self, a)
            if self.auiHidePvP and not self.auiLock and a and a > 0 then
                self.auiLock = true; self:SetAlpha(0); self.auiLock = nil
            end
        end)
        el.auiPvPHooked = true
    end
end

local function UnitClass_(unit)
    if not UnitExists(unit) then return nil end
    local ok, c = pcall(UnitClassification, unit)
    if not ok or c == nil or (issecretvalue and issecretvalue(c)) then return nil end
    return c
end

-- Rahmen-Erweiterung ("Kappe"): umschliesst die Spitze des Frames. Geometrie in Einheiten der
-- Frame-Hoehe H: Spitze bei x = 0, Oberkante y = 0 (muss zu capgen.py passen).
local CAP_X0, CAP_X1, CAP_Y0, CAP_Y1 = -1.65, 0.38, -0.30, 1.30

local function UpdateClassCap(frame, style, side)
    local health = frame.Health
    local ref = health and (health.customBorderFrame or health)
    if not ref then return end
    local cap = frame.auiClassCap
    if not cap then
        cap = CreateFrame('Frame', nil, frame)
        cap.bg = cap:CreateTexture(nil, 'BACKGROUND', nil, -6)
        cap.bg:SetAllPoints(cap)
        cap.bg:SetColorTexture(1, 1, 1, 1)
        cap.smoke = cap:CreateTexture(nil, 'BACKGROUND', nil, -5)
        cap.smoke:SetAllPoints(cap)
        cap.smoke:SetTexture(TEXTURES.HealthFlatSmoke)
        cap.smoke:SetBlendMode('ADD')
        cap.border = cap:CreateTexture(nil, 'ARTWORK', nil, 1)
        cap.border:SetAllPoints(cap)
        cap.shapeMask = cap:CreateMaskTexture()
        cap.shapeMask:SetAllPoints(cap)
        cap.bg:AddMaskTexture(cap.shapeMask)
        cap.smoke:AddMaskTexture(cap.shapeMask)
        -- invertierte Health-Maske: alles innerhalb des Frames ausblenden (Frame bleibt unveraendert)
        cap.invMask = cap:CreateMaskTexture()
        cap.bg:AddMaskTexture(cap.invMask)
        cap.smoke:AddMaskTexture(cap.invMask)
        cap.border:AddMaskTexture(cap.invMask)
        frame.auiClassCap = cap
    end
    if not style then cap:Hide() return end

    local H = ref:GetHeight() or 40
    -- Skalierung um die Spitze (x = 0, y = 0.5): ab ca. 0.72 umschliesst die Erweiterung das Frame noch
    local sc = math.max(0.72, CLASSIF.capScale or 0.82)
    local S = H * sc
    local left = ((side or CLASSIF.side) == 'LEFT')
    cap:ClearAllPoints()
    cap:SetSize((CAP_X1 - CAP_X0) * S, (CAP_Y1 - CAP_Y0) * S)
    if left then
        cap:SetPoint('TOPRIGHT', ref, 'LEFT', -CAP_X0 * S, (0.5 - CAP_Y0) * S)
    else
        cap:SetPoint('TOPLEFT', ref, 'RIGHT', CAP_X0 * S, (0.5 - CAP_Y0) * S)
    end
    cap:SetFrameLevel(math.max(0, (health:GetFrameLevel() or 1) - 1))
    cap.border:SetTexture(left and TEXTURES.ClassCapBorderL or TEXTURES.ClassCapBorder)
    cap.shapeMask:SetTexture(left and TEXTURES.ClassCapFillL or TEXTURES.ClassCapFill, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
    if left then cap.smoke:SetTexCoord(1, 0, 0, 1) else cap.smoke:SetTexCoord(0, 1, 0, 1) end

    -- invertierte Maske genau wie die Health-Maske platzieren
    local hm = health.customMask
    local path = health.customMaskPath and health.customMaskPath:gsub('%.tga$', '_Inv.tga')
    if hm and path then
        cap.invMask:ClearAllPoints()
        for i = 1, hm:GetNumPoints() do cap.invMask:SetPoint(hm:GetPoint(i)) end
        cap.invMask:SetTexture(path, 'CLAMP', 'CLAMP')
    end

    cap.bg:SetVertexColor(0.05, 0.06, 0.08, 0.9)
    cap.smoke:SetVertexColor(unpack(style.textColor))
    cap.smoke:SetAlpha(CLASSIF.smokeAlpha or 0.75)
    cap.border:SetVertexColor(unpack(style.border))
    cap:Show()
end

function CustomShapes:UpdateClassification(frame)
    if not frame then return end
    if frame.Health then RecolorSmoke(frame.Health) end
    if frame.Power then RecolorSmoke(frame.Power) end
    local unitType = GetUnitType(frame)
    if unitType ~= 'target' and unitType ~= 'focus' and unitType ~= 'player' then return end
    local badge = frame.auiClassBadge
    local enabled = CLASSIF.enable and (unitType == 'target' or unitType == 'player' or CLASSIF.focus)
    if not enabled then
        if badge then badge:Hide() end
        if frame.auiClassCap then frame.auiClassCap:Hide() end
        return
    end
    if not badge then
        badge = CreateFrame('Frame', nil, frame.RaisedElementParent or frame)
        badge.bg = badge:CreateTexture(nil, 'BACKGROUND')
        badge.bg:SetAllPoints(badge)
        badge.bg:SetTexture(TEXTURES.PowerMaskThin)
        badge.bg:SetVertexColor(0.05, 0.06, 0.08, 0.92)
        badge.border = badge:CreateTexture(nil, 'OVERLAY', nil, 6)
        badge.border:SetAllPoints(badge)
        badge.border:SetTexture(TEXTURES.PowerBorderThin)
        badge.text = badge:CreateFontString(nil, 'OVERLAY')
        badge.text:SetFont(STANDARD_TEXT_FONT, 10, 'OUTLINE')
        badge.text:SetPoint('CENTER', badge, 'CENTER', 0, 0)
        frame.auiClassBadge = badge

        local ev = CreateFrame('Frame', nil, badge)
        ev:RegisterEvent('UNIT_CLASSIFICATION_CHANGED')
        ev:RegisterEvent('UNIT_FACTION')
        pcall(ev.RegisterEvent, ev, 'PLAYER_FLAGS_CHANGED')
        ev:RegisterEvent(unitType == 'focus' and 'PLAYER_FOCUS_CHANGED' or 'PLAYER_TARGET_CHANGED')
        ev:RegisterEvent('PLAYER_ENTERING_WORLD')
        ev:SetScript('OnEvent', function() CustomShapes:UpdateClassification(frame) end)
    end

    badge:SetSize(CLASSIF.width or 72, CLASSIF.height or 14)
    badge:ClearAllPoints()
    local anchorFrame = frame.Health or frame
    badge:SetPoint('BOTTOM' .. ((CLASSIF.point == 'TOPLEFT' and 'LEFT') or (CLASSIF.point == 'TOPRIGHT' and 'RIGHT') or ''),
        anchorFrame, CLASSIF.point or 'TOPRIGHT', CLASSIF.x or 0, CLASSIF.y or 0)
    badge:SetFrameLevel((frame.RaisedElementParent or frame):GetFrameLevel() + 6)
    local font = (E.Libs and E.Libs.LSM and E.db.unitframe and E.Libs.LSM:Fetch('font', E.db.unitframe.font)) or STANDARD_TEXT_FONT
    badge.text:SetFont(font, CLASSIF.fontSize or 10, 'OUTLINE')

    local unit = GetFrameUnit(frame) or unitType
    local c = UnitClass_(unit)
    local style = c and CLASSIF_STYLE[c]
    if unitType == 'player' then
        local own = OwnPvPStyle()
        UpdateClassCap(frame, own, CLASSIF.playerSide)
        SetElvPvPHidden(frame, own ~= nil and CLASSIF.hideElvPvP)
        badge:Hide()
        return
    end
    -- Spieler: PvP-Markierung. NPCs: Einstufung (Elite/Rar/Boss) hat Vorrang, sonst PvP-Markierung
    -- (z.B. Wachen und Fraktions-NPCs sind PvP-markiert)
    if Safe(UnitIsPlayer, unit) then
        style = PvPStyle(unit)
    elseif not style then
        style = PvPStyle(unit)
    end
    local showCap = style and (CLASSIF.style == 'cap' or CLASSIF.style == 'both')
    local showBadge = style and (CLASSIF.style == 'badge' or CLASSIF.style == 'both')
    UpdateClassCap(frame, showCap and style or nil)
    if showBadge then
        badge.text:SetText(L[style.text])
        badge.text:SetTextColor(unpack(style.textColor))
        badge.border:SetVertexColor(unpack(style.border))
        badge:Show()
    else
        badge:Hide()
    end
end

-- Animiertes Ruhe-Symbol: drei Buchstaben "z Z Z", die nacheinander aufsteigen und verblassen
local function RestColor()
    if RESTICON.classColor then
        local cc = (E.ClassColor and E:ClassColor(E.myclass, true)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[E.myclass])
        if cc then return cc.r, cc.g, cc.b end
    end
    local c = RESTICON.color
    return c[1], c[2], c[3]
end

function CustomShapes:UpdateRestIcon(frame)
    if not frame then return end
    local elv = frame.RestingIndicator
    local rest = frame.auiRest

    if not RESTICON.enable then
        if rest then rest:Hide() end
        if elv then elv.auiHidden = nil; elv:SetAlpha(1) end
        return
    end

    if not rest then
        rest = CreateFrame('Frame', nil, frame.RaisedElementParent or frame)
        rest:SetSize(40, 40)
        rest.letters = {}
        for i, txt in ipairs({ 'z', 'Z', 'Z' }) do
            local fs = rest:CreateFontString(nil, 'OVERLAY')
            -- Schrift muss vor SetText gesetzt sein, sonst bricht der Aufruf mit "Font not set" ab
            fs:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
            fs:SetText(txt)
            fs:SetAlpha(0)
            local ag = fs:CreateAnimationGroup()
            ag:SetLooping('REPEAT')
            -- einblenden, aufsteigen, ausblenden; jeder Buchstabe zeitversetzt
            local delay = (i - 1) * 0.45
            local fadeIn = ag:CreateAnimation('Alpha')
            fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1)
            fadeIn:SetDuration(0.35); fadeIn:SetStartDelay(delay); fadeIn:SetOrder(1)
            local move = ag:CreateAnimation('Translation')
            move:SetOffset(3, 10)
            move:SetDuration(1.3); move:SetStartDelay(delay); move:SetOrder(1)
            local fadeOut = ag:CreateAnimation('Alpha')
            fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0)
            fadeOut:SetDuration(0.6); fadeOut:SetStartDelay(delay + 0.7); fadeOut:SetOrder(1)
            -- Pause bis zur naechsten Runde, damit alle drei gemeinsam neu starten
            local pause = ag:CreateAnimation('Alpha')
            pause:SetFromAlpha(0); pause:SetToAlpha(0)
            pause:SetDuration(math.max(0.01, 0.9 - delay)); pause:SetOrder(2)
            fs.ag = ag
            rest.letters[i] = fs
        end
        frame.auiRest = rest

        -- Sichtbarkeit am Ausruhen koppeln
        rest:RegisterEvent('PLAYER_UPDATE_RESTING')
        rest:RegisterEvent('PLAYER_ENTERING_WORLD')
        rest:SetScript('OnEvent', function() CustomShapes:UpdateRestIcon(frame) end)
    end

    -- Position: dort, wo ElvUIs Ruhe-Symbol sitzt
    rest:ClearAllPoints()
    if elv and elv:GetNumPoints() > 0 then
        rest:SetPoint('CENTER', elv, 'CENTER', 0, 0)
    else
        rest:SetPoint('BOTTOMRIGHT', frame, 'TOPLEFT', 12, -6)
    end
    rest:SetFrameLevel((frame.RaisedElementParent or frame):GetFrameLevel() + 5)

    local font = (E.Libs and E.Libs.LSM and E.db.unitframe and E.Libs.LSM:Fetch('font', E.db.unitframe.font)) or STANDARD_TEXT_FONT
    local r, g, b = RestColor()
    local size = RESTICON.size or 16
    for i, fs in ipairs(rest.letters) do
        local s = size * (0.55 + 0.25 * (i - 1))           -- z klein, Z groesser, Z am groessten
        fs:SetFont(font, s, 'OUTLINE')
        fs:SetTextColor(r, g, b)
        fs:ClearAllPoints()
        fs:SetPoint('BOTTOMLEFT', rest, 'CENTER', -size * 0.6 + (i - 1) * size * 0.45, -size * 0.4 + (i - 1) * size * 0.35)
    end

    -- ElvUIs Symbol dauerhaft ausblenden
    if elv then
        elv.auiHidden = true
        elv:SetAlpha(0)
        if not elv.auiAlphaHooked then
            hooksecurefunc(elv, 'SetAlpha', function(self, a)
                if self.auiHidden and a and a > 0 and not self.auiLock then
                    self.auiLock = true; self:SetAlpha(0); self.auiLock = nil
                end
            end)
            elv.auiAlphaHooked = true
        end
    end

    local resting = IsResting and IsResting()
    local show = resting and not (frame.db and frame.db.RestIcon and frame.db.RestIcon.enable == false)
    if show then
        rest:Show()
        for _, fs in ipairs(rest.letters) do if not fs.ag:IsPlaying() then fs.ag:Play() end end
    else
        for _, fs in ipairs(rest.letters) do fs.ag:Stop(); fs:SetAlpha(0) end
        rest:Hide()
    end
end

-- Zusaetzliche Kraft (ElvUI "AdditionalPower", z.B. Mana bei Schatten, Gleichgewicht, Elementar):
-- Power-Form waagerecht oder senkrecht, je nach Ausrichtung der Leiste
-- ElvUIs "Zusaetzliche Kraft"-Einstellungen gelten fuer mehrere Elemente:
-- Zusatz-Mana (Schatten, Gleichgewicht, Elementar ...), Ebon Might (Verstaerkungs-Rufer) u.a.
-- ElvUI 16 fuehrt die Leiste als 'ThirdPower', aeltere Versionen als 'AdditionalPower'
local ADDITIONAL_ELEMENTS = { 'ThirdPower', 'AdditionalPower', 'EbonMight', 'ClassAdditional' }

function CustomShapes:UpdateAdditionalPowerShape(frame)
    if not frame then return end
    for _, key in ipairs(ADDITIONAL_ELEMENTS) do
        local bar = frame[key]
        if type(bar) == 'table' and bar.GetStatusBarTexture then
            self:ShapeAdditionalBar(frame, bar)
        end
    end
end

-- ">"-Kappe: die Zusatz-Kraft umschliesst die rechte Spitze des Spieler-Frames (gleiche Form wie
-- die PvP-/Einstufungs-Kappe links) und fuellt sich von unten nach oben.
local function CapModeActive(frame)
    if not THIRDBG.capMode or GetUnitType(frame) ~= 'player' then return false end
    local health = frame.Health
    if not (health and health.customMask and health.customMaskPath) then return false end
    -- rechts sitzt schon die PvP-Kappe: dann als normale Leiste
    local cap = frame.auiClassCap
    if cap and cap:IsShown() and CLASSIF.playerSide == 'RIGHT' then return false end
    return true
end

local function ClearAddPowerCap(bar)
    if not bar.auiCapOn then return end
    bar.auiCapOn = nil
    local fill = bar:GetStatusBarTexture()
    for _, t in ipairs({ fill, bar.auiShapeBg }) do
        if t and t.RemoveMaskTexture then
            if bar.auiCapMask then pcall(t.RemoveMaskTexture, t, bar.auiCapMask) end
            if bar.auiCapInv then pcall(t.RemoveMaskTexture, t, bar.auiCapInv) end
        end
    end
    if bar.auiCapSmokeFrame then bar.auiCapSmokeFrame:Hide() end
    if bar.auiCapBorder then bar.auiCapBorder:Hide() end
    if bar.customBorderFrame then bar.customBorderFrame:Show() end
    if bar.auiSmokeFrame then bar.auiSmokeFrame:Show() end
    -- ElvUI die Leiste wieder selbst positionieren lassen
    local UF = E:GetModule('UnitFrames', true)
    if UF and not InCombatLockdown() then C_Timer.After(0, function() pcall(UF.CreateAndUpdateUF, UF, 'player') end) end
end

-- Maske sauber (neu) binden: erst entfernen, dann hinzufuegen. Dieselbe Maske mehrfach an eine
-- Textur zu haengen bringt den Client zum Absturz (ACCESS_VIOLATION).
local function Rebind(tex, mask)
    if not tex or not mask or not tex.AddMaskTexture then return end
    if tex.RemoveMaskTexture then pcall(tex.RemoveMaskTexture, tex, mask) end
    pcall(tex.AddMaskTexture, tex, mask)
end

local function ShapeAddPowerCap(frame, bar)
    local health = frame.Health
    local ref = health.customBorderFrame or health
    local H = ref:GetHeight() or 40
    local S = H * math.max(0.72, THIRDBG.capScale or 0.82)
    local w, h = (CAP_X1 - CAP_X0) * S, (CAP_Y1 - CAP_Y0) * S
    bar.auiCapOn = true

    if not bar.auiCapLock then
        bar.auiCapLock = true
        bar:ClearAllPoints()
        bar:SetPoint('TOPLEFT', ref, 'RIGHT', CAP_X0 * S, (0.5 - CAP_Y0) * S)
        local cw, ch = bar:GetSize()
        if math.abs((cw or 0) - w) > 0.5 or math.abs((ch or 0) - h) > 0.5 then bar:SetSize(w, h) end
        if bar.SetOrientation and bar:GetOrientation() ~= 'VERTICAL' then bar:SetOrientation('VERTICAL') end
        if bar.SetReverseFill then bar:SetReverseFill(false) end
        bar:SetFrameLevel(math.max(0, (health:GetFrameLevel() or 1) - 1))
        bar.auiCapLock = nil
    end

    -- Masken im Balken selbst: Kappen-Form und "nicht im Frame" (invertierte Health-Maske)
    if not bar.auiCapMask then
        bar.auiCapMask = bar:CreateMaskTexture()
        bar.auiCapMask:SetAllPoints(bar)
        bar.auiCapInv = bar:CreateMaskTexture()
    end
    bar.auiCapMask:SetTexture(TEXTURES.ClassCapFill, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
    local hm = health.customMask
    local inv = health.customMaskPath:gsub('%.tga$', '_Inv.tga')
    bar.auiCapInv:ClearAllPoints()
    for i = 1, hm:GetNumPoints() do bar.auiCapInv:SetPoint(hm:GetPoint(i)) end
    bar.auiCapInv:SetTexture(inv, 'CLAMP', 'CLAMP')

    -- Hintergrund und Rauch in Kappen-Form
    if not bar.auiShapeBg then
        bar.auiShapeBg = bar:CreateTexture(nil, 'BACKGROUND', nil, -7)
        bar.auiShapeBg:SetAllPoints(bar)
        bar.auiShapeBg:SetColorTexture(1, 1, 1, 1)
    end
    -- Innerer Rauch: eigene Ebene UEBER der Fuellung (sonst verdeckt ihn eine volle Leiste),
    -- Masken muessen im selben Frame liegen wie die Textur
    if not bar.auiCapSmokeFrame then
        local sf = CreateFrame('Frame', nil, bar)
        sf:SetAllPoints(bar)
        sf.mask = sf:CreateMaskTexture()
        sf.mask:SetAllPoints(sf)
        sf.inv = sf:CreateMaskTexture()
        bar.auiCapSmoke = sf:CreateTexture(nil, 'ARTWORK', nil, 0)
        bar.auiCapSmoke:SetAllPoints(sf)
        bar.auiCapSmoke:SetTexture(TEXTURES.HealthFlatSmoke)
        bar.auiCapSmoke:SetBlendMode('ADD')
        bar.auiCapSmoke:AddMaskTexture(sf.mask)
        bar.auiCapSmoke:AddMaskTexture(sf.inv)
        bar.auiCapSmokeFrame = sf
    end
    do
        local sf = bar.auiCapSmokeFrame
        sf:SetFrameLevel(bar:GetFrameLevel() + 2)
        sf.mask:SetTexture(TEXTURES.ClassCapFill, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
        sf.inv:ClearAllPoints()
        for i = 1, hm:GetNumPoints() do sf.inv:SetPoint(hm:GetPoint(i)) end
        sf.inv:SetTexture(inv, 'CLAMP', 'CLAMP')
        sf:Show()
    end
    local fill = bar:GetStatusBarTexture()
    if fill and bar.customMask then pcall(fill.RemoveMaskTexture, fill, bar.customMask) end
    if bar.customMask then pcall(bar.auiShapeBg.RemoveMaskTexture, bar.auiShapeBg, bar.customMask) end
    for _, t in ipairs({ fill, bar.auiShapeBg }) do
        if t then Rebind(t, bar.auiCapMask); Rebind(t, bar.auiCapInv) end
    end
    local c = THIRDBG.color
    bar.auiShapeBg:SetVertexColor(c[1], c[2], c[3])
    bar.auiShapeBg:SetAlpha(THIRDBG.enable and (THIRDBG.alpha or 0.85) or 0.85)
    bar.auiShapeBg:Show()
    local r, g, b = 0.3, 0.5, 1
    if fill and fill.GetVertexColor then r, g, b = fill:GetVertexColor() end
    -- wie die Kappe links: Rauch in heller Variante der Kraft-Farbe
    -- Rauch in der Kraft-Farbe; ueber der Fuellung (ADD) daher schwaecher als links, sonst wird es fast weiss
    bar.auiCapSmoke:SetVertexColor(r or 0.3, g or 0.5, b or 1)
    bar.auiCapSmoke:SetAlpha((CLASSIF.smokeAlpha or 0.75) * 0.5)
    bar.auiCapRGB = { r or 0.3, g or 0.5, b or 1 }
    bar.auiCapSmoke:Show()

    -- Rahmen in Kappen-Form, Farbe wie der Rahmen des Frames
    if not bar.auiCapBorder then
        local bf = CreateFrame('Frame', nil, bar)
        bf:SetAllPoints(bar)
        bf.tex = bf:CreateTexture(nil, 'ARTWORK', nil, 1)
        bf.tex:SetAllPoints(bf)
        bf.tex:SetTexture(TEXTURES.ClassCapBorder)
        bf.inv = bf:CreateMaskTexture()
        bf.tex:AddMaskTexture(bf.inv)
        bar.auiCapBorder = bf
    end
    local bf = bar.auiCapBorder
    bf:SetFrameLevel(bar:GetFrameLevel() + 3)
    bf.inv:ClearAllPoints()
    for i = 1, hm:GetNumPoints() do bf.inv:SetPoint(hm:GetPoint(i)) end
    bf.inv:SetTexture(inv, 'CLAMP', 'CLAMP')
    -- Rahmen in der Kraft-Farbe (wie die Kappe links in ihrer Farbe), etwas aufgehellt
    local rgb = bar.auiCapRGB or { 0.3, 0.5, 1 }
    local function lift(v) return math.min(1, v * 0.7 + 0.3) end
    bf.tex:SetVertexColor(lift(rgb[1]), lift(rgb[2]), lift(rgb[3]), 1)
    bf:Show()

    -- Formen der normalen Leiste aus
    if bar.customBorderFrame then bar.customBorderFrame:Hide() end
    if bar.auiSmokeFrame then bar.auiSmokeFrame:Hide() end
    SuppressFrame(bar.backdrop, frame)
    ClearBackdrop(bar, frame)            -- Backdrop direkt am Balken (ElvUI-Template)
    if bar:GetParent() and bar:GetParent() ~= frame then ClearBackdrop(bar:GetParent(), frame) end
    -- ElvUIs eckiger Hintergrund (bar.bg) dauerhaft aus
    local ebg = bar.bg
    if ebg and ebg.SetAlpha then
        ebg.auiHideBg = true
        ebg:SetAlpha(0)
        if not ebg.auiBgHooked then
            hooksecurefunc(ebg, 'SetAlpha', function(t, a)
                if t.auiHideBg and a and a > 0 and not t.auiAlphaLock then
                    t.auiAlphaLock = true; t:SetAlpha(0); t.auiAlphaLock = nil
                end
            end)
            ebg.auiBgHooked = true
        end
    end
    -- Alle uebrigen Texturen des Balkens (Hintergruende von ElvUI/Plugins) ebenfalls in Kappen-Form schneiden
    for _, r in ipairs({ bar:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == 'Texture' and r ~= bar.auiShapeBg and r ~= bar.auiCapSmoke then
            Rebind(r, bar.auiCapMask)
            Rebind(r, bar.auiCapInv)
        end
    end
    -- eckige Hintergruende von Kind-Frames (Backdrop-Rahmen) ausblenden
    for _, child in ipairs({ bar:GetChildren() }) do
        if child ~= bar.auiCapBorder and child ~= bar.customBorderFrame and child ~= bar.auiSmokeFrame and child ~= bar.auiCapSmokeFrame
            and child.GetBackdrop and child:GetBackdrop() then
            SuppressFrame(child, frame)
        end
    end
    KillShadows(bar, frame)
    if bar.Holder then KillShadows(bar.Holder, frame); ClearBackdrop(bar.Holder, frame) end
end

function CustomShapes:ShapeAdditionalBar(frame, bar)
    local _, unitCfg = GetShapeCfg(GetUnitType(frame))
    if not unitCfg then return end
    if bar.auiCapLock then return end

    if CapModeActive(frame) then
        if bar.auiCapBusy then return end
        if not bar:IsShown() then
            -- unsichtbar (Klasse ohne Zusatz-Kraft, z.B. Jaeger): nichts tun, OnShow formt spaeter
            if not bar.auiAddPowerHooked then
                bar:HookScript('OnShow', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
                bar:HookScript('OnSizeChanged', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
                bar.auiAddPowerHooked = true
            end
            return
        end
        bar.auiCapBusy = true
        -- Fuellung wie die Power-Leiste
        if THIRDBG.matchTexture and frame.Power and frame.Power.GetStatusBarTexture then
            local pt = frame.Power:GetStatusBarTexture()
            local file = pt and pt:GetTexture()
            local own = bar:GetStatusBarTexture()
            if file and own and own:GetTexture() ~= file then bar:SetStatusBarTexture(file) end
        end
        local ok, err = pcall(ShapeAddPowerCap, frame, bar)
        bar.auiCapBusy = nil
        if not ok then geterrorhandler()(err) end
        if not bar.auiAddPowerHooked then
            bar:HookScript('OnShow', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
            bar:HookScript('OnSizeChanged', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
            bar.auiAddPowerHooked = true
        end
        return
    end
    ClearAddPowerCap(bar)

    local w, h = bar:GetSize()
    local vertical = (bar.GetOrientation and bar:GetOrientation() == 'VERTICAL')
        or (frame.db and frame.db.classAdditional and frame.db.classAdditional.orientation == 'VERTICAL')
    local maskPath, borderPath, smokePath
    if vertical then
        local thin = w and w > 0 and w <= (POWER.thinHeight or 16)
        maskPath = thin and TEXTURES.PowerMaskThinVertical or TEXTURES.PowerMaskVertical
        borderPath = thin and TEXTURES.PowerBorderThinVertical or TEXTURES.PowerBorderVertical
        smokePath = TEXTURES.PowerSmokeVertical
    else
        maskPath, borderPath = PickPowerShape(h)
        smokePath = TEXTURES.PowerSmoke
    end

    -- Rahmen am Balken selbst: blendet mit der Leiste ein und aus
    bar.auiBorderParent = bar
    bar.auiOwnerFrame = frame
    ApplyShapeToBar(bar, maskPath, borderPath, BORDER_PAD.Power, false, smokePath, unitCfg.powerSmoke)

    -- Eigener Hintergrund in derselben Form (unter der Fuellung)
    if not bar.auiShapeBg then
        bar.auiShapeBg = bar:CreateTexture(nil, 'BACKGROUND', nil, -7)
        bar.auiShapeBg:SetAllPoints(bar)
        bar.auiShapeBg:SetColorTexture(1, 1, 1, 1)
    end
    if THIRDBG.enable and bar.customMask then
        local c = THIRDBG.color
        bar.auiShapeBg:SetVertexColor(c[1], c[2], c[3])
        bar.auiShapeBg:SetAlpha(THIRDBG.alpha or 0.85)
        BindMaskToTexture(bar.auiShapeBg, bar.customMask)
        bar.auiShapeBg:Show()
    else
        bar.auiShapeBg:Hide()
    end

    -- ElvUIs eigener Hintergrund (bar.bg, farbig) liegt ueber unserem: bei aktivem A-UI-Hintergrund ausblenden
    local ebg = bar.bg
    if ebg and ebg.SetAlpha then
        ebg.auiHideBg = THIRDBG.enable and true or nil
        ebg:SetAlpha(THIRDBG.enable and 0 or 1)
        if not ebg.auiBgHooked then
            hooksecurefunc(ebg, 'SetAlpha', function(t, a)
                if t.auiHideBg and a and a > 0 and not t.auiAlphaLock then
                    t.auiAlphaLock = true; t:SetAlpha(0); t.auiAlphaLock = nil
                end
            end)
            ebg.auiBgHooked = true
        end
    end

    -- Fuellung wie die Power-Leiste (gleiche Statusbar-Textur)
    if THIRDBG.matchTexture and frame.Power and frame.Power.GetStatusBarTexture then
        local pt = frame.Power:GetStatusBarTexture()
        local file = pt and pt:GetTexture()
        local own = bar:GetStatusBarTexture()
        if file and own and own:GetTexture() ~= file then
            bar:SetStatusBarTexture(file)
        end
    end
    KillShadows(bar, frame)
    if bar.Holder then KillShadows(bar.Holder, frame) end

    if not bar.auiAddPowerHooked then
        -- Groesse/Ausrichtung aendern sich (Ablosen, Form wechseln): Form neu waehlen
        bar:HookScript('OnShow', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
        bar:HookScript('OnSizeChanged', function(self) CustomShapes:ShapeAdditionalBar(frame, self) end)
        bar.auiAddPowerHooked = true
    end
end

-- Castbar ohne sichtbares Icon: auf die volle Breite des Holders ziehen (der Platz fuer das Icon
-- bleibt sonst leer). Mit Icon die von ElvUI gesetzte Position wiederherstellen.
local function CastbarIconVisible(cb, frame)
    if frame and frame.db and frame.db.castbar and frame.db.castbar.icon == false then return false end
    local icon = cb.Icon
    if not (icon and icon.IsShown) then
        local bi = cb.ButtonIcon
        if bi and bi.IsShown then return bi:IsShown() end
        return false
    end
    if not icon:IsShown() then return false end
    local bi = cb.ButtonIcon
    if bi and bi.IsShown and bi ~= icon and not bi:IsShown() then return false end
    return icon.GetTexture and icon:GetTexture() ~= nil
end

local function FitCastbar(cb, frame)
    local holder = cb.Holder
    if not holder or not cb.auiOrigPoints then return end
    if CastbarIconVisible(cb, frame) then
        if cb.auiFitted then
            cb:ClearAllPoints()
            for _, pt in ipairs(cb.auiOrigPoints) do cb:SetPoint(unpack(pt)) end
            cb.auiFitted = nil
        end
    else
        local b = UF.BORDER or 1
        cb:ClearAllPoints()
        cb:SetPoint('TOPLEFT', holder, 'TOPLEFT', b, -b)
        cb:SetPoint('BOTTOMRIGHT', holder, 'BOTTOMRIGHT', -b, b)
        cb.auiFitted = true
    end
end

-- Textur der Castbar: eigene Auswahl oder - falls die in ElvUI eingestellte Textur nicht mehr
-- existiert (z.B. aus einem entfernten Plugin wie Eltreum) - ElvUIs Standard. Ohne gueltige
-- Textur bleiben Fuellung und Hintergrund unsichtbar.
local function CastbarTexture()
    local LSM = E.Libs and E.Libs.LSM
    if not LSM then return nil end
    if CASTBAR.ownTexture and CASTBAR.texture and LSM:IsValid('statusbar', CASTBAR.texture) then
        return LSM:Fetch('statusbar', CASTBAR.texture)
    end
    local uf = E.db.unitframe
    local name = uf and (uf.statusbar)
    if name and LSM:IsValid('statusbar', name) then return nil end   -- ElvUI-Einstellung ist in Ordnung
    return LSM:Fetch('statusbar', 'ElvUI Norm', true) or (E.media and E.media.normTex)
end

-- Fuellfarbe der Castbar (nicht unterbrechbare Zauber behalten ElvUIs Farbe)
local function ApplyCastbarColor(cb)
    if not cb or cb.auiColorLock or CASTBAR.fillMode == 'ELVUI' then return end
    -- Forever: bei fremden Einheiten ist 'notInterruptible' im Kampf ein geheimer Wert, der nicht geprueft
    -- werden darf. Dann ElvUIs eigene Faerbung behalten (sie zeigt "nicht unterbrechbar" korrekt an).
    local ni = cb.notInterruptible
    if issecretvalue and issecretvalue(ni) then return end
    if ni then return end
    local mode = CASTBAR.fillMode
    local c1, c2
    if mode == 'CUSTOM' then
        c1 = CASTBAR.fillColor
    elseif mode == 'GRADIENT' then
        c1, c2 = CASTBAR.fillColor, CASTBAR.fillColor2
    else
        local cc = E:ClassColor(E.myclass, true)
        if not cc then return end
        if mode == 'CLASS_GRADIENT' then
            local k = math.max(0, math.min(0.9, CASTBAR.fillStrength or 0.5))
            c1, c2 = { cc.r * (1 - k), cc.g * (1 - k), cc.b * (1 - k) }, { cc.r, cc.g, cc.b }
        else
            c1 = { cc.r, cc.g, cc.b }
        end
    end
    cb.auiColorLock = true
    cb:SetStatusBarColor(c1[1], c1[2], c1[3], 1)
    cb.auiColorLock = nil
    -- Verlauf auf der Fuellung (von links nach rechts)
    local fill = cb:GetStatusBarTexture()
    if c2 and fill then
        local ok = fill.SetGradient and CreateColor and pcall(fill.SetGradient, fill, 'HORIZONTAL',
            CreateColor(c1[1], c1[2], c1[3], 1), CreateColor(c2[1], c2[2], c2[3], 1))
        if not ok and fill.SetGradientAlpha then
            fill:SetGradientAlpha('HORIZONTAL', c1[1], c1[2], c1[3], 1, c2[1], c2[2], c2[3], 1)
        end
    end
end

local function ApplyCastbarTexture(cb)
    if not cb or cb.auiTexLock then return end
    local tex = CastbarTexture()
    if not tex then return end
    cb.auiTexLock = true
    local fill = cb:GetStatusBarTexture()
    if not fill or fill:GetTexture() ~= tex then cb:SetStatusBarTexture(tex) end
    if cb.bg and cb.bg.SetTexture then cb.bg:SetTexture(tex) end
    cb.auiTexLock = nil
end

function CustomShapes:UpdateCastbarShape(_, frame)
    local cb = frame and frame.Castbar
    if not CASTBAR.enable or not cb or not cb.CreateMaskTexture then return end
    if not GetShapeCfg(GetUnitType(frame)) then return end

    -- Rahmen an die Castbar selbst haengen, damit er mit ihr ein- und ausblendet
    cb.auiBorderParent = cb
    cb.auiOwnerFrame = frame

    -- ElvUI hat die Castbar gerade positioniert: diese Position als "mit Icon" merken
    cb.auiOrigPoints = {}
    for i = 1, cb:GetNumPoints() do table.insert(cb.auiOrigPoints, { cb:GetPoint(i) }) end
    cb.auiFitted = nil
    FitCastbar(cb, frame)
    if not cb.auiFitHooked then
        -- Pro Zauber pruefen (manche Zauber/Gegenstaende haben kein Icon)
        cb:HookScript('OnShow', function(self) FitCastbar(self, self.auiOwnerFrame) end)
        cb.auiFitHooked = true
    end

    -- Eckige Hintergruende rund um die Castbar (ElvUI-Holder, Schatten, Plugin-Rahmen)
    -- Der Holder umfasst Castbar UND Icon: sein Rechteck war der Rahmen um beides
    ClearBackdrop(cb.Holder, frame)
    ClearBackdrop(cb, frame)
    KillShadows(cb, frame)
    KillShadows(cb.Holder, frame)
    KillShadows(cb.ButtonIcon, frame)
    if not cb.auiShadowHooked then
        cb:HookScript('OnShow', function(self)
            local owner = self.auiOwnerFrame
            if owner and owner.auiSkinned == false then return end
            KillShadows(self, owner)
            KillShadows(self.Holder, owner)
            KillShadows(self.ButtonIcon, owner)
            if self.auiMaskAllRegions then self:auiMaskAllRegions() end
        end)
        cb.auiShadowHooked = true
    end
    -- Unbenannte Kind-Frames mit Backdrop (z.B. Rahmen von Skin-Plugins) ebenfalls ausblenden
    for _, child in ipairs({ cb:GetChildren() }) do
        if child ~= cb.ButtonIcon and child ~= cb.customBorderFrame and child ~= cb.auiSmokeFrame
            and child ~= cb.auiTextHolder and child ~= cb.Holder
            and child.GetBackdrop and child:GetBackdrop() then
            SuppressFrame(child, frame)
        end
    end
    local _, ownerCfg = GetShapeCfg(GetUnitType(frame))
    local cbSmoke = ownerCfg and ownerCfg.powerSmoke
    if cbSmoke and not CASTBAR.outerSmoke then
        -- Kopie ohne Aussen-Rauch, die Einstellungen der Power-Leiste bleiben unberuehrt
        cbSmoke = {
            enable = cbSmoke.enable, alpha = cbSmoke.alpha, color = cbSmoke.color,
            outer = false, outerAlpha = cbSmoke.outerAlpha, outerColor = cbSmoke.outerColor,
        }
    end
    ApplyCastbarTexture(cb)
    ApplyCastbarColor(cb)
    local cbHeight = (frame.db and frame.db.castbar and frame.db.castbar.height) or cb:GetHeight()
    local cMask, cBorder = PickPowerShape(cbHeight)
    ApplyShapeToBar(cb, cMask, cBorder, BORDER_PAD.Power, false,
        CASTBAR.smoke and TEXTURES.PowerSmoke or nil, cbSmoke)

    -- Ebene ueber Smoke (+3) und Rahmen (+8) fuer Texte und Spark,
    -- sonst liegen sie unter dem Smoke-Overlay und werden abgedunkelt
    local holder = cb.auiTextHolder
    if not holder then
        holder = CreateFrame('Frame', nil, cb)
        holder:SetAllPoints(cb)
        cb.auiTextHolder = holder
    end
    holder:SetFrameLevel(cb:GetFrameLevel() + 9)

    for _, key in ipairs({ 'Text', 'Time' }) do
        local fs = cb[key]
        if fs and fs.SetParent and fs:GetParent() ~= holder then
            fs:SetParent(holder)
        end
    end

    -- Spark in Form schneiden (ueber dem Smoke), SafeZone/Latenz in der Castbar maskieren
    for _, key in ipairs({ 'Spark', 'Spark_' }) do
        local r = cb[key]
        if r and r.GetObjectType and r:GetObjectType() == 'Texture' then
            if r:GetParent() ~= holder then r:SetParent(holder) end
            local m = GetMaskOn(holder, cb, cb.customMaskPath or TEXTURES.PowerMask)
            if m then BindMaskToTexture(r, m) end
        end
    end
    -- Latenz (rot): lag bisher in der Castbar unter dem Smoke (+3) und wurde verdeckt.
    -- In die Ebene ueber dem Smoke heben und dort in Form schneiden.
    for _, key in ipairs({ 'SafeZone', 'LatencyTexture' }) do
        local r = cb[key]
        if r and r.GetObjectType and r:GetObjectType() == 'Texture' then
            if r:GetParent() ~= holder then r:SetParent(holder) end
            r:SetDrawLayer('ARTWORK', 2)
            local m = GetMaskOn(holder, cb, cb.customMaskPath or TEXTURES.PowerMask)
            if m then ForceBindMask(r, m) end
        end
    end

    -- Verzoegerung durch Treffer (Pushback): rotes Aufblitzen und "+0.5"
    if not cb.auiPushback then
        local pb = holder:CreateTexture(nil, 'ARTWORK', nil, 3)
        pb:SetAllPoints(cb)
        pb:SetColorTexture(1, 0.15, 0.1, 1)
        pb:SetAlpha(0)
        local ag = pb:CreateAnimationGroup()
        local a = ag:CreateAnimation('Alpha')
        a:SetFromAlpha(0.55); a:SetToAlpha(0); a:SetDuration(0.45); a:SetSmoothing('OUT')
        ag:SetScript('OnFinished', function() pb:SetAlpha(0) end)
        pb.anim = ag
        local txt = holder:CreateFontString(nil, 'OVERLAY')
        txt:FontTemplate(nil, 11, 'OUTLINE')
        txt:SetTextColor(1, 0.3, 0.25)
        txt:SetPoint('BOTTOMRIGHT', cb, 'TOPRIGHT', -4, 1)
        cb.auiPushback, cb.auiPushText = pb, txt

        local ev = CreateFrame('Frame', nil, cb)
        local function unitOf() local o = cb.auiOwnerFrame; return o and o.unit end
        local hideTimer
        ev:SetScript('OnEvent', function(_, event, unit)
            local u = unitOf()
            if not u or unit ~= u then return end
            if event == 'UNIT_SPELLCAST_DELAYED' or event == 'UNIT_SPELLCAST_CHANNEL_UPDATE' then
                C_Timer.After(0, function()
                    local d = cb.delay
                    if d and issecretvalue and issecretvalue(d) then d = nil end
                    pb:SetAlpha(0.55); pb.anim:Stop(); pb.anim:Play()
                    if d and d ~= 0 then
                        txt:SetText(string.format('%s%.1f', cb.channeling and '-' or '+', math.abs(d)))
                        txt:Show()
                        if hideTimer then hideTimer:Cancel() end
                        hideTimer = C_Timer.NewTimer(2, function() txt:Hide() end)
                    end
                end)
            else
                txt:Hide()
            end
        end)
        for _, e in ipairs({ 'UNIT_SPELLCAST_DELAYED', 'UNIT_SPELLCAST_CHANNEL_UPDATE', 'UNIT_SPELLCAST_START',
                             'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_STOP' }) do
            pcall(ev.RegisterEvent, ev, e)
        end
    end
    local pm = GetMaskOn(holder, cb, cb.customMaskPath or TEXTURES.PowerMask)
    if pm then ForceBindMask(cb.auiPushback, pm) end

    -- Alle Texturen der Castbar (Fuellung, Hintergrund, Shield, SafeZone ...) in Form schneiden.
    -- Laeuft hier und bei jedem Einblenden (Zauberbeginn), weil ElvUI die Fuellung neu setzt.
    function cb:auiMaskAllRegions()
        local m = self.customMask
        if not m then return end
        local fill = self:GetStatusBarTexture()
        if fill then ForceBindMask(fill, m) end
        for _, r in ipairs({ self:GetRegions() }) do
            if r ~= m and r.GetObjectType and r:GetObjectType() == 'Texture' then
                ForceBindMask(r, m)
            end
        end
    end
    cb:auiMaskAllRegions()
    if not cb.auiFillHooked then
        -- Farbwechsel (z.B. unterbrechbar/nicht unterbrechbar) und neue Texturen ebenfalls abfangen
        hooksecurefunc(cb, 'SetStatusBarColor', function(self)
            if not self.auiColorLock then ApplyCastbarColor(self) end
            if self.auiMaskAllRegions then self:auiMaskAllRegions() end
        end)
        hooksecurefunc(cb, 'SetStatusBarTexture', function(self)
            if not self.auiTexLock then ApplyCastbarTexture(self) end
            if self.auiMaskAllRegions then self:auiMaskAllRegions() end
        end)
        cb.auiFillHooked = true
    end
    if not cb.auiCastFixHooked then
        -- Forever faerbt die Fuellung teils direkt (ohne SetStatusBarColor) und setzt bei manchen
        -- Zaubern (Oeffnen, Aufheben) keinen Namen: nach jedem Zauberbeginn Farbe und Text nachziehen
        -- Name des Objekts, mit dem gerade interagiert wird (Kraut, Erz, Truhe ...): Tooltip des
        -- Weltobjekts unter der Maus oder das Soft-Interact-Ziel (Interaktionstaste)
        local function ObjectName()
            local tt = GameTooltip
            if tt and tt:IsShown() and not (tt.GetUnit and tt:GetUnit()) then
                local owner = tt:GetOwner()
                if owner == UIParent or owner == WorldFrame then
                    local l = _G.GameTooltipTextLeft1
                    local txt = l and l:GetText()
                    if type(txt) == 'string' and txt ~= '' and not (issecretvalue and issecretvalue(txt)) then return txt end
                end
            end
            local ok, n = pcall(UnitName, 'softinteract')
            if ok and type(n) == 'string' and n ~= '' and not (issecretvalue and issecretvalue(n)) then return n end
        end
        -- Interne (englische) Platzhalternamen wie "Opening - No Text" durch den Objektnamen bzw. eine
        -- Uebersetzung ersetzen - auch im deutschen Client liefert Forever diese Namen nur auf Englisch
        local INTERNAL = { ['opening'] = 'CAST_OPENING', ['opening - no text'] = 'CAST_OPENING',
                           ['pick up'] = 'CAST_PICKUP', ['picking up'] = 'CAST_PICKUP', ['collecting'] = 'CAST_COLLECTING',
                           ['gathering'] = 'CAST_COLLECTING', ['looting'] = 'CAST_LOOTING', ['searching'] = 'CAST_SEARCHING' }
        local function Readable(name)
            if type(name) ~= 'string' then return name end
            local base = name:gsub('%s*%-%s*[Nn]o%s*[Tt]ext%s*$', '')
            local key = INTERNAL[base:lower()] or INTERNAL[name:lower()]
            if not key and base == name then return name end          -- normaler (uebersetzter) Zaubername
            local obj = cb.auiCastObject or ObjectName()
            if obj then return obj end
            if key then return L[key] end
            return base ~= '' and base or name
        end
        local function Fix()
            if not cb:IsShown() then return end
            ApplyCastbarColor(cb)
            local t = cb.Text
            if t and t.GetText and t.SetText then
                local ok, txt = pcall(t.GetText, t)
                if ok and not (issecretvalue and issecretvalue(txt)) then
                    if txt == nil or txt == '' then
                        local unit = cb.auiOwnerFrame and cb.auiOwnerFrame.unit or 'player'
                        local ok2, name = pcall(UnitCastingInfo, unit)
                        if not (ok2 and name) then ok2, name = pcall(UnitChannelInfo, unit) end
                        if ok2 and type(name) == 'string' and not (issecretvalue and issecretvalue(name)) then t:SetText(Readable(name)) end
                    elseif type(txt) == 'string' then
                        local r = Readable(txt)
                        if r ~= txt then t:SetText(r) end
                    end
                end
            end
        end
        local ev = CreateFrame('Frame', nil, cb)
        for _, e in ipairs({ 'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_DELAYED' }) do
            pcall(ev.RegisterEvent, ev, e)
        end
        ev:SetScript('OnEvent', function(_, event, unit)
            local u = cb.auiOwnerFrame and cb.auiOwnerFrame.unit
            if u and unit ~= u then return end
            -- Objektnamen sofort beim Zauberbeginn merken (danach kann die Maus schon weg sein)
            if event == 'UNIT_SPELLCAST_START' or event == 'UNIT_SPELLCAST_CHANNEL_START' then
                cb.auiCastObject = (unit == 'player' or u == 'player') and ObjectName() or nil
            end
            C_Timer.After(0, Fix)
            C_Timer.After(0.05, Fix)
        end)
        cb:HookScript('OnShow', function() C_Timer.After(0, Fix) end)
        if cb.Text and cb.Text.SetText then
            hooksecurefunc(cb.Text, 'SetText', function(self, txt)
                if cb.auiTextLock or type(txt) ~= 'string' or (issecretvalue and issecretvalue(txt)) then return end
                local r = Readable(txt)
                if r ~= txt then cb.auiTextLock = true; self:SetText(r); cb.auiTextLock = nil end
            end)
        end
        local fill = cb:GetStatusBarTexture()
        if fill then
            hooksecurefunc(fill, 'SetVertexColor', function()
                if not cb.auiColorLock and CASTBAR.fillMode ~= 'ELVUI' then C_Timer.After(0, function() ApplyCastbarColor(cb) end) end
            end)
        end
        cb.auiCastFixHooked = true
    end

    -- ElvUI 16: ButtonIcon kann ein Frame oder direkt eine Textur sein. Masken und der Rahmen
    -- brauchen einen echten Frame, daher den Frame nehmen, in dem das Icon liegt.
    local function AsFrame(obj)
        if type(obj) ~= 'table' or not obj.GetObjectType then return nil end
        if obj.CreateTexture and obj.GetFrameLevel then return obj end   -- ist ein Frame
        return nil
    end
    local icon = cb.Icon
    if not (icon and icon.GetObjectType and icon:GetObjectType() == 'Texture') then
        local bi = cb.ButtonIcon
        icon = (bi and bi.GetObjectType and bi:GetObjectType() == 'Texture') and bi or nil
    end
    local btn = AsFrame(cb.ButtonIcon) or (icon and AsFrame(icon:GetParent()))

    if btn and icon and CASTBAR.iconShape then
        -- Icon abgeschraegt, eckiges Template weg, eigener Rahmen im Stil der Bars
        if btn ~= cb then ClearBackdrop(btn, frame) end
        local m = GetMaskOn(icon:GetParent(), icon, TEXTURES.IconMask)
        if m then BindMaskToTexture(icon, m) end

        local ib = cb.auiIconBorder
        if not ib then
            ib = CreateFrame('Frame', nil, btn)
            local t = ib:CreateTexture(nil, 'OVERLAY', nil, 7)
            t:SetAllPoints(ib)
            t:SetTexture(TEXTURES.IconBorder)
            ib.tex = t
            cb.auiIconBorder = ib
        end
        if ib:GetParent() ~= btn then ib:SetParent(btn) end
        ib:ClearAllPoints()
        ib:SetAllPoints(icon)
        ib:SetFrameLevel(btn:GetFrameLevel() + 2)
        ib:SetShown(icon:IsShown())
        if not icon.auiBorderHooked and icon.HookScript == nil then
            -- Texturen haben keine Skripte: Sichtbarkeit des Rahmens an die des Icons koppeln
            hooksecurefunc(icon, 'Show', function() if cb.auiIconBorder then cb.auiIconBorder:Show() end end)
            hooksecurefunc(icon, 'Hide', function() if cb.auiIconBorder then cb.auiIconBorder:Hide() end end)
            if icon.SetShown then hooksecurefunc(icon, 'SetShown', function(_, shown) if cb.auiIconBorder then cb.auiIconBorder:SetShown(shown and true or false) end end) end
            icon.auiBorderHooked = true
        end
    elseif btn and CASTBAR.hideIconBackdrop then
        if btn ~= cb then ClearBackdrop(btn, frame) end
        if cb.auiIconBorder then cb.auiIconBorder:Hide() end
    elseif cb.auiIconBorder then
        cb.auiIconBorder:Hide()
    end
end

function CustomShapes:UpdateClassBarShape(_, frame)
    if not frame or not frame.Health then return end
    if GetUnitType(frame) ~= 'player' then return end
    self:StylePlayerClassBar(frame)
    self:UpdateAdditionalPowerShape(frame)
    self:UpdateHealthShape(nil, frame)
end

local function StyleGroupHeaderChildren(self, header)
    if not header then return end

    if header.groups then
        for _, group in pairs(header.groups) do
            if group and group.GetChildren then
                for _, child in pairs({ group:GetChildren() }) do
                    if child and child.Health then
                        KillExtraGlows(child)
                        self:UpdateHealthShape(nil, child)
                        self:UpdatePowerShape(nil, child)
                        self:UpdateCastbarShape(nil, child)
                    end
                end
            end
        end
    end

    if header.GetChildren then
        for _, child in pairs({ header:GetChildren() }) do
            if child and child.Health then
                KillExtraGlows(child)
                self:UpdateHealthShape(nil, child)
                self:UpdatePowerShape(nil, child)
                self:UpdateCastbarShape(nil, child)
            elseif child and child.GetChildren then
                for _, subChild in pairs({ child:GetChildren() }) do
                    if subChild and subChild.Health then
                        KillExtraGlows(subChild)
                        self:UpdateHealthShape(nil, subChild)
                        self:UpdatePowerShape(nil, subChild)
                        self:UpdateCastbarShape(nil, subChild)
                    end
                end
            end
        end
    end
end

function CustomShapes:ApplyAllFrames()
    local standardUnits = {'player', 'target', 'targettarget', 'targettargettarget', 'focus', 'pet'}
    for _, unit in pairs(standardUnits) do
        local frame = UF[unit]
        if frame then
            KillExtraGlows(frame)
            self:UpdateHealthShape(nil, frame)
            self:UpdatePowerShape(nil, frame)
            self:UpdateCastbarShape(nil, frame)
            if unit == 'player' then
                self:StylePlayerClassBar(frame)
            end
        end
    end

    -- Arena- und Boss-Frames sind Einzel-Frames (UF.arena1.., UF.boss1..)
    for _, group in ipairs({ { 'arena', 5 }, { 'boss', 8 } }) do
        for i = 1, group[2] do
            local frame = UF[group[1] .. i]
            if frame and frame.Health then
                self:UpdateHealthShape(nil, frame)
                self:UpdateCastbarShape(nil, frame)
            end
        end
    end

    if UF.headers then
        for _, header in pairs(UF.headers) do
            StyleGroupHeaderChildren(self, header)
        end
    end
end

function CustomShapes:Initialize()
    SyncConfig()
    if not GetDB().enable then return end

    -- Profilwechsel / ElvUI-Update: Einstellungen neu laden und alles neu zeichnen
    hooksecurefunc(E, 'UpdateAll', function()
        SyncConfig()
        E:Delay(0.3, function() CustomShapes:ApplyAllFrames() end)
    end)

    if not E or not UF then return end

    if UF.Configure_HealthBar then
        self:SecureHook(UF, 'Configure_HealthBar', 'UpdateHealthShape')
    end
    if UF.Configure_Power then
        self:SecureHook(UF, 'Configure_Power', 'UpdatePowerShape')
    end
    if UF.Configure_ClassBar then
        self:SecureHook(UF, 'Configure_ClassBar', 'UpdateClassBarShape')
    end
    if UF.Configure_InfoPanel then
        self:SecureHook(UF, 'Configure_InfoPanel', function(_, frame)
            HideInfoPanelBackdrop(frame)
        end)
    end
    for _, fn in ipairs({ 'Configure_ThirdPower', 'Configure_AdditionalPower', 'Configure_ClassAdditional' }) do
        if UF[fn] then
            self:SecureHook(UF, fn, function(_, frame)
                if frame and GetUnitType(frame) == 'player' then CustomShapes:UpdateAdditionalPowerShape(frame) end
            end)
        end
    end
    if UF.Configure_Castbar then
        self:SecureHook(UF, 'Configure_Castbar', 'UpdateCastbarShape')
    end
    if UF.Configure_HealComm then
        self:SecureHook(UF, 'Configure_HealComm', 'UpdateHealCommShape')
    end
    if UF.Update_AllFrames then
        self:SecureHook(UF, 'Update_AllFrames', 'ApplyAllFrames')
    end

    local function DelayedApplyAll()
        E:Delay(0.2, function()
            CustomShapes:ApplyAllFrames()
        end)
        -- zweiter Durchlauf: ElvUI konfiguriert neue Gruppen-Buttons teils erst danach
        E:Delay(1.5, function()
            if not InCombatLockdown() then CustomShapes:ApplyAllFrames() end
        end)
    end
    self:RegisterEvent('GROUP_ROSTER_UPDATE', DelayedApplyAll)
    -- Rollen- und Arena-Spec-Wechsel beeinflussen "Nur Heiler"
    pcall(self.RegisterEvent, self, 'PLAYER_ROLES_ASSIGNED', DelayedApplyAll)
    pcall(self.RegisterEvent, self, 'ARENA_PREP_OPPONENT_SPECIALIZATIONS', DelayedApplyAll)
    pcall(self.RegisterEvent, self, 'ARENA_OPPONENT_UPDATE', DelayedApplyAll)

    -- Spec-Wechsel kann die Class Power ein-/ausblenden (z.B. Mage, Monk) -> Player-Frame neu bewerten
    local function RefreshPlayer()
        E:Delay(0.3, function()
            local frame = UF.player
            if frame and frame.Health then
                CustomShapes:UpdateHealthShape(nil, frame)
                CustomShapes:UpdatePowerShape(nil, frame)
            end
        end)
    end
    self:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED', RefreshPlayer)
    self:RegisterEvent('PLAYER_TALENT_UPDATE', RefreshPlayer)

    E:Delay(0.5, function()
        CustomShapes:ApplyAllFrames()
    end)
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Unitframes
--==========================================================================--
local function Refresh(full)
    SyncConfig()
    if not GetDB().enable or InCombatLockdown() then return end
    if full and UF.Update_AllFrames then
        UF:Update_AllFrames()   -- ElvUI baut die Frames neu auf, unsere Hooks laufen danach
    else
        CustomShapes:ApplyAllFrames()
    end
end

local BuildUnitOptions

local UNIT_OPTION_LIST = {
    -- Einzel-Frames
    { key = 'player',             name = PLAYER or L['Player'],    cat = 'single' },
    { key = 'target',             name = TARGET or L['Target'],    cat = 'single' },
    { key = 'targettarget',       name = L['Target of Target'], cat = 'single' },
    { key = 'targettargettarget', name = L['Target of Target of Target'], cat = 'single' },
    { key = 'focus',              name = FOCUS or L['Focus'],      cat = 'single' },
    { key = 'pet',                name = PET or L['Pet'],          cat = 'single' },
    -- Gruppen-Frames
    { key = 'party',              name = PARTY or L['Party'],      cat = 'group', power = true },
    { key = 'raid1',              name = (RAID or L['Raid']) .. ' 1', cat = 'group', power = true },
    { key = 'raid2',              name = (RAID or L['Raid']) .. ' 2', cat = 'group', power = true },
    { key = 'raid3',              name = (RAID or L['Raid']) .. ' 3', cat = 'group', power = true },
    { key = 'raidpet',            name = L['Raid Pets'], cat = 'group' },
    { key = 'tank',               name = L['Tanks'], cat = 'group', power = true },
    { key = 'assist',             name = L['Assists'], cat = 'group', power = true },
    { key = 'arena',              name = ARENA or L['Arena'],      cat = 'group', power = true },
    { key = 'boss',               name = BOSS or L['Boss'],        cat = 'group' },
}

local STYLE_VALUES = {
    large   = L['Large (health + detached power)'],
    compact = L['Compact (single bar)'],
    raid    = RAID or L['Raid'],
}

local POWER_VALUES = {
    style  = L['Like style'],
    all    = L['Show all'],
    none   = L['Show none'],
    healer = L['Healers only'],
}

local function CopyTable(t)
    if type(t) ~= 'table' then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = CopyTable(v) end
    return c
end

BuildUnitOptions = function(Off, cat)
    local args = {}
    local catName = (cat == 'single') and L['Single Frames'] or L['Group Frames']

    for i, entry in ipairs(UNIT_OPTION_LIST) do
        if entry.cat == cat then
            local key = entry.key
            local function U() return GetDB().units[key] end
            local function NotSkinned() return Off() or not U().skin end

            -- Smoke-Optionen fuer ein Feld ('smoke' = Health, 'powerSmoke' = Power)
            local function SmokeTab(order, title, field, note)
                local function S() return U()[field] end
                local function NoInner() return NotSkinned() or not S().enable end
                local function NoOuter() return NotSkinned() or not S().outer end
                local function SmokeColor(o, name, colorField, classField, disabledFn)
                    return {
                        order = o, type = 'color', name = name, hasAlpha = false,
                        disabled = function() return disabledFn() or S()[classField] end,
                        get = function() local c = S()[colorField]; return c.r, c.g, c.b, 1 end,
                        set = function(_, r, g, b) local c = S()[colorField]; c.r, c.g, c.b = r, g, b; Refresh() end,
                    }
                end
                local function GradientModes()
                    return { DARK = L['Darker shade'], CUSTOM = L['Custom color'], CLASS = L['Own class color'], UNIT = L['Unit class / reaction'] }
                end
                local function GradientDirs()
                    return { VERTICAL = L['Vertical (bottom to top)'], HORIZONTAL = L['Horizontal (left to right)'] }
                end
                local getter = function(info) return S()[info[#info]] end
                local setter = function(info, value) S()[info[#info]] = value; Refresh() end

                return {
                    order = order, type = 'group', name = title, disabled = NotSkinned,
                    args = {
                        note = note and { order = 0, type = 'description', name = note .. '\n', width = 'full' } or nil,
                        inner = {
                            order = 1, type = 'group', name = L['Inner (on the bar)'], guiInline = true,
                            get = getter, set = setter,
                            args = {
                                enable     = { order = 1, type = 'toggle', name = L['Show'] },
                                alpha      = { order = 2, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true, disabled = NoInner },
                                classColor = { order = 3, type = 'toggle', name = L['Class color'], disabled = NoInner },
                                color      = SmokeColor(4, L['Color'], 'color', 'classColor', NoInner),
                                gradient   = { order = 5, type = 'toggle', name = L['Gradient'], disabled = NoInner,
                                               desc = L['Blend the smoke into a second color.'] },
                                gradientMode = { order = 6, type = 'select', name = L['Second color'],
                                               values = GradientModes, disabled = function() return NoInner() or not S().gradient end },
                                color2     = { order = 7, type = 'color', name = L['Color'] .. ' 2', hasAlpha = false,
                                               disabled = function() return NoInner() or not S().gradient or S().gradientMode ~= 'CUSTOM' end,
                                               get = function() local c = S().color2 or {}; return c.r or 1, c.g or 1, c.b or 1, 1 end,
                                               set = function(_, r, g, b) S().color2 = { r = r, g = g, b = b }; Refresh() end },
                                gradientDir = { order = 8, type = 'select', name = L['Direction'],
                                               values = GradientDirs, disabled = function() return NoInner() or not S().gradient end },
                            },
                        },
                        outer = {
                            order = 2, type = 'group', name = L['Outer (around the border)'], guiInline = true,
                            get = getter, set = setter,
                            args = {
                                outer           = { order = 1, type = 'toggle', name = L['Show'] },
                                outerAlpha      = { order = 2, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true, disabled = NoOuter },
                                outerClassColor = { order = 3, type = 'toggle', name = L['Class color'], disabled = NoOuter },
                                outerColor      = SmokeColor(4, L['Color'], 'outerColor', 'outerClassColor', NoOuter),
                                outerGradient   = { order = 5, type = 'toggle', name = L['Gradient'], disabled = NoOuter,
                                                    desc = L['Blend the smoke into a second color.'] },
                                outerGradientMode = { order = 6, type = 'select', name = L['Second color'],
                                                    values = GradientModes, disabled = function() return NoOuter() or not S().outerGradient end },
                                outerColor2     = { order = 7, type = 'color', name = L['Color'] .. ' 2', hasAlpha = false,
                                                    disabled = function() return NoOuter() or not S().outerGradient or S().outerGradientMode ~= 'CUSTOM' end,
                                                    get = function() local c = S().outerColor2 or {}; return c.r or 1, c.g or 1, c.b or 1, 1 end,
                                                    set = function(_, r, g, b) S().outerColor2 = { r = r, g = g, b = b }; Refresh() end },
                                outerGradientDir = { order = 8, type = 'select', name = L['Direction'],
                                                    values = GradientDirs, disabled = function() return NoOuter() or not S().outerGradient end },
                            },
                        },
                        reset = {
                            order = 3, type = 'execute', name = L['Reset'],
                            func = function()
                                U()[field] = CopyTable(P.AUI.unitframes.units[key][field])
                                Refresh()
                            end,
                        },
                        copyCat = {
                            order = 4, type = 'execute', name = L['Apply to all %s']:format(catName),
                            desc = L['Copies these settings to the same bar of all %s.']:format(catName),
                            func = function()
                                for _, other in ipairs(UNIT_OPTION_LIST) do
                                    if other.cat == cat and other.key ~= key then
                                        GetDB().units[other.key][field] = CopyTable(S())
                                    end
                                end
                                Refresh()
                            end,
                        },
                        copyOther = {
                            order = 5, type = 'execute',
                            name = (field == 'smoke') and L['Copy to power bar'] or L['Copy to health bar'],
                            func = function()
                                local target = (field == 'smoke') and 'powerSmoke' or 'smoke'
                                U()[target] = CopyTable(S())
                                Refresh()
                            end,
                        },
                    },
                }
            end

            local general = {
                skin = {
                    order = 1, type = 'toggle', name = L['Skin'], width = 'full',
                    desc = L['Apply A-UI shape, border and smoke to these frames. Disabling requires a UI reload.'],
                    get = function() return U().skin end,
                    set = function(_, value)
                        U().skin = value
                        if value then Refresh(true) else SyncConfig(); E:StaticPopup_Show('CONFIG_RL') end
                    end,
                },
                style = {
                    order = 2, type = 'select', name = L['Style'], width = 'double', disabled = NotSkinned,
                    values = STYLE_VALUES,
                    get = function() return U().style end,
                    set = function(_, value) U().style = value; Refresh(true) end,
                },
            }
            if entry.power then
                general.power = {
                    order = 3, type = 'select', name = L['Power bars'], width = 'double', disabled = NotSkinned,
                    desc = L['POWER_MODE_DESC'],
                    values = POWER_VALUES,
                    sorting = { 'style', 'all', 'none', 'healer' },
                    get = function() return U().power or 'style' end,
                    set = function(_, value) U().power = value; Refresh(true) end,
                }
            end

            args[key] = {
                order = i, type = 'group', name = entry.name, childGroups = 'tab',
                args = {
                    general     = { order = 1, type = 'group', name = L['General'], args = general },
                    smokeHealth = SmokeTab(2, L['Smoke Health'], 'smoke'),
                    smokePower  = SmokeTab(3, L['Smoke Power'], 'powerSmoke',
                        L['Applies to the detached power bar and the castbar of this unit.']),
                },
            }
        end
    end
    return args
end

function CustomShapes:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end

    local function Sub(sub)
        return function(info) return GetDB()[sub][info[#info]] end,
               function(info, value) GetDB()[sub][info[#info]] = value; Refresh() end
    end

    local function ColorOpt(order, name, sub, key, hasAlpha, disabled)
        return {
            order = order, type = 'color', name = name, hasAlpha = hasAlpha, disabled = disabled,
            get = function()
                local t = GetDB()[sub][key]
                return t.r, t.g, t.b, t.a or 1
            end,
            set = function(_, r, g, b, a)
                local t = GetDB()[sub][key]
                t.r, t.g, t.b = r, g, b
                if hasAlpha then t.a = a end
                Refresh()
            end,
        }
    end

    local function Off() return not GetDB().enable end

    local powerGet, powerSet = Sub('power')
    local hlGet, hlSet       = Sub('highlight')
    local cbGet, cbSet       = Sub('castbar')
    local rbGet, rbSet       = Sub('raidBorder')

    local classBarOptions = {
                order = 4, type = 'group', name = L['Class Bar'], disabled = Off,
                get = function(info) return GetDB()[info[#info]] end,
                set = function(info, value) GetDB()[info[#info]] = value; Refresh() end,
                args = {
                    notched = {
                        order = 2, type = 'toggle', name = L['Notched shape (player)'], width = 'full', disabled = Off,
                        desc = L['Notch in the player frame for the class resource. Only applies to classes/specs with a class power.'],
                    },
                    pocket = {
                        order = 2.2, type = 'group', name = L['Notch background'], guiInline = true,
                        disabled = function() return Off() or not GetDB().notched end,
                        get = function(info) return GetDB().pocket[info[#info]] end,
                        set = function(info, value) GetDB().pocket[info[#info]] = value; Refresh() end,
                        args = {
                            enable = { order = 1, type = 'toggle', name = L['Show'], desc = L['Fills the notch behind the class bar like a recessed slot.'] },
                            line   = {
                                order = 2, type = 'toggle', name = L['Close top'],
                                desc = L['Extends the top border line across the notch.'],
                                disabled = function() return Off() or not GetDB().notched or not GetDB().pocket.enable end,
                            },
                            alpha  = {
                                order = 3, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                disabled = function() return Off() or not GetDB().notched or not GetDB().pocket.enable end,
                            },
                            color  = ColorOpt(4, L['Color'], 'pocket', 'color', false,
                                function() return Off() or not GetDB().notched or not GetDB().pocket.enable end),
                            smoke  = {
                                order = 5, type = 'toggle', name = L['Smoke in the slot'],
                                disabled = function() return Off() or not GetDB().notched or not GetDB().pocket.enable end,
                            },
                            smokeAlpha = {
                                order = 6, type = 'range', name = L['Smoke opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                disabled = function() local d = GetDB().pocket; return Off() or not GetDB().notched or not d.enable or not d.smoke end,
                            },
                            smokeColor = ColorOpt(7, L['Smoke color'], 'pocket', 'smokeColor', false,
                                function() local d = GetDB().pocket; return Off() or not GetDB().notched or not d.enable or not d.smoke end),
                        },
                    },
                    thirdPowerBg = {
                        order = 2.4, type = 'group', name = L['Additional power background'], guiInline = true,
                        get = function(info) return GetDB().thirdPowerBg[info[#info]] end,
                        set = function(info, value) GetDB().thirdPowerBg[info[#info]] = value; Refresh() end,
                        args = {
                            enable = { order = 1, type = 'toggle', name = L['Show'],
                                       desc = L['Background in the bar shape for the additional power (e.g. mana, Ebon Might).'] },
                            alpha  = { order = 2, type = 'range', name = L['Opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                       disabled = function() return Off() or not GetDB().thirdPowerBg.enable end },
                            color  = ColorOpt(3, L['Color'], 'thirdPowerBg', 'color', false,
                                       function() return Off() or not GetDB().thirdPowerBg.enable end),
                            matchTexture = { order = 4, type = 'toggle', name = L['Fill like power bar'],
                                       desc = L['Uses the same bar texture as the power bar.'] },
                            capMode = { order = 5, type = 'toggle', name = L['">" shape on the right (player)'],
                                       desc = L['Shows the additional power of the player as a ">" shaped cap docked to the right tip of the frame. It fills from bottom to top.'] },
                            capScale = { order = 6, type = 'range', name = L['Cap size'], min = 0.72, max = 1.2, step = 0.01,
                                       disabled = function() return Off() or not GetDB().thirdPowerBg.capMode end },
                        },
                    },
                    classGlow = {
                        order = 2.3, type = 'group', name = L['Class power effects'], guiInline = true,
                        disabled = function() return Off() or not GetDB().notched end,
                        get = function(info) return GetDB().classGlow[info[#info]] end,
                        set = function(info, value) GetDB().classGlow[info[#info]] = value; Refresh() end,
                        args = {
                            enable = { order = 1, type = 'toggle', name = L['Enable'], width = 'full', desc = L['Soft glow and rising smoke above full class bar segments.'] },
                            smoke  = {
                                order = 1.1, type = 'toggle', name = L['Rising smoke'],
                                disabled = function() return Off() or not GetDB().notched or not GetDB().classGlow.enable end,
                            },
                            halo   = {
                                order = 1.2, type = 'toggle', name = L['Glow around segment'],
                                disabled = function() return Off() or not GetDB().notched or not GetDB().classGlow.enable end,
                            },
                            alpha  = {
                                order = 2, type = 'range', name = L['Strength'], min = 0.1, max = 1, step = 0.05, isPercent = true,
                                disabled = function() return Off() or not GetDB().notched or not GetDB().classGlow.enable end,
                            },
                            useBarColor = {
                                order = 3, type = 'toggle', name = L['Resource color'],
                                disabled = function() return Off() or not GetDB().notched or not GetDB().classGlow.enable end,
                            },
                            color = ColorOpt(4, L['Custom color'], 'classGlow', 'color', false,
                                function() local d = GetDB().classGlow; return Off() or not GetDB().notched or not d.enable or d.useBarColor end),
                        },
                    },
                },
            }

    -- Klassenleiste als eigener Reiter beim Spieler (Einzel-Frames -> Spieler)
    local singleArgs = BuildUnitOptions(Off, 'single')
    if singleArgs.player and singleArgs.player.args then
        singleArgs.player.args.classbar = classBarOptions
    end

    E.Options.args.AUI.args.unitframes = {
        order = 5, type = 'group', name = L['Unitframes'], childGroups = 'tab',
        args = {
            intro = {
                order = 0, type = 'description', width = 'full',
                name = L['UF_INTRO'] .. '\n',
            },

            general = {
                order = 1, type = 'group', name = L['General'],
                get = function(info) return GetDB()[info[#info]] end,
                set = function(info, value) GetDB()[info[#info]] = value; Refresh() end,
                args = {
                    enable = {
                        order = 1, type = 'toggle', name = L['Enable'], width = 'full',
                        desc = L['Turns all A-UI unitframe shapes on or off. Requires a UI reload.'],
                        set = function(_, value)
                            GetDB().enable = value
                            E:StaticPopup_Show('CONFIG_RL')
                        end,
                    },
                    smokeAnim = {
                        order = 2.42, type = 'group', name = L['Smoke animation'], guiInline = true, disabled = Off,
                        get = function(info) return GetDB().smokeAnim[info[#info]] end,
                        set = function(info, value) GetDB().smokeAnim[info[#info]] = value; Refresh() end,
                        args = {
                            mode  = { order = 1, type = 'select', name = L['Mode'],
                                      desc = L['SMOKEANIM_DESC'],
                                      values = function() return { static = L['Fixed'], drift = L['Resource-friendly'], flip = L['Smokey'] } end,
                                      sorting = { 'static', 'drift', 'flip' } },
                            speed = { order = 2, type = 'range', name = L['Speed'], min = 0.25, max = 3, step = 0.05, isPercent = true,
                                      disabled = function() return Off() or GetDB().smokeAnim.mode == 'static' end },
                        },
                    },
                    roleIcons = {
                        order = 2.43, type = 'group', name = L['Role & leader icons'], guiInline = true, disabled = Off,
                        get = function(info) return GetDB().roleIcons[info[#info]] end,
                        set = function(info, value) GetDB().roleIcons[info[#info]] = value; Refresh() end,
                        args = {
                            enable = { order = 1, type = 'toggle', name = L['A-UI role icons'], desc = L['Tank, healer and damage icons in A-UI style for party and raid frames.'] },
                            leader = { order = 2, type = 'toggle', name = L['A-UI leader icons'], desc = L['Crown for the group leader, star for assistants.'] },
                            combat = { order = 3, type = 'toggle', name = L['A-UI combat icon'], desc = L['Crossed swords in A-UI style instead of the ElvUI combat icon. Turning it off requires a UI reload.'] },
                            combatPulse = { order = 4, type = 'toggle', name = L['Pulse in combat'],
                                            disabled = function() return Off() or not GetDB().roleIcons.combat end },
                            combatSize = { order = 5, type = 'range', name = L['Combat icon size'],
                                           desc = L['0 = size from the ElvUI unit frame settings.'], min = 0, max = 64, step = 1 },
                        },
                    },
                    classification = {
                        order = 2.44, type = 'group', name = L['Elite / rare indicator'], guiInline = true, disabled = Off,
                        get = function(info) return GetDB().classification[info[#info]] end,
                        set = function(info, value) GetDB().classification[info[#info]] = value; Refresh() end,
                        args = {
                            enable = { order = 1, type = 'toggle', name = L['Show (target)'], desc = L['Badge for elite, rare, rare elite and boss enemies.'] },
                            focus  = { order = 2, type = 'toggle', name = L['Also on focus'], disabled = function() return Off() or not GetDB().classification.enable end },
                            style  = { order = 2.1, type = 'select', name = L['Display'],
                                       values = function() return { cap = L['Frame extension'], badge = L['Badge'], both = L['Both'] } end,
                                       disabled = function() return Off() or not GetDB().classification.enable end },
                            side   = { order = 2.2, type = 'select', name = L['Extension side'],
                                       values = function() return { RIGHT = L['Right'], LEFT = L['Left'] } end,
                                       disabled = function() local d = GetDB().classification; return Off() or not d.enable or d.style == 'badge' end },
                            capScale = { order = 2.25, type = 'range', name = L['Extension size'], min = 0.72, max = 1.3, step = 0.01, isPercent = true,
                                       disabled = function() local d = GetDB().classification; return Off() or not d.enable or d.style == 'badge' end },
                            pvp = { order = 2.31, type = 'toggle', name = L['PvP-flagged enemies'],
                                    desc = L['Marks players and NPCs with an active PvP flag (faction color or purple for free-for-all). For NPCs, elite/rare/boss takes priority.'],
                                    disabled = function() return Off() or not GetDB().classification.enable end },
                            pvpFriendly = { order = 2.32, type = 'toggle', name = L['Also friendly players'],
                                    disabled = function() local d = GetDB().classification; return Off() or not d.enable or not d.pvp end },
                            pvpFaction = { order = 2.33, type = 'toggle', name = L['Faction colors'],
                                    disabled = function() local d = GetDB().classification; return Off() or not d.enable or not d.pvp end },
                            pvpSelf = { order = 2.34, type = 'toggle', name = L['Own PvP flag (player frame)'],
                                    disabled = function() local d = GetDB().classification; return Off() or not d.enable or not d.pvp end },
                            playerSide = { order = 2.35, type = 'select', name = L['Side on player frame'],
                                    values = function() return { RIGHT = L['Right'], LEFT = L['Left'] } end,
                                    disabled = function() local d = GetDB().classification; return Off() or not d.enable or not d.pvp or not d.pvpSelf end },
                            hideElvPvP = { order = 2.36, type = 'toggle', name = L['Hide ElvUI PvP icon'],
                                    disabled = function() local d = GetDB().classification; return Off() or not d.enable or not d.pvp or not d.pvpSelf end },
                            smokeAlpha = { order = 2.3, type = 'range', name = L['Smoke opacity'], min = 0, max = 1, step = 0.05, isPercent = true,
                                       disabled = function() local d = GetDB().classification; return Off() or not d.enable or d.style == 'badge' end },
                            point  = { order = 3, type = 'select', name = L['Position'],
                                       values = function() return { TOPLEFT = L['Top left'], TOP = L['Top'], TOPRIGHT = L['Top right'] } end,
                                       disabled = function() return Off() or not GetDB().classification.enable end },
                            x      = { order = 4, type = 'range', name = L['X offset'], min = -100, max = 100, step = 1, disabled = function() return Off() or not GetDB().classification.enable end },
                            y      = { order = 5, type = 'range', name = L['Y offset'], min = -50, max = 50, step = 1, disabled = function() return Off() or not GetDB().classification.enable end },
                            width  = { order = 6, type = 'range', name = L['Width (px)'], min = 30, max = 160, step = 1, disabled = function() return Off() or not GetDB().classification.enable end },
                            height = { order = 7, type = 'range', name = L['Height (px)'], min = 8, max = 30, step = 1, disabled = function() return Off() or not GetDB().classification.enable end },
                            fontSize = { order = 8, type = 'range', name = L['Font size'], min = 6, max = 18, step = 1, disabled = function() return Off() or not GetDB().classification.enable end },
                        },
                    },
                    restIcon = {
                        order = 2.45, type = 'group', name = L['Rest icon'], guiInline = true, disabled = Off,
                        get = function(info) return GetDB().restIcon[info[#info]] end,
                        set = function(info, value) GetDB().restIcon[info[#info]] = value; Refresh() end,
                        args = {
                            enable     = { order = 1, type = 'toggle', name = L['Animated zZZ'], desc = L['Replaces the ElvUI rest icon with an animated "z Z Z".'] },
                            size       = { order = 2, type = 'range', name = L['Size'], min = 8, max = 40, step = 1,
                                           disabled = function() return Off() or not GetDB().restIcon.enable end },
                            classColor = { order = 3, type = 'toggle', name = L['Class color'],
                                           disabled = function() return Off() or not GetDB().restIcon.enable end },
                            color      = ColorOpt(4, L['Color'], 'restIcon', 'color', false,
                                           function() local d = GetDB().restIcon; return Off() or not d.enable or d.classColor end),
                        },
                    },
                    threat = {
                        order = 2.5, type = 'group', name = L['Threat display'], guiInline = true, disabled = Off,
                        get = function(info) return GetDB().threat[info[#info]] end,
                        set = function(info, value) GetDB().threat[info[#info]] = value; Refresh() end,
                        args = {
                            enable = {
                                order = 1, type = 'toggle', name = L['Threat ring around the shape'],
                                desc = L['THREAT_RING_DESC'],
                            },
                            size = {
                                order = 2, type = 'range', name = L['Width (pixels)'], min = 1, max = 8, step = 1,
                                disabled = function() return Off() or not GetDB().threat.enable end,
                            },
                            scope = {
                                order = 2.5, type = 'select', name = L['Show on'],
                                disabled = function() return Off() or not GetDB().threat.enable end,
                                values = { player = L['Own player frame only'], all = L['All frames'] },
                            },
                            test = {
                                order = 3, type = 'toggle', name = L['Test mode'],
                                desc = L['Shows the ring permanently in red to check shape and width without threat.'],
                            },
                        },
                    },
                    power = {
                        order = 3, type = 'group', name = L['Detached power bar'], guiInline = true, disabled = Off,
                        get = powerGet, set = powerSet,
                        args = {
                            widthPct = { order = 1, type = 'range', name = L['Width (% of health bar)'], min = 20, max = 100, step = 1 },
                            yOffset  = { order = 2, type = 'range', name = L['Vertical offset'], min = -20, max = 20, step = 1 },
                            thinHeight = {
                                order = 3, type = 'range', name = L['Slim shape up to height (px)'], min = 0, max = 30, step = 1,
                                desc = L['Power bars and castbars up to this height use a dedicated slimmer shape with a crisper border. 0 = off.'],
                                get = function() return GetDB().thinHeight end,
                                set = function(_, v) GetDB().thinHeight = v; Refresh(true) end,
                            },
                        },
                    },
                },
            },

            single = {
                order = 2, type = 'group', name = L['Single Frames'], disabled = Off, childGroups = 'tree',
                args = singleArgs,
            },

            group = {
                order = 3, type = 'group', name = L['Group Frames'], disabled = Off, childGroups = 'tree',
                args = BuildUnitOptions(Off, 'group'),
            },

            highlight = {
                order = 4, type = 'group', name = L['Mouseover'], disabled = Off,
                get = hlGet, set = hlSet,
                args = {
                    enable   = { order = 1, type = 'toggle', name = L['Mouseover highlight'], width = 'full' },
                    alpha    = {
                        order = 2, type = 'range', name = L['Strength'], min = 0.05, max = 1, step = 0.05, isPercent = true,
                        disabled = function() return Off() or not GetDB().highlight.enable end,
                    },
                    useElvUI = {
                        order = 3, type = 'toggle', name = L['Use ElvUI color'], width = 'full',
                        desc = L['Uses the ElvUI color: UnitFrames -> Colors -> Frame Glow -> Mouseover.'],
                        disabled = function() return Off() or not GetDB().highlight.enable end,
                    },
                    color = ColorOpt(4, L['Custom color'], 'highlight', 'color', false,
                        function() local h = GetDB().highlight; return Off() or not h.enable or h.useElvUI end),
                },
            },

            castbar = {
                order = 5, type = 'group', name = L['Castbar'], disabled = Off,
                get = cbGet,
                set = function(info, value)
                    cbSet(info, value)
                    -- Ausschalten laesst sich nur per Reload sauber zuruecknehmen
                    if info[#info] == 'enable' and not value then E:StaticPopup_Show('CONFIG_RL') end
                end,
                args = {
                    enable = { order = 1, type = 'toggle', name = L['Castbar shape'], width = 'full', desc = L['Disabling requires a UI reload.'] },
                    smoke  = {
                        order = 2, type = 'toggle', name = L['Smoke on the castbar'], width = 'full',
                        disabled = function() return Off() or not GetDB().castbar.enable end,
                    },
                    outerSmoke = {
                        order = 2.5, type = 'toggle', name = L['Smoke around the border'], width = 'full',
                        desc = L['CASTBAR_OUTER_SMOKE_DESC'],
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or not c.smoke end,
                    },
                    iconShape = {
                        order = 3, type = 'toggle', name = L['Shaped spell icon'], width = 'full',
                        desc = L['Beveled icon with a border matching the bars instead of ElvUI\'s square border. Disabling requires a UI reload.'],
                        disabled = function() return Off() or not GetDB().castbar.enable end,
                    },
                    hideIconBackdrop = {
                        order = 4, type = 'toggle', name = L['Hide square border around spell icon'], width = 'full',
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or c.iconShape end,
                    },
                    fillMode = {
                        order = 4.5, type = 'select', name = L['Fill color'],
                        desc = L['Color of the castbar fill. Non-interruptible spells keep ElvUI\'s color.'],
                        values = function() return { ELVUI = L['As set in ElvUI'], CLASS = L['Class Color'], CLASS_GRADIENT = L['Class Gradient'], CUSTOM = L['Custom'], GRADIENT = L['Color Gradient'] } end,
                        disabled = function() return Off() or not GetDB().castbar.enable end,
                    },
                    fillColor = {
                        order = 4.6, type = 'color', hasAlpha = false,
                        name = function() return GetDB().castbar.fillMode == 'GRADIENT' and L['Color 1'] or L['Color'] end,
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or (c.fillMode ~= 'CUSTOM' and c.fillMode ~= 'GRADIENT') end,
                        get = function() local c = GetDB().castbar.fillColor or {}; return c.r or 0.09, c.g or 0.52, c.b or 0.84 end,
                        set = function(_, r, g, b) GetDB().castbar.fillColor = { r = r, g = g, b = b }; Refresh() end,
                    },
                    fillColor2 = {
                        order = 4.7, type = 'color', name = L['Color 2'], hasAlpha = false,
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or c.fillMode ~= 'GRADIENT' end,
                        get = function() local c = GetDB().castbar.fillColor2 or {}; return c.r or 0.45, c.g or 0.8, c.b or 1 end,
                        set = function(_, r, g, b) GetDB().castbar.fillColor2 = { r = r, g = g, b = b }; Refresh() end,
                    },
                    fillStrength = {
                        order = 4.8, type = 'range', name = L['Gradient strength'], min = 0, max = 0.9, step = 0.05, isPercent = true,
                        desc = L['How dark the start of the class gradient is.'],
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or c.fillMode ~= 'CLASS_GRADIENT' end,
                    },
                    ownTexture = {
                        order = 5, type = 'toggle', name = L['Own castbar texture'],
                        desc = L['Texture for fill and background of the castbar. Without this, the ElvUI texture is used (or ElvUI Norm if it no longer exists).'],
                        disabled = function() return Off() or not GetDB().castbar.enable end,
                    },
                    texture = {
                        order = 6, type = 'select', name = L['Texture'], dialogControl = 'LSM30_Statusbar',
                        values = function() return (AceGUIWidgetLSMlists and AceGUIWidgetLSMlists.statusbar) or {} end,
                        disabled = function() local c = GetDB().castbar; return Off() or not c.enable or not c.ownTexture end,
                    },
                },
            },

            raid = {
                order = 6, type = 'group', name = L['Raid border'], disabled = Off,
                get = rbGet, set = rbSet,
                args = {
                    mode = {
                        order = 1, type = 'select', name = L['Border type'], width = 'double',
                        values = { texture = L['Texture'], lines = L['Drawn lines'] },
                    },
                    lines = {
                        order = 2, type = 'group', name = L['Lines'], guiInline = true,
                        disabled = function() return Off() or GetDB().raidBorder.mode ~= 'lines' end,
                        args = {
                            colorMode = {
                                order = 1, type = 'select', name = L['Color'],
                                values = { elvui = L['ElvUI border color'], custom = L['Custom color'] },
                            },
                            color = ColorOpt(2, L['Custom color'], 'raidBorder', 'color', false,
                                function() local r = GetDB().raidBorder; return Off() or r.mode ~= 'lines' or r.colorMode ~= 'custom' end),
                            thickness        = { order = 3, type = 'range', name = L['Thickness (pixels)'], min = 1, max = 4, step = 1 },
                            outlineThickness = { order = 4, type = 'range', name = L['Outline (pixels per side)'], min = 0, max = 3, step = 1 },
                            outlineColor = ColorOpt(5, L['Outline color'], 'raidBorder', 'outlineColor', true,
                                function() local r = GetDB().raidBorder; return Off() or r.mode ~= 'lines' or (r.outlineThickness or 0) == 0 end),
                        },
                    },
                },
            },
        },
    }
end

-- In das bestehende A-UI Menue einhaengen. Core.lua registriert AUI.InsertOptions erst in
-- AUI:Initialize (nach dem Laden aller Dateien), daher reicht es, die Funktion hier zu erweitern.
do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiUFOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            CustomShapes:InsertOptions()
        end
        AUI.auiUFOptionsHooked = true
    end
end

--==========================================================================--
-- Diagnose: /auidebug
-- Maus auf einen Raid-Frame halten und /auidebug eingeben. Listet alle sichtbaren
-- Elemente, die am unteren Rand des Frames liegen (Kandidaten fuer die schwarze Linie).
--==========================================================================--
local function FindKey(parent, obj)
    if not parent then return nil end
    for k, v in pairs(parent) do
        if v == obj and type(k) == 'string' then return k end
    end
end

local function DescribeObj(obj, parent)
    local name = (obj.GetName and obj:GetName()) or FindKey(parent, obj) or (obj.GetDebugName and obj:GetDebugName()) or '?'
    local info = obj:GetObjectType()
    if obj.GetFrameLevel then
        info = info .. ' lvl=' .. obj:GetFrameLevel()
    elseif obj.GetDrawLayer then
        local layer, sub = obj:GetDrawLayer()
        info = info .. ' ' .. tostring(layer) .. ':' .. tostring(sub)
    end
    if obj.GetTexture then
        local tex = obj:GetTexture()
        if tex then info = info .. ' tex=' .. tostring(tex) end
    end
    if obj.GetVertexColor then
        local r, g, b, al = obj:GetVertexColor()
        if r then info = info .. string.format(' col=%.2f,%.2f,%.2f,%.2f', r, g, b, al or 1) end
    end
    return name, info
end

local function FindUnitButton()
    local foci = GetMouseFoci and GetMouseFoci()
    local focus = (foci and foci[1]) or (GetMouseFocus and GetMouseFocus())
    while focus do
        if focus.Health then return focus end
        focus = focus.GetParent and focus:GetParent()
    end
    -- Fallback: ersten sichtbaren Raid-Button nehmen
    for r = 1, 3 do
        for g = 1, 8 do
            for i = 1, 5 do
                local f = _G[string.format('ElvUF_Raid%dGroup%dUnitButton%d', r, g, i)]
                if f and f.Health and f:IsVisible() then return f end
            end
        end
    end
end

local function ScreenRect(obj)
    local l, b, w, h = obj:GetRect()
    if not l then return nil end
    local s = obj:GetEffectiveScale()
    return l * s, b * s, w * s, h * s
end

-- /auicast: Zustand der Spieler-Castbar (Textur, Sichtbarkeit) zur Fehlersuche
SLASH_AUICAST1 = '/auicast'
SlashCmdList.AUICAST = function()
    local f = _G.ElvUF_Player
    local cb = f and f.Castbar
    if not cb then print('|cff00ffd2A-UI:|r keine Spieler-Castbar') return end
    local LSM = E.Libs and E.Libs.LSM
    local name = E.db.unitframe and E.db.unitframe.statusbar
    print(string.format('|cff00ffd2A-UI Castbar:|r ElvUI-Textur=%s gueltig=%s, A-UI eigene=%s (%s)', tostring(name),
        tostring(LSM and name and LSM:IsValid('statusbar', name)), tostring(CASTBAR.ownTexture), tostring(CASTBAR.texture)))
    local fill = cb:GetStatusBarTexture()
    if fill then
        local r, g, b, a = fill:GetVertexColor()
        print(string.format('  Fuellung: tex=%s shown=%s alpha=%.2f farbe=%.2f/%.2f/%.2f/%.2f layer=%s masken=%d', tostring(fill:GetTexture()),
            tostring(fill:IsShown()), fill:GetAlpha(), r or 0, g or 0, b or 0, a or 0, tostring(fill:GetDrawLayer()), fill.GetNumMaskTextures and fill:GetNumMaskTextures() or -1))
    end
    if cb.bg then
        local r, g, b, a = cb.bg:GetVertexColor()
        print(string.format('  Hintergrund: tex=%s shown=%s alpha=%.2f farbe=%.2f/%.2f/%.2f/%.2f parent=%s', tostring(cb.bg:GetTexture()),
            tostring(cb.bg:IsShown()), cb.bg:GetAlpha(), r or 0, g or 0, b or 0, a or 0, tostring(cb.bg:GetParent() == cb)))
    end
    local t = cb.Text
    if t then
        local ok, txt = pcall(t.GetText, t)
        print(string.format('  Text: "%s" shown=%s sichtbar=%s alpha=%.2f parent=%s', tostring(ok and txt or '?'), tostring(t:IsShown()),
            tostring(t:IsVisible()), t:GetAlpha(), tostring(t:GetParent() and (t:GetParent():GetName() or 'A-UI-Ebene'))))
    end
    local ok, name, _, _, _, _, _, _, spellID = pcall(UnitCastingInfo, 'player')
    if not ok or not name then ok, name, _, _, _, _, _, spellID = pcall(UnitChannelInfo, 'player') end
    print(string.format('  Zauber laut Spiel: %s (ID %s), A-UI-Farbmodus=%s', tostring(name), tostring(spellID), tostring(CASTBAR.fillMode)))
    print(string.format('  Castbar alpha=%.2f, transparent (ElvUI)=%s', cb:GetAlpha(),
        tostring(E.db.unitframe and E.db.unitframe.colors and E.db.unitframe.colors.transparentCastbar)))
end

SLASH_AUIDEBUG1 = '/auidebug'
-- /auidebug cast: alles Sichtbare im Bereich der Spieler-Castbar auflisten
local AUI_OWN = {
    customBorderFrame = true, auiSmokeFrame = true, auiOuterSmoke = true, auiTextHolder = true,
    auiIconBorder = true, auiThreatRing = true, auiHighlightFrame = true,
}

local function DebugCastbar()
    local frame = UF.player
    local cb = frame and frame.Castbar
    if not cb then print('|cff00ffd2A-UI|r: ' .. L['No player castbar found.']) return end
    if not cb:IsVisible() then
        print('|cff00ffd2A-UI|r: ' .. L['The castbar is not visible right now. Enter this while casting (e.g. Hearthstone).'])
        return
    end

    local area = (cb.Holder and cb.Holder:IsVisible() and cb.Holder) or cb
    local al, ab, aw, ah = ScreenRect(area)
    local cl, cbt, cw, ch = ScreenRect(cb)
    -- Bereich: Holder + Castbar + Icon, etwas vergroessert
    local l, b = math.min(al, cl), math.min(ab, cbt)
    local r, t = math.max(al + aw, cl + cw), math.max(ab + ah, cbt + ch)
    if cb.ButtonIcon and cb.ButtonIcon:IsVisible() then
        local il, ib, iw, ih = ScreenRect(cb.ButtonIcon)
        if il then l, b, r, t = math.min(l, il), math.min(b, ib), math.max(r, il + iw), math.max(t, ib + ih) end
    end
    l, b, r, t = l - 4, b - 4, r + 4, t + 4
    print(string.format('|cff00ffd2A-UI|r ' .. L['Castbar area'] .. ' %.0fx%.0f  (Castbar %.0fx%.0f, Holder=%s, Icon=%s)',
        r - l, t - b, cw, ch, tostring(cb.Holder ~= nil), tostring(cb.ButtonIcon ~= nil)))

    local hits, seen = 0, {}
    local function describe(obj, parent, path)
        if seen[obj] or hits >= 45 then return end
        seen[obj] = true
        if not obj.IsVisible or not obj:IsVisible() then return end
        if obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() < 0.05 then return end
        local ol, ob, ow, oh = ScreenRect(obj)
        if not ol or ow < 1 or oh < 1 then return end
        if ol > r or ol + ow < l or ob > t or ob + oh < b then return end   -- ausserhalb

        local key = FindKey(parent, obj) or (obj.GetName and obj:GetName()) or '?'
        local own = AUI_OWN[key] and ' [A-UI]' or ''
        local info = obj:GetObjectType()
        if obj.GetFrameLevel then
            info = info .. ' lvl=' .. obj:GetFrameLevel()
            if obj.GetBackdrop and obj:GetBackdrop() then
                local br, bg, bb, ba = 0, 0, 0, 0
                if obj.GetBackdropColor then br, bg, bb, ba = obj:GetBackdropColor() end
                info = info .. string.format(' BACKDROP(%.2f,%.2f,%.2f,%.2f)', br or 0, bg or 0, bb or 0, ba or 0)
            end
        elseif obj.GetDrawLayer then
            local layer, sub = obj:GetDrawLayer()
            info = info .. ' ' .. tostring(layer) .. ':' .. tostring(sub)
            if obj.GetTexture then
                local tex = obj:GetTexture()
                if tex then info = info .. ' tex=' .. tostring(tex) end
            end
            if obj.GetVertexColor then
                local vr, vg, vb, va = obj:GetVertexColor()
                if vr then info = info .. string.format(' col=%.2f,%.2f,%.2f,%.2f', vr, vg, vb, va or 1) end
            end
        end
        hits = hits + 1
        print(string.format('  %s.%s%s  %s  %.0fx%.0f', path, key, own, info, ow, oh))
    end
    local function walk(f, path, depth)
        if depth > 5 or not f.GetChildren then return end
        if f.GetRegions then
            for _, reg in ipairs({ f:GetRegions() }) do describe(reg, f, path) end
        end
        for _, c in ipairs({ f:GetChildren() }) do
            describe(c, f, path)
            local key = FindKey(f, c) or (c.GetName and c:GetName()) or 'child'
            walk(c, path .. '.' .. key, depth + 1)
        end
    end
    -- Castbar selbst, ihr Eltern-Frame und dessen Geschwister (Holder/Icon koennen woanders haengen)
    describe(cb, cb:GetParent(), 'parent')
    walk(cb, 'Castbar', 0)
    local parent = cb:GetParent()
    if parent then walk(parent, 'parent', 0) end
    if cb.Holder and cb.Holder:GetParent() ~= cb then walk(cb.Holder, 'Holder', 0) end
    if hits == 0 then print('  ' .. L['Nothing found.']) end
end

SlashCmdList.AUIDEBUG = function(msg)
    if msg and msg:lower():match('^%s*cast') then
        DebugCastbar()
        return
    end
    local btn = FindUnitButton()
    if not btn then
        print('|cff00ffd2A-UI|r: ' .. L['Hover a raid frame and enter /auidebug again.'])
        return
    end
    local bl, bb, bw, bh = ScreenRect(btn)
    if not bl then return end
    print(string.format('|cff00ffd2A-UI|r Frame: %s (%s) %dx%d', btn:GetName() or '?', tostring(btn.unitframeType), bw, bh))

    local hits, seen = 0, {}
    local function check(obj, parent, path)
        if seen[obj] or hits >= 40 then return end
        seen[obj] = true
        if not obj.IsVisible or not obj:IsVisible() then return end
        if obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() < 0.05 then return end
        local l, b, w, h = ScreenRect(obj)
        if l and w > bw * 0.5 and b <= bb + 4 and (b + h) >= bb - 4 then
            local name, info = DescribeObj(obj, parent)
            hits = hits + 1
            print(string.format('  %s.%s  %s  y=%.1f h=%.1f w=%.1f', path, name, info, b - bb, h, w))
        end
    end
    local function walk(frame, path, depth)
        if depth > 6 then return end
        for _, r in ipairs({ frame:GetRegions() }) do check(r, frame, path) end
        for _, c in ipairs({ frame:GetChildren() }) do
            check(c, frame, path)
            local key = FindKey(frame, c) or (c.GetName and c:GetName()) or 'child'
            walk(c, path .. '.' .. key, depth + 1)
        end
    end
    walk(btn, 'btn', 0)
    -- Auch Geschwister-Frames pruefen (Elemente, die ans Header-Frame geparentet sind)
    local parent = btn:GetParent()
    if parent then
        for _, c in ipairs({ parent:GetChildren() }) do
            if c ~= btn and not c.Health then check(c, parent, 'header') end
        end
    end
    if hits == 0 then
        print('  ' .. L['Nothing found. Please use /fstack and hover the line.'])
    end
end

E:RegisterModule(CustomShapes:GetName())