--!strict
--[[
	PromptController – eigene Tasten-Hinweise statt der Roblox-Standard-Prompts (10.12.2026, Auftrag des Nutzers:
	"diese Tastenvorgabenerklärungen entfernen; wo es eine braucht, z. B. Ei öffnen, schön und zum Stil passend").

	  - Jede ProximityPrompt im Spiel bekommt lokal Style = Custom: Roblox zeigt seinen grauen Kasten nicht mehr.
	  - Zonen in SETTINGS.disabledZones (Eier-Shop, Kampf) schalten ihren Zonen-Prompt lokal ab: Eier haben eigene
	    Prompts, Kämpfen geht über den HUD-Knopf. So nimmt der Zonen-Prompt den Eiern auch nicht die Taste E weg.
	  - Alle übrigen Prompts (Ei öffnen, 3 Eier, Zeitalter-Portal, Park-Portal, Fusion, Bestenlisten) zeigen einen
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

local Theme = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript) :: any

local SETTINGS = {
	--- Zonen (Attribut "Zone" am Zonen-Model), deren Prompt lokal aus ist.
	disabledZones = { Shop = true, Battle = true } :: { [string]: boolean },
	--- Grösse eines Hinweises (Pixel) und Abstand über dem Anker (Studs).
	width = 230,
	height = 58,
	gap = 6,
	studsAbove = 2.2,
	keySize = 40,
	--- Bonbon-Taste
	keyColor = Color3.fromRGB(255, 197, 49),
	keyLip = Color3.fromRGB(176, 112, 12),
	keyText = Color3.fromRGB(13, 14, 18),
	popTime = 0.16,
}

local PromptController = {}

local player = Players.LocalPlayer

type Hint = { prompt: ProximityPrompt, frame: Frame, scale: UIScale }
type Board = { gui: BillboardGui, list: Frame, hints: { Hint } }

local boards: { [Instance]: Board } = {}
local hintOf: { [ProximityPrompt]: Hint } = {}

local function color(key: string, fallback: Color3): Color3
	local c = Theme and Theme.colors and Theme.colors[key]
	return if typeof(c) == "Color3" then c else fallback
end

local function font(): Enum.Font
	local f = Theme and Theme.fonts and Theme.fonts.title
	return if typeof(f) == "EnumItem" then f else Enum.Font.FredokaOne
end

local function new(className: string, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

local function stroke(parent: Instance, thickness: number, c: Color3?)
	new("UIStroke", {
		Thickness = thickness,
		Color = c or color("outline", Color3.fromRGB(13, 14, 18)),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function textStroke(label: TextLabel, thickness: number)
	new("UIStroke", { Thickness = thickness, Color = color("outline", Color3.fromRGB(13, 14, 18)), Parent = label })
end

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
	if zone ~= nil and SETTINGS.disabledZones[zone] then
		prompt.Enabled = false
	end
end

--- Text auf der Taste je Eingabeart.
local function keyLabel(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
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
	local gui: BillboardGui = new("BillboardGui", {
		Name = "PromptHints",
		Adornee = adornee,
		-- AlwaysOnTop zeichnete in Studio nichts (Test 10.12.2026); normal reicht, der Hinweis steht vor dem Ei.
		AlwaysOnTop = false,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(SETTINGS.width, SETTINGS.height * 2 + SETTINGS.gap),
		StudsOffset = Vector3.new(0, SETTINGS.studsAbove, 0),
		ClipsDescendants = false,
		Active = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local list: Frame = new("Frame", { Name = "List", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, SETTINGS.gap),
		Parent = list,
	})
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

--- Ein Hinweis: Tafel mit Bonbon-Taste links, Name klein und Aktion gross rechts.
local function buildHint(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, parent: Instance): Hint
	local outline = color("outline", Color3.fromRGB(13, 14, 18))
	local frame: Frame = new("Frame", {
		Name = "Hint_" .. prompt.Name,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(SETTINGS.width, SETTINGS.height),
		LayoutOrder = if prompt.KeyboardKeyCode == Enum.KeyCode.E then 2 else 1,
		Parent = parent,
	})
	corner(frame, 12)
	stroke(frame, 3)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(color("panelTop", Color3.fromRGB(36, 69, 58)), color("panelBottom", Color3.fromRGB(19, 42, 33))),
		Parent = frame,
	})
	local scale: UIScale = new("UIScale", { Scale = 0.6, Parent = frame })

	-- Bonbon-Taste: Lippe unten, Fläche, Glanz oben, Buchstabe
	local k = SETTINGS.keySize
	local keyHolder: Frame = new("Frame", {
		Name = "Key",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 9, 0.5, -2),
		Size = UDim2.fromOffset(k, k),
		Parent = frame,
	})
	local lip: Frame = new("Frame", {
		Name = "Lip",
		BackgroundColor3 = SETTINGS.keyLip,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.fromScale(1, 1),
		Parent = keyHolder,
	})
	corner(lip, 9)
	stroke(lip, 2.5, outline)
	local face: Frame = new("Frame", {
		Name = "Face",
		BackgroundColor3 = SETTINGS.keyColor,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = keyHolder,
	})
	corner(face, 9)
	stroke(face, 2.5, outline)
	local gloss: Frame = new("Frame", {
		Name = "Gloss",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 3),
		Size = UDim2.new(1, -8, 0.36, 0),
		ZIndex = 3,
		Parent = face,
	})
	corner(gloss, 6)
	local letter: TextLabel = new("TextLabel", {
		Name = "Letter",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = font(),
		Text = keyLabel(prompt, inputType),
		TextColor3 = SETTINGS.keyText,
		TextScaled = true,
		ZIndex = 4,
		Parent = face,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0.16, 0),
		PaddingBottom = UDim.new(0.16, 0),
		PaddingLeft = UDim.new(0.16, 0),
		PaddingRight = UDim.new(0.16, 0),
		Parent = letter,
	})

	-- Texte
	local textX = 9 + k + 10
	local object = prompt.ObjectText
	local hasObject = object ~= nil and object ~= ""
	if hasObject then
		local small: TextLabel = new("TextLabel", {
			Name = "Object",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, textX, 0, 6),
			Size = UDim2.new(1, -textX - 8, 0, 16),
			Font = font(),
			Text = object,
			TextColor3 = color("textDim", Color3.fromRGB(191, 220, 205)),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = frame,
		})
		textStroke(small, 1.5)
	end
	local action: TextLabel = new("TextLabel", {
		Name = "Action",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textX, 0, if hasObject then 22 else 12),
		Size = UDim2.new(1, -textX - 8, 0, if hasObject then 26 else 32),
		Font = font(),
		Text = prompt.ActionText,
		TextColor3 = color("text", Color3.new(1, 1, 1)),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})
	textStroke(action, 2)

	-- Antippen / Klicken löst aus (Handy; am PC geht auch die Taste)
	local hit: TextButton = new("TextButton", {
		Name = "Hit",
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = frame,
	})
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
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or hintOf[prompt] ~= nil then
		return
	end
	local adornee = prompt.Parent
	if adornee == nil or not (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model")) then
		return
	end
	local board = boardFor(adornee)
	local hint = buildHint(prompt, inputType, board.list)
	table.insert(board.hints, hint)
	hintOf[prompt] = hint
end

local function onHidden(prompt: ProximityPrompt)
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
	for _, inst in Workspace:GetDescendants() do
		adopt(inst)
	end
	Workspace.DescendantAdded:Connect(adopt)
	ProximityPromptService.PromptShown:Connect(onShown)
	ProximityPromptService.PromptHidden:Connect(onHidden)
end

return PromptController
