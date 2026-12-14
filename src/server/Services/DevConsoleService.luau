--!strict
--[[
	DevConsoleService – Test-Konsole für Spieltester, NUR in Roblox Studio und im Team-Test (13.12.2026, Wunsch des
	Nutzers). Client: src/client/Controllers/DevConsoleController.luau (Knopf "TEST" links, Taste F2).

	Wo sie läuft:
	    Studio (Play, Server & Clients)  RunService:IsStudio() = true: alle Spieler.
	    Team-Test                        Der Server läuft bei Roblox (IsStudio() = false). Erkannt wird er daran, dass
	                                     LogService:GetLogHistoryAsync NUR im Team-Test geht (sonst Fehler). Dort nur
	                                     für den Besitzer des Spiels und TESTER_USER_IDS.
	    Live-Spiel                       nichts: keine Remotes, kein Knopf. Jede Anfrage prüft das nochmals.
	ACHTUNG Team-Test: Der Team-Test-Server benutzt die ECHTEN Spielstände (wie live, kein "_Studio"-Speicher).
	Was die Konsole dort gibt oder zurücksetzt, gilt für den echten Spielstand dieses Kontos.

	Was man sich selber geben kann:
	    coins      Münzen (+/-, Data.addCoins / spendCoins)
	    fossils    Fossilien (+/-, Data.addCurrency / spendCurrency)
	    pass       Gamepass an/aus (z. B. Triple Open, Auto Open, Glück-Pässe; MonetizationService.devGrant /
	               devRevokePass: gilt bis zum Verlassen, wie ein simulierter Kauf)
	    product    Dev-Product geben wie gekauft (Tränke, Boosts, Server-Glück, Fossilien-Pakete, ...;
	               normaler Beleg-Weg, wird im Studio-Spielstand gespeichert)
	    potion     Glückstrank-Zeit einer Stufe (Config/Luck.luau potionTiers) direkt verlängern
	    reset      eigenen Spielstand komplett zurücksetzen (wie ein neuer Spieler), speichern, Spieler wird
	               danach entfernt (Test neu starten bzw. neu beitreten)

	REMOTES (System "DevConsole", nur in Studio)
	    GetCatalog  RemoteFunction  () -> { passes, products, potions, coins, fossils }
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

local SYSTEM = "DevConsole"
local REASON = "devConsole"
--- Grösster Betrag pro Klick (Schutz vor Tippfehlern mit vielen Nullen).
local MAX_AMOUNT = 1e15
--- Längste Trankzeit pro Klick (Minuten).
local MAX_MINUTES = 24 * 60
--- Weitere Konten, die die Konsole im Team-Test bekommen (der Besitzer des Spiels hat sie immer).
--- In Studio (Play) hat sie jeder.
local TESTER_USER_IDS: { number } = {
	5013491927, -- King_G181 (Test-Konto)
}

--- "studio", "teamtest" oder nil (= aus, Live-Spiel).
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
	local ok = pcall(function()
		local userLib: any = User
		return LogService:GetLogHistoryAsync(userLib.fromId(0))
	end)
	return ok
end

--- Spielstand komplett zurücksetzen: Profil durch ein neues ersetzen (wie beim ersten Beitritt), speichern, Spieler
--- entfernen. Alle Dienste vergessen ihn beim Verlassen; beim nächsten Beitritt lädt der neue Spielstand.
local function resetProfile(player: Player): { [string]: any }
	local migrationsModule = ServerScriptService.Server.Data:FindFirstChild("Migrations")
	if migrationsModule == nil or not migrationsModule:IsA("ModuleScript") then
		return { ok = false, message = "Migrations fehlt." }
	end
	local Migrations = (require :: any)(migrationsModule)
	local fresh = Migrations.createDefault(os.time())
	local ok, err = Data.update(player, function(profile: any)
		for key in profile do
			profile[key] = nil
		end
		for key, value in fresh do
			profile[key] = value
		end
	end)
	if not ok then
		return { ok = false, message = `Zurücksetzen: {tostring(err)}` }
	end
	task.spawn(function()
		pcall(Data.saveNow, player)
		task.wait(0.5)
		if player.Parent == Players then
			player:Kick("Spielstand zurückgesetzt. Starte den Test neu (bzw. tritt neu bei).")
		end
	end)
	return { ok = true, message = "Spielstand zurückgesetzt. Du wirst gleich entfernt: Test neu starten." }
end

local function reply(ok: boolean, message: string): { [string]: any }
	return { ok = ok, message = message }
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

local function catalog(player: Player): { [string]: any }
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
	return {
		ok = true,
		passes = passes,
		products = products,
		potions = potions,
		coins = Data.getCoins(player),
		fossils = Data.getCurrency(player),
	}
end

local function readAmount(value: any): number?
	local n = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	n = math.floor(n)
	if n == 0 or math.abs(n) > MAX_AMOUNT then
		return nil
	end
	return n
end

local function doAction(player: Player, action: any, key: any, amount: any): { [string]: any }
	if not Data.isLoaded(player) then
		return reply(false, "Spielstand lädt noch.")
	end
	if action == "coins" then
		local n = readAmount(amount)
		if n == nil then
			return reply(false, "Ungültiger Betrag.")
		end
		if n > 0 then
			local _, err = Data.addCoins(player, n, REASON)
			if err then
				return reply(false, `Münzen: {err}`)
			end
			return reply(true, `+{n} Münzen`)
		end
		local have = Data.getCoins(player)
		local ok, err = Data.spendCoins(player, math.min(-n, have), REASON)
		return reply(ok == true, if ok then `{n} Münzen` else `Münzen: {tostring(err)}`)
	elseif action == "fossils" then
		local n = readAmount(amount)
		if n == nil then
			return reply(false, "Ungültiger Betrag.")
		end
		if n > 0 then
			local ok, err = Data.addCurrency(player, n, REASON)
			return reply(ok == true, if ok then `+{n} Fossilien` else `Fossilien: {tostring(err)}`)
		end
		local have = Data.getCurrency(player)
		local ok, err = Data.spendCurrency(player, math.min(-n, have))
		return reply(ok == true, if ok then `{n} Fossilien` else `Fossilien: {tostring(err)}`)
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
	if action == "reset" then
		return resetProfile(player)
	end
	return reply(false, "Unbekannte Aktion.")
end

local function enable()
	Net.func(SYSTEM, "GetCatalog").OnServerInvoke = function(player: Player)
		if not allowed(player) or not Net.rateLimit(player, "DevConsole.GetCatalog", 4) then
			return { ok = false }
		end
		local ok, result = pcall(catalog, player)
		if not ok then
			warn(`[DevConsole] GetCatalog: {tostring(result)}`)
			return { ok = false }
		end
		return result
	end
	Net.func(SYSTEM, "Do").OnServerInvoke = function(player: Player, action: any, key: any, amount: any)
		if not allowed(player) or not Net.rateLimit(player, "DevConsole.Do", 8) then
			return reply(false, "Zu schnell.")
		end
		local ok, result = pcall(doAction, player, action, key, amount)
		if not ok then
			warn(`[DevConsole] {tostring(action)}: {tostring(result)}`)
			return reply(false, "Fehler, siehe Ausgabe.")
		end
		return result
	end
	-- Der Client zeigt den Knopf nur, wenn dieses Attribut gesetzt ist.
	local function mark(player: Player)
		if allowed(player) then
			player:SetAttribute("DevConsole", true)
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
			enable()
			print("[DevConsole] Team-Test erkannt: Test-Konsole für Besitzer und Test-Konten an.")
		end
	end)
end

return DevConsoleService
