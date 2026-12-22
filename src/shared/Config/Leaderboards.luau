--!strict
--[[
	Leaderboards.luau – Einstellungen der globalen Bestenlisten (Agent 23; vierte Liste "Rebirths" seit 07.12.2026;
	Welle B 08.12.2026: neun Listen, Wochen-Listen und Wochen-Belohnung "Wochen-Champion").

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel Welle 2). Laden mit:

	    local Leaderboards = require(game:GetService("ReplicatedStorage").Shared.Config.Leaderboards)

	Die Listen selbst liegen in OrderedDataStores (Name = storeName). ACHTUNG: Den storeName nach
	dem Start des Spiels NICHT mehr ändern (die Einträge liegen sonst unter dem alten Namen).
	Wer die Liste bewusst zurücksetzen will, erhöht das Suffix (_v1 -> _v2).

	Jede Liste gibt es zweimal (Welle B 08.12.2026):
	- Allzeit-Liste (storeName) für die Anzeige (Lobby-Tafeln, Menü).
	- Wochen-Liste (eigener OrderedDataStore pro Woche: weekly.storePrefix .. id .. "_" .. Wochennummer) für die
	  Belohnung. Montag 00:00 UTC beginnt eine neue, leere Liste. So haben neue Spieler jede Woche eine Chance.
	  Wie der Wochenwert entsteht, steht in `weekly` jeder Liste (siehe WeeklyMode).

	Die Formeln sind in docs/systeme/Leaderboards.md erklärt.
]]

local Rarities = require(script.Parent.Rarities)
local Variants = require(script.Parent.Variants)

-- 21.12.2026 (Wunsch des Nutzers): nur noch 4 Bestenlisten. Entfernt: WinRate, Battles, Packs, Collection, Level,
-- Rebirths (ihre Stores DinoLB_*_v1 bleiben unbenutzt liegen). Wins ist versteckt (hidden), wird aber weiter geschrieben.
export type BoardId = "Playtime" | "Coins" | "Rank1v1" | "RarestDino" | "Wins"

--[[
	Wochenwert einer Liste (Welle B 08.12.2026):
	  "delta"    Zuwachs seit Wochenbeginn (Allzeit-Wert minus Wert beim ersten Sehen in dieser Woche).
	  "peak"     Höchster "aktueller" Wert der Woche (z. B. bester Dino, der in dieser Woche im Besitz war).
	  "rate"     Siegquote nur aus den Kämpfen dieser Woche (mit winRate.minBattlesWeekly).
	  "current"  Der aktuelle Wert (wie die Allzeit-Liste, aber nur Spieler, die in dieser Woche gespielt haben).
]]
export type WeeklyMode = "delta" | "peak" | "rate" | "current"

export type BoardDef = {
	id: BoardId,
	displayName: string,
	description: string,
	--- Einheit hinter der Zahl (Anzeige), z. B. "Siege".
	unitLabel: string,
	--- Name des OrderedDataStores (Allzeit-Liste).
	storeName: string,
	--- Welle B 08.12.2026: wie der Wochenwert entsteht.
	weekly: WeeklyMode,
	--- Welle B 08.12.2026: Anzeige-Art für Clients. "number" = Zahl, "rarity" = Leaderboards.describeRarest(value)
	--- (Seltenheit und Variante als Text), "permille" = Promille (Leaderboards.formatPermille).
	format: string,
	--- 21.12.2026: kurze Zeile unter dem Titel auf den Tafeln.
	subtitle: string?,
	--- 21.12.2026: true = zählt nicht für den Wochen-Preis (Playtime: man könnte einfach herumstehen).
	noPrize: boolean?,
	--- 21.12.2026: true = nirgends im Spiel sichtbar, keine Wochen-Liste. Die Allzeit-Liste wird weiter geschrieben
	--- (Wins: Bestenliste auf der Roblox-Seite).
	hidden: boolean?,
}

local list: { BoardDef } = {
	{
		id = "Playtime",
		displayName = "Playtime",
		subtitle = "Total time played",
		description = "How long you have played in total. Time spent AFK doesn't count. No weekly prize on this board.",
		unitLabel = "Time",
		storeName = "DinoLB_Playtime_v1",
		weekly = "delta",
		format = "time",
		noPrize = true,
	},
	{
		id = "Wins",
		displayName = "Most Wins",
		description = "Battles won with a reward. Friendly battles, wins after the opponent gave up too early or was inactive, and wins over the daily limit don't count.",
		unitLabel = "Wins",
		storeName = "DinoLB_Wins_v1",
		hidden = true,
		weekly = "delta",
		format = "number",
	},
	-- Welle B 08.12.2026: seltenster Dino, der je besessen wurde (bleibt nach dem Rebirth).
	{
		id = "RarestDino",
		displayName = "Rarest Dino",
		subtitle = "Rarest dino ever owned",
		description = "The rarest dino you ever owned: what counts is the chance (1 in X) from rarity and variant, not power. For hybrids both parents count. Traded dinos don't count. Stays after a rebirth.",
		unitLabel = "Rarity",
		storeName = "DinoLB_RarestDino_v1",
		weekly = "peak",
		format = "rarity",
	},
	-- Welle B 08.12.2026: alle je verdienten Münzen (stats.coinsEarned). Ausgeben und Rebirth senken den Wert nicht.
	{
		id = "Coins",
		displayName = "Most Coins",
		subtitle = "Total coins earned",
		description = "All coins you ever earned (selling, battles, pets). Spending and rebirths don't lower the value.",
		unitLabel = "Coins",
		storeName = "DinoLB_Coins_v1",
		weekly = "delta",
		format = "number",
	},
	-- 20.12.2026 (Wunsch des Nutzers): "Rang 1 gegen 1" ersetzt "Bester Park" (DinoLB_Park_v1 bleibt unbenutzt
	-- liegen). Wert = MOMENTANE Rangpunkte (stats.rankPoints, Leaderboards.rank), Woche = momentaner Stand der
	-- Spieler, die diese Woche gespielt haben. Anzeige "Gold · 1'450 pts" (Leaderboards.formatRank).
	-- Leaderboards.parkDinoValue bleibt: ParkService zeigt damit die Park-Punkte.
	{
		id = "Rank1v1",
		displayName = "1v1 Rank",
		subtitle = "Ranked battle points",
		description = "Your current rank points in ranked 1v1 battles: +30 for every rewarded win, -25 for every loss. Tiers: Bronze, Silver, Gold, Diamond, Legend.",
		unitLabel = "Rank points",
		storeName = "DinoLB_Rank1v1_v1",
		weekly = "current",
		format = "rank",
	},
}

local byId: { [string]: BoardDef } = {}
local order: { BoardId } = {}
local stored: { BoardId } = {}
for _, board in list do
	byId[board.id] = board
	table.insert(stored, board.id)
end
-- Reihenfolge auf Tafeln und im Menü
for _, id in { "Playtime", "Coins", "Rank1v1", "RarestDino" } :: { BoardId } do
	table.insert(order, id)
end

local Leaderboards = {}

Leaderboards.list = list
Leaderboards.byId = byId
--- Reihenfolge der Listen (Tafeln, Menü).
Leaderboards.order = order
--- 21.12.2026: alle Listen, deren Allzeit-Wert geschrieben wird (auch versteckte).
Leaderboards.stored = stored

--- Wie viele Plätze gelesen und an die Clients verteilt werden (höchstens 100: Seitengrösse von GetSortedAsync).
--- Welle B 08.12.2026: 50 (vorher 100). Mit 9 statt 4 Listen bleibt der Payload so etwa gleich gross
--- (9 × 50 statt 4 × 100 Einträge, ca. 20 KB pro Spieler alle 5 Minuten).
Leaderboards.topCount = 50

--- Obergrenze für gespeicherte Werte (OrderedDataStore verträgt bis 2^63, wir bleiben weit darunter).
Leaderboards.maxValue = 1e15

--[[
	"Meiste Siege" (Fehler-Runde C): zählt nur Siege MIT Belohnung. BattleService erhöht dafür den Zähler
	profile.stats[statKey] (Data.incrementStat), wenn ein Sieg belohnt wird. Nicht gezählt werden Siege mit
	rewards.noReward (Tagesgrenzen pro Gegner/Bot/Raid, Aufgabe/Verlassen ohne Mindestdauer oder Schaden,
	Gegner hat nicht getippt) und Freundeskämpfe (ohne Belohnung, ohne Bilanz). profile.battle.wins zählt
	weiterhin jeden Sieg (eigene Bilanz).
	Alter Spielstand ohne Zähler: die Liste zeigt bis zum nächsten Kampf profile.battle.wins; beim nächsten
	Sieg setzt BattleService den Zähler auf die bisherigen Siege und zählt ab da nur belohnte.
]]
Leaderboards.wins = {
	statKey = "rewardedWins",
}

--[[
	"Meiste Kämpfe" (Sicherheit C2 08.12.2026): zählt nur Kämpfe MIT Belohnung (Sieg oder Niederlage). BattleService
	erhöht profile.stats[statKey]. Nicht gezählt: Aufgabe/Verlassen/Untätigkeit ohne Belohnung, Kämpfe über den
	Tagesgrenzen, Freundeskämpfe. Grund: zwei Konten, die abwechselnd sofort aufgeben, füllten sonst die Wochen-Liste.
	Alter Spielstand ohne Zähler: battle.wins + battle.losses, bis BattleService den Zähler anlegt.
	"Beste Siegquote" nutzt die belohnten Siege (wins.statKey) und ALLE Niederlagen.
]]
Leaderboards.battles = {
	statKey = "rewardedBattles",
}

--[[
	"Seltenster Dino" (19.12.2026, Wunsch des Nutzers: nach der Chance "1 in N", nicht nach Seltenheit zuerst):

	    Punktzahl = N × chanceFactor + Zusatz
	    N      = 1 / (Chance der Seltenheit im Ei × Chance der Variante), ohne Glück, gleiche Formel wie die Karte beim
	             Öffnen (Packs.eggOdds). Ei = Feld dino.egg, sonst Heim-Ei, sonst fallbackOneIn. Hybride: N beider Eltern mal.
	    Zusatz = Seltenheit.order × rarityFactor + Variante.order × variantFactor + (Hybrid ? hybridBonus : 0)

	Ein Gewöhnlich Galaxy (1 in rund 10'000) steht so vor einem normalen Mythisch (1 in rund 100). Der Zusatz ist nur für
	die Anzeige (describeRarest) und entscheidet bei gleichem N. Alte Werte (unter chanceFactor) rechnet upgradeRarest um.
	Allzeit: Höchstwert, der je besessen wurde (stats[bestStatKey], bleibt nach dem Rebirth).
]]
Leaderboards.rarest = {
	rarityFactor = 100,
	variantFactor = 10,
	hybridBonus = 5,
	chanceFactor = 1000,
	--- "1 in N" je Seltenheit, wenn kein Ei bekannt ist (Drachen, alte Werte): beste Chance in den Eiern.
	fallbackOneIn = {
		Common = 1.4,
		Uncommon = 2,
		Rare = 3,
		Epic = 5,
		Legendary = 24,
		Mythic = 71,
		Secret = 408,
	} :: { [string]: number },
	--- Profil-Statistik mit dem Höchstwert (Data.setStatMax).
	bestStatKey = "bestRarityScore",
}

--- "Beste Siegquote" (Welle B 08.12.2026): Promille = floor(1000 × Siege / Kämpfe). Unter der Mindestzahl Kämpfe
--- ist der Wert 0 (der Spieler steht nicht in der Liste). Kämpfe = battle.wins + battle.losses (ohne Freundeskämpfe).
--- Sicherheit C2 08.12.2026: Siege = nur belohnte Siege (wins.statKey), Kämpfe = belohnte Siege + alle Niederlagen.
Leaderboards.winRate = {
	minBattles = 50,
	--- Wochen-Liste: Mindestzahl Kämpfe IN DIESER WOCHE.
	minBattlesWeekly = 50,
}

--- "Meiste Münzen" und "Meiste Packs" (Welle B 08.12.2026): Profil-Statistiken.
Leaderboards.statKeys = {
	--- Summe aller gutgeschriebenen Münzen (ProfileOps.addCoins zählt mit, bleibt beim Rebirth).
	coinsEarned = "coinsEarned",
	--- Geöffnete Packs (DrawService, Data.incrementStat).
	packsOpened = "packsOpened",
}

--[[
	Wochen-Listen und Wochen-Belohnung "Wochen-Champion" (Welle B 08.12.2026).

	- Woche = Montag 00:00 UTC bis Montag 00:00 UTC. Wochennummer = (os.time() - epochOffsetSeconds) // weekSeconds
	  (Unix-Zeit 0 war ein Donnerstag; Montag, 05.01.1970 ist Woche 0).
	- Jede Liste hat pro Woche einen eigenen OrderedDataStore: storePrefix .. id .. "_" .. Wochennummer.
	- Abschluss: Nach Wochenende + closeDelaySeconds (+ Zufall bis closeJitterSeconds pro Server) liest ein Server die
	  Top-Plätze jeder Wochen-Liste und schreibt die Gewinner mit UpdateAsync in recordStoreName, Schlüssel
	  "W" .. Wochennummer. Der erste Server gewinnt; alle anderen finden den Eintrag und übernehmen ihn (Sperre).
	- Gewinner: Plätze 1 bis rewardPlaces. Wer den gleichen Wert hat wie der letzte belohnte Platz, gewinnt auch
	  (Gleichstand, höchstens maxWinners pro Liste). Wert 0 gewinnt nie.
	- Lieferung: beim Beitritt und sofort, wenn der Spieler online ist, über das Abhol-Fach (PlaytimeService).
	  Pro Woche und Liste genau einmal (Merker im Profil extra.WeeklyChampion). Dazu eine Trophäe
	  trophyPrefix .. id .. "_" .. Wochennummer.
]]
Leaderboards.weekly = {
	enabled = true,
	epochOffsetSeconds = 4 * 86400,
	weekSeconds = 7 * 86400,
	--- OrderedDataStore je Liste und Woche (Name höchstens 50 Zeichen).
	storePrefix = "DinoLBW1_",
	--- Gewinner je Woche (normaler DataStore, ein Schlüssel pro Woche).
	recordStoreName = "DinoLB_WeeklyWinners_v1",
	--- Plätze der Wochen-Listen, die gelesen und an die Clients geschickt werden.
	displayCount = 10,
	--- Belohnte Plätze und Obergrenze bei Gleichstand.
	rewardPlaces = 3,
	maxWinners = 10,
	--- Abschluss frühestens so lange nach Wochenende (alle Server schreiben vorher ihre letzten Wochenwerte).
	closeDelaySeconds = 15 * 60,
	--- Zufälliger Zuschlag pro Server, damit nicht alle gleichzeitig abschliessen.
	closeJitterSeconds = 10 * 60,
	--- Prüftakt des Wochen-Jobs.
	checkIntervalSeconds = 60,
	--- Wartezeit nach einem Fehler beim Abschliessen.
	retrySeconds = 120,
	--- Wie viele vergangene Wochen beim Beitritt auf nicht gelieferte Gewinne geprüft werden. Wer länger nicht
	--- kommt, verliert den Gewinn (die Trophäe auch).
	deliveryWeeks = 8,
	--- So viele vergangene Wochen schliesst ein Server noch ab, falls das niemand getan hat.
	closeLookbackWeeks = 2,
	--- Belohnung: zufällige Art dieser Seltenheit aus ALLEN Welten (nicht nur den offenen), Level 1.
	reward = {
		rarity = "Legendary",
		variant = "Gold",
	},
	--- 16.12.2026 (Wunsch des Nutzers): Start-Woche mit besonderem Preis (Shiny = Variante "Diamond").
	--- week = nil: automatisch die erste Woche, in der ein echter Server läuft (Schlüssel "LaunchWeek" im
	--- recordStoreName, erster Server gewinnt). Eine Zahl (Wochennummer) legt sie fest. enabled = false: aus.
	launch = {
		enabled = true,
		week = nil :: number?,
		rarity = "Secret",
		variant = "Diamond",
	},
	--- Dino auf dem Preis-Schild über den Tafeln (Lobby): Art zum Preis der Woche.
	showcase = {
		launch = "TyrannosaurusRex",
		normal = "Triceratops",
		height = 20,
		--- Chance über dem Dino. Fester Text (Wunsch des Nutzers); nil = aus Eier- und Varianten-Chancen rechnen
		--- (LobbyController.Boards, gleiche Formel wie der Server: Packs.eggOdds mit Glück 1 und die Varianten-Faktoren des Eis).
		--- 16.12.2026 (Wunsch des Nutzers: angezeigte Chancen = echte Chancen): fester Text entfernt, vorher
		--- "Chance: 1 zu 100'000". Echt ohne Glück, Stand 16.12.2026 nach "krasse Dinos seltener": Shiny Secret T-Rex
		--- im Vulkankaiser-Ei 1 zu 6'122 (vorher 1 zu 4'286; Shiny ist im Spezial-Ei ×3), Gold Triceratops im
		--- Dreihorn-Ramm-Ei 1 zu 536 (Münz-Eier Trias/Jura/Kreide behalten ihre alten Grundchancen). Ein fester Text muss genau diese Zahl zeigen.
		launchOdds = nil :: string?,
		normalOdds = nil :: string?,
	},
	trophyPrefix = "WeeklyChampion_",
	texts = {
		--- Name der Belohnung im Abhol-Fach und in der Meldung beim Ausliefern.
		label = "Weekly Champion",
		--- Meldung, wenn der Gewinn ins Abhol-Fach gelegt wird. {place}, {board}, {week}, {rarity}, {variant}
		won = "Weekly Champion! Place {place} in \"{board}\" ({week}). Your prize is in the mailbox: a dino of rarity {rarity} in {variant}.",
		--- Abhol-Fach voll: der Gewinn bleibt reserviert und kommt beim nächsten Beitritt.
		mailboxFull = "Weekly Champion! Your mailbox is full. Claim rewards, the prize comes the next time you join.",
		--- Anzeige der Woche: {date} = Montag der Woche (TT.MM.JJJJ).
		weekLabel = "Week of {date}",
	},
}

--- Verhalten in Roblox Studio.
---   "auto" = Zugriff prüfen; ohne API-Zugriff werden die Bestenlisten sauber deaktiviert (Log).
---   "off"  = in Studio immer deaktiviert.
---   "on"   = in Studio immer versuchen (Fehler landen im Log).
--- Auf echten Servern wird nie deaktiviert (Ausfälle werden mit Wiederholung überbrückt).
Leaderboards.studioMode = "auto"

--- Lesen der Top-Listen (GetSortedAsync).
Leaderboards.read = {
	--- Abstand zwischen zwei Lese-Runden (alle Allzeit- und Wochen-Listen), in Sekunden.
	intervalSeconds = 300,
	--- Zufälliger Zuschlag 0..N s, damit nicht alle Server gleichzeitig lesen.
	jitterSeconds = 30,
	--- Wartezeit nach dem Serverstart bis zum ersten Lesen.
	firstReadDelaySeconds = 3,
	--- Pause zwischen zwei Listen einer Runde (Welle B 08.12.2026: 9 Allzeit- + 9 Wochen-Listen = 18 Lesungen).
	--- 1 s: eine Runde dauert ca. 18 s plus Wartezeit auf Budget.
	spacingSeconds = 1,
	--- Wartezeit nach einem Lesefehler (verdoppelt sich bis intervalSeconds).
	retryDelaySeconds = 45,
}

--- Schreiben der Werte (OrderedDataStore:SetAsync).
Leaderboards.write = {
	--- Pro Spieler und Liste höchstens ein Schreibvorgang in so vielen Sekunden (nur bei Änderung).
	--- Welle B 08.12.2026: 300 (vorher 180), weil es jetzt 9 Allzeit- und 9 Wochen-Listen gibt (Budget in
	--- docs/systeme/Leaderboards.md).
	minIntervalSeconds = 300,
	--- Takt der Schreib-Schleife (neu berechnen, fällige Werte schreiben).
	tickSeconds = 5,
	--- Höchstzahl Schreibvorgänge pro Takt. Welle B 08.12.2026: 10 (vorher 6) = höchstens 120 pro Minute, das sind
	--- 43 % des Budgets bei 50 Spielern (280/min).
	maxWritesPerTick = 10,
	--- Welle B 08.12.2026: "Was schon in der Liste steht" (extra.Leaderboard, extra.LeaderboardWeek) wird höchstens
	--- so oft per Data.update ins Profil geschrieben (gesammelt; jedes Data.update löst ProfileChanged "update" aus).
	persistSeconds = 30,
	--- Es wird nur geschrieben, wenn das Anfrage-Budget (SetIncrementSortedAsync) über diesem Wert liegt.
	budgetReserve = 8,
	--- Dasselbe für das letzte Schreiben beim Verlassen und beim Herunterfahren.
	budgetReserveUrgent = 2,
	--- Wartezeit bis zum nächsten Versuch nach einem Schreibfehler (normaler Betrieb).
	retryDelaySeconds = 60,
	--- Beim Verlassen: Anzahl Versuche und Pause dazwischen (verdoppelt sich).
	urgentAttempts = 3,
	urgentRetryDelaySeconds = 2,
	--- Beim Verlassen: so lange wird höchstens auf freies Budget gewartet.
	urgentBudgetWaitSeconds = 10,
	--- BindToClose: so lange wartet der Server höchstens auf offene Schreibvorgänge (Roblox erlaubt 30 s, Data braucht bis 25 s parallel).
	shutdownFlushSeconds = 12,
}

--- Spielernamen (Players:GetNameFromUserIdAsync).
Leaderboards.names = {
	--- Höchstzahl gemerkter Namen (danach wird der Zwischenspeicher geleert).
	cacheMax = 1000,
	--- Pause zwischen zwei Namensabfragen.
	lookupSpacingSeconds = 0.2,
	--- Höchstzahl neuer Namensabfragen pro Lese-Runde (der Rest folgt in der nächsten Runde).
	maxLookupsPerRound = 150,
	--- Nach einem Fehler wird dieselbe UserId so lange nicht erneut abgefragt.
	retryAfterFailureSeconds = 600,
	--- Anzeige, solange der Name unbekannt ist.
	unknownName = "Unknown",
}

--- Formel "Seltenste Sammlung".
--- Kartenwert = Config.Rarities.rarityScore (der Dino) × variantFactor (die Variante).
--- Jede verschiedene Kombination (Dino-ID + Variante) zählt EINMAL, egal wie oft sie besessen wird.
Leaderboards.collection = {
	--- 0 = alle verschiedenen Karten zählen. N > 0 = nur die N wertvollsten verschiedenen Karten.
	topN = 0,
	--- Faktor je Variante. Fehlende Variante = defaultVariantFactor.
	variantFactor = {
		None = 1,
		Gold = 1.5,
		Diamond = 2,
		Shadow = 4,
		Neon = 6,
		Galaxy = 10,
		Rainbow = 3,
	} :: { [string]: number },
	defaultVariantFactor = 1,
}

--[[
	"Bester Park" (16.12.2026). Wert eines ausgestellten Dinos:
	    rarityScore × Varianten-Faktor (wie "Seltenste Sammlung") × (1 + levelBonus × (Level - 1))
	Derselbe Wert steht als "Punkte" in der Park-Liste (ParkService).
]]
Leaderboards.park = {
	levelBonus = 0.02,
}

function Leaderboards.parkDinoValue(rarityScore: number, variant: string?, level: number?): number
	local collection = Leaderboards.collection
	local factor = collection.variantFactor[variant or "None"] or collection.defaultVariantFactor
	local levels = math.max((level or 1) - 1, 0)
	return math.floor(rarityScore * factor * (1 + Leaderboards.park.levelBonus * levels) + 0.5)
end

Leaderboards.messages = {
	disabledStudio = "Leaderboards are switched off in Studio without API access.",
	disabledStudioOff = "Leaderboards are switched off in Studio (studioMode = off).",
	unavailable = "The leaderboards can't be reached right now. Please try again later.",
}

function Leaderboards.get(id: string): BoardDef?
	return byId[id]
end

function Leaderboards.isValidId(id: string): boolean
	return byId[id] ~= nil
end

---------------------------------------------------------------------------
-- Welle B 08.12.2026: Helfer (rein rechnend, Client und Server)
---------------------------------------------------------------------------

--- Wochennummer zu einer Unix-Zeit (Montag 00:00 UTC beginnt eine neue Woche).
--- 16.12.2026: Preis einer Woche. `launchWeek` = bekannte Start-Woche (nil = unbekannt). Ist die Start-Woche
--- unbekannt, gilt `assumeLaunch` (Anzeige in Studio/Vorschau: true). Gibt rarity, variant, special zurück.
function Leaderboards.weeklyReward(week: number, launchWeek: number?, assumeLaunch: boolean?): (string, string, boolean)
	local w = Leaderboards.weekly
	local launch = w.launch
	if launch and launch.enabled ~= false then
		local fixed = if type(launch.week) == "number" then launch.week else launchWeek
		if (fixed ~= nil and week == fixed) or (fixed == nil and assumeLaunch == true) then
			return launch.rarity, launch.variant, true
		end
	end
	return w.reward.rarity, w.reward.variant, false
end

function Leaderboards.weekOf(unixTime: number): number
	local w = Leaderboards.weekly
	return (math.floor(unixTime) - w.epochOffsetSeconds) // w.weekSeconds
end

--- Unix-Zeit, zu der die Woche `week` beginnt (Montag 00:00 UTC).
function Leaderboards.weekStart(week: number): number
	local w = Leaderboards.weekly
	return w.epochOffsetSeconds + week * w.weekSeconds
end

--- Name des OrderedDataStores der Wochen-Liste.
function Leaderboards.weeklyStoreName(boardId: string, week: number): string
	return `{Leaderboards.weekly.storePrefix}{boardId}_{week}`
end

--- Anzeige der Woche, z. B. "Woche vom 07.12.2026".
function Leaderboards.weekLabel(week: number): string
	local t = os.date("!*t", Leaderboards.weekStart(week)) :: any
	local date = string.format("%02d.%02d.%04d", t.day, t.month, t.year)
	return (string.gsub(Leaderboards.weekly.texts.weekLabel, "{date}", date))
end

--- 19.12.2026: Ziehchance (Anteil 0..1) einer Seltenheit in einem Ei, ohne Glück. nil, wenn sie dort nicht vorkommt.
local function eggChance(eggId: any, rarityId: string): (number?, any)
	if type(eggId) ~= "string" then
		return nil, nil
	end
	local Eggs = (require :: any)(script.Parent.Eggs)
	local Packs = (require :: any)(script.Parent.Packs)
	local egg = Eggs.byId[eggId]
	if egg == nil then
		return nil, nil
	end
	local chance = (Packs.eggOdds(1, egg, nil, nil) or {})[rarityId]
	if type(chance) == "number" and chance > 0 then
		return chance, egg
	end
	return nil, nil
end

--- "1 in N" einer Art ohne Variante: Ei, aus dem der Dino kam, sonst Heim-Ei, sonst rarest.fallbackOneIn.
local function baseOneIn(dinoId: string?, rarityId: string, eggId: string?): (number, any)
	local Eggs = (require :: any)(script.Parent.Eggs)
	local chance, egg = eggChance(eggId, rarityId)
	if chance == nil and dinoId then
		chance, egg = eggChance(Eggs.homeEggOf(dinoId), rarityId)
	end
	if chance then
		return 1 / chance, egg
	end
	return Leaderboards.rarest.fallbackOneIn[rarityId] or 1, nil
end

--- Zwischenspeicher: der Server rechnet alle Dinos im Besitz alle paar Sekunden durch.
local scoreCache: { [string]: number } = {}

--- Punktzahl "Seltenster Dino" eines Dinos (0 bei unbekannter Seltenheit). Formel: Leaderboards.rarest.
--- dinoId und eggId (Ei, aus dem er gezogen wurde) sind optional; ohne sie gilt rarest.fallbackOneIn.
function Leaderboards.rarestScore(rarityId: string?, variantId: string?, isHybrid: boolean?, dinoId: string?, eggId: string?): number
	local rarity = if rarityId then Rarities.byId[rarityId] else nil
	if rarity == nil then
		return 0
	end
	local cacheKey = `{rarityId}|{variantId}|{isHybrid == true}|{dinoId}|{eggId}`
	local cached = scoreCache[cacheKey]
	if cached then
		return cached
	end
	local r = Leaderboards.rarest
	local variant = if variantId then Variants.byId[variantId] else nil
	local code = rarity.order * r.rarityFactor + (if variant then variant.order else 0) * r.variantFactor
	local oneIn: number
	-- 22.12.2026: Hybrid-Drachen aus dem Labor zählen wie Dino-Hybride (beide Eltern gezogen)
	local dragonParents = ((require :: any)(script.Parent.Dragons)).parentDinos(dinoId)
	if isHybrid or dragonParents then
		code += r.hybridBonus
		-- Hybrid: beide Eltern müssen gezogen werden
		local Hybrids = (require :: any)(script.Parent.Hybrids)
		local info = if dinoId and Hybrids.byId then Hybrids.byId[dinoId] else nil
		local parents = dragonParents or (if type(info) == "table" then info.parents else nil)
		if type(parents) == "table" and #parents > 0 then
			local Eggs = (require :: any)(script.Parent.Eggs)
			oneIn = 1
			for _, parentId in parents do
				oneIn *= (baseOneIn(parentId, Eggs.rarityPlan[parentId] or rarity.id, nil))
			end
		else
			oneIn = r.fallbackOneIn[rarity.id] or 1
		end
	else
		local base, egg = baseOneIn(dinoId, rarity.id, eggId)
		oneIn = base
		if variant and variant.id ~= "None" then
			local Packs = (require :: any)(script.Parent.Packs)
			local factors = if egg then Packs.variantMultipliers(egg, nil) else nil
			if dinoId == nil then
				-- Alter Wert ohne Art: vorsichtig mit den Faktoren des Spezial-Eis (sonst wäre er zu hoch)
				factors = ((require :: any)(script.Parent.Eggs)).specialVariantMultipliers
			end
			local chance = Variants.getProbabilities(factors)[variant.id]
			if type(chance) == "number" and chance > 0 then
				oneIn /= chance
			end
		end
	end
	local score = math.max(math.floor(oneIn + 0.5), 1) * r.chanceFactor + code
	scoreCache[cacheKey] = score
	return score
end

--- Alte Punktzahl (bis 18.12.2026: nur der Zusatz, unter chanceFactor) in die neue umrechnen. Neue Werte bleiben gleich.
function Leaderboards.upgradeRarest(value: any): number
	local r = Leaderboards.rarest
	if type(value) ~= "number" or value ~= value or value < r.rarityFactor then
		return 0
	end
	if value >= r.chanceFactor then
		return value
	end
	local rarity = Rarities.list[value // r.rarityFactor]
	local rest = value % r.rarityFactor
	local variantOrder = rest // r.variantFactor
	local variantId = "None"
	for _, def in Variants.list do
		if def.order == variantOrder then
			variantId = def.id
		end
	end
	return Leaderboards.rarestScore(if rarity then rarity.id else nil, variantId, rest % r.variantFactor >= r.hybridBonus)
end

--- Text zu einer Punktzahl "Seltenster Dino", z. B. "1 in 10'286 · Gewöhnlich Galaxy" oder "1 in 408 · Secret". "" bei 0.
function Leaderboards.describeRarest(value: number): string
	local r = Leaderboards.rarest
	value = Leaderboards.upgradeRarest(value)
	if value <= 0 then
		return ""
	end
	local code = value % r.chanceFactor
	local rarityOrder = code // r.rarityFactor
	local rest = code % r.rarityFactor
	local variantOrder = rest // r.variantFactor
	local rarity = Rarities.list[rarityOrder]
	local name = if rarity then rarity.displayName else tostring(rarityOrder)
	if variantOrder > 0 then
		for _, def in Variants.list do
			if def.order == variantOrder then
				name ..= " " .. def.displayName
				break
			end
		end
	end
	if rest % r.variantFactor >= r.hybridBonus then
		name ..= " Hybrid"
	end
	local grouped = string.format("%d", value // r.chanceFactor):reverse():gsub("(%d%d%d)", "%1'"):reverse():gsub("^'", "")
	return `1 in {grouped} · {name}`
end

--- Promille als Prozent-Text, z. B. 875 -> "87,5 %".
function Leaderboards.formatPermille(value: number): string
	local tenths = math.floor(value + 0.5)
	return `{tenths // 10},{tenths % 10} %`
end

--[[
	Rangpunkte im gewerteten 1 gegen 1 (20.12.2026, Wunsch des Nutzers). BattleService (Modus "Ranked1v1"):
	Sieg +win nur mit Belohnung (gleiche Regel wie "Meiste Siege"), Niederlage -loss immer (sonst schützt Aufgeben
	den Rang), nie unter 0. Angezeigt wird immer der MOMENTANE Stand (stats[statKey]); stats[bestStatKey] merkt
	nur den Höchststand (für später, nirgends angezeigt).
	Stufen (tiers, aufsteigend, min = ab dieser Punktzahl): Bronze, Silber, Gold, Diamant, Legende.
	Bei +30/-25 und 55 % Siegen gewinnt man im Schnitt etwa 5 Punkte pro Kampf: Silber nach ~100 Kämpfen,
	Gold ~230, Diamant ~420, Legende ~670. Anzeige: Kampf-Fenster, Bestenliste, Schild über dem Spielernamen
	(RankTagController, Attribut "RankPoints" vom BattleService).
	Der verborgene Matchmaking-Stärkewert (Team-Stärke) hat damit nichts zu tun und bleibt unsichtbar.
]]
Leaderboards.rank = {
	win = 30,
	loss = 25,
	statKey = "rankPoints",
	bestStatKey = "bestRankPoints",
	tiers = {
		{ id = "Bronze", name = "Bronze", min = 0, icon = "🥉", color = Color3.fromRGB(214, 137, 72), color2 = Color3.fromRGB(150, 85, 40) },
		{ id = "Silver", name = "Silver", min = 500, icon = "🥈", color = Color3.fromRGB(214, 224, 238), color2 = Color3.fromRGB(140, 155, 180) },
		{ id = "Gold", name = "Gold", min = 1200, icon = "🥇", color = Color3.fromRGB(255, 208, 64), color2 = Color3.fromRGB(230, 140, 20) },
		{ id = "Diamond", name = "Diamond", min = 2200, icon = "💎", color = Color3.fromRGB(90, 230, 255), color2 = Color3.fromRGB(70, 120, 255) },
		{ id = "Legend", name = "Legend", min = 3500, icon = "👑", color = Color3.fromRGB(255, 90, 210), color2 = Color3.fromRGB(150, 70, 255) },
	},
}

--- Stufe zu einer Punktzahl (Eintrag aus Leaderboards.rank.tiers) und ihre Nummer (1 = Bronze).
function Leaderboards.tierOf(points: number): (any, number)
	local tiers = Leaderboards.rank.tiers
	local value = if type(points) == "number" and points == points then points else 0
	local index = 1
	for i, tier in tiers do
		if value >= tier.min then
			index = i
		end
	end
	return tiers[index], index
end

--- Nummer der Stufe (1 = Bronze ... 5 = Legende).
function Leaderboards.rankOf(points: number): number
	local _, index = Leaderboards.tierOf(points)
	return index
end

--- Punkte mit Tausender-Hochkomma, z. B. 1450 -> "1'450".
function Leaderboards.groupDigits(value: number): string
	local text = string.format("%d", math.max(math.floor(value), 0))
	return (text:reverse():gsub("(%d%d%d)", "%1'"):reverse():gsub("^'", ""))
end

--- Neue Punktzahl nach einem gewerteten Kampf.
function Leaderboards.rankAfter(points: number, won: boolean): number
	local current = if type(points) == "number" and points == points and points > 0 then math.floor(points) else 0
	if won then
		return current + Leaderboards.rank.win
	end
	return math.max(current - Leaderboards.rank.loss, 0)
end

--- Anzeige "Gold · 1'450 pts".
function Leaderboards.formatRank(points: number): string
	local value = if type(points) == "number" and points == points and points > 0 then math.floor(points) else 0
	local tier = Leaderboards.tierOf(value)
	return `{tier.name} · {Leaderboards.groupDigits(value)} pts`
end

--[[
	20.12.2026 (Wunsch des Nutzers): Bestenlisten-Dino Kronarok (Secret, kein Shiny). Wer in einer Wochen-Liste
	Platz 1 bis maxRank erreicht (gleicher Wert = gleicher Platz), bekommt ihn zusätzlich zum Wochen-Preis, genau
	EINMAL pro Spieler (Merker extra.KronarokReward, dazu Besitz-Prüfung). Ab Woche fromWeek (2971 = Woche ab
	14.12.2026, die erste nach dem Einbau). Er kommt geschützt ins Inventar und ist nie handelbar (ProfileOps
	BOUND_REWARD). Nicht in Eiern, Packs, Fusion, Shop, Season Pass. Voll? Er wartet, bis Platz frei ist.
	LeaderboardService/Weekly.luau liefert ihn aus.
]]
Leaderboards.weeklyDino = {
	enabled = true,
	dinoId = "Kronarok",
	egg = "Eiszeit_7", -- Stärke, siehe auch Server/Data/Migrations (schon vergebene) und Eggs.vaultAge (nie gesperrt)
	maxRank = 3,
	fromWeek = 2971,
	texts = {
		won = "Leaderboard reward! You reached place {place} in \"{board}\" and got the Secret dino Kronarok. It is bound to your account.",
		full = "You won Kronarok! Free 1 inventory slot to receive him.",
	},
}

--- Sekunden als Spielzeit: "3d 04h", "7h 22m", "45m".
function Leaderboards.formatTime(seconds: number): string
	local total = math.max(math.floor(seconds), 0)
	local days, hours, minutes = total // 86400, (total % 86400) // 3600, (total % 3600) // 60
	if days > 0 then
		return string.format("%dd %02dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %02dm", hours, minutes)
	end
	return `{minutes}m`
end

--- Anzeige-Text eines Werts nach dem Format der Liste (nil = als Zahl anzeigen).
function Leaderboards.formatValue(boardId: string, value: number): string?
	local def = byId[boardId]
	if def == nil or type(value) ~= "number" then
		return nil
	end
	if def.format == "rarity" then
		local text = Leaderboards.describeRarest(value)
		return if text ~= "" then text else nil
	elseif def.format == "permille" then
		return Leaderboards.formatPermille(value)
	elseif def.format == "rank" then
		return Leaderboards.formatRank(value)
	elseif def.format == "time" then
		return Leaderboards.formatTime(value)
	end
	return nil
end

return Leaderboards
