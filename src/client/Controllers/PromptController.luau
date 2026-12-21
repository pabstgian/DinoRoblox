--!strict
--[[
	PromptController – eigene Tasten-Hinweise statt der Roblox-Standard-Prompts (10.12.2026, Auftrag des Nutzers:
	"diese Tastenvorgabenerklärungen entfernen; wo es eine braucht, z. B. Ei öffnen, schön und zum Stil passend").

	  - Jede ProximityPrompt im Spiel bekommt lokal Style = Custom: Roblox zeigt seinen grauen Kasten nicht mehr.
	  - Individual egg prompts replace the shop prompt. The Battle station retains its own short-range action.
	  - Am Ei erscheinen Öffnen und ggf. 3× Öffnen zusammen unter der zugehörigen Ei-Vorschau (EggWorld).
	  - Alle übrigen Prompts (Zeitalter-Portal, Park-Portal, Fusion, Bestenlisten) zeigen einen
	    kleinen Hinweis im UI-Stil (UIStyle/Theme): dunkle Tafel mit Kontur, Bonbon-Taste in Bernstein mit Lippe und
	    Glanz, Aktion weiss mit Kontur, Name klein darüber. Mehrere Prompts am selben Ort stehen untereinander.
	  - Handy: Hinweis antippen löst den Prompt aus (InputHoldBegin/End). Gamepad: Knopf-Name auf der Taste.
	Gelesen wird nur ProximityPromptService (PromptShown/PromptHidden). Auslösen und Logik bleiben bei den
	bisherigen Controllern (LobbyController, MenuController, EggPreviewController, ParkController).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local Theme = Kit.Theme
local EggWorld = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("EggWorld") :: ModuleScript)

local SETTINGS = {
	--- Zonen (Attribut "Zone" am Zonen-Model), deren Prompt lokal aus ist.
	disabledZones = { Shop = true } :: { [string]: boolean },
	--- Grösse eines Hinweises (Pixel) und Abstand über dem Anker (Studs).
	width = 224,
	touchWidth = 182,
	height = 56,
	gap = 10,
	studsAbove = 2.2,
	--- 19.12.2026 (Wunsch des Nutzers: Hinweise kleiner): Massstab der ganzen Tafel.
	hintScale = 0.7,
	touchHintScale = 0.7,
	keySize = 38,
	popTime = 0.16,
	eggWidth = 150,
	eggTouchWidth = 124,
	eggHeight = 50,
}

local PromptController = {}

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

type Hint = { prompt: ProximityPrompt, frame: Frame, scale: UIScale }
type Board = { gui: LayerCollector, list: Frame, hints: { Hint } }

local boards: { [Instance]: Board } = {}
local hintOf: { [ProximityPrompt]: Hint } = {}

--- Zonen-Model (Attribut "Zone") über dem Prompt, sonst nil.
local function zoneOf(prompt: ProximityPrompt): string?
	local node: Instance? = prompt.Parent
	while node ~= nil and node ~= Workspace do
		local zone = node:GetAttribute("Zone")
		if type(zone) == "string" then
			return zone
		end
		node = node.Parent
	end
	return nil
end

--- Prompt lokal umstellen: eigener Stil, gewisse Zonen aus.
local function adopt(inst: Instance)
	if not inst:IsA("ProximityPrompt") then
		return
	end
	local prompt = inst :: ProximityPrompt
	prompt.Style = Enum.ProximityPromptStyle.Custom
	local zone = zoneOf(prompt)
	if zone == "Battle" and prompt.Name == "ZonePrompt" then
		prompt.MaxActivationDistance = math.min(6, prompt.MaxActivationDistance)
	elseif zone ~= nil and SETTINGS.disabledZones[zone] then
		prompt.Enabled = false
	end
end

--- Text auf der Taste je Eingabeart.
local function keyLabel(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return ""
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		local name = prompt.GamepadKeyCode.Name
		return (name:gsub("^Button", ""))
	end
	local ok, text = pcall(function()
		return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	end)
	if ok and type(text) == "string" and text ~= "" then
		return string.upper(text)
	end
	return prompt.KeyboardKeyCode.Name
end

local function boardFor(adornee: Instance): Board
	local board = boards[adornee]
	if board ~= nil then
		return board
	end
	local width = if Kit.isTouch() then SETTINGS.touchWidth else SETTINGS.width
	local height = SETTINGS.height * 2 + SETTINGS.gap
	local k = if Kit.isTouch() then SETTINGS.touchHintScale else SETTINGS.hintScale
	local gui: BillboardGui = Kit.new("BillboardGui", {
		Name = "PromptHints", Adornee = adornee,
		-- 19.12.2026: immer vorn, sonst steckt der Hinweis im Schild oder Bildschirm dahinter (Park-Terminal)
		AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false,
		Size = UDim2.fromOffset(width * k, height * k),
		StudsOffset = Vector3.new(0, SETTINGS.studsAbove, 0),
		ClipsDescendants = false, Active = true,
	}, playerGui)
	local list: Frame = Kit.new("Frame", { Name = "List", Size = UDim2.fromScale(1 / k, 1 / k) }, gui)
	Kit.new("UIScale", { Scale = k }, list)
	gui.Enabled = playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
	Kit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, SETTINGS.gap),
	}, list)
	board = { gui = gui, list = list, hints = {} }
	boards[adornee] = board
	return board
end

local function trigger(prompt: ProximityPrompt)
	if not prompt.Enabled then
		return
	end
	prompt:InputHoldBegin()
	task.delay(math.max(prompt.HoldDuration, 0) + 0.05, function()
		if prompt.Parent ~= nil then
			prompt:InputHoldEnd()
		end
	end)
end

-- E und T bleiben echte ProximityPrompts. Die Ei-Vorschau steuert Position,
-- Massstab und Sichtbarkeit des ScreenGui für genau den aktiven Ei-Stand.
type EggButton = {
	hit: TextButton,
	triple: boolean,
	update: (Enum.ProximityPromptInputType) -> (),
}
type EggRow = {
	screen: ScreenGui,
	list: Frame,
	input: Enum.ProximityPromptInputType,
	buttons: { [ProximityPrompt]: EggButton },
	disconnect: () -> (),
}
local eggRows: { [Instance]: EggRow } = {}
local releaseEgg: { [ProximityPrompt]: () -> () } = {}

local function eggWidth(input: Enum.ProximityPromptInputType): number
	return if input == Enum.ProximityPromptInputType.Touch then SETTINGS.eggTouchWidth else SETTINGS.eggWidth
end

local function refreshEggRow(row: EggRow)
	local count, primary = 0, false
	for _, button in row.buttons do
		count += 1
		if not button.triple then primary = true end
		button.update(row.input)
	end
	row.list.Size = UDim2.fromOffset(count * eggWidth(row.input) + (count - 1) * SETTINGS.gap, SETTINGS.eggHeight)
	-- Beim Standwechsel kann T noch kurz existieren, obwohl E bereits weg ist.
	row.list.Visible = primary and playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
end

local function makeEggRow(adornee: Instance, input: Enum.ProximityPromptInputType): EggRow
	local screen: ScreenGui = Kit.new("ScreenGui", {
		Name = "EggActions", DisplayOrder = 11, Enabled = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)
	local list: Frame = Kit.new("Frame", {
		Name = "List", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(eggWidth(input), SETTINGS.eggHeight),
		list = { dir = "H", gap = SETTINGS.gap, ha = "Center", va = "Center" },
	}, screen)
	local row: EggRow = {
		screen = screen, list = list, input = input, buttons = {},
		disconnect = EggWorld.bindActions(adornee, screen, list),
	}
	eggRows[adornee] = row
	return row
end

local function eggButton(prompt: ProximityPrompt, triple: boolean, parent: Frame): EggButton
	local colors = Theme.colors
	local palette = if triple then Theme.buttons.info else Theme.buttons.amber
	local hit: TextButton = Kit.new("TextButton", {
		Name = if triple then "Triple" else "Open",
		LayoutOrder = if triple then 2 else 1, textStroke = false,
	}, parent)
	hit:SetAttribute("AutoClickSound", false)
	-- Nur der farbige Teil bewegt sich beim Drücken, die Trefferfläche bleibt stehen.
	local lip = Kit.new("Frame", {
		Name = "Lip", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.lipColor(palette), corner = 12,
		stroke = { color = colors.outline, thickness = 2.8 },
	}, hit)
	local face = Kit.new("Frame", {
		Name = "Face", Size = UDim2.new(1, 0, 1, -4),
		BackgroundColor3 = colors.white, gradient = palette, corner = 12,
	}, lip)
	local highlight = Kit.new("UIStroke", {
		Name = "Highlight", BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = colors.white, Thickness = 2.5,
	}, face)
	Kit.new("UIGradient", {
		Rotation = 90, Transparency = NumberSequence.new(0.24, 0.83),
	}, highlight)
	local key = Kit.new("Frame", {
		Name = "Key", Position = UDim2.new(0, 7, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(32, 32), BackgroundColor3 = colors.white, corner = 8,
		gradient = { top = colors.fieldStroke, bottom = colors.panelBottom },
		stroke = { color = colors.outline, thickness = 2 },
	}, face)
	local letter = Kit.text({
		Name = "Letter", font = "title", Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6), TextScaled = true, TextWrapped = false, textStroke = 2,
	}, key)
	local glyph = Kit.new("ImageLabel", {
		Name = "Gamepad", Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4),
		ScaleType = Enum.ScaleType.Fit,
	}, key)
	local action = Kit.text({
		Name = "Action", font = "title", size = 25, TextScaled = true,
		TextWrapped = false, textStroke = 2.3,
	}, face)
	Kit.fx.interactive(hit, lip, nil)
	local function update(input: Enum.ProximityPromptInputType)
		local touch = input == Enum.ProximityPromptInputType.Touch
		local left = if touch then 9 else 46
		hit.Size = UDim2.fromOffset(eggWidth(input), SETTINGS.eggHeight)
		key.Visible = not touch
		local image = if input == Enum.ProximityPromptInputType.Gamepad
			then UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode) else ""
		glyph.Image = image
		glyph.Visible = image ~= ""
		letter.Visible = image == ""
		letter.Text = keyLabel(prompt, input)
		action.Position = UDim2.fromOffset(left, 9)
		action.Size = UDim2.new(1, -left - 9, 1, -18)
		local name = prompt.ActionText
		if name == "" or name == "Open 1 egg" or name == "Open 3 eggs" then
			name = if triple then "3× Open" else "Open"
		end
		action.Text = name
	end
	return { hit = hit, triple = triple, update = update }
end

local function showEgg(adornee: Instance, prompt: ProximityPrompt, input: Enum.ProximityPromptInputType, triple: boolean)
	if not prompt.Enabled or not prompt:IsDescendantOf(Workspace) then return end
	local row = eggRows[adornee] or makeEggRow(adornee, input)
	local button = eggButton(prompt, triple, row.list)
	row.input = input
	row.buttons[prompt] = button
	refreshEggRow(row)

	local signals: { RBXScriptConnection } = {}
	local function release()
		if row.buttons[prompt] ~= button then return end
		releaseEgg[prompt] = nil
		row.buttons[prompt] = nil
		for _, signal in signals do signal:Disconnect() end
		button.hit:Destroy()
		if next(row.buttons) then
			refreshEggRow(row)
		else
			eggRows[adornee] = nil
			row.disconnect()
			row.screen:Destroy()
		end
	end
	releaseEgg[prompt] = release
	table.insert(signals, prompt.Destroying:Connect(release))
	table.insert(signals, prompt.AncestryChanged:Connect(function()
		if prompt.Parent ~= adornee or not prompt:IsDescendantOf(Workspace) then release() end
	end))
	table.insert(signals, prompt.Changed:Connect(function(property)
		if property == "Enabled" and not prompt.Enabled then
			release()
		elseif property == "KeyboardKeyCode" or property == "GamepadKeyCode" or property == "ActionText" then
			button.update(row.input)
		end
	end))
	button.hit.Activated:Connect(function()
		if row.buttons[prompt] == button and prompt.Parent == adornee and row.screen.Enabled
			and row.list.Visible and EggWorld.isActive(adornee) then
			trigger(prompt)
		end
	end)
end

--- Ein Hinweis: Tafel mit Bonbon-Taste links, Name klein und Aktion gross rechts.
local function buildHint(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, parent: Instance): Hint
	local ink = Theme.colors.outline
	local frame: Frame = Kit.new("Frame", {
		Name = "Hint_" .. prompt.Name,
		BackgroundColor3 = Theme.colors.white,
		Size = UDim2.new(1, 0, 0, SETTINGS.height),
		LayoutOrder = if prompt.KeyboardKeyCode == Enum.KeyCode.E then 2 else 1,
		corner = 12,
		stroke = { color = ink, thickness = 3 },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, parent)
	Kit.new("UIStroke", {
		Name = "Rim", BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Color3.fromHex("#A7DFFF"), Thickness = 1.5, Transparency = 0.64,
	}, frame)
	Kit.studs(frame, SETTINGS.width, SETTINGS.height, 0.85, 1, 12)
	local scale: UIScale = Kit.new("UIScale", { Scale = 0.6 }, frame)

	-- Die ganze Tafel bleibt antippbar. Die Taste zeigt die tatsächliche Eingabe.
	local k = SETTINGS.keySize
	local key: Frame = Kit.new("Frame", {
		Name = "Key", AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 9, 0.5, 2), Size = UDim2.fromOffset(k, k),
		ZIndex = 2, BackgroundColor3 = Color3.fromHex("#AD520E"),
		corner = 9, stroke = { color = ink, thickness = 2.5 },
	}, frame)
	local face: Frame = Kit.new("Frame", {
		Name = "Face", Position = UDim2.fromOffset(0, -4), Size = UDim2.fromScale(1, 1),
		ZIndex = 3, BackgroundColor3 = Theme.colors.white, gradient = Theme.families.amber,
		corner = 9, stroke = { color = ink, thickness = 2 },
	}, key)
	Kit.new("UIStroke", {
		Name = "Highlight", BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Theme.colors.white, Thickness = 2, Transparency = 0.48,
	}, face)
	if inputType == Enum.ProximityPromptInputType.Touch then
		-- Fingerspitze mit Berührungsring, ohne geräteabhängiges Emoji.
		local ring = Kit.new("Frame", {
			Name = "Tap", AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.45, 0.42), Size = UDim2.fromOffset(17, 17),
			ZIndex = 4, corner = Theme.corner.round, stroke = { color = ink, thickness = 2.5 },
		}, face)
		Kit.new("Frame", {
			Name = "Finger", AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 3, 0.5, 6), Size = UDim2.fromOffset(9, 19),
			Rotation = -28, ZIndex = 5, BackgroundColor3 = Theme.colors.white,
			corner = Theme.corner.round, stroke = { color = ink, thickness = 2 },
		}, ring)
	else
		Kit.text({
			Name = "Letter", font = "title", text = keyLabel(prompt, inputType),
			Position = UDim2.fromOffset(4, 5), Size = UDim2.new(1, -8, 1, -10),
			color = Theme.colors.textOnLight, TextScaled = true, TextWrapped = false,
			textStroke = false, ZIndex = 4,
		}, face)
	end

	local textX = k + 20
	local hasObject = prompt.ObjectText ~= ""
	if hasObject then
		Kit.text({
			Name = "Object", font = "title", text = prompt.ObjectText,
			Position = UDim2.fromOffset(textX, 5), Size = UDim2.new(1, -textX - 9, 0, 17),
			color = Color3.fromHex("#8CE6FF"), align = "Left", TextScaled = true,
			TextWrapped = false, textStroke = 1.6, ZIndex = 2,
		}, frame)
	end
	Kit.text({
		Name = "Action", font = "title", text = prompt.ActionText,
		Position = UDim2.fromOffset(textX, if hasObject then 23 else 13),
		Size = UDim2.new(1, -textX - 9, 0, if hasObject then 26 else 30),
		align = "Left", TextScaled = true, TextWrapped = false, textStroke = 2, ZIndex = 2,
	}, frame)

	-- Antippen / Klicken löst aus (Handy; am PC geht auch die Taste)
	local hit: TextButton = Kit.new("TextButton", {
		Name = "Hit",
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		textStroke = false,
	}, frame)
	hit:SetAttribute("AutoClickSound", false)
	hit.Activated:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.92 }):Play()
		task.delay(0.07, function()
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
		trigger(prompt)
	end)

	TweenService:Create(scale, TweenInfo.new(SETTINGS.popTime, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	return { prompt = prompt, frame = frame, scale = scale }
end

local function onShown(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or hintOf[prompt] ~= nil or releaseEgg[prompt] ~= nil then
		return
	end
	local adornee = prompt.Parent
	if adornee == nil or not (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model")) then
		return
	end
	local action = prompt:GetAttribute("LobbyAction")
	local triple = action == "EggTriple" or prompt.Name == "EggTriplePrompt"
	if triple or action == "EggBuy" or prompt.Name == "EggBuyPrompt" then
		showEgg(adornee, prompt, inputType, triple)
		return
	end
	local board = boardFor(adornee)
	local hint = buildHint(prompt, inputType, board.list)
	table.insert(board.hints, hint)
	hintOf[prompt] = hint
end

local function onHidden(prompt: ProximityPrompt)
	local release = releaseEgg[prompt]
	if release then
		release()
		return
	end
	local hint = hintOf[prompt]
	if hint == nil then
		return
	end
	hintOf[prompt] = nil
	local frame = hint.frame
	local tween = TweenService:Create(hint.scale, TweenInfo.new(0.1), { Scale = 0.5 })
	tween:Play()
	task.delay(0.1, function()
		frame:Destroy()
	end)
	for a, board in boards do
		local index = table.find(board.hints, hint)
		if index ~= nil then
			table.remove(board.hints, index)
			if #board.hints == 0 then
				boards[a] = nil
				task.delay(0.12, function()
					if boards[a] ~= board then
						board.gui:Destroy()
					end
				end)
			end
			break
		end
	end
end

function PromptController:Init() end

function PromptController:Start()
	playerGui:GetAttributeChangedSignal("DinosaurrOverlayQuiet"):Connect(function()
		local enabled = playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
		for _, board in boards do
			board.gui.Enabled = enabled
		end
		for _, row in eggRows do refreshEggRow(row) end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		local preferred = UserInputService.PreferredInput
		local input = if preferred == Enum.PreferredInput.Touch then Enum.ProximityPromptInputType.Touch
			elseif preferred == Enum.PreferredInput.Gamepad then Enum.ProximityPromptInputType.Gamepad
			else Enum.ProximityPromptInputType.Keyboard
		for _, row in eggRows do
			row.input = input
			refreshEggRow(row)
		end
	end)
	for _, inst in Workspace:QueryDescendants("ProximityPrompt") do -- 20.12.2026: statt alle 100'000 Teile durchzugehen
		adopt(inst)
	end
	Workspace.DescendantAdded:Connect(adopt)
	ProximityPromptService.PromptShown:Connect(onShown)
	ProximityPromptService.PromptHidden:Connect(onHidden)
end

return PromptController
