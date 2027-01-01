-- What an item and a buff are does not depend on the client's language: lua5.1 tests/locale_spec.lua
-- The same items, spells and buffs with English and with German names and texts (mocks, not the game's
-- exact wording) give the same kinds, stats and warnings. Uses a small sample data table.
-- luacheck: ignore 111 112 113 121 122 211 212

-- spell id -> { English name, German name }
local SPELLS = {
	[433] = { "Food", "Essen" }, [430] = { "Drink", "Trinken" }, [439] = { "Healing Potion", "Heiltrank" },
	[437] = { "Restore Mana", "Mana wiederherstellen" }, [746] = { "First Aid", "Erste Hilfe" },
	[8690] = { "Hearthstone", "Ruhestein" }, [19705] = { "Well Fed", "Satt" },
	[1248399] = { "Nutritious Food", "Nahrhaftes Essen" }, [1249915] = { "Nutritious Drink", "Nahrhaftes Getränk" },
}
-- key = { item id, class, subclass, English item name, German item name, use spell id, spell names, texts }
local ITEMS = {
	mongoose = { 13452, 0, 2, "Elixir of the Mongoose", "Elixier des Mungos", 17538,
		{ "Elixir of the Mongoose", "Elixier des Mungos" },
		{ "Increases Agility by 25 and chance to get a critical hit by 2%. Lasts for 1 hour.",
			"Erhöht die Beweglichkeit um 25 und die kritische Trefferchance um 2%. Hält 1 Std. lang an." } },
	-- not in the data table: the game's own words read the stat
	agility = { 90001, 0, 2, "Elixir of Testing", "Testelixier", 90101, { "Testing", "Testen" },
		{ "Increases Agility by 15 for 1 hour.", "Erhöht 1 Std. lang die Beweglichkeit um 15." } },
	healing = { 90003, 0, 1, "Strange Healing Potion", "Seltsamer Heiltrank", 90103, { "Healing Potion", "Heiltrank" },
		{ "Restores 1050 to 1750 health.", "Stellt 1050 bis 1750 Punkte Gesundheit wieder her." } },
	mana = { 13444, 0, 1, "Major Mana Potion", "Erheblicher Manatrank", 90104, { "Restore Mana", "Mana wiederherstellen" },
		{ "Restores 1350 to 2250 mana.", "Stellt 1350 bis 2250 Punkte Mana wieder her." } },
	bread = { 90005, 0, 5, "Test Bread", "Testbrot", 90105, { "Food", "Essen" },
		{ "Restores 1392 health over 30 sec.", "Stellt im Verlauf von 30 Sek. 1392 Punkte Gesundheit wieder her." } },
	water = { 90006, 0, 5, "Test Water", "Testwasser", 90106, { "Drink", "Trinken" },
		{ "Restores 1344 mana over 30 sec.", "Stellt im Verlauf von 30 Sek. 1344 Punkte Mana wieder her." } },
	squid = { 13928, 0, 5, "Grilled Squid", "Gegrillter Tintenfisch", 90107, { "Food", "Essen" },
		{ "Restores 874.8 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 10 Agility for 10 min.",
			"Stellt im Verlauf von 27 Sek. 874.8 Gesundheit wieder her. Wenn Ihr mindestens 10 Sek. esst, werdet Ihr satt und erhaltet 10 Min. lang 10 Beweglichkeit." } },
	stew = { 90008, 0, 5, "Test Stew", "Testeintopf", 90108, { "Food", "Essen" },
		{ "Restores 874 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina for 15 min.",
			"Stellt im Verlauf von 27 Sek. 874 Gesundheit wieder her. Wenn Ihr mindestens 10 Sek. esst, werdet Ihr satt und erhaltet 15 Min. lang 12 Ausdauer." } },
	nutritious = { 90009, 0, 5, "Test Feast", "Testfestmahl", 90109, { "Nutritious Food", "Nahrhaftes Essen" },
		{ "Restores 874 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 3 Spirit for 15 min.",
			"Stellt Gesundheit wieder her und macht satt: 15 Min. lang 3 Willenskraft." } },
	bandage = { 90010, 0, 7, "Test Bandage", "Testverband", 90110, { "First Aid", "Erste Hilfe" },
		{ "Heals 2000 damage over 8 sec.", "Heilt im Verlauf von 8 Sek. 2000 Schaden." } },
	hearth = { 6948, 15, 0, "Hearthstone", "Ruhestein", 8690, { "Hearthstone", "Ruhestein" },
		{ "Returns you to your home.", "Bringt Euch nach Hause zurück." } },
	fireProt = { 13457, 0, 1, "Greater Fire Protection Potion", "Großer Feuerschutztrank", 90112,
		{ "Fire Protection", "Feuerschutz" },
		{ "Absorbs 1950 to 3250 fire damage. Lasts 1 hour.", "Absorbiert 1950 bis 3250 Feuerschaden. Hält 1 Std. lang an." } },
	stone = { 12404, 7, 0, "Dense Sharpening Stone", "Verdichteter Wetzstein", 90113, { "Sharpen Blade V", "Klinge schärfen V" },
		{ "Increases sharp weapon damage by 8 for 30 min.", "Erhöht 30 Min. lang den Schaden scharfer Waffen um 8." } },
	healthstone = { 9421, 0, 0, "Major Healthstone", "Erheblicher Gesundheitsstein", 90114, { "Healthstone", "Gesundheitsstein" },
		{ "Restores 1200 life.", "Stellt 1200 Gesundheit wieder her." } },
	glue = { 4941, 0, 8, "Really Sticky Glue", "Wirklich klebriger Leim", 90115, { "Glue", "Leim" },
		{ "Renders a target unable to move for 10 sec.", "Macht ein Ziel 10 Sek. lang bewegungsunfähig." } },
}
local byItem, bySpell = {}, {}
for _, d in pairs(ITEMS) do
	byItem[d[1]], bySpell[d[6]] = d, d
end

local GERMAN = { SPELL_STAT1_NAME = "Stärke", SPELL_STAT2_NAME = "Beweglichkeit", SPELL_STAT3_NAME = "Ausdauer",
	SPELL_STAT4_NAME = "Intelligenz", SPELL_STAT5_NAME = "Willenskraft", ARMOR = "Rüstung",
	ITEM_MOD_ATTACK_POWER_SHORT = "Angriffskraft", DEFENSE = "Verteidigung", HEALTH = "Gesundheit", MANA = "Mana",
	INT_SPELL_DURATION_SEC = "%d Sek.", INT_SPELL_DURATION_MIN = "%d Min.", INT_SPELL_DURATION_HOURS = "%d |4Std.:Std.;",
	ITEM_ENCHANT_TIME_LEFT_MIN = "%s (%d Min.)" }

local function run(locale)
	local i = locale == "deDE" and 2 or 1
	for k, v in pairs(GERMAN) do _G[k] = i == 2 and v or nil end
	local bags, buffs, enchantLine = {}, {}, nil
	_G.GetLocale = function() return locale end
	_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	_G.GetTime = function() return 100 end
	_G.UnitClass = function() return "Rogue", "ROGUE" end
	_G.IsInInstance = function() return true, "raid" end
	_G.InCombatLockdown = function() return false end
	_G.GetWeaponEnchantInfo = function() return false end
	_G.GetInventoryItemID = function() return nil end
	_G.UnitLevel = function() return 60 end
	_G.CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
	_G.C_Timer = { After = function() end, NewTicker = function() return {} end }
	_G.C_Container = {
		GetContainerNumSlots = function(bag) return bag == 0 and #bags or 0 end,
		GetContainerItemID = function(_, slot) return bags[slot] end,
	}
	_G.C_Item = {
		GetItemSpell = function(id) local d = byItem[id] if d then return d[7][i], d[6] end end,
		GetItemInfo = function() return "x", nil, 1, 50 end,
		GetItemInfoInstant = function(id) local d = byItem[id] return id, nil, nil, nil, nil, d and d[2], d and d[3] end,
		GetItemNameByID = function(id) return byItem[id] and byItem[id][3 + i] end,
		GetItemCount = function() return 20 end,
		IsUsableItem = function() return true end,
	}
	_G.C_TooltipInfo = { GetInventoryItem = function() return { lines = { { leftText = enchantLine } } } end }
	_G.C_Spell = {
		GetSpellName = function(id)
			if bySpell[id] then return bySpell[id][7][i] end
			return SPELLS[id] and SPELLS[id][i]
		end,
		GetSpellDescription = function(id) return bySpell[id] and bySpell[id][8][i] or "Buff." end,
		RequestLoadSpellData = function() end,
	}

	local ns = { issecret = function() return false end, ConsBarQueue = function() end }
	ns.AuraAt = function(_, n) return buffs[n] end
	for _, f in ipairs({ "Locales.lua", "ConsData.lua", "ConsKind.lua", "ConsRotate.lua", "Consumables.lua" }) do
		assert(loadfile(f))("ProcFlare", ns)
	end
	ns.ConsData = { items = { [13452] = { kind = "ELIXIR", spell = 17538, buff = 17538 }, [13444] = { kind = "MANAPOT" },
		[13928] = { kind = "BUFFFOOD", buff = 19710 }, [13510] = { kind = "FLASK", spell = 17626, buff = 17626 } } }
	ns.ConsInit({ consGlow = true }, "")
	local C, K, R = ns.Cons, ns.ConsKind, ns.ConsRot

	local out = {}
	for key, d in pairs(ITEMS) do
		local e = C.effectOf(d[6], d[1])
		local name = C.english and d[3 + i] or ""
		local bar = K.Bar(d[1], e, d[2], d[3], name, C.refOf(d[6]))
		local watch = C.kindOf(d[1], e, d[6])
		local stats = {}
		for k in pairs(e.stats) do stats[#stats + 1] = k end
		table.sort(stats)
		local it = R.Prepare({ id = d[1], effect = e }, C_Spell.GetSpellName(d[6]))
		out[key] = tostring(bar) .. " " .. tostring(watch)
		if watch == "ELIXIR" or watch == "FOOD" or watch == "WEAPON" then
			out[key] = out[key] .. " " .. table.concat(stats, ",")
		end
		if key == "fireProt" then out[key] = out[key] .. " " .. it.g .. " " .. it.s end
		if key == "agility" or key == "mongoose" then out[key] = out[key] .. " +" .. it.s .. " " .. tostring(e.minutes) end
		if key == "stone" then out[key] = out[key] .. " " .. tostring(K.Fits(e, true)) .. " " .. tostring(K.Fits(e, false)) end
	end

	-- the warnings: what is missing with these bags and buffs
	local function missing()
		local t = {}
		for _, r in ipairs(assert(ns.ConsMissing())) do t[#t + 1] = r.kind .. (r.id and (":" .. r.id) or ":empty") end
		return table.concat(t, " ")
	end
	bags = { 13452, 13928 }
	out.missing = missing()
	local function aura(spellId, name)
		return { spellId = spellId, name = name, duration = 3600, expirationTime = 3000 }
	end
	-- a flask and a food buff by spell id (names the game could give in any language), an elixir by its id
	buffs = { aura(17626, "?"), aura(19710, "?"), aura(17538, "?") }
	bags = {}
	out.buffed = missing()
	-- the Well Fed buff by the client's own name
	buffs = { aura(17626, "?"), aura(99999, SPELLS[19705][i]), aura(17538, "?") }
	out.fedByName = missing()
	-- the weapon tooltip's timed line: a rogue still has room for a second enchant, a warrior has none
	enchantLine = i == 2 and "Geschärft +8 (29 Min.)" or "Sharpened +8 (29 min)"
	bags = { 12404 }
	_G.GetInventoryItemID = function() return 1 end
	out.rogueStone = missing()
	return out
end

local realPrint = print
local en, de = run("enUS"), run("deDE")
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local keys = {}
for k in pairs(en) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do eq(de[k], en[k], "German " .. k) end
eq(en.mongoose, "ELIXIR ELIXIR AGI,CRIT +25 60", "mongoose")
eq(en.agility, "ELIXIR ELIXIR AGI +15 60", "unknown elixir")
eq(en.healing, "HEALING HEALPOT", "unknown healing potion")
eq(en.mana, "MANA MANAPOT", "mana potion")
eq(en.bread, "FOOD nil", "plain food")
eq(en.water, "DRINK nil", "water")
eq(en.stew, "BUFFFOOD FOOD STA", "unknown Well Fed food")
eq(en.nutritious, "BUFFFOOD FOOD SPI", "Nutritious Food")
eq(en.bandage, "BANDAGE nil", "bandage")
eq(en.hearth, "HEARTH nil", "hearthstone")
eq(en.healthstone, "HEALTHSTONE nil", "healthstone")
eq(en.glue, "nil nil", "glue")
eq(en.fireProt, "PROTECTION nil ABS:fire 3250", "protection potion")
eq(en.stone, "WEAPON WEAPON WDMG false true", "sharpening stone")
eq(en.buffed, en.fedByName, "buffs by id and by name")
realPrint("missing: " .. en.missing .. " | buffed: " .. en.buffed .. " | stone: " .. en.rogueStone)
realPrint("locale_spec: ok")
