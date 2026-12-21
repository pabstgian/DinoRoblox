--!strict
--[[
	ArenaDetail/Stands – Holztribünen an West, Ost und Süd (Stufe B) und ihre Zuschauer.

	Lage und Reihen aus Config/Map.luau arena.stands (erste Reihe über der Mauerkrone, Reihen steigen nach aussen),
	Aussehen aus Config/MapLook/Arena.luau stands und crowd. Jede Tribüne hat einen eigenen Rahmen: lokal X entlang der
	Tribüne, -Z zur Arena, y = Welt-Höhe über dem Lobby-Boden.
	  StandBody, StandPost, StandBeam, StandBrace   Unterbau aus Holzplanken, Pfosten, Riegel, Streben (Aussenseite)
	  StandRow, Seat, StairStep, Handrail           Sitzreihen, Sitzbänke, Treppen in den Gängen, Geländer
	  Parapet, ParapetCap, FlagPole, Flag, StandEnd  Brüstung, Fahnen in Zeitalter-Farbe, Seitenwände (Keile)
	Zuschauer (Ordner Crowd): EINE Vorlage (Model "Spectator": Rumpf + Kopf), geklont und umgefärbt, manchmal mit
	erhobenem Arm oder Mütze. Locker verteilt (crowd.density, höchstens crowd.max), MeshSlot "Spectator".
	Ausbau 19.12.2026 (Upscale, rund 55 Teile): RowTrim (farbige Stufenkanten), Sitzblöcke im Wechsel getönt, je zwei
	gestreifte Sonnensegel (Sail, SailPole) und eine Loge (Box*) mit Giebel auf West und Ost. Zuschauer: ein Teil trägt
	die Farben der Arena (West Banner, Ost Zierfarbe), ohne zusätzlichen Zufalls-Zug.
	Python-Nachbau (Stand vor dem Ausbau): tools/mapview/detail_arena.py build_stands, build_crowd (Zufall seed + 3).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)
local Walls = require(script.Parent.Walls)

local Stands = {}

local V3 = Vector3.new

export type Stand = { name: string, cf: CFrame, length: number, rows: number }

--- Tribünen in fester Reihenfolge (Ost, West, Süd), gleich wie der Python-Nachbau.
function Stands.list(K: Util.Kit): { Stand }
	local a, A = K.a, K.A
	local inner = A.inner
	local st = a.stands
	local z0 = inner.zMin + a.northChamferZ
	local z1 = inner.zMax - a.southChamfer
	local zc = (z0 + z1) / 2
	local x0 = inner.xMax + K.wt
	local sx = inner.xMax - a.southChamfer
	return {
		{ name = "East", cf = CFrame.new(x0, 0, zc) * CFrame.Angles(0, math.pi / 2, 0), length = z1 - z0, rows = st.rows },
		{ name = "West", cf = CFrame.new(-x0, 0, zc) * CFrame.Angles(0, -math.pi / 2, 0), length = z1 - z0, rows = st.rows },
		{ name = "South", cf = CFrame.new(K.c.x, 0, inner.zMax + K.wt), length = 2 * sx, rows = st.southRows },
	}
end

local function aisleXs(L: number, na: number): { number }
	local out = {}
	for j = 1, na do
		table.insert(out, -L / 2 + L * j / (na + 1))
	end
	return out
end

local function sections(L: number, xs: { number }, aw: number): { { number } }
	local out = {}
	local left = -L / 2
	for _, xa in xs do
		table.insert(out, { left, xa - aw / 2 })
		left = xa + aw / 2
	end
	table.insert(out, { left, L / 2 })
	return out
end

--- Gestreiftes Sonnensegel: hinten hoch an der Brüstung, vorne tiefer auf zwei Stangen. x = Mitte entlang der Tribüne.
local function sail(K: Util.Kit, c: Blocks.Ctx, x: number, width: number, D: number, topN: number, frontFloor: number)
	local z0, z1 = D - 19, D - 1.2
	local y0, y1 = topN + 5, topN + 14
	local dy, dz = y1 - y0, z1 - z0
	local tilt = CFrame.new(x, (y0 + y1) / 2, (z0 + z1) / 2) * CFrame.Angles(-math.atan2(dy, dz), 0, 0)
	local len = math.sqrt(dy * dy + dz * dz)
	for i = 0, 3 do
		Util.part(c, "Sail", tilt * CFrame.new((i - 1.5) * width / 4, 0, 0), V3(width / 4, 0.5, len), if i % 2 == 0 then K.banner else Util.tone(K.trim, 0.25), {
			shadow = true,
		})
	end
	for _, side in { -1, 1 } do
		local px = x + side * (width / 2 - 0.6)
		Util.part(c, "SailPole", CFrame.new(px, (frontFloor + y0 + 1.2) / 2, z0 + 0.8), V3(0.9, y0 + 1.2 - frontFloor, 0.9), K.metal, { material = "Metal" })
		Util.part(c, "SailPole", CFrame.new(px, (topN + y1 + 1.6) / 2, z1 - 0.2), V3(1.1, y1 + 1.6 - topN, 1.1), K.metal, { material = "Metal" })
	end
end

--- Loge über der Brüstung in der Mitte der Tribüne: Boden, Rückwand, Pfosten, Brüstung, Giebeldach.
local function box(K: Util.Kit, c: Blocks.Ctx, D: number, floorY: number)
	local W = 28
	local mWood = Walls.material(K, "wood", K.mWood)
	local y0, y1 = floorY + 1, floorY + 13
	Util.part(c, "BoxFloor", CFrame.new(0, floorY + 0.5, D - 1), V3(W, 1, 10), K.trunk, { material = mWood })
	Util.part(c, "BoxBack", CFrame.new(0, (y0 + y1) / 2, D + 3.2), V3(W, y1 - y0, 1), Util.tone(K.wood, -0.35), { material = "WoodPlanks" })
	Util.part(c, "BoxFront", CFrame.new(0, y0 + 1.7, D - 5.8), V3(W + 0.4, 3.6, 0.8), K.banner)
	for _, side in { -1, 1 } do
		Util.part(c, "BoxPost", CFrame.new(side * (W / 2 - 1), (y0 + y1) / 2, D - 5), V3(2.2, y1 - y0, 2.2), K.trunk, { material = mWood })
		-- Giebel: zwei Keile, hohe Seite in der Mitte
		Util.part(c, "BoxRoof", Util.fromAxes(V3(side * (W + 4) / 4, y1 + 4.5, D - 1), V3(0, 0, side), V3(0, 1, 0)), V3(12, 7, (W + 4) / 2), K.banner, {
			shape = "Wedge",
			shadow = true,
		})
	end
	Util.part(c, "BoxEave", CFrame.new(0, y1 + 0.5, D - 1), V3(W + 5, 1, 12.6), K.trim)
end

function Stands.build(K: Util.Kit, ctx: Blocks.Ctx)
	local s = K.look.stands
	local st = K.a.stands
	local rd, rr = st.rowDepth, st.rowRise
	local top, g = K.top, K.ground
	local wood = K.wood
	local trunk = K.trunk
	for _, sd in Stands.list(K) do
		local folder = Util.folder(ctx.parent, "Stand" .. sd.name)
		local c = Blocks.sub(ctx, folder, sd.cf)
		local L, n = sd.length, sd.rows
		local D = n * rd
		local topN = top + n * rr

		-- Unterbau mit Pfosten, Riegeln und Streben (Aussenseite)
		Util.part(c, "StandBody", CFrame.new(0, (g + top) / 2, D / 2), V3(L, top - g, D), Util.tone(wood, s.bodyTone), {
			material = "WoodPlanks",
			shadow = true,
		})
		local cnt = math.floor(L / s.postSpacing) + 1
		local xs = {}
		for k = 0, cnt - 1 do
			table.insert(xs, -L / 2 + k * L / (cnt - 1))
		end
		for _, x in xs do
			Util.part(c, "StandPost", CFrame.new(x, (g + topN) / 2, D + 0.5), V3(s.postWidth, topN - g, 1.2), trunk, { material = K.mWood })
		end
		for _, by in s.beams do
			Util.part(c, "StandBeam", CFrame.new(0, by, D + 0.6), V3(L, s.beamHeight, 1), trunk, { material = K.mWood })
		end
		local b0, b1 = s.beams[1], s.beams[2]
		for k = 1, cnt - 1 do
			local bw = xs[k + 1] - xs[k]
			local hh = b1 - b0
			-- k ist 1-basiert: (k - 1) gerade = Strebe steigt nach rechts (wie Python k % 2 == 0)
			local ang = math.atan2(hh, bw) * (if (k - 1) % 2 == 0 then 1 else -1)
			Util.part(
				c,
				"StandBrace",
				CFrame.new((xs[k] + xs[k + 1]) / 2, (b0 + b1) / 2, D + 0.7) * CFrame.Angles(0, 0, ang),
				V3(math.sqrt(bw * bw + hh * hh), 1, 0.8),
				trunk,
				{ material = K.mWood }
			)
		end

		-- Sitzreihen, Bänke, Treppen, Geländer
		for k = 1, n do
			Util.part(c, "StandRow", CFrame.new(0, (top + top + k * rr) / 2, (k - 0.5) * rd), V3(L, k * rr, rd), Util.tone(wood, if k % 2 == 0 then 0.04 else -0.02), {
				material = K.mWood,
				shadow = true,
			})
		end
		local xa = aisleXs(L, s.aisles[sd.name])
		local aw = s.aisleWidth
		local se = s.seat
		local seatColor = Util.tone(wood, se.tone)
		for k = 1, n do
			local tk = top + k * rr
			local zs = (k - 1) * rd + se.inset + se.depth / 2
			for si, sec in sections(L, xa, aw) do
				local s0, s1 = sec[1], sec[2]
				local tint = if si % 2 == 1 then seatColor:Lerp(K.banner, 0.65) else seatColor:Lerp(K.trim, 0.45)
				Util.part(c, "Seat", CFrame.new((s0 + s1) / 2, tk + se.height / 2, zs), V3(s1 - s0 - 0.6, se.height, se.depth), tint, {
					material = "WoodPlanks",
				})
			end
		end
		local stair = Util.tone(K.concrete, 0.1)
		for _, x in xa do
			for k = 1, n do
				local tk = top + k * rr
				Util.part(c, "StairStep", CFrame.new(x, tk + rr / 4, (k - 0.25) * rd), V3(aw, rr / 2, rd / 2), stair, { material = K.mConc })
			end
			local y0, y1 = top + rr + 3, topN + 3
			local dy, dz = y1 - y0, D - rd / 2
			Util.part(
				c,
				"Handrail",
				CFrame.new(x + aw / 2, (y0 + y1) / 2, rd / 4 + dz / 2) * CFrame.Angles(-math.atan2(dy, dz), 0, 0),
				V3(0.4, 0.4, math.sqrt(dy * dy + dz * dz)),
				K.metal,
				{ material = "Metal" }
			)
		end

		-- Brüstung, Fahnen, Seitenwände
		local dark = Util.tone(wood, -0.25)
		Util.part(c, "Parapet", CFrame.new(0, topN + s.parapet / 2, D - 0.4), V3(L, s.parapet, 0.8), dark, { material = "WoodPlanks" })
		Util.part(c, "ParapetCap", CFrame.new(0, topN + s.parapet + 0.25, D - 0.4), V3(L + 0.4, 0.5, 1.4), trunk, { material = K.mWood })
		local nf = s.flags[sd.name]
		local fw, fh = s.flagSize[1], s.flagSize[2]
		local boardWidth = K.look.board.width
		for fi = 1, nf do
			local x = -L / 2 + L * (fi - 0.5) / nf
			if sd.name == "South" and math.abs(x) < boardWidth / 2 + 8 then
				continue -- nicht vor der Anzeigetafel
			end
			local y0 = topN + s.parapet
			Util.part(c, "FlagPole", Util.vertical(x, y0, y0 + s.flagHeight, D - 0.4), V3(s.flagHeight, 0.5, 0.5), K.metal, {
				material = "Metal",
				shape = "Cylinder",
			})
			Util.part(
				c,
				"Flag",
				CFrame.new(x + fw / 2 + 0.25, y0 + s.flagHeight - fh / 2 - 0.4, D - 0.4),
				V3(fw, fh, 0.2),
				if fi % 2 == 1 then K.banner else K.trim,
				{ mesh = "Flag" }
			)
		end
		-- Ausbau: farbige Stufenkanten (jede zweite Reihe), Sonnensegel und Loge (nicht im Süden, dort steht die Tafel)
		for k = 1, n, 2 do
			Util.part(c, "RowTrim", CFrame.new(0, top + k * rr - 0.45, (k - 1) * rd - 0.1), V3(L - 0.4, 1, 0.4), if k % 4 == 1 then K.trim else K.banner)
		end
		if sd.name ~= "South" then
			local row = math.floor((D - 19 + 0.8) / rd) + 1
			for _, side in { -1, 1 } do
				sail(K, c, side * L / 4, 38, D, topN, top + row * rr)
			end
			box(K, c, D, topN + s.parapet + 0.45)
		end
		for _, side in { -1, 1 } do
			Util.part(c, "StandEnd", CFrame.new(side * (L / 2 + 0.75), (top + topN + s.parapet) / 2, D / 2), V3(1.5, topN + s.parapet - top, D), dark, {
				material = "WoodPlanks",
				shape = "Wedge",
			})
		end
	end
end

--- Vorlage eines Zuschauers: Model mit Rumpf und Kopf, Pivot am Sitz (Füsse unten, Blick lokal -Z).
local function template(cr: any): Model
	local tw, th, td = cr.torso[1], cr.torso[2], cr.torso[3]
	local hd = cr.head
	local model = Instance.new("Model")
	model.Name = "Spectator"
	model:SetAttribute("MeshSlot", "Spectator")
	local function add(name: string, cf: CFrame, size: Vector3)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Size = size
		p.CFrame = cf
		p.Parent = model
	end
	add("FanTorso", CFrame.new(0, th / 2, 0), V3(tw, th, td))
	add("FanHead", CFrame.new(0, th + hd / 2, 0), V3(hd, hd, hd))
	model.WorldPivot = CFrame.new()
	return model
end

--- Zuschauer auf allen Tribünen. Rückgabe: Anzahl Figuren.
function Stands.crowd(K: Util.Kit, ctx: Blocks.Ctx): number
	local cr = K.look.crowd
	local s = K.look.stands
	local st = K.a.stands
	local rd, rr = st.rowDepth, st.rowRise
	local rng = Util.rng(K.seed + 3)
	local se = s.seat
	local tw, th = cr.torso[1], cr.torso[2]
	local hd = cr.head
	local base = template(cr)
	local count = 0
	for _, sd in Stands.list(K) do
		local L, n = sd.length, sd.rows
		local xa = aisleXs(L, s.aisles[sd.name])
		local standCf = ctx.origin * sd.cf
		for k = 1, n do
			local ys = K.top + k * rr + se.height
			local zs = (k - 1) * rd + se.inset + se.depth / 2
			for _, sec in sections(L, xa, s.aisleWidth) do
				local x = sec[1] + cr.spacing / 2
				while x <= sec[2] - cr.spacing / 2 do
					if Util.next(rng) < cr.density and count < cr.max then
						count += 1
						local shirt: Color3 = Util.pick(rng, cr.shirts)
						local skin: Color3 = Util.pick(rng, cr.skins)
						local r = Util.next(rng)
						local F = CFrame.new(x, ys, zs) * CFrame.Angles(0, Util.range(rng, -0.3, 0.3), 0)
						local fig = base:Clone()
						local torso = fig:FindFirstChild("FanTorso") :: BasePart
						local head = fig:FindFirstChild("FanHead") :: BasePart
						-- rund jeder dritte trägt die Farben der Arena (aus r abgeleitet, kein neuer Zufalls-Zug)
						local team = (r * 7) % 1 < 0.36
						torso.Color = if team then (if sd.name == "West" then K.banner else K.trim) else shirt
						head.Color = skin
						fig:PivotTo(standCf * F)
						fig.Parent = ctx.parent
						ctx.counter.n += 2
						local fc = Blocks.sub(ctx, fig, sd.cf * F)
						if r < cr.armChance then
							local side = if Util.next(rng) < 0.5 then -1 else 1
							Util.part(fc, "FanArm", CFrame.new(side * (tw / 2 + 0.25), th + 0.6, 0), V3(0.5, 1.8, 0.5), skin)
						elseif r < cr.armChance + cr.hatChance then
							local hat: Color3 = Util.pick(rng, cr.shirts)
							Util.part(fc, "FanHat", CFrame.new(0, th + hd + 0.2, 0), V3(hd + 0.15, 0.4, hd + 0.15), hat)
						end
					end
					x += cr.spacing
				end
			end
		end
	end
	base:Destroy()
	return count
end

return Stands
