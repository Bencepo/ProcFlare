-- Infusion of Light with buff details hidden (#60), outside the game: lua5.1 tests/castproc_spec.lua
-- The buff cannot be read in a fight; Holy Light casting faster than usual shows the proc.
-- luacheck: ignore 111 112 113 121 122 211 212
local now, sounds, combat = 0, 0, false
local holy, flash, buff, byId = 2500, 1500, nil, nil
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
UnitClass = function() return "Paladin", "PALADIN" end
UnitExists = function() return false end
InCombatLockdown = function() return combat end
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
local NAMES = { [437063] = "Infusion of Light", [635] = "Holy Light", [19750] = "Flash of Light" }
C_Spell = {
	GetSpellName = function(id) return NAMES[id] end,
	GetSpellTexture = function() return 1 end,
	GetSpellInfo = function(name)
		if name == "Holy Light" then return { castTime = holy } end
		if name == "Flash of Light" then return { castTime = flash } end
	end,
}
-- the talent counts as a known spell
C_SpellBook = { IsSpellKnown = function(id) return id == 426065 end }
-- in a fight every buff is hidden; out of it `buff` can be read
C_Secrets = { ShouldUnitAuraIndexBeSecret = function() return combat end }
C_UnitAuras = {
	GetAuraDataByIndex = function(_, i) if i == 1 then return buff end end,
	-- the game answers by spell id also in combat, when `byId` says so
	GetPlayerAuraBySpellID = function(id) if byId and id == 437063 then return byId end end,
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
combat = true

local function aura()
	now = now + 1
	fire("UNIT_AURA", "player")
	run()
end
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. b .. ", got " .. a, 2) end end

aura()
eq(sounds, 0, "no proc")
holy = 1500
aura()
eq(sounds, 1, "Holy Light faster: alert")
aura()
eq(sounds, 1, "still up: no second alert")
holy = 2500
aura()
holy = 2000 -- rank 1 of the talent
aura()
eq(sounds, 2, "used up and back: alerts again")
holy = 2500
aura()
holy, flash = 2500 / 1.3, 1500 / 1.3
aura()
eq(sounds, 2, "haste is not the proc")
holy, flash = 2500, 1500
aura()

-- the game's proc glow on Holy Light
fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 635)
run()
eq(sounds, 3, "glow: alert")
fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 635)
run()

-- the fight ends while the proc is up: the buff is in the list now
now, holy = now + 1, 1500
aura()
eq(sounds, 4, "alert in the fight")
combat = false
buff = { auraInstanceID = 7, spellId = 437063, name = "Infusion of Light", icon = 1, duration = 15,
	expirationTime = now + 10, applications = 0, isFromPlayerOrPlayerPet = true }
aura()
eq(sounds, 4, "after the fight: no second alert")

-- in a fight, the buff answered by its spell id is enough (no glow, no faster cast)
buff, holy, combat = nil, 2500, true
aura()
now = now + 20
aura()
byId = { expirationTime = now + 15 }
aura()
eq(sounds, 5, "spell id in combat")
aura()
eq(sounds, 5, "still up")

-- out of combat the list is readable: no buff there means no proc, whatever the cast times say
buff, byId, holy, combat = nil, nil, 2500, false
aura()
holy = 1500
aura()
eq(sounds, 5, "out of combat: cast time alone is no proc")
fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 635)
run()
eq(sounds, 5, "out of combat: the glow alone is no proc")

-- something speeds up only Flash of Light in a fight: that is not the new normal afterwards
fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 635)
run()
buff, holy, flash, combat = nil, 2500, 1500, false
aura()
combat, flash = true, 1000
aura()
local before = sounds
flash = 1500
aura()
eq(sounds, before, "Flash of Light back to normal is no proc")
holy = 1500
aura()
eq(sounds, before + 1, "the proc still alerts after it")
holy, combat = 2500, false
aura()

-- a glow that ended behind a loading screen (no HIDE) does not stay
fire("PLAYER_ENTERING_WORLD")
run()
assert(not ns.castProc.glow, "glow forgotten after a loading screen")
io.write("castproc_spec: ok\n")
