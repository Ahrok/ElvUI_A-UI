--==========================================================================--
-- ElvUI_A-UI - Tag-Ansicht (v1.0)
-- Zeigt direkt auf den Unitframes (und sichtbaren Nameplates), welche Tags an welcher Stelle
-- eingetragen sind: Leben, Energie, Name, Stufe, Titel und eigene Texte.
--   /auitags        Ansicht ein/aus
--   /auitags test   zusaetzlich ElvUIs Testanzeige (Ziel, Fokus, Gruppe, Raid ...) einschalten
-- Klick auf eine Box oeffnet die passende Stelle in den ElvUI-Optionen.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')
local UF = E:GetModule('UnitFrames', true)
local NP = E:GetModule('NamePlates', true)

local TI = {}
AUI.TagInspector = TI

local active, testMode = false, false
local boxes, used = {}, 0
local anchors, aUsed = {}, 0          -- Ankerpunkt + Linie je Text
local mode = 'tags'                   -- 'tags' = Tag-Boxen, 'anchors' = nur Ankerpunkte mit Namen
local anchorGroups = {}               -- beim Aufbau gesammelt: [Region+Punkt] = { relTo, relPoint, owner, texts }

-- Anker eines Texts: { point, relTo, relPoint, x, y } (nil, wenn nicht lesbar)
local function IsSecret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function TextAnchor(fs)
    if not (fs and fs.GetNumPoints) then return nil end
    local ok, n = pcall(fs.GetNumPoints, fs)
    if not ok or IsSecret(n) or not n or n < 1 then return nil end
    local ok2, point, relTo, relPoint, x, y = pcall(fs.GetPoint, fs, 1)
    if not ok2 or IsSecret(point) or IsSecret(relPoint) or IsSecret(x) or IsSecret(y) then return nil end
    return point, relTo, relPoint or point, x or 0, y or 0
end

local function RegionName(r)
    if not r then return 'UIParent' end
    local n = r.GetName and r:GetName()
    if n then return n end
    local p = r.GetParent and r:GetParent()
    if p then
        for k, v in pairs(p) do if v == r and type(k) == 'string' then return ((p.GetName and p:GetName()) or '?') .. '.' .. k end end
    end
    return tostring(r.GetObjectType and r:GetObjectType() or '?')
end

-- Rahmen um die Region, an der ein Text haengt (beim Ueberfahren einer Box)
local relHighlight
local ticker

local COLORS = {
    health = { 0.2, 0.8, 0.3 }, power = { 0.2, 0.5, 1 }, name = { 1, 0.82, 0 },
    level = { 0.8, 0.6, 1 }, title = { 0.7, 0.7, 0.7 }, custom = { 0, 1, 0.82 }, info = { 1, 0.5, 0.2 },
}
local LABELS = {
    health = 'Health', power = 'Power', name = 'Name', level = 'Level', title = 'Title', custom = 'Custom Text',
}

local function Print(msg) print('|cff00ffd2A-UI:|r ' .. msg) end
-- Tag-Text lesbar machen: Farbcodes als farbiges "#RRGGBB", "|r" weg, sonstige "|" sichtbar
local function Escape(s)
    s = tostring(s or '')
    s = s:gsub('|[cC](%x%x)(%x%x%x%x%x%x)', function(_, rgb) return '\001' .. rgb .. '\002' end)
    s = s:gsub('|[rR]', '')
    s = s:gsub('|', '||')
    s = s:gsub('\001(%x+)\002', function(rgb) return '|cff' .. rgb .. '#' .. rgb:upper() .. '|r' end)
    return s
end

--==========================================================================--
-- BOXEN
--==========================================================================--
local function GetBox()
    used = used + 1
    local b = boxes[used]
    if b then return b end
    b = CreateFrame('Button', nil, E.UIParent, 'BackdropTemplate')
    b:SetFrameStrata('TOOLTIP')
    if b.SetTemplate then b:SetTemplate('Transparent') end
    b.title = b:CreateFontString(nil, 'OVERLAY')
    b.title:FontTemplate(nil, 9, 'OUTLINE')
    b.title:SetPoint('BOTTOMLEFT', b, 'TOPLEFT', 1, 1)
    b.text = b:CreateFontString(nil, 'OVERLAY')
    b.text:FontTemplate(nil, 10, 'OUTLINE')
    b.text:SetPoint('CENTER')
    b.text:SetTextColor(1, 1, 1)
    b:RegisterForClicks('AnyUp')
    b:SetScript('OnClick', function(self) TI:OpenOptions(self.info) end)
    b:SetScript('OnEnter', function(self)
        local i = self.info
        if not i then return end
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(i.frameName, 1, 1, 1)
        GameTooltip:AddDoubleLine(L['Text'], i.label, 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine('Tags', Escape(i.tags), 1, 0.82, 0, 0, 1, 0.82)
        if i.anchor then GameTooltip:AddDoubleLine(L['Settings'], i.anchor, 1, 0.82, 0, 1, 1, 1) end
        if i.anchorText then GameTooltip:AddDoubleLine(L['Anchor'], i.anchorText, 1, 0.82, 0, 1, 1, 1) end
        -- Bezugsregion markieren
        if i.relTo and i.relTo.GetCenter then
            if not relHighlight then
                relHighlight = CreateFrame('Frame', nil, E.UIParent, 'BackdropTemplate')
                relHighlight:SetFrameStrata('TOOLTIP')
                relHighlight:SetBackdrop({ edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 2 })
            end
            local c = COLORS[i.kind] or COLORS.info
            relHighlight:ClearAllPoints()
            relHighlight:SetPoint('TOPLEFT', i.relTo, 'TOPLEFT', -2, 2)
            relHighlight:SetPoint('BOTTOMRIGHT', i.relTo, 'BOTTOMRIGHT', 2, -2)
            relHighlight:SetBackdropBorderColor(c[1], c[2], c[3], 1)
            relHighlight:Show()
        end
        local shown = i.fs and i.fs:IsVisible()
        local txt = i.fs and i.fs.GetText and i.fs:GetText()
        local empty = (not (issecretvalue and issecretvalue(txt))) and (txt == nil or txt == '')
        GameTooltip:AddDoubleLine(L['Currently'], (not shown and ('|cffff5050' .. L['hidden'] .. '|r'))
            or (empty and ('|cffffd100' .. L['empty'] .. '|r')) or ('|cff40ff40' .. L['visible'] .. '|r'), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddLine(' ')
        GameTooltip:AddLine(L['Click: open these settings'], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide(); if relHighlight then relHighlight:Hide() end end)
    boxes[used] = b
    return b
end

local reported = {}
local function Report(err)
    err = tostring(err)
    if reported[err] then return end
    reported[err] = true
    Print('|cffff5050' .. err .. '|r')
end

-- Region-Name aus Sicht des Rahmens (Health, Power, InfoPanel, Frame ...)
local function FriendlyRegion(owner, relTo)
    if not relTo then return 'UIParent' end
    if owner then
        if relTo == owner then return 'Frame' end
        for k, v in pairs(owner) do
            if v == relTo and type(k) == 'string' and not k:find('^__') then return k end
        end
    end
    return RegionName(relTo)
end

local function Num(v) return (v == math.floor(v)) and tostring(v) or string.format('%.1f', v) end

-- Anker aus ElvUIs Einstellungen ableiten (wenn das Spiel die echte Position geheim haelt, z. B. bei
-- Texten mit geheimem Inhalt wie Leben/Energie in Forever). ElvUI setzt: Text:Point(pos, Region, pos, x, y)
local ATTACH = { Health = 'Health', Power = 'Power', InfoPanel = 'InfoPanel', AdditionalPower = 'AdditionalPower',
                 EclipseBar = 'EclipseBar', Portrait = 'Portrait', Castbar = 'Castbar' }
local function AnchorFromDB(info)
    local t, owner = info.db, info.owner
    if type(t) ~= 'table' or not owner then return nil end
    local pos = t.position or t.justifyH
    if type(pos) ~= 'string' then return nil end
    local att = t.attachTextTo or t.parent
    local relTo = owner
    if type(att) == 'string' and att ~= 'Frame' and att ~= 'Nameplate' then
        relTo = owner[ATTACH[att] or att] or owner
    end
    return pos, relTo, pos, tonumber(t.xOffset) or 0, tonumber(t.yOffset) or 0
end

local function CollectAnchor(fs, info)
    local point, relTo, relPoint, x, y = TextAnchor(fs)
    if not point then point, relTo, relPoint, x, y = AnchorFromDB(info) end
    if not point then return end
    local region = FriendlyRegion(info.owner, relTo)
    info.anchorText = string.format('%s  ->  %s : %s  (%s / %s)', point, region, relPoint, Num(x), Num(y))
    info.relTo = relTo
    info.regionName, info.relPoint, info.ownPoint, info.ox, info.oy = region, relPoint, point, x, y
    if mode ~= 'anchors' and mode ~= 'map' then return end
    local key = tostring(relTo) .. ':' .. relPoint
    local g = anchorGroups[key]
    if not g then
        g = { relTo = relTo, relPoint = relPoint, region = region, owner = info.owner, frameName = info.frameName, texts = {} }
        anchorGroups[key] = g
    end
    g.texts[#g.texts + 1] = info
end

local function ShowBox(fs, info, stack)
    if not (fs and fs.GetCenter and info.tags and info.tags ~= '') then return end
    info.fs = fs
    CollectAnchor(fs, info)
    if mode == 'anchors' or mode == 'map' then return end
    local b = GetBox()
    b.info = info
    local c = COLORS[info.kind] or COLORS.info
    b.text:SetText(Escape(info.tags))
    b.title:SetText(info.label)
    b.title:SetTextColor(c[1], c[2], c[3])
    b:SetBackdropBorderColor(c[1], c[2], c[3])
    -- Breite: Forever kann Masse geheim machen (Box war an einem Text mit geheimem Inhalt verankert)
    local w = b.text:GetStringWidth()
    if (issecretvalue and issecretvalue(w)) or type(w) ~= 'number' then w = #tostring(info.tags) * 6 end
    b:SetSize(math.max(30, w + 8), 14)
    b:ClearAllPoints()
    b:SetPoint('CENTER', fs, 'CENTER', 0, -(stack or 0) * 16)
    b:Show()
end

-- Ankeransicht: je benutztem Ankerpunkt ein Punkt mit Namen "Region : PUNKT" und den Texten darunter
local function AnchorMarker(i)
    local a = anchors[i]
    if a then return a end
    a = CreateFrame('Button', nil, E.UIParent)
    a:SetFrameStrata('TOOLTIP')
    a:SetSize(9, 9)
    a.edge = a:CreateTexture(nil, 'ARTWORK')
    a.edge:SetAllPoints(a)
    a.edge:SetColorTexture(0, 0, 0, 1)
    a.dot = a:CreateTexture(nil, 'OVERLAY')
    a.dot:SetPoint('TOPLEFT', 1, -1); a.dot:SetPoint('BOTTOMRIGHT', -1, 1)
    a.dot:SetColorTexture(0, 1, 0.82, 1)
    a.bg = CreateFrame('Frame', nil, a, 'BackdropTemplate')
    if a.bg.SetTemplate then a.bg:SetTemplate('Transparent') end
    a.label = a.bg:CreateFontString(nil, 'OVERLAY')
    a.label:FontTemplate(nil, 10, 'OUTLINE')
    a.label:SetPoint('TOPLEFT', a.bg, 'TOPLEFT', 4, -3)
    a.label:SetJustifyH('LEFT')
    a:RegisterForClicks('AnyUp')
    a:SetScript('OnClick', function(self) if self.group and self.group.texts[1] then TI:OpenOptions(self.group.texts[1]) end end)
    a:SetScript('OnEnter', function(self)
        local g = self.group
        if not g then return end
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(g.frameName or '?', 1, 1, 1)
        GameTooltip:AddDoubleLine(L['Anchor'], g.region .. ' : ' .. g.relPoint, 1, 0.82, 0, 0, 1, 0.82)
        GameTooltip:AddLine(' ')
        for _, t in ipairs(g.texts) do
            local c = COLORS[t.kind] or COLORS.info
            GameTooltip:AddDoubleLine(t.label, string.format('%s  %s/%s', t.ownPoint or '', Num(t.ox or 0), Num(t.oy or 0)), c[1], c[2], c[3], 0.8, 0.8, 0.8)
            GameTooltip:AddLine('   ' .. Escape(t.tags), 0.6, 0.6, 0.6)
        end
        GameTooltip:AddLine(' ')
        GameTooltip:AddLine(L['Click: open these settings'], 0.6, 0.6, 0.6)
        GameTooltip:Show()
        if g.relTo and g.relTo.GetCenter then
            if not relHighlight then
                relHighlight = CreateFrame('Frame', nil, E.UIParent, 'BackdropTemplate')
                relHighlight:SetFrameStrata('TOOLTIP')
                relHighlight:SetBackdrop({ edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 2 })
            end
            relHighlight:ClearAllPoints()
            relHighlight:SetPoint('TOPLEFT', g.relTo, 'TOPLEFT', -2, 2)
            relHighlight:SetPoint('BOTTOMRIGHT', g.relTo, 'BOTTOMRIGHT', 2, -2)
            relHighlight:SetBackdropBorderColor(0, 1, 0.82, 1)
            relHighlight:Show()
        end
    end)
    a:SetScript('OnLeave', function() GameTooltip:Hide(); if relHighlight then relHighlight:Hide() end end)
    anchors[i] = a
    return a
end

local function RenderAnchors()
    for _, g in pairs(anchorGroups) do
        aUsed = aUsed + 1
        local a = AnchorMarker(aUsed)
        a.group = g
        a:ClearAllPoints()
        a:SetPoint('CENTER', g.relTo or E.UIParent, g.relPoint, 0, 0)
        local names = {}
        for _, t in ipairs(g.texts) do
            local c = COLORS[t.kind] or COLORS.info
            names[#names + 1] = string.format('|cff%02x%02x%02x%s|r', c[1] * 255, c[2] * 255, c[3] * 255, t.label)
        end
        a.label:SetText('|cffffffff' .. g.region .. ' : ' .. g.relPoint .. '|r\n' .. table.concat(names, '\n'))
        local w = a.label:GetStringWidth()
        local h = a.label:GetStringHeight()
        if (issecretvalue and (issecretvalue(w) or issecretvalue(h))) or type(w) ~= 'number' then w, h = 120, 12 * (#names + 1) end
        a.bg:SetSize(w + 8, h + 6)
        -- Beschriftung vom Rand weg nach innen bzw. aussen legen, damit sie lesbar bleibt
        a.bg:ClearAllPoints()
        local p = g.relPoint
        if p:find('LEFT') then a.bg:SetPoint('LEFT', a, 'RIGHT', 3, 0)
        elseif p:find('RIGHT') then a.bg:SetPoint('RIGHT', a, 'LEFT', -3, 0)
        elseif p:find('TOP') then a.bg:SetPoint('BOTTOM', a, 'TOP', 0, 3)
        else a.bg:SetPoint('TOP', a, 'BOTTOM', 0, -3) end
        a:Show()
    end
end

--==========================================================================--
-- UNITFRAMES: Texte aus ElvUIs Profil (frame.db) den Schriftzeilen zuordnen
--==========================================================================--
local function FrameTitle(frame)
    local n = frame.unitframeType or frame.unit or (frame.GetName and frame:GetName()) or '?'
    return tostring(n)
end

local function Anchor(t)
    if type(t) ~= 'table' then return nil end
    local pos = t.position or t.justifyH or ''
    -- Versatz kann eine Kommazahl sein (%d wuerde dann einen Fehler werfen)
    local function num(v) v = tonumber(v) or 0; return (v == math.floor(v)) and tostring(v) or string.format('%.1f', v) end
    local att = t.attachTextTo and (' @' .. tostring(t.attachTextTo)) or ''
    return string.format('%s %s/%s%s', tostring(pos), num(t.xOffset), num(t.yOffset), att)
end

local function ScanUnitFrame(frame)
    local db = frame.db
    if type(db) ~= 'table' or not frame:IsVisible() then return end
    local title = FrameTitle(frame)
    TI.owners[frame] = title
    local unitKey = frame.unitframeType or frame.unit
    local function add(fs, t, kind, label, key)
        if fs and type(t) == 'table' and type(t.text_format) == 'string' and t.text_format ~= '' then
            local ok, err = pcall(ShowBox, fs, { frameName = title, kind = kind, label = label, tags = t.text_format,
                anchor = Anchor(t), unit = unitKey, element = key, owner = frame, db = t }, 0)
            if not ok then Report(err) end
        end
    end
    add(frame.Health and frame.Health.value, db.health, 'health', L[LABELS.health], 'health')
    add(frame.Power and frame.Power.value, db.power, 'power', L[LABELS.power], 'power')
    add(frame.Name, db.name, 'name', L[LABELS.name], 'name')
    if type(db.customTexts) == 'table' and type(frame.customTexts) == 'table' then
        local i = 0
        for key, t in pairs(db.customTexts) do
            local fs = frame.customTexts[key]
            if fs and type(t) == 'table' and t.enable ~= false and type(t.text_format) == 'string' and t.text_format ~= '' then
                i = i + 1
                local ok, err = pcall(ShowBox, fs, { frameName = title, kind = 'custom', label = L[LABELS.custom] .. ': ' .. tostring(key),
                    tags = t.text_format, anchor = Anchor(t), unit = unitKey, element = 'customText', customKey = key, owner = frame, db = t }, 0)
                if not ok then Report(err) end
            end
        end
    end
end

--==========================================================================--
-- NAMEPLATES (nur sichtbare)
--==========================================================================--
local function ScanNameplate(frame)
    if not (NP and NP.db and NP.db.units and frame.frameType and frame:IsVisible()) then return end
    local db = NP.db.units[frame.frameType]
    if type(db) ~= 'table' then return end
    local title = L['Nameplate'] .. ': ' .. tostring(frame.frameType)
    TI.owners[frame] = title
    local function add(fs, fmt, kind, label, t)
        if fs and type(fmt) == 'string' and fmt ~= '' then
            local ok, err = pcall(ShowBox, fs, { frameName = title, kind = kind, label = label, tags = fmt, anchor = Anchor(t),
                nameplate = frame.frameType, owner = frame, db = t }, 0)
            if not ok then Report(err) end
        end
    end
    add(frame.Health and frame.Health.Text, db.health and db.health.text and db.health.text.format, 'health', L[LABELS.health], db.health and db.health.text)
    add(frame.Power and frame.Power.Text, db.power and db.power.text and db.power.text.format, 'power', L[LABELS.power], db.power and db.power.text)
    add(frame.Name, db.name and db.name.format, 'name', L[LABELS.name], db.name)
    add(frame.Level, db.level and db.level.format, 'level', L[LABELS.level], db.level)
    add(frame.Title, db.title and db.title.format, 'title', L[LABELS.title], db.title)
end

--==========================================================================--
-- ANSICHT AUFBAUEN
--==========================================================================--
local function AllObjects()
    local oUF = E.oUF or _G.ElvUF
    return (oUF and oUF.objects) or {}
end

function TI:Rebuild()
    for i = 1, used do boxes[i]:Hide() end
    used = 0
    for i = 1, aUsed do anchors[i]:Hide() end
    aUsed = 0
    wipe(anchorGroups)
    TI.owners = TI.owners or {}
    wipe(TI.owners)
    for i = 1, (TI.mUsed or 0) do TI.mapDots[i]:Hide() end
    TI.mUsed = 0
    if relHighlight and not active then relHighlight:Hide() end
    if not active then return end
    for _, frame in ipairs(AllObjects()) do
        local ok, err = true, nil
        if frame.frameType and NP then ok, err = pcall(ScanNameplate, frame)
        elseif frame.db then ok, err = pcall(ScanUnitFrame, frame) end
        if not ok then Report(err) end
    end
    if mode == 'anchors' then RenderAnchors() end
    if mode == 'map' then TI:RenderMap() end
end

--==========================================================================--
-- BELEGUNGS-KARTE: alle 9 Ankerpunkte jeder Region (Rahmen, Leben, Energie, Info-Leiste ...).
-- Grau = frei, tuerkis mit Zahl = dort haengen Texte. Ueberfahren zeigt die Texte mit ihren Tags.
--==========================================================================--
local POINTS = { 'TOPLEFT', 'TOP', 'TOPRIGHT', 'LEFT', 'CENTER', 'RIGHT', 'BOTTOMLEFT', 'BOTTOM', 'BOTTOMRIGHT' }
local MAP_REGIONS = { 'Frame', 'Health', 'Power', 'InfoPanel', 'AdditionalPower', 'ClassBar', 'Castbar' }
TI.mapDots = {}

local function MapDot(i)
    local d = TI.mapDots[i]
    if d then return d end
    d = CreateFrame('Button', nil, E.UIParent)
    d:SetFrameStrata('TOOLTIP')
    d.edge = d:CreateTexture(nil, 'ARTWORK')
    d.edge:SetAllPoints(d)
    d.edge:SetColorTexture(0, 0, 0, 1)
    d.dot = d:CreateTexture(nil, 'OVERLAY')
    d.dot:SetPoint('TOPLEFT', 1, -1); d.dot:SetPoint('BOTTOMRIGHT', -1, 1)
    d.count = d:CreateFontString(nil, 'OVERLAY')
    d.count:FontTemplate(nil, 10, 'OUTLINE')
    d.count:SetPoint('BOTTOMLEFT', d, 'TOPRIGHT', -2, -3)
    d:RegisterForClicks('AnyUp')
    d:SetScript('OnClick', function(self)
        local g = (self.clickTarget and self.clickTarget.group) or self.group
        if g and g.texts[1] then TI:OpenOptions(g.texts[1]) end
    end)
    d:SetScript('OnEnter', function(self)
        -- alle Punkte unter dem Mauszeiger (dicht beieinander, z. B. Frame : LEFT und Health : LEFT)
        local hits = {}
        for k = 1, TI.mUsed or 0 do
            local o = TI.mapDots[k]
            -- nur Punkte desselben Rahmens; Namensplaketten sind "eingeschraenkt" und lassen sich nicht
            -- vermessen - daher abgesichert pruefen
            if o == self then
                hits[#hits + 1] = o
            elseif o:IsShown() and o.owner == self.owner and not self.restricted then
                local ok, over = pcall(o.IsMouseOver, o, 4, -4, -4, 4)
                if ok and over == true then hits[#hits + 1] = o end
            end
        end
        table.sort(hits, function(a, b)
            if (a.group ~= nil) ~= (b.group ~= nil) then return a.group ~= nil end
            return (a.regionName or '') < (b.regionName or '')
        end)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(self.frameName or '?', 1, 1, 1)
        local highlight
        for n, o in ipairs(hits) do
            if n > 1 then GameTooltip:AddLine(' ') end
            GameTooltip:AddDoubleLine(L['Anchor'], o.regionName .. ' : ' .. o.point, 1, 0.82, 0, 0, 1, 0.82)
            local g = o.group
            if g then
                highlight = highlight or o
                for _, t in ipairs(g.texts) do
                    local c = COLORS[t.kind] or COLORS.info
                    GameTooltip:AddDoubleLine(t.label, string.format('%s  %s/%s', t.ownPoint or '', Num(t.ox or 0), Num(t.oy or 0)), c[1], c[2], c[3], 0.8, 0.8, 0.8)
                    GameTooltip:AddLine('   ' .. Escape(t.tags), 1, 1, 1, true)
                end
            else
                GameTooltip:AddLine(L['free'], 0.6, 0.6, 0.6)
            end
        end
        if highlight then
            GameTooltip:AddLine(' ')
            GameTooltip:AddLine(L['Click: open these settings'], 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
        self.clickTarget = highlight
        local r = (highlight or self).region
        if r and r.GetCenter then
            if not relHighlight then
                relHighlight = CreateFrame('Frame', nil, E.UIParent, 'BackdropTemplate')
                relHighlight:SetFrameStrata('TOOLTIP')
                relHighlight:SetBackdrop({ edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 2 })
            end
            relHighlight:ClearAllPoints()
            relHighlight:SetPoint('TOPLEFT', r, 'TOPLEFT', -2, 2)
            relHighlight:SetPoint('BOTTOMRIGHT', r, 'BOTTOMRIGHT', 2, -2)
            relHighlight:SetBackdropBorderColor(0, 1, 0.82, 1)
            relHighlight:Show()
        end
    end)
    d:SetScript('OnLeave', function() GameTooltip:Hide(); if relHighlight then relHighlight:Hide() end end)
    TI.mapDots[i] = d
    return d
end

local function PlaceDot(region, regionName, point, owner)
    local key = tostring(region) .. ':' .. point
    local g = anchorGroups[key]
    TI.mUsed = TI.mUsed + 1
    local d = MapDot(TI.mUsed)
    d.group, d.region, d.regionName, d.point, d.frameName = g, region, regionName, point, TI.owners[owner]
    d.owner = owner
    d.restricted = owner and owner.frameType ~= nil     -- Namensplakette
    d:ClearAllPoints()
    d:SetPoint('CENTER', region, point, 0, 0)
    if g then
        d:SetSize(13, 13)
        d:SetFrameLevel(30)                       -- belegte Punkte liegen ueber freien
        d:SetHitRectInsets(-4, -4, -4, -4)        -- und lassen sich leichter treffen
        d.dot:SetColorTexture(0, 1, 0.82, 1)
        d.count:SetText(#g.texts > 1 and ('|cffffffff' .. #g.texts .. '|r') or '')
        d:SetAlpha(1)
        g.placed = true
    else
        d:SetSize(7, 7)
        d:SetFrameLevel(10)
        d:SetHitRectInsets(-2, -2, -2, -2)
        d.dot:SetColorTexture(0.6, 0.6, 0.6, 1)
        d.count:SetText('')
        d:SetAlpha(0.6)
    end
    d:Show()
end

function TI:RenderMap()
    for owner in pairs(self.owners) do
        for _, rn in ipairs(MAP_REGIONS) do
            local region = (rn == 'Frame') and owner or owner[rn]
            if type(region) == 'table' and region.IsVisible and region:IsVisible() and region.GetCenter then
                for _, pt in ipairs(POINTS) do PlaceDot(region, rn, pt, owner) end
            end
        end
    end
    -- belegte Punkte an anderen Regionen (nicht in der Liste) trotzdem zeigen
    for _, g in pairs(anchorGroups) do
        if not g.placed and g.relTo and g.relTo.GetCenter then PlaceDot(g.relTo, g.region, g.relPoint, g.owner) end
    end
end

-- ElvUIs Testanzeige (wie "Einheitenfenster anzeigen" in den Optionen)
local SINGLES = { 'target', 'targettarget', 'targettargettarget', 'focus', 'focustarget', 'pet', 'pettarget' }
local GROUPS = { party = 5, raid1 = 40, raid2 = 40, raid3 = 40, raidpet = 40, tank = 2, assist = 2, boss = 5, arena = 5 }

local function SetTestMode(on)
    if not UF or InCombatLockdown() then return end
    for _, u in ipairs(SINGLES) do
        local f = UF[u]
        if f then
            if on and UF.ForceShow then pcall(UF.ForceShow, UF, f)
            elseif not on and UF.UnforceShow then pcall(UF.UnforceShow, UF, f) end
        end
    end
    for g, n in pairs(GROUPS) do
        if UF.ToggleForceShowGroupFrames and (g == 'boss' or g == 'arena') then
            if UF[g .. '1'] or UF[g] then pcall(UF.ToggleForceShowGroupFrames, UF, g, n) end
        elseif UF.headers and UF.headers[g] and UF.HeaderConfig then
            pcall(UF.HeaderConfig, UF, UF.headers[g], on)
        end
    end
end

function TI:Toggle(withTest)
    if active then
        active = false
        if testMode then SetTestMode(false); testMode = false end
        if ticker then ticker:Cancel(); ticker = nil end
        self:Rebuild()
        Print(L['Tag view off.'])
        return
    end
    active = true
    if withTest then
        if InCombatLockdown() then Print(L['Test display is not possible in combat.'])
        else SetTestMode(true); testMode = true end
    end
    C_Timer.After(0.3, function() TI:Rebuild() end)
    -- neue oder geaenderte Rahmen (Gruppe, Nameplates) laufend mitnehmen
    ticker = C_Timer.NewTicker(1, function() if active then TI:Rebuild() end end)
    Print((mode == 'anchors' and L['Anchor view on.']) or (mode == 'map' and L['Anchor map on.']) or L['Tag view on. Click a box to open its settings, /auitags again to close.'])
end

function TI:IsActive() return active end

-- Klick: passende Stelle in den ElvUI-Optionen oeffnen
local GROUP_UNITS = { party = true, raid1 = true, raid2 = true, raid3 = true, raidpet = true, tank = true, assist = true, boss = true, arena = true }
function TI:OpenOptions(info)
    if not info then return end
    if E.ToggleOptions and not (E.Libs.AceConfigDialog and E.Libs.AceConfigDialog.OpenFrames and E.Libs.AceConfigDialog.OpenFrames.ElvUI) then
        E:ToggleOptions()
    end
    C_Timer.After(0.2, function()
        local ACD = E.Libs and E.Libs.AceConfigDialog
        if not ACD then return end
        local paths = {}
        if info.nameplate then
            paths[#paths + 1] = { 'nameplates', 'units', info.nameplate }
            paths[#paths + 1] = { 'nameplates' }
        elseif info.unit then
            local cat = GROUP_UNITS[info.unit] and 'groupUnits' or 'individualUnits'
            local el = info.element == 'customText' and 'customText' or info.element
            paths[#paths + 1] = { 'unitframe', cat, info.unit, el }
            paths[#paths + 1] = { 'unitframe', cat, info.unit }
            paths[#paths + 1] = { 'unitframe', info.unit, el }
            paths[#paths + 1] = { 'unitframe' }
        end
        for _, p in ipairs(paths) do
            if pcall(ACD.SelectGroup, ACD, 'ElvUI', unpack(p)) then break end
        end
    end)
end

SLASH_AUITAGVIEW1 = '/auitags'
SlashCmdList.AUITAGVIEW = function(msg)
    msg = (msg or ''):lower()
    local wantMode = (msg:find('anker') or msg:find('anchor')) and 'anchors'
        or ((msg:find('karte') or msg:find('map') or msg:find('beleg')) and 'map') or 'tags'
    -- schon aktiv in einer anderen Ansicht: nur umschalten
    if active and mode ~= wantMode then
        mode = wantMode
        Print((mode == 'anchors' and L['Anchor view on.']) or (mode == 'map' and L['Anchor map on.']) or L['Tag view on. Click a box to open its settings, /auitags again to close.'])
        TI:Rebuild()
        return
    end
    mode = wantMode
    TI:Toggle(msg:find('test') ~= nil)
end

function TI:ToggleAnchors() SlashCmdList.AUITAGVIEW('anker') end
function TI:ToggleTags() SlashCmdList.AUITAGVIEW('') end
function TI:ToggleMap() SlashCmdList.AUITAGVIEW('karte') end

-- Kampfbeginn: Testanzeige sauber beenden (geschuetzte Rahmen)
do
    local f = CreateFrame('Frame')
    f:RegisterEvent('PLAYER_REGEN_DISABLED')
    f:SetScript('OnEvent', function()
        if active and testMode then SetTestMode(false); testMode = false end
    end)
end

--==========================================================================--
-- OPTIONEN: Knoepfe in A-UI -> Tags
--==========================================================================--
local function InsertOptions()
    local tags = E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args and E.Options.args.AUI.args.tags
    if not (tags and tags.args) then return end
    tags.args.inspector = {
        order = 2.5, type = 'group', guiInline = true, name = L['Tag view'],
        args = {
            desc = { order = 1, type = 'description', width = 'full', name = L['TAGVIEW_INFO'] },
            toggle = { order = 2, type = 'execute', name = L['Show / hide tag view'], func = function() TI:ToggleTags() end },
            test = { order = 3, type = 'execute', name = L['With test display'], func = function() TI:Toggle(true) end },
            anchors = { order = 4, type = 'execute', name = L['Anchors only'], func = function() TI:ToggleAnchors() end },
            map = { order = 5, type = 'execute', name = L['Anchor map'], func = function() TI:ToggleMap() end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiTagViewHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiTagViewHooked = true
    end
end
