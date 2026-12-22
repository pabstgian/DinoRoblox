--!strict
--[[
	TravelMenuService – Reise-Menü (21.12.2026, Wunsch des Nutzers). Werte und Texte: Shared/Config/Travel.

	Beim Start (Karte steht schon, MapService:Init):
	  - räumt in jeder Dino-Lobby das Zeitalter-Portal und auf jeder Drachen-Insel das Rück-Portal vom Sockel. Die Tore
	    liegen danach als Vorlagen in ReplicatedStorage.ReiseTore, der Sockel ist frei begehbar.
	  - stellt neben jeden Sockel ein Schild (Zone "Travel", Workspace.ReiseSchilder). Hinlaufen öffnet das Menü.

	Remotes (Net "Travel"):
	  GetState()    -> { here = id?, target = id?, places = { [id] = { open, reason? } } }
	  Choose(id)    -> ok, Meldung. Setzt das Spieler-Attribut TravelTarget; der Client baut daraus das Tor.
	Hineinlaufen prüft der Server selbst (Lage der Figur zum Sockel) und versetzt:
	  Zeitalter    -> MapService.Travel.teleportToAge
	  Drachenwelt  -> TimeMachineService.travel (beim ersten Mal mit Kamerafahrt)
	  Unterwasser  -> SeaTravelService.travel (offen, sobald die Drachenwelt des gleichen Zeitalters offen ist)

	Sperren: Zeitalter nach dem Dino-Fortschritt (Boss des vorherigen Zeitalters), Drachenwelten nach der Zeitmaschine
	(Rebirths und letzter Boss) und danach der Reihe nach (Boss der vorherigen Drachenwelt).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("Travel") :: ModuleScript)
local Machine: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Lobby: any = require(ConfigFolder:WaitForChild("Lobby") :: ModuleScript)
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Dragons: any = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript)
local Trainers: any = require(ConfigFolder:WaitForChild("Trainers") :: ModuleScript)
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)
local SeaRelease: any = require(ConfigFolder:WaitForChild("SeaRelease") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)

local services = script.Parent :: Instance
local Travel: any = require(services:WaitForChild("MapService"):WaitForChild("Travel") :: ModuleScript)
local Teleport: any = require(services:WaitForChild("MapService"):WaitForChild("Teleport") :: ModuleScript)
local PlayerData: any = require((services.Parent :: Instance):WaitForChild("Data") :: ModuleScript)

local V3 = Vector3.new
local ATTR_WORLD: string = Machine.attributes.world
local ATTR_TRIP: string = Machine.attributes.trip
local TARGET: string = Cfg.attribute

local TravelMenuService = {}

type Choice = { id: string, key: string, readyAt: number, going: boolean }

--- Mitte des Sockels (oberste Platte, vorne = -Z) je Ort.
local gates: { [string]: CFrame } = {}
local choices: { [Player]: Choice } = {}
local lastTell: { [Player]: number } = {}
local notice: RemoteEvent? = nil
local machineService: any = nil
local seaService: any = nil
local ageService: any = nil

local function tell(player: Player, message: string, quiet: boolean?)
	local now = os.clock()
	if quiet and now - (lastTell[player] or 0) < 4 then
		return
	end
	lastTell[player] = now
	if notice and player.Parent then
		notice:FireClient(player, { message = message, zone = Cfg.zone })
	end
end

---------------------------------------------------------------------------
-- Sockel leeren, Vorlagen und Schilder
---------------------------------------------------------------------------

--- Bleibt auf dem Sockel.
local KEEP: { [string]: boolean } = {
	Dais1 = true, Dais2 = true, Dais3 = true, DaisBand1 = true, DaisBand2 = true, DaisBand3 = true,
	BaseGlow = true, BaseInner = true, BaseRivet = true,
}
--- Braucht niemand mehr (Sperre, altes Schild, alter Name, alter Auslöser).
local DROP: { [string]: boolean } = {
	LockBarrier = true, LockSign = true, LockNode = true, LockRay = true, Stele = true, Label = true,
	TravelTrigger = true, PromptAnchor = true, Plane = true,
}

local function clean(inst: Instance)
	for _, tag in CollectionService:GetTags(inst) do
		CollectionService:RemoveTag(inst, tag)
	end
end

local function clearPlatform(model: Model, place: any, store: Folder): CFrame?
	local base = model:FindFirstChild("BaseInner")
	if base == nil or not base:IsA("BasePart") then
		return nil
	end
	local top = base.Position + V3(0, math.min(base.Size.X, base.Size.Y, base.Size.Z) / 2, 0)
	-- Vorne: in der Dino-Lobby Norden (-Z), auf der Insel Süden (dort landet man)
	local frame = CFrame.new(top) * CFrame.Angles(0, if place.kind == "sky" then math.pi else 0, 0)
	model.PrimaryPart = nil
	clean(model)
	model:SetAttribute("Zone", nil)
	local gate = Instance.new("Model")
	gate.Name = place.id
	for _, child in model:GetChildren() do
		if DROP[child.Name] then
			child:Destroy()
		elseif not KEEP[child.Name] then
			clean(child)
			for _, d in child:GetDescendants() do
				clean(d)
			end
			child.Parent = gate
		end
	end
	gate.WorldPivot = frame
	gate.Parent = store
	return frame
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = collide == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function face(board: BasePart, normal: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = normal
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	local function line(text: string, y: number, h: number, color: Color3, stroke: number)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.05, y)
		label.Size = UDim2.fromScale(0.9, h)
		label.Font = Enum.Font.LuckiestGuy
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		local outline = Instance.new("UIStroke")
		outline.Color = Color3.fromHex("#0C0C18")
		outline.Thickness = stroke
		outline.Parent = label
		label.Parent = gui
	end
	line(Cfg.text.sign, 0.1, 0.56, Color3.fromHex("#FFD23C"), 5)
	line(Cfg.text.signSub, 0.69, 0.2, Color3.new(1, 1, 1), 3)
	gui.Parent = board
end

--- Kleines Schild neben dem Aufgang, Leuchtkreis davor (dort öffnet sich das Menü).
function TravelMenuService.buildSign(place: any, frame: CFrame, parent: Instance): Model
	local s = Cfg.sign
	-- 22.12.2026 (Wunsch des Nutzers): auf den Drachen-Inseln an der gleichen Stelle wie in der Dino-Lobby. Das Tor schaut
	-- dort nach Süden, das Schild trotzdem nach Norden.
	local base = if place.kind == "sky" then frame * CFrame.Angles(0, math.pi, 0) else frame
	local ground = base * CFrame.new(s.x, -3.05, s.z) * CFrame.Angles(0, math.rad(-s.turn), 0)
	-- genaue Bodenhöhe vor dem Schild (Platz und Muster-Feld sind je Welt verschieden hoch)
	local hit = Workspace:Raycast((ground * CFrame.new(0, 6, -s.ring)).Position, V3(0, -12, 0))
	if hit then
		ground += V3(0, hit.Position.Y - ground.Position.Y, 0)
	end
	local model = Instance.new("Model")
	model.Name = "Schild_" .. place.age .. "_" .. place.kind
	model:SetAttribute("Zone", Cfg.zone)
	model:SetAttribute("Place", place.id)
	model:SetAttribute("GateFrame", frame)
	model:SetAttribute("AccentColor", place.glow)
	local wood, gold, navy = Color3.fromHex("#6B4428"), Color3.fromHex("#F2B33A"), Color3.fromHex("#1B2350")
	local wooden, smooth = Enum.Material.WoodPlanks, Enum.Material.SmoothPlastic
	part(model, "Fuss", V3(9.4, 0.9, 2.6), ground * CFrame.new(0, 0.35, 0), Color3.fromHex("#8C8F99"), Enum.Material.Slate, true)
	for _, sx in { -1, 1 } do
		part(model, "Pfosten", V3(0.8, 7.2, 0.8), ground * CFrame.new(sx * 3.9, 4.2, 0.75), wood, wooden, true)
		part(model, "Kappe", V3(1.15, 0.5, 1.15), ground * CFrame.new(sx * 3.9, 8, 0.75), gold, smooth)
	end
	part(model, "Rahmen", V3(9.6, 4.6, 0.5), ground * CFrame.new(0, 5.5, 0), gold, smooth, true)
	local board = part(model, "Tafel", V3(9, 4, 0.8), ground * CFrame.new(0, 5.5, 0), navy, smooth)
	face(board, Enum.NormalId.Front)
	-- 21.12.2026 (Wunsch des Nutzers): Rückseite = festes Holzschild ohne Text, man kann nicht hindurchgehen
	part(model, "Rueckwand", V3(9.7, 4.7, 0.3), ground * CFrame.new(0, 5.5, 0.4), wood:Lerp(Color3.new(), 0.35), wooden, true)
	for i, tone in { 0, 0.14, 0.05, 0.18, 0.08 } do
		part(model, "Brett", V3(9.7, 0.88, 0.3), ground * CFrame.new(0, 3.62 + (i - 1) * 0.94, 0.62), wood:Lerp(Color3.fromHex("#B07A45"), tone * 2.2), wooden, true)
	end

	local ringCf = ground * CFrame.new(0, 0, -s.ring)
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	local outer = part(model, "Kreis", V3(0.34, 8, 8), ringCf * CFrame.new(0, 0.32, 0) * flat, gold, smooth)
	outer.Shape = Enum.PartType.Cylinder
	local inner = part(model, "KreisInnen", V3(0.4, 6.9, 6.9), ringCf * CFrame.new(0, 0.35, 0) * flat, place.glow:Lerp(Color3.new(), 0.25), Enum.Material.Neon)
	inner.Shape = Enum.PartType.Cylinder
	inner.Transparency = 0.2

	local anchor = part(model, "PromptAnchor", V3(1, 1, 1), ringCf * CFrame.new(0, 3, 0), navy, smooth)
	anchor.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Lobby.prompt.name
	prompt.ObjectText = Cfg.text.title
	prompt.ActionText = Cfg.text.action
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Parent = anchor
	model.PrimaryPart = anchor
	CollectionService:AddTag(model, "LobbyZone")
	model.Parent = parent
	return model
end

--[[
	21.12.2026 (Wunsch des Nutzers: das Leuchtpad soll über den Balken liegen). MapService/ZFix hebt nach dem Bau flache
	Bodenteile an (gegen Flackern), je Welt verschieden hoch. Darum erst danach: alles unter dem Kreis messen und den
	Kreis knapp darüber legen (unten bleibt er am Boden). Was höher als RING_MAX ragt, wird bis dahin gekürzt.
]]
local RING_MIN, RING_MAX, RING_GAP = 0.45, 0.7, 0.08

--- Oberste Höhe eines Teils über dem Punkt (nil = Teil liegt nicht darüber oder darunter).
local function surfaceAt(p: BasePart, at: Vector3): number?
	local cf, half = p.CFrame, p.Size / 2
	if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and math.abs(cf.RightVector.Y) > 0.98 then
		local away = V3(at.X - cf.X, 0, at.Z - cf.Z).Magnitude
		return if away <= math.min(half.Y, half.Z) then cf.Y + half.X else nil
	end
	local o, d = cf:PointToObjectSpace(at + V3(0, 30, 0)), cf:VectorToObjectSpace(V3(0, -1, 0))
	local t0, t1 = -math.huge, math.huge
	for _, v in { { o.X, d.X, half.X }, { o.Y, d.Y, half.Y }, { o.Z, d.Z, half.Z } } do
		if math.abs(v[2]) < 1e-5 then
			if math.abs(v[1]) > v[3] then
				return nil
			end
		else
			local a, b = (-v[3] - v[1]) / v[2], (v[3] - v[1]) / v[2]
			t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
		end
	end
	return if t0 <= t1 then at.Y + 30 - t0 else nil
end

function TravelMenuService.settleRing(sign: Model, lobby: Instance)
	local outer, inner = sign:FindFirstChild("Kreis") :: BasePart?, sign:FindFirstChild("KreisInnen") :: BasePart?
	if outer == nil or inner == nil then
		return
	end
	local floorY = outer.Position.Y - 0.32
	local center = V3(outer.Position.X, floorY, outer.Position.Z)
	local points = { center }
	for i = 0, 23 do
		local a = i * math.pi / 12
		for r = 1, 4 do
			table.insert(points, center + V3(math.cos(a) * r, 0, math.sin(a) * r))
		end
	end
	local highest = RING_MIN
	local cut = 0
	for _, p in lobby:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency >= 1 or (p.Position - center).Magnitude > 5 + p.Size.Magnitude / 2 then
			continue
		end
		local top: number? = nil
		for _, at in points do
			local y = surfaceAt(p, at)
			if y and y - floorY < 1.6 and (top == nil or y > top) then
				top = y
			end
		end
		if top then
			local over = top - floorY
			local limit = RING_MAX - cut * 0.02
			if over > RING_MAX and p.CFrame.UpVector.Y > 0.999 and p.Size.Y > over - limit + 0.05 then
				cut += 1
				local less = over - limit
				p.Size -= V3(0, less, 0)
				p.CFrame *= CFrame.new(0, -less / 2, 0)
				over = limit
			end
			highest = math.max(highest, over)
		end
	end
	local height = highest + RING_GAP
	for _, ring in { { outer, height - 0.05 }, { inner, height } } do
		local p, h = ring[1] :: BasePart, ring[2] :: number
		p.Size = V3(h, p.Size.Y, p.Size.Z)
		p.CFrame = p.CFrame.Rotation + center + V3(0, h / 2, 0)
	end
	outer.CanCollide = true -- man steht darauf, statt mit den Füssen darin
end

local function settleRings(list: { { sign: Model, lobby: Instance } })
	local map = Workspace:WaitForChild((require(ReplicatedStorage.Shared.Config.Map) :: any).folderName, 60)
	local started = os.clock()
	while map and map:GetAttribute("BodenFertig") ~= true and os.clock() - started < 120 do
		task.wait(0.5)
	end
	for _, entry in list do
		local ok, err = pcall(TravelMenuService.settleRing, entry.sign, entry.lobby)
		if not ok then
			warn(`[Travel] Leuchtkreis {entry.sign.Name}: {err}`)
		end
		task.wait()
	end
end

local function findPlatform(place: any): Model?
	if place.kind == "age" then
		local map: any = require(services:WaitForChild("MapService") :: ModuleScript)
		return map.getZone("AgePortal", place.age)
	end
	local root = Workspace:FindFirstChild(Sky.folderName)
	for _, set in Sky.sets do
		if set.age == place.age and root then
			local folder = root:FindFirstChild(set.id)
			local lobby = if folder then folder:FindFirstChild("Lobby") else nil
			local stations = if lobby then lobby:FindFirstChild("Stations") else nil
			local found = if stations then stations:FindFirstChild("Rueckportal") else nil
			return if found and found:IsA("Model") then found else nil
		end
	end
	return nil
end

local function setup()
	local function folder(name: string, parent: Instance): Folder
		local old = parent:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local f = Instance.new("Folder")
		f.Name = name
		return f
	end
	local store, signs = folder(Cfg.templates, ReplicatedStorage), folder(Cfg.signs, Workspace)
	local rings: { { sign: Model, lobby: Instance } } = {}
	for _, place in Cfg.places do
		local ok, err = pcall(function()
			if place.kind == "sea" then
				-- im Meer steht das Kraken-Portal fest, hier kommen nur Vorlage und Schild dazu
				local lobby, frame = seaService.gate(place.age)
				local template = seaService.template(place)
				if lobby == nil or frame == nil or template == nil then
					warn(`[Travel] Unterwasser-Zone fehlt: {place.id}`)
					return
				end
				template.Parent = store
				gates[place.id] = frame
				table.insert(rings, { sign = TravelMenuService.buildSign(place, frame, signs), lobby = lobby })
				return
			end
			local model = findPlatform(place)
			local frame = if model then clearPlatform(model, place, store) else nil
			if frame == nil then
				warn(`[Travel] Sockel fehlt: {place.id}`)
				return
			end
			gates[place.id] = frame
			local sign = TravelMenuService.buildSign(place, frame, signs)
			local lobby = if model then model:FindFirstAncestor("Lobby") else nil
			if lobby then
				table.insert(rings, { sign = sign, lobby = lobby })
			end
		end)
		if not ok then
			warn(`[Travel] {place.id}: {err}`)
		end
	end
	store.Parent = ReplicatedStorage
	signs.Parent = Workspace
	task.spawn(settleRings, rings)
end

---------------------------------------------------------------------------
-- Sperren
---------------------------------------------------------------------------

--- Ort des Spielers als Ziel-ID.
local function whereIs(player: Player): string
	local sea = player:GetAttribute(Cfg.seaAttribute)
	if type(sea) == "string" then
		return "sea:" .. sea
	end
	local sky = player:GetAttribute("DrachenweltAge")
	if player:GetAttribute(ATTR_WORLD) ~= nil and type(sky) == "string" then
		return "sky:" .. sky
	end
	return "age:" .. Travel.getAge(player)
end

local function bossOf(age: string): string
	local fight = Trainers.get(age, Eggs.BOSS_STEP)
	return if fight and type(fight.name) == "string" then fight.name else "the boss"
end

local function previous(age: string): string?
	local index = table.find(Eggs.ageOrder, age)
	return if index then Eggs.ageOrder[index - 1] else nil
end

--- Ist das Ziel offen? Sonst der Grund für die Karte.
local function isOpen(player: Player, place: any): (boolean, string?)
	local text = Cfg.text
	if place.kind == "sea" and gates[place.id] == nil then
		return false, text.locked
	end
	if place.kind == "sea" and SeaRelease.testing() then
		return true, nil -- Studio-Test: für alle offen
	end
	if place.kind == "age" then
		local progress = if ageService then ageService.getProgress(player) else nil
		if progress and Eggs.isAgeOpen(progress, place.age) then
			return true, nil
		end
		local before = previous(place.age)
		return before == nil, if before then Cfg.fill(text.beat, { boss = bossOf(before) }) else nil
	end
	local state = if machineService then machineService.getState(player) else "hidden"
	if state == "hidden" then
		local count = Machine.requiredRebirths
		return false, Cfg.fill(text.rebirths, { count = count, now = math.min(count, tonumber(player:GetAttribute("Rebirths")) or 0) })
	elseif state ~= "open" then
		return false, Cfg.fill(text.beat, { boss = bossOf(Machine.bossAge) })
	end
	if not Dragons.live or Eggs.isAgeOpen(Dragons.savedProgress(PlayerData.getProfile(player)), place.age) then
		return true, nil
	end
	local before = previous(place.age)
	if before == nil then
		return true, nil
	end
	return false, Cfg.fill(text.beatWorld, { world = Cfg.byId["sky:" .. before].name })
end

---------------------------------------------------------------------------
-- Wählen und reisen
---------------------------------------------------------------------------

local function forget(player: Player)
	choices[player] = nil
	if player.Parent then
		player:SetAttribute(TARGET, nil)
	end
end

local function choose(player: Player, id: any): (boolean, string?)
	local place = if type(id) == "string" then Cfg.byId[id] else nil
	if place == nil or not Net.rateLimit(player, "Travel.Choose", 2) then
		return false, nil
	end
	local key = whereIs(player)
	if id == key then
		return false, Cfg.text.here
	end
	local open, reason = isOpen(player, place)
	if not open then
		return false, reason or Cfg.text.locked
	end
	if player:GetAttribute(ATTR_TRIP) ~= nil or Teleport.isBusy(player) then
		return false, Cfg.text.busy
	end
	local frame = gates[key]
	local _, root = Teleport.characterParts(player)
	if frame == nil or root == nil or (root.Position - frame.Position).Magnitude > Cfg.maxDistance then
		return false, Cfg.text.far
	end
	local current = choices[player]
	if current == nil or current.id ~= id or current.key ~= key then
		choices[player] = { id = id, key = key, readyAt = os.clock() + Cfg.build.ready, going = false }
		player:SetAttribute(TARGET, id)
	end
	local machine = place.kind == "sky" and string.sub(key, 1, 4) ~= "sea:"
	return true, if machine then Cfg.text.walkMachine else Cfg.text.walkPortal
end

local function go(player: Player, choice: Choice)
	local place = Cfg.byId[choice.id]
	if Teleport.isBusy(player) then
		tell(player, Cfg.text.busy, true)
		return
	end
	local open, reason = isOpen(player, place)
	if not open then
		forget(player)
		tell(player, reason or Cfg.text.locked)
		return
	end
	if place.kind == "sea" then
		if seaService.travel(player, place.age) then
			tell(player, Cfg.fill(Cfg.text.welcome, { name = place.name }))
		end
		forget(player)
		return
	end
	if place.kind == "sky" and string.sub(choice.key, 1, 4) == "sea:" then
		-- aus dem Meer ohne Kamerafahrt (die braucht die Zeitmaschine auf dem Sockel)
		if machineService.travelToSky(player, place.age) then
			seaService.left(player)
		end
		forget(player)
		return
	end
	if place.kind == "sky" then
		choice.going = true
		machineService.travel(player, place.age)
		return
	end
	player:SetAttribute(ATTR_WORLD, nil)
	player:SetAttribute("DrachenweltAge", nil)
	if Travel.teleportToAge(player, place.age) then
		seaService.left(player)
		tell(player, Cfg.fill(Cfg.text.welcome, { name = place.name }))
	end
	forget(player)
end

local function watch()
	local area = Cfg.enter
	while true do
		task.wait(area.every)
		for player, choice in table.clone(choices) do
			local ok, err = pcall(function()
				if player.Parent == nil then
					choices[player] = nil
				elseif choice.going then
					-- Kamerafahrt läuft: das Tor bleibt stehen, bis sie vorbei ist
					if player:GetAttribute(ATTR_TRIP) == nil then
						forget(player)
					end
				elseif whereIs(player) ~= choice.key then
					forget(player)
				elseif os.clock() >= choice.readyAt then
					local _, root = Teleport.characterParts(player)
					if root then
						local at = gates[choice.key]:PointToObjectSpace(root.Position)
						local late = os.clock() - choice.readyAt > Cfg.unused.seconds
						if at.Magnitude > (if late then Cfg.unused.near else Cfg.maxDistance) then
							forget(player) -- weggegangen: Tor weg, der Christbaum steht wieder da
						elseif math.abs(at.X) < area.x and math.abs(at.Z) < area.z and at.Y > -2 and at.Y < area.height then
							go(player, choice)
						end
					end
				end
			end)
			if not ok then
				warn(`[Travel] {err}`)
				forget(player)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function TravelMenuService:Start()
	notice = Net.event("Lobby", "Notice")
	machineService = require(services:WaitForChild("TimeMachineService") :: ModuleScript)
	ageService = require(services:WaitForChild("AgeService") :: ModuleScript)
	seaService = require(services:WaitForChild("SeaTravelService") :: ModuleScript)
	setup()

	Net.func("Travel", "GetState").OnServerInvoke = function(player: Player): any
		if not Net.rateLimit(player, "Travel.GetState", 3) then
			return nil
		end
		local places: { [string]: any } = {}
		for _, place in Cfg.places do
			local open, reason = isOpen(player, place)
			places[place.id] = { open = open, reason = reason }
		end
		return { here = whereIs(player), target = player:GetAttribute(TARGET), places = places }
	end
	Net.func("Travel", "Choose").OnServerInvoke = choose

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			forget(player)
		end)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		choices[player] = nil
		lastTell[player] = nil
	end)
	task.spawn(watch)
end

return TravelMenuService
