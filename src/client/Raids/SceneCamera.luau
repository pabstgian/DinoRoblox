--!strict
-- Three opening shots. Coordinates are in arena space, relative to the boss's jaw.
local Camera = {}
local V = Vector3.new
local shots = {
	CinderKing = {
		taunt = "You came all this way to burn?",
		from = V(81, -39, -88), to = V(39, 12, -104), tilt = -4,
	},
	Frostveil = {
		taunt = "Hold still. I collect statues.",
		from = V(-34, 68, -123), to = V(63, 5, -90), tilt = 3,
	},
	Stormhorn = {
		taunt = "Hear that? It's too late to run.",
		from = V(161, 12, -28), to = V(83, -17, -40), tilt = -2,
	},
	SantaClausRex = {
		taunt = "Ho ho ho! You're all on my naughty list!",
		from = V(96, -36, 84), to = V(62, 8, -78), tilt = 3,
	},
	-- 22.12.2026: etwas weiter weg, damit Hörner und Flügel ins Bild passen
	KrampusDragon = {
		taunt = "Naughty dragons go in my basket!",
		from = V(118, -34, -92), to = V(92, 6, 74), tilt = -3,
	},
}

local function smooth(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Leave the party roster at the left edge and the countdown above center.
local function bubble(id: string, info: any, parent: Instance)
	local ui = Instance.new("Frame")
	ui.Name = "RaidSpeech"
	ui.BackgroundTransparency = 1
	ui.Size = UDim2.fromScale(1, 1)
	ui.Visible = false
	ui.ZIndex = 3
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.32, 0.46)
	box.Size = UDim2.fromOffset(346, 112)
	box.BackgroundColor3 = Color3.fromRGB(255, 249, 226)
	box.BorderSizePixel = 0
	box.Parent = ui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 21)
	corner.Parent = box
	local ink = Color3.fromRGB(27, 22, 36)
	local stroke = Instance.new("UIStroke")
	stroke.Color = ink
	stroke.Thickness = 5
	stroke.Parent = box
	local tail = Instance.new("Frame")
	tail.Size = UDim2.fromOffset(29, 29)
	tail.Position = UDim2.new(0.85, -14, 1, -14)
	tail.Rotation = 45
	tail.BackgroundColor3 = box.BackgroundColor3
	tail.BorderSizePixel = 0
	tail.Parent = box
	local tailStroke = stroke:Clone()
	tailStroke.Parent = tail
	local seam = Instance.new("Frame")
	seam.Size = UDim2.fromOffset(58, 31)
	seam.Position = UDim2.new(0.85, -29, 1, -31)
	seam.BorderSizePixel = 0
	seam.BackgroundColor3 = box.BackgroundColor3
	seam.Parent = box
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.TextColor3 = ink
	label.Size = UDim2.new(1, -28, 1, -20)
	label.Position = UDim2.fromOffset(14, 14)
	label.Font = Enum.Font.FredokaOne
	label.TextWrapped = true
	label.TextSize = 29
	label.Text = (shots :: any)[id].taunt
	label.Parent = box
	local name = Instance.new("TextLabel")
	name.BackgroundColor3 = ink
	name.TextColor3 = info.glow:Lerp(Color3.new(1, 1, 1), 0.3)
	name.Size = UDim2.fromOffset(208, 35)
	name.Position = UDim2.fromOffset(14, -21)
	name.Font = Enum.Font.LuckiestGuy
	name.Text = string.upper(info.name)
	name.TextSize = 23
	name.Parent = box
	corner:Clone().Parent = name
	local scale = Instance.new("UIScale")
	scale.Parent = box
	ui.Parent = parent
	return ui, scale
end

-- Arena owns the camera. Overlay only the opening move on its freshly fitted
-- CFrame and blend all the way out before the first gameplay frame.
function Camera.new(id: string, info: any, parent: Instance, frame: CFrame, scale: number, jaw: Vector3)
	local shot = (shots :: any)[id]
	local speech, resize = bubble(id, info, parent)
	local view = {}
	function view:step(camera: Camera, elapsed: number, regularFov: number)
		local size = camera.ViewportSize
		local pop = smooth((elapsed + 2.84) / 0.19) * smooth((-elapsed - 0.81) / 0.24)
		speech.Visible = pop > 0
		if pop > 0 then
			resize.Scale = math.min(1.18, size.X / 1430, size.Y / 590) * pop
		end
		local p = smooth((elapsed + 3) / 2.55)
		local close = jaw + frame:VectorToWorldSpace(shot.from:Lerp(shot.to, p) * scale)
		close = V(close.X, math.max(close.Y, frame.Y + 6 * scale), close.Z)
		local toward = CFrame.lookAt(close, jaw)
		local subject = jaw - toward.RightVector * (15 * scale) + V(0, 2 * scale, 0)
		local shotCF = CFrame.lookAt(close, subject) * CFrame.Angles(0, 0, math.rad(shot.tilt))
		local blend = smooth((-elapsed - 0.12) / 0.92)
		local aspect = size.X / math.max(1, size.Y)
		local wide = math.max(1, 1.57 / math.max(aspect, 0.6))
		local fov = math.min(99, math.deg(2 * math.atan(wide * math.tan(math.rad(48 - 6 * p) / 2))))
		camera.CFrame = camera.CFrame:Lerp(shotCF, blend)
		camera.FieldOfView = regularFov + (fov - regularFov) * blend
	end

	function view:destroy()
		speech:Destroy()
	end
	return view
end

return Camera
