--!strict
--[[
	Config/ShopPacks.luau – Shop-Neubau 18.12.2026 (Auftrag des Nutzers): Pakete, Trank-Vorrat, Dauer-Vorteile, Reiter.

	Die Robux-Produkte selbst stehen in Config/Monetization.luau (products, id = 0 = Platzhalter). Ein Paket-Produkt hat
	grant = { kind = "pack", pack = "<Id hier>" }. Was es liefert, steht hier in packs[Id].contents.
	Geliefert wird NUR über ProcessReceipt bzw. den Studio-Test (MonetizationService/ShopPacks.luau).

	Inhalt (contents), je Eintrag `kind`:
	  passEgg      { egg = "Hybrid" | "Coin" | "Special", count }  DrawService.grantPassEgg (Coin = höchstes offenes
	               Münz-Ei, Special = Spezial-Ei Platz 7 des höchsten Zeitalters). Wird gemerkt und geöffnet, sobald Platz ist.
	  potion       { id, seconds, count }  geht in den TRANK-VORRAT (Inventar "Tränke"), wirkt erst beim Benutzen.
	  fossils      { amount }               Fossilien (profile.currency)
	  coins        { amount }               Münzen
	  coinBoost    { seconds }              2× Münzen (Trank-Eintrag coinBoost.id, Data.addCoins)
	  perk         { perk }                 für immer (extra.Shop.perks): Gamepass-Schlüssel zählen wie gekauft,
	                                        "MeteorLoot2x" = doppelte Krater-Beute (MeteorEventService)
	  frame        { frame }                Kartenrahmen (extra.Shop.frames), Anzeige: UIStyle/Kit/CardFrame
	  limitedDino  { count }                zufälliger Dino aus Config.Limited (LimitedService.grantRandom)
	  secretEggs   { count }                Secret-Ei (Anbieter: Dienst mit grantSecretEggs(player, count))
	  skeletonEggs { count }                Skelett-Ei (Anbieter: Dienst mit grantSkeletonEggs(player, count)) – KOMMT BALD
	  seasonPremium {}                      Saison-Pass Premium (SeasonPassService.grantPremiumFromPurchase)
	  seasonTiers  { count }                Saison-Pass Stufen (SeasonPassService.grantTierSkip × count)

	Fehlt für einen Inhalt der Anbieter (Dienst/Funktion noch nicht gebaut), zeigt der Shop das Paket als "BALD" und
	der Server öffnet KEIN Kauf-Fenster (blockedCode "comingSoon"). So kann nichts verkauft werden, was nicht geliefert
	werden kann.

	Fenster (window): Paket nur kaufbar für `seconds` nach einem Ereignis ("age" = neues Zeitalter offen,
	"rebirth" = Rebirth). Die Zeitpunkte merkt sich der Server in extra.Shop.offerTimes.
	endsAt: festes Ende (ISO-UTC), Countdown im Shop.
]]

local ShopPacks = {}

export type Content = { [string]: any }
-- badges[1] = rotes Schild links. "LIMITED" nur, wenn es stimmt: festes Ende, Zeitfenster, Saison oder 1× pro Spieler (once).
export type PackDef = {
	id: string,
	productKey: string,
	title: string,
	subtitle: string?,
	once: boolean?,
	minBattles: number?,
	window: { after: string, seconds: number }?,
	endsAt: string?,
	--- Summe der ECHTEN Einzelpreise im Shop (Config/Monetization). Keine erfundenen Preise; bei Preisänderungen anpassen.
	priceWas: number?,
	badges: { string }?,
	theme: string,
	icon: string,
	eggModels: { string }?,
	featured: boolean?,
	order: number,
	contents: { Content },
}

--- Trank-Vorrat: höchstens so viele Tränke je Sorte (Sicherheit gegen Konfig-Fehler).
ShopPacks.maxBagPerEntry = 999

--- 2× Münzen (Starter- und Rebirth-Paket): Trank-Eintrag im Spielstand und wofür er zählt.
ShopPacks.coinBoost = {
	id = "CoinDouble",
	multiplier = 2,
	name = "2× Coins",
	--- wie der Geld-Trank (Config/IncomePotions): Kampf, Raid, Trainer, Pets online
	reasons = { battle = true, raid = true, trainer = true, pets = true },
}

--- Namen der Tränke im Inventar (Trank-ID -> Name). Faktor: Config/Luck.potionTiers.
ShopPacks.potionNames = {
	LuckPotion = "Luck Potion",
	LuckPotionX5 = "Luck Potion",
	LuckPotionX10 = "Luck Potion",
	CoinDouble = "2× Coins",
}

--- Dauer-Vorteile (perk) ohne Gamepass: Anzeige-Name.
ShopPacks.perkNames = {
	MeteorLoot2x = "Double Crater Loot",
	DoubleFossils = "2× Fossils",
	TripleOpen = "Triple Open",
	AutoOpen = "Auto Open",
	FastOpen = "Fast Open",
}

--- Kartenrahmen: Aussehen in UIStyle/Kit/CardFrame, Auswahl im Inventar (MenuController/FrameBag). 21.12.2026
ShopPacks.frameNames = {
	Skelett = "Skeleton Frame",
	Limited = "Limited Frame",
	Season = "Season Frame",
	Christmas = "Christmas Frame",
}
--- Reihenfolge im Rahmen-Fenster.
ShopPacks.frameOrder = { "Limited", "Season", "Skelett", "Christmas" }

--- Anbieter-Funktionen anderer Dienste (Name der Funktion, gesucht in diesen Diensten). Fehlt sie: Paket "BALD".
ShopPacks.providers = {
	secretEggs = { fn = "grantSecretEggs", services = { "SecretEggService", "DrawService", "EggModelService" } },
	skeletonEggs = { fn = "grantSkeletonEggs", services = { "SkeletonEggService", "DrawService" } },
	limitedDino = { fn = "grantRandom", services = { "LimitedService" } },
}

--- Limited-Paket: Ende des Angebots (Countdown). Vom Nutzer bestätigt 18.12.2026: 1. Januar 2027.
ShopPacks.limitedEndsAt = "2027-01-01T00:00:00Z"

local packs: { PackDef } = {
	{
		id = "Starter",
		productKey = "StarterPack",
		title = "Starter Pack",
		subtitle = "The best start into prehistory!",
		once = true,
		minBattles = 1,
		badges = { "LIMITED 1×", "×3 VALUE" },
		theme = "sky",
		icon = "gift",
		featured = true,
		order = 10,
		contents = {
			{ kind = "passEgg", egg = "Hybrid", count = 1 },
			{ kind = "potion", id = "LuckPotion", seconds = 900, count = 3 },
			{ kind = "fossils", amount = 200 },
			{ kind = "coinBoost", seconds = 3600 },
		},
	},
	{
		id = "Limited",
		productKey = "LimitedPack",
		title = "Limited Dino Pack",
		subtitle = "One guaranteed Limited dino!",
		endsAt = ShopPacks.limitedEndsAt,
		badges = { "LIMITED" },
		theme = "amber",
		icon = "limitedStar",
		featured = true,
		order = 20,
		contents = {
			{ kind = "limitedDino", count = 1 },
			{ kind = "passEgg", egg = "Special", count = 2 },
			{ kind = "frame", frame = "Limited" },
		},
	},
	{
		id = "Age",
		productKey = "AgePack",
		title = "Era Pack",
		subtitle = "Only 24 h after a new era!",
		window = { after = "age", seconds = 24 * 3600 },
		badges = { "LIMITED 24 H" },
		theme = "teal",
		icon = "egg",
		eggModels = { "Coin" },
		featured = true,
		order = 30,
		contents = {
			{ kind = "passEgg", egg = "Coin", count = 5 },
			{ kind = "potion", id = "LuckPotionX5", seconds = 900, count = 1 },
			{ kind = "fossils", amount = 1000 },
		},
	},
	{
		id = "Rebirth",
		productKey = "RebirthPack",
		title = "Rebirth Pack",
		subtitle = "Only 1 h after your rebirth!",
		window = { after = "rebirth", seconds = 3600 },
		badges = { "LIMITED 1 H" },
		theme = "rebirth",
		icon = "rebirth",
		featured = true,
		order = 40,
		contents = {
			{ kind = "coins", amount = 50000000 },
			{ kind = "coinBoost", seconds = 3600 },
			{ kind = "potion", id = "LuckPotionX5", seconds = 900, count = 1 },
		},
	},
	{
		id = "SecretHunter",
		productKey = "SecretHunterPack",
		title = "Secret Hunter Pack",
		subtitle = "Hunt the most secret dinos!",
		badges = { "POPULAR" },
		theme = "night",
		icon = "special",
		featured = true,
		order = 50,
		contents = {
			{ kind = "secretEggs", count = 10, mixed = true }, -- 21.12.2026: 2 von jedem der 5 Secret-Eier
			{ kind = "potion", id = "LuckPotionX10", seconds = 1800, count = 1 },
		},
	},
	{
		id = "Skeleton",
		productKey = "SkeletonPack",
		title = "Skeleton Pack",
		subtitle = "Strong bones forever!",
		once = true,
		badges = { "LIMITED 1×" },
		theme = "bone",
		icon = "fossilSkull", -- bleibt auch in der Drachenwelt ein Schädel
		featured = true,
		order = 60,
		contents = {
			-- 22.12.2026: vorher 3 Skelett-Eier. Die gibt es im Spiel nicht, darum stand das Paket immer auf "SOON".
			{ kind = "secretEggs", count = 5, mixed = true }, -- je 1 von jedem der 5 Secret-Eier
			{ kind = "perk", perk = "DoubleFossils" },
			{ kind = "frame", frame = "Skelett" },
		},
	},
	{
		id = "Season",
		productKey = "SeasonPack",
		title = "Season Pack",
		subtitle = "Premium pass + 10 levels right away",
		priceWas = 889, -- einzeln: 499 (Premium) + 10 × 39 (Stufe)
		badges = { "LIMITED" }, -- gilt nur für die laufende Saison (Kalendermonat)
		theme = "violet",
		icon = "season",
		featured = true,
		order = 70,
		contents = {
			{ kind = "seasonPremium" },
			{ kind = "seasonTiers", count = 10 },
			{ kind = "frame", frame = "Season" },
		},
	},
	{
		id = "Meteor",
		productKey = "MeteorPack",
		title = "Meteor Pack",
		subtitle = "Double crater loot forever!",
		once = true,
		badges = { "LIMITED 1×" },
		theme = "lava",
		icon = "meteor",
		featured = true,
		order = 80,
		contents = {
			{ kind = "perk", perk = "MeteorLoot2x" },
			{ kind = "potion", id = "LuckPotion", seconds = 900, count = 1 },
		},
	},
	{
		id = "Turbo",
		productKey = "TurboPack",
		title = "Turbo Pack",
		subtitle = "Triple, Auto and Fast Open forever",
		priceWas = 847, -- einzeln: 399 + 249 + 199 (Gamepässe)
		once = true,
		badges = { "LIMITED 1×" },
		theme = "sun",
		icon = "turbo",
		featured = true,
		order = 90,
		contents = {
			{ kind = "perk", perk = "TripleOpen" },
			{ kind = "perk", perk = "AutoOpen" },
			{ kind = "perk", perk = "FastOpen" },
		},
	},
	-- Weihnachts-Rahmen für Robux (21.12.2026): nicht featured, steht nur im Fenster "Christmas". Für Geschenke: Config/Christmas.
	{
		id = "ChristmasFrame",
		productKey = "ChristmasFrame",
		title = "Christmas Frame",
		once = true,
		endsAt = "2027-01-11T00:00:00Z",
		theme = "lava",
		icon = "gift",
		order = 900,
		contents = { { kind = "frame", frame = "Christmas" } },
	},
	-- Santa-Schlitten für Robux (21.12.2026): nicht featured, steht nur im Fenster "Christmas".
	{
		id = "SantaSleigh",
		productKey = "SantaSleigh",
		title = "Santa's Sleigh",
		once = true,
		endsAt = "2027-01-11T00:00:00Z",
		theme = "lava",
		icon = "gift",
		order = 901,
		contents = { { kind = "christmas", item = "Sleigh" } },
	},
	{
		id = "XmasDragonSleigh",
		productKey = "XmasDragonSleigh",
		title = "Dragon Sleigh",
		once = true,
		endsAt = "2027-01-11T00:00:00Z",
		theme = "lava",
		icon = "gift",
		order = 902,
		contents = { { kind = "christmas", item = "DragonSleigh" } },
	},
	-- Einzel-Eier (Reiter "Eier"): Secret-Ei 1× / 3× / 10× (Preise vom Nutzer 21.12.2026: 99 / 249 / 799,
	-- Config.SecretEggs.products). Welches der 5 Secret-Eier: jedes Ei hat im Shop eigene Kauf-Knöpfe (Monetization.SetSecretChoice direkt vor dem Kauf).
	{
		id = "SecretEgg1",
		productKey = "SecretEgg1",
		title = "Secret Egg",
		theme = "night",
		icon = "eggGolden",
		order = 10,
		contents = { { kind = "secretEggs", count = 1 } },
	},
	{
		id = "SecretEgg3",
		productKey = "SecretEgg3",
		title = "3 Secret Eggs",
		priceWas = 297, -- einzeln: 3 × 99
		theme = "night",
		icon = "eggRare",
		order = 15,
		contents = { { kind = "secretEggs", count = 3 } },
	},
	{
		id = "SecretEgg10",
		productKey = "SecretEgg10",
		title = "10 Secret Eggs",
		priceWas = 990, -- einzeln: 10 × 99
		theme = "night",
		icon = "eggHatch",
		order = 20,
		contents = { { kind = "secretEggs", count = 10 } },
	},
}

ShopPacks.list = packs
ShopPacks.byId = {} :: { [string]: PackDef }
ShopPacks.byProduct = {} :: { [string]: PackDef }
for _, pack in packs do
	ShopPacks.byId[pack.id] = pack
	ShopPacks.byProduct[pack.productKey] = pack
end

--- Inhalte mit Zufall (Chancen-Anzeige und PolicyService-Sperre nötig).
ShopPacks.randomKinds = { passEgg = true, limitedDino = true, secretEggs = true, skeletonEggs = true }

function ShopPacks.hasRandom(pack: PackDef?): boolean
	if pack == nil then
		return false
	end
	for _, c in pack.contents do
		if ShopPacks.randomKinds[c.kind] then
			return true
		end
	end
	return false
end

--- Faktor-Text: 2 -> "×2".
local function mult(n: number): string
	return "×" .. tostring(n)
end

local function minutesText(seconds: number): string
	if seconds >= 3600 and seconds % 3600 == 0 then
		return `{seconds // 3600} h`
	end
	return `{math.floor(seconds / 60)} min`
end
ShopPacks.durationText = minutesText

local POTION_MULT = { LuckPotion = 2, LuckPotionX5 = 5, LuckPotionX10 = 10 }
ShopPacks.potionMultiplier = POTION_MULT

local function fmtInt(n: number): string
	local text = tostring(math.floor(n))
	local out = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1'")))
	return (string.gsub(out, "^(-?)'", "%1"))
end

local function short(n: number): string
	if n >= 1e6 and n % 1e6 == 0 then
		return `{n // 1e6}M`
	end
	return fmtInt(n)
end

local PERK_ICONS: { [string]: string } = {
	MeteorLoot2x = "meteor",
	DoubleFossils = "currency",
	TripleOpen = "tripleOpen",
	AutoOpen = "timer",
	FastOpen = "boost",
}

--- Anzeige eines Inhalts: (Zeile kurz, Icon-Name). Für Shop-Kästchen und Meldungen.
function ShopPacks.describe(c: Content): (string, string)
	local k = c.kind
	if k == "passEgg" then
		local name = if c.egg == "Hybrid" then "Hybrid Egg" elseif c.egg == "Coin" then "Coin Egg (highest)" else "Special Egg"
		return `{c.count or 1}× {name}`, if c.egg == "Hybrid" then "hybrid" else "egg"
	elseif k == "potion" then
		local m = POTION_MULT[c.id]
		local name = if m then `Luck potion {mult(m)}` else (ShopPacks.potionNames[c.id] or "Potion")
		return `{c.count or 1}× {name} ({minutesText(c.seconds)})`, if m == 10 then "luckPotion10" elseif m == 5 then "luckPotion5" else "luckPotion"
	elseif k == "fossils" then
		return `{fmtInt(c.amount)} fossils`, "currency"
	elseif k == "coins" then
		return `{short(c.amount)} coins`, "coins"
	elseif k == "coinBoost" then
		return `{minutesText(c.seconds)} 2× coins`, "moneyBag"
	elseif k == "perk" then
		return `{ShopPacks.perkNames[c.perk] or c.perk} forever`, PERK_ICONS[c.perk] or "star"
	elseif k == "frame" then
		return ShopPacks.frameNames[c.frame] or "Card frame", "premiumPass"
	elseif k == "christmas" then
		return if c.item == "Sleigh" then "Santa's Sleigh" else "Dragon Sleigh", "gift"
	elseif k == "limitedDino" then
		return "1 guaranteed Limited dino", "limitedStar"
	elseif k == "secretEggs" then
		return if c.mixed then `{c.count or 1}× Secret Egg (all 5 kinds)` else `{c.count or 1}× Secret Egg`, "eggGolden"
	elseif k == "skeletonEggs" then
		return `{c.count or 1}× Skeleton Egg`, "eggRare"
	elseif k == "seasonPremium" then
		return "Season Pass Premium", "premiumPass"
	elseif k == "seasonTiers" then
		return `{c.count or 1} levels right away`, "skip"
	end
	return tostring(k), "gift"
end

--- Schlüssel eines Trank-Vorrats (Trank-ID + Wirkzeit).
function ShopPacks.bagKey(id: string, seconds: number): string
	return `{id}@{math.floor(seconds)}`
end

function ShopPacks.parseBagKey(key: string): (string?, number?)
	local id, s = string.match(key, "^([%w_]+)@(%d+)$")
	return id, tonumber(s)
end

--- Name eines Vorrats-Tranks ("Glückstrank ×5 · 15 Min.").
function ShopPacks.bagName(id: string, seconds: number): string
	local m = POTION_MULT[id]
	local base = if m then `Luck potion {mult(m)}` else (ShopPacks.potionNames[id] or id)
	return `{base} · {minutesText(seconds)}`
end

--[[
	Shop-Reiter (links, Reihenfolge). section = welche Angebote:
	  featured  alle Pakete (packs mit featured = true) als grosse Karten
	  tab       Produkte/Gamepässe mit diesem Config-`tab` (Monetization) als Raster-Karten
]]
ShopPacks.tabs = {
	{ id = "featured", text = "Packs", icon = "gift", color = "sky" },
	{ id = "passes", text = "Passes", icon = "premiumPass", color = "amber" },
	-- 22.12.2026 (Wunsch des Nutzers): Pakete, Pässe, Saison, Eier, dann alle anderen
	{ id = "season", text = "Season", icon = "season", color = "violet" },
	{ id = "eggs", text = "Eggs", icon = "eggRare", color = "night" },
	{ id = "potions", text = "Potions", icon = "luckPotion", color = "berry" },
	{ id = "fossils", text = "Fossils", icon = "currency", color = "clay" },
	{ id = "coins", text = "Coins", icon = "coins", color = "sun" }, -- 22.12.2026: Münz-Pakete, unter den Fossilien (Wunsch des Nutzers)
	{ id = "server", text = "Server Luck", icon = "luckBoost", color = "teal" },
}

--- Alte Reiter-IDs, mit denen andere Fenster den Shop öffnen -> neuer Reiter.
ShopPacks.tabAliases = {
	bundles = "featured",
	starter = "featured",
	packs = "featured",
	limited = "featured",
	boosts = "potions",
	luck = "potions",
	currency = "fossils",
	slots = "passes",
	eier = "eggs",
	seasonPass = "season",
}

--- Farb-Themen der Karten (Urzeit-Look): Grund oben/unten, Rand, Akzent.
ShopPacks.themes = { -- 18.12.2026: heller (Wunsch des Nutzers: "viel zu dunkel")
	fern = { top = Color3.fromRGB(130, 214, 96), bottom = Color3.fromRGB(70, 160, 62), edge = Color3.fromRGB(40, 100, 40), accent = Color3.fromRGB(224, 255, 150) },
	jungle = { top = Color3.fromRGB(96, 214, 160), bottom = Color3.fromRGB(44, 150, 112), edge = Color3.fromRGB(24, 96, 72), accent = Color3.fromRGB(190, 255, 220) },
	amber = { top = Color3.fromRGB(255, 196, 80), bottom = Color3.fromRGB(226, 130, 34), edge = Color3.fromRGB(140, 74, 18), accent = Color3.fromRGB(255, 238, 160) },
	bone = { top = Color3.fromRGB(236, 222, 190), bottom = Color3.fromRGB(176, 152, 116), edge = Color3.fromRGB(110, 90, 62), accent = Color3.fromRGB(255, 250, 232) },
	violet = { top = Color3.fromRGB(190, 140, 250), bottom = Color3.fromRGB(124, 76, 200), edge = Color3.fromRGB(76, 40, 130), accent = Color3.fromRGB(240, 214, 255) },
	night = { top = Color3.fromRGB(110, 150, 250), bottom = Color3.fromRGB(64, 84, 190), edge = Color3.fromRGB(36, 44, 120), accent = Color3.fromRGB(210, 232, 255) },
	lava = { top = Color3.fromRGB(255, 130, 70), bottom = Color3.fromRGB(200, 66, 34), edge = Color3.fromRGB(120, 34, 18), accent = Color3.fromRGB(255, 214, 130) },
	-- 19.12.2026: Pakete nicht mehr grün (Wunsch des Nutzers), jedes Paket mit eigener Farbe
	sky = { top = Color3.fromRGB(98, 196, 255), bottom = Color3.fromRGB(34, 118, 220), edge = Color3.fromRGB(18, 66, 140), accent = Color3.fromRGB(204, 240, 255) },
	rebirth = { top = Color3.fromRGB(190, 92, 255), bottom = Color3.fromRGB(24, 160, 206), edge = Color3.fromRGB(58, 28, 130), accent = Color3.fromRGB(255, 226, 120) }, -- Farben des Rebirth-Icons
	clay = { top = Color3.fromRGB(255, 146, 92), bottom = Color3.fromRGB(196, 70, 46), edge = Color3.fromRGB(118, 36, 24), accent = Color3.fromRGB(255, 224, 188) },
	berry = { top = Color3.fromRGB(255, 138, 190), bottom = Color3.fromRGB(206, 56, 128), edge = Color3.fromRGB(124, 26, 76), accent = Color3.fromRGB(255, 220, 238) },
	sun = { top = Color3.fromRGB(255, 222, 84), bottom = Color3.fromRGB(240, 158, 24), edge = Color3.fromRGB(146, 88, 10), accent = Color3.fromRGB(255, 248, 190) },
	teal = { top = Color3.fromRGB(90, 214, 220), bottom = Color3.fromRGB(36, 146, 170), edge = Color3.fromRGB(20, 90, 110), accent = Color3.fromRGB(190, 255, 250) },
}

--- Angebote, die im neuen Shop NICHT mehr stehen (Liste des Nutzers 18.12.2026). Sie bleiben in Config/Monetization,
--- damit alte Käufe (ProcessReceipt) weiter gutgeschrieben werden. Wieder zeigen: Eintrag hier löschen.
ShopPacks.hidden = {
	LuckPotion30 = true,
	MaxLuck10 = true,
	RebirthSkip = true,
	ServerLuck5x = true,
	MeteorNuke = true,
	FossilsGiant = true,
	-- nicht auf der Liste des Nutzers (18.12.2026); Config bleibt für alte Käufe
	FossilEgg1 = true,
	FossilEgg3 = true,
	FossilEgg10 = true,
	LimitedEgg1 = true,
	LimitedEgg3 = true,
	LimitedEgg10 = true,
	AdvancedPack = true,
	PremiumPack = true,
	-- 20.12.2026 (Wunsch des Nutzers): gestrichen. Inventarplätze gibt es jetzt als Produkt InventoryPlus.
	InventorySlots = true,
	CompanionSlots5 = true,
	CompanionSlots10 = true,
	CompanionSlots20 = true,
	PlaytimeDouble = true,
	RebirthDiscount = true,
}

--- Schilder auf Raster-Karten (Produkt-/Pass-Schlüssel -> Text).
ShopPacks.cardBadges = {
	Luck3x = "POPULAR",
	VipLounge = "VIP",
	LuckPotion5x15 = "POPULAR",
	LuckPotion10x15 = "BEST VALUE",
	FossilsLarge = "POPULAR",
	FossilsHuge = "BEST VALUE",
	CoinsLarge = "POPULAR",
	CoinsHuge = "BEST VALUE",
	ServerLuck2x = "FOR EVERYONE",
	SeasonPassPremium = "POPULAR",
}

--- Reiter-Inhalt: Config/Monetization `tab` -> Shop-Reiter.
ShopPacks.tabOfConfig = {
	passes = "passes",
	boosts = "potions",
	server = "server",
	currency = "fossils",
	coins = "coins",
	eggs = "eggs",
	seasonPass = "season",
}

return ShopPacks
