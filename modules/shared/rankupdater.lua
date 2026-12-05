--==========================================================================--
-- ElvUI_A-UI - Zauberraenge in den Aktionsleisten (v1.0, Forever/TBC)
-- Lernt man einen neuen Rang eines Zaubers, werden in den Aktionsleisten die Plaetze mit dem
-- bisher hoechsten Rang automatisch durch den neuen ersetzt. Absichtlich niedrigere Raenge
-- (z. B. kleine Heilungen) bleiben unberuehrt, ausser man stellt es um.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

P.AUI = P.AUI or {}
P.AUI.rankUpdate = { enable = true, notify = true, allLower = false }

local function DB()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.rankUpdate = E.db.AUI.rankUpdate or {}
    local db = E.db.AUI.rankUpdate
    for k, v in pairs(P.AUI.rankUpdate) do if db[k] == nil then db[k] = v end end
    return db
end

local function Print(msg) print('|cff00ffd2A-UI:|r ' .. msg) end

local BOOK = BOOKTYPE_SPELL or 'spell'
local MAX_SLOTS = 180

local function SpellName(id)
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and (GetSpellInfo(id)))
end

local function SpellRank(id)
    local sub = (C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id)) or (GetSpellSubtext and GetSpellSubtext(id))
    if type(sub) ~= 'string' then return nil end
    return tonumber(sub:match('(%d+)'))
end

-- Zauberbuch lesen: alte API oder C_SpellBook
local function ForEachSpell(fn)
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
                        local id = item.spellID or item.actionID
                        if isSpell and id and not item.isPassive then fn(id) end
                    end
                end
            end
        end
        return
    end
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(tab)
            for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
                local spellType, id = GetSpellBookItemInfo(i, BOOK)
                if spellType == 'SPELL' and id then fn(id) end
            end
        end
    end
end

-- hoechster bekannter Rang je Zaubername: { [name] = { id = spellID, rank = n } }
local function HighestRanks()
    local best = {}
    ForEachSpell(function(id)
        local name, rank = SpellName(id), SpellRank(id)
        if name and rank then
            local b = best[name]
            if not b or rank > b.rank then best[name] = { id = id, rank = rank } end
        end
    end)
    return best
end

local known            -- letzter Stand der hoechsten Raenge
local pending = false

local function ReplaceSlots(upgrades)
    if GetCursorInfo and GetCursorInfo() then return false end   -- etwas am Mauszeiger: spaeter erneut
    local db = DB()
    local replaced, names = 0, {}
    for slot = 1, MAX_SLOTS do
        if HasAction(slot) then
            local kind, id = GetActionInfo(slot)
            if kind == 'spell' and id then
                local name = SpellName(id)
                local up = name and upgrades[name]
                if up and id ~= up.new then
                    local rank = SpellRank(id)
                    local isOldTop = (id == up.old) or (rank and up.oldRank and rank == up.oldRank)
                    local lower = rank and rank < up.newRank
                    if isOldTop or (db.allLower and lower) then
                        local pick = (C_Spell and C_Spell.PickupSpell) or PickupSpell
                        pick(up.new)
                        if GetCursorInfo and GetCursorInfo() then
                            PlaceAction(slot)
                            ClearCursor()
                            replaced = replaced + 1
                            local e = names[name] or { to = up.newRank, from = {}, count = 0 }
                            e.count = e.count + 1
                            e.from[rank or 0] = true
                            names[name] = e
                        end
                    end
                end
            end
        end
    end
    if replaced > 0 and db.notify then
        -- je Zauber eine Zeile: "Heiliges Licht: Rang 3 -> Rang 4 (2 Knoepfe)"
        local rk = RANK or 'Rank'
        local sorted = {}
        for n in pairs(names) do sorted[#sorted + 1] = n end
        table.sort(sorted)
        for _, n in ipairs(sorted) do
            local e = names[n]
            local from = {}
            for r in pairs(e.from) do from[#from + 1] = r end
            table.sort(from)
            local fromText = {}
            for _, r in ipairs(from) do fromText[#fromText + 1] = (r > 0) and (rk .. ' ' .. r) or '?' end
            Print(string.format('|cffffd100%s|r: %s |cff888888->|r |cff00ffd2%s %d|r%s', n, table.concat(fromText, ', '), rk, e.to,
                e.count > 1 and string.format(' |cff888888(' .. L['%d buttons'] .. ')|r', e.count) or ''))
        end
    end
    return true
end

local function Check(initial)
    if not DB().enable then known = HighestRanks() return end
    if InCombatLockdown() then pending = true return end
    pending = false
    local now = HighestRanks()
    if not known or initial then known = now return end
    local upgrades, any = {}, false
    for name, b in pairs(now) do
        local old = known[name]
        if old and b.rank > old.rank then
            upgrades[name] = { old = old.id, oldRank = old.rank, new = b.id, newRank = b.rank }
            any = true
        end
    end
    if any and not ReplaceSlots(upgrades) then
        -- Mauszeiger belegt: gleich noch einmal versuchen, Stand noch nicht uebernehmen
        C_Timer.After(1, function() Check() end)
        return
    end
    known = now
end

-- Ereignisse: neuer Zauber/Rang gelernt, Zauberbuch geaendert
local f = CreateFrame('Frame')
for _, e in ipairs({ 'PLAYER_LOGIN', 'SPELLS_CHANGED', 'LEARNED_SPELL_IN_TAB', 'PLAYER_REGEN_ENABLED' }) do
    pcall(f.RegisterEvent, f, e)
end
local timer = false
f:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_LOGIN' then
        C_Timer.After(3, function() Check(true) end)
        return
    end
    if event == 'PLAYER_REGEN_ENABLED' and not pending then return end
    if timer then return end
    timer = true
    C_Timer.After(0.5, function() timer = false; Check() end)
end)

-- Manuell: /auiranks ersetzt alle niedrigeren Raenge einmalig durch den hoechsten
SLASH_AUIRANKS1 = '/auiranks'
SlashCmdList.AUIRANKS = function()
    if InCombatLockdown() then Print(L['Not possible in combat.']) return end
    local now, upgrades = HighestRanks(), {}
    for name, b in pairs(now) do upgrades[name] = { new = b.id, newRank = b.rank } end
    local db = DB()
    local keep = db.allLower
    db.allLower = true
    ReplaceSlots(upgrades)
    db.allLower = keep
    known = now
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Zauberraenge
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    root.args.rankUpdate = {
        order = 63, type = 'group', name = L['Spell ranks'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v end,
        args = {
            info = { order = 1, type = 'description', width = 'full', name = L['RANKUPDATE_INFO'] .. '\n' },
            enable = { order = 2, type = 'toggle', width = 'full', name = L['Replace old ranks in the action bars automatically'] },
            allLower = { order = 3, type = 'toggle', width = 'full', name = L['Also replace deliberately lower ranks'],
                desc = L['Off: only buttons with the previous highest rank are replaced (lower ranks you placed on purpose stay).'],
                disabled = function() return not DB().enable end },
            notify = { order = 4, type = 'toggle', width = 'full', name = L['Chat message when buttons were replaced'],
                disabled = function() return not DB().enable end },
            now = { order = 5, type = 'execute', name = L['Update all buttons now'],
                desc = L['Replaces every lower rank in the action bars with the highest rank once (/auiranks).'],
                func = function() SlashCmdList.AUIRANKS() end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiRankUpdateHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiRankUpdateHooked = true
    end
end
