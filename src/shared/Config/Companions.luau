--!strict
--[[
	Companions.luau – Pets: Plätze, Münzen-Einkommen (Formel) und Darstellung.

	Welle A 08.12.2026 (Designer-Entscheid): Die ausgerüsteten Dinos heissen im Spiel "Pets" (vorher
	"Begleiter"; Code-Namen wie Companion/companions bleiben). Pets laufen dem Spieler in der Lobby nach und
	geben Münzen pro Sekunde. Sie kämpfen nicht mit. Welle E 08.12.2026: Pets geben wieder auch Glück (als
	Faktor). Das Profil der Art ändert nur das Glück.

	Plätze: 3 gratis. Die Gamepass-Stufen sind GESAMTE Platz-Zahlen (nicht zusätzlich): wer die Stufe 10
	hat, hat 10 Plätze. Die höchste besessene Stufe zählt. gamepassKey verweist auf Monetization.gamepasses.
	Dazu kommen Rebirth-Bonusplätze (rebirthBonusSlots: ab Rebirth 10 +1, also 4 ohne Gamepass), immer
	höchstens maxSlots (= DataConfig.MaxCompanionSlots).

	Münzen je Pet und Sekunde (Werte: Economy.coins.petIncome, Formel: Companions.getPetIncome):

	    Münzen/s = Ei-Münzwert / (secondsPerEgg × referenceTeamSize) × Seltenheits-Faktor × Level-Faktor × variantMultiplier[Variante] × (Hybrid ? hybridMultiplier : 1)
	    Level-Faktor = min(1 + perLevel × (Level - 1), maxLevelFactor)

	Gutschrift nur auf dem Server (CompanionService), nur bei aktiver Spielzeit (nicht AFK), alle
	petIncome.tickSeconds, mit Zeitstempel und Deckel. Doku: docs/systeme/Companions.md (Pets).

	Alle Werte unter `visual` betreffen nur die Darstellung beim Client (CompanionController).
]]

local Economy = require(script.Parent.Economy)
local Eggs = require(script.Parent.Eggs)
local Hybrids = require(script.Parent.Hybrids)

local Companions = {}

--- 10.12.2026 (Wunsch des Nutzers): Pets = Kampf-Team. Die Team-Dinos (Battle.teamSize = 3) laufen dem Spieler
--- nach und zählen als Pets (Münzen, Glück, Offline-Einkommen). Eigenes Ausrüsten gibt es nicht mehr, der Reiter
--- "Pets" im Team-Fenster ist weg. false = altes System (Pets frei wählbar).
Companions.petsFromTeam = true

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

--[[
	Das Profil ändert nur das Glück. Bei gleichem Ei und gleicher Seltenheit verdienen alle Rollen gleich viel.
	Das Feld coins bleibt für ältere Anzeigen bei 1.
	Das Glück aller ausgerüsteten Pets wird addiert, höchstens petLuck.maxPercent, und wirkt als FAKTOR
	× (1 + Prozent / 100) in Luck.compute (Deckel Luck.stacking.caps.pets).
	"Beste ausrüsten" (Remote Companion.EquipBest): Gesamtwert = Anteil an allen eigenen Pet-Münzen + Anteil am
	ganzen eigenen Pet-Glück (bestWeights), Glück über dem Deckel zählt nicht. Alle Werte OFFEN.
]]
export type PetProfile = { name: string, coins: number, luck: number }

Companions.petProfiles = {
	Hoard = { name = "Treasure Hunter", coins = 1, luck = 0.5 },
	Hunter = { name = "Hunter", coins = 1, luck = 0.8 },
	Balanced = { name = "All-Rounder", coins = 1, luck = 1 },
	Charm = { name = "Lucky Charm", coins = 1, luck = 1.4 },
} :: { [string]: PetProfile }

--- Rolle (DinoStats.role) -> Profil. Flinke Arten bringen mehr Glück.
Companions.petProfileByRole = {
	Tank = "Hoard",
	Damage = "Hunter",
	Balanced = "Balanced",
	Speed = "Charm",
} :: { [string]: string }

--- Einzelne Arten fest zuordnen (dinoId -> Profil-ID). Leer = nur Rolle bzw. Hash.
Companions.petProfileOverrides = {} :: { [string]: string }

--- Hybride und Arten ohne Rolle: Hash der ID wählt aus dieser Liste (stabil, gleich verteilt).
Companions.petProfileHashList = { "Hoard", "Hunter", "Balanced", "Charm" }

--- Glück je Pet in PROZENT (vor dem Profil). Formel wie bei den Münzen, aber sanfter:
---     Glück % = baseByRarity × min(1 + perLevel × (Level − 1), maxLevelFactor) × variantMultiplier × (Hybrid ? hybridMultiplier : 1)
--- 3 frühe Pets (Selten/Episch) ca. +6–12 %, 3 Legendäre ca. +25 %, 3 Mythische ca. +45 %; der Deckel +100 %
--- (= ×2, wie der Gamepass 2× Glück) braucht viele Pet-Plätze oder Secret/Varianten.
Companions.petLuck = {
	baseByRarity = {
		Common = 0.5,
		Uncommon = 1,
		Rare = 2,
		Epic = 4,
		Legendary = 8,
		Mythic = 15,
		Secret = 30,
		Godly = 60,
	} :: { [string]: number },
	perLevel = 0.01,
	maxLevelFactor = 3,
	variantMultiplier = {
		None = 1,
		Gold = 1.2,
		Diamond = 1.4,
		Rainbow = 1.6,
		Shadow = 2,
		Neon = 2.5,
		Galaxy = 3,
	} :: { [string]: number },
	hybridMultiplier = 1.5,
	--- Deckel für alle Pets zusammen (Prozent). Luck.stacking.caps.pets deckelt den Faktor zusätzlich.
	maxPercent = 100,
}

--- "Beste ausrüsten": Gewicht von Münzen und Glück im Gesamtwert (je als Anteil am eigenen Pet-Bestand).
--- Modus "coins" bzw. "luck" (Remote Companion.EquipBest) nimmt nur den einen Wert.
Companions.bestWeights = { coins = 0.5, luck = 0.5 }

--- Welle E 08.12.2026: Texte für das Pet-Fenster (Client). {luck} = "+12 %", {coins} = Münzen/s.
Companions.texts = {
	equipBestLabel = "Equip best",
	equipBestCoins = "Most Coins",
	equipBestLuck = "Most Luck",
	equipBestDone = "Best pets equipped!",
	equipBestNothing = "You have no dinos that can be pets.",
	equipBestSame = "Your best pets are already equipped.",
	luckLine = "Pet luck: {luck}",
	luckCapped = "(Max)",
	coinsLine = "{coins} coins/s",
	profileLine = "{name}: coins ×{coins}, luck ×{luck}",
}

--- VERALTET seit Welle A 08.12.2026: Pets geben kein Glück mehr. Die Felder bleiben nur, damit alte Leser
--- (tools/sim/luau_values.py) nicht brechen. Sie haben keine Wirkung (Deckel 0). Welle E: Pet-Glück steht in
--- Companions.petLuck (Faktor), nicht hier.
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
	-- 12.12.2026 (Wunsch des Nutzers: keine Begrenzung in der Lobby): ohne Deckel, vorher 1,0 / 9 / 8
	maxScale = math.huge,
	maxLength = math.huge, -- längste Seite (Nase bis Schwanzspitze)
	maxHeight = math.huge,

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
		pausedText = "Paused", -- Schild, wenn der Server wegen AFK nichts gutschreibt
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

-- Fossil- und Spezial-Eier kosten keine Münzen. Die Preis-Kurve aus Eggs in die andere Richtung
-- lesen, damit ihr Münzwert innerhalb des Zeitalters dieselbe Rangfolge wie ihr Kampfbonus hat.
local function eggValue(egg: Eggs.EggInfo): number
	if egg.currency == "Coins" then
		return egg.price
	end
	local bonus = Eggs.slotStatBonus[egg.age][egg.slot]
	return Eggs.prices[egg.age][1] * bonus ^ (1 / Eggs.statPriceExponent)
end

-- Dieselbe Art kann aus mehreren Eiern kommen. Nur bei alten Spielständen fehlt die Herkunft.
--- Rückgabe (Münzwert, Zeitalter des Eis) oder nil.
local function originValue(eggId: string?, dinoId: string?, isHybrid: boolean?): (number?, string?)
	-- 22.12.2026: mitwachsender Gratis-Dino: wie aus dem Spezial-Ei seines Zeitalters (gleich wie die Weihnachts-Dinos)
	local growAge = Eggs.growAge(eggId)
	local source = if growAge then Eggs.get(growAge .. "_7") elseif eggId then Eggs.get(eggId) else nil
	if source then return eggValue(source), source.age end
	if not dinoId then return nil end
	local hybrid = if isHybrid then Hybrids.get(dinoId) else nil
	-- 22.12.2026: Hybrid-Drachen aus dem Labor rechnen wie Dino-Hybride mit dem besseren Elternteil
	local parents: { string }? = if hybrid then hybrid.parents else (require :: any)(script.Parent:WaitForChild("Dragons")).parentDinos(dinoId)
	if parents then
		local best, bestAge = 0, nil
		for _, parent in parents do
			local id = Eggs.homeEggOf(parent)
			if id then
				local value = eggValue(Eggs.byId[id])
				if value > best then
					best, bestAge = value, Eggs.byId[id].age
				end
			end
		end
		return if best > 0 then best else nil, bestAge
	end
	local id = Eggs.homeEggOf(dinoId)
	if id then
		return eggValue(Eggs.byId[id]), Eggs.byId[id].age
	end
	return nil
end

--- Basis je Pet ohne Rundung. CompanionService überträgt Bruchteile auf die nächste Gutschrift.
function Companions.getPetIncome(
	rarityId: string?, variantId: string?, level: number?, isHybrid: boolean?, eggId: string?, dinoId: string?
): number
	local cfg = Companions.getPetIncomeConfig()
	if cfg == nil or rarityId == nil then
		return 0
	end
	local price, age = originValue(eggId, dinoId, isHybrid)
	local base = if price then price * finiteNumber(cfg.rarityFactor[rarityId], 0) / (cfg.secondsPerEgg * cfg.referenceTeamSize)
		else finiteNumber(cfg.baseByRarity[rarityId], 0) * finiteNumber(cfg.incomeMultiplier, 1)
	-- 15.12.2026: Faktor je Zeitalter (Economy.coins.petIncome.ageFactor, z. B. Jura 0.3)
	if age and type(cfg.ageFactor) == "table" then
		base *= math.max(finiteNumber(cfg.ageFactor[age], 1), 0)
	end
	if base <= 0 then
		return 0
	end
	-- 20.12.2026: Drachen-Pets verdienen so viel mehr, wie Drachen-Eier mehr kosten (Config/Dragons.coinFactor)
	local Dragons = (require :: any)(script.Parent:WaitForChild("Dragons"))
	-- (Scales). In der Dino-Welt nur so viel wie ihre Dino-Art: Server siehe CompanionService.valuesOf, Client hier.
	local RunService = game:GetService("RunService")
	if Dragons.dinoOf(dinoId) ~= nil
		and (RunService:IsServer() or Dragons.isActive(game:GetService("Players").LocalPlayer))
	then
		base *= Dragons.coinFactor
	end
	local lvl = math.max(math.floor(finiteNumber(level, 1)), 1)
	local levelFactor = 1 + math.max(finiteNumber(cfg.perLevel, 0), 0) * (lvl - 1)
	local maxLevelFactor = finiteNumber(cfg.maxLevelFactor, 0)
	if maxLevelFactor >= 1 then
		levelFactor = math.min(levelFactor, maxLevelFactor)
	end
	local variants = if type(cfg.variantMultiplier) == "table" then cfg.variantMultiplier else {}
	local variant = math.max(finiteNumber(if variantId then variants[variantId] else nil, 1), 0)
	local isHybridPet = isHybrid == true or Dragons.kindOf(dinoId) == "Hybrid"
	local hybrid = if isHybridPet then math.max(finiteNumber(cfg.hybridMultiplier, 1), 0) else 1
	local value = base * levelFactor * variant * hybrid
	return math.max(finiteNumber(value, 0), 0)
end

---------------------------------------------------------------------------
-- Welle E 08.12.2026: Profile (Münzen : Glück) und Pet-Glück
---------------------------------------------------------------------------

--- Stabiler Hash einer ID (gleich auf Server, Client und in tools/sim/progression.py).
local function hashId(id: string): number
	local h = 0
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h
end
Companions.hashId = hashId

--- Profil-ID einer Art. `role` = DinoStats[dinoId].role (nil bei Hybriden). Nie nil: "Balanced" als Ersatz.
function Companions.getPetProfileId(dinoId: string?, role: string?): string
	local profiles = Companions.petProfiles
	if type(dinoId) == "string" then
		local override = Companions.petProfileOverrides[dinoId]
		if type(override) == "string" and profiles[override] ~= nil then
			return override
		end
	end
	if type(role) == "string" then
		local byRole = Companions.petProfileByRole[role]
		if type(byRole) == "string" and profiles[byRole] ~= nil then
			return byRole
		end
	end
	local list = Companions.petProfileHashList
	if type(dinoId) == "string" and #list > 0 then
		local id = list[hashId(dinoId) % #list + 1]
		if profiles[id] ~= nil then
			return id
		end
	end
	return "Balanced"
end

--- Profil-Werte (coins, luck) einer Profil-ID; unbekannt = 1 / 1.
function Companions.getPetProfile(profileId: string?): PetProfile
	local profile = if type(profileId) == "string" then Companions.petProfiles[profileId] else nil
	if profile == nil then
		return { name = "All-Rounder", coins = 1, luck = 1 }
	end
	return profile
end

--- Glück in Prozent EINES Pets vor dem Profil (Formel bei Companions.petLuck). Unbekannt: 0.
function Companions.getPetLuckBase(rarityId: string?, variantId: string?, level: number?, isHybrid: boolean?): number
	local cfg = Companions.petLuck
	if rarityId == nil or type(cfg) ~= "table" or type(cfg.baseByRarity) ~= "table" then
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
	return math.max(finiteNumber(base * levelFactor * variant * hybrid, 0), 0)
end

--- Münzen/s und Glück % EINES Pets mit Profil. Der Server rechnet damit (CompanionService).
function Companions.getPetValues(
	rarityId: string?,
	variantId: string?,
	level: number?,
	isHybrid: boolean?,
	profileId: string?,
	eggId: string?,
	dinoId: string?
): (number, number)
	local profile = Companions.getPetProfile(profileId)
	local coins = Companions.getPetIncome(rarityId, variantId, level, isHybrid, eggId, dinoId)
	local luck = Companions.getPetLuckBase(rarityId, variantId, level, isHybrid == true or (require :: any)(script.Parent:WaitForChild("Dragons")).kindOf(dinoId) == "Hybrid") * math.max(finiteNumber(profile.luck, 1), 0)
	return math.max(finiteNumber(coins, 0), 0), math.max(finiteNumber(luck, 0), 0)
end

--- Glück aller Pets zusammen (Prozent), gedeckelt mit petLuck.maxPercent.
function Companions.capPetLuck(totalPercent: number): number
	local value = math.max(finiteNumber(totalPercent, 0), 0)
	local cap = finiteNumber(Companions.petLuck.maxPercent, 0)
	if cap > 0 then
		value = math.min(value, cap)
	end
	return value
end

--- Anzeige "+12 %" / "+1,5 %" für Pet-Glück.
function Companions.formatLuckPercent(percent: number): string
	local value = math.max(finiteNumber(percent, 0), 0)
	local rounded = math.floor(value * 10 + 0.5) / 10
	if rounded == math.floor(rounded) then
		return `+{math.floor(rounded)} %`
	end
	return "+" .. (string.gsub(string.format("%.1f", rounded), "%.", ",")) .. " %"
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

--- Anzeige "1,5" / "12" / "1'234" für Münzen pro Sekunde (auch für kleine Start-Eier).
function Companions.formatRate(perSecond: number): string
	local value = math.max(finiteNumber(perSecond, 0), 0)
	if value > 0 and value < 1 then
		return (string.gsub(string.format("%.2f", value), "%.", ","))
	end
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
