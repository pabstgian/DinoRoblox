--!strict
--[[
	BattleUIController/Results.luau – Ergebnis nach dem Kampf. P2-UI Kampf 09.12.2026: neu im Stil
	"Sonniges Urzeittal" (UIStyle/Kit; Masse Settings.kampf.results, Texte Settings.kampf.texts und
	Settings.texts; Nachbau tools/uiview/neu/screens_kampf.py).

	Kit.panel im Band "battle" (eigene Abdunkelung): Titel SIEG! (grün) / NIEDERLAGE (rot) / ABGEBROCHEN (blau),
	Unterzeile Modus · Grund · Dauer, BELOHNUNGEN als Kacheln, die hochzählen (Münzen, Fossilien, XP pro Dino,
	Pass-XP, Glück, Serie; Trainer-Bonus aus rewards.trainer), darunter die Kampfwerte (Perfekt, Gut, Verpasst,
	Geblockt, Schaden). Knöpfe: NOCHMAL (Trainer: WEITER), LOBBY, SCHLIESSEN. Konfetti beim Sieg.

	result = Battle.Ended: { mode, reason, winnerSide, won, duration, message?, trainerId?,
	         rewards = { coins, currency, luck, xpPerDino, seasonXp, countsForLuck, winStreak, trainer? },
	         stats = { perfect, good, missed, blocks, specialsTaken, damage } }
	ctx = { onAgain(modeKey), onLobby(), onClose() }
]]

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Events = BattleShared.Events
local Config = Util.Config

local Theme = Kit.Theme
local TC = Theme.colors
local T = Settings.texts
local K = Settings.kampf
local KR = K.results
local KT = K.texts

local REASON_TEXT: { [number]: string } = {
	[Events.EndReason.KO] = T.reasonKO,
	[Events.EndReason.Forfeit] = T.reasonForfeit,
	[Events.EndReason.Timeout] = T.reasonTimeout,
	[Events.EndReason.Aborted] = T.reasonAborted,
}

local Results = {}
Results.__index = Results

function Results.new(_parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Results)
	self.ctx = ctx
	self.overlay = nil :: TextButton?
	return self
end

--- Kacheln: { icon, value (Zahl), text (Beschriftung), color, prefix? }.
local function rewardTiles(result: any): { any }
	local rewards = if type(result.rewards) == "table" then result.rewards else {}
	local tiles = {}
	local function add(icon: string, value: number, label: string, color: Color3, prefix: string?)
		if value > 0 then
			table.insert(tiles, { icon = icon, value = value, text = label, color = color, prefix = prefix or "+" })
		end
	end
	-- Trainer-Bonus zuerst (beim Trainer-Kampf die Hauptbelohnung; es passen 5 Kacheln, am Handy 6)
	local trainer = rewards.trainer
	if type(trainer) == "table" and trainer.recorded == true then
		add("coins", tonumber(trainer.coins) or 0, KT.trainerBonus, TC.coins)
		add("currency", tonumber(trainer.fossils) or 0, KT.trainerBonus, TC.fossils)
	end
	-- 13.12.2026: Freundeskampf zeigt den Stärke-Faktor (Server: rewards.friendFactor, Config.Battle.friendCoins)
	local friendFactor = tonumber(rewards.friendFactor)
	local coinLabel = T.rewardCoinsShort
	if friendFactor ~= nil and friendFactor > 0 then
		coinLabel = string.format("%s ×%s", T.rewardCoinsShort, (string.gsub(string.format("%.2f", friendFactor), "%.?0+$", "")))
	end
	add("coins", tonumber(rewards.coins) or 0, coinLabel, TC.coins)
	if result.mode == "BossRaid" then
		-- Use the credited count, including a zero if the server converted
		-- eggs to coins. The nested raid receipt describes the same grant.
		local eggs = tonumber(rewards.eggs) or 0
		local kind = if rewards.eggId == "Special" then "Special " elseif rewards.eggId == "Coin" then "Coin " else ""
		add("egg", eggs, kind .. (if eggs == 1 then "Egg" else "Eggs"), TC.accent)
	end
	add("currency", tonumber(rewards.currency) or 0, T.rewardCurrencyShort, TC.fossils)
	add("⭐", tonumber(rewards.xpPerDino) or 0, T.rewardXpShort, TC.level)
	add("season", tonumber(rewards.seasonXp) or 0, T.rewardSeasonShort, TC.accent)
	if rewards.countsForLuck == true then
		local luck = tonumber(rewards.luck) or 0
		table.insert(tiles, { icon = "rebirth", value = luck, text = T.rewardLuckShort, color = TC.luck, prefix = "+", check = luck <= 0 })
	end
	if result.won == true and (tonumber(rewards.winStreak) or 0) > 1 then
		table.insert(tiles, { icon = "🔥", value = tonumber(rewards.winStreak) or 0, text = (string.gsub(T.rewardStreakShort, "%s*%%d", "")), color = TC.damage, prefix = "×" })
	end
	return tiles
end

function Results:show(result: any)
	if type(result) ~= "table" then
		return
	end
	self:hide()
	local compact = Kit.isCompact()
	local isTrainer = result.mode == "Trainer" or type(result.trainerId) == "string"
	local modeKey = if isTrainer then "Trainer" else (Config.Battle.resolveMode(result.mode) or "Ranked1v1")
	local aborted = result.reason == Events.EndReason.Aborted or (result.winnerSide or 0) == 0
	local won = result.won == true and not aborted

	local overlay: TextButton = Kit.new("TextButton", {
		Name = "KampfErgebnis",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(-2000, -2000),
		Size = UDim2.new(1, 4000, 1, 4000),
		BackgroundColor3 = TC.dim,
		BackgroundTransparency = Theme.anim.dimTransparency,
		ZIndex = 50,
		textStroke = false,
	}, Kit.screen("battle"))
	overlay:SetAttribute("AutoClickSound", false)
	self.overlay = overlay
	local holder: Frame = Kit.new("Frame", {
		Name = "Holder",
		Position = UDim2.fromOffset(2000, 2000),
		Size = UDim2.new(1, -4000, 1, -4000),
		ZIndex = 51,
	}, overlay)

	local buttonH = Theme.sizes.buttonHeight
	local buttonW = if compact then 150 else 180
	local panel = Kit.panel({
		name = "Ergebnis",
		title = if aborted then KT.resultAborted elseif won then KT.resultWin else KT.resultLoss,
		icon = if aborted then "pause" elseif won then "trophy" else "ko", -- 11.12.2026 Bilder aus Config/UiIcons statt Emoji
		family = if aborted then "collect" elseif won then "social" else "progress",
		size = Vector2.new(KR.width, KR.height),
		parent = holder,
		onClose = function()
			self.ctx.onClose()
		end,
		footer = {
			-- 12.12.2026 (Wunsch des Nutzers): LOBBY links, WEITER rechts
			{ text = KT.lobby, color = "info", size = Vector2.new(buttonW - 20, buttonH), onClick = function()
				self.ctx.onLobby()
			end },
			{ text = if isTrainer then KT.next else KT.again, color = "confirm", size = Vector2.new(buttonW, buttonH), onClick = function()
				self.ctx.onAgain(modeKey)
			end },
		},
	})
	self.panel = panel
	local body = panel.body
	local stack: Frame = Kit.new("Frame", {
		Name = "Stack",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		list = { dir = "V", gap = if compact then 4 else 10, ha = "Center", va = "Center" },
	}, body)

	-- Unterzeile: Meldung bzw. Grund · Dauer
	local subtitle = REASON_TEXT[result.reason] or ""
	if type(result.message) == "string" and result.message ~= "" then
		subtitle = result.message
	end
	if modeKey == "BossRaid" and won and type(result.rewards) == "table" then
		local rewards = result.rewards
		local receipt = rewards.raid
		local issue = if type(receipt) == "table" then receipt.error or rewards.noReward else rewards.noReward
		if issue == "dailyLimit" or issue == "limitRaid" then
			subtitle = "Daily reward limit reached"
		elseif issue == "eggQueue" then
			subtitle = "Egg delivery unconfirmed"
		elseif issue == "duplicate" then
			subtitle = "Rewards already credited"
		elseif issue then
			subtitle = "Rewards unavailable"
		elseif rewards.repeatWin ~= nil then
			subtitle = if rewards.repeatWin then "Repeat win" else "First win today"
		end
	end
	Kit.text({
		Name = "Subtitle",
		text = `{Util.modeName(modeKey)} · {subtitle} · ⏱ {Util.formatTime(tonumber(result.duration) or 0)}`,
		size = if compact then 13 else 17,
		color = TC.textDim,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, if compact then 18 else 26),
		LayoutOrder = 1,
		ZIndex = 6,
	}, stack)

	Kit.text({
		Name = "RewardsTitle",
		text = KT.rewards,
		font = "title",
		size = if compact then 15 else 22,
		color = TC.accent,
		Size = UDim2.new(1, 0, 0, if compact then 18 else 28),
		LayoutOrder = 2,
		ZIndex = 6,
	}, stack)
	local tiles = rewardTiles(result)
	-- Six actual raid awards fit in the existing compact row, including luck.
	local compactRow = compact or (modeKey == "BossRaid" and #tiles > 5)
	local tileW = if compactRow then KR.tileWidthCompact else KR.tileWidth
	local tileH = if compact then KR.tileHeightCompact else KR.tileHeight
	local row: Frame = Kit.new("Frame", {
		Name = "Rewards",
		Size = UDim2.new(1, 0, 0, tileH + 4),
		LayoutOrder = 3,
		ZIndex = 6,
		list = { dir = "H", gap = if compactRow then 6 else 10, ha = "Center", va = "Center" },
	}, stack)
	if #tiles == 0 then
		local modeDef = (Config.Battle.modes :: any)[modeKey]
		Kit.text({
			text = if modeDef ~= nil and modeDef.rewards == false then T.rewardNoneFriendly else T.rewardNone,
			size = if compact then 15 else 19,
			color = TC.textDim,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 7,
		}, row)
	end
	local counters = {}
	for index, tile in tiles do
		if index > (if compactRow then 6 else 5) then
			break
		end
		local frame: Frame = Kit.new("Frame", {
			Name = "Tile",
			Size = UDim2.fromOffset(tileW, tileH),
			LayoutOrder = index,
			BackgroundColor3 = TC.field,
			BackgroundTransparency = 0,
			ZIndex = 7,
			corner = Theme.corner.card,
			stroke = { color = TC.outline, thickness = Theme.stroke.card },
		}, row)
		Kit.icon(tile.icon, math.floor(tileH * 0.36), frame, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 4),
			ZIndex = 8,
		})
		local value = Kit.text({
			Name = "Value",
			text = if tile.check then "✔" else tile.prefix .. "0",
			font = "number",
			size = if compact then 18 else 24,
			color = tile.color,
			Position = UDim2.fromScale(0, 0.44),
			Size = UDim2.new(1, 0, 0.3, 0),
			ZIndex = 8,
		}, frame)
		Kit.text({
			Name = "Label",
			text = tile.text,
			size = if compactRow then 10 else 13,
			color = TC.textDim,
			Position = UDim2.fromScale(0, 0.74),
			Size = UDim2.new(1, 0, 0.22, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 8,
		}, frame)
		if not tile.check then
			table.insert(counters, { label = value, target = tile.value, prefix = tile.prefix })
		end
		local scale = Kit.new("UIScale", { Scale = 0.2 }, frame)
		task.delay(0.15 + index * 0.08, function()
			if scale.Parent ~= nil then
				TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end)
	end
	-- Hochzählen
	local started = os.clock()
	local stop: () -> () = function() end
	stop = Kit.fx.animate(row, function()
		local k = math.clamp((os.clock() - started - 0.3) / 1.1, 0, 1)
		local eased = 1 - (1 - k) ^ 3
		for _, counter in counters do
			counter.label.Text = counter.prefix .. Kit.abbreviate(math.floor(counter.target * eased + 0.5))
		end
		if k >= 1 then
			stop()
		end
	end)

	-- Kampfwerte
	local stats = if type(result.stats) == "table" then result.stats else nil
	if stats ~= nil then
		local chips: Frame = Kit.new("Frame", {
			Name = "Stats",
			Size = UDim2.new(1, 0, 0, if compact then 26 else 34),
			LayoutOrder = 4,
			ZIndex = 6,
			list = { dir = "H", gap = 6, ha = "Center", va = "Center" },
		}, stack)
		local entries = {
			{ T.statPerfect, tostring(tonumber(stats.perfect) or 0), K.bubble.perfect },
			{ T.statGood, tostring(tonumber(stats.good) or 0), K.bubble.good },
			{ T.statMissed, tostring(tonumber(stats.missed) or 0), K.bubble.missed },
			{ T.statBlocks, `{tonumber(stats.blocks) or 0}/{tonumber(stats.specialsTaken) or 0}`, TC.textDim },
			{ T.statDamage, Kit.abbreviate(tonumber(stats.damage) or 0), TC.damage },
		}
		for index, entry in entries do
			local chip: Frame = Kit.new("Frame", {
				Size = UDim2.fromOffset(0, if compact then 24 else 30),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = index,
				BackgroundColor3 = TC.field,
				BackgroundTransparency = 0,
				ZIndex = 7,
				corner = Theme.corner.round,
				stroke = { color = TC.outline, thickness = 2 },
				pad = { l = 10, r = 10 },
			}, chips)
			Kit.text({
				text = `{entry[1]} {entry[2]}`,
				font = "number",
				size = if compact then 11 else 14,
				color = entry[3],
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				ZIndex = 8,
			}, chip)
		end
	end

	panel.open()
	if won then
		local layer: Frame = Kit.new("Frame", { Name = "Confetti", Size = UDim2.fromScale(1, 1), ZIndex = 60 }, holder)
		pcall(Util.confetti, layer, 70)
	end
end

function Results:hide()
	local panel = self.panel
	if panel ~= nil and panel.isOpen() then
		panel.hide()
	end
	local overlay = self.overlay
	if overlay ~= nil then
		self.overlay = nil
		overlay:Destroy()
	end
end

function Results:destroy()
	self:hide()
end

return Results
