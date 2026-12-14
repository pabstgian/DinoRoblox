--!strict
--[[
	Tycoon – Park zum Ausbauen, Server-Teil (14.12.2026, Wunsch des Nutzers).

	- Liest/speichert den Stand in profile.extra.ParkTycoon (Config/ParkTycoon.luau).
	- Baut das Terrain der Parzelle je nach Stand neu (Erde ausserhalb, Gras in der Fläche, Wasserbecken,
	  Schnee/Eis, Felswand des Wasserfalls). Läuft bei jedem Öffnen und nach jedem Kauf.
	- Baut die vier runden Kauf-Felder (nur Teile des Servers, wenige) und verkauft beim Drauflaufen die nächste
	  Stufe (nur der Besitzer, Münzen über Data.spendCoins).
	- Schreibt den Stand als Attribute ans Parzellen-Modell; den Rest (Bäume, Gehege, Wasserfall, Eis, Polarlicht)
	  baut jeder Client selbst (ParkController/Tycoon), wie die übrige Park-Kulisse.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)
local T = require(ReplicatedStorage.Shared.Config.ParkTycoon)
local Data = require(script.Parent.Parent.Parent.Data)

local Tycoon = {}

export type State = T.State

local M = Enum.Material
local states: { [Player]: State } = {}
local models: { [Player]: Model } = {}
local busy: { [Player]: boolean } = {}
local lastTouch: { [Player]: number } = {}
local terrainState: { [number]: string } = {}

local purchaseSound: string? = nil
local errorSound: string? = nil
pcall(function()
	local Sounds = require(ReplicatedStorage.Shared.Config.Sounds) :: any
	purchaseSound = Sounds.purchase and Sounds.purchase.id
	errorSound = Sounds.error and Sounds.error.id
end)

---------------------------------------------------------------------------
-- Stand
---------------------------------------------------------------------------

local function readState(player: Player): State
	local profile = Data.getProfile(player)
	local raw = profile and (profile :: any).extra and (profile :: any).extra.ParkTycoon
	return T.sanitize(raw)
end

function Tycoon.getState(player: Player): State
	return states[player] or readState(player)
end

--- So viele Dinos darf der Spieler ausstellen.
function Tycoon.capacity(player: Player): number
	if not T.enabled then
		return ParkConfig.slotCount
	end
	return T.capacity(Tycoon.getState(player))
end

---------------------------------------------------------------------------
-- Terrain
---------------------------------------------------------------------------

local function key(state: State): string
	return `{state.area}/{state.water}/{state.ice}`
end

--- Baut das ganze Terrain der Parzelle nach `state` neu. Darf warten.
function Tycoon.buildTerrain(plotIndex: number, state: State)
	local k = key(state)
	if terrainState[plotIndex] == k then
		return
	end
	terrainState[plotIndex] = k
	local terrain = Workspace.Terrain
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local half = ParkConfig.size / 2
	local cell = ParkConfig.world.pitch.X
	local function block(cx: number, cy: number, cz: number, sx: number, sy: number, sz: number, material: Enum.Material, yaw: number?)
		terrain:FillBlock(base * CFrame.new(cx, cy, cz) * CFrame.Angles(0, yaw or 0, 0), Vector3.new(sx, sy, sz), material)
	end
	local function disc(cx: number, cz: number, r: number, material: Enum.Material, y: number?, h: number?)
		terrain:FillCylinder(base * CFrame.new(cx, y or -2, cz), h or 4, r, material)
	end
	local function ball(cx: number, cy: number, cz: number, r: number, material: Enum.Material)
		terrain:FillBall((base * CFrame.new(cx, cy, cz)).Position, r, material)
	end

	-- Alles über dem Boden räumen (alte Stufen), Grundplatte neu
	local extent = cell + 120
	block(0, 40, 0, ParkConfig.size + 40, 80, ParkConfig.size + 40, M.Air)
	block(0, -8, 0, extent, 16, extent, M.LeafyGrass)
	task.wait()
	-- Ausserhalb der Fläche: grüne Wiese (Wunsch des Nutzers 14.12.2026: keine Erde), etwas dunkler als die
	-- gekaufte Fläche. Farben dieses Ortes: Grass = Olivgrün, LeafyGrass = sattes Grün.
	block(0, -2, 0, ParkConfig.size + 8, 4, ParkConfig.size + 8, M.LeafyGrass)
	local rng = Random.new(plotIndex * 13 + 5)
	for _ = 1, 18 do
		disc(rng:NextNumber(-half, half), rng:NextNumber(-half, half), rng:NextNumber(3, 7), M.Grass)
	end
	task.wait()

	-- Gekaufte Fläche: Gras mit Rasenflecken und weichem Rand
	local x0, x1, z0, z1 = T.rect(state.area)
	local w, d = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	block(cx, -2, cz, w, 4, d, M.LeafyGrass)
	-- Weg vom Tor
	block(0, -2, T.front - 12, 9, 4, 24, M.Sand)
	-- Vorplatz und Ankunftskreis (wie Land.luau)
	local f = ParkConfig.front
	block(0, -2, half + f.plazaDepth / 2 - 2, f.plazaHalfWidth * 2, 4, f.plazaDepth, M.Pavement)
	disc(0, half + f.spawnDistance, f.spawnRadius + 4, M.Slate)
	task.wait()

	-- Seen der Parkfläche (gross und klein)
	for _, l in T.getLakes() do
		if T.lakeVisible(state, l) then
			local c = base * CFrame.new(l.x, 0, l.z)
			disc(l.x, l.z, l.r + 4, M.Sand)
			terrain:FillCylinder(c * CFrame.new(0, -8, 0), 16, l.r + 2, M.Sand)
			terrain:FillCylinder(c * CFrame.new(0, 3, 0), 22, l.r, M.Air)
			terrain:FillCylinder(c * CFrame.new(0, -3.5, 0), 5, l.r, M.Water)
			task.wait()
		end
	end

	-- Wasserbecken: hintere linke Ecke, Fels des Wasserfalls in der Ecke am Rand
	local wz = T.waterZone(state)
	if wz then
		local r = wz.r
		local c = base * CFrame.new(wz.x, 0, wz.z)
		disc(wz.x, wz.z, r + 5, M.Sand)
		if state.water >= 2 then
			for i = 1, 10 do
				local a = i * 0.63 + 0.2
				ball(wz.x + math.cos(a) * (r + 3), -0.5, wz.z + math.sin(a) * (r + 3), 1.6 + (i % 3) * 0.6, M.Pebble)
			end
		end
		terrain:FillCylinder(c * CFrame.new(0, -8, 0), 16, r + 3, M.Sand)
		terrain:FillCylinder(c * CFrame.new(0, 3, 0), 22, r, M.Air)
		local depth = if state.water >= 3 then 7 else 5
		terrain:FillCylinder(c * CFrame.new(0, -1 - depth / 2, 0), depth, r, M.Water)
		task.wait()
		local cl = wz.cliff
		if cl then
			local cr = T.cliffRadius
			local d = wz.dir
			local yaw = math.atan2(-d.X, -d.Y)
			-- Felsmassiv in der Ecke, Wasserrinne oben läuft Richtung See
			ball(cl.X, -6, cl.Y, cr + 6, M.Rock)
			ball(cl.X - 6, 4, cl.Y + 4, cr - 2, M.Basalt)
			ball(cl.X + 4, 2, cl.Y - 6, cr - 3, M.Rock)
			block(cl.X, 13, cl.Y, cr * 1.7, 26, cr * 1.7, M.Basalt, yaw)
			block(cl.X - d.X * 3, 25, cl.Y - d.Y * 3, cr * 1.3, 6, cr * 1.2, M.Rock, yaw)
			ball(cl.X - 7, 27, cl.Y + 2, 6, M.LeafyGrass)
			ball(cl.X + 2, 27, cl.Y - 7, 6, M.LeafyGrass)
			block(cl.X + d.X * 2, 29, cl.Y + d.Y * 2, 7, 4, cr, M.Air, yaw)
			block(cl.X + d.X * 2, 27.5, cl.Y + d.Y * 2, 7, 3, cr, M.Water, yaw)
			task.wait()
		end
	end

	-- Eiszeit-Ecke: hintere rechte Ecke, ganzer Boden Schnee, gefrorener See, Höhle, Gletscher
	local iz = T.iceZone(state)
	if iz then
		local w, d = iz.x1 - iz.x0, iz.z1 - iz.z0
		local cxI, czI = (iz.x0 + iz.x1) / 2, (iz.z0 + iz.z1) / 2
		block(cxI, -2, czI, w + 4, 4, d + 4, M.Snow)
		-- weicher Rand: Schneeflecken über die Kante
		for i = 1, 14 do
			local t = i / 14
			disc(iz.x0 + rng:NextNumber(-3, 3), iz.z0 + d * t, rng:NextNumber(3, 6), M.Snow)
			disc(iz.x0 + w * t, iz.z1 + rng:NextNumber(-3, 3), rng:NextNumber(3, 6), M.Snow)
		end
		-- Schneewehen
		for i = 1, 6 + state.ice * 2 do
			local x = rng:NextNumber(iz.x0 + 4, iz.x1 - 4)
			local z = rng:NextNumber(iz.z0 + 4, iz.z1 - 4)
			if iz.lakeR <= 0 or (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 > (iz.lakeR + 6) ^ 2 then
				ball(x, -1.5, z, rng:NextNumber(3, 6), M.Snow)
			end
		end
		task.wait()
		if iz.lakeR > 0 then
			-- Gefrorener See: flache Eisfläche mit Gletscher-Rand
			disc(iz.lakeX, iz.lakeZ, iz.lakeR + 2, M.Glacier)
			disc(iz.lakeX, iz.lakeZ, iz.lakeR, M.Ice)
		end
		if state.ice >= 3 then
			-- Eishöhle in der Ecke, Öffnung zur Park-Mitte (-X, +Z)
			local hr = 8 + state.ice * 4 -- 14.12.2026: grössere Ecke, grössere Höhle (vorher 2,5 je Stufe)
			local hx, hz = iz.caveX, iz.caveZ
			ball(hx, -hr * 0.35, hz, hr, M.Glacier)
			ball(hx + 4, hr * 0.38, hz - 4, hr * 0.62, M.Snow)
			ball(hx, -1, hz, hr * 0.55, M.Air)
			block(hx - hr * 0.45, 2, hz + hr * 0.45, hr * 0.55, 7, hr * 0.9, M.Air, math.rad(45))
			disc(hx, hz, hr * 0.55, M.Ice, -2, 4)
			task.wait()
		end
		if state.ice >= 4 then
			-- Gletscher entlang der zwei Parkränder in der Ecke
			-- 14.12.2026: Gletscher über die ganze (grössere) Ecke verteilt, höher
			local span = (iz.x1 - iz.x0)
			for i = 0, 7 do
				local h = 20 - i * 1.8
				local off = span * 0.18 + i * span * 0.1
				ball(iz.x1 - 5, 2 + h * 0.4, iz.z0 + off, h * 0.75, M.Glacier)
				ball(iz.x1 - 5, 2 + h * 0.9, iz.z0 + off, h * 0.4, M.Snow)
				ball(iz.x1 - off, 2 + h * 0.4, iz.z0 + 5, h * 0.75, M.Glacier)
				ball(iz.x1 - off, 2 + h * 0.9, iz.z0 + 5, h * 0.4, M.Snow)
			end
			task.wait()
		end
	end
end

---------------------------------------------------------------------------
-- Kauf-Felder
---------------------------------------------------------------------------

local function newPart(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k2, v in props do
		(p :: any)[k2] = v
	end
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, name: string, r: number, h: number, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	return newPart(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, r * 2, r * 2),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
	})
end

local function textLabel(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, stroke: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = ""
	if stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = stroke
		s.Color = Color3.fromRGB(20, 28, 24)
		s.Parent = l
	end
	l.Parent = parent
	return l
end

type Pad = { line: string, model: Model, ring: BasePart, core: BasePart, title: TextLabel, stage: TextLabel, price: TextLabel, note: TextLabel, flashUntil: number }

local pads: { [Player]: { [string]: Pad } } = {}

local function setPadText(player: Player, pad: Pad)
	local state = Tycoon.getState(player)
	local info = T.info[pad.line]
	local n, stage = T.nextStage(pad.line, state)
	pad.title.Text = info.title
	if n == nil or stage == nil then
		pad.stage.Text = "Alles gekauft"
		pad.price.Text = "MAX"
		pad.price.TextColor3 = Color3.fromRGB(255, 225, 90)
		pad.note.Text = ""
		pad.core.Color = info.dark
		pad.ring.Color = Color3.fromRGB(255, 210, 80)
		return
	end
	local needs = T.needs(pad.line, n)
	local locked = needs > state.area
	local extra = ""
	if pad.line == "area" then
		extra = ` · {T.area[n].dinos} Dinos`
	end
	pad.stage.Text = `Stufe {n}: {stage.name}{extra}`
	pad.price.Text = `{T.formatNumber(stage.price)} Münzen`
	if locked then
		pad.price.TextColor3 = Color3.fromRGB(190, 190, 190)
		pad.note.Text = `Erst Park Stufe {needs}`
		pad.core.Color = Color3.fromRGB(90, 96, 100)
		pad.ring.Color = Color3.fromRGB(140, 146, 150)
	else
		pad.price.TextColor3 = Color3.fromRGB(255, 225, 90)
		pad.note.Text = "Drauflaufen zum Kaufen"
		pad.core.Color = info.dark
		pad.ring.Color = info.color
	end
end

local function flash(pad: Pad, text: string, color: Color3)
	pad.note.Text = text
	pad.note.TextColor3 = color
	pad.flashUntil = os.clock() + 2
	task.delay(2.05, function()
		if os.clock() >= pad.flashUntil then
			pad.note.TextColor3 = Color3.new(1, 1, 1)
		end
	end)
end

local function playSound(parent: Instance, id: string?)
	if not id then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.7
	s.RollOffMaxDistance = 80
	s.Parent = parent
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end

local function refreshAll(player: Player)
	local list = pads[player]
	if list then
		for _, pad in list do
			if os.clock() >= pad.flashUntil then
				setPadText(player, pad)
			else
				task.delay(pad.flashUntil - os.clock() + 0.05, function()
					if pads[player] then
						setPadText(player, pad)
					end
				end)
			end
		end
	end
end

local function writeAttributes(player: Player)
	local model = models[player]
	local state = Tycoon.getState(player)
	if model then
		model:SetAttribute("Tycoon_area", state.area)
		model:SetAttribute("Tycoon_fence", state.fence)
		model:SetAttribute("Tycoon_water", state.water)
		model:SetAttribute("Tycoon_ice", state.ice)
		model:SetAttribute("Tycoon_cap", T.capacity(state))
	end
end

local onChanged: ((player: Player) -> ())? = nil

--- Wird nach jedem Kauf aufgerufen (ParkService: Kapazität an die Clients).
function Tycoon.setChangedCallback(fn: (player: Player) -> ())
	onChanged = fn
end

--- Setzt den Stand (Kauf oder Test) und baut alles nach.
function Tycoon.apply(player: Player, state: State)
	states[player] = state
	writeAttributes(player)
	refreshAll(player)
	local model = models[player]
	local index = model and model:GetAttribute("PlotIndex")
	if type(index) == "number" then
		task.spawn(function()
			local ok, err = pcall(Tycoon.buildTerrain, index, state)
			if not ok then
				warn(`[ParkService] Ausbau-Terrain Parzelle {index}: {err}`)
			end
		end)
	end
	if onChanged then
		task.spawn(onChanged, player)
	end
end

local function purchase(player: Player, pad: Pad)
	if busy[player] then
		return
	end
	local state = Tycoon.getState(player)
	local n, stage = T.nextStage(pad.line, state)
	if n == nil or stage == nil then
		return
	end
	if T.needs(pad.line, n) > state.area then
		flash(pad, `Erst Park Stufe {T.needs(pad.line, n)} kaufen`, Color3.fromRGB(255, 170, 120))
		playSound(pad.core, errorSound)
		return
	end
	busy[player] = true
	local ok, err = true, nil
	if stage.price > 0 then
		ok, err = Data.spendCoins(player, stage.price, "parkTycoon")
	end
	if not ok then
		busy[player] = false
		if err == "insufficientCoins" then
			local have = Data.getCoins(player) or 0
			flash(pad, `Dir fehlen {T.formatNumber(stage.price - have)} Münzen`, Color3.fromRGB(255, 120, 110))
		else
			flash(pad, "Geht gerade nicht", Color3.fromRGB(255, 120, 110))
		end
		playSound(pad.core, errorSound)
		return
	end
	local line = pad.line
	local saved = Data.update(player, function(profile: any)
		local extra = profile.extra
		if type(extra) ~= "table" then
			error("profile.extra fehlt")
		end
		local cur = T.sanitize(extra.ParkTycoon)
		local now = (cur :: any)[line] :: number
		if now + 1 ~= n then
			error("Stufe passt nicht")
		end
		(cur :: any)[line] = n
		extra.ParkTycoon = { area = cur.area, fence = cur.fence, water = cur.water, ice = cur.ice }
		return true
	end)
	if not saved then
		if stage.price > 0 then
			Data.addCoins(player, stage.price, "parkTycoonRefund")
		end
		busy[player] = false
		flash(pad, "Fehler beim Speichern", Color3.fromRGB(255, 120, 110))
		return
	end
	local newState = table.clone(state);
	(newState :: any)[line] = n
	Tycoon.apply(player, newState)
	flash(pad, `Gekauft: {stage.name}!`, Color3.fromRGB(150, 255, 140))
	playSound(pad.core, purchaseSound)
	-- Kurzer Puls auf dem Feld
	local ring = pad.ring
	local size0 = ring.Size
	ring.Size = size0 + Vector3.new(0, 3, 3)
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = size0 }):Play()
	task.wait(0.6)
	busy[player] = false
end

local function buildPad(player: Player, model: Model, plotIndex: number, line: string): Pad
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local pos = T.pads[line]
	local info = T.info[line]
	local r = T.padRadius
	local cf = base * CFrame.new(pos.X, T.groundY + 0.15, pos.Y)
	local holder = Instance.new("Model")
	holder.Name = "BuyPad_" .. line
	holder:SetAttribute("Line", line)
	cylinder(holder, "Base", r + 1.1, 0.5, cf * CFrame.new(0, 0.2, 0), Color3.fromRGB(70, 74, 78), M.Slate)
	local ring = cylinder(holder, "Ring", r + 0.5, 0.7, cf * CFrame.new(0, 0.35, 0), info.color, M.Neon)
	local core = cylinder(holder, "Core", r - 0.4, 0.8, cf * CFrame.new(0, 0.42, 0), info.dark, M.SmoothPlastic)
	-- Kleiner Sockel mit Symbol-Licht
	local light = Instance.new("PointLight")
	light.Color = info.color
	light.Range = 12
	light.Brightness = 0.6
	light.Parent = ring
	-- Unsichtbarer Auslöser (hoch, damit Füsse ihn sicher treffen)
	local trigger = newPart(holder, {
		Name = "Trigger",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, (r - 0.6) * 2, (r - 0.6) * 2),
		CFrame = cf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanTouch = true,
	})
	-- Grosses Schild hinter dem Feld (zwei Pfosten, Tafel schaut zum Spawn), gut lesbar auch von weitem
	local boardW, boardH = 11, 5.6
	local boardCF = cf * CFrame.new(0, 5.2 + boardH / 2, -r - 1.2) * CFrame.Angles(0, math.pi, 0)
	for _, sx in { -1, 1 } do
		newPart(holder, {
			Name = "SignPost",
			Size = Vector3.new(0.6, 5.2 + boardH, 0.6),
			CFrame = cf * CFrame.new(sx * (boardW / 2 - 0.6), (5.2 + boardH) / 2, -r - 1.2),
			Color = Color3.fromRGB(60, 64, 70),
			Material = M.Metal,
			CanCollide = true,
		})
	end
	local board = newPart(holder, {
		Name = "SignBoard",
		Size = Vector3.new(boardW, boardH, 0.4),
		CFrame = boardCF,
		Color = Color3.fromRGB(24, 34, 30),
		Material = M.SmoothPlastic,
	})
	newPart(holder, {
		Name = "SignTrim",
		Size = Vector3.new(boardW + 0.4, 0.35, 0.5),
		CFrame = boardCF * CFrame.new(0, boardH / 2 + 0.1, 0),
		Color = info.color,
		Material = M.Neon,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Label"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Adornee = board
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(24, 34, 30)
	frame.BackgroundTransparency = 0.18
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = info.color
	stroke.Parent = frame
	local title = textLabel(frame, "Title", UDim2.fromScale(0.05, 0.04), UDim2.fromScale(0.9, 0.27), info.color, 2)
	local stageL = textLabel(frame, "Stage", UDim2.fromScale(0.05, 0.33), UDim2.fromScale(0.9, 0.2), Color3.new(1, 1, 1))
	local price = textLabel(frame, "Price", UDim2.fromScale(0.05, 0.54), UDim2.fromScale(0.9, 0.25), Color3.fromRGB(255, 225, 90), 2)
	local note = textLabel(frame, "Note", UDim2.fromScale(0.05, 0.8), UDim2.fromScale(0.9, 0.16), Color3.new(1, 1, 1))
	gui.Parent = holder
	holder.Parent = model
	local pad: Pad = { line = line, model = holder, ring = ring, core = core, title = title, stage = stageL, price = price, note = note, flashUntil = 0 }
	trigger.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if character == nil or Players:GetPlayerFromCharacter(character) ~= player then
			return
		end
		local now = os.clock()
		if (lastTouch[player] or 0) + 1.2 > now then
			return
		end
		lastTouch[player] = now
		purchase(player, pad)
	end)
	return pad
end

-- Nur Studio: Test-Haken, um Stufen direkt zu setzen (für Bilder/Tests, ohne Münzen, wird nicht gespeichert).
-- ServerStorage.ParkTycoonTest:Fire(player, { area = 3, fence = 2, water = 2, ice = 1 })
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableEvent")
	hook.Name = "ParkTycoonTest"
	hook.Event:Connect(function(player: Player, raw: any)
		if models[player] then
			Tycoon.apply(player, T.sanitize(raw))
		end
	end)
	hook.Parent = game:GetService("ServerStorage")
end

--- Park geöffnet (Spielstand geladen): Stand lesen, Attribute, Terrain, Kauf-Felder.
function Tycoon.open(player: Player, model: Model, plotIndex: number)
	if not T.enabled then
		return
	end
	models[player] = model
	states[player] = readState(player)
	local list = {}
	for _, line in T.lines do
		list[line] = buildPad(player, model, plotIndex, line)
	end
	pads[player] = list
	Tycoon.apply(player, states[player])
end

function Tycoon.close(player: Player)
	states[player] = nil
	models[player] = nil
	pads[player] = nil
	busy[player] = nil
	lastTouch[player] = nil
end

return Tycoon
