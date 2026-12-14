--!strict
--[[
	DrawUIController/Hud.luau – kleine Hinweise der Zieh-UI (Agent 25).

	  Hud.toast(text, opts?)   Hinweis oberhalb der Spielfeldmitte (Draw.Notice, Kauf-Antworten), optional mit Knöpfen
	                           (z. B. «Verkaufen», «Plätze kaufen» bei vollem Inventar).
	  Hud.setAuto(info?)       Anzeige "Auto Open läuft" unten links mit Stopp-Knopf, solange das
	                           Portal-Fenster zu ist. info = nil blendet sie aus.

	Hinweise als frei stehende HUD-Schrift. Die zweite Zeile zeigt bei gesperrten Eiern
	das Zeitalter und den Kampf. Aktionsknöpfe liegen direkt unter dem Hinweis.
]]

local GuiService = game:GetService("GuiService")
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local Style = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Button = require(UIStyle:WaitForChild("Kit"):WaitForChild("Button") :: ModuleScript)

local C = Settings.colors
local T = Settings.toast

local Hud = {}

local ui: { [string]: any } = {}
local toastCount = 0

export type ToastAction = { text: string, fn: () -> () }
export type ToastOptions = { actions: { ToastAction }?, color: Color3?, seconds: number?, locked: boolean?, detail: string? }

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
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.15),
		Size = UDim2.fromOffset(560, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Gui.list(list, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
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
		local width = list.Size.X.Offset
		local size = math.clamp(abs.Y / 670, 0.72, 1.2)
		local bar = GuiService.TopbarInset
		if Style.isCompact(abs) and bar.Width > 0 and bar.Height > 0 then
			-- Im Querformat sind beide Seiten mit HUD und Tutorial belegt.
			-- Nur den freien Bereich neben den Roblox-Knöpfen benutzen.
			scale.Scale = math.min(size, math.max(0.1, (bar.Width - 12) / width))
			local half = width * scale.Scale / 2
			local x = math.clamp(abs.X / 2, bar.Min.X + half, math.max(bar.Min.X + half, bar.Max.X - half))
			list.Position = UDim2.fromOffset(x, bar.Min.Y - GuiService:GetGuiInset().Y + 3)
		else
			scale.Scale = math.min(size, math.max(0.1, (abs.X - 28) / width))
			list.Position = UDim2.fromScale(0.5, 0.15)
		end
		chipScale.Scale = s
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	local barChanged = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(rescale)
	screen.Destroying:Once(function()
		barChanged:Disconnect()
	end)
	rescale()
end

--- Hinweis zeigen. Gleicher Text kurz hintereinander nur einmal.
function Hud.toast(text: string, opts: ToastOptions?)
	if ui.list == nil or type(text) ~= "string" or text == "" then
		return
	end
	local options: ToastOptions = opts or {}
	local actions = options.actions or {}
	-- Neue Sperrhinweise ersetzen den alten. So stapeln sich keine Aufgaben,
	-- wenn man an mehreren Eiern vorbeiläuft.
	local children = {}
	for _, child in ui.list:GetChildren() do
		if child:IsA("Frame") then
			if child:GetAttribute("Message") == text and os.clock() - child:GetAttribute("ShownAt") < T.dedupeSeconds then
				return
			end
			if (options.locked and child:GetAttribute("Locked")) or child:GetAttribute("Message") == text then
				child:Destroy()
			else
				table.insert(children, child)
			end
		end
	end
	if #children >= T.maxVisible then
		table.sort(children, function(a: Frame, b: Frame): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		children[1]:Destroy()
	end
	toastCount += 1
	local frame: Frame = Gui.new("Frame", {
		Name = "Toast",
		LayoutOrder = toastCount,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = ui.list,
	})
	frame:SetAttribute("Message", text)
	frame:SetAttribute("ShownAt", os.clock())
	frame:SetAttribute("Locked", options.locked == true)
	-- Der Platz im Stapel bleibt während der Animation stabil.
	local body: CanvasGroup = Gui.new("CanvasGroup", {
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		GroupTransparency = 1,
		BackgroundTransparency = 1,
		Parent = frame,
	})
	Gui.padding(body, 12, 8)
	Gui.list(body, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center)
	local function line(message: string, order: number, size: number, color: Color3, rich: boolean)
		local label = Gui.label({
			Name = if order == 1 then "Title" else "Detail",
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Style.fonts.text,
			Text = message,
			RichText = rich,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		})
		Gui.outline(label, size * Style.textStroke.factor, Style.colors.outline)
	end
	local color = if options.locked then Style.colors.accent
		elseif options.color == C.bad then Style.families.progress.top
		elseif options.color == C.good then Style.colors.luck
		else options.color or Style.colors.text
	local detail = options.detail
	if detail then
		-- Nur Namen aus der Trainer-Konfiguration erhalten RichText.
		local name = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		line(`Besiege <font color="#{color:ToHex()}">{name}!</font>`, 1, 30, Style.colors.text, true)
		line(detail, 2, 21, Style.colors.text, false)
	else
		line(text, 1, 26, color, false)
	end
	if #actions > 0 then
		local row: Frame = Gui.new("Frame", {
			Name = "Actions",
			LayoutOrder = 3,
			Size = UDim2.new(1, -20, 0, 62),
			BackgroundTransparency = 1,
			Parent = body,
		})
		Gui.list(row, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		for index, action in actions do
			Button.candy({
				parent = row,
				layoutOrder = index,
				size = Vector2.new(if #actions == 1 then 232 else 190, 46),
				text = action.text,
				textSize = 20,
				color = if index == 1 then "amber" else "confirm",
				onClick = function()
					frame:Destroy()
					action.fn()
				end,
			})
		end
	end
	Gui.tween(body, 0.16, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0) }, Enum.EasingStyle.Quart)
	local seconds = options.seconds or (if #actions > 0 then T.actionSeconds else T.seconds)
	task.delay(seconds, function()
		if frame.Parent then
			local tween = Gui.tween(body, 0.18, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0, -6) })
			tween.Completed:Once(function()
				frame:Destroy()
			end)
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
