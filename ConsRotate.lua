-- ProcFlare: potion rotation for the consumables bar
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Ben (Dec 24, 2026): there are so many buff potions that the bar rotates through them. A kind with the
-- rotation on (Other potion, Protection potion, Elixir by default; Juju and Scroll can be switched on)
-- shows the strongest item in the bags that is not up yet, then the next one. An item whose buff is up,
-- or whose effect a stronger or equal buff of the same group already covers, is skipped. With everything
-- up the button shows the buff that runs out first, dimmed, with its time left.
--
-- Pure logic only (no frames, no game calls): ConsBar.lua feeds it the items, the buffs and the
-- cooldowns, so tests/rotation_spec.lua runs it outside the game.
--
-- Strength comes from the use spell's description (ns.Cons.effectOf's text): the absorb amount of a
-- protection potion ("absorbs 1950 to 3250 fire damage": 3250), else the stat amount ("increases agility
-- by 25": 25), else 0. Ties: duration, then item level, then item id.
-- On other clients than English: the largest number (e.amount) and the school by item id.
-- Groups: protection potions by school ("ABS:fire"); stat potions by their stats ("STAT:AGI+CRIT"; a buff
-- whose stats include all of the item's stats covers it too, so Elixir of the Mongoose covers Elixir of
-- Agility); the rest by buff family, the spell name without its rank word ("FAM:free action").

local _, ns = ...
local R = {}
ns.ConsRot = R

-- the kinds that can rotate, in the settings' order, and whether the rotation is on by default
R.KINDS = { { "POTION", true }, { "PROTECTION", true }, { "ELIXIR", true }, { "JUJU", false }, { "SCROLL", false } }
R.CAN = {}
for _, k in ipairs(R.KINDS) do R.CAN[k[1]] = true end
R.GCD = 1.5 -- a cooldown up to this long is the global cooldown: ready

local SCHOOL = { fire = true, frost = true, nature = true, shadow = true, arcane = true, holy = true }
-- rank and type words dropped from a spell name for its buff family
local DROP = { "^greater ", "^major ", "^lesser ", "^superior ", "^minor ", "^mighty ", "^strong ", "^elixir of the ",
	"^elixir of ", "^potion of ", "^flask of the ", "^flask of ", " potion$", " elixir$" }

-- The strength of an effect (see the top of the file).
function R.Strength(e)
	if type(e) ~= "table" or type(e.text) ~= "string" then return 0 end
	-- other languages: the largest number of the text (ConsKind.lua, K.Read)
	if e.foreign then return e.amount or 0 end
	local t = e.text
	local _, b = t:match("absorbs (%d+) to (%d+)")
	if b then return tonumber(b) or 0 end
	local n = t:match("absorbs (%d+)") or t:match("by (%d+)") or t:match("gain (%d+)")
		or t:match("increases? [%a%s]-(%d+)")
	return tonumber(n) or 0
end

-- The buff family of a spell name: "Greater Fire Protection" -> "fire protection".
function R.Stem(name)
	local s = type(name) == "string" and name:lower() or ""
	local again = true
	while again do
		again = false
		for _, p in ipairs(DROP) do
			local n = s:gsub(p, "")
			if n ~= s then s, again = n, true end
		end
	end
	return s
end

-- The group of an effect: protection school, stats, or buff family (name: the use spell's name).
function R.Group(e, name)
	local t = type(e) == "table" and type(e.text) == "string" and e.text or ""
	local school = t:match("absorbs %d+ to %d+ (%a+) damage") or t:match("absorbs %d+ (%a+) damage")
	school = school or (type(e) == "table" and e.school) or nil
	if school then return "ABS:" .. (SCHOOL[school] and school or "all"), nil end
	local keys = {}
	for k in pairs(type(e) == "table" and e.stats or {}) do keys[#keys + 1] = k end
	if #keys > 0 then
		table.sort(keys)
		return "STAT:" .. table.concat(keys, "+"), true
	end
	return "FAM:" .. R.Stem(name), nil
end

-- Fills an item's (or a buff's) rotation fields: s (strength), g (group), st (true: a stat group).
function R.Prepare(it, name)
	it.s = R.Strength(it.effect)
	it.g, it.st = R.Group(it.effect, name)
	return it
end

-- The rotation order: the stats your role wants first (want: { KEY = true }), then strength, duration,
-- item level, id.
function R.Sort(list, want)
	want = want or {}
	local function wanted(it)
		for k in pairs(it.effect and it.effect.stats or {}) do if want[k] then return true end end
		return false
	end
	table.sort(list, function(a, b)
		local ua, ub = wanted(a), wanted(b)
		if ua ~= ub then return ua end
		if (a.s or 0) ~= (b.s or 0) then return (a.s or 0) > (b.s or 0) end
		local ma, mb = a.effect and a.effect.minutes or 0, b.effect and b.effect.minutes or 0
		if ma ~= mb then return ma > mb end
		if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
		return a.id < b.id
	end)
	return list
end

-- Does buff a (prepared: s, g, st, stats in a.effect) cover item c?
local function covers(a, c)
	if (a.s or 0) < (c.s or 0) then return false end
	if a.g == c.g then return true end
	if not (a.st and c.st) then return false end
	local as = a.effect and a.effect.stats or {}
	for k in pairs(c.effect and c.effect.stats or {}) do
		if not as[k] then return false end
	end
	return true
end

-- The state of one item: "active" (its own buff is up), "covered" (a stronger or equal buff of its group
-- is up) or nil, with the expiration of that buff.
-- o.activeOf(it) -> expiration of the item's own buff or nil; o.buffs: the buffs up, prepared, with exp.
function R.State(it, o)
	local exp = o.activeOf(it)
	if exp then return "active", exp end
	for _, a in ipairs(o.buffs or {}) do
		if covers(a, it) then return "covered", a.exp end
	end
	return nil
end

-- The item the button shows: the first that is neither up nor covered and off cooldown; else the first
-- that is neither up nor covered (its cooldown shows on the button); else, with everything up, the one
-- whose buff runs out first (done = true, exp). o.cdLeft(it) -> seconds of cooldown left.
-- Returns the item, done, exp; and fills o.states[it.id] = "active" / "covered" for the picker.
function R.Choose(list, o)
	local free, ready, first, firstExp
	o.states = o.states or {}
	for _, it in ipairs(list) do
		local state, exp = R.State(it, o)
		o.states[it.id] = state
		if not state then
			free = free or it
			if not ready and (o.cdLeft(it) or 0) <= R.GCD then ready = it end
		elseif exp and (not firstExp or exp < firstExp) then
			first, firstExp = it, exp
		end
	end
	if ready or free then return ready or free, false end
	if first then return first, true, firstExp end
	return list[1], true, nil
end
