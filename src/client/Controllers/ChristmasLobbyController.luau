--!strict
--[[
	ChristmasLobbyController – Weihnachts-Lobby beim Client (21.12.2026, Wunsch des Nutzers). Alles hängt am Workspace-
	Attribut "ChristmasActive" (Config/Christmas.isActive): ist es weg, verschwindet hier alles sofort und das
	Reise-Portal steht wieder in voller Grösse auf dem Sockel.

	Gebaut wird nur die Lobby, in der man gerade ist (Bauteile: Shared/Modules/ChristmasLobby):
	  - Dino-Lobby: Christbaum mit Tor im Stamm auf dem Reise-Sockel, 7 Tages-Geschenke, Laden-Stand, Tannen,
	    Lichterketten, Schnee am Boden, leichter Schneefall. Handy-Modus: deutlich weniger Teile und Flocken.
	  - Drachen-Insel: Christbaum mit Portal wie in der Dino-Lobby (22.12.2026, Wunsch des Nutzers), Weihnachts-Hütte, zwei
	    Tannen mit Lichtern, ein paar Geschenke und Schneefall.
	  - Unterwasserwelt: nur die Weihnachts-Hütte.
	  - Santas Schlitten (Shared/Modules/ChristmasFlight) fliegt hoch über die Lobby und wirft die Geschenke ab.
	  - Fallende Geschenke (ChristmasDropService): Flug am Fallschirm, Liegen, Aufheben mit "+2 🎁".

	Laden: Zone "Christmas". Hinlaufen oder E öffnet MenuController.open("Christmas").
	Tages-Geschenke: Hinlaufen oder Antippen ruft Christmas.ClaimDaily, der Server entscheidet.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Modules = Shared:WaitForChild("Modules")
local Cfg: any = require(ConfigFolder:WaitForChild("Christmas") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local Travel: any = require(ConfigFolder:WaitForChild("Travel") :: ModuleScript)
local Machine: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local LobbyConfig: any = require(ConfigFolder:WaitForChild("Lobby") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local DeviceMode: any = require(Modules:WaitForChild("DeviceMode") :: ModuleScript)
local Decor: any = require(Modules:WaitForChild("ChristmasLobby") :: ModuleScript)
local Flight: any = require(Modules:WaitForChild("ChristmasFlight") :: ModuleScript)

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local localPlayer = Players.LocalPlayer
local ZONE = "Christmas"

local ChristmasLobbyController = {}

local STAND = Decor.standAt.age
local FIRS = Decor.firs
local LANTERN = 33 -- Laternen stehen in jeder Lobby bei x, z = ±33, Mast 9.8 hoch
local DAILY_RADIUS = 14.4
--- Tag 1..7 von ganz links (hinten) nach rechts, Winkel ab der Vorderseite. Der Weg zum Tor (11 breit) bleibt frei.
local DAILY_ANGLES = { -101, -78, -55, -31, 31, 57, 84 }
local SNOW_PERIOD, SNOW_SECONDS = 240, 170

type Built = {
	key: string, phone: boolean, folder: Folder, origin: Vector3, floor: number,
	bulbs: { { BasePart } }, daily: { any }, shop: { any }, snow: ParticleEmitter?, snowPart: BasePart?, dead: boolean, tree: boolean,
	treeFolder: Folder?, frame: CFrame?,
}
local built: Built? = nil
local hidden = false
local treeGone = false -- 22.12.2026: ein gewähltes Portal steht auf dem Sockel, der Baum ist solange weg
local state: any = nil
local connections: { RBXScriptConnection } = {}

local function controller(name: string): any
	local module = (script.Parent :: Instance):FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		return if ok then result else nil
	end
	return nil
end

local function sound(key: string, volume: number?, pitch: number?)
	local s = controller("SoundController")
	if s then
		pcall(s.play, key, { volume = volume, pitch = pitch })
	end
end

local function notify(text: string)
	local lobby = controller("LobbyController")
	if lobby then
		pcall(lobby.notify, text)
	end
end

local function rootPart(): BasePart?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

--- Ort des Spielers (gleiche Regel wie TimeMachineController): "age:Trias", "sky:Trias" oder "sea:Trias".
local function whereIs(): string
	local sea = localPlayer:GetAttribute(Travel.seaAttribute)
	if type(sea) == "string" then
		return "sea:" .. sea
	end
	local sky = localPlayer:GetAttribute("DrachenweltAge")
	if localPlayer:GetAttribute(Machine.attributes.world) ~= nil and type(sky) == "string" then
		return "sky:" .. sky
	end
	return "age:" .. tostring(localPlayer:GetAttribute("Age"))
end

local function gateFrame(key: string): CFrame?
	local folder = Workspace:FindFirstChild(Travel.signs)
	for _, sign in if folder then folder:GetChildren() else {} do
		if sign:GetAttribute("Place") == key then
			local frame = sign:GetAttribute("GateFrame")
			return if typeof(frame) == "CFrame" then frame else nil
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Plätze suchen
---------------------------------------------------------------------------

local function rayParams(folder: Instance): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	params.FilterDescendantsInstances = list
	return params
end

--- Ebener Boden für ein Rechteck w × d um (x, z)? Rückgabe Bodenhöhe oder nil.
local function flat(params: RaycastParams, at: Vector3, w: number, d: number, tolerance: number): number?
	local height: number? = nil
	for _, o in { { 0, 0 }, { -0.5, -0.5 }, { 0.5, -0.5 }, { -0.5, 0.5 }, { 0.5, 0.5 } } do
		local hit = Workspace:Raycast(at + V3(o[1] * w, 45, o[2] * d), V3(0, -60, 0), params)
		if hit == nil or hit.Normal.Y < 0.98 then
			return nil
		end
		if height == nil then
			height = hit.Position.Y
		elseif math.abs(hit.Position.Y - height) > tolerance then
			return nil
		end
	end
	return height
end

local function clear(folder: Instance, at: Vector3, size: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	return #Workspace:GetPartBoundsInBox(CF(at + V3(0, size.Y / 2 + 0.6, 0)), size, params) == 0
end

---------------------------------------------------------------------------
-- Tages-Geschenke
---------------------------------------------------------------------------

local GOLD = Color3.fromHex("FFC531")
local opening: number? = nil
local claiming = false
local claimAgainAt = 0

--- Schild hängt am unsichtbaren, aufrechten Feld (der Versatz rechnet in den Achsen des Teils).
local function dailyLabel(parent: BasePart, height: number): (BillboardGui, TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "TagSchild"
	gui.Size = UDim2.fromScale(5.4, 2.3)
	gui.StudsOffsetWorldSpace = V3(0, height, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	gui.Adornee = parent
	local function line(y: number, h: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position, t.Size = UDim2.fromScale(0, y), UDim2.fromScale(1, h)
		t.Font, t.TextScaled = Enum.Font.LuckiestGuy, true
		t.TextColor3 = color
		t.Text = ""
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness = Color3.fromHex("0C0C18"), 2.5
		stroke.Parent = t
		t.Parent = gui
		return t
	end
	local title, sub = line(0, 0.56, Color3.new(1, 1, 1)), line(0.58, 0.4, Color3.fromHex("BFE6FF"))
	gui.Parent = parent
	return gui, title, sub
end

local function waitText(seconds: number): string
	local minutes = math.max(1, math.ceil(seconds / 60))
	return if minutes >= 60 then `in {math.floor(minutes / 60)}h {minutes % 60}m` else `in {minutes}m`
end

--- Wie viele Geschenke dieser Runde sind offen, welches ist heute dran (nil = heute schon geholt)?
local function dailyProgress(): (number, number?)
	local daily = if type(state) == "table" then state.daily else nil
	if type(daily) ~= "table" then
		return 0, nil
	end
	local index = math.clamp(tonumber(daily.index) or 1, 1, #Cfg.daily)
	if daily.ready == true then
		return index - 1, index
	end
	-- Tag 7 geholt: der Zähler steht wieder auf 1, bis morgen bleiben alle offen
	if index == 1 then
		return #Cfg.daily, nil
	end
	return index - 1, nil
end

local function refreshDaily()
	local b = built
	if b == nil then
		return
	end
	local open, today = dailyProgress()
	if state == nil then
		open, today = 0, nil
	end
	local left = 0
	if state and type(state.daily) == "table" then
		left = (tonumber(state.daily.nextAt) or 0) - Workspace:GetServerTimeNow()
	end
	for i, d in b.daily do
		local isToday = i == today
		local isOpen = i <= open
		if opening ~= i then
			d.present.model:PivotTo(d.frame)
			d.present.setOpen(if isOpen then 1 else 0)
		end
		d.today = isToday
		-- Platz für das gewählte Portal: nur das heutige Geschenk bleibt stehen, bis man es holt
		d.folder.Parent = if treeGone and not isToday and opening ~= i then nil else b.folder
		d.plate.Color = if isToday then Color3.fromHex("D9920F") else Color3.fromHex("9FB4D0")
		d.plate.Material = if isToday then Enum.Material.Neon else Enum.Material.SmoothPlastic
		d.light.Enabled = isToday
		d.sparks.Enabled = isToday
		d.title.Text = `DAY {i}`
		d.title.TextColor3 = if isToday then Color3.fromHex("FFD23C") else Color3.new(1, 1, 1)
		d.gui.MaxDistance = if isToday then 130 elseif isOpen then 22 else 36
		d.sub.Text = if isOpen then "OPENED" elseif isToday then "OPEN ME!" elseif state ~= nil and today == nil and i == open + 1 and left > 0 then waitText(left) else ""
	end
end

local function claim()
	local b = built
	local _, today = dailyProgress()
	if claiming or b == nil or today == nil or os.clock() < claimAgainAt or localPlayer:GetAttribute("InBattle") == true then
		return
	end
	local d = b.daily[today]
	if d == nil then
		return
	end
	claiming = true
	opening = today
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.func("Christmas", "ClaimDaily"):InvokeServer()
		end)
		claimAgainAt = os.clock() + 4
		if not ok or type(result) ~= "table" or result.ok ~= true then
			opening = nil
			claiming = false
			if ok and type(result) == "table" then
				if type(result.state) == "table" then
					state = result.state
				end
				if type(result.message) == "string" and result.message ~= "" then
					notify(result.message)
				end
			end
			refreshDaily()
			return
		end
		if type(result.state) == "table" then
			state = result.state
		end
		-- Deckel springt auf, Funken fliegen
		if not b.dead then
			d.present.model:PivotTo(d.frame)
			sound("bannerPop", 0.9, 1.1)
			d.sparks:Emit(26)
			local began = os.clock()
			while not b.dead do
				local u = math.min(1, (os.clock() - began) / 0.45)
				local y = u - 1
				d.present.setOpen(1 + 2.7 * y * y * y + 1.7 * y * y)
				if u >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
			d.sparks:Emit(30)
		end
		opening = nil
		claiming = false
		refreshDaily()
		local reward = if type(result.reward) == "table" then result.reward else {}
		-- 21.12.2026 (Wunsch des Nutzers): Fenster mit den genauen Mengen zuerst; ein Ei öffnet sich erst beim Klick
		local texts = if type(reward.texts) == "table" and #reward.texts > 0 then reward.texts else string.split(tostring(reward.text or ""), " + ")
		local eggs = tonumber(reward.eggs) or 0
		local function openEggs()
			task.spawn(pcall, function()
				Net.func("Christmas", "OpenEggs"):InvokeServer()
			end)
		end
		local shown = pcall(function()
			local kit = require((script.Parent :: any).Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
			kit.reward({
				title = if reward.big then "BIG GIFT!" else `DAY {reward.index or today} GIFT!`,
				icon = "gift",
				texts = texts,
				buttonText = if eggs > 1 then "Open eggs!" elseif eggs == 1 then "Open egg!" else nil,
				autoClose = if eggs > 0 then 0 else nil,
				onClose = if eggs > 0 then openEggs else nil,
			})
		end)
		if not shown then
			sound("reward", 0.8)
			notify(tostring(reward.text or ""))
			if eggs > 0 then
				openEggs()
			end
		end
	end)
end

local function buildDaily(b: Built, frame: CFrame)
	for i = 1, #Cfg.daily do
		local a = math.rad(DAILY_ANGLES[i] or 0)
		local at = frame * CF(math.sin(a) * -DAILY_RADIUS, 0.12, -math.cos(a) * DAILY_RADIUS)
		at = CFrame.lookAt(at.Position, V3(frame.X, at.Y, frame.Z)) * ANG(0, math.pi, 0)
		local size = 1.7 + (i - 1) * 0.3
		local folder = Instance.new("Folder")
		folder.Name = "Tag" .. i
		folder.Parent = b.folder
		local plate = Decor.disc(folder, "TagPlatte", size * 0.78 + 0.55, 0.26, at * CF(0, 0.05, 0), GOLD)
		local base = at * CF(0, 0.18, 0)
		local paper = if i == #Cfg.daily then Decor.goldPaper else Decor.papers[(i - 1) % 5 + 1]
		local present = Decor.present(folder, base, size, paper)
		present.model.Name = "TagesGeschenk" .. i
		local hit = Decor.part(folder, "TagFeld", V3(size * 1.5, size * 1.7, size * 1.5), base * CF(0, size * 0.8, 0), GOLD, { transparency = 1 })
		hit.CanQuery = true
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 34
		click.Parent = hit
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = Color3.fromHex("FFD98A"), 12, 1.5, false, false
		light.Parent = hit
		local sparks = Decor.sparkle(hit, Color3.fromHex("FFE28A"), 9, 0.55)
		sparks.Enabled = false
		local gui, title, sub = dailyLabel(hit, present.height + 1.5 - size * 0.8)
		b.daily[i] = { folder = folder, present = present, frame = base, plate = plate, light = light, sparks = sparks, gui = gui, title = title, sub = sub, today = false }
		click.MouseClick:Connect(function()
			local open, today = dailyProgress()
			if i == today then
				claim()
			elseif i > open then
				notify(`Day {i}: {Cfg.daily[i].text}`)
			end
		end)
	end
	refreshDaily()
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function snowfall(b: Built, amount: number)
	local box = Decor.part(b.folder, "Schneewolke", V3(100, 1, 100), CF(b.origin + V3(0, 40, 0)), Color3.new(1, 1, 1), { transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flocken"
	e.Texture = "rbxasset://textures/particles/SquareParticle.png"
	e.Color = ColorSequence.new(Color3.fromHex("E4EEFB"))
	e.LightInfluence, e.LightEmission = 0.5, 0.1
	e.Size = NumberSequence.new(0.2, 0.26)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.15), NumberSequenceKeypoint.new(0.88, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed = NumberRange.new(4.5, 6.5)
	e.Lifetime = NumberRange.new(6, 8)
	e.Acceleration = V3(0.5, 0, 0.25)
	e.SpreadAngle = Vector2.new(14, 14)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.Rate = amount
	e:SetAttribute("Menge", amount)
	e.Parent = box
	b.snow, b.snowPart = e, box
end

local function prompt(): any
	return { name = LobbyConfig.prompt.name, action = "Open", object = "Christmas Shop" }
end

--- Weihnachts-Hütte an diesem Ort, Lage aus ChristmasLobby.standAt.
local function buildShop(b: Built)
	local at = Decor.standFrame(b.key)
	if at == nil then
		return
	end
	local shop = Decor.stand(b.folder, at, prompt(), b.phone, Decor.kind(b.key) == "sky") -- 22.12.2026: Drachenwelt mit eigenem Ei
	b.shop = shop.movers
	for i, group in shop.bulbs do
		for _, bulb in group do
			table.insert(b.bulbs[i], bulb)
		end
	end
end

--- Christbaum auf dem Sockel, eigener Ordner, damit showTree ihn wegnehmen kann.
local function buildTree(b: Built, frame: CFrame): Folder
	local treeFolder = Instance.new("Folder")
	treeFolder.Name = "Baum"
	treeFolder.Parent = if treeGone then nil else b.folder
	b.treeFolder, b.frame = treeFolder, frame
	b.bulbs = Decor.tree(treeFolder, frame, b.phone).bulbs
	b.tree = true
	Decor.platformSnow(b.folder, frame)
	return treeFolder
end

--- Dino-Lobby. `pause` gibt zwischen den Schritten ein Bild frei (false = abbrechen).
local function buildAge(b: Built, frame: CFrame, pause: () -> boolean)
	local o, folder, phone = b.origin, b.folder, b.phone
	local treeFolder = buildTree(b, frame)
	buildDaily(b, frame)
	if not pause() then
		return
	end
	buildShop(b)

	-- Lichterketten vom Baum zu den vier Laternen
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local from = frame.Position + V3(sx * 8.4, 21.4, sz * 8.4)
			-- hinten links steht die Hütte statt der Laterne: Kette an ihren Giebel
			local to = o + V3(sx * LANTERN, 9.9, sz * LANTERN)
			if sx < 0 and sz > 0 then
				to = o + V3(STAND.x, 18.6, STAND.z - 9)
			end
			local bulbs = Decor.chain(treeFolder, from, to, if phone then 5 else 10, 2.4)
			for i, bulb in bulbs do
				table.insert(b.bulbs[i % 5 + 1], bulb)
			end
		end
	end
	if not pause() then
		return
	end

	local params = rayParams(folder)
	local placed, limit = 0, if phone then 4 else 9
	for _, f in FIRS do
		if placed >= limit then
			break
		end
		if (b.key == "age:Eiszeit" or b.key == "age:Kreide") and f[1] == -77 then
			continue -- dort steht das Gruppen-Schild (Config/Group)
		end
		local at = o + V3(f[1], 0, f[2])
		local y = flat(params, at, 3, 3, 0.3)
		if y and math.abs(y - o.Y) < 1.6 and clear(folder, V3(at.X, y, at.Z), V3(5.4, 7, 5.4) * f[3]) then
			placed += 1
			Decor.fir(folder, CF(at.X, y, at.Z) * ANG(0, placed * 0.7, 0), f[3], phone, not phone)
			local paper = Decor.papers[placed % 5 + 1]
			local side = at + V3(if f[1] > 0 then -2.6 else 2.6, 0, -1.8) * f[3]
			local gy = flat(params, side, 1.6, 1.6, 0.1)
			if gy and not phone then
				Decor.present(folder, CF(side.X, gy, side.Z) * ANG(0, placed, 0), 1.3, paper)
			end
		end
	end
	if not pause() then
		return
	end

	-- Schnee in Flecken: auf dem Platz und auf den Stufen der Eier-Tribüne, nie auf Kanten
	local rng = Random.new(31)
	local want, tries = if phone then 10 else 28, 0
	while want > 0 and tries < 160 do
		tries += 1
		local tribune = tries % 4 == 0
		local x = rng:NextNumber(-78, 78)
		local z = if tribune then rng:NextNumber(-95, -61) else rng:NextNumber(-54, 40)
		local w, d = rng:NextNumber(5, 12), rng:NextNumber(4, 8)
		local nearSign = (x - 22.7) ^ 2 + (z + 26.6) ^ 2 < 100
		local nearShop = (x - STAND.x) ^ 2 + (z - STAND.z) ^ 2 < Decor.standRadius ^ 2
		if x * x + z * z > 27 * 27 and not nearSign and not nearShop and not (math.abs(x) < 9 and math.abs(z + 40) < 9) then
			local y = flat(params, o + V3(x, 0, z), w, d, 0.12)
			if y then
				want -= 1
				Decor.patch(folder, CF(o.X + x, y, o.Z + z), w, d, 0.03 + (tries % 5) * 0.012)
			end
		end
		if tries % 20 == 0 and not pause() then
			return
		end
	end
	-- Schneehauben: Balken der Bestenlisten, Fusions-Maschine
	for _, c in { { -68, 32 }, { 98, 0 } } do
		local hit = Workspace:Raycast(o + V3(c[1], 60, c[2]), V3(0, -56, 0), params)
		local p = hit and hit.Instance
		if p and p:IsA("Part") and p.Shape == Enum.PartType.Block and p.CFrame.UpVector.Y > 0.99 and p.Size.X < 50 then
			Decor.cap(folder, p.CFrame * CF(0, p.Size.Y / 2, 0), p.Size.X, p.Size.Z)
		end
	end
	-- In der Eiszeit schneit es schon (AgeAtmosphereController)
	if b.key ~= "age:Eiszeit" then
		snowfall(b, if phone then 24 else 126) -- 22.12.2026 (Wunsch des Nutzers: stärker): vorher 12 / 42
	end
end

--- Drachen-Insel und Unterwasserwelt: Hütte, auf der Insel dazu der Christbaum und dezenter Schmuck daneben.
local function buildWorld(b: Built, frame: CFrame)
	if Decor.kind(b.key) == "sky" then
		buildTree(b, frame)
	end
	buildShop(b)
	if Decor.kind(b.key) == "sea" then
		return
	end
	local params = rayParams(b.folder)
	for i, sx in { -1, 1 } do
		local at = (frame * CF(sx * 27, 0, 11)).Position
		local hit = Workspace:Raycast(at + V3(0, 14, 0), V3(0, -24, 0), params)
		if hit and hit.Normal.Y > 0.95 then
			local ground = CF(hit.Position)
			Decor.fir(b.folder, ground * ANG(0, sx * 0.4, 0), 1.25, b.phone, true)
			for q = 1, if b.phone then 1 else 3 do
				Decor.present(b.folder, ground * CF(-sx * (2.6 + q * 0.9), 0, (q - 2) * 2.1) * ANG(0, q, 0), 1.1 + q * 0.25, Decor.papers[(i * 2 + q) % 5 + 1])
			end
		end
	end
	if b.key ~= "sky:Eiszeit" then
		snowfall(b, if b.phone then 16 else 66) -- 22.12.2026: vorher 8 / 22
	end
end

--- Bänke am Platz der Hütte, solange sie steht (Instanz -> alter Parent). Mehrmals, falls die Karte noch lädt.
local taken: { [Instance]: Instance } = {}
local CLEAR_AFTER = { 0, 3, 10, 30 }
local clearStep, builtAt = 1, 0
local function clearBenches(key: string)
	local wait = CLEAR_AFTER[clearStep]
	if wait and os.clock() - builtAt >= wait then
		clearStep += 1
		Decor.clearSite(key, taken)
	end
end

local function teardown()
	Decor.restoreSite(taken)
	local b = built
	if b == nil then
		return
	end
	built = nil
	b.dead = true
	opening = nil
	Decor.treeAt = nil
	b.folder:Destroy()
	if b.treeFolder then
		b.treeFolder:Destroy()
	end
	for _, d in b.daily do
		d.folder:Destroy()
	end
end

local function build(key: string, frame: CFrame, phone: boolean)
	teardown()
	local folder = Instance.new("Folder")
	folder.Name = "WeihnachtsLobby"
	local world = Decor.kind(key) ~= "age"
	local origin: Vector3 = Decor.origin(key) or frame.Position - V3(0, 3.25, 0)
	local b: Built = {
		key = key, phone = phone, folder = folder, origin = origin, floor = origin.Y,
		bulbs = { {}, {}, {}, {}, {} }, daily = {}, shop = {}, snow = nil, snowPart = nil, dead = false, tree = false,
	}
	built = b
	clearStep, builtAt = 1, os.clock()
	folder.Parent = if hidden then nil else Workspace
	if Decor.kind(key) ~= "sea" then
		Decor.treeAt = key
	end
	task.spawn(function()
		local ok, err = pcall(function()
			if world then
				buildWorld(b, frame)
			else
				buildAge(b, frame, function()
					RunService.Heartbeat:Wait()
					return not b.dead
				end)
			end
		end)
		if not ok and not b.dead then
			warn("[ChristmasLobby] " .. tostring(err))
		end
	end)
end

--- Baum (mit Lichterketten) weg oder wieder da, mit einer Schneewolke. Die Tages-Geschenke gehen mit (ausser dem
--- heutigen, solange es noch zu ist), Hütte und Schnee bleiben.
local function showTree(visible: boolean)
	if treeGone == not visible then
		return
	end
	treeGone = not visible
	local b = built
	local treeFolder = if b then b.treeFolder else nil
	if b == nil or b.dead or treeFolder == nil or b.frame == nil then
		return
	end
	treeFolder.Parent = if visible then b.folder else nil
	refreshDaily()
	local cloud = Decor.part(b.folder, "Baumwolke", V3(16, 36, 16), b.frame * CF(0, 19, 0), Color3.new(1, 1, 1), { transparency = 1 })
	local flakes = Decor.sparkle(cloud, Color3.fromHex("E4EEFB"), 0, 1.6)
	flakes.Texture = "rbxasset://textures/particles/SquareParticle.png"
	flakes.Speed = NumberRange.new(3, 9)
	flakes:Emit(if b.phone then 60 else 160)
	task.delay(2, function()
		cloud:Destroy()
	end)
end

--- Soll-Zustand herstellen (jede halbe Sekunde und bei jeder Änderung).
local function refresh()
	if not Cfg.isActive() then
		teardown()
		return
	end
	local key = whereIs()
	local frame = gateFrame(key)
	local root = rootPart()
	if frame == nil then
		teardown()
		return
	end
	-- im Park oder sonst weit weg: abbauen, bis man wieder da ist
	if root then
		local distance = (root.Position - frame.Position).Magnitude
		if distance > (if built and built.key == key then 900 else 700) then
			teardown()
			return
		end
	elseif built == nil then
		return
	end
	local phone = DeviceMode.isPhone()
	if built == nil or built.key ~= key or built.phone ~= phone then
		build(key, frame, phone)
	end
	clearBenches(key)
end

---------------------------------------------------------------------------
-- Fallende Geschenke
---------------------------------------------------------------------------

type Falling = { data: any, model: Model?, chute: Model?, mark: BasePart?, landed: boolean, seed: number, ground: Vector3? }
local drops: { [number]: Falling } = {}
--- 22.12.2026: schon verschwundene Geschenke. Beim Beitreten kann die Liste (GetAll) nach der Meldung "Gone" ankommen,
--- dann blieb ein Geschenk mit "Collect!" für immer liegen.
local goneIds: { [number]: boolean } = {}
--- Sichtbarer Boden unter dem Geschenk (Schnee und Fliesen liegen über dem Punkt des Servers).
local function groundOf(f: Falling): Vector3
	local d = f.data
	local b = built
	return d.position + V3(0, Decor.floorLift(d.place, d.position, if d.golden then 3.2 else 2.5, if b then b.folder else nil), 0)
end
local dropFolder: Folder? = nil
--- 22.12.2026 (Wunsch des Nutzers): deutlich zeigen, dass man Geschenke einsammeln kann. Jedes trägt "Collect!" ohne Anzahl
--- (die ersten drei grösser), und solange man noch keines hat, kommt höchstens zweimal eine Meldung.
local LEARN = 3
local collected = 0
local hints, nextHint = 0, 0

local function dropParent(): Folder
	local folder = dropFolder
	if folder == nil or folder.Parent == nil then
		folder = Instance.new("Folder")
		folder.Name = "FallendeGeschenke"
		folder.Parent = Workspace
		dropFolder = folder
	end
	return folder :: Folder
end

local function hideDrop(f: Falling)
	if f.model then
		f.model:Destroy()
	end
	if f.mark then
		f.mark:Destroy()
	end
	f.model, f.chute, f.mark, f.landed = nil, nil, nil, false
end

local function showDrop(f: Falling)
	local d = f.data
	local made = Decor.drop(dropParent(), d.golden == true, d.id)
	f.model, f.chute, f.landed = made.model, made.chute, false
	local ground = groundOf(f)
	f.ground = ground
	local mark = Decor.disc(dropParent(), "Landeplatz", if d.golden then 2.4 else 1.7, 0.12, CF(ground + V3(0, 0.12, 0)), if d.golden then GOLD else Color3.fromHex("D8E6FA"))
	mark.Material = Enum.Material.Neon
	mark.Transparency = 0.6
	f.mark = mark
end

--- Gelandet: goldener Leuchtkreis am Boden und "Collect!" darüber (nur aus der Nähe zu sehen).
local function markLanded(f: Falling)
	local d = f.data
	if f.mark then
		f.mark:Destroy()
	end
	local ground = groundOf(f)
	f.ground = ground
	local mark = Decor.disc(dropParent(), "Leuchtkreis", if d.golden then 3.4 else 2.7, 0.12, CF(ground + V3(0, 0.12, 0)), GOLD)
	mark.Material = Enum.Material.Neon
	mark.Transparency = 0.45
	f.mark = mark
	local learn = collected < LEARN
	local gui = Instance.new("BillboardGui")
	gui.Name = "Collect"
	gui.Size = UDim2.fromScale(if learn then 7.5 else 5, if learn then 2 else 1.4)
	-- 22.12.2026: deutlich über dem Geschenk. Der Leuchtkreis ist ein gekippter Zylinder, StudsOffsetWorldSpace dreht sich mit
	-- ihm: die Schrift lag darum neben dem Geschenk im Boden. Ein Attachment sitzt sicher darüber.
	local above = Instance.new("Attachment")
	above.Name = "CollectAt"
	above.Parent = mark
	above.WorldPosition = ground + V3(0, (if d.golden then 5.4 else 4) + (if learn then 0.9 else 0.4), 0)
	gui.MaxDistance = if learn then 90 else 55
	gui.LightInfluence = 0
	gui.Adornee = above
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font, text.TextScaled = Enum.Font.LuckiestGuy, true
	text.Text = "Collect!"
	text.TextColor3 = Color3.fromHex("FFD23C")
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = Color3.fromHex("0C0C18"), 2.5
	stroke.Parent = text
	text.Parent = gui
	gui.Parent = mark
	if collected == 0 and hints < 2 and os.clock() >= nextHint then
		hints += 1
		nextHint = os.clock() + 90
		notify(Cfg.texts.collectHint)
	end
end

local function stepDrops(now: number)
	local pulse = 0.5 + math.sin(now * 4 % (2 * math.pi)) * 0.2
	local b = built
	local place = if b and not hidden then b.key else nil
	for _, f in drops do
		local d = f.data
		if now > d.goneAt + 1.5 then
			hideDrop(f) -- die Meldung "Gone" kam nie an
			drops[d.id] = nil
			continue
		end
		if d.place ~= place or now < d.releaseAt then
			if f.model then
				hideDrop(f)
			end
			continue
		end
		if f.model == nil then
			showDrop(f)
		end
		local model = f.model :: Model
		if not f.landed then
			local left = d.landsAt - now
			if left <= 0 then
				f.landed = true
				if f.chute then
					f.chute:Destroy()
					f.chute = nil
				end
				markLanded(f)
				model:PivotTo(CF((f.ground or d.position) + V3(0, 0.04, 0)) * ANG(0, f.seed, 0))
			else
				local sway = math.min(1, left / 1.5)
				local t = now * 1.7 + f.seed
				local path = (f.ground or d.position):Lerp(d.from, math.clamp(left / d.fall, 0, 1))
				model:PivotTo(CF(path + V3(math.sin(t) * 1.6 * sway, 0, math.cos(t * 0.8) * 1.2 * sway))
					* ANG(0, f.seed + math.sin(t * 0.5) * 0.5, math.sin(t) * 0.16 * sway))
			end
		elseif f.mark then
			f.mark.Transparency = pulse
		end
	end
end

--- Aufgehoben: Geschenk fliegt in die Figur. Liegen geblieben: schrumpft weg.
local function onGone(info: any)
	if type(info) ~= "table" then
		return
	end
	if type(info.id) == "number" then
		goneIds[info.id] = true
	end
	local f = drops[info.id]
	if f == nil then
		return
	end
	drops[info.id] = nil
	local model = f.model
	if f.mark then
		f.mark:Destroy()
	end
	local mine = info.userId == localPlayer.UserId
	if mine then
		collected += 1
		local golden = f.data.golden == true
		-- 22.12.2026: nur das Kling (das Ploppen beim goldenen klang wie Klatschen). Tonhöhe tiefer als vorher (1.2),
		-- dort lag der Ton über 15 kHz und war auf vielen Lautsprechern nicht zu hören.
		sound("presentPickup", if golden then 1.1 else 0.9, if golden then 0.8 else 0.95)
	end
	if model == nil then
		return
	end
	local player = if info.userId then Players:GetPlayerByUserId(info.userId) else nil
	task.spawn(function()
		local began, from = os.clock(), model:GetPivot()
		while model.Parent do
			local u = (os.clock() - began) / 0.22
			if u >= 1 then
				break
			end
			local character = player and player.Character
			local target = if character then character:GetPivot() else from
			model:ScaleTo(math.max(0.06, 1 - u))
			model:PivotTo(CF(from.Position:Lerp(target.Position, u * u)) * from.Rotation)
			RunService.Heartbeat:Wait()
		end
		model:Destroy()
	end)
end

local function clearDrops()
	for _, f in drops do
		hideDrop(f)
	end
	table.clear(drops)
	if dropFolder then
		dropFolder:Destroy()
		dropFolder = nil
	end
end

local function onSpawn(data: any)
	if type(data) == "table" and type(data.id) == "number" and typeof(data.position) == "Vector3" and typeof(data.from) == "Vector3" and drops[data.id] == nil and not goneIds[data.id] then
		drops[data.id] = { data = data, model = nil, chute = nil, mark = nil, landed = false, seed = data.id * 1.3 % 6.28 }
	end
end

---------------------------------------------------------------------------
-- Santas Schlitten
---------------------------------------------------------------------------

local flight: any = nil -- Flug über die eigene Lobby
local flights: { [string]: any } = {}
local sleigh: any = nil
local sleighPhone = false

local function endFlight(forGood: boolean)
	if sleigh and flight then
		sleigh.hide()
	end
	flight = nil
	if sleigh and forGood then
		sleigh.destroy()
		sleigh = nil
	end
end

local function onFlight(data: any)
	if type(data) == "table" and type(data.place) == "string" and typeof(data.origin) == "Vector3" and type(data.startAt) == "number" then
		flights[data.place] = data
	end
end

local function stepFlight(now: number)
	local b = built
	local current = if b and not hidden then flights[b.key] else nil
	if b == nil or current == nil or now >= current.startAt + current.seconds or localPlayer:GetAttribute("InBattle") == true then
		if flight then
			endFlight(b == nil)
		end
		return
	end
	if now < current.startAt then
		return
	end
	if sleigh == nil or sleighPhone ~= b.phone then
		endFlight(true)
		sleighPhone = b.phone
		sleigh = Flight.build(b.phone)
	end
	if flight ~= current then
		flight = current
		sleigh.move(current, now)
		sleigh.folder.Parent = Workspace
	else
		sleigh.move(current, now)
	end
end

---------------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------------

local twinkle, blinkAt, slowAt, askAt = 0, 0, 0, 0
local function requestState()
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.func("Christmas", "GetState"):InvokeServer()
		end)
		if ok and type(result) == "table" then
			state = result
			refreshDaily()
		end
	end)
end

local function step()
	local clock = os.clock()
	if next(drops) ~= nil then
		stepDrops(Workspace:GetServerTimeNow())
	end
	if flight or next(flights) ~= nil then
		stepFlight(Workspace:GetServerTimeNow())
	end
	local b = built
	if b == nil or hidden then
		return
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else b.origin
	-- heutiges Geschenk wackelt kurz alle zwei Sekunden
	for i, d in b.daily do
		if d.today and opening ~= i then
			local u = clock % 2 / 0.7
			if u < 1.15 then
				local k = if u < 1 then math.sin(u * math.pi) else 0
				d.present.model:PivotTo(d.frame * CF(0, k * 0.55, 0) * ANG(0, 0, math.sin(u * math.pi * 6) * 0.09 * k))
			end
		end
	end
	-- Hütte: Stern und Ei drehen sich langsam, der Dino wippt
	if #b.shop > 0 and (eye - b.shop[1].pivot.Position).Magnitude < 140 then
		for _, m in b.shop do
			local turn = if m.kind == "star" then ANG(0, clock * 0.9 % (2 * math.pi), 0)
				elseif m.kind == "egg" then ANG(0, clock * 0.5 % (2 * math.pi), 0)
				else CF(0, math.abs(math.sin(clock * 2.2)) * 0.14, 0) * ANG(0, math.sin(clock * 0.8) * 0.12, math.sin(clock * 2.2) * 0.035)
			for _, p in m.parts do
				p.part.CFrame = m.pivot * turn * p.rest
			end
		end
	end
	-- Schnee folgt der Kamera, im Kampf und bei Kamerafahrten aus. Es schneit oft ein wenig: knapp 3 von 4 Minuten,
	-- sanft ein- und ausgeblendet, für alle gleichzeitig (Serverzeit).
	if b.snow and b.snowPart and camera then
		local t = Workspace:GetServerTimeNow() % SNOW_PERIOD
		local amount = if Workspace:GetAttribute("XmasSnowTest") == true then 1 else math.clamp(math.min(t, SNOW_SECONDS - t) / 15, 0, 1) -- XmasSnowTest: Admin-Panel
		b.snow.Rate = b.snow:GetAttribute("Menge") * amount
		local show = amount > 0 and localPlayer:GetAttribute("InBattle") ~= true and camera.CameraType ~= Enum.CameraType.Scriptable
			and math.abs(eye.Y - b.floor) < 90
		if b.snow.Enabled ~= show then
			b.snow.Enabled = show
		end
		b.snowPart.CFrame = CF(eye.X, math.max(eye.Y, b.floor + 8) + 22, eye.Z)
	end
	-- Lichterketten: eine von fünf Gruppen ist jeweils dunkel
	if clock >= blinkAt then
		blinkAt = clock + (if b.phone then 1.1 else 0.55)
		if (eye - b.origin).Magnitude < 260 then
			for index, group in b.bulbs do
				local dim = index - 1 == twinkle
				for _, bulb in group do
					bulb.Material = if dim then Enum.Material.SmoothPlastic else Enum.Material.Neon
				end
			end
			twinkle = (twinkle + 1) % 5
		end
	end
	-- Tages-Geschenk: hinlaufen genügt
	if clock >= slowAt then
		slowAt = clock + 0.2
		local _, today = dailyProgress()
		local d = if today then b.daily[today] else nil
		local root = rootPart()
		if d and root then
			local away = root.Position - d.frame.Position
			if V3(away.X, 0, away.Z).Magnitude < 4.2 and math.abs(away.Y) < 7 then
				claim()
			end
		end
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function ChristmasLobbyController:Start()
	-- Kamerafahrt der Zeitmaschine: Lobby kurz wegräumen
	Decor.hide = function(value: boolean)
		hidden = value
		local b = built
		if b and not b.dead then
			b.folder.Parent = if value then nil else Workspace
		end
	end
	Decor.showTree = showTree

	-- Laden: Zone öffnet das Fenster, beim Hinlaufen von selbst (wie das Reise-Schild)
	local auto = LobbyConfig.client.autoOpen
	if type(auto) == "table" and not table.isfrozen(auto) and auto[ZONE] == nil then
		auto[ZONE] = { enter = 6, leave = 12 }
	end
	task.spawn(function()
		local lobby = controller("LobbyController")
		if lobby and type(lobby.onZone) == "function" then
			lobby.onZone(ZONE, function(_name: string, _zone: any, info: any)
				local menu = controller("MenuController")
				if menu == nil or (type(info) == "table" and info.denied) or not Cfg.isActive()
					or localPlayer:GetAttribute("InBattle") == true or localPlayer:GetAttribute("BattleViewOpen") == true then
					return
				end
				if type(menu.isOpen) ~= "function" or not menu.isOpen(ZONE) then
					menu.open(ZONE)
				end
			end)
		end
	end)

	table.insert(connections, Workspace:GetAttributeChangedSignal(Cfg.activeAttribute):Connect(function()
		if Cfg.isActive() then
			requestState()
		else
			clearDrops()
			table.clear(flights)
			endFlight(true)
		end
		refresh()
	end))
	for _, name in { "Age", "DrachenweltAge", Machine.attributes.world, Travel.seaAttribute } do
		localPlayer:GetAttributeChangedSignal(name):Connect(function()
			task.defer(refresh)
		end)
	end
	DeviceMode.onChanged(function()
		task.defer(refresh)
	end)

	task.spawn(function()
		Net.event("Christmas", "State").OnClientEvent:Connect(function(value: any)
			if type(value) == "table" then
				state = value
				refreshDaily()
			end
		end)
		requestState()
	end)
	task.spawn(function()
		Net.event("ChristmasDrop", "Flight").OnClientEvent:Connect(onFlight)
		Net.event("ChristmasDrop", "Spawn").OnClientEvent:Connect(onSpawn)
		Net.event("ChristmasDrop", "Gone").OnClientEvent:Connect(onGone)
		Net.event("ChristmasDrop", "Clear").OnClientEvent:Connect(clearDrops)
		local ok, list = pcall(function()
			return Net.func("ChristmasDrop", "GetAll"):InvokeServer()
		end)
		if ok and type(list) == "table" then
			for _, data in list do
				onSpawn(data)
			end
		end
	end)

	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[ChristmasLobby] " .. tostring(err))
			end
			-- neuer Tag: Stand nachfragen. Sonst nur die Restzeit am Schild nachführen.
			if built and #built.daily > 0 and type(state) == "table" and type(state.daily) == "table" and state.daily.ready ~= true then
				if os.clock() > askAt then
					askAt = os.clock() + 20
					if Workspace:GetServerTimeNow() >= (tonumber(state.daily.nextAt) or math.huge) then
						requestState()
					else
						refreshDaily()
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

--- Zum Prüfen im Edit-Modus (ohne Spieler): baut eine Lobby in einen Ordner.
function ChristmasLobbyController.preview(key: string, frame: CFrame, phone: boolean, daily: any?): Folder
	state = { daily = daily or { ready = true, index = 3, nextAt = 0 } }
	local folder = Instance.new("Folder")
	folder.Name = "XMAS_PROBE"
	folder.Parent = Workspace
	local b: Built = {
		key = key, phone = phone, folder = folder, origin = Decor.origin(key), floor = Decor.origin(key).Y,
		bulbs = { {}, {}, {}, {}, {} }, daily = {}, shop = {}, snow = nil, snowPart = nil, dead = false, tree = false,
	}
	built = b
	if Decor.kind(key) ~= "age" then
		buildWorld(b, frame)
	else
		buildAge(b, frame, function()
			return true
		end)
	end
	refreshDaily()
	built = nil
	return folder
end

return ChristmasLobbyController
