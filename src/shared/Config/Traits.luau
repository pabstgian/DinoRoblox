--!strict
--[[
	Traits.luau – Rebirth-Traits (Designer-Entscheid 08.12.2026, Welle D).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Traits = require(game:GetService("ReplicatedStorage").Shared.Config.Traits)

	Regeln:
	- Bei jedem Rebirth würfelt der SERVER ein Angebot aus `offerSize` (3) verschiedenen Traits. Erst wird die
	  Seltenheit gewürfelt (tierWeights, 60/25/12/3), dann ein Trait dieser Seltenheit (Gewicht `weight`).
	  Traits am Deckel und Traits mit offer = false kommen nicht ins Angebot.
	- Der Spieler wählt EINEN. Er bleibt für immer (überlebt jeden weiteren Rebirth, wie Lexikon und Fossilien).
	- Gleiche Traits stapeln ADDITIV: Wert = Stapel × value, höchstens `max` (Deckel pro Trait). Dazu Deckel pro
	  Wirkung über alle Traits (Traits.caps). Alle Deckel rechnet der Server (Traits.getBonuses).
	- Dino-Boni (Common A): ID "Species_<DinoId>", Wert aus Rolle (Archetyp) und Seltenheit der Art
	  (Traits.species). Overrides pro Art in Traits.species.overrides.

	Gespeichert in profile.rebirth: traits = { [TraitId] = Stapel }, pendingTraitOffer = { TraitId } (offenes
	Angebot, leer = keins), traitPicks = Anzahl gewählter Traits. Ablauf, Remotes: docs/systeme/Traits.md.
	Werte und Begründung: docs/balancing.md 21.

	Eine zentrale Stelle für alle Wirkungen: Traits.getBonuses(traits) -> Bonuses. Die Dienste lesen nur daraus
	(Kampf, Ziehen/Eier, Pets, Fossilien, Fusion, XP).
]]

local Rarities = require(script.Parent.Rarities)

local Traits = {}

--- false = keine Angebote mehr (gewählte Traits wirken weiter). Rebirth wartet dann nicht auf eine Wahl.
Traits.enabled = true

--- Feste Chancen 10.12.2026 (Entscheid des Nutzers): false = Traits mit effect "rarityChance" wirken nicht mehr auf die
--- Ei-Chancen (Packs.eggOdds) und werden nicht mehr angeboten (offer = false). Varianten-Traits wirken weiter.
Traits.rarityAffectsEggs = false

--- Karten pro Angebot.
Traits.offerSize = 3

--- Gewicht der Seltenheit pro Karte (Summe 100). Vorschlag 60/25/12/3, Begründung docs/balancing.md 21.2:
--- Pro Angebot (3 Karten) sieht man mit 39 % mindestens eine Episch- oder Legendär-Karte, mit 9 % eine Legendär-Karte.
--- Nach 4 Rebirths (ca. 1 Std.) hat man mit 86 % mindestens einmal Episch+ gesehen, mit 31 % einmal Legendär.
Traits.tierWeights = {
	Common = 60,
	Rare = 25,
	Epic = 12,
	Legendary = 3,
}
Traits.tierOrder = { "Common", "Rare", "Epic", "Legendary" }

export type TraitDef = {
	id: string,
	tier: string,
	--- Gewicht innerhalb der Seltenheit (Standard 1).
	weight: number,
	--- false = nie im Angebot (z. B. Wirkung fehlt noch im Spiel).
	offer: boolean,
	--- Wirkung, siehe Traits.effects.
	effect: string,
	--- Wert pro Stapel (Anteil 0.05 = 5 %, Sekunden bei Fenstern, Prozentpunkte bei Krit).
	value: number,
	--- Deckel des Gesamtwerts dieses Traits (alle Stapel).
	max: number,
	--- Bedingungen (nur Kampf): tag / notTag / hybrid / species; team = { tag, min }.
	filter: { [string]: any }?,
	team: { tag: string, min: number }?,
	--- Kampfwerte: welche Werte (hp, attack, defense, speed) der Trait erhöht.
	stats: { string }?,
	--- Ziehen: Seltenheit bzw. Variante.
	rarity: string?,
	variant: string?,
	name: string,
	--- Satz für die Karte. {value} = "+5 %" usw.
	text: string,
	icon: string,
}

--[[
	Wirkungen (effect). Alle Werte stapeln additiv.
	  stat           Kampfwerte (stats) +value (Anteil), nur Dinos, die filter/team erfüllen
	  damage         ausgehender Schaden +value (Anteil), filter/team
	  crit           Krit-Chance +value (Prozentpunkte als Anteil, 0.03 = +3 %), filter
	  charge         Spezialfähigkeit lädt +value schneller (Anteil), filter
	  koHeal         Wenn ein gegnerischer Dino K.O. geht, heilt dein Dino auf dem Feld value × max. HP
	  comboWindow    Kombo-Fenster (Gut-Fenster, ganze Breite) +value Sekunden
	  blockWindow    Block-Fenster +value Sekunden
	  rarityChance   Chance der Seltenheit `rarity` relativ × (1 + value) (nach dem Glück-Deckel)
	  variantChance  Chance der Variante `variant` relativ × (1 + value)
	  packDiscount   alle Eier value günstiger (Name bleibt, Eier statt Packs 09.12.2026)
	  petCoins       Pet-Einkommen (Münzen/s) × (1 + value)
	  fossilsPerWin  Fossilien aus Siegen × (1 + value)
	  fusionDiscount Fusion kostet value weniger Fossilien
	  xp             Dino-XP aus Kämpfen × (1 + value)
	  lexiconReward  Lexikon-Belohnungen × (1 + value) (es gibt noch keine: offer = false, docs/systeme/Traits.md)
]]

--- Deckel pro Wirkung über ALLE Traits zusammen (der Server klemmt). Begründung docs/balancing.md 21.3.
Traits.caps = {
	--- je Kampfwert (hp/attack/defense/speed) eines Dinos: höchstens +50 %
	statPct = 0.5,
	--- ausgehender Schaden eines Dinos: höchstens +50 %
	damagePct = 0.5,
	--- Krit-Chance: höchstens +12 Prozentpunkte (Grund 5 % -> 17 %)
	critChance = 0.12,
	--- Spezial-Ladung: höchstens +25 %
	chargePct = 0.25,
	--- Heilung nach gegnerischem K.O.: höchstens 15 % der max. HP
	koHealPct = 0.15,
	--- Kombo-Fenster: höchstens +0,4 s (Gut-Fenster Gewöhnlich ±0,30 s -> ±0,50 s)
	comboWindow = 0.4,
	--- Block-Fenster: höchstens +0,2 s (0,45 s -> 0,65 s, Vorwarnung 1 s)
	blockWindow = 0.2,
	--- je Seltenheit/Variante relativ: höchstens +40 %
	chancePct = 0.4,
	--- Ei-Rabatt (packDiscount): höchstens 15 % (Verkaufswert eines Eis bleibt deutlich unter dem Preis)
	packDiscount = 0.15,
	--- Pet-Einkommen: höchstens +25 %
	petCoins = 0.25,
	fossilsPerWin = 0.5,
	--- Fusion: höchstens 30 % billiger
	fusionDiscount = 0.3,
	xp = 0.5,
	lexiconReward = 0.5,
}

--- Zeile für Zeile die Liste des Designers (08.12.2026). Werte wie vom Designer, Deckel (max) Vorschlag.
Traits.list = {
	-- ===== Common =====
	-- A: Dino-Boni (eine Karte = eine zufällige Art, Wert aus Traits.species). Hier nur der Eintrag fürs Würfeln.
	{
		id = "Species",
		tier = "Common",
		weight = 2,
		offer = true,
		effect = "stat",
		value = 0,
		max = 0,
		name = "Dino-Bonus",
		text = "{value} {stat} for {dino}",
		icon = "dino",
	},
	-- B: Typ- und Zeitalter-Boni
	{
		id = "Carnivore",
		tier = "Common",
		weight = 1,
		offer = true,
		effect = "damage",
		value = 0.05,
		max = 0.25,
		filter = { tag = "Fleischfresser" },
		name = "Fleischfresser",
		text = "{value} damage for carnivores",
		icon = "damage",
	},
	{
		id = "Herbivore",
		tier = "Common",
		weight = 1,
		offer = true,
		effect = "stat",
		stats = { "defense" },
		value = 0.05,
		max = 0.25,
		filter = { notTag = "Fleischfresser" },
		name = "Pflanzenfresser",
		text = "{value} defense for herbivores",
		icon = "defense",
	},
	{
		-- 19.12.2026 (Wunsch des Nutzers): Tempo bringt im Kampf nichts, keine Tempo-Karten mehr. Nicht mehr im Angebot;
		-- wer den Trait schon hat (oder noch offen im Angebot), bekommt Angriff statt Tempo.
		id = "Flyer",
		tier = "Common",
		weight = 1,
		offer = false,
		effect = "stat",
		stats = { "attack" },
		value = 0.10,
		max = 0.30,
		filter = { tag = "Luft" },
		name = "Flyers",
		text = "{value} attack for flyers",
		icon = "damage",
	},
	{
		id = "Aquatic",
		tier = "Common",
		weight = 1,
		offer = true,
		effect = "stat",
		stats = { "hp" },
		value = 0.10,
		max = 0.30,
		filter = { tag = "Wasser" },
		name = "Water Dinos",
		text = "{value} HP for water dinos",
		icon = "hp",
	},
	{
		id = "TriasTeam",
		tier = "Common",
		weight = 1,
		offer = true,
		effect = "stat",
		stats = { "hp", "attack", "defense" },
		value = 0.05,
		max = 0.25,
		filter = { tag = "Trias" },
		team = { tag = "Trias", min = 2 },
		name = "Triassic Pack",
		text = "{value} HP, attack and defense for Triassic dinos (from 2 Triassic dinos in the team)",
		icon = "dino",
	},
	{
		id = "KreideTeam",
		tier = "Common",
		weight = 1,
		offer = true,
		effect = "damage",
		value = 0.05,
		max = 0.25,
		filter = { tag = "Kreide" },
		team = { tag = "Kreide", min = 2 },
		name = "Cretaceous Pack",
		text = "{value} damage for Cretaceous dinos (from 2 Cretaceous dinos in the team)",
		icon = "damage",
	},
	-- G: Lexikon-Belohnungen. Das Spiel hat noch KEINE Lexikon-Belohnungen (docs/systeme/Lexicon.md): darum nicht im
	-- Angebot, bis der Designer sie festlegt (docs/systeme/Traits.md, offener Punkt). Wirkung: bonuses.lexiconRewardPct.
	{
		id = "Lexicon",
		tier = "Common",
		weight = 1,
		offer = false,
		effect = "lexiconReward",
		value = 0.10,
		max = 0.50,
		name = "Collector",
		text = "{value} index rewards",
		icon = "lexicon",
	},

	-- ===== Rare (C: Hybride) =====
	{
		id = "HybridPower",
		tier = "Rare",
		weight = 1,
		offer = true,
		effect = "stat",
		stats = { "hp", "attack", "defense" },
		value = 0.05,
		max = 0.25,
		filter = { hybrid = true },
		name = "Hybrid Power",
		text = "{value} power for hybrids (HP, attack, defense)",
		icon = "hybrid",
	},
	{
		id = "HybridCrit",
		tier = "Rare",
		weight = 1,
		offer = true,
		effect = "crit",
		value = 0.03,
		max = 0.12,
		filter = { hybrid = true },
		name = "Hybrid Crit",
		text = "{value} crit chance for hybrids",
		icon = "perfect",
	},
	{
		id = "HybridCharge",
		tier = "Rare",
		weight = 1,
		offer = true,
		effect = "charge",
		value = 0.05,
		max = 0.25,
		filter = { hybrid = true },
		name = "Hybrid Charge",
		text = "Hybrids' special ability charges {value} faster",
		icon = "special",
	},

	-- ===== Epic =====
	{
		id = "LuckGold",
		tier = "Epic",
		weight = 1,
		offer = true,
		effect = "variantChance",
		variant = "Gold",
		value = 0.08,
		max = 0.40,
		name = "Gold Digger",
		text = "{value} chance of Gold (relative)",
		icon = "luck",
	},
	{
		id = "LuckShadow",
		tier = "Epic",
		weight = 1,
		offer = true,
		effect = "variantChance",
		variant = "Shadow",
		value = 0.05,
		max = 0.25,
		name = "Shadow Hunter",
		text = "{value} chance of Shadow (relative)",
		icon = "luck",
	},
	{
		id = "LuckLegendary",
		tier = "Epic",
		weight = 1,
		offer = false, -- Feste Chancen 10.12.2026: Seltenheit nicht mehr verschiebbar
		effect = "rarityChance",
		rarity = "Legendary",
		value = 0.03,
		max = 0.15,
		name = "Legend Sense",
		text = "{value} chance of Legendary (relative)",
		icon = "luck",
	},
	{
		id = "LuckMythic",
		tier = "Epic",
		weight = 1,
		offer = false, -- Feste Chancen 10.12.2026: Seltenheit nicht mehr verschiebbar
		effect = "rarityChance",
		rarity = "Mythic",
		value = 0.02,
		max = 0.10,
		name = "Myth Sense",
		text = "{value} chance of Mythic (relative)",
		icon = "luck",
	},
	{
		id = "LuckSecret",
		tier = "Epic",
		weight = 1,
		offer = false, -- Feste Chancen 10.12.2026: Seltenheit nicht mehr verschiebbar
		effect = "rarityChance",
		rarity = "Secret",
		value = 0.01,
		max = 0.05,
		name = "Secret Sense",
		text = "{value} chance of Secret (relative)",
		icon = "luck",
	},
	{
		id = "PackDiscount",
		tier = "Epic",
		weight = 1,
		offer = true,
		effect = "packDiscount",
		value = 0.05,
		max = 0.15,
		name = "Bargain",
		text = "All eggs {value} cheaper",
		icon = "pack",
	},
	{
		id = "PetCoins",
		tier = "Epic",
		weight = 1,
		offer = true,
		effect = "petCoins",
		value = 0.05,
		max = 0.25,
		name = "Busy Pets",
		text = "{value} coins from your pets",
		icon = "coins",
	},
	{
		id = "KoHeal",
		tier = "Epic",
		weight = 1,
		offer = true,
		effect = "koHeal",
		value = 0.05,
		max = 0.15,
		name = "Second Wind",
		text = "After knocking out an enemy, your dino heals {value} of its max HP",
		icon = "hp",
	},

	-- ===== Legendär =====
	{
		id = "ComboWindow",
		tier = "Legendary",
		weight = 1,
		offer = true,
		effect = "comboWindow",
		value = 0.2,
		max = 0.4,
		name = "Combo Master",
		text = "Combo window {value}",
		icon = "perfect",
	},
	{
		id = "FossilsPerWin",
		tier = "Legendary",
		weight = 1,
		offer = true,
		effect = "fossilsPerWin",
		value = 0.10,
		max = 0.50,
		name = "Fossil Hunter",
		text = "Fossils per win {value}",
		icon = "currency",
	},
	{
		id = "BlockWindow",
		tier = "Legendary",
		weight = 1,
		offer = true,
		effect = "blockWindow",
		value = 0.1,
		max = 0.2,
		name = "Block Master",
		text = "Block window {value}",
		icon = "shield",
	},
	{
		id = "FusionDiscount",
		tier = "Legendary",
		weight = 1,
		offer = true,
		effect = "fusionDiscount",
		value = 0.10,
		max = 0.30,
		name = "Lab Pro",
		text = "Hybrid fusion costs {value} fewer fossils",
		icon = "dna",
	},
	{
		id = "XpBoost",
		tier = "Legendary",
		weight = 1,
		offer = true,
		effect = "xp",
		value = 0.10,
		max = 0.50,
		name = "Trainer",
		text = "XP {value} for all dinos",
		icon = "xp",
	},
} :: { TraitDef }

--[[
	Dino-Boni (Common A, Designer: "Jeder Dino bekommt einen eigenen Bonus", Werte offen). Vorschlag:
	  Wert = byRarity[Seltenheit der Art] auf die Werte der Rolle (byRole), × share, auf ganze Prozent gerundet.
	  - Rolle = Archetyp aus Shared.Data (DinoStats.role): der Bonus verstärkt, wofür die Art da ist.
	  - Seltenere Arten bekommen weniger (sie sind schon stärker); so bleiben auch Gewöhnliche Lieblinge spielbar.
	  - Ausgewogene Arten verteilen ihn auf 3 Werte (share 0,4), damit der Kampfwert ähnlich steigt.
	Overrides pro Art: overrides = { Triceratops = { stats = { "defense" }, pct = 0.15 } }.
	Tabelle (Gewöhnlich … Secret): docs/balancing.md 21.1.
]]
Traits.species = {
	weight = 2, -- wie Traits.list "Species"
	--- Höchstens so viele Stapel pro Art (Deckel = 3 × Wert).
	maxStacks = 3,
	byRarity = {
		Common = 0.12,
		Uncommon = 0.11,
		Rare = 0.10,
		Epic = 0.09,
		Legendary = 0.08,
		Mythic = 0.07,
		Secret = 0.06,
	},
	byRole = {
		Tank = { stats = { "hp" }, share = 1 },
		Damage = { stats = { "attack" }, share = 1 },
		Speed = { stats = { "attack" }, share = 1 }, -- 19.12.2026: vorher "speed" (Wunsch des Nutzers)
		Balanced = { stats = { "hp", "attack", "defense" }, share = 0.4 },
	},
	overrides = {} :: { [string]: { stats: { string }, pct: number } },
	--- Angebot: Art aus dem Lexikon des Spielers (gefundene Arten), solange es mindestens so viele sind; sonst alle.
	lexiconMinSpecies = 5,
	idPrefix = "Species_",
}

--- Anzeige-Namen der Kampfwerte (Deutsch).
Traits.statNames = {
	hp = "HP",
	attack = "Attack",
	defense = "Verteidigung",
	speed = "Tempo",
}

--- Seltenheit der Traits (Anzeige). Farben: Theme.rarityColor(tier) im Client.
Traits.tierNames = {
	Common = "Common",
	Rare = "Rare",
	Epic = "Epic",
	Legendary = "Legendary",
}

--- Client-Anzeige. Menüs 10–19: Trait-Wahl 16 (über Menüs/Boost-Leiste, unter Welten-Effekt 17 und Rebirth-Effekt 18,
--- die nach wenigen Sekunden verschwinden).
Traits.ui = {
	displayOrder = 16,
	--- Nach Rebirth.Done so lange warten, bevor die Wahl erscheint (Rebirth-Effekt läuft noch).
	delayAfterRebirthSeconds = 3.2,
}

Traits.texts = {
	pickTitle = "Choose your trait",
	pickSubtitle = "It stays forever, even after every further rebirth.",
	pickButton = "Choose",
	laterButton = "Later",
	pendingHint = "You have a trait to choose. Only then can you do the next rebirth.",
	pendingButton = "Choose trait",
	ownedTitle = "Your Traits",
	ownedEmpty = "No traits yet. At your next rebirth you choose your first one.",
	stackText = "×{stacks}",
	cappedText = "(Max)",
	ownedNow = "You have: {value}",
	pickedToast = "New trait: {name} ({text})",
	gainLine = "Choose 1 of 3 traits (stays forever)",
	keepLine = "Your traits (rebirth bonuses)",
	--- Welle E 08.12.2026: Stufe einer Karte (Payload `level` = Stapel nach der Wahl bzw. jetzt).
	levelText = "Level {level}",
	levelUpText = "Level {from} -> {to}",
	--- Welle E 08.12.2026: Neu würfeln mit Robux (Produkt TraitReroll, Preis aus Monetization).
	rerollButton = "Reroll",
	rerollPrice = "{price} R$",
	rerollStoredHint = "Saved: {count}x reroll",
}

--- Welle E 08.12.2026: Neu würfeln. useStored = ein gespeichertes Guthaben (extra.Shop.traitRerolls)
--- zuerst verbrauchen, bevor der Robux-Kauf startet (Remote Traits.Reroll).
Traits.reroll = {
	enabled = true,
	productKey = "TraitReroll",
	useStored = true,
}

Traits.messages = {
	traitPending = "Choose your trait first (rebirth window).",
	noOffer = "There is no choice open right now.",
	invalidChoice = "This choice no longer exists. Please try again.",
	notLoaded = "Your save is not loaded yet.",
	tooFast = "Please wait a moment.",
	failed = "That didn't work. Try again.",
	--- Welle E 08.12.2026
	rerolled = "New selection!",
	rerollDisabled = "Rerolling is not available right now.",
}

---------------------------------------------------------------------------
-- Nachschlagen
---------------------------------------------------------------------------

local byId: { [string]: TraitDef } = {}
for _, def in Traits.list do
	byId[def.id] = def
end
Traits.byId = byId

--- Shared.Data (Rolle, Seltenheit, Tags) und Config/Dinos (Namen) erst beim ersten Gebrauch laden.
local dataModule: any = nil
local dinosModule: any = nil
local function gameData(): any
	if dataModule == nil then
		dataModule = false
		local shared = (script :: Instance).Parent and (script :: Instance).Parent.Parent
		local module = if shared then shared:FindFirstChild("Data") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, loaded = pcall(require, module :: ModuleScript)
			if ok and type(loaded) == "table" then
				dataModule = loaded
			end
		end
	end
	return if dataModule then dataModule else nil
end
local function dinosConfig(): any
	if dinosModule == nil then
		dinosModule = false
		local module = (script :: Instance).Parent and (script :: Instance).Parent:FindFirstChild("Dinos")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, loaded = pcall(require, module :: ModuleScript)
			if ok and type(loaded) == "table" then
				dinosModule = loaded
			end
		end
	end
	return if dinosModule then dinosModule else nil
end

local function finite(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end

local function roundPct(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

--- "Species_Triceratops" -> "Triceratops" (nil, wenn es kein Dino-Bonus ist).
function Traits.speciesOf(id: string): string?
	if type(id) ~= "string" then
		return nil
	end
	local prefix = Traits.species.idPrefix
	if string.sub(id, 1, #prefix) ~= prefix then
		return nil
	end
	local dinoId = string.sub(id, #prefix + 1)
	if dinoId == "" then
		return nil
	end
	return dinoId
end

function Traits.speciesId(dinoId: string): string
	return Traits.species.idPrefix .. dinoId
end

--- Dino-Bonus einer Art: (Werte, Anteil pro Stapel) oder nil (unbekannte Art, Hybrid).
function Traits.speciesBonus(dinoId: string): ({ string }?, number)
	local override = Traits.species.overrides[dinoId]
	if type(override) == "table" and type(override.stats) == "table" then
		return override.stats, math.max(finite(override.pct, 0), 0)
	end
	local data = gameData()
	local stat = if data and data.DinoStats then data.DinoStats[dinoId] else nil
	if type(stat) ~= "table" then
		return nil, 0
	end
	local role = Traits.species.byRole[stat.role] or Traits.species.byRole.Balanced
	local pct = finite(Traits.species.byRarity[stat.rarity], 0) * finite(role.share, 1)
	return role.stats, roundPct(pct)
end

--- Definition eines Traits (auch Dino-Boni "Species_<Id>", erzeugt). nil = unbekannt.
local speciesDefs: { [string]: TraitDef } = {}
function Traits.get(id: string): TraitDef?
	if type(id) ~= "string" then
		return nil
	end
	local def = byId[id]
	if def ~= nil then
		return if id == "Species" then nil else def
	end
	local cached = speciesDefs[id]
	if cached ~= nil then
		return cached
	end
	local dinoId = Traits.speciesOf(id)
	if dinoId == nil then
		return nil
	end
	local stats, pct = Traits.speciesBonus(dinoId)
	if stats == nil or pct <= 0 then
		return nil
	end
	local base = byId.Species
	local dinos = dinosConfig()
	local dinoDef = if dinos then dinos.get(dinoId) else nil
	local dinoName = if dinoDef then dinoDef.displayName else dinoId
	local statText: { string } = {}
	for _, key in stats do
		table.insert(statText, Traits.statNames[key] or key)
	end
	local joined = if #statText >= 3
		then table.concat(statText, ", ", 1, #statText - 1) .. " and " .. statText[#statText]
		else table.concat(statText, " and ")
	local def: TraitDef = {
		id = id,
		tier = base.tier,
		weight = base.weight,
		offer = base.offer,
		effect = "stat",
		value = pct,
		max = pct * Traits.species.maxStacks,
		filter = { species = dinoId },
		stats = stats,
		name = `{base.name}: {dinoName}`,
		-- Ersatz als Funktion: "%" im Namen oder in den Werten bricht string.gsub sonst ab (15.12.2026)
		text = (string.gsub(string.gsub(base.text, "{dino}", function(): string
			return dinoName
		end), "{stat}", function(): string
			return joined
		end)),
		icon = base.icon,
	}
	speciesDefs[id] = def
	return def
end

function Traits.isValidId(id: any): boolean
	return type(id) == "string" and Traits.get(id) ~= nil
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------

local function decimal(value: number, decimals: number): string
	local text = string.format("%." .. tostring(decimals) .. "f", value)
	if string.find(text, ".", 1, true) then
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	return (string.gsub(text, "%.", ","))
end

--- Wert für die Anzeige: "+5 %", "+0,2 s", "−5 %" (Rabatte), "+3 %" (Krit in Prozentpunkten).
function Traits.formatValue(def: TraitDef, total: number): string
	local effect = def.effect
	if effect == "comboWindow" or effect == "blockWindow" then
		return "+" .. decimal(total, 2) .. " s"
	end
	local pct = decimal(total * 100, 1) .. " %"
	if effect == "packDiscount" or effect == "fusionDiscount" then
		return pct
	end
	return "+" .. pct
end

--- Satz für eine Karte. total = Wert (Standard: ein Stapel).
function Traits.describe(id: string, total: number?): string
	local def = Traits.get(id)
	if def == nil then
		return id
	end
	local value = if total ~= nil then total else def.value
	-- 15.12.2026 (Rebirth-Bug): Ersatz als Funktion, sonst bricht das "%" in "+25 %" string.gsub ab
	-- ("invalid use of '%' in replacement string") und der Rebirth-Zustand mit Trait-Angebot fällt aus.
	local formatted = Traits.formatValue(def, value)
	return (string.gsub(def.text, "{value}", function(): string
		return formatted
	end))
end

function Traits.tierName(tier: string): string
	return Traits.tierNames[tier] or tier
end

--- Gesamtwert eines Traits bei `stacks` Stapeln (mit Deckel des Traits).
function Traits.valueFor(id: string, stacks: number): number
	local def = Traits.get(id)
	if def == nil then
		return 0
	end
	local n = math.max(math.floor(finite(stacks, 0)), 0)
	return math.min(n * def.value, def.max)
end

--- true, wenn weitere Stapel nichts mehr bringen.
function Traits.isCapped(id: string, stacks: number): boolean
	local def = Traits.get(id)
	if def == nil then
		return true
	end
	if def.value <= 0 then
		return true
	end
	return math.max(math.floor(finite(stacks, 0)), 0) * def.value >= def.max - 1e-9
end

--- Höchste sinnvolle Stapelzahl (ab da isCapped). 0 = unbekannter Trait.
function Traits.maxStacks(id: string): number
	local def = Traits.get(id)
	if def == nil or def.value <= 0 then
		return 0
	end
	return math.max(math.ceil(def.max / def.value - 1e-9), 1)
end

---------------------------------------------------------------------------
-- Zentrale Stelle: Boni aus den Traits eines Spielers
---------------------------------------------------------------------------

export type CombatEntry = {
	id: string,
	effect: string,
	value: number,
	stats: { string }?,
	filter: { [string]: any }?,
	team: { tag: string, min: number }?,
}

export type Bonuses = {
	--- Kampf: Einträge mit Bedingungen (pro Dino ausgewertet, Traits.fighterBonuses)
	combat: { CombatEntry },
	comboWindow: number,
	blockWindow: number,
	koHealPct: number,
	rarity: { [string]: number },
	variant: { [string]: number },
	packDiscount: number,
	petCoinsPct: number,
	fossilsPerWinPct: number,
	fusionDiscount: number,
	xpPct: number,
	lexiconRewardPct: number,
	--- Anzahl gültiger Traits (Stapel zusammen)
	count: number,
}

local function emptyBonuses(): Bonuses
	return {
		combat = {},
		comboWindow = 0,
		blockWindow = 0,
		koHealPct = 0,
		rarity = {},
		variant = {},
		packDiscount = 0,
		petCoinsPct = 0,
		fossilsPerWinPct = 0,
		fusionDiscount = 0,
		xpPct = 0,
		lexiconRewardPct = 0,
		count = 0,
	}
end

--[[
	Boni aus profile.rebirth.traits ({ [TraitId] = Stapel }). Unbekannte IDs und unsinnige Stapel zählen nicht.
	Alle Deckel (pro Trait `max`, pro Wirkung Traits.caps) sind hier eingerechnet. Wartet nie, ändert nichts.
]]
function Traits.getBonuses(traits: any): Bonuses
	local result = emptyBonuses()
	if type(traits) ~= "table" then
		return result
	end
	local caps = Traits.caps
	local ids: { string } = {}
	for id in traits do
		if type(id) == "string" then
			table.insert(ids, id)
		end
	end
	table.sort(ids) -- feste Reihenfolge (gleiches Ergebnis auf Client und Server)
	for _, id in ids do
		local stacks = traits[id]
		local def = Traits.get(id)
		if def ~= nil and type(stacks) == "number" and stacks >= 1 and stacks == stacks then
			local value = Traits.valueFor(id, stacks)
			result.count += math.floor(stacks)
			local effect = def.effect
			if value > 0 then
				if effect == "stat" or effect == "damage" or effect == "crit" or effect == "charge" then
					table.insert(result.combat, {
						id = id,
						effect = effect,
						value = value,
						stats = def.stats,
						filter = def.filter,
						team = def.team,
					})
				elseif effect == "koHeal" then
					result.koHealPct = math.min(result.koHealPct + value, caps.koHealPct)
				elseif effect == "comboWindow" then
					result.comboWindow = math.min(result.comboWindow + value, caps.comboWindow)
				elseif effect == "blockWindow" then
					result.blockWindow = math.min(result.blockWindow + value, caps.blockWindow)
				elseif effect == "rarityChance" and type(def.rarity) == "string" then
					result.rarity[def.rarity] = math.min((result.rarity[def.rarity] or 0) + value, caps.chancePct)
				elseif effect == "variantChance" and type(def.variant) == "string" then
					result.variant[def.variant] = math.min((result.variant[def.variant] or 0) + value, caps.chancePct)
				elseif effect == "packDiscount" then
					result.packDiscount = math.min(result.packDiscount + value, caps.packDiscount)
				elseif effect == "petCoins" then
					result.petCoinsPct = math.min(result.petCoinsPct + value, caps.petCoins)
				elseif effect == "fossilsPerWin" then
					result.fossilsPerWinPct = math.min(result.fossilsPerWinPct + value, caps.fossilsPerWin)
				elseif effect == "fusionDiscount" then
					result.fusionDiscount = math.min(result.fusionDiscount + value, caps.fusionDiscount)
				elseif effect == "xp" then
					result.xpPct = math.min(result.xpPct + value, caps.xp)
				elseif effect == "lexiconReward" then
					result.lexiconRewardPct = math.min(result.lexiconRewardPct + value, caps.lexiconReward)
				end
			end
		end
	end
	return result
end

--- Kurzform für ein Profil (profile.rebirth.traits).
function Traits.forProfile(profile: any): Bonuses
	local record = if type(profile) == "table" then profile.rebirth else nil
	return Traits.getBonuses(if type(record) == "table" then record.traits else nil)
end

export type FighterBonus = {
	hp: number,
	attack: number,
	defense: number,
	speed: number,
	damagePct: number,
	critChance: number,
	chargePct: number,
}

local function hasTag(tags: any, tag: string): boolean
	return type(tags) == "table" and table.find(tags, tag) ~= nil
end

local function matchesFilter(filter: { [string]: any }?, fighter: any): boolean
	if filter == nil then
		return true
	end
	if filter.hybrid == true and fighter.isHybrid ~= true then
		return false
	end
	if type(filter.species) == "string" and (fighter.isHybrid == true or fighter.dinoId ~= filter.species) then
		return false
	end
	if type(filter.tag) == "string" and not hasTag(fighter.tags, filter.tag) then
		return false
	end
	if type(filter.notTag) == "string" and hasTag(fighter.tags, filter.notTag) then
		return false
	end
	return true
end

--[[
	Kampf-Boni EINES Dinos. fighter = { dinoId, isHybrid, tags }, team = alle Dinos des Teams (gleiche Form,
	inklusive fighter). Rückgabe: Anteile (0.05 = +5 %), gedeckelt mit Traits.caps.
]]
function Traits.fighterBonuses(bonuses: Bonuses, fighter: any, team: { any }?): FighterBonus
	local out: FighterBonus = { hp = 0, attack = 0, defense = 0, speed = 0, damagePct = 0, critChance = 0, chargePct = 0 }
	if type(bonuses) ~= "table" or type(fighter) ~= "table" then
		return out
	end
	local caps = Traits.caps
	for _, entry in bonuses.combat do
		local ok = matchesFilter(entry.filter, fighter)
		if ok and entry.team ~= nil then
			local members = 0
			for _, mate in team or { fighter } do
				if type(mate) == "table" and hasTag(mate.tags, entry.team.tag) then
					members += 1
				end
			end
			ok = members >= entry.team.min
		end
		if ok then
			if entry.effect == "stat" and entry.stats then
				for _, key in entry.stats do
					local current = (out :: any)[key]
					if type(current) == "number" then
						local bag: any = out
						bag[key] = math.min(current + entry.value, caps.statPct)
					end
				end
			elseif entry.effect == "damage" then
				out.damagePct = math.min(out.damagePct + entry.value, caps.damagePct)
			elseif entry.effect == "crit" then
				out.critChance = math.min(out.critChance + entry.value, caps.critChance)
			elseif entry.effect == "charge" then
				out.chargePct = math.min(out.chargePct + entry.value, caps.chargePct)
			end
		end
	end
	return out
end

--- Kampf-Boni der ganzen Einheit (Spieler): Fenster in Sekunden, Heilung als Anteil.
function Traits.unitBonuses(bonuses: Bonuses): { comboWindow: number, blockWindow: number, koHealPct: number }
	if type(bonuses) ~= "table" then
		return { comboWindow = 0, blockWindow = 0, koHealPct = 0 }
	end
	return {
		comboWindow = bonuses.comboWindow,
		blockWindow = bonuses.blockWindow,
		koHealPct = bonuses.koHealPct,
	}
end

--[[
	Ziehen: Seltenheits-Chancen relativ anheben (nach Glück und Glück-Deckel, Luck.rarityProbabilities).
	probabilities = { [Seltenheit] = p } mit Common als Rest. Rückgabe: neue Tabelle, Common = Rest (nie < 0).
]]
function Traits.applyRarityChances(probabilities: { [string]: number }, bonuses: Bonuses?): { [string]: number }
	if bonuses == nil or next(bonuses.rarity) == nil then
		return probabilities
	end
	local result: { [string]: number } = {}
	local sum = 0
	for id, p in probabilities do
		if id ~= "Common" then
			local factor = 1 + math.max(finite(bonuses.rarity[id], 0), 0)
			result[id] = p * factor
			sum += result[id]
		end
	end
	if sum > 1 then
		for id, p in result do
			result[id] = p / sum
		end
		sum = 1
	end
	result.Common = math.max(1 - sum, 0)
	return result
end

--- Varianten-Faktoren für Variants.pick/getProbabilities ({ Gold = 1.08, ... }) oder nil.
function Traits.variantMultipliers(bonuses: Bonuses?): { [string]: number }?
	if bonuses == nil or next(bonuses.variant) == nil then
		return nil
	end
	local result: { [string]: number } = {}
	for id, value in bonuses.variant do
		result[id] = 1 + math.max(finite(value, 0), 0)
	end
	return result
end

--- Preis mit Rabatt (Eier, Fusion), auf ganze Zahl gerundet, nie unter 0.
function Traits.discounted(price: number, discount: number?): number
	local p = math.max(finite(price, 0), 0)
	local d = math.clamp(finite(discount, 0), 0, 0.9)
	if d <= 0 then
		return p
	end
	return math.max(math.floor(p * (1 - d) + 0.5), 0)
end

---------------------------------------------------------------------------
-- Angebot würfeln (NUR Server)
---------------------------------------------------------------------------

--- Arten für Dino-Boni: aus dem Lexikon (gefunden), sonst alle normalen Dinos. Ohne Arten am Deckel.
local function speciesPool(owned: { [string]: number }, lexicon: any, exclude: { [string]: boolean }): { string }
	local dinos = dinosConfig()
	if dinos == nil then
		return {}
	end
	local all: { string } = {}
	local found: { string } = {}
	local book = if type(lexicon) == "table" and type(lexicon.dinos) == "table" then lexicon.dinos else nil
	for _, dino in dinos.list do
		local id = Traits.speciesId(dino.id)
		if not exclude[id] and Traits.get(id) ~= nil and not Traits.isCapped(id, owned[id] or 0) then
			table.insert(all, dino.id)
			if book ~= nil and type(book[dino.id]) == "table" and next(book[dino.id]) ~= nil then
				table.insert(found, dino.id)
			end
		end
	end
	if #found >= Traits.species.lexiconMinSpecies then
		return found
	end
	return all
end

--[[
	Würfelt ein Angebot (Server). rand() liefert Zufallszahlen in [0, 1). owned = profile.rebirth.traits,
	lexicon = profile.lexicon (für Dino-Boni). Rückgabe: Liste verschiedener Trait-IDs (höchstens offerSize;
	leer, wenn alles am Deckel ist).
]]
function Traits.rollOffer(rand: () -> number, owned: any, lexicon: any): { string }
	local have: { [string]: number } = {}
	if type(owned) == "table" then
		for id, stacks in owned do
			if type(id) == "string" and type(stacks) == "number" then
				have[id] = stacks
			end
		end
	end
	local offer: { string } = {}
	local taken: { [string]: boolean } = {}
	for _ = 1, math.max(math.floor(Traits.offerSize), 1) do
		-- Kandidaten je Seltenheit
		local byTier: { [string]: { TraitDef } } = {}
		for _, def in Traits.list do
			if def.offer and (Traits.tierWeights[def.tier] or 0) > 0 and (def.weight or 0) > 0 then
				local available = false
				if def.id == "Species" then
					available = #speciesPool(have, lexicon, taken) > 0
				else
					available = not taken[def.id] and not Traits.isCapped(def.id, have[def.id] or 0)
				end
				if available then
					local list = byTier[def.tier]
					if list == nil then
						list = {}
						byTier[def.tier] = list
					end
					table.insert(list, def)
				end
			end
		end
		-- Seltenheit würfeln (nur Seltenheiten mit Kandidaten)
		local total = 0
		for _, tier in Traits.tierOrder do
			if byTier[tier] then
				total += Traits.tierWeights[tier]
			end
		end
		if total <= 0 then
			break
		end
		local roll = rand() * total
		local tierPick: string? = nil
		for _, tier in Traits.tierOrder do
			if byTier[tier] then
				roll -= Traits.tierWeights[tier]
				if roll < 0 then
					tierPick = tier
					break
				end
			end
		end
		local candidates = byTier[tierPick or ""]
		if candidates == nil then
			-- Rundung am Rand: letzte Seltenheit mit Kandidaten
			for index = #Traits.tierOrder, 1, -1 do
				if byTier[Traits.tierOrder[index]] then
					candidates = byTier[Traits.tierOrder[index]]
					break
				end
			end
		end
		if candidates == nil then
			break
		end
		-- Trait in der Seltenheit würfeln
		local weightSum = 0
		for _, def in candidates do
			weightSum += def.weight
		end
		local pick = rand() * weightSum
		local chosen = candidates[#candidates]
		for _, def in candidates do
			pick -= def.weight
			if pick < 0 then
				chosen = def
				break
			end
		end
		local id = chosen.id
		if id == "Species" then
			local pool = speciesPool(have, lexicon, taken)
			local index = math.clamp(math.floor(rand() * #pool) + 1, 1, #pool)
			id = Traits.speciesId(pool[index])
		end
		taken[id] = true
		table.insert(offer, id)
	end
	return offer
end

--- Farbe der Seltenheit (für Server-Texte nicht nötig; Client nimmt Theme.rarityColor).
function Traits.tierColor(tier: string): Color3?
	local def = Rarities.byId[tier]
	return if def then def.color else nil
end

return Traits
