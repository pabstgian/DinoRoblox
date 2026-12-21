--!strict
-- Die Tutorial-Tafel teilt den rechten Rand mit den HUD-Knöpfen. Am Ei bleibt
-- dort eine kurze Aktionsleiste. Offene Menüs und Animationen haben Vorrang.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tutorial") :: ModuleScript) :: any

local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit: any = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme: any = require(UIStyle:WaitForChild("Theme") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local UI = Config.ui
local TEXT = Config.text

local View = {}

export type ButtonSpec = { text: string, color: string, icon: string?, action: string }
export type Model = {
	key: string,
	stepIndex: number,
	stepCount: number,
	family: string,
	icon: string,
	title: string,
	body: string,
	progress: { value: number, max: number, text: string }?,
	buttons: { ButtonSpec },
	canSkip: boolean,
	rewardHint: string?,
	--- 19.12.2026: eigener Text statt "Schritt x von y" (Wegweiser zur Zeitmaschine), dann ohne Punkte.
	stepText: string?,
}

local actionHandler: ((string) -> ())? = nil

function View.onAction(fn: (string) -> ())
	actionHandler = fn
end

local function fire(action: string)
	local fn = actionHandler
	if fn then
		task.spawn(fn, action)
	end
end

local playerGui = localPlayer:WaitForChild("PlayerGui")
local virtualSize = Vector2.new(1280, 760)
local deviceScale = 1
local width: number = UI.panelWidth
local panelWanted = false
local model: Model? = nil
local layout: () -> ()

-- Eigenes ScreenGui (DisplayOrder Config.ui.displayOrder: über dem HUD, unter den offenen Menüs)
---------------------------------------------------------------------------

local gui: ScreenGui? = nil
local root: Frame? = nil

local function ensureRoot(): Frame
	local existing = root
	if existing and gui and (gui :: ScreenGui).Parent then
		return existing
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "DinoTutorial"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = UI.displayOrder
	screen.IgnoreGuiInset = false
	screen.Parent = playerGui
	local frame = Instance.new("Frame")
	frame.Name = "Root"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Name = "DeviceScale"
	scale.Parent = frame
	-- Gleiche Skalierung wie Kit.screen (virtuelle Pixel, Handy grösser)
	local function rescale()
		local size = screen.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local s = Theme.computeScale(size, Kit.isTouch())
		deviceScale = s
		scale.Scale = s
		frame.Size = UDim2.fromScale(1 / s, 1 / s)
		virtualSize = size / s
		layout()
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()
	gui = screen
	root = frame
	return frame
end

---------------------------------------------------------------------------
-- Tafel
---------------------------------------------------------------------------

local function limitSize(label: TextLabel, maximum: number)
	label.TextScaled = true
	Kit.new("UITextSizeConstraint", { MaxTextSize = maximum }, label)
end

local function rim(parent: Frame, opacity: number)
	Kit.new("UIStroke", {
		Name = "InnerRim",
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Theme.colors.white,
		Thickness = 1.5,
		Transparency = 1 - opacity,
		ZIndex = 2,
	}, parent)
end

local function createPanel()
	local holder: Frame = Kit.new("Frame", {
		Name = "Panel",
		Size = UDim2.fromOffset(width, 0),
		Visible = false,
	}, ensureRoot())
	local scale: UIScale = Kit.new("UIScale", { Name = "PanelScale" }, holder)
	local card: Frame = Kit.new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 2,
		corner = 14,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	local outline = card:FindFirstChildOfClass("UIStroke")
	Kit.new("UIShadow", {
		Name = "Shadow",
		Color = Theme.colors.dim,
		Offset = UDim2.fromOffset(0, 5),
		BlurRadius = UDim.new(0, 10),
		Transparency = 0.36,
	}, card)
	rim(card, 0.20)

	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 4,
		corner = 14,
		gradient = Theme.families.collect,
	}, card)
	local corners = header:FindFirstChildOfClass("UICorner") :: UICorner
	corners.BottomLeftRadius = UDim.new()
	corners.BottomRightRadius = UDim.new()
	rim(header, 0.46)
	Kit.studs(header, width, 52, Theme.studs.headerTransparency, 1, 14)
	Kit.new("Frame", {
		Name = "Gloss",
		Position = UDim2.fromScale(0.45, 0),
		Size = UDim2.fromScale(0.42, 1),
		BackgroundColor3 = Theme.colors.white,
		ZIndex = 2,
		gradient = {
			rotation = 24,
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.22, 1),
				NumberSequenceKeypoint.new(0.23, 0.82),
				NumberSequenceKeypoint.new(0.45, 0.82),
				NumberSequenceKeypoint.new(0.46, 1),
				NumberSequenceKeypoint.new(0.52, 1),
				NumberSequenceKeypoint.new(0.53, 0.88),
				NumberSequenceKeypoint.new(0.62, 0.88),
				NumberSequenceKeypoint.new(0.63, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		},
	}, header)
	Kit.new("Frame", {
		Name = "GoldLine",
		Position = UDim2.new(0, 0, 1, -2),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Theme.colors.white,
		gradient = Theme.families.amber,
		ZIndex = 3,
	}, header)
	local badge: Frame = Kit.new("Frame", {
		Name = "Badge",
		Size = UDim2.fromOffset(56, 56),
		Position = UDim2.fromOffset(-8, -4),
		BackgroundColor3 = Theme.colors.white,
		corner = Theme.corner.round,
		gradient = Theme.families.amber,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		ZIndex = 4,
	}, header)
	rim(badge, 0.62)
	local iconHolder: Frame = Kit.new("Frame", {
		Name = "IconHolder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	}, badge)
	local stepLabel: TextLabel = Kit.text({
		Name = "Step",
		font = "title",
		align = "Left",
		color = Color3.fromHex("FFEA79"),
		Position = UDim2.fromOffset(57, 4),
		Size = UDim2.fromOffset(119, 17),
		textStroke = 1.8,
		ZIndex = 4,
	}, header)
	limitSize(stepLabel, 14)
	local pips: Frame = Kit.new("Frame", {
		Name = "Pips",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -11, 0, 13),
		Size = UDim2.fromOffset(width - 192, 10),
		ZIndex = 4,
		list = { dir = "H", gap = 4, ha = "Right", va = "Center" },
	}, header)
	local title: TextLabel = Kit.text({
		Name = "Title",
		font = "title",
		align = "Left",
		Position = UDim2.fromOffset(56, 20),
		Size = UDim2.new(1, -65, 0, 26),
		ZIndex = 4,
	}, header)
	limitSize(title, 23)
	local skipColor = { top = Theme.colors.field, bottom = Theme.colors.fieldStroke }
	local function requestSkip()
		fire("skip")
	end
	local compactSkip = Kit.button({
		parent = header,
		name = "Skip",
		icon = "skip",
		color = skipColor,
		size = Vector2.new(36, 36),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -9, 0, 25),
		zIndex = 5,
		onClick = requestSkip,
	})

	local body: TextLabel = Kit.text({
		Name = "Body",
		align = "Left",
		TextWrapped = true,
		textStroke = 1.5,
		Position = UDim2.fromOffset(12, 59),
		ZIndex = 3,
	}, card)
	limitSize(body, 17)
	local progress = Kit.progress({
		parent = card,
		name = "Progress",
		color = "amber",
		size = UDim2.new(1, -24, 0, 22),
		value = 0,
		max = 1,
		text = "",
	})
	progress.frame.ZIndex = 3
	local buttons: Frame = Kit.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 40),
		ZIndex = 3,
		list = { dir = "H", gap = 10, ha = "Center", va = "Center" },
	}, card)

	local footer: Frame = Kit.new("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		ZIndex = 3,
	}, card)
	Kit.new("Frame", {
		Name = "Separator",
		Position = UDim2.fromOffset(11, 0),
		Size = UDim2.new(1, -22, 0, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0.82,
	}, footer)
	local reward: Frame = Kit.new("Frame", {
		Name = "Reward",
		Size = UDim2.new(1, -127, 1, 0),
		ZIndex = 4,
	}, footer)
	Kit.icon("luckBoost", 34, reward, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(9, 23),
		Rotation = -9,
		ZIndex = 5,
	})
	local rewardLabel: TextLabel = Kit.text({
		Name = "Caption",
		font = "title",
		color = Color3.fromHex("93D9FF"),
		align = "Left",
		Position = UDim2.fromOffset(48, 6),
		Size = UDim2.new(1, -48, 0, 14),
		textStroke = 1.3,
		ZIndex = 5,
	}, reward)
	limitSize(rewardLabel, 12)
	local rewardText: TextLabel = Kit.text({
		Name = "Text",
		font = "title",
		color = Theme.colors.coins,
		align = "Left",
		Position = UDim2.fromOffset(48, 19),
		Size = UDim2.new(1, -48, 0, 21),
		textStroke = 1.5,
		ZIndex = 5,
	}, reward)
	limitSize(rewardText, 16)
	local skip = Kit.button({
		parent = footer,
		name = "Skip",
		text = TEXT.skip,
		color = skipColor,
		size = Vector2.new(108, 32),
		textSize = 14,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -10, 0.5, 0),
		zIndex = 5,
		onClick = requestSkip,
	})
	skip.label.AutomaticSize = Enum.AutomaticSize.None
	skip.label.Size = UDim2.fromOffset(92, 19)
	limitSize(skip.label, 14)

	return {
		holder = holder, scale = scale, card = card, outline = outline,
		iconHolder = iconHolder, title = title, stepLabel = stepLabel, pips = pips,
		body = body, progress = progress, buttons = buttons, footer = footer,
		reward = reward, rewardLabel = rewardLabel, rewardText = rewardText, skip = skip, compactSkip = compactSkip,
	}
end

type Panel = typeof(createPanel())
local panel: Panel? = nil

local function renderPips(p: Panel, index: number, count: number)
	Kit.clear(p.pips)
	local size = math.floor((width - 192 - 4 * (count - 1) - 8) / math.max(1, count))
	for i = 1, count do
		Kit.new("Frame", {
			Name = "Pip" .. i,
			Size = UDim2.fromOffset(if i == index then size + 8 else size, 8),
			BackgroundColor3 = if i < index then Theme.colors.check elseif i == index then Theme.colors.white else Theme.colors.trackTop,
			gradient = if i == index then Theme.families.amber else nil,
			LayoutOrder = i,
			corner = 4,
			stroke = { color = Theme.colors.outline, thickness = 1.5 },
		}, p.pips)
	end
end

local function renderButtons(p: Panel, specs: { ButtonSpec })
	Kit.clear(p.buttons)
	local count = #specs
	for index, spec in specs do
		local action = spec.action
		local buttonWidth = math.floor((width - 24 - 10 * (count - 1)) / count)
		local icon = if count == 1 then spec.icon else nil
		local button = Kit.button({
			parent = p.buttons,
			name = action,
			text = spec.text,
			icon = icon,
			color = spec.color,
			size = Vector2.new(buttonWidth, 40),
			layoutOrder = index,
			zIndex = 4,
			onClick = function()
				fire(action)
			end,
		})
		if count > 1 then
			button.label.AutomaticSize = Enum.AutomaticSize.None
			button.label.Size = UDim2.fromOffset(buttonWidth - 16, 23)
			limitSize(button.label, 17)
		end
	end
end

local function updateVisibility()
	local p = panel
	if p then
		p.holder.Visible = panelWanted and playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
	end
end

layout = function()
	local p, current = panel, model
	if not p or not current then
		return
	end
	local egg = playerGui:GetAttribute("DinosaurrEggPreview") == true
	local touch = Kit.isTouch()
	local progress = current.progress
	local length = utf8.len(current.body) or #current.body
	local bodyHeight = if length > 116 then 79 elseif length > 80 then 56 elseif length > 64 then 46 else 38
	p.body.Visible = not egg
	p.body.Size = UDim2.new(1, -24, 0, bodyHeight)
	p.compactSkip.button.Visible = egg and current.canSkip
	p.pips.Visible = not p.compactSkip.button.Visible
	p.title.Size = UDim2.new(1, if p.compactSkip.button.Visible then -110 else -65, 0, 26)
	p.title.Text = if egg and progress then progress.text else current.title
	local y = if egg then 60 else 66 + bodyHeight
	p.progress.frame.Visible = progress ~= nil and not egg
	if p.progress.frame.Visible then
		p.progress.frame.Position = UDim2.fromOffset(12, y)
		y += 30
	end
	p.buttons.Visible = #current.buttons > 0
	if p.buttons.Visible then
		p.buttons.Position = UDim2.fromOffset(0, y)
		y += 49
	end
	p.footer.Visible = not egg and (p.reward.Visible or current.canSkip)
	if p.footer.Visible then
		y += 46
	end
	p.holder.Size = UDim2.fromOffset(width, y)

	local h = virtualSize.Y
	local compact = touch or Theme.isCompact(virtualSize)
	local x = if touch and UI.panelPositionTouch then UI.panelPositionTouch.X else UI.panelPosition.X
	p.holder.AnchorPoint = Vector2.new(1, 0)
	if egg then
		-- Die Eivorschau belegt die Mitte. Auch hochkant rechts bleiben,
		-- auf kurzen Handys zusätzlich den Sprungknopf unten freihalten.
		local sideWidth = math.max(1, virtualSize.X * 0.44 + x.Offset - 10)
		local s = math.min(if compact then 0.72 else 1, sideWidth / width)
		-- Im Handy-Querformat direkt unter dem Meteor-Timer bleiben,
		-- damit auch die Team-Aktionen über der Öffnen-Leiste liegen.
		local landscapePhone = touch and virtualSize.X > h and h < Theme.device.compactHeight
		local top = if landscapePhone then 16 else 0.45 * h - y * s * 0.5
		if touch then
			top = math.min(top, h - 104 / deviceScale - y * s)
		end
		p.scale.Scale = s
		p.holder.Position = UDim2.new(x.Scale, x.Offset, 0, math.max(10, top))
	else
		local factor = if touch then 0.72 elseif compact then UI.panelWidthCompact / width else 1
		-- Oben Platz für den Meteor-Timer bzw. GRATIS, unten für die Saison.
		local top = if touch then 66 else 0.27 * h + 40
		-- Unter der Saison-Taste den rechten Daumenbereich freihalten.
		local reserve = if touch then math.min(168, h * 0.46) else 66
		local s = math.min(factor, math.max(1, h - top - reserve) / y)
		local target = UI.panelPosition.Y
		local preferred = target.Scale * h + target.Offset - UI.panelAnchor.Y * y * s
		p.scale.Scale = s
		p.holder.Position = UDim2.new(x.Scale, x.Offset, 0, if touch then top else math.max(top, math.min(preferred, h - y * s - 66)))
	end
	updateVisibility()
end

playerGui:GetAttributeChangedSignal("DinosaurrOverlayQuiet"):Connect(updateVisibility)
playerGui:GetAttributeChangedSignal("DinosaurrEggPreview"):Connect(layout)

function View.render(nextModel: Model)
	local existing = panel
	local p: Panel
	if existing and existing.holder.Parent then
		p = existing
	else
		p = createPanel()
		panel = p
		model = nil
	end
	local last = model
	if last and nextModel.key == last.key then
		return
	end
	model = nextModel
	if not last or last.icon ~= nextModel.icon then
		Kit.clear(p.iconHolder)
		Kit.icon(if nextModel.icon == "egg" then "eggBasic" else nextModel.icon, 51, p.iconHolder, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = -9,
			ZIndex = 6,
		})
		Kit.fx.pop(p.iconHolder, 0.65, 0.32)
	end
	if nextModel.stepText then
		p.stepLabel.Text = string.upper(nextModel.stepText)
		Kit.clear(p.pips)
	elseif not last or last.stepText ~= nil or last.stepIndex ~= nextModel.stepIndex or last.stepCount ~= nextModel.stepCount then
		p.stepLabel.Text = string.upper(string.format(TEXT.stepOf, nextModel.stepIndex, nextModel.stepCount))
		renderPips(p, nextModel.stepIndex, nextModel.stepCount)
	end
	p.body.Text = nextModel.body
	local progress = nextModel.progress
	if progress then
		p.progress.set(progress.value, progress.max, progress.text)
	end
	if #nextModel.buttons > 0 or (last and #last.buttons > 0) then
		renderButtons(p, nextModel.buttons)
	end

	local hint = nextModel.rewardHint or ""
	local caption, value = string.match(hint, "^([^:]+):%s*(.+)$")
	p.reward.Visible = hint ~= ""
	p.rewardLabel.Text = string.upper(caption or "")
	p.rewardText.Text = string.gsub(value or hint, " for ", " · ")
	p.skip.button.Visible = nextModel.canSkip
	layout()
end

function View.setPanelVisible(visible: boolean)
	panelWanted = visible
	updateVisibility()
end

function View.flash()
	local p = panel
	if not p then
		return
	end
	local stroke = p.outline
	if stroke then
		stroke.Color = Theme.colors.check
		TweenService:Create(stroke, TweenInfo.new(Config.timing.flashSeconds), { Color = Theme.colors.outline }):Play()
	end
	Kit.fx.pop(p.card, 0.9, 0.3)
end

---------------------------------------------------------------------------
-- Kampf-Tipp
---------------------------------------------------------------------------

local tip: Frame? = nil
local tipToken = 0

function View.hideTip()
	tipToken += 1
	local t = tip
	if t then
		t:Destroy()
		tip = nil
	end
	local screen = gui
	if screen then
		screen.DisplayOrder = UI.displayOrder
	end
end

function View.showTip(text: string)
	View.hideTip()
	if text == "" then
		return
	end
	local parent = ensureRoot()
	local w = math.min(UI.tipWidth, virtualSize.X - 48)
	local frame: Frame = Kit.new("Frame", {
		Name = "BattleTip",
		AnchorPoint = UI.tipAnchor,
		Position = UI.tipPosition,
		Size = UDim2.fromOffset(w, 55),
		BackgroundColor3 = Theme.colors.white,
		corner = 14,
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
		stroke = { color = Theme.colors.outline, thickness = 3 },
	}, parent)
	tip = frame
	rim(frame, 0.4)
	Kit.studs(frame, w, 55, 0.8, 2, 14)
	Kit.icon("battle", 55, frame, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 23, 0.5, 0),
		Rotation = -10,
		ZIndex = 3,
	})
	local message = Kit.text({
		Name = "Message",
		text = text,
		TextWrapped = true,
		Position = UDim2.fromOffset(55, 5),
		Size = UDim2.new(1, -67, 1, -10),
		ZIndex = 3,
	}, frame)
	limitSize(message, 18)
	Kit.fx.pop(frame, 0.85, 0.25)
	local screen = gui
	if screen then
		screen.DisplayOrder = UI.battleTipDisplayOrder
	end
	local token = tipToken
	task.delay(Config.timing.battleTipSeconds, function()
		if token == tipToken then
			View.hideTip()
		end
	end)
end

---------------------------------------------------------------------------
-- Überspringen bestätigen (Kit.confirm, Band "dialogs")
---------------------------------------------------------------------------

function View.confirmSkip(onYes: () -> ())
	Kit.confirm({
		title = string.upper(TEXT.skip) .. "?",
		text = TEXT.skipConfirm,
		yesText = TEXT.skipYes,
		noText = TEXT.skipNo,
		yesColor = "deny",
		family = "progress",
		icon = "skip",
		onYes = onYes,
	})
end

---------------------------------------------------------------------------
-- Abschluss-Fenster
---------------------------------------------------------------------------

local done: any = nil

function View.isDoneOpen(): boolean
	return done ~= nil
end

--- info = { rewardGranted: boolean, rewardSeconds: number }. onClosed nach dem Schliessen.
function View.showDone(info: { rewardGranted: boolean, rewardSeconds: number }, onClosed: (() -> ())?)
	if done ~= nil then
		return
	end
	local closed = false
	local handle: any = nil
	local function finish()
		if closed then
			return
		end
		closed = true
		if handle and handle.close then
			handle.close()
		end
		task.delay(Theme.anim.closeTime + 0.1, function()
			if handle and handle.destroy then
				handle.destroy()
			end
		end)
		done = nil
		if onClosed then
			task.spawn(onClosed)
		end
	end
	local size: Vector2 = UI.doneSize or Vector2.new(460, 320)
	handle = Kit.panel({
		name = "TutorialDone",
		title = TEXT.doneTitle,
		icon = "trophy",
		family = "amber",
		band = "dialogs",
		size = size,
		closeOnDim = false,
		footer = {
			{
				text = TEXT.doneButton,
				icon = "check",
				color = "confirm",
				size = Vector2.new(220, Theme.sizes.buttonHeight),
				onClick = finish,
			},
		},
		onClose = finish,
	})
	done = handle
	local stack: Frame = Kit.new("Frame", {
		Name = "Stack",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		list = { dir = "V", gap = 10, ha = "Center", va = "Center" },
	}, handle.body)
	local headline = Kit.text({
		Name = "Headline",
		text = TEXT.doneHeadline,
		font = "title",
		size = 26,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 1,
		ZIndex = 6,
	}, stack)

	limitSize(headline, 26)
	local minutes = math.floor((tonumber(info.rewardSeconds) or 0) / 60 + 0.5)
	if info.rewardGranted and minutes > 0 then
		Kit.text({
			Name = "Sub",
			text = TEXT.doneBody,
			size = 17,
			Size = UDim2.new(1, 0, 0, 22),
			LayoutOrder = 2,
			ZIndex = 6,
		}, stack)
		local tile: Frame = Kit.new("Frame", {
			Name = "RewardTile",
			Size = UDim2.fromOffset(math.min(320, size.X - 60), 96),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			LayoutOrder = 3,
			ZIndex = 6,
			corner = Theme.corner.card,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
			gradient = Theme.families.collect,
			list = { dir = "H", gap = 10, ha = "Center", va = "Center" },
		}, stack)
		local iconHolder: Frame = Kit.new("Frame", {
			Name = "IconHolder",
			Size = UDim2.fromOffset(80, 80),
			LayoutOrder = 1,
			ZIndex = 7,
		}, tile)
		local icon = Kit.icon("luckBoost", 80, iconHolder, { ZIndex = 8 })
		Kit.fx.pulse(icon, "Rotation", -8, 8, 0.6)
		local texts: Frame = Kit.new("Frame", {
			Name = "Texts",
			Size = UDim2.fromOffset(170, 80),
			LayoutOrder = 2,
			ZIndex = 7,
			list = { dir = "V", gap = 0, ha = "Left", va = "Center" },
		}, tile)
		Kit.text({
			Name = "Amount",
			text = string.format(TEXT.doneReward, Config.reward and Config.reward.multiplierText or "2×"),
			font = "title",
			size = 32,
			align = "Left",
			color = Theme.colors.coins,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 1,
			ZIndex = 8,
		}, texts)
		Kit.text({
			Name = "Duration",
			text = string.format(TEXT.doneRewardSub, minutes),
			size = 18,
			align = "Left",
			Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = 2,
			ZIndex = 8,
		}, texts)
		task.delay(0.25, function()
			if tile.Parent then
				Kit.fx.pop(tile, 0.5, 0.4)
			end
		end)
	else
		Kit.text({
			Name = "Sub",
			text = TEXT.doneNoReward,
			size = 18,
			TextWrapped = true,
			Size = UDim2.new(1, -20, 0, 50),
			LayoutOrder = 2,
			ZIndex = 6,
		}, stack)
	end
	handle.open()
end

function View.hideAll()
	View.setPanelVisible(false)
	View.hideTip()
end

return View
