--!strict
--[[
	RebirthService – Rebirth für das ganze Konto und Welten-Aufstieg (Designer-Entscheid 07.12.2026).

	Der SERVER entscheidet alles. Der Client zeigt nur an und schickt Wünsche (Request).
	Konfig: src/shared/Config/Rebirth.luau (Preis, Faktor, Trophäen, Texte) und src/shared/Config/Worlds.luau
	(Welten, Etappen und Glück-Schwellen). Doku: docs/systeme/Rebirth.md.

	Welten und Etappen (mega fast-paced 08.12.2026: 4 Welten × 3 Etappen):
	- Welten-Glück = dauerhaftes Glück aus Luck.compute (`permanent`: (Basis + Siege + Züge + Begleiter) × Rebirth-
	  Faktor, ohne Serie/Gamepass/Trank/Event; Worlds.countTemporaryBoosts).
	- Schwellen skalieren mit dem Rebirth (Worlds.getThreshold(id, rebirths)).
	- Geprüft wird beim Laden (bestehende Spielstände bekommen sofort alle erreichten Etappen, Grund "migration"),
	  bei Data.ProfileChanged ("battle", "rebirth" = Züge, "companions", "dinos") und alle
	  Worlds.checkIntervalSeconds.
	- Freischalten über Data.unlockWorlds (unteilbar). DrawService lässt nur offene Etappen zu.

	Rebirth (RebirthService.rebirth):
	- Bedingungen: Rebirth.requiredWorld offen (Eiszeit III), Glück-Deckel erreicht (Siege und Züge,
	  Luck.isCapReached), Preis bezahlbar.
	- Abgelehnt während Kampf, Handel (auch vorbereitet) und Ziehung/Auto Open (klare Meldung).
	- mega fast-paced 08.12.2026: EIN Druck. Remote Request führt sofort aus (kein Halten, kein zweiter Dialog,
	  kein Token mehr). Schutz gegen Doppelklick/Spam: Rate-Limit 1/s, Sperre pro Spieler (busy), Mindestabstand
	  Rebirth.confirm.cooldownSeconds nach einem Rebirth und expectedCount im Profil-Schritt (stale).
	- Ausführung OHNE Warten: alle Prüfungen und Data.rebirth (ein unteilbarer ProfileOps-Schritt) laufen im selben
	  Thread-Abschnitt. Scheitert etwas, ist nichts geändert. Danach sofort speichern (Data.saveNow im eigenen Thread).
	- Begleiter-Modelle, Park und Inventar bauen sich über Data.ProfileChanged ("companions", "park", "dinos") ab.
	- Briefkasten (profile.mailbox) bleibt: Dinos darin werden nach dem Rebirth abgeholt. Gratis-Dinos aus der
	  Spielzeit, die man in diesem Durchgang bekommen hat und noch besitzt (profile.rebirth.gifts), kommen zurück in
	  den Briefkasten (Einträge mit returned = true) und werden gleich nach dem Rebirth wieder ausgeliefert
	  (PlaytimeService.claim(player, "mailbox"); Art neu aus Trias I, Level 1). Sie überleben genau EINEN Rebirth.

	Öffentliche Funktionen (Vertrag docs/SCHNITTSTELLEN.md, "Ergänzungen Rebirth (07.12.2026)"):
	  RebirthService.canRebirth(player): (boolean, string?)         Code aus Rebirth.messages
	  RebirthService.rebirth(player): (boolean, string?, { ... }?)  ohne Bestätigung (nur Server, z. B. Admin/Test)
	  RebirthService.getState(player): { ... }?                     wie Remote Rebirth.State
	  RebirthService.isPortalUnlocked(player, portalId): boolean
	  RebirthService.getUnlockedPortals(player): { string }
	  RebirthService.getWorldLuck(player): number
	  RebirthService.checkWorlds(player)                            sofort prüfen (z. B. nach einem Sieg)

	Remotes (System "Rebirth", über Shared.Net): State (S->C), GetState (Func), Request (Func, mega fast-paced
	08.12.2026; ersetzt Prepare/Confirm), Done (S->C), WorldUnlocked (S->C).
	Spieler-Attribute: Rebirths, RebirthFactor, WorldsUnlocked (Etappen-IDs), WorldLuck, RebirthReady (Bedingungen
	erfüllt, für den leuchtenden HUD-Knopf "Rebirth bereit!").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Config: any = require(ConfigFolder :: ModuleScript)
-- Nicht in Config/init.luau eingetragen (Ordnerregel): direkt laden.
local Rebirth: any = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Worlds: any = require(ConfigFolder:WaitForChild("Worlds") :: ModuleScript)
local PlaytimeRewards: any = require(ConfigFolder:WaitForChild("PlaytimeRewards") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
-- Spielstand-Dienst. Startet sich beim ersten require selbst.
local Data: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local Luck = Config.Luck
local MonetizationConfig = Config.Monetization -- Shop-Ausbau 08.12.2026: Texte Rebirth-Rabatt/-Skip
local Portals = Config.Portals
local Economy = Config.Economy

local SYSTEM = "Rebirth"

local RebirthService = {}

---------------------------------------------------------------------------
-- Zustand (nur im Arbeitsspeicher)
---------------------------------------------------------------------------

type PlayerState = {
	--- true, solange ein Rebirth läuft (Sperre pro Spieler).
	busy: boolean,
	--- os.clock() des letzten Rebirths (Mindestabstand).
	lastRebirthAt: number,
	--- Kennung des zuletzt geschickten Zustands.
	lastSignature: string?,
	--- true, wenn eine Prüfung/Aussendung schon eingeplant ist (Entprellen).
	scheduled: boolean,
	--- true, nachdem die Prüfung beim Laden gelaufen ist.
	loadChecked: boolean,
}

local states: { [Player]: PlayerState } = {}
local remotes: { [string]: any } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Anderen Dienst verzögert laden (Vertrag: nie oben in der Datei). nil, wenn er fehlt oder kaputt ist.
local function getService(name: string): any
	local parent = script.Parent
	if parent == nil then
		return nil
	end
	local instance = parent:FindFirstChild(name)
	if instance == nil or not instance:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, instance)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- Ruft service[fnName](...) geschützt auf. Rückgabe: Ergebnis oder `default`.
local function callService(name: string, fnName: string, default: any, ...: any): any
	local service = getService(name)
	if service == nil or type(service[fnName]) ~= "function" then
		return default
	end
	local ok, result = pcall(service[fnName], ...)
	if not ok then
		warn(`[RebirthService] {name}.{fnName} fehlgeschlagen: {result}`)
		return default
	end
	return result
end

local function finite(value: any, default: number): number
	return Luck.finite(value, default)
end

local function getState(player: Player): PlayerState?
	return states[player]
end

local function ensureState(player: Player): PlayerState
	local state = states[player]
	if state == nil then
		state = {
			busy = false,
			lastRebirthAt = -math.huge,
			lastSignature = nil,
			scheduled = false,
			loadChecked = false,
		}
		states[player] = state
	end
	return state :: PlayerState
end

local function portalName(portalId: string): string
	local def = Portals.get(portalId)
	return if def then def.displayName else portalId
end

local function message(code: string): string
	return Rebirth.messages[code] or Rebirth.messages.failed
end

local function countOf(profile: any): number
	local record = profile.rebirth
	return Rebirth.normalizeCount(if type(record) == "table" then record.count else 0)
end

local function luckWinsOf(profile: any): number
	local battle = profile.battle
	return math.max(math.floor(finite(if type(battle) == "table" then battle.luckWins else 0, 0)), 0)
end

--- mega fast-paced 08.12.2026: Glücks-Züge im laufenden Durchgang (profile.rebirth.draws).
local function luckDrawsOf(profile: any): number
	local record = profile.rebirth
	return math.max(math.floor(finite(if type(record) == "table" then record.draws else 0, 0)), 0)
end

--- Name einer Welt (Portal) oder Etappe ("Jura II").
local function stageLabel(id: string): string
	if Worlds.isStage(id) then
		return Worlds.stageName(id)
	end
	return portalName(id)
end

--- mega fast-paced 08.12.2026: Gratis-Dinos dieses Durchgangs, die man noch besitzt (kommen beim Rebirth zurück).
local function giftCountOf(profile: any): number
	local record = profile.rebirth
	local gifts = if type(record) == "table" then record.gifts else nil
	if type(gifts) ~= "table" or type(profile.dinos) ~= "table" then
		return 0
	end
	local count = 0
	for _, uid in gifts do
		local dino = if type(uid) == "string" then profile.dinos[uid] else nil
		if type(dino) == "table" and not dino.isHybrid then
			count += 1
		end
	end
	return count
end

--- Seltenheit einer Art (für die Rückgabe der Gratis-Dinos).
local function rarityOfDino(dinoId: string): string?
	local def = Config.Dinos.get(dinoId)
	return if def then def.rarity else nil
end

--- Begleiter-Glück ohne Rebirth-Faktor (CompanionService liest nur das Profil, wartet nicht).
local function companionLuckOf(player: Player): number
	return math.clamp(finite(callService("CompanionService", "getLuckBonus", 0, player), 0), 0, Luck.maxCompanionLuck)
end

--- Welten-Glück: dauerhaftes Glück (Basis + Siege + Begleiter, mit Rebirth-Faktor). Wartet nie, ausser
--- Worlds.countTemporaryBoosts ist an (dann Gesamtglück über DrawService, kann auf die Gamepass-Abfrage warten).
local function computeWorldLuck(player: Player, profile: any): number
	if Worlds.countTemporaryBoosts then
		local breakdown = callService("DrawService", "getLuckBreakdown", nil, player)
		if type(breakdown) == "table" and type(breakdown.total) == "number" then
			return breakdown.total
		end
	end
	local result = Luck.compute({
		totalWins = luckWinsOf(profile),
		luckDraws = luckDrawsOf(profile),
		rebirths = countOf(profile),
		streak = 0,
		companionLuck = companionLuckOf(player),
	})
	return result.permanent
end

--- Dinos im Briefkasten (bleiben beim Rebirth, Hinweis im Fenster).
local function mailboxDinos(profile: any): number
	local total = 0
	if type(profile.mailbox) == "table" then
		for _, entry in profile.mailbox do
			if type(entry) == "table" and entry.kind == "Dino" then
				total += math.max(math.floor(finite(entry.count, 1)), 0)
			end
		end
	end
	return total
end

local function dinoCount(player: Player): number
	return math.max(math.floor(finite(Data.getDinoCount(player), 0)), 0)
end

---------------------------------------------------------------------------
-- Attribute (HUD und Lobby lesen sie ohne Remote)
---------------------------------------------------------------------------

local function setAttributes(player: Player, profile: any, worldLuck: number?, ready: boolean?)
	if player.Parent ~= Players then
		return
	end
	local count = countOf(profile)
	player:SetAttribute("Rebirths", count)
	player:SetAttribute("RebirthFactor", Rebirth.getLuckFactor(count))
	player:SetAttribute("WorldsUnlocked", Worlds.encode(Worlds.unlockedInProfile(profile)))
	if worldLuck ~= nil then
		player:SetAttribute("WorldLuck", math.floor(worldLuck))
	end
	if ready ~= nil then
		-- mega fast-paced 08.12.2026: HUD-Knopf "Rebirth bereit!" (Bedingungen erfüllt; Kampf/Handel/Ziehung
		-- sperren erst beim Druck, mit Meldung).
		player:SetAttribute("RebirthReady", ready)
	end
end

---------------------------------------------------------------------------
-- Bedingungen
---------------------------------------------------------------------------

--- Zeitweise Sperren (Kampf, Handel, Ziehung, laufender Rebirth). Wartet nie.
--- ignoreBusy: true innerhalb von RebirthService.rebirth (dort ist die eigene Sperre absichtlich gesetzt).
local function blockedReason(player: Player, ignoreBusy: boolean?): string?
	local state = states[player]
	if not ignoreBusy and state ~= nil and state.busy then
		return "busy"
	end
	if callService("BattleService", "isInBattle", false, player) == true then
		return "inBattle"
	end
	if callService("TradeService", "isTrading", false, player) == true or Data.isTradeBusy(player) then
		return "inTrade"
	end
	if callService("DrawService", "isDrawing", false, player) == true then
		return "drawing"
	end
	return nil
end

type Evaluation = {
	count: number,
	factor: number,
	cap: number,
	earned: number,
	luckWins: number,
	luckDraws: number,
	winsForCap: number,
	drawsForCap: number,
	price: number,
	currency: number,
	worldOk: boolean,
	capOk: boolean,
	priceOk: boolean,
	maxOk: boolean,
	-- Shop-Ausbau 08.12.2026
	priceBase: number,
	priceNote: string?,
	rebirthSkips: number,
	useSkip: boolean,
}

--[[
	Shop-Ausbau 08.12.2026: echter Rebirth-Preis. Rebirth-Skip (Produkt "RebirthSkip", Guthaben im Profil) macht
	den Preis 0 und wird beim Rebirth verbraucht; sonst Gamepass "Rebirth −50 %" (nur bestätigter Besitz,
	MonetizationService.getRewardMultiplier "rebirthPrice"). Wartet nie.
	Rückgabe: (Preis, Grundpreis, Hinweis?, Skip-Guthaben, Skip wird benutzt)
]]
local function effectivePrice(player: Player?, count: number): (number, number, string?, number, boolean)
	local base = Rebirth.getPrice(count)
	if player == nil then
		return base, base, nil, 0, false
	end
	local texts = if type(MonetizationConfig) == "table" then MonetizationConfig.texts else nil
	local skips = math.max(math.floor(finite(callService("MonetizationService", "getRebirthSkips", 0, player), 0)), 0)
	if skips > 0 and base > 0 then
		local note = if texts and type(texts.rebirthSkipNote) == "string"
			then Rebirth.fill(texts.rebirthSkipNote, { count = skips })
			else nil
		return 0, base, note, skips, true
	end
	local multiplier = finite(callService("MonetizationService", "getRewardMultiplier", 1, player, "rebirthPrice"), 1)
	if multiplier > 0 and multiplier < 1 and base > 0 then
		local price = math.max(math.floor(base * multiplier + 0.5), 0)
		local note = if texts and type(texts.rebirthDiscountNote) == "string"
			then Rebirth.fill(texts.rebirthDiscountNote, {
				percent = math.floor((1 - multiplier) * 100 + 0.5),
				price = Luck.formatInteger(base),
			})
			else nil
		return price, base, note, skips, false
	end
	return base, base, nil, skips, false
end

--- Bedingungen aus dem Profil (wartet nie). Shop-Ausbau 08.12.2026: mit `player` gilt der echte Preis
--- (Rabatt-Gamepass, Rebirth-Skip).
local function evaluate(profile: any, player: Player?): Evaluation
	local count = countOf(profile)
	local luckWins = luckWinsOf(profile)
	local luckDraws = luckDrawsOf(profile)
	local required = Rebirth.requiredWorld
	local worldOk = true
	if Worlds.enabled and type(required) == "string" and required ~= "" then
		worldOk = Worlds.isUnlockedInProfile(profile, required)
	end
	local price, priceBase, priceNote, skips, useSkip = effectivePrice(player, count)
	local currency = math.max(math.floor(finite(profile.currency, 0)), 0)
	return {
		priceBase = priceBase,
		priceNote = priceNote,
		rebirthSkips = skips,
		useSkip = useSkip,
		count = count,
		factor = Rebirth.getLuckFactor(count),
		cap = Luck.capFor(count),
		earned = Luck.getEarnedLuck(luckWins, count, luckDraws),
		luckWins = luckWins,
		luckDraws = luckDraws,
		winsForCap = Luck.winsForCap(count),
		drawsForCap = Luck.drawsForCap(count),
		price = price,
		currency = currency,
		worldOk = worldOk,
		capOk = Luck.isCapReached(luckWins, count, luckDraws),
		priceOk = currency >= price,
		maxOk = count < Rebirth.maxCount,
	}
end

--- Erster Grund, warum gerade kein Rebirth geht (nil = möglich). Wartet nie.
local function rejectReason(player: Player, profile: any?, ignoreBusy: boolean?): string?
	if not Rebirth.enabled then
		return "disabled"
	end
	if profile == nil then
		return "notLoaded"
	end
	local e = evaluate(profile, player)
	if not e.maxOk then
		return "maxReached"
	end
	if not e.worldOk then
		return "worldLocked"
	end
	if not e.capOk then
		return "capNotReached"
	end
	if not e.priceOk then
		return "insufficientFunds"
	end
	return blockedReason(player, ignoreBusy)
end

--- (true) wenn ein Rebirth jetzt möglich ist, sonst (false, Code). Wartet nie.
function RebirthService.canRebirth(player: Player): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "notLoaded"
	end
	local code = rejectReason(player, Data.getProfile(player))
	return code == nil, code
end

---------------------------------------------------------------------------
-- Zustand für den Client (Remote Rebirth.State)
---------------------------------------------------------------------------

local function fillGains(factorText: string, capText: string): { string }
	local list: { string } = {}
	for _, line in Rebirth.texts.gains do
		table.insert(list, Rebirth.fill(line, { factor = factorText, cap = capText }))
	end
	return list
end

local function buildState(player: Player): { [string]: any }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	local e = evaluate(profile, player)
	local worldLuck = computeWorldLuck(player, profile)
	local unlocked = Worlds.unlockedInProfile(profile)
	local currencyName = Economy.currency.displayName
	local nextFactor = Rebirth.getLuckFactor(e.count + 1)
	local nextCap = Luck.capFor(e.count + 1)
	local reason = rejectReason(player, profile)

	-- mega fast-paced 08.12.2026: Etappen statt Welten (Liste `worlds` behält ihren Namen für den Client;
	-- jeder Eintrag ist eine Etappe mit Welt und Nummer). Schwellen mit der Rebirth-Zahl.
	local worlds: { any } = {}
	for index, id in Worlds.stageOrder do
		local def = Worlds.getStage(id)
		local threshold = Worlds.getThreshold(id, e.count)
		table.insert(worlds, {
			id = id,
			name = Worlds.stageName(id),
			world = if def then def.world else id,
			worldName = portalName(if def then def.world else id),
			stage = if def then def.stage else 1,
			order = index,
			threshold = threshold,
			thresholdText = Luck.formatInteger(threshold),
			unlocked = Worlds.isUnlocked(unlocked, id),
			lockedText = Worlds.lockedText(id, e.count),
		})
	end
	local nextWorldId = Worlds.nextLocked(unlocked)
	local nextWorldText = if nextWorldId
		then Worlds.fill(Worlds.texts.nextWorld, {
			portal = stageLabel(nextWorldId),
			luck = Luck.formatInteger(Worlds.getThreshold(nextWorldId, e.count)),
		})
		else Worlds.texts.allOpen

	local required = Rebirth.requiredWorld
	local requiredThreshold = if type(required) == "string" and required ~= ""
		then Worlds.getThreshold(required, e.count)
		else 0
	local worldProgress = if e.worldOk or requiredThreshold <= 0 then 1 else math.clamp(worldLuck / requiredThreshold, 0, 1)
	local priceProgress = if e.price <= 0 then 1 else math.clamp(e.currency / e.price, 0, 1)

	local conditions = {
		{
			id = "world",
			label = Rebirth.texts.conditionWorld,
			met = e.worldOk,
			progress = worldProgress,
			text = if e.worldOk
				then "Offen"
				else `{Luck.formatInteger(worldLuck)} / {Luck.formatInteger(requiredThreshold)} Glück`,
		},
		{
			id = "cap",
			label = Rebirth.texts.conditionCap,
			met = e.capOk,
			progress = if e.cap <= 0 then 1 else math.clamp(e.earned / e.cap, 0, 1),
			text = `{Luck.formatInteger(e.earned)} / {Luck.formatInteger(e.cap)} Glück (aus Siegen und Zügen)`,
		},
		{
			id = "price",
			label = Rebirth.fill(Rebirth.texts.conditionPrice, { price = Luck.formatInteger(e.price), currency = currencyName }),
			met = e.priceOk,
			progress = priceProgress,
			text = `{Luck.formatInteger(e.currency)} / {Luck.formatInteger(e.price)} {currencyName}`,
		},
	}

	local nextFactorText = Luck.formatMultiplier(nextFactor)
	local nextCapText = Luck.formatInteger(nextCap)
	local giftCount = giftCountOf(profile)
	return {
		loaded = true,
		enabled = Rebirth.enabled == true,
		count = e.count,
		maxCount = Rebirth.maxCount,
		factor = e.factor,
		factorText = Luck.formatMultiplier(e.factor),
		nextFactor = nextFactor,
		nextFactorText = nextFactorText,
		cap = e.cap,
		capText = Luck.formatInteger(e.cap),
		nextCap = nextCap,
		nextCapText = nextCapText,
		earned = e.earned,
		earnedText = Luck.formatInteger(e.earned),
		luckWins = e.luckWins,
		winsForCap = e.winsForCap,
		-- mega fast-paced 08.12.2026: Züge zählen mit
		luckDraws = e.luckDraws,
		drawsForCap = e.drawsForCap,
		luckPerWin = Luck.luckPerWin,
		luckPerDraw = Luck.luckPerDraw,
		ready = e.maxOk and e.worldOk and e.capOk and e.priceOk,
		worldLuck = worldLuck,
		worldLuckText = Luck.formatInteger(worldLuck),
		price = e.price,
		priceText = Luck.formatInteger(e.price),
		-- Shop-Ausbau 08.12.2026: Grundpreis, Hinweis (Rabatt/Skip), Skip-Guthaben
		priceBase = e.priceBase,
		priceNote = e.priceNote,
		rebirthSkips = e.rebirthSkips,
		currency = e.currency,
		currencyText = Luck.formatInteger(e.currency),
		currencyName = currencyName,
		conditions = conditions,
		canRebirth = reason == nil,
		blockedCode = reason,
		blockedText = if reason then message(reason) else nil,
		worlds = worlds,
		nextWorld = nextWorldId,
		nextWorldText = nextWorldText,
		dinoCount = dinoCount(player),
		-- Münzen-Wirtschaft 08.12.2026: der Rebirth setzt die Münzen auf 0 (Anzeige in der Verlust-Liste)
		coins = tonumber(profile.coins) or 0,
		coinsText = Luck.formatInteger(tonumber(profile.coins) or 0),
		mailboxDinos = mailboxDinos(profile),
		-- mega fast-paced 08.12.2026: Gratis-Dinos, die beim Rebirth in den Briefkasten zurückgehen
		giftCount = giftCount,
		giftHint = if giftCount > 0 then Rebirth.fill(Rebirth.texts.giftHint, { count = giftCount }) else nil,
		loses = table.clone(Rebirth.texts.loses),
		keeps = table.clone(Rebirth.texts.keeps),
		gains = fillGains(nextFactorText, nextCapText),
		-- ein Druck: kein Halten mehr (0); der Knopf zeigt buttonLabel
		holdSeconds = Rebirth.confirm.holdSeconds,
		buttonLabel = Rebirth.fill(Rebirth.texts.buttonReadyLabel, { factor = nextFactorText }),
	}
end

function RebirthService.getState(player: Player): { [string]: any }?
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	return buildState(player)
end

local function signatureOf(payload: { [string]: any }): string
	local parts = {
		tostring(payload.count),
		tostring(payload.earned),
		tostring(payload.luckWins),
		string.format("%.3f", payload.worldLuck),
		tostring(payload.price),
		tostring(payload.currency),
		tostring(payload.blockedCode),
		tostring(payload.dinoCount),
		tostring(payload.mailboxDinos),
		tostring(payload.nextWorld),
		tostring(payload.luckDraws),
		tostring(payload.giftCount),
		tostring(payload.ready),
	}
	for _, world in payload.worlds do
		table.insert(parts, if world.unlocked then "1" else "0")
	end
	return table.concat(parts, "|")
end

--- Schickt den Zustand, wenn er sich geändert hat (oder immer mit force). Setzt auch die Attribute.
local function sendState(player: Player, force: boolean?)
	local state = states[player]
	if state == nil or remotes.State == nil or player.Parent ~= Players then
		return
	end
	local ok, payload = pcall(buildState, player)
	if not ok then
		warn(`[RebirthService] Zustand für {player.Name}: {payload}`)
		return
	end
	if payload == nil then
		return
	end
	local profile = Data.getProfile(player)
	if profile ~= nil then
		setAttributes(player, profile, payload.worldLuck, payload.ready == true)
	end
	local signature = signatureOf(payload)
	if force or signature ~= state.lastSignature then
		state.lastSignature = signature
		remotes.State:FireClient(player, payload)
	end
end

---------------------------------------------------------------------------
-- Welten freischalten
---------------------------------------------------------------------------

--- Prüft, ob neue Etappen erreicht sind, und schaltet sie frei. reason: "luck" | "migration".
--- mega fast-paced 08.12.2026: Schwellen mit der Rebirth-Zahl; Meldung "Neue Welt offen!" für Etappe I,
--- "Neue Etappe offen!" für II und III.
local function checkWorlds(player: Player, reason: string)
	if not Worlds.enabled then
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return
	end
	local worldLuck = computeWorldLuck(player, profile)
	-- nach einer möglichen Wartezeit (countTemporaryBoosts) neu lesen
	profile = Data.getProfile(player)
	if profile == nil or player.Parent ~= Players then
		return
	end
	local current = Worlds.unlockedInProfile(profile)
	local rebirths = countOf(profile)
	local newIds: { string } = {}
	for _, id in Worlds.reachedBy(worldLuck, rebirths) do
		if not Worlds.isUnlocked(current, id) then
			table.insert(newIds, id)
		end
	end
	if #newIds == 0 then
		return
	end
	local ok, err = Data.unlockWorlds(player, newIds)
	if not ok then
		if err ~= nil then
			warn(`[RebirthService] Welten für {player.Name} nicht freigeschaltet: {err}`)
		end
		return
	end
	local unlockedNow = Worlds.unlockedInProfile(Data.getProfile(player) or profile)
	setAttributes(player, Data.getProfile(player) or profile, worldLuck)
	if remotes.WorldUnlocked == nil then
		return
	end

	local function payloadFor(id: string, title: string, body: string): { [string]: any }
		local threshold = Worlds.getThreshold(id, rebirths)
		local def = Worlds.getStage(id)
		local worldId = Worlds.worldOf(id)
		return {
			-- portalId = Welt (Lobby-Portal), stageId = Etappe (mega fast-paced 08.12.2026)
			portalId = worldId,
			stageId = id,
			stage = if def then def.stage else 1,
			name = stageLabel(id),
			worldName = portalName(worldId),
			threshold = threshold,
			thresholdText = Luck.formatInteger(threshold),
			reason = reason,
			title = title,
			body = body,
			unlocked = unlockedNow,
		}
	end

	if reason == "migration" then
		-- Bestehender Spielstand: EIN Hinweis mit allen offenen Etappen.
		local names: { string } = {}
		for _, id in unlockedNow do
			table.insert(names, stageLabel(id))
		end
		local body = Worlds.fill(Worlds.texts.migratedBody, { list = table.concat(names, ", ") })
		remotes.WorldUnlocked:FireClient(player, payloadFor(newIds[#newIds], Worlds.texts.unlockedTitle, body))
	else
		for _, id in newIds do
			local def = Worlds.getStage(id)
			if def == nil or def.stage == 1 then
				local body = Worlds.fill(Worlds.texts.unlockedBody, { portal = portalName(Worlds.worldOf(id)) })
				remotes.WorldUnlocked:FireClient(player, payloadFor(id, Worlds.texts.unlockedTitle, body))
			else
				local body = Worlds.fill(Worlds.texts.stageUnlockedBody, { stage = stageLabel(id) })
				remotes.WorldUnlocked:FireClient(player, payloadFor(id, Worlds.texts.stageUnlockedTitle, body))
			end
		end
	end
	print(`[RebirthService] {player.Name}: Etappe(n) offen {table.concat(newIds, ", ")} ({reason}, Welten-Glück {math.floor(worldLuck)})`)
end

function RebirthService.checkWorlds(player: Player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	checkWorlds(player, "luck")
	sendState(player, false)
end

function RebirthService.isPortalUnlocked(player: Player, portalId: string): boolean
	local profile = Data.getProfile(player)
	if profile == nil then
		return false
	end
	return Worlds.isUnlockedInProfile(profile, portalId)
end

function RebirthService.getUnlockedPortals(player: Player): { string }
	local profile = Data.getProfile(player)
	if profile == nil then
		return { Worlds.startStage }
	end
	return Worlds.unlockedInProfile(profile)
end

function RebirthService.getWorldLuck(player: Player): number
	local profile = Data.getProfile(player)
	if profile == nil then
		return Luck.baseLuck
	end
	return computeWorldLuck(player, profile)
end

--- Welten-Prüfung und Aussendung entprellt (mehrere ProfileChanged direkt hintereinander = eine Runde).
local function schedule(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	if state.scheduled then
		return
	end
	state.scheduled = true
	task.delay(0.2, function()
		local current = states[player]
		if current == nil then
			return
		end
		current.scheduled = false
		if not Data.isLoaded(player) then
			return
		end
		local ok, err = pcall(checkWorlds, player, "luck")
		if not ok then
			warn(`[RebirthService] Welten-Prüfung {player.Name}: {err}`)
		end
		sendState(player, false)
	end)
end

---------------------------------------------------------------------------
-- Rebirth ausführen
---------------------------------------------------------------------------

--[[
	Führt den Rebirth aus (ein Druck: Remote Request ruft das direkt; Schutz über busy, Mindestabstand und
	expectedCount).
	Rückgabe: (true, nil, { count, price, removed, trophyId?, trophyName? }) oder (false, Code).
	Alles zwischen den Prüfungen und Data.rebirth wartet NICHT (unteilbar).
]]
function RebirthService.rebirth(player: Player): (boolean, string?, { [string]: any }?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "notLoaded", nil
	end
	local state = states[player]
	if state == nil or player.Parent ~= Players then
		return false, "notLoaded", nil
	end
	if state.busy then
		return false, "busy", nil
	end
	if os.clock() - state.lastRebirthAt < Rebirth.confirm.cooldownSeconds then
		return false, "tooFast", nil
	end

	-- ===== AB HIER OHNE WARTEN (unteilbar) =====
	state.busy = true
	local callOk, ok, code, result = pcall(function(): (boolean, string?, any)
		local profile = Data.getProfile(player)
		local reason = rejectReason(player, profile, true)
		if reason ~= nil then
			return false, reason, nil
		end
		local count = countOf(profile)
		local newCount = count + 1
		local trophyId, _ = Rebirth.trophyFor(newCount)
		local required = Rebirth.requiredWorld
		-- Shop-Ausbau 08.12.2026: echter Preis (Rabatt-Gamepass oder Rebirth-Skip), im selben Schritt verbraucht
		local e = evaluate(profile, player)
		local requiredStage = if Worlds.enabled and type(required) == "string" and required ~= ""
			then Worlds.toStage(required)
			else nil
		local spec = {
			expectedCount = count,
			price = e.price,
			-- mega fast-paced 08.12.2026: Deckel über Siege und Züge
			minEarnedLuck = Luck.capFor(count),
			luckPerWin = Luck.luckPerWin,
			luckPerDraw = Luck.luckPerDraw,
			requiredWorld = requiredStage,
			startWorld = Worlds.startStage,
			maxCount = Rebirth.maxCount,
			trophyId = trophyId,
			statKey = Rebirth.statKey,
			-- Gratis-Dinos des Durchgangs zurück in den Briefkasten
			rarityOf = rarityOfDino,
			mailboxMax = math.max(math.floor(finite(PlaytimeRewards.mailboxMax, 50)), 1),
		}
		local rebirthOk, rebirthCode, rebirthResult = Data.rebirth(player, spec)
		if rebirthOk and e.useSkip then
			-- Gleicher unteilbarer Schritt (wartet nie): Skip verbrauchen.
			if callService("MonetizationService", "useRebirthSkip", false, player) ~= true then
				warn(`[RebirthService] Rebirth-Skip von {player.Name} konnte nicht verbraucht werden.`)
			end
		end
		return rebirthOk, rebirthCode, rebirthResult
	end)
	state.busy = false
	-- ===== Ende unteilbar =====

	if not callOk then
		warn(`[RebirthService] Rebirth für {player.Name} fehlgeschlagen: {ok}`)
		return false, "failed", nil
	end
	if not ok then
		return false, code or "failed", nil
	end

	state.lastRebirthAt = os.clock()
	local newCount = result.count
	local trophyId, trophyName = Rebirth.trophyFor(newCount)
	local giftsReturned = math.max(math.floor(finite(result.giftsReturned, 0)), 0)
	print(
		`[RebirthService] {player.Name}: Rebirth {newCount} (Preis {result.price}, {result.removed} Dinos entfernt, {giftsReturned} Gratis-Dinos zurück in den Briefkasten)`
	)

	-- Sofort speichern (eigener Thread; Data.saveNow wartet). Der Rebirth ist schon im Profil, das nächste
	-- Speichern schreibt ihn als Ganzes (ein Schlüssel, ein UpdateAsync).
	-- STUDIO-TEST: Rebirth, dann sofort Spiel verlassen und neu beitreten: Rebirth-Zähler, leeres Inventar,
	-- Fossilien minus Preis, nur Trias I offen; Briefkasten-Dinos sind noch da und lassen sich abholen;
	-- Gratis-Dinos aus der Spielzeit kamen zurück (Briefkasten oder schon im Inventar).
	task.spawn(function()
		local saved, err = Data.saveNow(player)
		if not saved then
			warn(`[RebirthService] Speichern nach Rebirth für {player.Name}: {err} (Autosave versucht es weiter)`)
		end
	end)

	-- Laufende Suche beenden (Team ist leer). Wartet nicht.
	if callService("MatchmakingService", "isSearching", false, player) == true then
		callService("MatchmakingService", "leave", nil, player)
	end

	local factor = Rebirth.getLuckFactor(newCount)
	local cap = Luck.capFor(newCount)
	local factorText = Luck.formatMultiplier(factor)
	local capText = Luck.formatInteger(cap)
	local donePayload = {
		count = newCount,
		factor = factor,
		factorText = factorText,
		cap = cap,
		capText = capText,
		trophyId = if result.trophyNew then trophyId else nil,
		trophyName = if result.trophyNew then trophyName else nil,
		title = Rebirth.fill(Rebirth.texts.doneTitle, { count = newCount }),
		body = Rebirth.fill(Rebirth.texts.doneBody, { factor = factorText, cap = capText }),
	}
	if remotes.Done and player.Parent == Players then
		remotes.Done:FireClient(player, donePayload)
	end
	-- Glück und Zieh-Zustand neu an den Client (DrawService hört auch auf ProfileChanged "battle").
	callService("DrawService", "refreshPlayer", nil, player)
	task.spawn(sendState, player, true)
	-- mega fast-paced 08.12.2026: zurückgelegte Gratis-Dinos (und alles andere im Briefkasten) gleich abholen.
	-- PlaytimeService.claim wartet nie; eigener Thread, damit ein Fehler den Rebirth nicht stört.
	-- STUDIO-TEST: Gratis-Dino (z. B. Seltener nach 3 Min.) abholen, Rebirth: Dino ist danach wieder im Inventar
	-- (andere Art aus Trias I möglich, Level 1); beim nächsten Rebirth ist er weg (überlebt genau einen).
	task.spawn(function()
		callService("PlaytimeService", "claim", nil, player, "mailbox")
	end)

	return true, nil, {
		count = newCount,
		price = result.price,
		removed = result.removed,
		trophyId = donePayload.trophyId,
		trophyName = donePayload.trophyName,
		giftsReturned = giftsReturned,
	}
end

---------------------------------------------------------------------------
-- Remote-Handler
---------------------------------------------------------------------------

local function handleGetState(player: Player): any
	if not Net.rateLimit(player, "Rebirth.GetState", 4) then
		return nil
	end
	return buildState(player)
end

--[[
	mega fast-paced 08.12.2026: EIN Druck (ersetzt Prepare/Confirm). Führt sofort aus.
	Schutz: Rate-Limit 1 pro Sekunde, Sperre pro Spieler (busy), Mindestabstand nach einem Rebirth
	(Rebirth.confirm.cooldownSeconds, Code "tooFast") und expectedCount im Profil-Schritt.
	Antwort: { ok = true, count, giftsReturned } oder { ok = false, code, message }.
]]
local function handleRequest(player: Player): any
	if not Net.rateLimit(player, "Rebirth.Request", 1) then
		return { ok = false, code = "tooFast", message = message("tooFast") }
	end
	local state = states[player]
	if state == nil then
		return { ok = false, code = "notLoaded", message = message("notLoaded") }
	end
	local ok, code, result = RebirthService.rebirth(player)
	if not ok then
		local reason = code or "failed"
		task.spawn(sendState, player, true)
		return { ok = false, code = reason, message = message(reason) }
	end
	return {
		ok = true,
		count = if result then result.count else nil,
		giftsReturned = if result then result.giftsReturned else nil,
	}
end

---------------------------------------------------------------------------
-- Spieler
---------------------------------------------------------------------------

local function onProfileLoaded(player: Player)
	if player.Parent ~= Players then
		return
	end
	local state = ensureState(player)
	-- Bestehende Spielstände: sofort alle erreichten Welten öffnen (Grund "migration").
	local ok, err = pcall(checkWorlds, player, "migration")
	if not ok then
		warn(`[RebirthService] Welten-Prüfung beim Laden {player.Name}: {err}`)
	end
	state.loadChecked = true
	sendState(player, true)
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function RebirthService:Init()
	remotes.State = Net.event(SYSTEM, "State")
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Request = Net.func(SYSTEM, "Request")
	remotes.Done = Net.event(SYSTEM, "Done")
	remotes.WorldUnlocked = Net.event(SYSTEM, "WorldUnlocked")
end

function RebirthService:Start()
	remotes.GetState.OnServerInvoke = handleGetState
	remotes.Request.OnServerInvoke = handleRequest

	Players.PlayerAdded:Connect(function(player: Player)
		ensureState(player)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	Data.ProfileLoaded:Connect(function(player: Player)
		task.spawn(onProfileLoaded, player)
	end)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		local state = states[player]
		if state == nil or not state.loadChecked then
			return
		end
		if
			what == "battle"
			or what == "companions"
			or what == "dinos"
			or what == "rebirth"
			or what == "currency"
			or what == "worlds"
			or what == "trade"
			or what == "update"
		then
			schedule(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		ensureState(player)
		if Data.isLoaded(player) then
			task.spawn(onProfileLoaded, player)
		end
	end

	-- Regelmässig prüfen (Begleiter geändert, Sperren Kampf/Handel/Ziehung vorbei, Welten).
	task.spawn(function()
		while true do
			task.wait(math.max(finite(Worlds.checkIntervalSeconds, 10), 2))
			for player, state in states do
				if state.loadChecked and Data.isLoaded(player) then
					task.spawn(function()
						local ok, err = pcall(checkWorlds, player, "luck")
						if not ok then
							warn(`[RebirthService] Welten-Prüfung {player.Name}: {err}`)
						end
						sendState(player, false)
					end)
				end
			end
		end
	end)
end

return RebirthService
