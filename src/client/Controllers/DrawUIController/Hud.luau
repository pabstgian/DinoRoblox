--!strict
--[[
	DrawUIController/Hud.luau – kleine Hinweise der Zieh-UI (Agent 25).

	  Hud.toast(text, opts?)   Hinweis unten in der Mitte (Draw.Notice, Kauf-Antworten), optional mit Knöpfen
	                           (z. B. «Verkaufen», «Plätze kaufen» bei vollem Inventar).
	  Hud.setAuto(info?)       Anzeige "Auto Open läuft" unten links mit Stopp-Knopf, solange das
	                           Portal-Fenster zu ist. info = nil blendet sie aus.

	UI-Stil-Runde 08.12.2026 (Roblox-Stil wie UI/Kit): Hinweise als blaue Karte mit dickem dunklem Rand und
	farbigem Icon-Kreis (!, ✔, i), Knöpfe über Gui.button (Rand 3, Verlauf, FredokaOne); Auto-Open-Anzeige als
	Pille mit grünem Rand, Icon-Kreis und rotem Stopp-Knopf.
]]

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local C = Settings.colors
local T = Settings.toast

local Hud = {}

local ui: { [string]: any } = {}
local recent: { [string]: number } = {}
local toastCount = 0

export type ToastAction = { text: string, fn: () -> () }
export type ToastOptions = { actions: { ToastAction }?, color: Color3?, seconds: number? }

function Hud.init(parent: Instance)
	local screen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawHud",
		DisplayOrder = Settings.displayOrder.hud,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
	ui.screen = screen
	local list: Frame = Gui.new("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -96),
		Size = UDim2.fromOffset(520, 300),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Gui.list(list, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	ui.list = list

	local chip: Frame = Gui.new("Frame", {
		Name = "AutoOpen",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -96),
		Size = UDim2.fromOffset(310, 72),
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Visible = false,
		Parent = screen,
	})
	Gui.corner(chip, Settings.corner.l)
	Gui.stroke(chip, C.good, Settings.strokeWidth.button, 0)
	Gui.gradient(chip, Gui.buttonGradient(), 90)
	local chipIcon: Frame = Gui.new("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(50, 50),
		BackgroundColor3 = C.good,
		BorderSizePixel = 0,
		Parent = chip,
	})
	Gui.round(chipIcon)
	Gui.stroke(chipIcon, C.outline, 2.5, 0)
	Gui.gradient(chipIcon, Gui.buttonGradient(), 90)
	local chipEmoji = Gui.label({
		Size = UDim2.fromScale(1, 1),
		Text = "🔁",
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		Parent = chipIcon,
	})
	Gui.textSize(chipEmoji, 30, 10)
	ui.chipTitle = Gui.label({
		Position = UDim2.fromOffset(70, 8),
		Size = UDim2.new(1, -172, 0, 26),
		Text = "Auto Open",
		TextColor3 = C.good,
		TextSize = 20,
		TextScaled = true,
		Font = Settings.fontTitle,
		Parent = chip,
	})
	Gui.textSize(ui.chipTitle, 20, 10)
	Gui.outline(ui.chipTitle, 2)
	ui.chipText = Gui.label({
		Position = UDim2.fromOffset(70, 36),
		Size = UDim2.new(1, -172, 0, 28),
		Text = "",
		TextColor3 = C.muted,
		TextSize = 13,
		TextScaled = true,
		Font = Settings.fontRegular,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = chip,
	})
	Gui.textSize(ui.chipText, 14, 8)
	ui.chipStop = Gui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(92, 50),
		Text = "Stopp",
		TextSize = 20,
		BackgroundColor3 = C.bad,
		AutoButtonColor = false,
		Parent = chip,
	}, function()
		local fn = ui.onStop
		if type(fn) == "function" then
			fn()
		end
	end)
	ui.chip = chip

	local scale: UIScale = Gui.new("UIScale", { Parent = list })
	local chipScale: UIScale = Gui.new("UIScale", { Parent = chip })
	local function rescale()
		local abs = screen.AbsoluteSize
		local s = math.clamp(math.min(abs.X / 900, abs.Y / 560), 0.6, 1.1)
		scale.Scale = s
		chipScale.Scale = s
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()
end

--- Hinweis zeigen. Gleicher Text kurz hintereinander nur einmal.
function Hud.toast(text: string, opts: ToastOptions?)
	if ui.list == nil or type(text) ~= "string" or text == "" then
		return
	end
	local now = os.clock()
	if recent[text] and now - recent[text] < T.dedupeSeconds then
		return
	end
	recent[text] = now
	local options: ToastOptions = opts or {}
	local actions = options.actions or {}
	-- zu viele: ältesten entfernen
	local children = {}
	for _, child in ui.list:GetChildren() do
		if child:IsA("Frame") then
			table.insert(children, child)
		end
	end
	if #children >= T.maxVisible then
		table.sort(children, function(a: Frame, b: Frame): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		children[1]:Destroy()
	end
	toastCount += 1
	local height = if #actions > 0 then 116 else 60
	local accent: Color3 = options.color or C.info
	local frame: Frame = Gui.new("Frame", {
		Name = "Toast",
		LayoutOrder = toastCount,
		Size = UDim2.fromOffset(500, height),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		Parent = ui.list,
	})
	Gui.corner(frame, Settings.corner.l)
	Gui.stroke(frame, C.outline, Settings.strokeWidth.button, 0)
	Gui.gradient(frame, Gui.buttonGradient(), 90)
	-- farbiger Icon-Kreis links: ! (Fehler), ✔ (gut), i (Hinweis)
	local icon: Frame = Gui.new("Frame", {
		Name = "Icon",
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Gui.round(icon)
	Gui.stroke(icon, C.outline, 2.5, 0)
	Gui.gradient(icon, Gui.buttonGradient(), 90)
	local iconLabel = Gui.label({
		Size = UDim2.fromScale(1, 1),
		Text = if accent == C.bad then "!" elseif accent == C.good then "✔" else "i",
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		Parent = icon,
	})
	Gui.outline(iconLabel, 2)
	local label = Gui.label({
		Position = UDim2.fromOffset(64, 6),
		Size = UDim2.new(1, -76, 0, 48),
		Text = text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})
	Gui.textSize(label, 18, 10)
	label.TextScaled = true
	Gui.outline(label, 1.5)
	if #actions > 0 then
		local row: Frame = Gui.new("Frame", {
			Position = UDim2.new(0, 10, 0, 60),
			Size = UDim2.new(1, -20, 0, 50),
			BackgroundTransparency = 1,
			Parent = frame,
		})
		Gui.list(row, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		for index, action in actions do
			Gui.button({
				LayoutOrder = index,
				Size = UDim2.fromOffset(190, 46),
				Text = action.text,
				TextSize = 19,
				BackgroundColor3 = if index == 1 then C.button else C.good,
				AutoButtonColor = false,
				Parent = row,
			}, function()
				frame:Destroy()
				action.fn()
			end)
		end
	end
	local uiScale: UIScale = Gui.new("UIScale", { Scale = 0.7, Parent = frame })
	Gui.tween(uiScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	local seconds = options.seconds or (if #actions > 0 then T.actionSeconds else T.seconds)
	task.delay(seconds, function()
		if frame.Parent then
			local tween = Gui.tween(uiScale, 0.18, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			tween.Completed:Wait()
			frame:Destroy()
		end
	end)
end

export type AutoInfo = { portalName: string, lastText: string?, onStop: () -> () }

--- Auto-Open-Anzeige (nil = aus).
function Hud.setAuto(info: AutoInfo?)
	if ui.chip == nil then
		return
	end
	if info == nil then
		ui.chip.Visible = false
		ui.onStop = nil
		return
	end
	ui.chip.Visible = true
	ui.onStop = info.onStop
	ui.chipTitle.Text = `Auto Open · {info.portalName}`
	ui.chipText.Text = info.lastText or "Zieht automatisch weiter …"
end

return Hud
