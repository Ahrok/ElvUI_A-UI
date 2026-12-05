--==========================================================================--
-- ElvUI_A-UI - Optionen zusammenfassen (v1.0)
-- Wird als letztes geladen: haengt thematisch zusammengehoerige Optionsseiten unter eine gemeinsame
-- Seite (ElvUI zeigt sie im Baum als Unterpunkte). Fehlt die Oberseite (z. B. kein Buff-Tracker in
-- Retail), bleibt die Unterseite, wo sie ist.
--==========================================================================--
local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

-- { Oberseite, Unterseite, Reihenfolge, neuer Name der Oberseite (optional) }
local MERGE = {
    { 'map',           'mapZoom',    10, 'Map & travel' },
    { 'map',           'taxiButton', 20 },
    { 'buffs',         'buffFach',   10 },
    { 'buffs',         'xpbuffs',    20 },
    { 'talentPlanner', 'rankUpdate', 10, 'Talents & spell ranks' },
    { 'unitframes',    'tags',       90 },
}

function AUI:MergeOptions()
    local root = E.Options and E.Options.args and E.Options.args.AUI
    local args = root and root.args
    if not args then return end
    for _, m in ipairs(MERGE) do
        local parent, child = args[m[1]], args[m[2]]
        if parent and child and parent.args then
            child.order = 1000 + m[3]        -- Unterseiten nach den eigenen Einstellungen der Oberseite
            parent.args[m[2]] = child
            args[m[2]] = nil
            if m[4] then parent.name = L[m[4]] end
        end
    end
    local ACR = E.Libs and E.Libs.AceConfigRegistry
    if ACR then ACR:NotifyChange('ElvUI') end
end

do
    local orig = AUI.InsertOptions
    if orig and not AUI.auiMergeOptionsHooked then
        AUI.InsertOptions = function(...)
            orig(...)
            AUI:MergeOptions()
        end
        AUI.auiMergeOptionsHooked = true
    end
end
