--!nonstrict
--[[
	ExtraButtonsController – zwei kleine Knöpfe unter "SAISON-PASS": "Codes" und "Freunde" (20.12.2026, Wunsch des Nutzers).

	Codes     Fenster mit Eingabefeld, Server: CodesService (Remote Codes.Redeem).
	Freunde   öffnet den Einladen-Dialog von Roblox (SocialService:PromptGameInvite). Ist ein Freund im Server, gibt es
	          +10 % Glück (Server: FriendService, Attribut "FriendBonus"); die Zahl am Knopf wird dann grün.
	Solange die Tutorial-Tafel offen ist oder zu wenig Platz ist, sind die Knöpfe weg.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Client = script.Parent.Parent
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local UI = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit"))
local OldKit = require(Client:WaitForChild("UI"):WaitForChild("Kit"))
local Theme = UI.Theme

local SETTINGS = {
	size = 50,
	--- Abstand der Kachel-Mitten und Platz für die Beschriftung unter der Kachel
	step = 78,
	captionRoom = 12,
	marginRight = 16,
	gap = 14,
	--- tiefer als dieser Anteil der Höhe wird am Handy nichts gezeigt (dort liegt die Sprungtaste)
	maxBottomTouch = 0.6,
	bonusIdle = Color3.new(1, 1, 1),
	bonusActive = Color3.fromRGB(136, 255, 120),
}

local TEXTS = {
	codes = "Codes",
	friends = "Freunde",
	bonus = "+10 %",
	title = "Codes",
	intro = "Enter a code and grab your reward!",
	placeholder = "Enter code",
	redeem = "REDEEM",
	hint = "You can find new codes in the game description.",
	success = "CODE REDEEMED!",
	failed = "That didn't work. Try again in a moment.",
	empty = "Enter a code first.",
	cannotInvite = "Inviting doesn't work on this device right now.",
	bonusOn = "You are playing with a friend: luck +10%!",
}

local ExtraButtonsController = {}

local player = Players.LocalPlayer
local codesTile, friendsTile, bonusLabel
local window = nil
local busy = false

local function toast(text, kind)
	pcall(OldKit.toast, text, kind or "info", 5)
end

---------------------------------------------------------------------------
-- Codes
---------------------------------------------------------------------------
local function buildWindow()
	local panel = UI.panel({ name = "Codes", title = TEXTS.title, icon = "codes", family = "amber", size = Vector2.new(480, 330) })
	local body = panel.body
	UI.text({
		Name = "Intro", text = TEXTS.intro, size = 20, TextWrapped = true,
		Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 30),
	}, body)
	local field = UI.new("Frame", {
		Name = "Field", Position = UDim2.fromOffset(24, 48), Size = UDim2.new(1, -48, 0, 54),
		BackgroundColor3 = Theme.colors.field, BackgroundTransparency = 0, corner = Theme.corner.field,
		stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
	}, body)
	local box = UI.new("TextBox", {
		Name = "Box", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), Text = "",
		PlaceholderText = TEXTS.placeholder, PlaceholderColor3 = Theme.colors.textDim, Font = Theme.fonts.title,
		TextSize = 26, TextColor3 = Theme.colors.text, ClearTextOnFocus = false, ZIndex = 2,
	}, field)
	local status = UI.text({
		Name = "Status", text = "", size = 18, TextWrapped = true,
		Position = UDim2.fromOffset(16, 172), Size = UDim2.new(1, -32, 0, 26),
	}, body)
	UI.text({
		Name = "Hint", text = TEXTS.hint, size = 16, color = Theme.colors.textDim, TextWrapped = true,
		Position = UDim2.fromOffset(16, 202), Size = UDim2.new(1, -32, 0, 24),
	}, body)

	local button
	local function redeem()
		if busy then
			return
		end
		local code = string.gsub(box.Text, "%s+", "")
		if code == "" then
			status.Text = TEXTS.empty
			return
		end
		busy = true
		button.setEnabled(false)
		status.Text = ""
		task.spawn(function()
			local ok, result = pcall(function()
				return Net.func("Codes", "Redeem"):InvokeServer(code)
			end)
			busy = false
			button.setEnabled(true)
			if not ok or type(result) ~= "table" then
				status.Text = TEXTS.failed
			elseif result.ok then
				box.Text = ""
				panel.close()
				UI.reward({ title = TEXTS.success, icon = "codes", rewards = result.rewards, text = result.message })
			else
				UI.sound("error")
				status.Text = result.message or TEXTS.failed
			end
		end)
	end
	button = UI.button({
		name = "Redeem", text = TEXTS.redeem, icon = "gift", color = "confirm", size = Vector2.new(230, 52),
		anchor = Vector2.new(0.5, 0), position = UDim2.new(0.5, 0, 0, 114), parent = body, onClick = redeem,
	})
	box.FocusLost:Connect(function(enter)
		if enter then
			redeem()
		end
	end)
	return {
		open = function()
			status.Text = ""
			panel.open()
		end,
	}
end

function ExtraButtonsController.openCodes()
	window = window or buildWindow()
	window.open()
end

---------------------------------------------------------------------------
-- Freunde
---------------------------------------------------------------------------
function ExtraButtonsController.invite()
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and can then
			ok = pcall(function()
				SocialService:PromptGameInvite(player)
			end)
		end
		if not (ok and can) then
			toast(TEXTS.cannotInvite, "info")
		end
	end)
end

local function paintBonus(announce)
	local active = player:GetAttribute("FriendBonus") == true
	bonusLabel.TextColor3 = if active then SETTINGS.bonusActive else SETTINGS.bonusIdle
	if active and announce then
		toast(TEXTS.bonusOn, "success")
	end
end

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------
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

local function place(root)
	local above = root:FindFirstChild("SeasonPassButton", true)
	local visible = above ~= nil and above.Visible and not hidden() and not tutorialOpen()
	if visible then
		local scale = math.max(UI.getScale(), 0.01)
		local height = root.AbsoluteSize.Y / scale
		local top = (above.AbsolutePosition.Y + above.AbsoluteSize.Y - root.AbsolutePosition.Y) / scale + SETTINGS.gap
		local bottom = top + SETTINGS.size + SETTINGS.captionRoom
		visible = bottom <= height * (if UI.isTouch() then SETTINGS.maxBottomTouch else 1) - 4
		local y = math.round(top + SETTINGS.size / 2)
		-- mittig unter dem Saison-Pass-Knopf
		local center = SETTINGS.marginRight + above.AbsoluteSize.X / scale / 2
		codesTile.button.Position = UDim2.new(1, -math.round(center + SETTINGS.step / 2), 0, y)
		friendsTile.button.Position = UDim2.new(1, -math.round(center - SETTINGS.step / 2), 0, y)
	end
	codesTile.button.Visible = visible
	friendsTile.button.Visible = visible
end

function ExtraButtonsController:Start()
	local root = UI.screen("hud")
	local function tile(name, text, icon, color, onClick)
		return UI.roundButton({
			name = name, label = text, icon = icon, color = Theme.families[color] or color, size = SETTINGS.size,
			anchor = Vector2.new(0.5, 0.5), parent = root, onClick = onClick,
		})
	end
	codesTile = tile("CodesButton", TEXTS.codes, "codes", "amber", ExtraButtonsController.openCodes)
	friendsTile = tile("FriendsButton", TEXTS.friends, "friend", "social", ExtraButtonsController.invite)
	bonusLabel = UI.text({
		Name = "Bonus", text = TEXTS.bonus, size = 15, font = "title", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 2), Size = UDim2.fromOffset(60, 18), ZIndex = 12,
	}, friendsTile.button)
	paintBonus(false)
	player:GetAttributeChangedSignal("FriendBonus"):Connect(function()
		paintBonus(true)
	end)
	while root.Parent do
		local ok, err = pcall(place, root)
		if not ok then
			warn(`[ExtraButtons] {err}`)
			return
		end
		task.wait(0.25)
	end
end

return ExtraButtonsController
