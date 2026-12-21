--!strict
--[[
	TimeMachineController/Tor – baut Portal oder Zeitmaschine auf dem Sockel auf (21.12.2026, Wunsch des Nutzers: "in so
	einer taffen Animation ... wird dann vor dir aufgebaut"). Nur Optik beim lokalen Spieler.

	    local tor = Tor.new(model, frame, glow, parent, title?)   -- Teile starten unsichtbar im Boden
	    tor.pose(t)       Stand nach t Sekunden (auch im Edit benutzbar)
	    tor.step(t)       wie pose, dazu Ringe, Blitze und Licht; true = fertig aufgebaut
	    tor.leave(k)      k 1..0: schrumpft weg
	    tor.destroy()

	Die Teile schrauben sich von unten nach oben aus dem Sockel, Strudel und Splitter zuletzt. Danach stehen sie genau
	an ihrem Platz, bekommen ihre Kollision und die Untermodelle mit Attribut Spin/Speed drehen sich (tor.spins).
]]

local TweenService = game:GetService("TweenService")

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local PART_SECONDS = 0.62
--- Gehören zum Strudel: erscheinen zuletzt.
local LATE = { "Strudel", "Trichter", "Splitter", "Swirl", "Turbine", "Ring", "Kristall", "Strahl", "Stunde", "Minute" }

export type Spin = { model: Model, base: CFrame, speed: number, axis: string, angle: number }
type Piece = { part: BasePart, size: Vector3, rot: CFrame, pos: Vector3, final: CFrame, start: number, collide: boolean, turn: number }
export type Handle = {
	model: Model,
	spins: { Spin },
	done: boolean,
	pose: (t: number) -> (),
	step: (t: number) -> boolean,
	leave: (k: number) -> (),
	destroy: () -> (),
}

local Tor = {}

local function late(name: string): boolean
	for _, key in LATE do
		if string.sub(name, 1, #key) == key then
			return true
		end
	end
	return false
end

local function backOut(x: number): number
	local c = 1.9
	local y = x - 1
	return 1 + (c + 1) * y * y * y + c * y * y
end

local function fxPart(parent: Instance, shape: Enum.PartType?, size: Vector3, cf: CFrame, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = "TorFx"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.CFrame = cf
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

function Tor.new(model: Model, frame: CFrame, glow: Color3, parent: Instance, seconds: number, title: string?): Handle
	model:PivotTo(frame)
	local handle: any = { model = model, spins = {}, done = false }
	local pieces: { Piece } = {}
	local effects: { any } = {}
	local inverse = frame:Inverse()
	local random = Random.new(7)

	local highest = 1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			highest = math.max(highest, (inverse * d.Position).Y)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local at = inverse * d.CFrame
			local owner = if d.Parent and d.Parent ~= model then d.Parent.Name else d.Name
			local order = if late(d.Name) or late(owner) then 0.8 + random:NextNumber() * 0.2
				else math.clamp(at.Y / highest, 0, 1) * 0.6 + random:NextNumber() * 0.16
			table.insert(pieces, {
				part = d, size = d.Size, rot = at.Rotation, pos = at.Position, final = d.CFrame,
				start = order * (seconds - PART_SECONDS), collide = d.CanCollide, turn = 1.5 + random:NextNumber() * 1.3,
			})
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			(d :: any).Enabled = false
			table.insert(effects, d)
		elseif d:IsA("Sound") then
			d.Playing = false
		elseif d:IsA("Model") then
			-- Zeitmaschine: Spin in Grad/s mit Axis. Portal (LobbyStil): Speed in rad/s um die Z-Achse.
			local spin, speed = d:GetAttribute("Spin"), d:GetAttribute("Speed")
			local rate = if type(spin) == "number" then math.rad(spin) elseif type(speed) == "number" then speed else nil
			if rate then
				table.insert(handle.spins, { model = d, base = d:GetPivot(), speed = rate, axis = tostring(d:GetAttribute("Axis") or "Z"), angle = 0 })
			end
		end
	end

	function handle.pose(t: number)
		for _, p in pieces do
			local u = math.clamp((t - p.start) / PART_SECONDS, 0, 1)
			local k = if u <= 0 then 0.02 elseif u >= 1 then 1 else math.max(0.02, backOut(u))
			local rest = 1 - math.min(u, 1)
			p.part.LocalTransparencyModifier = if u <= 0 then 1 else math.clamp(1 - u * 3.5, 0, 1)
			if u >= 1 then
				if p.part.Size ~= p.size then
					p.part.Size = p.size
				end
				p.part.CFrame = p.final
			elseif u > 0 then
				local spread = 1 + rest * 0.75
				p.part.Size = p.size * math.min(k, 1.12)
				p.part.CFrame = frame * ANG(0, rest * p.turn, 0) * CF(p.pos.X * spread, p.pos.Y * math.min(k, 1.08) - 9 * rest * rest, p.pos.Z * spread) * p.rot
			end
		end
	end

	-----------------------------------------------------------------------
	-- Ringe, Lichtsäule, Blitze
	-----------------------------------------------------------------------
	local fx = Instance.new("Folder")
	fx.Name = "TorEffekte"
	local flat = ANG(0, 0, math.pi / 2)
	local column = fxPart(fx, Enum.PartType.Cylinder, V3(0.5, 15, 15), frame * CF(0, 0.3, 0) * flat, glow, 0.45)
	local core = fxPart(fx, nil, V3(1, 1, 1), frame * CF(0, 9, 0), glow, 1)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = glow, 46, 0
	lamp.Parent = core
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(glow:Lerp(Color3.new(1, 1, 1), 0.5), glow)
	dust.LightEmission, dust.LightInfluence = 0.9, 0
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 1.3), NumberSequenceKeypoint.new(1, 0) })
	dust.Lifetime = NumberRange.new(0.7, 1.4)
	dust.Speed = NumberRange.new(9, 26)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.RotSpeed = NumberRange.new(-160, 160)
	dust.Drag = 2
	dust.Rate = 0
	dust.Parent = core

	local function ring(to: number, time: number)
		local r = fxPart(fx, Enum.PartType.Cylinder, V3(0.3, 4, 4), frame * CF(0, 0.25, 0) * flat, glow, 0.25)
		TweenService:Create(r, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V3(0.12, to, to), Transparency = 1 }):Play()
		task.delay(time, function()
			r:Destroy()
		end)
	end
	--- Zackiger Blitz vom Rand des Sockels in die Mitte des Tors.
	local function bolt()
		local a = random:NextNumber() * math.pi * 2
		local from = frame * V3(math.cos(a) * 16, 0.4, math.sin(a) * 16)
		local to = frame * V3(random:NextNumber(-5, 5), random:NextNumber(8, 20), random:NextNumber(-3, 3))
		local last = from
		local made: { Part } = {}
		for i = 1, 6 do
			local jitter = if i < 6 then V3(random:NextNumber(-2, 2), random:NextNumber(-2, 2), random:NextNumber(-2, 2)) else Vector3.zero
			local at = from:Lerp(to, i / 6) + jitter
			table.insert(made, fxPart(fx, nil, V3(0.42, 0.42, (at - last).Magnitude + 0.2), CFrame.lookAt((at + last) / 2, at), glow:Lerp(Color3.new(1, 1, 1), 0.65), 0))
			last = at
		end
		task.delay(0.09, function()
			for _, p in made do
				p:Destroy()
			end
		end)
	end

	local function label()
		if title == nil then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "TorName"
		gui.Size = UDim2.fromOffset(260, 44)
		gui.StudsOffsetWorldSpace = V3(0, highest - 5, 0)
		gui.MaxDistance = 170
		gui.LightInfluence = 0
		gui.AlwaysOnTop = model:GetAttribute("ImBaum") == true -- Weihnachten: Name nicht in der Baumkrone verdeckt
		gui.Adornee = core
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.LuckiestGuy
		text.TextScaled = true
		text.TextColor3 = Color3.new(1, 1, 1)
		text.Text = title
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness = Color3.fromHex("#0C0C18"), 3
		stroke.Parent = text
		text.Parent = gui
		gui.Parent = core
	end

	local function finish()
		handle.done = true
		handle.pose(seconds + 1)
		for _, p in pieces do
			p.part.LocalTransparencyModifier = 0
			p.part.CanCollide = p.collide
		end
		for _, d in effects do
			d.Enabled = true
		end
		ring(58, 0.7)
		ring(40, 0.5)
		dust:Emit(70)
		label()
		TweenService:Create(lamp, TweenInfo.new(0.7), { Brightness = 0 }):Play()
		TweenService:Create(column, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V3(70, 1, 1), CFrame = frame * CF(0, 35, 0) * flat, Transparency = 1 }):Play()
		task.delay(0.4, function()
			column:Destroy()
		end)
	end

	local nextRing, nextBolt = 0, 0.25
	function handle.step(t: number): boolean
		if handle.done then
			return true
		end
		if t >= seconds then
			finish()
			return true
		end
		handle.pose(t)
		local u = t / seconds
		column.Size = V3(0.5 + 44 * u * u, 15 - 6 * u, 15 - 6 * u)
		column.CFrame = frame * CF(0, column.Size.X / 2, 0) * flat
		column.Transparency = 0.55 + 0.33 * u
		lamp.Brightness = 1 + 3 * u
		dust.Rate = 40 + 60 * u
		if t >= nextRing then
			nextRing = t + 0.42
			ring(38, 0.6)
		end
		if t >= nextBolt then
			nextBolt = t + 0.07 + random:NextNumber() * 0.1
			bolt()
		end
		return false
	end

	function handle.leave(k: number)
		for _, p in pieces do
			p.part.CanCollide = false
			p.part.Size = p.size * math.max(k, 0.02)
			p.part.LocalTransparencyModifier = 1 - k
			p.part.CFrame = frame * ANG(0, (1 - k) * 1.4, 0) * CF(p.pos * k) * p.rot
		end
	end

	function handle.destroy()
		model:Destroy()
		fx:Destroy()
	end

	handle.pose(0)
	model.Parent = parent
	fx.Parent = parent
	return handle
end

return Tor
