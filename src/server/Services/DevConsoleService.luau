--!strict
--[[
	DevConsoleService – Konsole für Spieler mit Serverfreigabe.
	Client: src/client/Controllers/DevConsoleController.luau (Taste M).

	Wo sie läuft:
	    Studio (Play, Server & Clients)  RunService:IsStudio() = true: alle Spieler.
	    Team-Test                        Der Server läuft bei Roblox (IsStudio() = false). Erkannt wird er daran, dass
	                                     LogService:GetLogHistoryAsync NUR im Team-Test geht (sonst Fehler). Dort nur
	                                     für den Besitzer des Spiels und TESTER_USER_IDS.
	    Live-Spiel                       Vollzugriff nur für das Konto aus Server.CanUseLiveConsole.
	                                     Andere Spieler: nichts (TEMP_LIVE_PROGRESS_UNTIL = 0, seit 22.12.2026 aus).
	ACHTUNG: Live-Spiel und Team-Test benutzen die ECHTEN Spielstände (kein "_Studio"-Speicher).
	Was die Konsole dort gibt oder zurücksetzt, gilt für den echten Spielstand dieses Kontos.

	Was man sich selber geben kann:
	    godlyPair  Aureon und Malgrath (nur fehlende, gesperrt und nicht handelbar)
	    openEgg    Ein oder drei Dino-Eier inklusive Schlüpfanimation öffnen
	    giveDino / editDino    Dino geben oder eigenes Exemplar bearbeiten
	    setStat / coins / fossils    Exakte Werte und Währungskorrekturen
	    pass       Gamepass an/aus (z. B. Triple Open, Auto Open, Glück-Pässe; MonetizationService.devGrant /
	               devRevokePass: gilt bis zum Verlassen, wie ein simulierter Kauf)
	    product    Dev-Product geben wie gekauft (Tränke, Boosts, Server-Glück, Fossilien-Pakete, ...;
	               normaler Beleg-Weg, wird im jeweiligen Spielstand gespeichert)
	    potion     Glückstrank-Zeit einer Stufe (Config/Luck.luau potionTiers) direkt verlängern
	    meteor     Meteoritenschauer sofort starten (für alle auf dem Server; MeteorEventService.trigger, 15.12.2026)
	    christmas  Weihnachts-Tests: Schlitten, Rentier, Drachen-Schlitten, Geschenke, Boss, Schnee ... (ConsoleChristmas)
	    tests      Testliste vor dem Release: Häkchen, Reisen, Belohnungen und Teams bereitstellen (ConsoleTests, 22.12.2026)
	    completeBiomes  Alle Dino-Zeitalter abschliessen, ohne Belohnungen zu vergeben
	    timeMachine     Zusätzlich Rebirths bis zur Zeitmaschine und nächste Kamerafahrt freischalten (falls vorhanden)
	    dragonWorld     Alles für die Drachenwelt geben (Rebirths, Bosse, Startgeld) und gleich hinreisen (21.12.2026)
	    reset      Mit dem Schlüssel RESET den eigenen Spielstand komplett zurücksetzen (wie ein neuer Spieler), speichern, Spieler wird
	               danach entfernt (Test neu starten bzw. neu beitreten)

	REMOTES (System "DevConsole", Server prüft jede Anfrage)
	    GetCatalog  RemoteFunction  (compact?) -> Katalog und aktuelle Werte, optional ohne Dino-Listen
	    Do          RemoteFunction  (action: string, key: any, amount: any) -> { ok, message }
]]

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Monetization = require(ConfigFolder:WaitForChild("Monetization") :: ModuleScript) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript) :: any

local canUseLiveConsole = require(ServerScriptService.Server.CanUseLiveConsole)
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript) :: any
local machineConfig = ConfigFolder:FindFirstChild("TimeMachine")
local machineService = script.Parent:FindFirstChild("TimeMachineService")
local Machine: any = if machineConfig and machineService then require(machineConfig :: ModuleScript) else nil

local SYSTEM = "DevConsole"
-- 22.12.2026 (Wunsch des Nutzers): AUS. War eine befristete Test-Freigabe, mit der jeder Spieler im Live-Spiel sein
-- eigenes Geld, Dinos und Rebirths ändern konnte. 0 = aus, sonst Unix-Zeit, bis wann sie gilt.
local TEMP_LIVE_PROGRESS_UNTIL = 0
--- Längste Trankzeit pro Klick (Minuten).
local MAX_MINUTES = 24 * 60
--- Weitere Konten, die die Konsole im Team-Test bekommen (der Besitzer des Spiels hat sie immer).
--- In Studio (Play) hat sie jeder.
local TESTER_USER_IDS: { number } = {
	5013491927, -- King_G181 (Test-Konto)
	1970751260, -- CrosseKrabbe11
}

--- "studio", "teamtest" oder "live". Vor der Initialisierung ist niemand berechtigt.
local mode: string? = nil

local DevConsoleService = {}

local monetization: any = nil

local function getMonetization(): any
	if monetization == nil then
		local module = script.Parent:FindFirstChild("MonetizationService")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok then
				monetization = result
			end
		end
	end
	return monetization
end

--- Darf dieser Spieler die Konsole benutzen?
local function allowed(player: Player): boolean
	if mode == "live" then
		-- Die Team-Test-Liste und der Besitzer gelten ausschliesslich im Team-Test.
		return canUseLiveConsole(player)
	end
	if mode == "studio" then
		return RunService:IsStudio()
	end
	if mode ~= "teamtest" then
		return false
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
		if ok and type(rank) == "number" and rank >= 255 then
			return true
		end
	end
	return table.find(TESTER_USER_IDS, player.UserId) ~= nil
end

--- Team-Test erkennen: GetLogHistoryAsync geht laut Roblox-Doku nur im Team-Test (Solo-Test und live: Fehler).
local function isTeamTest(): boolean
	local ok, history = pcall(function()
		local userLib: any = User
		return LogService:GetLogHistoryAsync(userLib.fromId(0))
	end)
	return ok and type(history) == "table"
end

local function reply(ok: boolean, message: string): { [string]: any }
	return { ok = ok, message = message }
end

--- Only progress and profile reset share these preconditions. No client-supplied targets or levels.
local function canChangeProgress(player: Player): boolean
	local battle = require(script.Parent.BattleService) :: any
	local trade = require(script.Parent.TradeService) :: any
	local draw = require(script.Parent.DrawService) :: any
	local mon = getMonetization()
	return player.Parent == Players and Data.isLoaded(player)
		and not Data.isTradeBusy(player) and not trade.isTrading(player)
		and not battle.isInBattle(player) and not player:GetAttribute("InBattle")
		and not player:GetAttribute("InBossRaid")
		and not draw.isDrawing(player) and mon ~= nil and not mon.isPurchasing(player)
		and (not Machine or player:GetAttribute(Machine.attributes.trip) == nil)
end

local function resetProfile(player: Player): { [string]: any }
	local sessions = require(ServerScriptService.Server.Data.Sessions) :: any
	local ok, err = sessions.resetForTest(player)
	if not ok then
		return reply(false, if err == "busy" then "Speichern läuft. Versuche es gleich erneut."
			else "Zurücksetzen fehlgeschlagen. Dein Spielstand wurde nicht ersetzt.")
	end
	task.delay(0.5, function()
		if player.Parent == Players then
			player:Kick("Spielstand zurückgesetzt. Starte den Test neu (bzw. tritt neu bei).")
		end
	end)
	return reply(true, "Spielstand zurückgesetzt. Bitte erneut beitreten.")
end

local function completeBiomes(player: Player, unlockMachine: boolean): { [string]: any }
	if unlockMachine and not Machine then
		return reply(false, "Die Zeitmaschine ist in dieser Version nicht verfügbar.")
	end
	local ages = require(script.Parent.AgeService) :: any
	local rebirth = require(script.Parent.RebirthService) :: any
	local machine: any = if Machine then require(machineService :: ModuleScript) else nil
	local tutorial = require(script.Parent.TutorialService) :: any
	local tutorialConfig = require(ConfigFolder.Tutorial) :: any
	if unlockMachine and player:GetAttribute(Machine.attributes.world) ~= nil then
		return reply(false, "Kehre zuerst über das Travel-Schild in die Dino-Welt zurück.")
	end
	local ok, skipped = Data.update(player, function(profile: any)
		local progress = profile.ageProgress
		for _, age in Eggs.ageOrder do
			if Eggs.stepOf(progress, age) < Eggs.BOSS_STEP then
				progress[age] = Eggs.BOSS_STEP
			end
		end
		if unlockMachine then
			profile.rebirth.count = math.max(profile.rebirth.count, Machine.requiredRebirths)
			local guide = profile.tutorial
			guide.flags[Machine.trip.seenFlag] = nil
			if not guide.completed then
				-- Match the no-reward skip path, without replaying any fight or rebirth.
				guide.completed = true
				guide.flags[tutorialConfig.flags.skipped] = true
				return true
			end
		end
		return false
	end)
	if not ok then
		return reply(false, "Fortschritt konnte nicht aktualisiert werden.")
	end
	if skipped then
		Net.event("Tutorial", "State"):FireClient(player, tutorial.getState(player))
	end
	ages.refresh(player)
	rebirth.checkWorlds(player)
	if machine then
		if unlockMachine then
			machine.clearTripCache(player)
		end
		machine.refresh(player)
	end
	if unlockMachine then
		if player:GetAttribute(Machine.attributes.state) ~= "open" then
			return reply(false, "Fortschritt aktualisiert, aber die Zeitmaschine ist noch geschlossen.")
		end
		return reply(true, "Zeitmaschine bereit! Lauf durch das Portal, um die Zeitreise zu starten.")
	end
	return reply(true, "Alle Dino-Biome abgeschlossen. Alle Trainer und Bosse sind besiegt.")
end

--- 21.12.2026 (Wunsch des Nutzers): Rebirths und Bosse freischalten, Startgeld auffüllen und direkt auf die weiteste
--- offene Drachen-Insel (ohne Kamerafahrt).
local function enterDragonWorld(player: Player): { [string]: any }
	if not Machine then
		return reply(false, "Die Drachenwelt ist in dieser Version nicht verfügbar.")
	end
	if player:GetAttribute(Machine.attributes.world) ~= nil then
		return reply(true, "Du bist schon in der Drachenwelt.")
	end
	local unlocked = completeBiomes(player, true)
	if not unlocked.ok then
		return unlocked
	end
	local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any
	-- Startgeld: mindestens fünf vom ersten Drachen-Ei (so viel hat man nach dem letzten Boss ungefähr auch)
	local first = Eggs.at(Eggs.ageOrder[1], 1)
	local goal = first.price * (if Dragons.live then Dragons.moneyFactor(first.currency) else 1) * 5
	local missing = goal - Data.getCoins(player)
	if missing > 0 then
		local stats = require(ServerScriptService.Server.ConsoleStats) :: any
		local paid = stats.adjust(player, "coins", missing)
		if type(paid) ~= "table" or not paid.ok then
			return reply(false, "Freigeschaltet, aber das Startgeld konnte nicht gegeben werden.")
		end
	end
	local machine = require(machineService :: ModuleScript) :: any
	local ageId = Eggs.highestOpenAge(Dragons.savedProgress(Data.getProfile(player)))
	if not machine.travelToSky(player, ageId) then
		return reply(false, "Freigeschaltet, aber die Reise ging nicht. Geh zum Travel-Schild neben dem Sockel.")
	end
	return reply(true, "Willkommen in der Drachenwelt!")
end

local function sortedEntries(list: any): { any }
	local result = {}
	if type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and type(entry.key) == "string" then
				table.insert(result, entry)
			end
		end
	end
	table.sort(result, function(a, b)
		local ta, tb = tostring(a.tab or ""), tostring(b.tab or "")
		if ta ~= tb then
			return ta < tb
		end
		return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
	end)
	return result
end

-- Never authorize from replicated attributes. The full console and purchase
-- simulation still use their original, independent server-side policy.
local function progressAllowed(player: Player): boolean
	return mode == "live" and os.time() < TEMP_LIVE_PROGRESS_UNTIL
		and typeof(player) == "Instance" and player:IsA("Player")
		and player.Parent == Players and Players:GetPlayerByUserId(player.UserId) == player
end

local progressStats: { [string]: boolean } = {
	coins = true, fossils = true, rebirths = true,
	draws = true, -- current rebirth only, never totalDraws or packsOpened
}

-- Restrict new grants to regular stand species and lab recipes with two
-- ordinary parents. Dinos.byId also contains shop-only species and Godlies.
local standEggs: { [string]: boolean } = {}
local species: { [string]: boolean } = {}
for _, egg in Eggs.list do
	if (egg.kind == "Coins" or egg.kind == "Fossils" or egg.kind == "Special")
		and (egg.currency == "Coins" or egg.currency == "Fossils") then
		standEggs[egg.id] = true
		-- Only actual egg rewards. Dragon variants share the base species' home egg.
		for _, id in egg.pool do species[id] = true end
	end
end
local Hybrids = require(ConfigFolder:WaitForChild("Hybrids") :: ModuleScript)
for _, recipe in Hybrids.list do
	if species[recipe.parents[1]] and species[recipe.parents[2]] then
		species[recipe.id] = true
	end
end

local function editable(dino: any): boolean
	return dino ~= nil and not dino.paid and dino.tradeId == nil and species[dino.dinoId] == true
end

local function progressCommand(player: Player, action: any, key: any, amount: any): boolean
	if action == "completeBiomes" or action == "timeMachine" then
		return key == nil and amount == nil
	elseif action == "coins" or action == "fossils" then
		return key == nil and type(amount) == "number"
	elseif type(key) ~= "string" then
		return false
	elseif action == "setStat" then
		return progressStats[key] == true and type(amount) == "number"
	elseif action == "openEgg" then
		return standEggs[key] == true and amount == 1 -- Triple Open requires a pass
	elseif action == "giveDino" then
		return species[key] == true and type(amount) == "table"
	elseif action == "editDino" then
		local profile = Data.getProfile(player)
		return type(amount) == "table" and profile ~= nil and editable(profile.dinos[key])
	end
	return false
end

local function filterDinosaurs(result: any, profile: any)
	-- ConsoleDinos shares its catalog between callers. Rebuild both arrays
	-- and translate each owned row's species index without touching the cache.
	local visible, owned = {}, {}
	local remap: { [number]: number } = {}
	for index, entry in result.dinos do
		if species[entry.id] then
			table.insert(visible, entry)
			remap[index] = #visible
		end
	end
	for _, row in result.ownedDinos do
		local index = remap[row[2]]
		if index and editable(profile.dinos[row[1]]) then
			local copy = table.clone(row)
			copy[2] = index
			table.insert(owned, copy)
		end
	end
	result.dinos, result.ownedDinos = visible, owned
end

local function privilegedCatalog(player: Player)
	local mon = getMonetization()
	local passes = {}
	for _, pass in sortedEntries(Monetization.gamepasses) do
		local owned = false
		if mon and type(mon.ownsPass) == "function" then
			local ok, result = pcall(mon.ownsPass, player, pass.key)
			owned = ok and result == true
		end
		table.insert(passes, {
			key = pass.key,
			name = tostring(pass.displayName or pass.key),
			description = tostring(pass.description or ""),
			owned = owned,
		})
	end
	local products = {}
	for _, product in sortedEntries(Monetization.products) do
		table.insert(products, {
			key = product.key,
			name = tostring(product.displayName or product.key),
			description = tostring(product.description or ""),
			tab = tostring(product.tab or ""),
		})
	end
	local potions = {}
	local now = os.time()
	for _, tier in (if type(Luck.potionTiers) == "table" then Luck.potionTiers else {}) do
		if type(tier) == "table" and type(tier.id) == "string" then
			local expires = tonumber(Data.getPotionExpiry(player, tier.id)) or 0
			table.insert(potions, {
				id = tier.id,
				multiplier = tier.multiplier,
				secondsLeft = math.max(0, expires - now),
			})
		end
	end
	return passes, products, potions
end

local function catalog(player: Player, compact: boolean, progressOnly: boolean): { [string]: any }
	if not Data.isLoaded(player) then
		return reply(false, "Spielstand lädt noch.")
	end
	local passes, products, potions = {}, {}, {}
	if not progressOnly then
		passes, products, potions = privilegedCatalog(player)
	end
	local stats, eggs = {}, {}
	for _, row in require(ServerScriptService.Server.ConsoleStats).catalog(player) do
		if not progressOnly or progressStats[row.key] then table.insert(stats, row) end
	end
	for _, row in require(ServerScriptService.Server.ConsoleEggs).catalog(player) do
		if not progressOnly or standEggs[row.id] then table.insert(eggs, row) end
	end
	local profile = Data.getProfile(player)
	if not profile then return reply(false, "Spielstand lädt noch.") end
	local completed = 0
	for _, age in Eggs.ageOrder do
		if profile and Eggs.stepOf(profile.ageProgress, age) >= Eggs.BOSS_STEP then
			completed += 1
		end
	end
	local result: {[string]: any} = {
		ok = true,
		progressOnly = progressOnly,
		eggs = eggs,
		stats = stats,
		freeDinoSlots = Data.getFreeSlots(player),
		hasGodlyPreview = not progressOnly,
		hasMeteor = not progressOnly and script.Parent:FindFirstChild("MeteorEventService") ~= nil,
		hasTimeMachine = Machine ~= nil,
		tests = if progressOnly then nil else require(ServerScriptService.Server.ConsoleTests).catalog(player),
		christmas = if progressOnly then nil else require(ServerScriptService.Server.ConsoleChristmas).catalog(),
		requiredRebirths = if Machine then Machine.requiredRebirths else nil,
		rebirths = if profile then profile.rebirth.count else 0,
		completedBiomes = completed,
		totalBiomes = #Eggs.ageOrder,
		isMockStore = Data.isUsingMockStore(),
		teamTest = mode == "teamtest",
		live = mode == "live",
		passes = passes,
		products = products,
		potions = potions,
		coins = Data.getCoins(player),
		fossils = Data.getCurrency(player),
	}
	if not compact then
		for field, value in require(ServerScriptService.Server.ConsoleDinos).catalog(player) do
			result[field] = value
		end
		if progressOnly then filterDinosaurs(result, profile) end
	end
	return result
end

local function doAction(player: Player, action: any, key: any, amount: any, progressOnly: boolean): { [string]: any }
	if not Data.isLoaded(player) then
		return reply(false, "Spielstand lädt noch.")
	end
	if progressOnly and not progressCommand(player, action, key, amount) then
		return reply(false, "Diese Aktion ist nicht verfügbar.")
	end
	if action == "godlyPair" then
		-- Ziel ist immer der Aufrufer. Keine IDs oder Dino-Daten vom Client.
		if key ~= nil or amount ~= nil then
			return reply(false, "Invalid request.")
		end
		local ops = require(ServerScriptService.Server.Data.ProfileOps)
		local revealed: {string} = {}
		local ok, added = Data.update(player, function(profile: any)
			return ops.grantMissingGodlies(profile, os.time(), revealed)
		end)
		if not ok or added == nil then
			return reply(false, "Godly-Dinos konnten nicht hinzugefügt werden.")
		end
		if added == 0 then
			return reply(true, "Du hast bereits beide Godly-Dinos.")
		end
		local result = reply(true, "Aureon und Malgrath sind jetzt in deinem Inventar.")
		result.hatches = revealed
		return result
	end
	if action == "coins" or action == "fossils" or action == "setStat"
		or action == "openEgg" or action == "giveDino" or action == "editDino" then
		if not canChangeProgress(player) or (progressOnly and not progressAllowed(player)) then
			return reply(false, "Beende zuerst Kampf, Handel, Kauf, Schlüpfen oder Zeitreise.")
		end
		if action == "openEgg" then
			return require(ServerScriptService.Server.ConsoleEggs).open(player, key, amount)
		elseif action == "giveDino" then
			return require(ServerScriptService.Server.ConsoleDinos).grant(player, key, amount)
		elseif action == "editDino" then
			return require(ServerScriptService.Server.ConsoleDinos).edit(player, key, amount)
		end
		local stats = require(ServerScriptService.Server.ConsoleStats)
		if action == "setStat" then
			return stats.set(player, key, amount)
		end
		return stats.adjust(player, action, amount)
	elseif action == "pass" or action == "passOff" or action == "product" then
		if type(key) ~= "string" or #key == 0 or #key > 64 then
			return reply(false, "Ungültiger Schlüssel.")
		end
		local mon = getMonetization()
		if mon == nil then
			return reply(false, "MonetizationService fehlt.")
		end
		if action == "passOff" then
			local ok = mon.devRevokePass(player, key)
			return reply(ok == true, if ok then `{key} weggenommen` else `{key}: nur simulierte Pässe lassen sich wegnehmen`)
		end
		local entry = if action == "pass" then Monetization.gamepassByKey[key] else Monetization.productByKey[key]
		if entry == nil then
			return reply(false, `Unbekannt: {key}`)
		end
		local ok = mon.devGrant(player, key)
		return reply(ok == true, if ok then `{entry.displayName or key} gegeben` else `{key}: Gutschrift fehlgeschlagen`)
	elseif action == "potion" then
		if type(key) ~= "string" or #key == 0 or #key > 64 then
			return reply(false, "Ungültiger Trank.")
		end
		local minutes = tonumber(amount)
		if minutes == nil or minutes ~= minutes or minutes <= 0 or minutes > MAX_MINUTES then
			return reply(false, "Ungültige Minuten.")
		end
		local _, err = Data.addPotionTime(player, key, math.floor(minutes * 60))
		if err then
			return reply(false, `Trank: {err}`)
		end
		local mon = getMonetization()
		if mon and type(mon.refreshEffects) == "function" then
			pcall(mon.refreshEffects, player)
		end
		return reply(true, `{key} +{minutes} Min.`)
	end
	if action == "completeBiomes" or action == "timeMachine" or action == "dragonWorld" or action == "reset" then
		if key ~= (if action == "reset" then "RESET" else nil) or amount ~= nil then
			return reply(false, "Ungültige Bestätigung oder Anfrage.")
		end
		if not canChangeProgress(player) or (progressOnly and not progressAllowed(player)) then
			return reply(false, "Beende zuerst Kampf, Handel, Kauf, Schlüpfen oder Zeitreise.")
		end
		if action == "reset" then
			return resetProfile(player)
		end
		if action == "dragonWorld" then
			return enterDragonWorld(player)
		end
		return completeBiomes(player, action == "timeMachine")
	end
	if action == "christmas" then -- 21.12.2026: Weihnachts-Tests (nur mit vollem Zugriff, siehe progressCommand)
		if type(key) ~= "string" or amount ~= nil or not canChangeProgress(player) then
			return reply(false, "Beende zuerst Kampf, Handel, Kauf, Schlüpfen oder Zeitreise.")
		end
		return require(ServerScriptService.Server.ConsoleChristmas).run(player, key, enterDragonWorld)
	end
	if action == "tests" then -- 22.12.2026: Testliste (nur mit vollem Zugriff, siehe progressCommand)
		if type(key) ~= "string" or #key > 48 or amount ~= nil or not canChangeProgress(player) then
			return reply(false, "Beende zuerst Kampf, Handel, Kauf, Schlüpfen oder Zeitreise.")
		end
		return require(ServerScriptService.Server.ConsoleTests).run(player, key, completeBiomes)
	end
	if action == "meteor" then
		local module = script.Parent:FindFirstChild("MeteorEventService")
		if module == nil or not module:IsA("ModuleScript") then
			return reply(false, "MeteorEventService fehlt.")
		end
		local Meteor = (require :: any)(module)
		if type(Meteor.isRunning) == "function" and Meteor.isRunning() then
			return reply(false, "Es läuft schon ein Meteoritenschauer.")
		end
		local started = Meteor.trigger(false)
		return reply(started == true, if started then "Meteoritenschauer startet (10 s Vorwarnung)" else "Meteoritenschauer ist aus (Config).")
	end
	return reply(false, "Unbekannte Aktion.")
end

local function bindRemotes()
	local running: { [Player]: boolean } = {}
	Net.func(SYSTEM, "GetCatalog").OnServerInvoke = function(player: Player, compact: any)
		local progressOnly = not allowed(player)
		if (progressOnly and not progressAllowed(player)) or not Net.rateLimit(player, "DevConsole.GetCatalog", 8) then
			return { ok = false }
		end
		local ok, result = pcall(catalog, player, compact == true, progressOnly)
		if not ok then
			warn(`[DevConsole] GetCatalog: {tostring(result)}`)
			return { ok = false }
		end
		return result
	end
	Net.func(SYSTEM, "Do").OnServerInvoke = function(player: Player, action: any, key: any, amount: any)
		local progressOnly = not allowed(player)
		if (progressOnly and not progressAllowed(player)) or not Net.rateLimit(player, "DevConsole.Do", 8) then
			return reply(false, "Zu schnell.")
		end
		if running[player] then
			return reply(false, "Aktion läuft bereits.")
		end
		running[player] = true
		local ok, result = pcall(doAction, player, action, key, amount, progressOnly)
		running[player] = nil
		if not ok then
			warn(`[DevConsole] {tostring(action)}: {tostring(result)}`)
			return reply(false, "Fehler, siehe Ausgabe.")
		end
		return result
	end
end

-- One expiry timer per live server. No player references survive a departure.
local function expireProgress()
	local remaining = TEMP_LIVE_PROGRESS_UNTIL - os.time()
	if remaining > 0 then
		task.delay(remaining, expireProgress)
		return
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("DevConsoleProgress") then
			player:SetAttribute("DevConsoleProgress", nil)
		end
	end
end

local function enable()
	-- Bind once, before signalling either interface to the first eligible caller.
	local bound = mode ~= "live"
	if bound then
		bindRemotes()
	else
		expireProgress()
	end
	local function mark(player: Player)
		local authorized = allowed(player)
		if player.Parent ~= Players or (not authorized and not progressAllowed(player)) then
			return
		end
		if not bound then
			bindRemotes()
			bound = true
		end
		-- Die Attribute steuern nur die Anzeige. Die Berechtigung prüft immer der Server.
		if authorized then
			player:SetAttribute("DevConsoleMode", mode)
			player:SetAttribute("DevConsole", true)
		else
			player:SetAttribute("DevConsoleProgress", true)
		end
	end
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		task.spawn(mark, player)
	end
end

function DevConsoleService:Init()
	if RunService:IsStudio() then
		mode = "studio"
		enable()
		return
	end
	task.spawn(function()
		if isTeamTest() then
			mode = "teamtest"
			local mon = getMonetization()
			if mon and type(mon.enableDevTest) == "function" then
				mon.enableDevTest()
			end
			print("[DevConsole] Team-Test erkannt: Test-Konsole für Besitzer und Test-Konten an.")
		else
			mode = "live"
		end
		enable()
	end)
end

return DevConsoleService
