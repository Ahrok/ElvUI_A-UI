--==========================================================================--
-- ElvUI_A-UI - Speicher-Diagnose: /auimem
-- 1) raeumt den Lua-Muell auf und zeigt den echten Speicherbedarf von A-UI
-- 2) zaehlt die Eintraege der gespeicherten Daten (kontoweit und Profil), um grosse Brocken zu finden
--==========================================================================--
local E = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local ADDON = 'ElvUI_A-UI'

local function Mem()
    local upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
    local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
    if upd then upd() end
    return get and get(ADDON) or 0
end

-- Eintraege und grob geschaetzte Groesse (Strings nach Laenge) einer Tabelle
local function Count(t, seen, depth)
    seen = seen or {}
    if type(t) ~= 'table' or seen[t] or (depth or 0) > 30 then return 0, 0 end
    seen[t] = true
    local n, bytes = 0, 40
    for k, v in pairs(t) do
        n = n + 1
        bytes = bytes + 40
        if type(k) == 'string' then bytes = bytes + #k end
        if type(v) == 'string' then bytes = bytes + #v + 24
        elseif type(v) == 'table' then
            local n2, b2 = Count(v, seen, (depth or 0) + 1)
            n, bytes = n + n2, bytes + b2
        end
    end
    return n, bytes
end

local function Report(name, t)
    if type(t) ~= 'table' then return end
    local rows = {}
    for k, v in pairs(t) do
        if type(v) == 'table' then
            local n, b = Count(v)
            rows[#rows + 1] = { k = tostring(k), n = n, b = b }
        end
    end
    table.sort(rows, function(a, b) return a.b > b.b end)
    print(string.format('|cff00ffd2A-UI:|r %s:', name))
    for i = 1, math.min(8, #rows) do
        local r = rows[i]
        print(string.format('   %-22s %8d Eintraege  ~%.1f MB', r.k, r.n, r.b / 1048576))
    end
end

SLASH_AUIMEM1 = '/auimem'
SlashCmdList.AUIMEM = function()
    local before = Mem()
    collectgarbage('collect')
    local after = Mem()
    print(string.format('|cff00ffd2A-UI:|r Speicher vorher %.1f MB, nach dem Aufraeumen %.1f MB (Lua gesamt %.1f MB)',
        before / 1024, after / 1024, collectgarbage('count') / 1024))
    Report('Kontoweite Daten (ElvUI_AUIDB)', _G.ElvUI_AUIDB)
    if AUI.AltDB and AUI.AltDB ~= _G.ElvUI_AUIDB then Report('Alts (AltDB)', AUI.AltDB) end
    Report('ElvUI global (A-UI)', E.global and E.global.AUI)
    Report('Profil (A-UI)', E.db and E.db.AUI)
end
