--!strict
--[[
	Companions.luau – Pets: Plätze, Münzen-Einkommen (Formel) und Darstellung.

	Welle A 08.12.2026 (Designer-Entscheid): Die ausgerüsteten Dinos heissen im Spiel "Pets" (vorher
	"Begleiter"; Code-Namen wie Companion/companions bleiben). Pets laufen dem Spieler in der Lobby nach und
	geben NUR Münzen pro Sekunde, KEIN Glück mehr. Sie kämpfen nicht mit.

	Plätze: 3 gratis. Die Gamepass-Stufen sind GESAMTE Platz-Zahlen (nicht zusätzlich): wer die Stufe 10
	hat, hat 10 Plätze. Die höchste besessene Stufe zählt. gamepassKey verweist auf Monetization.gamepasses.
	Dazu kommen Rebirth-Bonusplätze (rebirthBonusSlots: ab Rebirth 10 +1, also 4 ohne Gamepass), immer
	höchstens maxSlots (= DataConfig.MaxCompanionSlots).

	Münzen je Pet und Sekunde (Werte: Economy.coins.petIncome, Formel: Companions.getPetIncome):

	    Münzen/s = baseByRarity[Seltenheit] × Level-Faktor × variantMultiplier[Variante] × (Hybrid ? hybridMultiplier : 1)
	    Level-Faktor = min(1 + perLevel × (Level - 1), maxLevelFactor)

	Gutschrift nur auf dem Server (CompanionService), nur bei aktiver Spielzeit (nicht AFK), alle
	petIncome.tickSeconds, mit Zeitstempel und Deckel. Doku: docs/systeme/Companions.md (Pets).

	Alle Werte unter `visual` betreffen nur die Darstellung beim Client (CompanionController).
]]

local Economy = require(script.Parent.Economy)

local Companions = {}

Companions.freeSlots = 3

export type SlotTier = { slots: number, gamepassKey: string }

Companions.tiers = {
	{ slots = 5, gamepassKey = "CompanionSlots5" },
	{ slots = 10, gamepassKey = "CompanionSlots10" },
	{ slots = 20, gamepassKey = "CompanionSlots20" },
} :: { SlotTier }

--- Höchste Platz-Zahl (gleich DataConfig.MaxCompanionSlots; Data lehnt mehr ab).
Companions.maxSlots = 20

--- Welle A 08.12.2026 (Designer-Entscheid): zusätzliche Pet-Plätze ab einer Rebirth-Zahl. Sie kommen ZU den
--- gratis Plätzen bzw. zur Gamepass-Stufe dazu (3 -> 4, Pass 5 -> 6, 10 -> 11), höchstens maxSlots (Pass 20
--- bleibt 20). Mehrere Einträge zählen zusammen. Plätze sinken nie (Rebirths gehen nicht verloren).
export type RebirthSlotBonus = { rebirths: number, slots: number }
Companions.rebirthBonusSlots = {
	{ rebirths = 10, slots = 1 },
} :: { RebirthSlotBonus }

--- VERALTET seit Welle A 08.12.2026: Pets geben kein Glück mehr. Die Felder bleiben nur, damit alte Leser
--- (tools/sim/luau_values.py) nicht brechen. Sie haben keine Wirkung (Deckel 0).
Companions.variantLuckMultiplier = {
	None = 1,
	Gold = 1,
	Diamond = 1,
	Shadow = 1,
	Neon = 1,
	Galaxy = 1,
	Rainbow = 1,
} :: { [string]: number }
Companions.maxLuckBonus = 0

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

	-- Welle A 08.12.2026: Münzen-Anzeige über den EIGENEN Pets (CompanionController/CoinFx.luau).
	-- STUDIO-TEST: Grössen und Höhen der Schilder bei kleinen und grossen Pets.
	income = {
		enabled = true,
		rateLabel = true, -- Schild "+X Münzen/s" über jedem eigenen Pet
		rateLabelOffset = 1.2, -- Studs über der Oberkante des Modells
		rateLabelMaxDistance = 60, -- weiter weg (Kamera) unsichtbar
		floating = true, -- schwebende "+N" bei jeder Gutschrift
		floatRise = 3.5, -- Studs nach oben
		floatSeconds = 1.4,
		maxFloatsPerCredit = 6, -- höchstens so viele schwebende Zahlen pro Gutschrift (Leistung)
		pausedText = "Pausiert", -- Schild, wenn der Server wegen AFK nichts gutschreibt
	},
}

local function finiteNumber(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end

--- Rebirth-Bonusplätze für `rebirths` Rebirths (Summe aller erreichten Einträge, mindestens 0).
function Companions.getRebirthBonusSlots(rebirths: number?): number
	local count = math.max(math.floor(finiteNumber(rebirths, 0)), 0)
	local bonus = 0
	for _, entry in Companions.rebirthBonusSlots do
		if count >= entry.rebirths then
			bonus += math.max(math.floor(finiteNumber(entry.slots, 0)), 0)
		end
	end
	return bonus
end

--- Nächste Rebirth-Zahl, die einen Bonusplatz bringt (für die Anzeige), oder nil.
function Companions.getNextRebirthBonus(rebirths: number?): RebirthSlotBonus?
	local count = math.max(math.floor(finiteNumber(rebirths, 0)), 0)
	local best: RebirthSlotBonus? = nil
	for _, entry in Companions.rebirthBonusSlots do
		if entry.rebirths > count and (best == nil or entry.rebirths < best.rebirths) then
			best = entry
		end
	end
	return best
end

--- Maximale Platz-Zahl. `ownedGamepassKeys` = Set der besessenen Gamepass-Keys, `rebirths` = Anzahl Rebirths
--- (nil = 0). Höchste Gamepass-Stufe (sonst gratis) + Rebirth-Bonus, höchstens maxSlots.
function Companions.getMaxSlots(ownedGamepassKeys: { [string]: boolean }, rebirths: number?): number
	local slots = Companions.freeSlots
	for _, tier in Companions.tiers do
		if ownedGamepassKeys[tier.gamepassKey] and tier.slots > slots then
			slots = tier.slots
		end
	end
	slots += Companions.getRebirthBonusSlots(rebirths)
	return math.min(slots, Companions.maxSlots)
end

--- Werte des Pet-Einkommens (Economy.coins.petIncome) oder nil, solange der Block fehlt.
function Companions.getPetIncomeConfig(): { [string]: any }?
	local coins = (Economy :: any).coins
	if type(coins) ~= "table" or type(coins.petIncome) ~= "table" then
		return nil
	end
	return coins.petIncome
end

--- Münzen pro Sekunde EINES Pets (Formel oben). Unbekannte Seltenheit oder fehlende Werte: 0.
--- Der Server rechnet damit (CompanionService); der Client nur zur Anzeige.
function Companions.getPetIncome(rarityId: string?, variantId: string?, level: number?, isHybrid: boolean?): number
	local cfg = Companions.getPetIncomeConfig()
	if cfg == nil or rarityId == nil or type(cfg.baseByRarity) ~= "table" then
		return 0
	end
	local base = math.max(finiteNumber(cfg.baseByRarity[rarityId], 0), 0)
	if base <= 0 then
		return 0
	end
	local lvl = math.max(math.floor(finiteNumber(level, 1)), 1)
	local levelFactor = 1 + math.max(finiteNumber(cfg.perLevel, 0), 0) * (lvl - 1)
	local maxLevelFactor = finiteNumber(cfg.maxLevelFactor, 0)
	if maxLevelFactor >= 1 then
		levelFactor = math.min(levelFactor, maxLevelFactor)
	end
	local variants = if type(cfg.variantMultiplier) == "table" then cfg.variantMultiplier else {}
	local variant = math.max(finiteNumber(if variantId then variants[variantId] else nil, 1), 0)
	local hybrid = if isHybrid == true then math.max(finiteNumber(cfg.hybridMultiplier, 1), 0) else 1
	local value = base * levelFactor * variant * hybrid
	return math.max(finiteNumber(value, 0), 0)
end

--- Summe für einen Spieler, gedeckelt mit petIncome.maxPerSecond (Schutz gegen Konfig-Fehler).
function Companions.capPetIncome(total: number): number
	local cfg = Companions.getPetIncomeConfig()
	local value = math.max(finiteNumber(total, 0), 0)
	local cap = if cfg ~= nil then finiteNumber(cfg.maxPerSecond, 0) else 0
	if cap > 0 then
		value = math.min(value, cap)
	end
	return value
end

--- Anzeige "1,5" / "12" / "1'234" für Münzen pro Sekunde (eine Nachkommastelle unter 10).
function Companions.formatRate(perSecond: number): string
	local value = math.max(finiteNumber(perSecond, 0), 0)
	if value < 10 then
		local rounded = math.floor(value * 10 + 0.5) / 10
		if rounded == math.floor(rounded) then
			return tostring(math.floor(rounded))
		end
		return (string.gsub(string.format("%.1f", rounded), "%.", ","))
	end
	local whole = tostring(math.floor(value + 0.5))
	local grouped = string.gsub(string.reverse(whole), "(%d%d%d)", "%1'")
	local out = string.reverse(grouped)
	if string.sub(out, 1, 1) == "'" then
		out = string.sub(out, 2)
	end
	return out
end

return Companions
