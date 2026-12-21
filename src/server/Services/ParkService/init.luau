--!strict
--[[
	ParkService – Dino-Park / Museum (Agent 22).

	Jeder Spieler im Server bekommt beim Beitritt eine eigene Parzelle (Config/Park.luau) und stellt
	dort bis zu Config.Park.slotCount (10) seiner Dinos aus. Andere Spieler können den Park besuchen.

	Neubau 13.12.2026 (Wunsch des Nutzers): grosses Natur-Gehege mit Elektrozaun; man kommt vor dem Tor an
	(Ankunftskreis), wählt am Terminal die ausgestellten Dinos (SetDisplay, ganze Liste) und die Dinos laufen frei
	im Park herum (Client: ParkController/Scenery + Wander). Plätze über slotCount (früher bis "p60") werden beim
	Öffnen geräumt, die Dinos sind dann wieder frei.

	Aufteilung:
	- SERVER: hält die Wahrheit (Spielstand `profile.park.placements`), baut nur die leichte Hülle der
	  Parzelle (PlotBuilder) und sendet kompakte Daten { dinoId, variant, level } je Platz an alle Clients.
	- CLIENT (ParkController): baut aus diesen Daten Sockel, Schilder und Dino-Modelle lokal,
	  nur in der Nähe des Spielers (detail "low", nicht animiert, begrenzte Anzahl).
	  Grund und Zahlen: docs/systeme/Park.md.

	Remotes (System "Park"), Details in docs/systeme/Park.md:
	  Client -> Server: Place(uid, slotKey), Remove(slotKey), SetDisplay({ uid }), Visit(userId), Return()
	  Client -> Server (RemoteFunction): GetState(), GetParkList()
	  Server -> Client: PlotOpened, PlotClosed, SlotChanged, MyState, Location, Result

	Öffentliche Funktionen (für andere Dienste, alle ohne Warten):
	  ParkService.getPlotIndex(player): number?
	  ParkService.isInPark(player): boolean        -- Spieler besucht gerade einen Park (auch den eigenen)
	  ParkService.getParkScore(player): number     -- Summe Raritätswert der ausgestellten Dinos
	  ParkService.getPlacedCount(player): number
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ServerScriptService.Server.Data)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)
local LeaderboardsConfig = require(ReplicatedStorage.Shared.Config.Leaderboards) -- Park-Wert = Bestenliste "Bester Park"
local PlotBuilder = require(script.PlotBuilder) -- baut auch das Gelände (script.Land)
local Teleport = require(script.Teleport)
local Tycoon = require(script.Tycoon) -- Park zum Ausbauen (14.12.2026): Kauf-Felder, Stufen, Kapazität

---------------------------------------------------------------------------
-- Typen und Zustand
---------------------------------------------------------------------------

--- Kurzform für die Übertragung: d = Dino-ID, v = Variante, l = Level, f = fossilisiert (nur wenn true,
--- Fehler-Runde B 07.12.2026: Modell 5 % grösser).
type Entry = { d: string, v: string, l: number, f: boolean? }

type Plot = {
	index: number,
	player: Player,
	userId: number,
	name: string,
	model: Model?,
	--- true, sobald der Spielstand geladen ist und die Clients informiert wurden.
	opened: boolean,
	--- Zähler der Änderungen (Clients ignorieren ältere Meldungen).
	rev: number,
	--- Zuletzt an die Clients gesendeter Stand: Platz-Schlüssel -> Eintrag.
	slots: { [string]: Entry },
	--- Platz-Schlüssel -> uid (nur für den Besitzer).
	uids: { [string]: string },
	score: number,
	count: number,
}

type Location = { plotIndex: number, ownerUserId: number, ownerName: string }

type Snapshot = {
	entries: { [string]: Entry },
	uids: { [string]: string },
	score: number,
	count: number,
	broken: { string },
}

local ParkService = {}

local R: any = {} -- Remotes, in Init angelegt

local plots: { [number]: Plot } = {}
local plotOf: { [Player]: Plot } = {}
--- Wo der Spieler gerade ist (nur wenn in einem Park, sonst nil = Lobby).
local location: { [Player]: Location } = {}
local returnPosition: { [Player]: CFrame } = {}
local travelToken: { [Player]: number } = {}
local syncPending: { [Player]: boolean } = {}

local SYNC_AREAS: { [string]: boolean } = {
	park = true,
	dinos = true,
	trade = true,
	update = true,
	inventory = true,
}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function notify(player: Player, action: string, ok: boolean, message: string, slotKey: string?)
	R.Result:FireClient(player, action, ok, message, slotKey)
end

local ERROR_TEXT: { [string]: string } = {
	notLoaded = "Your save is not loaded yet.",
	notOwned = "You don't own this dino.",
	inTrade = "This dino is in a trade right now.",
	vaultLocked = "This dino is in the vault.",
	limitReached = "Your park is full.",
	invalidArgument = "Invalid request.",
	noPlot = "You don't have a park right now.",
	slotTaken = "This spot is already taken.",
	empty = "There is no dino on this spot.",
	tooMany = "That many dinos don't fit in your park.",
	duplicate = "A dino can only be displayed once.",
}

local function errorText(code: string?): string
	return ERROR_TEXT[code or ""] or "That didn't work."
end

local function displayNameOf(player: Player): string
	local name = player.DisplayName
	if name == "" then
		name = player.Name
	end
	return name
end

--- Ruft `Service.fnName(player)` eines anderen Dienstes auf, falls er schon existiert (sonst false).
local function askService(serviceName: string, fnName: string, player: Player): boolean
	local services = script.Parent
	local module = if services then services:FindFirstChild(serviceName) else nil
	if not module or not module:IsA("ModuleScript") then
		return false
	end
	local ok, service = pcall(require, module)
	if not ok or type(service) ~= "table" then
		return false
	end
	local fn = (service :: any)[fnName]
	if type(fn) ~= "function" then
		return false
	end
	local okCall, result = pcall(fn, player)
	return okCall and result == true
end

--- Text, warum der Spieler gerade nicht reisen darf, oder nil.
local function busyReason(player: Player): string?
	if askService("BattleService", "isInBattle", player) then
		return "You can't switch parks during a battle."
	end
	if askService("TradeService", "isTrading", player) then
		return "You can't switch parks during a trade."
	end
	return nil
end

local function mapsEqual(a: { [string]: string }, b: { [string]: string }): boolean
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Zustand aus dem Spielstand ableiten
---------------------------------------------------------------------------

--- Liest die ausgestellten Dinos aus dem Spielstand (nur lesen). nil = Profil nicht verfügbar.
local function buildSnapshot(player: Player): Snapshot?
	local profile = Data.getProfile(player)
	if not profile then
		return nil
	end
	local snap: Snapshot = { entries = {}, uids = {}, score = 0, count = 0, broken = {} }
	for slotKey, placement in profile.park.placements do
		local slotIndex = ParkConfig.slotIndex(slotKey)
		local dino = profile.dinos[placement.uid]
		if slotIndex ~= nil and slotIndex > Tycoon.capacity(player) then
			-- 14.12.2026: Platz über der Dino-Zahl des Parks (Park zum Ausbauen): räumen, der Dino ist frei
			slotIndex = nil
		end
		if slotIndex == nil then
			-- 13.12.2026: Platz ausserhalb des Parks (früher bis "p60", jetzt slotCount): räumen, der Dino ist frei
			table.insert(snap.broken, slotKey)
			continue
		end
		if dino == nil then
			-- Sollte nie vorkommen (Data räumt den Platz beim Entfernen selbst). Zur Sicherheit heilen.
			table.insert(snap.broken, slotKey)
			continue
		end
		snap.entries[slotKey] = {
			d = dino.dinoId,
			v = dino.variant,
			l = dino.level,
			f = if dino.fossilized == true then true else nil,
		}
		snap.uids[slotKey] = placement.uid
		snap.count += 1
		snap.score += LeaderboardsConfig.parkDinoValue(ParkConfig.getRarityScore(dino.dinoId), dino.variant, dino.level)
	end
	return snap
end

local function healBroken(player: Player, broken: { string })
	for _, slotKey in broken do
		Data.setParkPlacement(player, slotKey, nil)
	end
end

--- Vergleicht den Spielstand mit dem zuletzt gesendeten Stand und sendet nur die Unterschiede.
local function syncPlot(plot: Plot)
	if plotOf[plot.player] ~= plot or not plot.opened then
		return
	end
	local snap = buildSnapshot(plot.player)
	if not snap then
		return
	end
	local old = plot.slots
	local changed: { { key: string, entry: Entry | boolean } } = {}
	for key, entry in snap.entries do
		local o = old[key]
		if o == nil or o.d ~= entry.d or o.v ~= entry.v or o.l ~= entry.l or o.f ~= entry.f then
			table.insert(changed, { key = key, entry = entry })
		end
	end
	for key in old do
		if snap.entries[key] == nil then
			table.insert(changed, { key = key, entry = false })
		end
	end

	plot.slots = snap.entries
	plot.score = snap.score
	plot.count = snap.count
	for _, change in changed do
		plot.rev += 1
		R.SlotChanged:FireAllClients(plot.index, plot.rev, change.key, change.entry)
	end

	if not mapsEqual(plot.uids, snap.uids) then
		plot.uids = snap.uids
		R.MyState:FireClient(plot.player, plot.index, plot.uids, Tycoon.capacity(plot.player))
	end
	if #snap.broken > 0 then
		healBroken(plot.player, snap.broken)
	end
end

--- Sammelt Änderungen kurz und sendet sie dann gebündelt (verhindert Flut bei vielen Änderungen).
local function scheduleSync(player: Player)
	local plot = plotOf[player]
	if not plot or not plot.opened or syncPending[player] then
		return
	end
	syncPending[player] = true
	task.delay(ParkConfig.syncDelay, function()
		syncPending[player] = nil
		local current = plotOf[player]
		if current then
			syncPlot(current)
		end
	end)
end

---------------------------------------------------------------------------
-- Parzellen zuweisen und freigeben
---------------------------------------------------------------------------

local function assignPlot(player: Player): Plot?
	for index = 1, ParkConfig.world.maxPlots do
		if plots[index] == nil then
			local name = displayNameOf(player)
			local okBuild, model = pcall(PlotBuilder.build, index, name, player.UserId)
			if not okBuild then
				warn(`[ParkService] Parzelle {index} konnte nicht gebaut werden: {model}`)
				return nil
			end
			local plot: Plot = {
				index = index,
				player = player,
				userId = player.UserId,
				name = name,
				model = model :: Model,
				opened = false,
				rev = 0,
				slots = {},
				uids = {},
				score = 0,
				count = 0,
			}
			plots[index] = plot
			plotOf[player] = plot
			return plot
		end
	end
	return nil
end

--- Spielstand ist geladen: Park für alle Clients öffnen.
local function openPlot(plot: Plot)
	local snap = buildSnapshot(plot.player)
	if not snap then
		return
	end
	plot.opened = true
	plot.rev = 1
	plot.slots = snap.entries
	plot.uids = snap.uids
	plot.score = snap.score
	plot.count = snap.count
	R.PlotOpened:FireAllClients(plot.index, plot.userId, plot.name, plot.rev, plot.slots)
	R.MyState:FireClient(plot.player, plot.index, plot.uids, Tycoon.capacity(plot.player))
	if plot.model then
		local okT, errT = pcall(Tycoon.open, plot.player, plot.model, plot.index)
		if not okT then
			warn(`[ParkService] Ausbau Parzelle {plot.index}: {errT}`)
		end
	end
	if #snap.broken > 0 then
		healBroken(plot.player, snap.broken)
	end
end

local returnToLobby: (player: Player, force: boolean, message: string?) -> ()

local function releasePlot(player: Player)
	local plot = plotOf[player]
	location[player] = nil
	returnPosition[player] = nil
	travelToken[player] = nil
	syncPending[player] = nil
	if not plot then
		return
	end
	plotOf[player] = nil
	plots[plot.index] = nil
	Tycoon.close(player)
	if plot.opened then
		R.PlotClosed:FireAllClients(plot.index)
	end
	-- Besucher zurück in die Lobby schicken, bevor die Parzelle verschwindet
	local visitors: { Player } = {}
	for other, loc in location do
		if loc.plotIndex == plot.index and other ~= player then
			table.insert(visitors, other)
		end
	end
	for _, visitor in visitors do
		task.spawn(returnToLobby, visitor, true, "The owner left the park.")
	end
	if plot.model then
		plot.model:Destroy()
		plot.model = nil
	end
end

---------------------------------------------------------------------------
-- Besuchen und Zurückkehren
---------------------------------------------------------------------------

--- Versetzt den Charakter und merkt den neuen Ort. Rückgabe: (versetzt, abgelöst durch neueren Auftrag).
local function travel(player: Player, cframe: CFrame, newLocation: Location?): (boolean, boolean)
	local token = (travelToken[player] or 0) + 1
	travelToken[player] = token
	local previous = location[player]
	location[player] = newLocation
	local ok = Teleport.to(player, cframe, function()
		return travelToken[player] == token and player.Parent == Players
	end)
	local superseded = travelToken[player] ~= token
	if not ok and not superseded then
		location[player] = previous
	end
	return ok, superseded
end

returnToLobby = function(player: Player, force: boolean, message: string?)
	if player.Parent ~= Players then
		return
	end
	if location[player] == nil then
		notify(player, "Return", false, "You are already in the lobby.")
		return
	end
	if not force then
		local reason = busyReason(player)
		if reason then
			notify(player, "Return", false, reason)
			return
		end
	end
	-- Eier statt Packs 09.12.2026: Rückweg ins eigene Zeitalter (MapService), sonst LobbySpawn
	Teleport.prepareReturn(player) -- 15.12.2026: zurück ins höchste offene Zeitalter
	local target = Teleport.getLobbyCFrame(returnPosition[player], player)
	local ok, superseded = travel(player, target, nil)
	if ok then
		returnPosition[player] = nil
		R.Location:FireClient(player, "Lobby")
		notify(player, "Return", true, message or "You are back in the lobby.")
	elseif not superseded then
		notify(player, "Return", false, "Traveling is not possible right now.")
	end
end

local function visit(player: Player, targetUserId: any)
	if
		type(targetUserId) ~= "number"
		or targetUserId ~= targetUserId
		or targetUserId % 1 ~= 0
	then
		notify(player, "Visit", false, errorText("invalidArgument"))
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	local plot: Plot? = if target then plotOf[target] else nil
	if not plot or not plot.opened then
		notify(player, "Visit", false, "This park is not open right now.")
		return
	end
	local reason = busyReason(player)
	if reason then
		notify(player, "Visit", false, reason)
		return
	end
	if not Teleport.canTravel(player) then
		notify(player, "Visit", false, "You can't travel right now.")
		return
	end
	-- Position vor dem ersten Besuch merken (Rückweg, falls die Lobby keinen Spawn mit Tag hat)
	if location[player] == nil then
		local here = Teleport.getPosition(player)
		if here then
			returnPosition[player] = here
		end
	end
	local entry = ParkConfig.getEntryCFrame(plot.index) + Vector3.new(0, ParkConfig.visit.teleportHeight, 0)
	local newLocation: Location = { plotIndex = plot.index, ownerUserId = plot.userId, ownerName = plot.name }
	local ok, superseded = travel(player, entry, newLocation)
	if not ok then
		if not superseded then
			notify(player, "Visit", false, "Traveling is not possible right now.")
		end
		return
	end
	-- Der Besitzer ist während der Reise gegangen: gleich zurück
	if plots[plot.index] ~= plot then
		returnToLobby(player, true, "The owner left the park.")
		return
	end
	R.Location:FireClient(player, "Park", plot.userId, plot.name, plot.index)
	notify(player, "Visit", true, string.format(ParkConfig.text.signTitle, plot.name))
	-- 13.12.2026: Ankunft vor dem Tor; nur informativ (Terminal und Rückkehr-Portal stehen am Vorplatz)
end

local function onCharacterAdded(player: Player)
	-- Neuer Charakter (z. B. nach dem Tod) steht wieder in der Lobby
	returnPosition[player] = nil
	travelToken[player] = (travelToken[player] or 0) + 1
	if location[player] then
		location[player] = nil
		R.Location:FireClient(player, "Lobby")
	end
end

---------------------------------------------------------------------------
-- Ausstellen und Entfernen
---------------------------------------------------------------------------

local function handlePlace(player: Player, uid: any, slotKey: any)
	if type(uid) ~= "string" or #uid < 1 or #uid > 64 or ParkConfig.slotIndex(slotKey) == nil then
		notify(player, "Place", false, errorText("invalidArgument"))
		return
	end
	local key = slotKey :: string
	local plot = plotOf[player]
	if not plot or not plot.opened then
		notify(player, "Place", false, errorText("noPlot"), key)
		return
	end
	local profile = Data.getProfile(player)
	if not profile then
		notify(player, "Place", false, errorText("notLoaded"), key)
		return
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		notify(player, "Place", false, errorText("notOwned"), key)
		return
	end
	if dino.tradeId ~= nil then
		notify(player, "Place", false, errorText("inTrade"), key)
		return
	end
	local current = profile.park.placements[key]
	if current and current.uid == uid then
		notify(player, "Place", true, "This dino is already there.", key)
		return
	end
	if current and not ParkConfig.allowReplace then
		notify(player, "Place", false, errorText("slotTaken"), key)
		return
	end
	local ok, code = Data.setParkPlacement(player, key, { uid = uid })
	if not ok then
		notify(player, "Place", false, errorText(code), key)
		return
	end
	scheduleSync(player)
	notify(
		player,
		"Place",
		true,
		`{ParkConfig.getDisplayName(dino.dinoId)} is now in the park.`,
		key
	)
end

local function handleRemove(player: Player, slotKey: any)
	if ParkConfig.slotIndex(slotKey) == nil then
		notify(player, "Remove", false, errorText("invalidArgument"))
		return
	end
	local key = slotKey :: string
	local profile = Data.getProfile(player)
	if not profile then
		notify(player, "Remove", false, errorText("notLoaded"), key)
		return
	end
	if profile.park.placements[key] == nil then
		notify(player, "Remove", false, errorText("empty"), key)
		return
	end
	local ok, code = Data.setParkPlacement(player, key, nil)
	if not ok then
		notify(player, "Remove", false, errorText(code), key)
		return
	end
	scheduleSync(player)
	notify(player, "Remove", true, "The dino is back in your inventory.", key)
end

--[[
	13.12.2026: Ganze Auswahl am Terminal auf einmal setzen (Reihenfolge = Platz 1, 2, ...). Prüft alles vorher:
	Liste, Länge <= slotCount, keine doppelten, alle Dinos gehören dem Spieler und stecken in keinem Handel.
]]
local function handleSetDisplay(player: Player, list: any)
	if type(list) ~= "table" or #list > 64 then
		notify(player, "SetDisplay", false, errorText("invalidArgument"))
		return
	end
	local count = 0
	for _ in list do
		count += 1
	end
	if count ~= #list then
		notify(player, "SetDisplay", false, errorText("invalidArgument"))
		return
	end
	if #list > Tycoon.capacity(player) then
		notify(player, "SetDisplay", false, errorText("tooMany"))
		return
	end
	local plot = plotOf[player]
	if not plot or not plot.opened then
		notify(player, "SetDisplay", false, errorText("noPlot"))
		return
	end
	local profile = Data.getProfile(player)
	if not profile then
		notify(player, "SetDisplay", false, errorText("notLoaded"))
		return
	end
	local seen: { [string]: boolean } = {}
	for _, uid in list do
		if type(uid) ~= "string" or #uid < 1 or #uid > 64 then
			notify(player, "SetDisplay", false, errorText("invalidArgument"))
			return
		end
		if seen[uid] then
			notify(player, "SetDisplay", false, errorText("duplicate"))
			return
		end
		seen[uid] = true
		local dino = profile.dinos[uid]
		if dino == nil then
			notify(player, "SetDisplay", false, errorText("notOwned"))
			return
		end
		if dino.tradeId ~= nil then
			notify(player, "SetDisplay", false, errorText("inTrade"))
			return
		end
	end
	-- Schon genau so? Dann nichts schreiben.
	local same = true
	local placed = 0
	for _ in profile.park.placements do
		placed += 1
	end
	if placed ~= #list then
		same = false
	else
		for i, uid in list do
			local current = profile.park.placements[ParkConfig.slotKey(i)]
			if not current or current.uid ~= uid then
				same = false
				break
			end
		end
	end
	if same then
		notify(player, "SetDisplay", true, "")
		return
	end
	local okClear, clearCode = Data.clearPark(player)
	if not okClear then
		notify(player, "SetDisplay", false, errorText(clearCode))
		return
	end
	for i, uid in list do
		local ok, code = Data.setParkPlacement(player, ParkConfig.slotKey(i), { uid = uid })
		if not ok then
			scheduleSync(player)
			notify(player, "SetDisplay", false, errorText(code))
			return
		end
	end
	scheduleSync(player)
	local text = if #list == 0
		then "Your park is now empty."
		elseif #list == 1 then "1 dino now walks around in your park."
		else `{#list} dinos now walk around in your park.`
	notify(player, "SetDisplay", true, text)
end

---------------------------------------------------------------------------
-- Abfragen
---------------------------------------------------------------------------

local function buildState(player: Player): any
	local list: { any } = {}
	for _, plot in plots do
		if plot.opened then
			table.insert(list, {
				index = plot.index,
				userId = plot.userId,
				name = plot.name,
				rev = plot.rev,
				slots = plot.slots,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.index < b.index
	end)
	local mine = plotOf[player]
	return {
		plots = list,
		slotCount = Tycoon.capacity(player),
		myPlotIndex = if mine then mine.index else nil,
		myPlacements = if mine then mine.uids else {},
	}
end

---------------------------------------------------------------------------
-- Daumen hoch (16.12.2026): nur Besucher, pro Besucher und Park einmal am Tag
-- Spielstand: extra.ParkLikes = { total = n, given = { ["<userId>"] = Tagesnummer } }
---------------------------------------------------------------------------

local function today(): number
	return math.floor(os.time() / 86400)
end

local function likesOf(profile: any): number
	local extra = if type(profile) == "table" then profile.extra else nil
	local likes = if type(extra) == "table" then extra.ParkLikes else nil
	return if type(likes) == "table" then tonumber(likes.total) or 0 else 0
end

local function likedToday(profile: any, ownerUserId: number): boolean
	local extra = if type(profile) == "table" then profile.extra else nil
	local likes = if type(extra) == "table" then extra.ParkLikes else nil
	local given = if type(likes) == "table" then likes.given else nil
	return type(given) == "table" and given[tostring(ownerUserId)] == today()
end

--- Legt extra.ParkLikes an (nur innerhalb von Data.update).
local function likesRecord(profile: any): any
	local likes = profile.extra.ParkLikes
	if type(likes) ~= "table" then
		likes = { total = 0, given = {} }
		profile.extra.ParkLikes = likes
	end
	if type(likes.given) ~= "table" then
		likes.given = {}
	end
	return likes
end

local function handleLike(player: Player, targetUserId: any)
	local here = location[player]
	if type(targetUserId) ~= "number" or not here or here.ownerUserId ~= targetUserId or targetUserId == player.UserId then
		notify(player, "Like", false, "Visit another player's park first.")
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	local mine = Data.getProfile(player)
	if not target or not mine or not Data.getProfile(target) then
		notify(player, "Like", false, "This park is not open right now.")
		return
	end
	if likedToday(mine, targetUserId) then
		notify(player, "Like", false, "You already gave this park a thumbs up today.")
		return
	end
	local ok = Data.update(player, function(profile: any)
		local likes = likesRecord(profile)
		local day = today()
		for key, givenDay in likes.given do
			if givenDay ~= day then
				likes.given[key] = nil
			end
		end
		likes.given[tostring(targetUserId)] = day
	end)
	if not ok then
		notify(player, "Like", false, errorText("notLoaded"))
		return
	end
	local total = 0
	Data.update(target, function(profile: any)
		local likes = likesRecord(profile)
		likes.total = (tonumber(likes.total) or 0) + 1
		total = likes.total
	end)
	notify(player, "Like", true, "Thumbs up given!")
	R.Liked:FireClient(target, displayNameOf(player), total)
end

local function buildParkList(viewer: Player): { any }
	local list: { any } = {}
	local viewerProfile = Data.getProfile(viewer)
	for _, plot in plots do
		if plot.opened then
			local profile = Data.getProfile(plot.player)
			table.insert(list, {
				userId = plot.userId,
				name = plot.name,
				plotIndex = plot.index,
				parkScore = plot.score,
				dinoCount = plot.count,
				rarityScore = if profile then (profile.stats.rarityScore or 0) else 0,
				likes = likesOf(profile),
				likedToday = likedToday(viewerProfile, plot.userId),
				isSelf = plot.player == viewer,
			})
		end
	end
	table.sort(list, function(a, b)
		if a.parkScore ~= b.parkScore then
			return a.parkScore > b.parkScore
		end
		return a.userId < b.userId
	end)
	return list
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

function ParkService.getPlotIndex(player: Player): number?
	local plot = plotOf[player]
	return if plot then plot.index else nil
end

function ParkService.isInPark(player: Player): boolean
	return location[player] ~= nil
end

function ParkService.getParkScore(player: Player): number
	local plot = plotOf[player]
	return if plot then plot.score else 0
end

function ParkService.getPlacedCount(player: Player): number
	local plot = plotOf[player]
	return if plot then plot.count else 0
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if plotOf[player] ~= nil then
		return
	end
	player.CharacterAdded:Connect(function()
		onCharacterAdded(player)
	end)
	local plot = assignPlot(player)
	if not plot then
		warn(`[ParkService] Kein freier Park für {player.Name} (maxPlots = {ParkConfig.world.maxPlots}).`)
		return
	end
	task.spawn(function()
		local profile = Data.waitForProfile(player, 180)
		if profile == nil or plotOf[player] ~= plot or plot.opened then
			return
		end
		openPlot(plot)
	end)
end

function ParkService:Init()
	PlotBuilder.init()
	R.PlotOpened = Net.event("Park", "PlotOpened")
	R.PlotClosed = Net.event("Park", "PlotClosed")
	R.SlotChanged = Net.event("Park", "SlotChanged")
	R.MyState = Net.event("Park", "MyState")
	R.Location = Net.event("Park", "Location")
	R.Result = Net.event("Park", "Result")
	R.Place = Net.event("Park", "Place")
	R.Remove = Net.event("Park", "Remove")
	R.SetDisplay = Net.event("Park", "SetDisplay")
	R.Visit = Net.event("Park", "Visit")
	R.Return = Net.event("Park", "Return")
	R.Like = Net.event("Park", "Like")
	R.Liked = Net.event("Park", "Liked")
	R.GetState = Net.func("Park", "GetState")
	R.GetParkList = Net.func("Park", "GetParkList")
end

function ParkService:Start()
	-- Ausbau gekauft: neue Dino-Zahl an den Besitzer
	Tycoon.setChangedCallback(function(player: Player)
		local plot = plotOf[player]
		if plot and plot.opened then
			R.MyState:FireClient(player, plot.index, plot.uids, Tycoon.capacity(player))
		end
	end)
	if ParkConfig.slotCount > (Data.Config :: any).MaxParkPlacements then
		warn("[ParkService] Config.Park.slotCount ist grösser als Data.Config.MaxParkPlacements – Plätze darüber lassen sich nicht speichern.")
	end
	local limits = ParkConfig.rateLimits

	R.Place.OnServerEvent:Connect(function(player: Player, uid: any, slotKey: any)
		if Net.rateLimit(player, "ParkEdit", limits.edit) then
			handlePlace(player, uid, slotKey)
		end
	end)
	R.Remove.OnServerEvent:Connect(function(player: Player, slotKey: any)
		if Net.rateLimit(player, "ParkEdit", limits.edit) then
			handleRemove(player, slotKey)
		end
	end)
	R.SetDisplay.OnServerEvent:Connect(function(player: Player, list: any)
		if Net.rateLimit(player, "ParkEdit", limits.edit) then
			handleSetDisplay(player, list)
		end
	end)
	R.Visit.OnServerEvent:Connect(function(player: Player, targetUserId: any)
		if Net.rateLimit(player, "ParkTravel", limits.visit) then
			visit(player, targetUserId)
		end
	end)
	R.Like.OnServerEvent:Connect(function(player: Player, targetUserId: any)
		if Net.rateLimit(player, "ParkLike", limits.visit) then
			handleLike(player, targetUserId)
		end
	end)
	R.Return.OnServerEvent:Connect(function(player: Player)
		if Net.rateLimit(player, "ParkTravel", limits.visit) then
			returnToLobby(player, false, nil)
		end
	end)

	-- 14.12.2026 (Wunsch des Nutzers): Durchspringen des Park-Portals in der Lobby reist auf den Ankunftskreis des
	-- eigenen Parks. Teil "ParkTravelTrigger" (MapService LobbyDetail/Portals.parkPortal, Tag ParkTravelTrigger).
	-- Nur aus der Lobby (location nil); Sperrzeit gegen mehrfaches Auslösen durch mehrere Körperteile.
	local TRIGGER_COOLDOWN = 3
	local triggerUntil: { [Player]: number } = {}
	local function hookTrigger(trigger: Instance)
		if not trigger:IsA("BasePart") then
			return
		end
		trigger.Touched:Connect(function(hit: BasePart)
			local character = hit:FindFirstAncestorOfClass("Model")
			local player = if character then Players:GetPlayerFromCharacter(character) else nil
			if player == nil or location[player] ~= nil then
				return
			end
			local now = os.clock()
			if (triggerUntil[player] or 0) > now then
				return
			end
			triggerUntil[player] = now + TRIGGER_COOLDOWN
			task.spawn(visit, player, player.UserId)
		end)
	end
	for _, trigger in CollectionService:GetTagged("ParkTravelTrigger") do
		hookTrigger(trigger)
	end
	CollectionService:GetInstanceAddedSignal("ParkTravelTrigger"):Connect(hookTrigger)
	Players.PlayerRemoving:Connect(function(player: Player)
		triggerUntil[player] = nil
	end)
	R.GetState.OnServerInvoke = function(player: Player): any
		if not Net.rateLimit(player, "ParkState", limits.state) then
			return nil
		end
		return buildState(player)
	end
	R.GetParkList.OnServerInvoke = function(player: Player): any
		if not Net.rateLimit(player, "ParkList", limits.list) then
			return nil
		end
		return buildParkList(player)
	end

	-- Dino verkauft, gehandelt, fusioniert, gelevelt: der Spielstand meldet jede Änderung
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		if SYNC_AREAS[what] then
			scheduleSync(player)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(releasePlot)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

--- 19.12.2026: so viele Dinos passen gerade in den Park (Rebirth-Warnung).
function ParkService.getCapacity(player: Player): number
	return Tycoon.capacity(player)
end

--- 20.12.2026: "+5 Park-Plätze" gekauft (MonetizationService).
function ParkService.capacityChanged(player: Player)
	Tycoon.capacityChanged(player)
end

--- 15.12.2026: Rebirth setzt den Park-Ausbau zurück.
function ParkService.resetTycoon(player: Player)
	Tycoon.reset(player)
end

return ParkService
