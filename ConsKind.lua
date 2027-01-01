-- ProcFlare: what a consumable is
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Pure logic only (no frames, no game calls): Consumables.lua and ConsBar.lua give it the use spell's
-- description, the item's class and subclass (C_Item.GetItemInfoInstant), what the use spell's name says
-- (K.REF) and, on other clients than English, the game's own words (K.Read), so tests/kind_spec.lua and
-- tests/locale_spec.lua run it outside the game.
--
-- What an item is does not depend on the client's language (Ben: identify by item and spell id). Order:
-- the item in the hand list below or in ConsData.lua, the use spell's name against the client's name of a
-- known spell, item class and subclass; the English description rules come last and only match English.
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

---------------------------------------------------------------- what is known by id
-- ConsData.lua (generated, tools/gendata.py): { items = { [itemID] = { kind, spell = use spell, buff } } }.
-- kind: FLASK, ELIXIR, SCROLL, FOOD (plain), BUFFFOOD (Well Fed, buff = the buff), DRINK, HEALPOT, MANAPOT,
-- BANDAGE, WEAPON. K.HAND below adds what the tables do not give (jujus, healthstones, chili ...) and wins
-- where the two disagree.
K.HAND = {} -- item id -> kind (bar kinds, CHILI, ALCOHOL)
local function hand(kind, list)
	for _, id in ipairs(list) do K.HAND[id] = kind end
end
hand("FLASK", { 13506, 13510, 13511, 13512, 13513 })
hand("ELIXIR", { 2454, 2457, 2458, 3383, 3389, 3390, 3391, 3825, 5997, 6373, 8949, 8951, 9155, 9179, 9187, 9206,
	9224, 9264, 13445, 13447, 13452, 13453, 13454, 17708, 20007, 21546 })
hand("JUJU", { 12450, 12451, 12455, 12457, 12458, 12459, 12460 })
hand("SCROLL", { 954, 955, 1180, 1181, 1477, 1478, 1711, 1712, 2289, 2290, 3012, 3013, 4419, 4421, 4422, 4424, 4425,
	4426, 10305, 10306, 10307, 10308, 10309, 10310 })
hand("BUFFFOOD", { 13810, 13813, 13928, 13931, 18254, 20452, 21023 })
-- extras that stack on top of a Well Fed food (Forever)
hand("ALCOHOL", { 18269, 18284, 21151 }) -- Gordok Green Grog, Kreeg's Stout Beatdown, Rumsey Rum Black Label
hand("CHILI", { 12217 })                 -- Dragonbreath Chili
hand("WEAPON", { 2862, 2863, 2871, 3239, 3240, 3241, 7964, 7965, 12404, 12643, 18262, 20744, 20745, 20746, 20747,
	20748, 20749, 20750, 23122, 23123 })
hand("PROTECTION", { 6048, 6049, 6050, 6051, 6052, 13456, 13457, 13458, 13459, 13461 })
hand("HEALING", { 13446 })
hand("MANA", { 13444 })
hand("RUNE", { 12662, 20520 })
hand("HEALTHSTONE", { 5509, 5510, 5511, 5512, 9421, 19004, 19005, 19006, 19007, 19008, 19009, 19010, 19011, 19012,
	19013 })
hand("BANDAGE", { 14530 })
hand("EXPLOSIVE", { 10646 })
hand("HEARTH", { 6948 })

local merged, mergedFrom
function K.Items()
	local data = ns.ConsData and ns.ConsData.items
	if not merged or mergedFrom ~= data then
		merged, mergedFrom = {}, data
		for id, d in pairs(data or {}) do merged[id] = d end
		for id, kind in pairs(K.HAND) do
			local d = merged[id]
			merged[id] = { kind = kind, spell = d and d.spell, buff = d and d.buff }
		end
	end
	return merged
end
function K.Item(id)
	return id and K.Items()[id] or nil
end

-- Spells whose name (from the client, in its language) says what an item is: an item whose use spell has
-- the same name is of that kind. Ids: Wowhead Classic and Forever.
K.REF = { [433] = "FOOD", [430] = "DRINK", [439] = "HEALING", [437] = "MANA", [746] = "BANDAGE",
	[8690] = "HEARTH", [1248399] = "BUFFFOOD", [1249915] = "BUFFFOOD" } -- the last two: Nutritious Food, Drink
K.WELL_FED = 19705
-- the food buffs' spells: Well Fed, Nutritious Food, Nutritious Drink
K.FED_SPELLS = { 19705, 1248399, 1249915 }

-- A data kind as the warnings' kind.
local WATCH_OF = { FLASK = "FLASK", ELIXIR = "ELIXIR", JUJU = "ELIXIR", SCROLL = "SCROLL", BUFFFOOD = "FOOD",
	CHILI = "CHILI", ALCOHOL = "ALCOHOL", WEAPON = "WEAPON", HEALING = "HEALPOT", HEALPOT = "HEALPOT",
	MANA = "MANAPOT", MANAPOT = "MANAPOT", EXPLOSIVE = "BOMB", BOMB = "BOMB" }
K.WATCH_OF = WATCH_OF

-- Never a consumable of the bar: Really Sticky Glue, Basic Campfire Kit, rogue poisons (Rebuff.lua's ids).
K.NEVER = { [4941] = true, [279981] = true }
for _, id in ipairs({ 8928, 8927, 8926, 6950, 6949, 6947, 20844, 8985, 8984, 2893, 2892, 10922, 10921, 10920,
	10918, 9186, 6951, 5237, 3776, 3775 }) do
	K.NEVER[id] = true
end

-- What the game's words cannot say on other clients than English: stats without a global name (crit,
-- spell damage, healing, mana regeneration, health, weapon damage), the stone's weapon (edge) and the
-- protection potion's school. English clients read all of it from the description.
local function facts(list, t)
	for _, id in ipairs(list) do K.FACTS[id] = t end
end
K.FACTS = {}
facts({ 13452 }, { stats = { "AGI", "CRIT" } })                       -- Elixir of the Mongoose
facts({ 2458, 3825, 13510 }, { stats = { "HP" } })                    -- Fortitude elixirs, Flask of the Titans
facts({ 13512, 13454, 9155 }, { stats = { "SP" } })                   -- Supreme Power, arcane elixirs
facts({ 9264 }, { stats = { "SP_SHADOW" } })
facts({ 6373 }, { stats = { "SP_FIRE" } })
facts({ 21546 }, { stats = { "SP_HOLY" } })                           -- Holy Power on Forever (Greater Firepower in Classic)
facts({ 17708 }, { stats = { "SP_FROST" } })
facts({ 20007, 13931 }, { stats = { "MP5" } })                        -- Mageblood Potion, Nightfin Soup
facts({ 20744, 20746, 20750 }, { stats = { "SP" } })                  -- wizard oils
facts({ 20749 }, { stats = { "SP", "SPELLCRIT" } })
facts({ 20745, 20747 }, { stats = { "MP5" } })                        -- mana oils
facts({ 20748 }, { stats = { "MP5", "HEAL" } })
facts({ 2862, 2863, 2871, 7964, 12404 }, { stats = { "WDMG" }, edge = "sharp" })
facts({ 3239, 3240, 3241, 7965, 12643 }, { stats = { "WDMG" }, edge = "blunt" })
facts({ 18262 }, { stats = { "CRIT" }, edge = "sharp" })
facts({ 6049, 13457 }, { school = "fire" })
facts({ 6050, 13456 }, { school = "frost" })
facts({ 6052, 13458 }, { school = "nature" })
facts({ 6048, 13459 }, { school = "shadow" })
facts({ 6051 }, { school = "holy" })
facts({ 13461 }, { school = "arcane" })

-- What a spell does, from its description: { stats = { KEY = true }, minutes = n, text = lower case }.
-- English words.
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

---------------------------------------------------------------- other languages
-- Lua's lower() leaves everything but A-Z alone: Cyrillic capitals (UTF-8) by hand.
local LOW = { ["\208\129"] = "\209\145" } -- Ё
for b = 144, 159 do LOW["\208" .. string.char(b)] = "\208" .. string.char(b + 32) end
for b = 160, 175 do LOW["\208" .. string.char(b)] = "\209" .. string.char(b - 32) end
local function lower(s) return (s:lower():gsub("\208[\129-\175]", LOW)) end
K.Lower = lower

-- Russian bends its words ("Сила", but "увеличивает силу"): a name of the game is compared word by word
-- without its ending, and only at the start of a word ("усиливает" is no strength).
local ENDING = { "а", "я", "о", "е", "ь", "ы", "и", "й", "у", "ю" }
local CYR = "[\208\209][\128-\191]"
local function cyrWords(s)
	local out = {}
	for w in s:gmatch("[%w\208\209\128-\191]+") do out[#out + 1] = w end
	return out
end
local function stem(w)
	for _, v in ipairs(ENDING) do
		if #w > 6 and w:sub(-2) == v then return w:sub(1, -3) end
	end
	return w
end
local function cyrName(s)
	if not s:find(CYR) then return nil end
	local out = cyrWords(s)
	for i, w in ipairs(out) do out[i] = stem(w) end
	return out[1] and out or nil
end
-- Where the name starts in the text's words (an ending of at most two letters more), or nil.
local function cyrFind(text, name)
	for i = 1, #text - #name + 1 do
		local all = true
		for k, st in ipairs(name) do
			local w = text[i + k - 1]
			if not (w and w:sub(1, #st) == st and #w <= #st + 4) then all = false break end
		end
		if all then return i end
	end
end

local function escape(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

-- The unit words of the game's duration formats: "%d Min." -> "min.", "%d |4Stunde:Stunden;" -> both.
local function unitWords(formats)
	local out = {}
	for _, f in ipairs(formats) do
		local rest = type(f) == "string" and f:match("%%d%s*(.+)$")
		if rest then
			local a, b = rest:match("^|4([^:;]+):([^;]+);")
			for _, w in ipairs(a and { a, b } or { rest }) do out[#out + 1] = lower(w) end
		end
	end
	return out
end

-- The game's words, made once: o = { stats = { { global string, KEY } }, more = the same, only for Cyrillic, sec, min, hour = { format strings },
-- health, mana, fed = global strings or spell names }.
function K.Words(o)
	local g = { stats = {}, units = {} }
	for _, s in ipairs(o.stats or {}) do
		if type(s[1]) == "string" and s[1] ~= "" then
			local cyr = cyrName(lower(s[1]))
			if cyr then
				g.cyr = g.cyr or {}
				g.cyr[#g.cyr + 1] = { cyr, s[2] }
			else
				g.stats[#g.stats + 1] = { lower(s[1]), s[2] }
			end
		end
	end
	if g.cyr then
		for _, s in ipairs(o.more or {}) do
			local cyr = type(s[1]) == "string" and cyrName(lower(s[1]))
			if cyr then g.cyr[#g.cyr + 1] = { cyr, s[2] } end
		end
		-- the longest first: "сила атаки" is attack power, not strength
		table.sort(g.cyr, function(a, b) return #a[1] > #b[1] end)
	end
	for _, u in ipairs({ { o.sec, 1 / 60 }, { o.min, 1 }, { o.hour, 60 } }) do
		for _, w in ipairs(unitWords(u[1] or {})) do g.units[#g.units + 1] = { w, u[2] } end
	end
	g.health = type(o.health) == "string" and o.health or nil
	g.mana = type(o.mana) == "string" and o.mana or nil
	g.fed = type(o.fed) == "string" and lower(o.fed) or nil
	return g
end

-- A description in any language (g: K.Words): stats named with the game's own words, the longest duration,
-- the largest number that is neither a percentage nor a duration (amount), a range "n to m" of health or
-- mana (lo, hi, res), and whether it names Well Fed (fed).
function K.Read(desc, g)
	local d = lower(desc)
	local e = { stats = {}, text = d, foreign = true }
	local said = g.cyr and cyrWords(d)
	for _, w in ipairs(g.cyr or {}) do
		local at = cyrFind(said, w[1])
		while at do
			e.stats[w[2]] = true
			for i = at, at + #w[1] - 1 do said[i] = "" end
			at = cyrFind(said, w[1])
		end
	end
	for _, w in ipairs(g.stats) do
		if d:find(w[1], 1, true) then e.stats[w[2]] = true end
	end
	local rest = d
	for _, u in ipairs(g.units) do
		local pattern = "(%d+)%s*" .. escape(u[1])
		for n in rest:gmatch(pattern) do
			local m = tonumber(n) * u[2]
			if not e.minutes or m > e.minutes then e.minutes = m end
		end
		rest = rest:gsub(pattern, " ")
	end
	local numbers = {}
	for n, after in rest:gmatch("(%d+[%.,]?%d*)(%s*%%?)") do
		local v = tonumber((n:gsub("[%.,]$", ""):gsub(",", ".")))
		if v and not after:find("%", 1, true) then
			numbers[#numbers + 1] = v
			if not e.amount or v > e.amount then e.amount = v end
		end
	end
	if #numbers == 2 then
		for _, word in ipairs({ g.health or false, g.mana or false }) do
			local cyr = word and cyrName(lower(word))
			if word and (cyr and cyrFind(cyrWords(d), cyr) or d:find(lower(word), 1, true)) then e.lo, e.hi, e.res = numbers[1], numbers[2], word end
		end
	end
	e.fed = g.fed and d:find(g.fed, 1, true) ~= nil or nil
	return e
end

-- The effect of a use spell: English words (g nil) or the game's words; on other clients the hand list
-- adds what the words cannot say about this item.
function K.Effect(desc, g, id)
	if not g then return K.Parse(desc) end
	local e = K.Read(desc, g)
	local f = id and K.FACTS[id]
	if f then
		if f.stats then
			e.stats = {}
			for _, k in ipairs(f.stats) do e.stats[k] = true end
		end
		e.edge, e.school = f.edge, f.school
	end
	return e
end

-- Does the text say Well Fed?
function K.Fed(e)
	return e.fed == true or e.text:find("well fed", 1, true) ~= nil
end
-- A food that leaves a buff: says so, or (other languages, food only) names a stat.
function K.FoodBuff(e)
	return K.Fed(e) or (e.foreign == true and next(e.stats) ~= nil)
end

-- Does a stone fit the main hand (blunt: true for maces and staves)?
function K.Fits(e, blunt)
	local edge = e.edge or (e.text:find("blunt", 1, true) and "blunt") or (e.text:find("sharp", 1, true) and "sharp")
	if not edge then return true end
	return (edge == "blunt") == (blunt and true or false)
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

-- The warnings' kind of a consumable: FLASK, ELIXIR (also Juju, long potions), SCROLL, FOOD, CHILI,
-- ALCOHOL, WEAPON (oil, stone), HEALPOT and MANAPOT (instant restore, not Healthstones), BOMB
-- (engineering explosives), or nil for anything else (plain food and drink, bandages, poisons ...).
-- ref: the kind the use spell's name says (K.REF).
local NEEDS_STATS = { FLASK = true, ELIXIR = true, SCROLL = true }
function K.Watch(id, e, classId, subId, name, ref)
	if K.NEVER[id] then return nil end
	local data = K.Item(id)
	if data and data.kind then
		local w = WATCH_OF[data.kind]
		if w and NEEDS_STATS[w] and not next(e.stats) then return nil end
		return w
	end
	if ref == "HEALING" then return "HEALPOT" end
	if ref == "MANA" then return "MANAPOT" end
	if ref == "BUFFFOOD" then return "FOOD" end
	if ref == "FOOD" or ref == "DRINK" then return K.FoodBuff(e) and "FOOD" or nil end
	if ref then return nil end
	local t = e.text
	if (not e.foreign and K.Fed(e)) or (classId == K.CONSUMABLE and subId == SUB.FOOD and K.FoodBuff(e)) then return "FOOD" end
	if t:find("poison", 1, true) then return nil end
	-- protection potions ("Absorbs 1950 to 3250 fire damage") are no spell damage elixirs
	if e.school or t:find("absorbs %d+ to %d+") then return nil end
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
-- data kinds that are not bar kinds
local BAR_OF = { CHILI = "BUFFFOOD", ALCOHOL = "BUFFFOOD", HEALPOT = "HEALING", MANAPOT = "MANA", BOMB = "EXPLOSIVE" }

-- The kind of an item on the bar: by id, the use spell's name (ref), item class, then the description.
function K.Bar(id, e, classId, subId, name, ref)
	if K.NEVER[id] then return nil end
	local data = K.Item(id)
	if data and data.kind then return BAR_OF[data.kind] or data.kind end
	if ref == "FOOD" then return K.FoodBuff(e) and "BUFFFOOD" or "FOOD" end
	if ref then return ref end
	local t = e.text
	if t:find("returns you to", 1, true) then return "HEARTH" end
	if t:find("restores %d+ life") or name:find("Healthstone", 1, true) then return "HEALTHSTONE" end
	if t:find("at the cost of", 1, true) and t:find("mana", 1, true) then return "RUNE" end
	if e.school or t:find("absorbs %d+ to %d+") then return "PROTECTION" end
	if name:find("^Juju") then return "JUJU" end
	if (classId == K.CONSUMABLE and subId == SUB.BANDAGE) or t:find("heals %d+ damage over") then return "BANDAGE" end
	-- conjured food goes with Food, conjured water with Water (Ben, Dec 2026): no kind of its own
	local w = K.FROM_WATCHER[K.Watch(id, e, classId, subId, name) or ""]
	if w then return w end
	if t:find("restores %d+ health over") or t:find("restores %d+ health and %d+ mana over") then return "FOOD" end
	if t:find("restores %d+ mana over") then return "DRINK" end
	if classId == K.QUEST then return "QUEST" end
	-- other languages: the subclass says what a flask, scroll or food without a readable stat is
	if e.foreign and classId == K.CONSUMABLE then
		if subId == SUB.FLASK then return "FLASK" end
		if subId == SUB.SCROLL then return "SCROLL" end
		if subId == SUB.FOOD then return "FOOD" end
	end
	-- an elixir without a stat the warnings know (Water Breathing) still goes on the Elixir button
	if classId == K.CONSUMABLE and subId == SUB.ELIXIR and not K.OnOthers(t) then return "ELIXIR" end
	if K.Potion(e, classId, subId) then return "POTION" end
	return nil
end
