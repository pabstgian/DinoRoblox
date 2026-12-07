--!strict
--[[
	PortalBuilder – die vier Zeitportale (Trias, Jura, Kreide, Eiszeit).

	Gemeinsamer Aufbau (Bauplan, Blick -Z = zur Mitte): Stufen, zwei Pfeiler, Sturz mit Zeitalter-Schild,
	leuchtende Portalfläche (Neon), drei Kugeln (der Client lässt sie kreisen), zwei Fackeln.
	Jedes Zeitalter hat eigenes Gestein, eigene Farbe und eigene Deko (`styles`).
	Name und Zeitspanne auf dem Schild kommen aus Config/Portals.luau.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Decor = require(script.Parent.Decor)

local PortalBuilder = {}

local V3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)

type Look = {
	color: Color3,
	stone: Color3,
	stoneDark: Color3,
	ground: Color3,
	tagline: string,
}

--- Zeitalter-spezifische Deko. Alle Funktionen bekommen den Bau-Kontext der Station.
local styles: { [string]: (ctx: Build.Ctx, look: Look, config: any, rng: Random) -> () } = {}

local function foliageCfCtx(ctx: Build.Ctx, x: number, z: number): CFrame
	return ctx.origin * CFrame.new(x, 0, z)
end

styles.Trias = function(ctx, look, config, rng)
	-- dunkle Bänder an den Pfeilern (rote Sandsteinschichten)
	for _, side in { -1, 1 } do
		for i, y in { 4, 8, 12 } do
			Build.box(ctx, "Band" .. i, V3(11 * side, y, 0), V3(4.2, 1, 4.2), look.stoneDark)
		end
	end
	-- Felsnadeln (Mesa) und Kakteen
	for _, side in { -1, 1 } do
		Build.box(ctx, "MesaBase", V3(21 * side, 0, 3), V3(7, 6, 6), look.stoneDark)
		Build.box(ctx, "MesaTop", V3(21 * side, 6, 3), V3(5, 4, 4.5), look.stone)
		local cactusCtx = Build.ctx(ctx.parent, foliageCfCtx(ctx, 18 * side, -6))
		local green = Color3.fromRGB(70, 140, 72)
		Build.box(cactusCtx, "Cactus", V3(0, 0, 0), V3(1.6, 5.5, 1.6), green, nil, { shadow = false })
		Build.box(cactusCtx, "CactusArm", V3(1.4, 2.4, 0), V3(1.4, 1.1, 1.1), green, nil, { collide = false, shadow = false })
		Build.box(cactusCtx, "CactusArmUp", V3(1.9, 2.4, 0), V3(1.1, 2.2, 1.1), green, nil, { collide = false, shadow = false })
	end
end

styles.Jura = function(ctx, look, config, rng)
	local leafColors = config.colors.leaf
	-- Moos auf den Pfeilern, Blätterdach auf dem Sturz
	for _, side in { -1, 1 } do
		Build.box(ctx, "Moss", V3(11 * side, 17, 0), V3(4.6, 0.8, 4.6), leafColors[1], nil, { shadow = false })
	end
	for i, x in { -10, 0, 10 } do
		Build.box(ctx, "Canopy" .. i, V3(x, 22.5, 0), V3(8, 2.4, 6), leafColors[(i % 3) + 1], nil, { collide = false, shadow = false })
	end
	-- Lianen hängen vor der Portalfläche
	for i, def in { { -7.5, 5 }, { -3.5, 7 }, { 4, 4.5 }, { 8, 6.5 } } do
		Build.box(ctx, "Vine" .. i, V3(def[1], 17 - def[2], -1.6), V3(0.5, def[2], 0.5), leafColors[2], nil, { collide = false, shadow = false })
	end
	-- Farne und Laubbäume neben dem Tor
	for _, side in { -1, 1 } do
		Decor.fern(ctx.parent, foliageCfCtx(ctx, 19 * side, -5), 1.3, rng, config.colors)
		Decor.fern(ctx.parent, foliageCfCtx(ctx, 21 * side, -2), 1.1, rng, config.colors)
		Decor.tree(ctx.parent, foliageCfCtx(ctx, 23 * side, 4), "lush", 1.0, rng, config.colors)
	end
end

styles.Kreide = function(ctx, look, config, rng)
	-- blaue Meeres-Bänder an den weissen Kreide-Pfeilern
	for _, side in { -1, 1 } do
		for i, y in { 5, 9, 13 } do
			Build.box(ctx, "Band" .. i, V3(11 * side, y, 0), V3(4.2, 0.8, 4.2), look.color)
		end
		-- Kreidefelsen
		Build.box(ctx, "ChalkBase", V3(20.5 * side, 0, 3), V3(8, 8, 6), look.stone)
		Build.box(ctx, "ChalkTop", V3(20.5 * side + 1.2 * side, 8, 3.5), V3(5, 5, 5), look.stoneDark)
		Decor.tree(ctx.parent, foliageCfCtx(ctx, 17 * side, -5), "palm", 1.1, rng, config.colors)
	end
end

styles.Eiszeit = function(ctx, look, config, rng)
	-- Schneehaube auf dem Sturz und Schneewehen am Fuss
	Build.box(ctx, "SnowCap", V3(0, 22.5, 0), V3(31, 1.4, 6.2), config.colors.snow, nil, { shadow = false })
	for _, side in { -1, 1 } do
		Build.box(ctx, "Drift", V3(16 * side, 0, -1), V3(6, 1.4, 4), config.colors.snow, nil, { shadow = false })
	end
	-- Eiszapfen unter dem Sturz
	for i, def in { { -9, 3 }, { -6, 4.5 }, { -3, 2.5 }, { 3, 3.5 }, { 6, 2.5 }, { 9, 4 } } do
		Build.box(ctx, "Icicle" .. i, V3(def[1], 17 - def[2], -2), V3(0.6, def[2], 0.6), look.stone, Enum.Material.Ice, { collide = false, shadow = false, transparency = 0.15 })
	end
	-- Kiefern und verschneite Felsen
	for _, side in { -1, 1 } do
		Decor.tree(ctx.parent, foliageCfCtx(ctx, 21 * side, 4), "snow", 1.1, rng, config.colors)
		Decor.rock(ctx.parent, foliageCfCtx(ctx, 19 * side, -6), 1.2, rng, config.colors, true)
	end
end

--[[
	Baut ein Portal. `portal` = Eintrag aus Config/Portals.luau (displayName, eraText, ...).
	Rückgabe: nichts (alle Teile hängen am Kontext).
]]
function PortalBuilder.build(ctx: Build.Ctx, portalId: string, portal: any, config: any, rng: Random)
	local look: Look = config.portalLook[portalId]
	local color = look.color
	local pcfg = config.portal

	-- Bodenfläche im Look des Zeitalters
	Build.box(ctx, "Patch", V3(0, 0, 4), V3(40, config.layers.patchTop, 36), look.ground, nil, { shadow = false })

	-- Stufen
	Build.box(ctx, "StepLow", V3(0, 0, 0), V3(36, 0.5, 18), look.stoneDark)
	Build.box(ctx, "StepHigh", V3(0, 0, 0), V3(32, 1.0, 14), look.stone)

	-- Pfeiler und Sturz
	local pillarMaterial = if portalId == "Eiszeit" then Enum.Material.Ice else nil
	for _, side in { -1, 1 } do
		Build.box(ctx, "Pillar", V3(11 * side, 1, 0), V3(4, 16, 4), look.stone, pillarMaterial)
	end
	Build.box(ctx, "Lintel", V3(0, 17, 0), V3(30, 5.5, 5), look.stoneDark, pillarMaterial)

	-- Zeitalter-Schild auf der Vorderseite des Sturzes
	Build.sign(
		ctx,
		"EraSign",
		V3(0, 17.45, -2.75),
		V3(26, 4.6, 0.5),
		Color3.fromRGB(26, 28, 38),
		{
			{ text = portal.displayName, color = WHITE, weight = 2.1 },
			{ text = portal.eraText, color = look.color:Lerp(WHITE, 0.55), weight = 1.15, font = Enum.Font.GothamBold },
		},
		{ pixelsPerStud = pcfg.signPixelsPerStud }
	)

	-- Portalfläche (zwei Schichten, Neon) und Licht
	local planeBottom = 1
	local plane = Build.box(ctx, "Plane", V3(0, planeBottom, 0), V3(18, 16, 0.5), color, Enum.Material.Neon, { collide = false, transparency = 0.35, shadow = false })
	Build.box(ctx, "PlaneBack", V3(0, planeBottom, 1.2), V3(17.6, 15.6, 0.3), color:Lerp(WHITE, 0.5), Enum.Material.Neon, { collide = false, transparency = 0.55, shadow = false })
	Build.light(plane, color, 26, 1.3)

	-- Kugeln im Portal (Client animiert sie, Tag LobbySwirl)
	for i = 1, pcfg.swirlCount do
		local size = pcfg.swirlSize
		local orb = Build.box(
			ctx,
			"Swirl" .. i,
			V3(0, pcfg.planeCenterY - size / 2, 0),
			V3(size, size, size),
			WHITE:Lerp(color, 0.25),
			Enum.Material.Neon,
			{ collide = false, shadow = false }
		)
		orb:SetAttribute("SwirlPhase", (i - 1) * (math.pi * 2 / pcfg.swirlCount))
		CollectionService:AddTag(orb, "LobbySwirl")
	end

	-- Fackeln
	for _, side in { -1, 1 } do
		Build.box(ctx, "TorchPost", V3(17 * side, 0, -4), V3(1, 4, 1), config.colors.woodDark, nil, { shadow = false })
		Build.box(ctx, "TorchBowl", V3(17 * side, 4, -4), V3(2, 1, 2), config.colors.stoneDark, nil, { shadow = false })
		local flame = Build.box(ctx, "Flame", V3(17 * side, 5, -4), V3(1.2, 1.6, 1.2), config.colors.flame, Enum.Material.Neon, { collide = false, shadow = false })
		Build.light(flame, config.colors.flame, 14, 1)
	end

	local style = styles[portalId]
	if style then
		style(ctx, look, config, rng)
	end
end

return PortalBuilder
