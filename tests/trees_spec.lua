-- The talent tree with the most points (Consumables.lua, ns.BestTree) on Forever's trait system:
-- lua5.1 tests/trees_spec.lua. Only that part of the file is loaded.
-- luacheck: ignore 111 112 113
local f = assert(io.open("Consumables.lua", "r"))
local src = f:read("*a"):gsub("\r\n", "\n")
f:close()
local from = assert(src:find("-- WoW Forever's talents are the trait system", 1, true))
local to = assert(src:find("-- The player's role: the setting", from, true))
local ns, clock = {}, 100
GetTime = function() return clock end
C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end, GetCombatConfigIDForSpecGroup = function() return 7 end }
local ranks = { 2, 0, 5 }
C_Traits = {
	GetConfigInfo = function(id) return id == 7 and { treeIDs = { 1082 } } or nil end,
	GetGroupDisplayInfoByTreeID = function() -- not in screen order
		return { { groupID = 3, displayName = "Restoration" }, { groupID = 1, displayName = "Balance" }, { groupID = 2, displayName = "Feral" } }
	end,
	GetTreeNodes = function() return { 1, 2, 3 } end,
	GetNodeInfo = function(_, n) return { currentRank = ranks[n], posX = n * 3000, groupIDs = { 99, n } } end,
}
local isReadable = function(v) return v ~= nil end
assert((loadstring or load)("local ns, issecret, readable = ...\n" .. src:sub(from, to - 1)))(ns, function() return false end,
	function(v) return isReadable(v) end)
assert(ns.BestTree() == 3, "third tree from the left")
ranks = { 0, 9, 0 }
assert(ns.BestTree() == 3, "kept for 10 s")
clock = 111
assert(ns.BestTree() == 2)
local traits = C_Traits
clock, C_Traits = 130, nil
assert(ns.BestTree() == nil, "no talents to read")
C_Traits = traits
assert(ns.BestTree() == 2, "no answer is not kept")
traits.GetGroupDisplayInfoByTreeID = function() return { { groupID = "secret", displayName = "Balance" } } end
isReadable = function(v) return v ~= nil and v ~= "secret" end
clock = 200
assert(ns.BestTree() == nil, "a secret group id is never tested")
print("trees_spec OK")
