-- ProcFlare on Classic Era and Burning Crusade Classic Anniversary (ProcFlare_Vanilla.toc, ProcFlare_TBC.toc)
-- Copyright (c) 2026 Bencepo. All rights reserved.
--
-- The game reads Bindings.xml everywhere, also where Rebuff and the consumables bar are not loaded.
-- Without names the key bindings list would show raw text for them.

local _, ns = ...
local TEXT = ns.L["Only on WoW Forever"]
_G["BINDING_HEADER_PROCFLARE"] = "ProcFlare"
_G["BINDING_HEADER_PROCFLARECONS"] = "ProcFlare"
_G["BINDING_NAME_CLICK ProcFlareRebuff:LeftButton"] = TEXT
for _, key in ipairs({ "FOOD", "DRINK", "BUFFFOOD", "HEALING", "HEALTHSTONE", "MANA", "RUNE", "POTION", "PROTECTION",
	"FLASK", "ELIXIR", "JUJU", "SCROLL", "BANDAGE", "WEAPON", "EXPLOSIVE", "QUEST", "HEARTH",
	"CUSTOM1", "CUSTOM2", "CUSTOM3", "CUSTOM4" }) do
	_G["BINDING_NAME_CLICK ProcFlareConsBar" .. key .. ":LeftButton"] = TEXT
end
