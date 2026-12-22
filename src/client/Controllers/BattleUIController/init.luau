--!strict
--[[
	BattleUIController – Kampf-UI auf dem Client (Agent 26). Doku: docs/systeme/Battle.md (Teil "Client").

	VERTRAG (mit Punkt aufrufen)
	    BattleUIController.open(mode?)   Fenster "Kampf" (Kampf-Lobby). mode = "Ranked"/"Friend"/"Raid"
	                                     oder ein Schlüssel aus Config.Battle.modes. Läuft ein Kampf,
	                                     ist schon die Kampf-Ansicht offen: dann passiert nichts.
	    BattleUIController.close()       schliesst die Kampf-Lobby. Die Kampf-Ansicht bleibt bis zum Ende
	                                     des Kampfes (verlassen nur über "Aufgeben").
	    BattleUIController.isOpen()      true, solange Lobby oder Kampf-Ansicht sichtbar sind.
	    BattleUIController.openTrainer(age?)  Eier statt Packs 09.12.2026: Kampf-Lobby auf dem Reiter "Trainer"
	                                     (4 Kämpfe des Zeitalters; ohne age = Attribut Age bzw. höchstes offenes).
	                                     "Kämpfen" sendet Battle.StartTrainer(age, step); Fehler kommen als
	                                     Battle.Notice. Ergebnis "Nochmal" nach einem Trainer-Kampf (mode
	                                     "Trainer") öffnet wieder diesen Reiter (kein Matchmaking).
	Öffnen in der Welt: LobbyController.onZone("Battle", …) (Agent 27, verzögert, pcall).
	Vor dem Öffnen: MenuController.closeAll() (Agent 28, verzögert, pcall).

	TEILE
	    Lobby.luau      Fenster "Kampf": Modus, Team, Warte-Status, Siegesanimation
	    Arena.luau      3D-Arena mit den Dino-Modellen (DinoBuilder), Kamera, Effekte
	    Hud.luau        Leisten, Team-Reihenfolge, Schadenszahlen, Banner, Block/Super/Aufgeben
	    ComboView.luau  tippbare Kreise (Zeiten genau nach Shared.Battle.Rules)
	    Results.luau    Ergebnisbildschirm mit Belohnungen
	    Flow.luau       Ladebildschirm "Suche Gegner" und VS-Bildschirm (P2-UI Kampf 09.12.2026, UIStyle/Kit)
	    Portrait.luau   kleines Dino-Bild (ViewportFrame) für Reserve und Fähigkeits-Leiste
	    Anim.luau       Shared.Animations (Agent 34), verzögert mit pcall
	    Settings.luau   alle offenen Anzeige-Werte und Texte
	    Util.luau       private UI-Helfer (bis UI/Kit.luau von Agent 28 da ist)

	NETZWERK (nur über Shared.Net, Namen aus Shared.Battle.Events)
	    Server -> Client: Battle.Started, Events, Ended, QueueState, Notice, InviteReceived, InviteClosed,
	                      RaidLobby; Inventory.Update (Team-Namen); Matchmaking-Zustand (falls vorhanden)
	    Client -> Server: Battle.Tap(battleId, patternId, circleIndex, Rules.now()),
	                      Battle.Block(battleId, Rules.now()), Battle.Super(battleId), Battle.Forfeit(battleId)
	    RemoteFunctions:  Battle.GetState, SetTeam, JoinQueue, LeaveQueue, InviteFriend, RespondInvite,
	                      CancelInvite, JoinRaid, LeaveRaid, SetVictoryAnimation; Inventory.GetInventory;
	                      Matchmaking.Join/Leave (Namen in Settings.matchmaking, Ausweichen auf Battle)
	Der Client zeigt nur an. Bewertung, Schaden, Ergebnis und Belohnung entscheidet der Server.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Settings = require(script:WaitForChild("Settings") :: ModuleScript)
local Util = require(script:WaitForChild("Util") :: ModuleScript)
local Showdown = require(script:WaitForChild("Showdown") :: ModuleScript)
local Rivals = require(script:WaitForChild("Rivals") :: ModuleScript)
local Arena = require(script:WaitForChild("Arena") :: ModuleScript)
local Hud = require(script:WaitForChild("Hud") :: ModuleScript)
local ComboView = require(script:WaitForChild("ComboView") :: ModuleScript)
local Lobby = require(script:WaitForChild("Lobby") :: ModuleScript)
local Results = require(script:WaitForChild("Results") :: ModuleScript)
local Flow = require(script:WaitForChild("Flow") :: ModuleScript)
-- Angriffsanimationen 11.12.2026: Treffer-Anzeige auf den Einschlag der Animation legen
local Strikes = require(script:WaitForChild("Strikes") :: ModuleScript)
-- 13.12.2026: Kampf-Training im ersten Kampf (Battle.Started coach = true)
local Coach = require(script:WaitForChild("Coach") :: ModuleScript) :: any

local Net = Util.loadShared("Net")
local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local Events = BattleShared.Events
local Config = Util.Config
local BattleConfig = Config.Battle

local SYSTEM: string = Events.System
local R = Events.Remote
local RF = Events.RemoteFunction
local ET = Events.Type
local HK = Events.HitKind
local HF = Events.HitFlag
local BC = Events.BlockCode
local ST = Events.Status

local C = Settings.colors
local T = Settings.texts
local MM = Settings.matchmaking

local LocalPlayer = Players.LocalPlayer

local ACTION_TAP = "BattleUI_Tap"
local ACTION_BLOCK = "BattleUI_Block"
local ACTION_SUPER = "BattleUI_Super"

local BattleUIController = {}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local lobbyGui: ScreenGui? = nil
local viewGui: ScreenGui? = nil
local popupGui: ScreenGui? = nil
local lobby: any = nil
local toastFrame: Frame? = nil
local invitePopup: any = nil

--- Laufende Kampf-Ansicht (nil = keine).
local view: any = nil

local lobbyState = {
	team = {} :: { string },
	teamOk = false,
	teamMessage = "",
	searching = false,
	searchSince = nil :: number?,
	searchMode = nil :: string?,
	--- "Battle" oder "Matchmaking": über welches System gewartet wird.
	queueVia = nil :: string?,
	raid = nil :: any,
	outgoingInvite = nil :: any,
	victoryAnimation = nil :: string?,
}
local lastMode = "Trainer" -- Eier statt Packs 09.12.2026: erster Reiter (vorher "Ranked1v1")
local busy = false
--- Eier statt Packs 09.12.2026: Zeitpunkt des letzten Battle.StartTrainer (gegen Doppelklicks).
local trainerSentAt = -math.huge

local inventoryByUid: { [string]: any } = {}
local inventoryList: { any } = {}
local inventoryConnected = false
local matchmakingConnected = false
local refreshQueued = false

--- Offene Herausforderungen an diesen Spieler: fromUserId -> { fromName, expiresAt }.
local incomingInvites: { [number]: any } = {}
local declinedFrom: { [number]: boolean } = {}

local controlsDisabled = false
local actionsBound = false
local warnedHandlers: { [number]: boolean } = {}

---------------------------------------------------------------------------
-- Andere Controller (verzögert, pcall)
---------------------------------------------------------------------------

local function getController(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- Ruft Controller.fn(...) auf, falls es ihn und die Funktion gibt. Rückgabe: (aufgerufen, Ergebnis).
local function callController(name: string, fnName: string, ...: any): (boolean, any)
	local controller = getController(name)
	if controller == nil then
		return false, nil
	end
	local fn = controller[fnName]
	if type(fn) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn(`[BattleUI] {name}.{fnName} fehlgeschlagen: {tostring(result)}`)
		return false, nil
	end
	return true, result
end

--- Zuschauen 10.12.2026: true, solange Ereignisse eines fremden Kampfs laufen (dann keine Kampf-Sounds).
local spectating = false

--- Sound über den SoundController (src/shared/Config/Sounds.luau). Fehlt er oder ist der Platz leer: still.
local function playSound(key: string, opts: any?)
	if spectating then
		return
	end
	callController("SoundController", "play", key, opts)
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

local remoteCache: { [string]: any } = {}

--- Battle-RemoteEvent über Shared.Net (wartet beim ersten Mal, bis der Server es angelegt hat).
local function battleEvent(name: string): RemoteEvent?
	local key = "E:" .. name
	local cached = remoteCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, remote = pcall(Net.event, SYSTEM, name)
	if ok and remote ~= nil then
		remoteCache[key] = remote
		return remote
	end
	warn(`[BattleUI] Remote Battle.{name} fehlt.`)
	return nil
end

local function battleFunc(name: string): RemoteFunction?
	local key = "F:" .. name
	local cached = remoteCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, remote = pcall(Net.func, SYSTEM, name)
	if ok and remote ~= nil then
		remoteCache[key] = remote
		return remote
	end
	warn(`[BattleUI] Remote Battle.{name} fehlt.`)
	return nil
end

--[[
	Sucht ein Remote eines ANDEREN Systems, ohne zu warten (es kann fehlen, z. B. Matchmaking noch
	nicht gebaut). Nur der Nachschlag im Ordner ist direkt; das Remote selbst kommt über Shared.Net.
]]
local function findRemote(system: string, names: { string }, className: string): any
	local root = ReplicatedStorage:FindFirstChild("Remotes")
	local folder = if root ~= nil then root:FindFirstChild(system) else nil
	if folder == nil then
		return nil
	end
	for _, name in names do
		local child = folder:FindFirstChild(name)
		if child ~= nil and child.ClassName == className then
			local getter = if className == "RemoteFunction" then Net.func else Net.event
			local ok, remote = pcall(getter, system, name)
			if ok and remote ~= nil then
				return remote
			end
		end
	end
	return nil
end

--- RemoteFunction aufrufen. Antwort immer eine Tabelle { ok, code?, message?, … }.
local function invoke(remote: RemoteFunction?, ...: any): { [string]: any }
	if remote == nil then
		return { ok = false, code = "unavailable", message = T.notAvailable }
	end
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	if not ok or type(result) ~= "table" then
		return { ok = false, code = "error", message = T.notAvailable }
	end
	return result
end

local function fire(name: string, ...: any)
	local remote = battleEvent(name)
	if remote ~= nil then
		remote:FireServer(...)
	end
end

---------------------------------------------------------------------------
-- Bildschirm-Ebenen, Hinweise, Einladung
---------------------------------------------------------------------------

local function makeGui(name: string, order: number): ScreenGui
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild(name)
	if existing ~= nil then
		existing:Destroy()
	end
	return Util.create("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order,
		Parent = playerGui,
	})
end

local function toast(text: any, color: Color3?)
	local frame = toastFrame
	if frame == nil or type(text) ~= "string" or text == "" then
		return
	end
	-- Gleicher Meldungsstapel wie beim Freischalten und in den Menüs.
	local kit = Util.getKit()
	if kit and type(kit.toast) == "function" then
		local kind = if color == C.bad then "error" elseif color == C.warn then "warning"
			elseif color == C.good then "success" else "info"
		kit.toast(text, kind, 3.5)
		return
	end
	-- Ersatz, wenn UI/Kit nicht verfügbar ist.
	local label = Util.label(text, {
		Font = Settings.fonts.title,
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.08,
		Size = UDim2.new(1, 0, 0, 42),
		TextColor3 = color or C.text,
		outline = false,
		Parent = frame,
	}, Settings.textSize.normal)
	Util.corner(label, Settings.style.corner.m)
	local border = Util.stroke(label, C.outline, Settings.style.stroke.button)
	Util.outline(label) -- mit Rahmen: alter TextStroke (kein zweiter UIStroke)
	Util.padding(label, 6)
	Util.popIn(label, 0.7, 0.2)
	task.delay(3.5, function()
		if label.Parent == nil then
			return
		end
		Util.tween(label, 0.3, { TextTransparency = 1, BackgroundTransparency = 1, TextStrokeTransparency = 1 })
		Util.tween(border, 0.3, { Transparency = 1 })
		task.delay(0.3, function()
			label:Destroy()
		end)
	end)
end

local function hideInvitePopup()
	if invitePopup ~= nil then
		invitePopup.fromUserId = nil
		invitePopup.frame.Visible = false
	end
end

--- Zeigt die neueste noch offene Herausforderung an (nicht während eines Kampfes).
local function showNextInvite()
	if invitePopup == nil then
		return
	end
	local now = Rules.now()
	local bestId: number? = nil
	local best: any = nil
	for fromUserId, info in incomingInvites do
		if (info.expiresAt or 0) <= now then
			incomingInvites[fromUserId] = nil
		elseif best == nil or info.expiresAt > best.expiresAt then
			best = info
			bestId = fromUserId
		end
	end
	if best == nil or view ~= nil then
		hideInvitePopup()
		return
	end
	invitePopup.fromUserId = bestId
	invitePopup.fromName = best.fromName
	invitePopup.expiresAt = best.expiresAt
	invitePopup.frame.Visible = true
end

local function respondInvite(accept: boolean)
	local popup = invitePopup
	if popup == nil or popup.fromUserId == nil then
		return
	end
	local fromUserId: number = popup.fromUserId
	incomingInvites[fromUserId] = nil
	if not accept then
		declinedFrom[fromUserId] = true
	end
	hideInvitePopup()
	local result = invoke(battleFunc(RF.RespondInvite), fromUserId, accept)
	if not result.ok then
		toast(result.message, C.bad)
	end
	showNextInvite()
end

local function buildPopups(gui: ScreenGui)
	local frame: Frame = Util.create("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.13),
		Size = UDim2.fromScale(0.5, 0.4),
		Parent = gui,
	})
	Util.sizeLimit(frame, Vector2.new(260, 0), Vector2.new(560, math.huge))
	Util.list(frame, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center)
	toastFrame = frame

	-- Einladung: Fenster im Roblox-Stil unter der Roblox-Leiste (UI-Stil-Runde 08.12.2026)
	local box = Util.panel({
		Name = "Invite",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, Util.topInset()),
		Size = UDim2.fromScale(0.46, 0.24),
		Visible = false,
		Parent = gui,
	}, { color = C.window, corner = Settings.style.corner.l, stroke = Settings.style.stroke.window })
	Util.sizeLimit(box, Vector2.new(280, 140), Vector2.new(520, 172))
	Util.padding(box, 10)
	Util.label(`{Util.icon("friend")} {T.inviteTitle}`, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.25),
		TextColor3 = C.accent,
		outline = 2.5,
		Parent = box,
	}, Settings.textSize.heading)
	local text = Util.label("", {
		Position = UDim2.fromScale(0, 0.27),
		Size = UDim2.fromScale(1, 0.33),
		Parent = box,
	}, Settings.textSize.normal)
	Util.button(T.inviteAccept, {
		BackgroundColor3 = C.buttonGood,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.5, -4, 0.34, 0),
		Parent = box,
	}, function()
		respondInvite(true)
	end)
	Util.button(T.inviteDecline, {
		BackgroundColor3 = C.buttonBad,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.5, -4, 0.34, 0),
		Parent = box,
	}, function()
		respondInvite(false)
	end)
	invitePopup = { frame = box, text = text, fromUserId = nil, fromName = nil, expiresAt = 0 }
end

---------------------------------------------------------------------------
-- Inventar und Team (Anzeige)
---------------------------------------------------------------------------

local function applyInventory(snapshot: any)
	if type(snapshot) ~= "table" or type(snapshot.dinos) ~= "table" then
		return
	end
	inventoryList = snapshot.dinos
	table.clear(inventoryByUid)
	for _, dino in snapshot.dinos do
		if type(dino) == "table" and type(dino.uid) == "string" then
			inventoryByUid[dino.uid] = dino
		end
	end
end

local function teamEntries(): { any }
	local entries = {}
	for slot, uid in lobbyState.team do
		local dino = inventoryByUid[uid]
		if dino ~= nil then
			entries[slot] = {
				uid = uid,
				dinoId = dino.dinoId, -- P2-UI Kampf: Team-Plätze als Kit-Karten
				name = if type(dino.name) == "string" then dino.name else Util.dinoName(dino.dinoId),
				level = dino.level,
				rarity = dino.rarity,
				variant = dino.variant,
			}
		else
			entries[slot] = { uid = uid, name = T.teamUnknownDino, level = 1, rarity = nil, variant = "None" }
		end
	end
	return entries
end

local function pushLobby()
	if lobby == nil then
		return
	end
	-- Direkt zuweisen (nicht setState): nil-Werte müssen den alten Zustand löschen.
	local state = lobby.state
	state.team = teamEntries()
	state.inventory = inventoryList -- P2-UI Kampf: Raster "Deine Dinos" im Rangkampf-Reiter
	state.teamOk = lobbyState.teamOk
	state.teamMessage = lobbyState.teamMessage
	state.searching = lobbyState.searching
	state.searchSince = lobbyState.searchSince
	state.searchMode = lobbyState.searchMode
	state.raid = lobbyState.raid
	state.outgoingInvite = lobbyState.outgoingInvite
	state.victoryAnimation = lobbyState.victoryAnimation
	state.busy = busy
	lobby:render()
end

local function resetWaiting()
	lobbyState.searching = false
	lobbyState.searchSince = nil
	lobbyState.searchMode = nil
	lobbyState.queueVia = nil
	lobbyState.raid = nil
	lobbyState.outgoingInvite = nil
end

local onStarted: (info: any) -> ()

local function refreshInventory()
	local getInventory = findRemote("Inventory", { "GetInventory" }, "RemoteFunction")
	if getInventory ~= nil then
		local ok, snapshot = pcall(getInventory.InvokeServer, getInventory)
		if ok then
			applyInventory(snapshot)
		end
	end
end

--- Zustand vom Server holen (wartet). Läuft ein Kampf, öffnet sich die Kampf-Ansicht.
local function refreshLobby()
	local state = invoke(battleFunc(RF.GetState))
	if state.ok then
		if state.inBattle == true and type(state.battle) == "table" and view == nil then
			onStarted(state.battle)
			return
		end
		if type(state.team) == "table" then
			lobbyState.team = state.team
		end
		lobbyState.teamOk = state.teamOk == true
		lobbyState.teamMessage = if type(state.teamMessage) == "string" then state.teamMessage else ""
		-- "searching" von GetState umfasst die Battle-Warteschlange UND das Matchmaking (Agent 24).
		if state.searching == true then
			lobbyState.searching = true
			lobbyState.searchMode = "Ranked1v1"
			lobbyState.queueVia = lobbyState.queueVia or (if matchmakingConnected then "Matchmaking" else "Battle")
			if lobbyState.searchSince == nil then
				local getStatus = findRemote(MM.system, MM.statusNames, "RemoteFunction")
				local answer = if getStatus ~= nil then invoke(getStatus) else nil
				local since = if answer ~= nil and answer.ok == true then tonumber(answer.since) else nil
				lobbyState.searchSince = since or Rules.now()
			end
		elseif lobbyState.searchMode == "Ranked1v1" then
			lobbyState.searching = false
			lobbyState.searchMode = nil
			lobbyState.queueVia = nil
			lobbyState.searchSince = nil
		end
		if state.inRaidLobby == true then
			if lobbyState.raid == nil then
				lobbyState.raid = {
					joined = true,
					players = {},
					minPlayers = BattleConfig.bossRaid.minPlayers,
					maxPlayers = BattleConfig.bossRaid.maxPlayers,
				}
			end
			lobbyState.searchMode = "BossRaid"
			lobbyState.queueVia = "Battle"
		elseif lobbyState.raid ~= nil then
			lobbyState.raid = nil
			if lobbyState.searchMode == "BossRaid" then
				lobbyState.searchMode = nil
				lobbyState.queueVia = nil
				lobbyState.searchSince = nil
			end
		end
	end
	refreshInventory()
	pushLobby()
end

--- Höchstens alle 1,5 s ein Abgleich (z. B. nach Inventar-Änderungen).
local function queueRefresh()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(1.5, function()
		refreshQueued = false
		if lobby ~= nil and lobby:isVisible() and view == nil then
			refreshLobby()
		end
	end)
end

local function connectInventory()
	if inventoryConnected then
		return
	end
	local update = findRemote("Inventory", { "Update" }, "RemoteEvent")
	if update == nil then
		return
	end
	inventoryConnected = true
	update.OnClientEvent:Connect(function(snapshot: any)
		applyInventory(snapshot)
		if lobby ~= nil and lobby:isVisible() then
			pushLobby()
			queueRefresh()
		end
	end)
end

---------------------------------------------------------------------------
-- Matchmaking (Agent 24) mit Ausweichen auf die Battle-Remotes
---------------------------------------------------------------------------

local function onMatchmakingState(state: any)
	if type(state) ~= "table" then
		return
	end
	local searching = state.searching
	if searching == nil then
		searching = state.inQueue
	end
	if searching == nil then
		searching = state.queued
	end
	if type(searching) == "boolean" then
		if searching then
			lobbyState.searching = true
			lobbyState.queueVia = "Matchmaking"
			lobbyState.searchSince = tonumber(state.since) or lobbyState.searchSince or Rules.now()
			-- Matchmaking-Namen ("Ranked") über die Aliase in Config.Battle auflösen.
			local mode = if type(state.mode) == "string" then BattleConfig.resolveMode(state.mode) else nil
			lobbyState.searchMode = mode or "Ranked1v1"
		elseif lobbyState.queueVia == "Matchmaking" or lobbyState.searchMode == "Ranked1v1" then
			lobbyState.searching = false
			lobbyState.searchSince = nil
			lobbyState.searchMode = nil
			lobbyState.queueVia = nil
		end
	end
	local message = state.message
	if type(message) == "string" and message ~= "" then
		local code = state.code
		local color = C.warn
		if type(code) == "string" and table.find(MM.goodCodes, code) ~= nil then
			color = C.good
		elseif code == "queueLeft" then
			color = C.textDim
		end
		if lobby ~= nil and lobby:isVisible() then
			lobby:setMessage(message, color)
		elseif view == nil and code ~= "battleStarted" then
			toast(message, color)
		end
	end
	pushLobby()
end

local function connectMatchmaking()
	if matchmakingConnected then
		return
	end
	local stateEvent = findRemote(MM.system, MM.stateNames, "RemoteEvent")
	if stateEvent == nil then
		return
	end
	matchmakingConnected = true
	stateEvent.OnClientEvent:Connect(onMatchmakingState)
end

local function shouldFallBack(result: { [string]: any }): boolean
	if result.ok == true then
		return false
	end
	local code = result.code
	return code == "error" or code == "unavailable" or (type(code) == "string" and table.find(MM.fallbackCodes, code) ~= nil)
end

local function setBusy(value: boolean)
	busy = value
	if lobby ~= nil then
		lobby.state.busy = value
		if value then
			lobby:render() -- Knöpfe sofort sperren
		end
	end
end

--- Suche (1v1) oder Raid-Warteraum betreten.
local function joinMode(modeKey: string)
	if modeKey == "BossRaid" then
		require(script.Parent.RaidController).open()
		return
	end
	if busy or view ~= nil then
		return
	end
	setBusy(true)
	lastMode = modeKey
	local result: { [string]: any }? = nil
	local via = "Battle"
	if MM.useFor[modeKey] == true then
		connectMatchmaking()
		local join = findRemote(MM.system, MM.joinNames, "RemoteFunction")
		if join ~= nil then
			local answer = invoke(join, MM.modeNames[modeKey] or modeKey)
			if not shouldFallBack(answer) then
				result = answer
				via = "Matchmaking"
			end
		end
	end
	if result == nil then
		result = invoke(battleFunc(if modeKey == "BossRaid" then RF.JoinRaid else RF.JoinQueue))
	end
	local answer = result :: { [string]: any }
	if answer.ok then
		lobbyState.searchMode = modeKey
		lobbyState.queueVia = via
		lobbyState.searchSince = tonumber(answer.since) or Rules.now()
		if modeKey == "Ranked1v1" or via == "Matchmaking" then
			lobbyState.searching = true
		end
		if modeKey == "BossRaid" and via == "Battle" and lobbyState.raid == nil then
			lobbyState.raid = {
				joined = true,
				players = { { userId = LocalPlayer.UserId, name = LocalPlayer.DisplayName } },
				minPlayers = BattleConfig.bossRaid.minPlayers,
				maxPlayers = BattleConfig.bossRaid.maxPlayers,
			}
		end
		if lobby ~= nil then
			lobby:setMessage(answer.message, C.good)
		end
	elseif lobby ~= nil then
		lobby:setMessage(answer.message or T.notAvailable, C.bad)
	end
	setBusy(false)
	pushLobby()
end

--- Suche oder Warteraum verlassen (über dasselbe System, über das beigetreten wurde).
local function leaveWaiting()
	if busy then
		return
	end
	setBusy(true)
	local inRaid = lobbyState.searchMode == "BossRaid" or (lobbyState.raid ~= nil and lobbyState.raid.joined)
	local result: { [string]: any }
	if lobbyState.queueVia == "Matchmaking" then
		result = invoke(findRemote(MM.system, MM.leaveNames, "RemoteFunction"))
		if shouldFallBack(result) then
			result = invoke(battleFunc(if inRaid then RF.LeaveRaid else RF.LeaveQueue))
		end
	else
		result = invoke(battleFunc(if inRaid then RF.LeaveRaid else RF.LeaveQueue))
	end
	lobbyState.searching = false
	lobbyState.searchSince = nil
	lobbyState.searchMode = nil
	lobbyState.queueVia = nil
	lobbyState.raid = nil
	if lobby ~= nil then
		lobby:setMessage(result.message, if result.ok then C.textDim else C.bad)
	end
	setBusy(false)
	pushLobby()
end

local function inviteFriend(userId: number)
	if busy or view ~= nil then
		return
	end
	setBusy(true)
	local result = invoke(battleFunc(RF.InviteFriend), userId)
	if result.ok then
		local target = Players:GetPlayerByUserId(userId)
		lobbyState.outgoingInvite = {
			toUserId = userId,
			toName = if target ~= nil then target.DisplayName else "?",
			expiresAt = tonumber(result.expiresAt) or (Rules.now() + BattleConfig.friendInvite.timeoutSeconds),
		}
		if lobby ~= nil and lobby:isVisible() then
			lobby:setMessage(result.message, C.good)
		else
			-- 13.12.2026: Herausfordern in der Lobby (ChallengeController), Fenster zu: Rückmeldung als Toast
			toast(result.message, C.good)
		end
	elseif lobby ~= nil and lobby:isVisible() then
		lobby:setMessage(result.message, C.bad)
	else
		toast(result.message, C.warn)
	end
	setBusy(false)
	pushLobby()
end

local function cancelInvite()
	if busy then
		return
	end
	setBusy(true)
	invoke(battleFunc(RF.CancelInvite))
	lobbyState.outgoingInvite = nil
	setBusy(false)
	pushLobby()
end

--[[
	Team-Auswahl von Agent 28 öffnen. OFFEN: MenuController hatte beim Bau noch keine init.luau.
	Sein Fenster Windows/Team.luau öffnet intern mit open("Team", { tab = "team" }); das wird zuerst
	versucht, danach einige naheliegende Namen.
]]
local function openTeamSelection()
	local menu = getController("MenuController")
	if menu ~= nil then
		if type(menu.open) == "function" then
			local ok = pcall(menu.open, "Team", { tab = "team" })
			if ok then
				if lobby ~= nil then
					lobby:hide()
				end
				return
			end
		end
		for _, fnName in { "openTeam", "openTeamSelection", "openTeamSelect" } do
			if type(menu[fnName]) == "function" then
				local ok = pcall(menu[fnName])
				if ok then
					if lobby ~= nil then
						lobby:hide()
					end
					return
				end
			end
		end
	end
	if lobby ~= nil then
		lobby:setMessage(T.teamSelectHint, C.warn)
	end
end

--- 15.12.2026 (Wunsch des Nutzers): echte Kampfstärke statt Inventar-Reihenfolge (Seltenheit, Level). Wie die
--- Sortierung "Beste" im Inventar (Windows/Inventory ratingOf): Kampfwert (Level, Variante, Fossil) × Ei- und
--- Zeitalter-Faktor³ (Data.getDinoStatFactor, mit Herkunfts-Ei) × Spieler-Bonus³ (Data.getPlayerBoost).
local GameData: any = nil
pcall(function()
	GameData = Util.loadShared("Data")
end)
local function strengthOf(dino: any): number
	if GameData == nil or type(dino.dinoId) ~= "string" then
		return 0
	end
	local ok, value = pcall(GameData.getCombatRating, dino.dinoId, dino.level, dino.variant, dino.fossilized == true)
	local rating = if ok and type(value) == "number" then value else 0
	local okFactor, factor = pcall(GameData.getDinoStatFactor or GameData.getStageStatFactor, dino.dinoId, dino.egg)
	if okFactor and type(factor) == "number" and factor > 0 then
		rating *= factor ^ 3
	end
	if type(GameData.getPlayerBoost) == "function" then
		local okBoost, boost = pcall(GameData.getPlayerBoost, dino.dinoId)
		if okBoost and type(boost) == "number" and boost > 0 then
			rating *= boost ^ 3
		end
	end
	return if rating == rating then rating else 0
end

--- "Beste 3 wählen": die drei stärksten Dinos (strengthOf), die nicht im Handel oder Tresor stecken.
--- Gleich stark: Reihenfolge des Inventars. Der Server prüft alles.
local function autoTeam()
	if busy or view ~= nil then
		return
	end
	setBusy(true)
	refreshInventory()
	local candidates = {}
	for index, dino in inventoryList do
		if type(dino) == "table" and type(dino.uid) == "string" and dino.inTrade ~= true and dino.vault == nil then
			table.insert(candidates, { uid = dino.uid, strength = strengthOf(dino), index = index })
		end
	end
	table.sort(candidates, function(a, b)
		if a.strength ~= b.strength then
			return a.strength > b.strength
		end
		return a.index < b.index
	end)
	local uids = {}
	for _, entry in candidates do
		table.insert(uids, entry.uid)
		if #uids >= BattleConfig.teamSize then
			break
		end
	end
	local result: { [string]: any }
	if #uids == 0 then
		result = { ok = false, message = BattleConfig.getMessage("notEnoughDinos", BattleConfig.teamSize) }
	else
		result = invoke(battleFunc(RF.SetTeam), uids)
	end
	if result.ok then
		if type(result.team) == "table" then
			lobbyState.team = result.team
		end
		lobbyState.teamOk = result.teamOk == true
		lobbyState.teamMessage = if type(result.teamMessage) == "string" then result.teamMessage else ""
	end
	if lobby ~= nil then
		lobby:setMessage(result.message, if result.ok then C.good else C.bad)
	end
	setBusy(false)
	pushLobby()
end

--- P2-UI Kampf 09.12.2026: Team aus der Kampf-Lobby setzen (Platz antippen, dann Dino). Der Server prüft alles.
local function setTeam(uids: { string })
	if busy or view ~= nil or type(uids) ~= "table" then
		return
	end
	setBusy(true)
	local result: { [string]: any }
	if #uids == 0 then
		result = { ok = false, message = BattleConfig.getMessage("notEnoughDinos", BattleConfig.teamSize) }
	else
		result = invoke(battleFunc(RF.SetTeam), uids)
	end
	if result.ok then
		if type(result.team) == "table" then
			lobbyState.team = result.team
		end
		lobbyState.teamOk = result.teamOk == true
		lobbyState.teamMessage = if type(result.teamMessage) == "string" then result.teamMessage else ""
	end
	if lobby ~= nil then
		lobby:setMessage(result.message, if result.ok then C.good else C.bad)
	end
	setBusy(false)
	pushLobby()
end

local function setVictoryAnimation(id: string)
	if busy then
		return
	end
	setBusy(true)
	local result = invoke(battleFunc(RF.SetVictoryAnimation), id)
	if result.ok then
		lobbyState.victoryAnimation = id
	end
	if lobby ~= nil then
		lobby:setMessage(result.message or (if result.ok then T.victorySaved else T.notAvailable), if result.ok then C.good else C.bad)
	end
	setBusy(false)
	pushLobby()
end

---------------------------------------------------------------------------
-- Eingaben im Kampf
---------------------------------------------------------------------------

--[[
	P2-UI Kampf 09.12.2026 (offener Punkt "Spielerliste im Kampf"): Die Roblox-Spielerliste rechts oben deckte am
	PC die Gegner-Karte der Kampf-HUD. Während der Kampf-Ansicht ist sie aus; die HUD zeigt alle Teilnehmer
	selbst (Karten oben, im Boss-Raid die Mitspieler-Liste links). Danach wieder der alte Zustand.
	STUDIO-TEST: SetCoreGuiEnabled wirft, solange die CoreGui nicht bereit ist (pcall).
]]
local playerListWasEnabled: boolean? = nil
local function setPlayerList(enabled: boolean)
	pcall(function()
		local StarterGui = game:GetService("StarterGui")
		if not enabled then
			if playerListWasEnabled == nil then
				playerListWasEnabled = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
			end
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		elseif playerListWasEnabled ~= nil then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, playerListWasEnabled)
			playerListWasEnabled = nil
		end
	end)
end

local function setControls(enabled: boolean)
	if not Settings.disableCharacterControls then
		return
	end
	if enabled ~= controlsDisabled then
		return -- schon im gewünschten Zustand
	end
	controlsDisabled = not enabled
	pcall(function()
		local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
		local module = if playerScripts ~= nil then playerScripts:FindFirstChild("PlayerModule") else nil
		if module == nil then
			return
		end
		local playerModule: any = (require :: any)(module)
		local controls = playerModule:GetControls()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

local function bindActions(on: boolean)
	if on == actionsBound then
		return
	end
	actionsBound = on
	if not on then
		ContextActionService:UnbindAction(ACTION_TAP)
		ContextActionService:UnbindAction(ACTION_BLOCK)
		ContextActionService:UnbindAction(ACTION_SUPER)
		return
	end
	ContextActionService:BindActionAtPriority(ACTION_TAP, function(_: string, inputState: Enum.UserInputState, _: InputObject)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local v = view
		if v ~= nil and not v.ended then
			v.combo:tapNext()
		end
		return Enum.ContextActionResult.Sink
	end, false, Settings.actionPriority, table.unpack(Settings.keys.tap))
	ContextActionService:BindActionAtPriority(ACTION_BLOCK, function(_: string, inputState: Enum.UserInputState, _: InputObject)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local v = view
		if v ~= nil and not v.ended then
			v.hud:pressBlock()
		end
		return Enum.ContextActionResult.Sink
	end, false, Settings.actionPriority, table.unpack(Settings.keys.block))
	ContextActionService:BindActionAtPriority(ACTION_SUPER, function(_: string, inputState: Enum.UserInputState, _: InputObject)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local v = view
		if v ~= nil and not v.ended then
			v.hud:pressSuper()
		end
		return Enum.ContextActionResult.Sink
	end, false, Settings.actionPriority, table.unpack(Settings.keys.super))
end

--- Kreis angetippt: Zeitstempel = Server-Uhr im Moment des Drückens (Rules.now()).
local function sendTap(patternId: number, circleIndex: number, tapTime: number)
	local v = view
	if v == nil or v.ended then
		return
	end
	fire(R.Tap, v.battleId, patternId, circleIndex, tapTime)
end

local function sendBlock()
	local v = view
	if v == nil or v.ended then
		return
	end
	if v.coach ~= nil then
		v.coach:onBlockPressed()
	end
	fire(R.Block, v.battleId, Rules.now())
end

local function sendSuper()
	local v = view
	if v == nil or v.ended then
		return
	end
	fire(R.Super, v.battleId)
end

local function sendForfeit()
	local v = view
	if v == nil or v.ended then
		return
	end
	fire(R.Forfeit, v.battleId)
end

---------------------------------------------------------------------------
-- Kampf-Ereignisse (Shared.Battle.Events) -> Zustand, Arena, HUD
---------------------------------------------------------------------------

local function unitOf(v: any, ref: any): any
	if type(ref) ~= "number" then
		return nil
	end
	return v.state.units[ref]
end

local function ownerText(unit: any): string
	if unit.isYou then
		return T.you
	end
	return unit.name or "?"
end

--- Zustände des bisherigen Dinos verwerfen (der Team-Bonus gilt für die ganze Einheit).
local function clearFighterStatuses(unit: any)
	local teamBuff = unit.statuses[ST.TeamBuff]
	table.clear(unit.statuses)
	if teamBuff ~= nil then
		unit.statuses[ST.TeamBuff] = teamBuff
	end
end

local function clearWarningFrom(v: any, ref: number)
	if v.warning ~= nil and v.warning.attackerRef == ref then
		v.warning = nil
		v.hud:setBlockWarning(nil)
	end
	v.arena:setWarning(ref, 0)
end

--[[
	Angriffsanimationen 11.12.2026: Funktion für später (am Einschlag-Marker, Strikes.luau). Merkt sich, ob sie zu
	einer Zuschauer-Arena gehört, und stellt beim Aufruf `spectating` (Töne stumm) passend ein.
]]
local function deferred(v: any, fn: () -> ()): () -> ()
	local spectator = v ~= nil and v.spectator == true
	return function()
		local before = spectating
		spectating = spectator
		local ok, err = pcall(fn)
		spectating = before
		if not ok then
			error(err, 0)
		end
	end
end

local handlers: { [number]: (v: any, e: { any }) -> () } = {}

-- Kampf-Sounds 11.12.2026: Herzschlag-Schwelle (Config/Sounds.lowHpShare) und Status-Gruppen für statusBad/statusGood
local LOW_HP_SHARE: number = (function()
	local ok, cfg = pcall(require, game:GetService("ReplicatedStorage").Shared.Config.Sounds)
	return if ok and type(cfg) == "table" and type(cfg.lowHpShare) == "number" then cfg.lowHpShare else 0.25
end)()
local BAD_STATUS = { [ST.Stun] = true, [ST.Slow] = true, [ST.WeakenAttack] = true, [ST.WeakenDefense] = true, [ST.Bleed] = true }
local GOOD_STATUS = { [ST.Shield] = true, [ST.BuffAttack] = true, [ST.BuffDefense] = true, [ST.BuffSpeed] = true, [ST.Rage] = true, [ST.TeamBuff] = true }

handlers[ET.Enter] = function(v, e)
	local ref, dinoIndex, hp = e[2], e[3], e[4]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	unit.active = dinoIndex
	unit.onField = true
	unit.enterAt = 0
	unit.benched = false
	local dino = unit.dinos[dinoIndex]
	if dino ~= nil then
		dino.hp = hp
		dino.alive = true
	end
	clearFighterStatuses(unit)
	playSound("dinoEnter")
	if v.arena:hasActor(ref, dinoIndex) then
		v.arena:play(ref, "Roar")
	elseif dino ~= nil then
		v.arena:spawn(ref, unit.side, dino, dinoIndex)
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.Hit] = function(v, e)
	local attackerRef, targetRef, amount, hpAfter, kind, flags = e[2], e[3], e[4], e[5], e[6], e[7] or 0
	local target = unitOf(v, targetRef)
	if target == nil then
		return
	end
	local dino = target.dinos[target.active]
	if dino ~= nil and type(hpAfter) == "number" then
		dino.hp = hpAfter
	end
	-- Angriffsanimationen 11.12.2026: Zahl, Hit-Reaktion und Töne erst am Einschlag-Marker des Angriffs
	local function show()
		if kind == HK.Normal and attackerRef == v.raidBossRef then
			v.hud:raidTarget(attackerRef, targetRef, false)
		end
		v.hud:damageNumber(targetRef, amount or 0, kind, flags)
		if Events.hasFlag(flags, HF.Dodged) then
			playSound("dodge")
		else
			if Events.hasFlag(flags, HF.Crit) then
				playSound("crit")
			end
			-- Herzschlag, wenn der eigene Dino unter LOW_HP_SHARE seiner Leben fällt (Abklingzeit im Sound-Platz)
			if target.isYou and dino ~= nil and type(hpAfter) == "number" and hpAfter > 0 and hpAfter / math.max(dino.maxHp or 1, 1) < LOW_HP_SHARE then
				playSound("lowHp")
			end
		end
		if not Events.hasFlag(flags, HF.Dodged) then
			if kind == HK.Normal then
				-- Angriffs-Animation des Angreifers: Strikes.onHit (Angriffsanimationen 11.12.2026)
				v.arena:contact(targetRef, if Events.hasFlag(flags, HF.Crit) then 2 else 1, C.damageSpecial)
				v.arena:play(targetRef, "Hit")
				v.arena:flash(targetRef, C.text, 0.15)
				-- P2-UI Kampf: leichtes Kamera-Wackeln bei jedem Treffer
				v.arena:shake(Settings.arena.shakeHit, 0.18)
				playSound("hit")
			elseif kind == HK.Special or kind == HK.Super then
				v.arena:play(targetRef, "Hit")
				playSound("hitSpecial")
				local blocked = Events.hasFlag(flags, HF.Blocked)
				v.arena:contact(targetRef, if blocked then 2 elseif kind == HK.Super then 4 else 3,
					if blocked then C.blockWindow elseif kind == HK.Super then C.damageSuper else C.damageSpecial)
				v.arena:flash(targetRef, if kind == HK.Super then C.damageSuper else C.damageSpecial, 0.35)
				if Events.hasFlag(flags, HF.Blocked) then
					v.arena:flash(targetRef, C.blockWindow, 0.4)
				end
			elseif kind == HK.Dot then
				v.arena:flash(targetRef, C.damageDot, 0.15)
			elseif kind == HK.Reflect then
				v.arena:flash(targetRef, C.damageReflect, 0.15)
			end
		end
		v.hud:refreshUnit(targetRef)
	end
	Strikes.onHit(v, attackerRef, targetRef, kind, flags, deferred(v, show))
end

handlers[ET.Heal] = function(v, e)
	local ref, dinoIndex, amount, hpAfter = e[2], e[3], e[4], e[5]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	local dino = unit.dinos[dinoIndex]
	if dino ~= nil then
		dino.hp = hpAfter
	end
	if dinoIndex == unit.active and unit.onField then
		v.hud:healNumber(ref, amount or 0)
		v.arena:flash(ref, C.heal, 0.3)
		playSound("heal")
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.Status] = function(v, e)
	local ref, statusId, seconds, value = e[2], e[3], e[4], e[5]
	local unit = unitOf(v, ref)
	if unit == nil or type(statusId) ~= "number" then
		return
	end
	if seconds == 0 then
		unit.statuses[statusId] = nil
	else
		unit.statuses[statusId] = {
			untilAt = if seconds < 0 then -1 else Rules.now() + seconds,
			value = value or 0,
		}
		if statusId == ST.Stun then
			v.arena:flash(ref, C.warn, 0.3)
		end
		if BAD_STATUS[statusId] then
			playSound("statusBad")
		elseif GOOD_STATUS[statusId] then
			playSound("statusGood")
		end
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.KO] = function(v, e)
	if v.showdown then
		if e[2] == v.showdown.ref then v.showdown:cancel() end
		v.showdown:cue(if e[2] == v.showdown.ref then "behind" else "lead")
	end
	local ref, dinoIndex, nextIndex, enterAt = e[2], e[3], e[4], e[5]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	local dino = unit.dinos[dinoIndex]
	if dino ~= nil then
		dino.alive = false
		dino.hp = 0
	end
	unit.pending = nil
	clearFighterStatuses(unit)
	clearWarningFrom(v, ref)
	if unit.isYou then
		v.combo:clear()
	end
	-- Angriffsanimationen 11.12.2026: eigener Angriff bricht ab; Umfallen erst nach dem letzten gezeigten Treffer
	Strikes.cancel(v, ref)
	Strikes.afterIncoming(v, ref, deferred(v, function()
		if v.arena:hasActor(ref, dinoIndex) then
			v.arena:knockOut(ref)
		end
		v.hud:addFeed(string.format(T.koFeed, Util.fighterName(dino), ownerText(unit)), if unit.side == v.state.yourSide then C.ally else C.enemy)
		v.hud:showBanner(T.ko .. "!", C.bad, 1.0)
		playSound("ko")
	end))
	if type(nextIndex) == "number" and nextIndex > 0 then
		unit.active = nextIndex
		unit.onField = false
		unit.enterAt = enterAt or 0
		-- 16.12.2026 (Fehler): Zwischen K.O. und Einwechseln zeigt "active" schon auf den nächsten Dino (volle Leben),
		-- das Schild hing aber noch über dem fallenden Dino und blitzte kurz mit voller HP-Leiste auf. Bis zum Enter ausblenden.
		unit.benched = true
	else
		unit.defeated = true
		unit.onField = false
		unit.enterAt = 0
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.Charge] = function(v, e)
	local unit = unitOf(v, e[2])
	if unit == nil then
		return
	end
	unit.charge = tonumber(e[3]) or 0
	unit.chargeRate = tonumber(e[4]) or 0
	unit.chargeAt = Rules.now()
end

handlers[ET.Super] = function(v, e)
	local ref, value = e[2], e[3]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	local maxCharge: number = BattleConfig.super.maxCharge
	local before = unit.super or 0
	unit.super = tonumber(value) or 0
	if unit.isYou and before < maxCharge and unit.super >= maxCharge then
		v.hud:showSubBanner(T.superReady, C.superFull, 1.2)
		playSound("superReady")
	end
	if unit.isYou and v.coach ~= nil then
		v.coach:onSuper(unit.super, maxCharge)
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.ComboStart] = function(v, e)
	local ref, isSuper, impactAt = e[2], e[3] == true, e[4]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	local previous = unit.pending
	unit.pending = { isSuper = isSuper, impactAt = impactAt }
	if ref == v.raidBossRef then v.hud:raidTarget(ref, 0, true) end
	-- Angriffsanimationen 11.12.2026: Ausholen bis zum Einschlag (ersetzt "SuperWindup")
	Strikes.onComboStart(v, ref, isSuper, impactAt)
	if isSuper and unit.isYou and v.coach ~= nil then
		v.coach:onSuperUsed(Rules.now())
	end
	if isSuper then
		if previous == nil or not previous.isSuper then
			local dino = unit.dinos[unit.active]
			v.arena:setGlow(ref, C.super)
			local cut = v.showdown and ref == v.showdown.ref and type(impactAt) == "number"
				and v.arena.avatars[ref] and v.showdown:ultimate(Rules.now(), impactAt)
			if cut then
				v.arena:command(ref)
			else
				v.hud:showBanner(T.superBanner, C.superFull, 1.2)
				v.hud:specialPopup(ref, Util.specialName(dino, e[5]) .. "!", C.superFull)
			end
			playSound("super")
		end
	else
		if previous == nil then
			playSound("specialWindup")
		end
		v.arena:setGlow(ref, C.chargeFull)
	end
	-- Einschlag verschoben: die neue Vorwarnung kommt vom Server.
	if unit.side ~= v.state.yourSide and type(impactAt) == "number" and impactAt > 0 then
		clearWarningFrom(v, ref)
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.ComboCancel] = function(v, e)
	if v.showdown and v.showdown.ref == e[2] then v.showdown:cancel() end
	local ref = e[2]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	unit.pending = nil
	if ref == v.raidBossRef then v.hud:raidTarget(ref, nil, false) end
	v.arena:setGlow(ref, nil)
	clearWarningFrom(v, ref)
	Strikes.cancel(v, ref) -- Angriffsanimationen: Ausholen stoppt, Effekte weg
	if unit.isYou then
		v.combo:clear()
	end
	v.hud:refreshUnit(ref)
end

handlers[ET.Special] = function(v, e)
	local ref, comboPercent, isSuper = e[2], tonumber(e[3]) or 100, e[4] == true
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	unit.pending = nil
	if ref == v.raidBossRef then v.hud:raidTarget(ref, nil, false) end
	v.arena:setGlow(ref, nil)
	local dino = unit.dinos[unit.active]
	if not isSuper then
		v.hud:specialPopup(ref, Util.specialName(dino, e[5]), C.damageSpecial)
	end
	if unit.isYou and not isSuper then
		local color = if comboPercent >= 90 then C.ratingPerfect elseif comboPercent >= 60 then C.ratingGood else C.ratingMissed
		v.hud:showSubBanner(string.format(T.comboResult, comboPercent), color, 1.3)
	end
	-- Angriffsanimationen 11.12.2026: Splitter, Wackeln und Zoom am Einschlag-Marker der Bubble-Attacke
	Strikes.onSpecial(v, ref, isSuper, deferred(v, function()
		if v.raidScene then
			pcall(v.raidScene.impact, v.raidScene, ref, isSuper)
		end
		for _, target in v.state.order do
			if target.side ~= unit.side and target.onField and not target.defeated then
				v.arena:impact(target.ref, if isSuper then C.damageSuper else C.damageSpecial, if isSuper then 1 else 0.6)
			end
		end
		v.arena:shake(if isSuper then Settings.arena.shakeSuper else Settings.arena.shakeSpecial)
		-- P2-UI Kampf: Kamera-Zoom zum Angreifer bei Spezial und Super
		v.arena:zoom(ref, isSuper)
	end))
	clearWarningFrom(v, ref)
	v.hud:refreshUnit(ref)
end

handlers[ET.Left] = function(v, e)
	local ref = e[2]
	local unit = unitOf(v, ref)
	if unit == nil then
		return
	end
	unit.left = true
	unit.defeated = true
	unit.onField = false
	unit.pending = nil
	for _, dino in unit.dinos do
		dino.alive = false
		dino.hp = 0
	end
	clearWarningFrom(v, ref)
	Strikes.cancel(v, ref)
	v.arena:knockOut(ref)
	v.hud:addFeed(string.format(T.leftFeed, ownerText(unit)), C.textDim)
	v.hud:refreshUnit(ref)
end

handlers[ET.Enrage] = function(v, _e)
	v.state.enrage = true
	playSound("enrage", { pitch = 0.7 })
	v.hud:showBanner(T.enrage, C.bad, 1.4)
	v.hud:showSubBanner(T.enrageSub, C.bad, 1.6)
	v.hud:addFeed(T.enrage, C.bad)
end

handlers[ET.Pattern] = function(v, e)
	local patternId, impactAt, windowScale, lifetime, flat = e[2], e[3], e[4], e[5], e[6]
	if type(patternId) ~= "number" or type(flat) ~= "table" then
		return
	end
	local you = v.state.units[v.state.you]
	local dino = if you ~= nil then you.dinos[you.active] else nil
	v.combo:start(
		patternId,
		tonumber(impactAt) or Rules.now(),
		tonumber(windowScale) or 1,
		tonumber(lifetime) or 1,
		flat,
		Util.rarityColor(if dino ~= nil then dino.rarity else nil),
		Util.specialName(dino)
	)
	-- Angriffsanimationen 11.12.2026: Bubble-Attacke des eigenen Dinos schlägt zum Einschlag zu
	Strikes.setImpact(v, v.state.you, tonumber(impactAt))
	if v.coach ~= nil then
		v.coach:onPattern()
	end
end

handlers[ET.Rating] = function(v, e)
	local patternId, circleIndex, ratingIndex = e[2], e[3], e[4]
	if type(patternId) == "number" and type(circleIndex) == "number" and type(ratingIndex) == "number" then
		v.combo:rating(patternId, circleIndex, ratingIndex)
		if v.coach ~= nil then
			v.coach:onRating(Rules.now())
		end
	end
end

handlers[ET.BlockWarning] = function(v, e)
	local attackerRef, impactAt, isSuper = e[2], e[3], e[4] == true
	if type(impactAt) ~= "number" then
		return
	end
	-- Welle D 08.12.2026: 5. Feld = Block-Fenster-Zugabe aus dem Rebirth-Trait (Sekunden, fehlt bei altem Server)
	local blockBonus = if type(e[5]) == "number" then e[5] else 0
	v.warning = { attackerRef = attackerRef, impactAt = impactAt, isSuper = isSuper, blockBonus = blockBonus }
	v.hud:setBlockWarning(v.warning)
	v.arena:setWarning(attackerRef, math.max(impactAt - Rules.now(), 0.2) + 0.15)
	Strikes.setImpact(v, attackerRef, impactAt) -- Angriffsanimationen: Einschlag des Gegners
	if v.coach ~= nil then
		v.coach:onBlockWarning(Rules.now(), impactAt)
	end
end

handlers[ET.BlockResult] = function(v, e)
	local success, code = e[2] == true, tonumber(e[3]) or BC.Locked
	v.hud:blockResult(success, code)
	if success and v.showdown then
		v.showdown:cue("guard")
		if type(e[4]) == "number" and e[4] > 0 and unitOf(v, v.state.you).super < BattleConfig.super.maxCharge then
			v.hud:showSubBanner(string.format("+%d SUPER", math.round(e[4])), C.superFull, 0.8)
		end
	end
	if code ~= BC.Whiff and code ~= BC.Locked then
		v.warning = nil
	end
	if success then
		v.arena:flash(v.state.you, C.blockWindow, 0.45)
	end
	if v.coach ~= nil and code ~= BC.Whiff and code ~= BC.Locked then
		v.coach:onBlockResult(Rules.now(), success)
	end
end

local function onEvents(battleId: any, list: any)
	local v = view
	if v == nil or v.battleId ~= battleId or type(list) ~= "table" then
		return
	end
	for _, e in list do
		if type(e) == "table" then
			local handler = handlers[e[1]]
			if handler ~= nil then
				local ok, err = pcall(handler, v, e)
				if ok and v.raidScene then
					ok, err = pcall(v.raidScene.event, v.raidScene, e)
				end
				if not ok and not warnedHandlers[e[1]] then
					warnedHandlers[e[1]] = true
					warn(`[BattleUI] Ereignis {tostring(e[1])} fehlgeschlagen: {tostring(err)}`)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Kampf-Ansicht
---------------------------------------------------------------------------

local function buildState(info: any): any
	local now = Rules.now()
	local state = {
		battleId = info.battleId,
		mode = info.mode,
		arena = info.arena,
		startAt = tonumber(info.startAt) or now,
		you = info.you,
		yourSide = info.yourSide,
		units = {} :: { [number]: any },
		order = {} :: { any },
		enrage = false,
		ended = false,
		-- Eier statt Packs 09.12.2026 / P2-UI Kampf: Trainer-Kampf { age, step, id, kind, name } für VS und HUD
		trainer = if type(info.trainer) == "table" then info.trainer else nil,
	}
	for _, entry in (if type(info.units) == "table" then info.units else {}) do
		if type(entry) == "table" and type(entry.ref) == "number" then
			local dinos = if type(entry.dinos) == "table" then entry.dinos else {}
			local active = tonumber(entry.active) or 1
			local unit = {
				ref = entry.ref,
				side = entry.side or Events.sideOf(entry.ref),
				slot = entry.slot or Events.slotOf(entry.ref),
				name = entry.name,
				userId = entry.userId,
				isYou = entry.isYou == true or entry.ref == info.you,
				active = active,
				onField = entry.onField == true,
				enterAt = tonumber(entry.enterAt) or 0,
				defeated = entry.defeated == true,
				left = false,
				super = tonumber(entry.super) or 0,
				dinos = dinos,
				charge = 0,
				chargeRate = 0,
				chargeAt = now,
				statuses = {} :: { [number]: any },
				pending = nil :: any,
			}
			local current = dinos[active]
			if type(current) == "table" then
				unit.charge = tonumber(current.charge) or 0
			end
			state.units[unit.ref] = unit
			table.insert(state.order, unit)
		end
	end
	table.sort(state.order, function(a: any, b: any): boolean
		return a.ref < b.ref
	end)
	return state
end

local function closeView()
	local v = view
	if v == nil then
		return
	end
	view = nil
	bindActions(false)
	setControls(true)
	if v.coach ~= nil then
		pcall(v.coach.destroy, v.coach)
		v.coach = nil
	end
	pcall(function()
		v.combo:destroy()
	end)
	pcall(function()
		v.hud:destroy()
	end)
	pcall(function()
		v.results:destroy()
	end)
	pcall(Strikes.flushAll, v) -- Angriffsanimationen
	pcall(function()
		v.arena:destroy()
	end)
	if v.vs ~= nil then
		pcall(v.vs.destroy)
		v.vs = nil
	end
	v.bin.clean()
	setPlayerList(true)
	callController("MenuController", "setHudVisible", true)
	-- 12.12.2026: lokales Attribut (nur dieser Client), damit das Tutorial erst nach dem Ergebnis-Fenster wieder erscheint
	LocalPlayer:SetAttribute("BattleViewOpen", false)
	showNextInvite()
end

--- Eier statt Packs 09.12.2026: Trainer-Kampf starten (der Server prüft Reihenfolge, Team und Zeitalter).
local function startTrainer(age: string, step: number)
	if busy or view ~= nil or type(age) ~= "string" or type(step) ~= "number" then
		return
	end
	local now = os.clock()
	if now - trainerSentAt < Settings.trainer.startDebounceSeconds then
		return
	end
	trainerSentAt = now
	lastMode = "Trainer"
	if lobby ~= nil then
		lobby:setMessage(T.trainerStarting, C.good)
	end
	task.spawn(fire, "StartTrainer", age, step)
end

local lobbyCtx: any = nil

local function openLobby(mode: string?)
	if lobby == nil or view ~= nil then
		return
	end
	-- 15.12.2026 (Wunsch des Nutzers, Handy): Die Lobby entsteht in Init, bevor der Bildschirm sicher erkannt ist.
	-- Passt ihr Layout (Handy/PC) nicht mehr, wird sie hier neu gebaut; der Zustand wird übernommen.
	if lobbyCtx ~= nil and not lobby:isVisible() and lobby:needsRebuild() then
		local old = lobby
		local rebuilt = Lobby.new(lobbyGui :: ScreenGui, lobbyCtx)
		for key, value in old.state do
			rebuilt.state[key] = value
		end
		old:destroy()
		lobby = rebuilt
	end
	if mode ~= nil and BattleConfig.resolveMode(mode) == "BossRaid" then
		-- 22.12.2026: Boss-Raid steht nicht mehr im Kampf-Fenster, er hat sein eigenes
		require(script.Parent.RaidController).open()
		return
	end
	callController("MenuController", "closeAll")
	if mode ~= nil then
		lobby:setMode(mode)
	end
	lobby:show()
	connectInventory()
	connectMatchmaking()
	task.spawn(refreshLobby)
end

local function onEnded(result: any)
	local v = view
	if v == nil then
		-- 19.12.2026: Kampf ohne Ansicht (Aufbau fehlgeschlagen): sonst bliebe das HUD danach versteckt
		LocalPlayer:SetAttribute("BattleViewOpen", false)
	end
	if v == nil or type(result) ~= "table" or result.battleId ~= v.battleId or v.ended then
		return
	end
	v.ended = true
	v.state.ended = true
	v.combo:clear()
	-- P2-UI Kampf: Kampf endet noch während des VS-Bildschirms (z. B. abgebrochen)
	if v.vs ~= nil then
		pcall(v.vs.destroy)
		v.vs = nil
		if v.worldRoot ~= nil then
			v.worldRoot.Visible = true
		end
	end
	v.hud:setEnded()
	bindActions(false)
	if v.coach ~= nil then
		pcall(v.coach.destroy, v.coach)
		v.coach = nil
	end

	local winnerSide = tonumber(result.winnerSide) or 0
	local refs = {}
	if winnerSide ~= 0 then
		for _, unit in v.state.order do
			if unit.side == winnerSide and not unit.defeated then
				table.insert(refs, unit.ref)
			end
		end
	end
	if v.raidScene then
		pcall(v.raidScene.finish, v.raidScene, result)
	end
	v.arena:victory(refs, result.victoryAnimation)
	local aborted = winnerSide == 0 or result.reason == Events.EndReason.Aborted
	-- 19.12.2026 (Wunsch des Nutzers): Tipp "mal fusen" nach Niederlagen gegen Trainer/Boss (FuseHintController)
	local trainer = v.state.trainer
	if trainer ~= nil then
		local left, total = 0, 0
		for _, unit in v.state.order do
			if unit.side ~= v.state.yourSide then
				for _, dino in unit.dinos do
					local maxHp = tonumber(dino.maxHp) or 0
					total += maxHp
					left += math.clamp(tonumber(dino.hp) or maxHp, 0, maxHp)
				end
			end
		end
		callController("FuseHintController", "onBattleEnded", {
			id = trainer.id,
			name = trainer.name,
			won = result.won == true,
			aborted = aborted,
			forfeited = result.forfeited == true,
			afk = result.afk == true,
			enemyShare = if total > 0 then left / total else 0,
		})
	end
	-- Kampf-Musik ausblenden; die Lobby-Musik setzt der SoundController nach dem Kampf wieder ein.
	callController("SoundController", "stopMusic", { fade = 0.6 })
	if aborted then
		v.hud:showBanner(T.aborted, C.textDim, 2)
	elseif result.won == true then
		v.hud:showBanner(T.victory, C.accent, Settings.result.victorySequenceSeconds - 0.4)
		playSound("victory")
	else
		v.hud:showBanner(T.defeat, C.bad, Settings.result.defeatSequenceSeconds - 0.4)
		playSound("defeat")
	end
	local delaySeconds = if result.won == true then Settings.result.victorySequenceSeconds else Settings.result.defeatSequenceSeconds
	task.delay(delaySeconds, function()
		if view == v then
			-- P2-UI Kampf: Schilder und Zahlen (BattleViewUI, DisplayOrder 32) lägen sonst über dem Ergebnis (Kit-Band 30)
			if v.worldRoot ~= nil then
				v.worldRoot.Visible = false
			end
			v.results:show(result)
		end
	end)
end

onStarted = function(info: any)
	if type(info) ~= "table" or type(info.battleId) ~= "number" then
		return
	end
	if view ~= nil then
		if view.battleId == info.battleId then
			return
		end
		closeView()
	end
	local gui = viewGui
	if gui == nil then
		return
	end
	if lobby ~= nil then
		lobby:hide()
	end
	callController("MenuController", "closeAll")
	callController("MenuController", "setHudVisible", false)
	LocalPlayer:SetAttribute("BattleViewOpen", true) -- 12.12.2026 (siehe closeView)
	resetWaiting()
	hideInvitePopup()
	lastMode = BattleConfig.resolveMode(info.mode) or lastMode

	local state = buildState(info)
	local v: any = {
		battleId = info.battleId,
		state = state,
		bin = Util.newBin(),
		ended = false,
		warning = nil,
		lastAttack = {} :: { [number]: number },
	}
	local root: Frame = Util.create("Frame", {
		Name = "Battle" .. tostring(info.battleId),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	v.bin.add(root)
	v.worldRoot = root

	v.arena = Arena.new({
		arenaType = state.arena,
		yourSide = state.yourSide,
		yourRef = state.you,
		lowQuality = Util.isTouch(),
		-- Zuschauen 10.12.2026: Ort in der Map-Arena (Zeitalter und Platz vom Server, Settings.arenaOrigin)
		age = if type(info.age) == "string" then info.age elseif state.trainer ~= nil then state.trainer.age else nil,
		stage = info.stage,
		-- 13.12.2026: private Arena (Trainer, Bosse, Raids, Bot-Kämpfe, weitere Spieler-Kämpfe; BattleService)
		private = info.private == true,
	})
	v.arena:setUnits(state.order)
	for _, unit in state.order do
		if not unit.defeated then
			local dino = unit.dinos[unit.active]
			if type(dino) == "table" and dino.alive ~= false then
				v.arena:spawn(unit.ref, unit.side, dino, unit.active)
			end
		end
	end
	-- P2-UI Kampf: Avatare hinter den Dinos (Spieler: Charakter-Kopie, Trainer: R15)
	local avatarSpecs = {}
	for _, unit in state.order do
		if state.trainer and unit.side ~= state.yourSide and Rivals[state.trainer.id] then
			unit.trainerId = state.trainer.id
			v.showdown = Showdown.new(root, state, unit.ref)
			v.arena.showdown = v.showdown
			break
		end
	end
	for _, unit in state.order do
		local dino = unit.dinos[unit.active] or unit.dinos[1]
		local isBoss = type(dino) == "table" and type(dino.boss) == "table"
			or (unit.side ~= state.yourSide and state.trainer ~= nil and state.trainer.kind == "Boss")
		table.insert(avatarSpecs, { ref = unit.ref, side = unit.side, userId = unit.userId, name = unit.name, boss = isBoss, trainerId = unit.trainerId })
	end
	pcall(v.arena.setAvatars, v.arena, avatarSpecs)

	-- P2-UI Kampf: VS-Bildschirm mit Countdown 3-2-1, solange der Start noch kommt (sonst direkt die HUD)
	if state.mode == "BossRaid" then
		for _, unit in state.order do
			local dino = unit.dinos[unit.active] or unit.dinos[1]
			if unit.side ~= state.yourSide and dino and dino.boss then
				v.raidBossRef = unit.ref
				-- The intro shares the regular countdown. Never hold up player input.
				local ok, scene = pcall(function()
					return require(script.Parent.Parent.Raids.Scene).attach(v, dino.boss.id)
				end)
				if ok then
					v.raidScene = scene
				else
					warn("[BattleUI] Raid intro unavailable", scene)
				end
				break
			end
		end
	end
	local showVs = state.startAt - Rules.now() > 0.8 and not v.raidScene
	if showVs then
		local ok, vs = pcall(Flow.vs, state, {
			arena = v.arena,
			age = info.age,
			onClosed = function()
				-- VS blendet aus: Schilder über den Dinos wieder zeigen
				v.vs = nil
				root.Visible = true
			end,
		})
		if ok then
			v.vs = vs
			-- Schilder (BattleViewUI, DisplayOrder 32) lägen sonst über dem VS-Bildschirm (Kit-Band 30)
			root.Visible = false
		else
			warn(`[BattleUI] VS-Bildschirm: {tostring(vs)}`)
			showVs = false
		end
	end
	setPlayerList(false)

	v.hud = Hud.new(root, {
		state = state,
		onBlock = sendBlock,
		onSuper = sendSuper,
		onForfeit = sendForfeit,
		hideCountdown = showVs,
		screenPoint = function(ref: number, heightFactor: number?): Vector2?
			return v.arena:screenPoint(ref, heightFactor)
		end,
	})
	v.combo = ComboView.new(root, sendTap)
	-- Kampf-Sounds 11.12.2026: Gong, sobald der Kampf beginnt (nach dem Countdown 3-2-1)
	local battleIdForGong = info.battleId
	task.delay(math.max(state.startAt - Rules.now(), 0), function()
		if view ~= nil and view.battleId == battleIdForGong then
			playSound("battleStart")
		end
	end)
	v.results = Results.new(root, {
		onAgain = function(modeKey: string)
			closeView()
			openLobby(modeKey)
			if modeKey ~= "Trainer" then
				task.spawn(joinMode, modeKey)
			else
				-- 12.12.2026 (Wunsch des Nutzers): WEITER startet direkt den nächsten Trainer-Kampf. Ist keiner frei
				-- (Zeitalter fertig/gesperrt), bleibt die Trainer-Liste offen wie bisher.
				local okLock, WorldLock = pcall(function()
					return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript) :: any
				end)
				if okLock and WorldLock ~= nil and lobby ~= nil then
					local age = lobby:_trainerAge()
					local step = if WorldLock.isAgeOpen(age) then WorldLock.nextFight(age) else nil
					if type(step) == "number" then
						startTrainer(age, step)
					end
				end
			end
		end,
		onLobby = function()
			-- 12.12.2026 (Wunsch des Nutzers): LOBBY = zurück in die Welt, ohne dass das Kampf-Fenster offen bleibt
			closeView()
		end,
		onClose = function()
			closeView()
		end,
	})
	v.bin.add(RunService.RenderStepped:Connect(function()
		local now = Rules.now()
		v.hud:update(now)
		v.combo:update(now)
		if v.showdown then v.showdown:update(v, now) end
		if v.coach ~= nil then
			v.coach:update(now)
			-- 19.12.2026: kein «Aufgeben», solange das Kampf-Training läuft (nicht überspringbar)
			if not v.ended then
				v.hud.forfeitButton.button.Visible = v.coach.closed == true
			end
		end
		if v.vs ~= nil then
			v.vs.update(now)
		end
	end))

	-- 13.12.2026: Kampf-Training im ersten Kampf (Server: TutorialService.isFirstBattle)
	if info.coach == true then
		local ok, coach = pcall(Coach.new, tonumber(state.startAt) or Rules.now())
		if ok then
			v.coach = coach
		else
			warn(`[BattleUI] Kampf-Training: {tostring(coach)}`)
		end
	end
	view = v
	bindActions(true)
	setControls(false)
end

---------------------------------------------------------------------------
-- Zuschauen (10.12.2026)
---------------------------------------------------------------------------

--[[
	Fremde Kämpfe in der Map-Arena mitsehen (Server: BattleService "Spectate"). Jeder Kampf bekommt eine eigene
	Arena im Zuschauer-Modus (Arena.new spectator = true: nur Dinos, Avatare und Effekte, Kamera bleibt beim Spieler)
	am Platz, den der Server vergibt. Die Ereignisse laufen durch dieselben Handler wie der eigene Kampf; HUD und
	Combo sind stumm (keine Anzeige, keine Sounds). Nur Kämpfe im eigenen Zeitalter (Spieler-Attribut "Age"),
	höchstens Settings.spectate.maxBattles gleichzeitig. Nach dem Ende jubelt die Siegerseite, dann räumt es auf.
]]
local spectated: { [any]: any } = {}

local function noop() end
local MUTE = setmetatable({}, {
	__index = function()
		return noop
	end,
})

local function closeSpectate(battleId: any)
	local s = spectated[battleId]
	if s == nil then
		return
	end
	spectated[battleId] = nil
	pcall(Strikes.flushAll, s) -- Angriffsanimationen
	pcall(function()
		s.arena:destroy()
	end)
end

local function spectateCount(): number
	local count = 0
	for _ in spectated do
		count += 1
	end
	return count
end

local function onSpectate(kind: any, a: any, b: any)
	if kind == "start" then
		local info = a
		if type(info) ~= "table" or info.battleId == nil then
			return
		end
		if view ~= nil and view.battleId == info.battleId then
			return
		end
		closeSpectate(info.battleId)
		local myAge = Players.LocalPlayer:GetAttribute("Age")
		if type(myAge) == "string" and type(info.age) == "string" and myAge ~= info.age then
			return
		end
		local limit = (Settings.spectate and Settings.spectate.maxBattles) or 6
		if spectateCount() >= limit then
			return
		end
		local state = buildState(info)
		local ok, arena = pcall(Arena.new, {
			arenaType = state.arena,
			yourSide = 1,
			yourRef = nil,
			lowQuality = true,
			age = info.age,
			stage = info.stage,
			spectator = true,
		})
		if not ok then
			warn(`[BattleUI] Zuschauer-Arena: {tostring(arena)}`)
			return
		end
		local s: any = {
			battleId = info.battleId,
			state = state,
			arena = arena,
			hud = MUTE,
			combo = MUTE,
			warning = nil,
			lastAttack = {} :: { [number]: number },
			spectator = true,
		}
		spectated[info.battleId] = s
		arena:setUnits(state.order)
		for _, unit in state.order do
			if not unit.defeated then
				local dino = unit.dinos[unit.active]
				if type(dino) == "table" and dino.alive ~= false then
					arena:spawn(unit.ref, unit.side, dino, unit.active)
				end
			end
		end
		local avatarSpecs = {}
		for _, unit in state.order do
			local dino = unit.dinos[unit.active] or unit.dinos[1]
			local isBoss = type(dino) == "table" and type(dino.boss) == "table"
				or (unit.side == 2 and state.trainer ~= nil and state.trainer.kind == "Boss")
			table.insert(avatarSpecs, { ref = unit.ref, side = unit.side, userId = unit.userId, name = unit.name, boss = isBoss })
		end
		pcall(arena.setAvatars, arena, avatarSpecs)
	elseif kind == "events" then
		local s = spectated[a]
		if s == nil or type(b) ~= "table" then
			return
		end
		spectating = true
		for _, e in b do
			if type(e) == "table" then
				local handler = handlers[e[1]]
				if handler ~= nil then
					pcall(handler, s, e)
				end
			end
		end
		spectating = false
	elseif kind == "end" then
		local s = spectated[a]
		if s == nil then
			return
		end
		local winnerSide = if type(b) == "table" then tonumber(b.winnerSide) else nil
		if winnerSide ~= nil and winnerSide ~= 0 then
			pcall(function()
				s.arena:victory(s.arena:refsOfSide(winnerSide), nil)
			end)
		end
		local seconds = (Settings.spectate and Settings.spectate.endSeconds) or 4
		task.delay(seconds, function()
			if spectated[a] == s then
				closeSpectate(a)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Remotes verbinden
---------------------------------------------------------------------------

local function connectBattleRemotes()
	-- Zuschauen 10.12.2026
	local spectateRemote = battleEvent("Spectate")
	if spectateRemote ~= nil then
		spectateRemote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
			local ok, err = pcall(onSpectate, kind, a, b)
			spectating = false
			if not ok then
				warn(`[BattleUI] Zuschauen ({tostring(kind)}): {tostring(err)}`)
			end
		end)
	end

	local started = battleEvent(R.Started)
	if started ~= nil then
		started.OnClientEvent:Connect(onStarted)
	end
	local eventsRemote = battleEvent(R.Events)
	if eventsRemote ~= nil then
		eventsRemote.OnClientEvent:Connect(onEvents)
	end
	local ended = battleEvent(R.Ended)
	if ended ~= nil then
		ended.OnClientEvent:Connect(onEnded)
	end

	local queueState = battleEvent(R.QueueState)
	if queueState ~= nil then
		queueState.OnClientEvent:Connect(function(state: any)
			-- Mit Matchmaking kommt derselbe Zustand auch über Matchmaking.Status (dort ausgewertet).
			if type(state) ~= "table" or matchmakingConnected then
				return
			end
			if state.searching == true then
				lobbyState.searching = true
				lobbyState.searchMode = "Ranked1v1"
				lobbyState.queueVia = "Battle"
				lobbyState.searchSince = tonumber(state.since) or lobbyState.searchSince or Rules.now()
			elseif lobbyState.searchMode == "Ranked1v1" or lobbyState.searchMode == nil then
				lobbyState.searching = false
				lobbyState.searchMode = nil
				lobbyState.queueVia = nil
				lobbyState.searchSince = nil
			end
			if type(state.message) == "string" and state.message ~= "" then
				if lobby ~= nil then
					lobby:setMessage(state.message, C.bad)
				end
				if view == nil and (lobby == nil or not lobby:isVisible()) then
					toast(state.message, C.bad)
				end
			end
			pushLobby()
		end)
	end

	local notice = battleEvent(R.Notice)
	if notice ~= nil then
		notice.OnClientEvent:Connect(function(info: any)
			if type(info) ~= "table" then
				return
			end
			if lobby ~= nil and lobby:isVisible() then
				lobby:setMessage(info.message, C.warn)
			elseif view == nil then
				toast(info.message, C.warn)
			end
			queueRefresh()
		end)
	end

	local inviteReceived = battleEvent(R.InviteReceived)
	if inviteReceived ~= nil then
		inviteReceived.OnClientEvent:Connect(function(info: any)
			if type(info) ~= "table" or type(info.fromUserId) ~= "number" then
				return
			end
			declinedFrom[info.fromUserId] = nil
			incomingInvites[info.fromUserId] = {
				fromName = if type(info.fromName) == "string" then info.fromName else "?",
				expiresAt = tonumber(info.expiresAt) or (Rules.now() + BattleConfig.friendInvite.timeoutSeconds),
			}
			showNextInvite()
		end)
	end

	local inviteClosed = battleEvent(R.InviteClosed)
	if inviteClosed ~= nil then
		inviteClosed.OnClientEvent:Connect(function(info: any)
			if type(info) ~= "table" then
				return
			end
			local me = LocalPlayer.UserId
			if info.fromUserId == me then
				-- Eigene Herausforderung ist zu (abgelehnt, abgelaufen, zurückgezogen, Start fehlgeschlagen).
				lobbyState.outgoingInvite = nil
				if lobby ~= nil and lobby:isVisible() then
					lobby:setMessage(info.message, C.warn)
				elseif view == nil then
					toast(info.message, C.warn)
				end
				pushLobby()
			elseif info.toUserId == me and type(info.fromUserId) == "number" then
				incomingInvites[info.fromUserId] = nil
				local declinedByMe = declinedFrom[info.fromUserId] == true
				declinedFrom[info.fromUserId] = nil
				if invitePopup ~= nil and invitePopup.fromUserId == info.fromUserId then
					hideInvitePopup()
				end
				if not declinedByMe and view == nil then
					toast(info.message, C.textDim)
				end
				showNextInvite()
			end
		end)
	end

	local raidLobby = battleEvent(R.RaidLobby)
	if raidLobby ~= nil then
		raidLobby.OnClientEvent:Connect(function(state: any)
			if type(state) ~= "table" then
				return
			end
			if state.joined == true then
				lobbyState.raid = state
				lobbyState.searchMode = "BossRaid"
				if lobbyState.queueVia == nil then
					lobbyState.queueVia = "Battle"
				end
				lobbyState.searchSince = lobbyState.searchSince or Rules.now()
			else
				lobbyState.raid = nil
				if lobbyState.searchMode == "BossRaid" and lobbyState.queueVia ~= "Matchmaking" then
					lobbyState.searchMode = nil
					lobbyState.queueVia = nil
					lobbyState.searchSince = nil
				end
			end
			pushLobby()
		end)
	end
end

---------------------------------------------------------------------------
-- Vertrag
---------------------------------------------------------------------------

--- Fenster "Kampf" öffnen. mode = "Ranked"/"Friend"/"Raid"/"Trainer" oder Schlüssel aus Config.Battle.modes.
function BattleUIController.open(mode: string?)
	if view ~= nil then
		return
	end
	openLobby(mode)
end

--- Eier statt Packs 09.12.2026: Kampf-Lobby auf dem Reiter "Trainer" (age = Zeitalter-ID, nil = aktuelles).
function BattleUIController.openTrainer(age: string?)
	if view ~= nil or lobby == nil then
		return
	end
	lobby:setTrainerAge(age)
	openLobby("Trainer")
end

--- Kampf-Lobby schliessen (die Kampf-Ansicht bleibt bis zum Ende des Kampfes).
function BattleUIController.close()
	if lobby ~= nil then
		lobby:hide()
	end
end

--- Spieler herausfordern (Freundeskampf), wie der Knopf "Herausfordern" im Kampf-Menü. Für ChallengeController
--- (in der Lobby zu jemandem hinlaufen und Taste drücken). Rückmeldung als Toast, wenn das Menü zu ist.
function BattleUIController.challenge(userId: number)
	inviteFriend(userId)
end

--- Läuft gerade eine eigene Herausforderung (wartet auf Antwort)? Liefert die UserId des Ziels oder nil.
function BattleUIController.outgoingChallenge(): number?
	local invite = lobbyState.outgoingInvite
	return if invite ~= nil then invite.toUserId else nil
end

function BattleUIController.isOpen(): boolean
	return (lobby ~= nil and lobby:isVisible()) or view ~= nil
end

--- true, solange die Kampf-Ansicht offen ist (für andere Controller, z. B. Menüs ausblenden).
-- Presentation only. Read the same actors and contact cues as the battle camera.
function BattleUIController.crowdViews(): (any, { [any]: any }, any)
	return view, spectated, C
end

function BattleUIController.isInBattleView(): boolean
	return view ~= nil
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function BattleUIController:Init()
	lobbyGui = makeGui("BattleLobbyUI", Settings.displayOrder.lobby)
	viewGui = makeGui("BattleViewUI", Settings.displayOrder.battle)
	popupGui = makeGui("BattlePopupUI", Settings.displayOrder.popup)
	buildPopups(popupGui :: ScreenGui)
	lobbyCtx = {
		onJoin = function(modeKey: string)
			joinMode(modeKey)
		end,
		onLeave = leaveWaiting,
		onInvite = inviteFriend,
		onCancelInvite = cancelInvite,
		onTeamChange = openTeamSelection,
		onAutoTeam = autoTeam,
		onSetTeam = setTeam,
		onVictoryAnimation = setVictoryAnimation,
		onClose = function()
			BattleUIController.close()
		end,
		onStartTrainer = startTrainer,
		onModeChanged = function(modeKey: string)
			lastMode = modeKey
			if lobby ~= nil then
				lobby:setMessage(nil)
			end
		end,
	}
	lobby = Lobby.new(lobbyGui :: ScreenGui, lobbyCtx)
end

function BattleUIController:Start()
	connectBattleRemotes()

	-- Zone "Battle" in der Lobby-Welt (Agent 27).
	local ok = callController("LobbyController", "onZone", "Battle", function()
		BattleUIController.open()
	end)
	if not ok then
		warn("[BattleUI] LobbyController.onZone fehlt – Kampf-Fenster nur über BattleUIController.open().")
	end

	-- Zeiten in Lobby und Einladung (5× pro Sekunde reicht).
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < 0.2 then
			return
		end
		accumulator = 0
		local now = Rules.now()
		if lobby ~= nil and lobby:isVisible() then
			lobby:update(now)
		end
		local popup = invitePopup
		if popup ~= nil and popup.fromUserId ~= nil then
			local left = (popup.expiresAt or 0) - now
			if left <= 0 then
				incomingInvites[popup.fromUserId] = nil
				hideInvitePopup()
				showNextInvite()
			else
				popup.text.Text = string.format(T.inviteText, popup.fromName or "?", Util.formatTime(left))
			end
		end
		local invite = lobbyState.outgoingInvite
		if invite ~= nil and (invite.expiresAt or 0) < now - 2 then
			-- Sicherheitsnetz, falls InviteClosed verloren ging.
			lobbyState.outgoingInvite = nil
			pushLobby()
		end
	end)

	-- Angriffsanimationen 11.12.2026: Angriffs-Labor (Knopf "Angriffe"), nur in Roblox Studio
	if RunService:IsStudio() then
		task.spawn(function()
			local okLab, lab = pcall(require, script:WaitForChild("AttackLab", 5) :: ModuleScript)
			if okLab and type(lab) == "table" then
				lab.mount({
					isBusy = function(): boolean
						return view ~= nil
					end,
				})
			end
		end)
	end
	connectInventory()
	connectMatchmaking()
	-- Läuft schon ein Kampf (z. B. nach einem Neuladen der Skripte)? Dann Kampf-Ansicht öffnen.
	task.spawn(function()
		local state = invoke(battleFunc(RF.GetState))
		if state.ok and state.inBattle == true and type(state.battle) == "table" then
			onStarted(state.battle)
		end
	end)
end

return BattleUIController
