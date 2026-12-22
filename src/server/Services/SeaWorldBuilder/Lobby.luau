--!strict
--[[
	SeaWorldBuilder/Lobby – Lobby unter der Luftblase: Platz mit Muschel-Mosaik, Kraken-Portal mit Strudel, Eier-Tribüne mit
	offenen Muscheln, Riesen-Muschel mit Perle, Stationen (Original in Zonen-Farben), Brunnen, Türme, Laternen.
]]

local Lobby = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local SOLID = { collide = true }
local NEON = { material = "Neon" }

--- Rinne mit leuchtendem Wasser, Goldrand.
local function channel(k: any, ctx: any, th: any, x0: number, z0: number, x1: number, z1: number, w: number)
	local S = k.M.Util.strip
	S(ctx, "RinneRand", x0, z0, x1, z1, 0, w + 1.2, -0.4, 0.2, th.gold)
	S(ctx, "RinneWasser", x0, z0, x1, z1, 0, w, -0.4, 0.26, th.glow, nil, { material = "Neon", transparency = 0.15 })
end

local function mosaic(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	local m = th.mosaik
	local light = k.tone(th.plaza, 0.3)
	-- Medaillon um das Portal
	k.disc(ctx, "Medaillon", 0, 0, 100, -0.6, 0.1, th.gold)
	k.disc(ctx, "Medaillon", 0, 0, 97, -0.6, 0.16, m[2])
	for i = 1, 24 do
		local a = i / 24 * TAU
		local d = TAU / 48
		local tip = V3(math.cos(a) * 47, 0, math.sin(a) * 47)
		local b0 = V3(math.cos(a - d) * 26, 0, math.sin(a - d) * 26)
		local b1 = V3(math.cos(a + d) * 26, 0, math.sin(a + d) * 26)
		k.tri(ctx, "MedaillonStrahl", tip, b0, b1, -0.4, 0.24, if i % 2 == 0 then light else m[1])
	end
	for i = 1, 12 do
		local a = (i + 0.5) / 12 * TAU
		T.fan(k, ctx, math.cos(a) * 36.5, math.sin(a) * 36.5, 0.24, 9.6, a, m[3], light, th.gold, 1.5, 5, 0.1)
	end
	k.disc(ctx, "Medaillon", 0, 0, 58, -0.4, 0.3, light)
	T.ring(k, ctx, "MedaillonRing", 0, 0, 28.4, 1.3, -0.2, 0.42, 32, th.gold)
	T.ring(k, ctx, "MedaillonWasser", 0, 0, 26, 2.6, -0.2, 0.38, 32, th.glow, { material = "Neon", transparency = 0.15 })
	-- Wege: Süden zur Arena, Norden zur Tribüne, Westen und Osten zu den Nischen
	local function path(dx: number, dz: number, from: number, to: number, w: number)
		local n = math.floor((to - from) / 9)
		local step = (to - from) / n
		local px, pz = -dz, dx
		k.M.Util.strip(ctx, "WegRand", dx * from, dz * from, dx * to, dz * to, 0, w + 1.6, -0.5, 0.12, th.gold)
		k.M.Util.strip(ctx, "Weg", dx * from, dz * from, dx * to, dz * to, 0, w, -0.5, 0.17, light)
		for i = 1, n do
			local s = from + (i - 0.5) * step
			k.part(ctx, "WegRaute", CF(dx * s, 0.1, dz * s) * ANG(0, rad(45), 0), V3(4.6, 0.3, 4.6), if i % 2 == 0 then m[1] else m[3])
			k.part(ctx, "WegRauteKern", CF(dx * s, 0.14, dz * s) * ANG(0, rad(45), 0), V3(2, 0.34, 2), th.gold)
			for _, q in { -1, 1 } do
				k.part(ctx, "WegStein", CF(dx * s + px * q * (w / 2 - 1.5), 0.1, dz * s + pz * q * (w / 2 - 1.5)), V3(1.9, 0.26, 1.9), m[2])
			end
		end
	end
	path(0, -1, 50.5, 80, 15)
	path(1, 0, 50.5, 88, 15)
	path(-1, 0, 50.5, 90, 15)
	-- Wellen-Band am Rand und Muschel-Felder in den Ecken
	for _, sx in { -1, 1 } do
		channel(k, ctx, th, sx * 84, -54, sx * 84, -10, 1.6)
		channel(k, ctx, th, sx * 84, 10, sx * 84, 29, 1.6)
		channel(k, ctx, th, sx * 60.5, -55, sx * 84, -55, 1.6)
		for i = 0, 2 do
			for j = 0, 2 do
				local x, z = sx * (58 + i * 10), -20 - j * 11
				if x * x + z * z > 58 * 58 and not (math.abs(math.abs(x) - 53) < 13 and math.abs(z + 39) < 13) then
					T.fan(k, ctx, x, z, 0.02, 7.4, if (i + j) % 2 == 0 then rad(-90) else rad(90), m[1], light, th.gold, 2, 5)
				end
			end
			T.fan(k, ctx, sx * (58 + i * 11), 24 + (2 - i) * 7, 0.02, 9, rad(-90), m[3], light, th.gold, 2, 5)
		end
		-- Vorplatz der Tribüne
		for i = 0, 3 do
			T.fan(k, ctx, sx * (17 + i * 13), -66, 0.02, 9, rad(-90), if i % 2 == 0 then m[1] else m[3], light, th.gold, 2, 5)
		end
	end
end

local function portal(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	local face = CF(0, 0.3, 0) * ANG(0, math.pi, 0) -- Schauseite nach Süden (Ankunft)
	local colors: any = nil
	local id = env.set.id
	if id == "Stadt" then
		colors = { skin = Color3.fromHex("#3FA88A"), skin2 = Color3.fromHex("#2A8570"), spot = Color3.fromHex("#8FE0B8"), under = Color3.fromHex("#F2EBC0"), fin = Color3.fromHex("#66C8A0"), stone = k.tone(th.stone, 0.2), stone2 = th.stone, teal = th.mosaik[2] }
	elseif id == "Vulkan" then
		colors = { skin = Color3.fromHex("#C2362E"), skin2 = Color3.fromHex("#8E2230"), spot = Color3.fromHex("#FF9A3D"), under = Color3.fromHex("#FFC08A"), fin = Color3.fromHex("#E0603A"), stone = th.stone, stone2 = k.tone(th.stone, -0.2), teal = th.lava, glow_gem = th.lava }
	elseif id == "Tiefsee" then
		colors = { skin = Color3.fromHex("#6A5AE0"), skin2 = Color3.fromHex("#4A3CB8"), spot = Color3.fromHex("#7FF0FF"), under = Color3.fromHex("#D8E4FF"), fin = Color3.fromHex("#8F7FF5"), stone = k.tone(th.stone, 0.25), stone2 = th.stone, teal = th.mosaik[1], gold = Color3.fromHex("#FFD86A") }
	end
	T.model(ctx, "KrakenPortal", face, 1, { colors = colors, shadow = true })
	-- begehbarer Sockel und feste Mitte (die Netze selbst haben keine Kollision)
	for i, d in { 43, 37, 31 } do
		k.disc(ctx, "PortalSockel", 0, 0, d, 0.3 + (i - 1) * 1.2, 0.25 + i * 1.2, WHITE, { collide = true, transparency = 1 })
	end
	-- Strudel im Ring: Schlund, Spiral-Arme, heller Kern
	local swirl = Instance.new("Model")
	swirl.Name = "Strudel"
	local c = CF(0, 17.8, 0)
	local sctx = k.M.Blocks.sub(ctx, swirl, nil)
	local wall = c * ANG(0, math.pi / 2, 0)
	k.part(sctx, "StrudelSchlund", wall, V3(0.8, 23, 23), k.tone(th.portal, -0.35), { shape = "Cylinder", material = "Neon", transparency = 0.12 })
	for _, sz in { -1, 1 } do
		for arm = 1, 5 do
			for j = 0, 8 do
				local r = 10.6 - j * 1.12
				local a = arm / 5 * TAU + j * 0.36 * sz
				local p = c * CF(math.cos(a) * r, math.sin(a) * r, sz * (0.6 + j * 0.06))
				k.part(sctx, "StrudelArm", p * ANG(0, 0, a + math.pi / 2 - 0.42 * sz), V3(4.4 - j * 0.26, 1.7 - j * 0.12, 0.3), th.portalGlow:Lerp(th.portal, j % 2 * 0.35), { material = "Neon", transparency = 0.1 + j * 0.02 })
			end
		end
	end
	local core = k.part(sctx, "StrudelKern", wall, V3(2.2, 5, 5), WHITE, { shape = "Cylinder", material = "Neon" })
	k.light(core, th.portalGlow, 34, 0.5)
	swirl.WorldPivot = ctx.origin * c
	swirl:SetAttribute("SeaAnim", "wheel")
	swirl:SetAttribute("SeaSpeed", 40)
	swirl.Parent = ctx.parent
end

local function eggClams(env: any, ctx: any)
	local k, T, th = env.k, env.T, env.th
	local L = k.M.Map.getLayout().tribune
	for i, slots in L.slots do
		local tier = L.tiers[i]
		for _, slot in slots do
			local p = V3(slot.x, tier.top + 0.35, slot.z)
			local at = CFrame.lookAt(p, V3(L.center.x, p.Y, L.center.z))
			T.model(ctx, "Muschel", at * CF(0, 0, 0.6), slot.disc * 1.08 / 9.2, { color = th.shell[i], shadow = true })
			for q = -1, 1, 2 do
				k.part(ctx, "MuschelPerle", at * CF(q * slot.disc * 0.66, 0.5, -slot.disc * 0.36), V3(1, 1, 1) * slot.disc * 0.13, th.lamp, { shape = "Ball", material = "Neon" })
			end
		end
	end
end

local function tribuneDeco(env: any, ctx: any, info: any)
	local k, T, th = env.k, env.T, env.th
	local L = k.M.Map.getLayout().tribune
	local at = info.at
	-- Riesen-Muschel mit Perle in der Mitte der Rückwand
	local c = at(info.r0 - 5, 0, L.top)
	T.model(ctx, "RiesenMuschel", CF(c.X, L.top + 3.5, c.Z) * ANG(0, math.pi, 0), 0.98, { shadow = true, color = th.shellTint, colors = { glow_pearl = th.lamp:Lerp(WHITE, 0.3), glow_gem = th.lamp } })
	local pearlLight = k.part(ctx, "PerlenLicht", CF(c.X, L.top + 16, c.Z + 11), V3(1, 1, 1), th.lamp, { transparency = 1 })
	k.light(pearlLight, th.lamp, 50, 0.6)
	-- Säulen und Banner vor der Rückwand
	for i = -5, 5 do
		if math.abs(i) >= 2 then
			local a = i * L.halfAngle / 5.25
			local p = at(info.r0 - 4, a, L.top)
			T.model(ctx, "MuschelSaeule", CF(p) * ANG(0, -a, 0), 1.02, { color = k.tone(th.stone, 0.25), shadow = true })
			if i ~= 5 and i ~= -5 then
				local b = a + (if i > 0 then 1 else -1) * L.halfAngle / 10.5
				local q = at(info.r0 - 1, b, L.top + 2)
				T.model(ctx, "MuschelBanner", CF(q) * ANG(0, -b + math.pi, 0), 1.35, { color = th.banner:Lerp(WHITE, 0.25) })
			end
		end
	end
	-- Kronen aus Korallen auf der Mauer
	for i = -9, 9 do
		if math.abs(i) >= 3 then
			local p = at(info.r0 + 3, i * L.halfAngle / 9.4, info.top + 1.3)
			T.model(ctx, if i % 2 == 0 then "KoralleAst1" else "KoralleFaecher1", CF(p) * ANG(0, -i * L.halfAngle / 9.4, 0), if i % 2 == 0 then 1.5 else 0.95, { color = th.coral[(i + 9) % #th.coral + 1] })
		end
	end
	-- Fronten der Stufen: Muscheln und Seesterne
	for t, tier in L.tiers do
		local n = 5 + t * 2
		for i = 1, n do
			local a = -L.halfAngle + (i - 0.5) * 2 * L.halfAngle / n
			local near = false
			for _, aisle in L.aisles do
				if math.abs(a - aisle) * tier.front < 9 then
					near = true
				end
			end
			if not near then
				local y = (tier.base + tier.top) / 2 - 0.4
				local p = at(tier.front - 0.1, a, y)
				local face = CFrame.lookAt(p, V3(L.center.x, y, L.center.z))
				k.part(ctx, "StufenRelief", face, V3(5.6, tier.rise * 0.62, 0.7), k.tone(th.mosaik[(t + i) % 2 + 1], 0.05))
				T.model(ctx, "Seestern", face * CF(0, 0, -0.3) * ANG(-math.pi / 2, 0, 0), 0.8 + 0.1 * tier.rise / 4, { color = th.coral[(i + t) % #th.coral + 1] })
			end
		end
		-- Lampen-Perlen an den Seiten der Stufen
		for _, sx in { -1, 1 } do
			local p = at(tier.front + 2, sx * (L.halfAngle + 3 / tier.front), tier.top + 3)
			k.disc(ctx, "PerlenFuss", p.X, p.Z, 4.4, p.Y, p.Y + 1, th.gold)
			k.part(ctx, "SeitenPerle", CF(p.X, p.Y + 2.6, p.Z), V3(3.6, 3.6, 3.6), th.lamp, { shape = "Ball", material = "Neon" })
		end
	end
end

local function fountain(env: any, ctx: any, x: number, z: number)
	local k, T, th = env.k, env.T, env.th
	k.disc(ctx, "BrunnenRand", x, z, 25, 0, 1.2, k.tone(th.stone, -0.06), SOLID)
	k.disc(ctx, "BrunnenRand", x, z, 22.5, 1.2, 3, th.stone, SOLID)
	T.ring(k, ctx, "BrunnenGold", x, z, 10.7, 1.7, 3, 3.5, 20, th.gold)
	k.disc(ctx, "BrunnenWasser", x, z, 19.8, 3, 3.25, th.water, { material = "Neon", transparency = 0.25 })
	k.disc(ctx, "BrunnenSockel", x, z, 8, 3, 6, k.tone(th.stone, 0.12), SOLID)
	k.disc(ctx, "BrunnenGold", x, z, 8.8, 5.6, 6.3, th.gold)
	T.model(ctx, "Ichthyosaurus_statue", CF(x, 8.4, z) * ANG(0, math.pi + math.atan2(x, 90) * 0.5, 0), 0.72, { shadow = true })
	for i = 1, 6 do
		local a = i / 6 * TAU
		T.model(ctx, "Muschel", CF(x + math.cos(a) * 11.6, 2.9, z + math.sin(a) * 11.6) * ANG(0, -a - math.pi / 2, 0), 0.24, { color = th.shell[i % #th.shell + 1] })
	end
	T.bubbles(k, ctx, x, 3.5, z, 13, 16, 5, 1)
end

function Lobby.build(env: any, step: any, rng: any)
	local k, T, th, set = env.k, env.T, env.th, env.set
	local info: any = nil
	step("Plaza", nil, function(ctx: any)
		k.lobbyPlaza(ctx, th)
		for _, d in ctx.parent:GetChildren() do
			if string.sub(d.Name, 1, 11) == "PortalField" or d.Name == "PlazaLine" then
				d:Destroy()
			end
		end
		-- Mauer-Krone mit Perlen
		for _, d in ctx.parent:GetChildren() do
			if d.Name == "PlazaWall" then
				local cap = d:Clone()
				cap.Name, cap.Color, cap.CanCollide = "PlazaWallKrone", th.gold, false
				cap.Size = V3(d.Size.X + 0.8, 0.7, d.Size.Z + 0.8)
				cap.CFrame = d.CFrame * CF(0, d.Size.Y / 2 + 0.3, 0)
				cap.Parent = ctx.parent
			end
		end
	end)
	step("Mosaik", nil, function(ctx: any)
		mosaic(env, ctx)
		-- fest, damit Füsse und Flossen auf dem Muster stehen und nicht darin versinken
		for _, d in ctx.parent:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = true
				d.CanQuery = true
			end
		end
	end)
	step("Portal", nil, function(ctx: any)
		portal(env, ctx)
	end)
	step("Tribuene", nil, function(ctx: any)
		info = k.lobbyTribune(ctx, set, th)
	end)
	step("Eier", nil, function(ctx: any)
		k.lobbyEggs(ctx, th, set.id)
	end)
	step("EierMuscheln", nil, function(ctx: any)
		eggClams(env, ctx)
	end)
	step("TribuenenDeko", nil, function(ctx: any)
		tribuneDeco(env, ctx, info)
	end)
	step("Stationen", nil, function(ctx: any)
		k.benches(ctx, th)
		k.buildStations(set.id, ctx.parent, false, true) -- 22.12.2026: Park-Portal echt
		local old = ctx.parent:FindFirstChild("Rueckportal")
		if old then
			old:Destroy() -- ersetzt durch das Kraken-Portal
		end
	end)
	step("Glaswand", nil, function(ctx: any)
		k.glassWall(ctx, th)
	end)
	step("Deko", nil, function(ctx: any)
		for _, sx in { -1, 1 } do
			fountain(env, ctx, sx * 53, -39)
			-- Seepferd-Statuen links und rechts vom Weg zur Tribüne
			k.disc(ctx, "StatuenSockel", sx * 30, -57, 11, 0, 2.4, th.stone, SOLID)
			k.disc(ctx, "StatuenGold", sx * 30, -57, 11.8, 1.9, 2.5, th.gold)
			T.model(ctx, "Seepferd", CF(sx * 30, 2.5, -57) * ANG(0, math.pi + sx * 0.35, 0), 0.95, { shadow = true, color = th.shellTint })
			T.tower(k, ctx, th, sx * 104, -0.5, -50, 15, 34)
			T.tower(k, ctx, th, sx * 122, -0.5, -118, 17, 44)
			T.tower(k, ctx, th, sx * 84, -0.5, 49, 12, 26)
			for _, s in { { 24, 50 }, { 58, 12 }, { 58, -14 }, { 79, -50 }, { 41, 34 } } do
				local x, z = sx * s[1], s[2]
				T.model(ctx, "AnglerLaterne", CF(x, 0, z) * ANG(0, math.atan2(x, z), 0), 0.92, { shadow = true })
			end
			for _, s in { { 72, 30 }, { 86, -22 } } do
				T.model(ctx, "MuschelBanner", CF(sx * s[1], 0, s[2]) * ANG(0, sx * math.pi / 2, 0), 1.1, { color = th.banner:Lerp(WHITE, 0.2), shadow = true })
			end
			-- Beete mit Pflanzen
			for _, s in { { 79, -36 }, { 79, 22 }, { 66, -66 } } do
				k.disc(ctx, "BeetRand", sx * s[1], s[2], 9.5, 0, 1.6, th.stone, SOLID)
				k.disc(ctx, "InselSand", sx * s[1], s[2], 8.2, 1.6, 1.8, th.lip)
				for j = 1, 3 do
					local a = j / 3 * TAU
					T.plant(k, ctx, th, rng, sx * s[1] + math.cos(a) * 2.2, 1.7, s[2] + math.sin(a) * 2.2, 0.55)
				end
			end
		end
		-- Muschel-Dach hinter dem Park-Portal, Taucherglocke über der Fusions-Maschine
		T.model(ctx, "RiesenMuschel", CF(-116, 2, -1) * ANG(0, -math.pi / 2, 0), 0.52, { shadow = true, color = th.shellTint, colors = { glow_pearl = th.lamp:Lerp(WHITE, 0.3), glow_gem = th.lamp } })
		T.model(ctx, "Taucherglocke", CF(104, 46, 0), 1.15, { shadow = true })
	end)
end

return Lobby
