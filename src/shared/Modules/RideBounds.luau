--!strict
--[[
	RideBounds – rechnet die Flug- und Fahr-Grenzen aus (Werte: Config/RideBounds). Nur Mathe, läuft auf Server und Client.

	    RideBounds.areaAt(pos) -> Area?              Area = { kind = "dragon" | "dino", index, origin }
	    RideBounds.distance(area, pos) -> (d, n)     Abstand zur nächsten Grenze (negativ = dahinter), n zeigt ins Freie
	    RideBounds.near(area, pos, range) -> { { d, n, name } }   alle Grenzen näher als range
	    RideBounds.steer(area, pos, velocity) -> Vector3          weich gebremstes Tempo, das nie über die Grenze führt
	    RideBounds.onRoof(area, feetY, pos) -> boolean            Boden-Schlitten steht auf einem Dach
]]

local ConfigFolder = script.Parent.Parent:WaitForChild("Config")
local Config: any = require(ConfigFolder:WaitForChild("RideBounds") :: ModuleScript)
local SkyWorld: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)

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

--- Rückwand der Eier-Tribüne: Bogen aus geraden Stücken (n = Richtung nach aussen)
local arc: { { x: number, z: number, far: number } } = {}
local sideSin, sideCos = math.sin(math.rad(Config.behind.side)), math.cos(math.rad(Config.behind.side))
do
	local B = Config.behind
	local step = 2 * B.side / B.segments
	for i = 1, B.segments do
		local a = math.rad(-B.side + (i - 0.5) * step)
		table.insert(arc, { x = math.sin(a), z = -math.cos(a), far = B.back })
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

--- Alle Grenzen an einem lokalen Punkt
local function borders(x: number, z: number): { Border }
	local list: { Border } = {}
	for _, e in edges do
		table.insert(list, { d = (x - e.x) * e.nx + (z - e.z) * e.nz - Config.rim, n = Vector3.new(e.nx, 0, e.nz), name = "Rim" })
	end
	table.insert(list, { d = Config.south - z, n = Vector3.new(0, 0, -1), name = "Arena" })
	-- Eier-Tribüne: Rückwand, und links und rechts davon die Ecke aus Platz-Hinterkante und Seitenwand (gesperrt ist nur,
	-- was hinter beiden liegt, darum zählt die grössere der zwei Zahlen)
	local B = Config.behind
	local north = z - Config.tribune.centerZ
	for _, a in arc do
		table.insert(list, { d = a.far - (x * a.x + north * a.z), n = Vector3.new(-a.x, 0, -a.z), name = "Tribune" })
	end
	for _, k in { -1, 1 } do
		local plaza = z - B.plaza
		local flank = B.flank - (k * x * sideCos + north * sideSin)
		if plaza >= flank then
			table.insert(list, { d = plaza, n = Vector3.zAxis, name = "Plaza" .. k })
		else
			table.insert(list, { d = flank, n = Vector3.new(-k * sideCos, 0, -sideSin), name = "Flank" .. k })
		end
	end
	return list
end

function RideBounds.near(area: Area, pos: Vector3, range: number): { Border }
	local found = {}
	for _, b in borders(pos.X - area.origin.X, pos.Z - area.origin.Z) do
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

function RideBounds.onRoof(area: Area, feetY: number, pos: Vector3): boolean
	if feetY - area.origin.Y <= Config.server.roof then
		return false
	end
	local x, z = pos.X - area.origin.X, pos.Z - area.origin.Z - Config.tribune.centerZ
	local onTribune = math.sqrt(x * x + z * z) > Config.tribune.radius - 8 and math.atan2(math.abs(x), -z) < math.rad(Config.tribune.angle + 6)
	return not onTribune
end

return RideBounds
