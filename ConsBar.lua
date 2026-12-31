-- ProcFlare: Consumables bar
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- The consumables bar (#27, part 2): one secure button per kind of consumable (food, water, buff food, potions,
-- flasks, elixirs, scrolls, bandages, weapon oils, explosives, quest items, hearthstone and
-- slots of your own), each with the best item in your bags, its count, its cooldown and the time left
-- on its buff. Right-click a button for its picker: left-click there uses an item once, right-click
-- (or its pin) keeps it on the button.
--
-- Ben's option A: the bar is the only consumables element. In a dungeon or raid, and for two minutes
-- after a ready check, the buttons for what your role is missing glow (Consumables.lua works it out,
-- ns.ConsMissing); a buff that runs out soon gets a red edge with the time left; healing and mana
-- potions and explosives below their limit show a red count.
--
-- Like the watcher (Consumables.lua) everything is read from the game: the kind of an item from its
-- use spell's description and its item class, what it is worth from the item level and the stats your
-- role wants. No item lists. Attributes of the secure buttons change only out of combat.

local _, ns = ...
local L = ns.L
local floor, max, min = math.floor, math.max, math.min
local format = string.format
local ipairs, pairs, pcall, tostring, type, wipe = ipairs, pairs, pcall, tostring, type, wipe
local tsort = table.sort
local GetTime = GetTime
local issecret = ns.issecret
local function readable(v) return not issecret(v) and v ~= nil end

local SIZE, GAP = 36, 4

-- v (in the units of a frame with effective scale eff) on the nearest physical screen pixel.
local function toPixel(v, eff)
	---@diagnostic disable-next-line: undefined-field
	local pu = _G.PixelUtil
	if pu and pu.GetNearestPixelSize then return pu.GetNearestPixelSize(v, eff) end
	local _, h = GetPhysicalScreenSize()
	local k = eff * ((h and h > 0) and h or 768) / 768 -- physical pixels per unit
	return floor(v * k + 0.5) / k
end
local MAX_PICKS = 20
local MAX_CUSTOM = 4

local DEFAULTS = {
	consBar = false,     -- the bar
	consBarScale = 100,  -- size in percent
	-- layout (#27 part 3)
	consBarDir = "RIGHT",   -- the way the buttons run: RIGHT, LEFT, DOWN, UP
	consBarPerRow = 12,     -- buttons per row (per column going up or down)
	consBarButton = 36,     -- button size in pixels
	consBarGap = 4,         -- space between buttons
	consBarBack = false,    -- a dark background behind the bar
	consBarBorder = true,   -- borders in the accent colour (else black)
	consBarAlphaIn = 100,   -- opacity in combat, percent
	consBarAlphaOut = 100,  -- opacity out of combat, percent
	consBarBgAlpha = 75,    -- background opacity, percent
	consBarPicker = "AUTO", -- where the picker opens: AUTO (by the bar's direction), ABOVE, BELOW, RIGHT, LEFT
	-- visibility (#27 part 3)
	consBarShow = "ALWAYS", -- ALWAYS, COMBAT (only in combat), NOCOMBAT (only out of combat)
	consBarInstance = false, -- only in dungeons and raids
	consBarGroup = false,    -- only in a group
	consBarHideDead = true,  -- hidden while dead
	consBarHideTaxi = true,  -- hidden on a flight path
}
-- profiles (ConsProfiles.lua) hold these, plus the place and the colours
ns.consKeys = ns.consKeys or {}
for k in pairs(DEFAULTS) do ns.consKeys[k] = true end
ns.consKeys.consBarPos, ns.consKeys.consBarBgColor, ns.consKeys.consBarBorderColor = true, true, true
local BG = { 0.055, 0.063, 0.141 }

-- The kinds, in bar order: key, name, icon when there is nothing to show (samples in Edit Mode).
local KINDS = {
	{ "FOOD", L["Food"] }, { "DRINK", L["Water"] }, { "BUFFFOOD", L["Buff food"] },
	{ "HEALING", L["Healing potion"] }, { "HEALTHSTONE", L["Healthstone"] }, { "MANA", L["Mana potion"] },
	{ "RUNE", L["Rune"] }, { "POTION", L["Other potion"] }, { "PROTECTION", L["Protection potion"] },
	{ "FLASK", L["Flask"] }, { "ELIXIR", L["Elixir"] }, { "JUJU", L["Juju"] }, { "SCROLL", L["Scroll"] },
	{ "BANDAGE", L["Bandage"] }, { "WEAPON", L["Weapon oil or stone"] }, { "EXPLOSIVE", L["Explosive"] },
	{ "QUEST", L["Quest item"] }, { "HEARTH", L["Hearthstone"] }, { "CUSTOM", L["Your own slot"] },
}
local KIND_NAME = {}
for _, k in ipairs(KINDS) do KIND_NAME[k[1]] = k[2] end
-- each kind can be left off the bar (the tiles in the settings, Dec 2026): consBarKind<KEY>, on by
-- default; a kind left off still comes up while its warning has something missing
for _, k in ipairs(KINDS) do
	DEFAULTS["consBarKind" .. k[1]] = true
	ns.consKeys["consBarKind" .. k[1]] = true
end
-- potion rotation (ConsRotate.lua, Ben, Dec 24): consBarRotate<KEY>, on by default for the potion kinds
local Rot = ns.ConsRot
for _, k in ipairs(Rot.KINDS) do
	DEFAULTS["consBarRotate" .. k[1]] = k[2]
	ns.consKeys["consBarRotate" .. k[1]] = true
end
-- an item of each kind for the tiles' icon when there is none in your bags (item ids from memory of
-- Classic; a missing one shows the question mark)
local SAMPLE_ITEM = { FOOD = 8952, DRINK = 8766, BUFFFOOD = 13928, HEALING = 13446, HEALTHSTONE = 9421, MANA = 13444,
	RUNE = 12662, POTION = 13442, PROTECTION = 13457, FLASK = 13510, ELIXIR = 13452, JUJU = 12460, SCROLL = 10310,
	BANDAGE = 14530, WEAPON = 12404, EXPLOSIVE = 10646, HEARTH = 6948 }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Key bindings (Esc > Key Bindings > ProcFlare consumables, Bindings.xml): one per kind, so a key stays
-- on its kind when other buttons come and go. Each kind has its own button, ProcFlareConsBar<KEY>.
_G.BINDING_HEADER_PROCFLARECONS = L["ProcFlare consumables"]
local function bindName(key) return "CLICK ProcFlareConsBar" .. key .. ":LeftButton" end
for _, k in ipairs(KINDS) do
	if k[1] == "CUSTOM" then
		for i = 1, 4 do _G["BINDING_NAME_" .. bindName("CUSTOM" .. i)] = format(L["Your own slot %d"], i) end
	else
		_G["BINDING_NAME_" .. bindName(k[1])] = k[2]
	end
end
-- the warnings' kinds (Consumables.lua) and the bar's (ConsKind.lua)
local Kind = ns.ConsKind
local FROM_WATCHER = Kind.FROM_WATCHER
-- low stock: the bar's kind and the switch of the warnings it follows (consKind<KEY>)
local LOW_KIND = { HEALING = "HEALPOT", MANA = "MANAPOT", EXPLOSIVE = "BOMB" }
local RED = { 1, 0.25, 0.2 }

local db, PREFIX
local C -- ns.Cons, the watcher's readers

-- Saved per character: items kept on a button (pins) and your own slots.
local function charData()
	local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	db.consBarChars = db.consBarChars or {}
	local d = db.consBarChars[key]
	if not d then
		d = { pins = {}, custom = {} }
		db.consBarChars[key] = d
	end
	return d
end

---------------------------------------------------------------- reading the bags
-- The kind of an item on the bar (ConsKind.lua, Kind.Bar): by what the item is and what its use does.
-- Kept per item (the use spell's text is cached as well): kinds are only worked out again for items
-- whose name had not loaded yet.
local kindCache = {}
local function kindOf(id, e, classId, subId, name, spell)
	local k = kindCache[id]
	if k ~= nil then return k or nil end
	k = Kind.Bar(id, e, classId, subId, C.english and name or "", C.refOf(spell))
	if C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) then kindCache[id] = k or false end
	return k
end

local items = {}   -- item id -> { id, spell, kind, effect, level }
local byKind = {}  -- kind -> { items }, best first
local pending = false
local retries = 0 -- spell texts still loading: rebuilt again, a few times
local function better(want)
	return function(a, b)
		local ua, ub = false, false
		for k in pairs(a.effect.stats) do if want[k] then ua = true end end
		for k in pairs(b.effect.stats) do if want[k] then ub = true end end
		if ua ~= ub then return ua end
		-- food: Well Fed before plain food
		local fa, fb = Kind.Fed(a.effect), Kind.Fed(b.effect)
		if fa ~= fb then return fa end
		if a.level ~= b.level then return a.level > b.level end
		return a.id < b.id
	end
end
local function scan()
	wipe(items)
	wipe(byKind)
	pending = false
	if not (C and C_Container and C_Container.GetContainerNumSlots) then return end
	-- stones and weightstones only for the main hand they fit (sharp or blunt)
	local weapon = GetInventoryItemID("player", 16)
	local wsub = readable(weapon) and select(7, C_Item.GetItemInfoInstant(weapon))
	for bag = 0, 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local id = C_Container.GetContainerItemID(bag, slot)
			if readable(id) and not items[id] then
				local _, spell = C_Item.GetItemSpell(id)
				if readable(spell) then
					local e = C.effectOf(spell, id)
					if not e then
						pending = true
					else
						local _, _, _, _, _, classId, subId = C_Item.GetItemInfoInstant(id)
						local kind = kindOf(id, e, classId, subId, C.itemName(id), spell)
						if kind == "WEAPON" and wsub and not Kind.Fits(e, C.BLUNT[wsub]) then
							kind = nil
						end
						if kind and C.usable(id, bag, slot) then
							local level = select(4, C_Item.GetItemInfo(id))
							local it = { id = id, spell = spell, kind = kind, effect = e, level = tonumber(level) or 0 }
							items[id] = it
							byKind[kind] = byKind[kind] or {}
							local list = byKind[kind]
							list[#list + 1] = it
						end
					end
				end
			end
		end
	end
	local want = C.want() or {}
	local sorter = better(want)
	for kind, list in pairs(byKind) do
		if Rot.CAN[kind] and db["consBarRotate" .. kind] then
			-- the rotation's order: strongest first; its use spells are remembered, so a buff of one used up
			-- still covers the weaker ones
			db.consRotSpells = db.consRotSpells or {}
			for _, it in ipairs(list) do
				Rot.Prepare(it, C_Spell.GetSpellName and C_Spell.GetSpellName(it.spell))
				db.consRotSpells[it.spell] = true
			end
			Rot.Sort(list, want)
		else
			tsort(list, sorter)
		end
	end
end

-- Your buffs, for the timers: use spell id -> expiration, aura name -> expiration.
local bySpell, byName = {}, {}
-- the rotation's state: auras (spell id -> name, readable buffs only), buffs (those of remembered
-- consumable spells, prepared by ConsRotate.lua), states (item id -> "active" / "covered", for the
-- picker), on (a shown button rotates: buff and cooldown changes rebuild)
local rot = { auras = {}, buffs = {}, states = {}, on = false }
local function readAuras()
	wipe(bySpell)
	wipe(byName)
	wipe(rot.auras)
	for i = 1, 40 do
		local a = ns.AuraAt("player", i, "HELPFUL")
		if a == nil then break end
		if a and readable(a.spellId) and readable(a.name) and readable(a.expirationTime) and a.expirationTime > 0 then
			bySpell[a.spellId] = a.expirationTime
			byName[a.name] = a.expirationTime
			rot.auras[a.spellId] = a.name
		end
	end
end

-- The rotation's buffs: every buff up whose spell is the use spell of a rotating item seen before.
function rot.Buffs()
	wipe(rot.buffs)
	local known = db.consRotSpells or {}
	for id, name in pairs(rot.auras) do
		local e = known[id] and C.effectOf(id)
		if e then
			local b = Rot.Prepare({ id = id, effect = e }, name)
			b.exp = bySpell[id]
			rot.buffs[#rot.buffs + 1] = b
		end
	end
end

-- The expiration of an item's own buff (by its use spell, else the spell's name), nil when not up.
function rot.ActiveOf(it)
	if not it.spell then return nil end
	return bySpell[it.spell] or byName[C_Spell.GetSpellName and C_Spell.GetSpellName(it.spell) or ""]
end

-- Is the buff of the item on a button up now? Also in combat: by spell id, which the game answers there
-- (only whether it is up; nothing of the aura is read).
function rot.UpNow(r)
	if rot.ActiveOf(r) then return true end
	if r.spell and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, r.spell)
		if ok and a then return true end
	end
	return false
end

function rot.CdLeft(it)
	local start, duration, enable = C_Container.GetItemCooldown(it.id)
	if not (readable(start) and readable(duration) and readable(enable)) or enable == 0 or enable == false then return 0 end
	return max(0, start + duration - GetTime())
end

-- The item a rotating kind shows (see ConsRotate.lua): the item, done (everything up), the expiration.
function rot.Pick(kind)
	local list = byKind[kind]
	if not list or #list == 0 then return nil end
	return Rot.Choose(list, { activeOf = rot.ActiveOf, buffs = rot.buffs, cdLeft = rot.CdLeft, states = rot.states })
end

---------------------------------------------------------------- the bar
local bar = CreateFrame("Frame", "ProcFlareConsBar", UIParent)
bar:SetSize(SIZE, SIZE)
-- on the action bars' layer (MEDIUM), a few levels above their buttons, so buttons snapped against
-- them keep the mouse on their whole face, while the game's windows (collections, bags, character;
-- raised above everything on that layer when they open) cover it (Ben, Dec 2026: HIGH lay over them)
bar:SetFrameStrata("MEDIUM")
do
	local ab = _G["ActionButton1"]
	bar:SetFrameLevel(((ab and ab.GetFrameLevel and ab:GetFrameLevel()) or 4) + 3)
end
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:Hide()
bar.bg = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
bar.bg:SetPoint("TOPLEFT", -4, 4)
bar.bg:SetPoint("BOTTOMRIGHT", 4, -4)
bar.bg:SetColorTexture(BG[1], BG[2], BG[3], 0.75)
bar.bg:Hide()

local buttons = {} -- key (kind, CUSTOM2 ...) -> button
local placeholder = false -- sample icons to place: in Edit Mode (editing) or ProcFlare's move mode (moving)
local editing, moving = false, false
local dirty = false -- changed in combat: rebuilt when it ends
local rebuild, openPicker, closePicker

local function remaining(exp)
	local left = exp - GetTime()
	if left <= 0 then return "" end
	if left >= 3600 then return format("%dh", floor(left / 3600)) end
	if left >= 60 then return format("%dm", floor(left / 60)) end
	return format("%d", floor(left))
end

local function onEnter(self)
	local r = self.entry
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if r.id then
		GameTooltip:SetItemByID(r.id)
	else
		GameTooltip:AddLine(KIND_NAME[r.kind])
		GameTooltip:AddLine(r.glow and L["None in your bags."] or L["An empty slot of your own."], 0.8, 0.8, 0.8, true)
	end
	if r.glow then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(format(L["Missing: %s"], C.missingText(r.glow)), 1, 0.82, 0.3, true)
	elseif r.id and r.rot then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(format(L["Rotation: %s"], KIND_NAME[r.kind]), 0.45, 0.83, 0.78)
		GameTooltip:AddLine(r.rotDone and L["All of them are up; this one runs out first."]
			or L["The strongest not up yet; after its buff comes the next one."], 0.8, 0.8, 0.8, true)
		if InCombatLockdown() then
			GameTooltip:AddLine(L["In combat the rotation waits for the end of the fight."], 0.8, 0.8, 0.8, true)
		end
	elseif r.id then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(format(r.pinned and L["Kept on the bar: %s"] or L["Best in your bags: %s"], KIND_NAME[r.kind]), 0.45, 0.83, 0.78)
	end
	GameTooltip:AddLine(r.id and L["Left-click: use. Right-click: choose the item."] or L["Right-click: choose an item."],
		0.55, 0.59, 0.65, true)
	GameTooltip:Show()
end

local function makeButton(parent, name)
	local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	b:SetSize(SIZE, SIZE)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetHitRectInsets(0, 0, 0, 0)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -1, 1)
	b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.border:SetColorTexture(0, 0, 0, 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints()
	b.cd:EnableMouse(false) -- the cooldown sweep lies over the whole button: never let it take the mouse
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	-- buff time left: bold, outlined white on a dark strip at the top, readable on any icon (Ben, Dec 2026)
	b.timerBg = b:CreateTexture(nil, "OVERLAY", nil, 6)
	b.timerBg:SetColorTexture(0, 0, 0, 0.55)
	b.timerBg:SetPoint("TOPLEFT", 1, -1)
	b.timerBg:SetPoint("TOPRIGHT", -1, -1)
	b.timerBg:SetHeight(12)
	b.timerBg:Hide()
	b.timer = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.timer:SetDrawLayer("OVERLAY", 7)
	b.timer:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
	b.timer:SetShadowOffset(1, -1)
	b.timer:SetShadowColor(0, 0, 0, 1)
	b.timer:SetPoint("TOP", 0, -1)
	b.timer:SetTextColor(1, 1, 1)
	b.hotkey = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
	b.hotkey:SetPoint("TOPLEFT", 2, -2)
	local T = ns.T
	if T and T.accent and not (db and db.consBarBorder == false) then
		b.border:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
	end
	return b
end

local function barButton(key)
	if buttons[key] then return buttons[key] end
	local b = makeButton(bar, "ProcFlareConsBar" .. key)
	-- the glow for what is missing: a soft ring in the accent colour that pulses (no frame: never takes the mouse)
	b.glow = b:CreateTexture(nil, "OVERLAY", nil, 2)
	b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.glow:SetBlendMode("ADD")
	b.glow:SetPoint("TOPLEFT", -14, 14)
	b.glow:SetPoint("BOTTOMRIGHT", 14, -14)
	b.glow:Hide()
	-- the rotation's mark: the buff of the item shown is up (everything up, or in combat, when the
	-- rotation waits for its end); a small check in the bottom left corner
	b.mark = b:CreateTexture(nil, "OVERLAY", nil, 3)
	b.mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
	b.mark:SetSize(14, 14)
	b.mark:SetPoint("BOTTOMLEFT", 1, 1)
	b.mark:Hide()
	b.pulse = b.glow:CreateAnimationGroup()
	b.pulse:SetLooping("BOUNCE")
	local fade = b.pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.35)
	fade:SetDuration(0.7)
	b:SetScript("OnEnter", onEnter)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- right-click: the picker (the secure part only knows type1)
	b:SetScript("PostClick", function(self, button, down)
		if down or button ~= "RightButton" or not self.entry then return end
		openPicker(self)
	end)
	-- the add button shows only while placing the bar, under the drag handle or Edit Mode's mover: an
	-- unseen frame above both takes its mouse, else no slot could ever be added
	if key == "CUSTOMADD" then
		local catch = CreateFrame("Frame", nil, b)
		catch:SetAllPoints()
		catch:SetFrameLevel(bar:GetFrameLevel() + 40)
		catch:EnableMouse(true)
		catch:SetScript("OnEnter", function() onEnter(b) end)
		catch:SetScript("OnLeave", function() GameTooltip:Hide() end)
		catch:SetScript("OnMouseUp", function(_, button)
			if button == "RightButton" and b.entry then openPicker(b) end
		end)
	end
	buttons[key] = b
	return b
end

-- What a button uses: an item from the bags, or a weapon oil on the main hand. Trinkets are not on
-- the bar (Ben, #27): that is TrinketDock's job.
local function setAction(b, r, button)
	local n = button or 1
	if not r or not r.id then
		b:SetAttribute("type" .. n, nil)
	elseif r.kind == "WEAPON" then
		b:SetAttribute("type" .. n, "macro")
		b:SetAttribute("macrotext" .. n, "/use item:" .. r.id .. "\n/use 16")
	else
		b:SetAttribute("type" .. n, "item")
		b:SetAttribute("item" .. n, "item:" .. r.id)
	end
end

-- Count, cooldown and buff time: also in combat (no attributes).
local function paint(b)
	local r = b.entry
	if b.mark then b.mark:SetShown(r and r.rot and not placeholder and (r.rotDone or rot.UpNow(r)) and true or false) end
	b.icon:SetAlpha(r and r.rotDone and not placeholder and 0.5 or 1)
	if not r or not r.id then
		b.icon:SetDesaturated(r and r.glow and true or false) -- a missing kind with none in your bags
		b.count:SetText("")
		b.timer:SetText("")
		if b.timerBg then b.timerBg:Hide() end
		b.cd:Clear()
		return
	end
	local start, duration, enable = C_Container.GetItemCooldown(r.id)
	local c = C.itemCount(r.id)
	local known = readable(c)
	b.count:SetText(known and c > 1 and tostring(c) or "")
	b.count:SetTextColor(1, 1, 1)
	b.icon:SetDesaturated(known and c == 0 or placeholder or (r.rotDone and true or false))
	-- potions and explosives running low: the count of all of that kind in red (5a)
	local low, limit = LOW_KIND[r.kind], db.consCombatMin or 5
	if low and limit > 0 and db["consKind" .. low] ~= false and not placeholder
		and (r.kind ~= "MANA" or (UnitPowerMax("player", 0) or 0) > 0) then
		local n = 0
		for _, it in ipairs(byKind[r.kind] or {}) do
			local k = C.itemCount(it.id)
			if readable(k) then n = n + k end
		end
		if n < limit then
			b.count:SetText(tostring(n))
			b.count:SetTextColor(RED[1], RED[2], RED[3])
		end
	end
	if readable(start) and readable(duration) and readable(enable) and enable ~= 0 and enable ~= false
		and duration > 1.5 then
		b.cd:SetCooldown(start, duration)
	else
		b.cd:Clear()
	end
	local exp
	if r.kind == "WEAPON" then
		local has, ms = GetWeaponEnchantInfo()
		if readable(has) and has and readable(ms) then exp = GetTime() + ms / 1000 end
	elseif r.spell then
		exp = rot.ActiveOf(r)
		if not exp and r.kind == "BUFFFOOD" then
			for name in pairs(C.FED_NAMES) do exp = exp or byName[name] end
		end
	end
	-- everything up: the time left of the buff that runs out first (its own, or the one covering it)
	if not exp and r.rotDone then exp = r.rotExp end
	b.timer:SetText(exp and remaining(exp) or "")
	if b.timerBg then b.timerBg:SetShown(exp and true or false) end
	-- a buff that runs out soon: a red edge and the time left in red (3b: below consRedMin minutes)
	local left = exp and exp - GetTime()
	local red = db.consRedEdge and left and left > 0 and left < (db.consRedMin or 5) * 60 and not placeholder
	local col = red and RED or ns.ConsBarBorderColor()
	b.border:SetColorTexture(col[1], col[2], col[3], 1)
	if red then b.timer:SetTextColor(RED[1], RED[2], RED[3]) else b.timer:SetTextColor(1, 1, 1) end
end

local function paintAll()
	for _, b in pairs(buttons) do
		if b:IsShown() then paint(b) end
	end
end

-- The buttons to show: one per kind with an item, your own slots. glowFor: bar kind -> the entry of
-- ns.ConsMissing() that kind shows now (the best missing one; 1a: the next one once it is up).
local glowFor = {}
local function entries()
	local list, d = {}, charData()
	for _, k in ipairs(KINDS) do
		local kind = k[1]
		-- left off the bar (the settings tiles): only while its warning has something missing
		local on = db["consBarKind" .. kind] ~= false or glowFor[kind]
		if on and kind == "CUSTOM" then
			for i = 1, MAX_CUSTOM do
				local id = d.custom[i]
				if id then
					local it = items[id]
					list[#list + 1] = { key = "CUSTOM" .. i, kind = "CUSTOM", id = id, spell = it and it.spell, custom = i,
						pinned = true }
				end
			end
			-- the empty "add your own slot" button only while placing the bar (Edit Mode, move mode), so the
			-- bar ends at its last real button (Ben, Dec 2026)
			if placeholder and #d.custom < MAX_CUSTOM then list[#list + 1] = { key = "CUSTOMADD", kind = "CUSTOM", custom = #d.custom + 1 } end
		elseif on then
			local pin = d.pins[kind] and items[d.pins[kind]]
			if pin and pin.kind ~= kind then pin = nil end -- kept before the split of Food / Water / Buff food
			local it = pin or (byKind[kind] and byKind[kind][1])
			-- the rotation (pins win: a pinned item stops it for its button)
			local rotating, done, exp
			if not pin and Rot.CAN[kind] and db["consBarRotate" .. kind] and it then
				it, done, exp = rot.Pick(kind)
				rotating = it and true
			end
			local g = glowFor[kind]
			if g then
				-- what is missing wins over the item you keep on the button
				local gi = items[g.id]
				list[#list + 1] = { key = kind, kind = kind, id = g.id, spell = gi and gi.spell, glow = g }
			elseif it then
				list[#list + 1] = { key = kind, kind = kind, id = it.id, spell = it.spell, pinned = pin and true,
					rot = rotating, rotDone = done, rotExp = exp }
				if rotating then rot.on = true end
			end
		end
	end
	return list
end

local SAMPLES = { { key = "FLASK", kind = "FLASK", id = 13510 }, { key = "ELIXIR", kind = "ELIXIR", id = 13452 },
	{ key = "BUFFFOOD", kind = "BUFFFOOD", id = 13928 } }
-- a missing kind with none in your bags: its button shows the icon of a sample item, greyed out
local EMPTY_ICON = {}
for _, r in ipairs(SAMPLES) do EMPTY_ICON[r.kind] = r.id end

-- Button i: along the direction, a new row (or column) after "per row" buttons.
local CORNER = { RIGHT = "TOPLEFT", LEFT = "TOPRIGHT", DOWN = "TOPLEFT", UP = "BOTTOMLEFT" }
-- Button size and the step to the next one, both on whole screen pixels at the bar's scale, so every
-- button edge falls on a pixel (Ben's test of #44).
local function pixelSizes()
	local eff = bar:GetEffectiveScale()
	local size = toPixel(db.consBarButton or SIZE, eff)
	return size, size + toPixel(db.consBarGap or GAP, eff)
end
local function place(b, i)
	local size, step = pixelSizes()
	local per = max(1, db.consBarPerRow or 12)
	local dir = CORNER[db.consBarDir] and db.consBarDir or "RIGHT"
	local a, c = (i - 1) % per * step, floor((i - 1) / per) * step
	local x, y
	if dir == "RIGHT" then x, y = a, -c
	elseif dir == "LEFT" then x, y = -a, -c
	elseif dir == "DOWN" then x, y = c, -a
	else x, y = c, a end
	b:SetSize(size, size)
	b:ClearAllPoints()
	b:SetPoint(CORNER[dir], bar, CORNER[dir], x, y)
	if b.glow then
		-- the ring of the texture sits at about 0.6 of its size: grows with the button
		local o = floor(size * 0.4 + 0.5)
		b.glow:SetPoint("TOPLEFT", -o, o)
		b.glow:SetPoint("BOTTOMRIGHT", o, -o)
	end
	local col = ns.ConsBarBorderColor()
	b.border:SetColorTexture(col[1], col[2], col[3], 1)
	local key = GetBindingKey and GetBindingKey(bindName(b.entry and b.entry.key or ""))
	if type(key) == "string" then
		b.hotkey:SetText(GetBindingText and GetBindingText(key) or key)
	else
		b.hotkey:SetText("")
	end
end

-- Border colour: your own, else the window's accent; black with "Coloured borders" off.
function ns.ConsBarBorderColor()
	if db.consBarBorder == false then return { 0, 0, 0 } end
	local T = ns.T
	return db.consBarBorderColor or (T and T.accent) or { 0.27, 0.83, 0.78 }
end

-- When the bar shows: the game's secure visibility for combat, group and death (it switches in combat
-- too); instance and flight path are looked at out of combat.
local glowing = false -- a button glows: out of combat the bar shows whatever its setting says (4a)
local function visibility(n)
	if placeholder then return "show" end
	if not db.consBar or n == 0 then return "hide" end
	local c = ""
	if db.consBarHideDead then c = c .. "[@player,dead] hide; " end
	if glowing then c = c .. "[nocombat] show; " end
	if db.consBarInstance then
		local _, itype = IsInInstance()
		if itype ~= "party" and itype ~= "raid" then return c .. "hide" end
	end
	if db.consBarHideTaxi and UnitOnTaxi("player") then return c .. "hide" end
	if db.consBarGroup then c = c .. "[nogroup] hide; " end
	if db.consBarShow == "COMBAT" then c = c .. "[nocombat] hide; "
	elseif db.consBarShow == "NOCOMBAT" then c = c .. "[combat] hide; " end
	return c .. "show"
end
local shownBy
local function setVisibility(n)
	local v = visibility(n)
	if v == shownBy then return end
	shownBy = v
	---@diagnostic disable-next-line: undefined-field
	_G.RegisterStateDriver(bar, "visibility", v)
end

-- Opacity in and out of combat (no secure change: also in combat).
function ns.ConsBarAlpha(inCombat)
	if not db then return end
	if inCombat == nil then inCombat = InCombatLockdown() or UnitAffectingCombat("player") end
	bar:SetAlpha(((inCombat and db.consBarAlphaIn or db.consBarAlphaOut) or 100) / 100)
end

rebuild = function()
	if not db or InCombatLockdown() then
		dirty = true
		return
	end
	dirty = false
	if not db.consBar then
		for _, b in pairs(buttons) do setAction(b, nil) end
		setVisibility(0)
		return
	end
	scan()
	readAuras()
	rot.Buffs()
	wipe(rot.states)
	rot.on = false
	wipe(glowFor)
	glowing = false
	local missing = not placeholder and ns.ConsMissing and ns.ConsMissing()
	for _, r in ipairs(missing or {}) do
		local k = not r.reagent and FROM_WATCHER[r.kind]
		if k and not glowFor[k] then
			glowFor[k] = r
			glowing = true
		end
	end
	local list = entries()
	if placeholder and #list <= 1 then list = SAMPLES end
	local n = #list
	local used = {}
	for i, r in ipairs(list) do
		local b = barButton(r.key)
		used[r.key] = true
		b.entry = r
		setAction(b, not placeholder and r or nil)
		local icon = r.id or (r.glow and EMPTY_ICON[r.kind])
		b.icon:SetTexture(icon and C.itemIcon(icon) or "Interface\\PaperDollInfoFrame\\UI-Backpack-EmptySlot")
		place(b, i)
		b:Show()
		paint(b)
		if r.glow then
			local T = ns.T
			local a = (T and T.accent) or { 0.27, 0.83, 0.78 }
			b.glow:SetVertexColor(a[1], a[2], a[3])
			b.glow:Show()
			if not b.pulse:IsPlaying() then b.pulse:Play() end
		elseif b.glow then
			b.pulse:Stop()
			b.glow:Hide()
		end
	end
	for key, b in pairs(buttons) do
		if not used[key] then
			b.entry = nil
			setAction(b, nil)
			b:Hide()
		end
	end
	-- rows and columns: along the direction up to "per row", then the next row
	local size, step = pixelSizes()
	local per = max(1, db.consBarPerRow or 12)
	local along, across = min(max(1, n), per), max(1, floor((n + per - 1) / per))
	local vertical = db.consBarDir == "DOWN" or db.consBarDir == "UP"
	local w, h = (along - 1) * step + size, (across - 1) * step + size
	if vertical then w, h = h, w end
	bar:SetSize(w, h)
	local bg = db.consBarBgColor or BG
	bar.bg:SetColorTexture(bg[1], bg[2], bg[3], (db.consBarBgAlpha or 75) / 100)
	bar.bg:SetShown(db.consBarBack and true or false)
	ns.ConsBarAlpha()
	setVisibility(n)
	-- spell texts not loaded yet: once more in a moment
	if pending and retries < 10 then
		retries = retries + 1
		C_Timer.After(1, rebuild)
	elseif not pending then
		retries = 0
	end
end

---------------------------------------------------------------- the picker
-- Ben's design B (Dec 2026): a compact list. A header with the logo and the kind's name in Cinzel, a
-- small "Auto best | Pinned" switch, one row per item (icon, name in its quality colour, effect and
-- duration below it, count, pin) and a hint along the bottom. About 260 px wide, rows of 27 px, at
-- most PICK_ROWS rows shown (the mouse wheel scrolls the rest). A click on a row (left or right, Ben,
-- Dec 24: no more "use once") puts the item on the bar's button: it pins it, so the button uses it;
-- "Auto best" undoes that. Rows are plain buttons; only the bar's button is secure, and its attributes
-- change out of combat only. With the rotation on, the list is in the rotation's order and rows whose
-- buff is up carry a small "active" tag ("covered": a stronger buff of the same group is up). The
-- picker only opens out of combat and closes when combat starts (PLAYER_REGEN_DISABLED).
local ROW_H, PICK_ROWS, PICK_W, PICK_MAXW = 27, 8, 260, 340
local HEAD_H, SWITCH_H, FOOT_H = 26, 18, 18
-- where the picker opens next to its button (consBarPicker; AUTO: by the bar's direction)
local PICK_AT = { ABOVE = { "BOTTOM", "TOP", 0, 6 }, BELOW = { "TOP", "BOTTOM", 0, -6 },
	RIGHT = { "LEFT", "RIGHT", 6, 0 }, LEFT = { "RIGHT", "LEFT", -6, 0 } }
local WHITE = "Interface\\Buttons\\WHITE8x8"
local ART = "Interface\\AddOns\\ProcFlare\\Libs\\BencepoUI\\art\\"
local picker = CreateFrame("Frame", "ProcFlareConsPicker", UIParent, "BackdropTemplate")
picker:SetFrameStrata("DIALOG")
picker:SetClampedToScreen(true)
picker:EnableMouse(true)
picker:EnableMouseWheel(true)
picker:Hide()
picker.list, picker.offset = {}, 0
local picks = {}

-- ProcFlare's menu colours (slate when the logo look is off); the accent is ProcFlare's blue
function picker.Theme()
	local T = ns.T or picker.slate
	if not T then
		T = { bg = { 0.059, 0.075, 0.094, 0.97 }, panel = { 0.110, 0.137, 0.173, 1 },
			line = { 0.157, 0.192, 0.235, 1 }, well = { 0.043, 0.055, 0.071, 1 },
			text = { 0.902, 0.914, 0.933, 1 }, muted = { 0.553, 0.592, 0.647, 1 } }
		picker.slate = T
	end
	return T, T.accent or ns.ACCENT or { 0.31, 0.70, 1, 1 }
end

local function solid(parent, layer, sub)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
	t:SetTexture(WHITE)
	return t
end
local function setColor(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end

-- The largest font size from `big` down to `small` (half steps) at which fs's text fits in width w.
-- Never cut: below `small` the caller makes the picker wider instead.
local function fitText(fs, file, big, small, w)
	local size = big
	fs:SetFont(file, size, "")
	while size > small and (fs:GetStringWidth() or 0) > w do
		size = size - 0.5
		fs:SetFont(file, size, "")
	end
	return (fs:GetStringWidth() or 0) <= w
end

-- frame
picker.bg = solid(picker)
picker.bg:SetAllPoints()
picker.edge = CreateFrame("Frame", nil, picker, "BackdropTemplate")
picker.edge:SetAllPoints()
picker.edge:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
-- header: logo and the kind's name, centred
picker.head = solid(picker, "BACKGROUND", 1)
picker.head:SetPoint("TOPLEFT", 1, -1)
picker.head:SetPoint("TOPRIGHT", -1, -1)
picker.head:SetHeight(HEAD_H - 1)
picker.headLine = solid(picker, "BORDER")
picker.headLine:SetPoint("TOPLEFT", 1, -HEAD_H)
picker.headLine:SetPoint("TOPRIGHT", -1, -HEAD_H)
picker.headLine:SetHeight(1)
picker.logo = picker:CreateTexture(nil, "ARTWORK")
picker.logo:SetTexture("Interface\\AddOns\\ProcFlare\\Icons\\minimap")
picker.logo:SetSize(16, 16)
picker.title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
picker.title:SetWordWrap(false)
-- footer hint
picker.footLine = solid(picker, "BORDER")
picker.footLine:SetPoint("BOTTOMLEFT", 1, FOOT_H)
picker.footLine:SetPoint("BOTTOMRIGHT", -1, FOOT_H)
picker.footLine:SetHeight(1)
picker.hint = picker:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
picker.hint:SetPoint("BOTTOM", 0, 4)
picker.hint:SetWordWrap(false)
picker.hint:SetText(L["Click: put on the bar"])
picker.empty = picker:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
picker.empty:SetText(L["Nothing usable in your bags."])
-- scroll position, a thin bar along the right edge of the rows
picker.thumb = solid(picker, "ARTWORK")
picker.thumb:SetWidth(2)

-- The switch: "Auto best" (the best item for your role) or "Pinned" (the item you keep on the button).
-- Your own slots have no best item: "Remove slot" in its place.
picker.sw = CreateFrame("Frame", nil, picker, "BackdropTemplate")
picker.sw:SetHeight(SWITCH_H)
picker.sw:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
picker.seg = {}
for i, label in ipairs({ L["Auto best"], L["Pinned"], L["Remove slot"] }) do
	local s = CreateFrame("Button", nil, picker.sw)
	s:SetHeight(SWITCH_H - 4)
	s.fill = solid(s)
	s.fill:SetAllPoints()
	s.text = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	s.text:SetPoint("CENTER")
	s.text:SetText(label)
	s:SetScript("OnClick", function() picker.Switch(i) end)
	picker.seg[i] = s
end
picker.seg[1].tip = L["The best item in your bags for your role, chosen by itself; with the rotation on, the strongest one whose buff is not up yet."]
picker.seg[2].tip = L["Keep the item on the button now; a click on a row puts another one there."]
picker.seg[3].tip = L["Take this slot of your own off the bar."]
for _, s in ipairs(picker.seg) do
	s:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.text:GetText(), 1, 1, 1)
		GameTooltip:AddLine(self.tip, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	s:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- The item pinned on the picker's button (nil: Auto best), and its kind's own slot.
function picker.PinOf(r)
	local d = charData()
	if r.kind == "CUSTOM" then return r.custom and d.custom[r.custom] end
	local id = d.pins[r.kind]
	return id and items[id] and id or nil
end

-- Pins an item to the picker's button; toggle: a click on the pin of the item already pinned unpins it.
function picker.Pin(it, close, toggle)
	local r = picker.owner and picker.owner.entry
	if not r or not it or InCombatLockdown() then return end
	local d = charData()
	if r.kind == "CUSTOM" then
		if r.custom then d.custom[r.custom] = it.id end
	elseif toggle and d.pins[r.kind] == it.id then
		d.pins[r.kind] = nil
	else
		d.pins[r.kind] = it.id
	end
	rebuild()
	if close then closePicker() else picker.Fill() end
end

function picker.Switch(i)
	local r = picker.owner and picker.owner.entry
	if not r or InCombatLockdown() then return end
	local d = charData()
	if i == 1 then
		d.pins[r.kind] = nil
	elseif i == 2 then
		if picker.PinOf(r) or not r.id then return end
		d.pins[r.kind] = r.id
	else
		if r.custom and d.custom[r.custom] then table.remove(d.custom, r.custom) end
		closePicker()
		rebuild()
		return
	end
	rebuild()
	picker.Fill()
end

-- One row: a plain button the width of the picker (a click pins its item to the bar's button).
function picker.Row(i)
	if picks[i] then return picks[i] end
	local b = CreateFrame("Button", "ProcFlareConsPick" .. i, picker)
	b:SetHeight(ROW_H)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.sel = solid(b)
	b.sel:SetAllPoints()
	b.hover = solid(b, "HIGHLIGHT")
	b.hover:SetAllPoints()
	b.hover:SetVertexColor(1, 1, 1, 0.06)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(ROW_H - 5, ROW_H - 5)
	b.icon:SetPoint("LEFT", 6, 0)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.iconEdge = solid(b, "BORDER")
	b.iconEdge:SetPoint("TOPLEFT", b.icon, -1, 1)
	b.iconEdge:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
	b.iconEdge:SetVertexColor(0, 0, 0, 1)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(b.icon)
	b.cd:EnableMouse(false)
	b.cd:SetHideCountdownNumbers(true)
	-- the best item for your role: a small star on the icon
	b.star = b:CreateTexture(nil, "OVERLAY")
	b.star:SetTexture(ART .. "star")
	b.star:SetSize(10, 10)
	b.star:SetPoint("TOPLEFT", b.icon, -2, 2)
	b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 7, 1)
	b.name:SetJustifyH("LEFT")
	b.name:SetWordWrap(false)
	b.eff = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.eff:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 7, -1)
	b.eff:SetJustifyH("LEFT")
	b.eff:SetWordWrap(false)
	b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.count:SetJustifyH("RIGHT")
	b.count:SetWordWrap(false)
	-- the rotation's tag: "active" (its buff is up) or "covered", right of the name
	b.tag = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.tag:SetPoint("LEFT", b.name, "RIGHT", 5, 0)
	b.tag:SetWordWrap(false)
	-- the pin: a head and a needle, accent and solid when this item is pinned, faint otherwise
	b.pin = CreateFrame("Button", nil, b)
	b.pin:SetSize(16, ROW_H)
	b.pin:SetPoint("RIGHT", -5, 0)
	b.pin.head = b.pin:CreateTexture(nil, "ARTWORK")
	b.pin.head:SetTexture(ART .. "circle")
	b.pin.head:SetSize(8, 8)
	b.pin.head:SetPoint("CENTER", 0, 3)
	b.pin.needle = solid(b.pin, "ARTWORK")
	b.pin.needle:SetSize(2, 6)
	b.pin.needle:SetPoint("TOP", b.pin.head, "BOTTOM", 0, 1)
	b.count:SetPoint("RIGHT", b.pin, "LEFT", -4, 0)
	b.pin:SetScript("OnClick", function(self) picker.Pin(self:GetParent().entry, false, true) end)
	b.pin:SetScript("OnEnter", function(self)
		local on = self:GetParent().pinned
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(on and L["Pinned to the bar"] or L["Pin to the bar"], 1, 1, 1)
		GameTooltip:AddLine(on and L["Click: back to the best item for your role."] or L["Click: keep this item on the button."],
			nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnEnter", function(self)
		if not self.entry then return end
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetPoint("TOPLEFT", picker, "TOPRIGHT", 4, 0)
		GameTooltip:SetItemByID(self.entry.id)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- left or right: the item goes on the bar's button (a pin; "Auto best" undoes it)
	b:SetScript("OnClick", function(self)
		if not self.entry or InCombatLockdown() then return end
		picker.Pin(self.entry, true)
	end)
	picks[i] = b
	return b
end

closePicker = function()
	if InCombatLockdown() then return end
	for _, b in ipairs(picks) do b.entry = nil end
	picker.owner = nil
	picker:Hide()
end

-- Opens the picker beside its button: consBarPicker, or AUTO: above a horizontal bar's button (below
-- without room above), right of a vertical bar's (left without room). Clamped to the screen.
function picker.Place(owner)
	local s = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
	picker:SetScale(s)
	local mode = PICK_AT[db.consBarPicker] and db.consBarPicker or "AUTO"
	if mode == "AUTO" then
		local k = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local l, r, b, t = owner:GetLeft(), owner:GetRight(), owner:GetBottom(), owner:GetTop()
		local w, h = picker:GetWidth() * s, picker:GetHeight() * s
		if db.consBarDir == "DOWN" or db.consBarDir == "UP" then
			local noRight = r and r * k + 6 * s + w > UIParent:GetWidth()
			mode = (noRight and l and l * k - 6 * s - w >= 0) and "LEFT" or "RIGHT"
		else
			local noTop = t and t * k + 6 * s + h > UIParent:GetHeight()
			mode = (noTop and b and b * k - 6 * s - h >= 0) and "BELOW" or "ABOVE"
		end
	end
	local a = PICK_AT[mode]
	picker:ClearAllPoints()
	picker:SetPoint(a[1], owner, a[2], a[3], a[4])
end

-- Fills the picker for its button: list, rows from the scroll offset, sizes, colours.
function picker.Fill()
	local owner = picker.owner
	local r = owner and owner:IsShown() and owner.entry
	if not r or InCombatLockdown() then
		closePicker()
		return
	end
	local list = wipe(picker.list)
	if r.kind == "CUSTOM" then
		for _, it in pairs(items) do list[#list + 1] = it end
		tsort(list, function(a, b) return a.kind ~= b.kind and a.kind < b.kind or (a.kind == b.kind and a.id < b.id) end)
	else
		for _, it in ipairs(byKind[r.kind] or {}) do list[#list + 1] = it end
	end
	for i = MAX_PICKS + 1, #list do list[i] = nil end
	local n = #list
	picker.offset = max(0, min(picker.offset, n - PICK_ROWS))
	local shown = min(n, PICK_ROWS)
	local T, accent = picker.Theme()
	local pinned = picker.PinOf(r)
	local best = r.kind ~= "CUSTOM" and list[1]
	-- the rotation's tags, also while an item is pinned (the states of the buffs read last)
	local rotOn = Rot.CAN[r.kind] and db["consBarRotate" .. r.kind] and true or false
	if rotOn then
		wipe(rot.states)
		rot.Pick(r.kind)
	end
	local nameFont = (GameFontHighlight:GetFont())
	local smallFont = (GameFontHighlightSmall:GetFont())

	-- rows: what each shows, then the width they need at the smallest font sizes
	local need = 0
	for i = 1, max(shown, #picks) do
		local b = (i <= shown and picker.Row(i)) or picks[i]
		local it = i <= shown and list[i + picker.offset]
		if it then
			b.entry = it
			b.pinned = (it.id == pinned)
			b.icon:SetTexture(C.itemIcon(it.id))
			local q = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(it.id)
			local qr, qg, qb
			if q and readable(q) and C_Item.GetItemQualityColor then qr, qg, qb = C_Item.GetItemQualityColor(q) end
			b.name:SetText(C.itemName(it.id))
			if readable(qr) and readable(qg) and readable(qb) then b.name:SetTextColor(qr, qg, qb) else setColor(b.name, T.text) end
			b.eff:SetText(C.effectLine and C.effectLine(it.effect) or KIND_NAME[it.kind] or "")
			setColor(b.eff, T.text)
			local c = C.itemCount(it.id)
			b.count:SetText(readable(c) and ((GetLocale() == "ruRU" and "x" or "×") .. c) or "") -- Russian fonts lack "×"
			setColor(b.count, T.text)
			b.count:SetFont(smallFont, 11, "")
			-- the rotation: "active" / "covered"
			local state = rotOn and rot.states[it.id]
			b.tag:SetFont(smallFont, 9, "")
			b.tag:SetText(state == "active" and L["active"] or state == "covered" and L["covered"] or "")
			setColor(b.tag, state == "active" and accent or T.muted)
			b.star:SetShown(it == best)
			setColor(b.star, accent)
			local cur = it.id == r.id
			b.sel:SetVertexColor(accent[1], accent[2], accent[3], cur and 0.16 or 0)
			setColor(b.iconEdge, cur and accent or { 0, 0, 0, 1 })
			local pc = b.pinned and accent or T.text
			b.pin.head:SetVertexColor(pc[1], pc[2], pc[3], b.pinned and 1 or 0.3)
			b.pin.needle:SetVertexColor(pc[1], pc[2], pc[3], b.pinned and 1 or 0.3)
			local start, duration, enable = C_Container.GetItemCooldown(it.id)
			if readable(start) and readable(duration) and readable(enable) and enable ~= 0 and enable ~= false
				and duration > 1.5 then
				b.cd:SetCooldown(start, duration)
			else
				b.cd:Clear()
			end
			-- text room: icon (6 + 22 + 7), count, pin (5 + 16 + 4), 6 px to spare
			local fixed = 6 + (ROW_H - 5) + 7 + (b.count:GetStringWidth() or 0) + 4 + 16 + 5 + 6
				+ (state and ((b.tag:GetStringWidth() or 0) + 5) or 0)
			b.name:SetFont(nameFont, 9, "")
			b.eff:SetFont(smallFont, 8, "")
			need = max(need, fixed + max(b.name:GetStringWidth() or 0, b.eff:GetStringWidth() or 0))
			b.fixed = fixed
			b:Show()
		else
			b.entry, b.pinned = nil, nil
			b:Hide()
		end
	end

	-- header
	picker.title:SetText(KIND_NAME[r.kind])
	setColor(picker.title, T.text)
	local W = min(PICK_MAXW, max(PICK_W, math.ceil(need)))
	local UI = ns.UI or (LibStub and LibStub("BencepoUI-1.0", true))
	if UI and UI.TitleFont then UI:TitleFont(picker.title, "ProcFlare", 13, "GameFontNormal") end
	local titleFile = picker.title:GetFont()
	if titleFile and not fitText(picker.title, titleFile, 13, 9, W - 40) then
		W = min(PICK_MAXW, math.ceil(picker.title:GetStringWidth() + 40))
	end
	local tw = (picker.title:GetStringWidth() or 0)
	picker.logo:ClearAllPoints()
	picker.logo:SetPoint("TOPLEFT", floor((W - (16 + 7 + tw)) / 2), -floor((HEAD_H - 16) / 2))
	picker.title:ClearAllPoints()
	picker.title:SetPoint("LEFT", picker.logo, "RIGHT", 7, 0)

	-- switch: Auto best | Pinned (your own slots: Remove slot)
	local y = -HEAD_H - 5
	local custom = r.kind == "CUSTOM"
	local segs = custom and { 3 } or { 1, 2 }
	local showSwitch = not custom or (r.custom and r.id)
	for _, s in ipairs(picker.seg) do s:Hide() end
	picker.sw:SetShown(showSwitch and true or false)
	if showSwitch then
		local x = 2
		for _, i in ipairs(segs) do
			local s = picker.seg[i]
			s.text:SetFont(smallFont, 10, "")
			local on = (i == 1 and not pinned) or (i == 2 and pinned)
			s:SetWidth(floor((s.text:GetStringWidth() or 40) + 18))
			s:ClearAllPoints()
			s:SetPoint("LEFT", picker.sw, "LEFT", x, 0)
			s.fill:SetVertexColor(accent[1], accent[2], accent[3], on and 1 or 0)
			if on then s.text:SetTextColor(0.04, 0.03, 0.02) else setColor(s.text, T.text) end
			s.text:SetShadowOffset(on and 0 or 1, on and 0 or -1) -- dark text on the accent needs no shadow
			x = x + s:GetWidth()
			s:Show()
		end
		picker.sw:SetWidth(x + 2)
		picker.sw:ClearAllPoints()
		picker.sw:SetPoint("TOP", 0, y)
		picker.sw:SetBackdropColor(T.well[1], T.well[2], T.well[3], 1)
		picker.sw:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		y = y - SWITCH_H - 4
	end

	-- rows, each text at the largest size that fits (never cut)
	for i = 1, shown do
		local b = picks[i]
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 1, y - (i - 1) * ROW_H)
		b:SetPoint("TOPRIGHT", -1, y - (i - 1) * ROW_H)
		local room = W - 2 - b.fixed
		fitText(b.name, nameFont, 12, 9, room)
		fitText(b.eff, smallFont, 10, 8, room)
	end
	picker.empty:SetShown(n == 0)
	setColor(picker.empty, T.muted)
	picker.empty:ClearAllPoints()
	picker.empty:SetPoint("TOP", 0, y - 7)
	local rowsH = max(1, shown) * ROW_H
	-- scroll position
	picker.thumb:SetShown(n > PICK_ROWS)
	if n > PICK_ROWS then
		local th = max(12, floor(rowsH * PICK_ROWS / n))
		picker.thumb:ClearAllPoints()
		picker.thumb:SetPoint("TOPRIGHT", -1, y - floor((rowsH - th) * picker.offset / (n - PICK_ROWS)))
		picker.thumb:SetHeight(th)
		setColor(picker.thumb, accent, 0.7)
	end

	-- frame and footer
	setColor(picker.bg, T.bg, 0.97)
	setColor(picker.head, T.well)
	setColor(picker.headLine, T.line)
	setColor(picker.footLine, T.line)
	picker.edge:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
	fitText(picker.hint, smallFont, 10, 8, W - 12)
	setColor(picker.hint, T.muted)
	picker:SetSize(W, -y + rowsH + 4 + FOOT_H)
end

openPicker = function(owner)
	if InCombatLockdown() then return end
	if picker:IsShown() and picker.owner == owner then
		closePicker()
		return
	end
	picker.owner = owner
	picker.offset = 0
	picker.Fill()
	if not picker.owner then return end
	picker.Place(owner)
	picker.idle = 0
	picker:Show()
end

-- the mouse wheel scrolls a list longer than PICK_ROWS (attributes change: out of combat only)
picker:SetScript("OnMouseWheel", function(self, delta)
	if InCombatLockdown() or not self.owner then return end
	local n = #self.list
	local o = max(0, min(self.offset - delta, n - PICK_ROWS))
	if o ~= self.offset then
		self.offset = o
		self.Fill()
	end
end)

-- closes by itself when the mouse has left it for two seconds
picker:SetScript("OnUpdate", function(self, elapsed)
	if self:IsMouseOver() or (self.owner and self.owner:IsMouseOver()) then
		self.idle = 0
	else
		self.idle = (self.idle or 0) + elapsed
		if self.idle > 2 then closePicker() end
	end
end)

---------------------------------------------------------------- updates
local function applyLayout()
	if not db or InCombatLockdown() then return end
	local s = (db.consBarScale or 100) / 100
	bar:SetScale(s)
	bar:ClearAllPoints()
	local p = db.consBarPos
	if p and p[3] == 2 then
		bar:SetPoint(CORNER[db.consBarDir] or "TOPLEFT", UIParent, "BOTTOMLEFT", p[1] / s, p[2] / s)
	elseif p then
		bar:SetPoint("CENTER", UIParent, "CENTER", p[1] / s, p[2] / s) -- saved before #27's move fix: the centre
	else
		bar:SetPoint("CENTER", UIParent, "CENTER", 0, -190)
	end
end

-- consBarPos = { x, y, 2 }: the corner the buttons start from (CORNER, by direction) at x, y in UIParent
-- units from its bottom left. A bar that gains or loses buttons keeps that corner where it was snapped
-- (a centre anchor moved both edges). nil when the bar has no place on the screen yet.
local function cornerPos(point)
	local l, r, b, t = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
	if not (l and r and b and t) then return nil end
	local s = bar:GetScale()
	local x = point:find("RIGHT") and r or l
	local y = point:find("BOTTOM") and b or t
	return { x * s, y * s, 2 }
end

-- Blizzard's action bar frames are a little larger than their buttons, so a snap to a bar's edge
-- leaves our buttons a few pixels off theirs (Ben's tests of #42 and #44). After the snap (UI:Snap,
-- Edit Mode or move mode), an edge of the bar within the toolkit's snap range of a shown action
-- button's edge moves exactly onto it: level with its top or bottom, or against its side with no gap.
-- Only with Edit Mode's Snap on; the toolkit's snapping is left as it is. Without a button to snap to,
-- the corner is rounded to whole screen pixels.
local ACTION_BUTTONS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "BT4Button", "DominosActionButton" }
local BUTTON_SNAP = 12 -- screen pixels, as the toolkit's Edit Mode snap

-- The shown action buttons: Blizzard's (also from the Edit Mode bars' own lists), Bartender, Dominos.
local function eachActionButton(fn)
	for _, prefix in ipairs(ACTION_BUTTONS) do
		for i = 1, (prefix == "BT4Button" and 180) or (prefix == "DominosActionButton" and 168) or 12 do
			local o = _G[prefix .. i]
			if o and o.IsVisible and o:IsVisible() then fn(o) end
		end
	end
	---@diagnostic disable-next-line: undefined-field
	local m = _G.EditModeManagerFrame
	if m and type(m.registeredSystemFrames) == "table" then
		for _, sys in ipairs(m.registeredSystemFrames) do
			if type(sys) == "table" and type(sys.actionButtons) == "table" then
				for _, o in ipairs(sys.actionButtons) do
					if type(o) == "table" and o.IsVisible and o:IsVisible() then fn(o) end
				end
			end
		end
	end
end

-- The size and spacing of the action buttons the bar was dropped next to (in the bar's units), or nil.
-- Ben's test (Dec 2026): snapped edges alone did not look flush, because our buttons were 36 px and
-- the action buttons larger; next to them the bar takes their size and spacing.
local function neighbourSize(range)
	local l, r, b, t = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
	if not (l and r and b and t) then return end
	local scale = bar:GetEffectiveScale()
	local near, best
	local all = {}
	eachActionButton(function(o)
		local ol, or_, ob, ot = o:GetLeft(), o:GetRight(), o:GetBottom(), o:GetTop()
		if not (ol and or_ and ob and ot) then return end
		local k = o:GetEffectiveScale() / scale
		ol, or_, ob, ot = ol * k, or_ * k, ob * k, ot * k
		all[#all + 1] = { ol, or_, ob, ot }
		local dx = math.max(ol - r, l - or_, 0)
		local dy = math.max(ob - t, b - ot, 0)
		local d = dx + dy
		if d <= range and (not best or d < best) then best, near = d, all[#all] end
	end)
	if not near then return end
	local size = near[2] - near[1]
	-- the spacing: the closest neighbour of that button in the same row (or column)
	local gap
	for _, o in ipairs(all) do
		if math.abs(o[4] - near[4]) < 1 and o[1] > near[2] then
			local g = o[1] - near[2]
			if not gap or g < gap then gap = g end
		elseif math.abs(o[1] - near[1]) < 1 and o[4] < near[3] then
			local g = near[3] - o[4]
			if not gap or g < gap then gap = g end
		end
	end
	return size, gap
end

local function snapToButtons()
	---@diagnostic disable-next-line: undefined-field
	local m = _G.EditModeManagerFrame
	local ok, on = false, false
	if m and m.IsSnapEnabled then ok, on = pcall(m.IsSnapEnabled, m) end
	if ok and on then
		local size, gap = neighbourSize(BUTTON_SNAP * UIParent:GetEffectiveScale() / bar:GetEffectiveScale())
		if size and size > 10 and (math.abs(size - (db.consBarButton or SIZE)) > 0.5
			or (gap and math.abs(gap - (db.consBarGap or GAP)) > 0.5)) then
			db.consBarButton = size
			if gap and gap < 20 then db.consBarGap = gap end
			rebuild()
		end
	end
	local l, r, b, t = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
	if not (l and r and b and t) then return end
	local scale = bar:GetEffectiveScale()
	local range = BUTTON_SNAP * UIParent:GetEffectiveScale() / scale
	local dx, dy
	local function nearest(best, d)
		if math.abs(d) <= range and (not best or math.abs(d) < math.abs(best)) then return d end
		return best
	end
	if ok and on then
		eachActionButton(function(o)
			local ol, or_, ob, ot = o:GetLeft(), o:GetRight(), o:GetBottom(), o:GetTop()
			if not (ol and or_ and ob and ot) then return end
			local k = o:GetEffectiveScale() / scale
			ol, or_, ob, ot = ol * k, or_ * k, ob * k, ot * k
			-- icon edges to icon edges (the 1 px border outside ours is left out, as their border art)
			-- beside the buttons: top and bottom edges level, or ours against their side
			if ob - range <= t and b <= ot + range then
				dy = nearest(nearest(dy, ot - t), ob - b)
				dx = nearest(nearest(dx, ol - r), or_ - l)
			end
			-- above or below them: left and right edges level, or ours against their top or bottom
			if ol - range <= r and l <= or_ + range then
				dx = nearest(nearest(dx, ol - l), or_ - r)
				dy = nearest(nearest(dy, ob - t), ot - b)
			end
		end)
	end
	-- an edge that lines up with a button keeps its exact place; the other one goes on a whole pixel
	local x = dx and (l + dx) or toPixel(l, scale)
	local y = dy and (t + dy) or toPixel(t, scale)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function savePlace()
	if not InCombatLockdown() then snapToButtons() end
	db.consBarPos = cornerPos(CORNER[db.consBarDir] or "TOPLEFT") or db.consBarPos
	applyLayout()
end

-- ProcFlare's move mode: a handle over the bar to drag it (snaps like in Edit Mode, UI:Snap). Not
-- while Edit Mode shows its own mover, which takes the drag then.
-- Exactly the buttons (Ben's test of #44), the label above it.
local handle = CreateFrame("Frame", nil, bar)
handle:SetAllPoints()
handle:SetFrameLevel(bar:GetFrameLevel() + 30)
handle:EnableMouse(true)
handle:RegisterForDrag("LeftButton")
handle.bg = handle:CreateTexture(nil, "BACKGROUND")
handle.bg:SetAllPoints()
handle.bg:SetColorTexture(0.1, 0.4, 0.8, 0.35)
handle.text = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
handle.text:SetPoint("BOTTOMLEFT", handle, "TOPLEFT", 0, 3)
handle.text:SetText(L["Consumables bar: drag to move"])
handle:Hide()
handle:SetScript("OnDragStart", function()
	if not InCombatLockdown() then bar:StartMoving() end
end)
handle:SetScript("OnDragStop", function()
	bar:StopMovingOrSizing()
	if InCombatLockdown() then return end
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.Snap then UI:Snap(bar) end
	savePlace()
end)

local function setPlaceholder()
	placeholder = editing or moving
	handle:SetShown(moving and not editing)
end

local queued = false
local function queue()
	if queued then return end
	queued = true
	C_Timer.After(0.3, function()
		queued = false
		if InCombatLockdown() then
			dirty = true
			readAuras()
			paintAll()
		else
			rebuild()
		end
	end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
	-- switched off in combat: the bar goes away when the fight ends
	if not (db and (db.consBar or (dirty and event == "PLAYER_REGEN_ENABLED"))) then return end
	-- the game sends this all the time, for every addon's spells: only the spell texts the bar waits for
	-- rebuild (Dec 25, SpikeSpotter: a rebuild on each of them)
	if event == "SPELL_DATA_LOAD_RESULT" then
		if not (ns.ConsWaitsFor and ns.ConsWaitsFor(unit)) then return end
	end
	if event == "PLAYER_REGEN_DISABLED" then
		-- fires right before the lock: the picker's secure buttons can still be hidden
		closePicker()
		ns.ConsBarAlpha(true)
		return
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.ConsBarAlpha(false)
		if dirty then rebuild() end
		return
	elseif event == "UNIT_AURA" then
		if unit ~= "player" then return end
		readAuras()
		paintAll()
		-- the glow and the rotation follow your buffs (out of combat, while the warnings are on or a button rotates)
		if not (ns.ConsActive and ns.ConsActive()) and not glowing and not rot.on then return end
	elseif event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then
		paintAll()
		-- the rotation skips an item on cooldown while another is ready
		if not (rot.on and event == "BAG_UPDATE_COOLDOWN") then return end
	elseif event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then
		return
	elseif event == "PLAYER_CONTROL_LOST" then
		-- a flight path takes a moment to show in UnitOnTaxi
		C_Timer.After(1, queue)
	end
	queue()
end)

-- for Consumables.lua: ready check, instance, preview, settings
ns.ConsBarQueue = queue

function ns.ConsBarInit(saved, prefix)
	db, PREFIX = saved, prefix
	C = ns.Cons
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	applyLayout()
	-- your own buffs and weapon only: for every unit these fire all the time in a raid
	for _, e in ipairs({ "UNIT_AURA", "UNIT_INVENTORY_CHANGED" }) do
		pcall(events.RegisterUnitEvent, events, e, "player")
	end
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN",
		"PLAYER_EQUIPMENT_CHANGED", "SPELLS_CHANGED", "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP",
		"GROUP_ROSTER_UPDATE", "CHARACTER_POINTS_CHANGED", "SPELL_DATA_LOAD_RESULT", "ZONE_CHANGED_NEW_AREA",
		"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UPDATE_BINDINGS" }) do
		pcall(events.RegisterEvent, events, e)
	end
	-- buff timers count down
	C_Timer.NewTicker(1, function()
		if bar:IsShown() then
			for _, b in pairs(buttons) do
				if b:IsShown() and b.entry and b.entry.id then paint(b) end
			end
		end
	end)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.EditMode then
		UI:EditMode(bar, { addon = "ProcFlare", label = L["ProcFlare consumables bar"], theme = ns.T, pad = 0,
			onEnter = function()
				if not db.consBar then return false end
				closePicker()
				editing = true
				setPlaceholder()
				rebuild()
			end,
			onExit = function()
				editing = false
				setPlaceholder()
				rebuild()
			end,
			onMoved = savePlace,
			sliders = { { L["Size"], 50, 200, 10, function() return db.consBarScale end,
				function(v)
					db.consBarScale = v
					applyLayout()
					if ns.win then ns.win:Refresh() end
				end, function(v) return v .. " %" end, L["Size of the consumables bar in percent."] } } })
	end
	rebuild()
end

-- /pfl cons (after the watcher's lines): what the bar reads, to check it against the game.
function ns.ConsBarDebug()
	local p = PREFIX or "ProcFlare: "
	if not C or InCombatLockdown() then return end
	print(p .. "bar: " .. tostring(db.consBar))
	scan()
	for _, k in ipairs(KINDS) do
		local list = byKind[k[1]]
		if list then
			local names = {}
			for _, it in ipairs(list) do names[#names + 1] = format("%s (%d)", C.itemName(it.id), it.id) end
			print(p .. format("  %s: %s", k[1], table.concat(names, ", ")))
		end
	end
end

-- After a profile switch or import: place, layout and items again.
-- Defaults for what a loaded profile does not hold.
function ns.ConsBarDefaults()
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
end

-- ProcFlare's move mode on or off (setMoving): sample buttons and a handle to drag, while the bar is
-- on. Out of combat only (secure buttons); the end of combat rebuilds.
function ns.ConsBarMove(on)
	moving = (on and db and db.consBar) and true or false
	setPlaceholder()
	if InCombatLockdown() then
		dirty = true
		return
	end
	if moving then closePicker() end
	rebuild()
end

function ns.ConsBarRefresh()
	shownBy = nil
	applyLayout()
	rebuild()
end

-- The tiles in the settings (Consumables tab, Ben's design of Dec 2026): what a kind's icon shows there,
-- the best item in your bags, else a sample item. Returns the texture and the item's name (nil: none).
function ns.ConsBarIcon(kind)
	local it = byKind[kind] and byKind[kind][1]
	if kind == "CUSTOM" and db then
		local id = charData().custom[1]
		it = id and { id = id }
	end
	if it and C then return C.itemIcon(it.id) or QUESTION, C.itemName(it.id) end
	local sample = SAMPLE_ITEM[kind]
	return (sample and C_Item.GetItemIconByID and C_Item.GetItemIconByID(sample)) or QUESTION, nil
end
-- the kinds for the tiles: key, name (read only)
-- the bags read again for the tiles (the bar reads them only while it is on)
function ns.ConsBarScan()
	if db and C and not db.consBar and not InCombatLockdown() then scan() end
end

-- the warning a tile's "Warn" switch stands for (Consumables.lua, consKind<KEY>); kinds without one
-- show no switch. Dragonbreath Chili, drinks and class reagents have theirs in the warnings section.
local WARN_OF = { FLASK = "FLASK", ELIXIR = "ELIXIR", SCROLL = "SCROLL", BUFFFOOD = "FOOD", WEAPON = "WEAPON",
	HEALING = "HEALPOT", MANA = "MANAPOT", EXPLOSIVE = "BOMB" }
local WARN_TIP = {
	FLASK = L["Glows in a dungeon or raid when you have no flask on."],
	ELIXIR = L["Glows when an elixir your role wants is missing (one per stat, none for a stat a class buff gives)."],
	SCROLL = L["Glows when a scroll your role wants is missing."],
	BUFFFOOD = L["Glows when you are not Well Fed. Dragonbreath Chili and drinks: the Warnings page."],
	WEAPON = L["Glows when your main hand has no weapon oil or stone."],
	HEALING = L["Red count below the limit on the Warnings page, and one chat line when you enter an instance."],
	MANA = L["Red count below the limit on the Warnings page, and one chat line when you enter an instance."],
	EXPLOSIVE = L["Red count below the limit on the Warnings page, and one chat line when you enter an instance."],
}
local TILE_GAP = 6
local TILE_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }

-- Settings: the tiles, one per kind, with the bar's and the warnings' main switches above them.
function ns.ConsBarGrid(win, LX, R)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	local sec = win:Section("constiles", L["Items on the bar"], 40, "bag")
	local width = (sec:GetWidth() or 0) > 0 and sec:GetWidth() or 520
	local inner = width - 2 * LX
	-- four columns where the width allows, at least two
	local cols = max(2, min(4, floor((inner + TILE_GAP) / (104 + TILE_GAP))))
	local w = floor((inner - TILE_GAP * (cols - 1)) / cols)
	local rows = floor((#KINDS + cols - 1) / cols)
	-- the name gets the room it needs (two lines when it must), the same for every tile; the rest is
	-- compact: the switches right under it, the icon beside them (Ben: little space above and below)
	local nameH = 12
	local probe = sec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	probe:SetWidth(w - 8)
	probe:SetWordWrap(true)
	for _, k in ipairs(KINDS) do
		probe:SetText(k[1] == "CUSTOM" and L["Your own slots"] or k[2])
		nameH = max(nameH, math.ceil(probe:GetStringHeight() or 0))
	end
	probe:Hide()
	local TILE_H = nameH + 50
	sec:Check(LX, -6, L["Consumables bar"], L["A bar with one button per kind of consumable: the best item in your bags, its count, cooldown and buff time. Left-click uses it; right-click chooses the item. Only items your character can use. Key bindings: Esc > Key Bindings > ProcFlare consumables."],
		function() return db.consBar end, function(v)
			db.consBar = v
			closePicker()
			rebuild()
		end)
	sec:Check(R, -6, L["Warnings in instances"], L["In a dungeon or raid, and for two minutes after a ready check, the bar's buttons glow for the flask, elixirs, Well Fed food and weapon oil or stone your role is missing. Out of combat the bar then shows, whatever its own setting says. Which kinds: \"Warn\" on the tiles."], function() return db.consGlow end, function(v)
			db.consGlow = v
			if ns.ConsRefresh then ns.ConsRefresh() end
		end)
	local T = sec.T
	local tiles = {}
	for i, k in ipairs(KINDS) do
		local kind, name = k[1], (k[1] == "CUSTOM" and L["Your own slots"] or k[2])
		local col, row = (i - 1) % cols, floor((i - 1) / cols)
		local x, y = LX + col * (w + TILE_GAP), -32 - row * (TILE_H + TILE_GAP)
		local tile = CreateFrame("Frame", nil, sec, "BackdropTemplate")
		tile:SetSize(w, TILE_H)
		tile:SetPoint("TOPLEFT", x, y)
		tile:SetBackdrop(TILE_BACKDROP)
		if UI and UI.Paint then
			UI:Paint(tile, T.panel, nil, T.line)
		else
			tile:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 1)
			tile:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		end
		-- the name centred along the top; never cut: the smaller font, then two lines
		local fs = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("TOP", 0, -5)
		fs:SetWidth(w - 8)
		fs:SetWordWrap(true)
		fs:SetText(name)
		fs:SetTextColor(T.text[1], T.text[2], T.text[3])
		-- the icon, with what it shows on mouseover
		local hold = CreateFrame("Frame", nil, tile)
		hold:SetSize(32, 32)
		hold:SetPoint("BOTTOMLEFT", 8, 6)
		local icon = hold:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		if UI and UI.SkinIcon then UI:SkinIcon(icon, hold, T) end
		hold:EnableMouse(true)
		hold:SetScript("OnEnter", function(self)
			local _, item = ns.ConsBarIcon(kind)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(name, 1, 1, 1)
			GameTooltip:AddLine(item and format(L["On the bar: %s"], item) or L["None in your bags."], nil, nil, nil, true)
			GameTooltip:Show()
		end)
		hold:SetScript("OnLeave", function() GameTooltip:Hide() end)
		-- the two switches, right of the icon; short labels, the full name in the tooltip
		local barKey, warnKey = "consBarKind" .. kind, WARN_OF[kind] and ("consKind" .. WARN_OF[kind])
		local sx = x + 48
		local on = sec:Check(sx, y - nameH - 8, format(L["%s: on the bar"], name), kind == "CUSTOM"
			and L["Your own slots on the bar (right-click a button of the bar to add one)."]
			or L["A button for it on the bar, with the best item in your bags. Off: it shows only while its warning has something missing."], function() return db[barKey] ~= false end, function(v)
				db[barKey] = v
				rebuild()
			end)
		on.label:SetText(L["Bar"])
		on.label:SetFontObject("GameFontHighlightSmall")
		on:SetHitRectInsets(0, -30, -3, -3)
		on:SetFrameLevel(tile:GetFrameLevel() + 2)
		if warnKey then
			local warn = sec:Check(sx, y - nameH - 28, format(L["%s: warn"], name), WARN_TIP[kind],
				function() return db[warnKey] ~= false end, function(v)
					db[warnKey] = v
					if ns.ConsRefresh then ns.ConsRefresh() end
				end)
			warn.label:SetText(L["Warn"])
			warn.label:SetFontObject("GameFontHighlightSmall")
			warn:SetHitRectInsets(0, -36, -3, -3)
			warn:SetFrameLevel(tile:GetFrameLevel() + 2)
		end
		tiles[#tiles + 1] = { kind = kind, icon = icon, key = barKey }
	end
	sec.h = 32 + rows * (TILE_H + TILE_GAP) - TILE_GAP + 6
	if win.Relayout then win:Relayout() end
	local function paintIcons()
		for _, t in ipairs(tiles) do
			t.icon:SetTexture((ns.ConsBarIcon(t.kind)))
			local shown = db[t.key] ~= false
			t.icon:SetDesaturated(not shown)
			t.icon:SetAlpha(shown and 1 or 0.45)
		end
	end
	win:OnRefresh(paintIcons)
	sec:HookScript("OnShow", function()
		ns.ConsBarScan()
		paintIcons()
	end)
end

-- Settings: the Bar page of ProcFlare's Consumables tab: the bar's layout (with the picker's place), when
-- it shows, the potion rotation. The bar's main switch is above the tiles (ns.ConsBarGrid, Items page).
function ns.ConsBarOptions(win, LX, R)
	local sec = win:Section("consbar", L["Bar layout"], 266, "grid")
	local function set(key, layout)
		return function(v)
			db[key] = v
			if layout then applyLayout() end
			rebuild()
		end
	end
	local function pct(v) return v .. " %" end
	sec:Dropdown(LX, -6, L["Direction"], 170, { { "RIGHT", L["Left to right"] }, { "LEFT", L["Right to left"] },
		{ "DOWN", L["Top to bottom"] }, { "UP", L["Bottom to top"] } }, function() return db.consBarDir end,
		function(v)
			-- the corner the buttons now start from stays where it is on the screen
			local c = bar:IsShown() and cornerPos(CORNER[v] or "TOPLEFT")
			db.consBarDir = v
			if c then db.consBarPos = c end
			applyLayout()
			rebuild()
		end,
		L["The way the buttons run. After \"Per row\" buttons a new row (or column) starts."])
	sec:Slider(R, -10, L["Bar size"], 50, 200, 10, function() return db.consBarScale end, set("consBarScale", true),
		L["Size of the whole bar in percent."], 170, pct)
	sec:Slider(LX, -54, L["Per row"], 1, 24, 1, function() return db.consBarPerRow end, set("consBarPerRow"),
		L["Buttons in a row (in a column when they run up or down) before the next one starts."], 170)
	sec:Slider(R, -54, L["Button size"], 24, 56, 2, function() return db.consBarButton end, set("consBarButton"),
		L["Size of one button in pixels, before the bar size. Dropped next to action buttons with Snap on, the bar takes their size and spacing."], 170)
	sec:Slider(LX, -92, L["Spacing"], 0, 16, 1, function() return db.consBarGap end, set("consBarGap"),
		L["Space between the buttons in pixels."], 170)
	sec:Slider(R, -92, L["Background opacity"], 0, 100, 5, function() return db.consBarBgAlpha end, set("consBarBgAlpha"),
		L["How solid the background is."], 170, pct)
	sec:Slider(LX, -130, L["Opacity in combat"], 0, 100, 5, function() return db.consBarAlphaIn end, function(v)
		db.consBarAlphaIn = v
		ns.ConsBarAlpha()
	end, L["How solid the bar is in combat. 0: invisible, but still clickable and its key bindings work."], 170, pct)
	sec:Slider(R, -130, L["Opacity out of combat"], 0, 100, 5, function() return db.consBarAlphaOut end, function(v)
		db.consBarAlphaOut = v
		ns.ConsBarAlpha()
	end, L["How solid the bar is out of combat."], 170, pct)
	sec:Check(LX, -170, L["Background"], L["A background behind the bar, in the colour and opacity set here."],
		function() return db.consBarBack end, set("consBarBack"))
	sec:Check(R, -170, L["Coloured borders"], L["Button borders in the colour below (the window's accent until you pick one); off: black."], function() return db.consBarBorder end, set("consBarBorder"))
	sec:Swatch(LX, -196, L["Background colour"], L["The colour behind the bar."],
		function() return db.consBarBgColor or BG end, function(c)
			db.consBarBgColor = { c[1], c[2], c[3] }
			rebuild()
		end)
	sec:Swatch(R, -196, L["Border colour"], L["The colour of the button borders."],
		function() return ns.ConsBarBorderColor() end, function(c)
			db.consBarBorderColor = { c[1], c[2], c[3] }
			rebuild()
		end)
	sec:Dropdown(LX, -220, L["Picker position"], 170, { { "AUTO", L["Auto"] }, { "ABOVE", L["Above"] }, { "BELOW", L["Below"] },
		{ "RIGHT", L["Right"] }, { "LEFT", L["Left"] } }, function() return db.consBarPicker or "AUTO" end, function(v)
			db.consBarPicker = v
			closePicker()
		end, L["Where the item picker opens next to its button (right-click a button). Auto: above the button on a horizontal bar (below without room above), to the right on a vertical bar (left without room)."])
	local reset = sec:Button(L["Default colours"], 140, function()
		db.consBarBgColor, db.consBarBorderColor = nil, nil
		rebuild()
		if ns.win then ns.win:Refresh() end
	end, L["Background and borders in ProcFlare's colours again."])
	reset:SetPoint("TOPLEFT", R, -236)

	local vis = win:Section("consbarshow", L["When the bar shows"], 112, "eye")
	vis:Dropdown(LX, -6, L["Show"], 200, { { "ALWAYS", L["Always"] }, { "COMBAT", L["Only in combat"] },
		{ "NOCOMBAT", L["Only out of combat"] } }, function() return db.consBarShow end, set("consBarShow"),
		L["In combat the bar shows and hides by itself; its key bindings work while it is hidden."])
	vis:Check(R, -8, L["Only in dungeons and raids"], L["Hidden outside instances."], function() return db.consBarInstance end,
		set("consBarInstance"))
	vis:Check(R, -32, L["Only in a group"], L["Hidden while you play alone."], function() return db.consBarGroup end,
		set("consBarGroup"))
	vis:Check(LX, -56, L["Hidden while dead"], L["Also as a ghost."], function() return db.consBarHideDead end,
		set("consBarHideDead"))
	vis:Check(R, -56, L["Hidden on a flight path"], nil, function() return db.consBarHideTaxi end, set("consBarHideTaxi"))
	vis:Text(LX, -82, L["Right-click a button to choose its item. Place it: Esc > Edit Mode (Snap on: it snaps to your action buttons). Keys: Esc > Key Bindings > ProcFlare consumables."], 470)
	-- the potion rotation (Ben, Dec 24): one switch per kind that can rotate
	if ns.ConsPage then ns.ConsPage("rotate") end -- its own page (Ben, Dec 25)
	local rs = win:Section("consrotate", L["Potion rotation"], 116, "refresh")
	for i, k in ipairs(Rot.KINDS) do
		local kind, key = k[1], "consBarRotate" .. k[1]
		rs:Check(i % 2 == 1 and LX or R, -6 - floor((i - 1) / 2) * 24, format(L["Rotate: %s"], KIND_NAME[kind]),
			format(L["The button shows the strongest %s in your bags whose buff is not up yet, then the next one. One already up, or covered by a stronger buff of the same kind (same stat, same school), is skipped; with all of them up it shows the one that runs out first, dimmed. In combat it waits for the end of the fight (a check marks a buff that is up). A pinned item stops it."],
				GetLocale() == "deDE" and KIND_NAME[kind] or KIND_NAME[kind]:lower()),
			function() return db[key] and true or false end, function(v)
				db[key] = v
				rebuild()
			end)
	end
	rs:Text(LX, -80, L["Off: the button keeps the best item for your role, as before."], 470)
end
