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
Lab.blockIfInTeam = true
Lab.blockIfCompanion = true
Lab.blockIfInPark = true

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
	invalidArgument = "Ungültige Auswahl.",
	sameDino = "Bitte wähle zwei verschiedene Dinos.",
	notOwned = "Einer dieser Dinos gehört dir nicht (mehr).",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	rateLimited = "Nicht so schnell! Bitte warte einen Moment.",
	busy = "Die Fusion läuft schon.",
	previewRequired = "Bitte prüfe die Fusion zuerst in der Vorschau.",
	previewStale = "Die Vorschau ist veraltet. Bitte prüfe die Fusion erneut.",
	unknownError = "Die Fusion hat nicht geklappt. Bitte versuche es erneut.",

	-- Kein Hybrid
	noHybrid = "Diese Kombination ergibt keinen Hybriden.",
	noHybridSameSpecies = "Zwei Dinos derselben Art ergeben keinen Hybriden.",
	noHybridParentIsHybrid = "Hybride können nicht noch einmal fusioniert werden.",
	hybridUnavailable = "Dieser Hybrid ist noch nicht verfügbar.",

	-- Sperren (Blocker)
	inBattle = "Im Kampf kannst du nicht fusionieren.",
	tradeBusy = "Während eines Handels kannst du nicht fusionieren.",
	inTrade = "{name} steckt gerade in einem Handel.",
	locked = "{name} ist geschützt (Favorit). Hebe den Schutz zuerst auf.",
	inTeam = "{name} steht in deinem Kampf-Team. Nimm ihn zuerst aus dem Team.",
	isCompanion = "{name} ist eines deiner Pets. Nimm ihn zuerst aus den Pets.",
	inPark = "{name} steht in deinem Dino-Park. Nimm ihn zuerst aus dem Park.",
	insufficientFunds = "Dir fehlen {missing} {currency}. Die Fusion kostet {cost} {currency}.",

	-- Stärke-Vergleich (fast-paced 07.12.2026): Kampfwert der Eltern (so wie sie jetzt sind) gegen den neuen
	-- Hybriden (Level {resultLevel}). {factor} = Hybrid geteilt durch den stärkeren Elternteil.
	strengthStronger = "Der Hybrid ist ×{factor} so stark wie {name}.",
	strengthWeaker = "Achtung: {name} ist mit Level {level} jetzt stärker (Hybrid ×{factor}). Der Hybrid holt ihn mit Leveln ein.",
	strengthSameLevel = "Auf gleichem Level ist der Hybrid ×{factor} so stark wie {name}.",

	-- Warnungen
	variantLost = "{name} hat die Variante {variant}. Sie geht verloren, der Hybrid hat keine Variante.",
	levelLost = "{name} ist Level {level}. Der Hybrid startet auf Level {resultLevel}.",
	fossilized = "{name} ist fossilisiert. Seine Fossil-Trophäe bleibt, der Dino selbst ist danach weg.",
	rareParent = "{name} ({rarity}) wird verbraucht und ist danach weg.",

	-- Zusammenfassung
	consumes = "Verbraucht werden {a} und {b} sowie {cost} {currency}.",
}

--- Texte für Fehlercodes des Daten-Dienstes (Data.exchange), falls sie trotz Vorprüfung auftreten.
Lab.errorTexts = {
	notOwned = Lab.texts.notOwned,
	inTrade = "Einer der Dinos steckt gerade in einem Handel.",
	locked = "Einer der Dinos ist geschützt (Favorit).",
	insufficientFunds = "Du hast nicht genug Zweitwährung.",
	inventoryFull = "Dein Inventar ist voll.",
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
