--!strict
--[[
	Leaderboards.luau – Einstellungen der globalen Bestenlisten (Agent 23; vierte Liste "Rebirths" seit 07.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel Welle 2). Laden mit:

	    local Leaderboards = require(game:GetService("ReplicatedStorage").Shared.Config.Leaderboards)

	Die Listen selbst liegen in OrderedDataStores (Name = storeName). ACHTUNG: Den storeName nach
	dem Start des Spiels NICHT mehr ändern (die Einträge liegen sonst unter dem alten Namen).
	Wer die Liste bewusst zurücksetzen will, erhöht das Suffix (_v1 -> _v2).

	Die Formel für "Seltenste Sammlung" ist in docs/systeme/Leaderboards.md erklärt.
]]

export type BoardId = "Wins" | "Collection" | "Level" | "Rebirths"

export type BoardDef = {
	id: BoardId,
	displayName: string,
	description: string,
	--- Einheit hinter der Zahl (Anzeige), z. B. "Siege".
	unitLabel: string,
	--- Name des OrderedDataStores.
	storeName: string,
}

local list: { BoardDef } = {
	{
		id = "Wins",
		displayName = "Meiste Siege",
		description = "Gewonnene Kämpfe mit Belohnung. Freundeskämpfe, Siege nach zu früher Aufgabe oder Untätigkeit des Gegners und Siege über dem Tageslimit zählen nicht.",
		unitLabel = "Siege",
		storeName = "DinoLB_Wins_v1",
	},
	{
		id = "Collection",
		displayName = "Seltenste Sammlung",
		description = "Wert aller verschiedenen Karten im Besitz. Seltene Karten und seltene Varianten zählen viel, Doppelte zählen nicht.",
		unitLabel = "Punkte",
		storeName = "DinoLB_Collection_v1",
	},
	{
		id = "Level",
		displayName = "Höchstes Dino-Level",
		description = "Das höchste Level, das ein Dino des Spielers je erreicht hat.",
		unitLabel = "Level",
		storeName = "DinoLB_Level_v1",
	},
	-- Rebirth 07.12.2026 (Config/Rebirth.luau): Anzahl Rebirths = profile.rebirth.count.
	{
		id = "Rebirths",
		displayName = "Meiste Rebirths",
		description = "Wie oft der Spieler einen Rebirth gemacht hat. Jeder Rebirth macht das Glück dauerhaft stärker.",
		unitLabel = "Rebirths",
		storeName = "DinoLB_Rebirths_v1",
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
Leaderboards.topCount = 100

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

--- Verhalten in Roblox Studio.
---   "auto" = Zugriff prüfen; ohne API-Zugriff werden die Bestenlisten sauber deaktiviert (Log).
---   "off"  = in Studio immer deaktiviert.
---   "on"   = in Studio immer versuchen (Fehler landen im Log).
--- Auf echten Servern wird nie deaktiviert (Ausfälle werden mit Wiederholung überbrückt).
Leaderboards.studioMode = "auto"

--- Lesen der Top-Listen (GetSortedAsync).
Leaderboards.read = {
	--- Abstand zwischen zwei Lese-Runden (alle 3 Listen), in Sekunden.
	intervalSeconds = 300,
	--- Zufälliger Zuschlag 0..N s, damit nicht alle Server gleichzeitig lesen.
	jitterSeconds = 30,
	--- Wartezeit nach dem Serverstart bis zum ersten Lesen.
	firstReadDelaySeconds = 3,
	--- Pause zwischen den drei Listen einer Runde.
	spacingSeconds = 2,
	--- Wartezeit nach einem Lesefehler (verdoppelt sich bis intervalSeconds).
	retryDelaySeconds = 45,
}

--- Schreiben der Werte (OrderedDataStore:SetAsync).
Leaderboards.write = {
	--- Pro Spieler und Liste höchstens ein Schreibvorgang in so vielen Sekunden (nur bei Änderung).
	minIntervalSeconds = 180,
	--- Takt der Schreib-Schleife (neu berechnen, fällige Werte schreiben).
	tickSeconds = 5,
	--- Höchstzahl Schreibvorgänge pro Takt.
	maxWritesPerTick = 6,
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
		Shadow = 3,
		Neon = 4,
		Galaxy = 6,
		Rainbow = 10,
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

return Leaderboards
