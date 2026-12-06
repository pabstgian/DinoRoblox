--!strict
--[[
	Leveling.luau – Level bis 999, XP-Kurve, Modellwachstum, Fossilisieren.

	XP-Kurve: Die ersten Level gehen schnell, höhere Level brauchen deutlich mehr XP.

	    xpForLevel(n) = floor(baseXp + growth × n ^ exponent)

	  xpForLevel(n) ist die XP-Menge, um von Level n auf Level n+1 aufzusteigen.
	  Mit den Standardwerten (base 25, growth 0.2, exponent 1.45) und 120 XP pro Sieg
	  (Economy.xpPerWin) ergibt das grob: Level 10 nach ca. 2 Siegen, Level 100 nach
	  ca. 75 Siegen, Level 999 nach ca. 15'000 Siegen pro Dino. OFFEN, nur Standard.
	  Alle Werte sind hier zentral einstellbar.

	Modellwachstum: Das Modell wächst beim Level-Up sichtbar, aber gedeckelt.

	    t = (level - 1) / (maxLevel - 1)
	    scale = 1 + maxGrowth × t ^ curve

	  curve < 1 heisst: früh sichtbar viel Wachstum, später flacher.
	  Der Wert wird zusätzlich mit der Seltenheits-Skalierung (Rarities.modelScale)
	  multipliziert (macht der Modell-/Anzeige-Code).
]]

local Leveling = {}

Leveling.maxLevel = 999
Leveling.startLevel = 1

--- XP-Kurve (OFFEN, Standardwerte).
Leveling.xpCurve = {
	baseXp = 25,
	growth = 0.2,
	exponent = 1.45,
}

--- Modellwachstum (OFFEN, Standardwerte).
Leveling.modelGrowth = {
	--- Zusätzliche Skalierung bei Max-Level (0.6 = +60 %).
	maxGrowth = 0.6,
	--- Kurvenform, < 1 = früh schneller sichtbar.
	curve = 0.5,
	--- Härtere Obergrenze der Level-Skalierung (Sicherheitsdeckel).
	maxScale = 1.6,
}

--- Fossilisieren (Prestige): Dino auf Max-Level -> permanente Trophäe + dauerhafter Bonus.
Leveling.fossilize = {
	requiredLevel = 999,
	--- Dauerhafter Bonus auf alle Kampfwerte des fossilisierten Dinos (1.10 = +10 %). OFFEN.
	statMultiplier = 1.10,
	--- Zusätzlich sichtbares Modellwachstum (0.05 = +5 %). OFFEN.
	modelScaleBonus = 0.05,
	--- Der Dino behält sein Level und bleibt spielbar (kein Zurücksetzen). OFFEN.
	resetsLevel = false,
	--- Der Dino bekommt eine permanente Trophäe (Park / Lexikon).
	grantsTrophy = true,
}

--- XP, um von Level `level` auf `level + 1` aufzusteigen.
--- Bei Max-Level (oder höher) gibt es nichts mehr zu gewinnen: 0.
function Leveling.xpForLevel(level: number): number
	if level >= Leveling.maxLevel then
		return 0
	end
	local n = math.max(level, 1)
	local curve = Leveling.xpCurve
	return math.floor(curve.baseXp + curve.growth * n ^ curve.exponent)
end

--- Gesamt-XP, die nötig sind, um Level `level` zu erreichen (Level 1 = 0 XP).
function Leveling.totalXpToReach(level: number): number
	local total = 0
	for n = 1, math.min(level, Leveling.maxLevel) - 1 do
		total += Leveling.xpForLevel(n)
	end
	return total
end

--- Level und Rest-XP aus einer Gesamt-XP-Zahl. Gibt (level, xpIntoLevel) zurück.
function Leveling.levelFromTotalXp(totalXp: number): (number, number)
	local level = Leveling.startLevel
	local remaining = math.max(totalXp, 0)
	while level < Leveling.maxLevel do
		local need = Leveling.xpForLevel(level)
		if remaining < need then
			break
		end
		remaining -= need
		level += 1
	end
	if level >= Leveling.maxLevel then
		remaining = 0
	end
	return level, remaining
end

--- Skalierungsfaktor des Modells durch das Level (>= 1, gedeckelt).
function Leveling.getLevelScale(level: number): number
	local growth = Leveling.modelGrowth
	local span = math.max(Leveling.maxLevel - 1, 1)
	local t = math.clamp((level - 1) / span, 0, 1)
	local scale = 1 + growth.maxGrowth * t ^ growth.curve
	return math.min(scale, growth.maxScale)
end

return Leveling
