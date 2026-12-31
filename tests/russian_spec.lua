-- Russian bends its words: stats are found in every form of the game's own names, and only there.
-- Run from the repo root: lua5.1 tests/russian_spec.lua (sentences of my own, not the client's exact texts)
local ns = {}
assert(loadfile("ConsKind.lua"))("ProcFlare", ns)
local K = ns.ConsKind
local words = K.Words({
	stats = { { "Сила", "STR" }, { "Ловкость", "AGI" }, { "Выносливость", "STA" }, { "Интеллект", "INT" }, { "Дух", "SPI" },
		{ "Броня", "ARMOR" }, { "Сила атаки", "AP" }, { "Защита", "DEF" } },
	more = { { "Сила заклинаний", "SP" } },
	sec = { "%d сек." }, min = { "%d мин." }, hour = { "%d ч." }, health = "Здоровье", mana = "Мана", fed = "Сытость",
})
local function read(text)
	local e, t = K.Read(text, words), {}
	for k in pairs(e.stats) do t[#t + 1] = k end
	table.sort(t)
	return table.concat(t, ","), e
end
local function eq(a, b) if a ~= b then error("expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local got, e = read("Увеличивает силу на 25 ед. на 1 ч.")
eq(got, "STR")
eq(e.minutes, 60)
eq(e.amount, 25)
eq((read("Повышает ловкость на 15 на 30 мин.")), "AGI")
eq((read("Увеличение выносливости и духа на 10.")), "SPI,STA")
eq((read("Повышает интеллект на 18.")), "INT")
eq((read("Увеличивает броню на 250.")), "ARMOR")
eq((read("Увеличивает силу атаки на 35.")), "AP")
eq((read("Увеличивает силу заклинаний на 35.")), "SP")
eq((read("Увеличивает силу и силу атаки на 35.")), "AP,STR")
eq((read("Усиливает следующее заклинание.")), "")
eq((read("Восстанавливает 100 ед. маны.")), "")
got, e = read("Восполняет от 1050 до 1750 ед. здоровья.")
eq(got, "")
eq(e.lo, 1050)
eq(e.hi, 1750)
eq(e.res, "Здоровье")
eq(K.Lower("ЭЛИКСИР Ёж"), "эликсир ёж")
print("russian_spec: ok")
