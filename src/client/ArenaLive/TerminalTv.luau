--!nonstrict
--[[
	ArenaLive/TerminalTv – Bildschirm über dem Kampf-Pult (22.12.2026, Wunsch des Nutzers: statt "Battle Arena / Choose a
	battle" eine HP-Anzeige der Dinos in der Arena). Zeigt den Schaukampf (Exhibition) und echte Kämpfe (Match).

	    local tv = TerminalTv.new(part)   part = Stations.Battle.Display
	    tv:step(data, now)                data = Exhibition:step() oder Match.sample(), nil = kein Kampf
	    tv:destroy()                      stellt das alte Schild wieder her

	Links und rechts stehen wie auf dem grossen Brett (Display/MatchBoard): im echten Kampf ist die eigene Seite rechts.
	Gerechnet wird nur, wenn der Spieler nahe ist und hinschaut; Bilder werden nur bei einem neuen Dino gebaut.
]]
local Players = game:GetService("Players")
local Client = script.Parent.Parent
local Theme = require(Client:WaitForChild("UIStyle"):WaitForChild("Theme"))
local Display = require(script.Parent.Display)
local Exhibition = require(script.Parent.Exhibition)

local TerminalTv = {}

local WIDTH, HEIGHT = 1000, 560
local RANGE = 240
local REFRESH = 0.08
local INK = Color3.fromRGB(14, 17, 30)
local DEEP = Color3.fromRGB(30, 36, 62)
local WHITE = Color3.fromRGB(255, 251, 236)
local GOLD = Color3.fromRGB(255, 201, 62)
local RED = Color3.fromRGB(232, 44, 56)
local GREY = Color3.fromRGB(74, 78, 92)
local HP_GOOD, HP_MID, HP_LOW = Color3.fromRGB(84, 224, 74), Color3.fromRGB(255, 196, 48), Color3.fromRGB(255, 62, 62)
local FIELD = 24

local function frame(parent, name, x, y, w, h, color, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function label(parent, name, x, y, w, h, color, z)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position, t.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = ""
	t.AutoLocalize = false
	t.ZIndex = z or 5
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = INK, 4
	stroke.Parent = t
	t.Parent = parent
	return t
end

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function gradient(parent, a, b, rotation, ta, tb)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation
	if ta then
		g.Transparency = NumberSequence.new(ta, tb)
	end
	g.Parent = parent
	return g
end

--- Standbild: alles verankern, was nicht zum Aussehen gehört weg.
local function freeze(model)
	for _, tag in model:GetTags() do
		model:RemoveTag(tag)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			for _, tag in d:GetTags() do
				d:RemoveTag(tag)
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LayerCollector") or d:IsA("Highlight") or d:IsA("BaseScript")
			or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	return model
end

--- Kamera so, dass der ganze Dino ins Bild passt. sign 1 = schaut nach rechts, -1 = nach links.
local function aim(camera, model, sign, aspect)
	local look = model:GetPivot() * CFrame.lookAt(Vector3.zero, -Vector3.new(sign, 0.2, -0.75))
	local points = {}
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 then
			local cf, r = look:ToObjectSpace(p.CFrame), p.Size * 0.5
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local c = cf * (r * Vector3.new(x, y, z))
						lo, hi = lo:Min(c), hi:Max(c)
						table.insert(points, c)
					end
				end
			end
		end
	end
	if #points == 0 then
		return false
	end
	local mid = (lo + hi) / 2
	local tanY = math.tan(math.rad(FIELD / 2))
	local tanX = tanY * aspect
	local distance = 1
	for _, c in points do
		local d = c - mid
		distance = math.max(distance, math.abs(d.X) / tanX + d.Z, math.abs(d.Y) / tanY + d.Z)
	end
	camera.CFrame = look * CFrame.new(mid + Vector3.zAxis * distance * 1.03)
	return true
end

local function side(root, index)
	local left = index == 1
	local x = if left then 20 else 510
	local s = { shown = 1, late = 1, key = nil, token = 0 }
	s.wash = frame(root, "Wash", if left then 0 else 500, 76, 500, 484, WHITE, 1)
	s.washColor = gradient(s.wash, WHITE, WHITE, if left then 0 else 180, 0.35, 1)

	local view = Instance.new("ViewportFrame")
	view.Name = "Dino"
	view.Position, view.Size = UDim2.fromOffset(if left then 12 else 548, 78), UDim2.fromOffset(440, 262)
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.fromRGB(176, 174, 186), Color3.fromRGB(255, 244, 220)
	view.LightDirection = Vector3.new(if left then -0.6 else 0.6, -1, 0.7)
	view.ZIndex = 3
	view.Parent = root
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD
	camera.Parent = view
	view.CurrentCamera = camera
	s.view, s.camera = view, camera

	s.name = label(root, "Name", x, 334, 470, 54, WHITE)
	s.name.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	s.sub = label(root, "Species", x, 390, 470, 30, GOLD)
	s.sub.TextXAlignment = s.name.TextXAlignment

	local bar = frame(root, "Health", x, 428, 470, 96, Color3.fromRGB(38, 42, 60), 3)
	corner(bar, 22)
	bar.ClipsDescendants = false
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness = WHITE, 5
	rim.Parent = bar
	s.bar, s.rim = bar, rim
	-- beide Balken leeren sich nach aussen, wie auf dem grossen Brett
	local anchor = Vector2.new(if left then 1 else 0, 0)
	s.lag = frame(bar, "Damage", 0, 0, 0, 0, WHITE, 4)
	s.fill = frame(bar, "Fill", 0, 0, 0, 0, HP_GOOD, 5)
	for _, f in { s.lag, s.fill } do
		f.AnchorPoint, f.Position = anchor, UDim2.fromScale(anchor.X, 0)
		f.Size = UDim2.fromScale(1, 1)
		corner(f, 22)
	end
	gradient(s.fill, WHITE, Color3.fromRGB(176, 176, 176), 90)
	s.number = label(bar, "Number", 14, 12, 442, 76, WHITE, 7)

	s.ko = label(root, "KO", if left then 62 else 598, 138, 340, 140, RED, 8)
	s.ko.Text, s.ko.Rotation, s.ko.Visible = "K.O.", -10, false
	s.win = label(root, "Winner", if left then 42 else 578, 268, 380, 72, GOLD, 8)
	s.win.Text, s.win.Visible = "WINNER!", false
	return s
end

--- Ein neuer Dino auf dieser Seite: Bild bauen (kurz verzögert, damit nicht alles im gleichen Bild gebaut wird).
local function portrait(s, info, index, alive)
	s.key = info.key
	s.token += 1
	local token = s.token
	if s.model then
		s.model:Destroy()
		s.model = nil
	end
	if not info.build then
		return
	end
	task.delay(0.15 + 0.25 * index, function()
		if token ~= s.token or not alive() then
			return
		end
		local ok, model = pcall(info.build)
		if not ok or not model then
			return
		end
		freeze(model)
		if not aim(s.camera, model, if index == 1 then 1 else -1, 440 / 262) then
			model:Destroy()
			return
		end
		s.model = model
		model.Parent = s.view
	end)
end

--- Schaukampf und echter Kampf auf eine Form bringen: { title, boss, sides = { links, rechts } }
local function read(data)
	if data.phase then
		local sides = {}
		for i = 1, 2 do
			local id, variant = data.ids[i], data.variants[i]
			sides[i] = {
				name = data.titles[i], sub = "", hp = data.hp[i] / 100, text = `{math.ceil(data.hp[i])} / 100`,
				color = if i == 1 then data.homeColor else data.awayColor,
				key = `{data.round}|{i}|{id}|{variant}`,
				win = data.phase == "Victory" and data.hp[i] > 0,
				build = function()
					return Exhibition.fighter(id, variant, false)
				end,
			}
		end
		return { title = "DINO BATTLE", boss = false, sides = sides }
	end
	local sides = {}
	for i = 1, 2 do
		local from = 3 - i
		local lead, health = data.leads[from], data.health[from]
		local id = lead and lead:GetAttribute("DinoId")
		local species = if type(id) == "string" then Exhibition.title(id, lead:GetAttribute("Variant") or "None") else ""
		local name = string.upper(data.titles[from])
		sides[i] = {
			name = if name ~= "" then name else species,
			sub = if name ~= "" and species ~= name then species else "",
			hp = data.hp[from] / 100,
			text = `{Theme.abbreviate(math.ceil(health[1]))} / {Theme.abbreviate(math.ceil(health[2]))}`,
			color = if from == 1 then data.homeColor else data.awayColor,
			key = lead or `{data.seed}|{from}`,
			win = false,
			-- steht gerade keiner da (Wechsel, K.O.), bleibt das letzte Bild stehen
			keep = lead == nil,
			build = if lead
				then function()
					return if lead.Parent then lead:Clone() else nil
				end
				else nil,
		}
	end
	return { title = if data.boss then "BOSS FIGHT" else "ARENA BATTLE", boss = data.boss, sides = sides }
end

function TerminalTv.new(part)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ArenaTerminalTv"
	gui.Adornee, gui.Face = part, Enum.NormalId.Front
	gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(WIDTH, HEIGHT)
	gui.LightInfluence, gui.Brightness = 0, 1.1
	gui.MaxDistance = RANGE
	gui.ClipsDescendants, gui.ResetOnSpawn = true, false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local root = frame(gui, "Root", 0, 0, WIDTH, HEIGHT, WHITE, 1)
	gradient(root, DEEP, INK, 90)
	local header = frame(root, "Header", 0, 0, WIDTH, 76, INK, 4)
	local line = frame(header, "Line", 0, 72, WIDTH, 6, GOLD, 5)
	local title = label(header, "Title", 220, 10, 560, 58, GOLD)
	local live = frame(header, "Live", 20, 14, 150, 48, RED, 5)
	corner(live, 14)
	local dot = frame(live, "Dot", 16, 15, 18, 18, WHITE, 6)
	corner(dot, 9)
	label(live, "Text", 42, 7, 98, 36, WHITE, 6).Text = "LIVE"

	local stage = Instance.new("Frame")
	stage.Name = "Fight"
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.fromScale(1, 1)
	stage.ZIndex = 2
	stage.Parent = root
	local sides = { side(stage, 1), side(stage, 2) }
	local versus = label(stage, "Versus", 425, 160, 150, 120, WHITE, 9)
	versus.Text, versus.Rotation = "VS", -6
	local idle = label(root, "Idle", 120, 230, 760, 110, WHITE, 9)
	idle.Text = "NEXT FIGHT SOON"

	local restore = Display.suppressSign(part)
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")

	local alive, info, nextRead, last = true, nil, 0, 0
	local tv = {}

	local function inView()
		local camera = workspace.CurrentCamera
		if not camera or not part.Parent then
			return false
		end
		local delta = camera.CFrame.Position - part.Position
		return delta.Magnitude <= RANGE and delta:Dot(part.CFrame.LookVector) > 0
			and (delta.Magnitude < 14 or camera.CFrame.LookVector:Dot(-delta.Unit) > 0.2)
	end

	local function apply()
		title.Text = info.title
		title.TextColor3 = if info.boss then RED else GOLD
		line.BackgroundColor3 = title.TextColor3
		for i, s in sides do
			local d = info.sides[i]
			if s.key ~= d.key and not d.keep then
				-- neuer Dino: der Balken springt auf seinen Stand, statt sich zu füllen
				s.shown, s.late = d.hp, d.hp
				portrait(s, d, i, function()
					return alive
				end)
			end
			s.name.Text, s.sub.Text = d.name, d.sub
			s.number.Text = d.text
			s.washColor.Color = ColorSequence.new(d.color)
			local ko = d.hp <= 0
			s.ko.Visible, s.win.Visible = ko, d.win
			s.view.ImageColor3 = if ko then GREY else WHITE
			s.rim.Color = if d.win then GOLD else WHITE
		end
	end

	function tv:step(data, now)
		if not inView() then
			last = now
			return
		end
		local dt = math.clamp(now - last, 0, 0.25)
		last = now
		if now >= nextRead or nextRead - now > 1 then
			nextRead = now + REFRESH
			info = if data then read(data) else nil
			stage.Visible, idle.Visible, live.Visible = info ~= nil, info == nil, info ~= nil
			if info then
				apply()
			else
				title.Text, title.TextColor3, line.BackgroundColor3 = "DINO BATTLE", GOLD, GOLD
			end
		end
		local blink = now % 1
		dot.BackgroundTransparency = if blink < 0.6 then 0 else 0.75
		if not info then
			return
		end
		for i, s in sides do
			local d = info.sides[i]
			s.shown += (d.hp - s.shown) * math.min(1, dt * 14)
			if math.abs(d.hp - s.shown) < 0.002 then
				s.shown = d.hp
			end
			-- heller Rest zeigt den letzten Treffer und läuft langsam nach
			s.late = math.max(s.shown, s.late - dt * 0.16)
			s.fill.Size = UDim2.fromScale(math.clamp(s.shown, 0, 1), 1)
			s.fill.Visible = s.shown > 0.004
			s.lag.Size = UDim2.fromScale(math.clamp(s.late, 0, 1), 1)
			s.lag.Visible = s.late > 0.004
			local color = if d.hp > 0.5 then HP_GOOD elseif d.hp > 0.25 then HP_MID else HP_LOW
			if d.hp <= 0.25 and d.hp > 0 then
				color = color:Lerp(WHITE, 0.25 + 0.25 * math.sin(blink * 4 * math.pi))
			end
			s.fill.BackgroundColor3 = color
			if d.win then
				s.win.Rotation = 3 * math.sin(blink * 2 * math.pi)
			end
		end
	end

	function tv:destroy()
		alive = false
		gui:Destroy()
		restore()
	end
	return tv
end

return TerminalTv
