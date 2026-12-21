--!strict
--[[
	FuseHintController – kleiner Tipp rechts, wenn man an einem Trainer oder Boss hängen bleibt (19.12.2026, Wunsch des
	Nutzers: "eine kleine Benachrichtigung wie beim Tutorial rechts, ... dass man empfohlen wird, vielleicht mal zu
	fusen"). Gehört nicht zum Tutorial, benutzt aber denselben Platz am rechten Rand.

	BattleUIController meldet jedes Kampfende (onBattleEnded). Der Tipp kommt nach einer Niederlage gegen einen Trainer
	oder Boss, wenn
	  - der Gegner noch viel Leben übrig hatte (SETTINGS.hopelessShare, nicht nach Aufgeben), oder
	  - es die zweite Niederlage in Folge gegen denselben Gegner war (SETTINGS.lossesInRow).
	Er erscheint erst, wenn das Ergebnis-Fenster zu ist, nie während des Tutorials und höchstens alle
	SETTINGS.minGapSeconds Sekunden. Ein Sieg gegen den Gegner setzt die Zählung zurück.
]]

local Players = game:GetService("Players")

local Kit: any = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local Theme: any = Kit.Theme
local NOTICE_SCALE: number = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local SETTINGS = {
	--- Anteil des Gegner-Lebens, der nach einer Niederlage übrig ist: ab hier gilt der Kampf als chancenlos.
	hopelessShare = 0.4,
	--- So viele Niederlagen in Folge gegen denselben Gegner lösen den Tipp auch bei knappen Kämpfen aus.
	lossesInRow = 2,
	minGapSeconds = 120,
	--- Kurz warten, bis Ergebnis-Fenster und HUD-Wechsel fertig sind.
	showDelay = 0.8,
	visibleSeconds = 15, -- 19.12.2026: vorher 30
	width = 290,
	height = 166,
	touchScale = 0.72,
	--- Wie die Tutorial-Tafel: über dem HUD (10), unter den offenen Menüs (16).
	displayOrder = 14,
	title = "Tip: Fuse!",
	body = "%s is too strong? Fuse two dinos into a strong hybrid and try again.",
	fallbackName = "The opponent",
	openText = "To the Fuser",
	laterText = "Later",
}

local FuseHintController = {}

local losses: { [string]: number } = {}
local pendingName: string? = nil
local lastShownAt = -math.huge
local token = 0
local screen: ScreenGui? = nil

local function controller(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

local function tutorialActive(): boolean
	local tutorial = controller("TutorialController")
	if tutorial and type(tutorial.isActive) == "function" then
		local ok, active = pcall(tutorial.isActive)
		return ok and active == true
	end
	return false
end

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true or localPlayer:GetAttribute("BattleViewOpen") == true
end

local function hide()
	token += 1
	if screen then
		screen:Destroy()
		screen = nil
	end
end

local function updateVisibility()
	if screen then
		screen.Enabled = playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
			and playerGui:GetAttribute("DinosaurrEggPreview") ~= true
			and playerGui:GetAttribute("DinosaurrDrawInset") == nil
	end
end

local function build(opponent: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FuseHint"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = SETTINGS.displayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screen = gui

	local holder: Frame = Kit.new("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(SETTINGS.width, SETTINGS.height),
	}, gui)
	local scale: UIScale = Kit.new("UIScale", { Name = "DeviceScale" }, holder)
	local card: Frame = Kit.new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		corner = 14,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 2,
		corner = 14,
		gradient = Theme.families.collect,
	}, card)
	local corners = header:FindFirstChildOfClass("UICorner")
	if corners then
		corners.BottomLeftRadius = UDim.new()
		corners.BottomRightRadius = UDim.new()
	end
	Kit.studs(header, SETTINGS.width, 44, Theme.studs.headerTransparency, 1, 14)
	local badge: Frame = Kit.new("Frame", {
		Name = "Badge",
		Position = UDim2.fromOffset(-8, -6),
		Size = UDim2.fromOffset(54, 54),
		BackgroundColor3 = Theme.colors.white,
		corner = Theme.corner.round,
		gradient = Theme.families.amber,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		ZIndex = 4,
	}, header)
	Kit.icon("hybrid", 46, badge, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = -9,
		ZIndex = 5,
	})
	local title: TextLabel = Kit.text({
		Name = "Title",
		text = SETTINGS.title,
		font = "title",
		align = "Left",
		Position = UDim2.fromOffset(56, 8),
		Size = UDim2.new(1, -66, 0, 28),
		TextScaled = true,
		ZIndex = 4,
	}, header)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 23 }, title)
	local body: TextLabel = Kit.text({
		Name = "Body",
		text = string.format(SETTINGS.body, opponent),
		align = "Left",
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(1, -24, 0, 58),
		TextScaled = true,
		TextWrapped = true,
		textStroke = 1.5,
		ZIndex = 3,
	}, card)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 17 }, body)
	Kit.button({
		parent = card,
		name = "Open",
		text = SETTINGS.openText,
		color = "confirm",
		size = Vector2.new(150, 38),
		textSize = 17,
		position = UDim2.fromOffset(12, 117),
		anchor = Vector2.new(0, 0),
		zIndex = 4,
		onClick = function()
			hide()
			local menu = controller("MenuController")
			if menu and type(menu.open) == "function" then
				menu.open("Lab")
			end
		end,
	})
	Kit.button({
		parent = card,
		name = "Later",
		text = SETTINGS.laterText,
		color = "inactive",
		size = Vector2.new(106, 38),
		textSize = 16,
		position = UDim2.new(1, -12, 0, 117),
		anchor = Vector2.new(1, 0),
		zIndex = 4,
		onClick = hide,
	})

	local function layout()
		local viewport = gui.AbsoluteSize
		if viewport.X < 1 or viewport.Y < 1 then
			return
		end
		local touch = Kit.isTouch()
		local device = Theme.computeScale(viewport, touch)
		scale.Scale = device * (if touch then SETTINGS.touchScale else 1) * NOTICE_SCALE
		-- Gleicher Platz wie die Tutorial-Tafel (TutorialController/View): unter GRATIS-DINO und Meteor-Timer
		local top = if touch then 66 * device else 0.27 * viewport.Y + 40 * device
		holder.Position = UDim2.new(1, -16 * device, 0, top)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	updateVisibility()
	Kit.fx.pop(card, 0.75, 0.25)
end

local function tryShow()
	local opponent = pendingName
	if opponent == nil or inBattle() then
		return
	end
	pendingName = nil
	if tutorialActive() then
		return
	end
	hide()
	lastShownAt = os.clock()
	build(opponent)
	local mine = token
	task.delay(SETTINGS.visibleSeconds, function()
		if token == mine then
			hide()
		end
	end)
end

--[[
	Kampfende (Aufruf aus BattleUIController.onEnded). info = { id, name, won, aborted, forfeited, afk, enemyShare }
	enemyShare = restlicher Anteil des Gegner-Lebens 0..1.
]]
function FuseHintController.onBattleEnded(info: any)
	if type(info) ~= "table" or type(info.id) ~= "string" or info.aborted == true or info.afk == true then
		return
	end
	if info.won == true then
		losses[info.id] = nil
		pendingName = nil
		return
	end
	local count = (losses[info.id] or 0) + 1
	losses[info.id] = count
	local hopeless = info.forfeited ~= true and (tonumber(info.enemyShare) or 0) >= SETTINGS.hopelessShare
	if not hopeless and count < SETTINGS.lossesInRow then
		return
	end
	if os.clock() - lastShownAt < SETTINGS.minGapSeconds then
		return
	end
	pendingName = if type(info.name) == "string" and info.name ~= "" then info.name else SETTINGS.fallbackName
end

function FuseHintController:Start()
	local function onBattleChanged()
		if inBattle() then
			hide()
		elseif pendingName ~= nil then
			task.delay(SETTINGS.showDelay, tryShow)
		end
	end
	localPlayer:GetAttributeChangedSignal("BattleViewOpen"):Connect(onBattleChanged)
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(onBattleChanged)
	for _, attr in { "DinosaurrOverlayQuiet", "DinosaurrEggPreview", "DinosaurrDrawInset" } do
		playerGui:GetAttributeChangedSignal(attr):Connect(updateVisibility)
	end
end

return FuseHintController
