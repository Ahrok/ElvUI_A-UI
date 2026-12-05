--==========================================================================--
-- ElvUI_A-UI - Berufs-Cooldowns (v1.0)
-- Merkt sich je Charakter, wann Berufs-Abklingzeiten (Transmutationen, Mondstoff, Salzstreuer ...)
-- wieder bereit sind. Quellen: bekannte Zauber, Gegenstaende in den Taschen und das Berufsfenster
-- (dort werden alle Rezepte mit Abklingzeit erfasst). Angezeigt im Alts-Modul -> Charakter.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

-- Gruppen teilen sich eine Abklingzeit (alle Transmutationen laufen gemeinsam ab)
local SPELLS = {
    -- Alchemie: Transmutationen (Classic, TBC)
    { 11479, 'transmute' }, { 11480, 'transmute' }, { 17187, 'transmute' }, { 17559, 'transmute' },
    { 17560, 'transmute' }, { 17561, 'transmute' }, { 17562, 'transmute' }, { 17563, 'transmute' },
    { 17564, 'transmute' }, { 17565, 'transmute' }, { 17566, 'transmute' }, { 25146, 'transmute' },
    { 28566, 'transmute' }, { 28567, 'transmute' }, { 28568, 'transmute' }, { 28569, 'transmute' },
    { 28580, 'transmute' }, { 28581, 'transmute' }, { 28582, 'transmute' }, { 28583, 'transmute' },
    { 28584, 'transmute' }, { 28585, 'transmute' }, { 29688, 'transmute' }, { 32765, 'transmute' },
    { 32766, 'transmute' },
    -- Schneiderei
    { 18560 }, { 26751 }, { 31373 }, { 36686 },
    -- Juwelierskunst / Verzauberkunst (TBC)
    { 47280 }, { 28027 }, { 28028 },
}
local ITEMS = {
    15846,  -- Salzstreuer (Lederverarbeitung)
}
-- Zugehoeriger Beruf (Zauber-ID des Berufs -> lokalisierter Name)
local PROF_OF = { transmute = 2259, [18560] = 3908, [26751] = 3908, [31373] = 3908, [36686] = 3908,
                  [47280] = 25229, [28027] = 7411, [28028] = 7411, [15846] = 2108 }

local function Now() return time() end
local SpellName = function(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end
local SpellIcon = function(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return GetSpellTexture and GetSpellTexture(id) or nil
end
local function SpellCD(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
        if ok and type(info) == 'table' then return info.startTime or 0, info.duration or 0 end
    end
    if GetSpellCooldown then
        local ok, s, d = pcall(GetSpellCooldown, id)
        if ok then return s or 0, d or 0 end
    end
    return 0, 0
end
local function Known(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    return false
end
local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function CharStore()
    local db = AUI.AltDB
    if not (db and db.Characters) then return nil end
    local name, surname = UnitName('player')
    if surname and surname ~= '' then name = name .. ' ' .. surname end
    local key = name .. '-' .. GetRealmName()
    local c = db.Characters[key]
    if not c then return nil end
    c.profCDs = c.profCDs or {}
    return c.profCDs
end

-- Restzeit (Sekunden, relativ zu GetTime) in feste Uhrzeit umrechnen
local function Expiry(start, duration)
    start, duration = Plain(start) or 0, Plain(duration) or 0
    if duration <= 2 or start <= 0 then return 0 end            -- keine Abklingzeit bzw. nur GCD
    return Now() + math.max(0, start + duration - GetTime())
end

-- Eine Abklingzeit laeuft nur ab, nie vorzeitig: ein noch gueltiger Ablaufzeitpunkt wird nicht
-- durch "bereit" ueberschrieben (die Zauberabfrage meldet in manchen Clients faelschlich 0).
local function Set(store, key, name, icon, expires, prof)
    if not name then return end
    local e = store[key] or {}
    local old = (e.expires or 0) > Now() and e.expires or 0
    e.name, e.icon, e.seen = name, icon or e.icon, Now()
    e.expires = math.max(old, expires or 0)
    e.prof = prof or e.prof
    store[key] = e
end
local function ProfName(k) local id = PROF_OF[k]; return id and SpellName(id) or nil end
local function IsTransmute(name)
    name = tostring(name or ''):lower()
    return name:find('^transmut') ~= nil
end

-- Einzel-Eintraege von Transmutationen zusammenfuehren (gemeinsame Abklingzeit), Beruf nachtragen
local function Migrate(store)
    for k, e in pairs(store) do
        if k ~= 'transmute' and IsTransmute(e.name) then
            Set(store, 'transmute', L['Transmute'], nil, e.expires, ProfName('transmute'))
            store[k] = nil
        end
    end
    if store.transmute then store.transmute.prof = store.transmute.prof or ProfName('transmute') end
end

-- Bekannte Zauber und Gegenstaende pruefen (ohne Berufsfenster)
local function ScanKnown()
    local store = CharStore()
    if not store then return end
    Migrate(store)
    local groupDone = {}
    for _, s in ipairs(SPELLS) do
        local id, group = s[1], s[2]
        if Known(id) and not (group and groupDone[group]) then
            local st, du = SpellCD(id)
            local key = group or ('spell:' .. id)
            local name = group == 'transmute' and L['Transmute'] or SpellName(id)
            Set(store, key, name, SpellIcon(id), Expiry(st, du), ProfName(group or id))
            if group then groupDone[group] = true end
        end
    end
    local getCD = (C_Container and C_Container.GetItemCooldown) or _G.GetItemCooldown
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    local info = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    for _, id in ipairs(ITEMS) do
        if count and (count(id) or 0) > 0 and getCD then
            local st, du = getCD(id)
            local name, _, _, _, _, _, _, _, _, icon = info(id)
            Set(store, 'item:' .. id, name, icon, Expiry(st, du), ProfName(id))
        end
    end
end

-- Berufsfenster: alle Rezepte mit Abklingzeit erfassen
local function ScanTradeSkill()
    local store = CharStore()
    if not store then return end
    Migrate(store)
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
        local prof
        if C_TradeSkillUI.GetBaseProfessionInfo then
            local ok, bi = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
            prof = ok and bi and bi.professionName or nil
        end
        local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        for _, rid in ipairs(ok and ids or {}) do
            local okC, cd, isDay = pcall(C_TradeSkillUI.GetRecipeCooldown, rid)
            local ri = C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(rid)
            if ri and ri.learned and okC and (cd and cd > 0 or isDay) then
                Set(store, 'recipe:' .. rid, ri.name, ri.icon, (cd and cd > 0) and (Now() + cd) or 0, prof)
            end
        end
        return
    end
    if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillCooldown) then return end
    local prof = GetTradeSkillLine and (GetTradeSkillLine()) or nil
    -- Namen der bekannten Abklingzeit-Rezepte, damit auch "bereit" erfasst wird
    local tracked = {}
    for _, s in ipairs(SPELLS) do
        local n = SpellName(s[1])
        if n then tracked[n] = s[2] or ('spell:' .. s[1]) end
    end
    for i = 1, GetNumTradeSkills() do
        local name, kind = GetTradeSkillInfo(i)
        if name and kind ~= 'header' then
            local cd = GetTradeSkillCooldown(i)
            local key = tracked[name] or (IsTransmute(name) and 'transmute' or nil)
            if (cd and cd > 0) or key then
                key = key or ('trade:' .. name)
                local label = key == 'transmute' and L['Transmute'] or name
                local icon = GetTradeSkillIcon and GetTradeSkillIcon(i)
                if key == 'transmute' then icon = nil end
                Set(store, key, label, icon, (cd and cd > 0) and (Now() + cd) or 0, prof)
            end
        end
    end
end

local pending = false
local function Queue(fn, delay)
    if pending then return end
    pending = true
    C_Timer.After(delay or 1, function() pending = false; pcall(fn) end)
end

local f = CreateFrame('Frame')
for _, ev in ipairs({ 'PLAYER_ENTERING_WORLD', 'SPELL_UPDATE_COOLDOWN', 'BAG_UPDATE_COOLDOWN', 'UNIT_SPELLCAST_SUCCEEDED',
                      'TRADE_SKILL_SHOW', 'TRADE_SKILL_UPDATE', 'TRADE_SKILL_LIST_UPDATE' }) do
    pcall(f.RegisterEvent, f, ev)
end
f:SetScript('OnEvent', function(_, event, unit)
    if event == 'UNIT_SPELLCAST_SUCCEEDED' and unit ~= 'player' then return end
    if event == 'PLAYER_ENTERING_WORLD' then
        C_Timer.After(6, function() pcall(ScanKnown) end)
    elseif event:find('^TRADE_SKILL') then
        C_Timer.After(0.5, function() pcall(ScanTradeSkill); pcall(ScanKnown) end)
    else
        Queue(ScanKnown, 2)
    end
end)

-- Fuer die Anzeige: sortierte Liste { name, icon, expires } eines Charakters
function AUI.ProfCooldownList(cds)
    local out = {}
    for _, e in pairs(cds or {}) do
        if e.name then out[#out + 1] = e end
    end
    table.sort(out, function(a, b)
        local ra, rb = (a.expires or 0) - Now(), (b.expires or 0) - Now()
        if (ra <= 0) ~= (rb <= 0) then return ra <= 0 end
        if ra > 0 and ra ~= rb then return ra < rb end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- "Bereit" bzw. Restzeit als Text
function AUI.ProfCooldownText(e)
    local left = (e.expires or 0) - Now()
    if left <= 0 then return '|cff00ff00' .. L['Ready'] .. '|r' end
    local d = math.floor(left / 86400)
    local h = math.floor((left % 86400) / 3600)
    local m = math.floor((left % 3600) / 60)
    if d > 0 then return string.format('|cffffffff%d%s %d%s|r', d, L['DAY_SHORT'], h, L['HOUR_SHORT']) end
    if h > 0 then return string.format('|cffffffff%d%s %d%s|r', h, L['HOUR_SHORT'], m, L['MINUTE_SHORT']) end
    return string.format('|cffffffff%d%s|r', math.max(1, m), L['MINUTE_SHORT'])
end

-- Kurz fuer die Berufszeile: nur Uhr + Restzeit ("bereit" gruen); Namen stehen im Tooltip.
-- Rueckgabe: Text, Liste der Eintraege
function AUI.ProfCooldownInline(cds, profName)
    local parts, list = {}, {}
    for _, e in ipairs(AUI.ProfCooldownList(cds)) do
        if e.prof and profName and e.prof == profName then
            list[#list + 1] = e
            local left = (e.expires or 0) - Now()
            parts[#parts + 1] = left <= 0 and ('|cff00ff00' .. L['ready'] .. '|r') or AUI.ProfCooldownText(e)
        end
    end
    if #list == 0 then return nil end
    return '|TInterface\\Icons\\INV_Misc_PocketWatch_01:13:13:0:0:64:64:5:59:5:59|t ' .. table.concat(parts, ' / '), list
end
