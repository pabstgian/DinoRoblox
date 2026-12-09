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

export type BoardId = "Wins" | "RarestDino" | "Coins" | "WinRate" | "Battles" | "Packs" | "Collection" | "Level" | "Rebirths"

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
}

local list: { BoardDef } = {
	{
		id = "Wins",
		displayName = "Meiste Siege",
		description = "Gewonnene Kämpfe mit Belohnung. Freundeskämpfe, Siege nach zu früher Aufgabe oder Untätigkeit des Gegners und Siege über dem Tageslimit zählen nicht.",
		unitLabel = "Siege",
		storeName = "DinoLB_Wins_v1",
		weekly = "delta",
		format = "number",
	},
	-- Welle B 08.12.2026: seltenster Dino, der je besessen wurde (bleibt nach dem Rebirth).
	{
		id = "RarestDino",
		displayName = "Seltenster Dino",
		description = "Der seltenste Dino, den du je besessen hast: zuerst die Seltenheit, dann die Variante, Hybride bekommen einen kleinen Bonus. Getauschte Dinos zählen nicht. Bleibt auch nach dem Rebirth.",
		unitLabel = "Seltenheit",
		storeName = "DinoLB_RarestDino_v1",
		weekly = "peak",
		format = "rarity",
	},
	-- Welle B 08.12.2026: alle je verdienten Münzen (stats.coinsEarned). Ausgeben und Rebirth senken den Wert nicht.
	{
		id = "Coins",
		displayName = "Meiste Münzen",
		description = "Alle Münzen, die du je verdient hast (Verkauf, Kämpfe, Pets). Ausgeben und Rebirth senken den Wert nicht.",
		unitLabel = "Münzen",
		storeName = "DinoLB_Coins_v1",
		weekly = "delta",
		format = "number",
	},
	-- Welle B 08.12.2026: Siegquote in Promille, erst ab winRate.minBattles Kämpfen.
	{
		id = "WinRate",
		displayName = "Beste Siegquote",
		description = "Anteil gewonnener Kämpfe in Promille (1000 = alle gewonnen). Siege ohne Belohnung zählen nicht, jede Niederlage zählt. Zählt erst ab 50 Kämpfen, in der Wochen-Liste ab 50 Kämpfen in dieser Woche.",
		unitLabel = "‰",
		storeName = "DinoLB_WinRate_v1",
		weekly = "rate",
		format = "permille",
	},
	-- Welle B 08.12.2026: alle Kämpfe mit Wertung (Siege + Niederlagen, ohne Freundeskämpfe).
	{
		id = "Battles",
		displayName = "Meiste Kämpfe",
		description = "Kämpfe mit Belohnung (Siege und Niederlagen). Freundeskämpfe, Aufgeben, Untätigkeit und Kämpfe über dem Tageslimit zählen nicht.",
		unitLabel = "Kämpfe",
		storeName = "DinoLB_Battles_v1",
		weekly = "delta",
		format = "number",
	},
	-- Welle B 08.12.2026: geöffnete Packs (stats.packsOpened, zählt DrawService).
	{
		id = "Packs",
		displayName = "Meiste Packs",
		description = "Wie viele Packs du geöffnet hast (Münzen- und Fossil-Packs).",
		unitLabel = "Packs",
		storeName = "DinoLB_Packs_v1",
		weekly = "delta",
		format = "number",
	},
	{
		id = "Collection",
		displayName = "Seltenste Sammlung",
		description = "Wert aller verschiedenen Karten im Besitz. Seltene Karten und seltene Varianten zählen viel, Doppelte zählen nicht.",
		unitLabel = "Punkte",
		storeName = "DinoLB_Collection_v1",
		weekly = "current",
		format = "number",
	},
	{
		id = "Level",
		displayName = "Höchstes Dino-Level",
		description = "Das höchste Level, das ein Dino des Spielers je erreicht hat. Wochen-Liste: höchstes Level eines Dinos im Besitz in dieser Woche (getauschte Dinos zählen nicht).",
		unitLabel = "Level",
		storeName = "DinoLB_Level_v1",
		weekly = "peak",
		format = "number",
	},
	-- Rebirth 07.12.2026 (Config/Rebirth.luau): Anzahl Rebirths = profile.rebirth.count.
	{
		id = "Rebirths",
		displayName = "Meiste Rebirths",
		description = "Wie oft der Spieler einen Rebirth gemacht hat. Jeder Rebirth macht das Glück dauerhaft stärker.",
		unitLabel = "Rebirths",
		storeName = "DinoLB_Rebirths_v1",
		weekly = "delta",
		format = "number",
	},
}

local byId: { [string]: BoardDef } = {}
local order: { BoardId } = {}
for _, board in list do
	byId[board.id] = board
	table.insert(order, board.id)
end

local Leaderboards = {}

Leaderboards.list = list
Leaderboards.byId = byId
--- Reihenfolge der Listen (Tafeln, Menü).
Leaderboards.order = order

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
	"Seltenster Dino" (Welle B 08.12.2026). Punktzahl eines Dinos:

	    Seltenheit.order × rarityFactor + Variante.order × variantFactor + (Hybrid ? hybridBonus : 0)

	Seltenheit.order 1 (Gewöhnlich) bis 7 (Secret), Variante.order 0 (None) bis 6 (Rainbow). Die Seltenheit
	entscheidet immer zuerst (ein Mythisch-None schlägt jeden Legendär-Rainbow), dann die Variante, dann der
	Hybrid-Bonus (Hybride haben nie eine Variante; Bonus kleiner als ein Varianten-Schritt).
	Beispiele: Legendär None 500, Legendär Gold 510, Legendär-Hybrid 505, Secret Rainbow 760.
	Der Wert lässt sich zurückrechnen (describeRarest), darum kann die Anzeige "Secret · Rainbow" zeigen.
	Allzeit: Höchstwert, der je besessen wurde (stats[bestStatKey], bleibt nach dem Rebirth).
]]
Leaderboards.rarest = {
	rarityFactor = 100,
	variantFactor = 10,
	hybridBonus = 5,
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
	trophyPrefix = "WeeklyChampion_",
	texts = {
		--- Name der Belohnung im Abhol-Fach und in der Meldung beim Ausliefern.
		label = "Wochen-Champion",
		--- Meldung, wenn der Gewinn ins Abhol-Fach gelegt wird. {place}, {board}, {week}, {rarity}, {variant}
		won = "Wochen-Champion! Platz {place} in \"{board}\" ({week}). Dein Preis liegt im Abhol-Fach: ein Dino der Seltenheit {rarity} in {variant}.",
		--- Abhol-Fach voll: der Gewinn bleibt reserviert und kommt beim nächsten Beitritt.
		mailboxFull = "Wochen-Champion! Dein Abhol-Fach ist voll. Hol Belohnungen ab, der Preis kommt beim nächsten Beitritt.",
		--- Anzeige der Woche: {date} = Montag der Woche (TT.MM.JJJJ).
		weekLabel = "Woche vom {date}",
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
	unknownName = "Unbekannt",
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

Leaderboards.messages = {
	disabledStudio = "Bestenlisten sind in Studio ohne API-Zugriff ausgeschaltet.",
	disabledStudioOff = "Bestenlisten sind in Studio ausgeschaltet (studioMode = off).",
	unavailable = "Die Bestenlisten sind gerade nicht erreichbar. Bitte später erneut versuchen.",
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

--- Punktzahl "Seltenster Dino" eines Dinos (0 bei unbekannter Seltenheit).
function Leaderboards.rarestScore(rarityId: string?, variantId: string?, isHybrid: boolean?): number
	local rarity = if rarityId then Rarities.byId[rarityId] else nil
	if rarity == nil then
		return 0
	end
	local variant = if variantId then Variants.byId[variantId] else nil
	local r = Leaderboards.rarest
	local score = rarity.order * r.rarityFactor + (if variant then variant.order else 0) * r.variantFactor
	if isHybrid then
		score += r.hybridBonus
	end
	return score
end

--- Text zu einer Punktzahl "Seltenster Dino", z. B. "Secret · Rainbow" oder "Legendär · Hybrid". "" bei 0.
function Leaderboards.describeRarest(value: number): string
	local r = Leaderboards.rarest
	if type(value) ~= "number" or value < r.rarityFactor then
		return ""
	end
	local rarityOrder = value // r.rarityFactor
	local rest = value - rarityOrder * r.rarityFactor
	local variantOrder = rest // r.variantFactor
	local hybrid = rest - variantOrder * r.variantFactor >= r.hybridBonus
	local rarity = Rarities.list[rarityOrder]
	local parts: { string } = { if rarity then rarity.displayName else tostring(rarityOrder) }
	if variantOrder > 0 then
		for _, def in Variants.list do
			if def.order == variantOrder then
				table.insert(parts, def.displayName)
				break
			end
		end
	end
	if hybrid then
		table.insert(parts, "Hybrid")
	end
	return table.concat(parts, " · ")
end

--- Promille als Prozent-Text, z. B. 875 -> "87,5 %".
function Leaderboards.formatPermille(value: number): string
	local tenths = math.floor(value + 0.5)
	return `{tenths // 10},{tenths % 10} %`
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
	end
	return nil
end

return Leaderboards
