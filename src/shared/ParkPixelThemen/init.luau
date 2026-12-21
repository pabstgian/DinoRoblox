--!nonstrict
--[=[
	ParkPixelThemen – Pixel-Modelle der zwei Zusatz-Parks (21.12.2026, Wunsch des Nutzers): Drachen-Park (Untermodul
	Drache) und Unterwasser-Park (Untermodul Meer). Gleicher Stil wie Shared/ParkPixel: Würfelraster, SmoothPlastic, flache
	Farben, gleiche Farben zu grossen Quadern verschmolzen. Kein Asset-Upload, keine Texturen.

	Jedes Modell ist eine kleine Bau-Funktion fn(g). Sie läuft einmal, ParkPixel merkt sich das Ergebnis als Vorlage und
	klont es danach. Benutzung immer über ParkPixel.place("D_Laterne", …). Name mit Endung "_Handy" = gleiche Form ohne
	Zierteile und mit gröberen Würfeln (wenige Teile).

	    g.B(farbe, x, y, z, b, h, t, ry, rx, rz)  Quader: Mitte x/z, Unterkante y, Breite/Höhe/Tiefe in Studs, Drehung Grad
	    g.A(…)                                    Zierteil: wie B, fehlt am Handy
	    g.S(fn)                                   fn(1) und fn(-1) (gespiegelt)
	    g.R(n, fn)                                fn(cos, sin, i) rundum
	    g.V(zelle, {x,y,z}, {rx,ry,rz}, fn)       Würfelwolke: fn(x, y, z, n) -> Farbe oder nil (Zellen-Koordinaten)
	    g.lite                                    true in der Handy-Fassung
	Farben heissen wie in der Tabelle `colors` des Untermoduls; Namen mit "n_" am Anfang leuchten (Neon).
]=]

local Themen = {}

local SOURCES: { [string]: string } = { D = "Drache", M = "Meer" }
local loaded: { [string]: any } = {}

local function source(name: string): any
	local key = string.sub(name, 1, 1)
	if string.sub(name, 2, 2) ~= "_" or SOURCES[key] == nil then
		return nil
	end
	if loaded[key] == nil then
		loaded[key] = require(script:WaitForChild(SOURCES[key], 10) :: any)
	end
	return loaded[key]
end

export type Box = { color: Color3, cf: CFrame, size: Vector3, neon: boolean }

local rad = math.rad

local function run(fn, colors, lite: boolean): { Box }
	local out: { Box } = {}
	local function push(c: string, cf: CFrame, size: Vector3)
		local color = colors[c]
		if color == nil then
			error("ParkPixelThemen: unbekannte Farbe " .. tostring(c))
		end
		table.insert(out, { color = color, cf = cf, size = size, neon = string.sub(c, 1, 2) == "n_" })
	end
	local g = { lite = lite }
	function g.B(c, x, y, z, w, h, d, ry, rx, rz)
		local cf = CFrame.new(x, y + h / 2, z)
		if ry or rx or rz then
			cf *= CFrame.fromOrientation(rad(rx or 0), rad(ry or 0), rad(rz or 0))
		end
		push(c, cf, Vector3.new(w, h, d))
	end
	function g.A(...)
		if not lite then
			g.B(...)
		end
	end
	function g.S(f)
		f(1)
		f(-1)
	end
	function g.R(n, f)
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			f(math.cos(a), math.sin(a), i)
		end
	end
	--- Würfelwolke: Zellen im Quader ±r um c. Innere Zellen zählen als beliebige Farbe, damit wenige grosse Quader bleiben.
	function g.V(cell, c, r, f)
		if lite then
			cell *= 1.7
		end
		local nx, ny, nz = math.ceil(r[1] / cell), math.ceil(r[2] / cell), math.ceil(r[3] / cell)
		local grid = {}
		local W, H = 2 * nx + 3, 2 * ny + 3
		local function id(x, y, z)
			return (x + nx + 1) + W * ((y + ny + 1) + H * (z + nz + 1))
		end
		for z = -nz, nz do
			for y = -ny, ny do
				for x = -nx, nx do
					local n = math.noise(x * 0.37 + 11.3, y * 0.37 + 4.7, z * 0.37 + 2.9)
					grid[id(x, y, z)] = f(x * cell, y * cell, z * cell, n)
				end
			end
		end
		local inner = {}
		for z = -nz + 1, nz - 1 do
			for y = -ny + 1, ny - 1 do
				for x = -nx + 1, nx - 1 do
					if grid[id(x, y, z)] and grid[id(x + 1, y, z)] and grid[id(x - 1, y, z)] and grid[id(x, y + 1, z)] and grid[id(x, y - 1, z)] and grid[id(x, y, z + 1)] and grid[id(x, y, z - 1)] then
						inner[id(x, y, z)] = true
					end
				end
			end
		end
		local used = {}
		local function fits(x, y, z, col)
			local k = id(x, y, z)
			return grid[k] ~= nil and not used[k] and (grid[k] == col or inner[k] == true)
		end
		local function slab(x0, x1, y0, y1, z0, z1, col)
			for zz = z0, z1 do
				for yy = y0, y1 do
					for xx = x0, x1 do
						if not fits(xx, yy, zz, col) then
							return false
						end
					end
				end
			end
			return true
		end
		for y = -ny, ny do
			for z = -nz, nz do
				for x = -nx, nx do
					local k = id(x, y, z)
					local col = grid[k]
					if col and not used[k] and not inner[k] then
						local x1, y1, z1 = x, y, z
						local gx, gy, gz = true, true, true
						while gx or gy or gz do
							gx = gx and x1 < nx and slab(x1 + 1, x1 + 1, y, y1, z, z1, col)
							if gx then
								x1 += 1
							end
							gz = gz and z1 < nz and slab(x, x1, y, y1, z1 + 1, z1 + 1, col)
							if gz then
								z1 += 1
							end
							gy = gy and y1 < ny and slab(x, x1, y1 + 1, y1 + 1, z, z1, col)
							if gy then
								y1 += 1
							end
						end
						for zz = z, z1 do
							for yy = y, y1 do
								for xx = x, x1 do
									used[id(xx, yy, zz)] = true
								end
							end
						end
						local lo, hi = Vector3.new(x - 0.5, y - 0.5, z - 0.5) * cell, Vector3.new(x1 + 0.5, y1 + 0.5, z1 + 0.5) * cell
						push(col, CFrame.new((lo + hi) / 2 + Vector3.new(c[1], c[2], c[3])), hi - lo)
					end
				end
			end
		end
	end
	fn(g)
	return out
end

--- Quader-Liste eines Modells oder nil, wenn der Name nicht zu den Themen gehört.
function Themen.build(name: string): { Box }?
	local src = source(name)
	if src == nil then
		return nil
	end
	local plain = string.gsub(name, "_Handy$", "")
	local fn = src.models[plain]
	if fn == nil then
		return nil
	end
	return run(fn, src.colors, plain ~= name)
end

--- Alle Namen (für Prüfungen).
function Themen.names(): { string }
	local out = {}
	for key in SOURCES do
		for name in source(key .. "_").models do
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

Themen.run = run

return Themen
