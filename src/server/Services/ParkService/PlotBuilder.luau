--!strict
--[[
	PlotBuilder – baut die leichte Hülle einer Park-Parzelle auf dem Server (Klotz-Stil):
	Boden, Weg, Zaun mit Sperrwand, Tor mit Schild "Park von <Name>".

	Bewusst wenige Teile (15 pro Parzelle). Sockel, Dinos und Dino-Schilder baut der Client
	selbst (siehe docs/systeme/Park.md), sonst würden bis zu 40 × 60 Dino-Modelle an alle repliziert.

	Alle Masse stehen in Config/Park.luau.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)

local PlotBuilder = {}

local function getRoot(): Instance
	local name = ParkConfig.world.folderName
	local existing = Workspace:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

--- Legt den Ordner im Workspace an (vor dem ersten Spieler aufrufen).
function PlotBuilder.init()
	getRoot()
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	collide: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = collide
	part.CanTouch = false
	part.CanQuery = collide
	part.Parent = parent
	return part
end

local function addSignGui(beam: Part, face: Enum.NormalId, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign_" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = beam

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = ParkConfig.colors.signText
	label.TextScaled = true
	label.TextWrapped = false
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
end

--- Baut Parzelle `plotIndex` für einen Besitzer. Gibt das Modell zurück (Parent = Workspace.Parks).
function PlotBuilder.build(plotIndex: number, ownerName: string, ownerUserId: number): Model
	local layout = ParkConfig.layout
	local colors = ParkConfig.colors
	local width = ParkConfig.plotWidth
	local depth = ParkConfig.plotDepth
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local thickness = layout.fenceThickness
	local fenceH = layout.fenceHeight
	local barrierH = layout.barrierHeight
	local gate = layout.entranceWidth

	local model = Instance.new("Model")
	model.Name = "Plot_" .. tostring(plotIndex)
	model:SetAttribute("PlotIndex", plotIndex)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	-- Boden (Oberkante = Y 0 der Parzelle) und Weg vom Tor zu den Plätzen
	local floor = makePart(model, "Floor", Vector3.new(width, 1, depth), base * CFrame.new(0, -0.5, 0), colors.floor, true)
	floor.CastShadow = false
	local aisle = layout.frontAisle
	local path = makePart(
		model,
		"Path",
		Vector3.new(gate, 0.2, aisle),
		base * CFrame.new(0, 0.1, depth / 2 - aisle / 2),
		colors.path,
		false
	)
	path.CastShadow = false

	-- Zaun: sichtbare Wand + unsichtbare Sperrwand darüber. Vorn zwei Stücke mit Lücke (Tor).
	local function fence(name: string, size: Vector3, localPos: Vector3)
		makePart(model, name, size, base * CFrame.new(localPos + Vector3.new(0, fenceH / 2, 0)), colors.fence, true)
		local barrier = makePart(
			model,
			name .. "Barrier",
			Vector3.new(size.X, barrierH, size.Z),
			base * CFrame.new(localPos + Vector3.new(0, fenceH + barrierH / 2, 0)),
			colors.fence,
			true
		)
		barrier.Transparency = 1
		barrier.CastShadow = false
	end
	fence("FenceBack", Vector3.new(width, fenceH, thickness), Vector3.new(0, 0, -depth / 2 + thickness / 2))
	fence("FenceLeft", Vector3.new(thickness, fenceH, depth), Vector3.new(-width / 2 + thickness / 2, 0, 0))
	fence("FenceRight", Vector3.new(thickness, fenceH, depth), Vector3.new(width / 2 - thickness / 2, 0, 0))
	local frontWidth = (width - gate) / 2
	local frontX = gate / 2 + frontWidth / 2
	local frontZ = depth / 2 - thickness / 2
	fence("FenceFrontLeft", Vector3.new(frontWidth, fenceH, thickness), Vector3.new(-frontX, 0, frontZ))
	fence("FenceFrontRight", Vector3.new(frontWidth, fenceH, thickness), Vector3.new(frontX, 0, frontZ))

	-- Tor: zwei Pfeiler und ein Balken mit dem Namensschild (aussen und innen lesbar)
	local pillarH = 12
	local pillarX = gate / 2 + 1.5
	for _, side in { -1, 1 } do
		makePart(
			model,
			if side < 0 then "PillarLeft" else "PillarRight",
			Vector3.new(3, pillarH, 3),
			base * CFrame.new(side * pillarX, pillarH / 2, frontZ),
			colors.pillar,
			true
		)
	end
	local beam = makePart(
		model,
		"GateSign",
		Vector3.new(gate + 6, 4, 2.5),
		base * CFrame.new(0, pillarH + 2, frontZ),
		colors.beam,
		false
	)
	local title = string.format(ParkConfig.text.signTitle, ownerName)
	addSignGui(beam, Enum.NormalId.Back, title) -- Blick von aussen (+Z)
	addSignGui(beam, Enum.NormalId.Front, title) -- Blick von innen

	model.Parent = getRoot()
	return model
end

return PlotBuilder
