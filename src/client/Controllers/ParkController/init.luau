--!strict
--[[
	ParkController – baut den Dino-Park auf dem Client aus den Daten des Servers (Agent 22).

	Warum hier und nicht auf dem Server: Ein Dino im Park hat ~133 Teile (detail "low"). 40 Parks mit je
	60 Dinos wären über 300'000 replizierte Teile. Der Server sendet stattdessen nur { dinoId, variant,
	level } je Platz (wenige Bytes). Dieser Controller baut daraus Sockel, Schilder und Dino-Modelle,
	aber nur in der Nähe des Spielers und höchstens `maxDinos` gleichzeitig (Config/Park.luau, render).

	Ablauf:
	  - PlotOpened / PlotClosed / SlotChanged halten die Daten aller Parks aktuell (kein Bauen).
	  - Alle `tickInterval` Sekunden: die nächsten Plätze innerhalb `dinoDistance` auswählen, höchstens
	    `maxDinos` belegte. Entfernte werden zerstört (mit Hysterese), neue kommen in eine Bau-Warteschlange.
	  - Die Warteschlange baut wenige Modelle pro Durchgang (Zeitbudget), damit nichts ruckelt.
	  - Leere Plätze zeigt nur der eigene Park (Sockel + Interaktion).

	Für die UI (Welle 3):
	  ParkController.SlotSelected   Signal (slotKey, uid?)  – Spieler hat am eigenen Platz "E"/Tippen ausgelöst;
	                                uid = Dino, der dort steht, oder nil (leer)
	  ParkController.Results        Signal (action, ok, message, slotKey?)  – Antwort des Servers
	  ParkController.MyStateChanged Signal (placements, plotIndex)  – placements[slotKey] = uid
	  ParkController.LocationChanged Signal (kind, ownerUserId?, ownerName?)  – "Lobby" oder "Park"
	  ParkController.place(uid, slotKey) / remove(slotKey) / visit(userId) / returnToLobby()
	  ParkController.getParkList(): { { userId, name, plotIndex, parkScore, dinoCount, rarityScore, isSelf } }?
	  ParkController.getMyPlacements(), getLocation(), setMaxDinos(n), getDebugCounts()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park") :: ModuleScript)
local Rarities = require(ConfigFolder:WaitForChild("Rarities") :: ModuleScript)
local Variants = require(ConfigFolder:WaitForChild("Variants") :: ModuleScript)
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

--- d = Dino-ID, v = Variante, l = Level, f = fossilisiert (Modell 5 % grösser, Fehler-Runde B 07.12.2026)
type Entry = { d: string, v: string, l: number, f: boolean? }

type Info = {
	scale: number,
	height: number,
	color: Color3,
	order: number,
	text: string,
	lines: number,
}

type View = {
	plot: PlotState,
	key: string,
	slotIndex: number,
	sig: string?,
	entry: Entry?,
	info: Info?,
	pad: Part,
	padHeight: number,
	dinoCFrame: CFrame,
	model: Model?,
	needsModel: boolean,
	alive: boolean,
	prompt: ProximityPrompt?,
	promptConn: RBXScriptConnection?,
}

type PlotState = {
	index: number,
	userId: number,
	name: string,
	rev: number,
	slots: { [string]: Entry },
	cf: CFrame,
	slotCFs: { CFrame },
	folder: Folder?,
	views: { [string]: View },
}

type Candidate = {
	plot: PlotState,
	slotIndex: number,
	key: string,
	entry: Entry?,
	d: number,
	sortKey: number,
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local ParkController = {}

local localPlayer = Players.LocalPlayer
local myUserId = localPlayer.UserId

local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local S: ParkConfig.RenderSettings = table.clone(ParkConfig.getRenderSettings(isMobile))

local slotKeys: { string } = {}
for i = 1, ParkConfig.slotCount do
	slotKeys[i] = ParkConfig.slotKey(i)
end

local plots: { [number]: PlotState } = {}
local remotes: { [string]: any } = {}
local clientRoot: Folder? = nil
local myPlacements: { [string]: string } = {}
local myPlotIndex: number? = nil
local currentLocation: { kind: string, ownerUserId: number?, ownerName: string? } = { kind = "Lobby" }

local pendingBuilds: { View } = {}
local rainbowViews: { [View]: boolean } = {}
local dirty = false
local tickAcc = 0
local lastBuildAt = 0
local rainbowAcc = 0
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

local function hex(c: Color3): string
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function entrySig(entry: Entry): string
	return entry.d .. "|" .. entry.v .. "|" .. tostring(entry.l) .. (if entry.f then "|F" else "")
end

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

--- Abstand (in der Bodenebene) von einem Punkt zum Rechteck der Parzelle; 0 = darin.
local function rectDistance(focus: Vector3, plot: PlotState): number
	local p = plot.cf:PointToObjectSpace(focus)
	local dx = math.max(math.abs(p.X) - ParkConfig.plotWidth / 2, 0)
	local dz = math.max(math.abs(p.Z) - ParkConfig.plotDepth / 2, 0)
	return math.sqrt(dx * dx + dz * dz)
end

--- Daten, die zu einem Eintrag gehören: Grösse im Park, Schild-Text.
local function computeInfo(entry: Entry): Info
	local rarityId = ParkConfig.getRarityId(entry.d)
	local rarity = Rarities.get(rarityId)
	local size = ParkConfig.getModelSize(entry.d)
	local natural = DinoBuilder.scaleFor(entry.l, rarityId, entry.d, entry.f)
	local scale = ParkConfig.getDisplayScale(natural, size)
	local height = (if size then size[2] else 8) * scale
	local color = if rarity then rarity.color else Color3.new(1, 1, 1)

	-- Schild-Text gleich wie das Grössenschild der Begleiter und der Arena (DinoBuilder.nameplateText).
	local ok, text, lineCount = pcall(DinoBuilder.nameplateText, entry.d, {
		rarity = rarityId,
		variant = entry.v,
		level = entry.l,
		fossil = entry.f,
	})
	if not ok then
		-- Ersatz (alter Aufbau), falls DinoBuilder.nameplateText fehlt
		local colorHex = hex(color)
		local lines: { string } = {}
		if rarity and rarity.sizeLabel then
			table.insert(lines, `<b><font color="{colorHex}">{rarity.sizeLabel}</font></b>`)
		end
		table.insert(lines, `<b>{ParkConfig.getDisplayName(entry.d)}</b>`)
		local detail = `<font color="{colorHex}">{if rarity then rarity.displayName else rarityId}</font>`
		local variant = Variants.get(entry.v)
		if entry.v ~= "None" and variant then
			detail ..= ` · {variant.displayName}`
		end
		detail ..= ` · Lv {entry.l}`
		table.insert(lines, detail)
		text = table.concat(lines, "\n")
		lineCount = #lines
	end

	return {
		scale = scale,
		height = height,
		color = color,
		order = if rarity then rarity.order else 1,
		text = text,
		lines = lineCount,
	}
end

local function styleStatic(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function getPlotFolder(plot: PlotState): Folder
	local folder = plot.folder
	if folder then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "Plot_" .. tostring(plot.index)
	f.Parent = clientRoot
	plot.folder = f
	return f
end

---------------------------------------------------------------------------
-- Sockel, Schild, Modell
---------------------------------------------------------------------------

local function makeSign(pad: Part, info: Info, padHeight: number)
	local pc = ParkConfig.pad
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(200, 18 * info.lines + 10)
	gui.StudsOffsetWorldSpace = Vector3.new(0, padHeight / 2 + pc.trimHeight + info.height + ParkConfig.display.signMargin, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = S.signDistance
	gui.Active = false
	gui.Adornee = pad

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.RichText = true
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(240, 240, 245)
	label.TextWrapped = true
	label.Text = info.text
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	gui.Parent = pad
end

local function createView(plot: PlotState, slotIndex: number, key: string, entry: Entry?): View
	local pc = ParkConfig.pad
	local occupied = entry ~= nil
	local padHeight = if occupied then pc.heightOccupied else pc.heightEmpty
	local slotCF = plot.slotCFs[slotIndex]

	local pad = Instance.new("Part")
	pad.Name = key
	styleStatic(pad)
	pad.Size = Vector3.new(pc.size, padHeight, pc.size)
	pad.CFrame = slotCF * CFrame.new(0, padHeight / 2, 0)
	pad.Color = if occupied then pc.occupiedColor else pc.emptyColor

	local view: View = {
		plot = plot,
		key = key,
		slotIndex = slotIndex,
		sig = if entry then entrySig(entry) else nil,
		entry = entry,
		info = nil,
		pad = pad,
		padHeight = padHeight,
		dinoCFrame = slotCF * CFrame.new(0, padHeight + pc.trimHeight, 0) * CFrame.Angles(0, ParkConfig.display.facing, 0),
		model = nil,
		needsModel = false,
		alive = true,
		prompt = nil,
		promptConn = nil,
	}

	if entry then
		local info = computeInfo(entry)
		view.info = info
		local trim = Instance.new("Part")
		trim.Name = "Trim"
		styleStatic(trim)
		local trimSize = pc.size - 2 * pc.trimInset
		trim.Size = Vector3.new(trimSize, pc.trimHeight, trimSize)
		trim.CFrame = slotCF * CFrame.new(0, padHeight + pc.trimHeight / 2, 0)
		trim.Color = info.color
		if info.order >= pc.trimNeonFromOrder then
			trim.Material = Enum.Material.Neon
		end
		trim.Parent = pad
		makeSign(pad, info, padHeight)
		view.needsModel = true
	end

	pad.Parent = getPlotFolder(plot)
	plot.views[key] = view
	return view
end

local function setPrompt(view: View, want: boolean)
	if want and view.prompt == nil then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = string.format(ParkConfig.text.slotName, view.slotIndex)
		prompt.ActionText = if view.entry then ParkConfig.text.actionChange else ParkConfig.text.actionPlace
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = S.promptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = view.pad
		view.prompt = prompt
		view.promptConn = prompt.Triggered:Connect(function()
			slotSelected:Fire(view.key, myPlacements[view.key])
		end)
	elseif not want and view.prompt ~= nil then
		local conn = view.promptConn
		if conn then
			conn:Disconnect()
		end
		view.prompt:Destroy()
		view.prompt = nil
		view.promptConn = nil
	end
end

local function destroyView(view: View)
	view.alive = false
	view.needsModel = false
	rainbowViews[view] = nil
	local conn = view.promptConn
	if conn then
		conn:Disconnect()
		view.promptConn = nil
	end
	view.plot.views[view.key] = nil
	view.model = nil
	view.prompt = nil
	view.pad:Destroy()
end

local function destroyPlot(plot: PlotState)
	for _, view in plot.views do
		destroyView(view)
	end
	if plot.folder then
		plot.folder:Destroy()
		plot.folder = nil
	end
	plots[plot.index] = nil
end

local function buildModel(view: View)
	view.needsModel = false
	local entry = view.entry
	local info = view.info
	if not entry or not info then
		return
	end
	local ok, result = pcall(function()
		return DinoBuilder.build(entry.d, {
			variant = entry.v,
			scale = info.scale,
			level = entry.l,
			rarity = ParkConfig.getRarityId(entry.d),
			fossil = entry.f == true,
			ownerUserId = view.plot.userId,
			-- Das Grössenschild steht schon am Sockel (makeSign, gleicher Text), darum kein zweites am Modell.
			nameplate = false,
			detail = "low",
			animated = false,
			anchored = true,
			castShadow = S.castShadow,
			cframe = view.dinoCFrame,
			parent = view.pad,
		})
	end)
	if not ok then
		warn(`[ParkController] Modell für {entry.d} konnte nicht gebaut werden: {result}`)
		return
	end
	view.model = result :: Model
	if entry.v == "Rainbow" then
		rainbowViews[view] = true
	end
end

---------------------------------------------------------------------------
-- Auswahl der sichtbaren Plätze
---------------------------------------------------------------------------

--- Gleicher Dino, nur Level oder Fossil anders: Schild neu schreiben und das Modell sanft wachsen lassen
--- (Live-Wachstum, Fehler-Runde B 07.12.2026). Gibt false zurück, wenn neu gebaut werden muss.
local function growView(view: View, entry: Entry): boolean
	local old = view.entry
	if not old or old.d ~= entry.d or old.v ~= entry.v or view.info == nil then
		return false
	end
	local info = computeInfo(entry)
	view.entry = entry
	view.sig = entrySig(entry)
	view.info = info
	local sign = view.pad:FindFirstChild("Sign")
	if sign and sign:IsA("BillboardGui") then
		sign.Size = UDim2.fromOffset(200, 18 * info.lines + 10)
		sign.StudsOffsetWorldSpace = Vector3.new(
			0,
			view.padHeight / 2 + ParkConfig.pad.trimHeight + info.height + ParkConfig.display.signMargin,
			0
		)
		local label = sign:FindFirstChildOfClass("TextLabel")
		if label then
			label.Text = info.text
		end
	end
	local model = view.model
	if model then
		model:SetAttribute("Level", entry.l)
		model:SetAttribute("Fossil", entry.f == true)
		if DinoBuilder.Settings.useScaleTo then
			DinoBuilder.tweenScale(model, info.scale)
		else
			model:Destroy()
			view.model = nil
			view.needsModel = true
			table.insert(pendingBuilds, view)
		end
	end
	return true
end

local function ensureView(plot: PlotState, slotIndex: number, key: string, entry: Entry?): View
	local view = plot.views[key]
	local sig = if entry then entrySig(entry) else nil
	if view and entry and view.sig ~= sig and growView(view, entry) then
		return view
	end
	if view and view.sig ~= sig then
		destroyView(view)
		view = nil
	end
	if not view then
		view = createView(plot, slotIndex, key, entry)
	end
	return view :: View
end

local function reconcile()
	local focus = getFocus()
	if not focus then
		return
	end
	local hysteresis = ParkConfig.render.hysteresis
	local reach = S.dinoDistance + hysteresis

	-- 1) Kandidaten sammeln: belegte Plätze aller Parks und alle Plätze des eigenen Parks
	local candidates: { Candidate } = {}
	for _, plot in plots do
		if rectDistance(focus, plot) <= reach then
			local isMine = plot.userId == myUserId
			for slotIndex = 1, ParkConfig.slotCount do
				local key = slotKeys[slotIndex]
				local entry = plot.slots[key]
				if entry or isMine then
					local d = (plot.slotCFs[slotIndex].Position - focus).Magnitude
					local existing = plot.views[key] ~= nil
					if d <= (if existing then reach else S.dinoDistance) then
						table.insert(candidates, {
							plot = plot,
							slotIndex = slotIndex,
							key = key,
							entry = entry,
							d = d,
							sortKey = if existing then d - hysteresis else d,
						})
					end
				end
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.sortKey < b.sortKey
	end)

	-- 2) Die nächsten behalten (belegte nur bis maxDinos), Sockel und Interaktion anlegen
	local keep: { [PlotState]: { [string]: boolean } } = {}
	local builds: { View } = {}
	local dinoCount = 0
	for _, c in candidates do
		if c.entry then
			if dinoCount >= S.maxDinos then
				continue
			end
			dinoCount += 1
		end
		local set = keep[c.plot]
		if not set then
			set = {}
			keep[c.plot] = set
		end
		set[c.key] = true
		local view = ensureView(c.plot, c.slotIndex, c.key, c.entry)
		if view.needsModel then
			table.insert(builds, view)
		end
		if c.plot.userId == myUserId then
			setPrompt(view, c.d <= S.promptDistance)
		end
	end
	pendingBuilds = builds

	-- 3) Alles andere entfernen
	for _, plot in plots do
		local set = keep[plot]
		for key, view in plot.views do
			if not set or not set[key] then
				destroyView(view)
			end
		end
	end
end

local function stepBuilds()
	if #pendingBuilds == 0 then
		return
	end
	local t0 = os.clock()
	if t0 - lastBuildAt < S.buildInterval then
		return
	end
	local built = 0
	while built < S.buildsPerStep and #pendingBuilds > 0 do
		local view = table.remove(pendingBuilds, 1) :: View
		if view.alive and view.needsModel then
			buildModel(view)
			built += 1
			if os.clock() - t0 >= S.buildBudget then
				break
			end
		end
	end
	lastBuildAt = os.clock()
end

local function stepRainbow(dt: number)
	rainbowAcc += dt
	if rainbowAcc < 1 / ParkConfig.render.rainbowHz then
		return
	end
	rainbowAcc = 0
	local shift = (os.clock() * 0.2) % 1
	local count = 0
	for view in rainbowViews do
		local model = view.model
		if model and view.alive then
			count += 1
			if count > ParkConfig.render.rainbowMax then
				break
			end
			-- Shop-Ausbau 08.12.2026: versteinerte Modelle (Meteor-Nuke, ShopFxController/Petrify) bleiben grau
			if model:GetAttribute("Petrified") ~= true then
				DinoBuilder.setHueShift(model, shift)
			end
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
	stepBuilds()
	stepRainbow(dt)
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
	if index < 1 or index > ParkConfig.world.maxPlots then
		return
	end
	local existing = plots[index]
	if existing then
		if existing.userId == userId and existing.rev >= rev then
			return
		end
		destroyPlot(existing)
	end
	local slotCFs: { CFrame } = {}
	for i = 1, ParkConfig.slotCount do
		slotCFs[i] = ParkConfig.getSlotCFrame(index, i)
	end
	plots[index] = {
		index = index,
		userId = userId,
		name = if type(name) == "string" then name else "?",
		rev = rev,
		slots = sanitizeSlots(rawSlots),
		cf = ParkConfig.getPlotCFrame(index),
		slotCFs = slotCFs,
		folder = nil,
		views = {},
	}
	dirty = true
end

local function setMyState(plotIndex: any, placements: any)
	local map: { [string]: string } = {}
	if type(placements) == "table" then
		for key, uid in placements do
			if type(key) == "string" and type(uid) == "string" then
				map[key] = uid
			end
		end
	end
	myPlacements = map
	myPlotIndex = if type(plotIndex) == "number" then plotIndex else nil
	myStateEvent:Fire(map, myPlotIndex)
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
		setMyState(state.myPlotIndex, state.myPlacements)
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
	dirty = true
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
	remotes.Visit = Net.event("Park", "Visit")
	remotes.Return = Net.event("Park", "Return")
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
	remotes.MyState.OnClientEvent:Connect(function(plotIndex: any, placements: any)
		setMyState(plotIndex, placements)
		dirty = true
	end)
	remotes.Location.OnClientEvent:Connect(function(kind: any, ownerUserId: any, ownerName: any)
		if kind ~= "Lobby" and kind ~= "Park" then
			return
		end
		currentLocation = {
			kind = kind,
			ownerUserId = if type(ownerUserId) == "number" then ownerUserId else nil,
			ownerName = if type(ownerName) == "string" then ownerName else nil,
		}
		locationEvent:Fire(kind, currentLocation.ownerUserId, currentLocation.ownerName)
	end)
	remotes.Result.OnClientEvent:Connect(function(action: any, ok: any, message: any, slotKey: any)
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

function ParkController.visit(userId: number)
	local remote = remotes.Visit
	if remote then
		remote:FireServer(userId)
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
function ParkController.getMyPlacements(): { [string]: string }
	return myPlacements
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

--- Für Tests: wie viele Parks, Sockel, Modelle und Teile gerade gebaut sind.
function ParkController.getDebugCounts(): { plots: number, views: number, dinos: number, queued: number }
	local views, dinos = 0, 0
	local plotCount = 0
	for _, plot in plots do
		plotCount += 1
		for _, view in plot.views do
			views += 1
			if view.model then
				dinos += 1
			end
		end
	end
	return { plots = plotCount, views = views, dinos = dinos, queued = #pendingBuilds }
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
