--!strict
--[[
	TimeMachineController/Reise – Kamerafahrt beim Betreten der Zeitmaschine (19.12.2026, Wunsch des Nutzers: "richtig
	coole Animation ... wo die Zeit so zurückdreht ... und dann landet man plötzlich bei den Drachen").
	Nur Optik beim lokalen Spieler. Versetzen tut der Server (TimeMachineService.startTrip, Attribut Zeitreise).

	    Reise.play({ set = "Tempel", machine = Model?, setBoost = function(factor) })  -> true, wenn gespielt
	    Reise.active                                                                    -> läuft gerade
	    Reise.preload()                                                                 -> Netze vorladen
	    Reise.tunnel(parent, setId) -> (render(t) -> CFrame, fov)                       -> nur der Tunnel (auch im Edit)

	Ablauf (Sekunden, Zeiten in T): Maschine dreht rückwärts und saugt die Figur ein, Riesenuhr läuft rückwärts und
	zerspringt, Tunnel durch Eiszeit, Kreide, Jura, Trias mit Jahreszähler, Drache kommt entgegen (Kamera ins Maul),
	weisser Blitz, Anflug auf die Insel. Modelle: ReplicatedStorage.ZeitreiseModelle (Blender-Skript Zeitreise.py), fehlt
	etwas davon, läuft keine Kamerafahrt (nur der alte helle Übergang). Alles, was verstellt wird (Kamera, HUD,
	Steuerung, Licht), stellt die Aufräum-Liste am Ende und bei jedem Fehler wieder her. Läuft nur beim ersten Mal
	(Server prüft) und lässt sich nicht überspringen.
]]

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)

local Reise = { active = false }

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local STEP = "ZeitreiseKamera"
local ORIGIN = V3(0, 9000, 0)
local PIECE = 40 -- Länge eines Tunnelstücks
local PIECES = 10

--- Zeitpunkte
local T = { dive = 1.9, burst = 3.3, dragon = 7.0, mouth = 8.6, arrive = 3.6 }
local ERA_START, ERA_LEN = 3.4, 0.9

--- Hülle, p1 (dunkel) .. p5 (hell)
local COLORS: { [string]: { string } } = {
	Start = { "0A1233", "10204F", "1C49A8", "2F86F0", "69C8FF", "E6FAFF" },
	Eiszeit = { "0B2440", "143A66", "2C7CC4", "58B8F0", "A6E4FF", "FFFFFF" },
	Kreide = { "1F0A33", "3A1160", "8A1FA8", "E0459A", "FF9A5C", "FFE9C2" },
	Jura = { "06240F", "0C3D1C", "16803A", "3CC45A", "A4F07A", "F4FFD8" },
	Trias = { "2E0E06", "571D0A", "B4481A", "F08A2C", "FFC766", "FFF4D0" },
	Tempel = { "04282E", "06404A", "0C7680", "17ABA9", "8FE6DC", "E8FFFA" },
	Kristall = { "1A0840", "280E60", "9434E0", "DE6CF2", "FFB0F6", "FFF0FF" },
	Feuer = { "240404", "4A0A06", "E8480C", "FF9320", "FFD060", "FFF6D0" },
	Eis = { "081C48", "0E3578", "2A8EE0", "66C4F8", "B8EAFF", "FFFFFF" },
}
local COLOR_KEYS = { ["0A1233"] = 1, ["10204F"] = 2, ["1C49A8"] = 3, ["16306E"] = 3, ["2F86F0"] = 4, ["69C8FF"] = 5, E6FAFF = 6 }
--- Drachenhaut mittel/dunkel/hell, Flughaut dunkel/hell, Metall, Runen/hell (wie MapService.Upscale.LobbyStil)
local DRAGON: { [string]: { [string]: string } } = {
	Tempel = { ["5B7FD6"] = "EBAA30", ["3B57A6"] = "B4731A", ["8FB2F5"] = "FFDB7C", B3202C = "0F7C95", D63A42 = "22B5AA", E8A936 = "FFC531", ["3FC9FF"] = "1FD9CE", C9F3FF = "D2FFFA" },
	Kristall = { ["5B7FD6"] = "9468EA", ["3B57A6"] = "5B38AE", ["8FB2F5"] = "CDB2FF", B3202C = "7A2FB8", D63A42 = "C04FE0", E8A936 = "FFC75A", ["3FC9FF"] = "E048C8", C9F3FF = "FFB8F0" },
	Feuer = { ["5B7FD6"] = "C4402A", ["3B57A6"] = "6E1E1C", ["8FB2F5"] = "FF8A4A", B3202C = "8E1A1A", D63A42 = "D8391F", E8A936 = "FF9A3C", ["3FC9FF"] = "FF6A1A", C9F3FF = "FFD98A" },
	Eis = { ["5B7FD6"] = "86C8F0", ["3B57A6"] = "4786C4", ["8FB2F5"] = "E2F8FF", B3202C = "2C5CA8", D63A42 = "57A4EA", E8A936 = "F2B84A", ["3FC9FF"] = "2AAEEA", C9F3FF = "B8EAFF" },
}
--- Was je Zeitalter vorbeifliegt: Modell in ZeitreiseModelle, Zielgrösse (längste Seite), Seite
local RELICS: { [string]: { any } } = {
	Eiszeit = { "EiszeitMammutStatue", 17, -1 }, Kreide = { "KreideSkelett", 34, 1 },
	Jura = { "JuraKopf", 18, -1 }, Trias = { "TriasStatue", 18, 1 },
}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local function ease(x: number): number -- weich an beiden Enden
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function span(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

function Reise.library(): Instance?
	local lib = ReplicatedStorage:FindFirstChild(Cfg.trip.models)
	if lib == nil then
		return nil
	end
	for _, name in Cfg.trip.needs do
		if lib:FindFirstChild(name) == nil then
			return nil
		end
	end
	return lib
end

local preloaded = false
function Reise.preload()
	local lib = Reise.library()
	if preloaded or lib == nil then
		return
	end
	preloaded = true
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ lib :: Instance })
		end)
	end)
end

---------------------------------------------------------------------------
-- Weg der Kamera im Tunnel: Geschwindigkeit je Zeitpunkt, aufsummiert
---------------------------------------------------------------------------

local SPEED = { { T.dive, 60 }, { 3.1, 120 }, { 3.6, 340 }, { 6.9, 340 }, { 7.3, 110 }, { T.mouth, 120 } }
local DT = 1 / 120
local path: { number } = { 0 }
do
	local s = 0
	for i = 1, math.ceil((T.mouth + 0.5 - T.dive) / DT) do
		local t = T.dive + i * DT
		local v = SPEED[#SPEED][2]
		for j = 1, #SPEED - 1 do
			local a, b = SPEED[j], SPEED[j + 1]
			if t >= a[1] and t < b[1] then
				v = a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
				break
			end
		end
		s += v * DT
		path[i + 1] = s
	end
end
local function travelled(t: number): number
	local x = math.clamp((t - T.dive) / DT, 0, #path - 1.001)
	local i = math.floor(x)
	return path[i + 1] + (path[i + 2] - path[i + 1]) * (x - i)
end

local function copyOf(lib: Instance, name: string, parent: Instance, tint: ((BasePart) -> Color3?)?): Model?
	local source = lib:FindFirstChild(name)
	if source == nil or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			local color = tint and tint(p)
			if color then
				p.Color = color
			end
		end
	end
	-- weit weg parken: die Vorlagen liegen am Weltnullpunkt, dort steht die Zeitmaschine der Trias
	model:PivotTo(CF(ORIGIN + V3(0, 0, 600)))
	model.Parent = parent
	return model
end

--- Drache mit schlagenden Flügeln: move(cf, flap) setzt ihn (Vorderseite -Z).
local function buildDragon(lib: Instance, parent: Instance, setId: string, scale: number): (CFrame, number) -> ()
	local look = DRAGON[setId] or DRAGON.Tempel
	local model = copyOf(lib, "FlugDrache", parent, function(p)
		local key = p:GetAttribute("Farbe") :: string?
		local isSkin = string.find(p.Name, "Haut") ~= nil
		if key == nil or (key == "D63A42" and not isSkin) then
			return nil -- Zunge bleibt rot
		end
		return look[key] and hex(look[key])
	end) :: Model
	model.Name = "Drache"
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	local pivot = model:GetPivot()
	local parts: { BasePart }, rest: { CFrame }, side: { number }, out: { CFrame } = {}, {}, {}, {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(rest, pivot:ToObjectSpace(p.CFrame))
			table.insert(side, if string.find(p.Name, "^FluegelL") then -1 elseif string.find(p.Name, "^FluegelR") then 1 else 0)
			table.insert(out, p.CFrame)
		end
	end
	local shoulder = V3(1.9, 1.0, -2.2) * scale
	return function(cf: CFrame, flap: number)
		for i in parts do
			local s = side[i]
			if s == 0 then
				out[i] = cf * rest[i]
			else
				local joint = CF(shoulder.X * s, shoulder.Y, shoulder.Z)
				out[i] = cf * joint * ANG(0, 0, flap * s) * joint:Inverse() * rest[i]
			end
		end
		Workspace:BulkMoveTo(parts, out, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------------------
-- Tunnel
---------------------------------------------------------------------------

function Reise.eraAt(t: number): (string, number)
	if t < ERA_START then
		return "Start", 0
	elseif t >= T.dragon then
		return "Drache", #Cfg.trip.eras + 1
	end
	local i = math.clamp(math.floor((t - ERA_START) / ERA_LEN) + 1, 1, #Cfg.trip.eras)
	return Cfg.trip.eras[i].id, i
end

function Reise.tunnel(parent: Instance, setId: string): (number) -> (CFrame, number)
	local lib = assert(Reise.library(), "ZeitreiseModelle fehlen")
	local base = CF(ORIGIN)
	local sDragon = travelled(T.dragon)
	--- Zeitalter an einer Stelle des Wegs
	local function eraOf(s: number): string
		if s >= sDragon then
			return setId
		end
		for i = #Cfg.trip.eras, 1, -1 do
			if s >= travelled(ERA_START + (i - 1) * ERA_LEN) then
				return Cfg.trip.eras[i].id
			end
		end
		return "Start"
	end

	type Piece = { model: Model, parts: { { part: BasePart, key: number } }, wheel: { BasePart }, offsets: { CFrame }, open: { BasePart }, index: number }
	local pieces: { Piece } = {}
	for i = 1, PIECES do
		local model = copyOf(lib, "ZeitTunnel", parent) :: Model
		local piece: Piece = { model = model, parts = {}, wheel = {}, offsets = {}, open = {}, index = -99 }
		local pivot = model:GetPivot()
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				local key = COLOR_KEYS[p:GetAttribute("Farbe") :: any]
				if key then
					table.insert(piece.parts, { part = p, key = key })
				end
				if p.Name == "Rad" or p.Name == "RadLicht" then
					table.insert(piece.wheel, p)
					table.insert(piece.offsets, pivot:ToObjectSpace(p.CFrame))
				end
				if p.Name ~= "Huelle" and p.Name ~= "Band" then
					table.insert(piece.open, p)
				end
			end
		end
		pieces[i] = piece
	end
	local function setPiece(piece: Piece, index: number)
		piece.index = index
		piece.model:PivotTo(base * CF(0, 0, -index * PIECE))
		local s = index * PIECE
		local palette = COLORS[eraOf(s)] or COLORS.Start
		-- beim Drachen dunkler, damit er sich abhebt
		local dim = if s > sDragon + 30 then 0.5 else 1
		for _, e in piece.parts do
			e.part.Color = Color3.new():Lerp(hex(palette[e.key]), dim)
		end
		-- Platz für die Flügel: ab dem Drachen nur noch Hülle und Bänder
		local wide = s > sDragon + 30
		for _, p in piece.open do
			p.Transparency = if wide then 1 else 0
		end
	end

	-- Licht am Ende
	local glow = Instance.new("Part")
	glow.Name = "TunnelEnde"
	glow.Shape = Enum.PartType.Cylinder
	glow.Anchored, glow.CanCollide, glow.CanTouch, glow.CanQuery, glow.CastShadow = true, false, false, false, false
	glow.Material = Enum.Material.Neon
	glow.Size = V3(1, 64, 64)
	glow.Position = ORIGIN + V3(0, 0, 600)
	glow.Parent = parent
	local lamp = Instance.new("Part")
	lamp.Name = "Lampe"
	lamp.Anchored, lamp.CanCollide, lamp.CanTouch, lamp.CanQuery, lamp.Transparency = true, false, false, false, 1
	lamp.Size = V3(1, 1, 1)
	lamp.Position = ORIGIN + V3(0, 0, 600)
	lamp.Parent = parent
	local bulb = Instance.new("PointLight")
	bulb.Range, bulb.Brightness, bulb.Shadows = 60, 0.7, false
	bulb.Parent = lamp

	-- Riesenuhr
	local clock = copyOf(lib, "ZeitUhr", parent) :: Model
	local clockPivot = clock:GetPivot()
	local clockS = travelled(T.burst) + 13
	local clockFrame = base * CF(0, 0, -clockS) * ANG(0, pi, 0)
	local wedges: { { part: BasePart, rest: CFrame, k: number } } = {}
	local hands: { { part: BasePart, rest: CFrame, rate: number } } = {}
	for _, p in clock:GetDescendants() do
		if p:IsA("BasePart") then
			local key = COLOR_KEYS[p:GetAttribute("Farbe") :: any]
			if key then
				p.Color = hex(if key == 3 then "16306E" else COLORS.Start[key])
			end
			local rest = clockPivot:ToObjectSpace(p.CFrame)
			local letter = string.match(p.Name, "^S([A-F])$")
			if letter then
				table.insert(wedges, { part = p, rest = rest, k = string.byte(letter) - 65 })
			else
				table.insert(hands, { part = p, rest = rest, rate = if p.Name == "Stunde" then 1 / 5 else 1 })
			end
			p.CFrame = clockFrame * rest
		end
	end

	-- Zeugen der Zeitalter
	local relics: { { model: Model, pass: number, side: number, half: number } } = {}
	for i, era in Cfg.trip.eras do
		local info = RELICS[era.id]
		local model = info and copyOf(lib, info[1], parent)
		if model then
			local _, size = model:GetBoundingBox()
			model:ScaleTo(model:GetScale() * info[2] / math.max(size.X, size.Y, size.Z))
			local _, small = model:GetBoundingBox()
			table.insert(relics, { model = model, pass = ERA_START + (i - 1) * ERA_LEN + 0.78, side = info[3], half = small.Y / 2 })
			model:PivotTo(base * CF(0, 0, 400))
		end
	end

	-- Drache
	local moveDragon = buildDragon(lib, parent, setId, 1)
	moveDragon(base * CF(0, 0, 600), 0)
	--- Abstand Kamera–Drache: rast heran, schwebt brüllend vor der Kamera, schnappt zu (13.2 = Kamera im Rachen)
	local function gapAt(t: number): number
		local come = 1 - (1 - span(t, T.dragon, T.dragon + 0.65)) ^ 3
		local snap = span(t, T.mouth - 0.42, T.mouth) ^ 2
		local hover = 320 + (44 - 320) * come - 5 * span(t, T.dragon + 0.65, T.mouth - 0.42)
		return hover + (13.2 - hover) * snap
	end

	local lastT = -1
	return function(t: number): (CFrame, number)
		local s = travelled(t)
		local calm = 1 - ease(span(t, T.dragon - 0.2, T.mouth - 0.5))
		local roll = -(math.min(t, T.dragon) - T.dive) * 0.42
		roll += (math.round(roll / (2 * pi)) * 2 * pi - roll) * (1 - calm)
		local first = math.floor((s - 22) / PIECE)
		for i = 0, PIECES - 1 do
			local index = first + i
			local piece = pieces[index % PIECES + 1]
			if piece.index ~= index then
				setPiece(piece, index)
			end
		end
		-- Zahnräder drehen rückwärts, abwechselnd schnell
		for _, piece in pieces do
			local cfs = table.create(#piece.wheel)
			local turn = base * CF(0, 0, -piece.index * PIECE) * ANG(0, 0, t * (if piece.index % 2 == 0 then 1.5 else 2.4))
			for i, offset in piece.offsets do
				cfs[i] = turn * offset
			end
			Workspace:BulkMoveTo(piece.wheel, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local ahead = COLORS[eraOf(s + 60)] or COLORS.Start
		glow.Color = hex(ahead[if t > T.dragon - 0.5 then 4 else 6])
		glow.CFrame = base * CF(0, 0, -(first + PIECES - 0.6) * PIECE) * ANG(0, pi / 2, 0)
		lamp.CFrame = base * CF(0, 6, -s - 14)
		bulb.Color = hex(ahead[6])

		-- Uhr: Zeiger rasen rückwärts (gegen den Uhrzeigersinn), dann zerspringt sie
		if t < T.burst + 1.2 then
			local u = math.max(0, t - T.dive)
			local angle = u * 2.2 + u * u * u * 9
			for _, h in hands do
				local fly = math.max(0, t - T.burst)
				h.part.CFrame = clockFrame * CF(0, 0, -fly * 420) * ANG(fly * 9, fly * 7, 0) * ANG(0, 0, -angle * h.rate) * h.rest
			end
			if t > T.burst then
				local fly = t - T.burst
				for _, w in wedges do
					local a = rad(45 + 60 * w.k)
					local dir = V3(cos(a), sin(a), 0)
					-- in Uhr-Koordinaten: -Z zeigt zur Kamera, die Stücke fliegen voraus und nach aussen
					local shift = dir * (fly * 34) + V3(0, 0, fly * (250 + 25 * (w.k % 3)))
					local pin = dir * 9
					w.part.CFrame = clockFrame * CF(shift + pin) * ANG(fly * (3 + w.k % 3), fly * (2.4 - w.k % 2 * 5), fly * 2) * CF(-pin) * w.rest
				end
			elseif lastT > T.burst or lastT < 0 then
				for _, w in wedges do
					w.part.CFrame = clockFrame * w.rest
				end
			end
		elseif clock.Parent then
			clock:PivotTo(base * CF(0, 0, 900))
		end

		for _, r in relics do
			-- fliegt ein Stück mit (langsamer als die Kamera), sonst wäre es nach 0.2 s vorbei
			local left = r.pass - t
			local d = left * 75 + math.max(0, left) ^ 2 * 190
			if left < -0.45 then
				if r.model.Parent then
					r.model:PivotTo(base * CF(0, 0, 900))
				end
			elseif left < 0.95 then
				-- mit der Kamera gerollt: steht auf dem Bild immer aufrecht
				r.model:PivotTo(base * CF(0, 0, -s - d) * ANG(0, 0, roll) * CF(r.side * 9.5, 2.5 - r.half + 1.5 * sin(t * 2), 0) * ANG(0, pi - r.side * 0.45 + sin(t * 1.3) * 0.15, r.side * 0.12))
			end
		end

		if t >= T.dragon then
			local left = math.max(0, T.mouth - t)
			local sway = ease(left / 0.6)
			local at = V3(sin(t * 3.1) * 4 * sway, (3 + sin(t * 4.3) * 1.5) * sway - 1.5 * (1 - sway), -s - gapAt(t))
			moveDragon(base * CF(at) * ANG(0, pi, 0) * ANG(0, 0, sin(t * 3.1) * 0.25 * sway), sin(t * 11) * 0.5 + 0.1)
			-- Licht wandert vor den Drachen
			lamp.CFrame = base * CF(0, 10, -s - gapAt(t) + 26)
			bulb.Color, bulb.Brightness = Color3.new(1, 1, 1), 1.6
		end

		-- Kamera: leichte Schraube, Rütteln beim Durchbruch
		local shake = math.max(0, 1 - math.abs(t - T.burst - 0.12) / 0.4) * 1.1 + 0.12
		local wob = V3(math.noise(t * 14, 1.3) * shake * 1.6, math.noise(t * 14, 7.7) * shake * 1.6, 0)
		local drift = V3(sin(t * 1.7) * 2.4, cos(t * 1.3) * 1.8, 0) * calm
		lastT = t
		local kick = math.max(0, 1 - ((t - ERA_START) % ERA_LEN) / 0.35)
		local fov = 88 + (if t > ERA_START and t < T.dragon then kick * 14 else 0) - 16 * ease(span(t, T.dragon, T.mouth - 0.4))
		return base * CF(V3(0, 0, -s) + drift + wob) * ANG(sin(t * 1.1) * 0.03 * calm, -sin(t * 1.7) * 0.03 * calm, roll), fov
	end
end

---------------------------------------------------------------------------
-- Ankunft: Anflug über die Insel, Drache zieht vorbei
---------------------------------------------------------------------------

function Reise.setOrigin(setId: string): (Vector3?, string?)
	for _, set in Sky.sets do
		if set.id == setId then
			return Map.getAgeOrigin(set.age, false) + V3(0, set.height, 0), set.age
		end
	end
	return nil, nil
end

function Reise.arrival(parent: Instance, setId: string): (number, Vector3?) -> (CFrame, number)
	local lib = assert(Reise.library(), "ZeitreiseModelle fehlen")
	local origin = assert(Reise.setOrigin(setId))
	local moveDragon = buildDragon(lib, parent, setId, 1.7)
	local l = Cfg.landing
	local function flight(u: number): Vector3
		-- von rechts quer über den Platz vor der Kamera durch, dann hoch und über die Tribüne hinaus
		return origin + V3(105 - 235 * u, 58 - 26 * sin(u * 4) * (1 - u) + 50 * u * u, -20 - 40 * u - 60 * u * u)
	end
	return function(t: number, feet: Vector3?): (CFrame, number)
		local u = t / T.arrive
		local p, q = flight(u), flight(u + 0.02)
		moveDragon(CFrame.lookAt(p, q) * ANG(0, 0, -0.35 * sin(u * 3)), sin(t * 8) * 0.5)
		local stand = feet or origin + V3(l[1], l[2], l[3])
		local k = ease(math.clamp(u, 0, 1) ^ 1.5)
		local from, to = origin + V3(-34, 76, 49), stand + V3(0, 5.5, 14)
		local mid = origin + V3(-14, 36, 49) -- bleibt vor der Glaswand der Halle (z 55)
		local pos = from:Lerp(mid, k):Lerp(mid:Lerp(to, k), k)
		local look = (origin + V3(0, 30, -50)):Lerp(stand + V3(0, 2, -4), ease(k))
		return CFrame.lookAt(pos, look), 78 - 8 * k
	end
end

---------------------------------------------------------------------------
-- Bildschirm
---------------------------------------------------------------------------

local function yearsText(years: number): string
	if years >= 1e6 then
		return string.format(Cfg.trip.text.million, string.format("%.0f", years / 1e6))
	end
	local n = tostring(math.floor(years / 100) * 100)
	n = string.reverse((string.gsub(string.reverse(n), "(%d%d%d)", "%1'")))
	return string.format(Cfg.trip.text.years, (string.gsub(n, "^'", "")))
end

local function buildScreen(parent: Instance): any
	local screen = Instance.new("ScreenGui")
	screen.Name = "Zeitreise"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.DisplayOrder = 3600
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function frame(name: string, color: string, z: number): Frame
		local f = Instance.new("Frame")
		f.Name, f.BorderSizePixel, f.ZIndex = name, 0, z
		f.BackgroundColor3 = hex(color)
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = screen
		return f
	end
	local flash = frame("Blitz", "E0F8FF", 2)
	flash.BackgroundTransparency = 1
	local top, low = frame("Oben", "05070F", 4), frame("Unten", "05070F", 4)
	low.AnchorPoint, low.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
	local function label(name: string, y: number, h: number, max: number): (TextLabel, UIStroke)
		local l = Instance.new("TextLabel")
		l.Name, l.BackgroundTransparency, l.ZIndex = name, 1, 5
		l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, y), UDim2.fromScale(0.8, h)
		l.Font, l.TextScaled = Enum.Font.LuckiestGuy, true
		l.TextColor3, l.TextTransparency, l.Text = Color3.new(1, 1, 1), 1, ""
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = max
		limit.Parent = l
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color, stroke.Transparency = 4, hex("0A0F26"), 1
		stroke.Parent = l
		l.Parent = screen
		return l, stroke
	end
	local title, titleStroke = label("Titel", 0.72, 0.15, 96)
	local years, yearsStroke = label("Jahre", 0.815, 0.07, 44)
	screen.Parent = parent
	local ui: any = { screen = screen, flash = flash }
	function ui.bars(x: number)
		top.Size, low.Size = UDim2.fromScale(1, 0.09 * x), UDim2.fromScale(1, 0.09 * x)
	end
	function ui.text(a: string, b: string, alpha: number, color: Color3, pop: number)
		title.Text, years.Text = a, b
		title.TextColor3 = color
		title.TextTransparency, titleStroke.Transparency = 1 - alpha, 1 - alpha
		years.TextTransparency, yearsStroke.Transparency = 1 - alpha, 1 - alpha
		title.Size = UDim2.fromScale(0.8, 0.15 * (1 + 0.25 * pop))
	end
	return ui
end

--- Text und Farbblitze zu einem Zeitpunkt im Tunnel.
function Reise.paint(ui: any, t: number, setId: string)
	local id, i = Reise.eraAt(t)
	local eras = Cfg.trip.eras
	if i == 0 then
		ui.text(Cfg.trip.text.start, "", span(t, T.dive + 0.2, T.dive + 0.5) * (1 - span(t, T.burst - 0.1, T.burst)), hex("C9F3FF"), 0)
	elseif i <= #eras then
		local u = (t - ERA_START) - (i - 1) * ERA_LEN
		local before = if i > 1 then eras[i - 1].years else 100
		local k = ease(u / (ERA_LEN * 0.6))
		ui.text(eras[i].name, yearsText(math.exp(math.log(before) + (math.log(eras[i].years) - math.log(before)) * k) + 0.5), span(u, 0, 0.08), hex(COLORS[id][5]), math.max(0, 1 - u / 0.22))
	else
		local u = t - T.dragon
		ui.text(Cfg.trip.text.dragons, Cfg.trip.text.unknown, span(u, 0, 0.1) * (1 - span(t, T.mouth - 0.35, T.mouth - 0.1)), hex((COLORS[setId] or COLORS.Tempel)[5]), math.max(0, 1 - u / 0.22))
	end
	local blink = 0
	if t < T.dive + 0.35 then
		blink = 1 - span(t, T.dive, T.dive + 0.35)
	elseif i == 0 then
		blink = 0.55 * span(t, T.burst - 0.05, T.burst + 0.1)
	elseif t < T.dragon + 0.3 then
		blink = 0.55 * math.max(0, 1 - ((t - ERA_START) % ERA_LEN) / 0.22)
	end
	local white = span(t, T.mouth - 0.22, T.mouth)
	ui.flash.BackgroundColor3 = if white > 0 then Color3.new(1, 1, 1) else hex((COLORS[id] or COLORS[setId] or COLORS.Start)[6])
	ui.flash.BackgroundTransparency = 1 - math.max(blink, white)
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------

local function sound(key: string, volume: number, pitch: number)
	local controllers = script.Parent and script.Parent.Parent
	local module = controllers and controllers:FindFirstChild("SoundController")
	if module then
		pcall(function()
			(require(module) :: any).play(key, { volume = volume, pitch = pitch })
		end)
	end
end

--- { Zeit, Platz in Config/Sounds, Lautstärke, Tonhöhe }
local function cueList(): { { any } }
	local cues: { { any } } = {
		{ 0, "mythicRumble", 0.6, 1.1 }, { 0.15, "boostEnd", 0.9, 0.7 }, { 1.0, "whoosh", 0.9, 0.8 }, { 1.75, "super", 0.9, 1 },
		{ T.burst - 0.05, "eggImpact", 1, 1.1 }, { T.burst, "eggHatch", 1, 0.7 },
		{ T.dragon - 0.05, "epicThunder", 0.7, 1 }, { T.dragon + 0.25, "legendaryRoar", 1.2, 0.75 }, { T.mouth - 0.2, "whoosh", 1, 0.65 },
	}
	local t, gap = T.dive + 0.15, 0.26 -- Uhr tickt immer schneller
	while t < T.burst - 0.06 do
		table.insert(cues, { t, "timeTick", 0.9, 0.7 + (t - T.dive) * 0.5 })
		t += gap
		gap = math.max(0.06, gap * 0.84)
	end
	for i in Cfg.trip.eras do
		table.insert(cues, { ERA_START + (i - 1) * ERA_LEN - 0.08, "whoosh", 0.8, 1.15 - i * 0.07 })
	end
	table.sort(cues, function(a, b)
		return a[1] < b[1]
	end)
	return cues
end

function Reise.play(ctx: any): boolean
	local player = Players.LocalPlayer
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local gui = player:FindFirstChild("PlayerGui")
	local machine: Model? = ctx.machine
	if Reise.active or Reise.library() == nil or camera == nil or gui == nil or machine == nil or not (root and root:IsA("BasePart"))
		or humanoid == nil or humanoid.Health <= 0 or player:GetAttribute("InBattle") == true then
		return false
	end
	Reise.active = true
	local tidy: { () -> () } = {}
	local function later(fn: () -> ())
		table.insert(tidy, fn)
	end
	local done, aborted = false, false
	local ui: any

	local ok, err = xpcall(function()
		local world = Instance.new("Folder")
		world.Name = "ZeitreiseLokal"
		world.Parent = Workspace
		later(function()
			world:Destroy()
		end)
		ui = buildScreen(gui)

		-- Kamera
		local oldFov, startCF = camera.FieldOfView, camera.CFrame
		later(function()
			camera.FieldOfView = oldFov
			if camera.CameraType == Enum.CameraType.Scriptable and player:GetAttribute("InBattle") ~= true then
				camera.CameraType = Enum.CameraType.Custom
			end
		end)
		camera.CameraType = Enum.CameraType.Scriptable

		-- Steuerung
		local playerScripts = player:FindFirstChild("PlayerScripts")
		local module = playerScripts and playerScripts:FindFirstChild("PlayerModule")
		if module then
			local good, controls = pcall(function()
				return (require(module) :: any):GetControls()
			end)
			if good and controls then
				pcall(function()
					controls:Disable()
				end)
				humanoid:Move(Vector3.zero)
				later(function()
					if player:GetAttribute("InBattle") ~= true then
						pcall(function()
							controls:Enable()
						end)
					end
				end)
			end
		end

		-- HUD aus. Schaltet jemand einen Bildschirm währenddessen ein, bleibt er bis zum Ende dunkel.
		local hidden: { [ScreenGui]: boolean } = {}
		local conns: { RBXScriptConnection } = {}
		later(function()
			for _, c in conns do
				c:Disconnect()
			end
			for screen in hidden do
				if screen.Parent then
					screen.Enabled = true
				end
			end
		end)
		local function watch(screen: Instance)
			if not screen:IsA("ScreenGui") or screen == ui.screen or screen.Name == "DevConsole" or screen.Name == "BattleUI" then
				return
			end
			if screen.Enabled then
				hidden[screen] = true
				screen.Enabled = false
			end
			table.insert(conns, screen:GetPropertyChangedSignal("Enabled"):Connect(function()
				if screen.Enabled and not done then
					hidden[screen] = true
					screen.Enabled = false
				end
			end))
		end
		for _, screen in gui:GetChildren() do
			watch(screen)
		end
		table.insert(conns, gui.ChildAdded:Connect(watch))

		-- Abbruch
		table.insert(conns, humanoid.Died:Connect(function()
			aborted = true
		end))
		table.insert(conns, player.CharacterRemoving:Connect(function()
			aborted = true
		end))

		-- Figur: die echte ist unsichtbar, eine Kopie wird eingesaugt
		local shown: { [BasePart]: number } = {}
		later(function()
			for part in shown do
				if part.Parent then
					part.LocalTransparencyModifier = 0
				end
			end
		end)
		for _, d in (character :: Model):GetDescendants() do
			if d:IsA("BasePart") then
				shown[d] = d.LocalTransparencyModifier
			end
		end
		local function ghost(on: boolean)
			for part in shown do
				part.LocalTransparencyModifier = if on then 1 else 0
			end
		end
		local wasArchivable = (character :: Model).Archivable
		;(character :: Model).Archivable = true
		local double = (character :: Model):Clone()
		;(character :: Model).Archivable = wasArchivable
		if double then
			for _, d in double:GetDescendants() do
				if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
				elseif d:IsA("Humanoid") then
					d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
			end
			double.Name = "ZeitreiseFigur"
			double.Parent = world
		end

		local frame = machine:GetPivot()
		local from = root.CFrame
		local near = frame:PointToObjectSpace(from.Position)
		local side = if near.Z >= 0 then 1 else -1
		local mouth = V3(0, 8.6, side * 5)
		-- Blick auf die Maschine; steht etwas im Weg, rückt die Kamera davor
		local hub, eye = frame * V3(0, 13, 0), frame * V3(11, 10, side * 37)
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = { world, character :: Instance, machine :: Instance, ctx.portal or machine }
		local wall = Workspace:Raycast(hub, eye - hub, ray)
		if wall and wall.Distance > 16 then
			eye = hub + (eye - hub).Unit * (wall.Distance - 2)
		end
		local doubleScale = if double then double:GetScale() else 1
		local function suck(t: number)
			if double == nil or double.Parent == nil then
				return
			end
			local u = span(t, 0.1, 1.4)
			if u >= 1 then
				double:Destroy()
				return
			end
			local k = u ^ 2.1
			local swirl = (1 - k) * 2.2 * ease(u * 3)
			local a = u * u * 15
			local pos = near:Lerp(mouth, k) + V3(cos(a) * swirl, math.sin(a) * swirl + 3.2 * sin(u * pi), 0)
			double:ScaleTo(doubleScale * (1 - 0.88 * k))
			double:PivotTo(CF(frame * pos) * from.Rotation * ANG(-u * u * 7, u * u * 9, 0))
		end

		-- Licht im Tunnel ruhig halten, danach zurück
		local tuned: { { any } } = {}
		local function untune()
			for _, c in tuned do
				if c[1].Parent and c[1][c[2]] == c[4] then
					c[1][c[2]] = c[3]
				end
			end
			table.clear(tuned)
		end
		later(untune)
		local function tune(inst: Instance, key: string, value: any)
			local target: any = inst
			local prior = target[key]
			target[key] = value
			table.insert(tuned, { inst, key, prior, target[key] })
		end
		local function tuneAll()
			for _, e in Lighting:GetChildren() do
				if e:IsA("Atmosphere") then
					tune(e, "Density", 0)
				elseif e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then
					tune(e, "Enabled", false)
				elseif e:IsA("ColorGradingEffect") then
					tune(e, "TonemapperPreset", Enum.TonemapperPreset.Default) -- sonst brennen die Neonfarben aus
				end
			end
			tune(Lighting, "FogEnd", 100000)
			tune(Lighting, "Ambient", Color3.fromRGB(150, 150, 165))
			tune(Lighting, "OutdoorAmbient", Color3.fromRGB(150, 150, 165))
			tune(Lighting, "Brightness", 1.6)
		end
		local function keepTuned()
			for _, c in tuned do
				if c[1].Parent and c[1][c[2]] ~= c[4] then
					c[3] = c[1][c[2]] -- neuester Stand der Welt gilt nach der Reise
					c[1][c[2]] = c[4]
				end
			end
		end

		local renderTunnel = Reise.tunnel(world, ctx.set)
		local renderArrival: ((number, Vector3?) -> (CFrame, number))? = nil
		local boost = ctx.setBoost or function() end
		later(function()
			boost(1)
		end)
		local cues = cueList()
		local cue = 1
		local tripName: string = Cfg.attributes.trip
		local function landed(): boolean
			return player:GetAttribute(Cfg.attributes.world) == ctx.set
		end

		local start = os.clock()
		local arrivedAt: number? = nil
		local inTunnel = false
		local function draw()
			local now = os.clock()
			local t = now - start
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			-- Server hat die Reise abgebrochen (Kampf, Handel, Figur weg)
			if not landed() and t > 0.5 and player:GetAttribute(tripName) ~= ctx.set then
				aborted = true
				return
			end
			while arrivedAt == nil and cues[cue] and t >= cues[cue][1] do
				sound(cues[cue][2], cues[cue][3], cues[cue][4])
				cue += 1
			end
			if arrivedAt then
				local u = now - arrivedAt
				local feet = if root.Parent then root.Position - V3(0, 3, 0) else nil
				local cf, fov = (renderArrival :: any)(u, feet)
				camera.CFrame, camera.FieldOfView = cf, fov
				camera.Focus = CF(feet or cf.Position)
				ui.flash.BackgroundColor3 = Color3.new(1, 1, 1)
				ui.flash.BackgroundTransparency = span(u, 0, 0.55)
				ui.bars(1 - ease(span(u, T.arrive - 0.5, T.arrive)))
				ui.text(Cfg.trip.text.world, Cfg.trip.sets[ctx.set] or "", span(u, 0.3, 0.55) * (1 - span(u, T.arrive - 0.45, T.arrive - 0.1)), hex((COLORS[ctx.set] or COLORS.Tempel)[5]), math.max(0, 1 - math.max(0, u - 0.3) / 0.25))
				if u >= T.arrive then
					done = true
				end
				return
			end
			if t < T.dive then
				ghost(true)
				suck(t)
				boost(1 - 26 * (t / T.dive) ^ 2)
				ui.bars(ease(t / 0.5))
				local view = CFrame.lookAt(eye, hub)
				local a = startCF:Lerp(view, ease(t / 0.85))
				local k = span(t, 0.8, T.dive) ^ 2.6
				local goal = frame * CFrame.lookAt(V3(0, 8.6, side * 4), V3(0, 8.6, side * -30))
				local shake = k * 0.5
				camera.CFrame = a:Lerp(goal, k) * CF(math.noise(t * 17, 2) * shake, math.noise(t * 17, 5) * shake, 0) * ANG(0, 0, -1.4 * k)
				camera.Focus = CF(frame.Position)
				camera.FieldOfView = oldFov + (106 - oldFov) * k
				ui.flash.BackgroundTransparency = 1 - span(t, T.dive - 0.2, T.dive)
				return
			end
			if not inTunnel then
				inTunnel = true
				tuneAll()
			end
			keepTuned()
			-- Figur noch nicht drüben: Weiss halten, höchstens maxWait Sekunden
			if t >= T.mouth then
				ui.flash.BackgroundColor3 = Color3.new(1, 1, 1)
				ui.flash.BackgroundTransparency = 0
				if landed() then
					untune()
					ghost(false)
					for _, c in world:GetChildren() do
						c:Destroy()
					end
					renderArrival = Reise.arrival(world, ctx.set)
					arrivedAt = now
					sound("legendaryChoir", 0.8, 1)
				elseif t > T.mouth + Cfg.trip.maxWait then
					aborted = true
				end
				return
			end
			local cf, fov = renderTunnel(t)
			camera.CFrame, camera.FieldOfView, camera.Focus = cf, fov, cf
			Reise.paint(ui, t, ctx.set)
		end

		local problem: any = nil
		later(function()
			RunService:UnbindFromRenderStep(STEP)
		end)
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 3, function()
			if done or aborted or problem then
				return
			end
			local good, why = pcall(draw)
			if not good then
				problem = why
			end
		end)
		while not (done or aborted or problem) do
			RunService.Heartbeat:Wait()
		end
		if problem then
			error(problem, 0)
		end
	end, debug.traceback)

	done = true
	for i = #tidy, 1, -1 do
		local good, why = pcall(tidy[i])
		if not good then
			warn("[Zeitreise] Aufräumen: " .. tostring(why))
		end
	end
	if ui then
		-- kurzer Ausklang in Weiss, wenn abgebrochen
		for _, c in ui.screen:GetChildren() do
			if c ~= ui.flash then
				c:Destroy()
			end
		end
		if aborted or not ok then
			ui.flash.BackgroundTransparency = 0
		end
		local tween = TweenService:Create(ui.flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
		tween.Completed:Connect(function()
			ui.screen:Destroy()
		end)
		tween:Play()
	end
	Reise.active = false
	if not ok then
		warn("[Zeitreise] " .. tostring(err))
	end
	return true
end

--- Für Bilder im Edit-Modus.
Reise.times = T
Reise.buildScreen = buildScreen

return Reise
