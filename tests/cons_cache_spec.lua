-- Consumables: tooltip cache and spell-data filter (Dec 25, SpikeSpotter), outside the game:
-- lua5.1 tests/cons_cache_spec.lua [Consumables.lua]
-- A small WoW mock: 30 consumables in the bags, a raid instance (the warnings run), and counters for the
-- bag tooltips read and the bar rebuilds asked for. Prints the counts, so another Consumables.lua (an older
-- one) can be measured with the same mock.
-- luacheck: ignore 111 112 113 211 212
local FILE = arg and arg[1] or "Consumables.lua"

local tipReads, queued, now = 0, 0, 0
local frames = {}
local bags = {}
local descs = {}
-- 30 consumables: elixirs, potions, food; a spell text for each
for i = 1, 30 do
	local id = 13000 + i
	bags[#bags + 1] = id
	descs[id + 100000] = (i % 3 == 0) and "Restores 1050 to 1750 health."
		or (i % 3 == 1) and ("Increases agility by " .. i .. " for 1 hour.")
		or "Restores 874.8 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 10 Agility for 10 min."
end

_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.GetTime = function() return now end
_G.UnitClass = function() return "Rogue", "ROGUE" end
_G.IsInInstance = function() return true, "raid" end
_G.InCombatLockdown = function() return false end
_G.GetWeaponEnchantInfo = function() return false end
_G.GetInventoryItemID = function() return nil end
_G.UnitLevel = function() return 60 end
_G.IsPlayerSpell = function() return false end
_G.IsSpellKnown = function() return false end
_G.CreateFrame = function()
	local f = { events = {} }
	function f:SetScript(_, fn) self.onEvent = fn end
	function f:RegisterEvent(e) self.events[e] = true end
	frames[#frames + 1] = f
	return f
end
local timerFns = {} -- callbacks of C_Timer.After, run only where a test asks for it
_G.C_Timer = { After = function(_, fn) timerFns[#timerFns + 1] = fn end, NewTicker = function() return {} end }
_G.C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and #bags or 0 end,
	GetContainerItemID = function(_, slot) return bags[slot] end,
}
_G.C_Item = {
	GetItemSpell = function(id) return "use", id + 100000 end,
	GetItemInfo = function(id) return "x", nil, 1, 50 end,
	GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 0, (id % 3 == 1) and 2 or ((id % 3 == 0) and 1 or 5) end,
	GetItemNameByID = function(id) return "Item " .. id end,
	GetItemCount = function() return 20 end,
	IsUsableItem = function() return true end,
}
_G.C_TooltipInfo = {
	GetBagItem = function() tipReads = tipReads + 1 return { lines = { { leftText = "x" }, { leftText = "Use: ..." } } } end,
	GetInventoryItem = function() return { lines = {} } end,
}
_G.C_Spell = {
	GetSpellDescription = function(id) return descs[id] or "" end,
	RequestLoadSpellData = function() end,
}

local ns = { issecret = function() return false end }
ns.AuraAt = function() return nil end
ns.ConsBarQueue = function() queued = queued + 1 end
assert(loadfile("Locales.lua"))("ProcFlare", ns)
assert(loadfile("ConsKind.lua"))("ProcFlare", ns)
assert(loadfile(FILE))("ProcFlare", ns)
local db = { consGlow = true }
ns.ConsBarInit = function() end
ns.ConsInit(db, "")
local events = frames[#frames]
local function fire(e, ...) events.onEvent(events, e, ...) end

-- 50 rebuilds of the bar ask for the missing items each time
tipReads = 0
for _ = 1, 50 do assert(ns.ConsMissing()) end
local reads50 = tipReads

-- 100 SPELL_DATA_LOAD_RESULT for other addons' spells
queued = 0
for i = 1, 100 do fire("SPELL_DATA_LOAD_RESULT", 900000 + i, true) end
local rebuilds100 = queued

print(("%s: %d bag tooltips for 50 evaluations of 30 items, %d rebuilds for 100 foreign SPELL_DATA_LOAD_RESULT")
	:format(FILE, reads50, rebuilds100))

if FILE == "Consumables.lua" then
	local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
	eq(reads50, 30, "each item's tooltip read once")
	eq(rebuilds100, 0, "foreign spell data asks for no rebuild")
	-- a spell text still loading: its SPELL_DATA_LOAD_RESULT rebuilds
	bags[#bags + 1] = 14999
	ns.ConsMissing()
	assert(ns.ConsWaitsFor(114999), "waits for the missing text")
	queued = 0
	fire("SPELL_DATA_LOAD_RESULT", 114999, true)
	eq(queued, 1, "own spell data rebuilds")
	descs[114999] = "Increases agility by 5 for 1 hour."
	ns.ConsMissing()
	assert(not ns.ConsWaitsFor(114999), "no longer waiting")
	-- a level up reads the tooltips again (requirements change)
	tipReads = 0
	fire("PLAYER_LEVEL_UP")
	ns.ConsMissing()
	eq(tipReads, 31, "tooltips again after a level up")
	-- a tooltip without its lines (item not loaded) is read again next time
	local get = C_TooltipInfo.GetBagItem
	C_TooltipInfo.GetBagItem = function() tipReads = tipReads + 1 return { lines = { { leftText = "x" } } } end
	ns.ConsUsableReset()
	tipReads = 0
	ns.ConsMissing()
	ns.ConsMissing()
	eq(tipReads, 62, "not kept without lines")
	C_TooltipInfo.GetBagItem = get
	-- a red requirement line keeps the item out, also from the cache
	C_TooltipInfo.GetBagItem = function() return { lines = { { leftText = "x" },
		{ leftText = "Requires Level 60", leftColor = { r = 1, g = 0.1, b = 0.1 } } } } end
	ns.ConsUsableReset()
	eq(ns.Cons.usable(13001, 0, 1), false, "red line")
	C_TooltipInfo.GetBagItem = get
	eq(ns.Cons.usable(13001, 0, 1), false, "red line kept")
	-- a spell that never gets a text: the timed retry gives up
	bags[#bags + 1] = 14998
	for _, fn in ipairs(timerFns) do fn() end -- the retry still queued from above
	local after, due = 0, {}
	C_Timer.After = function(_, fn) after = after + 1; due[#due + 1] = fn end
	for _ = 1, 5 do ns.ConsMissing() end
	eq(after, 1, "one retry at a time, also in a burst of rebuilds")
	for _ = 1, 50 do
		ns.ConsMissing()
		local list = due
		due = {}
		for _, fn in ipairs(list) do fn() end
	end
	eq(after, 10, "retries for a text that never comes")
	-- a newly awaited spell gets its own retries
	bags[#bags + 1] = 14997
	ns.ConsMissing()
	eq(after, 11, "a new spell starts the count again")
	print("cons_cache_spec: ok")
end
