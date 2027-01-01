-- ProcFlare: Consumables profiles
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Profiles for the consumables warnings and bar (#27, part 3; Ben 1a to 4a): a profile holds their
-- settings, places and colours (the keys in ns.consKeys), nothing of the proc alerts or Rebuff.
-- Per character (Ben, Dec 25): every character has a profile of its own, named after it ("Name-Realm").
-- On its first login with this version (db.consOwnMade[char] not set) a character without a mapping, or
-- mapped to "Default" or to a profile that is gone, gets a copy of the profile it used ("Default") as its
-- own. A character the player put on another named profile keeps it: such shared profiles still work, and
-- the Profiles page can switch to them, copy them or go back to the character's own profile.
-- The items chosen in the bar's picker and your own slots stay with the character (db.consBarChars).
--
-- The live settings stay where the warnings and the bar read them (db.cons...). The profile is loaded
-- into them at login and on a switch, and saved from them at logout and before a switch.
--
-- Export and import: a line of text, "PFC1;" then key=value pairs. Only known keys with the type of
-- their default are taken; nothing is run.

local _, ns = ...
local L = ns.L
local format = string.format
local ipairs, pairs, tonumber, tostring, type = ipairs, pairs, tonumber, tostring, type
local tsort, tconcat = table.sort, table.concat

local DEFAULT = "Default"
-- the choices a text setting may take (anything else in an import is left out)
local ENUMS = {
	consRole = { auto = true, TANK = true, HEALER = true, MELEE = true, CASTER = true },
	consBarDir = { RIGHT = true, LEFT = true, DOWN = true, UP = true },
	consBarShow = { ALWAYS = true, COMBAT = true, NOCOMBAT = true },
	consBarPicker = { AUTO = true, ABOVE = true, BELOW = true, RIGHT = true, LEFT = true },
}
local PREFIX_EXPORT = "PFC1;"
local db, PREFIX

-- On Forever GetRealmName() is empty: the key ends in "-", the text shown leaves that out.
local function shown(name)
	if name == "Default" then return L["Default"] end
	return (name:gsub("%-$", ""))
end
local function charKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end

local function copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for i, x in ipairs(v) do t[i] = x end
	return t
end

local function current()
	return db.consProfileOf[charKey()] or DEFAULT
end

local function copyProfile(from)
	local p = {}
	for k, v in pairs(db.consProfiles[from] or {}) do p[k] = copy(v) end
	return p
end

-- live settings -> the profile, and back
local function save(name)
	local p = {}
	for k in pairs(ns.consKeys) do p[k] = copy(db[k]) end
	db.consProfiles[name] = p
end
local function load(name)
	local p = db.consProfiles[name] or {}
	for k in pairs(ns.consKeys) do db[k] = copy(p[k]) end
end
-- for Share.lua: the live settings into the current profile before an export
function ns.ConsProfileSave()
	if db and db.consProfiles and db.consProfileOf then save(current()) end
end

function ns.ConsProfilesInit(saved, prefix)
	db, PREFIX = saved, prefix
	db.consProfiles = db.consProfiles or {}
	db.consProfileOf = db.consProfileOf or {}
	-- profiles saved with the watcher row (before Ben's option A): once each (Consumables.lua)
	if ns.ConsMigrate then
		for _, p in pairs(db.consProfiles) do ns.ConsMigrate(p) end
	end
	db.consOwnMade = type(db.consOwnMade) == "table" and db.consOwnMade or {}
	-- the first time: the settings as they are become "Default"
	if not db.consProfiles[DEFAULT] then save(DEFAULT) end
	local me = charKey()
	local name = current()
	if not db.consProfiles[name] then name = DEFAULT end
	-- once per character: a profile of its own, a copy of the one it used, unless it was put on a
	-- named profile on purpose
	if not db.consOwnMade[me] then
		if name == DEFAULT or name == me then
			if not db.consProfiles[me] then db.consProfiles[me] = copyProfile(name) end
			name = me
		end
		db.consOwnMade[me] = true
	end
	db.consProfileOf[me] = name
	load(name)
	if not ns.consLogout then
		ns.consLogout = CreateFrame("Frame")
		ns.consLogout:RegisterEvent("PLAYER_LOGOUT")
		ns.consLogout:SetScript("OnEvent", function() save(current()) end)
	end
end

-- the defaults of the watcher and the bar fill what a loaded profile does not hold
local function apply()
	if ns.ConsRefresh then ns.ConsRefresh() end
	if ns.ConsBarRefresh then ns.ConsBarRefresh() end
	if ns.win then ns.win:Refresh() end
end
local function reloadDefaults()
	-- ConsInit and ConsBarInit fill missing keys; run them again only for the defaults
	if ns.ConsDefaults then ns.ConsDefaults() end
	if ns.ConsBarDefaults then ns.ConsBarDefaults() end
end

local function switch(name)
	if InCombatLockdown() then
		print((PREFIX or "ProcFlare: ") .. L["profiles change only out of combat."])
		return false
	end
	save(current())
	db.consProfileOf[charKey()] = name
	load(name)
	reloadDefaults()
	apply()
	return true
end

local function names()
	local list = {}
	for name in pairs(db.consProfiles) do list[#list + 1] = name end
	tsort(list, function(a, b)
		if a == DEFAULT or b == DEFAULT then return a == DEFAULT end
		return a:lower() < b:lower()
	end)
	return list
end

-- back to this character's own profile; made as a copy of the current one when it is missing
local function useOwn()
	local me = charKey()
	if current() == me then return true end
	if not db.consProfiles[me] then
		save(current())
		db.consProfiles[me] = copyProfile(current())
	end
	return switch(me)
end

-- The new-character offer (Share.lua): a character's own profile is copied into this character's own
-- one; a shared named profile is used as it is.
function ns.ConsProfileAdopt(name, owner)
	if type(name) ~= "string" or not db or not db.consProfiles[name] then return false end
	local me = charKey()
	if name == owner or name == DEFAULT then
		if InCombatLockdown() then return false end
		save(current())
		db.consProfiles[me] = copyProfile(name)
		db.consProfileOf[me] = me
		load(me)
		reloadDefaults()
		apply()
		return true
	end
	return switch(name)
end
ns.ConsProfileSwitch, ns.ConsProfileOwn = switch, useOwn

local function cleanName(text)
	local name = type(text) == "string" and text:gsub("[;=|]", ""):match("^%s*(.-)%s*$") or ""
	if #name > 32 then name = name:sub(1, 32) end
	return name
end

-- a name not taken yet: "Imported", "Imported 2" ...
local function freeName(base)
	local name, n = base, 1
	while db.consProfiles[name] do
		n = n + 1
		name = base .. " " .. n
	end
	return name
end

---------------------------------------------------------------- export and import
local function encode(v)
	local t = type(v)
	if t == "boolean" then return v and "b1" or "b0" end
	if t == "number" then return "n" .. tostring(v) end
	if t == "string" then return "s" .. v:gsub("[;=|]", "") end
	if t == "table" then
		local parts = {}
		for i, x in ipairs(v) do
			if type(x) ~= "number" then return nil end
			parts[i] = format("%.4g", x)
		end
		return "t" .. tconcat(parts, ",")
	end
	return nil
end

local function decode(s)
	local t, rest = s:sub(1, 1), s:sub(2)
	if t == "b" then
		if rest == "1" then return true elseif rest == "0" then return false end
	elseif t == "n" then
		local n = tonumber(rest)
		if n and n == n and n > -1e6 and n < 1e6 then return n end
	elseif t == "s" then
		if #rest <= 32 then return rest end
	elseif t == "t" then
		local list = {}
		for x in rest:gmatch("[^,]+") do
			local n = tonumber(x)
			if not n or n ~= n or n <= -1e6 or n >= 1e6 then return nil end
			list[#list + 1] = n
		end
		if #list >= 2 and #list <= 4 then return list end
	end
	return nil
end

local function exportString()
	save(current())
	local p = db.consProfiles[current()]
	local keys = {}
	for k in pairs(p) do keys[#keys + 1] = k end
	tsort(keys)
	local parts = {}
	for _, k in ipairs(keys) do
		local e = encode(p[k])
		if e then parts[#parts + 1] = k .. "=" .. e end
	end
	return PREFIX_EXPORT .. tconcat(parts, ";")
end

-- A pasted line -> a profile table, or nil and why not. Values must match the type of the live setting.
local function importString(text)
	if type(text) ~= "string" then return nil, L["nothing pasted"] end
	text = text:gsub("%s", "")
	if text:sub(1, #PREFIX_EXPORT) ~= PREFIX_EXPORT then return nil, L["not a ProcFlare consumables profile"] end
	local p, n = {}, 0
	for pair in text:sub(#PREFIX_EXPORT + 1):gmatch("[^;]+") do
		local k, v = pair:match("^([%w_]+)=(.+)$")
		if k and ns.consKeys[k] then
			local value = decode(v)
			local want = db[k] ~= nil and type(db[k]) or "table" -- unset: a place or a colour
			if value ~= nil and type(value) == want and not (ENUMS[k] and not ENUMS[k][value]) then
				p[k] = value
				n = n + 1
			end
		end
	end
	if n == 0 then return nil, L["no settings found"] end
	return p
end

---------------------------------------------------------------- settings
function ns.ConsProfileOptions(win, LX, R)
	local UI, T = ns.UI or (LibStub and LibStub("BencepoUI-1.0", true)), ns.T
	local sec = win:Section("consprofiles", L["Consumables profiles"], 160, "layers")
	sec:Dropdown(LX, -6, L["Profile"], 200, function()
		local items = {}
		local me = charKey()
		for _, name in ipairs(names()) do
			items[#items + 1] = { name, name == me and format(L["%s (own)"], shown(name)) or shown(name) }
		end
		return items
	end, current, function(name) switch(name) end,
		L["The settings of the consumables warnings and bar this character uses. Each character has its own profile, named after it; pick another one to share it. Items you chose in the bar's picker and your own slots stay with the character."])
	local function ask(o)
		if UI and UI.Confirm then UI:Confirm(T, o) end
	end
	local new = sec:Button(L["New"], 90, function()
		ask({ title = "ProcFlare", text = L["Name of the new profile (a copy of the current one):"], key = "procflare-profile",
			accept = L["Create"], edit = { default = freeName(L["Profile"]), max = 32 },
			onAccept = function(_, text)
				local name = cleanName(text)
				if name == "" or db.consProfiles[name] then
					print((PREFIX or "ProcFlare: ") .. L["that name is empty or taken."])
					return
				end
				save(current())
				db.consProfiles[name] = {}
				for k, v in pairs(db.consProfiles[current()]) do db.consProfiles[name][k] = copy(v) end
				switch(name)
			end })
	end, L["A new profile, starting as a copy of the current one."], "layers")
	new:SetPoint("TOPLEFT", R, -8)
	local del = sec:Button(L["Delete"], 90, function()
		local name = current()
		if name == DEFAULT or name == charKey() or db.consOwnMade[name] then
			print((PREFIX or "ProcFlare: ") .. L["\"Default\" and a character's own profile cannot be deleted."])
			return
		end
		ask({ title = "ProcFlare", text = L["Delete the profile \"%s\"? Characters using it go back to their own profile."],
			args = { name }, key = "procflare-profile", accept = L["Delete"],
			onAccept = function()
				if not useOwn() then return end
				db.consProfiles[name] = nil
				for char, p in pairs(db.consProfileOf) do
					if p == name then
						-- their own profile, or a new copy of "Default" at their next login
						if db.consProfiles[char] then db.consProfileOf[char] = char
						else db.consProfileOf[char], db.consOwnMade[char] = nil, nil end
					end
				end
				if ns.win then ns.win:Refresh() end
			end })
	end, L["Deletes the current profile (not \"Default\" and not the character's own)."], "trash")
	del:SetPoint("TOPLEFT", R + 100, -8)
	local exp = sec:Button(L["Export"], 110, function()
		ask({ title = "ProcFlare", text = L["Copy this line (Ctrl+C) and share it:"], key = "procflare-profile",
			accept = L["Done"], edit = { default = exportString() } })
	end, L["The current profile as a line of text, to share or keep."], "export")
	exp:SetPoint("TOPLEFT", LX, -56)
	local imp = sec:Button(L["Import"], 110, function()
		ask({ title = "ProcFlare", text = L["Paste a profile line (Ctrl+V). It becomes a new profile."], key = "procflare-profile",
			accept = L["Import"], edit = { default = "" },
			onAccept = function(_, text)
				local p, why = importString(text)
				if not p then
					print((PREFIX or "ProcFlare: ") .. format(L["import failed: %s."], why))
					return
				end
				local name = freeName(L["Imported"])
				db.consProfiles[name] = p
				if switch(name) then print((PREFIX or "ProcFlare: ") .. format(L["imported as \"%s\"."], name)) end
			end })
	end, L["A profile someone shared with you, as a new profile."], "copy")
	imp:SetPoint("TOPLEFT", LX + 120, -56)
	local own = sec:Button(L["Use own"], 110, function() useOwn() end,
		L["Back to this character's own profile (a copy of the current one if it has none)."], "reset")
	own:SetPoint("TOPLEFT", R, -56)
	local who = sec:Text(LX, -104, "", 420)
	local function showWho()
		local name, me = current(), charKey()
		who:SetText(format(L["This character: %s  |  Profile: %s"], shown(me), name == me and L["own"] or format(L["\"%s\" (shared)"], shown(name))))
	end
	showWho()
	if win.OnRefresh then win:OnRefresh(showWho) end
	sec:Text(LX, -128, L["Proc alerts and Rebuff keep their own settings."], 420)
end
