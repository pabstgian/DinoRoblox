--!nonstrict
--[[
	FreeDinoController – Gratis-Limited-Dino (10.12.2026, Config/FreeDino, Server: FreeDinoService).

	Kachel "FREE DINO" rechts im HUD (UIStyle/HudTile, 22.12.2026), solange der Dino nicht abgeholt ist.
	Fenster im Regenbogen-Stil: "Dein Dino wartet auf dich!", schwarzer Dino-Schatten vor einem
	mehrfarbigen Lichtschein, Schild "LIMITED", Bedingung mit Fortschrittsbalken (Welt x/4, Rebirth x/1) und
	grüner Knopf "KOSTENLOS" (gesperrt, bis eine Bedingung erfüllt ist). Der Server prüft alles selbst.
	Ist die Bedingung erfüllt und der Dino noch nicht abgeholt, öffnet sich das Fenster einmal pro Sitzung von selbst.
]]

local CollectionService = game:GetService("CollectionService")
local player = game:GetService("Players").LocalPlayer
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local FreeDino: any = require(Shared:WaitForChild("Config"):WaitForChild("FreeDino") :: ModuleScript)

local Client = script.Parent.Parent
local UI: any = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local OldKit: any = require(Client:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
local Style = UI.Theme
local Aura = require(Client.UIStyle.Aura)
local GrowBand: any = require(Client.UIStyle:WaitForChild("GrowBand") :: ModuleScript)
local CardFrame: any = require(Client.UIStyle.Kit.CardFrame)

local SETTINGS = {
	windowSize = Vector2.new(480, 582), -- 22.12.2026: Platz für "GROWS WITH YOU!" gross und den Limited-Rahmen
	--- Handy (kompakt, 15.12.2026 Wunsch des Nutzers: Fenster auf S25/iPhone 17 verbuggt): breit statt hoch,
	--- Bild links, Text/Balken/Knopf rechts (470 hoch passt nicht in die Handy-Höhe).
	windowSizeCompact = Vector2.new(640, 330),
	claimSizeCompact = Vector2.new(220, 46),
	artHeight = 238, -- mit Limited-Rahmen
	--- Aura um den Dino: Farben (Shadow) und Zahl der aufsteigenden Funken
	auraColors = { Color3.fromRGB(150, 70, 255), Color3.fromRGB(255, 60, 200), Color3.fromRGB(255, 214, 92) },
	auraSparks = 18,
	auraSparksCompact = 11,
	silhouetteSize = 170,
	--- Blick der Kamera auf den Dino (von der Seite, leicht von oben) und Bildfüllung
	cameraDirection = Vector3.new(-1, 0.22, -0.32).Unit,
	cameraFov = 30,
	cameraFit = 0.5,
	--- Seitenverhältnis (Breite/Höhe), für das cameraFit gilt. Schmalere Bilder (Handy: fast quadratisch)
	--- rücken die Kamera weiter weg, damit der lange Dino seitlich nicht abgeschnitten wird (15.12.2026).
	cameraRefAspect = 2.1,
	--- HUD-Kachel (22.12.2026): Blick schräg von vorne, damit der lange Dino das fast quadratische Feld füllt; Grösse des
	--- Bilds (Anteil der Kachel) und Mitte
	tileDirection = Vector3.new(-0.8, 0.14, -1).Unit,
	tileSize = Vector2.new(1.04, 0.8),
	tileCenter = Vector2.new(0.5, 0.4),
	autoOpenDelay = 3,
}

local T = FreeDino.texts

local FreeDinoController = {}

local state = nil
local remotes = {}
local hud = nil
local window = nil
local autoOpened = false
local claiming = false

local function fill(text: string, value: number, max: number): string
	return (string.gsub(string.gsub(text, "{value}", tostring(value)), "{max}", tostring(max)))
end

local function dinoName(): string
	local ok, name = pcall(function()
		local Dinos = require(Shared:WaitForChild("Config"):WaitForChild("Dinos") :: ModuleScript) :: any
		local def = Dinos.get(FreeDino.dinoId)
		return def and def.displayName
	end)
	return if ok and type(name) == "string" then name else FreeDino.dinoId
end

--- Dino-Modell (Shared.Modules.DinoBuilder wie BattleUIController/Portrait) in einen ViewportFrame setzen.
--- Rückgabe: true, wenn das Modell steht (sonst bleibt das Icon als Ersatz).
--- tight: Kachel im HUD. Blick aus dieser Richtung, der Dino füllt das Bild genau aus.
local function buildModel(viewport: ViewportFrame, tight: Vector3?): boolean
	local modules = Shared:FindFirstChild("Modules")
	local module = modules and modules:FindFirstChild("DinoBuilder")
	if module == nil or not module:IsA("ModuleScript") then
		return false
	end
	local okReq, DB = pcall(require, module)
	if not okReq or type(DB) ~= "table" or type(DB.build) ~= "function" then
		return false
	end
	local ok, model = pcall(DB.build, FreeDino.dinoId, {
		variant = FreeDino.variant or "None", -- 21.12.2026: nach dem Abholen steht der echte Shadow-Dino im Fenster
		scale = 1,
		detail = "low",
		animated = false,
		anchored = true,
		castShadow = false,
	})
	if not ok or typeof(model) ~= "Instance" then
		return false
	end
	pcall(function()
		CollectionService:RemoveTag(model, DB.Settings.tag)
	end)
	model:PivotTo(CFrame.new())
	model.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = SETTINGS.cameraFov
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	if tight then
		-- alle sichtbaren Ecken im Blick der Kamera (z zeigt zur Kamera), daraus der kleinste passende Abstand
		local turn = CFrame.lookAt(tight, Vector3.zero).Rotation
		local points: { Vector3 } = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				for _, x in { -0.5, 0.5 } do
					for _, y in { -0.5, 0.5 } do
						for _, z in { -0.5, 0.5 } do
							table.insert(points, turn:PointToObjectSpace(p.CFrame * (p.Size * Vector3.new(x, y, z))))
						end
					end
				end
			end
		end
		local function fitTight()
			local abs = viewport.AbsoluteSize
			local aspect = if abs.X > 1 and abs.Y > 1 then abs.X / abs.Y else SETTINGS.tileSize.X / SETTINGS.tileSize.Y
			local ty = math.tan(math.rad(SETTINGS.cameraFov / 2)) * 0.97
			local tx = ty * aspect
			local cx, cy, distance = 0, 0, 1
			for _ = 1, 8 do
				distance = 1
				for _, p in points do
					distance = math.max(distance, p.Z + math.abs(p.X - cx) / tx, p.Z + math.abs(p.Y - cy) / ty)
				end
				local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
				for _, p in points do
					local depth = distance - p.Z
					local x, y = (p.X - cx) / depth, (p.Y - cy) / depth
					x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
				end
				cx += (x0 + x1) / 2 * distance
				cy += (y0 + y1) / 2 * distance
			end
			for _, p in points do
				distance = math.max(distance, p.Z + math.abs(p.X - cx) / tx, p.Z + math.abs(p.Y - cy) / ty)
			end
			camera.CFrame = turn * CFrame.new(cx, cy, distance)
		end
		viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTight)
		fitTight()
		return true
	end
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.Magnitude / 2, 0.5)
	local distance = radius / math.sin(math.rad(SETTINGS.cameraFov / 2)) * SETTINGS.cameraFit
	local function fit()
		local abs = viewport.AbsoluteSize
		local aspect = if abs.Y > 1 then abs.X / abs.Y else SETTINGS.cameraRefAspect
		local factor = math.max(1, SETTINGS.cameraRefAspect / math.max(aspect, 0.1))
		camera.CFrame = CFrame.lookAt(box.Position + SETTINGS.cameraDirection * distance * factor, box.Position)
	end
	viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return true
end

--- Kleine Aura um den Dino (22.12.2026, Wunsch des Nutzers): pulsierender Schein dahinter, Funken steigen auf, ein Teil
--- davon vor dem Dino. Läuft nur, solange das Bild zu sehen ist (UI.fx.animate).
local function buildAura(art: GuiObject, count: number)
	local colors = SETTINGS.auraColors
	local glows = {}
	for i, spot in { Vector2.new(0.42, 0.5), Vector2.new(0.6, 0.54) } do
		local glow = Aura.glow(art, colors[i], 0.6, 5)
		glow.Name = "AuraGlow"
		glow.Position = UDim2.fromScale(spot.X, spot.Y)
		table.insert(glows, glow)
	end
	local rng = Random.new()
	local sparks = {}
	for i = 1, count do
		local spark = Aura.glint(art, Vector3.new(0.5, 0.5, 0.05), colors[i % #colors + 1], if i % 3 == 0 then 8 else 5)
		spark.Name = "Spark"
		spark.BackgroundColor3 = colors[i % #colors + 1]:Lerp(Color3.new(1, 1, 1), if i % 2 == 0 then 0.15 else 0.45)
		table.insert(sparks, {
			frame = spark,
			x = 0.14 + 0.72 * (i - 0.5) / count + rng:NextNumber(-0.03, 0.03),
			life = rng:NextNumber(1.7, 3.1),
			phase = rng:NextNumber(),
			size = rng:NextNumber(0.034, 0.066),
			sway = rng:NextNumber(0.01, 0.03),
		})
	end
	UI.fx.animate(art, function(now)
		for i, glow in glows do
			local beat = 0.5 + 0.5 * math.sin(now * 2.4 + i * 1.7)
			glow.Size = UDim2.fromScale(0.66 + 0.1 * beat, 0.9 + 0.14 * beat)
			glow.BackgroundTransparency = 0.5 - 0.2 * beat
		end
		for _, s in sparks do
			local t = (now / s.life + s.phase) % 1
			local size = s.size * math.sin(t * math.pi)
			s.frame.Position = UDim2.fromScale(s.x + math.sin(now * 2 + s.phase * 9) * s.sway, 0.94 - 0.84 * t)
			s.frame.Size = UDim2.fromScale(size, size)
			s.frame.BackgroundTransparency = 0.05 + 0.75 * t * t
		end
	end)
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local function buildWindow()
	-- 15.12.2026: Handy-Layout. Auch nach Bildschirmhöhe, weil isCompact() beim ersten Öffnen noch false sein kann
	-- (Test S25: altes Layout gebaut, ABHOLEN-Knopf unten abgeschnitten).
	local vp = UI.getViewport()
	local compact = UI.isCompact() or vp.Y < 625
	local panel = UI.panel({
		name = "FreeDino",
		title = T.title,
		icon = "gift",
		family = "progress",
		size = if compact then SETTINGS.windowSizeCompact else SETTINGS.windowSize,
	})
	-- Regenbogen-Stil: Rand und Kopfleiste laufen im Regenbogen
	local shellStroke = panel.shell:FindFirstChildOfClass("UIStroke")
	if shellStroke then
		shellStroke.Thickness += 2
		UI.fx.rainbow(shellStroke, panel.holder)
	end
	-- Kopfleiste und ihr Eckstück: gleicher wandernder Regenbogen
	local headGradients = {}
	for _, inst in panel.header:GetDescendants() do
		if inst:IsA("UIGradient") and (inst.Parent == panel.header or inst.Parent.Name == "Square") then
			inst.Color = Style.rainbowSequence()
			inst.Rotation = 0
			table.insert(headGradients, inst)
		end
	end
	if #headGradients > 0 then
		UI.fx.animate(panel.holder, function(now)
			for _, g in headGradients do
				g.Offset = Vector2.new(math.sin(now * 0.8) * 0.25, 0)
			end
		end)
	end

	local body = panel.body
	-- 15.12.2026: Handy = zwei Spalten (artParent links, body rechts), sonst alles untereinander
	local artParent: Instance = body
	if compact then
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		}, body)
		artParent = UI.new("Frame", { Name = "Left", Size = UDim2.new(0.46, -5, 1, -8), LayoutOrder = 1 }, body)
		body = UI.new("Frame", { Name = "Right", Size = UDim2.new(0.54, -5, 1, -8), LayoutOrder = 2 }, body)
	end
	UI.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = if compact then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 6 else 8),
	}, body)

	local headline = UI.text({
		Name = "Headline",
		text = T.headline,
		font = "title",
		size = if compact then 22 else 28,
		Size = UDim2.new(1, -16, 0, if compact then 56 else 34),
		TextWrapped = compact,
		LayoutOrder = 1,
		ZIndex = 4,
	}, body)
	UI.fx.rainbowColor(headline, "TextColor3")

	-- Ruhiger Farbverlauf hinter der Silhouette, darüber einzelne Lichtpunkte. 22.12.2026 (Wunsch des Nutzers): Farben der
	-- normalen Fenster statt Lila und Blau, der schwarze Umriss hebt sich davon deutlich ab.
	-- 22.12.2026 (Wunsch des Nutzers): im Limited-Stil, mit dem Limited-Rahmen der Karten (Kit/CardFrame) rund ums Bild
	local artHolder: Frame = UI.new("Frame", {
		Name = "ArtHolder",
		Size = if compact then UDim2.fromScale(1, 1) else UDim2.new(1, -20, 0, SETTINGS.artHeight),
		LayoutOrder = 2,
		ZIndex = 3,
	}, artParent)
	local artFace: Frame = UI.new("Frame", {
		Name = "ArtFace",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -40, 1, -54),
	}, artHolder)
	CardFrame.apply({ owner = artHolder, face = artFace, size = Vector2.new(240, 110), id = "Limited" })
	local art: Frame = UI.new("Frame", {
		Name = "Art",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Style.colors.white,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		ZIndex = 3,
		corner = Style.corner.field,
		stroke = { color = Style.colors.outline, thickness = Style.stroke.field },
	}, artFace)
	local bg = Instance.new("UIGradient")
	bg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Style.colors.panelTop),
		ColorSequenceKeypoint.new(0.5, Style.colors.panelBottom),
		ColorSequenceKeypoint.new(1, Style.colors.field),
	})
	bg.Rotation = 100
	bg.Parent = art
	local light = UI.rays(art, true, 4, Color3.fromHex("FFE792"), 5)
	light.SizeConstraint = Enum.SizeConstraint.RelativeXY
	light.Position = UDim2.fromScale(0.5, 0.5)
	light.Size = UDim2.fromScale(1.04, 1.14)
	buildAura(art, if compact then SETTINGS.auraSparksCompact else SETTINGS.auraSparks)
	local shadow = Aura.glow(art, Style.colors.outline, 0.5, 5)
	shadow.Name = "Shadow"
	shadow.Position = UDim2.fromScale(0.5, 0.918)
	shadow.Size = UDim2.fromScale(0.52, 0.13)
	-- Schwarzer Schatten: echtes Dino-Modell im ViewportFrame, ganz schwarz eingefärbt (ImageColor3)
	local silhouette: GuiObject = UI.new("ViewportFrame", {
		Name = "Silhouette",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.92, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.new(1, 1, 1),
		ImageColor3 = Color3.new(0, 0, 0),
		ZIndex = 6,
	}, art)
	if not buildModel(silhouette :: ViewportFrame) then
		silhouette:Destroy()
		silhouette = UI.icon("dino", SETTINGS.silhouetteSize, art, {
			Name = "Silhouette",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			ZIndex = 6,
		})
		if silhouette:IsA("ImageLabel") then
			silhouette.ImageColor3 = Color3.new(0, 0, 0)
		elseif silhouette:IsA("TextLabel") then
			silhouette.TextColor3 = Color3.new(0, 0, 0)
		end
	end
	local base = silhouette.Position
	UI.fx.animate(silhouette, function(now)
		local bob = math.sin(now * 1.8)
		silhouette.Position = base + UDim2.fromOffset(0, bob * 3.5)
		shadow.BackgroundTransparency = 0.54 - bob * 0.08
	end)
	local question = UI.text({
		Name = "Question",
		text = "?",
		font = "title",
		size = 54,
		color = Style.colors.white,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		ZIndex = 7,
	}, art)
	-- Schild "LIMITED" im Pink der Limited-Karten (DinoBuilder.LIMITED_COLOR), Regenbogen-Rand wie beim Limited-Paket
	local tag: Frame = UI.new("Frame", {
		Name = "Limited",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, if compact then 66 else 76, 0, if compact then 24 else 26),
		Size = UDim2.fromOffset(if compact then 124 else 150, if compact then 34 else 40),
		BackgroundColor3 = Style.colors.white,
		BackgroundTransparency = 0,
		Rotation = -8,
		ZIndex = 12,
		corner = 12,
		gradient = { top = Color3.fromRGB(255, 104, 186), bottom = Color3.fromRGB(214, 22, 122) },
	}, artHolder)
	UI.text({
		Name = "Text",
		text = "⭐ " .. T.limited,
		font = "title",
		size = if compact then 20 else 25,
		color = Style.colors.white,
		textStroke = 2.4,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, tag)
	local tagStroke = Instance.new("UIStroke")
	tagStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tagStroke.Thickness = 3.5
	tagStroke.Color = Color3.new(1, 1, 1)
	tagStroke.Parent = tag
	UI.fx.rainbow(tagStroke, tag)
	UI.fx.pulse(tag, "Rotation", -11, -5, 0.6)
	local shine = UI.new("Frame", {
		Name = "Shine",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 9,
	}, art)
	local sweep = UI.fx.sweep(shine, Style.corner.field, 9)

	-- 22.12.2026 (Wunsch des Nutzers): GROSS, dass er mitwächst (wie das Band im Weihnachts-Shop, mit wachsenden Balken)
	GrowBand.new(body, { text = T.grow, small = T.growSmall, size = UDim2.new(1, -20, 0, if compact then 58 else 76), compact = compact, layoutOrder = 3 })

	-- Bedingung und Fortschritt
	UI.text({
		Name = "Requirement",
		text = T.requirement,
		size = if compact then 15 else 17,
		Size = UDim2.new(1, -24, 0, if compact then 38 else 22),
		TextWrapped = true,
		LayoutOrder = 4,
		ZIndex = 4,
	}, body)
	local bars: Frame = UI.new("Frame", {
		Name = "Bars",
		Size = UDim2.new(1, -24, 0, 30),
		LayoutOrder = 5,
		ZIndex = 4,
	}, body)
	-- Je Ziel ein Balken; gibt es nur eins, geht er über die ganze Breite (nil = dieses Ziel gibt es nicht)
	local rebirthGoal: number? = FreeDino.rebirthGoal
	local ageGoal: number? = FreeDino.ageGoal
	local worldBar = if ageGoal
		then UI.progress({
			parent = bars,
			name = "World",
			color = "confirm",
			size = if rebirthGoal then UDim2.new(0.62, -4, 1, 0) else UDim2.fromScale(1, 1),
			value = 1,
			max = ageGoal,
		})
		else nil
	local rebirthBar = if rebirthGoal
		then UI.progress({
			parent = bars,
			name = "Rebirth",
			color = "amber",
			size = if ageGoal then UDim2.new(0.38, -4, 1, 0) else UDim2.fromScale(1, 1),
			position = UDim2.fromScale(1, 0),
			anchor = Vector2.new(1, 0),
			value = 0,
			max = rebirthGoal,
		})
		else nil

	local claimButton
	claimButton = UI.button({
		name = "Claim",
		text = T.claim,
		icon = "gift",
		color = "confirm",
		sound = "claim",
		size = if compact then SETTINGS.claimSizeCompact else Vector2.new(260, 56),
		layoutOrder = 6,
		parent = body,
		onClick = function()
			FreeDinoController.claim()
		end,
	})

	local function paint()
		local s = state or {}
		local age = tonumber(s.age) or 1
		local rebirths = tonumber(s.rebirths) or 0
		if worldBar and ageGoal then
			worldBar.set(math.min(age, ageGoal), ageGoal, fill(T.worldProgress, math.min(age, ageGoal), ageGoal))
		end
		if rebirthBar and rebirthGoal then
			rebirthBar.set(math.min(rebirths, rebirthGoal), rebirthGoal, fill(T.rebirthProgress, math.min(rebirths, rebirthGoal), rebirthGoal))
		end
		if s.claimed then
			claimButton.setText(T.claimed)
			claimButton.setColor("amber")
			claimButton.setEnabled(false)
			question.Visible = false
			if silhouette:IsA("ImageLabel") or silhouette:IsA("ViewportFrame") then
				(silhouette :: any).ImageColor3 = Color3.new(1, 1, 1)
			end
			headline.Text = dinoName()
		elseif s.eligible then
			claimButton.setText(T.claim)
			claimButton.setColor("confirm")
			claimButton.setEnabled(not claiming)
		else
			claimButton.setText(T.claim)
			claimButton.setColor("inactive")
			claimButton.setEnabled(false)
		end
	end

	return {
		panel = panel,
		paint = paint,
		sweep = sweep,
	}
end

---------------------------------------------------------------------------
-- HUD-Knopf
---------------------------------------------------------------------------
local function buildHudButton()
	local HudTile: any = require(Client.UIStyle:WaitForChild("HudTile") :: ModuleScript)
	local dock = HudTile.dock(UI.screen("hud"))
	local button = HudTile.new(dock.frame, {
		name = "FreeDinoButton",
		label = if T.hudButton == "FREE" then "FREE DINO" else T.hudButton,
		icon = "dino",
		color = { top = Style.colors.panelTop, bottom = Style.colors.panelBottom }, -- 22.12.2026: Farbe der normalen Fenster
	}, dock.metrics, nil, function()
		FreeDinoController.open()
	end)
	-- 22.12.2026 (Wunsch des Nutzers): der Dino selbst als schwarzer Umriss (noch nicht freigeschaltet) statt des Icons
	task.spawn(function()
		local view: ViewportFrame = UI.new("ViewportFrame", {
			Name = "Silhouette",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(SETTINGS.tileCenter.X, SETTINGS.tileCenter.Y),
			Size = UDim2.fromScale(SETTINGS.tileSize.X, SETTINGS.tileSize.Y),
			BackgroundTransparency = 1,
			Active = false,
			ImageColor3 = Color3.new(0, 0, 0),
			ZIndex = 4,
		}, button.button)
		local ok, built = pcall(buildModel, view, SETTINGS.tileDirection)
		if ok and built then
			button.icon.Visible = false
		else
			view:Destroy()
		end
	end)
	button.badge = UI.textBadge(button.button, dock.metrics.button)
	button.dock = dock
	dock.add("FreeDino", 0, button)
	-- Wunsch des Nutzers 20.12.2026: kleiner Regenbogen-Rand, der leuchtet und sich dreht
	do
		local rim = Instance.new("Frame")
		rim.Name = "RainbowRim"
		rim.BackgroundTransparency = 1
		rim.Size = UDim2.new(1, 4, 1, 4)
		rim.Position = UDim2.fromOffset(-2, -2)
		rim.ZIndex = 3
		rim.Active = false
		local corner = button.body:FindFirstChildOfClass("UICorner")
		local rc = Instance.new("UICorner")
		rc.CornerRadius = if corner then corner.CornerRadius else UDim.new(0, 12)
		rc.Parent = rim
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = 3
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Parent = rim
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
			ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 170, 40)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 240, 60)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 230, 100)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(60, 170, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(170, 90, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 70, 70)),
		})
		grad.Parent = stroke
		rim.Parent = button.body
		local RunService = game:GetService("RunService")
		local conn
		local function watch()
			if button.button.Visible and conn == nil then
				conn = RunService.RenderStepped:Connect(function()
					local t = os.clock()
					grad.Rotation = (t * 120) % 360
					stroke.Transparency = 0.15 * (0.5 + 0.5 * math.sin(t * 4))
				end)
			elseif not button.button.Visible and conn then
				conn:Disconnect()
				conn = nil
			end
		end
		button.button:GetPropertyChangedSignal("Visible"):Connect(watch)
		watch()
	end
	return button
end

local function refreshHud()
	if hud == nil then
		return
	end
	-- Kampf und Platz regelt HudTile.dock; in der Ei-Vorschau bleibt die Kachel stehen (22.12.2026)
	hud.dock.show("FreeDino", state ~= nil and state.enabled == true and state.claimed ~= true)
	hud.badge.set(if state and state.eligible and not state.claimed then "1" else nil)
end

local function setState(newState)
	if type(newState) ~= "table" then
		return
	end
	state = newState
	refreshHud()
	if window then
		window.paint()
	end
	if not autoOpened and state.enabled and state.eligible and not state.claimed then
		autoOpened = true
		task.delay(SETTINGS.autoOpenDelay, function()
			if state and not state.claimed then
				FreeDinoController.open()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
function FreeDinoController.open()
	if window == nil then
		window = buildWindow()
	end
	window.panel.open()
	window.paint()
	task.delay(0.35, function()
		window.sweep()
	end)
end

function FreeDinoController.close()
	if window then
		window.panel.close()
	end
end

function FreeDinoController.claim()
	if claiming or remotes.Claim == nil then
		return
	end
	claiming = true
	if window then
		window.paint()
	end
	task.spawn(function()
		local ok, result = pcall(function()
			return remotes.Claim:InvokeServer()
		end)
		claiming = false
		if ok and type(result) == "table" then
			if type(result.state) == "table" then
				setState(result.state)
			end
			if result.ok then
				-- 13.12.2026: Belohnungs-Fenster im neuen Stil (Kit.reward) statt Meldung
				local done = (string.gsub(T.done, "{name}", dinoName()))
				-- 21.12.2026 (Wunsch des Nutzers): grosses Bild mit dem brüllenden Giganotosaurus; sonst das alte Fenster
				FreeDinoController.close()
				local okReveal, revealed = pcall(function()
					local reveal = require(Client:WaitForChild("UIStyle"):WaitForChild("DinoReveal") :: ModuleScript) :: any
					return reveal.show({
						dinoId = FreeDino.dinoId,
						variant = FreeDino.variant,
						title = "FREE DINO!",
						name = dinoName(),
						tags = { T.limited, string.upper(tostring(FreeDino.variant)) },
						banner = T.grow,
						bannerSmall = T.growSmall,
						buttonText = "AWESOME!",
					})
				end)
				if not okReveal then
					warn(`[FreeDino] Bild: {revealed}`)
				end
				local shown = (okReveal and revealed == true) or type(UI.reward) == "function"
					and pcall(UI.reward, {
						title = "FREE DINO!",
						icon = "dino",
						items = { { icon = "dino", amount = dinoName(), label = "LIMITED" } },
						text = done,
					})
				if not shown then
					OldKit.toast(done, "success")
				end
			else
				OldKit.toast(result.message or T.failed, "warning")
			end
		else
			OldKit.toast(T.failed, "warning")
		end
		if window then
			window.paint()
		end
	end)
end

function FreeDinoController:Start()
	if FreeDino.enabled ~= true then
		return
	end
	local ok, err = pcall(function()
		remotes.GetState = Net.func("FreeDino", "GetState")
		remotes.Claim = Net.func("FreeDino", "Claim")
		remotes.State = Net.event("FreeDino", "State")
	end)
	if not ok then
		warn(`[FreeDino] Remotes fehlen: {err}`)
		return
	end
	hud = buildHudButton()
	remotes.State.OnClientEvent:Connect(setState)
	local got, initial = pcall(function()
		return remotes.GetState:InvokeServer()
	end)
	if got then
		setState(initial)
	end
end

return FreeDinoController
