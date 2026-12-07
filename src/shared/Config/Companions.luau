--!strict
--[[
	Companions.luau – Begleiter-Slots, Begleiter-Glück (Varianten-Faktor) und Darstellung.

	Begleiter laufen dem Spieler in der Lobby nach und geben nur passiv Glück
	(Werte pro Seltenheit: Luck.companionLuck). Sie kämpfen nicht mit.

	Die Gamepass-Stufen sind GESAMTE Slot-Zahlen (nicht zusätzlich):
	wer die Stufe 10 hat, hat 10 Slots. Die höchste besessene Stufe zählt.
	gamepassKey verweist auf Monetization.gamepasses.

	Begleiter-Glück je Begleiter (macht CompanionService.getLuckBonus):

	    luck = Luck.companionLuck[Seltenheit] × Companions.variantLuckMultiplier[Variante]
	    Summe aller ausgerüsteten Begleiter, höchstens Companions.maxLuckBonus.

	Die Varianten-CHANCEN beim Ziehen bleiben davon unberührt (fest, siehe Variants.luau).
	Hier bekommt nur ein bereits gezogener Dino mit Variante einen kleinen Bonus als Begleiter.

	Alle Werte unter `visual` betreffen nur die Darstellung beim Client (CompanionController).
]]

local Companions = {}

Companions.freeSlots = 3

export type SlotTier = { slots: number, gamepassKey: string }

Companions.tiers = {
	{ slots = 5, gamepassKey = "CompanionSlots5" },
	{ slots = 10, gamepassKey = "CompanionSlots10" },
	{ slots = 20, gamepassKey = "CompanionSlots20" },
} :: { SlotTier }

--- Faktor auf das Begleiter-Glück je Variante (OFFEN, Standard). Fehlt ein Eintrag: 1.
Companions.variantLuckMultiplier = {
	None = 1,
	Gold = 1.10,
	Diamond = 1.20,
	Shadow = 1.35,
	Neon = 1.50,
	Galaxy = 1.75,
	Rainbow = 2.00,
} :: { [string]: number }

--- Deckel für die Summe des Begleiter-Glücks (OFFEN, Designer-Entscheid 2: 10 oder 1'000).
--- Glück-Skala seit Welle 2: Luck.companionLuck Common 1 … Secret 500, erspieltes Glück bis 5'000.
--- Mit Deckel 10 reichten 2 seltene Begleiter (je 5) – die Gamepässe für 5/10/20 Slots brachten dann
--- kein Glück mehr. Fehler-Runde 07.12.2026: 10 -> 1'000 (Designer-Entscheid 2, Empfehlung aus
--- docs/balancing.md, Abschnitt 13.2 Befund 4 und 14).
Companions.maxLuckBonus = 1000

--- Anfragen pro Sekunde je Spieler für Ausrüsten/Ablegen (Net.rateLimit).
Companions.requestsPerSecond = 4

---------------------------------------------------------------------------
-- Darstellung (nur Client). Längen in Studs, Zeiten in Sekunden.
---------------------------------------------------------------------------
Companions.visual = {
	-- Grösse eines Begleiters: DinoBuilder.scaleFor(level, rarity) × sizeFactor, begrenzt.
	sizeFactor = 0.35,
	minScale = 0.2,
	maxScale = 1.0,
	maxLength = 9, -- längste Seite (Nase bis Schwanzspitze) höchstens so lang
	maxHeight = 8,

	-- Formation hinter dem Spieler (Spieler schaut nach -Z, hinten = +Z)
	columns = 3, -- Begleiter pro Reihe
	followDistance = 5, -- Abstand Spielermitte bis Vorderkante der ersten Reihe
	rowGap = 1.5,
	sideGap = 1.5,

	-- Bewegung (Schärfe = Rate der weichen Annäherung pro Sekunde, grösser = straffer)
	followSharpness = 6,
	headingSharpness = 5, -- Blickrichtung des Spielers wird so geglättet
	turnSharpness = 8,
	groundSharpness = 14,
	maxFollowSpeed = 48, -- Studs/s, schneller läuft ein Begleiter nie
	teleportDistance = 60, -- weiter weg: Begleiter springen neben den Spieler
	walkSpeedOn = 1.5, -- ab dieser Geschwindigkeit "Walk"
	walkSpeedOff = 0.6, -- unter dieser wieder "Idle"

	-- Boden per Raycast (von oben nach unten, ab Fusshöhe des Spielers)
	rayUp = 4,
	rayDepth = 40,
	rayMoveThreshold = 0.6, -- neuer Raycast erst nach so viel Bewegung
	rayRefreshSeconds = 1, -- sonst höchstens so lange ohne neuen Raycast
	rayMinInterval = 0.1, -- pro Begleiter
	rayBudgetPerFrame = 8, -- alle Begleiter zusammen

	-- Schweben (Studs über dem Boden) je Bauplan; ohne Eintrag läuft der Dino am Boden.
	hoverByPlan = { Pterosaur = 2.5, Avian = 2.0, MarineReptile = 0.8 } :: { [string]: number },

	-- Leistung. Desktop und Handy (TouchEnabled und keine Tastatur) haben eigene Grenzen.
	desktop = {
		maxVisibleTotal = 30, -- alle Begleiter aller Spieler zusammen
		maxOwnVisible = 20, -- eigene
		maxPerOtherPlayer = 4,
		buildsPerFrame = 1, -- neue Modelle pro Frame (verteilt den Aufbau)
		poolSize = 16, -- unsichtbar aufbewahrte Modelle zum Wiederverwenden
	},
	mobile = {
		maxVisibleTotal = 10,
		maxOwnVisible = 6,
		maxPerOtherPlayer = 2,
		buildsPerFrame = 1,
		poolSize = 10,
	},
	minOwnVisible = 3, -- so viele eigene Begleiter bleiben auch bei schlechter Leistung sichtbar

	-- Distanz-LOD (Abstand Kamera - Spieler)
	nearDistance = 60, -- bis hier: volle Aktualisierung
	farDistance = 140, -- weiter weg: Begleiter ausgeblendet (Modelle zurück in den Pool)
	midInterval = 1 / 15, -- zwischen nah und fern: nur so oft aktualisieren
	idleInterval = 1 / 20, -- stehende Begleiter: nur so oft aktualisieren
	visibilityInterval = 0.25, -- Auswahl, wer sichtbar ist (Budget, Distanz, Kampf)
	rainbowInterval = 0.25, -- Farbwechsel der Regenbogen-Variante (nur nah)

	-- Automatische Qualität: bei zu wenig FPS werden weniger Begleiter gezeigt.
	adaptive = {
		enabled = true,
		sampleSeconds = 2,
		lowFps = 30,
		highFps = 50,
		step = 0.15,
		recover = 0.05,
		minQuality = 0.35,
	},
}

--- Maximale Slot-Zahl. `ownedGamepassKeys` = Set der besessenen Gamepass-Keys.
function Companions.getMaxSlots(ownedGamepassKeys: { [string]: boolean }): number
	local slots = Companions.freeSlots
	for _, tier in Companions.tiers do
		if ownedGamepassKeys[tier.gamepassKey] and tier.slots > slots then
			slots = tier.slots
		end
	end
	return slots
end

--- Begleiter-Glück eines einzelnen Begleiters (Seltenheit und Variante aus Luck/Variant-Tabellen).
--- `companionLuck` = Luck.companionLuck. Gibt 0 für unbekannte Seltenheit.
function Companions.getLuckFor(companionLuck: { [string]: number }, rarityId: string?, variantId: string?): number
	local base = if rarityId then companionLuck[rarityId] or 0 else 0
	local mult = if variantId then Companions.variantLuckMultiplier[variantId] or 1 else 1
	return base * mult
end

return Companions
