--!nonstrict
--[[
	Themen/ocean – Unterwasser-Park (21.12.2026, Wunsch des Nutzers): gleicher Grundriss und gleiche Stufen wie der
	Dino-Park (ParkController/Tycoon), aber als Riff am Meeresgrund im Stil der Unterwasserwelt.

	tycoon(k) -> Bau-Funktionen für Tycoon.luau (k = dessen Helfer), kulisse(k) -> Felswände, Riff, Wrack, Wasserspiegel.
	Pixel-Modelle: Shared/ParkPixelThemen/Meer ("M_…"). Terrain: ParkService/ThemaLand.
]]

local rgb = Color3.fromRGB
local ANG = CFrame.Angles
local rad = math.rad
local M = Enum.Material

local Theme = {}

--- Farben für die gemeinsamen Bau-Funktionen (Steg, Steine): Treibholz, Perlen, Koralle.
Theme.colors = {
	wood = rgb(214, 152, 118), woodLight = rgb(238, 184, 146), woodDark = rgb(150, 92, 84), rope = rgb(252, 246, 236),
	trunk = rgb(224, 110, 130), rock = rgb(126, 132, 158), rockDark = rgb(92, 98, 128),
	lily = rgb(64, 190, 170), lotus = rgb(255, 150, 190), steelDark = rgb(206, 158, 62), flag = rgb(255, 142, 170),
	foam = rgb(214, 250, 255),
}

local GOLD, PEARL, CORAL, TEAL, NAVY = rgb(246, 190, 70), rgb(255, 248, 240), rgb(240, 110, 124), rgb(34, 176, 190), rgb(18, 62, 104)
local LAVA, LAVA_L, LAVA_D = rgb(255, 122, 28), rgb(255, 186, 60), rgb(224, 70, 20)
local GLOW, GLOW_L, GLOW_D = rgb(60, 214, 255), rgb(170, 246, 255), rgb(38, 150, 232)
local EEL = rgb(150, 255, 236)
-- Leuchtende Flächen: satte Farben, sonst wird Neon in grossen Flächen weiss
local POOL = { rgb(22, 128, 206), rgb(16, 104, 188), rgb(30, 152, 220), rgb(56, 186, 236) }
local LAVA_POOL = { rgb(236, 84, 18), rgb(214, 56, 14), rgb(244, 112, 24), rgb(250, 148, 40) }
local CORALS = { "Rot", "Gelb", "Violett", "Pink", "Blau", "Orange" }

function Theme.tycoon(k)
	local lite, T, C, W, WP, WL, BL, GATE = k.lite, k.T, k.C, k.W, k.WP, k.WL, k.BL, k.GATE
	local part, cyl, beam, sign, emitter, light, pick = k.part, k.cyl, k.beam, k.sign, k.emitter, k.light, k.pick
	local themed, mover, anim = k.themed, k.mover, k.anim
	local self = { lakeTitle = "BLUE HOLE", dryLake = true }

	local function neonFlicker(m: Model)
		if not lite then
			for _, bp in m:GetChildren() do
				if bp:IsA("BasePart") and bp.Material == M.Neon then
					table.insert(anim.wires, { part = bp, dim = 0 })
				end
			end
		end
	end
	local function glowAt(p, x: number, y: number, z: number, color: Color3, range: number, bright: number)
		light(part(p, Vector3.new(0.5, 0.5, 0.5), W(x, y, z), color, M.Neon, { name = "GlowCore", transparency = 1 }), color, range, bright)
	end
	local function lantern(p, x: number, z: number, yaw: number, scale: number?)
		themed(p, "M_Laterne", W(x, -0.1, z) * ANG(0, yaw, 0), scale or 1.25, { collide = true })
		if not lite then
			glowAt(p, x, 5.4 * (scale or 1.25), z, rgb(150, 236, 255), 16, 0.6)
		end
	end
	--- Blasen, die aus dem Boden steigen.
	local function bubbles(p, x: number, y: number, z: number, rate: number, size: number, wide: number?)
		local s = part(p, Vector3.new(wide or 1, 0.4, wide or 1), W(x, y, z), C.foam, M.SmoothPlastic, { name = "BubbleSource", transparency = 1 })
		emitter(s, {
			Texture = k.BUBBLE, Rate = if lite then rate * 0.5 else rate, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(5, 8),
			SpreadAngle = Vector2.new(7, 7), Size = NumberSequence.new(size * 0.6, size * 1.4), Color = ColorSequence.new(rgb(255, 255, 255)), LightEmission = 0.5,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		})
	end
	--- Leuchtende Fläche aus breiten Quader-Reihen (Pixel-Rand). edge(winkel) = Radius.
	local function pool(p, cx: number, cz: number, r: number, y: number, step: number, colors: { Color3 }, name: string, edge: ((number) -> number)?)
		local rng = Random.new(math.floor(cx * 3 + cz * 7))
		local z = -r * 1.3
		while z <= r * 1.3 do
			-- Breite dieser Reihe: vom Rand her nach innen suchen
			local function side(s: number): number?
				for i = 0, 40 do
					local x = r * 1.35 * (1 - i / 40)
					local e = if edge then edge(math.atan2(z, s * x)) else r
					if x * x + z * z <= e * e then
						return x
					end
				end
				return nil
			end
			local a, b = side(-1), side(1)
			if a and b and a + b > 1 then
				local x0, x1 = -a, b
				local cut = x0 + (x1 - x0) * rng:NextNumber(0.3, 0.7)
				local c1 = rng:NextInteger(1, #colors)
				part(p, Vector3.new(cut - x0, 0.5, step), W(cx + (x0 + cut) / 2, y - 0.25, cz + z), colors[c1], M.Neon, { name = name, transparency = 0.08 })
				part(p, Vector3.new(x1 - cut, 0.5, step), W(cx + (x1 + cut) / 2, y - 0.25, cz + z), colors[c1 % #colors + 1], M.Neon, { name = name, transparency = 0.08 })
			end
			z += step
		end
	end

	---------------------------------------------------------------------------
	-- Gehege
	---------------------------------------------------------------------------

	--- 1 Muschel-Pfosten mit Perlenketten.
	local function shells(p, x0, x1, z0, z1)
		k.sides(x0, x1, z0, z1, function(a, b, inward)
			local list = k.points(a, b, 8)
			local yaw = math.atan2(-inward.X, -inward.Y)
			local prev: Vector3? = nil
			for i, q in list do
				themed(p, "M_Muschelpfosten", W(q.X, -0.2, q.Y) * ANG(0, yaw, 0), 1.05 + (i % 3) * 0.08, { collide = true, shadow = 1.2 })
				local top = WP(q.X, 2.6, q.Y)
				if prev then
					local n = if lite then 3 else 5
					for j = 1, n do
						local t = j / (n + 1)
						local s = 0.62 + (1 - math.abs(t * 2 - 1)) * 0.28
						local at = prev:Lerp(top, t) - Vector3.new(0, (1 - (t * 2 - 1) ^ 2) * 1.1, 0)
						part(p, Vector3.new(s, s, s), CFrame.new(at) * ANG(0, j, 0), if j % 2 == 0 then rgb(255, 224, 234) else PEARL, M.SmoothPlastic, { name = "Pearl" })
					end
				end
				prev = top
			end
		end)
		themed(p, "M_Muscheltor", W(0, -0.2, z1), 1.05)
		sign(p, W(0, 11.2, z1 + 0.4), Vector3.new(9.5, 2.2, 0.9), "OCEAN PARK", nil, NAVY, rgb(255, 226, 150), M.SmoothPlastic)
	end

	--- 2 Korallenzaun in Rosa, Orange und Violett.
	local function coral(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE, function(cf, stretch, len)
			themed(p, "M_Korallenzaun", cf, 1, { stretch = stretch, solid = 1e9, shadow = 4 })
			part(p, Vector3.new(len, 5.6, 1), cf * CFrame.new(0, 2.8, 0), PEARL, M.SmoothPlastic, { name = "Collider", transparency = 1, collide = true })
		end, function(cf)
			themed(p, "M_Korallenpfosten", cf, 1, { collide = true })
		end)
		themed(p, "M_Korallentor", W(0, -0.2, z1), 1.08)
		sign(p, W(0, 11.6, z1 + 0.6), Vector3.new(11, 2.4, 1.4), "OCEAN PARK", nil, NAVY, rgb(255, 226, 150), M.SmoothPlastic)
	end

	--- 3 Versunkene Ruinenmauer mit Algen und Säulen.
	local function ruins(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE + 4, function(cf, stretch)
			themed(p, "M_Ruinenmauer", cf, 1, { stretch = stretch })
		end, function(cf, main)
			if main or not lite then
				themed(p, "M_Ruinenpfeiler", cf, if main then 1.05 else 0.86)
			end
		end)
		themed(p, "M_Ruinentor", W(0, -0.2, z1), 1.05)
		sign(p, W(0, 16.6, z1 + 0.6), Vector3.new(16, 3, 2.8), "OCEAN PARK", nil, NAVY, rgb(255, 226, 150), M.SmoothPlastic)
		for _, sx in { -1, 1 } do
			lantern(p, sx * 9.4, z1 + 5.5, 0)
		end
	end

	--- 4 Zitteraal-Zaun: Aale zwischen dunklen Masten, springende Funken.
	local function eels(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE + 5, function(cf, stretch, len, i)
			neonFlicker(themed(p, "M_Aalmauer", cf, 1, { stretch = stretch, solid = 1e9 }))
			part(p, Vector3.new(len, 11, 1.2), cf * CFrame.new(0, 5.5, 0), NAVY, M.SmoothPlastic, { name = "Collider", transparency = 1, collide = true })
			local arc = part(p, Vector3.new(len, 0.24, 0.24), cf * CFrame.new(0, 11.4, 0), EEL, M.Neon, { name = "Wire" })
			table.insert(anim.wires, { part = arc, dim = 0 })
			if i % 2 == 1 and not lite then
				local arc2 = part(p, Vector3.new(len, 0.18, 0.18), cf * CFrame.new(0, 8.6, 0) * ANG(0, 0, rad(2)), EEL, M.Neon, { name = "Wire" })
				table.insert(anim.wires, { part = arc2, dim = 0 })
			end
		end, function(cf, main)
			neonFlicker(themed(p, "M_Aalpfosten", cf, if main then 1.15 else 0.95))
		end)
		for _, sx in { -1, 1 } do
			neonFlicker(themed(p, "M_Aaltorturm", W(sx * (GATE + 5), -0.2, z1), 1))
			glowAt(p, sx * (GATE + 5), 24, z1, EEL, 26, 0.8)
		end
		themed(p, "M_Aaltorbalken", W(0, 14.2, z1), 1)
		sign(p, W(0, 19.6, z1), Vector3.new(20, 4.2, 2.4), "OCEAN PARK", "Feel the current", NAVY, EEL, M.SmoothPlastic)
	end

	--- 5 Muschel-Festung: Koralle, Gold und Perlen, türkise Kuppeln, Hai-Maul als Tor.
	local function castle(p, x0, x1, z0, z1)
		local count = 0
		k.wallRuns(x0, x1, z0, z1, GATE + 6, function(cf, stretch, _, i)
			count += 1
			themed(p, if i % 2 == 1 then "M_Burg_Mauer_A" else "M_Burg_Mauer_B", cf, 1, { stretch = stretch })
			if i % 2 == 1 then
				themed(p, "M_Burg_Banner", cf * CFrame.new(0, 4.4, 3.4), 1, { soft = true })
			end
			if count % 3 == 1 then
				light(part(p, Vector3.new(2, 0.4, 0.4), cf * CFrame.new(0, 0.35, -3.6), GLOW, M.Neon, { name = "Glow" }), GLOW, 18, 0.8)
			end
		end, function() end)
		local function tower(x: number, z: number, scale: number, phase: number)
			themed(p, "M_Burg_Turm", W(x, -0.2, z), scale)
			if not lite then
				k.beacon(p, W(x, 33 * scale, z), 1.8 * scale, rgb(200, 250, 255), 70, 26, 1.8, phase)
			end
		end
		tower(x0, z0, 0.95, 0)
		tower(x1, z0, 0.95, 1.6)
		tower(x0, z1, 0.95, 3.1)
		tower(x1, z1, 0.95, 4.7)
		tower((x0 + x1) / 2, z0, 1.05, 2.2)
		tower(x0, (z0 + z1) / 2, 0.95, 5.5)
		tower(x1, (z0 + z1) / 2, 0.95, 0.8)
		for _, sx in { -1, 1 } do
			tower(sx * (GATE + 14), z1, 1.05, if sx < 0 then 1.1 else 4.2)
			lantern(p, sx * (GATE + 4), z1 + 15, 0, 1.6)
		end
		themed(p, "M_Haitor", W(0, -0.2, z1), 1.06)
		sign(p, W(0, 35.4, z1 + 2), Vector3.new(19, 4, 1.2), "SHELL FORTRESS", "Ocean Park", NAVY, rgb(255, 226, 150), M.SmoothPlastic)
		for _, sx in { -7, 7 } do
			part(p, Vector3.new(0.6, 4, 0.6), W(sx, 32.4, z1 + 2), GOLD, M.SmoothPlastic, { name = "SignPost" })
		end
		glowAt(p, 0, 7, z1 + 2, rgb(255, 120, 120), 20, 0.6)
	end
	self.fence = { shells, coral, ruins, eels, castle }

	---------------------------------------------------------------------------
	-- Korallen, Felsen, versunkene Stadt
	---------------------------------------------------------------------------

	local function rockAt(p, x: number, z: number, scale: number, yaw: number, top: string)
		themed(p, "M_Fels" .. top, W(x, -0.3 * scale, z) * ANG(0, yaw, 0), scale, { solid = 1.5, shadow = 4 })
	end
	local function coralAt(p, x: number, z: number, scale: number, yaw: number, r: number)
		local color = pick(CORALS, (r * 7.3) % 1)
		local kind = if r < 0.42 then "M_Koralle_" elseif r < 0.72 then "M_Hirnkoralle_" else "M_Tischkoralle_"
		themed(p, kind .. color, W(x, -0.2, z) * ANG(0, yaw, 0), scale * (if r < 0.42 then 0.95 else 1.1), { solid = 1.2, shadow = 1.4 })
	end
	local function glowPlant(p, x: number, z: number, scale: number, yaw: number, r: number)
		themed(p, "M_Leuchtpflanze_" .. pick({ "Blau", "Pink", "Gruen" }, r), W(x, -0.2, z) * ANG(0, yaw, 0), scale, { soft = true })
	end
	local function gems(p, name: string, x: number, z: number, scale: number, yaw: number)
		themed(p, name, W(x, -0.2, z) * ANG(0, yaw, 0), scale, { solid = 3, shadow = 3 })
	end
	local function kelp(p, x: number, z: number, s: number, yaw: number, n: number)
		for i = 1, n do
			local a = yaw + i * 2.1
			themed(p, "M_Seetang", W(x + math.cos(a) * 2.8 * s, -0.3, z + math.sin(a) * 2.8 * s) * ANG(0, a, 0), (0.7 + 0.16 * i) * s, { collide = true, shadow = 1.5 })
		end
	end
	--- Grosses Stück an der Stelle eines Baums (deep = in der leuchtenden Tiefsee).
	local function treeAt(p, x: number, z: number, s: number, yaw: number, r: number, deep: boolean)
		if deep then
			themed(p, "M_Leuchtbaum", W(x, -0.2, z) * ANG(0, yaw, 0), 1.05 * s, { solid = 3, shadow = 4 })
		else
			themed(p, "M_Korallenbaum_" .. pick(CORALS, r), W(x, -0.2, z) * ANG(0, yaw, 0), 0.92 * s, { solid = 3, shadow = 4 })
		end
	end

	--- Ein Bogen wird zum Tempel (der grösste der Liste).
	local templeAt = nil
	for _, d in T.getDecor() do
		if d.kind == "arch" and (templeAt == nil or d.size > templeAt.size) then
			templeAt = d
		end
	end

	function self.decor(p, d, deep: boolean, stage: number)
		local x, z, s, yaw = d.x, d.z, d.size, d.yaw
		local kind = d.kind
		if kind == "tree" then
			if not deep and d.tint > 0.72 then
				kelp(p, x, z, s, yaw, if lite then 2 else 3)
			else
				treeAt(p, x, z, s, yaw, d.tint / 0.72 % 1, deep)
			end
		elseif kind == "pine" then
			if deep then
				treeAt(p, x, z, s, yaw, d.tint, true)
			else
				kelp(p, x, z, s, yaw, if lite then 2 else 3)
			end
		elseif kind == "bush" then
			if deep then
				glowPlant(p, x, z, 1.05 * s, yaw, d.tint)
			else
				coralAt(p, x, z, 1.05 * s, yaw, d.tint)
			end
		elseif kind == "flowers" then
			if deep then
				glowPlant(p, x, z, 0.6 * s, yaw, d.tint)
			else
				themed(p, "M_Anemone_" .. pick({ "Pink", "Orange", "Violett" }, d.tint), W(x, -0.15, z) * ANG(0, yaw, 0), 0.9 * s, { soft = true, shadow = 2 })
			end
		elseif kind == "tuft" then
			themed(p, if deep then "M_Seegras_Leucht" else "M_Seegras_" .. pick({ "1", "2", "3" }, d.tint), W(x, -0.15, z) * ANG(0, yaw, 0), 0.95 * s, { soft = true, shadow = 1e9 })
		elseif kind == "meat" then
			k.meat(p, d)
		elseif kind == "rock" then
			rockAt(p, x, z, 0.62 * s, yaw, if deep then "_Leucht" elseif d.tint > 0.45 then "_Algen" else "")
		elseif kind == "formation" then
			-- Stufe 1 Riffsteine, 2 Säulen, 3 Schätze und Kristalle
			local rng = Random.new(math.floor(x * 5 + z * 11))
			local top = if deep then "_Leucht" else "_Algen"
			rockAt(p, x, z, 1.0 * s, yaw, top)
			for i = 1, 2 do
				local a = yaw + i * 2.4 + rng:NextNumber(-0.3, 0.3)
				local r = rng:NextNumber(3.8, 5) * s
				rockAt(p, x + math.cos(a) * r, z + math.sin(a) * r, rng:NextNumber(0.4, 0.6) * s, a, if i == 1 then top else "")
			end
			local function around(a: number, r: number): (number, number)
				return x + math.cos(yaw + a) * r * s, z + math.sin(yaw + a) * r * s
			end
			local cx, cz = around(0, 4)
			coralAt(p, cx, cz, 0.8 * s, yaw, d.tint)
			if stage >= 2 then
				local ax, az = around(1.2, 5)
				themed(p, "M_Saeule", W(ax, -0.2, az) * ANG(0, yaw, 0), 0.62 * s)
				local bx, bz = around(3.6, 5.4)
				themed(p, "M_Saeule_Kaputt", W(bx, -0.2, bz) * ANG(0, yaw + 1, 0), 0.62 * s)
			end
			if stage >= 3 then
				local ax, az = around(4.9, 4.8)
				if d.tint > 0.5 then
					themed(p, "M_Truhe", W(ax, -0.1, az) * ANG(0, yaw + 2, 0), 0.9 * s)
				else
					themed(p, "M_Muschel", W(ax, -0.1, az) * ANG(0, yaw + 2, 0), 0.95 * s)
				end
				gems(p, if d.tint > 0.6 then "M_Kristalle_Leuchtend" else "M_Kristalle_Blau", x - math.cos(yaw) * 1.4 * s, z - math.sin(yaw) * 1.4 * s, 0.95 * s, yaw + 0.6)
				if not lite then
					glowAt(p, x, 4 * s, z, GLOW, 14, 0.7)
				end
			end
		elseif kind == "arch" then
			if d == templeAt then
				themed(p, "M_Tempel", W(x, -0.2, z) * ANG(0, yaw, 0), 0.98 * s)
				glowAt(p, x, 6 * s, z, rgb(150, 236, 255), 20, 0.8)
			else
				themed(p, "M_Bogen", W(x, -0.2, z) * ANG(0, yaw, 0), s, { solid = 3 })
			end
		end
	end

	---------------------------------------------------------------------------
	-- Seen: Korallen-Krater, in der Tiefsee Leuchtseen
	---------------------------------------------------------------------------

	function self.lake(p, l, deep: boolean)
		local rng = Random.new(math.floor(l.x * 7 + l.z))
		local n = 6 + math.floor(l.r / 3)
		for i = 1, n do
			local a = i / n * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local rr = T.lakeEdge(l, a) + rng:NextNumber(1, 3)
			local x, z = l.x + math.cos(a) * rr, l.z + math.sin(a) * rr
			if i % 3 == 0 then
				rockAt(p, x, z, rng:NextNumber(0.3, 0.5), a, if deep then "_Leucht" else "_Algen")
			elseif deep then
				glowPlant(p, x, z, rng:NextNumber(0.5, 0.8), a, rng:NextNumber())
			else
				coralAt(p, x, z, rng:NextNumber(0.55, 0.85), a, rng:NextNumber())
			end
		end
		if deep then
			pool(p, l.x, l.z, l.r, -0.3, 3, POOL, "GlowPool", function(a)
				return T.lakeEdge(l, a) + 0.5
			end)
			glowAt(p, l.x, 3, l.z, GLOW, 20, 1)
		else
			k.ripples(p, l.x, l.z, l.r * 0.85, 4 + math.floor(l.r / 5))
			bubbles(p, l.x, WL, l.z, 3, 0.7, l.r * 0.6)
		end
	end

	--- Blaues Loch: Korallenkranz, Tauchboot schaukelt darin, Blasen.
	function self.bigLake(p)
		local at = W(BL.x - 9, k.BW - 1.6, BL.z - 6) * ANG(0, rad(35), 0)
		local boat = themed(p, "M_UBoot", at, 1.25)
		mover(boat, at, 14, function(t)
			return at * CFrame.new(0, math.sin(t * 0.9) * 0.35, 0) * ANG(math.sin(t * 0.7) * 0.03, math.sin(t * 0.22) * 0.12, math.cos(t * 0.8) * 0.03)
		end)
		bubbles(p, BL.x - 9, k.BW, BL.z - 6, 5, 0.8, 4)
		bubbles(p, BL.x + 12, k.BW, BL.z + 10, 4, 0.7, 6)
		local rng = Random.new(77)
		for i = 1, 16 do
			local a = i / 16 * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			if k.awayFromDock(a, 0.4) then
				local x, z = k.lakePoint(a, rng:NextNumber(3, 9))
				if i % 4 == 0 then
					rockAt(p, x, z, rng:NextNumber(0.5, 0.9), a, "_Algen")
				elseif i % 4 == 2 then
					themed(p, "M_Seetang", W(x, -0.6, z) * ANG(0, a, 0), rng:NextNumber(0.5, 0.75), { collide = true })
				else
					coralAt(p, x, z, rng:NextNumber(0.8, 1.2), a, rng:NextNumber())
				end
			end
		end
		for i = 1, 4 do
			local x, z = k.lakePoint(k.dockAngle + 0.3 + i * 1.15, 10)
			lantern(p, x, z, i)
		end
	end

	---------------------------------------------------------------------------
	-- Vulkanquelle (Wasser-Strang)
	---------------------------------------------------------------------------

	function self.water(p, stage: number, wz)
		local cx, cz, r = wz.x, wz.z, wz.r
		local rng = Random.new(31 + stage)
		local hot = stage >= 3
		local function rim(i: number, n: number, off: number): (number, number, number)
			local a = i / n * math.pi * 2 + 0.3
			return cx + math.cos(a) * (r + off), cz + math.sin(a) * (r + off), a
		end
		for i = 1, 5 + stage * 2 do
			local x, z, a = rim(i, 5 + stage * 2, rng:NextNumber(3.5, 5.5))
			rockAt(p, x, z, rng:NextNumber(0.35, 0.62), a, if hot or i % 2 == 0 then "" else "_Algen")
		end
		if not hot then
			k.ripples(p, cx, cz, r, 6)
			bubbles(p, cx, WL, cz, 8, 0.9, r * 0.8)
			themed(p, "M_Schlot", W(cx, WL - 2.6, cz), 0.7)
		end
		-- Rauchende Schlote am Rand
		for i = 1, stage do
			local x, z, a = rim(i * 2.3, 7, 8)
			if x > wz.bx0 + 5 and z > wz.bz0 + 5 and not (wz.cliff and (Vector2.new(x, z) - wz.cliff).Magnitude < 21) then
				themed(p, "M_Schlot", W(x, -0.2, z) * ANG(0, a, 0), 0.75 + (i % 3) * 0.2)
				bubbles(p, x, 6, z, 4, 0.8)
			end
		end
		if stage >= 2 then
			for i = 1, 4 + stage * 2 do
				local x, z, a = rim(i + 0.5, 4 + stage * 2, rng:NextNumber(5, 7.5))
				themed(p, "M_Anemone_" .. pick({ "Orange", "Pink", "Violett" }, rng:NextNumber()), W(x, -0.15, z) * ANG(0, a, 0), rng:NextNumber(0.75, 1.15), { soft = true })
			end
			lantern(p, cx + r + 8, cz + r * 0.5, 0)
		end
		if hot then
			-- Lavabecken mit Steg
			pool(p, cx, cz, r + 0.8, WL + 0.15, 2.4, LAVA_POOL, "Lava")
			glowAt(p, cx, 5, cz, LAVA, r * 2.2, 1.6)
			bubbles(p, cx, WL + 0.3, cz, 6, 0.9, r)
			for i = 1, 5 + stage do
				local a, rr = i * 2.4, r * rng:NextNumber(0.25, 0.8)
				local crust = part(p, Vector3.new(rng:NextNumber(1.6, 3.4), 0.35, rng:NextNumber(1.4, 2.6)), W(cx + math.cos(a) * rr, WL + 0.3, cz + math.sin(a) * rr), rgb(66, 46, 58), M.SmoothPlastic, { name = "Crust" })
				table.insert(anim.foam, { part = crust, base = crust.CFrame, phase = a })
			end
			local inward = Vector2.new(1, 0.35).Unit
			local wc = Vector2.new(cx, cz)
			local start, stop = wc + inward * (r + 4), wc + inward * (r * 0.4)
			local side = Vector2.new(-inward.Y, inward.X)
			for i = 0, 10 do
				local q = start:Lerp(stop, i / 10)
				beam(p, WP(q.X - side.X * 2, 0.3, q.Y - side.Y * 2), WP(q.X + side.X * 2, 0.3, q.Y + side.Y * 2), r * 0.06 + 0.6, 0.35, if i % 2 == 0 then rgb(228, 214, 182) else rgb(206, 190, 160), M.SmoothPlastic, { name = "Plank", shadow = true, collide = true })
				if i % 3 == 0 then
					for _, sd in { -1, 1 } do
						local pp = q + side * sd * 2.1
						part(p, Vector3.new(0.7, 6, 0.7), W(pp.X, -0.8, pp.Y), rgb(176, 160, 134), M.SmoothPlastic, { name = "DockPost" })
						part(p, Vector3.new(0.9, 0.4, 0.9), W(pp.X, 2.3, pp.Y), GOLD, M.SmoothPlastic, { name = "PostCap" })
					end
				end
			end
		end
		local cl = wz.cliff
		if stage >= 4 and cl then
			themed(p, "M_Vulkan", W(cl.X, -0.4, cl.Y) * ANG(0, rad(45), 0), 0.98, { solid = 10 })
			local crater = part(p, Vector3.new(4, 1, 4), W(cl.X, 26, cl.Y), LAVA, M.Neon, { name = "Crater", transparency = 0.1 })
			light(crater, LAVA, 34, 1.6)
			emitter(crater, {
				Texture = k.SMOKE, Rate = if lite then 4 else 9, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(12, 12),
				Size = NumberSequence.new(4, 15), Transparency = NumberSequence.new(0.35, 1), Color = ColorSequence.new(rgb(70, 110, 140), rgb(40, 90, 130)), LightEmission = 0,
			})
			bubbles(p, cl.X, 27, cl.Y, 8, 1.2, 5)
			-- Lava-Brocken gleiten den Hang hinunter ins Becken
			local at0 = W(cl.X, 0, cl.Y) * ANG(0, rad(45), 0)
			for i = 1, if lite then 4 else 9 do
				local m = Instance.new("Model")
				m.Name = "LavaFluss"
				m.Parent = p
				local blob = part(m, Vector3.new(1.5, 0.8, 1.5), at0, LAVA_L, M.Neon, { name = "LavaBlob" })
				local off = (i % 3 - 1) * 1.6
				mover(m, blob.CFrame, 4, function(t)
					local u = (t * 0.12 + i * 0.111) % 1
					return at0 * CFrame.new(off, 24 * (1 - u) ^ 1.25 + WL + 0.6, 5.5 + u * 10.5) * ANG(t + i, 0, 0)
				end)
			end
		end
		if stage >= 5 and cl then
			-- Vulkan-Paradies: Koralleninseln im Glutbecken, Leuchtpflanzen, Funken
			for i, off in { Vector2.new(-0.36, 0.3), Vector2.new(0.24, -0.38) } do
				local ix, iz2 = cx + off.X * r, cz + off.Y * r
				cyl(p, 4.6 + i * 0.6, 1.6, W(ix, WL, iz2), rgb(84, 70, 92), M.SmoothPlastic, { name = "Island", collide = true })
				cyl(p, 3.9 + i * 0.6, 0.6, W(ix, WL + 1, iz2), rgb(240, 222, 180), M.SmoothPlastic, { name = "IslandSand", collide = true })
				themed(p, if i == 1 then "M_Korallenbaum_Orange" else "M_Korallenbaum_Pink", W(ix, WL + 1.2, iz2), 0.62)
			end
			for i = 1, 6 do
				local x, z, a = rim(i, 6, 9.5)
				if (Vector2.new(x, z) - cl).Magnitude > 21 then
					glowPlant(p, x, z, 0.9, a, 0.5)
				end
			end
			local sparks = part(p, Vector3.new(r * 1.6, 1, r * 1.6), W(cx, 2, cz), LAVA, M.SmoothPlastic, { name = "Sparks", transparency = 1 })
			emitter(sparks, {
				Texture = k.SPARKLE, Rate = 8, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(40, 40),
				Size = NumberSequence.new(0.6, 0), LightEmission = 1, Color = ColorSequence.new(LAVA_L, LAVA),
			})
		end
	end

	---------------------------------------------------------------------------
	-- Leuchtende Tiefsee (Eis-Strang)
	---------------------------------------------------------------------------

	local function jelly(p, at: CFrame, scale: number, i: number, reach: number)
		local m = themed(p, "M_Qualle_" .. pick({ "Blau", "Pink", "Violett" }, i * 0.37 % 1), at, scale, { soft = true, shadow = 1e9 })
		local ph = i * 1.9
		mover(m, at, 9, function(t)
			return at + Vector3.new(math.sin(t * 0.14 + ph) * reach, math.sin(t * 0.65 + ph) * 2, math.cos(t * 0.11 + ph) * reach)
		end)
	end

	function self.ice(p, stage: number, iz, state)
		local rng = Random.new(900 + stage)
		local w, d = iz.x1 - iz.x0, iz.z1 - iz.z0
		local clear = if stage >= 5 then 34 elseif stage >= 3 then 13 + stage * 4 else 0
		local function free(x: number, z: number, m: number): boolean
			if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + m) ^ 2 then
				return false
			end
			if T.snowMask(iz, x, z) > 0.92 then
				return false
			end
			for _, l in T.getLakes() do
				if l.level <= state.area and (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r * 1.25 + m) ^ 2 then
					return false
				end
			end
			return clear == 0 or (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 > (clear + m) ^ 2
		end
		local function scatter(count: number, margin: number, fn)
			for i = 1, count do
				local x, z = rng:NextNumber(iz.x0 + 6, iz.x1 - 6), rng:NextNumber(iz.z0 + 6, iz.z1 - 6)
				if i % 3 == 0 then
					x = iz.x1 - rng:NextNumber(5, 10)
				elseif i % 3 == 1 then
					z = iz.z0 + rng:NextNumber(5, 10)
				end
				if free(x, z, margin) then
					fn(i, x, z)
				end
			end
		end
		scatter((if stage >= 4 then 8 else 2) + stage * 3, 5, function(_, x, z)
			treeAt(p, x, z, rng:NextNumber(0.7, 1.35), rng:NextNumber(0, 6), 0, true)
		end)
		scatter(8 + stage * 4, 3, function(i, x, z)
			if i % 4 == 0 then
				rockAt(p, x, z, rng:NextNumber(0.5, 0.95), rng:NextNumber(0, 6), "_Leucht")
			elseif i % 4 == 1 then
				gems(p, if i % 8 == 1 then "M_Kristalle_Leuchtend" else "M_Kristalle_Blau", x, z, rng:NextNumber(0.5, 0.8 + stage * 0.08), rng:NextNumber(0, 6))
			else
				glowPlant(p, x, z, rng:NextNumber(0.7, 1.2), rng:NextNumber(0, 6), rng:NextNumber())
			end
		end)
		local sx, sz = iz.x0 + 3, iz.z1 - 3
		part(p, Vector3.new(0.6, 5, 0.6), W(sx, 2.2, sz), NAVY, M.SmoothPlastic, { name = "SignPost" })
		sign(p, W(sx, 4.4, sz) * ANG(0, rad(-45), 0), Vector3.new(6.4, 1.8, 0.3), "DEEP SEA", nil, NAVY, GLOW_L, M.SmoothPlastic)
		if iz.lakeR > 0 then
			local lx, lz, lr = iz.lakeX, iz.lakeZ, iz.lakeR
			pool(p, lx, lz, lr, 0.12, if lite then 4 else 3, POOL, "GlowPool")
			glowAt(p, lx, 4, lz, GLOW, lr * 2.4, 1.3)
			for i = 1, 5 + stage do
				local a = i / (5 + stage) * math.pi * 2 + 0.4
				local x, z = lx + math.cos(a) * (lr + 4), lz + math.sin(a) * (lr + 4)
				if (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 > clear ^ 2 and x < iz.x1 - 3 and z > iz.z0 + 3 then
					if i % 2 == 0 then
						glowPlant(p, x, z, rng:NextNumber(0.7, 1), a, rng:NextNumber())
					else
						gems(p, "M_Kristalle_Blau", x, z, rng:NextNumber(0.5, 0.85), a)
					end
				end
			end
		end
		local inward = ANG(0, rad(-45), 0) -- Front zur Park-Mitte (-X, +Z)
		if stage == 3 or stage == 4 then
			themed(p, "M_Tiefseehoehle", W(iz.caveX - 3, -0.3, iz.caveZ + 3) * inward, 0.95 + (stage - 3) * 0.2)
			glowAt(p, iz.caveX - 4, 3.5, iz.caveZ + 4, GLOW, 22, 2)
		elseif stage >= 5 then
			themed(p, "M_Anglerhoehle", W(iz.x1 - 21, -0.2, iz.z0 + 21) * inward, 0.98)
			glowAt(p, iz.x1 - 26, 7, iz.z0 + 26, GLOW, 30, 1.8)
		end
		-- Leuchtquallen über der Ecke
		for i = 1, if lite then math.ceil(stage / 2) else stage + 1 do
			jelly(p, W(rng:NextNumber(iz.x0 + 10, iz.x1 - 10), rng:NextNumber(16, 30), rng:NextNumber(iz.z0 + 10, iz.z1 - 10)), rng:NextNumber(0.9, 1.6), i, 5)
		end
		local plankton = part(p, Vector3.new(w, 1, d), W((iz.x0 + iz.x1) / 2, 3, (iz.z0 + iz.z1) / 2), GLOW, M.SmoothPlastic, { name = "Plankton", transparency = 1 })
		emitter(plankton, {
			Texture = k.SPARKLE, Rate = (if lite then 4 else 8) + stage * 3, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(40, 40),
			Size = NumberSequence.new(0.45, 0.1), Color = ColorSequence.new(GLOW_L, GLOW), LightEmission = 1, Transparency = NumberSequence.new(0.1, 0.9),
		})
	end

	---------------------------------------------------------------------------
	-- Rand der Fläche, Vorplatz, Leben
	---------------------------------------------------------------------------

	function self.bounds(p, state)
		local x0, x1, z0, z1 = T.rect(state.area)
		for _, e in { { Vector2.new(x0, z0), Vector2.new(x1, z0) }, { Vector2.new(x0, z0), Vector2.new(x0, z1) }, { Vector2.new(x1, z0), Vector2.new(x1, z1) } } do
			local list = k.points(e[1], e[2], 4)
			for i = 1, #list - 1 do
				beam(p, WP(list[i].X, 0.15, list[i].Y), WP(list[i + 1].X, 0.15, list[i + 1].Y), 1.1, 0.5, if i % 4 == 0 then TEAL elseif i % 2 == 0 then PEARL else CORAL, M.SmoothPlastic, { name = "Edging" })
			end
		end
		if state.area < #T.area then
			local nx0, nx1, nz0, nz1 = T.rect(state.area + 1)
			for _, e in { { Vector2.new(nx0, nz0), Vector2.new(nx1, nz0) }, { Vector2.new(nx0, nz0), Vector2.new(nx0, nz1) }, { Vector2.new(nx1, nz0), Vector2.new(nx1, nz1) } } do
				for _, q in k.points(e[1], e[2], 10) do
					part(p, Vector3.new(0.4, 2.6, 0.4), W(q.X, 1, q.Y), CORAL, M.SmoothPlastic, { name = "SurveyStake" })
					part(p, Vector3.new(0.7, 0.7, 0.7), W(q.X, 2.6, q.Y), GLOW_L, M.Neon, { name = "SurveyTip", transparency = 0.1 })
				end
			end
			if k.isMine then
				local m = k.kit(p, "PadSign", W(x0 - 6, -0.2, z0 + 10) * ANG(0, rad(-135), 0), { scale = 0.55, collide = true, light = true, line = TEAL, dark = NAVY })
				k.kitText(m, "Panel", Enum.NormalId.Back, "NEXT: " .. k.stageName("area", state.area + 1), rgb(255, 245, 210))
			end
		end
	end

	--- Hängt von der Parkstufe ab: Riff auf dem Sand ausserhalb des Geheges.
	function self.extras(p, state)
		local area = state.area
		local x0, x1, z0, z1 = T.rect(area)
		local rng = Random.new(500 + area)
		local want = if lite then 14 else 34
		local tries = 0
		while want > 0 and tries < 400 do
			tries += 1
			local x, z = rng:NextNumber(x0 - 70, x1 + 70), rng:NextNumber(z0 - 70, z1 + 70)
			local outside = x < x0 - 10 or x > x1 + 10 or z < z0 - 10 or z > z1 + 10
			if outside and not (z > z1 - 4 and math.abs(x) < 84) and not T.inBigLake(x, z, 14) then
				want -= 1
				local r = rng:NextNumber()
				local yaw = rng:NextNumber(0, 6)
				if want % 7 == 0 then
					treeAt(p, x, z, rng:NextNumber(0.7, 1.2), yaw, r, false)
				elseif want % 7 == 1 then
					kelp(p, x, z, rng:NextNumber(0.8, 1.2), yaw, 2)
				elseif want % 7 == 2 then
					rockAt(p, x, z, rng:NextNumber(0.7, 1.5), yaw, "_Algen")
				elseif want % 7 == 3 then
					themed(p, "M_Seegras_2", W(x, -0.15, z) * ANG(0, yaw, 0), 1.2, { soft = true, shadow = 1e9 })
				else
					coralAt(p, x, z, rng:NextNumber(0.9, 1.6), yaw, r)
				end
			end
		end
	end

	--- Immer gleich: Luftblase und Schmuck am Vorplatz, Quallen, Fischschwärme, Lichtstrahlen.
	function self.life(p)
		local half = k.half
		-- Luftblase über dem Vorplatz (nur von aussen und als feiner Rand zu sehen)
		local dome = part(p, Vector3.new(196, 104, 150), W(0, 2, half + 26), rgb(206, 246, 255), M.SmoothPlastic, { name = "AirBubble", transparency = 0.9 })
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Sphere
		shape.Parent = dome
		for _, sx in { -1, 1 } do
			themed(p, "M_Muschel", W(sx * 73, -0.1, half + 14) * ANG(0, if sx < 0 then rad(25) else rad(-25), 0), 2.1)
			themed(p, "M_Korallenbaum_" .. (if sx < 0 then "Pink" else "Orange"), W(sx * 76, -0.2, half + 36), 0.8)
			themed(p, "M_Tischkoralle_" .. (if sx < 0 then "Gelb" else "Violett"), W(sx * 72, -0.2, half + 50), 1.5)
			themed(p, "M_Seetang", W(sx * 80, -0.2, half + 24), 1)
			for i = 0, 2 do
				lantern(p, sx * 66, half + 28 + i * 13, 0)
			end
			lantern(p, sx * 44, half + 58, 0)
			bubbles(p, sx * 70, 0.4, half + 30, 5, 0.9, 3)
		end
		local rng = Random.new(321)
		for i = 1, if lite then 4 else 9 do
			jelly(p, W(rng:NextNumber(-170, 170), rng:NextNumber(26, 62), rng:NextNumber(-140, 230)), rng:NextNumber(1.2, 2.4), i + 3, 9)
		end
		-- Fischschwärme: je ein Modell aus mehreren Fischen, zieht Ellipsen
		for i = 1, if lite then 2 else 5 do
			local m = Instance.new("Model")
			m.Name = "Schwarm"
			m.Parent = p
			local home = CFrame.new(W(rng:NextNumber(-90, 90), rng:NextNumber(14, 34), rng:NextNumber(-30, 170)).Position)
			for _ = 1, if lite then 4 else 7 do
				local off = CFrame.new(rng:NextNumber(-6, 6), rng:NextNumber(-3, 3), rng:NextNumber(-7, 7))
				themed(m, "M_Fisch_" .. ((i - 1) % 3 + 1), home * off, rng:NextNumber(0.8, 1.2), { soft = true, shadow = 1e9 })
			end
			local ra, rb = rng:NextNumber(34, 70), rng:NextNumber(26, 50)
			local speed = rng:NextNumber(0.1, 0.17) * (if i % 2 == 0 then -1 else 1)
			local ph = i * 1.4
			mover(m, home, 10, function(t)
				local a = t * speed + ph
				local pos = home.Position + Vector3.new(math.cos(a) * ra, math.sin(t * 0.4 + ph) * 3, math.sin(a) * rb)
				local dir = Vector3.new(-math.sin(a) * ra * speed, 0, math.cos(a) * rb * speed)
				return CFrame.lookAt(pos, pos + dir) * ANG(0, math.sin(t * 3 + ph) * 0.06, 0)
			end)
		end
		-- Lichtstrahlen (Beam, wie in der Unterwasserwelt)
		for _ = 1, if lite then 0 else 8 do
			local x, z = rng:NextNumber(-150, 150), rng:NextNumber(-120, 220)
			local s = part(p, Vector3.new(1, 1, 1), W(x, 150, z), PEARL, M.SmoothPlastic, { name = "SunRay", transparency = 1 })
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a1.Position = Vector3.new(rng:NextNumber(-46, -26), -150, rng:NextNumber(-14, 14))
			a0.Parent, a1.Parent = s, s
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.FaceCamera = true
			b.Width0, b.Width1 = 8, rng:NextNumber(20, 34)
			b.Color = ColorSequence.new(rgb(214, 248, 255))
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Segments = 1
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.6, 0.9), NumberSequenceKeypoint.new(1, 1) })
			b.Parent = s
		end
		for _ = 1, if lite then 3 else 7 do
			bubbles(p, rng:NextNumber(-150, 150), 0.3, rng:NextNumber(-100, 150), 2.5, 0.8, 2)
		end
	end

	return self
end

--- Umgebung: Felswände rundherum, Riff, Wrack, Tempel-Ruine, Wasserspiegel hoch oben.
--- k = { lite, W(x, y, z), place(name, cf, scale), tree(name, cf, scale), part(size, cf, color, material, transparency), job(fn), rng }
function Theme.kulisse(k)
	local rng, W, lite = k.rng, k.W, k.lite
	local h = if lite then "_Handy" else ""
	-- Wasserspiegel von unten
	k.part(Vector3.new(2000, 1, 2000), W(0, 190, 30), rgb(120, 222, 240), M.Neon, 0.25)
	-- Felswände: vorne Pixel-Riffwände, dahinter die Seeberge der Unterwasserwelt
	local n = if lite then 9 else 13
	for i = 1, n do
		local a = i / n * math.pi * 2 + rng:NextNumber(-0.06, 0.06)
		local r = 332 + rng:NextNumber(-10, 16)
		local x, z = math.sin(a) * r, -math.cos(a) * r + 30
		local cf = W(x, -4, z) * ANG(0, math.atan2(-x, 30 - z), 0)
		local s = rng:NextNumber(1.7, 2.25)
		k.job(function()
			k.place("M_Riffwand_" .. (i % 2 + 1) .. h, cf, s)
		end)
	end
	local far = if lite then 6 else 9
	for i = 1, far do
		local a = (i + 0.4) / far * math.pi * 2
		local r = 520 + rng:NextNumber(-20, 40)
		local x, z = math.sin(a) * r, -math.cos(a) * r + 30
		local cf = W(x, -30, z) * ANG(0, rng:NextNumber(0, 6), 0)
		local s = rng:NextNumber(0.9, 1.2)
		k.job(function()
			k.tree("Seeberg" .. (i % 3 + 1), cf, s, rgb(112, 134, 184))
		end)
	end
	-- Riff zwischen Park und Wand
	local count = if lite then 26 else 70
	local made, tries = 0, 0
	while made < count and tries < 900 do
		tries += 1
		local x, z = rng:NextNumber(-310, 310), rng:NextNumber(-290, 350)
		local r = math.sqrt(x * x + (z - 30) ^ 2)
		local inside = math.abs(x) < 236 and z > -236 and z < 262
		if not inside and r < 308 then
			made += 1
			local cf = W(x, -0.5, z) * ANG(0, rng:NextNumber(0, 6), 0)
			local color = CORALS[rng:NextInteger(1, #CORALS)]
			local kind = made % 5
			local s = rng:NextNumber(1.2, 2.4)
			k.job(function()
				if kind == 0 then
					k.place("M_Korallenbaum_" .. color .. "_Handy", cf, s * 0.8)
				elseif kind == 1 then
					k.place("M_Fels_Algen" .. h, cf, s * 1.5)
				elseif kind == 2 then
					k.place("M_Seetang_Handy", cf, s * 0.8)
				elseif kind == 3 then
					k.place("M_Tischkoralle_" .. color .. h, cf, s * 1.3)
				else
					k.place("M_Koralle_" .. color .. "_Handy", cf, s * 1.3)
				end
			end)
		end
	end
	k.job(function()
		k.place("M_Wrack" .. h, W(-222, 1, 178) * ANG(rad(-4), rad(35), rad(13)), 1.9)
		k.place("M_Truhe" .. h, W(-196, -0.2, 206) * ANG(0, 1, 0), 1.6)
		k.place("M_Tempel" .. h, W(226, -1.5, 196) * ANG(rad(3), rad(-120), rad(-4)), 1.7)
		k.place("M_Saeule_Kaputt" .. h, W(204, -0.6, 226) * ANG(0, 2, 0), 1.5)
		k.place("M_Bogen" .. h, W(210, -0.6, 160) * ANG(0, rad(70), 0), 1.7)
		k.place("M_Taucherglocke" .. h, W(-120, -0.3, 268) * ANG(0, rad(160), 0), 1.6)
	end)
end

return Theme
