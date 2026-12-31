-- ProcFlare: Consumables
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- The consumables warnings (#27, Ben's option A: one bar). In a dungeon or raid, and for two minutes
-- after a ready check, this works out the flask, elixirs, Well Fed food, chili, drink and weapon oil or
-- stone your role is missing and that are in your bags; the bar (ConsBar.lua) makes those buttons glow
-- (ns.ConsMissing). Class reagents, healing and mana potions and engineering explosives that run low:
-- one chat line per instance (the bar shows potions and explosives with a red count). Items the
-- character cannot use (level, profession skill, class, reputation) never count.
--
-- Everything is read from the game: what an item does comes from its use spell (C_Item.GetItemSpell
-- and the spell's description), what you already have from your buffs and the weapon. ProcFlare's own
-- data is only which stats count for which role, WoW Forever's stacking rules and a short list of
-- class reagents. Any client language (Ben: by item and spell id): ConsData.lua and ConsKind.lua say what
-- an item is; the stats come from the description, read with English words on English clients and with the
-- game's own words (global strings, spell names) elsewhere.

local ADDON, ns = ...
local L = ns.L
local floor, max = math.floor, math.max
local format = string.format
local ipairs, pairs, pcall, tonumber, tostring, type, wipe = ipairs, pairs, pcall, tonumber, tostring, type, wipe
local tsort = table.sort
local GetTime = GetTime
local issecret = ns.issecret
local Kind = ns.ConsKind
local function readable(v) return not issecret(v) and v ~= nil end

local _, CLASS = UnitClass("player")
local READY_CHECK_TIME = 120 -- seconds the glow stays on after a ready check
local PREVIEW_TIME = 30
local FLASK_LEVEL = 50 -- the lowest level a flask asks for (Flask of the Titans and the other flasks)

local DEFAULTS = {
	consGlow = true,      -- the bar's buttons glow for what is missing (instances, ready check)
	consRedEdge = true,   -- a red edge on a button whose buff runs out
	consRedMin = 5,       -- ... below these minutes (Ben, 3b: 1 to 15)
	consRole = "auto",    -- auto, TANK, HEALER, MELEE, CASTER
	consReagentMin = 10,  -- a reagent below this count is shown (Soul Shards: half)
	consCombatMin = 5,    -- healing and mana potions, explosives: shown below this count (0: never)
	consAlert = false,    -- a large line in the middle of the screen on a ready check (Ben, 6a: off by default)
	consAlertSound = "kit:RAID_WARNING", -- ... with this sound (UI:SoundChoices)
}
-- what glows or runs low, each can be switched off (#27 part 3): consKind<KIND>
local WATCH_KINDS = { { "FLASK", "Flask" }, { "ELIXIR", "Elixirs" }, { "SCROLL", "Scrolls" }, { "FOOD", "Well Fed food" },
	{ "CHILI", "Dragonbreath Chili" }, { "ALCOHOL", "Drink (rum, grog)" }, { "WEAPON", "Weapon oil or stone" },
	{ "REAGENT", "Class reagents low" }, { "HEALPOT", "Healing potions low" }, { "MANAPOT", "Mana potions low" },
	{ "BOMB", "Explosives low" } }
for _, k in ipairs(WATCH_KINDS) do DEFAULTS["consKind" .. k[1]] = true end
-- profiles (ConsProfiles.lua) hold these, plus the place
ns.consKeys = ns.consKeys or {}
for k in pairs(DEFAULTS) do ns.consKeys[k] = true end
ns.consKeys.consAlertSound = nil -- a sound, like the Sound section's: the same for every profile

---------------------------------------------------------------- what counts
-- The stats each role wants. Keys are found in the descriptions of the use spells (statsOf).
local ROLE_STATS = {
	TANK = { STA = true, ARMOR = true, DEF = true, HP = true, HP5 = true, AGI = true, STR = true },
	HEALER = { INT = true, SPI = true, MP5 = true, HEAL = true, SPELLCRIT = true },
	MELEE = { AGI = true, STR = true, AP = true, CRIT = true, HIT = true, WDMG = true },
	CASTER = { INT = true, SP = true, SPELLCRIT = true, MP5 = true },
}
-- casters also want the elixirs of the schools their class casts
local SCHOOLS = {
	MAGE = { "ARCANE", "FIRE", "FROST" }, WARLOCK = { "SHADOW", "FIRE" }, PRIEST = { "SHADOW" },
	SHAMAN = { "NATURE", "FIRE", "FROST" }, DRUID = { "NATURE", "ARCANE" }, PALADIN = { "HOLY" },
}
for _, school in ipairs(SCHOOLS[CLASS] or {}) do ROLE_STATS.CASTER["SP_" .. school] = true end
-- Retribution and Protection paladins deal much of their damage and threat as Holy (Elixir of Holy Power)
if CLASS == "PALADIN" then ROLE_STATS.MELEE.SP_HOLY, ROLE_STATS.TANK.SP_HOLY = true, true end

-- Which of your class's spells use which reagent (item id, any rank of the spell known).
-- Item and spell ids: Wowhead Classic; ProcFlare shows the item's name from the game (/pfl cons).
local REAGENTS = {
	PALADIN = { { item = 21177, spells = { 25898, 25782, 25894, 25890, 25916, 25899 } } }, -- Symbol of Kings: greater blessings
	PRIEST = { { item = 17029, spells = { 21562, 21564, 27681, 27683 } } },                 -- Sacred Candle: prayers
	MAGE = { { item = 17020, spells = { 23028 } } },                                         -- Arcane Powder: Arcane Brilliance
	DRUID = { { item = 17026, spells = { 21849, 21850 } } },                                 -- Wild Thornroot: Gift of the Wild
	SHAMAN = { { item = 17030, spells = { 20608 } } },                                       -- Ankh: Reincarnation
	WARLOCK = { { item = 6265, spells = { 697, 693, 6201 }, half = true } },                -- Soul Shard: Voidwalker, Soulstone, Healthstone
}
local LOCALE = GetLocale and GetLocale() or "enUS"
local ENGLISH = LOCALE:find("^en") ~= nil
local function spellName(id)
	local n = id and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if n and readable(n) and n ~= "" then return n end
end
-- Names of the food buffs (Forever adds Nutritious Food and Drink next to Well Fed): the client's own, by
-- spell id (ConsKind.lua), filled by loadNames().
local FED_NAMES = ENGLISH and { ["Well Fed"] = true, ["Nutritious Food"] = true, ["Nutritious Drink"] = true } or {}
-- use spell name -> kind (Kind.REF); words: the game's words for Kind.Read (nil on English clients)
local refNames, words = {}, nil
local namesDone = false
local function loadNames()
	if namesDone then return end
	local all = true
	for id, kind in pairs(Kind.REF) do
		local n = spellName(id)
		-- an id this client does not know stays without a name
		if n then refNames[n] = kind else all = all and id > 1000000 end
	end
	for _, id in ipairs(Kind.FED_SPELLS) do
		local n = spellName(id)
		if n then FED_NAMES[n] = true end
	end
	if not ENGLISH then
		words = Kind.Words({
			stats = { { _G["SPELL_STAT1_NAME"], "STR" }, { _G["SPELL_STAT2_NAME"], "AGI" }, { _G["SPELL_STAT3_NAME"], "STA" },
				{ _G["SPELL_STAT4_NAME"], "INT" }, { _G["SPELL_STAT5_NAME"], "SPI" }, { _G["ARMOR"], "ARMOR" },
				{ _G["ITEM_MOD_ATTACK_POWER_SHORT"], "AP" }, { _G["DEFENSE"], "DEF" } },
			more = { { _G["ITEM_MOD_SPELL_POWER_SHORT"], "SP" } },
			sec = { _G["INT_SPELL_DURATION_SEC"], _G["D_SECONDS"] }, min = { _G["INT_SPELL_DURATION_MIN"], _G["D_MINUTES"] },
			hour = { _G["INT_SPELL_DURATION_HOURS"], _G["D_HOURS"] },
			health = _G["HEALTH"], mana = _G["MANA"], fed = spellName(Kind.WELL_FED),
		})
	end
	namesDone = all
end
-- the kind a use spell's name says
local function refOf(spellId)
	loadNames()
	local n = spellName(spellId)
	return n and refNames[n]
end

-- Buff spells of the items in ConsData.lua: spell id -> item id. An entry without a spell id is asked from
-- the game (C_Item.GetItemSpell), again at most every 5 seconds while item data is still loading.
local BUFF_KINDS = { FLASK = true, ELIXIR = true, JUJU = true, SCROLL = true, BUFFFOOD = true, CHILI = true, ALCOHOL = true }
local buffItems, buffOpen, buffAt = {}, nil, nil
local function buffItem(spellId)
	if not buffOpen then
		buffOpen = {}
		for id, d in pairs(Kind.Items()) do
			if BUFF_KINDS[d.kind] then buffOpen[id] = d end
		end
	end
	if next(buffOpen) and (not buffAt or GetTime() - buffAt > 5) then
		local first = not buffAt
		buffAt = GetTime()
		for id, d in pairs(buffOpen) do
			local s = d.buff or d.spell
			if not s and C_Item.GetItemSpell then s = select(2, C_Item.GetItemSpell(id)) end
			if s and readable(s) then
				buffItems[s], buffOpen[id] = id, nil
			elseif first and C_Item.RequestLoadItemDataByID then
				pcall(C_Item.RequestLoadItemDataByID, id)
			end
		end
	end
	return buffItems[spellId]
end
-- the weapon types for weightstones (blunt) and sharpening stones (the rest)
local BLUNT = { [4] = true, [5] = true, [10] = true }

local db, PREFIX

---------------------------------------------------------------- reading the game
local getItemSpell = C_Item.GetItemSpell
local getItemInfo = C_Item.GetItemInfo
local getItemInfoInstant = C_Item.GetItemInfoInstant

local function itemName(id)
	return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or ("item:" .. id)
end
local function itemIcon(id)
	return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function itemCount(id) return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or 0 end

-- Can the character use this item now? C_Item.IsUsableItem, and no red requirement line in the bag
-- slot's tooltip (level, "Requires Engineering (175)", class, reputation).
local function isRed(c)
	return type(c) == "table" and readable(c.r) and readable(c.g) and readable(c.b) and c.r > 0.9 and c.g < 0.2 and c.b < 0.2
end
-- The tooltip part is read once per item and kept (Dec 25: SpikeSpotter showed rebuilds reading every
-- consumable's tooltip, 30-80 ms with full bags): requirements change with level, skills, spells and
-- reputation, and those events empty the cache (ns.ConsUsableReset). A tooltip without its lines
-- (item not loaded yet) is not kept.
local usableTip = {}
local tipReads = 0 -- tooltips read since login (/pfl cons, tests)
local function usable(id, bag, slot)
	if C_Item.IsUsableItem then
		local ok, can = pcall(C_Item.IsUsableItem, id)
		if ok and readable(can) and not can then return false end
	end
	local known = usableTip[id]
	if known ~= nil then return known end
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return true end
	tipReads = tipReads + 1
	local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return true end
	local can = true
	for i = 2, #data.lines do
		local line = data.lines[i]
		if isRed(line.leftColor) or isRed(line.rightColor) then
			can = false
			break
		end
	end
	if #data.lines >= 2 then usableTip[id] = can end
	return can
end
function ns.ConsUsableReset() wipe(usableTip) end

-- What a spell does, from its description (ConsKind.lua, Kind.Parse): { stats = { KEY = true }, minutes = n,
-- text = lower case }. Spell texts load on demand: an empty one asks the game and is tried again later.
-- The spells asked for are kept in waitFor: SPELL_DATA_LOAD_RESULT (which the game sends all the time
-- for every addon's spells) only rebuilds for one of them.
local spellCache = {}
local waiting = false
local waitFor = {}
-- timed retries for spell texts, one at a time; a newly awaited spell starts the count again (some
-- spells never get a text: the retry stops, SPELL_DATA_LOAD_RESULT stays)
local waitRetries, retryQueued = 0, false
local function effectOf(spellId, itemId)
	if not readable(spellId) then return nil end
	local e = spellCache[spellId]
	-- on other clients the item adds what the words cannot say: read again once the item is known
	if e and (not e.foreign or not itemId or e.item == itemId or not Kind.FACTS[itemId]) then return e end
	local ok, desc = pcall(C_Spell.GetSpellDescription, spellId)
	if not ok or not readable(desc) or desc == "" then
		if not waitFor[spellId] then
			if C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spellId) end
			waitRetries = 0
		end
		waitFor[spellId] = true
		waiting = true
		return nil
	end
	waitFor[spellId] = nil
	loadNames()
	itemId = itemId or (words and buffItem(spellId))
	e = Kind.Effect(desc, words, itemId)
	e.item = itemId
	spellCache[spellId] = e
	return e
end

-- SPELL_DATA_LOAD_RESULT for a spell the consumables wait for? (also ConsBar.lua)
function ns.ConsWaitsFor(spellId)
	if spellId == nil or issecret(spellId) then return next(waitFor) ~= nil end
	return waitFor[spellId] == true
end

-- WoW Forever's talents are the trait system; GetTalentTabInfo has nothing there. The talent trees are
-- the node groups with a display name; their order is the one on screen, left to right.
-- Returns { { name, points, x }, ... } or nil while the game has no talents to read.
local function Pub(v) if readable(v) then return v end end
local function readTrees()
	if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo
		and C_Traits.GetGroupDisplayInfoByTreeID) then return nil end
	local function ask(f, ...)
		if not f then return nil end
		local ok, v = pcall(f, ...)
		if ok then return Pub(v) end
	end
	-- the active group's config is what the talent window shows; the class talents' one is the fallback
	local S, configs = C_SpecializationInfo, {}
	if S and S.GetCombatConfigIDForSpecGroup then
		configs[1] = ask(S.GetCombatConfigIDForSpecGroup, ask(S.GetActiveSpecGroup) or 1)
	end
	configs[#configs + 1] = C_ClassTalents and ask(C_ClassTalents.GetActiveConfigID)
	for _, config in ipairs(configs) do
		local info = ask(C_Traits.GetConfigInfo, config)
		local trees, total = {}, 0
		-- every value from the game passes Pub (readable) before it is tested or used as a key
		local treeIDs = type(info) == "table" and Pub(info.treeIDs)
		for _, treeID in ipairs(type(treeIDs) == "table" and treeIDs or {}) do
			treeID = Pub(treeID)
			local byGroup = {}
			local groups = treeID and ask(C_Traits.GetGroupDisplayInfoByTreeID, treeID)
			for _, g in ipairs(type(groups) == "table" and groups or {}) do
				g = Pub(g)
				local id, name = type(g) == "table" and Pub(g.groupID), type(g) == "table" and Pub(g.displayName)
				if id and type(name) == "string" and name ~= "" then
					local t = { name = name, points = 0, x = math.huge }
					byGroup[id], trees[#trees + 1] = t, t
				end
			end
			local nodes = next(byGroup) and ask(C_Traits.GetTreeNodes, treeID)
			for _, nodeID in ipairs(type(nodes) == "table" and nodes or {}) do
				nodeID = Pub(nodeID)
				local node = nodeID and ask(C_Traits.GetNodeInfo, config, nodeID)
				local groupIDs, rank, x
				if type(node) == "table" then groupIDs, rank, x = Pub(node.groupIDs), Pub(node.currentRank), Pub(node.posX) end
				for _, groupID in ipairs(type(groupIDs) == "table" and groupIDs or {}) do
					groupID = Pub(groupID)
					local t = groupID and byGroup[groupID]
					if t then
						if type(rank) == "number" then t.points, total = t.points + rank, total + rank end
						if type(x) == "number" and x < t.x then t.x = x end
					end
				end
			end
		end
		if total > 0 then
			table.sort(trees, function(a, b) return a.x < b.x end)
			return trees
		end
	end
	return nil
end

-- The number of the talent tree with the most points (1 to 3), nil without points. Read anew every 10 s
-- at most (the bar and the watcher ask often) and at once after a talent change (treeAt = nil in the
-- event handler); no answer (talents not loaded yet) is not kept.
local treeAt, treeBest
function ns.BestTree()
	local t = GetTime()
	if treeAt and t - treeAt < 10 then return treeBest end
	treeAt, treeBest = nil, nil
	local bestPoints = 0
	for i, tree in ipairs(readTrees() or {}) do
		if tree.points > bestPoints then treeBest, bestPoints = i, tree.points end
	end
	if not treeBest and GetTalentTabInfo then
		for i = 1, 3 do
			local ok, _, _, p4, _, p6 = pcall(GetTalentTabInfo, i)
			local points = ok and ((type(p4) == "number" and p4) or (type(p6) == "number" and p6)) or 0
			if not issecret(points) and points > bestPoints then treeBest, bestPoints = i, points end
		end
	end
	if treeBest then treeAt = t end
	return treeBest
end

-- The player's role: the setting, else the group role, else the talent tree with the most points.
local TREE_ROLE = {
	WARRIOR = { "MELEE", "MELEE", "TANK" }, PALADIN = { "HEALER", "TANK", "MELEE" }, ROGUE = { "MELEE", "MELEE", "MELEE" },
	HUNTER = { "MELEE", "MELEE", "MELEE" }, PRIEST = { "HEALER", "HEALER", "CASTER" }, SHAMAN = { "CASTER", "MELEE", "HEALER" },
	MAGE = { "CASTER", "CASTER", "CASTER" }, WARLOCK = { "CASTER", "CASTER", "CASTER" }, DRUID = { "CASTER", "MELEE", "HEALER" },
}
local function role()
	local r = db.consRole
	if r and r ~= "auto" and ROLE_STATS[r] then return r end
	if UnitGroupRolesAssigned then
		local ok, g = pcall(UnitGroupRolesAssigned, "player")
		if ok and readable(g) then
			if g == "TANK" then return "TANK" elseif g == "HEALER" then return "HEALER" end
		end
	end
	local trees = TREE_ROLE[CLASS] or TREE_ROLE.WARRIOR
	return trees[ns.BestTree() or 1] or "MELEE"
end

---------------------------------------------------------------- what is missing
local bagItems = {}   -- item id -> { id, spell, kind, effect, level }
local ownSpells = {}  -- use spell id of an item in the bags -> its entry

-- The kind of a consumable for the warnings (ConsKind.lua, Kind.Watch): FLASK, ELIXIR, SCROLL, FOOD, CHILI,
-- ALCOHOL, WEAPON, HEALPOT, MANAPOT, BOMB, or nil.
local function kindOf(id, e, spell)
	local _, _, _, _, _, classId, subId = getItemInfoInstant(id)
	-- English item names are the last fallback, on English clients only
	return Kind.Watch(id, e, classId, subId, ENGLISH and itemName(id) or "", refOf(spell))
end

-- What the bar (ConsBar.lua) shares with the watcher.
ns.Cons = { effectOf = effectOf, kindOf = kindOf, refOf = refOf, english = ENGLISH, usable = usable, itemName = itemName, itemIcon = itemIcon,
	itemCount = itemCount, FED_NAMES = FED_NAMES, BLUNT = BLUNT, want = function() return ROLE_STATS[role()] end }

-- One short line for what an item does, for the bar's picker (design B): "+20 Str · 15 min",
-- "+12 Sta/Spi · 15 min", "1050-1750 health", "2148 health · 30 sec". Read from effectOf's result
-- (stat words and the duration of the spell description); nil when the text says nothing it knows.
do
	local SHORT = { AGI = L["Agi"], STR = L["Str"], STA = L["Sta"], INT = L["Int"], SPI = L["Spi"], AP = L["AP"], ARMOR = L["Armor"],
		DEF = L["Def"], MP5 = L["MP5"], HP5 = L["HP5"], HP = L["Health"], HIT = L["Hit"], WDMG = L["Dmg"], CRIT = L["Crit"],
		SPELLCRIT = L["Spell crit"], HEAL = L["Healing"], SP = L["Spell dmg"], SP_ARCANE = L["Arcane"], SP_FIRE = L["Fire"],
		SP_FROST = L["Frost"], SP_SHADOW = L["Shadow"], SP_NATURE = L["Nature"], SP_HOLY = L["Holy"] }
	local ORDER = { "STR", "AGI", "STA", "INT", "SPI", "AP", "SP", "SP_ARCANE", "SP_FIRE", "SP_FROST", "SP_SHADOW",
		"SP_NATURE", "SP_HOLY", "HEAL", "CRIT", "SPELLCRIT", "HIT", "WDMG", "ARMOR", "DEF", "HP", "MP5", "HP5" }
	local function duration(min)
		if not min then return nil end
		if min >= 60 and min % 60 == 0 then return format(L["%s h"], min / 60) end
		if min >= 1 then return format(L["%s min"], math.floor(min + 0.5)) end
		return format(L["%s sec"], math.floor(min * 60 + 0.5))
	end
	function ns.Cons.effectLine(e)
		if type(e) ~= "table" or type(e.text) ~= "string" then return nil end
		local d, parts = e.text, {}
		local shown = {}
		for _, k in ipairs(ORDER) do
			if e.stats[k] and #shown < 3 then shown[#shown + 1] = SHORT[k] end
		end
		if #shown > 0 then
			local n = d:match("by (%d+)") or d:match("gain (%d+)") or d:match("increases? [%a%s]-(%d+)")
			if e.foreign then n = e.amount end
			parts[1] = (n and ("+" .. n .. " ") or "") .. table.concat(shown, "/")
		elseif e.foreign then
			if e.lo then parts[1] = e.lo .. "-" .. e.hi .. " " .. e.res end
		else
			local a, b, what = d:match("restores (%d+) to (%d+) (%a+)")
			if a then
				parts[1] = a .. "-" .. b .. " " .. what
			else
				local n, w = d:match("restores (%d+) (%a+)")
				if n then
					parts[1] = n .. " " .. w
					local s = tonumber(d:match(" over (%d+) sec"))
					if s and not e.minutes then parts[2] = format(L["%s sec"], s) end
				end
			end
		end
		parts[#parts + 1] = duration(e.minutes)
		if #parts == 0 then return nil end
		return table.concat(parts, LOCALE == "ruRU" and " - " or " · ") -- Russian fonts lack "·"
	end
end

local function scanBags()
	wipe(bagItems)
	wipe(ownSpells)
	waiting = false
	if not (C_Container and C_Container.GetContainerNumSlots) then return end
	for bag = 0, 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local id = C_Container.GetContainerItemID(bag, slot)
			if readable(id) and not bagItems[id] then
				local _, spell = getItemSpell(id)
				local e = readable(spell) and effectOf(spell, id)
				local kind = e and kindOf(id, e, spell)
				if kind and usable(id, bag, slot) then
					local level = select(4, getItemInfo(id))
					bagItems[id] = { id = id, spell = spell, kind = kind, effect = e, level = tonumber(level) or 0 }
					ownSpells[spell] = bagItems[id]
					-- remembered, so the buff still counts as an elixir once the last one is used
					if kind == "ELIXIR" and db and db.consElixirSpells then db.consElixirSpells[spell] = true end
					if kind == "FLASK" and db and db.consFlaskSpells then db.consFlaskSpells[spell] = true end
				end
			end
		end
	end
end

-- Your buffs: the stats covered by elixirs, scrolls and class buffs, and whether a flask,
-- food, chili or alcohol is up. nil: buff details are hidden right now (then nothing is shown).
local cover, have = {}, {}
local function readBuffs(renewAt)
	wipe(cover)
	wipe(have)
	loadNames()
	local now = GetTime()
	for i = 1, 40 do
		local a = ns.AuraAt("player", i, "HELPFUL")
		if a == nil then break end
		if a == false or not (readable(a.spellId) and readable(a.name) and readable(a.duration)
			and readable(a.expirationTime)) then
			return nil
		end
		local mine = ownSpells[a.spellId]
		local left = (a.expirationTime > 0) and (a.expirationTime - now) or math.huge
		-- your own consumables count as missing a little before they run out (Rebuff below)
		if not (mine and left < renewAt) then
			local kind = mine and mine.kind
			local item = buffItem(a.spellId)
			if not kind then
				local d = Kind.Item(item)
				local known = d and Kind.WATCH_OF[d.kind]
				if known == "FLASK" or (db and db.consFlaskSpells and db.consFlaskSpells[a.spellId])
					or (ENGLISH and a.name:find("Flask", 1, true)) then
					kind = "FLASK"
				elseif known == "FOOD" or known == "CHILI" or known == "ALCOHOL" then
					kind = known
				elseif FED_NAMES[a.name] or (a.duration >= 840 and a.duration <= 905) then
					kind = "FOOD"
				elseif known == "ELIXIR" then
					kind = "ELIXIR"
				end
			end
			if kind == "FLASK" or kind == "FOOD" or kind == "CHILI" or kind == "ALCOHOL" then
				have[kind] = true
			else
				-- an elixir of yours, one seen in your bags before, or one named so: no empty Elixir button
				if kind == "ELIXIR" or (not kind and ((db and db.consElixirSpells and db.consElixirSpells[a.spellId])
					or (ENGLISH and a.name:find("Elixir", 1, true)))) then
					have.ELIXIR = true
				end
				-- elixirs, scrolls and class buffs: one effect per stat
				local e = effectOf(a.spellId, item)
				if e then for k in pairs(e.stats) do cover[k] = true end end
			end
		end
	end
	return true
end

-- A timed line of a weapon's tooltip ("Sharpened +8 (29 min)"): the game's own formats on other clients.
local enchantTimes
local function timedLine(t)
	if not enchantTimes then
		enchantTimes = { "%(%d+ min%)", "%(%d+ sec%)", "%(%d+ hour" }
		if not ENGLISH then
			for _, key in ipairs({ "ITEM_ENCHANT_TIME_LEFT_MIN", "ITEM_ENCHANT_TIME_LEFT_SEC", "ITEM_ENCHANT_TIME_LEFT_HOURS",
				"ITEM_ENCHANT_TIME_LEFT_DAYS" }) do
				-- "%s (%d Min.)" -> the part from the bracket up to the unit
				local f = _G[key]
				local tail = type(f) == "string" and f:match("%%s%s*(.+)$")
				if tail then
					tail = tail:gsub("|4.*$", ""):gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%d", "%%d+")
					enchantTimes[#enchantTimes + 1] = tail
				end
			end
		end
	end
	for _, p in ipairs(enchantTimes) do
		if t:find(p) then return true end
	end
	return false
end

-- Temporary enchants on the main hand: 0, 1 or 2 (an imbue or poison next to an oil or stone,
-- Forever). Counted from the weapon's tooltip, timed lines; without it from GetWeaponEnchantInfo.
local function weaponEnchants()
	local has = GetWeaponEnchantInfo and GetWeaponEnchantInfo()
	if issecret(has) then return nil end
	if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return has and 1 or 0 end
	local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", 16)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return has and 1 or 0 end
	local n = 0
	for _, line in ipairs(data.lines) do
		local t = line.leftText
		if readable(t) and timedLine(t) then n = n + 1 end
	end
	return max(n, has and 1 or 0)
end
local IMBUE_CLASS = { ROGUE = true, SHAMAN = true, WARLOCK = true }

local function sortByLevel(a, b)
	if a.level ~= b.level then return a.level > b.level end
	return a.id < b.id
end

-- The list to show: { id, kind, missing = { KEY = true } } for items; { id, kind, reagent = true, count, limit }
-- for stock that runs low (class reagents, potions, explosives: shown in red, no click).
local result = {}
local function add(t)
	result[#result + 1] = t
	return t
end
local function evaluate()
	wipe(result)
	scanBags()
	-- a buff that runs out soon is still there: the bar gives it a red edge, not a glow
	if not readBuffs(0) then return result end
	local want = ROLE_STATS[role()]
	local list = {}
	for _, it in pairs(bagItems) do list[#list + 1] = it end
	tsort(list, sortByLevel)
	local function useful(it)
		for k in pairs(it.effect.stats) do if want[k] then return true end end
		return false
	end
	local function on(kind) return db["consKind" .. kind] ~= false end
	-- one flask, one food, one chili, one alcohol: the best of each that fits the role
	for _, kind in ipairs({ "FLASK", "FOOD", "CHILI", "ALCOHOL" }) do
		if not have[kind] and on(kind) then
			local pick
			for _, it in ipairs(list) do
				if it.kind == kind and (kind == "CHILI" or useful(it)) then pick = it; break end
			end
			-- food: any Well Fed food is better than none
			if not pick and kind == "FOOD" then
				for _, it in ipairs(list) do if it.kind == "FOOD" then pick = it; break end end
			end
			if pick then add({ id = pick.id, kind = kind, missing = pick.effect.stats }) end
		end
	end
	-- elixirs, then scrolls: one per stat; a stat a buff already gives is skipped
	local taken = {}
	for k in pairs(cover) do taken[k] = true end
	for _, kind in ipairs({ "ELIXIR", "SCROLL" }) do
		for _, it in ipairs(list) do
			if it.kind == kind and on(kind) then
				local miss
				for k in pairs(it.effect.stats) do
					if want[k] and not taken[k] then miss = miss or {}; miss[k] = true end
				end
				-- an elixir whose stat is taken counts for none of it: Forever keeps one effect per stat
				local clash = false
				for k in pairs(it.effect.stats) do if taken[k] and want[k] then clash = true end end
				if miss and not (kind == "SCROLL" and clash) then
					for k in pairs(it.effect.stats) do taken[k] = true end
					add({ id = it.id, kind = kind, missing = miss })
				end
			end
		end
	end
	-- an oil or stone on the main hand
	local weapon = GetInventoryItemID("player", 16)
	-- the weapon's tooltip only when that warning is on
	local enchants = on("WEAPON") and readable(weapon) and weaponEnchants()
	if enchants and enchants < (IMBUE_CLASS[CLASS] and 2 or 1) then
		local _, _, _, _, _, _, wsub = getItemInfoInstant(weapon)
		for _, it in ipairs(list) do
			if it.kind == "WEAPON" and Kind.Fits(it.effect, BLUNT[wsub]) and useful(it) then
				add({ id = it.id, kind = "WEAPON", missing = it.effect.stats })
				break
			end
		end
	end
	-- a kind that is missing with none of it in your bags (Ben's test of #42): an empty button, so you
	-- see what to buy. Only what the character could use: flasks from level FLASK_LEVEL.
	local inBags = {}
	for _, it in ipairs(list) do inBags[it.kind] = true end
	local level = UnitLevel and UnitLevel("player")
	if on("FLASK") and not have.FLASK and not inBags.FLASK and readable(level) and level >= FLASK_LEVEL then
		add({ kind = "FLASK", empty = true })
	end
	if on("ELIXIR") and not have.ELIXIR and not inBags.ELIXIR then add({ kind = "ELIXIR", empty = true }) end
	if on("FOOD") and not have.FOOD and not inBags.FOOD then add({ kind = "FOOD", empty = true }) end
	-- healing and mana potions, explosives running low: the best one, with the count of all of its kind
	local lowAt = db.consCombatMin or 5
	if lowAt > 0 then
		local mana = UnitPowerMax and UnitPowerMax("player", 0)
		for _, kind in ipairs({ "HEALPOT", "MANAPOT", "BOMB" }) do
			local pick, n = nil, 0
			for _, it in ipairs(list) do
				if it.kind == kind then
					pick = pick or it
					local c = itemCount(it.id)
					if readable(c) then n = n + c end
				end
			end
			local needs = kind ~= "MANAPOT" or (readable(mana) and mana > 0)
			if pick and needs and on(kind) and n < lowAt then add({ id = pick.id, kind = kind, reagent = true, count = n, limit = lowAt }) end
		end
	end
	-- reagents running low
	for _, r in ipairs(on("REAGENT") and REAGENTS[CLASS] or {}) do
		local knows = false
		for _, s in ipairs(r.spells) do
			---@diagnostic disable-next-line: deprecated
			if IsPlayerSpell and IsPlayerSpell(s) then knows = true; break end
		end
		local limit = r.half and max(1, floor((db.consReagentMin or 10) / 2)) or (db.consReagentMin or 10)
		local n = itemCount(r.item)
		if knows and readable(n) and n < limit then add({ id = r.item, reagent = true, count = n, limit = limit }) end
	end
	return result
end

---------------------------------------------------------------- what the bar glows for
local KIND_TEXT = { FLASK = L["Flask"], ELIXIR = L["Elixir"], SCROLL = L["Scroll"], FOOD = L["Well Fed food"], CHILI = L["Dragonbreath Chili"],
	ALCOHOL = L["Drink"], WEAPON = L["Weapon oil or stone"], HEALPOT = L["Healing potion"], MANAPOT = L["Mana potion"],
	BOMB = L["Explosive"] }
local STAT_TEXT = { AGI = L["Agility"], STR = L["Strength"], STA = L["Stamina"], INT = L["Intellect"], SPI = L["Spirit"], AP = L["attack power"],
	ARMOR = L["armour"], DEF = L["defence"], MP5 = L["mana per 5 sec"], HP5 = L["health per 5 sec"], HP = L["health"], HIT = L["hit"],
	WDMG = L["weapon damage"], CRIT = L["crit"], SPELLCRIT = L["spell crit"], HEAL = L["healing"], SP = L["spell damage"],
	SP_ARCANE = L["arcane damage"], SP_FIRE = L["fire damage"], SP_FROST = L["frost damage"], SP_SHADOW = L["shadow damage"],
	SP_NATURE = L["nature damage"], SP_HOLY = L["holy damage"] }

-- "Missing: Agility, Strength" for the bar's tooltip, from an entry of evaluate().
local function missingText(r)
	local stats = {}
	for k in pairs(r.missing or {}) do stats[#stats + 1] = STAT_TEXT[k] or k end
	tsort(stats)
	return (KIND_TEXT[r.kind] or r.kind) .. (#stats > 0 and (": " .. table.concat(stats, ", ")) or "")
end
ns.Cons.missingText = missingText

local readyUntil, previewUntil = 0, 0

-- The warnings are on now: switched on, out of combat, and in a dungeon or raid, after a ready check
-- or in a preview.
local function active()
	if not db or not db.consGlow or InCombatLockdown() then return false end
	local now = GetTime()
	if now < readyUntil or now < previewUntil then return true end
	local _, itype = IsInInstance()
	return itype == "party" or itype == "raid"
end

-- For the bar (ConsBar.lua, Ben's option A): what your role is missing and is in your bags, in the
-- order of evaluate() (flask, Well Fed food, chili, drink, elixirs, scrolls, weapon oil or stone, then
-- stock running low). nil while the warnings are off or not now.
function ns.ConsMissing()
	if not active() then return nil end
	local list = evaluate()
	if not waiting then
		waitRetries = 0
	elseif not retryQueued and waitRetries < 10 then
		waitRetries, retryQueued = waitRetries + 1, true
		C_Timer.After(1, function()
			retryQueued = false
			if ns.ConsBarQueue then ns.ConsBarQueue() end
		end)
	end
	-- the preview shows something either way: nothing missing, a sample empty Flask button
	if #list == 0 and GetTime() < previewUntil then return { { kind = "FLASK", empty = true } } end
	return list
end
ns.ConsActive = active

local function update()
	if ns.ConsBarQueue then ns.ConsBarQueue() end
end

-- One chat line per instance when reagents, potions or explosives run low (5a).
local warnedFor
local function warnReagents()
	local _, itype = IsInInstance()
	if not (db and db.consBar) or not (itype == "party" or itype == "raid") then return end
	local name, _, _, _, _, _, _, instanceId = GetInstanceInfo()
	local key = tostring(instanceId) .. tostring(name)
	if warnedFor == key then return end
	warnedFor = key
	local low = {}
	for _, r in ipairs(evaluate()) do
		if r.reagent then low[#low + 1] = format("%s %d", itemName(r.id), r.count) end
	end
	if #low > 0 then print((PREFIX or "ProcFlare: ") .. format(L["running low: %s"], table.concat(low, ", "))) end
end

-- The ready check alert (6a): one large line in the middle of the screen naming what is missing, with
-- a sound, only when something is. Off by default. The bar's low counts and reagents are left out.
local ALERT_TIME = 8
local alertFrame
local function showAlert(text)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if not alertFrame then
		alertFrame = CreateFrame("Frame", nil, UIParent)
		alertFrame:SetFrameStrata("HIGH")
		alertFrame:SetSize(900, 40)
		alertFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
		alertFrame:EnableMouse(false)
		alertFrame.text = alertFrame:CreateFontString(nil, "OVERLAY")
		if UI then UI:TitleFont(alertFrame.text, ADDON, 28, "GameFontNormalHuge") else alertFrame.text:SetFontObject("GameFontNormalHuge") end
		alertFrame.text:SetPoint("CENTER")
		alertFrame.text:SetShadowOffset(2, -2)
		alertFrame.text:SetShadowColor(0, 0, 0, 1)
		alertFrame.text:SetTextColor(1, 0.55, 0.44)
		local fade = alertFrame:CreateAnimationGroup()
		local a = fade:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0)
		a:SetStartDelay(ALERT_TIME)
		a:SetDuration(1)
		fade:SetScript("OnFinished", function() alertFrame:Hide() end)
		alertFrame.fade = fade
	end
	alertFrame.text:SetText(text)
	alertFrame.fade:Stop()
	alertFrame:SetAlpha(1)
	alertFrame:Show()
	alertFrame.fade:Play()
	if UI then UI:PlaySound(db.consAlertSound, "RAID_WARNING", db.channel or "SFX") end
end

-- "Missing: Flask, Elixir, Well Fed food": each kind once, in the bar's order.
local function alertText()
	local names, seen = {}, {}
	for _, r in ipairs(evaluate()) do
		local t = not r.reagent and (KIND_TEXT[r.kind] or r.kind)
		if t and not seen[t] then seen[t] = true; names[#names + 1] = t end
	end
	return #names > 0 and format(L["Missing: %s"], table.concat(names, ", ")) or nil
end

local function readyAlert(retry)
	if not (db and db.consAlert) or InCombatLockdown() then return end
	local text = alertText()
	-- item data still loading: look once more a second later
	if waiting and not retry then C_Timer.After(1, function() readyAlert(true) end) return end
	if text then showAlert(text) end
end

-- Test button: what is missing now, else a sample line.
function ns.ConsAlertTest()
	showAlert(alertText() or L["Missing: Flask, Well Fed food (sample)"])
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1)
	if event == "SPELL_DATA_LOAD_RESULT" then
		if not ns.ConsWaitsFor(arg1) then return end
	elseif event == "CHARACTER_POINTS_CHANGED" or event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE"
		or event == "ACTIVE_TALENT_GROUP_CHANGED" then
		treeAt = nil -- the talent trees are read again (role, sound pack)
	elseif event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" or event == "SPELLS_CHANGED"
		or event == "UPDATE_FACTION" then
		-- requirements may have changed: tooltips are read again at the next rebuild (the bar rebuilds
		-- on level, skill and spell changes itself; reputation alone does not rebuild)
		ns.ConsUsableReset()
		if event ~= "SPELLS_CHANGED" then return end
	end
	if event == "READY_CHECK" then
		readyUntil = GetTime() + READY_CHECK_TIME
		C_Timer.After(READY_CHECK_TIME + 0.5, update)
		C_Timer.After(0.5, readyAlert)
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		local _, itype = IsInInstance()
		if not (itype == "party" or itype == "raid") then
			warnedFor = nil -- out of the instance: the next one warns again
		else
			C_Timer.After(5, warnReagents)
		end
	end
	update()
end)

-- Once per profile (ConsProfiles.lua) and for the live settings, from the watcher row of #34 to #40
-- (Ben's option A, 10a): a watcher that was on switches the bar on, shown in dungeons and raids as the
-- row was; its switch becomes the glow; its place and size are dropped. Role and limits stay as they are.
function ns.ConsMigrate(p)
	if type(p) ~= "table" or (p.consumables == nil and p.consPos == nil and p.consScale == nil) then return end
	if p.consumables ~= false and not p.consBar then
		p.consBar = true
		p.consBarInstance = true
	end
	if p.consGlow == nil then p.consGlow = p.consumables ~= false end
	p.consumables, p.consPos, p.consScale = nil, nil, nil
end

-- Your consumables that are about to run out: looked at every 15 seconds while the warnings are on.
local ticker

function ns.ConsInit(saved, prefix)
	db, PREFIX = saved, prefix
	ns.ConsMigrate(db)
	-- this character's profile first (ConsProfiles.lua), then defaults for what it does not hold
	if ns.ConsProfilesInit then ns.ConsProfilesInit(db, prefix) end
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	if type(db.consElixirSpells) ~= "table" then db.consElixirSpells = {} end
	if type(db.consFlaskSpells) ~= "table" then db.consFlaskSpells = {} end
	loadNames()
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "READY_CHECK", "SPELLS_CHANGED",
		"GROUP_ROSTER_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_ROLES_ASSIGNED", "SPELL_DATA_LOAD_RESULT",
		"PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "UPDATE_FACTION", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE",
		"ACTIVE_TALENT_GROUP_CHANGED" }) do
		pcall(events.RegisterEvent, events, e)
	end
	if not ticker then
		ticker = C_Timer.NewTicker(15, function() if active() then update() end end)
	end
	if ns.ConsBarInit then ns.ConsBarInit(db, PREFIX) end
end

-- After a profile switch or import: defaults for what a loaded profile does not hold.
function ns.ConsDefaults()
	ns.ConsMigrate(db)
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
end

function ns.ConsRefresh()
	update()
end

-- The glow for 30 seconds, also outside an instance.
function ns.ConsPreview()
	previewUntil = GetTime() + PREVIEW_TIME
	update()
	C_Timer.After(PREVIEW_TIME + 0.5, update)
end

-- /pfl cons: what the warnings read, to check it against the game.
function ns.ConsDebug()
	local p = PREFIX or "ProcFlare: "
	local _, itype = IsInInstance()
	print(p .. format("glow=%s active=%s instance=%s role=%s", tostring(db.consGlow), tostring(active()),
		tostring(itype), role()))
	local list = evaluate()
	for _, it in pairs(bagItems) do
		local stats = {}
		for k in pairs(it.effect.stats) do stats[#stats + 1] = k end
		tsort(stats)
		print(p .. format("  bag: %s (%d) %s spell=%s level=%d %s", itemName(it.id), it.id, it.kind, tostring(it.spell),
			it.level, table.concat(stats, ",")))
	end
	local covered, up = {}, {}
	for k in pairs(cover) do covered[#covered + 1] = k end
	for k in pairs(have) do up[#up + 1] = k end
	tsort(covered)
	tsort(up)
	print(p .. "  covered: " .. table.concat(covered, ",") .. "  up: " .. table.concat(up, ",") ..
		"  weapon enchants: " .. tostring(weaponEnchants()))
	for _, r in ipairs(list) do
		if r.id then
			print(p .. format("  missing: %s (%d) %s", itemName(r.id), r.id, r.reagent and ("low " .. r.count) or r.kind))
		else -- none in the bags
			print(p .. "  missing: none in the bags " .. tostring(r.kind))
		end
	end
	for _, r in ipairs(REAGENTS[CLASS] or {}) do
		print(p .. format("  reagent: %s (%d) count=%d", itemName(r.item), r.item, itemCount(r.item)))
	end
	print(p .. format("  tooltips read since login: %d", tipReads))
	if ns.ConsBarDebug then ns.ConsBarDebug() end
end

-- Settings, all in the Consumables tab (Ben's option A, Dec 2026), on five pages (pages, BencepoUI 34,
-- Dec 24): Items (the tiles, one per kind of the bar, with its "Bar" and "Warn" switches, and the two main
-- switches), Bar (its layout, when it shows, the picker), Rotation (Ben, Dec 25), Warnings, Profiles.
function ns.ConsOptions(win, LX, R, pages)
	-- the sections made next go into this page (win:Section follows the tab's page)
	local function page(key)
		local p = pages and pages[key]
		if p and p.tab and p.tab.Page then p.tab:Page(key) end
	end
	ns.ConsPage = page -- ConsBar.lua puts the potion rotation on its own page
	page("items")
	if ns.ConsBarGrid then ns.ConsBarGrid(win, LX, R) end
	page("bar")
	if ns.ConsBarOptions then ns.ConsBarOptions(win, LX, R) end
	page("warn")
	local sec = win:Section("consumables", L["Warnings"], 242, "bell")
	local function set(key) return function(v) db[key] = v; update() end end
	sec:Dropdown(LX, -6, L["Role"], 200, { { "auto", L["Automatic (group role, talents)"] }, { "TANK", L["Tank"] }, { "HEALER", L["Healer"] },
		{ "MELEE", L["Damage: melee and ranged"] }, { "CASTER", L["Damage: caster"] } }, function() return db.consRole end,
		set("consRole"), L["Which stats count. Automatic: the role set in your group, else your talents."])
	local prev = sec:Button(L["Preview"], 110, ns.ConsPreview, L["The glow for 30 seconds, also outside an instance. The bar must be on; nothing missing: a sample flask."], "play")
	prev:SetPoint("TOPLEFT", R, -22)
	sec:Check(LX, -56, L["Red edge when a buff runs out"], L["A button whose buff runs out soon gets a red edge, with the time left."], function() return db.consRedEdge end, set("consRedEdge"))
	sec:Slider(R, -52, L["Red edge below"], 1, 15, 1, function() return db.consRedMin end, set("consRedMin"),
		L["Minutes left on the buff when the red edge starts."], 170, function(v) return format(L["%s min"], v) end)
	sec:Slider(LX, -86, L["Potions, explosives low below"], 0, 20, 1, function() return db.consCombatMin end,
		set("consCombatMin"), L["Healing and mana potions and engineering explosives: the count on their button turns red below this (all of that kind in your bags), and one chat line when you enter an instance. 0: never."], 170)
	sec:Slider(R, -86, L["Reagents low below"], 1, 40, 1, function() return db.consReagentMin end, set("consReagentMin"),
		L["Your class's reagents (e.g. Symbol of Kings, Sacred Candle, Arcane Powder): one chat line when you enter an instance below this count; Soul Shards below half of it."], 170)
	-- the warnings without a tile of their own (the tiles' "Warn" switches have the rest)
	local extra = { { "CHILI", L["Dragonbreath Chili"], L["Glows on the Buff food button when you have it but not its buff."] },
		{ "ALCOHOL", L["Drink (rum, grog)"], L["Glows on the Buff food button when you have one but not its buff."] },
		{ "REAGENT", L["Class reagents low"], L["One chat line when you enter an instance with your class's reagents below the count above."] } }
	for i, k in ipairs(extra) do
		local key = "consKind" .. k[1]
		sec:Check(i == 2 and R or LX, -128 - (i == 3 and 26 or 0), k[2], k[3], function() return db[key] ~= false end, set(key))
	end
	sec:Check(LX, -186, L["Alert on a ready check"], L["On a ready check, one large line in the middle of the screen names what your role is missing (flask, elixirs, food, weapon oil or stone), with a sound. Nothing missing: no alert. Works without the bar."], function() return db.consAlert end, set("consAlert"))
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI then
		sec:Dropdown(R, -178, L["Alert sound"], 200, UI:SoundChoices(), function() return db.consAlertSound end,
			function(v) db.consAlertSound = v; UI:PlaySound(v, "RAID_WARNING", db.channel or "SFX") end,
			L["The sound of the ready check alert. Uses the sound channel set under Alerts > Sounds."])
	end
	local test = sec:Button(L["Test alert"], 110, ns.ConsAlertTest, L["The alert as a ready check shows it: what is missing now, else a sample line."], "play")
	test:SetPoint("TOPLEFT", LX, -212)
	page("profiles")
	if ns.ConsProfileOptions then ns.ConsProfileOptions(win, LX, R) end
end
