--!strict
--[[
	Data/init.luau – der Spielstand-Dienst. EINZIGER Weg, Spielerdaten zu lesen und zu ändern.

	    local Data = require(game:GetService("ServerScriptService").Server.Data)

	Der Dienst startet sich beim ersten require() selbst (Laden beim Beitritt, Autosave,
	Speichern beim Verlassen und bei BindToClose). Es reicht also, ihn irgendwo zu laden.

	GRUNDREGELN FÜR ANDERE SYSTEME
	- Lesen:  Data.getProfile(player) liefert das Profil (oder nil, solange nicht geladen).
	          Die Tabelle NIE direkt ändern.
	- Ändern: nur über die Funktionen hier. Jede prüft ihre Eingaben und ändert entweder
	          alles oder nichts. Keine wartet (ausser saveNow, processReceipt, executeTrade,
	          waitForProfile, readProfileAsync), deshalb sind mehrere Aufrufe direkt
	          hintereinander zusammen unteilbar.
	- Der Client schickt nur Wünsche. Der Server prüft und ruft dann diese Funktionen auf.
	- Rückgaben: zuerst der Erfolg (true/false oder ein Wert), danach ein Fehlercode (Text)
	  wie "notLoaded", "inventoryFull", "notOwned", "inTrade", "locked", "insufficientFunds".

	Vollständige Beschreibung mit Beispielen: docs/speichern.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.DataConfig)
local Migrations = require(script.Migrations)
local ProfileOps = require(script.ProfileOps)
local Sessions = require(script.Sessions)
local Signal = require(script.Signal)
local Store = require(script.Store)
local Trade = require(script.Trade)

local ProfileTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"):WaitForChild("Profile"))
-- Rebirth-Bonus 10.12.2026: Münz- und Fossil-Faktor (Rebirth.getCoinFactor/getFossilFactor) in addCoins/addCurrency
local RebirthConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Rebirth"))
-- 16.12.2026: Geld-Trank / Knochen-Trank (Config/IncomePotions) wirken in addCoins/addCurrency
local IncomePotions = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("IncomePotions"))

local Dragons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons")) :: any

type Profile = ProfileTypes.Profile
type DinoInstance = ProfileTypes.DinoInstance
type Session = Sessions.Session

export type DinoSpec = ProfileOps.DinoSpec
export type ExchangeRequest = ProfileOps.ExchangeRequest
export type BattleOptions = ProfileOps.BattleOptions
export type RebirthSpec = ProfileOps.RebirthSpec
export type RebirthResult = ProfileOps.RebirthResult

local Data = {}

Data.Config = Config

---------------------------------------------------------------------------
-- Signale
---------------------------------------------------------------------------

--- Fire(player, profile): Profil ist geladen. Ab jetzt funktionieren alle Funktionen für den Spieler.
Data.ProfileLoaded = Sessions.ProfileLoaded
--- Fire(player, profile): direkt vor dem letzten Speichern. Empfänger dürfen noch ändern,
--- müssen das aber sofort tun (ohne zu warten). Danach nimmt die API nichts mehr an.
Data.ProfileReleasing = Sessions.ProfileReleasing
--- Fire(player, what): das Profil wurde geändert. `what` nennt den Bereich: "dinos", "currency",
--- "team", "companions", "park", "lexicon", "battle", "seasonPass", "potions", "receipt",
--- "settings", "tutorial", "stats", "trophies", "inventory", "trade", "update",
--- "rebirth", "worlds" (Rebirth/Welten 07.12.2026), "coins", "unlocks" (Münzen-Wirtschaft 08.12.2026),
--- "ages" (Eier statt Packs 09.12.2026: profile.ageProgress, auch nach dem Rebirth).
Data.ProfileChanged = Sessions.ProfileChanged
--- Münzen-Wirtschaft 08.12.2026. Fire(player, newBalance, delta, reason): die Münzen haben sich geändert
--- (delta < 0 = ausgegeben; Rebirth: auf 0). InventoryService schickt daraufhin `Inventory.Coins` an den Client.
--- reason: Text des Aufrufers ("sell", "battle", "pet", "rebirth" ...), nur für Anzeige und Logs.
Data.CoinsChanged = Signal.new()

---------------------------------------------------------------------------
-- Interne Helfer
---------------------------------------------------------------------------

--- Grund einer Münz-Änderung (kurzer Text), sonst "unknown".
local function readReason(reason: any): string
	if type(reason) == "string" and #reason > 0 and #reason <= Config.MaxIdLength then
		return reason
	end
	return "unknown"
end

local function getActive(player: Player): Session?
	if typeof(player) ~= "Instance" then
		return nil
	end
	local session = Sessions.getActive(player)
	-- 21.12.2026: eigenes Konto der Drachenwelt. Bei jedem Zugriff geprüft, darum passt das Konto immer zum Ort.
	if session ~= nil and ProfileOps.switchWallet(session.profile, Dragons.isActive(player)) then
		if ProfileOps.switchTeam(session.profile, Dragons.isActive(player)) then -- 22.12.2026: Team je Welt
			Sessions.touch(session, "team")
		end
		Sessions.touch(session, "coins")
		Sessions.touch(session, "currency")
		Sessions.touch(session, "companions") -- Pets verdienen je Welt anders
		Data.CoinsChanged:Fire(player, session.profile.coins, 0, "world")
	end
	return session
end

--[[
	Führt eine ProfileOps-Funktion auf dem Profil des Spielers aus und merkt die Änderung vor,
	wenn der erste Rückgabewert "wahr" ist. Ohne geladenes Profil: (false, "notLoaded").
]]
local function mutate(player: Player, what: string, operation: (...any) -> ...any, ...: any): ...any
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded"
	end
	local results = table.pack(operation(session.profile, ...))
	if results[1] then
		Sessions.touch(session, what)
	end
	return table.unpack(results, 1, results.n)
end

--[[
	Ruft `callback` auf und stellt fest, ob er gewartet hat.
	Rückgabe: (status, Ergebnisse) mit status "ok" | "error" | "yielded".
]]
local function runWithoutYield(callback: (...any) -> ...any, ...: any): (string, { [any]: any })
	local thread = coroutine.create(callback)
	local results = table.pack(coroutine.resume(thread, ...))
	if coroutine.status(thread) ~= "dead" then
		return "yielded", results
	end
	if not results[1] then
		return "error", results
	end
	return "ok", results
end

---------------------------------------------------------------------------
-- Zustand und Lesen
---------------------------------------------------------------------------

--- true, wenn das Profil des Spielers geladen ist und benutzt werden darf.
function Data.isLoaded(player: Player): boolean
	return getActive(player) ~= nil
end

--[[
	Liefert das Profil des Spielers zum LESEN, oder nil (noch nicht geladen, Laden
	fehlgeschlagen oder Spieler geht gerade). Die Tabelle nicht ändern und nicht über
	ein Warten hinweg festhalten (nach jedem Warten neu holen).
]]
function Data.getProfile(player: Player): Profile?
	local session = getActive(player)
	if session == nil then
		return nil
	end
	return session.profile
end

--[[
	Wartet, bis das Profil geladen ist, und liefert es. Liefert nil, wenn der Spieler vorher
	geht, das Laden scheitert (der Spieler wird dann gekickt) oder `timeout` Sekunden um sind
	(Standard 120).
]]
function Data.waitForProfile(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 120)
	while true do
		local session = getActive(player)
		if session ~= nil then
			return session.profile
		end
		if typeof(player) ~= "Instance" or not player:IsDescendantOf(game) then
			return nil
		end
		local existing = Sessions.get(player)
		if existing ~= nil and existing.state ~= "loading" then
			return nil
		end
		if os.clock() >= deadline then
			return nil
		end
		task.wait(0.1)
	end
end

--- Setzt eine Zusatzprüfung für Dino-IDs: validator(dinoId, isHybrid) -> boolean.
--- Ohne Prüfer wird nur das Format geprüft. nil entfernt den Prüfer.
function Data.setDinoIdValidator(validator: ((dinoId: string, isHybrid: boolean) -> boolean)?)
	ProfileOps.setDinoIdValidator(validator)
end

--- true, wenn in Studio der Mock-Speicher benutzt wird (nichts bleibt dauerhaft gespeichert).
function Data.isUsingMockStore(): boolean
	return Store.isMock()
end

---------------------------------------------------------------------------
-- Dinos
---------------------------------------------------------------------------

function Data.hasDino(player: Player, uid: string): boolean
	local session = getActive(player)
	return session ~= nil and type(uid) == "string" and session.profile.dinos[uid] ~= nil
end

--- Liefert den Dino zum Lesen, oder nil.
function Data.getDino(player: Player, uid: string): DinoInstance?
	local session = getActive(player)
	if session == nil or type(uid) ~= "string" then
		return nil
	end
	return session.profile.dinos[uid]
end

--- Dinos im Inventar (21.12.2026: ohne die Ausstellungsstücke im Park).
function Data.getDinoCount(player: Player): number
	local session = getActive(player)
	if session == nil then
		return 0
	end
	return ProfileOps.getInventoryCount(session.profile)
end

--- Freie Inventarplätze (Plätze für eingehende Dinos laufender Handel sind schon abgezogen).
function Data.getFreeSlots(player: Player): number
	local session = getActive(player)
	if session == nil then
		return 0
	end
	return ProfileOps.getFreeSlots(session.profile)
end

--[[
	Fügt einen Dino hinzu. Die uid erzeugt der Dienst. Der Dino wird automatisch ins Lexikon
	eingetragen.
	Rückgabe: (uid, nil, isNewLexiconEntry) oder (nil, Fehlercode).
	Fehlercodes: "notLoaded", "inventoryFull", "invalidDinoId", "unknownDinoId",
	"invalidVariant", "invalidLevel", "invalidXp", "invalidArgument".
]]
function Data.addDino(player: Player, spec: DinoSpec): (string?, string?, boolean?)
	local session = getActive(player)
	if session == nil then
		return nil, "notLoaded", nil
	end
	local uids, err, isNew = ProfileOps.addDinos(session.profile, { spec }, os.time(), false)
	if uids == nil or isNew == nil then
		return nil, err, nil
	end
	Sessions.touch(session, "dinos")
	return uids[1], nil, isNew[1]
end

--[[
	Fügt mehrere Dinos hinzu: ALLE oder KEINEN (z. B. Triple Open, Packs).
	Rückgabe: (uids, nil, isNew) oder (nil, Fehlercode). isNew[i] = neuer Lexikon-Eintrag.
]]
function Data.addDinos(player: Player, specs: { DinoSpec }): ({ string }?, string?, { boolean }?)
	local session = getActive(player)
	if session == nil then
		return nil, "notLoaded", nil
	end
	local uids, err, isNew = ProfileOps.addDinos(session.profile, specs, os.time(), false)
	if uids == nil then
		return nil, err, nil
	end
	Sessions.touch(session, "dinos")
	return uids, nil, isNew
end

--[[
	Entfernt einen Dino (samt Verweisen in Team, Begleitern und Park).
	Dinos im Handel ("inTrade") können nie entfernt werden. Vom Spieler geschützte Dinos
	("locked") nur mit allowLocked = true.
	Rückgabe: (true, nil, entfernterDino) oder (false, Fehlercode).
]]
function Data.removeDino(player: Player, uid: string, allowLocked: boolean?): (boolean, string?, DinoInstance?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil
	end
	local ok, err, removed = ProfileOps.removeDinos(session.profile, { uid }, allowLocked)
	if not ok or removed == nil then
		return false, err, nil
	end
	Sessions.touch(session, "dinos")
	return true, nil, removed[1]
end

--- Entfernt mehrere Dinos: ALLE oder KEINEN. Rückgabe: (true, nil, entfernteDinos) oder (false, Fehlercode).
function Data.removeDinos(
	player: Player,
	uids: { string },
	allowLocked: boolean?
): (boolean, string?, { DinoInstance }?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil
	end
	local ok, err, removed = ProfileOps.removeDinos(session.profile, uids, allowLocked)
	if not ok then
		return false, err, nil
	end
	Sessions.touch(session, "dinos")
	return true, nil, removed
end

--[[
	Tausch in EINEM unteilbaren Schritt: Dinos verbrauchen, Währung abziehen/gutschreiben,
	neue Dinos hinzufügen. Entweder passiert alles oder nichts.

	    request = {
	        remove = { uid, ... },       -- optional
	        spend = 250,                 -- optional, Zweitwährung
	        earn = 0,                    -- optional
	        add = { { dinoId = ..., variant = ..., isHybrid = ... }, ... },   -- optional
	        allowLocked = false,         -- optional
	    }

	Rückgabe: (true, nil, neueUids, isNew) oder (false, Fehlercode).
	Für Fusion (2 Eltern + Kosten -> Hybrid), Verkauf (Dinos -> Währung), Pack-Kauf (Währung -> Dinos).
]]
function Data.exchange(player: Player, request: ExchangeRequest): (boolean, string?, { string }?, { boolean }?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil, nil
	end
	local coinsBefore = tonumber(session.profile.coins) or 0
	local teamBefore = #session.profile.team
	local ok, err, uids, isNew = ProfileOps.exchange(session.profile, request, os.time())
	if not ok then
		return false, err, nil, nil
	end
	Sessions.touch(session, "dinos")
	-- 19.12.2026: Fusion darf Dinos aus dem Team verbrauchen; Team-Anzeigen neu laden lassen
	if #session.profile.team ~= teamBefore then
		Sessions.touch(session, "team")
	end
	Sessions.touch(session, "currency")
	-- Münzen-Wirtschaft 08.12.2026: earnCoins/spendCoins im selben Schritt (Verkauf in Münzen)
	local coinsAfter = tonumber(session.profile.coins) or 0
	if coinsAfter ~= coinsBefore then
		Sessions.touch(session, "coins")
		local reason = if type(request) == "table" and type(request.reason) == "string" then request.reason else "exchange"
		Data.CoinsChanged:Fire(player, coinsAfter, coinsAfter - coinsBefore, readReason(reason))
	end
	return true, nil, uids, isNew
end

--- Setzt Level und XP eines Dinos (1..Max-Level, XP >= 0). Aktualisiert stats.highestLevel.
function Data.setDinoProgress(player: Player, uid: string, level: number, xp: number): (boolean, string?)
	return mutate(player, "dinos", ProfileOps.setDinoProgress, uid, level, xp)
end

--- Setzt oder löst den Spieler-Schutz eines Dinos (geschützt = nicht verkaufbar, nicht handelbar).
function Data.setDinoLocked(player: Player, uid: string, locked: boolean): (boolean, string?)
	return mutate(player, "dinos", ProfileOps.setDinoLocked, uid, locked)
end

--- Fossilisiert einen Dino auf Max-Level (Kennzeichen + Fossil-Trophäe). Einmal pro Dino.
--- Fehlercodes: "notOwned", "inTrade", "alreadyFossilized", "levelTooLow", "limitReached".
function Data.fossilizeDino(player: Player, uid: string): (boolean, string?)
	return mutate(player, "dinos", ProfileOps.fossilizeDino, uid, os.time())
end

--- Setzt die Zahl der Inventarplätze (schrumpft nie, höchstens Config.MaxInventorySlots).
function Data.setInventorySlots(player: Player, slots: number): (boolean, string?)
	return mutate(player, "inventory", ProfileOps.setInventorySlots, slots)
end

--- Erhöht die Zahl der Inventarplätze um `amount`.
function Data.addInventorySlots(player: Player, amount: number): (boolean, string?)
	return mutate(player, "inventory", ProfileOps.addInventorySlots, amount)
end

---------------------------------------------------------------------------
-- Zweitwährung
---------------------------------------------------------------------------

function Data.getCurrency(player: Player): number
	local session = getActive(player)
	if session == nil then
		return 0
	end
	return session.profile.currency
end

--- Rebirth-Stufe aus einer aktiven Sitzung (0 ohne Profil).
local function rebirthCountOf(session: any): number
	local record = if session then session.profile.rebirth else nil
	return if type(record) == "table" then tonumber(record.count) or 0 else 0
end

--- 16.12.2026: Bruchteile aus dem Trank-Bonus pro Spieler und Währung (nur Arbeitsspeicher). Sonst ginge der Bonus bei
--- kleinen Beträgen (Pet-Einkommen pro Takt, z. B. 3 × 1,2 = 3,6 -> 3) durch das Abrunden verloren.
local potionCarry: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

--[[
	16.12.2026 (Wunsch des Nutzers): Geld-Trank / Knochen-Trank (Config/IncomePotions). Gibt den Betrag mit Trank-Bonus
	zurück (ganze Zahl), wenn der Trank für `currency` ("coins" | "bones") gerade wirkt und der Grund zählt; sonst `amount`.
	Wartet nie.
]]
local function applyIncomePotion(player: Player, session: any, currency: string, amount: number, reason: string?): number
	if session == nil or type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return amount
	end
	local def = IncomePotions.byCurrency[currency]
	if def == nil then
		return amount
	end
	local potions = session.profile.potions
	local potion = if type(potions) == "table" then potions[def.id] else nil
	local expiresAt = if type(potion) == "table" then tonumber(potion.expiresAt) else nil
	local factor = IncomePotions.factor(currency, reason, expiresAt, os.time())
	if factor <= 1 then
		return amount
	end
	local carry = potionCarry[player]
	if carry == nil then
		carry = {}
		potionCarry[player] = carry
	end
	local exact = amount * factor + (carry[currency] or 0)
	local whole = math.floor(exact)
	carry[currency] = math.clamp(exact - whole, 0, 0.999999)
	return math.max(whole, math.floor(amount))
end

--[[
	Shop-Neubau 18.12.2026: 2× Münzen aus Paketen (Config/ShopPacks.coinBoost, Trank-Eintrag "CoinDouble" in
	profile.potions). Wirkt bei denselben Gründen wie der Geld-Trank (Kampf, Raid, Trainer, Pets online). Wartet nie.
]]
local coinBoostConfig: any = nil
local function applyCoinBoost(session: any, amount: number, reason: string?): number
	if coinBoostConfig == nil then
		local ok, cfg = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ShopPacks") :: ModuleScript)
		end)
		coinBoostConfig = if ok and type(cfg) == "table" and type(cfg.coinBoost) == "table" then cfg.coinBoost else false
	end
	local cfg = coinBoostConfig
	if cfg == false or session == nil or type(reason) ~= "string" or cfg.reasons[reason] ~= true then
		return amount
	end
	local potions = session.profile.potions
	local potion = if type(potions) == "table" then potions[cfg.id] else nil
	local expiresAt = if type(potion) == "table" then tonumber(potion.expiresAt) or 0 else 0
	local factor = tonumber(cfg.multiplier) or 1
	if expiresAt <= os.time() or factor <= 1 or factor > 10 then
		return amount
	end
	return math.floor(amount * factor)
end

--[[
	Schreibt Währung (Fossilien) gut (ganze Zahl >= 0). Rebirth-Bonus 10.12.2026 (Entscheid des Nutzers): mit einem
	Grund aus Rebirth.fossilFactorReasons (Kampf, Raid, Trainer, Spielzeit) × Fossil-Faktor der Rebirth-Stufe
	(+15 % pro Rebirth), abgerundet. Rückgabe: (ok, Fehlercode?, gutgeschriebener Betrag).
	dragon (21.12.2026): true = Crystals, false = Fossilien, nil = Währung der Welt, in der der Spieler gerade ist.
]]
function Data.addCurrency(player: Player, amount: number, reason: string?, dragon: boolean?): (boolean, string?, number)
	local credit = amount
	if RebirthConfig.fossilFactorApplies(reason) and type(amount) == "number" and amount == amount and amount > 0 then
		local factor = RebirthConfig.getFossilFactor(rebirthCountOf(getActive(player)))
		if factor > 1 and factor < math.huge then
			credit = math.floor(amount * factor)
		end
	end
	-- 16.12.2026: Knochen-Trank (+30 %, Config/IncomePotions; nur Kampf, Raid, Trainer)
	if type(credit) == "number" and credit == credit and credit > 0 and credit % 1 == 0 then
		credit = applyIncomePotion(player, getActive(player), "bones", credit, reason)
	end
	local ok, err = mutate(player, "currency", ProfileOps.onWallet, dragon, ProfileOps.addCurrency, credit)
	return ok == true, err, if ok == true and type(credit) == "number" then credit else 0
end

--- Zieht Währung ab. Bei zu wenig Guthaben: (false, "insufficientFunds"), nichts wird geändert.
function Data.spendCurrency(player: Player, amount: number): (boolean, string?)
	return mutate(player, "currency", ProfileOps.spendCurrency, amount)
end

---------------------------------------------------------------------------
-- Münzen (Hauptwährung, Münzen-Wirtschaft 08.12.2026)
---------------------------------------------------------------------------

--- Münzen müssen ganze Zahlen sein: Bruchteile (z. B. Pet-Einkommen pro Takt) sammelt der Aufrufer selbst.
local function readCoinAmount(amount: any): number?
	if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount == math.huge then
		return nil
	end
	return math.floor(amount)
end

--- Aktueller Münzstand (0 ohne geladenes Profil).
function Data.getCoins(player: Player): number
	local session = getActive(player)
	if session == nil then
		return 0
	end
	return tonumber(session.profile.coins) or 0
end

--[[
	Schreibt Münzen gut (wartet nie). `amount` >= 0, Bruchteile werden abgerundet. Höchststand Config.MaxCoins.
	Rückgabe: (neuer Stand, Fehlercode?, gutgeschriebener Betrag mit Rebirth-Bonus). Bei Fehler ("notLoaded",
	"invalidAmount") ist nichts geändert und der erste Wert der unveränderte Stand (0 ohne Profil). Nie vom Client
	übernommene Beträge übergeben.

	    local coins = Data.addCoins(player, 25, "pet")

	dragon (21.12.2026): true = Scales, false = Münzen, nil = Währung der Welt, in der der Spieler gerade ist.
]]
function Data.addCoins(player: Player, amount: number, reason: string?, dragon: boolean?): (number, string?, number)
	local session = getActive(player)
	if session == nil then
		return 0, "notLoaded", 0
	end
	local whole = readCoinAmount(amount)
	if whole == nil then
		return tonumber(session.profile.coins) or 0, "invalidAmount", 0
	end
	if whole == 0 then
		return tonumber(session.profile.coins) or 0, nil, 0
	end
	-- Rebirth-Bonus 10.12.2026 (Nutzer: "25 % mehr Geld" pro Rebirth): Einkommen (Rebirth.coinFactorReasons)
	-- × Münz-Faktor der Rebirth-Stufe, abgerundet.
	if RebirthConfig.coinFactorApplies(reason) then
		local factor = RebirthConfig.getCoinFactor(rebirthCountOf(session))
		if factor > 1 then
			whole = readCoinAmount(math.floor(whole * factor)) or whole
		end
	end
	-- 16.12.2026: Geld-Trank (+20 %, Config/IncomePotions; Kampf, Raid, Trainer, Pets online)
	whole = readCoinAmount(applyIncomePotion(player, session, "coins", whole, reason)) or whole
	-- Shop-Neubau 18.12.2026: 2× Münzen (Starter-/Rebirth-Paket)
	whole = readCoinAmount(applyCoinBoost(session, whole, reason)) or whole
	local active = Dragons.inWallet(session.profile)
	local target = if dragon == nil then active else dragon
	local before = Dragons.balanceOf(session.profile, target)
	local ok, err, balance = ProfileOps.onWallet(session.profile, target, ProfileOps.addCoins, whole)
	if not ok or balance == nil then
		return before, err or "failed", 0
	end
	Sessions.touch(session, "coins")
	if balance ~= before and target == active then
		Data.CoinsChanged:Fire(player, balance, balance - before, readReason(reason))
	end
	return balance, nil, math.max(balance - before, 0)
end

--[[
	Zieht Münzen ab (wartet nie). Rückgabe: (true) oder (false, Fehlercode: "notLoaded", "invalidAmount",
	"insufficientCoins"). Bei zu wenig Guthaben ist nichts geändert.
]]
function Data.spendCoins(player: Player, amount: number, reason: string?): (boolean, string?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded"
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount == math.huge or amount % 1 ~= 0 then
		return false, "invalidAmount"
	end
	if amount == 0 then
		return true, nil
	end
	local before = tonumber(session.profile.coins) or 0
	local ok, err, balance = ProfileOps.spendCoins(session.profile, amount)
	if not ok or balance == nil then
		return false, err or "failed"
	end
	Sessions.touch(session, "coins")
	Data.CoinsChanged:Fire(player, balance, balance - before, readReason(reason))
	return true, nil
end

---------------------------------------------------------------------------
-- Freischaltungen (kein Gamepass-Besitz, Münzen-Wirtschaft 08.12.2026)
---------------------------------------------------------------------------

--- true, wenn die dauerhafte Freischaltung `key` im Profil steht (z. B. "AutoOpen" nach 60 Min. Spielzeit).
function Data.hasUnlock(player: Player, key: string): boolean
	local session = getActive(player)
	if session == nil then
		return false
	end
	local unlocks = session.profile.unlocks
	return type(unlocks) == "table" and unlocks[key] == true
end

--- Setzt oder löscht eine Freischaltung. Rückgabe: (true, nil, neu) oder (false, Fehlercode).
--- ProfileChanged feuert mit "unlocks".
function Data.setUnlock(player: Player, key: string, value: boolean): (boolean, string?, boolean?)
	return mutate(player, "unlocks", ProfileOps.setUnlock, key, value)
end

---------------------------------------------------------------------------
-- Team, Begleiter, Park
---------------------------------------------------------------------------

--- Setzt das Kampf-Team: Liste von 0 bis 3 eigenen uids, ohne Doppelte.
function Data.setTeam(player: Player, uids: { string }): (boolean, string?)
	return mutate(player, "team", ProfileOps.setTeam, uids)
end

--- Setzt die Begleiter: Liste eigener uids, höchstens profile.companionSlots.
function Data.setCompanions(player: Player, uids: { string }): (boolean, string?)
	return mutate(player, "companions", ProfileOps.setCompanions, uids)
end

--- Setzt die Zahl der Begleiter-Slots (0..Config.MaxCompanionSlots).
function Data.setCompanionSlots(player: Player, slots: number): (boolean, string?)
	return mutate(player, "companions", ProfileOps.setCompanionSlots, slots)
end

--- Räumt einen kaputten Park-Platz (nur ParkService).
function Data.clearParkSlot(player: Player, slotKey: string): (boolean, string?)
	return mutate(player, "park", ProfileOps.clearParkSlot, slotKey)
end

--- Setzt die ganze Park-Auswahl (Liste von uids, Reihenfolge = Platz). Regeln: ProfileOps.setParkDisplay.
function Data.setParkDisplay(player: Player, uids: { string }, capacity: number, prefix: string?): (boolean, string?)
	return mutate(player, "park", ProfileOps.setParkDisplay, uids, capacity, prefix)
end

--- Lässt ein Ausstellungsstück im Park frei (Dino ist danach weg).
function Data.releaseParkDino(player: Player, uid: string): (boolean, string?)
	return mutate(player, "park", ProfileOps.releaseParkDino, uid)
end

--- uid -> true für alle Ausstellungsstücke im Park, sie liegen nicht im Inventar (nur lesen; `profile` von Data.getProfile).
function Data.exhibitSet(profile: any): { [string]: boolean }
	return ProfileOps.exhibitSet(profile)
end

---------------------------------------------------------------------------
-- Lexikon
---------------------------------------------------------------------------

--- Trägt eine Kombination ins Lexikon ein (addDino macht das schon selbst).
--- Rückgabe: (istNeu, Fehlercode). (false, nil) heisst: stand schon drin.
function Data.markLexicon(player: Player, dinoId: string, variant: string, isHybrid: boolean): (boolean, string?)
	return mutate(player, "lexicon", ProfileOps.markLexicon, dinoId, variant, isHybrid)
end

---------------------------------------------------------------------------
-- Kampf und Glück
---------------------------------------------------------------------------

--[[
	Verbucht ein Kampfergebnis in einem Schritt: Siege/Niederlagen, Siegesserie, Glücks-Siege.
	options (alle Standard true): countsForRecord, countsForStreak, countsForLuck.
	Beispiel Boss-Raid: { countsForRecord = false, countsForStreak = false }.
]]
function Data.recordBattleResult(player: Player, won: boolean, options: BattleOptions?): (boolean, string?)
	return mutate(player, "battle", ProfileOps.recordBattleResult, won, options)
end

---------------------------------------------------------------------------
-- Saison-Pass
---------------------------------------------------------------------------

--- Stellt den Pass auf die Saison `seasonId`. Bei einer anderen Saison wird der Fortschritt
--- zurückgesetzt. Rückgabe: (true) wenn zurückgesetzt, (false, nil) wenn schon aktuell.
function Data.startSeason(player: Player, seasonId: string): (boolean, string?)
	return mutate(player, "seasonPass", ProfileOps.startSeason, seasonId)
end

function Data.addSeasonXp(player: Player, amount: number): (boolean, string?)
	return mutate(player, "seasonPass", ProfileOps.addSeasonXp, amount)
end

function Data.setSeasonPremium(player: Player, premium: boolean): (boolean, string?)
	return mutate(player, "seasonPass", ProfileOps.setSeasonPremium, premium)
end

--- Markiert eine Stufe als eingelöst (track = "free" | "premium"). Erst bei true die Belohnung
--- vergeben (im selben Schritt, ohne dazwischen zu warten).
--- Fehlercodes: "alreadyClaimed", "notPremium", "invalidArgument".
--- 16.12.2026 (Wunsch des Nutzers): premiumOverride = true, wenn SeasonPassService Premium über VIP oder
--- Sitzungs-Premium bestätigt hat (nur Server-Aufrufer).
function Data.claimSeasonTier(player: Player, track: string, tier: number, premiumOverride: boolean?): (boolean, string?)
	return mutate(player, "seasonPass", ProfileOps.claimSeasonTier, track, tier, premiumOverride == true)
end

---------------------------------------------------------------------------
-- Tränke
---------------------------------------------------------------------------

--- Verlängert die Wirkzeit eines Tranks. Rückgabe: (Ablaufzeit als Server-Unixzeit) oder (nil, Fehlercode).
function Data.addPotionTime(player: Player, potionId: string, seconds: number): (number?, string?)
	local session = getActive(player)
	if session == nil then
		return nil, "notLoaded"
	end
	local expiresAt, err = ProfileOps.addPotionTime(session.profile, potionId, seconds, os.time())
	if expiresAt == nil then
		return nil, err
	end
	Sessions.touch(session, "potions")
	return expiresAt, nil
end

--- Legt Tränke in den Vorrat (noch nicht aktiv).
function Data.addPotionStock(player: Player, potionId: string, count: number): (boolean, string?)
	return mutate(player, "potions", ProfileOps.addPotionStock, potionId, count)
end

--- Benutzt einen Trank aus dem Vorrat. Rückgabe: (Ablaufzeit) oder (nil, Fehlercode; "noStock").
function Data.usePotionFromStock(player: Player, potionId: string, seconds: number): (number?, string?)
	local session = getActive(player)
	if session == nil then
		return nil, "notLoaded"
	end
	local expiresAt, err = ProfileOps.usePotionFromStock(session.profile, potionId, seconds, os.time())
	if expiresAt == nil then
		return nil, err
	end
	Sessions.touch(session, "potions")
	return expiresAt, nil
end

--- Ablaufzeit eines Tranks als Server-Unixzeit (0 = nie aktiv).
function Data.getPotionExpiry(player: Player, potionId: string): number
	local session = getActive(player)
	if session == nil or type(potionId) ~= "string" then
		return 0
	end
	local potion = session.profile.potions[potionId]
	return if potion then potion.expiresAt else 0
end

--- true, wenn der Trank jetzt (Server-Zeit) wirkt.
function Data.isPotionActive(player: Player, potionId: string): boolean
	return Data.getPotionExpiry(player, potionId) > os.time()
end

---------------------------------------------------------------------------
-- Robux-Käufe (Developer Products)
---------------------------------------------------------------------------

function Data.hasReceipt(player: Player, purchaseId: string): boolean
	local session = getActive(player)
	return session ~= nil and ProfileOps.hasReceipt(session.profile, purchaseId)
end

--- Merkt sich eine PurchaseId (ohne zu speichern). Rückgabe: (istNeu, Fehlercode).
--- Normalerweise Data.processReceipt benutzen, das macht alles Nötige.
function Data.recordReceipt(player: Player, purchaseId: string): (boolean, string?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded"
	end
	local isNew, err = ProfileOps.recordReceipt(session.profile, purchaseId)
	if isNew then
		Sessions.touch(session, "receipt")
		session.receiptVersions[purchaseId] = session.version
	end
	return isNew, err
end

--[[
	Verarbeitet einen Developer-Product-Kauf genau EINMAL. Für MarketplaceService.ProcessReceipt:

	    MarketplaceService.ProcessReceipt = function(receiptInfo)
	        local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	        if not player then
	            return Enum.ProductPurchaseDecision.NotProcessedYet
	        end
	        local granted = Data.processReceipt(player, receiptInfo.PurchaseId, function()
	            return Data.addCurrency(player, 1500)
	        end)
	        return if granted
	            then Enum.ProductPurchaseDecision.PurchaseGranted
	            else Enum.ProductPurchaseDecision.NotProcessedYet
	    end

	Ablauf:
	  1. Ist die PurchaseId schon verbucht, wird `grant` NICHT nochmals aufgerufen.
	  2. Sonst: grant() aufrufen und die PurchaseId merken, beides im selben unteilbaren Schritt.
	     grant darf NICHT warten und soll nur Data-Funktionen aufrufen. Gibt grant false zurück
	     oder wirft einen Fehler, gilt der Kauf als nicht verarbeitet (Roblox ruft später erneut).
	  3. Sofort speichern. true gibt es erst, wenn Belohnung UND Beleg sicher im DataStore liegen.

	Rückgabe: true = PurchaseGranted melden. false = NotProcessedYet melden.
	Wartet auf das Speichern.
]]
function Data.processReceipt(player: Player, purchaseId: string, grant: () -> any): boolean
	local session = getActive(player)
	if session == nil then
		return false
	end
	if type(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 128 or type(grant) ~= "function" then
		warn(`[Data] processReceipt: ungültige Argumente (Spieler {player.Name})`)
		return false
	end
	local profile = session.profile

	if not ProfileOps.hasReceipt(profile, purchaseId) then
		local status, results = runWithoutYield(grant)
		if status == "error" then
			warn(`[Data] processReceipt {purchaseId}: grant hat einen Fehler geworfen: {tostring(results[2])}`)
			-- grant kann vor dem Fehler schon etwas geändert haben.
			ProfileOps.recount(profile)
			Sessions.touch(session, "update")
			return false
		end
		if status == "ok" and results[2] == false then
			return false
		end
		if status == "yielded" then
			-- Programmierfehler im Aufrufer. Der Beleg wird trotzdem gemerkt, damit die
			-- Belohnung auf keinen Fall doppelt vergeben wird.
			warn(
				`[Data] !!! processReceipt {purchaseId}: grant hat gewartet. Das ist nicht erlaubt (Belohnung und Beleg sind dann nicht unteilbar).`
			)
		end
		ProfileOps.recordReceipt(profile, purchaseId)
		ProfileOps.recount(profile)
		Sessions.touch(session, "receipt")
		session.receiptVersions[purchaseId] = session.version
	end

	-- Belege aus früheren Sitzungen stehen nicht in receiptVersions: sie sind schon gespeichert.
	local neededVersion = session.receiptVersions[purchaseId]
	if neededVersion == nil or session.savedVersion >= neededVersion then
		return true
	end
	Sessions.save(session, true)
	return session.savedVersion >= neededVersion
end

---------------------------------------------------------------------------
-- Einstellungen, Tutorial, Statistik, Trophäen
---------------------------------------------------------------------------

--- Setzt eine Einstellung (Text bis 64 Zeichen, Zahl oder Wahrheitswert; nil löscht).
--- Gewählte Siegesanimation: Data.setSetting(player, "victoryAnimation", "StompDust").
function Data.setSetting(player: Player, key: string, value: ProfileTypes.SettingValue?): (boolean, string?)
	return mutate(player, "settings", ProfileOps.setSetting, key, value)
end

function Data.getSetting(player: Player, key: string): ProfileTypes.SettingValue?
	local session = getActive(player)
	if session == nil or type(key) ~= "string" then
		return nil
	end
	return session.profile.settings[key]
end

function Data.setTutorialStep(player: Player, step: number): (boolean, string?)
	return mutate(player, "tutorial", ProfileOps.setTutorialStep, step)
end

function Data.setTutorialCompleted(player: Player, completed: boolean): (boolean, string?)
	return mutate(player, "tutorial", ProfileOps.setTutorialCompleted, completed)
end

function Data.setTutorialFlag(player: Player, flag: string, value: boolean): (boolean, string?)
	return mutate(player, "tutorial", ProfileOps.setTutorialFlag, flag, value)
end

--- Setzt eine Statistik (z. B. "rarityScore").
function Data.setStat(player: Player, key: string, value: number): (boolean, string?)
	return mutate(player, "stats", ProfileOps.setStat, key, value)
end

--- Erhöht eine Statistik um delta (z. B. "totalDraws").
function Data.incrementStat(player: Player, key: string, delta: number): (boolean, string?)
	return mutate(player, "stats", ProfileOps.incrementStat, key, delta)
end

--- Setzt eine Statistik nur, wenn der neue Wert grösser ist.
function Data.setStatMax(player: Player, key: string, value: number): (boolean, string?)
	return mutate(player, "stats", ProfileOps.setStatMax, key, value)
end

function Data.getStat(player: Player, key: string): number
	local session = getActive(player)
	if session == nil or type(key) ~= "string" then
		return 0
	end
	return session.profile.stats[key] or 0
end

--- Vergibt eine permanente Trophäe. Rückgabe: (istNeu, Fehlercode).
function Data.grantTrophy(player: Player, trophyId: string): (boolean, string?)
	return mutate(player, "trophies", ProfileOps.grantTrophy, trophyId, os.time())
end

---------------------------------------------------------------------------
-- Rebirth und Welten (Rebirth/Welten 07.12.2026, nur RebirthService)
---------------------------------------------------------------------------

--[[
	Rebirth des ganzen Kontos (unteilbar, wartet nie). Prüft alles, dann setzt das Level ALLER Dinos und Hybride
	auf 1 (XP 0; Welle E 08.12.2026: die Dinos selbst bleiben samt Team, Pets, Park, Favoriten), setzt Glücks-Siege,
	Glücks-Züge, Siegesserie und Etappen zurück, zieht den Preis ab, erhöht rebirth.count und vergibt die Trophäe.
	Lexikon, Trophäen, Statistiken, Saison-Pass, Tränke, Traits und der Briefkasten (mailbox) bleiben. Keine
	Rückgabe von Gratis-Dinos mehr (spec.rarityOf wird ignoriert). Der Aufrufer speichert danach sofort
	(task.spawn(Data.saveNow, player)).

	    local ok, code, result = Data.rebirth(player, spec)   -- spec: ProfileOps.RebirthSpec

	Fehlercodes: notLoaded, inTrade (auch laufender Handel), stale, maxReached, capNotReached, worldLocked,
	insufficientFunds, invalidArgument, traitPending (Welle D: offenes Trait-Angebot, spec.requireTraitChosen).
	Bei Fehler ist NICHTS geändert. Traits (rebirth.traits) bleiben; spec.traitOffer wird als neues Angebot gespeichert.
	ProfileChanged feuert danach für: dinos, team, companions, park, battle, currency, coins, rebirth, worlds,
	stats, trophies (Welle E: Level geändert, Pet-Einkommen, Team-Stärke und Inventar rechnen darüber neu).
	Münzen-Wirtschaft 08.12.2026: setzt die Münzen auf 0 (CoinsChanged mit reason "rebirth"); Fossilien bleiben.
]]
function Data.rebirth(player: Player, spec: RebirthSpec): (boolean, string?, RebirthResult?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil
	end
	if session.tradeBusy > 0 then
		return false, "inTrade", nil
	end
	local ok, err, result = ProfileOps.rebirth(session.profile, spec, os.time())
	if not ok then
		return false, err, nil
	end
	for _, what in { "dinos", "team", "companions", "park", "battle", "currency", "coins", "rebirth", "worlds", "ages", "stats", "trophies" } do
		Sessions.touch(session, what)
	end
	-- Münzen-Wirtschaft 08.12.2026: Münzen sind jetzt 0
	if result ~= nil and result.coinsLost > 0 then
		local now = tonumber(session.profile.coins) or 0
		Data.CoinsChanged:Fire(player, now, now - result.coinsLost, "rebirth")
	end
	return true, nil, result
end

--- mega fast-paced 08.12.2026: zählt Glücks-Züge im laufenden Durchgang (profile.rebirth.draws; erspieltes Glück
--- = Glücks-Siege × Luck.luckPerWin + draws × Luck.luckPerDraw). DrawService ruft das nach jeder Ziehung am Portal.
function Data.addLuckDraws(player: Player, count: number): (boolean, string?)
	return mutate(player, "rebirth", ProfileOps.addLuckDraws, count)
end

--- Welle E 08.12.2026 (Produkt RebirthFill): erhöht die Glücks-Siege im laufenden Durchgang um `wins`
--- (Luck.winsToFill). ProfileChanged "battle" (DrawService/RebirthService rechnen Glück und Etappen neu).
function Data.addLuckWins(player: Player, wins: number): (boolean, string?)
	return mutate(player, "battle", ProfileOps.addLuckWins, wins)
end

--[[
	Welle E 08.12.2026 ("Mehr Platz" für Fossilien): Preis abziehen, Plätze erhöhen, Stufe zählen (unteilbar).
	    local ok, err, step, slots = Data.buyInventorySlots(player, { expectedStep = n, price = p, slots = s })
	Fehler: notLoaded, invalidArgument, stale, limitReached, insufficientFunds.
	ProfileChanged: "currency" und "inventory".
]]
function Data.buyInventorySlots(player: Player, spec: ProfileOps.SlotPurchaseSpec): (boolean, string?, number?, number?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil, nil
	end
	local ok, err, step, slots = ProfileOps.buyInventorySlots(session.profile, spec)
	if not ok then
		return false, err, nil, nil
	end
	Sessions.touch(session, "currency")
	Sessions.touch(session, "inventory")
	return true, nil, step, slots
end

--- mega fast-paced 08.12.2026: merkt Gratis-Dinos aus der Spielzeit (UIDs). Beim Rebirth kommen die noch
--- vorhandenen zurück in den Briefkasten (PlaytimeService ruft das nach jedem ausgelieferten Gratis-Dino).
function Data.addRebirthGifts(player: Player, uids: { string }): (boolean, string?)
	return mutate(player, "rebirth", ProfileOps.addRebirthGifts, uids)
end

--[[
	Welle D 08.12.2026 (Rebirth-Traits): wählt Karte `index` des gespeicherten Angebots. expectedId = ID, die der
	Client gesehen hat; maxStacks aus Config/Traits (Aufrufer). Rückgabe: (ok, Fehlercode, id, Stapel).
	ProfileChanged: "rebirth" und "traits" (Dienste mit Trait-Wirkung rechnen neu).
]]
function Data.chooseTrait(player: Player, index: number, expectedId: string?, maxStacks: number): (boolean, string?, string?, number?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded", nil, nil
	end
	local ok, err, id, stacks = ProfileOps.chooseTrait(session.profile, index, expectedId, maxStacks)
	if not ok then
		return false, err, nil, nil
	end
	Sessions.touch(session, "rebirth")
	Sessions.touch(session, "traits")
	return true, nil, id, stacks
end

--- Welle D 08.12.2026: speichert ein vom Server gewürfeltes Trait-Angebot (nur wenn keins offen ist, außer
--- replace = true). Rückgabe: (ok, Fehlercode).
function Data.setTraitOffer(player: Player, offer: { string }, replace: boolean?): (boolean, string?)
	return mutate(player, "rebirth", ProfileOps.setTraitOffer, offer, replace)
end

--- Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): Zeitstempel (os.time) und Münzen/s merken
--- (profile.extra.Pets). Nur CompanionService. ProfileChanged "pets". Wartet nie.
function Data.setPetOfflineStamp(player: Player, time: number, rate: number): (boolean, string?)
	return mutate(player, "pets", ProfileOps.setPetOfflineStamp, time, rate)
end

--- Nimmt den Stempel (lesen und löschen in einem Schritt). Rückgabe: (true, nil, lastSeen, rate),
--- (true, "invalid") bei kaputtem Stempel (gelöscht) oder (false, "none"/"notLoaded"). Wartet nie.
function Data.takePetOfflineStamp(player: Player): (boolean, string?, number?, number?)
	return mutate(player, "pets", ProfileOps.takePetOfflineStamp)
end

--- Schaltet Welten frei (IDs aus Config/Worlds.luau, vom Aufrufer geprüft). Rückgabe: (neu, Fehlercode).
function Data.unlockWorlds(player: Player, ids: { string }): (boolean, string?)
	return mutate(player, "worlds", ProfileOps.unlockWorlds, ids)
end

--- Eier statt Packs 09.12.2026: Trainer-/Boss-Sieg im Zeitalter `age` speichern (profile.ageProgress[age] = step,
--- nur wenn step der nächste Kampf ist; offen/bekannt prüft AgeService). Rückgabe: (true) oder (false, Code:
--- "notLoaded", "invalidArgument", "stale", "limitReached"). ProfileChanged mit what = "ages". Wartet nie.
function Data.recordAgeFight(player: Player, age: string, step: number, dragon: boolean?): (boolean, string?)
	-- dragon (20.12.2026): Fortschritt der Drachenwelt (profile.extra.DragonProgress)
	local ok, err, grown = mutate(player, "ages", ProfileOps.recordAgeFight, age, step, dragon)
	local session = if ok and type(grown) == "number" and grown > 0 then getActive(player) else nil
	if session ~= nil then -- 21.12.2026: Weihnachts-Dinos sind mitgewachsen (Inventar, Pets, Bestenlisten neu rechnen)
		Sessions.touch(session, "dinos")
	end
	return ok, err
end

--- Eier statt Packs 09.12.2026: Fortschritt aller Zeitalter leeren (der Rebirth macht das selbst in Data.rebirth).
--- Rückgabe: (true) bei Änderung, (false, nil) wenn schon leer, (false, "notLoaded"). Wartet nie.
function Data.resetAgeProgress(player: Player): (boolean, string?)
	return mutate(player, "ages", ProfileOps.resetAgeProgress)
end

---------------------------------------------------------------------------
-- Freie Änderung
---------------------------------------------------------------------------

--[[
	Ändert das Profil mit einer eigenen Funktion. NUR benutzen, wenn keine der gezielten
	Funktionen passt (z. B. für eigene Daten unter profile.extra.<System>).

	    local ok, result = Data.update(player, function(profile)
	        profile.extra.Raid = profile.extra.Raid or { clears = 0 }
	        profile.extra.Raid.clears += 1
	        return profile.extra.Raid.clears
	    end)

	Pflichten des Aufrufers:
	- callback darf NICHT warten (kein task.wait, keine Remote-/DataStore-Aufrufe).
	- callback prüft selbst alles ZUERST und ändert erst danach (bei einem Fehler mittendrin
	  bleibt sonst ein halber Zustand stehen).
	- Nur JSON-taugliche Werte ablegen (siehe Types/Profile.luau).
	- Dinos nie von Hand anlegen, löschen oder kopieren, und dino.tradeId / pendingTrades nie anfassen.

	Rückgabe: (true, ...Rückgaben des callbacks) oder (false, Fehlercode/-text).
]]
function Data.update(player: Player, callback: (profile: Profile) -> ...any): (boolean, ...any)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded"
	end
	if type(callback) ~= "function" then
		return false, "invalidArgument"
	end

	local status, results = runWithoutYield(callback, session.profile)
	-- Auch im Fehlerfall kann das Profil schon geändert sein: neu zählen und vormerken.
	ProfileOps.recount(session.profile)
	Sessions.touch(session, "update")

	if status == "yielded" then
		warn(`[Data] !!! Data.update: der callback hat gewartet. Das ist nicht erlaubt.\n{debug.traceback()}`)
		return false, "callbackYielded"
	end
	if status == "error" then
		warn(`[Data] Data.update: Fehler im callback: {tostring(results[2])}`)
		return false, tostring(results[2])
	end
	return true, table.unpack(results, 2, results.n)
end

---------------------------------------------------------------------------
-- Speichern
---------------------------------------------------------------------------

--[[
	Speichert das Profil jetzt (zusätzlich zum Autosave) und wartet, bis es geschrieben ist.
	Für kritische Momente, z. B. direkt nach dem Ziehen einer sehr seltenen Karte.

	Pro Spieler wird höchstens alle Config.SaveNowMinInterval Sekunden wirklich geschrieben
	(Anfrage-Budget). Kommt der Aufruf früher, wartet er bis dahin. Deshalb:
	- nicht bei jedem normalen Zug aufrufen, nur bei wertvollen Ereignissen,
	- wenn der Aufrufer nicht warten soll: task.spawn(Data.saveNow, player).

	Rückgabe: (true) wenn der Stand vom Zeitpunkt des Aufrufs sicher gespeichert ist,
	sonst (false, Fehlercode). Auch bei false geht nichts verloren, solange der Server läuft:
	Autosave und das Speichern beim Verlassen versuchen es weiter.
]]
function Data.saveNow(player: Player): (boolean, string?)
	local session = getActive(player)
	if session == nil then
		return false, "notLoaded"
	end
	if Sessions.save(session, false) then
		return true, nil
	end
	return false, "saveFailed"
end

---------------------------------------------------------------------------
-- Handel
---------------------------------------------------------------------------

--[[
	Tauscht Dinos zwischen zwei Spielern im selben Server (unteilbar über beide Profile).
	Beschreibung, Rückgaben und Fehlercodes: Trade.luau / docs/speichern.md.

	    local ok, code, side = Data.executeTrade(playerA, uidsVonA, playerB, uidsVonB)

	Wartet, bis der Handel entschieden und gespeichert ist (meist unter 2 Sekunden).
]]
function Data.executeTrade(
	playerA: Player,
	uidsA: { string },
	playerB: Player,
	uidsB: { string }
): (boolean, string, string?)
	if typeof(playerA) ~= "Instance" or typeof(playerB) ~= "Instance" then
		return false, "invalidArgument", nil
	end
	return Trade.execute(playerA, uidsA, playerB, uidsB)
end

--- true, wenn der Spieler gerade an einem laufenden Handel beteiligt ist oder ungeklärte Handel hat.
function Data.isTradeBusy(player: Player): boolean
	local session = getActive(player)
	if session == nil then
		return false
	end
	return session.tradeBusy > 0 or next(session.profile.pendingTrades) ~= nil
end

---------------------------------------------------------------------------
-- Profil eines abwesenden Spielers lesen
---------------------------------------------------------------------------

--[[
	Liest das gespeicherte Profil eines Spielers, der NICHT auf diesem Server ist (nur lesen,
	z. B. für einen Park-Besuch oder Bestenlisten-Details). Setzt keine Sperre und schreibt nichts.
	Der Stand kann bis zu einem Autosave-Intervall alt sein, wenn der Spieler gerade woanders spielt.
	Kostet eine DataStore-Leseanfrage, also sparsam benutzen und Ergebnisse zwischenspeichern.
	Rückgabe: (profil, nil) | (nil, "notFound") | (nil, Fehlertext).
]]
function Data.readProfileAsync(userId: number): (Profile?, string?)
	if type(userId) ~= "number" then
		return nil, "invalidArgument"
	end
	local ok, record = Store.get(Config.ProfileStoreName, Config.ProfileKeyPrefix .. tostring(userId))
	if not ok then
		return nil, tostring(record)
	end
	if type(record) ~= "table" or type(record.data) ~= "table" then
		return nil, "notFound"
	end
	local prepared, prepareOk, prepareErr = pcall(Migrations.prepare, record.data, userId)
	if not prepared then
		return nil, tostring(prepareOk)
	end
	if not prepareOk then
		return nil, prepareErr
	end
	return record.data, nil
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

Sessions.setHooks({
	beforeActivate = Trade.resolveAllPending,
	afterSave = Trade.onSessionSaved,
})
Sessions.start()
Trade.start()

-- 21.12.2026: Konto sofort wechseln, wenn der Spieler die Drachenwelt betritt oder verlässt (getActive schaltet um)
local function watchWorld(player: Player)
	player:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(function()
		getActive(player)
	end)
end
Players.PlayerAdded:Connect(watchWorld)
for _, player in Players:GetPlayers() do
	watchWorld(player)
end

return Data
