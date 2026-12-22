--!strict
--[[
	MenuController/State.luau – gemeinsamer Client-Zustand der Menüs (Agent 28).

	Der Client zeigt nur an: alle Werte kommen vom Server (Remotes aus docs/systeme/*.md). Dieses Modul holt sie beim
	Start (mit Wiederholung, falls ein Dienst noch nicht bereit ist), hört auf die Update-Ereignisse und meldet
	Änderungen an die Fenster.

	Schlüssel (State.get / State.on):
	    inventory     Schnappschuss von Inventory.GetInventory / Inventory.Update (dinos, slots, used, free, full, currency ...)
	    coins         Münzen (Hauptwährung, 08.12.2026): Zahl aus Inventory.Coins und dem Inventar-Schnappschuss.
	                  Nur Anzeige, der Server entscheidet. State.getCoins() -> (Menge, Name)
	    coinsDelta    { coins, delta, reason } bei jeder Gutschrift/Ausgabe (reason "sell", "battle", "pet", "rebirth" ...)
	    team          { uid, ... } in Kampf-Reihenfolge (Battle.GetState / Battle.SetTeam)
	    teamStatus    { ok = boolean, code = string?, message = string? }
	    companions    { slots, maxSlots, uids, luckBonus = 0, coinsPerSecond, petIncome, earning, tickSeconds, ... } (Companion.State)
	    luck          Glück-Aufschlüsselung (Draw.GetLuck / Draw.LuckUpdate)
	    monetization  status von Monetization.GetStatus / StatusChanged
	    season        state von SeasonPass.GetState / State
	    rebirth       RebirthState von Rebirth.GetState / Rebirth.State (07.12.2026, docs/systeme/Rebirth.md)
	    boosts        Server-Boosts (Shop-Ausbau 08.12.2026): Monetization.Boosts / GetBoosts / status.boosts
	                  { serverTime, serverLuck, afterglow, serverMultiplier, serverSource, serverExpiresAt, nuke }
	    settings      Einstellungen dieser Sitzung (siehe DEFAULT_SETTINGS), nicht gespeichert

	    State.get("inventory")                       -- aktueller Wert oder nil
	    local off = State.on("inventory", function(value) ... end)   -- Rückgabe: Abmelden
	    State.getDino(uid)                           -- Dino aus dem Inventar-Schnappschuss
]]

local Remotes = require(script.Parent.Remotes)
local Util = require(script.Parent.Util)
local Dragons = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons")) :: any
local localPlayer = game:GetService("Players").LocalPlayer

local State = {}

---------------------------------------------------------------------------
-- Offene Werte
---------------------------------------------------------------------------
local SETTINGS = {
	--- Wie oft und in welchem Abstand (s) die Startabfragen wiederholt werden, falls ein Dienst noch nicht antwortet.
	initialAttempts = 6,
	initialRetrySeconds = 4,
	--- Wartezeit (s) nach einem Inventar-Update, bevor die Team-Liste bei Abweichung neu geholt wird.
	teamRefreshDelay = 0.6,
	--- Mindestabstand (s) zwischen zwei Anfragen derselben Art (Server begrenzt die Anfragen).
	minRefreshGap = 1.2,
}

--- Standard-Einstellungen. 20.12.2026: gespeichert über Controllers/SettingsSaveController.
--- Lautstärke (Fehler-Runde C): "masterVolume", "musicVolume", "sfxVolume" (0..1) fehlen hier absichtlich.
--- Solange der Spieler nichts einstellt, gilt Config/Sounds.defaultVolume (SoundController liest beides).
local DEFAULT_SETTINGS = {
	notifications = true,
	preview3D = true,
	showOwnCompanions = true,
	showOtherCompanions = true,
	christmasOutfits = true, -- 21.12.2026: Weihnachts-Schmuck an allen Dinos
	menuScale = 1,
	victoryAnimation = "", -- "" = unbekannt (Server-Standard)
	tooltips = false, -- 12.12.2026: Tooltips aus (Kit.Settings.tooltips)
}

local values: { [string]: any } = {}
local signals: { [string]: Util.Signal } = {}
local dinoIndex: { [string]: any } = {}
local parkIndex: { [string]: any } = {} -- 21.12.2026: Ausstellungsstücke im Park (nicht im Inventar)
local lastRefresh: { [string]: number } = {}

local function signalFor(key: string): Util.Signal
	local existing = signals[key]
	if existing then
		return existing
	end
	local created = Util.signal()
	signals[key] = created
	return created
end

--- Aktueller Wert (oder nil).
function State.get(key: string): any
	return values[key]
end

--- Wert setzen und alle Hörer benachrichtigen.
function State.set(key: string, value: any)
	values[key] = value
	signalFor(key).fire(value)
end

--- Meldet sich für Änderungen an. Rückgabe: Funktion zum Abmelden.
function State.on(key: string, handler: (value: any) -> ()): () -> ()
	return signalFor(key).connect(handler)
end

---------------------------------------------------------------------------
-- Inventar
---------------------------------------------------------------------------

--- Dino aus dem letzten Inventar-Schnappschuss.
function State.getDino(uid: string): any?
	return dinoIndex[uid]
end

--- Alle Dinos des letzten Schnappschusses (Liste; leer, solange nichts da ist).
function State.getDinos(): { any }
	local inventory = values.inventory
	if type(inventory) == "table" and type(inventory.dinos) == "table" then
		return inventory.dinos
	end
	return {}
end

--- 22.12.2026 (Wunsch des Nutzers): gehört der Dino in die Welt, in der der Spieler gerade ist? Drachenwelt: nur Drachen,
--- sonst nur Dinos. Inventar und Team-Auswahl zeigen nur diese; Handel, Park und Fusion nehmen weiter getDinos.
function State.inWorld(dino: any): boolean
	return type(dino) == "table" and Dragons.isDragon(dino.dinoId) == Dragons.isActive(localPlayer)
end

function State.getWorldDinos(): { any }
	local list = {}
	for _, dino in State.getDinos() do
		if State.inWorld(dino) then
			table.insert(list, dino)
		end
	end
	return list
end

--- Wort für die Tiere der Welt: "dragons" oder "dinos".
function State.worldNoun(): string
	return if Dragons.isActive(localPlayer) then "dragons" else "dinos"
end

--- 21.12.2026: Ausstellungsstücke im eigenen Park (seit einem Rebirth nur noch dort). Sie fehlen in getDino/getDinos.
function State.getParkDino(uid: string): any?
	return parkIndex[uid]
end

function State.getParkDinos(): { any }
	local inventory = values.inventory
	if type(inventory) == "table" and type(inventory.parkDinos) == "table" then
		return inventory.parkDinos
	end
	return {}
end

--- Zweitwährung: (Menge, Name).
function State.getCurrency(): (number, string)
	local inventory = values.inventory
	if type(inventory) == "table" then
		return tonumber(inventory.currency) or 0, tostring(inventory.currencyName or "Fossils")
	end
	return 0, "Fossils"
end

--- Münzen-Wirtschaft 08.12.2026: Münzen (Menge, Name).
local coinsName = "Coins"
function State.getCoins(): (number, string)
	local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
	return tonumber(values.coins) or 0, Dragons.coinName(game:GetService("Players").LocalPlayer, coinsName)
end

--- Übernimmt einen Münzstand vom Server (Inventory.Coins oder Schnappschuss). "coins" (Zahl) meldet nur echte
--- Änderungen; "coinsDelta" ({ coins, delta, reason }) jede Gutschrift/Ausgabe (für schwebende Zahlen).
local function applyCoins(payload: any)
	if type(payload) ~= "table" or type(payload.coins) ~= "number" or payload.coins ~= payload.coins then
		return
	end
	if type(payload.coinsName) == "string" then
		coinsName = payload.coinsName
	end
	local delta = tonumber(payload.delta) or 0
	if values.coins ~= payload.coins then
		State.set("coins", payload.coins)
	end
	if delta ~= 0 then
		State.set("coinsDelta", {
			coins = payload.coins,
			delta = delta,
			reason = if type(payload.reason) == "string" then payload.reason else "sync",
		})
	end
end
State.applyCoins = applyCoins

local teamRefreshQueued = false

local function setInventory(snapshot: any)
	if type(snapshot) ~= "table" or type(snapshot.dinos) ~= "table" then
		return
	end
	table.clear(dinoIndex)
	for _, dino in snapshot.dinos do
		if type(dino) == "table" and type(dino.uid) == "string" then
			dinoIndex[dino.uid] = dino
		end
	end
	table.clear(parkIndex)
	for _, dino in if type(snapshot.parkDinos) == "table" then snapshot.parkDinos else {} do
		if type(dino) == "table" and type(dino.uid) == "string" then
			parkIndex[dino.uid] = dino
		end
	end
	State.set("inventory", snapshot)
	-- Münzen-Wirtschaft 08.12.2026: der Schnappschuss bringt den Münzstand mit
	if type(snapshot.coins) == "number" then
		applyCoins({ coins = snapshot.coins, delta = 0, reason = "sync", coinsName = snapshot.coinsName })
	end

	-- Team-Liste nur neu holen, wenn der Schnappschuss etwas anderes sagt als unsere Liste.
	local team: { string } = values.team or {}
	local stale = false
	local flagged = 0
	for uid, dino in dinoIndex do
		if dino.inTeam then
			flagged += 1
			if not table.find(team, uid) then
				stale = true
			end
		end
	end
	if flagged ~= #team then
		stale = true
	end
	if stale and not teamRefreshQueued then
		teamRefreshQueued = true
		task.delay(SETTINGS.teamRefreshDelay, function()
			teamRefreshQueued = false
			State.refreshTeam()
		end)
	end
end

local function gapOk(key: string): boolean
	local now = os.clock()
	local last = lastRefresh[key]
	if last ~= nil and now - last < SETTINGS.minRefreshGap then
		return false
	end
	lastRefresh[key] = now
	return true
end

--- Inventar neu holen (Antwort kommt über State.on("inventory")). Blockiert, darum in task.spawn aufrufen.
function State.refreshInventory(): boolean
	if not gapOk("inventory") then
		return false
	end
	local ok, snapshot = Remotes.invoke("Inventory", "GetInventory")
	if ok and type(snapshot) == "table" and snapshot.dinos ~= nil then
		setInventory(snapshot)
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- Team, Pets, Glück, Käufe, Saison
---------------------------------------------------------------------------

local function applyTeam(response: any)
	if type(response) ~= "table" then
		return
	end
	local team = response.team
	if type(team) == "table" then
		local list: { string } = {}
		for _, uid in team do
			if type(uid) == "string" then
				table.insert(list, uid)
			end
		end
		State.set("team", list)
	end
	if response.teamOk ~= nil then
		State.set("teamStatus", { ok = response.teamOk == true, code = response.teamCode, message = response.teamMessage })
	end
end
State.applyTeam = applyTeam

--- Team neu holen (Battle.GetState).
function State.refreshTeam(): boolean
	if not gapOk("team") then
		return false
	end
	local ok, response = Remotes.invoke("Battle", "GetState")
	if ok and type(response) == "table" and response.ok ~= false then
		applyTeam(response)
		return true
	end
	return false
end

function State.refreshCompanions(): boolean
	if not gapOk("companions") then
		return false
	end
	local ok, response = Remotes.invoke("Companion", "GetState")
	if ok and type(response) == "table" then
		State.set("companions", response)
		return true
	end
	return false
end

function State.refreshLuck(): boolean
	if not gapOk("luck") then
		return false
	end
	local ok, response = Remotes.invoke("Draw", "GetLuck")
	if ok and type(response) == "table" and response.total ~= nil then
		State.set("luck", response)
		return true
	end
	return false
end

local function applyMonetization(response: any)
	if type(response) ~= "table" then
		return
	end
	local status = response.status
	if type(status) ~= "table" then
		status = response
	end
	if type(status.gamepasses) == "table" or type(status.products) == "table" then
		State.set("monetization", status)
		-- Shop-Ausbau 08.12.2026: der Status bringt die Server-Boosts mit (Server-Glück, Meteor)
		if type(status.boosts) == "table" then
			State.set("boosts", status.boosts)
		end
	end
end

function State.refreshMonetization(): boolean
	if not gapOk("monetization") then
		return false
	end
	local ok, response = Remotes.invoke("Monetization", "GetStatus")
	if ok and type(response) == "table" then
		applyMonetization(response)
		return values.monetization ~= nil
	end
	return false
end

--- Shop-Ausbau 08.12.2026: Server-Boosts (Monetization.Boosts / GetBoosts). Direkt oder als { boosts = ... }.
--- Nur Tabellen mit mindestens einem bekannten Feld gelten (fehlt der Server-Teil: nichts).
local function applyBoosts(response: any)
	if type(response) ~= "table" then
		return
	end
	local boosts = response.boosts
	if type(boosts) ~= "table" then
		boosts = response
	end
	if boosts.serverLuck ~= nil or boosts.nuke ~= nil or boosts.afterglow ~= nil or boosts.serverMultiplier ~= nil then
		State.set("boosts", boosts)
	end
end
State.applyBoosts = applyBoosts

function State.refreshBoosts(): boolean
	if not gapOk("boosts") then
		return false
	end
	local ok, response = Remotes.invoke("Monetization", "GetBoosts")
	if ok and type(response) == "table" then
		applyBoosts(response)
		return values.boosts ~= nil
	end
	return false
end

local function applySeason(response: any)
	if type(response) ~= "table" then
		return
	end
	local state = response.state
	if type(state) ~= "table" then
		state = response
	end
	if type(state.tiers) == "table" then
		State.set("season", state)
	end
end

function State.refreshSeason(): boolean
	if not gapOk("season") then
		return false
	end
	local ok, response = Remotes.invoke("SeasonPass", "GetState")
	if ok and type(response) == "table" then
		applySeason(response)
		return values.season ~= nil
	end
	return false
end

--- Rebirth (07.12.2026): RebirthState direkt oder als { state = ... }. Nur Tabellen mit `count` gelten.
local function applyRebirth(response: any)
	if type(response) ~= "table" then
		return
	end
	local state = response.state
	if type(state) ~= "table" then
		state = response
	end
	if type(state.count) == "number" or state.loaded ~= nil then
		State.set("rebirth", state)
	end
end
State.applyRebirth = applyRebirth

function State.refreshRebirth(): boolean
	if not gapOk("rebirth") then
		return false
	end
	local ok, response = Remotes.invoke("Rebirth", "GetState")
	if ok and type(response) == "table" then
		applyRebirth(response)
		return values.rebirth ~= nil
	end
	return false
end

---------------------------------------------------------------------------
-- Einstellungen dieser Sitzung
---------------------------------------------------------------------------

values.settings = table.clone(DEFAULT_SETTINGS)

--- Einstellung lesen (Standard, falls unbekannt).
function State.getSetting(key: string): any
	local settings = values.settings
	return settings[key]
end

--- Einstellung setzen und melden.
function State.setSetting(key: string, value: any)
	local settings = table.clone(values.settings)
	settings[key] = value
	State.set("settings", settings)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

local started = false

local function retry(label: string, attempt: () -> boolean)
	task.spawn(function()
		for index = 1, SETTINGS.initialAttempts do
			local ok, success = pcall(attempt)
			if ok and success then
				return
			end
			if not ok then
				warn(`[Menü] Startabfrage {label} Fehler: {success}`)
			end
			task.wait(SETTINGS.initialRetrySeconds * index)
		end
	end)
end

--- Hört auf alle Update-Ereignisse und holt die Startwerte. Mehrfacher Aufruf ist harmlos.
function State.start()
	if started then
		return
	end
	started = true

	Remotes.listen("Inventory", "Update", function(snapshot: any)
		setInventory(snapshot)
	end)
	Remotes.listen("Inventory", "Coins", applyCoins) -- Münzen-Wirtschaft 08.12.2026
	-- 22.12.2026: Weltwechsel bei offenem Fenster: sofort neu zeigen, dann den neuen Stand (Team der Welt) holen
	local inDragonWorld = Dragons.isActive(localPlayer)
	localPlayer:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(function()
		if Dragons.isActive(localPlayer) == inDragonWorld then
			return
		end
		inDragonWorld = not inDragonWorld
		if values.inventory ~= nil then
			State.set("inventory", values.inventory)
		end
		lastRefresh.inventory = nil
		State.refreshInventory()
	end)
	Remotes.listen("Companion", "State", function(state: any)
		if type(state) == "table" then
			State.set("companions", state)
		end
	end)
	Remotes.listen("Draw", "LuckUpdate", function(breakdown: any)
		if type(breakdown) == "table" and breakdown.total ~= nil then
			State.set("luck", breakdown)
		end
	end)
	Remotes.listen("Monetization", "StatusChanged", applyMonetization)
	Remotes.listen("SeasonPass", "State", applySeason)
	Remotes.listen("Rebirth", "State", applyRebirth)
	Remotes.listen("Monetization", "Boosts", applyBoosts) -- Shop-Ausbau 08.12.2026

	retry("Inventar", function()
		lastRefresh.inventory = nil
		return State.refreshInventory()
	end)
	retry("Team", function()
		lastRefresh.team = nil
		return State.refreshTeam()
	end)
	retry("Pets", function()
		lastRefresh.companions = nil
		return State.refreshCompanions()
	end)
	retry("Glück", function()
		lastRefresh.luck = nil
		return State.refreshLuck()
	end)
	retry("Käufe", function()
		lastRefresh.monetization = nil
		return State.refreshMonetization()
	end)
	retry("Season Pass", function()
		lastRefresh.season = nil
		return State.refreshSeason()
	end)
	retry("Rebirth", function()
		lastRefresh.rebirth = nil
		return State.refreshRebirth()
	end)
	-- Shop-Ausbau 08.12.2026: Server-Boosts (kommen meist schon mit GetStatus; hier nur einmal nachfragen)
	task.spawn(function()
		local ok, err = pcall(State.refreshBoosts)
		if not ok then
			warn(`[Menü] Startabfrage Boosts Fehler: {err}`)
		end
	end)
end

return State
