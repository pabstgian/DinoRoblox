--!nonstrict
--[[
	ChristmasHudController – Kacheln des Weihnachts-Events im HUD (21.12.2026). 22.12.2026 (Wunsch des Nutzers): genau die
	gleichen Kacheln wie links (UIStyle/HudTile).

	"Christmas" mit Geschenke-Guthaben: rechts neben Season Pass, nur solange das Event läuft (Platz: HudTile.dock).
	22.12.2026 (Wunsch des Nutzers: "nicht mehr sehr sichtbar"): kräftig rot, goldener Schein, das Geschenk wippt, die Zahl
	steht gross auf einem goldenen Schild.
	"Reindeer" und "Sleigh": nur wer sie gekauft hat, auch nach dem Event. PC: unten rechts, Handy: links neben der
	Sprungtaste. Neue Kacheln springen mit einem Lichtring herein, das Bild wippt sanft. Bis man das Gefährt in dieser Sitzung
	einmal benutzt hat, hüpft es alle paar Sekunden. Beim Reiten ist die Kachel grün.
	Reit-Kacheln weg im Kampf und solange die Tutorial-Tafel offen ist; in der Ei-Vorschau bleiben sie stehen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Christmas = require(ConfigFolder:WaitForChild("Christmas"))
local Rides = require(ConfigFolder:WaitForChild("ChristmasRides"))
local DragonFlight = require(ReplicatedStorage.Shared:WaitForChild("Modules"):WaitForChild("DragonFlight"))
local UI = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit"))
local HudTile = require(Client.UIStyle:WaitForChild("HudTile"))
local Theme = UI.Theme

local SETTINGS = {
	text = "Christmas",
	--- Rand rechts und unten (PC), Abstand zur Sprungtaste (Handy)
	margin = 16,
	jumpGap = 14,
	--- unbenutztes Gefährt: alle so viele Sekunden ein Hüpfer
	hopEvery = 5,
	hopTime = 1.1,
	shopHopEvery = 7,
	away = "Step away from the egg first.",
}

local ChristmasHudController = {}

local player = Players.LocalPlayer
local count, countPill, dock, rideFrame, rideFit
local rides = {}
local climbs = {} -- Handy: Steigen und Sinken beim Drachen-Schlitten
local shown = nil

local function controller(name)
	local module = script.Parent:FindFirstChild(name)
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function hidden()
	return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true
end

local function tutorialOpen()
	local gui = player.PlayerGui:FindFirstChild("DinoTutorial")
	local root = gui and gui:IsA("ScreenGui") and gui.Enabled and gui:FindFirstChild("Root")
	local panel = root and root.Visible and root:FindFirstChild("Panel")
	return panel ~= nil and panel ~= false and panel.Visible and panel.AbsoluteSize.Y > 10
end

--- Guthaben anzeigen; bei mehr Geschenken hüpft die Zahl kurz.
local function paintCount()
	local value = math.floor(tonumber(player:GetAttribute(Christmas.presentsAttribute)) or 0)
	count.Text = UI.integer(value)
	if shown ~= nil and value > shown then
		UI.fx.pop(countPill, 1.4, 0.35)
	end
	shown = value
end

---------------------------------------------------------------------------
-- Bewegung der Reit-Kacheln
---------------------------------------------------------------------------
--- Hereinspringen: Kachel federt auf, ein goldener Ring läuft nach aussen, danach Glanz.
local function appear(ride)
	local side = ride.tile.side
	ride.pop.Scale = 0.15
	TweenService:Create(ride.pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local ring = UI.new("Frame", {
		Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), ZIndex = 1,
		corner = math.round(side * 0.24), stroke = { color = Theme.colors.coins, thickness = 5 },
	}, ride.slot)
	local info = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = UDim2.fromScale(1.75, 1.75) }):Play()
	TweenService:Create(ring:FindFirstChildOfClass("UIStroke"), info, { Transparency = 1, Thickness = 1 }):Play()
	task.delay(0.8, function()
		ring:Destroy()
	end)
	task.delay(0.35, ride.tile.sweep)
end

--- Sanftes Wippen. Solange das Gefährt noch nie benutzt wurde: alle hopEvery Sekunden zwei Hüpfer mit Glanz.
local function animate(ride, phase)
	local icon, base = ride.tile.icon, ride.tile.icon.Position
	local last = nil
	UI.fx.animate(icon, function(now)
		local t = now + phase
		local lift = math.sin(t * 2.2) * 0.022
		local tilt = math.sin(t * 1.1) * 2.5
		if ride.active then
			lift, tilt = math.sin(t * 6) * 0.03, math.sin(t * 3) * 5 -- in Fahrt
		elseif not ride.used then
			local round, u = t // SETTINGS.hopEvery, (t % SETTINGS.hopEvery) / SETTINGS.hopTime
			if u < 1 then
				lift -= math.abs(math.sin(u * math.pi * 2)) * 0.2 * (1 - u * 0.55)
				tilt += math.sin(u * math.pi * 4) * 11 * (1 - u)
			end
			if round ~= last then
				if last ~= nil then
					ride.tile.sweep()
				end
				last = round
			end
		end
		icon.Position = UDim2.fromScale(base.X.Scale, base.Y.Scale + lift)
		icon.Rotation = -5 + tilt
	end)
end

--- Christmas-Kachel: goldener Schein atmet, das Geschenk wippt und hüpft alle paar Sekunden.
local function animateShop(tile)
	local side = tile.side
	local glow = UI.new("Frame", {
		Name = "Glow", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.93), ZIndex = 1,
		corner = math.round(side * 0.18), stroke = { color = Theme.colors.coins, thickness = side * 0.1, transparency = 0.5 },
	}, tile.button)
	local line = glow:FindFirstChildOfClass("UIStroke")
	local icon, base = tile.icon, tile.icon.Position
	local last = nil
	UI.fx.animate(icon, function(now)
		local round, u = now // SETTINGS.shopHopEvery, (now % SETTINGS.shopHopEvery) / SETTINGS.hopTime
		local lift, tilt = math.sin(now * 2.2) * 0.02, math.sin(now * 1.1) * 3
		if u < 1 then
			lift -= math.abs(math.sin(u * math.pi * 2)) * 0.16 * (1 - u * 0.55)
			tilt += math.sin(u * math.pi * 4) * 10 * (1 - u)
		end
		if round ~= last then
			if last ~= nil then
				tile.sweep()
			end
			last = round
		end
		icon.Position = UDim2.fromScale(base.X.Scale, base.Y.Scale + lift)
		icon.Rotation = -5 + tilt
		line.Transparency = 0.5 + math.sin(now * 2.6) * 0.3
	end)
end

---------------------------------------------------------------------------
-- Platz
---------------------------------------------------------------------------
local function placeRides(root, scale)
	local controls = controller("ChristmasRideController")
	local m = dock.metrics
	local step, row = m.button + m.gapX, m.button + m.gapY
	local k = HudTile.fit(root, m.button)
	rideFit.Scale = k
	local index = 0
	local right, bottom = SETTINGS.margin, SETTINGS.margin
	if UI.isTouch() then
		-- links neben der Sprungtaste
		local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
		if jump and jump.AbsoluteSize.X > 0 then
			right = (root.AbsolutePosition.X + root.AbsoluteSize.X - jump.AbsolutePosition.X) / scale + SETTINGS.jumpGap
			bottom = (root.AbsolutePosition.Y + root.AbsoluteSize.Y - jump.AbsolutePosition.Y - jump.AbsoluteSize.Y / 2) / scale - m.button * k / 2
		else
			right += 100
		end
	end
	rideFrame.Position = UDim2.new(1, -math.round(right), 1, -math.round(math.max(bottom, 6)))
	local function at(column, line)
		return UDim2.new(1, -column * step - m.button / 2, 1, -line * row - m.button / 2)
	end
	local def = controls and Rides.byId[controls.current()]
	for i, tile in climbs do
		tile.button.Visible = def ~= nil and def.fly ~= nil and not hidden()
		tile.button.Position = at(0, i)
	end
	for _, ride in rides do
		local visible = controls ~= nil and controls.owns(ride.def.id) and Rides.fits(player, ride.def) and not hidden() and not tutorialOpen()
		local fresh = visible and not ride.slot.Visible
		ride.slot.Visible = visible
		if visible then
			ride.slot.Position = at(index, 0)
			index += 1
			local active = controls.current() == ride.def.id
			if active ~= ride.active then
				ride.active = active
				ride.used = ride.used or active
				ride.tile.setAccent(if active then "confirm" else "christmas", if active then 0.8 else nil)
			end
			if fresh then
				appear(ride)
			end
		end
	end
end

local function place(root)
	local scale = math.max(UI.getScale(), 0.01)
	dock.show("Christmas", Christmas.isActive())
	placeRides(root, scale)
end

function ChristmasHudController.build(root)
	dock = HudTile.dock(root)
	local m = dock.metrics
	local shop = HudTile.new(dock.frame, { name = "ChristmasButton", label = SETTINGS.text, icon = "gift", color = "christmas" }, m, nil, function()
		local menu = controller("MenuController")
		if menu and not hidden() then
			menu.open("Christmas")
		end
	end)
	shop.setAccent("christmas", 1)
	shop.body.BackgroundTransparency = 0
	countPill, count = HudTile.pill(shop, "amber")
	animateShop(shop)
	dock.add("Christmas", 2, shop)

	rideFrame = UI.new("Frame", {
		Name = "RideMenu", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(2 * m.button + m.gapX, 3 * m.button + 2 * m.gapY), ZIndex = 2,
	}, root)
	rideFit = UI.new("UIScale", { Name = "FitScale" }, rideFrame)
	for i, def in Rides.list do
		local slot = UI.new("Frame", {
			Name = "Ride" .. def.id, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(m.button, m.button), Visible = false, ZIndex = 2,
		}, rideFrame)
		local tile = HudTile.new(slot, { name = "Button", label = def.label, icon = def.icon, color = "christmas" }, m, nil, function()
			local controls = controller("ChristmasRideController")
			if controls == nil then
				return
			end
			if controls.current() ~= def.id and player.PlayerGui:GetAttribute("DinosaurrEggPreview") == true then
				pcall(require(Client.UI.Kit).toast, SETTINGS.away, "info")
				return
			end
			controls.toggle(def.id)
		end)
		if not UI.isTouch() then
			HudTile.key(tile, def.key.Name)
		end
		local ride = { def = def, tile = tile, slot = slot, pop = UI.new("UIScale", { Name = "Appear" }, slot), active = false, used = false }
		animate(ride, i * 1.7)
		table.insert(rides, ride)
	end
	if UI.isTouch() then
		-- gedrückt halten: 1 = sinken (unten), 2 = steigen (oben)
		for i, info in { { "Down", "⬇️", -1 }, { "Up", "⬆️", 1 } } do
			local tile = HudTile.new(rideFrame, { name = "Fly" .. info[1], label = info[1], icon = info[2], color = "christmas" }, m, UDim2.new(), nil)
			tile.button.AnchorPoint = Vector2.new(0.5, 0.5)
			local held = nil
			tile.button.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					held = input
					DragonFlight.press(info[3])
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if input == held then
					held = nil
					DragonFlight.press(0)
				end
			end)
			tile.button.Visible = false
			climbs[i] = tile
		end
	end
	return shop, rides
end

function ChristmasHudController:Start()
	local root = UI.screen("hud")
	ChristmasHudController.build(root)
	player:GetAttributeChangedSignal(Christmas.presentsAttribute):Connect(paintCount)
	paintCount()
	while root.Parent do
		local ok, err = pcall(place, root)
		if not ok then
			warn(`[ChristmasHud] {err}`)
		end
		task.wait(if ok then 0.25 else 5)
	end
end

return ChristmasHudController
