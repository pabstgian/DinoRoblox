--!strict
--[[
	Stations – Kampf-Arena-Eingang, DNA-Labor, Park-Tor, Handelsplatz, Shop und Lexikon-Ecke.

	Jede Funktion baut eine Station im Bauplan-Koordinatensystem (siehe Build.luau): Ursprung = Mitte,
	Boden = 0, vorne = -Z (zur Mitte der Lobby). Rückgabe: optional die lokale Position des
	ProximityPrompt-Ankers (Standard: vor der Station, siehe Zones.luau).
	Alles Quader, verankert; Details klein, Flächen gross.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)

local Rarities = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Rarities") :: ModuleScript) :: any

local Stations = {}

local V3 = Vector3.new
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

type Info = { name: string, action: string, sub: string }
type Builder = (ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random) -> Vector3?

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local DETAIL = { collide = false, shadow = false }

---------------------------------------------------------------------------
-- Kampf-Arena
---------------------------------------------------------------------------

local function buildBattle(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local c = config.colors
	local red = rgb(170, 30, 40)
	local fire = rgb(224, 60, 50)
	local iron = rgb(50, 50, 58)

	Build.box(ctx, "Steps", V3(0, 0, -10.5), V3(26, 0.5, 5), c.stoneDark)
	Build.box(ctx, "GateFloor", V3(0, 0, -4), V3(18, 0.25, 8), c.stone)

	for _, side in { -1, 1 } do
		Build.box(ctx, "TowerBase", V3(13 * side, 0, -4), V3(9, 3, 9), c.stoneDark)
		Build.box(ctx, "Tower", V3(13 * side, 3, -4), V3(8, 19, 8), c.stone)
		for _, cx in { -3, 3 } do
			for _, cz in { -3, 3 } do
				Build.box(ctx, "Crenel", V3(13 * side + cx, 22, -4 + cz), V3(2, 2, 2), c.stoneDark)
			end
		end
		-- Banner mit goldenem Zeichen
		Build.box(ctx, "Banner", V3(13 * side, 8, -8.2), V3(3.2, 9, 0.3), red, nil, DETAIL)
		Build.box(ctx, "Emblem", V3(13 * side, 11.2, -8.45), V3(1.4, 1.4, 0.2), c.gold, NEON, { collide = false, shadow = false, rot = Vector3.new(0, 0, 45) })
	end

	-- Sturz, Schild
	Build.box(ctx, "Lintel", V3(0, 14, -4), V3(26, 6, 8), c.stone)
	Build.sign(ctx, "Sign", V3(0, 15.5, -8.25), V3(22, 4, 0.5), rgb(30, 22, 26), {
		{ text = info.name, color = rgb(255, 214, 190), weight = 2.1 },
		{ text = info.sub, color = rgb(255, 160, 140), weight = 1.1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- gekreuzte Knochen über dem Tor
	Build.box(ctx, "BoneA", V3(0, 22.4, -4), V3(14, 1.2, 1.2), c.bone, nil, { shadow = false, rot = Vector3.new(0, 0, 25) })
	Build.box(ctx, "BoneB", V3(0, 22.4, -4), V3(14, 1.2, 1.2), c.bone, nil, { shadow = false, rot = Vector3.new(0, 0, -25) })
	for _, sx in { -6.34, 6.34 } do
		for _, y in { 19.14, 25.06 } do
			Build.box(ctx, "BoneKnob", V3(sx, y, -4), V3(1.8, 1.8, 1.8), c.bone, nil, { shadow = false })
		end
	end

	-- Gitterstäbe (begehbar) und glühendes Innere
	for i = 0, 7 do
		Build.box(ctx, "Bar", V3(-8 + i * (16 / 7), 0.25, -4), V3(0.8, 13.75, 0.8), iron, nil, DETAIL)
	end
	local glow = Build.box(ctx, "Glow", V3(0, 0.25, -1.5), V3(18, 13.75, 0.3), fire, NEON, { collide = false, shadow = false, transparency = 0.45 })
	Build.light(glow, fire, 24, 1.2)

	-- Vorhof (Sand) mit Mauern und Kampf-Ring
	Build.box(ctx, "Sand", V3(0, 0, 12), V3(44, 0.2, 24), rgb(218, 192, 132), nil, { shadow = false })
	Build.box(ctx, "BackWall", V3(0, 0, 24), V3(44, 12, 3), c.stone)
	for _, side in { -1, 1 } do
		Build.box(ctx, "SideWall", V3(22.5 * side, 0, 12), V3(3, 12, 24), c.stone)
	end
	Build.box(ctx, "RingN", V3(0, 0.2, 4), V3(16, 0.15, 0.8), fire, NEON, DETAIL)
	Build.box(ctx, "RingS", V3(0, 0.2, 20), V3(16, 0.15, 0.8), fire, NEON, DETAIL)
	Build.box(ctx, "RingW", V3(-7.6, 0.2, 12), V3(0.8, 0.15, 16), fire, NEON, DETAIL)
	Build.box(ctx, "RingE", V3(7.6, 0.2, 12), V3(0.8, 0.15, 16), fire, NEON, DETAIL)

	-- Feuerschalen vor dem Tor
	for _, side in { -1, 1 } do
		Build.box(ctx, "BrazierPost", V3(19 * side, 0, -12), V3(1.4, 3, 1.4), c.stoneDark)
		Build.box(ctx, "BrazierBowl", V3(19 * side, 3, -12), V3(3, 1, 3), iron)
		local flame = Build.box(ctx, "Flame", V3(19 * side, 4, -12), V3(1.8, 2, 1.8), c.flame, NEON, DETAIL)
		Build.light(flame, c.flame, 16, 1.1)
	end
	return nil
end

---------------------------------------------------------------------------
-- DNA-Labor
---------------------------------------------------------------------------

local function buildLab(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local white = rgb(236, 240, 246)
	local cyan = rgb(70, 210, 240)
	local pink = rgb(255, 80, 200)
	local dark = rgb(50, 60, 80)
	local glass = rgb(150, 220, 235)

	Build.box(ctx, "Floor", V3(0, 0, 0), V3(34, 0.5, 26), white)
	Build.box(ctx, "BackWall", V3(0, 0.5, 11.75), V3(34, 12, 1.5), white)
	Build.box(ctx, "BackStripe", V3(0, 5, 10.9), V3(34, 1.2, 0.2), cyan, nil, DETAIL)

	for _, side in { -1, 1 } do
		Build.box(ctx, "GlassWall", V3(16.4 * side, 0.5, 0), V3(1, 12, 24), glass, GLASS, { transparency = 0.55, shadow = false })
		for _, z in { -12, 0, 12 } do
			Build.box(ctx, "Post", V3(16.4 * side, 0.5, z), V3(1.6, 12.2, 1.6), white)
		end
	end
	Build.box(ctx, "Roof", V3(0, 12.5, 0), V3(36, 1.2, 28), white)
	Build.box(ctx, "Fascia", V3(0, 11.3, -13.2), V3(36, 3.4, 1.4), dark)
	Build.sign(ctx, "Sign", V3(0, 11.65, -14.1), V3(28, 2.8, 0.4), rgb(20, 28, 40), {
		{ text = info.name, color = cyan, weight = 1.8 },
		{ text = info.sub, color = white, weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- DNA-Röhre mit Doppelhelix
	Build.box(ctx, "TubeBase", V3(0, 0.5, 2), V3(8, 0.8, 8), dark)
	local tube = Build.box(ctx, "Tube", V3(0, 1.3, 2), V3(5, 11, 5), glass, GLASS, { transparency = 0.65, shadow = false })
	Build.light(tube, cyan, 24, 1.4)
	for i = 0, 9 do
		local theta = math.rad(i * 40)
		local y = 1.8 + i * 0.95
		local cx, cz = math.cos(theta) * 1.6, math.sin(theta) * 1.6
		Build.box(ctx, "HelixA", V3(cx, y, 2 + cz), V3(0.8, 0.8, 0.8), cyan, NEON, DETAIL)
		Build.box(ctx, "HelixB", V3(-cx, y, 2 - cz), V3(0.8, 0.8, 0.8), pink, NEON, DETAIL)
		if i % 2 == 0 then
			Build.box(ctx, "HelixRung", V3(0, y + 0.3, 2), V3(3.2, 0.2, 0.2), white, NEON, { collide = false, shadow = false, rot = Vector3.new(0, -i * 40, 0) })
		end
	end

	-- Labortische mit Kolben, Bildschirme an der Rückwand
	local flasks = { rgb(120, 255, 140), rgb(255, 120, 200), rgb(255, 230, 100) }
	for _, side in { -1, 1 } do
		Build.box(ctx, "Table", V3(10 * side, 0.5, 8), V3(8, 2.6, 3), rgb(200, 210, 222))
		for k = 0, 2 do
			Build.box(ctx, "Flask", V3(10 * side - 2.5 + k * 2.5, 3.1, 8), V3(0.9, 1.2, 0.9), flasks[k + 1], NEON, DETAIL)
		end
		Build.box(ctx, "Monitor", V3(10 * side, 4.8, 10.7), V3(3, 2.2, 0.3), rgb(24, 28, 36), nil, DETAIL)
		Build.box(ctx, "Screen", V3(10 * side, 5.05, 10.45), V3(2.6, 1.7, 0.1), rgb(80, 255, 150), NEON, { collide = false, shadow = false, transparency = 0.2 })
	end
	-- Prompt direkt vor der Röhre
	return V3(0, 2.5, -4)
end

---------------------------------------------------------------------------
-- Park-Tor
---------------------------------------------------------------------------

local function buildPark(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local c = config.colors
	local hedge = rgb(58, 118, 62)
	local green = def.color

	for _, side in { -1, 1 } do
		Build.box(ctx, "PillarBase", V3(9 * side, 0, 0), V3(4.6, 1.4, 4.6), c.stone)
		Build.box(ctx, "Pillar", V3(9 * side, 1.4, 0), V3(3.6, 9.6, 3.6), c.woodDark)
		local lantern = Build.box(ctx, "Lantern", V3(11 * side, 16, 0), V3(1.2, 1.2, 1.2), rgb(255, 232, 150), NEON, DETAIL)
		Build.light(lantern, rgb(255, 214, 120), 16, 1.1)
		-- Zaun mit Hecke
		for _, x in { 13, 16, 19, 22 } do
			Build.box(ctx, "FencePost", V3(x * side, 0, 0), V3(0.8, 3.4, 0.8), c.wood, nil, { shadow = false })
		end
		Build.box(ctx, "RailLow", V3(17.5 * side, 1, 0), V3(9.8, 0.5, 0.4), c.wood, nil, { shadow = false })
		Build.box(ctx, "RailHigh", V3(17.5 * side, 2.3, 0), V3(9.8, 0.5, 0.4), c.wood, nil, { shadow = false })
		Build.box(ctx, "Hedge", V3(17.5 * side, 0, 3), V3(9.8, 3.4, 2.6), hedge, nil, { shadow = false })
		-- Hecken-Gasse hinter dem Tor
		Build.box(ctx, "HedgeSide", V3(12 * side, 0, 8.5), V3(2.4, 5, 15), hedge, nil, { shadow = false })
	end
	Build.box(ctx, "Beam", V3(0, 11, 0), V3(24, 5, 3.4), c.wood)
	Build.sign(ctx, "Sign", V3(0, 11.7, -1.9), V3(18, 3.6, 0.4), rgb(52, 36, 24), {
		{ text = info.name, color = rgb(190, 255, 190), weight = 2 },
		{ text = info.sub, color = rgb(255, 240, 205), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- leuchtende Teleport-Fläche unter dem Tor, Hecke dahinter, Weg
	local pad = Build.box(ctx, "Pad", V3(0, 0, 0), V3(14, 0.3, 8), green, NEON, { collide = false, shadow = false, transparency = 0.35 })
	Build.light(pad, green, 18, 1)
	Build.box(ctx, "Walk", V3(0, 0, 7.5), V3(8, 0.2, 13), c.path, nil, { shadow = false })
	Build.box(ctx, "HedgeBack", V3(0, 0, 14.5), V3(24, 5, 2.4), hedge, nil, { shadow = false })
	return nil
end

---------------------------------------------------------------------------
-- Handelsplatz
---------------------------------------------------------------------------

local function buildTrade(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local c = config.colors
	local blue = rgb(60, 120, 220)
	local orange = rgb(240, 150, 50)

	Build.box(ctx, "DaisLow", V3(0, 0, 0), V3(30, 0.35, 28), c.stoneDark)
	Build.box(ctx, "Dais", V3(0, 0, 0), V3(26, 0.7, 24), c.stoneLight)

	-- Tisch mit vier Hockern
	Build.box(ctx, "Table", V3(0, 0.7, 4), V3(8, 2.4, 3.2), c.wood)
	Build.box(ctx, "TableTop", V3(0, 3.1, 4), V3(9, 0.4, 4), c.woodDark)
	for _, sx in { -2.6, 2.6 } do
		for _, sz in { 0.2, 7.8 } do
			Build.box(ctx, "Stool", V3(sx, 0.7, sz), V3(1.6, 1.5, 1.6), c.wood, nil, { shadow = false })
		end
	end

	-- Fahnen der beiden Seiten
	Build.box(ctx, "PoleBlue", V3(-11, 0.7, 3), V3(0.6, 11, 0.6), c.woodDark, nil, { shadow = false })
	Build.box(ctx, "PoleOrange", V3(11, 0.7, 3), V3(0.6, 11, 0.6), c.woodDark, nil, { shadow = false })
	Build.box(ctx, "FlagBlue", V3(-8.5, 8.5, 3), V3(4.6, 2.6, 0.3), blue, nil, DETAIL)
	Build.box(ctx, "FlagOrange", V3(8.5, 8.5, 3), V3(4.6, 2.6, 0.3), orange, nil, DETAIL)

	-- Tausch-Pfeile (leuchtend) über dem Tisch
	local cyanArrow = rgb(80, 200, 255)
	local orangeArrow = rgb(255, 150, 60)
	local arrowOpts = { collide = false, shadow = false, transparency = 0.1 }
	Build.box(ctx, "ArrowBarR", V3(0, 7.4, 4), V3(6, 0.9, 0.9), cyanArrow, NEON, arrowOpts)
	Build.box(ctx, "ArrowHeadR", V3(3.6, 7.05, 4), V3(1.6, 1.6, 0.9), cyanArrow, NEON, { collide = false, shadow = false, transparency = 0.1, rot = Vector3.new(0, 0, 45) })
	Build.box(ctx, "ArrowBarL", V3(0, 5.8, 4), V3(6, 0.9, 0.9), orangeArrow, NEON, arrowOpts)
	Build.box(ctx, "ArrowHeadL", V3(-3.6, 5.45, 4), V3(1.6, 1.6, 0.9), orangeArrow, NEON, { collide = false, shadow = false, transparency = 0.1, rot = Vector3.new(0, 0, 45) })

	-- Schild auf zwei Pfosten
	for _, side in { -1, 1 } do
		Build.box(ctx, "SignPost", V3(6 * side, 0.7, 11.6), V3(0.8, 9.5, 0.8), c.woodDark, nil, { shadow = false })
	end
	Build.sign(ctx, "Sign", V3(0, 5.2, 11), V3(16, 4.4, 0.5), rgb(40, 34, 30), {
		{ text = info.name, color = rgb(255, 214, 140), weight = 2 },
		{ text = info.sub, color = rgb(235, 235, 240), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- Laternen und Kisten
	for _, side in { -1, 1 } do
		Build.box(ctx, "LampPost", V3(12.4 * side, 0.7, -10), V3(0.7, 6, 0.7), rgb(50, 50, 58), nil, { shadow = false })
		local lamp = Build.box(ctx, "Lamp", V3(12.4 * side, 6.7, -10), V3(1.5, 1.5, 1.5), rgb(255, 214, 130), NEON, DETAIL)
		Build.light(lamp, rgb(255, 200, 120), 18, 1)
	end
	Build.box(ctx, "CrateA", V3(-10, 0.7, 10), V3(2.2, 2, 2.2), c.wood, nil, { shadow = false })
	Build.box(ctx, "CrateB", V3(-10, 2.7, 10), V3(1.7, 1.6, 1.7), c.woodDark, nil, { shadow = false })
	Build.box(ctx, "CrateC", V3(10, 0.7, 10), V3(2.2, 2, 2.2), c.wood, nil, { shadow = false })
	-- Prompt direkt am Tisch
	return V3(0, 2.5, -2)
end

---------------------------------------------------------------------------
-- Shop
---------------------------------------------------------------------------

local function buildShop(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local c = config.colors
	local red = rgb(214, 64, 64)
	local cream = rgb(250, 244, 230)
	local gold = c.gold

	Build.box(ctx, "Floor", V3(0, 0, 0), V3(28, 0.5, 18), c.wood)
	Build.box(ctx, "BackWall", V3(0, 0.5, 7.25), V3(26, 10.5, 1.5), rgb(236, 214, 170))
	for _, side in { -1, 1 } do
		Build.box(ctx, "Post", V3(12 * side, 0.5, -6.5), V3(1.4, 8.4, 1.4), c.woodDark)
	end

	-- gestreifte Markise (leicht nach vorne geneigt)
	for i = 0, 7 do
		Build.box(
			ctx,
			"Awning" .. (i + 1),
			V3(-11.375 + i * 3.25, 10, 0.5),
			V3(3.25, 0.5, 14.5),
			if i % 2 == 0 then red else cream,
			nil,
			{ shadow = false, rot = Vector3.new(-10, 0, 0) }
		)
	end

	-- Theke
	Build.box(ctx, "Counter", V3(0, 0.5, -2), V3(22, 3.2, 3), c.wood)
	Build.box(ctx, "CounterTop", V3(0, 3.7, -2), V3(23, 0.4, 3.8), rgb(180, 140, 96))
	-- Regale mit Packs in den Seltenheits-Farben
	Build.box(ctx, "ShelfLow", V3(0, 3, 5.4), V3(22, 0.4, 2), c.wood)
	Build.box(ctx, "ShelfHigh", V3(0, 6.2, 5.4), V3(22, 0.4, 2), c.wood)
	local list = Rarities.list
	for i = 1, 7 do
		local rarity = list[i]
		local color = if rarity then rarity.color else rgb(200, 200, 200)
		Build.box(ctx, "Pack" .. i, V3(-9 + (i - 1) * 3, 6.6, 5.4), V3(1.6, 2.2, 0.5), color, NEON, { collide = false, shadow = false, transparency = 0.15 })
	end
	for _, x in { -6, 0, 6 } do
		Build.box(ctx, "Crate", V3(x, 3.4, 5.4), V3(2, 1.6, 2), c.woodDark, nil, { shadow = false })
	end
	-- Münzstapel und Kisten auf der Theke
	for k = 0, 2 do
		Build.box(ctx, "Coin", V3(-6 + (k % 2) * 0.2, 2.9 + k * 0.6, -2), V3(0.6, 3, 3), gold, nil, {
			shadow = false,
			shape = Enum.PartType.Cylinder,
			reflectance = 0.15,
			rot = Vector3.new(0, 0, 90),
		})
	end
	Build.box(ctx, "CounterCrateA", V3(6, 4.1, -2), V3(2, 1.6, 2), c.woodDark, nil, { shadow = false })
	Build.box(ctx, "CounterCrateB", V3(8.6, 4.1, -2), V3(1.6, 1.2, 1.6), c.wood, nil, { shadow = false })

	-- Schild über der Markise
	for _, side in { -1, 1 } do
		Build.box(ctx, "SignPost", V3(7 * side, 10.6, 5.6), V3(0.8, 3, 0.8), c.woodDark, nil, { shadow = false })
	end
	Build.sign(ctx, "Sign", V3(0, 11.8, 5), V3(16, 3.4, 0.5), rgb(60, 28, 28), {
		{ text = info.name, color = gold, weight = 2 },
		{ text = info.sub, color = cream, weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })
	return nil
end

---------------------------------------------------------------------------
-- Lexikon-Ecke
---------------------------------------------------------------------------

local bookColors = {
	rgb(200, 60, 60),
	rgb(60, 120, 200),
	rgb(230, 190, 60),
	rgb(70, 170, 100),
	rgb(150, 80, 180),
	rgb(230, 120, 50),
}

local function buildLexicon(ctx: Build.Ctx, def: any, info: Info, config: any, rng: Random): Vector3?
	local c = config.colors
	local panel = rgb(96, 66, 46)

	Build.box(ctx, "Floor", V3(0, 0, 0), V3(24, 0.5, 18), c.woodDark)
	Build.box(ctx, "Rug", V3(0, 0.5, -1), V3(10, 0.08, 8), rgb(140, 40, 50), nil, { collide = false, shadow = false })
	Build.box(ctx, "BackWall", V3(0, 0.5, 8.25), V3(24, 10, 1.5), panel)

	-- zwei Bücherregale mit bunten Büchern
	local colorIndex = 0
	for _, sx in { -7, 7 } do
		Build.box(ctx, "Shelf", V3(sx, 0.5, 7), V3(8.6, 9.5, 1.2), c.wood)
		for row = 0, 2 do
			for j = 0, 2 do
				colorIndex += 1
				Build.box(
					ctx,
					"Book",
					V3(sx - 2.7 + j * 2.7, 1 + row * 2.8, 6.1),
					V3(2.2, 2.4, 1.2),
					bookColors[(colorIndex - 1) % #bookColors + 1],
					nil,
					{ collide = false, shadow = false }
				)
			end
		end
	end

	-- Lesepult mit aufgeschlagenem Buch
	Build.box(ctx, "LecternBase", V3(0, 0.5, 1), V3(3, 2.8, 2.4), c.wood)
	Build.box(ctx, "LecternTop", V3(0, 3.3, 1), V3(3.4, 0.4, 3), c.woodDark, nil, { shadow = false, rot = Vector3.new(-22, 0, 0) })
	local book = Build.box(ctx, "OpenBook", V3(0, 3.65, 1), V3(2.8, 0.2, 2.2), rgb(250, 244, 225), nil, { collide = false, shadow = false, rot = Vector3.new(-22, 0, 0) })
	Build.light(book, rgb(255, 220, 150), 12, 0.8)

	-- Rippenbögen (Fossil) rechts und links vom Eingang
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			Build.box(ctx, "Rib", V3(11 * side, 0.5, -6 + k * 2.6), V3(0.9, 6.5, 0.9), c.bone, nil, { shadow = false, rot = Vector3.new(0, 0, 14 * side) })
		end
	end

	-- Lampen
	for _, side in { -1, 1 } do
		Build.box(ctx, "LampPost", V3(5 * side, 0.5, -6), V3(0.6, 7, 0.6), rgb(50, 50, 58), nil, { shadow = false })
		local lamp = Build.box(ctx, "Lamp", V3(5 * side, 7.5, -6), V3(1.4, 1.4, 1.4), rgb(255, 214, 130), NEON, DETAIL)
		Build.light(lamp, rgb(255, 200, 120), 18, 1)
	end

	-- Dach und Schild
	for _, side in { -1, 1 } do
		Build.box(ctx, "RoofPost", V3(12 * side, 0.5, -8), V3(1.2, 10, 1.2), c.woodDark)
	end
	Build.box(ctx, "Roof", V3(0, 10.5, -0.5), V3(26, 1, 20), rgb(140, 50, 50))
	Build.sign(ctx, "Sign", V3(0, 11.5, -9), V3(18, 3.2, 0.5), rgb(44, 30, 26), {
		{ text = info.name, color = rgb(255, 224, 170), weight = 2 },
		{ text = info.sub, color = rgb(235, 235, 240), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })
	-- Prompt am Lesepult
	return V3(0, 2.5, -3)
end

---------------------------------------------------------------------------

Stations.builders = {
	Battle = buildBattle,
	Lab = buildLab,
	Park = buildPark,
	Trade = buildTrade,
	Shop = buildShop,
	Lexicon = buildLexicon,
} :: { [string]: Builder }

return Stations
