--!strict
--[[
	Rarities.luau – die 7 Seltenheiten.

	Alle Werte hier sind Standardwerte und leicht änderbar. Die Reihenfolge der
	Liste ist die Reihenfolge von häufig (order = 1) nach selten (order = 7).

	Felder:
	- id                   Schlüssel (Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret)
	- displayName          Anzeigename auf Deutsch
	- order                1 = häufigste, 7 = seltenste
	- oneIn                Basis-Chance "1 zu N" (fast-paced 07.12.2026: bis 150 Mio., vorher bis 3 Milliarden;
	                       Herleitung docs/balancing.md 15).
	                       Ausnahme Common: Common ist der Rest (Fallback), dort ist oneIn
	                       nur der Richtwert aus dem Prompt. Siehe Rarities.getBaseProbabilities().
	- color                Farbe für Rahmen, Texte, Strahlen
	- rarityScore          Raritätswert pro Karte (Summe = Bestenliste "seltenste Sammlung")
	- sizeLabel            Grössenschild über dem Kopf (nil = kein Schild)
	- modelScale           Modell-Skalierung (seltene Dinos sind übertrieben gross)
	- specialChargeSeconds Ladezeit der Spezialfähigkeit im Kampf (Standard ca. 5 s)
	- comboCircles         Anzahl der Kreise im Kombo-Muster (seltener = länger)
	- comboCircleLifetime  Sekunden, die ein Kreis sichtbar ist, bis er verfällt (kleiner = schwerer)
	- comboWindowScale     Faktor auf die Trefferfenster aus Battle.luau (kleiner = schwerer)
	- serverAnnouncement   true = Server-Ansage beim Ziehen
	- announceName         Wort in der Server-Ansage (Akkusativ, Grossbuchstaben)
	- drawAnimation        Kurzbeschreibung der Zieh-Animation (für Animations-Agenten)
]]

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type RarityDef = {
	id: RarityId,
	displayName: string,
	order: number,
	oneIn: number,
	color: Color3,
	rarityScore: number,
	sizeLabel: string?,
	modelScale: number,
	specialChargeSeconds: number,
	comboCircles: number,
	comboCircleLifetime: number,
	comboWindowScale: number,
	serverAnnouncement: boolean,
	announceName: string,
	drawAnimation: string,
}

local list: { RarityDef } = {
	{
		id = "Common",
		displayName = "Gewöhnlich",
		order = 1,
		oneIn = 2,
		color = Color3.fromRGB(170, 175, 185),
		rarityScore = 1,
		sizeLabel = nil,
		modelScale = 1.0,
		specialChargeSeconds = 5,
		comboCircles = 3,
		comboCircleLifetime = 1.4,
		comboWindowScale = 1.0,
		serverAnnouncement = false,
		announceName = "GEWÖHNLICHEN",
		drawAnimation = "Die Karte dreht sich.",
	},
	{
		id = "Uncommon",
		displayName = "Ungewöhnlich",
		order = 2,
		oneIn = 5, -- fast-paced 07.12.2026: vorher 10
		color = Color3.fromRGB(80, 200, 100),
		rarityScore = 3,
		sizeLabel = nil,
		modelScale = 1.15,
		specialChargeSeconds = 5,
		comboCircles = 3,
		comboCircleLifetime = 1.3,
		comboWindowScale = 0.95,
		serverAnnouncement = false,
		announceName = "UNGEWÖHNLICHEN",
		drawAnimation = "Grünes Leuchten.",
	},
	{
		id = "Rare",
		displayName = "Selten",
		order = 3,
		oneIn = 20, -- fast-paced 07.12.2026: vorher 100
		color = Color3.fromRGB(60, 140, 255),
		rarityScore = 10,
		sizeLabel = "GROSS",
		modelScale = 1.35,
		specialChargeSeconds = 5.5,
		comboCircles = 4,
		comboCircleLifetime = 1.2,
		comboWindowScale = 0.9,
		serverAnnouncement = false,
		announceName = "SELTENEN",
		drawAnimation = "Blauer Strahl mit Sound.",
	},
	{
		id = "Epic",
		displayName = "Episch",
		order = 4,
		oneIn = 50, -- fast-paced 07.12.2026: vorher 5'000
		color = Color3.fromRGB(165, 85, 235),
		rarityScore = 35,
		sizeLabel = "RIESIG",
		modelScale = 1.6,
		specialChargeSeconds = 6,
		comboCircles = 4,
		comboCircleLifetime = 1.1,
		comboWindowScale = 0.85,
		serverAnnouncement = false,
		announceName = "EPISCHEN",
		drawAnimation = "Der Bildschirm wird dunkel, lila Blitze.",
	},
	{
		id = "Legendary",
		displayName = "Legendär",
		order = 5,
		oneIn = 5000, -- fast-paced 07.12.2026: vorher 300'000
		color = Color3.fromRGB(255, 196, 40),
		rarityScore = 120,
		sizeLabel = "GIGANTISCH",
		modelScale = 2.0,
		specialChargeSeconds = 6.5,
		comboCircles = 5,
		comboCircleLifetime = 1.0,
		comboWindowScale = 0.8,
		serverAnnouncement = true,
		announceName = "LEGENDÄREN",
		drawAnimation = "Goldstrahl, Kamerawackeln, Zeitlupe, Brüllen.",
	},
	{
		id = "Mythic",
		displayName = "Mythisch",
		order = 6,
		oneIn = 3000000, -- fast-paced 07.12.2026: vorher 300 Mio.
		color = Color3.fromRGB(235, 55, 55),
		rarityScore = 500,
		sizeLabel = "TITANISCH",
		modelScale = 2.6,
		specialChargeSeconds = 7,
		comboCircles = 6,
		comboCircleLifetime = 0.9,
		comboWindowScale = 0.75,
		serverAnnouncement = true,
		announceName = "MYTHISCHEN",
		drawAnimation = "Der Himmel wird rot, ein Meteor schlägt ein, der Dino steigt aus dem Krater.",
	},
	{
		id = "Secret",
		displayName = "Secret",
		order = 7,
		oneIn = 150000000, -- fast-paced 07.12.2026: vorher 3 Mrd.
		color = Color3.fromRGB(255, 90, 210), -- Anzeige zusätzlich als Regenbogen-Verlauf
		rarityScore = 2500,
		sizeLabel = "KOLOSSAL",
		modelScale = 3.3,
		specialChargeSeconds = 8,
		comboCircles = 7,
		comboCircleLifetime = 0.8,
		comboWindowScale = 0.7,
		serverAnnouncement = true,
		announceName = "SECRET",
		drawAnimation = "Die Musik stoppt, der ganze Server sieht einen Regenbogenstrahl.",
	},
}

local byId: { [string]: RarityDef } = {}
local ids: { RarityId } = {}
for _, rarity in list do
	byId[rarity.id] = rarity
	table.insert(ids, rarity.id)
end

local Rarities = {}

Rarities.list = list
Rarities.byId = byId
--- Seltenheits-IDs von häufig nach selten.
Rarities.ids = ids

--- Vorlage für die Server-Ansage. {player}, {rarity}, {dino} werden ersetzt.
--- Beispiel: "Spieler X hat einen MYTHISCHEN Meteor-Rex gezogen!"
Rarities.announceTemplate = "{player} hat einen {rarity} {dino} gezogen!"

function Rarities.get(id: string): RarityDef?
	return byId[id]
end

function Rarities.isValidId(id: string): boolean
	return byId[id] ~= nil
end

--- Basis-Wahrscheinlichkeiten pro Zug OHNE Glück (Summe = 1).
--- Jede Seltenheit ausser Common hat genau die Chance 1/oneIn.
--- Common ist der Rest. So stimmt jede angezeigte "1 zu N"-Chance
--- (ausser Common) wirklich. Für Glück siehe Luck.rarityProbabilities().
function Rarities.getBaseProbabilities(): { [string]: number }
	local result: { [string]: number } = {}
	local sum = 0
	for _, rarity in list do
		if rarity.id ~= "Common" then
			local p = 1 / rarity.oneIn
			result[rarity.id] = p
			sum += p
		end
	end
	result.Common = 1 - sum
	return result
end

return Rarities
