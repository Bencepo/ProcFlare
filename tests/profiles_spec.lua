-- Consumables profiles per character (ConsProfiles.lua), outside the game: lua5.1 tests/profiles_spec.lua
-- (or busted). A login is ConsProfilesInit with that character's name; a logout fires PLAYER_LOGOUT.
-- luacheck: ignore 111 112 113 121 122
local player, combat = "Alpha", false
local logout
UnitName = function() return player end
GetRealmName = function() return "Realm" end
InCombatLockdown = function() return combat end
print = function() end
CreateFrame = function()
	local f = {}
	function f:RegisterEvent() end
	function f:SetScript(_, fn) logout = fn end
	return f
end

local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

local function newSession()
	local ns = { consKeys = { consBar = true, consBarKindFOOD = true, consBarPos = true } }
	assert(loadfile("Locales.lua"))("ProcFlare", ns)
	assert(loadfile("ConsProfiles.lua"))("ProcFlare", ns)
	return ns
end
local function login(db, name)
	player = name
	local ns = newSession()
	ns.ConsProfilesInit(db, "ProcFlare: ")
	return ns
end
local function logoutNow() logout() end

-- an account from before: everyone on "Default", Beta deliberately on "Raid"
local db = { consBar = true, consBarKindFOOD = true, consBarPos = { 10, 20, 2 },
	consProfiles = { Raid = { consBar = false, consBarKindFOOD = false } },
	consProfileOf = { ["Beta-Realm"] = "Raid", ["Gamma-Realm"] = "Raid" } }

-- first login copy: Alpha gets "Alpha-Realm", a copy of what it saw ("Default")
login(db, "Alpha")
eq(db.consProfileOf["Alpha-Realm"], "Alpha-Realm", "own profile mapped")
assert(db.consProfiles["Alpha-Realm"], "own profile made")
eq(db.consProfiles["Alpha-Realm"].consBarKindFOOD, true, "copy of Default")
eq(db.consBarKindFOOD, true, "live settings unchanged")
eq(db.consProfiles["Alpha-Realm"].consBarPos ~= db.consProfiles.Default.consBarPos, true, "tables copied, not shared")

-- a change on Alpha, saved at logout
db.consBarKindFOOD = false
logoutNow()
eq(db.consProfiles["Alpha-Realm"].consBarKindFOOD, false, "saved into Alpha's own profile")
eq(db.consProfiles.Default.consBarKindFOOD, true, "Default untouched")

-- Delta (new, no mapping) logs in: its own copy of Default, Alpha's change not visible
login(db, "Delta")
eq(db.consProfileOf["Delta-Realm"], "Delta-Realm", "second character's own profile")
eq(db.consBarKindFOOD, true, "Alpha's change not visible on Delta")
db.consBar = false
logoutNow()
login(db, "Alpha")
eq(db.consBarKindFOOD, false, "Alpha keeps its change")
eq(db.consBar, true, "Delta's change not visible on Alpha")
logoutNow()

-- a deliberately shared profile stays shared
login(db, "Beta")
eq(db.consProfileOf["Beta-Realm"], "Raid", "Beta stays on Raid")
eq(db.consProfiles["Beta-Realm"], nil, "no own profile for Beta")
eq(db.consBar, false, "Raid loaded")
db.consBarKindFOOD = true
logoutNow()
login(db, "Gamma")
eq(db.consProfileOf["Gamma-Realm"], "Raid", "Gamma stays on Raid")
eq(db.consBarKindFOOD, true, "Beta's change seen by Gamma (shared)")
logoutNow()

-- once made, a character put on Default on purpose stays there
local ns = login(db, "Delta")
assert(ns.ConsProfileSwitch("Default"), "switch to Default")
eq(db.consProfileOf["Delta-Realm"], "Default", "Delta on Default")
logoutNow()
login(db, "Delta")
eq(db.consProfileOf["Delta-Realm"], "Default", "Delta still on Default after a relog")
-- and back to its own one
ns = login(db, "Delta")
assert(ns.ConsProfileOwn(), "use own")
eq(db.consProfileOf["Delta-Realm"], "Delta-Realm", "back on its own profile")
eq(db.consBar, false, "its own settings loaded")
logoutNow()

-- the new-character offer: another character's own profile is copied, not shared
ns = login(db, "Epsilon")
assert(ns.ConsProfileAdopt("Alpha-Realm", "Alpha-Realm"), "adopt")
eq(db.consProfileOf["Epsilon-Realm"], "Epsilon-Realm", "still its own profile")
eq(db.consBarKindFOOD, false, "Alpha's settings loaded")
db.consBar = false
logoutNow()
eq(db.consProfiles["Alpha-Realm"].consBar, true, "Alpha's profile untouched by Epsilon")
-- a shared named profile is used as it is
ns = login(db, "Zeta")
assert(ns.ConsProfileAdopt("Raid", "Beta-Realm"), "adopt shared")
eq(db.consProfileOf["Zeta-Realm"], "Raid", "Zeta on Raid")

-- no switch in combat
combat = true
eq(ns.ConsProfileSwitch("Default"), false, "no switch in combat")
combat = false

print = _G.io and function(...) io.write(table.concat({ ... }, " "), "\n") end or print
print("profiles_spec: ok")
