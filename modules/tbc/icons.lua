local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

AUI.MicroIcons = {
    { name = L["Character"],       id = "portrait", blizzBtn = "CharacterMicroButton" },
    { name = L["Spellbook"], id = "Interface\\Icons\\INV_Misc_Book_09", blizzBtn = "SpellbookMicroButton" },
    { name = L["Talents"],         id = "Interface\\Icons\\Ability_Marksmanship", blizzBtn = "TalentMicroButton" },
    { name = L["Questlog"],        id = "Interface\\Icons\\INV_Scroll_03",        blizzBtn = "QuestLogMicroButton" },
    { name = L["Guild"],           id = "Interface\\Icons\\INV_Shirt_GuildTabard_01", blizzBtn = "SocialsMicroButton" },
    { name = "Gruppensuche",       id = "Interface\\Icons\\INV_Misc_Eye_01",      blizzBtn = "AUI_LFGButton" },
    { name = L["Menu"],            id = "Interface\\Icons\\INV_Misc_Gear_01",     blizzBtn = "MainMenuMicroButton" },
    { name = L["Mail"],            id = "Interface\\Icons\\INV_Letter_15",        blizzBtn = "AUI_MailButton" },
    { name = L["Calendar"],        id = "dynamic_a",                              blizzBtn = "AUI_CalendarButton" },
    { name = L["Teleports"], id = "134414",                        blizzBtn = "AUI_TeleportButton" },
    { name = L["Alts"], id = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", blizzBtn = "AUI_AltsButton" },
}

AUI.CuratedIconsList = {
    [1] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material12.tga"] = "Material", ["Interface\\Icons\\Achievement_Character_Human_Male"] = L["Human"], ["Interface\\Icons\\Achievement_Character_Orc_Male"] = L["Orc"] },
    [2] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material25.tga"] = "Material", ["Interface\\Icons\\Trade_Blacksmithing"] = L["Anvil & Hammer"], ["Interface\\Icons\\INV_Misc_Book_08"] = L["Blue Book"], ["Interface\\Icons\\INV_Misc_Book_07"] = L["Green Book"] },
    [3] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material07.tga"] = "Material", ["Interface\\Icons\\Spell_Nature_NatureTouchGrow"] = L["Classic (Talent Tree)"], ["Interface\\Icons\\Trade_Engineering"] = L["Gears"], ["Interface\\Icons\\Spell_Holy_HolySmite"] = L["Holy"] },
    [4] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material32.tga"] = "Material", ["Interface\\Icons\\INV_Misc_Map02"] = L["Map"], ["Interface\\Icons\\INV_Scroll_05"] = L["Sealed Parchment"], ["Interface\\Icons\\INV_Scroll_06"] = L["Open Parchment"] },
    [5] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material05.tga"] = "Material", ["Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend"] = L["Handshake"], ["Interface\\Icons\\INV_Misc_Tournaments_banner_Human"] = L["Banner"] },
    [6] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material48.tga"] = "Material", ["Interface\\Icons\\Ability_Warrior_ShieldWall"] = L["Shield"], ["Interface\\Icons\\Achievement_BG_winWSG"] = L["PvP (Swords)"], ["Interface\\Icons\\INV_Misc_GroupNeedMore"] = L["Group Search"] },
    [7] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material06.tga"] = "Material", ["Interface\\Icons\\Trade_Engineering"] = L["Yellow Gear"], ["Interface\\Icons\\INV_Misc_Wrench_01"] = L["Wrench"], ["Interface\\Icons\\INV_Misc_PunchCards_Yellow"] = L["Punch Card"] },
    [8] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material15.tga"] = "Material", ["Interface\\Icons\\INV_Letter_15"] = L["Envelope"], ["Interface\\Icons\\INV_Letter_18"] = L["Package"] },
    [9] = { ["dynamic_a"] = "Material", ["dynamic_b"] = L["Red"], ["dynamic_c"] = L["Blue"] },
    [10] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material21.tga"] = "Material", ["Interface\\Icons\\Spell_Arcane_TeleportDalaran"] = L["Portal"] },
    [11] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material33.tga"] = "Material", ["Interface\\Icons\\Achievement_DoubleJeopardy"] = L["Masks"], ["Interface\\Icons\\Spell_Holy_PrayerOfSpirit"] = L["Group"] },
}