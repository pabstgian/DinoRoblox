--!strict
--[[
	InventoryService (Agent 15) – Inventar-Infos, Dinos verkaufen, Sperren, Favoriten.

	Verkaufen:
	- gegen MÜNZEN (Münzen-Wirtschaft 08.12.2026, vorher Fossilien; Preis: Economy.getSellPrice(Seltenheit,
	  Variante, Hybrid) aus Economy.coins, mal Economy.coins.eventMultiplier)
	- einzeln oder mehrere (Liste von uids) oder per Filter (z. B. "alle Gewöhnlichen ohne Variante")
	- NICHT verkaufbar: im Kampf-Team, Begleiter, im Park, gesperrt (locked), Favorit,
	  im Handel (tradeId oder im Angebot eines offenen Handelsfensters). Während Data.executeTrade
	  läuft, wird gar nichts verkauft.
	- Unteilbar: erst ALLES prüfen, dann Data.exchange (Dinos weg + Münzen dazu in einem Schritt, earnCoins;
	  je 50 Dinos ein Aufruf, alle Aufrufe direkt hintereinander ohne Warten).
	- Liste: alles oder nichts (ein gesperrter Dino in der Liste -> nichts verkauft, Hinweis).
	  Filter: überspringt geschützte Dinos von selbst.

	Sperren = Data.setDinoLocked (profile.dinos[uid].locked).
	Favorit  = eigener Merker in profile.extra.Inventory.favorites[uid] (über Data.update),
	           schützt ebenfalls vor dem Verkauf und dient der Sortierung in der UI.

	Öffentliche Funktionen:
	  InventoryService.getInventory(player)        Inventar-Schnappschuss (wie Remote GetInventory)
	  InventoryService.canSell(player, uid)        (true) oder (false, Grund)
	  InventoryService.isFavorite(player, uid)
	  InventoryService.getSellPrice(dino, player?) Preis eines DinoInstance in Münzen (Münzen-Wirtschaft 08.12.2026;
	                                               der Gamepass "Doppelte Fossilien" wirkt nicht mehr auf den Verkauf)

	Münzen an den Client (Münzen-Wirtschaft 08.12.2026): Remote `Inventory.Coins` (Server -> Client)
	{ coins, delta, reason, coinsName } bei jeder Änderung (Data.CoinsChanged: Verkauf, Kampf, Pets, Rebirth),
	dazu `coins`/`coinsName` im Inventar-Schnappschuss.

	Welle E 08.12.2026 ("Mehr Platz" für Fossilien, Draw.inventory.slotUpgrade): Remote `Inventory.BuySlots` (Func)
	kauft die nächste Stufe (Data.buyInventorySlots, Preis und Plätze vom Server). Stand im Schnappschuss unter
	`slotUpgrade`. Weil Dinos beim Rebirth jetzt bleiben, schützt der Verkaufs-Filter keepLeveled nach einem Rebirth
	nichts mehr (alle Dinos sind wieder Level 1); Team, Pets, Park, Favoriten und Sperren schützen weiter.

	Remotes und Felder: docs/systeme/Inventory.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local PlayerData: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local Draw = Config.Draw
local Economy = Config.Economy
local Rarities = Config.Rarities
local Variants = Config.Variants
local Dinos = Config.Dinos
local Hybrids = Config.Hybrids
local Luck = Config.Luck

local SYSTEM = "Inventory"
--- Höchstens so viele Dinos nimmt Data.exchange pro Aufruf (DataConfig.MaxDinosPerCall).
local EXCHANGE_CHUNK = 50
local MAX_UID_LENGTH = 64

local InventoryService = {}

local remotes: { [string]: any } = {}
local pendingUpdate: { [Player]: boolean } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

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

local function notify(player: Player, code: string, values: { [string]: any }?)
	if remotes.Notice == nil or player.Parent ~= Players then
		return
	end
	-- Münzen-Wirtschaft 08.12.2026: {currency} in den Verkaufs-Texten = Münzen
	local merged: { [string]: any } = { currency = (require :: any)(ReplicatedStorage.Shared.Config.Dragons).coinName(player, Economy.coins.displayName), max = Draw.inventory.maxSellPerRequest }
	if values then
		for key, value in values do
			merged[key] = value
		end
	end
	local template = Draw.inventoryMessages[code] or Draw.inventoryMessages.failed
	remotes.Notice:FireClient(player, {
		code = code,
		message = fill(template, merged),
		values = values,
	})
end

local function getDinoName(dinoId: string): string
	local def = Dinos.get(dinoId)
	if def then
		return def.displayName
	end
	-- Fehler-Runde C (docs/ABGLEICH.md V4): Fantasy-Dinos entfernt.
	local hybrid = Hybrids.get(dinoId)
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

local function getRarityId(dinoId: string): string
	local rarity = GameData.getRarity(dinoId)
	if type(rarity) == "string" and Rarities.get(rarity) then
		return rarity
	end
	return "Common"
end

--- Verkaufspreis eines Dinos in MÜNZEN (ganze Zahl >= 0, Economy.coins.sellPrice × Variante × Hybrid × Event).
--- Münzen-Wirtschaft 08.12.2026: vorher Fossilien mit dem Gamepass "Doppelte Fossilien"; der Pass wirkt nur noch auf
--- Fossilien (Kampf), nicht auf Münzen. `player` bleibt für spätere Faktoren pro Spieler. Wartet nie.
local function coinEventMultiplier(): number
	local value = Economy.coins and Economy.coins.eventMultiplier
	if type(value) ~= "number" or value ~= value or value < 0 or value > 1000 then
		return 1
	end
	return value
end

--- Dino-Hybrid oder Hybrid-Drache (21.12.2026; der Drache trägt kein isHybrid im Spielstand).
local function isHybridDino(dino: any): boolean
	return dino.isHybrid == true or (require :: any)(ReplicatedStorage.Shared.Config.Dragons).kindOf(dino.dinoId) == "Hybrid"
end

function InventoryService.getSellPrice(dino: { [string]: any }, player: Player?): number
	local Dragons = (require :: any)(ReplicatedStorage.Shared.Config.Dragons)
	local isHybrid = isHybridDino(dino)
	local price = Economy.getSellPrice(getRarityId(dino.dinoId), dino.variant or "None", isHybrid)
	-- 21.12.2026: Drachen bringen so viel mehr, wie ihre Eier mehr kosten (gleiches Verhältnis wie bei den Dinos)
	-- (nur in der Drachenwelt, dort gibt es Scales; in der Dino-Welt Münzen wie für ihre Dino-Art)
	if Dragons.dinoOf(dino.dinoId) ~= nil and Dragons.isActive(player) then
		price = Luck.finite(price, 0) * Dragons.coinFactor
	end
	price = Luck.finite(price, 0) * coinEventMultiplier()
	return math.max(math.floor(price), 0)
end

local function getFavorites(profile: any): { [string]: boolean }
	local extra = profile.extra and profile.extra.Inventory
	if type(extra) == "table" and type(extra.favorites) == "table" then
		return extra.favorites
	end
	return {}
end

type Usage = {
	progress: any,
	dragonWorld: boolean, -- 22.12.2026
	team: { [string]: boolean },
	companions: { [string]: boolean },
	park: { [string]: boolean },
	favorites: { [string]: boolean },
	tradeService: any,
}

local function getUsage(player: Player, profile: any): Usage
	local team: { [string]: boolean } = {}
	for _, uid in profile.team or {} do
		team[uid] = true
	end
	local companions: { [string]: boolean } = {}
	for _, uid in profile.companions or {} do
		companions[uid] = true
	end
	local park: { [string]: boolean } = {}
	local placements = profile.park and profile.park.placements
	if type(placements) == "table" then
		for _, placement in placements do
			if type(placement) == "table" and type(placement.uid) == "string" then
				park[placement.uid] = true
			end
		end
	end
	return {
		team = team,
		companions = companions,
		park = park,
		favorites = getFavorites(profile),
		progress = profile.ageProgress,
		dragonWorld = Dragons.isActive(player),
		tradeService = getService("TradeService"),
	}
end

--- Dino in einem offenen Handelsfenster angeboten? (TradeService, Agent 17; Standard false)
local function isOfferedInTrade(player: Player, usage: Usage, uid: string): boolean
	local service = usage.tradeService
	if service and type(service.isDinoInTrade) == "function" then
		local ok, result = pcall(service.isDinoInTrade, player, uid)
		return ok and result == true
	end
	return false
end

--- Grund, warum ein Dino nicht verkauft werden darf, oder nil.
local function getBlockReason(player: Player, dino: any, usage: Usage): string?
	local uid = dino.uid
	if dino.tradeId ~= nil or isOfferedInTrade(player, usage, uid) then
		return "inTrade"
	end
	if require(game:GetService("ReplicatedStorage").Shared.Config.Eggs).vaultAge(dino, usage.progress) then
		return "vaultLocked"
	end
	if dino.locked == true then
		return "locked"
	end
	if usage.favorites[uid] == true then
		return "favorite"
	end
	if usage.team[uid] then
		return "inTeam"
	end
	if usage.companions[uid] then
		return "companion"
	end
	if usage.park[uid] then
		return "inPark"
	end
	-- 22.12.2026 (Wunsch des Nutzers): das Inventar zeigt nur Dinos ODER Drachen. Was man gerade nicht sieht, kann man
	-- weder verkaufen noch verfüttern (gilt für Einzel-, Mehrfach- und Filter-Verkauf).
	if Dragons.isDragon(dino.dinoId) ~= usage.dragonWorld then
		return "otherWorld"
	end
	return nil
end

--- Liest eine uid-Liste vom Client: Liste aus Texten, ohne Doppelte, höchstens maxSellPerRequest.
local function readUidList(value: any): ({ string }?, string?)
	if type(value) ~= "table" then
		return nil, "failed"
	end
	local count = #value
	if count == 0 then
		return nil, "nothingToSell"
	end
	if count > Draw.inventory.maxSellPerRequest then
		return nil, "tooMany"
	end
	local result: { string } = {}
	local seen: { [string]: boolean } = {}
	for index = 1, count do
		local uid = value[index]
		if type(uid) ~= "string" or #uid == 0 or #uid > MAX_UID_LENGTH then
			return nil, "failed"
		end
		if not seen[uid] then
			seen[uid] = true
			table.insert(result, uid)
		end
	end
	return result, nil
end

local function readStringSet(value: any, valid: (string) -> boolean): { [string]: boolean }?
	if type(value) ~= "table" then
		return nil
	end
	local set: { [string]: boolean } = {}
	for index = 1, math.min(#value, 16) do
		local id = value[index]
		if type(id) == "string" and valid(id) then
			set[id] = true
		end
	end
	return set
end

type Filter = {
	rarities: { [string]: boolean },
	variants: { [string]: boolean },
	includeHybrids: boolean,
	keepLeveled: boolean,
}

--- Liest einen Verkaufs-Filter vom Client. Ohne gültige Seltenheit: nil.
local function readFilter(value: any): Filter?
	if type(value) ~= "table" then
		return nil
	end
	local rarities = readStringSet(value.rarities, function(id: string): boolean
		return Rarities.get(id) ~= nil
	end)
	if rarities == nil or next(rarities) == nil then
		return nil
	end
	local variants = readStringSet(value.variants, function(id: string): boolean
		return Variants.get(id) ~= nil
	end)
	if variants == nil or next(variants) == nil then
		variants = { None = true } -- Standard: Varianten nie per Filter verkaufen
	end
	local keepLeveled = Draw.inventory.sellFilterKeepLeveled
	if type(value.keepLeveled) == "boolean" then
		keepLeveled = value.keepLeveled
	end
	return {
		rarities = rarities,
		variants = variants :: { [string]: boolean },
		includeHybrids = value.includeHybrids == true,
		keepLeveled = keepLeveled,
	}
end

--- uids, die zum Filter passen UND verkaufbar sind (sortiert, höchstens maxSellPerRequest).
local function collectFiltered(player: Player, profile: any, filter: Filter): { string }
	local usage = getUsage(player, profile)
	local result: { string } = {}
	for uid, dino in profile.dinos do
		local matches = filter.rarities[getRarityId(dino.dinoId)] == true
			and filter.variants[dino.variant or "None"] == true
			and (filter.includeHybrids or not isHybridDino(dino))
			and (not filter.keepLeveled or ((dino.level or 1) <= 1 and dino.fossilized ~= true))
		if matches and getBlockReason(player, dino, usage) == nil then
			table.insert(result, uid)
		end
	end
	table.sort(result)
	while #result > Draw.inventory.maxSellPerRequest do
		table.remove(result)
	end
	return result
end

---------------------------------------------------------------------------
-- Verkaufen (Kern)
---------------------------------------------------------------------------

--[[
	Verkauft die Dinos `uids` (schon gelesen, ohne Doppelte). Wartet NIE.
	Rückgabe: (true, nil, { count, earned }) oder (false, Grund, { uid, name }?).
]]
local function sellUids(player: Player, uids: { string }): (boolean, string?, { [string]: any }?)
	if #uids == 0 then
		return false, "nothingToSell", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	if PlayerData.isTradeBusy(player) then
		return false, "trading", nil
	end
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return false, "notLoaded", nil
	end

	-- 1. Alles prüfen
	local usage = getUsage(player, profile)
	local prices: { number } = {}
	for index, uid in uids do
		local dino = profile.dinos[uid]
		if dino == nil then
			return false, "notOwned", nil
		end
		local reason = getBlockReason(player, dino, usage)
		if reason then
			return false, reason, { uid = uid, name = getDinoName(dino.dinoId) }
		end
		prices[index] = InventoryService.getSellPrice(dino, player)
	end

	-- 2. Ändern: je Paket ein Data.exchange, alle direkt hintereinander (zusammen unteilbar)
	local sold = 0
	local earned = 0
	for first = 1, #uids, EXCHANGE_CHUNK do
		local last = math.min(first + EXCHANGE_CHUNK - 1, #uids)
		local chunk: { string } = {}
		local chunkEarn = 0
		for index = first, last do
			table.insert(chunk, uids[index])
			chunkEarn += prices[index]
		end
		-- Münzen-Wirtschaft 08.12.2026: Erlös in Münzen (earnCoins), im selben Schritt wie das Entfernen
		local ok, err = PlayerData.exchange(player, { remove = chunk, earnCoins = chunkEarn, reason = "sell" })
		if not ok then
			-- Kann nach der Prüfung praktisch nicht passieren. Bisher Verkauftes bleibt verkauft
			-- (Münzen wurden im selben Schritt gutgeschrieben, nichts geht verloren).
			warn(`[InventoryService] Verkauf für {player.Name} abgelehnt: {err}`)
			if sold == 0 then
				return false, if err == "notLoaded" then err else "failed", nil
			end
			break
		end
		sold += #chunk
		earned += chunkEarn
	end
	return true, nil, { count = sold, earned = earned }
end

---------------------------------------------------------------------------
-- Inventar-Schnappschuss
---------------------------------------------------------------------------

--- Inventar für die Anzeige (Liste aller Dinos samt Verkaufs-Infos). nil ohne Profil.
--- Welle E 08.12.2026: gekaufte "Mehr Platz"-Stufen (profile.extra.Shop.slotUpgrades), 0 ohne Eintrag.
local function boughtSlotSteps(profile: any): number
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	local value = if type(shop) == "table" then tonumber(shop.slotUpgrades) else nil
	if value == nil or value ~= value then
		return 0
	end
	return math.max(math.floor(value), 0)
end

--- Welle E 08.12.2026: Stand von "Mehr Platz" für den Inventar-Schnappschuss (Feld slotUpgrade).
--- 21.12.2026: in der Drachenwelt kostet es Crystals (Preis × Dragons.fossilFactor).
local function slotUpgradeOf(profile: any, bought: number): (number?, number)
	local Dragons = (require :: any)(ReplicatedStorage.Shared.Config.Dragons)
	local price, slots = Draw.getSlotUpgrade(bought)
	if price ~= nil and Dragons.inWallet(profile) then
		price *= Dragons.fossilFactor
	end
	return price, slots
end

local function buildSlotUpgrade(profile: any): { [string]: any }
	local cfg = Draw.inventory.slotUpgrade
	local enabled = type(cfg) == "table" and cfg.enabled == true
	local bought = boughtSlotSteps(profile)
	local price, slots = slotUpgradeOf(profile, bought)
	local maxSteps = if type(cfg) == "table" and type(cfg.prices) == "table" then #cfg.prices else 0
	local messages = Draw.inventoryMessages
	local currencyName = Economy.currency.displayName
	local currency = tonumber(profile.currency) or 0
	local buttonText = if price ~= nil
		then fill(messages.slotsButton, { slots = slots, price = Luck.formatInteger(price), currency = currencyName })
		else fill(messages.slotsMaxButton, nil)
	return {
		enabled = enabled,
		bought = bought,
		maxSteps = maxSteps,
		nextPrice = price, -- nil = alles gekauft oder aus
		nextSlots = if price ~= nil then slots else 0,
		boughtSlots = Draw.getBoughtSlots(bought),
		currency = Economy.currency.id,
		currencyName = currencyName,
		canAfford = price ~= nil and currency >= price,
		maxed = enabled and price == nil,
		title = messages.slotsTitle,
		buttonText = buttonText,
	}
end

function InventoryService.getInventory(player: Player): { [string]: any }?
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil
	end
	local usage = getUsage(player, profile)
	local list = {}
	local parkList = {} -- 21.12.2026: Ausstellungsstücke (nach einem Rebirth nur noch im Park), fürs Park-Terminal
	for uid, dino in profile.dinos do
		local exhibit = usage.park[uid] == true and (dino :: any).saved == true
		local rarityId = getRarityId(dino.dinoId)
		local rarityDef = Rarities.get(rarityId)
		local reason = getBlockReason(player, dino, usage)
		table.insert(if exhibit then parkList else list, {
			uid = uid,
			exhibit = if exhibit then true else nil, -- für immer im Park
			dinoId = dino.dinoId,
			name = getDinoName(dino.dinoId),
			rarity = rarityId,
			rarityOrder = if rarityDef then rarityDef.order else 1,
			variant = dino.variant,
			level = dino.level,
			xp = dino.xp,
			isHybrid = dino.isHybrid == true,
			fossilized = dino.fossilized == true,
			obtainedAt = dino.obtainedAt,
			egg = dino.egg, -- 13.12.2026: Herkunfts-Ei (Stärke-Anzeige)
			vault = if exhibit then nil else require(game:GetService("ReplicatedStorage").Shared.Config.Eggs).vaultAge(dino, profile.ageProgress),
			locked = dino.locked == true,
			favorite = usage.favorites[uid] == true,
			inTrade = reason == "inTrade",
			inTeam = usage.team[uid] == true,
			companion = usage.companions[uid] == true,
			inPark = usage.park[uid] == true,
			sellPrice = InventoryService.getSellPrice(dino, player),
			sellable = reason == nil,
			blockReason = reason,
		})
	end
	-- seltene zuerst, dann höheres Level, dann neuere
	table.sort(list, function(a: any, b: any): boolean
		if a.rarityOrder ~= b.rarityOrder then
			return a.rarityOrder > b.rarityOrder
		end
		if a.level ~= b.level then
			return a.level > b.level
		end
		if a.obtainedAt ~= b.obtainedAt then
			return a.obtainedAt > b.obtainedAt
		end
		return a.uid < b.uid
	end)
	local free = PlayerData.getFreeSlots(player)
	return {
		dinos = list,
		parkDinos = parkList,
		slots = profile.inventorySlots,
		used = #list,
		free = free,
		full = free <= 0,
		currency = profile.currency,
		currencyName = Economy.currency.displayName,
		-- Münzen-Wirtschaft 08.12.2026: Hauptwährung; sellPrice der Dinos ist in Münzen (sellCurrency)
		coins = tonumber(profile.coins) or 0,
		coinsName = Economy.coins.displayName,
		sellCurrency = Economy.coins.id,
		maxSellPerRequest = Draw.inventory.maxSellPerRequest,
		slotUpgrade = buildSlotUpgrade(profile), -- Welle E 08.12.2026: "Mehr Platz" für Fossilien
	}
end

--- (true) oder (false, Grund), ob ein Dino gerade verkauft werden darf.
function InventoryService.canSell(player: Player, uid: string): (boolean, string?)
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	if type(uid) ~= "string" then
		return false, "notOwned"
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		return false, "notOwned"
	end
	if PlayerData.isTradeBusy(player) then
		return false, "trading"
	end
	local reason = getBlockReason(player, dino, getUsage(player, profile))
	return reason == nil, reason
end

function InventoryService.isFavorite(player: Player, uid: string): boolean
	local profile = PlayerData.getProfile(player)
	return profile ~= nil and getFavorites(profile)[uid] == true
end

--- Schickt den Schnappschuss gesammelt (Auto Open ändert das Inventar sehr oft).
local function scheduleUpdate(player: Player)
	if pendingUpdate[player] or remotes.Update == nil then
		return
	end
	pendingUpdate[player] = true
	task.delay(Draw.inventory.updateDebounceSeconds, function()
		pendingUpdate[player] = nil
		if player.Parent ~= Players then
			return
		end
		local ok, snapshot = pcall(InventoryService.getInventory, player)
		if not ok then
			warn(`[InventoryService] Inventar für {player.Name}: {snapshot}`)
		elseif snapshot then
			remotes.Update:FireClient(player, snapshot)
		end
	end)
end

---------------------------------------------------------------------------
-- Favoriten (profile.extra.Inventory.favorites, über Data.update)
---------------------------------------------------------------------------

local function setFavorite(player: Player, uid: string, favorite: boolean): (boolean, string?)
	local ok, result, code = PlayerData.update(player, function(profile: any)
		if profile.dinos[uid] == nil then
			return false, "notOwned"
		end
		if type(profile.extra) ~= "table" then
			return false, "failed"
		end
		local section = profile.extra.Inventory
		if type(section) ~= "table" then
			section = {}
			profile.extra.Inventory = section
		end
		if type(section.favorites) ~= "table" then
			section.favorites = {}
		end
		section.favorites[uid] = if favorite then true else nil
		return true, nil
	end)
	if not ok then
		return false, result
	end
	if not result then
		return false, code
	end
	return true, nil
end

--- Entfernt Favoriten von Dinos, die es nicht mehr gibt (Handel, Fusion). Beim Laden.
local function pruneFavorites(player: Player)
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return
	end
	local favorites = getFavorites(profile)
	local stale = false
	for uid in favorites do
		if profile.dinos[uid] == nil then
			stale = true
			break
		end
	end
	if not stale then
		return
	end
	PlayerData.update(player, function(p: any)
		local section = p.extra and p.extra.Inventory
		if type(section) ~= "table" or type(section.favorites) ~= "table" then
			return true
		end
		local remove = {}
		for uid in section.favorites do
			if p.dinos[uid] == nil then
				table.insert(remove, uid)
			end
		end
		for _, uid in remove do
			section.favorites[uid] = nil
		end
		return true
	end)
end

---------------------------------------------------------------------------
-- Remote-Handler
---------------------------------------------------------------------------

local function allow(player: Player, key: string): boolean
	if Net.rateLimit(player, "Inventory." .. key, Draw.inventory.requestsPerSecond) then
		return true
	end
	notify(player, "tooFast")
	return false
end

local function reportSale(player: Player, ok: boolean, code: string?, values: { [string]: any }?)
	if ok and values then
		-- Erlös 0 (Gewöhnlich bis Selten): eigener Text statt "verkauft für 0".
		local key = if (values.earned or 0) > 0 then "sold" else "soldFree"
		notify(player, key, {
			count = values.count,
			earned = Luck.formatInteger(values.earned),
			earnedAmount = values.earned,
			currencyTotal = PlayerData.getCurrency(player),
			coinsTotal = PlayerData.getCoins(player), -- Münzen-Wirtschaft 08.12.2026: Erlös in Münzen
		})
	else
		notify(player, code or "failed", values)
	end
end

local function handleSell(player: Player, uidList: any)
	if not allow(player, "Sell") then
		return
	end
	local uids, err = readUidList(uidList)
	if uids == nil then
		notify(player, err or "failed")
		return
	end
	local callOk, ok, code, values = pcall(sellUids, player, uids)
	if not callOk then
		warn(`[InventoryService] Verkauf fehlgeschlagen: {ok}`)
		notify(player, "failed")
		return
	end
	reportSale(player, ok, code, values)
end

local function handleSellFiltered(player: Player, filterValue: any)
	if not allow(player, "SellFiltered") then
		return
	end
	local filter = readFilter(filterValue)
	local profile = PlayerData.getProfile(player)
	if filter == nil or profile == nil then
		notify(player, if profile == nil then "notLoaded" else "nothingToSell")
		return
	end
	local callOk, ok, code, values = pcall(function()
		return sellUids(player, collectFiltered(player, profile, filter))
	end)
	if not callOk then
		warn(`[InventoryService] Filter-Verkauf fehlgeschlagen: {ok}`)
		notify(player, "failed")
		return
	end
	reportSale(player, ok, code, values)
end

--- Vorschau für den Bestätigungsdialog: wie viele Dinos, wie viel Währung, wie viele gesperrt.
local function handlePreviewSell(player: Player, mode: any, argument: any): any
	if not Net.rateLimit(player, "Inventory.PreviewSell", Draw.inventory.requestsPerSecond) then
		return nil
	end
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil
	end
	local uids: { string }
	local blocked = 0
	if mode == "filter" then
		local filter = readFilter(argument)
		if filter == nil then
			return { count = 0, total = 0, totalText = "0", blocked = 0 }
		end
		uids = collectFiltered(player, profile, filter)
	elseif mode == "uids" then
		local list = readUidList(argument)
		if list == nil then
			return { count = 0, total = 0, totalText = "0", blocked = 0 }
		end
		local usage = getUsage(player, profile)
		uids = {}
		for _, uid in list do
			local dino = profile.dinos[uid]
			if dino == nil or getBlockReason(player, dino, usage) ~= nil then
				blocked += 1
			else
				table.insert(uids, uid)
			end
		end
	else
		return nil
	end
	local total = 0
	for _, uid in uids do
		total += InventoryService.getSellPrice(profile.dinos[uid], player)
	end
	return {
		count = #uids,
		total = total,
		totalText = Luck.formatInteger(total),
		blocked = blocked,
		currencyName = (require :: any)(ReplicatedStorage.Shared.Config.Dragons).coinName(player, Economy.coins.displayName), -- Erlös in Münzen (Drachenwelt: Dragon Scales)
		currencyId = Economy.coins.id,
	}
end

---------------------------------------------------------------------------
-- Verfüttern (12.12.2026): Dinos `uids` verschwinden, der Dino `targetUid` bekommt XP (Config.Leveling.feed)
---------------------------------------------------------------------------

--- XP, die die Dinos `uids` beim Verfüttern bringen (ohne Prüfung).
local function feedXpOf(profile: any, uids: { string }): number
	local total = 0
	for _, uid in uids do
		local dino = profile.dinos[uid]
		if dino ~= nil then
			total += Config.Leveling.feedXp(getRarityId(dino.dinoId), dino.variant, isHybridDino(dino), dino.level, dino.xp)
		end
	end
	return math.min(total, Config.Leveling.feed.maxXpPerFeed)
end

--[[
	Prüft alles, entfernt die Futter-Dinos (Data.exchange, je Paket) und gibt dem Ziel die XP
	(LevelingService.addXp mit Deckel maxXpPerFeed). Wartet nie.
	Rückgabe: (true, nil, { count, xp, level, name }) oder (false, Code, Werte?).
]]
local function feedUids(player: Player, targetUid: string, uids: { string }): (boolean, string?, { [string]: any }?)
	if #uids == 0 then
		return false, "feedNothing", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	if PlayerData.isTradeBusy(player) then
		return false, "feedTrading", nil
	end
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return false, "notLoaded", nil
	end
	local target = profile.dinos[targetUid]
	if target == nil then
		return false, "feedTargetMissing", nil
	end
	local targetName = getDinoName(target.dinoId)
	local usage = getUsage(player, profile)
	if Dragons.isDragon(target.dinoId) ~= usage.dragonWorld then
		return false, "otherWorld", nil
	end
	if target.tradeId ~= nil or isOfferedInTrade(player, usage, targetUid) then
		return false, "feedTargetBusy", { name = targetName }
	end
	if (target.level or 1) >= Config.Leveling.maxLevel then
		return false, "feedTargetMax", { name = targetName }
	end
	for _, uid in uids do
		if uid == targetUid then
			return false, "feedSelf", nil
		end
		local dino = profile.dinos[uid]
		if dino == nil then
			return false, "notOwned", nil
		end
		if getBlockReason(player, dino, usage) ~= nil then
			return false, "feedBlocked", { name = getDinoName(dino.dinoId) }
		end
	end
	local leveling = getService("LevelingService")
	if leveling == nil or type(leveling.addXp) ~= "function" then
		return false, "failed", nil
	end
	-- Futter entfernen (je Paket ein Data.exchange). XP zählen nur für Pakete, die wirklich weg sind
	-- (XP des Pakets vor dem Entfernen gerechnet, danach steht der Dino nicht mehr im Profil).
	local eaten = 0
	local xp = 0
	for first = 1, #uids, EXCHANGE_CHUNK do
		local chunk: { string } = {}
		for index = first, math.min(first + EXCHANGE_CHUNK - 1, #uids) do
			table.insert(chunk, uids[index])
		end
		local chunkXp = feedXpOf(profile, chunk)
		local ok, err = PlayerData.exchange(player, { remove = chunk, reason = "feed" })
		if not ok then
			warn(`[InventoryService] Verfüttern für {player.Name} abgelehnt: {err}`)
			if eaten == 0 then
				return false, if err == "notLoaded" then err else "failed", nil
			end
			break
		end
		eaten += #chunk
		xp += chunkXp
	end
	xp = math.min(xp, Config.Leveling.feed.maxXpPerFeed)

	local level, _, code = leveling.addXp(player, targetUid, math.max(xp, 1), Config.Leveling.feed.maxXpPerFeed)
	if code ~= nil and code ~= "maxLevel" then
		warn(`[InventoryService] Verfüttern: XP für {player.Name} nicht gutgeschrieben ({code})`)
	end
	return true, nil, { count = eaten, xp = xp, level = level, name = targetName }
end

--- Remote Inventory.Feed(targetUid, uids) -> { ok, code, message, count?, xp?, level? }. Dazu ein Notice.
local function handleFeed(player: Player, targetUid: any, uidList: any): any
	local function answer(ok: boolean, code: string, values: { [string]: any }?): any
		notify(player, code, values)
		local template = Draw.inventoryMessages[code] or Draw.inventoryMessages.failed
		local merged = values or {}
		return {
			ok = ok,
			code = code,
			message = fill(template, merged),
			count = merged.count,
			xp = merged.xp,
			level = merged.level,
		}
	end
	if not Net.rateLimit(player, "Inventory.Feed", Draw.inventory.requestsPerSecond) then
		return answer(false, "tooFast", nil)
	end
	if type(targetUid) ~= "string" or #targetUid == 0 or #targetUid > MAX_UID_LENGTH then
		return answer(false, "feedTargetMissing", nil)
	end
	local uids, err = readUidList(uidList)
	if uids == nil then
		return answer(false, if err == "nothingToSell" then "feedNothing" else (err or "failed"), nil)
	end
	local callOk, ok, code, values = pcall(feedUids, player, targetUid, uids)
	if not callOk then
		warn(`[InventoryService] Verfüttern fehlgeschlagen: {ok}`)
		return answer(false, "failed", nil)
	end
	if ok then
		local shown = table.clone(values or {})
		shown.xp = Luck.formatInteger(shown.xp or 0)
		local result = answer(true, "fed", shown)
		result.xp = values and values.xp
		return result
	end
	return answer(false, code or "failed", values)
end

local function handleSetLocked(player: Player, uid: any, locked: any)
	if not allow(player, "SetLocked") then
		return
	end
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH or type(locked) ~= "boolean" then
		return
	end
	local ok, err = PlayerData.setDinoLocked(player, uid, locked)
	if not ok then
		notify(player, err or "failed")
	end
end

local function handleSetFavorite(player: Player, uid: any, favorite: any)
	if not allow(player, "SetFavorite") then
		return
	end
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH or type(favorite) ~= "boolean" then
		return
	end
	local ok, err = setFavorite(player, uid, favorite)
	if not ok then
		notify(player, err or "failed")
	end
end

--[[
	Welle E 08.12.2026: "Mehr Platz" kaufen (nächste Stufe, Fossilien). Der Client nennt nichts: Stufe, Preis und
	Plätze bestimmt der Server (Draw.getSlotUpgrade). Unteilbar in Data.buyInventorySlots (Preis ab, Plätze dazu,
	Stufe zählen); expectedStep schützt gegen doppelte Klicks. Antwort: { ok, code, message, slots?, slotUpgrade }.
	Codes: "ok" (slotsBought), "slotsMax", "slotsDisabled", "slotsNoFunds", "slotsLimit", "tooFast", "notLoaded",
	"failed". Dazu ein Inventory.Notice mit demselben Text.
	STUDIO-TEST: zweimal schnell klicken -> genau eine Stufe gekauft (zweiter Klick "tooFast" oder "stale" -> failed).
]]
local function handleBuySlots(player: Player): any
	if not Net.rateLimit(player, "Inventory.BuySlots", 1) then
		notify(player, "tooFast")
		return { ok = false, code = "tooFast", message = Draw.inventoryMessages.tooFast }
	end
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		notify(player, "notLoaded")
		return { ok = false, code = "notLoaded", message = Draw.inventoryMessages.notLoaded }
	end
	local cfg = Draw.inventory.slotUpgrade
	local currencyName = Economy.currency.displayName
	local function answer(ok: boolean, code: string, values: { [string]: any }?): any
		local merged: { [string]: any } = { currency = currencyName }
		if values then
			for key, value in values do
				merged[key] = value
			end
		end
		notify(player, code, merged)
		local template = Draw.inventoryMessages[code] or Draw.inventoryMessages.failed
		local current = PlayerData.getProfile(player)
		return {
			ok = ok,
			code = code,
			message = if type(template) == "string" then fill(template, merged) else nil,
			slots = if current then current.inventorySlots else nil,
			slotUpgrade = if current then buildSlotUpgrade(current) else nil,
		}
	end
	if type(cfg) ~= "table" or cfg.enabled ~= true then
		return answer(false, "slotsDisabled", nil)
	end
	local bought = boughtSlotSteps(profile)
	local price, slots = slotUpgradeOf(profile, bought)
	if price == nil then
		return answer(false, "slotsMax", nil)
	end
	local ok, err, _, total = PlayerData.buyInventorySlots(player, { expectedStep = bought, price = price, slots = slots })
	if not ok then
		if err == "insufficientFunds" then
			return answer(false, "slotsNoFunds", { price = Luck.formatInteger(price) })
		elseif err == "limitReached" then
			return answer(false, "slotsLimit", nil)
		elseif err == "notLoaded" then
			return answer(false, "notLoaded", nil)
		end
		return answer(false, "failed", nil)
	end
	return answer(true, "slotsBought", { slots = slots, total = total })
end

local function handleGetInventory(player: Player): any
	if not Net.rateLimit(player, "Inventory.GetInventory", 2) then
		return nil
	end
	return InventoryService.getInventory(player)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

local UPDATE_ON: { [string]: boolean } = {
	dinos = true,
	team = true,
	companions = true,
	park = true,
	inventory = true,
	currency = true,
	trade = true,
	update = true,
	ages = true, -- 15.12.2026: Tresor-Schlösser nach einem Boss-Sieg neu
}

function InventoryService:Init()
	remotes.Sell = Net.event(SYSTEM, "Sell")
	remotes.SellFiltered = Net.event(SYSTEM, "SellFiltered")
	remotes.SetLocked = Net.event(SYSTEM, "SetLocked")
	remotes.SetFavorite = Net.event(SYSTEM, "SetFavorite")
	remotes.Update = Net.event(SYSTEM, "Update")
	remotes.Notice = Net.event(SYSTEM, "Notice")
	remotes.PreviewSell = Net.func(SYSTEM, "PreviewSell")
	remotes.GetInventory = Net.func(SYSTEM, "GetInventory")
	remotes.Coins = Net.event(SYSTEM, "Coins") -- Münzen-Wirtschaft 08.12.2026: Server -> Client
	remotes.BuySlots = Net.func(SYSTEM, "BuySlots") -- Welle E 08.12.2026: "Mehr Platz" für Fossilien
	remotes.Feed = Net.func(SYSTEM, "Feed") -- 12.12.2026: Dinos verfüttern (XP für einen anderen Dino)
end

--- Münzen-Wirtschaft 08.12.2026: neuer Münzstand an den Client (leichtes Event statt ganzem Inventar, weil die Pets
--- oft Münzen bringen). Der Client übernimmt nur den Wert, er schickt nie Münzen.
--- STUDIO-TEST: Takt prüfen (Pets alle 5 s + Verkauf + Kampf), HUD-Pille folgt ohne Ruckeln.
local function sendCoins(player: Player, balance: number, delta: number?, reason: string?)
	if remotes.Coins == nil or player.Parent ~= Players then
		return
	end
	remotes.Coins:FireClient(player, {
		coins = balance,
		delta = delta or 0,
		reason = reason or "sync",
		coinsName = Economy.coins.displayName,
	})
end

function InventoryService:Start()
	remotes.Sell.OnServerEvent:Connect(handleSell)
	remotes.SellFiltered.OnServerEvent:Connect(handleSellFiltered)
	remotes.SetLocked.OnServerEvent:Connect(handleSetLocked)
	remotes.SetFavorite.OnServerEvent:Connect(handleSetFavorite)
	remotes.PreviewSell.OnServerInvoke = handlePreviewSell
	remotes.Feed.OnServerInvoke = function(player: Player, targetUid: any, uidList: any): any
		local ok, result = pcall(handleFeed, player, targetUid, uidList)
		if not ok then
			warn(`[InventoryService] Feed für {player.Name}: {result}`)
			return { ok = false, code = "failed", message = Draw.inventoryMessages.failed }
		end
		return result
	end
	remotes.GetInventory.OnServerInvoke = handleGetInventory
	remotes.BuySlots.OnServerInvoke = function(player: Player): any
		local ok, result = pcall(handleBuySlots, player)
		if not ok then
			warn(`[InventoryService] BuySlots für {player.Name}: {result}`)
			return { ok = false, code = "failed", message = Draw.inventoryMessages.failed }
		end
		return result
	end

	PlayerData.ProfileLoaded:Connect(function(player: Player)
		pruneFavorites(player)
		scheduleUpdate(player)
		sendCoins(player, PlayerData.getCoins(player), 0, "load")
	end)
	-- Münzen-Wirtschaft 08.12.2026: jede Münz-Änderung (Verkauf, Kampf, Pets, Rebirth) sofort an den Client
	if PlayerData.CoinsChanged ~= nil then
		PlayerData.CoinsChanged:Connect(function(player: Player, balance: number, delta: number, reason: string)
			sendCoins(player, balance, delta, reason)
		end)
	end
	PlayerData.ProfileChanged:Connect(function(player: Player, what: string)
		if UPDATE_ON[what] then
			scheduleUpdate(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		pendingUpdate[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if PlayerData.isLoaded(player) then
			scheduleUpdate(player)
		end
	end
end

return InventoryService
