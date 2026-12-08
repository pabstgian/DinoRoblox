--!strict
--[[
	LobbyDetail/Tribune – Tribüne hinten in der Mitte (Stufe B, 08.12.2026).

	Stein-Stufen mit Holz-Sitzbank vorne auf jeder Reihe, Leuchtleiste in Shop-Farbe an der ersten Reihe,
	Mitteltreppe mit Geländer, Seitenwände (unten, Schräge, hinten bis zum Dach), Rückwand. Dach vorne tiefer als
	hinten, Blende mit Schild "Dino-Eier-Shop", Rippen, Träger auf 4 Stützen, 3 Lampen, 2 Fahnen.
	Die VIP-Loge oben baut LobbyDetail/Stations (Station VipLounge). Masse: Config/Map.luau lobby.tribune,
	Aussehen: Config/MapLook/Lobby.luau tribune. Python-Port: tools/mapview/detail_lobby.py (tribune).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look
local WHITE = Kit.WHITE
local NEON = Kit.NEON

local Tribune = {}

local V3 = Vector3.new

function Tribune.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local tr = cfg.lobby.tribune
	local T = rc.layout.lobby.tribune
	local lt = Look.tribune
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local shop = cfg.stationColors.Shop
	local front, back = T.zMax, T.zMin
	local hw, sw = tr.width / 2, tr.stairWidth / 2
	local riser = col.stone:Lerp(WHITE, 0.12)

	-- Sitzreihen (Stein) mit Holzbank vorne, links und rechts der Treppe
	for k = 1, tr.rows do
		local z1 = front - (k - 1) * tr.rowDepth
		local top = k * tr.rowRise
		Blocks.rect(ctx, "RowW" .. k, -hw, -sw, back, z1, 0, top, riser, Kit.solid(mat.stone))
		Blocks.rect(ctx, "RowE" .. k, sw, hw, back, z1, 0, top, riser, Kit.solid(mat.stone))
		local s0, s1 = z1 - lt.seatInset - lt.seatDepth, z1 - lt.seatInset
		Blocks.rect(ctx, "SeatW" .. k, -hw + 0.5, -sw - 0.5, s0, s1, top, top + lt.seatHeight, col.wood, Kit.solid(mat.planks))
		Blocks.rect(ctx, "SeatE" .. k, sw + 0.5, hw - 0.5, s0, s1, top, top + lt.seatHeight, col.wood, Kit.solid(mat.planks))
	end
	Blocks.rect(ctx, "FrontTrim", -hw, -sw, front, front + 0.3, 0.6, 2.4, shop, { shadow = false })
	Blocks.rect(ctx, "FrontTrim", sw, hw, front, front + 0.3, 0.6, 2.4, shop, { shadow = false })

	-- Mitteltreppe mit Geländer
	local depth = tr.rows * tr.rowDepth
	local steps = math.max(1, math.floor(depth / tr.stairStepDepth + 0.5))
	local topY = tr.rows * tr.rowRise
	local rise = topY / steps
	local stairCol = col.stone:Lerp(WHITE, 0.25)
	for k = 1, steps do
		Blocks.rect(ctx, "Stair" .. k, -sw, sw, back, front - (k - 1) * tr.stairStepDepth, 0, k * rise, stairCol, Kit.solid(mat.stone, { shadow = false }))
	end
	local zb = front - tr.stairStepDepth / 2
	local zt = front - (steps - 1) * tr.stairStepDepth - tr.stairStepDepth / 2
	for _, side in { -1, 1 } do
		local x = side * (sw - 0.4)
		Kit.cylBetween(ctx, "StairRail", V3(x, rise + 3, zb), V3(x, topY + 3, zt), 0.35, col.metalDark, Kit.deco(mat.metal))
		Kit.cylY(ctx, "StairPost", x, rise, rise + 3, zb, 0.45, col.metalDark, Kit.deco(mat.metal))
		Kit.cylY(ctx, "StairPost", x, topY, topY + 3, zt, 0.45, col.metalDark, Kit.deco(mat.metal))
	end

	-- Seitenwände: unten, Schräge (Keil), hinten bis zum Dach; Rückwand
	local roofY = tr.roofHeight
	local rowTopFront = front - (tr.rows - 1) * tr.rowDepth
	local high = topY + 2
	for _, side in { -1, 1 } do
		local x0 = if side < 0 then -hw - tr.sideWall else hw
		local x1 = x0 + tr.sideWall
		Blocks.rect(ctx, "SideWall", x0, x1, back, front, 0, lt.sideLow, col.stone, Kit.solid(mat.stone))
		local cx, cz = (x0 + x1) / 2, (rowTopFront + front) / 2
		-- Keil hoch an lokal +Z; 180° um Y: hoch hinten (Norden), tief vorne
		Kit.wedge(ctx, "SideRamp", CFrame.new(cx, (lt.sideLow + high) / 2, cz) * CFrame.Angles(0, math.pi, 0), V3(x1 - x0, high - lt.sideLow, front - rowTopFront), col.stone, Kit.solid(mat.stone))
		Blocks.rect(ctx, "SideTower", x0, x1, back, rowTopFront, lt.sideLow, roofY, col.stone, Kit.solid(mat.stone))
	end
	Blocks.rect(ctx, "BackWall", -hw - tr.sideWall, hw + tr.sideWall, back - tr.sideWall, back, 0, roofY, col.stone, Kit.solid(mat.stone))

	-- Dach: vorne tiefer, Blende mit Schild, Rippen, Träger, Stützen, Lampen, Fahnen
	local rFront = front + lt.roofFront
	local rBack = back - tr.sideWall
	local yF, yB = roofY - lt.roofDrop, roofY + lt.roofRise
	local span = rFront - rBack
	local theta = math.atan2(yB - yF, span)
	local slope = math.sqrt(span * span + (yB - yF) ^ 2)
	local rw = tr.width + 2 * tr.sideWall + 6
	local zc, yc = (rFront + rBack) / 2, (yF + yB) / 2
	local rt = lt.roofThickness
	local roofCf = CFrame.new(0, yc, zc) * CFrame.Angles(theta, 0, 0)
	local roof = Blocks.part(ctx, "Roof", roofCf, V3(rw, rt, slope), col.roof, Kit.solid(mat.concrete))
	Kit.slot(roof, "TribuneRoof")
	Blocks.box(ctx, "RoofFascia", V3(0, yF - 0.6, rFront + 0.4), V3(rw + 0.4, 2.6, 1.0), shop, Kit.deco(Enum.Material.SmoothPlastic))
	Blocks.sign(
		ctx,
		"ShopSign",
		CFrame.new(0, yF - 0.6, rFront + 0.95) * CFrame.Angles(0, math.pi, 0),
		V3(40, 2.2, 0.2),
		shop,
		{ Kit.line(Look.text.shopSign, WHITE, nil, "LuckiestGuy") },
		WHITE,
		30
	)
	local nrib = math.floor(lt.roofRibs)
	for i = 0, nrib - 1 do
		local x = -rw / 2 + 2 + i * (rw - 4) / (nrib - 1)
		Blocks.part(ctx, "RoofRib", CFrame.new(x, yc, zc) * CFrame.Angles(theta, 0, 0) * CFrame.new(0, rt / 2 + 0.4, 0), V3(0.8, 0.8, slope - 1), col.metal, Kit.deco(mat.metal))
	end
	local beamY = yF - rt / 2 - 0.7
	local pz = rFront - 1
	Blocks.box(ctx, "RoofBeam", V3(0, beamY, pz), V3(rw - 4, 1.2, 1.2), col.metalDark, Kit.solid(mat.metal, { shadow = false }))
	local ps = lt.postSize
	for _, x in lt.posts do
		Kit.cylY(ctx, "RoofPost", x, 0.8, beamY, pz, ps, col.metalDark, Kit.solid(mat.metal))
		Blocks.box(ctx, "RoofPostFoot", V3(x, 0.4, pz), V3(ps + 0.8, 0.8, ps + 0.8), col.stoneDark, Kit.solid(mat.stone))
	end
	for _, x in lt.lamps do
		local lamp = Blocks.box(ctx, "RoofLamp", V3(x, beamY - 1.0, pz), V3(2, 0.8, 2), col.glow, Kit.deco(NEON))
		Kit.spot(lamp, col.glow, 22, 1.2, Enum.NormalId.Bottom, 70)
	end
	local fh = lt.flagHeight
	local fl = lt.flag
	for _, side in { -1, 1 } do
		local x = side * (rw / 2 - 1)
		Kit.cylY(ctx, "FlagPole", x, yF, yF + fh, rFront - 1, 0.35, col.metalDark, Kit.deco(mat.metal))
		Kit.wedge(
			ctx,
			"Flag",
			CFrame.new(x + side * fl[2] / 2, yF + fh - fl[1] / 2 - 0.2, rFront - 1) * CFrame.Angles(0, -side * math.pi / 2, 0),
			V3(0.2, fl[1], fl[2]),
			if side < 0 then col.accent else shop,
			Kit.deco(Enum.Material.Fabric)
		)
	end
end

return Tribune
