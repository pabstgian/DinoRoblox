--!strict
--[[
	Data/DataConfig.luau – Einstellungen des Spielstand-Dienstes.

	Technische Werte (DataStore-Namen, Intervalle, Grenzen) gehören hierher.
	Spielwerte (Inventar-Startgrösse, Begleiter-Slots, Max-Level, Varianten) werden aus
	ReplicatedStorage.Shared.Config gelesen, FALLS dieses Modul vorhanden ist. Sonst gelten
	die Ersatzwerte hier. Stellen sind mit "Shared.Config:" markiert.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

---------------------------------------------------------------------------
-- Weiche Anbindung an Shared.Config (Agent 1). Fehlt das Modul, gelten die Ersatzwerte.
---------------------------------------------------------------------------

local sharedConfig: any = nil
do
	local ok, result = pcall(function(): any
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local module = if shared then shared:FindFirstChild("Config") else nil
		if module and module:IsA("ModuleScript") then
			return (require :: any)(module)
		end
		return nil
	end)
	if ok then
		sharedConfig = result
	else
		warn(`[Data] Shared.Config konnte nicht gelesen werden, es gelten die Ersatzwerte: {result}`)
	end
end

--- Liest sharedConfig[a][b][c]; liefert `fallback`, wenn der Wert fehlt oder einen anderen Typ hat.
local function fromShared(fallback: any, ...: string): any
	local node: any = sharedConfig
	for _, key in { ... } do
		if type(node) ~= "table" then
			return fallback
		end
		node = node[key]
	end
	if node == nil or type(node) ~= type(fallback) then
		return fallback
	end
	return node
end

--- Eier statt Packs 09.12.2026: Start-Münzen aus Shared.Config.Eggs (nicht in Config/init, darum direkt per
--- FindFirstChild + pcall). Fehlt das Modul oder der Wert, gilt `fallback`.
local function readStartCoins(fallback: number): number
	local ok, value = pcall(function(): any
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared then shared:FindFirstChild("Config") else nil
		local module = if config then config:FindFirstChild("Eggs") else nil
		if module and module:IsA("ModuleScript") then
			local eggs = (require :: any)(module)
			return if type(eggs) == "table" then eggs.startCoins else nil
		end
		return nil
	end)
	if ok and type(value) == "number" and value == value and value >= 0 and value < math.huge then
		return math.floor(value)
	end
	return fallback
end

--- Erlaubte Varianten-IDs als Menge.
local function readVariants(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local byId = fromShared({}, "Variants", "byId") -- Shared.Config: Variants.byId
	for id in byId do
		if type(id) == "string" then
			set[id] = true
		end
	end
	if next(set) == nil then
		for _, id in { "None", "Gold", "Diamond", "Shadow", "Neon", "Galaxy", "Rainbow" } do
			set[id] = true
		end
	end
	return set
end

local DataConfig = {
	-----------------------------------------------------------------------
	-- DataStores
	-- ACHTUNG: Namen nach dem Start des Spiels NICHT mehr ändern, sonst sind alle
	-- Spielstände "weg" (sie liegen dann unter dem alten Namen).
	-----------------------------------------------------------------------
	ProfileStoreName = "DinoProfiles_v1",
	ProfileKeyPrefix = "Player_",
	TradeJournalStoreName = "DinoTradeJournal_v1",
	TradeKeyPrefix = "Trade_",

	-----------------------------------------------------------------------
	-- Studio
	--   "auto": echte DataStores, wenn der API-Zugriff funktioniert, sonst Mock im Speicher
	--   "mock": in Studio immer Mock (nichts wird dauerhaft gespeichert)
	--   "live": in Studio immer echte DataStores (Fehler -> Spieler wird gekickt)
	-- Auf echten Servern wird NIE ein Mock benutzt.
	-----------------------------------------------------------------------
	StudioMode = "auto",
	--- 12.12.2026: Eigener Spielstand für Studio-Tests. Mit Studio-Zugriff auf API-Dienste speichert Studio echt,
	--- aber unter "<Name><Suffix>" (z. B. DinoProfiles_v1_Studio): Test-Fortschritt bleibt zwischen Studio-Sitzungen
	--- erhalten und berührt die Spielstände im Live-Spiel nie. "" = Studio benutzt dieselben Spielstände wie live.
	StudioStoreSuffix = "_Studio",
	--- Künstliche Verzögerung des Mocks in Sekunden (macht Wartezeiten wie beim echten Store sichtbar).
	MockLatencySeconds = 0.05,
	--- Anteil der Mock-Anfragen, die absichtlich fehlschlagen (0..1). Nur zum Testen der Fehlerpfade.
	MockFailureRate = 0,

	-----------------------------------------------------------------------
	-- Speichern
	-----------------------------------------------------------------------
	--- Autosave pro Spieler alle N Sekunden. Jeder Autosave erneuert auch die Sitzungssperre.
	AutosaveInterval = 60,
	--- Zufällige Streuung des ersten Autosaves (verteilt die Last).
	AutosaveJitter = 10,
	--- Wartezeit bis zum nächsten Versuch, wenn ein Autosave fehlschlug.
	AutosaveRetryInterval = 15,
	--- saveNow() schreibt pro Spieler höchstens alle N Sekunden (Schutz des Anfrage-Budgets).
	--- Handel und Käufe umgehen diese Bremse.
	SaveNowMinInterval = 10,

	-----------------------------------------------------------------------
	-- Sitzungssperre
	-----------------------------------------------------------------------
	--- Eine fremde Sperre gilt als verwaist, wenn sie so lange nicht erneuert wurde.
	--- Muss deutlich grösser sein als AutosaveInterval + Wiederholungen.
	LockStaleSeconds = 180,
	--- Abstand zwischen Ladeversuchen, solange ein anderer Server die Sperre hält.
	LoadLockRetryDelay = 6,
	--- So lange wartet ein beitretender Spieler höchstens auf die Freigabe, dann Kick mit Hinweis.
	LoadLockMaxWait = 72,
	--- So viele fehlgeschlagene DataStore-Aufrufe (jeder mit eigenen Wiederholungen) beim Laden, dann Kick.
	LoadMaxFailedCalls = 3,
	--- So lange wartet ein Beitritt auf die eigene, noch speichernde frühere Sitzung im selben Server.
	LoadMutexMaxWait = 90,
	--- So lange versucht der Server nach dem Verlassen höchstens, den Spielstand zu speichern.
	ReleaseMaxSeconds = 120,
	ReleaseRetryDelay = 5,
	--- Zeitlimit für game:BindToClose (Roblox erlaubt 30 s).
	ShutdownSeconds = 25,

	-----------------------------------------------------------------------
	-- Wiederholungen bei DataStore-Fehlern (pro Aufruf)
	-----------------------------------------------------------------------
	RetryAttempts = 4,
	RetryBaseDelay = 1, -- 1 s, 2 s, 4 s, ...
	RetryMaxDelay = 8,
	--- So lange wird höchstens auf freies Anfrage-Budget gewartet, bevor trotzdem angefragt wird.
	BudgetMaxWait = 10,

	-----------------------------------------------------------------------
	-- Handel
	-----------------------------------------------------------------------
	TradeMaxDinosPerSide = 12,
	--- Höchstzahl gleichzeitig offener (ungeklärter) Handel pro Profil.
	MaxPendingTrades = 4,
	--- Versuche für den Journal-Eintrag (der Moment, in dem der Handel gilt).
	TradeJournalAttempts = 3,
	--- Abstand, in dem ungeklärte Handel im Hintergrund erneut geprüft werden.
	TradeResolveInterval = 30,

	-----------------------------------------------------------------------
	-- Grenzen der Daten
	-----------------------------------------------------------------------
	--- Inventarplätze eines neuen Profils. Shared.Config: Draw.inventory.startSlots
	DefaultInventorySlots = fromShared(100, "Draw", "inventory", "startSlots") :: number,
	--- Technische Obergrenze der Inventarplätze (DataStore-Grösse, siehe docs/speichern.md).
	MaxInventorySlots = 5000,
	--- Höchstzahl Dinos pro addDinos/exchange-Aufruf.
	MaxDinosPerCall = 50,

	--- Begleiter-Slots eines neuen Profils. Shared.Config: Companions.freeSlots
	DefaultCompanionSlots = fromShared(3, "Companions", "freeSlots") :: number,
	MaxCompanionSlots = 20,

	TeamSize = 3,

	--- Shared.Config: Leveling.maxLevel
	MaxDinoLevel = fromShared(999, "Leveling", "maxLevel") :: number,
	--- Shared.Config: Leveling.fossilize.requiredLevel
	FossilizeRequiredLevel = fromShared(999, "Leveling", "fossilize", "requiredLevel") :: number,
	MaxDinoXp = 1e12,

	--- Erlaubte Varianten. Shared.Config: Variants.byId
	Variants = readVariants(),

	--- Gewählte Siegesanimation eines neuen Profils. Shared.Config: Battle.defaultVictoryAnimationId
	DefaultVictoryAnimation = fromShared("RoarShockwave", "Battle", "defaultVictoryAnimationId") :: string,

	MaxCurrency = 1e15,
	--- Münzen-Wirtschaft 08.12.2026: Höchststand der Münzen (profile.coins) und Höchstzahl freigeschalteter
	--- Wirkungen (profile.unlocks).
	MaxCoins = 1e15,
	MaxUnlocks = 32,
	--- Eier statt Packs 09.12.2026: Münzen eines neuen Profils. Shared.Config: Eggs.startCoins
	DefaultStartCoins = readStartCoins(300),
	--- Eier statt Packs 09.12.2026: höchste Stufe je Zeitalter in profile.ageProgress (Eggs.BOSS_STEP) und
	--- höchste Zahl Einträge (Zeitalter).
	MaxAgeStep = 4,
	MaxAges = 16,
	--- Grösste Zahl, die noch als ganze Zahl gespeichert wird.
	MaxSafeInteger = 9007199254740991,

	MaxParkPlacements = 60,
	--- Rebirth/Welten 07.12.2026: höchste Rebirth-Zahl (= Config/Rebirth.luau maxCount) und höchste Zahl offener Welten.
	MaxRebirths = 999,
	MaxWorlds = 16,
	--- mega fast-paced 08.12.2026: höchstens so viele gemerkte Gratis-Dinos (profile.rebirth.gifts) pro Durchgang.
	MaxRebirthGifts = 100,
	--- Welle D 08.12.2026 (Rebirth-Traits): höchstens so viele verschiedene Traits, Stapel pro Trait und Karten pro
	--- Angebot (Config/Traits.luau offerSize = 3; 5 lässt Spielraum für spätere Änderungen).
	MaxTraits = 300,
	MaxTraitStacks = 999,
	MaxTraitOffer = 5,
	MaxFossilTrophies = 2000,
	MaxTrophies = 500,
	MaxSeasonTier = 500,
	MaxSeasonXp = 1e9,
	--- Höchstzahl gemerkter Kauf-Belege (PurchaseId). Ältere fallen heraus.
	ReceiptHistoryMax = 200,
	MaxSettings = 32,
	MaxSettingStringLength = 64,
	MaxTutorialFlags = 64,
	MaxStats = 64,
	MaxPotionTypes = 16,
	--- Längste erlaubte Tranklaufzeit ab jetzt, in Sekunden (1 Jahr).
	MaxPotionSeconds = 365 * 24 * 60 * 60,
	MaxPotionStock = 100000,
	--- Höchstlänge von IDs (dinoId, Trank-ID, Schlüssel usw.).
	MaxIdLength = 64,

	--- Ab so vielen Dinos wird beim Speichern die echte Grösse gemessen.
	SizeCheckMinDinos = 1000,
	--- Warnung, wenn ein Profil grösser wird (DataStore-Grenze: 4'194'304 Zeichen).
	SizeWarnBytes = 3000000,

	-----------------------------------------------------------------------
	-- Texte für Spieler (Deutsch)
	-----------------------------------------------------------------------
	Messages = {
		LoadFailed = "Dein Spielstand konnte nicht geladen werden. Damit nichts verloren geht, wurdest du getrennt. Bitte versuche es in ein paar Minuten erneut.",
		LoadLocked = "Dein Spielstand wird noch auf einem anderen Server gespeichert. Bitte tritt in ein bis drei Minuten erneut bei.",
		LoadBusy = "Dein Spielstand wird auf diesem Server noch gespeichert. Bitte tritt in einer Minute erneut bei.",
		LoadCorrupt = "Dein Spielstand konnte nicht gelesen werden. Es wurde nichts überschrieben. Bitte melde dich beim Support.",
		LoadNewer = "Dieser Server läuft mit einer älteren Spielversion. Bitte tritt erneut bei.",
		LockLost = "Dein Spielstand wurde auf einem anderen Server geöffnet. Bitte tritt erneut bei.",
	},
}

return DataConfig
