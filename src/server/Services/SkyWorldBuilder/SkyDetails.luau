--!strict
--[[
	SkyDetails – Detail-Deko der Drachenwelt (17.12.2026): Büsche, Blumen, Farne, Felsen, Kristalle, Pilze,
	Säulenreste, Laternen, Fahnen, Banner, Wimpel, Ranken, hängende Wurzeln/Zapfen, Wasser-/Lava-/Licht-/Eisfälle,
	Fels-Brocken an den Inselrändern, Trittsteine zu den Satelliten, Drachen-Siegel unter der offenen Arena.

	Baut NUR Workspace.Drachenwelt/<Set>/Details (ersetzt nur diesen Ordner). Alle anderen Teile des Sets (und fremde
	Modelle, z. B. Zeitmaschine/Teleports) bleiben unverändert.
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).buildDetails()          -- alle vier
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).buildDetails("Tempel")
	SkyWorldBuilder.build() ruft es am Ende selbst auf.

	Platz-Prüfung: Boden-Deko kommt nur auf freie Stellen. Belegt ist, was im Set (ausser Details/Himmel) oder sonst in
	Workspace nahe am Set über den Boden ragt (Achsen-Kasten von oben). Platz, Nische, Tribünen-Innenraum und die
	Glaswand-Seite bleiben frei. Neu gebaute fremde Teile? Einfach buildDetails erneut laufen lassen.

	Unterseiten (19.12.2026): Wurzeln, Kristalle, Zapfen und Tropfen unter Lobby, Arena und Satelliten baut SkyDetails.hang in
	den Ordner Details/Unterhang, per Strahl von unten an den echten Fels (<Set>/Unterseite). build() ruft es auf, wenn die
	Unterseite schon steht, sonst macht es SkyUnderside.apply am Ende. Kein fester Fels über dem Punkt: nichts bauen.

	Performance: alles Anchored, CanCollide/CanQuery/CanTouch aus, CastShadow aus (Util.part), SmoothPlastic/Neon/Ice,
	kleine Bausteine aus Grundformen (gleiche Formen zeichnet Roblox gesammelt), wenige Lichter ohne Schatten.
	Der Client hängt Details ausserhalb des Sets aus (Controllers/SkyWorldSkyController), wie den Himmel.
	Mengen und Teile-Richtwert: Config/MapLook/SkyWorld.luau `details`.
]]

local Workspace = game:GetService("Workspace")

local SkyDetails = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

local H: any = nil -- Helfer aus SkyWorldBuilder.kit()

local FLOWERS = {
	Color3.fromHex("#FF5C7A"),
	Color3.fromHex("#FFC531"),
	Color3.fromHex("#FFFFFF"),
	Color3.fromHex("#B05CFF"),
	Color3.fromHex("#FF8A3D"),
	Color3.fromHex("#3FA9FF"),
}

---------------------------------------------------------------------------
-- Belegung (von oben gesehen, Achsen-Kästen in Set-Koordinaten)
---------------------------------------------------------------------------

local CELL = 16

local function newOcc(): any
	return { cells = {} }
end

local function addBox(occ: any, b: any)
	for cx = math.floor(b.x0 / CELL), math.floor(b.x1 / CELL) do
		for cz = math.floor(b.z0 / CELL), math.floor(b.z1 / CELL) do
			local key = cx * 100000 + cz
			local list = occ.cells[key]
			if list == nil then
				list = {}
				occ.cells[key] = list
			end
			table.insert(list, b)
		end
	end
end

local function boxOf(p: BasePart, inv: CFrame): any
	local cf = inv * p.CFrame
	local s = p.Size / 2
	local xv, yv, zv = cf.XVector, cf.YVector, cf.ZVector
	local ex = math.abs(xv.X) * s.X + math.abs(yv.X) * s.Y + math.abs(zv.X) * s.Z
	local ey = math.abs(xv.Y) * s.X + math.abs(yv.Y) * s.Y + math.abs(zv.Y) * s.Z
	local ez = math.abs(xv.Z) * s.X + math.abs(yv.Z) * s.Y + math.abs(zv.Z) * s.Z
	local c = cf.Position
	return { x0 = c.X - ex, x1 = c.X + ex, y0 = c.Y - ey, y1 = c.Y + ey, z0 = c.Z - ez, z1 = c.Z + ez }
end

--- Frei, wenn kein Kasten den Kreis-Kasten (x, z, r) in der Höhe y0..y1 schneidet.
local function free(occ: any, x: number, z: number, r: number, y0: number, y1: number): boolean
	local seen = {}
	for cx = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
		for cz = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
			local list = occ.cells[cx * 100000 + cz]
			if list then
				for _, b in list do
					if not seen[b] then
						seen[b] = true
						if b.x0 < x + r and b.x1 > x - r and b.z0 < z + r and b.z1 > z - r and b.y1 > y0 and b.y0 < y1 then
							return false
						end
					end
				end
			end
		end
	end
	return true
end

local function claim(occ: any, x: number, z: number, r: number, y0: number, y1: number)
	addBox(occ, { x0 = x - r, x1 = x + r, z0 = z - r, z1 = z + r, y0 = y0, y1 = y1 })
end

--- Alles, was schon steht: das Set (ohne Details/Himmel) und fremde Teile nahe am Set.
local function collect(occ: any, root: Instance, setFolder: Instance, origin: Vector3)
	local inv = CF(origin):Inverse()
	local skip = {}
	for _, name in { "Details", "Himmel" } do
		local f = setFolder:FindFirstChild(name)
		if f then
			skip[f] = true
		end
	end
	local function take(p: BasePart)
		local b = boxOf(p, inv)
		-- flache Bäche/Risse: keine Deko darauf
		if string.find(p.Name, "Stream", 1, true) or string.find(p.Name, "Crack", 1, true) then
			b.y1 += 3
		end
		if b.y1 < -400 or b.y0 > 700 or b.x1 < -1500 or b.x0 > 1500 or b.z1 < -1500 or b.z0 > 1700 then
			return
		end
		addBox(occ, b)
	end
	for _, child in setFolder:GetChildren() do
		if not skip[child] then
			for _, d in child:GetDescendants() do
				if d:IsA("BasePart") then
					take(d)
				end
			end
		end
	end
	for _, top in Workspace:GetChildren() do
		if top ~= root and not top:IsA("Terrain") and not top:IsA("Camera") and top.Name ~= "MapNeu" then
			if top:IsA("BasePart") then
				take(top)
			end
			for _, d in top:GetDescendants() do
				if d:IsA("BasePart") then
					take(d)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Kleine Bauteile
---------------------------------------------------------------------------

local BALL = { shape = "Ball" }

local function pick(rng: any, list: { any }): any
	return list[math.clamp(math.floor(H.range(rng, 1, #list + 1)), 1, #list)]
end

local function bush(ctx: any, x: number, y: number, z: number, s: number, c1: Color3, c2: Color3, rng: any, opts: any?)
	local o = opts or BALL
	local a = H.range(rng, 0, TAU)
	H.part(ctx, "Bush", CF(x, y + s * 0.4, z), V3(s, s, s), c1, o)
	H.part(ctx, "Bush", CF(x + math.cos(a) * s * 0.45, y + s * 0.28, z + math.sin(a) * s * 0.45), V3(s * 0.72, s * 0.72, s * 0.72), c2, o)
	H.part(ctx, "Bush", CF(x - math.cos(a + 0.6) * s * 0.42, y + s * 0.26, z - math.sin(a + 0.6) * s * 0.42), V3(s * 0.62, s * 0.62, s * 0.62), H.tone(c1, 0.08), o)
end

local function rocks(ctx: any, x: number, y: number, z: number, s: number, col: Color3, rng: any, cap: Color3?)
	local cf = CF(x, y + s * 0.22, z) * ANG(rad(H.range(rng, -12, 12)), H.range(rng, 0, TAU), rad(H.range(rng, -12, 12)))
	H.part(ctx, "Rock", cf, V3(s, s * 0.6, s * 0.8), H.tone(col, 0.06))
	local a = H.range(rng, 0, TAU)
	H.part(ctx, "Rock", CF(x + math.cos(a) * s * 0.55, y + s * 0.12, z + math.sin(a) * s * 0.55) * ANG(0, a, rad(20)), V3(s * 0.5, s * 0.4, s * 0.45), H.tone(col, -0.05))
	if cap then
		H.part(ctx, "RockCap", cf * CF(0, s * 0.31, 0), V3(s * 0.85, 0.35, s * 0.68), cap)
	end
end

local function flowers(ctx: any, x: number, y: number, z: number, s: number, leaf: Color3, rng: any, colors: { Color3 }?)
	H.disc(ctx, "FlowerLeaves", x, z, s * 1.6, y, y + 0.5, leaf)
	local list = colors or FLOWERS
	for k = 1, 3 do
		local a = k / 3 * TAU + H.range(rng, -0.4, 0.4)
		local r = s * H.range(rng, 0.2, 0.55)
		local d = s * H.range(rng, 0.32, 0.45)
		H.part(ctx, "Flower", CF(x + math.cos(a) * r, y + 0.55 + d * 0.3, z + math.sin(a) * r), V3(d, d, d), pick(rng, list), BALL)
	end
end

local function fern(ctx: any, x: number, y: number, z: number, s: number, c1: Color3, c2: Color3, rng: any)
	local a0 = H.range(rng, 0, TAU)
	for k = 1, 4 do
		local a = a0 + k / 4 * TAU
		local cf = CF(x, y, z) * ANG(0, a, 0) * ANG(rad(H.range(rng, 28, 42)), 0, 0) * CF(0, 0, -s / 2)
		H.part(ctx, "FernLeaf", cf, V3(s * 0.34, 0.3, s), if k % 2 == 0 then c1 else c2)
	end
end

local function tuft(ctx: any, x: number, y: number, z: number, s: number, col: Color3, rng: any)
	for k = 1, 3 do
		local a = k / 3 * TAU + H.range(rng, -0.3, 0.3)
		local cf = CF(x + math.cos(a) * 0.4, y + s * 0.4, z + math.sin(a) * 0.4) * ANG(0, -a, rad(H.range(rng, 10, 24)))
		H.part(ctx, "GrassBlade", cf, V3(0.35, s, 0.7), H.tone(col, (k - 2) * 0.06))
	end
end

local function shards(ctx: any, x: number, y: number, z: number, s: number, c1: Color3, c2: Color3, rng: any, opts: any?)
	local cf = CF(x, y - 0.3, z) * ANG(rad(H.range(rng, -14, 14)), H.range(rng, 0, TAU), rad(H.range(rng, -14, 14)))
	H.crystal(ctx, cf, s * 0.32, s, c1, opts)
	local a = H.range(rng, 0, TAU)
	H.crystal(ctx, CF(x + math.cos(a) * s * 0.3, y - 0.3, z + math.sin(a) * s * 0.3) * ANG(0, -a, -rad(H.range(rng, 20, 35))), s * 0.22, s * 0.55, c2, opts)
end

local function mushrooms(ctx: any, x: number, y: number, z: number, s: number, stem: Color3, cap: Color3, rng: any)
	for k = 1, 2 do
		local f = if k == 1 then 1 else 0.6
		local a = H.range(rng, 0, TAU)
		local px, pz = x + (k - 1) * math.cos(a) * s * 0.6, z + (k - 1) * math.sin(a) * s * 0.6
		local h = s * 0.8 * f
		H.disc(ctx, "MushroomStem", px, pz, s * 0.22 * f, y, y + h, stem)
		H.disc(ctx, "MushroomCap", px, pz, s * f, y + h, y + h + s * 0.22 * f, cap, { material = "Neon" })
	end
end

local function brokenColumn(ctx: any, x: number, y: number, z: number, s: number, col: Color3, rng: any)
	H.column(ctx, x, y, z, s * H.range(rng, 1.6, 3), s * 0.7, H.tone(col, 0.1))
	local a = H.range(rng, 0, TAU)
	H.part(ctx, "RuinDrum", CF(x + math.cos(a) * s * 1.1, y + s * 0.35, z + math.sin(a) * s * 1.1) * ANG(0, a, 0), V3(s * 1.1, s * 0.7, s * 0.7), H.tone(col, 0.04), { shape = "Cylinder" })
end

local function deadShrub(ctx: any, x: number, y: number, z: number, s: number, col: Color3, rng: any)
	for k = 1, 3 do
		local a = k / 3 * TAU + H.range(rng, -0.4, 0.4)
		local tip = V3(x + math.cos(a) * s * 0.5, y + s * H.range(rng, 0.7, 1.1), z + math.sin(a) * s * 0.5)
		H.beam(ctx, "DeadBranch", V3(x, y, z), tip, 0.45, col)
	end
end

local function lavaPuddle(ctx: any, x: number, y: number, z: number, s: number, th: any, rng: any)
	H.disc(ctx, "LavaPuddle", x, z, s, y - 0.2, y + 0.25, th.lava, { material = "Neon" })
	for k = 1, 3 do
		local a = k / 3 * TAU + H.range(rng, -0.4, 0.4)
		H.part(ctx, "PuddleRock", CF(x + math.cos(a) * s * 0.5, y + 0.4, z + math.sin(a) * s * 0.5) * ANG(0, -a, rad(H.range(rng, -10, 10))), V3(s * 0.35, s * 0.25, s * 0.5), H.tone(th.rock, 0.12))
	end
end

local function lavaRock(ctx: any, x: number, y: number, z: number, s: number, th: any, rng: any)
	local cf = CF(x, y + s * 0.3, z) * ANG(0, H.range(rng, 0, TAU), rad(H.range(rng, -8, 8)))
	H.part(ctx, "Rock", cf, V3(s, s * 0.7, s * 0.85), H.tone(th.rock, 0.1))
	H.part(ctx, "RockLava", cf * CF(0, s * 0.36, 0) * ANG(0, rad(30), 0), V3(s * 0.9, 0.2, 0.35), th.lava, { material = "Neon" })
	H.part(ctx, "RockLava", cf * CF(s * 0.51, 0, 0), V3(0.2, s * 0.6, 0.35), th.lava, { material = "Neon" })
end

local function snowMound(ctx: any, x: number, y: number, z: number, s: number, rng: any)
	local a = H.range(rng, 0, TAU)
	H.part(ctx, "SnowMound", CF(x, y + s * 0.16, z) * ANG(0, a, 0), V3(s, s * 0.32, s * 0.75), WHITE)
	H.part(ctx, "SnowMound", CF(x + math.cos(a) * s * 0.3, y + s * 0.3, z - math.sin(a) * s * 0.3) * ANG(0, a + 0.7, 0), V3(s * 0.55, s * 0.3, s * 0.5), Color3.fromHex("#EEF6FF"))
end

local function lantern(ctx: any, x: number, y: number, z: number, h: number, pole: Color3, glow: Color3, withLight: boolean)
	H.disc(ctx, "LanternPole", x, z, 0.6, y, y + h, pole)
	local head = H.part(ctx, "LanternHead", CF(x, y + h + 1, z), V3(1.4, 2, 1.4), glow, { material = "Neon" })
	H.part(ctx, "LanternCap", CF(x, y + h + 2.25, z) * ANG(0, rad(45), 0), V3(1.9, 0.5, 1.9), pole)
	if withLight then
		H.light(head, glow, 16, 0.9)
	end
end

local function flagPole(ctx: any, x: number, y: number, z: number, h: number, pole: Color3, flag: Color3, tip: Color3, yaw: number)
	H.disc(ctx, "FlagPole", x, z, 0.55, y, y + h, pole)
	local fh, fl = h * 0.22, h * 0.34
	H.part(ctx, "Flag", CF(x, y + h - fh / 2 - 0.4, z) * ANG(0, yaw, 0) * CF(fl / 2 + 0.3, 0, 0) * ANG(0, rad(8), 0), V3(fl, fh, 0.25), flag)
	H.part(ctx, "FlagTip", CF(x, y + h + 0.5, z), V3(1.1, 1.1, 1.1), tip, BALL)
end

--- Kleiner Fels-Brocken in der Luft: Gras/Schnee-Deckel, Erde, Spitze nach unten.
local function floatRock(ctx: any, x: number, y: number, z: number, s: number, th: any, rng: any, top: boolean)
	if top then
		H.disc(ctx, "FloatTop", x, z, s, y - 0.9, y, th.lip, { material = th.lipMat })
		H.disc(ctx, "FloatDirt", x, z, s * 0.9, y - 2.4, y - 0.85, th.dirt)
		H.spike(ctx, "FloatRock", x, y - 2.3, z, s * 0.7, s * H.range(rng, 0.8, 1.2), H.range(rng, 0, TAU), H.tone(th.rock, 0.05))
	else
		local cf = CF(x, y, z) * ANG(H.range(rng, 0, 1), H.range(rng, 0, TAU), H.range(rng, 0, 1))
		H.part(ctx, "FloatChunk", cf, V3(s, s * 0.7, s * 0.8), H.tone(th.rock, 0.06))
		H.spike(ctx, "FloatChunkTip", x, y - s * 0.2, z, s * 0.6, s * 0.9, H.range(rng, 0, TAU), H.tone(th.rock, -0.05))
	end
end

---------------------------------------------------------------------------
-- Themen: Boden-Deko (Gewicht, Radius, Höhe, Bau)
---------------------------------------------------------------------------

local function groundProps(id: string, th: any): { any }
	if id == "Tempel" then
		return {
			{ w = 26, r = 2.6, h = 4, fn = function(c, x, y, z, rng) bush(c, x, y, z, H.range(rng, 3.2, 5), th.foliage, th.foliage2, rng) end },
			{ w = 20, r = 2.2, h = 2, fn = function(c, x, y, z, rng) flowers(c, x, y, z, H.range(rng, 1.8, 2.6), th.foliage, rng) end },
			{ w = 14, r = 2.6, h = 3, fn = function(c, x, y, z, rng) fern(c, x, y, z, H.range(rng, 3.5, 5.5), th.foliage, th.foliage2, rng) end },
			{ w = 12, r = 1.2, h = 3, fn = function(c, x, y, z, rng) tuft(c, x, y, z, H.range(rng, 2, 3.4), th.foliage2, rng) end },
			{ w = 16, r = 3, h = 3, fn = function(c, x, y, z, rng) rocks(c, x, y, z, H.range(rng, 3, 5), th.stone, rng, th.foliage2) end },
			{ w = 6, r = 3.5, h = 9, fn = function(c, x, y, z, rng) brokenColumn(c, x, y, z, H.range(rng, 2.8, 3.6), th.stone, rng) end },
		}
	elseif id == "Kristall" then
		return {
			{ w = 28, r = 2.4, h = 6, fn = function(c, x, y, z, rng) shards(c, x, y, z, H.range(rng, 4, 7), th.crystal, th.crystal2, rng, { material = "Neon", transparency = 0.1 }) end },
			{ w = 22, r = 2.6, h = 4, fn = function(c, x, y, z, rng) mushrooms(c, x, y, z, H.range(rng, 2.6, 4), th.glass, pick(rng, { th.crystal, th.crystal2, th.banner }), rng) end },
			{ w = 20, r = 2.6, h = 4, fn = function(c, x, y, z, rng) bush(c, x, y, z, H.range(rng, 3, 4.6), th.foliage, th.foliage2, rng) end },
			{ w = 16, r = 3, h = 3, fn = function(c, x, y, z, rng) rocks(c, x, y, z, H.range(rng, 3, 5), th.rock, rng) end },
			{ w = 10, r = 1.2, h = 3, fn = function(c, x, y, z, rng) tuft(c, x, y, z, H.range(rng, 2, 3.2), th.lip, rng) end },
		}
	elseif id == "Feuer" then
		return {
			{ w = 26, r = 3, h = 4, fn = function(c, x, y, z, rng) lavaRock(c, x, y, z, H.range(rng, 3, 5), th, rng) end },
			{ w = 22, r = 2.4, h = 7, fn = function(c, x, y, z, rng) shards(c, x, y, z, H.range(rng, 4.5, 8), th.crystal, H.tone(th.crystal, 0.12), rng) end },
			{ w = 18, r = 2.2, h = 4, fn = function(c, x, y, z, rng) deadShrub(c, x, y, z, H.range(rng, 3, 4.5), th.trunk, rng) end },
			{ w = 12, r = 3, h = 1, fn = function(c, x, y, z, rng) lavaPuddle(c, x, y, z, H.range(rng, 3.5, 5.5), th, rng) end },
			{ w = 12, r = 2.4, h = 4, fn = function(c, x, y, z, rng) mushrooms(c, x, y, z, H.range(rng, 2.2, 3.2), th.rock, th.flame, rng) end },
			{ w = 10, r = 2.6, h = 4, fn = function(c, x, y, z, rng) bush(c, x, y, z, H.range(rng, 2.6, 3.6), th.foliage, th.foliage2, rng) end },
		}
	else -- Eis
		return {
			{ w = 24, r = 3.4, h = 3, fn = function(c, x, y, z, rng) snowMound(c, x, y, z, H.range(rng, 5, 8), rng) end },
			{ w = 24, r = 2.4, h = 6, fn = function(c, x, y, z, rng) shards(c, x, y, z, H.range(rng, 4, 7), th.ice, th.crystal2, rng, { material = "Ice", transparency = 0.1 }) end },
			{ w = 22, r = 2.6, h = 5, fn = function(c, x, y, z, rng)
				local s = H.range(rng, 3, 4.4)
				bush(c, x, y, z, s, th.foliage, th.foliage2, rng)
				H.part(c, "BushSnow", CF(x, y + s * 0.85, z), V3(s * 0.7, s * 0.35, s * 0.7), WHITE)
			end },
			{ w = 16, r = 3, h = 3, fn = function(c, x, y, z, rng) rocks(c, x, y, z, H.range(rng, 3, 5), th.rock, rng, WHITE) end },
			{ w = 6, r = 4, h = 16, fn = function(c, x, y, z, rng) H.pine(c, x, y, z, H.range(rng, 10, 15), th, true) end },
		}
	end
end

--- Grosse Deko hinter der Tribüne (Silhouette über der Rückwand).
--- Voxel-Baum aus ServerStorage.MapModels.Trees (Pivot = Stammfuss) an (x, y, z), skaliert und gedreht.
--- Nur Deko: verankert, ohne Kollision/Abfrage/Berührung. Rückgabe: Teile (nil, wenn das Modell fehlt).
local function modelTree(ctx: any, name: string, x: number, y: number, z: number, scale: number, yaw: number): number?
	local lib = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local trees = lib and lib:FindFirstChild("Trees")
	local src = trees and trees:FindFirstChild(name)
	if not (src and src:IsA("Model")) then
		return nil
	end
	local model = src:Clone()
	if math.abs(scale - 1) > 0.001 then
		model:ScaleTo(scale)
	end
	model:PivotTo(ctx.origin * CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0))
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			n += 1
		end
	end
	model.Parent = ctx.parent
	ctx.counter.n += n
	return n
end

--- Halbe Kronenbreite und Höhe eines Baum-Modells (Studs, unskaliert).
local function treeSize(name: string): (number, number)
	local lib = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local trees = lib and lib:FindFirstChild("Trees")
	local src = trees and trees:FindFirstChild(name)
	if src and src:IsA("Model") then
		local _, size = src:GetBoundingBox()
		return math.max(size.X, size.Z) / 2, size.Y
	end
	return 20, 40
end

local function tallProp(ctx: any, id: string, th: any, x: number, y: number, z: number, rng: any)
	if id == "Tempel" then
		if H.range(rng, 0, 1) > 0.45 then
			H.palm(ctx, x, y, z, H.range(rng, 26, 36), th, rng)
		else
			H.roundTree(ctx, x, y, z, H.range(rng, 28, 40), th.trunk, th.foliage, th.foliage2, rng)
		end
	elseif id == "Kristall" then
		H.cluster(ctx, x, y, z, H.range(rng, 14, 22), th.crystal, th.crystal2, rng, { material = "Neon", transparency = 0.12 }, 4)
	elseif id == "Feuer" then
		local h = H.range(rng, 26, 42)
		local cf = CF(x, y - 0.5, z) * ANG(rad(H.range(rng, -6, 6)), H.range(rng, 0, TAU), rad(H.range(rng, -6, 6)))
		H.crystal(ctx, cf, H.range(rng, 6, 9), h, th.crystal, nil, true)
		H.part(ctx, "SpireVein", cf * CF(0, h * 0.45, -3.6) * ANG(0, 0, rad(8)), V3(1, h * 0.6, 0.4), th.lava, { material = "Neon" })
		H.crystal(ctx, CF(x + 5, y - 0.5, z + 3) * ANG(0, 0, rad(-18)), 4, h * 0.45, H.tone(th.crystal, 0.1))
	else
		H.pine(ctx, x, y, z, H.range(rng, 26, 38), th, true)
	end
end

---------------------------------------------------------------------------
-- Hängendes (Ränder, Unterseiten)
---------------------------------------------------------------------------

--- Über eine Kante hängend (Oberkante y, p = Kantenpunkt, out = nach aussen).
local function hangTop(ctx: any, id: string, th: any, p: Vector3, out: Vector3, y: number, rng: any, scale: number)
	if id == "Tempel" then
		local L = H.range(rng, 10, 30) * scale
		H.sheet(ctx, "HangVine", V3(p.X, y + 0.25, p.Z), out, H.range(rng, 0.9, 1.4), L, 0.45, if H.range(rng, 0, 1) > 0.5 then th.foliage else H.tone(th.foliage, -0.08))
		local q = p + out * 1.1 + V3(0, y - L, 0)
		local c = if H.range(rng, 0, 1) > 0.7 then pick(rng, FLOWERS) else th.foliage2
		H.part(ctx, "HangLeaves", CF(q), V3(2.4, 2.4, 2.4), c, BALL)
	elseif id == "Kristall" then
		local q = p + out * 0.6
		H.spike(ctx, "HangCrystal", q.X, y - 1.5, q.Z, H.range(rng, 1.6, 2.6) * scale, H.range(rng, 5, 11) * scale, H.range(rng, 0, TAU), if H.range(rng, 0, 1) > 0.5 then th.crystal else th.crystal2, { material = "Neon", transparency = 0.1 })
		H.sheet(ctx, "GlowMoss", V3(p.X, y + 0.1, p.Z), out, H.range(rng, 2, 4), H.range(rng, 2, 4), 0.3, th.foliage, { material = "Neon", transparency = 0.25 })
	elseif id == "Feuer" then
		local L = H.range(rng, 6, 18) * scale
		H.sheet(ctx, "LavaVein", V3(p.X, y + 0.1, p.Z), out, H.range(rng, 0.7, 1.1), L, 0.35, th.lava, { material = "Neon" })
		local q = p + out * 0.8
		H.spike(ctx, "HangRock", q.X, y - 2, q.Z, H.range(rng, 2, 3.4) * scale, H.range(rng, 5, 10) * scale, H.range(rng, 0, TAU), H.tone(th.rock, -0.06))
	else
		for k = 1, 2 do
			local q = p + out * 0.4 + V3(out.Z, 0, -out.X) * (k - 1.5) * 2.2
			H.spike(ctx, "Icicle", q.X, y - 1, q.Z, H.range(rng, 1.2, 2.4) * scale, H.range(rng, 4, 12) * scale, H.range(rng, 0, TAU), th.ice, { material = "Ice", transparency = 0.1 })
		end
	end
end

--- Unter dem Fels hängend, q = Punkt auf der Fels-Unterseite. Steckt 1 Stud im Fels, a = Richtung des Tropfens daneben.
local function hangUnder(ctx: any, id: string, th: any, q: Vector3, a: number, rng: any, scale: number)
	local y = q.Y
	if id == "Tempel" then
		local L = H.range(rng, 8, 22) * scale
		local cf = CF(q.X, y + 1, q.Z) * ANG(rad(H.range(rng, -8, 8)), H.range(rng, 0, TAU), rad(H.range(rng, -8, 8)))
		H.part(ctx, "HangRoot", cf * CF(0, -L / 2, 0), V3(0.9, L, 0.9), H.tone(th.trunk, H.range(rng, -0.08, 0.08)))
		if H.range(rng, 0, 1) > 0.5 then
			H.part(ctx, "HangLeaves", cf * CF(0, -L, 0), V3(2.2, 2.2, 2.2), th.foliage, BALL)
		end
	elseif id == "Kristall" then
		H.spike(ctx, "HangCrystal", q.X, y + 1, q.Z, H.range(rng, 2.6, 4.4) * scale, H.range(rng, 8, 18) * scale, H.range(rng, 0, TAU), if H.range(rng, 0, 1) > 0.5 then th.crystal else th.crystal2, { material = "Neon", transparency = 0.12 })
	elseif id == "Feuer" then
		local L = H.range(rng, 8, 16) * scale
		local w = H.range(rng, 3, 5) * scale
		H.spike(ctx, "HangRock", q.X, y + 1, q.Z, w, L, H.range(rng, 0, TAU), H.tone(th.rock, -0.06))
		local o = w / 2 + 0.5 -- Lava-Tropfen neben dem Zapfen, auch im Fels verankert
		H.spike(ctx, "LavaDrip", q.X + math.cos(a) * o, y + 1, q.Z + math.sin(a) * o, 1.2, H.range(rng, 5, 9), H.range(rng, 0, TAU), th.lava, { material = "Neon" })
	else
		H.spike(ctx, "Icicle", q.X, y + 1, q.Z, H.range(rng, 2.6, 4.4) * scale, H.range(rng, 9, 20) * scale, H.range(rng, 0, TAU), th.ice, { material = "Ice", transparency = 0.1 })
	end
end

--- Mengen unter den Inseln: Anzahl, Mindestabstand, Grösse.
local UNDER = {
	Lobby = { count = 40, gap = 15, scale = 1.1 },
	Arena = { count = 60, gap = 17, scale = 1 },
	Satellit = { count = 5, gap = 9, scale = 0.9 },
}

--- Hängt die Deko unter Lobby, Arena und Satelliten an die Fels-Unterseite (Ordner Details/Unterhang, wird ersetzt).
--- Rückgabe: Anzahl Teile. Fehlt Details oder Unterseite, passiert nichts.
function SkyDetails.hang(setFolder: Instance, setId: string, kit: any): number
	H = kit
	local M = kit.M
	local th = M.Sky.themes[setId]
	local details = setFolder:FindFirstChild("Details")
	local under = setFolder:FindFirstChild("Unterseite")
	local origin = setFolder:GetAttribute("Origin")
	if th == nil or details == nil or under == nil or typeof(origin) ~= "Vector3" then
		return 0
	end
	local old = details:FindFirstChild("Unterhang")
	if old then
		old:Destroy()
	end
	local out = Instance.new("Folder")
	out.Name = "Unterhang"
	local counter = { n = 0 }
	local ctx = M.Blocks.new(out, CF(origin), counter)
	local rng = M.Util.rng(7700 + #setId * 41)

	-- Hindernisse: alles andere unter den Inseln (Düsen, Fälle, Brocken)
	local occ = newOcc()
	local inv = CF(origin):Inverse()
	for _, region in { "Lobby", "Arena", "Satellites", "Details" } do
		local f = setFolder:FindFirstChild(region)
		for _, d in if f then f:GetDescendants() else {} do
			if d:IsA("BasePart") then
				local b = boxOf(d, inv)
				addBox(occ, b)
			end
		end
	end

	for _, island in under:GetChildren() do
		local spec = UNDER[(string.gsub(island.Name, "%d+$", ""))]
		local rocks: { BasePart } = {}
		local x0, x1, z0, z1, yLow = math.huge, -math.huge, math.huge, -math.huge, math.huge
		for _, d in island:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(rocks, d)
				local b = boxOf(d, inv)
				x0, x1, z0, z1, yLow = math.min(x0, b.x0), math.max(x1, b.x1), math.min(z0, b.z0), math.max(z1, b.z1), math.min(yLow, b.y0)
			end
		end
		if spec and #rocks > 0 then
			for _, p in rocks do
				p.CanQuery = true
			end
			local ray = RaycastParams.new()
			ray.FilterType = Enum.RaycastFilterType.Include
			ray.FilterDescendantsInstances = rocks
			local function rockAt(x: number, z: number): number?
				local hit = Workspace:Raycast(origin + V3(x, yLow - 5, z), V3(0, 600, 0), ray)
				return if hit then hit.Position.Y - origin.Y else nil
			end
			local spots: { Vector3 } = {}
			for _ = 1, spec.count * 40 do
				if #spots >= spec.count then
					break
				end
				local x, z, a = H.range(rng, x0, x1), H.range(rng, z0, z1), H.range(rng, 0, TAU)
				local y = rockAt(x, z)
				local ok = y ~= nil
				for _, s in spots do
					if ok and (s.X - x) ^ 2 + (s.Z - z) ^ 2 < spec.gap * spec.gap then
						ok = false
					end
				end
				-- eben rundherum, sonst ragt die Oberseite neben einer Stufe heraus
				for k = 0, 7 do
					if ok then
						local b = a + k / 8 * TAU
						local e = rockAt(x + math.cos(b) * 3.4, z + math.sin(b) * 3.4)
						ok = e ~= nil and math.abs(e - (y :: number)) < 0.5
					end
				end
				if ok and free(occ, x, z, 4, (y :: number) - 26, (y :: number) - 0.5) then
					local q = V3(x, y :: number, z)
					table.insert(spots, q)
					hangUnder(ctx, setId, th, q, a, rng, spec.scale)
				end
			end
			for _, p in rocks do
				p.CanQuery = false
			end
		end
	end
	out:SetAttribute("PartCount", counter.n)
	out.Parent = details
	local parts = 0
	for _, d in details:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	details:SetAttribute("PartCount", parts)
	return counter.n
end

--- Fall über eine Kante (Wasser, Licht, Lava, Eis) mit Gischt-Kante.
local function fall(ctx: any, id: string, th: any, p: Vector3, out: Vector3, y: number, width: number)
	if id == "Tempel" then
		H.sheet(ctx, "Waterfall", V3(p.X, y, p.Z), out, width, 140, 1.4, th.water, { transparency = 0.25 })
		H.sheet(ctx, "WaterfallFoam", V3(p.X, y + 0.4, p.Z), out, width + 1, 2.2, 1.8, WHITE)
		H.sheet(ctx, "WaterfallMist", V3(p.X, y - 60, p.Z) + out * 0.6, out, width + 3, 30, 0.6, WHITE, { transparency = 0.6 })
	elseif id == "Kristall" then
		H.sheet(ctx, "LightFall", V3(p.X, y, p.Z), out, width, 120, 1, th.crystal, { material = "Neon", transparency = 0.45 })
		H.sheet(ctx, "LightFallCore", V3(p.X, y, p.Z) + out * 0.3, out, width * 0.4, 100, 0.6, th.flameCore, { material = "Neon", transparency = 0.3 })
		H.sheet(ctx, "LightFallLip", V3(p.X, y + 0.4, p.Z), out, width + 1, 1.6, 1.4, th.crystal2, { material = "Neon" })
	elseif id == "Feuer" then
		local f = H.sheet(ctx, "Lavafall", V3(p.X, y, p.Z), out, width, 120, 1.4, th.lava, { material = "Neon" })
		H.sheet(ctx, "LavafallCrust", V3(p.X, y + 0.4, p.Z), out, width + 1.2, 2.2, 1.8, H.tone(th.rock, 0.1))
		if f then
			H.light(f, th.lava, 30, 1.2)
		end
	else
		H.sheet(ctx, "FrozenFall", V3(p.X, y, p.Z), out, width, 70, 2.2, th.ice, { material = "Ice", transparency = 0.15 })
		H.sheet(ctx, "FrozenFallSnow", V3(p.X, y + 0.5, p.Z), out, width + 1, 1.6, 2.6, WHITE)
	end
end

---------------------------------------------------------------------------
-- Geometrie
---------------------------------------------------------------------------

local function insideConvex(poly: { Vector3 }, ns: { Vector3 }, x: number, z: number, margin: number): boolean
	for i, p in poly do
		if (x - p.X) * ns[i].X + (z - p.Z) * ns[i].Z < margin then
			return false
		end
	end
	return true
end

--- Punkt auf dem Rand des Vielecks, der (x, z) am nächsten liegt.
local function nearestOnPoly(poly: { Vector3 }, x: number, z: number): Vector3
	local best, bd = poly[1], math.huge
	local pt = V3(x, 0, z)
	for i, a in poly do
		local b = poly[i % #poly + 1]
		local ab = V3(b.X - a.X, 0, b.Z - a.Z)
		local t = math.clamp((pt - V3(a.X, 0, a.Z)):Dot(ab) / ab:Dot(ab), 0, 1)
		local q = V3(a.X, 0, a.Z) + ab * t
		local d = (q - pt).Magnitude
		if d < bd then
			best, bd = q, d
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Bau
---------------------------------------------------------------------------

function SkyDetails.build(setFolder: Instance, setId: string, kit: any): number
	H = kit
	local M = kit.M
	local Sky, Map = M.Sky, M.Map
	local cfg = Sky.details or {}
	local set = kit.findSet(setId)
	local th = Sky.themes[setId]
	if set == nil or th == nil then
		warn(`[SkyDetails] Unbekanntes Set {setId}`)
		return 0
	end
	local origin = setFolder:GetAttribute("Origin")
	if typeof(origin) ~= "Vector3" then
		origin = kit.ageOrigin(set.age) + V3(0, set.height, 0)
	end
	local root = setFolder.Parent :: Instance
	local old = setFolder:FindFirstChild("Details")
	if old then
		old:Destroy()
	end

	local occ = newOcc()
	collect(occ, root, setFolder, origin)

	local details = Instance.new("Folder")
	details.Name = "Details"
	local counter = { n = 0 }
	local base = M.Blocks.new(details, CF(origin), counter)
	local rng = M.Util.rng((cfg.seed or 9100) + #setId * 53)
	local id = setId
	local L = Map.getLayout()
	details.Parent = setFolder -- leer einhängen, die Teil-Ordner kommen einzeln dazu

	local function step(name: string, fn: (any) -> ())
		local f = Instance.new("Folder")
		f.Name = name
		local ctx = M.Blocks.sub(base, f, nil)
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn(`[SkyDetails] {id}/{name} fehlgeschlagen: {err}`)
		end
		f.Parent = details
		task.wait()
	end

	local props = groundProps(id, th)
	local totalW = 0
	for _, pr in props do
		totalW += pr.w
	end
	local function chooseProp(): any
		local r = H.range(rng, 0, totalW)
		for _, pr in props do
			r -= pr.w
			if r <= 0 then
				return pr
			end
		end
		return props[#props]
	end
	--- Eine Boden-Deko an (x, z) auf Höhe y, falls frei. Rückgabe: gesetzt?
	local function placeProp(ctx: any, x: number, y: number, z: number, pr: any?): boolean
		local p = pr or chooseProp()
		if not free(occ, x, z, p.r + 0.6, y + 0.6, y + p.h) then
			return false
		end
		p.fn(ctx, x, y, z, rng)
		claim(occ, x, z, p.r, y, y + p.h)
		return true
	end

	-- Lobby-Insel ------------------------------------------------------------
	local hull = H.toPoly(Sky.lobbyHull)
	local hullN = H.inwardNormals(hull)
	local T = L.tribune
	local tcx, tcz = T.center.x, T.center.z
	local bw = Map.lobby.tribune.backWall
	local wallTop = T.top + bw[2]
	local r0 = T.back + bw[1]
	local function tribuneAt(r: number, a: number, y: number): Vector3
		return V3(tcx + r * math.sin(a), y, tcz - r * math.cos(a))
	end
	local function polar(x: number, z: number): (number, number)
		local dx, dz = x - tcx, z - tcz
		return math.sqrt(dx * dx + dz * dz), math.atan2(dx, -dz)
	end
	local pl = L.lobby.plaza
	local nook = L.lobby.nook
	local function lobbyFree(x: number, z: number): boolean
		if not insideConvex(hull, hullN, x, z, 3.5) then
			return false
		end
		if z > 48 then
			return false
		end
		if x > pl.xMin - 4 and x < pl.xMax + 4 and z > pl.zMin - 4 and z < pl.zMax + 4 then
			return false
		end
		if nook and x > nook.xMin - 4 and x < nook.xMax + 4 and z > nook.zMin - 4 and z < nook.zMax + 4 then
			return false
		end
		local r, a = polar(x, z)
		if r < r0 + 7 and math.abs(a) < T.halfAngle + 0.12 then
			return false
		end
		return true
	end

	-- Voxel-Bäume (details.trees, je Set alle 3 Formen) zuerst setzen. Orte: Wiesen neben Platz und Tribüne
	-- (Krone frei ab 10 Studs, Büsche dürfen darunter) oder hinter der Tribünen-Rückwand (Stamm hinter der Wand,
	-- Krone ragt über die Mauerkrone, nur wenn der Baum höher als die Mauer ist).
	local treesPlaced = 0
	step("Baeume", function(ctx)
		local list = (cfg.trees and cfg.trees[id]) or {}
		local sc0, sc1 = 0.95, 1.15
		if cfg.treeScale then
			sc0, sc1 = cfg.treeScale[1], cfg.treeScale[2]
		end
		local maxBig = cfg.treeBigScale or 2
		--- Versucht einen Platz; true, wenn gesetzt.
		local function try(tname: string, x: number, z: number, sc: number, behind: boolean): boolean
			local rad, height = treeSize(tname)
			local crown = rad * sc * 0.45 -- Kronen dürfen sich etwas überlappen
			local top = height * sc
			local cy = if behind then wallTop + 3 else 10 -- Mauerkrone (Cap) liegt knapp über wallTop
			if not (free(occ, x, z, 3, 0.1, top) and free(occ, x, z, crown, cy, top)) then
				return false
			end
			if not modelTree(ctx, tname, x, -0.5, z, sc, H.range(rng, 0, TAU)) then
				return false
			end
			claim(occ, x, z, 3, -0.5, top)
			claim(occ, x, z, crown, cy, top)
			treesPlaced += 1
			return true
		end
		for _, tname in list do
			local done = false
			-- 1) Wiese neben Platz und Tribüne, normale Grösse
			for _ = 1, 150 do
				local x, z = H.range(rng, -150, 150), H.range(rng, -200, 45)
				if lobbyFree(x, z) and insideConvex(hull, hullN, x, z, 6) and try(tname, x, z, H.range(rng, sc0, sc1), false) then
					done = true
					break
				end
			end
			-- 2) hinter der Rückwand, so gross, dass die Krone über die Mauerkrone ragt
			if not done then
				local _, height = treeSize(tname)
				local sc = math.min(maxBig, (wallTop + H.range(rng, 10, 18)) / height)
				if height * sc > wallTop + 6 then
					for _ = 1, 200 do
						local x, z = H.range(rng, -150, 150), H.range(rng, -205, -120)
						if polar(x, z) > r0 + 7 and insideConvex(hull, hullN, x, z, 3) and try(tname, x, z, sc, true) then
							done = true
							break
						end
					end
				end
			end
			-- 3) sonst kleiner auf die Wiese (damit jede Form vorkommt)
			if not done then
				for _ = 1, 200 do
					local x, z = H.range(rng, -150, 150), H.range(rng, -200, 45)
					if lobbyFree(x, z) and insideConvex(hull, hullN, x, z, 5) and try(tname, x, z, H.range(rng, 0.65, 0.8), false) then
						break
					end
				end
			end
		end
	end)

	step("Lobby", function(ctx)
		-- Fahnen rund um den Platz (an den Kanten, wo frei)
		local poles = 0
		for _, sx in { -1, 1 } do
			for z = pl.zMin + 10, pl.zMax - 6, 22 do
				local x = sx * (pl.xMax + 5)
				if lobbyFree(x, z) and free(occ, x, z, 1.6, 0, 18) then
					flagPole(ctx, x, -0.5, z, 16, th.metal, if poles % 2 == 0 then th.banner else th.accent, th.gold, if sx < 0 then math.pi else 0)
					claim(occ, x, z, 1.4, -0.5, 18)
					poles += 1
				end
			end
		end
		-- Boden-Deko
		local want = cfg.lobbyScatter or 120
		local placed = 0
		for _ = 1, want * 12 do
			if placed >= want then
				break
			end
			local x, z = H.range(rng, -150, 150), H.range(rng, -205, 50)
			if lobbyFree(x, z) and placeProp(ctx, x, -0.5, z) then
				placed += 1
			end
		end
		-- Laternen an den Wegen zwischen Platz und Inselrand
		local lights = 0
		for _ = 1, 200 do
			if lights >= (cfg.lobbyLanterns or 8) then
				break
			end
			local x, z = H.range(rng, -140, 140), H.range(rng, -150, 45)
			if lobbyFree(x, z) and free(occ, x, z, 1.6, 0, 12) then
				lantern(ctx, x, -0.5, z, 8, th.metal, th.lamp, lights % 2 == 0)
				claim(occ, x, z, 1.4, -0.5, 12)
				lights += 1
			end
		end
	end)

	step("Tribuene", function(ctx)
		local Hh = T.halfAngle
		-- Banner an der Innenseite der Rückwand (nicht in der Mitte, dort sitzt das Themen-Zeichen)
		local nb = cfg.tribuneBanners or 8
		for k = 1, nb do
			local t = (k - 0.5) / nb
			local a = -Hh * 0.92 + t * Hh * 1.84
			if math.abs(a) < 0.09 then
				continue
			end
			local bh = math.min(18, wallTop - T.top - 2)
			local c = tribuneAt(r0 - 0.35, a, wallTop - 1.5 - bh / 2)
			local rot = CF(c) * ANG(0, -a, 0)
			H.part(ctx, "BannerRod", rot * CF(0, bh / 2 + 0.5, 0), V3(7.4, 0.6, 0.6), th.gold)
			H.part(ctx, "Banner", rot, V3(6, bh, 0.3), if k % 2 == 0 then th.banner else H.tone(th.banner, -0.12))
			H.part(ctx, "BannerTrim", rot * CF(0, -bh / 2 + 0.6, 0.05), V3(6.2, 1.2, 0.35), th.trim)
			H.part(ctx, "BannerEmblem", rot * CF(0, bh * 0.12, 0.25) * ANG(0, math.pi / 2, 0), V3(0.3, 3.6, 3.6), th.gold, { shape = "Cylinder" })
		end
		-- Wimpel-/Lichterkette an der Oberkante
		local arc = 2 * Hh * r0
		local gap = cfg.buntingGap or 6
		local n = math.floor(arc / gap)
		for k = 0, n do
			local a = -Hh + k / n * 2 * Hh
			local p = tribuneAt(r0 - 0.9, a, wallTop - 0.6)
			if id == "Tempel" then
				local c = FLOWERS[k % #FLOWERS + 1]
				H.part(ctx, "Pennant", CF(p) * ANG(0, -a, 0) * ANG(0, 0, math.pi) * CF(0, 1.1, 0), V3(0.2, 2.2, 1.8), c, { shape = "Wedge" })
			else
				local glow = if k % 2 == 0 then th.lamp else th.crystal2
				H.part(ctx, "StringLight", CF(p + V3(0, -0.8 - 0.6 * math.sin((k % 4) / 4 * math.pi), 0)), V3(1, 1, 1), glow, { shape = "Ball", material = "Neon" })
			end
		end
		-- Feuer / Laternen auf der Mauerkrone
		for _, f in { -0.8, -0.35, 0.35, 0.8 } do
			local p = tribuneAt(r0 + 3, f * Hh, wallTop + 1.6)
			if id == "Tempel" or id == "Feuer" then
				H.brazier(ctx, p.X, p.Y, p.Z, 1.4, th)
			else
				lantern(ctx, p.X, p.Y, p.Z, 3, th.metal, th.lamp, true)
			end
		end
		-- Grosse Deko hinter der Rückwand (Silhouette); die Voxel-Bäume (Schritt "Baeume") zählen mit
		local want = math.max(0, (cfg.tallProps or 9) - treesPlaced)
		local placed = 0
		for _ = 1, 400 do
			if placed >= want then
				break
			end
			local x, z = H.range(rng, -150, 150), H.range(rng, -205, -60)
			local r = polar(x, z)
			if r > r0 + 11 and insideConvex(hull, hullN, x, z, 6) and free(occ, x, z, 6, 0.1, 30) then
				tallProp(ctx, id, th, x, -0.5, z, rng)
				claim(occ, x, z, 7, -0.5, 30)
				placed += 1
			end
		end
		-- dazwischen kleine Boden-Deko hinter der Wand
		local small = 0
		for _ = 1, 300 do
			if small >= (cfg.behindScatter or 24) then
				break
			end
			local x, z = H.range(rng, -150, 150), H.range(rng, -205, -60)
			local r = polar(x, z)
			if r > r0 + 8 and insideConvex(hull, hullN, x, z, 3) and placeProp(ctx, x, -0.5, z) then
				small += 1
			end
		end
	end)

	step("Inselrand", function(ctx)
		-- über den oberen Rand hängend
		local pts = H.rimPoints(hull, cfg.rimHang or 2, rng, function(p: Vector3)
			return p.Z > 52
		end)
		for _, rp in pts do
			hangTop(ctx, id, th, rp.pos, rp.out, -0.5, rng, 1.3)
		end
		-- Fels-Brocken, die vom Rand abbrechen (nicht zur Arena)
		local c = H.centroid(hull)
		for k = 1, cfg.rimChunks or 10 do
			local a = k / (cfg.rimChunks or 10) * TAU + H.range(rng, -0.2, 0.2)
			local dir = V3(math.sin(a), 0, -math.cos(a))
			local far = c + dir * 400
			local edge = nearestOnPoly(hull, far.X, far.Z)
			if edge.Z > 30 then
				continue
			end
			local p = edge + dir * H.range(rng, 14, 32)
			floatRock(ctx, p.X, H.range(rng, -60, -18), p.Z, H.range(rng, 4, 9), th, rng, H.range(rng, 0, 1) > 0.5)
		end
	end)

	-- Arena-Insel -----------------------------------------------------------
	local K = kit.arenaKit(set, th)
	local list = kit.ringEdges(K)
	local shift = Sky.arenaShift
	local g = K.ground
	local function edgePos(e: any, s: number, o: number): (number, number)
		return e.a.x + e.dx * s + e.dz * o, e.a.z + e.dz * s - e.dx * o + shift
	end

	step("Arena", function(ctx)
		local wide = {}
		local lenSum = 0
		for _, r in list do
			if r.w > 20 then
				table.insert(wide, r)
				lenSum += r.e.length
			end
		end
		-- Fahnen am Deck-Aussenrand
		local gapF = cfg.arenaFlagGap or 32
		for _, r in wide do
			local e = r.e
			local n = math.max(1, math.floor(e.length / gapF))
			for k = 1, n do
				local s = (k - 0.5) / n * e.length
				local x, z = edgePos(e, s, r.w - 2)
				if free(occ, x, z, 1.6, g + 0.5, g + 20) then
					flagPole(ctx, x, g, z, 18, th.metal, if k % 2 == 0 then th.banner else th.accent, th.gold, math.atan2(-e.dz, e.dx))
					claim(occ, x, z, 1.4, g, g + 20)
				end
			end
		end
		-- Boden-Deko auf dem Deck
		local want = cfg.arenaScatter or 60
		local placed = 0
		for _ = 1, want * 15 do
			if placed >= want then
				break
			end
			local t = H.range(rng, 0, lenSum)
			local r = wide[1]
			for _, w in wide do
				t -= w.e.length
				r = w
				if t <= 0 then
					break
				end
			end
			local e = r.e
			local x, z = edgePos(e, H.range(rng, 4, e.length - 4), H.range(rng, 2.5, r.w - 3))
			if placeProp(ctx, x, g, z) then
				placed += 1
			end
		end
		-- Fälle über den Deckrand (West- und Ostkante)
		for _, r in wide do
			local e = r.e
			if e.name == "West" or e.name == "East" then
				local s = if e.name == "West" then e.length * 0.3 else e.length * 0.7
				local x, z = edgePos(e, s, r.w)
				fall(ctx, id, th, V3(x, 0, z), V3(e.dz, 0, -e.dx), g + 0.15, 7)
			end
		end
	end)

	step("Arenarand", function(ctx)
		for _, r in list do
			if r.w <= 20 then
				continue
			end
			local e = r.e
			local out = V3(e.dz, 0, -e.dx)
			-- über die Deck-Kante
			local n = math.max(1, math.floor(e.length / 14))
			for k = 1, n do
				local s = (k - 0.5) / n * e.length + H.range(rng, -3, 3)
				local x, z = edgePos(e, s, r.w)
				hangTop(ctx, id, th, V3(x, 0, z), out, g, rng, 1.1)
			end
		end
		-- Brocken neben der Arena
		local wide = {}
		for _, r in list do
			if r.w > 20 then
				table.insert(wide, r)
			end
		end
		for k = 1, cfg.arenaChunks or 8 do
			local r = wide[(k - 1) % #wide + 1]
			local e = r.e
			local s = H.range(rng, 0.15, 0.85) * e.length
			if math.abs(s / e.length - 0.5) < 0.15 and table.find(Sky.jets.edges, e.name) then
				s = e.length * 0.25
			end
			local x, z = edgePos(e, s, r.w + H.range(rng, 14, 30))
			floatRock(ctx, x, g + H.range(rng, -60, -22), z, H.range(rng, 4, 8), th, rng, H.range(rng, 0, 1) > 0.5)
		end
		-- Drachen-Siegel tief unter der offenen Mitte (durch das Loch sichtbar)
		local sg = cfg.sigil
		if sg then
			local cx, cz = 0, L.arena.center.z + shift
			local y = g + sg.dy
			local seg = sg.segments
			for k = 1, seg do
				local a = k / seg * TAU
				local p = V3(cx + math.cos(a) * sg.r, y, cz + math.sin(a) * sg.r)
				H.part(ctx, "SigilRing", CF(p) * ANG(0, -a, 0), V3(2.2, 0.8, TAU * sg.r / seg + 0.6), th.portal, { material = "Neon", transparency = 0.15 })
				if k % 2 == 0 then
					local q = V3(cx + math.cos(a) * sg.r * 0.62, y, cz + math.sin(a) * sg.r * 0.62)
					H.part(ctx, "SigilInner", CF(q) * ANG(0, -a, 0), V3(1.6, 0.6, TAU * sg.r * 0.62 / seg + 0.4), th.portalGlow, { material = "Neon", transparency = 0.2 })
				end
			end
			for k = 1, 3 do
				local a = k / 3 * TAU
				local p1 = V3(cx + math.cos(a) * sg.r * 0.62, y, cz + math.sin(a) * sg.r * 0.62)
				local p2 = V3(cx + math.cos(a + TAU / 3) * sg.r * 0.62, y, cz + math.sin(a + TAU / 3) * sg.r * 0.62)
				H.beam(ctx, "SigilLine", p1, p2, 1.2, th.portal, { material = "Neon", transparency = 0.2 })
			end
			H.part(ctx, "SigilCore", CF(cx, y, cz), V3(8, 8, 8), th.portalGlow, { shape = "Ball", material = "Neon", transparency = 0.1 })
		end
	end)

	-- Satelliten und Trittsteine ---------------------------------------------
	step("Satelliten", function(ctx)
		for _, s in th.satellites do
			local placed = 0
			for _ = 1, 120 do
				if placed >= (cfg.satScatter or 6) then
					break
				end
				local a = H.range(rng, 0, TAU)
				local rr = s.r * H.range(rng, 0.2, 0.68)
				local x, z = s.x + math.cos(a) * rr, s.z + math.sin(a) * rr
				if placeProp(ctx, x, s.dy, z) then
					placed += 1
				end
			end
		end
	end)

	step("Trittsteine", function(ctx)
		local arenaZ0 = L.arena.outer.zMin + shift
		local arenaZ1 = L.arena.outer.zMax + shift
		for _, s in th.satellites do
			local c = V3(s.x, 0, s.z)
			local start: Vector3
			local y0: number
			if s.z > 70 then
				-- zur Arena-Insel: Punkt am äusseren Rand (x ±250)
				start = V3(if s.x < 0 then L.arena.outer.xMin + 8 else L.arena.outer.xMax - 8, 0, math.clamp(s.z, arenaZ0 + 40, arenaZ1 - 60))
				y0 = g
			else
				start = nearestOnPoly(hull, s.x, s.z)
				y0 = 0
			end
			local dir = (c - start).Unit
			local a = start + dir * 18
			local b = c - dir * (s.r + 12)
			local dist = (b - a).Magnitude
			local n = math.clamp(math.floor(dist / 34), 2, 5)
			for k = 1, n do
				local t = (k - 0.5) / n
				local p = a:Lerp(b, t) + V3(dir.Z, 0, -dir.X) * H.range(rng, -6, 6)
				local y = y0 + (s.dy - y0) * t - 12 * math.sin(t * math.pi) + H.range(rng, -3, 3)
				local size = H.range(rng, 7, 11)
				floatRock(ctx, p.X, y, p.Z, size, th, rng, true)
				if H.range(rng, 0, 1) > 0.45 then
					local pr = props[1]
					pr.fn(ctx, p.X + H.range(rng, -1, 1), y, p.Z + H.range(rng, -1, 1), rng)
				end
			end
		end
	end)

	local okHang, errHang = pcall(SkyDetails.hang, setFolder, setId, kit)
	if not okHang then
		warn(`[SkyDetails] {id}/Unterhang fehlgeschlagen: {errHang}`)
	end

	local parts = 0
	for _, d in details:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	details:SetAttribute("PartCount", parts)
	if cfg.budget and parts > cfg.budget then
		warn(`[SkyDetails] {id}: {parts} Detail-Teile, Richtwert {cfg.budget} (Config/MapLook/SkyWorld.luau details.budget).`)
	end
	return parts
end

return SkyDetails
