--!strict
--[[
	KrampusFx – die vier Attacken von Krampus Dragon King (22.12.2026), gezeichnet mit dem Teile-Vorrat von RaidFxDraw.
	Gleicher Aufruf wie SantaFx: attack(e, t, base, span) in jedem Bild, t < 0 = Ausholen (ab -1,5 s), t >= 0 = Einschlag bis
	KrampusFx.life. Raum wie in RaidFx: Boss bei x = -86, Gruppe bei +x, aufgereiht entlang z.
]]
local KrampusFx = {}
KrampusFx.life = { CoalRain = 1.15, FrostfireBreath = 1.3, ChainSlam = 1.05, IntoTheBasket = 1.35 }

local V, rgb = Vector3.new, Color3.fromRGB
local UP, TAU = Vector3.yAxis, math.pi * 2
local PLASTIC, METAL = Enum.Material.SmoothPlastic, Enum.Material.Metal
local EMBER, FLAME, WHITE = rgb(255, 82, 20), rgb(255, 186, 48), rgb(255, 244, 214)
local COAL, SMOKE = rgb(32, 27, 34), rgb(74, 66, 80)
local ICE, SNOW = rgb(110, 206, 255), rgb(226, 247, 255)
local IRON, STEEL = rgb(82, 86, 106), rgb(158, 164, 188)
local WOOD, WOOD_DARK = rgb(116, 72, 42), rgb(74, 45, 30)

local function unit(x: number): number
	return math.clamp(x, 0, 1)
end
local function out(x: number, power: number): number
	return 1 - (1 - unit(x)) ^ power
end

function KrampusFx.new(draw: any, lite: boolean)
	local fx = {}

	-- glühendes Kohlestück: schwarzer Klotz, darin zwei Glutspalten
	local function coal(cf: CFrame, size: number, fade: number)
		draw.part(cf, V(size, size * 0.86, size * 0.94), COAL, fade, nil, PLASTIC)
		draw.part(cf * CFrame.Angles(0.5, 0.3, 0.6), V(size * 1.08, size * 0.2, size * 0.7), EMBER, fade)
		if not lite then
			draw.part(cf * CFrame.Angles(-0.6, 0.9, -0.5), V(size * 0.7, size * 0.16, size * 1.08), FLAME, fade)
		end
	end

	local function burst(point: Vector3, size: number, u: number, seed: number)
		draw.orb(point + UP * 5, size * (1.1 + 2.3 * out(u, 3)), WHITE, 0.1 + u * 2.4)
		draw.orb(point + UP * 5, size * (1.6 + 3 * out(u, 3)), EMBER, 0.42 + u * 0.8)
		for j = 1, if lite then 2 else 5 do
			local a = j * TAU / 5 + seed
			local dir = V(math.cos(a), 0, math.sin(a)) * (31 * out(u, 2))
			draw.part(CFrame.new(point + dir + UP * (6 + 74 * u * (1 - u))) * CFrame.Angles(a + u * 9, j, u * 7), V(3, 3, 3), if j % 2 == 0 then FLAME else COAL, u ^ 3,
				nil, if j % 2 == 0 then nil else PLASTIC)
		end
	end

	-- 1. Coal Rain: brennende Kohlen fallen vom Himmel (3 Treffer, darum leicht nacheinander)
	local function rain(_e: any, t: number, base: Vector3, span: number)
		local n = if lite then 5 else 8
		for i = 1, n do
			local z = (i - (n + 1) / 2) / (n / 2) * (span + 12)
			local point = base + V((i % 3 - 1) * 13, 0, z)
			local s = t - (i % 3) * 0.12
			local size = if i % 2 == 0 then 12 else 9
			if s < 0 then
				if s > -0.75 then
					local u = unit(1 + s / 0.75)
					local high = 150 * (1 - u * u)
					local p = point + UP * (high + size / 2) - V(high * 0.35, 0, 0)
					coal(CFrame.new(p) * CFrame.Angles(i + u * 3, i * 2, u * 4), size, 0)
					local back = V(-0.33, 0.94, 0)
					draw.line(p + back * size * 0.4, p + back * (size + 30 * u), size * 0.42, FLAME, 0.25)
					if not lite then
						draw.orb(p + back * (size + 34 * u), size * 0.8, SMOKE, 0.5)
					end
				end
				draw.orb(point, 4 + 3 * math.sin(t * 18 + i), EMBER, 0.35)
			elseif s < 0.8 then
				burst(point, size, s / 0.8, i)
			end
		end
	end

	-- 2. Frostfire Breath: Feuer und Eis im selben Atem, danach stehen die Dinos kurz im Eisblock mit Glut am Boden
	local function breath(e: any, t: number, base: Vector3, span: number)
		local source = e.from
		if t < -0.45 then
			local u = unit((t + 1.5) / 1.05)
			draw.orb(source, 4 + 14 * u, FLAME, 0.6 - 0.5 * u)
			draw.orb(source, 9 + 20 * u, EMBER, 0.86 - 0.3 * u)
			local n = if lite then 5 else 12
			for i = 1, n do
				local a = i * TAU / n + t * 5
				local r = 30 * (1 - u) + 11
				draw.orb(source + V(math.sin(a * 2) * 6, math.sin(a) * r, math.cos(a) * r), 2.6 + 2 * u, if i % 2 == 0 then ICE else FLAME, 0.2)
			end
			return
		end
		if t < 0.55 then
			local n = if lite then 16 else 40
			local reach = out((t + 0.45) / 0.4, 2)
			local fade = unit((t - 0.2) / 0.35)
			for i = 1, n do
				local u = ((i * 0.618 + t * 2.1) % 1) * reach
				local hot = i % 2 == 0
				-- zwei Strähnen, die sich umeinander drehen
				local a = u * 7 + t * 6 + (if hot then 0 else math.pi) + math.sin(i) * 0.5
				local wide = V(0, 8 + math.sin(a) * 15 * u, math.cos(a) * (span + 16) * u)
				local p = source:Lerp(base, u) + wide
				if i % 3 == 0 then
					draw.orb(p, 4 + 10 * u, if hot then FLAME else SNOW, 0.2 + 0.8 * fade)
				else
					draw.line(p, p + (base - source).Unit * (9 + 10 * u), 1.2 + 2 * u, if hot then EMBER else ICE, 0.12 + 0.88 * fade)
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
				local spikes = if lite then 3 else 6
				for j = 1, spikes do
					local a = j * TAU / spikes + i
					local foot = p + V(math.cos(a), 0, math.sin(a)) * h * 0.6
					local spike = h * (0.45 + 0.2 * (j % 2))
					draw.part(CFrame.new(foot + UP * spike * 0.45) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.35), V(h * 0.13, spike, h * 0.13), if j % 2 == 0 then SNOW else EMBER, 0.12 + 0.88 * fade)
				end
			end
			draw.ring(base, 12 + 40 * out(t / 0.7, 2), span + 40 * out(t / 0.7, 2), 2.8, EMBER, unit(t / 0.7) ^ 2)
		end
	end

	-- 3. Chain Slam: eine riesige Kette mit Kohlen-Morgenstern kippt längs über die ganze Reihe
	local function slam(_e: any, t: number, base: Vector3, span: number)
		if t < -0.95 then
			return
		end
		local length = span * 2 + 46
		local rise = out((t + 0.95) / 0.35, 3)
		local fall = unit((t + 0.42) / 0.42) ^ 3
		local fade = unit((t - 0.6) / 0.4)
		local bounce = if t > 0 and t < 0.25 then math.sin(t / 0.25 * math.pi) * 0.06 else 0
		local pivot = CFrame.new(base + V(0, 5, -span - 30)) * CFrame.Angles(-(math.rad(88 * (1 - fall)) + bounce), 0, 0)
		if fade < 1 then
			local n = if lite then 7 else 12
			local step = length / n
			for i = 1, n do
				-- Glieder abwechselnd hochkant und flach, beim Fallen leicht durchgebogen
				local z = (i - 0.5) * step * rise
				local sag = math.sin(i / n * math.pi) * 9 * fall * (1 - fall)
				local cf = pivot * CFrame.new(0, sag, z) * CFrame.Angles(0, 0, if i % 2 == 0 then 0 else math.pi / 2)
				if lite then
					draw.part(cf, V(9, 3.6, step * 1.15 * rise), if i % 2 == 0 then STEEL else IRON, fade, nil, METAL)
				else
					for k = -1, 1, 2 do
						draw.part(cf * CFrame.new(k * 3.6, 0, 0), V(2.8, 3, step * 1.2 * rise), if i % 2 == 0 then STEEL else IRON, fade, nil, METAL)
					end
					draw.part(cf * CFrame.new(0, 0, step * 0.5 * rise), V(7, 3, 2.6), if i % 2 == 0 then STEEL else IRON, fade, nil, METAL)
				end
			end
			local head = pivot * CFrame.new(0, 0, (length + 8) * rise)
			draw.part(head, Vector3.one * 25, COAL, fade, Enum.PartType.Ball, PLASTIC)
			draw.part(head * CFrame.Angles(0.4, 0.4, t * 2), V(25.6, 3, 12), EMBER, fade)
			for i = 1, if lite then 4 else 8 do
				local a = i * TAU / (if lite then 4 else 8)
				draw.part(head * CFrame.Angles(0, 0, a) * CFrame.new(0, 15, 0), V(4, 9, 4), if i % 2 == 0 then SNOW else ICE, fade, nil, PLASTIC)
			end
		end
		if t >= 0 then
			local u = unit(t / 0.75)
			for side = -1, 1, 2 do
				local x = side * (8 + 44 * out(u, 2))
				draw.line(base + V(x, 0, -span - 24), base + V(x, 0, span + 24), 4 * (1 - u), if side == 1 then FLAME else EMBER, u ^ 2)
			end
			local shards = if lite then 8 else 22
			for i = 1, shards do
				local z = (i / shards * 2 - 1) * (span + 18)
				local side = if i % 2 == 0 then 1 else -1
				local p = base + V(side * (6 + (20 + i % 5 * 6) * out(u, 2)), 60 * u * (1 - u) * (0.6 + i % 4 * 0.25), z)
				draw.part(CFrame.new(p) * CFrame.Angles(i + 9 * t, i, 7 * t), V(3.4, 3.4, 4.6), if i % 3 == 0 then FLAME else COAL, u ^ 3, nil, if i % 3 == 0 then nil else PLASTIC)
			end
			draw.orb(base + UP * 5, 26 + 40 * out(u, 3), FLAME, 0.35 + u * 1.6)
		end
	end

	-- 4. Super Into The Basket: der riesige Kohlenkorb des Krampus stülpt sich über die ganze Gruppe und platzt vor Glut
	local function basket(e: any, t: number, base: Vector3, span: number)
		local wx, wz, tall = 48, span * 2 + 34, 46
		if t < 0.1 then
			-- wachsender Schatten mit Glutrand
			local u = unit((t + 1.5) / 1.3)
			draw.part(CFrame.new(base - UP * 0.6), V(wx * u, 0.3, wz * u), rgb(20, 12, 18), 0.45, nil, PLASTIC)
			draw.ring(base, wx * 0.62, wz * 0.6, 1.4 + 1.6 * u, EMBER, 0.25 + 0.3 * math.sin(t * 22), true)
		end
		if t > -0.85 and t < 0.62 then
			local drop = unit((t + 0.85) / 0.85)
			local high = 165 * (1 - drop ^ 3)
			local shake = if t > 0 then math.sin(t * 46) * 1.6 * (1 - t / 0.62) else 0
			local fade = unit((t - 0.36) / 0.26)
			local cf = CFrame.new(base + V(shake, high + tall / 2, 0)) * CFrame.Angles(0.12 * (1 - drop), 0, shake * 0.012)
			local slats = if lite then 3 else 7
			for i = 1, slats do
				local z = ((i - 0.5) / slats - 0.5) * wz
				local color = if i % 2 == 0 then WOOD else WOOD_DARK
				for k = -1, 1, 2 do
					draw.part(cf * CFrame.new(k * wx / 2, 0, z), V(3, tall, wz / slats * 0.86), color, fade, nil, PLASTIC)
				end
			end
			local ends = if lite then 2 else 4
			for i = 1, ends do
				local x = ((i - 0.5) / ends - 0.5) * wx
				for k = -1, 1, 2 do
					draw.part(cf * CFrame.new(x, 0, k * wz / 2), V(wx / ends * 0.86, tall, 3), if i % 2 == 0 then WOOD else WOOD_DARK, fade, nil, PLASTIC)
				end
			end
			draw.part(cf * CFrame.new(0, tall / 2, 0), V(wx + 2, 3, wz + 2), WOOD_DARK, fade, nil, PLASTIC)
			for _, y in { -0.36, 0.05, 0.42 } do
				for k = -1, 1, 2 do
					draw.part(cf * CFrame.new(k * (wx / 2 + 1), y * tall, 0), V(3, 3.6, wz + 6), STEEL, fade, nil, METAL)
					draw.part(cf * CFrame.new(0, y * tall, k * (wz / 2 + 1)), V(wx + 6, 3.6, 3), STEEL, fade, nil, METAL)
				end
			end
			if t > 0 then
				draw.part(cf, V(wx - 5, tall - 6, wz - 5), EMBER, 0.55 + 0.4 * fade)
			end
		end
		if t >= 0 then
			local u = unit(t / 0.5)
			for k = -1, 1, 2 do
				for i = 1, if lite then 3 else 6 do
					local z = (i / (if lite then 3 else 6) * 2 - 1.15) * span
					draw.orb(base + V(k * (wx / 2 + 26 * out(u, 2)), 4 + 10 * u, z), 10 + 12 * u, SMOKE, 0.45 + 0.55 * u)
				end
			end
		end
		-- zweiter Schlag: der Korb platzt, Kohlen fliegen
		local s = t - 0.36
		if s >= 0 then
			local u = unit(s / 0.95)
			for i, point in e.points do
				local p = V(point.X, base.Y, point.Z)
				draw.orb(p + UP * 9, 14 + 34 * out(u, 3), WHITE, 0.15 + u * 2)
				draw.orb(p + UP * 9, 20 + 46 * out(u, 3), if i % 2 == 0 then FLAME else EMBER, 0.5 + u * 0.7)
				for j = 1, if lite then 1 else 4 do
					local a = j * TAU / 4 + i
					local q = p + V(math.cos(a), 0, math.sin(a)) * (38 * out(u, 2)) + UP * (110 * u * (1 - u) + 4)
					coal(CFrame.new(q) * CFrame.Angles(a + 7 * t, j, 8 * t), 6, u ^ 4)
				end
			end
			draw.ring(base, 14 + 60 * out(u, 2), span + 60 * out(u, 2), 4 * (1 - u) + 0.2, FLAME, u ^ 2)
		end
	end

	local attacks: { [string]: any } = { CoalRain = rain, FrostfireBreath = breath, ChainSlam = slam, IntoTheBasket = basket }

	function fx.attack(e: any, t: number, base: Vector3, span: number)
		-- Warnkreis um die ganze Gruppe
		if t < 0 and e.skill ~= "IntoTheBasket" then
			local u = unit(1 + t / 1.5)
			local pulse = 0.5 + 0.5 * math.sin(20 * u)
			draw.ring(base, 27, span + 17, 1.3 + 1.6 * u, if e.skill == "FrostfireBreath" then ICE else EMBER, 0.12 + 0.36 * pulse, true)
		end
		(attacks[e.skill] or rain)(e, t, base, span)
	end

	-- Eigene Aura am Boden: Glut und Schnee kreisen gegeneinander um die Füsse (Handy: keine)
	function fx.aura(center: Vector3, now: number)
		if lite then
			return
		end
		for i = 1, 14 do
			local hot = i % 2 == 0
			local a = i * TAU / 14 + now * (if hot then 0.8 else -0.6)
			local r = (if hot then 44 else 52) + 5 * math.sin(now * 2 + i)
			local p = center + V(math.cos(a) * r, 2 + 6 * (0.5 + 0.5 * math.sin(now * 1.7 + i * 1.9)), math.sin(a) * r * 0.9)
			if hot then
				draw.part(CFrame.new(p) * CFrame.Angles(now + i, now * 1.3, i), V(2.8, 2.8, 2.8), if i % 4 == 0 then FLAME else EMBER, 0.2)
			else
				draw.orb(p, 2.4, ICE, 0.25)
			end
		end
	end

	return fx
end

return KrampusFx
