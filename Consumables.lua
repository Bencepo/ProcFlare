-- ProcFlare: Consumables
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- The consumables watcher (#27): in a dungeon or raid, and for two minutes after a ready check,
-- a row of buttons shows the flask, elixirs, food, drink and weapon oil or stone your role is
-- missing and that are in your bags; a click uses the item. Reagents of your class, healing and mana
-- potions and engineering explosives that run low show at the end of the row with their count in red.
-- Items the character cannot use (level, profession skill, class, reputation) are never shown.
--
-- Everything is read from the game: what an item does comes from its use spell (C_Item.GetItemSpell
-- and the spell's description), what you already have from your buffs and the weapon. ProcFlare's own
-- data is only which stats count for which role, WoW Forever's stacking rules and a short list of
-- class reagents. English game client: the stats are read from the description texts.

local _, ns = ...
local floor, max, min = math.floor, math.max, math.min
local format = string.format
local ipairs, pairs, pcall, tonumber, tostring, type, wipe = ipairs, pairs, pcall, tonumber, tostring, type, wipe
local tsort = table.sort
local GetTime = GetTime
local issecret = ns.issecret
local function readable(v) return not issecret(v) and v ~= nil end

local _, CLASS = UnitClass("player")
local MAX_BUTTONS = 10
local READY_CHECK_TIME = 120 -- seconds the watcher shows after a ready check
local PREVIEW_TIME = 30

local DEFAULTS = {
	consumables = true,   -- the watcher
	consRole = "auto",    -- auto, TANK, HEALER, MELEE, CASTER
	consReagentMin = 10,  -- a reagent below this count is shown (Soul Shards: half)
	consCombatMin = 5,    -- healing and mana potions, explosives: shown below this count (0: never)
	consScale = 100,      -- size in percent
}
-- what the watcher looks for, each can be switched off (#27 part 3): consKind<KIND>
local WATCH_KINDS = { { "FLASK", "Flask" }, { "ELIXIR", "Elixirs" }, { "SCROLL", "Scrolls" }, { "FOOD", "Well Fed food" },
	{ "CHILI", "Dragonbreath Chili" }, { "ALCOHOL", "Drink (rum, grog)" }, { "WEAPON", "Weapon oil or stone" },
	{ "REAGENT", "Class reagents low" }, { "HEALPOT", "Healing potions low" }, { "MANAPOT", "Mana potions low" },
	{ "BOMB", "Explosives low" } }
for _, k in ipairs(WATCH_KINDS) do DEFAULTS["consKind" .. k[1]] = true end
-- profiles (ConsProfiles.lua) hold these, plus the place
ns.consKeys = ns.consKeys or {}
for k in pairs(DEFAULTS) do ns.consKeys[k] = true end
ns.consKeys.consPos = true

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

-- Words in a description and the stat they stand for; the first match of a word wins.
local STAT_WORDS = {
	{ "agility", "AGI" }, { "strength", "STR" }, { "stamina", "STA" }, { "intellect", "INT" },
	{ "spirit", "SPI" }, { "attack power", "AP" }, { "armor", "ARMOR" }, { "defense", "DEF" },
	{ "mana every 5", "MP5" }, { "mana per 5", "MP5" }, { "mana regeneration", "MP5" },
	{ "health every 5", "HP5" }, { "health per 5", "HP5" }, { "maximum health", "HP" },
	{ "chance to hit", "HIT" }, { "hit chance", "HIT" }, { "weapon damage", "WDMG" },
}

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
-- Food and drink extras that stack on top of a Well Fed food (Forever): Dragonbreath Chili and alcohol.
local CHILI = { [12217] = true }
local ALCOHOL = { [21151] = true, [18269] = true, [18284] = true } -- Rumsey Rum Black Label, Gordok Green Grog, Kreeg's Stout Beatdown
-- Names of the food buffs (Forever adds Nutritious Food and Drink next to Well Fed).
local FED_NAMES = { ["Well Fed"] = true, ["Nutritious Food"] = true, ["Nutritious Drink"] = true }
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
local function usable(id, bag, slot)
	if C_Item.IsUsableItem then
		local ok, can = pcall(C_Item.IsUsableItem, id)
		if ok and readable(can) and not can then return false end
	end
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return true end
	local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return true end
	for i = 2, #data.lines do
		local line = data.lines[i]
		if isRed(line.leftColor) or isRed(line.rightColor) then return false end
	end
	return true
end

-- What a spell does, from its description: { stats = { KEY = true }, minutes = n, text = lower case }.
-- Spell texts load on demand: an empty one asks the game and is tried again later.
local spellCache = {}
local waiting = false
local function effectOf(spellId)
	if not readable(spellId) then return nil end
	local e = spellCache[spellId]
	if e then return e end
	local ok, desc = pcall(C_Spell.GetSpellDescription, spellId)
	if not ok or not readable(desc) or desc == "" then
		if C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spellId) end
		waiting = true
		return nil
	end
	local d = desc:lower()
	local stats = {}
	for _, w in ipairs(STAT_WORDS) do
		if d:find(w[1], 1, true) then stats[w[2]] = true end
	end
	if d:find("critical", 1, true) then stats[d:find("spell", 1, true) and "SPELLCRIT" or "CRIT"] = true end
	if d:find("healing", 1, true) then stats.HEAL = true end
	-- a school's spell damage (Shadow Power) is its own stat; all schools (Greater Arcane Elixir) another
	local school
	for _, sc in ipairs({ "arcane", "fire", "frost", "shadow", "nature", "holy" }) do
		if d:find(sc .. " spell", 1, true) or d:find(sc .. " damage", 1, true) then
			stats["SP_" .. sc:upper()], school = true, true
		end
	end
	if not school and (d:find("spell damage", 1, true) or d:find("magical spells", 1, true)) then stats.SP = true end
	-- "all attributes" (Mark of the Wild) and percentages (Kings) block no single elixir
	if d:find("all attributes", 1, true) or d:find("all stats", 1, true) then
		for _, k in ipairs({ "AGI", "STR", "STA", "INT", "SPI" }) do stats[k] = nil end
	end
	local minutes
	local n, unit = d:match("for (%d+) (%a+)")
	n = tonumber(n)
	if n and unit then
		if unit:find("^hr") or unit:find("^hour") then minutes = n * 60
		elseif unit:find("^min") then minutes = n
		elseif unit:find("^sec") then minutes = n / 60 end
	end
	e = { stats = stats, minutes = minutes, text = d }
	spellCache[spellId] = e
	return e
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
	local best, bestPoints = 1, -1
	if GetTalentTabInfo then
		for i = 1, 3 do
			local ok, _, _, p4, _, p6 = pcall(GetTalentTabInfo, i)
			local points = ok and ((type(p4) == "number" and p4) or (type(p6) == "number" and p6)) or 0
			if not issecret(points) and points > bestPoints then best, bestPoints = i, points end
		end
	end
	return trees[best] or "MELEE"
end

---------------------------------------------------------------- what is missing
local bagItems = {}   -- item id -> { id, spell, kind, effect, level }
local ownSpells = {}  -- use spell id of an item in the bags -> its entry

-- The kind of a consumable: FLASK, ELIXIR (also Juju, long potions), SCROLL, FOOD, CHILI, ALCOHOL,
-- WEAPON (oil, stone), HEALPOT and MANAPOT (instant restore, not Healthstones), BOMB (engineering
-- explosives), or nil for anything else (plain food and drink, bandages, poisons ...).
local function kindOf(id, e)
	local name = itemName(id)
	local _, _, _, _, _, classId, subId = getItemInfoInstant(id)
	if CHILI[id] then return "CHILI" end
	if ALCOHOL[id] then return "ALCOHOL" end
	local t = e.text
	if t:find("well fed", 1, true) then return "FOOD" end
	if t:find("poison", 1, true) then return nil end
	-- protection potions ("Absorbs 1950 to 3250 fire damage") are no spell damage elixirs
	if t:find("absorbs %d+ to %d+") then return nil end
	-- instant restores: "Restores 1050 to 1750 health." Food, drink and bandages work "over" seconds.
	if t:find("restores %d+ to %d+ health") and not t:find(" over ", 1, true) then return "HEALPOT" end
	if t:find("restores %d+ to %d+ mana") and not t:find(" over ", 1, true) then return "MANAPOT" end
	-- explosives: Trade Goods > Explosives, or a use that damages enemies in an area
	if (classId == 7 and subId == 2) or (not e.minutes and t:find("damage", 1, true) and (t:find("radius", 1, true)
		or t:find("enemies", 1, true))) then
		return "BOMB"
	end
	if (classId == 0 and subId == 6) or (t:find("weapon", 1, true) and (t:find("appl", 1, true) or t:find("sharp", 1, true)
		or t:find("blunt", 1, true) or t:find("weapon damage", 1, true) or t:find("melee weapon", 1, true))) then
		return "WEAPON"
	end
	if not next(e.stats) then return nil end
	if (classId == 0 and subId == 3) or name:find("Flask", 1, true) then return "FLASK" end
	if (classId == 0 and subId == 4) or name:find("^Scroll") then return "SCROLL" end
	if e.minutes and e.minutes >= 10 then return "ELIXIR" end
	return nil
end

-- What the bar (ConsBar.lua) shares with the watcher.
ns.Cons = { effectOf = effectOf, kindOf = kindOf, usable = usable, itemName = itemName, itemIcon = itemIcon,
	itemCount = itemCount, FED_NAMES = FED_NAMES, BLUNT = BLUNT, want = function() return ROLE_STATS[role()] end }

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
				local e = readable(spell) and effectOf(spell)
				local kind = e and kindOf(id, e)
				if kind and usable(id, bag, slot) then
					local level = select(4, getItemInfo(id))
					bagItems[id] = { id = id, spell = spell, kind = kind, effect = e, level = tonumber(level) or 0 }
					ownSpells[spell] = bagItems[id]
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
			if not kind then
				if a.name:find("Flask", 1, true) then kind = "FLASK"
				elseif FED_NAMES[a.name] or (a.duration >= 840 and a.duration <= 905) then kind = "FOOD" end
			end
			if kind == "FLASK" or kind == "FOOD" or kind == "CHILI" or kind == "ALCOHOL" then
				have[kind] = true
			else
				-- elixirs, scrolls and class buffs: one effect per stat
				local e = effectOf(a.spellId)
				if e then for k in pairs(e.stats) do cover[k] = true end end
			end
		end
	end
	return true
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
		if readable(t) and (t:find("%(%d+ min%)") or t:find("%(%d+ sec%)") or t:find("%(%d+ hour")) then n = n + 1 end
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
	if not readBuffs((db.rebuffMinutes or 2) * 60) then return result end
	local want = ROLE_STATS[role()]
	local list = {}
	for _, it in pairs(bagItems) do
		if not (ns.consHidden and ns.consHidden[it.id]) then list[#list + 1] = it end
	end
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
	local enchants = readable(weapon) and weaponEnchants()
	if on("WEAPON") and enchants and enchants < (IMBUE_CLASS[CLASS] and 2 or 1) then
		local _, _, _, _, _, _, wsub = getItemInfoInstant(weapon)
		for _, it in ipairs(list) do
			local t = it.effect.text
			local fits = not ((t:find("blunt", 1, true) and not BLUNT[wsub]) or (t:find("sharp", 1, true) and BLUNT[wsub]))
			if it.kind == "WEAPON" and fits and useful(it) then
				add({ id = it.id, kind = "WEAPON", missing = it.effect.stats })
				break
			end
		end
	end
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

---------------------------------------------------------------- the row of buttons
local KIND_TEXT = { FLASK = "Flask", ELIXIR = "Elixir", SCROLL = "Scroll", FOOD = "Food", CHILI = "Dragonbreath Chili",
	ALCOHOL = "Drink", WEAPON = "Weapon oil or stone", HEALPOT = "Healing potion", MANAPOT = "Mana potion",
	BOMB = "Explosive" }
local STAT_TEXT = { AGI = "Agility", STR = "Strength", STA = "Stamina", INT = "Intellect", SPI = "Spirit", AP = "attack power",
	ARMOR = "armour", DEF = "defence", MP5 = "mana per 5 sec", HP5 = "health per 5 sec", HP = "health", HIT = "hit",
	WDMG = "weapon damage", CRIT = "crit", SPELLCRIT = "spell crit", HEAL = "healing", SP = "spell damage",
	SP_ARCANE = "arcane damage", SP_FIRE = "fire damage", SP_FROST = "frost damage", SP_SHADOW = "shadow damage",
	SP_NATURE = "nature damage", SP_HOLY = "holy damage" }

local row = CreateFrame("Frame", "ProcFlareConsumables", UIParent)
row:SetSize(40, 40)
row:SetFrameStrata("HIGH") -- above the action bars (MEDIUM), as the bar and the rebuff icon
row:SetMovable(true)
row:SetClampedToScreen(true)
row:Hide()
row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
row.title:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 0, 4)
row.title:SetText("Consumables")

local buttons = {}
local readyUntil, previewUntil = 0, 0
local placeholder = false -- sample icons to drag: in Edit Mode (editing) or ProcFlare's move mode (moving)
local editing, moving = false, false
local redraw

local function onEnter(self)
	local r = self.entry
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(itemName(r.id))
	if r.reagent then
		GameTooltip:AddLine(format("%sOnly %d left (warning below %d).", r.kind and (KIND_TEXT[r.kind] .. ": ") or "",
			r.count, r.limit), 1, 0.4, 0.3, true)
	else
		local stats = {}
		for k in pairs(r.missing or {}) do stats[#stats + 1] = STAT_TEXT[k] or k end
		tsort(stats)
		GameTooltip:AddLine(KIND_TEXT[r.kind] .. (#stats > 0 and (": " .. table.concat(stats, ", ")) or ""), 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Left-click: use. Right-click: hide it until you leave the instance.", 0.55, 0.59, 0.65, true)
	end
	GameTooltip:Show()
end

local function makeButton(i)
	local b = CreateFrame("Button", "ProcFlareConsumable" .. i, row, "SecureActionButtonTemplate")
	b:SetSize(36, 36)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -1, 1)
	b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.border:SetColorTexture(0, 0, 0, 1)
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:SetScript("OnEnter", onEnter)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- right-click: hide this item until you leave the instance (the secure part only knows type1)
	b:SetScript("PostClick", function(self, button)
		if button == "RightButton" and self.entry and not self.entry.reagent then
			ns.consHidden = ns.consHidden or {}
			ns.consHidden[self.entry.id] = true
		end
		C_Timer.After(0.5, redraw)
	end)
	buttons[i] = b
	return b
end

local function applyLayout()
	if not db or InCombatLockdown() then return end
	local s = (db.consScale or 100) / 100
	row:SetScale(s)
	row:ClearAllPoints()
	local p = db.consPos
	if p and p[3] == 2 then
		row:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1] / s, p[2] / s)
	elseif p then
		row:SetPoint("CENTER", UIParent, "CENTER", p[1] / s, p[2] / s) -- saved before #27's move fix: the centre
	else
		row:SetPoint("CENTER", UIParent, "CENTER", 0, -240)
	end
end

-- consPos = { x, y, 2 }: the row's top left in UIParent units from its bottom left, so a row that gains
-- or loses buttons keeps its left edge where it was placed.
local function savePlace()
	local l, t = row:GetLeft(), row:GetTop()
	if l and t then
		local s = row:GetScale()
		db.consPos = { l * s, t * s, 2 }
	end
	applyLayout()
end

-- ProcFlare's move mode: a handle over the row to drag it (snaps like in Edit Mode, UI:Snap). Not
-- while Edit Mode shows its own mover.
local handle = CreateFrame("Frame", nil, row)
handle:SetPoint("TOPLEFT", -4, 18)
handle:SetPoint("BOTTOMRIGHT", 4, -4)
handle:SetFrameLevel(row:GetFrameLevel() + 30)
handle:EnableMouse(true)
handle:RegisterForDrag("LeftButton")
handle.bg = handle:CreateTexture(nil, "BACKGROUND")
handle.bg:SetAllPoints()
handle.bg:SetColorTexture(0.1, 0.4, 0.8, 0.35)
handle:Hide()
handle:SetScript("OnDragStart", function()
	if not InCombatLockdown() then row:StartMoving() end
end)
handle:SetScript("OnDragStop", function()
	row:StopMovingOrSizing()
	if InCombatLockdown() then return end
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.Snap then UI:Snap(row) end
	savePlace()
end)

local function setPlaceholder()
	placeholder = editing or moving
	handle:SetShown(moving and not editing)
end

local function skin(b)
	local T = ns.T
	if b.skinned or not (T and ns.UI) then return end
	b.skinned = true
	b.border:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
end

-- Shown: the watcher is on, out of combat, and in a dungeon or raid, after a ready check or in a preview.
local function active()
	if not db or not db.consumables or InCombatLockdown() then return false end
	local now = GetTime()
	if now < readyUntil or now < previewUntil then return true end
	local _, itype = IsInInstance()
	return itype == "party" or itype == "raid"
end

local function show(list, sample)
	local n = min(#list, MAX_BUTTONS)
	for i = 1, MAX_BUTTONS do
		local b = buttons[i] or (i <= n and makeButton(i))
		if b then
			local r = list[i]
			if r and i <= n then
				skin(b)
				b.entry = not sample and r or nil
				b.icon:SetTexture(r.icon or itemIcon(r.id))
				b.icon:SetDesaturated(sample and true or false)
				if r.reagent then
					b.count:SetText("|cffff4040" .. r.count .. "|r")
					b:SetAttribute("type1", nil)
				elseif sample then
					b.count:SetText("")
					b:SetAttribute("type1", nil)
				else
					local c = itemCount(r.id)
					b.count:SetText(readable(c) and c > 1 and tostring(c) or "")
					if r.kind == "WEAPON" then
						b:SetAttribute("type1", "macro")
						b:SetAttribute("macrotext1", "/use item:" .. r.id .. "\n/use 16")
					else
						b:SetAttribute("type1", "item")
						b:SetAttribute("item1", "item:" .. r.id)
					end
				end
				b:ClearAllPoints()
				b:SetPoint("LEFT", row, "LEFT", (i - 1) * 40, 0)
				b:Show()
			else
				b.entry = nil
				b:SetAttribute("type1", nil)
				b:Hide()
			end
		end
	end
	row:SetWidth(max(1, n) * 40 - 4)
	row.title:SetText(sample and "Consumables: drag to move" or "Consumables")
	row:SetShown(n > 0)
end

local SAMPLES = { { id = 13510 }, { id = 13452 }, { id = 13928 } } -- Flask of the Titans, Elixir of the Mongoose, Grilled Squid
redraw = function()
	if not db or InCombatLockdown() then return end
	if placeholder then
		show(SAMPLES, true)
		return
	end
	if not active() then
		show({}, false)
		return
	end
	local list = evaluate()
	show(list, false)
	if #list == 0 and GetTime() < previewUntil then
		row:SetWidth(160)
		row.title:SetText("Consumables: nothing missing")
		row:Show()
	end
	-- spell texts that were not loaded yet: once more in a moment
	if waiting then C_Timer.After(1, redraw) end
end

---------------------------------------------------------------- updates
local queued = false
local function queue()
	if queued then return end
	queued = true
	C_Timer.After(0.5, function()
		queued = false
		redraw()
	end)
end

-- One chat line per instance when reagents, potions or explosives run low (5a).
local warnedFor
local function warnReagents()
	local _, itype = IsInInstance()
	if not (db and db.consumables) or not (itype == "party" or itype == "raid") then return end
	local name, _, _, _, _, _, _, instanceId = GetInstanceInfo()
	local key = tostring(instanceId) .. tostring(name)
	if warnedFor == key then return end
	warnedFor = key
	local low = {}
	for _, r in ipairs(evaluate()) do
		if r.reagent then low[#low + 1] = format("%s %d", itemName(r.id), r.count) end
	end
	if #low > 0 then print((PREFIX or "ProcFlare: ") .. "running low: " .. table.concat(low, ", ")) end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_DISABLED" then
		-- fires right before the lock: the secure buttons can still be hidden
		if not InCombatLockdown() then row:Hide() end
		return
	elseif event == "UNIT_AURA" and unit ~= "player" then
		return
	elseif event == "READY_CHECK" then
		readyUntil = GetTime() + READY_CHECK_TIME
		C_Timer.After(READY_CHECK_TIME + 0.5, queue)
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		local _, itype = IsInInstance()
		if not (itype == "party" or itype == "raid") then
			-- out of the instance: hidden items come back, the next instance warns again
			ns.consHidden, warnedFor = nil, nil
		else
			C_Timer.After(5, warnReagents)
		end
	end
	queue()
end)

-- Your consumables that are about to run out: looked at every 15 seconds while the row can show.
local ticker

function ns.ConsInit(saved, prefix)
	db, PREFIX = saved, prefix
	-- this character's profile first (ConsProfiles.lua), then defaults for what it does not hold
	if ns.ConsProfilesInit then ns.ConsProfilesInit(db, prefix) end
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	applyLayout()
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"UNIT_AURA", "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED", "READY_CHECK", "SPELLS_CHANGED",
		"GROUP_ROSTER_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_ROLES_ASSIGNED", "SPELL_DATA_LOAD_RESULT" }) do
		pcall(events.RegisterEvent, events, e)
	end
	if not ticker then
		ticker = C_Timer.NewTicker(15, function() if active() then queue() end end)
	end
	-- the game's Edit Mode: sample icons to drag, also outside an instance
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.EditMode then
		UI:EditMode(row, { addon = "ProcFlare", label = "ProcFlare consumables", theme = ns.T, pad = { 4, 18, 4, 4 },
			onEnter = function()
				if not db.consumables then return false end
				editing = true
				setPlaceholder()
				redraw()
			end,
			onExit = function()
				editing = false
				setPlaceholder()
				redraw()
			end,
			onMoved = savePlace,
			sliders = { { "Size", 50, 200, 10, function() return db.consScale end,
				function(v)
					db.consScale = v
					applyLayout()
					if ns.win then ns.win:Refresh() end
				end, function(v) return v .. " %" end, "Size of the consumables row in percent." } } })
	end
	if ns.ConsBarInit then ns.ConsBarInit(db, PREFIX) end
end

-- ProcFlare's move mode on or off (setMoving): sample icons and a handle to drag, while the watcher is
-- on. Out of combat only (secure buttons); the end of combat redraws.
function ns.ConsMove(on)
	moving = (on and db and db.consumables) and true or false
	setPlaceholder()
	queue()
end

-- Shows the row for 30 seconds outside an instance too.
-- After a profile switch or import: place and contents again.
-- Defaults for what a loaded profile does not hold.
function ns.ConsDefaults()
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
end

function ns.ConsRefresh()
	applyLayout()
	queue()
end

function ns.ConsPreview()
	previewUntil = GetTime() + PREVIEW_TIME
	redraw()
	C_Timer.After(PREVIEW_TIME + 0.5, redraw)
end

-- /pfl cons: what the watcher reads, to check it against the game.
function ns.ConsDebug()
	local p = PREFIX or "ProcFlare: "
	local _, itype = IsInInstance()
	print(p .. format("consumables=%s active=%s instance=%s role=%s", tostring(db.consumables), tostring(active()),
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
		print(p .. format("  show: %s (%d) %s", itemName(r.id), r.id, r.reagent and ("reagent " .. r.count) or r.kind))
	end
	for _, r in ipairs(REAGENTS[CLASS] or {}) do
		print(p .. format("  reagent: %s (%d) count=%d", itemName(r.item), r.item, itemCount(r.item)))
	end	if ns.ConsBarDebug then ns.ConsBarDebug() end
end

-- Settings: a section of ProcFlare's window.
function ns.ConsOptions(win, L, R)
	local sec = win:Section("consumables", "Consumables (instances)", 176, "list")
	local function set(key) return function(v) db[key] = v; applyLayout(); queue() end end
	sec:Check(L, -8, "Consumables watcher", "In a dungeon or raid, and for two minutes after a ready check: a row of "
		.. "buttons for the flask, elixirs, food, drink and weapon oil or stone your role is missing and that are in your "
		.. "bags. Click one to use it. Hidden in combat. Items your character cannot use are left out.", function() return db.consumables end, set("consumables"))
	sec:Dropdown(R, -6, "Role", 200, { { "auto", "Automatic (group role, talents)" }, { "TANK", "Tank" }, { "HEALER", "Healer" },
		{ "MELEE", "Damage: melee and ranged" }, { "CASTER", "Damage: caster" } }, function() return db.consRole end,
		set("consRole"), "Which stats count. Automatic: the role set in your group, else your talents.")
	sec:Slider(L, -44, "Reagents low below", 1, 40, 1, function() return db.consReagentMin end, set("consReagentMin"),
		"Your class's reagents (e.g. Symbol of Kings, Sacred Candle, Arcane Powder) show at the end of the row in red "
		.. "below this count; Soul Shards below half of it. One chat line when you enter an instance.", 170)
	sec:Slider(L, -88, "Potions, explosives low below", 0, 20, 1, function() return db.consCombatMin end,
		set("consCombatMin"), "Healing and mana potions and engineering explosives in your bags show at the end of the "
		.. "row in red below this count (the best one, with the count of all of its kind). 0: never.", 170)
	sec:Slider(R, -52, "Row size", 50, 200, 10, function() return db.consScale end, set("consScale"),
		"Size of the consumables row in percent.", 170, function(v) return v .. " %" end)
	local prev = sec:Button("Preview", 110, ns.ConsPreview, "Shows the row for 30 seconds, also outside an instance.", "play")
	prev:SetPoint("TOPLEFT", L, -138)
	local back = sec:Button("Show hidden items", 150, function()
		ns.consHidden = nil
		queue()
	end, "Items you right-clicked away show again.")
	back:SetPoint("TOPLEFT", L + 124, -138)
	sec:Text(R + 40, -136, "Place it: Esc > Edit Mode.", 190)
	-- what it looks for: two columns of switches
	local rows = math.ceil(#WATCH_KINDS / 2)
	local kinds = win:Section("conskinds", "Consumables watcher: what it looks for", rows * 28 + 12, "search")
	for i, k in ipairs(WATCH_KINDS) do
		local key = "consKind" .. k[1]
		kinds:Check(i <= rows and L or R, -8 - ((i - 1) % rows) * 28, k[2], nil, function() return db[key] end, set(key))
	end
	if ns.ConsBarOptions then ns.ConsBarOptions(win, L, R) end
	if ns.ConsProfileOptions then ns.ConsProfileOptions(win, L, R) end
end
