--!strict
--[[
	SeaWorldBuilder/Arena – geflutete Arena: Mauern, Tribünen, Masten und Tafel aus denselben Bauteilen wie die Drachenwelt,
	Meerestiere als Zuschauer, Sandboden mit Muschel-Mosaik, Stufen-Tempel mit goldenem Meeressaurier vor einer Riesen-Muschel.
	Boden y -40, Mitte (0, 224), Kämpfer bei x ±80. Kampfzone |x| < 125, z 175..273 bleibt flach.
]]

local Arena = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local SOLID = { collide = true }
local NEON = { material = "Neon" }
local F, CZ = -40, 224

local HULL = {
	V3(-90, 0, 69), V3(90, 0, 69), V3(200, 0, 139), V3(200, 0, 329),
	V3(150, 0, 379), V3(-150, 0, 379), V3(-200, 0, 329), V3(-200, 0, 139),
}

local function floor(env: any, ctx: any, rng: any)
	local k, T, th = env.k, env.T, env.th
	local base = th.sand
	k.fill(ctx, "ArenaFloor", HULL, F - 3.9, F, base, SOLID)
	-- Sandflecken: jede Scheibe auf der tiefsten freien Schicht (0.04 Abstand, nichts deckungsgleich), nie unter Weg oder Mitte
	local placed: { { x: number, z: number, r: number, level: number } } = {}
	local function blob(x: number, z: number, r: number, c: Color3)
		if math.abs(x) < 13 + r or (V3(x, 0, z) - V3(0, 0, CZ)).Magnitude < 50 + r then
			return
		end
		local used: { [number]: boolean } = {}
		for _, p in placed do
			if math.max(math.abs(p.x - x), math.abs(p.z - z)) < p.r + r + 0.2 then -- Quadrat-Test wie in ZFix
				used[p.level] = true
			end
		end
		local level = 1
		while used[level] do
			level += 1
		end
		if level <= 4 then
			table.insert(placed, { x = x, z = z, r = r, level = level })
			k.disc(ctx, "ArenaFloorBlob", x, z, r * 2, F - 0.5 - level * 0.04, F + level * 0.04, c)
		end
	end
	for _ = 1, 34 do
		local x, z, r = k.range(rng, -165, 165), k.range(rng, 96, 318), k.range(rng, 9, 19)
		if math.abs(x) + math.abs(z - CZ) * 0.6 < 205 then
			local c = base:Lerp(th.sandAlt, k.range(rng, 0.35, 0.9))
			for j = 0, 2 do
				local a = k.range(rng, 0, TAU)
				local off = if j == 0 then 0 else r * 0.75
				blob(x + math.cos(a) * off, z + math.sin(a) * off, r * (if j == 0 then 1 else 0.625), c)
			end
		end
	end
	for i, p in HULL do
		local q = HULL[i % #HULL + 1]
		local d = (q - p).Unit
		local mid = (p + q) / 2 + V3(-d.Z, 0, d.X) * 4 + V3(0, F + 0.13, 0)
		k.part(ctx, "ArenaFloorEdge", CFrame.lookAt(mid, mid + d), V3(8, 0.14, (q - p).Magnitude - 2), k.tone(base, -0.16))
		-- Mosaik-Band entlang der Mauer mit Muschel-Fächern
		local inward = V3(-d.Z, 0, d.X)
		local len = (q - p).Magnitude
		local band = (p + q) / 2 + inward * 15 + V3(0, F + 0.11, 0)
		k.part(ctx, "MauerBandRand", CFrame.lookAt(band, band + d), V3(9, 0.28, len - 12), th.gold)
		k.part(ctx, "MauerBand", CFrame.lookAt(band, band + d), V3(7.6, 0.4, len - 12.6), th.mosaik[2])
		local n = math.max(2, math.floor((len - 20) / 13))
		for j = 1, n do
			local at = p + d * (10 + (j - 0.5) / n * (len - 20)) + inward * 12.2
			T.fan(k, ctx, at.X, at.Z, F + 0.33, 6.4, math.atan2(inward.Z, inward.X), if j % 2 == 0 then th.mosaik[1] else th.mosaik[3], k.tone(th.plaza, 0.25), th.gold, 1.9, 3, 0.08)
		end
	end
end

--- Mosaik in der Mitte: Sonne aus Strahlen, grosse Muschel, zwei Kämpfer-Plätze.
local function marks(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	local m = th.mosaik
	local F = F + 0.17 -- über allen Sandflecken
	local light = k.tone(th.plaza, 0.25)
	-- weite Sonne: Strahlen bis r 112, aussen ein Wasser-Ring (die Kämpfer-Plätze bleiben frei)
	T.ring(k, ctx, "SonnenRand", 0, CZ, 112, 7.4, F - 0.3, F + 0.08, 48, th.gold)
	T.ring(k, ctx, "SonnenRing", 0, CZ, 112, 5.6, F - 0.3, F + 0.13, 48, m[1])
	for i = 1, 48, 2 do
		local a = i / 48 * TAU
		local pt = CF(math.cos(a) * 112, F + 0.1, CZ + math.sin(a) * 112) * ANG(0, -a, 0)
		k.part(ctx, "SonnenRaute", pt * ANG(0, rad(45), 0), V3(3, 0.2, 3), light)
	end
	for i = 0, 23 do
		local a = i / 24 * TAU
		if math.abs(math.sin(a)) > 0.34 and math.abs(math.cos(a)) > 0.1 then -- nicht auf Kämpfer-Plätzen und Weg
			local long = i % 2 == 0
			local r1 = if long then 104 else 84
			local d = 0.062
			local tip = V3(math.cos(a) * r1, 0, CZ + math.sin(a) * r1)
			local b0 = V3(math.cos(a - d) * 48, 0, CZ + math.sin(a - d) * 48)
			local b1 = V3(math.cos(a + d) * 48, 0, CZ + math.sin(a + d) * 48)
			local c0 = V3(math.cos(a) * 48, 0, CZ + math.sin(a) * 48)
			k.tri(ctx, "SonnenStrahl", tip, b0, c0, F - 0.3, F + 0.1, if long then th.gold else m[1])
			k.tri(ctx, "SonnenStrahl", tip, c0, b1, F - 0.3, F + 0.1, if long then k.tone(th.gold, -0.14) else m[2])
		end
	end
	k.disc(ctx, "MitteRand", 0, CZ, 98, F - 0.5, F + 0.12, th.gold)
	k.disc(ctx, "Mitte", 0, CZ, 95, F - 0.5, F + 0.17, m[2])
	for i = 1, 32 do
		local a = i / 32 * TAU
		local d = TAU / 64
		k.tri(ctx, "MitteStrahl", V3(math.cos(a) * 46.4, 0, CZ + math.sin(a) * 46.4), V3(math.cos(a - d) * 31, 0, CZ + math.sin(a - d) * 31), V3(math.cos(a + d) * 31, 0, CZ + math.sin(a + d) * 31), F - 0.4, F + 0.24, if i % 2 == 0 then light else m[1])
	end
	k.disc(ctx, "Mitte", 0, CZ, 66, F - 0.4, F + 0.29, m[1])
	T.ring(k, ctx, "MitteRing", 0, CZ, 32.6, 1.5, F - 0.2, F + 0.42, 32, th.gold)
	T.ring(k, ctx, "MitteLeuchtRing", 0, CZ, 30.2, 0.9, F - 0.2, F + 0.4, 32, th.glow, NEON)
	T.fan(k, ctx, 0, CZ + 19, F + 0.3, 44, rad(-90), m[3], light, th.gold, 2.1, 9, 0.12)
	for _, sx in { -1, 1 } do
		local x = sx * 80
		k.disc(ctx, "KaempferPlatz", x, CZ, 42, F - 0.4, F + 0.14, th.gold)
		k.disc(ctx, "KaempferPlatz", x, CZ, 39.5, F - 0.4, F + 0.2, light)
		for i = 1, 8 do
			local a = i / 8 * TAU
			T.fan(k, ctx, x + math.cos(a) * 9, CZ + math.sin(a) * 9, F + 0.2, 9.4, a, m[1], m[3], th.gold, 0.7, 3, 0.08)
		end
		T.ring(k, ctx, "KaempferRing", x, CZ, 6, 0.9, F, F + 0.42, 16, th.glow, NEON)
		for j = 0, 2 do
			k.part(ctx, "KaempferPfeil", CF(x - sx * (25 + j * 4), F + 0.16, CZ) * ANG(0, rad(45), 0), V3(2.6, 0.16, 2.6), th.glow, NEON)
		end
	end
	-- Weg vom Nord-Tor zur Mitte und weiter zum Tempel
	for i = 0, 21 do
		local z = 92 + i * 9.6
		if math.abs(z - CZ) > 52 and z < 294 then
			for j = -1, 1 do
				k.part(ctx, "WegPlatte", CF(j * 7.6, F + 0.1, z), V3(6.9, 0.3, 8.6), k.tone(th.stone, if (i + j) % 2 == 0 then 0.12 else -0.04))
			end
			k.part(ctx, "WegRaute", CF(0, F + 0.2, z) * ANG(0, rad(45), 0), V3(3.4, 0.3, 3.4), if i % 2 == 0 then m[1] else m[3])
		end
	end
end

local function landmark(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	local stone = th.stone
	local cz = 340
	for i = 0, 3 do
		local hw, hd = 72 - i * 11, 33 - i * 4.5
		local y = F + i * 7
		k.rect(ctx, "TempelStufe", -hw, hw, cz - hd, cz + hd, y, y + 7, k.tone(stone, if i % 2 == 0 then 0.04 else -0.06), SOLID)
		k.rect(ctx, "TempelKante", -hw - 0.7, hw + 0.7, cz - hd - 0.7, cz + hd + 0.7, y + 5.7, y + 6.8, if i % 2 == 0 then th.gold else th.mosaik[1])
		for _, sx in { -1, 1 } do
			for j = 1, 4 - i do
				local x = sx * (15 + j * 12)
				if math.abs(x) < hw - 3 then
					k.part(ctx, "TempelRelief", CF(x, y + 2.9, cz - hd - 0.1), V3(8, 4.6, 0.8), th.mosaik[(i + j) % 2 + 1])
					T.model(ctx, "Seestern", CF(x, y + 2.9, cz - hd - 0.4) * ANG(-math.pi / 2, 0, 0), 0.8, { color = th.coral[(i + j) % #th.coral + 1] })
				end
			end
		end
	end
	local top = F + 28
	for j = 0, 18 do
		k.rect(ctx, "TempelTreppe", -10, 10, 300 + j * 1.25, 328, F + j * 1.5, math.min(top, F + (j + 1) * 1.5), k.tone(stone, 0.16), SOLID)
	end
	for _, sx in { -1, 1 } do
		k.rect(ctx, "TempelWange", sx * 12 - 2, sx * 12 + 2, 297, 310, F, F + 9, k.tone(stone, -0.12), SOLID)
		T.model(ctx, "AnglerLaterne", CF(sx * 12, F + 9, 303), 1, { shadow = true })
		k.disc(ctx, "StatuenSockel", sx * 48, 317, 13, F + 14, F + 17, th.gold, SOLID)
		T.model(ctx, "Seepferd", CF(sx * 48, F + 17, 317), 1.3, { shadow = true, color = th.shellTint })
		T.model(ctx, "MuschelSaeule", CF(sx * 30, top, 356), 1.05, { color = k.tone(stone, 0.25), shadow = true, collide = true })
		T.model(ctx, "MuschelSaeule", CF(sx * 57, F + 14, 352), 1.25, { color = k.tone(stone, 0.25), shadow = true, collide = true })
	end
	-- Riesen-Muschel als Rücken, davor die Statue
	T.model(ctx, "RiesenMuschel", CF(0, top - 6, 369), 1.5, { shadow = true, color = th.shellTint, colors = { glow_pearl = th.lamp:Lerp(WHITE, 0.3), glow_gem = th.lamp } })
	k.disc(ctx, "StatuenSockel", 0, 340, 36, top, top + 3, k.tone(stone, 0.1), SOLID)
	k.disc(ctx, "StatuenGold", 0, 340, 37.6, top + 1.6, top + 2.6, th.gold)
	T.model(ctx, th.boss, CF(0, top + 9, 340), 1.02, { shadow = true })
	local glow = k.part(ctx, "StatuenLicht", CF(0, top + 34, 310), V3(1, 1, 1), th.glow, { transparency = 1 })
	k.light(glow, th.glow, 60, 0.5)
end

--- Vier Riff-Türme an den Ecken: Fels mit offener Muschel und Perle.
local function pillars(env: any, ctx: any, rng: any)
	local k, T, th = env.k, env.T, env.th
	for i, s in { { -152, 300, 34 }, { 152, 300, 46 }, { -150, 140, 30 }, { 150, 140, 42 } } do
		local x, z, h = s[1], s[2], s[3]
		for j = 0, 4 do
			local d = 21 - j * 1.7
			k.part(ctx, "RiffTurm", CF(x, F + h * (j + 0.5) / 5, z) * ANG(0, rad(j * 27 + 12), 0), V3(d, h / 5 + 0.1, d) , k.tone(th.rock, if j % 2 == 0 then 0.1 else -0.04), { collide = true, material = if env.set.id == "Vulkan" then "Basalt" else "Rock" })
		end
		for j = 1, 9 do
			local a = j / 9 * TAU
			T.rock(k, ctx, th, rng, x + math.cos(a) * 11, F + (j % 3) * h * 0.24 - 1, z + math.sin(a) * 11, k.range(rng, 0.5, 0.85), true)
			T.plant(k, ctx, th, rng, x + math.cos(a + 0.3) * 15, F - 0.2, z + math.sin(a + 0.3) * 15, 0.8)
		end
		k.disc(ctx, "RiffPlatte", x, z, 27, F + h - 1.4, F + h, k.tone(th.rock, 0.16), SOLID)
		T.ring(k, ctx, "RiffRing", x, z, 13, 1, F + h - 1, F + h + 0.2, 16, th.gold)
		local at = CFrame.lookAt(V3(x, F + h, z), V3(0, F + h, CZ))
		T.model(ctx, "Muschel", at * CF(0, -0.4, 1), 1.35, { color = th.shell[i], shadow = true })
		local pearl = k.part(ctx, "RiffPerle", at * CF(0, 6.4, -0.4), V3(6.6, 6.6, 6.6), th.lamp, { shape = "Ball", material = "Neon" })
		k.light(pearl, th.lamp, 34, 1.2)
	end
end

--- Hohe Säulen in den Ecken mit Leucht-Streifen und Schneckenhaus-Dach.
local function corners(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	for i, p in HULL do
		local toC = (V3(0, 0, CZ) - p).Unit
		local q = p + toC * 7
		local d, y1 = 14, 58
		k.disc(ctx, "EckFuss", q.X, q.Z, d * 1.45, F, F + 5, k.tone(th.stone, -0.12), SOLID)
		k.disc(ctx, "EckSaeule", q.X, q.Z, d, F + 5, y1, k.tone(th.stone, 0.08), SOLID)
		for _, y in { F + 5, F + 44, 40 } do
			k.disc(ctx, "EckRing", q.X, q.Z, d * 1.15, y, y + 2.4, th.gold)
		end
		k.disc(ctx, "EckRing", q.X, q.Z, d * 1.08, F + 46.4, F + 52, th.mosaik[1])
		k.disc(ctx, "EckKranz", q.X, q.Z, d * 1.4, y1, y1 + 3.5, k.tone(th.stone, 0.2), SOLID)
		for j = -1, 1 do
			local dir = CFrame.lookAt(V3(q.X, 0, q.Z), V3(0, 0, CZ)) * ANG(0, j * 0.8, 0) * CF(0, 0, -d / 2)
			k.part(ctx, "EckLicht", dir * CF(0, 26, 0), V3(1.6, 22, 0.6), th.glow, NEON)
		end
		T.model(ctx, "Schneckendach", CF(q.X, y1 + 4.4, q.Z) * ANG(0, i, 0), 1.25, { color = th.canopy[1]:Lerp(WHITE, 0.15), shadow = true })
	end
end

local function zoneFloor(env: any, ctx: any, rng: any)
	local k, T, th = env.k, env.T, env.th
	local id = env.set.id
	-- Randbepflanzung (Kampfzone bleibt frei)
	for i = 1, 80 do
		local a = i / 80 * TAU
		local x, z = math.cos(a) * k.range(rng, 168, 192), CZ + math.sin(a) * k.range(rng, 118, 146)
		local ok = z > 84 and z < 300 and math.abs(x) > 34
		if z < 150 and math.abs(x) > 90 + (z - 69) * 1.4 then
			ok = false
		end
		if ok then
			T.plant(k, ctx, th, rng, x, F - 0.2, z, 1.15)
			if i % 3 == 0 then
				T.rock(k, ctx, th, rng, x + 4, F, z - 5, k.range(rng, 0.4, 0.9), true)
			end
		end
	end
	for _, sx in { -1, 1 } do
		T.bubbles(k, ctx, sx * 178, F, 175, 10, 110, 6, 3)
		T.bubbles(k, ctx, sx * 178, F, 265, 10, 110, 6, 3)
		T.bubbles(k, ctx, sx * 66, F, 296, 8, 110, 4, 2.6)
	end
	if id == "Riff" then
		T.model(ctx, "Felsbogen", CF(-176, F, 222) * ANG(0, math.pi / 2, 0), 0.62, { color = th.tint, collide = true, shadow = true })
		T.model(ctx, "Schiffswrack", CF(170, F - 1, 222) * ANG(0, 0.25, 0), 0.62, { collide = true, shadow = true })
	elseif id == "Stadt" then
		for i = 0, 5 do
			for _, sx in { -1, 1 } do
				local x, z = sx * (150 + (i % 2) * 26), 166 + i * 23
				if (i + (if sx > 0 then 1 else 0)) % 3 == 0 then
					T.model(ctx, "MuschelSaeule", CF(x, F + 3.4, z) * ANG(0, i, 0) * ANG(math.pi / 2, 0, 0), 1.2, { color = k.tone(th.stone, 0.15), collide = true, shadow = true })
				else
					T.model(ctx, "MuschelSaeule", CF(x, F, z) * ANG(0, i, rad(k.range(rng, -4, 4))), k.range(rng, 1.1, 1.6), { color = k.tone(th.stone, 0.2), collide = true, shadow = true })
				end
			end
		end
	elseif id == "Vulkan" then
		for i = 1, 11 do
			local dir = i / 11 * TAU + 0.2
			local p = V3(math.cos(dir) * 62, F + 0.1, CZ + math.sin(dir) * 54)
			for j = 1, 5 do
				dir += k.range(rng, -0.45, 0.45)
				local q = p + V3(math.cos(dir), 0, math.sin(dir)) * k.range(rng, 14, 22)
				if math.abs(q.X) > 188 or q.Z < 84 or q.Z > 300 then
					break
				end
				k.part(ctx, "LavaRiss", CFrame.lookAt((p + q) / 2, q), V3(2.4 - j * 0.3, 0.2, (q - p).Magnitude + 0.8), th.lava, NEON)
				p = q
			end
		end
		for _, sx in { -1, 1 } do
			T.model(ctx, "Schlot1", CF(sx * 172, F, 222) * ANG(0, sx, 0), 2.1, { collide = true, shadow = true })
			T.model(ctx, "Schlot2", CF(sx * 176, F, 256) * ANG(0, 2 * sx, 0), 1.6, { collide = true, shadow = true })
		end
	else
		for _, sx in { -1, 1 } do
			for j = 0, 3 do
				T.model(ctx, `Eisnadel{j % 2 + 1}`, CF(sx * (170 + j % 2 * 10), F, 178 + j * 28) * ANG(0, j, 0), k.range(rng, 1.5, 2.4), { shadow = true })
			end
		end
	end
end

local CREATURES = { { "Krabbe", 0.62 }, { "Oktopus", 0.62 }, { "Kugelfisch", 0.6 }, { "Krabbe", 0.7 }, { "FischKaiser", 0.95 }, { "Oktopus", 0.7 } }

function Arena.build(env: any, step: any, rng: any)
	local k, T, th, set, Sea = env.k, env.T, env.th, env.set, env.Sea
	local shift = CF(0, 0, Sea.arenaShift)
	local K = k.arenaKit(set, th)
	local M, Util = k.M, k.M.Util
	step("Ring", shift, function(ctx: any)
		k.arenaRing(ctx, set, th, K, rng)
	end)
	step("Mauern", shift, function(ctx: any)
		M.Walls.build(K, ctx)
	end)
	step("Tribuenen", shift, function(ctx: any)
		M.Stands.build(K, ctx)
		-- unter Wasser kein Holz: heller Stein in Mauer-Farbe
		local stone = (Enum.Material :: any)[if set.id == "Vulkan" then "Basalt" elseif set.id == "Tiefsee" then "Marble" else "Sandstone"]
		for _, d in ctx.parent:GetDescendants() do
			if d:IsA("BasePart") and (d.Material == Enum.Material.WoodPlanks or d.Material == Enum.Material.Wood) then
				d.Material = stone
				if d.Name == "StandBody" or d.Name == "StandEnd" then
					d.Color = k.tone(th.concrete, -0.1)
				elseif d.Name == "StandPost" or d.Name == "StandBeam" or d.Name == "StandBrace" or d.Name == "ParapetCap" then
					d.Color = k.tone(th.stone, 0.05)
				elseif d.Name == "StandRow" then
					d.Color = k.tone(th.stone, -0.08)
				end
			end
		end
	end)
	step("Zuschauer", nil, function(ctx: any)
		-- Meerestiere auf den Sitzbänken (Teile "Seat" der Tribünen), gleichmässig verteilt bis Sea.crowdMax
		local places: { CFrame } = {}
		for _, d in env.zone.Arena.Tribuenen:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Seat" then
				local n = math.floor(d.Size.X / 7.5)
				for j = 1, n do
					local x = ((j - 0.5) / n - 0.5) * d.Size.X + k.range(rng, -1.2, 1.2)
					table.insert(places, ctx.origin:ToObjectSpace(d.CFrame * CF(x, d.Size.Y / 2, 0)))
				end
			end
		end
		local keep = math.min(1, Sea.crowdMax / math.max(1, #places))
		local acc = 0
		for i, cf in places do
			acc += keep
			if acc < 1 then
				continue
			end
			acc -= 1
			local c = CREATURES[M.Util.int(rng, 1, #CREATURES)]
			local fish = string.sub(c[1], 1, 5) == "Fisch"
			T.model(ctx, c[1], cf * CF(0, if fish then 3 else 0, 0) * ANG(0, k.range(rng, -0.3, 0.3), 0), c[2] * k.range(rng, 0.85, 1.2), { color = th.coral[i % #th.coral + 1]:Lerp(WHITE, 0.45) })
		end
	end)
	step("Masten", shift, function(ctx: any)
		M.Masts.build(K, ctx)
	end)
	step("Anzeigetafel", shift, function(ctx: any)
		M.Board.build(K, ctx)
	end)
	step("Boden", nil, function(ctx: any)
		floor(env, ctx, rng)
		marks(env, ctx)
		-- hat eigene Schichten; ZFix würde die flachen Muster über 1 Stud hoch stapeln
		ctx.parent:SetAttribute("ZFixSkip", true)
	end)
	step("Tempel", nil, function(ctx: any)
		landmark(env, ctx)
	end)
	step("Rifftuerme", nil, function(ctx: any)
		pillars(env, ctx, rng)
		corners(env, ctx)
	end)
	step("BodenDeko", nil, function(ctx: any)
		zoneFloor(env, ctx, rng)
	end)
	step("MauerDeko", shift, function(ctx: any)
		for _, e in K.A.edges do
			local n = math.max(1, math.floor(e.length / 19))
			for i = 1, n do
				local s = (i - 0.5) / n * e.length
				local cf = Util.edgeCf(e, s, K.top - 0.3, K.wt / 2)
				if i % 2 == 0 then
					T.model(ctx, "KoralleAst2", cf * ANG(0, i, 0), 1.1, { color = th.coral[i % #th.coral + 1] })
				else
					T.model(ctx, "Muschel", cf * ANG(0, 0, 0), 0.62, { color = th.shell[i % #th.shell + 1] })
					k.part(ctx, "MauerPerle", cf * CF(0, 2.6, -0.3), V3(2.6, 2.6, 2.6), th.lamp, { shape = "Ball", material = "Neon" })
				end
			end
		end
		-- Innenseite: Mosaik-Band mit Seesternen, darunter Muschel-Schalen mit Korallen
		for _, e in K.A.edges do
			if string.sub(e.name, 1, 5) == "Glass" or e.name == "North" then
				continue
			end
			local n = math.max(1, math.floor(e.length / 27))
			local seg = e.length / n
			for i = 1, n do
				local s = (i - 0.5) * seg
				k.part(ctx, "MauerGurtRand", Util.edgeCf(e, s, 26, -0.1), V3(seg, 5.6, 0.9), th.gold)
				k.part(ctx, "MauerGurt", Util.edgeCf(e, s, 26, -0.25), V3(seg, 4.2, 1), th.mosaik[1])
				T.model(ctx, "Seestern", Util.edgeCf(e, s, 26, -0.8) * ANG(-math.pi / 2, 0, 0), 0.8, { color = if i % 2 == 0 then th.gold else k.tone(th.plaza, 0.3) })
				if i % 2 == 1 and e.name ~= "South" and math.abs(s - e.length / 2) > 20 then
					local y = 2 + (i % 4) * 3
					T.model(ctx, "Muschel", Util.edgeCf(e, s, y, -3.4), 0.72, { color = th.shell[i % #th.shell + 1] })
					T.model(ctx, if i % 4 == 1 then "KoralleAst1" else "Anemone1", Util.edgeCf(e, s, y + 1.6, -4), 0.9, { color = th.coral[(i + #e.name) % #th.coral + 1] })
				end
			end
		end
		-- Anglerfisch-Köpfe an den Schrägen, Türme an den Enden der Nord-Seite
		for _, name in { "NorthEast", "SouthEast", "SouthWest", "NorthWest" } do
			local e = Util.edge(K, name)
			if e then
				local cf = Util.edgeCf(e, e.length / 2, 92, K.wt + 12)
				T.model(ctx, "AnglerKopf", cf * ANG(-0.25, 0, 0), 0.95, { shadow = true })
			end
		end
		for _, sx in { -1, 1 } do
			T.tower(k, ctx, th, sx * 213, -0.4, 140, 19, 72)
			T.tower(k, ctx, th, sx * 96, -0.4, 46, 13, 58)
		end
	end)
end

return Arena
