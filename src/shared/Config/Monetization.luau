--!strict
--[[
	Monetization.luau – Gamepasses und Dev-Products (Robux).

	!!! WICHTIG: Alle `id`-Werte sind PLATZHALTER (0). !!!
	Die echten Gamepass-IDs bzw. Developer-Product-IDs müssen nach dem Anlegen
	im Roblox Creator Hub hier eingetragen werden. Solange id == 0 ist, gilt der
	Eintrag als "nicht eingerichtet" (Monetization.isConfigured) und der Server
	darf ihn nicht verkaufen / als besessen behandeln.

	Die Robux-Preise sind Standardwerte (OFFEN). Der tatsächliche Preis wird im
	Creator Hub festgelegt; priceRobux hier ist nur für die Anzeige im Spiel.

	Die Wirkung (Zahlen) steht in den jeweiligen Konfig-Modulen:
	  Luck2x            -> Luck.gamepassMultiplier
	  InventorySlots    -> Draw.inventory.gamepassExtraSlots
	  TripleOpen/AutoOpen/FastOpen -> Draw.luau
	  CompanionSlotsN   -> Companions.tiers
	  LuckPotion30      -> Luck.potion
	  Fossil-Pakete     -> amount unten
	  SeasonPassPremium -> SeasonPass.luau

	Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen vor dem Kauf
	sichtbar sein (Chancen-Anzeige je Portal, siehe Rarities/Luck).
	Der SERVER wickelt Käufe ab (MarketplaceService); der Client zeigt nur an.
]]

export type GamepassDef = {
	key: string,
	id: number, -- PLATZHALTER 0: echte Gamepass-ID eintragen
	displayName: string,
	description: string,
	priceRobux: number,
}

export type ProductDef = {
	key: string,
	id: number, -- PLATZHALTER 0: echte Developer-Product-ID eintragen
	displayName: string,
	description: string,
	priceRobux: number,
	currencyAmount: number?, -- nur bei Zweitwährungs-Paketen
}

local gamepasses: { GamepassDef } = {
	{
		key = "Luck2x",
		id = 0,
		displayName = "2× Glück",
		description = "Verdoppelt dein Glück dauerhaft.",
		priceRobux = 499,
	},
	{
		key = "InventorySlots",
		id = 0,
		displayName = "Mehr Inventarplätze",
		description = "Zusätzliche Plätze für deine Dino-Karten.",
		priceRobux = 199,
	},
	{
		key = "VipLounge",
		id = 0,
		displayName = "VIP-Lounge",
		description = "Zugang zur VIP-Lounge in der Lobby.",
		priceRobux = 299,
	},
	{
		key = "TripleOpen",
		id = 0,
		displayName = "Triple Open",
		description = "Ziehe 3 Karten pro Zug.",
		priceRobux = 399,
	},
	{
		key = "AutoOpen",
		id = 0,
		displayName = "Auto Open",
		description = "Zieht automatisch weiter, auch wenn du nichts tust.",
		priceRobux = 299,
	},
	{
		key = "FastOpen",
		id = 0,
		displayName = "Fast Open",
		description = "Ziehe jede Sekunde statt alle 3 Sekunden.",
		priceRobux = 249,
	},
	{
		key = "CompanionSlots5",
		id = 0,
		displayName = "5 Begleiter-Slots",
		description = "Nimm 5 Begleiter gleichzeitig mit.",
		priceRobux = 99,
	},
	{
		key = "CompanionSlots10",
		id = 0,
		displayName = "10 Begleiter-Slots",
		description = "Nimm 10 Begleiter gleichzeitig mit.",
		priceRobux = 249,
	},
	{
		key = "CompanionSlots20",
		id = 0,
		displayName = "20 Begleiter-Slots",
		description = "Nimm 20 Begleiter gleichzeitig mit.",
		priceRobux = 499,
	},
}

local products: { ProductDef } = {
	{
		key = "LuckPotion30",
		id = 0,
		displayName = "Glückstrank (30 Min.)",
		description = "Mehr Glück für 30 Minuten.",
		priceRobux = 49,
	},
	{
		key = "FossilsSmall",
		id = 0,
		displayName = "Fossilien-Päckchen",
		description = "1'500 Fossilien.",
		priceRobux = 49,
		currencyAmount = 1500,
	},
	{
		key = "FossilsMedium",
		id = 0,
		displayName = "Fossilien-Kiste",
		description = "8'000 Fossilien.",
		priceRobux = 249,
		currencyAmount = 8000,
	},
	{
		key = "FossilsLarge",
		id = 0,
		displayName = "Fossilien-Truhe",
		description = "20'000 Fossilien.",
		priceRobux = 499,
		currencyAmount = 20000,
	},
	{
		-- Premium-Spur des Saison-Passes. Pro Saison einmal kaufbar.
		key = "SeasonPassPremium",
		id = 0,
		displayName = "Saison-Pass Premium",
		description = "Schaltet die Premium-Spur dieser Saison frei.",
		priceRobux = 499,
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
	--- nach so vielen Sekunden (nacheinander) erneut, bevor Inventar-/Begleiter-Plätze gutgeschrieben werden.
	purchaseVerifyDelays = { 3, 15, 60, 180 },
}

--- Chancen-Anzeige (Roblox-Regel): Vor dem Kauf-Fenster eines Angebots, das Zufall beeinflusst,
--- müssen dem Spieler die Chancen geschickt worden sein. So lange gilt eine Anzeige (Sekunden).
Monetization.oddsConfirmWindowSeconds = 600

--- Welche Angebote Zufall beeinflussen und welche Chancen vor dem Kauf gezeigt werden:
---   luckGamepass  Chancen jetzt und mit 2× Glück
---   luckPotion    Chancen jetzt und mit aktivem Glückstrank
---   moreDraws     gleiche Chancen, nur mehr bzw. schnellere Züge
---   companions    gleiche Chancen; mehr Begleiter geben erst nach dem Ausrüsten Glück
---   packs         Chancen aller Packs (Zweitwährung kauft Packs mit Zufallsinhalt)
---   seasonPass    Pack-Chancen und Chancen mit Glückstrank (Premium-Belohnungen)
Monetization.oddsEffects = {
	Luck2x = "luckGamepass",
	LuckPotion30 = "luckPotion",
	TripleOpen = "moreDraws",
	AutoOpen = "moreDraws",
	FastOpen = "moreDraws",
	CompanionSlots5 = "companions",
	CompanionSlots10 = "companions",
	CompanionSlots20 = "companions",
	FossilsSmall = "packs",
	FossilsMedium = "packs",
	FossilsLarge = "packs",
	SeasonPassPremium = "seasonPass",
} :: { [string]: string }

--- Studio-Testmodus. Wirkt NUR in Roblox Studio (RunService:IsStudio()), nie im Live-Spiel.
---   enabled           Hauptschalter
---   ownedPasses       Gamepasses, die in Studio als gekauft gelten, z. B. { Luck2x = true }
---   simulatePurchases Kauf-Anfragen für Einträge OHNE echte ID (id = 0) werden simuliert:
---                     Gamepass gilt bis zum Verlassen als gekauft, Dev-Product wird über den
---                     normalen Beleg-Weg gutgeschrieben (wird gespeichert!).
Monetization.studioTest = {
	enabled = false,
	ownedPasses = {} :: { [string]: boolean },
	simulatePurchases = true,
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

return Monetization
