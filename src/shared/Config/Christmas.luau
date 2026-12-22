--!strict
--[[
	Christmas.luau – Weihnachts-Event zum Release (21.12.2026, Wunsch des Nutzers). Eine Datei für alle Teile des Events.
	NICHT in Config/init eingetragen, direkt laden.

	Schalter: enabled = false nimmt das ganze Event aus dem Spiel. Sonst läuft es von startAt bis endAt (Unix-Sekunden, UTC).
	startAt = 0: ab sofort, also ab der Veröffentlichung. In Studio läuft es immer (zum Testen). Der Server setzt Workspace-Attribut "ChristmasActive"
	(ChristmasService); Clients und Karte richten sich NUR danach (Christmas.isActive()).

	Spielstand: profile.extra.Christmas = { year, presents, total, owned = { [id] = true }, eggs, eggsDragon, daily = { day, count } }.
	Gekauftes (owned, Dinos) bleibt nach dem Event, nur Shop, Ei, Boss und Lobby gehen weg.
	Spieler-Attribute (Server): "Presents" = Guthaben, "Xmas_<id>" = true für gekaufte Dinge (Schlitten usw.).
	Entwürfe (vom Nutzer abgenommen): docs/weihnachten/v2_*.png im Projektordner.
]]

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Christmas = {}

Christmas.enabled = true
Christmas.year = 2026
Christmas.startAt = 1798214400 -- 25.12.2026 16:00 UTC (17:00 Schweizer Zeit); gleich wie das Event bei Roblox
Christmas.endAt = 1799625600 -- 11.01.2027 00:00 UTC (letzter Tag: 10. Januar)
Christmas.activeAttribute = "ChristmasActive"
Christmas.presentsAttribute = "Presents"
Christmas.ownedPrefix = "Xmas_"

--- Zeitplan (Server). Clients nehmen Christmas.isActive().
function Christmas.scheduled(now: number?): boolean
	local t = now or os.time()
	return Christmas.enabled and (t >= Christmas.startAt or RunService:IsStudio()) and t < Christmas.endAt
end

--- Läuft das Event gerade? (Workspace-Attribut vom Server)
function Christmas.isActive(): boolean
	return Workspace:GetAttribute(Christmas.activeAttribute) == true
end

---------------------------------------------------------------------------
-- Währung und Einsammeln
---------------------------------------------------------------------------
Christmas.currency = { name = "Presents", single = "Present", emoji = "🎁" }

--- Geschenke fallen am Fallschirm auf alle Lobbys. Dauernd, aber nicht zu oft (Wunsch des Nutzers).
--- 21.12.2026 (Wunsch des Nutzers): etwa 20 Geschenke pro Minute und Spieler. Ein Paket enthält im Schnitt 3,74,
--- alle 11 Sekunden eines je Spieler = 20,4 pro Minute.
Christmas.drops = {
	--- Sekunden zwischen zwei Geschenken je Spieler in dieser Lobby (2 Spieler = doppelt so oft).
	secondsPerPlayer = 11,
	minSeconds = 0.9,
	--- 22.12.2026 (Wunsch des Nutzers: "ein bisschen mehr herunterfallen, passiv"): dazu fallen zwischen den Flügen einzelne
	--- Geschenke direkt vom Himmel, alle 16 Sekunden eines je Spieler = 14 pro Minute. Zusammen rund 34 pro Minute.
	passiveSecondsPerPlayer = 16,
	passiveMinSeconds = 1.6,
	passiveHeight = 58,
	--- höchstens so viele liegen gleichzeitig in einer Lobby
	maxPerAge = 40,
	fallSeconds = 6,
	fallSecondsSea = 9, -- unter Wasser sinken sie langsamer
	lingerSeconds = 75,
	--- Santas Schlitten bringt sie: so oft fliegt er über jede Lobby mit Spielern (Start bis Start), so lange dauert ein Flug.
	flightEvery = 26,
	flightSeconds = 20,
	collectRadius = 6,
	--- Inhalt eines Pakets: { Anzahl, Gewicht }. Das goldene ist selten.
	values = { { amount = 2, weight = 50 }, { amount = 3, weight = 28 }, { amount = 5, weight = 18 }, { amount = 25, weight = 4, golden = true } },
}

---------------------------------------------------------------------------
-- Weihnachts-Ei (feste Chancen, im Shop sichtbar). Summe = 100
---------------------------------------------------------------------------
Christmas.egg = {
	id = "Christmas",
	displayName = "Christmas Egg",
	model = "Christmas", -- Schale: Shared/Modules/SecretEgg-Art, siehe DrawService.grantChristmasEggs
	--- strength = Herkunfts-Ei (Stärke): "highest" = Spezial-Ei des höchsten offenen Zeitalters, sonst feste Ei-Id
	dinos = {
		{ id = "XmasRaptor", name = "Gingerbread Raptor", rarity = "Epic", percent = 42, strength = "highest" },
		{ id = "XmasAnky", name = "Snowman Ankylosaurus", rarity = "Epic", percent = 32, strength = "highest" },
		{ id = "XmasLongneck", name = "Snowman Longneck", rarity = "Legendary", percent = 17, strength = "highest" },
		{ id = "XmasTrike", name = "Icicle Triceratops", rarity = "Mythic", percent = 7.5, strength = "highest" },
		{ id = "SantaRex", name = "Santa Rex", rarity = "Secret", percent = 1.5, strength = "highest" },
	},
}

--- 22.12.2026 (Wunsch des Nutzers): eigenes Weihnachts-Ei der Drachenwelt mit 5 Limited-Drachen, gleiche Form, gleiche Chancen,
--- gleicher Preis. Werte und Angriffe der Drachen: Config/Dragons.extraSlots (kind "Christmas"). Jedes Ei gibt nur, was zu seiner
--- Welt gehört. Welches Ei es ist, entscheidet immer der Server nach der Welt des Spielers.
Christmas.dragonEgg = {
	id = "ChristmasDragon",
	displayName = "Christmas Dragon Egg",
	model = "ChristmasDragon",
	dinos = {
		{ id = "XmasDragonGinger", name = "Gingerbread Dragon", rarity = "Epic", percent = 42, strength = "highest" },
		{ id = "XmasDragonSnow", name = "Snowman Dragon", rarity = "Epic", percent = 32, strength = "highest" },
		{ id = "XmasDragonCandy", name = "Candy Cane Dragon", rarity = "Legendary", percent = 17, strength = "highest" },
		{ id = "XmasDragonIce", name = "Icicle Dragon", rarity = "Mythic", percent = 7.5, strength = "highest" },
		{ id = "XmasDragonKrampus", name = "Krampus Dragon", rarity = "Secret", percent = 1.5, strength = "highest" },
	},
}

--- world = "dino" | "dragon" (Config/ChristmasRides.worldOf)
function Christmas.eggFor(world: string?): any
	return if world == "dragon" then Christmas.dragonEgg else Christmas.egg
end

--- Text der Shop-Karte je Welt (der Eintrag "Egg" in Christmas.shop gilt für beide Eier)
function Christmas.eggText(world: string?): string
	return if world == "dragon" then "5 limited dragons. Secret: Krampus Dragon!" else "5 limited dinos. Secret: Santa Rex!"
end

--- 21.12.2026 (Wunsch des Nutzers): Alle fünf Weihnachts-Dinos wachsen mit. Ihr Herkunfts-Ei (Stärke) ist immer das
--- Spezial-Ei des höchsten offenen Zeitalters. Der Spielstand stellt es nach (Server/Data: ProfileOps, Migrations).
Christmas.growing = {} :: { [string]: boolean }
for _, entry in Christmas.egg.dinos do
	Christmas.growing[entry.id] = true
end
--- 22.12.2026: die Weihnachts-Drachen wachsen gleich mit, nach dem Fortschritt der Drachenwelt
local growingDragon: { [string]: boolean } = {}
for _, entry in Christmas.dragonEgg.dinos do
	Christmas.growing[entry.id] = true
	growingDragon[entry.id] = true
end
Christmas.growText = "Grows with you: stronger in every new world!"

--- 22.12.2026 (Wunsch des Nutzers): der Gratis-Dino (Config/FreeDino) wächst auch mit. Nur das geschenkte Exemplar, erkennbar
--- an seinem Feld egg = "Grow_<Zeitalter>" (Config/Eggs.growAge), kein anderer Giganotosaurus.
local GROW_MARK = "Grow_"
local function marked(dino: any): boolean
	return type(dino.egg) == "string" and string.sub(dino.egg, 1, #GROW_MARK) == GROW_MARK
end

--- Wächst dieses Exemplar mit?
function Christmas.isGrowing(dino: any): boolean
	return type(dino) == "table" and (Christmas.growing[dino.dinoId] == true or marked(dino))
end

--- Setzt eggId ("<Zeitalter>_7") bei allen mitwachsenden Dinos einer Dino-Liste. Rückgabe: Anzahl geänderter Dinos.
--- dragonEggId = dasselbe für die Weihnachts-Drachen (höchste offene Drachen-Insel); nil lässt sie, wie sie sind.
function Christmas.growDinos(dinos: any, eggId: string, dragonEggId: string?): number
	local changed = 0
	local mark = GROW_MARK .. (string.match(eggId, "^(%a+)_") or "Trias")
	for _, dino in dinos do
		if type(dino) == "table" then
			local want = if growingDragon[dino.dinoId] then dragonEggId or dino.egg
				elseif Christmas.growing[dino.dinoId] then eggId
				elseif marked(dino) then mark
				else dino.egg
			if dino.egg ~= want then
				dino.egg = want
				changed += 1
			end
		end
	end
	return changed
end

--- roll in [0, 1) -> Eintrag aus egg.dinos (egg fehlt = Ei der Dino-Welt)
function Christmas.rollEgg(roll: number, egg: any?): any
	local dinos = (egg or Christmas.egg).dinos
	local x = math.clamp(roll, 0, 0.999999) * 100
	for i = #dinos, 1, -1 do
		local entry = dinos[i]
		x -= entry.percent
		if x < 0 then
			return entry
		end
	end
	return dinos[1]
end

---------------------------------------------------------------------------
-- Shop: alles für Geschenke. once = nur einmal kaufbar, bleibt für immer. price 0 = gratis abholen.
-- kind "robux" = nur für Robux (productKey in Config/Monetization), nie für Geschenke.
-- Nichts hier gibt mehr Geschenke (Wunsch des Nutzers). world = "dino" | "dragon": nur im Shop dieser Welt, sonst überall.
---------------------------------------------------------------------------
Christmas.shop = {
	{ id = "Egg", kind = "egg", price = 150, name = "Christmas Egg", text = "5 limited dinos. Secret: Santa Rex!" },
	{ id = "Luck", kind = "rewards", price = 60, name = "Luck Potion", text = "2x Luck for 15 min",
		rewards = { { kind = "Potion", potionId = "LuckPotion", seconds = 900 } } },
	{ id = "Money", kind = "rewards", price = 50, name = "Money Potion", text = "20 min",
		rewards = { { kind = "Potion", potionId = "CoinPotion", seconds = 1200 } } },
	{ id = "Bone", kind = "rewards", price = 50, name = "Bone Potion", text = "20 min",
		rewards = { { kind = "Potion", potionId = "BonePotion", seconds = 1200 } } },
	{ id = "Trail", kind = "item", once = true, price = 1200, name = "Christmas Trail", text = "Snowflakes and lights behind all your dinos." },
	{ id = "Frame", kind = "frame", once = true, price = 1500, frame = "Christmas", name = "Christmas Frame", text = "A snowy frame for all your cards." },
	{ id = "Reindeer", kind = "item", once = true, price = 0, name = "Reindeer Raptor", text = "Ride your own raptor. Free for everyone!" },
	--- 21.12.2026 (Wunsch des Nutzers): der Schlitten kostet 199 Robux (vorher 6000 Geschenke), 4 Rentier-Raptoren ziehen ihn.
	{ id = "Sleigh", kind = "robux", once = true, priceRobux = 199, productKey = "SantaSleigh", name = "Santa's Sleigh", text = "Pulled by 4 reindeer raptors. The fastest ride on the map!", world = "dino" },
	--- 21.12.2026 (Wunsch des Nutzers): nur im Shop der Drachenwelt (dort statt Sleigh), wird von einem Drachen gezogen und
	--- fliegt leicht über dem Boden. Nur für Robux, kein Preis in Geschenken (Kauf: MonetizationService -> ChristmasService.grantItem).
	{ id = "DragonSleigh", kind = "robux", once = true, priceRobux = 299, productKey = "XmasDragonSleigh", productId = 3749630972, name = "Dragon Sleigh", text = "Pulled by two dragons. Fly over the islands!", world = "dragon" },
}
Christmas.shopById = {} :: { [string]: any }
for _, item in Christmas.shop do
	Christmas.shopById[item.id] = item
end

---------------------------------------------------------------------------
-- Tägliches Geschenk unter dem Baum: 7 Tage, danach von vorn. Ein verpasster Tag setzt nichts zurück.
---------------------------------------------------------------------------
Christmas.daily = {
	{ text = "100 presents + 2x Luck 15 min", presents = 100, rewards = { { kind = "Potion", potionId = "LuckPotion", seconds = 900 } } },
	-- 21.12.2026 (Wunsch des Nutzers): 1'000 Fossilien dazu; die genaue Münz-Menge nennt der Server beim Abholen
	{ text = "150 presents + 7,500 or more coins + 1,000 fossils", presents = 150, rewards = { { kind = "Coins", amount = 7500, petSeconds = 1200 }, { kind = "Currency", amount = 1000 } } },
	{ text = "200 presents + Money Potion 30 min", presents = 200, rewards = { { kind = "Potion", potionId = "CoinPotion", seconds = 1800 } } },
	{ text = "1 Christmas Egg", presents = 0, eggs = 1 },
	{ text = "300 presents + 2x Luck 60 min", presents = 300, rewards = { { kind = "Potion", potionId = "LuckPotion", seconds = 3600 } } },
	{ text = "400 presents + 5,000 fossils", presents = 400, rewards = { { kind = "Currency", amount = 5000 } } }, -- 21.12.2026 (Wunsch des Nutzers): vorher 150
	{ text = "700 presents + 3 Christmas Eggs", presents = 700, eggs = 3, big = true },
}

---------------------------------------------------------------------------
-- Boss (ChristmasBossService). Kommt alle 10 Minuten (21.12.2026, Wunsch des Nutzers), der ganze Server kämpft zusammen.
---------------------------------------------------------------------------
Christmas.boss = {
	id = "SantaClausRex",
	name = "Santa Claus Rex",
	intervalSeconds = 600,
	firstDelaySeconds = 240,
	joinSeconds = 60,
	rewardPresents = 100, -- je Spieler und Sieg
	losePresents = 50, -- bei einer Niederlage
}
-- 22.12.2026 (Wunsch des Nutzers): zweiter Boss aus der Drachenwelt, gleich schwer, gleiche Zeiten und Geschenke. Die
-- Ansage gibt es in beiden Welten, betreten nur in der eigenen (Santa mit Dinos, Krampus mit Drachen). Kommt genau in der Mitte zwischen zwei Santa-Bossen (halber Abstand später).
Christmas.dragonBoss = {
	id = "KrampusDragon",
	name = "Krampus Dragon King",
	intervalSeconds = Christmas.boss.intervalSeconds,
	firstDelaySeconds = Christmas.boss.firstDelaySeconds + Christmas.boss.intervalSeconds / 2,
	joinSeconds = Christmas.boss.joinSeconds,
	rewardPresents = Christmas.boss.rewardPresents,
	losePresents = Christmas.boss.losePresents,
}
Christmas.bosses = { dino = Christmas.boss, dragon = Christmas.dragonBoss }

Christmas.code = { code = "XMAS", presents = 300 } -- Inhalt steht in CodesService.List

Christmas.texts = {
	notActive = "The Christmas event is over.",
	notEnough = "You need {missing} more presents. Collect them in the lobby!",
	collectHint = "Presents are falling from the sky! Walk over them to collect.",
	owned = "You already own this.",
	bought = "{name} unlocked!",
	inventoryFull = "Your inventory is full. Your egg opens when you have space.",
	eggNotReady = "The Christmas Egg is not ready yet.",
	dailyDone = "Come back tomorrow for your next gift!",
	failed = "That didn't work. Try again.",
	wait = "Please wait a moment.",
}

return Christmas
