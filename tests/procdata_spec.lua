-- ProcData.lua: what counts as a proc and what is asked for in combat: lua5.1 tests/procdata_spec.lua
-- A small sample table, outside the game.
-- luacheck: ignore 111 112 113 121 122 211 212
local now, sounds, combat = 0, 0, false
local timers, scripts = {}, {}
local buff, asked = nil, {}
local talents, equipped, link = {}, {}, nil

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
C_Spell = { GetSpellName = function(id) return "Spell " .. id end, GetSpellTexture = function() return 1 end }
C_SpellBook = { IsSpellKnown = function(id) return talents[id] == true end }
C_Item = { IsEquippedItem = function(id) return equipped[id] == true end }
GetInventoryItemID = function(_, slot) if slot == 13 then return next(equipped) end end
GetInventoryItemLink = function(_, slot) if slot == 16 then return link end end
C_Secrets = { ShouldUnitAuraIndexBeSecret = function() return combat end }
C_UnitAuras = {
	GetAuraDataByIndex = function(_, i) if i == 1 then return buff end end,
	GetPlayerAuraBySpellID = function(id) asked[id] = true end,
}

local ns = {}
assert(loadfile("Locales.lua"))("ProcFlare", ns)
ns.ProcData = {
	[100] = { src = "talent", class = "WARRIOR", dur = 10, talents = { 1000 } },
	[101] = { src = "talent", class = "MAGE", dur = 10, talents = { 1000 } },
	[200] = { src = "enchant", dur = 15, enchants = { 1900 } },
	[300] = { src = "item", dur = 45, items = { 555 } },
	[400] = { src = "item", dur = 10, debuff = true, items = { 555 } },
}
assert(loadfile("ProcFlare.lua"))("ProcFlare", ns)
local events
for _, s in ipairs(scripts) do if s[2] == "OnEvent" then events = s end end
local function fire(e, ...) events[3](events[1], e, ...) end
local function run()
	local list = timers
	timers = {}
	for _, fn in ipairs(list) do fn() end
end
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local function watched()
	local set = {}
	for _, id in ipairs(ns.BuildWatch()) do set[id] = true end
	return set
end
fire("ADDON_LOADED", "ProcFlare")
ProcFlareDB.packPicked = true
fire("PLAYER_ENTERING_WORLD")
run()

local w = watched()
eq(w[100], nil, "talent not taken")
eq(w[200], nil, "no enchant")
eq(w[300], nil, "item not equipped")
eq(w[12966], true, "the class list stays")
talents[1000] = true
link = "|cff|Hitem:19019:1900:0|h[x]|h|r"
equipped[555] = true
w = watched()
eq(w[100], true, "talent taken")
eq(w[101], nil, "another class's talent")
eq(w[200], true, "enchant on the weapon")
eq(w[300], true, "item equipped")
eq(w[400], nil, "debuffs are not among your buffs")

local function aura(spellId, duration)
	now = now + 2
	buff = { auraInstanceID = spellId, spellId = spellId, name = "Spell " .. spellId, icon = 1, duration = duration,
		expirationTime = now + duration, applications = 0, isFromPlayerOrPlayerPet = false }
	fire("UNIT_AURA", "player")
	run()
end
aura(999, 10)
eq(sounds, 0, "someone else's buff is no proc")
aura(300, 45)
eq(sounds, 1, "a listed buff counts, also longer than the limit")
-- a listed buff you just cast yourself (an on-use item) is no proc
now = now + 10
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 200)
now = now - 2 -- aura() moves the clock on
aura(200, 15)
eq(sounds, 1, "cast by you")
print("procdata_spec: ok")
