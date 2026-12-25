-- What a consumable is (ConsKind.lua), outside the game: lua5.1 tests/kind_spec.lua (or busted).
-- luacheck: ignore 311
-- Item data mocked as C_Item.GetItemInfoInstant (class, subclass) and the use spell's description give it.
local ns = {}
local chunk = assert(loadfile("ConsKind.lua"))
chunk("ProcFlare", ns)
local K = ns.ConsKind

local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- id, name, class, subclass, use spell description (Wowhead Forever tooltips, Dec 2026)
local ITEMS = {
	glue = { 4941, "Really Sticky Glue", 0, 8, "Renders a target unable to move for 10 sec." },
	campfire = { 279981, "Basic Campfire Kit", 0, 8,
		"Builds a basic campfire that allows cooking and the placement of up to 3 additional camp features." },
	campfire2 = { 279981, "Basic Campfire Kit", 0, 8, "Places a basic campfire. Players sitting nearby for 1 minute gain its benefits." },
	swift = { 2459, "Swiftness Potion", 0, 1, "Increases run speed by 50% for 15 sec." },
	freeAction = { 5634, "Free Action Potion", 0, 1, "Makes you immune to Stun and Movement Impairing effects for the next 30 sec." },
	stoneshield = { 13455, "Greater Stoneshield Potion", 0, 1, "Increases armor by 2000 for 2 min." },
	fortitude = { 2458, "Elixir of Minor Fortitude", 0, 2, "Increases the player's maximum health by 27 for 1 hour." },
	fortitudeNoTime = { 2458, "Elixir of Minor Fortitude", 0, 2, "Increases the player's maximum health by 27." },
	waterBreathing = { 5996, "Elixir of Water Breathing", 0, 2, "Allows the imbiber to breathe water for 1 hour." },
	healing = { 13446, "Major Healing Potion", 0, 1, "Restores 1050 to 1750 health." },
	fireProt = { 13457, "Greater Fire Protection Potion", 0, 1, "Absorbs 1950 to 3250 fire damage. Lasts 1 hour." },
	flask = { 13510, "Flask of the Titans", 0, 3, "Increases the player's maximum health by 400 for 2 hours." },
	food = { 13928, "Grilled Squid", 0, 5, "Restores 874.8 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 10 Agility for 10 min." },
	bread = { 8950, "Homemade Cherry Pie", 0, 5, "Restores 1392 health over 30 sec." },
	sapper = { 10646, "Goblin Sapper Charge", 7, 2, "Explodes when triggered, dealing 450 to 750 fire damage to all enemies nearby and 375 to 625 damage to you." },
	device = { 18904, "Zorbin's Ultra-Shrinker", 7, 3, "Shrinks the target, reducing their attack power by 250." },
	tradeBuff = { 99999, "Engineering Gadget", 7, 3, "Increases your armor by 100 for 1 hour." },
	otherBuff = { 99998, "Mystery Brew", 0, 8, "Increases spirit by 10 for 2 min." },
	otherLong = { 99996, "Long Brew", 0, 8, "Increases spirit by 10 for 30 min." },
	otherNothing = { 99997, "Festive Toy", 0, 8, "Shows fireworks for 10 sec." },
}
local function kinds(key)
	local d = ITEMS[key]
	local e = K.Parse(d[5])
	return K.Bar(d[1], e, d[3], d[4], d[2]), K.Watch(d[1], e, d[3], d[4], d[2]), e
end

-- Ben's reports: Really Sticky Glue and Basic Campfire Kit were "Other potion"
eq((kinds("glue")), nil, "glue is no potion")
eq((kinds("campfire")), nil, "campfire is no potion")
eq((kinds("campfire2")), nil, "campfire (placed) is no potion")
eq(K.OnOthers(K.Parse(ITEMS.glue[5]).text), true, "glue works on a target")

-- real potions stay potions
eq((kinds("swift")), "POTION", "Swiftness Potion")
eq((kinds("freeAction")), "POTION", "Free Action Potion")
local bar, watch, e = kinds("freeAction")
eq(e.minutes, 0.5, "for the next 30 sec")
eq((kinds("stoneshield")), "POTION", "Greater Stoneshield Potion (short stat buff)")
eq((kinds("healing")), "HEALING", "healing potion")
bar, watch = kinds("healing")
eq(watch, "HEALPOT", "healing potion for the warnings")
eq((kinds("fireProt")), "PROTECTION", "protection potion")
bar, watch, e = kinds("fireProt")
eq(watch, nil, "protection potion is no elixir")
eq(e.minutes, 60, "Lasts 1 hour")

-- elixirs: by subclass, also when the description gives no duration
bar, watch, e = kinds("fortitude")
eq(bar, "ELIXIR", "elixir on the bar")
eq(watch, "ELIXIR", "elixir for the warnings")
eq(e.minutes, 60, "for 1 hour")
bar, watch, e = kinds("fortitudeNoTime")
eq(e.minutes, nil, "no duration")
eq(bar, "ELIXIR", "elixir without duration on the bar")
eq(watch, "ELIXIR", "elixir without duration for the warnings")
eq((kinds("waterBreathing")), "ELIXIR", "elixir without a stat on the Elixir button")
bar, watch = kinds("waterBreathing")
eq(watch, nil, "no stat, nothing for the warnings")

-- flask, food
bar, watch = kinds("flask")
eq(bar, "FLASK", "flask on the bar")
eq(watch, "FLASK", "flask for the warnings")
bar, watch = kinds("food")
eq(bar, "BUFFFOOD", "Well Fed food on the bar")
eq(watch, "FOOD", "Well Fed food for the warnings")
eq((kinds("bread")), "FOOD", "plain food")

-- trade goods and engineering
eq((kinds("sapper")), "EXPLOSIVE", "explosive")
eq((kinds("device")), nil, "engineering device on a target")
eq((kinds("tradeBuff")), nil, "trade goods never are potions")

-- generic / Other consumables need a buff on yourself
eq((kinds("otherBuff")), "POTION", "Other consumable with a stat buff")
eq((kinds("otherLong")), "ELIXIR", "Other consumable with a long stat buff counts as an elixir")
eq((kinds("otherNothing")), nil, "Other consumable without a buff")

print("kind_spec: ok")
