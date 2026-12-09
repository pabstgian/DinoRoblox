--!strict
--[[
	BattleUIController/Results.luau – Ergebnisbildschirm nach dem Kampf (Agent 26; UI-Stil-Runde 08.12.2026).

	Zeigt die Nachricht "Ended" des Servers an (nichts wird hier berechnet):
	    result = { battleId, mode, reason, winnerSide, yourSide, won, forfeited, duration, message?,
	               victoryAnimation?, rewards = { granted, currency, xpPerDino, seasonXp,
	               countsForLuck, winStreak }, stats = { perfect, good, missed, blocks, blockFails,
	               specialsTaken, damage } }
	Aussehen (Roblox-Stil): Fenster springt auf, grosses "SIEG!" / "NIEDERLAGE" mit dickem Text-Rand ragt oben
	aus dem Fenster, Belohnungen als Kacheln (Icon, grosse Zahl zählt hoch, ein Wort), Kampfwerte als kleine
	Chips (Icon + Zahl), Knöpfe im Kit-Stil, bei Sieg Konfetti.
	Eier statt Packs 09.12.2026: mode "Trainer" (oder Feld trainerId) = Trainer-Kampf. Der Knopf heisst dann "Weiter"
	und öffnet die Kampf-Lobby auf dem Reiter "Trainer" (kein Matchmaking).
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
local ST = Settings.style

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

--- Zahl zählt von 0 bis target hoch (nur Anzeige).
local function countUp(label: TextLabel, target: number, delaySeconds: number)
	local function render(value: number)
		label.Text = string.format(T.rewardPlus, Util.formatNumber(value))
	end
	render(0)
	local value: NumberValue = Util.create("NumberValue", { Value = 0, Parent = label })
	value.Changed:Connect(function(newValue: number)
		render(newValue)
	end)
	Util.tween(value, 0.7, { Value = target }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, delaySeconds)
end

--[[
	Belohnungs-Kachel: grosses Icon, grosse Zahl (FredokaOne, Rand), ein Wort darunter. Springt nach
	`delaySeconds` auf. amount = nil: statt einer Zahl steht `valueText` (z. B. Haken beim Glück).
	size = Kachel-Grösse (bis 4 Kacheln 0.23 breit, bei 5 schmaler, siehe Results:show).
]]
local function rewardTile(
	parent: Instance,
	order: number,
	icon: string,
	amount: number?,
	valueText: string?,
	caption: string,
	color: Color3,
	delaySeconds: number,
	size: UDim2
): Frame
	local tile = Util.panel({
		Name = "Reward" .. order,
		Size = size,
		LayoutOrder = order,
		Visible = false,
		ZIndex = 93,
		Parent = parent,
	}, { color = C.panelDark, corner = ST.corner.l, stroke = ST.stroke.card })
	Util.label(icon, {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.05),
		Size = UDim2.fromScale(0.8, 0.38),
		ZIndex = 94,
		outline = false,
		Parent = tile,
	}, 44)
	local number = Util.label(valueText or "", {
		Name = "Value",
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.43),
		Size = UDim2.fromScale(0.92, 0.32),
		TextColor3 = color,
		ZIndex = 94,
		outline = 3,
		Parent = tile,
	}, TS.rewardNumber)
	Util.label(caption, {
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.76),
		Size = UDim2.fromScale(0.92, 0.18),
		TextColor3 = C.textDim,
		ZIndex = 94,
		outline = 1.5,
		Parent = tile,
	}, TS.small)
	if amount ~= nil then
		countUp(number, amount, delaySeconds + 0.1)
	end
	task.delay(delaySeconds, function()
		if tile.Parent ~= nil then
			tile.Visible = true
			Util.popIn(tile, 0.3, 0.32)
		end
	end)
	return tile
end

--- Kampfwert-Chip: Icon + Zahl oben, ein Wort klein darunter.
local function statChip(parent: Instance, order: number, icon: string, value: string, caption: string, color: Color3)
	local chip = Util.panel({
		Name = "Stat" .. order,
		Size = UDim2.new(0.18, 0, 1, 0),
		LayoutOrder = order,
		ZIndex = 93,
		Parent = parent,
	}, { color = C.panel, corner = ST.corner.m, stroke = ST.stroke.thin })
	Util.label(`{icon} {value}`, {
		Name = "Value",
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.06),
		Size = UDim2.fromScale(0.92, 0.56),
		TextColor3 = color,
		ZIndex = 94,
		outline = 2,
		Parent = chip,
	}, TS.normal + 2)
	Util.label(caption, {
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromScale(0.92, 0.32),
		TextColor3 = C.textDim,
		ZIndex = 94,
		Parent = chip,
	}, 12)
end

function Results:show(result: any)
	self:hide()
	if type(result) ~= "table" then
		return
	end
	-- Eier statt Packs 09.12.2026: Trainer-Kampf (mode "Trainer", evtl. nicht in Config.Battle.modes)
	local isTrainer = result.mode == "Trainer" or type(result.trainerId) == "string"
	local modeKey = if isTrainer then "Trainer" else (Config.Battle.resolveMode(result.mode) or "Ranked1v1")
	local aborted = result.reason == Events.EndReason.Aborted or (result.winnerSide or 0) == 0
	local won = result.won == true
	local titleColor = if aborted then C.textDim elseif won then C.accent else C.bad

	local overlay: TextButton = Util.create("TextButton", {
		Name = "Results",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = C.overlay,
		BackgroundTransparency = 0.35,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 90,
		Parent = self.parent,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	self.overlay = overlay

	local window = Util.panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromScale(0.62, 0.8),
		ZIndex = 91,
		Parent = overlay,
	}, { color = C.window, corner = ST.corner.xl, stroke = ST.stroke.window })
	Util.sizeLimit(window, Vector2.new(300, 330), Vector2.new(580, 500))
	Util.popIn(window)

	-- Grosser Titel, ragt oben aus dem Fenster
	local title = Util.label(if aborted then T.aborted elseif won then T.victory else T.defeat, {
		Name = "Title",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromScale(1, 0.24),
		TextColor3 = titleColor,
		ZIndex = 95,
		outline = ST.bigTextStroke + 0.5,
		Parent = window,
	}, TS.resultTitle)
	local titleScale: UIScale = Util.create("UIScale", { Scale = 0.2, Parent = title })
	Util.tween(titleScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0.1)
	if won and not aborted then
		title.Rotation = -4
		Util.tween(title, 0.6, { Rotation = 0 }, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out, 0.2)
	end

	-- Unterzeile: Modus · Grund · Dauer
	local subtitle = REASON_TEXT[result.reason] or ""
	if type(result.message) == "string" and result.message ~= "" then
		subtitle = result.message
	end
	local duration = tonumber(result.duration) or 0
	Util.label(`{Util.modeName(modeKey)} · {subtitle} · {Util.icon("timer")} {Util.formatTime(duration)}`, {
		Name = "Subtitle",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.13),
		Size = UDim2.fromScale(0.9, 0.07),
		TextColor3 = C.textDim,
		ZIndex = 92,
		outline = 1.5,
		Parent = window,
	}, TS.small + 2)

	-- Belohnungen als Kacheln
	local rewardsRow: Frame = Util.create("Frame", {
		Name = "Rewards",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.22),
		Size = UDim2.fromScale(0.92, 0.34),
		ZIndex = 92,
		Parent = window,
	})
	local tileGap = 8
	Util.list(rewardsRow, Enum.FillDirection.Horizontal, tileGap, Enum.HorizontalAlignment.Center)
	local rewards = if type(result.rewards) == "table" then result.rewards else {}
	local order = 0
	local hasReward = false
	local currency = tonumber(rewards.currency) or 0
	-- Münzen-Wirtschaft 08.12.2026 (BattleService: rewards.coins, rewards.luck = Glück aus dem Sieg)
	local coins = tonumber(rewards.coins) or 0
	local xp = tonumber(rewards.xpPerDino) or 0
	local seasonXp = tonumber(rewards.seasonXp) or 0
	local countsForLuck = rewards.countsForLuck == true
	local luck = if countsForLuck then (tonumber(rewards.luck) or 0) else 0
	-- Kachel-Breite: bis 4 Kacheln wie bisher 0.23, bei 5 Kacheln gleich breit über die ganze Zeile
	local tileCount = (if coins > 0 then 1 else 0)
		+ (if currency > 0 then 1 else 0)
		+ (if xp > 0 then 1 else 0)
		+ (if seasonXp > 0 then 1 else 0)
		+ (if countsForLuck then 1 else 0)
	local share = 1 / math.max(tileCount, 1)
	local tileSize = if share < 0.23
		then UDim2.new(share, -tileGap * (tileCount - 1) / tileCount, 1, 0)
		else UDim2.new(0.23, 0, 1, 0)
	local function nextDelay(): number
		order += 1
		return 0.25 + 0.12 * order
	end
	if coins > 0 then
		local delaySeconds = nextDelay()
		rewardTile(rewardsRow, order, Util.icon("coins"), coins, nil, T.rewardCoinsShort, C.accent, delaySeconds, tileSize)
		hasReward = true
	end
	if currency > 0 then
		local delaySeconds = nextDelay()
		rewardTile(rewardsRow, order, Util.icon("currency"), currency, nil, T.rewardCurrencyShort, C.currency, delaySeconds, tileSize)
		hasReward = true
	end
	if xp > 0 then
		local delaySeconds = nextDelay()
		rewardTile(rewardsRow, order, Util.icon("xp"), xp, nil, T.rewardXpShort, C.warn, delaySeconds, tileSize)
		hasReward = true
	end
	if seasonXp > 0 then
		local delaySeconds = nextDelay()
		rewardTile(rewardsRow, order, Util.icon("season"), seasonXp, nil, T.rewardSeasonShort, C.purple, delaySeconds, tileSize)
		hasReward = true
	end
	if countsForLuck then
		-- Mit Zahl (rewards.luck) "+X", sonst wie bisher der Haken
		local delaySeconds = nextDelay()
		rewardTile(
			rewardsRow,
			order,
			Util.icon("luck"),
			if luck > 0 then luck else nil,
			Util.icon("check"),
			T.rewardLuckShort,
			C.luck,
			delaySeconds,
			tileSize
		)
		hasReward = true
	end
	if not hasReward then
		local modeDef = (Config.Battle.modes :: any)[modeKey]
		local noReward = if modeDef ~= nil and modeDef.rewards == false then T.rewardNoneFriendly else T.rewardNone
		Util.label(noReward, {
			Name = "NoReward",
			Font = Settings.fonts.title,
			Size = UDim2.fromScale(1, 0.5),
			TextColor3 = C.textDim,
			ZIndex = 93,
			Parent = rewardsRow,
		}, TS.heading)
	else
		playSound("reward")
	end

	-- Siegesserie (kleine Pille unter den Kacheln)
	if won and (tonumber(rewards.winStreak) or 0) > 1 then
		local streak = Util.panel({
			Name = "Streak",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.575),
			Size = UDim2.fromScale(0.34, 0.07),
			ZIndex = 93,
			Parent = window,
		}, { color = C.accentDark, corner = "round", stroke = ST.stroke.thin })
		Util.label(`{Util.icon("streak")} {string.format(T.rewardStreakShort, rewards.winStreak)}`, {
			Font = Settings.fonts.title,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.9, 0.86),
			ZIndex = 94,
			outline = 2,
			Parent = streak,
		}, TS.normal)
	end

	-- Kampfwerte als Chips (Icon + Zahl)
	local statsRow: Frame = Util.create("Frame", {
		Name = "Stats",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.665),
		Size = UDim2.fromScale(0.92, 0.14),
		ZIndex = 92,
		Parent = window,
	})
	Util.list(statsRow, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center)
	local stats = if type(result.stats) == "table" then result.stats else {}
	statChip(statsRow, 1, Util.icon("perfect"), tostring(tonumber(stats.perfect) or 0), T.statPerfect, C.ratingPerfect)
	statChip(statsRow, 2, Util.icon("good"), tostring(tonumber(stats.good) or 0), T.statGood, C.ratingGood)
	statChip(statsRow, 3, Util.icon("missed"), tostring(tonumber(stats.missed) or 0), T.statMissed, C.ratingMissed)
	statChip(
		statsRow,
		4,
		Util.icon("block"),
		`{tonumber(stats.blocks) or 0}/{tonumber(stats.specialsTaken) or 0}`,
		T.statBlocks,
		C.text
	)
	statChip(statsRow, 5, Util.icon("damage"), Util.formatNumber(tonumber(stats.damage) or 0), T.statDamage, C.text)

	-- Knöpfe (Kit-Stil über Util.button)
	local buttons: Frame = Util.create("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromScale(0.92, 0.14),
		ZIndex = 92,
		Parent = window,
	})
	Util.list(buttons, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center)
	local canAgain = modeKey ~= "Friendly"
	local count = if canAgain then 3 else 2
	if canAgain then
		Util.button(if modeKey == "Trainer" then T.trainerAgain else T.again, {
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

	-- Sieg: Konfetti ganz vorn (eigene Ebene, nicht aktiv, blockiert keine Klicks)
	if won and not aborted then
		local confettiLayer: Frame = Util.create("Frame", {
			Name = "ConfettiLayer",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 99,
			Parent = overlay,
		})
		Util.confetti(confettiLayer, 70)
	end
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
