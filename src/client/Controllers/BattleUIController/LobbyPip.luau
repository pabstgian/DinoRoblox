--!strict
--[[
	BattleUIController/LobbyPip.luau – kleines Live-Bild der LOBBY im Kampf (14.12.2026, Wunsch des Nutzers: "oben links
	sollte die Lobby zu sehen sein"; in externen Arenen war dort nur ein leeres Fenster).

	Die Kampfarena liegt oft nicht neben der Lobby. Die Kamera im Kampf zeigt deshalb nur die Arena. Dieses Bild zeigt
	die Lobby des Zeitalters, in dem der Spieler zuletzt war, unabhängig vom Kampfort:
	- Die Mitte der Lobby kommt aus Config/Map (Map.getAgeOrigin). Sie wird laufend aus der Figur gemerkt, solange sie
	  in der Nähe einer Lobby steht (also vor dem Kampf, wenn die Figur noch in der Lobby ist).
	- Beim ersten Mal wird eine Kopie der Teile im Umkreis (S.radius) in einen ViewportFrame kopiert, in Häppchen
	  (S.batch Teile pro Frame). Terrain (Boden) wird nicht kopiert; dafür liegt eine grüne Platte unter der Lobby.
	- Die Kamera steht erhöht über der Lobby-Mitte. Die Kopie wird nur neu gebaut, wenn sich die Lobby ändert.

	Verwendung (Hud.lua):
	    local pip = LobbyPip.new(root, { position = UDim2.fromOffset(x, y), size = Vector2.new(w, h) })
	    pip.destroy()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Map") :: ModuleScript) :: any
local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript) :: any

local S = {
	--- Umkreis um die Lobby-Mitte (Studs), der kopiert wird.
	radius = 120,
	--- Obergrenze kopierter Teile (Handy).
	maxParts = 1600,
	--- Teile pro Frame beim Kopieren.
	batch = 120,
	--- Lobby-Mitte merken, wenn die Figur höchstens so weit davon entfernt ist (Studs).
	nearLobby = 150,
	--- Neuaufbau, wenn sich die Lobby-Mitte um mehr als das verschiebt (anderes Zeitalter).
	rebuildDistance = 40,
	fov = 55,
	camOffset = Vector3.new(0, 58, 96),
	lookHeight = 6,
	ground = Color3.fromRGB(116, 188, 96),
	keep = { Decal = true, Texture = true, SpecialMesh = true, SurfaceAppearance = true },
	sampleInterval = 0.5,
}

local LobbyPip = {}

--- Letzte bekannte Lobby-Mitte (nil = noch nie in einer Lobby gewesen).
local knownCenter: Vector3? = nil
local lastSample = 0
local pips: { any } = {}

local function nearestLobbyCenter(position: Vector3): Vector3?
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, age in Map.ages do
		local o = Map.getAgeOrigin(age.id)
		local d = Vector3.new(o.X - position.X, 0, o.Z - position.Z).Magnitude
		if d < bestDistance then
			best = o
			bestDistance = d
		end
	end
	if best ~= nil and bestDistance <= S.nearLobby then
		return best
	end
	return nil
end

local function sampleCenter()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local found = nearestLobbyCenter(root.Position)
		if found ~= nil then
			knownCenter = found
		end
	end
end

--- Teile für die Kopie einsammeln (einmal pro Aufbau, Reihenfolge nach Abstand zur Mitte).
local function collect(center: Vector3): { BasePart }
	local list: { { part: BasePart, d: number } } = {}
	local root = Workspace:FindFirstChild("MapNeu") or Workspace
	for _, inst in root:GetDescendants() do
		if inst:IsA("BasePart") and inst.Name ~= "Terrain" and inst.Transparency < 0.95 then
			local d = (inst.Position - center).Magnitude
			if d <= S.radius then
				table.insert(list, { part = inst, d = d })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out: { BasePart } = {}
	for i = 1, math.min(#list, S.maxParts) do
		out[i] = list[i].part
	end
	return out
end

local function strip(clone: BasePart)
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanQuery = false
	clone.CanTouch = false
	clone.CastShadow = false
	for _, child in clone:GetDescendants() do
		if not S.keep[child.ClassName] and not child:IsA("BasePart") then
			child:Destroy()
		end
	end
end

local function build(pip: any, center: Vector3)
	pip.clear()
	pip.builtFor = center
	local source = collect(center)
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.CanCollide = false
	ground.CanQuery = false
	ground.CastShadow = false
	ground.Size = Vector3.new(S.radius * 2, 1, S.radius * 2)
	ground.CFrame = CFrame.new(center + Vector3.new(0, -0.5, 0))
	ground.Color = S.ground
	ground.Material = Enum.Material.Grass
	ground.Parent = pip.world
	local token = pip.token + 1
	pip.token = token
	task.spawn(function()
		local index = 0
		while index < #source do
			if pip.token ~= token or pip.frame.Parent == nil then
				return
			end
			for _ = 1, S.batch do
				index += 1
				local part = source[index]
				if part == nil then
					break
				end
				local clone = part:Clone()
				strip(clone)
				clone.Parent = pip.world
			end
			RunService.Heartbeat:Wait()
		end
	end)
	local camera = pip.camera
	camera.CFrame = CFrame.lookAt(center + S.camOffset, center + Vector3.new(0, S.lookHeight, 0))
end

--- Erzeugt ein Lobby-Bild im Elternteil. opts.position (UDim2) und opts.size (Vector2).
function LobbyPip.new(parent: Instance, opts: { [string]: any }): any
	local frame = Instance.new("Frame")
	frame.Name = "LobbyPip"
	frame.Position = opts.position or UDim2.fromOffset(0, 0)
	frame.Size = UDim2.fromOffset((opts.size :: Vector2).X, (opts.size :: Vector2).Y)
	frame.BackgroundColor3 = Color3.fromRGB(40, 60, 46)
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.ZIndex = 2
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = if Theme.colors and Theme.colors.outline then Theme.colors.outline else Color3.fromRGB(24, 28, 36)
	stroke.Thickness = 3
	stroke.Parent = frame

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "View"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(170, 166, 160)
	viewport.LightColor = Color3.fromRGB(255, 246, 232)
	viewport.ZIndex = 2
	viewport.Parent = frame
	local world = Instance.new("WorldModel")
	world.Name = "World"
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = S.fov
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local label = Instance.new("TextLabel")
	label.Name = "Caption"
	label.Size = UDim2.new(1, 0, 0, 22)
	label.Position = UDim2.new(0, 0, 1, -22)
	label.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = "LOBBY"
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextSize = 14
	label.ZIndex = 3
	label.Parent = frame

	local pip: any = { frame = frame, world = world, camera = camera, token = 0, builtFor = nil }
	pip.clear = function()
		pip.token += 1
		for _, child in world:GetChildren() do
			child:Destroy()
		end
	end
	pip.update = function()
		local center = knownCenter
		if center == nil then
			return
		end
		local built = pip.builtFor :: Vector3?
		if built == nil or (built - center).Magnitude > S.rebuildDistance then
			build(pip, center)
		end
	end
	pip.destroy = function()
		pip.clear()
		frame:Destroy()
	end
	table.insert(pips, pip)
	pip.update()
	return pip
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastSample >= S.sampleInterval then
		lastSample = now
		sampleCenter()
	end
	for i = #pips, 1, -1 do
		local pip = pips[i]
		if pip.frame.Parent == nil then
			table.remove(pips, i)
		else
			pip.update()
		end
	end
end)

return LobbyPip
