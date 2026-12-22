--!nonstrict
--[[
	ExtraButtonsController – Kacheln "Codes" und "Friends" rechts im HUD (20.12.2026, Wunsch des Nutzers; seit 22.12.2026
	gleiche Kacheln wie links, UIStyle/HudTile; Platz und Sichtbarkeit regelt HudTile.dock).

	Codes     Fenster mit Eingabefeld, Server: CodesService (Remote Codes.Redeem).
	Freunde   öffnet den Einladen-Dialog von Roblox (SocialService:PromptGameInvite). Ist ein Freund im Server, gibt es
	          +10 % Glück (Server: FriendService, Attribut "FriendBonus"); die Zahl am Knopf wird dann grün.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Client = script.Parent.Parent
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local UI = require(Client:WaitForChild("UIStyle"):WaitForChild("Kit"))
local HudTile = require(Client.UIStyle:WaitForChild("HudTile"))
local OldKit = require(Client:WaitForChild("UI"):WaitForChild("Kit"))
local Theme = UI.Theme

local SETTINGS = {
	bonusIdle = Color3.new(1, 1, 1),
	bonusActive = Color3.fromRGB(136, 255, 120),
}

local TEXTS = {
	codes = "Codes",
	friends = "Friends",
	bonus = "+10%",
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
local bonusLabel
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
function ExtraButtonsController:Start()
	local dock = HudTile.dock(UI.screen("hud"))
	local function tile(id, place, text, icon, color, onClick)
		local made = HudTile.new(dock.frame, { name = id .. "Button", label = text, icon = icon, color = color }, dock.metrics, nil, onClick)
		dock.add(id, place, made)
		dock.show(id, true)
		return made
	end
	tile("Codes", 3, TEXTS.codes, "codes", "amber", ExtraButtonsController.openCodes)
	local friends = tile("Friends", 4, TEXTS.friends, "friend", "social", ExtraButtonsController.invite)
	bonusLabel = HudTile.note(friends, TEXTS.bonus)
	paintBonus(false)
	player:GetAttributeChangedSignal("FriendBonus"):Connect(function()
		paintBonus(true)
	end)
end

return ExtraButtonsController
