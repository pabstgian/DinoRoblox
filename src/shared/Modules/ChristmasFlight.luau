--!strict
--[[
	ChristmasFlight – Santas Schlitten fliegt hoch über die Lobby und wirft die Geschenke ab (21.12.2026, Wunsch des Nutzers:
	"sehr oft ein Schlitten drüber fliegen, mit ein paar Raptor-Rentieren, hoch oben, wirft Geschenke runter").
	Bahn: Server (ChristmasDropService) und Client (ChristmasLobbyController) rechnen sie gleich, aus Flug und Serverzeit.
	Modelle: Schlitten aus ChristmasModels. Davor unsere echten Velociraptoren (DinoBuilder) in ihren eigenen Farben, mit
	Geweih, roter Nase und Decke (Wunsch des Nutzers).

	    flight = { place, origin, startAt, seconds, angle, side }
	    at(flight, now) -> CFrame, s      s = Studs entlang der Bahn, 0 = über der Platzmitte
	    release(flight, position) -> Zeitpunkt, Punkt      wann und wo ein Paket für diese Stelle abgeworfen wird
	    build(phone) -> { move(flight, now), hide(), destroy(), folder }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ChristmasFlight = {}

--- Bahn: so weit vor und hinter dem Platz, so hoch (Christbaum 71, geprüft frei in allen Lobbys), an den Enden höher.
ChristmasFlight.HALF = 330
ChristmasFlight.HEIGHT = 86
ChristmasFlight.CLIMB = 34
--- Abwurf nur über dem Platz
ChristmasFlight.DROP_ZONE = 92

local F = ChristmasFlight

local function point(flight: any, s: number): Vector3
	local dir = Vector3.new(math.cos(flight.angle), 0, math.sin(flight.angle))
	local across = Vector3.new(-dir.Z, 0, dir.X)
	return flight.origin + dir * s + across * flight.side + Vector3.new(0, F.HEIGHT + F.CLIMB * (s / F.HALF) ^ 2, 0)
end

local function timeAt(flight: any, s: number): number
	return flight.startAt + flight.seconds * (s / F.HALF + 1) / 2
end
F.timeAt = timeAt

function ChristmasFlight.at(flight: any, now: number): (CFrame, number)
	local s = ((now - flight.startAt) / flight.seconds * 2 - 1) * F.HALF
	local p = point(flight, s)
	local bob = Vector3.new(0, math.sin(now * 1.6) * 1.2, 0)
	return CFrame.lookAt(p + bob, point(flight, s + 4) + bob) * CFrame.Angles(0, 0, math.sin(now * 0.9) * 0.05), s
end

function ChristmasFlight.release(flight: any, position: Vector3): (number, Vector3)
	local dir = Vector3.new(math.cos(flight.angle), 0, math.sin(flight.angle))
	local s = math.clamp((position - flight.origin):Dot(dir), -F.DROP_ZONE, F.DROP_ZONE)
	return timeAt(flight, s), point(flight, s)
end

local MODEL = "WeihnachtsSchlittenModell"
--- vier Raptoren in zwei Paaren: neben der Mitte, vor dem Schlitten (Studs, fertige Grösse)
local TEAM = { { side = 4.2, z = -15.8 }, { side = 3.4, z = -36 } }
--- 22.12.2026 (Wunsch des Nutzers): am Steuer sitzt der Pixel-Dino vom Weihnachts-Stand (Teil "dino" der Hütte, Oberkörper
--- mit Mütze, schaut nach -Z). at = Mitte seiner Unterkante im Schlitten, zwischen Laternen und Geschenksack.
local DRIVER = { model = "WeihnachtsHuetteModell", part = "dino", at = Vector3.new(0, 4.3, -1.1), scale = 1.2 }

--- Schlitten und Raptoren aus ReplicatedStorage.WeihnachtsSchlittenModell: über 1000 Formen, je Gruppe zu einer Union
--- vereint (rund 25 Teile), am Handy gleich. Fertige Grösse, Nullpunkt = Boden, vorne = -Z.
function ChristmasFlight.build(phone: boolean): any
	local source = ReplicatedStorage:WaitForChild(MODEL)
	local folder = Instance.new("Folder")
	folder.Name = "SantasSchlitten"
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	local pieces: { any } = {}
	--- Kopie einer Gruppe, Rückgabe: ihr Rumpf
	local function add(name: string, offset: CFrame, phase: number): (BasePart, CFrame)
		local group = source:FindFirstChild(name)
		local body: BasePart, rest = nil :: any, CFrame.identity
		for _, piece in group:GetChildren() do
			if piece:IsA("BasePart") then
				local p = piece:Clone()
				local pivot = if string.sub(p.Name, 1, 4) == "Bein" then group:GetAttribute("Hip")
					elseif p.Name == "Schwanz" then group:GetAttribute("Tail")
					else Vector3.zero
				table.insert(parts, p)
				table.insert(pieces, {
					name = p.Name, deer = name == "Raptor", offset = offset, phase = phase,
					pivot = CFrame.new(pivot), rest = CFrame.new(-pivot) * piece.CFrame,
				})
				if p.Name == "Rumpf" then
					body, rest = p, piece.CFrame
				end
				p.Parent = folder
			end
		end
		return body, rest
	end
	local function hook(parent: BasePart, rest: CFrame, position: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Position = rest:PointToObjectSpace(position)
		a.Parent = parent
		return a
	end
	local body, rest = add("Schlitten", CFrame.identity, 0)
	local hut = ReplicatedStorage:FindFirstChild(DRIVER.model)
	local dino = hut and hut:FindFirstChild(DRIVER.part)
	if dino and dino:IsA("BasePart") then
		local p = dino:Clone()
		p.Name = "Fahrer"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size = dino.Size * DRIVER.scale
		-- Mitte der Unterkante liegt nicht im Nullpunkt der Union
		local box = dino.ExtentsCFrame.Position - dino.Position
		local low = (box - Vector3.new(0, dino.ExtentsSize.Y / 2, 0)) * DRIVER.scale
		table.insert(parts, p)
		table.insert(pieces, {
			name = p.Name, deer = false, offset = CFrame.identity, phase = 0,
			pivot = CFrame.new(DRIVER.at), rest = CFrame.new(-low) * dino.CFrame.Rotation,
		})
		p.Parent = folder
	end
	local from: { [number]: Attachment } = {}
	for _, side in { -1, 1 } do
		from[side] = hook(body, rest, Vector3.new(side * 1.9, 6.2, -6))
	end
	for i, pair in TEAM do
		for _, side in { -1, 1 } do
			local raptor, at = add("Raptor", CFrame.new(side * pair.side, 0, pair.z), i * 1.9 + side)
			local rein = hook(raptor, at, Vector3.new(0, 7.2, -6.2))
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = from[side], rein
			beam.Width0, beam.Width1 = 0.3, 0.3
			beam.Color = ColorSequence.new(Color3.fromHex("E8B23A"))
			beam.LightInfluence = 1
			beam.FaceCamera, beam.Segments = true, 1
			beam.Parent = raptor
			from[side] = rein
		end
	end

	-- goldener Glitzer hinter dem Schlitten
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Glitzer"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromHex("FFE28A"), Color3.fromHex("FFC531"))
	sparks.LightEmission = 0.6
	sparks.Size = NumberSequence.new(1.5, 0.2)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.Lifetime = NumberRange.new(1.2, 2.2)
	sparks.Speed = NumberRange.new(1, 4)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -3, 0)
	sparks.Rate = if phone then 10 else 28
	sparks.Enabled = false
	sparks.Parent = hook(body, rest, Vector3.new(0, 2.4, 7.2))

	local faded = -1
	local flying = { folder = folder }

	function flying.move(flight: any, now: number)
		local cf = F.at(flight, now)
		for i, p in pieces do
			local base = cf * p.offset
			local turn = CFrame.identity
			if p.deer then
				-- 22.12.2026 (Wunsch des Nutzers): Galopp wie Rentiere, weite ruhige Sprünge in der Luft, beide Beine fast zusammen
				local step = now * 6.4 + p.phase
				base *= CFrame.new(0, -math.cos(step) * 0.85, 0) * CFrame.Angles(math.sin(step) * 0.14, 0, 0)
				if p.name == "BeinL" then
					turn = CFrame.Angles(-0.1 - math.sin(step) * 0.62, 0, 0)
				elseif p.name == "BeinR" then
					turn = CFrame.Angles(-0.1 - math.sin(step - 0.55) * 0.62, 0, 0)
				elseif p.name == "Schwanz" then
					turn = CFrame.Angles(-math.sin(step - 0.8) * 0.14, math.sin(step * 0.5) * 0.12, 0)
				end
			elseif p.name == "Fahrer" then
				-- wippt mit und schaut sich um
				turn = CFrame.new(0, math.abs(math.sin(now * 3.2)) * 0.18, 0) * CFrame.Angles(0, math.sin(now * 0.9) * 0.3, math.sin(now * 3.2) * 0.05)
			end
			frames[i] = base * p.pivot * turn * p.rest
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		-- an den Enden der Bahn ein- und ausblenden
		local edge = math.min(now - flight.startAt, flight.startAt + flight.seconds - now)
		local fade = math.floor((1 - math.clamp(edge / 1.4, 0, 1)) * 12 + 0.5) / 12
		if fade ~= faded then
			faded = fade
			for _, p in parts do
				p.LocalTransparencyModifier = fade
			end
			sparks.Enabled = fade < 0.5
		end
	end

	function flying.hide()
		sparks.Enabled = false
		faded = -1
		folder.Parent = nil
	end

	function flying.destroy()
		folder:Destroy()
	end

	return flying
end

return ChristmasFlight
