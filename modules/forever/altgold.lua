--==========================================================================--
-- ElvUI_A-UI - Gold-Statistik zum Alts-Fenster (v1.0, Forever)
-- Klick auf "Gesamtgold" im Alts-Fenster oeffnet rechts daneben:
--   * Verlauf Account-Gold
--   * Verlauf je Charakter (Klassenfarbe, Legende zum Ein-/Ausblenden)
--   * Einnahmen und Ausgaben (Filter: Charakter; Modus: granular oder akkumuliert) mit Kategorien
-- Aufzeichnung: Goldstand und jede Aenderung (mit Quelle: Haendler, Reparatur, Post, Auktionshaus ...)
-- je Charakter in ElvUI_AUIDB.Alts.GoldHistory.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local SNAP_MERGE = 600        -- Goldstaende innerhalb von 10 Minuten zusammenfassen
local MAX_SNAPS, MAX_TX = 2000, 4000
local TQ = { 0, 1, 0.82 }

--==========================================================================--
-- SPEICHER
--==========================================================================--
local function DB()
    if not AUI.AltDB and AUI.InitAltDatabase then AUI:InitAltDatabase() end
    local db = AUI.AltDB or {}
    db.GoldHistory = db.GoldHistory or {}
    return db
end

local function CharKey()
    if AUI.CurrentCharKey then return AUI.CurrentCharKey end
    local name, surname = UnitName('player')
    if surname and surname ~= '' then name = name .. ' ' .. surname end
    return (name or '?') .. '-' .. (GetRealmName() or '?')
end

local function Hist(key)
    local db = DB()
    db.GoldHistory[key] = db.GoldHistory[key] or { snaps = {}, tx = {} }
    return db.GoldHistory[key]
end

local function AddSnap(key, gold, t)
    t = t or time()
    local h = Hist(key)
    local last = h.snaps[#h.snaps]
    if last and t - last[1] < SNAP_MERGE then
        last[1], last[2] = t, gold
    elseif not last or last[2] ~= gold or t - last[1] > 3600 then
        h.snaps[#h.snaps + 1] = { t, gold }
        while #h.snaps > MAX_SNAPS do table.remove(h.snaps, 1) end
    end
end

local function HasHistory(key)
    local h = DB().GoldHistory[key]
    return h and h.snaps and #h.snaps > 0
end

-- Einmalige Bereinigung alter Daten: falsche 0-Punkte beim Einloggen und die daraus entstandenen
-- "Einnahmen" in Hoehe des ganzen Guthabens entfernen.
local function CleanHistory()
    local db = DB()
    if db.goldHistoryClean == 2 then return end
    for _, h in pairs(db.GoldHistory) do
        local snaps, tx = h.snaps or {}, h.tx or {}
        local anyGold = false
        for _, sn in ipairs(snaps) do if (sn[2] or 0) > 0 then anyGold = true break end end
        if anyGold then
            -- Ausgaben, die wirklich auf 0 fuehren, bleiben erhalten
            local function SpentToZero(t)
                for _, x in ipairs(tx) do
                    if x[2] < 0 and x[1] <= t + 5 and x[1] >= t - 900 then return true end
                end
            end
            local before = {}
            for i, sn in ipairs(snaps) do before[i] = sn end
            local kept, zeroAt = {}, {}
            for i, sn in ipairs(snaps) do
                if (sn[2] or 0) == 0 and not SpentToZero(sn[1]) then
                    zeroAt[#zeroAt + 1] = sn[1]
                else
                    kept[#kept + 1] = sn
                end
            end
            h.snaps = kept
            -- Buchung = ganzes Guthaben kurz nach einem entfernten 0-Punkt -> war keine echte Einnahme
            if #zeroAt > 0 then
                local keptTx = {}
                for _, x in ipairs(tx) do
                    local bogus = false
                    if x[2] > 0 then
                        for _, tz in ipairs(zeroAt) do
                            if x[1] >= tz and x[1] - tz <= 120 then
                                for _, sn in ipairs(before) do
                                    if sn[1] >= x[1] - 1 and sn[1] <= x[1] + 120 and sn[2] == x[2] then bogus = true break end
                                end
                            end
                            if bogus then break end
                        end
                    end
                    if not bogus then keptTx[#keptTx + 1] = x end
                end
                h.tx = keptTx
            end
        end
    end
    db.goldHistoryClean = 2
end

-- Einmalig: alte Post-Buchungen zwischen eigenen Charakteren als Umbuchung erkennen
-- (Ausgabe "Post" bei A und Einnahme "Post" in gleicher Hoehe (+ Porto) spaeter bei B).
local function ReconstructTransfers()
    local db = DB()
    if db.goldTransferV1 then return end
    local negs, poss = {}, {}
    for key, h in pairs(db.GoldHistory) do
        for _, x in ipairs(h.tx or {}) do
            if x[3] == 'mail' then
                if x[2] < 0 then negs[#negs + 1] = { key = key, x = x } else poss[#poss + 1] = { key = key, x = x } end
            end
        end
    end
    table.sort(poss, function(a, b) return a.x[1] < b.x[1] end)
    db.MailTransit = db.MailTransit or {}
    for _, p in ipairs(poss) do
        local best
        for _, n in ipairs(negs) do
            if not n.used and n.key ~= p.key and n.x[1] <= p.x[1] and p.x[1] - n.x[1] <= 31 * 86400 then
                local porto = -n.x[2] - p.x[2]
                if porto >= 0 and porto <= 10000 and (not best or n.x[1] > best.x[1]) then best = n end
            end
        end
        if best then
            best.used = true
            local porto = -best.x[2] - p.x[2]
            p.x[3] = 'transfer'
            best.x[2], best.x[3] = -p.x[2], 'transfer'
            if porto > 0 then
                local h = db.GoldHistory[best.key]
                h.tx[#h.tx + 1] = { best.x[1], -porto, 'mail' }
                table.sort(h.tx, function(a, b) return a[1] < b[1] end)
            end
            table.insert(db.MailTransit, { sent = best.x[1], recv = p.x[1], from = best.key, to = p.key, amount = p.x[2] })
        end
    end
    db.goldTransferV1 = true
end

local function AddTx(key, amount, cat)
    local h = Hist(key)
    h.tx[#h.tx + 1] = { time(), amount, cat }
    while #h.tx > MAX_TX do table.remove(h.tx, 1) end
end

--==========================================================================--
-- QUELLE EINER GOLDAENDERUNG ERKENNEN
--==========================================================================--
local open = {}               -- offene Fenster: merchant, mail, auction, taxi, trainer, trade, guildbank, loot
local recent = {}             -- [art] = Zeitpunkt (Quest abgegeben, Reparatur, Beute-Geld)

local CATS = {}
for _, k in ipairs({ 'repair', 'merchant', 'mail', 'auction', 'taxi', 'trainer', 'trade', 'guildbank', 'quest', 'loot', 'other', 'transfer' }) do
    CATS[k] = 'GOLDCAT_' .. k
end
local CAT_ORDER = { 'loot', 'quest', 'merchant', 'repair', 'auction', 'mail', 'trade', 'trainer', 'taxi', 'guildbank', 'other' }

local function Source(delta)
    local now = GetTime()
    local function rec(k, s) return recent[k] and now - recent[k] <= (s or 2) end
    if delta < 0 and rec('repair', 3) then return 'repair' end
    if open.trade then return 'trade' end
    if open.mail then return 'mail' end
    if open.auction then return 'auction' end
    if open.guildbank then return 'guildbank' end
    if open.merchant then return 'merchant' end
    if open.trainer then return 'trainer' end
    if open.taxi then return 'taxi' end
    if delta > 0 and rec('quest', 3) then return 'quest' end
    if delta > 0 and (open.loot or rec('loot', 2)) then return 'loot' end
    return 'other'
end

if _G.RepairAllItems then hooksecurefunc('RepairAllItems', function() recent.repair = GetTime() end) end

--==========================================================================--
-- UMBUCHUNGEN ZWISCHEN EIGENEN CHARAKTEREN (Post)
-- Gold, das per Post an einen eigenen Charakter geht, ist keine Ausgabe/Einnahme, sondern eine
-- Umbuchung. Solange es im Briefkasten liegt, zaehlt es als "unterwegs" weiter zum Account-Gold.
--==========================================================================--
local TRANSIT_MAX_AGE = 31 * 86400          -- Post verfaellt nach 30 Tagen
local function Norm(x) return (tostring(x or ''):gsub('%s', ''):lower()) end
local function SplitKey(key) local n, r = tostring(key):match('^(.*)%-(.-)$'); return n or key, r or '' end
-- Absender/Empfaenger ("Name" oder "Name-Realm") einem eigenen Charakter zuordnen
local function OwnKeyFor(name)
    if not name or name == '' then return nil end
    local n, r = tostring(name):match('^([^%-]+)%-(.+)$')
    n, r = Norm(n or name), Norm(r or GetRealmName())
    for key in pairs(DB().Characters or {}) do
        local kn, kr = SplitKey(key)
        if Norm(kr) == r then
            local first = Norm((kn:match('^(%S+)')))
            if Norm(kn) == n or first == n then return key end
        end
    end
end
local function Transit()
    local db = DB()
    db.MailTransit = db.MailTransit or {}
    return db.MailTransit
end
local function AddTransit(from, to, amount)
    local list = Transit()
    list[#list + 1] = { sent = time(), from = from, to = to, amount = amount }
end
-- Abgeholt (oder zurueckgekommen): aeltesten offenen passenden Eintrag schliessen
local function CloseTransit(key, amount)
    for _, e in ipairs(Transit()) do
        if not e.recv and e.amount == amount and (e.to == key or e.from == key) then e.recv = time() return true end
    end
end
-- Gold unterwegs zum Zeitpunkt t
local function TransitAt(t)
    local sum = 0
    for _, e in ipairs(Transit()) do
        local recv = e.recv or (e.sent + TRANSIT_MAX_AGE)
        if e.sent <= t and t < recv then sum = sum + e.amount end
    end
    return sum
end
local function PruneTransit()
    local list, keep, now = Transit(), {}, time()
    for _, e in ipairs(list) do
        if now - e.sent < 400 * 86400 then keep[#keep + 1] = e end
    end
    DB().MailTransit = keep
end

local sendMoney, pendingSend, pendingRecv = 0, nil, nil
if _G.SetSendMailMoney then hooksecurefunc('SetSendMailMoney', function(amount) sendMoney = tonumber(amount) or 0 end) end
if _G.SendMail then
    hooksecurefunc('SendMail', function(recipient)
        if (sendMoney or 0) > 0 then
            pendingSend = { to = OwnKeyFor(recipient), amount = sendMoney, t = GetTime() }
        end
        sendMoney = 0
    end)
end
local function NoteInbox(i)
    if not GetInboxHeaderInfo then return end
    local _, _, sender, _, money = GetInboxHeaderInfo(i)
    if (money or 0) > 0 then pendingRecv = { from = OwnKeyFor(sender), amount = money, t = GetTime() } end
end
if _G.TakeInboxMoney then hooksecurefunc('TakeInboxMoney', NoteInbox) end
if _G.AutoLootMailItem then hooksecurefunc('AutoLootMailItem', NoteInbox) end

-- Liefert true, wenn die Goldaenderung als Umbuchung verbucht wurde
local function HandleTransfer(key, delta)
    local now = GetTime()
    if delta < 0 and pendingSend and now - pendingSend.t < 5 and pendingSend.to and pendingSend.to ~= key
        and -delta >= pendingSend.amount then
        local amt, to = pendingSend.amount, pendingSend.to
        pendingSend = nil
        AddTx(key, -amt, 'transfer')
        if delta + amt ~= 0 then AddTx(key, delta + amt, 'mail') end      -- Porto
        AddTransit(key, to, amt)
        return true
    end
    if delta > 0 and pendingRecv and now - pendingRecv.t < 5 and pendingRecv.from and delta == pendingRecv.amount then
        pendingRecv = nil
        AddTx(key, delta, 'transfer')
        CloseTransit(key, delta)
        return true
    end
end

local lastMoney
local tracker = CreateFrame('Frame')
local OPEN_EVENTS = {
    MERCHANT_SHOW = { 'merchant', true }, MERCHANT_CLOSED = { 'merchant', false },
    MAIL_SHOW = { 'mail', true }, MAIL_CLOSED = { 'mail', false },
    AUCTION_HOUSE_SHOW = { 'auction', true }, AUCTION_HOUSE_CLOSED = { 'auction', false },
    TAXIMAP_OPENED = { 'taxi', true }, TAXIMAP_CLOSED = { 'taxi', false },
    TRAINER_SHOW = { 'trainer', true }, TRAINER_CLOSED = { 'trainer', false },
    TRADE_SHOW = { 'trade', true }, TRADE_CLOSED = { 'trade', false },
    GUILDBANKFRAME_OPENED = { 'guildbank', true }, GUILDBANKFRAME_CLOSED = { 'guildbank', false },
    LOOT_OPENED = { 'loot', true }, LOOT_CLOSED = { 'loot', false },
}
for e in pairs(OPEN_EVENTS) do pcall(tracker.RegisterEvent, tracker, e) end
for _, e in ipairs({ 'PLAYER_ENTERING_WORLD', 'PLAYER_MONEY', 'QUEST_TURNED_IN', 'QUEST_COMPLETE', 'CHAT_MSG_MONEY', 'PLAYER_LOGOUT' }) do
    pcall(tracker.RegisterEvent, tracker, e)
end
tracker:SetScript('OnEvent', function(_, event)
    local oe = OPEN_EVENTS[event]
    if oe then
        open[oe[1]] = oe[2] or nil
        -- Fenster schliesst oft kurz VOR der Goldbuchung: noch 1 Sekunde als offen werten
        if not oe[2] then recent[oe[1]] = GetTime(); C_Timer.After(1, function() if not open[oe[1]] then recent[oe[1]] = nil end end) end
        return
    end
    if event == 'QUEST_TURNED_IN' or event == 'QUEST_COMPLETE' then recent.quest = GetTime() return end
    if event == 'CHAT_MSG_MONEY' then recent.loot = GetTime() return end
    local money = GetMoney()
    if event == 'PLAYER_ENTERING_WORLD' then
        -- Direkt nach dem Einloggen meldet GetMoney() oft noch 0. Erst einen gueltigen Stand abwarten,
        -- sonst entstehen falsche 0-Punkte im Verlauf und eine "Einnahme" in Hoehe des ganzen Guthabens.
        lastMoney = nil
        local tries = 0
        local function Read()
            tries = tries + 1
            local m = GetMoney()
            if lastMoney then return end                         -- PLAYER_MONEY war schneller
            if (m or 0) > 0 or tries >= 4 then
                lastMoney = m
                if (m or 0) > 0 or not HasHistory(CharKey()) then AddSnap(CharKey(), m) end
            else
                C_Timer.After(2, Read)
            end
        end
        C_Timer.After(2, Read)
        return
    end
    if event == 'PLAYER_LOGOUT' then
        if lastMoney then AddSnap(CharKey(), money) end
        return
    end
    -- PLAYER_MONEY
    if not lastMoney then
        -- erster gueltiger Stand der Sitzung: nur merken, keine Buchung
        lastMoney = money
        AddSnap(CharKey(), money)
        return
    end
    if lastMoney then
        local delta = money - lastMoney
        if delta ~= 0 then
            local src = Source(delta)
            -- gerade geschlossene Fenster zaehlen noch kurz mit
            if src == 'other' then
                for _, k in ipairs({ 'merchant', 'mail', 'auction', 'trade', 'trainer', 'taxi', 'guildbank' }) do
                    if recent[k] and GetTime() - recent[k] <= 1 then src = k break end
                end
            end
            if not (src == 'mail' and HandleTransfer(CharKey(), delta)) then AddTx(CharKey(), delta, src) end
        end
    end
    lastMoney = money
    AddSnap(CharKey(), money)
    if AUI.AltGoldStats and AUI.AltGoldStats:IsShown() then AUI.AltGoldStats:Refresh() end
end)

--==========================================================================--
-- HILFEN
--==========================================================================--
local GOLD_ICON = '|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t'
local SILVER_ICON = '|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t'
local COPPER_ICON = '|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t'

local function Money(c, short)
    c = math.floor(c or 0)
    local neg = c < 0
    c = math.abs(c)
    local g, s, k = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
    local txt
    if short then
        if g >= 10000 then txt = string.format('%.1fk', g / 1000) .. GOLD_ICON
        elseif g > 0 then txt = g .. GOLD_ICON
        elseif s > 0 then txt = s .. SILVER_ICON
        else txt = k .. COPPER_ICON end
    else
        if g > 0 then txt = BreakUpLargeNumbers(g) .. GOLD_ICON .. ' ' .. s .. SILVER_ICON
        elseif s > 0 then txt = s .. SILVER_ICON .. ' ' .. k .. COPPER_ICON
        else txt = k .. COPPER_ICON end
    end
    return (neg and '-' or '') .. txt
end

local function ClassColor(class)
    local c = (E.ClassColor and E:ClassColor(class, true)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

-- Goldstand eines Charakters zum Zeitpunkt t (Stufenverlauf); vor dem ersten Eintrag nil
local function ValueAt(snaps, t)
    local v
    for i = 1, #snaps do
        if snaps[i][1] <= t then v = snaps[i][2] else break end
    end
    return v
end

local function Characters()
    local list = {}
    local db = DB()
    for key, d in pairs(db.Characters or {}) do
        -- Charaktere ohne Verlauf: aktuellen Stand als ersten Punkt nehmen
        local h = db.GoldHistory[key]
        if (not h or #h.snaps == 0) and d.gold then
            AddSnap(key, d.gold, d.lastUpdate or time())
        end
        list[#list + 1] = { key = key, name = d.name or key, class = d.class, gold = d.gold or 0 }
    end
    table.sort(list, function(a, b) return a.gold > b.gold end)
    return list
end

--==========================================================================--
-- DIAGRAMM (Linien und Balken)
--==========================================================================--
local function FS(parent, size)
    local t = parent:CreateFontString(nil, 'OVERLAY')
    t:FontTemplate(nil, size or 11, 'OUTLINE')
    return t
end

local function NewGraph(parent, h)
    local g = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
    if g.SetTemplate then g:SetTemplate('Transparent') end
    g:SetHeight(h)
    g.title = FS(g, 12)
    g.title:SetPoint('TOPLEFT', 6, -5)
    g.plot = CreateFrame('Frame', nil, g)
    g.plot:SetPoint('TOPLEFT', 52, -22)
    g.plot:SetPoint('BOTTOMRIGHT', -8, 16)
    g.lines, g.bars, g.labels, g.grid = {}, {}, {}, {}
    g.series = {}
    -- Maus: Werte zum Zeitpunkt unter dem Zeiger
    g.hover = g.plot:CreateTexture(nil, 'OVERLAY')
    g.hover:SetColorTexture(1, 1, 1, 0.25)
    g.hover:SetWidth(1)
    g.hover:Hide()
    g.plot:EnableMouse(true)
    g.plot:SetScript('OnUpdate', function(self)
        if not self:IsMouseOver() or not g.tMin then g.hover:Hide(); if g.tipShown then GameTooltip:Hide(); g.tipShown = nil end return end
        local x = GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0)
        local w = self:GetWidth()
        if w <= 0 then return end
        local f = math.max(0, math.min(1, x / w))
        local t = g.tMin + f * (g.tMax - g.tMin)
        g.hover:ClearAllPoints()
        g.hover:SetPoint('TOP', self, 'TOPLEFT', f * w, 0)
        g.hover:SetPoint('BOTTOM', self, 'BOTTOMLEFT', f * w, 0)
        g.hover:Show()
        GameTooltip:SetOwner(self, 'ANCHOR_CURSOR')
        GameTooltip:AddLine(date(g.span > 2 * 86400 and '%d.%m.%Y %H:%M' or '%d.%m. %H:%M', t), 1, 1, 1)
        if g.tooltipFn then g.tooltipFn(t) end
        GameTooltip:Show()
        g.tipShown = true
    end)
    return g
end

local function GetLine(g, i)
    local l = g.lines[i]
    if not l then l = g.plot:CreateLine(nil, 'ARTWORK'); l:SetThickness(1.5); g.lines[i] = l end
    return l
end
local function GetBar(g, i)
    local b = g.bars[i]
    if not b then b = g.plot:CreateTexture(nil, 'ARTWORK'); g.bars[i] = b end
    return b
end
local function GetLabel(g, i)
    local l = g.labels[i]
    if not l then l = FS(g, 9); l:SetTextColor(0.7, 0.7, 0.7); g.labels[i] = l end
    return l
end
local function GetGrid(g, i)
    local l = g.grid[i]
    if not l then l = g.plot:CreateTexture(nil, 'BACKGROUND'); l:SetHeight(1); l:SetColorTexture(1, 1, 1, 0.07); g.grid[i] = l end
    return l
end

local function ClearGraph(g)
    for _, x in ipairs(g.lines) do x:Hide() end
    for _, x in ipairs(g.bars) do x:Hide() end
    for _, x in ipairs(g.labels) do x:Hide() end
    for _, x in ipairs(g.grid) do x:Hide() end
end

-- Achsen: y von yMin bis yMax, x von tMin bis tMax
local function DrawAxes(g, yMin, yMax, tMin, tMax)
    g.tMin, g.tMax, g.span = tMin, tMax, tMax - tMin
    local w, h = g.plot:GetWidth(), g.plot:GetHeight()
    local li = 0
    for i = 0, 4 do
        local v = yMin + (yMax - yMin) * i / 4
        local y = h * i / 4
        local gl = GetGrid(g, i + 1)
        gl:ClearAllPoints()
        gl:SetPoint('BOTTOMLEFT', g.plot, 'BOTTOMLEFT', 0, y)
        gl:SetPoint('BOTTOMRIGHT', g.plot, 'BOTTOMRIGHT', 0, y)
        gl:Show()
        li = li + 1
        local lb = GetLabel(g, li)
        lb:ClearAllPoints()
        lb:SetPoint('RIGHT', g.plot, 'BOTTOMLEFT', -3, y)
        lb:SetText(Money(v, true))
        lb:Show()
    end
    local fmt = (tMax - tMin) > 2 * 86400 and '%d.%m.' or '%H:%M'
    for i = 0, 2 do
        li = li + 1
        local lb = GetLabel(g, li)
        lb:ClearAllPoints()
        local x = w * i / 2
        lb:SetPoint(i == 0 and 'TOPLEFT' or (i == 2 and 'TOPRIGHT' or 'TOP'), g.plot, 'BOTTOMLEFT', x, -2)
        lb:SetText(date(fmt, tMin + (tMax - tMin) * i / 2))
        lb:Show()
    end
    return w, h
end

-- Linien: series = { { values = { [1..n] = Zahl oder nil }, r, g, b } }, n Stuetzstellen
local function DrawLines(g, series, n, yMin, yMax, tMin, tMax)
    local w, h = DrawAxes(g, yMin, yMax, tMin, tMax)
    local span = math.max(1, yMax - yMin)
    local li = 0
    for _, s in ipairs(series) do
        local px, py
        for i = 1, n do
            local v = s.values[i]
            if v then
                local x = w * (i - 1) / (n - 1)
                local y = h * (v - yMin) / span
                if px then
                    li = li + 1
                    local l = GetLine(g, li)
                    l:SetStartPoint('BOTTOMLEFT', g.plot, px, py)
                    l:SetEndPoint('BOTTOMLEFT', g.plot, x, y)
                    l:SetColorTexture(s.r, s.g, s.b, 1)
                    l:Show()
                end
                px, py = x, y
            else
                px, py = nil, nil
            end
        end
    end
end

--==========================================================================--
-- FENSTER
--==========================================================================--
local RANGES = { { key = 'day', secs = 86400, label = '24h' }, { key = 'week', secs = 7 * 86400, label = '7d' },
                 { key = 'month', secs = 30 * 86400, label = '30d' }, { key = 'all', secs = nil, label = 'All' } }
local SAMPLES = 120

local W
local TI_Refresh

local function MakeButton(parent, text, w, fn)
    local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    b:SetSize(w, 20)
    b:SetText(text)
    b:SetScript('OnClick', fn)
    local S = E:GetModule('Skins', true)
    if S and S.HandleButton then pcall(S.HandleButton, S, b) end
    return b
end

local function SetSelected(b, on)
    local fs = b.GetFontString and b:GetFontString()
    if fs then if on then fs:SetTextColor(TQ[1], TQ[2], TQ[3]) else fs:SetTextColor(1, 1, 1) end end
end

-- kleines Auswahlmenue (Charakterfilter)
local menu
local function ShowMenu(anchor, items)
    if not menu then
        menu = CreateFrame('Frame', 'AUI_AltGoldMenu', E.UIParent, 'BackdropTemplate')
        if menu.SetTemplate then menu:SetTemplate('Transparent') end
        menu:SetFrameStrata('FULLSCREEN_DIALOG')
        menu:EnableMouse(true)
        menu.rows = {}
        menu:Hide()
        tinsert(UISpecialFrames, 'AUI_AltGoldMenu')
    end
    if menu:IsShown() then menu:Hide() return end
    local w, y = 160, -4
    for i, it in ipairs(items) do
        local b = menu.rows[i]
        if not b then
            b = CreateFrame('Button', nil, menu)
            b:SetHeight(18)
            local hl = b:CreateTexture(nil, 'HIGHLIGHT'); hl:SetAllPoints(b); hl:SetColorTexture(0, 1, 0.82, 0.15)
            b.text = FS(b, 12)
            b.text:SetPoint('LEFT', 6, 0)
            menu.rows[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', menu, 'TOPLEFT', 4, y)
        b:SetPoint('RIGHT', menu, 'RIGHT', -4, 0)
        b.text:SetText(it.text)
        b:SetScript('OnClick', function() menu:Hide(); it.func() end)
        b:Show()
        w = math.max(w, b.text:GetStringWidth() + 20)
        y = y - 18
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(w, -y + 4)
    menu:ClearAllPoints()
    menu:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -2)
    menu:Show()
end

-- Mehrfachauswahl (Charaktere im Verlauf): bleibt beim Anhaken offen
local pick
local function ShowCharPicker(anchor)
    if not pick then
        pick = CreateFrame('Frame', 'AUI_AltGoldCharPicker', E.UIParent, 'BackdropTemplate')
        if pick.SetTemplate then pick:SetTemplate('Transparent') end
        pick:SetFrameStrata('FULLSCREEN_DIALOG')
        pick:EnableMouse(true)
        pick.rows = {}
        pick:Hide()
        tinsert(UISpecialFrames, 'AUI_AltGoldCharPicker')
        pick:SetScript('OnUpdate', function(self, el)
            if self:IsMouseOver() or (self.anchor and self.anchor:IsMouseOver()) then self.away = 0 return end
            self.away = (self.away or 0) + el
            if self.away > 1.5 then self:Hide() end
        end)
    end
    if pick:IsShown() then pick:Hide() return end
    pick.anchor = anchor
    pick:Show()
    if W then W:FillPicker() end
end

local function PickerRow(i)
    local b = pick.rows[i]
    if b then return b end
    b = CreateFrame('Button', nil, pick)
    b:SetHeight(18)
    local hl = b:CreateTexture(nil, 'HIGHLIGHT'); hl:SetAllPoints(b); hl:SetColorTexture(0, 1, 0.82, 0.15)
    b.box = CreateFrame('Frame', nil, b, 'BackdropTemplate')
    if b.box.SetTemplate then b.box:SetTemplate('Default') end
    b.box:SetSize(12, 12)
    b.box:SetPoint('LEFT', 6, 0)
    b.check = b.box:CreateTexture(nil, 'OVERLAY')
    b.check:SetPoint('TOPLEFT', 2, -2); b.check:SetPoint('BOTTOMRIGHT', -2, 2)
    b.check:SetColorTexture(0, 1, 0.82, 1)
    b.text = FS(b, 12)
    b.text:SetPoint('LEFT', b.box, 'RIGHT', 6, 0)
    pick.rows[i] = b
    return b
end

local function Build()
    local host = _G.AUI_AltInfoFrame
    W = CreateFrame('Frame', 'AUI_AltGoldStats', host or E.UIParent, 'BackdropTemplate')
    if W.SetTemplate then W:SetTemplate('Transparent') end
    W:SetWidth(640)
    if host then
        W:SetPoint('TOPLEFT', host, 'TOPRIGHT', 4, 0)
        W:SetPoint('BOTTOMLEFT', host, 'BOTTOMRIGHT', 4, 0)
    else
        W:SetSize(640, 640); W:SetPoint('CENTER')
    end
    W:SetFrameStrata('HIGH')
    W:EnableMouse(true)
    W:Hide()
    AUI.AltGoldStats = W
    W.range = 'week'
    W.filter = nil          -- nil = alle Charaktere
    W.mode = 'granular'
    W.hidden = {}           -- ausgeblendete Charaktere im Verlauf

    W.title = FS(W, 16)
    W.title:SetPoint('TOPLEFT', 12, -10)
    W.title:SetText('|cff00ffd2A-UI|r ' .. L['Gold statistics'])
    local close = CreateFrame('Button', nil, W, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', 2, 2)
    local S = E:GetModule('Skins', true)
    if S and S.HandleCloseButton then pcall(S.HandleCloseButton, S, close) end

    -- Zeitraum
    W.rangeBtns = {}
    local prev
    for i = #RANGES, 1, -1 do
        local r = RANGES[i]
        local b = MakeButton(W, L['RANGE_' .. r.key], 60, function() W.range = r.key; W:Refresh() end)
        if prev then b:SetPoint('RIGHT', prev, 'LEFT', -4, 0) else b:SetPoint('TOPRIGHT', -30, -8) end
        b.key = r.key
        W.rangeBtns[#W.rangeBtns + 1] = b
        prev = b
    end

    -- Diagramme
    W.gAccount = NewGraph(W, 150)
    W.gAccount:SetPoint('TOPLEFT', 10, -36); W.gAccount:SetPoint('TOPRIGHT', -10, -36)
    W.gChars = NewGraph(W, 150)
    W.gChars:SetPoint('TOPLEFT', W.gAccount, 'BOTTOMLEFT', 0, -6); W.gChars:SetPoint('TOPRIGHT', W.gAccount, 'BOTTOMRIGHT', 0, -6)
    -- Legende
    W.legend = CreateFrame('Frame', nil, W)
    W.legend:SetPoint('TOPLEFT', W.gChars, 'BOTTOMLEFT', 0, -2); W.legend:SetPoint('TOPRIGHT', W.gChars, 'BOTTOMRIGHT', 0, -2)
    W.legend:SetHeight(2)
    -- Auswahl der Charaktere im Verlauf (Dropdown mit Haken)
    W.charBtn = MakeButton(W.gChars, '', 190, function(self) ShowCharPicker(self) end)
    W.charBtn:SetPoint('TOPRIGHT', W.gChars, 'TOPRIGHT', -4, -3)
    W.charBtn:SetHeight(18)

    -- Einnahmen / Ausgaben
    W.flowHead = CreateFrame('Frame', nil, W)
    W.flowHead:SetPoint('TOPLEFT', W.legend, 'BOTTOMLEFT', 0, -4); W.flowHead:SetPoint('TOPRIGHT', W.legend, 'BOTTOMRIGHT', 0, -4)
    W.flowHead:SetHeight(22)
    local ft = FS(W.flowHead, 13)
    ft:SetPoint('LEFT', 2, 0)
    ft:SetText('|cffffd100' .. L['Income and expenses'] .. '|r')
    W.filterBtn = MakeButton(W.flowHead, '', 170, function(self)
        local items = { { text = L['All characters'], func = function() W.filter = nil; W:Refresh() end } }
        for _, c in ipairs(Characters()) do
            local r, g, b = ClassColor(c.class)
            items[#items + 1] = { text = string.format('|cff%02x%02x%02x%s|r', r * 255, g * 255, b * 255, c.name),
                func = function() W.filter = c.key; W:Refresh() end }
        end
        ShowMenu(self, items)
    end)
    W.filterBtn:SetPoint('LEFT', ft, 'RIGHT', 12, 0)
    W.modeBtns = {}
    W.modeBtns.cumulative = MakeButton(W.flowHead, L['Accumulated'], 100, function() W.mode = 'cumulative'; W:Refresh() end)
    W.modeBtns.cumulative:SetPoint('RIGHT', W.flowHead, 'RIGHT', 0, 0)
    W.modeBtns.granular = MakeButton(W.flowHead, L['Granular'], 100, function() W.mode = 'granular'; W:Refresh() end)
    W.modeBtns.granular:SetPoint('RIGHT', W.modeBtns.cumulative, 'LEFT', -4, 0)

    W.gFlow = NewGraph(W, 160)
    W.gFlow:SetPoint('TOPLEFT', W.flowHead, 'BOTTOMLEFT', 0, -4)
    W.gFlow:SetPoint('TOPRIGHT', W.flowHead, 'BOTTOMRIGHT', -210, -4)
    W.cats = CreateFrame('Frame', nil, W, 'BackdropTemplate')
    if W.cats.SetTemplate then W.cats:SetTemplate('Transparent') end
    W.cats:SetPoint('TOPLEFT', W.gFlow, 'TOPRIGHT', 6, 0)
    W.cats:SetPoint('BOTTOMRIGHT', W, 'BOTTOMRIGHT', -10, 10)   -- bis zum Fensterrand
    W.cats.rows = {}
    function W.cats:Row(i)
        local r = self.rows[i]
        if r then return r end
        r = { left = FS(self, 11), right = FS(self, 11) }
        r.left:SetJustifyH('LEFT'); r.right:SetJustifyH('RIGHT')
        r.left:SetPoint('TOPLEFT', 6, -6 - (i - 1) * 13)
        r.right:SetPoint('TOPRIGHT', -6, -6 - (i - 1) * 13)
        r.left:SetPoint('RIGHT', r.right, 'LEFT', -4, 0)
        r.left:SetWordWrap(false)
        self.rows[i] = r
        return r
    end
    W.summary = FS(W, 12)
    W.summary:SetPoint('TOPLEFT', W.gFlow, 'BOTTOMLEFT', 2, -6)
    W.summary:SetPoint('RIGHT', W, 'RIGHT', -10, 0)
    W.summary:SetJustifyH('LEFT')

    function W:Refresh() TI_Refresh(self) end

    -- Inhalt der Charakterauswahl
    function W:FillPicker()
        if not (pick and pick:IsShown()) then return end
        local chars = Characters()
        local items = {
            { text = '|cff00ffd2' .. L['Select all'] .. '|r', func = function() wipe(W.hidden); W:Refresh() end },
            { text = '|cff00ffd2' .. L['Select none'] .. '|r', func = function() for _, c in ipairs(chars) do W.hidden[c.key] = true end; W:Refresh() end },
        }
        for _, c in ipairs(chars) do
            local r, g, b = ClassColor(c.class)
            items[#items + 1] = { check = not W.hidden[c.key], text = string.format('|cff%02x%02x%02x%s|r  |cff888888%s|r', r * 255, g * 255, b * 255, c.name, Money(c.gold, true)),
                func = function() W.hidden[c.key] = not W.hidden[c.key] or nil; W:Refresh() end }
        end
        local w, y = 200, -4
        for i, it in ipairs(items) do
            local row = PickerRow(i)
            row:ClearAllPoints()
            row:SetPoint('TOPLEFT', pick, 'TOPLEFT', 4, y)
            row:SetPoint('RIGHT', pick, 'RIGHT', -4, 0)
            row.box:SetShown(it.check ~= nil)
            row.check:SetShown(it.check == true)
            row.text:ClearAllPoints()
            if it.check ~= nil then row.text:SetPoint('LEFT', row.box, 'RIGHT', 6, 0) else row.text:SetPoint('LEFT', row, 'LEFT', 6, 0) end
            row.text:SetText(it.text)
            row:SetScript('OnClick', function() it.func(); W:FillPicker() end)
            row:Show()
            w = math.max(w, row.text:GetStringWidth() + 40)
            y = y - 18
        end
        for i = #items + 1, #pick.rows do pick.rows[i]:Hide() end
        pick:SetSize(w, -y + 4)
        pick:ClearAllPoints()
        pick:SetPoint('TOPRIGHT', pick.anchor, 'BOTTOMRIGHT', 0, -2)
    end
    if AUI.UpdateBorderColors then pcall(AUI.UpdateBorderColors, AUI) end
end

--==========================================================================--
-- INHALT
--==========================================================================--
TI_Refresh = function(self)
    if not self:IsShown() then return end
    CleanHistory()
    ReconstructTransfers()
    PruneTransit()
    local chars = Characters()
    local db = DB()
    local now = time()
    -- Zeitraum
    local tMin
    for _, r in ipairs(RANGES) do if r.key == self.range and r.secs then tMin = now - r.secs end end
    if not tMin then
        tMin = now - 86400
        for _, c in ipairs(chars) do
            local h = db.GoldHistory[c.key]
            if h and h.snaps[1] and h.snaps[1][1] < tMin then tMin = h.snaps[1][1] end
        end
    end
    local tMax = now
    for _, b in ipairs(self.rangeBtns) do SetSelected(b, b.key == self.range) end

    -- Stuetzstellen
    local times = {}
    for i = 1, SAMPLES do times[i] = tMin + (tMax - tMin) * (i - 1) / (SAMPLES - 1) end

    -- 1) Account-Gold und 2) je Charakter
    local account, perChar = {}, {}
    local yMaxAcc, yMaxChar = 0, 0
    for i = 1, SAMPLES do account[i] = 0 end
    for _, c in ipairs(chars) do
        local snaps = (db.GoldHistory[c.key] or {}).snaps or {}
        local vals = {}
        local first = snaps[1] and snaps[1][2]
        for i, t in ipairs(times) do
            local v = ValueAt(snaps, t)
            if i == SAMPLES and c.gold then v = c.gold end       -- Jetzt: aktueller Stand aus dem Alts-Modul
            vals[i] = v
            account[i] = account[i] + (v or first or 0)    -- vor dem ersten Eintrag: ersten bekannten Stand annehmen
            if v and not self.hidden[c.key] and v > yMaxChar then yMaxChar = v end
        end
        local r, g, b = ClassColor(c.class)
        perChar[#perChar + 1] = { key = c.key, name = c.name, values = vals, r = r, g = g, b = b, snaps = snaps }
    end
    for i, t in ipairs(times) do account[i] = account[i] + (i == SAMPLES and TransitAt(time()) or TransitAt(t)) end
    for i = 1, SAMPLES do if account[i] > yMaxAcc then yMaxAcc = account[i] end end
    local inTransit = TransitAt(time())

    local gA = self.gAccount
    ClearGraph(gA)
    gA.title:SetText('|cffffd100' .. L['Account gold'] .. '|r  ' .. Money(account[SAMPLES])
        .. (inTransit > 0 and ('  |cff888888(' .. string.format(L['%s in the mail'], Money(inTransit)) .. ')|r') or ''))
    DrawLines(gA, { { values = account, r = TQ[1], g = TQ[2], b = TQ[3] } }, SAMPLES, 0, math.max(10000, yMaxAcc * 1.1), tMin, tMax)
    gA.tooltipFn = function(t)
        local sum = 0
        for _, s in ipairs(perChar) do sum = sum + (ValueAt(s.snaps, t) or (s.snaps[1] and s.snaps[1][2]) or 0) end
        local tr = TransitAt(t)
        GameTooltip:AddDoubleLine(L['Account gold'], Money(sum + tr), 1, 0.82, 0, 1, 1, 1)
        if tr > 0 then GameTooltip:AddDoubleLine(L['of which in the mail'], Money(tr), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7) end
    end

    local gC = self.gChars
    ClearGraph(gC)
    gC.title:SetText('|cffffd100' .. L['Gold per character'] .. '|r')
    local shown = {}
    for _, s in ipairs(perChar) do if not self.hidden[s.key] then shown[#shown + 1] = s end end
    DrawLines(gC, shown, SAMPLES, 0, math.max(10000, yMaxChar * 1.1), tMin, tMax)
    gC.tooltipFn = function(t)
        for _, s in ipairs(perChar) do
            if not self.hidden[s.key] then
                local v = ValueAt(s.snaps, t)
                if v then GameTooltip:AddDoubleLine(s.name, Money(v), s.r, s.g, s.b, 1, 1, 1) end
            end
        end
    end

    -- Charakterauswahl-Knopf: Anzahl der gezeigten
    local nShown = 0
    for _, c in ipairs(chars) do if not self.hidden[c.key] then nShown = nShown + 1 end end
    self.charBtn:SetText(string.format('%s (%d/%d)  v', L['Characters'], nShown, #chars))

    -- 3) Einnahmen / Ausgaben
    local filterName = L['All characters']
    for _, c in ipairs(chars) do
        if c.key == self.filter then
            local r, g, b = ClassColor(c.class)
            filterName = string.format('|cff%02x%02x%02x%s|r', r * 255, g * 255, b * 255, c.name)
        end
    end
    self.filterBtn:SetText(filterName .. '  v')
    SetSelected(self.modeBtns.granular, self.mode == 'granular')
    SetSelected(self.modeBtns.cumulative, self.mode == 'cumulative')

    local span = tMax - tMin
    local bucket = (span <= 2 * 86400) and 3600 or ((span <= 45 * 86400) and 86400 or 7 * 86400)
    local nB = math.max(1, math.ceil(span / bucket))
    local inc, exp = {}, {}
    for i = 1, nB do inc[i], exp[i] = 0, 0 end
    local catIn, catOut, totIn, totOut = {}, {}, 0, 0
    local trIn, trOut = 0, 0
    for _, c in ipairs(chars) do
        if not self.filter or self.filter == c.key then
            local h = db.GoldHistory[c.key]
            for _, tx in ipairs(h and h.tx or {}) do
                local t, a, cat = tx[1], tx[2], tx[3] or 'other'
                if t >= tMin and t <= tMax and cat == 'transfer' then
                    if a > 0 then trIn = trIn + a else trOut = trOut - a end
                elseif t >= tMin and t <= tMax then
                    local bi = math.min(nB, math.floor((t - tMin) / bucket) + 1)
                    if a > 0 then
                        inc[bi] = inc[bi] + a; totIn = totIn + a; catIn[cat] = (catIn[cat] or 0) + a
                    else
                        exp[bi] = exp[bi] - a; totOut = totOut - a; catOut[cat] = (catOut[cat] or 0) - a
                    end
                end
            end
        end
    end

    local gF = self.gFlow
    ClearGraph(gF)
    if not gF.empty then
        gF.empty = FS(gF, 12)
        gF.empty:SetPoint('CENTER', gF.plot, 'CENTER')
        gF.empty:SetTextColor(0.6, 0.6, 0.6)
    end
    local hasData = (totIn + totOut) > 0
    gF.empty:SetText(hasData and '' or L['No income or expenses recorded in this period yet.'])
    if not hasData then
        gF.title:SetText('|cffffd100' .. (self.mode == 'granular' and L['Per period'] or L['Accumulated']) .. '|r')
        gF.tooltipFn = nil
        gF.tMin = nil
    end
    if hasData then
    if self.mode == 'granular' then
        -- Balken: Einnahmen gruen nach oben, Ausgaben rot nach unten
        local m = 1
        for i = 1, nB do m = math.max(m, inc[i], exp[i]) end
        gF.title:SetText('|cffffd100' .. L['Per period'] .. '|r |cff888888(' .. (bucket == 3600 and L['hourly'] or (bucket == 86400 and L['daily'] or L['weekly'])) .. ')|r')
        local w, h = DrawAxes(gF, -m, m, tMin, tMax)
        local zero = h / 2
        local bw = math.max(1, w / nB - 1)
        local bi = 0
        for i = 1, nB do
            local x = (i - 1) * w / nB
            if inc[i] > 0 then
                bi = bi + 1
                local b = GetBar(gF, bi)
                b:ClearAllPoints()
                b:SetPoint('BOTTOMLEFT', gF.plot, 'BOTTOMLEFT', x, zero)
                b:SetSize(bw, math.max(1, (h / 2) * inc[i] / m))
                b:SetColorTexture(0.3, 0.9, 0.3, 0.9)
                b:Show()
            end
            if exp[i] > 0 then
                bi = bi + 1
                local b = GetBar(gF, bi)
                b:ClearAllPoints()
                b:SetPoint('TOPLEFT', gF.plot, 'BOTTOMLEFT', x, zero)
                b:SetSize(bw, math.max(1, (h / 2) * exp[i] / m))
                b:SetColorTexture(1, 0.3, 0.3, 0.9)
                b:Show()
            end
        end
        gF.tooltipFn = function(t)
            local i = math.min(nB, math.floor((t - tMin) / bucket) + 1)
            GameTooltip:AddDoubleLine(L['Income'], Money(inc[i] or 0), 1, 0.82, 0, 0.3, 1, 0.3)
            GameTooltip:AddDoubleLine(L['Expenses'], Money(exp[i] or 0), 1, 0.82, 0, 1, 0.3, 0.3)
        end
    else
        -- akkumuliert: laufende Summen von Einnahmen, Ausgaben und Bilanz
        local cIn, cOut, cNet = {}, {}, {}
        local si, so = 0, 0
        local yMin, yMax = 0, 1
        for i = 1, nB do
            si, so = si + inc[i], so + exp[i]
            cIn[i], cOut[i], cNet[i] = si, so, si - so
            yMax = math.max(yMax, si, so, si - so)
            yMin = math.min(yMin, si - so)
        end
        gF.title:SetText('|cffffd100' .. L['Accumulated'] .. '|r')
        local n = math.max(2, nB)
        if nB == 1 then cIn[2], cOut[2], cNet[2] = cIn[1], cOut[1], cNet[1] end
        DrawLines(gF, {
            { values = cIn, r = 0.3, g = 0.9, b = 0.3 },
            { values = cOut, r = 1, g = 0.3, b = 0.3 },
            { values = cNet, r = TQ[1], g = TQ[2], b = TQ[3] },
        }, n, yMin * 1.1, yMax * 1.1, tMin, tMax)
        gF.tooltipFn = function(t)
            local i = math.min(nB, math.floor((t - tMin) / bucket) + 1)
            GameTooltip:AddDoubleLine(L['Income'], Money(cIn[i] or 0), 1, 0.82, 0, 0.3, 1, 0.3)
            GameTooltip:AddDoubleLine(L['Expenses'], Money(cOut[i] or 0), 1, 0.82, 0, 1, 0.3, 0.3)
            GameTooltip:AddDoubleLine(L['GOLD_BALANCE'], Money(cNet[i] or 0), 1, 0.82, 0, TQ[1], TQ[2], TQ[3])
        end
    end
    end

    -- Kategorien: Name links, Betrag rechtsbuendig, nach Hoehe sortiert. Passt nicht alles in den
    -- Kasten, werden die kleinsten Posten je Seite zu "Weitere" zusammengefasst.
    local function Sorted(t)
        local out = {}
        for k, v in pairs(t) do if v and v > 0 then out[#out + 1] = { k = k, v = v } end end
        table.sort(out, function(a, b) return a.v > b.v end)
        return out
    end
    local inL, outL = Sorted(catIn), Sorted(catOut)
    local boxH = (self.cats:GetHeight() or 200) - 12
    local maxRows = math.max(6, math.floor(boxH / 13))
    local function Fit(list, budget)
        if #list <= budget then return list end
        local keep, rest = {}, 0
        for i, e in ipairs(list) do
            if i < budget then keep[#keep + 1] = e else rest = rest + e.v end
        end
        keep[#keep + 1] = { k = 'more', v = rest }
        return keep
    end
    local hasTr = (trIn + trOut) > 0
    local budget = maxRows - 3 - (hasTr and 4 or 0) -- 2 Ueberschriften + 1 Abstand (+ Umbuchungen)
    local bIn = math.max(1, math.min(#inL, math.ceil(budget * #inL / math.max(1, #inL + #outL))))
    local bOut = math.max(1, budget - bIn)
    inL, outL = Fit(inL, bIn), Fit(outL, bOut)
    local rows = {}
    rows[#rows + 1] = { '|cff40ff40' .. L['Income'] .. '|r', '' }
    for _, e in ipairs(inL) do rows[#rows + 1] = { '  ' .. (e.k == 'more' and L['More'] or L[CATS[e.k]]), Money(e.v) } end
    rows[#rows + 1] = { ' ', '' }
    rows[#rows + 1] = { '|cffff5050' .. L['Expenses'] .. '|r', '' }
    for _, e in ipairs(outL) do rows[#rows + 1] = { '  ' .. (e.k == 'more' and L['More'] or L[CATS[e.k]]), Money(e.v) } end
    if hasTr then
        rows[#rows + 1] = { ' ', '' }
        rows[#rows + 1] = { '|cff00ffd2' .. L['Transfers (own characters)'] .. '|r', '' }
        if self.filter then
            rows[#rows + 1] = { '  ' .. L['received'], Money(trIn) }
            rows[#rows + 1] = { '  ' .. L['sent'], Money(trOut) }
        else
            rows[#rows + 1] = { '  ' .. L['moved'], Money(math.max(trIn, trOut)) }
        end
    end
    for i, r in ipairs(self.cats.rows) do r.left:Hide(); r.right:Hide() end
    for i, d in ipairs(rows) do
        local r = self.cats:Row(i)
        r.left:SetText(d[1]); r.right:SetText(d[2])
        r.left:Show(); r.right:Show()
    end

    local net = totIn - totOut
    self.summary:SetText(string.format('%s |cff40ff40%s|r   |cff888888|||r   %s |cffff5050%s|r   |cff888888|||r   %s %s%s|r',
        L['Income'] .. ':', Money(totIn), L['Expenses'] .. ':', Money(totOut), L['GOLD_BALANCE'] .. ':',
        net >= 0 and '|cff00ffd2' or '|cffff5050', Money(net)))
end

function AUI:ToggleAltGoldStats()
    if not W then Build() end
    if W:IsShown() then W:Hide() return end
    W:Show()
    W:Refresh()
end

--==========================================================================--
-- KLICK AUF "GESAMTGOLD" IM ALTS-FENSTER
--==========================================================================--
local function AttachToAlts()
    local host = _G.AUI_AltInfoFrame
    local fs = host and host.TotalGoldText
    if not fs or host.auiGoldBtn then return end
    local b = CreateFrame('Button', nil, host)
    b:SetPoint('TOPLEFT', fs, 'TOPLEFT', -4, 4)
    b:SetPoint('BOTTOMRIGHT', fs, 'BOTTOMRIGHT', 4, -4)
    b:SetFrameLevel(host:GetFrameLevel() + 10)
    local hl = b:CreateTexture(nil, 'HIGHLIGHT')
    hl:SetAllPoints(b); hl:SetColorTexture(0, 1, 0.82, 0.12)
    b:SetScript('OnClick', function() AUI:ToggleAltGoldStats() end)
    b:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(L['Click: gold statistics'], 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
    host.auiGoldBtn = b
    host:HookScript('OnHide', function() if W then W:Hide() end end)
end

do
    local f = CreateFrame('Frame')
    f:RegisterEvent('PLAYER_LOGIN')
    f:SetScript('OnEvent', function() C_Timer.After(1, AttachToAlts) end)
    AttachToAlts()
end
