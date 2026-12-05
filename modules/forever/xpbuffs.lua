--==========================================================================--
-- ElvUI_A-UI - EP-Buff-Erinnerung (v1.0, Forever, alle Klassen)
-- Forever-Mechaniken waehrend der Levelphase (Stufe 1-59):
--   * "Satt" aus gekochtem Essen: +5 % EP aus Kills (15 Min.)
--   * Gemuetlicher Schlafsack ("Gut ausgeruht"): +1 % EP je Stapel, max. 3 Stapel (2 Std.)
-- Eine kleine Leiste zeigt fehlende/auslaufende Buffs; Klick auf den Schlafsack benutzt ihn.
-- Ab Stufe 60 (Hoechststufe) ist die Erinnerung aus.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local SLEEP_BUFF = 429959          -- Gut ausgeruht (Schlafsack)
local SLEEP_ITEM = 211527          -- Gemuetlicher Schlafsack
local WELLFED_SPELLS = { 19705, 19706, 19708, 19709, 19710, 19711, 24799, 25694 }   -- "Satt"-Varianten (Name)
local ICON_FOOD = 133943
local ICON_SLEEP = 133662

P.AUI = P.AUI or {}
P.AUI.xpbuffs = { enable = true, size = 32, onlyMissing = true, hideResting = true, warn = 60, chat = true, sleepFull = true,
                  glow = true, glowWarn = true, glowStyle = 'pixel', glowColor = { r = 0, g = 1, b = 0.82 } }

local function DB()
    E.db.AUI = E.db.AUI or {}
    E.db.AUI.xpbuffs = E.db.AUI.xpbuffs or {}
    local db = E.db.AUI.xpbuffs
    for k, v in pairs(P.AUI.xpbuffs) do if db[k] == nil then db[k] = v end end
    return db
end

local function Sec(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Print(msg) print('|cff00ffd2A-UI:|r ' .. msg) end

local function SpellName(id)
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and (GetSpellInfo(id)))
end

local function ItemCount(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return 0 end
    local ok, n = pcall(f, id)
    return (ok and tonumber(n)) or 0
end

local function MaxLevel() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end
local function Leveling() return (UnitLevel('player') or 1) < MaxLevel() end

-- Name von "Satt" in der Sprache des Clients
local wellFedNames
local function WellFedNames()
    if wellFedNames then return wellFedNames end
    wellFedNames = {}
    for _, id in ipairs(WELLFED_SPELLS) do
        local n = SpellName(id)
        if n then wellFedNames[n] = true end
    end
    wellFedNames[L['Well Fed']] = true
    return wellFedNames
end

--==========================================================================--
-- BUFFS LESEN (im Kampf geheim: dann letzter bekannter Stand mit herunterzaehlender Zeit)
--==========================================================================--
local state = { food = { expires = nil }, sleep = { expires = nil, stacks = 0 } }

local function ReadBuffs()
    local food, sleep, sleepStacks, blocked = nil, nil, 0, false
    local names = WellFedNames()
    for i = 1, 40 do
        local name, expires, sid, count
        if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetBuffDataByIndex, 'player', i)
            if not ok then blocked = true break end
            if not a then break end
            name, expires, sid, count = a.name, a.expirationTime, a.spellId, a.applications
        elseif UnitBuff then
            local ok, n, _, c, _, _, ex, _, _, _, id = pcall(UnitBuff, 'player', i)
            if not ok then blocked = true break end
            if not n then break end
            name, expires, sid, count = n, ex, id, c
        else
            break
        end
        if Sec(name) or Sec(expires) or Sec(sid) then blocked = true break end
        if sid == SLEEP_BUFF then
            sleep = expires
            sleepStacks = (not Sec(count) and count) or 1
            if sleepStacks == 0 then sleepStacks = 1 end
        elseif name and names[name] then
            food = expires
        end
    end
    if blocked then return false end
    state.food.expires = (food and food > 0) and food or nil
    state.sleep.expires = (sleep and sleep > 0) and sleep or nil
    state.sleep.stacks = sleep and sleepStacks or 0
    return true
end

--==========================================================================--
-- LEISTE
--==========================================================================--
local bar, btnFood, btnSleep
local warned = {}

local function FormatLeft(s)
    if not s then return '' end
    if s >= 3600 then return string.format('%dh', math.floor(s / 3600)) end
    if s >= 60 then return string.format('%dm', math.floor(s / 60)) end
    return string.format('%ds', math.max(0, math.floor(s)))
end

local function MakeButton(name, icon, secure)
    local b = CreateFrame('Button', name, bar, secure and 'SecureActionButtonTemplate, BackdropTemplate' or 'BackdropTemplate')
    if b.SetTemplate then b:SetTemplate('Default') end
    b.icon = b:CreateTexture(nil, 'ARTWORK')
    b.icon:SetPoint('TOPLEFT', 1, -1); b.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:SetTexture(icon)
    b.timer = b:CreateFontString(nil, 'OVERLAY')
    b.timer:FontTemplate(nil, 12, 'OUTLINE')
    b.timer:SetPoint('TOP', b, 'BOTTOM', 0, -2)
    b.count = b:CreateFontString(nil, 'OVERLAY')
    b.count:FontTemplate(nil, 12, 'OUTLINE')
    b.count:SetPoint('BOTTOMRIGHT', -1, 2)
    if secure then
        b:RegisterForClicks('AnyUp', 'AnyDown')
        b:SetAttribute('type', 'item')
        b:SetAttribute('item', 'item:' .. SLEEP_ITEM)
    end
    return b
end

local function Tooltip(b, title, line, extra)
    b:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine(title(), 1, 1, 1)
        GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true)
        local e = extra and extra()
        if e then GameTooltip:AddLine(e, 0, 1, 0.82, true) end
        GameTooltip:Show()
    end)
    b:SetScript('OnLeave', function() GameTooltip:Hide() end)
end

local function CreateBarFrame()
    if bar then return end
    bar = CreateFrame('Frame', 'AUI_XPBuffBar', E.UIParent)
    bar:SetPoint('CENTER', E.UIParent, 'CENTER', 0, -140)
    bar:SetSize(80, 50)
    btnFood = MakeButton('AUI_XPBuffFood', ICON_FOOD, false)
    btnSleep = MakeButton('AUI_XPBuffSleep', ICON_SLEEP, true)
    Tooltip(btnFood, function() return L['Well Fed'] end, L['Cooked food: +5% experience from kills (15 min).'])
    Tooltip(btnSleep, function() return SpellName(SLEEP_BUFF) or L['Well Rested'] end,
        L['Cozy Sleeping Bag: +1% experience per stack, up to 3 stacks (2 hours). Rest 3 minutes for all stacks.'],
        function()
            local n = ItemCount(SLEEP_ITEM)
            if n and n > 0 then return L['Click: use the sleeping bag'] end
        end)
    if E.CreateMover then E:CreateMover(bar, 'AUI_XPBuffBarMover', 'A-UI ' .. L['XP buffs'], nil, nil, nil, 'ALL,SOLO', nil, 'AUI,xpbuffs') end
end

local function Layout()
    local db = DB()
    local s = db.size or 32
    if InCombatLockdown() then return end
    btnFood:SetSize(s, s)
    btnSleep:SetSize(s, s)
    btnFood:ClearAllPoints(); btnFood:SetPoint('TOPLEFT', bar, 'TOPLEFT', 0, 0)
    btnSleep:ClearAllPoints(); btnSleep:SetPoint('LEFT', btnFood, 'RIGHT', 6, 0)
    bar:SetSize(s * 2 + 6, s + 16)
end

local function Paint(b, left, full, warn)
    -- Zustand: fehlt (rot, grau), laeuft bald ab / nicht voll (gelb), aktiv (gruen)
    if not left then
        b.icon:SetDesaturated(true); b.icon:SetAlpha(0.7)
        b:SetBackdropBorderColor(1, 0.2, 0.2)
        b.timer:SetText('')
        return 'missing'
    end
    b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
    if left <= warn or not full then
        b:SetBackdropBorderColor(1, 0.82, 0)
        b.timer:SetText('|cffffd100' .. FormatLeft(left) .. '|r')
        return 'warn'
    end
    b:SetBackdropBorderColor(0.2, 0.9, 0.3)
    b.timer:SetText(FormatLeft(left))
    return 'ok'
end

-- Hervorhebung (LibCustomGlow): fehlend/auslaufend leuchtet der Knopf
local LCG = (E.Libs and E.Libs.CustomGlow) or (LibStub and LibStub('LibCustomGlow-1.0', true))
local function StopGlow(b)
    if not b.auiGlow then return end
    if LCG then
        if b.auiGlow == 'pixel' and LCG.PixelGlow_Stop then LCG.PixelGlow_Stop(b, 'AUIXP') end
        if b.auiGlow == 'autocast' and LCG.AutoCastGlow_Stop then LCG.AutoCastGlow_Stop(b, 'AUIXP') end
        if b.auiGlow == 'button' and LCG.ButtonGlow_Stop then LCG.ButtonGlow_Stop(b) end
    elseif ActionButton_HideOverlayGlow then ActionButton_HideOverlayGlow(b) end
    b.auiGlow = nil
end
local function SetGlow(b, on, missing)
    local db = DB()
    local style = db.glowStyle or 'pixel'
    if not on then StopGlow(b) return end
    local c = db.glowColor or { r = 0, g = 1, b = 0.82 }
    -- fehlend in der eingestellten Farbe, auslaufend in Gelb
    local col = missing and { c.r, c.g, c.b, 1 } or { 1, 0.82, 0, 1 }
    local size = db.size or 32
    local sig = style .. (missing and 'm' or 'w') .. size
    if b.auiGlowSig == sig and b.auiGlow then return end
    StopGlow(b)
    b.auiGlowSig = sig
    if LCG then
        -- Linienstaerke, Laenge und Abstand wachsen mit der Knopfgroesse
        local k = size / 32
        if style == 'pixel' and LCG.PixelGlow_Start then
            LCG.PixelGlow_Start(b, col, 8, 0.25, math.floor(size * 0.3), math.max(2, math.floor(2 * k + 0.5)),
                math.floor(k), math.floor(k), false, 'AUIXP')
        elseif style == 'autocast' and LCG.AutoCastGlow_Start then
            LCG.AutoCastGlow_Start(b, col, 6, 0.25, k, math.floor(k), math.floor(k), 'AUIXP')
        elseif LCG.ButtonGlow_Start then LCG.ButtonGlow_Start(b, col); style = 'button' end
    elseif ActionButton_ShowOverlayGlow then
        ActionButton_ShowOverlayGlow(b); style = 'button'
    end
    b.auiGlow = style
end

local function Notify(key, msg)
    if not DB().chat or warned[key] then return end
    warned[key] = true
    Print('|cffffd100' .. msg .. '|r')
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
end

local function Update()
    local db = DB()
    if not bar then return end
    if not db.enable or not Leveling() then
        if not InCombatLockdown() then bar:Hide() end
        return
    end
    if not InCombatLockdown() then ReadBuffs() end
    local now = GetTime()
    local fLeft = state.food.expires and (state.food.expires - now) or nil
    local sLeft = state.sleep.expires and (state.sleep.expires - now) or nil
    if fLeft and fLeft <= 0 then fLeft, state.food.expires = nil, nil end
    if sLeft and sLeft <= 0 then sLeft, state.sleep.expires, state.sleep.stacks = nil, nil, 0 end

    local warn = db.warn or 60
    local fs = Paint(btnFood, fLeft, true, warn)
    local stacks = state.sleep.stacks or 0
    local ss = Paint(btnSleep, sLeft, (not db.sleepFull) or stacks >= 3, warn)
    btnSleep.count:SetText((sLeft and stacks > 0) and tostring(stacks) or '')
    -- Hervorhebung
    local function glow(b, st)
        local want = (st == 'missing' and db.glow) or (st == 'warn' and db.glowWarn)
        SetGlow(b, want and b:IsVisible(), st == 'missing')
    end
    glow(btnFood, fs)
    glow(btnSleep, ss)

    -- Chat-Hinweis nur beim Uebergang "aktiv -> abgelaufen" (nicht schon beim Einloggen ohne Buff)
    if fs == 'missing' then
        if state.food.had then Notify('food', L['Well Fed (+5% XP) has run out.']) end
        state.food.had = nil
    else
        state.food.had = true; warned.food = nil
    end
    if ss == 'missing' then
        if state.sleep.had and ItemCount(SLEEP_ITEM) > 0 then Notify('sleep', L['Sleeping bag bonus (+3% XP) has run out.']) end
        state.sleep.had = nil
    else
        state.sleep.had = true; warned.sleep = nil
    end

    -- Sichtbarkeit
    local hide = false
    if db.onlyMissing and fs == 'ok' and ss == 'ok' then hide = true end
    if db.hideResting and IsResting and IsResting() then hide = true end
    if not InCombatLockdown() then
        btnSleep:SetShown(ItemCount(SLEEP_ITEM) > 0 or sLeft ~= nil)
        bar:SetShown(not hide)
    end
end

local function Init()
    CreateBarFrame()
    Layout()
    Update()
    C_Timer.NewTicker(1, Update)
end

local ev = CreateFrame('Frame')
for _, e in ipairs({ 'PLAYER_LOGIN', 'UNIT_AURA', 'PLAYER_LEVEL_UP', 'PLAYER_REGEN_ENABLED', 'PLAYER_UPDATE_RESTING', 'BAG_UPDATE_DELAYED' }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript('OnEvent', function(_, event, unit)
    if event == 'PLAYER_LOGIN' then C_Timer.After(2, Init) return end
    if event == 'UNIT_AURA' and unit ~= 'player' then return end
    if event == 'PLAYER_REGEN_ENABLED' and bar then Layout() end
    if bar then Update() end
end)

--==========================================================================--
-- OPTIONEN: /ec -> A-UI -> EP-Buffs
--==========================================================================--
local function InsertOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not (root and root.args) then return end
    root.args.xpbuffs = {
        order = 61, type = 'group', name = L['XP buffs'],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; if bar then Layout(); Update() end end,
        args = {
            info = { order = 1, type = 'description', width = 'full', name = L['XPBUFFS_INFO'] .. '\n' },
            enable = { order = 2, type = 'toggle', name = L['Enable'] },
            onlyMissing = { order = 3, type = 'toggle', name = L['Only show when something is missing'], width = 'double' },
            hideResting = { order = 4, type = 'toggle', name = L['Hide in cities and inns'], width = 'double' },
            sleepFull = { order = 5, type = 'toggle', name = L['Warn if the sleeping bag has fewer than 3 stacks'], width = 'full' },
            chat = { order = 6, type = 'toggle', name = L['Chat message and sound when a buff runs out'], width = 'full' },
            warn = { order = 7, type = 'range', name = L['Warn before expiry (seconds)'], min = 0, max = 300, step = 10 },
            size = { order = 8, type = 'range', name = L['Button size'], min = 20, max = 60, step = 1 },
            glowHead = { order = 10, type = 'header', name = L['Highlighting'] },
            glow = { order = 11, type = 'toggle', name = L['Glow when missing'] },
            glowWarn = { order = 12, type = 'toggle', name = L['Glow when expiring (yellow)'] },
            glowStyle = { order = 13, type = 'select', name = L['Glow style'],
                values = { pixel = L['Pixel'], autocast = L['Sparkles'], button = L['Action button'] },
                set = function(_, v)
                    DB().glowStyle = v
                    if btnFood then StopGlow(btnFood); StopGlow(btnSleep); btnFood.auiGlowSig = nil; btnSleep.auiGlowSig = nil; Update() end
                end },
            glowColor = { order = 14, type = 'color', name = L['Glow color (missing)'],
                get = function() local c = DB().glowColor; return c.r, c.g, c.b end,
                set = function(_, r, g, b)
                    DB().glowColor = { r = r, g = g, b = b }
                    if btnFood then StopGlow(btnFood); StopGlow(btnSleep); btnFood.auiGlowSig = nil; btnSleep.auiGlowSig = nil; Update() end
                end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiXPBuffsHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertOptions()
        end
        AUI.auiXPBuffsHooked = true
    end
end
