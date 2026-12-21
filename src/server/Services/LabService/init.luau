--!strict
--[[
	LabService – das DNA-Labor (Agent 18).

	Zwei Dinos zu einem Hybriden fusionieren. Beide Eltern werden verbraucht, die Fusion kostet
	Zweitwährung nach der Seltenheit des selteneren Elternteils (Economy.fusionCostByRarity × Lab.costMultiplier,
	fast-paced 07.12.2026). Die Vorschau zeigt Kosten und den Stärke-Vergleich Eltern gegen Hybrid.
	Alles entscheidet der Server, der Client zeigt nur an.

	Remotes (System "Lab", Details in docs/systeme/Lab.md):
	  Lab.GetInfo  (RemoteFunction)  Client -> Server: ()                          -> Infos
	  Lab.Preview  (RemoteFunction)  Client -> Server: (uidA, uidB)                -> Vorschau
	  Lab.Fuse     (RemoteFunction)  Client -> Server: (uidA, uidB, previewKey)    -> Ergebnis
	  Lab.Fused    (RemoteEvent)     Server -> Client: (Ergebnis)  nur bei Erfolg (Enthüllung)

	Kein Duplizieren:
	- Fuse prüft alles neu (Evaluate.run wartet nie) und ruft SOFORT danach Data.exchange auf.
	  Zwischen Prüfung und Tausch gibt es kein Warten. Data.exchange entfernt beide Eltern, zieht die
	  Kosten ab und fügt den Hybriden hinzu: alles oder nichts, und prüft Besitz, Handel-Sperre,
	  Schutz und Guthaben selbst nochmals.
	- Pro Spieler läuft höchstens eine Fusion gleichzeitig (Doppelklick).
	- Handel und Verkauf derselben uids: Data entscheidet; wer zuerst kommt, gewinnt, der andere
	  bekommt notOwned/inTrade.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerRoot = ServerScriptService:WaitForChild("Server")

local Net = require(Shared:WaitForChild("Net") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local LabConfig = require(Shared:WaitForChild("Config"):WaitForChild("Lab") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Trait "Fusion günstiger" (Anzeige der Kosten)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Traits = require(Shared:WaitForChild("Config"):WaitForChild("Traits") :: ModuleScript) :: any
local Data = require(ServerRoot:WaitForChild("Data") :: ModuleScript)
local Evaluate = require(script:WaitForChild("Evaluate") :: ModuleScript)

type Payload = { [string]: any }

local LabService = {}

local MAX_KEY_LENGTH = 512

--- Spieler, für die gerade eine Fusion läuft.
local busy: { [Player]: boolean } = {}
--- Spieler, für die schon ein Speichern wartet (nicht stapeln).
local saving: { [Player]: boolean } = {}

local fusedEvent: RemoteEvent? = nil
local initialized = false

---------------------------------------------------------------------------
-- Antworten
---------------------------------------------------------------------------

local function failResult(code: string, text: string, preview: Payload?): Payload
	return { ok = false, code = code, message = text, preview = preview }
end

local function errorText(code: string?): string
	if code ~= nil then
		local text = LabConfig.errorTexts[code]
		if text then
			return text
		end
	end
	return LabConfig.texts.unknownError
end

local function saveSoon(player: Player)
	if not LabConfig.saveAfterFusion or saving[player] then
		return
	end
	saving[player] = true
	task.spawn(function()
		pcall(Data.saveNow, player)
		saving[player] = nil
	end)
end

---------------------------------------------------------------------------
-- GetInfo
---------------------------------------------------------------------------

local function handleGetInfo(player: Player): Payload
	if not Net.rateLimit(player, "Lab.GetInfo", LabConfig.rateLimits.info) then
		return failResult("rateLimited", LabConfig.texts.rateLimited, nil)
	end
	local currency = Config.Economy.currency
	-- Kosten je Hybrid-Seltenheit, häufig -> selten (fast-paced 07.12.2026).
	local costRows: { Payload } = {}
	local costMin, costMax = math.huge, 0
	-- Welle D 08.12.2026: Kosten mit Trait-Rabatt (wie Evaluate)
	local discount = Traits.forProfile(Data.getProfile(player)).fusionDiscount
	local worldFactor = Dragons.scaled(player, 1, "Fossils") -- 21.12.2026: Drachenwelt zahlt mit Crystals
	for _, rarity in Config.Rarities.list do
		if Config.Economy.fusionCostByRarity[rarity.id] ~= nil then
			local cost = Traits.discounted(LabConfig.getCost(rarity.id, rarity.id) * worldFactor, discount)
			table.insert(costRows, { rarity = rarity.id, rarityName = rarity.displayName, cost = cost })
			costMin = math.min(costMin, cost)
			costMax = math.max(costMax, cost)
		end
	end
	if costMin == math.huge then
		costMin = 0
	end
	local costByRarity = table.clone(LabConfig.getCostTable())
	for id, cost in costByRarity do
		costByRarity[id] = cost * worldFactor
	end
	return {
		ok = true,
		--- Günstigste Fusion (älteres Feld, bleibt für alte Clients). Neu: costRows / costMin / costMax.
		cost = costMin,
		costMin = costMin,
		costMax = costMax,
		costRows = costRows,
		costByRarity = costByRarity,
		currencyId = currency.id,
		currencyName = currency.displayName,
		currencyBalance = Data.getCurrency(player),
		hybridCount = Config.Hybrids.count,
		resultLevelMode = LabConfig.result.levelMode,
		resultLevel = LabConfig.result.level,
		resultVariant = LabConfig.result.variant,
		requirePreviewKey = LabConfig.requirePreviewKey,
	}
end

---------------------------------------------------------------------------
-- Vorschau
---------------------------------------------------------------------------

local function handlePreview(player: Player, uidA: any, uidB: any): Payload
	if not Net.rateLimit(player, "Lab.Preview", LabConfig.rateLimits.preview) then
		return failResult("rateLimited", LabConfig.texts.rateLimited, nil)
	end
	local external = Evaluate.getExternalState(player) -- darf warten
	local evaluation = Evaluate.run(player, uidA, uidB, external) -- wartet nie
	if not evaluation.ok or evaluation.preview == nil then
		return failResult(
			evaluation.errorCode or "unknown",
			evaluation.errorText or LabConfig.texts.unknownError,
			nil
		)
	end
	return evaluation.preview
end

---------------------------------------------------------------------------
-- Fusion
---------------------------------------------------------------------------

local function runFusion(player: Player, uidA: any, uidB: any, previewKey: any): Payload
	local T = LabConfig.texts

	if LabConfig.requirePreviewKey and (type(previewKey) ~= "string" or #previewKey > MAX_KEY_LENGTH) then
		return failResult("previewRequired", T.previewRequired, nil)
	end

	-- 1. Andere Dienste fragen (darf warten). Danach NICHTS aus der Zeit davor als gültig annehmen.
	local external = Evaluate.getExternalState(player)

	-- 2. Alles neu prüfen (wartet nie).
	local evaluation = Evaluate.run(player, uidA, uidB, external)
	local preview = evaluation.preview
	if not evaluation.ok or preview == nil then
		return failResult(evaluation.errorCode or "unknown", evaluation.errorText or T.unknownError, nil)
	end
	if not evaluation.canFuse or evaluation.spec == nil then
		local blockers = preview.blockers :: { Payload }
		local first = blockers[1]
		if first then
			return failResult(first.code :: string, first.text :: string, preview)
		end
		return failResult("unknown", T.unknownError, preview)
	end
	if LabConfig.requirePreviewKey and previewKey ~= evaluation.previewKey then
		return failResult("previewStale", T.previewStale, preview)
	end

	-- 3. Ab hier KEIN Warten mehr bis zum Ende des Tauschs.
	local hybridInfo = preview.hybrid :: Payload
	local hybridId = hybridInfo.dinoId :: string
	local firstTime = hybridInfo.firstTime == true

	-- 15.12.2026: Variante würfeln (je 50 % von Elternteil A oder B; bei gleicher Variante sicher diese)
	local spec = evaluation.spec :: Payload
	local options = evaluation.variantOptions
	if type(options) == "table" and #options == 2 then
		spec.variant = options[Random.new():NextInteger(1, 2)]
	end

	local okExchange, exchangeError, newUids, isNew = Data.exchange(player, {
		remove = { uidA, uidB },
		spend = evaluation.cost,
		add = { evaluation.spec },
	})
	if not okExchange or newUids == nil or newUids[1] == nil then
		local code = exchangeError or "unknown"
		return failResult(code, errorText(code), nil)
	end

	-- Gemerkt, dass dieser Hybrid schon einmal erschaffen wurde (nur für die Enthüllung).
	-- Direkt nach dem Tausch, ohne Warten: beides landet im selben Speicherstand.
	Data.update(player, function(profile)
		local lab = profile.extra.Lab
		if type(lab) ~= "table" then
			lab = {}
			profile.extra.Lab = lab
		end
		if type(lab.created) ~= "table" then
			lab.created = {}
		end
		lab.created[hybridId] = true
	end)
	Data.incrementStat(player, "fusions", 1)
	-- ENDE des Abschnitts ohne Warten.

	local hybrid = table.clone(hybridInfo)
	hybrid.uid = newUids[1]
	hybrid.isHybrid = true
	if hybrid.variant ~= spec.variant then
		hybrid.variant = spec.variant
		hybrid.variantName = Evaluate.variantName(spec.variant)
		local okStats, stats = pcall(Evaluate.statsOf, {
			uid = hybrid.uid,
			dinoId = hybridId,
			variant = spec.variant,
			level = hybrid.level,
			xp = 0,
			fossilized = false,
			isHybrid = true,
			obtainedAt = 0,
		}, external)
		if okStats and stats ~= nil then
			hybrid.stats = stats
		end
	end

	local result: Payload = {
		ok = true,
		hybrid = hybrid,
		--- true = erster selbst erschaffener Hybrid dieser Art -> Enthüllungs-Animation.
		firstTime = firstTime,
		--- true = der Lexikon-Eintrag (Hybrid, Variante "None") ist neu.
		newLexiconEntry = isNew ~= nil and isNew[1] == true,
		--- Die verbrauchten Eltern (Anzeige).
		consumed = preview.parents,
		cost = evaluation.cost,
		currencyName = preview.currencyName,
		currencyBalance = Data.getCurrency(player),
		fusionNumber = Data.getStat(player, "fusions"),
	}

	saveSoon(player)

	local event = fusedEvent
	if event then
		event:FireClient(player, result)
	end
	return result
end

local function handleFuse(player: Player, uidA: any, uidB: any, previewKey: any): Payload
	if not Net.rateLimit(player, "Lab.Fuse", LabConfig.rateLimits.fuse) then
		return failResult("rateLimited", LabConfig.texts.rateLimited, nil)
	end
	if busy[player] then
		return failResult("busy", LabConfig.texts.busy, nil)
	end
	busy[player] = true
	local ok, result = pcall(runFusion, player, uidA, uidB, previewKey)
	busy[player] = nil
	if not ok then
		warn(`[LabService] Fehler bei der Fusion von {player.Name}: {result}`)
		return failResult("internalError", LabConfig.texts.unknownError, nil)
	end
	return result
end

---------------------------------------------------------------------------
-- Dienst
---------------------------------------------------------------------------

--- Remotes anlegen. (Der Client wartet auf sie.)
function LabService:Init()
	if initialized then
		return
	end
	initialized = true

	fusedEvent = Net.event("Lab", "Fused")

	local getInfo = Net.func("Lab", "GetInfo")
	getInfo.OnServerInvoke = function(player: Player): any
		local ok, result = pcall(handleGetInfo, player)
		if not ok then
			warn(`[LabService] GetInfo: {result}`)
			return failResult("internalError", LabConfig.texts.unknownError, nil)
		end
		return result
	end

	local previewRemote = Net.func("Lab", "Preview")
	previewRemote.OnServerInvoke = function(player: Player, uidA: any, uidB: any): any
		local ok, result = pcall(handlePreview, player, uidA, uidB)
		if not ok then
			warn(`[LabService] Preview: {result}`)
			return failResult("internalError", LabConfig.texts.unknownError, nil)
		end
		return result
	end

	local fuseRemote = Net.func("Lab", "Fuse")
	fuseRemote.OnServerInvoke = function(player: Player, uidA: any, uidB: any, previewKey: any): any
		return handleFuse(player, uidA, uidB, previewKey)
	end

	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		saving[player] = nil
	end)
end

return LabService
