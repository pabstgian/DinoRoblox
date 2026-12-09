--!strict
--[[
	ArenaDetail/Walls – Mauern der Riesen-Arena (Stufe B): massive Fertigteile im Theme (matConcrete: Trias roter
	Sandstein, Jura Schiefer, Kreide Basalt, Eiszeit Beton). Fugen-Farbe je Zeitalter (MapLook ages.joint).

	Je Kante (Map.getLayout().arena.edges, ohne Glas):
	  WallPanel    Platten (Ziel-Länge walls.panel, Ton wechselt), Kollision an, werfen Schatten
	  WallPillar   Pfeiler innen an jeder Plattenfuge
	  WallJoint    waagrechte Fugen innen (und aussen an den Schrägen)
	  WallCap      Abdeckung (Krone) mit Überstand
	  Fence*       Zaun auf der Krone: Pfosten, zwei Holme, Gitter (halb durchsichtig)
	  Banner*      Banner in der Zeitalter-Farbe (MapLook ages.banner/trim) mit Stange und Spitze, keine Logos
	  Gate*        Einlass-Tore in der West- und Ostmauer (Tür, Sturz, Gitterstäbe, Bänder, Lampe)
	  Buttress     Strebepfeiler aussen an den Schrägen (dort stehen keine Tribünen)
	Dazu WallPlinth (Sockel innen, auch unter der Glaswand) und GlassBase (Stützmauer unter der Glaswand).
	Python-Nachbau: tools/mapview/detail_arena.py build_walls.
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)

local Walls = {}

local V3 = Vector3.new

function Walls.panels(K: Util.Kit, e: Util.Edge): (number, number)
	local n = math.max(1, math.floor(e.length / K.look.walls.panel + 0.5))
	return n, e.length / n
end

--- Platte (0-basiert) mit dem Tor: die, deren Mitte der Arena-Mitte am nächsten liegt (nur West und Ost).
function Walls.gatePanel(K: Util.Kit, e: Util.Edge): number?
	if e.name ~= "East" and e.name ~= "West" then
		return nil
	end
	local n, seg = Walls.panels(K, e)
	local s = (K.c.x - e.a.x) * e.dx + (K.c.z - e.a.z) * e.dz
	return math.max(0, math.min(n - 1, math.floor(s / seg)))
end

function Walls.build(K: Util.Kit, ctx: Blocks.Ctx)
	local w = K.look.walls
	local a, A = K.a, K.A
	local wt, top, y = K.wt, K.top, K.y
	local bottom = y - a.floorThickness
	local cap = w.capHeight
	local conc = K.concrete
	local mc = K.mConc
	local edges: { Util.Edge } = A.edges
	local jointColor = K.joint or Util.tone(conc, -0.22)
	local pillarColor = Util.tone(conc, -0.1)

	-- Platten, Pfeiler, Fugen, Krone
	for ei, e in edges do
		local n, seg = Walls.panels(K, e)
		local ax, az = e.a.x, e.a.z
		for i = 0, n - 1 do
			local ext0 = if i == 0 then wt * 0.45 else 0.05
			local ext1 = if i == n - 1 then wt * 0.45 else 0.05
			local s0, s1 = i * seg - ext0, (i + 1) * seg + ext1
			local t = if (i + ei) % 2 == 0 then w.panelTone else -w.panelTone
			Util.strip(
				ctx,
				"WallPanel",
				ax + e.dx * s0,
				az + e.dz * s0,
				ax + e.dx * s1,
				az + e.dz * s1,
				wt / 2,
				wt,
				bottom,
				top - cap,
				Util.tone(conc, t),
				nil,
				{ material = mc, collide = true, shadow = true }
			)
		end
		local last = if ei == #edges then 1 else 0
		for k = 0, n + last - 1 do
			Util.part(
				ctx,
				"WallPillar",
				Util.edgeCf(e, k * seg, (y + top - cap) / 2, 0) * CFrame.new(0, 0, -w.pillarDepth / 2 + 0.1),
				V3(w.pillarWidth, top - cap - y, w.pillarDepth + 0.2),
				pillarColor,
				{ material = mc }
			)
		end
		for _, jy in w.joints do
			Util.strip(ctx, "WallJoint", ax, az, e.b.x, e.b.z, -0.05, w.jointDepth + 0.1, jy - w.jointHeight / 2, jy + w.jointHeight / 2, jointColor, nil, {
				material = mc,
			})
		end
		Util.strip(ctx, "WallCap", ax, az, e.b.x, e.b.z, wt / 2, wt + 2 * w.capOverhang, top - cap, top, Util.tone(conc, 0.14), wt * 1.2, {
			material = mc,
		})
	end

	-- Sockel (auch unter der Glaswand)
	for _, e in K.polyEdges do
		Util.strip(
			ctx,
			"WallPlinth",
			e.a.x,
			e.a.z,
			e.b.x,
			e.b.z,
			-w.plinthDepth / 2 + 0.25,
			w.plinthDepth + 0.5,
			y,
			y + w.plinthHeight,
			Util.tone(conc, -0.18),
			w.plinthDepth * 2,
			{ material = mc }
		)
	end

	-- Stützmauer unter der Glaswand (Lobby-Boden bis Sand)
	local G = K.G
	local inner = A.inner
	Util.part(
		ctx,
		"GlassBase",
		CFrame.new((G.xMin + G.xMax) / 2, bottom / 2, (G.z + inner.zMin) / 2),
		V3(G.xMax - G.xMin, -bottom, inner.zMin - G.z),
		conc,
		{ material = mc, collide = true, shadow = true }
	)
	local gp = w.glassPillars
	local gw = G.xMax - G.xMin
	for k = 1, gp do
		local x = G.xMin + k * gw / (gp + 1)
		Util.part(ctx, "WallPillar", CFrame.new(x, y / 2, inner.zMin + w.pillarDepth / 2 - 0.1), V3(w.pillarWidth, -y, w.pillarDepth + 0.2), pillarColor, {
			material = mc,
		})
	end
	Util.part(ctx, "WallJoint", CFrame.new((G.xMin + G.xMax) / 2, -12, inner.zMin + 0.05), V3(gw, w.jointHeight, w.jointDepth + 0.1), jointColor, {
		material = mc,
	})

	-- Zaun auf der Krone
	local fz = w.fence
	local fh = fz.height
	local metal = K.metal
	for ei, e in edges do
		local cnt = math.max(1, math.floor(e.length / fz.spacing))
		local step = e.length / cnt
		local last = if ei == #edges then 1 else 0
		for k = 0, cnt + last - 1 do
			Util.part(ctx, "FencePost", Util.edgeCf(e, k * step, top + fh / 2, wt / 2), V3(fz.post, fh, fz.post), metal, { material = "Metal" })
		end
		local ax, az, bx, bz = e.a.x, e.a.z, e.b.x, e.b.z
		Util.strip(ctx, "FenceRail", ax, az, bx, bz, wt / 2, fz.rail, top + fh - fz.rail, top + fh, metal, nil, { material = "Metal" })
		Util.strip(ctx, "FenceRail", ax, az, bx, bz, wt / 2, fz.rail, top + fh * 0.5 - fz.rail / 2, top + fh * 0.5 + fz.rail / 2, metal, nil, {
			material = "Metal",
		})
		Util.strip(ctx, "FenceMesh", ax, az, bx, bz, wt / 2, 0.15, top, top + fh - fz.rail, Util.tone(metal, -0.25), nil, {
			material = "DiamondPlate",
			transparency = fz.transparency,
		})
	end

	-- Banner (jede zweite Platte, nicht auf der Tor-Platte)
	local bn = w.banner
	local bw = bn.width
	local bt, bb, p = bn.top, bn.bottom, bn.point
	for _, name in bn.edges do
		local e = Util.edge(K, name)
		if e == nil then
			continue
		end
		local n, seg = Walls.panels(K, e)
		local gate = Walls.gatePanel(K, e)
		for i = 0, n - 1, 2 do
			if i == gate then
				continue
			end
			local F = Util.edgeCf(e, (i + 0.5) * seg, 0, 0)
			Util.part(ctx, "BannerRod", F * CFrame.new(0, bt + 0.6, -0.9), V3(bw + 2, 0.8, 0.8), metal, { material = "Metal", shape = "Cylinder" })
			Util.part(ctx, "Banner", F * CFrame.new(0, (bt + bb) / 2, -0.5), V3(bw, bt - bb, 0.3), K.banner, { material = "Fabric", mesh = "Banner" })
			Util.part(ctx, "BannerTrim", F * CFrame.new(0, bb + 2 + bn.trim / 2, -0.55), V3(bw + 0.1, bn.trim, 0.4), K.trim, { material = "Fabric" })
			-- Spitze unten: zwei Keile (Dreieck in der Banner-Ebene)
			Util.part(ctx, "BannerTip", F * Util.fromAxes(V3(-bw / 4, bb - p / 2, -0.5), V3(0, 0, 1), V3(0, -1, 0)), V3(0.3, p, bw / 2), K.banner, {
				material = "Fabric",
				shape = "Wedge",
			})
			Util.part(ctx, "BannerTip", F * Util.fromAxes(V3(bw / 4, bb - p / 2, -0.5), V3(0, 0, -1), V3(0, -1, 0)), V3(0.3, p, bw / 2), K.banner, {
				material = "Fabric",
				shape = "Wedge",
			})
		end
	end

	-- Einlass-Tore (West und Ost)
	local gt = w.gate
	for _, name in { "East", "West" } do
		local e = Util.edge(K, name)
		if e == nil then
			continue
		end
		local _, seg = Walls.panels(K, e)
		local i = Walls.gatePanel(K, e) or 0
		local F = Util.edgeCf(e, (i + 0.5) * seg, 0, 0)
		local gw2 = seg - w.pillarWidth + 0.4
		local gh = gt.height
		Util.part(ctx, "GateDoor", F * CFrame.new(0, y + gh / 2, -0.6), V3(gw2, gh, 1), Util.tone(metal, -0.35), { material = "Metal", mesh = "ArenaGate" })
		Util.part(ctx, "GateLintel", F * CFrame.new(0, y + gh + gt.lintel / 2, -1.5), V3(gw2 + 1, gt.lintel, 3), Util.tone(conc, -0.2), {
			material = mc,
			shadow = true,
		})
		for k = 1, gt.bars do
			Util.part(ctx, "GateBar", F * CFrame.new(-gw2 / 2 + gw2 * k / (gt.bars + 1), y + gh / 2, -1.3), V3(0.8, gh, 0.8), metal, { material = "Metal" })
		end
		for k = 1, gt.bands do
			Util.part(ctx, "GateBand", F * CFrame.new(0, y + gh * k / (gt.bands + 1), -1.4), V3(gw2, 1.2, 0.8), Util.tone(metal, -0.1), {
				material = "Metal",
			})
		end
		local lamp = Util.part(ctx, "GateLamp", F * CFrame.new(0, y + gh + gt.lintel + 1.6, -0.9), V3(6, gt.lamp, 1), K.trim, { material = "Neon" })
		lamp:SetAttribute("GateLamp", true)
	end

	-- Aussenseite der Schrägen: Strebepfeiler (Keile, hoch an der Mauer) und Fugen
	local bu = w.buttress
	for _, name in bu.edges do
		local e = Util.edge(K, name)
		if e == nil then
			continue
		end
		local n, seg = Walls.panels(K, e)
		for k = 0, n - 1 do
			local F = Util.edgeCf(e, (k + 0.5) * seg, 0, 0)
			Util.part(
				ctx,
				"Buttress",
				F * CFrame.new(0, (K.ground + bu.height) / 2, wt + bu.depth / 2 - 0.2) * CFrame.Angles(0, math.pi, 0),
				V3(bu.width, bu.height - K.ground, bu.depth),
				Util.tone(conc, -0.06),
				{ material = mc, shape = "Wedge", shadow = true }
			)
		end
		for _, jy in w.outerJoints do
			Util.strip(ctx, "WallJoint", e.a.x, e.a.z, e.b.x, e.b.z, wt + 0.05, w.jointDepth + 0.1, jy - w.jointHeight / 2, jy + w.jointHeight / 2, jointColor, nil, {
				material = mc,
			})
		end
	end
end

return Walls
