--!strict
--[[
	PhoneModeController.luau – leichter Modus für Handys und Tablets (19.12.2026, Wunsch des Nutzers).

	Läuft im Handy-Modus (Shared/Modules/DeviceMode: Wahl des Spielers beim Reinladen und in den Einstellungen, vorher
	nach Gerät). Wechselt der Spieler zu PC, kommt alles zurück (Teile, Partikel, Schatten, Licht-Effekte).
	Er blendet nur auf diesem Gerät Deko der Karte aus, die weit weg ist (kleine Teile früher, grosse später), und holt
	sie zurück, wenn man näher kommt. Dazu: keine Schatten, kein Bloom und keine Sonnenstrahlen, weniger Partikel.

	Nie ausgeblendet wird, was das Spiel braucht:
	  - feste Teile (CanCollide), Boden, Stationen, Eier, Masten, Tafeln, Arena-Typen
	  - alles mit Tag, Attribut, Schild, Prompt, Licht oder Partikeln
	Im Kampf und bei Kamerafahrten (Kamera = Scriptable) bleibt der Zustand, wie er ist.

	PhoneMode.isActive(): boolean
	PhoneMode.restoreUnder(folder)   alles unter `folder` sofort zurückholen (vor dem Kopieren der Arena)
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DeviceMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript)

local PhoneMode = {}

PhoneMode.SETTINGS = {
	--- Warten nach dem Start, bis die anderen Controller die Karte gelesen haben (Sekunden).
	startDelay = 6,
	--- Zeitbudget je Frame: Karte einlesen, Teile aus- und einhängen (Sekunden).
	scanBudget = 0.003,
	moveBudget = 0.004,
	--- Grösse (längste Kante, Studs) -> so weit sichtbar (Studs).
	classes = {
		{ size = 3, distance = 95 },
		{ size = 8, distance = 200 },
		{ size = 25, distance = 420 },
		{ size = math.huge, distance = 1500 },
	},
	--- Erst so viel weiter weg ausblenden, wie eingeblendet wird (kein Flackern an der Grenze).
	hysteresis = 40,
	--- Rastergrösse, in der Teile zusammengefasst werden.
	cell = 48,
	checkInterval = 0.25,
	particleFactor = 0.4,
	--- Ordner, die ganz bleiben (Controller greifen direkt darauf zu oder hängen sie selbst aus).
	keep = {
		Ground = true, Stations = true, Eggs = true, Types = true, Masts = true, Board = true, Boards = true,
		Himmel = true, Details = true,
	} :: { [string]: boolean },
	--- Attribute, die nur beim Bauen der Karte gebraucht werden (kein Client-Skript liest sie).
	--- 19.12.2026: Form und Teile stehen an jedem Voxel-Baum; ohne sie hier blieben alle Wälder aller Welten geladen.
	harmless = { Voxel = true, MeshSlot = true, Farbe = true, ZFixSkip = true, Form = true, Teile = true, GlowDimmed = true } :: { [string]: boolean },
	--- Schilder (SurfaceGui) zeichnet das Handy höchstens bis zu dieser Entfernung (Studs).
	signDistance = 700,
}
local S = PhoneMode.SETTINGS

type Bucket = {
	center: Vector3,
	radius: number,
	distance: number,
	insts: { Instance },
	parents: { Instance },
	shown: boolean,
	queued: boolean,
	pos: number, -- so weit ist das laufende Aus-/Einhängen
}

local active = DeviceMode.isPhone()
--- Geänderte Eigenschaften mit altem Wert, damit der Wechsel zu PC alles zurückstellt.
type Change = { inst: Instance, prop: string, before: any, after: any }
local changes: { Change } = {}
local started = false
local buckets: { Bucket } = {}
local byKey: { [string]: Bucket } = {}
local queue: { Bucket } = {}

local function budget(seconds: number): () -> ()
	local t0 = os.clock()
	return function()
		if os.clock() - t0 > seconds then
			task.wait()
			t0 = os.clock()
		end
	end
end

--- true: ein Skript könnte an der Instanz hängen (Tag oder Attribut).
local function isUsed(inst: Instance): boolean
	if #inst:GetTags() > 0 then
		return true
	end
	for name in inst:GetAttributes() do
		if not S.harmless[name] then
			return true
		end
	end
	return false
end

--- true: reine Deko (nichts Festes, nichts, woran ein Skript hängt).
local function isDeco(inst: Instance): boolean
	if inst:IsA("BasePart") then
		-- unsichtbare Teile sind Marken und Auslöser für Skripte
		if inst.CanCollide or inst.Transparency >= 1 or inst:IsA("SpawnLocation") then
			return false
		end
	elseif
		inst:IsA("LayerCollector")
		or inst:IsA("ProximityPrompt")
		or inst:IsA("ClickDetector")
		or inst:IsA("LuaSourceContainer")
		or inst:IsA("Humanoid")
		or inst:IsA("Light")
		or inst:IsA("ParticleEmitter")
		or inst:IsA("JointInstance")
		or inst:IsA("Constraint")
		or inst:IsA("Beam")
		or inst:IsA("Trail")
		or inst:IsA("Sound")
	then
		return false
	end
	if isUsed(inst) then
		return false
	end
	for _, child in inst:GetChildren() do
		if not isDeco(child) then
			return false
		end
	end
	return true
end

local function add(inst: Instance, position: Vector3, size: number)
	local parent = inst.Parent
	if parent == nil then
		return
	end
	local class = #S.classes
	for i, c in S.classes do
		if size <= c.size then
			class = i
			break
		end
	end
	local g = S.cell
	local cx, cy, cz = math.round(position.X / g), math.round(position.Y / g), math.round(position.Z / g)
	local key = `{cx}/{cy}/{cz}/{class}`
	local bucket = byKey[key]
	if bucket == nil then
		bucket = {
			center = Vector3.new(cx * g, cy * g, cz * g),
			radius = g * 0.87,
			distance = S.classes[class].distance,
			insts = {},
			parents = {},
			shown = true,
			queued = false,
			pos = 0,
		}
		byKey[key] = bucket
		table.insert(buckets, bucket)
	end
	table.insert(bucket.insts, inst)
	table.insert(bucket.parents, parent)
end

--- minSize: Grösse des Modells, zu dem das Teil gehört (ein Baum verschwindet als Ganzes, nicht Blatt für Blatt).
local function collect(inst: Instance, breathe: () -> (), minSize: number)
	breathe()
	if S.keep[inst.Name] then
		return
	end
	if inst:IsA("BasePart") then
		if isDeco(inst) then
			add(inst, inst.Position, math.max(inst.Size.X, inst.Size.Y, inst.Size.Z, minSize))
		end
		return
	end
	if inst:IsA("Model") then
		-- Bewegte und benutzte Modelle tragen Tags oder Attribute: ganz in Ruhe lassen
		if isUsed(inst) then
			return
		end
		local cf, size = inst:GetBoundingBox()
		minSize = math.max(minSize, size.X, size.Y, size.Z)
		if inst:GetAttribute("Form") ~= nil then
			minSize = math.huge -- Voxel-Bäume: im eigenen Zeitalter immer da, nur die Wälder der anderen Welten verschwinden
		end
		if isDeco(inst) then
			add(inst, cf.Position, minSize)
			return
		end
	elseif not inst:IsA("Folder") then
		return
	elseif #inst:GetTags() > 0 then
		return
	end
	for _, child in inst:GetChildren() do
		collect(child, breathe, minSize)
	end
end

--- Merkt den alten Wert und setzt den neuen, solange der Handy-Modus läuft.
local function change(inst: Instance, prop: string, value: any)
	local before = (inst :: any)[prop]
	if before == value then
		return
	end
	table.insert(changes, { inst = inst, prop = prop, before = before, after = value })
	if active then
		(inst :: any)[prop] = value
	end
end

local function lighten(root: Instance, breathe: () -> ())
	for _, d in root:GetDescendants() do
		breathe()
		if d:IsA("ParticleEmitter") then
			change(d, "Rate", d.Rate * S.particleFactor)
		elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
			change(d, "Shadows", false)
		elseif d:IsA("SurfaceGui") and (d.MaxDistance <= 0 or d.MaxDistance > S.signDistance) then
			change(d, "MaxDistance", S.signDistance)
		end
	end
end

local function assignParent(inst: Instance, parent: Instance?)
	(inst :: any).Parent = parent
end

local function setParent(inst: Instance, parent: Instance?)
	-- Vom Server inzwischen gelöschte Teile lassen sich nicht mehr einhängen: überspringen
	pcall(assignParent, inst, parent)
end

--- Arbeitet die Warteschlange ab (höchstens moveBudget je Frame).
local function work()
	local t0 = os.clock()
	while #queue > 0 do
		local bucket = queue[#queue]
		local n = #bucket.insts
		while bucket.pos < n do
			bucket.pos += 1
			setParent(bucket.insts[bucket.pos], if bucket.shown then bucket.parents[bucket.pos] else nil)
			if bucket.pos % 16 == 0 and os.clock() - t0 > S.moveBudget then
				return
			end
		end
		bucket.queued = false
		table.remove(queue)
	end
end

local function setShown(bucket: Bucket, shown: boolean)
	bucket.shown = shown
	bucket.pos = 0
	if not bucket.queued then
		bucket.queued = true
		table.insert(queue, bucket)
	end
end

local function update()
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local from = camera.CFrame.Position
	for _, bucket in buckets do
		local d = (bucket.center - from).Magnitude - bucket.radius
		if bucket.shown then
			if d > bucket.distance + S.hysteresis then
				setShown(bucket, false)
			end
		elseif d < bucket.distance then
			setShown(bucket, true)
		end
	end
end

function PhoneMode.isActive(): boolean
	return active
end

function PhoneMode.restoreUnder(folder: Instance?)
	if folder == nil or not started then
		return
	end
	for _, bucket in buckets do
		local hit = false
		for i, parent in bucket.parents do
			if bucket.insts[i].Parent == nil and (parent == folder or parent:IsDescendantOf(folder)) then
				setParent(bucket.insts[i], parent)
				hit = true
			end
		end
		if hit then
			setShown(bucket, true) -- Rest der Zelle auch; die nächste Prüfung blendet bei Bedarf wieder aus
		end
	end
end

function PhoneMode:Init() end

--- Eigene Licht-Effekte der Welten (je ein Bild-Durchgang). Effekte von Ei-Show und Kampf bleiben.
local function isWorldEffect(e: Instance): boolean
	return (e:IsA("BloomEffect") or e:IsA("SunRaysEffect"))
		and (e.Name == "Bloom" or string.sub(e.Name, 1, 3) == "Age" or string.sub(e.Name, 1, 7) == "Drachen")
end

local scanned = false

--- Karte einmal einlesen (verteilt auf viele Bilder).
local function scan()
	if scanned then
		return
	end
	scanned = true
	local map = Workspace:WaitForChild("MapNeu", 60)
	task.wait(S.startDelay)
	local breathe = budget(S.scanBudget)
	for _, root in { map, Workspace:FindFirstChild("Drachenwelt") } :: { Instance? } do
		if root then
			for _, region in root:GetChildren() do
				for _, child in region:GetChildren() do
					collect(child, breathe, 0)
				end
				lighten(region, breathe)
			end
		end
	end
end

local function enable()
	active = true
	for _, c in changes do
		(c.inst :: any)[c.prop] = c.after
	end
	task.spawn(scan)
end

local function disable()
	active = false
	for _, c in changes do
		(c.inst :: any)[c.prop] = c.before
	end
	for _, bucket in buckets do
		if not bucket.shown then
			setShown(bucket, true)
		end
	end
end

function PhoneMode:Start()
	if started then
		return
	end
	started = true
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local player = Players.LocalPlayer
	if player.Character == nil then
		player.CharacterAdded:Wait()
	end
	active = DeviceMode.isPhone()
	-- Schatten der Sonne und Licht-Effekte der Welten: am Handy die teuersten Bild-Durchgänge
	change(Lighting, "GlobalShadows", false)
	for _, e in Lighting:GetChildren() do
		if isWorldEffect(e) then
			change(e, "Enabled", false)
		end
	end
	Lighting.ChildAdded:Connect(function(e: Instance)
		if isWorldEffect(e) then
			change(e, "Enabled", false)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= S.checkInterval then
			acc = 0
			if active then
				update()
			end
		end
		if #queue > 0 then
			work()
		end
	end)
	DeviceMode.onChanged(function()
		if DeviceMode.isPhone() then
			enable()
		else
			disable()
		end
	end)
	if DeviceMode.isPhone() then
		enable()
	end
end

return PhoneMode
