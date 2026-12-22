--!strict
--[[
	ParkController – baut den Dino-Park auf dem Client aus den Daten des Servers (Agent 22; Neubau 13.12.2026).

	13.12.2026 (Wunsch des Nutzers): Statt 60 Sockeln mit stehenden Dinos ist jeder Park ein grosses Natur-Gehege
	mit Elektrozaun. Am Terminal vor dem Tor wählt der Besitzer bis zu Config.Park.slotCount (10) Dinos, die frei im
	Park herumlaufen.

	Warum hier und nicht auf dem Server: Zaun, Pflanzen und Dinos sind über tausend Teile je Park. Der Server sendet
	nur { dinoId, variant, level } je Platz. Dieser Controller baut daraus nur für Parks in der Nähe:
	  - Scenery.luau  Zaun, Tor, Vorplatz (Ankunftskreis, Terminal, Rückkehr-Portal), Bäume, Büsche, Felsen
	  - Wander.luau   die ausgestellten Dinos, die zufällig auf Laufpunkten herumgehen
	Das Gelände (Terrain) und unsichtbare Sperrwände baut der Server (ParkService/PlotBuilder, Land).

	Ablauf:
	  - PlotOpened / PlotClosed / SlotChanged halten die Daten aller Parks aktuell (kein Bauen).
	  - Alle `tickInterval` Sekunden: die nächsten Parks innerhalb `sceneryDistance` bekommen Kulisse und Dinos
	    (höchstens `maxSceneries` Parks, höchstens `maxDinos` Modelle), alle anderen werden abgebaut.
	  - Jede Frame: Kulisse baut weiter (Zeitbudget) und animiert, Dinos laufen.

	Für die UI:
	  ParkController.SlotSelected   Signal (slotKey, uid?)  – 13.12.2026: am Terminal "E"/Tippen löst
	                                SlotSelected("terminal", nil) aus; MenuController öffnet dann das Park-Fenster
	                                (Windows/Park.luau zeigt bei args.slot die Terminal-Auswahl)
	  ParkController.Results        Signal (action, ok, message, slotKey?)  – Antwort des Servers
	  ParkController.MyStateChanged Signal (placements, plotIndex)  – placements[slotKey] = uid
	  ParkController.LocationChanged Signal (kind, ownerUserId?, ownerName?)  – "Lobby" oder "Park"
	  ParkController.place(uid, slotKey) / remove(slotKey) / setDisplay({ uid }) / visit(userId) / returnToLobby()
	  ParkController.getParkList(): { { userId, name, plotIndex, parkScore, dinoCount, rarityScore, isSelf } }?
	  ParkController.getMyPlacements(), getLocation(), setMaxDinos(n), getDebugCounts()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park") :: ModuleScript)
local Scenery = require(script:WaitForChild("Scenery") :: ModuleScript)
local Wander = require(script:WaitForChild("Wander") :: ModuleScript)

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

--- d = Dino-ID, v = Variante, l = Level, f = fossilisiert (Modell 5 % grösser, Fehler-Runde B 07.12.2026)
type Entry = { d: string, v: string, l: number, f: boolean? }

type PlotState = {
	index: number,
	userId: number,
	name: string,
	rev: number,
	slots: { [string]: Entry },
	cf: CFrame,
	scenery: Scenery.Scenery?,
	herd: Wander.Herd?,
	slotsDirty: boolean,
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local ParkController = {}
local ParkThemes = require(Shared:WaitForChild("Config"):WaitForChild("ParkThemes") :: ModuleScript) -- 21.12.2026: drei Park-Arten

local localPlayer = Players.LocalPlayer
local myUserId = localPlayer.UserId

local DeviceMode = require(Shared:WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript)
local S: ParkConfig.RenderSettings = table.clone(ParkConfig.getRenderSettings(DeviceMode.isPhone()))

local plots: { [number]: PlotState } = {}
local remotes: { [string]: any } = {}
local clientRoot: Folder? = nil
local myPlacements: { [string]: string } = {}
local myPlotIndex: number? = nil
--- 21.12.2026: Stand der eigenen Parks je Art (dino, dragon, ocean): Plätze und Zahl der freien Plätze.
local myParks: { [string]: { index: number?, placements: { [string]: string }, capacity: number } } = {}
local currentLocation: { kind: string, ownerUserId: number?, ownerName: string?, index: number? } = { kind = "Lobby" }

local dirty = false
local tickAcc = 0
local lastBuildAt = 0
local warnedTick = false

local slotSelected = Instance.new("BindableEvent")
local resultEvent = Instance.new("BindableEvent")
local myStateEvent = Instance.new("BindableEvent")
local locationEvent = Instance.new("BindableEvent")

ParkController.SlotSelected = slotSelected.Event
ParkController.Results = resultEvent.Event
ParkController.MyStateChanged = myStateEvent.Event
ParkController.LocationChanged = locationEvent.Event

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Eintrag aus dem Netz prüfen und kopieren (nil = ungültig).
local function readEntry(e: any): Entry?
	if type(e) == "table" and type(e.d) == "string" and type(e.v) == "string" and type(e.l) == "number" then
		return { d = e.d, v = e.v, l = e.l, f = if e.f == true then true else nil }
	end
	return nil
end

local function getFocus(): Vector3?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

--- Abstand (in der Bodenebene) vom Punkt zum Gehege samt Vorplatz; 0 = darin.
local function rectDistance(focus: Vector3, plot: PlotState): number
	local p = plot.cf:PointToObjectSpace(focus)
	local half = ParkConfig.size / 2
	local frontExtra = ParkConfig.front.plazaDepth
	local dx = math.max(math.abs(p.X) - half, 0)
	local dz = 0
	if p.Z > half + frontExtra then
		dz = p.Z - half - frontExtra
	elseif p.Z < -half then
		dz = -half - p.Z
	end
	return math.sqrt(dx * dx + dz * dz)
end

local function slotCountOf(plot: PlotState): number
	local n = 0
	for _ in plot.slots do
		n += 1
	end
	return n
end

local function teardown(plot: PlotState)
	local herd = plot.herd
	if herd then
		herd.destroy()
		plot.herd = nil
	end
	local scenery = plot.scenery
	if scenery then
		scenery.destroy()
		plot.scenery = nil
	end
end

local function destroyPlot(plot: PlotState)
	teardown(plot)
	plots[plot.index] = nil
end

local function onTerminal()
	slotSelected:Fire("terminal", nil)
end

local function onReturn()
	ParkController.returnToLobby()
end

local function buildUp(plot: PlotState)
	local root = clientRoot
	if not root then
		return
	end
	if plot.scenery == nil then
		plot.scenery = Scenery.new(plot.index, {
			ownerName = plot.name,
			isMine = plot.userId == myUserId,
			settings = S,
			parent = root,
			onTerminal = onTerminal,
			onReturn = onReturn,
		})
		plot.slotsDirty = true
	end
	if plot.herd == nil then
		plot.herd = Wander.new(plot.index, plot.userId, root, S)
		plot.slotsDirty = true
	end
	if plot.slotsDirty then
		plot.slotsDirty = false
		local herd = plot.herd
		if herd then
			herd.setEntries(plot.slots)
		end
		local scenery = plot.scenery
		if scenery then
			scenery.setDisplayCount(slotCountOf(plot))
		end
	end
end

---------------------------------------------------------------------------
-- Auswahl der gebauten Parks
---------------------------------------------------------------------------

local function reconcile()
	local focus = getFocus()
	if not focus then
		return
	end
	local hysteresis = ParkConfig.render.hysteresis
	local list: { { plot: PlotState, d: number } } = {}
	for _, plot in plots do
		local d = rectDistance(focus, plot)
		local reach = if plot.scenery then S.sceneryDistance + hysteresis else S.sceneryDistance
		if d <= reach then
			table.insert(list, { plot = plot, d = if plot.scenery then d - hysteresis else d })
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local keep: { [PlotState]: boolean } = {}
	local dinoBudget = S.maxDinos
	for i, item in list do
		if i > S.maxSceneries then
			break
		end
		keep[item.plot] = true
		buildUp(item.plot)
		local herd = item.plot.herd
		if herd then
			local want = math.min(herd.count(), dinoBudget)
			herd.wantModels(want)
			dinoBudget -= want
		end
	end
	for _, plot in plots do
		if not keep[plot] then
			teardown(plot)
		end
	end
end

local function onHeartbeat(dt: number)
	tickAcc += dt
	if dirty or tickAcc >= S.tickInterval then
		tickAcc = 0
		dirty = false
		local ok, err = pcall(reconcile)
		if not ok and not warnedTick then
			warnedTick = true
			warn(`[ParkController] Fehler bei der Auswahl: {err}`)
		end
	end
	local focus = getFocus()
	local budget = { builds = 0 }
	if os.clock() - lastBuildAt >= S.buildInterval then
		budget.builds = S.buildsPerStep
		lastBuildAt = os.clock()
	end
	for _, plot in plots do
		local scenery = plot.scenery
		if scenery then
			scenery.step(dt, focus)
		end
		local herd = plot.herd
		if herd then
			local ok, err = pcall(herd.step, dt, focus, budget)
			if not ok and not warnedTick then
				warnedTick = true
				warn(`[ParkController] Fehler bei den Dinos: {err}`)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Daten vom Server
---------------------------------------------------------------------------

local function sanitizeSlots(raw: any): { [string]: Entry }
	local out: { [string]: Entry } = {}
	if type(raw) == "table" then
		for key, e in raw do
			local entry = readEntry(e)
			if type(key) == "string" and ParkConfig.slotIndex(key) ~= nil and entry then
				out[key] = entry
			end
		end
	end
	return out
end

local function openPlot(index: any, userId: any, name: any, rev: any, rawSlots: any)
	if type(index) ~= "number" or type(userId) ~= "number" or type(rev) ~= "number" then
		return
	end
	if index < 1 or index > ParkThemes.maxIndex() then
		return
	end
	local existing = plots[index]
	if existing then
		if existing.userId == userId and existing.rev >= rev then
			return
		end
		destroyPlot(existing)
	end
	plots[index] = {
		index = index,
		userId = userId,
		name = if type(name) == "string" then name else "?",
		rev = rev,
		slots = sanitizeSlots(rawSlots),
		cf = ParkConfig.getPlotCFrame(index),
		scenery = nil,
		herd = nil,
		slotsDirty = true,
	}
	dirty = true
end

local myCapacity: number = ParkConfig.slotCount -- Park zum Ausbauen (14.12.2026): so viele Dinos darf man ausstellen

local function setMyState(plotIndex: any, placements: any, capacity: any)
	local index = if type(plotIndex) == "number" then plotIndex else nil
	local theme = if index then ParkThemes.of(index) else "dino"
	local old = myParks[theme]
	local free = if type(capacity) == "number"
		then math.clamp(math.floor(capacity), 1, ParkConfig.slotCount)
		else (if old then old.capacity else ParkConfig.slotCount)
	local map: { [string]: string } = {}
	if type(placements) == "table" then
		for key, uid in placements do
			if type(key) == "string" and type(uid) == "string" then
				map[key] = uid
			end
		end
	end
	myParks[theme] = { index = index, placements = map, capacity = free }
	if theme == "dino" then
		myPlacements = map
		myPlotIndex = index
		myCapacity = free
	end
	myStateEvent:Fire(map, index)
end

local function applyState(state: any): boolean
	if type(state) ~= "table" or type(state.plots) ~= "table" then
		return false
	end
	for _, p in state.plots do
		if type(p) == "table" then
			openPlot(p.index, p.userId, p.name, p.rev, p.slots)
		end
	end
	if state.myPlacements ~= nil then
		setMyState(state.myPlotIndex, state.myPlacements, state.slotCount)
	end
	for _, m in if type(state.more) == "table" then state.more else {} do
		if type(m) == "table" and type(m.index) == "number" then
			setMyState(m.index, m.uids, m.capacity)
		end
	end
	return true
end

local function onSlotChanged(plotIndex: any, rev: any, key: any, entry: any)
	if type(plotIndex) ~= "number" or type(rev) ~= "number" or type(key) ~= "string" then
		return
	end
	local plot = plots[plotIndex]
	if not plot or rev <= plot.rev or ParkConfig.slotIndex(key) == nil then
		return
	end
	plot.rev = rev
	local parsed = readEntry(entry)
	if parsed then
		plot.slots[key] = parsed
	else
		plot.slots[key] = nil
	end
	plot.slotsDirty = true
	dirty = true
end

---------------------------------------------------------------------------
-- Daumen hoch (16.12.2026): Knopf, solange man den Park eines anderen Spielers besucht
---------------------------------------------------------------------------

local likeGui: ScreenGui? = nil

local function showToast(message: string, kind: string)
	local ok, Kit = pcall(function()
		return (require :: any)(script.Parent.Parent.UI.Kit)
	end)
	if ok then
		pcall(Kit.toast, message, kind)
	end
end

local function setLikeButton(ownerUserId: number?)
	if likeGui then
		likeGui:Destroy()
		likeGui = nil
	end
	local player = Players.LocalPlayer
	if ownerUserId == nil or ownerUserId == player.UserId then
		return
	end
	local NewKit = (require :: any)(script.Parent.Parent.UIStyle.Kit)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ParkLike"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -112) -- unten über dem Kampf-Knopf; oben liegen die Event-Banner
	holder.Size = UDim2.fromOffset(240, 58)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = if NewKit.isTouch() then 0.75 else 1
	scale.Parent = holder
	NewKit.button({
		parent = holder,
		name = "Like",
		text = "👍 I like it",
		color = "confirm",
		size = Vector2.new(230, 52),
		textSize = 24,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		onClick = function()
			local remote = remotes.Like
			if remote then
				remote:FireServer(ownerUserId)
			end
		end,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
	likeGui = gui
end

local function connectRemotes()
	remotes.PlotOpened = Net.event("Park", "PlotOpened")
	remotes.PlotClosed = Net.event("Park", "PlotClosed")
	remotes.SlotChanged = Net.event("Park", "SlotChanged")
	remotes.MyState = Net.event("Park", "MyState")
	remotes.Location = Net.event("Park", "Location")
	remotes.Result = Net.event("Park", "Result")
	remotes.Place = Net.event("Park", "Place")
	remotes.Remove = Net.event("Park", "Remove")
	remotes.SetDisplay = Net.event("Park", "SetDisplay")
	remotes.Release = Net.event("Park", "Release")
	remotes.Visit = Net.event("Park", "Visit")
	remotes.Return = Net.event("Park", "Return")
	remotes.Like = Net.event("Park", "Like")
	remotes.Liked = Net.event("Park", "Liked")
	remotes.GetState = Net.func("Park", "GetState")
	remotes.GetParkList = Net.func("Park", "GetParkList")

	remotes.PlotOpened.OnClientEvent:Connect(openPlot)
	remotes.PlotClosed.OnClientEvent:Connect(function(index: any)
		local plot = if type(index) == "number" then plots[index] else nil
		if plot then
			destroyPlot(plot)
		end
	end)
	remotes.SlotChanged.OnClientEvent:Connect(onSlotChanged)
	remotes.MyState.OnClientEvent:Connect(function(plotIndex: any, placements: any, capacity: any)
		setMyState(plotIndex, placements, capacity)
		dirty = true
	end)
	remotes.Location.OnClientEvent:Connect(function(kind: any, ownerUserId: any, ownerName: any, index: any)
		if kind ~= "Lobby" and kind ~= "Park" then
			return
		end
		currentLocation = {
			kind = kind,
			ownerUserId = if type(ownerUserId) == "number" then ownerUserId else nil,
			ownerName = if type(ownerName) == "string" then ownerName else nil,
			index = if type(index) == "number" then index else nil,
		}
		dirty = true
		locationEvent:Fire(kind, currentLocation.ownerUserId, currentLocation.ownerName)
		task.spawn(setLikeButton, if kind == "Park" then currentLocation.ownerUserId else nil)
	end)
	remotes.Liked.OnClientEvent:Connect(function(name: any, total: any)
		showToast(`👍 {tostring(name)} likes your park! {tostring(total)} in total.`, "success")
	end)
	remotes.Result.OnClientEvent:Connect(function(action: any, ok: any, message: any, slotKey: any)
		if action == "Like" then
			showToast(tostring(message), if ok == true then "success" else "warning")
			return
		end
		resultEvent:Fire(action, ok == true, if type(message) == "string" then message else "", slotKey)
	end)
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen (UI)
---------------------------------------------------------------------------

function ParkController.place(uid: string, slotKey: string)
	local remote = remotes.Place
	if remote then
		remote:FireServer(uid, slotKey)
	end
end

function ParkController.remove(slotKey: string)
	local remote = remotes.Remove
	if remote then
		remote:FireServer(slotKey)
	end
end

--- 13.12.2026: ganze Auswahl setzen (Liste von uids, Reihenfolge = Platz 1, 2, ...). Der Server prüft alles.
function ParkController.setDisplay(uids: { string }, theme: string?)
	local remote = remotes.SetDisplay
	if remote then
		remote:FireServer(uids, theme or ParkController.getMyTheme())
	end
end

--- 21.12.2026: Ausstellungsstück freilassen (für immer weg).
function ParkController.release(uid: string)
	local remote = remotes.Release
	if remote then
		remote:FireServer(uid)
	end
end

--- theme: Park-Art ("dino", "dragon", "ocean"), nil = Park der Welt, in der man gerade steht (22.12.2026, wie der
--- Auslöser im Portal, ParkService hookTrigger).
function ParkController.visit(userId: number, theme: string?)
	local remote = remotes.Visit
	if remote then
		if theme == nil and userId == myUserId then
			local Travel = require(ConfigFolder:WaitForChild("Travel") :: ModuleScript) :: any
			local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any
			if type(localPlayer:GetAttribute(Travel.seaAttribute)) == "string" then
				theme = "ocean"
			elseif Dragons.isActive(localPlayer) then
				theme = "dragon"
			end
		end
		remote:FireServer(userId, theme)
	end
end

function ParkController.returnToLobby()
	local remote = remotes.Return
	if remote then
		remote:FireServer()
	end
end

--- Liste der Parks im Server (wartet). nil bei Fehler oder zu häufiger Anfrage.
function ParkController.getParkList(): any?
	local remote = remotes.GetParkList
	if not remote then
		return nil
	end
	local ok, result = pcall(function()
		return remote:InvokeServer()
	end)
	return if ok then result else nil
end

--- placements[slotKey] = uid für den eigenen Park.
--- So viele Dinos darf der Spieler im eigenen Park ausstellen (wächst mit der Parkfläche).
function ParkController.getMyCapacity(theme: string?): number
	local mine = myParks[theme or ParkController.getMyTheme()]
	return if mine then mine.capacity else myCapacity
end

function ParkController.getMyPlacements(theme: string?): { [string]: string }
	local mine = myParks[theme or ParkController.getMyTheme()]
	return if mine then mine.placements else {}
end

--- Park-Art des eigenen Parks, in dem der Spieler gerade steht (sonst "dino"); dafür gelten Terminal und Plätze.
function ParkController.getMyTheme(): string
	if currentLocation.kind == "Park" and currentLocation.ownerUserId == myUserId and currentLocation.index then
		return ParkThemes.of(currentLocation.index)
	end
	return "dino"
end

--- Park-Art, in der der Spieler gerade steht (auch bei anderen), nil = nicht im Park.
function ParkController.getLocationTheme(): string?
	return if currentLocation.kind == "Park" and currentLocation.index then ParkThemes.of(currentLocation.index) else nil
end

--- In welchem eigenen Park steht dieser Dino? nil = in keinem.
function ParkController.themeOfDino(uid: string): string?
	for theme, mine in myParks do
		for _, id in mine.placements do
			if id == uid then
				return theme
			end
		end
	end
	return nil
end

--- "Lobby" oder "Park", dazu Besitzer des besuchten Parks.
function ParkController.getLocation(): (string, number?, string?)
	return currentLocation.kind, currentLocation.ownerUserId, currentLocation.ownerName
end

--- Begrenzt die Zahl gleichzeitig sichtbarer Dinos (z. B. aus einer Grafik-Einstellung).
function ParkController.setMaxDinos(count: number)
	S.maxDinos = math.max(0, math.floor(count))
	dirty = true
end

--- Für Tests: wie viele Parks bekannt, mit Kulisse gebaut, Dinos im Park und Teile der Kulisse.
function ParkController.getDebugCounts(): { plots: number, sceneries: number, dinos: number, parts: number }
	local plotCount, sceneries, dinos, parts = 0, 0, 0, 0
	for _, plot in plots do
		plotCount += 1
		local scenery = plot.scenery
		if scenery then
			sceneries += 1
			for _, d in scenery.folder:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
		end
		local herd = plot.herd
		if herd then
			dinos += herd.count()
		end
	end
	return { plots = plotCount, sceneries = sceneries, dinos = dinos, parts = parts }
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function ParkController:Start()
	local root = Instance.new("Folder")
	root.Name = "ParkClient"
	root.Parent = Workspace
	clientRoot = root

	connectRemotes()
	RunService.Heartbeat:Connect(onHeartbeat)
	-- 20.12.2026: Wechsel Handy/PC: Werte tauschen (alle Teile halten dieselbe Tabelle S), gebaute Parks neu aufbauen
	DeviceMode.onChanged(function()
		for key, value in ParkConfig.getRenderSettings(DeviceMode.isPhone()) :: any do
			(S :: any)[key] = value
		end
		for _, plot in plots do
			teardown(plot)
		end
		dirty = true
	end)

	-- Gesamtzustand holen (nach dem Verbinden der Events; rev verhindert Überschreiben durch Älteres)
	task.spawn(function()
		for _ = 1, 6 do
			local ok, state = pcall(function()
				return remotes.GetState:InvokeServer()
			end)
			if ok and applyState(state) then
				dirty = true
				return
			end
			task.wait(3)
		end
		warn("[ParkController] Park-Zustand konnte nicht geladen werden.")
	end)
end

return ParkController
