--!strict
--[[
	SantaFx – die vier Attacken von Santa Claus Rex (21.12.2026), gezeichnet mit dem Teile-Vorrat von RaidFxDraw.
	RaidFx ruft attack(e, t, span) in jedem Bild auf: t < 0 = Ausholen (ab -1,5 s), t >= 0 = Einschlag bis SantaFx.life.
	e.points = Mitte jedes Dinos der Gruppe. Raum wie in RaidFx: Boss bei x = -86, Gruppe bei +x, aufgereiht entlang z.
]]
local SantaFx = {}
SantaFx.life = { PresentRain = 1.15, BlizzardBreath = 1.3, CandyCaneSlam = 1.05, SleighRide = 1.35 }

local V, rgb = Vector3.new, Color3.fromRGB
local UP, TAU = Vector3.yAxis, math.pi * 2
local PLASTIC = Enum.Material.SmoothPlastic
local WHITE, SNOW, ICE = rgb(255, 255, 255), rgb(226, 247, 255), rgb(120, 214, 255)
local RED, DARK_RED, GREEN = rgb(222, 30, 44), rgb(150, 16, 30), rgb(38, 176, 82)
local GOLD, BROWN, WOOD = rgb(255, 196, 52), rgb(134, 88, 50), rgb(107, 63, 29)
local PAPER = { RED, rgb(47, 143, 224), GREEN, rgb(214, 75, 208), GOLD }
local BULBS = { rgb(255, 70, 70), rgb(80, 255, 120), rgb(90, 180, 255), rgb(255, 214, 80) }

local function unit(x: number): number
	return math.clamp(x, 0, 1)
end
local function out(x: number, power: number): number
	return 1 - (1 - unit(x)) ^ power
end

function SantaFx.new(draw: any, lite: boolean)
	local fx = {}

	-- Geschenk mit Schleifenband (3 Teile, mit Schleife 5)
	local function present(cf: CFrame, size: number, index: number, fade: number, bow: boolean?)
		local paper = PAPER[(index - 1) % #PAPER + 1]
		local ribbon = if paper == GOLD then RED else GOLD
		draw.part(cf, V(size, size, size), paper, fade, nil, PLASTIC)
		draw.part(cf, V(size * 1.04, size * 1.04, size * 0.2), ribbon, fade, nil, PLASTIC)
		draw.part(cf, V(size * 0.2, size * 1.04, size * 1.04), ribbon, fade, nil, PLASTIC)
		if bow then
			for k = -1, 1, 2 do
				draw.part(cf * CFrame.new(k * size * 0.2, size * 0.62, 0) * CFrame.Angles(0, 0, k * 0.6),
					V(size * 0.36, size * 0.2, size * 0.22), ribbon, fade, nil, PLASTIC)
			end
		end
	end

	local function snow(center: Vector3, radius: number, height: number, t: number, fade: number)
		local n = if lite then 6 else 14
		for i = 1, n do
			local a = i * 2.4 + t * (1.2 + i % 3)
			local y = (i / n * height + t * 9) % height
			draw.orb(center + V(math.cos(a) * radius, y, math.sin(a) * radius), 1.6 + i % 3 * 0.7, SNOW, fade)
		end
	end

	-- 1. Present Rain: Geschenke fallen vom Himmel und platzen (3 Treffer, darum leicht nacheinander)
	local function rain(e: any, t: number, base: Vector3, span: number)
		local n = if lite then 5 else 8
		for i = 1, n do
			local z = (i - (n + 1) / 2) / (n / 2) * (span + 12)
			local point = base + V((i % 3 - 1) * 13, 0, z)
			local at = (i % 3) * 0.12
			local s = t - at
			local size = (if i % 2 == 0 then 11 else 8.5)
			if s < 0 then
				if s > -0.75 then
					local u = unit(1 + s / 0.75)
					local p = point + UP * (150 * (1 - u * u) + size / 2)
					present(CFrame.new(p) * CFrame.Angles(i + u * 3, i * 2, u * 4), size, i, 0, not lite)
					draw.line(p + UP * size, p + UP * (size + 26 * u), 1.6, GOLD, 0.35)
				end
				draw.orb(point, 4 + 3 * math.sin(t * 18 + i), PAPER[(i - 1) % #PAPER + 1], 0.35)
			elseif s < 0.8 then
				local u = s / 0.8
				local color = PAPER[(i - 1) % #PAPER + 1]
				draw.orb(point + UP * 5, size * (1.2 + 2.4 * out(u, 3)), WHITE, 0.1 + u * 2.2)
				draw.orb(point + UP * 5, size * (1.6 + 3 * out(u, 3)), color, 0.45 + u * 0.8)
				for j = 1, if lite then 2 else 5 do
					local a = j * TAU / 5 + i
					local dir = V(math.cos(a), 0, math.sin(a)) * (30 * out(u, 2))
					draw.part(CFrame.new(point + dir + UP * (6 + 70 * u * (1 - u))) * CFrame.Angles(a + u * 9, j, u * 7),
						V(2.6, 2.6, 0.6), if j % 2 == 0 then GOLD else color, u ^ 3, nil, PLASTIC)
				end
			end
		end
	end

	-- 2. Blizzard Breath: Schneesturm aus dem Maul, danach stehen die Dinos kurz im Eisblock
	local function blizzard(e: any, t: number, base: Vector3, span: number)
		local source = e.from
		if t < -0.45 then
			local u = unit((t + 1.5) / 1.05)
			draw.orb(source, 4 + 15 * u, WHITE, 0.65 - 0.5 * u)
			draw.orb(source, 9 + 21 * u, ICE, 0.86 - 0.3 * u)
			snow(source - UP * 14, 26 - 14 * u, 28, t * 2, 0.25)
			return
		end
		if t < 0.55 then
			local n = if lite then 16 else 38
			local reach = out((t + 0.45) / 0.4, 2)
			local fade = unit((t - 0.2) / 0.35)
			for i = 1, n do
				local u = ((i * 0.618 + t * 2.1) % 1) * reach
				local a = i * 2.4 + t * 5
				local wide = V(0, 9 + math.sin(a) * 15 * u, math.cos(a) * (span + 16) * u)
				local p = source:Lerp(base, u) + wide
				if i % 3 == 0 then
					draw.orb(p, 3 + 8 * u, if i % 2 == 0 then WHITE else SNOW, 0.2 + 0.8 * fade)
				else
					draw.line(p, p + (base - source).Unit * (9 + 9 * u), 0.9 + 1.4 * u, if i % 2 == 0 then ICE else SNOW, 0.15 + 0.85 * fade)
				end
			end
		end
		if t >= 0 then
			local grow = out(t / 0.16, 3)
			local fade = unit((t - 0.95) / 0.3)
			for i, point in e.points do
				local p = V(point.X, base.Y, point.Z)
				local h = math.max(13, (point.Y - base.Y) * 2.1) * grow
				draw.part(CFrame.new(p + UP * h * 0.5) * CFrame.Angles(0, i * 0.7, 0), V(h * 0.82, h, h * 0.95), ICE, 0.62 + 0.38 * fade, nil, Enum.Material.Glass)
				for j = 1, if lite then 3 else 6 do
					local a = j * TAU / (if lite then 3 else 6) + i
					local foot = p + V(math.cos(a), 0, math.sin(a)) * h * 0.6
					local spike = h * (0.45 + 0.2 * (j % 2))
					draw.part(CFrame.new(foot + UP * spike * 0.45) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.35),
						V(h * 0.13, spike, h * 0.13), if j % 2 == 0 then SNOW else ICE, 0.12 + 0.88 * fade)
				end
			end
			draw.ring(base, 12 + 40 * out(t / 0.7, 2), span + 40 * out(t / 0.7, 2), 2.6, SNOW, unit(t / 0.7) ^ 2)
		end
	end

	-- 3. Candy Cane Slam: eine riesige Zuckerstange kippt längs über die ganze Reihe
	local function cane(e: any, t: number, base: Vector3, span: number)
		if t < -0.95 then
			return
		end
		local length = span * 2 + 58
		local foot = base + V(0, 3, -span - 30)
		local rise = out((t + 0.95) / 0.35, 3)
		local fall = unit((t + 0.42) / 0.42) ^ 3
		local angle = math.rad(88 * (1 - fall))
		local fade = unit((t - 0.6) / 0.4)
		local bounce = if t > 0 and t < 0.25 then math.sin(t / 0.25 * math.pi) * 0.06 else 0
		local pivot = CFrame.new(foot) * CFrame.Angles(-(angle + bounce), 0, 0)
		local n = if lite then 8 else 13
		local step = length / n
		if fade < 1 then
			for i = 1, n do
				local z = (i - 0.5) * step * rise
				draw.part(pivot * CFrame.new(0, 0, z) * CFrame.Angles(0, 0, i * 0.4), V(9, 9, step * 1.02 * rise), if i % 2 == 0 then WHITE else RED, fade, nil, PLASTIC)
			end
			-- Haken
			for i = 1, 5 do
				local a = i / 5 * math.pi
				local c = pivot * CFrame.new(-11 * (1 - math.cos(a)), 0, length * rise + 11 * math.sin(a)) * CFrame.Angles(0, -a, 0)
				draw.part(c, V(9, 9, 8.6), if i % 2 == 0 then RED else WHITE, fade, nil, PLASTIC)
			end
		end
		if t >= 0 then
			local u = unit(t / 0.75)
			for side = -1, 1, 2 do
				local x = side * (8 + 44 * out(u, 2))
				draw.line(base + V(x, 0, -span - 24), base + V(x, 0, span + 24), 4 * (1 - u), if side == 1 then WHITE else RED, u ^ 2)
			end
			local shards = if lite then 8 else 22
			for i = 1, shards do
				local z = (i / shards * 2 - 1) * (span + 18)
				local side = if i % 2 == 0 then 1 else -1
				local p = base + V(side * (6 + (20 + i % 5 * 6) * out(u, 2)), 60 * u * (1 - u) * (0.6 + i % 4 * 0.25), z)
				draw.part(CFrame.new(p) * CFrame.Angles(i + 9 * t, i, 7 * t), V(3.4, 3.4, 4.6), if i % 3 == 0 then WHITE else RED, u ^ 3, nil, PLASTIC)
			end
			draw.orb(base + UP * 5, 26 + 40 * out(u, 3), WHITE, 0.35 + u * 1.6)
		end
	end

	-- Schlitten nach dem Entwurf (entwurf.py `sleigh`), Bug zeigt nach -Z. Handy: nur die grossen Formen.
	local function sleigh(o: CFrame, s: number, fade: number)
		local function box(x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, neon: boolean?, tilt: CFrame?)
			draw.part(o * CFrame.new(x * s, y * s, z * s) * (tilt or CFrame.identity), V(sx, sy, sz) * s, color, fade, nil, if neon then nil else PLASTIC)
		end
		box(0, 0.95, -0.1, 2.2, 0.22, 3.9, DARK_RED)
		for k = -1, 1, 2 do
			box(k * 1.12, 0.12, -0.2, 0.2, 0.2, 4.4, GOLD)
			box(k * 1.12, 0.62, -2.75, 0.2, 0.2, 1.3, GOLD, nil, CFrame.Angles(0.95, 0, 0))
			box(k * 1.12, 1.5, -1.0, 0.18, 1.2, 2.3, RED)
			box(k * 1.12, 1.85, 1.05, 0.18, 1.9, 1.9, RED)
			box(k * 1.12, 2.2, -1.0, 0.36, 0.24, 2.4, SNOW)
			box(k * 1.12, 2.9, 1.05, 0.36, 0.24, 2.0, SNOW)
			box(k * 1.2, 3.15, -2.05, 0.4, 0.45, 0.4, rgb(255, 210, 122), true)
			if not lite then
				box(k * 1.12, 0.55, -1.2, 0.14, 0.9, 0.14, GOLD)
				box(k * 1.12, 0.55, 1.2, 0.14, 0.9, 0.14, GOLD)
				box(k * 1.22, 1.15, -0.2, 0.08, 0.12, 3.7, GOLD)
				box(k * 1.2, 2.6, -2.05, 0.12, 0.8, 0.12, GOLD)
				for i = 0, 5 do
					box(k * 1.32, 1.95 + (if i > 2 then 0.65 else 0) - 0.18 * (i % 2), -2 + i * 0.75, 0.24, 0.24, 0.24, BULBS[i % 4 + 1], true)
				end
			end
		end
		box(0, 1.8, -2.55, 2.25, 1.6, 0.24, RED)
		box(0, 2.62, -2.5, 2.45, 0.2, 0.36, GOLD)
		box(0, 1.85, -2.72, 1.0, 1.0, 0.14, GREEN)
		box(0, 1.85, -2.78, 0.46, 0.46, 0.14, RED, true, CFrame.Angles(0, 0, math.pi / 4))
		box(0, 2.35, 2.12, 2.35, 2.5, 0.24, RED)
		box(0, 3.7, 2.3, 2.5, 0.28, 0.42, SNOW)
		box(0, 1.4, 0.35, 2.05, 0.6, 0.8, WOOD)
		draw.part(o * CFrame.new(-0.1 * s, 2.35 * s, 1.35 * s), Vector3.one * (1.95 * s), BROWN, fade, Enum.PartType.Ball, PLASTIC)
		present(o * CFrame.new(0.1 * s, 3.55 * s, 1.35 * s) * CFrame.Angles(0, 0.6, 0.17), 0.75 * s, 5, fade)
		present(o * CFrame.new(-0.45 * s, 1.55 * s, -1.15 * s) * CFrame.Angles(0, -0.3, 0), 0.95 * s, 2, fade)
		present(o * CFrame.new(0.5 * s, 1.5 * s, -1.35 * s) * CFrame.Angles(0, 0.25, 0), 0.85 * s, 4, fade)
	end

	-- 4. Super Sleigh Ride: der Schlitten rast quer durch die Arena über die ganze Reihe
	local function ride(e: any, t: number, base: Vector3, span: number)
		-- Bahn auf dem Boden
		if t < 0.25 then
			local u = unit((t + 1.5) / 1.2)
			local far = 150 * u
			for k = -1, 1, 2 do
				draw.line(base + V(k * 17, 0, -far), base + V(k * 17, 0, far), 1.4 + u, if k == 1 then RED else GREEN, 0.25 + 0.3 * math.sin(t * 22))
			end
			for i = 1, 4 do
				local z = ((i / 4 + t * 0.9) % 1 * 2 - 1) * far
				for k = -1, 1, 2 do
					draw.line(base + V(k * 11, 0, z - 9), base + V(0, 0, z), 1.8, GOLD, 0.3)
				end
			end
		end
		if t < -0.75 then
			return
		end
		local z = t * 215
		local fade = unit((t - 0.75) / 0.2)
		local hop = math.abs(math.sin(t * 9)) * 3 + (if t < -0.35 then (-0.35 - t) * 60 else 0) + (if t > 0.4 then (t - 0.4) * 95 else 0)
		local tilt = if t < -0.35 then 0.32 elseif t > 0.4 then -0.42 else 0
		if fade < 1 then
			sleigh(CFrame.new(base + V(0, hop, z)) * CFrame.Angles(tilt, math.pi, 0), 8.5, fade)
		end
		-- Schnee-Fontäne und Glitzer hinter den Kufen
		local n = if lite then 8 else 20
		for i = 1, n do
			local back = i / n
			local age = back * 0.55
			local p = base + V((if i % 2 == 0 then 1 else -1) * (10 + 22 * back), 26 * back * (1 - back) + hop * (1 - back), z - 22 - age * 215)
			if t - age > -0.75 then
				draw.orb(p, 4 + 7 * back, if i % 3 == 0 then GOLD else SNOW, unit(0.15 + back * 0.85 + fade * 0.5))
			end
		end
		if t >= 0 then
			local u = unit(t / 0.9)
			for i, point in e.points do
				local p = V(point.X, base.Y, point.Z)
				draw.orb(p + UP * 9, 14 + 34 * out(u, 3), WHITE, 0.15 + u * 2)
				draw.orb(p + UP * 9, 20 + 44 * out(u, 3), if i % 2 == 0 then GREEN else RED, 0.5 + u * 0.7)
				for j = 1, if lite then 2 else 4 do
					local a = j * TAU / 4 + i
					local q = p + V(math.cos(a), 0, math.sin(a)) * (34 * out(u, 2)) + UP * (95 * u * (1 - u) + 4)
					present(CFrame.new(q) * CFrame.Angles(a + 7 * t, j, 8 * t), 5, i + j, u ^ 4)
				end
			end
			draw.ring(base, 14 + 60 * out(u, 2), span + 60 * out(u, 2), 4 * (1 - u) + 0.2, GOLD, u ^ 2)
		end
	end

	local attacks: { [string]: any } = { PresentRain = rain, BlizzardBreath = blizzard, CandyCaneSlam = cane, SleighRide = ride }

	function fx.attack(e: any, t: number, base: Vector3, span: number)
		-- Warnkreis rot/grün um die ganze Gruppe
		if t < 0 and e.skill ~= "SleighRide" then
			local u = unit(1 + t / 1.5)
			local pulse = 0.5 + 0.5 * math.sin(20 * u)
			draw.ring(base, 27, span + 17, 1.3 + 1.6 * u, if e.skill == "BlizzardBreath" then ICE else RED, 0.12 + 0.36 * pulse, true)
		end
		(attacks[e.skill] or rain)(e, t, base, span)
	end

	-- Eigene Aura am Boden: Schneeflocken kreisen um die Füsse (Handy: keine)
	function fx.aura(center: Vector3, now: number)
		if lite then
			return
		end
		for i = 1, 12 do
			local a = i * TAU / 12 + now * 0.7
			local r = 46 + 5 * math.sin(now * 2 + i)
			local p = center + V(math.cos(a) * r, 2 + 5 * (0.5 + 0.5 * math.sin(now * 1.7 + i * 1.9)), math.sin(a) * r * 0.86)
			if i % 3 == 0 then
				draw.part(CFrame.new(p) * CFrame.Angles(now + i, now * 1.3, i), V(3, 3, 3), GOLD, 0.25)
			else
				draw.orb(p, 2.4, if i % 2 == 0 then ICE else WHITE, 0.2)
			end
		end
	end

	return fx
end

return SantaFx
