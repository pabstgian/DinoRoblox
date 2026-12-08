--!strict
--[[
	ArenaDetail/Types – Arena-Typen als umschaltbare Schichten (Map.arena.types, Standard Land).

	Ordner Types mit drei Schichten (Folder), immer alle gebaut, nur eine sichtbar:
	  Land    Felsbrocken im Feld (Boulder)
	  Wasser  zwei Becken: PoolBorder (nasser Rand), PoolDeep (tiefe Mitte), Water (MeshSlot "ArenaWater"),
	          Randsteine (Rock) und Schilf (Reed)
	  Luft    Felssäulen mit Plattform (RockPillar, RockSlab, RockCap, RockUnder) und Wind-Säulen (WindColumn)
	Umschalten: Types.apply(folder, kind) setzt die Transparenz (gespeichert im Attribut BaseTransparency), die
	Schicht bekommt das Attribut Active. Keine Kollision (Kämpfe laufen client-seitig, Kampf-Logik bleibt gleich).
	Werte: Config/MapLook/Arena.luau types, Lage: Map.arena.types. Python-Nachbau: detail_arena.py build_types
	(Zufall seed + 4, gleiche Reihenfolge).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)

local Types = {}

local V3 = Vector3.new
local TAU = math.pi * 2
local WIND = Color3.fromRGB(207, 244, 255)
local FOLIAGE = Color3.fromRGB(95, 203, 58)

--- Speichert die Grund-Transparenz jedes Teils (für apply).
local function remember(folder: Instance)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("BaseTransparency", d.Transparency)
		end
	end
end

function Types.build(K: Util.Kit, ctx: Blocks.Ctx): Folder
	local tl = K.look.types
	local types = K.a.types
	local c, y = K.c, K.y
	local rng = Util.rng(K.seed + 4)
	local top = y + K.look.floor.levels.core
	local sand = K.sand
	local root = Util.folder(ctx.parent, "Types")
	local fol: Color3 = K.th.foliage or FOLIAGE

	-- Land: Felsbrocken
	local land = Util.folder(root, "Land")
	local lc = Blocks.sub(ctx, land)
	for _, bo in tl.land.boulders do
		local bx, bz, s = bo[1], bo[2], bo[3]
		local yaw = Util.range(rng, 0, TAU)
		local tilt = Util.range(rng, -0.2, 0.2)
		local col = K.rock:Lerp(sand, 0.2)
		Util.rock(lc, "Boulder", c.x + bx, top + s * 0.25, c.z + bz, s, s * 0.7, yaw, tilt, col, K.mRock, true)
		local a2 = Util.range(rng, 0, TAU)
		Util.rock(
			lc,
			"Boulder",
			c.x + bx + math.cos(a2) * s * 0.7,
			top + s * 0.1,
			c.z + bz + math.sin(a2) * s * 0.7,
			s * 0.55,
			s * 0.4,
			yaw + 0.8,
			-tilt,
			Util.tone(col, -0.06),
			K.mRock
		)
	end

	-- Wasser: Becken
	local water = Util.folder(root, "Wasser")
	local wc = Blocks.sub(ctx, water)
	local wl = tl.water
	local wcol = K.water
	for _, pool in types.Wasser.pools do
		local dx, dz, w, d = pool[1], pool[2], pool[3], pool[4]
		local cx, cz = c.x + dx, c.z + dz
		local bd = wl.border
		Util.part(wc, "PoolBorder", CFrame.new(cx, (y + top) / 2, cz), V3(w + 2 * bd, top - y, d + 2 * bd), Util.tone(sand, -0.28), {
			material = K.mSand,
		})
		Util.part(wc, "PoolDeep", CFrame.new(cx, top + 0.1, cz), V3(w * wl.deep, 0.2, d * wl.deep), Util.tone(wcol, -0.4), {
			material = "Glass",
			transparency = wl.deepTransparency,
		})
		Util.part(wc, "Water", CFrame.new(cx, top + 0.6, cz), V3(w, 1.2, d), wcol, {
			material = "Glass",
			transparency = wl.transparency,
			reflectance = wl.reflectance,
			mesh = "ArenaWater",
		})
		for j = 0, wl.rimStones - 1 do
			local side = j % 4
			local u = Util.range(rng, 0.1, 0.9)
			local x: number, z: number = 0, 0
			if side == 0 then
				x, z = cx - w / 2 + u * w, cz - d / 2 - bd / 2
			elseif side == 1 then
				x, z = cx + w / 2 + bd / 2, cz - d / 2 + u * d
			elseif side == 2 then
				x, z = cx - w / 2 + u * w, cz + d / 2 + bd / 2
			else
				x, z = cx - w / 2 - bd / 2, cz - d / 2 + u * d
			end
			local s = Util.range(rng, 2, 4.5)
			local yaw = Util.range(rng, 0, TAU)
			local tilt = Util.range(rng, -0.2, 0.2)
			Util.rock(wc, "Rock", x, top + s * 0.15, z, s, s * 0.6, yaw, tilt, K.rock:Lerp(sand, 0.3), K.mRock)
		end
		for j = 0, wl.reeds - 1 do
			local sx = if j % 2 == 0 then -1 else 1
			local sz = if j < 2 then -1 else 1
			local h = Util.range(rng, 3, 6)
			local yaw = Util.range(rng, 0, math.pi)
			Util.part(
				wc,
				"Reed",
				CFrame.new(cx + sx * (w / 2 - 2), top + h / 2, cz + sz * (d / 2 - 2)) * CFrame.Angles(0, yaw, 0),
				V3(1.6, h, 0.6),
				fol,
				{ material = "Grass" }
			)
		end
	end

	-- Luft: Felssäulen mit Plattform, Wind-Säulen
	local air = Util.folder(root, "Luft")
	local ac = Blocks.sub(ctx, air)
	local ar = tl.air
	local rockCol = K.rock:Lerp(sand, 0.15)
	for _, isl in types.Luft.islands do
		local dx, dz, s, h = isl[1], isl[2], isl[3], isl[4]
		local cx, cz = c.x + dx, c.z + dz
		local ytop = y + h
		local r1 = Util.range(rng, 0, math.pi)
		Util.part(ac, "RockPillar", CFrame.new(cx, y + h * 0.275, cz) * CFrame.Angles(0, r1, 0), V3(s * 0.42, h * 0.55, s * 0.38), rockCol, {
			material = K.mRock,
			mesh = "RockPillar",
			shadow = true,
		})
		local r2 = Util.range(rng, 0, math.pi)
		Util.part(ac, "RockPillar", CFrame.new(cx, y + h * 0.675, cz) * CFrame.Angles(0, r2, 0), V3(s * 0.34, h * 0.35, s * 0.3), Util.tone(rockCol, -0.05), {
			material = K.mRock,
			shadow = true,
		})
		local r3 = Util.range(rng, 0, math.pi)
		Util.part(
			ac,
			"RockPillar",
			CFrame.new(cx, ytop - ar.slab - h * 0.06, cz) * CFrame.Angles(0, r3, 0),
			V3(s * 0.55, h * 0.12, s * 0.5),
			Util.tone(rockCol, 0.04),
			{ material = K.mRock }
		)
		local yaw = Util.range(rng, 0, math.pi)
		Util.part(ac, "RockSlab", CFrame.new(cx, ytop - ar.slab / 2, cz) * CFrame.Angles(0, yaw, 0), V3(s, ar.slab, s * 0.8), rockCol, {
			material = K.mRock,
			shadow = true,
		})
		Util.part(ac, "RockCap", CFrame.new(cx, ytop + 0.4, cz) * CFrame.Angles(0, yaw, 0), V3(s * 0.92, 0.8, s * 0.72), fol, { material = "Grass" })
		for j = 0, 1 do
			local a2 = yaw + j * math.pi + Util.range(rng, -0.5, 0.5)
			local r = s * 0.3
			local tilt = Util.range(rng, -0.3, 0.3)
			Util.part(
				ac,
				"RockUnder",
				CFrame.new(cx + math.cos(a2) * r, ytop - ar.slab - 2, cz + math.sin(a2) * r) * CFrame.Angles(tilt, a2, 0),
				V3(s * 0.3, 5, s * 0.25),
				Util.tone(rockCol, -0.1),
				{ material = K.mRock }
			)
		end
	end
	for _, wv in ar.wind do
		Util.part(ac, "WindColumn", Util.vertical(c.x + wv[1], y, y + ar.windHeight, c.z + wv[2]), V3(ar.windHeight, ar.windDiameter, ar.windDiameter), WIND, {
			material = "ForceField",
			transparency = ar.windTransparency,
			shape = "Cylinder",
		})
	end

	remember(root)
	return root
end

--- Zeigt nur die Schicht `kind` (Land, Wasser, Luft). Unbekannt = Standard. Rückgabe: gewählte Schicht.
function Types.apply(root: Instance, kind: string?, default: string?): string
	local chosen = kind
	if chosen == nil or root:FindFirstChild(chosen) == nil then
		chosen = default or "Land"
	end
	for _, layer in root:GetChildren() do
		local active = layer.Name == chosen
		layer:SetAttribute("Active", active)
		for _, d in layer:GetDescendants() do
			if d:IsA("BasePart") then
				local base = d:GetAttribute("BaseTransparency")
				d.Transparency = if active then (if type(base) == "number" then base else 0) else 1
			end
		end
	end
	return chosen :: string
end

return Types
