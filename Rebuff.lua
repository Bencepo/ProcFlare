-- ProcFlare: Rebuff
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Keeps your class buffs up in battlegrounds, parties and raids. Out of combat it checks
-- you and your group for missing or running-out buffs and shows one clickable icon:
-- each click (or the key bound to it) casts the next missing buff on the next player.
-- Forever does not let addons cast on their own, so the click stays yours.

local _, ns = ...
local L = ns.L
local huge = math.huge
local ipairs, pairs, pcall, tonumber, tostring, unpack, wipe = ipairs, pairs, pcall, tonumber, tostring, unpack, wipe
local format = string.format
local GetTime = GetTime
local issecret, spellName, spellIcon = ns.issecret, ns.spellName, ns.spellIcon
-- Forever may hand out secret values (in battlegrounds even out of combat); those
-- must not be tested at all. clear(v) is true only for a readable true value.
local function clear(v) return not issecret(v) and v and true or false end
local function readable(v) return not issecret(v) and v ~= nil end

local BUTTON = "ProcFlareRebuff"
BINDING_HEADER_PROCFLARE = "ProcFlare"
_G["BINDING_NAME_CLICK " .. BUTTON .. ":LeftButton"] = L["Rebuff: cast the next missing buff"]

local _, CLASS = UnitClass("player")

-- Buffs per class. id: the spell; alts: other spells whose buff counts too and that are
-- cast when the first one is not known; group: the party version;
-- scope "group" checks everyone, "self" only you; manaOnly: skip warriors and rogues;
-- on: on by default; label: the name in the settings when the entry stands for several spells.
-- Checked against WoW Forever (Dec 2026): blessings last 1 hour, Salvation is no blessing any more,
-- Sanctuary is gone and Kings is baseline; Fear Ward and Divine Spirit are baseline for priests;
-- shaman weapon imbues last 60 minutes; Firestone and Spellstone are weapon imbues; Demonic
-- Sacrifice lasts 2 hours; Omen of Clarity is no buff to keep up.
local BUFFS = {
	DRUID = {
		{ id = 1126, group = 21849, scope = "group", on = true, dur = 1800, gdur = 3600 }, -- Mark / Gift of the Wild
		-- Thorns: you and the players marked as tank in your group or raid, whatever their class
		{ id = 467, scope = "group", tanksOnly = true, on = true, dur = 600 }, -- Thorns
	},
	PRIEST = {
		{ id = 1243, group = 21562, scope = "group", on = true, dur = 1800, gdur = 3600 }, -- Power Word / Prayer of Fortitude
		{ id = 14752, group = 27681, scope = "group", manaOnly = true, on = true, dur = 1800, gdur = 3600 }, -- Divine Spirit
		{ id = 976, group = 27683, scope = "group", on = false, dur = 600, gdur = 1200 },  -- Shadow Protection
		{ id = 588, scope = "self", on = true, dur = 600 },                                -- Inner Fire
		{ id = 6346, scope = "group", on = false, dur = 600 },                             -- Fear Ward (every priest)
		{ id = 2652, scope = "self", on = false, dur = 600 },                              -- Touch of Weakness (undead)
		{ id = 18137, scope = "self", on = false, dur = 600 },                             -- Shadowguard (trolls)
	},
	MAGE = {
		{ id = 1459, group = 23028, scope = "group", manaOnly = true, on = true, dur = 1800, gdur = 3600 }, -- Arcane Intellect / Brilliance
		{ id = 7302, alts = { 168, 6117 }, scope = "self", on = true, label = L["Armor"] }, -- Ice / Frost / Mage Armor
		{ id = 604, alts = { 1008 }, scope = "group", on = false, dur = 600, label = L["Dampen / Amplify Magic"] },
	},
	WARLOCK = {
		{ id = 706, alts = { 687 }, scope = "self", on = true, label = L["Demon Armor"] }, -- Demon Armor / Demon Skin
		{ id = 19028, scope = "self", on = true },                                  -- Soul Link (talent)
		-- Firestone or Spellstone on the main hand (weapon imbues in Forever): the first stone in the bags
		{ id = "stone", weapon = 16, scope = "self", on = true, label = L["Firestone / Spellstone"],
			items = { 13603, 13602, 5522, 13701, 13700, 13699, 1254 } },
		-- Demonic Sacrifice (2 hours in Forever): any of its buffs counts; off, it costs the demon
		{ id = 18788, alts = { 18789, 18790, 18791, 18792 }, scope = "self", on = false, dur = 7200,
			label = L["Demonic Sacrifice"] },
	},
	SHAMAN = {
		{ id = 324, scope = "self", on = false, dur = 600 },                        -- Lightning Shield
		-- any temporary enchant on the hand counts (60 minutes in Forever), so your own imbue is never
		-- replaced; cast is your choice (#30, imbueFor): Automatic, Last used or a fixed imbue
		{ id = 8232, alts = { 8024, 8033, 8017 }, weapon = 16, imbue = true, scope = "self", on = true,
			label = L["Weapon imbue"] },
	},
	HUNTER = {
		{ id = 19506, scope = "self", on = true },                                  -- Trueshot Aura (raid-wide talent)
		-- any aspect counts; cast is Aspect of the Hawk, else Monkey
		{ id = 13165, alts = { 13163, 20043, 13161, 13159, 5118 }, scope = "self", on = true, label = L["Aspect"] },
	},
	WARRIOR = {
		{ id = 6673, scope = "self", on = false, dur = 180 },                       -- Battle Shout (raid-wide)
	},
	ROGUE = {
		-- poisons are items: any temporary enchant on the weapon counts; cast is the first poison
		-- in your bags (main hand: Instant first, off hand: Deadly first)
		{ id = "poisonMH", weapon = 16, scope = "self", on = true, label = L["Poison main hand"],
			items = { 8928, 8927, 8926, 6950, 6949, 6947, 20844, 8985, 8984, 2893, 2892,
				10922, 10921, 10920, 10918, 9186, 6951, 5237, 3776, 3775 } },
		{ id = "poisonOH", weapon = 17, scope = "self", on = true, label = L["Poison off hand"],
			items = { 20844, 8985, 8984, 2893, 2892, 8928, 8927, 8926, 6950, 6949, 6947,
				10922, 10921, 10920, 10918, 9186, 6951, 5237, 3776, 3775 } },
	},
	PALADIN = {
		-- you and your group, 1 hour: only your own blessing counts (each paladin gives one of his own);
		-- cast per player: Might for warriors and rogues, Wisdom for the rest, Kings for you, always one
		-- the player does not have from another paladin yet. Salvation is no blessing in Forever.
		{ id = 19740, alts = { 20217, 19742, 19977, 25782, 25898, 25894, 25890 },
			scope = "group", own = true, on = true, dur = 3600, label = L["Blessing"],
			choose = { WARRIOR = { 19740, 20217 }, ROGUE = { 19740, 20217 }, any = { 19742, 20217, 19740 },
				self = { 20217, 19742, 19740 } },
			-- when the wanted one is taken by another paladin: the next of these
			fallback = { 20217, 19740, 19742, 19977 } },
		-- any aura counts; cast is Devotion Aura when none is up
		{ id = 465, alts = { 7294, 19746, 19876, 19888, 19891, 20218 }, scope = "self", on = true, label = L["Aura"] },
		{ id = 25780, scope = "self", on = false, dur = 1800 },                     -- Righteous Fury (tanks)
	},
}
local NO_MANA = { WARRIOR = true, ROGUE = true }

-- Ranks with the level they are learned at. A buff only lands on a target of at least
-- that level minus 10, so lower players get a lower rank.
local RANKS = {
	[1126] = { { 1126, 1 }, { 5232, 10 }, { 6756, 20 }, { 5234, 30 }, { 8907, 40 }, { 9884, 50 }, { 9885, 60 } }, -- Mark of the Wild
	[21849] = { { 21849, 50 }, { 21850, 60 } },                                                       -- Gift of the Wild
	[467] = { { 467, 6 }, { 782, 14 }, { 1075, 24 }, { 8914, 34 }, { 9756, 44 }, { 9910, 54 } },        -- Thorns
	[1243] = { { 1243, 1 }, { 1244, 12 }, { 1245, 24 }, { 2791, 36 }, { 10937, 48 }, { 10938, 60 } },   -- Power Word: Fortitude
	[21562] = { { 21562, 48 }, { 21564, 60 } },                                                       -- Prayer of Fortitude
	[14752] = { { 14752, 30 }, { 14818, 40 }, { 14819, 50 }, { 27841, 60 } },                           -- Divine Spirit
	[27681] = { { 27681, 60 } },                                                                      -- Prayer of Spirit
	[976] = { { 976, 30 }, { 10957, 42 }, { 10958, 56 } },                                             -- Shadow Protection
	[27683] = { { 27683, 56 } },                                                                      -- Prayer of Shadow Protection
	[1459] = { { 1459, 1 }, { 1460, 14 }, { 1461, 28 }, { 10156, 42 }, { 10157, 56 } },                -- Arcane Intellect
	[23028] = { { 23028, 56 } },                                                                      -- Arcane Brilliance
}

-- Forever still has the classic spell book calls; they know every rank by id.
-- Cached per id; buildEntries clears the cache when the spell book changes.
local knownCache = {}
local function known(id)
	local v = knownCache[id]
	if v ~= nil then return v end
	---@diagnostic disable-next-line: deprecated
	v = (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id, false)) or false
	v = v and true or false
	knownCache[id] = v
	return v
end

-- Highest known rank the unit can take; the spell name when ranks are not listed;
-- nil when even the lowest rank is too high for the unit.
local function rankFor(baseId, name, unit)
	local ranks = RANKS[baseId]
	if not ranks then return name end
	local lvl = UnitLevel(unit)
	if not lvl or issecret(lvl) or lvl <= 0 then lvl = 999 end
	local anyKnown = false
	for i = #ranks, 1, -1 do
		local id, need = ranks[i][1], ranks[i][2]
		if known(id) then
			anyKnown = true
			if lvl >= need - 10 then return id end
		end
	end
	if not anyKnown then return name end -- rank ids differ in Forever: fall back to the name
	return nil
end

-- Shaman weapon imbues (#30): base spell, then each rank and the level it is learned at. The level
-- comes from the game (C_Spell.GetSpellLevelLearned) where it answers; these levels are the
-- Classic ones and only stand in when it does not.
local IMBUES = {
	{ key = "WINDFURY", ranks = { { 8232, 30 }, { 8235, 40 }, { 10486, 50 }, { 16362, 60 } } },
	{ key = "FLAMETONGUE", ranks = { { 8024, 10 }, { 8027, 18 }, { 8030, 26 }, { 16339, 36 }, { 16341, 46 }, { 16342, 56 } } },
	{ key = "FROSTBRAND", ranks = { { 8033, 20 }, { 8038, 28 }, { 10456, 38 }, { 16355, 48 }, { 16356, 58 } } },
	{ key = "ROCKBITER", ranks = { { 8017, 1 }, { 8018, 8 }, { 8019, 16 }, { 10399, 24 }, { 16314, 34 },
		{ 16315, 44 }, { 16316, 54 } } },
}

local DEFAULTS = {
	rebuff = true,        -- the rebuff icon
	rebuffBG = true,      -- in battlegrounds
	rebuffParty = true,   -- in a party
	rebuffRaid = true,    -- in a raid
	rebuffSolo = false,   -- alone (only your own buffs)
	rebuffMinutes = 2,    -- a buff with less time left counts as missing
	rebuffGroup = true,   -- use the party version (Gift of the Wild ...) when enough are missing
	rebuffGroupMin = 3,   -- that many in one party
	rebuffScale = 100,    -- icon size in percent
	rebuffRetry = 3,      -- minutes a player is skipped after a buff did not land
}

local db, PREFIX

-- Known in any rank: the spell book answers by name.
local function knows(id)
	local name = spellName(id)
	if not name then return nil end
	if known(id) then return name end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		if ok and info then return name end
	end
	return nil
end

local function usableSpell(name)
	if not (C_Spell and C_Spell.IsSpellUsable) then return true end
	local ok, usable = pcall(C_Spell.IsSpellUsable, name)
	if not ok or issecret(usable) then return true end
	return usable and true or false
end

---------------------------------------------------------------- shaman weapon imbues (#30)
-- Your choice for the main hand, per character: db.rebuffImbue[name-realm] = { [16] = "AUTO", last16 = ... }.
-- Shamans in Forever cannot dual wield, so there is no off-hand choice (RebuffInit drops old [17] / last17).
local function imbueSaved()
	local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	db.rebuffImbue = db.rebuffImbue or {}
	db.rebuffImbue[key] = db.rebuffImbue[key] or {}
	return db.rebuffImbue[key]
end

-- The level your highest known rank of an imbue is learned at; nil when you know none.
local function learnedAt(im)
	local best
	local function levelOf(id, fallback)
		if C_Spell and C_Spell.GetSpellLevelLearned then
			local ok, lvl = pcall(C_Spell.GetSpellLevelLearned, id)
			if ok and readable(lvl) and type(lvl) == "number" and lvl > 0 then return lvl end
		end
		return fallback
	end
	for _, rank in ipairs(im.ranks) do
		if known(rank[1]) then
			local lvl = levelOf(rank[1], rank[2])
			if not best or lvl > best then best = lvl end
		end
	end
	if best then return best end
	-- Forever's own rank ids: the spell book still knows the name
	local name = knows(im.ranks[1][1])
	if not name then return nil end
	local ok, info = pcall(C_Spell.GetSpellInfo, name)
	local id = ok and info and readable(info.spellID) and info.spellID
	return id and levelOf(id, 0) or 0
end

local IMBUE_TEXT = { AUTO = L["Automatic"], LAST = L["Last used"] }

-- What to cast on a hand: spell name, icon, and how it was chosen ("Automatic", "Last used", "Your choice").
-- Automatic: the imbue whose highest known rank was learned last. A choice you do not know yet: Automatic.
local function imbueFor(slot)
	local saved = imbueSaved()
	local choice = saved[slot] or "AUTO"
	local function byKey(key)
		for _, im in ipairs(IMBUES) do
			if im.key == key then
				local name = knows(im.ranks[1][1])
				if name then return name, spellIcon(im.ranks[1][1]) end
			end
		end
	end
	if choice == "LAST" then
		local name, icon = byKey(saved["last" .. slot])
		if name then return name, icon, IMBUE_TEXT.LAST end
	elseif choice ~= "AUTO" then
		local name, icon = byKey(choice)
		if name then return name, icon, L["Your choice"] end
	end
	local pick, pickLevel
	for _, im in ipairs(IMBUES) do
		local lvl = learnedAt(im)
		if lvl and (not pickLevel or lvl > pickLevel) then pick, pickLevel = im, lvl end
	end
	if not pick then return nil end
	return knows(pick.ranks[1][1]), spellIcon(pick.ranks[1][1]), IMBUE_TEXT.AUTO
end

-- For the new-character offer (Share.lua): a saved choice as text.
function ns.ImbueText(choice)
	if IMBUE_TEXT[choice] then return IMBUE_TEXT[choice] end
	for _, im in ipairs(IMBUES) do
		if im.key == choice then return spellName(im.ranks[1][1]) or choice end
	end
	return choice
end

-- An imbue you cast yourself: remembered for "Last used" (main hand only).
local function imbueKeyOf(spell)
	local name = spell and spellName(spell)
	if not name then return nil end
	for _, im in ipairs(IMBUES) do
		if spellName(im.ranks[1][1]) == name then return im.key end
	end
	return nil
end
local function rememberImbue(spell)
	local key = imbueKeyOf(spell)
	if not key or not db then return end
	C_Timer.After(0.5, function()
		local ok, mh = pcall(GetWeaponEnchantInfo)
		if not ok or issecret(mh) or not mh then return end -- the cast did not land on the main hand
		local saved = imbueSaved()
		if saved.last16 == key then return end
		saved.last16 = key
		if ns.RebuffRebuild then ns.RebuffRebuild() end -- "Last used" now names this imbue
	end)
end

---------------------------------------------------------------- the class's buffs
local entries = {} -- { def, k, cast, castIsBase, icon, names = { [aura name] = true }, ids, groupCast, groupName, groupIcon }
local function buildEntries()
	wipe(entries)
	wipe(knownCache)
	for _, def in ipairs(BUFFS[CLASS] or {}) do
		if def.items then
			-- a poison: the first one in the bags
			for _, item in ipairs(def.items) do
				if (C_Item.GetItemCount(item) or 0) > 0 then
					local n = C_Item.GetItemNameByID(item) or ("item:" .. item)
					entries[#entries + 1] = { def = def, k = #entries + 1, cast = n, item = item,
						icon = C_Item.GetItemIconByID(item), names = {}, ids = {} }
					break
				end
			end
		else
			local names, cast, icon = {}, nil, nil
			local ids = { def.id }
			for _, a in ipairs(def.alts or {}) do ids[#ids + 1] = a end
			for _, id in ipairs(ids) do
				local n = spellName(id)
				if n then
					names[n] = true
					if not cast and knows(id) then cast, icon = n, spellIcon(id) end
				end
			end
			if cast then
				local groupCast = def.group and knows(def.group) or nil
				local groupName = def.group and spellName(def.group)
				if groupName then names[groupName] = true end
				local all = {}
				for _, id in ipairs(ids) do all[#all + 1] = id end
				for _, base in ipairs({ def.id, def.group }) do
					for _, r in ipairs(RANKS[base] or {}) do all[#all + 1] = r[1] end
				end
				-- the ids the spell book has right now (Forever may use its own ids)
				for _, n in ipairs({ cast, groupCast }) do
					local ok, info = pcall(C_Spell.GetSpellInfo, n)
					if ok and info and info.spellID and not issecret(info.spellID) then all[#all + 1] = info.spellID end
				end
				local chosen
				if def.choose then
					chosen = {}
					-- per kind of player: the known blessings in order of preference, then the fallbacks
					for who, list in pairs(def.choose) do
						local pref, seen = {}, {}
						for _, ids2 in ipairs({ list, def.fallback or {} }) do
							for _, id in ipairs(ids2) do
								local n = knows(id)
								if n and not seen[n] then pref[#pref + 1], seen[n] = n, true end
							end
						end
						chosen[who] = pref
					end
				end
				local how
				if def.imbue then
					local n, ic
					n, ic, how = imbueFor(def.weapon)
					if n then cast, icon = n, ic end
				end
				entries[#entries + 1] = { def = def, k = #entries + 1, cast = cast, how = how,
					castIsBase = not def.imbue and (cast == spellName(def.id)), chosen = chosen,
					icon = icon, names = names, ids = all, groupCast = groupCast, groupName = groupName,
					groupIcon = groupCast and spellIcon(def.group) }
			end
		end
	end
end

local function isOn(def)
	local v = db.rebuffOn[def.id]
	if v == nil then v = def.on end
	return v
end

---------------------------------------------------------------- reading buffs
-- Same rule as the proc scan: never touch hidden data.
local function readAura(unit, index)
	local a = ns.AuraAt(unit, index, "HELPFUL") -- ProcFlare.lua: hidden index or failed read: false
	if not a then return a end
	if issecret(a.name) or issecret(a.expirationTime) then return false end
	return a
end

-- Battlegrounds: Forever hides every buff from addons there, even out of combat.
-- Then the only thing known is what you cast yourself: name -> { [entry index] = ends at }.
-- Buffs from other players cannot be seen there.
local memory = {}
local function retrySeconds() return (db and db.rebuffRetry or 3) * 60 end
local pending -- the button's last cast, watched for not landing: { target, k, at }
local lastButton -- the button's last cast, for "who got it": { key, spell, at }
local function shortName(n)
	if not n or issecret(n) or n == "" then return nil end
	return (n:match("^([^%-]+)")) or n
end
local function unitShort(unit)
	local ok, n = pcall(UnitName, unit)
	if not ok then return nil end
	return shortName(n)
end
-- Key for the memory: the name, or the unit token when the name is hidden.
local function keyOf(unit) return unitShort(unit) or unit end

local found = {}   -- entry index -> seconds left

-- Asks for one buff directly, by spell id (you) or by name (anyone). Forever may hide
-- the buff list in battlegrounds; these lookups can still answer.
local function lookupAura(unit, e)
	if (unit == "player") and C_UnitAuras.GetPlayerAuraBySpellID then
		for _, id in ipairs(e.ids) do
			local a = C_UnitAuras.GetPlayerAuraBySpellID(id)
			if a ~= nil then return a end
		end
	end
	if C_UnitAuras.GetAuraDataBySpellName then
		for n in pairs(e.names) do
			local a = C_UnitAuras.GetAuraDataBySpellName(unit, n, "HELPFUL")
			if a ~= nil then return a end
		end
	end
	return nil
end

local function leftOf(a, now)
	local exp = a.expirationTime
	if exp == nil or issecret(exp) then return huge end
	if exp == 0 then return huge end
	return exp - now
end

-- Weapon buffs (imbues, poisons): a temporary enchant on the slot. No weapon there, or
-- the game hides the answer: nothing to do.
local function hasWeapon(slot)
	local id = GetInventoryItemID("player", slot)
	if not id or issecret(id) then return false end
	local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(id)
	return classID == 2
end
local function weaponScan()
	local ok, mh, mhExp, _, _, oh, ohExp = pcall(GetWeaponEnchantInfo)
	for k, e in ipairs(entries) do
		local slot = e.def.weapon
		if slot then
			local has, exp = mh, mhExp
			if slot == 17 then has, exp = oh, ohExp end
			if not ok or issecret(has) or issecret(exp) or not hasWeapon(slot) then
				found[k] = huge
			elseif has then
				found[k] = (exp or 0) / 1000
			else
				found[k] = nil
			end
		end
	end
end

-- Fills found for one unit (and othersOf[unit]: blessings it has from other players).
-- Returns true when the buff list was hidden.
local othersOf = {}
local function scanUnit(unit, now)
	wipe(found)
	local others = othersOf[unit] or {}
	wipe(others)
	othersOf[unit] = others
	local hidden = false
	for i = 1, 40 do
		local a = readAura(unit, i)
		if a == nil then break end
		if a == false then
			hidden = true
		elseif type(a) == "table" then
			for k, e in ipairs(entries) do
				if a.name and e.names[a.name] then
					local src = a.sourceUnit
					-- "is this unit me?" can be secret too: then the blessing counts as yours
					local mine = e.def.own and readable(src) and UnitIsUnit(src --[[@as string]], "player")
					if e.def.own and readable(src) and readable(mine) and not mine then
						-- another paladin's blessing: not yours, but yours must be a different one
						others[a.name] = true
					else
						local left = leftOf(a, now)
						if not found[k] or left > found[k] then found[k] = left end
					end
				end
			end
		end
	end
	if unit == "player" then weaponScan() end
	if hidden then
		local mem = memory[keyOf(unit)]
		for k, e in ipairs(entries) do
			if not found[k] and not e.def.weapon then
				local ok, a = pcall(lookupAura, unit, e)
				if ok and a then
					local ok2, left = pcall(leftOf, a, now)
					found[k] = ok2 and left or huge
				elseif mem and mem[k] and mem[k] > now then
					found[k] = mem[k] - now
				end
			end
		end
	end
	return hidden
end

local function inRange(spell, unit)
	if (unit == "player") then return true end
	if C_Spell and C_Spell.IsSpellInRange then
		local ok, r = pcall(C_Spell.IsSpellInRange, spell, unit)
		if ok and not issecret(r) and r ~= nil then return r and true or false end
	end
	local ok, r, checked = pcall(UnitInRange, unit)
	if ok and clear(checked) and not issecret(r) then return r and true or false end
	return true -- unknown: try it; a cast that does not land skips the player for a while
end

local function canBuffRaw(unit)
	if not clear(UnitExists(unit)) then return false end
	local v = UnitIsConnected(unit)
	if readable(v) and not v then return false end
	v = UnitIsDeadOrGhost(unit)
	if readable(v) and v then return false end
	v = UnitCanAssist("player", unit)
	if readable(v) and not v then return false end
	v = UnitIsVisible(unit)
	if readable(v) and not v then return false end
	return true
end

local function canBuff(unit)
	local ok, r = pcall(canBuffRaw, unit)
	return ok and r
end

-- Your own raid index. In battlegrounds "is this unit me?" is hidden, so you are
-- always checked as "player" and your raid entry is left out.
local function ownRaidIndex()
	local ok, i = pcall(UnitInRaid, "player")
	if ok and readable(i) then return i end
	return nil
end

local function subgroupOf(unit)
	if unit == "player" and IsInRaid() then
		local own = ownRaidIndex()
		if own then unit = "raid" .. own else return 1 end
	end
	local i = unit:match("^raid(%d+)$")
	if i then
		local _, _, sub = GetRaidRosterInfo(tonumber(i) or 0)
		if issecret(sub) or not sub then return 1 end
		return sub
	end
	return 1
end

---------------------------------------------------------------- what to cast next
local units = {}
local function buildUnits()
	wipe(units)
	units[1] = "player"
	if IsInRaid() then
		local own = ownRaidIndex()
		local me = unitShort("player")
		for i = 1, GetNumGroupMembers() do
			local u = "raid" .. i
			if i ~= own and not (me and unitShort(u) == me) then units[#units + 1] = u end
		end
	elseif IsInGroup() then
		for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
	end
end

local function active()
	if not db or not db.rebuff or #entries == 0 then return false end
	local _, itype = IsInInstance()
	if itype == "pvp" or itype == "arena" then return db.rebuffBG end
	if IsInRaid() then return db.rebuffRaid end
	if IsInGroup() then return db.rebuffParty end
	return db.rebuffSolo
end

-- A tank: the group role Tank, or Main Tank in a raid. Hidden answers count as no.
local function isTank(unit)
	if UnitGroupRolesAssigned then
		local ok, role = pcall(UnitGroupRolesAssigned, unit)
		if ok and readable(role) and role == "TANK" then return true end
	end
	if GetPartyAssignment then
		local ok, mt = pcall(GetPartyAssignment, "MAINTANK", unit)
		if ok and readable(mt) and mt then return true end
	end
	return false
end

local missing = {}   -- entry index -> units missing it
local subCount = {}
local result = {}    -- spell, unit, icon, entry, total

-- The party with the most players missing e, when enough of them miss it to cast the
-- party version; nil otherwise.
local function partyFor(e, list)
	if not (e.groupCast and db.rebuffGroup and usableSpell(e.groupCast)) then return nil end
	wipe(subCount)
	local best, bestN = nil, 0
	for _, u in ipairs(list) do
		if rankFor(e.def.group, e.groupCast, u) then
			local g = subgroupOf(u)
			subCount[g] = (subCount[g] or 0) + 1
			if subCount[g] > bestN then best, bestN = g, subCount[g] end
		end
	end
	if bestN >= (db.rebuffGroupMin or 3) then return best end
	return nil
end

-- The first player in list in range: the party version on party `party`, or the
-- single version when party is nil. Returns spell, unit.
local function firstInRange(e, list, party)
	for _, u in ipairs(list) do
		local spell
		if party then
			spell = subgroupOf(u) == party and rankFor(e.def.group, e.groupCast, u)
		else
			spell = e.castIsBase and rankFor(e.def.id, e.cast, u) or e.cast
			if e.chosen then
				local who = "any"
				if u == "player" then
					who = "self"
				else
					local _, c = UnitClass(u)
					if c and not issecret(c) and e.chosen[c] then who = c end
				end
				local names = e.chosen[who] or e.chosen.any or {}
				local have = othersOf[u] or {}
				spell = nil
				for _, n in ipairs(names) do
					if not have[n] then spell = n break end
				end
			end
		end
		if spell and inRange(spell, u) then return spell, u end
	end
	return nil
end

local function evaluate()
	result.spell, result.unit, result.icon, result.entry, result.total = nil, nil, nil, nil, 0
	if not active() then return result end
	local now = GetTime()
	local limit = (db.rebuffMinutes or 2) * 60
	buildUnits()
	for k in ipairs(entries) do
		missing[k] = missing[k] or {}
		wipe(missing[k])
	end
	for _, unit in ipairs(units) do
		if canBuff(unit) then
			scanUnit(unit, now)
			local isPlayer = (unit == "player")
			local _, rawClass = UnitClass(unit)
			local uclass = (not issecret(rawClass)) and rawClass or nil
			for k, e in ipairs(entries) do
				if isOn(e.def) and (isPlayer or e.def.scope == "group")
					and not (e.def.manaOnly and NO_MANA[uclass])
					and (isPlayer or not e.def.tanksOnly or isTank(unit)) then
					local left = found[k]
					if left == nil or left < limit then
						local list = missing[k]
						list[#list + 1] = unit
					end
				end
			end
		end
	end

	local fallback
	for k, e in ipairs(entries) do
		local list = missing[k]
		if #list > 0 then
			result.total = result.total + #list
			if not result.spell then
				-- party version when enough of one party miss it, else the single one
				local spell, u, ic
				local best = partyFor(e, list)
				if best then spell, u = firstInRange(e, list, best); ic = e.groupIcon or e.icon end
				if not spell then spell, u = firstInRange(e, list); ic = e.icon end
				if spell then result.spell, result.unit, result.icon, result.entry = spell, u, ic, e end
				fallback = fallback or e
			end
		end
	end
	if not result.spell and fallback then result.icon, result.entry = fallback.icon, fallback end
	return result
end

---------------------------------------------------------------- the icon
local btn = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
btn:SetSize(40, 40)
-- HIGH, not MEDIUM (#27, Ben: hover only in small spots): the action bars and their container frames
-- are MEDIUM, so an icon placed on or next to them lost the mouse to them everywhere but the gaps
-- between their buttons. The whole 40 x 40 (times the size setting) takes the mouse; nothing drawn on
-- it (border, glow, count, name) is a frame of its own.
btn:SetFrameStrata("HIGH")
btn:SetHitRectInsets(0, 0, 0, 0)
btn:SetClampedToScreen(true)
btn:SetMovable(true)
btn:RegisterForClicks("AnyUp", "AnyDown")
btn:RegisterForDrag("LeftButton")
btn:Hide()

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local border = btn:CreateTexture(nil, "BACKGROUND")
border:SetPoint("TOPLEFT", -2, 2)
border:SetPoint("BOTTOMRIGHT", 2, -2)
border:SetColorTexture(unpack(ns.ACCENT))
local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
count:SetPoint("BOTTOMRIGHT", -2, 2)
local who = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
who:SetPoint("TOP", btn, "BOTTOM", 0, -3)

local pulse = btn:CreateAnimationGroup()
pulse:SetLooping("BOUNCE")
local fade = pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(1)
fade:SetToAlpha(0.55)
fade:SetDuration(0.8)

local function applyLayout()
	if not db or InCombatLockdown() then return end
	local s = (db.rebuffScale or 100) / 100
	btn:SetScale(s)
	btn:ClearAllPoints()
	-- rebuffPos is in UIParent units; point offsets count in the icon's own (scaled) units
	local p = db.rebuffPos
	if p then btn:SetPoint(p[1], UIParent, p[1], p[2] / s, p[3] / s) else btn:SetPoint("CENTER", UIParent, "CENTER", 0, -180) end
end

local function short(unit)
	local n = UnitName(unit)
	if not n or issecret(n) then return "" end
	if (unit == "player") then return L["you"] end
	return n
end

-- The logo look (ProcFlare.lua's SkinAlerts sets ns.T): a 1 px accent frame and a soft glow.
local skinned = false
local function skin()
	skinned = true
	local T = ns.T
	if not (T and ns.UI) then return end
	border:ClearAllPoints()
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	-- the theme's accent, with an accent colour of your own (Appearance > window look)
	border:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
	local glow = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
	glow:SetTexture(ns.UI:Art("ProcFlare") .. "glow")
	glow:SetBlendMode("ADD")
	glow:SetSize(84, 84)
	glow:SetPoint("CENTER")
	glow:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.5)
	who:SetTextColor(T.text[1], T.text[2], T.text[3])
end

-- A full check reads every group member's buff list: in a 40-player raid or battleground at most
-- one every CHECK_GAP seconds from buff changes and the ticker (Ben, #9). The button's own clicks
-- (PreClick, PostClick) still check at once.
local CHECK_GAP = 0.5
local lastDraw = -CHECK_GAP
-- Move mode (ProcFlare's "Move icons", ns.RebuffMove): the icon shows at its spot with a dimmed
-- placeholder, can be dragged without Shift and never casts. Out of combat only (secure button).
local moveMode = false
local function drawPlaceholder()
	local e = entries[1]
	icon:SetTexture((e and e.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
	icon:SetDesaturated(true)
	border:Show()
	count:SetText("")
	who:SetText(L["Rebuff: drag to move"])
	pulse:Stop()
	btn:SetAlpha(0.7)
	btn:Show()
end
local function draw()
	if InCombatLockdown() then return end
	if not skinned then skin() end
	if moveMode and db.rebuff then
		drawPlaceholder()
		return
	end
	btn:SetAlpha(1)
	lastDraw = GetTime()
	local r = evaluate()
	if r.total == 0 or not r.entry then
		pulse:Stop()
		btn:Hide()
		return
	end
	icon:SetTexture(r.icon)
	icon:SetDesaturated(not r.spell)
	border:SetShown(r.spell and true or false)
	count:SetText(r.total > 1 and tostring(r.total) or "")
	who:SetText(r.spell and short(r.unit) or L["out of range"])
	if not btn:IsShown() then
		btn:Show()
		pulse:Play()
	end
end

-- Attributes are set right before each click, so the click always hits the current
-- next buff. Out of combat only: the game locks secure buttons in combat.
btn:SetScript("PreClick", function(self)
	if InCombatLockdown() then return end
	if moveMode then
		self:SetAttribute("type", nil) -- a click while moving casts nothing
		return
	end
	-- key down and key up of one press hit the same target: the second half keeps it,
	-- so a buff is never watched twice or marked as failed by mistake
	if lastButton and GetTime() - lastButton.at < 0.5 then return end
	self:SetAttribute("type", nil)
	if IsShiftKeyDown() then return end
	local r = evaluate()
	if r.spell then
		lastButton = { key = keyOf(r.unit), spell = r.spell, at = GetTime() }
		if r.entry.item then
			-- a poison: use it, then the weapon slot
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", "/use item:" .. r.entry.item .. "\n/use " .. r.entry.def.weapon)
			return
		end
		self:SetAttribute("type", "spell")
		self:SetAttribute("spell", r.spell)
		self:SetAttribute("unit", r.unit)
		-- watch whether it lands; not while the global cooldown or a lack of mana stops it anyway
		local gcd = false
		if C_Spell and C_Spell.GetSpellCooldown then
			local ok, cd = pcall(C_Spell.GetSpellCooldown, 61304)
			if ok and cd and not issecret(cd.duration) and cd.duration and cd.duration > 0 then gcd = true end
		end
		if not gcd and usableSpell(r.spell) and not (UnitCastingInfo and clear(UnitCastingInfo("player"))) then
			pending = { target = keyOf(r.unit), k = r.entry.k, at = GetTime() }
		end
	end
end)
btn:SetScript("PostClick", function()
	local p = pending
	C_Timer.After(1.5, function()
		-- no success for the button's cast: the buff did not land, skip that player for now
		if p and pending == p then
			pending = nil
			memory[p.target] = memory[p.target] or {}
			memory[p.target][p.k] = GetTime() + retrySeconds()
		end
		draw()
	end)
	C_Timer.After(0.3, draw)
end)

btn:SetScript("OnDragStart", function(self)
	if (moveMode or IsShiftKeyDown()) and not InCombatLockdown() then self:StartMoving() end
end)
-- the icon's centre as an offset from the screen's centre, in UIParent units
local function savePos(self)
	local x, y = self:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local s = self:GetScale()
	db.rebuffPos = { "CENTER", x * s - ux, y * s - uy }
	applyLayout()
end

btn:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	-- with Edit Mode's Snap on it snaps like in Edit Mode (grid, screen, other frames)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.Snap and not InCombatLockdown() then UI:Snap(self) end
	savePos(self)
end)

btn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(L["ProcFlare Rebuff"])
	if moveMode then
		GameTooltip:AddLine(L["Drag to move. Click Done (or \"Done moving\" in the window) when finished."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
		return
	end
	local r = evaluate()
	if r.spell then
		local label = tostring(r.spell)
		if type(r.spell) == "number" then
			label = spellName(r.spell) or label
			local sub = C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(r.spell)
			if sub and sub ~= "" and not issecret(sub) then label = label .. " (" .. sub .. ")" end
		end
		GameTooltip:AddLine(format(L["Next: %s on %s"], label, short(r.unit)), 1, 1, 1)
	end
	for k, e in ipairs(entries) do
		local n = missing[k] and #missing[k] or 0
		if n > 0 then GameTooltip:AddDoubleLine(e.cast, format(L["%s missing"], n), 0.8, 0.8, 0.8, 1, 0.5, 0.3) end
	end
	for _, e in ipairs(entries) do
		if e.def.imbue and e.how and hasWeapon(e.def.weapon) then
			GameTooltip:AddDoubleLine(format(L["Main hand: %s"], e.cast), e.how,
				0.8, 0.8, 0.8, 0.55, 0.59, 0.65)
		end
	end
	GameTooltip:AddLine(L["Click or key: cast. Shift-drag: move."], 0.55, 0.59, 0.65)
	GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

---------------------------------------------------------------- updates
local queued = false
local function flush()
	local wait = lastDraw + CHECK_GAP - GetTime()
	if wait > 0 then
		C_Timer.After(wait, flush)
		return
	end
	queued = false
	draw()
end
local function queue()
	if queued then return end
	queued = true
	C_Timer.After(CHECK_GAP, flush)
end

-- Dead players lose their buffs: forget what was cast on them. Runs in combat too.
local function sweepDead()
	if not next(memory) then return end
	buildUnits()
	for _, u in ipairs(units) do
		local ok, dead = pcall(UnitIsDeadOrGhost, u)
		if ok and not issecret(dead) and dead then memory[keyOf(u)] = nil end
	end
end

local ticker
local function startTicker()
	if ticker then return end
	ticker = C_Timer.NewTicker(1, function()
		pcall(sweepDead)
		if InCombatLockdown() then return end
		if (active() or btn:IsShown()) and GetTime() - lastDraw >= CHECK_GAP then draw() end
	end)
end

-- Your own buff casts, to know who has what while buffs are hidden.
local sent = {} -- cast GUID -> target name
local lastSent = { at = 0 } -- the latest cast: target, spell, time
-- A buff that did not land (e.g. "a more powerful spell is already active": the target
-- has it from someone else) skips that player for a few minutes; time left is unknown.

local function remember(targetName, spellID, forceDur)
	local name = type(spellID) == "string" and spellID or spellName(spellID)
	if not name then return end
	local now = GetTime()
	for k, e in ipairs(entries) do
		if e.names[name] then
			local isGroup = name == e.groupName
			local dur = forceDur or (isGroup and (e.def.gdur or e.def.dur) or e.def.dur or 1800)
			local target = targetName or keyOf("player")
			if e.def.scope == "self" then target = keyOf("player") end
			local list = { target }
			if isGroup then
				-- the party version reaches the target's whole party
				buildUnits()
				local tg
				for _, u in ipairs(units) do if keyOf(u) == target then tg = subgroupOf(u) end end
				if tg then
					for _, u in ipairs(units) do
						if subgroupOf(u) == tg then list[#list + 1] = keyOf(u) end
					end
				end
			end
			for _, n in ipairs(list) do
				memory[n] = memory[n] or {}
				memory[n][k] = now + dur
			end
			return
		end
	end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit, a2, a3, a4)
	if event == "UNIT_SPELLCAST_SENT" then
		-- unit, target name, cast GUID, spell id
		if unit == "player" and a3 and not issecret(a3) then
			sent[a3] = shortName(a2) or false
			if a4 and not issecret(a4) then
				lastSent.target, lastSent.spell, lastSent.at = shortName(a2), a4, GetTime()
			end
		end
		return
	elseif event == "UI_ERROR_MESSAGE" then
		-- errorType, message
		local msg = a2
		if msg and not issecret(msg) and SPELL_FAILED_AURA_BOUNCED and msg == SPELL_FAILED_AURA_BOUNCED
			and lastSent.spell and GetTime() - lastSent.at < 2 then
			remember(lastSent.target, lastSent.spell, retrySeconds())
			lastSent.spell = nil
			queue()
		end
		return
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- unit, cast GUID, spell id
		if unit ~= "player" then return end
		local spell = readable(a3) and a3 or nil
		local target
		if readable(a2) then
			target = sent[a2] or nil
			sent[a2] = nil
		end
		-- a cast from the button: its target is known even when the game hides names
		if lastButton and GetTime() - lastButton.at < 3 then
			target = lastButton.key
			spell = spell or lastButton.spell
			lastButton = nil
		elseif not spell and lastSent.spell and GetTime() - lastSent.at < 3 then
			-- cast by hand while the game hides the spell id here: take it from the start of the cast
			spell, target = lastSent.spell, target or lastSent.target
		end
		pending = nil
		if spell then remember(target, spell) end
		if CLASS == "SHAMAN" and readable(a3) then rememberImbue(a3) end
		queue()
		return
	elseif event == "PLAYER_DEAD" or event == "PLAYER_UNGHOST" or event == "PLAYER_ALIVE" then
		memory[keyOf("player")] = nil
		queue()
		return
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- fires right before the lock, so the icon can still be hidden
		if not InCombatLockdown() then
			btn:StopMovingOrSizing() -- a drag in move mode ends here; the spot stays as it was
			btn:SetAttribute("type", nil)
			pulse:Stop()
			btn:Hide()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- size and place wait for the end of combat (a /reload or a settings change in combat)
		applyLayout()
		queue()
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- unit = isInitialLogin, a2 = isReloadingUi: a reload keeps what is known
		if not a2 then wipe(memory) end -- new battleground or zone: nothing known
		wipe(sent) -- casts that never succeeded
		buildEntries()
		queue()
	elseif event == "BAG_UPDATE_DELAYED" then
		if CLASS ~= "ROGUE" and CLASS ~= "WARLOCK" then return end
		buildEntries()
		queue()
	elseif event == "UNIT_INVENTORY_CHANGED" then
		if unit ~= "player" or InCombatLockdown() then return end
		queue()
	elseif event == "SPELLS_CHANGED" then
		buildEntries()
		queue()
	elseif event == "UNIT_AURA" then
		-- fires for every unit (nameplates, target ...); only you and your group count,
		-- and in combat the icon stays as it is (PLAYER_REGEN_ENABLED redraws)
		if InCombatLockdown() or not (unit == "player" or unit:find("^party%d") or unit:find("^raid%d")) then return end
		queue()
	else
		queue()
	end
end)

function ns.RebuffInit(saved, prefix)
	db, PREFIX = saved, prefix
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	db.rebuffOn = db.rebuffOn or {}
	-- #30 had an off-hand imbue entry (id 8024) and choice; shamans in Forever cannot dual wield
	db.rebuffOn[8024] = nil
	if type(db.rebuffImbue) == "table" then
		for _, c in pairs(db.rebuffImbue) do
			if type(c) == "table" then c[17], c.last17 = nil, nil end
		end
	end
	-- what you cast survives /reload (GetTime keeps running); old entries are dropped
	db.rebuffMemory = db.rebuffMemory or {}
	memory = db.rebuffMemory
	local now = GetTime()
	for n, m in pairs(memory) do
		for k, t in pairs(m) do if t <= now then m[k] = nil end end
		if not next(m) then memory[n] = nil end
	end
	buildEntries()
	applyLayout()
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA",
		"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UNIT_AURA", "LEARNED_SPELL_IN_TAB",
		"PLAYER_DEAD", "PLAYER_UNGHOST", "PLAYER_ALIVE", "UI_ERROR_MESSAGE", "BAG_UPDATE_DELAYED",
		"UNIT_INVENTORY_CHANGED" }) do
		pcall(events.RegisterEvent, events, e)
	end
	pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SENT", "player")
	pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
	startTicker()
end

function ns.RebuffDebug()
	local p = PREFIX or "ProcFlare: "
	local _, itype = IsInInstance()
	print(p .. format("rebuff=%s active=%s instance=%s raid=%s group=%s combat=%s buffs=%d",
		tostring(db.rebuff), tostring(active()), tostring(itype), tostring(IsInRaid()), tostring(IsInGroup()),
		tostring(InCombatLockdown()), #entries))
	for _, e in ipairs(entries) do
		print(p .. format("  %s: on=%s group=%s", tostring(e.cast), tostring(isOn(e.def)), tostring(e.groupCast)))
	end
	local now = GetTime()
	local hiddenUnits, okUnits = 0, 0
	buildUnits()
	for _, unit in ipairs(units) do
		if canBuff(unit) then
			okUnits = okUnits + 1
			local hidden = scanUnit(unit, now)
			if hidden then hiddenUnits = hiddenUnits + 1 end
			if (unit == "player") then
				for k, e in ipairs(entries) do
					print(p .. format("  you, %s: hidden=%s left=%s", tostring(e.cast), tostring(hidden),
						found[k] and (found[k] == huge and "no end" or format("%.0fs", found[k])) or "missing"))
				end
			end
		end
	end
	print(p .. format("  units=%d buffable=%d hidden lists=%d", #units, okUnits, hiddenUnits))
	-- your own buff list, raw
	for i = 1, 40 do
		local secretIdx = "?"
		if C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret then
			local ok, h = pcall(C_Secrets.ShouldUnitAuraIndexBeSecret, "player", i, "HELPFUL")
			secretIdx = ok and tostring(h) or "err"
		end
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok then print(p .. format("  #%d secret=%s read error", i, secretIdx)); break end
		if a == nil then print(p .. format("  #%d end of list", i)); break end
		local name = issecret(a.name) and "<hidden>" or tostring(a.name)
		local id = issecret(a.spellId) and "<hidden>" or tostring(a.spellId)
		local exp = issecret(a.expirationTime) and "<hidden>" or tostring(a.expirationTime)
		print(p .. format("  #%d secret=%s %s id=%s exp=%s", i, secretIdx, name, id, exp))
	end
	-- direct lookups per buff
	for _, e in ipairs(entries) do
		local hits = {}
		for _, id in ipairs(e.ids) do
			local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
			if not ok then hits[#hits + 1] = id .. ":err" elseif a ~= nil then hits[#hits + 1] = id .. ":YES" end
		end
		local byName = "n/a"
		if C_UnitAuras.GetAuraDataBySpellName then
			for n in pairs(e.names) do
				local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", n, "HELPFUL")
				byName = (byName == "n/a" and "" or byName .. ", ") .. n .. "=" .. (not ok and "err" or (a ~= nil and "YES" or "no"))
			end
		end
		local idList = {}
		for _, id in ipairs(e.ids) do idList[#idList + 1] = tostring(id) end
		print(p .. format("  %s ids=%s byId=%s byName=%s", tostring(e.cast), table.concat(idList, ","),
			#hits > 0 and table.concat(hits, ",") or "none", byName))
	end
	local r = evaluate()
	print(p .. format("  next=%s on %s, missing total=%d", tostring(r.spell), tostring(r.unit), r.total or 0))
end

function ns.RebuffRefresh()
	applyLayout()
	queue()
end

-- Fresh entries plus a redraw (a shaman's "Last used" imbue changed).
function ns.RebuffRebuild()
	buildEntries()
	queue()
end

-- Move mode on or off (from ProcFlare's setMoving). In combat the icon stays hidden; the end of
-- combat redraws it (PLAYER_REGEN_ENABLED).
function ns.RebuffMove(on)
	moveMode = on and true or false
	if not db or InCombatLockdown() then return end
	if moveMode then btn:SetAttribute("type", nil) end
	draw()
end

-- The game's Edit Mode: the icon shows as in move mode (ProcFlare's EditModeInit turns move mode
-- on), also with no buff missing, and is placed with BencepoUI's mover. Out of combat only.
function ns.RebuffEditMode()
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if not (UI and UI.EditMode) then return end
	UI:EditMode(btn, { addon = "ProcFlare", label = L["ProcFlare rebuff"], theme = ns.T,
		onEnter = function() return db.rebuff and true or false end,
		onMoved = savePos,
		sliders = { { L["Icon size"], 50, 200, 10, function() return db.rebuffScale or 100 end,
			function(v)
				db.rebuffScale = v
				applyLayout()
				if ns.win then ns.win:Refresh() end
			end, function(v) return v .. " %" end, L["Size of the rebuff icon in percent."] } } })
end

function ns.RebuffToggle()
	db.rebuff = not db.rebuff
	ns.RebuffRefresh()
	print((PREFIX or "ProcFlare: ") .. (db.rebuff and L["rebuff icon on"] or L["rebuff icon off"]))
end

---------------------------------------------------------------- options
function ns.RebuffOptions(window, LX, R)
	-- a collapsible section; its height follows the class's buffs (set at the end)
	local win = window:Section("rebuff", L["Rebuff (out of combat)"], 200, "refresh")
	local y = 16
	local function get(key) return function() return db[key] end end
	local function set(key) return function(v) db[key] = v; ns.RebuffRefresh() end end
	local function opt(key) return get(key), set(key) end
	win:Check(LX, y - 24, L["Rebuff icon"], L["One icon for your missing class buffs on you and your group. Click it or press its key: casts the next missing buff on the next player. Hidden in combat."], opt("rebuff"))
	win:Check(R, y - 24, L["Use party spells"], L["Casts the party version (Gift of the Wild, Prayer of Fortitude, Arcane Brilliance) when enough of one party miss the buff and you have the reagent."], opt("rebuffGroup"))
	win:Check(LX, y - 48, L["In battlegrounds"], L["Active in battlegrounds."], opt("rebuffBG"))
	win:Check(R, y - 48, L["In raids"], L["Active in raids."], opt("rebuffRaid"))
	win:Check(LX, y - 72, L["In parties"], L["Active in a party."], opt("rebuffParty"))
	win:Check(R, y - 72, L["Solo"], L["Active when you are alone: only your own buffs."], opt("rebuffSolo"))
	win:Slider(LX, y - 104, L["Rebuff below"], 0, 10, 1, get("rebuffMinutes"), set("rebuffMinutes"),
		L["A buff with less time left counts as missing."], 170, function(v) return format(L["%s min"], v) end)
	win:Slider(R, y - 104, L["Party spell from"], 2, 5, 1, get("rebuffGroupMin"), set("rebuffGroupMin"),
		L["How many players of one party must miss the buff before the party version is cast."], 170,
		function(v) return format(L["%s missing"], v) end)
	win:Slider(LX, y - 144, L["Icon size"], 50, 200, 10, get("rebuffScale"), set("rebuffScale"), L["Size of the rebuff icon in percent."], 170,
		function(v) return v .. " %" end)
	win:Slider(R, y - 144, L["Retry after"], 1, 10, 1, get("rebuffRetry"), set("rebuffRetry"),
		L["A buff that did not land (e.g. a stronger one from another player is up) skips that player for this long. Deaths reset it at once."], 170, function(v) return format(L["%s min"], v) end)

	-- the class's buffs, two per row
	local defs = BUFFS[CLASS] or {}
	local row = y - 184
	for i, def in ipairs(defs) do
		local x = (i % 2 == 1) and LX or R
		local name = def.label or spellName(def.id) or format(L["Spell %s"], tostring(def.id))
		local scope = def.tanksOnly and L["you and the tanks of your group"] or (def.scope == "group" and L["you and your group"] or L["only you"])
		win:Check(x, row, name, format(L["Check %s (%s)."], name, scope),
			function() return isOn(def) end,
			function(v) db.rebuffOn[def.id] = v; ns.RebuffRefresh() end)
		if i % 2 == 0 then row = row - 24 end
	end
	if #defs % 2 == 1 then row = row - 24 end
	-- shaman: which imbue the main hand gets (#30)
	if CLASS == "SHAMAN" then
		local function items()
			local list = { { "AUTO", L["Automatic (learned last)"] }, { "LAST", L["Last used"] } }
			for _, im in ipairs(IMBUES) do list[#list + 1] = { im.key, spellName(im.ranks[1][1]) or im.key } end
			return list
		end
		win:Dropdown(LX, row - 4, L["Imbue main hand"], 200, items,
			function() return imbueSaved()[16] or "AUTO" end,
			function(v)
				imbueSaved()[16] = v
				buildEntries()
				ns.RebuffRefresh()
			end, L["Automatic: the imbue whose highest rank you learned last. Last used: the one you put on your weapon yourself. A choice you have not learned yet works like Automatic. An imbue already on the weapon is never replaced."])
		row = row - 52
	end
	if #defs == 0 then
		win:Text(LX, row, L["Your class has no buffs to keep up."], 488)
		row = row - 24
	end
	-- shows the icon (also with nothing missing) to drag it, together with the proc icons
	-- the same move mode as the "Move icons" tile on the Alerts page, so it has the same name (menu audit)
	local move = win:Button(L["Move icons"], 130, function() if ns.ToggleMove then ns.ToggleMove() end end,
		L["Moves every ProcFlare frame, like the tile on the Alerts page: the rebuff icon (with \"Rebuff icon\" on, also when no buff is missing), the proc icons and the consumables bar. Out of combat only."])
	move:SetPoint("TOPLEFT", LX, row - 6)
	window:OnRefresh(function() move:SetText(moveMode and L["Done moving"] or L["Move icons"]) end)
	win:Text(LX, row - 40, format(L["Key: Key Bindings > ProcFlare. Macro: /click %s. Shift-drag the icon to move it."], BUTTON), 488)
	win.h = -(row - 64)
	win:Relayout()
end
