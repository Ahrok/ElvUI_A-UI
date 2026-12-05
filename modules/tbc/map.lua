local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local isRetail = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)

-- =====================================================================
-- KARTEN-PINS DATENBANK (TBC CLASSIC)
-- Kategorien sind einzeln abwaehlbar (A-UI -> Weltkarte). Koordinaten aus Classic-/Forever-Quellen.
-- Fehlende Pins (Briefkaesten, Auktionatoren, Kampfmeister) koennen im Spiel mit /auipin gesetzt werden.
-- =====================================================================
local CATEGORIES = { 'professions', 'weapons', 'battlemasters', 'classes', 'services', 'mailboxes', 'auction' }
local CATEGORY_TITLES = {
    professions   = 'Professions',
    weapons       = 'Weapon Masters',
    librarians    = 'Librarians',
    battlemasters = 'Battlemasters',
    classes       = 'Class Trainers',
    mailboxes     = 'Mailboxes',
    auction       = 'Auction Houses',
    barbers       = 'Barbers',
    transmog      = 'Transmogrifiers',
    services      = 'Services',
}

-- Karten-IDs der Hauptstaedte (Classic Era)
local MAP = { stormwind = 1453, orgrimmar = 1454, ironforge = 1455, thunderbluff = 1456, darnassus = 1457, undercity = 1458,
              tirisfal = 1420, alterac = 1416 }
-- Forever kann je nach Karte auch die neueren Karten-IDs liefern: Pins zusaetzlich dort eintragen
local MAP_ALIAS = { [1453] = 84, [1454] = 85, [1455] = 87, [1456] = 88, [1457] = 89, [1458] = 90, [1420] = 18,
                    [111] = 1955, [110] = 1954 }   -- Shattrath / Silbermond (TBC-Classic-IDs)

local PROF_ICON = {
    Alchemy = "Interface\\Icons\\Trade_Alchemy", Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    Enchanting = "Interface\\Icons\\Trade_Engraving", Engineering = "Interface\\Icons\\Trade_Engineering",
    Herbalism = "Interface\\Icons\\Trade_Herbalism", Leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    Mining = "Interface\\Icons\\Trade_Mining", Skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    Tailoring = "Interface\\Icons\\Trade_Tailoring", Cooking = "Interface\\Icons\\INV_Misc_Food_15",
    ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", Fishing = "Interface\\Icons\\Trade_Fishing",
}
local ICON = {
    weapons = "Interface\\Icons\\Ability_DualWield",
    librarians = "Interface\\Icons\\INV_Misc_Book_09",
    battlemasters = "Interface\\Icons\\INV_BannerPVP_02",
    mailboxes = "Interface\\Icons\\INV_Letter_15",
    auction = "Interface\\Minimap\\Tracking\\Auctioneer",
    barbers = "Interface\\Icons\\INV_Misc_Comb_01",
    transmog = "Interface\\Icons\\INV_Chest_Cloth_04",
}

local function ClassName(token)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token
end

-- Eintrags-Helfer
local function Prof(x, y, prof, names)
    return { coords = { x = x / 100, y = y / 100 }, cat = 'professions', prof = prof, title = "|cff00ff00" .. L["PROF_" .. prof] .. "|r", desc = names, icon = PROF_ICON[prof] }
end
local function Weapon(x, y, names, skills)
    return { coords = { x = x / 100, y = y / 100 }, cat = 'weapons', title = "|cffffd100" .. L["Weapon Master"] .. "|r", desc = names .. (skills and ("\n|cffaaaaaa" .. skills .. "|r") or ""), icon = ICON.weapons }
end
local function Class(x, y, token, names)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    local hex = c and string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) or "ffffffff"
    local pin = { coords = { x = x / 100, y = y / 100 }, cat = 'classes', class = token, title = "|c" .. hex .. ClassName(token) .. "|r", desc = names,
                  icon = "Interface\\TargetingFrame\\UI-Classes-Circles" }
    local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
    if tc then pin.texCoord = tc end
    return pin
end
local function Barber(x, y, name)
    return { coords = { x = x / 100, y = y / 100 }, cat = 'barbers', title = "|cffff9bd0" .. L["Barber"] .. "|r", desc = name, icon = ICON.barbers }
end
local function Transmog(x, y, name)
    return { coords = { x = x / 100, y = y / 100 }, cat = 'transmog', title = "|cffc080ff" .. L["Transmogrifier"] .. "|r", desc = name, icon = ICON.transmog }
end
local function Librarian(x, y, name)
    return { coords = { x = x / 100, y = y / 100 }, cat = 'librarians', title = "|cff9d7bff" .. L["Librarian"] .. "|r", desc = name .. "\n|cffaaaaaa" .. L["Turn in library books for rewards."] .. "|r", icon = ICON.librarians }
end

local cityPins = {}

-- -----------------------------------------------------------------
-- UNTERSTADT (1458)
-- -----------------------------------------------------------------
cityPins[MAP.undercity] = {
    -- Berufe
    Prof(47.7, 73.0, "Alchemy",        "Doctor Herbert Halsey, Doctor Marsh, Doctor Martin Felben"),
    Prof(60.9, 30.4, "Blacksmithing",  "James Van Brunt, Basil Frye"),
    Prof(62.6, 61.4, "Enchanting",     "Lavinia Crowe, Malcomb Wynn"),
    Prof(75.6, 73.4, "Engineering",    "Franklin Lloyd, Graham Van Talen"),
    Prof(54.4, 49.7, "Herbalism",      "Martha Alliestar"),
    Prof(70.8, 57.4, "Leatherworking", "Arthur Moore, Dan Golthas"),
    Prof(56.0, 37.1, "Mining",         "Brom Killian"),
    Prof(71.0, 59.2, "Skinning",       "Killian Hagey"),
    Prof(70.3, 30.1, "Tailoring",      "Josef Gregorian, Victor Ward, Rhiannon Davis"),
    Prof(62.1, 45.1, "Cooking",        "Eunice Burch"),
    Prof(73.1, 55.3, "First Aid",      "Mary Edras"),
    Prof(81.1, 31.0, "Fishing",        "Armand Cromwell"),
    -- Waffenmeister
    Weapon(57.3, 32.8, "Archibald", L["Crossbows, daggers, one-handed swords, polearms"]),
    -- Klassenlehrer
    Class(85.3, 13.5, "MAGE",    "Anastasia Hartwell, Kaelystia Hatebringer, Pierce Shackleton\n" .. L["Portal trainer:"] .. " Lexington Mortaim"),
    Class(49.0, 17.0, "PRIEST",  "Aelthalyste, Father Lankester, Father Lazarus"),
    Class(84.7, 71.7, "ROGUE",   "Carolyn Ward, Gregory Charles, Miles Dexter"),
    Class(86.8, 15.6, "WARLOCK", "Kaal Soulreaper, Luther Pickman, Richard Kerwin\n" .. L["Demon trainer:"] .. " Martha Strain"),
    Class(47.9, 15.7, "WARRIOR", "Angela Curthas, Baltus Fowler, Christoph Walker"),
}


-- -----------------------------------------------------------------
-- WEITERE HAUPTSTAEDTE - Koordinaten aus WoW-Forever-Uebersichten (Warcraft Tavern, Icy Veins,
-- Warcraft Wiki). Stormwind nutzt in Forever die neuere Kartenaufteilung.
-- Einzelne Pins lassen sich im Spiel korrigieren: Rechtsklick auf den Pin.
-- -----------------------------------------------------------------
cityPins[MAP.orgrimmar] = {
    Prof(56.4, 33.8, "Alchemy",        "Yelmak, Whuut"),
    Prof(80.6, 23.6, "Blacksmithing",  "Saru Steelfury, Snarl, Ug'thok"),
    Prof(53.6, 38.2, "Enchanting",     "Jhag, Godan"),
    Prof(75.8, 25.0, "Engineering",    "Nogg, Thund, Roxxik"),
    Prof(55.6, 40.0, "Herbalism",      "Jandi"),
    Prof(62.8, 44.9, "Leatherworking", "Karolek, Kamari"),
    Prof(73.0, 27.0, "Mining",         "Makaru"),
    Prof(63.4, 45.6, "Skinning",       "Thuwd"),
    Prof(63.3, 49.8, "Tailoring",      "Magar, Snang"),
    Prof(57.4, 53.8, "Cooking",        "Zamja"),
    Prof(34.0, 84.3, "First Aid",      "Arnok"),
    Prof(69.7, 29.3, "Fishing",        "Lumak"),
    Weapon(81.4, 19.6, "Sayoc, Hanashi"),
    Class(80.0, 31.0, "WARRIOR", "Grezz Ragefist, Sorek, Zel'mak"),
    Class(66.8, 18.8, "HUNTER",  "Ormak Grimshot, Sian'dur, Xor'juul"),
    Class(43.2, 53.4, "ROGUE",   "Shenthul, Ormok, Gest"),
    Class(35.7, 87.5, "PRIEST",  "Ur'kyo, X'yera"),
    Class(38.6, 36.6, "SHAMAN",  "Kardris Dreamseeker, Sagorne Creststrider, Sian'tsu"),
    Class(38.7, 85.7, "MAGE",    "Pephredo, Enyo, Deino, Uthel'nay"),
    Class(48.4, 46.6, "WARLOCK", "Mirket, Zevrost, Grol'dar"),
}

cityPins[MAP.thunderbluff] = {
    Prof(46.6, 33.2, "Alchemy",        "Bena Winterhoof, Kray"),
    Prof(39.7, 55.5, "Blacksmithing",  "Karn Stonehoof, Thrag Stonehoof"),
    Prof(45.1, 38.3, "Enchanting",     "Teg Dawnstrider, Mot Dawnstrider"),
    Prof(49.7, 39.6, "Herbalism",      "Komin Winterhoof"),
    Prof(42.0, 42.9, "Leatherworking", "Una, Tarn, Mak"),
    Prof(34.5, 57.5, "Mining",         "Brek Stonehoof"),
    Prof(44.7, 43.3, "Skinning",       "Mooranta"),
    Prof(43.9, 44.7, "Tailoring",      "Tepa, Vhan"),
    Prof(51.0, 52.3, "Cooking",        "Aska Mistrunner"),
    Prof(29.2, 21.7, "First Aid",      "Pand Stonebinder"),
    Prof(56.4, 47.6, "Fishing",        "Kah Mistrunner"),
    Weapon(40.6, 62.6, "Ansekhwa"),
    Class(76.7, 28.3, "DRUID",   "Turak Runetotem, Sheal Runetotem, Kym Wildmane"),
    Class(58.3, 87.5, "HUNTER",  "Holt Thunderhorn, Kary Thunderhorn, Urek Thunderhorn"),
    Class(57.7, 87.2, "WARRIOR", "Torm Ragetotem, Sark Ragetotem, Ker Ragetotem"),
    Class(23.5, 20.0, "SHAMAN",  "Siln Skychaser, Tigor Skychaser, Beram Skychaser"),
    Class(25.4, 20.0, "PRIEST",  "Miles Welsh, Father Cobb, Malakai Cross"),
    Class(24.6, 17.7, "MAGE",    "Ursyn Ghull, Thurston Xane, Archmage Shymm"),
    Class(39.6, 65.6, "ROGUE",   "Boarton Shadetotem"),
}


cityPins[MAP.ironforge] = {
    Prof(67.1, 54.2, "Alchemy",        "Vosur Brakthel, Tally Berryfizz"),
    Prof(51.6, 42.4, "Blacksmithing",  "Bengus Deepforge, Rotgath Stonebeard, Groum Stonebeard"),
    Prof(60.4, 45.2, "Enchanting",     "Gimble Thistlefuzz, Thonys Pillarstone"),
    Prof(68.4, 44.6, "Engineering",    "Springspindle Fizzlegear, Trixie Quikswitch, Jemma Quikswitch"),
    Prof(55.6, 58.0, "Herbalism",      "Reyna Stonebranch"),
    Prof(39.7, 33.6, "Leatherworking", "Fimble Finespindle, Gretta Finespindle"),
    Prof(50.3, 28.0, "Mining",         "Geofram Bouldertoe"),
    Prof(39.6, 32.8, "Skinning",       "Balthus Stoneflayer"),
    Prof(44.0, 29.6, "Tailoring",      "Jormund Stonebrow, Uthrar Threx"),
    Prof(60.4, 38.1, "Cooking",        "Daryl Riknussun"),
    Prof(54.8, 58.6, "First Aid",      "Nissa Firestone"),
    Prof(48.5, 6.2,  "Fishing",        "Grimnur Stonebrand"),
    Weapon(61.2, 89.6, "Buliwyf Stonehand"),
    Class(67.0, 88.0, "WARRIOR", "Bilban Tosslespanner, Kelstrum Stonebreaker, Kelv Sternhammer"),
    Class(24.2, 6.0,  "PALADIN", "Brandur Ironhammer, Beldruk Doombrow, Valgar Highforge"),
    Class(25.2, 9.4,  "PRIEST",  "Theodrus Frostbeard, High Priest Rohan, Braenna Flintcrag, Toldren Deepiron"),
    Class(70.6, 84.6, "HUNTER",  "Olmin Burningbeard, Daera Brightspear, Regnus Thundergranite"),
    Class(52.0, 14.4, "ROGUE",   "Fenthwick, Hulfdan Blackbeard, Ormyr Flinteye"),
    Class(26.8, 7.8,  "MAGE",    "Bink, Dink, Juli Stormkettle, Nittlebur Sparkfizzle"),
    Class(50.6, 6.8,  "WARLOCK", "Alexander Calder, Briarthorn, Thistleheart"),
}

cityPins[MAP.darnassus] = {
    Prof(55.5, 23.1, "Alchemy",        "Ainethil, Sylvanna Forestmoon, Milla Fairancora"),
    Prof(58.6, 13.6, "Enchanting",     "Taladan, Lalina Summermoon"),
    Prof(47.9, 68.6, "Herbalism",      "Firodren Mooncaller"),
    Prof(64.6, 21.5, "Leatherworking", "Telonis, Faldron, Darianna"),
    Prof(64.2, 21.7, "Skinning",       "Eladriel"),
    Prof(62.6, 22.6, "Tailoring",      "Me'lynn, Trianna"),
    Prof(48.9, 21.3, "Cooking",        "Alegorn"),
    Prof(51.5, 13.7, "First Aid",      "Dannelor"),
    Prof(47.5, 56.5, "Fishing",        "Astaia"),
    Weapon(57.6, 46.6, "Ilyenia Moonfire"),
    Class(34.5, 8.2,  "DRUID",   "Mathrengyl Bearwalker, Denatharion, Fylerian Nightwing"),
    Class(40.6, 7.7,  "HUNTER",  "Jeen'ra Nightrunner, Jocaste, Dorion"),
    Class(38.9, 81.4, "PRIEST",  "Jandria, Astarii Starseeker, Priestess Alathea, Lariia"),
    Class(37.0, 22.0, "ROGUE",   "Syurna, Anishar, Erion Shadewhisper"),
    Class(58.4, 35.2, "WARRIOR", "Arias'ta Bladesinger, Darnath Bladesinger, Sildanair"),
}




-- Scherbenwelt-Staedte (Dienste und Berufe)
cityPins[111] = {
        -- Banken & Gasthäuser
        { cat = 'services', coords = { x = 0.3812, y = 0.3955 }, title = "|cffffd100" .. L["Aldor Bank"] .. "|r", desc = L["Bank in the Aldor Rise"], icon = "Interface\\Minimap\\Tracking\\Banker" },
        { cat = 'services', coords = { x = 0.5732, y = 0.6310 }, title = "|cffffd100" .. L["Scryer Bank"] .. "|r", desc = L["Bank on the Scryer's Tier"], icon = "Interface\\Minimap\\Tracking\\Banker" },
        { cat = 'services', coords = { x = 0.2810, y = 0.4850 }, title = "|cffffd100" .. L["Aldor Inn"] .. "|r", desc = L["Aldor Inn"], icon = "Interface\\Minimap\\Tracking\\Innkeeper" },
        { cat = 'services', coords = { x = 0.5620, y = 0.8160 }, title = "|cffffd100" .. L["Scryer Inn"] .. "|r", desc = L["Scryer Inn"], icon = "Interface\\Minimap\\Tracking\\Innkeeper" },
        
        -- Flugmeister & Portale
        { cat = 'services', coords = { x = 0.6405, y = 0.4285 }, title = "|cffffbc00" .. L["Flight Master"] .. "|r", desc = L["Shattrath flight master"], icon = "Interface\\Minimap\\Tracking\\FlightMaster" },
        { cat = 'services', coords = { x = 0.5400, y = 0.4500 }, title = "|cff00ffd2" .. L["Capital City Portals (Center)"] .. "|r", desc = L["Portals to Orgrimmar, Stormwind, etc."], icon = "Interface\\Icons\\Spell_Arcane_PortalDalaran" },
        
        -- Berufe / Reagenzien
        { cat = 'professions', coords = { x = 0.6720, y = 0.6750 }, title = "|cff00ff00" .. L["Alchemy Lab"] .. "|r", desc = L["Scryer alchemy lab"], icon = "Interface\\Icons\\Trade_Alchemy" },
        { cat = 'professions', coords = { x = 0.3650, y = 0.4730 }, title = "|cff00ff00" .. L["Blacksmithing / Mining (Aldor)"] .. "|r", desc = L["Forge & anvil"], icon = "Interface\\Icons\\Trade_BlackSmithing" },
        { cat = 'professions', coords = { x = 0.4350, y = 0.9050 }, title = "|cff00ff00" .. L["Jewelcrafting (Lower City)"] .. "|r", desc = L["Jewelcrafters & recipes"], icon = "Interface\\Icons\\INV_Misc_Gem_01" },
        { cat = 'professions', coords = { x = 0.6650, y = 0.1650 }, title = "|cff00ff00" .. L["Leatherworking & Skinning"] .. "|r", desc = L["Leatherworkers in the north"], icon = "Interface\\Icons\\Trade_LeatherWorking" },
    }

    -- -----------------------------------------------------------------
    -- TBC CLASSIC: SILBERMOND (MAP-ID: 110)
    -- -----------------------------------------------------------------
cityPins[110] = {
        { cat = 'services', coords = { x = 0.6750, y = 0.7250 }, title = "|cffffd100" .. L["Bank of Silvermoon"] .. "|r", desc = L["Royal bank"], icon = "Interface\\Minimap\\Tracking\\Banker" },
        { cat = 'services', coords = { x = 0.5420, y = 0.7100 }, title = "|cffffd100" .. L["Auction House (Bazaar)"] .. "|r", desc = L["Auction house at the bazaar"], icon = "Interface\\Minimap\\Tracking\\Auctioneer" },
        { cat = 'services', coords = { x = 0.6720, y = 0.5150 }, title = "|cffffd100" .. L["Wayfarer's Rest Inn"] .. "|r", desc = L["Inn at the bazaar"], icon = "Interface\\Minimap\\Tracking\\Innkeeper" },
        { cat = 'services', coords = { x = 0.5430, y = 0.5080 }, title = "|cffffbc00" .. L["Flight Master"] .. "|r", desc = L["Dragonhawks & flight paths"], icon = "Interface\\Minimap\\Tracking\\FlightMaster" },
        { cat = 'services', coords = { x = 0.4850, y = 0.4650 }, title = "|cff00ffd2" .. L["Orb of Translocation (Undercity)"] .. "|r", desc = L["Teleport to Undercity"], icon = "Interface\\Icons\\Spell_Arcane_PortalDalaran" },
        
        -- Berufe
        { cat = 'professions', coords = { x = 0.5350, y = 0.3250 }, title = "|cff00ff00" .. L["Alchemy & Herbalism"] .. "|r", desc = L["Magister's quarter"], icon = "Interface\\Icons\\Trade_Alchemy" },
        { cat = 'professions', coords = { x = 0.7950, y = 0.4050 }, title = "|cff00ff00" .. L["Blacksmithing & Mining"] .. "|r", desc = L["Artisans' quarter"], icon = "Interface\\Icons\\Trade_BlackSmithing" },
        { cat = 'professions', coords = { x = 0.5620, y = 0.5650 }, title = "|cff00ff00" .. L["Enchanting"] .. "|r", desc = L["Bazaar"], icon = "Interface\\Icons\\Trade_Engraving" },
        { cat = 'professions', coords = { x = 0.8520, y = 0.8050 }, title = "|cff00ff00" .. L["Engineering"] .. "|r", desc = L["Artisans' alley"], icon = "Interface\\Icons\\Trade_Engineering" },
        { cat = 'professions', coords = { x = 0.5950, y = 0.6450 }, title = "|cff00ff00" .. L["Jewelcrafting"] .. "|r", desc = L["Royal jeweler"], icon = "Interface\\Icons\\INV_Misc_Gem_01" },
        { cat = 'professions', coords = { x = 0.7020, y = 0.6550 }, title = "|cff00ff00" .. L["Tailoring & Leatherworking"] .. "|r", desc = L["Bazaar / artisans"], icon = "Interface\\Icons\\Trade_Tailoring" },
    }

for from, to in pairs(MAP_ALIAS) do
    if cityPins[from] and not cityPins[to] then cityPins[to] = cityPins[from] end
end

-- Eigene Pins (per /auipin gesetzt), kontoweit gespeichert
local function CustomPins()
    E.global.AUI = E.global.AUI or {}
    E.global.AUI.customMapPins = E.global.AUI.customMapPins or {}
    return E.global.AUI.customMapPins
end

-- Aenderungen an festen Pins (verschoben/ausgeblendet), kontoweit: [mapID][Schluessel] = { hidden | x, y }
local function Overrides(mapID)
    E.global.AUI = E.global.AUI or {}
    E.global.AUI.mapPinOverrides = E.global.AUI.mapPinOverrides or {}
    local o = E.global.AUI.mapPinOverrides
    if mapID then o[mapID] = o[mapID] or {}; return o[mapID] end
    return o
end
local function PinKey(p) return string.format('%s|%.4f|%.4f', p.cat or '?', p.coords.x, p.coords.y) end

-- Filter: nur eigene Klasse / nur gelernte Berufe
local function MapDB() return (E.db.AUI and E.db.AUI.map) or {} end
local learnedProfs, learnedTime = {}, 0
local function LearnedProfessions()
    if GetTime() - learnedTime < 5 then return learnedProfs end
    learnedTime = GetTime()
    wipe(learnedProfs)
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader = GetSkillLineInfo(i)
            if name and not isHeader then learnedProfs[name:lower()] = true end
        end
    end
    if GetProfessions and GetProfessionInfo then
        for _, idx in ipairs({ GetProfessions() }) do
            if idx then local n = GetProfessionInfo(idx); if n then learnedProfs[n:lower()] = true end end
        end
    end
    return learnedProfs
end

local function PassesFilter(p)
    local db = MapDB()
    if p.class and db.onlyOwnClass then
        local _, my = UnitClass('player')
        if p.class ~= my then return false end
    end
    if p.prof and db.onlyLearnedProfs then
        local name = L['PROF_' .. p.prof]
        if not (name and LearnedProfessions()[name:lower()]) then return false end
    end
    return true
end

local function CategoryEnabled(cat)
    local db = E.db.AUI and E.db.AUI.map
    if not db then return true end
    db.categories = db.categories or {}
    if db.categories[cat] == nil then db.categories[cat] = true end
    return db.categories[cat]
end

-- =====================================================================
-- MAP PIN MIXIN LOGIK
-- =====================================================================
AUI_MapPinMixin = CreateFromMixins(MapCanvasPinMixin)

function AUI_MapPinMixin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_VIGNETTE")
    
    if not self.Texture then
        self.Texture = self:CreateTexture(nil, "ARTWORK")
        self.Texture:SetAllPoints()
    end
    
    self:SetScript("OnEnter", function(self)
        if not self.pinData then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.pinData.title)
        if self.pinData.desc then
            GameTooltip:AddLine(self.pinData.desc, 1, 1, 1, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Click to Track"], 0, 1, 0.8)
        GameTooltip:AddLine(L["Right-click: move, hide or edit"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    
    self:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    
    self:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:OnPinClick()
        elseif button == "RightButton" and AUI.MapPinMenu then
            AUI.MapPinMenu(self)
        end
    end)
end

function AUI_MapPinMixin:OnPinClick()
    local data = self.pinData
    if not data or not self.owningMap then return end
    
    local mapID = self.owningMap:GetMapID()
    if not mapID then return end
    
    -- 1. Visueller Ping
    if self.owningMap.TriggerEvent then
        pcall(function() self.owningMap:TriggerEvent("PingMap", data.coords.x, data.coords.y) end)
    end
    
    -- 2. Blizzard Waypoint System (falls unterstützt)
    if UiMapPoint and UiMapPoint.CreateFromCoordinates and C_Map and C_Map.SetUserWaypoint then
        pcall(function()
            local uiMapPoint = UiMapPoint.CreateFromCoordinates(mapID, data.coords.x, data.coords.y)
            C_Map.SetUserWaypoint(uiMapPoint)
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
    end
    
    -- 3. TomTom Integration
    if _G.TomTom and _G.TomTom.AddWaypoint then
        if self.lastTomTom and _G.TomTom.RemoveWaypoint then 
            _G.TomTom:RemoveWaypoint(self.lastTomTom) 
        end
        
        self.lastTomTom = _G.TomTom:AddWaypoint(mapID, data.coords.x, data.coords.y, {
            title = data.title,
            persistent = false,
            minimap = true,
            world = true
        })
    end
    
    -- 4. Chat Info
    E:Print(string.format("|cff00ffd2A-UI:|r %s: %s", L["Tracking"], data.title))
end

function AUI_MapPinMixin:OnAcquired(pinData, map)
    self.owningMap = map
    self.pinData = pinData
    self:SetPosition(pinData.coords.x, pinData.coords.y)
    
    local db = E.db.AUI and E.db.AUI.map
    local size = (db and db.pinSize) or 12
    local minScale = (db and db.pinScaleMin) or 1
    local maxScale = (db and db.pinScaleMax) or 1
    
    self:SetSize(size, size)
    self:SetScalingLimits(1, minScale, maxScale)
    
    if pinData.icon then
        self.Texture:SetTexture(pinData.icon)
        local tc = pinData.texCoord
        if tc then self.Texture:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) else self.Texture:SetTexCoord(0, 1, 0, 1) end
    else
        self.Texture:SetTexture("Interface\\Minimap\\POIIcons")
        self.Texture:SetTexCoord(0.43, 0.5, 0.71, 0.78)
    end
    
    self:Show()
    self:ApplyCurrentScale()
end

-- =====================================================================
-- DATA PROVIDER
-- =====================================================================
AUI_MapDataProviderMixin = CreateFromMixins(MapCanvasDataProviderMixin)

function AUI_MapDataProviderMixin:OnAdded(mapCanvas)
    MapCanvasDataProviderMixin.OnAdded(self, mapCanvas)
    self.privatePool = CreateFramePool("Frame", mapCanvas:GetCanvas(), "BackdropTemplate")
    self.activePins = {}
    AUI.mapProvider = self
end

function AUI_MapDataProviderMixin:RemoveAllData()
    if self.privatePool then self.privatePool:ReleaseAll() end
    wipe(self.activePins)
end

function AUI_MapDataProviderMixin:RefreshAllData(hasValidMapPOI)
    self:RemoveAllData()
    if not E.db.AUI or not E.db.AUI.map or not E.db.AUI.map.enablePins then return end
    
    local map = self:GetMap()
    if not map then return end
    local currentMapID = map:GetMapID()
    
    local function add(pinData)
        if pinData.cat and not CategoryEnabled(pinData.cat) then return end
        if not PassesFilter(pinData) then return end
        pinData.mapID = currentMapID
        local pin, isNew = self.privatePool:Acquire()
        if isNew then
            Mixin(pin, AUI_MapPinMixin)
            pin:OnLoad()
        end
        pin:OnAcquired(pinData, map)
        self.activePins[pin] = true
    end
    if currentMapID and cityPins[currentMapID] then
        local ov = Overrides(currentMapID)
        for _, base in ipairs(cityPins[currentMapID]) do
            local key = PinKey(base)
            local o = ov[key]
            if not (o and o.hidden) then
                local pinData = base
                if o and o.x then
                    pinData = setmetatable({ coords = { x = o.x, y = o.y }, moved = true }, { __index = base })
                end
                pinData.key = key
                add(pinData)
            end
        end
    end
    local custom = currentMapID and CustomPins()[currentMapID]
    if custom then
        for _, c in ipairs(custom) do
            add({ coords = { x = c.x, y = c.y }, cat = c.cat, custom = c,
                  title = "|cffffd100" .. (c.title ~= "" and c.title or L[CATEGORY_TITLES[c.cat] or c.cat]) .. "|r",
                  desc = "|cffaaaaaa" .. L["Own pin"] .. "|r",
                  icon = ICON[c.cat] or PROF_ICON[c.title] or "Interface\\Minimap\\POIIcons" })
        end
    end
end

function AUI_MapDataProviderMixin:OnCanvasScaleChanged()
    for pin in pairs(self.activePins) do
        pin:ApplyCurrentScale()
    end
end

function AUI:RefreshMapPins()
    if AUI.mapProvider then AUI.mapProvider:RefreshAllData() end
end

-- =====================================================================
-- PINS IM SPIEL VERWALTEN
--   Rechtsklick auf einen Pin: verschieben, ausblenden/zuruecksetzen (feste Pins) bzw.
--                              umbenennen, verschieben, loeschen (eigene Pins)
--   Alt + Linksklick auf die Karte: eigenen Pin an dieser Stelle setzen
-- =====================================================================
local menu, pendingMove

local function MapCursor()
    local map = WorldMapFrame
    if not map then return nil end
    for _, obj in ipairs({ map, map.ScrollContainer }) do
        if obj and obj.GetNormalizedCursorPosition then
            local ok, x, y = pcall(obj.GetNormalizedCursorPosition, obj)
            if ok and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
        end
    end
end

local function ShowMenu(items)
    if not menu then
        menu = CreateFrame('Frame', 'AUI_MapPinMenu', UIParent, 'BackdropTemplate')
        if menu.SetTemplate then menu:SetTemplate('Transparent') end
        menu:SetFrameStrata('TOOLTIP')
        menu:EnableMouse(true)
        menu:SetClampedToScreen(true)
        menu.rows = {}
        menu:Hide()
        tinsert(UISpecialFrames, 'AUI_MapPinMenu')
        menu:SetScript('OnUpdate', function(self, el)
            if self:IsMouseOver() then self.away = 0 return end
            self.away = (self.away or 0) + el
            if self.away > 1.5 then self:Hide() end
        end)
    end
    local w, y = 160, -4
    for i, it in ipairs(items) do
        local b = menu.rows[i]
        if not b then
            b = CreateFrame('Button', nil, menu)
            b:SetHeight(18)
            b.hl = b:CreateTexture(nil, 'HIGHLIGHT'); b.hl:SetAllPoints(b); b.hl:SetColorTexture(0, 1, 0.82, 0.15)
            b.text = b:CreateFontString(nil, 'OVERLAY')
            b.text:FontTemplate(nil, 12, 'OUTLINE')
            b.text:SetPoint('LEFT', 8, 0)
            menu.rows[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint('TOPLEFT', menu, 'TOPLEFT', 4, y)
        b:SetPoint('RIGHT', menu, 'RIGHT', -4, 0)
        if it.title then
            b.text:SetText('|cffffd100' .. it.text .. '|r'); b:EnableMouse(false); b.hl:SetAlpha(0)
        else
            b.text:SetText(it.text); b:EnableMouse(true); b.hl:SetAlpha(1)
            b:SetScript('OnClick', function() menu:Hide(); it.func() end)
        end
        b:Show()
        w = math.max(w, b.text:GetStringWidth() + 24)
        y = y - 18
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(w, -y + 4)
    local x, cy = GetCursorPosition()
    local sc = UIParent:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', x / sc + 4, cy / sc - 4)
    menu.away = 0
    menu:Show()
end

StaticPopupDialogs['AUI_MAPPIN_NAME'] = {
    text = '%s', button1 = OKAY, button2 = CANCEL, hasEditBox = true, maxLetters = 60,
    OnShow = function(self, d)
        local e = self.editBox or self.EditBox
        if e then e:SetText(d and d.default or ''); e:HighlightText() end
    end,
    OnAccept = function(self, d)
        local e = self.editBox or self.EditBox
        if d and d.cb then d.cb(e and e:GetText() or '') end
    end,
    EditBoxOnEnterPressed = function(self)
        local p = self:GetParent()
        if p.data and p.data.cb then p.data.cb(self:GetText()) end
        p:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function AskName(title, default, cb)
    local dlg = StaticPopup_Show('AUI_MAPPIN_NAME', title)
    if dlg then dlg.data = { default = default, cb = cb } end
end

-- Kontextmenue eines Pins
function AUI.MapPinMenu(pin)
    local d = pin.pinData
    if not d then return end
    local mapID = d.mapID or (pin.owningMap and pin.owningMap:GetMapID())
    local items = { { title = true, text = (d.title or '?'):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '') } }
    items[#items + 1] = { text = L['Move'], func = function()
        pendingMove = { data = d, mapID = mapID }
        E:Print('|cff00ffd2A-UI:|r ' .. L['Click the new position on the map (right-click cancels).'])
    end }
    if type(d.custom) == 'table' then
        items[#items + 1] = { text = L['Rename'], func = function()
            AskName(L['Name of the pin:'], d.custom.title or '', function(t) d.custom.title = t; AUI:RefreshMapPins() end)
        end }
        items[#items + 1] = { text = '|cffff5050' .. L['Delete'] .. '|r', func = function()
            local list = CustomPins()[mapID]
            for i, c in ipairs(list or {}) do if c == d.custom then table.remove(list, i) break end end
            AUI:RefreshMapPins()
        end }
    elseif d.key and mapID then
        items[#items + 1] = { text = L['Hide'], func = function()
            Overrides(mapID)[d.key] = { hidden = true }
            AUI:RefreshMapPins()
        end }
        if d.moved then
            items[#items + 1] = { text = L['Reset position'], func = function()
                Overrides(mapID)[d.key] = nil
                AUI:RefreshMapPins()
            end }
        end
    end
    ShowMenu(items)
end

-- Klicks auf die Karte: Verschieben abschliessen bzw. Alt+Linksklick = neuer Pin
local function OnMapClick(_, button)
    if pendingMove then
        if button == 'RightButton' then pendingMove = nil; E:Print('|cff00ffd2A-UI:|r ' .. L['Cancelled.']) return end
        if button ~= 'LeftButton' then return end
        local x, y = MapCursor()
        local pm = pendingMove
        pendingMove = nil
        if not x then return end
        if type(pm.data.custom) == 'table' then
            pm.data.custom.x, pm.data.custom.y = x, y
        elseif pm.data.key and pm.mapID then
            Overrides(pm.mapID)[pm.data.key] = { x = x, y = y }
        end
        AUI:RefreshMapPins()
        return
    end
    if button == 'LeftButton' and IsAltKeyDown() then
        local x, y = MapCursor()
        local mapID = WorldMapFrame and WorldMapFrame:GetMapID()
        if not (x and mapID) then return end
        local items = { { title = true, text = L['New pin here'] } }
        for _, cat in ipairs(CATEGORIES) do
            items[#items + 1] = { text = L[CATEGORY_TITLES[cat]], func = function()
                AskName(L['Name of the pin:'], '', function(t)
                    local all = CustomPins()
                    all[mapID] = all[mapID] or {}
                    table.insert(all[mapID], { x = x, y = y, cat = cat, title = t or '' })
                    AUI:RefreshMapPins()
                end)
            end }
        end
        ShowMenu(items)
    end
end

-- Ausgeblendete/verschobene feste Pins zuruecksetzen (alle Karten)
function AUI:ResetMapPinOverrides()
    wipe(Overrides())
    self:RefreshMapPins()
end

do
    local hooked = false
    local function Hook()
        if hooked or not WorldMapFrame then return end
        local sc = WorldMapFrame.ScrollContainer
        if sc and sc.HookScript then
            sc:HookScript('OnMouseUp', OnMapClick)
            hooked = true
        end
    end
    Hook()
    if not hooked then
        local f = CreateFrame('Frame')
        f:RegisterEvent('PLAYER_LOGIN')
        f:RegisterEvent('ADDON_LOADED')
        f:SetScript('OnEvent', Hook)
    end
end

-- =====================================================================
-- EIGENE PINS: /auipin <kategorie> [name]   |   /auipin del   |   /auipin list
-- Kategorien: mail, ah, bg, prof, weapon, class, lib
-- =====================================================================
local CAT_ALIAS = { barber = 'barbers', tmog = 'transmog', transmog = 'transmog', mail = 'mailboxes', ah = 'auction', auction = 'auction', bg = 'battlemasters', pvp = 'battlemasters',
                    prof = 'professions', weapon = 'weapons', class = 'classes', lib = 'librarians', mailbox = 'mailboxes' }

local function PlayerPos()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    return mapID, x, y
end

SLASH_AUIPIN1 = "/auipin"
SlashCmdList.AUIPIN = function(msg)
    msg = msg or ""
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    local mapID, x, y = PlayerPos()
    if cmd == "list" then
        local list = mapID and CustomPins()[mapID] or {}
        E:Print(string.format("|cff00ffd2A-UI:|r %d %s", #list, L["own pins on this map"]))
        for i, c in ipairs(list) do E:Print(string.format("  %d. %s %s (%.1f, %.1f)", i, c.cat, c.title or "", c.x * 100, c.y * 100)) end
        return
    end
    if not mapID or not x then E:Print("|cff00ffd2A-UI:|r " .. L["No position available here."]) return end
    if cmd == "del" or cmd == "delete" then
        local list = CustomPins()[mapID]
        if not list or #list == 0 then E:Print("|cff00ffd2A-UI:|r " .. L["No own pins on this map."]) return end
        local best, bestD
        for i, c in ipairs(list) do
            local d = (c.x - x) ^ 2 + (c.y - y) ^ 2
            if not bestD or d < bestD then best, bestD = i, d end
        end
        local removed = table.remove(list, best)
        E:Print(string.format("|cff00ffd2A-UI:|r %s: %s (%.1f, %.1f)", L["Pin removed"], removed.cat, removed.x * 100, removed.y * 100))
        AUI:RefreshMapPins()
        return
    end
    local cat = CAT_ALIAS[cmd]
    if not cat then
        E:Print("|cff00ffd2A-UI:|r /auipin mail | ah | bg | prof | weapon | class | lib | barber | tmog  [" .. L["Name"] .. "]   -   /auipin del   -   /auipin list")
        return
    end
    local all = CustomPins()
    all[mapID] = all[mapID] or {}
    table.insert(all[mapID], { x = x, y = y, cat = cat, title = rest or "" })
    E:Print(string.format("|cff00ffd2A-UI:|r %s: %s (%.1f, %.1f)", L["Pin set"], L[CATEGORY_TITLES[cat]], x * 100, y * 100))
    AUI:RefreshMapPins()
end

-- Optionen: Kategorien ein-/ausblenden (A-UI -> Weltkarte)
local function InsertMapCategoryOptions()
    local grp = E.Options and E.Options.args and E.Options.args.AUI and E.Options.args.AUI.args and E.Options.args.AUI.args.map
    if not grp or not grp.args then return end
    local args = {
        info = { order = 0, type = "description", width = "full", name = L["MAPPINS_CATEGORY_INFO"] .. "\n" },
    }
    for i, cat in ipairs(CATEGORIES) do
        args[cat] = {
            order = i, type = "toggle", name = L[CATEGORY_TITLES[cat]],
            get = function() return CategoryEnabled(cat) end,
            set = function(_, v) E.db.AUI.map.categories[cat] = v; AUI:RefreshMapPins() end,
        }
    end
    grp.args.categories = {
        order = 10, type = "group", name = L["Pin categories"], guiInline = true,
        disabled = function() return not E.db.AUI.map.enablePins end,
        args = args,
    }
    grp.args.filters = {
        order = 11, type = "group", name = L["Filter"], guiInline = true,
        disabled = function() return not E.db.AUI.map.enablePins end,
        args = {
            onlyOwnClass = { order = 1, type = "toggle", name = L["Class trainers: only my class"],
                get = function() return E.db.AUI.map.onlyOwnClass end,
                set = function(_, v) E.db.AUI.map.onlyOwnClass = v; AUI:RefreshMapPins() end },
            onlyLearnedProfs = { order = 2, type = "toggle", name = L["Professions: only learned ones"],
                get = function() return E.db.AUI.map.onlyLearnedProfs end,
                set = function(_, v) E.db.AUI.map.onlyLearnedProfs = v; AUI:RefreshMapPins() end },
        },
    }
    grp.args.manage = {
        order = 12, type = "group", name = L["Manage pins"], guiInline = true,
        disabled = function() return not E.db.AUI.map.enablePins end,
        args = {
            info = { order = 1, type = "description", width = "full", name = L["MAPPINS_MANAGE_INFO"] },
            reset = { order = 2, type = "execute", name = L["Restore hidden/moved pins"],
                confirm = true, func = function() AUI:ResetMapPinOverrides() end },
        },
    }
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiMapCatHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            InsertMapCategoryOptions()
        end
        AUI.auiMapCatHooked = true
    end
end

local function InitializeMapModule()
    local dataProvider = CreateFromMixins(AUI_MapDataProviderMixin)
    if WorldMapFrame and WorldMapFrame.AddDataProvider then
        WorldMapFrame:AddDataProvider(dataProvider)
    end
end

hooksecurefunc(AUI, "Initialize", InitializeMapModule)