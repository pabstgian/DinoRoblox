--!strict
--[[
	MonetizationService/ShopPacks.luau – Shop-Neubau 18.12.2026 (Auftrag des Nutzers).

	Liefert die Pakete aus Config/ShopPacks.luau (grant.kind "pack"), führt den Trank-Vorrat (gekaufte Tränke wirken
	erst beim Benutzen im Inventar), die Dauer-Vorteile (perks) und die Zeitfenster (Zeitalter-/Rebirth-Paket).
	Aufgerufen NUR von MonetizationService (ProcessReceipt / Studio-Test / Remote UseBagPotion). Nichts hier wartet,
	ausser den Ei-Lieferungen, die in eigenen Threads laufen (task.spawn).

	Spielstand (profile.extra.Shop):
	  potionBag  { ["LuckPotion@900"] = Anzahl }       Trank-Vorrat (Id@Sekunden)
	  perks      { [Schlüssel] = true }                 für immer (TripleOpen, DoubleFossils, MeteorLoot2x …)
	  frames     { [Rahmen] = true }                    Kartenrahmen im Besitz
	  frameChoice { id = Rahmen | "None" }            gewählter Rahmen (Spieler-Attribut "CardFrame")
	  packEggs   { Hybrid/Coin/Special/Secret/Secret:<EiId>/Limited = Anzahl }  noch zu öffnen (Inventar voll o. ä.)
	  offerTimes { rebirthCount, rebirthAt, age, ageAt }  Zeitfenster der Pakete
	  bought     { [Produkt] = true }                   Einmal-Angebote (wie bisher)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Packs = require(Config:WaitForChild("ShopPacks")) :: any
local Eggs = require(Config:WaitForChild("Eggs")) :: any
local Luck = require(Config:WaitForChild("Luck")) :: any
local IncomePotions = require(Config:WaitForChild("IncomePotions")) :: any
local Dragons = require(Config:WaitForChild("Dragons")) :: any
local DragonEggs = require(Config:WaitForChild("DragonEggs")) :: any
local Christmas = require(Config:WaitForChild("Christmas")) :: any
local ChristmasRides = require(Config:WaitForChild("ChristmasRides")) :: any

local ShopPacks = {}

local deps: { [string]: any } = {}
local redeeming: { [Player]: boolean } = {}

local EGG_RETRY_SECONDS = 30
local EGG_MAX_TRIES = 20
local TRACK_SECONDS = 5

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function shopOf(profile: any): { [string]: any }?
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	return if type(shop) == "table" then shop else nil
end

local function readMap(player: Player, field: string): { [string]: any }
	local shop = shopOf(deps.Data.getProfile(player))
	local map = if shop then shop[field] else nil
	return if type(map) == "table" then map else {}
end

--- Ändert extra.Shop[field] (Tabelle) über Data.update. fn bekommt die Tabelle. Wartet nie.
local function updateMap(player: Player, field: string, fn: (map: { [string]: any }) -> any): (boolean, any)
	local ok, result = deps.Data.update(player, function(profile: any): any
		if type(profile.extra) ~= "table" then
			return nil
		end
		local shop = profile.extra.Shop
		if type(shop) ~= "table" then
			shop = {}
			profile.extra.Shop = shop
		end
		local map = shop[field]
		if type(map) ~= "table" then
			map = {}
			shop[field] = map
		end
		return fn(map)
	end)
	return ok == true, result
end

local function service(name: string): any?
	return deps.getService(name)
end

---------------------------------------------------------------------------
-- 21.12.2026 Shop der Drachenwelt (Wunsch des Nutzers): dort zeigt und gibt der Shop Dragon Scales, Dragon Crystals und
-- Drachen-Eier. Welche Welt gilt, steht beim Öffnen des Kauf-Fensters fest und wird im Spielstand gemerkt: der Spieler
-- bekommt, was er gesehen hat, auch wenn der Beleg erst nach dem Verlassen der Insel oder beim nächsten Beitritt kommt.
---------------------------------------------------------------------------
local promptWorld: { [Player]: { [string]: boolean } } = {}
--- Endung in den Warteschlangen (packEggs, eggCredits) für Eier der Drachenwelt.
ShopPacks.dragonSuffix = "@Dragon"

--- Kauf-Fenster geht auf: Welt merken. Wartet nie.
function ShopPacks.noteWorld(player: Player, key: string)
	local dragon = Dragons.isActive(player)
	promptWorld[player] = promptWorld[player] or {}
	promptWorld[player][key] = dragon
	-- 21.12.2026: ebenso das Secret-Ei, dessen Kauf-Knopf gedrückt wurde (Reiter "Eggs" zeigt alle 5 Eier untereinander)
	if string.find(key, "^SecretEgg%d+$") then
		local egg = ShopPacks.getSecretChoice(player)
		updateMap(player, "secretBuy", function(map)
			map[key] = egg
			return nil
		end)
	end
	if dragon or readMap(player, "dragonBuy")[key] ~= nil then
		updateMap(player, "dragonBuy", function(map)
			map[key] = if dragon then os.time() else nil
			return nil
		end)
	end
end

--- Gilt dieser Kauf für die Drachenwelt?
function ShopPacks.worldOf(player: Player, key: string): boolean
	local noted = promptWorld[player] and promptWorld[player][key]
	if noted ~= nil then
		return noted
	end
	return readMap(player, "dragonBuy")[key] ~= nil or Dragons.isActive(player)
end

--- Secret-Ei dieses Kaufs (beim Öffnen des Kauf-Fensters gemerkt), sonst das zuletzt gewählte.
local function secretEggOf(player: Player, key: string): string?
	return readMap(player, "secretBuy")[key] or ShopPacks.getSecretChoice(player)
end

--- Kauf ist gutgeschrieben: Merker weg.
function ShopPacks.clearWorld(player: Player, key: string)
	if readMap(player, "secretBuy")[key] ~= nil then
		updateMap(player, "secretBuy", function(map)
			map[key] = nil
			return nil
		end)
	end
	if promptWorld[player] then
		promptWorld[player][key] = nil
	end
	if readMap(player, "dragonBuy")[key] ~= nil then
		updateMap(player, "dragonBuy", function(map)
			map[key] = nil
			return nil
		end)
	end
end

--- Inhalt eines Pakets in der Drachenwelt: Mengen mit dem Faktor der Drachenwelt.
local function amountOf(c: any, dragon: boolean): number
	local n = math.floor(tonumber(c.amount) or 0)
	return if dragon then n * Dragons.moneyFactor(if c.kind == "coins" then "Coins" else "Fossils") else n
end

--- Anbieter-Funktion (Config ShopPacks.providers) oder nil.
local function provider(kind: string): ((...any) -> ...any)?
	local def = Packs.providers[kind]
	if def == nil then
		return nil
	end
	for _, name in def.services do
		local s = service(name)
		if type(s) == "table" and type(s[def.fn]) == "function" then
			return s[def.fn]
		end
	end
	return nil
end

local function limitedReady(): boolean
	if provider("limitedDino") == nil then
		return false
	end
	local okList, Limited = pcall(require, Config:WaitForChild("Limited"))
	if not okList or type(Limited) ~= "table" or type(Limited.shopDinos) ~= "function" then
		return false
	end
	return #Limited.shopDinos() > 0
end

--- Secret-Eier lieferbar? Anbieter da UND alle Secret-Dinos in Shared.Data (SecretEggs.validate leer).
--- Sonst liefert DrawService.grantSecretEggs immer "notReady" -> nicht verkaufen ("BALD"). Ergebnis 30 s gemerkt.
local secretReadyAt, secretReadyValue = 0, false
local function secretReady(): boolean
	if provider("secretEggs") == nil then
		return false
	end
	local now = os.clock()
	if now - secretReadyAt < 30 then
		return secretReadyValue
	end
	secretReadyAt = now
	local ok, problems = pcall(function()
		local SecretEggs = require(Config:WaitForChild("SecretEggs", 5) :: ModuleScript)
		return SecretEggs.validate(require(ReplicatedStorage.Shared:WaitForChild("Data", 5) :: ModuleScript))
	end)
	secretReadyValue = ok and type(problems) == "table" and #problems == 0
	return secretReadyValue
end

--- Fehlt für einen Inhalt der Anbieter? Liefert den ersten fehlenden kind oder nil.
local function missingProvider(pack: any): string?
	for _, c in pack.contents do
		if c.kind == "secretEggs" and not secretReady() then
			return c.kind
		elseif c.kind == "skeletonEggs" and provider("skeletonEggs") == nil then
			return c.kind
		elseif c.kind == "limitedDino" and not limitedReady() then
			return c.kind
		elseif (c.kind == "seasonPremium" or c.kind == "seasonTiers") then
			local sp = service("SeasonPassService")
			if sp == nil or type(sp.grantPremiumFromPurchase) ~= "function" or type(sp.grantTierSkip) ~= "function" then
				return c.kind
			end
		end
	end
	return nil
end

local function toUnix(value: any): number?
	if type(value) == "number" then
		return value
	end
	if type(value) == "string" and value ~= "" then
		local ok, dt = pcall(DateTime.fromIsoDate, value)
		if ok and dt then
			return dt.UnixTimestamp
		end
	end
	return nil
end

local function battlesOf(player: Player): number
	local profile = deps.Data.getProfile(player)
	local battle = if type(profile) == "table" then profile.battle else nil
	if type(battle) ~= "table" then
		return 0
	end
	return (tonumber(battle.wins) or 0) + (tonumber(battle.losses) or 0)
end

local function highestAge(player: Player, dragon: boolean?): string
	return Eggs.highestOpenAge(Dragons.progressOf(deps.Data.getProfile(player), dragon))
end

--- Ei, das ein Paket-Inhalt "Coin" oder "Special" gerade gibt (Ei-Id) oder nil.
local function eggIdOf(player: Player, kind: string, dragon: boolean): string?
	if kind == "Coin" then
		local draw = service("DrawService")
		if draw and type(draw.getBestCoinEggId) == "function" then
			local ok, id = pcall(draw.getBestCoinEggId, player, dragon)
			return if ok and type(id) == "string" then id else nil
		end
	elseif kind == "Special" then
		local egg = Eggs.at(highestAge(player, dragon), 7)
		return if egg then egg.id else nil
	end
	return nil
end

local function rebirthCount(player: Player): number
	local profile = deps.Data.getProfile(player)
	local record = if type(profile) == "table" then profile.rebirth else nil
	return if type(record) == "table" then tonumber(record.count) or 0 else 0
end

---------------------------------------------------------------------------
-- Öffentlich: Paket finden, Perks
---------------------------------------------------------------------------

function ShopPacks.packOf(product: any): any?
	local grant = if type(product) == "table" then product.grant else nil
	if type(grant) ~= "table" or grant.kind ~= "pack" then
		return nil
	end
	return Packs.byId[grant.pack]
end

--- Hat der Spieler diesen Dauer-Vorteil aus einem Paket (z. B. "TripleOpen", "MeteorLoot2x")? Wartet nie.
function ShopPacks.hasPerk(player: Player, key: string): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") or deps.Data == nil then
		return false
	end
	return readMap(player, "perks")[key] == true
end

--- 21.12.2026 (Index-Belohnung "alles"): Dauer-Vorteil ohne Paket vergeben. Rückgabe: true = gespeichert. Wartet nie.
function ShopPacks.grantPerk(player: Player, key: string): boolean
	local ok = updateMap(player, "perks", function(map)
		map[key] = true
		return nil
	end)
	if ok and deps.onPerks then
		task.defer(deps.onPerks, player, { key })
	end
	return ok
end

function ShopPacks.getFrames(player: Player): { string }
	local list = {}
	for id, owned in readMap(player, "frames") do
		if owned == true then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

--- Gewählter Kartenrahmen (21.12.2026) oder nil. Ohne Wahl gilt der erste eigene Rahmen. Wartet nie.
function ShopPacks.getFrameChoice(player: Player): string?
	local chosen = readMap(player, "frameChoice").id
	if chosen == "None" then
		return nil
	end
	if type(chosen) == "string" and readMap(player, "frames")[chosen] == true then
		return chosen
	end
	return ShopPacks.getFrames(player)[1]
end

--- Spieler-Attribut "CardFrame" setzen: alle Clients sehen den Rahmen (eigene Karten, Handel).
function ShopPacks.applyFrame(player: Player)
	player:SetAttribute("CardFrame", ShopPacks.getFrameChoice(player))
end

--- Rahmen wählen: ein eigener Rahmen oder "None" (keiner).
function ShopPacks.setFrameChoice(player: Player, id: any): boolean
	if type(id) ~= "string" or (id ~= "None" and readMap(player, "frames")[id] ~= true) then
		return false
	end
	local ok = updateMap(player, "frameChoice", function(map)
		map.id = id
		return nil
	end)
	if ok then
		ShopPacks.applyFrame(player)
	end
	return ok
end

--- Secret-Ei-Wahl (18.12.2026): der Spieler wählt vor dem Kauf eines der 5 Secret-Eier (Config.SecretEggs.list).
--- Gespeichert in extra.Shop.secretChoice.ei; ohne Wahl das erste Ei der Liste.
local function secretEggIds(): { string }
	local ok, cfg = pcall(function()
		return require(ReplicatedStorage.Shared.Config:WaitForChild("SecretEggs", 5) :: ModuleScript)
	end)
	local ids = {}
	if ok and type(cfg) == "table" and type(cfg.list) == "table" then
		for _, egg in cfg.list do
			if type(egg) == "table" and type(egg.id) == "string" then
				table.insert(ids, egg.id)
			end
		end
	end
	return ids
end

function ShopPacks.getSecretChoice(player: Player): string?
	local ids = secretEggIds()
	local chosen = readMap(player, "secretChoice").egg
	if type(chosen) == "string" and table.find(ids, chosen) then
		return chosen
	end
	return ids[1]
end

function ShopPacks.setSecretChoice(player: Player, eggId: any): boolean
	if type(eggId) ~= "string" or not table.find(secretEggIds(), eggId) then
		return false
	end
	return (updateMap(player, "secretChoice", function(map)
		map.egg = eggId
		return nil
	end))
end

--- Hat das Paket Zufallsinhalt (Chancen-Anzeige, PolicyService)?
function ShopPacks.isRandom(product: any): boolean
	return Packs.hasRandom(ShopPacks.packOf(product))
end

---------------------------------------------------------------------------
-- Zeitfenster (Zeitalter-/Rebirth-Paket)
---------------------------------------------------------------------------

local function offerTimes(player: Player): { [string]: any }
	return readMap(player, "offerTimes")
end

--- Ende des Fensters (Unix) oder nil, wenn das Fenster zu ist.
local function windowEnd(player: Player, pack: any): number?
	local window = pack.window
	if window == nil then
		return nil
	end
	local times = offerTimes(player)
	local at = tonumber(times[window.after .. "At"])
	if at == nil then
		return nil
	end
	local ends = at + window.seconds
	return if ends > os.time() then ends else nil
end

--- Ein Durchgang: Rebirth-Zahl und höchstes Zeitalter mit dem Gemerkten vergleichen. Beim ersten Mal nur merken.
local function track(player: Player)
	if not deps.Data.isLoaded(player) then
		return
	end
	local times = offerTimes(player)
	local count = rebirthCount(player)
	local age = highestAge(player)
	local changed = false
	if times.rebirthCount ~= count or times.age ~= age then
		local now = os.time()
		updateMap(player, "offerTimes", function(map)
			if map.rebirthCount ~= nil and count > (tonumber(map.rebirthCount) or 0) then
				map.rebirthAt = now
			end
			if map.age ~= nil and map.age ~= age then
				local before = table.find(Eggs.ageOrder, map.age) or 0
				local after = table.find(Eggs.ageOrder, age) or 0
				if after > before then
					map.ageAt = now
				end
			end
			map.rebirthCount = count
			map.age = age
			return nil
		end)
		changed = true
	end
	if changed and deps.pushStatus then
		deps.pushStatus(player)
	end
end

--- Studio-Test: Zeitfenster "age" oder "rebirth" jetzt öffnen (nur von MonetizationService.devOpenWindow).
function ShopPacks.devOpenWindow(player: Player, which: string): boolean
	if which ~= "age" and which ~= "rebirth" then
		return false
	end
	local ok = updateMap(player, "offerTimes", function(map)
		map[which .. "At"] = os.time()
		return nil
	end)
	return ok
end

---------------------------------------------------------------------------
-- Sperren und Anzeige
---------------------------------------------------------------------------

local TEXTS = {
	comingSoon = "Coming soon!",
	needBattle = "Unlocked after your first battle.",
	ageWindow = "Appears when you unlock a new era (then for 24 h).",
	rebirthWindow = "Appears after your next rebirth (then for 1 h).",
	ended = "This offer is over.",
	seasonOwned = "You already have premium this season.",
	perksOwned = "You already have everything from this pack.",
}
ShopPacks.texts = TEXTS

--- (Code, Text, availableAt) oder nil, wenn kaufbar. Gleiche Prüfung vor dem Kauf-Fenster (Server) und für die Anzeige.
function ShopPacks.blocked(player: Player, product: any): (string?, string?, number?)
	local pack = ShopPacks.packOf(product)
	if pack == nil then
		return nil, nil, nil
	end
	if missingProvider(pack) ~= nil then
		return "comingSoon", TEXTS.comingSoon, nil
	end
	local endsAt = toUnix(pack.endsAt)
	if endsAt ~= nil and os.time() >= endsAt then
		return "ended", TEXTS.ended, nil
	end
	if (tonumber(pack.minBattles) or 0) > 0 and battlesOf(player) < pack.minBattles then
		return "needBattle", TEXTS.needBattle, nil
	end
	if pack.window ~= nil and windowEnd(player, pack) == nil then
		return "windowClosed", if pack.window.after == "age" then TEXTS.ageWindow else TEXTS.rebirthWindow, nil
	end
	if #pack.contents == 1 and pack.contents[1].kind == "frame" and readMap(player, "frames")[pack.contents[1].frame] == true then
		return "oncePerPlayer", "You already own this frame.", nil -- z. B. Weihnachts-Rahmen schon mit Geschenken gekauft
	end
	if #pack.contents == 1 and pack.contents[1].kind == "christmas" then
		-- Schlitten: ein Developer Product kann man mehrmals kaufen. Darum geht das Kauf-Fenster nur auf, wenn er fahrbereit
		-- ist, das Event läuft und man ihn sicher noch nicht hat (Dienst fehlt = nicht verkaufen).
		local item = pack.contents[1].item
		local christmas = service("ChristmasService")
		if christmas == nil or not ChristmasRides.ready(item) then
			return "comingSoon", TEXTS.comingSoon, nil
		elseif deps.Data.getProfile(player) == nil then
			return "notReady", Christmas.texts.wait, nil -- Spielstand lädt noch: Besitz unbekannt
		elseif christmas.owns(player, item) then
			return "oncePerPlayer", "You already own this.", nil
		elseif not Christmas.isActive() then
			return "ended", Christmas.texts.notActive, nil
		end
	end
	local hasPremium, hasPerks, allPerks = false, false, true
	for _, c in pack.contents do
		if c.kind == "seasonPremium" then
			hasPremium = true
		elseif c.kind == "perk" then
			hasPerks = true
			local owned = ShopPacks.hasPerk(player, c.perk)
			if not owned and deps.ownsPassRaw and deps.Monetization.gamepassByKey[c.perk] ~= nil then
				owned = deps.ownsPassRaw(player, c.perk)
			end
			if not owned then
				allPerks = false
			end
		else
			allPerks = false
		end
	end
	if hasPerks and allPerks then
		return "perksOwned", TEXTS.perksOwned, nil
	end
	if hasPremium then
		local sp = service("SeasonPassService")
		if sp and type(sp.hasLastingPremium) == "function" then
			local ok, result = pcall(sp.hasLastingPremium, player)
			if ok and result == true then
				return "seasonOwned", TEXTS.seasonOwned, nil
			end
		end
	end
	return nil, nil, nil
end

--- Was die Shop-Karte zeigt (Server schickt es im Status mit).
function ShopPacks.describe(player: Player, product: any): { [string]: any }?
	local pack = ShopPacks.packOf(product)
	if pack == nil then
		return nil
	end
	local items = {}
	local dragon = Dragons.isActive(player)
	for _, c in pack.contents do
		local text, icon = Packs.describe(c)
		if dragon then
			if c.kind == "coins" then
				text = `{Dragons.amountText(amountOf(c, true))} scales`
			elseif c.kind == "fossils" then
				text = `{Dragons.amountText(amountOf(c, true))} crystals`
			elseif c.kind == "passEgg" and c.egg ~= "Hybrid" then
				local id = eggIdOf(player, c.egg, true)
				text = `{c.count or 1}× {id and DragonEggs.displayName("Tempel", id) or "Dragon Egg"}`
			else
				text = Dragons.shopText(text)
			end
		end
		local soon = (c.kind == "secretEggs" and not secretReady())
			or (c.kind == "skeletonEggs" and provider("skeletonEggs") == nil)
			or (c.kind == "limitedDino" and not limitedReady())
		-- 21.12.2026: echtes Ei-Modell statt Platzhalter (EggModel.mount kennt "Drache_<Modell>")
		local eggId = if c.kind == "passEgg" and c.egg ~= "Hybrid" then eggIdOf(player, c.egg, dragon) else nil
		if eggId and dragon then
			local model = DragonEggs.modelName("Tempel", eggId)
			eggId = if model then DragonEggs.shellPrefix .. model else eggId
		end
		table.insert(items, { text = text, icon = icon, kind = c.kind, count = c.count or c.amount, soon = soon, frame = c.frame, eggId = eggId })
	end
	local endsAt = toUnix(pack.endsAt) or windowEnd(player, pack)
	local eggIds = {}
	if pack.eggModels then
		for _, kind in pack.eggModels do
			local id = eggIdOf(player, kind, dragon)
			local model = if dragon and id then DragonEggs.modelName("Tempel", id) else nil
			if id then
				-- Bild im Shop: EggModel.mount kennt "Drache_<Modell>"
				table.insert(eggIds, if model then DragonEggs.shellPrefix .. model else id)
			end
		end
	end
	return {
		id = pack.id,
		title = if dragon then Dragons.shopText(pack.title) else pack.title,
		subtitle = if dragon and pack.subtitle then Dragons.shopText(pack.subtitle) else pack.subtitle,
		items = items,
		badges = pack.badges,
		theme = pack.theme,
		icon = pack.icon,
		featured = pack.featured == true,
		order = pack.order,
		priceWas = pack.priceWas,
		endsAt = endsAt,
		comingSoon = missingProvider(pack) ~= nil,
		eggIds = eggIds,
	}
end

--- Chancen-Anzeige: (Ei-Ids für die Ei-Tabelle, Zusatz-Zeilen).
function ShopPacks.oddsInfo(player: Player, product: any): ({ string }, { string })
	local pack = ShopPacks.packOf(product)
	local ids: { string } = {}
	local lines: { string } = {}
	if pack == nil then
		return ids, lines
	end
	local dragon = Dragons.isActive(player)
	for _, c in pack.contents do
		if c.kind == "passEgg" then
			if c.egg == "Coin" or c.egg == "Special" then
				local id = eggIdOf(player, c.egg, dragon)
				if id and not table.find(ids, id) then
					table.insert(ids, id)
				end
			elseif c.egg == "Hybrid" and dragon then
				local draw = service("DrawService")
				local parts = {}
				if draw and type(draw.dragonHybridOdds) == "function" then
					for _, o in draw.dragonHybridOdds(player) do
						table.insert(parts, `{o.name} {string.format("%.3g", o.percent)}%`)
					end
				end
				table.insert(lines, `Hybrid Egg: always a hybrid dragon of your highest open dragon island: {table.concat(parts, ", ")} (without luck bonus).`)
			elseif c.egg == "Hybrid" then
				table.insert(lines, "Hybrid Egg: always a hybrid. Its parents come from your highest open egg, the rarity is rolled by the same egg (odds as in the table of that egg).")
			end
		elseif c.kind == "limitedDino" then
			local okL, Limited = pcall(require, Config:WaitForChild("Limited"))
			local list = if okL and type(Limited) == "table" and type(Limited.shopDinos) == "function" then Limited.shopDinos() else {}
			if dragon then
				for index, id in list do
					list[index] = Dragons.nameFor(id)
				end
			end
			if #list > 0 then
				table.insert(lines, `Limited {if dragon then "dragon" else "dino"}: one of {#list}, each equally likely (1 in {#list} each): {table.concat(list, ", ")}.`)
			end
		elseif c.kind == "secretEggs" then
			local okS, SecretEggs = pcall(require, Config:WaitForChild("SecretEggs"))
			if okS and type(SecretEggs) == "table" and type(SecretEggs.basePercent) == "table" then
				local b = SecretEggs.basePercent
				table.insert(
					lines,
					`Secret Egg: Epic {b.epicA + b.epicB}%, Legendary {b.legendary}%, Mythic {b.mythic}%, Secret {b.secret}% (purchased luck raises Secret up to {SecretEggs.maxSecretPercent}%).`
				)
				if type(SecretEggs.timesNormal) == "function" then
					local okT, times, normal = pcall(function()
						return SecretEggs.timesNormal(), SecretEggs.normalSecretPercent()
					end)
					if okT and times > 1 then
						local shown = string.gsub(string.format("%.3g", normal), "%.", ",")
						table.insert(lines, `{times}× higher Secret chance than in the normal Special Egg ({shown}%, both without luck bonus).`)
					end
				end
				-- gewähltes Ei mit seinen 5 Dinos
				local choices = if c.mixed then secretEggIds() else { ShopPacks.getSecretChoice(player) }
				if c.mixed then
					table.insert(lines, `You get {math.floor(c.count / #choices)} of each of the {#choices} Secret Eggs.`)
				end
				for _, choice in choices do
				local egg = if choice and type(SecretEggs.byId) == "table" then SecretEggs.byId[choice] else nil
				local okO, odds = false, nil
				if choice and type(SecretEggs.odds) == "function" then
					okO, odds = pcall(SecretEggs.odds, choice, 1)
				end
				if egg and okO and type(odds) == "table" then
					local parts = {}
					for _, o in odds do
						table.insert(parts, `{if dragon then Dragons.nameFor(o.dinoId) else o.dinoId} {o.percent} %`)
					end
					table.insert(lines, `{egg.displayName or choice}: {table.concat(parts, ", ")}.`)
				end
				end
			end
		elseif c.kind == "skeletonEggs" then
			table.insert(lines, "Skeleton Eggs are coming soon. Their odds will be shown here before they can be bought.")
		end
	end
	return ids, lines
end

---------------------------------------------------------------------------
-- Trank-Vorrat
---------------------------------------------------------------------------

local function potionMultiplier(id: string): number?
	for _, tier in Luck.potionTiers do
		if tier.id == id then
			return tier.multiplier
		end
	end
	if id == Packs.coinBoost.id then
		return Packs.coinBoost.multiplier
	end
	return nil
end

--- Legt Tränke in den Vorrat (wartet nie). Rückgabe ok.
function ShopPacks.addBag(player: Player, id: string, seconds: number, count: number): boolean
	local s = math.floor(tonumber(seconds) or 0)
	local n = math.floor(tonumber(count) or 0)
	if type(id) ~= "string" or s < 1 or n < 1 then
		return false
	end
	local key = Packs.bagKey(id, s)
	local ok = updateMap(player, "potionBag", function(map)
		map[key] = math.min((tonumber(map[key]) or 0) + n, Packs.maxBagPerEntry)
		return nil
	end)
	return ok
end

local LEGACY_PREFIX = "stock:"

--- Vorrat und aktive Tränke für das Inventar.
function ShopPacks.bagStatus(player: Player): { [string]: any }
	local entries = {}
	for key, count in readMap(player, "potionBag") do
		local id, seconds = Packs.parseBagKey(key)
		local n = math.floor(tonumber(count) or 0)
		if id and seconds and n > 0 then
			table.insert(entries, {
				key = key,
				id = id,
				seconds = seconds,
				count = n,
				name = Packs.bagName(id, seconds),
				multiplier = potionMultiplier(id),
			})
		end
	end
	-- älterer Vorrat (z. B. Saison-Pass-Belohnung, profile.potions[LuckPotion].stock): gleich anzeigen
	local profile = deps.Data.getProfile(player)
	local potions = if type(profile) == "table" and type(profile.potions) == "table" then profile.potions else {}
	local luckId = Luck.potion.id
	local legacy = potions[luckId]
	local legacyStock = if type(legacy) == "table" then math.floor(tonumber(legacy.stock) or 0) else 0
	if legacyStock > 0 then
		table.insert(entries, {
			key = LEGACY_PREFIX .. luckId,
			id = luckId,
			seconds = math.floor(Luck.potion.durationSeconds),
			count = legacyStock,
			name = Packs.bagName(luckId, math.floor(Luck.potion.durationSeconds)),
			multiplier = Luck.potion.multiplier,
		})
	end
	table.sort(entries, function(a, b)
		if (a.multiplier or 0) ~= (b.multiplier or 0) then
			return (a.multiplier or 0) > (b.multiplier or 0)
		end
		return a.key < b.key
	end)

	local now = os.time()
	local active = {}
	local function addActive(id: string, name: string, multiplier: number?)
		local entry = potions[id]
		local expiresAt = if type(entry) == "table" then tonumber(entry.expiresAt) or 0 else 0
		if expiresAt > now then
			table.insert(active, { id = id, name = name, multiplier = multiplier, expiresAt = expiresAt })
		end
	end
	for _, tier in Luck.potionTiers do
		addActive(tier.id, `Luck potion ×{tier.multiplier}`, tier.multiplier)
	end
	addActive(Luck.maxLuck.id, "Max Luck", Luck.maxLuck.multiplier)
	addActive(Packs.coinBoost.id, Packs.coinBoost.name, Packs.coinBoost.multiplier)
	for _, def in IncomePotions.list do
		addActive(def.id, def.name, nil)
	end
	table.sort(active, function(a, b)
		return a.expiresAt < b.expiresAt
	end)
	return { entries = entries, active = active, serverTime = now }
end

--- Benutzt einen Trank aus dem Vorrat. Rückgabe (ok, code, text).
function ShopPacks.useBag(player: Player, key: any): (boolean, string, string)
	if type(key) ~= "string" or #key > 64 then
		return false, "invalidArgument", "Invalid request."
	end
	if not deps.Data.isLoaded(player) then
		return false, "notLoaded", "Your save is still loading."
	end
	if string.sub(key, 1, #LEGACY_PREFIX) == LEGACY_PREFIX then
		local id = string.sub(key, #LEGACY_PREFIX + 1)
		if id ~= Luck.potion.id then
			return false, "invalidArgument", "Invalid request."
		end
		local expiresAt, err = deps.Data.usePotionFromStock(player, id, math.floor(Luck.potion.durationSeconds))
		if expiresAt == nil then
			return false, tostring(err), "The potion could not be used."
		end
		return true, "ok", `{Packs.bagName(id, math.floor(Luck.potion.durationSeconds))} aktiv!`
	end
	local id, seconds = Packs.parseBagKey(key)
	if id == nil or seconds == nil then
		return false, "invalidArgument", "Invalid request."
	end
	local have = math.floor(tonumber(readMap(player, "potionBag")[key]) or 0)
	if have < 1 then
		return false, "noStock", "You don't have this potion anymore."
	end
	local expiresAt, err = deps.Data.addPotionTime(player, id, seconds)
	if expiresAt == nil then
		return false, tostring(err), "The potion could not be used."
	end
	updateMap(player, "potionBag", function(map)
		local left = math.max((tonumber(map[key]) or 0) - 1, 0)
		map[key] = if left > 0 then left else nil
		return nil
	end)
	return true, "ok", `{Packs.bagName(id, seconds)} aktiv!`
end

---------------------------------------------------------------------------
-- Ei-Lieferung (Warteschlange extra.Shop.packEggs, geöffnet sobald Platz ist)
---------------------------------------------------------------------------

local function changeQueue(player: Player, kind: string, delta: number): boolean
	local ok = updateMap(player, "packEggs", function(map)
		local value = math.max(math.floor((tonumber(map[kind]) or 0) + delta), 0)
		map[kind] = if value > 0 then value else nil
		return nil
	end)
	return ok
end

local function nextQueued(player: Player): string?
	local map = readMap(player, "packEggs")
	local bases = { "Limited", "Hybrid", "Secret" }
	for _, id in secretEggIds() do
		table.insert(bases, "Secret:" .. id) -- 21.12.2026: mit festem Ei
	end
	for _, base in { "Skeleton", "Special", "Coin" } do
		table.insert(bases, base)
	end
	for _, base in bases do
		for _, kind in { base, base .. ShopPacks.dragonSuffix } do
			if (tonumber(map[kind]) or 0) >= 1 then
				return kind
			end
		end
	end
	return nil
end

--- Öffnet EIN Ei der Art. Rückgabe (ok, code).
local function openOne(player: Player, queueKind: string): (boolean, string?)
	local kind, found = string.gsub(queueKind, ShopPacks.dragonSuffix .. "$", "")
	local dragon = found > 0
	local secretEgg = string.match(kind, "^Secret:(.+)$")
	if secretEgg then
		kind = "Secret"
	end
	if kind == "Limited" then
		local fn = provider("limitedDino")
		if fn == nil then
			return false, "noProvider"
		end
		-- LimitedService.grantRandom(player, preferNew) -> (true, dinoId, uid) | (false, nil, code)
		local ok, granted, _, code = pcall(fn, player, true, dragon)
		return ok and granted == true, if ok then code else "failed"
	elseif kind == "Secret" or kind == "Skeleton" then
		local fn = provider(if kind == "Secret" then "secretEggs" else "skeletonEggs")
		if fn == nil then
			return false, "noProvider"
		end
		-- Vertrag: grantSecretEggs(player, count, eggId?) / grantSkeletonEggs(player, count) -> (ok, code)
		local ok, granted, code
		if kind == "Secret" then
			ok, granted, code = pcall(fn, player, 1, secretEgg or ShopPacks.getSecretChoice(player), dragon)
		else
			ok, granted, code = pcall(fn, player, 1)
		end
		return ok and granted == true, if ok then code else "failed"
	end
	local draw = service("DrawService")
	if draw == nil or type(draw.grantPassEgg) ~= "function" then
		return false, "noProvider"
	end
	local ok, granted, code = pcall(draw.grantPassEgg, player, kind, dragon)
	return ok and granted == true, if ok then code else "failed"
end

function ShopPacks.redeem(player: Player)
	if redeeming[player] then
		return
	end
	redeeming[player] = true
	task.spawn(function()
		local tries = 0
		local told = false
		while player.Parent ~= nil and tries <= EGG_MAX_TRIES do
			local kind = nextQueued(player)
			if kind == nil then
				break
			end
			-- zuerst abziehen (nie doppelt), bei Fehler zurückgeben
			if not changeQueue(player, kind, -1) then
				break
			end
			local ok, code = openOne(player, kind)
			if ok then
				task.wait(0.4)
			else
				changeQueue(player, kind, 1)
				tries += 1
				if not told and deps.sendPurchaseResult then
					told = true
					deps.sendPurchaseResult(player, {
						key = "PackEggs",
						kind = "product",
						success = false,
						message = if code == "inventoryFull" or code == "packFull"
							then "Your inventory is full. Make space and your pack eggs will open."
							else "Your pack eggs will open in a moment.",
					})
				end
				task.wait(EGG_RETRY_SECONDS)
			end
		end
		redeeming[player] = nil
	end)
end

--- Gratis-Eier (Video-Codes, 21.12.2026) in dieselbe gespeicherte Warteschlange legen; geöffnet nach `delay` Sekunden.
--- Rückgabe: false, wenn nichts eingetragen wurde. Wartet nie.
function ShopPacks.addEggs(player: Player, kind: string, count: number, delay: number?): boolean
	local n = math.floor(count)
	if n < 1 or not changeQueue(player, kind, n) then
		return false
	end
	task.delay(delay or 0, ShopPacks.redeem, player)
	return true
end

--- Anzahl noch nicht geöffneter Paket-Eier.
function ShopPacks.queued(player: Player): { [string]: number }
	local out = {}
	for kind, n in readMap(player, "packEggs") do
		out[kind] = math.floor(tonumber(n) or 0)
	end
	return out
end

---------------------------------------------------------------------------
-- Lieferung (ProcessReceipt)
---------------------------------------------------------------------------

--[[
	Grant-Funktion für Data.processReceipt (wartet nie). Bezahlt ist bezahlt: geht ein Teil nicht, wird er gemeldet
	(warn), der Beleg gilt trotzdem (sonst gäbe es beim nächsten Versuch die anderen Teile doppelt). Eier werden
	in die Warteschlange gelegt und gleich danach geöffnet.
]]
function ShopPacks.makeGrant(player: Player, product: any, info: { message: string }): (() -> boolean)?
	local pack = ShopPacks.packOf(product)
	if pack == nil then
		return nil
	end
	local Data = deps.Data
	local dragon = (info :: any).dragon == true
	local suffix = if dragon then ShopPacks.dragonSuffix else ""
	return function(): boolean
		local function fail(what: string)
			warn(`[ShopPacks] {pack.id}: {what} für {player.Name} nicht gutgeschrieben`)
		end
		if product.oncePerPlayer == true then
			updateMap(player, "bought", function(map)
				map[product.key] = true
				return nil
			end)
		end
		local eggsQueued = false
		local perksGranted = {}
		for _, c in pack.contents do
			local kind = c.kind
			if kind == "passEgg" then
				if changeQueue(player, c.egg .. suffix, math.max(math.floor(tonumber(c.count) or 1), 1)) then
					eggsQueued = true
				else
					fail("Ei " .. tostring(c.egg))
				end
			elseif kind == "limitedDino" then
				if changeQueue(player, "Limited" .. suffix, math.max(math.floor(tonumber(c.count) or 1), 1)) then
					eggsQueued = true
				else
					fail("Limited-Dino")
				end
			elseif kind == "secretEggs" then
				-- mixed: gleich viele von jedem der 5 Eier (Rest an die ersten), sonst das gekaufte Ei
				local count = math.max(math.floor(tonumber(c.count) or 1), 1)
				local eggs = if c.mixed then secretEggIds() else { secretEggOf(player, product.key) }
				for index, id in eggs do
					local n = count // #eggs + (if index <= count % #eggs then 1 else 0)
					if n > 0 then
						if changeQueue(player, `Secret:{id}{suffix}`, n) then
							eggsQueued = true
						else
							fail("Secret-Ei " .. tostring(id))
						end
					end
				end
			elseif kind == "skeletonEggs" then
				if changeQueue(player, "Skeleton", math.max(math.floor(tonumber(c.count) or 1), 1)) then
					eggsQueued = true
				else
					fail(kind)
				end
			elseif kind == "potion" then
				if not ShopPacks.addBag(player, c.id, c.seconds, c.count or 1) then
					fail("Potion")
				end
			elseif kind == "fossils" then
				if Data.addCurrency(player, amountOf(c, dragon), nil, dragon) ~= true then
					fail("Fossils")
				end
			elseif kind == "coins" then
				local _, err = Data.addCoins(player, amountOf(c, dragon), "robux", dragon)
				if err then
					fail("Coins")
				end
			elseif kind == "coinBoost" then
				if Data.addPotionTime(player, Packs.coinBoost.id, math.floor(c.seconds)) == nil then
					fail("2× Coins")
				end
			elseif kind == "perk" then
				if updateMap(player, "perks", function(map)
					map[c.perk] = true
					return nil
				end) then
					table.insert(perksGranted, c.perk)
				else
					fail("Vorteil " .. tostring(c.perk))
				end
			elseif kind == "frame" then
				if not updateMap(player, "frames", function(map)
					map[c.frame] = true
					return nil
				end) then
					fail("Rahmen")
				else
					ShopPacks.setFrameChoice(player, c.frame) -- neuer Rahmen ist sofort an
				end
			elseif kind == "christmas" then
				-- Ding aus dem Weihnachts-Shop (Schlitten)
				local christmas = service("ChristmasService")
				if christmas == nil or not christmas.grantItem(player, c.item) then
					fail("Weihnachts-Ding " .. tostring(c.item))
				end
			elseif kind == "seasonPremium" then
				local sp = service("SeasonPassService")
				local ok = false
				if sp then
					pcall(sp.ensureSeason, player)
					local okCall, granted = pcall(sp.grantPremiumFromPurchase, player)
					ok = okCall and granted == true
				end
				if not ok then
					fail("Saison-Premium")
				end
			elseif kind == "seasonTiers" then
				local sp = service("SeasonPassService")
				for _ = 1, math.max(math.floor(tonumber(c.count) or 1), 1) do
					local okCall, granted, refunded = false, false, false
					if sp then
						okCall, granted, refunded = pcall(sp.grantTierSkip, player)
					end
					if not (okCall and granted == true) then
						fail("Saison-Stufe")
						break
					end
					if refunded == true then
						break -- letzte Stufe erreicht: Rest verfällt nicht doppelt (grantTierSkip hat erstattet)
					end
				end
			end
		end
		if #perksGranted > 0 and deps.onPerks then
			task.defer(deps.onPerks, player, perksGranted)
		end
		if eggsQueued then
			task.defer(ShopPacks.redeem, player)
		end
		local hasPotion = false
		for _, c in pack.contents do
			if c.kind == "potion" then
				hasPotion = true
			end
		end
		info.message = `{if dragon then Dragons.shopText(pack.title) else pack.title} added!` .. (if hasPotion then " Your potions are in the inventory under \"Potions\"." else "")
		return true
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

--[[
	deps = { Data, Monetization, getService, pushStatus, sendPurchaseResult, ownsPassRaw, onPerks }
]]
function ShopPacks.init(d: { [string]: any })
	deps = d
end

function ShopPacks.start()
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(track, player)
				if not ok then
					warn(`[ShopPacks] Zeitfenster: {err}`)
				end
			end
			task.wait(TRACK_SECONDS)
		end
	end)
	if deps.Data and deps.Data.ProfileLoaded then
		deps.Data.ProfileLoaded:Connect(function(player: Player)
			ShopPacks.applyFrame(player)
			task.delay(8, function()
				if player.Parent ~= nil and next(readMap(player, "packEggs")) ~= nil then
					ShopPacks.redeem(player)
				end
			end)
		end)
	end
	for _, player in Players:GetPlayers() do -- schon geladene Spieler
		if deps.Data and deps.Data.isLoaded(player) then
			ShopPacks.applyFrame(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		redeeming[player] = nil
		promptWorld[player] = nil
	end)
end

return ShopPacks
