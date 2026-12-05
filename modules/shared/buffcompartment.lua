--==========================================================================--
-- ElvUI_A-UI - Buff-Fach (v1.9 - Anzahl auch im Kampf aktuell)
-- Klappt ElvUIs Spieler-Buffs in ein dezentes Fach ein (aehnlich der Minimap-Button-Tasche):
--   * schmaler, halbtransparenter Griff am Buff-Bereich, Klick = auf/zu
--   * eingeklappt: Buffs ausgeblendet, auf Wunsch bleiben bald auslaufende sichtbar
--   * aufgeklappt: optional leichter Hintergrund, automatisches Zuklappen nach X Sekunden
-- Die Buff-Leiste ist ein geschuetzter Rahmen: im Kampf wird nur ueber die Deckkraft gearbeitet.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local BF = E:NewModule('AUI_BuffCompartment', 'AceEvent-3.0')

P.AUI = P.AUI or {}
P.AUI.buffFach = {
    enable       = true,
    open         = false,      -- zuletzt offen/zu (wird gemerkt)
    handleStyle  = 'BUTTON',   -- 'BUTTON' = Knopf neben den Buffs (Ausklappen), 'BAR' = schmale Leiste
    buttonSide   = 'RIGHT',    -- Knopf rechts oder links neben den Buffs
    buttonSize   = 0,          -- 0 = so gross wie ein Buff-Symbol
    handleSide   = 'BOTTOM',   -- Leiste unter oder ueber den Buffs
    handleHeight = 10,
    handleAlpha  = 0.6,        -- Deckkraft des Griffs ohne Maus
    handleHover  = 0.9,        -- ... mit Maus
    showCount    = true,       -- Anzahl der Buffs auf dem Griff
    bgAlpha      = 0,          -- Hintergrund hinter den Buffs, wenn offen (0 = keiner)
    showExpiring = true,       -- eingeklappt: bald auslaufende Buffs trotzdem zeigen
    expiringTime = 60,
    autoClose    = 0,          -- Sekunden bis zum Zuklappen (0 = nie)
    hoverOpen    = false,      -- aufklappen, solange die Maus ueber dem Griff/Fach ist
    showInCombat = true,       -- im Kampf Buffs immer zeigen
    arrowColor   = 'AUI',      -- Pfeil: 'AUI', 'CLASS', 'ELVUI', 'WHITE'
    countColor   = 'WHITE',    -- Zahl:  'AUI', 'CLASS', 'ELVUI', 'WHITE'
    border       = true,       -- Rahmen mit Farbverlauf (wie Alts, Minimap ...)
    borderMode   = 'CLASS_GRADIENT',
    borderOrientation = 'VERTICAL',
    borderInvert = false,
    bColor1      = { r = 0, g = 1, b = 0.82 },
    bColor2      = { r = 0, g = 0.3, b = 0.25 },
}

local CHEVRON = [[Interface\AddOns\ElvUI_A-UI\media\Textures\Chevron.tga]]

-- Farbe nach Modus: A-UI (Tuerkis), Klassenfarbe, ElvUI-Wertfarbe oder Weiss
local function ModeColor(mode)
    if mode == 'AUI' then return 0, 1, 0.82 end
    if mode == 'CLASS' then
        local cc = E:ClassColor(E.myclass, true)
        if cc then return cc.r, cc.g, cc.b end
    end
    if mode == 'ELVUI' then
        local c = E.media and E.media.rgbvaluecolor
        if c then return c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1 end
    end
    return 1, 1, 1
end

local function DB()
    E.db.AUI = E.db.AUI or {}
    local db = E.db.AUI.buffFach
    if type(db) ~= 'table' then db = {}; E.db.AUI.buffFach = db end
    if db.handleStyle == nil and db.handleAlpha == 0.25 then db.handleAlpha = 0.6 end   -- v1.0 war zu blass
    if not db.bgV16 then db.bgV16 = true; if db.bgAlpha == 0.3 then db.bgAlpha = 0 end end   -- Schatten hinter den Buffs war unerwuenscht
    for k, v in pairs(P.AUI.buffFach) do if db[k] == nil then db[k] = v end end
    return db
end

local header, handle, bg
local anchor   -- Bezugsrahmen: ElvUIs Buff-Mover (an die Buff-Leiste selbst darf in ElvUI 16 nichts angehaengt werden)
local hoverOpen = false
local closeAt

local function GetHeader()
    local A = E:GetModule('Auras', true)
    return (A and A.BuffFrame) or _G.ElvUIPlayerBuffs
end

local function IsSecret(v) return issecretvalue and issecretvalue(v) end

-- Einzelne Buff-Knoepfe, falls erreichbar. ElvUI 16 (Forever) liefert hier teils nur die Leiste
-- selbst - dann wird die ganze Leiste ein-/ausgeblendet (leere Liste).
local function AuraButtons()
    local list = {}
    if not header then return list end
    local t = header.buttons or header.active
    if type(t) == 'table' then
        for _, b in pairs(t) do
            if type(b) == 'table' and b ~= header and b.GetObjectType and b.SetAlpha then
                local ok, parent = pcall(b.GetParent, b)
                if ok and parent == header then list[#list + 1] = b end
            end
        end
        return list
    end
    for i = 1, 60 do
        local b = header.GetAttribute and header:GetAttribute('child' .. i)
        if not b then break end
        list[#list + 1] = b
    end
    return list
end

-- Restzeit eines Buff-Knopfs (nil = unbekannt/dauerhaft). Werte koennen im Kampf geheim sein.
local function TimeLeft(b)
    local now = GetTime()
    for _, k in ipairs({ 'expiration', 'endTime', 'expirationTime' }) do
        local v = b[k]
        if type(v) == 'number' and not (issecretvalue and issecretvalue(v)) and v > 0 then return v - now end
    end
    local t = b.timeLeft
    if type(t) == 'number' and not (issecretvalue and issecretvalue(t)) and t > 0 then return t end
    return nil
end

-- Im Kampf: eigener Zustand (combatOpen). Startwert bei Kampfbeginn: offen, wenn "Im Kampf immer zeigen"
-- an ist, sonst der bisherige Zustand. Klick auf den Knopf schaltet ihn um; nach dem Kampf gilt wieder db.open.
local inCombat = false
local combatOpen
local lastCount = 0
local function IsOpen()
    local db = DB()
    if inCombat and combatOpen ~= nil then return combatOpen or (db.hoverOpen and hoverOpen) end
    return db.open or (db.hoverOpen and hoverOpen)
end

local CountShownRaw
-- Anzahl der Buffs laut Spiel: nur die Zahl der Aura-Plaetze, keine Inhalte - das geht auch im Kampf
local function SlotCount()
    if C_UnitAuras and C_UnitAuras.GetAuraSlots then
        local ok, n = pcall(function() return select('#', C_UnitAuras.GetAuraSlots('player', 'HELPFUL')) - 1 end)
        if ok and type(n) == 'number' and n >= 0 then return n end
    end
    if UnitBuff then
        local n = 0
        for i = 1, 40 do
            local ok, cnt = pcall(function() return select('#', UnitBuff('player', i)) end)
            if not ok or not cnt or cnt == 0 then break end
            n = n + 1
        end
        return n
    end
    return nil
end

local slotOffset = 0   -- Unterschied ElvUI-Anzeige (gefilterte Buffs) zu den Aura-Plaetzen, ausserhalb des Kampfes gemessen
local function CountShown()
    local n = CountShownRaw()
    local slots = SlotCount()
    if n then
        if slots then slotOffset = n - slots end
        lastCount = n
        return n
    end
    -- im Kampf: Aura-Plaetze zaehlen und um ElvUIs Filter-Unterschied korrigieren
    if slots then
        lastCount = math.max(0, slots + slotOffset)
        return lastCount
    end
    return lastCount
end

CountShownRaw = function()
    local btns = AuraButtons()
    if #btns > 0 then
        local n = 0
        for _, b in ipairs(btns) do
            local ok, shown = pcall(b.IsShown, b)
            if ok and not IsSecret(shown) and shown then n = n + 1 end
        end
        return n
    end
    -- ElvUI 16: numAuras ist die Groesse des Knopf-Vorrats, nicht die Anzahl der Buffs.
    -- Gezaehlt werden die tatsaechlich angezeigten Knoepfe.
    local n, any = 0, false
    if header and type(header.buttons) == 'table' then
        for _, b in pairs(header.buttons) do
            if type(b) == 'table' and b ~= header and b.IsShown then
                local ok, shown = pcall(b.IsShown, b)
                if ok and not IsSecret(shown) then
                    any = true
                    if shown then n = n + 1 end
                end
            end
        end
    end
    if any then return n end
    -- Rueckfall: Buffs des Spielers selbst zaehlen (ausserhalb des Kampfes lesbar)
    if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex and not InCombatLockdown() then
        for i = 1, 40 do
            local ok, data = pcall(C_UnitAuras.GetBuffDataByIndex, 'player', i)
            if not ok or not data then break end
            n = n + 1
        end
        return n
    end
    return nil
end

-- Pfeil-Richtung: 'LEFT', 'RIGHT', 'UP', 'DOWN' (Textur zeigt nach rechts)
local function SetArrow(dir)
    local a = handle.arrow
    a:SetTexCoord(0, 1, 0, 1)
    a:SetRotation(0)
    if dir == 'LEFT' then a:SetRotation(math.pi)
    elseif dir == 'UP' then a:SetRotation(math.pi / 2)
    elseif dir == 'DOWN' then a:SetRotation(-math.pi / 2) end
end

local function UpdateHandleText()
    if not handle then return end
    local db = DB()
    local open = IsOpen()
    local dir
    if db.handleStyle == 'BUTTON' then
        -- zu: Pfeil zeigt, wohin die Buffs ausklappen; offen: zurueck
        local out = (db.buttonSide == 'LEFT') and 'RIGHT' or 'LEFT'
        local back = (out == 'LEFT') and 'RIGHT' or 'LEFT'
        dir = open and back or out
    else
        local out = (db.handleSide == 'TOP') and 'UP' or 'DOWN'
        local back = (out == 'UP') and 'DOWN' or 'UP'
        dir = open and back or out
    end
    SetArrow(dir)
    handle.arrow:SetVertexColor(ModeColor(db.arrowColor))
    local n = db.showCount and CountShown() or 0
    handle.count:SetText(n > 0 and tostring(n) or '')
    handle.count:SetTextColor(ModeColor(db.countColor))
end

local function ApplyBorder()
    if not handle then return end
    local AUI = E:GetModule('A-UI', true)
    if not (AUI and AUI.ApplyGradientBorder) then return end
    local db = DB()
    local cfg = {
        enable = db.border and db.enable, colorMode = db.borderMode, orientation = db.borderOrientation,
        invert = db.borderInvert, color1 = db.bColor1, color2 = db.bColor2,
    }
    pcall(AUI.ApplyGradientBorder, handle, cfg, false)
end

-- Ganze Leiste zeigen/verstecken (ElvUI 16): ausserhalb des Kampfes wirklich ausblenden (nicht
-- anklickbar), im Kampf nur ueber die Deckkraft
local function SetHeaderVisible(show)
    pcall(header.SetAlpha, header, show and 1 or 0)
    if InCombatLockdown() then return end
    -- im Kampf (bzw. zu Kampfbeginn) nie wirklich verstecken, sonst laesst sie sich nicht mehr einblenden
    if show or inCombat then pcall(header.Show, header) else pcall(header.Hide, header) end
end

-- Buffs zeigen/verstecken: Deckkraft je Knopf (geht auch im Kampf)
local function Apply()
    if not header then return end
    local db = DB()
    local btns = AuraButtons()
    if not db.enable then
        if #btns > 0 then
            for _, b in ipairs(btns) do
                pcall(b.SetAlpha, b, 1)
                if b.auiMouseOff and not InCombatLockdown() then pcall(b.EnableMouse, b, true); b.auiMouseOff = nil end
            end
        else
            SetHeaderVisible(true)
        end
        if bg then bg:Hide() end
        if handle then handle:Hide() end
        return
    end
    local open = IsOpen()
    if #btns == 0 then
        SetHeaderVisible(open)
    else
        for _, b in ipairs(btns) do
            local a = 1
            if not open then
                a = 0
                if db.showExpiring then
                    local left = TimeLeft(b)
                    if left and left <= (db.expiringTime or 60) then a = 1 end
                end
            end
            pcall(b.SetAlpha, b, a)
            -- unsichtbare Buffs nicht anklickbar (sonst Rechtsklick = Buff weg); nur ausserhalb des Kampfes
            local off = (a == 0)
            if not InCombatLockdown() and b.EnableMouse and (b.auiMouseOff and true or false) ~= off then
                pcall(b.EnableMouse, b, not off)
                b.auiMouseOff = off or nil
            end
        end
    end
    if bg then
        bg:SetShown(open and (db.bgAlpha or 0) > 0)
        bg.tex:SetAlpha(db.bgAlpha or 0.3)
    end
    UpdateHandleText()
end

local function IconSize()
    if header and type(header.size) == 'number' and header.size > 0 then return header.size end
    local A = E:GetModule('Auras', true)
    local s = A and A.db and A.db.buffs and A.db.buffs.size
    if type(s) == 'table' then s = s.width end
    if not s then
        local b = AuraButtons()[1]
        s = b and b:GetWidth()
    end
    return (s and s > 0) and s or 32
end

local function LayoutHandle()
    if not (handle and anchor) then return end
    local db = DB()
    handle:ClearAllPoints()
    if db.handleStyle == 'BUTTON' then
        local size = (db.buttonSize and db.buttonSize > 0) and db.buttonSize or IconSize()
        handle:SetSize(math.max(12, size * 0.6), size)
        if db.buttonSide == 'LEFT' then
            handle:SetPoint('TOPRIGHT', anchor, 'TOPLEFT', -4, 0)
        else
            handle:SetPoint('TOPLEFT', anchor, 'TOPRIGHT', 4, 0)
        end
        local aw = math.max(8, math.floor(size * 0.45))
        handle.arrow:ClearAllPoints()
        handle.arrow:SetPoint('CENTER', handle, 'CENTER', 0, db.showCount and math.floor(size * 0.12) or 0)
        handle.arrow:SetSize(aw, aw)
        handle.count:ClearAllPoints()
        handle.count:SetPoint('BOTTOM', handle, 'BOTTOM', 0, 2)
        handle.count:FontTemplate(nil, math.max(9, math.floor(size * 0.28)), 'OUTLINE')
    else
        handle:SetHeight(db.handleHeight or 10)
        if db.handleSide == 'TOP' then
            handle:SetPoint('BOTTOMLEFT', anchor, 'TOPLEFT', 0, 2)
            handle:SetPoint('BOTTOMRIGHT', anchor, 'TOPRIGHT', 0, 2)
        else
            handle:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -2)
            handle:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -2)
        end
        local h = db.handleHeight or 10
        handle.arrow:ClearAllPoints()
        handle.arrow:SetPoint('CENTER', handle, 'CENTER', 0, 0)
        handle.arrow:SetSize(h, h)
        handle.count:ClearAllPoints()
        handle.count:SetPoint('RIGHT', handle, 'RIGHT', -4, 0)
        handle.count:FontTemplate(nil, math.max(8, h - 1), 'OUTLINE')
    end
    handle:SetAlpha(handle:IsMouseOver() and (db.handleHover or 0.9) or (db.handleAlpha or 0.6))
    handle:SetShown(db.enable)
    ApplyBorder()
end

local function Toggle()
    local db = DB()
    if inCombat then
        combatOpen = not IsOpen()
        Apply()
        return
    end
    db.open = not db.open
    closeAt = (db.open and (db.autoClose or 0) > 0) and (GetTime() + db.autoClose) or nil
    Apply()
end

local function Build()
    header = GetHeader()
    if not header or handle then return end
    anchor = header.mover or _G.BuffsMover
    if not anchor then return end

    -- Hintergrund hinter den Buffs (nur wenn offen)
    bg = CreateFrame('Frame', nil, E.UIParent)
    bg:SetPoint('TOPLEFT', anchor, 'TOPLEFT', -4, 4)
    bg:SetPoint('BOTTOMRIGHT', anchor, 'BOTTOMRIGHT', 4, -4)
    bg:SetFrameStrata('BACKGROUND')
    bg.tex = bg:CreateTexture(nil, 'BACKGROUND')
    bg.tex:SetAllPoints(bg)
    bg.tex:SetColorTexture(0.05, 0.06, 0.08, 1)
    bg:Hide()

    -- Griff: eigener (nicht geschuetzter) Knopf, daher auch im Kampf klickbar
    handle = CreateFrame('Button', 'AUI_BuffFachHandle', E.UIParent, 'BackdropTemplate')
    if handle.SetTemplate then handle:SetTemplate('Transparent') end
    handle:SetFrameStrata('MEDIUM')
    handle:RegisterForClicks('AnyUp')
    handle.arrow = handle:CreateTexture(nil, 'OVERLAY')
    handle.arrow:SetTexture(CHEVRON)
    handle.count = handle:CreateFontString(nil, 'OVERLAY')
    handle.count:FontTemplate(nil, 10, 'OUTLINE')
    handle:SetScript('OnClick', function(_, btn)
        if btn == 'RightButton' then
            if E.ToggleOptions then pcall(E.ToggleOptions, E, 'AUI,buffFach') end
        else
            Toggle()
        end
    end)
    handle:SetScript('OnEnter', function(self)
        local db = DB()
        self:SetAlpha(db.handleHover or 0.9)
        if db.hoverOpen then hoverOpen = true; Apply() end
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOMLEFT')
        GameTooltip:AddLine('A-UI ' .. L['Buff compartment'], 1, 1, 1)
        GameTooltip:AddLine(L['Left-click: open/close - Right-click: options'], 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    handle:SetScript('OnLeave', function(self)
        self:SetAlpha(DB().handleAlpha or 0.6)
        GameTooltip:Hide()
    end)

    -- laufend: auslaufende Buffs, Maus ueber dem Fach, automatisches Zuklappen
    local acc = 0
    handle:SetScript('OnUpdate', function(_, el)
        acc = acc + el
        if acc < 0.25 then return end
        acc = 0
        local db = DB()
        if db.hoverOpen and hoverOpen and not (handle:IsMouseOver() or anchor:IsMouseOver()) then
            hoverOpen = false
            Apply()
        end
        if closeAt and GetTime() >= closeAt and not (handle:IsMouseOver() or anchor:IsMouseOver()) then
            closeAt = nil
            db.open = false
        end
        Apply()
    end)

    -- neue Buffs: Deckkraft sofort richtig setzen
    LayoutHandle()
    Apply()
end

function BF:Update()
    if not handle then Build() end
    LayoutHandle()
    Apply()
end

function BF:Initialize()
    DB()
    self:RegisterEvent('PLAYER_ENTERING_WORLD', function()
        C_Timer.After(2, function() BF:Update() end)
    end)
    self:RegisterEvent('UNIT_AURA', function(_, unit) if unit == 'player' then C_Timer.After(0.1, Apply) end end)
    -- Kampfbeginn: die Leiste darf jetzt noch angezeigt werden (danach sperrt das Spiel Show/Hide).
    -- Ohne das bliebe eine ausserhalb des Kampfes versteckte Leiste im ganzen Kampf unsichtbar.
    self:RegisterEvent('PLAYER_REGEN_DISABLED', function()
        local db = DB()
        combatOpen = db.showInCombat and true or IsOpen()
        inCombat = true
        -- Leiste jetzt noch anzeigen (im Kampf sperrt das Spiel Show/Hide); sichtbar/unsichtbar
        -- wird im Kampf nur noch ueber die Deckkraft geregelt
        if header then pcall(header.Show, header) end
        Apply()
    end)
    self:RegisterEvent('PLAYER_REGEN_ENABLED', function()
        inCombat = false
        combatOpen = nil
        Apply()
    end)
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Buff-Fach
--==========================================================================--
function BF:InsertOptions()
    if not (E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args) then return end
    local function Off() return not DB().enable end
    E.Options.args.AUI.args.buffFach = {
        order = 61, type = 'group', name = L['Buff compartment'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; BF:Update() end,
        args = {
            intro = { order = 1, type = 'description', width = 'full', name = L['BUFFFACH_INTRO'] .. '\n' },
            enable = { order = 2, type = 'toggle', name = L['Enable'] },
            open = { order = 3, type = 'toggle', name = L['Open'], disabled = Off },
            handle = {
                order = 10, type = 'group', inline = true, name = L['Handle'], disabled = Off,
                args = {
                    handleStyle = { order = 0, type = 'select', name = L['Style'],
                        values = function() return { BUTTON = L['Fold-out button next to the buffs'], BAR = L['Slim bar'] } end },
                    buttonSide = { order = 0.5, type = 'select', name = L['Side'],
                        values = function() return { RIGHT = L['Right of the buffs'], LEFT = L['Left of the buffs'] } end,
                        hidden = function() return DB().handleStyle ~= 'BUTTON' end },
                    buttonSize = { order = 0.6, type = 'range', name = L['Size'], min = 0, max = 60, step = 1,
                        desc = L['0 = like a buff icon.'],
                        hidden = function() return DB().handleStyle ~= 'BUTTON' end },
                    handleSide = { order = 1, type = 'select', name = L['Position'],
                        values = function() return { BOTTOM = L['Below the buffs'], TOP = L['Above the buffs'] } end,
                        hidden = function() return DB().handleStyle == 'BUTTON' end },
                    handleHeight = { order = 2, type = 'range', name = L['Height'], min = 6, max = 24, step = 1,
                        hidden = function() return DB().handleStyle == 'BUTTON' end },
                    handleAlpha = { order = 3, type = 'range', name = L['Opacity without mouse'], min = 0, max = 1, step = 0.05, isPercent = true },
                    handleHover = { order = 4, type = 'range', name = L['Opacity with mouse'], min = 0.1, max = 1, step = 0.05, isPercent = true },
                    showCount = { order = 5, type = 'toggle', name = L['Show number of buffs'] },
                    arrowColor = { order = 6, type = 'select', name = L['Arrow color'],
                        values = function() return { AUI = 'A-UI', CLASS = L['Class Color'], ELVUI = 'ElvUI', WHITE = L['White'] } end },
                    countColor = { order = 7, type = 'select', name = L['Number color'],
                        values = function() return { AUI = 'A-UI', CLASS = L['Class Color'], ELVUI = 'ElvUI', WHITE = L['White'] } end,
                        disabled = function() return Off() or not DB().showCount end },
                },
            },
            borderGroup = {
                order = 15, type = 'group', inline = true, name = L['Border'], disabled = Off,
                args = {
                    border = { order = 1, type = 'toggle', name = L['Gradient border'],
                        desc = L['Border with color gradient, like the alts window, minimap and panels.'] },
                    borderMode = { order = 2, type = 'select', name = L['Color Mode'],
                        values = function() return { CLASS = L['Class Color'], CLASS_GRADIENT = L['Class Gradient'], CUSTOM = L['Custom'], GRADIENT = L['Color Gradient'] } end,
                        disabled = function() return Off() or not DB().border end },
                    borderOrientation = { order = 3, type = 'select', name = L['Gradient Orientation'],
                        values = function() return { HORIZONTAL = L['Horizontal'], VERTICAL = L['Vertical'] } end,
                        disabled = function() local m = DB().borderMode; return Off() or not DB().border or (m ~= 'GRADIENT' and m ~= 'CLASS_GRADIENT') end },
                    borderInvert = { order = 4, type = 'toggle', name = L['Invert Gradient'],
                        disabled = function() local m = DB().borderMode; return Off() or not DB().border or (m ~= 'GRADIENT' and m ~= 'CLASS_GRADIENT') end },
                    bColor1 = { order = 5, type = 'color', name = L['Color 1'], hasAlpha = false,
                        disabled = function() local m = DB().borderMode; return Off() or not DB().border or (m ~= 'CUSTOM' and m ~= 'GRADIENT') end,
                        get = function() local c = DB().bColor1; return c.r, c.g, c.b end,
                        set = function(_, r, g, b) DB().bColor1 = { r = r, g = g, b = b }; BF:Update() end },
                    bColor2 = { order = 6, type = 'color', name = L['Color 2'], hasAlpha = false,
                        disabled = function() return Off() or not DB().border or DB().borderMode ~= 'GRADIENT' end,
                        get = function() local c = DB().bColor2; return c.r, c.g, c.b end,
                        set = function(_, r, g, b) DB().bColor2 = { r = r, g = g, b = b }; BF:Update() end },
                },
            },
            behavior = {
                order = 20, type = 'group', inline = true, name = L['Behavior'], disabled = Off,
                args = {
                    showExpiring = { order = 1, type = 'toggle', name = L['Show expiring buffs when closed'],
                        desc = L['Buffs that run out soon stay visible even when the compartment is closed.'] },
                    expiringTime = { order = 2, type = 'range', name = L['Expiring below (seconds)'], min = 10, max = 600, step = 10,
                        disabled = function() return Off() or not DB().showExpiring end },
                    autoClose = { order = 3, type = 'range', name = L['Close automatically after (seconds)'], min = 0, max = 60, step = 1,
                        desc = L['0 = never.'] },
                    showInCombat = { order = 3.5, type = 'toggle', name = L['Always show in combat'],
                        desc = L['Shows all buffs during combat, even if the compartment is closed.'] },
                    hoverOpen = { order = 4, type = 'toggle', name = L['Open on mouseover'],
                        desc = L['Opens while the mouse is over the handle or the buffs.'] },
                    bgAlpha = { order = 5, type = 'range', name = L['Background when open'], min = 0, max = 1, step = 0.05, isPercent = true },
                },
            },
        },
    }
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
end

do
    local AUI = E:GetModule('A-UI', true)
    if AUI and AUI.InsertOptions and not AUI.auiBuffFachOptionsHooked then
        local orig = AUI.InsertOptions
        AUI.InsertOptions = function(...)
            orig(...)
            BF:InsertOptions()
        end
        AUI.auiBuffFachOptionsHooked = true
    end
end

E:RegisterModule(BF:GetName())
