--!strict
--[[
	LobbyController/PortalLocks.luau – gesperrte Portale in der Lobby sichtbar machen (Welten-System, 07.12.2026).

	Nur Anzeige, nur lokal (nichts davon repliziert). Der SERVER entscheidet, ob gezogen werden darf (DrawService).
	Quelle: Spieler-Attribut WorldsUnlocked über UI/WorldLock.luau, dazu WorldLuck und Rebirths.
	mega fast-paced 08.12.2026: WorldsUnlocked enthält Etappen-IDs ("Trias_1,Trias_2,Jura_1", Worlds.decode). Ein
	Lobby-Portal (Welt-ID) ist offen, sobald seine Etappe I offen ist (WorldLock.isLocked mit der Welt-ID). Die
	Schwelle auf dem Schild skaliert mit dem Rebirth (WorldLock.lockedShort = Worlds.lockedText(id, Rebirths));
	ändert sich Rebirths (z. B. nach einem Rebirth), werden alle Schilder neu gezeichnet (WorldLock.onChanged).

	Für jedes gesperrte Portal (Zonen-Model mit Attribut PortalId, Zone "Portal_<Id>"):
	  - dunkle, lokale Scheibe ("Schleier") vor der leuchtenden Portalfläche (Teil "Plane" aus PortalBuilder)
	  - Licht der Portalfläche aus, Portal-Kugeln (Tag LobbySwirl) unsichtbar (LocalTransparencyModifier)
	  - BillboardGui mit Schloss, "GESPERRT", "Ab X Glück" (Worlds.lockedText) und dem eigenen Welten-Glück
	Geht die Welt auf, blendet der Schleier aus und alles wird zurückgesetzt.

	    PortalLocks.add(model)     -- vom LobbyController bei neuer Zone (auch Streaming)
	    PortalLocks.remove(model)
	    PortalLocks.start()        -- Attribute beobachten, regelmässig nachprüfen (Streaming)

	Fehlt WorldsUnlocked (alter Server, Laden), bleibt alles offen (WorldLock.isLocked = false).

	UI-Stil-Runde 08.12.2026 (Roblox-Simulator-Stil, nur Darstellung): Schild als dunkles Feld mit dickem Rand,
	oben ein roter Kreis mit 🔒, "GESPERRT" in Titelschrift, die Schwelle als gelbe Pille ("Ab 550 Glück") und
	darunter "🍀 Dein Glück: …". Farben und Schrift aus UI/Theme (Ersatzwerte, falls Theme fehlt).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local uiFolder = script.Parent.Parent.Parent:WaitForChild("UI")
local WorldLock = require(uiFolder:WaitForChild("WorldLock") :: ModuleScript)

-- Theme (nur lesen): Farben und Titelschrift. Fehlt es, gelten die Ersatzwerte (= Theme-Werte vom 08.12.2026).
local themeColors: { [string]: any } = {}
local themeTitleFont: Enum.Font = Enum.Font.FredokaOne
do
	local themeModule = uiFolder:FindFirstChild("Theme")
	if themeModule and themeModule:IsA("ModuleScript") then
		local ok, theme = pcall(require, themeModule :: ModuleScript)
		if ok and type(theme) == "table" then
			local t: any = theme
			if type(t.colors) == "table" then
				themeColors = t.colors
			end
			if type(t.font) == "table" and typeof(t.font.title) == "EnumItem" then
				themeTitleFont = t.font.title
			end
		end
	end
end

local function themeColor(key: string, fallback: Color3): Color3
	local value = themeColors[key]
	return if typeof(value) == "Color3" then value else fallback
end

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Name des Teils mit der Portalfläche (PortalBuilder) und des Kugel-Tags.
	planeName = "Plane",
	swirlTag = "LobbySwirl",
	--- Schleier: Farbe, Durchsicht, Zugabe zur Grösse der Portalfläche (Studs), Tiefe nach hinten.
	-- STUDIO-TEST: Deckt der Schleier Portalfläche und Rückseite ab (PlaneBack liegt 1,2 Studs dahinter)?
	veilColor = themeColor("overlay", Color3.fromRGB(8, 12, 30)), -- UI-Stil-Runde: dunkles Blau statt Grau
	veilTransparency = 0.12,
	veilMargin = 0.4,
	veilDepth = 2.6,
	veilBackOffset = 0.6,
	--- Schild: Grösse in Studs (wird mit der Entfernung kleiner), Höhe über der Mitte, Sichtweite.
	-- STUDIO-TEST: Grösse und Lesbarkeit vom Platz aus (ca. 100 Studs entfernt), AlwaysOnTop über Spielern ok?
	-- STUDIO-TEST: Nach einigen Rebirths sind die Schwellen 5-6-stellig ("Ab 12'000 Glück"): Zeile "Short" noch
	-- lesbar (TextScaled)? Nach einem Rebirth springen die Schilder auf die neuen Schwellen?
	billboardSize = UDim2.fromScale(13, 8),
	billboardOffset = Vector3.new(0, 1, 0),
	billboardMaxDistance = 240,
	-- UI-Stil-Runde 08.12.2026: Farben aus Theme (Schild, Rand, Schloss-Kreis, Schwellen-Pille, Text)
	-- STUDIO-TEST: Ränder (UIStroke in Pixeln) aus 100 Studs Entfernung nicht zu dick für die kleine Schrift?
	panelColor = themeColor("panelDark", Color3.fromRGB(22, 46, 112)),
	outlineColor = themeColor("outline", Color3.fromRGB(12, 16, 38)),
	lockCircleColor = themeColor("danger", Color3.fromRGB(240, 62, 62)),
	lockColor = themeColor("accent", Color3.fromRGB(255, 188, 30)), -- Schwellen-Pille
	textColor = themeColor("text", Color3.fromRGB(255, 255, 255)),
	mutedColor = themeColor("textDim", Color3.fromRGB(196, 214, 248)),
	--- Freischalten: Ausblenden des Schleiers (Sekunden).
	unlockFadeSeconds = 1.2,
	--- So oft (Sekunden) nachprüfen, ob Teile nachgestreamt wurden.
	recheckSeconds = 2,
}

type Entry = {
	model: Model,
	portalId: string,
	locked: boolean,
	plane: BasePart?,
	veil: BasePart?,
	billboard: BillboardGui?,
	haveLabel: TextLabel?,
	shortLabel: TextLabel?,
	lights: { [Light]: boolean },
	swirls: { [BasePart]: number },
}

local PortalLocks = {}

local player = Players.LocalPlayer
local entries: { [Model]: Entry } = {}
local folder: Folder? = nil
local started = false

local function getFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "LobbyPortalLocks"
	created.Parent = Workspace
	folder = created
	return created
end

local function findPlane(model: Model): BasePart?
	local plane = model:FindFirstChild(SETTINGS.planeName, true)
	if plane and plane:IsA("BasePart") then
		return plane
	end
	return nil
end

local function anchorOf(model: Model): BasePart?
	local anchor = model:FindFirstChild("PromptAnchor")
	if anchor and anchor:IsA("BasePart") then
		return anchor
	end
	return model.PrimaryPart
end

--- Runde Ecken (Anteil der kürzeren Seite, 0.5 = Kreis/Pille).
local function addCorner(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

--- Dunkler Rahmen (UIStroke Border).
local function addStroke(parent: Instance, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = SETTINGS.outlineColor
	stroke.Thickness = thickness
	stroke.Parent = parent
end

--- Verlauf wie Theme.gradients.button (oben volle Farbe, unten dunkler).
local function addGradient(parent: Instance)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 240, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
	})
	gradient.Parent = parent
end

--- Schloss (UI-Stil-Runde 08.12.2026): roter Kreis mit dickem dunklem Rand und 🔒 oben auf dem Schild.
local function buildLock(parent: Instance)
	local holder = Instance.new("Frame")
	holder.Name = "Lock"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(0.5, 0)
	holder.Size = UDim2.fromScale(0.36, 0.36)
	holder.BackgroundColor3 = SETTINGS.lockCircleColor
	holder.BorderSizePixel = 0
	holder.ZIndex = 3
	holder.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = holder
	addCorner(holder, 0.5)
	addStroke(holder, 3)
	addGradient(holder)

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.52)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.Font = themeTitleFont
	icon.Text = "🔒"
	icon.TextScaled = true
	icon.ZIndex = 4
	icon.Parent = holder
end

--- Text mit dunklem Rand (UIStroke "Contextual" wie Kit), Titelschrift oder GothamBold.
local function textLabel(parent: Instance, name: string, text: string, y: number, height: number, color: Color3, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.9, height)
	label.Font = font
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.ZIndex = 3
	local outline = Instance.new("UIStroke")
	outline.Name = "TextOutline"
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.LineJoinMode = Enum.LineJoinMode.Round
	outline.Color = SETTINGS.outlineColor
	outline.Thickness = 2
	outline.Parent = label
	label.Parent = parent
	return label
end

local function buildBillboard(entry: Entry, adornee: BasePart): BillboardGui
	local board = Instance.new("BillboardGui")
	board.Name = "PortalLock_" .. entry.portalId
	board.Adornee = adornee
	board.Size = SETTINGS.billboardSize
	board.StudsOffset = SETTINGS.billboardOffset
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = SETTINGS.billboardMaxDistance
	board.ResetOnSpawn = false
	board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Schild: dunkles Feld (unten 80 %), das Schloss sitzt halb darüber
	local sign = Instance.new("Frame")
	sign.Name = "Sign"
	sign.AnchorPoint = Vector2.new(0.5, 0)
	sign.Position = UDim2.fromScale(0.5, 0.2)
	sign.Size = UDim2.fromScale(0.96, 0.8)
	sign.BackgroundColor3 = SETTINGS.panelColor
	sign.BackgroundTransparency = 0.05
	sign.BorderSizePixel = 0
	sign.ZIndex = 1
	sign.Parent = board
	addCorner(sign, 0.14)
	addStroke(sign, 3)
	local signGradient = Instance.new("UIGradient")
	signGradient.Rotation = 90
	signGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 195))
	signGradient.Parent = sign
	buildLock(board)
	textLabel(board, "Locked", "GESPERRT", 0.37, 0.17, SETTINGS.textColor, themeTitleFont)
	-- Schwelle als gelbe Pille ("Ab 550 Glück"), weisse Titelschrift mit Rand
	local pill = Instance.new("Frame")
	pill.Name = "ShortPill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.fromScale(0.5, 0.56)
	pill.Size = UDim2.fromScale(0.82, 0.22)
	pill.BackgroundColor3 = SETTINGS.lockColor
	pill.BorderSizePixel = 0
	pill.ZIndex = 2
	pill.Parent = board
	addCorner(pill, 0.5)
	addStroke(pill, 3)
	addGradient(pill)
	local short = textLabel(pill, "Short", WorldLock.lockedShort(entry.portalId), 0.08, 0.84, SETTINGS.textColor, themeTitleFont)
	short.Size = UDim2.fromScale(0.88, 0.84)
	entry.shortLabel = short
	entry.haveLabel = textLabel(board, "Have", "", 0.81, 0.14, SETTINGS.mutedColor, Enum.Font.GothamBold)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	board.Parent = if playerGui then playerGui else getFolder()
	return board
end

local function updateTexts(entry: Entry)
	if entry.shortLabel then
		entry.shortLabel.Text = WorldLock.lockedShort(entry.portalId)
	end
	if entry.haveLabel then
		local luck = WorldLock.worldLuck()
		entry.haveLabel.Text = if luck ~= nil
			then `🍀 Dein {WorldLock.Worlds.texts.luckName}: {WorldLock.formatInteger(luck)}`
			else ""
	end
end

--- Licht der Portalfläche und Kugeln abschalten (alte Werte merken) bzw. zurücksetzen. Fackeln bleiben an.
local function dimPortal(entry: Entry, on: boolean)
	if on then
		local plane = entry.plane
		for _, inst in entry.model:GetDescendants() do
			if inst:IsA("Light") and plane ~= nil and inst:IsDescendantOf(plane) and entry.lights[inst] == nil then
				entry.lights[inst] = inst.Enabled
				inst.Enabled = false
			elseif inst:IsA("BasePart") and CollectionService:HasTag(inst, SETTINGS.swirlTag) and entry.swirls[inst] == nil then
				entry.swirls[inst] = inst.LocalTransparencyModifier
				inst.LocalTransparencyModifier = 1
			end
		end
	else
		for light, enabled in entry.lights do
			if light.Parent then
				light.Enabled = enabled
			end
		end
		for part, value in entry.swirls do
			if part.Parent then
				part.LocalTransparencyModifier = value
			end
		end
		table.clear(entry.lights)
		table.clear(entry.swirls)
	end
end

local function clearVisuals(entry: Entry, animate: boolean)
	local veil = entry.veil
	local board = entry.billboard
	entry.veil = nil
	entry.billboard = nil
	entry.haveLabel = nil
	entry.shortLabel = nil
	entry.plane = nil
	dimPortal(entry, false)
	if board then
		board:Destroy()
	end
	if veil then
		if animate then
			local tween = TweenService:Create(veil, TweenInfo.new(SETTINGS.unlockFadeSeconds, Enum.EasingStyle.Sine), { Transparency = 1 })
			tween.Completed:Connect(function()
				veil:Destroy()
			end)
			tween:Play()
		else
			veil:Destroy()
		end
	end
end

local function buildVisuals(entry: Entry)
	local plane = findPlane(entry.model)
	local adornee: BasePart? = plane or anchorOf(entry.model)
	if adornee == nil then
		return -- noch nicht gestreamt: nächster Durchlauf
	end
	if plane then
		local veil = Instance.new("Part")
		veil.Name = "Veil_" .. entry.portalId
		veil.Anchored = true
		veil.CanCollide = false
		veil.CanQuery = false
		veil.CanTouch = false
		veil.CastShadow = false
		veil.Material = Enum.Material.SmoothPlastic
		veil.Color = SETTINGS.veilColor
		veil.Transparency = SETTINGS.veilTransparency
		veil.Size = Vector3.new(plane.Size.X + SETTINGS.veilMargin, plane.Size.Y + SETTINGS.veilMargin, SETTINGS.veilDepth)
		veil.CFrame = plane.CFrame * CFrame.new(0, 0, SETTINGS.veilBackOffset)
		veil.Parent = getFolder()
		entry.veil = veil
	end
	entry.plane = plane
	entry.billboard = buildBillboard(entry, adornee)
	dimPortal(entry, true)
	updateTexts(entry)
end

--- Zustand eines Portals an das Attribut angleichen (idempotent).
local function apply(entry: Entry, animate: boolean)
	local locked = WorldLock.isLocked(entry.portalId)
	if not locked then
		if entry.locked or entry.billboard or entry.veil then
			clearVisuals(entry, animate)
		end
		entry.locked = false
		return
	end
	entry.locked = true
	local plane = findPlane(entry.model)
	local billboard = entry.billboard
	local stale = billboard == nil
		or billboard.Parent == nil
		or (plane ~= nil and entry.plane ~= plane)
		or (entry.veil ~= nil and (entry.veil :: BasePart).Parent == nil)
	if stale then
		clearVisuals(entry, false)
		buildVisuals(entry)
	else
		-- nachgestreamte Kugeln/Lichter ebenfalls abdunkeln
		dimPortal(entry, true)
		updateTexts(entry)
	end
end

function PortalLocks.add(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local portalId = model:GetAttribute("PortalId")
	if type(portalId) ~= "string" or entries[model] ~= nil then
		return
	end
	local entry: Entry = {
		model = model,
		portalId = portalId,
		locked = false,
		plane = nil,
		veil = nil,
		billboard = nil,
		haveLabel = nil,
		shortLabel = nil,
		lights = {},
		swirls = {},
	}
	entries[model] = entry
	if started then
		apply(entry, false)
	end
end

function PortalLocks.remove(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local entry = entries[model]
	if entry then
		clearVisuals(entry, false)
		entries[model] = nil
	end
end

local function refreshAll(animate: boolean)
	for model, entry in entries do
		if model.Parent == nil then
			clearVisuals(entry, false)
			entries[model] = nil
		else
			local ok, err = pcall(apply, entry, animate)
			if not ok then
				warn(`[LobbyController] Portal-Sperre {entry.portalId}: {err}`)
			end
		end
	end
end

function PortalLocks.start()
	if started then
		return
	end
	started = true
	WorldLock.onChanged(function()
		refreshAll(true)
	end)
	refreshAll(false)
	task.spawn(function()
		while true do
			task.wait(SETTINGS.recheckSeconds)
			refreshAll(false)
		end
	end)
end

--- true, wenn das Portal in der Lobby gerade als gesperrt angezeigt wird.
function PortalLocks.isShownLocked(portalId: string): boolean
	for _, entry in entries do
		if entry.portalId == portalId then
			return entry.locked
		end
	end
	return false
end

return PortalLocks
