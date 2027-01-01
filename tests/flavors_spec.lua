-- lua5.1 tests/flavors_spec.lua (from the repo root): the .toc files of the other game versions load the
-- same files in the same order as ProcFlare.toc, without the parts that only fit Forever.
local ONLY_FOREVER = { ["Rebuff.lua"] = true, ["ConsData.lua"] = true, ["ConsKind.lua"] = true, ["Consumables.lua"] = true,
	["ConsRotate.lua"] = true, ["ConsBar.lua"] = true, ["ConsProfiles.lua"] = true }
local function files(toc)
	local out, head = {}, {}
	for line in io.lines(toc) do
		line = line:gsub("\r", "")
		local key, value = line:match("^## ([%w%-]+): (.*)$")
		if key then head[key] = value elseif line ~= "" and line:sub(1, 1) ~= "#" then out[#out + 1] = line end
	end
	return out, head
end
local base, bh = files("ProcFlare.toc")
local want = {}
for _, f in ipairs(base) do
	if not ONLY_FOREVER[f] then want[#want + 1] = f end
	if f == "ProcFlare.lua" then want[#want + 1] = "OtherVersions.lua" end
end
-- every key binding has a name there
local names = setmetatable({}, { __index = _G })
assert(loadfile("OtherVersions.lua"))
local chunk = setfenv(loadfile("OtherVersions.lua"), setmetatable({ _G = names }, { __index = _G }))
chunk("ProcFlare", { L = setmetatable({}, { __index = function(_, k) return k end }) })
for line in io.lines("Bindings.xml") do
	local n = line:match('<Binding name="([^"]+)"')
	if n then assert(rawget(names, "BINDING_NAME_" .. n), "no name for " .. n) end
end
for toc, interface in pairs({ ["ProcFlare_Vanilla.toc"] = "11509", ["ProcFlare_TBC.toc"] = "20506" }) do
	local got, h = files(toc)
	assert(table.concat(got, "|") == table.concat(want, "|"), toc .. ": other files than ProcFlare.toc")
	assert(h.Interface == interface, toc .. ": interface " .. tostring(h.Interface))
	for _, k in ipairs({ "Title", "Version", "SavedVariables", "X-Curse-Project-ID", "X-Wago-ID", "IconTexture" }) do
		assert(h[k] == bh[k], toc .. ": " .. k)
	end
end
print("flavors ok")
