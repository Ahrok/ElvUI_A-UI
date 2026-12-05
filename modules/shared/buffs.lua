-- =====================================================================
-- ElvUI_A-UI - Buff-Tracker (v1.15 - Magierruestung)
-- Klassen-Buffs der EIGENEN Klasse verfolgen, schnell nachzaubern und vorab zuteilen.
--   * Paladin: Segen pro Klasse, kompatibel mit PallyPower (Addon-Kanal "PLPWR")
--   * Priester, Magier, Druide: Buffs pro Klasse an-/abwaehlen
--   * Leiste mit einem Knopf pro Klasse (Links: Gruppen-/grosse Version, Rechts: einfache Version)
--   * Zuteilungsfenster (Microbar-Knopf "Buffs", /auibuffs)
-- Andere Klassen haben keine Gruppen-Buffs: dort bleibt das Modul still.
-- =====================================================================
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local _, PLAYER_CLASS = UnitClass("player")
local PREFIX = "PLPWR"

-- Klassen-Reihenfolge wie bei PallyPower (Index = Klassen-ID im PLPWR-Protokoll)
local CLASS_ORDER = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
local CLASS_ID = {}
for i, c in ipairs(CLASS_ORDER) do CLASS_ID[c] = i end

-- ---------------------------------------------------------------------
-- Buff-Definitionen (Classic-Zauber-IDs; Namen kommen lokalisiert vom Client)
-- key: Paladin = Segen-Index wie PallyPower (1 Weisheit .. 6 Refugium)
-- ---------------------------------------------------------------------
local BUFFS = {
    PALADIN = {
        { key = 1, normal = 19742, group = 25894 },   -- Weisheit
        { key = 2, normal = 19740, group = 25782 },   -- Macht
        { key = 3, normal = 20217, group = 25898 },   -- Koenige
        { key = 4, normal = 1038,  group = 25895 },   -- Rettung
        { key = 5, normal = 19977, group = 25890 },   -- Licht
        { key = 6, normal = 20911, group = 25899 },   -- Refugium
    },
    PRIEST = {
        { key = "fort",   normal = 1243,  group = 21562 },  -- Seelenstaerke
        { key = "spirit", normal = 14752, group = 27681 },  -- Goettlicher Willen
        { key = "shadow", normal = 976,   group = 27683 },  -- Schattenschutz
        { key = "fearward", normal = 6346 },                -- Furchtzauberschutz (in Forever fuer alle Priester)
    },
    MAGE = {
        { key = "int", normal = 1459, group = 23028 },      -- Arkane Intelligenz / Brillanz
    },
    DRUID = {
        { key = "motw",   normal = 1126, group = 21849 },   -- Mal / Gabe der Wildnis
        { key = "thorns", normal = 467 },                   -- Dornen
    },
}
local MY_BUFFS = BUFFS[PLAYER_CLASS]

-- Paladin-Auren (Reihenfolge wie PallyPower-Auren) und Zorn der Gerechtigkeit
local AURAS = {
    { key = 1, id = 465 },     -- Aura der Hingabe
    { key = 2, id = 7294 },    -- Aura der Vergeltung
    { key = 3, id = 19746 },   -- Aura der Konzentration
    { key = 4, id = 19876 },   -- Aura des Schattenwiderstands
    { key = 5, id = 19888 },   -- Aura des Frostwiderstands
    { key = 6, id = 19891 },   -- Aura des Feuerwiderstands
    { key = 7, id = 20218 },   -- Aura der Heiligkeit (Talent)
}
local RIGHTEOUS_FURY = 25780
local IS_PALADIN = PLAYER_CLASS == "PALADIN"
local IS_MAGE = PLAYER_CLASS == "MAGE"

-- Magier-Ruestungen (Selbstbuff); Namen kommen lokalisiert vom Client ("Magische Ruestung" usw.)
local MAGE_ARMORS = {
    { key = "mage",   ids = { 6117 } },          -- Magische Ruestung
    { key = "frost",  ids = { 168 } },           -- Frostruestung
    { key = "ice",    ids = { 7302 } },          -- Eisruestung
    { key = "molten", ids = { 30482 } },         -- Gluehende Ruestung (nur falls vorhanden)
}

-- Sinnvolle Vorgaben, damit die Leiste ohne Einstellung schon etwas tut
local DEFAULT_ASSIGN = {
    PALADIN = { WARRIOR = 2, ROGUE = 2, PRIEST = 1, DRUID = 1, PALADIN = 1, HUNTER = 1, MAGE = 1, WARLOCK = 1, SHAMAN = 1 },
    PRIEST  = { all = { fort = true }, casters = { spirit = true } },
    MAGE    = { all = { int = true } },
    DRUID   = { all = { motw = true } },
}
local CASTERS = { PRIEST = true, DRUID = true, PALADIN = true, MAGE = true, WARLOCK = true, SHAMAN = true, HUNTER = true }

-- ---------------------------------------------------------------------
-- Hilfsfunktionen
-- ---------------------------------------------------------------------
local function SpellName(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return (GetSpellInfo(id))
end

local function SpellIcon(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return select(3, GetSpellInfo(id))
end

-- Zauberbuch nach Namen durchsuchen (unabhaengig von der Zauber-ID; Forever vergibt teils eigene IDs)
local bookNames, bookDirty = {}, true
local function ScanSpellbook()
    wipe(bookNames)
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemName then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info then
                for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local n = C_SpellBook.GetSpellBookItemName(i, bank)
                    if n then bookNames[n] = true end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(tab)
            for i = offset + 1, offset + num do
                local n = GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell")
                if n then bookNames[n] = true end
            end
        end
    end
    bookDirty = false
end

local function Known(id)
    local name = SpellName(id)
    if not name then return false end
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnownOrOverridesKnown and IsSpellKnownOrOverridesKnown(id) then return true end
    if bookDirty then
        local ok = pcall(ScanSpellbook)
        if not ok then wipe(bookNames); bookDirty = false end
    end
    return bookNames[name] == true
end

local function BuffDef(key)
    for _, b in ipairs(MY_BUFFS or {}) do if b.key == key then return b end end
end

local function DB()
    E.db.AUI = E.db.AUI or {}
    local db = E.db.AUI.buffs
    if not db then
        db = { enable = true, orientation = "HORIZONTAL", size = 34, spacing = 4, hideSolo = false, warn = 60, assign = {} }
        E.db.AUI.buffs = db
    end
    db.assign = db.assign or {}
    -- Zuteilungen je Klasse getrennt speichern: mehrere Charaktere teilen sich das ElvUI-Profil,
    -- ein Paladin speichert Zahlen (Segen), ein Druide Listen (an/aus). Alte gemeinsame Daten uebernehmen.
    if not db.assignByClass then
        db.assignByClass = {}
        local old = db.assign
        local numbers = false
        for _, v in pairs(old) do if type(v) == "number" then numbers = true end end
        db.assignByClass[numbers and "PALADIN" or PLAYER_CLASS] = old
        db.assign = {}
    end
    db.assignByClass[PLAYER_CLASS] = db.assignByClass[PLAYER_CLASS] or {}
    if db.enable == nil then db.enable = true end
    -- Ablauf-Warnung: 30-120 s (Standard 60), Benachrichtigungsarten einzeln schaltbar
    if not db.warnV2 then
        db.warnV2 = true
        if not db.warn or db.warn > 120 or db.warn == 120 then db.warn = 60 end
    end
    if db.warnChat == nil then db.warnChat = true end
    if db.warnRaid == nil then db.warnRaid = true end
    if db.warnGlow == nil then db.warnGlow = true end
    return db
end

local function MyAssignTable() return DB().assignByClass[PLAYER_CLASS] end

-- Zuteilung der eigenen Klasse lesen (mit Vorgaben)
local function GetAssign(classToken)
    local a = MyAssignTable()
    if IS_PALADIN then
        local v = a[classToken]
        if type(v) ~= "number" then v = DEFAULT_ASSIGN.PALADIN[classToken] or 0 end
        return v
    end
    local set = a[classToken]
    if type(set) ~= "table" then
        local d = DEFAULT_ASSIGN[PLAYER_CLASS] or {}
        set = {}
        for k, v in pairs(d.all or {}) do set[k] = v end
        if CASTERS[classToken] then for k, v in pairs(d.casters or {}) do set[k] = v end end
    end
    return set
end

local function SetAssign(classToken, value)
    MyAssignTable()[classToken] = value
end

local function GetAura() return DB().aura or 0 end
local function AuraDef(key) for _, a in ipairs(AURAS) do if a.key == key then return a end end end

-- ---------------------------------------------------------------------
-- Gruppe einlesen
-- ---------------------------------------------------------------------
local roster = {}       -- [classToken] = { {unit=, name=}, ... }

-- Ist mindestens ein Mitspieler in Buff-Reichweite? (Unbekannt/geheim gilt als "in Reichweite",
-- damit die Leiste nie faelschlich verschwindet.)
local function Sec(v) return issecretvalue and v ~= nil and issecretvalue(v) end

local function MemberInRange(u)
    if UnitIsUnit(u, "player") then return false end
    if not UnitIsConnected(u) or UnitIsDeadOrGhost(u) then return false end
    -- 1) Gruppen-Reichweite des Spiels (~40 m) - in Forever oft geheim
    if UnitInRange then
        local ok, inRange, checked = pcall(UnitInRange, u)
        -- erst auf "geheim" pruefen, geheime Werte duerfen nicht einmal getestet werden
        if ok and not Sec(inRange) and not Sec(checked) and checked then return inRange and true or false end
    end
    -- 2) Entfernung (ausserhalb von Instanzen)
    if UnitDistanceSquared then
        local ok, d, checked = pcall(UnitDistanceSquared, u)
        if ok and not Sec(d) and not Sec(checked) and checked and d then return d <= 40 * 40 end
    end
    -- 3) Naehe (~28 m), nur ausserhalb des Kampfs erlaubt
    if CheckInteractDistance and not InCombatLockdown() then
        local ok, near = pcall(CheckInteractDistance, u, 4)
        if ok and not Sec(near) and near then return true end
    end
    -- 4) Sichtbarkeit: weit weg / andere Zone = sicher nicht in Reichweite
    if UnitIsVisible then
        local ok, vis = pcall(UnitIsVisible, u)
        if ok and not Sec(vis) then return vis and true or false end
    end
    return true
end

local groupInRange = true

-- Diagnose: /auibuffrange zeigt je Mitspieler, was das Spiel zur Reichweite liefert
SLASH_AUIBUFFRANGE1 = "/auibuffrange"
SlashCmdList.AUIBUFFRANGE = function()
    local function show(v) if Sec(v) then return "geheim" end return tostring(v) end
    local units = {}
    if IsInRaid() then for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else for i = 1, 4 do units[#units + 1] = "party" .. i end end
    for _, u in ipairs(units) do
        if UnitExists(u) and not UnitIsUnit(u, "player") then
            local _, a, b = pcall(UnitInRange, u)
            local _, d, c = pcall(UnitDistanceSquared or function() end, u)
            local _, v = pcall(UnitIsVisible or function() end, u)
            print(string.format("|cff00ffd2A-UI:|r %s  InRange=%s/%s  Dist2=%s/%s  Visible=%s  ->  %s",
                tostring(UnitName(u)), show(a), show(b), show(d), show(c), show(v), tostring(MemberInRange(u))))
        end
    end
end
local function UpdateGroupRange()
    if not IsInGroup() then groupInRange = true return end
    local any = false
    for _, members in pairs(roster) do
        for _, m in ipairs(members) do
            if MemberInRange(m.unit) then any = true break end
        end
        if any then break end
    end
    groupInRange = any
end

local function ScanRoster()
    wipe(roster)
    local units = {}
    if IsInRaid() then
        for i = 1, (GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    for _, u in ipairs(units) do
        if UnitExists(u) and UnitIsConnected(u) then
            local _, cls = UnitClass(u)
            if cls then
                roster[cls] = roster[cls] or {}
                table.insert(roster[cls], { unit = u, name = UnitName(u) })
            end
        end
    end
end

-- Restzeit eines Buffs (normal oder Gruppenversion) auf einer Einheit; nil = fehlt
-- Buff Nr. i einer Einheit: Name und Ablaufzeit. Neuere Clients (Forever) haben nur C_UnitAuras.
-- Im Kampf sind Buff-Daten geheim: die Abfrage wirft dann einen Fehler. Abgesichert ausfuehren;
-- drittes Ergebnis true = nicht lesbar.
local function BuffAt(unit, i)
    if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
        local ok, a = pcall(C_UnitAuras.GetBuffDataByIndex, unit, i)
        if not ok then return nil, nil, true end
        if not a then return nil end
        return a.name, a.expirationTime, nil, a.duration
    end
    if UnitBuff then
        local ok, name, _, _, _, duration, expires = pcall(UnitBuff, unit, i)
        if not ok then return nil, nil, true end
        return name, expires, nil, duration
    end
end

local function IsSecret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

-- Volle Dauer je Buff (ausserhalb des Kampfs gemerkt), damit im Kampf nach einem eigenen Buff
-- die Restzeit geschaetzt werden kann
local knownDur = {}
local function Remember(name, duration)
    if name and type(duration) == "number" and not IsSecret(duration) and duration > 0 then knownDur[name] = duration end
end

local function BuffRemaining(unit, def)
    local n1, n2 = SpellName(def.normal), SpellName(def.group)
    for i = 1, 40 do
        local name, expires, blocked, duration = BuffAt(unit, i)
        if blocked then return false end                                 -- nicht lesbar: unbekannt
        if not name then break end
        if IsSecret(name) or IsSecret(expires) then return false end   -- im Kampf geheim: unbekannt
        if name == n1 or (n2 and name == n2) then
            Remember(name, duration)
            if not expires or expires == 0 then return math.huge end
            return expires - GetTime()
        end
    end
    return nil
end

-- Restzeit eines eigenen Buffs: Sekunden, math.huge (dauerhaft), false (fehlt), nil (geheim)
local function PlayerRemaining(spellID)
    local want = SpellName(spellID)
    for i = 1, 40 do
        local name, expires, blocked, duration = BuffAt("player", i)
        if blocked then return nil end
        if not name then return false end
        if IsSecret(name) or IsSecret(expires) then return nil end
        if name == want then
            Remember(name, duration)
            if not expires or expires == 0 then return math.huge end
            return expires - GetTime()
        end
    end
    return false
end

local function PlayerHas(spellID)
    local want = SpellName(spellID)
    for i = 1, 40 do
        local name, _, blocked = BuffAt("player", i)
        if blocked then return nil end
        if not name then return false end
        if IsSecret(name) then return nil end
        if name == want then return true end
    end
    return false
end

-- Abdeckung einer Klasse: fehlend, gesamt, kuerzeste Restzeit, naechstes Ziel + Buff
local function ClassStatus(classToken, onlyDef)
    local members = roster[classToken]
    if not members or #members == 0 then return nil end
    local defs = {}
    if onlyDef then
        defs[1] = onlyDef
    elseif IS_PALADIN then
        local key = GetAssign(classToken)
        local d = key and key > 0 and BuffDef(key)
        if d then defs[1] = d end
    else
        for _, b in ipairs(MY_BUFFS) do
            if GetAssign(classToken)[b.key] then defs[#defs + 1] = b end
        end
    end
    if #defs == 0 then return { members = #members, missing = 0, none = true } end
    local warn = DB().warn or 120
    local missing, minLeft, target, targetDef = 0, nil, nil, nil
    local fbUnit, fbDef, fbLeft      -- Rueckfall: kuerzeste Restzeit (zum vorzeitigen Nachbuffen)
    for _, m in ipairs(members) do
        if not UnitIsDeadOrGhost(m.unit) then
            for _, d in ipairs(defs) do
                local left = BuffRemaining(m.unit, d)
                if left == false then left = math.huge end
                if not left then
                    missing = missing + 1
                    if not target then target, targetDef = m.unit, d end
                else
                    if not minLeft or left < minLeft then minLeft = left end
                    if left < warn and not target then target, targetDef = m.unit, d end
                    if not fbLeft or left < fbLeft then fbUnit, fbDef, fbLeft = m.unit, d, left end
                end
            end
        end
    end
    if not target then target, targetDef = fbUnit, fbDef end
    return { members = #members, missing = missing, minLeft = minLeft, target = target, def = targetDef or defs[1], defs = defs }
end

-- ---------------------------------------------------------------------
-- Leiste
-- ---------------------------------------------------------------------
local Bar, buttons = nil, {}
local anyMissing = false   -- fehlt irgendwo ein Buff? (fuer Mouseover-Ausnahme)
local pendingSecure = false

local function FormatLeft(s)
    if not s or s == math.huge then return "" end
    if s >= 60 then return math.floor(s / 60) .. "m" end
    return math.floor(s) .. "s"
end

local function CreateClassButton(i)
    local b = CreateFrame("Button", "AUI_BuffClassButton" .. i, Bar, "SecureActionButtonTemplate, BackdropTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetTemplate("Default")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetInside(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- Fehlende Anzahl oben rechts, Restzeit unten mittig - beides auf dem Symbol
    b.count = b:CreateFontString(nil, "OVERLAY")
    b.count:FontTemplate(nil, 12, "OUTLINE")
    b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -1)
    b.timer = b:CreateFontString(nil, "OVERLAY")
    b.timer:FontTemplate(nil, 12, "OUTLINE")
    b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
    b:SetScript("OnEnter", function(self)
        if not self.classToken then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local cname = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[self.classToken]) or self.classToken
        GameTooltip:AddLine(cname, 1, 1, 1)
        local st = self.status
        if st and not st.none then
            for _, d in ipairs(st.defs or {}) do GameTooltip:AddLine(SpellName(d.normal) or "?", 0.4, 0.8, 1) end
            GameTooltip:AddLine(string.format(L["%d of %d need a buff"], st.missing, st.members), 1, 0.82, 0)
            GameTooltip:AddLine(L["Left: group/greater version - Right: single version"], 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine(L["No buff assigned"], 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buttons[i] = b
    return b
end

-- Sichere Attribute (nur ausserhalb des Kampfes)
local function ApplySecure(b, st)
    if InCombatLockdown() then pendingSecure = true return end
    local unit = st and st.target
    local d = st and st.def
    if unit and d then
        local groupName = d.group and Known(d.group) and SpellName(d.group)
        local normalName = SpellName(d.normal)
        b:SetAttribute("type1", "spell"); b:SetAttribute("spell1", groupName or normalName); b:SetAttribute("unit1", unit)
        b:SetAttribute("type2", "spell"); b:SetAttribute("spell2", normalName); b:SetAttribute("unit2", unit)
    else
        b:SetAttribute("type1", nil); b:SetAttribute("type2", nil)
    end
end

local special = {}   -- aura, fury

local function SpecialButton(key)
    if special[key] then return special[key] end
    local b = CreateFrame("Button", "AUI_BuffSpecial_" .. key, Bar, "SecureActionButtonTemplate, BackdropTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetTemplate("Default")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetInside(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.timer = b:CreateFontString(nil, "OVERLAY")
    b.timer:FontTemplate(nil, 12, "OUTLINE")
    b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
    b:SetScript("OnEnter", function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(SpellName(self.spellID) or "?", 1, 1, 1)
        GameTooltip:AddLine(self.active and L["Active"] or L["Not active - click to cast"], self.active and 0.2 or 1, self.active and 1 or 0.3, 0.3)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    special[key] = b
    return b
end

-- gewaehlte Magier-Ruestung -> Zauber-ID (nil = keine). Ohne eigene Wahl: Magierruestung, sobald gelernt.
local function MageArmorSpell()
    if not IS_MAGE then return nil end
    local db = DB()
    local key = db.mageArmor
    local explicit = key ~= nil
    key = key or "mage"
    if key == "none" then return nil end
    for _, a in ipairs(MAGE_ARMORS) do
        if a.key == key then
            for _, id in ipairs(a.ids) do if Known(id) then return id end end
            -- selbst gewaehlt: trotzdem anzeigen (Lern-Pruefung ist in Forever nicht immer zuverlaessig)
            if explicit then return a.ids[#a.ids] end
        end
    end
    return nil
end

local function NextMageArmor(cur)
    local order = { "mage", "frost", "ice", "molten", "none" }
    local idx = 0
    for i, k in ipairs(order) do if k == (cur or "mage") then idx = i end end
    for step = 1, #order do
        local k = order[((idx + step - 1) % #order) + 1]
        if k == "none" then return k end
        for _, a in ipairs(MAGE_ARMORS) do
            if a.key == k then for _, id in ipairs(a.ids) do if Known(id) then return k end end end
        end
    end
    return "none"
end

local function SpecialList()
    local list = {}
    if IS_MAGE then
        local id = MageArmorSpell()
        if id then list[#list + 1] = { key = "armor", spell = id } end
        return list
    end
    if not IS_PALADIN then return list end
    local db = DB()
    if db.showAura ~= false then
        local a = AuraDef(GetAura())
        if a and Known(a.id) then list[#list + 1] = { key = "aura", spell = a.id } end
    end
    -- Zorn: nur Paladine, Option an -> immer anzeigen (die Lern-Pruefung ist in Forever unzuverlaessig)
    if db.showFury then list[#list + 1] = { key = "fury", spell = RIGHTEOUS_FURY } end
    return list
end

-- Welche Knoepfe? Paladin: einer pro Klasse (ein Segen). Andere Klassen: einer pro Klasse UND
-- zugeteiltem Buff (z. B. Druide: Mal der Wildnis und Dornen getrennt).
local function BarSlots()
    local slots = {}
    for _, cls in ipairs(CLASS_ORDER) do
        if roster[cls] and #roster[cls] > 0 then
            if IS_PALADIN then
                slots[#slots + 1] = { cls = cls }
            else
                local any = false
                local set = GetAssign(cls)
                for _, b in ipairs(MY_BUFFS) do
                    if set[b.key] then slots[#slots + 1] = { cls = cls, def = b }; any = true end
                end
                if not any then slots[#slots + 1] = { cls = cls } end
            end
        end
    end
    return slots
end
local currentSlots = {}

local function LayoutBar()
    if not Bar then return end
    local db = DB()
    local size, gap = db.size or 34, db.spacing or 4
    local shown = 0
    -- Sonderknoepfe (Aura, Zorn der Gerechtigkeit) vor den Klassen
    local active = {}
    for _, sp in ipairs(SpecialList()) do active[sp.key] = sp end
    for _, key in ipairs({ "aura", "fury", "armor" }) do
        local sp = active[key]
        local b = (sp or special[key]) and SpecialButton(key)
        if b and not InCombatLockdown() then
            if sp then
                b.spellID = sp.spell
                b:SetAttribute("type", "spell"); b:SetAttribute("spell", SpellName(sp.spell))
                b:SetSize(size, size)
                b:ClearAllPoints()
                if db.orientation == "VERTICAL" then b:SetPoint("TOPLEFT", Bar, "TOPLEFT", 0, -shown * (size + gap))
                else b:SetPoint("TOPLEFT", Bar, "TOPLEFT", shown * (size + gap), 0) end
                b.icon:SetTexture(SpellIcon(sp.spell))
                b:Show()
                shown = shown + 1
            else
                b:Hide()
            end
        elseif sp then
            shown = shown + 1
        end
    end
    if not InCombatLockdown() then currentSlots = BarSlots() end
    local count = math.max(#currentSlots, #buttons)
    for i = 1, count do
        local slot = currentSlots[i]
        local b = buttons[i] or CreateClassButton(i)
        b.slot = slot
        local present = slot ~= nil
        if present then
            if not InCombatLockdown() then
                b:SetSize(size, size)
                b:ClearAllPoints()
                if db.orientation == "VERTICAL" then
                    b:SetPoint("TOPLEFT", Bar, "TOPLEFT", 0, -shown * (size + gap))
                else
                    b:SetPoint("TOPLEFT", Bar, "TOPLEFT", shown * (size + gap), 0)
                end
                b:Show()
            end
            shown = shown + 1
        elseif not InCombatLockdown() then
            b:Hide()
        end
    end
    if not InCombatLockdown() then
        if db.orientation == "VERTICAL" then Bar:SetSize(size, math.max(1, shown) * (size + gap))
        else Bar:SetSize(math.max(1, shown) * (size + gap), size) end
    end
end

-- ---------------------------------------------------------------------
-- Ablauf-Warnung: einmal pro Ablauf, sobald die Restzeit unter die eingestellte Zeit faellt
-- ---------------------------------------------------------------------
local anyWarning = false

local function Glow(b, on)
    local LCG = (E.Libs and E.Libs.CustomGlow) or (LibStub and LibStub("LibCustomGlow-1.0", true))
    if on then
        if b.auiGlow then return end
        b.auiGlow = true
        if LCG and LCG.ButtonGlow_Start then LCG.ButtonGlow_Start(b, { 1, 0.82, 0, 1 })
        elseif ActionButton_ShowOverlayGlow then ActionButton_ShowOverlayGlow(b) end
    else
        if not b.auiGlow then return end
        b.auiGlow = nil
        if LCG and LCG.ButtonGlow_Stop then LCG.ButtonGlow_Stop(b)
        elseif ActionButton_HideOverlayGlow then ActionButton_HideOverlayGlow(b) end
    end
end

local function WarnText(b, left)
    local spell, who
    if b.spellID then
        spell = SpellName(b.spellID)
    else
        local st = b.status
        local d = st and st.def
        spell = d and (SpellName(d.normal) or SpellName(d.group))
        who = b.classToken and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[b.classToken]) or b.classToken)
    end
    spell = spell or "?"
    local secs = math.max(1, math.floor(left + 0.5))
    if who then return string.format(L["%s (%s) expires in %d sec."], spell, who, secs) end
    return string.format(L["%s expires in %d sec."], spell, secs)
end

local function Notify(b, left)
    local db = DB()
    local msg = WarnText(b, left)
    if db.warnChat then print("|cff00ffd2A-UI:|r |cffffd100" .. msg .. "|r") end
    if db.warnRaid and RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, msg, (ChatTypeInfo and ChatTypeInfo["RAID_WARNING"]) or { r = 1, g = 0.3, b = 0.1 })
        if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
    end
end

local function CheckWarn(b)
    local db = DB()
    local warn = db.warn or 60
    local left = b.expireAt and (b.expireAt - GetTime())
    if not left or left <= 0 or not b:IsShown() then
        -- kein Buff mehr bzw. abgelaufen: Warnung zuruecksetzen (fehlende Buffs zeigt die Leiste ohnehin)
        b.auiWarned = nil
        Glow(b, false)
        return
    end
    if left > warn + 2 then
        b.auiWarned = nil           -- neu gebufft
        Glow(b, false)
        return
    end
    if not b.auiWarned then
        b.auiWarned = true
        Notify(b, left)
    end
    -- kein Leuchten auf einer ausgeblendeten Leiste (es wuerde sonst schemenhaft durchscheinen)
    local barVisible = not Bar or Bar:GetAlpha() > 0.05
    Glow(b, (db.warnGlow and barVisible) and true or false)
    if db.warnGlow then anyWarning = true end
end

local function WarnTick()
    anyWarning = false
    for _, b in pairs(special) do CheckWarn(b) end
    for _, b in ipairs(buttons) do CheckWarn(b) end
end

-- Im Kampf nur die Restzeiten herunterzaehlen (Ablaufzeitpunkte wurden vor dem Kampf gemerkt)
local function CombatTick()
    local warn = DB().warn or 120
    local function show(b)
        if b.expireAt then
            local left = b.expireAt - GetTime()
            if left <= 0 then
                -- im Kampf abgelaufen: als fehlend zeigen
                b.expireAt = nil
                b.timer:SetText("")
                b.icon:SetDesaturated(true)
                if b.spellID then
                    b.active = false
                    b:SetBackdropBorderColor(1, 0.2, 0.2)
                elseif b.status and not b.status.none then
                    b.status.missing = b.status.members or 1
                    b.icon:SetAlpha(0.75)
                    b.count:SetText("|cffff4040" .. b.status.missing .. "|r")
                end
                anyMissing = true
                return
            end
            b.timer:SetText((left < warn and "|cffffd100" or "") .. FormatLeft(left) .. (left < warn and "|r" or ""))
        end
    end
    for _, b in pairs(special) do if b:IsShown() then show(b) end end
    for _, b in ipairs(buttons) do if b:IsShown() then show(b) end end
    WarnTick()
end

-- Im Kampf sind Buff-Daten geheim. Eigene Buffs erkennen wir aber am erfolgreichen Zauber und
-- aktualisieren die Leiste danach selbst (Dauer aus der Zeit vor dem Kampf).
local function OnCombatCast(spellID)
    if not spellID or IsSecret(spellID) then return end
    local name = SpellName(spellID)
    if not name or IsSecret(name) then return end
    local now = GetTime()
    local dur = knownDur[name]
    for _, b in pairs(special) do
        if b:IsShown() and b.spellID and SpellName(b.spellID) == name then
            b.active = true
            b:SetBackdropBorderColor(0.2, 0.9, 0.3)
            b.icon:SetDesaturated(false)
            b.expireAt = dur and (now + dur) or nil
            if not dur then b.timer:SetText("") end
        end
    end
    for _, b in ipairs(buttons) do
        local st = b.status
        if b:IsShown() and st and not st.none then
            for _, d in ipairs(st.defs or { st.def }) do
                local gName, nName = d.group and SpellName(d.group), SpellName(d.normal)
                if name == gName or name == nName then
                    if name == gName then
                        st.missing = 0
                        if dur then b.expireAt = now + dur end
                    else
                        st.missing = math.max(0, (st.missing or 0) - 1)
                        if dur and (not b.expireAt or st.missing == 0) then b.expireAt = math.min(b.expireAt or (now + dur), now + dur) end
                    end
                    local miss = st.missing > 0
                    b.icon:SetDesaturated(miss)
                    b.icon:SetAlpha(miss and 0.75 or 1)
                    b.count:SetText(miss and ("|cffff4040" .. st.missing .. "|r") or "")
                end
            end
        end
    end
    CombatTick()
end
AUI.BuffCombatCast = OnCombatCast

function AUI:UpdateBuffBar()
    if not Bar or not MY_BUFFS then return end
    if InCombatLockdown() then CombatTick() return end
    -- Zuteilung geaendert (z. B. Dornen fuer Krieger an)? Knoepfe neu anordnen
    do
        local now, sig1, sig2 = BarSlots(), {}, {}
        for _, x in ipairs(now) do sig1[#sig1 + 1] = x.cls .. ":" .. tostring(x.def and x.def.key) end
        for _, x in ipairs(currentSlots) do sig2[#sig2 + 1] = x.cls .. ":" .. tostring(x.def and x.def.key) end
        if table.concat(sig1, ",") ~= table.concat(sig2, ",") then LayoutBar() end
    end
    local db = DB()
    local solo = not IsInGroup()
    if not db.enable or (db.hideSolo and solo) then
        if not InCombatLockdown() then Bar:Hide() end
        for _, b in pairs(special) do Glow(b, false) end
        for _, b in ipairs(buttons) do Glow(b, false) end
        return
    end
    if not InCombatLockdown() then Bar:Show() end
    anyMissing = false
    for key, b in pairs(special) do
        if b:IsShown() and b.spellID then
            local left = PlayerRemaining(b.spellID)
            local has = (left == nil) and nil or (left ~= false)
            b.active = has
            if left and left ~= math.huge then
                local warn = db.warn or 120
                b.expireAt = GetTime() + left
                b.timer:SetText((left < warn and "|cffffd100" or "") .. FormatLeft(left) .. (left < warn and "|r" or ""))
            else
                b.expireAt = nil
                b.timer:SetText("")
            end
            if has == false then anyMissing = true end
            if has == nil then b:SetBackdropBorderColor(0.5, 0.5, 0.5)
            elseif has then b:SetBackdropBorderColor(0.2, 0.9, 0.3); b.icon:SetDesaturated(false)
            else b:SetBackdropBorderColor(1, 0.2, 0.2); b.icon:SetDesaturated(true) end
        end
    end
    for i, slot in ipairs(currentSlots) do
        local b = buttons[i]
        local cls = slot.cls
        if b and roster[cls] and #roster[cls] > 0 then
            b.classToken = cls
            -- Rahmen immer in Klassenfarbe (Klassen-Kennzeichen)
            local cc = (E.ClassColor and E:ClassColor(cls)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls])
            if cc then b:SetBackdropBorderColor(cc.r, cc.g, cc.b) end
            local st = ClassStatus(cls, slot.def)
            b.status = st
            if not st or st.none then
                b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                b.icon:SetDesaturated(true)
                b.icon:SetAlpha(0.5)
                b.count:SetText(""); b.timer:SetText("")
            else
                b.icon:SetTexture(SpellIcon(st.def.group or st.def.normal) or SpellIcon(st.def.normal))
                -- fehlt jemandem: grau, sonst farbig
                local missingHere = st.missing > 0
                if missingHere then anyMissing = true end
                b.icon:SetDesaturated(missingHere)
                b.icon:SetAlpha(missingHere and 0.75 or 1)
                b.count:SetText(missingHere and ("|cffff4040" .. st.missing .. "|r") or "")
                local warn = db.warn or 120
                if st.minLeft and st.minLeft ~= math.huge then
                    b.expireAt = GetTime() + st.minLeft
                    b.timer:SetText((st.minLeft < warn and "|cffffd100" or "") .. FormatLeft(st.minLeft) .. (st.minLeft < warn and "|r" or ""))
                else
                    b.expireAt = nil
                    b.timer:SetText("")
                end
            end
            ApplySecure(b, st)
        end
    end
    WarnTick()
end

-- Mouseover: Leiste ausblenden und bei Maus ueber der Leiste weich einblenden.
-- Optional bleibt sie sichtbar, solange einer Klasse ein Buff fehlt.
local function MouseoverTick(self, elapsed)
    local db = DB()
    -- niemand in Reichweite: ausblenden (Maus darueber zeigt sie trotzdem)
    local outOfRange = db.hideOutOfRange and not groupInRange
    if not db.mouseover and not outOfRange then
        if self:GetAlpha() ~= 1 then self:SetAlpha(1) end
        self.auiWant = 1
        return
    end
    local want
    if outOfRange then
        want = self:IsMouseOver() and 1 or 0
    else
        want = db.mouseoverAlpha or 0
        if self:IsMouseOver() or (db.showMissing and (anyMissing or anyWarning)) then want = 1 end
    end
    -- Ziel nur dann umstellen, wenn es sich wirklich geaendert hat (kein Flackern durch kurze Zwischenstaende)
    if self.auiWant ~= want then
        self.auiWantTime = (self.auiWantTime or 0) + (elapsed or 0)
        if want < (self.auiWant or 1) and self.auiWantTime < 0.5 then return end   -- Ausblenden kurz bestaetigen
        self.auiWant, self.auiWantTime = want, 0
    else
        self.auiWantTime = 0
    end
    local a = self:GetAlpha()
    if a == want then return end
    local step = (elapsed or 0.02) * 4              -- etwa eine Viertelsekunde fuer den Uebergang
    if a < want then a = math.min(want, a + step) else a = math.max(want, a - step) end
    -- Rest am Ende exakt setzen, damit nichts schemenhaft stehen bleibt
    if math.abs(a - want) < 0.02 then a = want end
    self:SetAlpha(a)
    -- Leuchten (LibCustomGlow) kann eigene Transparenz haben: bei ausgeblendeter Leiste mit ausblenden
    if a == 0 then
        for _, btn in pairs(special) do if btn.auiGlow then Glow(btn, false) end end
        for _, btn in ipairs(buttons) do if btn.auiGlow then Glow(btn, false) end end
    end
end

local function CreateBar()
    if Bar or not MY_BUFFS then return end
    Bar = CreateFrame("Frame", "AUI_BuffBar", E.UIParent)
    Bar:SetPoint("CENTER", E.UIParent, "CENTER", 0, -200)
    Bar:SetSize(200, 40)
    Bar:SetScript("OnUpdate", MouseoverTick)
    if E.CreateMover then E:CreateMover(Bar, "AUI_BuffBarMover", "A-UI " .. L["Buffs"], nil, nil, nil, "ALL,SOLO,PARTY,RAID") end
end

-- ---------------------------------------------------------------------
-- PallyPower-Kompatibilitaet (nur Paladin)
-- ---------------------------------------------------------------------
local AllPallys = {}    -- [name] = { assign = {[classID] = blessing} }

local function Channel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and IsInInstance() then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local function Send(msg)
    local ch = Channel()
    if not ch then return end
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(PREFIX, msg, ch)
    elseif SendAddonMessage then SendAddonMessage(PREFIX, msg, ch) end
end

local function MyName() return (UnitName("player")) end

-- SELF: Faehigkeiten (Rang/Talent je Segen als Hex) + "@" + Zuteilung je Klasse ("n" = keine)
-- (Format nach PallyPower; zum Testen mit PallyPower-Nutzern gekennzeichnet)
local function SendSelf()
    if not IS_PALADIN then return end
    local s = ""
    for _, b in ipairs(BUFFS.PALADIN) do
        if Known(b.normal) then s = s .. "10" else s = s .. "nn" end
    end
    s = s .. "@"
    for _, cls in ipairs(CLASS_ORDER) do
        local v = GetAssign(cls)
        s = s .. ((v and v > 0) and tostring(v) or "n")
    end
    Send("SELF " .. s)
end

local function SendAura()
    Send("AASSIGN " .. MyName() .. " " .. GetAura())
end

local function SendAssign(cls)
    local v = GetAssign(cls) or 0
    Send("ASSIGN " .. MyName() .. " " .. CLASS_ID[cls] .. " " .. v)
end

local function IsLeaderOrAssist(name)
    for i = 1, (GetNumGroupMembers() or 0) do
        local n, rank = GetRaidRosterInfo(i)
        if n and Ambiguate(n, "short") == Ambiguate(name, "short") then return (rank or 0) >= 1 end
    end
    return UnitIsGroupLeader(name) or false
end

local function OnAddonMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or not IS_PALADIN then return end
    local sname = Ambiguate(sender or "", "short")
    if sname == MyName() then return end
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    if cmd == "REQ" then
        SendSelf()
    elseif cmd == "SELF" then
        local _, assigns = rest:match("^(.-)@(.*)$")
        AllPallys[sname] = AllPallys[sname] or { assign = {} }
        if assigns then
            for i = 1, #assigns do
                local ch = assigns:sub(i, i)
                AllPallys[sname].assign[i] = tonumber(ch) or 0
            end
        end
    elseif cmd == "ASSIGN" then
        local who, cid, val = rest:match("^(%S+)%s+(%d+)%s+(%d+)")
        if who then
            who = Ambiguate(who, "short")
            cid, val = tonumber(cid), tonumber(val)
            if who == MyName() then
                -- Gruppenleiter/Assistent darf unsere Zuteilung setzen (wie PallyPower)
                if IsLeaderOrAssist(sname) and CLASS_ORDER[cid] then SetAssign(CLASS_ORDER[cid], val) end
            else
                AllPallys[who] = AllPallys[who] or { assign = {} }
                AllPallys[who].assign[cid] = val
            end
        end
    elseif cmd == "MASSIGN" then
        local who, val = rest:match("^(%S+)%s+(%d+)")
        if who then
            who = Ambiguate(who, "short"); val = tonumber(val)
            if who == MyName() then
                if IsLeaderOrAssist(sname) then for _, cls in ipairs(CLASS_ORDER) do SetAssign(cls, val) end end
            else
                AllPallys[who] = AllPallys[who] or { assign = {} }
                for i = 1, #CLASS_ORDER do AllPallys[who].assign[i] = val end
            end
        end
    elseif cmd == "AASSIGN" then
        local who, val = rest:match("^(%S+)%s+(%d+)")
        if who then
            who = Ambiguate(who, "short"); val = tonumber(val)
            if who == MyName() then
                if IsLeaderOrAssist(sname) then DB().aura = val; LayoutBar() end
            else
                AllPallys[who] = AllPallys[who] or { assign = {} }
                AllPallys[who].aura = val
            end
        end
    elseif cmd == "CLEAR" then
        if IsLeaderOrAssist(sname) then for _, cls in ipairs(CLASS_ORDER) do SetAssign(cls, 0) end end
        for _, p in pairs(AllPallys) do wipe(p.assign) end
    end
    if AUI.RefreshBuffWindow then AUI:RefreshBuffWindow() end
    AUI:UpdateBuffBar()
end

-- Paladine in der Gruppe (Namensliste)
local function GroupPaladins()
    local list = { MyName() }
    for _, m in ipairs(roster.PALADIN or {}) do
        if m.name and m.name ~= MyName() then list[#list + 1] = m.name end
    end
    return list
end

-- ---------------------------------------------------------------------
-- Zuteilungsfenster
-- ---------------------------------------------------------------------
local Win

local function CellButton(parent, size)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(size, size)
    b:SetTemplate("Default")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetInside(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return b
end

local function CreateWindow()
    local f = CreateFrame("Frame", "AUI_BuffAssignFrame", E.UIParent, "BackdropTemplate")
    f:SetTemplate("Transparent")
    f:SetFrameStrata("HIGH")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetPoint("CENTER")
    f:Hide()
    tinsert(UISpecialFrames, "AUI_BuffAssignFrame")
    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:FontTemplate(nil, 18, "NONE")
    f.title:SetPoint("TOP", f, "TOP", 0, -10)
    f.title:SetText("|cff00ffd2A-UI|r " .. L["Buffs"])
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    local S = E:GetModule("Skins")
    if S and S.HandleCloseButton then S:HandleCloseButton(f.close) end
    f.hint = f:CreateFontString(nil, "OVERLAY")
    f.hint:FontTemplate(nil, 11, "NONE")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 8)
    f.hint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)
    f.hint:SetJustifyH("CENTER")
    f.hint:SetWordWrap(true)
    f.hint:SetTextColor(0.7, 0.7, 0.7)
    f.rows, f.colHeads, f.cells = {}, {}, {}
    if AUI.UpdateBorderColors then pcall(AUI.UpdateBorderColors, AUI) end
    return f
end

function AUI:RefreshBuffWindow()
    if not Win or not Win:IsShown() then return end
    local size, gap, left, top = 30, 6, 120, 74
    for _, c in ipairs(Win.cells) do c:Hide() end
    for _, h in ipairs(Win.colHeads) do h:Hide() end
    for _, r in ipairs(Win.rows) do r:Hide() end
    if Win.classHeads then for _, h in ipairs(Win.classHeads) do h:Hide() end end
    if Win.auraLabel then Win.auraLabel:Hide() end
    if Win.allLabel then Win.allLabel:Hide() end
    Win.classHeads = Win.classHeads or {}
    local ci = 0
    local function Cell()
        ci = ci + 1
        local c = Win.cells[ci] or CellButton(Win, size)
        Win.cells[ci] = c
        c:SetScript("OnEnter", nil); c:SetScript("OnLeave", nil)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.icon:SetDesaturated(false); c.icon:SetAlpha(1)
        c:Show()
        return c
    end
    local hi = 0
    local function Head(text, x)
        hi = hi + 1
        local h = Win.colHeads[hi]
        if not h then h = Win:CreateFontString(nil, "OVERLAY"); h:FontTemplate(nil, 11, "NONE"); Win.colHeads[hi] = h end
        h:ClearAllPoints()
        h:SetPoint("BOTTOM", Win, "TOPLEFT", x + size / 2, -top + 6)
        h:SetWidth(size + gap + 14)
        h:SetWordWrap(false)
        h:SetText(text)
        h:Show()
    end

    -- Zeilen: Paladin = Paladine der Gruppe; sonst = eigene Buffs
    local rowsDef = {}
    if IS_PALADIN then
        for _, n in ipairs(GroupPaladins()) do rowsDef[#rowsDef + 1] = { pally = n } end
        Win.hint:SetText(L["BUFFS_HINT_PALADIN"])
    else
        for _, b in ipairs(MY_BUFFS) do rowsDef[#rowsDef + 1] = { def = b } end
        Win.hint:SetText(L["BUFFS_HINT_OTHER"])
    end

    -- Spalten: Aura | 9 Klassen | Alle
    local x = left
    local auraX, furyX, armorX
    if IS_MAGE then
        armorX = x; Head("|cff69ccf0" .. L["Armor"] .. "|r", x); x = x + size + gap + 10
    end
    if IS_PALADIN then
        auraX = x; Head("|cff00ffd2" .. L["Aura"] .. "|r", x); x = x + size + gap
        furyX = x; Head("|cffff6040" .. L["Fury"] .. "|r", x); x = x + size + gap + 10
    end
    local classX = {}
    for i, cls in ipairs(CLASS_ORDER) do
        classX[i] = x
        local h = Win.classHeads[i]
        if not h then
            h = CreateFrame("Frame", nil, Win)
            h:SetSize(size, size)
            h.icon = h:CreateTexture(nil, "ARTWORK")
            h.icon:SetAllPoints(h)
            h.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            h.count = h:CreateFontString(nil, "OVERLAY")
            h.count:FontTemplate(nil, 11, "OUTLINE")
            h.count:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 2, -2)
            h:EnableMouse(true)
            h:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[self.cls]) or self.cls, 1, 1, 1)
                GameTooltip:Show()
            end)
            h:SetScript("OnLeave", function() GameTooltip:Hide() end)
            Win.classHeads[i] = h
        end
        h.cls = cls
        local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
        if tc then h.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
        local n = roster[cls] and #roster[cls] or 0
        h.icon:SetDesaturated(n == 0); h.icon:SetAlpha(n == 0 and 0.5 or 1)
        h.count:SetText(n > 0 and tostring(n) or "")
        h:ClearAllPoints()
        h:SetPoint("BOTTOMLEFT", Win, "TOPLEFT", x, -top + 6)
        h:Show()
        x = x + size + gap
    end
    local allX = x + 10
    Head("|cffffd100" .. L["All"] .. "|r", allX)
    local width = allX + size + 16

    local function nextAura(cur, knownCheck)
        for step = 1, #AURAS do
            local cand = ((cur + step - 1) % #AURAS) + 1
            if not knownCheck or Known(AuraDef(cand).id) then return cand end
        end
        return 0
    end
    local canAssignOthers = UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")

    for r, rd in ipairs(rowsDef) do
        local y = -top - (r - 1) * (size + gap)
        local label = Win.rows[r]
        if not label then
            label = Win:CreateFontString(nil, "OVERLAY"); label:FontTemplate(nil, 13, "NONE"); label:SetJustifyH("LEFT")
            Win.rows[r] = label
        end
        label:SetWidth(left - 20); label:SetWordWrap(false)
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", Win, "TOPLEFT", 14, y - 8)
        if rd.pally then
            label:SetText(rd.pally == MyName() and ("|cff00ff00" .. rd.pally .. "|r") or rd.pally)
        else
            label:SetText(SpellName(rd.def.normal) or "?")
        end
        label:Show()

        local mine = rd.pally == MyName()
        local function border(cell)
            cell:SetBackdropBorderColor(mine and 0 or 0.3, mine and 1 or 0.3, mine and 0.82 or 0.3)
        end

        -- Aura
        if IS_PALADIN then
            local cell = Cell()
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", Win, "TOPLEFT", auraX, y)
            local val = mine and GetAura() or (AllPallys[rd.pally] and AllPallys[rd.pally].aura) or 0
            local a = AuraDef(val)
            cell.icon:SetTexture(a and SpellIcon(a.id) or nil)
            border(cell)
            cell:SetScript("OnClick", function(_, btn)
                if InCombatLockdown() then return end
                if mine then
                    DB().aura = (btn == "RightButton") and 0 or nextAura(GetAura(), true)
                    SendAura(); LayoutBar()
                elseif canAssignOthers then
                    local cur = (AllPallys[rd.pally] and AllPallys[rd.pally].aura) or 0
                    local v = (btn == "RightButton") and 0 or nextAura(cur, false)
                    AllPallys[rd.pally] = AllPallys[rd.pally] or { assign = {} }
                    AllPallys[rd.pally].aura = v
                    Send("AASSIGN " .. rd.pally .. " " .. v)
                end
                AUI:RefreshBuffWindow(); AUI:UpdateBuffBar()
            end)
        end

        -- Zorn der Gerechtigkeit (nur eigene Zeile): Knopf in der Leiste an/aus
        if IS_PALADIN and mine then
            local cell = Cell()
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", Win, "TOPLEFT", furyX, y)
            local on = DB().showFury and true or false
            cell.icon:SetTexture(SpellIcon(RIGHTEOUS_FURY))
            cell.icon:SetDesaturated(not on)
            cell.icon:SetAlpha(on and 1 or 0.4)
            cell:SetBackdropBorderColor(on and 1 or 0.3, on and 0.38 or 0.3, on and 0.25 or 0.3)
            cell:SetScript("OnClick", function()
                if InCombatLockdown() then return end
                DB().showFury = not DB().showFury
                LayoutBar(); AUI:UpdateBuffBar(); AUI:RefreshBuffWindow()
            end)
            cell:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(SpellName(RIGHTEOUS_FURY) or "?", 1, 1, 1)
                GameTooltip:AddLine(on and L["Shown in the bar - click to hide"] or L["Hidden - click to show in the bar"], 1, 0.82, 0)
                GameTooltip:Show()
            end)
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end

        -- Magier-Ruestung (Selbstbuff, nur in der ersten Zeile): Klick wechselt, Rechtsklick = keine
        if IS_MAGE and r == 1 then
            local cell = Cell()
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", Win, "TOPLEFT", armorX, y)
            local id = MageArmorSpell()
            cell.icon:SetTexture(id and SpellIcon(id) or nil)
            cell.icon:SetDesaturated(false); cell.icon:SetAlpha(1)
            cell:SetBackdropBorderColor(id and 0.41 or 0.3, id and 0.8 or 0.3, id and 0.94 or 0.3)
            cell:SetScript("OnClick", function(_, btn)
                if InCombatLockdown() then return end
                local db = DB()
                db.mageArmor = (btn == "RightButton") and "none" or NextMageArmor(db.mageArmor)
                LayoutBar(); AUI:UpdateBuffBar(); AUI:RefreshBuffWindow()
            end)
            cell:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                local cur = MageArmorSpell()
                GameTooltip:AddLine(cur and SpellName(cur) or L["No armor"], 1, 1, 1)
                GameTooltip:AddLine(L["Left-click: next armor - Right-click: none"], 1, 0.82, 0)
                GameTooltip:Show()
            end)
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end

        -- Klassen
        for i, cls in ipairs(CLASS_ORDER) do
            local cell = Cell()
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", Win, "TOPLEFT", classX[i], y)
            if rd.pally then
                local val = mine and GetAssign(cls) or (AllPallys[rd.pally] and AllPallys[rd.pally].assign[CLASS_ID[cls]]) or 0
                local d = val and val > 0 and BuffDef(val)
                cell.icon:SetTexture(d and SpellIcon(d.group or d.normal) or nil)
                border(cell)
                cell:SetScript("OnClick", function(_, btn)
                    if InCombatLockdown() then return end
                    if not mine then
                        if not canAssignOthers then return end
                        local cur = (AllPallys[rd.pally] and AllPallys[rd.pally].assign[CLASS_ID[cls]]) or 0
                        local nextVal = (btn == "RightButton") and 0 or ((cur % 6) + 1)
                        AllPallys[rd.pally] = AllPallys[rd.pally] or { assign = {} }
                        AllPallys[rd.pally].assign[CLASS_ID[cls]] = nextVal
                        Send("ASSIGN " .. rd.pally .. " " .. CLASS_ID[cls] .. " " .. nextVal)
                    else
                        local cur = GetAssign(cls) or 0
                        local nextVal = 0
                        if btn ~= "RightButton" then
                            for step = 1, 6 do
                                local cand = ((cur + step - 1) % 6) + 1
                                local bd = BuffDef(cand)
                                if bd and Known(bd.normal) then nextVal = cand break end
                            end
                        end
                        SetAssign(cls, nextVal)
                        SendAssign(cls)
                    end
                    AUI:RefreshBuffWindow(); AUI:UpdateBuffBar()
                end)
            else
                local on = GetAssign(cls)[rd.def.key]
                cell.icon:SetTexture(SpellIcon(rd.def.group or rd.def.normal))
                cell.icon:SetDesaturated(not on)
                cell.icon:SetAlpha(on and 1 or 0.35)
                cell:SetBackdropBorderColor(on and 0.2 or 0.3, on and 0.9 or 0.3, on and 0.3 or 0.3)
                cell:SetScript("OnClick", function()
                    if InCombatLockdown() then return end
                    local copy = {}
                    for k, v in pairs(GetAssign(cls)) do copy[k] = v end
                    copy[rd.def.key] = not on or nil
                    SetAssign(cls, copy)
                    AUI:RefreshBuffWindow(); AUI:UpdateBuffBar()
                end)
            end
        end

        -- Alle Klassen (Paladin: nur in der eigenen Zeile, klappt nach unten aus)
        if not rd.pally or mine then
            local cell = Cell()
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", Win, "TOPLEFT", allX, y)
            cell:SetBackdropBorderColor(1, 0.82, 0)
            if rd.pally then
                cell.icon:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
                cell.icon:SetTexCoord(0, 1, 0, 1)
                cell:SetScript("OnClick", function(self)
                    if InCombatLockdown() then return end
                    local fl = Win.flyout
                    if not fl then
                        fl = CreateFrame("Frame", nil, Win, "BackdropTemplate")
                        fl:SetTemplate("Transparent")
                        fl:SetFrameLevel(Win:GetFrameLevel() + 20)
                        fl.btns = {}
                        Win.flyout = fl
                    end
                    if fl:IsShown() and fl.owner == self then fl:Hide() return end
                    fl.owner = self
                    for _, b in ipairs(fl.btns) do b:Hide() end
                    local n = 0
                    for _, bdef in ipairs(MY_BUFFS) do
                        if Known(bdef.normal) then
                            n = n + 1
                            local b = fl.btns[n] or CellButton(fl, size)
                            fl.btns[n] = b
                            b:ClearAllPoints()
                            b:SetPoint("TOP", fl, "TOP", 0, -4 - (n - 1) * (size + 4))
                            b.icon:SetTexture(SpellIcon(bdef.group or bdef.normal))
                            b:SetBackdropBorderColor(1, 0.82, 0)
                            b:SetScript("OnClick", function()
                                for _, cls in ipairs(CLASS_ORDER) do SetAssign(cls, bdef.key) end
                                Send("MASSIGN " .. MyName() .. " " .. bdef.key)
                                fl:Hide()
                                AUI:RefreshBuffWindow(); AUI:UpdateBuffBar()
                            end)
                            b:SetScript("OnEnter", function(btn)
                                GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                                GameTooltip:AddLine(SpellName(bdef.normal) or "?", 1, 1, 1)
                                GameTooltip:AddLine(L["Assign to all classes"], 1, 0.82, 0)
                                GameTooltip:Show()
                            end)
                            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                            b:Show()
                        end
                    end
                    fl:SetSize(size + 8, math.max(1, n) * (size + 4) + 4)
                    fl:ClearAllPoints()
                    fl:SetPoint("TOP", self, "BOTTOM", 0, -2)
                    fl:Show()
                end)
                cell:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(L["All classes"], 1, 1, 1)
                    GameTooltip:AddLine(L["Choose one blessing for all classes"], 1, 0.82, 0)
                    GameTooltip:Show()
                end)
            else
                local bdef = rd.def
                cell.icon:SetTexture(SpellIcon(bdef.group or bdef.normal))
                cell:SetScript("OnClick", function(_, btn)
                    if InCombatLockdown() then return end
                    for _, cls in ipairs(CLASS_ORDER) do
                        local copy = {}
                        for k, v in pairs(GetAssign(cls)) do copy[k] = v end
                        copy[bdef.key] = (btn ~= "RightButton") or nil
                        SetAssign(cls, copy)
                    end
                    AUI:RefreshBuffWindow(); AUI:UpdateBuffBar()
                end)
                cell:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:AddLine(SpellName(bdef.normal) or "?", 1, 1, 1)
                    GameTooltip:AddLine(L["Left: on for all - Right: off for all"], 1, 0.82, 0)
                    GameTooltip:Show()
                end)
            end
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
    end

    Win.hint:SetWidth(width - 24)
    local hintH = math.max(14, Win.hint:GetStringHeight() or 14)
    -- Platz unten fuer das Ausklapp-Menue der Segen
    local flyRoom = IS_PALADIN and 4 * (size + 4) or 0
    Win:SetSize(width, top + #rowsDef * (size + gap) + math.max(hintH + 24, flyRoom))
end

function AUI:ToggleBuffWindow()
    if not MY_BUFFS then
        print("|cff00ffd2A-UI:|r " .. L["Your class has no group buffs."])
        return
    end
    if InCombatLockdown() then
        print("|cffff0000A-UI:|r " .. L["The buff window cannot be opened in combat."])
        return
    end
    if not Win then Win = CreateWindow() end
    if Win:IsShown() then Win:Hide(); if Win.flyout then Win.flyout:Hide() end return end
    ScanRoster()
    if IS_PALADIN then Send("REQ"); SendSelf() end
    Win:Show()
    AUI:RefreshBuffWindow()
end

SLASH_AUIBUFFS1 = "/auibuffs"
SlashCmdList.AUIBUFFS = function(msg)
    if msg == "debug" then
        local db = DB()
        print("|cff00ffd2A-UI Buffs:|r Klasse " .. tostring(PLAYER_CLASS) .. ", Leiste " .. tostring(Bar and Bar:IsShown()))
        local id = RIGHTEOUS_FURY
        print(string.format("  Zorn %d: Name=%s, IsPlayerSpell=%s, Known=%s, Option=%s",
            id, tostring(SpellName(id)), tostring(IsPlayerSpell and IsPlayerSpell(id)), tostring(Known(id)), tostring(db.showFury)))
        local a = AuraDef(GetAura())
        print(string.format("  Aura: zugeteilt=%s (%s), Known=%s, Option=%s", tostring(GetAura()), tostring(a and SpellName(a.id)),
            tostring(a and Known(a.id)), tostring(db.showAura)))
        for _, sp in ipairs(SpecialList()) do print("  Sonderknopf: " .. sp.key .. " -> " .. tostring(SpellName(sp.spell))) end
        for key, b in pairs(special) do print("  Knopf " .. key .. ": sichtbar=" .. tostring(b:IsShown())) end
        print("  Zauberbuch-Namen: " .. (function() local n = 0 for _ in pairs(bookNames) do n = n + 1 end return n end)())
        return
    end
    AUI:ToggleBuffWindow()
end

-- Microbar-Knopf (wird von der Microbar eingebunden, wie "Alts")
if not _G["AUI_BuffsButton"] then
    local mb = CreateFrame("Button", "AUI_BuffsButton", E.UIParent)
    mb:RegisterForClicks("AnyUp")
    mb:SetScript("OnClick", function() AUI:ToggleBuffWindow() end)
end

-- ---------------------------------------------------------------------
-- Ereignisse
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
local throttle = 0
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UNIT_AURA")
pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, event, ...)
    if not MY_BUFFS then return end
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        CreateBar()
        ScanRoster(); LayoutBar(); AUI:UpdateBuffBar()
        if IS_PALADIN and IsInGroup() then C_Timer.After(3, function() Send("REQ"); SendSelf() end) end
        return
    end
    if event == "CHAT_MSG_ADDON" then OnAddonMessage(...) return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" and InCombatLockdown() then OnCombatCast(spellID) end
        return
    end
    if event == "GROUP_ROSTER_UPDATE" then
        ScanRoster(); LayoutBar()
        if IS_PALADIN then C_Timer.After(1, function() SendSelf(); SendAura() end) end
    elseif event == "SPELLS_CHANGED" then
        bookDirty = true
        LayoutBar()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingSecure then pendingSecure = false end
        LayoutBar()
        throttle = 0                    -- sofort neu lesen
    end
    -- Aura-Aenderungen gebuendelt verarbeiten
    if GetTime() - throttle > 0.3 then
        throttle = GetTime()
        AUI:UpdateBuffBar()
        if Win and Win:IsShown() and not InCombatLockdown() then AUI:RefreshBuffWindow() end
    end
end)

-- Restzeiten laufend aktualisieren (einmal pro Sekunde)
C_Timer.NewTicker(1, function()
    if Bar and Bar:IsShown() then
        UpdateGroupRange()
        AUI:UpdateBuffBar()
    end
end)

-- ---------------------------------------------------------------------
-- Optionen (A-UI -> Buffs)
-- ---------------------------------------------------------------------
local function InsertBuffOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    if not root or not root.args then return end
    root.args.buffs = {
        order = 60, type = "group", name = L["Buffs"],
        get = function(info) return DB()[info[#info]] end,
        set = function(info, v) DB()[info[#info]] = v; LayoutBar(); AUI:UpdateBuffBar() end,
        args = {
            info = { order = 0, type = "description", width = "full", name = L["BUFFS_INFO"] .. "\n" },
            enable = { order = 1, type = "toggle", name = L["Enable"] },
            hideSolo = { order = 2, type = "toggle", name = L["Hide when solo"] },
            hideOutOfRange = { order = 2.1, type = "toggle", name = L["Hide when no group member is in range"],
                desc = L["Fades the bar out while none of your group members is close enough to be buffed. Mouseover still shows it."] },
            orientation = { order = 3, type = "select", name = L["Orientation"],
                values = function() return { HORIZONTAL = L["Horizontal"], VERTICAL = L["Vertical"] } end },
            size = { order = 4, type = "range", name = L["Button size"], min = 20, max = 60, step = 1 },
            spacing = { order = 5, type = "range", name = L["Spacing"], min = 0, max = 20, step = 1 },
            warnGroup = { order = 6, type = "group", inline = true, name = L["Expiry warning"],
                args = {
                    warn = { order = 1, type = "range", name = L["Warn before expiry (seconds)"], min = 30, max = 120, step = 5,
                        desc = L["How many seconds before a buff runs out the warning appears (and the timer turns yellow)."] },
                    warnChat = { order = 2, type = "toggle", name = L["Chat message"] },
                    warnRaid = { order = 3, type = "toggle", name = L["Raid warning (screen center)"],
                        desc = L["Large message in the middle of the screen with the raid warning sound. Only visible to you."] },
                    warnGlow = { order = 4, type = "toggle", name = L["Button glow"],
                        desc = L["The button of the expiring buff glows on the buff bar until it is renewed."] },
                    warnTest = { order = 5, type = "execute", name = L["Test"],
                        func = function()
                            local b = buttons[1] or special.aura or special.fury
                            local msg = string.format(L["%s expires in %d sec."], L["Test"], DB().warn or 60)
                            if DB().warnChat then print("|cff00ffd2A-UI:|r |cffffd100" .. msg .. "|r") end
                            if DB().warnRaid and RaidNotice_AddMessage and RaidWarningFrame then
                                RaidNotice_AddMessage(RaidWarningFrame, msg, (ChatTypeInfo and ChatTypeInfo["RAID_WARNING"]) or { r = 1, g = 0.3, b = 0.1 })
                                if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
                            end
                            if DB().warnGlow and b and b:IsShown() then
                                Glow(b, true)
                                C_Timer.After(4, function() if not b.auiWarned then Glow(b, false) end end)
                            end
                        end },
                },
            },
            showAura = { order = 6.1, type = "toggle", name = L["Aura button (paladin)"],
                get = function() return DB().showAura ~= false end,
                hidden = function() return not IS_PALADIN end },
            showFury = { order = 6.2, type = "toggle", name = L["Righteous Fury button (paladin)"],
                desc = L["Reminder and recast for Righteous Fury, e.g. for tanking."],
                hidden = function() return not IS_PALADIN end },
            mageArmor = { order = 6.3, type = "select", name = L["Armor (mage)"],
                desc = L["Self buff shown in the bar with timer and expiry warning."],
                values = function()
                    local t = { none = L["None"] }
                    for _, a in ipairs(MAGE_ARMORS) do
                        local name = SpellName(a.ids[1])
                        if name and (a.key ~= "molten" or Known(a.ids[1])) then t[a.key] = name end
                    end
                    return t
                end,
                get = function() return DB().mageArmor or "mage" end,
                hidden = function() return not IS_MAGE end },
            mouseover = { order = 6.5, type = "toggle", name = L["Mouseover"],
                desc = L["Hide the bar and only show it while the mouse is over it."] },
            mouseoverAlpha = { order = 6.6, type = "range", name = L["Opacity without mouse"], min = 0, max = 1, step = 0.05, isPercent = true,
                disabled = function() return not DB().mouseover end },
            showMissing = { order = 6.7, type = "toggle", name = L["Show when a buff is missing"],
                desc = L["Keep the bar visible while any class is missing a buff (also aura and Righteous Fury)."],
                disabled = function() return not DB().mouseover end },
            open = { order = 7, type = "execute", name = L["Open assignments"], func = function() AUI:ToggleBuffWindow() end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiBuffOptionsHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertBuffOptions()
        end
        AUI.auiBuffOptionsHooked = true
    end
end
