--!strict
--[[
	Decor – Bäume, Felsen, Farne und ihre Verteilung (nur Server).

	Jedes Deko-Stück ist ein kleines Model aus 2 bis 5 Quadern (verankert, kein Schatten, keine
	Kollision ausser Stamm/Fels). Die Verteilung ist deterministisch (Config/Lobby.luau, world.seed)
	und hält Abstand zu Stationen, Wegen, Platz und Vulkan.

	Baumarten:
	  "lush"  grüner Laubbaum (Stamm + 3 Kronen-Quader)
	  "palm"  Palmfarn (Stamm + 2 gekreuzte Wedel + Krone)
	  "dry"   Trias-Strauch: kahler Baum oder Kaktus
	  "snow"  Kiefer mit Schnee (3 Stufen + Schneehaube)
]]

local Build = require(script.Parent.Build)

local Decor = {}

local V3 = Vector3.new

---------------------------------------------------------------------------
-- Einzelne Stücke
---------------------------------------------------------------------------

local function newModel(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	return model
end

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

--- Baum an `cf` (Boden). kind: "lush", "palm", "dry", "snow".
function Decor.tree(parent: Instance, cf: CFrame, kind: string, scale: number, rng: Random, colors: any): Model
	local model = newModel(parent, "Tree_" .. kind)
	local ctx = Build.ctx(model, cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local s = scale
	if kind == "lush" then
		local h = rng:NextNumber(5, 8) * s
		local leaf = pick(colors.leaf, rng)
		Build.box(ctx, "Trunk", V3(0, 0, 0), V3(1.6 * s, h, 1.6 * s), colors.trunk, nil, { shadow = false })
		Build.box(ctx, "Crown1", V3(0, h - 1, 0), V3(7 * s, 3 * s, 7 * s), leaf, nil, { collide = false, shadow = false })
		Build.box(ctx, "Crown2", V3(0, h + 2 * s - 1, 0), V3(5 * s, 3 * s, 5 * s), Build.mix(leaf, Color3.new(1, 1, 1), 0.08), nil, { collide = false, shadow = false })
		Build.box(ctx, "Crown3", V3(0, h + 5 * s - 1, 0), V3(3 * s, 2.4 * s, 3 * s), Build.mix(leaf, Color3.new(1, 1, 1), 0.16), nil, { collide = false, shadow = false })
	elseif kind == "palm" then
		local h = rng:NextNumber(6, 9) * s
		local leaf = colors.leaf[2]
		Build.box(ctx, "Trunk", V3(0, 0, 0), V3(1.2 * s, h, 1.2 * s), colors.trunk, nil, { shadow = false })
		Build.box(ctx, "FrondA", V3(0, h, 0), V3(10 * s, 0.5, 2.2 * s), leaf, nil, { collide = false, shadow = false })
		Build.box(ctx, "FrondB", V3(0, h + 0.1, 0), V3(2.2 * s, 0.5, 10 * s), leaf, nil, { collide = false, shadow = false })
		Build.box(ctx, "Crown", V3(0, h + 0.5, 0), V3(2 * s, 1.6 * s, 2 * s), colors.leaf[3], nil, { collide = false, shadow = false })
	elseif kind == "dry" then
		if rng:NextNumber() < 0.5 then
			-- Kaktus
			local h = rng:NextNumber(4, 6.5) * s
			local green = Color3.fromRGB(70, 140, 72)
			Build.box(ctx, "Cactus", V3(0, 0, 0), V3(1.6 * s, h, 1.6 * s), green, nil, { shadow = false })
			Build.box(ctx, "ArmSide", V3(1.5 * s, h * 0.45, 0), V3(1.5 * s, 1.1 * s, 1.1 * s), green, nil, { collide = false, shadow = false })
			Build.box(ctx, "ArmUp", V3(2.0 * s, h * 0.45, 0), V3(1.1 * s, 2.4 * s, 1.1 * s), green, nil, { collide = false, shadow = false })
		else
			-- kahler Baum
			local h = rng:NextNumber(4.5, 7) * s
			local wood = Color3.fromRGB(110, 86, 66)
			Build.box(ctx, "Trunk", V3(0, 0, 0), V3(1.4 * s, h, 1.4 * s), wood, nil, { shadow = false })
			Build.box(ctx, "BranchA", V3(0.2, h * 0.7, 0), V3(0.9 * s, 3.4 * s, 0.9 * s), wood, nil, { collide = false, shadow = false, rot = Vector3.new(0, 0, -38) })
			Build.box(ctx, "BranchB", V3(-0.2, h * 0.8, 0), V3(0.9 * s, 3 * s, 0.9 * s), wood, nil, { collide = false, shadow = false, rot = Vector3.new(0, 0, 40) })
		end
	else
		-- snow: Kiefer
		local pine = Color3.fromRGB(46, 104, 66)
		local snow = Color3.fromRGB(244, 247, 252)
		Build.box(ctx, "Trunk", V3(0, 0, 0), V3(1.2 * s, 4 * s, 1.2 * s), colors.trunk, nil, { shadow = false })
		Build.box(ctx, "Tier1", V3(0, 3 * s, 0), V3(8 * s, 2.2 * s, 8 * s), pine, nil, { collide = false, shadow = false })
		Build.box(ctx, "Tier2", V3(0, 5 * s, 0), V3(6 * s, 2.2 * s, 6 * s), pine, nil, { collide = false, shadow = false })
		Build.box(ctx, "Tier3", V3(0, 7 * s, 0), V3(4 * s, 2.2 * s, 4 * s), pine, nil, { collide = false, shadow = false })
		Build.box(ctx, "Snow", V3(0, 9 * s, 0), V3(2.6 * s, 1.6 * s, 2.6 * s), snow, nil, { collide = false, shadow = false })
	end
	return model
end

--- Fels (2 Quader) an `cf`.
function Decor.rock(parent: Instance, cf: CFrame, scale: number, rng: Random, colors: any, snowCap: boolean?): Model
	local model = newModel(parent, "Rock")
	local ctx = Build.ctx(model, cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local c = pick(colors.rock, rng)
	local w, h, d = rng:NextNumber(3, 6) * scale, rng:NextNumber(2, 4.5) * scale, rng:NextNumber(3, 5.5) * scale
	Build.box(ctx, "Rock", V3(0, -0.3, 0), V3(w, h, d), c, nil, { shadow = false })
	Build.box(ctx, "RockSmall", V3(w * 0.45, -0.3, d * 0.3), V3(w * 0.5, h * 0.55, d * 0.5), Build.mix(c, Color3.new(0, 0, 0), 0.12), nil, { shadow = false })
	if snowCap then
		Build.box(ctx, "Snow", V3(0, h - 0.5, 0), V3(w * 0.85, 0.9, d * 0.85), colors.snow, nil, { collide = false, shadow = false })
	end
	return model
end

--- Farn: 3 schräge Blätter an `cf`.
function Decor.fern(parent: Instance, cf: CFrame, scale: number, rng: Random, colors: any): Model
	local model = newModel(parent, "Fern")
	local ctx = Build.ctx(model, cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local leaf = pick(colors.leaf, rng)
	local s = scale
	Build.box(ctx, "LeafM", V3(0, 0, 0), V3(0.4, 3.4 * s, 1.8 * s), leaf, nil, { collide = false, shadow = false })
	Build.box(ctx, "LeafL", V3(-0.5 * s, 0, 0), V3(0.4, 3 * s, 1.6 * s), Build.mix(leaf, Color3.new(1, 1, 1), 0.1), nil, { collide = false, shadow = false, rot = Vector3.new(0, 20, 24) })
	Build.box(ctx, "LeafR", V3(0.5 * s, 0, 0), V3(0.4, 3 * s, 1.6 * s), Build.mix(leaf, Color3.new(0, 0, 0), 0.1), nil, { collide = false, shadow = false, rot = Vector3.new(0, -20, -24) })
	return model
end

---------------------------------------------------------------------------
-- Verteilung
---------------------------------------------------------------------------

export type Placed = { pos: Vector3, angle: number }

--- Abstand eines Punktes (XZ) zur Strecke a-b (XZ).
local function distToSegment(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local lenSq = dx * dx + dz * dz
	local t = 0
	if lenSq > 0 then
		t = math.clamp(((px - ax) * dx + (pz - az) * dz) / lenSq, 0, 1)
	end
	local cx, cz = ax + dx * t, az + dz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end

--- Welche Baumart passt zur Richtung (Grad von Norden, Uhrzeigersinn, -180..180).
local function treeKindFor(angleDeg: number, rng: Random): string
	if angleDeg >= -120 and angleDeg < -30 then
		return "dry" -- Trias-Seite
	elseif angleDeg >= -30 and angleDeg < 30 then
		return "lush" -- Jura/Kreide
	elseif angleDeg >= 30 and angleDeg < 100 then
		return "snow" -- Eiszeit-Seite
	end
	return if rng:NextNumber() < 0.5 then "lush" else "palm"
end

--[[
	Verteilt Bäume, Felsen und Farne.
	`config` = Config/Lobby.luau, `stations` = Liste { pos: Vector3, path: {a: Vector3, b: Vector3} }
	(Mitte jeder Station und Anfang/Ende ihres Weges).
]]
function Decor.scatter(parent: Instance, config: any, stations: { { pos: Vector3, a: Vector3, b: Vector3 } }, rng: Random): number
	local d = config.decor
	local half = config.world.playableHalf - 8
	local volcano = config.volcano.center
	local colors = config.colors

	--- shrink: um so viel darf die Deko näher an Stationen/Platz heran (kleine Stücke dürfen näher).
	--- pathMargin: Mindestabstand zur Wegmitte (Weg ist halb so breit wie `paths.width`).
	local function isFree(x: number, z: number, shrink: number, pathMargin: number): boolean
		if math.sqrt(x * x + z * z) < d.plazaKeepOut - shrink then
			return false
		end
		if math.sqrt((x - volcano.X) ^ 2 + (z - volcano.Z) ^ 2) < d.volcanoKeepOut then
			return false
		end
		for _, st in stations do
			if math.sqrt((x - st.pos.X) ^ 2 + (z - st.pos.Z) ^ 2) < d.stationKeepOut - shrink then
				return false
			end
			if distToSegment(x, z, st.a.X, st.a.Z, st.b.X, st.b.Z) < pathMargin then
				return false
			end
		end
		return true
	end

	local function findSpot(shrink: number, pathMargin: number): (number?, number?)
		for _ = 1, d.maxAttempts do
			local x = rng:NextNumber(-half, half)
			local z = rng:NextNumber(-half, half)
			if isFree(x, z, shrink, pathMargin) then
				return x, z
			end
		end
		return nil, nil
	end

	local folder = Instance.new("Folder")
	folder.Name = "Decor"

	local placed = 0
	for _ = 1, d.trees do
		local x, z = findSpot(0, d.pathKeepOut + 1)
		if x and z then
			local angle = math.deg(math.atan2(x, -z))
			local kind = treeKindFor(angle, rng)
			Decor.tree(folder, CFrame.new(x, 0, z), kind, rng:NextNumber(0.85, 1.4), rng, colors)
			placed += 1
		end
	end
	for _ = 1, d.rocks do
		local x, z = findSpot(6, d.pathKeepOut + 2)
		if x and z then
			local angle = math.deg(math.atan2(x, -z))
			Decor.rock(folder, CFrame.new(x, 0, z), rng:NextNumber(0.8, 1.6), rng, colors, angle >= 30 and angle < 100)
			placed += 1
		end
	end
	for _ = 1, d.ferns do
		local x, z = findSpot(8, d.pathKeepOut - 1)
		if x and z then
			Decor.fern(folder, CFrame.new(x, 0, z), rng:NextNumber(0.9, 1.4), rng, colors)
			placed += 1
		end
	end
	folder.Parent = parent
	return placed
end

return Decor
