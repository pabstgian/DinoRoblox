--!strict
-- DrawUIController/Hud: Ei-Hinweise und Auto Open teilen sich den freien
-- Platz unter den Ansagen. Stopp bleibt immer vor temporären Hinweisen.

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local Style = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Button = require(UIStyle:WaitForChild("Kit"):WaitForChild("Button") :: ModuleScript)

local TopLift = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any
local NOTICE_SCALE: number = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any
local ToastStyles = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("ToastStyles") :: ModuleScript)
local WIDTH = 426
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

	ui.playerGui = parent
	local list: Frame = Gui.new("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Gui.list(list, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	ui.list = list

	local chip, title, summary = ToastStyles.notice(list, {
		width = WIDTH,
		family = Style.families.green,
		icon = "eggHatch",
		title = "Auto Open",
		text = "",
		actionWidth = 98,
	})
	chip.Name = "AutoOpen"
	chip.GroupTransparency = 0
	chip.Visible = false
	ui.chip = chip
	ui.chipTitle = title
	ui.chipText = summary
	ui.chipStop = Button.candy({
		name = "Stop",
		parent = chip,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -16, 0.5, -1),
		size = Vector2.new(88, 44),
		text = "Stop",
		textSize = 20,
		color = "deny",
		zIndex = 5,
		onClick = function()
			local fn = ui.onStop
			if type(fn) == "function" then
				fn()
			end
		end,
	}).button

	local scale: UIScale = Gui.new("UIScale", { Parent = list })
	local function rescale()
		local abs = screen.AbsoluteSize
		if abs.X <= 0 or abs.Y <= 0 then return end
		-- Im Querformat links und rechts Raum für HUD und Tutorial lassen.
		local available = if abs.X > abs.Y then abs.X * 0.49 else abs.X - 24
		scale.Scale = math.min(math.max(0.1, available / WIDTH), math.clamp(abs.Y / 700, 0.73, 1.12)) * NOTICE_SCALE
		local meteor = parent:GetAttribute("DinosaurrMeteorHeadline")
		local lift = TopLift.get() -- 19.12.2026: in die freie Mitte der Roblox-Leiste
		local top = if meteor then (tonumber(parent:GetAttribute("DinosaurrMeteorInset")) or 90)
			elseif parent:GetAttribute("DinosaurrAnnouncementActive") then 100 - lift else 4 - lift
		list.Position = UDim2.new(0.5, 0, 0, top)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	for _, attr in { "DinosaurrMeteorHeadline", "DinosaurrMeteorInset", "DinosaurrAnnouncementActive" } do
		local connection = parent:GetAttributeChangedSignal(attr):Connect(rescale)
		screen.Destroying:Once(function() connection:Disconnect() end)
	end
	-- OverlayFocus setzt den allgemeinen Meldungsstapel direkt unter diese Karten.
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local height = list.AbsoluteSize.Y
		parent:SetAttribute("DinosaurrDrawInset", if height > 0 then math.ceil(height) + 6 else nil)
	end)
	screen.Destroying:Once(function()
		parent:SetAttribute("DinosaurrAutoOpen", nil)
		parent:SetAttribute("DinosaurrDrawInset", nil)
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

	local seconds = options.seconds or (if #actions > 0 then T.actionSeconds else T.seconds)
	local frame: Frame = Gui.new("Frame", {
		Name = "Toast",
		LayoutOrder = toastCount,
		BackgroundTransparency = 1,
		Parent = ui.list,
	})
	frame:SetAttribute("Message", text)
	frame:SetAttribute("ShownAt", os.clock())
	frame:SetAttribute("Locked", options.locked == true)
	local family = if options.locked then Style.families.amber
		elseif options.color == C.bad then Style.buttons.deny
		elseif options.color == C.good then Style.families.green
		else Style.families.blue
	local icon = if options.locked then "lock" elseif options.color == C.bad then "warning"
		elseif options.color == C.good then "check" else "eggHatch"
	local title: string? = nil
	if options.detail then
		-- Nur der Trainername erhält im Sperrhinweis eine besondere Farbe.
		local name = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		title = `Defeat <font color="#FFF27A">{name}!</font>`
	end
	local body = ToastStyles.notice(frame, {
		width = WIDTH,
		family = family,
		icon = icon,
		title = title,
		richTitle = title ~= nil,
		text = options.detail or text,
		actionHeight = if #actions > 0 then 54 else nil,
		minWidth = if #actions > 1 then WIDTH elseif #actions == 1 then 300 else nil,
	})
	frame.Size = body.Size
	body.Name = "Message"
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.new(0.5, 0, 0, 8)
	if #actions > 0 then
		local row: Frame = Gui.new("Frame", {
			Name = "Actions",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			ZIndex = 4,
			Size = UDim2.new(1, -20, 0, 52),
			BackgroundTransparency = 1,
			Parent = body:FindFirstChild("Bar") or body, -- in der Mitte der Leiste, nicht der ganzen Meldung mit Icon
		})
		Gui.list(row, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		for index, action in actions do
			Button.candy({
				parent = row,
				layoutOrder = index,
				size = Vector2.new(if #actions == 1 then 230 else 170, 46),
				text = action.text,
				textSize = 20,
				color = if index > 1 then "confirm" elseif options.locked then "info" else "amber", -- Knopf nie in der Farbe der Leiste
				onClick = function()
					frame:Destroy()
					action.fn()
				end,
			})
		end
	end
	Gui.tween(body, 0.16, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0) }, Enum.EasingStyle.Quart)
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
	ui.playerGui:SetAttribute("DinosaurrAutoOpen", if info then true else nil)
	if info == nil then
		ui.chip.Visible = false
		ui.onStop = nil
		return
	end
	ui.chip.Visible = true
	ui.onStop = info.onStop
	ui.chipTitle.Text = `Auto Open ·  {info.portalName}`
	ui.chipText.Text = info.lastText or "Keeps opening automatically …"
end

return Hud
