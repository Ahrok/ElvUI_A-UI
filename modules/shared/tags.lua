--==========================================================================--
-- ElvUI_A-UI - eigene Tags fuer Unitframes und Nameplates (v1.0)
--   [aui:range]          Nah / Mittel / Fern / Ausser Reichweite (farbig)
--   [aui:range:yards]    Entfernung in Metern, z. B. "20-25"
--   [aui:incheal]        eingehende Heilung, z. B. "+1.2k"
--   [aui:absorb]         Schild / Absorption, z. B. "850"
--   [aui:healabsorb]     Heilabsorption (Heilung, die erst "weggeheilt" werden muss)
--   [aui:incheal:absorb] eingehende Heilung und Schild zusammen
-- Forever: Lebens-/Heilwerte koennen im Kampf geheim sein. Dann wird der Wert (falls erlaubt)
-- trotzdem angezeigt, aber ohne Vergleiche (Ausblenden bei 0 ist dann nicht moeglich).
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

P.AUI = P.AUI or {}
P.AUI.tags = {
    close = 8, middle = 30, far = 40,
    healShow = 1.5,      -- so lange steht eine erhaltene Heilung da (Sekunden)
    healMerge = 0.35,    -- Heilungen innerhalb dieser Zeit gelten als gleichzeitig und werden addiert
    colors = {
        close  = { r = 0.25, g = 1,    b = 0.25 },
        middle = { r = 1,    g = 0.85, b = 0.1 },
        far    = { r = 1,    g = 0.5,  b = 0.1 },
        out    = { r = 1,    g = 0.2,  b = 0.2 },
        incheal = { r = 0.3, g = 1,    b = 0.4 },
        absorb  = { r = 0.4, g = 0.8,  b = 1 },
        healabsorb = { r = 1, g = 0.3, b = 0.3 },
    },
}

local function DB()
    E.db.AUI = E.db.AUI or {}
    local db = E.db.AUI.tags
    if not db then db = {}; E.db.AUI.tags = db end
    for k, v in pairs(P.AUI.tags) do
        if db[k] == nil then db[k] = type(v) == 'table' and CopyTable(v) or v end
    end
    for k, v in pairs(P.AUI.tags.colors) do if db.colors[k] == nil then db.colors[k] = CopyTable(v) end end
    return db
end

local function Hex(c) return string.format('|cff%02x%02x%02x', (c.r or 1) * 255, (c.g or 1) * 255, (c.b or 1) * 255) end
local function IsSecret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

-- Zahl kurz darstellen; geheime Werte nur ueber Blizzards Kuerzung (die sie annimmt)
-- Zahl mit Vorzeichen/Praefix; bei 0 nichts. Geheime Werte (Forever) lassen sich nicht vergleichen -
-- dafuer gibt es Blizzards C_StringUtil (blendet 0 selbst aus und setzt das Praefix nur bei Inhalt).
local SU = C_StringUtil
local function SecretText(v, prefix)
    if not (SU and SU.TruncateWhenZero) then return nil end
    local ok, s = pcall(SU.TruncateWhenZero, v)
    if not ok then return nil end
    if prefix and prefix ~= '' then
        if SU.WrapString then
            local ok2, w = pcall(SU.WrapString, s, prefix, '')
            if ok2 then return w end
        end
        return nil      -- ohne WrapString koennte das Praefix allein stehen bleiben
    end
    return s
end

local function Short(v, prefix)
    if IsSecret(v) then return SecretText(v, prefix) end
    if not v or v <= 0 then return nil end
    prefix = prefix or ''
    if E.ShortValue then return prefix .. E:ShortValue(v) end
    if v >= 1e6 then return prefix .. string.format('%.1fm', v / 1e6) end
    if v >= 1e3 then return prefix .. string.format('%.1fk', v / 1e3) end
    return prefix .. tostring(math.floor(v))
end

local function Value(fn, unit)
    if not fn then return nil end
    local ok, v = pcall(fn, unit)
    if ok then return v end
end

--==========================================================================--
-- ENTFERNUNG
--==========================================================================--
local RC = (E.Libs and E.Libs.RangeCheck) or (LibStub and LibStub('LibRangeCheck-3.0', true))

local function Range(unit)
    if not unit or not UnitExists(unit) or UnitIsUnit(unit, 'player') then return end
    local minR, maxR
    if RC and RC.GetRange then
        local ok, a, b = pcall(RC.GetRange, RC, unit, true)
        if ok then minR, maxR = a, b end
    end
    if IsSecret(minR) or IsSecret(maxR) then minR, maxR = nil, nil end
    -- Rueckfall fuer Gruppenmitglieder: nur "in Reichweite (~40 m)" oder nicht
    if not minR and UnitInRange then
        local ok, inRange, checked = pcall(UnitInRange, unit)
        if ok and checked and not IsSecret(inRange) then
            if inRange then return 0, 40 else return 40, nil end
        end
    end
    return minR, maxR
end

local function RangeClass(minR, maxR)
    local db = DB()
    if not minR then return nil end
    if not maxR then return 'out' end
    if maxR <= db.close then return 'close' end
    if maxR <= db.middle then return 'middle' end
    if maxR <= db.far then return 'far' end
    return 'out'
end

local RANGE_TEXT = { close = 'RANGE_CLOSE', middle = 'RANGE_MIDDLE', far = 'RANGE_FAR', out = 'RANGE_OUT' }

E:AddTag('aui:range', 0.25, function(unit)
    local cls = RangeClass(Range(unit))
    if not cls then return nil end
    return Hex(DB().colors[cls]) .. L[RANGE_TEXT[cls]] .. '|r'
end)

E:AddTag('aui:range:yards', 0.25, function(unit)
    local minR, maxR = Range(unit)
    if not minR then return nil end
    local cls = RangeClass(minR, maxR)
    local txt = maxR and string.format('%d-%d', minR, maxR) or string.format('%d+', minR)
    return Hex(DB().colors[cls or 'far']) .. txt .. '|r'
end)

--==========================================================================--
-- EINGEHENDE HEILUNG UND SCHILDE
--==========================================================================--
local function IncHeal(unit) return Value(UnitGetIncomingHeals, unit) end
local function Absorb(unit) return Value(UnitGetTotalAbsorbs, unit) end
local function HealAbsorb(unit) return Value(UnitGetTotalHealAbsorbs, unit) end

E:AddTag('aui:incheal', 'UNIT_HEAL_PREDICTION UNIT_HEALTH UNIT_MAXHEALTH', function(unit)
    local s = Short(IncHeal(unit), '+')
    return s and (Hex(DB().colors.incheal) .. s .. '|r') or nil
end)

E:AddTag('aui:absorb', 'UNIT_ABSORB_AMOUNT_CHANGED UNIT_HEALTH UNIT_MAXHEALTH', function(unit)
    local s = Short(Absorb(unit))
    return s and (Hex(DB().colors.absorb) .. s .. '|r') or nil
end)

E:AddTag('aui:healabsorb', 'UNIT_HEAL_ABSORB_AMOUNT_CHANGED UNIT_HEALTH UNIT_MAXHEALTH', function(unit)
    local s = Short(HealAbsorb(unit), '-')
    return s and (Hex(DB().colors.healabsorb) .. s .. '|r') or nil
end)

E:AddTag('aui:incheal:absorb', 'UNIT_HEAL_PREDICTION UNIT_ABSORB_AMOUNT_CHANGED UNIT_HEALTH UNIT_MAXHEALTH', function(unit)
    local db = DB()
    local h, a = Short(IncHeal(unit), '+'), Short(Absorb(unit))
    local parts = {}
    if h then parts[#parts + 1] = Hex(db.colors.incheal) .. h .. '|r' end
    if a then parts[#parts + 1] = Hex(db.colors.absorb) .. a .. '|r' end
    if #parts == 0 then return nil end
    return table.concat(parts, ' ')
end)

--==========================================================================--
-- ERHALTENE HEILUNG: kurz "+12" nach einem Heil-Tick; gleichzeitige Heilungen werden addiert
-- Quelle: Kampflog (falls fuer Addons verfuegbar), sonst UNIT_COMBAT (Kampftext-Ereignis)
--==========================================================================--
local recent = {}          -- [Schluessel] = { sum, secret, last, untilT }
local cleuWorks = false

local function Key(unit)
    local ok, g = pcall(UnitGUID, unit)
    if ok and g and not IsSecret(g) then return g end
    return unit
end

local function AddHeal(key, amount)
    if not key or amount == nil then return end
    local now, db = GetTime(), DB()
    local e = recent[key]
    if not e then e = {}; recent[key] = e end
    if IsSecret(amount) then
        -- geheimer Wert: nicht addierbar - die letzte Heilung zeigen (0 blendet C_StringUtil aus)
        e.sum, e.secret = amount, true
    elseif e.last and not e.secret and (now - e.last) <= (db.healMerge or 0.35) and e.untilT and now <= e.untilT then
        e.sum = (e.sum or 0) + amount
    else
        if amount <= 0 then return end
        e.sum, e.secret = amount, nil
    end
    e.last = now
    e.untilT = now + (db.healShow or 1.5)
end

do
    local f = CreateFrame('Frame')
    pcall(f.RegisterEvent, f, 'UNIT_COMBAT')
    -- Kampflog: in Forever (und neueren Clients) fuer Addons gesperrt - schon das Anmelden loest dort
    -- eine Sperr-Meldung aus. Nur in Clients nutzen, die es noch erlauben.
    local cleuAllowed = not E.Forever and (tonumber(E.wowtoc) or 0) < 120000
    if cleuAllowed then pcall(f.RegisterEvent, f, 'COMBAT_LOG_EVENT_UNFILTERED') end
    f:SetScript('OnEvent', function(_, event, unit, action, _, amount)
        if event == 'COMBAT_LOG_EVENT_UNFILTERED' then
            if not CombatLogGetCurrentEventInfo then return end
            local ok, _, sub, _, _, _, _, _, destGUID, _, _, _, _, _, _, heal = pcall(CombatLogGetCurrentEventInfo)
            if not ok then return end
            if sub == 'SPELL_HEAL' or sub == 'SPELL_PERIODIC_HEAL' then
                if AUI.TagHealDebug then AUI.TagHealDebug('CLEU', destGUID, heal) end
                if destGUID and not IsSecret(destGUID) and heal and not IsSecret(heal) then
                    cleuWorks = true
                    AddHeal(destGUID, heal)
                end
            end
            return
        end
        -- UNIT_COMBAT: nur wenn das Kampflog nicht verfuegbar ist (sonst doppelt)
        if cleuWorks then return end
        if IsSecret(action) or action ~= 'HEAL' then return end
        if AUI.TagHealDebug then AUI.TagHealDebug('UNIT_COMBAT', unit, amount) end
        AddHeal(Key(unit), amount)
    end)
end

E:AddTag('aui:heal', 0.1, function(unit)
    local e = recent[Key(unit)]
    if not (e and e.untilT and GetTime() <= e.untilT) then return nil end
    local s = Short(e.sum, '+')
    return s and (Hex(DB().colors.incheal) .. s .. '|r') or nil
end)

-- Diagnose: /auihealdebug zeigt die naechsten Heil-Ereignisse im Chat (Quelle, geheim ja/nein)
local healDebug = 0
SLASH_AUIHEALDEBUG1 = '/auihealdebug'
SlashCmdList.AUIHEALDEBUG = function()
    healDebug = 10
    print('|cff00ffd2A-UI:|r ' .. 'Heal-Debug: die naechsten 10 Heilungen werden angezeigt. CLEU verfuegbar: '
        .. tostring(CombatLogGetCurrentEventInfo ~= nil) .. ', C_StringUtil: ' .. tostring(SU and SU.TruncateWhenZero ~= nil))
end
AUI.TagHealDebug = function(src, unit, amount)
    if healDebug <= 0 then return end
    healDebug = healDebug - 1
    print(string.format('|cff00ffd2A-UI:|r %s %s  Betrag geheim: %s  Wert: %s', src, tostring(unit),
        tostring(IsSecret(amount)), IsSecret(amount) and '?' or tostring(amount)))
end

-- in ElvUIs Liste "Verfuegbare Tags" unter A-UI
if E.AddTagInfo then
    local cat = 'A-UI'
    E:AddTagInfo('aui:range', cat, L['Distance as Close / Middle / Far / Out of range (colored, limits in A-UI -> Tags)'])
    E:AddTagInfo('aui:range:yards', cat, L['Distance in yards, e.g. 20-25'])
    E:AddTagInfo('aui:heal', cat, L['Healing just received, e.g. +25 (shown briefly, simultaneous ticks added up)'])
    E:AddTagInfo('aui:incheal', cat, L['Incoming healing, e.g. +1.2k'])
    E:AddTagInfo('aui:absorb', cat, L['Shield / absorb amount'])
    E:AddTagInfo('aui:healabsorb', cat, L['Heal absorb amount'])
    E:AddTagInfo('aui:incheal:absorb', cat, L['Incoming healing and shield together'])
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Tags
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    local function Color(key, name, order)
        return { order = order, type = 'color', name = name,
            get = function() local c = DB().colors[key]; return c.r, c.g, c.b end,
            set = function(_, r, g, b) local c = DB().colors[key]; c.r, c.g, c.b = r, g, b end }
    end
    root.args.tags = {
        order = 64, type = 'group', name = L['Tags'],
        args = {
            info = { order = 1, type = 'description', width = 'full', name = L['AUITAGS_INFO'] .. '\n' },
            list = { order = 2, type = 'description', width = 'full', fontSize = 'medium', name =
                '|cff00ffd2[aui:range]|r  ' .. L['Distance as Close / Middle / Far / Out of range (colored, limits in A-UI -> Tags)'] .. '\n' ..
                '|cff00ffd2[aui:range:yards]|r  ' .. L['Distance in yards, e.g. 20-25'] .. '\n' ..
                '|cff00ffd2[aui:heal]|r  ' .. L['Healing just received, e.g. +25 (shown briefly, simultaneous ticks added up)'] .. '\n' ..
                '|cff00ffd2[aui:incheal]|r  ' .. L['Incoming healing, e.g. +1.2k'] .. '\n' ..
                '|cff00ffd2[aui:absorb]|r  ' .. L['Shield / absorb amount'] .. '\n' ..
                '|cff00ffd2[aui:healabsorb]|r  ' .. L['Heal absorb amount'] .. '\n' ..
                '|cff00ffd2[aui:incheal:absorb]|r  ' .. L['Incoming healing and shield together'] .. '\n' },
            range = {
                order = 3, type = 'group', guiInline = true, name = L['Distance'],
                get = function(info) return DB()[info[#info]] end,
                set = function(info, v) DB()[info[#info]] = v end,
                args = {
                    close = { order = 1, type = 'range', name = L['Close up to (yards)'], min = 2, max = 20, step = 1 },
                    middle = { order = 2, type = 'range', name = L['Middle up to (yards)'], min = 10, max = 40, step = 1 },
                    far = { order = 3, type = 'range', name = L['Far up to (yards)'], min = 20, max = 60, step = 1 },
                    cClose = Color('close', L['RANGE_CLOSE'], 4),
                    cMiddle = Color('middle', L['RANGE_MIDDLE'], 5),
                    cFar = Color('far', L['RANGE_FAR'], 6),
                    cOut = Color('out', L['RANGE_OUT'], 7),
                },
            },
            colors = {
                order = 4, type = 'group', guiInline = true, name = L['Healing and shields'],
                args = {
                    healShow = { order = 0.1, type = 'range', name = L['Show received healing for (sec)'], min = 0.5, max = 5, step = 0.1,
                        get = function() return DB().healShow end, set = function(_, v) DB().healShow = v end },
                    healMerge = { order = 0.2, type = 'range', name = L['Add up heals within (sec)'], min = 0.05, max = 1, step = 0.05,
                        get = function() return DB().healMerge end, set = function(_, v) DB().healMerge = v end },
                    cInc = Color('incheal', L['Incoming healing'], 1),
                    cAbs = Color('absorb', L['Shield'], 2),
                    cHeal = Color('healabsorb', L['Heal absorb'], 3),
                },
            },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiTagsHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiTagsHooked = true
    end
end
