--==========================================================================--
-- ElvUI_A-UI - Talentplaner (v1.3, Forever - erster Talentpunkt automatisch, z. B. Stufe 5 durch Vermaechtnis)
-- Eigenes Fenster nach dem Vorbild des Blizzard-Talentfensters (90 % seiner Groesse):
--   * Templates planen: Punkte in der Reihenfolge setzen, in der sie gelernt werden sollen
--   * an jedem geplanten Talent die Stufe, mit der es gelernt wird
--   * Timeline: Stufe -> Talent
--   * Templates speichern (pro Klasse, accountweit), umbenennen, loeschen, exportieren, importieren
--   * Lernen: naechstes Talent hervorheben, Knopf "Naechstes Talent lernen", optional automatisch
-- Talentdaten: modernes Talentsystem (C_ClassTalents / C_Traits) wie in Forever.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local TP = E:NewModule('AUI_TalentPlanner', 'AceEvent-3.0')

local DEFAULT_FIRST_LEVEL = 10   -- erster Talentpunkt ohne Vermaechtnis-Bonus
local POINTS_PER_TIER = 5        -- Punkte im Baum je Reihe
local TQ = { 0, 1, 0.82 }

local function Print(msg) print('|cff00ffd2A-UI:|r ' .. msg) end

--==========================================================================--
-- SPEICHER (ElvUI_AUIDB, accountweit)
--==========================================================================--
local function Store()
    _G.ElvUI_AUIDB = _G.ElvUI_AUIDB or {}
    local db = _G.ElvUI_AUIDB
    db.TalentPlans = db.TalentPlans or {}
    db.TalentPlanActive = db.TalentPlanActive or {}
    db.TalentPlanSettings = db.TalentPlanSettings or { autoLearn = false, notify = true }
    db.TalentFirstLevel = db.TalentFirstLevel or {}
    return db
end

local function ClassKey() local _, c = UnitClass('player'); return c or 'UNKNOWN' end
local function CharKey() return (UnitName('player') or '?') .. '-' .. (GetRealmName() or '?') end
local function Settings() return Store().TalentPlanSettings end
-- Hauptschalter: A-UI-Talentplaner statt Blizzard-Talentfenster (alter Schluessel replaceKey)
local function Enabled() return Settings().replaceKey ~= false end
local function Disabled() return not Enabled() end

local function ClassPlans()
    local db = Store()
    db.TalentPlans[ClassKey()] = db.TalentPlans[ClassKey()] or {}
    return db.TalentPlans[ClassKey()]
end

--==========================================================================--
-- PRIMAERE / SEKUNDAERE SPEZIALISIERUNG (duale Talente)
--==========================================================================--
local function FirstNumber(fns, ...)
    for _, f in ipairs(fns) do
        if f then local ok, v = pcall(f, ...); if ok and type(v) == 'number' and v > 0 then return v end end
    end
end
local CSI = C_SpecializationInfo or {}
local function ActiveGroup()
    return FirstNumber({ CSI.GetActiveSpecGroup, _G.GetActiveTalentGroup, _G.GetActiveSpecGroup }) or 1
end
local function NumGroups()
    return FirstNumber({ CSI.GetNumSpecGroups, _G.GetNumTalentGroups, _G.GetNumSpecGroups }) or 1
end
local function ActivateGroup(g)
    for _, f in ipairs({ CSI.SetActiveSpecGroup, _G.SetActiveTalentGroup, _G.SetActiveSpecGroup }) do
        if f and pcall(f, g) then return true end
    end
end

local viewGroup          -- im Fenster angezeigte Spezialisierung (nil = aktive)
local zeroRanks          -- waehrend der Anzeige einer inaktiven Spezialisierung: gelernte Raenge = 0
local function ViewGroup() return viewGroup or ActiveGroup() end

-- aktives Template je Charakter und Spezialisierung (Primaer behaelt den alten Schluessel)
local function PlanKey(g)
    g = g or ViewGroup()
    return CharKey() .. (g > 1 and ('#' .. g) or '')
end

local function ActivePlan(g)
    local list = ClassPlans()
    local name = Store().TalentPlanActive[PlanKey(g)]
    if name == false then return nil end
    for _, p in ipairs(list) do if p.name == name then return p end end
    return list[1]
end

local function SetActive(plan, g)
    Store().TalentPlanActive[PlanKey(g)] = plan and plan.name or false
    if TP.UpdateDatatexts then C_Timer.After(0, function() TP:UpdateDatatexts() end) end
end

local function UniqueName(base)
    local list = ClassPlans()
    local function exists(n) for _, p in ipairs(list) do if p.name == n then return true end end end
    if not exists(base) then return base end
    for i = 2, 99 do local n = base .. ' ' .. i; if not exists(n) then return n end end
    return base .. ' ' .. time()
end

--==========================================================================--
-- TALENTBAUM LESEN
--==========================================================================--
local function ActiveConfig()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID) then return nil end
    local ok, cfg = pcall(C_ClassTalents.GetActiveConfigID)
    return ok and cfg or nil
end

local function EntryNameIcon(cfg, entryID)
    local ok, ei = pcall(C_Traits.GetEntryInfo, cfg, entryID)
    if not (ok and ei and ei.definitionID) then return nil end
    local okD, di = pcall(C_Traits.GetDefinitionInfo, ei.definitionID)
    if not (okD and di) then return nil end
    local sid = di.spellID or di.overriddenSpellID
    -- Name: zuerst der (lokalisierte) Zaubername, die Talentdaten sind in manchen Clients nur englisch
    local name, icon
    if sid then
        name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or (GetSpellInfo and GetSpellInfo(sid))
    end
    name = name or di.overrideName
    icon = di.overrideIcon
    if not icon and sid then
        icon = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)) or (GetSpellTexture and GetSpellTexture(sid))
    end
    return name, icon, sid
end

-- Werte in Gruppen zusammenfassen (Spalten/Reihen): Abstand > halber typischer Abstand = neue Gruppe
local function Cluster(values)
    local s = {}
    for _, v in ipairs(values) do s[#s + 1] = v end
    table.sort(s)
    local gaps = {}
    for i = 2, #s do if s[i] - s[i - 1] > 0 then gaps[#gaps + 1] = s[i] - s[i - 1] end end
    table.sort(gaps)
    local typical = gaps[math.max(1, math.floor(#gaps / 2))] or 1
    local tol = typical * 0.5
    local levels = {}
    for _, v in ipairs(s) do
        if #levels == 0 or v - levels[#levels].last > tol then
            levels[#levels + 1] = { first = v, last = v }
        else
            levels[#levels].last = v
        end
    end
    return function(v)
        for i, lv in ipairs(levels) do if v >= lv.first - tol and v <= lv.last + tol then return i - 1 end end
        return 0
    end, #levels
end

--==========================================================================--
-- BAUM-NAMEN, SYMBOLE UND HINTERGRUENDE (wie im Blizzard-Talentfenster)
--==========================================================================--
-- je Klasse: { Sprach-Key, Symbol, klassischer Hintergrund (Interface\TalentFrame\...), moderner Atlas-Name }
local SPECS = {
    WARRIOR = { { 'SPEC_ARMS', 'Ability_Rogue_Eviscerate', 'WarriorArms', 'warrior-arms' },
                { 'SPEC_FURY', 'Ability_Warrior_InnerRage', 'WarriorFury', 'warrior-fury' },
                { 'SPEC_PROTECTION', 'INV_Shield_06', 'WarriorProtection', 'warrior-protection' } },
    PALADIN = { { 'SPEC_HOLY', 'Spell_Holy_HolyBolt', 'PaladinHoly', 'paladin-holy' },
                { 'SPEC_PROTECTION', 'Spell_Holy_DevotionAura', 'PaladinProtection', 'paladin-protection' },
                { 'SPEC_RETRIBUTION', 'Spell_Holy_AuraOfLight', 'PaladinCombat', 'paladin-retribution' } },
    HUNTER  = { { 'SPEC_BEASTMASTERY', 'Ability_Hunter_BeastTaming', 'HunterBeastMastery', 'hunter-beastmastery' },
                { 'SPEC_MARKSMANSHIP', 'Ability_Marksmanship', 'HunterMarksmanship', 'hunter-marksmanship' },
                { 'SPEC_SURVIVAL', 'Ability_Hunter_SwiftStrike', 'HunterSurvival', 'hunter-survival' } },
    ROGUE   = { { 'SPEC_ASSASSINATION', 'Ability_Rogue_Eviscerate', 'RogueAssassination', 'rogue-assassination' },
                { 'SPEC_COMBAT', 'Ability_BackStab', 'RogueCombat', 'rogue-outlaw' },
                { 'SPEC_SUBTLETY', 'Ability_Stealth', 'RogueSubtlety', 'rogue-subtlety' } },
    PRIEST  = { { 'SPEC_DISCIPLINE', 'Spell_Holy_WordFortitude', 'PriestDiscipline', 'priest-discipline' },
                { 'SPEC_HOLY', 'Spell_Holy_GuardianSpirit', 'PriestHoly', 'priest-holy' },
                { 'SPEC_SHADOW', 'Spell_Shadow_ShadowWordPain', 'PriestShadow', 'priest-shadow' } },
    SHAMAN  = { { 'SPEC_ELEMENTAL', 'Spell_Nature_Lightning', 'ShamanElementalCombat', 'shaman-elemental' },
                { 'SPEC_ENHANCEMENT', 'Spell_Nature_LightningShield', 'ShamanEnhancement', 'shaman-enhancement' },
                { 'SPEC_RESTORATION', 'Spell_Nature_MagicImmunity', 'ShamanRestoration', 'shaman-restoration' } },
    MAGE    = { { 'SPEC_ARCANE', 'Spell_Holy_MagicalSentry', 'MageArcane', 'mage-arcane' },
                { 'SPEC_FIRE', 'Spell_Fire_FireBolt02', 'MageFire', 'mage-fire' },
                { 'SPEC_FROST', 'Spell_Frost_FrostBolt02', 'MageFrost', 'mage-frost' } },
    WARLOCK = { { 'SPEC_AFFLICTION', 'Spell_Shadow_DeathCoil', 'WarlockCurses', 'warlock-affliction' },
                { 'SPEC_DEMONOLOGY', 'Spell_Shadow_Metamorphosis', 'WarlockSummoning', 'warlock-demonology' },
                { 'SPEC_DESTRUCTION', 'Spell_Shadow_RainOfFire', 'WarlockDestruction', 'warlock-destruction' } },
    DRUID   = { { 'SPEC_BALANCE', 'Spell_Nature_StarFall', 'DruidBalance', 'druid-balance' },
                { 'SPEC_FERAL', 'Ability_Racial_BearForm', 'DruidFeralCombat', 'druid-feral' },
                { 'SPEC_RESTORATION', 'Spell_Nature_HealingTouch', 'DruidRestoration', 'druid-restoration' } },
}

-- Daten aus GetTalentTabInfo (alte und TBC-Signatur), falls vorhanden
local function TabInfo(i)
    if not GetTalentTabInfo then return end
    local ok, a, b, c, d, e, f = pcall(GetTalentTabInfo, i)
    if not ok or a == nil then return end
    if type(a) == 'number' then return b, d, f end   -- id, name, desc, icon, spent, background
    return a, b, d                                    -- name, icon, spent, background
end

local function SpecInfo(i)
    local spec = (SPECS[ClassKey()] or {})[i]
    local name = spec and L[spec[1]]
    if spec and name == spec[1] then name = nil end
    local icon = spec and ('Interface\\Icons\\' .. spec[2])
    local tn, ti = TabInfo(i)
    if type(tn) == 'string' and tn ~= '' and not name then name = tn end
    if not icon and ti then icon = ti end
    return name or ((L['Tree'] or 'Baum') .. ' ' .. i), icon
end

-- Liefert { cfg, nodes = {[id] = node}, groups = { {nodes, cols, tiers, name, icon}, ... } }
local function ReadTalents()
    local cfg = ActiveConfig()
    if not cfg then return nil end
    local okI, info = pcall(C_Traits.GetConfigInfo, cfg)
    if not (okI and info) then return nil end
    local all, byID = {}, {}
    for _, treeID in ipairs(info.treeIDs or {}) do
        local okN, ids = pcall(C_Traits.GetTreeNodes, treeID)
        local list = {}
        local anyVisible = false
        for _, id in ipairs(okN and ids or {}) do
            local ok, ni = pcall(C_Traits.GetNodeInfo, cfg, id)
            if ok and ni and ni.ID and ni.ID ~= 0 then
                list[#list + 1] = ni
                if ni.isVisible ~= false then anyVisible = true end
            end
        end
        for _, ni in ipairs(list) do
            if (ni.isVisible ~= false or not anyVisible) then
                local entryID = (ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1])
                local name, icon, sid
                if entryID then name, icon, sid = EntryNameIcon(cfg, entryID) end
                local edges = {}
                for _, e in ipairs(ni.visibleEdges or {}) do if e.targetNode then edges[#edges + 1] = e.targetNode end end
                local n = { id = ni.ID, tree = treeID, name = name or ('#' .. ni.ID), icon = icon, spell = sid,
                            rank = ni.ranksPurchased or ni.activeRank or ni.currentRank or 0, max = ni.maxRanks or 1,
                            x = ni.posX or 0, y = ni.posY or 0, edges = edges, sub = ni.subTreeID, req = {},
                            entry = entryID, entries = ni.entryIDs }
                all[#all + 1] = n
                byID[n.id] = n
            end
        end
    end
    if #all == 0 then return nil end
    local groups = {}
    -- 1) gleiche Aufteilung wie im Alts-Fenster: erkennt Knoten ohne/mit falscher Position (niedrige
    --    Charaktere, z. B. Jaeger) und nutzt die gemerkte Anordnung der Klasse
    if AUI.SplitTalentTree and #(info.treeIDs or {}) == 1 then
        if not AUI.AltDB and AUI.InitAltDatabase then pcall(AUI.InitAltDatabase, AUI) end
        local ok, res = pcall(AUI.SplitTalentTree, { id = info.treeIDs[1], nodes = all })
        if ok and type(res) == 'table' and #res >= 2 then
            local keepAll, keepByID = {}, {}
            for gi, g in ipairs(res) do
                local nodes = {}
                for _, n in ipairs(g.nodes or {}) do
                    if byID[n.id] and not keepByID[n.id] then
                        nodes[#nodes + 1] = n; keepAll[#keepAll + 1] = n; keepByID[n.id] = n
                    end
                end
                groups[gi] = { nodes = nodes }
            end
            all, byID = keepAll, keepByID
        end
    end
    -- sonst: Knoten ohne Position verwerfen
    if #groups == 0 then
        local keep, keepByID = {}, {}
        for _, n in ipairs(all) do
            if not (n.x == 0 and n.y == 0) then keep[#keep + 1] = n; keepByID[n.id] = n end
        end
        all, byID = keep, keepByID
        if #all == 0 then return nil end
    end
    for _, n in ipairs(all) do
        n.req = {}
        for _, t in ipairs(n.edges) do if byID[t] then table.insert(byID[t].req, n.id) end end
    end
    -- in Spezialisierungs-Baeume aufteilen: Unterbaeume, sonst die zwei groessten X-Luecken
    local subs, subOrder = {}, {}
    for _, n in ipairs(all) do
        if n.sub and n.sub ~= 0 then
            if not subs[n.sub] then subs[n.sub] = {}; subOrder[#subOrder + 1] = n.sub end
            table.insert(subs[n.sub], n)
        end
    end
    if #groups > 0 then
        -- bereits aufgeteilt
    elseif #subOrder >= 2 then
        for _, sid in ipairs(subOrder) do groups[#groups + 1] = { nodes = subs[sid] } end
    else
        local xs = {}
        for _, n in ipairs(all) do xs[#xs + 1] = n.x end
        table.sort(xs)
        local gaps = {}
        for i = 2, #xs do gaps[#gaps + 1] = { gap = xs[i] - xs[i - 1], at = (xs[i] + xs[i - 1]) / 2 } end
        table.sort(gaps, function(a, b) return a.gap > b.gap end)
        local cuts = {}
        for i = 1, math.min(2, #gaps) do cuts[#cuts + 1] = gaps[i].at end
        table.sort(cuts)
        for i = 1, #cuts + 1 do groups[i] = { nodes = {} } end
        for _, n in ipairs(all) do
            local gi = 1
            for ci, c in ipairs(cuts) do if n.x > c then gi = ci + 1 end end
            table.insert(groups[gi].nodes, n)
        end
    end
    local function midX(g) local s = 0 for _, n in ipairs(g.nodes) do s = s + n.x end return #g.nodes > 0 and s / #g.nodes or 0 end
    table.sort(groups, function(a, b) return midX(a) < midX(b) end)
    for gi, g in ipairs(groups) do
        local xs, ys = {}, {}
        for _, n in ipairs(g.nodes) do xs[#xs + 1] = n.x; ys[#ys + 1] = n.y end
        local colOf, nCols = Cluster(xs)
        local tierOf, nTiers = Cluster(ys)
        g.cols, g.tiers = nCols, nTiers
        for _, n in ipairs(g.nodes) do
            n.col, n.tier, n.group = colOf(n.x), tierOf(n.y), gi
        end
        g.name, g.icon = SpecInfo(gi)
    end
    return { cfg = cfg, nodes = byID, list = all, groups = groups }
end

--==========================================================================--
-- PLAN-LOGIK
--==========================================================================--
local data            -- zuletzt gelesener Baum

-- Freie Punkte laut Spiel (nil, wenn nicht lesbar)
local function CurrencyUnspent()
    if not data then return nil end
    local cfg = data.cfg
    local ok, info = pcall(C_Traits.GetConfigInfo, cfg)
    for _, treeID in ipairs((ok and type(info) == 'table' and info.treeIDs) or {}) do
        if C_Traits.GetTreeCurrencyInfo then
            local okC, cur = pcall(C_Traits.GetTreeCurrencyInfo, cfg, treeID, false)
            if okC and type(cur) == 'table' and cur[1] and cur[1].quantity then return cur[1].quantity end
        end
    end
    return nil
end

local function SpentPoints()
    local spent = 0
    for _, n in ipairs(data and data.list or {}) do spent = spent + n.rank end
    return spent
end

-- Stufe des ersten Talentpunkts: aus vergebenen + freien Punkten ermittelt (Vermaechtnis kann ihn
-- z. B. auf Stufe 5 vorziehen), je Charakter gemerkt; in den Optionen auch fest einstellbar.
local function FirstLevel()
    local fixed = Settings().firstLevel or 0
    if fixed > 0 then return fixed end
    local store = Store().TalentFirstLevel
    local unspent = CurrencyUnspent()
    if unspent then
        local total = SpentPoints() + unspent
        local lvl = UnitLevel('player') or 1
        if total > 0 then
            local f = lvl - total + 1
            if f >= 1 and f <= DEFAULT_FIRST_LEVEL then store[CharKey()] = f end
        end
    end
    return store[CharKey()] or DEFAULT_FIRST_LEVEL
end

local function MaxPoints()
    local maxLevel = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    return math.max(0, maxLevel - FirstLevel() + 1)
end

-- Durchlauf ueber die Reihenfolge: geplante Raenge je Talent und Punkte je Baum bis Schritt i
local function Simulate(order, upto)
    local ranks, groupPts, total = {}, {}, 0
    for i = 1, math.min(upto or #order, #order) do
        local n = data and data.nodes[order[i]]
        if n then
            ranks[n.id] = (ranks[n.id] or 0) + 1
            groupPts[n.group] = (groupPts[n.group] or 0) + 1
            total = total + 1
        end
    end
    return ranks, groupPts, total
end

-- Darf das Talent als naechster Schritt geplant werden? (Grund bei Nein)
local function CanAdd(order, id)
    local n = data and data.nodes[id]
    if not n then return false, '?' end
    local ranks, groupPts, total = Simulate(order)
    if total >= MaxPoints() then return false, L['All talent points are planned.'] end
    if (ranks[id] or 0) >= n.max then return false, L['Maximum rank reached.'] end
    local need = n.tier * POINTS_PER_TIER
    if (groupPts[n.group] or 0) < need then
        return false, string.format(L['Requires %d points in %s.'], need, data.groups[n.group].name or '')
    end
    for _, rid in ipairs(n.req) do
        local r = data.nodes[rid]
        if r and (ranks[rid] or 0) < r.max then
            return false, string.format(L['Requires %s (%d/%d).'], r.name, ranks[rid] or 0, r.max)
        end
    end
    return true
end

-- Nach dem Entfernen: ungueltig gewordene spaetere Schritte verwerfen
local function Revalidate(order)
    local out = {}
    for _, id in ipairs(order) do
        if CanAdd(out, id) then out[#out + 1] = id end
    end
    return out
end

-- Schritt i ist gelernt, wenn das Talent bereits mindestens so viele Raenge hat wie bis dahin geplant
local function StepLearned(order, i)
    local id = order[i]
    local c = 0
    for k = 1, i do if order[k] == id then c = c + 1 end end
    local n = data and data.nodes[id]
    return n and (zeroRanks and 0 or n.rank) >= c
end

local function NextStep(order)
    for i = 1, #order do
        if not StepLearned(order, i) then return i, order[i] end
    end
end

-- Aktuelle Talente als gueltige Reihenfolge (Reihe fuer Reihe)
local function OrderFromCurrent()
    local pool = {}
    for _, n in ipairs(data.list) do
        for _ = 1, n.rank do pool[#pool + 1] = n.id end
    end
    local order = {}
    local guard = 0
    while #pool > 0 and guard < 500 do
        guard = guard + 1
        local placed = false
        table.sort(pool, function(a, b)
            local na, nb = data.nodes[a], data.nodes[b]
            if na.tier ~= nb.tier then return na.tier < nb.tier end
            return a < b
        end)
        for i, id in ipairs(pool) do
            if CanAdd(order, id) then
                order[#order + 1] = id
                table.remove(pool, i)
                placed = true
                break
            end
        end
        if not placed then break end
    end
    return order
end

--==========================================================================--
-- LERNEN
--==========================================================================--
local function UnspentPoints()
    if not data then return 0 end
    local u = CurrencyUnspent()
    if u then return u end
    return math.max(0, (UnitLevel('player') or 1) - FirstLevel() + 1 - SpentPoints())
end

-- Waehrend eine Aenderung uebernommen wird, lehnt das Spiel weitere Kaeufe ab ("kann gerade nicht gelernt
-- werden"). Daher: Sperre bis zur Bestaetigung (TRAIT_CONFIG_UPDATED) und Klicks in der Zwischenzeit merken.
local committing, queuedNode = false, nil
local function Commit(cfg)
    committing = true
    C_Timer.After(2, function() committing = false end)   -- Sicherheitsnetz, falls keine Bestaetigung kommt
    if C_ClassTalents and C_ClassTalents.CommitConfig then return pcall(C_ClassTalents.CommitConfig, cfg) end
    if C_Traits.CommitConfig then return pcall(C_Traits.CommitConfig, cfg) end
end

-- Darf dieser Rang laut Spiel jetzt gekauft werden?
local function CanBuy(cfg, n)
    if C_Traits.CanPurchaseRank and n.entry then
        local ok, r = pcall(C_Traits.CanPurchaseRank, cfg, n.id, n.entry)
        if ok and r == false then return false end
    end
    return true
end

-- Einzelnes Talent lernen (Standardmodus, Klick wie im Blizzard-Fenster)
function TP:CommitDone()
    committing = false
    local q = queuedNode
    queuedNode = nil
    if q then C_Timer.After(0.1, function() TP:LearnNode(q) end) end
end

function TP:LearnNode(id)
    if InCombatLockdown() then Print(L['Not possible in combat.']) return end
    if committing then queuedNode = id return end
    data = ReadTalents()
    local n = data and data.nodes[id]
    if not n then return end
    if UnspentPoints() <= 0 then
        if UIErrorsFrame then UIErrorsFrame:AddMessage(L['No free talent points.'], 1, 0.3, 0.3) end
        return
    end
    if not CanBuy(data.cfg, n) then
        if UIErrorsFrame then UIErrorsFrame:AddMessage(string.format(L['Could not learn %s.'], n.name), 1, 0.3, 0.3) end
        return
    end
    local ok, res = pcall(C_Traits.PurchaseRank, data.cfg, id)
    if not ok or res == false then
        if UIErrorsFrame then UIErrorsFrame:AddMessage(string.format(L['Could not learn %s.'], n.name), 1, 0.3, 0.3) end
        return
    end
    Commit(data.cfg)
    C_Timer.After(0.3, function() TP:Refresh() end)
end

-- bis zu 'count' geplante Schritte lernen (nil = alle moeglichen)
function TP:LearnNext(count)
    if InCombatLockdown() then Print(L['Not possible in combat.']) return 0 end
    if committing then C_Timer.After(0.5, function() TP:LearnNext(count) end) return 0 end
    data = ReadTalents()
    local plan = ActivePlan(ActiveGroup())
    if not (data and plan) then return 0 end
    local unspent = UnspentPoints()
    local learned = 0
    while unspent > 0 and (not count or learned < count) do
        local _, id = NextStep(plan.order)
        if not id then break end
        if data.nodes[id] and not CanBuy(data.cfg, data.nodes[id]) then
            if learned == 0 then Print(string.format(L['Could not learn %s.'], data.nodes[id].name)) end
            break
        end
        local ok, res = pcall(C_Traits.PurchaseRank, data.cfg, id)
        if not ok or res == false then
            Print(string.format(L['Could not learn %s.'], (data.nodes[id] and data.nodes[id].name) or '?'))
            break
        end
        local okN, ni = pcall(C_Traits.GetNodeInfo, data.cfg, id)
        if okN and ni and data.nodes[id] then data.nodes[id].rank = ni.ranksPurchased or ni.activeRank or data.nodes[id].rank + 1 end
        learned = learned + 1
        unspent = unspent - 1
    end
    if learned > 0 then
        Commit(data.cfg)
        Print(string.format(L['%d planned talent point(s) learned.'], learned))
    end
    C_Timer.After(0.5, function() TP:Refresh() end)
    return learned
end

--==========================================================================--
-- TOOLTIP MIT DEM RICHTIGEN RANG
--==========================================================================--
-- rank = Rang, der angezeigt werden soll (gelernt bzw. geplant, mindestens 1)
-- Spielt die Sprache des Clients mit? Manche Talenttexte liefert Forever nur englisch.
local LOCALE = GetLocale and GetLocale() or 'enUS'
local EN_WORDS = { 'the', 'your', 'you', 'increases', 'increase', 'reduces', 'chance', 'damage', 'by', 'of',
                   'for', 'and', 'when', 'with', 'seconds', 'sec', 'targets', 'healing', 'critical', 'causes' }
local function LooksEnglish(text)
    if LOCALE == 'enUS' or LOCALE == 'enGB' or type(text) ~= 'string' then return false end
    local t, hits = ' ' .. text:lower():gsub('[^%a]', ' ') .. ' ', 0
    for _, w in ipairs(EN_WORDS) do
        if t:find(' ' .. w .. ' ', 1, true) then hits = hits + 1 end
        if hits >= 3 then return true end
    end
    return false
end

-- Zauberdaten nachladen und den Tooltip neu aufbauen, sobald sie da sind (sonst muss man mehrmals hovern)
local tipWait = CreateFrame('Frame')
tipWait.pending = {}
pcall(tipWait.RegisterEvent, tipWait, 'SPELL_DATA_LOAD_RESULT')
tipWait:SetScript('OnEvent', function(self, _, spellID)
    local owner = self.pending[spellID]
    if not owner then return end
    self.pending[spellID] = nil
    if GameTooltip:IsOwned(owner) and owner:GetScript('OnEnter') then owner:GetScript('OnEnter')(owner) end
end)
local function NeedSpellData(sid, owner)
    if not (sid and owner and C_Spell and C_Spell.IsSpellDataCached) then return false end
    local ok, cached = pcall(C_Spell.IsSpellDataCached, sid)
    if ok and cached == false then
        tipWait.pending[sid] = owner
        if C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, sid) end
        return true
    end
    return false
end

-- rank = Rang, der angezeigt werden soll (gelernt bzw. geplant, mindestens 1)
local function NodeTooltip(tt, n, rank)
    rank = math.max(1, math.min(rank or 1, n.max or 1))
    local owner = tt.GetOwner and tt:GetOwner()
    local entries = n.entries or {}
    -- manche Clients fuehren je Rang einen eigenen Eintrag (wie die alten Talentraenge)
    local perRank = #entries > 1 and #entries >= (n.max or 1)
    local entry = (perRank and entries[rank]) or n.entry or entries[1]
    local name, sid = n.name, n.spell
    if perRank and entry and data then
        local n2, _, s2 = EntryNameIcon(data.cfg, entry)
        name, sid = n2 or name, s2 or sid
    end
    local loading = NeedSpellData(sid, owner)
    local rankLine = (n.max or 1) > 1 and string.format(L['Rank %d/%d'], rank, n.max) or nil

    -- Beschreibung fuer genau diesen Rang aus den Talentdaten sammeln
    local lines, allText = {}, ''
    local TI = C_TooltipInfo
    if entry and TI and TI.GetTraitEntry then
        local ok, info = pcall(TI.GetTraitEntry, entry, perRank and 1 or rank)
        if ok and type(info) == 'table' and type(info.lines) == 'table' then
            local function rgb(c, dr, dg, db)
                if type(c) == 'table' then
                    if c.GetRGB then return c:GetRGB() end
                    return c.r or dr, c.g or dg, c.b or db
                end
                return dr, dg, db
            end
            for i, line in ipairs(info.lines) do
                local lt, rt = line.leftText, line.rightText
                if not (i == 1 and (lt == name or lt == n.name)) and type(lt) == 'string' and lt ~= '' then
                    local lr, lg, lb = rgb(line.leftColor, 1, 1, 1)
                    local rr, rg, rb = rgb(line.rightColor, 1, 1, 1)
                    lines[#lines + 1] = { lt, (type(rt) == 'string' and rt ~= '') and rt or nil, lr, lg, lb, rr, rg, rb }
                    allText = allText .. ' ' .. lt
                end
            end
        end
    end

    if #lines > 0 and not LooksEnglish(allText) then
        tt:SetText(name or '?', 1, 0.82, 0)
        if rankLine then tt:AddLine(rankLine, 1, 1, 1) end
        for _, l in ipairs(lines) do
            if l[2] then tt:AddDoubleLine(l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8])
            else tt:AddLine(l[1], l[3], l[4], l[5], true) end
        end
    elseif sid and tt.SetSpellByID then
        -- Zauber-Tooltip (in der Sprache des Clients)
        tt:SetSpellByID(sid)
        if rankLine then tt:AddLine(rankLine, 1, 1, 1) end
    else
        tt:SetText(name or '?', 1, 0.82, 0)
        if rankLine then tt:AddLine(rankLine, 1, 1, 1) end
    end
    if loading then tt:AddLine('...', 0.6, 0.6, 0.6) end
    -- Rueckfall: kurz danach noch einmal aufbauen, falls die Beschreibung fehlte
    if owner and #lines == 0 and not loading and not owner.auiTipRetry then
        owner.auiTipRetry = true
        C_Timer.After(0.25, function()
            if GameTooltip:IsOwned(owner) and owner:GetScript('OnEnter') then owner:GetScript('OnEnter')(owner) end
            C_Timer.After(0.5, function() owner.auiTipRetry = nil end)
        end)
    end
end

-- Shift-Klick: Talent im Chat verlinken (wie im Blizzard-Talentfenster), Rang wie im Tooltip
local function NodeLink(n, rank)
    rank = math.max(1, math.min(rank or 1, n.max or 1))
    local entries = n.entries or {}
    local perRank = #entries > 1 and #entries >= (n.max or 1)
    local sid = n.spell
    if perRank and data and entries[rank] then
        local _, _, s2 = EntryNameIcon(data.cfg, entries[rank])
        sid = s2 or sid
    end
    if not sid then return nil end
    local link = (C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(sid)) or (GetSpellLink and GetSpellLink(sid))
    return link
end

local function TryChatLink(n, rank)
    if not (n and IsModifiedClick and IsModifiedClick('CHATLINK')) then return false end
    local link = NodeLink(n, rank)
    if not link then return true end
    local ins = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if ins and not ins(link) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
    return true
end

--==========================================================================--
-- FENSTER
--==========================================================================--
local win
local nodeButtons, timelineRows = {}, {}
local planMode = false   -- Standard: aktuelle Talente; an = Planungsmodus

--==========================================================================--
-- ROLLE (Tank / Heiler / Schaden): aus der Talentverteilung vorgewaehlt, anpassbar, je Spezialisierung
-- gespeichert und in Gruppen automatisch gesetzt
--==========================================================================--
local ROLES = { 'TANK', 'HEALER', 'DAMAGER' }
local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'Damage' }
-- Rolle je Baum (Reihenfolge wie die Baeume)
local SPEC_ROLES = {
    WARRIOR = { 'DAMAGER', 'DAMAGER', 'TANK' },  PALADIN = { 'HEALER', 'TANK', 'DAMAGER' },
    HUNTER  = { 'DAMAGER', 'DAMAGER', 'DAMAGER' }, ROGUE = { 'DAMAGER', 'DAMAGER', 'DAMAGER' },
    PRIEST  = { 'HEALER', 'HEALER', 'DAMAGER' }, SHAMAN  = { 'DAMAGER', 'DAMAGER', 'HEALER' },
    MAGE    = { 'DAMAGER', 'DAMAGER', 'DAMAGER' }, WARLOCK = { 'DAMAGER', 'DAMAGER', 'DAMAGER' },
    DRUID   = { 'DAMAGER', 'TANK', 'HEALER' },
}
local ROLE_COORDS = { TANK = { 0, 19/64, 22/64, 41/64 }, HEALER = { 20/64, 39/64, 1/64, 20/64 }, DAMAGER = { 20/64, 39/64, 22/64, 41/64 } }
local ROLE_ATLAS = { TANK = 'roleicon-tiny-tank', HEALER = 'roleicon-tiny-healer', DAMAGER = 'roleicon-tiny-dps' }
local ROLE_TEX = 'Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES'

local function RoleStore()
    local db = Store()
    db.TalentRole = db.TalentRole or {}
    db.TalentAutoRole = db.TalentAutoRole or {}
    return db
end

local function HasAtlas(a)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) ~= nil
end

function TP:SetRoleIcon(tex, role)
    if HasAtlas(ROLE_ATLAS[role]) then
        tex:SetAtlas(ROLE_ATLAS[role])
    else
        tex:SetTexture(ROLE_TEX)
        local c = ROLE_COORDS[role]
        tex:SetTexCoord(c[1], c[2], c[3], c[4])
    end
end

function TP:RoleMarkup(role, size)
    size = size or 14
    if not role then return '' end
    if HasAtlas(ROLE_ATLAS[role]) then return string.format('|A:%s:%d:%d|a', ROLE_ATLAS[role], size, size) end
    local c = ROLE_COORDS[role]
    return string.format('|T%s:%d:%d:0:0:64:64:%d:%d:%d:%d|t', ROLE_TEX, size, size, c[1] * 64, c[2] * 64, c[3] * 64, c[4] * 64)
end

-- Rolle aus der aktuellen Verteilung der aktiven Spezialisierung (Baum mit den meisten Punkten)
function TP:AutoRole(g)
    g = g or ActiveGroup()
    local db = RoleStore()
    if g == ActiveGroup() then
        local d = ReadTalents()
        if d then
            local pts = {}
            for _, n in ipairs(d.list) do pts[n.group] = (pts[n.group] or 0) + n.rank end
            local best, bp = nil, 0
            for i = 1, #d.groups do if (pts[i] or 0) > bp then best, bp = i, pts[i] end end
            local map = SPEC_ROLES[ClassKey()]
            local role = (best and map and map[best]) or ((map and map[1] == map[2] and map[2] == map[3]) and map[1]) or nil
            if role then db.TalentAutoRole[PlanKey(g)] = role end
        end
    end
    return db.TalentAutoRole[PlanKey(g)] or 'DAMAGER'
end

-- gewaehlte Rolle (nil = automatisch)
function TP:ManualRole(g) return RoleStore().TalentRole[PlanKey(g or ActiveGroup())] end

function TP:GetRole(g)
    g = g or ActiveGroup()
    return self:ManualRole(g) or self:AutoRole(g), self:ManualRole(g) == nil
end

function TP:SetRole(g, role)
    RoleStore().TalentRole[PlanKey(g or ActiveGroup())] = role
    self:RoleChanged(true)
end

-- Rolle in der Gruppe und fuer die Gruppensuche setzen
function TP:ApplyRole()
    if not (Enabled() and Settings().applyRole ~= false) then return end
    if InCombatLockdown() then self.rolePending = true return end
    self.rolePending = false
    local role = self:GetRole(ActiveGroup())
    if IsInGroup and IsInGroup() and UnitSetRole then
        local ok, cur = pcall(UnitGroupRolesAssigned, 'player')
        if not (ok and cur == role) then pcall(UnitSetRole, 'player', role) end
    end
    if GetLFGRoles and SetLFGRoles then
        local ok, leader, tank, heal, dps = pcall(GetLFGRoles)
        if ok and not (tank == (role == 'TANK') and heal == (role == 'HEALER') and dps == (role == 'DAMAGER') and (tank or heal or dps)) then
            pcall(SetLFGRoles, leader and true or false, role == 'TANK', role == 'HEALER', role == 'DAMAGER')
        end
    end
end

local dtPanels = {}

function TP:UpdateRoleButtons()
    if not (win and win.roleBtns) then return end
    local g = ActiveGroup()
    local role, auto = self:GetRole(g)
    for _, b in ipairs(win.roleBtns) do
        local sel = (b.role == role)
        b.icon:SetDesaturated(not sel)
        b.icon:SetAlpha(sel and 1 or 0.45)
        if sel then b:SetBackdropBorderColor(TQ[1], TQ[2], TQ[3]) else b:SetBackdropBorderColor(0.25, 0.25, 0.25) end
        b.auto:SetText((sel and auto) and '|cff888888A|r' or '')
    end
end

function TP:RoleChanged(now)
    if self.roleTimer and not now then return end
    self.roleTimer = true
    C_Timer.After(now and 0 or 0.5, function()
        self.roleTimer = nil
        self:ApplyRole()
        if win and win:IsShown() and self.UpdateRoleButtons then self:UpdateRoleButtons() end
        if self.UpdateDatatexts then self:UpdateDatatexts() end
    end)
end


local function Skin(f, tmpl) if f.SetTemplate then f:SetTemplate(tmpl or 'Transparent') end end

--==========================================================================--
-- HINTERGRUNDBILDER DER BAEUME
--==========================================================================--
local ART_ALPHA = 0.7
local CLASSIC_PIECES = {   -- klassische 4-teilige Talent-Hintergruende (zusammen 320 x 384)
    { 'TopLeft', 0, 0, 256, 256 }, { 'TopRight', 256, 0, 64, 256 },
    { 'BottomLeft', 0, 256, 256, 128 }, { 'BottomRight', 256, 256, 64, 128 },
}

local function FileExists(path)
    if not GetFileIDFromPath then return true end
    local ok, id = pcall(GetFileIDFromPath, path)
    return ok and id and id ~= 0
end

local function AtlasInfo(name)
    if not (name and C_Texture and C_Texture.GetAtlasInfo) then return end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    if ok and type(info) == 'table' and (info.file or info.filename) then return info end
end

-- Hintergruende aus dem geoeffneten Blizzard-Talentfenster auslesen (letzte Rueckfallebene)
local function ScanBlizzardArt(bf)
    if not (bf and bf.IsVisible and bf:IsVisible()) then return end
    local fw, fl = bf:GetWidth() or 0, bf:GetLeft() or 0
    if fw < 200 then return end
    local found = {}
    local function visit(frame, depth)
        if depth > 7 then return end
        for _, r in ipairs({ frame:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == 'Texture' and r:IsVisible() then
                local w, h = r:GetWidth() or 0, r:GetHeight() or 0
                if w >= 120 and h >= 160 and w < fw * 0.6 then
                    local atlas = r.GetAtlas and r:GetAtlas()
                    local file = r:GetTexture()
                    if atlas or file then
                        local l, t, _, b, rr = r:GetTexCoord()
                        found[#found + 1] = { x = (r:GetLeft() or 0) - fl, w = w, h = h, atlas = atlas, file = file,
                                              l = l, r = rr, t = t, b = b }
                    end
                end
            end
        end
        for _, c in ipairs({ frame:GetChildren() }) do
            if c:IsVisible() then visit(c, depth + 1) end
        end
    end
    pcall(visit, bf, 0)
    if #found == 0 then return end
    table.sort(found, function(a, b) return a.w * a.h > b.w * b.h end)
    local pick = {}
    for _, f in ipairs(found) do
        local dup = false
        for _, p in ipairs(pick) do if math.abs(p.x - f.x) < f.w * 0.5 then dup = true end end
        if not dup then pick[#pick + 1] = f end
        if #pick == 3 then break end
    end
    table.sort(pick, function(a, b) return a.x < b.x end)
    local db = Store()
    db.TalentArt = db.TalentArt or {}
    db.TalentArt[ClassKey()] = pick
    if win and win:IsShown() then TP:Refresh() end
end

-- liefert eine Bildbeschreibung je Baum: { pieces = { {file, l, r, t, b, x, y, w, h} }, w, h }
local function ArtFor(i, class)
    class = class or ClassKey()
    local own = (class == ClassKey())
    local spec = (SPECS[class] or {})[i]
    -- 1) moderner Atlas
    local info = spec and AtlasInfo('talents-background-' .. spec[4])
    if info then
        return { w = info.width or 1, h = info.height or 1, pieces = { { file = info.file or info.filename,
            l = info.leftTexCoord or 0, r = info.rightTexCoord or 1, t = info.topTexCoord or 0, b = info.bottomTexCoord or 1,
            x = 0, y = 0, w = info.width or 1, h = info.height or 1 } } }
    end
    -- 2) klassischer Hintergrund (aus GetTalentTabInfo oder bekannt)
    local bg
    if own then bg = select(3, TabInfo(i)) end
    for _, prefix in ipairs({ type(bg) == 'string' and bg or nil, spec and spec[3] }) do
        local base = 'Interface\\TalentFrame\\' .. prefix .. '-'
        if FileExists(base .. 'TopLeft') then
            local pieces = {}
            for _, p in ipairs(CLASSIC_PIECES) do
                pieces[#pieces + 1] = { file = base .. p[1], l = 0, r = 1, t = 0, b = 1, x = p[2], y = p[3], w = p[4], h = p[5] }
            end
            return { w = 296, h = 384, pieces = pieces }   -- rechter Rand der klassischen Bilder ist leer
        end
    end
    -- 3) aus dem Blizzard-Fenster gelesen
    local scanned = Store().TalentArt and Store().TalentArt[class]
    local s = scanned and scanned[i]
    if s then
        local a = s.atlas and AtlasInfo(s.atlas)
        if a then
            return { w = s.w, h = s.h, pieces = { { file = a.file or a.filename, l = a.leftTexCoord or 0, r = a.rightTexCoord or 1,
                t = a.topTexCoord or 0, b = a.bottomTexCoord or 1, x = 0, y = 0, w = s.w, h = s.h } } }
        elseif s.file then
            return { w = s.w, h = s.h, pieces = { { file = s.file, l = s.l or 0, r = s.r or 1, t = s.t or 0, b = s.b or 1,
                x = 0, y = 0, w = s.w, h = s.h } } }
        end
    end
end

-- Bild flaechenfuellend (Seitenverhaeltnis bleibt, Ueberstand wird abgeschnitten) in die Baumflaeche legen
-- Bildebenen in einer Flaeche anlegen (falls noch nicht vorhanden)
local function EnsureArt(t)
    if t.artClip then return end
    t.artClip = CreateFrame('Frame', nil, t)
    t.artClip:SetPoint('TOPLEFT', 1, -1); t.artClip:SetPoint('BOTTOMRIGHT', -1, 1)
    t.artClip:SetFrameLevel(t:GetFrameLevel())
    t.artClip:SetClipsChildren(true)
    t.artInner = CreateFrame('Frame', nil, t.artClip)
    t.artInner:SetPoint('CENTER')
    t.artInner:SetSize(10, 10)
    t.artTex = {}
end

local function ApplyArt(t, i, W, H, class, alpha)
    EnsureArt(t)
    local art = ArtFor(i, class)
    t.artUsed = art and art.pieces[1].file or nil
    for _, tex in ipairs(t.artTex) do tex:Hide() end
    if not art then return end
    if not (W and H and W > 0 and H > 0) then return end
    local s = math.max(W / art.w, H / art.h)
    t.artInner:SetSize(art.w * s, art.h * s)
    for k, p in ipairs(art.pieces) do
        local tex = t.artTex[k]
        if not tex then
            tex = t.artInner:CreateTexture(nil, 'BACKGROUND')
            t.artTex[k] = tex
        end
        tex:SetTexture(p.file)
        tex:SetTexCoord(p.l, p.r, p.t, p.b)
        tex:ClearAllPoints()
        tex:SetPoint('TOPLEFT', t.artInner, 'TOPLEFT', p.x * s, -p.y * s)
        tex:SetSize(p.w * s, p.h * s)
        tex:SetAlpha(alpha or ART_ALPHA)
        tex:Show()
    end
end

-- fuer andere Module (z. B. Alts-Fenster): Hintergrund eines Baums beliebiger Klasse in eine Flaeche legen
function AUI.ApplyTalentArt(frame, class, i, W, H, alpha)
    local ok = pcall(ApplyArt, frame, i, W, H, class, alpha)
    return ok and frame.artUsed ~= nil
end
function AUI.HideTalentArt(frame)
    for _, tex in ipairs(frame.artTex or {}) do tex:Hide() end
end

local function MakeButton(parent, text, w, onClick)
    local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    b:SetSize(w, 22)
    b:SetText(text)
    b:SetScript('OnClick', onClick)
    local S = E:GetModule('Skins', true)
    if S and S.HandleButton then pcall(S.HandleButton, S, b) end
    return b
end

local function Label(parent, size, flags)
    local t = parent:CreateFontString(nil, 'OVERLAY')
    t:FontTemplate(nil, size or 12, flags or 'OUTLINE')
    return t
end

-- Namensabfrage (Neu/Umbenennen)
local function EB(dlg) return dlg and (dlg.editBox or dlg.EditBox or (dlg.GetEditBox and dlg:GetEditBox())) end
StaticPopupDialogs['AUI_TP_NAME'] = {
    text = '%s', button1 = OKAY, button2 = CANCEL, hasEditBox = true, maxLetters = 40,
    OnShow = function(self, d) local e = EB(self); if e then e:SetText(d and d.default or ''); e:HighlightText() end end,
    OnAccept = function(self, d) local e = EB(self); local t = e and e:GetText() or ''; if d and d.cb and t ~= '' then d.cb(t) end end,
    EditBoxOnEnterPressed = function(self) local p = self:GetParent(); local d = p.data; local t = self:GetText()
        if d and d.cb and t ~= '' then d.cb(t) end; p:Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs['AUI_TP_DELETE'] = {
    text = '%s', button1 = YES, button2 = NO,
    OnAccept = function(_, d) if d and d.cb then d.cb() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function AskName(title, default, cb)
    local dlg = StaticPopup_Show('AUI_TP_NAME', title)
    if dlg then
        dlg.data = { default = default, cb = cb }
        local e = EB(dlg)
        if e then e:SetText(default or ''); e:HighlightText() end
    end
end

local function NewPlan(fromCurrent)
    AskName(L['Name of the new template:'], UniqueName(fromCurrent and L['Current talents'] or L['New template']), function(name)
        data = data or ReadTalents()
        local plan = { name = UniqueName(name), order = (fromCurrent and data) and OrderFromCurrent() or {}, created = time() }
        table.insert(ClassPlans(), plan)
        SetActive(plan)
        planMode = true
        TP:Refresh()
    end)
end

local function DeletePlan(plan)
    local dlg = StaticPopup_Show('AUI_TP_DELETE', string.format(L['Delete template "%s"?'], plan.name))
    if dlg then dlg.data = { cb = function()
        local list = ClassPlans()
        for i, p in ipairs(list) do if p == plan then table.remove(list, i) break end end
        local db = Store().TalentPlanActive
        for k, v in pairs(db) do if v == plan.name then db[k] = nil end end
        TP:Refresh()
    end } end
end

-- Punkteverteilung eines Templates, z. B. 23/28/0
local function Distribution(order)
    if not data then return '' end
    local _, g = Simulate(order)
    local t = {}
    for i = 1, math.max(3, #data.groups) do t[i] = tostring(g[i] or 0) end
    return table.concat(t, '/')
end

-- Template-Auswahl (Liste unter dem Knopf): Name, Verteilung, Stift (bearbeiten), X (loeschen)
local picker
local ImportPlan
local PEN = 'Interface\\Buttons\\UI-GuildButton-PublicNote-Up'
local CROSS = 'Interface\\Buttons\\UI-GroupLoot-Pass-Up'

local function IconButton(parent, tex, tip, fn)
    local b = CreateFrame('Button', nil, parent)
    b:SetSize(16, 16)
    b:SetNormalTexture(tex)
    b:SetHighlightTexture(tex, 'ADD')
    b:SetScript('OnClick', fn)
    b:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT'); GameTooltip:AddLine(tip, 1, 1, 1); GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    return b
end

local function PickerRow(i)
    local b = picker.rows[i]
    if b then return b end
    b = CreateFrame('Button', nil, picker)
    b:SetHeight(20)
    local hl = b:CreateTexture(nil, 'HIGHLIGHT'); hl:SetAllPoints(b); hl:SetColorTexture(0, 1, 0.82, 0.15)
    b.del = IconButton(b, CROSS, L['Delete'], function(self) picker:Hide(); DeletePlan(self:GetParent().plan) end)
    b.del:SetPoint('RIGHT', -2, 0)
    b.edit = IconButton(b, PEN, L['Edit'], function(self)
        local plan = self:GetParent().plan
        picker:Hide()
        SetActive(plan); planMode = true; TP:Refresh()
        AskName(L['New name:'], plan.name, function(n)
            if n ~= plan.name then plan.name = UniqueName(n); SetActive(plan); TP:Refresh() end
        end)
    end)
    b.edit:SetPoint('RIGHT', b.del, 'LEFT', -4, 0)
    b.dist = Label(b, 12)
    b.dist:SetPoint('RIGHT', b.edit, 'LEFT', -8, 0)
    b.text = Label(b, 12)
    b.text:SetPoint('LEFT', 6, 0)
    b.text:SetPoint('RIGHT', b.dist, 'LEFT', -8, 0)
    b.text:SetJustifyH('LEFT')
    b.text:SetWordWrap(false)
    picker.rows[i] = b
    return b
end

local function ShowPicker(anchor)
    if not picker then
        picker = CreateFrame('Frame', 'AUI_TalentPlanPicker', E.UIParent, 'BackdropTemplate')
        Skin(picker)
        picker:SetFrameStrata('FULLSCREEN_DIALOG')
        picker:EnableMouse(true)
        picker.rows = {}
        picker.extra = {}
        tinsert(UISpecialFrames, 'AUI_TalentPlanPicker')
        picker:Hide()   -- neu erstellte Fenster sind sichtbar; sonst schliesst der erste Klick es gleich wieder
    end
    if picker:IsShown() then picker:Hide() return end
    local list = ClassPlans()
    local active = ActivePlan()
    local w, y = 340, -4
    for i, plan in ipairs(list) do
        local b = PickerRow(i)
        b.plan = plan
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', picker, 'TOPLEFT', 4, y)
        b:SetPoint('RIGHT', picker, 'RIGHT', -4, 0)
        b.text:SetText((plan == active and '|cff00ffd2> |r' or '   ') .. plan.name)
        b.dist:SetText('|cffffd100' .. Distribution(plan.order) .. '|r')
        b:SetScript('OnClick', function() SetActive(plan); picker:Hide(); TP:Refresh() end)
        b:Show()
        y = y - 20
    end
    for i = #list + 1, #picker.rows do picker.rows[i]:Hide() end
    -- Trennlinie und Aktionen
    if not picker.sep then
        picker.sep = picker:CreateTexture(nil, 'ARTWORK')
        picker.sep:SetColorTexture(1, 1, 1, 0.15)
        picker.sep:SetHeight(1)
    end
    picker.sep:ClearAllPoints()
    picker.sep:SetPoint('TOPLEFT', 6, y - 3); picker.sep:SetPoint('TOPRIGHT', -6, y - 3)
    y = y - 7
    local actions = {
        { '|cff00ffd2+|r ' .. L['New empty template'], function() NewPlan(false) end },
        { '|cff00ffd2+|r ' .. L['From current talents'], function() NewPlan(true) end },
        { '|cff00ffd2+|r ' .. L['Import'] .. '...', function()
            if AUI.ShowTransferWindow then AUI:ShowTransferWindow(false, nil, ImportPlan) end
        end },
    }
    for k, a in ipairs(actions) do
        local b = picker.extra[k]
        if not b then
            b = CreateFrame('Button', nil, picker)
            b:SetHeight(20)
            local hl = b:CreateTexture(nil, 'HIGHLIGHT'); hl:SetAllPoints(b); hl:SetColorTexture(0, 1, 0.82, 0.15)
            b.text = Label(b, 12)
            b.text:SetPoint('LEFT', 6, 0)
            picker.extra[k] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', picker, 'TOPLEFT', 4, y)
        b:SetPoint('RIGHT', picker, 'RIGHT', -4, 0)
        b.text:SetText(a[1])
        b:SetScript('OnClick', function() picker:Hide(); a[2]() end)
        b:Show()
        y = y - 20
    end
    picker:SetSize(w, -y + 4)
    picker:ClearAllPoints()
    picker:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -2)
    picker:Show()
end

local function ExportPlan(plan)
    local LS, LD = LibStub('LibSerialize', true), LibStub('LibDeflate', true)
    if not (LS and LD and plan) then Print(L['Export not possible.']) return end
    local str = 'AUITP:' .. LD:EncodeForPrint(LD:CompressDeflate(LS:Serialize({ v = 1, class = ClassKey(), name = plan.name, order = plan.order })))
    if AUI.ShowTransferWindow then AUI:ShowTransferWindow(true, str) end
end

function ImportPlan(text)
    local LS, LD = LibStub('LibSerialize', true), LibStub('LibDeflate', true)
    if not (LS and LD) or type(text) ~= 'string' then return end
    text = text:gsub('%s+', ''):gsub('^AUITP:', '')
    local dec = LD:DecodeForPrint(text)
    local raw = dec and LD:DecompressDeflate(dec)
    local ok, t = false, nil
    if raw then ok, t = LS:Deserialize(raw) end
    if not (ok and type(t) == 'table' and type(t.order) == 'table') then Print(L['The pasted text is not a valid talent template.']) return end
    if t.class and t.class ~= ClassKey() then
        Print(string.format(L['This template is for another class (%s).'], tostring(t.class)))
        return
    end
    local plan = { name = UniqueName(t.name or L['Imported']), order = t.order, created = time() }
    data = data or ReadTalents()
    if data then plan.order = Revalidate(plan.order) end
    table.insert(ClassPlans(), plan)
    SetActive(plan)
    planMode = true
    Print(string.format(L['Template "%s" imported.'], plan.name))
    TP:Refresh()
end

local function BuildWindow()
    win = CreateFrame('Frame', 'AUI_TalentPlanner', E.UIParent, 'BackdropTemplate')
    Skin(win)
    win:SetFrameStrata('HIGH')
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag('LeftButton')
    win:SetScript('OnDragStart', win.StartMoving)
    win:SetScript('OnDragStop', win.StopMovingOrSizing)
    win:SetPoint('CENTER')
    win:Hide()
    tinsert(UISpecialFrames, 'AUI_TalentPlanner')

    win.title = Label(win, 15)
    win.title:SetPoint('TOP', 0, -10)
    win.title:SetText('|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI:16:16|t |cff00ffd2A-UI|r ' .. L['Talent planner'])

    local close = CreateFrame('Button', nil, win, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', 2, 2)
    local S = E:GetModule('Skins', true)
    if S and S.HandleCloseButton then pcall(S.HandleCloseButton, S, close) end

    -- obere Leiste: Primaer/Sekundaer | (Planungsmodus: Template, Exportieren, Zuruecksetzen) | Umschalter, Blizzard
    win.tabs = {}
    for g = 1, 2 do
        local b = MakeButton(win, '', 130, function()
            if picker then picker:Hide() end
            viewGroup = g; TP:Refresh()
        end)
        b:SetPoint('TOPLEFT', 12 + (g - 1) * 134, -34)
        b:SetScript('OnEnter', function(self)
            if self.tip then GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM'); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end
        end)
        b:SetScript('OnLeave', function() GameTooltip:Hide() end)
        b:SetMotionScriptsWhileDisabled(true)
        win.tabs[g] = b
    end
    win.planBar = CreateFrame('Frame', nil, win)
    win.planBar:SetSize(400, 22)
    win.planBar:SetPoint('TOPLEFT', 288, -34)
    win.planBtn = MakeButton(win.planBar, '', 200, function(self) ShowPicker(self) end)
    win.planBtn:SetPoint('LEFT')
    local exp = MakeButton(win.planBar, L['Export'], 90, function() ExportPlan(ActivePlan()) end)
    exp:SetPoint('LEFT', win.planBtn, 'RIGHT', 4, 0)
    local reset = MakeButton(win.planBar, L['Reset'], 90, function()
        local plan = ActivePlan(); if not plan then return end
        plan.order = {}; TP:Refresh()
    end)
    reset:SetPoint('LEFT', exp, 'RIGHT', 4, 0)
    win.blizzBtn = MakeButton(win, L['Blizzard talents'], 130, function() TP:OpenBlizzard() end)
    win.blizzBtn:SetPoint('TOPRIGHT', -12, -34)
    win.modeBtn = MakeButton(win, '', 170, function()
        if picker then picker:Hide() end
        planMode = not planMode; TP:Refresh()
    end)
    win.modeBtn:SetPoint('RIGHT', win.blizzBtn, 'LEFT', -4, 0)
    -- Rollenwahl (links neben dem Umschalter)
    win.roleBtns = {}
    local prev = win.modeBtn
    for i = #ROLES, 1, -1 do
        local role = ROLES[i]
        local b = CreateFrame('Button', nil, win, 'BackdropTemplate')
        Skin(b, 'Default')
        b:SetSize(26, 22)
        b:SetPoint('RIGHT', prev, 'LEFT', -4, 0)
        b:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
        b.icon = b:CreateTexture(nil, 'ARTWORK')
        b.icon:SetSize(18, 18); b.icon:SetPoint('CENTER')
        TP:SetRoleIcon(b.icon, role)
        b.auto = Label(b, 9)
        b.auto:SetPoint('BOTTOMRIGHT', 1, -1)
        b.role = role
        b:SetScript('OnClick', function(self, btn)
            local g = ActiveGroup()
            if btn == 'RightButton' or TP:ManualRole(g) == self.role then TP:SetRole(g, nil) else TP:SetRole(g, self.role) end
        end)
        b:SetScript('OnEnter', function(self)
            GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
            GameTooltip:AddLine(L['Role'] .. ': ' .. L[ROLE_NAMES[self.role]], 1, 1, 1)
            GameTooltip:AddLine(string.format(L['Suggested from your talents: %s'], L[ROLE_NAMES[TP:AutoRole()]]), 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(L['Left-click: choose role - Right-click: automatic'], 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        b:SetScript('OnLeave', function() GameTooltip:Hide() end)
        win.roleBtns[i] = b
        prev = b
    end

    -- Baumflaechen
    win.trees = {}
    for i = 1, 3 do
        local t = CreateFrame('Frame', nil, win, 'BackdropTemplate')
        Skin(t, 'Default')
        -- Hintergrundbild (abgeschnitten auf die Flaeche), darueber Linien, darueber Kopfzeile
        t.artClip = CreateFrame('Frame', nil, t)
        t.artClip:SetPoint('TOPLEFT', 1, -1); t.artClip:SetPoint('BOTTOMRIGHT', -1, 1)
        t.artClip:SetClipsChildren(true)
        t.artInner = CreateFrame('Frame', nil, t.artClip)
        t.artInner:SetPoint('CENTER')
        t.artInner:SetSize(10, 10)
        t.artTex = {}
        t.lineFrame = CreateFrame('Frame', nil, t)
        t.lineFrame:SetAllPoints(t)
        t.lineFrame:SetFrameLevel(t.artInner:GetFrameLevel() + 1)
        t.shade = t.lineFrame:CreateTexture(nil, 'BACKGROUND')   -- Kopfzeile leicht abdunkeln
        t.shade:SetPoint('TOPLEFT', 1, -1); t.shade:SetPoint('TOPRIGHT', -1, -1); t.shade:SetHeight(44)
        t.shade:SetColorTexture(0, 0, 0, 0.55)
        t.head = CreateFrame('Frame', nil, t)
        t.head:SetAllPoints(t)
        t.head:SetFrameLevel(t.lineFrame:GetFrameLevel() + 1)
        t.icon = t.head:CreateTexture(nil, 'ARTWORK')
        t.icon:SetSize(28, 28)
        t.icon:SetPoint('TOPLEFT', 10, -8)
        t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t.name = Label(t.head, 15)
        t.name:SetPoint('LEFT', t.icon, 'RIGHT', 8, 0)
        t.points = Label(t.head, 13)
        t.points:SetPoint('TOPRIGHT', -10, -14)
        win.trees[i] = t
    end

    -- Timeline rechts
    local tl = CreateFrame('Frame', nil, win, 'BackdropTemplate')
    Skin(tl, 'Default')
    win.timeline = tl
    tl.title = Label(tl, 13)
    tl.title:SetPoint('TOPLEFT', 8, -8)
    tl.title:SetText('|cff00ffd2' .. L['Timeline'] .. '|r')
    local sf = CreateFrame('ScrollFrame', nil, tl, 'UIPanelScrollFrameTemplate')
    sf:SetPoint('TOPLEFT', 4, -28)
    sf:SetPoint('BOTTOMRIGHT', -26, 4)
    local child = CreateFrame('Frame', nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    tl.scroll, tl.child = sf, child
    if S and S.HandleScrollBar and sf.ScrollBar then pcall(S.HandleScrollBar, S, sf.ScrollBar) end

    -- Hinweis, wenn eine inaktive Spezialisierung angezeigt wird (Standardmodus)
    local ov = CreateFrame('Frame', nil, win, 'BackdropTemplate')
    Skin(ov)
    ov:SetBackdropColor(0, 0, 0, 0.85)
    ov:EnableMouse(true)
    ov.text = Label(ov, 15)
    ov.text:SetPoint('CENTER', 0, 20)
    ov.btn = MakeButton(ov, L['Activate'], 160, function()
        if InCombatLockdown() then Print(L['Not possible in combat.']) return end
        if not ActivateGroup(ViewGroup()) then Print(L['Could not switch specialization.']) end
    end)
    ov.btn:SetPoint('TOP', ov.text, 'BOTTOM', 0, -14)
    ov.plan = MakeButton(ov, L['Planning mode'], 160, function() planMode = true; TP:Refresh() end)
    ov.plan:SetPoint('TOP', ov.btn, 'BOTTOM', 0, -6)
    ov:Hide()
    win.inactive = ov

    -- untere Leiste: Lernen
    win.learnBtn = MakeButton(win, L['Learn next talent'], 180, function() TP:LearnNext(1) end)
    win.learnBtn:SetPoint('BOTTOMRIGHT', -12, 10)
    local auto = CreateFrame('CheckButton', nil, win, 'UICheckButtonTemplate')
    auto:SetSize(24, 24)
    auto:SetPoint('RIGHT', win.learnBtn, 'LEFT', -230, 0)
    if S and S.HandleCheckBox then pcall(S.HandleCheckBox, S, auto) end
    auto.label = Label(auto, 12)
    auto.label:SetPoint('LEFT', auto, 'RIGHT', 4, 0)
    auto.label:SetText(L['Learn automatically on level up'])
    auto:SetScript('OnClick', function(self) Settings().autoLearn = self:GetChecked() and true or false end)
    win.autoCheck = auto
    -- Zeitstrahl (Standardmodus): Stufe -> Talent, gelernt in Talentfarbe, geplant im A-UI-Stil
    local st = CreateFrame('Frame', nil, win, 'BackdropTemplate')
    Skin(st, 'Default')
    st.base = st:CreateTexture(nil, 'ARTWORK')
    st.base:SetHeight(2)
    st.base:SetColorTexture(0.35, 0.35, 0.35, 0.9)
    st.now = st:CreateTexture(nil, 'OVERLAY')
    st.now:SetWidth(2)
    st.now:SetColorTexture(TQ[1], TQ[2], TQ[3], 0.9)
    st.icons, st.dots, st.labels = {}, {}, {}
    win.strip = st

    win.info = Label(win, 12)
    win.info:SetPoint('BOTTOMLEFT', 14, 16)
    win.info:SetJustifyH('LEFT')
end

local function NodeButton(i)
    local b = nodeButtons[i]
    if b then return b end
    b = CreateFrame('Button', nil, win, 'BackdropTemplate')
    Skin(b, 'Default')
    b:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    b.icon = b:CreateTexture(nil, 'ARTWORK')
    b.icon:SetPoint('TOPLEFT', 2, -2); b.icon:SetPoint('BOTTOMRIGHT', -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.rankBg = b:CreateTexture(nil, 'OVERLAY', nil, 1)
    b.rankBg:SetColorTexture(0, 0, 0, 0.75)
    b.rank = Label(b, 12)
    b.rank:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 3, -3)
    b.rankBg:SetPoint('TOPLEFT', b.rank, 'TOPLEFT', -2, 1)
    b.rankBg:SetPoint('BOTTOMRIGHT', b.rank, 'BOTTOMRIGHT', 2, -1)
    b.level = Label(b, 11)
    b.level:SetPoint('TOP', b, 'BOTTOM', 0, -1)
    b.glow = b:CreateTexture(nil, 'OVERLAY', nil, 2)
    b.glow:SetTexture('Interface\\Buttons\\UI-ActionButton-Border')
    b.glow:SetBlendMode('ADD')
    b.glow:SetPoint('CENTER')
    b.glow:SetVertexColor(TQ[1], TQ[2], TQ[3])
    b:SetScript('OnClick', function(self, btn)
        local nd = data and data.nodes[self.nodeID]
        if btn == 'LeftButton' and nd and TryChatLink(nd, planMode and (self.planned or 0) or nd.rank) then return end
        if not planMode then
            if btn == 'LeftButton' then TP:LearnNode(self.nodeID) end
            return
        end
        local plan = ActivePlan()
        if not plan then
            plan = { name = UniqueName(L['New template']), order = {}, created = time() }
            table.insert(ClassPlans(), plan); SetActive(plan)
        end
        if btn == 'RightButton' then
            for k = #plan.order, 1, -1 do
                if plan.order[k] == self.nodeID then table.remove(plan.order, k) break end
            end
            plan.order = Revalidate(plan.order)
        else
            local ok, why = CanAdd(plan.order, self.nodeID)
            if ok then table.insert(plan.order, self.nodeID)
            elseif why and UIErrorsFrame then UIErrorsFrame:AddMessage(why, 1, 0.3, 0.3) end
        end
        TP:Refresh()
    end)
    b:SetScript('OnEnter', function(self)
        local n = data and data.nodes[self.nodeID]
        if not n then return end
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        local shownRank = planMode and (self.planned or 0) or n.rank
        NodeTooltip(GameTooltip, n, shownRank)
        GameTooltip:AddLine(' ')
        GameTooltip:AddDoubleLine(L['Learned'], n.rank .. '/' .. n.max, 0.8, 0.8, 0.8, 1, 0.82, 0)
        if self.planned and self.planned > 0 then
            GameTooltip:AddDoubleLine(L['Planned'], self.planned .. '/' .. n.max, 0.8, 0.8, 0.8, 0, 1, 0.82)
            if self.levels then GameTooltip:AddDoubleLine(L['Level'], self.levels, 0.8, 0.8, 0.8, 0, 1, 0.82) end
        end
        if planMode then
            local plan = ActivePlan()
            local ok, why = CanAdd(plan and plan.order or {}, n.id)
            if not ok and why then GameTooltip:AddLine(why, 1, 0.3, 0.3, true) end
            GameTooltip:AddLine(L['Left-click: plan a point - Right-click: remove a point'], 0.6, 0.6, 0.6, true)
        elseif self.canLearn then
            GameTooltip:AddLine(L['Left-click: learn'], 0.3, 1, 0.3, true)
            GameTooltip:AddLine(L['Shift-click: link in chat'], 0.6, 0.6, 0.6, true)
        elseif self.why then
            GameTooltip:AddLine(self.why, 1, 0.3, 0.3, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    nodeButtons[i] = b
    return b
end

-- Linien liegen in der jeweiligen Baumflaeche (ueber deren Hintergrund, unter den Talenten)
local function GetLine(t, i)
    t.lines = t.lines or {}
    local l = t.lines[i]
    if l then return l end
    l = (t.lineFrame or t):CreateLine(nil, 'ARTWORK', nil, 1)
    l:SetThickness(3)
    t.lines[i] = l
    return l
end

-- Reihenfolge umsortieren: Schritt ziehen und ablegen; nur erlaubt, wenn jeder Schritt danach weiterhin
-- regelkonform lernbar ist (Punkte je Reihe, Voraussetzungen, Raenge)
local function CheckOrder(order)
    local out = {}
    for _, id in ipairs(order) do
        local ok, why = CanAdd(out, id)
        if not ok then return false, id, why end
        out[#out + 1] = id
    end
    return true
end

local function MovedOrder(order, from, to)
    local o = {}
    for i, id in ipairs(order) do o[i] = id end
    local id = table.remove(o, from)
    if to > from then to = to - 1 end
    table.insert(o, math.max(1, math.min(to, #o + 1)), id)
    return o
end

local drag   -- { from = Index, to = Index, ok = bool, why = Text }

local function DropIndex()
    local tl = win.timeline
    local child = tl.child
    local _, cy = GetCursorPosition()
    cy = cy / (child:GetEffectiveScale() or 1)
    local top = child:GetTop() or cy
    local plan = ActivePlan()
    local n = plan and #plan.order or 0
    local idx = math.floor((top - cy) / 20 + 0.5) + 1
    return math.max(1, math.min(idx, n + 1))
end

local function DragUpdate()
    if not drag then return end
    local tl = win.timeline
    local plan = ActivePlan()
    if not plan then return end
    -- automatisch scrollen am Rand
    local sf = tl.scroll
    local _, cy = GetCursorPosition()
    cy = cy / (sf:GetEffectiveScale() or 1)
    local sTop, sBottom = sf:GetTop() or 0, sf:GetBottom() or 0
    local maxScroll = sf:GetVerticalScrollRange() or 0
    if cy > sTop - 16 then sf:SetVerticalScroll(math.max(0, sf:GetVerticalScroll() - 6))
    elseif cy < sBottom + 16 then sf:SetVerticalScroll(math.min(maxScroll, sf:GetVerticalScroll() + 6)) end
    local to = DropIndex()
    if to ~= drag.to then
        drag.to = to
        if to == drag.from or to == drag.from + 1 then
            drag.ok, drag.why = true, nil
        else
            local ok, badID, why = CheckOrder(MovedOrder(plan.order, drag.from, to))
            local bn = badID and data and data.nodes[badID]
            drag.ok, drag.why = ok, (not ok) and ((bn and bn.name or '?') .. ': ' .. (why or '')) or nil
        end
    end
    local ind = tl.dropLine
    ind:ClearAllPoints()
    ind:SetPoint('TOPLEFT', tl.child, 'TOPLEFT', 0, -(to - 1) * 20 + 1)
    ind:SetPoint('RIGHT', tl.child, 'RIGHT', 0, 0)
    if drag.ok then ind:SetColorTexture(TQ[1], TQ[2], TQ[3], 1) else ind:SetColorTexture(1, 0.2, 0.2, 1) end
    ind:Show()
    local g = tl.ghost
    local x, y = GetCursorPosition()
    local sc = UIParent:GetEffectiveScale()
    g:ClearAllPoints()
    g:SetPoint('LEFT', UIParent, 'BOTTOMLEFT', x / sc + 14, y / sc)
    g.hint:SetText(drag.ok and '' or ('|cffff5050' .. (drag.why or '') .. '|r'))
    g:Show()
end

local function DragStop()
    if not drag then return end
    local plan = ActivePlan()
    local d = drag
    drag = nil
    local tl = win.timeline
    tl.dropLine:Hide(); tl.ghost:Hide()
    tl:SetScript('OnUpdate', nil)
    if not plan then return end
    if d.to and d.to ~= d.from and d.to ~= d.from + 1 then
        if d.ok then
            plan.order = MovedOrder(plan.order, d.from, d.to)
        elseif d.why and UIErrorsFrame then
            UIErrorsFrame:AddMessage(d.why, 1, 0.3, 0.3)
        end
    end
    TP:Refresh()
end

local function TimelineRow(i)
    local tl = win.timeline
    local r = timelineRows[i]
    if r then return r end
    if not tl.dropLine then
        tl.dropLine = tl.child:CreateTexture(nil, 'OVERLAY')
        tl.dropLine:SetHeight(2)
        tl.dropLine:Hide()
        local g = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
        Skin(g)
        g:SetFrameStrata('TOOLTIP')
        g:SetSize(200, 22)
        g.icon = g:CreateTexture(nil, 'ARTWORK')
        g.icon:SetSize(16, 16); g.icon:SetPoint('LEFT', 4, 0); g.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        g.text = Label(g, 12); g.text:SetPoint('LEFT', g.icon, 'RIGHT', 6, 0)
        g.hint = Label(g, 11); g.hint:SetPoint('TOPLEFT', g, 'BOTTOMLEFT', 2, -2)
        g:Hide()
        tl.ghost = g
    end
    r = CreateFrame('Button', nil, tl.child)
    r:SetHeight(20)
    r:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    r:RegisterForDrag('LeftButton')
    r.hl = r:CreateTexture(nil, 'BACKGROUND')
    r.hl:SetAllPoints(r)
    local hover = r:CreateTexture(nil, 'HIGHLIGHT')
    hover:SetAllPoints(r); hover:SetColorTexture(1, 1, 1, 0.06)
    r.lvl = Label(r, 12)
    r.lvl:SetPoint('LEFT', 4, 0)
    r.lvl:SetWidth(44)
    r.lvl:SetJustifyH('LEFT')
    r.icon = r:CreateTexture(nil, 'ARTWORK')
    r.icon:SetSize(16, 16)
    r.icon:SetPoint('LEFT', r.lvl, 'RIGHT', 2, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.text = Label(r, 12)
    r.text:SetPoint('LEFT', r.icon, 'RIGHT', 6, 0)
    r.text:SetPoint('RIGHT', r, 'RIGHT', -4, 0)
    r.text:SetJustifyH('LEFT')
    r.text:SetWordWrap(false)
    r:SetScript('OnEnter', function(self)
        if drag then return end
        local n = data and data.nodes[self.nodeID]
        if n then
            GameTooltip:SetOwner(self, 'ANCHOR_LEFT'); NodeTooltip(GameTooltip, n, self.stepRank)
            GameTooltip:AddLine(' ')
            GameTooltip:AddLine(L['Drag to reorder - Right-click: remove this step'], 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end
    end)
    r:SetScript('OnLeave', function() GameTooltip:Hide() end)
    r:SetScript('OnDragStart', function(self)
        local plan = ActivePlan()
        if not (plan and self.index) then return end
        GameTooltip:Hide()
        drag = { from = self.index }
        local n = data and data.nodes[self.nodeID]
        tl.ghost.icon:SetTexture(n and n.icon or 134400)
        tl.ghost.text:SetText(n and n.name or '?')
        tl.ghost:SetWidth(math.max(120, tl.ghost.text:GetStringWidth() + 36))
        tl:SetScript('OnUpdate', DragUpdate)
    end)
    r:SetScript('OnDragStop', DragStop)
    r:SetScript('OnClick', function(self, btn)
        if btn == 'LeftButton' then TryChatLink(data and data.nodes[self.nodeID], self.stepRank) return end
        if btn ~= 'RightButton' then return end
        local plan = ActivePlan()
        if not (plan and self.index) then return end
        table.remove(plan.order, self.index)
        plan.order = Revalidate(plan.order)
        TP:Refresh()
    end)
    timelineRows[i] = r
    return r
end

-- Standardmodus: darf das Talent jetzt gelernt werden? (echte Raenge)
local function CanLearn(n, realPts, unspent)
    if n.rank >= n.max then return false, L['Maximum rank reached.'] end
    local need = n.tier * POINTS_PER_TIER
    if (realPts[n.group] or 0) < need then
        return false, string.format(L['Requires %d points in %s.'], need, data.groups[n.group].name or '')
    end
    for _, rid in ipairs(n.req) do
        local r = data.nodes[rid]
        if r and r.rank < r.max then return false, string.format(L['Requires %s (%d/%d).'], r.name, r.rank, r.max) end
    end
    if unspent <= 0 then return false, L['No free talent points.'] end
    return true
end

local function TabColor(b, r, g, bl)
    local fs = b.GetFontString and b:GetFontString()
    if fs then fs:SetTextColor(r, g, bl) end
end

-- Reihenfolge der bereits gelernten Punkte: zuerst wie im Template, Rest in gueltiger Reihenfolge
local function LearnedSequence(plan)
    local remaining, total = {}, 0
    for _, n in ipairs(data.list) do if n.rank > 0 then remaining[n.id] = n.rank; total = total + n.rank end end
    local seq = {}
    local function take(id) if (remaining[id] or 0) > 0 then seq[#seq + 1] = id; remaining[id] = remaining[id] - 1 end end
    if plan then for _, id in ipairs(plan.order) do take(id) end end
    if #seq < total then
        for _, id in ipairs(OrderFromCurrent()) do take(id) end
        for id, r in pairs(remaining) do for _ = 1, r do take(id) end end
    end
    return seq
end

local function StripIcon(st, i)
    local b = st.icons[i]
    if b then return b end
    b = CreateFrame('Button', nil, st, 'BackdropTemplate')
    Skin(b, 'Default')
    b:SetScript('OnClick', function(self) TryChatLink(data and data.nodes[self.nodeID], self.stepRank) end)
    b.icon = b:CreateTexture(nil, 'ARTWORK')
    b.icon:SetPoint('TOPLEFT', 1, -1); b.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetScript('OnEnter', function(self)
        local n = data and data.nodes[self.nodeID]
        if not n then return end
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        NodeTooltip(GameTooltip, n, self.stepRank)
        GameTooltip:AddLine(' ')
        GameTooltip:AddDoubleLine(L['Level'], self.lvlText or '', 0.8, 0.8, 0.8, 1, 1, 1)
        if self.planned then GameTooltip:AddLine(L['Planned'], TQ[1], TQ[2], TQ[3]) else GameTooltip:AddLine(L['Learned'], 1, 0.82, 0) end
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    st.icons[i] = b
    return b
end

local function StripDot(st, i)
    local d = st.dots[i]
    if d then return d end
    d = st:CreateTexture(nil, 'OVERLAY')
    d:SetSize(5, 5)
    st.dots[i] = d
    return d
end

local function StripLabel(st, i)
    local l = st.labels[i]
    if l then return l end
    l = Label(st, 10)
    st.labels[i] = l
    return l
end

local function RefreshStrip(plan, firstLevel, x, y, w, h)
    local st = win.strip
    st:ClearAllPoints()
    st:SetPoint('TOPLEFT', win, 'TOPLEFT', x, y)
    st:SetSize(w, h)
    for _, b in ipairs(st.icons) do b:Hide() end
    for _, d in ipairs(st.dots) do d:Hide() end
    for _, l in ipairs(st.labels) do l:Hide() end
    local maxLevel = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    local n = math.max(1, maxLevel - firstLevel + 1)
    local pad = 10
    local slotW = (w - 2 * pad) / n
    local baseY = -22
    st.base:ClearAllPoints()
    st.base:SetPoint('TOPLEFT', st, 'TOPLEFT', pad, baseY)
    st.base:SetPoint('TOPRIGHT', st, 'TOPRIGHT', -pad, baseY)
    -- Abfolge: gelernt, danach die noch offenen Schritte des Templates
    local steps = {}
    for _, id in ipairs(LearnedSequence(plan)) do steps[#steps + 1] = { id = id } end
    if plan then
        for i, id in ipairs(plan.order) do
            if not StepLearned(plan.order, i) then steps[#steps + 1] = { id = id, planned = true } end
        end
    end
    local cnt, prevID, bi, di = {}, nil, 0, 0
    local size = math.max(10, math.min(24, math.floor(slotW) - 2))
    for i, sstep in ipairs(steps) do
        local lvl = firstLevel + i - 1
        if lvl > maxLevel then break end
        local node = data.nodes[sstep.id]
        if node then
            local cx = pad + (i - 0.5) * slotW
            local full = not sstep.planned and node.rank >= node.max
            local r, g, b2
            if sstep.planned then r, g, b2 = TQ[1], TQ[2], TQ[3]
            elseif full then r, g, b2 = 1, 0.82, 0
            else r, g, b2 = 0.4, 1, 0.4 end
            cnt[sstep.id] = (cnt[sstep.id] or 0) + 1
            if sstep.id ~= prevID then
                -- Talentwechsel: Symbol (auch wenn das Talent schon frueher vorkam), gleiches Talent direkt danach: Punkt
                bi = bi + 1
                local ic = StripIcon(st, bi)
                ic.nodeID, ic.planned, ic.lvlText, ic.stepRank = sstep.id, sstep.planned, tostring(lvl), cnt[sstep.id]
                ic:SetSize(size, size)
                ic:ClearAllPoints()
                ic:SetPoint('CENTER', st, 'TOPLEFT', cx, baseY + 1)
                ic:SetFrameLevel(st:GetFrameLevel() + 2)
                ic.icon:SetTexture(node.icon or 134400)
                ic.icon:SetDesaturated(false)
                ic.icon:SetAlpha(sstep.planned and 0.75 or 1)
                ic:SetBackdropBorderColor(r, g, b2)
                ic:Show()
            else
                -- weiterer Rang: Punkt auf dem Strahl
                di = di + 1
                local d = StripDot(st, di)
                d:ClearAllPoints()
                d:SetPoint('CENTER', st, 'TOPLEFT', cx, baseY + 1)
                d:SetColorTexture(r, g, b2, 1)
                d:Show()
            end
            prevID = sstep.id
        end
    end
    -- Stufen-Beschriftung (alle 5 Stufen, Anfang und Ende)
    local li = 0
    for lvl = firstLevel, maxLevel do
        if lvl == firstLevel or lvl == maxLevel or lvl % 5 == 0 then
            local i = lvl - firstLevel + 1
            if not (lvl ~= firstLevel and lvl ~= maxLevel and (lvl - firstLevel < 3 or maxLevel - lvl < 3)) then
                li = li + 1
                local l = StripLabel(st, li)
                l:ClearAllPoints()
                l:SetPoint('TOP', st, 'TOPLEFT', pad + (i - 0.5) * slotW, baseY - size / 2 - 4)
                local cur = (lvl == (UnitLevel('player') or 0))
                l:SetText((cur and '|cff00ffd2' or '|cff999999') .. lvl .. '|r')
                l:Show()
            end
        end
    end
    -- aktuelle Stufe
    local cur = UnitLevel('player') or firstLevel
    if cur >= firstLevel and cur <= maxLevel then
        st.now:ClearAllPoints()
        st.now:SetPoint('TOP', st, 'TOPLEFT', pad + (cur - firstLevel + 0.5) * slotW, -4)
        st.now:SetHeight(h - 8)
        st.now:Show()
    else
        st.now:Hide()
    end
    st:Show()
end

function TP:Refresh()
    if not (win and win:IsShown()) then return end
    data = ReadTalents()
    local active, groups = ActiveGroup(), NumGroups()
    if viewGroup and (viewGroup > groups or viewGroup > 2) then viewGroup = nil end
    local view = ViewGroup()
    local viewActive = (view == active)
    zeroRanks = planMode and not viewActive

    -- obere Leiste
    for g, b in ipairs(win.tabs) do
        local txt = (g == 1) and L['Primary specialization'] or L['Secondary specialization']
        if g == active then txt = txt .. ' |cff40ff40(' .. L['active'] .. ')|r' end
        b:SetText(txt)
        local avail = g <= groups
        b:SetEnabled(avail)
        b.tip = (not avail) and L['Dual specialization has not been learned yet.'] or nil
        if g == view then TabColor(b, TQ[1], TQ[2], TQ[3]) elseif avail then TabColor(b, 1, 1, 1) else TabColor(b, 0.4, 0.4, 0.4) end
    end
    if TP.UpdateRoleButtons then TP:UpdateRoleButtons() end
    win.modeBtn:SetText(planMode and ('|cff00ffd2' .. L['Planning mode: on'] .. '|r') or L['Planning mode: off'])
    win.planBar:SetShown(planMode)
    local plan = ActivePlan()
    local order = plan and plan.order or {}
    win.planBtn:SetText((plan and plan.name or L['No template']) .. '  v')
    win.autoCheck:SetChecked(Settings().autoLearn and true or false)

    local W, H = win:GetWidth(), win:GetHeight()
    local STRIP_H = 58
    local top, bottom = 64, planMode and 44 or (44 + STRIP_H + 6)
    local tlW = planMode and math.floor(W * 0.2) or 0
    local treeW = math.floor((W - 24 - (planMode and (tlW + 8) or 0) - 16) / 3)
    local treeH = H - top - bottom
    win.timeline:ClearAllPoints()
    win.timeline:SetPoint('TOPRIGHT', win, 'TOPRIGHT', -12, -top)
    win.timeline:SetSize(math.max(1, tlW), treeH)
    win.timeline:SetShown(planMode)

    for _, b in ipairs(nodeButtons) do b:Hide() end
    for _, t in ipairs(win.trees) do for _, l in ipairs(t.lines or {}) do l:Hide() end; t.lineCount = 0 end
    -- Hinweis fuer inaktive Spezialisierung
    local ov = win.inactive
    if not planMode and not viewActive then
        ov:ClearAllPoints()
        ov:SetPoint('TOPLEFT', win, 'TOPLEFT', 12, -top)
        ov:SetSize(treeW * 3 + 16, treeH)
        ov:SetFrameLevel(win:GetFrameLevel() + 30)
        ov.text:SetText(string.format(L['The %s is not active.'], view == 1 and L['Primary specialization'] or L['Secondary specialization']))
        ov:Show()
    else
        ov:Hide()
    end
    if not data then
        win.strip:Hide()
        win.info:SetText('|cffff5050' .. L['No talent data available.'] .. '|r')
        for _, t in ipairs(win.trees) do t:Hide() end
        zeroRanks = nil
        return
    end

    local firstLevel = FirstLevel()
    local unspent = UnspentPoints()
    local ranks, groupPts = Simulate(order)
    local realPts = {}
    for _, n in ipairs(data.list) do realPts[n.group] = (realPts[n.group] or 0) + n.rank end
    local stepsOf = {}
    for i, id in ipairs(order) do stepsOf[id] = stepsOf[id] or {}; table.insert(stepsOf[id], i) end
    local nextIdx, nextID = NextStep(order)

    local bi = 0
    local posOf = {}
    for gi, g in ipairs(data.groups) do
        local t = win.trees[gi]
        if t then
            t:ClearAllPoints()
            t:SetPoint('TOPLEFT', win, 'TOPLEFT', 12 + (gi - 1) * (treeW + 8), -top)
            t:SetSize(treeW, treeH)
            t:Show()
            t.icon:SetTexture(g.icon)
            t.name:SetText(g.name or '')
            ApplyArt(t, gi, treeW - 2, treeH - 2)
            if planMode then
                t.points:SetText(string.format('|cff00ffd2%d|r', groupPts[gi] or 0))
            else
                t.points:SetText(string.format('|cffffd100%d|r', realPts[gi] or 0))
            end
            local areaTop = 48
            local cell = math.min((treeW - 20) / math.max(4, g.cols), (treeH - areaTop - 10) / math.max(7, g.tiers))
            local size = math.floor(math.min(cell * 0.62, 46))
            local offX = (treeW - cell * g.cols) / 2
            for _, n in ipairs(g.nodes) do
                bi = bi + 1
                local b = NodeButton(bi)
                b.nodeID = n.id
                b:SetSize(size, size)
                b:ClearAllPoints()
                local cx = offX + n.col * cell + cell / 2
                local cy = areaTop + n.tier * cell + cell / 2 - 6
                b:SetPoint('CENTER', t, 'TOPLEFT', cx, -cy)
                b:SetFrameLevel(t.head:GetFrameLevel() + 1)
                posOf[n.id] = { t = t, x = cx, y = -cy }
                b.icon:SetTexture(n.icon or 134400)
                local planned = ranks[n.id] or 0
                local learned = zeroRanks and 0 or n.rank
                b.planned = planned
                b.canLearn, b.why = nil, nil
                if planMode then
                    -- Planungsmodus: nur der Plan zaehlt; gold = geplant und gelernt, tuerkis = geplant, gruen = waehlbar
                    local can = CanAdd(order, n.id)
                    if planned > 0 and learned >= planned then
                        b.icon:SetDesaturated(false); b.icon:SetAlpha(1); b:SetBackdropBorderColor(1, 0.82, 0)
                    elseif planned > 0 then
                        b.icon:SetDesaturated(false); b.icon:SetAlpha(1); b:SetBackdropBorderColor(TQ[1], TQ[2], TQ[3])
                    elseif can then
                        b.icon:SetDesaturated(false); b.icon:SetAlpha(0.8); b:SetBackdropBorderColor(0.4, 0.8, 0.4)
                    else
                        b.icon:SetDesaturated(true); b.icon:SetAlpha(0.5); b:SetBackdropBorderColor(0.25, 0.25, 0.25)
                    end
                    if planned > 0 or can then
                        local col = (planned > 0 and learned >= planned) and '|cffffd100' or (planned > 0 and '|cff00ffd2' or '|cffaaaaaa')
                        b.rank:SetText(col .. planned .. '/' .. n.max .. '|r'); b.rank:Show(); b.rankBg:Show()
                    else
                        b.rank:Hide(); b.rankBg:Hide()
                    end
                    local lv = {}
                    for _, si in ipairs(stepsOf[n.id] or {}) do
                        if not StepLearned(order, si) then lv[#lv + 1] = firstLevel + si - 1 end
                    end
                    if #lv > 0 then
                        local str = (#lv == 1) and tostring(lv[1]) or (lv[1] .. '-' .. lv[#lv])
                        b.levels = str
                        b.level:SetText('|cff00ffd2' .. str .. '|r'); b.level:Show()
                    else
                        b.levels = nil; b.level:Hide()
                    end
                else
                    -- Standardmodus: aktueller Stand wie im Blizzard-Fenster, Klick lernt
                    local can, why = CanLearn(n, realPts, unspent)
                    b.canLearn, b.why = can, why
                    if learned > 0 then
                        b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
                        if learned >= n.max then b:SetBackdropBorderColor(1, 0.82, 0) else b:SetBackdropBorderColor(0.4, 1, 0.4) end
                    elseif can then
                        b.icon:SetDesaturated(false); b.icon:SetAlpha(0.9); b:SetBackdropBorderColor(0.4, 1, 0.4)
                    else
                        b.icon:SetDesaturated(true); b.icon:SetAlpha(0.5); b:SetBackdropBorderColor(0.25, 0.25, 0.25)
                    end
                    if learned > 0 or can then
                        local col = (learned >= n.max) and '|cffffd100' or '|cff40ff40'
                        b.rank:SetText(col .. learned .. '/' .. n.max .. '|r'); b.rank:Show(); b.rankBg:Show()
                    else
                        b.rank:Hide(); b.rankBg:Hide()
                    end
                    b.levels = nil; b.level:Hide()
                end
                -- naechstes geplantes Talent hervorheben (auch im Standardmodus)
                b.glow:SetSize(size * 1.9, size * 1.9)
                b.glow:SetShown(n.id == nextID and (planMode or viewActive))
                b:Show()
            end
        end
    end
    for gi = #data.groups + 1, 3 do if win.trees[gi] then win.trees[gi]:Hide() end end

    -- Verbindungslinien (Voraussetzungen)
    for _, n in ipairs(data.list) do
        local a = posOf[n.id]
        for _, tid in ipairs(n.edges) do
            local bpos = posOf[tid]
            if a and bpos and a.t == bpos.t then
                a.t.lineCount = (a.t.lineCount or 0) + 1
                local l = GetLine(a.t, a.t.lineCount)
                l:SetStartPoint('TOPLEFT', a.t, a.x, a.y)
                l:SetEndPoint('TOPLEFT', a.t, bpos.x, bpos.y)
                local tn = data.nodes[tid]
                local lit = planMode and (ranks[tid] or 0) > 0 or (not planMode and tn and tn.rank > 0)
                if lit then
                    if planMode then l:SetColorTexture(TQ[1], TQ[2], TQ[3], 0.8) else l:SetColorTexture(1, 0.82, 0, 0.8) end
                else
                    l:SetColorTexture(0.35, 0.35, 0.35, 0.8)
                end
                l:SetDrawLayer('ARTWORK', 1)
                l:Show()
            end
        end
    end

    -- Timeline (nur Planungsmodus)
    if planMode then
        local tl = win.timeline
        local rowW = tl:GetWidth() - 34
        tl.child:SetWidth(rowW)
        for i, id in ipairs(order) do
            local r = TimelineRow(i)
            local n = data.nodes[id]
            r.nodeID = id
            r.stepRank = nil
            r.index = i
            r:ClearAllPoints()
            r:SetPoint('TOPLEFT', tl.child, 'TOPLEFT', 0, -(i - 1) * 20)
            r:SetWidth(rowW)
            local c = 0
            for k = 1, i do if order[k] == id then c = c + 1 end end
            r.stepRank = c
            r.lvl:SetText((L['Lvl'] or 'Lvl') .. ' ' .. (firstLevel + i - 1))
            r.icon:SetTexture(n and n.icon or 134400)
            local done = StepLearned(order, i)
            local txt = (n and n.name or '?') .. ' ' .. c .. '/' .. (n and n.max or 1)
            if done then
                r.text:SetText('|cff888888' .. txt .. '|r'); r.lvl:SetTextColor(0.5, 0.5, 0.5); r.icon:SetDesaturated(true)
                r.hl:SetColorTexture(0, 0, 0, 0)
            elseif i == nextIdx then
                r.text:SetText('|cffffffff' .. txt .. '|r'); r.lvl:SetTextColor(TQ[1], TQ[2], TQ[3]); r.icon:SetDesaturated(false)
                r.hl:SetColorTexture(0, 1, 0.82, 0.18)
            else
                r.text:SetText(txt); r.lvl:SetTextColor(1, 0.82, 0); r.icon:SetDesaturated(false)
                r.hl:SetColorTexture(0, 0, 0, 0)
            end
            r:Show()
        end
        for i = #order + 1, #timelineRows do timelineRows[i]:Hide() end
        tl.child:SetHeight(math.max(10, #order * 20))
    end

    -- Infozeile
    local nextN = nextID and data.nodes[nextID]
    local sep = '   |cff888888|||r   '
    local s
    if planMode then
        s = string.format(L['Planned: %d / %d points'], #order, MaxPoints())
        s = s .. sep .. string.format(L['First point at level %d'], firstLevel)
        if nextN then s = s .. sep .. string.format(L['Next: %s (level %d)'], '|cff00ffd2' .. nextN.name .. '|r', firstLevel + nextIdx - 1) end
    else
        local d = {}
        for i = 1, math.max(3, #data.groups) do d[i] = tostring(realPts[i] or 0) end
        s = L['Distribution'] .. ': |cffffd100' .. table.concat(d, '/') .. '|r'
        if plan then s = s .. sep .. L['Template'] .. ': |cff00ffd2' .. plan.name .. '|r' end
        if nextN and viewActive then s = s .. sep .. string.format(L['Next planned talent: %s'], '|cff00ffd2' .. nextN.name .. '|r') end
    end
    if viewActive and unspent > 0 then s = s .. sep .. '|cffffd100' .. string.format(L['%d unspent point(s)'], unspent) .. '|r' end
    win.info:SetText(s)
    win.learnBtn:SetEnabled(viewActive and nextN ~= nil and unspent > 0 and not InCombatLockdown())
    if TP.UpdateDatatexts then TP:UpdateDatatexts() end
    -- Zeitstrahl im Standardmodus
    if not planMode and viewActive then
        RefreshStrip(plan, firstLevel, 12, -(top + treeH + 6), W - 24, STRIP_H)
    else
        win.strip:Hide()
    end
    zeroRanks = nil
end

-- Groesse: 90 % des Blizzard-Talentfensters (falls bekannt)
local function BlizzTalentFrame()
    for _, n in ipairs({ 'PlayerSpellsFrame', 'ClassTalentFrame', 'PlayerTalentFrame', 'TalentFrame' }) do
        local f = _G[n]
        if f and f.GetWidth and (f:GetWidth() or 0) > 200 then return f end
    end
end

function TP:Toggle()
    if InCombatLockdown() and not win then Print(L['Not possible in combat.']) return end
    if not win then BuildWindow() end
    if win:IsShown() then win:Hide() return end
    local bf = BlizzTalentFrame()
    local w, h = 1300, 760
    if bf then
        local s = (bf:GetEffectiveScale() or 1) / (win:GetEffectiveScale() or 1)
        w, h = bf:GetWidth() * s * 0.9, bf:GetHeight() * s * 0.9
    end
    win:SetSize(math.max(1120, w), math.max(560, h))
    planMode, viewGroup = false, nil   -- beim Oeffnen: aktuelle Talente der aktiven Spezialisierung
    win:Show()
    if AUI.UpdateTalentPlannerBorders then pcall(AUI.UpdateTalentPlannerBorders, AUI) end
    TP:Refresh()
end

-- Blizzard-Talentfenster oeffnen (auch wenn die Taste auf den Planer umgelegt ist)
function TP:OpenBlizzard()
    if InCombatLockdown() then Print(L['Not possible in combat.']) return end
    local fns = {
        function() return _G.ToggleTalentFrame and (_G.ToggleTalentFrame() or true) end,
        function() local u = _G.PlayerSpellsUtil; return u and u.ToggleClassTalentOrSpecFrame and (u.ToggleClassTalentOrSpecFrame() or true) end,
        function() local u = _G.PlayerSpellsUtil; return u and u.ToggleClassTalentFrame and (u.ToggleClassTalentFrame() or true) end,
    }
    for _, fn in ipairs(fns) do
        local ok, done = pcall(fn)
        if ok and done then return end
    end
end

--==========================================================================--
-- TALENT-TASTE (Standard N) OEFFNET DEN PLANER
--==========================================================================--
local keyOwner, keyButton, keyApplied, keyPending
local BINDINGS = { 'TOGGLETALENTS', 'TOGGLECLASSTALENTS' }

local function TalentKeys()
    local keys, seen = {}, {}
    for _, action in ipairs(BINDINGS) do
        local ok, k1, k2 = pcall(GetBindingKey, action)
        if ok then
            for _, k in ipairs({ k1, k2 }) do
                if type(k) == 'string' and not seen[k] then seen[k] = true; keys[#keys + 1] = k end
            end
        end
    end
    return keys
end

function TP:UpdateKeyBinding()
    if InCombatLockdown() then keyPending = true return end
    keyPending = false
    if not keyOwner then
        keyOwner = CreateFrame('Frame', 'AUI_TalentPlannerKeyOwner', UIParent)
        keyButton = CreateFrame('Button', 'AUI_TalentPlannerToggleBtn', UIParent)
        keyButton:Hide()
        keyButton:RegisterForClicks('AnyUp', 'AnyDown')
        local last = 0
        keyButton:SetScript('OnClick', function()
            local now = GetTime()
            if now - last < 0.2 then return end   -- Tastendruck kann Down und Up melden
            last = now
            TP:Toggle()
        end)
    end
    local keys = (Settings().replaceKey ~= false) and TalentKeys() or {}
    local sig = table.concat(keys, ',')
    if keyApplied == sig then return end
    keyApplied = sig
    ClearOverrideBindings(keyOwner)
    for _, k in ipairs(keys) do SetOverrideBindingClick(keyOwner, false, k, 'AUI_TalentPlannerToggleBtn', 'LeftButton') end
end

--==========================================================================--
-- KNOPF AM BLIZZARD-TALENTFENSTER
--==========================================================================--
local function AttachButton()
    local bf = BlizzTalentFrame()
    if not bf then return end
    if not bf.auiArtHooked then
        bf.auiArtHooked = true
        bf:HookScript('OnShow', function(self) C_Timer.After(0.5, function() ScanBlizzardArt(self) end) end)
        if bf:IsShown() then C_Timer.After(0.5, function() ScanBlizzardArt(bf) end) end
    end
    if bf.auiPlannerBtn then bf.auiPlannerBtn:SetShown(Enabled()) return end
    local b = MakeButton(bf, '|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI:14:14|t ' .. L['Talent planner'], 150, function() TP:Toggle() end)
    b:SetPoint('TOPLEFT', bf, 'TOPLEFT', 12, -8)
    b:SetFrameLevel(bf:GetFrameLevel() + 20)
    bf.auiPlannerBtn = b
    b:SetShown(Enabled())
end
function TP:UpdateAttachButton() AttachButton() end

--==========================================================================--
-- KLEINES MENUE (fuer den Infotext)
--==========================================================================--
local menu
local function ShowMenu(anchor, items)
    if not menu then
        menu = CreateFrame('Frame', 'AUI_TalentDTMenu', E.UIParent, 'BackdropTemplate')
        Skin(menu)
        menu:SetFrameStrata('FULLSCREEN_DIALOG')
        menu:EnableMouse(true)
        menu:SetClampedToScreen(true)
        menu.rows = {}
        tinsert(UISpecialFrames, 'AUI_TalentDTMenu')
        menu:Hide()
        menu:SetScript('OnUpdate', function(self, el)
            local function over(f) return f and f.IsMouseOver and f:IsMouseOver() end
            if over(self) or over(self.anchor) then self.away = 0 return end
            self.away = (self.away or 0) + el
            if self.away > 1.5 then self:Hide() end
        end)
    end
    if menu:IsShown() and menu.anchor == anchor then menu:Hide() return end
    menu.anchor, menu.away = anchor, 0
    local w, y = 180, -4
    for i, it in ipairs(items) do
        local b = menu.rows[i]
        if not b then
            b = CreateFrame('Button', nil, menu)
            b:SetHeight(18)
            b.hl = b:CreateTexture(nil, 'HIGHLIGHT'); b.hl:SetAllPoints(b); b.hl:SetColorTexture(0, 1, 0.82, 0.15)
            b.text = Label(b, 12)
            b.text:SetPoint('LEFT', 8, 0)
            menu.rows[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', menu, 'TOPLEFT', 4, y)
        b:SetPoint('RIGHT', menu, 'RIGHT', -4, 0)
        if it.title then
            b.text:SetText('|cffffd100' .. it.text .. '|r')
            b:EnableMouse(false); b.hl:SetAlpha(0)
        else
            local mark = it.checked and '|cff00ffd2>|r ' or '   '
            b.text:SetText(mark .. (it.disabled and ('|cff777777' .. it.text .. '|r') or it.text))
            b:EnableMouse(not it.disabled); b.hl:SetAlpha(1)
            b:SetScript('OnClick', function() menu:Hide(); if it.func then it.func() end end)
        end
        b:Show()
        w = math.max(w, b.text:GetStringWidth() + 24)
        y = y - 18
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(w, -y + 4)
    menu:ClearAllPoints()
    local _, ay = anchor:GetCenter()
    if ay and ay > (GetScreenHeight() / 2) then
        menu:SetPoint('TOP', anchor, 'BOTTOM', 0, -4)
    else
        menu:SetPoint('BOTTOM', anchor, 'TOP', 0, 4)
    end
    menu:Show()
end

--==========================================================================--
-- INFOTEXT "A-UI Talente": Template-Name mit Rollensymbol; Klick = Spezialisierung und Rolle waehlen
--==========================================================================--
local DT = E:GetModule('DataTexts', true)

local function DTText()
    local g = ActiveGroup()
    local plan = ActivePlan(g)
    local role = TP:GetRole(g)
    local spec = (g == 1) and L['Primary specialization'] or L['Secondary specialization']
    local s = L['Specialization'] .. ': |cffffffff' .. spec .. '|r'
    if plan then s = s .. ' - |cff00ffd2' .. plan.name .. '|r' end
    return s .. ' ' .. TP:RoleMarkup(role, 14)
end

function TP:UpdateDatatexts()
    for panel in pairs(dtPanels) do
        if panel.text then panel.text:SetText(DTText()) end
    end
end

local function DT_OnEvent(self)
    dtPanels[self] = true
    self.text:SetText(DTText())
end

local function DT_OnClick(self, button)
    if button == 'RightButton' then TP:Toggle() return end
    local g, groups = ActiveGroup(), NumGroups()
    local manual = TP:ManualRole(g)
    local items = {
        { title = true, text = L['Specialization'] or 'Spezialisierung' },
    }
    for i = 1, 2 do
        local plan = ActivePlan(i)
        local label = (i == 1 and L['Primary specialization'] or L['Secondary specialization'])
            .. (plan and ('  |cff888888' .. plan.name .. '|r') or '')
        items[#items + 1] = { text = label, checked = (i == g), disabled = (i > groups),
            func = function()
                if i == g then return end
                if InCombatLockdown() then Print(L['Not possible in combat.']) return end
                if not ActivateGroup(i) then Print(L['Could not switch specialization.']) end
            end }
    end
    items[#items + 1] = { title = true, text = L['Role'] or ROLE or 'Rolle' }
    items[#items + 1] = { text = L['Automatic'] .. '  ' .. TP:RoleMarkup(TP:AutoRole(g), 12), checked = (manual == nil),
        func = function() TP:SetRole(g, nil) end }
    for _, r in ipairs(ROLES) do
        items[#items + 1] = { text = TP:RoleMarkup(r, 12) .. ' ' .. L[ROLE_NAMES[r]], checked = (manual == r),
            func = function() TP:SetRole(g, r) end }
    end
    items[#items + 1] = { title = true, text = ' ' }
    items[#items + 1] = { text = L['Open talent planner'], func = function() TP:Toggle() end }
    ShowMenu(self, items)
end

local function DT_OnEnter(self)
    if DT and DT.SetupTooltip then DT:SetupTooltip(self) end
    local tip = (DT and DT.tooltip) or GameTooltip
    tip:ClearLines()
    local g = ActiveGroup()
    local plan = ActivePlan(g)
    local role, auto = TP:GetRole(g)
    tip:AddLine('|TInterface\\AddOns\\ElvUI_A-UI\\media\\A-UI:16:16|t |cff00ffd2A-UI|r ' .. L['Talents'], 1, 1, 1)
    tip:AddLine(' ')
    tip:AddDoubleLine(L['Specialization'], g == 1 and L['Primary specialization'] or L['Secondary specialization'], 1, 0.82, 0, 1, 1, 1)
    tip:AddDoubleLine(L['Template'], plan and plan.name or '-', 1, 0.82, 0, 0, 1, 0.82)
    tip:AddDoubleLine(L['Role'], TP:RoleMarkup(role, 14) .. ' ' .. L[ROLE_NAMES[role]] .. (auto and (' |cff888888(' .. L['Automatic'] .. ')|r') or ''), 1, 0.82, 0, 1, 1, 1)
    tip:AddLine(' ')
    tip:AddDoubleLine(L['Left Click:'], L['Switch specialization / role'], 1, 0.82, 0, 1, 1, 1)
    tip:AddDoubleLine(L['Right Click:'], L['Open talent planner'], 1, 0.82, 0, 1, 1, 1)
    tip:Show()
end

if DT and DT.RegisterDatatext then
    DT:RegisterDatatext('A-UI Talents', 'A-UI', { 'PLAYER_ENTERING_WORLD', 'ACTIVE_TALENT_GROUP_CHANGED', 'TRAIT_CONFIG_UPDATED', 'PLAYER_ROLES_ASSIGNED' },
        DT_OnEvent, nil, DT_OnClick, DT_OnEnter, nil, 'A-UI ' .. L['Talents'])
end

--==========================================================================--
-- EREIGNISSE
--==========================================================================--
local function OnTalentsChanged(event)
    if event == 'TRAIT_CONFIG_UPDATED' or event == 'CONFIG_COMMIT_FAILED' then TP:CommitDone() end
    if win and win:IsShown() then C_Timer.After(0.2, function() TP:Refresh() end) end
    if TP.RoleChanged then TP:RoleChanged() end
end

function TP:OnLevelUp()
    C_Timer.After(1.5, function()
        data = ReadTalents()
        local plan = ActivePlan(ActiveGroup())
        if not (data and plan) then return end
        if not Enabled() then return end
        if Settings().autoLearn and not InCombatLockdown() then
            if TP:LearnNext() > 0 then return end
        end
        if Settings().notify then
            local idx, id = NextStep(plan.order)
            local n = id and data.nodes[id]
            if n and UnspentPoints() > 0 then
                Print(string.format(L['Next planned talent: %s'], '|cff00ffd2' .. n.name .. '|r'))
            end
        end
        OnTalentsChanged()
    end)
end

function TP:Initialize()
    Store()
    self:RegisterEvent('PLAYER_LEVEL_UP', 'OnLevelUp')
    for _, e in ipairs({ 'CONFIG_COMMIT_FAILED', 'ACTIVE_TALENT_GROUP_CHANGED', 'PLAYER_SPECIALIZATION_CHANGED', 'TRAIT_CONFIG_UPDATED', 'TRAIT_NODE_CHANGED', 'PLAYER_TALENT_UPDATE', 'CHARACTER_POINTS_CHANGED', 'ACTIVE_COMBAT_CONFIG_CHANGED' }) do
        pcall(self.RegisterEvent, self, e, OnTalentsChanged)
    end
    self:RegisterEvent('PLAYER_REGEN_ENABLED', function()
        OnTalentsChanged()
        if keyPending then TP:UpdateKeyBinding() end
        if TP.rolePending then TP:ApplyRole() end
    end)
    for _, e in ipairs({ 'GROUP_ROSTER_UPDATE', 'PLAYER_ENTERING_WORLD', 'ROLE_POLL_BEGIN', 'PLAYER_ROLES_ASSIGNED' }) do
        pcall(self.RegisterEvent, self, e, function() TP:RoleChanged() end)
    end
    self:RegisterEvent('UPDATE_BINDINGS', function() C_Timer.After(0, function() TP:UpdateKeyBinding() end) end)
    C_Timer.After(1, function() TP:UpdateKeyBinding() end)
    self:RegisterEvent('PLAYER_REGEN_DISABLED', OnTalentsChanged)
    self:RegisterEvent('ADDON_LOADED', function() C_Timer.After(0, AttachButton) end)
    C_Timer.After(2, AttachButton)
    if _G.ToggleTalentFrame then hooksecurefunc('ToggleTalentFrame', function() C_Timer.After(0, AttachButton) end) end
end

SLASH_AUIPLAN1 = '/auiplan'
SlashCmdList.AUIPLAN = function(msg)
    if msg and msg:lower():match('^%s*art') then
        local bf = BlizzTalentFrame()
        if bf then ScanBlizzardArt(bf) end
        for i = 1, 3 do
            local a = ArtFor(i)
            Print(string.format('Baum %d: %s', i, a and tostring(a.pieces[1].file) or '|cffff5050-|r'))
        end
        local sc = Store().TalentArt and Store().TalentArt[ClassKey()]
        for i, s in ipairs(sc or {}) do Print(string.format('Scan %d: %s %s (%dx%d)', i, tostring(s.atlas), tostring(s.file), s.w, s.h)) end
        Print('Blizzard-Fenster: ' .. (bf and (bf:GetName() or '?') or '-') .. ', Tasten: ' .. table.concat(TalentKeys(), ', '))
        return
    end
    TP:Toggle()
end

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Talentplaner
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    root.args.talentPlanner = {
        order = 62, type = 'group', name = L['Talent planner'],
        args = {
            info = { order = 1, type = 'description', width = 'full', name = L['TALENTPLANNER_INFO'] .. '\n' },
            enable = { order = 2, type = 'toggle', name = L['Use the A-UI talent planner instead of the Blizzard talent frame'], width = 'full',
                desc = L['The talent key (default N) and the button on the talent frame open the A-UI talent planner. When off, the Blizzard talent frame is used and all other talent planner settings are disabled.'],
                get = function() return Enabled() end,
                set = function(_, v) Settings().replaceKey = v; TP:UpdateKeyBinding(); TP:UpdateAttachButton() end },
            spacer = { order = 2.5, type = 'description', width = 'full', name = ' ' },
            open = { order = 3, type = 'execute', name = L['Open talent planner'], disabled = Disabled, func = function() TP:Toggle() end },
            autoLearn = { order = 4, type = 'toggle', name = L['Learn automatically on level up'], width = 'full', disabled = Disabled,
                desc = L['Learns the next planned talents automatically when you gain a talent point.'],
                get = function() return Settings().autoLearn end, set = function(_, v) Settings().autoLearn = v end },
            firstLevel = { order = 5, type = 'range', name = L['First talent point at level'], min = 0, max = 10, step = 1, disabled = Disabled,
                desc = L['0 = automatic (from your spent and free points; legacy bonuses can move it to e.g. level 5).'],
                get = function() return Settings().firstLevel or 0 end,
                set = function(_, v) Settings().firstLevel = v; TP:Refresh() end },
            notify = { order = 6, type = 'toggle', name = L['Chat hint for the next talent'], width = 'full', disabled = Disabled,
                get = function() return Settings().notify end, set = function(_, v) Settings().notify = v end },
            applyRole = { order = 7, type = 'toggle', name = L['Set role automatically in groups'], width = 'full', disabled = Disabled,
                desc = L['Sets your group and group finder role from the talent planner (suggested from your talent distribution, changeable in the planner and the talent info text).'],
                get = function() return Settings().applyRole ~= false end,
                set = function(_, v) Settings().applyRole = v; TP:RoleChanged(true) end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiTalentPlannerHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiTalentPlannerHooked = true
    end
end

E:RegisterModule(TP:GetName())
