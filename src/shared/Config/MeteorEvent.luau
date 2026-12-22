--!strict
--[[
	Config/MeteorEvent.luau – Meteoriten-Event (15.12.2026, Wunsch des Nutzers).

	Alle 30 Minuten schlagen Meteoriten in den Lobbys ein (jedes Zeitalter mit Spielern). Im Krater liegt EINE Beute:
	  - ein Ei (weiß / Gold / Shiny / Rainbow / Shadow / Neon / Galaxy): ein Dino aus dem BESTEN Ei, das der Spieler gerade
	    öffnen darf; weiß = normal gewürfelt, sonst feste Variante (Gold-Ei = Gold-Dino usw.),
	  - ein Trank: Glück (grün), Geld (gold, +20 % Münzen 10 Min.), Knochen (weiß-blau, +30 % Knochen 10 Min.),
	  - sehr selten ein Gamepass (für die Sitzung, wie die Spielzeit-Belohnung; sonst Ersatz in Knochen).
	Wer zuerst in den Krater läuft, bekommt es: Ei und Tränke wirken sofort (Ei-Enthüllung bzw. Trank aktiv), kein Knopf.
	Der Gamepass kommt später (Gewicht 0). Der Server entscheidet alles; der Client zeigt Meteor, Himmel, Krater und Meldungen.

	Nicht in Config/init.luau eingetragen: direkt laden.

	    local MeteorEvent = require(game.ReplicatedStorage.Shared.Config.MeteorEvent)
]]

local MeteorEvent = {}

MeteorEvent.enabled = true

--- Zeitplan (Sekunden). Erster Einschlag `firstDelaySeconds` nach Serverstart, danach alle `intervalSeconds`.
MeteorEvent.intervalSeconds = 30 * 60
MeteorEvent.firstDelaySeconds = 10 * 60
--- Im Studio (Test): 19.12.2026 (Wunsch des Nutzers: alle 30 Minuten) gleich wie im echten Spiel; vorher 5 Min. und erster
--- Einschlag nach 45 s. Von Hand auslösen: MeteorEventService.trigger().
MeteorEvent.studioIntervalSeconds = MeteorEvent.intervalSeconds
MeteorEvent.studioFirstDelaySeconds = MeteorEvent.firstDelaySeconds

--- Ablauf (Umbau 15.12.2026, Wunsch des Nutzers): Vorwarnung `warnSeconds` (grosse Anzeige oben mit Countdown, der Himmel
--- wird sofort schwarz), dann regnet es `rainSeconds` lang ununterbrochen Meteoriten. Flugzeit eines Meteors: `fallSeconds`.
MeteorEvent.warnSeconds = 10
MeteorEvent.rainSeconds = 120
MeteorEvent.fallSeconds = 3
--- So lange bleiben Beute und Krater nach dem Ende des Regens liegen.
MeteorEvent.lingerSeconds = 45

--- Einsammelbare Meteoriten (mit Beute, nur auf dem Lobby-Platz) pro Event, nach Anzahl Spieler auf dem Server
--- (Wunsch des Nutzers: 1 Spieler 8, 10 Spieler 50, 20 Spieler 100). Dazwischen gerade Linie, darüber +5 pro Spieler.
--- Verteilt auf die Zeitalter-Lobbys nach Anzahl Spieler dort und gleichmässig über die `rainSeconds`.
MeteorEvent.lootByPlayers = { { 1, 8 }, { 10, 50 }, { 20, 100 } }
MeteorEvent.lootPerExtraPlayer = 5
--- Mindestens so viele Spieler im Zeitalter, sonst bekommt es keine Beute-Meteoriten.
MeteorEvent.minPlayersInAge = 1

--- Deko-Meteoriten (ohne Beute, nur Optik, auf jedem Client gleich dank gemeinsamem Zufalls-Seed): so viele während der
--- `rainSeconds`, Anteile nach Ort. near = Streifen direkt neben Lobby (mit Tribüne) und Arena, outside = weiter draussen
--- (Wald, Berge), edge = Rand der Lobby (Tribüne, Nischen, neben dem Platz), arena = in die Kampfarena.
--- 16.12.2026 (Wunsch des Nutzers): dichter und mehr, besonders neben Arena und Lobby (davor 240, 60/20/20 ohne near;
--- jetzt doppelt so viele, und fast die Hälfte fällt direkt neben Lobby und Arena).
MeteorEvent.decor = {
	count = 480,
	shares = { near = 0.45, outside = 0.25, edge = 0.15, arena = 0.15 },
	outsideMin = 170, -- Abstand (Studs) von der Lobby-Mitte
	outsideMax = 650,
	nearPad = 10, -- near: so weit (Studs) weg vom Rand von Lobby und Arena
	nearWidth = 120, -- near: so breit ist der Streifen daneben
	--- Deko-Krater verblassen so viele Sekunden nach dem Einschlag (0 = erst am Ende des Events).
	--- 22.12.2026 (Wunsch des Nutzers): ohne Beute direkt wieder weg, vorher 75. Nur Krater mit Beute bleiben liegen.
	craterSeconds = 1.2,
	--- Höchstens so viele Deko-Meteore gleichzeitig in der Luft (mehr werden ausgelassen). Handy (Touch) weniger.
	maxActive = 50,
	maxActiveTouch = 22,
}

--- 16.12.2026 (Wunsch des Nutzers): fallende Meteore leuchten. Ferne Meteore (weiter als `simpleDistance` Studs von der
--- Kamera) sind ein einfacher leuchtender Kern mit Hof und Leuchtspur; deren Teile werden wiederverwendet (Handy).
MeteorEvent.glow = {
	shineTransparency = 0.5, -- heller Glut-Schein direkt um den Brocken (0 = deckend, 1 = aus)
	haloTransparency = 0.72, -- weicher Hof aussen herum
	lightBrightness = 4, -- Licht am Meteor (Beute-Meteor; Deko etwas schwächer)
	lightRange = 5, -- Reichweite = Grösse × das
	trailWidth = 0.6, -- Breite der Leuchtspur = Grösse × das × 2
	simpleDistance = 380,
}

--- 16.12.2026 (Wunsch des Nutzers): auch ausserhalb des Events fallen ab und zu leuchtende Deko-Meteore neben Lobby und
--- Arena (nur Optik, keine Beute, nie auf den Lobby-Platz, nie in die Arena). Kleine Krater, die schnell verblassen.
--- Auf allen Clients gleich (Zeitplan aus der Serverzeit). Während eines Events aus.
MeteorEvent.ambient = {
	enabled = true,
	perMinute = 8, -- so viele pro Minute
	shares = { near = 0.8, outside = 0.2 }, -- near/outside wie bei decor
	outsideMin = 170,
	outsideMax = 420,
	rockMin = 6, -- Grösse des Brockens (Studs)
	rockMax = 11,
	craterScale = 0.5, -- Krater × das (Deko-Krater-Grösse craterSize.decorMin..decorMax)
	craterSeconds = 1.2, -- danach verblasst der Krater (22.12.2026: vorher 6)
	showDistance = 900, -- weiter weg von der Kamera: nicht zeigen
}

--- Krater-Durchmesser (Studs): Beute-Krater und Deko-Krater (zufällig dazwischen).
MeteorEvent.craterSize = { loot = 30, decorMin = 18, decorMax = 40 }

--- Gegen Abräumen: jeder darf höchstens max(minPerPlayer, fairShare × Beute pro Spieler) Beuten pro Event holen, und so
--- lange wartet er zwischen zwei Beuten.
MeteorEvent.minPerPlayer = 4
MeteorEvent.fairShare = 2
MeteorEvent.playerCooldownSeconds = 1.5
--- Einsammeln durch Hineinlaufen: Abstand (Studs, waagrecht) zur Krater-Mitte und höchste Höhendifferenz (Springen zählt).
MeteorEvent.collectRadius = 9
MeteorEvent.collectHeight = 16

--- Wo Krater liegen dürfen (lokal im Zeitalter, Studs, Nullpunkt = Mitte Lobby-Platz). Rechteck des Platzes mit Rand;
--- Punkte zu nah an Stationen (Portal, Fusion, Tafeln …) werden verworfen.
MeteorEvent.area = {
	marginX = 18,
	marginZ = 12,
	stationClearance = 10,
	minCraterDistance = 14, -- wird kleiner, wenn viele Beuten in eine Lobby fallen
	attempts = 40, -- Versuche pro Krater
}

--- Gewichte der Beute (relativ). Gamepass sehr selten.
MeteorEvent.lootWeights = {
	Egg = 55,
	Luck = 15,
	Coins = 15,
	Bones = 12,
	Gamepass = 0, -- kommt später (Wunsch des Nutzers 15.12.2026): vorerst nie
}

--- Himmel (Client): wird mit der Vorwarnung in `darkenSeconds` schwarz, bleibt so bis zum Ende des Regens und wird dann in
--- `fadeOutSeconds` wieder hell.
MeteorEvent.sky = { peak = 1, darkenSeconds = 1.2, fadeOutSeconds = 12 }

--- Gewichte der Ei-Art (Variante des Dinos). None = weißes Ei, normal gewürfelt.
--- 16.12.2026 (Wunsch des Nutzers): Gewichte = Chance PRO KRATER in Prozent (Ei-Anteil 55/97 = 56,7 %):
--- Gold 10 %, Shiny 7 %, Rainbow 5 %, Shadow 2 %, Neon 1 %, Galaxy 0,5 %, Rest weißes Ei 31,2 %.
--- Vorher None 40, Gold 24, Diamond 14, Rainbow 10, Shadow 6, Neon 4, Galaxy 2 (= 22,7/13,6/7,9/5,7/3,4/2,3/1,1 %).
--- 19.12.2026 (Wunsch des Nutzers: Rainbow, Shadow, Neon und Galaxy ein wenig weniger selten): rund ×1,5, das weisse Ei gibt
--- den Anteil ab. Vorher None 31,2, Rainbow 5, Shadow 2, Neon 1, Galaxy 0,5.
MeteorEvent.eggWeights = {
	None = 27.3,
	Gold = 10,
	Diamond = 7,
	Rainbow = 7,
	Shadow = 3,
	Neon = 1.6,
	Galaxy = 0.8,
}

--- Inhalt der Tränke (Format wie Config/PlaytimeRewards, PlaytimeService.grantRewards).
--- 16.12.2026 (Wunsch des Nutzers): Geld- und Knochen-Trank sind echte Zeit-Tränke wie der Glückstrank (Symbol und
--- Restzeit oben im HUD): Geld-Trank +20 % Münzen, Knochen-Trank +30 % Knochen, je 10 Min. (Config/IncomePotions).
--- Nochmal einsammeln verlängert die Zeit. Vorher sofortige Auszahlung: Coins 7'500 Münzen, Bones 100 Knochen.
MeteorEvent.rewards = {
	Luck = { kind = "Potion", seconds = 15 * 60 },
	Coins = { kind = "Potion", potionId = "CoinPotion", seconds = 10 * 60 },
	Bones = { kind = "Potion", potionId = "BonePotion", seconds = 10 * 60 },
}
--- Gamepass: Ersatz in Knochen, wenn der Spieler schon alle Plässe des Pools hat (Pool = PlaytimeRewards.sessionPass.pool).
MeteorEvent.gamepassFallbackAmount = 500

--- Meldungen (Deutsch). {name} = Spieler, {loot} = Beute, {seconds}.
MeteorEvent.texts = {
	warnTitle = "METEOR SHOWER!",
	warnSub = "Meteorites are about to fall. The first one in a crater gets the loot.",
	rainTitle = "METEOR SHOWER",
	rainSub = "Run to the craters on the plaza and grab the loot!",
	impactTitle = "Meteorites have hit!",
	impactSub = "Run to the craters and collect the loot.",
	collected = "{name} got {loot} out of the crater!",
	youGot = "You got {loot} out of the crater!",
	tooMany = "You already got enough loot this time.",
	tooFast = "One moment, not so fast.",
	inventoryFull = "Your inventory is full. Sell dinos or expand it, then grab the loot.",
	gone = "The loot is already gone.",
	failed = "Sorry, that didn't work. Try again.",
	prompt = "Einsammeln",
}

--- Namen der Beute für die Meldungen.
MeteorEvent.lootNames = {
	Egg_None = "a white egg",
	Egg_Gold = "a golden egg",
	Egg_Diamond = "a Shiny egg",
	Egg_Rainbow = "a Rainbow egg",
	Egg_Shadow = "a Shadow egg",
	Egg_Neon = "a Neon egg",
	Egg_Galaxy = "a Galaxy egg",
	Luck = "a luck potion",
	Coins = "a money potion",
	Bones = "a bone potion",
	Gamepass = "a game pass",
}
--- Diese Beuten werden allen Spielern gemeldet (die anderen nur dem Finder).
MeteorEvent.announceLoot = { Egg_Rainbow = true, Egg_Shadow = true, Egg_Neon = true, Egg_Galaxy = true, Gamepass = true }

--- Anzahl Beute-Meteoriten für `players` Spieler (lootByPlayers, gerade Linie dazwischen).
function MeteorEvent.lootCount(players: number): number
	local points = MeteorEvent.lootByPlayers
	if players <= points[1][1] then
		return points[1][2]
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if players <= b[1] then
			return math.floor(a[2] + (b[2] - a[2]) * (players - a[1]) / (b[1] - a[1]) + 0.5)
		end
	end
	local last = points[#points]
	return last[2] + (players - last[1]) * MeteorEvent.lootPerExtraPlayer
end

function MeteorEvent.fill(template: string, values: { [string]: any }?): string
	local result = template
	for key, value in values or {} do
		result = string.gsub(result, "{" .. key .. "}", tostring(value))
	end
	return result
end

return MeteorEvent
