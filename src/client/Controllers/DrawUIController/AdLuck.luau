--!nonstrict
--[[
	DrawUIController/AdLuck.luau – kleines Fenster "2x LUCK for 5 minutes / Watch Ad" rechts beim Ei-Öffnen (22.12.2026,
	Wunsch des Nutzers). Es poppt ab und zu auf und geht von selbst wieder zu. Aussehen wie unsere Tafeln (UIStyle/Kit
	Panel): heller Grund, Kopfleiste, grüner Knopf. Texte, Zeiten und Produkt: Config/Monetization.adLuck.

	    AdLuck.setWanted(an)     Zieh-Show auf/zu (DrawUIController.onRevealVisibleChanged)
	    AdLuck.onWatching(an)    vom Controller gesetzt: Video beginnt/endet

	Sichtbar nur, wenn Roblox gerade ein Video hat, das Land es erlaubt und das Werbe-Glück nicht schon läuft. Roblox
	verlangt: freiwillig, klar beschriftet, nichts verdecken. In Studio gibt es keine Werbung, dort gilt sie als da und
	der Server schreibt das Glück direkt gut.
]]

local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Monetization")).adLuck
local UIStyle = script.Parent.Parent.Parent:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit"))
local Aura = require(UIStyle:WaitForChild("Aura"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Theme = UI.Theme
local C = Theme.colors

local SETTINGS = {
	size = Vector2.new(150, 174), header = 38, button = Vector2.new(126, 44),
	compactScale = 0.74,
	margin = 26,
	height = 0.42, -- Mitte des Fensters (Anteil der Höhe)
	closeDelay = 1.5, -- nach dem letzten Ei noch kurz stehen lassen
}

local player = Players.LocalPlayer
local AdLuck = { onWatching = nil }
local holder, pop, button
local wanted, shown, busy, warned, running = false, false, false, false, false
local ticket = 0
local askAgainAt = 0
local nextAt: number? = nil

local random = Random.new()
local function between(range: NumberRange): number
	return os.clock() + random:NextNumber(range.Min, range.Max)
end

local function adReady(): boolean
	if player:GetAttribute(Config.allowedAttribute) ~= true or os.clock() < askAgainAt then
		return false
	elseif (player:GetAttribute(Config.untilAttribute) or 0) > Workspace:GetServerTimeNow() then
		return false
	elseif RunService:IsStudio() then
		return true
	end
	local ok, ready = pcall(function()
		return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo).AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
	end)
	if ok and ready then
		return true
	end
	if not ok and not warned then
		warned = true
		warn(`[AdLuck] {ready}`)
	end
	askAgainAt = os.clock() + Config.retrySeconds
	return false
end

local function fullScale(): number
	return if UI.isCompact() then SETTINGS.compactScale else 1
end

--- Aufpoppen und wieder zu.
local function show(on: boolean)
	if shown == on or holder == nil then
		return
	end
	shown = on
	if on then
		holder.Visible = true
		pop.Scale = 0.01
	end
	local info = if on then TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out) else TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tween = TweenService:Create(pop, info, { Scale = if on then fullScale() else 0.01 })
	tween.Completed:Once(function()
		holder.Visible = shown
		if shown then
			button.sweep(0.8)
		end
	end)
	tween:Play()
end

local function watch()
	if busy or not shown then
		return
	end
	busy = true
	show(false) -- eine Zusage von Roblox gilt nur für ein Video
	if AdLuck.onWatching then
		AdLuck.onWatching(true)
	end
	local ok, result = pcall(function()
		return Net.func("Monetization", "WatchAdLuck"):InvokeServer()
	end)
	busy = false
	if AdLuck.onWatching then
		AdLuck.onWatching(false)
	end
	-- Erfolg meldet der Server beim Gutschreiben (PurchaseResult)
	if not ok or type(result) ~= "table" then
		Hud.toast(Config.texts.none)
	elseif not result.ok then
		Hud.toast(result.message)
	end
end

local function build()
	if holder then
		return
	end
	local size, head = SETTINGS.size, SETTINGS.header
	local family = Theme.families.collect
	holder = UI.new("Frame", {
		Name = "AdLuck", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size.X, size.Y), Visible = false,
		Position = UDim2.new(1, -math.round(SETTINGS.margin + size.X * fullScale() / 2), SETTINGS.height, 0),
	}, UI.screen("drawTop"))
	pop = UI.new("UIScale", { Name = "Pop" }, holder)
	-- Tafel wie UIStyle/Kit/Panel, nur klein
	local shell = UI.new("Frame", {
		Name = "Shell", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0, Active = true, ZIndex = 2,
		corner = Theme.corner.panel, stroke = { color = C.outline, thickness = Theme.stroke.panel },
		gradient = { top = C.panelTop, bottom = C.panelBottom },
	}, holder)
	UI.new("UIShadow", { Color = C.dim, Transparency = 0.5, Offset = UDim2.fromOffset(0, 6), BlurRadius = UDim.new(0, 12) }, shell)
	local header = UI.new("Frame", {
		Name = "Header", Size = UDim2.new(1, 0, 0, head), BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 3,
		corner = Theme.corner.panel, gradient = family,
	}, shell)
	local round = header:FindFirstChildOfClass("UICorner")
	round.BottomLeftRadius, round.BottomRightRadius = UDim.new(), UDim.new()
	UI.new("Frame", {
		Name = "Divider", Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.outline, BackgroundTransparency = 0, ZIndex = 5,
	}, header)
	UI.text({
		Name = "Title", text = Config.texts.reward, font = "title", TextScaled = true, textStroke = 2.6,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -16, 0, 28), ZIndex = 6,
	}, header)
	-- Kleeblatt mit Schein, darunter die Dauer
	local middle = head + 40
	local glow = Aura.glow(shell, C.white, 0.9, 3)
	glow.AnchorPoint, glow.Position, glow.Size = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0, middle), UDim2.fromOffset(118, 96)
	local icon = UI.icon("luckBoost", 74, holder, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, middle), ZIndex = 7,
	})
	UI.text({
		Name = "Time", text = Config.texts.time, font = "title", TextScaled = true, textStroke = 2,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, middle + 46), Size = UDim2.new(1, -18, 0, 19), ZIndex = 8,
	}, holder)
	button = UI.button({
		name = "WatchAd", text = Config.texts.button, color = "confirm", size = SETTINGS.button, textSize = 21,
		anchor = Vector2.new(0.5, 0.5), position = UDim2.new(0.5, 0, 1, -4), parent = holder, zIndex = 9,
		onClick = function()
			task.spawn(watch)
		end,
	})
	UI.fx.animate(holder, function(now)
		icon.Rotation = 6 * math.sin(now * 2.2)
	end)
	if not RunService:IsStudio() then
		task.spawn(function() -- Statistik im Creator Hub: wie oft das Fenster gesehen wurde
			pcall(function()
				if Config.placementId then
					AdService:RegisterAdOpportunityAsync(button.button, Config.placementId)
				else
					AdService:RegisterAdOpportunityAsync(button.button)
				end
			end)
		end)
	end
end

--- Läuft nur, solange Eier aufgehen: ab und zu aufpoppen, nach Config.stay wieder zu.
local function run()
	if running then
		return
	end
	running = true
	nextAt = nextAt or between(Config.firstAfter)
	local closeAt = 0
	while wanted do
		if shown then
			if os.clock() >= closeAt then
				show(false)
			end
		elseif not busy and os.clock() >= nextAt then
			local ready = adReady()
			nextAt = between(Config.pause)
			if ready and wanted then
				build()
				closeAt = os.clock() + Config.stay
				show(true)
			end
		end
		task.wait(0.25)
	end
	running = false
end

function AdLuck.setWanted(on: boolean)
	if not Config.enabled then
		return
	end
	ticket += 1
	local mine = ticket
	if on then
		wanted = true
		task.spawn(run)
	else
		-- zwischen zwei Eiern ist die Bühne kurz zu: dann läuft alles weiter
		task.delay(SETTINGS.closeDelay, function()
			if mine == ticket then
				wanted = false
				show(false)
			end
		end)
	end
end

player:GetAttributeChangedSignal(Config.untilAttribute):Connect(function()
	show(false)
end)

return AdLuck
