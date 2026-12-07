--!strict
--[[
	World – Boden, Platz in der Mitte mit Spawn, Wege, Vulkan und Felswand am Rand.

	Alles aus wenigen grossen Quadern (zusammen unter 150 Teile). Ablauf in LobbyService:
	  World.ground -> World.plaza (liefert den Spawn) -> World.paths (liefert Wegenden für die Deko)
	  -> World.volcano -> World.rim
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)

local World = {}

local V3 = Vector3.new
local NEON = Enum.Material.Neon

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

---------------------------------------------------------------------------
-- Boden und Gras-Flecken
---------------------------------------------------------------------------

function World.ground(root: Instance, config: any, rng: Random)
	local folder = folderIn(root, "Ground")
	local ctx = Build.ctx(folder, CFrame.new(0, 0, 0))
	local w = config.world
	local c = config.colors
	Build.box(ctx, "Ground", V3(0, -w.groundThickness, 0), V3(w.groundHalf * 2, w.groundThickness, w.groundHalf * 2), c.grass, nil, { shadow = false })

	-- Gras-Flecken in zwei Grüntönen (Patchwork-Look)
	local half = w.playableHalf - 20
	for i = 1, config.decor.grassPatches do
		local sx, sz = rng:NextNumber(24, 60), rng:NextNumber(24, 60)
		Build.box(
			ctx,
			"GrassPatch",
			V3(rng:NextNumber(-half, half), 0, rng:NextNumber(-half, half)),
			V3(sx, config.layers.grassPatchTop, sz),
			if i % 2 == 0 then c.grassDark else c.grassLight,
			nil,
			{ shadow = false }
		)
	end
end

---------------------------------------------------------------------------
-- Platz in der Mitte, Spawn
---------------------------------------------------------------------------

function World.plaza(root: Instance, config: any): SpawnLocation
	local folder = folderIn(root, "Plaza")
	local ctx = Build.ctx(folder, CFrame.new(0, 0, 0))
	local p = config.plaza
	local l = config.layers
	local c = config.colors

	Build.box(ctx, "PlazaBase", V3(0, 0, 0), V3(p.baseSize, l.plazaBaseTop, p.baseSize), c.plazaBase, nil, { shadow = false })
	Build.box(ctx, "PlazaInner", V3(0, 0, 0), V3(p.innerSize, l.plazaInnerTop, p.innerSize), c.plazaInner, nil, { shadow = false })

	-- Zeit-Mosaik: vier Felder in den Zeitalter-Farben (Obelisken in den Ecken passend dazu)
	local quarters = {
		{ id = "Trias", x = -1, z = -1 },
		{ id = "Jura", x = 1, z = -1 },
		{ id = "Kreide", x = 1, z = 1 },
		{ id = "Eiszeit", x = -1, z = 1 },
	}
	local mosaicHeight = l.mosaicTop - l.plazaInnerTop
	local half = p.mosaicSize / 2
	for _, q in quarters do
		local look = config.portalLook[q.id]
		Build.box(
			ctx,
			"Mosaic_" .. q.id,
			V3(q.x * half, l.plazaInnerTop, q.z * half),
			V3(p.mosaicSize, mosaicHeight, p.mosaicSize),
			look.color:Lerp(Color3.new(1, 1, 1), 0.4),
			nil,
			{ shadow = false }
		)
		-- Obelisk in der Ecke
		local ox, oz = q.x * p.obeliskOffset, q.z * p.obeliskOffset
		Build.box(ctx, "ObeliskBase", V3(ox, l.plazaInnerTop, oz), V3(5, 1, 5), config.colors.stoneDark)
		Build.box(ctx, "Obelisk", V3(ox, l.plazaInnerTop + 1, oz), V3(3, p.obeliskHeight, 3), look.stone)
		local crystal = Build.box(
			ctx,
			"ObeliskCrystal",
			V3(ox, l.plazaInnerTop + 1 + p.obeliskHeight + 0.4, oz),
			V3(2, 2, 2),
			look.color,
			NEON,
			{ collide = false, shadow = false, rot = Vector3.new(45, 45, 0) }
		)
		Build.light(crystal, look.color, 22, 1)
	end

	-- zwei Bänke am südlichen Rand (Blick zur Mitte)
	for _, x in { -20, 20 } do
		Build.box(ctx, "BenchSeat", V3(x, l.plazaInnerTop, p.benchOffset - 2), V3(6, 0.9, 2), c.wood, nil, { shadow = false })
		Build.box(ctx, "BenchBack", V3(x, l.plazaInnerTop + 0.9, p.benchOffset - 0.8), V3(6, 1.5, 0.5), c.woodDark, nil, { shadow = false })
	end

	-- Spawn (SpawnLocation) auf dem Mosaik
	local s = config.spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = s.name
	spawn.Anchored = true
	spawn.Size = s.size
	spawn.Position = V3(0, l.mosaicTop + s.size.Y / 2, 0)
	spawn.Color = s.color
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
	spawn.Enabled = true
	spawn.CanTouch = false
	for _, child in spawn:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	CollectionService:AddTag(spawn, s.tag)
	spawn.Parent = root
	return spawn
end

---------------------------------------------------------------------------
-- Wege (gerade, von der Mitte zu jeder Station)
---------------------------------------------------------------------------

--- Rückgabe: Liste { pos (Station), a (Wegbeginn), b (Wegende) } je Zone, in Reihenfolge der Zonen.
function World.paths(root: Instance, config: any, origins: { [string]: CFrame }): { { pos: Vector3, a: Vector3, b: Vector3 } }
	local folder = folderIn(root, "Paths")
	local result = {}
	local c = config.colors
	local pcfg = config.paths
	for _, def in config.zones do
		local a = math.rad(def.angle)
		local dir = V3(math.sin(a), 0, -math.cos(a))
		local r0 = pcfg.startRadius
		local r1 = def.radius - def.front - 1
		local length = r1 - r0
		local mid = dir * ((r0 + r1) / 2)
		local ctx = Build.ctx(folder, CFrame.lookAt(mid, Vector3.zero))
		Build.box(ctx, "Path_" .. def.zone, V3(0, 0, 0), V3(pcfg.width, config.layers.pathTop, length), c.path, nil, { shadow = false })
		-- dunkle Randsteine (zwei lange Streifen) geben dem Weg Kontur
		for _, side in { -1, 1 } do
			Build.box(ctx, "PathEdge", V3((pcfg.width / 2 + 0.3) * side, 0, 0), V3(0.6, config.layers.pathTop, length), c.pathEdge, nil, { shadow = false })
		end
		table.insert(result, { pos = origins[def.zone].Position, a = dir * r0, b = dir * r1 })
	end
	return result
end

---------------------------------------------------------------------------
-- Vulkan im Hintergrund
---------------------------------------------------------------------------

local lavaOffsets = { -6, 3, -2, 5, 0 }

function World.volcano(root: Instance, config: any)
	local folder = folderIn(root, "Volcano")
	local v = config.volcano
	local c = config.colors
	local ctx = Build.ctx(folder, CFrame.new(v.center))

	local y = 0
	local layers = v.layers
	for i, layer in layers do
		local size, height = layer[1], layer[2]
		local shade = c.basalt:Lerp(Color3.fromRGB(110, 96, 100), (i - 1) * 0.08)
		Build.box(ctx, "Layer" .. i, V3(0, y, 0), V3(size, height, size), shade)

		-- Lavastrom die Vorderseite hinunter (Vorderseite = +Z, zur Lobby) und über die Stufe
		local x = lavaOffsets[i] or 0
		Build.box(ctx, "Lava" .. i, V3(x, y, size / 2 + 0.2), V3(v.lavaWidth, height, 0.5), c.lava, NEON, { collide = false, shadow = false })
		local upper = layers[i + 1]
		local nextSize = if upper then upper[1] else size - 14
		local stepDepth = (size - nextSize) / 2
		local nextX = lavaOffsets[i + 1] or x
		Build.box(
			ctx,
			"LavaStep" .. i,
			V3((x + nextX) / 2, y + height, size / 2 - stepDepth / 2),
			V3(v.lavaWidth + math.abs(x - nextX), 0.3, stepDepth),
			c.lava,
			NEON,
			{ collide = false, shadow = false }
		)
		y += height
	end

	-- Krater: Rand aus Basalt, glühende Lava, Rauch
	Build.box(ctx, "RimFront", V3(0, y, 13), V3(30, 3, 4), c.basalt)
	Build.box(ctx, "RimBack", V3(0, y, -13), V3(30, 3, 4), c.basalt)
	Build.box(ctx, "RimLeft", V3(-13, y, 0), V3(4, 3, 22), c.basalt)
	Build.box(ctx, "RimRight", V3(13, y, 0), V3(4, 3, 22), c.basalt)
	local lava = Build.box(ctx, "CraterLava", V3(0, y, 0), V3(22, 2.2, 22), c.lava, NEON, { collide = false, shadow = false })
	Build.light(lava, c.lava, 60, 2)
	Build.box(ctx, "CraterGlow", V3(0, y + 1, 0), V3(10, 6, 10), c.lava, NEON, { collide = false, shadow = false, transparency = 0.25 })

	local smoke = Build.marker(ctx, "Smoke", V3(0, y + 4, 0), nil)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SmokeEmitter"
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Rate = v.smokeRate
	emitter.Lifetime = NumberRange.new(7, 10)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.SpreadAngle = Vector2.new(14, 14)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Acceleration = Vector3.new(0, 1.5, 0)
	emitter.LightEmission = 0.05
	emitter.Color = ColorSequence.new(Color3.fromRGB(96, 84, 84))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 34) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = smoke
end

---------------------------------------------------------------------------
-- Felswand am Rand
---------------------------------------------------------------------------

function World.rim(root: Instance, config: any, rng: Random)
	local folder = folderIn(root, "Rim")
	local ctx = Build.ctx(folder, CFrame.new(0, 0, 0))
	local r = config.rim
	local pH = config.world.playableHalf
	local colors = config.colors.rock

	local function block(name: string, cx: number, cz: number, sx: number, sz: number)
		local h = rng:NextNumber(r.minHeight, r.maxHeight)
		Build.box(ctx, name, V3(cx, -4, cz), V3(sx, h + 4, sz), colors[rng:NextInteger(1, #colors)], nil, { shadow = false })
	end

	local depth = r.depth
	local longLength = 2 * pH + 2 * depth
	local count = math.ceil(longLength / r.blockWidth)
	local step = longLength / count
	for i = 1, count do
		local t = -longLength / 2 + (i - 0.5) * step
		block("RimN", t, -(pH + depth / 2), step + 2, depth)
		block("RimS", t, pH + depth / 2, step + 2, depth)
	end
	local shortLength = 2 * pH
	local shortCount = math.ceil(shortLength / r.blockWidth)
	local shortStep = shortLength / shortCount
	for i = 1, shortCount do
		local t = -shortLength / 2 + (i - 0.5) * shortStep
		block("RimW", -(pH + depth / 2), t, depth, shortStep + 2)
		block("RimE", pH + depth / 2, t, depth, shortStep + 2)
	end
end

return World
