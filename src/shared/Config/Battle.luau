--!strict
--[[
	Battle.luau – Kampfsystem-Werte.

	Auto-Battler: 3 Dinos pro Team, einer steht auf dem Feld, Normalangriffe laufen
	automatisch, die Spezialfähigkeit lädt sich je nach Seltenheit auf
	(Rarities.specialChargeSeconds). Ist sie geladen, tippt man leuchtende Kreise
	der Reihe nach im richtigen Moment (Kombo). Gelungene Kombos laden die Super-Leiste.

	Der SERVER entscheidet Treffer, Schaden und Ergebnis. Der Client meldet nur Eingaben
	(Zeitstempel) und zeigt an. Kreis-Muster sind zufällig (kein Auswendiglernen / Makro).

	Alle Zahlen sind OFFENE Standardwerte.
]]

local Battle = {}

--- Dinos pro Team.
Battle.teamSize = 3

--- Ziel-Kampfdauer in Sekunden (Balancing-Ziel, kein hartes Limit).
Battle.targetDurationSeconds = { min = 60, max = 120 }

--- Normalangriff: Grundabstand in Sekunden (Tempo-Wert verkürzt ihn, Formel: Kampf-Agent).
Battle.autoAttackIntervalSeconds = 1.8

---------------------------------------------------------------------------
-- Blocken
---------------------------------------------------------------------------
Battle.block = {
	--- Die gegnerische Spezialfähigkeit blitzt so lange vorher rot auf.
	warningSeconds = 1.0,
	--- Wer richtig getimt blockt, bekommt so viel weniger Schaden (0.5 = 50 %).
	damageReduction = 0.5,
	--- Zeitfenster um den Einschlag: Eingabe zählt zwischen (Einschlag - before) und (Einschlag + after).
	windowBeforeSeconds = 0.35,
	windowAfterSeconds = 0.10,
	--- Server-Toleranz für Netzwerk-Verzögerung (Sekunden).
	latencyToleranceSeconds = 0.15,
}

---------------------------------------------------------------------------
-- Kombo-Bewertung pro Kreis
-- windowSeconds = Abstand zwischen Tipp und idealem Zeitpunkt (±). Wird mit
-- Rarities.comboWindowScale multipliziert (seltene Dinos = schwieriger).
-- damageFactor = Anteil des vollen Spezial-Schadens für diesen Kreis.
-- superCharge  = Punkte, die dieser Kreis auf die Super-Leiste lädt.
---------------------------------------------------------------------------
export type RatingDef = {
	id: string,
	displayName: string,
	windowSeconds: number,
	damageFactor: number,
	superCharge: number,
}

Battle.ratings = {
	{ id = "Perfect", displayName = "Perfekt", windowSeconds = 0.12, damageFactor = 1.0, superCharge = 10 },
	{ id = "Good", displayName = "Gut", windowSeconds = 0.30, damageFactor = 0.65, superCharge = 5 },
	{ id = "Missed", displayName = "Verpasst", windowSeconds = math.huge, damageFactor = 0.25, superCharge = 0 },
} :: { RatingDef }

--- Super-Leiste.
Battle.super = {
	--- Voller Wert der Leiste.
	maxCharge = 100,
	--- Schaden der Super-Fähigkeit relativ zur normalen Spezialfähigkeit.
	damageMultiplier = 2.5,
	--- Die Leiste bleibt nach einem K.O. des Dinos erhalten (gehört dem Spieler, nicht dem Dino).
	persistsBetweenDinos = true,
}

---------------------------------------------------------------------------
-- Siegesanimationen (auswählbar)
---------------------------------------------------------------------------
export type VictoryAnimationDef = { id: string, displayName: string }

Battle.victoryAnimations = {
	{ id = "RoarShockwave", displayName = "Brüllen mit Schockwelle" },
	{ id = "StompDust", displayName = "Stampfen mit Staubwolke" },
	{ id = "BoneFireworks", displayName = "Knochen-Feuerwerk" },
	{ id = "Meteor", displayName = "Meteor im Hintergrund" },
	{ id = "CrownDrop", displayName = "Krone fällt auf den Kopf" },
	{ id = "VictoryDance", displayName = "Siegestanz" },
} :: { VictoryAnimationDef }

Battle.defaultVictoryAnimationId = "RoarShockwave"

---------------------------------------------------------------------------
-- Modi und Belohnungen
-- rewards = false: der Modus bringt weder Glück noch XP noch Währung noch Pass-XP
-- (Schutz gegen Win-Trading mit Zweitkonten). OFFEN, Standard.
---------------------------------------------------------------------------
Battle.modes = {
	Ranked1v1 = { displayName = "1v1", rewards = true },
	Friendly = { displayName = "Freundeskampf", rewards = false },
	BossRaid = { displayName = "Boss-Raid", rewards = true },
}

--- Ein Gegner verlässt den Kampf: der Verbleibende gewinnt mit voller Belohnung.
Battle.forfeitGivesFullReward = true

--- Boss-Raid (Belohnungen und Spielerzahl OFFEN, Standard).
Battle.bossRaid = {
	minPlayers = 2,
	maxPlayers = 4,
	--- Boss-HP wird mit (1 + (Spieler - 1) × hpPerExtraPlayer) multipliziert.
	hpPerExtraPlayer = 0.75,
	targetDurationSeconds = { min = 90, max = 180 },
	--- Belohnung pro Teilnehmer bei Sieg.
	rewards = {
		currency = 10, -- Zweitwährung
		xpPerDino = 150,
		seasonPassXp = 100,
		--- Zählt ein Boss-Sieg als Sieg für Glück (luckPerWin)?
		countsForLuck = true,
		--- Zählt ein Boss-Sieg für die Siegesserie?
		countsForStreak = false,
	},
}

--- Findet das Rating zu einem Abstand `offsetSeconds` (Betrag) und einem Seltenheits-Fenster-Faktor.
function Battle.rate(offsetSeconds: number, comboWindowScale: number): RatingDef
	local off = math.abs(offsetSeconds)
	for _, rating in Battle.ratings do
		if off <= rating.windowSeconds * comboWindowScale then
			return rating
		end
	end
	return Battle.ratings[#Battle.ratings]
end

return Battle
