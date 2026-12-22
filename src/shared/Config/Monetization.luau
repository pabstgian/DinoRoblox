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
	  { kind = "potion", potionId, seconds }       Glückstrank-Stufe (Faktor: Luck.potionTiers), kommt in den Vorrat;
	                                               instant = true: wirkt sofort
	  { kind = "maxLuck", seconds }                Max-Glück (Luck.maxLuck)
	  { kind = "serverLuck", tier }                Server-Glück (Monetization.serverLuck.tiers[tier])
	  { kind = "meteorNuke" }                      Meteor-Nuke (Monetization.meteorNuke)
	  { kind = "rebirthSkip", count }              nächster Rebirth ohne Fossilien-Preis
	  { kind = "rebirthFill" }                     Welle E: Glück des Durchgangs sofort am Deckel (Rebirth "Überspringen")
	  { kind = "playtimeSkipAll" }                 Welle E: alle Spielzeit-Belohnungen der Sitzung sofort bereit
	  { kind = "traitReroll" }                     Welle E: offenes Trait-Angebot neu würfeln (sonst Guthaben)
	  fehlt grant: currencyAmount = Fossilien, "SeasonPassPremium" = Premium (wie bisher)
	Store 10.12.2026 (alles gegen Robux):
	  { kind = "coins", times, petSeconds }        Münzen = times × Preis des Münzen-Eis 4 im höchsten offenen
	                                               Zeitalter (Monetization.coinsEggSlot) oder petSeconds × Pet-Münzen/s,
	                                               das Grössere (22.12.2026): wächst mit dem Spiel mit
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
	--- 22.12.2026: mit id = 0 im Studio-Test kaufbar (Kauf wird simuliert). Im Live-Spiel "Coming soon".
	studioBuy: boolean?,
}

local gamepasses: { GamepassDef } = {
	{
		key = "Luck2x",
		id = 2130443023,
		displayName = "2× Luck",
		description = "×2 luck forever. Is added to your other luck.",
		priceRobux = 249, -- Nutzer 20.12.2026 (vorher 299)
		tab = "passes",
		order = 10,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "Luck3x",
		id = 2129317428,
		displayName = "3× Luck",
		description = "×3 luck forever. Is added to your other luck. Replaces 2× Luck (the higher pass counts).",
		priceRobux = 349, -- Nutzer 20.12.2026 (vorher 599)
		tab = "passes",
		order = 11,
		needsConfirmation = true,
	},
	{
		key = "InventorySlots",
		id = 0,
		displayName = "More Inventory Slots",
		description = "Extra slots for your dino cards.",
		priceRobux = 199,
		tab = "passes",
		order = 40,
	},
	{
		-- 16.12.2026 (Wunsch des Nutzers): VIP für immer, teuer. Premium-Spur des Saison-Passes in JEDER Saison,
		-- +25 % Pass-XP (Config/SeasonPass.vip), +25 % Fossilien (passEffects.VipLounge), VIP-Lounge wie bisher.
		key = "VipLounge",
		id = 2132327509,
		displayName = "VIP",
		description = "Forever: Season Pass Premium in every season, +25% pass XP and +25% fossils.",
		priceRobux = 999, -- Nutzer 20.12.2026 (vorher 2499)
		icon = "crown",
		tier = "Mythic",
		tab = "passes",
		order = 60,
	},
	{
		key = "TripleOpen",
		id = 2130365211,
		displayName = "Triple Open",
		description = "Open 3 eggs at once (3 × price).",
		priceRobux = 399,
		tab = "passes",
		order = 20,
	},
	{
		key = "AutoOpen",
		id = 2129879367,
		displayName = "Auto Open",
		description = "Buys the same egg again and again until money or space runs out.",
		priceRobux = 99, -- Nutzer 20.12.2026 (vorher 249)
		tab = "passes",
		order = 22,
	},
	{
		key = "FastOpen",
		id = 2132765114,
		displayName = "Fast Open",
		description = "Shorter wait between two egg purchases.",
		priceRobux = 199, -- Shop-Neubau 18.12.2026 (vorher 249)
		tab = "passes",
		order = 21,
	},
	{
		key = "CompanionSlots5",
		id = 0,
		displayName = "5 Pet Slots",
		description = "Take 5 pets with you at once. Every pet earns you coins per second.",
		priceRobux = 99,
		tab = "passes",
		order = 50,
	},
	{
		key = "CompanionSlots10",
		id = 0,
		displayName = "10 Pet Slots",
		description = "Take 10 pets with you at once. Every pet earns you coins per second.",
		priceRobux = 249,
		tab = "passes",
		order = 51,
	},
	{
		key = "CompanionSlots20",
		id = 0,
		displayName = "20 Pet Slots",
		description = "Take 20 pets with you at once. Every pet earns you coins per second.",
		priceRobux = 499,
		tab = "passes",
		order = 52,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "DoubleFossils",
		id = 2129781212,
		displayName = "Double Fossils",
		description = "Double fossils from battles. Selling brings coins and doesn't count.",
		priceRobux = 349,
		tab = "passes",
		order = 30,
		needsConfirmation = true,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "DoubleXp",
		id = 2130479101,
		displayName = "Double XP",
		description = "Your dinos get double XP from battles.",
		priceRobux = 199, -- Shop-Neubau 18.12.2026 (vorher 299)
		tab = "passes",
		order = 31,
		needsConfirmation = true,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "PlaytimeDouble",
		id = 0,
		displayName = "Playtime Rewards ×2",
		description = "Every playtime reward counts double: double dinos, fossils and boost time.",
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
		description = "Every rebirth costs only half the fossils. The conditions stay the same.",
		priceRobux = 399,
		tab = "passes",
		order = 33,
		needsConfirmation = true,
	},
}

local products: { ProductDef } = {
	{
		-- 20.12.2026 (Wunsch des Nutzers): ersetzt den Gamepass "Mehr Inventarplätze" (Werte: Monetization.inventoryPlus)
		key = "InventoryPlus",
		id = 3748952641,
		displayName = "+500 Inventory Slots",
		description = "500 more slots forever. Can be bought several times, up to 5,000 slots.",
		priceRobux = 49,
		icon = "inventory",
		tab = "passes",
		order = 40,
		grant = { kind = "inventoryPlus" },
	},
	{
		-- 20.12.2026 (Wunsch des Nutzers): mehr Dinos im Park (Werte: Monetization.parkPlus)
		key = "ParkPlus",
		id = 3748953146,
		displayName = "+5 Park Slots",
		description = "5 more dinos in your park, forever. Can be bought several times, up to 60 dinos.",
		priceRobux = 49,
		icon = "park",
		tab = "passes",
		order = 41,
		grant = { kind = "parkPlus" },
	},
	{
		key = "LuckPotion30",
		id = 0,
		displayName = "Luck Potion ×2 (30 min)",
		description = "×2 luck for 30 minutes. Is added to your other luck.",
		priceRobux = 49,
		tab = "boosts",
		order = 10,
		grant = { kind = "potion", potionId = "LuckPotion", seconds = 1800 },
	},
	{
		-- 22.12.2026 (Wunsch des Nutzers): Belohnung für ein Werbevideo beim Ei-Öffnen (Monetization.adLuck).
		-- Roblox-Regel: die Belohnung muss auch normal kaufbar sein, darum steht sie im Shop.
		key = "AdLuck2x5",
		id = 3749938583,
		displayName = "2x Luck (5 min)",
		description = "×2 luck for 5 minutes, added to your luck. Starts right away.",
		priceRobux = 19, -- Nutzer 22.12.2026 (vorher 10)
		tab = "boosts",
		order = 10,
		grant = { kind = "potion", potionId = "LuckPotion", seconds = 300, instant = true },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion2x15",
		id = 3748953153,
		displayName = "Luck Potion ×2 (15 min)",
		description = "×2 luck for 15 minutes, added to your luck. Goes to your potion stock (inventory).",
		priceRobux = 29, -- Shop-Neubau 18.12.2026 (vorher 25)
		tab = "boosts",
		order = 11,
		grant = { kind = "potion", potionId = "LuckPotion", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion5x15",
		id = 3748953156,
		displayName = "Luck Potion ×5 (15 min)",
		description = "×5 luck for 15 minutes, added to your luck. Goes to your potion stock (inventory).",
		priceRobux = 79, -- Shop-Neubau 18.12.2026 (vorher 99)
		tab = "boosts",
		order = 12,
		grant = { kind = "potion", potionId = "LuckPotionX5", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "LuckPotion10x15",
		id = 3748953162,
		displayName = "Luck Potion ×10 (15 min)",
		description = "×10 luck for 15 minutes, added to your luck. Goes to your potion stock (inventory).",
		priceRobux = 149, -- Shop-Neubau 18.12.2026 (vorher 249)
		tab = "boosts",
		order = 13,
		grant = { kind = "potion", potionId = "LuckPotionX10", seconds = 900 },
	},
	{
		-- Shop-Ausbau 08.12.2026 (Designer: "unendlich Glück")
		key = "MaxLuck10",
		id = 0,
		displayName = "Max Luck (10 min)",
		description = "×2 luck for 10 minutes when opening eggs (added to pass and potion).",
		priceRobux = 399,
		tab = "boosts",
		order = 20,
		grant = { kind = "maxLuck", seconds = 600 },
	},
	{
		-- Shop-Ausbau 08.12.2026 (optional im Auftrag)
		key = "RebirthSkip",
		id = 0,
		displayName = "Rebirth without Fossils",
		description = "Your next rebirth costs no fossils. You still need the rebirth points.",
		priceRobux = 299,
		tab = "boosts",
		order = 40,
		grant = { kind = "rebirthSkip", count = 1 },
	},
	{
		-- Welle E 08.12.2026: Rebirth-Fenster, Knopf "Überspringen" (violett). Nicht im Shop (Reiter "rebirth").
		key = "RebirthFill",
		id = 3748953171,
		displayName = "Skip Rebirth",
		description = "Fills your rebirth points right away.",
		priceRobux = 299, -- Nutzer 20.12.2026 (vorher 99)
		tab = "rebirth",
		order = 10,
		grant = { kind = "rebirthFill" },
	},
	{
		-- Welle E 08.12.2026: Spielzeit-Fenster, Knopf "Alle überspringen". Nicht im Shop (Reiter "playtime").
		key = "PlaytimeSkipAll",
		id = 3748953179,
		displayName = "All Playtime Rewards",
		description = "All playtime rewards of this session are ready right away, including the game pass for the session.",
		priceRobux = 99, -- Nutzer 20.12.2026 (vorher 149)
		tab = "playtime",
		order = 10,
		grant = { kind = "playtimeSkipAll" },
	},
	{
		-- Welle E 08.12.2026: Trait-Wahl, Knopf "Neu würfeln" (Standard 40 Robux, Auftrag). Nicht im Shop.
		key = "TraitReroll",
		id = 3748953183,
		displayName = "Reroll Traits",
		description = "Rerolls your open trait offer (3 new cards).",
		priceRobux = 29, -- Nutzer 20.12.2026 (vorher 40)
		tab = "traits",
		order = 10,
		grant = { kind = "traitReroll" },
	},
	{
		key = "FossilsSmall",
		id = 3748953186,
		displayName = "Fossil Pouch",
		description = "500 fossils.",
		priceRobux = 49,
		currencyAmount = 500, -- Shop-Neubau 18.12.2026 (vorher 1'500)
		tab = "currency",
		order = 10,
	},
	{
		key = "FossilsMedium",
		id = 3748953192,
		displayName = "Fossil Crate",
		description = "1,500 fossils.",
		priceRobux = 99, -- Nutzer 20.12.2026 (vorher 129)
		currencyAmount = 1500, -- Shop-Neubau 18.12.2026 (vorher 8'000 für 249)
		tab = "currency",
		order = 11,
	},
	{
		key = "FossilsLarge",
		id = 3748953193,
		displayName = "Fossil Chest",
		description = "5,000 fossils.",
		priceRobux = 299, -- Nutzer 20.12.2026 (vorher 399)
		currencyAmount = 5000, -- Shop-Neubau 18.12.2026 (vorher 20'000 für 499)
		tab = "currency",
		order = 12,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "FossilsHuge",
		id = 3748953201,
		displayName = "Fossil Mountain",
		description = "50,000 fossils.",
		priceRobux = 699, -- Nutzer 20.12.2026 (vorher 999)
		currencyAmount = 50000, -- Shop-Neubau 18.12.2026 (vorher 45'000)
		tab = "currency",
		order = 13,
	},
	{
		-- Shop-Ausbau 08.12.2026
		key = "FossilsGiant",
		id = 0,
		displayName = "Fossil Volcano",
		description = "100,000 fossils.",
		priceRobux = 1999,
		currencyAmount = 100000,
		tab = "currency",
		order = 14,
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server
		key = "ServerLuck2x",
		id = 3748953209,
		displayName = "Server Luck ×2",
		description = "ALL players on the server get ×2 luck added for 15 minutes. Buying again extends it.",
		priceRobux = 199, -- Shop-Neubau 18.12.2026 (vorher 499)
		tab = "server",
		order = 10,
		grant = { kind = "serverLuck", tier = "x2" },
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server
		key = "ServerLuck5x",
		id = 0,
		displayName = "Server Luck ×5",
		description = "ALL players on the server get ×5 luck added for 15 minutes.",
		priceRobux = 1999,
		tab = "server",
		order = 11,
		grant = { kind = "serverLuck", tier = "x5" },
	},
	{
		-- Shop-Ausbau 08.12.2026: ganzer Server, ohne dauerhaften Verlust für andere
		key = "MeteorNuke",
		id = 0,
		displayName = "Meteor Nuke",
		description = "A meteor hits the lobby. All dinos on the server turn to stone for a moment (nobody loses anything). You get 10 min of max luck and a trophy, everyone else gets 5 min of ×2 luck afterwards.",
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
		id = 3748953214,
		-- Shop-Neubau 18.12.2026: Inhalt in Config/ShopPacks.luau (Paket "Starter"), erst nach dem ersten Kampf
		displayName = "Starter Pack",
		description = "1 Hybrid Egg, 3 luck potions ×2 (15 min each), 200 fossils and 1 h of 2× coins. Only once!",
		priceRobux = 99,
		tab = "bundles",
		order = 10,
		icon = "gift",
		tier = "Rare",
		oncePerPlayer = true,
		grant = { kind = "pack", pack = "Starter" },
	},
	{
		key = "AdvancedPack",
		id = 0,
		displayName = "Advanced Pack",
		description = "40× Coin Egg price, 8,000 fossils, luck potion ×5 (15 min) and 1 Limited Egg.",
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
		description = "150× Coin Egg price, 30,000 fossils, luck potion ×10 (15 min), 10 min max luck and 3 Limited Eggs.",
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
		displayName = "Limited Egg",
		description = "1 Special Egg of your highest era: the craziest dinos, Secret possible, more variants.",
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
		displayName = "3 Limited Eggs",
		description = "3 Special Eggs of your highest era at once.",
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
		displayName = "10 Limited Eggs",
		description = "10 Special Eggs of your highest era at once.",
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
		displayName = "Fossil Egg",
		description = "1 Fossil Egg (slot 6) of your highest era.",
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
		displayName = "3 Fossil Eggs",
		description = "3 Fossil Eggs (slot 6) of your highest era.",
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
		displayName = "10 Fossil Eggs",
		description = "10 Fossil Eggs (slot 6) of your highest era.",
		priceRobux = 299,
		tab = "eggs",
		order = 30,
		icon = "eggHatch",
		tier = "Epic",
		grant = { kind = "eggs", pack = "BigPack", count = 10 },
	},
	-- 22.12.2026 (Wunsch des Nutzers): Münz-Pakete, Preise und Stufen (1 : 3 : 10 : 100) wie die Fossilien-Pakete.
	-- petSeconds = 30 min / 1,5 h / 5 h / 50 h Einkommen der eigenen Pets, mindestens times × teuerstes Münz-Ei.
	-- Die genaue Menge rechnet der Server, sie steht auf der Karte (MonetizationService, coinPackAmount).
	{
		key = "CoinsSmall",
		id = 3749912357,
		displayName = "Pouch of Coins",
		description = "A pouch of coins. The amount grows with your progress and is shown before you buy.",
		priceRobux = 49,
		tab = "coins",
		order = 10,
		icon = "coinPile", -- 21.12.2026: bleibt auch in der Drachenwelt eine Münze
		tier = "Common",
		studioBuy = true,
		grant = { kind = "coins", times = 10, petSeconds = 1800 },
	},
	{
		key = "CoinsMedium",
		id = 3749912362,
		displayName = "Stack of Coins",
		description = "3× the coins of the pouch. The amount grows with your progress and is shown before you buy.",
		priceRobux = 99,
		tab = "coins",
		order = 20,
		icon = "coinStack",
		tier = "Rare",
		studioBuy = true,
		grant = { kind = "coins", times = 30, petSeconds = 5400 },
	},
	{
		key = "CoinsLarge",
		id = 3749912363,
		displayName = "Bag of Coins",
		description = "10× the coins of the pouch. The amount grows with your progress and is shown before you buy.",
		priceRobux = 299,
		tab = "coins",
		order = 30,
		icon = "moneyBag",
		tier = "Epic",
		studioBuy = true,
		grant = { kind = "coins", times = 100, petSeconds = 18000 },
	},
	{
		key = "CoinsHuge",
		id = 3749912366,
		displayName = "Mountain of Coins",
		description = "100× the coins of the pouch. The amount grows with your progress and is shown before you buy.",
		priceRobux = 699,
		tab = "coins",
		order = 40,
		icon = "chestGold",
		tier = "Legendary",
		studioBuy = true,
		grant = { kind = "coins", times = 1000, petSeconds = 180000 },
	},
	{
		-- Premium-Spur des Saison-Passes. Pro Saison einmal kaufbar.
		key = "SeasonPassPremium",
		id = 3748953220,
		displayName = "Season Pass Premium",
		description = "Unlocks the premium track of this season.",
		priceRobux = 399, -- Nutzer 20.12.2026 (vorher 499)
		-- nicht im Shop (nur Reiter aus ui.tabs werden gezeigt): gekauft wird im Saison-Pass-Fenster
		tab = "seasonPass",
		order = 90,
	},
	{
		-- 16.12.2026 (Wunsch des Nutzers): Robux-Skip, genau eine Stufe weiter (SeasonPassService.grantTierSkip).
		-- Auf der letzten Stufe nicht kaufbar; kommt der Kauf trotzdem an: Config/SeasonPass.skip.refundFossils.
		key = "SeasonPassSkip",
		id = 3748953228,
		displayName = "Season Pass: Tier +1",
		description = "Jumps one level ahead in the season pass right away.",
		priceRobux = 29, -- Nutzer 20.12.2026 (vorher 39)
		tab = "seasonPass",
		order = 91,
	},
	---------------------------------------------------------------------------
	-- Shop-Neubau 18.12.2026 (Auftrag des Nutzers): Pakete. Inhalt, Zeitfenster und Schilder: Config/ShopPacks.luau.
	-- Lieferung: MonetizationService/ShopPacks.luau. id = 0 bis der Nutzer die Produkte im Creator Hub anlegt.
	---------------------------------------------------------------------------
	{
		-- Weihnachts-Rahmen (21.12.2026): Kauf im Fenster "Christmas". id 0 = Produkt noch nicht angelegt, dann unsichtbar.
		key = "ChristmasFrame",
		id = 3750031805, -- angelegt 22.12.2026
		displayName = "Christmas Frame",
		description = "A snowy red and gold frame for all your dino cards. Yours forever.",
		priceRobux = 99, -- Nutzer 22.12.2026 (vorher 149)
		tab = "bundles",
		order = 900,
		oncePerPlayer = true,
		grant = { kind = "pack", pack = "ChristmasFrame" },
	},
	{
		-- Santa-Schlitten zum Fahren (21.12.2026, Preis vom Nutzer). Kauf im Fenster "Christmas".
		key = "SantaSleigh",
		id = 3749641530,
		displayName = "Santa's Sleigh",
		description = "Ride a sleigh pulled by 4 reindeer raptors. Yours forever.",
		priceRobux = 199,
		tab = "bundles",
		order = 901,
		oncePerPlayer = true,
		oneWindow = true, -- kein zweites Kauf-Fenster, bis der erste Kauf angekommen ist (sonst zweimal bezahlt)
		grant = { kind = "pack", pack = "SantaSleigh" },
	},
	{
		-- Drachen-Schlitten (21.12.2026): nur im Weihnachts-Shop der Drachenwelt. Kaufbar erst ohne `soon` in Config/ChristmasRides.
		key = "XmasDragonSleigh",
		id = 3749630972,
		displayName = "Dragon Sleigh",
		description = "A sleigh pulled by a dragon that floats over the islands. Yours forever.",
		priceRobux = 299,
		tab = "bundles",
		order = 902,
		oncePerPlayer = true,
		oneWindow = true,
		grant = { kind = "pack", pack = "XmasDragonSleigh" },
	},
	{
		key = "SkeletonPack",
		id = 3749912354,
		displayName = "Skeleton Pack",
		description = "5 Secret Eggs (one of each kind), 2× fossils forever and the Skeleton card frame. Only once!",
		priceRobux = 799,
		tab = "bundles",
		order = 60,
		oncePerPlayer = true,
		oneWindow = true,
		studioBuy = true,
		grant = { kind = "pack", pack = "Skeleton" },
	},
	{
		key = "AgePack",
		id = 3748953231,
		displayName = "Era Pack",
		description = "5 eggs of your highest Coin Egg, luck potion ×5 (15 min) and 1,000 fossils. Only 24 h after a new era.",
		priceRobux = 299, -- Nutzer 20.12.2026 (vorher 399)
		tab = "bundles",
		order = 30,
		grant = { kind = "pack", pack = "Age" },
	},
	{
		key = "RebirthPack",
		id = 3748953232,
		displayName = "Rebirth Pack",
		description = "50M coins, 1 h of 2× coins and luck potion ×5 (15 min). Only 1 h after a rebirth.",
		priceRobux = 199, -- Nutzer 20.12.2026 (vorher 299)
		tab = "bundles",
		order = 40,
		grant = { kind = "pack", pack = "Rebirth" },
	},
	{
		key = "LimitedPack",
		id = 3748953238,
		displayName = "Limited Dino Pack",
		description = "1 guaranteed Limited dino, 2 Special Eggs of your era and the Limited card frame.",
		priceRobux = 799, -- Nutzer 20.12.2026 (vorher 1499)
		tab = "bundles",
		order = 20,
		grant = { kind = "pack", pack = "Limited" },
	},
	{
		key = "SecretHunterPack",
		id = 3748953243,
		displayName = "Secret Hunter Pack",
		description = "10 Secret Eggs and luck potion ×10 (30 min).",
		priceRobux = 999, -- Nutzer 20.12.2026 (vorher 1999)
		tab = "bundles",
		order = 50,
		grant = { kind = "pack", pack = "SecretHunter" },
	},
	{
		key = "SeasonPack",
		id = 3748953251,
		displayName = "Season Pack",
		description = "Season Pass Premium, 10 levels right away and the season card frame.",
		priceRobux = 549, -- Nutzer 20.12.2026 (vorher 749)
		tab = "bundles",
		order = 70,
		grant = { kind = "pack", pack = "Season" },
	},
	{
		-- Preis 399 vom Nutzer bestätigt (18.12.2026)
		key = "MeteorPack",
		id = 3748953259,
		displayName = "Meteor Pack",
		description = "Double crater loot in the meteor shower forever and a luck potion ×2 (15 min).",
		priceRobux = 399,
		tab = "bundles",
		order = 80,
		oncePerPlayer = true,
		grant = { kind = "pack", pack = "Meteor" },
	},
	{
		key = "TurboPack",
		id = 3748953265,
		displayName = "Turbo Pack",
		description = "Triple Open, Auto Open and Fast Open forever.",
		priceRobux = 599, -- Nutzer 20.12.2026 (vorher 699)
		tab = "bundles",
		order = 90,
		oncePerPlayer = true,
		grant = { kind = "pack", pack = "Turbo" },
	},
	{
		key = "SecretEgg1",
		id = 3748953270,
		displayName = "Secret Egg",
		description = "1 Secret Egg of your choice: 4 strong dinos and a hidden Secret dino (5%).",
		priceRobux = 99, -- Nutzer 20.12.2026 (vorher 199)
		tab = "eggs",
		order = 10,
		icon = "eggGolden",
		grant = { kind = "pack", pack = "SecretEgg1" },
	},
	{
		key = "SecretEgg3",
		id = 3748953276,
		displayName = "3 Secret Eggs",
		description = "3 Secret Eggs of your choice at once.",
		priceRobux = 249, -- Nutzer 21.12.2026: Mengenrabatt (vorher 299)
		tab = "eggs",
		order = 15,
		icon = "eggRare",
		grant = { kind = "pack", pack = "SecretEgg3" },
	},
	{
		key = "SecretEgg10",
		id = 3748953282,
		displayName = "10 Secret Eggs",
		description = "10 Secret Eggs of your choice at once.",
		priceRobux = 799, -- Nutzer 21.12.2026: Mengenrabatt (vorher 999)
		tab = "eggs",
		order = 20,
		icon = "eggHatch",
		grant = { kind = "pack", pack = "SecretEgg10" },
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
---   coinEggs       Chancen der Eier gegen Münzen (Münz-Pakete, 22.12.2026)
---   packs          Chancen der Eier gegen Fossilien (Zweitwährung kauft Eier mit Zufallsinhalt)
---   playtime       Spielzeit-Belohnungen ×2: Zufalls-Dinos fester Seltenheit (Arten gleich verteilt)
---   seasonPass     Ei-Chancen und Chancen mit Glückstrank (Premium-Belohnungen)
Monetization.oddsEffects = {
	Luck2x = "luckGamepass",
	Luck3x = "luckGamepass",
	LuckPotion30 = "luckPotion",
	LuckPotion2x15 = "luckPotion",
	AdLuck2x5 = "luckPotion",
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
	-- 22.12.2026: Münzen für Robux kaufen Münz-Eier mit Zufallsinhalt
	CoinsSmall = "coinEggs",
	CoinsMedium = "coinEggs",
	CoinsLarge = "coinEggs",
	CoinsHuge = "coinEggs",
	DoubleFossils = "packs",
	PlaytimeDouble = "playtime",
	SeasonPassPremium = "seasonPass",
	SeasonPack = "seasonPass", -- 20.12.2026: enthält die Premium-Spur mit Eiern
	-- 16.12.2026 (Wunsch des Nutzers): Skip und VIP schalten Pass-Eier frei (Chancen vor dem Kauf)
	SeasonPassSkip = "seasonPass",
	VipLounge = "seasonPass",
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
	-- Shop-Neubau 18.12.2026: Pakete mit Zufall (Eier, Limited-Dino) und Secret-Eier
	LimitedPack = "robuxEggs",
	AgePack = "robuxEggs",
	SecretHunterPack = "robuxEggs",
	SkeletonPack = "robuxEggs",
	SecretEgg1 = "robuxEggs",
	SecretEgg3 = "robuxEggs",
	SecretEgg10 = "robuxEggs",
} :: { [string]: string }

--- 21.12.2026: Länder-Regel "Paid random items" (PolicyService.ArePaidRandomItemsRestricted). Dort darf nichts verkauft
--- werden, was direkt oder über Münzen/Fossilien/Glück zu Zufalls-Eiern führt. NUR diese Angebote bleiben kaufbar;
--- jedes neue Angebot ist dort automatisch gesperrt, bis es hier steht.
Monetization.allowedWhenRandomRestricted = {
	InventoryPlus = true,
	InventorySlots = true,
	ParkPlus = true,
	DoubleXp = true,
	-- ändern nur das Öffnen (Eier kosten dort nur erspielte Münzen/Fossilien), nicht die Chancen
	TripleOpen = true,
	AutoOpen = true,
	FastOpen = true,
	TurboPack = true,
	ChristmasFrame = true,
	SantaSleigh = true,
	XmasDragonSleigh = true,
} :: { [string]: boolean }

--- 22.12.2026 (Wunsch des Nutzers): "Watch Ad for 2x Luck (5 min)" rechts beim Ei-Öffnen (DrawUIController/AdLuck).
--- Gutgeschrieben wird wie ein Kauf über ProcessReceipt. Ohne verfügbare Werbung bleibt die Kachel unsichtbar.
---   placementId   Platzierung aus dem Creator Hub (nil = Standard)
---   retrySeconds  so lange nicht erneut fragen, wenn Roblox keine Werbung hat
Monetization.adLuck = {
	--- AUS (Wunsch des Nutzers 22.12.2026): Roblox zeigt Werbung erst ab 2'000 Besuchern im Monat. Dann true setzen.
	enabled = false,
	productKey = "AdLuck2x5",
	placementId = nil :: number?,
	retrySeconds = 90,
	--- Aufpoppen beim Ei-Öffnen (Sekunden, von/bis): erstes Mal, so lange sichtbar, Pause bis zum nächsten Mal
	firstAfter = NumberRange.new(4, 10),
	stay = 12,
	pause = NumberRange.new(45, 90),
	allowedAttribute = "AdLuckAllowed",
	untilAttribute = "AdLuckUntil",
	texts = {
		reward = "2x LUCK",
		time = "for 5 minutes",
		button = "Watch Ad",
		done = "{times} luck is active for {minutes} minutes!",
		active = "Your 2x luck from the ad is still running.",
		busy = "An ad is already playing.",
		stopped = "The ad was not finished. No reward this time.",
		none = "No ad available right now. Try again later.",
	},
}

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
	-- 16.12.2026 (Wunsch des Nutzers): VIP-Extra +25 % Fossilien
	VipLounge = { kind = "fossils", multiplier = 1.25 },
}

--- 20.12.2026 (Wunsch des Nutzers): mehrmals kaufbare Erweiterungen, gezählt in extra.Shop.inventoryPlus / parkPlus.
--- Inventar: 1'000 Plätze gratis + 8 × 500. Muss unter Data.Config.MaxInventorySlots bleiben.
Monetization.inventoryPlus = { slots = 500, max = 8 }
--- Park: 25 Dinos im fertig ausgebauten Park + 7 × 5. Muss mit Config/ParkTycoon.plusSlots und Park.slotCount passen.
Monetization.parkPlus = { slots = 5, max = 7 }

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
--                        Verschiedene Stufen zählen zusammen (×2 und ×5 = ×7, 20.12.2026).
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
	trophyName = "Meteor Conqueror",
	afterglow = { multiplier = 2, seconds = 300 },
	queueMax = 3,
	impactOffset = { 0, 0, 24 },
}

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Texte (Deutsch). {name} = Käufer, {multiplier} = "×5", {minutes}, {time}, {count}
---------------------------------------------------------------------------
Monetization.texts = {
	serverLuckAnnounce = "{name} bought server luck {multiplier}!",
	serverLuckAnnounceSub = "Everyone on the server: {multiplier} luck for {minutes} min.",
	meteorAnnounce = "{name} launched a Meteor Nuke!",
	meteorAnnounceSub = "All dinos turn to stone for a moment. Then: {multiplier} luck for everyone for {minutes} min.",
	afterglowLabel = "After the impact",
	serverLuckLabel = "Server Luck",
	maxLuckLabel = "Max Luck",
	potionLabel = "Luck Potion",
	luckBoostLabel = "2× luck free",
	serverLuckFull = "Server luck is already bought for more than {minutes} min. Please try again later.",
	nukeCooldown = "The next meteor is ready in {time}.",
	nukeBusy = "A meteor is already on its way. Please wait a moment.",
	rebirthSkipFull = "You already have {count} rebirth skips. Use one first.",
	pendingConfirmation = "Thank you! {name} becomes active as soon as Roblox confirms the purchase (usually after a few seconds).",
	serverEndsNote = "Only for this server, ends when the server closes.",
	--- Hinweis unter dem Rebirth-Preis (RebirthService, Rebirth.State.priceNote)
	rebirthSkipNote = "Rebirth skip: no fossil price ({count} left)",
	rebirthDiscountNote = "Rebirth −{percent}% active (instead of {price})",
	-- Welle E 08.12.2026
	rebirthFillDone = "Rebirth points filled!",
	rebirthFillNotNeeded = "Your rebirth points are already full.",
	rebirthFillStored = "Your rebirth points were already full: \"Skip\" is saved ({count}) and works for free the next time you press it.",
	rebirthFillFull = "You already have {count} \"Skip\" saved.",
	playtimeSkipAllRefund = "All rewards were already ready. You get {amount} {currency} instead.",
	playtimeSkipAllDone = "All playtime rewards of this session are ready!",
	playtimeSkipAllNotNeeded = "All rewards of this session are already ready.",
	traitRerollDone = "New traits rolled!",
	traitRerollStored = "No trait offer open: you can reroll the next offer for free ({count} saved).",
	traitRerollNoOffer = "You have no trait offer right now.",
	traitRerollFull = "You already have {count} trait rerolls saved.",
	-- Store 10.12.2026
	coinsDone = "{amount} coins added!",
	coinsFull = "You can't hold that many coins. Spend some first.",
	eggsDone = "{count} {egg} added! They will open in a moment.",
	eggsWaiting = "You still have {count} purchased eggs. Make space in your inventory and they will open.",
	bundleDone = "{name} gutgeschrieben!",
	oncePerPlayer = "This offer is only available once per player.",
	paidRandomRestricted = "Sorry, this is not available in your region.",
	sessionPassOwned = "Lasts until you leave the server (playtime reward). Buying it makes it permanent.",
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
		{ id = "eggs", text = "Eggs", icon = "eggRare", color = "amber" },
		{ id = "boosts", text = "Boosts", icon = "luckPotion", color = "collect" },
		{ id = "currency", text = "Bones", icon = "currency", color = "economy" },
		{ id = "coins", text = "Coins", icon = "coinStack", color = "green" },
		{ id = "passes", text = "Passes", icon = "premiumPass", color = "yellow" },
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
	bannerSeconds = 4.5, -- 19.12.2026 (Wunsch des Nutzers: kürzer): vorher 6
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
