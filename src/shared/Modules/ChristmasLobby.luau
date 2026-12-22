--!strict
--[[
	ChristmasLobby – Bauteile der Weihnachts-Lobby (21.12.2026, Wunsch des Nutzers). Nur Optik, keine Spiel-Logik.
	Entwurf (vom Nutzer abgenommen): docs/weihnachten/entwurf/C1_lobby.png. Der Baum folgt den eigenen Pixel-Tannen
	(Vorlage "Baum_Schnee"), nur grösser und mit einem Tor im Stamm.

	Gebaut wird beim Client (ChristmasLobbyController), nur in der Lobby, in der man gerade ist. Die Teile gibt es auf dem
	Server nie: nach dem Event verschwindet alles, sobald das Workspace-Attribut "ChristmasActive" weg ist.

	    ChristmasLobby.tree(parent, frame, phone)       -> { model, bulbs = { {Teile}, ... } }   frame = Mitte des Sockels
	    ChristmasLobby.present(parent, cf, size, farben) -> Geschenk mit Deckel (setOpen, height)
	    ChristmasLobby.drop(parent, golden)             -> fallendes Geschenk mit Fallschirm
	    ChristmasLobby.stand(parent, cf, prompt, phone) -> Weihnachts-Hütte (Zone "Christmas") mit { bulbs, movers }, an jeder Lage
	    ChristmasLobby.fir(parent, cf, scale, phone)    -> kleine Schnee-Tanne
	    ChristmasLobby.chain(parent, a, b, count, sag)  -> Lichterkette (Rückgabe: Lämpchen)
	    ChristmasLobby.gatePortal(phone)                -> rechteckiges Winter-Portal für das Tor im Stamm (Blender: baumportal.py)

	Zustand (nur Client): treeAt = Ort, an dem der Baum gerade steht ("age:Trias"), sonst nil. hide(true) räumt die Lobby
	kurz weg (Kamerafahrt der Zeitmaschine). showTree(false) nimmt nur den Baum und seine Lichterketten weg, solange ein
	gewähltes Portal auf dem Sockel steht. Alles setzt der ChristmasLobbyController.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local ChristmasLobby = {}

--- Ort des Baums (nur Client), siehe oben.
ChristmasLobby.treeAt = nil :: string?
ChristmasLobby.hide = function(_hidden: boolean) end
ChristmasLobby.showTree = function(_visible: boolean) end

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--- Schnee bewusst bläulich und nicht reinweiss (Wunsch des Nutzers: nichts Grelles).
local SNOW, SNOW2, SNOW_FLOOR = hex("D0DDEF"), hex("DEE8F6"), hex("B2C3DA")
local GREEN, GREEN_DARK, GREEN_ICE = hex("2A6B4D"), hex("1E5240"), hex("A9C6DB")
local BARK = { hex("6A4A34"), hex("523726"), hex("5E402C"), hex("75533B") }
local GOLD, RED = hex("F2B33A"), hex("D9333F")
local BAUBLES = { hex("E02A36"), hex("F0A01E"), hex("1660E0"), hex("C23CC0"), hex("F07010") }
local BULBS = { hex("FF3030"), hex("FFC21A"), hex("14CC48"), hex("2A8CFF"), hex("FF50E0") }

--- Farben der Geschenke: Papier, Band
ChristmasLobby.papers = {
	{ hex("D9333F"), hex("E6ECF5") }, { hex("2E9E57"), GOLD }, { hex("2F8FE0"), hex("E6ECF5") },
	{ GOLD, RED }, { hex("C94FC8"), hex("E6ECF5") },
}
ChristmasLobby.goldPaper = { hex("FFC531"), RED }

--[[
	Orte: "age:<Zeitalter>" (Dino-Lobby), "sky:<Zeitalter>" (Drachen-Insel), "sea:<Zeitalter>" (Unterwasserwelt).
	Lage der Weihnachts-Hütte je Art, lokal zur Platzmitte. 21.12.2026 (Wunsch des Nutzers): an der Arena-Wand links neben
	den Bestenlisten, Rücken zur Glaswand. Die Bänke dort nimmt der Client solange weg (clearSite), nach dem Event sind
	sie wieder da.
	Neue Welt: Eintrag hier und in WORLDS, dann stehen dort Hütte und Geschenke von selbst.
	Server (ChristmasDropService) und Client lesen dieselbe Tabelle.
]]
ChristmasLobby.standAt = {
	age = { x = -34, z = 49.5, lookX = -34, lookZ = 0 },
	sky = { x = -34, z = 49, lookX = -34, lookZ = 0 },
	sea = { x = -34, z = 49, lookX = -34, lookZ = 0 },
} :: { [string]: { x: number, z: number, lookX: number, lookZ: number } }
ChristmasLobby.standRadius = 16

local WORLDS = { sky = "SkyWorld", sea = "SeaWorld" }

function ChristmasLobby.kind(key: string): string
	return string.match(key, "^(%a+):") or ""
end

--- Mitte des Platzes auf Bodenhöhe oder nil (Ort gibt es nicht).
function ChristmasLobby.origin(key: string): Vector3?
	local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local kind, age = string.match(key, "^(%a+):(.+)$")
	if kind == "age" then
		return (require(config:WaitForChild("Map") :: ModuleScript) :: any).getAgeOrigin(age)
	end
	local name = if kind then WORLDS[kind] else nil
	local module = if name then config:WaitForChild("MapLook"):FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local world = require(module :: ModuleScript) :: any
	local root = Workspace:FindFirstChild(world.folderName)
	for _, set in world.sets do
		local folder = if set.age == age and root then root:FindFirstChild(set.id) else nil
		local origin = if folder then folder:GetAttribute("Origin") else nil
		if typeof(origin) == "Vector3" then
			return origin
		end
	end
	return nil
end

--- Ordner "Lobby" dieses Orts (Dino-Karte, Insel oder Meeres-Zone) oder nil.
local function lobbyFolder(key: string): Instance?
	local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local kind, age = string.match(key, "^(%a+):(.+)$")
	local place: Instance? = nil
	if kind == "age" then
		local map = Workspace:FindFirstChild((require(config:WaitForChild("Map") :: ModuleScript) :: any).folderName)
		place = if map then map:FindFirstChild(age :: string) else nil
	elseif kind and WORLDS[kind] then
		local module = config:WaitForChild("MapLook"):FindFirstChild(WORLDS[kind])
		if module then
			local world = require(module :: ModuleScript) :: any
			local root = Workspace:FindFirstChild(world.folderName)
			for _, set in world.sets do
				if set.age == age and root then
					place = root:FindFirstChild(set.id)
				end
			end
		end
	end
	return if place then place:FindFirstChild("Lobby") else nil
end

--- 22.12.2026 (Wunsch des Nutzers: "Paket und goldener Rand sind manchmal im Boden"): Schnee, Fliesen und Zierstreifen
--- liegen etwas über dem Platz, der Strahl des Servers sieht sie nicht (CanQuery aus). Rückgabe: so viel höher liegt hier
--- die sichtbare Oberfläche als `position` (0 bis 1.4). extra: Ordner der Weihnachts-Deko (Schnee). Die Liste der flachen
--- Teile entsteht nach und nach im Hintergrund; bis dahin gilt die Höhe des Schnees.
local flats: { [string]: { at: number, parts: { BasePart }?, busy: boolean } } = {}
function ChristmasLobby.floorLift(key: string, position: Vector3, radius: number, extra: Instance?): number
	local entry = flats[key]
	if entry == nil then
		entry = { at = -math.huge, parts = nil, busy = false }
		flats[key] = entry
	end
	local origin = ChristmasLobby.origin(key)
	if origin and not entry.busy and os.clock() - entry.at > 240 then
		entry.busy = true
		task.spawn(function()
			local list: { BasePart } = {}
			local count = 0
			for _, root in { lobbyFolder(key), extra } :: { Instance } do
				for _, p in root:GetDescendants() do
					count += 1
					if count % 1500 == 0 then
						task.wait()
					end
					if p:IsA("BasePart") and p.Transparency < 0.95 then
						local half = p.CFrame.RightVector:Abs() * p.Size.X / 2 + p.CFrame.UpVector:Abs() * p.Size.Y / 2 + p.CFrame.LookVector:Abs() * p.Size.Z / 2
						local top = p.Position.Y + half.Y - origin.Y
						if top > -1 and top < 2.5 and half.X > 0.4 and half.Z > 0.4 then
							table.insert(list, p)
						end
					end
				end
			end
			entry.parts, entry.at, entry.busy = list, os.clock(), false
		end)
	end
	local parts = entry.parts
	if parts == nil then
		return 0.2
	end
	local lift = 0
	for _, p in parts do
		local reach = p.Size.Magnitude / 2 + radius
		local dx, dz = p.Position.X - position.X, p.Position.Z - position.Z
		if dx * dx + dz * dz > reach * reach or p.Parent == nil then
			continue
		end
		local cf, half = p.CFrame, p.Size / 2
		local top = cf.Position.Y + math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z - position.Y
		if top <= lift or top > 1.4 then
			continue
		end
		for i = 0, 8 do
			local r = if i == 0 then 0 else radius
			local a = i * math.pi / 4
			local l = cf:PointToObjectSpace(V3(position.X + math.cos(a) * r, cf.Position.Y, position.Z + math.sin(a) * r))
			if math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z then
				lift = top
				break
			end
		end
	end
	return lift
end

--- Bänke am Standplatz der Hütte und Laternen direkt davor wegnehmen (nur hier beim Client). Gemerkt in `taken`
--- (Instanz -> alter Parent), restoreSite stellt alles zurück. Mehrfach aufrufbar. lobby: nur zum Prüfen.
function ChristmasLobby.clearSite(key: string, taken: { [Instance]: Instance }, lobby: Instance?): number
	local folder, at = lobby or lobbyFolder(key), ChristmasLobby.standFrame(key)
	if folder == nil or at == nil then
		return 0
	end
	local n = 0
	for _, d in folder:GetDescendants() do
		local name = d.Name
		local bench = name == "BankLang" or string.sub(name, 1, 5) == "Bench"
		local lamp = name == "Laterne" or name == "AnglerLaterne" or name == "DekoKollision" or string.sub(name, 1, 7) == "Lantern"
		if (bench or lamp) and d:IsA("PVInstance") and d:IsDescendantOf(folder) then
			local p = at:PointToObjectSpace(if d:IsA("Model") then d:GetBoundingBox().Position else d:GetPivot().Position)
			local hit = if bench then math.abs(p.X) < 30 and p.Z > -13 and p.Z < 8 else math.abs(p.X) < 14.5 and p.Z > -21 and p.Z < 8
			if hit then
				taken[d] = d.Parent :: Instance
				d.Parent = nil
				n += 1
			end
		end
	end
	return n
end

function ChristmasLobby.restoreSite(taken: { [Instance]: Instance })
	for d, parent in taken do
		-- Karte inzwischen abgebaut: Parent gesperrt, dann bleibt das Teil weg
		pcall(function()
			d.Parent = parent
		end)
	end
	table.clear(taken)
end

--- Lage der Hütte an diesem Ort (Boden, Vorderseite -Z) für ChristmasLobby.stand, oder nil.
function ChristmasLobby.standFrame(key: string): CFrame?
	local at, origin = ChristmasLobby.standAt[ChristmasLobby.kind(key)], ChristmasLobby.origin(key)
	if at == nil or origin == nil then
		return nil
	end
	return CFrame.lookAt(origin + V3(at.x, 0, at.z), origin + V3(at.lookX, 0, at.lookZ))
end

--- Tannen: x, z, Grösse. Steht dort schon etwas, bleibt der Platz frei.
ChristmasLobby.firs = {
	{ -77, -28, 1.3 }, { 56, 27, 1.15 }, { -62, -33, 0.95 }, { 46, -36, 1.05 }, { -76, 14, 1.25 },
	{ -52, -12, 1.15 }, { 24, 40, 0.8 }, { 66, 38, 1.2 }, { -46, -48, 1 }, { 52, -50, 1 },
}

type Opts = { material: Enum.Material?, collide: boolean?, shadow: boolean?, transparency: number?, shape: Enum.PartType? }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, o: Opts?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = o ~= nil and o.collide == true
	p.CanTouch = false
	p.CanQuery = p.CanCollide
	p.CastShadow = o ~= nil and o.shadow == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = if o and o.material then o.material else SMOOTH
	p.Color = color
	p.Transparency = if o and o.transparency then o.transparency else 0
	if o and o.shape then
		p.Shape = o.shape
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end
ChristmasLobby.part = part

local function modelAt(parent: Instance?, name: string, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = cf
	m.Parent = parent
	return m
end

--- Liegende Scheibe (y = Dicke).
local function disc(parent: Instance, name: string, radius: number, thick: number, cf: CFrame, color: Color3, o: Opts?): Part
	local p = part(parent, name, V3(thick, radius * 2, radius * 2), cf * ANG(0, 0, math.pi / 2), color, o)
	p.Shape = Enum.PartType.Cylinder
	return p
end
ChristmasLobby.disc = disc

---------------------------------------------------------------------------
-- Christbaum
---------------------------------------------------------------------------

--- Masse in Studs ab der Sockelplatte. Tor: Öffnung 9.8 breit, 9.6 hoch (Auslöser des Servers: 10.8 breit, 10 tief).
local K, UP = 1.42, 3
local GATE = { half = 4.9, height = 9.6, depth = 6, centre = 4.75, radius = 4.6 }
ChristmasLobby.gate = GATE
ChristmasLobby.treeRadius = 11 * K
ChristmasLobby.treeHeight = 41.3 * K + UP

--- Schichten der Krone aus Baum_Schnee: Höhe, Quadrat, lange und kurze Seite des Kreuzes, Dicke, Art (G grün, S Schnee)
local LAYERS: { { any } } = {
	{ 7.1, 18.5, 22, 12.3, 2.3, "G" }, { 9.15, 15.8, 18.8, 10.5, 1.9, "S" }, { 11.15, 12.8, 15.2, 8.5, 2.2, "T" },
	{ 13.15, 16.1, 19.2, 10.8, 2.3, "G" }, { 15.15, 13.4, 16, 9, 1.9, "S" }, { 17, 10.4, 12.4, 6.9, 2, "T" },
	{ 18.65, 13.8, 16.4, 9.2, 2.3, "G" }, { 20.65, 11.1, 13.2, 7.4, 1.9, "S" }, { 22.4, 8.1, 9.6, 5.4, 1.8, "T" },
	{ 23.7, 11.4, 13.6, 7.6, 2.2, "G" }, { 25.65, 8.7, 10.4, 5.8, 1.9, "S" }, { 27.3, 0, 6.8, 4.1, 1.6, "T" },
	{ 28.15, 9.1, 10.8, 6, 2.2, "G" }, { 30.15, 0, 7.6, 4.6, 1.9, "S" },
	{ 32.1, 6.7, 8, 4.5, 2.2, "G" }, { 34.15, 0, 4.8, 2.9, 1.9, "S" },
	{ 35.7, 0, 5.6, 3.4, 2.2, "G" }, { 37.65, 0, 2.6, 1.5, 1.9, "S" },
}
--- einzelne Würfel (Akzente): x, y, z, Art (D dunkelgrün, I vereist)
local CUBES: { { any } } = {
	{ 7.2, 5.6, 4.7, "D" }, { -5.6, 5.6, 6.5, "I" }, { -6.1, 5.6, -6, "D" }, { 6.4, 5.6, -5.7, "I" },
	{ 5.9, 11.5, 4.6, "D" }, { -5.4, 11.5, 5.2, "I" }, { -4.6, 11.5, -5.9, "D" }, { 5.2, 11.5, -5.4, "I" },
	{ 4.6, 17, 4.5, "D" }, { -4.8, 17, 4.2, "I" }, { -4.2, 17, -4.8, "D" }, { 3.9, 17, -5.1, "I" },
	{ 4.2, 22, 3.2, "D" }, { -3, 22, 4.3, "I" }, { -3.2, 22, -4.2, "D" }, { 3.7, 22, -3.8, "I" },
}
--- Pixel-Stern, Zeilen von oben: { Anfang, Länge }
local STAR: { { { number } } } = {
	{ { 3, 1 } }, { { 2, 3 } }, { { 0, 7 } }, { { 1, 5 } }, { { 2, 3 } }, { { 1, 2 }, { 4, 2 } }, { { 1, 1 }, { 5, 1 } },
}

--- Schleife: zwei Schlaufen und Knoten.
local function bow(parent: Instance, cf: CFrame, size: number, color: Color3)
	for _, s in { -1, 1 } do
		part(parent, "Schleife", V3(size, size * 0.62, size * 0.34), cf * CF(s * size * 0.62, size * 0.12, 0) * ANG(0, 0, s * 0.42), color)
		part(parent, "Schleife", V3(size * 0.34, size * 0.9, size * 0.24), cf * CF(s * size * 0.38, -size * 0.5, 0) * ANG(0, 0, s * 0.4), color)
	end
	part(parent, "Schleife", V3(size * 0.5, size * 0.5, size * 0.46), cf, color:Lerp(Color3.new(), 0.15))
end

--- Rand einer Schicht (Quadrat plus Kreuz) in Richtung `a`.
local function rim(layer: { any }, a: number): number
	local c, s = math.max(math.abs(math.cos(a)), 1e-6), math.max(math.abs(math.sin(a)), 1e-6)
	local best = 0
	for _, h in { { layer[2], layer[2] }, { layer[3], layer[4] }, { layer[4], layer[3] } } do
		best = math.max(best, math.min(h[1] / 2 / c, h[2] / 2 / s))
	end
	return best * K
end

function ChristmasLobby.tree(parent: Instance, frame: CFrame, phone: boolean): any
	local tree = modelAt(nil, "Weihnachtsbaum", frame)
	local rng = Random.new(12)

	-- Stamm mit Tor. Kollision nur links und rechts, der Durchgang bleibt frei.
	local mid = GATE.half + 1.7
	for _, s in { -1, 1 } do
		part(tree, "Stamm", V3(3.4, GATE.height + 2.6, GATE.depth), frame * CF(s * mid, (GATE.height + 2.6) / 2, 0), BARK[1], { collide = true, shadow = true })
		for q = 0, 3 do
			part(tree, "Rinde", V3(3.3, 1.9, GATE.depth + 0.5), frame * CF(s * (mid + 0.25 + (q % 2) * 0.35), 1.4 + q * 2.8, (q % 3 - 1) * 0.3), BARK[q + 1])
		end
		for _, z in { -2.4, 2.4 } do
			part(tree, "Wurzel", V3(2.8, 1.5, 2.6), frame * CF(s * (mid + 1.9), 0.75, z), BARK[2])
		end
	end
	part(tree, "Stamm", V3(mid * 2 + 3.4, 2.8, GATE.depth), frame * CF(0, GATE.height + 1.4, 0), BARK[3], { shadow = true })
	part(tree, "Stamm", V3(3.7, 34, 3.7), frame * CF(0, 28, 0), BARK[1])
	-- goldener Rahmen und Schleife auf beiden Seiten
	for _, z in { -1, 1 } do
		local face = frame * CF(0, 0, z * (GATE.depth / 2 + 0.35))
		for _, s in { -1, 1 } do
			part(tree, "Rahmen", V3(0.7, GATE.height, 0.7), face * CF(s * (GATE.half + 0.15), GATE.height / 2, 0), GOLD, { material = Enum.Material.Metal })
		end
		part(tree, "Rahmen", V3(GATE.half * 2 + 1, 0.7, 0.7), face * CF(0, GATE.height + 0.2, 0), GOLD, { material = Enum.Material.Metal })
		bow(tree, face * CF(0, GATE.height + 0.6, z * 0.5) * ANG(0, if z < 0 then 0 else math.pi, 0), 1.9, RED)
	end

	-- Krone
	for i, l in LAYERS do
		local color = if l[6] == "G" then GREEN elseif l[6] == "S" then SNOW else SNOW2
		local at = frame * CF(0, l[1] * K + UP, 0)
		local o: Opts = { shadow = l[6] == "G" }
		if l[2] > 0 then
			part(tree, "Krone", V3(l[2], l[5], l[2]) * K, at, color, o)
		end
		part(tree, "Krone", V3(l[3], l[5] + 0.06, l[4]) * K, at, color, o)
		part(tree, "Krone", V3(l[4], l[5] + 0.1, l[3]) * K, at, color, o)
	end
	if not phone then
		for _, c in CUBES do
			part(tree, "Akzent", V3(1.8, 1.8, 1.8) * K, frame * CF(c[1] * K, c[2] * K + UP, c[3] * K), if c[4] == "D" then GREEN_DARK else GREEN_ICE)
		end
	end
	part(tree, "Krone", V3(1.6, 3.2, 1.6) * K, frame * CF(0, 39.6 * K + UP, 0), SNOW2)

	-- Lichterketten und Kugeln an den grünen Rändern
	local bulbs: { { BasePart } } = { {}, {}, {}, {}, {} }
	local index, n = 0, 0
	for _, l in LAYERS do
		if l[6] == "G" then
			index += 1
			local big = l[3] / 2 * K
			local count = math.max(6, math.floor(big * (if phone then 1 else 1.9)))
			for i = 0, count - 1 do
				local a = i / count * math.pi * 2 + index * 0.3
				local r = rim(l, a) + 0.1
				local at = frame * CF(math.cos(a) * r, l[1] * K + UP - 0.35 + 0.7 * math.abs(math.sin(i * math.pi / 3)), math.sin(a) * r) * ANG(0, -a, 0)
				n += 1
				if i % 3 == 1 then
					local s = 0.95 + 0.5 * big / 15
					part(tree, "Kugel", V3(s, s, s), at * CF(0.25, -1, 0), BAUBLES[(math.floor(i / 3) + index) % 5 + 1], { material = NEON })
				else
					local bulb = part(tree, "Licht", V3(0.7, 0.7, 0.7), at, BULBS[n % 5 + 1], { material = NEON })
					table.insert(bulbs[n % 5 + 1], bulb)
				end
			end
		end
	end

	-- Stern
	local cell = 0.95
	local top = 41.3 * K + UP + 6.2
	for row, runs in STAR do
		for _, run in runs do
			part(tree, "Stern", V3(run[2] * cell, cell + 0.02, 1.2), frame * CF((run[1] + run[2] / 2 - 3.5) * cell, top - row * cell, 0), hex("FFB31F"), { material = NEON })
		end
	end
	-- warmes Licht unter der Krone
	for _, z in { -1, 1 } do
		local lamp = part(tree, "Lampe", V3(1, 1, 1), frame * CF(0, 9, z * 10), GOLD, { transparency = 1 })
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = hex("FFD9A0"), 22, 0.7, false
		light.Parent = lamp
	end

	-- kleine Haufen Geschenke hinter und neben dem Stamm (vorn und hinten bleibt der Weg zum Tor frei)
	local spots = if phone then 4 else 8
	for i = 1, spots do
		local side = if i % 2 == 0 then 1 else -1
		local x = side * rng:NextNumber(9.6, 12.4)
		local z = rng:NextNumber(3.5, 9)
		if i > 4 then
			x, z = side * rng:NextNumber(8.6, 11), -rng:NextNumber(4.6, 6.4)
		end
		local paper = ChristmasLobby.papers[i % 5 + 1]
		ChristmasLobby.present(tree, frame * CF(x, 0.1, z) * ANG(0, rng:NextNumber(0, 1.5), 0), rng:NextNumber(1.3, 2.2), paper)
	end

	tree.Parent = parent
	return { model = tree, bulbs = bulbs }
end

---------------------------------------------------------------------------
-- Geschenke
---------------------------------------------------------------------------

--- cf = Mitte der Unterseite. Rückgabe: { model, height, setOpen(k) } mit k 0 (zu) .. 1 (Deckel offen).
function ChristmasLobby.present(parent: Instance, cf: CFrame, size: number, paper: { Color3 }): any
	local m = modelAt(nil, "Geschenk", cf)
	local h = size * 0.86
	local band = size * 0.2
	part(m, "Papier", V3(size, h, size), cf * CF(0, h / 2, 0), paper[1])
	part(m, "Band", V3(size + 0.06, h - 0.02, band), cf * CF(0, h / 2, 0), paper[2])
	part(m, "Band", V3(band, h - 0.02, size + 0.06), cf * CF(0, h / 2, 0), paper[2])
	local lid: { { part: BasePart, rest: CFrame } } = {}
	local hinge = CF(0, h, size / 2)
	local function lidPart(name: string, s: Vector3, at: CFrame, color: Color3)
		local p = part(m, name, s, cf * at, color)
		table.insert(lid, { part = p, rest = hinge:Inverse() * at })
	end
	local t = size * 0.2
	lidPart("Deckel", V3(size * 1.1, t, size * 1.1), CF(0, h + t / 2, 0), paper[1]:Lerp(Color3.new(1, 1, 1), 0.12))
	lidPart("Band", V3(size * 1.12, t + 0.04, band), CF(0, h + t / 2, 0), paper[2])
	lidPart("Band", V3(band, t + 0.04, size * 1.12), CF(0, h + t / 2, 0), paper[2])
	for _, s in { -1, 1 } do
		lidPart("Masche", V3(size * 0.36, size * 0.22, size * 0.16), CF(s * size * 0.17, h + t + size * 0.1, 0) * ANG(0, 0, s * 0.45), paper[2])
	end
	m.Parent = parent
	local inside: BasePart? = nil
	local function setOpen(k: number)
		local turn = cf * hinge * ANG(math.rad(118) * k, 0, 0)
		for _, l in lid do
			l.part.CFrame = turn * l.rest
		end
		if k > 0 and inside == nil then
			inside = part(m, "Innen", V3(size * 0.86, 0.05, size * 0.86), cf * CF(0, h + 0.02, 0), hex("3A2030"))
		elseif k <= 0 and inside then
			inside:Destroy()
			inside = nil
		end
	end
	return { model = m, height = h + t + size * 0.2, setOpen = setOpen, frame = cf }
end

local CHUTE = "WeihnachtsFallschirmModell"
--- Fallendes Geschenk. Drehpunkt = Mitte der Unterseite. Rückgabe: { model, chute = Model }.
function ChristmasLobby.drop(parent: Instance, golden: boolean, colorIndex: number): any
	local base = CF(0, 0, 0)
	local m = modelAt(nil, "FallGeschenk", base)
	local size = if golden then 2.7 else 1.8
	local paper = if golden then ChristmasLobby.goldPaper else ChristmasLobby.papers[(colorIndex - 1) % 5 + 1]
	local box = ChristmasLobby.present(m, base, size, paper)
	local chute = modelAt(m, "Fallschirm", base)
	-- 22.12.2026 (Wunsch des Nutzers: "schönere Fallschirme, in Blender"): Schirm aus ReplicatedStorage (8 Unions, ohne
	-- Upload). Bauskript: Dino-Werbung/Blender/fallschirm.py. Nullpunkt = wo die Leinen am Geschenk zusammenlaufen.
	local source = ReplicatedStorage:FindFirstChild(CHUTE)
	if source and source:IsA("Model") then
		local copy = source:Clone()
		if golden then
			copy:ScaleTo(1.3)
		end
		copy:PivotTo(CF(0, box.height - size * 0.16, 0))
		for _, p in copy:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Farbe" then
				p.Color = if golden then hex("FFB81F") else paper[1]
			end
			p.Parent = chute
		end
		copy:Destroy()
	end
	if golden then
		-- von weitem sichtbar: Lichtsäule, Leuchten und Funken
		local beam = part(m, "Saeule", V3(16, 1.3, 1.3), CF(0, 8, 0) * ANG(0, 0, math.pi / 2), hex("FFD84A"), { material = NEON, transparency = 0.72, shape = Enum.PartType.Cylinder })
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = hex("FFD98A"), 16, 1.6, false
		light.Parent = beam
		ChristmasLobby.sparkle(box.model:FindFirstChild("Papier") :: Instance, hex("FFE28A"), 9, 0.6)
	end
	m.Parent = parent
	return { model = m, chute = chute, size = size }
end

function ChristmasLobby.sparkle(parent: Instance, color: Color3, rate: number, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Funken"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission, e.LightInfluence = 0.7, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.8, 1.5)
	e.Speed = NumberRange.new(1.5, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = rate
	e.Parent = parent
	return e
end

---------------------------------------------------------------------------
-- Weihnachts-Hütte (Laden)
---------------------------------------------------------------------------

--[[
	Hütte aus Blender (21.12.2026, Wunsch des Nutzers: "sehr schönes Modell"). Bauskript:
	assets/weihnachtsshop/build_weihnachtsshop.py. Rund 1200 Formen, je Gruppe zu einer Union vereint, in
	ReplicatedStorage.WeihnachtsHuetteModell (Nullpunkt = Bodenmitte, Vorderseite -Z).
]]
local HUT = "WeihnachtsHuetteModell"
local HUT_SHADOW = { wood = true, roof = true, awning = true, base = true }

--- cf = Boden, Vorderseite -Z (dort steht man). Zone "Christmas" für LobbyController.
--- dragon (22.12.2026, Wunsch des Nutzers) = Hütte in der Drachenwelt: auf der Theke steht das Drachen-Weihnachtsei.
--- Rückgabe: { model, bulbs = { [1..5] = {Teile} }, movers = { { kind, pivot, parts = { { part, rest } } } } }
function ChristmasLobby.stand(parent: Instance, cf: CFrame, prompt: { name: string, action: string, object: string }, phone: boolean, dragon: boolean?): any
	local m = modelAt(nil, "WeihnachtsStand", cf)
	m:SetAttribute("Zone", "Christmas")
	m:SetAttribute("AccentColor", RED)
	local bulbs: { { BasePart } } = { {}, {}, {}, {}, {} }
	local movers: { any } = {}
	local function mover(kind: string, at: Vector3, parts: { BasePart })
		local pivot = cf * CF(at)
		local list = {}
		for _, p in parts do
			table.insert(list, { part = p, rest = pivot:Inverse() * p.CFrame })
		end
		table.insert(movers, { kind = kind, pivot = pivot, parts = list })
	end
	local source = ReplicatedStorage:FindFirstChild(HUT)
	if source and source:IsA("Model") then
		local hut = source:Clone()
		hut.Name = "Huette"
		hut:PivotTo(cf)
		for _, p in hut:GetChildren() do
			if p:IsA("BasePart") then
				p.CastShadow = not phone and HUT_SHADOW[p.Name] == true
				local group = string.match(p.Name, "^bulb(%d)$")
				if group then
					table.insert(bulbs[tonumber(group) :: number + 1], p)
				elseif p.Name == "star" then
					mover("star", V3(0, 21.3, -5.2), { p })
				elseif p.Name == "dino" then
					mover("dino", V3(-1.5, 2.75, -1), { p })
				elseif p.Name == "sign" then
					ChristmasLobby.signText(p, "CHRISTMAS SHOP")
				end
			elseif p.Name == "WeihnachtsEi" then
				local egg = p
				if dragon then
					local ok, own = pcall(function()
						return (require(script.Parent:FindFirstChild("SecretEgg") :: ModuleScript) :: any).build(true, "ChristmasDragon")
					end)
					if ok and own then
						local box, size = own:GetBoundingBox()
						local low = own:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
						own:PivotTo(cf * CF(2.75, 4.5 + low, -3.7))
						own.Name = "DrachenEi"
						own.Parent = hut
						p.Parent = nil
						egg = own
					else
						warn(`[ChristmasLobby] Drachen-Ei: {own}`)
					end
				end
				local parts: { BasePart } = {}
				for _, d in egg:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(parts, d)
					end
				end
				mover("egg", V3(2.75, 4.5, -3.7), parts)
			end
		end
		hut.Parent = m
	else
		warn("[ChristmasLobby] ReplicatedStorage." .. HUT .. " fehlt")
	end

	-- unsichtbare Kollision: Sockel, Haus, Geschenkberg, Schneemann mit Fass
	for _, c in { { 16.9, 1.1, 12.2, 0, 0.5 }, { 15.8, 10, 10.6, 0, 0.4 }, { 4.4, 3.4, 5, 10.3, -3.8 }, { 2.7, 5, 5.4, -10.2, -4.2 } } do
		part(m, "Kollision", V3(c[1], c[2], c[3]), cf * CF(c[4], c[2] / 2, c[5]), RED, { transparency = 1, collide = true })
	end
	-- warmes Licht über der Theke, Rauch aus dem Kamin
	local lamp = part(m, "Lampe", V3(1, 1, 1), cf * CF(0, 7.6, -2), GOLD, { transparency = 1 })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = hex("FFD9A0"), 15, 1.3, false
	light.Parent = lamp
	local pipe = part(m, "Kamin", V3(1, 0.2, 1), cf * CF(-5, 20.3, 2.7), GOLD, { transparency = 1 })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Rauch"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(hex("C9D2E0"))
	smoke.Size = NumberSequence.new(0.9, 3)
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.72), NumberSequenceKeypoint.new(1, 1) })
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Lifetime, smoke.Speed = NumberRange.new(3, 4), NumberRange.new(1.6, 2.4)
	smoke.Acceleration = V3(0.4, 0, 0.2)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Rate = if phone then 1.5 else 4
	smoke.Parent = pipe

	local anchor = part(m, "PromptAnchor", V3(1, 1, 1), cf * CF(0, 3, -8), GOLD, { transparency = 1 })
	local p = Instance.new("ProximityPrompt")
	p.Name = prompt.name
	p.ObjectText, p.ActionText = prompt.object, prompt.action
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p.Parent = anchor
	m.PrimaryPart = anchor
	CollectionService:AddTag(m, "LobbyZone")
	m.Parent = parent
	return { model = m, bulbs = bulbs, movers = movers }
end

function ChristmasLobby.signText(board: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.94, 0.84)
	label.Font, label.TextScaled = Enum.Font.LuckiestGuy, true
	label.Text = text
	label.TextColor3 = hex("FFD23C")
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = hex("0C0C18"), 4
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = board
end

---------------------------------------------------------------------------
-- Tannen, Lichterketten, Schnee am Boden
---------------------------------------------------------------------------

function ChristmasLobby.fir(parent: Instance, cf: CFrame, scale: number, phone: boolean, lights: boolean?): Model
	local m = modelAt(nil, "Schneetanne", cf)
	part(m, "Stamm", V3(1.1, 1.8, 1.1) * scale, cf * CF(0, 0.9 * scale, 0), BARK[2], { collide = true })
	-- 22.12.2026 (Wunsch des Nutzers): nicht mehr durchlaufen, unsichtbarer Körper bis in die unteren Äste
	part(m, "TannenKollision", V3(3.6, 9, 3.6) * scale, cf * CF(0, 4.5 * scale, 0), GREEN, { collide = true, transparency = 1 })
	local layers = if phone then { { 2.6, 6 }, { 5.4, 4.3 }, { 8, 2.6 } } else { { 2.3, 6 }, { 4.5, 4.8 }, { 6.6, 3.6 }, { 8.5, 2.4 } }
	local step = if phone then 1.5 else 1.15
	for i, l in layers do
		local y, w = l[1], l[2]
		part(m, "Krone", V3(w, step, w * 0.62) * scale, cf * CF(0, y * scale, 0), GREEN, { shadow = i == 1 })
		part(m, "Krone", V3(w * 0.62, step + 0.05, w) * scale, cf * CF(0, y * scale, 0), GREEN)
		part(m, "Schnee", V3(w * 0.72, step * 0.95, w * 0.72) * scale, cf * CF(0, (y + step) * scale, 0), if i % 2 == 0 then SNOW2 else SNOW)
		if lights then
			for q = 0, 1 do
				local a = q * math.pi + i * 1.3 + 0.5
				part(m, "Licht", V3(0.35, 0.35, 0.35), cf * CF(math.cos(a) * w * 0.42 * scale, y * scale, math.sin(a) * w * 0.42 * scale), BULBS[(q + i) % 5 + 1], { material = NEON })
			end
		end
	end
	part(m, "Schnee", V3(0.8, 1.2, 0.8) * scale, cf * CF(0, (if phone then 10 else 10.2) * scale, 0), SNOW2)
	m.Parent = parent
	return m
end

--- Durchhängende Lichterkette: ein Beam als Kabel, kleine leuchtende Würfel daran.
function ChristmasLobby.chain(parent: Instance, a: Vector3, b: Vector3, count: number, sag: number): { BasePart }
	local bulbs: { BasePart } = {}
	local last = a
	local function at(t: number): Vector3
		return a:Lerp(b, t) - V3(0, sag * 4 * t * (1 - t), 0)
	end
	local pieces = 5
	for i = 1, pieces do
		local p = at(i / pieces)
		part(parent, "Kabel", V3(0.1, 0.1, (p - last).Magnitude + 0.05), CFrame.lookAt((p + last) / 2, p), hex("1D2B2A"))
		last = p
	end
	for i = 1, count do
		local p = at((i - 0.5) / count)
		table.insert(bulbs, part(parent, "Licht", V3(0.5, 0.6, 0.5), CF(p - V3(0, 0.35, 0)), BULBS[i % 5 + 1], { material = NEON }))
	end
	return bulbs
end

--- Schneefleck aus flachen Pixel-Platten. cf = Boden.
function ChristmasLobby.patch(parent: Instance, cf: CFrame, w: number, d: number, lift: number)
	part(parent, "SchneeBoden", V3(w, 0.16, d * 0.6), cf * CF(0, lift, 0), SNOW_FLOOR)
	part(parent, "SchneeBoden", V3(w * 0.62, 0.16, d), cf * CF(w * 0.06, lift + 0.03, 0), SNOW_FLOOR)
	if w > 9 then
		part(parent, "SchneeBoden", V3(w * 0.36, 0.3, d * 0.36), cf * CF(-w * 0.12, lift + 0.05, d * 0.08), SNOW)
	end
end

--- Schnee auf den drei Stufen des Sockels. frame = Mitte der obersten Platte (Stufen 47, 41 und 36 breit).
function ChristmasLobby.platformSnow(parent: Instance, frame: CFrame)
	disc(parent, "SchneeSockel", 23.2, 0.14, frame * CF(0, -2.2, 0), SNOW_FLOOR)
	disc(parent, "SchneeSockel", 20.2, 0.14, frame * CF(0, -1.2, 0), SNOW_FLOOR)
	disc(parent, "SchneeSockel", 17.7, 0.14, frame * CF(0, -0.2, 0), SNOW_FLOOR)
	disc(parent, "SchneeSockel", 16.1, 0.12, frame * CF(0, 0.05, 0), SNOW_FLOOR)
end

--- Schneehaube auf einer Oberkante. top = Mitte der Oberseite.
function ChristmasLobby.cap(parent: Instance, top: CFrame, x: number, z: number)
	part(parent, "Schneehaube", V3(x + 0.5, 0.5, z + 0.5), top * CF(0, 0.2, 0), SNOW)
	part(parent, "Schneehaube", V3(x * 0.5, 0.45, z * 0.8), top * CF(-x * 0.12, 0.6, 0), SNOW2)
end

---------------------------------------------------------------------------
-- Portal im Stamm
---------------------------------------------------------------------------

local ICE = { hex("2459C4"), hex("3F8FE8"), hex("7CC4F2") }
local NIGHT = { hex("163A9C"), hex("1D4DB8"), hex("2763D2") }
local FLAKE, FLAKE_CORE, ICICLE = hex("C4E4F5"), hex("E4F4FC"), hex("BFE6FA")

--[[
	Portal im Stamm (22.12.2026, Wunsch des Nutzers: rechteckig, genau im Goldrahmen, schöner). Entworfen in Blender
	(Dino-Werbung/Blender/baumportal.py, gleiche Zahlen): drei Eisrahmen, die nach innen heller werden, dahinter die
	Winternacht mit einer Schneeflocke, die sich langsam dreht (Untermodell mit Speed, siehe Tor), Eiszapfen am Balken.
	Von beiden Seiten gleich, ohne Kollision. Drehpunkt = Mitte der Sockelplatte wie bei den anderen Toren.
]]
function ChristmasLobby.gatePortal(phone: boolean): Model
	local model = modelAt(nil, "BaumPortal", CF())
	local function bar(parent: Instance, name: string, w: number, h: number, t: number, x: number, y: number, z: number, turn: number, color: Color3, neon: boolean)
		part(parent, name, V3(w, h, t), CF(x, y, z) * ANG(0, 0, turn), color, if neon then { material = NEON } else nil)
	end
	local w, b = 0.5, 0.3 -- Breite der Eisrahmen, unten dünner
	for i, depth in { 3.6, 2.5, 1.5 } do
		local x, top, low = GATE.half - (i - 1) * w, GATE.height - (i - 1) * w, (i - 1) * b
		for _, s in { -1, 1 } do
			bar(model, "Eis", w, top - low, depth, s * (x - w / 2), (top + low) / 2, 0, 0, ICE[i], true)
		end
		bar(model, "Eis", 2 * (x - w), w, depth, 0, top - w / 2, 0, 0, ICE[i], true)
		bar(model, "Eis", 2 * (x - w), b, depth, 0, low + b / 2, 0, 0, ICE[i], true)
	end
	local x, top, low = GATE.half - 3 * w, GATE.height - 3 * w, 3 * b
	local cy = (top + low) / 2
	for i = 0, 2 do
		bar(model, "Nacht", 2 * x - i * 1.3, top - low - i * 1.3, 0.6 + i * 0.1, 0, cy, 0, 0, NIGHT[i + 1], true)
	end

	local flake = modelAt(model, "Schneeflocke", CF(0, cy, 0))
	flake:SetAttribute("Speed", 0.35)
	local long = 2.95
	for arm = 0, 5 do
		local a = math.rad(arm * 60 + 90)
		local c, s = math.cos(a), math.sin(a)
		bar(flake, "StrudelFlocke", long, 0.42, 1.1, c * long / 2, cy + s * long / 2, 0, a, FLAKE, true)
		for _, twig in { { 1.35, 0.95 }, { 2.15, 0.75 } } do
			for _, q in { -1, 1 } do
				local u = a + q * math.rad(55)
				bar(flake, "StrudelFlocke", twig[2], 0.32, 1.1, c * twig[1] + math.cos(u) * twig[2] / 2, cy + s * twig[1] + math.sin(u) * twig[2] / 2, 0, u, FLAKE, true)
			end
		end
	end
	bar(flake, "StrudelKern", 0.95, 0.95, 1.3, 0, cy, 0, math.pi / 4, FLAKE_CORE, true)
	for _, q in { { -1, 3.05, 0.34 }, { 1, 2.6, 0.26 }, { -1, -2.6, 0.26 }, { 1, -3.05, 0.34 } } do
		bar(model, "SplitterStern", q[3], q[3], 1, q[1] * (x - 0.5), cy + q[2], 0, math.pi / 4, FLAKE_CORE, true)
	end

	-- Eiszapfen am Balken, vorn und hinten
	for _, z in { -2.6, 2.6 } do
		for i, long2 in { 1.5, 0.8, 1.15, 0.6, 0.95, 0.7, 1.3, 0.85, 1.6 } do
			if not phone or i % 2 == 1 then
				local at = -4.2 + (i - 1) * 1.05
				bar(model, "Zapfen", 0.44, long2, 0.44, at, 9.5 - long2 / 2, z, 0, ICICLE, false)
				bar(model, "Zapfen", 0.24, 0.5, 0.24, at, 9.3 - long2, z, 0, ICICLE, false)
			end
		end
	end

	-- feiner Glitzer und ein sanfter blauer Schein
	local air = part(model, "SwirlFx", V3(6.4, 6.8, 2.4), CF(0, cy, 0), ICE[3], { transparency = 1 })
	ChristmasLobby.sparkle(air, hex("BFE8FF"), if phone then 3 else 8, 0.45)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = hex("6FB8F2"), 16, 0.7, false
	light.Parent = air
	model:SetAttribute("ImBaum", true)
	return model
end

return ChristmasLobby
