--!strict
--[[
	Matchmaking.luau – versteckter Stärkewert, Suchfenster, Bots.

	Jedes Team hat einen versteckten Stärkewert aus Level, Seltenheit, Variante und
	Hybrid-Status der 3 Dinos. Er wird dem Spieler NIE angezeigt.

	    Dino-Stärke = levelWeight × Level
	                  + rarityPoints[Seltenheit]
	                  + variantPoints[Variante]
	                  + (Hybrid ? hybridPoints : 0)

	    Team-Stärke = Summe der Dino-Stärken

	Suche: Es wird ein Gegner gesucht, dessen Team-Stärke innerhalb von
	± (initialWindow + Schritte × expandPerStep) relativ zur eigenen liegt.
	Alle expandIntervalSeconds wird das Fenster um expandPerStep grösser,
	bis maxWindow. Findet sich nach botWaitSeconds niemand, gibt es einen Bot.
	Bots NUR, wenn kein Gegner gefunden wird.

	Alle Zahlen sind OFFENE Standardwerte.
]]

local Matchmaking = {}

Matchmaking.weights = {
	levelWeight = 1.0,
	rarityPoints = {
		Common = 10,
		Uncommon = 25,
		Rare = 60,
		Epic = 130,
		Legendary = 300,
		Mythic = 700,
		Secret = 1500,
	} :: { [string]: number },
	variantPoints = {
		None = 0,
		Gold = 10,
		Diamond = 25,
		Shadow = 60,
		Neon = 150,
		Galaxy = 300,
		Rainbow = 600,
	} :: { [string]: number },
	hybridPoints = 100,
}

--- Suchfenster (relativ zur eigenen Team-Stärke: 0.10 = ±10 %).
Matchmaking.search = {
	initialWindow = 0.10,
	expandPerStep = 0.10,
	expandIntervalSeconds = 5,
	maxWindow = 0.60,
}

--- Bots (nur Ersatz, wenn kein Gegner gefunden wird).
Matchmaking.bot = {
	--- Nach so vielen Sekunden Suche tritt ein Bot an.
	waitSeconds = 20,
	--- Bot-Stärke liegt zufällig innerhalb ±5 % der Spieler-Stärke.
	strengthVariance = 0.05,
	--- Chance pro Kreis, dass der Bot einen Fehler macht (glaubwürdig, nicht perfekt).
	mistakeChance = 0.15,
	--- Chance, dass der Bot einen Block verpasst.
	blockMissChance = 0.35,
}

--- Stärke eines einzelnen Dinos.
function Matchmaking.getDinoStrength(level: number, rarityId: string, variantId: string, isHybrid: boolean): number
	local w = Matchmaking.weights
	local strength = w.levelWeight * level
	strength += w.rarityPoints[rarityId] or 0
	strength += w.variantPoints[variantId] or 0
	if isHybrid then
		strength += w.hybridPoints
	end
	return strength
end

--- Suchfenster nach `elapsedSeconds` Suchzeit (relativ, z. B. 0.2 = ±20 %).
function Matchmaking.getSearchWindow(elapsedSeconds: number): number
	local s = Matchmaking.search
	local steps = math.floor(math.max(elapsedSeconds, 0) / s.expandIntervalSeconds)
	return math.min(s.initialWindow + steps * s.expandPerStep, s.maxWindow)
end

return Matchmaking
