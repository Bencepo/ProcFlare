-- Settings strings (Share.lua), outside the game: lua5.1 tests/share_spec.lua
-- luacheck: ignore 111 112 113 121 122 212
UnitName = function() return "Alpha" end
GetRealmName = function() return "Realm" end
UnitClass = function() return "Mage", "MAGE" end
time = os.time
local reg
local UI = { Register = function(_, _, o) reg = o end }
-- as BencepoUI's SettingsApply: a value of another type than the one there is skipped
function UI:SettingsApply(dst, data, keys)
	for _, k in ipairs(keys) do
		local v = data[k]
		if v ~= nil and (dst[k] == nil or type(dst[k]) == type(v)) then dst[k] = v end
	end
end
LibStub = function() return UI end

local ns = { consKeys = { consBarSize = true, consBarBgColor = true } }
assert(loadfile("Locales.lua"))("ProcFlare", ns)
assert(loadfile("Share.lua"))("ProcFlare", ns)
local db = { ccSound = -1, procSound = -2, scale = 100, consRotSpells = { [1] = true }, uiTab = "look", anchorPos = { 0, 0 },
	consBarSize = 40 }
ns.ShareInit(db)
local has = {}
for _, k in ipairs(reg.share.keys()) do has[k] = true end
assert(not has.consRotSpells and not has.uiTab and not has.anchorPos, "caches and window state stay out")
assert(has.procOpts, "settings not saved yet can be imported")
assert(not has.consBarSize and not has.consBarBgColor, "live consumables settings travel only in profiles")
reg.share.apply({ consBarSize = 99 })
assert(db.consBarSize == 40, "an import never writes the live consumables settings")
reg.share.apply({ ccSound = "lsm:Bell", procSound = 0, scale = 150, procOpts = { MAGE = {} }, uiTab = "cons" })
assert(db.ccSound == "lsm:Bell" and db.procSound == 0, "sounds change type")
assert(db.scale == 150 and db.procOpts.MAGE and db.uiTab == "look", "the rest as before")
-- consumables profiles: an import only adds
local mine = { consBarSize = 40 }
db.consProfiles = { ["Alpha-"] = mine, Raid = { consBarSize = 30 } }
local theirs = { Raid = { consBarSize = 50 }, ["Bob-"] = { consBarSize = 20 } }
for _ = 1, 2 do reg.share.apply({ consProfiles = theirs }) end -- twice: no second copy
local n = 0
for _ in pairs(db.consProfiles) do n = n + 1 end
assert(n == 4 and db.consProfiles["Alpha-"] == mine and db.consProfiles.Raid.consBarSize == 30, "own profiles stay")
assert(db.consProfiles["Bob-"].consBarSize == 20 and db.consProfiles["Raid (imported)"].consBarSize == 50, "new ones are added")
io.write("share_spec: ok\n")
