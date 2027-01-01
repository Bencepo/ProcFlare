-- Proc alerts (ProcFlare.lua) with buff details hidden, outside the game: lua5.1 tests/procs_spec.lua
-- A watched proc (Crusader's Holy Strength, asked for by spell id) alerts each time it comes back.
-- luacheck: ignore 111 112 113 121 122 211 212
local now, sounds, up = 0, 0, false
local timers, scripts = {}, {}

local function dummy()
	return setmetatable({}, { __index = function(t, k)
		local f = function() return dummy() end
		rawset(t, k, f)
		return f
	end })
end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
date, time = os.date, os.time
GetTime = function() return now end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitExists = function() return false end
InCombatLockdown = function() return true end
CreateFrame = function()
	local f = dummy()
	rawset(f, "SetScript", function(_, name, fn) scripts[#scripts + 1] = { f, name, fn } end)
	return f
end
UIParent, GameTooltip = dummy(), dummy()
SlashCmdList = {}
PlaySoundFile = function() sounds = sounds + 1 end
PlaySound = PlaySoundFile
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
-- one buff is always up and hidden; Holy Strength answers by spell id while `up`
C_Secrets = { ShouldUnitAuraIndexBeSecret = function(_, i) return i == 1 end }
C_UnitAuras = {
	GetAuraDataByIndex = function() return nil end,
	GetPlayerAuraBySpellID = function(id) if id == 20007 and up then return { expirationTime = now + 15 } end end,
}

local ns = {}
assert(loadfile("Locales.lua"))("ProcFlare", ns)
assert(loadfile("ProcFlare.lua"))("ProcFlare", ns)
local events
for _, s in ipairs(scripts) do if s[2] == "OnEvent" then events = s end end
local function fire(e, ...) events[3](events[1], e, ...) end
local function run()
	local list = timers
	timers = {}
	for _, fn in ipairs(list) do fn() end
end
fire("ADDON_LOADED", "ProcFlare")
ProcFlareDB.packPicked = true
fire("PLAYER_ENTERING_WORLD")
run() -- the first scan only learns

local function aura(on)
	now, up = now + 1, on
	fire("UNIT_AURA", "player")
	run()
end
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. b .. ", got " .. a, 2) end end
aura(true)
eq(sounds, 1, "first proc alerts")
aura(true)
eq(sounds, 1, "still up: no second alert")
aura(false)
aura(true)
eq(sounds, 2, "back again in the same fight: alerts again")
io.write("procs_spec: ok\n")
