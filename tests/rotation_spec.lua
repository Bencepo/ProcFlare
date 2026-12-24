-- Potion rotation (ConsRotate.lua), outside the game: lua5.1 tests/rotation_spec.lua (or busted).
local ns = {}
local chunk = assert(loadfile("ConsRotate.lua"))
chunk("ProcFlare", ns)
local R = ns.ConsRot

local function item(id, name, text, stats, minutes, level)
	return R.Prepare({ id = id, spell = id + 100000, effect = { text = text:lower(), stats = stats or {}, minutes = minutes },
		level = level or 0 }, name)
end
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

local fire = item(1, "Fire Protection", "Absorbs 975 to 1625 fire damage. Lasts 1 hour.", nil, 60)
local gfire = item(2, "Greater Fire Protection", "Absorbs 1950 to 3250 fire damage. Lasts 1 hour.", nil, 60)
local gfrost = item(3, "Greater Frost Protection", "Absorbs 1950 to 3250 frost damage. Lasts 1 hour.", nil, 60)
local gnature = item(4, "Greater Nature Protection", "Absorbs 1950 to 3250 nature damage. Lasts 1 hour.", nil, 60)

eq(R.Strength(gfire.effect), 3250, "absorb strength")
eq(gfire.g, "ABS:fire", "school group")
eq(R.Stem("Greater Fire Protection"), "fire protection", "stem")
local mong = item(5, "Elixir of the Mongoose", "Increases agility by 25 and chance to get a critical strike by 2%.", { AGI = true, CRIT = true }, 60)
local agi = item(6, "Elixir of Agility", "Increases agility by 15 for 1 hour.", { AGI = true }, 60)
eq(R.Strength(mong.effect), 25, "stat strength")
eq(mong.g, "STAT:AGI+CRIT", "stat group")

local list = R.Sort({ fire, gnature, gfire, gfrost }, {})
eq(list[1].s, 3250, "strongest first")
eq(list[4].id, 1, "weakest last")

local up = {}
local cd = {}
local function opts(buffs)
	return { activeOf = function(it) return up[it.id] end, buffs = buffs or {}, cdLeft = function(it) return cd[it.id] or 0 end }
end
-- nothing up: the strongest (ties by id: frost 3? no: gfire 2)
local pick, done = R.Choose(list, opts())
eq(pick.id, 2, "nothing up: strongest")
eq(done, false, "not done")
-- Greater Fire up: next one, and plain Fire is covered
up[2] = 1000
local buff = R.Prepare({ id = gfire.spell, effect = gfire.effect }, "Greater Fire Protection")
buff.exp = 1000
local o = opts({ buff })
pick = R.Choose(list, o)
eq(pick.id, 3, "greater fire up: next school")
eq(o.states[2], "active", "state active")
eq(o.states[1], "covered", "weaker fire covered")
-- frost on cooldown: nature is ready, so nature
cd[3] = 90
pick = R.Choose(list, opts({ buff }))
eq(pick.id, 4, "skip one on cooldown while another is ready")
-- all on cooldown: the first free one anyway
cd[4] = 90
pick = R.Choose(list, opts({ buff }))
eq(pick.id, 3, "all on cooldown: first free")
-- everything up: the one that runs out first, done
up[3], up[4] = 500, 800
local exp
pick, done, exp = R.Choose(list, opts({ buff }))
eq(done, true, "everything up: done")
eq(pick.id, 3, "runs out first")
eq(exp, 500, "its time")
-- Mongoose up covers Elixir of Agility (stats include agility, stronger)
local mb = R.Prepare({ id = mong.spell, effect = mong.effect }, "Elixir of the Mongoose")
mb.exp = 2000
up = {}
local st = opts({ mb })
pick = R.Choose(R.Sort({ agi, mong }, {}), st)
eq(st.states[6], "covered", "mongoose covers agility")
-- weaker buff up does not cover a stronger item
local ab = R.Prepare({ id = agi.spell, effect = agi.effect }, "Elixir of Agility")
ab.exp = 100
up = { [6] = 100 }
pick = R.Choose(R.Sort({ agi, mong }, {}), opts({ ab }))
eq(pick.id, 5, "weaker buff up: stronger one still shown")
-- buff family without stats
local fa = item(7, "Free Action", "Makes you immune to stun and movement impairing effects for the next 30 sec.", nil, 0.5)
eq(fa.g, "FAM:free action", "family group")
print("rotation_spec: all passed")
