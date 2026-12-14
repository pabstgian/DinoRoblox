--!strict
--[[
	Monetization.luau – Gamepasses und Dev-Products (Robux).

	!!! WICHTIG: Alle `id`-Werte sind PLATZHALTER (0). !!!
	Die echten Gamepass-IDs bzw. Developer-Product-IDs müssen nach dem Anlegen
	im Roblox Creator Hub hier eingetragen werden. Solange id == 0 ist, gilt der
	Eintrag als "nicht eingerichtet" (Monetization.isConfigured) und der Server
	darf ihn nicht verkaufen / als besessen behandeln.
	Wo der Designer was einträgt: docs/systeme/Monetization.md, Abschnitt 8.

	Die Robux-Preise sind Platzhalter nach Roblox-üblichen Stufen (OFFEN, Shop-Ausbau 08.12.2026).
	Der tatsächliche Preis wird im Creator Hub festgelegt; priceRobux hier ist nur für die Anzeige
	im Spiel und muss danach angeglichen werden.

	Die Wirkung (Zahlen) steht in den jeweiligen Konfig-Modulen bzw. hier unten:
	  Luck2x / Luck3x   -> Luck.gamepassMultipliers (höchster zählt)
	  InventorySlots    -> Draw.inventory.gamepassExtraSlots
	  TripleOpen/AutoOpen/FastOpen -> Draw.luau, Packs.luau (Eier statt Packs 09.12.2026: 3 Eier pro Kauf,
	                       Auto-Kauf eines Eis, kürzerer Kauf-Abstand)
	  CompanionSlotsN   -> Companions.tiers (Pet-Plätze; Pets geben Münzen, Economy.coins.petIncome)
	  DoubleFossils / DoubleXp / PlaytimeDouble / RebirthDiscount -> Monetization.passEffects
	  Glückstränke      -> grant.potionId (Faktor: Luck.potionTiers), grant.seconds
	  Max-Glück         -> Luck.maxLuck, grant.seconds
	  Server-Glück      -> Monetization.serverLuck
	  Meteor-Nuke       -> Monetization.meteorNuke
	  Fossil-Pakete     -> currencyAmount
	  Rebirth-Skip      -> grant.kind = "rebirthSkip" (RebirthService)
	  Welle E 08.12.2026: Rebirth "Überspringen" -> grant.kind = "rebirthFill" (Config/Rebirth.luau fill),
	                      Spielzeit "Alle überspringen" -> "playtimeSkipAll" (Config/PlaytimeRewards.luau skipAll),
	                      Trait-Reroll -> "traitReroll" (Config/Traits.luau reroll). Nicht im Shop (eigene Fenster).
	  SeasonPassPremium -> SeasonPass.luau

	Shop-Ausbau 08.12.2026 (Designer-Entscheid 07.12.2026):
	  - Neue Gamepässe wirken NUR bei von Roblox bestätigtem Besitz (needsConfirmation = true,
	    MonetizationService.ownsPassConfirmed, docs/systeme/Sicherheit.md S1).
	  - Dev-Products werden nur in ProcessReceipt gutgeschrieben (Idempotenz über die PurchaseId).
	  - Server-Glück und Meteor-Nuke wirken für den ganzen Server. Auslösen kann sie NUR ProcessReceipt,
	    kein Remote. Die Nuke-Abklingzeit prüft der Server (MonetizationService/Boosts.luau).

	Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen vor dem Kauf
	sichtbar sein (Monetization.oddsEffects, Chancen-Anzeige über MonetizationService/Odds.luau).
	Der SERVER wickelt Käufe ab (MarketplaceService); der Client zeigt nur an.

	Die Simulation (tools/sim/luau_values.py) liest die Listen `gamepasses` und `products` direkt:
	dort nur Zahlen, Texte und Tabellen-Literale verwenden (keine Funktionsaufrufe).
]]

--- Shop-Reiter (Client, MenuController/Windows/Shop.luau): "passes" | "boosts" | "currency" | "server".
export type GamepassDef = {
	key: string,
	id: number, -- PLATZHALTER 0: echte Gamepass-ID eintragen
	displayName: string,
	description: string,
	priceRobux: number,
	tab: string?,
	order: number?,
	--- Shop-Ausbau 08.12.2026: Wirkung erst, wenn Roblox den Besitz bestätigt (ownsPassConfirmed).
	needsConfirmation: boolean?,
	--- Store 10.12.2026: Bild der Karte (Config/UiIcons-Name) und Kartenfarbe ("Common" | "Rare" | "Epic" |
	--- "Legendary" | "Mythic"; fehlt sie, gilt die Preis-Stufe, siehe Monetization.ui.tierByPrice)
	icon: string?,
	tier: string?,
}

--[[
	grant (Shop-Ausbau 08.12.2026) – was ProcessReceipt gutschreibt:
	  { kind = "potion", potionId, seconds }       Glückstrank-Stufe (Faktor: Luck.potionTiers)
	  { kind = "maxLuck", seconds }                Max-Glück (Luck.maxLuck)
	  { kind = "serverLuck", tier }                Server-Glück (Monetization.serverLuck.tiers[tier])
	  { kind = "meteorNuke" }                      Meteor-Nuke (Monetization.meteorNuke)
	  { kind = "rebirthSkip", count }              nächster Rebirth ohne Fossilien-Preis
	  { kind = "rebirthFill" }                     Welle E: Glück des Durchgangs sofort am Deckel (Rebirth "Überspringen")
	  { kind = "playtimeSkipAll" }                 Welle E: alle Spielzeit-Belohnungen der Sitzung sofort bereit
	  { kind = "traitReroll" }                     Welle E: offenes Trait-Angebot neu würfeln (sonst Guthaben)
	  fehlt grant: currencyAmount = Fossilien, "SeasonPassPremium" = Premium (wie bisher)
	Store 10.12.2026 (alles gegen Robux):
	  { kind = "coins", times }                    Münzen = times × Preis des Münzen-Eis 4 im höchsten offenen
	                                               Zeitalter (Monetization.coinsEggSlot): wächst mit dem Spiel mit
	  { kind = "eggs", pack, count }               count Eier öffnen: pack = "BigPack" (Fossil-Ei 6) oder "MegaPack"
	                                               (Spezial-Ei 7) des höchsten offenen Zeitalters (Eggs.legacyPackSlots).
	                                               Gutschrift als Ei-Guthaben (extra.Shop.eggCredits), geöffnet wird
	                                               gleich danach bzw. beim nächsten Beitritt (Platz im Inventar nötig)
	  { kind = "bundle", coins?, fossils?, potion? = { potionId, seconds }, maxLuck? = seconds,
	    eggs? = { pack, count } }                  Pack (Starter/Advanced/Premium): alles zusammen. coins wie "coins"
	                                               (times). oncePerPlayer = nur einmal pro Spieler (extra.Shop.bought)
]]
export type ProductDef = {
	key: string,
	id: number, -- PLATZHALTER 0: echte Developer-Product-ID eintragen
	displayName: string,
	description: string,
	priceRobux: number,
	currencyAmount: number?, -- nur bei Zweitwährungs-Paketen
	tab: string?,
	order: number?,
	grant: { [string]: any }?,
	--- Store 10.12.2026: Bild, Kartenfarbe (wie GamepassDef), nur einmal pro Spieler kaufbar
	icon: string?,
	tier: string?,
	oncePerPlayer: boolean?,
}

local gamepasses: { GamepassDef } = {
	{
		key = "Luck2x",
		id = 0,
		displayName = "2× Glück",
		description = "Verdoppelt dein Glück dauerhaft.",
		priceRobux = 499,
		tab = "passes",
		order = 10,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "Luck3x",
		id = 0,
		displayName = "3× Glück",
		description = "Verdreifacht dein Glück dauerhaft. Ersetzt 2× Glück (es zählt der höhere Pass).",
		priceRobux = 999,
		tab = "passes",
		order = 11,
		needsConfirmation = true,
	},
	{
		key = "InventorySlots",
		id = 0,
		displayName = "Mehr Inventarplätze",
		description = "Zusätzliche Plätze für deine Dino-Karten.",
		priceRobux = 199,
		tab = "passes",
		order = 40,
	},
	{
		key = "VipLounge",
		id = 0,
		displayName = "VIP",
		description = "Zugang zur VIP-Lounge in der Lobby.",
		priceRobux = 299,
		tab = "passes",
		order = 60,
	},
	{
		key = "TripleOpen",
		id = 0,
		displayName = "Triple Open",
		description = "Öffne 3 Eier auf einmal (3 × Preis).",
		priceRobux = 399,
		tab = "passes",
		order = 20,
	},
	{
		key = "AutoOpen",
		id = 0,
		displayName = "Auto Open",
		description = "Kauft dasselbe Ei automatisch immer wieder, bis Geld oder Platz fehlen.",
		priceRobux = 299,
		tab = "passes",
		order = 22,
	},
	{
		key = "FastOpen",
		id = 0,
		displayName = "Fast Open",
		description = "Kürzere Wartezeit zwischen zwei Ei-Käufen.",
		priceRobux = 249,
		tab = "passes",
		order = 21,
	},
	{
		key = "CompanionSlots5",
		id = 0,
		displayName = "5 Pet-Plätze",
		description = "Nimm 5 Pets gleichzeitig mit. Jedes Pet bringt dir Münzen pro Sekunde.",
		priceRobux = 99,
		tab = "passes",
		order = 50,
	},
	{
		key = "CompanionSlots10",
		id = 0,
		displayName = "10 Pet-Plätze",
		description = "Nimm 10 Pets gleichzeitig mit. Jedes Pet bringt dir Münzen pro Sekunde.",
		priceRobux = 249,
		tab = "passes",
		order = 51,
	},
	{
		key = "CompanionSlots20",
		id = 0,
		displayName = "20 Pet-Plätze",
		description = "Nimm 20 Pets gleichzeitig mit. Jedes Pet bringt dir Münzen pro Sekunde.",
		priceRobux = 499,
		tab = "passes",
		order = 52,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "DoubleFossils",
		id = 0,
		displayName = "Doppelte Fossilien",
		description = "Doppelte Fossilien aus Kämpfen. Verkaufen bringt Münzen und zählt nicht.",
		priceRobux = 349,
		tab = "passes",
		order = 30,
		needsConfirmation = true,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "DoubleXp",
		id = 0,
		displayName = "Doppelte XP",
		description = "Deine Dinos bekommen doppelte XP aus Kämpfen.",
		priceRobux = 299,
		tab = "passes",
		order = 31,
		needsConfirmation = true,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "PlaytimeDouble",
		id = 0,
		displayName = "Spielzeit-Belohnungen ×2",
		description = "Jede Spielzeit-Belohnung zählt doppelt: doppelt Dinos, Fossilien und Boost-Zeit.",
		priceRobux = 249,
		tab = "passes",
		order = 32,
		needsConfirmation = true,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "RebirthDiscount",
		id = 0,
		displayName = "Rebirth −50 %",
		description = "Jeder Rebirth kostet nur die Hälfte der Fossilien. Die Bedingungen bleiben.",
		priceRobux = 399,
		tab = "passes",
		order = 33,
		needsConfirmation = true,
	},
}

local products: { ProductDef } = {
	{
		key = "LuckPotion30",
		id = 0,
		displayName = "Glückstrank ×2 (30 Min.)",
		description = "Doppeltes Glück für 30 Minuten.",
		priceRobux = 49,
		tab = "boosts",
		order = 10,
		grant = { kind = "potion", potionId = "LuckPotion", seconds = 1800 },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion2x15",
		id = 0,
		displayName = "Glückstrank ×2 (15 Min.)",
		description = "Doppeltes Glück für 15 Minuten.",
		priceRobux = 25,
		tab = "boosts",
		order = 11,
		grant = { kind = "potion", potionId = "LuckPotion", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion5x15",
		id = 0,
		displayName = "Glückstrank ×5 (15 Min.)",
		description = "Fünffaches Glück für 15 Minuten.",
		priceRobux = 99,
		tab = "boosts",
		order = 12,
		grant = { kind = "potion", potionId = "LuckPotionX5", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion10x15",
		id = 0,
		displayName = "Glückstrank ×10 (15 Min.)",
		description = "Zehnfaches Glück für 15 Minuten.",
		priceRobux = 249,
		tab = "boosts",
		order = 13,
		grant = { kind = "potion", potionId = "LuckPotionX10", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026 (Designer: "unendlich Glück")
		key = "MaxLuck10",
		id = 0,
		displayName = "Max-Glück (10 Min.)",
		description = "10 Minuten lang ×2 Glück beim Öffnen von Eiern (stapelt mit Pass und Trank).",
		priceRobux = 399,
		tab = "boosts",
		order = 20,
		grant = { kind = "maxLuck", seconds = 600 },
	},
	{
		-- Shop-Ausbau 08.12.2026 (optional im Auftrag)
		key = "RebirthSkip",
		id = 0,
		displayName = "Rebirth ohne Fossilien",
		description = "Dein nächster Rebirth kostet keine Fossilien. Die Rebirth-Punkte brauchst du trotzdem.",
		priceRobux = 299,
		tab = "boosts",
		order = 40,
		grant = { kind = "rebirthSkip", count = 1 },
	},
	{
		-- Welle E 08.12.2026: Rebirth-Fenster, Knopf "Überspringen" (violett). Nicht im Shop (Reiter "rebirth").
		key = "RebirthFill",
		id = 0,
		displayName = "Rebirth überspringen",
		description = "Füllt deine Rebirth-Punkte sofort auf. Der Fossilien-Preis bleibt.",
		priceRobux = 99,
		tab = "rebirth",
		order = 10,
		grant = { kind = "rebirthFill" },
	},
	{
		-- Welle E 08.12.2026: Spielzeit-Fenster, Knopf "Alle überspringen". Nicht im Shop (Reiter "playtime").
		key = "PlaytimeSkipAll",
		id = 0,
		displayName = "Alle Spielzeit-Belohnungen",
		description = "Alle Spielzeit-Belohnungen dieser Sitzung sind sofort bereit, auch der Gamepass für die Sitzung.",
		priceRobux = 149,
		tab = "playtime",
		order = 10,
		grant = { kind = "playtimeSkipAll" },
	},
	{
		-- Welle E 08.12.2026: Trait-Wahl, Knopf "Neu würfeln" (Standard 40 Robux, Auftrag). Nicht im Shop.
		key = "TraitReroll",
		id = 0,
		displayName = "Traits neu würfeln",
		description = "Würfelt dein offenes Trait-Angebot neu (3 neue Karten).",
		priceRobux = 40,
		tab = "traits",
		order = 10,
		grant = { kind = "traitReroll" },
	},
	{
		key = "FossilsSmall",
		id = 0,
		displayName = "Fossilien-Päckchen",
		description = "1'500 Fossilien.",
		priceRobux = 49,
		currencyAmount = 1500,
		tab = "currency",
		order = 10,
	},
	{
		key = "FossilsMedium",
		id = 0,
		displayName = "Fossilien-Kiste",
		description = "8'000 Fossilien.",
		priceRobux = 249,
		currencyAmount = 8000,
		tab = "currency",
		order = 11,
	},
	{
		key = "FossilsLarge",
		id = 0,
		displayName = "Fossilien-Truhe",
		description = "20'000 Fossilien.",
		priceRobux = 499,
		currencyAmount = 20000,
		tab = "currency",
		order = 12,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "FossilsHuge",
		id = 0,
		displayName = "Fossilien-Berg",
		description = "45'000 Fossilien.",
		priceRobux = 999,
		currencyAmount = 45000,
		tab = "currency",
		order = 13,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "FossilsGiant",
		id = 0,
		displayName = "Fossilien-Vulkan",
		description = "100'000 Fossilien.",
		priceRobux = 1999,
		currencyAmount = 100000,
		tab = "currency",
		order = 14,
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server
		key = "ServerLuck2x",
		id = 0,
		displayName = "Server-Glück ×2",
		description = "ALLE Spieler im Server bekommen 15 Minuten lang doppeltes Glück.",
		priceRobux = 499,
		tab = "server",
		order = 10,
		grant = { kind = "serverLuck", tier = "x2" },
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server
		key = "ServerLuck5x",
		id = 0,
		displayName = "Server-Glück ×5",
		description = "ALLE Spieler im Server bekommen 15 Minuten lang fünffaches Glück.",
		priceRobux = 1999,
		tab = "server",
		order = 11,
		grant = { kind = "serverLuck", tier = "x5" },
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server, ohne dauerhaften Verlust für andere
		key = "MeteorNuke",
		id = 0,
		displayName = "Meteor-Nuke",
		description = "Ein Meteor schlägt in die Lobby ein. Alle Dinos im Server sind kurz versteinert (niemand verliert etwas). Du bekommst 10 Min. Max-Glück und eine Trophäe, alle anderen danach 5 Min. ×2 Glück.",
		priceRobux = 4999,
		tab = "server",
		order = 20,
		grant = { kind = "meteorNuke" },
	},
	---------------------------------------------------------------------------
	-- Store 10.12.2026 (Wunsch Spieler): Packs, Limited-Eier, Eier und Münzen gegen Robux
	---------------------------------------------------------------------------
	{
		key = "StarterPack",
		id = 0,
		displayName = "Starter Pack",
		description = "10× Münzen-Ei-Preis, 1'500 Fossilien, Glückstrank ×2 (30 Min.) und 1 Fossil-Ei. Nur einmal!",
		priceRobux = 99,
		tab = "bundles",
		order = 10,
		icon = "chestWood",
		tier = "Rare",
		oncePerPlayer = true,
		grant = { kind = "bundle", coins = 10, fossils = 1500, potion = { potionId = "LuckPotion", seconds = 1800 }, eggs = { pack = "BigPack", count = 1 } },
	},
	{
		key = "AdvancedPack",
		id = 0,
		displayName = "Advanced Pack",
		description = "40× Münzen-Ei-Preis, 8'000 Fossilien, Glückstrank ×5 (15 Min.) und 1 Limited-Ei.",
		priceRobux = 449,
		tab = "bundles",
		order = 20,
		icon = "chestSilver",
		tier = "Epic",
		grant = { kind = "bundle", coins = 40, fossils = 8000, potion = { potionId = "LuckPotionX5", seconds = 900 }, eggs = { pack = "MegaPack", count = 1 } },
	},
	{
		key = "PremiumPack",
		id = 0,
		displayName = "Premium Pack",
		description = "150× Münzen-Ei-Preis, 30'000 Fossilien, Glückstrank ×10 (15 Min.), 10 Min. Max-Glück und 3 Limited-Eier.",
		priceRobux = 1299,
		tab = "bundles",
		order = 30,
		icon = "chestCrystal",
		tier = "Legendary",
		grant = {
			kind = "bundle",
			coins = 150,
			fossils = 30000,
			potion = { potionId = "LuckPotionX10", seconds = 900 },
			maxLuck = 600,
			eggs = { pack = "MegaPack", count = 3 },
		},
	},
	{
		key = "LimitedEgg1",
		id = 0,
		displayName = "Limited-Ei",
		description = "1 Spezial-Ei deines höchsten Zeitalters: die krassesten Dinos, Secret möglich, mehr Varianten.",
		priceRobux = 149,
		tab = "limited",
		order = 10,
		icon = "eggGolden",
		tier = "Epic",
		grant = { kind = "eggs", pack = "MegaPack", count = 1 },
	},
	{
		key = "LimitedEgg3",
		id = 0,
		displayName = "3 Limited-Eier",
		description = "3 Spezial-Eier deines höchsten Zeitalters auf einmal.",
		priceRobux = 399,
		tab = "limited",
		order = 20,
		icon = "eggGolden",
		tier = "Legendary",
		grant = { kind = "eggs", pack = "MegaPack", count = 3 },
	},
	{
		key = "LimitedEgg10",
		id = 0,
		displayName = "10 Limited-Eier",
		description = "10 Spezial-Eier deines höchsten Zeitalters auf einmal.",
		priceRobux = 1199,
		tab = "limited",
		order = 30,
		icon = "limitedStar",
		tier = "Mythic",
		grant = { kind = "eggs", pack = "MegaPack", count = 10 },
	},
	{
		key = "FossilEgg1",
		id = 0,
		displayName = "Fossil-Ei",
		description = "1 Fossil-Ei (Platz 6) deines höchsten Zeitalters.",
		priceRobux = 39,
		tab = "eggs",
		order = 10,
		icon = "eggBasic",
		tier = "Common",
		grant = { kind = "eggs", pack = "BigPack", count = 1 },
	},
	{
		key = "FossilEgg3",
		id = 0,
		displayName = "3 Fossil-Eier",
		description = "3 Fossil-Eier (Platz 6) deines höchsten Zeitalters.",
		priceRobux = 99,
		tab = "eggs",
		order = 20,
		icon = "eggRare",
		tier = "Rare",
		grant = { kind = "eggs", pack = "BigPack", count = 3 },
	},
	{
		key = "FossilEgg10",
		id = 0,
		displayName = "10 Fossil-Eier",
		description = "10 Fossil-Eier (Platz 6) deines höchsten Zeitalters.",
		priceRobux = 299,
		tab = "eggs",
		order = 30,
		icon = "eggHatch",
		tier = "Epic",
		grant = { kind = "eggs", pack = "BigPack", count = 10 },
	},
	{
		key = "CoinsSmall",
		id = 0,
		displayName = "Münz-Häufchen",
		description = "3× der Preis des teuersten Münzen-Eis deines Zeitalters.",
		priceRobux = 49,
		tab = "coins",
		order = 10,
		icon = "coins",
		tier = "Common",
		grant = { kind = "coins", times = 3 },
	},
	{
		key = "CoinsMedium",
		id = 0,
		displayName = "Münz-Stapel",
		description = "10× der Preis des teuersten Münzen-Eis deines Zeitalters.",
		priceRobux = 149,
		tab = "coins",
		order = 20,
		icon = "coinStack",
		tier = "Rare",
		grant = { kind = "coins", times = 10 },
	},
	{
		key = "CoinsLarge",
		id = 0,
		displayName = "Geldsack",
		description = "30× der Preis des teuersten Münzen-Eis deines Zeitalters.",
		priceRobux = 399,
		tab = "coins",
		order = 30,
		icon = "moneyBag",
		tier = "Epic",
		grant = { kind = "coins", times = 30 },
	},
	{
		key = "CoinsHuge",
		id = 0,
		displayName = "Schatztruhe",
		description = "90× der Preis des teuersten Münzen-Eis deines Zeitalters.",
		priceRobux = 999,
		tab = "coins",
		order = 40,
		icon = "chestGold",
		tier = "Legendary",
		grant = { kind = "coins", times = 90 },
	},
	{
		-- Premium-Spur des Saison-Passes. Pro Saison einmal kaufbar.
		key = "SeasonPassPremium",
		id = 0,
		displayName = "Saison-Pass Premium",
		description = "Schaltet die Premium-Spur dieser Saison frei.",
		priceRobux = 499,
		-- nicht im Shop (nur Reiter aus ui.tabs werden gezeigt): gekauft wird im Saison-Pass-Fenster
		tab = "seasonPass",
		order = 90,
	},
}

local gamepassByKey: { [string]: GamepassDef } = {}
local gamepassById: { [number]: GamepassDef } = {}
for _, pass in gamepasses do
	gamepassByKey[pass.key] = pass
	if pass.id ~= 0 then
		gamepassById[pass.id] = pass
	end
end

local productByKey: { [string]: ProductDef } = {}
local productById: { [number]: ProductDef } = {}
for _, product in products do
	productByKey[product.key] = product
	if product.id ~= 0 then
		productById[product.id] = product
	end
end

local Monetization = {}

---------------------------------------------------------------------------
-- Einstellungen für MonetizationService / SeasonPassService (Agent 20)
---------------------------------------------------------------------------

--- ID des Glückstranks im Spielstand (Data.addPotionTime / Data.isPotionActive).
--- Das Ziehen (DrawService) muss dieselbe ID abfragen. Wirkzeit und Faktor: Luck.potion.
Monetization.luckPotionId = "LuckPotion"

--- Saison-Pass Premium wird als Dev-Product verkauft (Eintrag "SeasonPassPremium" in products,
--- pro Saison neu kaufbar). Steht der Schlüssel stattdessen in gamepasses, gilt Premium
--- einmal gekauft für alle Saisons.
--- Kauft jemand Premium, obwohl er es in dieser Saison schon hat (zwei offene Kauf-Fenster),
--- bekommt er stattdessen so viele Fossilien gutgeschrieben (Robux sind schon bezahlt).
Monetization.duplicatePremiumCompensation = 20000

--- Gamepass-Besitz bei Roblox abfragen (UserOwnsGamePassAsync).
Monetization.ownershipCheck = {
	attempts = 4, -- Versuche pro Abfrage
	retryDelaySeconds = 1, -- Wartezeit vor dem 2. Versuch, danach verdoppelt
	recheckSeconds = 60, -- gescheiterte Abfragen später erneut versuchen
	maxRechecks = 5,
	--- Fehler-Runde 07.12.2026 (Sicherheit S1): Nach einem Gamepass-Kauf im Spiel fragt der Server Roblox
	--- nach so vielen Sekunden (nacheinander) erneut, bevor Inventar-/Pet-Plätze gutgeschrieben werden.
	purchaseVerifyDelays = { 3, 15, 60, 180 },
}

--- Chancen-Anzeige (Roblox-Regel): Vor dem Kauf-Fenster eines Angebots, das Zufall beeinflusst,
--- müssen dem Spieler die Chancen geschickt worden sein. So lange gilt eine Anzeige (Sekunden).
Monetization.oddsConfirmWindowSeconds = 600

--- Welche Angebote Zufall beeinflussen und welche Chancen vor dem Kauf gezeigt werden:
---   luckGamepass   Chancen jetzt und mit dem Glück-Pass (Faktor Luck.gamepassMultipliers)
---   luckPotion     Chancen jetzt und mit der Trank-Stufe des Produkts
---   maxLuck        Chancen jetzt und mit Max-Glück (Deckel + ×2)
---   serverLuck     Chancen jetzt und mit Server-Glück (gilt für alle im Server)
---   meteorNuke     Chancen jetzt und mit Max-Glück (Käufer), Hinweis auf ×2 für alle anderen
---   moreDraws      gleiche Chancen, nur mehr, schnellere bzw. automatische Ei-Käufe
---   companions     gleiche Chancen; Pets (Pet-Plätze) geben seit Welle A 08.12.2026 nur Münzen, kein Glück
---   packs          Chancen der Eier gegen Fossilien (Zweitwährung kauft Eier mit Zufallsinhalt)
---   playtime       Spielzeit-Belohnungen ×2: Zufalls-Dinos fester Seltenheit (Arten gleich verteilt)
---   seasonPass     Ei-Chancen und Chancen mit Glückstrank (Premium-Belohnungen)
Monetization.oddsEffects = {
	Luck2x = "luckGamepass",
	Luck3x = "luckGamepass",
	LuckPotion30 = "luckPotion",
	LuckPotion2x15 = "luckPotion",
	LuckPotion5x15 = "luckPotion",
	LuckPotion10x15 = "luckPotion",
	MaxLuck10 = "maxLuck",
	ServerLuck2x = "serverLuck",
	ServerLuck5x = "serverLuck",
	MeteorNuke = "meteorNuke",
	TripleOpen = "moreDraws",
	AutoOpen = "moreDraws",
	FastOpen = "moreDraws",
	CompanionSlots5 = "companions",
	CompanionSlots10 = "companions",
	CompanionSlots20 = "companions",
	FossilsSmall = "packs",
	FossilsMedium = "packs",
	FossilsLarge = "packs",
	FossilsHuge = "packs",
	FossilsGiant = "packs",
	DoubleFossils = "packs",
	PlaytimeDouble = "playtime",
	SeasonPassPremium = "seasonPass",
	-- Welle E 08.12.2026: neues Trait-Angebot ist Zufall (Chancen je Seltenheit der Karte)
	TraitReroll = "traitReroll",
	-- Welle E 08.12.2026: Spielzeit-Belohnungen enthalten den zufälligen Sitzungs-Pass
	PlaytimeSkipAll = "playtimeSkip",
	-- Welle E 08.12.2026: Glück bis zum Deckel ändert die Chancen (vorher/nachher zeigen)
	RebirthFill = "rebirthFill",
	-- Store 10.12.2026: Robux-Eier und Packs mit Eiern (Chancen pro Ei vor dem Kauf)
	StarterPack = "robuxEggs",
	AdvancedPack = "robuxEggs",
	PremiumPack = "robuxEggs",
	LimitedEgg1 = "robuxEggs",
	LimitedEgg3 = "robuxEggs",
	LimitedEgg10 = "robuxEggs",
	FossilEgg1 = "robuxEggs",
	FossilEgg3 = "robuxEggs",
	FossilEgg10 = "robuxEggs",
} :: { [string]: string }

--- Store 10.12.2026: Münzen-Angebote (grant.kind "coins", Packs mit coins) = times × Preis dieses Münzen-Eis (Platz)
--- im höchsten offenen Zeitalter des Spielers (Eggs.prices). Trias 5'000, Jura 80'000, Kreide 1 Mio., Eiszeit 10 Mio.
Monetization.coinsEggSlot = 4

--- Store 10.12.2026: Robux-Eier (grant.kind "eggs" und Packs) werden als Guthaben gemerkt und dann geöffnet.
---   maxPerOpen   so viele Eier pro Öffnen-Schritt (Packs.maxEggsPerOpen ist die obere Grenze)
---   retrySeconds nächster Versuch, wenn das Öffnen nicht ging (z. B. Inventar voll)
---   maxRetries   so oft pro Sitzung; danach erst beim nächsten Beitritt wieder
Monetization.eggCredits = {
	maxPerOpen = 10,
	retrySeconds = 30,
	maxRetries = 20,
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Wirkungen der neuen Gamepässe
-- kind: "fossils" (Kampf + Verkauf), "xp" (Dino-XP aus Kämpfen), "playtime" (Spielzeit-Belohnungen),
--       "rebirthPrice" (Fossilien-Preis des Rebirths). multiplier wirkt nur bei bestätigtem Besitz.
-- Gelesen über MonetizationService.getRewardMultiplier(player, kind) (wartet nie).
---------------------------------------------------------------------------
Monetization.passEffects = {
	DoubleFossils = { kind = "fossils", multiplier = 2 },
	DoubleXp = { kind = "xp", multiplier = 2 },
	PlaytimeDouble = { kind = "playtime", multiplier = 2 },
	RebirthDiscount = { kind = "rebirthPrice", multiplier = 0.5 },
}

--- Rebirth-Skip (Produkt "RebirthSkip"): Guthaben im Profil (profile.extra.Shop.rebirthSkips), höchstens so viele.
Monetization.rebirthSkip = {
	maxStock = 10,
}

--- Welle E 08.12.2026: Trait-Reroll ohne offenes Angebot (Kauf kam zu spät an) wird als Guthaben gemerkt
--- (profile.extra.Shop.traitRerolls); beim nächsten Angebot würfelt der Knopf "Neu würfeln" damit gratis
--- (Rebirth.RerollTraits, Traits.reroll.useStored). Höchstens so viele vor dem Kauf-Fenster.
Monetization.traitReroll = {
	maxStock = 5,
}

--- Welle E 08.12.2026: "Überspringen" (Produkt RebirthFill). Kommt der Kauf an, wenn das Glück schon am Deckel
--- ist (z. B. inzwischen erspielt), wird er als Guthaben gemerkt (profile.extra.Shop.luckFills) und beim nächsten
--- Druck auf "Überspringen" gratis benutzt (Rebirth.Skip). Höchstens so viele vor dem Kauf-Fenster.
Monetization.rebirthFill = {
	maxStock = 3,
}

--- Welle E 08.12.2026: So lange (Sekunden) nach dem Öffnen eines Dev-Product-Kauf-Fensters gilt ein Kauf als
--- "läuft" (MonetizationService.isPurchasing): kein Rebirth in dieser Zeit. Abbrechen oder Ankommen des Belegs
--- beendet es früher.
Monetization.purchaseBusySeconds = 20

--- Welle E 08.12.2026: "Alle überspringen" (Produkt PlaytimeSkipAll). Ist beim Ankommen des Kaufs nichts mehr
--- offen (alle Belohnungen der Sitzung schon bereit), gibt es diese Fossilien als Ausgleich.
Monetization.playtimeSkipAll = {
	refundFossils = 200,
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Server-Glück (ein Spieler kauft, ALLE im Server profitieren)
--   tiers[tier]          Faktor und Wirkzeit pro Kauf. Jede Stufe hat einen eigenen Zeitzähler.
--                        Es zählt die HÖCHSTE aktive Stufe (×5 schlägt ×2), Stufen multiplizieren sich nicht.
--                        Ein weiterer Kauf derselben Stufe VERLÄNGERT die Zeit.
--   maxQueuedSeconds     Deckel: Kauf-Fenster nur, solange die Restzeit der Stufe + Wirkzeit darunter bleibt
--                        (Antwort "serverLuckFull"). Schützt vor "unendlich" gekauften Stunden.
--   hardMaxSeconds       harter Deckel in der Gutschrift (zwei Käufe gleichzeitig: nichts geht verloren,
--                        aber nie mehr als das).
--   Luck.stacking.caps.server begrenzt den Faktor zusätzlich.
-- Der Zustand liegt nur im Arbeitsspeicher DIESES Servers (MonetizationService/Boosts.luau). Schliesst der
-- Server, endet das Server-Glück (Kauf-Text sagt das).
---------------------------------------------------------------------------
Monetization.serverLuck = {
	tiers = {
		x2 = { multiplier = 2, seconds = 900 },
		x5 = { multiplier = 5, seconds = 900 },
	},
	maxQueuedSeconds = 3600,
	hardMaxSeconds = 7200,
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Meteor-Nuke. KEIN dauerhafter Verlust für andere Spieler (kein Griefing):
-- Dino-Modelle sind nur kurz versteinert (Client-Effekt), Inventare bleiben unberührt.
--   cooldownSeconds      Abklingzeit pro Server ab dem Einschlag (Server prüft, Antwort "nukeCooldown")
--   fallSeconds          Meteor im Anflug bis zum Einschlag (Client-Effekt)
--   knockdownSeconds     so lange sind alle Dino-Modelle versteinert/umgefallen (20–30 s)
--   buyerMaxLuckSeconds  Max-Glück für den Käufer
--   trophyId             Trophäe für den Käufer (Data.grantTrophy, einmalig)
--   afterglow            "Nach dem Einschlag": alle ANDEREN im Server ×multiplier für seconds
--   queueMax             Käufe, die während der Abklingzeit trotzdem durchkommen (zwei Kauf-Fenster
--                        gleichzeitig), warten in einer Schlange und schlagen nach der Abklingzeit ein.
--   impactOffset         Einschlag relativ zum LobbySpawn (Studs; x, y, z)
---------------------------------------------------------------------------
Monetization.meteorNuke = {
	cooldownSeconds = 600,
	fallSeconds = 3,
	knockdownSeconds = 25,
	buyerMaxLuckSeconds = 600,
	trophyId = "MeteorNuke",
	trophyName = "Meteor-Bezwinger",
	afterglow = { multiplier = 2, seconds = 300 },
	queueMax = 3,
	impactOffset = { 0, 0, 24 },
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Texte (Deutsch). {name} = Käufer, {multiplier} = "×5", {minutes}, {time}, {count}
---------------------------------------------------------------------------
Monetization.texts = {
	serverLuckAnnounce = "{name} hat Server-Glück {multiplier} gekauft!",
	serverLuckAnnounceSub = "Alle im Server: {multiplier} Glück für {minutes} Min.",
	meteorAnnounce = "{name} hat eine Meteor-Nuke gezündet!",
	meteorAnnounceSub = "Alle Dinos sind kurz versteinert. Danach: {multiplier} Glück für alle für {minutes} Min.",
	afterglowLabel = "Nach dem Einschlag",
	serverLuckLabel = "Server-Glück",
	maxLuckLabel = "Max-Glück",
	potionLabel = "Glückstrank",
	luckBoostLabel = "2× Glück gratis",
	serverLuckFull = "Server-Glück ist schon für mehr als {minutes} Min. gekauft. Bitte später nochmal.",
	nukeCooldown = "Der nächste Meteor ist in {time} bereit.",
	nukeBusy = "Ein Meteor ist schon unterwegs. Bitte warte kurz.",
	rebirthSkipFull = "Du hast schon {count} Rebirth-Skips. Benutze zuerst einen.",
	pendingConfirmation = "Danke! {name} wird aktiv, sobald Roblox den Kauf bestätigt (meist nach wenigen Sekunden).",
	serverEndsNote = "Gilt nur für diesen Server und endet, wenn der Server schliesst.",
	--- Hinweis unter dem Rebirth-Preis (RebirthService, Rebirth.State.priceNote)
	rebirthSkipNote = "Rebirth-Skip: kein Fossilien-Preis ({count} übrig)",
	rebirthDiscountNote = "Rebirth −{percent} % aktiv (statt {price})",
	-- Welle E 08.12.2026
	rebirthFillDone = "Rebirth-Punkte aufgefüllt!",
	rebirthFillNotNeeded = "Deine Rebirth-Punkte sind schon voll.",
	rebirthFillStored = "Deine Rebirth-Punkte waren schon voll: \"Überspringen\" ist gespeichert ({count}) und wirkt beim nächsten Druck gratis.",
	rebirthFillFull = "Du hast schon {count} \"Überspringen\" gespeichert.",
	playtimeSkipAllRefund = "Alle Belohnungen waren schon bereit. Dafür bekommst du {amount} {currency}.",
	playtimeSkipAllDone = "Alle Spielzeit-Belohnungen dieser Sitzung sind bereit!",
	playtimeSkipAllNotNeeded = "Alle Belohnungen dieser Sitzung sind schon bereit.",
	traitRerollDone = "Neue Traits gewürfelt!",
	traitRerollStored = "Kein Trait-Angebot offen: beim nächsten Angebot würfelst du damit gratis neu ({count} gespeichert).",
	traitRerollNoOffer = "Du hast gerade kein Trait-Angebot.",
	traitRerollFull = "Du hast schon {count} Trait-Rerolls gespeichert.",
	-- Store 10.12.2026
	coinsDone = "{amount} Münzen gutgeschrieben!",
	eggsDone = "{count} {egg} gutgeschrieben! Sie öffnen sich gleich.",
	eggsWaiting = "Du hast noch {count} gekaufte Eier. Mach Platz im Inventar, dann öffnen sie sich.",
	bundleDone = "{name} gutgeschrieben!",
	oncePerPlayer = "Dieses Angebot gibt es nur einmal pro Spieler.",
	paidRandomRestricted = "In deinem Land sind Robux-Eier nicht erlaubt.",
	sessionPassOwned = "Gilt bis du den Server verlässt (Spielzeit-Belohnung). Kaufen macht ihn dauerhaft.",
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Anzeige (Client). DisplayOrder-Regel: docs/SCHNITTSTELLEN.md.
---------------------------------------------------------------------------
Monetization.ui = {
	--- Reiter im Shop links (Reihenfolge, Store 10.12.2026: alles gegen Robux). color = Theme.families-Name (Kachel,
	--- Kontrast zum Icon), icon = Config/UiIcons-Name. "packs" bleibt das Kürzel der Ei-Prompts in der Welt (öffnet nur
	--- das Ei-Fenster, MenuController/EggShop.openEgg).
	tabs = {
		{ id = "bundles", text = "Packs", icon = "chestGold", color = "social" },
		{ id = "limited", text = "Limited", icon = "limitedStar", color = "progress" },
		{ id = "eggs", text = "Eier", icon = "eggRare", color = "amber" },
		{ id = "boosts", text = "Boosts", icon = "luckPotion", color = "collect" },
		{ id = "currency", text = "Knochen", icon = "currency", color = "economy" },
		{ id = "coins", text = "Münzen", icon = "coinStack", color = "green" },
		{ id = "passes", text = "Pässe", icon = "premiumPass", color = "yellow" },
	},
	--- Alte Reiter-IDs (andere Fenster öffnen den Shop noch so) -> neuer Reiter.
	tabAliases = { slots = "passes", luck = "boosts", server = "boosts", starter = "bundles", eier = "eggs" },
	--- Kartenfarbe nach Preis, wenn ein Angebot kein `tier` hat (bis einschliesslich Robux).
	tierByPrice = {
		{ maxRobux = 79, tier = "Common" },
		{ maxRobux = 199, tier = "Rare" },
		{ maxRobux = 499, tier = "Epic" },
		{ maxRobux = 1499, tier = "Legendary" },
		{ maxRobux = math.huge, tier = "Mythic" },
	},
	--- Roter Hinweis auf jeder Store-Karte (Wunsch Spieler 10.12.2026).
	limitedText = "LIMITED TIME ONLY",
	--- Leiste "aktive Boosts" mit Restzeit (eigenes ScreenGui im Menü-Band 10–19).
	boostHudDisplayOrder = 14,
	--- Server-Ansagen als grosses Banner (eigenes Band "Ansagen" 40–49, über Kampf-UI, unter Toasts 100).
	bannerDisplayOrder = 40,
	--- Bildschirm-Effekt des Meteors (Blitz, Staub), knapp über dem Banner-Band-Anfang.
	meteorDisplayOrder = 41,
	bannerSeconds = 6,
	--- Kein Kamera-Wackeln und kein Bildschirm-Blitz, solange der Spieler kämpft (Attribut InBattle).
	quietInBattle = true,
}

--- Sound-Plätze in Config/Sounds.luau (SoundController.play). Leer = stumm.
Monetization.sounds = {
	shopOpen = "shopOpen",
	serverLuck = "serverLuckAnnounce",
	meteorFall = "meteorFall",
	meteorImpact = "meteorImpact",
	petrify = "dinoPetrify",
	revive = "dinoRevive",
	boostStart = "boostStart",
	boostEnd = "boostEnd",
}

--- Studio-Testmodus. Wirkt NUR in Roblox Studio (RunService:IsStudio()), nie im Live-Spiel.
---   enabled           Hauptschalter
---   ownedPasses       Gamepasses, die in Studio als gekauft gelten, z. B. { Luck2x = true }
---   simulatePurchases Kauf-Anfragen für Einträge OHNE echte ID (id = 0) werden simuliert:
---                     Gamepass gilt bis zum Verlassen als gekauft, Dev-Product wird über den
---                     normalen Beleg-Weg gutgeschrieben (wird gespeichert!).
---   nukeCooldownSeconds Shop-Ausbau 08.12.2026: kürzere Nuke-Abklingzeit im Studio-Test (nil = normal)
Monetization.studioTest = {
	enabled = false,
	ownedPasses = {} :: { [string]: boolean },
	simulatePurchases = true,
	nukeCooldownSeconds = 30,
}

Monetization.gamepasses = gamepasses
Monetization.products = products
Monetization.gamepassByKey = gamepassByKey
Monetization.productByKey = productByKey

--- Gamepass über die Roblox-Gamepass-ID finden (nur eingerichtete IDs, nie 0).
function Monetization.getGamepassById(id: number): GamepassDef?
	return gamepassById[id]
end

--- Dev-Product über die Roblox-Product-ID finden (nur eingerichtete IDs, nie 0).
function Monetization.getProductById(id: number): ProductDef?
	return productById[id]
end

--- true, wenn die echte ID eingetragen ist (id ~= 0).
function Monetization.isConfigured(entry: { id: number }): boolean
	return entry.id ~= 0
end

--- Text mit {Platzhaltern} füllen.
function Monetization.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

return Monetization
