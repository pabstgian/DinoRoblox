--!strict
--[[
	RideBounds – rechnet die Flug- und Fahr-Grenzen aus (Werte: Config/RideBounds). Nur Mathe, läuft auf Server und Client.

	    RideBounds.areaAt(pos) -> Area?              Area = { kind = "dragon" | "dino", index, origin }
	    RideBounds.distance(area, pos) -> (d, n)     Abstand zur nächsten Grenze (negativ = in einer Sperrzone), n zeigt ins Freie
	    RideBounds.near(area, pos, range) -> { { d, n, name } }   alle Grenzen näher als range
	    RideBounds.steer(area, pos, velocity) -> Vector3          weich gebremstes Tempo, das nie über die Grenze führt
	    RideBounds.nearest(area, pos, y?) -> Vector3              nächster erlaubter Punkt (y = lokale Höhe)
	    RideBounds.onRoof(area, feetY, pos) -> boolean            Boden-Schlitten steht auf einem Dach
]]

local ConfigFolder = script.Parent.Parent:WaitForChild("Config")
local Config: any = require(ConfigFolder:WaitForChild("RideBounds") :: ModuleScript)
local SkyWorld: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)

local Christmas: any = require(ConfigFolder:WaitForChild("Christmas") :: ModuleScript)

export type Area = { kind: string, index: number, origin: Vector3 }
type Border = { d: number, n: Vector3, name: string }

local RideBounds = {}

--- Umriss als Kanten mit Normale nach innen
local edges: { { x: number, z: number, nx: number, nz: number } } = {}
do
	local hull = {}
	for i, p in SkyWorld.lobbyHull do
		hull[i] = p
	end
	local cx, cz = 0, 0
	for _, p in hull do
		cx += p[1] / #hull
		cz += p[2] / #hull
	end
	for i, a in hull do
		local b = hull[i % #hull + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0.01 then
			local nx, nz = -dz / length, dx / length
			if (cx - a[1]) * nx + (cz - a[2]) * nz < 0 then
				nx, nz = -nx, -nz
			end
			table.insert(edges, { x = a[1], z = a[2], nx = nx, nz = nz })
		end
	end
end

function RideBounds.areaAt(pos: Vector3): Area?
	local index = math.round(pos.Z / Config.step) + 1
	if index < 1 or index > Config.count then
		return nil
	end
	local z = Config.step * (index - 1)
	if math.abs(pos.X) > Config.reach or math.abs(pos.Z - z) > Config.reach then
		return nil
	end
	for _, kind in { "dragon", "dino" } do
		local y = if kind == "dragon" then Config.dragonY else 0
		if pos.Y - y > Config.below and pos.Y - y < Config.above then
			return { kind = kind, index = index, origin = Vector3.new(0, y, z) }
		end
	end
	return nil
end

local eventAt, eventOn = -math.huge, false
--- Läuft das Event? (einmal je Sekunde nachsehen)
local function eventActive(): boolean
	local now = os.clock()
	if now - eventAt > 1 then
		eventAt, eventOn = now, Christmas.isActive()
	end
	return eventOn
end

--- Alle Grenzen an einem lokalen Punkt
local function borders(area: Area, x: number, z: number): { Border }
	local list: { Border } = {}
	for _, e in edges do
		table.insert(list, { d = (x - e.x) * e.nx + (z - e.z) * e.nz - Config.rim, n = Vector3.new(e.nx, 0, e.nz), name = "Rim" })
	end
	table.insert(list, { d = Config.south - z, n = Vector3.new(0, 0, -1), name = "Arena" })
	-- Tribüne: vor dem Kreis oder seitlich daneben ist frei
	local T = Config.tribune
	local rx, rz = x, z - T.centerZ
	local r = math.max(math.sqrt(rx * rx + rz * rz), 0.01)
	local over = math.atan2(math.abs(rx), -rz) - math.rad(T.angle)
	local front = T.radius - r
	local side = r * math.sin(math.clamp(over, -math.pi / 2, math.pi / 2))
	if front > 0 and side > 0 then
		-- frei; nächster Punkt des Sektors ist die Kante oder der Bogen
		local edge = Vector3.new(math.sign(rx) * math.sin(math.rad(T.angle)), 0, -math.cos(math.rad(T.angle))) * T.radius
		local away = Vector3.new(rx, 0, rz) - edge
		table.insert(list, { d = away.Magnitude, n = if away.Magnitude > 0.01 then away.Unit else Vector3.zAxis, name = "Eggs" })
	elseif front >= side then
		table.insert(list, { d = front, n = Vector3.new(-rx / r, 0, -rz / r), name = "Eggs" })
	else
		local s = if rx < 0 then -1 else 1
		table.insert(list, { d = side, n = Vector3.new(s * math.cos(math.rad(T.angle)), 0, math.sin(math.rad(T.angle))), name = "Eggs" })
	end
	local function box(b: any)
		local mx, mz, hx, hz = (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[2] - b[1]) / 2, (b[4] - b[3]) / 2
		local px, pz = x - mx, z - mz
		local qx, qz = math.abs(px) - hx, math.abs(pz) - hz
		local sx, sz = if px < 0 then -1 else 1, if pz < 0 then -1 else 1
		if qx > 0 and qz > 0 then
			local d = math.sqrt(qx * qx + qz * qz)
			table.insert(list, { d = d, n = Vector3.new(sx * qx / d, 0, sz * qz / d), name = b.name })
		elseif qx > qz then
			table.insert(list, { d = qx, n = Vector3.new(sx, 0, 0), name = b.name })
		else
			table.insert(list, { d = qz, n = Vector3.new(0, 0, sz), name = b.name })
		end
	end
	for _, b in Config.boxes do
		box(b)
	end
	if area.kind == "dragon" then
		for _, b in Config.islands[area.index] do
			box(b)
		end
		if eventActive() then
			box(Config.eventBox)
		end
	end
	return list
end

function RideBounds.near(area: Area, pos: Vector3, range: number): { Border }
	local found = {}
	for _, b in borders(area, pos.X - area.origin.X, pos.Z - area.origin.Z) do
		if b.d < range then
			table.insert(found, b)
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	return found
end

function RideBounds.distance(area: Area, pos: Vector3): (number, Vector3)
	local best = RideBounds.near(area, pos, math.huge)[1]
	return best.d, best.n
end

function RideBounds.steer(area: Area, pos: Vector3, velocity: Vector3): Vector3
	local list = RideBounds.near(area, pos, Config.brake)
	-- zweimal, damit es auch in Ecken stimmt
	for _ = 1, 2 do
		for _, b in list do
			local toward = -velocity:Dot(b.n)
			if b.d >= 0 then
				local allowed = 60 * (b.d / Config.brake) ^ 1.3
				if toward > allowed then
					velocity += b.n * (toward - allowed)
				end
			else
				local push = math.min(-b.d * Config.pushPerStud, Config.pushMax)
				if -toward < push then
					velocity += b.n * (toward + push)
				end
			end
		end
	end
	return velocity
end

function RideBounds.nearest(area: Area, pos: Vector3, y: number?): Vector3
	local p = pos
	for _ = 1, 40 do
		local d, n = RideBounds.distance(area, p)
		if d >= 1 then
			break
		end
		p += n * (1.5 - d)
	end
	if RideBounds.distance(area, p) < 0 then
		-- verkeilt: freier Platz vor den Eiern
		p = area.origin + Vector3.new(0, 0, -48)
	end
	return Vector3.new(p.X, if y then area.origin.Y + y else pos.Y, p.Z)
end

function RideBounds.onRoof(area: Area, feetY: number, pos: Vector3): boolean
	if feetY - area.origin.Y <= Config.server.roof then
		return false
	end
	local x, z = pos.X - area.origin.X, pos.Z - area.origin.Z - Config.tribune.centerZ
	local onTribune = math.sqrt(x * x + z * z) > Config.tribune.radius - 8 and math.atan2(math.abs(x), -z) < math.rad(Config.tribune.angle + 6)
	return not onTribune
end

return RideBounds
