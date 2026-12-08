--!strict
--[[
	Regions/Corridor – der breite Gang von der Lobby zur ersten Ebene (Neubau Phase 1).
	Phase 2: Agent "Gang + Ebene 1 Trias" (Torbogen, Fackeln, Schilder, Pflanzen).

	Baut in MapNeu/Corridor: Boden, Gangwände (bis zu den Felswänden der Ebenen), Flanken (bis zur Breite der
	Lobby-Berge), Torbogen am Süd- und Nordende, Schild am Südbogen, Fackel-Platzhalter an beiden Wänden.
	Masse: Config/Map.luau corridor. Lage: Map.getLayout().corridor. Python-Port: tools/mapview/scene.py.
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Corridor = {}

function Corridor.build(rc: Contracts.RegionCtx)
	local cfg = rc.config
	local c = cfg.corridor
	local bo = cfg.blockout
	local r = rc.layout.corridor.rect
	local ctx = rc.blocks
	local thick = cfg.lobby.floorThickness
	local hw = c.halfWidth
	local wallH = c.wallHeight
	local lobbyOuter = rc.layout.lobby.outerHalf

	Blocks.rect(ctx, "Floor", -hw, hw, r.zMin, r.zMax, -thick, 0, bo.floor, { shadow = false })
	Blocks.rect(ctx, "WallW", -c.wallOuterHalf, -hw, r.zMin, r.zMax, -thick, wallH, bo.cliff)
	Blocks.rect(ctx, "WallE", hw, c.wallOuterHalf, r.zMin, r.zMax, -thick, wallH, bo.cliff)
	if lobbyOuter > c.wallOuterHalf then
		Blocks.rect(ctx, "FlankW", -lobbyOuter, -c.wallOuterHalf, r.zMin, r.zMax, -thick, wallH, bo.cliff)
		Blocks.rect(ctx, "FlankE", c.wallOuterHalf, lobbyOuter, r.zMin, r.zMax, -thick, wallH, bo.cliff)
	end

	-- Torbogen an beiden Enden
	local a = c.arch
	for _, z in { r.zMax, r.zMin } do
		local z0, z1 = z - a.thickness / 2, z + a.thickness / 2
		Blocks.rect(ctx, "ArchPillarW", -hw, -hw + a.pillarWidth, z0, z1, 0, a.height, bo.terrace)
		Blocks.rect(ctx, "ArchPillarE", hw - a.pillarWidth, hw, z0, z1, 0, a.height, bo.terrace)
		Blocks.rect(ctx, "ArchLintel", -hw, hw, z0, z1, a.height, a.height + a.lintel, bo.terrace)
	end
	-- Schild am Südbogen, Blick nach Süden (zur Lobby)
	local signCf = CFrame.new(0, a.height + a.lintel / 2, r.zMax + a.thickness / 2 + 0.3) * CFrame.Angles(0, math.pi, 0)
	Blocks.sign(
		ctx,
		"Sign",
		signCf,
		Vector3.new(2 * hw - 2 * a.pillarWidth - 4, a.lintel - 2, 0.4),
		bo.sign,
		{ { text = cfg.text.corridorSign, font = Blocks.font(bo.titleFont) } },
		bo.signText
	)

	-- Fackel-Platzhalter (Deko, kein Akzent)
	local spacing = c.torchSpacing
	local z = r.zMax - spacing / 2
	while z > r.zMin do
		for _, side in { -1, 1 } do
			Blocks.box(ctx, "Torch", Vector3.new(side * (hw - 0.5), 8, z), Vector3.new(1, 4, 1), cfg.palette.wood, { collide = false, shadow = false })
		end
		z -= spacing
	end
end

return Corridor
