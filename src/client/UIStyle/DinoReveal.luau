--!nonstrict
--[[
	UIStyle/DinoReveal – 21.12.2026 (Wunsch des Nutzers): grosses Bild, wenn man den Gratis-Dino einsammelt.

	Vollbild: der Dino brüllt gross in die Kamera (echtes Modell mit offenem Maul), dahinter Lichtstrahlen, Glühen,
	Funken und Druckwellen, dazu Name, Schilder und ein Knopf. Schliesst nur mit dem Knopf.

	    DinoReveal.show({ dinoId = "Giganotosaurus", variant = "Shadow", title = "FREE DINO!", name = "Giganotosaurus",
	                      tags = { "LIMITED", "SHADOW" }, buttonText = "AWESOME!", onClose = function() end }) --> true

	Die Kamera ist auf den Giganotosaurus eingestellt (CAMERA, Modell mit Massstab 1, Blick nach -Z). Für andere Dinos rückt
	sie nach der Grösse des Modells weiter weg oder näher.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent
local UI: any = require(script.Parent:WaitForChild("Kit") :: ModuleScript)
local Aura: any = require(script.Parent:WaitForChild("Aura") :: ModuleScript)

local DinoReveal = {}

local CAMERA = {
	from = Vector3.new(-4.6, 3.3, -15.6),
	look = Vector3.new(0, 4.35, -6.5),
	fov = 40,
	--- Länge und Höhe des Giganotosaurus, für die der Blick gilt
	refSize = Vector3.new(2.72, 7.1, 20.7),
}
local ROAR_SECONDS = 4.4
local VIOLET, MAGENTA, RED = Color3.fromRGB(150, 70, 255), Color3.fromRGB(255, 60, 200), Color3.fromRGB(255, 40, 70)
local WHITE = Color3.new(1, 1, 1)

local open: Frame? = nil

local function buildModel(world: Instance, dinoId: string, variant: string): Model?
	local modules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules")
	local DB: any = require(modules:WaitForChild("DinoBuilder") :: ModuleScript)
	local model = DB.build(dinoId, { variant = variant, scale = 1, detail = "full", animated = true, castShadow = false })
	pcall(function()
		CollectionService:RemoveTag(model, DB.Settings.tag)
	end)
	model:PivotTo(CFrame.new())
	model.Parent = world
	pcall(function()
		local Animations: any = require(ReplicatedStorage.Shared:WaitForChild("Animations") :: ModuleScript)
		Animations.play(model, "Idle", { profile = { jawRoar = 0.84 } })
		Animations.play(model, "Roar", { loop = true, duration = ROAR_SECONDS, intensity = 1 })
	end)
	return model
end

--- Zeigt das Bild. Rückgabe false, wenn das Modell nicht gebaut werden konnte (dann zeigt der Aufrufer sein altes Fenster).
function DinoReveal.show(opts: { [string]: any }): boolean
	if open then
		open:Destroy()
		open = nil
	end
	local root = UI.screen("dialogs")
	local phone = UI.isCompact() or UI.getViewport().Y < 520

	local holder: Frame = UI.new("Frame", {
		Name = "DinoReveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 60,
		Visible = false,
	}, root)

	-- Fläche über den ganzen Bildschirm (auch hinter der Roblox-Leiste), fängt Klicks ab
	local cover = Instance.new("TextButton")
	cover.Name = "Cover"
	cover.Text = ""
	cover.AutoButtonColor = false
	cover.Modal = true
	cover.BorderSizePixel = 0
	cover.BackgroundColor3 = Color3.fromRGB(38, 8, 86)
	cover.Position = UDim2.fromOffset(-2000, -2000)
	cover.Size = UDim2.new(1, 4000, 1, 4000)
	cover.ZIndex = 1
	cover.Parent = holder
	local sky = UI.new("Frame", {
		Name = "Sky",
		Position = UDim2.new(0, -2000, 0, 0),
		Size = UDim2.new(1, 4000, 1, 0),
		BackgroundColor3 = WHITE,
		ZIndex = 2,
	}, holder)
	local skyColor = Instance.new("UIGradient")
	skyColor.Rotation = 90
	skyColor.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 8, 86)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(150, 36, 200)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(214, 40, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(38, 8, 86)),
	})
	skyColor.Parent = sky

	local stage: Frame = UI.new("Frame", { Name = "Stage", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, holder)
	local back: Frame = UI.new("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, stage)

	-- Helles Licht hinter dem Kopf: der schwarze Shadow-Dino hebt sich klar ab
	local function light(color: Color3, strength: number, size: number, x: number, y: number, z: number): Frame
		local g = Aura.glow(back, color, strength, z)
		g.Position = UDim2.fromScale(x, y)
		g.Size = UDim2.fromScale(size, size)
		UI.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, g)
		return g
	end
	local halo = light(Color3.fromRGB(255, 150, 240), 0.95, 1.7, 0.5, 0.42, 2)
	local core = light(Color3.fromRGB(255, 235, 255), 0.85, 0.95, 0.47, 0.42, 3)

	-- Dino
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Dino"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 0.88)
	viewport.Ambient = Color3.fromRGB(176, 140, 210)
	viewport.LightColor = Color3.fromRGB(255, 214, 255)
	viewport.LightDirection = Vector3.new(0.7, -1, 0.6)
	viewport.ZIndex = 5
	viewport.Parent = stage
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local ok, model = pcall(buildModel, world, opts.dinoId, opts.variant or "None")
	if not ok or typeof(model) ~= "Instance" then
		warn(`[DinoReveal] Modell {tostring(opts.dinoId)}: {tostring(model)}`)
		holder:Destroy()
		return false
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = CAMERA.fov
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local size = (model :: Model):GetExtentsSize()
	local grow = math.clamp(math.max(size.Y / CAMERA.refSize.Y, size.Z / CAMERA.refSize.Z), 0.3, 4)
	local from, look = CAMERA.from * grow, CAMERA.look * grow

	local front: Frame = UI.new("Frame", { Name = "Front", Size = UDim2.fromScale(1, 1), ZIndex = 6 }, stage)
	local function frontGlow(color: Color3, strength: number, s: number): Frame
		local g = Aura.glow(front, color, strength, 2)
		g.Size = UDim2.fromScale(s, s)
		UI.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, g)
		return g
	end
	local eyeGlow = frontGlow(RED, 0.75, 0.16)
	local mouthGlow = frontGlow(MAGENTA, 0.5, 0.5)
	local eyePart = (model :: Model):FindFirstChild("eyeL", true)
	local mouthPart = (model :: Model):FindFirstChild("tongue", true)
	--- Punkt im Bild (Anteile von `front`) zu einem Teil des Modells
	local function follow(glow: Frame, part: Instance?, pulse: number)
		if part == nil or not part:IsA("BasePart") then
			glow.Visible = false
			return
		end
		local p = camera.CFrame:PointToObjectSpace(part.Position)
		if p.Z > -0.1 then
			glow.Visible = false
			return
		end
		local abs = viewport.AbsoluteSize
		local h = math.tan(math.rad(camera.FieldOfView / 2))
		local aspect = if abs.Y > 1 then abs.X / abs.Y else 16 / 9
		glow.Visible = true
		glow.Position = UDim2.fromScale(0.5 + p.X / -p.Z / (h * aspect) / 2, (0.5 - p.Y / -p.Z / h / 2) * 0.88)
		glow.BackgroundTransparency = pulse
	end

	-- Text und Knopf
	local textLayer: Frame = UI.new("Frame", { Name = "Text", Size = UDim2.fromScale(1, 1), ZIndex = 8 }, holder)
	local shade: Frame = UI.new("Frame", {
		Name = "Shade",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -2000, 1, 0),
		Size = UDim2.new(1, 4000, 0.36, 0),
		BackgroundColor3 = Color3.fromRGB(24, 4, 56),
		ZIndex = 1,
	}, textLayer)
	local shadeFade = Instance.new("UIGradient")
	shadeFade.Rotation = 90
	shadeFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.3), NumberSequenceKeypoint.new(1, 0) })
	shadeFade.Parent = shade
	local head = UI.text({
		Name = "Title",
		text = opts.title or "NEW DINO!",
		font = "title",
		size = if phone then 34 else 54,
		color = Color3.fromRGB(255, 226, 92),
		align = "Left",
		Position = UDim2.fromScale(0.04, 0.09),
		Size = UDim2.fromOffset(if phone then 260 else 420, if phone then 40 else 62),
		Rotation = -4,
		ZIndex = 3,
	}, textLayer)
	local tagRow: Frame = UI.new("Frame", {
		Name = "Tags",
		Position = UDim2.new(0.04, 4, 0.09, if phone then 48 else 74),
		Size = UDim2.fromOffset(320, 36),
		ZIndex = 3,
	}, textLayer)
	UI.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, tagRow)
	for i, text in opts.tags or {} do
		local tag = UI.text({
			Name = "Tag",
			text = text,
			font = "title",
			size = if phone then 16 else 20,
			color = WHITE,
			Size = UDim2.fromOffset(if phone then 92 else 116, if phone then 28 else 34),
			BackgroundColor3 = if i == 1 then Color3.fromRGB(255, 38, 38) else Color3.fromRGB(92, 34, 176),
			BackgroundTransparency = 0,
			LayoutOrder = i,
			ZIndex = 3,
			corner = 10,
		}, tagRow)
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Thickness = 3
		edge.Color = WHITE
		edge.Parent = tag
	end
	local name = UI.text({
		Name = "DinoName",
		text = string.upper(tostring(opts.name or opts.dinoId)),
		font = "title",
		size = if phone then 46 else 84,
		color = WHITE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if phone then 0.75 else 0.79),
		Size = UDim2.new(0.94, 0, 0, if phone then 54 else 96),
		ZIndex = 4,
	}, textLayer)
	local nameColor = Instance.new("UIGradient")
	nameColor.Rotation = 90
	nameColor.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 190, 250)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 84, 190)),
	})
	nameColor.Parent = name
	local nameScale = Instance.new("UIScale")
	nameScale.Scale = 0
	nameScale.Parent = name
	local headScale = Instance.new("UIScale")
	headScale.Scale = 0
	headScale.Parent = head

	local connection: RBXScriptConnection? = nil
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if connection then
			connection:Disconnect()
		end
		if open == holder then
			open = nil
		end
		holder:Destroy()
		if opts.onClose then
			task.spawn(opts.onClose)
		end
	end
	local button = UI.button({
		name = "Awesome",
		text = opts.buttonText or "AWESOME!",
		color = "confirm",
		sound = "claim",
		size = if phone then Vector2.new(210, 46) else Vector2.new(280, 62),
		anchor = Vector2.new(0.5, 0.5),
		parent = textLayer,
		onClick = close,
	})
	button.button.Position = UDim2.fromScale(0.5, if phone then 0.905 else 0.915)
	button.button.ZIndex = 5
	button.button.Visible = false

	open = holder
	holder.Visible = true

	-- Effekte (Werkzeug der Ei-Show). Fehlt es, steht das Bild trotzdem.
	local center = Vector2.new(0.47, 0.42)
	pcall(function()
		local Fx: any = require(Client:WaitForChild("Controllers"):WaitForChild("DrawUIController"):WaitForChild("Fx") :: ModuleScript)
		local palette = { VIOLET, MAGENTA, Color3.fromRGB(255, 170, 250), RED }
		local function pick(): Color3
			return palette[math.random(#palette)]
		end
		local beams = Fx.rays(back, Color3.fromRGB(255, 190, 255), if phone then 9 else 14, 9, 0.3)
		if typeof(beams) == "Instance" and beams:IsA("GuiObject") then
			beams.Position = UDim2.fromScale(center.X, center.Y)
			beams.ZIndex = 1
		end
		Fx.flash(front, WHITE, 0.7, 1)
		Fx.shake(stage, if phone then 9 else 16, 0.9, true)
		Fx.emit(front, {
			count = if phone then 26 else 64, color = pick, area = { 0.42, 0.36, 0.54, 0.5 }, angle = { 0, 360 },
			speed = { 0.5, 1.5 }, life = { 0.6, 1.4 }, size = { 0.008, 0.028 }, grow = 0.2, shape = "diamond", spin = { -240, 240 }, zIndex = 4,
		})
		-- Glut, die von unten aufsteigt, und Funken aus dem Maul
		Fx.loopEmit(back, if phone then 0.16 else 0.08, {
			count = 2, color = pick, area = { 0, 0.95, 1, 1.05 }, angle = { -110, -70 }, speed = { 0.18, 0.5 },
			life = { 1.6, 2.8 }, size = { 0.006, 0.02 }, grow = 0.3, shape = "dot", twinkle = 7, zIndex = 4,
		})
		Fx.loopEmit(front, if phone then 0.2 else 0.11, {
			count = 2, color = pick, area = { 0.44, 0.38, 0.54, 0.56 }, angle = { 130, 240 }, speed = { 0.35, 0.95 },
			life = { 0.5, 1.1 }, size = { 0.006, 0.018 }, grow = 0.1, shape = "diamond", spin = { -200, 200 }, zIndex = 3,
		})
		task.spawn(function()
			while holder.Parent ~= nil and not closed do -- bei jedem Brüllen
				Fx.shockwave(back, Color3.fromRGB(255, 200, 255), 0.9, 2.4, center)
				task.wait(0.16)
				if closed then
					return
				end
				Fx.shockwave(back, MAGENTA, 1, 2, center)
				Fx.shake(stage, if phone then 3 else 5, 1.4, true)
				task.wait(ROAR_SECONDS - 0.16)
			end
		end)
	end)
	task.spawn(pcall, function()
		local sounds: any = require(Client:WaitForChild("Controllers"):WaitForChild("SoundController") :: ModuleScript)
		sounds.play("legendaryRoar")
	end)

	TweenService:Create(headScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.35), { Scale = 1 }):Play()
	TweenService:Create(nameScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.6), { Scale = 1 }):Play()
	task.delay(1.2, function()
		if not closed then
			button.button.Visible = true
		end
	end)

	local start = os.clock()
	connection = RunService.RenderStepped:Connect(function()
		if holder.Parent == nil then
			close()
			return
		end
		local t = os.clock() - start
		-- Kamera springt heran und schwebt danach leicht
		local u = 1 - (1 - math.clamp(t / 0.7, 0, 1)) ^ 4
		local sway = CFrame.Angles(0, math.sin(t * 0.55) * 0.07, 0)
		local offset = sway * (from - look) * (1.9 - 0.9 * u + 0.015 * math.sin(t * 1.3))
		camera.CFrame = CFrame.lookAt(look + offset, look)
		local beat = 0.5 + 0.5 * math.sin(t * 5)
		halo.Size = UDim2.fromScale(1.65 + 0.12 * beat, 1.65 + 0.12 * beat)
		core.Size = UDim2.fromScale(0.9 + 0.1 * beat, 0.9 + 0.1 * beat)
		follow(eyeGlow, eyePart, 0.25 + 0.3 * beat)
		follow(mouthGlow, mouthPart, 0.55 + 0.2 * beat)
	end)
	return true
end

return DinoReveal
