--!strict
-- A camera and score strip for one surface. The ring owns the fight clock and actors.
local Players = game:GetService("Players")

local Display = {}

local INK = Color3.fromRGB(19, 24, 38)
local GOLD = Color3.fromRGB(255, 193, 65)
local RED = Color3.fromRGB(224, 43, 54)
local WHITE = Color3.fromRGB(255, 251, 236)
local TEAM = { Color3.fromRGB(65, 232, 199), Color3.fromRGB(255, 149, 64) }

type FrameState = {
	phase: string,
	attacker: number,
	elapsed: number,
	duration: number,
	heavy: boolean,
	ko: boolean,
	impact: number,
	hp: { number },
	damage: number,
}

local function panel(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
	local node = Instance.new("Frame")
	node.Name = name
	node.Position = UDim2.fromScale(x, y)
	node.Size = UDim2.fromScale(w, h)
	node.BackgroundColor3 = color
	node.BorderSizePixel = 0
	node.Parent = parent
	return node
end

local function label(parent: Instance, name: string, color: Color3): TextLabel
	local node = Instance.new("TextLabel")
	node.Name = name
	node.BackgroundTransparency = 1
	node.Text = ""
	node.TextColor3 = color
	node.TextScaled = true
	node.Font = Enum.Font.LuckiestGuy
	node.Size = UDim2.fromScale(0.96, 0.92)
	node.Position = UDim2.fromScale(0.02, 0.06)
	node.AutoLocalize = false
	node.Parent = parent
	return node
end

-- The original signs may replicate after the screen itself. Preserve their initial
-- state and guard against re-enabling while both surfaces occupy the same face.
local function suppressSign(part: BasePart): () -> ()
	local previous: { [SurfaceGui]: boolean } = {}
	local connections: { RBXScriptConnection } = {}
	local function hide(node: Instance)
		if node:IsA("SurfaceGui") and (node.Name == "SignGui" or node.Name == "ScreenGui") and previous[node] == nil then
			previous[node] = node.Enabled
			node.Enabled = false
			table.insert(connections, node:GetPropertyChangedSignal("Enabled"):Connect(function()
				if node.Enabled and node.Parent == part then
					node.Enabled = false
				end
			end))
		end
	end
	table.insert(connections, part.ChildAdded:Connect(hide))
	for _, node in part:GetChildren() do
		hide(node)
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		for node, enabled in previous do
			if node.Parent == part then
				node.Enabled = enabled
			end
		end
	end
end

local function smooth(n: number): number
	local t = math.clamp(n, 0, 1)
	return t * t * (3 - 2 * t)
end

Display.suppressSign = suppressSign -- auch für ArenaLive/TerminalTv

function Display.new(part: BasePart, center: Vector3, back: Vector3)
	assert(part.Name == "ArenaScreen", "Use the overhead arena board")
	local aspect = part.Size.X / part.Size.Y
	local right = (-back):Cross(Vector3.yAxis).Unit
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ArenaLiveBoard"
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local pixels = 840
	gui.CanvasSize = Vector2.new(pixels, math.round(pixels / aspect))
	gui.LightInfluence = 0
	gui.Brightness = 1.15
	gui.MaxDistance = 740
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local view = Instance.new("ViewportFrame")
	view.Name = "Arena"
	view.BorderSizePixel = 0
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.fromRGB(148, 203, 236)
	view.Ambient = Color3.fromRGB(164, 161, 162)
	view.LightColor = Color3.fromRGB(255, 241, 210)
	view.LightDirection = (-Vector3.yAxis - back * 0.65 + right * 0.5).Unit
	view.Parent = gui

	local camera = Instance.new("Camera")
	camera.Name = "TVCamera"
	camera.Parent = view
	view.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Name = "World"
	world.Parent = view
	local scenery = Instance.new("Folder")
	scenery.Name = "Scenery"
	scenery.Parent = view

	local header = panel(gui, "Score", 0, 0, 1, 0.215, INK)
	header.ZIndex = 2
	local live = panel(header, "Live", 0.43, 0, 0.14, 1, RED)
	label(live, "OnAir", WHITE).Text = "LIVE"

	local bars = {}
	for i = 1, 2 do
		local team = panel(header, if i == 1 then "Left" else "Right", if i == 1 then 0 else 0.57, 0, 0.43, 0.74, INK)
		local name = label(team, "Fighter", WHITE)
		local fill = panel(team, "Health", if i == 1 then 1 else 0, 1, 1, 0.35, TEAM[i])
		fill.AnchorPoint = Vector2.new(if i == 1 then 1 else 0, 0)
		bars[i] = { title = name, fill = fill }
	end

	local hit = label(gui, "Damage", GOLD)
	hit.ZIndex = 3
	hit.TextStrokeTransparency = 0
	hit.TextStrokeColor3 = INK
	hit.Size = UDim2.fromScale(0.18, 0.15)
	hit.Visible = false
	local result = panel(gui, "Result", 0, 0.83, 1, 0.17, INK)
	result.ZIndex = 3
	result.Visible = false
	local winner = label(result, "Winner", GOLD)

	local restore = suppressSign(part)
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local display = { gui = gui, world = world, scenery = scenery, camera = camera }

	function display:step(frame: FrameState, titles: { string }, now: number, height: number, width: number)
		local victory = frame.phase == "Victory"
		local side = if frame.attacker == -1 then 1 else 2
		local since = if frame.phase == "Strike" then frame.elapsed - frame.impact else -1
		local recoil = if since >= 0 then (1 - smooth(since / 0.29)) else 0
		for i, bar in bars do
			bar.title.Text = titles[i]
			bar.fill.Size = UDim2.fromScale(math.clamp(frame.hp[i] / 100, 0, 1), 0.35)
			bar.fill.BackgroundColor3 = if i ~= side and recoil > 0.65 then WHITE else TEAM[i]
		end
		hit.Visible = since >= 0 and since < 0.62
		if hit.Visible then
			hit.Text = if frame.ko then "KO!" else `-{frame.damage}`
			hit.TextColor3 = if frame.heavy or frame.ko then GOLD else WHITE
			hit.Position = UDim2.fromScale(if side == 1 then 0.74 else 0.08, 0.34 - since * 0.18)
			hit.TextTransparency = smooth((since - 0.39) / 0.23)
			hit.TextStrokeTransparency = hit.TextTransparency
		end
		result.Visible = victory
		if victory then
			winner.Text = `WINNER   {titles[side]}`
		end

		-- Keep the on-air camera seekable. Joining at any point, including mid-impact,
		-- yields the same framing without accumulated lerps or outstanding tweens.
		local opening = if frame.phase == "Intro" then 1 elseif frame.phase == "Run" then 1 - smooth(frame.elapsed / frame.duration) else 0
		local push = if victory then smooth(frame.elapsed / 1.25) else 0
		local focalWidth = width * (0.92 - 0.27 * push) + 12 + 122 * opening
		local visibleHeight = math.max(height * 1.64, focalWidth / aspect)
		local punch = if frame.ko then 0.06 elseif frame.heavy then 0.042 else 0.023
		local focus = center + right * (frame.attacker * push * width * 0.21)
			+ Vector3.yAxis * (height * 0.5 + visibleHeight * (0.10 - push * 0.08))
		local angle = math.sin(now * 0.51) * 0.095
		local eye = center + (back * math.cos(angle) + right * math.sin(angle)) * 260
			+ Vector3.yAxis * (78 + opening * 16 - push * 14)
		camera.CFrame = CFrame.lookAt(eye, focus)
		camera.FieldOfView = math.deg(2 * math.atan(visibleHeight * (1 - recoil * punch) / (2 * (eye - focus).Magnitude)))
	end

	function display:destroy()
		gui:Destroy()
		restore()
	end
	return display
end

return Display
