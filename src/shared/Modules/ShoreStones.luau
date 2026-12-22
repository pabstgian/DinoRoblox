--!strict
--[[
	ShoreStones – kleine, runde Ufersteine an allen Seen im Park (22.12.2026, Wunsch des Nutzers: die alten Klötze
	waren hässlich). Entwurf: Blender (ufersteine.py). Die Formen liegen als Unions in ReplicatedStorage.UferSteinModell
	(je Variante "Hell", "Dunkel", "Schnee"; Mitte unten = Ursprung), hier werden sie nur verteilt und gefärbt.

	Gruppen mit Lücken entlang der Uferlinie, zufällig gedreht, dem Hang nach gekippt und leicht eingesunken. Nur der
	mittlere Stein hat eine Kollision. Läuft auf dem Client (ParkController/Tycoon).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local T = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ParkTycoon")) :: any

local ShoreStones = {}

export type Ctx = {
	W: (number, number, number) -> CFrame, -- y ab sichtbarem Boden
	base: CFrame,
	G: number,
	lite: boolean,
	id: string, -- Park-Thema
}
type Ring = {
	x: number, z: number, r: number, seed: number, t0: number, t1: number, snow: boolean,
	edge: (number) -> number, -- Radius der Wasserlinie in Richtung a
	height: (number, number, number) -> number, -- (t, x, z) -> Bodenhöhe ab Wiese; t = Abstand zur Wasserlinie
	skip: ((number, number, number) -> boolean)?, -- (a, x, z)
}

local rgb = Color3.fromRGB
--- Je Thema zwei helle Töne und ein dunkler.
local LOOK: { [string]: { Color3 } } = {
	dino = { rgb(217, 199, 166), rgb(196, 180, 154), rgb(154, 141, 126) },
	dragon = { rgb(198, 186, 207), rgb(180, 167, 194), rgb(133, 122, 153) },
	ocean = { rgb(169, 185, 206), rgb(147, 165, 191), rgb(102, 118, 154) },
}
local COLD, SNOW = rgb(178, 190, 208), rgb(251, 253, 255)

--- Häufigkeit der Varianten (kleine zuerst, wenige mittlere).
local PICK = { "Kiesel1", "Kiesel2", "Paar", "Trio", "Reihe", "Paar", "Kiesel1", "Trio", "Kiesel2", "Reihe", "Mittel" }

local function smooth01(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = { Workspace.Terrain }
ray.IgnoreWater = true

--- Echte Bodenhöhe ab Wiese. Ist das Gelände noch nicht da (frisch gekauft, noch nicht geladen), gilt die gerechnete
--- Höhe (`want`), etwas tiefer: lieber eingesunken als schwebend. nil = hier ist ein Loch, kein Stein.
local function ground(ctx: Ctx, x: number, z: number, want: number): number?
	local from = (ctx.W(x, want + 5, z)).Position
	local hit = Workspace:Raycast(from, Vector3.new(0, -14, 0), ray)
	if hit == nil then
		return want - 0.5
	end
	local y = hit.Position.Y - ctx.base.Position.Y - ctx.G
	if y > want + 0.2 then
		return want - 0.5
	elseif y < want - 1.5 then
		return nil
	end
	return y
end

local function put(p: Instance, ctx: Ctx, name: string, cf: CFrame, s: number, second: boolean, snow: boolean)
	local folder = ReplicatedStorage:FindFirstChild("UferSteinModell")
	local model = folder and folder:FindFirstChild(name)
	local look = LOOK[ctx.id] or LOOK.dino
	local light, dark = if second then look[2] else look[1], look[3]
	if snow then
		light, dark = light:Lerp(COLD, 0.45), dark:Lerp(COLD, 0.3)
	end
	if model == nil then
		-- Notlösung ohne Modell: eine flache Kugel
		local b = Instance.new("Part")
		b.Name = "ShoreStone"
		b.Size = Vector3.new(2, 1, 1.6) * s
		b.Color = light
		b.Material = Enum.Material.SmoothPlastic
		b.Anchored = true
		b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = false, false, false, false
		b.CFrame = cf
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = b
		b.Parent = p
		return
	end
	for _, src in model:GetChildren() do
		if not src:IsA("BasePart") or (src.Name == "Schnee" and not snow) then
			continue
		end
		local c = src:Clone()
		local rel = src.CFrame
		c.Name = if src.Name == "Schnee" then "ShoreSnow" else "ShoreStone"
		c.Size = src.Size * s
		c.CFrame = cf * (rel.Rotation + rel.Position * s)
		c.Color = if src.Name == "Schnee" then SNOW elseif src.Name == "Hell" then light else dark
		c.CanCollide = name == "Mittel" and src.Name == "Hell"
		c.CastShadow = name == "Mittel" and src.Name == "Hell" and not ctx.lite
		c.Parent = p
	end
end

local function ring(p: Instance, ctx: Ctx, o: Ring)
	local rng = Random.new(o.seed)
	local gap = math.max(1, o.r / 16) * (if ctx.lite then 3.6 else 1.5) -- grosse Seen und Handy: weniger Gruppen
	local a = rng:NextNumber(0, 0.8)
	local stop = a + math.pi * 2 - 2.5 / o.r
	while a < stop do
		for _ = 1, if rng:NextNumber() < 0.35 then 1 else 2 do
			local name = PICK[rng:NextInteger(1, #PICK)]
			local t = rng:NextNumber(o.t0, o.t1)
			local s = rng:NextNumber(0.75, 1.2)
			local spin = if name == "Reihe" then math.pi / 2 + rng:NextNumber(-0.4, 0.4) else rng:NextNumber(0, math.pi * 2)
			local second = rng:NextNumber() < 0.5
			local rr = o.edge(a) + t
			local ca, sa = math.cos(a), math.sin(a)
			local x, z = o.x + ca * rr, o.z + sa * rr
			if not (o.skip and o.skip(a, x, z)) then
				local y = ground(ctx, x, z, o.height(t, x, z))
				if y then
					local slope = o.height(t + 0.6, x + ca * 0.6, z + sa * 0.6) - o.height(t - 0.6, x - ca * 0.6, z - sa * 0.6)
					local tilt = math.clamp(math.atan(slope / 1.2) * 0.75, 0, 0.6)
					put(p, ctx, name, ctx.W(x, y - 0.22 * s, z) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, tilt) * CFrame.Angles(0, spin, 0), s, second, o.snow)
				end
			end
			a += rng:NextNumber(2.4, 3.4) / rr
		end
		a += rng:NextNumber(4, 9) * gap / o.r
	end
end

--- See der Parkfläche (Profil wie ParkService/Tycoon buildSmallLake bzw. ThemaLand).
function ShoreStones.lake(p: Instance, ctx: Ctx, l: any, frozen: boolean, winter: boolean)
	local flat: number? = if not frozen or ctx.id == "dino" then nil elseif ctx.id == "dragon" then -0.6 else -1.3
	ring(p, ctx, {
		x = l.x, z = l.z, r = l.r, seed = math.floor(l.x * 7 + l.z * 3) + 9001,
		t0 = if flat then 0.8 else 1.4, t1 = if flat then 4 else 4.6,
		snow = winter or (frozen and ctx.id ~= "ocean"),
		edge = function(a: number): number
			return T.lakeEdge(l, a)
		end,
		height = function(t: number): number
			if flat then
				return flat * (1 - math.clamp(t / 3, 0, 1))
			end
			return -3 * (1 - smooth01(t / 6))
		end,
	})
end

--- Grosser Dino-See: Strand 12 Studs breit, Steg bleibt frei.
function ShoreStones.big(p: Instance, ctx: Ctx, winter: boolean)
	local L = T.bigLake
	local dock = math.atan2(L.dockDir.Y, L.dockDir.X)
	ring(p, ctx, {
		x = L.x, z = L.z, r = L.r, seed = 1515, t0 = 1.8, t1 = 6.5, snow = winter,
		edge = T.lakeRadius,
		height = function(_: number, x: number, z: number): number
			local t = -T.lakeInset(x, z) + math.noise(x / 9, z / 9, 7.3) * 1.5
			return (L.water - T.groundY) * (1 - smooth01(t / L.beach))
		end,
		skip = function(a: number): boolean
			return math.abs((a - dock + math.pi) % (2 * math.pi) - math.pi) < 0.32
		end,
	})
end

--- Wasserbecken in der Ecke. Steg (ab Stufe 3), Baumstamm (ab 2) und Fels des Wasserfalls bleiben frei.
function ShoreStones.basin(p: Instance, ctx: Ctx, wz: any, stage: number, winter: boolean)
	if ctx.id == "ocean" and stage >= 3 then
		return -- Lavabecken: hat seine eigenen Felsen
	end
	local dino = ctx.id == "dino"
	local inward = math.atan2(0.35, 1)
	local function near(a: number, b: number, w: number): boolean
		return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi) < w
	end
	ring(p, ctx, {
		x = wz.x, z = wz.z, r = wz.r, seed = 31 + stage, t0 = if dino then 2 else 1.2, t1 = if dino then 5 else 4.2, snow = winter,
		edge = function(): number
			return wz.r
		end,
		height = function(t: number): number
			return if dino then 0 else -3 * (1 - smooth01(t / 5))
		end,
		skip = function(a: number, x: number, z: number): boolean
			if ctx.id ~= "ocean" and ((stage >= 3 and near(a, inward, 5 / wz.r)) or (stage >= 2 and near(a, inward + 1.1, 4.5 / wz.r))) then
				return true
			end
			local c = wz.cliff
			return c ~= nil and (x - c.X) ^ 2 + (z - c.Y) ^ 2 < (T.cliffRadius + 5) ^ 2
		end,
	})
end

return ShoreStones
