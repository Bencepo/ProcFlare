-- ProcFlare: what a consumable is
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Pure logic only (no frames, no game calls): Consumables.lua and ConsBar.lua give it the use spell's
-- description and the item's class and subclass (C_Item.GetItemInfoInstant), so tests/kind_spec.lua
-- runs it outside the game.
--
-- Ben (Dec 25, 2026): Really Sticky Glue and Basic Campfire Kit came up as "Other potion". The bar took
-- every consumable with a use spell that matched nothing else as a potion. Now an item is judged by
-- what it is and what it does:
--   * Potions and Elixirs (their own subclasses) are potions, unless the use works on someone or
--     something else.
--   * Consumables of the generic and "Other" subclasses only with a buff on yourself: a stat, an absorb
--     or a regeneration in the use spell's text.
--   * Never: uses on a target, an enemy or the ground, uses that build or place an object (campfire),
--     trade goods and engineering items (other item classes), food, bandages and the like.
-- No item ids: the class, the subclass and the description decide.

local _, ns = ...
local K = {}
ns.ConsKind = K

-- Item classes and the consumable subclasses as WoW Forever gives them (Classic numbering).
K.CONSUMABLE, K.TRADE_GOODS, K.QUEST = 0, 7, 12
K.SUB = { GENERIC = 0, POTION = 1, ELIXIR = 2, FLASK = 3, SCROLL = 4, FOOD = 5, ENHANCE = 6, BANDAGE = 7, OTHER = 8 }
local SUB = K.SUB

-- Words in a description and the stat they stand for; the first match of a word wins.
local STAT_WORDS = {
	{ "agility", "AGI" }, { "strength", "STR" }, { "stamina", "STA" }, { "intellect", "INT" },
	{ "spirit", "SPI" }, { "attack power", "AP" }, { "armor", "ARMOR" }, { "defense", "DEF" },
	{ "mana every 5", "MP5" }, { "mana per 5", "MP5" }, { "mana regeneration", "MP5" },
	{ "health every 5", "HP5" }, { "health per 5", "HP5" }, { "maximum health", "HP" },
	{ "chance to hit", "HIT" }, { "hit chance", "HIT" }, { "weapon damage", "WDMG" },
}

-- What a spell does, from its description: { stats = { KEY = true }, minutes = n, text = lower case }.
function K.Parse(desc)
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
	-- "for 1 hour", "for the next 30 sec" (Free Action Potion), "Lasts 1 hour" (protection potions)
	local minutes
	local n, unit = d:match("for (%d+) (%a+)")
	if not n then n, unit = d:match("for the next (%d+) (%a+)") end
	if not n then n, unit = d:match("lasts (%d+) (%a+)") end
	n = tonumber(n)
	if n and unit then
		if unit:find("^hr") or unit:find("^hour") then minutes = n * 60
		elseif unit:find("^min") then minutes = n
		elseif unit:find("^sec") then minutes = n / 60 end
	end
	return { stats = stats, minutes = minutes, text = d }
end

-- Uses that work on someone or something else: a target or an enemy (Really Sticky Glue: "Renders a
-- target unable to move"), thrown, or an object built or placed in the world (Basic Campfire Kit:
-- "Builds a basic campfire ...").
local NOT_SELF = { "target", "an enemy", "throw", "unable to move", "builds a", "places a", "creates a", "summons a",
	"campfire" }
function K.OnOthers(t)
	if type(t) ~= "string" then return false end
	for _, w in ipairs(NOT_SELF) do
		if t:find(w, 1, true) then return true end
	end
	return false
end

-- A buff on yourself: a stat, an absorb or a regeneration.
function K.SelfBuff(e)
	if next(e.stats) then return true end
	local t = e.text
	return t:find("absorbs", 1, true) ~= nil or t:find("regenerat", 1, true) ~= nil
end

-- An elixir by its subclass, with a stat the warnings can weigh (also when the text gives no duration).
function K.Elixir(e, classId, subId)
	return classId == K.CONSUMABLE and subId == SUB.ELIXIR and next(e.stats) ~= nil and not K.OnOthers(e.text)
end

-- The bar's "Other potion": a potion or elixir by its subclass, or a generic or "Other" consumable with
-- a buff on yourself; never a use on others or an object.
function K.Potion(e, classId, subId)
	if classId ~= K.CONSUMABLE or K.OnOthers(e.text) then return false end
	if e.text:find("poison", 1, true) then return false end
	if subId == SUB.POTION or subId == SUB.ELIXIR then return true end
	if subId == nil or subId == SUB.GENERIC or subId == SUB.OTHER then return K.SelfBuff(e) end
	return false
end

-- Food and drink extras that stack on top of a Well Fed food (Forever): Dragonbreath Chili and alcohol.
K.CHILI = { [12217] = true }
K.ALCOHOL = { [21151] = true, [18269] = true, [18284] = true } -- Rumsey Rum Black Label, Gordok Green Grog, Kreeg's Stout Beatdown

-- The warnings' kind of a consumable: FLASK, ELIXIR (also Juju, long potions), SCROLL, FOOD, CHILI,
-- ALCOHOL, WEAPON (oil, stone), HEALPOT and MANAPOT (instant restore, not Healthstones), BOMB
-- (engineering explosives), or nil for anything else (plain food and drink, bandages, poisons ...).
function K.Watch(id, e, classId, subId, name)
	if K.CHILI[id] then return "CHILI" end
	if K.ALCOHOL[id] then return "ALCOHOL" end
	local t = e.text
	if t:find("well fed", 1, true) then return "FOOD" end
	if t:find("poison", 1, true) then return nil end
	-- protection potions ("Absorbs 1950 to 3250 fire damage") are no spell damage elixirs
	if t:find("absorbs %d+ to %d+") then return nil end
	-- instant restores: "Restores 1050 to 1750 health." Food, drink and bandages work "over" seconds.
	if t:find("restores %d+ to %d+ health") and not t:find(" over ", 1, true) then return "HEALPOT" end
	if t:find("restores %d+ to %d+ mana") and not t:find(" over ", 1, true) then return "MANAPOT" end
	-- explosives: Trade Goods > Explosives, or a use that damages enemies in an area
	if (classId == K.TRADE_GOODS and subId == 2) or (not e.minutes and t:find("damage", 1, true) and (t:find("radius", 1, true)
		or t:find("enemies", 1, true))) then
		return "BOMB"
	end
	if (classId == K.CONSUMABLE and subId == SUB.ENHANCE) or (t:find("weapon", 1, true) and (t:find("appl", 1, true)
		or t:find("sharp", 1, true) or t:find("blunt", 1, true) or t:find("weapon damage", 1, true)
		or t:find("melee weapon", 1, true))) then
		return "WEAPON"
	end
	if not next(e.stats) then return nil end
	if (classId == K.CONSUMABLE and subId == SUB.FLASK) or name:find("Flask", 1, true) then return "FLASK" end
	if (classId == K.CONSUMABLE and subId == SUB.SCROLL) or name:find("^Scroll") then return "SCROLL" end
	if K.Elixir(e, classId, subId) then return "ELIXIR" end
	-- a long buff of another consumable (long potions); never trade goods or engineering items
	if e.minutes and e.minutes >= 10 and (classId == nil or classId == K.CONSUMABLE) and not K.OnOthers(t) then
		return "ELIXIR"
	end
	return nil
end

-- The warnings' kinds and the bar's: Well Fed food, Dragonbreath Chili and drinks such as rum are buff
-- food (Ben, 2a and the split of Food / Water / Buff food).
K.FROM_WATCHER = { FLASK = "FLASK", ELIXIR = "ELIXIR", SCROLL = "SCROLL", FOOD = "BUFFFOOD", CHILI = "BUFFFOOD",
	ALCOHOL = "BUFFFOOD", WEAPON = "WEAPON", HEALPOT = "HEALING", MANAPOT = "MANA", BOMB = "EXPLOSIVE" }

-- The kind of an item on the bar, from its use spell's description (lower case), item class and name.
function K.Bar(id, e, classId, subId, name)
	local t = e.text
	if t:find("returns you to", 1, true) then return "HEARTH" end
	if t:find("restores %d+ life") or name:find("Healthstone", 1, true) then return "HEALTHSTONE" end
	if t:find("at the cost of", 1, true) and t:find("mana", 1, true) then return "RUNE" end
	if t:find("absorbs %d+ to %d+") then return "PROTECTION" end
	if name:find("^Juju") then return "JUJU" end
	if (classId == K.CONSUMABLE and subId == SUB.BANDAGE) or t:find("heals %d+ damage over") then return "BANDAGE" end
	-- conjured food goes with Food, conjured water with Water (Ben, Dec 2026): no kind of its own
	local w = K.FROM_WATCHER[K.Watch(id, e, classId, subId, name) or ""]
	if w then return w end
	if t:find("restores %d+ health over") or t:find("restores %d+ health and %d+ mana over") then return "FOOD" end
	if t:find("restores %d+ mana over") then return "DRINK" end
	if classId == K.QUEST then return "QUEST" end
	-- an elixir without a stat the warnings know (Water Breathing) still goes on the Elixir button
	if classId == K.CONSUMABLE and subId == SUB.ELIXIR and not K.OnOthers(t) then return "ELIXIR" end
	if K.Potion(e, classId, subId) then return "POTION" end
	return nil
end
