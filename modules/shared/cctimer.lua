--==========================================================================--
-- ElvUI_A-UI - CC-Timer (v1.0)
-- Zeigt die eigenen Kontrolleffekte (Verwandlung, Kopfnuss, Eisfalle, Fesseln, Winterschlaf, Verbannen,
-- Furcht ...) als Leisten mit Restzeit an - auch wenn das Ziel nicht mehr anvisiert ist.
-- Quellen: der eigene erfolgreiche Zauber (Start mit Grunddauer) und - soweit der Client die Daten
-- freigibt - Debuffs auf Ziel/Fokus/Mouseover/Namensplaketten (genaue Restzeit, Brechen).
-- Das Kampflog ist in Forever fuer Addons gesperrt, Auren sind teils "geheim": beides wird beachtet.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

P.AUI = P.AUI or {}
P.AUI.ccTimer = {
    enable = true,
    width = 200,
    height = 18,
    warnAt = 5,          -- ab dieser Restzeit (Sek.) orange/rot
    sound = true,        -- Warnton kurz vor Ablauf
    breakMessage = true, -- Chat-Hinweis, wenn der Effekt vorzeitig bricht
}
local function DB()
    local db = E.db.AUI.ccTimer
    if not db then E.db.AUI.ccTimer = CopyTable(P.AUI.ccTimer); db = E.db.AUI.ccTimer end
    for k, v in pairs(P.AUI.ccTimer) do if db[k] == nil then db[k] = v end end
    return db
end

-- Zauber-ID -> Grunddauer (PvE). Die genaue Restzeit kommt, wenn moeglich, aus dem Debuff selbst.
local CC = {
    -- Magier: Verwandlung
    [118] = 20, [12824] = 30, [12825] = 40, [12826] = 50, [28271] = 50, [28272] = 50,
    -- Schurke: Kopfnuss, Blenden
    [6770] = 25, [2070] = 35, [11297] = 45, [2094] = 10,
    -- Jaeger: Eisfalle, Wildtier aengstigen, Stich des Flugdrachen
    [3355] = 10, [14308] = 15, [14309] = 20, [1513] = 10, [14326] = 15, [14327] = 20,
    [19386] = 12, [24132] = 12, [24133] = 12,
    -- Priester: Untote fesseln
    [9484] = 30, [9485] = 40, [10955] = 50,
    -- Druide: Winterschlaf, Wucherwurzeln
    [2637] = 20, [18657] = 30, [18658] = 40,
    [339] = 12, [1062] = 15, [5195] = 18, [5196] = 21, [9852] = 24, [9853] = 27, [26989] = 27,
    -- Hexenmeister: Verbannen, Furcht, Verfuehrung (Sukkubus)
    [710] = 20, [18647] = 30, [5782] = 10, [6213] = 15, [6215] = 20, [6358] = 15,
    -- Paladin: Untote vertreiben, Buße
    [2878] = 10, [5627] = 15, [10326] = 20, [20066] = 6,
}
local CC_NAMES          -- Name -> Zauber-ID (fuer Clients ohne Zauber-ID im Kampflog)
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end
local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return GetSpellTexture and GetSpellTexture(id) or nil
end
local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function ResolveCC(id, name)
    id = Plain(id)
    if id and CC[id] then return id end
    name = Plain(name)
    if not name then return nil end
    if not CC_NAMES then
        CC_NAMES = {}
        for sid in pairs(CC) do
            local n = SpellName(sid)
            if n and not CC_NAMES[n] then CC_NAMES[n] = sid end
        end
    end
    return CC_NAMES[name]
end

-- aktive Effekte: [guid] = { spell, name, target, icon, expires, duration, mark, warned }
local active = {}
local frame, bars = nil, {}

local function Remove(guid, broken)
    local e = active[guid]
    if not e then return end
    active[guid] = nil
    if broken and DB().breakMessage and e.expires - GetTime() > 1.5 then
        print('|cff00ffd2A-UI:|r ' .. string.format(L['%s on %s broke early (%.0fs left).'], e.name or '?', e.target or '?', e.expires - GetTime()))
    end
end

local function Apply(guid, spell, target, expires, duration, mark)
    if not guid then return end
    local e = active[guid] or {}
    local now = GetTime()
    if e.spell ~= spell or (expires and math.abs((e.expires or 0) - expires) > 0.5) or not e.expires then
        e.warned = nil
    end
    e.spell = spell
    e.name = SpellName(spell) or e.name
    e.icon = SpellIcon(spell) or e.icon
    e.target = target or e.target
    e.duration = duration and duration > 0 and duration or e.duration or CC[spell] or 10
    e.expires = expires and expires > now and expires or e.expires or (now + (CC[spell] or 10))
    e.mark = mark or e.mark
    active[guid] = e
end

--==========================================================================--
-- DEBUFF-ABFRAGE
--==========================================================================--
local function AuraIter(unit, i)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local a = C_UnitAuras.GetAuraDataByIndex(unit, i, 'HARMFUL|PLAYER')
        if not a then return nil end
        return true, a.name, a.duration, a.expirationTime, a.spellId
    end
    if UnitAura then
        local name, _, _, _, duration, expires, _, _, _, spellId = UnitAura(unit, i, 'HARMFUL|PLAYER')
        if not name then return nil end
        return true, name, duration, expires, spellId
    end
end

local function ScanUnit(unit)
    if not UnitExists(unit) then return end
    local guid = Plain(UnitGUID(unit))
    if not guid then return end
    local found
    for i = 1, 40 do
        -- Auren koennen "geheim" sein (Fehler beim Zugriff bzw. geheime Werte): dann nichts ableiten
        local okCall, ok, name, duration, expires, spellId = pcall(AuraIter, unit, i)
        if not okCall then return end
        if not ok then break end
        if issecretvalue and (issecretvalue(name) or issecretvalue(spellId)) then return end
        local sid = ResolveCC(spellId, name)
        if sid then
            duration, expires = Plain(duration), Plain(expires)
            local mark = GetRaidTargetIndex and GetRaidTargetIndex(unit)
            local uname = Plain(UnitName(unit))
            if uname and active['name:' .. uname] then active['name:' .. uname] = nil end
            Apply(guid, sid, uname, (expires and expires > 0) and expires or nil, duration, mark)
            active[guid].pending = nil
            found = true
            break
        end
    end
    if not found and active[guid] then Remove(guid, true) end
end

local function ScanAll()
    ScanUnit('target'); ScanUnit('focus'); ScanUnit('mouseover')
    for i = 1, 40 do
        local u = 'nameplate' .. i
        if UnitExists(u) then ScanUnit(u) end
    end
end

--==========================================================================--
-- ANZEIGE
--==========================================================================--
local MARK = 'Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d'
local function Bar(i)
    local b = bars[i]
    if b then return b end
    local db = DB()
    b = CreateFrame('StatusBar', nil, frame)
    b:SetStatusBarTexture(E.media and E.media.normTex or 'Interface\\TargetingFrame\\UI-StatusBar')
    b:SetMinMaxValues(0, 1)
    b.bg = CreateFrame('Frame', nil, b)
    b.bg:SetPoint('TOPLEFT', -1, 1); b.bg:SetPoint('BOTTOMRIGHT', 1, -1)
    b.bg:SetFrameLevel(b:GetFrameLevel() - 1)
    if b.bg.SetTemplate then b.bg:SetTemplate('Transparent') end
    b.icon = b:CreateTexture(nil, 'ARTWORK')
    b.icon:SetTexCoord(unpack(E.TexCoords))
    b.iconBG = CreateFrame('Frame', nil, b)
    b.iconBG:SetFrameLevel(b:GetFrameLevel() - 1)
    if b.iconBG.SetTemplate then b.iconBG:SetTemplate('Default') end
    b.mark = b:CreateTexture(nil, 'OVERLAY')
    b.text = b:CreateFontString(nil, 'OVERLAY'); b.text:FontTemplate(nil, 11, 'OUTLINE')
    b.text:SetJustifyH('LEFT')
    b.time = b:CreateFontString(nil, 'OVERLAY'); b.time:FontTemplate(nil, 11, 'OUTLINE')
    b.time:SetJustifyH('RIGHT')
    b:EnableMouse(true)
    b:SetScript('OnMouseUp', function(self, button)
        if button ~= 'RightButton' then return end
        if IsShiftKeyDown() then wipe(active) elseif self.guid then active[self.guid] = nil end
        GameTooltip:Hide()
    end)
    b:SetScript('OnEnter', function(self)
        local e = self.guid and active[self.guid]
        if not e then return end
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:SetText((e.name or '?') .. ' – ' .. (e.target or '?'), 1, 1, 1)
        if e.pending then GameTooltip:AddLine(L['Waiting for confirmation …'], 1, 0.82, 0) end
        GameTooltip:AddLine(L['CCTIMER_CLICK_HELP'], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    bars[i] = b
    return b
end

local function Layout(b, i)
    local db = DB()
    local h = db.height
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT', frame, 'TOPLEFT', h + 4, -(i - 1) * (h + 4))
    b:SetSize(db.width - h - 4, h)
    b.icon:ClearAllPoints(); b.icon:SetPoint('RIGHT', b, 'LEFT', -4, 0); b.icon:SetSize(h, h)
    b.iconBG:ClearAllPoints(); b.iconBG:SetPoint('TOPLEFT', b.icon, -1, 1); b.iconBG:SetPoint('BOTTOMRIGHT', b.icon, 1, -1)
    b.mark:ClearAllPoints(); b.mark:SetPoint('LEFT', b, 'LEFT', 2, 0); b.mark:SetSize(h - 4, h - 4)
    b.time:ClearAllPoints(); b.time:SetPoint('RIGHT', b, 'RIGHT', -3, 0)
    b.text:ClearAllPoints(); b.text:SetPoint('LEFT', b, 'LEFT', 4, 0); b.text:SetPoint('RIGHT', b.time, 'LEFT', -4, 0)
end

local cr, cg, cb = 0.4, 0.6, 1
local function Render()
    if not frame then return end
    local db = DB()
    local now = GetTime()
    local list = {}
    for guid, e in pairs(active) do
        e.guid = guid
        if e.expires <= now then active[guid] = nil else list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a.expires < b.expires end)
    for i, e in ipairs(list) do
        if i > 8 then break end
        local b = Bar(i)
        b.guid = e.guid
        Layout(b, i)
        b:SetAlpha(e.pending and 0.5 or 1)
        local left = e.expires - now
        b:SetValue(math.max(0, math.min(1, left / (e.duration or 1))))
        if left <= db.warnAt then
            local r = left <= 3 and 1 or 1
            local g = left <= 3 and 0.2 or 0.55
            local a = left <= 3 and (0.6 + 0.4 * math.abs(math.sin(now * 6))) or 1
            b:SetStatusBarColor(r, g, 0.1, a)
            if db.sound and not e.warned and left <= 3 then
                e.warned = true
                if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959, 'Master') end
            end
        else
            b:SetStatusBarColor(cr, cg, cb, 1)
        end
        b.icon:SetTexture(e.icon)
        if e.mark and e.mark > 0 then
            b.mark:SetTexture(MARK:format(e.mark)); b.mark:Show()
            b.text:SetPoint('LEFT', b, 'LEFT', db.height, 0)
        else
            b.mark:Hide()
        end
        b.text:SetText((e.target or '?') .. '  |cffcccccc' .. (e.name or '') .. '|r')
        b.time:SetText(left >= 10 and string.format('%d', math.floor(left)) or string.format('%.1f', left))
        b:Show()
    end
    for i = #list + 1, #bars do bars[i]:Hide() end
    if #list > 8 then for i = 9, #bars do bars[i]:Hide() end end
end

local function Build()
    if frame then return end
    local db = DB()
    frame = CreateFrame('Frame', 'AUI_CCTimer', E.UIParent)
    frame:SetSize(db.width, db.height)
    frame:SetPoint('CENTER', E.UIParent, 'CENTER', 0, -180)
    E:CreateMover(frame, 'AUI_CCTimerMover', L['CC timer'], nil, nil, nil, 'ALL,SOLO,PARTY,RAID', nil, 'AUI,ccTimer')
    local c = E:ClassColor(E.myclass, true)
    if c then cr, cg, cb = c.r, c.g, c.b end
    local acc = 0
    frame:SetScript('OnUpdate', function(_, el)
        acc = acc + el
        if acc < 0.05 then return end
        acc = 0
        Render()
    end)
end

--==========================================================================--
-- EREIGNISSE
--==========================================================================--
local myGUID
local ev = CreateFrame('Frame')
-- Eigener Zauber: Ziel beim Absenden merken, beim Erfolg den Timer starten
local pendingTarget
local auraInfoSeen
local function OnSent(unit, target)
    if unit ~= 'player' then return end
    pendingTarget = Plain(target)
end
local function OnSucceeded(unit, spellID)
    if unit ~= 'player' then return end
    local sid = ResolveCC(spellID, nil)
    if not sid then return end
    local tName = pendingTarget
    pendingTarget = nil
    local guid, mark
    local curName = Plain(UnitName('target'))
    if curName and (not tName or tName == '' or curName == tName) then
        guid = Plain(UnitGUID('target'))
        tName = curName
        mark = GetRaidTargetIndex and Plain(GetRaidTargetIndex('target'))
    end
    guid = guid or ('name:' .. tostring(tName or '?'))
    if active[guid] then active[guid].expires = nil end    -- neu gezaubert: Dauer neu starten
    Apply(guid, sid, tName, nil, nil, mark)
    local e = active[guid]
    -- Erst bestaetigen, wenn auf dem Ziel wirklich ein Debuff ankommt (sonst: widerstanden/immun).
    -- Ohne Ziel-Einheit (Name statt GUID) ist keine Pruefung moeglich: dann gleich gueltig.
    if guid:sub(1, 5) ~= 'name:' then
        e.pending, e.castAt = true, GetTime()
        C_Timer.After(1.0, function()
            local cur = active[guid]
            if cur and cur.pending and cur.castAt == e.castAt then
                if auraInfoSeen then
                    active[guid] = nil
                    if DB().breakMessage then print('|cff00ffd2A-UI:|r ' .. string.format(L['%s on %s did not take effect (resisted or immune).'], cur.name or '?', cur.target or '?')) end
                else
                    cur.pending = nil                       -- Client meldet keine Aura-Details: nicht pruefbar
                end
            end
        end)
    end
    C_Timer.After(0.2, ScanAll)                              -- genaue Restzeit, falls lesbar
end

-- UNIT_AURA mit Details (neuere Clients): neuer Debuff auf einem Ziel mit ausstehendem CC bestaetigt ihn
auraInfoSeen = false
local function OnAuraInfo(unit, info)
    if type(info) ~= 'table' then return end
    auraInfoSeen = true
    local guid = Plain(UnitGUID(unit))
    local e = guid and active[guid]
    if not (e and e.pending) or not info.addedAuras then return end
    for _, a in ipairs(info.addedAuras) do
        local harmful = Plain(a.isHarmful)
        local fromMe = Plain(a.isFromPlayerOrPlayerPet)
        local sid = Plain(a.spellId)
        if (sid and ResolveCC(sid)) or (harmful ~= false and fromMe ~= false and not sid) or (sid == nil and harmful == nil) then
            e.pending = nil
            e.expires = GetTime() + (CC[e.spell] or e.duration or 10)
            return
        end
    end
end

ev:SetScript('OnEvent', function(_, event, unit, ...)
    if not DB().enable then return end
    if event == 'PLAYER_LOGIN' or event == 'PLAYER_ENTERING_WORLD' then
        myGUID = UnitGUID('player')
        Build()
        return
    end
    if event == 'UNIT_SPELLCAST_SENT' then local target = ...; OnSent(unit, target) return end
    if event == 'UNIT_SPELLCAST_SUCCEEDED' then local _, spellID = ...; OnSucceeded(unit, spellID) return end
    if event == 'UNIT_AURA' then
        if unit == 'target' or unit == 'focus' or unit == 'mouseover' or (unit and unit:find('^nameplate')) then
            OnAuraInfo(unit, (...))
            ScanUnit(unit)
        end
        return
    end
    ScanAll()
end)
for _, e in ipairs({ 'PLAYER_LOGIN', 'PLAYER_ENTERING_WORLD', 'UNIT_AURA', 'PLAYER_TARGET_CHANGED', 'PLAYER_FOCUS_CHANGED',
                     'UPDATE_MOUSEOVER_UNIT', 'NAME_PLATE_UNIT_ADDED', 'UNIT_SPELLCAST_SENT', 'UNIT_SPELLCAST_SUCCEEDED' }) do
    pcall(ev.RegisterEvent, ev, e)
end

-- Testanzeige
function AUI:TestCCTimer()
    Build()
    local now = GetTime()
    active['test1'] = { spell = 118, name = SpellName(12826) or 'Polymorph', icon = SpellIcon(118), target = L['Test target'] .. ' 1', duration = 50, expires = now + 50, mark = 8 }
    active['test2'] = { spell = 6770, name = SpellName(6770) or 'Sap', icon = SpellIcon(6770), target = L['Test target'] .. ' 2', duration = 25, expires = now + 6 }
end

--==========================================================================--
-- OPTIONEN
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    local function Off() return not DB().enable end
    root.args.ccTimer = {
        order = 67, type = 'group', name = L['CC timer'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; if frame then frame:SetSize(DB().width, DB().height) end end,
        args = {
            info = { order = 0, type = 'description', name = L['CCTIMER_INFO'] .. '\n' },
            enable = { order = 1, type = 'toggle', name = L['Enable'] },
            test = { order = 2, type = 'execute', name = L['Test'], func = function() AUI:TestCCTimer() end, disabled = Off },
            mover = { order = 3, type = 'execute', name = L['Toggle movers'], func = function() E:ToggleMoveMode() end },
            width = { order = 10, type = 'range', name = L['Width'], min = 120, max = 400, step = 1, disabled = Off },
            height = { order = 11, type = 'range', name = L['Height'], min = 12, max = 32, step = 1, disabled = Off },
            warnAt = { order = 12, type = 'range', name = L['Warn from (seconds)'], min = 0, max = 15, step = 1, disabled = Off },
            sound = { order = 13, type = 'toggle', name = L['Warning sound 3 seconds before'], width = 'full', disabled = Off },
            breakMessage = { order = 14, type = 'toggle', name = L['Chat message when broken early'], width = 'full', disabled = Off },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiCCTimerHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiCCTimerHooked = true
    end
end
