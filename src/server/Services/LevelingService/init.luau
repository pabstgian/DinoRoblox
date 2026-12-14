--!strict
--[[
	LevelingService – Level bis 999, XP, Kampfwerte, Fossilisieren (Agent 19).

	Verträge (docs/SCHNITTSTELLEN.md):
	    LevelingService.addXp(player, uid, amount): (newLevel, leveledUp, errorCode?)
	    LevelingService.getStats(dinoInstance): { hp, attack, defense, speed }

	Weitere Funktionen und Signale:
	    LevelingService.LevelUp:Connect(function(player, info) end)
	    LevelingService.Fossilized:Connect(function(player, info) end)

	Remotes (System "Leveling"): siehe docs/systeme/Leveling.md.
	Alle Zahlen kommen aus Shared.Config.Leveling (Kurve, Werte, Fossil-Bonus).
	Gespeichert wird nur über den Spielstand-Dienst (Data), nie direkt im Profil.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = requireChild(Shared, "Net")
local Config = requireChild(Shared, "Config")
local SharedData = requireChild(Shared, "Data")
local Data = requireChild(ServerScriptService:WaitForChild("Server"), "Data")

local Leveling = Config.Leveling

export type Stats = { hp: number, attack: number, defense: number, speed: number }

type Remotes = {
	xpGained: RemoteEvent,
	levelUp: RemoteEvent,
	fossilized: RemoteEvent,
	prepareFossilize: RemoteFunction,
	confirmFossilize: RemoteFunction,
}

type PendingConfirm = {
	uid: string,
	token: string,
	expiresAt: number,
}

local MAX_UID_LENGTH = 64

local LevelingService = {}

--- Signale für andere Dienste (z. B. Park, Begleiter, Lexikon). Parameter: (player, info).
local levelUpBindable = Instance.new("BindableEvent")
local fossilizedBindable = Instance.new("BindableEvent")
LevelingService.LevelUp = levelUpBindable.Event
LevelingService.Fossilized = fossilizedBindable.Event

local remotes: Remotes? = nil
local pendingConfirms: { [Player]: PendingConfirm } = {}
local warnedUnknownIds: { [string]: boolean } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function getRemotes(): Remotes
	local existing = remotes
	if existing then
		return existing
	end
	local created: Remotes = {
		xpGained = Net.event("Leveling", "XpGained"),
		levelUp = Net.event("Leveling", "LevelUp"),
		fossilized = Net.event("Leveling", "Fossilized"),
		prepareFossilize = Net.func("Leveling", "PrepareFossilize"),
		confirmFossilize = Net.func("Leveling", "ConfirmFossilize"),
	}
	remotes = created
	return created
end

--- Schickt ein Ereignis an den Client. Fehler hier dürfen nie den Aufrufer (z. B. den Kampf) stoppen.
local function safeFire(remote: RemoteEvent, player: Player, payload: any)
	local ok, err = pcall(function()
		remote:FireClient(player, payload)
	end)
	if not ok then
		warn(`[LevelingService] Senden an {player.Name} fehlgeschlagen: {err}`)
	end
end

--- Ruft eine Funktion eines anderen Dienstes auf, ohne dass ein fehlender Dienst stört.
--- Rückgabe: Ergebnis der Funktion oder `default`.
local function callService(serviceName: string, functionName: string, default: any, ...: any): any
	local container = script.Parent
	local module = if container then container:FindFirstChild(serviceName) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return default
	end
	local okRequire, service = pcall(require :: any, module)
	if not okRequire or type(service) ~= "table" then
		return default
	end
	local fn = service[functionName]
	if type(fn) ~= "function" then
		return default
	end
	local okCall, result = pcall(fn, ...)
	if not okCall then
		warn(`[LevelingService] {serviceName}.{functionName} fehlgeschlagen: {result}`)
		return default
	end
	return result
end

local function isValidUid(uid: any): boolean
	return type(uid) == "string" and #uid >= 1 and #uid <= MAX_UID_LENGTH and string.match(uid, "^[%w_]+$") ~= nil
end

local function isPlayer(value: any): boolean
	return typeof(value) == "Instance" and (value :: Instance):IsA("Player")
end

local function getDisplayName(dinoId: string): string
	local dinoDef = Config.Dinos.get(dinoId)
	if dinoDef then
		return dinoDef.displayName
	end
	local hybridDef = Config.Hybrids.get(dinoId)
	if hybridDef then
		return hybridDef.displayName
	end
	return dinoId
end

--- Seltenheits-ID und Modellfaktor (Seltenheit × Config.ModelSizes, wie DinoBuilder.scaleFor).
local function getRarityInfo(dinoId: string): (string?, number)
	-- Grössenfaktor pro Dino aus Config.ModelSizes (wie DinoBuilder.scaleFor mit dinoId)
	local sizeFactor = if Config.ModelSizes and Config.ModelSizes.get then Config.ModelSizes.get(dinoId) else 1
	local rarityId = SharedData.getRarity(dinoId)
	if rarityId == nil then
		return nil, sizeFactor
	end
	local def = Config.Rarities.get(rarityId)
	if def and type(def.modelScale) == "number" then
		return rarityId, def.modelScale * sizeFactor
	end
	return rarityId, sizeFactor
end

local function percentText(factor: number): string
	return tostring(math.floor((factor - 1) * 100 + 0.5)) .. " %"
end

--- Gesamtgrösse des Modells (Seltenheit × Level × Fossil), gleich wie im DinoBuilder.
local function modelScale(rarityScale: number, level: number, fossilized: boolean): number
	return rarityScale * Leveling.getLevelScale(level, fossilized)
end

---------------------------------------------------------------------------
-- Kampfwerte
---------------------------------------------------------------------------

--- Platzhalter für unbekannte Dino-IDs (ausgewogener Gewöhnlich-Dino), damit ein Kampf nie abstürzt.
local function placeholderStats(level: number, fossilized: boolean, variant: string?): Stats
	local base: Stats = {
		hp = SharedData.Balance.ReferenceHp,
		attack = 100,
		defense = 100,
		speed = 100,
	}
	return Leveling.computeStats(base, level, fossilized, variant)
end

--- Kampfwerte eines Dinos inkl. Basiswerte (Dino/Hybrid), Level, Fossil-Bonus und Variante.
--- `dinoInstance` ist ein Eintrag aus dem Profil (dinoId, level, variant, fossilized).
--- Passiv-Effekte der Hybride sind nicht eingerechnet (Sache des Kampfsystems).
--- Unbekannte oder kaputte Eingabe: Platzhalterwerte und eine Warnung (einmal pro ID).
function LevelingService.getStats(dinoInstance: any): Stats
	if type(dinoInstance) ~= "table" then
		warn("[LevelingService] getStats: kein Dino übergeben.")
		return placeholderStats(1, false, nil)
	end
	local dinoId = dinoInstance.dinoId
	local level = dinoInstance.level
	local variant: string? = if type(dinoInstance.variant) == "string" then dinoInstance.variant else nil
	local fossilized = dinoInstance.fossilized == true
	if type(level) ~= "number" then
		level = 1
	end
	if type(dinoId) ~= "string" then
		warn("[LevelingService] getStats: Dino ohne gültige dinoId.")
		return placeholderStats(level, fossilized, variant)
	end
	local stats = Leveling.getStats({
		dinoId = dinoId,
		level = level,
		variant = variant,
		fossilized = fossilized,
		egg = if type(dinoInstance.egg) == "string" then dinoInstance.egg else nil, -- 13.12.2026: Herkunfts-Ei
	})
	if stats == nil then
		if not warnedUnknownIds[dinoId] then
			warnedUnknownIds[dinoId] = true
			warn(`[LevelingService] getStats: unbekannte Dino-ID '{dinoId}', Platzhalterwerte.`)
		end
		return placeholderStats(level, fossilized, variant)
	end
	return stats
end

---------------------------------------------------------------------------
-- XP
---------------------------------------------------------------------------

--- Meldet XP-Gewinn und Level-Up an Client und andere Dienste. Darf nie werfen.
local function notifyProgress(
	player: Player,
	uid: string,
	dinoId: string,
	variant: string,
	fossilized: boolean,
	gained: number,
	oldLevel: number,
	newLevel: number,
	newXp: number
)
	local remoteSet = getRemotes()
	local leveledUp = newLevel > oldLevel

	safeFire(remoteSet.xpGained, player, {
		uid = uid,
		dinoId = dinoId,
		gained = gained,
		level = newLevel,
		xp = newXp,
		xpNeeded = Leveling.xpForLevel(newLevel),
		leveledUp = leveledUp,
	})

	if not leveledUp then
		return
	end

	local rarityId, rarityScale = getRarityInfo(dinoId)
	local info: any = {
		uid = uid,
		dinoId = dinoId,
		variant = variant,
		rarity = rarityId,
		oldLevel = oldLevel,
		newLevel = newLevel,
		levelsGained = newLevel - oldLevel,
		maxed = newLevel >= Leveling.maxLevel,
		-- Gesamtgrösse des Modells vorher/nachher (Seltenheit × Level × Fossil) für die Wachstums-Animation.
		modelScaleFrom = modelScale(rarityScale, oldLevel, fossilized),
		modelScaleTo = modelScale(rarityScale, newLevel, fossilized),
		statsBefore = LevelingService.getStats({
			dinoId = dinoId,
			level = oldLevel,
			variant = variant,
			fossilized = fossilized,
		}),
		stats = LevelingService.getStats({
			dinoId = dinoId,
			level = newLevel,
			variant = variant,
			fossilized = fossilized,
		}),
	}
	safeFire(remoteSet.levelUp, player, info)
	levelUpBindable:Fire(player, info)
end

--[[
	Gibt einem Dino XP. Nur für Server-Dienste (Kampf). Es gibt KEIN Remote dafür.

	Rückgabe: (newLevel, leveledUp, errorCode?)
	  - Erfolg: neues Level, true wenn mindestens ein Level dazukam.
	  - Max-Level (999): (999, false, "maxLevel"), nichts wird geändert.
	  - Fehler (Dino nicht im Besitz, gelöscht, im Handel, ungültige Menge):
	    (aktuelles Level oder 0 wenn der Dino nicht existiert, false, Code). Es wird nichts geändert.

	Mehrere Level-Ups auf einmal sind möglich. Die Menge muss eine endliche Zahl >= 1 sein
	(NaN, Unendlich, 0 und negative Werte werden abgelehnt, Kommazahlen abgerundet) und wird auf
	Leveling.maxXpPerCall begrenzt. Der Dino muss im Profil des Spielers liegen: fremde oder
	gelöschte uids ändern nichts.
]]
--- 12.12.2026: `maxAmount` (optional, nur Server) hebt den Deckel an, z. B. Verfüttern (Leveling.feed.maxXpPerFeed).
function LevelingService.addXp(player: Player, uid: string, amount: number, maxAmount: number?): (number, boolean, string?)
	if not isPlayer(player) or not isValidUid(uid) then
		return 0, false, "invalidArgument"
	end
	if type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount == -math.huge then
		return 0, false, "invalidAmount"
	end
	local cap = Leveling.maxXpPerCall
	if type(maxAmount) == "number" and maxAmount == maxAmount and maxAmount > cap then
		cap = math.min(maxAmount, Leveling.feed.maxXpPerFeed)
	end
	local gained = math.floor(math.min(amount, cap))
	if gained < 1 then
		return 0, false, "invalidAmount"
	end

	if not Data.isLoaded(player) then
		return 0, false, "notLoaded"
	end
	local dino = Data.getDino(player, uid)
	if dino == nil then
		return 0, false, "notOwned"
	end

	-- Werte merken, bevor Data den Dino ändert (dino ist die echte Tabelle im Profil).
	local dinoId: string = dino.dinoId
	local variant: string = dino.variant
	local fossilized: boolean = dino.fossilized == true
	local oldLevel: number = dino.level
	local oldXp: number = dino.xp

	if dino.tradeId ~= nil then
		return oldLevel, false, "inTrade"
	end
	if oldLevel >= Leveling.maxLevel then
		return oldLevel, false, "maxLevel"
	end

	local newLevel, newXp = Leveling.applyXp(oldLevel, oldXp, gained)
	local ok, err = Data.setDinoProgress(player, uid, newLevel, newXp)
	if not ok then
		return oldLevel, false, err or "saveFailed"
	end

	local leveledUp = newLevel > oldLevel
	if leveledUp then
		-- Bestenliste "höchstes Dino-Level" (setDinoProgress pflegt highestLevel ebenfalls; doppelt schadet nicht).
		Data.setStatMax(player, "highestLevel", newLevel)
		if newLevel >= Leveling.maxLevel then
			-- Langzeitziel erreicht: sofort sichern.
			task.spawn(Data.saveNow, player)
		end
	end

	local okNotify, errNotify = pcall(notifyProgress, player, uid, dinoId, variant, fossilized, gained, oldLevel, newLevel, newXp)
	if not okNotify then
		warn(`[LevelingService] Meldung an Client fehlgeschlagen: {errNotify}`)
	end

	return newLevel, leveledUp, nil
end

---------------------------------------------------------------------------
-- Fossilisieren
---------------------------------------------------------------------------

local ERROR_TEXTS: { [string]: string } = {
	invalidArgument = "Ungültige Anfrage.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	notOwned = "Diesen Dino besitzt du nicht.",
	alreadyFossilized = "Dieser Dino ist schon fossilisiert.",
	levelTooLow = "Nur Dinos auf Level " .. tostring(Leveling.fossilize.requiredLevel) .. " können fossilisiert werden.",
	inTrade = "Während eines Handels kannst du nichts fossilisieren.",
	inBattle = "Im Kampf kannst du nichts fossilisieren.",
	tooFast = "Bitte warte einen Moment.",
	expired = "Die Bestätigung ist abgelaufen. Bitte starte das Fossilisieren neu.",
	noRequest = "Bitte starte das Fossilisieren zuerst und bestätige danach.",
	limitReached = "Du hast die Höchstzahl an Fossil-Trophäen erreicht.",
	internalError = "Fossilisieren ist gerade nicht möglich. Versuche es später noch einmal.",
}

local function fail(code: string): any
	return {
		ok = false,
		error = code,
		message = ERROR_TEXTS[code] or ERROR_TEXTS.internalError,
	}
end

--- Prüft alle Bedingungen. Rückgabe: (dino, nil) oder (nil, Fehlercode).
local function checkFossilizable(player: Player, uid: any): (any?, string?)
	if not isValidUid(uid) then
		return nil, "invalidArgument"
	end
	if not Data.isLoaded(player) then
		return nil, "notLoaded"
	end
	local dino = Data.getDino(player, uid)
	if dino == nil then
		return nil, "notOwned"
	end
	if dino.fossilized == true then
		return nil, "alreadyFossilized"
	end
	if dino.level < Leveling.fossilize.requiredLevel then
		return nil, "levelTooLow"
	end
	if dino.tradeId ~= nil or Data.isTradeBusy(player) or callService("TradeService", "isTrading", false, player) == true then
		return nil, "inTrade"
	end
	if callService("BattleService", "isInBattle", false, player) == true then
		return nil, "inBattle"
	end
	return dino, nil
end

local function trophyIdFor(dinoId: string): string?
	local id = Leveling.fossilize.trophyPrefix .. dinoId
	if #id <= 64 and string.match(id, "^[%w_]+$") ~= nil then
		return id
	end
	return nil
end

--- Schritt 1: Vorschau. Prüft alles, merkt sich eine einmalige Bestätigung und liefert den Text.
local function prepareFossilize(player: Player, ...: any): any
	local uid: any = ...
	if not Net.rateLimit(player, "Leveling.PrepareFossilize", 2) then
		return fail("tooFast")
	end
	local dino, err = checkFossilizable(player, uid)
	if dino == nil then
		return fail(err or "internalError")
	end

	local fossilizeConfig = Leveling.fossilize
	local token = HttpService:GenerateGUID(false)
	local confirmSeconds: number = fossilizeConfig.confirmSeconds
	pendingConfirms[player] = {
		uid = uid,
		token = token,
		expiresAt = os.clock() + confirmSeconds,
	}

	local dinoId: string = dino.dinoId
	local name = getDisplayName(dinoId)
	local statsBefore = LevelingService.getStats({ dinoId = dinoId, level = dino.level, variant = dino.variant, fossilized = false })
	local statsAfter = LevelingService.getStats({ dinoId = dinoId, level = dino.level, variant = dino.variant, fossilized = true })

	local lines: { string } = {
		`{name} (Level {dino.level}) wird fossilisiert.`,
		"Du bekommst dafür:",
		"• eine Fossil-Trophäe, die dir für immer gehört",
		`• dauerhaft +{percentText(fossilizeConfig.statMultiplier)} auf die Kampfwerte dieses Dinos`,
		`• ein um {percentText(1 + fossilizeConfig.modelScaleBonus)} grösseres Modell`,
	}
	if fossilizeConfig.resetsLevel then
		table.insert(lines, "Der Dino startet danach wieder auf Level 1 und behält seinen Bonus.")
	else
		table.insert(lines, "Der Dino behält sein Level und bleibt spielbar. Er wird nicht verbraucht.")
	end
	table.insert(lines, "Das kann nicht rückgängig gemacht werden.")

	return {
		ok = true,
		token = token,
		expiresIn = confirmSeconds,
		uid = uid,
		dinoId = dinoId,
		displayName = name,
		level = dino.level,
		statMultiplier = fossilizeConfig.statMultiplier,
		modelScaleBonus = fossilizeConfig.modelScaleBonus,
		resetsLevel = fossilizeConfig.resetsLevel,
		statsBefore = statsBefore,
		statsAfter = statsAfter,
		title = "Dino fossilisieren?",
		lines = lines,
		confirmText = "Ja, fossilisieren",
		cancelText = "Abbrechen",
	}
end

--- Schritt 2: Bestätigung mit dem Token aus Schritt 1. Der Token gilt einmal und läuft ab.
local function confirmFossilize(player: Player, ...: any): any
	local uid: any, token: any = ...
	if not Net.rateLimit(player, "Leveling.ConfirmFossilize", 2) then
		return fail("tooFast")
	end
	if not isValidUid(uid) or type(token) ~= "string" or #token > 64 then
		return fail("invalidArgument")
	end
	local pending = pendingConfirms[player]
	if pending == nil or pending.uid ~= uid or pending.token ~= token then
		return fail("noRequest")
	end
	pendingConfirms[player] = nil -- einmal benutzbar
	if os.clock() > pending.expiresAt then
		return fail("expired")
	end

	-- Alles noch einmal prüfen: zwischen Vorschau und Bestätigung kann ein Kampf oder Handel begonnen haben.
	local dino, err = checkFossilizable(player, uid)
	if dino == nil then
		return fail(err or "internalError")
	end

	local fossilizeConfig = Leveling.fossilize
	local dinoId: string = dino.dinoId
	local variant: string = dino.variant
	local level: number = dino.level

	local ok, fossilizeErr = Data.fossilizeDino(player, uid)
	if not ok then
		return fail(fossilizeErr or "internalError")
	end

	-- Permanente Trophäe (pro Art). Scheitert sie, bleibt der Eintrag in fossilTrophies trotzdem bestehen.
	local trophyId: string? = nil
	local trophyIsNew = false
	if fossilizeConfig.grantsTrophy then
		trophyId = trophyIdFor(dinoId)
		if trophyId then
			local isNew, trophyErr = Data.grantTrophy(player, trophyId)
			trophyIsNew = isNew == true
			if trophyErr then
				warn(`[LevelingService] Trophäe '{trophyId}' nicht vergeben: {trophyErr}`)
			end
		end
	end

	local finalLevel = level
	if fossilizeConfig.resetsLevel then
		local resetOk = Data.setDinoProgress(player, uid, Leveling.startLevel, 0)
		if resetOk then
			finalLevel = Leveling.startLevel
		end
	end

	-- Prestige ist wertvoll: sofort speichern.
	task.spawn(Data.saveNow, player)

	local rarityId, rarityScale = getRarityInfo(dinoId)
	local info: any = {
		uid = uid,
		dinoId = dinoId,
		variant = variant,
		rarity = rarityId,
		level = finalLevel,
		trophyId = trophyId,
		trophyIsNew = trophyIsNew,
		modelScaleFrom = modelScale(rarityScale, level, false),
		modelScaleTo = modelScale(rarityScale, finalLevel, true),
		statsBefore = LevelingService.getStats({ dinoId = dinoId, level = level, variant = variant, fossilized = false }),
		stats = LevelingService.getStats({ dinoId = dinoId, level = finalLevel, variant = variant, fossilized = true }),
	}

	local okNotify, errNotify = pcall(function()
		safeFire(getRemotes().fossilized, player, info)
		fossilizedBindable:Fire(player, info)
	end)
	if not okNotify then
		warn(`[LevelingService] Meldung 'Fossilized' fehlgeschlagen: {errNotify}`)
	end

	local result: any = table.clone(info)
	result.ok = true
	result.message = `{getDisplayName(dinoId)} wurde fossilisiert! Die Trophäe gehört dir für immer.`
	return result
end

--- Schützt einen Remote-Handler: ein Fehler im Code gibt dem Client eine saubere Antwort statt nil.
local function guarded(name: string, handler: (Player, ...any) -> any): (Player, ...any) -> any
	return function(player: Player, ...: any): any
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(`[LevelingService] {name} Fehler: {result}`)
			return fail("internalError")
		end
		return result
	end
end

---------------------------------------------------------------------------
-- Dienst-Lebenszyklus
---------------------------------------------------------------------------

function LevelingService:Init()
	getRemotes()
end

function LevelingService:Start()
	local remoteSet = getRemotes()
	remoteSet.prepareFossilize.OnServerInvoke = guarded("PrepareFossilize", prepareFossilize)
	remoteSet.confirmFossilize.OnServerInvoke = guarded("ConfirmFossilize", confirmFossilize)

	Players.PlayerRemoving:Connect(function(player)
		pendingConfirms[player] = nil
	end)
end

return LevelingService
