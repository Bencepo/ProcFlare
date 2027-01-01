-- ProcFlare: which spells are procs
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- GENERATED from the data tables of the WoW Forever client, build 1.60.1.71619. Do not edit by hand.
--
-- [buff or debuff spell ID] = { src = what causes it: "talent", "enchant" or "item"; class = whose talent;
-- dur = seconds; debuff = true: on the target; talents, enchants, items = the IDs that cause it }.
-- Spells a player casts are not in here. Some talents are scripted by the game's server; their buff was
-- matched by hand (same name and class).

local _, ns = ...
ns.ProcData = {
	[56] = { src = "item", dur = 3, debuff = true, items = { 12528, 12796, 227858, 228230, 233796 } }, -- Stun
	[89] = { src = "item", dur = 20, debuff = true, items = { 997 } }, -- Cripple
	[2818] = { src = "enchant", dur = 12, debuff = true, enchants = { 7 } }, -- Deadly Poison
	[2819] = { src = "enchant", dur = 12, debuff = true, enchants = { 8 } }, -- Deadly Poison II
	[3409] = { src = "enchant", dur = 12, debuff = true, enchants = { 22 } }, -- Crippling Poison
	[5302] = { src = "enchant", dur = 5, enchants = { 7637, 7739 } }, -- Defensive State
	[5760] = { src = "enchant", dur = 10, debuff = true, enchants = { 35 } }, -- Mind-numbing Poison
	[8034] = { src = "enchant", dur = 8, debuff = true, enchants = { 2 } }, -- Frostbrand Attack
	[8037] = { src = "enchant", dur = 8, debuff = true, enchants = { 12 } }, -- Frostbrand Attack
	[8191] = { src = "item", dur = 15, items = { 6622 } }, -- Zeal
	[8313] = { src = "item", dur = 9, debuff = true, items = { 6904, 209436 } }, -- Poison
	[8348] = { src = "item", dur = 12, items = { 6660 } }, -- Julie's Blessing
	[8692] = { src = "enchant", dur = 12, debuff = true, enchants = { 23 } }, -- Mind-numbing Poison II
	[9159] = { src = "item", dur = 10, debuff = true, items = { 7375, 221439 } }, -- Sleep
	[9632] = { src = "item", dur = 9, items = { 7717 } }, -- Bladestorm
	[9796] = { src = "item", dur = 60, debuff = true, items = { 3687, 7959 } }, -- Blight
	[9800] = { src = "item", dur = 60, items = { 7960 } }, -- Holy Shield
	[9806] = { src = "item", dur = 20, debuff = true, items = { 7961 } }, -- Phantom Strike
	[10351] = { src = "item", dur = 5, items = { 8223 } }, -- Basilisk Skin
	[10368] = { src = "item", dur = 15, items = { 11302 } }, -- Uther's Light Effect
	[10370] = { src = "item", dur = 60, debuff = true, items = { 12469 } }, -- Lacerations
	[10458] = { src = "enchant", dur = 8, debuff = true, enchants = { 524 } }, -- Frostbrand Attack
	[11201] = { src = "enchant", dur = 12, debuff = true, enchants = { 603 } }, -- Crippling Poison
	[11353] = { src = "enchant", dur = 12, debuff = true, enchants = { 626 } }, -- Deadly Poison III
	[11354] = { src = "enchant", dur = 12, debuff = true, enchants = { 627 } }, -- Deadly Poison IV
	[11398] = { src = "enchant", dur = 14, debuff = true, enchants = { 643, 8696 } }, -- Mind-numbing Poison III
	[11657] = { src = "item", dur = 20, items = { 9380, 11086 } }, -- Jang'thraze
	[11658] = { src = "item", dur = 15, debuff = true, items = { 223526 } }, -- Sul'thraze
	[11790] = { src = "item", dur = 12, items = { 9453 } }, -- Poison Cloud
	[11879] = { src = "item", dur = 5, debuff = true, items = { 9608, 216679 } }, -- Disarm
	[12355] = { src = "talent", class = "MAGE", dur = 2, debuff = true, talents = { 11103 } }, -- Impact
	[12494] = { src = "talent", class = "MAGE", dur = 5, debuff = true, talents = { 11071 } }, -- Frostbite
	[12536] = { src = "talent", class = "MAGE", dur = 15, talents = { 11213 } }, -- Clearcasting
	[12579] = { src = "talent", class = "MAGE", dur = 15, debuff = true, talents = { 11180 } }, -- Winter's Chill
	[12685] = { src = "item", dur = 10, items = { 273044 } }, -- Fade
	[12686] = { src = "item", dur = 15, items = { 10626 } }, -- Enrage
	[12880] = { src = "talent", class = "WARRIOR", dur = 12, talents = { 12317 } }, -- Enrage
	[12966] = { src = "talent", class = "WARRIOR", dur = 15, talents = { 12319 } }, -- Flurry
	[13018] = { src = "item", dur = 6, items = { 211944 } }, -- Blast Wave
	[13218] = { src = "enchant", dur = 15, debuff = true, enchants = { 703 } }, -- Wound Poison
	[13222] = { src = "enchant", dur = 15, debuff = true, enchants = { 704 } }, -- Wound Poison
	[13223] = { src = "enchant", dur = 15, debuff = true, enchants = { 705 } }, -- Wound Poison
	[13224] = { src = "enchant", dur = 15, debuff = true, enchants = { 706 } }, -- Wound Poison
	[13318] = { src = "item", dur = 30, debuff = true, items = { 12795, 13016, 231887 } }, -- Rend
	[13438] = { src = "item", dur = 6, debuff = true, items = { 3687, 9386 } }, -- Fireball
	[13439] = { src = "item", dur = 5, debuff = true, items = { 810, 3854, 10623 } }, -- Frostbolt
	[13490] = { src = "item", dur = 30, debuff = true, items = { 6331 } }, -- Howling Blade
	[13496] = { src = "item", dur = 10, debuff = true, items = { 4090 } }, -- Dazed
	[13518] = { src = "item", dur = 15, debuff = true, items = { 4446 } }, -- Poison
	[13524] = { src = "item", dur = 60, debuff = true, items = { 934 } }, -- Curse of Stalvan
	[13526] = { src = "item", dur = 14, debuff = true, items = { 11635 } }, -- Corrosive Poison
	[13528] = { src = "item", dur = 30, debuff = true, items = { 1727 } }, -- Decayed Power
	[13530] = { src = "item", dur = 3, debuff = true, items = { 8225 } }, -- Corruption
	[13532] = { src = "item", dur = 10, items = { 9639 } }, -- Thunder Clap
	[13533] = { src = "item", dur = 10, items = { 9423 } }, -- Haste
	[13534] = { src = "item", dur = 10, debuff = true, items = { 7954 } }, -- Disarm
	[13752] = { src = "item", dur = 30, debuff = true, items = { 869 } }, -- Faerie Fire
	[13907] = { src = "enchant", dur = 5, debuff = true, enchants = { 912 } }, -- Smite Demon
	[14118] = { src = "item", dur = 7, debuff = true, items = { 12463 } }, -- Rend
	[14795] = { src = "enchant", dur = 12, debuff = true, enchants = { 1003 } }, -- Venomhide Poison
	[15258] = { src = "talent", class = "PRIEST", dur = 15, debuff = true, talents = { 15257 } }, -- Shadow Weaving
	[15269] = { src = "talent", class = "PRIEST", dur = 3, debuff = true, talents = { 15326 } }, -- Blackout
	[15271] = { src = "talent", class = "PRIEST", dur = 15, talents = { 15270 } }, -- Spirit Tap
	[15280] = { src = "item", dur = 20, debuff = true, items = { 11607 } }, -- Cleave Armor
	[15283] = { src = "item", dur = 8, debuff = true, items = { 11608 } }, -- Stunning Blow
	[15494] = { src = "item", dur = 10, items = { 11684, 227991 } }, -- Fury of Forgewright
	[15595] = { src = "item", dur = 10, items = { 11810 } }, -- Force of Will
	[15602] = { src = "item", dur = 10, items = { 11817, 227940 } }, -- Lord General's Sword
	[15662] = { src = "item", dur = 6, debuff = true, items = { 12243, 220566 } }, -- Fireball
	[16246] = { src = "talent", class = "SHAMAN", dur = 15, talents = { 16164 }, enchants = { 7833 } }, -- Clearcasting
	[16257] = { src = "talent", class = "SHAMAN", dur = 15, talents = { 16256 } }, -- Flurry
	[16352] = { src = "enchant", dur = 8, debuff = true, enchants = { 1667 } }, -- Frostbrand Attack
	[16353] = { src = "enchant", dur = 8, debuff = true, enchants = { 1668, 7566 } }, -- Frostbrand Attack
	[16400] = { src = "item", dur = 15, debuff = true, items = { 4449, 5752 } }, -- Poison
	[16401] = { src = "item", dur = 30, debuff = true, items = { 1726 } }, -- Poison
	[16403] = { src = "item", dur = 30, debuff = true, items = { 6738, 8224 } }, -- Rend
	[16406] = { src = "item", dur = 30, debuff = true, items = { 15814 } }, -- Rend
	[16413] = { src = "item", dur = 7, debuff = true, items = { 10797, 220584 } }, -- Fireball
	[16415] = { src = "item", dur = 8, debuff = true, items = { 2915 } }, -- Fireball
	[16454] = { src = "item", dur = 30, debuff = true, items = { 12531 } }, -- Searing Blast
	[16488] = { src = "talent", class = "WARRIOR", dur = 6, talents = { 16487 } }, -- Blood Craze
	[16528] = { src = "item", dur = 10, debuff = true, items = { 12582 } }, -- Numbing Pain
	[16551] = { src = "item", dur = 3, items = { 12590, 228757, 231817 } }, -- Felstriker
	[16560] = { src = "item", dur = 15, items = { 11809 } }, -- Flame Wrath
	[16603] = { src = "item", dur = 5, debuff = true, items = { 12621 } }, -- Demonfork
	[16608] = { src = "item", dur = 4, debuff = true, items = { 12628, 20148 } }, -- Drain Life
	[16621] = { src = "item", dur = 3, items = { 12641, 227876 } }, -- Self Invulnerability
	[16870] = { src = "enchant", dur = 15, enchants = { 1723 } }, -- Clearcasting
	[16871] = { src = "item", dur = 60, debuff = true, items = { 12769 } }, -- Bleakwood Curse
	[16886] = { src = "talent", class = "DRUID", dur = 3, talents = { 16880 } }, -- Nature's Grace
	[16898] = { src = "item", dur = 30, debuff = true, items = { 12777 } }, -- Blaze
	[16916] = { src = "item", dur = 30, items = { 12790, 227846, 228125, 233490 } }, -- Strength of the Champion
	[16922] = { src = "talent", class = "DRUID", dur = 3, debuff = true, talents = { 16850 } }, -- Starfire Stun
	[16927] = { src = "item", dur = 5, debuff = true, items = { 12797, 227887 } }, -- Chilled
	[16928] = { src = "item", dur = 45, debuff = true, items = { 12798 } }, -- Armor Shatter
	[16939] = { src = "item", dur = 20, items = { 12802 } }, -- Ancestor's Vengeance
	[17148] = { src = "item", dur = 30, debuff = true, items = { 1263 } }, -- Brain Hacker
	[17152] = { src = "item", dur = 12, items = { 647 } }, -- Destiny
	[17153] = { src = "item", dur = 15, debuff = true, items = { 2291 } }, -- Rend
	[17154] = { src = "item", dur = 30, items = { 1204 } }, -- The Green Tower
	[17196] = { src = "item", dur = 10, items = { 12969, 228666 } }, -- Seeping Willow
	[17308] = { src = "item", dur = 1, debuff = true, items = { 13198 } }, -- Stun
	[17315] = { src = "item", dur = 30, debuff = true, items = { 13204, 13286 } }, -- Puncture Armor
	[17331] = { src = "item", dur = 10, debuff = true, items = { 13218, 228592 } }, -- Fang of the Crystal Spider
	[17351] = { src = "item", dur = 10, items = { 13243 } }, -- Argent Dawn
	[17352] = { src = "item", dur = 10, items = { 13246 } }, -- Argent Avenger
	[17407] = { src = "item", dur = 10, debuff = true, items = { 13285 } }, -- Wound
	[17483] = { src = "item", dur = 6, debuff = true, items = { 13348 } }, -- Shadow Bolt
	[17484] = { src = "item", dur = 10, items = { 13361, 228542 } }, -- Skullforge Brand
	[17500] = { src = "item", dur = 2, debuff = true, items = { 13393 } }, -- Malown's Slam
	[17504] = { src = "item", dur = 15, debuff = true, items = { 809 } }, -- Rend
	[17506] = { src = "item", dur = 10, debuff = true, items = { 13408 } }, -- Soul Breaker
	[17510] = { src = "item", dur = 3, debuff = true, items = { 13032 } }, -- Corruption
	[17511] = { src = "item", dur = 20, debuff = true, items = { 13035, 17002 } }, -- Poison
	[17941] = { src = "talent", class = "WARLOCK", dur = 10, talents = { 18094 }, enchants = { 7711 } }, -- Shadow Trance
	[18075] = { src = "item", dur = 7, debuff = true, items = { 10772 } }, -- Rend
	[18077] = { src = "item", dur = 15, debuff = true, items = { 899 } }, -- Poison
	[18078] = { src = "item", dur = 30, debuff = true, items = { 3336 } }, -- Rend
	[18082] = { src = "item", dur = 6, debuff = true, items = { 12792 } }, -- Fireball
	[18088] = { src = "item", dur = 3, debuff = true, items = { 10803, 220583 } }, -- Corruption
	[18118] = { src = "talent", class = "WARLOCK", dur = 5, debuff = true, talents = { 18119 } }, -- Aftermath
	[18197] = { src = "item", dur = 15, debuff = true, items = { 5426 } }, -- Poison
	[18199] = { src = "item", dur = 6, debuff = true, items = { 2299 } }, -- Fireball
	[18200] = { src = "item", dur = 10, debuff = true, items = { 7753 } }, -- Rend
	[18202] = { src = "item", dur = 14, debuff = true, items = { 13057 } }, -- Rend
	[18203] = { src = "item", dur = 15, debuff = true, items = { 13183, 228573 } }, -- Poison
	[18208] = { src = "item", dur = 25, debuff = true, items = { 1265 } }, -- Poison
	[18278] = { src = "item", dur = 6, debuff = true, items = { 228024 } }, -- Silence
	[18289] = { src = "item", dur = 12, debuff = true, items = { 13983, 228029 } }, -- Creeping Mold
	[18371] = { src = "talent", class = "WARLOCK", dur = 10, talents = { 17804 } }, -- Soul Siphon
	[18381] = { src = "item", dur = 30, debuff = true, items = { 14145 } }, -- Cripple
	[18425] = { src = "talent", class = "ROGUE", dur = 2, debuff = true, talents = { 13754 } }, -- Silenced - Kick
	[18498] = { src = "talent", class = "WARRIOR", dur = 3, debuff = true, talents = { 12311 } }, -- Silenced
	[18633] = { src = "item", dur = 14, debuff = true, items = { 14531, 227994 } }, -- Weakening Disease
	[18652] = { src = "item", dur = 5, debuff = true, items = { 14541, 227997 } }, -- Siphon Health
	[18656] = { src = "item", dur = 9, debuff = true, items = { 14576, 227993 } }, -- Corruption
	[18796] = { src = "item", dur = 6, debuff = true, items = { 870 } }, -- Fireball
	[18798] = { src = "item", dur = 5, debuff = true, items = { 942 } }, -- Freeze
	[18803] = { src = "item", dur = 4, items = { 2243 } }, -- Focus
	[18828] = { src = "item", dur = 20, items = { 1979 } }, -- Bone Armor
	[18946] = { src = "item", dur = 30, items = { 14557 } }, -- The Lion Horn of Stormwind
	[19185] = { src = "talent", class = "HUNTER", dur = 5, debuff = true, talents = { 19184 } }, -- Entrapment
	[19229] = { src = "talent", class = "HUNTER", dur = 5, debuff = true, talents = { 19228 } }, -- Improved Wing Clip
	[19410] = { src = "talent", class = "HUNTER", dur = 3, debuff = true, talents = { 19407 } }, -- Improved Concussive Shot
	[19675] = { src = "talent", class = "DRUID", dur = 4, debuff = true, talents = { 16979, 1238122 } }, -- Feral Charge
	[19755] = { src = "item", dur = 60, debuff = true, items = { 14024, 228015 } }, -- Frightalon
	[20005] = { src = "enchant", dur = 5, debuff = true, enchants = { 1894 } }, -- Chilled
	[20006] = { src = "enchant", dur = 12, debuff = true, enchants = { 1899 } }, -- Unholy Curse
	[20007] = { src = "enchant", dur = 15, enchants = { 1900 } }, -- Holy Strength
	[20050] = { src = "talent", class = "PALADIN", dur = 30, talents = { 20049 } }, -- Vengeance
	[20128] = { src = "talent", class = "PALADIN", dur = 10, talents = { 20127 } }, -- Redoubt
	[20272] = { src = "talent", class = "PALADIN", dur = 15, talents = { 20210 } }, -- Illumination
	[20586] = { src = "item", dur = 10, debuff = true, items = { 15853 } }, -- Windreaper
	[21151] = { src = "item", dur = 30, debuff = true, items = { 17071, 288907 } }, -- Gutgore Ripper
	[21152] = { src = "item", dur = 3, debuff = true, items = { 17073, 228248, 228463, 288900 } }, -- Earthshaker
	[21153] = { src = "item", dur = 10, items = { 17076, 18882, 228288, 228461, 288904 } }, -- Bonereaver's Edge
	[21159] = { src = "item", dur = 8, debuff = true, items = { 17193, 227684 } }, -- Fireball
	[21162] = { src = "item", dur = 10, debuff = true, items = { 17182, 18881, 19158, 289295 } }, -- Fireball
	[21165] = { src = "item", dur = 10, items = { 17112, 228397 } }, -- Haste
	[21330] = { src = "item", dur = 2, debuff = true, items = { 227282, 228410, 228498 } }, -- Corrupted Fear
	[21949] = { src = "item", dur = 7, debuff = true, items = { 17730 } }, -- Rend
	[21952] = { src = "item", dur = 7, debuff = true, items = { 17738 } }, -- Poison
	[21961] = { src = "item", dur = 30, debuff = true, items = { 17766 } }, -- Wound
	[21970] = { src = "item", dur = 60, items = { 17774 } }, -- Mark of the Chosen
	[21992] = { src = "item", dur = 12, debuff = true, items = { 17802, 19019, 289294 } }, -- Thunderfury
	[22639] = { src = "item", dur = 5, debuff = true, items = { 18202, 228349 } }, -- Eskhandar's Rake
	[22640] = { src = "item", dur = 6, items = { 18203 } }, -- Eskhandar's Rage
	[22850] = { src = "item", dur = 10, items = { 18348, 289302 } }, -- Sanctuary
	[22863] = { src = "item", dur = 10, items = { 18410 } }, -- Speed
	[23454] = { src = "item", dur = 1, debuff = true, items = { 19323 } }, -- Stun
	[23605] = { src = "item", dur = 5, debuff = true, items = { 19169, 227843 } }, -- Spell Vulnerability
	[23684] = { src = "item", dur = 15, items = { 19288 } }, -- Aura of the Blue Dragon
	[23694] = { src = "talent", class = "WARRIOR", dur = 5, debuff = true, talents = { 12289 } }, -- Improved Hamstring
	[23719] = { src = "item", dur = 8, items = { 19334, 240195 } }, -- Untamed Fury
	[24394] = { src = "talent", class = "HUNTER", dur = 3, debuff = true, talents = { 19577 } }, -- Intimidation
	[25349] = { src = "enchant", dur = 12, debuff = true, enchants = { 2630 } }, -- Deadly Poison V
	[25768] = { src = "item", dur = 8, items = { 21128 } }, -- Mystical Disjunction
	[25907] = { src = "item", dur = 10, items = { 21190 } }, -- Spell Blasting
	[26108] = { src = "item", dur = 3, debuff = true, items = { 21134 } }, -- Glimpse of Madness
	[27039] = { src = "item", dur = 4, items = { 22013, 226887, 226901, 228432 } }, -- Increased Pet Health +3%
	[27042] = { src = "item", dur = 4, items = { 22015, 226883, 226902, 228432 } }, -- Increased Pet Crit +2%
	[27205] = { src = "item", dur = 4, items = { 22061, 226881, 226903, 228432 } }, -- Increased Pet Damage +3%
	[27208] = { src = "item", dur = 4, items = { 22060, 226886, 226904, 228432 } }, -- Increased Pet Armor +10%
	[27559] = { src = "item", dur = 3, debuff = true, items = { 22198, 221468 } }, -- Silence
	[27648] = { src = "item", dur = 12, debuff = true, items = { 17802, 19019, 289294 } }, -- Thunderfury
	[27813] = { src = "talent", class = "PRIEST", dur = 6, talents = { 27811 } }, -- Blessed Recovery
	[27828] = { src = "talent", class = "PRIEST", dur = 6, talents = { 14531 } }, -- Focused Casting
	[27868] = { src = "item", dur = 3, debuff = true, items = { 227279 } }, -- Freeze
	[29164] = { src = "item", dur = 5, debuff = true, items = { 23238 } }, -- Stygian Grasp
	[30165] = { src = "talent", class = "SHAMAN", dur = 10, talents = { 30160 } }, -- Elemental Devastation
	[350025] = { src = "enchant", dur = 6, debuff = true, enchants = { 26 } }, -- Frostbolt
	[400589] = { src = "talent", class = "MAGE", dur = 15, talents = { 400588 }, enchants = { 6733 } }, -- Missile Barrage
	[400625] = { src = "talent", class = "MAGE", dur = 20, talents = { 400624 } }, -- Heating Up
	[400669] = { src = "talent", class = "MAGE", dur = 15, talents = { 400647 } }, -- Fingers of Frost
	[408255] = { src = "talent", class = "DRUID", dur = 15, talents = { 408248 } }, -- Eclipse
	[408261] = { src = "talent", class = "DRUID", dur = 8, talents = { 408258 }, enchants = { 7852 } }, -- Dreamstate
	[408505] = { src = "talent", class = "SHAMAN", dur = 30, talents = { 408498 } }, -- Maelstrom Weapon
	[412735] = { src = "talent", class = "WARLOCK", dur = 15, talents = { 412732 } }, -- Demonic Knowledge
	[415058] = { src = "talent", class = "PALADIN", dur = 15, talents = { 415059 } }, -- Guarded by the Light
	[415144] = { src = "talent", class = "SHAMAN", dur = 30, talents = { 415140 } }, -- Mental Dexterity
	[415407] = { src = "talent", class = "HUNTER", dur = 20, talents = { 415405 } }, -- Rapid Killing
	[437063] = { src = "talent", class = "PALADIN", dur = 15, talents = { 426065 } }, -- Infusion of Light
	[440873] = { src = "talent", class = "WARLOCK", dur = 10, talents = { 440870 }, enchants = { 7709 } }, -- Decimation
	[1238931] = { src = "talent", class = "SHAMAN", dur = 15, talents = { 1223031 } }, -- Improved Stormstrike
	[1242512] = { src = "talent", class = "HUNTER", dur = 15, talents = { 1223987 } }, -- Rapid Recuperation
	[1242688] = { src = "talent", class = "HUNTER", dur = 30, talents = { 440529 }, enchants = { 7264 } }, -- Resourcefulness
	[1242853] = { src = "talent", class = "WARLOCK", dur = 10, talents = { 437032 } }, -- Soul Harvest
	[1249119] = { src = "item", dur = 15, items = { 249473 } }, -- Eternal Power
	[1261483] = { src = "talent", dur = 10, talents = { 1225472 } }, -- Thrill of Adventure
	[1282482] = { src = "item", dur = 12, items = { 268484 } }, -- Searing Wound
	[1282733] = { src = "talent", class = "WARRIOR", dur = 5, talents = { 1289682 } }, -- Overpower
	[1284536] = { src = "talent", class = "PRIEST", dur = 10, talents = { 14909 } }, -- Holy Purpose
	[1290950] = { src = "item", dur = 30, debuff = true, items = { 19324 } }, -- Brain Damage
	[1291663] = { src = "item", dur = 12, debuff = true, items = { 6472 } }, -- Poison
	[1291908] = { src = "item", dur = 20, items = { 5443 } }, -- Gold-plated
	[1292008] = { src = "item", dur = 60, debuff = true, items = { 5197 } }, -- Tenderized
	[1292598] = { src = "item", dur = 15, items = { 273827 } }, -- Debt Collection
	[1292657] = { src = "item", dur = 12, debuff = true, items = { 6909 } }, -- Corrosive Poison
	[1293005] = { src = "item", dur = 30, debuff = true, items = { 9465, 9485 } }, -- Puncture Armor
	[1293345] = { src = "item", dur = 12, items = { 273046 } }, -- Guardian's Durability
	[1293654] = { src = "item", dur = 6, debuff = true, items = { 7736, 13953 } }, -- Silence
	[1293696] = { src = "talent", class = "WARLOCK", dur = 10, debuff = true, talents = { 1293695 } }, -- Demonic Brand
	[1293700] = { src = "item", dur = 10, items = { 274290 } }, -- Painwalker Buckler
	[1293790] = { src = "item", dur = 5, debuff = true, items = { 10761 } }, -- Frostbolt
	[1293803] = { src = "talent", class = "WARLOCK", dur = 10, talents = { 18073 } }, -- Pyroclasm
	[1294058] = { src = "item", dur = 10, items = { 274425 } }, -- White Obsidian
	[1294065] = { src = "item", dur = 10, items = { 274430 } }, -- Rock Sentinel
	[1294243] = { src = "item", dur = 9, items = { 9379 } }, -- Deflecting
	[1294426] = { src = "item", dur = 7, debuff = true, items = { 5616 } }, -- Rend
	[1294430] = { src = "item", dur = 15, debuff = true, items = { 9372 } }, -- Rage of Sul'thraze
	[1294431] = { src = "item", dur = 5, debuff = true, items = { 9372 } }, -- Shadow Lash
	[1294537] = { src = "item", dur = 3, debuff = true, items = { 9483 } }, -- Incinerator
	[1294645] = { src = "item", dur = 6, debuff = true, items = { 274647 } }, -- Blood Sacrifice
	[1295744] = { src = "item", dur = 7, debuff = true, items = { 274963 } }, -- Rot
	[1296223] = { src = "enchant", dur = 3, debuff = true, enchants = { 8698 } }, -- Chilled
	[1297082] = { src = "item", dur = 30, debuff = true, items = { 275630 } }, -- Eye of Influence
	[1297357] = { src = "item", dur = 14, items = { 275645 } }, -- Reforged Spear
	[1298231] = { src = "item", dur = 20, items = { 13955 } }, -- Stoneform Shoulders
	[1298416] = { src = "item", dur = 5, debuff = true, items = { 13952 } }, -- Frostbolt
	[1299796] = { src = "enchant", dur = 10, enchants = { 8216 } }, -- Insight
	[1299850] = { src = "item", dur = 6, debuff = true, items = { 12992 } }, -- Fireball
	[1299943] = { src = "item", dur = 8, debuff = true, items = { 10844 } }, -- Blood Siphon
	[1300140] = { src = "item", dur = 15, items = { 276632 } }, -- Wit's End
	[1300787] = { src = "item", dur = 7, debuff = true, items = { 12791 } }, -- Rend
	[1302342] = { src = "item", dur = 30, debuff = true, items = { 18396 } }, -- Carved Mind
	[1302343] = { src = "item", dur = 3, debuff = true, items = { 18755 } }, -- Xorothian Fire
	[1306620] = { src = "enchant", dur = 3, debuff = true, enchants = { 8710 } }, -- Frozen
	[1306816] = { src = "item", dur = 20, debuff = true, items = { 279480 } }, -- Bigger Rock to the Face
	[1308463] = { src = "item", dur = 5, debuff = true, items = { 280207 } }, -- Split
	[1308843] = { src = "item", dur = 10, items = { 278661 } }, -- Hexcalibur
	[1309005] = { src = "item", dur = 5, debuff = true, items = { 278957 } }, -- Buriza-Do Spike
	[1309315] = { src = "item", dur = 10, debuff = true, items = { 279876 } }, -- Poison
	[1309318] = { src = "item", dur = 10, items = { 276786 } }, -- Avatar of Vengeance
	[1309761] = { src = "enchant", dur = 10, enchants = { 8712 } }, -- Quickening
	[1309967] = { src = "item", dur = 20, debuff = true, items = { 279852 } }, -- Rock to the Face
	[1310536] = { src = "talent", class = "HUNTER", dur = 21, debuff = true, talents = { 1310533 } }, -- Lacerating Strikes
	[1310703] = { src = "talent", class = "ROGUE", dur = 6, talents = { 1329328 } }, -- Venom
	[1310726] = { src = "talent", class = "HUNTER", dur = 10, talents = { 1310532 } }, -- Expose Prey
	[1311033] = { src = "talent", class = "PALADIN", dur = 6, talents = { 1311034 } }, -- Iron Creed
	[1314040] = { src = "item", dur = 9, debuff = true, items = { 282561 } }, -- Burning Shell
	[1314888] = { src = "item", dur = 9, debuff = true, items = { 284050 } }, -- Poison Sting
	[1315767] = { src = "item", dur = 30, debuff = true, items = { 284262 } }, -- Howler's Cry
	[1316346] = { src = "item", dur = 6, debuff = true, items = { 284587 } }, -- Sliced Ankle
	[1316865] = { src = "item", dur = 15, debuff = true, items = { 284667 } }, -- Immolate
	[1317583] = { src = "item", dur = 9, debuff = true, items = { 285102 } }, -- Poison
	[1318163] = { src = "item", dur = 6, debuff = true, items = { 285280 } }, -- Concussed
	[1318178] = { src = "item", dur = 1, debuff = true, items = { 285281 } }, -- Cracked Skull
	[1318930] = { src = "item", dur = 10, items = { 22268 } }, -- Draconic Infused Emblem
	[1320824] = { src = "item", dur = 14, debuff = true, items = { 13399 } }, -- Rend
	[1320925] = { src = "item", dur = 9, debuff = true, items = { 286650 } }, -- Ablaze
	[1323965] = { src = "talent", class = "WARRIOR", dur = 10, talents = { 1323964 } }, -- Lingering Rage
	[1323969] = { src = "talent", class = "WARRIOR", dur = 8, talents = { 1323967 } }, -- Gore Drinker
	[1326168] = { src = "talent", class = "PRIEST", dur = 10, talents = { 1326159 } }, -- Dark Inspiration
	[1328551] = { src = "talent", class = "PALADIN", dur = 6, talents = { 1328544 } }, -- Shieldsworn
	[1329282] = { src = "talent", class = "ROGUE", dur = 3, talents = { 1310728 } }, -- Quick Getaway
	[1329285] = { src = "talent", class = "ROGUE", dur = 10, talents = { 1329286 } }, -- Boot Knife
	[1329326] = { src = "talent", class = "ROGUE", dur = 7, talents = { 14278 } }, -- Ghostly Strike
}
