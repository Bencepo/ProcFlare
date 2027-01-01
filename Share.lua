-- ProcFlare: the shared windows of BencepoUI 33 (Report a bug, What's new, settings strings and the
-- import offer on new characters). Copyright (c) 2026 Bencepo. All rights reserved.
local ADDON, ns = ...
local L = ns.L

-- What a settings string leaves out: histories, caches, positions, debug flags and what is kept per
-- character name (that part moves with the new-character offer).
local NOT_SHARED = {
	procLog = true, seen = true, consElixirSpells = true, rebuffMemory = true, consBarChars = true,
	consProfileOf = true, consOwnMade = true, rebuffImbue = true, debug = true, packPicked = true, ownSounds = true,
	shareChars = true, minimap = true, consRotSpells = true,
	-- BencepoUI's own window state (it leaves these out itself; our own apply needs to as well)
	errors = true, whatsNewSeen = true, whatsNewOff = true, offerOff = true, offerSkip = true,
	uiSections = true, uiTab = true, uiPage = true,
}
-- settings that are not saved until first used: listed all the same, so an import can bring them
local OPTIONAL = { "procOpts", "style", "pack" }

local function charKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end

-- On Forever GetRealmName() is empty: a character's key ends in "-", the text shown leaves that out.
local function shown(name) return (name:gsub("%-$", "")) end

local function copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = copy(x) end
	return t
end

-- this character's own part: the consumables profile it uses (its own one carries its name) and the
-- shaman imbue choice
local function ownPart(db, key)
	local imbue = type(db.rebuffImbue) == "table" and db.rebuffImbue[key] or nil
	if type(imbue) ~= "table" or next(imbue) == nil then imbue = nil end
	local profile = type(db.consProfileOf) == "table" and db.consProfileOf[key] or nil
	if profile == nil and imbue == nil then return nil end
	return { profile = profile, imbue = copy(imbue) }
end

local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- Imported consumables profiles only add to the ones here (Ben, Dec 27): none is replaced or removed.
-- A name already taken by another setup gets " (imported)", then " (imported 2)" and so on.
local function addProfiles(db, new)
	if type(new) ~= "table" then return end
	db.consProfiles = type(db.consProfiles) == "table" and db.consProfiles or {}
	local have = db.consProfiles
	for name, profile in pairs(new) do
		if type(name) == "string" and type(profile) == "table" then
			local free, n = name, 1
			while have[free] ~= nil and not same(have[free], profile) do
				free = name .. (n == 1 and L[" (imported)"] or L[" (imported %d)"]:format(n))
				n = n + 1
			end
			if have[free] == nil then have[free] = copy(profile) end
		end
	end
end

function ns.Trail(text)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.Trail then UI:Trail(ADDON, text) end
end

function ns.ShareInit(db)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if not (UI and UI.Register) then return end
	local me, _, class = charKey(), UnitClass("player")
	db.shareChars = type(db.shareChars) == "table" and db.shareChars or {}
	local chars = db.shareChars
	local function sharedKeys()
		local list = {}
		for k, v in pairs(db) do
			local t = type(v)
			-- the live consumables settings travel only inside consProfiles: an import adds profiles and
			-- never writes this character's live keys, which PLAYER_LOGOUT saves into its own profile
			if type(k) == "string" and not NOT_SHARED[k] and not (ns.consKeys and ns.consKeys[k])
				and not k:lower():find("pos") and not k:lower():find("point")
				and (t == "boolean" or t == "number" or t == "string" or t == "table") then
				list[#list + 1] = k
			end
		end
		for _, k in ipairs(OPTIONAL) do
			if db[k] == nil then list[#list + 1] = k end
		end
		table.sort(list)
		return list
	end
	UI:Register(ADDON, {
		sv = db,
		theme = function() return (ns.win and ns.win.T) or ns.T end,
		bugUrl = "https://github.com/Bencepo/ProcFlare/issues/new/choose",
		site = "https://bencepo.github.io/procflare/",
		whatsNew = ns.WhatsNew,
		share = {
			version = 1,
			db = function()
				-- the current profile holds the live consumables settings, also changes since the last save
				if ns.ConsProfileSave then ns.ConsProfileSave() end
				return db
			end,
			keys = sharedKeys,
			apply = function(data)
				-- a sound is a number or a SharedMedia name: SettingsApply skips a change of type
				for _, k in ipairs({ "ccSound", "procSound" }) do
					local v = data[k]
					if type(v) == "number" or type(v) == "string" then db[k] = v end
				end
				local rest = {}
				for k, v in pairs(data) do if k ~= "consProfiles" then rest[k] = v end end
				UI:SettingsApply(db, rest, sharedKeys())
				addProfiles(db, data.consProfiles)
			end,
			labels = { ccSound = L["Clearcasting sound"], procSound = L["Proc sound"], scale = L["Icon size"],
				maxDuration = L["Longest proc"], look = L["Window look"], muted = L["Muted procs"], procOpts = L["Per proc settings"],
				rebuffOn = L["Rebuff: buffs checked"], consProfiles = L["Consumables profiles"] },
		},
		offer = {
			has = function() return ownPart(db, me) ~= nil end,
			-- every character with its own part: the same class first, then the newest
			sources = function()
				local list = {}
				for _, map in ipairs({ db.consProfileOf or {}, db.rebuffImbue or {} }) do
					for key in pairs(map) do
						if key ~= me and ownPart(db, key) then
							local seen = false
							for _, x in ipairs(list) do if x[1] == key then seen = true end end
							if not seen then list[#list + 1] = { key, shown(key) } end
						end
					end
				end
				local function rank(key)
					local c = chars[key]
					return (c and c.class == class) and 0 or 1, -(c and tonumber(c.seen) or 0)
				end
				table.sort(list, function(a, b)
					local ca, sa = rank(a[1])
					local cb, sb = rank(b[1])
					if ca ~= cb then return ca < cb end
					if sa ~= sb then return sa < sb end
					return a[1] < b[1]
				end)
				for _, x in ipairs(list) do
					local c = chars[x[1]]
					if c and c.class then x[2] = shown(x[1]) .. " (" .. (_G["LOCALIZED_CLASS_NAMES_MALE"] and _G["LOCALIZED_CLASS_NAMES_MALE"][c.class] or c.class) .. ")" end
				end
				return list
			end,
			data = function(key)
				local p = ownPart(db, key) or {}
				p.owner = key
				local c = chars[key]
				-- the imbue choice only between shamans
				if class ~= "SHAMAN" or (c and c.class ~= "SHAMAN") then p.imbue = nil end
				return p
			end,
			rows = function(p)
				local rows = {}
				local now = ownPart(db, me) or {}
				-- a character's own profile is copied (ConsProfileAdopt), a shared one is used as it is
				local new = p.profile or "Default"
				local shownNew = new == "Default" and L["Default"] or shown(new)
				if new == p.owner or new == "Default" then shownNew = L["copy of %s"]:format(shownNew) end
				local cur = now.profile or "Default"
				rows[#rows + 1] = { label = L["Consumables profile"], now = cur == "Default" and L["Default"] or shown(cur), new = shownNew }
				if p.imbue and p.imbue[16] then
					local function imbue(v) return ns.ImbueText and ns.ImbueText(v) or v end
					rows[#rows + 1] = { label = L["Imbue main hand"], now = imbue((now.imbue and now.imbue[16]) or "AUTO"), new = imbue(p.imbue[16]) }
				end
				return rows
			end,
			apply = function(p)
				-- through ConsProfiles.lua: the live settings are saved and loaded with the mapping, so the
				-- reload does not write this character's settings into the other one's profile
				if p.profile and ns.ConsProfileAdopt then ns.ConsProfileAdopt(p.profile, p.owner) end
				if p.imbue then
					db.rebuffImbue = db.rebuffImbue or {}
					db.rebuffImbue[me] = copy(p.imbue)
				end
			end,
		},
	})
	-- noted after the offer looked: which class a character is and when it was last seen
	chars[me] = { class = class, seen = time() }
end
