--!nonstrict
--[[
	LuckBarController – Glücksbalken im HUD (18.12.2026, Wunsch des Nutzers: "Glücksbalken unten mit so Regenbogen
	farbig bei Fortschritt").

	19.12.2026 (Wunsch des Nutzers: "soll oben sein"): im Querformat ganz oben in der freien Mitte der Roblox-Leiste
	(UI/TopLift, Meldungen beginnen darunter). Im Hochformat wäre dort kein Platz, darum wie vorher:
	schmaler Balken unten Mitte, direkt über der Zeitalter-Leiste ("AgeProgress" über KÄMPFEN) bzw. über
	"Rebirth bereit!", wenn das sichtbar ist. Liegt im selben Container wie das HUD (MenuController/Hud.luau): gleiche
	Skalierung, und er verschwindet mit dem HUD (Kampf, offene Fenster). Unten links (Joystick, Glück/Münzen) bleibt frei.
	Baut sich neu, wenn das HUD neu aufgebaut wird (Handy gedreht, Fenstergrösse).

	Füllung: Regenbogen-Verlauf (UIGradient, Farben wandern langsam), Text "Glück 12/50 · Mythisch garantiert".
	Voll: Aufleuchten, Regenbogen-Rand, Text "Nächstes Ei: Mythisch garantiert!". Garantierter Zug eingelöst: Aufleuchten.

	Nur Anzeige. Werte vom Server (Remote LuckBar.State, LuckBarService). Regeln: Shared/Config/LuckBar.luau.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("LuckBar"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit"))
local TopLift: any = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift"))

local Theme = UIKit.Theme
local C = Theme.colors

local LAYOUT = {
	--- Balkenhöhe relativ zur Zeitalter-Leiste, mindestens minHeight (virtuelle Pixel)
	heightFactor = 0.8,
	minHeight = 22,
	--- Abstand zur Leiste darunter
	gap = 8,
	--- Regenbogen: Farbwanderung (Umläufe pro Sekunde) und Farbumfang über die Balkenbreite
	hueSpeed = 0.12,
	hueSpan = 0.85,
	--- Füllen (s), Aufleuchten (s)
	fillSeconds = 0.35,
	flashSeconds = 0.6,
	--- So oft (s) wird geprüft, ob das HUD neu gebaut wurde oder "Rebirth bereit!" kam
	placeEvery = 0.25,
}

local LuckBarController = {}

local player = Players.LocalPlayer
local value, maxValue = 0, math.max(1, tonumber(Settings.max) or 50)
local known = false
local ui = nil -- { root, fill, gradient, label, flash, stroke, stopRainbowStroke, progress }

local function texts()
	return Settings.texts or {}
end

local function labelText(): string
	local t = texts()
	if value >= maxValue then
		return t.full or "Next egg: Mythic guaranteed!"
	end
	return t.suffix or "Mythic guaranteed"
end

local function rainbowSequence(now: number): ColorSequence
	local points = {}
	for i = 0, 6 do
		local a = i / 6
		local hue = (now * LAYOUT.hueSpeed + a * LAYOUT.hueSpan) % 1
		points[i + 1] = ColorSequenceKeypoint.new(a, Color3.fromHSV(hue, 0.78, 1))
	end
	return ColorSequence.new(points)
end

local function findProgress(): GuiObject?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui == nil then
		return nil
	end
	local found = gui:FindFirstChild("AgeProgress", true)
	return if found and found:IsA("GuiObject") then found else nil
end

local function flash()
	if ui == nil then
		return
	end
	ui.flash.BackgroundTransparency = 0.15
	TweenService:Create(ui.flash, TweenInfo.new(LAYOUT.flashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	UIKit.fx.pop(ui.root, 0.85, 0.35)
end

local function refresh(animate: boolean)
	if ui == nil then
		return
	end
	local full = value >= maxValue
	local ratio = math.clamp(value / maxValue, 0, 1)
	local goal = UDim2.new(ratio, 0, 1, 0)
	if animate then
		TweenService:Create(ui.fill, TweenInfo.new(LAYOUT.fillSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = goal }):Play()
	else
		ui.fill.Size = goal
	end
	ui.fill.Visible = ratio > 0 or animate
	ui.label.Text = labelText()
	ui.counter.Visible = not full
	ui.counter.Text = `{value}/{maxValue}`
	local left = if full then ui.iconSpace else ui.iconSpace + ui.counterWidth + 4
	ui.label.Position = UDim2.fromOffset(left, 0)
	ui.label.Size = UDim2.new(1, -left - 7, 1, 0)
	-- Voll: Regenbogen-Rand
	if full and ui.stopRainbowStroke == nil then
		ui.stopRainbowStroke = UIKit.fx.rainbow(ui.stroke, ui.root)
		ui.stroke.Color = C.white
		ui.stroke.Thickness = Theme.stroke.button + 1
	elseif not full and ui.stopRainbowStroke ~= nil then
		ui.stopRainbowStroke()
		ui.stopRainbowStroke = nil
		ui.stroke.Color = C.outline
		ui.stroke.Thickness = Theme.stroke.button
	end
end

local function build(progress: GuiObject)
	if ui and ui.root then
		ui.root:Destroy()
	end
	ui = nil
	local container = progress.Parent
	if container == nil then
		return
	end
	local w = progress.Size.X.Offset
	local h = math.max(LAYOUT.minHeight, math.floor(progress.Size.Y.Offset * LAYOUT.heightFactor + 0.5))
	if TopLift.raw() > 0 then
		h = math.floor((TopLift.barSpace() - 6) / math.max(UIKit.getScale(), 0.1)) -- passt genau in den Platz oben
	end
	local corner = math.max(4, math.floor(h / 2))

	local root = UIKit.new("Frame", {
		Name = "LuckBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		gradient = { top = Theme.colors.trackTop, bottom = Theme.colors.trackBottom },
		ZIndex = 2,
		corner = corner,
		stroke = { color = C.outline, thickness = Theme.stroke.button },
	}, container)
	local stroke = root:FindFirstChildOfClass("UIStroke")
	if stroke == nil then
		stroke = UIKit.new("UIStroke", { Color = C.outline, Thickness = Theme.stroke.button }, root)
	end

	-- Schiene für die Füllung (Innenrand 2 px)
	local track = UIKit.new("Frame", {
		Name = "Track",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
	}, root)
	local fill = UIKit.new("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = math.max(3, corner - 2),
	}, track)
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Rainbow"
	gradient.Color = rainbowSequence(os.clock())
	gradient.Parent = fill
	-- Glanz oben
	local gloss = UIKit.new("Frame", {
		Name = "Gloss",
		Size = UDim2.new(1, 0, 0.45, 0),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0.6,
		ZIndex = 4,
		corner = math.max(3, corner - 2),
	}, fill)
	gloss.Position = UDim2.fromOffset(0, 1)

	-- Aufleuchten (weisse Fläche über allem, sonst unsichtbar)
	local flashFrame = UIKit.new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		ZIndex = 6,
		corner = corner,
	}, root)

	UIKit.icon("luckBoost", math.floor(h * 1.38), root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 2, 0.5, -1),
		Rotation = -12,
		ZIndex = 7,
	})
	local iconSpace = math.floor(h * 0.83)
	local counterWidth = math.floor(w * 0.27)
	local counter = UIKit.text({
		Name = "Counter",
		text = "",
		font = "number",
		size = math.floor(h * 0.66),
		Position = UDim2.fromOffset(iconSpace, 0),
		Size = UDim2.fromOffset(counterWidth, h),
		TextScaled = true,
		TextWrapped = false,
		TextColor3 = Color3.fromRGB(158, 255, 93),
		ZIndex = 7,
	}, root)
	UIKit.new("UITextSizeConstraint", { MaxTextSize = math.floor(h * 0.66), MinTextSize = 8 }, counter)
	local label = UIKit.text({
		Name = "Label",
		text = "",
		font = "title",
		size = math.floor(h * 0.62),
		TextWrapped = false,
		ZIndex = 7,
	}, root)
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = math.floor(h * 0.62)
	limit.MinTextSize = 8
	limit.Parent = label

	ui = {
		root = root,
		fill = fill,
		gradient = gradient,
		label = label,
		counter = counter,
		counterWidth = counterWidth,
		iconSpace = iconSpace,
		flash = flashFrame,
		stroke = stroke,
		stopRainbowStroke = nil,
		progress = progress,
		h = h,
	}
	-- Farben wandern (nur solange sichtbar; endet mit root)
	UIKit.fx.animate(root, function(now)
		gradient.Color = rainbowSequence(now)
	end)
	root.Visible = known
	refresh(false)
end

--- Lage: über der Zeitalter-Leiste bzw. über "Rebirth bereit!" (beide im selben Container, gleiche Koordinaten).
local function place()
	if ui == nil then
		return
	end
	local progress = ui.progress
	local raw = TopLift.raw()
	if raw > 0 then
		-- Oben: die grosse Meteor-Ansage braucht denselben Platz, so lange ist der Balken weg.
		local gui = player:FindFirstChildOfClass("PlayerGui")
		ui.root.AnchorPoint = Vector2.new(0.5, 0)
		ui.root.Position = UDim2.new(0.5, 0, 0, -math.floor(raw / math.max(UIKit.getScale(), 0.1)))
		ui.root.Visible = known and not (gui and gui:GetAttribute("DinosaurrMeteorHeadline"))
		return
	end
	ui.root.AnchorPoint = Vector2.new(0.5, 1)
	local top = -progress.Position.Y.Offset + progress.Size.Y.Offset
	local container = progress.Parent
	local ready = if container then container:FindFirstChild("RebirthReady") else nil
	if ready and ready:IsA("GuiObject") and ready.Visible then
		local button = if ready:IsA("GuiButton") then ready else ready:FindFirstChildWhichIsA("GuiButton", true)
		if button == nil or button.Visible then
			top = math.max(top, -ready.Position.Y.Offset + ready.Size.Y.Offset)
		end
	end
	ui.root.Position = UDim2.new(0.5, 0, 1, -(top + LAYOUT.gap))
	ui.root.Visible = known
end

local function onState(data)
	if type(data) ~= "table" then
		return
	end
	local newMax = math.max(1, tonumber(data.max) or maxValue)
	local newValue = math.clamp(tonumber(data.value) or 0, 0, newMax)
	local wasFull = known and value >= maxValue
	local first = not known
	value, maxValue = newValue, newMax
	known = true
	if ui then
		ui.root.Visible = true
		refresh(not first)
		if not first and ((value >= maxValue and not wasFull) or data.forced) then
			flash()
			UIKit.sound("claim")
		end
	end
end

function LuckBarController:Start()
	local stateRemote = Net.event("LuckBar", "State")
	stateRemote.OnClientEvent:Connect(onState)
	local request = Net.event("LuckBar", "Request")
	request:FireServer()
	-- Nachfragen, falls die erste Antwort fehlt (Spielstand lädt noch)
	task.delay(5, function()
		if not known then
			request:FireServer()
		end
	end)
	while true do
		local progress = if ui and ui.progress and ui.progress.Parent then ui.progress else findProgress()
		if progress ~= nil and (ui == nil or ui.progress ~= progress or ui.root.Parent == nil
			or ui.root.Size.X.Offset ~= progress.Size.X.Offset) then
			build(progress)
		end
		place()
		task.wait(LAYOUT.placeEvery)
	end
end

return LuckBarController
