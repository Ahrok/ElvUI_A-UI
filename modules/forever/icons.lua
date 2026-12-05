local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

    AUI.MicroIcons = {
        { name = L["Character"],       id = "portrait",                                 blizzBtn = "CharacterMicroButton" },
        { name = L["Spellbook"], id = "Interface\\Icons\\INV_Misc_Book_09", blizzBtn = "SpellbookMicroButton" },
        { name = L["Talents"],         id = "Interface\\Icons\\Ability_Marksmanship",   blizzBtn = "TalentMicroButton" },
        { name = L["Questlog"],        id = "Interface\\Icons\\INV_Scroll_03",          blizzBtn = "QuestLogMicroButton" },
        { name = L["Guild & Communities"], id = "Interface\\Icons\\INV_Shirt_GuildTabard_01", blizzBtn = (_G["GuildMicroButton"] and "GuildMicroButton") or "SocialsMicroButton" },
        { name = L["Legacy"], id = "Interface\\Icons\\Achievement_GuildPerk_HonorableMention", blizzBtn = "AchievementMicroButton" },
        { name = L["Group Finder"], id = "Interface\\Icons\\INV_Misc_Eye_01", blizzBtn = "AUI_LFGButton" },
        { name = L["Menu"],            id = "Interface\\Icons\\INV_Misc_Gear_01",       blizzBtn = "MainMenuMicroButton" },
        { name = L["Help"],            id = "Interface\\Icons\\INV_Misc_QuestionMark",  blizzBtn = "HelpMicroButton" },
        { name = L["Mail"],            id = "Interface\\Icons\\INV_Letter_15",          blizzBtn = "AUI_MailButton" },
        { name = L["Calendar"],        id = "dynamic_a",                                blizzBtn = "AUI_CalendarButton" },
        { name = L["Teleports"], id = "134414",                          blizzBtn = "AUI_TeleportButton" },
        { name = "Alts",               id = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", blizzBtn = "AUI_AltsButton" },
        -- Shop: am Ende, damit die Positionen der eigenen Symbolauswahl (CuratedIconsList) erhalten bleiben
        { name = L["Store"],           id = "Interface\\Icons\\WoW_Token01",            blizzBtn = "StoreMicroButton" },
        { name = L["Buffs"],           id = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings", blizzBtn = "AUI_BuffsButton" },
    }

    AUI.CuratedIconsList = {
        [1] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material12.tga"] = "Material", ["Interface\\Icons\\Achievement_Character_Human_Male"] = L["Human"], ["Interface\\Icons\\Achievement_Character_Orc_Male"] = L["Orc"] },
        [2] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material25.tga"] = "Material", ["Interface\\Icons\\INV_Misc_Book_08"] = L["Blue Book"], ["Interface\\Icons\\INV_Misc_Book_07"] = L["Green Book"] },
        [3] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material07.tga"] = "Material", ["Interface\\Icons\\Spell_Nature_NatureTouchGrow"] = L["Classic (Talent Tree)"], ["Interface\\Icons\\Trade_Engineering"] = L["Gears"] },
        [4] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material32.tga"] = "Material", ["Interface\\Icons\\INV_Misc_Map02"] = L["Map"], ["Interface\\Icons\\INV_Scroll_05"] = L["Sealed Parchment"] },
        [5] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material05.tga"] = "Material", ["Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend"] = L["Handshake"], ["Interface\\Icons\\INV_Misc_Tournaments_banner_Human"] = L["Banner"] },
        [6] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material01.tga"] = "Material", ["Interface\\Icons\\Achievement_Arena_2v2_1"] = L["Chalice"], ["Interface\\Icons\\INV_Jewelry_Talisman_08"] = L["Amulet"], ["Interface\\Icons\\Achievement_Quests_Completed_08"] = L["Scroll"] },
        [7] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material48.tga"] = "Material", ["Interface\\Icons\\Ability_Warrior_ShieldWall"] = L["Shield"], ["Interface\\Icons\\INV_Misc_GroupNeedMore"] = L["Group Search"] },
        [8] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material06.tga"] = "Material", ["Interface\\Icons\\Trade_Engineering"] = L["Yellow Gear"], ["Interface\\Icons\\INV_Misc_Wrench_01"] = L["Wrench"] },
        [9] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material20.tga"] = "Material", ["Interface\\Icons\\INV_Misc_QuestionMark"] = L["Question Mark"] },
        [10] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material15.tga"] = "Material", ["Interface\\Icons\\INV_Letter_15"] = L["Envelope"] },
        [11] = { ["dynamic_a"] = "Material", ["dynamic_b"] = L["Red"], ["dynamic_c"] = L["Blue"] },
        [12] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material21.tga"] = "Material", ["Interface\\Icons\\Spell_Arcane_TeleportDalaran"] = L["Portal"] },
        [13] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material35.tga"] = "Material", ["Interface\\Icons\\Achievement_DoubleJeopardy"] = L["Masks"] },
        [14] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material04.tga"] = "Material", ["Interface\\Icons\\WoW_Token01"] = L["Store"] },
        [15] = { [""] = L["Default"], ["Interface\\AddOns\\ElvUI_A-UI\\media\\material\\material52.tga"] = "Material", ["Interface\\Icons\\Spell_Holy_GreaterBlessingofKings"] = L["Buffs"], ["Interface\\Icons\\Spell_Holy_WordFortitude"] = L["Fortitude"] },
    }
