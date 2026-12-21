--!nonstrict
--[[
	Themen/dragon – Drachen-Park (21.12.2026, Wunsch des Nutzers): gleicher Grundriss und gleiche Stufen wie der Dino-Park
	(ParkController/Tycoon), aber als Insel über den Wolken im Stil der Drachenwelt.

	tycoon(k) -> Bau-Funktionen für Tycoon.luau (k = dessen Helfer), kulisse(k) -> Wolken und Nebeninseln.
	Pixel-Modelle: Shared/ParkPixelThemen/Drache ("D_…"). Terrain der Insel: ParkService/Tycoon.
]]

local rgb = Color3.fromRGB
local ANG = CFrame.Angles
local rad = math.rad
local M = Enum.Material

local Theme = {}

--- Farben für die gemeinsamen Bau-Funktionen (Steg, Wellen, Steine): roter Lack, Gold, Kirschblüte.
Theme.colors = {
	wood = rgb(196, 58, 48), woodLight = rgb(216, 84, 62), woodDark = rgb(128, 34, 34), rope = rgb(244, 190, 72),
	trunk = rgb(120, 78, 62), rock = rgb(150, 142, 160), rockDark = rgb(112, 104, 126),
	lily = rgb(96, 186, 92), lotus = rgb(255, 156, 198), steelDark = rgb(96, 40, 40), flag = rgb(255, 184, 48),
}

local GOLD, GOLD_L, RED, RED_D, WHITE = rgb(244, 178, 52), rgb(255, 214, 104), rgb(204, 50, 44), rgb(140, 32, 32), rgb(250, 244, 232)
local LAVA, STORM, LAMP = rgb(255, 122, 28), rgb(124, 232, 255), rgb(255, 206, 112)
local SKY_WATER = rgb(170, 232, 255)

function Theme.tycoon(k)
	local lite, T, C, W, WP, G, WL, BL, GATE = k.lite, k.T, k.C, k.W, k.WP, k.G, k.WL, k.BL, k.GATE
	local part, cyl, rod, beam, sign, emitter, light, pick = k.part, k.cyl, k.rod, k.beam, k.sign, k.emitter, k.light, k.pick
	local themed, mesh, mover, pixel, baum, anim = k.themed, k.mesh, k.mover, k.pixel, k.baum, k.anim
	local self = { lakeTitle = "SKY LAKE", dryLake = false }

	local function neonFlicker(m: Model)
		if not lite then
			for _, bp in m:GetChildren() do
				if bp:IsA("BasePart") and bp.Material == M.Neon then
					table.insert(anim.wires, { part = bp, dim = 0 })
				end
			end
		end
	end
	local function flame(p: BasePart, size: number)
		local fire = Instance.new("Fire")
		fire.Size = size
		fire.Heat = size * 2.2
		fire.Color = rgb(255, 120, 30)
		fire.SecondaryColor = rgb(255, 220, 80)
		fire.Parent = p
	end
	local function lantern(p, x: number, z: number, yaw: number, scale: number?)
		themed(p, "D_Laterne", W(x, -0.1, z) * ANG(0, yaw, 0), scale or 1, { collide = true })
		if not lite then
			light(part(p, Vector3.new(0.6, 0.6, 0.6), W(x, 5.6 * (scale or 1), z), LAMP, M.Neon, { name = "LampCore", transparency = 1 }), rgb(255, 196, 110), 16, 0.6)
		end
	end

	---------------------------------------------------------------------------
	-- Gehege
	---------------------------------------------------------------------------

	--- 1 Drachenkrallen mit roten Seiden-Bändern und kleinen Laternen.
	local function claws(p, x0, x1, z0, z1)
		k.sides(x0, x1, z0, z1, function(a, b, inward)
			local list = k.points(a, b, 8)
			local yaw = math.atan2(-inward.X, -inward.Y)
			local prev: Vector3? = nil
			for i, q in list do
				themed(p, "D_Kralle", W(q.X, -0.2, q.Y) * ANG(0, yaw, 0), 0.95 + (i % 3) * 0.08, { collide = true, shadow = 1 })
				local top = WP(q.X, 2.1, q.Y)
				if prev then
					local sag = (prev + top) / 2 - Vector3.new(0, 0.8, 0)
					beam(p, prev, sag, 0.14, 0.42, if i % 2 == 0 then RED else rgb(224, 70, 56), M.SmoothPlastic, { name = "Rope" })
					beam(p, sag, top, 0.14, 0.42, if i % 2 == 0 then RED else rgb(224, 70, 56), M.SmoothPlastic, { name = "Rope" })
					if i % 3 == 0 and not lite then
						themed(p, "D_Schwebelaterne", CFrame.new(sag - Vector3.new(0, 1.6, 0)), 0.32, { soft = true })
					end
				end
				prev = top
			end
		end)
		themed(p, "D_Krallentor", W(0, -0.2, z1), 1.12)
		sign(p, W(0, 9.4, z1), Vector3.new(9.5, 2.3, 0.6), "DRAGON PARK", nil, RED_D, GOLD_L, M.SmoothPlastic)
	end

	--- 2 Weisses Geländer mit Gold und Jade, Holztor mit türkisem Dach.
	local function railing(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE, function(cf, stretch, len)
			themed(p, "D_Gelaender", cf, 1, { stretch = stretch, solid = 1e9 })
			part(p, Vector3.new(len, 5.4, 1), cf * CFrame.new(0, 2.7, 0), WHITE, M.SmoothPlastic, { name = "Collider", transparency = 1, collide = true })
		end, function(cf)
			themed(p, "D_GelaenderPfosten", cf, 1, { collide = true })
		end)
		themed(p, "D_Holztor", W(0, -0.2, z1), 1.05)
		sign(p, W(0, 11.2, z1), Vector3.new(11, 2.4, 1.4), "DRAGON PARK", nil, RED_D, GOLD_L, M.SmoothPlastic)
	end

	--- 3 Türkise Tempelmauer mit goldenen Rundfenstern, Pfeiler mit Dach, grosses Tempeltor.
	local function temple(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE + 4, function(cf, stretch)
			themed(p, "D_Tempelmauer", cf, 1, { stretch = stretch })
		end, function(cf, main)
			if main or not lite then
				themed(p, "D_Tempelpfeiler", cf, if main then 1 else 0.84)
			end
		end)
		themed(p, "D_Tempeltor", W(0, -0.2, z1), 1.05)
		sign(p, W(0, 16.4, z1), Vector3.new(16, 3, 2.6), "DRAGON PARK", nil, RED_D, GOLD_L, M.SmoothPlastic)
		for _, sx in { -1, 1 } do
			lantern(p, sx * 9.6, z1 + 5.5, 0, 0.9)
		end
	end

	--- 4 Blitz-Mauer: dunkler Stein, Sturmkristalle, springende Funken.
	local function storm(p, x0, x1, z0, z1)
		k.wallRuns(x0, x1, z0, z1, GATE + 5, function(cf, stretch, len, i)
			neonFlicker(themed(p, "D_Blitzmauer", cf, 1, { stretch = stretch }))
			local arc = part(p, Vector3.new(len, 0.26, 0.26), cf * CFrame.new(0, 12.4, 0), STORM, M.Neon, { name = "Wire" })
			table.insert(anim.wires, { part = arc, dim = 0 })
			if i % 2 == 1 and not lite then
				local arc2 = part(p, Vector3.new(len, 0.18, 0.18), cf * CFrame.new(0, 11, 0) * ANG(0, 0, rad(1.5)), STORM, M.Neon, { name = "Wire" })
				table.insert(anim.wires, { part = arc2, dim = 0 })
			end
		end, function(cf, main)
			neonFlicker(themed(p, "D_Blitzmast", cf, if main then 0.95 else 0.74))
		end)
		for _, sx in { -1, 1 } do
			neonFlicker(themed(p, "D_Blitztorturm", W(sx * (GATE + 5), -0.2, z1), 1))
			light(part(p, Vector3.new(1, 1, 1), W(sx * (GATE + 5), 29, z1), STORM, M.Neon, { name = "Core" }), STORM, 26, 0.8)
		end
		themed(p, "D_Blitztorbalken", W(0, 15.6, z1), 1)
		sign(p, W(0, 20.4, z1), Vector3.new(20, 4.2, 2.4), "DRAGON PARK", "Ride the storm", rgb(38, 34, 48), STORM, M.SmoothPlastic)
	end

	--- 5 Drachenfestung: Basalt mit Lava-Adern, rote Dächer, goldener Drachenkopf mit Flügeln über dem Tor.
	local function fortress(p, x0, x1, z0, z1)
		local count = 0
		k.wallRuns(x0, x1, z0, z1, GATE + 6, function(cf, stretch, _, i)
			count += 1
			themed(p, if i % 2 == 1 then "D_Burg_Mauer_A" else "D_Burg_Mauer_B", cf, 1, { stretch = stretch })
			if i % 2 == 1 then
				themed(p, "D_Burg_Banner", cf * CFrame.new(0, 4.4, 3.3), 1, { soft = true })
			end
			if count % 3 == 1 then
				light(part(p, Vector3.new(2, 0.4, 0.4), cf * CFrame.new(0, 0.35, -3.6), LAVA, M.Neon, { name = "Lava" }), LAVA, 18, 0.9)
			end
		end, function() end)
		local function tower(x: number, z: number, scale: number, phase: number)
			themed(p, "D_Burg_Turm", W(x, -0.2, z), scale)
			if not lite then
				k.beacon(p, W(x, 33.6 * scale, z), 1.9 * scale, rgb(255, 214, 130), 70, 28, 2, phase)
			end
		end
		tower(x0, z0, 0.9, 0)
		tower(x1, z0, 0.9, 1.6)
		tower(x0, z1, 0.9, 3.1)
		tower(x1, z1, 0.9, 4.7)
		tower((x0 + x1) / 2, z0, 1, 2.2)
		tower(x0, (z0 + z1) / 2, 0.9, 5.5)
		tower(x1, (z0 + z1) / 2, 0.9, 0.8)
		for _, sx in { -1, 1 } do
			tower(sx * (GATE + 8), z1, 1.05, if sx < 0 then 1.1 else 4.2)
			local fx, fz = sx * (GATE + 1), z1 - 9
			themed(p, "D_Feuerschale", W(fx, -0.2, fz), 1.1, { collide = true })
			local coal = part(p, Vector3.new(2, 0.4, 2), W(fx, 4.6, fz), LAVA, M.Neon, { name = "Coals" })
			flame(coal, 5)
			light(coal, rgb(255, 150, 60), 26, 1.4)
		end
		themed(p, "D_Burg_Torbogen", W(0, -0.2, z1), 1)
		sign(p, W(0, 14.4, z1), Vector3.new(17.6, 3, 6.4), "DRAGON FORTRESS", "Dragon Park", rgb(42, 34, 42), GOLD_L, M.SmoothPlastic)
		themed(p, "D_Drachenkopf", W(0, 22.4, z1 + 1), 1.15)
		local mouth = part(p, Vector3.new(2.2, 1.2, 1), W(0, 24, z1 + 11), LAVA, M.Neon, { name = "MouthGlow", transparency = 0.2 })
		light(mouth, LAVA, 20, 0.8)
		emitter(mouth, {
			Texture = k.SMOKE, Rate = if lite then 5 else 12, Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(7, 11), SpreadAngle = Vector2.new(9, 9),
			EmissionDirection = Enum.NormalId.Back, LightEmission = 0.9, Size = NumberSequence.new(1.6, 4.2),
			Transparency = NumberSequence.new(0.35, 1), Color = ColorSequence.new(rgb(255, 214, 90), rgb(255, 84, 24)),
		})
	end
	self.fence = { claws, railing, temple, storm, fortress }

	---------------------------------------------------------------------------
	-- Pflanzen, Felsen, Kristallgarten
	---------------------------------------------------------------------------

	local TREES = { "Baum_Sakura", "Baum_Tempel", "Baum_Sakura", "Baum_Kristall", "Baum_Sakura", "Baum_Tempel" }
	local SHRUBS = { "Busch_Blueten", "Busch_Rund", "Busch_Blueten", "Busch_Dreier", "Busch_Beeren", "Busch_Rund" }
	local BLOOMS = { "Blumen_Rosa", "Blumen_Violett", "Blumen_Rosa", "Blumen_Gelb" }
	local function treeAt(p, x: number, z: number, size: number, yaw: number, tint: number)
		local scale = 0.32 + 0.22 * size
		if not baum(p, pick(TREES, tint), x, z, scale, yaw, false) then
			baum(p, "Baum_Rund", x, z, scale, yaw, false)
		end
	end
	local function rockAt(p, x: number, z: number, scale: number, yaw: number, top: string)
		themed(p, "D_Fels" .. top, W(x, -0.3 * scale, z) * ANG(0, yaw, 0), scale, { solid = 1.5, shadow = 4, simple = scale < 0.6 }) -- kleine Steine: einfache Fassung (weniger Teile)
	end
	local function gems(p, name: string, x: number, z: number, scale: number, yaw: number, glow: Color3?)
		themed(p, name, W(x, -0.2, z) * ANG(0, yaw, 0), scale, { solid = 3, shadow = 3 })
		if glow and not lite then
			light(part(p, Vector3.new(0.5, 0.5, 0.5), W(x, 3 * scale, z), glow, M.Neon, { name = "GemCore", transparency = 1 }), glow, 14, 0.7)
		end
	end
	local VIOLET, JADE = rgb(196, 140, 255), rgb(90, 240, 200)

	function self.decor(p, d, snowy: boolean, stage: number)
		local x, z, s, yaw = d.x, d.z, d.size, d.yaw
		local kind = d.kind
		if kind == "tree" then
			if snowy then
				baum(p, if d.tint > 0.5 then "Baum_Rund" else "Baum_Urzeit", x, z, 0.32 + 0.22 * s, yaw, true)
			else
				treeAt(p, x, z, s, yaw, d.tint)
			end
		elseif kind == "pine" then
			if snowy then
				baum(p, "Baum_Hoch", x, z, 0.34 + 0.24 * s, yaw, true)
			else
				-- Bambus-Hain
				for i = 1, if lite then 2 else 3 do
					local a = yaw + i * 2.1
					themed(p, "D_Bambus", W(x + math.cos(a) * 2.6 * s, -0.3, z + math.sin(a) * 2.6 * s) * ANG(0, a, 0), (0.95 + 0.15 * i) * s, { collide = true, shadow = 1.5 })
				end
			end
		elseif kind == "bush" then
			if snowy then
				pixel(p, if lite then "BuschHandy_Schnee" else "Busch_Schnee", k.spot(d, -0.15), 0.95 * s, 1.2, true)
			elseif d.tint < 0.14 then
				gems(p, "D_Kristalle_Violett", x, z, 0.5 * s, yaw)
			else
				pixel(p, if lite then "BuschHandy_Hell" else pick(SHRUBS, d.tint), k.spot(d, -0.15), 0.95 * s, 1.2, true)
			end
		elseif kind == "flowers" then
			pixel(p, pick(BLOOMS, d.tint), k.spot(d, -0.1), 0.95 * s)
		elseif kind == "tuft" then
			if snowy then
				pixel(p, "Gras_Schnee", k.spot(d, -0.1), 0.85 * s)
			else
				k.tuft(p, d)
			end
		elseif kind == "meat" then
			k.meat(p, d)
		elseif kind == "rock" then
			rockAt(p, x, z, 0.62 * s, yaw, if snowy then "_Schnee" elseif d.tint > 0.45 then "_Moos" else "")
		elseif kind == "formation" then
			local top = if snowy then "_Schnee" else "_Moos"
			local rng = Random.new(math.floor(x * 5 + z * 11))
			rockAt(p, x, z, 1.05 * s, yaw, top)
			for i = 1, if lite then 2 else 3 do
				local a = yaw + i * 2.1 + rng:NextNumber(-0.3, 0.3)
				local r = rng:NextNumber(3.6, 5) * s
				rockAt(p, x + math.cos(a) * r, z + math.sin(a) * r, rng:NextNumber(0.4, 0.62) * s, a, if i == 1 then top else "")
			end
			local gem = if snowy then "D_Kristalle_Eis" elseif d.tint > 0.5 then "D_Kristalle_Jade" else "D_Kristalle_Violett"
			gems(p, gem, x + math.cos(yaw) * 3.4 * s, z + math.sin(yaw) * 3.4 * s, (0.45 + 0.12 * stage) * s, yaw)
			if stage >= 2 then
				gems(p, if snowy then "D_Kristalle_Eis" else "D_Kristalle_Violett", x + math.cos(yaw + 2.4) * 4.6 * s, z + math.sin(yaw + 2.4) * 4.6 * s, 0.7 * s, yaw + 1)
				gems(p, if snowy then "D_Kristalle_Eis" else "D_Kristalle_Jade", x + math.cos(yaw + 4.2) * 4.8 * s, z + math.sin(yaw + 4.2) * 4.8 * s, 0.55 * s, yaw + 2)
			end
			if stage >= 3 then
				gems(p, "D_Kristalle_Leuchtend", x - math.cos(yaw) * 1.2 * s, z - math.sin(yaw) * 1.2 * s, 1.15 * s, yaw + 0.6, if d.tint > 0.5 then VIOLET else JADE)
			end
		elseif kind == "arch" then
			themed(p, "D_Kristallbogen", W(x, -0.2, z) * ANG(0, yaw, 0), s, { solid = 3 })
			if not lite then
				light(part(p, Vector3.new(0.5, 0.5, 0.5), W(x, 12 * s, z), VIOLET, M.Neon, { name = "ArchCore", transparency = 1 }), VIOLET, 18, 0.8)
			end
		end
	end

	---------------------------------------------------------------------------
	-- Seen
	---------------------------------------------------------------------------

	local function lotus(p, cx: number, cz: number, r: number, count: number, seed: number, y: number)
		local rng = Random.new(seed)
		for _ = 1, if lite then math.ceil(count / 2) else count do
			local a, rr = rng:NextNumber(0, 6.28), r * rng:NextNumber(0.25, 0.85)
			local at = W(cx + math.cos(a) * rr, y, cz + math.sin(a) * rr) * ANG(0, a * 2, 0)
			local size = rng:NextNumber(0.7, 1.15)
			themed(p, "D_Lotus", at, size, { soft = true, simple = size < 0.9 })
		end
	end

	function self.lake(p, l, frozen: boolean)
		local rng = Random.new(math.floor(l.x * 7 + l.z))
		local n = 5 + math.floor(l.r / 4)
		for i = 1, n do
			local a = i / n * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local rr = T.lakeEdge(l, a) + rng:NextNumber(1, 3)
			local x, z = l.x + math.cos(a) * rr, l.z + math.sin(a) * rr
			if i % 3 == 0 then
				gems(p, if frozen then "D_Kristalle_Eis" else "D_Kristalle_Jade", x, z, rng:NextNumber(0.35, 0.55), a)
			else
				rockAt(p, x, z, rng:NextNumber(0.26, 0.48), a, if frozen then "_Schnee" elseif i % 2 == 0 then "_Moos" else "")
			end
		end
		if frozen then
			for i = 1, 5 + math.floor(l.r / 5) do
				local a = i * 1.1
				local len = T.lakeEdge(l, a) * rng:NextNumber(0.35, 0.8)
				beam(p, WP(l.x + math.cos(a) * len * 0.1, -0.45, l.z + math.sin(a) * len * 0.1), WP(l.x + math.cos(a) * len, -0.45, l.z + math.sin(a) * len), 0.18, 0.05, rgb(235, 250, 255), M.SmoothPlastic, { name = "Crack", transparency = 0.2 })
			end
			return
		end
		k.ripples(p, l.x, l.z, l.r * 0.85, 5 + math.floor(l.r / 4))
		lotus(p, l.x, l.z, l.r * 0.85, 3 + math.floor(l.r / 4), math.floor(l.x + l.z * 3), WL)
		if l.r > 10 then
			k.reeds(p, l.x, l.z, l.r * 0.92, 5 + math.floor(l.r / 4), math.floor(l.x * 3 + l.z))
		end
		if l.r >= 24 then
			lantern(p, l.x + T.lakeEdge(l, 0.9) * math.cos(0.9) + 3, l.z + T.lakeEdge(l, 0.9) * math.sin(0.9) + 3, 0.5)
		end
	end

	--- Himmelssee: Drachenboot schaukelt im Wasser, Laternen am Ufer.
	function self.bigLake(p)
		local at = W(BL.x - 9, k.BW - 0.5, BL.z - 6) * ANG(0, rad(35), 0)
		local boat = themed(p, "D_Drachenboot", at, 1.15)
		mover(boat, at, 14, function(t)
			return at * CFrame.new(0, math.sin(t * 1.1) * 0.25, 0) * ANG(math.sin(t * 0.8) * 0.025, math.sin(t * 0.25) * 0.05, math.cos(t * 0.9) * 0.03)
		end)
		for i = 1, 5 do
			local a = k.dockAngle + 0.45 + i * 0.95
			local x, z = k.lakePoint(a, 7)
			lantern(p, x, z, -a)
		end
		lotus(p, BL.x, BL.z, BL.r * 0.9, 12, 88, k.BW)
	end

	---------------------------------------------------------------------------
	-- Himmelsquelle (Wasser-Strang)
	---------------------------------------------------------------------------

	--- Fallendes Wasser: Fläche aus Glas-Platten, Streifen laufen nach unten. at(off, fwd, y) = Lage (LookVector = Fluss).
	local function fall(p, at, topY: number, botY: number, width: number, count: number)
		local h = topY - botY
		for i = -1, 1 do
			local w = if i == 0 then width * 0.62 else width * 0.24
			part(p, Vector3.new(w, h, 0.6), at(i * width * 0.4, math.abs(i) * -0.25, (topY + botY) / 2), SKY_WATER, M.Glass, { name = "Waterfall", transparency = if i == 0 then 0.25 else 0.42 })
		end
		for i = 1, if lite then math.ceil(count / 2) else count do
			local off = ((i % 5) - 2) * width * 0.18
			local y0 = topY - (i * 2.7) % h
			local cf0 = at(off, 0.5, 0)
			local streak = part(p, Vector3.new(0.4, 4, 0.2), cf0 + Vector3.new(0, y0, 0), C.foam, M.Neon, { name = "Streak", transparency = 0.45 })
			if botY == WL then
				table.insert(anim.streaks, { part = streak, cf = cf0, top = topY, y = y0, speed = 24 + (i % 4) * 4 })
			else
				local m = Instance.new("Model")
				streak.Parent = m
				m.Parent = p
				mover(m, streak.CFrame, 6, function(t)
					return cf0 + Vector3.new(0, topY - (t * (24 + i % 4 * 4) + i * 2.7) % h, 0)
				end)
			end
		end
	end

	function self.water(p, stage: number, wz, state)
		local cx, cz, r = wz.x, wz.z, wz.r
		k.waterStage(p, math.min(stage, 3), { x = cx, z = cz, r = r, dir = wz.dir })
		lotus(p, cx, cz, r, 2 + stage * 3, 41 + stage, WL)
		for i = 1, 3 + stage do
			local a = i / (3 + stage) * math.pi * 2 + 0.3
			rockAt(p, cx + math.cos(a) * (r + 4.5), cz + math.sin(a) * (r + 4.5), 0.34 + (i % 3) * 0.12, a, "_Moos")
		end
		if stage >= 2 then
			lantern(p, cx + r + 6, cz + r * 0.5, 0)
			lantern(p, cx + r * 0.5, cz + r + 6, 1)
		end
		local cl = wz.cliff
		if stage >= 4 and cl then
			-- Quellfels mit goldenem Drachenkopf: Wasser fällt aus dem Maul in den See, hinten über den Inselrand
			local at0 = W(cl.X, -0.4, cl.Y) * ANG(0, rad(45), 0)
			themed(p, "D_Quellfels", at0, 0.98, { solid = 10 })
			fall(p, function(off, fwd, y)
				return at0 * CFrame.new(off, 0, 12.4 + fwd) * ANG(0, math.pi, 0) + Vector3.new(0, y + 0.4, 0)
			end, 17.5, WL, 5.2, 12)
			local foot = at0 * CFrame.new(0, WL + 0.5, 14)
			for i = 1, 3 do
				local f = cyl(p, 1.8 + i * 1.5, 0.15, foot * CFrame.new(0, 0.05 * i, i * 0.6), C.foam, M.SmoothPlastic, { name = "Foam", transparency = 0.25 + i * 0.15 })
				table.insert(anim.foam, { part = f, base = f.CFrame, phase = i, pulse = true })
			end
			local mist = part(p, Vector3.new(7, 1, 3), foot, C.foam, M.SmoothPlastic, { name = "MistSource", transparency = 1 })
			emitter(mist, {
				Texture = k.SMOKE, Rate = if lite then 8 else 16, Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(60, 60),
				Size = NumberSequence.new(3, 9), Transparency = NumberSequence.new(0.6, 1), Color = ColorSequence.new(rgb(240, 250, 255)), LightEmission = 0.3,
			})
			-- Fall über den Inselrand (hinter dem Fels nach aussen)
			local out = 0
			while out < 70 and T.islandInset(state.area, cl.X - out * 0.7071, cl.Y - out * 0.7071) > 1 do
				out += 1
			end
			beam(p, WP(cl.X - 9, 0.15, cl.Y - 9), WP(cl.X - (out + 1) * 0.7071, 0.05, cl.Y - (out + 1) * 0.7071), 7, 0.3, SKY_WATER, M.Glass, { name = "Brook", transparency = 0.2 })
			fall(p, function(off, fwd, y)
				return at0 * CFrame.new(off, 0, -(out + 1.6 + fwd)) + Vector3.new(0, y + 0.4, 0)
			end, 0, -95, 7, 10)
		end
		if stage >= 5 then
			-- Quellen-Paradies: Pavillon auf einer Insel, Kirschbaum, Glühwürmchen
			local ix, iz2 = cx + r * 0.18, cz - r * 0.12
			cyl(p, 7.6, 1.4, W(ix, WL - 0.1, iz2), rgb(236, 220, 176), M.SmoothPlastic, { name = "Island", collide = true })
			cyl(p, 6.6, 0.7, W(ix, WL + 0.9, iz2), rgb(110, 186, 72), M.SmoothPlastic, { name = "IslandGrass", collide = true })
			themed(p, "D_Pavillon", W(ix, WL + 1.1, iz2) * ANG(0, rad(45), 0), 0.62)
			local jx, jz = cx - r * 0.42, cz + r * 0.35
			cyl(p, 4.4, 1.2, W(jx, WL - 0.2, jz), rgb(236, 220, 176), M.SmoothPlastic, { name = "Island", collide = true })
			cyl(p, 3.6, 0.7, W(jx, WL + 0.6, jz), rgb(110, 186, 72), M.SmoothPlastic, { name = "IslandGrass", collide = true })
			baum(p, "Baum_Sakura", jx, jz, 0.3, 1.2, false)
			local flies = part(p, Vector3.new(r * 1.6, 1, r * 1.6), W(cx, 3, cz), C.foam, M.SmoothPlastic, { name = "Fireflies", transparency = 1 })
			emitter(flies, {
				Texture = k.SPARKLE, Rate = 6, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
				Size = NumberSequence.new(0.5, 0), LightEmission = 1, Color = ColorSequence.new(rgb(255, 230, 150), rgb(255, 170, 210)),
			})
		end
	end

	---------------------------------------------------------------------------
	-- Eis-Ecke
	---------------------------------------------------------------------------

	function self.ice(p, stage: number, iz, state)
		local rng = Random.new(900 + stage)
		local w, d = iz.x1 - iz.x0, iz.z1 - iz.z0
		local clear = if stage >= 5 then 40 elseif stage >= 3 then 13 + stage * 4 else 0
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
			return (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 > (clear + m) ^ 2 or clear == 0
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
		scatter(4 + stage * 4, 6, function(i, x, z)
			baum(p, if i % 4 == 0 then "Baum_Rund" elseif i % 4 == 2 then "Baum_Urzeit" else "Baum_Hoch", x, z, 0.34 + 0.24 * rng:NextNumber(0.8, 1.35), rng:NextNumber(0, 6), true)
		end)
		scatter(6 + stage * 3, 4, function(i, x, z)
			if i % 3 == 0 then
				rockAt(p, x, z, rng:NextNumber(0.5, 0.95), rng:NextNumber(0, 6), "_Schnee")
			else
				gems(p, "D_Kristalle_Eis", x, z, rng:NextNumber(0.45, 0.8 + stage * 0.08), rng:NextNumber(0, 6))
			end
		end)
		local sx, sz = iz.x0 + 3, iz.z1 - 3
		cyl(p, 0.3, 5, W(sx, 2.2, sz), C.woodDark, M.SmoothPlastic)
		sign(p, W(sx, 4.4, sz) * ANG(0, rad(-45), 0), Vector3.new(6.4, 1.8, 0.3), "FROST PEAK", nil, rgb(66, 128, 206), WHITE, M.SmoothPlastic)
		part(p, Vector3.new(6.6, 0.35, 0.6), W(sx, 5.45, sz) * ANG(0, rad(-45), 0), C.snow, M.SmoothPlastic, { name = "SnowCap" })
		if iz.lakeR > 0 then
			local lx, lz, lr = iz.lakeX, iz.lakeZ, iz.lakeR
			for i = 1, 9 do
				local a = i * 0.7 + rng:NextNumber(-0.2, 0.2)
				local len = lr * rng:NextNumber(0.4, 0.9)
				beam(p, WP(lx + math.cos(a) * len * 0.15, 0.04, lz + math.sin(a) * len * 0.15), WP(lx + math.cos(a) * len, 0.04, lz + math.sin(a) * len), 0.18, 0.05, rgb(235, 250, 255), M.SmoothPlastic, { name = "Crack", transparency = 0.2 })
			end
			for i = 1, 4 + stage do
				local a = i / (4 + stage) * math.pi * 2 + 0.4
				local x, z = lx + math.cos(a) * (lr + 4), lz + math.sin(a) * (lr + 4)
				if (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 > clear ^ 2 and x < iz.x1 - 3 and z > iz.z0 + 3 then
					gems(p, "D_Kristalle_Eis", x, z, rng:NextNumber(0.6, 1), a)
				end
			end
		end
		local inward = ANG(0, rad(-45), 0) -- Front zur Park-Mitte (-X, +Z)
		if stage == 3 or stage == 4 then
			local s = 0.95 + (stage - 3) * 0.2
			themed(p, "D_Eishoehle", W(iz.caveX - 3, -0.3, iz.caveZ + 3) * inward, s)
			local glow = part(p, Vector3.new(1, 1, 1), W(iz.caveX - 4, 3.5, iz.caveZ + 4), C.crystal, M.Neon, { name = "CaveGlow", transparency = 0.4 })
			light(glow, rgb(120, 200, 255), 22, 2)
		end
		if stage >= 4 then
			-- Eistürme an den zwei Parkrändern
			for i, t in { 0.4, 0.62, 0.86 } do
				local s = 1.1 - i * 0.12
				if stage < 5 or i > 1 then
					themed(p, "D_Eisturm", W(iz.x1 - 9, -0.2, iz.z0 + d * t) * ANG(0, rad(-90), 0), s)
					themed(p, "D_Eisturm", W(iz.x1 - w * t, -0.2, iz.z0 + 9), s)
				end
			end
		end
		if stage >= 5 then
			local at = W(iz.x1 - 25, -0.2, iz.z0 + 25) * inward
			themed(p, "D_Eisschloss", at, 0.86)
			local glow = part(p, Vector3.new(1, 1, 1), at * CFrame.new(0, 7, 15), C.crystal, M.Neon, { name = "CastleGlow", transparency = 1 })
			light(glow, rgb(120, 200, 255), 34, 1.6)
		end
		if stage >= 3 then
			local snow = part(p, Vector3.new(w, 1, d), W((iz.x0 + iz.x1) / 2, 46, (iz.z0 + iz.z1) / 2), C.snow, M.SmoothPlastic, { name = "SnowSource", transparency = 1 })
			emitter(snow, {
				Texture = k.SPARKLE, Rate = if lite then 12 else 18 + stage * 6, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(4, 7), EmissionDirection = Enum.NormalId.Bottom,
				SpreadAngle = Vector2.new(15, 15), Size = NumberSequence.new(0.5), Color = ColorSequence.new(rgb(255, 255, 255)), LightEmission = 0.4, Transparency = NumberSequence.new(0.2, 0.8),
			})
		end
	end

	---------------------------------------------------------------------------
	-- Rand der Fläche, Vorplatz, Leben
	---------------------------------------------------------------------------

	function self.bounds(p, state)
		local x0, x1, z0, z1 = T.rect(state.area)
		local edges = { { Vector2.new(x0, z0), Vector2.new(x1, z0) }, { Vector2.new(x0, z0), Vector2.new(x0, z1) }, { Vector2.new(x1, z0), Vector2.new(x1, z1) } }
		for _, e in edges do
			local list = k.points(e[1], e[2], 4)
			for i = 1, #list - 1 do
				beam(p, WP(list[i].X, 0.15, list[i].Y), WP(list[i + 1].X, 0.15, list[i + 1].Y), 1.1, 0.5, if i % 4 == 0 then GOLD elseif i % 2 == 0 then rgb(250, 244, 232) else rgb(232, 220, 206), M.SmoothPlastic, { name = "Edging" })
			end
		end
		if state.area < #T.area then
			local nx0, nx1, nz0, nz1 = T.rect(state.area + 1)
			for _, e in { { Vector2.new(nx0, nz0), Vector2.new(nx1, nz0) }, { Vector2.new(nx0, nz0), Vector2.new(nx0, nz1) }, { Vector2.new(nx1, nz0), Vector2.new(nx1, nz1) } } do
				for _, q in k.points(e[1], e[2], 10) do
					if T.islandInset(state.area, q.X, q.Y) > 4 then
						part(p, Vector3.new(0.4, 2.6, 0.4), W(q.X, 1, q.Y), RED, M.SmoothPlastic, { name = "SurveyStake" })
						part(p, Vector3.new(0.6, 0.6, 0.6), W(q.X, 2.5, q.Y), GOLD_L, M.Neon, { name = "SurveyTip", transparency = 0.1 })
					end
				end
			end
			if k.isMine then
				local m = k.kit(p, "PadSign", W(x0 - 6, -0.2, z0 + 10) * ANG(0, rad(-135), 0), { scale = 0.55, collide = true, light = true, line = GOLD, dark = RED_D })
				k.kitText(m, "Panel", Enum.NormalId.Back, "NEXT: " .. k.stageName("area", state.area + 1), rgb(255, 245, 210))
			end
		end
	end

	--- Hängt von der Parkstufe ab: Wolken am Inselrand, Bäume und Laternen auf dem freien Rand.
	function self.extras(p, state)
		local area = state.area
		local x0, x1, z0, z1 = T.rect(area)
		local rng = Random.new(500 + area)
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local n = if lite then 6 else 9 + area
		for i = 1, n do
			local a = i / n * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			local dx, dz = math.cos(a), math.sin(a)
			local r = 20
			while r < 420 and T.islandInset(area, cx + dx * r, cz + dz * r) > -4 do
				r += 4
			end
			local at = W(cx + dx * (r + 8), -rng:NextNumber(12, 26), cz + dz * (r + 8)) * ANG(0, rng:NextNumber(0, 6), 0)
			local m = themed(p, "D_Wolke_" .. (i % 3 + 1), at, rng:NextNumber(0.9, 1.5), { soft = true, shadow = 1e9, simple = i % 3 == 2 })
			if not lite and i % 2 == 0 then
				local ph = i * 1.7
				mover(m, at, 40, function(t)
					return at + Vector3.new(math.sin(t * 0.11 + ph) * 4, math.sin(t * 0.3 + ph) * 0.8, math.cos(t * 0.09 + ph) * 4)
				end)
			end
		end
		-- Bäume auf dem Wiesenrand ausserhalb des Geheges
		local count = if lite then 5 else 6 + area * 2
		local tries = 0
		while count > 0 and tries < 200 do
			tries += 1
			local x, z = rng:NextNumber(x0 - 26, x1 + 26), rng:NextNumber(z0 - 26, z1 + 4)
			local outside = x < x0 - 9 or x > x1 + 9 or z < z0 - 9
			if outside and T.islandInset(area, x, z) > 5 and not T.inBigLake(x, z, 14) and (x > x0 or z > z0 + 30) then
				count -= 1
				if count % 3 == 0 then
					rockAt(p, x, z, rng:NextNumber(0.5, 0.9), rng:NextNumber(0, 6), "_Moos")
				else
					treeAt(p, x, z, rng:NextNumber(0.6, 0.95), rng:NextNumber(0, 6), rng:NextNumber())
				end
			end
		end
	end

	--- Immer gleich: Vorplatz mit Statuen und Laternen, schwebende Laternen.
	function self.life(p)
		local half = k.half
		for _, sx in { -1, 1 } do
			cyl(p, 5, 1.6, W(sx * 73, 0.5, half + 14), rgb(178, 172, 188), M.SmoothPlastic, { name = "Sockel", collide = true })
			cyl(p, 4.4, 0.5, W(sx * 73, 1.5, half + 14), GOLD, M.SmoothPlastic, { name = "SockelRand" })
			local m = mesh(p, "DrachenStatue", W(sx * 73, 1.7, half + 14) * ANG(0, if sx < 0 then rad(20) else rad(-20), 0), 0.42, true)
			if m == nil then
				themed(p, "D_Kristalle_Jade", W(sx * 73, 1.7, half + 14), 1)
			end
			for i = 0, 2 do
				lantern(p, sx * 66, half + 28 + i * 13, 0)
			end
			lantern(p, sx * 44, half + 58, 0)
			if not lite then
				baum(p, "Baum_Sakura", sx * 74, half + 42, 0.42, sx, false)
				baum(p, "Baum_Sakura", sx * 56, half + 66, 0.36, sx * 2, false)
			end
		end
		local rng = Random.new(321)
		for i = 1, if lite then 5 else 14 do
			local x, z = rng:NextNumber(-150, 150), if i % 2 == 0 then rng:NextNumber(150, 250) else rng:NextNumber(60, 150)
			local at = W(x, rng:NextNumber(20, 42), z)
			local m = themed(p, "D_Schwebelaterne", at, rng:NextNumber(0.9, 1.4), { soft = true, shadow = 1e9 })
			local ph = i * 2.3
			mover(m, at, 5, function(t)
				return at * CFrame.new(math.sin(t * 0.2 + ph) * 3, math.sin(t * 0.6 + ph) * 1.6, math.cos(t * 0.17 + ph) * 3) * ANG(math.sin(t * 0.9 + ph) * 0.06, t * 0.15 + ph, 0)
			end)
		end
		local petals = part(p, Vector3.new(180, 1, 120), W(0, 30, half - 10), C.lotus, M.SmoothPlastic, { name = "Petals", transparency = 1 })
		emitter(petals, {
			Texture = k.SPARKLE, Rate = if lite then 5 else 14, Lifetime = NumberRange.new(7, 11), Speed = NumberRange.new(2, 4), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(35, 35),
			Size = NumberSequence.new(0.45), Color = ColorSequence.new(rgb(255, 176, 208), rgb(255, 224, 236)), LightEmission = 0.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-80, 80),
			Transparency = NumberSequence.new(0.1, 0.7), Acceleration = Vector3.new(0.6, -0.4, 0.3),
		})
	end

	return self
end

--- Umgebung: Wolkenmeer unter und neben der Insel, Nebeninseln mit Pavillon, Bäumen und Kristallen.
--- k = { lite, W(x, y, z), place(name, cf, scale), tree(name, cf, scale), job(fn), rng, base }
function Theme.kulisse(k)
	local rng, W, lite = k.rng, k.W, k.lite
	local function cloud(r0: number, r1: number, y0: number, y1: number, s0: number, s1: number, count: number)
		for i = 1, count do
			local a = i / count * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local r = rng:NextNumber(r0, r1)
			local cf = W(math.sin(a) * r, rng:NextNumber(y0, y1), -math.cos(a) * r + 30) * ANG(0, rng:NextNumber(0, 6), 0)
			local s = rng:NextNumber(s0, s1)
			local name = "D_Wolke_" .. rng:NextInteger(1, 3) .. (if lite or r > 470 then "_Handy" else "")
			k.job(function()
				k.place(name, cf, s)
			end)
		end
	end
	cloud(330, 520, -120, -40, 2.4, 4, if lite then 6 else 12) -- Wolkenmeer nahe unter der Insel
	cloud(560, 800, -110, 40, 4, 6.5, if lite then 7 else 14)
	cloud(900, 1300, -140, 150, 7, 11, if lite then 6 else 14)
	cloud(0, 260, -210, -150, 5, 7.5, if lite then 3 else 7)

	local set = if lite then 4 else 8
	for i = 1, set do
		local a = i / set * math.pi * 2 + 0.35
		local r = rng:NextNumber(330, 520)
		local x, z = math.sin(a) * r, -math.cos(a) * r + 30
		local y = rng:NextNumber(-30, 60)
		local s = rng:NextNumber(1.4, 2.3)
		local at = W(x, y, z) * ANG(0, math.atan2(-x, -z), 0) -- Front zum Park
		k.job(function()
			k.place("D_Nebeninsel" .. (if lite then "_Handy" else ""), at, s)
			local h = if lite then "_Handy" else ""
			if i % 4 == 0 then
				k.place("D_Pavillon" .. h, at * CFrame.new(0, 0.9 * s, 0), s * 0.9)
			elseif i % 4 == 1 then
				k.tree("Baum_Sakura", at * CFrame.new(-5 * s, 0.6 * s, 0), 0.4 * s)
				k.place("D_Laterne" .. h, at * CFrame.new(5 * s, 0.9 * s, 6 * s), s * 0.8)
				k.tree("Baum_Tempel", at * CFrame.new(6 * s, 0.6 * s, -5 * s), 0.3 * s)
			elseif i % 4 == 2 then
				k.place("D_Kristalle_Violett" .. h, at * CFrame.new(-3 * s, 0.7 * s, 2 * s), s * 1.5)
				k.place("D_Kristalle_Jade" .. h, at * CFrame.new(7 * s, 0.7 * s, -2 * s), s)
				k.tree("Baum_Kristall", at * CFrame.new(1 * s, 0.6 * s, -8 * s), 0.34 * s)
			else
				local statue = k.tree("DrachenStatue", at * CFrame.new(0, 0.9 * s, 0), 0.7 * s)
				if not statue then
					k.place("D_Fels_Moos" .. h, at * CFrame.new(0, 0.6 * s, 0), s * 1.6)
				end
				k.tree("Baum_Sakura", at * CFrame.new(9 * s, 0.6 * s, -6 * s), 0.3 * s)
			end
		end)
	end
end

return Theme
