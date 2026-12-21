--!nonstrict
--[[
	ParkPixelThemen/Drache – Modelle des Drachen-Parks (21.12.2026). Aufbau und Befehle: siehe ParkPixelThemen.
	Mauer-Stücke: 24 Studs entlang X, +Z = aussen, Boden y = 0.
]]
local rgb = Color3.fromRGB

local colors = {
	red = rgb(200, 55, 45), redD = rgb(148, 36, 31), redL = rgb(228, 84, 66),
	gold = rgb(242, 182, 50), goldL = rgb(255, 217, 104), goldD = rgb(184, 122, 28),
	white = rgb(243, 238, 226), whiteD = rgb(211, 201, 182),
	jade = rgb(47, 167, 155), jadeD = rgb(28, 124, 120), jadeL = rgb(99, 207, 190), jadeX = rgb(20, 92, 92),
	bas = rgb(62, 55, 68), basL = rgb(88, 78, 96), basD = rgb(40, 36, 46), basX = rgb(112, 100, 120),
	wood = rgb(126, 78, 48), woodD = rgb(88, 52, 32), woodL = rgb(168, 112, 68),
	claw = rgb(240, 228, 200), clawD = rgb(204, 184, 144), clawX = rgb(160, 134, 98),
	stone = rgb(158, 158, 168), stoneD = rgb(118, 118, 130), stoneL = rgb(190, 190, 198),
	ice = rgb(214, 241, 255), iceM = rgb(165, 219, 245), iceD = rgb(110, 182, 228), iceX = rgb(74, 142, 200),
	blue = rgb(58, 120, 204), blueD = rgb(40, 86, 156), blueL = rgb(98, 160, 232),
	snow = rgb(247, 251, 255), snowD = rgb(222, 235, 246),
	pink = rgb(255, 178, 209), pinkD = rgb(240, 141, 184), pinkL = rgb(255, 212, 230),
	cloud = rgb(255, 245, 238), cloudD = rgb(255, 220, 214), cloudX = rgb(244, 198, 200),
	grass = rgb(100, 168, 66), grassD = rgb(74, 138, 52), grassL = rgb(132, 194, 78),
	earth = rgb(150, 98, 62), earthD = rgb(118, 74, 48), rock = rgb(138, 134, 148), rockD = rgb(106, 102, 118), rockL = rgb(166, 162, 174),
	bam = rgb(118, 176, 62), bamD = rgb(84, 140, 48), bamL = rgb(166, 208, 88),
	violet = rgb(168, 122, 240), violetD = rgb(122, 82, 196), violetL = rgb(206, 172, 255),
	ink = rgb(36, 30, 40), water = rgb(150, 218, 250),
	n_storm = rgb(127, 233, 255), n_stormL = rgb(220, 250, 255), n_violet = rgb(196, 150, 255), n_lava = rgb(255, 122, 30), n_lavaL = rgb(255, 196, 70),
	n_lamp = rgb(255, 206, 110), n_ice = rgb(170, 236, 255), n_eye = rgb(255, 70, 50),
}

local M = {}

--- Stufendach mit hochgezogenen Ecken und Goldrand.
local function roof(g, x, y, z, w, d, n, h, c, cD, edge)
	local s = math.min(w, d) / (2 * n)
	for i = 0, n - 1 do
		g.B(if i % 2 == 0 then c else cD, x, y + i * h, z, w - 2 * s * i, h, d - 2 * s * i)
	end
	g.A(edge, x, y - 0.35, z, w + 0.5, 0.35, d + 0.5)
	g.S(function(a)
		g.S(function(b)
			g.A(c, x + a * (w / 2 + 0.2), y + 0.2, z + b * (d / 2 + 0.2), 1.1, h + 0.4, 1.1)
			g.A(edge, x + a * (w / 2 + 0.55), y + h + 0.4, z + b * (d / 2 + 0.55), 0.7, 0.9, 0.7)
		end)
	end)
end

--- Kristall: Schaft mit abgestufter Spitze, gekippt.
local function shard(g, c, cL, x, y, z, w, h, ry, tilt)
	local dx, dz = math.sin(math.rad(ry)) * math.sin(math.rad(tilt)), math.cos(math.rad(ry)) * math.sin(math.rad(tilt))
	local up = math.cos(math.rad(tilt))
	local function seg(col, a, len, ww)
		local m = a + len / 2
		g.B(col, x + dx * m, y + up * m - len / 2, z + dz * m, ww, len, ww, ry, tilt, 0)
	end
	seg(c, -0.6, h * 0.7 + 0.6, w)
	seg(cL, h * 0.7, h * 0.2, w * 0.68)
	seg(cL, h * 0.9, h * 0.1, w * 0.36)
end

-- Gehege 1: Drachenkrallen --------------------------------------------------

function M.D_Kralle(g)
	g.B("clawX", 0, 0, 0, 1.5, 0.8, 1.5)
	g.B("clawD", 0, 0.7, -0.05, 1.25, 1.1, 1.25)
	g.B("red", 0, 1.7, -0.1, 1.45, 0.6, 1.45)
	g.B("claw", 0, 2.2, -0.05, 1.05, 1, 1.05, 0, 8, 0)
	g.B("claw", 0, 3, 0.15, 0.85, 0.95, 0.85, 0, 20, 0)
	g.B("claw", 0, 3.7, 0.55, 0.62, 0.9, 0.62, 0, 36, 0)
	g.B("white", 0, 4.25, 1.1, 0.38, 0.8, 0.38, 0, 54, 0)
	g.A("gold", 0, 1.8, 0.65, 0.5, 0.4, 0.2)
	g.A("redD", 0.5, 1.05, 0.62, 0.3, 0.8, 0.12)
end

function M.D_Krallentor(g)
	g.S(function(s)
		local x = s * 9
		g.B("stoneD", x, 0, 0, 4, 1.2, 4)
		g.B("clawX", x, 1.2, 0, 3, 2, 3)
		g.B("clawD", x + s * 0.3, 3, 0, 2.6, 3, 2.6, 0, 0, -s * 5)
		g.B("red", x + s * 0.4, 5.8, 0, 3, 1, 3)
		g.B("claw", x + s * 0.3, 6.5, 0, 2.3, 2.4, 2.3, 0, 0, s * 8)
		g.B("claw", x - s * 0.3, 8.5, 0, 1.9, 2.3, 1.9, 0, 0, s * 22)
		g.B("claw", x - s * 1.4, 10.3, 0, 1.45, 2, 1.45, 0, 0, s * 38)
		g.B("white", x - s * 2.8, 11.6, 0, 1, 1.8, 1, 0, 0, s * 56)
		g.B("white", x - s * 4.1, 12.3, 0, 0.55, 1.2, 0.55, 0, 0, s * 72)
		g.A("gold", x, 6.05, 1.6, 0.9, 0.6, 0.3)
		g.A("gold", x, 6.05, -1.6, 0.9, 0.6, 0.3)
		g.A("claw", x + s * 1.6, 1.2, 1, 0.8, 1.8, 0.8, 0, 0, -s * 14)
		g.A("redD", x - s * 1.75, 6.2, 0, 1.4, 0.3, 0.3)
		g.B("woodD", x - s * 3, 7.6, 0, 2.6, 0.35, 0.35)
		g.B("red", x - s * 3.9, 5.2, 0, 1.4, 1.6, 1.4)
		g.B("n_lamp", x - s * 3.9, 5.5, 0, 1.6, 0.9, 1)
		g.A("gold", x - s * 3.9, 6.8, 0, 0.9, 0.3, 0.9)
		g.A("gold", x - s * 3.9, 4.9, 0, 0.9, 0.3, 0.9)
		g.A("red", x - s * 3.9, 4.1, 0, 0.25, 0.8, 0.25)
	end)
	g.B("wood", 0, 10.2, 0, 15, 0.8, 0.8)
	g.A("red", -3.5, 10.05, 0, 0.7, 1.1, 1.1)
	g.A("red", 3.5, 10.05, 0, 0.7, 1.1, 1.1)
end

-- Gehege 2: weisses Geländer mit Gold ---------------------------------------

function M.D_Gelaender(g)
	g.B("whiteD", 0, 0, 0, 24, 1, 1.8)
	g.B("white", 0, 1, 0, 24, 0.5, 1.4)
	g.B("white", 0, 5, 0, 24, 0.8, 1.3)
	g.B("gold", 0, 5.8, 0, 24, 0.3, 0.7)
	for i = 0, 5 do
		local x = -10 + i * 4
		g.B("white", x, 1.5, 0, 0.9, 3.5, 0.9)
		g.A("gold", x, 3, 0, 1.15, 0.45, 1.15)
		if i < 5 then
			-- Wolken-Ornament im Feld
			g.B("jade", x + 2, 2.3, 0, 1.7, 1.7, 0.5)
			g.A("goldL", x + 2, 2.75, 0, 0.8, 0.8, 0.75)
			g.A("whiteD", x + 2, 1.5, 0, 0.6, 0.8, 0.5)
			g.A("whiteD", x + 2, 4, 0, 0.6, 1, 0.5)
		end
	end
end

function M.D_GelaenderPfosten(g)
	g.B("whiteD", 0, 0, 0, 2.6, 1.2, 2.6)
	g.B("white", 0, 1.2, 0, 1.9, 5, 1.9)
	g.B("gold", 0, 6.2, 0, 2.4, 0.5, 2.4)
	g.B("red", 0, 6.7, 0, 1.6, 0.9, 1.6)
	g.B("gold", 0, 7.6, 0, 1.1, 0.6, 1.1)
	g.A("goldL", 0, 8.2, 0, 0.5, 0.6, 0.5)
	g.A("red", 0, 2.6, 1, 1.1, 2.2, 0.2)
	g.A("gold", 0, 3.3, 1.1, 0.6, 0.8, 0.2)
end

function M.D_Holztor(g)
	g.S(function(s)
		local x = s * 9.5
		g.B("whiteD", x, 0, 0, 3.6, 1.6, 3.6)
		g.B("gold", x, 1.6, 0, 3, 0.5, 3)
		g.B("red", x, 2.1, 0, 2.2, 10.4, 2.2)
		g.A("redL", x - s * 0.6, 2.4, 1.15, 0.4, 9.6, 0.15)
		g.B("gold", x, 8.4, 0, 2.6, 0.6, 2.6)
		g.B("red", x - s * 3, 6.4, 0, 1.6, 1.9, 1.6)
		g.B("n_lamp", x - s * 3, 6.8, 0, 1.8, 1.1, 1.2)
		g.A("gold", x - s * 3, 8.3, 0, 1, 0.3, 1)
		g.A("woodD", x - s * 3, 8.6, 0, 0.2, 1.2, 0.2)
		g.A("red", x - s * 3, 5.4, 0, 0.3, 1, 0.3)
	end)
	g.B("red", 0, 9.8, 0, 23, 1.2, 1.4)
	g.B("redD", 0, 12.5, 0, 25, 1, 2.6)
	g.B("gold", 0, 13.5, 0, 26, 0.4, 3.2)
	g.B("jade", 0, 13.9, 0, 26.6, 0.9, 3.8)
	g.B("jadeD", 0, 14.8, 0, 24, 0.8, 2.2)
	g.B("gold", 0, 15.6, 0, 22, 0.5, 0.9)
	g.S(function(s)
		g.B("jade", s * 13.6, 14.6, 0, 1.4, 0.9, 3.4)
		g.A("gold", s * 14.4, 15.4, 0, 0.8, 1, 1)
		g.A("gold", s * 10.6, 16.1, 0, 0.7, 0.8, 0.7)
	end)
end

-- Gehege 3: türkise Tempelmauer ---------------------------------------------

function M.D_Tempelmauer(g)
	g.B("stoneD", 0, 0, 0, 24, 1.8, 3.6)
	g.B("stone", 0, 1.8, 0, 24, 0.7, 3)
	g.B("jade", 0, 2.5, 0, 24, 6.2, 2.2)
	g.B("gold", 0, 8.7, 0, 24, 0.5, 2.6)
	g.B("redD", 0, 9.2, 0, 24, 0.7, 3.4)
	g.B("red", 0, 9.9, 0, 24, 0.7, 2.4)
	g.B("gold", 0, 10.6, 0, 24, 0.5, 0.9)
	if g.lite then
		for i = -1, 1 do
			g.B("gold", i * 8, 3.6, 0, 3.8, 3.8, 2.6)
			g.B("jadeX", i * 8, 4.2, 0, 2.6, 2.6, 2.8)
		end
		return
	end
	for i = 0, 2 do
		local x = -8 + i * 8
		g.S(function(s)
			-- rundes Tempelfenster als Achteck aus Quadern
			g.B("gold", x, 3.6, s * 1.15, 3.4, 4, 0.3)
			g.B("gold", x, 4.3, s * 1.15, 4.8, 2.6, 0.3)
			g.B("jadeX", x, 4.1, s * 1.25, 2.6, 3, 0.3)
			g.A("jadeX", x, 4.7, s * 1.25, 3.8, 1.8, 0.3)
			g.A("goldL", x, 5.1, s * 1.42, 1, 1, 0.3)
			g.A("goldD", x, 4.1, s * 1.36, 0.3, 3, 0.2)
			g.A("goldD", x, 5.45, s * 1.36, 3.8, 0.3, 0.2)
		end)
	end
	for i = 0, 6 do
		local x = -10.5 + i * 3.5
		g.A("redL", x, 9.35, 0, 1, 0.75, 3.7)
		g.A("stoneL", x + 0.9, 0.7, 1.75, 1.6, 0.7, 0.2)
	end
	g.A("jadeL", -4, 2.9, 1.15, 1.2, 0.5, 0.2)
	g.A("jadeL", 4, 7.7, 1.15, 1.6, 0.5, 0.2)
	g.A("jadeD", 4.2, 2.9, 1.15, 1.6, 0.6, 0.2)
	g.A("jadeD", -4.2, 7.5, 1.15, 1.2, 0.6, 0.2)
end

function M.D_Tempelpfeiler(g)
	g.B("stoneD", 0, 0, 0, 5, 2.2, 5)
	g.B("stone", 0, 2.2, 0, 4.2, 0.8, 4.2)
	g.B("red", 0, 3, 0, 3.2, 8.4, 3.2)
	g.B("gold", 0, 6.6, 0, 3.6, 0.7, 3.6)
	g.B("gold", 0, 11.4, 0, 4, 0.6, 4)
	roof(g, 0, 12, 0, 5.8, 5.8, 3, 0.8, "jade", "jadeD", "gold")
	g.B("gold", 0, 14.4, 0, 1, 1, 1)
	g.A("goldL", 0, 15.4, 0, 0.5, 0.8, 0.5)
	g.S(function(s)
		g.B("n_lamp", 0, 8.4, s * 1.62, 1.2, 1.8, 0.3)
		g.A("goldD", 0, 9.1, s * 1.72, 1.5, 0.3, 0.3)
		g.A("goldD", 0, 4.2, s * 1.65, 1.2, 1.6, 0.2)
	end)
end

function M.D_Tempeltor(g)
	g.S(function(s)
		local x = s * 13.5
		g.B("stoneD", x, 0, 0, 7, 2.4, 7)
		g.B("stone", x, 2.4, 0, 6, 1, 6)
		g.B("red", x, 3.4, 0, 4.4, 13, 4.4)
		g.B("gold", x, 8, 0, 4.9, 0.9, 4.9)
		g.B("gold", x, 15.6, 0, 5.2, 0.8, 5.2)
		g.S(function(b)
			g.A("goldL", x, 10.4, b * 2.3, 2, 3, 0.3)
			g.A("jadeX", x, 11.1, b * 2.45, 1.2, 1.6, 0.3)
			g.A("redL", x - 1.7, 3.6, b * 2.25, 0.5, 4.2, 0.2)
		end)
		g.B("red", x - s * 4.6, 10.6, 0, 2, 2.4, 2)
		g.B("n_lamp", x - s * 4.6, 11.1, 0, 2.2, 1.4, 1.5)
		g.A("gold", x - s * 4.6, 13, 0, 1.2, 0.4, 1.2)
		g.A("red", x - s * 4.6, 9.2, 0, 0.4, 1.4, 0.4)
		g.A("goldD", x - s * 4.6, 13.4, 0, 0.25, 1.2, 0.25)
	end)
	g.B("redD", 0, 14.6, 0, 33, 1.6, 2.2)
	g.B("gold", 0, 16.4, 0, 35, 0.8, 5.4)
	g.B("jadeD", 0, 17.2, 0, 37, 1.2, 7.4)
	g.B("jade", 0, 18.4, 0, 34, 1.2, 5.4)
	g.B("jadeD", 0, 19.6, 0, 31, 1.2, 3.4)
	g.B("gold", 0, 20.8, 0, 29, 0.8, 1.4)
	g.S(function(s)
		g.B("jade", s * 18.9, 18.1, 0, 1.6, 1.4, 6.6)
		g.A("gold", s * 20, 19.4, 0, 1, 1.4, 1.6)
		g.B("gold", s * 14, 21.6, 0, 1.2, 1.8, 1.2)
		g.A("goldL", s * 13.3, 23.2, 0, 1.4, 0.7, 0.9)
	end)
	for i = -5, 5 do
		g.A("goldL", i * 3.2, 17.35, 3.75, 0.8, 0.8, 0.3)
		g.A("goldL", i * 3.2, 17.35, -3.75, 0.8, 0.8, 0.3)
	end
	-- Jade-Kugel zwischen zwei Goldwolken
	g.B("gold", 0, 21.6, 0, 4.4, 1, 1.6)
	g.B("jadeL", 0, 22.6, 0, 2.6, 2.6, 1.6)
	g.A("goldL", 0, 25.2, 0, 1, 1, 1)
end

-- Gehege 4: Blitz-Mauer mit Sturmkristallen ----------------------------------

function M.D_Blitzmauer(g)
	g.B("basD", 0, 0, 0, 24, 2, 4.2)
	g.B("bas", 0, 2, 0, 24, 5, 3)
	g.B("basL", 0, 7, 0, 24, 1, 3.6)
	if g.lite then
		for i = 0, 3 do
			g.B("n_storm", -9 + i * 6, 8, 0, 1, 4, 1, 45)
		end
		g.B("n_storm", 0, 4, 0, 2, 1.4, 3.3)
		return
	end
	for i = 0, 3 do
		local x = -9 + i * 6
		g.B("basL", x, 2, 0, 1.6, 6, 4)
		g.B("goldD", x, 8, 0, 2, 0.6, 2.4)
		g.B("n_storm", x, 8.6, 0, 1, 3, 1, 45)
		g.B("n_stormL", x, 11.6, 0, 0.6, 1.4, 0.6, 45)
		g.A("violet", x + 0.9, 8.6, 0.5, 0.6, 1.5, 0.6, 20, 0, -14)
		g.A("violet", x - 0.8, 8.6, -0.5, 0.6, 1.1, 0.6, 50, 0, 16)
		if i < 3 then
			-- Blitz-Zeichen im Mauerfeld
			g.S(function(s)
				g.B("n_storm", x + 3.5, 5, s * 1.55, 0.7, 1.4, 0.2)
				g.B("n_storm", x + 3, 4.2, s * 1.55, 1.7, 0.8, 0.2)
				g.B("n_storm", x + 2.5, 2.8, s * 1.55, 0.7, 1.4, 0.2)
			end)
			g.A("basX", x + 3, 2.1, 1.7, 2.6, 0.5, 0.4)
			g.A("basX", x + 4.6, 0.8, 2.15, 1.4, 0.7, 0.2)
		end
	end
end

function M.D_Blitzmast(g)
	g.B("basD", 0, 0, 0, 6.4, 2.4, 6.4)
	g.B("bas", 0, 2.4, 0, 4.8, 6.4, 4.8)
	g.B("goldD", 0, 8.8, 0, 5.4, 0.8, 5.4)
	g.B("bas", 0, 9.6, 0, 3.6, 3, 3.6)
	g.B("gold", 0, 12.6, 0, 4.4, 0.7, 4.4)
	g.S(function(a)
		g.S(function(b)
			g.B("basL", a * 1.9, 13.3, b * 1.9, 0.8, 2.6, 0.8, 0, -b * 10, a * 10)
			g.A("gold", a * 1.5, 15.7, b * 1.5, 0.6, 0.6, 0.6)
		end)
	end)
	shard(g, "n_storm", "n_stormL", 0, 13.8, 0, 1.8, 6.6, 45, 0)
	g.S(function(s)
		g.A("n_storm", 0.5, 6, s * 2.45, 0.8, 1.6, 0.2)
		g.A("n_storm", 0, 5.1, s * 2.45, 1.9, 0.9, 0.2)
		g.A("n_storm", -0.5, 3.5, s * 2.45, 0.8, 1.6, 0.2)
		g.A("violet", s * 2.6, 0, 2.6, 1, 2.6, 1, 30, 0, -s * 12)
		g.A("violetL", s * 3.1, 0, 1.6, 0.7, 1.6, 0.7, 10, 0, -s * 20)
	end)
end

function M.D_Blitztorturm(g)
	g.B("basD", 0, 0, 0, 10, 3, 10)
	g.B("bas", 0, 3, 0, 8, 10, 8)
	g.B("goldD", 0, 13, 0, 9, 1, 9)
	g.B("bas", 0, 14, 0, 6.4, 6, 6.4)
	g.B("basL", 0, 20, 0, 8.6, 1.2, 8.6)
	g.B("gold", 0, 21.2, 0, 7.2, 0.8, 7.2)
	g.S(function(a)
		g.S(function(b)
			g.B("basL", a * 3.9, 3, b * 3.9, 1.6, 10.6, 1.6)
			g.B("bas", a * 3.2, 22, b * 3.2, 1.2, 3.4, 1.2, 0, -b * 10, a * 10)
			g.A("gold", a * 2.6, 25, b * 2.6, 0.9, 0.9, 0.9)
			shard(g, "violet", "violetL", a * 4.6, 0, b * 4.6, 1.4, 4.4, if a > 0 then 45 * b else -45 * b, 18 * b)
		end)
		g.B("n_storm", 0.9, 9, a * 4.1, 1.3, 2.6, 0.3)
		g.B("n_storm", 0, 7.6, a * 4.1, 3.1, 1.4, 0.3)
		g.B("n_storm", -0.9, 5, a * 4.1, 1.3, 2.6, 0.3)
		g.B("n_storm", 0, 15.4, a * 3.3, 1.8, 3.2, 0.3)
		g.A("goldD", 0, 14.6, a * 3.35, 3, 0.6, 0.4)
		g.A("goldD", 0, 18.8, a * 3.35, 3, 0.6, 0.4)
	end)
	shard(g, "n_storm", "n_stormL", 0, 22, 0, 3, 10, 45, 0)
end

function M.D_Blitztorbalken(g)
	g.B("bas", 0, 0, 0, 33, 2.4, 3)
	g.B("goldD", 0, 2.4, 0, 33, 0.6, 3.6)
	for i = -2, 2 do
		g.A("basL", i * 6, -0.3, 0, 1.4, 3, 3.6)
	end
	g.S(function(s)
		g.A("n_storm", s * 13, 3, 0, 0.9, 2.6, 0.9, 45)
	end)
end

-- Gehege 5: Drachenfestung ----------------------------------------------------

local function burgmauer(variant)
	return function(g)
		g.B("basD", 0, 0, 0, 24, 2.4, 6)
		g.B("bas", 0, 2.4, 0, 24, 9.6, 4.6)
		g.B("basL", 0, 12, 0, 24, 1, 5.6)
		g.B("goldD", 0, 11.4, 0, 24, 0.6, 5)
		if g.lite then
			for i = -1, 1, 2 do
				g.B("red", i * 6, 13, 1.4, 6, 2.4, 2.6)
				g.B("n_lava", i * 5, 2.6, 2.35, 0.8, 5, 0.2)
				g.B("n_lava", i * 5, 2.6, -2.35, 0.8, 5, 0.2)
			end
			return
		end
		for i = 0, 3 do
			local x = -9 + i * 6
			-- Zinnen mit rotem Dächlein
			g.B("bas", x, 13, 1.4, 3, 2.2, 1.8)
			g.B("red", x, 15.2, 1.4, 3.8, 0.7, 2.6)
			g.B("redD", x, 15.9, 1.4, 2.4, 0.6, 1.4)
			g.A("gold", x, 16.5, 1.4, 0.8, 0.5, 0.8)
			g.B("basL", x, 2.4, 0, 1.4, 9, 5.4)
		end
		local f = variant
		g.S(function(s)
			for k = -1, 1 do
				local x = k * 6 + (if f == 1 then 0.6 else -0.6)
				-- Lava-Adern
				g.B("n_lava", x, 2.6, s * 2.35, 0.6, 2.6, 0.2)
				g.A("n_lava", x + 0.7 * f, 4.6, s * 2.35, 1.5, 0.6, 0.2)
				g.A("n_lavaL", x + 1.2 * f, 5.2, s * 2.35, 0.5, 2.2 + k * 0.4, 0.2)
				g.A("basX", x - 1.4 * f, 8.2, s * 2.4, 2.2, 1, 0.3)
				g.A("basD", x + 1.2 * f, 9.4, s * 2.35, 1.8, 0.9, 0.2)
			end
		end)
		g.A("basX", -5 * f, 0.9, 3.05, 2.4, 0.9, 0.3)
		g.A("basX", 7 * f, 1.2, 3.05, 1.8, 0.8, 0.3)
		g.A("bas", 2 * f, 0.7, 3.05, 1.8, 0.8, 0.3)
	end
end
M.D_Burg_Mauer_A = burgmauer(1)
M.D_Burg_Mauer_B = burgmauer(-1)

function M.D_Burg_Banner(g)
	g.B("goldD", 0, 6.4, 0, 4.2, 0.5, 0.5)
	g.B("red", 0, 0.8, 0, 3.2, 5.6, 0.25)
	g.B("red", -0.95, -0.2, 0, 1.3, 1, 0.25)
	g.B("red", 0.95, -0.2, 0, 1.3, 1, 0.25)
	g.A("gold", 0, 5.4, 0.1, 3.2, 0.5, 0.25)
	g.A("gold", 0, 2.2, 0.1, 1.8, 1.8, 0.25, 0, 0, 45)
	g.A("redD", 0, 2.6, 0.2, 1, 1, 0.25, 0, 0, 45)
end

function M.D_Burg_Turm(g)
	g.B("basD", 0, 0, 0, 13, 3.4, 13)
	g.B("bas", 0, 3.4, 0, 10.4, 11.6, 10.4)
	g.B("goldD", 0, 15, 0, 11.4, 0.8, 11.4)
	roof(g, 0, 15.8, 0, 14.4, 14.4, 3, 1, "red", "redD", "gold")
	g.B("bas", 0, 18.6, 0, 7.4, 6, 7.4)
	g.B("goldD", 0, 24.2, 0, 8.2, 0.6, 8.2)
	roof(g, 0, 24.8, 0, 11, 11, 4, 1.1, "red", "redD", "gold")
	g.B("gold", 0, 29.2, 0, 1.6, 1.6, 1.6)
	g.B("goldL", 0, 30.8, 0, 0.9, 2, 0.9)
	g.S(function(a)
		g.S(function(b)
			g.B("basL", a * 4.9, 3.4, b * 4.9, 1.8, 11.6, 1.8)
		end)
		-- leuchtende Fenster und Lava-Adern
		g.B("n_lamp", 0, 20.4, a * 3.72, 2.2, 2.6, 0.3)
		g.B("n_lamp", a * 3.72, 20.4, 0, 0.3, 2.6, 2.2)
		g.A("basD", 0, 20.4, a * 3.85, 0.4, 2.6, 0.3)
		g.A("basD", a * 3.85, 20.4, 0, 0.3, 2.6, 0.4)
		g.B("n_lava", 1, 3.6, a * 5.25, 0.8, 4.4, 0.2)
		g.B("n_lava", -0.4, 7.2, a * 5.25, 3, 0.8, 0.2)
		g.A("n_lavaL", -1.5, 8, a * 5.25, 0.6, 3.4, 0.2)
		g.B("n_lava", a * 5.25, 3.6, -1, 0.2, 5.2, 0.8)
		g.A("n_lavaL", a * 5.25, 8.2, 0.2, 0.2, 0.8, 2.8)
		g.A("gold", 0, 12.4, a * 5.3, 2, 2, 0.3, 0, 0, 45)
		g.A("gold", a * 5.3, 12.4, 0, 0.3, 2, 2, 0, 45, 0)
	end)
end

function M.D_Burg_Torbogen(g)
	g.B("bas", 0, 11.5, 0, 26, 6, 6)
	g.B("goldD", 0, 11, 0, 25, 0.8, 6.6)
	g.B("basL", 0, 17.5, 0, 27, 1, 7)
	g.B("red", 0, 18.5, 0, 28, 1, 8)
	g.B("redD", 0, 19.5, 0, 25, 1, 5.6)
	g.B("red", 0, 20.5, 0, 22, 1, 3.4)
	g.S(function(s)
		g.B("bas", s * 12, 0, 0, 3, 11.5, 5.4)
		g.B("basL", s * 10.4, 9, 0, 1.4, 2.6, 4.6)
		g.B("goldD", s * 12, 2, 0, 3.5, 0.8, 6)
		g.A("red", s * 14.4, 19.3, 0, 1.6, 1.2, 7.4)
		g.A("gold", s * 15.5, 20.4, 0, 1, 1.4, 1.6)
		g.A("n_lava", s * 12, 3.4, 2.8, 0.7, 4.6, 0.2)
		g.A("n_lavaL", s * 11.6, 7.2, 2.8, 1.6, 0.7, 0.2)
		g.A("n_lava", s * 12, 3.4, -2.8, 0.7, 4.6, 0.2)
	end)
	for i = -3, 3 do
		g.A("goldL", i * 3.6, 18.6, 4.1, 0.9, 0.8, 0.3)
	end
end

--- Goldener Drachenkopf mit Flügeln (über dem Tor, schaut nach +Z). Fuss = Unterkante des Halses.
function M.D_Drachenkopf(g)
	g.B("goldD", 0, 0, -1.5, 7, 3, 7)
	g.B("gold", 0, 2.4, 0, 8.4, 6.4, 8)
	g.B("goldL", 0, 8.4, -0.5, 6.4, 0.9, 6)
	-- Schnauze
	g.B("gold", 0, 4, 6.4, 5.8, 3, 5.6)
	g.B("goldL", 0, 7, 5.6, 4, 0.7, 5)
	g.B("goldD", 0, 5.4, 9.4, 5, 1.9, 0.9)
	g.B("goldD", 0, 0.7, 5.6, 5, 1.4, 5.6, 0, 8, 0)
	g.B("redD", 0, 2, 5.2, 4, 0.6, 5, 0, 8, 0)
	g.S(function(s)
		g.B("ink", s * 1.3, 6, 9.8, 0.8, 0.7, 0.4)
		-- Augen und Brauen
		g.B("ink", s * 4.15, 5.4, 2.2, 0.5, 1.8, 2.4)
		g.B("n_eye", s * 4.35, 5.7, 2.6, 0.4, 1.1, 1.2)
		g.B("goldD", s * 3.9, 7.1, 2.4, 1.6, 0.9, 3.4, 0, 0, s * 12)
		-- Zähne
		for i = 0, 2 do
			g.B("white", s * 2.5, 2.8, 4.4 + i * 1.9, 0.6, 1.3, 0.6)
			g.A("white", s * 2, 2, 5.2 + i * 1.6, 0.5, 0.9, 0.5)
		end
		g.B("white", s * 1.4, 2.6, 8.8, 0.7, 1.6, 0.7)
		-- Hörner in Stufen
		g.B("red", s * 3, 8, -2, 1.8, 2.6, 1.8, 0, -24, -s * 10)
		g.B("redL", s * 3.6, 10.2, -3.4, 1.4, 2.6, 1.4, 0, -34, -s * 12)
		g.B("goldL", s * 4.2, 12.2, -5.2, 0.9, 2.4, 0.9, 0, -44, -s * 14)
		-- Backen-Stacheln und Barteln
		g.B("red", s * 5, 3.4, -1, 2, 1, 1.6, 0, 0, -s * 12)
		g.A("red", s * 5.2, 5.4, -1.8, 2.4, 0.9, 1.4, 0, 0, s * 10)
		g.A("goldL", s * 6.4, 5.8, -2, 1, 0.6, 0.9, 0, 0, s * 10)
		g.A("red", s * 3.2, 4.2, 9.4, 0.4, 0.4, 2.6, s * 35, 10, 0)
		-- Flügel: Knochen in Gold, Haut in Rot, nach oben gestuft
		g.B("gold", s * 6.6, 3.6, -3.6, 6, 1.4, 1.4, 0, 0, s * 32)
		g.B("gold", s * 11.6, 7.6, -3.6, 7, 1.2, 1.2, 0, 0, s * 44)
		g.B("goldL", s * 15.2, 11.6, -3.6, 1.4, 2, 1.4, 0, 0, -s * 20)
		for i = 0, 4 do
			local x = 6 + i * 2.4
			local top = 5.4 + i * 1.95
			local h = 6.2 + i * 0.7
			g.B(if i % 2 == 0 then "red" else "redD", s * x, top - h, -3.6, 2.4, h, 0.5)
			g.A("goldD", s * (x + 1.1), top - h - 0.7, -3.5, 0.4, h + 0.8, 0.8)
		end
	end)
	-- Kamm
	for i = 0, 3 do
		g.B("red", 0, 9 - i * 0.9, 1.4 - i * 1.9, 0.9, 2.2 - i * 0.2, 1.3)
	end
end

function M.D_Feuerschale(g)
	g.B("basD", 0, 0, 0, 3.6, 1.2, 3.6)
	g.B("red", 0, 1.2, 0, 1.8, 1.4, 1.8)
	g.B("goldD", 0, 2.6, 0, 3.2, 0.7, 3.2)
	g.B("gold", 0, 3.3, 0, 4.4, 0.9, 4.4)
	g.S(function(a)
		g.S(function(b)
			g.A("goldL", a * 2, 4.2, b * 2, 0.6, 0.8, 0.6)
		end)
	end)
end

-- Pflanzen, Steine, Kleines -----------------------------------------------------

function M.D_Bambus(g)
	local s = { { 0, 0, 13 }, { 1.7, 0.6, 10.5 }, { -1.4, 1.1, 11.5 }, { 0.6, -1.6, 9 }, { -1.5, -1, 7.5 }, { 2.4, -1.2, 6 } }
	for i, q in s do
		if g.lite and i > 4 then
			break
		end
		local x, z, h = q[1], q[2], q[3]
		g.B(if i % 2 == 0 then "bam" else "bamD", x, 0, z, 0.7, h, 0.7)
		for k = 1, math.floor(h / 2.6) do
			g.A("bamL", x, k * 2.6, z, 0.9, 0.3, 0.9)
		end
		g.B("grass", x + 0.5, h - 1, z, 2.6, 0.5, 1.2, i * 50, 0, 12)
		g.B("grassL", x - 0.4, h - 0.2, z + 0.2, 2.2, 0.5, 1.1, i * 50 + 90, 0, -14)
		g.A("grassD", x + 0.2, h - 2.6, z - 0.3, 2.4, 0.45, 1, i * 50 + 40, 0, 10)
	end
	g.A("grassD", 0, 0, 0, 3.4, 0.6, 2.6)
end

function M.D_Laterne(g)
	g.B("stoneD", 0, 0, 0, 3, 0.9, 3)
	g.B("stone", 0, 0.9, 0, 1.4, 3, 1.4)
	g.B("stoneD", 0, 3.9, 0, 2.8, 0.7, 2.8)
	g.B("n_lamp", 0, 4.6, 0, 1.6, 1.6, 1.6)
	g.S(function(a)
		g.S(function(b)
			g.A("stone", a * 0.95, 4.6, b * 0.95, 0.5, 1.6, 0.5)
		end)
	end)
	g.B("stoneD", 0, 6.2, 0, 3.6, 0.7, 3.6)
	g.B("stone", 0, 6.9, 0, 2.4, 0.6, 2.4)
	g.B("stoneL", 0, 7.5, 0, 0.9, 0.9, 0.9)
	g.A("grassD", 0.9, 6.95, 1.1, 1.2, 0.35, 1)
	g.A("grass", -1.2, 0.9, 0.9, 0.9, 0.35, 0.9)
end

function M.D_Schwebelaterne(g)
	g.B("gold", 0, 0.5, 0, 1.5, 0.4, 1.5)
	g.B("red", 0, 0.9, 0, 2.2, 0.6, 2.2)
	g.B("n_lamp", 0, 1.5, 0, 2.6, 1.4, 2.6)
	g.B("red", 0, 2.9, 0, 2.2, 0.6, 2.2)
	g.B("gold", 0, 3.5, 0, 1.5, 0.4, 1.5)
	g.A("red", 0, -0.9, 0, 0.3, 1.4, 0.3)
	g.A("gold", 0, -1.4, 0, 0.5, 0.5, 0.5)
end

function M.D_Lotus(g)
	g.B("grass", 0, 0, 0, 3.2, 0.2, 2.4)
	g.B("grassL", 0, 0.02, 0, 2.2, 0.2, 3.2)
	g.B("pinkD", 0, 0.2, 0, 1.7, 0.4, 1.7)
	g.R(4, function(c, s)
		g.A("pink", c * 0.8, 0.4, s * 0.8, 0.7, 0.8, 0.7)
	end)
	g.B("pinkL", 0, 0.5, 0, 0.9, 0.8, 0.9)
	g.A("goldL", 0, 1.3, 0, 0.45, 0.25, 0.45)
end

local function wolke(rx, ry, rz)
	return function(g)
		g.V(2.4, { 0, 0, 0 }, { rx, ry, rz }, function(x, y, z, n)
			local a = (x / rx) ^ 2 + (z / rz) ^ 2
			local top = ry * (1 - a) + n * ry * 0.9
			if y > top or y < -ry * 0.55 or a > 0.95 + n * 0.3 then
				return nil
			end
			return if y < -ry * 0.25 then "cloudX" elseif y < ry * 0.1 then "cloudD" else "cloud"
		end)
	end
end
M.D_Wolke_1 = wolke(19, 8, 10)
M.D_Wolke_2 = wolke(13, 6, 8)
M.D_Wolke_3 = wolke(26, 9, 14)

local function fels(r, h, c, cD, cL, top)
	return function(g)
		g.V(1.1, { 0, h * 0.42, 0 }, { r, h * 0.55, r * 0.85 }, function(x, y, z, n)
			local d = (x / r) ^ 2 + (y / (h * 0.55)) ^ 2 * 0.8 + (z / (r * 0.85)) ^ 2
			if d > 0.9 + n * 0.5 then
				return nil
			end
			if top and y > h * (0.26 - n * 0.2) then
				return top
			end
			return if y > h * 0.12 then cL elseif y < -h * 0.18 then cD else c
		end)
	end
end
M.D_Fels = fels(3.4, 4.6, "rock", "rockD", "rockL", nil)
M.D_Fels_Moos = fels(3.4, 4.6, "rock", "rockD", "rockL", "grass")
M.D_Fels_Schnee = fels(3.4, 4.6, "rock", "rockD", "rockL", "snow")

local function kristalle(c, cL)
	return function(g)
		shard(g, c, cL, 0, 0, 0, 1.6, 7.5, 0, 0)
		shard(g, c, cL, 1.4, 0, 0.6, 1.2, 5, 70, 18)
		shard(g, c, cL, -1.3, 0, 0.7, 1.1, 4.4, -60, 20)
		if not g.lite then
			shard(g, c, cL, 0.2, 0, -1.4, 1, 3.8, 180, 24)
			shard(g, c, cL, 0.3, 0, 1.6, 0.8, 2.8, 10, 26)
		end
	end
end
M.D_Kristalle_Violett = kristalle("violet", "violetL")
M.D_Kristalle_Leuchtend = kristalle("n_violet", "violetL")
M.D_Kristalle_Jade = kristalle("jade", "jadeL")
M.D_Kristalle_Eis = kristalle("iceM", "ice")

--- Kristallbogen: 14 Studs zwischen den Füssen (wie der Felsbogen der Dino-Welt).
function M.D_Kristallbogen(g)
	g.S(function(s)
		g.B("rockD", s * 7, 0, 0, 5, 2.4, 4.6)
		g.B("rock", s * 7, 2.4, 0, 3.8, 3.6, 3.6)
		g.B("rockL", s * 6.6, 6, 0, 3.2, 3, 3)
		g.B("rock", s * 5.2, 8.6, 0, 3.4, 2.4, 2.8)
		shard(g, "violet", "violetL", s * 8.4, 1, 1.4, 1.2, 5, s * 60, 22)
		shard(g, "n_violet", "violetL", s * 5.8, 10, 0, 1.1, 4.2, s * 90, 16)
		g.A("grass", s * 7.3, 2.4, 1.7, 2.4, 0.6, 1.4)
		if not g.lite then
			shard(g, "violet", "violetL", s * 8.6, 0.6, -1.4, 0.9, 3.4, s * 120, 26)
		end
	end)
	g.B("rockL", 0, 9.8, 0, 8, 2.2, 2.8)
	g.B("grass", 0, 12, 0, 6, 0.6, 2.4)
	shard(g, "n_violet", "violetL", 0, 12.2, 0, 1.6, 6, 45, 0)
	g.A("violet", 1.4, 8, 0, 0.8, 1.8, 0.8)
	g.A("violet", -1.8, 8.6, 0, 0.7, 1.2, 0.7)
end

-- Bauten ---------------------------------------------------------------------------

--- Offener Pavillon (12 breit).
function M.D_Pavillon(g)
	g.B("stoneD", 0, 0, 0, 14, 1, 14)
	g.B("stone", 0, 1, 0, 12, 0.6, 12)
	g.S(function(a)
		g.S(function(b)
			g.B("red", a * 4.8, 1.6, b * 4.8, 1.1, 7.4, 1.1)
			g.A("gold", a * 4.8, 1.6, b * 4.8, 1.5, 0.6, 1.5)
		end)
		g.B("redD", 0, 8.2, a * 4.8, 10.6, 0.8, 0.8)
		g.B("redD", a * 4.8, 8.2, 0, 0.8, 0.8, 10.6)
	end)
	roof(g, 0, 9.2, 0, 14, 14, 4, 1, "jade", "jadeD", "gold")
	g.B("redD", 0, 13, 0, 3, 1.2, 3)
	roof(g, 0, 14.4, 0, 6, 6, 3, 0.9, "jade", "jadeD", "gold")
	g.B("gold", 0, 17.1, 0, 0.9, 1.4, 0.9)
	g.B("n_lamp", 0, 6.6, 0, 1.4, 1.4, 1.4)
	g.A("red", 0, 8, 0, 0.8, 0.3, 0.8)
end

--- Drachenboot (17 lang entlang Z, Bug bei +Z, Wasserlinie y = 0).
function M.D_Drachenboot(g)
	g.B("redD", 0, -0.8, 0, 3.6, 1.2, 12)
	g.B("red", 0, 0.4, 0, 4.6, 1.2, 13.4)
	g.B("wood", 0, 1.1, 0, 3.6, 0.55, 12)
	g.B("gold", 2.35, 1.4, 0, 0.3, 0.4, 13.4)
	g.B("gold", -2.35, 1.4, 0, 0.3, 0.4, 13.4)
	-- Hals und Kopf
	g.B("red", 0, 0.6, 7.2, 2.6, 2.4, 2)
	g.B("red", 0, 2.6, 7.9, 1.8, 2.6, 1.6)
	g.B("gold", 0, 5, 8.6, 2.4, 1.9, 2.4)
	g.B("goldL", 0, 5.1, 10.3, 1.8, 1, 1.6)
	g.B("goldD", 0, 4.4, 9.9, 1.5, 0.5, 1.8)
	g.S(function(s)
		g.B("n_eye", s * 1.22, 5.9, 9.1, 0.15, 0.5, 0.5)
		g.B("redL", s * 0.8, 6.8, 7.9, 0.5, 1.5, 0.5, 0, -28, 0)
		g.A("white", s * 0.65, 4.8, 10.7, 0.3, 0.4, 0.3)
		g.A("woodL", s * 3.6, 0.7, 2, 3.4, 0.25, 0.4, 0, 0, s * 12)
		g.A("woodL", s * 3.6, 0.7, -1.4, 3.4, 0.25, 0.4, 0, 0, s * 12)
	end)
	-- Schwanz
	g.B("red", 0, 0.6, -7.2, 2.2, 1.8, 1.8)
	g.B("red", 0, 2.2, -8, 1.4, 1.8, 1.4)
	g.B("gold", 0, 3.8, -8.6, 1.8, 1.4, 1)
	g.A("goldL", 0, 5.2, -8.8, 1, 1, 0.7)
	-- Dach
	g.S(function(a)
		g.S(function(b)
			g.A("goldD", a * 1.6, 1.6, b * 2.4 - 1.5, 0.4, 3.6, 0.4)
		end)
	end)
	g.B("jade", 0, 5.2, -1.5, 5, 0.6, 7)
	g.B("jadeD", 0, 5.8, -1.5, 3, 0.6, 5)
	g.B("gold", 0, 6.4, -1.5, 0.8, 0.5, 4)
end

--- Fels mit goldenem Drachenkopf, aus dem die Himmelsquelle fällt (Wand 26 hoch, Wasser fällt nach +Z).
function M.D_Quellfels(g)
	g.V(2.6, { 0, 13, -3 }, { 15, 14.5, 10 }, function(x, y, z, n)
		local f = 1 - (y + 14.5) / 29 * 0.45
		if math.abs(x) > 14 * f + n * 5 or z < -9.5 * f - n * 4 or z > 8 * f + n * 4 then
			return nil
		end
		if y > 11 + n * 3 then
			return "grass"
		end
		return if n > 0.22 then "rockL" elseif n < -0.2 or y < -9 then "rockD" else "rock"
	end)
	-- Kopf
	g.B("goldD", 0, 17, 5.4, 8.6, 7, 5)
	g.B("gold", 0, 19, 8.6, 6.6, 3.4, 4.6)
	g.B("goldL", 0, 22.4, 7.8, 4.4, 0.8, 4)
	g.B("goldD", 0, 15.8, 8, 5.4, 1.2, 4)
	g.S(function(s)
		g.B("n_eye", s * 3.4, 21.2, 8, 0.3, 1.2, 1.4)
		g.B("goldD", s * 3.2, 22.6, 7.6, 1.4, 0.8, 3, 0, 0, s * 12)
		g.B("red", s * 3.6, 23.4, 4, 1.6, 3.4, 1.6, 0, -18, -s * 14)
		g.B("goldL", s * 4.6, 26.4, 3, 1, 2.6, 1, 0, -28, -s * 16)
		g.A("white", s * 2.5, 17.6, 10.4, 0.7, 1.4, 0.7)
		g.A("red", s * 5.2, 18.6, 5, 2.4, 1.2, 1.6, 0, 0, -s * 10)
		g.A("red", s * 5.2, 20.8, 4.6, 2.6, 1.1, 1.4, 0, 0, s * 12)
	end)
end

--- Eisturm (Stufe 4): schlanker Turm mit blauem Stufendach.
function M.D_Eisturm(g)
	g.B("iceX", 0, 0, 0, 9, 2, 9)
	g.B("iceM", 0, 2, 0, 6.6, 12, 6.6)
	g.B("snow", 0, 14, 0, 8, 1, 8)
	roof(g, 0, 15, 0, 9.4, 9.4, 4, 1.4, "blue", "blueD", "ice")
	g.B("ice", 0, 20.6, 0, 1.2, 2.6, 1.2)
	g.S(function(a)
		g.S(function(b)
			g.B("ice", a * 3.1, 2, b * 3.1, 1.4, 12.6, 1.4)
		end)
		g.B("n_ice", 0, 7.4, a * 3.35, 1.8, 3.4, 0.2)
		g.B("n_ice", a * 3.35, 7.4, 0, 0.2, 3.4, 1.8)
		g.A("iceD", 0, 4, a * 3.4, 3, 0.7, 0.3)
		g.A("ice", a * 2, 12, 4, 0.6, 2, 0.6)
	end)
end

--- Eisschloss (Stufe 5), etwa 44 breit, Front zeigt nach +Z.
function M.D_Eisschloss(g)
	g.B("iceX", 0, 0, 0, 44, 2.4, 26)
	g.B("snow", 0, 2.4, 0, 42, 0.8, 24)
	g.B("iceM", 0, 3.2, -2, 28, 15, 16)
	g.B("ice", 0, 18.2, -2, 30, 1.4, 18)
	roof(g, 0, 19.6, -2, 30, 18, 4, 1.8, "blue", "blueD", "ice")
	g.B("iceM", 0, 24, -2, 11, 12, 9)
	g.B("snow", 0, 36, -2, 13, 1.2, 11)
	roof(g, 0, 37.2, -2, 14, 12, 5, 2, "blue", "blueD", "ice")
	g.B("goldL", 0, 47.2, -2, 1.6, 4, 1.6)
	-- Tor
	g.B("iceX", 0, 3.2, 6.4, 10, 10, 1.2)
	g.B("n_ice", 0, 3.2, 7, 6.4, 7.4, 0.6)
	g.B("n_ice", 0, 10.6, 7, 4, 1.4, 0.6)
	g.A("iceD", 0, 3.2, 7.3, 0.5, 8.8, 0.4)
	g.B("ice", 0, 2.4, 11, 9, 0.8, 6)
	g.S(function(s)
		-- Ecktürme
		g.B("iceD", s * 17, 2.4, 2, 9, 20, 9)
		g.B("ice", s * 17, 22.4, 2, 10.6, 1.4, 10.6)
		roof(g, s * 17, 23.8, 2, 11.4, 11.4, 5, 1.8, "blue", "blueD", "ice")
		g.B("goldL", s * 17, 32.8, 2, 1.2, 2.6, 1.2)
		g.B("n_ice", s * 17, 13, 6.6, 2.4, 5, 0.3)
		g.B("n_ice", s * 17, 5.4, 6.6, 2, 3.4, 0.3)
		g.B("n_ice", s * 9, 8, 6.1, 2, 5, 0.3)
		g.B("n_ice", s * 2.6, 28, 2.6, 1.6, 4.6, 0.3)
		g.B("snow", s * 17, 2.4, 2, 9.8, 1.2, 9.8)
		g.A("ice", s * 13.4, 2.4, 6.4, 1.4, 20, 1.4)
		g.A("ice", s * 20.6, 2.4, 6.4, 1.4, 20, 1.4)
		g.A("iceX", s * 9, 13.4, 6.15, 3.4, 0.7, 0.4)
		g.A("iceX", s * 17, 18.4, 6.65, 4, 0.7, 0.4)
		for i = 0, 3 do
			g.A("ice", s * (4 + i * 2.6), 16.2 - i % 2, 7.2, 0.8, 2 + i % 2, 0.8)
		end
		-- Eiszapfen-Zacken am Fuss
		shard(g, "iceM", "ice", s * 23, 0, 8, 2.4, 10, s * 60, 16)
		shard(g, "iceD", "iceM", s * 24, 0, 3, 2, 7, s * 90, 22)
		-- Drachen-Zierde auf dem Dach
		g.A("ice", s * 11, 24.6, -2, 3, 1.6, 1.4, 0, 0, s * 28)
		g.A("snow", s * 13, 26, -2, 1.6, 1.6, 1.2)
	end)
end

--- Eishöhle (Stufe 3): Kuppel aus Eisblöcken, Öffnung nach +Z.
function M.D_Eishoehle(g)
	g.V(2.2, { 0, 7, 0 }, { 14, 11, 13 }, function(x, y, z, n)
		local d = (x / 13) ^ 2 + ((y + 6) / 15) ^ 2 + (z / 12) ^ 2
		if d > 1 + n * 0.35 or y < -7.5 then
			return nil
		end
		if (x / 7) ^ 2 + ((y + 7) / 9) ^ 2 < 1 and z > -5 then
			return nil
		end
		return if y > 5 + n * 5 then "snow" elseif n > 0.12 then "ice" elseif n < -0.2 then "iceD" else "iceM"
	end)
	g.B("iceX", 0, -0.4, 0, 14, 0.7, 14)
	shard(g, "n_ice", "ice", -3, 0, -3, 1.6, 6, -40, 12)
	shard(g, "n_ice", "ice", 3, 0, -4, 1.3, 4.4, 40, 16)
	for i = -2, 2 do
		g.A("ice", i * 2.2, 9 - math.abs(i) * 1.6, 8, 0.8, 2.2 - math.abs(i) * 0.4, 0.8)
	end
end

--- Nebeninsel (Hintergrund): Fels mit Wiese, unten spitz. Oberkante y = 0, Radius etwa 20.
function M.D_Nebeninsel(g)
	g.V(3.4, { 0, -14, 0 }, { 21, 17, 19 }, function(x, y, z, n)
		local t = (14 - y) / 31
		local r = 19 * (1 - math.max(t, 0) ^ 1.25) + n * 9
		if math.sqrt(x * x + z * z * 1.15) > r or y > 14 then
			return nil
		end
		if y > 9.5 then
			return if n > 0.15 then "grassL" else "grass"
		elseif y > 5 then
			return "earth"
		end
		return if n > 0.15 then "rockL" elseif n < -0.15 then "rockD" else "rock"
	end)
end

--- Portal zurück auf die Dracheninsel: Gold-Jade-Ring auf Sockel, Öffnung 9 breit, Front +Z.
function M.D_Portal(g)
	g.B("stoneD", 0, 0, 0, 18, 1.2, 8)
	g.B("stone", 0, 1.2, 0, 15, 0.8, 6)
	g.R(16, function(c, s, i)
		local y = 9.6 + s * 6.6
		if y > 2.6 then
			g.B(if i % 2 == 0 then "gold" else "jade", c * 6.6, y - 1.35, 0, 2.7, 2.7, 2.4, 0, 0, i * 22.5)
			if i % 4 == 0 then
				g.A("goldL", c * 8.2, 9.6 + s * 8.2 - 0.8, 0, 1.6, 1.6, 1.6, 0, 0, i * 22.5 + 45)
			end
		end
	end)
	g.S(function(s)
		g.B("red", s * 7.4, 2, 0, 2.6, 3, 3.4)
		g.B("gold", s * 7.4, 5, 0, 3, 0.6, 3.8)
		g.B("n_lamp", s * 7.9, 1.2, 3, 1.2, 1.4, 1.2)
		g.A("goldL", s * 2.6, 17.2, 0, 0.9, 2.4, 0.9, 0, 0, s * 24)
	end)
	g.B("red", 0, 17, 0, 2.4, 2.4, 2.6)
	g.B("n_storm", 0, 17.6, 0, 1.3, 1.3, 2.9)
end

return { colors = colors, models = M }
