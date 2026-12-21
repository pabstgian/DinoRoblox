--!nonstrict
--[[
	ChristmasHudController – Knöpfe des Weihnachts-Events im HUD (21.12.2026).

	Weihnachts-Knopf mit Geschenke-Guthaben: rechts unter "Codes"/"Freunde" (nur solange das Event läuft). Fehlt dort der Platz
	(kleines Handy, Gratis-Dino), steht er links neben dem Saison-Pass.
	Reit-Knöpfe "Sleigh" und "Reindeer": nur wer sie gekauft hat, auch nach dem Event. PC: unten rechts, Handy: links neben der
	Sprungtaste. Beim Reiten ist der Knopf grün.
	Alles weg im Kampf, in der Ei-Vorschau und solange am Handy die Tutorial-Tafel offen ist.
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
local Theme = UI.Theme

local SETTINGS = {
	text = "CHRISTMAS",
	size = Vector2.new(154, 48),
	pill = Vector2.new(96, 24),
	marginRight = 16,
	gap = 12,
	--- tiefer als dieser Anteil der Höhe geht es am Handy nicht (dort liegt die Sprungtaste)
	maxBottomTouch = 0.68,
	rideSize = 54,
	rideStep = 74,
}

local ChristmasHudController = {}

local player = Players.LocalPlayer
local shop, count, pill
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
		or player.PlayerGui:GetAttribute("DinosaurrEggPreview") == true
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
		local scale = pill:FindFirstChild("Pop") or UI.new("UIScale", { Name = "Pop" }, pill)
		scale.Scale = 1.25
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	shown = value
end

local function bottomOf(root, name, scale)
	local b = root:FindFirstChild(name, true)
	if b and b.Visible and b.AbsoluteSize.Y > 0 then
		return (b.AbsolutePosition.Y + b.AbsoluteSize.Y - root.AbsolutePosition.Y) / scale
	end
	return nil
end

local function placeShop(root, scale, height)
	local touch = UI.isTouch()
	local season = bottomOf(root, "SeasonPassButton", scale)
	local visible = Christmas.isActive() and season ~= nil and not hidden() and not (touch and tutorialOpen())
	shop.button.Visible = visible
	if not visible then
		return
	end
	local codes = bottomOf(root, "CodesButton", scale)
	local top = if codes then codes + 12 + SETTINGS.gap else season + SETTINGS.gap
	local bottom = top + SETTINGS.size.Y + SETTINGS.pill.Y / 2
	if bottom <= height * (if touch then SETTINGS.maxBottomTouch else 1) - 6 then
		shop.button.Position = UDim2.new(1, -SETTINGS.marginRight, 0, math.round(top + SETTINGS.size.Y / 2))
	else
		shop.button.Position = UDim2.new(1, -SETTINGS.marginRight - 154 - SETTINGS.gap, 0, math.round(season - SETTINGS.size.Y / 2))
	end
end

local function placeRides(root, scale)
	local controls = controller("ChristmasRideController")
	local index = 0
	local right, centerY = SETTINGS.marginRight + SETTINGS.rideSize / 2 + 8, -SETTINGS.rideSize / 2 - 24
	if UI.isTouch() then
		-- links neben der Sprungtaste
		local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
		if jump and jump.AbsoluteSize.X > 0 then
			right = (root.AbsolutePosition.X + root.AbsoluteSize.X - jump.AbsolutePosition.X) / scale + SETTINGS.rideSize / 2 + 16
			centerY = (jump.AbsolutePosition.Y + jump.AbsoluteSize.Y / 2 - root.AbsolutePosition.Y - root.AbsoluteSize.Y) / scale
		else
			right += 100
		end
	end
	local def = controls and Rides.byId[controls.current()]
	for i, tile in climbs do
		tile.button.Visible = def ~= nil and def.fly ~= nil and not hidden()
		tile.button.Position = UDim2.new(1, -math.round(right), 1, math.round(centerY - i * SETTINGS.rideStep))
	end
	for _, ride in rides do
		local visible = controls ~= nil and controls.owns(ride.def.id) and Rides.fits(player, ride.def) and not hidden() and not tutorialOpen()
		ride.tile.button.Visible = visible
		if visible then
			ride.tile.button.Position = UDim2.new(1, -math.round(right + index * SETTINGS.rideStep), 1, math.round(centerY))
			index += 1
			local active = controls.current() == ride.def.id
			if active ~= ride.active then
				ride.active = active
				ride.tile.setColor(if active then "confirm" else Theme.families.christmas)
			end
		end
	end
end

local function place(root)
	local scale = math.max(UI.getScale(), 0.01)
	placeShop(root, scale, root.AbsoluteSize.Y / scale)
	placeRides(root, scale)
end

function ChristmasHudController.build(root)
	shop = UI.button({
		name = "ChristmasButton", text = SETTINGS.text, icon = "gift", color = Theme.families.christmas, size = SETTINGS.size,
		iconScale = 0.9, iconRotation = -9, textSize = 18, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -SETTINGS.marginRight, 0.45, 0),
		parent = root,
		onClick = function()
			local menu = controller("MenuController")
			if menu and not hidden() then
				menu.open("Christmas")
			end
		end,
	})
	-- Schnee auf dem Knopf
	for _, s in { { 0.5, 0.92, 6 }, { 0.24, 0.26, 10 }, { 0.78, 0.3, 11 } } do
		UI.new("Frame", {
			Name = "Snow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(s[1], 0, 0, -4), Size = UDim2.new(s[2], 0, 0, s[3]),
			BackgroundColor3 = Color3.new(1, 1, 1), corner = 999, ZIndex = 9, gradient = { top = Color3.new(1, 1, 1), bottom = Color3.fromHex("#D3E6F5") },
		}, shop.button)
	end
	pill = UI.new("Frame", {
		Name = "Presents", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(SETTINGS.pill.X, SETTINGS.pill.Y),
		BackgroundColor3 = Color3.new(1, 1, 1), corner = 999, ZIndex = 10, gradient = { top = Color3.fromHex("#FFE98A"), bottom = Color3.fromHex("#FFB42E") },
		stroke = { color = Theme.colors.outline, thickness = 2 },
	}, shop.button)
	UI.icon("gift", 24, pill, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, -1), ZIndex = 11 })
	count = UI.text({
		Name = "Value", text = "0", font = "number", size = 17, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -32, 1, 0), TextScaled = true, ZIndex = 11,
	}, pill)
	UI.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 8 }, count)

	for _, def in Rides.list do
		local tile = UI.roundButton({
			name = "Ride" .. def.id, label = def.label, icon = def.icon, color = Theme.families.christmas, size = SETTINGS.rideSize,
			anchor = Vector2.new(0.5, 0.5), parent = root,
			onClick = function()
				local controls = controller("ChristmasRideController")
				if controls then
					controls.toggle(def.id)
				end
			end,
		})
		if not UI.isTouch() then
			UI.text({
				Name = "Key", text = def.key.Name, size = 15, font = "title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4),
				Size = UDim2.fromOffset(24, 20), ZIndex = 12,
			}, tile.button)
		end
		tile.button.Visible = false
		table.insert(rides, { def = def, tile = tile, active = false })
	end
	if UI.isTouch() then
		-- gedrückt halten: 1 = sinken (unten), 2 = steigen (oben)
		for i, info in { { "Down", "⬇️", -1 }, { "Up", "⬆️", 1 } } do
			local tile = UI.roundButton({
				name = "Fly" .. info[1], label = info[1], icon = info[2], color = Theme.families.christmas, size = SETTINGS.rideSize,
				anchor = Vector2.new(0.5, 0.5), parent = root, onClick = function() end,
			})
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
