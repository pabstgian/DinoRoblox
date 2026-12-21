--!strict
--[[
	Lab.luau – DNA-Labor (Agent 18): Einstellungen und Texte der Fusion.

	NICHT in Config/init.luau eingetragen (Konflikt mit anderen Agenten, siehe SCHNITTSTELLEN.md).
	Laden mit:  require(ReplicatedStorage.Shared.Config.Lab)

	Was NICHT hier steht, kommt aus anderen Modulen:
	- Fusionskosten:        Economy.fusionCostByRarity nach der Seltenheit des selteneren Elternteils
	                        (hier nur der Faktor `costMultiplier` als Event-Haken)
	- Hybride + Eltern:     Hybrids.luau (getHybridFor)
	- Werte der Hybriden:   Shared/Data/HybridStats.luau

	Alle Zahlen und Schalter sind OFFENE Standardwerte, hier zentral änderbar.
	Texte stehen auf Deutsch; {platzhalter} werden von Lab.format() ersetzt.
]]

local Economy = require(script.Parent.Economy)

local Lab = {}

---------------------------------------------------------------------------
-- Der neue Hybrid (OFFEN, siehe docs/systeme/Lab.md)
---------------------------------------------------------------------------

Lab.result = {
	--- "Fixed"         = immer `level` (Standard: Level 1, der Hybrid startet neu)
	--- "ParentAverage" = Durchschnitt der Eltern (abgerundet)
	--- "ParentMax"     = Level des höheren Elternteils
	--- Der Hybrid ist immer ein neuer Dino mit XP 0.
	levelMode = "Fixed",
	level = 1,
	--- Varianten gibt es laut Designvorgabe nur durch Ziehen. Der Hybrid hat deshalb keine.
	--- (Eine Vererbung der Variante wäre ein Eingriff in die Designregel, nur auf Wunsch des Designers.)
	variant = "None",
}

---------------------------------------------------------------------------
-- Kosten
---------------------------------------------------------------------------

--- Faktor auf die Fusionskosten (Haken für spätere Events, z. B. 0.5 = halber Preis).
Lab.costMultiplier = 0.7 -- 14.12.2026 (Wunsch des Nutzers): Fusion 30 % billiger (vorher 1)

--- Fusionskosten in Zweitwährung (ganze Zahl >= 0) für zwei Eltern-Seltenheiten.
--- fast-paced 07.12.2026: Preis nach der Seltenheit des SELTENEREN Elternteils (Economy.fusionCostByRarity),
--- vorher ein fester Preis von 250. Fehlt eine Seltenheit, zählt sie wie Common.
function Lab.getCost(rarityA: string?, rarityB: string?): number
	local multiplier = Lab.costMultiplier
	if type(multiplier) ~= "number" or multiplier ~= multiplier or multiplier < 0 then
		multiplier = 1
	end
	return math.max(0, math.floor(Economy.getFusionCost(rarityA, rarityB) * multiplier + 0.5))
end

--- Kosten je Hybrid-Seltenheit (für die Anzeige im Labor): { Common = 25, ... }.
function Lab.getCostTable(): { [string]: number }
	local result: { [string]: number } = {}
	for rarityId in Economy.fusionCostByRarity do
		result[rarityId] = Lab.getCost(rarityId, rarityId)
	end
	return result
end

---------------------------------------------------------------------------
-- Welche Eltern gesperrt sind
---------------------------------------------------------------------------

--- true = Dino kann nicht fusioniert werden, solange er im Kampf-Team / als Begleiter / im Park steht.
--- (Der Daten-Dienst würde ihn bei einer Fusion still aus Team, Begleitern und Park entfernen.
--- Standard: blockieren mit Text, damit nichts unbemerkt aus dem Team verschwindet.)
--- 19.12.2026 (Wunsch des Nutzers): nicht mehr gesperrt (vorher alle true). Der Dino wird bei der Fusion einfach aus
--- Team, Pets und Park genommen; die Bestätigung sagt es vorher (texts.leavesPlaces).
Lab.blockIfInTeam = false
Lab.blockIfCompanion = false
Lab.blockIfInPark = false

--- Vom Spieler geschützte Dinos (Favorit, `locked`) sind immer gesperrt. Dinos im Handel auch.

---------------------------------------------------------------------------
-- Warnungen in der Vorschau
---------------------------------------------------------------------------

Lab.warnings = {
	--- Elternteil mit mindestens diesem Level -> Warnung "Level geht verloren".
	levelFrom = 10,
	--- Elternteil mit dieser Seltenheit oder seltener -> Hinweis "seltener Dino wird verbraucht".
	rarityFrom = "Epic",
}

---------------------------------------------------------------------------
-- Schutz vor Spam und veralteten Anzeigen
---------------------------------------------------------------------------

--- Erlaubte Anfragen pro Sekunde und Spieler (Net.rateLimit: Burst = 2x).
Lab.rateLimits = {
	info = 2,
	preview = 4,
	fuse = 1,
}

--- true = Fuse braucht den `previewKey` aus der letzten Vorschau. Stimmt er nicht mehr
--- (Level, Variante o. Ä. der Eltern hat sich geändert), wird NICHT fusioniert.
Lab.requirePreviewKey = true

--- true = nach jeder Fusion Data.saveNow (ohne zu warten).
Lab.saveAfterFusion = true

---------------------------------------------------------------------------
-- Texte (Deutsch)
---------------------------------------------------------------------------

Lab.texts = {
	-- Fehler in der Anfrage
	invalidArgument = "Invalid selection.",
	sameDino = "Please choose two different dinos.",
	notOwned = "One of these dinos doesn't belong to you (anymore).",
	notLoaded = "Your save is not loaded yet.",
	rateLimited = "Not so fast! Please wait a moment.",
	busy = "The fusion is already running.",
	previewRequired = "Please check the fusion in the preview first.",
	previewStale = "The preview is out of date. Please check the fusion again.",
	unknownError = "The fusion didn't work. Please try again.",

	-- Kein Hybrid
	noHybrid = "This combination doesn't make a hybrid.",
	noHybridSameSpecies = "Two dinos of the same species don't make a hybrid.",
	noHybridParentIsHybrid = "Hybrids can't be fused again.",
	hybridUnavailable = "This hybrid is not available yet.",

	-- Sperren (Blocker)
	inBattle = "You can't fuse during a battle.",
	tradeBusy = "You can't fuse during a trade.",
	inTrade = "{name} is in a trade right now.",
		vaultLocked = "{name} is in the vault.",
	locked = "{name} is protected (favorite). Remove the protection first.",
	inTeam = "{name} is in your battle team. Remove it from the team first.",
	isCompanion = "{name} is one of your pets. Remove it from your pets first.",
	inPark = "{name} is in your dino park. Remove it from the park first.",
	insufficientFunds = "You need {missing} more {currency}. The fusion costs {cost} {currency}.",

	-- Stärke-Vergleich (fast-paced 07.12.2026): Kampfwert der Eltern (so wie sie jetzt sind) gegen den neuen
	-- Hybriden (Level {resultLevel}). {factor} = Hybrid geteilt durch den stärkeren Elternteil.
	strengthStronger = "The hybrid is ×{factor} as strong as {name}.",
	strengthWeaker = "Careful: at level {level}, {name} is stronger right now (hybrid ×{factor}). The hybrid catches up with levels.",
	strengthSameLevel = "At the same level the hybrid is ×{factor} as strong as {name}.",

	-- Warnungen
	-- 15.12.2026: Variante wird vererbt (Evaluate.variantChances)
	variantChance = "Variant of the hybrid: {chances}",
	variantLost = "{name} has the {variant} variant. It will be lost, the hybrid has no variant.",
	levelLost = "{name} is level {level}. The hybrid starts at level {resultLevel}.",
	leavesPlaces = "{name} will be removed from {places}.",
	placeTeam = "your team",
	placePark = "your dino park",
	fossilized = "{name} is fossilized. Its fossil trophy stays, the dino itself will be gone.",
	rareParent = "{name} ({rarity}) will be used up and gone afterwards.",

	-- Zusammenfassung
	consumes = "This uses up {a} and {b} plus {cost} {currency}.",
}

--- Texte für Fehlercodes des Daten-Dienstes (Data.exchange), falls sie trotz Vorprüfung auftreten.
Lab.errorTexts = {
	notOwned = Lab.texts.notOwned,
	inTrade = "One of the dinos is in a trade right now.",
		vaultLocked = "One of the dinos is in the vault.",
	locked = "One of the dinos is protected (favorite).",
	insufficientFunds = "You don't have enough fossils.",
	inventoryFull = "Your inventory is full.",
	notLoaded = Lab.texts.notLoaded,
} :: { [string]: string }

--- Ersetzt {name} usw. in einem Text. Unbekannte Platzhalter bleiben stehen.
function Lab.format(text: string, vars: { [string]: any }): string
	local result = string.gsub(text, "{(%w+)}", function(key: string): string?
		local value = vars[key]
		if value == nil then
			return nil
		end
		return tostring(value)
	end)
	return result
end

return Lab
