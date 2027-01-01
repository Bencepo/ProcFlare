-- ProcFlare
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- Lightweight proc alerts:
--   * Clearcasting: big pulsing icon above your character, sound and a short
--     screen-edge flash, shown as long as the buff lasts
--   * other procs (weapon enchants such as Crusader, trinkets, talents): a small
--     icon with countdown under it, and a softer sound
--   * debuff procs from you on your target (Icy Chill, Spell Vulnerability)
--   * optional proc counter: each proc in this fight and the last fight
-- A "proc" is any new buff on you that lasts a short time (30 s by default),
-- comes from you and was not cast by you just before. No list to maintain:
-- new weapons and trinkets are picked up on their own.
-- Procs you do not care about are muted in the move mode with a right-click.

local ADDON, ns = ...
local L = ns.L
local floor, min, max, huge = math.floor, math.min, math.max, math.huge
local format = string.format
local tconcat, tinsert, tremove, tsort = table.concat, table.insert, table.remove, table.sort
local ipairs, pairs, pcall, tonumber, tostring, type, wipe = ipairs, pairs, pcall, tonumber, tostring, type, wipe
local date, GetTime, time = date, GetTime, time
local issecret = issecretvalue or function() return false end
local PREFIX = "|cff4fb3ffProcFlare:|r "

local DEFAULTS = {
	clearcasting = true, -- Clearcasting alert
	procs = true,        -- alerts for other procs
	onlyMine = true,     -- only buffs that come from you (weapon, trinket, talent)
	targetProcs = true,  -- debuff procs from you on your target (Icy Chill, Spell Vulnerability)
	maxDuration = 30,    -- longest buff that still counts as a proc, in seconds
	ccSound = -1,        -- sound for Clearcasting (0 = none, below 0 = ProcFlare's own sound file)
	procSound = -2,      -- sound for other procs
	volume = 100,        -- volume of ProcFlare's own sounds in percent (25, 50, 75, 100)
	channel = "SFX",     -- sound channel: WoW's volume slider for it applies too
	flash = true,        -- screen-edge flash on Clearcasting
	scale = 100,         -- size in percent
	showMinimap = true,  -- minimap button
	reactive = true,     -- abilities that open up after a dodge, parry or block (Overpower, Riposte ...)
	counter = false,     -- proc counter window: this fight and the last fight
	counterReset = true, -- the counter starts over when a fight starts
}

local _, CLASS = UnitClass("player")

-- The big alert: Clearcasting and its kin, procs that make the next spell free or instant.
-- Omen of Clarity (druid), Arcane Concentration (mage), Elemental Focus (shaman) and
-- Shadow Trance from Nightfall (warlock: the next Shadow Bolt is instant).
local BIG = {
	DRUID = { id = 16870, label = "Clearcasting" },
	MAGE = { id = 12536, label = "Clearcasting" },
	SHAMAN = { id = 16246, label = "Clearcasting" },
	WARLOCK = { id = 17941, label = "Shadow Trance", color = { 0.75, 0.4, 1 } },
}
local BIG_PROC = BIG[CLASS] or BIG.DRUID
local HAS_BIG = BIG[CLASS] ~= nil
local BIG_COLOR = BIG_PROC.color or { 0.45, 0.75, 1 }
local CC_IDS = { 16870, 12536, 16246, 17941 }
local CC_SET = {}
for _, id in ipairs(CC_IDS) do CC_SET[id] = true end
local EMPTY = {}

-- Abilities that only open up for a few seconds after a dodge, parry or block. The
-- first id names the spell; any rank known counts. Only the player's class is used.
local REACTIVE = {
	WARRIOR = { { 7384, 7887, 11584, 11585 }, { 6572, 6574, 7379, 11600, 11601, 25288 } }, -- Overpower, Revenge
	ROGUE = { { 14251 } }, -- Riposte
	HUNTER = { { 1495, 14269, 14270, 14271 }, { 19306, 20909, 20910 } }, -- Mongoose Bite, Counterattack
}
local REACTIVE_WINDOW = 5 -- seconds the game keeps them open

-- Known proc buffs of each class. Short buffs are found on their own, but Forever hides
-- buff details in combat; these are then asked for by spell id, so they still show.
local WATCH = {
	ALL = { 20007 }, -- Holy Strength (Crusader enchant)
	WARRIOR = { 12966, 12967, 12968, 12969, 12970, 12880, 14201, 14202, 14203, 14204 }, -- Flurry, Enrage
	SHAMAN = { 16257, 16277, 16278, 16279, 16280 }, -- Flurry
	PALADIN = { 20050, 20052, 20053, 20054, 20055, 20128, 20131, 20132, 20133, 20134 }, -- Vengeance, Redoubt
	ROGUE = { 14143, 14149 }, -- Remorseless Attacks
	HUNTER = { 6150 }, -- Quick Shots
	PRIEST = { 15271, 27828 }, -- Spirit Tap, Focused Casting (Martyrdom)
	DRUID = { 16886 }, -- Nature's Grace
}
local watchList = {} -- filled by ns.BuildWatch

-- ProcData.lua: what the data table says about a buff (nil: nothing, or another class's).
function ns.ProcInfo(id)
	local info = ns.ProcData and ns.ProcData[id]
	if info and (not info.class or info.class == CLASS) then return info end
end

-- ProcFlare's own sounds, in four volume steps each (Sounds/<name>_<volume>.ogg).
local SOUND_FILES = {
	[-1] = "chime", [-2] = "ping",
	[-11] = "war_drums", [-12] = "war_horn", [-13] = "axe_clash", [-14] = "beast_roar", [-15] = "rage_spike", [-16] = "thud",
	[-21] = "arcane_surge", [-22] = "mana_burst", [-23] = "frost_shatter", [-24] = "fire_burst", [-25] = "power_chord", [-26] = "spark",
}

local SOUNDS = {
	{ 0, L["None"] },
	{ -11, L["Melee: War drums"] },
	{ -12, L["Melee: War horn"] },
	{ -13, L["Melee: Axe clash"] },
	{ -14, L["Melee: Beast roar"] },
	{ -15, L["Melee: Rage spike"] },
	{ -16, L["Melee: Thud"] },
	{ -21, L["Caster: Arcane surge"] },
	{ -22, L["Caster: Mana burst"] },
	{ -23, L["Caster: Frost shatter"] },
	{ -24, L["Caster: Fire burst"] },
	{ -25, L["Caster: Power chord"] },
	{ -26, L["Caster: Spark"] },
	{ -1, L["ProcFlare chime"] },
	{ -2, L["ProcFlare ping"] },
	{ 8959, L["Game: Raid warning"] },
	{ 8960, L["Game: Ready check"] },
	{ 12889, L["Game: Alarm clock"] },
	{ 3175, L["Game: Map ping"] },
	{ 18019, L["Game: Toast"] },
}

-- Sound packs: Clearcasting sound and proc sound.
local PACKS = {
	[1] = { name = L["Melee"], cc = -11, proc = -13 },
	[2] = { name = L["Caster"], cc = -21, proc = -26 },
}
local CHANNELS = { { "Master", L["Master"] }, { "SFX", L["Sound effects"] }, { "Ambience", L["Ambience"] }, { "Dialog", L["Dialog"] } }

local MAX_PROCS = 6
local PREVIEW_PROC = 20007 -- Holy Strength (Crusader enchant)

local db

local function spellName(id) return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end
local function spellIcon(id) return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) end
-- shared with Rebuff.lua
ns.issecret, ns.spellName, ns.spellIcon = issecret, spellName, spellIcon

local lastSoundAt = {}
local function playSound(id, force)
	if not id or id == 0 or id == "none" then return end
	if not force then
		local now = GetTime()
		if lastSoundAt[id] and now - lastSoundAt[id] < 0.12 then return end
		lastSoundAt[id] = now
	end
	local channel = (db and db.channel) or "SFX"
	if SOUND_FILES[id] then
		local v = (db and tonumber(db.volume)) or 100
		v = max(25, min(100, floor((v + 12) / 25) * 25))
		PlaySoundFile("Interface\\AddOns\\ProcFlare\\Sounds\\" .. SOUND_FILES[id] .. "_" .. v .. ".ogg", channel)
	elseif type(id) == "string" then -- a SharedMedia sound ("lsm:Name")
		_G.LibStub("BencepoUI-1.0"):PlaySound(id, nil, channel)
	elseif id > 0 then
		PlaySound(id, channel)
	end
end

-- Melee or caster, from class and, for hybrids, the talent tree with the most points.
local MELEE_CLASS = { WARRIOR = true, ROGUE = true, HUNTER = true, PALADIN = true, DEATHKNIGHT = true }
local MELEE_TREE = { DRUID = 2, SHAMAN = 2 } -- Feral Combat, Enhancement
local function guessPack()
	if MELEE_CLASS[CLASS] then return 1 end
	local tree = MELEE_TREE[CLASS]
	if tree and ns.BestTree and ns.BestTree() == tree then return 1 end -- Consumables.lua
	return 2
end

local CC_NAME = spellName(BIG_PROC.id) -- the client's own name, never the English label
-- the class's big proc, by spell id, else by its name (nil while the client does not know it)
function ns.IsBigProc(id, name)
	return CC_SET[id] or (CC_NAME ~= nil and name == CC_NAME)
end

---------------------------------------------------------------- frames
local anchor = CreateFrame("Frame", "ProcFlareAnchor", UIParent)
anchor:SetSize(64, 64)
anchor:SetMovable(true)
anchor:SetClampedToScreen(true)
anchor:RegisterForDrag("LeftButton")
anchor:SetScript("OnDragStart", anchor.StartMoving)
anchor:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	ns.AnchorMoved(true)
end)
anchor:EnableMouse(false) -- only in move mode (setMoving): never in the way of what lies under it

local moveBg = anchor:CreateTexture(nil, "BACKGROUND")
moveBg:SetPoint("TOPLEFT", -6, 6)
moveBg:SetPoint("BOTTOMRIGHT", 6, -60)
moveBg:SetColorTexture(0.1, 0.4, 0.8, 0.35)
moveBg:Hide()
local moveText = anchor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
moveText:SetPoint("BOTTOM", anchor, "TOP", 0, 10)
moveText:SetText(L["ProcFlare: drag to move, right-click a proc to mute it"])
moveText:Hide()

-- Pop-in when a proc fires: grows from 160 % to normal size.
local function addPop(frame)
	local g = frame:CreateAnimationGroup()
	local s = g:CreateAnimation("Scale")
	s:SetScaleFrom(1.6, 1.6)
	s:SetScaleTo(1, 1)
	s:SetDuration(0.18)
	s:SetSmoothing("OUT")
	frame.pop = g
end

-- A big icon with a pulsing glow (f.pulse), its name under it and time and stacks on it:
-- Clearcasting's, and one for a proc set to "Show big" (ns.BigProc).
function ns.BigIcon(color, text)
	local f = CreateFrame("Frame", nil, anchor)
	f:SetSize(64, 64)
	f:Hide()
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints()
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.glow = f:CreateTexture(nil, "OVERLAY")
	f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	f.glow:SetBlendMode("ADD")
	f.glow:SetVertexColor(color[1], color[2], color[3])
	f.glow:SetPoint("CENTER")
	f.glow:SetSize(124, 124)
	f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.label:SetPoint("TOP", f, "BOTTOM", 0, -4)
	f.label:SetTextColor(text[1], text[2], text[3])
	f.time = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	f.time:SetPoint("BOTTOMRIGHT", -2, 2)
	f.count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	f.count:SetPoint("TOPRIGHT", -2, -2)
	f.pulse = f.glow:CreateAnimationGroup()
	f.pulse:SetLooping("BOUNCE")
	local a = f.pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.25)
	a:SetDuration(0.45)
	addPop(f)
	if ns.skinned then ns.SkinBig(f, color) end
	return f
end

-- Clearcasting: big icon with a pulsing glow.
local cc = ns.BigIcon(BIG_COLOR, { min(BIG_COLOR[1] + 0.1, 1), min(BIG_COLOR[2] + 0.05, 1), 1 })
cc:SetAllPoints()
cc.icon:SetTexture(spellIcon(BIG_PROC.id))
cc.label:SetText(CC_NAME or "")
local pulse = cc.pulse

-- Screen-edge flash.
local flash = UIParent:CreateTexture(nil, "BACKGROUND")
flash:SetAllPoints(UIParent)
flash:SetTexture("Interface\\FullScreenTextures\\LowHealth")
flash:SetBlendMode("ADD")
flash:SetVertexColor(BIG_COLOR[1] * 0.7, BIG_COLOR[2] * 0.8, 1)
flash:SetAlpha(0)
local flashAnim = flash:CreateAnimationGroup()
local fIn = flashAnim:CreateAnimation("Alpha")
fIn:SetFromAlpha(0)
fIn:SetToAlpha(0.8)
fIn:SetDuration(0.12)
fIn:SetOrder(1)
local fOut = flashAnim:CreateAnimation("Alpha")
fOut:SetFromAlpha(0.8)
fOut:SetToAlpha(0)
fOut:SetDuration(0.5)
fOut:SetOrder(2)

-- Proc icons, a row under the Clearcasting icon.
local slots = {}
local moving = false
local refreshMoveMode

local function toggleMute(spellId)
	if not spellId then return end
	db.muted[spellId] = not db.muted[spellId] or nil
	if refreshMoveMode then refreshMoveMode() end
end

local function hideTooltip() GameTooltip:Hide() end

for i = 1, MAX_PROCS do
	local f = CreateFrame("Frame", nil, anchor)
	f:SetSize(36, 36)
	f:Hide()
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints()
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.border = f:CreateTexture(nil, "OVERLAY")
	f.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	f.border:SetBlendMode("ADD")
	f.border:SetVertexColor(1, 0.85, 0.3)
	f.border:SetPoint("CENTER")
	f.border:SetSize(68, 68)
	f.time = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	f.time:SetPoint("TOP", f, "BOTTOM", 0, -2)
	f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.name:SetPoint("TOP", f.time, "BOTTOM", 0, -1)
	f.name:SetWidth(72)
	f.name:SetWordWrap(false)
	addPop(f)
	-- Mouse only in move mode, so the icons never block clicks in the middle of the screen.
	f:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then toggleMute(self.spellId) end
	end)
	-- in move mode and Edit Mode the small icons drag the whole row too
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() ns.DragAnchor(true) end)
	f:SetScript("OnDragStop", function() ns.DragAnchor(false) end)
	f:SetScript("OnEnter", function(self)
		if not self.spellId then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(spellName(self.spellId) or self.spellId)
		GameTooltip:AddLine(db.muted[self.spellId] and L["Muted. Right-click: unmute"] or L["Right-click: mute"], 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", hideTooltip)
	f:EnableMouse(false) -- after the scripts: off until move mode (setMoving), also before the first move
	slots[i] = f
end

local function layout()
	local s = db.scale / 100
	local p = db.point
	if not p and not db.anchorPos then
		-- never moved: where the default put it at this size (0, 160 in the anchor's units)
		db.anchorPos = { 0, 160 * s }
	elseif p and not db.anchorPos then
		-- once: before 2.0 the position was { point, relative point, x, y } with the offsets in the
		-- anchor's scaled units; turned into the anchor's centre in UIParent units, the same spot
		local function frac(pt)
			pt = type(pt) == "string" and pt or "CENTER"
			return (pt:find("LEFT") and -0.5) or (pt:find("RIGHT") and 0.5) or 0,
				(pt:find("TOP") and 0.5) or (pt:find("BOTTOM") and -0.5) or 0
		end
		local fx1, fy1 = frac(p[1])
		local fx2, fy2 = frac(p[2] or p[1])
		local w, h = anchor:GetSize()
		db.anchorPos = { fx2 * UIParent:GetWidth() + s * ((tonumber(p[3]) or 0) - fx1 * w),
			fy2 * UIParent:GetHeight() + s * ((tonumber(p[4]) or 0) - fy1 * h) }
	end
	db.point = nil
	anchor:SetScale(s)
	anchor:ClearAllPoints()
	p = db.anchorPos
	-- point offsets count in the anchor's own (scaled) units
	anchor:SetPoint("CENTER", UIParent, "CENTER", p[1] / s, p[2] / s)
end

-- After a drag (move mode, Edit Mode, the small icons): with Edit Mode's Snap on snapped like in
-- Edit Mode (snap: not yet done), then saved as the centre in UIParent units (2.0: a new Size
-- keeps the icons centred on their spot).
function ns.AnchorMoved(snap)
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if snap and UI and UI.Snap then UI:Snap(anchor) end
	local x, y = anchor:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local s = anchor:GetScale()
	db.anchorPos = { x * s - ux, y * s - uy }
	db.point = nil
	layout()
end

-- A drag by one of the small icons: through Edit Mode's mover while it shows, else in move mode.
function ns.DragAnchor(start)
	local h = ns.anchorEdit
	if h and h:Shown() then
		if start then h:StartDrag() else h:StopDrag() end
	elseif start then
		if moving and not InCombatLockdown() then
			ns.anchorDrag = true
			anchor:StartMoving()
		end
	elseif ns.anchorDrag then
		ns.anchorDrag = nil
		anchor:StopMovingOrSizing()
		ns.AnchorMoved(true)
	end
end

-- The logo look of the Bencepo menus for the alerts (Appearance "Blizzard (game look)" keeps the
-- game's): a soft glow and Cinzel name on the big icon, thin frames on dark wells for the small ones.
-- Kept on ns: this file is close to Lua's 200 locals per chunk.
function ns.SkinAlerts()
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if not (UI and UI.Theme) or db.style == "blizzard" or ns.skinned then return end
	ns.skinned = true
	local T = UI:Theme(ns.ACCENT, db.style, UI:Look(db))
	ns.T, ns.UI = T, UI
	local art = UI:Art(ADDON)
	ns.SkinBig(cc, BIG_COLOR)
	for _, f in ipairs(slots) do
		f.border:SetTexture(art .. "glow")
		f.border:SetSize(64, 64)
		f.border:SetAlpha(0.55)
		local back = f:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("TOPLEFT", -1, 1)
		back:SetPoint("BOTTOMRIGHT", 1, -1)
		ns.Well(back)
		f.ring = UI:SkinIcon(f.icon, f, T)
		f.ring:SetColor({ 1, 0.85, 0.3, 1 })
		f.name:SetTextColor(T.text[1], T.text[2], T.text[3])
	end
end

-- A dark well behind an icon; it follows a new background colour at once (BencepoUI 24).
function ns.Well(t)
	local T, UI = ns.T, ns.UI
	local function tint() t:SetColorTexture(T.well[1], T.well[2], T.well[3], 1) end
	if UI.OnLook then UI:OnLook(t, tint) else tint() end
end

-- The logo look of a big icon (ns.BigIcon): a soft glow, a well, a thin frame in its colour and
-- the name in Cinzel.
function ns.SkinBig(f, c)
	local UI = ns.UI
	f.glow:SetTexture(UI:Art(ADDON) .. "glow")
	f.glow:SetBlendMode("ADD")
	f.glow:SetSize(150, 150)
	local back = f:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -1, 1)
	back:SetPoint("BOTTOMRIGHT", 1, -1)
	ns.Well(back)
	f.icon:ClearAllPoints()
	f.icon:SetPoint("TOPLEFT", 1, -1)
	f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	UI:SkinIcon(f.icon, f, ns.T):SetColor({ c[1], c[2], c[3], 1 })
	UI:TitleFont(f.label, ADDON, 17, "GameFontNormalLarge")
end

---------------------------------------------------------------- proc counter
-- How often each proc fired in this fight and in the last one. A fight starts
-- when you enter combat (if "reset when a fight starts" is on) or on a manual reset.
local fight, lastFight = {}, {} -- spellId -> count
local counterFrame
local drawCounter
local COUNTER_ROWS = 10

local function countProc(spellId)
	if not spellId then return end
	fight[spellId] = (fight[spellId] or 0) + 1
	drawCounter()
end

local function newFight()
	lastFight, fight = fight, {}
	drawCounter()
end

local function buildCounter()
	local f = CreateFrame("Frame", "ProcFlareCounter", UIParent, "BackdropTemplate")
	f:SetSize(200, 40)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		-- with Edit Mode's Snap on it snaps like in Edit Mode (grid, screen, other frames)
		local UI = LibStub and LibStub("BencepoUI-1.0", true)
		if UI and UI.Snap then UI:Snap(self) end
		local point, _, rel, x, y = self:GetPoint()
		db.counterPos = { point, rel, x, y }
	end)
	if ns.T then
		ns.UI:Skin(f, ns.T, { alpha = 0.88, top = true })
	elseif f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
		f:SetBackdropColor(0, 0, 0, 0.6)
		f:SetBackdropBorderColor(0.31, 0.70, 1, 0.6)
	end
	local p = db.counterPos
	if p then f:SetPoint(p[1], UIParent, p[2] or p[1], p[3], p[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -260, 0) end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.title:SetPoint("TOPLEFT", 6, -5)
	f.title:SetText(L["Procs"])
	if ns.T then
		ns.UI:TitleFont(f.title, ADDON, 11, "GameFontNormalSmall")
		f.title:SetTextColor(ns.T.accent[1], ns.T.accent[2], ns.T.accent[3])
	end
	f.headLast = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.headLast:SetPoint("TOPRIGHT", -6, -5)
	f.headLast:SetWidth(34)
	f.headLast:SetJustifyH("RIGHT")
	f.headLast:SetText(L["Last"])
	f.headCur = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.headCur:SetPoint("RIGHT", f.headLast, "LEFT", -4, 0)
	f.headCur:SetWidth(34)
	f.headCur:SetJustifyH("RIGHT")
	f.headCur:SetText(L["Fight"])
	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.empty:SetPoint("TOPLEFT", 6, -22)
	f.empty:SetText(L["No procs yet"])
	f.rows = {}
	for i = 1, COUNTER_ROWS do
		local r = CreateFrame("Frame", nil, f)
		r:SetSize(188, 16)
		r:SetPoint("TOPLEFT", 6, -20 - (i - 1) * 17)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(14, 14)
		r.icon:SetPoint("LEFT")
		r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		r.last = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.last:SetPoint("RIGHT")
		r.last:SetWidth(34)
		r.last:SetJustifyH("RIGHT")
		r.last:SetTextColor(0.6, 0.6, 0.6)
		r.cur = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.cur:SetPoint("RIGHT", r.last, "LEFT", -4, 0)
		r.cur:SetWidth(34)
		r.cur:SetJustifyH("RIGHT")
		r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
		r.name:SetPoint("RIGHT", r.cur, "LEFT", -4, 0)
		r.name:SetJustifyH("LEFT")
		r.name:SetWordWrap(false)
		f.rows[i] = r
	end
	f:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then newFight() end
	end)
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L["ProcFlare proc counter"])
		GameTooltip:AddLine(L["Procs in this fight and in the last fight."], 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine(L["Drag: move. Right-click: start a new count."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", hideTooltip)
	counterFrame = f
	-- the game's Edit Mode: placed with BencepoUI's mover while the counter is on
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if UI and UI.EditMode then
		UI:EditMode(f, { addon = ADDON, label = L["ProcFlare counter"], theme = ns.T,
			onEnter = function() return db.counter and true or false end,
			onMoved = function(self)
				local point, _, rel, x, y = self:GetPoint()
				db.counterPos = { point, rel, x, y }
			end })
	end
end

local counterIds, counterList, counterPool = {}, {}, {}
local function sortCounter(a, b)
	if a.cur ~= b.cur then return a.cur > b.cur end
	if a.last ~= b.last then return a.last > b.last end
	return a.id < b.id
end

drawCounter = function()
	if not db then return end
	if not db.counter then
		if counterFrame then counterFrame:Hide() end
		return
	end
	if not counterFrame then buildCounter() end
	wipe(counterIds)
	wipe(counterList)
	for id in pairs(fight) do counterIds[id] = true end
	for id in pairs(lastFight) do counterIds[id] = true end
	local total = 0
	for id in pairs(counterIds) do
		total = total + 1
		local e = counterPool[total]
		if not e then
			e = {}
			counterPool[total] = e
		end
		e.id, e.cur, e.last = id, fight[id] or 0, lastFight[id] or 0
		counterList[total] = e
	end
	tsort(counterList, sortCounter)
	local n = min(total, COUNTER_ROWS)
	for i = 1, COUNTER_ROWS do
		local r, e = counterFrame.rows[i], counterList[i]
		if e and i <= n then
			r.icon:SetTexture(spellIcon(e.id))
			r.name:SetText(spellName(e.id) or e.id)
			r.cur:SetText(e.cur)
			r.last:SetText(e.last)
			r:Show()
		else
			r:Hide()
		end
	end
	counterFrame.empty:SetShown(n == 0)
	counterFrame:SetHeight(26 + max(n, 1) * 17)
	counterFrame:Show()
end

---------------------------------------------------------------- state
local known, presentBuf = {}, {}           -- auraInstanceID -> aura, swapped each player scan
local knownTarget, tPresentBuf = {}, {}    -- auraInstanceID -> aura, swapped each target scan
local bySpellBuf = {}                      -- scratch set for watched buffs
local procs = {}       -- shown procs: { id, spellId, icon, expires }
local ccState          -- shown Clearcasting: { id, expires, count }
local ccStatePool = {} -- reused table for ccState
local ccLastSec, ccLastCount
local baseline = true  -- next scan only learns what is there, without alerts
local restricted = false
local recentCasts = {} -- spell name -> time of your last cast
local targetBaseline = true
local previewUntil

local MAX_PROC_LOG = 300

local function remember(spellId)
	countProc(spellId)
	local now = time()
	db.seen[spellId] = now
	-- keep the 12 newest
	local n, oldest, oldestT = 0, nil, huge
	for id, t in pairs(db.seen) do
		n = n + 1
		if t < oldestT then oldest, oldestT = id, t end
	end
	if n > 12 and oldest then db.seen[oldest] = nil end

	if issecret(spellId) or type(spellId) ~= "number" then return end
	local name = spellName(spellId)
	if issecret(name) or type(name) ~= "string" then return end
	local class = (not issecret(CLASS) and type(CLASS) == "string") and CLASS or ""
	local log = db.procLog
	local entry = log[spellId]
	if entry then
		entry.name = name
		entry.count = (tonumber(entry.count) or 0) + 1
		entry.first = tonumber(entry.first) or now
		entry.last = now
		entry.class = class
	else
		local total, oldestId, oldestLast = 0, nil, huge
		for id, e in pairs(log) do
			total = total + 1
			local last = tonumber(e.last) or 0
			if last < oldestLast then oldestId, oldestLast = id, last end
		end
		if total >= MAX_PROC_LOG and oldestId ~= nil then log[oldestId] = nil end
		log[spellId] = { name = name, count = 1, first = now, last = now, class = class }
	end
end

local function isProc(a, now, onTarget)
	if not db.procs or db.muted[a.spellId] then return false end
	-- a buff (on the target: a debuff) ProcData.lua lists, from an item, talent or enchant, unless you just
	-- cast it yourself
	local info = ns.ProcInfo(a.spellId)
	if info and (info.debuff == true) ~= (onTarget == true) then info = nil end
	if a.watched and not a.data then return true end
	if info then
		local own = a.name and recentCasts[a.name]
		if own and now - own < 1.5 then return false end
		if a.watched then return true end
		local left = a.duration
		return left ~= nil and left > 0 and left <= max(db.maxDuration, info.dur or 0)
	end
	local d = a.duration
	if not d or d <= 0 or d > db.maxDuration then return false end
	if db.onlyMine and not onTarget and not a.isFromPlayerOrPlayerPet then return false end
	local t = a.name and recentCasts[a.name]
	if t and now - t < 1.5 then return false end -- your own cast, not a proc
	return true
end

local function showCC(a, alert)
	local refreshed = ccState and ccState.id == a.auraInstanceID and a.expirationTime and ccState.expires
		and a.expirationTime > ccState.expires + 0.5
	-- -10: found while buff details are hidden, so the id is unknown
	local new = not ccState or (ccState.id ~= a.auraInstanceID and ccState.id ~= -10 and a.auraInstanceID ~= -10)
	ccStatePool.id = a.auraInstanceID
	ccStatePool.expires = a.expirationTime
	ccStatePool.count = a.applications
	ccState = ccStatePool
	if a.icon then cc.icon:SetTexture(a.icon) end
	cc:Show()
	if not pulse:IsPlaying() then pulse:Play() end
	if alert and (new or refreshed) then
		if a.auraInstanceID ~= -1 then countProc(BIG_PROC.id) end -- -1: preview
		cc.pop:Play()
		playSound(db.ccSound)
		if db.flash then flashAnim:Stop(); flashAnim:Play() end
	end
end

local function hideCC()
	ccState = nil
	ccLastSec, ccLastCount = nil, nil
	cc.time:SetText("")
	cc.count:SetText("")
	pulse:Stop()
	-- move mode keeps the big icon as the handle to drag (setMoving hides it when done)
	if not moving then cc:Hide() end
end

-- Own sound, size and big icon per proc (2.0, #26), saved per class:
-- db.procOpts[CLASS][spellId] = { sound = pick or nil, size = percent or nil, big = true or nil }.
-- Nothing saved: the proc sound, 100 % and the small icon, as before.
function ns.ProcOpt(id)
	if id == nil or issecret(id) then return EMPTY end
	local all = db.procOpts and db.procOpts[CLASS]
	return all and all[id] or EMPTY
end

function ns.SetProcOpt(id, key, value)
	if id == nil or issecret(id) then return end
	db.procOpts = db.procOpts or {}
	local all = db.procOpts[CLASS] or {}
	db.procOpts[CLASS] = all
	local o = all[id] or {}
	o[key] = value
	all[id] = next(o) and o or nil
end

function ns.ProcSound(id)
	local s = ns.ProcOpt(id).sound
	if s == nil then return db.procSound end
	return s
end

function ns.ProcSize(id)
	local k = tonumber(ns.ProcOpt(id).size)
	return k and max(0.5, min(2, k / 100)) or 1
end

-- A proc set to "Show big": a big pulsing icon with its name, gold like the small ones. For a
-- class with a big proc it sits right of that icon, else in its place. nil hides it.
function ns.BigProc(p)
	local f = ns.bigFrame
	if not p then
		if f then
			f.pulse:Stop()
			f.time:SetText("")
			f:Hide()
		end
		return
	end
	if not f then
		f = ns.BigIcon({ 1, 0.85, 0.3 }, { 1, 0.9, 0.55 })
		ns.bigFrame = f
	end
	local k = ns.ProcSize(p.spellId)
	p.frame = f
	f.icon:SetTexture(p.icon)
	f.label:SetText(spellName(p.spellId) or "")
	f:SetScale(k)
	f:ClearAllPoints()
	f:SetPoint("CENTER", anchor, "CENTER", (HAS_BIG and 120 or 0) / k, 0)
	f:Show()
	if not f.pulse:IsPlaying() then f.pulse:Play() end
end

-- The row of small icons, each as large as its own size; the newest proc set to "Show big"
-- takes the big icon instead.
local function drawProcs()
	if moving then return end
	local bigP
	for i = 1, #procs do
		if ns.ProcOpt(procs[i].spellId).big then bigP = procs[i]; break end
	end
	ns.BigProc(bigP)
	local total, n = 0, 0
	for i = 1, #procs do
		if procs[i] ~= bigP then total = total + 44 * ns.ProcSize(procs[i].spellId) end
	end
	local x = -total / 2
	for i = 1, #procs do
		local p = procs[i]
		if p ~= bigP then
			n = n + 1
			local f, k = slots[n], ns.ProcSize(p.spellId)
			p.frame = f
			f.spellId = p.spellId
			f.icon:SetTexture(p.icon)
			f.icon:SetDesaturated(false)
			f.name:SetText("")
			-- offsets count in the icon's own scaled units
			f:SetScale(k)
			f:ClearAllPoints()
			f:SetPoint("TOP", anchor, "BOTTOM", (x + 22 * k) / k, -30 / k)
			f:Show()
			x = x + 44 * k
		end
	end
	for i = n + 1, MAX_PROCS do
		local f = slots[i]
		f.spellId = nil
		f.hadTime = false
		f.time:SetText("")
		f:Hide()
	end
end

-- A new proc goes first in the row; the oldest drops off when the row is full.
local function pushProc(p)
	tinsert(procs, 1, p)
	procs[MAX_PROCS + 1] = nil
end

local driver = CreateFrame("Frame")
driver:Hide()
local scanReactive -- defined with the reactive abilities

-- Reads one aura without ever touching hidden data: Forever hides most buff
-- details from addons in combat, and reading them raises an error.
-- Returns the aura, false for a hidden one, or nil at the end of the list.
-- ns.AuraAt is the read itself, shared with Rebuff.lua; each file checks the fields it uses.
function ns.AuraAt(unit, index, filter)
	if C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret then
		local ok, hidden = pcall(C_Secrets.ShouldUnitAuraIndexBeSecret, unit, index, filter)
		if ok and hidden == true then return false end
	end
	local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
	if not ok then return false end
	return a
end

local function readAura(unit, index, filter)
	local a = ns.AuraAt(unit, index, filter)
	if not a then return a end
	if issecret(a.spellId) or issecret(a.auraInstanceID) or issecret(a.duration)
		or issecret(a.expirationTime) or issecret(a.name) or issecret(a.applications)
		or issecret(a.isFromPlayerOrPlayerPet) then
		return false
	end
	return a
end

-- Spells you can cast yourself (e.g. Regrowth) are never procs.
local function isOwnSpell(id)
	if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id) then return true end
	return false
end

-- The buffs asked for by id while details are hidden: the class's list (WATCH) and those of ProcData.lua
-- whose source you have: a talent known, an enchant on your gear (also a temporary one on a weapon) or an
-- item equipped. Built on talent, spell book and equipment changes, never per scan.
local function knows(id)
	if isOwnSpell(id) then return true end
	---@diagnostic disable-next-line: deprecated
	return IsPlayerSpell ~= nil and IsPlayerSpell(id) and true or false
end

local function readGear()
	local items, enchants = {}, {}
	for slot = 1, 19 do
		local item = GetInventoryItemID and GetInventoryItemID("player", slot)
		if item and not issecret(item) then items[item] = true end
		local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
		if link and not issecret(link) then
			local enchant = tonumber(link:match("item:%d+:(%d+)"))
			if enchant then enchants[enchant] = true end
		end
	end
	if GetWeaponEnchantInfo then
		local hasMain, _, _, main, hasOff, _, _, off = GetWeaponEnchantInfo()
		if not issecret(hasMain) and hasMain and not issecret(main) and main then enchants[main] = true end
		if not issecret(hasOff) and hasOff and not issecret(off) and off then enchants[off] = true end
	end
	return items, enchants
end

local function hasAny(ids, has)
	for _, id in ipairs(ids or EMPTY) do
		if has[id] then return true end
	end
	return false
end

local dataWatch = {} -- ids from ProcData.lua alone
function ns.BuildWatch()
	wipe(watchList)
	wipe(dataWatch)
	local seen = {}
	for _, key in ipairs({ "ALL", CLASS }) do
		for _, id in ipairs(WATCH[key] or EMPTY) do
			if not seen[id] then seen[id], watchList[#watchList + 1] = true, id end
		end
	end
	local items, enchants = readGear()
	local more = {}
	for id in pairs(ns.ProcData or EMPTY) do
		local info = ns.ProcInfo(id)
		-- debuffs sit on the target: not among your buffs
		if info and not info.debuff and not seen[id] then
			local have = hasAny(info.enchants, enchants) or hasAny(info.items, items)
			for _, talent in ipairs(info.talents or EMPTY) do
				if have then break end
				have = knows(talent)
			end
			if have and not isOwnSpell(id) then more[#more + 1] = id end
		end
	end
	tsort(more)
	for _, id in ipairs(more) do
		dataWatch[id], watchList[#watchList + 1] = true, id
	end
	return watchList
end

-- Clearcasting while buff details are hidden. Several ways, the first that works wins.
local overlayCC = false -- the game's own proc glow reported Clearcasting
local probeCost = {}    -- spell name -> highest cost seen
local PROBES = {        -- spells whose cost drops to 0 with Clearcasting
	DRUID = { 5221, 1082, 6807, 779, 8921, 5176, 5185, 774 },
	MAGE = { 116, 133, 5143, 1449, 120 },
	SHAMAN = { 403, 8042, 421, 331 },
}
local CAST_PROBES = {   -- spells whose cast time drops to 0 with the big proc
	WARLOCK = { 686 }, -- Shadow Bolt (Shadow Trance)
}
local probeCast = {}
local knownCostProbes, knownCastProbes = {}, {}
local hiddenCCResult = { auraInstanceID = -10 }

-- the names of the probe spells the player knows (on SPELLS_CHANGED)
local function buildProbes()
	local c = ns.castProc
	if c then
		c.name = spellName(c.id)
		-- learnt again after a talent change; never in a fight, where the proc may be up
		if not InCombatLockdown() then c.ratio = nil end
	end
	for _, set in ipairs({ { PROBES[CLASS], knownCostProbes }, { CAST_PROBES[CLASS], knownCastProbes } }) do
		local list = set[2]
		wipe(list)
		for _, id in ipairs(set[1] or EMPTY) do
			local name = isOwnSpell(id) and spellName(id)
			if name then list[#list + 1] = name end
		end
	end
end

local function castTimeOf(name)
	if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
	local ok, info = pcall(C_Spell.GetSpellInfo, name)
	if not ok or type(info) ~= "table" then return nil end
	local t = info.castTime
	if t == nil or issecret(t) then return nil end
	return t
end

local function costOf(name)
	if not (C_Spell and C_Spell.GetSpellPowerCost) then return nil end
	local ok, costs = pcall(C_Spell.GetSpellPowerCost, name)
	if not ok or type(costs) ~= "table" or not costs[1] then return nil end
	local c = costs[1].cost
	if c == nil or issecret(c) then return nil end
	return c
end

-- Returns hiddenCCResult and how it was found, or nil. Only the spell id lookup knows the
-- time left and the stacks.
local function hiddenCC()
	if not (HAS_BIG and db.clearcasting) then return nil end
	local source, exp, apps
	-- direct lookup by this class's big-proc spell ID
	local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, BIG_PROC.id)
	local okN, aN = false, nil
	if not (ok and a) and CC_NAME and C_UnitAuras.GetAuraDataBySpellName then
		okN, aN = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", CC_NAME, "HELPFUL")
	end
	if ok and a then
		source = "spell id"
		exp = not issecret(a.expirationTime) and a.expirationTime or nil
		apps = not issecret(a.applications) and a.applications or nil
	elseif okN and aN then
		source = "spell name"
	elseif overlayCC then
		source = "proc glow"
	else
		-- ability costs: an ability that normally costs something is free
		for i = 1, #knownCostProbes do
			local name = knownCostProbes[i]
			local c = costOf(name)
			if c then
				if c > (probeCost[name] or 0) then probeCost[name] = c end
				if c == 0 and (probeCost[name] or 0) > 0 then
					source = db.debug and ("free " .. name) or "free"
					break
				end
			end
		end
		-- cast time: a spell that normally has one is instant
		for i = 1, #knownCastProbes do
			if source then break end
			local name = knownCastProbes[i]
			local t = castTimeOf(name)
			if t then
				if t > (probeCast[name] or 0) then probeCast[name] = t end
				if t == 0 and (probeCast[name] or 0) > 0 then source = db.debug and ("instant " .. name) or "instant" end
			end
		end
	end
	if not source then return nil end
	hiddenCCResult.auraInstanceID, hiddenCCResult.expirationTime, hiddenCCResult.applications = -10, exp, apps
	return hiddenCCResult, source
end

-- A proc that makes one spell faster but not instant (#60): Infusion of Light (talent 426065) puts buff
-- 437063 on you (client data 1.60.1: 15 s, Holy Light 1 s faster). The buff is asked for by id, also in
-- combat; should the game give nothing there, the proc glow tells, then Holy Light's cast time against
-- Flash of Light's (haste changes both alike). On ns: this file is close to Lua's 200 locals per chunk.
ns.castProc = ({ PALADIN = { id = 437063, spell = 635, ref = 19750 } })[CLASS]

-- Returns how the proc was found (nil: not up) and, if the game tells, when it runs out. The glow
-- and the cast time count only while buffs are hidden (hidden: in combat or with hidden buffs):
-- with the list readable, a buff that is not in it is not up.
function ns.CastProcSource(c, hidden)
	local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, c.id)
	-- issecret first: even testing a secret value for truth is an error in combat
	if ok and not issecret(a) and a then
		local e = a.expirationTime
		if not issecret(e) and e and e > 0 then return "spell id", e end
		return "spell id"
	end
	-- the usual ratio is the last one seen out of combat without the buff: what speeds up one of the two spells
	-- for a moment in a fight never becomes the new normal (then the proc would show for good)
	local slow, fast = castTimeOf(spellName(c.spell)), castTimeOf(spellName(c.ref))
	local ratio = slow and fast and fast > 0 and slow / fast
	if ratio and (not hidden or not c.ratio) then c.ratio = ratio end
	if not hidden then return nil end
	if c.glow then return "proc glow" end
	-- rank 1 lowers 2.5 : 1.5 by 0.33, rank 2 by 0.67
	if ratio and ratio < c.ratio - 0.2 then return "cast time" end
end

-- Puts the proc among the player's buffs, also while the game hides it.
function ns.AddCastProc(c, present, hidden)
	c.name = c.name or spellName(c.id)
	local real
	for _, a in pairs(present) do
		-- the buff itself, readable out of combat: listed under the same id, so it alerts only once
		if a.spellId == c.id and a.expirationTime and a.expirationTime > 0 then
			a.castProc, real = true, true
		end
	end
	local source, exp
	if real then source = "buff" else source, exp = ns.CastProcSource(c, hidden) end
	if db.debug and source ~= c.last then
		print(PREFIX .. tostring(c.name or c.id) .. (source and (" on (" .. source .. ")") or " off"))
	end
	c.last = source
	if source and not real then
		local key = "c" .. c.id
		present[key] = { auraInstanceID = key, spellId = c.id, icon = spellIcon(c.id), name = c.name,
			watched = true, castProc = true, expirationTime = exp }
	end
end

local lastSource
local function debugCC(source)
	if db.debug and source ~= lastSource then
		print(PREFIX .. "Clearcasting " .. (source and ("on (" .. source .. ")") or "off"))
	end
	lastSource = source
end

-- Reactive abilities (Overpower, Revenge, Riposte, Mongoose Bite, Counterattack).
local reactives = {}      -- the class's abilities that are known: { id, name, icon, closedSeen, fired, glow }
local function wantReactive() return db.reactive and #reactives > 0 end
local reactiveById = {}   -- any rank id -> entry
local function buildReactives()
	-- Preserve state across SPELLS_CHANGED (e.g. Warrior stance swaps).
	local prevById = {}
	for i = 1, #reactives do prevById[reactives[i].id] = reactives[i] end
	reactives, reactiveById = {}, {}
	for _, ids in ipairs(REACTIVE[CLASS] or EMPTY) do
		local isKnown = false
		for _, id in ipairs(ids) do
			if isOwnSpell(id) then isKnown = true; break end
		end
		local name = spellName(ids[1])
		if isKnown and name then
			local r = prevById[ids[1]]
			if r then
				r.name = name
				r.icon = spellIcon(ids[1])
			else
				r = { id = ids[1], name = name, icon = spellIcon(ids[1]) }
			end
			reactives[#reactives + 1] = r
			for _, id in ipairs(ids) do reactiveById[id] = r end
		end
	end
end

local isUsable = C_Spell and C_Spell.IsSpellUsable
local function reactiveOpen(r)
	if r.glow then return true end
	if not isUsable then return false end
	local ok, usable, noMana = pcall(isUsable, r.name)
	if not ok or issecret(usable) or issecret(noMana) then return false end
	-- noMana: the window is open, only rage or energy is missing
	return (usable or noMana) and true or false
end

scanReactive = function(now)
	local changed = false
	for i = 1, #reactives do
		local r = reactives[i]
		local open = db.reactive and reactiveOpen(r)
		-- only a change counts: a client that always reports "usable" never alerts
		if not open then r.closedSeen = true end
		local idx
		for j = 1, #procs do
			local p = procs[j]
			if p.reactive and p.spellId == r.id then idx = j; break end
		end
		if open and r.closedSeen and not r.fired and not idx and not db.muted[r.id] then
			r.fired = true
			remember(r.id)
			pushProc({ id = "r" .. r.id, spellId = r.id, icon = r.icon, expires = now + REACTIVE_WINDOW, reactive = true })
			playSound(ns.ProcSound(r.id))
			slots[1].pendingPop = true
			changed = true
		elseif idx and (not open or procs[idx].expires < now) then
			tremove(procs, idx)
			changed = true
		end
		if not open then r.fired = false end
	end
	return changed
end

local function scanPlayer(now)
	local present = presentBuf
	wipe(present)
	local ccAura, ccSource, hidden = nil, nil, 0
	for i = 1, 40 do
		local a = readAura("player", i, "HELPFUL")
		if a == nil then break end
		if a == false then
			hidden = hidden + 1
		elseif a then
			present[a.auraInstanceID] = a
			if HAS_BIG and ns.IsBigProc(a.spellId, a.name) then ccAura, ccSource = a, "buff" end
		end
	end
	-- Known proc buffs of the class, asked for by spell id while details are hidden.
	if hidden > 0 and db.procs then
		-- skip what is already seen: in the list now, or before and not run out yet
		wipe(bySpellBuf)
		for _, a in pairs(present) do bySpellBuf[a.spellId] = true end
		for _, a in pairs(known) do
			if not a.watched and a.expirationTime and a.expirationTime > now then bySpellBuf[a.spellId] = true end
		end
		for i = 1, #watchList do
			local id = watchList[i]
			if not bySpellBuf[id] then
				local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
				if ok and a then
					local key = "w" .. id
					present[key] = { auraInstanceID = key, spellId = id, icon = spellIcon(id), name = spellName(id), watched = true,
						data = dataWatch[id],
						expirationTime = (not issecret(a.expirationTime)) and a.expirationTime or nil }
				end
			end
		end
	end
	if HAS_BIG and db.clearcasting and not ccAura then
		-- Look the other ways even when nothing seems hidden: some clients drop
		-- hidden buffs from the list without saying so.
		ccAura, ccSource = hiddenCC()
		if ccAura and ccState and ccState.id ~= -10 and ccState.id ~= -1 then ccAura.auraInstanceID = ccState.id end
	end
	if ns.castProc and db.procs then ns.AddCastProc(ns.castProc, present, hidden > 0 or InCombatLockdown()) end
	restricted = hidden > 0
	if HAS_BIG then debugCC(ccAura and ccSource) end

	-- Procs: buffs that are new since the last scan. While buffs are hidden,
	-- the ones seen before are kept, so they do not count as new afterwards.
	local changed = false
	for id, a in pairs(present) do
		local same
		for j = 1, #procs do
			local p = procs[j]
			if p.spellId == a.spellId and not p.target and not p.reactive and not p.preview then same = p; break end
		end
		if same then
			-- the same buff, seen once by spell id and once in the list: keep one icon
			-- a new proc while the buff is still up only renews it: count it all the same
			if a.expirationTime and same.expires and a.expirationTime > same.expires + 0.5 then
				countProc(a.spellId)
			end
			same.id = id
			if a.expirationTime then same.expires = a.expirationTime end
		elseif not known[id] and a ~= ccAura and not baseline and isProc(a, now) and (a.castProc or not isOwnSpell(a.spellId)) then
			remember(a.spellId)
			pushProc({ id = id, spellId = a.spellId, icon = a.icon, expires = a.expirationTime })
			changed = true
			playSound(ns.ProcSound(a.spellId))
			slots[1].pendingPop = true
		end
	end
	for j = #procs, 1, -1 do
		local p = procs[j]
		if p.preview then
			if not previewUntil then tremove(procs, j); changed = true end
		elseif not p.target and not p.reactive then
			if present[p.id] then
				p.expires = present[p.id].expirationTime
			-- a buff asked for by spell id is gone for sure once the game no longer has it
			elseif hidden == 0 or type(p.id) == "string" or (p.expires and p.expires < now) then
				tremove(procs, j); changed = true
			end
		end
	end

	if db.clearcasting and ccAura then
		showCC(ccAura, not baseline)
	elseif not previewUntil then
		hideCC()
	end

	if hidden > 0 then
		-- not the ones asked for by spell id: that answer is complete, a new one is a new proc
		for id, a in pairs(known) do if not a.watched and not present[id] then present[id] = a end end
	end
	known, presentBuf = present, known
	baseline = false
	return changed
end

local function scanTarget(now)
	local tPresent = tPresentBuf
	wipe(tPresent)
	local tHidden = false
	local watching = db.procs and db.targetProcs and UnitExists("target")
	if watching then
		for j = 1, 40 do
			local a = readAura("target", j, "HARMFUL|PLAYER")
			if a == nil then break end
			if a == false then tHidden = true elseif a then tPresent[a.auraInstanceID] = a end
		end
	end
	local changed = false
	for id, a in pairs(tPresent) do
		local same
		for j = 1, #procs do
			local p = procs[j]
			if p.target and p.spellId == a.spellId and not p.preview then same = p; break end
		end
		if same then
			if a.expirationTime and same.expires and a.expirationTime > same.expires + 0.5 then
				countProc(a.spellId)
			end
			same.id = id
			if a.expirationTime then same.expires = a.expirationTime end
		elseif not knownTarget[id] and not targetBaseline and isProc(a, now, true) and not isOwnSpell(a.spellId) then
			remember(a.spellId)
			pushProc({ id = id, spellId = a.spellId, icon = a.icon, expires = a.expirationTime, target = true })
			playSound(ns.ProcSound(a.spellId))
			slots[1].pendingPop = true
			changed = true
		end
	end
	for j = #procs, 1, -1 do
		local p = procs[j]
		if p.target and not tPresent[p.id] and (not tHidden or (p.expires and p.expires < now)) then
			tremove(procs, j)
			changed = true
		elseif p.target and tPresent[p.id] then
			p.expires = tPresent[p.id].expirationTime
		end
	end
	if tHidden then
		for id, a in pairs(knownTarget) do if not tPresent[id] then tPresent[id] = a end end
	end
	knownTarget, tPresentBuf = tPresent, knownTarget
	-- while not watching nothing is learnt: the first scan after switching on only learns
	targetBaseline = not watching
	return changed
end

local function scan(doPlayer, doTarget, doReactive)
	if not db then return end
	if doPlayer == nil and doTarget == nil and doReactive == nil then
		doPlayer, doTarget, doReactive = true, true, true
	end
	local now = GetTime()
	local changed = false
	if doPlayer and scanPlayer(now) then changed = true end
	if doTarget and scanTarget(now) then changed = true end
	if doReactive and #reactives > 0 and scanReactive(now) then changed = true end
	if changed then
		drawProcs()
		-- the newest proc pops in, in the row or in the big icon
		if slots[1].pendingPop then slots[1].pendingPop = nil; (procs[1] and procs[1].frame or slots[1]).pop:Play() end
	end
	if ccState or #procs > 0 then driver:Show() end
end

-- Countdowns, ten times a second, and only while something is shown.
-- Twice a second the buffs are checked again: the game does not always report
-- a used-up Clearcasting, e.g. when the target dies from the same hit.
local elapsedSum, recheckSum = 0, 0
driver:SetScript("OnUpdate", function(self, elapsed)
	elapsedSum = elapsedSum + elapsed
	if elapsedSum < 0.1 then return end
	recheckSum = recheckSum + elapsedSum
	elapsedSum = 0
	local now = GetTime()
	if previewUntil and now > previewUntil then
		previewUntil = nil
		pcall(scan, true, true, true)
	elseif recheckSum >= 0.5 and not previewUntil then
		recheckSum = 0
		local needTarget = false
		for i = 1, #procs do if procs[i].target then needTarget = true; break end end
		pcall(scan, ccState ~= nil or #procs > 0, needTarget, #reactives > 0)
	end
	-- An expired buff never stays on screen, even if no update arrives.
	if ccState and ccState.expires and ccState.expires > 0 and ccState.expires < now and not previewUntil then
		hideCC()
	end
	if ccState then
		local e = ccState.expires
		local sec = (e and e > now) and floor(e - now + 0.5) or -1
		if sec ~= ccLastSec then
			ccLastSec = sec
			cc.time:SetText(sec >= 0 and tostring(sec) or "")
		end
		local cnt = (ccState.count and ccState.count > 1) and ccState.count or 0
		if cnt ~= ccLastCount then
			ccLastCount = cnt
			cc.count:SetText(cnt > 0 and tostring(cnt) or "")
		end
	end
	-- move mode owns the slots
	if not moving then
		for i = 1, #procs do
			local p = procs[i]
			local f, e = p.frame or slots[i], p.expires
			if e and e > now then
				f.time:SetText(format("%.1f", e - now))
				f.hadTime = true
			elseif f.hadTime then
				f.time:SetText("")
				f.hadTime = false
			end
		end
	end
	if not ccState and #procs == 0 and not previewUntil then self:Hide() end
end)

---------------------------------------------------------------- preview, move mode
-- Preview: the big proc (for the classes that have one) and a weapon proc for 6 seconds.
-- id: one proc instead (Per proc > Preview), with its own sound, size and big icon.
local function preview(id)
	local one = type(id) == "number" and not issecret(id)
	id = one and id or PREVIEW_PROC
	local now = GetTime()
	previewUntil = now + 6
	for j = #procs, 1, -1 do
		if procs[j].preview then tremove(procs, j) end
	end
	-- classes without a big proc (warrior, rogue, hunter, paladin, priest) see only the small one
	if HAS_BIG and not one then
		showCC({ auraInstanceID = -1, expirationTime = now + 15, applications = 1, icon = spellIcon(BIG_PROC.id) }, true)
	end
	pushProc({ id = -2, spellId = id, icon = spellIcon(id), expires = now + 15, preview = true })
	drawProcs()
	if not moving then procs[1].frame.pop:Play() end
	C_Timer.After(0.6, function() playSound(ns.ProcSound(id), true) end)
	driver:Show()
end

-- Move mode: the frame can be dragged, and the procs seen recently are shown
-- as icons; right-click mutes or unmutes one.
local moveList, movePool = {}, {}
local function addMoveEntry(n, id, t)
	local e = movePool[n]
	if not e then
		e = {}
		movePool[n] = e
	end
	e.id, e.t, e.sample = id, t, nil
	moveList[n] = e
end
local function sortMoveByTime(a, b) return a.t > b.t end

refreshMoveMode = function()
	if not moving then return end
	wipe(moveList)
	local count = 0
	for id, t in pairs(db.seen) do
		count = count + 1
		addMoveEntry(count, id, t)
	end
	for id in pairs(db.muted) do
		if not db.seen[id] then
			count = count + 1
			addMoveEntry(count, id, 0)
		end
	end
	tsort(moveList, sortMoveByTime)
	if count == 0 then
		addMoveEntry(1, PREVIEW_PROC, 0)
		count = 1
	end
	-- samples up to three icons, so the row has something to grab
	while count < 3 do
		count = count + 1
		addMoveEntry(count, PREVIEW_PROC, -1)
		moveList[count].sample = true
	end
	local n = min(count, MAX_PROCS)
	-- move mode shows every icon small and in the row, also those with their own size or "Show big"
	ns.BigProc(nil)
	for i = 1, MAX_PROCS do
		local f, e = slots[i], moveList[i]
		f:SetScale(1)
		if e then
			f.spellId = not e.sample and e.id or nil -- a sample cannot be muted
			f.icon:SetTexture(spellIcon(e.id))
			f.icon:SetDesaturated(e.sample or db.muted[e.id] and true or false)
			f.time:SetText(not e.sample and db.muted[e.id] and L["|cffff4040muted|r"] or "")
			f.name:SetText(e.sample and L["sample"] or spellName(e.id) or "")
			f:ClearAllPoints()
			f:SetPoint("TOP", anchor, "BOTTOM", (i - (n + 1) / 2) * 76, -30)
			f:EnableMouse(true)
			f:Show()
		else
			f:Hide()
		end
	end
end

local doneButton
local function setMoving(on)
	moving = on
	doneButton:SetShown(on)
	anchor:EnableMouse(on)
	moveBg:SetShown(on)
	moveText:SetShown(on)
	if on then
		cc:Show()
		refreshMoveMode()
	else
		for _, f in ipairs(slots) do
			f:EnableMouse(false)
			f.name:SetText("")
			f.time:SetText("")
			f.hadTime = false
		end
		if not ccState then cc:Hide() end
		drawProcs()
	end
	if ns.RebuffMove then ns.RebuffMove(on) end
	-- the consumables bar moves along (ConsBar.lua)
	if ns.ConsBarMove then ns.ConsBarMove(on) end
	-- the "Move icons" tile follows /pfl move, the minimap button and Done (ns.win: set by buildWindow)
	if ns.win then ns.win:Refresh() end
end

doneButton = CreateFrame("Button", nil, anchor, "UIPanelButtonTemplate")
doneButton:SetSize(80, 22)
doneButton:SetPoint("BOTTOM", moveText, "TOP", 0, 4)
doneButton:SetText(L["Done"])
doneButton:SetScript("OnClick", function() setMoving(false) end)
ns.ToggleMove = function() setMoving(not moving) end -- for Rebuff's "Move icon" button
doneButton:Hide()

-- The game's Edit Mode: the icons show as in move mode (the rebuff icon too, Rebuff.lua) and are
-- placed with BencepoUI's mover like the game's own frames: drag, snap, size. Move mode
-- (/pfl move, Shift-click on the minimap button, "Move icon") stays as it was.
function ns.EditModeInit()
	local UI = LibStub and LibStub("BencepoUI-1.0", true)
	if not (UI and UI.EditMode) then return end
	local wasMoving = false
	ns.anchorEdit = UI:EditMode(anchor, { addon = ADDON, theme = ns.T, pad = { 6, 6, 6, 60 },
		onEnter = function()
			wasMoving = moving
			setMoving(true)
			-- the mover has the name and the look of Edit Mode: no own frame, text or Done
			doneButton:Hide()
			moveBg:Hide()
			moveText:Hide()
		end,
		onExit = function() setMoving(wasMoving) end,
		onMoved = function() ns.AnchorMoved(false) end,
		sliders = { { L["Size"], 50, 200, 10, function() return db.scale end,
			function(v)
				db.scale = v
				layout()
				if ns.win then ns.win:Refresh() end
			end, function(v) return v .. " %" end, L["Size of the icons in percent."] } } })
	if ns.RebuffEditMode then ns.RebuffEditMode() end
end

---------------------------------------------------------------- options window, minimap button
local LDBIcon

local function applyMinimap()
	if not LDBIcon then return end
	db.minimap = db.minimap or {}
	db.minimap.hide = not db.showMinimap
	if db.showMinimap then LDBIcon:Show(ADDON) else LDBIcon:Hide(ADDON) end
end

local WHITE = "Interface\\Buttons\\WHITE8x8"
local COPY_BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }
local ACCENT = { 0.31, 0.70, 1, 1 }
ns.ACCENT = ACCENT
local RAW_VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
local VERSION = (RAW_VERSION and RAW_VERSION ~= "" and not RAW_VERSION:find("@")) and RAW_VERSION or "dev"

local seenFrame
local seenList, seenPool, seenLines = {}, {}, {}
local function sortSeenProcs(a, b)
	if a.last ~= b.last then return a.last > b.last end
	return a.id < b.id
end

local function seenProcsText()
	wipe(seenList)
	local n = 0
	for id, e in pairs((db and db.procLog) or EMPTY) do
		if type(id) == "number" and type(e) == "table" then
			n = n + 1
			local r = seenPool[n]
			if not r then
				r = {}
				seenPool[n] = r
			end
			r.id = id
			r.name = type(e.name) == "string" and e.name or ""
			r.class = type(e.class) == "string" and e.class or ""
			r.count = tonumber(e.count) or 0
			r.last = tonumber(e.last) or 0
			seenList[n] = r
		end
	end
	tsort(seenList, sortSeenProcs)
	wipe(seenLines)
	seenLines[1] = format("ProcFlare %s seen procs (%d)", VERSION, n)
	for i = 1, n do
		local r = seenList[i]
		local day = r.last > 0 and tostring(date("%Y-%m-%d", r.last)) or ""
		seenLines[i + 1] = format("%d\t%s\t%s\t%d\t%s", r.id, r.name, r.class, r.count, day)
	end
	return tconcat(seenLines, "\n")
end

local function refreshSeenProcs()
	if not seenFrame then return end
	local text = seenProcsText()
	seenFrame.text = text
	seenFrame.edit:SetText(text)
	seenFrame.edit:SetFocus()
	seenFrame.edit:HighlightText()
end

local function clearSeenProcs()
	if db and db.procLog then wipe(db.procLog) end
	refreshSeenProcs()
end

local function showSeenProcs()
	if not seenFrame then
		-- the menus' colours (slate when the logo look is off)
		local T = ns.T or { bg = { 0.059, 0.075, 0.094, 0.97 }, panel = { 0.110, 0.137, 0.173, 1 },
			line = { 0.157, 0.192, 0.235, 1 }, well = { 0.043, 0.055, 0.071, 1 } }
		local UI = _G.LibStub("BencepoUI-1.0")
		local f = CreateFrame("Frame", "ProcFlareSeenProcsFrame", UIParent, "BackdropTemplate")
		f:SetSize(560, 380)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f:SetBackdrop(COPY_BACKDROP)
		UI:Paint(f, T.bg, 0.97)
		f:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		tinsert(UISpecialFrames, "ProcFlareSeenProcsFrame")
		local top = f:CreateTexture(nil, "ARTWORK")
		top:SetPoint("TOPLEFT", 1, -1)
		top:SetPoint("TOPRIGHT", -1, -1)
		top:SetHeight(2)
		top:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOPLEFT", 14, -12)
		title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
		title:SetText(L["Seen procs"])
		local close = CreateFrame("Button", nil, f, "BackdropTemplate")
		close:SetSize(22, 22)
		close:SetPoint("TOPRIGHT", -8, -8)
		close:SetBackdrop(COPY_BACKDROP)
		UI:Paint(close, T.panel, 1)
		close:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		local x = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		x:SetPoint("CENTER", 0, 1)
		x:SetText("x")
		close:SetScript("OnClick", function() f:Hide() end)
		close:SetScript("OnEnter", function() close:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1) end)
		close:SetScript("OnLeave", function() close:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1) end)
		local well = CreateFrame("Frame", nil, f, "BackdropTemplate")
		well:SetPoint("TOPLEFT", 12, -36)
		well:SetPoint("BOTTOMRIGHT", -12, 38)
		well:SetBackdrop(COPY_BACKDROP)
		UI:Paint(well, T.well, 1)
		well:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 8, -6)
		scroll:SetPoint("BOTTOMRIGHT", -28, 6)
		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(496)
		edit:SetMaxLetters(0)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		edit:SetScript("OnTextChanged", function(self, user)
			if user and f.text and self:GetText() ~= f.text then
				self:SetText(f.text)
				self:HighlightText()
			end
		end)
		edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
		edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
		scroll:SetScrollChild(edit)
		scroll:SetScript("OnMouseUp", function() edit:SetFocus(); edit:HighlightText() end)
		local clear = CreateFrame("Button", nil, f, "BackdropTemplate")
		clear:SetSize(80, 22)
		clear:SetPoint("BOTTOMRIGHT", -12, 8)
		clear:SetBackdrop(COPY_BACKDROP)
		UI:Paint(clear, T.panel, 1)
		clear:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
		local cfs = clear:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		cfs:SetPoint("CENTER", 0, 0)
		clear:SetFontString(cfs)
		clear:SetText(L["Clear"])
		clear:SetScript("OnClick", clearSeenProcs)
		clear:SetScript("OnEnter", function(self)
			self:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Clear"], 1, 1, 1)
			GameTooltip:AddLine(L["Empties the list of seen procs."], nil, nil, nil, true)
			GameTooltip:Show()
		end)
		clear:SetScript("OnLeave", function(self)
			self:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
			GameTooltip:Hide()
		end)
		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		hint:SetPoint("BOTTOMLEFT", 14, 13)
		hint:SetPoint("RIGHT", clear, "LEFT", -8, 0)
		hint:SetJustifyH("LEFT")
		hint:SetTextColor(0.553, 0.592, 0.647)
		hint:SetText(L["Copy and paste it into a bug report or send it to the author."])
		f.edit = edit
		seenFrame = f
	end
	seenFrame:Show()
	refreshSeenProcs()
end

-- Own window instead of a page in the game's options: drag it anywhere, it stays open
-- while you play, and every change shows at once.
local win
local function buildWindow()
	local UI = _G.LibStub("BencepoUI-1.0")
	-- the Bar tab went into Consumables (Dec 2026, Ben's option A: one tab), now its Bar page
	if db.uiTab == "bar" then
		db.uiTab = "cons"
		if type(db.uiPage) ~= "table" then db.uiPage = {} end
		db.uiPage.cons = db.uiPage.cons or "bar"
	end
	-- menu audit (Dec 25): Sounds became a page of Alerts
	if db.uiTab == "sounds" then
		db.uiTab = "alerts"
		if type(db.uiPage) ~= "table" then db.uiPage = {} end
		db.uiPage.alerts = "sounds"
	end
	-- colours of the logo family with ProcFlare's blue; the player's style (Appearance) on top
	win = UI:CreateWindow({ solid = true,
		name = "ProcFlareOptionsFrame", title = ADDON, addon = ADDON, width = 520, height = 400,
		subtitle = (RAW_VERSION and not RAW_VERSION:find("@")) and RAW_VERSION or nil,
		theme = UI:ApplyStyle({ accent = ACCENT }, db.style, UI:Look(db)), accent = ACCENT, db = db, posKey = "optPos",
		bugUrl = "https://github.com/Bencepo/ProcFlare/issues/new/choose",
		tabs = true, site = "https://bencepo.github.io/procflare/",
	})
	-- tabs (BencepoUI 33), in this order; the sections below pick their tab with win:Tab(key)
	-- Rebuff and Consumables only where their files are loaded (Forever: ProcFlare.toc)
	local has = { rebuff = ns.RebuffOptions ~= nil, cons = ns.ConsOptions ~= nil }
	for _, t in ipairs({ { "alerts", L["Alerts"], "bell" }, { "procs", L["Procs"], "list" }, { "rebuff", L["Rebuff"], "refresh" },
		{ "cons", L["Consumables"], "bag" }, { "look", L["Look"], "palette" } }) do
		if has[t[1]] ~= false then win:Tab(t[1], t[2], t[3]) end
	end
	-- the alerts and their sounds side by side: two pages of one tab (menu audit, Dec 25)
	local alertPages = win:Tab("alerts"):SubTabs({ { "alerts", L["Alerts"], "bell" }, { "sounds", L["Sounds"], "sound" } })
	local function opt(key, onChange)
		return function() return db[key] end, function(v)
			db[key] = v
			if onChange then onChange(v) end
		end
	end
	local LX, R = 16, 270

	-- always visible: what you do most
	local top = alertPages.alerts:Banner(86)
	local _, tiles = top:Tiles(0, 0, 496, 4, {
		{ "play", L["Preview"], preview, HAS_BIG and format(L["Shows %s and a weapon proc for 6 seconds, with sounds."], L[BIG_PROC.label])
			or L["Shows a weapon proc for 6 seconds, with its sound."] },
		{ "move", L["Move icons"], function() setMoving(not moving) end,
			L["Drag the icons where you want them. Your recent procs are shown: right-click one to mute or unmute it."] },
		{ "sound", L["Unmute all"], function() wipe(db.muted); refreshMoveMode() end, L["Alerts for every proc again."] },
		{ "list", L["Seen procs"], showSeenProcs, L["Every proc ProcFlare has seen with its spell ID, ready to copy."] },
	}, 54)
	win:OnRefresh(function() tiles[2]:SetText(moving and L["Done moving"] or L["Move icons"]) end)
	ns.win = win
	top:Text(2, -64, L["Muting: click \"Move icons\", then right-click a proc. Open this window with /pfl menu."], 490)

	-- collapsible sections, all closed at first
	-- the big proc's options only for the classes that have one (BIG): without them the left rows move
	-- up two places and the sliders two (under the right column's two rows)
	local up = HAS_BIG and 0 or 48
	local sec = alertPages.alerts:Section("alerts", L["Alerts"], HAS_BIG and 146 or 98, "bell")
	if HAS_BIG then
		sec:Check(LX, -8, format(L["%s alert"], L[BIG_PROC.label]), format(L["Big pulsing icon while %s is up (Clearcasting for druids, mages and shamans, Shadow Trance from Nightfall for warlocks)."],
			L[BIG_PROC.label]),
			opt("clearcasting", function() pcall(scan, true, false, false) end))
		sec:Check(LX, -32, L["Screen flash"], L["Short blue flash at the screen edges when Clearcasting procs."], opt("flash"))
	end
	sec:Check(LX, -56 + up, L["Other procs"], L["Small icons with countdown for weapon, trinket and talent procs."], opt("procs"))
	sec:Check(LX, -80 + up, L["Procs on the target"], L["Debuffs your weapon or talents put on your target, e.g. Icy Chill or Spell Vulnerability."],
		opt("targetProcs", function() pcall(scan, false, true, false) end))
	sec:Check(R, -8, L["Only my own procs"], L["Ignore short buffs other players put on you."], opt("onlyMine"))
	sec:Check(R, -32, L["Reactive abilities"], L["Overpower and Revenge (warrior), Riposte (rogue), Mongoose Bite and Counterattack (hunter): shown for the few seconds after a dodge, parry or block opens them. Only your class's ones. Works without \"Other procs\"."], opt("reactive", function() pcall(scan, false, false, true) end))
	sec:Slider(LX, -108 + up, L["Longest proc"], 5, 120, 5, function() return db.maxDuration end,
		function(v) db.maxDuration = v end, L["Buffs up to this many seconds count as procs."], 170,
		function(v) return v .. " s" end)
	sec:Slider(R, -108 + up, L["Size"], 50, 200, 10, function() return db.scale end,
		function(v) db.scale = v; layout() end, L["Size of the icons in percent."], 170,
		function(v) return v .. " %" end)

	-- sound picks: ProcFlare's own sounds and game sounds (numbers), plus SharedMedia sounds ("lsm:Name")
	local function soundItems()
		local items = {}
		for _, it in ipairs(SOUNDS) do items[#items + 1] = it end
		for _, it in ipairs(UI:SoundChoices()) do
			if it[1]:find("^lsm:") then items[#items + 1] = { it[1], format(L["Custom: %s"], it[2]) } end
		end
		return items
	end
	local packItems = {}
	for i, p in ipairs(PACKS) do packItems[#packItems + 1] = { i, p.name } end
	local soundTip = L[" Your own sounds: SharedMedia addons add theirs to the list. The mouse wheel scrolls it."]
	-- without a big proc: no Clearcasting sound; the proc sound moves up, the volume beside the channel,
	-- and changes play the proc sound
	local function testSound() return HAS_BIG and db.ccSound or db.procSound end
	sec = alertPages.sounds:Section("sound", L["Sound"], HAS_BIG and 140 or 96, "sound")
	sec:Dropdown(LX, -6, L["Sound pack"], 220, packItems, function() return db.pack or 1 end, function(v)
		local p = PACKS[v]
		if not p then return end
		db.pack, db.ccSound, db.procSound = v, p.cc, p.proc
		playSound(testSound(), true)
	end, L["Melee: drums, horns and steel. Caster: arcane, frost and fire. "]
		.. (HAS_BIG and L["Sets both sounds below; each can still be changed."] or L["Sets the proc sound; it can still be changed."]))
	if HAS_BIG then
		sec:Dropdown(R, -6, L["Clearcasting sound"], 220, soundItems, function() return db.ccSound end,
			function(v) db.ccSound = v; playSound(v, true) end, L["Sound when Clearcasting procs."] .. soundTip)
	end
	sec:Dropdown(LX, -52, L["Sound channel"], 220, CHANNELS, function() return db.channel end,
		function(v) db.channel = v; playSound(testSound(), true) end,
		L["Which of the game's volume sliders (System > Audio) controls ProcFlare's sounds."])
	sec:Dropdown(R, HAS_BIG and -52 or -6, L["Proc sound"], 220, soundItems, function() return db.procSound end,
		function(v) db.procSound = v; playSound(v, true) end, L["Sound when another proc fires."] .. soundTip)
	sec:Slider(HAS_BIG and LX or R, HAS_BIG and -100 or -52, L["Volume"], 25, 100, 25, function() return db.volume end,
		function(v) db.volume = v; playSound(testSound(), true) end,
		L["Volume of ProcFlare's own sounds. The game's volume slider for the sound channel applies on top."], 170,
		function(v) return v .. " %" end)

	-- per proc (2.0, #26): own sound, size and big icon for each proc this class has seen, saved per
	-- class (ns.ProcOpt); the procs come from the Seen procs list (db.procLog)
	local pick
	local function procItems()
		local names, count, items = {}, {}, {}
		for id, e in pairs(db.procLog) do
			if type(id) == "number" and type(e) == "table" and e.class == CLASS and type(e.name) == "string" then names[id] = e.name end
		end
		for id in pairs((db.procOpts and db.procOpts[CLASS]) or EMPTY) do
			if not names[id] then names[id] = spellName(id) or tostring(id) end
		end
		for _, name in pairs(names) do count[name] = (count[name] or 0) + 1 end
		-- ranks share a name: those show their spell ID too
		for id, name in pairs(names) do
			items[#items + 1] = { id, count[name] > 1 and format("%s (%d)", name, id) or name }
		end
		tsort(items, function(a, b) return a[2] < b[2] end)
		return items
	end
	-- the chosen proc, or the first in the list
	local function current()
		local items = procItems()
		for _, it in ipairs(items) do if it[1] == pick then return pick end end
		pick = items[1] and items[1][1]
		return pick
	end
	local function setOpt(key, value)
		if not current() then return end
		ns.SetProcOpt(pick, key, value)
		drawProcs()
	end
	win:Tab("procs")
	sec = win:Section("perproc", L["Per proc"], 128, "list")
	sec:Dropdown(LX, -6, L["Proc"], 220, procItems, current, function(v) pick = v end,
		L["A proc you have had on this class (the Seen procs list). Its settings below are saved for this class."],
		L["No procs seen yet"])
	sec:Dropdown(R, -6, L["Sound"], 220, function()
		local items = { { "default", L["Proc sound (Alerts > Sounds)"] } }
		for _, it in ipairs(soundItems()) do items[#items + 1] = it end
		return items
	end, function()
		local v = ns.ProcOpt(current()).sound
		if v == nil then return "default" end
		return v
	end, function(v)
		setOpt("sound", v ~= "default" and v or nil)
		if pick then playSound(ns.ProcSound(pick), true) end
	end, L["Sound when this proc fires: the proc sound, one of its own or None."] .. soundTip)
	sec:Slider(LX, -56, L["Icon size"], 50, 200, 10, function() return ns.ProcOpt(current()).size or 100 end,
		function(v) setOpt("size", v ~= 100 and v or nil) end,
		L["Size of this proc's icon in percent, on top of Size under Alerts."], 170,
		function(v) return v .. " %" end)
	sec:Check(R, -62, HAS_BIG and format(L["Show big like %s"], L[BIG_PROC.label]) or L["Show big"],
		HAS_BIG and format(L["A big pulsing icon with the proc's name instead of a small one, right of the %s icon."], L[BIG_PROC.label])
		or L["A big pulsing icon with the proc's name instead of a small one."],
		function() return ns.ProcOpt(current()).big end, function(v) setOpt("big", v or nil) end)
	local one = sec:Button(L["Preview"], 110, function() if current() then preview(pick) end end,
		L["Shows this proc for 6 seconds as set here, with its sound."], "play")
	one:SetPoint("TOPLEFT", LX, -96)
	local back = sec:Button(L["Reset this proc"], 130, function()
		if not current() then return end
		for _, key in ipairs({ "sound", "size", "big" }) do ns.SetProcOpt(pick, key, nil) end
		drawProcs()
	end, L["Back to the proc sound, 100 % and the small icon."])
	back:SetPoint("TOPLEFT", LX + 124, -96)

	-- the proc counter with the other settings of single procs (menu audit)
	sec = win:Section("counter", L["Proc counter"], 64, "chart")
	sec:Check(LX, -8, L["Show proc counter"], L["Small window that counts each proc in this fight and in the last fight. Drag it to move it."],
		opt("counter", function() drawCounter() end))
	sec:Check(R, -8, L["Reset when a fight starts"], L["Entering combat starts a new count; the old one becomes \"Last\". Off: the count runs on until you reset it."], opt("counterReset"))
	local reset = sec:Button(L["Reset counter"], 130, newFight, L["Starts a new count; the current one becomes \"Last\". Also: right-click the counter."])
	reset:SetPoint("TOPLEFT", LX, -34)

	-- rebuff icon (Rebuff.lua)
	if ns.RebuffOptions then
		win:Tab("rebuff")
		ns.RebuffOptions(win, LX, R)
	end
	-- consumables: one tab in five pages (BencepoUI 34, Ben's design A, Dec 24; Rotation its own page, Dec 25): the tiles, the bar, the rotation,
	-- the warnings and the profiles (Consumables.lua, ConsBar.lua, ConsProfiles.lua)
	if ns.ConsOptions then
		local consPages = win:Tab("cons"):SubTabs({ { "items", L["Items"], "bag" }, { "bar", L["Bar"], "grid" },
			{ "rotate", L["Rotation"], "refresh" }, { "warn", L["Warnings"], "bell" }, { "profiles", L["Profiles"], "layers" } })
		ns.ConsOptions(win, LX, R, consPages)
	end

	win:Tab("look")
	sec = win:Section("style", L["Window"], 56, "palette")
	sec:Dropdown(LX, -6, L["Style"], 200, UI:StyleChoices(true), function() return db.style or "logo" end, function(v)
		if v == (db.style or "logo") then return end
		db.style = v
		UI:AskReload()
	end, L["Colours of ProcFlare's windows, alerts and counter. Blizzard keeps the game's look for the alerts. Applies after reloading the interface."])
	sec:Text(R, -10, L["A new style applies after reloading the interface (/reload)."], 230)
	sec:WindowLook(UI:Look(db))
	-- the minimap switch sits here in every Bencepo addon (menu audit, Dec 25)
	sec = win:Section("general", L["General"], 32, "gear")
	sec:Check(LX, -8, L["Minimap button"], L["Show the ProcFlare button at the minimap."], opt("showMinimap", applyMinimap))
	-- the import offer on new characters (BencepoUI 33); Export and Import sit in the footer
	sec = win:Section("sharing", L["Share settings"], 32, "users")
	sec:OfferCheck(LX, -8)
	-- Preview and Move icons are tiles on the Alerts page; the footer keeps Export and Import only
	win:Footer()
	win:SelectTab(has[db.uiTab] ~= false and db.uiTab or "alerts")
end

local function ensureWindow()
	if not db then return nil end
	if not win then buildWindow() end
	return win
end

local function openOptions()
	local w = ensureWindow()
	if w then w:Toggle() end
end

-- The game's options only point to the window, so ProcFlare is still found there.
local function registerSettings()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local category, layoutCat = Settings.RegisterVerticalLayoutCategory(ADDON)
	if layoutCat and CreateSettingsButtonInitializer then
		layoutCat:AddInitializer(CreateSettingsButtonInitializer(L["ProcFlare has its own window"], L["Open"], function()
			-- the game's options stay open under it: HideUIPanel from addon code taints the game's
			-- panels (as closing the auction house did, BencepoUI minor 14)
			local w = ensureWindow()
			if w then w:Show() end
		end, L["Opens the ProcFlare window. It can be dragged anywhere and stays open while you play."], true))
	end
	Settings.RegisterAddOnCategory(category)
end

local function registerMinimap()
	local LibStub = _G.LibStub
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
	if not (LDB and LDBIcon) then return end
	local obj = LDB:NewDataObject(ADDON, {
		type = "launcher",
		text = ADDON,
		icon = "Interface\\AddOns\\ProcFlare\\Icons\\minimap",
		OnClick = function(_, button)
			if button == "RightButton" then preview()
			elseif IsShiftKeyDown() then setMoving(not moving)
			else openOptions() end
		end,
		OnTooltipShow = function(tt)
			tt:AddLine(ADDON)
			tt:AddLine(L["|cffffffffLeft-click:|r options"], 0.8, 0.8, 0.8)
			tt:AddLine(L["|cffffffffShift-click:|r move / mute procs"], 0.8, 0.8, 0.8)
			tt:AddLine(L["|cffffffffRight-click:|r preview"], 0.8, 0.8, 0.8)
			if restricted then tt:AddLine(L["Buff details are hidden from addons right now, new procs may be missed."], 1, 0.5, 0.3, true) end
		end,
	})
	db.minimap = db.minimap or {}
	db.minimap.hide = not db.showMinimap
	LDBIcon:Register(ADDON, obj, db.minimap)
end

-- Entry in the game's addon menu (the button next to the minimap).
function ProcFlare_OnCompartmentClick(_, button)
	if button == "RightButton" then preview() else openOptions() end
end

SLASH_PROCFLARE1 = "/procflare"
SLASH_PROCFLARE2 = "/pfl"
SLASH_PROCFLARE3 = "/pf"
SlashCmdList.PROCFLARE = function(msg)
	if not db then return end
	msg = strtrim(msg or ""):lower()
	if ns.Trail then ns.Trail("/pfl " .. msg) end
	if msg == "test" then preview()
	elseif msg == "debug" then
		db.debug = not db.debug
		print(PREFIX .. "debug " .. (db.debug and "on" or "off"))
	elseif msg == "move" then setMoving(not moving)
	elseif msg == "reset" then newFight()
	elseif msg == "cons" then
		if ns.ConsDebug then ns.ConsDebug() end
	elseif msg == "rebuffdebug" then
		if ns.RebuffDebug then ns.RebuffDebug() end
	elseif msg == "rebuff" then
		if ns.RebuffToggle then ns.RebuffToggle() end
		if win then win:Refresh() end
	elseif msg == "counter" then db.counter = not db.counter; drawCounter(); if win then win:Refresh() end
	else openOptions() end -- "menu", "settings" or nothing: the window
end

---------------------------------------------------------------- events
local HAS_PROBES = (PROBES[CLASS] ~= nil) or (CAST_PROBES[CLASS] ~= nil)
local HAS_USABLE_CLASS = HAS_PROBES or (REACTIVE[CLASS] ~= nil)
local UNTOUCHED_SOUNDS = { [8959] = true, [3175] = true, [-1] = true, [-2] = true }

local function pickInitialPack()
	if db.packPicked then return end
	db.packPicked = true
	db.pack = guessPack()
	if UNTOUCHED_SOUNDS[db.ccSound] then db.ccSound = PACKS[db.pack].cc end
	if UNTOUCHED_SOUNDS[db.procSound] then db.procSound = PACKS[db.pack].proc end
end

local scanQueued = false
local dirtyPlayer, dirtyTarget, dirtyReactive = false, false, false
local usablePending = false

local function runQueuedScan()
	scanQueued = false
	local dp, dt, dr = dirtyPlayer, dirtyTarget, dirtyReactive
	dirtyPlayer, dirtyTarget, dirtyReactive = false, false, false
	local ok, err = pcall(scan, dp, dt, dr)
	if not ok and db and db.debug then print(PREFIX .. tostring(err)) end
end

local function queueScan(p, t, r)
	if p == nil and t == nil and r == nil then p, t, r = true, true, true end
	if p then dirtyPlayer = true end
	if t then dirtyTarget = true end
	if r then dirtyReactive = true end
	if scanQueued then return end
	scanQueued = true
	C_Timer.After(0, runQueuedScan)
end

local function runUsableScan()
	usablePending = false
	if not db then return end
	local wantPlayer = HAS_PROBES and db.clearcasting
	local doReactive = wantReactive()
	if wantPlayer or doReactive then
		queueScan(wantPlayer, false, doReactive)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, arg1, _, arg3)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		self:UnregisterEvent("ADDON_LOADED")
		ProcFlareDB = ProcFlareDB or {}
		db = ProcFlareDB
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then db[k] = v end
		end
		-- 0.1.6: the old default game sounds move to ProcFlare's own sounds once.
		if not db.ownSounds then
			if db.ccSound == 8959 then db.ccSound = -1 end
			if db.procSound == 3175 then db.procSound = -2 end
			db.ownSounds = true
		end
		db.muted = db.muted or {}
		db.seen = db.seen or {}
		db.procLog = db.procLog or {}
		-- errors, What's new, settings strings and the import offer (Share.lua, BencepoUI 33): before
		-- Rebuff and the consumables make this character's own entries
		if ns.ShareInit then pcall(ns.ShareInit, db) end
		layout()
		pcall(ns.SkinAlerts)
		drawCounter()
		if ns.RebuffInit then ns.RebuffInit(db, PREFIX) end
		pcall(ns.EditModeInit)
		if ns.ConsInit then ns.ConsInit(db, PREFIX) end
		registerSettings()
		registerMinimap()
		self:RegisterUnitEvent("UNIT_AURA", "player", "target")
		self:RegisterEvent("PLAYER_TARGET_CHANGED")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		-- The game's own proc glow and ability usability change with Clearcasting / reactives.
		local extraEvents = { "SPELL_ACTIVATION_OVERLAY_SHOW", "SPELL_ACTIVATION_OVERLAY_HIDE",
			"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
			"SPELLS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_EQUIPMENT_CHANGED",
			"TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED" }
		if HAS_USABLE_CLASS then
			extraEvents[#extraEvents + 1] = "SPELL_UPDATE_USABLE"
			extraEvents[#extraEvents + 1] = "ACTIONBAR_UPDATE_USABLE"
		end
		-- temporary weapon enchants (oils, stones, imbues) change without an equipment change
		pcall(self.RegisterUnitEvent, self, "UNIT_INVENTORY_CHANGED", "player")
		for _, e in ipairs(extraEvents) do
			pcall(self.RegisterEvent, self, e)
		end
	elseif event == "SPELLS_CHANGED" then
		buildReactives()
		buildProbes()
		ns.BuildWatch()
	elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "TRAIT_CONFIG_UPDATED"
		or event == "CHARACTER_POINTS_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
		ns.BuildWatch()
	elseif event == "PLAYER_ENTERING_WORLD" then
		buildReactives()
		buildProbes()
		ns.BuildWatch()
		-- a glow that ended behind a loading screen sends no HIDE
		if ns.castProc then ns.castProc.glow = nil end
		baseline = true
		targetBaseline = true
		queueScan(true, true, true)
		-- 0.2.0: pick the sound pack once from class and talents, unless sounds were picked by hand.
		if not db.packPicked then
			C_Timer.After(3, pickInitialPack)
		end
	elseif event == "UNIT_AURA" then
		if arg1 == "target" then
			if db.procs and db.targetProcs then queueScan(false, true, false) end
		else
			queueScan(true, false, false)
		end
	elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
		if event == "PLAYER_REGEN_DISABLED" and db.counterReset then newFight() end
		queueScan(true, db.procs and db.targetProcs, #reactives > 0)
	elseif event == "SPELL_UPDATE_USABLE" or event == "ACTIONBAR_UPDATE_USABLE" then
		-- Fires on every resource change. Only needed to see the big proc through free or
		-- instant spells and the reactive abilities: one scan 0.1 s after the first of a burst.
		if not usablePending and ((HAS_PROBES and db.clearcasting) or wantReactive()) then
			usablePending = true
			C_Timer.After(0.1, runUsableScan)
		end
	elseif event == "SPELL_ACTIVATION_OVERLAY_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
		if db.debug then print(PREFIX .. event .. " " .. tostring(not issecret(arg1) and arg1 or "?")) end
		local wantP, wantR = false, false
		if HAS_BIG and arg1 and not issecret(arg1) and ns.IsBigProc(arg1, spellName(arg1)) then
			overlayCC = true
			wantP = true
		end
		if arg1 and not issecret(arg1) and reactiveById[arg1] then
			reactiveById[arg1].glow = true
			wantR = true
		end
		local c = ns.castProc
		if c and arg1 and not issecret(arg1) then
			local name = spellName(arg1)
			if name and (name == c.name or name == spellName(c.spell)) then c.glow, wantP = true, true end
		end
		if wantP or wantR then queueScan(wantP, false, wantR) end
	elseif event == "SPELL_ACTIVATION_OVERLAY_HIDE" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		local wantP, wantR = false, false
		if HAS_BIG and (not arg1 or issecret(arg1) or ns.IsBigProc(arg1, spellName(arg1))) then
			overlayCC = false
			wantP = true
		end
		if arg1 and not issecret(arg1) and reactiveById[arg1] then
			reactiveById[arg1].glow = nil
			wantR = true
		elseif not arg1 or issecret(arg1) then
			for i = 1, #reactives do reactives[i].glow = nil end
			wantR = #reactives > 0
		end
		local c = ns.castProc
		if c and c.glow then
			local name = arg1 and not issecret(arg1) and spellName(arg1)
			if not name or name == c.name or name == spellName(c.spell) then c.glow, wantP = false, true end
		end
		if wantP or wantR then queueScan(wantP, false, wantR) end
	elseif event == "PLAYER_TARGET_CHANGED" then
		targetBaseline = true
		wipe(knownTarget)
		local removed = false
		for j = #procs, 1, -1 do
			if procs[j].target then
				tremove(procs, j)
				removed = true
			end
		end
		if removed then drawProcs() end
		if db.procs and db.targetProcs and UnitExists("target") then
			queueScan(false, true, false)
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if arg3 and not issecret(arg3) then
			local name = spellName(arg3)
			if name then recentCasts[name] = GetTime() end
		end
	end
end)
