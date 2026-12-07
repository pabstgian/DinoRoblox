--!strict
--[[
	BattleUIController/Results.luau – Ergebnisbildschirm nach dem Kampf (Agent 26).

	Zeigt die Nachricht "Ended" des Servers an (nichts wird hier berechnet):
	    result = { battleId, mode, reason, winnerSide, yourSide, won, forfeited, duration, message?,
	               victoryAnimation?, rewards = { granted, currency, xpPerDino, seasonXp,
	               countsForLuck, winStreak }, stats = { perfect, good, missed, blocks, blockFails,
	               specialsTaken, damage } }
	Knöpfe: Nochmal (gleicher Modus, nicht beim Freundeskampf), Kampf-Lobby, Schliessen.
]]

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Events = BattleShared.Events
local Config = Util.Config

local C = Settings.colors
local T = Settings.texts
local TS = Settings.textSize

local Results = {}
Results.__index = Results

--- Sound über den SoundController (verzögert, pcall). Fehlt er oder ist der Platz leer: still.
local function playSound(key: string)
	local controllers = script.Parent and script.Parent.Parent
	local module = controllers and controllers:FindFirstChild("SoundController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, sound = pcall(require, module :: ModuleScript)
		if ok and type(sound) == "table" and type(sound.play) == "function" then
			pcall(sound.play, key)
		end
	end
end

local REASON_TEXT: { [string]: string } = {
	[Events.EndReason.KO] = T.reasonKO,
	[Events.EndReason.Forfeit] = T.reasonForfeit,
	[Events.EndReason.Timeout] = T.reasonTimeout,
	[Events.EndReason.Aborted] = T.reasonAborted,
}

--[[
	ctx = { onAgain(modeKey), onLobby(), onClose() }
]]
function Results.new(parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Results)
	self.ctx = ctx
	self.parent = parent
	self.overlay = nil
	return self
end

local function line(parent: Instance, text: string, color: Color3, order: number, maxText: number?): TextLabel
	local label = Util.label(text, {
		Size = UDim2.fromScale(1, 0.16),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
		LayoutOrder = order,
		TextTransparency = 1,
		Parent = parent,
	}, maxText or TS.normal)
	Util.tween(label, 0.25, { TextTransparency = 0 }, nil, nil, 0.15 * order)
	return label
end

function Results:show(result: any)
	self:hide()
	if type(result) ~= "table" then
		return
	end
	local modeKey = Config.Battle.resolveMode(result.mode) or "Ranked1v1"
	local aborted = result.reason == Events.EndReason.Aborted or (result.winnerSide or 0) == 0
	local won = result.won == true

	local overlay: TextButton = Util.create("TextButton", {
		Name = "Results",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = C.overlay,
		BackgroundTransparency = 0.4,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 90,
		Parent = self.parent,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	self.overlay = overlay
	local window: Frame = Util.create("Frame", {
		BackgroundColor3 = C.window,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.86),
		ZIndex = 91,
		Parent = overlay,
	})
	Util.corner(window, 16)
	Util.stroke(window, if aborted then C.textDim elseif won then C.accent else C.bad, 3)
	Util.sizeLimit(window, Vector2.new(290, 280), Vector2.new(600, 560))
	Util.padding(window, 14)
	local scale: UIScale = Util.create("UIScale", { Scale = 0.7, Parent = window })
	Util.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)

	local title = if aborted then T.resultTitleAborted elseif won then T.resultTitleWin else T.resultTitleLoss
	Util.label(title, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.13),
		TextColor3 = if aborted then C.textDim elseif won then C.accent else C.bad,
		ZIndex = 92,
		Parent = window,
	}, TS.title + 8)
	local subtitle = REASON_TEXT[result.reason] or ""
	if type(result.message) == "string" and result.message ~= "" then
		subtitle = result.message
	end
	local duration = tonumber(result.duration) or 0
	Util.label(`{Util.modeName(modeKey)} · {subtitle} · {T.statDuration} {Util.formatTime(duration)}`, {
		Position = UDim2.fromScale(0, 0.13),
		Size = UDim2.fromScale(1, 0.07),
		TextColor3 = C.textDim,
		ZIndex = 92,
		Parent = window,
	}, TS.small)

	-- Belohnungen
	local rewardsBox: Frame = Util.create("Frame", {
		BackgroundColor3 = C.panel,
		Position = UDim2.fromScale(0, 0.22),
		Size = UDim2.new(0.5, -5, 0.6, 0),
		ZIndex = 92,
		Parent = window,
	})
	Util.corner(rewardsBox, 10)
	Util.padding(rewardsBox, 8)
	Util.list(rewardsBox, Enum.FillDirection.Vertical, 2)
	line(rewardsBox, T.rewardsTitle, C.accent, 0, TS.heading).Font = Settings.fonts.title
	local rewards = if type(result.rewards) == "table" then result.rewards else {}
	local order = 1
	local hasReward = false
	local currency = tonumber(rewards.currency) or 0
	local xp = tonumber(rewards.xpPerDino) or 0
	local seasonXp = tonumber(rewards.seasonXp) or 0
	if currency > 0 then
		line(rewardsBox, string.format(T.rewardCurrency, Util.formatNumber(currency), Config.Economy.currency.displayName), C.warn, order)
		order += 1
		hasReward = true
	end
	if xp > 0 then
		line(rewardsBox, string.format(T.rewardXp, Util.formatNumber(xp)), C.ally, order)
		order += 1
		hasReward = true
	end
	if seasonXp > 0 then
		line(rewardsBox, string.format(T.rewardSeasonXp, Util.formatNumber(seasonXp)), C.super, order)
		order += 1
		hasReward = true
	end
	if rewards.countsForLuck == true then
		line(rewardsBox, T.rewardLuck, C.good, order)
		order += 1
		hasReward = true
	end
	if won and (tonumber(rewards.winStreak) or 0) > 1 then
		line(rewardsBox, string.format(T.rewardStreak, rewards.winStreak), C.accent, order)
		order += 1
	end
	if not hasReward then
		local modeDef = (Config.Battle.modes :: any)[modeKey]
		local noReward = if modeDef ~= nil and modeDef.rewards == false then T.rewardNoneFriendly else T.rewardNone
		line(rewardsBox, noReward, C.textDim, order)
	else
		playSound("reward")
	end

	-- Kampfwerte
	local statsBox: Frame = Util.create("Frame", {
		BackgroundColor3 = C.panel,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0.22),
		Size = UDim2.new(0.5, -5, 0.6, 0),
		ZIndex = 92,
		Parent = window,
	})
	Util.corner(statsBox, 10)
	Util.padding(statsBox, 8)
	Util.list(statsBox, Enum.FillDirection.Vertical, 2)
	line(statsBox, T.statsTitle, C.accent, 0, TS.heading).Font = Settings.fonts.title
	local stats = if type(result.stats) == "table" then result.stats else {}
	line(statsBox, `{T.statPerfect}: {tonumber(stats.perfect) or 0}`, C.ratingPerfect, 1)
	line(statsBox, `{T.statGood}: {tonumber(stats.good) or 0}`, C.ratingGood, 2)
	line(statsBox, `{T.statMissed}: {tonumber(stats.missed) or 0}`, C.ratingMissed, 3)
	line(statsBox, `{T.statBlocks}: {tonumber(stats.blocks) or 0} / {tonumber(stats.specialsTaken) or 0}`, C.text, 4)
	line(statsBox, `{T.statDamage}: {Util.formatNumber(tonumber(stats.damage) or 0)}`, C.text, 5)

	-- Knöpfe
	local buttons: Frame = Util.create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.14),
		ZIndex = 92,
		Parent = window,
	})
	Util.list(buttons, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center)
	local canAgain = modeKey ~= "Friendly"
	local count = if canAgain then 3 else 2
	if canAgain then
		Util.button(T.again, {
			BackgroundColor3 = C.buttonGood,
			Size = UDim2.new(1 / count, -6, 1, 0),
			LayoutOrder = 1,
			ZIndex = 93,
			Parent = buttons,
		}, function()
			self.ctx.onAgain(modeKey)
		end)
	end
	Util.button(T.toLobby, {
		BackgroundColor3 = C.button,
		Size = UDim2.new(1 / count, -6, 1, 0),
		LayoutOrder = 2,
		ZIndex = 93,
		Parent = buttons,
	}, function()
		self.ctx.onLobby()
	end)
	Util.button(T.close, {
		BackgroundColor3 = C.buttonNeutral,
		Size = UDim2.new(1 / count, -6, 1, 0),
		LayoutOrder = 3,
		ZIndex = 93,
		Parent = buttons,
	}, function()
		self.ctx.onClose()
	end)
end

function Results:isVisible(): boolean
	return self.overlay ~= nil
end

function Results:hide()
	if self.overlay ~= nil then
		self.overlay:Destroy()
		self.overlay = nil
	end
end

function Results:destroy()
	self:hide()
end

return Results
