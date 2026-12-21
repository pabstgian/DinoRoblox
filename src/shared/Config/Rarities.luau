--!strict
--[[
	Rarities.luau – die 8 Seltenheiten.

	Alle Werte hier sind Standardwerte und leicht änderbar. Die Reihenfolge der
	Liste ist die Reihenfolge von häufig (order = 1) nach selten (order = 8).

	Felder:
	- id                   Schlüssel (Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret)
	- displayName          Anzeigename auf Deutsch
	- order                1 = häufigste, 8 = seltenste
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
	- drawable             false = zieht nie (Eier statt Packs, 09.12.2026: Ungewöhnlich). Die ID bleibt gültig
	                       (alte Spielstände, Hybride, Lexikon, Anzeige), sie kommt nur in keiner Zieh-Chance vor.
	- specialOnly          true = zieht nur in Eiern mit allowSecret (Spezial-Ei, Config/Eggs.luau; 09.12.2026: Secret).
	                       Ohne diesen Schalter ist die Chance 0.

	Eier statt Packs (09.12.2026, Designer-Entscheid): In Eiern ziehen Gewöhnlich, Selten, Episch, Legendär,
	Mythisch; Secret nur im Spezial-Ei; Ungewöhnlich nie. Rarities.ids / Rarities.list enthalten auch Godly (nicht erhältlich).
	Selten hat jetzt die Grund-Chance 1 zu 5 (vorher 1 zu 20): Selten nimmt die alte Chance von Ungewöhnlich auf.
	Prüfen, ob eine Seltenheit ziehen darf: Rarities.isDrawable(id, allowSecret).
]]

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret" | "Godly"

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
	--- false = zieht nie (Ungewöhnlich seit 09.12.2026)
	drawable: boolean,
	--- true = zieht nur mit allowSecret (Spezial-Ei; Secret seit 09.12.2026)
	specialOnly: boolean,
}

local list: { RarityDef } = {
	{
		id = "Common",
		displayName = "Common",
		order = 1,
		oneIn = 2,
		color = Color3.fromRGB(170, 175, 185),
		rarityScore = 1,
		sizeLabel = nil,
		modelScale = 1.0, -- 12.12.2026: Seltenheit bestimmt die Grösse (Wunsch des Nutzers: seltene Dinos riesig ab dem Schlüpfen)
		specialChargeSeconds = 5,
		comboCircles = 3,
		comboCircleLifetime = 1.4,
		comboWindowScale = 1.0,
		serverAnnouncement = false,
		announceName = "COMMON",
		drawAnimation = "The card flips.",
		drawable = true,
		specialOnly = false,
	},
	{
		id = "Uncommon",
		displayName = "Uncommon",
		order = 2,
		oneIn = 5, -- fast-paced 07.12.2026: vorher 10
		color = Color3.fromRGB(80, 200, 100),
		rarityScore = 3,
		sizeLabel = nil,
		modelScale = 1.2, -- 12.12.2026 vorher 1.15
		specialChargeSeconds = 5,
		comboCircles = 3,
		comboCircleLifetime = 1.3,
		comboWindowScale = 0.95,
		serverAnnouncement = false,
		announceName = "UNCOMMON",
		drawAnimation = "Green glow.",
		drawable = false, -- Eier statt Packs 09.12.2026: zieht nie mehr
		specialOnly = false,
	},
	{
		id = "Rare",
		displayName = "Rare",
		order = 3,
		oneIn = 5, -- Eier 09.12.2026: vorher 20 (nimmt die Chance von Ungewöhnlich auf); fast-paced 07.12.2026: vorher 100
		color = Color3.fromRGB(60, 140, 255),
		rarityScore = 10,
		sizeLabel = "LARGE",
		modelScale = 1.4, -- 12.12.2026 vorher 1.35
		specialChargeSeconds = 5.5,
		comboCircles = 4,
		comboCircleLifetime = 1.2,
		comboWindowScale = 0.9,
		serverAnnouncement = false,
		announceName = "RARE",
		drawAnimation = "Blue beam with sound.",
		drawable = true,
		specialOnly = false,
	},
	{
		id = "Epic",
		displayName = "Epic",
		order = 4,
		oneIn = 50, -- fast-paced 07.12.2026: vorher 5'000
		color = Color3.fromRGB(165, 85, 235),
		rarityScore = 35,
		sizeLabel = "HUGE",
		modelScale = 2.0, -- 12.12.2026 vorher 1.6
		specialChargeSeconds = 6,
		comboCircles = 4,
		comboCircleLifetime = 1.1,
		comboWindowScale = 0.85,
		serverAnnouncement = false,
		announceName = "EPIC",
		drawAnimation = "The screen goes dark, purple lightning.",
		drawable = true,
		specialOnly = false,
	},
	{
		id = "Legendary",
		displayName = "Legendary",
		order = 5,
		oneIn = 5000, -- fast-paced 07.12.2026: vorher 300'000
		color = Color3.fromRGB(255, 196, 40),
		rarityScore = 120,
		sizeLabel = "GIGANTIC",
		modelScale = 2.8, -- 12.12.2026 vorher 2.0
		specialChargeSeconds = 6.5,
		comboCircles = 5,
		comboCircleLifetime = 1.0,
		comboWindowScale = 0.8,
		serverAnnouncement = true,
		announceName = "LEGENDARY",
		drawAnimation = "Golden beam, camera shake, slow motion, roar.",
		drawable = true,
		specialOnly = false,
	},
	{
		id = "Mythic",
		displayName = "Mythic",
		order = 6,
		oneIn = 3000000, -- fast-paced 07.12.2026: vorher 300 Mio.
		color = Color3.fromRGB(235, 55, 55),
		rarityScore = 500,
		sizeLabel = "TITANIC",
		modelScale = 3.8, -- 12.12.2026 vorher 2.6
		specialChargeSeconds = 7,
		comboCircles = 6,
		comboCircleLifetime = 0.9,
		comboWindowScale = 0.75,
		serverAnnouncement = true,
		announceName = "MYTHIC",
		drawAnimation = "The sky turns red, a meteor hits, the dino rises from the crater.",
		drawable = true,
		specialOnly = false,
	},
	{
		id = "Secret",
		displayName = "Secret",
		order = 7,
		oneIn = 150000000, -- fast-paced 07.12.2026: vorher 3 Mrd.
		color = Color3.fromRGB(255, 90, 210), -- Anzeige zusätzlich als Regenbogen-Verlauf
		rarityScore = 2500,
		sizeLabel = "COLOSSAL",
		modelScale = 4.8, -- 12.12.2026 vorher 3.3
		specialChargeSeconds = 8,
		comboCircles = 7,
		comboCircleLifetime = 0.8,
		comboWindowScale = 0.7,
		serverAnnouncement = true,
		announceName = "SECRET",
		drawAnimation = "The music stops, the whole server sees a rainbow beam.",
		drawable = true,
		specialOnly = true, -- nur im Spezial-Ei (Eggs allowSecret)
	},
	{
		id = "Godly",
		displayName = "Godly",
		order = 8,
		oneIn = math.huge,
		color = Color3.fromRGB(255, 226, 140),
		rarityScore = 12500,
		sizeLabel = "GODLY",
		modelScale = 5.35,
		specialChargeSeconds = 6,
		comboCircles = 7,
		comboCircleLifetime = 0.84,
		comboWindowScale = 0.74,
		serverAnnouncement = false,
		announceName = "GODLY",
		drawAnimation = "",
		drawable = false,
		specialOnly = false,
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
Rarities.announceTemplate = "{player} got a {rarity} {dino}!"

function Rarities.get(id: string): RarityDef?
	return byId[id]
end

function Rarities.isValidId(id: string): boolean
	return byId[id] ~= nil
end

--- true, wenn die Seltenheit gezogen werden darf (Eier statt Packs, 09.12.2026): drawable und, bei specialOnly
--- (Secret), nur mit allowSecret = true (Spezial-Ei). Unbekannte IDs: false.
function Rarities.isDrawable(id: string, allowSecret: boolean?): boolean
	local rarity = byId[id]
	if rarity == nil or rarity.drawable ~= true then
		return false
	end
	if rarity.specialOnly == true then
		return allowSecret == true
	end
	return true
end

--- Basis-Wahrscheinlichkeiten pro Zug OHNE Glück (Summe = 1).
--- Jede Seltenheit ausser Common hat genau die Chance 1/oneIn.
--- Common ist der Rest. So stimmt jede angezeigte "1 zu N"-Chance
--- (ausser Common) wirklich. Für Glück siehe Luck.rarityProbabilities().
--- Eier 09.12.2026: nur ziehbare Seltenheiten ohne Secret (Rarities.isDrawable(id, false)); Ungewöhnlich und Secret
--- fehlen in der Tabelle (Chance 0). Secret im Spezial-Ei: Luck.rarityProbabilities(luck, extra, true).
function Rarities.getBaseProbabilities(): { [string]: number }
	local result: { [string]: number } = {}
	local sum = 0
	for _, rarity in list do
		if rarity.id ~= "Common" and Rarities.isDrawable(rarity.id, false) then
			local p = 1 / rarity.oneIn
			result[rarity.id] = p
			sum += p
		end
	end
	result.Common = 1 - sum
	return result
end

return Rarities
