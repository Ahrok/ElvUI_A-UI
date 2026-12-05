--==========================================================================--
-- ElvUI_A-UI - Quest-Tracker (v1.0, Forever / TBC)
-- Eigener Tracker statt Blizzards Zielverfolgung:
--   * A-UI-Optik (ElvUI-Rahmen, Faerbung-Modul), Fortschrittsbalken statt "7/10"
--   * nach Zone gruppiert (aktuelle Zone oben), Dungeon-/Gruppenquests getrennt, Trennlinien
--   * sortiert nach Entfernung, Stufe oder Name; fertige Quests oben oder unten
--   * Stufe in Schwierigkeitsfarbe, Kennzeichen (Elite, Gruppe, Dungeon, Raid), Entfernung
--   * Questgegenstaende als Knopf, Klick: Questlog / Karte, Shift: verlinken, Strg: nicht mehr verfolgen,
--     Rechtsklick: Menue (teilen, auf der Karte zeigen, nicht verfolgen, abbrechen)
--   * klappt im Kampf und/oder in Instanzen automatisch ein
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

P.AUI = P.AUI or {}
P.AUI.questTracker = {
    enable = true,
    hideBlizzard = true,
    showAll = false,            -- false = nur verfolgte Quests, true = alle Quests im Log
    groupByZone = true,
    separateDungeons = true,
    sortBy = 'distance',        -- distance, level, name, log
    completedPos = 'top',       -- top, bottom
    showLevel = true,
    showTags = true,
    showDistance = true,
    progressBars = true,
    hideDoneObjectives = false,
    separators = true,
    collapseCombat = false,
    collapseInstance = true,
    width = 260,
    maxHeight = 520,
    fontSize = 12,
    showBackdrop = true,
    bgAlpha = 0.6,
    showBorder = true,
    autoTrack = false,          -- neu angenommene Quests automatisch verfolgen
    autoAccept = false,         -- Quests automatisch annehmen
    autoTurnIn = false,         -- Quests automatisch abgeben (nur ohne Belohnungsauswahl)
    showAutoBoxes = true,       -- Schalter in der Kopfzeile
}

local function DB()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.questTracker = E.db.AUI.questTracker or {}
    local db = E.db.AUI.questTracker
    for k, v in pairs(P.AUI.questTracker) do if db[k] == nil then db[k] = v end end
    return db
end

local CQ = C_QuestLog or {}
local TEX = E.media and E.media.normTex or 'Interface\\TargetingFrame\\UI-StatusBar'

--==========================================================================--
-- QUESTLOG LESEN (alte und neue Schnittstelle)
--==========================================================================--
local function NumEntries()
    if CQ.GetNumQuestLogEntries then return (CQ.GetNumQuestLogEntries()) end
    return (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
end

-- { title, level, questID, isHeader, isComplete, suggestedGroup, logIndex }
local function EntryInfo(i)
    if CQ.GetInfo then
        local ok, info = pcall(CQ.GetInfo, i)
        if ok and type(info) == 'table' then
            return { title = info.title, level = info.level, questID = info.questID, isHeader = info.isHeader,
                     isCollapsed = info.isCollapsed, suggestedGroup = info.suggestedGroup or 0, logIndex = i,
                     isComplete = (CQ.IsComplete and info.questID and CQ.IsComplete(info.questID)) or info.isComplete }
        end
    end
    if GetQuestLogTitle then
        local title, level, a3, a4, a5, a6, a7, a8, a9 = GetQuestLogTitle(i)
        if not title then return nil end
        -- Classic: title, level, suggestedGroup, isHeader, isCollapsed, isComplete, frequency, questID
        -- aeltere: title, level, questTag, suggestedGroup, isHeader, isCollapsed, isComplete, isDaily, questID
        if type(a3) == 'string' then
            return { title = title, level = level, suggestedGroup = tonumber(a4) or 0, isHeader = a5, isCollapsed = a6,
                     isComplete = a7, questID = a9, logIndex = i, tagText = a3 }
        end
        return { title = title, level = level, suggestedGroup = tonumber(a3) or 0, isHeader = a4, isCollapsed = a5,
                 isComplete = a6, questID = a8, logIndex = i }
    end
end

local function IsWatched(q)
    if CQ.GetQuestWatchType and q.questID then return CQ.GetQuestWatchType(q.questID) ~= nil end
    if CQ.IsQuestWatched and q.questID then return CQ.IsQuestWatched(q.questID) end
    if IsQuestWatched then return IsQuestWatched(q.logIndex) end
    return true
end

local function SetWatched(q, on)
    if on then
        if CQ.AddQuestWatch and q.questID then pcall(CQ.AddQuestWatch, q.questID) elseif AddQuestWatch then AddQuestWatch(q.logIndex) end
    else
        if CQ.RemoveQuestWatch and q.questID then pcall(CQ.RemoveQuestWatch, q.questID) elseif RemoveQuestWatch then RemoveQuestWatch(q.logIndex) end
    end
end

-- Ziele: { text, done, have, need }
local function Objectives(q)
    local out = {}
    if CQ.GetQuestObjectives and q.questID then
        local ok, list = pcall(CQ.GetQuestObjectives, q.questID)
        if ok and type(list) == 'table' and #list > 0 then
            for _, o in ipairs(list) do
                out[#out + 1] = { text = o.text or '', done = o.finished, have = o.numFulfilled, need = o.numRequired }
            end
            return out
        end
    end
    if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for j = 1, (GetNumQuestLeaderBoards(q.logIndex) or 0) do
            local text, _, done = GetQuestLogLeaderBoard(j, q.logIndex)
            if text then
                local have, need = text:match('(%d+)%s*/%s*(%d+)')
                out[#out + 1] = { text = text, done = done, have = tonumber(have), need = tonumber(need) }
            end
        end
    end
    return out
end

-- Kennzeichen: 'DUNGEON', 'RAID', 'GROUP', 'ELITE', 'PVP' oder nil
local TAG_IDS = { [81] = 'DUNGEON', [62] = 'RAID', [1] = 'GROUP', [41] = 'PVP', [85] = 'DUNGEON', [88] = 'RAID', [89] = 'RAID' }
local function QuestTag(q)
    local id, name
    if CQ.GetQuestTagInfo and q.questID then
        local ok, info = pcall(CQ.GetQuestTagInfo, q.questID)
        if ok and type(info) == 'table' then id, name = info.tagID, info.tagName end
    end
    if not id and GetQuestTagInfo and q.questID then
        local ok, a, b = pcall(GetQuestTagInfo, q.questID)
        if ok then id, name = a, b end
    end
    if id and TAG_IDS[id] then return TAG_IDS[id] end
    local text = string.lower(tostring(name or q.tagText or ''))
    if text:find('dungeon') or text:find('verlies') then return 'DUNGEON' end
    if text:find('raid') or text:find('schlachtzug') then return 'RAID' end
    if text:find('elite') then return 'ELITE' end
    if (q.suggestedGroup or 0) > 1 then return 'GROUP' end
    return nil
end

local function Distance(q)
    if not (CQ.GetDistanceSqToQuest and q.questID) then return nil end
    local ok, d2 = pcall(CQ.GetDistanceSqToQuest, q.questID)
    if ok and type(d2) == 'number' and d2 > 0 then return math.sqrt(d2) end
end

local function SpecialItem(q)
    if not GetQuestLogSpecialItemInfo then return nil end
    local ok, link, icon = pcall(GetQuestLogSpecialItemInfo, q.logIndex)
    if ok and link then return link, icon end
end

local function QuestLink(q)
    if not GetQuestLink then return nil end
    for _, arg in ipairs({ q.questID, q.logIndex }) do
        if arg then
            local ok, link = pcall(GetQuestLink, arg)
            if ok and link then return link end
        end
    end
end

local function LevelColor(level)
    local c = GetQuestDifficultyColor and GetQuestDifficultyColor(level or 1)
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0
end

-- alle (verfolgten) Quests, nach Zone
local function Collect()
    local db = DB()
    local zone, list = nil, {}
    for i = 1, NumEntries() do
        local q = EntryInfo(i)
        if q then
            if q.isHeader then
                zone = q.title
            elseif q.title and (db.showAll or IsWatched(q)) then
                q.zone = zone or OTHER or 'Sonstige'
                q.tag = QuestTag(q)
                q.dist = Distance(q)
                q.objectives = Objectives(q)
                q.complete = (q.isComplete == 1 or q.isComplete == true)
                if not q.complete and #q.objectives > 0 then
                    local all = true
                    for _, o in ipairs(q.objectives) do if not o.done then all = false break end end
                    q.complete = all
                end
                list[#list + 1] = q
            end
        end
    end
    return list
end

local TAG_TEXT = { DUNGEON = 'Dungeon', RAID = 'Raid', GROUP = 'Group', ELITE = 'Elite', PVP = 'PvP' }
local TAG_COLOR = { DUNGEON = 'ff4fa3ff', RAID = 'ffff6a3d', GROUP = 'ffffc040', ELITE = 'ffffd100', PVP = 'ffff4040' }

-- Kategorien (Gebiete / Dungeons / Raids) mit Untergruppen je Gebiet bzw. Instanz - wie im Questlog.
-- Die Kategorie mit dem aktuellen Aufenthaltsort steht oben, darin die aktuelle Zone zuerst.
local function Groups(list)
    local db = DB()
    local here = GetRealZoneText and GetRealZoneText() or ''
    local cats, byCat = {}, {}
    local CAT_PRIO = { ZONE = 1, DUNGEON = 2, RAID = 3 }
    local function C(id)
        local c = byCat[id]
        if not c then
            c = { id = id, groups = {}, byName = {}, count = 0, prio = CAT_PRIO[id] or 1 }
            c.name = (id == 'RAID' and L['Raids']) or (id == 'DUNGEON' and L['Dungeons']) or L['Zones']
            byCat[id] = c; cats[#cats + 1] = c
        end
        return c
    end
    for _, q in ipairs(list) do
        local cid = 'ZONE'
        if db.separateDungeons and (q.tag == 'DUNGEON' or q.tag == 'RAID') then cid = q.tag end
        local name = q.zone
        if cid == 'ZONE' and not db.groupByZone then name = L['Quests'] end
        local c = C(cid)
        local g = c.byName[name]
        if not g then
            g = { name = name, key = cid .. ':' .. tostring(name), quests = {}, here = (name == here) }
            c.byName[name] = g; c.groups[#c.groups + 1] = g
        end
        g.quests[#g.quests + 1] = q
        c.count = c.count + 1
        if g.here then c.here = true end
    end
    local function key(q)
        if db.sortBy == 'distance' then return q.dist or 1e9 end
        if db.sortBy == 'level' then return q.level or 0 end
        if db.sortBy == 'name' then return q.title or '' end
        return q.logIndex
    end
    local function minDist(g)
        local m = 1e9
        for _, q in ipairs(g.quests) do if q.dist and q.dist < m then m = q.dist end end
        return m
    end
    for _, c in ipairs(cats) do
        for _, g in ipairs(c.groups) do
            table.sort(g.quests, function(a, b)
                if a.complete ~= b.complete then
                    if db.completedPos == 'top' then return a.complete else return b.complete end
                end
                local ka, kb = key(a), key(b)
                if ka ~= kb then return ka < kb end
                return (a.logIndex or 0) < (b.logIndex or 0)
            end)
            g.dist = minDist(g)
        end
        table.sort(c.groups, function(a, b)
            if a.here ~= b.here then return a.here end
            if db.sortBy == 'distance' and a.dist ~= b.dist then return a.dist < b.dist end
            return tostring(a.name) < tostring(b.name)
        end)
    end
    table.sort(cats, function(a, b)
        if (a.here or false) ~= (b.here or false) then return a.here or false end
        return a.prio < b.prio
    end)
    return cats
end

--==========================================================================--
-- FENSTER
--==========================================================================--
local tracker, content
local collapsed, groupCollapsed = false, {}
local override = false          -- im Kampf/in Instanzen von Hand wieder aufgeklappt
local holder                     -- geschuetzter Halter fuer die Questgegenstand-Knoepfe
local headers, rows, lines, bars, seps, items = {}, {}, {}, {}, {}, {}
local pendingItems = false

local function Font(fs, size, flags)
    if fs.FontTemplate then fs:FontTemplate(nil, size, flags or 'OUTLINE')
    else fs:SetFont(STANDARD_TEXT_FONT, size, flags or 'OUTLINE') end
end

-- Rechtsklick-Menue
local menu
local function ShowMenu(anchor, q)
    if not menu then
        menu = CreateFrame('Frame', 'AUI_QuestTrackerMenu', E.UIParent, 'BackdropTemplate')
        menu:SetTemplate('Transparent')
        menu:SetFrameStrata('DIALOG')
        menu:EnableMouse(true)
        menu.buttons = {}
        menu:Hide()
        menu:SetScript('OnUpdate', function(self)
            if not self:IsMouseOver() and not (self.anchor and self.anchor:IsMouseOver()) then
                self.t = (self.t or 0) + 1
                if self.t > 40 then self:Hide() end
            else self.t = 0 end
        end)
    end
    local entries = {
        { L['Show quest log'], function() AUI.QT_OpenLog(q) end },
        { L['Show on map'], function() AUI.QT_ShowMap(q) end },
        { L['Share quest'], function() AUI.QT_Share(q) end },
        { L['Stop tracking'], function() SetWatched(q, false) end },
        { L['Abandon quest'], function() AUI.QT_Abandon(q) end, true },
    }
    for i, e in ipairs(entries) do
        local b = menu.buttons[i]
        if not b then
            b = CreateFrame('Button', nil, menu)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, 'OVERLAY')
            Font(b.text, 12)
            b.text:SetPoint('LEFT', 8, 0)
            b.hl = b:CreateTexture(nil, 'HIGHLIGHT')
            b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.12)
            menu.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', menu, 'TOPLEFT', 2, -2 - (i - 1) * 18)
        b:SetPoint('RIGHT', menu, 'RIGHT', -2, 0)
        b.text:SetText(e[1])
        b.text:SetTextColor(e[3] and 1 or 1, e[3] and 0.35 or 1, e[3] and 0.35 or 1)
        b:SetScript('OnClick', function() menu:Hide(); e[2]() end)
        b:Show()
    end
    menu:SetSize(170, #entries * 18 + 4)
    menu.anchor = anchor
    menu:ClearAllPoints()
    menu:SetPoint('TOPRIGHT', anchor, 'TOPLEFT', -4, 0)
    menu.t = 0
    menu:Show()
end

local function QuestTooltip(row)
    local q = row.q
    if not q then return end
    GameTooltip:SetOwner(row, 'ANCHOR_LEFT')
    GameTooltip:SetText(q.title or '?', 1, 0.82, 0)
    if q.level then GameTooltip:AddLine(string.format('%s %d', LEVEL or 'Level', q.level), LevelColor(q.level)) end
    if q.tag then GameTooltip:AddLine(L[TAG_TEXT[q.tag]] or q.tag, 0.6, 0.8, 1) end
    for _, o in ipairs(q.objectives or {}) do
        GameTooltip:AddLine(o.text, o.done and 0.3 or 1, o.done and 1 or 1, o.done and 0.3 or 1, true)
    end
    GameTooltip:AddLine(' ')
    GameTooltip:AddLine(L['QT_CLICK_HELP'], 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame('Button', nil, content)
    r:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    r.title = r:CreateFontString(nil, 'OVERLAY')
    r.title:SetPoint('TOPLEFT', r, 'TOPLEFT', 0, 0)
    r.title:SetJustifyH('LEFT')
    r.title:SetWordWrap(false)
    r.right = r:CreateFontString(nil, 'OVERLAY')
    r.right:SetPoint('TOPRIGHT', r, 'TOPRIGHT', 0, 0)
    r.right:SetJustifyH('RIGHT')
    r.hl = r:CreateTexture(nil, 'HIGHLIGHT')
    r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06)
    r:SetScript('OnEnter', QuestTooltip)
    r:SetScript('OnLeave', function() GameTooltip:Hide() end)
    r:SetScript('OnClick', function(self, button)
        local q = self.q
        if not q then return end
        if button == 'RightButton' then ShowMenu(self, q) return end
        if IsShiftKeyDown() then
            local link = QuestLink(q)
            if link then
                local ins = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
                if not (ins and ins(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
            end
            return
        end
        if IsControlKeyDown() then SetWatched(q, false) return end
        if IsAltKeyDown() then AUI.QT_ShowMap(q) return end
        AUI.QT_OpenLog(q)
    end)
    rows[i] = r
    return r
end

local function Line(i)
    local l = lines[i]
    if l then return l end
    l = content:CreateFontString(nil, 'OVERLAY')
    l:SetJustifyH('LEFT')
    l:SetWordWrap(true)
    lines[i] = l
    return l
end

local function Bar(i)
    local b = bars[i]
    if b then return b end
    b = CreateFrame('StatusBar', nil, content)
    b:SetStatusBarTexture(TEX)
    b.bg = b:CreateTexture(nil, 'BACKGROUND')
    b.bg:SetAllPoints(); b.bg:SetColorTexture(0, 0, 0, 0.45)
    b.text = b:CreateFontString(nil, 'OVERLAY')
    Font(b.text, 10)
    b.text:SetPoint('CENTER')
    if b.CreateBackdrop then b:CreateBackdrop('Transparent') end
    bars[i] = b
    return b
end

local function Header(i)
    local h = headers[i]
    if h then return h end
    h = CreateFrame('Button', nil, content)
    h:SetHeight(18)
    h.text = h:CreateFontString(nil, 'OVERLAY')
    h.text:SetPoint('LEFT', 14, 0)
    h.text:SetJustifyH('LEFT')
    h.sign = h:CreateFontString(nil, 'OVERLAY')
    h.sign:SetPoint('LEFT', 0, 0)
    h.count = h:CreateFontString(nil, 'OVERLAY')
    h.count:SetPoint('RIGHT', 0, 0)
    h:SetScript('OnClick', function(self)
        groupCollapsed[self.name] = not groupCollapsed[self.name]
        AUI:UpdateQuestTracker()
    end)
    headers[i] = h
    return h
end

local function Sep(i)
    local s = seps[i]
    if s then return s end
    s = content:CreateTexture(nil, 'ARTWORK')
    s:SetHeight(1)
    seps[i] = s
    return s
end

-- Questgegenstand-Knopf (geschuetzt: nur ausserhalb des Kampfes anlegen/verschieben)
local function ItemButton(i)
    local b = items[i]
    if b then return b end
    b = CreateFrame('Button', 'AUI_QuestTrackerItem' .. i, holder, 'SecureActionButtonTemplate')
    b:RegisterForClicks('AnyUp', 'AnyDown')
    b:SetAttribute('type', 'item')
    b:SetSize(22, 22)
    if b.SetTemplate then b:SetTemplate() end
    b.icon = b:CreateTexture(nil, 'ARTWORK')
    b.icon:SetPoint('TOPLEFT', 1, -1); b.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame('Cooldown', nil, b, 'CooldownFrameTemplate')
    b.cd:SetAllPoints(b.icon)
    b:SetScript('OnEnter', function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    items[i] = b
    return b
end

local function ClassColor()
    local c = E:ClassColor(E.myclass) or { r = 0, g = 1, b = 0.82 }
    return c.r, c.g, c.b
end

-- Hintergrund (an/aus, Deckkraft) und Rahmen (an/aus, Farbe ueber das Faerbung-Modul)
local function ApplyStyle()
    if not tracker then return end
    local db = DB()
    local c = (E.media and E.media.backdropfadecolor) or { 0.06, 0.06, 0.06, 0.8 }
    local r, g, b = c[1] or c.r or 0.06, c[2] or c.g or 0.06, c[3] or c.b or 0.06
    tracker:SetBackdropColor(r, g, b, db.showBackdrop and (db.bgAlpha or 0.6) or 0)
    if AUI.UpdateQuestTrackerBorders then AUI:UpdateQuestTrackerBorders() end
end

local function Build()
    local db = DB()
    tracker = CreateFrame('Frame', 'AUI_QuestTracker', E.UIParent, 'BackdropTemplate')
    tracker:SetTemplate('Transparent')
    tracker:SetFrameStrata('LOW')
    tracker:SetClampedToScreen(true)
    tracker:SetPoint('TOPRIGHT', E.UIParent, 'TOPRIGHT', -60, -260)
    tracker:SetSize(db.width, 60)

    tracker.title = tracker:CreateFontString(nil, 'OVERLAY')
    tracker.title:SetPoint('TOPLEFT', 8, -7)
    tracker.count = tracker:CreateFontString(nil, 'OVERLAY')
    tracker.count:SetPoint('TOPRIGHT', -26, -7)

    -- Sortier-Knopf in der Kopfzeile: Linksklick naechste, Rechtsklick vorige Sortierung
    local SORTS = { 'distance', 'level', 'name', 'log' }
    local SORT_SHORT = { distance = 'QT_SORT_DIST', level = 'QT_SORT_LEVEL', name = 'QT_SORT_NAME', log = 'QT_SORT_LOG' }
    local SORT_LONG = { distance = 'Distance', level = 'Level', name = 'Name', log = 'Quest log order' }
    local sb = CreateFrame('Button', nil, tracker)
    sb:SetHeight(16)
    sb:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    sb.text = sb:CreateFontString(nil, 'OVERLAY')
    sb.text:SetPoint('RIGHT')
    sb:SetPoint('RIGHT', tracker.count, 'LEFT', -6, 0)
    function sb:Update()
        local db = DB()
        Font(self.text, (db.fontSize or 12) - 2)
        self.text:SetTextColor(self:IsMouseOver() and 1 or 0.7, self:IsMouseOver() and 0.82 or 0.7, self:IsMouseOver() and 0 or 0.7)
        -- Platz pruefen: erst volle Anzeige setzen, im naechsten Frame (Layout fertig) echte Positionen
        -- vergleichen. Ueberlappt es, wird die Sortierung zum Anfangsbuchstaben, erst danach fallen die
        -- Kuerzel der Schalter weg.
        local boxes = tracker.autoBoxes or {}
        for _, cb in ipairs(boxes) do cb.label:Show() end
        local long = L[SORT_SHORT[db.sortBy] or 'QT_SORT_DIST']
        self.text:SetText(long)
        self:SetWidth(math.max(10, (self.text:GetStringWidth() or 0) + 2))
        if self.checkPending then return end
        self.checkPending = true
        C_Timer.After(0, function()
            self.checkPending = nil
            local last
            for _, cb in ipairs(boxes) do if cb:IsShown() then last = cb end end
            local function Overlap()
                local r, l = last and last.label:GetRight(), self.text:GetLeft()
                return r and l and r + 3 > l
            end
            if not Overlap() then return end
            self.text:SetText(long:sub(1, 1))
            self:SetWidth(math.max(10, (self.text:GetStringWidth() or 0) + 2))
            C_Timer.After(0, function()
                if Overlap() then for _, cb in ipairs(boxes) do cb.label:Hide() end end
            end)
        end)
    end
    local function ShowTip(self)
        local db = DB()
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOM')
        GameTooltip:SetText(L['Sort by'], 1, 1, 1)
        for _, k in ipairs(SORTS) do
            local on = db.sortBy == k
            GameTooltip:AddLine((on and '|cffffd100» ' or '|cff999999   ') .. L[SORT_LONG[k]] .. '|r')
        end
        GameTooltip:AddLine(' ')
        GameTooltip:AddLine(L['QT_SORT_HELP'], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end
    sb:SetScript('OnClick', function(self, button)
        local db = DB()
        local idx = 1
        for i, k in ipairs(SORTS) do if k == db.sortBy then idx = i end end
        idx = button == 'RightButton' and ((idx - 2) % #SORTS + 1) or (idx % #SORTS + 1)
        db.sortBy = SORTS[idx]
        local ACR = E.Libs and E.Libs.AceConfigRegistry
        if ACR then ACR:NotifyChange('ElvUI') end
        AUI:UpdateQuestTracker()
        self:Update()
        ShowTip(self)
    end)
    sb:SetScript('OnEnter', function(self) self:Update(); ShowTip(self) end)
    sb:SetScript('OnLeave', function(self) self:Update(); GameTooltip:Hide() end)
    tracker.sortBtn = sb
    -- Questgegenstand-Knoepfe und der Auf/Zu-Knopf sind geschuetzt und haengen deshalb NICHT am Tracker:
    -- so bleibt der Tracker selbst im Kampf frei veraender- und einklappbar. Der Halter blendet die
    -- Knoepfe ueber eine sichere Regel ein/aus, der Auf/Zu-Knopf schaltet ihn auch im Kampf um.
    holder = CreateFrame('Frame', 'AUI_QuestTrackerItems', E.UIParent, 'SecureHandlerStateTemplate')
    holder:SetSize(10, 10)
    holder:SetFrameStrata('LOW')
    holder:SetAttribute('refresh', [[
        local hidden = self:GetAttribute('collapsed')
        if not hidden and not self:GetAttribute('override') then
            if (self:GetAttribute('autocombat') and self:GetAttribute('combat')) or self:GetAttribute('inst') then hidden = true end
        end
        if hidden then self:Hide() else self:Show() end
    ]])
    holder:SetAttribute('_onstate-combat', [[
        self:SetAttribute('combat', newstate == 'on')
        self:SetAttribute('override', false)
        self:RunAttribute('refresh')
    ]])
    RegisterStateDriver(holder, 'combat', '[combat] on; off')

    local t = CreateFrame('Button', 'AUI_QuestTrackerToggle', E.UIParent, 'SecureHandlerClickTemplate')
    t:SetSize(16, 16)
    t:SetFrameStrata('LOW')
    t:RegisterForClicks('AnyUp')
    t.text = t:CreateFontString(nil, 'OVERLAY')
    t.text:SetPoint('CENTER')
    t:SetFrameRef('holder', holder)
    t:SetAttribute('_onclick', [[
        local h = self:GetFrameRef('holder')
        local auto = (h:GetAttribute('autocombat') and h:GetAttribute('combat')) or h:GetAttribute('inst')
        local isC = h:GetAttribute('collapsed') or (auto and not h:GetAttribute('override'))
        if isC then
            h:SetAttribute('collapsed', false)
            if auto then h:SetAttribute('override', true) end
        elseif auto then
            h:SetAttribute('override', false)
        else
            h:SetAttribute('collapsed', true)
        end
        h:RunAttribute('refresh')
    ]])
    t:HookScript('OnClick', function()
        collapsed = holder:GetAttribute('collapsed') and true or false
        override = holder:GetAttribute('override') and true or false
        AUI:UpdateQuestTracker()
    end)
    t:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
        GameTooltip:SetText(L['Quests'])
        GameTooltip:AddLine(L['QT_TOGGLE_HELP'], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    t:SetScript('OnLeave', function() GameTooltip:Hide() end)
    tracker.toggle = t
    -- Automatik-Schalter in der Kopfzeile (Kuerzel + Tooltip)
    tracker.autoBoxes = {}
    local S = E.GetModule and E:GetModule('Skins', true)
    local AUTO = {
        { key = 'autoTrack',  short = 'QT_SHORT_TRACK',  name = 'Track new quests automatically',  tip = 'QT_TIP_TRACK' },
        { key = 'autoAccept', short = 'QT_SHORT_ACCEPT', name = 'Accept quests automatically',     tip = 'QT_TIP_ACCEPT' },
        { key = 'autoTurnIn', short = 'QT_SHORT_TURNIN', name = 'Turn in quests automatically (only without reward choice)', tip = 'QT_TIP_TURNIN' },
    }
    local prev
    for _, a in ipairs(AUTO) do
        local cb = CreateFrame('CheckButton', nil, tracker, 'UICheckButtonTemplate')
        cb:SetSize(16, 16)
        cb:SetHitRectInsets(0, -14, 0, 0)          -- Kuerzel daneben ist mit anklickbar
        if S and S.HandleCheckBox then pcall(S.HandleCheckBox, S, cb) end
        if type(cb.text) == 'table' and cb.text.SetText then cb.text:SetText('') end
        if type(cb.Text) == 'table' and cb.Text.SetText then cb.Text:SetText('') end
        cb.label = cb:CreateFontString(nil, 'OVERLAY')
        cb.label:SetPoint('LEFT', cb, 'RIGHT', 1, 0)
        cb.def = a
        if prev then cb:SetPoint('LEFT', prev.label, 'RIGHT', 4, 0) else cb:SetPoint('LEFT', tracker.title, 'RIGHT', 8, 0) end
        cb:SetScript('OnClick', function(self)
            DB()[self.def.key] = self:GetChecked() and true or false
            local ACR = E.Libs and E.Libs.AceConfigRegistry
            if ACR then ACR:NotifyChange('ElvUI') end
            if GameTooltip:IsOwned(self) then self:GetScript('OnEnter')(self) end
        end)
        cb:SetScript('OnEnter', function(self)
            GameTooltip:SetOwner(self, 'ANCHOR_TOPLEFT')
            GameTooltip:SetText(L[self.def.name], 1, 1, 1)
            GameTooltip:AddLine(L[self.def.tip], 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(DB()[self.def.key] and L['Enabled'] or L['Disabled'], DB()[self.def.key] and 0.3 or 1, DB()[self.def.key] and 1 or 0.3, 0.3)
            GameTooltip:Show()
        end)
        cb:SetScript('OnLeave', function() GameTooltip:Hide() end)
        tracker.autoBoxes[#tracker.autoBoxes + 1] = cb
        prev = cb
    end

    tracker.line = tracker:CreateTexture(nil, 'ARTWORK')
    tracker.line:SetHeight(1)
    tracker.line:SetPoint('TOPLEFT', 6, -24); tracker.line:SetPoint('TOPRIGHT', -6, -24)

    -- Sichtbereich unter der Kopfzeile: Inhalt wird darin verschoben (Mausrad) und abgeschnitten
    tracker.view = CreateFrame('Frame', nil, tracker)
    tracker.view:SetPoint('TOPLEFT', 0, -28)
    tracker.view:SetPoint('BOTTOMRIGHT', 0, 4)
    tracker.view:SetClipsChildren(true)
    content = CreateFrame('Frame', nil, tracker.view)
    content:SetPoint('TOPLEFT', 8, -2)
    content:SetPoint('TOPRIGHT', -8, -2)
    content:SetHeight(10)
    tracker:SetClipsChildren(true)
    -- Bildlaufanzeige rechts
    tracker.sb = tracker.view:CreateTexture(nil, 'OVERLAY')
    tracker.sb:SetWidth(2)
    tracker.sb:Hide()
    tracker:EnableMouseWheel(true)
    tracker:SetScript('OnMouseWheel', function(_, delta) AUI.QT_Scroll(delta) end)

    local lastR, lastT, acc = 0, 0, 0
    tracker:SetScript('OnUpdate', function(self, el)
        -- Bildlaufanzeige nur bei Mouseover (bzw. kurz nach dem Scrollen)
        -- Bildlaufanzeige bei Mouseover langsam ein-, beim Verlassen langsam ausblenden (0,3 s / 0,6 s)
        if self.sb then
            local want = self.sbAvail and (self:IsMouseOver() or GetTime() < (self.sbUntil or 0)) or false
            local a = self.sbAlpha or 0
            if want and a < 1 then a = math.min(1, a + el / 0.3)
            elseif not want and a > 0 then a = math.max(0, a - el / 0.6) end
            if a ~= self.sbAlpha then
                self.sbAlpha = a
                self.sb:SetAlpha(a)
                self.sb:SetShown(a > 0)
            end
        end
        acc = acc + el
        if acc < 0.25 then return end
        acc = 0
        local r, tp = self:GetRight(), self:GetTop()
        if r and tp and (math.abs(r - lastR) > 0.5 or math.abs(tp - lastT) > 0.5) and not InCombatLockdown() then
            lastR, lastT = r, tp
            AUI.QT_PlaceSecure()
        end
    end)
    tracker:HookScript('OnHide', function() if not InCombatLockdown() and tracker.toggle then tracker.toggle:Hide() end end)
    tracker:HookScript('OnShow', function() if not InCombatLockdown() and tracker.toggle then tracker.toggle:Show() end end)

    E:CreateMover(tracker, 'AUI_QuestTrackerMover', 'A-UI ' .. L['Quest tracker'], nil, nil, nil, 'ALL,GENERAL', nil, 'AUI,questTracker')
    ApplyStyle()
end

-- Bildlauf
local scrollY = 0
local function ItemsLocked()
    if not InCombatLockdown() then return false end
    for _, b in ipairs(items) do if b:IsShown() then return true end end
    return false
end
local PlaceSecure
local function ApplyScroll()
    if not (tracker and content and tracker.view) then return end
    local viewH = tracker.view:GetHeight() or 0
    local contH = content:GetHeight() or 0
    local maxS = math.max(0, contH - viewH + 4)
    scrollY = math.max(0, math.min(scrollY, maxS))
    content:ClearAllPoints()
    content:SetPoint('TOPLEFT', tracker.view, 'TOPLEFT', 8, -2 + scrollY)
    content:SetPoint('TOPRIGHT', tracker.view, 'TOPRIGHT', -8, -2 + scrollY)
    -- Anzeige
    if maxS > 0 and viewH > 0 then
        local h = math.max(16, viewH * viewH / contH)
        tracker.sb:ClearAllPoints()
        tracker.sb:SetPoint('TOPRIGHT', tracker.view, 'TOPRIGHT', -2, -((viewH - h) * scrollY / maxS))
        tracker.sb:SetHeight(h)
        local c = E:ClassColor(E.myclass, true) or { r = 1, g = 1, b = 1 }
        tracker.sb:SetColorTexture(c.r, c.g, c.b, 0.6)
        tracker.sbAvail = true
    else
        tracker.sbAvail = false
    end
    if not tracker.sbAvail then tracker.sbAlpha = 0; tracker.sb:SetAlpha(0); tracker.sb:Hide() end
    -- Questgegenstand-Knoepfe (geschuetzt): nur ausserhalb des Kampfes mitbewegen bzw. ausblenden
    if not InCombatLockdown() then
        for _, b in ipairs(items) do
            if b.qy then
                local top = b.qy + 2 + scrollY            -- Oberkante relativ zum Sichtbereich-Anfang
                b:SetShown(b.inUse and top <= 2 and top - 22 >= -viewH)
            end
        end
        if PlaceSecure then PlaceSecure() end
    end
end
function AUI.QT_Scroll(delta)
    if not tracker or ItemsLocked() then return end
    scrollY = scrollY - (delta or 0) * 3 * ((DB().fontSize or 12) + 5)
    tracker.sbUntil = GetTime() + 1
    ApplyScroll()
end

-- Auf/Zu-Knopf und Gegenstand-Halter an die aktuelle Trackerposition setzen (ausserhalb des Kampfes)
PlaceSecure = function()
    if not (tracker and holder) or InCombatLockdown() then return end
    local right, top = tracker:GetRight(), tracker:GetTop()
    local cl, ct = content:GetLeft(), content:GetTop()
    if not (right and top and cl and ct) then return end
    local t = tracker.toggle
    t:SetFrameLevel(tracker:GetFrameLevel() + 20)
    t:ClearAllPoints()
    t:SetPoint('TOPRIGHT', E.UIParent, 'BOTTOMLEFT', right - 6, top - 5)
    t:SetShown(tracker:IsShown())
    holder:SetFrameLevel(tracker:GetFrameLevel() + 10)
    holder:ClearAllPoints()
    holder:SetPoint('TOPLEFT', E.UIParent, 'BOTTOMLEFT', cl, ct)
end

AUI.QT_PlaceSecure = function() PlaceSecure() end

local function AutoCollapsed()
    local db = DB()
    if db.collapseCombat and InCombatLockdown() then return true end
    if db.collapseInstance then
        local inInst, kind = IsInInstance()
        if inInst and (kind == 'party' or kind == 'raid') then return true end
    end
    return false
end

function AUI:UpdateQuestTracker()
    local db = DB()
    if not db.enable then
        if tracker then
            tracker:Hide()
            if not InCombatLockdown() then holder:Hide(); tracker.toggle:Hide() end
        end
        return
    end
    if InCombatLockdown() then
        if not tracker then pendingItems = true return end
        -- Questgegenstand-Knoepfe sind geschuetzt: solange welche da sind, im Kampf nur auf-/zuklappen
        -- (ohne die Zeilen zu verschieben) und nach dem Kampf neu aufbauen
        local locked = false
        for _, b in ipairs(items) do if b:IsShown() then locked = true break end end
        if locked then
            pendingItems = true
            local isC = collapsed or (AutoCollapsed() and not override)
            content:SetShown(not isC)
            tracker.line:SetShown(not isC)
            tracker:SetHeight(isC and 26 or (tracker.fullHeight or 26))
            tracker.toggle.text:SetText(isC and '+' or '-')
            return
        end
    end
    if not tracker then Build() end
    content:Show()
    local fs = db.fontSize or 12
    local cr, cg, cb = ClassColor()
    tracker:SetWidth(db.width)
    ApplyStyle()
    Font(tracker.title, fs + 1); Font(tracker.count, fs - 1); Font(tracker.toggle.text, fs + 3)
    tracker.title:SetText(L['Quests'])
    tracker.title:SetTextColor(cr, cg, cb)
    for _, cb in ipairs(tracker.autoBoxes) do
        cb:SetChecked(db[cb.def.key] and true or false)
        Font(cb.label, fs - 2)
        cb.label:SetText(L[cb.def.short])
        cb.label:SetTextColor(0.8, 0.8, 0.8)
        cb:SetShown(db.showAutoBoxes ~= false)
    end
    tracker.line:SetColorTexture(cr, cg, cb, 0.5)

    local list = Collect()
    local numQuests = 0
    for i = 1, NumEntries() do local q = EntryInfo(i); if q and not q.isHeader then numQuests = numQuests + 1 end end
    tracker.count:SetText(string.format('%d/%d', numQuests, MAX_QUESTS or 25))
    if tracker.sortBtn then tracker.sortBtn:Update() end
    tracker.count:SetTextColor(0.7, 0.7, 0.7)

    local auto = AutoCollapsed()
    if not auto then override = false end
    local isCollapsed = collapsed or (auto and not override)
    if not InCombatLockdown() then
        -- Zustand an den sicheren Halter weitergeben
        local inInst, kind = IsInInstance()
        holder:SetAttribute('autocombat', db.collapseCombat and true or false)
        holder:SetAttribute('inst', (db.collapseInstance and inInst and (kind == 'party' or kind == 'raid')) and true or false)
        holder:SetAttribute('collapsed', collapsed)
        holder:SetAttribute('override', override)
        holder:SetShown(not isCollapsed)
    end
    tracker.toggle.text:SetText(isCollapsed and '+' or '-')
    tracker.toggle.text:SetTextColor(cr, cg, cb)

    for _, t in ipairs({ headers, rows, bars, items }) do for _, f in ipairs(t) do if f.Hide and (t ~= items or not InCombatLockdown()) then f:Hide(); if t == items then f.inUse = false end end end end
    for _, t in ipairs({ lines, seps }) do for _, f in ipairs(t) do f:Hide() end end

    if isCollapsed or #list == 0 then
        tracker.line:SetShown(not isCollapsed and #list > 0)
        tracker:SetHeight(26)
        tracker:SetShown(#list > 0 or db.showAll)
        PlaceSecure()
        return
    end
    tracker.line:Show()
    tracker:Show()

    local W = db.width - 16
    local y, nh, nr, nl, nb, ns, ni = 0, 0, 0, 0, 0, 0, 0
    local itemsOk = not InCombatLockdown()
    local cats = Groups(list)
    -- Kategorie-Ueberschriften nur, wenn es mehr als eine Art gibt oder Dungeons/Raids getrennt sind
    local showCats = db.separateDungeons and (#cats > 1 or (cats[1] and cats[1].id ~= 'ZONE'))
    local first = true
    local function Separator(strong, x)
        ns = ns + 1
        local s = Sep(ns)
        s:ClearAllPoints()
        s:SetPoint('TOPLEFT', content, 'TOPLEFT', x or 0, y - 3)
        s:SetPoint('TOPRIGHT', content, 'TOPRIGHT', 0, y - 3)
        s:SetColorTexture(cr, cg, cb, strong and 0.45 or 0.18)
        s:Show()
        y = y - 8
    end
    local function Head(name, key, count, isCat)
        nh = nh + 1
        local h = Header(nh)
        h.name = key
        local x = (showCats and not isCat) and 8 or 0
        if isCat then
            Font(h.text, fs + 1, 'OUTLINE'); Font(h.sign, fs + 1)
            h.text:SetText(string.upper(name or '?'))
            h.text:SetTextColor(cr, cg, cb)
        else
            Font(h.text, fs, 'OUTLINE'); Font(h.sign, fs)
            h.text:SetText(name or '?')
            h.text:SetTextColor(1, 0.82, 0)
        end
        Font(h.count, fs - 2)
        local gc = groupCollapsed[key]
        h.sign:SetText(gc and '+' or '-')
        h.sign:SetTextColor(cr, cg, cb)
        h.count:SetText(count)
        h.count:SetTextColor(0.6, 0.6, 0.6)
        h:ClearAllPoints()
        h:SetPoint('TOPLEFT', content, 'TOPLEFT', x, y)
        h:SetWidth(W - x)
        h:Show()
        y = y - (isCat and 22 or 19)
        return gc
    end
    for _, c in ipairs(cats) do
        local catClosed = false
        if showCats then
            if not first and db.separators then Separator(true) end
            catClosed = Head(c.name, 'cat:' .. c.id, c.count, true)
            first = false
        end
        for gi, g in ipairs(catClosed and {} or c.groups) do
        if not first and db.separators and (gi > 1 or not showCats) then Separator(not showCats, showCats and 8 or 0) end
        first = false
        local gc = Head(g.name, g.key, #g.quests, false)
        local hideTag = (c.id ~= 'ZONE')
        if not gc then
            for _, q in ipairs(g.quests) do
                nr = nr + 1
                local r = Row(nr)
                r.q = q
                Font(r.title, fs); Font(r.right, fs - 2)
                local lvl = ''
                if db.showLevel and q.level then
                    local lr, lg, lb = LevelColor(q.level)
                    lvl = string.format('|cff%02x%02x%02x[%d]|r ', lr * 255, lg * 255, lb * 255, q.level)
                end
                local tag = ''
                if db.showTags and q.tag and not (hideTag and q.tag == c.id) then
                    tag = string.format(' |c%s(%s)|r', TAG_COLOR[q.tag] or 'ffaaaaaa', L[TAG_TEXT[q.tag]] or q.tag)
                end
                r.title:SetText(lvl .. (q.title or '?') .. tag)
                if q.complete then r.title:SetTextColor(0.3, 1, 0.3) else r.title:SetTextColor(1, 1, 1) end
                local right = ''
                if db.showDistance and q.dist then
                    right = q.dist >= 1000 and string.format('%.1f km', q.dist / 1000) or string.format('%d m', q.dist)
                end
                r.right:SetText(right)
                r.right:SetTextColor(0.6, 0.6, 0.6)
                -- Gegenstand: Platz links freihalten
                local link, icon = SpecialItem(q)
                local indent = ((link and itemsOk) and 26 or 0) + (showCats and 8 or 0)
                r:ClearAllPoints()
                r:SetPoint('TOPLEFT', content, 'TOPLEFT', 6 + indent, y)
                r:SetSize(W - 6 - indent, fs + 4)
                r.title:SetWidth(W - 6 - indent - (right ~= '' and 46 or 0))
                r:Show()
                if link and itemsOk then
                    ni = ni + 1
                    local b = ItemButton(ni)
                    b.link = link
                    b:SetAttribute('item', link)
                    b.icon:SetTexture(icon)
                    b:ClearAllPoints()
                    b:SetPoint('TOPLEFT', holder, 'TOPLEFT', 4 + (showCats and 8 or 0), y + 2)
                    b.qy, b.inUse = y, true
                    b:Show()
                end
                y = y - (fs + 5)
                if q.complete and #q.objectives == 0 then
                    nl = nl + 1
                    local l = Line(nl)
                    Font(l, fs - 1)
                    l:SetText(L['Ready to turn in'])
                    l:SetTextColor(0.3, 1, 0.3)
                    l:ClearAllPoints(); l:SetPoint('TOPLEFT', content, 'TOPLEFT', 16 + indent, y); l:SetWidth(W - 16 - indent)
                    l:Show()
                    y = y - (fs + 3)
                end
                for _, o in ipairs(q.objectives) do
                    if not (o.done and db.hideDoneObjectives) then
                        local useBar = db.progressBars and o.need and o.need > 1 and o.have
                        nl = nl + 1
                        local l = Line(nl)
                        Font(l, fs - 1)
                        local text = o.text
                        if useBar then text = text:gsub('%s*:?%s*%d+%s*/%s*%d+%s*', ''):gsub('^%s+', '') end
                        l:SetText('- ' .. text)
                        if o.done then l:SetTextColor(0.3, 1, 0.3) else l:SetTextColor(0.85, 0.85, 0.85) end
                        l:ClearAllPoints(); l:SetPoint('TOPLEFT', content, 'TOPLEFT', 16 + indent, y); l:SetWidth(W - 16 - indent)
                        l:Show()
                        y = y - (l:GetStringHeight() + 2)
                        if useBar then
                            nb = nb + 1
                            local b = Bar(nb)
                            b:SetMinMaxValues(0, o.need)
                            b:SetValue(o.have)
                            if o.done then b:SetStatusBarColor(0.3, 0.85, 0.3) else b:SetStatusBarColor(cr, cg, cb) end
                            b.text:SetText(string.format('%d / %d', o.have, o.need))
                            b:ClearAllPoints()
                            b:SetPoint('TOPLEFT', content, 'TOPLEFT', 22 + indent, y - 1)
                            b:SetSize(W - 26 - indent, 10)
                            b:Show()
                            y = y - 14
                        end
                    end
                end
                y = y - 4
            end
        end
        end
    end
    content:SetHeight(-y)
    tracker.fullHeight = math.min(db.maxHeight or 520, -y + 36)
    tracker:SetHeight(tracker.fullHeight)
    pendingItems = not itemsOk
    ApplyScroll()
end

--==========================================================================--
-- AKTIONEN
--==========================================================================--
function AUI.QT_OpenLog(q)
    if QuestMapFrame_OpenToQuestDetails and q.questID then pcall(QuestMapFrame_OpenToQuestDetails, q.questID) return end
    if QuestLog_OpenToQuest then pcall(QuestLog_OpenToQuest, q.logIndex) return end
    if SelectQuestLogEntry then SelectQuestLogEntry(q.logIndex) end
    if QuestLogFrame and ShowUIPanel then ShowUIPanel(QuestLogFrame) elseif ToggleQuestLog then ToggleQuestLog() end
    if QuestLog_Update then pcall(QuestLog_Update) end
end

function AUI.QT_ShowMap(q)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and q.questID then pcall(C_SuperTrack.SetSuperTrackedQuestID, q.questID) end
    if OpenQuestLog and q.questID then pcall(OpenQuestLog, q.questID) return end
    if ToggleWorldMap and not (WorldMapFrame and WorldMapFrame:IsShown()) then ToggleWorldMap() end
end

-- Teilen: QuestLogPushQuest ist geschuetzt und darf nur von Blizzards eigenem "Teilen"-Knopf aufgerufen
-- werden. Deshalb oeffnen wir die Questdetails, in denen dieser Knopf sitzt, und geben einen Hinweis.
function AUI.QT_Share(q)
    if CQ.IsPushableQuest and q.questID then
        local ok, pushable = pcall(CQ.IsPushableQuest, q.questID)
        if ok and pushable == false then UIErrorsFrame:AddMessage(L['This quest cannot be shared.'], 1, 0.3, 0.3) return end
    end
    if not IsInGroup() then UIErrorsFrame:AddMessage(L['You are not in a group.'], 1, 0.3, 0.3) return end
    AUI.QT_OpenLog(q)
    UIErrorsFrame:AddMessage(L['QT_SHARE_HINT'], 1, 0.82, 0)
end

function AUI.QT_Abandon(q)
    if CQ.SetSelectedQuest and q.questID then CQ.SetSelectedQuest(q.questID) elseif SelectQuestLogEntry then SelectQuestLogEntry(q.logIndex) end
    if CQ.SetAbandonQuest then CQ.SetAbandonQuest() elseif SetAbandonQuest then SetAbandonQuest() end
    local name = (CQ.GetAbandonQuest and CQ.GetAbandonQuest() and q.title) or (GetAbandonQuestName and GetAbandonQuestName()) or q.title
    StaticPopup_Show('ABANDON_QUEST', name)
end

--==========================================================================--
-- BLIZZARDS TRACKER AUSBLENDEN
--==========================================================================--
local function BlizzTrackers()
    return { _G.ObjectiveTrackerFrame, _G.QuestWatchFrame, _G.WatchFrame }
end
-- Blizzards Tracker wird an einen versteckten Rahmen gehaengt (robuster als nur Alpha 0: ElvUI und der
-- Tracker selbst setzen Alpha und Elternrahmen bei Updates zurueck). Hooks halten den Zustand fest.
local hiddenParent = CreateFrame('Frame')
hiddenParent:Hide()
local function WantHide() return DB().enable and DB().hideBlizzard end
local function Conceal(f)
    if InCombatLockdown() then return false end
    if f:GetParent() ~= hiddenParent then
        f.auiOrigParent = f.auiOrigParent or f:GetParent()
        f.auiReparenting = true
        pcall(f.SetParent, f, hiddenParent)
        f.auiReparenting = nil
    end
    return true
end
local pendingBlizz = false
local function UpdateBlizzard()
    local hide = WantHide()
    for _, f in ipairs(BlizzTrackers()) do
        if f then
            if not f.auiHideHooked then
                f.auiHideHooked = true
                hooksecurefunc(f, 'SetParent', function(self, parent)
                    if self.auiReparenting or parent == hiddenParent or not WantHide() then return end
                    self.auiOrigParent = parent
                    if not Conceal(self) then pendingBlizz = true end
                end)
                hooksecurefunc(f, 'SetAlpha', function(self, a)
                    if self.auiAlphaLock or not WantHide() or (a or 0) == 0 then return end
                    self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil
                end)
                hooksecurefunc(f, 'Show', function(self) if WantHide() then self.auiAlphaLock = true; self:SetAlpha(0); self.auiAlphaLock = nil end end)
            end
            if hide then
                f.auiAlphaLock = true; f:SetAlpha(0); f.auiAlphaLock = nil
                if not Conceal(f) then pendingBlizz = true end
            else
                if not InCombatLockdown() then
                    if f.auiOrigParent and f:GetParent() == hiddenParent then
                        f.auiReparenting = true
                        pcall(f.SetParent, f, f.auiOrigParent)
                        f.auiReparenting = nil
                    end
                else
                    pendingBlizz = true
                end
                f.auiAlphaLock = true; f:SetAlpha(1); f.auiAlphaLock = nil
            end
        end
    end
end
AUI.QT_UpdateBlizzard = UpdateBlizzard

--==========================================================================--
-- EREIGNISSE
--==========================================================================--
local queued = false
local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(0.15, function() queued = false; AUI:UpdateQuestTracker() end)
end

--==========================================================================--
-- AUTOMATIK: verfolgen, annehmen, abgeben (Shift gedrueckt halten = Automatik fuer diesen NPC aus)
--==========================================================================--
local function Skip() return IsShiftKeyDown() end

-- Neue Quest verfolgen
local function TrackNew(a1, a2)
    if not DB().autoTrack then return end
    C_Timer.After(0.3, function()
        -- Classic: (Log-Index, QuestID), Retail: (QuestID)
        local qid = a2 or a1
        local idx = a2 and a1 or (GetQuestLogIndexByID and GetQuestLogIndexByID(qid))
        if AddQuestWatch and idx and idx > 0 then
            if not (IsQuestWatched and IsQuestWatched(idx)) then pcall(AddQuestWatch, idx) end
        elseif C_QuestLog and C_QuestLog.AddQuestWatch and qid and qid > 0 then
            if not (C_QuestLog.IsQuestWatched and C_QuestLog.IsQuestWatched(qid)) then pcall(C_QuestLog.AddQuestWatch, qid) end
        end
        AUI:UpdateQuestTracker()
    end)
end

-- Gossip-Fenster: zuerst fertige Quests abgeben, dann neue annehmen (jeweils eine, das Fenster kommt danach wieder)
local function Gossip()
    local db = DB()
    if Skip() then return end
    local G = C_GossipInfo
    if db.autoTurnIn then
        if G and G.GetActiveQuests then
            for _, q in ipairs(G.GetActiveQuests() or {}) do
                if q.isComplete and q.questID then G.SelectActiveQuest(q.questID) return end
            end
        elseif GetGossipActiveQuests then
            local t = { GetGossipActiveQuests() }
            local step = (type(t[1]) == 'table') and 1 or 6       -- alte API: title, level, trivial, complete, legendary, ignored
            if step == 1 then
                for i, q in ipairs(t) do if q.isComplete then SelectGossipActiveQuest(i) return end end
            else
                for i = 1, #t / step do if t[(i - 1) * step + 4] then SelectGossipActiveQuest(i) return end end
            end
        end
    end
    if db.autoAccept then
        if G and G.GetAvailableQuests then
            for _, q in ipairs(G.GetAvailableQuests() or {}) do
                if q.questID then G.SelectAvailableQuest(q.questID) return end
            end
        elseif GetGossipAvailableQuests then
            if select('#', GetGossipAvailableQuests()) > 0 then SelectGossipAvailableQuest(1) return end
        end
    end
end

-- Quest-Begruessung (NPC mit mehreren Quests ohne Gossip)
local function Greeting()
    local db = DB()
    if Skip() then return end
    if db.autoTurnIn and GetNumActiveQuests then
        for i = 1, GetNumActiveQuests() do
            local _, done = GetActiveTitle(i)
            if done then SelectActiveQuest(i) return end
        end
    end
    if db.autoAccept and GetNumAvailableQuests and GetNumAvailableQuests() > 0 then SelectAvailableQuest(1) end
end

local auto = CreateFrame('Frame')
for _, e in ipairs({ 'QUEST_ACCEPTED', 'GOSSIP_SHOW', 'QUEST_GREETING', 'QUEST_DETAIL', 'QUEST_PROGRESS', 'QUEST_COMPLETE', 'QUEST_ACCEPT_CONFIRM' }) do
    pcall(auto.RegisterEvent, auto, e)
end
auto:SetScript('OnEvent', function(_, event, a1, a2)
    local db = DB()
    if event == 'QUEST_ACCEPTED' then TrackNew(a1, a2) return end
    if event == 'GOSSIP_SHOW' then Gossip() return end
    if event == 'QUEST_GREETING' then Greeting() return end
    if Skip() then return end
    if event == 'QUEST_DETAIL' then
        if db.autoAccept then AcceptQuest() end
    elseif event == 'QUEST_ACCEPT_CONFIRM' then
        -- Begleitquest eines Gruppenmitglieds
        if db.autoAccept and ConfirmAcceptQuest then ConfirmAcceptQuest() end
    elseif event == 'QUEST_PROGRESS' then
        if db.autoTurnIn and IsQuestCompletable() then
            if GetQuestMoneyToGet and GetQuestMoneyToGet() > 0 then return end   -- kostet Gold: selbst entscheiden
            CompleteQuest()
        end
    elseif event == 'QUEST_COMPLETE' then
        if db.autoTurnIn then
            local n = GetNumQuestChoices() or 0
            if n <= 1 then GetQuestReward(n) end                          -- 0 = keine, 1 = die einzige
        end
    end
end)

local ev = CreateFrame('Frame')
for _, e in ipairs({ 'PLAYER_ENTERING_WORLD', 'QUEST_LOG_UPDATE', 'QUEST_WATCH_LIST_CHANGED', 'QUEST_WATCH_UPDATE',
                     'UNIT_QUEST_LOG_CHANGED', 'QUEST_ACCEPTED', 'QUEST_TURNED_IN', 'QUEST_REMOVED', 'ZONE_CHANGED',
                     'ZONE_CHANGED_NEW_AREA', 'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED', 'PLAYER_LEVEL_UP',
                     'BAG_UPDATE_COOLDOWN', 'ADDON_LOADED' }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript('OnEvent', function(_, event, arg1)
    if event == 'ADDON_LOADED' then
        if arg1 == 'Blizzard_ObjectiveTracker' or arg1 == 'ElvUI' then C_Timer.After(0, UpdateBlizzard) end
        return
    end
    if event == 'PLAYER_ENTERING_WORLD' then UpdateBlizzard(); C_Timer.After(2, UpdateBlizzard) end
    if event == 'PLAYER_REGEN_ENABLED' and pendingBlizz then pendingBlizz = false; UpdateBlizzard() end
    if event == 'PLAYER_REGEN_ENABLED' then pendingItems = false end
    if event == 'PLAYER_REGEN_ENABLED' or event == 'PLAYER_REGEN_DISABLED' or event == 'PLAYER_ENTERING_WORLD' then override = false end
    if event == 'BAG_UPDATE_COOLDOWN' then
        for _, b in ipairs(items) do
            if b:IsShown() and b.link and GetItemCooldown then
                local id = tonumber(b.link:match('item:(%d+)'))
                local s, d = GetItemCooldown(id or 0)
                if s and d and d > 0 then b.cd:SetCooldown(s, d) end
            end
        end
        return
    end
    Queue()
end)
-- Entfernungen: alle paar Sekunden neu sortieren
C_Timer.NewTicker(3, function()
    if tracker and tracker:IsShown() and DB().sortBy == 'distance' and not collapsed then Queue() end
end)

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> Quest-Tracker
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    local function Off() return not DB().enable end
    root.args.questTracker = {
        order = 66, type = 'group', name = L['Quest tracker'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; UpdateBlizzard(); AUI:UpdateQuestTracker() end,
        args = {
            info = { order = 1, type = 'description', width = 'full', name = L['QUESTTRACKER_INFO'] .. '\n' },
            enable = { order = 2, type = 'toggle', name = L['Enable'] },
            hideBlizzard = { order = 3, type = 'toggle', name = L["Hide Blizzard's tracker"], disabled = Off },
            showAll = { order = 4, type = 'toggle', name = L['All quests in the log (not only tracked)'], width = 'double', disabled = Off },
            automation = {
                order = 5, type = 'group', name = L['Automation'], guiInline = true,
                args = {
                    autoTrack = { order = 1, type = 'toggle', name = L['Track new quests automatically'], width = 'full' },
                    autoAccept = { order = 2, type = 'toggle', name = L['Accept quests automatically'], width = 'full' },
                    autoTurnIn = { order = 3, type = 'toggle', name = L['Turn in quests automatically (only without reward choice)'], width = 'full' },
                    showAutoBoxes = { order = 4, type = 'toggle', name = L['Show switches in the tracker header'], width = 'full' },
                    hint = { order = 5, type = 'description', name = L['QT_AUTO_HINT'] },
                },
            },
            order = {
                order = 10, type = 'group', name = L['Order & grouping'], guiInline = true, disabled = Off,
                args = {
                    groupByZone = { order = 1, type = 'toggle', name = L['Group by zone (current zone first)'], width = 'double' },
                    separateDungeons = { order = 2, type = 'toggle', name = L['Dungeon and raid quests separately'], width = 'double' },
                    separators = { order = 3, type = 'toggle', name = L['Separator lines between groups'], width = 'double' },
                    sortBy = { order = 4, type = 'select', name = L['Sort by'],
                        values = function() return { distance = L['Distance'], level = L['Level'], name = L['Name'], log = L['Quest log order'] } end },
                    completedPos = { order = 5, type = 'select', name = L['Completed quests'],
                        values = function() return { top = L['Top'], bottom = L['Bottom'] } end },
                },
            },
            details = {
                order = 20, type = 'group', name = L['Details'], guiInline = true, disabled = Off,
                args = {
                    showLevel = { order = 1, type = 'toggle', name = L['Level in difficulty color'] },
                    showTags = { order = 2, type = 'toggle', name = L['Tags (elite, group, dungeon)'] },
                    showDistance = { order = 3, type = 'toggle', name = L['Distance'] },
                    progressBars = { order = 4, type = 'toggle', name = L['Progress bars'] },
                    hideDoneObjectives = { order = 5, type = 'toggle', name = L['Hide completed objectives'] },
                },
            },
            behaviour = {
                order = 30, type = 'group', name = L['Behaviour'], guiInline = true, disabled = Off,
                args = {
                    collapseCombat = { order = 1, type = 'toggle', name = L['Collapse in combat'] },
                    collapseInstance = { order = 2, type = 'toggle', name = L['Collapse in dungeons and raids'] },
                },
            },
            layout = {
                order = 40, type = 'group', name = L['Layout'], guiInline = true, disabled = Off,
                args = {
                    width = { order = 1, type = 'range', name = L['Width'], min = 180, max = 450, step = 1 },
                    maxHeight = { order = 2, type = 'range', name = L['Maximum height'], min = 150, max = 1000, step = 1 },
                    fontSize = { order = 3, type = 'range', name = L['Font size'], min = 9, max = 18, step = 1 },
                    mover = { order = 4, type = 'execute', name = L['Toggle movers'], func = function() E:ToggleMoveMode() end },
                },
            },
            look = {
                order = 50, type = 'group', name = L['Background & border'], guiInline = true, disabled = Off,
                args = {
                    showBackdrop = { order = 1, type = 'toggle', name = L['Show background'] },
                    bgAlpha = { order = 2, type = 'range', name = L['Background opacity'], min = 0, max = 1, step = 0.01, isPercent = true,
                        disabled = function() return Off() or not DB().showBackdrop end },
                    showBorder = { order = 3, type = 'toggle', name = L['Show border'], width = 'full' },
                },
            },
        },
    }
    -- Rahmenfarbe: dieselben Einstellungen wie unter Faerbung -> A-UI - QoL -> Quest-Tracker
    if AUI.GetBorderInlineGroup and E.db.AUI.coloring and E.db.AUI.coloring.borders then
        local grp = AUI.GetBorderInlineGroup('questTracker', L['Border color'], 51, function() ApplyStyle() end, true)
        grp.disabled = function() return Off() or not DB().showBorder end
        root.args.questTracker.args.borderColor = grp
    end
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiQuestTrackerHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiQuestTrackerHooked = true
    end
end
