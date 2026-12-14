--!strict
--[[
	DrawUIController/EggCracks.luau – prozedurale Risse für das 3D-Ei im Ei-Kino (14.12.2026).

	Jedes Ei reisst anders. Die Risse sind keine festen Bilder mehr, sondern Linienzüge, die auf der Vorderseite der
	Schale zufällig wachsen: erst ein Haarriss, dann Verästelungen, zum Schluss der Riss rund um die Bruchkante.
	Sie wachsen in Schüben mit kleinen Pausen, wie Schale, die langsam nachgibt. Anfangs sind sie dunkel; mit der
	Wärme (heat) bricht Licht aus dem Inneren heraus.

	Die Linien sind GUI-Rahmen in einem Halter über dem Ei. EggShow.applyPose dreht, verschiebt und staucht den
	Halter zusammen mit dem Ei (der Halter steht in egg.cracks).

	EggCracks.attach(egg, layer, camera, shell, rect, seamY)   einmal je Ei (EggShow.attachEgg)
	EggCracks.grow(egg, kind, seconds, onSpurt) -> Sekunden     kind: "hair" | "branch" | "seam"
	EggCracks.setHeat(egg, heat)                                0 = dunkle Risse, 1 = volles Licht
	EggCracks.setColor(egg, color, seconds)                     Farbe des Lichts (weicher Wechsel)
	EggCracks.flare(egg, amount)                                kurzes Aufleuchten, klingt ab
	EggCracks.setRainbow(egg, on)                               Licht läuft durch den Regenbogen (Secret)
]]

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)

local EggCracks = {}

local rng = Random.new()

--- Farbe des Lichts, solange die Seltenheit noch nicht verraten ist (warmes Weiss).
EggCracks.NEUTRAL = Color3.fromRGB(255, 238, 205)
--- Farbe eines Risses ohne Licht.
local DARK = Color3.fromRGB(38, 27, 22)
--- Höchstens so viele Linien je Ei (Schutz für schwache Geräte).
local MAX_SEGMENTS = 90

type Box = { x: number, y: number, hx: number, hy: number, z: number }
type Segment = {
	core: Frame,
	halo: Frame,
	a: Vector2,
	b: Vector2,
	at: number,
	dur: number,
	width: number,
	phase: number,
	done: boolean,
}
type State = {
	layer: Frame,
	camera: Camera,
	boxes: { Box },
	rect: { x0: number, y0: number, w: number, h: number },
	aspect: number,
	seam: number,
	width: number,
	height: number,
	segments: { Segment },
	verts: { Vector2 },
	heat: number,
	flare: number,
	color: Color3,
	colorFrom: Color3,
	colorTo: Color3,
	colorT: number,
	colorDur: number,
	rainbow: boolean,
}

local function stateOf(egg: any): State?
	local st: State? = egg and egg.crack
	if st == nil or st.layer.Parent == nil then
		return nil
	end
	return st
end

--- Tiefe (Z) der Schalen-Vorderseite an der Stelle (x, y) des Eis, nil = neben der Schale.
local function frontAt(st: State, x: number, y: number): number?
	local best: number? = nil
	for _, box in st.boxes do
		if math.abs(x - box.x) <= box.hx * 0.93 and math.abs(y - box.y) <= box.hy then
			if best == nil or box.z < best then
				best = box.z
			end
		end
	end
	return best
end

--- Punkt (x, y) auf der Schale -> Lage im Halter (Anteile 0..1).
local function toLayer(st: State, p: Vector2): Vector2
	local z = frontAt(st, p.X, p.Y) or 0
	local camera = st.camera
	local o = camera.CFrame:PointToObjectSpace(Vector3.new(p.X, p.Y, z))
	local t = math.tan(math.rad(camera.FieldOfView / 2))
	local depth = math.max(-o.Z, 0.01)
	local bx = 0.5 + o.X / (depth * t) * 0.5
	local by = 0.5 - o.Y / (depth * t) * 0.5
	return Vector2.new((bx - st.rect.x0) / st.rect.w, (by - st.rect.y0) / st.rect.h)
end

--- Zeichnet eine Linie von a bis zum Anteil `alpha` der Strecke a -> b.
local function draw(st: State, seg: Segment, alpha: number)
	local tip = seg.a:Lerp(seg.b, alpha)
	local mid = (seg.a + tip) / 2
	local dx, dy = tip.X - seg.a.X, (tip.Y - seg.a.Y) * st.aspect
	local length = math.sqrt(dx * dx + dy * dy)
	local position = UDim2.fromScale(mid.X, mid.Y)
	seg.core.Position = position
	seg.core.Size = UDim2.fromScale(length + seg.width * 0.6, seg.width / st.aspect)
	seg.halo.Position = position
	seg.halo.Size = UDim2.fromScale(length + seg.width * 2.5, seg.width * 5.5 / st.aspect)
	seg.core.Visible = true
	seg.halo.Visible = true
end

local function newSegment(st: State, a: Vector2, b: Vector2, at: number, dur: number, width: number): Segment
	local la, lb = toLayer(st, a), toLayer(st, b)
	local rotation = math.deg(math.atan2((lb.Y - la.Y) * st.aspect, lb.X - la.X))
	local halo: Frame = Gui.new("Frame", {
		Name = "Light",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = st.color,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Rotation = rotation,
		Visible = false,
		ZIndex = 1,
		Parent = st.layer,
	})
	Gui.new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = halo,
	})
	local core: Frame = Gui.new("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = DARK,
		BorderSizePixel = 0,
		Rotation = rotation,
		Visible = false,
		ZIndex = 2,
		Parent = st.layer,
	})
	local seg: Segment = {
		core = core,
		halo = halo,
		a = la,
		b = lb,
		at = at,
		dur = math.max(dur, 0.01),
		width = width,
		phase = rng:NextNumber(0, 6.28),
		done = false,
	}
	table.insert(st.segments, seg)
	return seg
end

--- Halter und Zustand anlegen. shell = Teile der Schale (bei identischer Lage des Modells), rect = Bereich der
--- Schale im Bild (Anteile der Box), seamY = Höhe der Bruchkante.
function EggCracks.attach(egg: any, layer: Frame, camera: Camera, shell: { BasePart }, rect: { x0: number, y0: number, w: number, h: number }, seamY: number)
	local boxes: { Box } = {}
	local xLo, xHi, yLo, yHi = math.huge, -math.huge, math.huge, -math.huge
	for _, part in shell do
		local cf, size = part.CFrame, part.Size
		local hx = (math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z) / 2
		local hy = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
		local hz = (math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z) / 2
		local p = cf.Position
		table.insert(boxes, { x = p.X, y = p.Y, hx = hx, hy = hy, z = p.Z - hz })
		xLo, xHi = math.min(xLo, p.X - hx), math.max(xHi, p.X + hx)
		yLo, yHi = math.min(yLo, p.Y - hy), math.max(yHi, p.Y + hy)
	end
	local st: State = {
		layer = layer,
		camera = camera,
		boxes = boxes,
		rect = rect,
		aspect = rect.h / math.max(rect.w, 0.001),
		seam = math.clamp(seamY, yLo, yHi),
		width = math.max(xHi - xLo, 0.1),
		height = math.max(yHi - yLo, 0.1),
		segments = {},
		verts = {},
		heat = 0,
		flare = 0,
		color = EggCracks.NEUTRAL,
		colorFrom = EggCracks.NEUTRAL,
		colorTo = EggCracks.NEUTRAL,
		colorT = 1,
		colorDur = 1,
		rainbow = false,
	}
	egg.crack = st
	-- Licht in den Rissen: Wärme, Flackern, Farbwechsel (läuft, bis das Ei zerspringt)
	local time = 0
	Fx.addUpdater(function(dt: number, sdt: number): boolean
		if layer.Parent == nil then
			return false
		end
		time += sdt
		if st.colorT < 1 then
			st.colorT = math.min(st.colorT + dt / st.colorDur, 1)
			st.color = st.colorFrom:Lerp(st.colorTo, st.colorT)
		end
		st.flare = math.max(st.flare - dt * 2.2, 0)
		local heat = math.clamp(st.heat + st.flare, 0, 1)
		for _, seg in st.segments do
			local c = if st.rainbow then Color3.fromHSV((time * 0.45 + seg.phase / 6.28) % 1, 0.65, 1) else st.color
			seg.core.BackgroundColor3 = DARK:Lerp(Gui.lighten(c, 0.6), heat)
			seg.halo.BackgroundColor3 = c
			local flicker = math.sin(time * 9 + seg.phase) * 0.09 + math.sin(time * 23 + seg.phase * 2) * 0.05
			seg.halo.BackgroundTransparency = math.clamp(1 - heat * (0.92 + flicker), 0, 1)
		end
		return true
	end)
end

--- Zufälliger Punkt auf der Vorderseite der Schale, möglichst weit weg von den bisherigen Rissen.
local function freePoint(st: State): Vector2
	local best, bestScore = Vector2.new(0, st.seam), -1
	for _ = 1, 10 do
		local p = Vector2.new(rng:NextNumber(-0.3, 0.3) * st.width, st.seam + rng:NextNumber(-0.3, 0.3) * st.height)
		if frontAt(st, p.X, p.Y) then
			local score = math.huge
			for _, v in st.verts do
				score = math.min(score, (v - p).Magnitude)
			end
			if score > bestScore then
				best, bestScore = p, score
			end
		end
	end
	return best
end

--- Zickzack-Weg ab `start` in Richtung `heading` (Bogenmass), bleibt auf der Schale.
local function walk(st: State, start: Vector2, heading: number, steps: number, stepLength: number): { Vector2 }
	local points = { start }
	local p = start
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	for _ = 1, steps do
		local found: Vector2? = nil
		for try = 1, 4 do
			local angle = heading + side * rng:NextNumber(0.3, 1.0) * (if try > 2 then -1 else 1)
			local q = p + Vector2.new(math.cos(angle), math.sin(angle)) * stepLength * rng:NextNumber(0.55, 1.4)
			if frontAt(st, q.X, q.Y) then
				found = q
				break
			end
		end
		if found == nil then
			break
		end
		table.insert(points, found)
		p = found
		side = -side
		heading += rng:NextNumber(-0.3, 0.3)
	end
	return points
end

type Path = { points: { Vector2 }, parent: number?, vertex: number?, thick: number }

--[[
	Lässt einen Riss wachsen (läuft im Hintergrund, Zeit der Effekte: Zeitlupe und Hitstop wirken mit).
	kind "hair"   kurzer Haarriss an einer freien Stelle
	     "branch" längerer Riss mit Ästen, meist von einem bestehenden Riss aus
	     "seam"   Riss rund um die Bruchkante (dort springt das Ei auf)
	onSpurt(force 0..1, x, y, z) kommt bei jedem Schub (Knacken, Ruck, Krümel). Rückgabe: Dauer in Sekunden.
]]
function EggCracks.grow(egg: any, kind: string, seconds: number, onSpurt: ((force: number, x: number, y: number, z: number) -> ())?): number
	local st = stateOf(egg)
	if st == nil or #st.segments >= MAX_SEGMENTS then
		return 0
	end
	local step = st.height * 0.075
	local paths: { Path } = {}
	if kind == "seam" then
		local start = Vector2.new(rng:NextNumber(-0.22, 0.22) * st.width, st.seam)
		if not frontAt(st, start.X, start.Y) then
			start = Vector2.new(0, st.seam)
		end
		for _, direction in { -1, 1 } do
			local points = { start }
			local x = start.X
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			for _ = 1, 24 do
				x += direction * step * rng:NextNumber(0.75, 1.45)
				local y = st.seam + side * rng:NextNumber(0.012, 0.05) * st.height
				if not frontAt(st, x, y) then
					break
				end
				table.insert(points, Vector2.new(x, y))
				side = -side
			end
			table.insert(paths, { points = points, thick = 1.25 })
		end
	else
		local long = kind == "branch"
		local start: Vector2
		if long and #st.verts > 0 and rng:NextNumber() < 0.65 then
			start = st.verts[rng:NextInteger(1, #st.verts)]
		else
			start = freePoint(st)
		end
		local main = walk(st, start, rng:NextNumber(0, math.pi * 2), if long then rng:NextInteger(5, 8) else rng:NextInteger(3, 5), step)
		table.insert(paths, { points = main, thick = 1 })
		local twigs = if long then rng:NextInteger(1, 2) else rng:NextInteger(0, 1)
		for _ = 1, twigs do
			if #main >= 3 then
				local vertex = rng:NextInteger(2, #main - 1)
				local along = main[vertex + 1] - main[vertex]
				local heading = math.atan2(along.Y, along.X) + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.9, 1.6)
				local twig = walk(st, main[vertex], heading, rng:NextInteger(2, 3), step * 0.8)
				table.insert(paths, { points = twig, parent = 1, vertex = vertex, thick = 0.6 })
			end
		end
	end

	-- Zeitplan: Linien wachsen nacheinander, ab und zu stockt der Riss kurz (Schub)
	local total = math.max(seconds, 0.05)
	local reach: { { number } } = {} -- je Weg: Zeitpunkt (Anteil), an dem jeder Punkt erreicht ist
	local spurts: { { number } } = {}
	local created: { Segment } = {}
	for index, path in paths do
		local points = path.points
		local count = #points - 1
		if count < 1 then
			reach[index] = { 0 }
			continue
		end
		local startAt = 0
		if path.parent and path.vertex and reach[path.parent] then
			startAt = (reach[path.parent][path.vertex] or 0) + 0.04
		end
		-- rohe Dauern (Länge) und Pausen, danach auf die verfügbare Zeit skaliert
		local raw: { number } = {}
		local pause: { number } = {}
		local sum = 0
		for i = 1, count do
			raw[i] = (points[i + 1] - points[i]).Magnitude
			pause[i] = if i > 1 and rng:NextNumber() < 0.4 then step * rng:NextNumber(0.8, 2.6) else 0
			sum += raw[i] + pause[i]
		end
		local scale = (1 - startAt) / math.max(sum, 0.001)
		local t = startAt
		local times = { t }
		local first = points[1]
		table.insert(spurts, { t * total, if path.parent then 0.45 else 1, first.X, first.Y })
		for i = 1, count do
			if pause[i] > 0 then
				t += pause[i] * scale
				table.insert(spurts, { t * total, rng:NextNumber(0.3, 0.65), points[i].X, points[i].Y })
			end
			local dur = raw[i] * scale
			local width = 0.024 * path.thick * (1 - 0.55 * (i - 1) / count)
			if #st.segments < MAX_SEGMENTS then
				table.insert(created, newSegment(st, points[i], points[i + 1], t * total, dur * total, math.max(width, 0.008)))
			end
			t += dur
			times[i + 1] = t
			table.insert(st.verts, points[i + 1])
		end
		reach[index] = times
	end
	table.sort(spurts, function(a, b)
		return a[1] < b[1]
	end)

	local clock = 0
	local nextSpurt = 1
	local layer = st.layer
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if layer.Parent == nil then
			return false
		end
		clock += sdt
		while nextSpurt <= #spurts and spurts[nextSpurt][1] <= clock do
			local s = spurts[nextSpurt]
			nextSpurt += 1
			if onSpurt then
				task.spawn(onSpurt, s[2], s[3], s[4], frontAt(st, s[3], s[4]) or 0)
			end
		end
		local open = false
		for _, seg in created do
			if not seg.done then
				if clock >= seg.at then
					local alpha = math.min((clock - seg.at) / seg.dur, 1)
					draw(st, seg, alpha)
					seg.done = alpha >= 1
				end
				open = open or not seg.done
			end
		end
		return open or nextSpurt <= #spurts
	end)
	return total
end

function EggCracks.setHeat(egg: any, heat: number)
	local st = stateOf(egg)
	if st then
		st.heat = math.clamp(heat, 0, 1)
	end
end

function EggCracks.setColor(egg: any, c: Color3, seconds: number?)
	local st = stateOf(egg)
	if st == nil then
		return
	end
	st.colorFrom = st.color
	st.colorTo = c
	st.colorDur = math.max(seconds or 0.3, 0.01)
	st.colorT = 0
end

function EggCracks.flare(egg: any, amount: number)
	local st = stateOf(egg)
	if st then
		st.flare = math.max(st.flare, amount)
	end
end

function EggCracks.setRainbow(egg: any, on: boolean)
	local st = stateOf(egg)
	if st then
		st.rainbow = on
	end
end

return EggCracks
