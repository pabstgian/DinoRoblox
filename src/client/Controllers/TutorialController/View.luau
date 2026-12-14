--!strict
--[[
	TutorialController/View – Anzeige des Tutorials im Stil des neuen UI (13.12.2026, Wunsch des Nutzers: die alte Box
	rechts passte nicht zum Rest). Baukasten UIStyle/Kit, Farben UIStyle/Theme (4 Farben Blau/Grün/Bernstein/Rot), Bilder
	nur aus Config/UiIcons (UiPictures). Werte: Config/Tutorial.luau `ui`, Texte `text`.

	Teile
	  Tafel     rechts mittig: Kopfleiste in der Farbe des Schritts mit schrägem Icon und Titel, "Schritt 2 von 4" mit
	            4 Fortschritts-Punkten, Text, Fortschrittsbalken (z. B. "Eier geöffnet 1/3"), Bonbon-Knöpfe (Hover-Glanz
	            und Pop wie überall), Hinweis auf die Belohnung und "Überspringen".
	  Chip      kleiner Hinweis oben links, solange ein Fenster offen ist (nicht klickbar).
	  Tipp      Hinweis beim Kampfbeginn oben Mitte, über der Kampf-Ansicht (nicht klickbar).
	  Fertig    kleines Fenster in der Mitte (Kit.panel, Band "dialogs"): "Du hast das Tutorial geschafft!" mit der
	            Belohnung (2× Glück für 15 Minuten).

	API (mit Punkt): View.render(model), View.setPanelVisible(b), View.showChip(text?, family?, icon?),
	View.showTip(text), View.hideTip(), View.flash(), View.showDone(info, onClosed), View.isDoneOpen(),
	View.confirmSkip(onYes), View.hideAll(). Knöpfe melden sich über View.onAction(fn).
]]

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

local function familyOf(name: string): any
	return Theme.families[name] or Theme.families.amber
end

---------------------------------------------------------------------------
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
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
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
		scale.Scale = s
		frame.Size = UDim2.fromScale(1 / s, 1 / s)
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

type Panel = {
	holder: Frame,
	card: Frame,
	cardStroke: UIStroke?,
	header: Frame,
	headerGradient: UIGradient?,
	iconHolder: Frame,
	title: TextLabel,
	stepLabel: TextLabel,
	pips: Frame,
	body: TextLabel,
	progress: any,
	buttons: Frame,
	footer: Frame,
	reward: Frame,
	rewardText: TextLabel,
	skip: any,
}

local panel: Panel? = nil
local renderedKey: string? = nil
local renderedIcon: string? = nil

local function panelWidth(): number
	return if Kit.isCompact() then UI.panelWidthCompact else UI.panelWidth
end

local function ensurePanel(): Panel
	local existing = panel
	if existing and existing.holder.Parent then
		return existing
	end
	local parent = ensureRoot()
	local width = panelWidth()
	local holder: Frame = Kit.new("Frame", {
		Name = "Panel",
		AnchorPoint = UI.panelAnchor,
		Position = UI.panelPosition,
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, parent)
	local card: Frame = Kit.new("Frame", {
		Name = "Card",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		Active = true,
		ZIndex = 2,
		corner = Theme.corner.panel,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.panel },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
		pad = { l = 8, r = 8, t = 8, b = 10 },
		list = { dir = "V", gap = 8, ha = "Center" },
	}, holder)

	-- Kopfleiste: Farbe des Schritts, schräges Icon ragt links oben hinaus, Titel
	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		LayoutOrder = 1,
		ZIndex = 3,
		corner = Theme.corner.header,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = Theme.families.green,
	}, card)
	local iconHolder: Frame = Kit.new("Frame", {
		Name = "IconHolder",
		Size = UDim2.fromOffset(58, 58),
		Position = UDim2.fromOffset(-16, -18),
		ZIndex = 6,
	}, header)
	local title: TextLabel = Kit.text({
		Name = "Title",
		text = "",
		font = "title",
		size = 21,
		align = "Left",
		TextScaled = true,
		Position = UDim2.fromOffset(46, 4),
		Size = UDim2.new(1, -52, 1, -8),
		ZIndex = 5,
	}, header)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 21, MinTextSize = 12 }, title)

	-- "Schritt 2 von 4" + Fortschritts-Punkte
	local stepRow: Frame = Kit.new("Frame", {
		Name = "StepRow",
		Size = UDim2.new(1, -4, 0, 20),
		LayoutOrder = 2,
		ZIndex = 3,
	}, card)
	local stepLabel: TextLabel = Kit.text({
		Name = "Step",
		text = "",
		font = "title",
		size = 15,
		align = "Left",
		Size = UDim2.new(0.55, 0, 1, 0),
		ZIndex = 4,
	}, stepRow)
	local pips: Frame = Kit.new("Frame", {
		Name = "Pips",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(0.45, 0, 0, 12),
		ZIndex = 4,
		list = { dir = "H", gap = 4, ha = "Right", va = "Center" },
	}, stepRow)

	local body: TextLabel = Kit.text({
		Name = "Body",
		text = "",
		size = 16,
		align = "Left",
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, -4, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		ZIndex = 3,
	}, card)

	local progress = Kit.progress({
		parent = card,
		name = "Progress",
		color = "amber",
		size = UDim2.new(1, -4, 0, 24),
		value = 0,
		max = 1,
		text = "",
		layoutOrder = 4,
	})
	progress.frame.ZIndex = 3
	progress.frame.Visible = false

	local buttons: Frame = Kit.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 50),
		LayoutOrder = 5,
		ZIndex = 3,
		list = { dir = "H", gap = 8, ha = "Center", va = "Center" },
	}, card)

	-- Fuss: Belohnung (links) und Überspringen (rechts)
	local footer: Frame = Kit.new("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, -4, 0, 30),
		LayoutOrder = 6,
		ZIndex = 3,
	}, card)
	local reward: Frame = Kit.new("Frame", {
		Name = "Reward",
		Size = UDim2.new(1, -112, 1, 0),
		ZIndex = 4,
		list = { dir = "H", gap = 4, va = "Center" },
	}, footer)
	Kit.icon("luckBoost", 26, reward, { LayoutOrder = 1, ZIndex = 5 })
	local rewardText: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		size = 13,
		align = "Left",
		TextWrapped = true,
		Size = UDim2.new(1, -30, 1, 0),
		LayoutOrder = 2,
		ZIndex = 5,
	}, reward)
	local skip = Kit.button({
		parent = footer,
		name = "Skip",
		text = TEXT.skip,
		color = "inactive",
		size = Vector2.new(106, 30),
		textSize = 13,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		zIndex = 5,
		onClick = function()
			fire("skip")
		end,
	})

	local created: Panel = {
		holder = holder,
		card = card,
		cardStroke = card:FindFirstChildOfClass("UIStroke"),
		header = header,
		headerGradient = header:FindFirstChildOfClass("UIGradient"),
		iconHolder = iconHolder,
		title = title,
		stepLabel = stepLabel,
		pips = pips,
		body = body,
		progress = progress,
		buttons = buttons,
		footer = footer,
		reward = reward,
		rewardText = rewardText,
		skip = skip,
	}
	panel = created
	renderedKey = nil
	renderedIcon = nil
	return created
end

local function renderPips(p: Panel, index: number, count: number, family: any)
	Kit.clear(p.pips)
	for i = 1, count do
		local done = i < index
		local current = i == index
		Kit.new("Frame", {
			Name = `Pip{i}`,
			Size = UDim2.fromOffset(if current then 30 else 20, 12),
			BackgroundColor3 = if done then Theme.colors.check elseif current then family.top else Theme.colors.field,
			BackgroundTransparency = 0,
			LayoutOrder = i,
			ZIndex = 5,
			corner = 4,
			stroke = { color = Theme.colors.outline, thickness = 2 },
		}, p.pips)
	end
end

function View.render(model: Model)
	local p = ensurePanel()
	p.holder.Size = UDim2.fromOffset(panelWidth(), 0)
	if model.key == renderedKey then
		return
	end
	renderedKey = model.key
	local family = familyOf(model.family)

	local gradient = p.headerGradient
	if gradient then
		gradient.Color = Theme.sequence(family)
	end
	if renderedIcon ~= model.icon then
		renderedIcon = model.icon
		Kit.clear(p.iconHolder)
		Kit.icon(model.icon, 58, p.iconHolder, { Rotation = Theme.sizes.headerIconTilt, ZIndex = 7 })
		Kit.fx.pop(p.iconHolder, 0.5, 0.35)
	end
	p.title.Text = model.title
	p.stepLabel.Text = string.format(TEXT.stepOf, model.stepIndex, model.stepCount)
	renderPips(p, model.stepIndex, model.stepCount, family)
	p.body.Text = model.body

	local progress = model.progress
	if progress then
		p.progress.frame.Visible = true
		p.progress.set(progress.value, progress.max, progress.text)
	else
		p.progress.frame.Visible = false
	end

	Kit.clear(p.buttons)
	local count = #model.buttons
	p.buttons.Visible = count > 0
	local width = panelWidth() - 20
	local gap = 8
	for index, spec in model.buttons do
		local action = spec.action
		Kit.button({
			parent = p.buttons,
			name = action,
			text = spec.text,
			icon = spec.icon,
			color = spec.color,
			size = Vector2.new(math.floor((width - gap * (count - 1)) / count), 46),
			textSize = if count > 1 then 16 else 19,
			layoutOrder = index,
			zIndex = 4,
			onClick = function()
				fire(action)
			end,
		})
	end

	local hint = model.rewardHint
	p.reward.Visible = hint ~= nil and hint ~= ""
	p.rewardText.Text = hint or ""
	p.skip.button.Visible = model.canSkip
	p.footer.Visible = p.reward.Visible or model.canSkip
end

function View.setPanelVisible(visible: boolean)
	local p = panel
	if visible then
		ensurePanel().holder.Visible = true
	elseif p then
		p.holder.Visible = false
	end
end

--- Kurzes Aufleuchten (Schritt geschafft): Rahmen grün, Tafel springt.
function View.flash()
	local p = panel
	if p == nil then
		return
	end
	local stroke = p.cardStroke
	if stroke then
		stroke.Color = Theme.colors.check
		TweenService:Create(stroke, TweenInfo.new(Config.timing.flashSeconds), { Color = Theme.colors.outline }):Play()
	end
	Kit.fx.pop(p.card, 0.9, 0.3)
end

---------------------------------------------------------------------------
-- Chip (oben links, solange ein Fenster offen ist) und Kampf-Tipp
---------------------------------------------------------------------------

type Pill = { frame: Frame, gradient: UIGradient?, iconHolder: Frame, label: TextLabel }

local function newPill(name: string, anchor: Vector2, position: UDim2, maxWidth: number, textSize: number): Pill
	local frame: Frame = Kit.new("Frame", {
		Name = name,
		AnchorPoint = anchor,
		Position = position,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 2,
		corner = Theme.corner.button,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		gradient = Theme.families.amber,
		pad = { l = 10, r = 14, t = 6, b = 6 },
		list = { dir = "H", gap = 8, va = "Center" },
	}, ensureRoot())
	local iconHolder: Frame = Kit.new("Frame", {
		Name = "IconHolder",
		Size = UDim2.fromOffset(30, 30),
		LayoutOrder = 1,
		ZIndex = 3,
	}, frame)
	local label: TextLabel = Kit.text({
		Name = "Text",
		text = "",
		font = "title",
		size = textSize,
		align = "Left",
		TextWrapped = true,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = 2,
		ZIndex = 3,
	}, frame)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(maxWidth, 200) }, label)
	return { frame = frame, gradient = frame:FindFirstChildOfClass("UIGradient"), iconHolder = iconHolder, label = label }
end

local chip: Pill? = nil
local chipIcon: string? = nil

function View.showChip(text: string?, family: string?, icon: string?)
	if text == nil or text == "" then
		local c = chip
		if c then
			c.frame.Visible = false
		end
		return
	end
	local c = chip
	if c == nil or c.frame.Parent == nil then
		c = newPill("Chip", UI.chipAnchor, UI.chipPosition, UI.chipMaxWidth, 15)
		chip = c
		chipIcon = nil
	end
	local made = c :: Pill
	made.label.Text = text
	if made.gradient then
		made.gradient.Color = Theme.sequence(familyOf(family or "amber"))
	end
	if icon ~= chipIcon then
		chipIcon = icon
		Kit.clear(made.iconHolder)
		if icon then
			Kit.icon(icon, 30, made.iconHolder, { ZIndex = 4 })
		end
	end
	if not made.frame.Visible then
		made.frame.Visible = true
		Kit.fx.pop(made.frame, 0.85, 0.25)
	end
end

local tip: Pill? = nil
local tipToken = 0

function View.hideTip()
	tipToken += 1
	local t = tip
	if t then
		t.frame.Visible = false
	end
	local screen = gui
	if screen then
		screen.DisplayOrder = UI.displayOrder
	end
end

--- Hinweis beim Kampfbeginn: kurz über der Kampf-Ansicht (Config.ui.battleTipDisplayOrder), nicht klickbar.
function View.showTip(text: string)
	local t = tip
	if t == nil or t.frame.Parent == nil then
		t = newPill("BattleTip", UI.tipAnchor, UI.tipPosition, UI.tipWidth, 17)
		Kit.icon("battle", 30, (t :: Pill).iconHolder, { ZIndex = 4 })
		tip = t
	end
	local made = t :: Pill
	made.label.Text = text
	made.frame.Visible = true
	Kit.fx.pop(made.frame, 0.85, 0.25)
	local screen = gui
	if screen then
		screen.DisplayOrder = UI.battleTipDisplayOrder
	end
	tipToken += 1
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
			if handle and handle.holder then
				handle.holder:Destroy()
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
	Kit.text({
		Name = "Headline",
		text = TEXT.doneHeadline,
		font = "title",
		size = 26,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 1,
		ZIndex = 6,
	}, stack)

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
			gradient = Theme.families.green,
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
	local p = panel
	if p then
		p.holder.Visible = false
	end
	View.showChip(nil)
	View.hideTip()
end

return View
