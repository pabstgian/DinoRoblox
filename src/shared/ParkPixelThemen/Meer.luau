--!nonstrict
--[[
	ParkPixelThemen/Meer – Modelle des Unterwasser-Parks (21.12.2026). Aufbau und Befehle: siehe ParkPixelThemen.
	Mauer-Stücke: 24 Studs entlang X, +Z = aussen, Boden y = 0.
]]
local rgb = Color3.fromRGB

local colors = {
	coral = rgb(232, 96, 79), coralD = rgb(184, 67, 58), coralL = rgb(255, 140, 115),
	pink = rgb(245, 139, 184), pinkD = rgb(212, 97, 143), pinkL = rgb(255, 186, 214),
	violet = rgb(164, 107, 216), violetD = rgb(123, 71, 174), violetL = rgb(200, 156, 240),
	yellow = rgb(255, 201, 60), yellowD = rgb(222, 156, 34), orange = rgb(255, 154, 60), orangeD = rgb(218, 112, 36),
	teal = rgb(43, 179, 176), tealD = rgb(27, 128, 127), tealL = rgb(111, 224, 214),
	sand = rgb(239, 223, 184), sandD = rgb(216, 192, 140), sandX = rgb(190, 162, 112),
	pearl = rgb(255, 246, 240), pearlD = rgb(232, 214, 224), gold = rgb(242, 182, 50), goldL = rgb(255, 217, 104), goldD = rgb(184, 122, 28),
	ruin = rgb(212, 206, 184), ruinD = rgb(170, 163, 140), ruinX = rgb(128, 134, 120), moss = rgb(94, 154, 98),
	kelp = rgb(63, 158, 90), kelpD = rgb(44, 122, 72), kelpL = rgb(121, 196, 94),
	rock = rgb(107, 100, 128), rockD = rgb(78, 72, 99), rockL = rgb(138, 130, 160),
	bas = rgb(58, 52, 64), basD = rgb(40, 36, 46), basL = rgb(82, 74, 90),
	eel = rgb(75, 91, 168), eelD = rgb(52, 64, 124), eelL = rgb(112, 132, 208),
	shark = rgb(95, 125, 150), sharkD = rgb(70, 96, 122), sharkL = rgb(135, 164, 186), belly = rgb(238, 242, 244), gum = rgb(200, 78, 92),
	deep = rgb(34, 48, 92), deepL = rgb(52, 74, 130), deepX = rgb(22, 30, 62),
	wood = rgb(122, 82, 54), woodD = rgb(86, 56, 38), woodL = rgb(158, 112, 74), steel = rgb(130, 146, 160), steelD = rgb(86, 100, 114),
	ink = rgb(26, 28, 40), white = rgb(250, 250, 250), glass = rgb(150, 226, 246), blue = rgb(64, 132, 220), blueL = rgb(120, 184, 250),
	n_glow = rgb(92, 242, 255), n_pink = rgb(255, 138, 224), n_green = rgb(140, 255, 176), n_eel = rgb(255, 233, 74), n_lava = rgb(255, 112, 30), n_lavaL = rgb(255, 196, 70),
	n_lamp = rgb(255, 226, 140), n_pearl = rgb(255, 232, 246), n_eye = rgb(255, 236, 110),
}

local M = {}

--- Offene Muschel: x,y,z = Scharnier hinten unten, s = Massstab, c/cD/cL Farben. Schaut nach +Z.
local function clam(g, x, y, z, s, c, cD, cL, pearl)
	g.B(c, x, y, z, 4 * s, 0.8 * s, 3 * s)
	g.B(cL, x, y + 0.8 * s, z, 3.2 * s, 0.25 * s, 2.4 * s)
	for i = -2, 2 do
		local h = (3.4 - math.abs(i) * 0.55) * s
		g.B(if i % 2 == 0 then c else cD, x + i * 0.84 * s, y + 0.5 * s, z - 1.5 * s, 0.84 * s, h, 0.7 * s, 0, -16, 0)
		g.A(cL, x + i * 0.84 * s, y + 0.5 * s, z - 1.12 * s, 0.6 * s, h * 0.86, 0.25 * s, 0, -16, 0)
	end
	if pearl then
		g.B(pearl, x, y + 0.9 * s, z, 1.3 * s, 1.3 * s, 1.3 * s)
		g.A("white", x - 0.3 * s, y + 1.7 * s, z + 0.55 * s, 0.4 * s, 0.4 * s, 0.25 * s)
	end
end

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

--- Kleine Astkoralle.
local function ast(g, x, y, z, s, c, cL)
	g.B(c, x, y, z, 0.9 * s, 2 * s, 0.9 * s)
	g.S(function(a)
		g.B(c, x + a * 0.95 * s, y + 1.3 * s, z, 1.1 * s, 0.6 * s, 0.6 * s)
		g.B(c, x + a * 1.3 * s, y + 1.8 * s, z, 0.6 * s, (1.6 + a * 0.35) * s, 0.6 * s)
		g.A(cL, x + a * 1.3 * s, y + (3.35 + a * 0.35) * s, z, 0.7 * s, 0.4 * s, 0.7 * s)
	end)
	g.B(c, x, y + 2 * s, z, 0.65 * s, 1.8 * s, 0.65 * s)
	g.A(cL, x, y + 3.8 * s, z, 0.75 * s, 0.45 * s, 0.75 * s)
	g.A(c, x, y + 1 * s, z + 0.9 * s, 0.5 * s, 0.5 * s, 1 * s)
	g.A(cL, x, y + 1.4 * s, z + 1.25 * s, 0.55 * s, 1.1 * s, 0.55 * s)
end

local function rohr(g, x, y, z, s, c, cD, cL)
	for i, q in { { 0, 0, 4.4, 1.3 }, { 1.2, 0.5, 3.2, 1.1 }, { -1.1, 0.6, 2.6, 1.1 }, { 0.3, -1.2, 2.2, 1 }, { 0.2, 1.4, 1.6, 0.9 } } do
		if not (g.lite and i > 3) then
			g.B(if i % 2 == 0 then cD else c, x + q[1] * s, y, z + q[2] * s, q[4] * s, q[3] * s, q[4] * s)
			g.B(cL, x + q[1] * s, y + q[3] * s, z + q[2] * s, (q[4] + 0.25) * s, 0.35 * s, (q[4] + 0.25) * s)
			g.A("ink", x + q[1] * s, y + (q[3] + 0.3) * s, z + q[2] * s, q[4] * 0.55 * s, 0.1 * s, q[4] * 0.55 * s)
		end
	end
end

-- Gehege 1: Muscheln mit Perlenkette ---------------------------------------------

function M.M_Muschelpfosten(g)
	g.B("rockD", 0, 0, 0, 2, 0.7, 2)
	g.B("rock", 0, 0.7, 0, 1.3, 1.5, 1.3)
	clam(g, 0, 2.2, 0.1, 0.6, "coral", "coralD", "coralL", "pearl")
	g.A("kelp", 0.8, 0, 0.8, 0.3, 1.5, 0.3)
	g.A("kelpL", -0.8, 0, 0.7, 0.3, 1.1, 0.3)
end

function M.M_Muscheltor(g)
	g.S(function(s)
		local x = s * 9.4
		g.B("rockD", x, 0, 0, 4.6, 1.4, 4.4)
		g.B("rock", x, 1.4, 0, 3.4, 1.4, 3.4)
		-- Schneckenhaus als Säule, nach oben schmaler
		for i = 0, 4 do
			local w = 3.2 - i * 0.5
			g.B(if i % 2 == 0 then "sand" else "coralL", x, 2.8 + i * 1.9, 0, w, 1.9, w, i * 14)
			g.A("coral", x, 4.3 + i * 1.9, 0, w + 0.3, 0.35, w + 0.3, i * 14)
		end
		g.B("goldL", x, 12.3, 0, 0.8, 1.2, 0.8)
		ast(g, x + s * 1.8, 1, 1.6, 0.7, "pink", "pinkL")
		-- Perlenkette im Bogen
		for i = 1, 4 do
			local t = i / 5
			g.B(if i % 2 == 0 then "pearl" else "pearlD", s * (9.4 - 6.4 * t), 10.6 + math.sin(t * 1.6) * 1.6, 0, 0.9, 0.9, 0.9)
		end
		g.B("n_lamp", s * 5.6, 8.9, 0, 1, 1.2, 1)
		g.A("goldD", s * 5.6, 10.1, 0, 0.7, 0.9, 0.7)
	end)
	clam(g, 0, 11.4, 0.4, 1.1, "coral", "coralD", "coralL", "n_pearl")
	g.B("goldD", 0, 11, 0.2, 6.4, 0.7, 1.2)
end

-- Gehege 2: Korallenzaun --------------------------------------------------------

function M.M_Korallenzaun(g)
	g.B("sandX", 0, 0, 0, 24, 0.9, 2.4)
	g.B("sandD", 0, 0.9, 0, 24, 0.5, 1.8)
	g.B("coral", 0, 4.4, 0, 24, 0.8, 0.8)
	local set = { { "coral", "coralL" }, { "yellow", "goldL" }, { "pink", "pinkL" }, { "violet", "violetL" }, { "orange", "goldL" }, { "teal", "tealL" } }
	for i = 0, 5 do
		local x = -10 + i * 4
		local q = set[i + 1]
		if i % 3 == 1 then
			rohr(g, x, 1.2, 0, 0.8, q[1], q[1], q[2])
		else
			ast(g, x, 1.2, 0, 1.12, q[1], q[2])
		end
		g.B("coralD", x + 2, 1.4, 0, 0.7, 3, 0.7)
		g.A("pearl", x + 2, 5.2, 0, 0.9, 0.9, 0.9)
		g.A("kelpL", x + 1.2, 1.3, 0.7, 0.3, 1.6, 0.3)
	end
end

function M.M_Korallenpfosten(g)
	g.B("rockD", 0, 0, 0, 3.2, 1.3, 3.2)
	g.B("rock", 0, 1.3, 0, 2.4, 4.4, 2.4)
	g.B("gold", 0, 5.7, 0, 2.8, 0.5, 2.8)
	clam(g, 0, 6.2, 0.2, 0.62, "pink", "pinkD", "pinkL", "pearl")
	g.A("moss", 0.9, 2, 1.2, 0.7, 1, 0.3)
	g.A("rockL", -0.6, 3.6, 1.2, 0.9, 0.7, 0.3)
	g.A("kelp", 1.2, 0, 1.5, 0.35, 2.4, 0.35)
end

function M.M_Korallentor(g)
	g.S(function(s)
		local x = s * 9.8
		g.B("rockD", x, 0, 0, 5, 2, 5)
		g.B("rock", x, 2, 0, 3.8, 3, 3.8)
		g.B("coral", x, 5, 0, 2.8, 4.4, 2.8)
		g.B("coral", x - s * 1, 9.2, 0, 2.6, 2.6, 2.4)
		g.B("coral", x - s * 3, 11, 0, 3, 2.2, 2.2)
		g.B("coralD", x + s * 1.9, 7, 0, 1.6, 1.4, 1.4)
		g.B("coralL", x + s * 2.5, 8, 0, 1.2, 2.8, 1.2)
		g.B("coralL", x - s * 0.6, 11.8, 0, 1.3, 2.6, 1.3)
		ast(g, x + s * 1, 1.8, 2.2, 0.9, "yellow", "goldL")
		rohr(g, x - s * 1.4, 1.8, 2, 0.6, "violet", "violetD", "violetL")
		g.B("n_lamp", x - s * 4.4, 8.4, 0, 1.2, 1.5, 1.2)
		g.A("goldD", x - s * 4.4, 9.9, 0, 0.8, 1.2, 0.8)
		g.A("pearl", s * 3.6, 13.2, 0, 1, 1, 1)
	end)
	g.B("coral", 0, 11.6, 0, 11, 1.8, 2)
	g.B("coralL", 0, 13.4, 0, 6, 0.8, 1.6)
	clam(g, 0, 13.8, 0.4, 0.9, "teal", "tealD", "tealL", "n_pearl")
end

-- Gehege 3: Ruinenmauer der versunkenen Stadt -------------------------------------

function M.M_Ruinenmauer(g)
	g.B("ruinX", 0, 0, 0, 24, 1.8, 3.8)
	g.B("ruin", 0, 1.8, 0, 24, 5.4, 2.6)
	g.B("ruinD", 0, 7.2, 0, 24, 0.8, 3.2)
	-- abgebrochene Krone
	g.B("ruin", -8.5, 8, 0, 7, 2.6, 2.4)
	g.B("ruin", -1.5, 8, 0, 5, 1.4, 2.4)
	g.B("ruin", 8, 8, 0, 6, 2.6, 2.4)
	if g.lite then
		g.B("teal", 0, 4, 0, 16, 1.4, 2.8)
		return
	end
	g.B("ruinD", -9.5, 10.6, 0, 5, 0.7, 2.8)
	g.B("ruinD", 8.6, 10.6, 0, 4.8, 0.7, 2.8)
	for i = 0, 2 do
		local x = -8 + i * 8
		g.S(function(s)
			-- Relief: Welle und Dreizack im Wechsel
			g.B("tealD", x, 2.7, s * 1.35, 5, 3.6, 0.2)
			if i % 2 == 0 then
				g.B("gold", x, 3, s * 1.45, 0.5, 3, 0.25)
				g.B("gold", x, 4.3, s * 1.45, 2.4, 0.5, 0.25)
				g.A("gold", x + 1, 4.8, s * 1.45, 0.5, 1.2, 0.25)
				g.A("gold", x - 1, 4.8, s * 1.45, 0.5, 1.2, 0.25)
			else
				for k = -1, 1 do
					g.B("tealL", x + k * 1.6, 3.4, s * 1.45, 0.9, 0.6, 0.25)
					g.A("tealL", x + k * 1.6 + 0.5, 4, s * 1.45, 0.6, 1, 0.25)
					g.A("tealL", x + k * 1.6, 4.7, s * 1.45, 0.9, 0.5, 0.25)
				end
			end
		end)
	end
	g.B("moss", -4, 7.9, 0.9, 3, 0.5, 1.6)
	g.B("moss", 5, 1.7, 1.6, 4, 0.5, 1)
	g.B("moss", 2, 5.4, 1.35, 0.8, 2.6, 0.3)
	g.B("kelp", 3.6, 8, 0.4, 0.4, 2.8, 0.4)
	g.B("kelpL", 4.2, 8, -0.3, 0.4, 2, 0.4)
	g.B("ruinD", 11, 3, 1.3, 1.8, 1, 0.3)
	g.B("ruinD", -11.2, 5.4, 1.3, 1.4, 0.9, 0.3)
	ast(g, 2.6, 8, 0, 0.55, "coral", "coralL")
end

local function saeule(h, broken)
	return function(g)
		g.B("ruinX", 0, 0, 0, 4.8, 1.2, 4.8)
		g.B("ruinD", 0, 1.2, 0, 4, 0.8, 4)
		g.B("ruin", 0, 2, 0, 2.8, h - 4, 2.8)
		g.S(function(a)
			g.A("ruinD", a * 0.75, 2, 1.42, 0.45, h - 4, 0.12)
			g.A("ruinD", a * 0.75, 2, -1.42, 0.45, h - 4, 0.12)
			g.A("ruinD", 1.42, 2, a * 0.75, 0.12, h - 4, 0.45)
			g.A("ruinD", -1.42, 2, a * 0.75, 0.12, h - 4, 0.45)
		end)
		g.B("moss", 0.6, 2, 1.3, 1.6, 1.4, 0.4)
		if broken then
			g.B("ruin", -0.6, h - 2, -0.4, 1.6, 1.2, 1.8)
			g.B("ruinD", 0.7, h - 2, 0.5, 1.2, 0.5, 1.4)
			g.B("ruin", 4.6, 0, 1.6, 2.6, 2.6, 4, 35)
			g.A("ruinD", 4.6, 0.5, 1.6, 1.6, 1.6, 4.2, 35)
		else
			g.B("ruinD", 0, h - 2, 0, 3.6, 0.8, 3.6)
			g.B("ruin", 0, h - 1.2, 0, 4.8, 1.2, 4.8)
			g.B("gold", 0, h - 2.6, 0, 3.1, 0.6, 3.1)
			g.A("kelp", 1.8, h - 3.4, 1.9, 0.4, 3.6, 0.4)
		end
	end
end
M.M_Saeule = saeule(14, false)
M.M_Saeule_Kaputt = saeule(9, true)

function M.M_Ruinenpfeiler(g)
	saeule(12.6, false)(g)
	g.B("goldD", 0, 12.6, 0, 2.6, 0.7, 2.6)
	g.B("n_glow", 0, 13.3, 0, 1.6, 1.6, 1.6)
end

function M.M_Ruinentor(g)
	g.S(function(s)
		for i = 0, 1 do
			local x = s * (11.5 + i * 5)
			g.B("ruinX", x, 0, 0, 4.4, 1.8, 5.4)
			g.B("ruin", x, 1.8, 0, 3, 12, 3)
			g.B("ruinD", x, 13.8, 0, 4, 1, 4.4)
			g.B("gold", x, 12.8, 0, 3.4, 0.6, 3.4)
			for k = -1, 1 do
				g.A("ruinD", x + k * 0.9, 1.8, 1.55, 0.4, 11, 0.15)
			end
		end
		g.B("n_glow", s * 9, 8, 0.8, 1.2, 1.6, 1.2)
		g.A("goldD", s * 9, 9.6, 0.8, 1.6, 0.5, 1.6)
		g.A("goldD", s * 9.6, 10.1, 0.8, 1.8, 0.4, 0.4)
		g.A("moss", s * 14, 1.6, 2.4, 3.6, 0.7, 1.4)
		ast(g, s * 19.5, 0, 1.4, 1, if s > 0 then "coral" else "violet", if s > 0 then "coralL" else "violetL")
		g.B("ruin", s * 15, 18.4, 0, 5, 1.2, 4.4)
		g.A("kelp", s * 17.6, 13, 2, 0.5, 4, 0.5)
	end)
	g.B("ruin", 0, 14.8, 0, 37, 2.8, 4.8)
	g.B("ruinD", 0, 17.6, 0, 39, 0.9, 5.6)
	g.B("ruin", 0, 18.5, 0, 28, 1.6, 4)
	g.B("ruin", 0, 20.1, 0, 20, 1.6, 4)
	g.B("ruin", 0, 21.7, 0, 12, 1.6, 4)
	g.B("ruinD", 0, 23.3, 0, 5, 1, 4.4)
	-- Dreizack im Giebel
	g.B("gold", 0, 18.8, 2.15, 0.7, 4, 0.4)
	g.B("gold", 0, 20.6, 2.15, 4, 0.7, 0.4)
	g.A("gold", 1.7, 21.2, 2.15, 0.7, 1.5, 0.4)
	g.A("gold", -1.7, 21.2, 2.15, 0.7, 1.5, 0.4)
	g.A("moss", -6, 20.1, 1.4, 4, 0.5, 1.6)
	g.A("moss", 9, 18.5, 1.6, 4, 0.5, 1.6)
end

-- Gehege 4: Zitteraal-Zaun ----------------------------------------------------------

function M.M_Aalmauer(g)
	g.B("rockD", 0, 0, 0, 24, 2, 4)
	g.B("rock", 0, 2, 0, 24, 2.4, 2.8)
	-- Zitteraal schlängelt sich als Welle über die Mauer
	local wave = { 5.4, 7.2, 8.6, 9.2, 8.6, 7.2, 5.4, 4.6 }
	for i = 0, 7 do
		local x = -10.5 + i * 3
		g.B("eel", x, wave[i + 1], 0, 3.1, 2, 1.9)
		g.B("n_eel", x, wave[i + 1] + 0.75, 0, 3.1, 0.45, 2.1)
		g.A("eelD", x, wave[i + 1] + 2, 0, 2.2, 0.8, 0.5)
		g.A("eelL", x, wave[i + 1] - 0.25, 0, 2.6, 0.3, 1.5)
	end
	if g.lite then
		return
	end
	for i = 0, 3 do
		local x = -9 + i * 6
		g.B("rockL", x, 2, 0, 1.6, 3, 3.6)
		g.B("n_glow", x, 5, 0, 0.8, 0.8, 0.8)
		g.B("teal", x + 2.6, 1.8, 1.9, 0.5, 2, 0.5)
		g.B("tealL", x + 3.3, 1.8, 1.8, 0.5, 1.3, 0.5)
	end
end

function M.M_Aalpfosten(g)
	g.B("rockD", 0, 0, 0, 5.6, 2.4, 5.6)
	g.B("rock", 0, 2.4, 0, 4, 6, 4)
	g.B("rockL", 0, 8.4, 0, 4.8, 1, 4.8)
	g.B("goldD", 0, 9.4, 0, 3.4, 0.7, 3.4)
	g.B("n_eel", 0, 10.1, 0, 2.2, 2.2, 2.2)
	g.S(function(s)
		g.A("goldD", s * 1.4, 10.1, 1.4, 0.5, 2.8, 0.5)
		g.A("goldD", s * 1.4, 10.1, -1.4, 0.5, 2.8, 0.5)
		g.A("n_glow", s * 2.05, 4.6, 0, 0.2, 1.8, 1.4)
	end)
	g.A("goldD", 0, 12.9, 0, 3.4, 0.5, 3.4)
end

--- Turm mit aufgerichtetem Zitteraal (Tor der Stufe 4).
function M.M_Aaltorturm(g)
	g.B("rockD", 0, 0, 0, 10, 3, 10)
	g.B("rock", 0, 3, 0, 7.4, 11, 7.4)
	g.B("rockL", 0, 14, 0, 8.8, 1.4, 8.8)
	g.B("goldD", 0, 15.4, 0, 6.4, 0.8, 6.4)
	-- Aal windet sich hoch
	local ring = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
	for i = 0, 7 do
		local q = ring[i % 4 + 1]
		local sx, sz = if q[1] ~= 0 then 2 else 9.4, if q[1] ~= 0 then 9.4 else 2
		local y = 3.4 + i * 1.35
		g.B("eel", q[1] * 4.4, y, q[2] * 4.4, sx, 1.9, sz)
		g.B("n_eel", q[1] * 4.5, y + 0.7, q[2] * 4.5, sx + 0.1, 0.45, sz)
	end
	g.B("eel", 0, 16, 0, 3, 6.4, 3)
	g.B("n_eel", 0, 17.4, 0, 3.2, 0.5, 3.2)
	g.B("n_eel", 0, 19.6, 0, 3.2, 0.5, 3.2)
	g.B("eel", 0, 21.6, 1.4, 4, 3.4, 6)
	g.B("eelL", 0, 21, 1.8, 3.4, 0.7, 5.6)
	g.B("eelD", 0, 25, 0.6, 0.7, 1.4, 4)
	g.S(function(s)
		g.B("n_eye", s * 2.05, 23.2, 2.6, 0.25, 1, 1.2)
		g.A("ink", s * 2.15, 23.4, 2.8, 0.25, 0.6, 0.5)
		g.A("eelD", s * 2.4, 21.8, -0.8, 1.4, 1.8, 0.5, s * 25)
		g.A("white", s * 1.2, 20.8, 4.2, 0.4, 0.7, 0.4)
		g.A("tealL", s * 4.6, 0, 4.8, 0.9, 3.4, 0.9)
		g.A("teal", s * 5.3, 0, 4.2, 0.8, 2.2, 0.8)
	end)
end

function M.M_Aaltorbalken(g)
	g.B("rock", 0, 0, 0, 33, 2.4, 3)
	g.B("goldD", 0, 2.4, 0, 33, 0.6, 3.6)
	for i = -2, 2 do
		g.A("n_glow", i * 6, 0.8, 0, 1, 1, 3.3)
		g.A("rockL", i * 6 + 3, -0.2, 0, 1.4, 2.8, 3.4)
	end
end

-- Gehege 5: Muschel-Festung ----------------------------------------------------------

local function burgmauer(f)
	return function(g)
		g.B("rockD", 0, 0, 0, 24, 2.4, 6)
		g.B("coral", 0, 2.4, 0, 24, 9.6, 4.4)
		g.B("gold", 0, 11.2, 0, 24, 0.7, 5)
		g.B("coralD", 0, 12, 0, 24, 1, 5.4)
		if g.lite then
			g.B("teal", -6, 13, 1.2, 4, 2.4, 2)
			g.B("teal", 6, 13, 1.2, 4, 2.4, 2)
			g.B("pearl", 0, 6, 0, 2.6, 2.6, 4.8)
			return
		end
		for i = 0, 3 do
			local x = -9 + i * 6
			-- Fächer-Muscheln als Zinnen
			for k = -1, 1 do
				g.B(if k == 0 then "tealL" else "teal", x + k * 1.2, 13, 1.4, 1.2, 3.4 - math.abs(k) * 0.9, 1.2)
			end
			g.B("gold", x, 13, 1.7, 3.8, 0.6, 1.4)
			g.B("coralL", x, 2.4, 0, 1.4, 8.8, 5.2)
			g.A("gold", x, 9.6, 0, 1.8, 0.7, 5.5)
		end
		g.S(function(s)
			for k = -1, 1 do
				local x = k * 6
				if (k + f) % 2 == 0 then
					-- grosse Perle im Goldrahmen
					g.B("gold", x, 5.2, s * 2.25, 3.2, 3.2, 0.25)
					g.B("pearl", x, 5.8, s * 2.4, 2, 2, 0.5)
					g.A("white", x - 0.5, 7, s * 2.7, 0.5, 0.5, 0.15)
				else
					g.B("pinkL", x, 3.6, s * 2.25, 2.6, 0.9, 0.25)
					g.B("pink", x, 4.5, s * 2.25, 3.4, 1.6, 0.25)
					g.B("pinkL", x, 6.1, s * 2.25, 2.4, 1.2, 0.25)
					g.A("pinkD", x, 4, s * 2.35, 0.3, 3, 0.2)
				end
			end
		end)
		g.A("kelp", -11 * f, 2.2, 2.8, 0.5, 4.4, 0.5)
		g.A("kelpL", -10.2 * f, 2.2, 3, 0.5, 3, 0.5)
		g.A("rockL", 7 * f, 0.9, 3.05, 2.4, 0.9, 0.3)
		g.A("moss", 1 * f, 2.2, 2.6, 3.4, 0.5, 0.8)
	end
end
M.M_Burg_Mauer_A = burgmauer(0)
M.M_Burg_Mauer_B = burgmauer(1)

function M.M_Burg_Banner(g)
	g.B("goldD", 0, 6.4, 0, 4.2, 0.5, 0.5)
	g.B("teal", 0, 0.8, 0, 3.2, 5.6, 0.25)
	g.B("teal", 0, -0.2, 0, 1.4, 1, 0.25)
	g.A("goldL", 0, 5.4, 0.1, 3.2, 0.5, 0.25)
	g.A("pearl", 0, 2.6, 0.15, 1.5, 1.5, 0.35)
	g.A("tealD", 1.35, 0.8, 0.05, 0.5, 5.6, 0.25)
end

--- Stufenkuppel.
local function dome(g, x, y, z, w, h, n, c, cD, cL)
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local ww = w * math.sqrt(1 - t * t * 0.96)
		g.B(if i % 2 == 0 then c else cD, x, y + i * h / n, z, ww, h / n, ww * 0.72)
		g.B(if i % 2 == 0 then c else cD, x, y + i * h / n, z, ww * 0.72, h / n, ww)
	end
	g.A(cL, x - w * 0.18, y + h * 0.3, z + w * 0.47, w * 0.12, h * 0.3, 0.4)
end

function M.M_Burg_Turm(g)
	g.B("rockD", 0, 0, 0, 13, 3.4, 13)
	g.B("coral", 0, 3.4, 0, 10, 14.6, 10)
	g.B("gold", 0, 18, 0, 11.4, 0.9, 11.4)
	g.B("pearl", 0, 18.9, 0, 10.4, 1.4, 10.4)
	dome(g, 0, 20.3, 0, 11.4, 7.6, 5, "teal", "tealD", "tealL")
	g.B("gold", 0, 27.9, 0, 2.4, 0.8, 2.4)
	g.B("n_pearl", 0, 28.7, 0, 2, 2, 2)
	g.B("goldL", 0, 30.7, 0, 0.7, 1.6, 0.7)
	g.S(function(a)
		g.S(function(b)
			g.B("coralL", a * 4.8, 3.4, b * 4.8, 1.8, 14.6, 1.8)
			g.B("pearl", a * 5.2, 18.9, b * 5.2, 1.6, 1.6, 1.6)
		end)
		g.B("goldD", 0, 10.6, a * 5.05, 3.6, 4.6, 0.3)
		g.B("n_glow", 0, 11, a * 5.15, 2.6, 3.8, 0.3)
		g.B("goldD", a * 5.05, 10.6, 0, 0.3, 4.6, 3.6)
		g.B("n_glow", a * 5.15, 11, 0, 0.3, 3.8, 2.6)
		g.A("pink", 0, 4.6, a * 5.1, 3, 2.2, 0.3)
		g.A("pinkL", 0, 6.8, a * 5.1, 2, 1, 0.3)
		g.A("pink", a * 5.1, 4.6, 0, 0.3, 2.2, 3)
		g.A("pinkL", a * 5.1, 6.8, 0, 0.3, 1, 2)
	end)
	ast(g, 5.8, 3, 5.8, 1, "yellow", "goldL")
	g.A("kelp", -6, 3, 5.6, 0.6, 5, 0.6)
end

--- Tor der Muschel-Festung: man läuft durch das Maul eines Megalodons. Schnauze nach +Z, Durchgang 22 breit, 11 hoch.
function M.M_Haitor(g)
	g.B("shark", 0, 13, -1, 27, 8, 12)
	g.B("sharkD", 0, 21, -2, 22, 2.4, 10)
	g.B("shark", 0, 14, 7, 21, 6.4, 5)
	g.B("sharkL", 0, 14.8, 11, 14, 4.4, 3.6)
	g.B("sharkD", 0, 19.2, 10, 12, 0.8, 5)
	g.B("gum", 0, 11.6, 3.6, 20, 1.6, 12)
	g.B("belly", 0, 12.4, 10.6, 13.6, 1.8, 3)
	-- Rückenflosse in Stufen
	for i = 0, 3 do
		g.B(if i % 2 == 0 then "sharkD" else "shark", 0, 23.4 + i * 2, -3.4 - i * 1.1, 1.8, 2, 7 - i * 1.6)
	end
	g.S(function(s)
		-- Backen bis zum Boden
		g.B("shark", s * 13.4, 0, -2, 4.4, 13.4, 9)
		g.B("belly", s * 12.6, 0, 1.6, 4, 5, 9)
		g.B("gum", s * 11.6, 5, 2.6, 1.6, 7, 6)
		g.B("sharkD", s * 15.9, 4, -2, 0.8, 7, 5)
		-- Unterkiefer läuft vorne aus
		g.B("belly", s * 11.6, 0, 8, 3.4, 3.2, 6)
		g.B("gum", s * 10.9, 3.2, 6.6, 1.8, 0.6, 7)
		-- Augen
		g.B("ink", s * 13.55, 16, 3, 0.4, 2.8, 3)
		g.B("n_eye", s * 13.7, 16.8, 3.4, 0.35, 1.3, 1.3)
		g.B("sharkD", s * 13.4, 18.8, 3, 1.4, 1, 4.6, 0, 8, 0)
		-- Kiemen, Brustflosse, Nasenloch
		for i = 0, 2 do
			g.A("sharkD", s * 15.7, 6, -4.6 + i * 1.9, 0.4, 6, 0.6)
		end
		g.B("sharkD", s * 18, 4.4, -3.6, 5, 1.2, 4.4, 0, 0, -s * 24)
		g.A("sharkD", s * 21, 2.8, -4.4, 3, 1, 2.8, 0, 0, -s * 30)
		g.A("ink", s * 3.4, 17.4, 12.85, 1.2, 0.8, 0.2)
		-- Zahnreihen oben
		for i = 0, 4 do
			g.B("white", s * (1.4 + i * 2.1), 9 + (i % 2) * 0.5, 11.4 - math.max(0, i - 2) * 2, 1.3, 3 - (i % 2) * 0.5, 0.9)
		end
		for i = 0, 3 do
			g.B("white", s * 10.4, 9.2 + (i % 2) * 0.4, 6 - i * 2.1, 0.9, 2.8 - (i % 2) * 0.4, 1.2)
			g.B("white", s * 10.8, 3.6, 9.4 - i * 1.9, 0.9, 2.3 - (i % 2) * 0.5, 1.1)
		end
	end)
end

-- Korallen, Pflanzen, Steine --------------------------------------------------------------

local PAIRS = { Rot = { "coral", "coralD", "coralL" }, Gelb = { "yellow", "yellowD", "goldL" }, Violett = { "violet", "violetD", "violetL" }, Pink = { "pink", "pinkD", "pinkL" }, Blau = { "teal", "tealD", "tealL" }, Orange = { "orange", "orangeD", "goldL" } }

for name, c in PAIRS do
	--- Gruppe aus zwei Korallen auf einem Stein (Grösse eines Buschs, 6 breit).
	M["M_Koralle_" .. name] = function(g)
		g.B("rock", 0, 0, 0, 4.4, 0.9, 3.4)
		g.B("rockD", -1, 0, 1, 3.4, 0.6, 2.6, 20)
		ast(g, -0.7, 0.7, -0.2, 1.15, c[1], c[3])
		rohr(g, 2, 0.4, 0.8, 0.55, c[2], c[1], c[3])
		ast(g, -1.9, 0.4, 1.3, 0.6, c[2], c[3])
	end
	M["M_Hirnkoralle_" .. name] = function(g)
		g.V(0.8, { 0, 1.3, 0 }, { 3.2, 2.4, 3.2 }, function(x, y, z, n)
			if x * x + z * z + (y + 1) ^ 2 * 1.5 > 9.6 + n * 3 or y < -1.7 then
				return nil
			end
			return if math.floor(x / 0.8 + 0.5 + math.floor(z / 1.6)) % 3 == 0 then c[2] else (if y > 0.7 then c[3] else c[1])
		end)
	end
	M["M_Tischkoralle_" .. name] = function(g)
		g.B(c[2], 0, 0, 0, 1.4, 2.2, 1.4)
		g.B(c[1], 0, 2.2, 0, 6.2, 0.7, 4.6)
		g.B(c[1], 0, 2.2, 0, 4.6, 0.7, 6.2)
		g.B(c[3], 0, 2.9, 0, 4.6, 0.35, 4.6)
		g.A(c[2], 1.6, 0, 1.2, 0.8, 3.8, 0.8)
		g.B(c[1], 1.8, 3.7, 1.4, 3.4, 0.6, 3.4)
		g.A(c[3], 1.8, 4.3, 1.4, 2.4, 0.3, 2.4)
	end
	--- Grosser Korallenbaum (statt Laubbaum), 16 hoch, 13 breit.
	M["M_Korallenbaum_" .. name] = function(g)
		g.B("rock", 0, 0, 0, 4.6, 1.4, 4.4)
		g.A("rockD", 1.6, 0, -1, 3, 0.9, 3, 30)
		g.B(c[2], 0, 1.2, 0, 2.2, 6, 2.2)
		g.B(c[2], 0.3, 7, 0, 1.8, 3.6, 1.8)
		local arms = { { 1, 0, 5.4, 4 }, { -1, 0, 6.8, 4.4 }, { 0, 1, 7.4, 3.6 }, { 0, -1, 5.8, 3.8 } }
		for i, a in arms do
			local sx, sz = if a[1] ~= 0 then a[4] else 1.3, if a[1] ~= 0 then 1.3 else a[4]
			g.B(c[1], a[1] * a[4] / 2, a[3], a[2] * a[4] / 2, sx, 1.3, sz)
			g.B(c[1], a[1] * a[4], a[3] + 0.4, a[2] * a[4], 1.3, 4 + i % 2, 1.3)
			g.V(1.05, { a[1] * a[4], a[3] + 5.2 + i % 2, a[2] * a[4] }, { 2.9, 2.1, 2.9 }, function(x, y, z, n)
				if (x * x + z * z) / 7.4 + y * y / 3.4 > 1 + n * 0.7 then
					return nil
				end
				return if y > 0.6 then c[3] else c[1]
			end)
		end
		g.V(1.05, { 0.3, 12.6, 0 }, { 4.2, 2.9, 4.2 }, function(x, y, z, n)
			if (x * x + z * z) / 15 + y * y / 6.4 > 1 + n * 0.7 then
				return nil
			end
			return if y > 0.9 then c[3] elseif y < -1 then c[2] else c[1]
		end)
	end
end

--- Seetang-Gruppe (statt Nadelbaum), 18 hoch.
function M.M_Seetang(g)
	g.B("rockD", 0, 0, 0, 4, 0.8, 3.6)
	for i, q in { { 0, 0, 18 }, { 1.7, 0.7, 14 }, { -1.5, 1, 15.5 }, { 0.5, -1.7, 11.5 } } do
		if g.lite and i > 2 then
			break
		end
		local n = math.floor(q[3] / 2.6)
		for k = 0, n - 1 do
			local off = math.sin(k * 0.8 + i * 1.7) * 0.7
			g.B(if k % 2 == 0 then "kelp" else "kelpD", q[1] + off, k * 2.6, q[2], 1, 2.7, 0.7)
			if k > 0 then
				local sd = if k % 2 == 0 then 1 else -1
				g.A("kelpL", q[1] + off + sd * 1.1, k * 2.6 + 0.8, q[2], 1.5, 0.5, 0.9, 0, 0, sd * 24)
			end
		end
		g.B("kelpL", q[1] + math.sin(n * 0.8 + i * 1.7) * 0.7, n * 2.6, q[2], 0.7, 1.4, 0.6)
	end
end

local function gras(n, h, seed, cs)
	return function(g)
		local rng = Random.new(seed)
		for i = 1, n do
			local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(0, 1.2)
			local hh = h * rng:NextNumber(0.6, 1)
			local c = cs[i % #cs + 1]
			if not (g.lite and i % 2 == 0) then
				local x, z = math.cos(a) * r, math.sin(a) * r
				g.B(c, x, 0, z, 0.36, hh * 0.6, 0.36)
				g.B(cs[(i + 1) % #cs + 1], x + math.cos(a) * 0.25, hh * 0.6, z + math.sin(a) * 0.25, 0.3, hh * 0.4, 0.3)
			end
		end
	end
end
M.M_Seegras_1 = gras(9, 3, 3, { "kelp", "kelpL", "kelpD" })
M.M_Seegras_2 = gras(13, 4.2, 9, { "kelpD", "kelp", "kelpL" })
M.M_Seegras_3 = gras(9, 2.8, 14, { "teal", "kelp", "tealL" })
M.M_Seegras_Leucht = gras(9, 3.2, 21, { "deepL", "n_glow", "teal" })

local function anemone(c, cL)
	return function(g)
		g.B("rockD", 0, 0, 0, 2.6, 0.5, 2.6)
		g.B(c, 0, 0.5, 0, 1.9, 1, 1.9)
		g.R(8, function(a, b, i)
			if not (g.lite and i % 2 == 1) then
				g.B(c, a * 1, 1.2, b * 1, 0.42, 1.4 + (i % 3) * 0.3, 0.42)
				g.B(cL, a * 1.2, 2.5 + (i % 3) * 0.3, b * 1.2, 0.55, 0.45, 0.55)
			end
		end)
		g.A(cL, 0, 1.5, 0, 0.9, 0.4, 0.9)
	end
end
M.M_Anemone_Pink = anemone("pinkD", "pinkL")
M.M_Anemone_Orange = anemone("orange", "goldL")
M.M_Anemone_Violett = anemone("violet", "n_pink")

local function fels(c, cD, cL, top)
	return function(g)
		local r, h = 3.4, 4.6
		g.V(1.1, { 0, h * 0.42, 0 }, { r, h * 0.55, r * 0.85 }, function(x, y, z, n)
			if (x / r) ^ 2 + (y / (h * 0.55)) ^ 2 * 0.8 + (z / (r * 0.85)) ^ 2 > 0.9 + n * 0.5 then
				return nil
			end
			if top and y > h * (0.26 - n * 0.2) then
				return top
			end
			return if y > h * 0.12 then cL elseif y < -h * 0.18 then cD else c
		end)
	end
end
M.M_Fels = fels("rock", "rockD", "rockL", nil)
M.M_Fels_Algen = fels("rock", "rockD", "rockL", "moss")
M.M_Fels_Leucht = fels("deepL", "deepX", "deep", "n_glow")

function M.M_Muschel(g)
	clam(g, 0, 0, 0.6, 1.2, "pink", "pinkD", "pinkL", "n_pearl")
end

function M.M_Truhe(g)
	g.B("wood", 0, 0, 0, 5, 2.4, 3.2)
	g.B("woodL", 0, 2.4, -1.3, 5, 2.6, 1, 0, -14, 0)
	g.B("goldL", 0, 2.1, 0.2, 4.2, 0.7, 2.2)
	g.S(function(s)
		g.B("goldD", s * 1.9, 0, 0, 0.6, 2.5, 3.4)
		g.A("goldL", s * 1.2, 2.8, 0.4, 0.8, 0.5, 0.8, 20)
	end)
	g.A("goldD", 0, 1.3, 1.65, 0.9, 1.1, 0.2)
	g.A("pearl", 0.2, 2.8, 0, 0.7, 0.7, 0.7)
	g.A("goldL", 3.2, 0, 1.6, 0.8, 0.3, 0.8)
	g.A("goldL", 2.8, 0, 2.6, 0.7, 0.3, 0.7, 30)
end

function M.M_Laterne(g)
	g.B("rockD", 0, 0, 0, 2.8, 0.9, 2.8)
	g.B("coral", 0, 0.9, 0, 1, 5, 1)
	g.B("coral", 0.9, 5.1, 0, 2.4, 0.8, 0.8)
	g.A("coralL", -0.8, 3, 0, 1, 0.6, 0.6)
	g.A("coralL", -1.2, 3.4, 0, 0.6, 1.4, 0.6)
	g.B("goldD", 1.7, 4.6, 0, 1.6, 0.4, 1.6)
	g.B("n_lamp", 1.7, 3, 0, 1.4, 1.6, 1.4)
	g.B("goldD", 1.7, 2.6, 0, 1.6, 0.4, 1.6)
end

-- Vulkan, Leuchtwelt ----------------------------------------------------------------------

function M.M_Schlot(g)
	g.B("basD", 0, 0, 0, 5, 1.6, 5)
	g.B("bas", 0, 1.6, 0, 3.6, 3, 3.6)
	g.B("basL", 0.2, 4.6, 0, 2.6, 2.6, 2.6)
	g.B("n_lava", 0.2, 7, 0, 1.6, 0.4, 1.6)
	g.A("n_lava", 0.6, 1.8, 1.85, 0.5, 2.4, 0.2)
	g.A("n_lavaL", 0.2, 4.2, 1.6, 0.5, 1.6, 0.4)
	g.B("bas", 2.4, 0, 1.4, 2, 2.6, 2)
	g.A("n_lava", 2.4, 2.5, 1.4, 1, 0.3, 1)
end

--- Vulkan der Stufe 4 (26 hoch): Lava fliesst vorn (+Z) herunter.
function M.M_Vulkan(g)
	g.V(2.6, { 0, 12, -2 }, { 17, 13.5, 14 }, function(x, y, z, n)
		local t = (y + 13.5) / 27
		local r = 16 - t * 9.5 + n * 4
		local d = math.sqrt(x * x + z * z * 1.25)
		if d > r or (y > 8 and d < 3.6) then
			return nil
		end
		return if n > 0.2 then "basL" elseif n < -0.16 then "basD" else "bas"
	end)
	g.B("n_lava", 0, 20.6, -2, 7, 1, 7)
	g.B("n_lavaL", 0, 21.4, -2, 3.6, 0.5, 3.6)
	-- Lavastrom vorn in Stufen
	for i = 0, 4 do
		local y = 0.4 + i * 4.4
		local z = (16 - (y + 2) / 27 * 9.5) / 1.118 - 0.6
		local x = ({ 1.6, 0.4, 1.2, -0.4, 0.4 })[i + 1]
		g.B("n_lava", x, y, z - 1, 4.4 - i * 0.4, 4.8, 3)
		g.B("n_lavaL", x + 0.3, y + 0.6, z + 0.55, 1.3, 3.2, 0.3)
	end
	g.S(function(s)
		g.B("coral", s * 13, 0.6, 6, 1.4, 4, 1.4)
		g.A("coralL", s * 13, 4.6, 6, 1.7, 0.6, 1.7)
		g.A("n_lava", s * 7.6, 6, 6.6, 0.8, 5, 0.6)
		g.A("n_lavaL", s * 6.8, 10.4, 5.8, 2, 0.8, 0.6)
	end)
end

local function leucht(c, tip, h)
	return function(g)
		g.B("deepX", 0, 0, 0, 2.6, 0.6, 2.6)
		for i, q in { { 0, 0, 1 }, { 1.1, 0.5, 0.72 }, { -1, 0.7, 0.82 }, { 0.2, -1.1, 0.6 } } do
			if not (g.lite and i > 2) then
				local hh = h * q[3]
				g.B(c, q[1], 0.4, q[2], 0.55, hh, 0.55)
				g.B(tip, q[1], hh + 0.4, q[2], 1.3, 1.1, 1.3)
				g.A(c, q[1], hh + 1.5, q[2], 0.8, 0.35, 0.8)
			end
		end
	end
end
M.M_Leuchtpflanze_Blau = leucht("deepL", "n_glow", 6)
M.M_Leuchtpflanze_Pink = leucht("violetD", "n_pink", 5)
M.M_Leuchtpflanze_Gruen = leucht("tealD", "n_green", 4.4)

--- Leuchtender Tiefseebaum (Stufe 4), 14 hoch: Stamm mit hängenden Lichtern.
function M.M_Leuchtbaum(g)
	g.B("deepX", 0, 0, 0, 4, 1.2, 4)
	g.B("deepL", 0, 1.2, 0, 1.8, 7.4, 1.8)
	g.B("deep", 0, 8.6, 0, 8.4, 1.4, 5.4)
	g.B("deep", 0, 8.6, 0, 5.4, 1.4, 8.4)
	g.B("deepL", 0, 10, 0, 6, 1.4, 6)
	g.B("n_glow", 0, 11.4, 0, 3, 0.9, 3)
	g.R(8, function(a, b, i)
		local l = 1.6 + (i % 3) * 0.9
		g.B(if i % 2 == 0 then "n_glow" else "n_pink", a * 3.2, 8.6 - l, b * 3.2, 0.5, l, 0.5)
	end)
	g.A("n_glow", 0.95, 3.4, 0, 0.2, 0.9, 0.9)
	g.A("n_glow", 0, 5.6, 0.95, 0.9, 0.9, 0.2)
end

local function kristalle(c, cL)
	return function(g)
		shard(g, c, cL, 0, 0, 0, 1.6, 7.5, 0, 0)
		shard(g, c, cL, 1.4, 0, 0.6, 1.2, 5, 70, 18)
		shard(g, c, cL, -1.3, 0, 0.7, 1.1, 4.4, -60, 20)
		if not g.lite then
			shard(g, c, cL, 0.2, 0, -1.4, 1, 3.8, 180, 24)
		end
	end
end
M.M_Kristalle_Blau = kristalle("blue", "blueL")
M.M_Kristalle_Leuchtend = kristalle("n_glow", "white")

--- Tiefsee-Höhle (Stufe 3), Öffnung nach +Z.
function M.M_Tiefseehoehle(g)
	g.V(2.2, { 0, 7, 0 }, { 14, 11, 13 }, function(x, y, z, n)
		if (x / 13) ^ 2 + ((y + 6) / 15) ^ 2 + (z / 12) ^ 2 > 1 + n * 0.35 or y < -7.5 then
			return nil
		end
		if (x / 7) ^ 2 + ((y + 7) / 9) ^ 2 < 1 and z > -5 then
			return nil
		end
		return if n > 0.3 then "n_glow" elseif n > 0.08 then "deepL" elseif n < -0.16 then "deepX" else "deep"
	end)
	g.B("deepX", 0, -0.4, 0, 14, 0.7, 14)
	shard(g, "n_glow", "white", -3, 0, -3, 1.4, 5.4, -40, 12)
	shard(g, "n_pink", "white", 3, 0, -4, 1.2, 4, 40, 16)
end

--- Anglerfisch-Höhle (Stufe 5): Riesenkopf, das offene Maul ist der Eingang. Front +Z, 34 breit, Durchgang 14.
function M.M_Anglerhoehle(g)
	g.V(3.2, { 0, 16, -6 }, { 19, 17, 17 }, function(x, y, z, n)
		if (x / 17) ^ 2 + (y / 16.5) ^ 2 + (z / 15) ^ 2 > 1 + n * 0.25 or y < -15.5 then
			return nil
		end
		if math.abs(x) < 8.4 and y < -4 and z > -8 then
			return nil
		end
		return if y > 9 + n * 6 then "deepL" elseif n < -0.2 then "deepX" else "deep"
	end)
	g.B("deepL", 0, 13, 8, 24, 3.4, 5)
	g.B("gum", 0, 11.8, 6.4, 18, 1.4, 6)
	g.S(function(s)
		g.B("n_eye", s * 8.4, 20, 7.4, 4, 4, 1.6)
		g.B("ink", s * 8.2, 20.8, 8.3, 1.8, 2.2, 0.4)
		g.B("deepL", s * 8.4, 24, 7, 6, 1.4, 3.4, 0, 0, s * 10)
		g.B("deepL", s * 11.4, 0, 8.4, 5, 4.4, 6)
		for i = 0, 3 do
			g.B("white", s * (1.4 + i * 2.6), 8.4 + (i % 2) * 1.2, 9.6, 1.2, 4.6 - (i % 2) * 1.2, 1)
		end
		g.B("white", s * 9.6, 4.4, 10.4, 1.1, 4.2, 1)
		g.B("white", s * 11.8, 4.4, 10.6, 1.1, 3, 1)
		-- Seitenflossen mit Leuchtrand
		g.B("deepL", s * 18.6, 11, -4, 5, 7, 1.4, s * 20)
		g.A("n_glow", s * 21, 10, -4.9, 0.9, 9, 1.6, s * 20)
		g.A("n_glow", s * 13.4, 9, 6.6, 1, 1, 0.8)
		g.A("n_glow", s * 14.6, 13, 4.6, 1, 1, 0.8)
	end)
	-- Angel mit Licht
	g.B("deepL", 0, 30.6, -2, 1.6, 6, 1.6)
	g.B("deepL", 0, 36, 1, 1.4, 1.4, 7)
	g.B("deepL", 0, 35, 6, 1.2, 1.4, 5)
	g.B("n_glow", 0, 30.6, 9.4, 3.6, 3.6, 3.6)
	g.B("deepL", 0, 34.2, 9, 1, 1.6, 1)
end

-- Bauten ---------------------------------------------------------------------------------

--- Steinbogen der versunkenen Stadt: 14 Studs zwischen den Füssen.
function M.M_Bogen(g)
	g.S(function(s)
		g.B("ruinX", s * 7, 0, 0, 5, 1.6, 5)
		g.B("ruin", s * 7, 1.6, 0, 3.4, 8, 3.4)
		g.B("gold", s * 7, 8.6, 0, 3.8, 0.6, 3.8)
		g.B("ruinD", s * 7, 9.6, 0, 4.4, 1, 4.4)
		g.B("ruin", s * 5.4, 10.6, 0, 4, 1.8, 3.4)
		g.A("moss", s * 7.4, 1.6, 1.6, 2.4, 1.2, 0.8)
		g.A("kelp", s * 8.6, 9, 1.4, 0.5, 4, 0.5)
	end)
	g.B("ruin", 0, 11.6, 0, 9, 2, 3.4)
	g.B("ruinD", 0, 13.6, 0, 12, 0.9, 4.2)
	g.B("tealD", 0, 11.2, 0, 2.2, 2.6, 3.8)
	g.B("goldL", 0, 11.8, 0, 1.2, 1.4, 4)
	ast(g, 3.6, 14.4, 0, 0.7, "coral", "coralL")
	g.A("moss", -2.6, 14.4, 0.4, 3.4, 0.5, 2.4)
end

--- Kleiner Tempel, 20 breit.
function M.M_Tempel(g)
	g.B("ruinX", 0, 0, 0, 22, 1, 18)
	g.B("ruinD", 0, 1, 0, 20, 1, 16)
	for ix = 0, 3 do
		g.S(function(b)
			local x = -7.5 + ix * 5
			g.B("ruin", x, 2, b * 6, 2, 9, 2)
			g.A("ruinD", x, 2, b * 6, 2.6, 0.7, 2.6)
			g.A("gold", x, 10.4, b * 6, 2.4, 0.6, 2.4)
		end)
	end
	g.B("ruinD", 0, 11, 0, 20, 1.2, 15.6)
	g.B("tealD", 0, 12.2, 0, 21, 1.2, 14)
	g.B("teal", 0, 13.4, 0, 21, 1.2, 10)
	g.B("tealD", 0, 14.6, 0, 21, 1.2, 6)
	g.B("teal", 0, 15.8, 0, 21, 1, 2.4)
	g.B("ruin", 0, 2, 0, 5, 2.4, 5)
	clam(g, 0, 4.4, 0.4, 1, "pink", "pinkD", "pinkL", "n_pearl")
	g.A("moss", -6, 12.2, 7.1, 5, 0.6, 0.6)
	g.A("kelp", 9.4, 8, 7.4, 0.6, 5, 0.6)
end

--- Gelbes Tauchboot (14 lang entlang Z, Bug bei +Z). y = 0 ist die Kiel-Unterkante.
function M.M_UBoot(g)
	g.B("yellow", 0, 1, 0, 5.4, 4.6, 10)
	g.B("yellow", 0, 1.8, 0, 6.4, 3, 9)
	g.B("yellowD", 0, 0.4, 0, 4, 0.8, 8)
	g.B("yellow", 0, 1.6, 5.6, 4, 3.4, 1.8)
	g.B("yellow", 0, 1.8, -5.8, 3.6, 3, 2)
	g.B("glass", 0, 2.1, 6.5, 2.8, 2.4, 0.6)
	g.B("steel", 0, 1.8, 6.3, 3.4, 3, 0.5)
	g.B("yellowD", 0, 5.6, 0.6, 3, 1.8, 3.8)
	g.B("yellow", 0, 7.4, 0.6, 2.4, 0.6, 3.2)
	g.B("steel", 0.6, 8, 0.8, 0.5, 2.4, 0.5)
	g.B("steel", 0.6, 10, 1.3, 0.6, 0.6, 1.4)
	g.B("steelD", 0, 2.6, -7.2, 0.8, 0.8, 1.4)
	g.B("steel", 0, 1, -7.8, 0.7, 4, 0.4)
	g.B("steel", 0, 2.65, -7.8, 4, 0.7, 0.4)
	g.S(function(s)
		g.B("steel", s * 3.2, 2.4, 1.8, 0.3, 2, 2)
		g.B("glass", s * 3.3, 2.75, 1.8, 0.3, 1.3, 1.3)
		g.B("steel", s * 3.2, 2.4, -1.6, 0.3, 2, 2)
		g.B("glass", s * 3.3, 2.75, -1.6, 0.3, 1.3, 1.3)
		g.A("orange", s * 3.6, 2.6, -4.6, 2.4, 0.5, 1.8)
		g.A("n_lamp", s * 1.7, 5.4, 4.4, 0.9, 0.9, 0.5)
		g.A("steelD", s * 2.2, 0, 0, 0.6, 0.6, 7)
	end)
	g.A("orange", 0, 4.8, -5.4, 0.6, 2.4, 2.2)
end

--- Schiffswrack, 34 lang entlang Z, liegt schief (Bug bei +Z).
function M.M_Wrack(g)
	for i = 0, 7 do
		local z = -14 + i * 4
		local w = if i < 6 then 10 else 10 - (i - 5) * 3.2
		g.B(if i % 2 == 0 then "wood" else "woodD", 0, 0, z, w * 0.7, 2, 4)
		g.S(function(s)
			if not (i == 3 and s == 1) then
				g.B(if i % 2 == 0 then "woodL" else "wood", s * w * 0.42, 1.6, z, 1, 3.4, 4, 0, 0, -s * 12)
				if i ~= 4 then
					g.B("wood", s * w * 0.52, 4.8, z, 1, 2.8 - (i % 3) * 0.6, 4, 0, 0, -s * 4)
				end
			end
			g.A("woodD", s * w * 0.56, 0.4, z + 1.9, 0.7, 7, 0.5, 0, 0, -s * 8)
		end)
	end
	g.B("woodL", 0, 4, -12, 9, 0.7, 7)
	g.B("wood", 0, 4.6, -14, 8, 4, 3)
	g.B("woodD", 0, 8.6, -13.6, 9, 0.8, 4.6)
	g.B("n_lamp", 0, 5.8, -12.4, 1.6, 1.6, 0.4)
	g.B("woodD", 0, 2, 0, 1.3, 15, 1.3, 0, 8, 10)
	g.B("woodD", -1.8, 12, 1, 9, 0.8, 0.8, 0, 0, 10)
	g.A("sand", -1.8, 7.6, 1.2, 6.4, 4.6, 0.3, 0, 0, 10)
	g.B("woodD", 0, 5, 17, 0.9, 0.9, 6, 0, -20, 0)
	g.A("moss", -2, 4.7, -10, 4, 0.5, 3)
	g.A("moss", 4.6, 6.6, 3, 1.2, 0.6, 4)
	ast(g, 5.6, 0, 6, 1.2, "coral", "coralL")
	rohr(g, -6, 0, -4, 0.9, "violet", "violetD", "violetL")
	g.A("kelp", 6, 0, -9, 0.7, 6, 0.7)
end

--- Steg-Stütze mit Lampe und Rettungsring gibt es am Blauen Loch.
function M.M_Taucherglocke(g)
	g.B("steelD", 0, 0, 0, 7, 0.8, 7)
	g.B("goldD", 0, 0.8, 0, 6, 5, 6)
	g.B("gold", 0, 5.8, 0, 5, 1.2, 5)
	g.B("goldD", 0, 7, 0, 3, 1, 3)
	g.B("steel", 0, 8, 0, 0.6, 1.6, 0.6)
	g.S(function(s)
		g.B("steel", 0, 2.4, s * 3.05, 2.8, 2.6, 0.3)
		g.B("n_lamp", 0, 2.8, s * 3.15, 1.8, 1.8, 0.3)
		g.B("steel", s * 3.05, 2.4, 0, 0.3, 2.6, 2.8)
		g.B("glass", s * 3.15, 2.8, 0, 0.3, 1.8, 1.8)
	end)
end

-- Tiere der Deko ------------------------------------------------------------------------------

local function qualle(c, cL, glow)
	return function(g)
		g.B(c, 0, 0, 0, 5, 1.4, 5)
		g.B(c, 0, 1.4, 0, 4, 1.2, 4)
		g.B(cL, 0, 2.6, 0, 2.4, 0.7, 2.4)
		g.B(glow, 0, -0.4, 0, 2.6, 0.8, 2.6)
		g.S(function(a)
			g.B(cL, a * 1.6, -3.4 - (a + 1) * 0.6, 1.3, 0.45, 3.4 + (a + 1) * 0.6, 0.45)
			g.B(cL, a * 1.4, -3 + (a + 1) * 0.5, -1.4, 0.45, 3 - (a + 1) * 0.5, 0.45)
		end)
		g.A(glow, 0, -4.8, 0, 0.6, 4.6, 0.6)
	end
end
M.M_Qualle_Pink = qualle("pink", "pinkL", "n_pink")
M.M_Qualle_Blau = qualle("tealL", "glass", "n_glow")
M.M_Qualle_Violett = qualle("violet", "violetL", "n_pink")

--- Fisch, schaut nach -Z (LookVector), 3 lang.
local function fisch(c, cL, stripe)
	return function(g)
		g.B(c, 0, 0, 0, 0.8, 1.4, 2)
		g.B(cL, 0, 0.25, -1.2, 0.7, 0.9, 0.5)
		g.B(stripe, 0, -0.03, -0.2, 0.86, 1.46, 0.4)
		g.B(c, 0, 0.1, 1.4, 0.4, 1.3, 0.7)
		g.B(stripe, 0, 1.4, 0.2, 0.3, 0.5, 1)
	end
end
M.M_Fisch_1 = fisch("orange", "goldL", "white")
M.M_Fisch_2 = fisch("blue", "blueL", "yellow")
M.M_Fisch_3 = fisch("yellow", "goldL", "ink")

--- Riffwand der Kulisse: Felsblock 60 breit, 46 hoch mit Korallen auf den Stufen.
local function riffwand(w, h, seed)
	return function(g)
		g.V(6, { 0, h / 2, 0 }, { w / 2, h / 2, 16 }, function(x, y, z, n)
			local t = (y + h / 2) / h
			local m = math.noise(x / 19 + seed, z / 19, seed * 2.3)
			if t > 0.72 + m * 0.75 or math.abs(z) > 15 * (1.05 - t * 0.55) + n * 7 or math.abs(x) > w / 2 * (1 - t * 0.2) + n * 8 then
				return nil
			end
			return if t > 0.55 + m * 0.6 then "rockL" elseif n < -0.15 or t < 0.14 then "rockD" else "rock"
		end)
		local rng = Random.new(math.floor(seed * 10))
		local names = { "Rot", "Gelb", "Violett", "Pink", "Orange" }
		for i = 1, 5 do
			local c = PAIRS[names[i]]
			local x = -w / 2 + (i - 0.5) * w / 5
			ast(g, x, rng:NextNumber(0, 3), 15 + rng:NextNumber(0, 4), 2.4, c[1], c[3])
		end
	end
end
M.M_Riffwand_1 = riffwand(62, 48, 1.7)
M.M_Riffwand_2 = riffwand(70, 62, 4.1)

--- Portal zurück: Ring aus Perlen und Korallen, Öffnung 9 breit, Front +Z.
function M.M_Portal(g)
	g.B("rockD", 0, 0, 0, 18, 1.2, 8)
	g.B("rock", 0, 1.2, 0, 15, 0.8, 6)
	g.R(16, function(c, s, i)
		local y = 9.6 + s * 6.6
		if y > 2.6 then
			g.B(if i % 2 == 0 then "pearl" else "coral", c * 6.6, y - 1.3, 0, 2.7, 2.6, 2.4, 0, 0, i * 22.5)
			if i % 4 == 0 then
				g.A("gold", c * 8.2, 9.6 + s * 8.2 - 0.7, 0, 1.4, 1.4, 1.4, 0, 0, i * 22.5 + 45)
			end
		end
	end)
	g.S(function(s)
		ast(g, s * 8, 1.6, 1.4, 1.2, if s > 0 then "yellow" else "violet", if s > 0 then "goldL" else "violetL")
		g.B("n_glow", s * 6.4, 1.2, 3.2, 1.1, 1.3, 1.1)
	end)
	clam(g, 0, 16.6, 0.4, 1, "teal", "tealD", "tealL", "n_pearl")
end

return { colors = colors, models = M }
