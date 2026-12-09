--!strict
--[[
	LobbyDetail/Tribune – Eier-Tribüne hinter der Platz-Hinterkante (09.12.2026, ersetzt die Tribüne mit Dach,
	Eier-Shop und VIP-Loge).

	Stufen-Tribüne wie ein Ausschnitt aus einem Amphitheater: 4 Stufen (= 4 Zeitalter, unten Trias, oben Eiszeit),
	alle Kanten Kreisbögen um Map.lobby.tribune.center (Bogen zur Platzmitte), die Seiten laufen strahlenförmig nach
	aussen, die Tribüne wird nach oben breiter. Je Stufe und Bogen-Stück: Stein-Block (Theme stone, von der
	Platz-Unterkante bis unter die Deckplatte), Deckplatte (Pflaster des Zeitalters) und Zierband an der
	Vorderkante in der Leitfarbe des Zeitalters der Stufe (Theme ageColor). Treppen in den beiden Gängen neben dem
	Spezial-Ei (auch vom Platz auf Stufe 1), Brüstungen an den Seiten mit Abdeckung, Pfosten mit Stufen-Schild
	(Name des Zeitalters), Rückwand mit Abdeckplatte, 4 Fahnen (Leitfarben), grosses Schild "Dino-Eier", unsichtbare
	Grenze über den Seiten. Die Eier baut LobbyDetail/EggDisplays (Station EggShop, LobbyDetail/Stations).
	Masse: Config/Map.luau lobby.tribune und eggs, Lage: Map.getLayout().tribune. Aussehen: Config/MapLook/Lobby.luau
	tribune. Python-Port: tools/mapview/detail_lobby.py (tribune).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look
local WHITE = Kit.WHITE

local Tribune = {}

local V3 = Vector3.new

--- Leitfarbe des Zeitalters einer Stufe (Theme ageColor, Ersatz Akzent).
function Tribune.ageColor(rc: Contracts.RegionCtx, ageId: string): Color3
	local theme = rc.config.getTheme(ageId)
	local value = theme and theme.ageColor
	return if typeof(value) == "Color3" then value else Look.colors.accent
end

function Tribune.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	local tr = cfg.lobby.tribune
	local T = rc.layout.tribune
	local lt = Look.tribune
	local col, mat = st.col, st.mat
	local ctx = Blocks.sub(rc.blocks, parent)
	local cx, cz = T.center.x, T.center.z
	local theta = T.halfAngle
	local n = math.max(1, math.floor(tr.segments))
	local floorY = -cfg.lobby.floorThickness
	local sideT, sideH = tr.side[1], tr.side[2]

	--- Rahmen auf dem Strahl `angle` im Abstand r, Höhe y: lokal -Z zeigt zur Bogen-Mitte, X entlang des Bogens.
	local function frame(angle: number, r: number, y: number): CFrame
		return CFrame.new(cx + math.sin(angle) * r, y, cz - math.cos(angle) * r) * CFrame.Angles(0, math.pi - angle, 0)
	end
	--- Bogen-Stück i (1..n) zwischen r0 und r1, Höhe y0..y1 (Länge = Sehne aussen + Überlappung).
	local function arcPiece(name: string, i: number, r0: number, r1: number, y0: number, y1: number, color: Color3, opts: Blocks.Opts): BasePart?
		if y1 - y0 <= 0.01 or r1 - r0 <= 0.01 then
			return nil
		end
		local a0 = -theta + (i - 1) * 2 * theta / n
		local a1 = a0 + 2 * theta / n
		local length = 2 * r1 * math.sin((a1 - a0) / 2) + 0.2
		return Blocks.part(ctx, name, frame((a0 + a1) / 2, (r0 + r1) / 2, (y0 + y1) / 2), V3(length, y1 - y0, r1 - r0), color, opts)
	end

	-- Stufen: Block, Deckplatte, Zierband
	local riser = col.stone:Lerp(WHITE, 0.08)
	local deckCol = col.plaza:Lerp(col.stone, 0.15)
	local deck, overhang = lt.deck, lt.deckOverhang
	local band = lt.band
	for k, tier in T.tiers do
		local age = cfg.ages[k]
		local ageCol = Tribune.ageColor(rc, if age then age.id else "")
		for i = 1, n do
			arcPiece("Tier" .. k, i, tier.front, tier.back, floorY, tier.top - deck, riser, Kit.solid(mat.stone))
			arcPiece("TierDeck" .. k, i, tier.front - overhang, tier.back, tier.top - deck, tier.top, deckCol, Kit.solid(mat.plaza, { shadow = false }))
			local yb = tier.top - band[2]
			arcPiece("TierBand" .. k, i, tier.front - band[3], tier.front, yb - band[1], yb, ageCol, Kit.deco(Enum.Material.SmoothPlastic))
		end
	end

	-- Treppen in den Gängen: je Stufe eine Treppe vor ihrer Vorderkante (auf der Stufe darunter bzw. dem Platz)
	local steps = math.max(1, math.floor(tr.rise + 0.5))
	local stepH = tr.rise / steps
	local sd = tr.stepDepth
	local stairCol = col.stone:Lerp(WHITE, 0.25)
	for k, tier in T.tiers do
		local base = tier.top - tr.rise
		for _, angle in T.aisles do
			for s = 1, steps do
				local r0 = tier.front - (steps - s + 1) * sd
				Blocks.part(
					ctx,
					"Stair" .. k,
					frame(angle, (r0 + tier.front) / 2, (base + base + s * stepH) / 2),
					V3(tr.stairWidth, s * stepH, tier.front - r0),
					stairCol,
					Kit.solid(mat.stone, { shadow = false })
				)
			end
		end
	end

	-- Seiten: Brüstung je Stufe (mit Abdeckung), Pfosten mit Stufen-Schild an der Vorder-Ecke, unsichtbare Grenze
	local capT, capO = lt.sideCap[1], lt.sideCap[2]
	local postW, postH = tr.post[1], tr.post[2]
	local ts = lt.tierSign
	local last = #T.tiers
	for _, dir in { -1, 1 } do
		local angle = dir * theta
		-- aussen = lokal -X · dir (Rahmen-X zeigt entlang wachsender Winkel nach innen für dir = 1)
		local function side(r: number, y: number, out: number): CFrame
			return frame(angle, r, y) * CFrame.new(-dir * out, 0, 0)
		end
		for k, tier in T.tiers do
			local r1 = if k == last then T.outer else tier.back
			local top = tier.top + sideH
			local rm, len = (tier.front + r1) / 2, r1 - tier.front
			Blocks.part(ctx, "TribuneSide", side(rm, (floorY + top) / 2, sideT / 2), V3(sideT, top - floorY, len), col.stone, Kit.solid(mat.stone))
			Blocks.part(ctx, "TribuneSideCap", side(rm, top + capT / 2, sideT / 2), V3(sideT + 2 * capO, capT, len + 2 * capO), col.cap, Kit.solid(mat.concrete, { shadow = false }))
			local ph = top + postH
			local post = side(tier.front + postW / 2, (floorY + ph) / 2, sideT / 2)
			Blocks.part(ctx, "TierPost", post, V3(postW, ph - floorY, postW), col.stoneDark, Kit.solid(mat.stone))
			local age = cfg.ages[k]
			local ageCol = Tribune.ageColor(rc, if age then age.id else "")
			local sign = Blocks.sign(
				ctx,
				"TierSign",
				side(tier.front - 0.15, top + postH / 2, sideT / 2),
				V3(ts[1], ts[2], 0.3),
				ageCol,
				{ Kit.line(if age then age.name else ("Stufe " .. k), WHITE, nil, "LuckiestGuy") },
				WHITE,
				30
			)
			Kit.decoSign(sign)
		end
		-- STUDIO-TEST: unsichtbare Grenze über den Seiten, niemand soll von der Tribüne springen.
		local r0 = T.tiers[1].front
		Blocks.part(
			ctx,
			"TribuneBoundary",
			side((r0 + T.outer) / 2, (T.top + tr.boundary) / 2, sideT / 2),
			V3(sideT, T.top + tr.boundary, T.outer - r0),
			col.stone,
			{ transparency = 1, shadow = false }
		)
	end

	-- Rückwand mit Abdeckplatte
	local wallTop = T.wallTop
	local wc = lt.wallCap
	for i = 1, n do
		arcPiece("BackWall", i, T.back, T.outer, floorY, wallTop, col.stone, Kit.solid(mat.stone))
		arcPiece("BackWallCap", i, T.back - wc[2], T.outer + wc[2], wallTop, wallTop + wc[1], col.cap, Kit.solid(mat.concrete, { shadow = false }))
	end

	-- Fahnen (Leitfarbe je Zeitalter) über den Gängen und Rändern der obersten Stufe, von links nach rechts
	local bn = lt.banner
	local cells = cfg.eggs.cells
	local cw = cfg.eggs.cellWidth
	local spots: { number } = {}
	local acc = -theta
	for _, cell in cells do
		local units = if cell == "aisle" then cw.aisle elseif cell == "margin" then cw.margin elseif cell == cfg.eggs.specialSlot then cw.special else cw.egg
		local width = units * T.unit
		if cell == "aisle" or cell == "margin" then
			table.insert(spots, acc + width / 2)
		end
		acc += width
	end
	local fabric = mat.fabric
	for i, angle in spots do
		local age = cfg.ages[((i - 1) % #cfg.ages) + 1]
		local y1 = wallTop - bn[3]
		local banner = Blocks.part(ctx, "Banner", frame(angle, T.back - 0.2, y1 - bn[2] / 2), V3(bn[1], bn[2], 0.3), Tribune.ageColor(rc, age.id), Kit.deco(fabric))
		Kit.slot(banner, "Banner")
	end

	-- Grosses Schild über der Rückwand (Mitte), Rückplatte, 2 Stützen
	local sg = lt.sign
	local rs = (T.back + T.outer) / 2
	local sy0 = wallTop + wc[1] + lt.signLift
	local sy = sy0 + sg[2] / 2
	for _, sx in { -1, 1 } do
		Blocks.part(ctx, "SignPost", frame(0, rs, (wallTop + wc[1] + sy) / 2) * CFrame.new(sx * (sg[1] / 2 - 6), 0, 0), V3(lt.signPost, sy - wallTop - wc[1], lt.signPost), col.metalDark, Kit.solid(mat.metal))
	end
	Blocks.part(ctx, "SignBack", frame(0, rs + 0.4, sy), V3(sg[1] + 2, sg[2] + 2, 0.6), col.metalDark, Kit.deco(mat.metal))
	local shopSign = Blocks.sign(
		ctx,
		"ShopSign",
		frame(0, rs - sg[3] / 2 + 0.2, sy),
		V3(sg[1], sg[2], sg[3]),
		cfg.stationColors.Shop,
		{ Kit.line(Look.text.shopSign, WHITE, nil, "LuckiestGuy") },
		WHITE,
		20
	)
	Kit.slot(shopSign, "TribuneSign")
end

return Tribune
