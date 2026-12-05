local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

local DelveTracker = CreateFrame("Frame")

-- =====================================================================
-- ENTWICKLER-MODUS (Schaltet den Tooltip-Spam im Chat stumm)
-- =====================================================================
local DEBUG_MODE = false

-- =====================================================================
-- 1. DIE MASTER-LISTE DER MIDNIGHT TIEFEN (Saison 1 & Saison 2 / 12.1.5)
-- =====================================================================
AUI.DelveMasterList = {
    -- Saison 1 (Grundspiel Midnight)
    { name = "Collegiate Calamity", zoneMapID = 2393, internalMapID = 2547, extraMapIDs = {2577, 2578}, widgetSetID = 1611 },
    { name = "The Grudge Pit", zoneMapID = 2413, internalMapID = 2510, widgetSetID = 1738 },
    { name = "Sunkiller Sanctum", zoneMapID = 2405, internalMapID = 2528, extraMapIDs = {2527, 2529}, widgetSetID = 1800 },
    { name = "Shadowguard Point", zoneMapID = 2405, internalMapID = 2506, widgetSetID = 1801 },
    { name = "Atal'Aman", zoneMapID = 2437, extraZoneMapIDs = {2395}, internalMapID = 2535, widgetSetID = 1802 },
    { name = "The Gulf of Memory", zoneMapID = 2413, internalMapID = 2505, widgetSetID = 1803 },
    { name = "The Shadow Enclave", zoneMapID = 2395, internalMapID = 2502, widgetSetID = 1804 },
    { name = "Twilight Crypts", zoneMapID = 2437, internalMapID = 2503, widgetSetID = 1805 },
    { name = "The Darkway", zoneMapID = 2393, internalMapID = 2525, widgetSetID = 1806 },
    { name = "Parhelion Plaza", zoneMapID = 2569, extraZoneMapIDs = {2424}, internalMapID = 2545, widgetSetID = 1799 },

    -- Saison 2 (Patch 12.1: Die Gewundene Insel / Fluch von Ula'tek)
    { name = "Gnarldor Isle", zoneMapID = 2512, internalMapID = 2635, widgetSetID = 0 },
    { name = "The Ring of Glory", zoneMapID = 2512, internalMapID = 2634, widgetSetID = 0 },
    { name = "Venomfall Deeps", zoneMapID = 2512, internalMapID = 2636, isNemesis = true, widgetSetID = 0 },

    -- Patch 12.1.5 (Mega-Tiefen-Labyrinth)
    { name = "The Labyrinth of Kindo'jan", zoneMapID = 2395, extraZoneMapIDs = {2512}, internalMapID = 2660, isLabyrinth = true, widgetSetID = 0 },
}

-- Namen in der Client-Sprache: Schluessel ist der englische Name, Uebersetzung kommt aus den Locales.
-- (Fuer deutsche Clients bleiben die Namen identisch zu frueher, gespeicherte Statistiken passen also weiter.)
for _, d in ipairs(AUI.DelveMasterList) do
    d.locName = L[d.name] or d.name
end

local MAX_NORMAL_ROWS = 14

-- Status "isCompleted" verhindert Endlos-Neustarts am Ende
local currentDelve = { isActive = false, name = "", tier = 1, startTime = 0, deaths = 0, started = false, isCompleted = false }
local fallbackTimer = 0

-- Ticket-System für das Looten
local PendingPin = nil
local ActiveMapLookup = nil
AUI.CurrentTab = "STATS"

local function BuildMapToDelve()
    local lookup = {}
    for _, d in ipairs(AUI.DelveMasterList) do
        if d.internalMapID and d.internalMapID > 0 then
            lookup[d.internalMapID] = d.locName
        end
        if d.extraMapIDs then
            for _, eID in ipairs(d.extraMapIDs) do
                if eID ~= d.zoneMapID then
                    lookup[eID] = d.locName
                end
            end
        end
        if AUI.DelveDB and AUI.DelveDB.DiscoveredMaps and AUI.DelveDB.DiscoveredMaps[d.locName] then
            for _, discID in ipairs(AUI.DelveDB.DiscoveredMaps[d.locName]) do
                lookup[discID] = d.locName
                d.internalMapID = d.internalMapID or discID
            end
        end
    end
    return lookup
end

-- =====================================================================
-- 2. DATENBANK INITIALISIEREN & AUTO-CLEANUP
-- =====================================================================
function AUI:InitDelveDatabase()
    if not _G["ElvUI_AUIDB"] then _G["ElvUI_AUIDB"] = {} end
    local DB = _G["ElvUI_AUIDB"]
    DB.Delves = DB.Delves or {}
    
    DB.Delves.TotalRuns = DB.Delves.TotalRuns or 0
    DB.Delves.TotalFails = DB.Delves.TotalFails or 0
    DB.Delves.TotalDeaths = DB.Delves.TotalDeaths or 0
    DB.Delves.TotalCurios = DB.Delves.TotalCurios or 0
    DB.Delves.TotalBanners = DB.Delves.TotalBanners or 0
    
    DB.Delves.RunsPerTier = DB.Delves.RunsPerTier or {}
    DB.Delves.DelveDetails = DB.Delves.DelveDetails or {}
    DB.Delves.RunsPerSpec = DB.Delves.RunsPerSpec or {}
    DB.Delves.RunsPerRole = DB.Delves.RunsPerRole or {}
    DB.Delves.RunsPerCharacter = DB.Delves.RunsPerCharacter or {}
    DB.Delves.BestTimes = DB.Delves.BestTimes or {}
    DB.Delves.LastFail = DB.Delves.LastFail or { delveName = "Keine", tier = 0, date = "-", charName = "-", spec = "-" }
    DB.Delves.History = DB.Delves.History or {}
    DB.Delves.MapPins = DB.Delves.MapPins or {}
    DB.Delves.StoryCache = DB.Delves.StoryCache or {}
    DB.Delves.DiscoveredMaps = DB.Delves.DiscoveredMaps or {}
    
    if DB.Delves.DelveDetails["Die Knardorinsel"] and not DB.Delves.DelveDetails["Knardorinsel"] then
        DB.Delves.DelveDetails["Knardorinsel"] = DB.Delves.DelveDetails["Die Knardorinsel"]
        DB.Delves.DelveDetails["Die Knardorinsel"] = nil
    end

    -- Charakterspezifische Datenbank
    DB.Delves.Characters = DB.Delves.Characters or {}
    local charKey = UnitName("player") .. "-" .. GetRealmName()
    DB.Delves.Characters[charKey] = DB.Delves.Characters[charKey] or {
        TotalRuns = DB.Delves.RunsPerCharacter[charKey] or 0, 
        TotalFails = 0, TotalDeaths = 0, TotalCurios = 0, TotalBanners = 0,
        RunsPerSpec = {}, RunsPerRole = {},
        LastPlayed = "-", DelveDetails = {}, BestTimes = {}
    }
    
    -- AUTO-CLEANUP
    if DB.Delves.LastFail and DB.Delves.LastFail.delveName == L["Sunkiller Sanctum"] and DB.Delves.LastFail.tier == 1 then
        DB.Delves.TotalFails = math.max(0, (DB.Delves.TotalFails or 1) - 1)
        if DB.Delves.DelveDetails[L["Sunkiller Sanctum"]] then
            DB.Delves.DelveDetails[L["Sunkiller Sanctum"]].fails = math.max(0, (DB.Delves.DelveDetails[L["Sunkiller Sanctum"]].fails or 1) - 1)
            DB.Delves.DelveDetails[L["Sunkiller Sanctum"]].runs = math.max(0, (DB.Delves.DelveDetails[L["Sunkiller Sanctum"]].runs or 1) - 1)
        end
        if DB.Delves.Characters[charKey] then
            local cdb = DB.Delves.Characters[charKey]
            cdb.TotalFails = math.max(0, (cdb.TotalFails or 1) - 1)
            cdb.TotalRuns = math.max(0, (cdb.TotalRuns or 1) - 1)
            if cdb.DelveDetails[L["Sunkiller Sanctum"]] then
                cdb.DelveDetails[L["Sunkiller Sanctum"]].fails = math.max(0, (cdb.DelveDetails[L["Sunkiller Sanctum"]].fails or 1) - 1)
                cdb.DelveDetails[L["Sunkiller Sanctum"]].runs = math.max(0, (cdb.DelveDetails[L["Sunkiller Sanctum"]].runs or 1) - 1)
            end
            cdb.LastFail = { delveName = "Keine", tier = 0, date = "-", charName = "-", spec = "-" }
        end
        DB.Delves.LastFail = { delveName = "Keine", tier = 0, date = "-", charName = "-", spec = "-" }
        print("|cff00ffd2A-UI:|r " .. L["False LFR failure was removed successfully."])
    end
    
    AUI.DelveDB = DB.Delves
    ActiveMapLookup = BuildMapToDelve()
end

local BLACKLIST_MAPS = {
    [2274] = true, [2248] = true, [2214] = true, [2215] = true, [2255] = true,
    [2213] = true, [2339] = true, [947] = true,
    [2393] = true, [2395] = true, [2405] = true, [2413] = true, [2424] = true,
    [2437] = true, [2512] = true, [2569] = true
}

local function ValidateAndLearnMap(mapID, d, isScenarioConfirmed)
    if not mapID or not d then return false end
    if BLACKLIST_MAPS[mapID] then return false end
    
    if mapID == d.internalMapID then return true end
    if d.extraMapIDs then
        for _, eID in ipairs(d.extraMapIDs) do
            if mapID == eID then return true end
        end
    end
    
    local g1 = C_Map.GetMapGroupID(mapID)
    local g2 = d.internalMapID and C_Map.GetMapGroupID(d.internalMapID)
    if g1 and g2 and g1 == g2 then return true end
    
    if isScenarioConfirmed then
        d.extraMapIDs = d.extraMapIDs or {}
        table.insert(d.extraMapIDs, mapID)
        
        if AUI.DelveDB then
            AUI.DelveDB.DiscoveredMaps = AUI.DelveDB.DiscoveredMaps or {}
            AUI.DelveDB.DiscoveredMaps[d.locName] = AUI.DelveDB.DiscoveredMaps[d.locName] or {}
            local known = false
            for _, v in ipairs(AUI.DelveDB.DiscoveredMaps[d.locName]) do
                if v == mapID then known = true; break end
            end
            if not known then 
                table.insert(AUI.DelveDB.DiscoveredMaps[d.locName], mapID) 
                if DEBUG_MODE then
                    print("|cffff0000A-UI (Debug):|r " .. L["New delve floor detected and learned! (Map ID: %s)"]:format(tostring(mapID)))
                end
            end
        end
        return true
    end
    return false
end

-- =====================================================================
-- 3. MAP-PIN LOGIK
-- =====================================================================
local function PlaceMapPin(pType, name)
    local mapID = C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    local targetMapID = nil

    if BLACKLIST_MAPS[mapID] then
        for _, d in ipairs(AUI.DelveMasterList) do
            if d.locName == currentDelve.name then
                mapID = d.internalMapID
                pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
                break
            end
        end
    end

    for _, d in ipairs(AUI.DelveMasterList) do
        if d.locName == currentDelve.name then
            targetMapID = mapID
            if not targetMapID then
                pos = d.internalMapID and C_Map.GetPlayerMapPosition(d.internalMapID, "player")
                if pos then 
                    targetMapID = d.internalMapID 
                elseif d.extraMapIDs then
                    for _, eID in ipairs(d.extraMapIDs) do
                        pos = C_Map.GetPlayerMapPosition(eID, "player")
                        if pos then targetMapID = eID; break end
                    end
                end
            end
            break
        end
    end

    if targetMapID and pos and AUI.DelveDB then
        local db = AUI.DelveDB
        if not db.MapPins[targetMapID] then db.MapPins[targetMapID] = {} end
        
        local isDuplicate = false
        for _, pin in ipairs(db.MapPins[targetMapID]) do
            if pin.type == pType then
                local dx = pin.x - pos.x
                local dy = pin.y - pos.y
                local dist = math.sqrt(dx*dx + dy*dy)
                if dist < 0.02 then isDuplicate = true; break end
            end
        end
        
        if not isDuplicate then
            table.insert(db.MapPins[targetMapID], { x = pos.x, y = pos.y, type = pType, name = name })
            
            local charKey = UnitName("player") .. "-" .. GetRealmName()
            if not db.Characters[charKey] then db.Characters[charKey] = {} end
            
            if pType == "Curio" then 
                db.TotalCurios = (db.TotalCurios or 0) + 1
                db.Characters[charKey].TotalCurios = (db.Characters[charKey].TotalCurios or 0) + 1
            elseif pType == "Banner" then 
                db.TotalBanners = (db.TotalBanners or 0) + 1 
                db.Characters[charKey].TotalBanners = (db.Characters[charKey].TotalBanners or 0) + 1
            end
            
            print("|cff00ffd2A-UI:|r " .. L["Marked on the map:"] .. " " .. name)
            
            if AUI_DelveInfoFrame and AUI_DelveInfoFrame:IsShown() and AUI.CurrentMapID == targetMapID then
                AUI:DrawDelveMap(targetMapID, currentDelve.name)
                AUI:UpdateDelveUI()
            end
            if AUI.UpdateWorldMapPins then AUI:UpdateWorldMapPins() end
        end
    end
end

-- =====================================================================
-- 4. DER EVENT-TRACKER 
-- =====================================================================
local function FindDelveTier()
    if C_UIWidgetManager and C_UIWidgetManager.GetScenarioHeaderDelvesWidgetVisualizationInfo then
        local delveInfo = C_UIWidgetManager.GetScenarioHeaderDelvesWidgetVisualizationInfo(6183)
        if delveInfo and delveInfo.tierText then
            local t = tostring(delveInfo.tierText):match("%d+")
            if t then return tonumber(t) end
        end
        for i = 1, 10000 do
            local info = C_UIWidgetManager.GetScenarioHeaderDelvesWidgetVisualizationInfo(i)
            if info and info.tierText then
                local t = tostring(info.tierText):match("%d+")
                if t then return tonumber(t) end
            end
        end
    end
    return nil
end

local function CleanMatchString(str)
    if not str then return "" end
    local s = string.lower(str)
    s = string.gsub(s, "^die ", "")
    s = string.gsub(s, "^der ", "")
    s = string.gsub(s, "^das ", "")
    s = string.gsub(s, "^the ", "")
    s = string.gsub(s, "[%-%s'’]", "")
    return s
end

local function UpdateDelveStatus()
    if not AUI.DelveMasterList then return end
    if not ActiveMapLookup then ActiveMapLookup = BuildMapToDelve() end
    
    local mapID = C_Map.GetBestMapForUnit("player")
    local inScenario = C_Scenario.IsInScenario()
    
    local isDelveMap = false
    local delveName = ""

    if mapID and ActiveMapLookup[mapID] and not BLACKLIST_MAPS[mapID] then
        isDelveMap = true
        delveName = ActiveMapLookup[mapID]
    end
    
    if not isDelveMap and inScenario then
        local t = FindDelveTier()
        local scenName = select(1, C_Scenario.GetInfo())
        if scenName and type(scenName) == "string" then
            local sNameLower = string.lower(scenName)
            local sNameClean = CleanMatchString(scenName)
            
            for _, d in ipairs(AUI.DelveMasterList) do
                local locClean = CleanMatchString(d.locName)
                local engClean = CleanMatchString(d.name)
                
                if (locClean ~= "" and string.find(sNameClean, locClean, 1, true))
                    or (engClean ~= "" and string.find(sNameClean, engClean, 1, true))
                    or (d.altName and string.find(sNameLower, d.altName, 1, true)) then
                    
                    if t or inScenario then
                        isDelveMap = true
                        delveName = d.locName
                        
                        if mapID and not BLACKLIST_MAPS[mapID] then
                            ActiveMapLookup[mapID] = d.locName
                            ValidateAndLearnMap(mapID, d, true)
                        end
                        break
                    end
                end
            end
        end
    end
    
    if isDelveMap then
        if not currentDelve.isActive or currentDelve.name ~= delveName then
            currentDelve.isActive = true
            currentDelve.name = delveName
            currentDelve.startTime = GetTime()
            currentDelve.deaths = 0
            currentDelve.tier = 1
            currentDelve.started = false
            currentDelve.isCompleted = false
            PendingPin = nil
            fallbackTimer = 0
        end
    else
        -- FAILS TRACKEN
        if currentDelve.isActive and currentDelve.started and not currentDelve.isCompleted then
            if AUI.DelveDB then
                local charName = UnitName("player") .. "-" .. GetRealmName()
                local className = UnitClass("player") or (UNKNOWN or L["Unknown"])
                local specIndex = GetSpecialization()
                local specName = specIndex and select(2, GetSpecializationInfo(specIndex)) or (UNKNOWN or L["Unknown"])
                local fullSpecName = className .. " - " .. specName
                
                AUI.DelveDB.TotalFails = (AUI.DelveDB.TotalFails or 0) + 1
                
                if AUI.DelveDB.DelveDetails and AUI.DelveDB.DelveDetails[currentDelve.name] then
                    AUI.DelveDB.DelveDetails[currentDelve.name].fails = (AUI.DelveDB.DelveDetails[currentDelve.name].fails or 0) + 1
                    AUI.DelveDB.DelveDetails[currentDelve.name].runs = (AUI.DelveDB.DelveDetails[currentDelve.name].runs or 0) + 1
                end
                
                if AUI.DelveDB.Characters and AUI.DelveDB.Characters[charName] then
                    local cdb = AUI.DelveDB.Characters[charName]
                    cdb.TotalFails = (cdb.TotalFails or 0) + 1
                    cdb.TotalRuns = (cdb.TotalRuns or 0) + 1
                    cdb.LastPlayed = L["%s (Tier %s)"]:format(currentDelve.name, tostring(currentDelve.tier))
                    
                    if not cdb.DelveDetails[currentDelve.name] then cdb.DelveDetails[currentDelve.name] = { runs = 0, success = 0, fails = 0, maxTier = 0 } end
                    cdb.DelveDetails[currentDelve.name].fails = (cdb.DelveDetails[currentDelve.name].fails or 0) + 1
                    cdb.DelveDetails[currentDelve.name].runs = (cdb.DelveDetails[currentDelve.name].runs or 0) + 1
                    
                    cdb.LastFail = {
                        delveName = currentDelve.name,
                        tier = currentDelve.tier,
                        date = date("%d.%m.%y %H:%M")
                    }
                end
                
                AUI.DelveDB.LastFail = {
                    delveName = currentDelve.name,
                    tier = currentDelve.tier,
                    date = date("%d.%m.%y %H:%M"),
                    charName = UnitName("player"),
                    spec = fullSpecName
                }
                print("|cffff0000A-UI:|r " .. L["Delve aborted / failed."])
            end
        end
        currentDelve.isActive = false
        currentDelve.started = false
        currentDelve.isCompleted = false
    end
end

C_Timer.NewTicker(2.0, function()
    if not currentDelve.isActive then UpdateDelveStatus() end
    
    if currentDelve.isActive and not currentDelve.started and not currentDelve.isCompleted then
        local stepName = select(1, C_Scenario.GetStepInfo())
        if stepName and stepName ~= "" then
            local t = FindDelveTier()
            if t then
                currentDelve.tier = t
                currentDelve.started = true
                print("|cff00ffd2A-UI:|r " .. L["Tracker for %s (Tier %s) started!"]:format(currentDelve.name, tostring(currentDelve.tier)))
                fallbackTimer = 0
            else
                fallbackTimer = fallbackTimer + 1
                if fallbackTimer > 15 then
                    currentDelve.started = true
                    print("|cff00ffd2A-UI:|r " .. L["Tracker for %s (Tier %s) started!"]:format(currentDelve.name, "1"))
                    fallbackTimer = 0
                end
            end
        end
    end
end)

local function OnEvent(self, event, ...)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED" then
        if event == "PLAYER_ENTERING_WORLD" then AUI:InitDelveDatabase() end
        C_Timer.After(1.0, UpdateDelveStatus)

    elseif event == "DISPLAY_EVENT_TOAST_LINK" then
        if currentDelve.isActive then
            local message = ...
            if message then
                pcall(function()
                    local lowMsg = string.lower(tostring(message))
                    if string.find(lowMsg, "checkpoint", 1, true) or MatchAny(lowMsg, "DELVE_MATCH_CHECKPOINT") then
                        PlaceMapPin("Checkpoint", L["Revive Point"])
                    end
                end)
            end
        end

    elseif event == "UNIT_SPELLCAST_SENT" then
        local unit, targetName, castGUID, spellID = ...
        if unit == "player" and currentDelve.isActive and targetName then
            pcall(function()
                local lowTarget = string.lower(tostring(targetName))
                if string.find(lowTarget, "curio", 1, true) or string.find(lowTarget, "relic", 1, true) or MatchAny(lowTarget, "DELVE_MATCH_CURIO") then
                    PlaceMapPin("Curio", tostring(targetName))
                end
            end)
        end
        
    elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unitTarget, castGUID, spellID = ...
        if unitTarget == "player" and currentDelve.isActive then
            
            if spellID == 1269412 then
                PlaceMapPin("Banner", L["Blessed Banner"])
                PendingPin = nil
                return
            end
            
            if PendingPin and (GetTime() - PendingPin.time < 300) then
                local sName = nil
                if spellID and spellID > 0 then
                    sName = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))
                end
                
                if not sName or sName == "" then
                    sName = (UnitCastInfo and UnitCastInfo("player")) or (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and select(1, UnitChannelInfo("player")))
                end
                
                if sName then
                    pcall(function()
                        local lowS = string.lower(tostring(sName))
                        if MatchAny(lowS, "DELVE_MATCH_INTERACT") then
                            PlaceMapPin(PendingPin.type, PendingPin.name)
                            PendingPin = nil
                        end
                    end)
                end
            end
        end
        
    elseif event == "PLAYER_DEAD" then
        if currentDelve.isActive and currentDelve.started and not currentDelve.isCompleted and AUI.DelveDB then
            currentDelve.deaths = currentDelve.deaths + 1
            AUI.DelveDB.TotalDeaths = (AUI.DelveDB.TotalDeaths or 0) + 1
            
            local charKey = UnitName("player") .. "-" .. GetRealmName()
            if AUI.DelveDB.Characters and AUI.DelveDB.Characters[charKey] then
                AUI.DelveDB.Characters[charKey].TotalDeaths = (AUI.DelveDB.Characters[charKey].TotalDeaths or 0) + 1
            end
        end
        
    elseif event == "SCENARIO_COMPLETED" then
        if currentDelve.isActive and currentDelve.started and not currentDelve.isCompleted and AUI.DelveDB then
            local db = AUI.DelveDB
            local runTime = GetTime() - currentDelve.startTime
            local specIndex = GetSpecialization()
            local specName = specIndex and select(2, GetSpecializationInfo(specIndex)) or (UNKNOWN or L["Unknown"])
            local className = UnitClass("player") or (UNKNOWN or L["Unknown"])
            local fullSpecName = className .. " - " .. specName
            local charName = UnitName("player") .. "-" .. GetRealmName()
            
            local role = specIndex and GetSpecializationRole(specIndex) or "NONE"
            local roleName = (role == "TANK" and (TANK or "Tank")) or (role == "HEALER" and (HEALER or "Healer")) or (role == "DAMAGER" and (DAMAGER or "DPS")) or (UNKNOWN or L["Unknown"])
            
            db.TotalRuns = (db.TotalRuns or 0) + 1
            db.RunsPerTier[currentDelve.tier] = (db.RunsPerTier[currentDelve.tier] or 0) + 1
            db.RunsPerSpec[fullSpecName] = (db.RunsPerSpec[fullSpecName] or 0) + 1
            db.RunsPerRole = db.RunsPerRole or {}
            db.RunsPerRole[roleName] = (db.RunsPerRole[roleName] or 0) + 1
            db.RunsPerCharacter[charName] = (db.RunsPerCharacter[charName] or 0) + 1
            
            if not db.DelveDetails[currentDelve.name] then db.DelveDetails[currentDelve.name] = { runs = 0, success = 0, fails = 0, maxTier = 0 } end
            db.DelveDetails[currentDelve.name].runs = db.DelveDetails[currentDelve.name].runs + 1
            db.DelveDetails[currentDelve.name].success = db.DelveDetails[currentDelve.name].success + 1
            if currentDelve.tier > (db.DelveDetails[currentDelve.name].maxTier or 0) then db.DelveDetails[currentDelve.name].maxTier = currentDelve.tier end
            
            if not db.BestTimes[currentDelve.name] then db.BestTimes[currentDelve.name] = {} end
            local oldTime = db.BestTimes[currentDelve.name][currentDelve.tier]
            if not oldTime or runTime < oldTime then db.BestTimes[currentDelve.name][currentDelve.tier] = runTime end
            
            if db.Characters and db.Characters[charName] then
                local cdb = db.Characters[charName]
                cdb.RunsPerSpec = cdb.RunsPerSpec or {}
                cdb.RunsPerRole = cdb.RunsPerRole or {}
                cdb.RunsPerSpec[fullSpecName] = (cdb.RunsPerSpec[fullSpecName] or 0) + 1
                cdb.RunsPerRole[roleName] = (cdb.RunsPerRole[roleName] or 0) + 1
                cdb.TotalRuns = (cdb.TotalRuns or 0) + 1
                cdb.LastPlayed = L["%s (Tier %s)"]:format(currentDelve.name, tostring(currentDelve.tier))
                
                if not cdb.DelveDetails[currentDelve.name] then cdb.DelveDetails[currentDelve.name] = { runs = 0, success = 0, fails = 0, maxTier = 0 } end
                cdb.DelveDetails[currentDelve.name].runs = cdb.DelveDetails[currentDelve.name].runs + 1
                cdb.DelveDetails[currentDelve.name].success = cdb.DelveDetails[currentDelve.name].success + 1
                if currentDelve.tier > (cdb.DelveDetails[currentDelve.name].maxTier or 0) then cdb.DelveDetails[currentDelve.name].maxTier = currentDelve.tier end
                
                if not cdb.BestTimes[currentDelve.name] then cdb.BestTimes[currentDelve.name] = {} end
                local cOldTime = cdb.BestTimes[currentDelve.name][currentDelve.tier]
                if not cOldTime or runTime < cOldTime then cdb.BestTimes[currentDelve.name][currentDelve.tier] = runTime end
            end
            
            local mins = math.floor(runTime / 60)
            local secs = math.floor(runTime % 60)
            print("|cff00ffd2A-UI:|r " .. L["Delve completed! Time: %dm %ds"]:format(mins, secs))
            
            currentDelve.isCompleted = true
        end
    end
end

DelveTracker:RegisterEvent("PLAYER_ENTERING_WORLD")
DelveTracker:RegisterEvent("ZONE_CHANGED_NEW_AREA")
DelveTracker:RegisterEvent("ZONE_CHANGED_INDOORS")
DelveTracker:RegisterEvent("ZONE_CHANGED")
DelveTracker:RegisterEvent("PLAYER_DEAD")
DelveTracker:RegisterEvent("SCENARIO_COMPLETED")
DelveTracker:RegisterEvent("DISPLAY_EVENT_TOAST_LINK")
DelveTracker:RegisterEvent("UNIT_SPELLCAST_SENT")
DelveTracker:RegisterEvent("UNIT_SPELLCAST_START")
DelveTracker:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
DelveTracker:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
DelveTracker:SetScript("OnEvent", OnEvent)

-- =====================================================================
-- 5. LIVE-DATEN-SCANNER (Inkl. Rekursiv-Baum & Tooltip-Auswertung)
-- =====================================================================
local function ExtractStoryVariant(text)
    if not text or text == "" then return nil end
    local clean = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n")
    local match
    for _, label in ipairs({ L["Story Variant"], "Story Variant" }) do
        if label and label ~= "" then
            local esc = label:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
            match = clean:match(esc .. ":%s*([^\n\r]+)")
            if match then break end
        end
    end
    if match then return match:match("^%s*(.-)%s*$") or match end
    return nil
end

local function MatchAny(lowerText, key)
    for frag in string.gmatch(string.lower(L[key] or ""), "[^;]+") do
        if frag ~= "" and string.find(lowerText, frag, 1, true) then return true end
    end
    return false
end

local function IsTextBountiful(text)
    if not text or text == "" then return false end
    local low = string.lower(text)
    return string.find(low, "bountiful", 1, true) or MatchAny(low, "DELVE_MATCH_BOUNTIFUL")
end

local function DoesDelveMatchPOI(delve, cleanName)
    if not cleanName or cleanName == "" then return false end
    if string.find(cleanName, delve.locName, 1, true) or string.find(cleanName, delve.name, 1, true) then
        return true
    end
    local cleanPOI = CleanMatchString(cleanName)
    local cleanLoc = CleanMatchString(delve.locName)
    local cleanEng = CleanMatchString(delve.name)
    if (cleanLoc ~= "" and string.find(cleanPOI, cleanLoc, 1, true))
        or (cleanEng ~= "" and string.find(cleanPOI, cleanEng, 1, true))
        or (delve.altName and string.find(string.lower(cleanName), delve.altName, 1, true)) then
        return true
    end
    return false
end

local cachedZoneScanList = nil

local function BuildDynamicZoneScanList()
    local zoneSet = {}
    local zoneList = {}

    local function AddZone(mapID)
        if mapID and mapID > 0 and not zoneSet[mapID] then
            zoneSet[mapID] = true
            table.insert(zoneList, mapID)
        end
    end

    -- 1. Bekannte Zonen aus der Master-Liste
    for _, delve in ipairs(AUI.DelveMasterList) do
        AddZone(delve.zoneMapID)
        if delve.extraZoneMapIDs then
            for _, zID in ipairs(delve.extraZoneMapIDs) do AddZone(zID) end
        end
    end

    -- 2. Einmalig alle Midnight-Zonen (MapID-Bereich 2350 bis 2750) und Kontinent-Bäume rekursiv erfassen
    if not cachedZoneScanList then
        cachedZoneScanList = {}
        for id = 2350, 2750 do
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            if info and (info.mapType == Enum.UIMapType.Zone or info.mapType == Enum.UIMapType.Continent or info.mapType == Enum.UIMapType.Micro) then
                table.insert(cachedZoneScanList, id)
            end
        end
    end
    for _, zID in ipairs(cachedZoneScanList) do
        AddZone(zID)
    end

    -- 3. Aktuelle Spielerkarte + geöffnete Weltkarte + kompletter rekursiver Eltern-/Kind-Baum
    local pMap = C_Map.GetBestMapForUnit("player")
    local wMap = WorldMapFrame and WorldMapFrame:GetMapID()
    local roots = { pMap, wMap, 2537, 2393, 947 }

    for _, rID in ipairs(roots) do
        local curr = rID
        local depth = 0
        while curr and curr > 0 and depth < 5 do
            AddZone(curr)
            if C_Map.GetMapChildrenInfo then
                -- Parameter 3 = true holt ALLE Unterzonen rekursiv (z.B. Gewundene Insel unter Quel'Thalas)
                local allChildren = C_Map.GetMapChildrenInfo(curr, nil, true)
                if allChildren then
                    for _, child in ipairs(allChildren) do
                        AddZone(child.mapID)
                    end
                end
            end
            local info = C_Map.GetMapInfo(curr)
            if info and info.parentMapID and info.parentMapID > 0 and info.parentMapID ~= curr then
                curr = info.parentMapID
                depth = depth + 1
            else
                break
            end
        end
    end

    return zoneList
end

local function ScanWidgetSetForDelveData(widgetSetID)
    local foundBountiful = false
    local foundStory = nil
    if not widgetSetID or widgetSetID <= 0 or not C_UIWidgetManager or not C_UIWidgetManager.GetAllWidgetsBySetID then
        return false, nil
    end

    local widgets = C_UIWidgetManager.GetAllWidgetsBySetID(widgetSetID)
    if widgets then
        local apis = {
            "GetIconAndTextWidgetVisualizationInfo",
            "GetStateIconAndTextWidgetVisualizationInfo",
            "GetTextWithStateWidgetVisualizationInfo",
            "GetTextureAndTextWidgetVisualizationInfo",
            "GetScenarioHeaderDelvesWidgetVisualizationInfo",
            "GetSpacerVisualizationInfo"
        }
        for _, w in ipairs(widgets) do
            for _, api in ipairs(apis) do
                if C_UIWidgetManager[api] then
                    local ok, info = pcall(C_UIWidgetManager[api], w.widgetID)
                    if ok and info then
                        local combinedText = (info.text or "") .. "\n" .. (info.tooltip or "") .. "\n" .. (info.headerText or "")
                        if IsTextBountiful(combinedText) then
                            foundBountiful = true
                        end
                        if not foundStory then
                            local ext = ExtractStoryVariant(combinedText)
                            if ext then foundStory = ext end
                        end
                    end
                end
            end
        end
    end
    return foundBountiful, foundStory
end

local function ScanAreaPOITooltip(mapID, poiID)
    local foundBountiful = false
    local foundStory = nil
    if C_TooltipInfo and C_TooltipInfo.GetAreaPOITooltip then
        local ok, tooltipData = pcall(C_TooltipInfo.GetAreaPOITooltip, mapID, poiID)
        if ok and tooltipData and tooltipData.lines then
            for _, line in ipairs(tooltipData.lines) do
                local left = line.leftText or ""
                local right = line.rightText or ""
                local combined = left .. " " .. right
                if IsTextBountiful(combined) then
                    foundBountiful = true
                end
                if not foundStory then
                    local ext = ExtractStoryVariant(combined)
                    if ext then foundStory = ext end
                end
            end
        end
    end
    return foundBountiful, foundStory
end

function AUI:ScanLiveDelves()
    local bountifulList = {}
    local normalList = {}
    
    if not AUI.DelveDB then AUI:InitDelveDatabase() end

    local allZoneIDs = BuildDynamicZoneScanList()
    local cachedPOIs = {}
    local seenPOIOnMap = {}

    if C_AreaPoiInfo then
        for _, zMapID in ipairs(allZoneIDs) do
            local poiLists = {}
            if C_AreaPoiInfo.GetDelvesForMap then
                local dPois = C_AreaPoiInfo.GetDelvesForMap(zMapID)
                if dPois then table.insert(poiLists, dPois) end
            end
            if C_AreaPoiInfo.GetAreaPOIForMap then
                local aPois = C_AreaPoiInfo.GetAreaPOIForMap(zMapID)
                if aPois then table.insert(poiLists, aPois) end
            end

            for _, list in ipairs(poiLists) do
                for _, poiID in ipairs(list) do
                    local key = zMapID .. ":" .. poiID
                    if not seenPOIOnMap[key] then
                        seenPOIOnMap[key] = true
                        local poiInfo = C_AreaPoiInfo.GetAreaPOIInfo(zMapID, poiID)
                        if poiInfo and poiInfo.name then
                            table.insert(cachedPOIs, { mapID = zMapID, poiID = poiID, info = poiInfo })
                        end
                    end
                end
            end
        end
    end

    for _, delve in ipairs(AUI.DelveMasterList) do
        local isBountiful = false
        local currentStory = delve.isNemesis and L["Nemesis (Season 2)"] or (delve.isLabyrinth and L["9 Chambers"] or "Standard")
        local currentAtlas = nil 

        for _, entry in ipairs(cachedPOIs) do
            local poiInfo = entry.info
            local cleanName = poiInfo.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            
            if DoesDelveMatchPOI(delve, cleanName) then
                -- Falls dies die primäre Karte für den POI ist, speichere die echte Zonen-MapID
                if poiInfo.isPrimaryMapForPOI and entry.mapID and entry.mapID > 0 then
                    delve.zoneMapID = entry.mapID
                end

                if poiInfo.atlasName and poiInfo.atlasName ~= "" then
                    -- Bevorzuge das Bountiful-Atlas-Icon, falls mehrere POIs auf Eltern-/Kind-Karten existieren
                    if not currentAtlas or string.find(string.lower(poiInfo.atlasName), "bountiful") then
                        currentAtlas = poiInfo.atlasName
                    end
                    if string.find(string.lower(poiInfo.atlasName), "bountiful") then
                        isBountiful = true
                    end
                end

                if IsTextBountiful(cleanName) or IsTextBountiful(poiInfo.description) then
                    isBountiful = true
                end

                if currentStory == "Standard" and poiInfo.description and poiInfo.description ~= "" then
                    local ext = ExtractStoryVariant(poiInfo.description)
                    if ext then currentStory = ext end
                end

                -- Beide möglichen WidgetSet-Felder aus AreaPOIInfo prüfen (widgetSetID UND tooltipWidgetSetID)
                local wSet1 = poiInfo.widgetSetID
                local wSet2 = poiInfo.tooltipWidgetSetID
                if wSet1 and wSet1 > 0 then
                    local b, s = ScanWidgetSetForDelveData(wSet1)
                    if b then isBountiful = true end
                    if currentStory == "Standard" and s then currentStory = s end
                end
                if wSet2 and wSet2 > 0 and wSet2 ~= wSet1 then
                    local b, s = ScanWidgetSetForDelveData(wSet2)
                    if b then isBountiful = true end
                    if currentStory == "Standard" and s then currentStory = s end
                end

                -- C_TooltipInfo prüfen (liest exakt den Karten-Tooltip wie auf deinem Screenshot)
                local tb, ts = ScanAreaPOITooltip(entry.mapID, entry.poiID)
                if tb then isBountiful = true end
                if currentStory == "Standard" and ts then currentStory = ts end
            end
        end

        -- Fallback über statische widgetSetID (falls vorhanden)
        if delve.widgetSetID and delve.widgetSetID > 0 then
            local b, s = ScanWidgetSetForDelveData(delve.widgetSetID)
            if b then isBountiful = true end
            if currentStory == "Standard" and s then currentStory = s end
        end

        if delve.isLabyrinth then
            isBountiful = false
        end

        if currentStory == "Standard" and AUI.DelveDB.StoryCache[delve.locName] then
            currentStory = AUI.DelveDB.StoryCache[delve.locName]
        elseif currentStory ~= "Standard" and not delve.isNemesis and not delve.isLabyrinth then
            AUI.DelveDB.StoryCache[delve.locName] = currentStory
        end

        local isChar = (AUI.CurrentTab == "CHARSTATS")
        local dStats = nil
        
        if isChar then
            local charKey = UnitName("player") .. "-" .. GetRealmName()
            if AUI.DelveDB.Characters and AUI.DelveDB.Characters[charKey] and AUI.DelveDB.Characters[charKey].DelveDetails then
                dStats = AUI.DelveDB.Characters[charKey].DelveDetails[delve.locName]
            end
        else
            if AUI.DelveDB.DelveDetails then
                dStats = AUI.DelveDB.DelveDetails[delve.locName]
            end
        end

        local statsText = string.format(L["DELVE_STATS_LINE"], 0, 0, 0, 0)
        if dStats then
            statsText = string.format(L["DELVE_STATS_LINE"], dStats.maxTier or 0, dStats.runs or 0, dStats.success or 0, dStats.fails or 0)
        end

        local data = { name = delve.locName, story = currentStory, stats = statsText, mapID = delve.internalMapID or delve.zoneMapID, atlas = currentAtlas }
        if isBountiful then
            table.insert(bountifulList, data)
        else
            table.insert(normalList, data)
        end
    end

    table.sort(bountifulList, function(a, b) return a.name < b.name end)
    table.sort(normalList, function(a, b) return a.name < b.name end)
    return bountifulList, normalList
end

-- =====================================================================
-- 6. DAS FRONTEND
-- =====================================================================
local UI = CreateFrame("Frame", "AUI_DelveInfoFrame", E.UIParent, "BackdropTemplate")
UI:SetSize(1250, 750) 
UI:SetPoint("CENTER", E.UIParent, "CENTER", 0, 0)
UI:SetTemplate("Transparent")
UI:SetMovable(true)
UI:EnableMouse(true)
UI:RegisterForDrag("LeftButton")
UI:SetScript("OnDragStart", UI.StartMoving)
UI:SetScript("OnDragStop", UI.StopMovingOrSizing)
UI:SetFrameStrata("HIGH")
UI:Hide()

tinsert(UISpecialFrames, "AUI_DelveInfoFrame")

UI.Title = UI:CreateFontString(nil, "OVERLAY")
UI.Title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 18, "SHADOWOUTLINE")
UI.Title:SetPoint("TOP", UI, "TOP", 0, -15)
UI.Title:SetText("|cff00ffd2A-UI|r " .. L["Delve Dashboard"])
UI.Title:SetTextColor(1, 1, 1)

UI.CloseButton = CreateFrame("Button", nil, UI, "UIPanelCloseButton")
UI.CloseButton:SetPoint("TOPRIGHT", UI, "TOPRIGHT", -4, -4)
E:GetModule("Skins"):HandleCloseButton(UI.CloseButton)

UI.TopLine = CreateFrame("Frame", nil, UI, "BackdropTemplate")
UI.TopLine:SetSize(1210, 2)
UI.TopLine:SetPoint("TOP", UI.Title, "BOTTOM", 0, -10)
UI.TopLine:SetTemplate("Default")

UI.VerticalLine = CreateFrame("Frame", nil, UI, "BackdropTemplate")
UI.VerticalLine:SetSize(2, 680) 
UI.VerticalLine:SetPoint("TOPLEFT", UI, "TOPLEFT", 470, -50)
UI.VerticalLine:SetTemplate("Default")

UI.TabStats = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
UI.TabStats:SetSize(140, 26)
UI.TabStats:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, -50)
UI.TabStats:SetText(L["Account"])
E:GetModule("Skins"):HandleButton(UI.TabStats)

UI.TabCharStats = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
UI.TabCharStats:SetSize(140, 26)
UI.TabCharStats:SetPoint("LEFT", UI.TabStats, "RIGHT", 10, 0)
UI.TabCharStats:SetText(L["Character"])
E:GetModule("Skins"):HandleButton(UI.TabCharStats)

UI.TabMap = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
UI.TabMap:SetSize(140, 26)
UI.TabMap:SetPoint("LEFT", UI.TabCharStats, "RIGHT", 10, 0)
UI.TabMap:SetText(L["Map"])
E:GetModule("Skins"):HandleButton(UI.TabMap)

UI.StatsContainer = CreateFrame("Frame", nil, UI)
UI.StatsContainer:SetPoint("TOPLEFT", UI.VerticalLine, "TOPRIGHT", 10, 0)
UI.StatsContainer:SetPoint("BOTTOMRIGHT", UI, "BOTTOMRIGHT", -20, 20)

UI.CharStatsContainer = CreateFrame("Frame", nil, UI)
UI.CharStatsContainer:SetPoint("TOPLEFT", UI.VerticalLine, "TOPRIGHT", 10, 0)
UI.CharStatsContainer:SetPoint("BOTTOMRIGHT", UI, "BOTTOMRIGHT", -20, 20)
UI.CharStatsContainer:Hide()

UI.MapContainer = CreateFrame("Frame", nil, UI)
UI.MapContainer:SetPoint("TOPLEFT", UI.VerticalLine, "TOPRIGHT", 10, 0)
UI.MapContainer:SetPoint("BOTTOMRIGHT", UI, "BOTTOMRIGHT", -20, 20)
UI.MapContainer:Hide()

local function SetActiveTab(tabName)
    if AUI.CurrentTab == tabName and UI.StatsContainer:IsShown() then return end
    AUI.CurrentTab = tabName
    
    UI.StatsContainer:Hide()
    UI.CharStatsContainer:Hide()
    UI.MapContainer:Hide()
    UI.TabStats:SetAlpha(0.5)
    UI.TabCharStats:SetAlpha(0.5)
    UI.TabMap:SetAlpha(0.5)

    if tabName == "STATS" then
        UI.StatsContainer:Show()
        UI.TabStats:SetAlpha(1)
        if UI.JourneyBtn then UI.JourneyBtn:Show() end
        if UI.CompanionBtn then UI.CompanionBtn:Show() end
    elseif tabName == "CHARSTATS" then
        UI.CharStatsContainer:Show()
        UI.TabCharStats:SetAlpha(1)
        if UI.JourneyBtn then UI.JourneyBtn:Show() end
        if UI.CompanionBtn then UI.CompanionBtn:Show() end
    elseif tabName == "MAP" then
        UI.MapContainer:Show()
        UI.TabMap:SetAlpha(1)
        if UI.JourneyBtn then UI.JourneyBtn:Hide() end
        if UI.CompanionBtn then UI.CompanionBtn:Hide() end
    end
    
    if AUI_DelveInfoFrame and AUI_DelveInfoFrame:IsShown() then
        AUI:UpdateDelveUI()
    end
end

UI.TabStats:SetScript("OnClick", function() SetActiveTab("STATS") end)
UI.TabCharStats:SetScript("OnClick", function() SetActiveTab("CHARSTATS") end)
UI.TabMap:SetScript("OnClick", function() SetActiveTab("MAP") end)

local function CreateDelveLine(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetSize(420, 30) 
    
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.05) 

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
    row.icon = icon 

    local nameStr = row:CreateFontString(nil, "OVERLAY")
    nameStr:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 13, "NONE")
    nameStr:SetPoint("LEFT", icon, "RIGHT", 10, 0) 
    nameStr:SetText(L["Loading data..."]) 

    local storyStr = row:CreateFontString(nil, "OVERLAY")
    storyStr:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 11, "NONE")
    storyStr:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -2)
    storyStr:SetTextColor(0.6, 0.6, 0.6)
    storyStr:SetText("-")

    local statsStr = row:CreateFontString(nil, "OVERLAY")
    statsStr:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 10, "NONE")
    statsStr:SetPoint("TOPLEFT", nameStr, "BOTTOMLEFT", 0, -2)
    statsStr:SetTextColor(0.5, 0.5, 0.5)
    statsStr:SetText("-")

    row:SetScript("OnClick", function(self)
        if self.mapID then
            SetActiveTab("MAP")
            if AUI.OpenDelveMap then AUI:OpenDelveMap(self.mapID, self.delveRawName) end
        end
    end)

    return nameStr, storyStr, statsStr, row
end

UI.RightSpalte = {}
UI.BountifulTitle = UI:CreateFontString(nil, "OVERLAY")
UI.BountifulTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.BountifulTitle:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, -86)
UI.BountifulTitle:SetText("|cffffd100" .. L["Bountiful Delves (Today)"] .. "|r")

UI.BountifulEmptyText = UI:CreateFontString(nil, "OVERLAY")
UI.BountifulEmptyText:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
UI.BountifulEmptyText:SetText("|cff888888" .. L["None available / all completed"] .. "|r")
UI.BountifulEmptyText:Hide()

for i = 1, 6 do
    local nStr, sStr, stStr, row = CreateDelveLine(UI)
    UI.RightSpalte["Bountiful"..i] = { name = nStr, story = sStr, stats = stStr, frame = row }
end

UI.NormalTitle = UI:CreateFontString(nil, "OVERLAY")
UI.NormalTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.NormalTitle:SetText(L["More Delves"])

for i = 1, MAX_NORMAL_ROWS do 
    local nStr, sStr, stStr, row = CreateDelveLine(UI)
    UI.RightSpalte["Normal"..i] = { name = nStr, story = sStr, stats = stStr, frame = row }
end

-- =====================================================================
-- KARTEN PINS TOGGLE (Verknüpft mit ElvUI Datenbank)
-- =====================================================================
UI.PinToggle = CreateFrame("CheckButton", nil, UI, "ChatConfigCheckButtonTemplate")
UI.PinToggle:SetPoint("BOTTOMLEFT", UI, "BOTTOMLEFT", 20, 20)

if E.db.AUI and E.db.AUI.map and E.db.AUI.map.delvePins ~= nil then
    UI.PinToggle:SetChecked(E.db.AUI.map.delvePins)
else
    UI.PinToggle:SetChecked(true)
end

UI.PinToggleText = UI.PinToggle:CreateFontString(nil, "OVERLAY")
UI.PinToggleText:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
UI.PinToggleText:SetPoint("LEFT", UI.PinToggle, "RIGHT", 5, 0)
UI.PinToggleText:SetText(L["Show curios & banners on the map"])
UI.PinToggleText:SetTextColor(1, 1, 1)
E:GetModule("Skins"):HandleCheckBox(UI.PinToggle)

UI.PinToggle:SetScript("OnClick", function(self)
    local isChecked = self:GetChecked()
    
    if E.db.AUI and E.db.AUI.map then
        E.db.AUI.map.delvePins = isChecked
    end
    
    if UI.MapContainer:IsShown() and AUI.CurrentMapID then
        AUI:DrawDelveMap(AUI.CurrentMapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    if AUI.UpdateWorldMapPins then AUI:UpdateWorldMapPins() end
end)

local function CreateStatLine(parent, yOffset, labelText)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, yOffset)
    label:SetText(labelText)
    label:SetTextColor(0.8, 0.8, 0.8)

    local value = parent:CreateFontString(nil, "OVERLAY")
    value:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
    value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -40, yOffset) 
    value:SetText("-")
    value:SetTextColor(1, 1, 1)

    return value
end

-- ======================= ACCOUNT TAB =======================
UI.Stats = {}
UI.Stats.TotalRuns = CreateStatLine(UI.StatsContainer, -20, L["Successful runs (total):"])
UI.Stats.TotalFails = CreateStatLine(UI.StatsContainer, -45, L["Failed runs:"])
UI.Stats.TotalDeaths = CreateStatLine(UI.StatsContainer, -70, L["Deaths in delves (account):"])

UI.Stats.TotalCurios = CreateStatLine(UI.StatsContainer, -95, L["Curios found:"])
UI.Stats.TotalBanners = CreateStatLine(UI.StatsContainer, -120, L["Banners found:"])

UI.TopLine2 = CreateFrame("Frame", nil, UI.StatsContainer, "BackdropTemplate")
UI.TopLine2:SetSize(700, 2)
UI.TopLine2:SetPoint("TOPLEFT", UI.StatsContainer, "TOPLEFT", 20, -145)
UI.TopLine2:SetTemplate("Default")

UI.Stats.TopChar = CreateStatLine(UI.StatsContainer, -165, L["Best character (most runs):"])
UI.Stats.TopSpec = CreateStatLine(UI.StatsContainer, -190, L["Most played specialization:"])
UI.Stats.TopRole = CreateStatLine(UI.StatsContainer, -215, L["Most played role:"])
UI.Stats.MostPlayedDelve = CreateStatLine(UI.StatsContainer, -240, L["Most played delve:"])
UI.Stats.HighestTier = CreateStatLine(UI.StatsContainer, -265, L["Highest completed tier:"])

UI.TopLine3 = CreateFrame("Frame", nil, UI.StatsContainer, "BackdropTemplate")
UI.TopLine3:SetSize(700, 2)
UI.TopLine3:SetPoint("TOPLEFT", UI.StatsContainer, "TOPLEFT", 20, -300)
UI.TopLine3:SetTemplate("Default")

UI.BestRunTitle = UI.StatsContainer:CreateFontString(nil, "OVERLAY")
UI.BestRunTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.BestRunTitle:SetPoint("TOP", UI.TopLine3, "BOTTOM", 0, -15)
UI.BestRunTitle:SetText("|cff00ff00" .. L["Personal best"] .. "|r")

UI.Stats.BestDelveName = CreateStatLine(UI.StatsContainer, -350, L["Delve & tier:"])
UI.Stats.BestDelveTime = CreateStatLine(UI.StatsContainer, -375, L["Time:"])

UI.TopLine4 = CreateFrame("Frame", nil, UI.StatsContainer, "BackdropTemplate")
UI.TopLine4:SetSize(700, 2)
UI.TopLine4:SetPoint("TOPLEFT", UI.StatsContainer, "TOPLEFT", 20, -410)
UI.TopLine4:SetTemplate("Default")

UI.FailTitle = UI.StatsContainer:CreateFontString(nil, "OVERLAY")
UI.FailTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.FailTitle:SetPoint("TOP", UI.TopLine4, "BOTTOM", 0, -15)
UI.FailTitle:SetText("|cffff0000" .. L["Last failure"] .. "|r")

UI.Stats.LastFailDelve = CreateStatLine(UI.StatsContainer, -460, L["Delve & tier:"])
UI.Stats.LastFailChar = CreateStatLine(UI.StatsContainer, -485, L["Character & spec:"])
UI.Stats.LastFailDate = CreateStatLine(UI.StatsContainer, -510, L["Date:"])


-- ======================= CHARAKTER TAB =======================
UI.CharStats = {}
UI.CharStats.TotalRuns = CreateStatLine(UI.CharStatsContainer, -20, L["Successful runs:"])
UI.CharStats.TotalFails = CreateStatLine(UI.CharStatsContainer, -45, L["Failed runs:"])
UI.CharStats.TotalDeaths = CreateStatLine(UI.CharStatsContainer, -70, L["Deaths in delves:"])
UI.CharStats.TotalCurios = CreateStatLine(UI.CharStatsContainer, -95, L["Curios found:"])
UI.CharStats.TotalBanners = CreateStatLine(UI.CharStatsContainer, -120, L["Banners found:"])

UI.CharTopLine2 = CreateFrame("Frame", nil, UI.CharStatsContainer, "BackdropTemplate")
UI.CharTopLine2:SetSize(700, 2)
UI.CharTopLine2:SetPoint("TOPLEFT", UI.CharStatsContainer, "TOPLEFT", 20, -145)
UI.CharTopLine2:SetTemplate("Default")

UI.CharStats.TopSpec = CreateStatLine(UI.CharStatsContainer, -165, L["Most played specialization:"])
UI.CharStats.TopRole = CreateStatLine(UI.CharStatsContainer, -190, L["Most played role:"])
UI.CharStats.MostPlayedDelve = CreateStatLine(UI.CharStatsContainer, -215, L["Most played delve:"])
UI.CharStats.HighestTier = CreateStatLine(UI.CharStatsContainer, -240, L["Highest completed tier:"])
UI.CharStats.LastPlayed = CreateStatLine(UI.CharStatsContainer, -265, L["Last played:"])

UI.CharTopLine3 = CreateFrame("Frame", nil, UI.CharStatsContainer, "BackdropTemplate")
UI.CharTopLine3:SetSize(700, 2)
UI.CharTopLine3:SetPoint("TOPLEFT", UI.CharStatsContainer, "TOPLEFT", 20, -300)
UI.CharTopLine3:SetTemplate("Default")

UI.CharBestRunTitle = UI.CharStatsContainer:CreateFontString(nil, "OVERLAY")
UI.CharBestRunTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.CharBestRunTitle:SetPoint("TOP", UI.CharTopLine3, "BOTTOM", 0, -15)
UI.CharBestRunTitle:SetText("|cff00ff00" .. L["Personal best (character)"] .. "|r")

UI.CharStats.BestDelveName = CreateStatLine(UI.CharStatsContainer, -350, L["Delve & tier:"])
UI.CharStats.BestDelveTime = CreateStatLine(UI.CharStatsContainer, -375, L["Time:"])

UI.CharTopLine4 = CreateFrame("Frame", nil, UI.CharStatsContainer, "BackdropTemplate")
UI.CharTopLine4:SetSize(700, 2)
UI.CharTopLine4:SetPoint("TOPLEFT", UI.CharStatsContainer, "TOPLEFT", 20, -410)
UI.CharTopLine4:SetTemplate("Default")

UI.CharFailTitle = UI.CharStatsContainer:CreateFontString(nil, "OVERLAY")
UI.CharFailTitle:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
UI.CharFailTitle:SetPoint("TOP", UI.CharTopLine4, "BOTTOM", 0, -15)
UI.CharFailTitle:SetText("|cffff0000" .. L["Last failure (character)"] .. "|r")

UI.CharStats.LastFailDelve = CreateStatLine(UI.CharStatsContainer, -460, L["Delve & tier:"])
UI.CharStats.LastFailDate = CreateStatLine(UI.CharStatsContainer, -485, L["Date:"])


-- =====================================================================
-- ELVUI-STYLED FORTSCHRITTSBUTTONS (An UI angeheftet)
-- =====================================================================
local function CreateElvUIStyledButton(parent, width, height, anchor, pointX, pointY, iconTex, titleText, r, g, b)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn:SetPoint(anchor, parent, anchor, pointX, pointY)
    btn:SetTemplate("Transparent")
    
    btn.Highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    btn.Highlight:SetAllPoints()
    btn.Highlight:SetColorTexture(1, 1, 1, 0.05)
    
    btn.IconBG = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    btn.IconBG:SetSize(height - 8, height - 8)
    btn.IconBG:SetPoint("LEFT", btn, "LEFT", 4, 0)
    btn.IconBG:SetTemplate("Default")
    
    btn.Icon = btn.IconBG:CreateTexture(nil, "ARTWORK")
    btn.Icon:SetAllPoints()
    btn.Icon:SetTexture(iconTex)
    btn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    
    btn.Title = btn:CreateFontString(nil, "OVERLAY")
    btn.Title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
    btn.Title:SetPoint("TOPLEFT", btn.IconBG, "TOPRIGHT", 10, -2)
    btn.Title:SetText(titleText)
    
    btn.StatusBG = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    btn.StatusBG:SetSize(width - height - 16, 14)
    btn.StatusBG:SetPoint("BOTTOMLEFT", btn.IconBG, "BOTTOMRIGHT", 10, 0)
    btn.StatusBG:SetTemplate("Default")
    
    btn.Status = CreateFrame("StatusBar", nil, btn.StatusBG)
    btn.Status:SetPoint("TOPLEFT", 1, -1)
    btn.Status:SetPoint("BOTTOMRIGHT", -1, 1)
    btn.Status:SetStatusBarTexture(E.media.normTex)
    btn.Status:SetStatusBarColor(r, g, b, 0.9)
    
    btn.Text = btn.Status:CreateFontString(nil, "OVERLAY")
    btn.Text:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 11, "NONE")
    btn.Text:SetPoint("CENTER", btn.Status, "CENTER", 0, 0)
    btn.Text:SetText(L["Loading data..."])
    
    return btn
end

UI.JourneyBtn = CreateElvUIStyledButton(UI, 340, 46, "BOTTOMLEFT", 490, 20, "Interface\\Icons\\INV_Misc_Map_01", "|cffffd100" .. L["Delves Journey (Season 2)"] .. "|r", 1, 0.6, 0)
UI.CompanionBtn = CreateElvUIStyledButton(UI, 340, 46, "BOTTOMRIGHT", -20, 20, "Interface\\Icons\\Achievement_Character_Bloodelf_Female", "|cff00ff00Valeera Sanguinar|r", 0.2, 0.8, 0.2)

UI.JourneyBtn:SetScript("OnClick", function()
    if not C_AddOns.IsAddOnLoaded("Blizzard_EncounterJournal") then
        C_AddOns.LoadAddOn("Blizzard_EncounterJournal")
    end
    if not EncounterJournal or not EncounterJournal:IsShown() then
        ToggleEncounterJournal()
    end
    if EncounterJournal and EncounterJournal_SetTab then
        EncounterJournal_SetTab(EncounterJournal, 1)
    end
end)

UI.CompanionBtn:SetScript("OnClick", function()
    if not C_AddOns.IsAddOnLoaded("Blizzard_DelvesCompanionConfiguration") then
        C_AddOns.LoadAddOn("Blizzard_DelvesCompanionConfiguration")
    end
    if DelvesCompanionConfigurationFrame then
        if DelvesCompanionConfigurationFrame:IsShown() then HideUIPanel(DelvesCompanionConfigurationFrame) 
        else ShowUIPanel(DelvesCompanionConfigurationFrame) end
    end
end)

SetActiveTab("STATS")

-- =====================================================================
-- 8. RECHTE SPALTE (TAB 2): DAS KARTEN-PANEL
-- =====================================================================
UI.MapContainer.Title = UI.MapContainer:CreateFontString(nil, "OVERLAY")
UI.MapContainer.Title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 18, "SHADOWOUTLINE")
UI.MapContainer.Title:SetPoint("TOP", UI.MapContainer, "TOP", 0, 0)
UI.MapContainer.Title:SetText("|cffffd100" .. L["Select a map..."] .. "|r")

UI.MapContainer.Viewport = CreateFrame("Frame", nil, UI.MapContainer)
UI.MapContainer.Viewport:SetPoint("TOPLEFT", UI.MapContainer, "TOPLEFT", 10, -30)
UI.MapContainer.Viewport:SetPoint("BOTTOMRIGHT", UI.MapContainer, "BOTTOMRIGHT", -10, 40)
UI.MapContainer.Viewport:SetClipsChildren(true) 
UI.MapContainer.Viewport:EnableMouse(true)
UI.MapContainer.Viewport:RegisterForDrag("LeftButton")

UI.MapContainer.Canvas = CreateFrame("Frame", nil, UI.MapContainer.Viewport)
UI.MapContainer.Canvas:SetPoint("CENTER")
UI.MapContainer.Canvas:SetMovable(true)

UI.MapContainer.Viewport:SetScript("OnDragStart", function() UI.MapContainer.Canvas:StartMoving() end)
UI.MapContainer.Viewport:SetScript("OnDragStop", function() UI.MapContainer.Canvas:StopMovingOrSizing() end)

UI.MapContainer.Viewport:SetScript("OnMouseWheel", function(self, delta)
    local currentScale = UI.MapContainer.Canvas:GetScale()
    local newScale = currentScale + (delta * 0.1)
    if newScale < 0.2 then newScale = 0.2 end
    if newScale > 4.0 then newScale = 4.0 end
    UI.MapContainer.Canvas:SetScale(newScale)
end)

UI.MapContainer.Tiles = {}
UI.MapContainer.Pins = {}

UI.MapContainer.FloorText = UI.MapContainer:CreateFontString(nil, "OVERLAY")
UI.MapContainer.FloorText:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 14, "NONE")
UI.MapContainer.FloorText:SetPoint("BOTTOM", UI.MapContainer, "BOTTOM", 0, 10)
UI.MapContainer.FloorText:SetText(L["Floor %d"]:format(1))

UI.MapContainer.PrevButton = CreateFrame("Button", nil, UI.MapContainer, "UIPanelButtonTemplate")
UI.MapContainer.PrevButton:SetSize(30, 30)
UI.MapContainer.PrevButton:SetPoint("RIGHT", UI.MapContainer.FloorText, "LEFT", -15, 0)
UI.MapContainer.PrevButton:SetText("<")
E:GetModule("Skins"):HandleButton(UI.MapContainer.PrevButton)

UI.MapContainer.NextButton = CreateFrame("Button", nil, UI.MapContainer, "UIPanelButtonTemplate")
UI.MapContainer.NextButton:SetSize(30, 30)
UI.MapContainer.NextButton:SetPoint("LEFT", UI.MapContainer.FloorText, "RIGHT", 15, 0)
UI.MapContainer.NextButton:SetText(">")
E:GetModule("Skins"):HandleButton(UI.MapContainer.NextButton)

local currentMapGroup = {}
local currentFloorIndex = 1

function AUI:DrawDelveMap(mapID, delveName)
    if not mapID then return end
    AUI.CurrentMapID = mapID
    UI.MapContainer.Title:SetText("|cffffd100" .. (delveName or L["Map"]) .. "|r")

    UI.MapContainer.Canvas:ClearAllPoints()
    UI.MapContainer.Canvas:SetPoint("CENTER")

    for _, t in ipairs(UI.MapContainer.Tiles) do t:Hide() end
    for _, p in ipairs(UI.MapContainer.Pins) do p:Hide() end 

    local layers = C_Map.GetMapArtLayers(mapID)
    if not layers or not layers[1] then return end
    local layer = layers[1]
    local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
    
    if not textures or #textures == 0 then return end

    UI.MapContainer.Canvas:SetSize(layer.layerWidth, layer.layerHeight)

    local scaleX = UI.MapContainer.Viewport:GetWidth() / layer.layerWidth
    local scaleY = UI.MapContainer.Viewport:GetHeight() / layer.layerHeight
    local scale = math.min(scaleX, scaleY) * 1.25
    UI.MapContainer.Canvas:SetScale(scale)

    local numCols = math.ceil(layer.layerWidth / layer.tileWidth)

    for i, fileDataID in ipairs(textures) do
        local row = math.floor((i - 1) / numCols)
        local col = (i - 1) % numCols
        local offsetX = col * layer.tileWidth
        local offsetY = row * layer.tileHeight

        local tex = UI.MapContainer.Tiles[i]
        if not tex then
            tex = UI.MapContainer.Canvas:CreateTexture(nil, "BACKGROUND")
            UI.MapContainer.Tiles[i] = tex
        end
        
        if type(fileDataID) == "table" and fileDataID.fileDataIDs then
            tex:SetTexture(fileDataID.fileDataIDs[1])
        else
            tex:SetTexture(fileDataID)
        end
        
        tex:SetSize(layer.tileWidth, layer.tileHeight)
        tex:SetPoint("TOPLEFT", UI.MapContainer.Canvas, "TOPLEFT", offsetX, -offsetY)
        tex:Show()
    end
    
    if UI.PinToggle:GetChecked() and AUI.DelveDB and AUI.DelveDB.MapPins and AUI.DelveDB.MapPins[mapID] then
        local pinIndex = 1
        for dbIndex, pinData in ipairs(AUI.DelveDB.MapPins[mapID]) do
            local pin = UI.MapContainer.Pins[pinIndex]
            if not pin then
                pin = CreateFrame("Button", nil, UI.MapContainer.Canvas)
                pin:SetSize(18, 18)
                pin:RegisterForClicks("RightButtonUp")
                
                pin.Icon = pin:CreateTexture(nil, "OVERLAY")
                pin.Icon:SetAllPoints()
                
                pin.Glow = pin:CreateTexture(nil, "BACKGROUND")
                pin.Glow:SetSize(30, 30)
                pin.Glow:SetPoint("CENTER", pin, "CENTER", 0, 0)
                pin.Glow:SetTexture("Interface\\AddOns\\ElvUI\\Core\\Media\\Textures\\GlowTex")
                
                pin:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(self.pinName, 1, 0.82, 0)
                    GameTooltip:AddLine(L["<Shift + Right-click> to delete"], 1, 0.2, 0.2)
                    GameTooltip:Show()
                end)
                pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
                
                pin:SetScript("OnClick", function(self, button)
                    if button == "RightButton" and IsShiftKeyDown() then
                        table.remove(AUI.DelveDB.MapPins[self.mapID], self.dbIndex)
                        AUI:DrawDelveMap(self.mapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
                        if AUI.UpdateWorldMapPins then AUI:UpdateWorldMapPins() end
                        GameTooltip:Hide()
                    end
                end)
                
                UI.MapContainer.Pins[pinIndex] = pin
            end
            
            pin.mapID = mapID
            pin.dbIndex = dbIndex
            
            if pinData.type == "Banner" then
                pin.Icon:SetTexture("Interface\\Icons\\inv_banner_03")
                pin.Glow:SetVertexColor(1, 0.8, 0, 0.8) 
            elseif pinData.type == "Checkpoint" then
                pin.Icon:SetTexture("Interface\\Icons\\spell_holy_resurrection")
                pin.Glow:SetVertexColor(0.2, 0.8, 1, 0.8)
            else
                pin.Icon:SetTexture("Interface\\Icons\\inv_misc_bag_08") 
                pin.Glow:SetVertexColor(0, 1, 0.8, 0.8) 
            end
            pin.pinName = pinData.name or pinData.type
            
            local px = pinData.x * layer.layerWidth
            local py = -(pinData.y * layer.layerHeight)
            pin:SetPoint("CENTER", UI.MapContainer.Canvas, "TOPLEFT", px, py)
            pin:Show()
            pinIndex = pinIndex + 1
        end
    end
end

function AUI:OpenDelveMap(mapID, delveName)
    currentMapGroup = {}
    currentFloorIndex = 1

    local overrideGroups = {
        [2547] = { {mapID=2577, name=L["Entrance"]}, {mapID=2578, name=L["Staircase"]}, {mapID=2547, name=L["Main area"]} },
        [2577] = { {mapID=2577, name=L["Entrance"]}, {mapID=2578, name=L["Staircase"]}, {mapID=2547, name=L["Main area"]} },
        [2578] = { {mapID=2577, name=L["Entrance"]}, {mapID=2578, name=L["Staircase"]}, {mapID=2547, name=L["Main area"]} }
    }

    if overrideGroups[mapID] then
        currentMapGroup = overrideGroups[mapID]
    else
        local groupID = C_Map.GetMapGroupID(mapID)
        if groupID then
            local members = C_Map.GetMapGroupMembersInfo(groupID)
            if members and #members > 0 then
                currentMapGroup = members
            end
        end
    end
    
    if #currentMapGroup == 0 then
        for _, d in ipairs(AUI.DelveMasterList) do
            if d.locName == delveName or d.internalMapID == mapID then
                local primaryMap = d.internalMapID
                local layers = primaryMap and C_Map.GetMapArtLayers(primaryMap)
                if not layers or not layers[1] then
                    primaryMap = d.zoneMapID
                end
                table.insert(currentMapGroup, {mapID = primaryMap, name = L["Floor %d"]:format(1)})
                if d.extraMapIDs then
                    for _, eID in ipairs(d.extraMapIDs) do
                        local isDup = false
                        for _, e in ipairs(currentMapGroup) do if e.mapID == eID then isDup = true; break end end
                        if not isDup then table.insert(currentMapGroup, {mapID = eID, name = L["Floor %d"]:format(#currentMapGroup + 1)}) end
                    end
                end
                mapID = primaryMap
                break
            end
        end
    end
    
    if #currentMapGroup == 0 then
        table.insert(currentMapGroup, {mapID = mapID, name = delveName})
    end

    for i, m in ipairs(currentMapGroup) do
        if m.mapID == mapID then
            currentFloorIndex = i
            break
        end
    end

    if #currentMapGroup > 1 then
        UI.MapContainer.PrevButton:Show()
        UI.MapContainer.NextButton:Show()
        UI.MapContainer.FloorText:Show()
        UI.MapContainer.FloorText:SetText(currentMapGroup[currentFloorIndex].name or L["Floor %d"]:format(currentFloorIndex))
    else
        UI.MapContainer.PrevButton:Hide()
        UI.MapContainer.NextButton:Hide()
        UI.MapContainer.FloorText:Hide()
    end

    AUI:DrawDelveMap(mapID, delveName)
end

UI.MapContainer.PrevButton:SetScript("OnClick", function()
    if currentFloorIndex > 1 then
        currentFloorIndex = currentFloorIndex - 1
        local m = currentMapGroup[currentFloorIndex]
        UI.MapContainer.FloorText:SetText(m.name or L["Floor %d"]:format(currentFloorIndex))
        AUI:DrawDelveMap(m.mapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
end)

UI.MapContainer.NextButton:SetScript("OnClick", function()
    if currentFloorIndex < #currentMapGroup then
        currentFloorIndex = currentFloorIndex + 1
        local m = currentMapGroup[currentFloorIndex]
        UI.MapContainer.FloorText:SetText(m.name or L["Floor %d"]:format(currentFloorIndex))
        AUI:DrawDelveMap(m.mapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
end)

-- =====================================================================
-- 9. DIE NORMALE BLIZZARD WELTKARTE (M)
-- =====================================================================
local WorldMapPins = {}

function AUI:UpdateWorldMapPins()
    for _, p in ipairs(WorldMapPins) do p:Hide() end
    
    local showPins = true
    if E.db.AUI and E.db.AUI.map and E.db.AUI.map.delvePins ~= nil then
        showPins = E.db.AUI.map.delvePins
    else
        showPins = UI.PinToggle:GetChecked()
    end
    
    if not showPins or not WorldMapFrame:IsShown() then return end

    local mapID = WorldMapFrame:GetMapID()
    if not mapID or not AUI.DelveDB or not AUI.DelveDB.MapPins or not AUI.DelveDB.MapPins[mapID] then return end

    local canvas = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child or WorldMapFrame:GetCanvas()
    if not canvas then return end

    local canvasWidth = canvas:GetWidth()
    local canvasHeight = canvas:GetHeight()

    local pinIndex = 1
    for dbIndex, pinData in ipairs(AUI.DelveDB.MapPins[mapID]) do
        local pin = WorldMapPins[pinIndex]
        if not pin then
            pin = CreateFrame("Button", nil, canvas)
            pin:SetSize(16, 16)
            
            pin:RegisterForClicks("RightButtonUp")
            pin:SetFrameStrata("DIALOG")
            pin:SetFrameLevel(5000)
            
            pin.Icon = pin:CreateTexture(nil, "OVERLAY")
            pin.Icon:SetAllPoints()
            pin.Glow = pin:CreateTexture(nil, "BACKGROUND")
            pin.Glow:SetSize(26, 26)
            pin.Glow:SetPoint("CENTER")
            pin.Glow:SetTexture("Interface\\AddOns\\ElvUI\\Core\\Media\\Textures\\GlowTex")
            
            pin:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.pinName, 1, 0.82, 0)
                GameTooltip:AddLine(L["<Shift + Right-click> to delete"], 1, 0.2, 0.2)
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
            
            pin:SetScript("OnClick", function(self, button)
                if button == "RightButton" and IsShiftKeyDown() then
                    table.remove(AUI.DelveDB.MapPins[self.mapID], self.dbIndex)
                    AUI:UpdateWorldMapPins()
                    if AUI_DelveInfoFrame and AUI_DelveInfoFrame:IsShown() and AUI.CurrentMapID == self.mapID then
                        AUI:DrawDelveMap(self.mapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
                    end
                    GameTooltip:Hide()
                end
            end)
            
            WorldMapPins[pinIndex] = pin
        end
        
        pin:SetParent(canvas)
        pin.mapID = mapID
        pin.dbIndex = dbIndex

        if pinData.type == "Banner" then
            pin.Icon:SetTexture("Interface\\Icons\\inv_banner_03")
            pin.Glow:SetVertexColor(1, 0.8, 0, 0.8)
        elseif pinData.type == "Checkpoint" then
            pin.Icon:SetTexture("Interface\\Icons\\spell_holy_resurrection")
            pin.Glow:SetVertexColor(0.2, 0.8, 1, 0.8)
        else
            pin.Icon:SetTexture("Interface\\Icons\\inv_misc_bag_08")
            pin.Glow:SetVertexColor(0, 1, 0.8, 0.8)
        end
        pin.pinName = pinData.name or pinData.type

        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", pinData.x * canvasWidth, -(pinData.y * canvasHeight))
        pin:Show()
        pinIndex = pinIndex + 1
    end
end

hooksecurefunc(WorldMapFrame, "OnMapChanged", function() AUI:UpdateWorldMapPins() end)
WorldMapFrame:HookScript("OnShow", function() AUI:UpdateWorldMapPins() end)
WorldMapFrame:HookScript("OnHide", function()
    for _, p in ipairs(WorldMapPins) do p:Hide() end
end)

-- =====================================================================
-- 10. IMPORT & EXPORT
-- =====================================================================
UI.SyncButton = CreateFrame("Button", nil, UI.MapContainer, "UIPanelButtonTemplate")
UI.SyncButton:SetSize(120, 26)
UI.SyncButton:SetPoint("BOTTOMRIGHT", UI.MapContainer, "BOTTOMRIGHT", -10, 0)
UI.SyncButton:SetText(L["Share Pins"])
E:GetModule("Skins"):HandleButton(UI.SyncButton)

local SyncFrame = CreateFrame("Frame", "AUI_DelveSyncFrame", UI, "BackdropTemplate")
SyncFrame:SetSize(400, 250)
SyncFrame:SetPoint("CENTER", UI, "CENTER", 0, 0)
SyncFrame:SetTemplate("Transparent")
SyncFrame:SetFrameStrata("DIALOG")
SyncFrame:Hide()

SyncFrame.Title = SyncFrame:CreateFontString(nil, "OVERLAY")
SyncFrame.Title:FontTemplate(E.Libs.LSM:Fetch("font", "Expressway"), 16, "NONE")
SyncFrame.Title:SetPoint("TOP", 0, -10)
SyncFrame.Title:SetText(L["Import / Export Pins"])

SyncFrame.Close = CreateFrame("Button", nil, SyncFrame, "UIPanelCloseButton")
SyncFrame.Close:SetPoint("TOPRIGHT", -4, -4)
E:GetModule("Skins"):HandleCloseButton(SyncFrame.Close)

SyncFrame.ScrollBG = CreateFrame("Frame", nil, SyncFrame, "BackdropTemplate")
SyncFrame.ScrollBG:SetTemplate("Default")
SyncFrame.ScrollBG:SetPoint("TOPLEFT", 15, -40)
SyncFrame.ScrollBG:SetPoint("BOTTOMRIGHT", -35, 50)

SyncFrame.Scroll = CreateFrame("ScrollFrame", "AUI_DelveSyncScrollFrame", SyncFrame.ScrollBG, "UIPanelScrollFrameTemplate")
SyncFrame.Scroll:SetPoint("TOPLEFT", 5, -5)
SyncFrame.Scroll:SetPoint("BOTTOMRIGHT", -25, 5)

if AUI_DelveSyncScrollFrameScrollBar and E:GetModule("Skins").HandleScrollBar then
    E:GetModule("Skins"):HandleScrollBar(AUI_DelveSyncScrollFrameScrollBar)
end

SyncFrame.EditBox = CreateFrame("EditBox", nil, SyncFrame.Scroll)
SyncFrame.EditBox:SetMultiLine(true)
SyncFrame.EditBox:SetFontObject(ChatFontNormal)
SyncFrame.EditBox:SetWidth(320)
SyncFrame.EditBox:SetAutoFocus(false)
SyncFrame.EditBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
SyncFrame.Scroll:SetScrollChild(SyncFrame.EditBox)

SyncFrame.ScrollBG:SetScript("OnMouseDown", function() SyncFrame.EditBox:SetFocus() end)

SyncFrame.BtnExport = CreateFrame("Button", nil, SyncFrame, "UIPanelButtonTemplate")
SyncFrame.BtnExport:SetSize(100, 24)
SyncFrame.BtnExport:SetPoint("BOTTOMLEFT", 20, 10)
SyncFrame.BtnExport:SetText(L["Export"])
E:GetModule("Skins"):HandleButton(SyncFrame.BtnExport)

SyncFrame.BtnImport = CreateFrame("Button", nil, SyncFrame, "UIPanelButtonTemplate")
SyncFrame.BtnImport:SetSize(100, 24)
SyncFrame.BtnImport:SetPoint("BOTTOMRIGHT", -20, 10)
SyncFrame.BtnImport:SetText("Importieren")
E:GetModule("Skins"):HandleButton(SyncFrame.BtnImport)

UI.SyncButton:SetScript("OnClick", function()
    SyncFrame.EditBox:SetText("")
    SyncFrame:Show()
end)

SyncFrame.BtnExport:SetScript("OnClick", function()
    local str = ""
    for mapID, pins in pairs(AUI.DelveDB.MapPins) do
        for _, pin in ipairs(pins) do
            local n = pin.name:gsub(":", ""):gsub("|", "")
            str = str .. mapID .. ":" .. pin.x .. ":" .. pin.y .. ":" .. pin.type .. ":" .. n .. "|"
        end
    end
    SyncFrame.EditBox:SetText(str)
    SyncFrame.EditBox:HighlightText()
    print("|cff00ffd2A-UI:|r " .. L["Pins exported. Use Ctrl+C to copy!"])
end)

SyncFrame.BtnImport:SetScript("OnClick", function()
    local str = SyncFrame.EditBox:GetText()
    if not str or str == "" then return end
    local count = 0
    for mapStr in string.gmatch(str, "([^|]+)") do
        local mapID, x, y, pType, name = string.match(mapStr, "(%d+):([%d%.]+):([%d%.]+):([^:]+):([^:]+)")
        if mapID and x and y and pType and name then
            mapID = tonumber(mapID); x = tonumber(x); y = tonumber(y)
            if not AUI.DelveDB.MapPins[mapID] then AUI.DelveDB.MapPins[mapID] = {} end
            
            local isDuplicate = false
            for _, pin in ipairs(AUI.DelveDB.MapPins[mapID]) do
                if pin.type == pType then
                    local dx = pin.x - x
                    local dy = pin.y - y
                    local dist = math.sqrt(dx*dx + dy*dy)
                    if dist < 0.02 then isDuplicate = true; break end
                end
            end
            if not isDuplicate then
                table.insert(AUI.DelveDB.MapPins[mapID], {x = x, y = y, type = pType, name = name})
                count = count + 1
            end
        end
    end
    print("|cff00ffd2A-UI:|r " .. L["%d new pins imported!"]:format(count))
    SyncFrame:Hide()
    if UI.MapContainer:IsShown() and AUI.CurrentMapID then
        AUI:DrawDelveMap(AUI.CurrentMapID, UI.MapContainer.Title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    if AUI.UpdateWorldMapPins then AUI:UpdateWorldMapPins() end
end)


-- =====================================================================
-- 11. UI UPDATEN & ANZEIGEN
-- =====================================================================
local function GetTopFromTable(t)
    local topName, topVal = "-", 0
    if not t then return topName end
    for name, val in pairs(t) do
        if val > topVal then topVal = val; topName = name end
    end
    return topName, topVal
end

function AUI:UpdateDelveUI()
    if not AUI.DelveDB then AUI:InitDelveDatabase() end
    local db = AUI.DelveDB
    if not db then return end 

    -- ================= ACCOUNT STATS =================
    UI.Stats.TotalRuns:SetText(db.TotalRuns or 0)
    UI.Stats.TotalFails:SetText(db.TotalFails or 0)
    UI.Stats.TotalDeaths:SetText(db.TotalDeaths or 0)
    
    UI.Stats.TotalCurios:SetText(db.TotalCurios or 0)
    UI.Stats.TotalBanners:SetText(db.TotalBanners or 0)
    
    local topChar, charRuns = GetTopFromTable(db.RunsPerCharacter)
    local topSpec, specRuns = GetTopFromTable(db.RunsPerSpec)
    local topRole, roleRuns = GetTopFromTable(db.RunsPerRole)
    local topDelve = "-"
    local topDelveRuns = 0
    for name, data in pairs(db.DelveDetails) do
        if data.runs > topDelveRuns then topDelveRuns = data.runs; topDelve = name end
    end
    
    UI.Stats.TopChar:SetText(topChar ~= "-" and (topChar .. " (" .. charRuns .. ")") or "-")
    UI.Stats.TopSpec:SetText(topSpec ~= "-" and (topSpec .. " (" .. specRuns .. ")") or "-")
    UI.Stats.TopRole:SetText(topRole ~= "-" and (topRole .. " (" .. roleRuns .. ")") or "-")
    UI.Stats.MostPlayedDelve:SetText(topDelve ~= "-" and (topDelve .. " (" .. topDelveRuns .. ")") or "-")

    local highestTier = 0
    for name, data in pairs(db.DelveDetails) do
        if data.maxTier and data.maxTier > highestTier then
            highestTier = data.maxTier
        end
    end
    if highestTier > 0 then
        UI.Stats.HighestTier:SetText(L["Tier %s"]:format(tostring(highestTier)))
    else
        UI.Stats.HighestTier:SetText("-")
    end

    local bestDName, bestDTier, bestDTime = "-", "-", 999999
    for dName, tiers in pairs(db.BestTimes) do
        for tier, time in pairs(tiers) do
            if time < bestDTime then bestDTime = time; bestDName = dName; bestDTier = tier end
        end
    end
    
    if bestDTime ~= 999999 then
        local mins = math.floor(bestDTime / 60); local secs = math.floor(bestDTime % 60)
        UI.Stats.BestDelveName:SetText(L["%s (Tier %s)"]:format(bestDName, tostring(bestDTier)))
        UI.Stats.BestDelveTime:SetText(mins .. "m " .. secs .. "s")
    else
        UI.Stats.BestDelveName:SetText("-"); UI.Stats.BestDelveTime:SetText("-")
    end

    if db.LastFail and db.LastFail.delveName ~= "Keine" then
        UI.Stats.LastFailDelve:SetText(L["%s (Tier %s)"]:format(db.LastFail.delveName, tostring(db.LastFail.tier)))
        UI.Stats.LastFailChar:SetText(db.LastFail.charName .. " - " .. db.LastFail.spec)
        UI.Stats.LastFailDate:SetText(db.LastFail.date)
    else
        UI.Stats.LastFailDelve:SetText("-"); UI.Stats.LastFailChar:SetText("-"); UI.Stats.LastFailDate:SetText("-")
    end

    -- ================= CHARAKTER STATS =================
    local charKey = UnitName("player") .. "-" .. GetRealmName()
    local cdb = db.Characters and db.Characters[charKey]
    if cdb then
        UI.CharStats.TotalRuns:SetText(cdb.TotalRuns or 0)
        UI.CharStats.TotalFails:SetText(cdb.TotalFails or 0)
        UI.CharStats.TotalDeaths:SetText(cdb.TotalDeaths or 0)
        UI.CharStats.TotalCurios:SetText(cdb.TotalCurios or 0)
        UI.CharStats.TotalBanners:SetText(cdb.TotalBanners or 0)
        
        local cTopSpec, cSpecRuns = GetTopFromTable(cdb.RunsPerSpec)
        local cTopRole, cRoleRuns = GetTopFromTable(cdb.RunsPerRole)
        
        UI.CharStats.TopSpec:SetText(cTopSpec ~= "-" and (cTopSpec .. " (" .. cSpecRuns .. ")") or "-")
        UI.CharStats.TopRole:SetText(cTopRole ~= "-" and (cTopRole .. " (" .. cRoleRuns .. ")") or "-")
        
        local cTopDelve = "-"
        local cTopDelveRuns = 0
        local cMaxTier = 0
        for dName, data in pairs(cdb.DelveDetails or {}) do
            if data.runs > cTopDelveRuns then cTopDelveRuns = data.runs; cTopDelve = dName end
            if (data.maxTier or 0) > cMaxTier then cMaxTier = data.maxTier end
        end
        UI.CharStats.MostPlayedDelve:SetText(cTopDelve ~= "-" and (cTopDelve .. " (" .. cTopDelveRuns .. ")") or "-")
        UI.CharStats.HighestTier:SetText(cMaxTier > 0 and L["Tier %s"]:format(tostring(cMaxTier)) or "-")
        UI.CharStats.LastPlayed:SetText(cdb.LastPlayed or "-")
        
        local cBestName, cBestTier, cBestTime = "-", "-", 999999
        for dName, tiers in pairs(cdb.BestTimes or {}) do
            for tier, time in pairs(tiers) do
                if time < cBestTime then cBestTime = time; cBestName = dName; cBestTier = tier end
            end
        end
        
        if cBestTime ~= 999999 then
            local mins = math.floor(cBestTime / 60); local secs = math.floor(cBestTime % 60)
            UI.CharStats.BestDelveName:SetText(L["%s (Tier %s)"]:format(cBestName, tostring(cBestTier)))
            UI.CharStats.BestDelveTime:SetText(mins .. "m " .. secs .. "s")
        else
            UI.CharStats.BestDelveName:SetText("-"); UI.CharStats.BestDelveTime:SetText("-")
        end
        
        if cdb.LastFail and cdb.LastFail.delveName ~= "Keine" then
            UI.CharStats.LastFailDelve:SetText(L["%s (Tier %s)"]:format(cdb.LastFail.delveName, tostring(cdb.LastFail.tier)))
            UI.CharStats.LastFailDate:SetText(cdb.LastFail.date)
        else
            UI.CharStats.LastFailDelve:SetText("-")
            UI.CharStats.LastFailDate:SetText("-")
        end
    end

    -- ================================================================
    -- FORTSCHRITTSBALKEN AKTUALISIEREN (Dynamisch über C_DelvesUI)
    -- ================================================================
    
    local seasonNum = (C_DelvesUI and C_DelvesUI.GetCurrentDelvesSeasonNumber and C_DelvesUI.GetCurrentDelvesSeasonNumber()) or 2
    if seasonNum < 1 then seasonNum = 2 end
    UI.JourneyBtn.Title:SetText(string.format("|cffffd100" .. L["Delves Journey (Season %d)"] .. "|r", seasonNum))

    local jID = (C_DelvesUI and C_DelvesUI.GetDelvesFactionForSeason and C_DelvesUI.GetDelvesFactionForSeason()) or 2742
    if not jID or jID == 0 then jID = 2742 end

    local jRenownInfo = C_MajorFactions and C_MajorFactions.GetMajorFactionData(jID)
    local jRepData = C_Reputation and C_Reputation.GetFactionDataByID(jID)
    
    local jName, jLevel, jCur, jMax = "Tiefenreise", 0, 0, 1
    if jRenownInfo then
        jName = jRenownInfo.name or jName
        jLevel = jRenownInfo.renownLevel or 0
        local isMaxed = C_MajorFactions.HasMaximumRenown(jID)
        jCur = isMaxed and 1 or (jRenownInfo.renownReputationEarned or 0)
        jMax = isMaxed and 1 or (jRenownInfo.renownLevelThreshold or 1)
    elseif jRepData then
        jName = jRepData.name or jName
        jLevel = jRepData.reaction or 0
        local min = jRepData.currentReactionThreshold or jRepData.bottomValue or 0
        jMax = jRepData.nextReactionThreshold or jRepData.topValue or 1
        jMax = jMax - min
        if jMax <= 0 then jMax = 1 end
        jCur = jRepData.currentStanding - min
    end
    
    UI.JourneyBtn.Status:SetMinMaxValues(0, jMax)
    UI.JourneyBtn.Status:SetValue(jCur)
    
    if jMax == 1 and jCur == 1 then
        UI.JourneyBtn.Text:SetText(string.format(L["Tier %s  |  Max"], tostring(jLevel)))
    else
        UI.JourneyBtn.Text:SetText(string.format(L["Tier %s  |  %d / %d XP"], tostring(jLevel), jCur, jMax))
    end
    
    local valID = (C_DelvesUI and C_DelvesUI.GetFactionForCompanion and C_DelvesUI.GetFactionForCompanion()) or 2744
    if not valID or valID == 0 then valID = 2744 end

    local friend = C_GossipInfo and C_GossipInfo.GetFriendshipReputation and C_GossipInfo.GetFriendshipReputation(valID) 
    local rankInfo = C_GossipInfo and C_GossipInfo.GetFriendshipReputationRanks and C_GossipInfo.GetFriendshipReputationRanks(valID) 
    local compRep = C_Reputation and C_Reputation.GetFactionDataByID(valID) 
    
    local cName = "Valeera Sanguinar"
    local cLevel = "--"
    local cCur, cMax = 0, 1
    
    if friend and friend.name then cName = friend.name end 
    if compRep and compRep.name then cName = compRep.name end 
    
    if rankInfo and rankInfo.currentLevel then cLevel = tostring(rankInfo.currentLevel) 
    elseif compRep and compRep.reaction then cLevel = tostring(compRep.reaction) end 
    
    if friend and friend.friendshipFactionID and friend.friendshipFactionID > 0 then 
        if friend.nextThreshold and friend.reactionThreshold and friend.nextThreshold > friend.reactionThreshold then 
            cCur = friend.standing - friend.reactionThreshold 
            cMax = friend.nextThreshold - friend.reactionThreshold 
        elseif friend.standing and friend.standing > 0 then 
            cCur, cMax = 1, 1
        end
    elseif compRep then 
        local min = compRep.currentReactionThreshold or compRep.bottomValue or 0 
        local maxVal = compRep.nextReactionThreshold or compRep.topValue or 1 
        if maxVal > min then 
            cCur = compRep.currentStanding - min 
            cMax = maxVal - min 
        end
    end
    
    UI.CompanionBtn.Title:SetText("|cff00ff00" .. cName .. "|r")
    UI.CompanionBtn.Icon:SetTexture("Interface\\Icons\\Achievement_Character_Bloodelf_Female")
    
    UI.CompanionBtn.Status:SetMinMaxValues(0, cMax)
    UI.CompanionBtn.Status:SetValue(cCur)
    
    if cMax == 1 and cCur == 1 then
        UI.CompanionBtn.Text:SetText(string.format(L["Tier %s  |  Max"], cLevel))
    else
        UI.CompanionBtn.Text:SetText(string.format(L["Tier %s  |  %d / %d XP"], cLevel, cCur, cMax))
    end
    
    -- ================================================================
    
    local bountifulData, normalData = AUI:ScanLiveDelves()

    local currentY = -112
    local rowStep = 33

    if #bountifulData == 0 then
        UI.BountifulEmptyText:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, currentY)
        UI.BountifulEmptyText:Show()
        currentY = currentY - 30
        for i = 1, 6 do UI.RightSpalte["Bountiful"..i].frame:Hide() end
    else
        UI.BountifulEmptyText:Hide()
        for i = 1, 6 do
            local row = UI.RightSpalte["Bountiful"..i]
            local data = bountifulData[i]
            if data then
                row.frame:ClearAllPoints()
                row.frame:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, currentY)
                
                row.name:SetText("|cffffd100" .. data.name .. "|r")
                row.frame.delveRawName = data.name 
                row.story:SetText(data.story ~= "Standard" and ("|cffdddddd" .. data.story .. "|r") or "|cff888888(" .. L["Active"] .. ")|r")
                row.stats:SetText(data.stats)
                row.frame.mapID = data.mapID
                local atlas = data.atlas or "delves-bountiful"
                row.frame.icon:SetAtlas(atlas)
                row.frame:Show()
                
                currentY = currentY - rowStep
            else 
                row.frame:Hide() 
            end
        end
    end

    UI.NormalTitle:ClearAllPoints()
    UI.NormalTitle:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, currentY - 6)
    currentY = currentY - 30

    for i = 1, MAX_NORMAL_ROWS do
        local row = UI.RightSpalte["Normal"..i]
        local data = normalData[i]
        if data then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", UI, "TOPLEFT", 20, currentY)
            
            row.name:SetText(data.name)
            row.frame.delveRawName = data.name 
            row.story:SetText(data.story ~= "Standard" and ("|cff888888" .. data.story .. "|r") or "|cff555555(" .. L["Active"] .. ")|r")
            row.stats:SetText(data.stats)
            row.frame.mapID = data.mapID
            local atlas = data.atlas or "delves-normal"
            if not row.frame.icon:SetAtlas(atlas) and not row.frame.icon:GetAtlas() then row.frame.icon:SetAtlas("Dungeon") end
            row.frame:Show()
            
            currentY = currentY - rowStep
        else 
            row.frame:Hide() 
        end
    end

    if currentDelve.isActive then
        local activeMapID
        for _, d in ipairs(AUI.DelveMasterList) do
            if d.locName == currentDelve.name then
                activeMapID = d.internalMapID or d.zoneMapID
                local fallbackMap = C_Map.GetBestMapForUnit("player")
                if d.extraMapIDs then
                    for _, eID in ipairs(d.extraMapIDs) do
                        if eID == fallbackMap then activeMapID = eID; break end
                    end
                end
                break
            end
        end
        if activeMapID then
            AUI:OpenDelveMap(activeMapID, currentDelve.name)
            if not UI.MapContainer:IsShown() and not UI.StatsContainer:IsShown() and not UI.CharStatsContainer:IsShown() then
                SetActiveTab("MAP")
            end
        end
    else
        if not UI.MapContainer:IsShown() and not UI.StatsContainer:IsShown() and not UI.CharStatsContainer:IsShown() then
            SetActiveTab("STATS")
        end
        if not AUI.CurrentMapLoaded then
            local fallbackData = bountifulData[1] or normalData[1]
            if fallbackData then
                AUI:OpenDelveMap(fallbackData.mapID, fallbackData.name)
                AUI.CurrentMapLoaded = true
            end
        end
    end
end

E:RegisterChatCommand("delves", function(msg)
    if msg == "debug" then
        local mapID = C_Map.GetBestMapForUnit("player")
        local wMap = WorldMapFrame and WorldMapFrame:GetMapID()
        local inScenario = C_Scenario.IsInScenario()
        local scenName = inScenario and select(1, C_Scenario.GetInfo()) or L["No active scenario"]
        print("|cff00ffd2A-UI Debug:|r PlayerMap: " .. tostring(mapID) .. " | WorldMap: " .. tostring(wMap) .. " | Szenario: " .. tostring(scenName))
        return
    end

    if AUI_DelveInfoFrame:IsShown() then
        AUI_DelveInfoFrame:Hide()
    else
        AUI:UpdateDelveUI()
        AUI_DelveInfoFrame:Show()
    end
end)