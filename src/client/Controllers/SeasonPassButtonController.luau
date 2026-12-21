--!nonstrict
--[[
	SeasonPassButtonController: eigener Knopf "SAISON-PASS" am rechten Rand,
	direkt unter dem Knopf "GRATIS" (FreeDinoController) bzw. dem Tutorial.
	Ist "GRATIS" weg (Dino abgeholt), rutscht der Knopf an dessen Platz. Tippen öffnet das Fenster Saison-Pass
	(MenuController.open("SeasonPass")). Der rote Punkt folgt MenuController.setBadge("SeasonPass", …).
]]

local Players = game:GetService("Players")

local Client = script.Parent.Parent
local UI: any = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local Theme = UI.Theme

local SETTINGS = {
	text = "SEASON PASS",
	icon = "season",
	color = Theme.families.season or Theme.families.progress,
	size = Vector2.new(154, 48),
	--- Rechtsbündig mit FreeDinoController (hudAnchorY, hudAnchorYTouch, hudMarginRight)
	anchorY = 0.27,
	anchorYTouch = 0.19,
	marginRight = 16,
	--- Abstand unter dem GRATIS-Knopf (Pixel)
	gap = 12,
	--- 16.12.2026 (Wunsch des Nutzers): etwas abzuholen = auffälliger, aber KEIN Pop-up.
	--- Knopf wird grün mit "ABHOLEN!", leuchtet (goldener Schein dahinter), wackelt kurz und glänzt alle paar Sekunden.
	claimText = "CLAIM!",
	claimColor = "confirm", -- Theme.buttons
	glowColor = Theme.colors.coins,
	glowGrow = 10,
	wiggleEvery = 3.6,
	wiggleTime = 0.4,
	wiggleAngle = 4,
}

local SeasonPassButtonController = {}

local player = Players.LocalPlayer
local button: any = nil
local hasRewards = false

local function battleOpen(): boolean
	return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true
		or player.PlayerGui:GetAttribute("DinosaurrEggPreview") == true
end

local stopAttention: (() -> ())? = nil

--- Auffällig machen, solange etwas abzuholen ist (count > 0).
local function setAttention(on: boolean)
	if button == nil or on == (stopAttention ~= nil) then
		return
	end
	if not on then
		local stop = stopAttention
		stopAttention = nil
		if stop then
			stop()
		end
		pcall(button.setText, SETTINGS.text)
		pcall(button.setColor, SETTINGS.color)
		return
	end
	pcall(button.setText, SETTINGS.claimText)
	pcall(button.setColor, SETTINGS.claimColor)
	local b: GuiObject = button.button
	local glow = Instance.new("Frame")
	glow.Name = "SeasonPassGlow"
	glow.BackgroundColor3 = SETTINGS.glowColor
	glow.BorderSizePixel = 0
	glow.AnchorPoint = b.AnchorPoint
	glow.ZIndex = math.max(b.ZIndex - 1, 0)
	glow.Active = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = glow
	glow.Parent = b.Parent
	local nextSweep = 0
	local function step(now: number)
		if glow.Parent == nil then
			return
		end
		local grow = SETTINGS.glowGrow + 4 * (math.sin(now * 4) + 1) / 2
		glow.Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset + grow, b.Size.Y.Scale, b.Size.Y.Offset + grow)
		glow.Position = b.Position
		glow.Visible = b.Visible
		glow.BackgroundTransparency = 0.3 + 0.45 * (math.sin(now * 4) + 1) / 2
		local t = now % SETTINGS.wiggleEvery
		b.Rotation = if t < SETTINGS.wiggleTime
			then math.sin(t * math.pi * 8) * SETTINGS.wiggleAngle * (1 - t / SETTINGS.wiggleTime)
			else 0
		if now >= nextSweep then
			nextSweep = now + SETTINGS.wiggleEvery
			if type(button.sweep) == "function" then
				pcall(button.sweep)
			end
		end
	end
	local stopStep: () -> ()
	if UI.fx and type(UI.fx.animate) == "function" then
		stopStep = UI.fx.animate(b, function(now)
			step(now)
		end)
	else
		local conn = game:GetService("RunService").Heartbeat:Connect(function()
			step(os.clock())
		end)
		stopStep = function()
			conn:Disconnect()
		end
	end
	stopAttention = function()
		stopStep()
		b.Rotation = 0
		glow:Destroy()
	end
end

-- Der Knopf und sein Leuchten sind Geschwister des Haupt-HUDs. Das
-- Ergebnisfenster bleibt nach dem Zurücksetzen von InBattle noch offen.
local function refreshVisibility()
	local visible = not battleOpen()
	button.button.Visible = visible
	setAttention(visible and hasRewards)
end

local function updateBadge(count: number)
	hasRewards = count > 0
	pcall(button.setBadge, count)
	setAttention(hasRewards and not battleOpen())
end

local function menu(): any
	local ok, mc = pcall(function()
		return require(script.Parent:WaitForChild("MenuController") :: ModuleScript)
	end)
	return if ok then mc else nil
end

local function freeButton(root: Instance): GuiObject?
	local found = root:FindFirstChild("FreeDinoButton", true)
	return if found and found:IsA("GuiObject") then found else nil
end

--- 16.12.2026 (Wunsch des Nutzers): solange die Tutorial-Tafel (ScreenGui "DinoTutorial", TutorialController/View)
--- sichtbar ist, liegt der Knopf UNTER ihr, sonst verdeckt sie ihn.
local function tutorialPanel(): GuiObject?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local gui = pg and pg:FindFirstChild("DinoTutorial")
	if not (gui and gui:IsA("ScreenGui") and gui.Enabled) then
		return nil
	end
	local tRoot = gui:FindFirstChild("Root")
	local panel = tRoot and tRoot:FindFirstChild("Panel")
	if panel and panel:IsA("GuiObject") and panel.Visible and tRoot:IsA("GuiObject") and tRoot.Visible and panel.AbsoluteSize.Y > 10 then
		return panel
	end
	return nil
end

local function place(root: Frame)
	if button == nil or not button.button.Visible then
		return
	end
	local above = tutorialPanel() or freeButton(root)
	local scale = math.max(UI.getScale(), 0.01)
	local h = root.AbsoluteSize.Y / scale
	local y = h * (if UI.isTouch() then SETTINGS.anchorYTouch else SETTINGS.anchorY)
	if above and above.Visible and above.AbsoluteSize.Y > 0 then
		local bottom = (above.AbsolutePosition.Y + above.AbsoluteSize.Y - root.AbsolutePosition.Y) / scale
		y = bottom + SETTINGS.gap + SETTINGS.size.Y * 0.5
	end
	button.button.Position = UDim2.new(1, -SETTINGS.marginRight, 0, math.round(math.min(y, h - SETTINGS.size.Y * 0.5 - 6)))
end

function SeasonPassButtonController:Start()
	local ok, err = pcall(function()
		local root = UI.screen("hud")
		local iconScale = 0.8
		button = UI.button({
			name = "SeasonPassButton",
			text = SETTINGS.text,
			icon = SETTINGS.icon,
			color = SETTINGS.color,
			size = SETTINGS.size,
			iconScale = iconScale,
			iconRotation = -9,
			textSize = 18,
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -SETTINGS.marginRight, SETTINGS.anchorY, 0),
			parent = root,
			onClick = function()
				if battleOpen() then
					return
				end
				local mc = menu()
				if mc and type(mc.open) == "function" then
					mc.open("SeasonPass")
				end
			end,
		})
		-- Für Ticket und Text getrennt Platz reservieren, auch beim Wechsel auf ABHOLEN!.
		local iconWidth = math.floor((SETTINGS.size.Y - Theme.candy.lipHeight) * iconScale)
		local textWidth = SETTINGS.size.X - 16 - Theme.candy.iconGap - iconWidth
		button.label.AutomaticSize = Enum.AutomaticSize.None
		button.label.Size = UDim2.fromOffset(textWidth, 18)
		button.label.TextScaled = true
		player:GetAttributeChangedSignal("InBattle"):Connect(refreshVisibility)
		player:GetAttributeChangedSignal("BattleViewOpen"):Connect(refreshVisibility)
		player.PlayerGui:GetAttributeChangedSignal("DinosaurrEggPreview"):Connect(refreshVisibility)
		button.button:GetPropertyChangedSignal("Visible"):Connect(function() place(root) end)
		UI.onViewport(function() place(root) end)
		refreshVisibility()
		place(root)
		-- GRATIS-Knopf kommt später (FreeDinoController) und wird unsichtbar, wenn der Dino abgeholt ist
		local watched: Instance? = nil
		local function watch()
			local free = freeButton(root)
			if free and free ~= watched then
				watched = free
				free:GetPropertyChangedSignal("Visible"):Connect(function()
					place(root)
				end)
			end
			place(root)
		end
		root.DescendantAdded:Connect(function(d)
			if d.Name == "FreeDinoButton" then
				task.defer(watch)
			end
		end)
		watch()
		-- Tutorial-Tafel kommt, wächst und geht: regelmässig nachziehen (billig)
		task.spawn(function()
			while button ~= nil do
				task.wait(0.25)
				pcall(place, root)
			end
		end)
		-- roter Punkt wie im Menü "Mehr"
		local mc = menu()
		if mc and type(mc.setBadge) == "function" then
			local original = mc.setBadge
			mc.setBadge = function(id: string, text: string?, ...)
				if id == "SeasonPass" and button then
					local n = tonumber(text) or (if text ~= nil and text ~= "" then 1 else 0)
					updateBadge(n)
				end
				return original(id, text, ...)
			end
		end
	end)
	-- Stand beim Start (das erste "season"-Ereignis kann vor dem Knopf kommen)
	pcall(function()
		local State = require(script.Parent:WaitForChild("MenuController"):WaitForChild("State") :: ModuleScript)
		local function apply(season: any)
			if type(season) ~= "table" or button == nil then
				return
			end
			local claimable = season.claimable or {}
			local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0)
			updateBadge(count)
		end
		apply(State.get("season"))
		State.on("season", apply)
	end)
	if not ok then
		warn(`[SeasonPassButton] Knopf nicht gebaut: {err}`)
	end
end

return SeasonPassButtonController
