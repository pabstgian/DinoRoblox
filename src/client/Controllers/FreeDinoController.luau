--!nonstrict
--[[
	FreeDinoController – Gratis-Limited-Dino (10.12.2026, Config/FreeDino, Server: FreeDinoService).

	Knopf "GRATIS" rechts im HUD (Regenbogen-Rand, Dino-Schatten), solange der Dino nicht abgeholt ist.
	Fenster im Regenbogen-Stil: "Dein Dino wartet auf dich!", schwarzer Dino-Schatten auf drehenden
	Regenbogen-Strahlen, Schild "LIMITED", Bedingung mit Fortschrittsbalken (Welt x/4, Rebirth x/1) und
	grüner Knopf "KOSTENLOS" (gesperrt, bis eine Bedingung erfüllt ist). Der Server prüft alles selbst.
	Ist die Bedingung erfüllt und der Dino noch nicht abgeholt, öffnet sich das Fenster einmal pro Sitzung von selbst.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local FreeDino: any = require(Shared:WaitForChild("Config"):WaitForChild("FreeDino") :: ModuleScript)

local Client = script.Parent.Parent
local UI: any = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local OldKit: any = require(Client:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
local Style = UI.Theme

local SETTINGS = {
	windowSize = Vector2.new(460, 470),
	hudButtonSize = Vector2.new(118, 54),
	--- Platz des HUD-Knopfs (rechter Rand, Anteil der Bildschirmhöhe)
	hudAnchorY = 0.27,
	hudMarginRight = 16,
	artHeight = 190,
	silhouetteSize = 170,
	raySpeed = 25,
	--- Blick der Kamera auf den Dino (von der Seite, leicht von oben) und Bildfüllung
	cameraDirection = Vector3.new(-1, 0.22, -0.32).Unit,
	cameraFov = 30,
	cameraFit = 0.6,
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
local function buildModel(viewport: ViewportFrame): boolean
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
		variant = "None",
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
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.Magnitude / 2, 0.5)
	local distance = radius / math.sin(math.rad(SETTINGS.cameraFov / 2)) * SETTINGS.cameraFit
	camera.CFrame = CFrame.lookAt(box.Position + SETTINGS.cameraDirection * distance, box.Position)
	return true
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local function buildWindow()
	local panel = UI.panel({
		name = "FreeDino",
		title = T.title,
		icon = "gift",
		family = "progress",
		size = SETTINGS.windowSize,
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
	UI.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, body)

	local headline = UI.text({
		Name = "Headline",
		text = T.headline,
		font = "title",
		size = 28,
		Size = UDim2.new(1, -16, 0, 34),
		LayoutOrder = 1,
		ZIndex = 4,
	}, body)
	UI.fx.rainbowColor(headline, "TextColor3")

	-- Bild: Regenbogen-Strahlen, schwarzer Schatten, LIMITED-Schild
	local art: Frame = UI.new("Frame", {
		Name = "Art",
		Size = UDim2.new(1, -24, 0, SETTINGS.artHeight),
		BackgroundColor3 = Style.colors.white,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		LayoutOrder = 2,
		ZIndex = 3,
		corner = Style.corner.field,
		stroke = { color = Style.colors.outline, thickness = Style.stroke.field },
	}, body)
	local bg = Instance.new("UIGradient")
	bg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 140)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 190, 255)),
	})
	bg.Rotation = 45
	bg.Parent = art
	UI.fx.spin(bg, 20, art)
	local rays = UI.rays(art, true, 4)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(1.3, 1.3)
	UI.fx.spin(rays, SETTINGS.raySpeed, art)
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
		silhouette.Position = base + UDim2.fromOffset(0, math.sin(now * 2) * 5)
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
	local tag = UI.text({
		Name = "Limited",
		text = T.limited,
		font = "title",
		size = 20,
		color = Style.colors.white,
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(110, 32),
		BackgroundColor3 = Color3.fromRGB(255, 38, 38),
		BackgroundTransparency = 0,
		Rotation = -8,
		ZIndex = 8,
		corner = 10,
	}, art)
	local tagStroke = Instance.new("UIStroke")
	tagStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tagStroke.Thickness = 3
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

	-- Bedingung und Fortschritt
	UI.text({
		Name = "Requirement",
		text = T.requirement,
		size = 17,
		Size = UDim2.new(1, -24, 0, 22),
		TextWrapped = true,
		LayoutOrder = 3,
		ZIndex = 4,
	}, body)
	local bars: Frame = UI.new("Frame", {
		Name = "Bars",
		Size = UDim2.new(1, -24, 0, 30),
		LayoutOrder = 4,
		ZIndex = 4,
	}, body)
	local worldBar = UI.progress({
		parent = bars,
		name = "World",
		color = "confirm",
		size = UDim2.new(0.62, -4, 1, 0),
		value = 1,
		max = FreeDino.ageGoal,
	})
	local rebirthBar = UI.progress({
		parent = bars,
		name = "Rebirth",
		color = "amber",
		size = UDim2.new(0.38, -4, 1, 0),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		value = 0,
		max = FreeDino.rebirthGoal,
	})

	local claimButton
	claimButton = UI.button({
		name = "Claim",
		text = T.claim,
		icon = "gift",
		color = "confirm",
		sound = "claim",
		size = Vector2.new(260, 56),
		layoutOrder = 5,
		parent = body,
		onClick = function()
			FreeDinoController.claim()
		end,
	})

	local function paint()
		local s = state or {}
		local age = tonumber(s.age) or 1
		local rebirths = tonumber(s.rebirths) or 0
		worldBar.set(math.min(age, FreeDino.ageGoal), FreeDino.ageGoal, fill(T.worldProgress, math.min(age, FreeDino.ageGoal), FreeDino.ageGoal))
		rebirthBar.set(math.min(rebirths, FreeDino.rebirthGoal), FreeDino.rebirthGoal, fill(T.rebirthProgress, math.min(rebirths, FreeDino.rebirthGoal), FreeDino.rebirthGoal))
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
	local root = UI.screen("hud")
	local button = UI.button({
		name = "FreeDinoButton",
		text = T.hudButton,
		icon = "gift",
		color = "robux",
		size = SETTINGS.hudButtonSize,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -SETTINGS.hudMarginRight, SETTINGS.hudAnchorY, 0),
		parent = root,
		onClick = function()
			FreeDinoController.open()
		end,
	})
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 4
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = button.body
	UI.fx.rainbow(stroke, button.button)
	local scale = Instance.new("UIScale")
	scale.Parent = button.button
	UI.fx.pulse(scale, "Scale", 0.96, 1.06, 0.7)
	button.button.Visible = false
	return button
end

local function refreshHud()
	if hud == nil then
		return
	end
	hud.button.Visible = state ~= nil and state.enabled == true and state.claimed ~= true
	hud.setBadge(if state and state.eligible and not state.claimed then 1 else 0)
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
				local shown = type(UI.reward) == "function"
					and pcall(UI.reward, {
						title = "GRATIS-DINO!",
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
