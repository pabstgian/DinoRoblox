--!strict
--[[
	LobbyDetail/Glass – Glaswand zwischen Lobby und Arena, Zuschauerbänke davor (Stufe B, 08.12.2026).

	  build    echtes Glas (Material Glass, leicht spiegelnd) mit Sockel, Metall-Pfosten, oberem Riegel, zwei
	           Quer-Sprossen, Abdeckung, Handlauf auf der Platz-Seite; Eck-Pfeiler mit Kappe, Lampengehäuse und zwei
	           Leuchtflächen, die schräg in die Arena strahlen (SpotLight)
	  benches  Zuschauerbänke vor der Glaswand (Vorlage Kit.bench, Blick zur Arena)
	Masse: Config/Map.luau glass, lobby.benches, Lage Map.getLayout().glass. Aussehen: Config/MapLook/Lobby.luau glass.
	Python-Port: tools/mapview/detail_lobby.py (glass_wall, spectator_benches).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look
local NEON = Kit.NEON

local Glass = {}

local V3 = Vector3.new

function Glass.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local g = cfg.glass
	local lg = Look.glass
	local G = rc.layout.glass
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local z0, z1 = G.z, G.z + G.thickness
	local top = G.top
	-- Glas bleibt fest (Wand zur Arena)
	local pane = Blocks.rect(ctx, "GlassPane", G.xMin, G.xMax, z0, z1, 0, top, col.glass, {
		transparency = lg.transparency,
		shadow = false,
		material = Enum.Material.Glass,
	})
	if pane then
		pane.Reflectance = lg.reflectance
	end
	Blocks.rect(ctx, "GlassCurb", G.xMin, G.xMax, z0 - 1.2, z1 + 1.2, 0, lg.curbHeight, col.cap, Kit.solid(mat.concrete))
	local count = math.max(1, math.floor((G.xMax - G.xMin) / g.postSpacing + 0.5))
	local step = (G.xMax - G.xMin) / count
	for i = 0, count do
		local x = G.xMin + i * step
		Blocks.rect(ctx, "GlassPost", x - g.post / 2, x + g.post / 2, z0 - 0.6, z1 + 0.6, 0, top, col.metal, Kit.solid(mat.metal))
	end
	Blocks.rect(ctx, "GlassRail", G.xMin, G.xMax, z0 - 0.6, z1 + 0.6, top - g.rail, top, col.metal, Kit.solid(mat.metal))
	Blocks.rect(ctx, "GlassCoping", G.xMin - 1, G.xMax + 1, z0 - 1, z1 + 1, top, top + 0.6, col.cap, Kit.solid(mat.concrete, { shadow = false }))
	for _, y in lg.mullions do
		Blocks.rect(ctx, "GlassMullion", G.xMin, G.xMax, z0 - 0.4, z1 + 0.4, y - 0.4, y + 0.4, col.metal, Kit.deco(mat.metal))
	end
	local rh = lg.railHeight
	Kit.cylBetween(ctx, "GlassHandrail", V3(G.xMin, rh, z0 - 0.9), V3(G.xMax, rh, z0 - 0.9), 0.5, col.metalDark, Kit.deco(mat.metal))
	-- Eck-Pfeiler mit Lampen (strahlen schräg nach unten in die Arena)
	local pw = lg.pillar
	local ptop = top + lg.pillarExtra
	for _, side in { -1, 1 } do
		local x = side * (G.xMax + pw / 2)
		local zc = (z0 + z1) / 2
		local pillar = Blocks.box(ctx, "GlassPillar", V3(x, ptop / 2, zc), V3(pw, ptop, pw), col.stoneDark, Kit.solid(mat.stone))
		Kit.slot(pillar, "GlassPillar")
		Blocks.box(ctx, "GlassPillarCap", V3(x, ptop + 0.6, zc), V3(pw + 1.2, 1.2, pw + 1.2), col.cap, Kit.solid(mat.concrete))
		local house = CFrame.new(x, ptop + 2.6, zc + 0.6) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-lg.lampTilt), 0, 0)
		Blocks.part(ctx, "GlassLampHousing", house, V3(7.2, 2.8, 1.4), col.metalDark, Kit.deco(mat.metal))
		for i, lx in { -1.8, 1.8 } do
			local lamp = Blocks.part(ctx, "GlassLamp", house * CFrame.new(lx, 0, -0.75), V3(3.0, 2.0, 0.3), col.glow, Kit.deco(NEON))
			if i == 1 then
				-- STUDIO-TEST: Lichtkegel in die Arena sichtbar, nicht blendend vom Platz aus?
				Kit.spot(lamp, col.glow, 60, 1.5, Enum.NormalId.Front, 60)
			end
		end
	end
end

--- Zuschauerbänke vor der Glaswand (Blick nach Süden zur Arena).
function Glass.benches(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local b = rc.config.lobby.benches
	local ctx = Blocks.sub(rc.blocks, parent)
	for _, z in b.rows do
		for _, side in { -1, 1 } do
			for j = 1, b.perSide do
				local x0 = b.aisleHalf + (j - 1) * (b.length + b.gap)
				local cf = CFrame.new(side * (x0 + b.length / 2), 0, z) * CFrame.Angles(0, math.pi, 0)
				Kit.bench(ctx, "Bench", cf, b.length, st)
			end
		end
	end
end

return Glass
