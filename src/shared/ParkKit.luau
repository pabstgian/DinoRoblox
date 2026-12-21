--!strict
--[[
	ParkKit – Bausätze für den Park im Stil von Zeitportal und Lobby (20.12.2026, Wunsch des Nutzers: Mauern, Tore,
	Schilder, Terminal und Kauf-Knöpfe als schöne Modelle). Entworfen und geprüft in Blender (Vorschau-Renders), hier
	als Teile-Liste (kein Asset-Upload). Quelle der Masse: scratchpad kits.py (gleiche Rechnung).

	Koordinaten je Bausatz: Boden y = 0, Mitte im Ursprung, Vorderseite (Tafel, Bildschirm, aussen) = +Z.
	Drehungen wie CFrame.fromOrientation (Y, dann X, dann Z), in Grad.
	Farben: Hex oder "LINE" / "LINE_DARK" (Farbe des Kauf-Strangs, opts.line / opts.dark).

	    local model, count = ParkKit.build("Wall", cframe, parent, { light = isMobile, line = c, dark = c2 })
	    ParkKit.names()  -- alle Bausätze

	Bausätze: Wall, Pillar (Stufe 3), WallHigh, PillarHigh (Stufe 4), Fence, FencePost (Stufe 2), Stakes, Stake (Stufe 1),
	GateStone, GateWood, Terminal, PadSign, Pad. Mauer-Stücke sind 24 Studs lang (entlang X).
	light = true lässt kleine Zierteile weg (Nieten, Runen-Zeichen, Neben-Kristalle, Hörner) für schwache Geräte.
]]

local ParkKit = {}

type Entry = { any }

local STONE, STONE2, STONE3 = "C9B99A", "A8977A", "8A7D68"
local DARK = "3B312D"
local GOLD, BRONZE = "E8A936", "A66A1C"
local IVORY = "F0E3C2"
local CYAN, CYAN2 = "3FC9FF", "C9F3FF"
local WOOD, WOODD, WOODH = "C48A54", "7A4A2C", "A0683A"
local SCREEN = "10204F"
local CREAM = "FBF0D6"
local rad, cos, sin, atan2 = math.rad, math.cos, math.sin, math.atan2

local function P(name: string, shape: string, color: string, pos: { number }, size: { number }, rot: { number }?, mat: string?, alpha: number?): Entry
	return { name, shape, color, pos, size, rot or { 0, 0, 0 }, mat or "S", alpha or 0 }
end

local function push(list: { Entry }, more: { Entry })
	for _, e in more do
		table.insert(list, e)
	end
end

local function octagon(name: string, color: string, y: number, h: number, w: number, cx: number?, cz: number?): { Entry }
	local x0, z0 = cx or 0, cz or 0
	local a = w * 0.41421
	local L = (w - a) / 2
	local out = { P(name, "Block", color, { x0, y, z0 }, { w, h, a }), P(name, "Block", color, { x0, y, z0 }, { a, h, w }) }
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local yaw = 0
			for _, cand in { 0, 90, 180, 270 } do
				local t = rad(cand)
				local x, z = cos(t) + sin(t), -sin(t) + cos(t)
				if math.round(x) == -sx and math.round(z) == -sz then
					yaw = cand
					break
				end
			end
			local off = a / 2 + L / 2
			table.insert(out, P(name, "Wedge", color, { x0 + sx * off, y, z0 + sz * off }, { h, L, L }, { 0, yaw, 90 }))
		end
	end
	return out
end

local function horn(x: number, y: number, z: number, dirx: number, dirz: number, s: number?): { Entry }
	local k = s or 1
	local out = {}
	local yaw = math.deg(atan2(-dirx, -dirz))
	local px, py, pz = x, y, z
	for i, seg in { { 1.4, 0.75, 20 }, { 1.2, 0.55, 45 }, { 1.0, 0.35, 75 } } do
		local ln, th, up = seg[1] * k, seg[2] * k, seg[3]
		local r = rad(up)
		local c = cos(r)
		table.insert(out, P("Horn", "Block", if i < 3 then IVORY else CREAM,
			{ px + dirx * c * ln / 2, py + sin(r) * ln / 2, pz + dirz * c * ln / 2 }, { th, th, ln }, { up, yaw, 0 }))
		px, py, pz = px + dirx * c * ln, py + sin(r) * ln, pz + dirz * c * ln
	end
	return out
end

local function crystals(x: number, y: number, z: number, s: number?, c1: string?, c2: string?): { Entry }
	local k = s or 1
	local a, b = c1 or CYAN2, c2 or CYAN
	return {
		P("Kristall", "Block", a, { x, y + 1.2 * k, z }, { 0.9 * k, 2.6 * k, 0.9 * k }, { 0, 45, 0 }, "N"),
		P("Kristall2", "Block", b, { x + 0.6 * k, y + 0.8 * k, z + 0.2 * k }, { 0.6 * k, 1.7 * k, 0.6 * k }, { 12, 30, -28 }, "N"),
		P("Kristall2", "Block", b, { x - 0.55 * k, y + 0.7 * k, z - 0.3 * k }, { 0.6 * k, 1.5 * k, 0.6 * k }, { -10, 60, 30 }, "N"),
		P("Kristall2", "Block", a, { x + 0.1 * k, y + 0.55 * k, z - 0.65 * k }, { 0.5 * k, 1.1 * k, 0.5 * k }, { -30, 10, 8 }, "N"),
	}
end

local function rune(x: number, y: number, z: number, ry: number, s: number?): { Entry }
	local k = s or 1
	local t = rad(ry)
	local nx, nz = sin(t), cos(t)
	return {
		P("RunenRahmen", "Block", GOLD, { x, y, z }, { 1.9 * k, 1.9 * k, 0.16 }, { 0, ry, 0 }),
		P("RunenPlatte", "Block", DARK, { x + nx * 0.06, y, z + nz * 0.06 }, { 1.5 * k, 1.5 * k, 0.16 }, { 0, ry, 0 }),
		P("Rune", "Block", CYAN, { x + nx * 0.12, y, z + nz * 0.12 }, { 0.75 * k, 0.75 * k, 0.12 }, { 0, ry, 45 }, "N"),
		P("Rune", "Block", CYAN2, { x + nx * 0.15, y, z + nz * 0.15 }, { 0.25 * k, 0.25 * k, 0.12 }, { 0, ry, 45 }, "N"),
	}
end

local function niete(x: number, y: number, z: number, s: number?, color: string?): Entry
	local k = s or 0.6
	return P("Niete", "Block", color or GOLD, { x, y, z }, { k, k, 0.15 }, { 0, 0, 45 })
end

local KITS: { [string]: { Entry } } = {}
local L = 24
local XS = { -9, -3, 3, 9 }

do -- Mauer (Stufe 3)
	local t = { P("Sockel", "Block", STONE3, { 0, 0.7, 0 }, { L, 1.4, 3.8 }), P("SockelKante", "Block", BRONZE, { 0, 1.45, 0 }, { L, 0.2, 3.9 }) }
	for i, x in XS do
		local h = if i % 2 == 1 then 5.6 else 6.2
		table.insert(t, P("Stein", "Block", if i % 2 == 1 then STONE else STONE2, { x, 1.5 + h / 2, 0 }, { 5.6, h, 2.8 }))
		table.insert(t, P("SteinKappe", "Block", STONE, { x, 1.5 + h + 0.3, 0 }, { 5.2, 0.6, 3.1 }))
	end
	for _, x in { -6, 0, 6 } do
		table.insert(t, P("Fuge", "Block", DARK, { x, 4.6, 0 }, { 0.5, 6.0, 2.9 }))
		for _, y in { 6.4, 2.8 } do
			table.insert(t, niete(x, y, 1.47))
			table.insert(t, niete(x, y, -1.47))
		end
	end
	push(t, rune(-3, 4.6, 1.46, 0)); push(t, rune(9, 4.4, 1.46, 0)); push(t, rune(3, 4.6, -1.46, 180)); push(t, rune(-9, 4.4, -1.46, 180))
	table.insert(t, P("Band", "Block", BRONZE, { 0, 7.75, 0 }, { L, 0.3, 3.2 }))
	KITS.Wall = t
end

do -- Pfeiler (Stufe 3)
	local t = {}
	push(t, octagon("Fuss", STONE3, 0.6, 1.2, 5.6)); push(t, octagon("FussRand", GOLD, 1.3, 0.25, 5.0))
	push(t, {
		P("Schaft", "Block", STONE, { 0, 5.4, 0 }, { 3.8, 8.0, 3.8 }),
		P("Band", "Block", GOLD, { 0, 2.0, 0 }, { 4.1, 0.4, 4.1 }),
		P("Band", "Block", BRONZE, { 0, 8.0, 0 }, { 4.1, 0.4, 4.1 }),
	})
	push(t, octagon("Kapitell", STONE2, 9.8, 0.9, 5.0)); push(t, octagon("Krone", GOLD, 10.45, 0.4, 4.0))
	table.insert(t, P("Kronsockel", "Block", DARK, { 0, 10.9, 0 }, { 2.2, 0.5, 2.2 }, { 0, 45, 0 }))
	push(t, rune(0, 5.6, 1.92, 0)); push(t, rune(0, 5.6, -1.92, 180))
	push(t, crystals(0, 11.1, 0, 1.0))
	push(t, horn(1.9, 9.6, 0, 1, 0, 0.9)); push(t, horn(-1.9, 9.6, 0, -1, 0, 0.9))
	KITS.Pillar = t
end

do -- Hohe Runenmauer (Stufe 4)
	local t = { P("Sockel", "Block", STONE3, { 0, 1.0, 0 }, { L, 2.0, 4.6 }), P("SockelKante", "Block", BRONZE, { 0, 2.05, 0 }, { L, 0.25, 4.7 }) }
	for i, x in XS do
		local h = if i % 2 == 1 then 9.0 else 9.8
		table.insert(t, P("Stein", "Block", if i % 2 == 1 then STONE else STONE2, { x, 2.1 + h / 2, 0 }, { 5.6, h, 3.4 }))
	end
	for _, x in { -6, 0, 6 } do
		table.insert(t, P("Fuge", "Block", DARK, { x, 6.6, 0 }, { 0.5, 9.0, 3.5 }))
		for _, y in { 9.6, 3.6 } do
			table.insert(t, niete(x, y, 1.77, 0.7))
			table.insert(t, niete(x, y, -1.77, 0.7))
		end
	end
	table.insert(t, P("Wehrgang", "Block", STONE, { 0, 12.4, 0 }, { L + 0.4, 0.9, 4.4 }))
	table.insert(t, P("Band", "Block", BRONZE, { 0, 11.85, 0 }, { L + 0.3, 0.3, 4.3 }))
	for i = 0, 3 do
		local x = -9 + i * 6
		table.insert(t, P("Zinne", "Block", STONE2, { x, 13.95, 0 }, { 3.2, 2.2, 3.6 }))
		table.insert(t, P("ZinneKappe", "Block", GOLD, { x, 15.15, 0 }, { 3.4, 0.25, 3.8 }))
	end
	push(t, rune(-3, 6.8, 1.76, 0, 1.3)); push(t, rune(9, 6.4, 1.76, 0, 1.3)); push(t, rune(3, 6.8, -1.76, 180, 1.3)); push(t, rune(-9, 6.4, -1.76, 180, 1.3))
	KITS.WallHigh = t
end

do -- Turm-Pfeiler (Stufe 4)
	local t = {}
	push(t, octagon("Fuss", STONE3, 0.8, 1.6, 7.2)); push(t, octagon("FussRand", GOLD, 1.75, 0.3, 6.4))
	push(t, {
		P("Schaft", "Block", STONE, { 0, 8.2, 0 }, { 5.2, 12.6, 5.2 }),
		P("Band", "Block", BRONZE, { 0, 4.6, 0 }, { 5.5, 0.5, 5.5 }),
		P("Band", "Block", GOLD, { 0, 11.6, 0 }, { 5.5, 0.5, 5.5 }),
	})
	push(t, octagon("Kapitell", STONE2, 15.0, 1.1, 6.8)); push(t, octagon("Krone", GOLD, 15.75, 0.4, 5.6))
	for _, d in { { -2.3, -2.3 }, { 2.3, -2.3 }, { -2.3, 2.3 }, { 2.3, 2.3 } } do
		table.insert(t, P("Zinne", "Block", STONE, { d[1], 16.9, d[2] }, { 1.6, 1.9, 1.6 }))
	end
	push(t, rune(0, 8.4, 2.62, 0, 1.4)); push(t, rune(0, 8.4, -2.62, 180, 1.4))
	push(t, crystals(0, 16.0, 0, 1.5))
	push(t, horn(2.7, 14.6, 0, 1, 0, 1.3)); push(t, horn(-2.7, 14.6, 0, -1, 0, 1.3))
	KITS.PillarHigh = t
end

KITS.Fence = {
	P("Latte", "Block", WOOD, { 0, 2.0, 0 }, { L, 0.8, 0.55 }),
	P("Latte", "Block", WOOD, { 0, 4.2, 0 }, { L, 0.8, 0.55 }),
	P("Kante", "Block", WOODH, { 0, 4.65, 0 }, { L, 0.15, 0.6 }),
	P("Strebe", "Block", WOODD, { -6, 3.1, 0.12 }, { 12.6, 0.5, 0.35 }, { 0, 0, 10 }),
	P("Strebe", "Block", WOODD, { 6, 3.1, 0.12 }, { 12.6, 0.5, 0.35 }, { 0, 0, -10 }),
	P("Beschlag", "Block", BRONZE, { 0, 3.1, 0.35 }, { 1.0, 1.0, 0.2 }, { 0, 0, 45 }),
	P("Niete", "Block", GOLD, { 0, 3.1, 0.45 }, { 0.45, 0.45, 0.2 }, { 0, 0, 45 }),
}
do
	local t = octagon("Stein", STONE3, 0.35, 0.7, 2.2)
	push(t, {
		P("Pfosten", "Block", WOODD, { 0, 3.0, 0 }, { 1.2, 5.6, 1.2 }),
		P("Band", "Block", BRONZE, { 0, 2.0, 0 }, { 1.35, 0.3, 1.35 }),
		P("Band", "Block", BRONZE, { 0, 4.2, 0 }, { 1.35, 0.3, 1.35 }),
		P("Kappe", "Block", GOLD, { 0, 5.95, 0 }, { 1.55, 0.35, 1.55 }),
		P("Spitze", "Block", CYAN2, { 0, 6.6, 0 }, { 0.6, 1.0, 0.6 }, { 0, 45, 0 }, "N"),
	})
	KITS.FencePost = t
end
KITS.Stakes = {
	P("Seil", "Block", "E6D3A3", { 0, 2.6, 0 }, { L, 0.24, 0.24 }),
	P("Seil", "Block", "E6D3A3", { 0, 1.4, 0 }, { L, 0.24, 0.24 }),
	P("Wimpel", "Wedge", CYAN, { -6, 2.2, 0 }, { 0.08, 0.7, 0.7 }, { 0, 0, 180 }),
	P("Wimpel", "Wedge", GOLD, { 0, 2.2, 0 }, { 0.08, 0.7, 0.7 }, { 0, 0, 180 }),
	P("Wimpel", "Wedge", CYAN, { 6, 2.2, 0 }, { 0.08, 0.7, 0.7 }, { 0, 0, 180 }),
}
KITS.Stake = {
	P("Pflock", "Block", WOOD, { 0, 1.7, 0 }, { 0.9, 3.4, 0.9 }),
	P("Band", "Block", BRONZE, { 0, 2.6, 0 }, { 1.05, 0.25, 1.05 }),
	P("Spitze", "Block", IVORY, { 0, 3.7, 0 }, { 0.6, 0.9, 0.6 }, { 0, 45, 0 }),
}

do -- Steintor
	local t = {}
	for _, sx in { -1, 1 } do
		local x = sx * 20
		push(t, octagon("TurmFuss", STONE3, 1.2, 2.4, 11, x, 0)); push(t, octagon("TurmRand", GOLD, 2.55, 0.3, 10, x, 0))
		push(t, {
			P("Turm", "Block", STONE, { x, 11.6, 0 }, { 8.4, 18.0, 8.4 }),
			P("Band", "Block", BRONZE, { x, 6.4, 0 }, { 8.8, 0.7, 8.8 }),
			P("Band", "Block", GOLD, { x, 16.8, 0 }, { 8.8, 0.6, 8.8 }),
			P("Fuge", "Block", DARK, { x, 11.6, 0 }, { 8.6, 0.35, 8.6 }),
		})
		push(t, octagon("Kranz", STONE2, 21.2, 1.4, 10.6, x, 0)); push(t, octagon("Krone", GOLD, 22.1, 0.5, 9.0, x, 0))
		for _, d in { { -3.4, -3.4 }, { 3.4, -3.4 }, { -3.4, 3.4 }, { 3.4, 3.4 } } do
			table.insert(t, P("Zinne", "Block", STONE, { x + d[1], 23.5, d[2] }, { 2.4, 2.4, 2.4 }))
		end
		push(t, rune(x, 11.6, 4.22, 0, 1.8)); push(t, rune(x, 11.6, -4.22, 180, 1.8))
		push(t, crystals(x, 22.3, 0, 2.0))
		push(t, horn(x + sx * 4.4, 20.0, 1.5, sx, 0, 2.0)); push(t, horn(x + sx * 4.4, 20.0, -1.5, sx, 0, 1.6))
	end
	local R, cy, n = 16, 11, 7
	for i = 0, n - 1 do
		local a = rad(180 - (i + 0.5) * 180 / n)
		table.insert(t, P("Bogen", "Block", if i % 2 == 0 then STONE else STONE2, { cos(a) * R, cy + sin(a) * R, 0 }, { 7.6, 3.4, 6.0 }, { 0, 0, math.deg(a) - 90 }))
		if i < n - 1 then
			local b = rad(180 - (i + 1) * 180 / n)
			table.insert(t, niete(cos(b) * (R + 0.2), cy + sin(b) * (R + 0.2), 3.05, 0.9))
			table.insert(t, niete(cos(b) * (R + 0.2), cy + sin(b) * (R + 0.2), -3.05, 0.9))
		end
	end
	push(t, {
		P("Schlussstein", "Block", GOLD, { 0, cy + R + 0.6, 0 }, { 3.6, 4.4, 6.6 }),
		P("Juwel", "Block", CYAN, { 0, cy + R + 0.6, 3.35 }, { 2.0, 2.0, 0.3 }, { 0, 0, 45 }, "N"),
		P("Juwel", "Block", CYAN, { 0, cy + R + 0.6, -3.35 }, { 2.0, 2.0, 0.3 }, { 0, 0, 45 }, "N"),
		P("Schildrahmen", "Block", GOLD, { 0, 19.4, 3.2 }, { 17.4, 4.6, 0.4 }),
		P("Schild", "Block", CREAM, { 0, 19.4, 3.45 }, { 16.4, 3.6, 0.3 }),
		P("Schildrahmen", "Block", GOLD, { 0, 19.4, -3.2 }, { 17.4, 4.6, 0.4 }),
		P("SchildInnen", "Block", CREAM, { 0, 19.4, -3.45 }, { 16.4, 3.6, 0.3 }),
		P("Kette", "Block", BRONZE, { -6.5, 22.6, 3.2 }, { 0.3, 2.0, 0.3 }),
		P("Kette", "Block", BRONZE, { 6.5, 22.6, 3.2 }, { 0.3, 2.0, 0.3 }),
	})
	KITS.GateStone = t
end

do -- Holztor
	local t = {}
	for _, sx in { -1, 1 } do
		local x = sx * 16.5
		push(t, octagon("Stein", STONE3, 0.6, 1.2, 4.2, x, 0))
		push(t, {
			P("Pfosten", "Block", WOODD, { x, 7.6, 0 }, { 2.2, 13.6, 2.2 }),
			P("Band", "Block", BRONZE, { x, 3.0, 0 }, { 2.45, 0.4, 2.45 }),
			P("Band", "Block", BRONZE, { x, 10.0, 0 }, { 2.45, 0.4, 2.45 }),
			P("Kappe", "Block", GOLD, { x, 14.6, 0 }, { 2.8, 0.5, 2.8 }),
		})
		push(t, crystals(x, 14.8, 0, 0.9))
		push(t, horn(x + sx * 1.1, 13.0, 0, sx, 0, 1.0))
	end
	push(t, {
		P("Balken", "Block", WOOD, { 0, 12.6, 0 }, { 36, 1.4, 1.6 }),
		P("Balken", "Block", WOODD, { 0, 13.6, 0 }, { 37.4, 0.6, 2.2 }),
		P("Dach", "Wedge", WOODH, { 0, 14.4, 0.7 }, { 22, 1.0, 1.4 }, { 0, 180, 0 }),
		P("Dach", "Wedge", WOODH, { 0, 14.4, -0.7 }, { 22, 1.0, 1.4 }),
		P("Firstband", "Block", GOLD, { 0, 14.95, 0 }, { 22.2, 0.2, 0.4 }),
		P("Schildrahmen", "Block", GOLD, { 0, 10.0, 0.9 }, { 17.2, 3.6, 0.3 }),
		P("Schild", "Block", CREAM, { 0, 10.0, 1.1 }, { 16, 2.8, 0.3 }),
		P("Kette", "Block", BRONZE, { -6, 11.8, 0.9 }, { 0.3, 1.4, 0.3 }),
		P("Kette", "Block", BRONZE, { 6, 11.8, 0.9 }, { 0.3, 1.4, 0.3 }),
	})
	KITS.GateWood = t
end

do -- Terminal (21.12.2026, Wunsch des Nutzers: schöner und detaillierter)
	local t = {}
	push(t, octagon("Stufe", STONE3, 0.4, 0.8, 12.4)); push(t, octagon("StufeRand", GOLD, 0.9, 0.2, 11.8)); push(t, octagon("Stufe2", STONE, 1.25, 0.5, 10.8))
	push(t, {
		P("Trittstein", "Block", STONE2, { 0, 0.25, 6.6 }, { 5.0, 0.5, 1.6 }),
		P("Fussblock", "Block", STONE2, { 0, 2.0, -0.6 }, { 7.2, 1.0, 4.6 }),
		P("Band", "Block", BRONZE, { 0, 2.6, -0.6 }, { 6.9, 0.25, 4.4 }),
		P("Koerper", "Block", STONE, { 0, 4.5, -0.6 }, { 6.0, 3.6, 3.8 }),
		P("Band", "Block", GOLD, { 0, 6.38, -0.6 }, { 6.6, 0.3, 4.2 }),
		-- Tafel vorn: Dino-Fussabdruck
		P("Fussrahmen", "Block", GOLD, { 0, 4.5, 1.32 }, { 3.9, 3.0, 0.2 }),
		P("Fussplatte", "Block", DARK, { 0, 4.5, 1.4 }, { 3.4, 2.5, 0.2 }),
		P("Ferse", "Block", CYAN, { 0, 3.95, 1.52 }, { 0.85, 0.85, 0.12 }, { 0, 0, 45 }, "N"),
		P("Zeh", "Block", CYAN, { -0.62, 4.7, 1.52 }, { 0.42, 1.1, 0.12 }, { 0, 0, 28 }, "N"),
		P("Zeh", "Block", CYAN, { 0, 4.85, 1.52 }, { 0.42, 1.2, 0.12 }, nil, "N"),
		P("Zeh", "Block", CYAN, { 0.62, 4.7, 1.52 }, { 0.42, 1.1, 0.12 }, { 0, 0, -28 }, "N"),
	})
	for _, sx in { -1, 1 } do
		for _, z in { 1.2, -2.4 } do
			push(t, {
				P("Eckpfeiler", "Block", STONE2, { sx * 3.0, 4.45, z }, { 1.1, 3.6, 1.1 }),
				P("EckBand", "Block", BRONZE, { sx * 3.0, 3.1, z }, { 1.25, 0.25, 1.25 }),
				P("EckKappe", "Block", GOLD, { sx * 3.0, 6.0, z }, { 1.35, 0.3, 1.35 }),
			})
		end
	end
	push(t, rune(3.02, 4.5, -0.6, 90, 1.1)); push(t, rune(-3.02, 4.5, -0.6, -90, 1.1)); push(t, rune(0, 4.5, -2.52, 180, 1.4))
	-- Pult: schräge Platte mit Tasten; pt(n, s) = Punkt auf der Schräge (n Abstand, s hangabwärts)
	local ang = 19.65
	local ca, sa = cos(rad(ang)), sin(rad(ang))
	local function pt(x: number, n: number, s: number): { number }
		return { x, 7.28 - s * sa + n * ca, 0.5 + s * ca + n * sa }
	end
	push(t, {
		P("Pult", "Wedge", STONE2, { 0, 7.28, 0.5 }, { 7.4, 1.5, 4.2 }, { 0, 180, 0 }),
		P("PultWange", "Wedge", BRONZE, { 3.85, 7.4, 0.5 }, { 0.35, 1.75, 4.5 }, { 0, 180, 0 }),
		P("PultWange", "Wedge", BRONZE, { -3.85, 7.4, 0.5 }, { 0.35, 1.75, 4.5 }, { 0, 180, 0 }),
		P("PultKante", "Block", GOLD, { 0, 6.5, 2.65 }, { 8.0, 0.4, 0.4 }),
		P("PultPlatte", "Block", DARK, pt(0, 0.06, 0.05), { 6.6, 0.12, 3.1 }, { ang, 0, 0 }),
		P("Leiste", "Block", CYAN, pt(0, 0.12, 1.8), { 6.2, 0.14, 0.2 }, { ang, 0, 0 }, "N"),
		P("KnopfRand", "Cyl", GOLD, pt(0, 0.18, 0.05), { 1.7, 0.2, 1.7 }, { ang, 0, 0 }),
		P("Knopf", "Cyl", "5FD24A", pt(0, 0.32, 0.05), { 1.25, 0.3, 1.25 }, { ang, 0, 0 }),
	})
	local cols = { CREAM, CYAN, GOLD, CREAM, "FF8A5C" }
	for _, sx in { -1, 1 } do
		for row = 0, 2 do
			for col = 0, 2 do
				local c = cols[(row * 2 + col + (if sx > 0 then 2 else 0)) % #cols + 1]
				table.insert(t, P("Taste", "Block", c, pt(sx * (1.35 + col * 0.72), 0.19, -0.75 + row * 0.75), { 0.52, 0.2, 0.5 }, { ang, 0, 0 }))
			end
		end
	end
	-- Bildschirm, um 14 Grad nach hinten geneigt; sp(x, u, k) = Punkt auf der Tafel (u hoch, k nach vorn)
	local cb, sb = cos(rad(14)), sin(rad(14))
	local function sp(x: number, u: number, k: number): { number }
		return { x, 10.9 + u * cb + k * sb, -1.5 - u * sb + k * cb }
	end
	push(t, {
		P("Rueckplatte", "Block", STONE, sp(0, 0, -0.45), { 8.4, 5.8, 0.6 }, { -14, 0, 0 }),
		P("Rahmen", "Block", GOLD, sp(0, 0, 0), { 9.2, 6.4, 0.7 }, { -14, 0, 0 }),
		P("RahmenInnen", "Block", BRONZE, sp(0, 0, 0.25), { 8.6, 5.8, 0.4 }, { -14, 0, 0 }),
		P("RahmenDunkel", "Block", DARK, sp(0, 0, 0.36), { 8.2, 5.4, 0.3 }, { -14, 0, 0 }),
		P("Screen", "Block", SCREEN, sp(0, 0, 0.45), { 7.8, 5.0, 0.25 }, { -14, 0, 0 }),
	})
	for _, sx in { -1, 1 } do
		for _, su in { -1, 1 } do
			table.insert(t, P("Eckstueck", "Block", STONE2, sp(sx * 4.4, su * 3.0, 0.2), { 1.3, 1.3, 0.9 }, { -14, 0, 45 }))
			table.insert(t, P("Eckjuwel", "Block", CYAN, sp(sx * 4.4, su * 3.0, 0.62), { 0.6, 0.6, 0.2 }, { -14, 0, 45 }, "N"))
		end
		-- Säule mit grossem, gebogenem Stosszahn neben dem Bildschirm
		push(t, octagon("SaeuleFuss", STONE3, 1.8, 0.7, 2.6, sx * 5.0, -1.7))
		push(t, {
			P("Saeule", "Block", STONE2, { sx * 5.0, 4.4, -1.7 }, { 1.6, 4.6, 1.6 }),
			P("SaeuleBand", "Block", BRONZE, { sx * 5.0, 3.0, -1.7 }, { 1.8, 0.3, 1.8 }),
			P("SaeuleKappe", "Block", GOLD, { sx * 5.0, 6.9, -1.7 }, { 2.1, 0.5, 2.1 }),
			P("Stosszahn", "Block", IVORY, { sx * 5.25, 8.3, -1.9 }, { 1.15, 2.7, 1.15 }, { 0, 0, -sx * 12 }),
			P("ZahnRing", "Block", GOLD, { sx * 5.45, 9.35, -1.9 }, { 1.25, 0.3, 1.25 }, { 0, 0, -sx * 10 }),
			P("Stosszahn", "Block", IVORY, { sx * 5.55, 10.6, -1.9 }, { 0.95, 2.5, 0.95 }, { 0, 0, -sx * 1 }),
			P("Stosszahn", "Block", CREAM, { sx * 5.35, 12.8, -1.9 }, { 0.72, 2.3, 0.72 }, { 0, 0, sx * 13 }),
			P("Stosszahn", "Block", CREAM, { sx * 4.8, 14.6, -1.9 }, { 0.42, 1.7, 0.42 }, { 0, 0, sx * 24 }),
		})
	end
	-- Bogen mit Juwel und Kristallen über dem Bildschirm
	push(t, {
		P("KroneBand", "Block", GOLD, { 0, 14.15, -2.35 }, { 7.6, 0.25, 1.6 }),
		P("Krone", "Block", STONE2, { 0, 14.95, -2.4 }, { 3.0, 1.3, 1.5 }),
		P("Krone", "Block", STONE, { -2.55, 14.65, -2.4 }, { 2.4, 1.1, 1.35 }, { 0, 0, 10 }),
		P("Krone", "Block", STONE, { 2.55, 14.65, -2.4 }, { 2.4, 1.1, 1.35 }, { 0, 0, -10 }),
		P("Wappen", "Block", GOLD, { 0, 14.95, -1.7 }, { 1.5, 1.5, 0.4 }, { 0, 0, 45 }),
		P("Juwel", "Block", CYAN, { 0, 14.95, -1.48 }, { 0.85, 0.85, 0.25 }, { 0, 0, 45 }, "N"),
	})
	push(t, crystals(0, 15.5, -2.4, 1.1, CYAN, "26A9E8"))
	KITS.Terminal = t
end

-- Kauf-Feld und Schild (21.12.2026, Wunsch des Nutzers: ganz einfache grüne Pads, schlichte und kleinere Schilder)
KITS.Pad = {
	P("Rand", "Cyl", "3C8F35", { 0, 0.25, 0 }, { 8.8, 0.5, 8.8 }),
	P("Deck", "Cyl", "63CF4C", { 0, 0.35, 0 }, { 8.0, 0.6, 8.0 }),
	P("Kreis", "Cyl", "8BE870", { 0, 0.37, 0 }, { 5.6, 0.64, 5.6 }),
	P("Mitte", "Cyl", "63CF4C", { 0, 0.39, 0 }, { 4.8, 0.68, 4.8 }),
}
KITS.PadSign = {
	P("Pfosten", "Block", STONE2, { -3.4, 3.4, 0 }, { 0.7, 6.8, 0.7 }),
	P("Pfosten", "Block", STONE2, { 3.4, 3.4, 0 }, { 0.7, 6.8, 0.7 }),
	P("Kappe", "Block", GOLD, { -3.4, 6.95, 0 }, { 0.95, 0.3, 0.95 }),
	P("Kappe", "Block", GOLD, { 3.4, 6.95, 0 }, { 0.95, 0.3, 0.95 }),
	P("Tafel", "Block", STONE, { 0, 4.5, 0.25 }, { 8.4, 4.5, 0.5 }),
	P("Panel", "Block", "2F3B34", { 0, 4.5, 0.5 }, { 7.9, 4.0, 0.12 }),
}

-- Futter für Fleischfresser (21.12.2026, Wunsch des Nutzers): liegt im Park am Boden, wird nicht aufgegessen.
do
	local MEAT, MEATD, MEATL, FAT = "C24A41", "8E2F30", "DB6E5E", "F4DCC4"
	--- Stück von a nach b in der Ebene x = konstant (Rippen).
	local function strut(name: string, color: string, x: number, y0: number, z0: number, y1: number, z1: number, th: number): Entry
		local dy, dz = y1 - y0, z1 - z0
		return P(name, "Block", color, { x, (y0 + y1) / 2, (z0 + z1) / 2 }, { th, th, math.sqrt(dy * dy + dz * dz) + th * 0.4 }, { math.deg(atan2(-dy, dz)), 0, 0 })
	end
	-- Gerippe: Wirbelsäule, Rippenbogen, Fleisch dazwischen, Schädel und Schwanz
	local t = {
		P("Fleisch", "Block", MEATD, { -0.1, 0.55, 0 }, { 5.6, 1.1, 3.0 }),
		P("Fleisch", "Block", MEAT, { 0.1, 1.05, 0 }, { 4.8, 1.0, 2.4 }),
		P("Fleisch", "Block", MEATL, { -0.7, 1.55, 0.1 }, { 2.4, 0.5, 1.6 }, { 0, 12, 0 }),
		P("Fett", "Block", FAT, { 0.2, 0.75, 1.42 }, { 4.2, 0.35, 0.3 }),
		P("Fett", "Block", FAT, { -0.3, 0.75, -1.42 }, { 3.8, 0.35, 0.3 }),
		P("Schaedel", "Block", IVORY, { 4.5, 1.0, 0.15 }, { 1.7, 1.5, 1.6 }, { 0, 14, 0 }),
		P("Schaedel", "Block", IVORY, { 5.85, 0.75, -0.2 }, { 1.5, 0.95, 1.15 }, { 0, 14, 0 }),
		P("Nase", "Block", CREAM, { 5.7, 1.3, -0.15 }, { 1.0, 0.25, 0.6 }, { 0, 14, 0 }),
		P("Kiefer", "Block", CREAM, { 5.5, 0.2, 0.5 }, { 2.2, 0.35, 0.95 }, { 0, 26, 0 }),
		P("Auge", "Block", DARK, { 4.85, 1.15, 0.83 }, { 0.55, 0.55, 0.25 }, { 0, 14, 0 }),
		P("Auge", "Block", DARK, { 4.5, 1.15, -0.72 }, { 0.55, 0.55, 0.25 }, { 0, 14, 0 }),
	}
	for i = 0, 7 do
		local x = 3.3 - i * 0.92
		local y = 2.55 - (x * x) * 0.05
		table.insert(t, P("Wirbel", "Block", IVORY, { x, y, 0 }, { 0.7, 0.55, 0.65 }))
		table.insert(t, P("Dorn", "Block", CREAM, { x, y + 0.42, 0 }, { 0.3, 0.5, 0.24 }, { 0, 0, 14 }))
	end
	for i = 0, 4 do
		local x = 2.4 - i * 1.12
		local y = 2.5 - (x * x) * 0.05
		local r = 1.75 - math.abs(i - 2) * 0.18
		for _, sz in { -1, 1 } do
			table.insert(t, strut("Rippe", IVORY, x, y, sz * 0.25, y - 0.25, sz * r * 0.75, 0.32))
			table.insert(t, strut("Rippe", IVORY, x, y - 0.25, sz * r * 0.75, y - 1.15, sz * r, 0.3))
			table.insert(t, strut("Rippe", CREAM, x, y - 1.15, sz * r, y - 1.95, sz * r * 0.82, 0.24))
		end
	end
	for i, s in { 0.55, 0.45, 0.35, 0.26 } do
		table.insert(t, P("Schwanz", "Block", IVORY, { -3.5 - i * 0.72, 1.75 - i * 0.38, i * i * 0.07 }, { 0.75, s, s }, { 0, -i * 8, 22 }))
	end
	KITS.FleischGerippe = t
	-- Grosse Keule mit Knochen
	KITS.FleischKeule = {
		P("Knochen", "Cyl", IVORY, { 2.5, 1.35, 0 }, { 0.75, 3.4, 0.75 }, { 0, 0, 82 }),
		P("Knauf", "Ball", CREAM, { 4.25, 1.85, 0.32 }, { 1.0, 1.0, 1.0 }),
		P("Knauf", "Ball", CREAM, { 4.2, 1.45, -0.35 }, { 1.0, 1.0, 1.0 }),
		P("Fett", "Block", FAT, { 1.15, 1.25, 0 }, { 0.5, 1.5, 1.5 }, { 0, 0, -8 }),
		P("Fleisch", "Block", MEAT, { 0.1, 1.3, 0 }, { 2.0, 2.2, 2.2 }, { 0, 0, -8 }),
		P("Fleisch", "Block", MEAT, { -1.2, 1.35, 0 }, { 2.4, 2.7, 2.8 }, { 0, 0, -4 }),
		P("Fleisch", "Block", MEATL, { -1.0, 1.4, 0 }, { 1.8, 2.95, 2.0 }, { 0, 0, -4 }),
		P("Fleisch", "Block", MEATD, { -2.6, 1.25, 0 }, { 1.0, 2.0, 2.1 }),
		P("Fettring", "Block", FAT, { -3.15, 1.25, 0 }, { 0.25, 1.5, 1.6 }),
		P("Schnitt", "Block", MEATL, { -3.25, 1.25, 0 }, { 0.2, 1.1, 1.2 }),
		P("Mark", "Block", CREAM, { -3.34, 1.25, 0 }, { 0.2, 0.5, 0.5 }, { 45, 0, 0 }),
		P("Brocken", "Block", MEAT, { 1.2, 0.35, 2.3 }, { 1.4, 0.7, 1.1 }, { 0, 32, 0 }),
		P("Brocken", "Block", FAT, { 1.2, 0.74, 2.3 }, { 1.0, 0.16, 0.7 }, { 0, 32, 0 }),
		P("Brocken", "Block", MEATD, { -0.4, 0.3, -2.3 }, { 1.1, 0.6, 0.9 }, { 0, -20, 0 }),
	}
	-- Fleischstapel: Scheiben mit Fettrand, T-Knochen, zwei Knochen daneben
	local s = {}
	for _, e in { { -0.6, 0.35, 0.3, 12, 3.6, 2.8, MEAT }, { 0.9, 0.95, -0.3, -28, 3.0, 2.5, MEATD }, { -0.1, 1.55, 0.1, 40, 2.6, 2.1, MEAT } } do
		local x, y, z, yaw = e[1], e[2], e[3], e[4]
		table.insert(s, P("Fettrand", "Block", FAT, { x, y, z }, { e[5], 0.5, e[6] }, { 0, yaw, 0 }))
		table.insert(s, P("Fleisch", "Block", e[7], { x, y + 0.04, z }, { e[5] - 0.45, 0.56, e[6] - 0.45 }, { 0, yaw, 0 }))
	end
	push(s, {
		P("Knochen", "Block", CREAM, { -0.1, 1.85, 0.1 }, { 1.5, 0.12, 0.3 }, { 0, 40, 0 }),
		P("Knochen", "Block", CREAM, { 0.35, 1.85, -0.28 }, { 0.3, 0.12, 1.1 }, { 0, 40, 0 }),
	})
	for _, k in { { 2.6, 1.7, 35 }, { -2.7, -1.6, -50 } } do
		local x, z, yaw = k[1], k[2], k[3]
		local c, n = cos(rad(yaw)), sin(rad(yaw))
		table.insert(s, P("Knochen", "Block", IVORY, { x, 0.3, z }, { 2.0, 0.4, 0.4 }, { 0, yaw, 0 }))
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(s, P("Knauf", "Ball", CREAM, { x + c * sx * 1.05 + n * sz * 0.22, 0.32, z - n * sx * 1.05 + c * sz * 0.22 }, { 0.6, 0.6, 0.6 }))
			end
		end
	end
	KITS.FleischStapel = s
end

ParkKit.kits = KITS

--- Bei light weggelassen (kleine Zierteile).
local DETAIL = { Niete = true, Rune = true, Kristall2 = true, Horn = true, RunenRahmen = true }

local colorCache: { [string]: Color3 } = {}
local function hex(s: string): Color3
	local c = colorCache[s]
	if c == nil then
		c = Color3.fromHex(s)
		colorCache[s] = c
	end
	return c
end

export type Opts = {
	light: boolean?,
	line: Color3?,
	dark: Color3?,
	collide: boolean?,
	shadow: boolean?,
	scale: number?,
	color: { [string]: Color3 }?, -- Farbe je Teil-Name
}

--- Baut einen Bausatz als Model (Pivot = cf). Gibt das Model und die Zahl der Teile zurück.
function ParkKit.build(name: string, cf: CFrame, parent: Instance?, opts: Opts?): (Model, number)
	local o: Opts = opts or {}
	local list = KITS[name]
	assert(list, "ParkKit: unbekannter Bausatz " .. name)
	local s = o.scale or 1
	local model = Instance.new("Model")
	model.Name = name
	local n = 0
	for _, e in list do
		local pname = e[1] :: string
		if o.light and DETAIL[pname] then
			continue
		end
		local shape = e[2] :: string
		local pos, size, rot = e[4] :: { number }, e[5] :: { number }, e[6] :: { number }
		local p: BasePart
		local local_cf = CFrame.new(pos[1] * s, pos[2] * s, pos[3] * s) * CFrame.fromOrientation(rad(rot[1]), rad(rot[2]), rad(rot[3]))
		if shape == "Wedge" then
			p = Instance.new("WedgePart")
			p.Size = Vector3.new(size[1], size[2], size[3]) * s
		elseif shape == "Cyl" then
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[2], size[1], size[3]) * s
			local_cf = local_cf * CFrame.Angles(0, 0, math.pi / 2)
			p = part
		elseif shape == "Ball" then
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(size[1], size[1], size[1]) * s
			p = part
		else
			p = Instance.new("Part")
			p.Size = Vector3.new(size[1], size[2], size[3]) * s
		end
		local col = e[3] :: string
		p.Color = if o.color and o.color[pname] then o.color[pname]
			elseif col == "LINE" then (o.line or hex(CYAN))
			elseif col == "LINE_DARK" then (o.dark or hex(DARK))
			else hex(col)
		p.Material = if e[7] == "N" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Transparency = e[8] :: number
		p.Name = pname
		p.Anchored = true
		p.CanCollide = o.collide == true and e[7] ~= "N" and (e[8] :: number) < 0.5 and not DETAIL[pname]
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = (o.shadow ~= false) and (size[1] * size[2] * size[3] * s * s * s > 4)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = cf * local_cf
		p.Parent = model
		n += 1
	end
	model.WorldPivot = cf
	if parent then
		model.Parent = parent
	end
	return model, n
end

function ParkKit.names(): { string }
	local out = {}
	for k in KITS do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

--- Prüfsumme (Python-Gegenstück: Summe aller Positionen und Grössen), für den Abgleich mit kits.py.
function ParkKit.checksum(name: string): (number, number)
	local sum = 0
	for _, e in KITS[name] do
		for _, v in e[4] do sum += v end
		for _, v in e[5] do sum += v end
	end
	return #KITS[name], math.floor(sum * 100 + 0.5) / 100
end

return ParkKit
