--!strict
--[[
	BattleUIController/Results.luau – Ergebnis nach dem Kampf. P2-UI Kampf 09.12.2026: neu im Stil
	"Sonniges Urzeittal" (UIStyle/Kit; Masse Settings.kampf.results, Texte Settings.kampf.texts und
	Settings.texts; Nachbau tools/uiview/neu/screens_kampf.py).

	Kit.panel im Band "battle" (eigene Abdunkelung): Banner SIEG! (grün) / NIEDERLAGE (rot) / ABGEBROCHEN (blau),
	Kopfzeile mit Modus und Zeit, darunter Grund, Belohnungen und Kampfwerte (Perfekt, Gut, Verpasst,
	Geblockt, Schaden).
	16.12.2026 (Wunsch des Nutzers): Belohnungen gestapelt statt Kacheln. Links ein grosser Münz-Stapel (Münzen +
	Trainer-Münzen als EINE Zahl, zählt hoch, Siegesserie darunter), rechts Zeilen nacheinander: Dino-XP,
	Rebirth-Punkte (rewards.luck, Balken "% bis Rebirth" aus MenuController.State "rebirth".progress),
	Saison-Pass-XP (Balken bis zur nächsten Stufe aus MenuController.State "season"), Fossilien. Die Balken lesen
	nur vorhandene Client-Zustände und folgen deren Updates, solange das Fenster offen ist (Server entscheidet). Knöpfe: NOCHMAL (Trainer: WEITER), LOBBY, SCHLIESSEN. Konfetti beim Sieg.

	result = Battle.Ended: { mode, reason, winnerSide, won, duration, message?, trainerId?,
	         rewards = { coins, currency, luck, xpPerDino, seasonXp, countsForLuck, winStreak, trainer?, eggs?, eggId?, repeatWin?, raid?, noReward? },
	         stats = { perfect, good, missed, blocks, specialsTaken, damage } }
	ctx = { onAgain(modeKey), onLobby(), onClose() }
]]

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Look = require(script.Parent:WaitForChild("BattleLook") :: ModuleScript)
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

---------------------------------------------------------------------------
-- 16.12.2026 (Wunsch des Nutzers): gestapelte Belohnungen
---------------------------------------------------------------------------

local SEASON_COLOR = Theme.families.social.top:Lerp(TC.white, 0.42)
local ROW_BACK = TC.panelTop:Lerp(TC.fieldStroke, 0.26)

--- MenuController.State (gemeinsamer Client-Zustand der Menüs) verzögert laden; nur lesen. nil, wenn er fehlt.
local menuStateCache: any = nil
local function menuState(): any
	if menuStateCache == nil then
		menuStateCache = false
		local controllers = script.Parent.Parent
		local menu = controllers and controllers:FindFirstChild("MenuController")
		local module = menu and menu:FindFirstChild("State")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" and type(result.get) == "function" then
				menuStateCache = result
			end
		end
	end
	return if menuStateCache == false then nil else menuStateCache
end

local function stateValue(key: string): any
	local st = menuState()
	if st == nil then
		return nil
	end
	local ok, value = pcall(st.get, key)
	return if ok and type(value) == "table" then value else nil
end

--- Balken Rebirth: { from, to, text } (Anteil 0..1) aus State "rebirth".progress { current, required }. nil ohne Daten.
local function rebirthBar(gained: number): any
	local state = stateValue("rebirth")
	local progress = if state ~= nil and type(state.progress) == "table" then state.progress else nil
	if progress == nil then
		return nil
	end
	local required = tonumber(progress.required) or 0
	local current = tonumber(progress.current) or 0
	if required <= 0 then
		return { from = 1, to = 1 }
	end
	return { from = math.clamp((current - gained) / required, 0, 1), to = math.clamp(current / required, 0, 1) }
end

--- Balken Saison-Pass: Fortschritt in der aktuellen Stufe aus State "season" { tier, tierCount, xpIntoTier, xpForNextTier }.
local function seasonBar(gained: number): any
	local state = stateValue("season")
	if state == nil then
		return nil
	end
	local tier = tonumber(state.tier)
	if tier == nil then
		return nil
	end
	local need = tonumber(state.xpForNextTier) or 0
	local count = tonumber(state.tierCount)
	if need <= 0 or (count ~= nil and tier >= count) then
		return { from = 1, to = 1, tier = tier, max = true }
	end
	local into = tonumber(state.xpIntoTier) or 0
	return { from = math.clamp((into - gained) / need, 0, 1), to = math.clamp(into / need, 0, 1), tier = tier }
end

--- Belohnungen als Modell: { coins, coinLabel, trainerCoins, streak, rows = { { key, icon, family, label, value, color, sub?, check?, gained } } }.
local function rewardModel(result: any): any
	local rewards = if type(result.rewards) == "table" then result.rewards else {}
	local trainer = if type(rewards.trainer) == "table" and rewards.trainer.recorded == true then rewards.trainer else nil
	local trainerCoins = if trainer ~= nil then math.max(tonumber(trainer.coins) or 0, 0) else 0
	local trainerFossils = if trainer ~= nil then math.max(tonumber(trainer.fossils) or 0, 0) else 0
	local coins = math.max(tonumber(rewards.coins) or 0, 0) + trainerCoins
	local fossils = math.max(tonumber(rewards.currency) or 0, 0) + trainerFossils
	-- 13.12.2026: Freundeskampf zeigt den Stärke-Faktor (Server: rewards.friendFactor, Config.Battle.friendCoins)
	local friendFactor = tonumber(rewards.friendFactor)
	-- 21.12.2026: in der Drachenwelt "DRAGON SCALES"
	local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
	-- Raid receipts always credit the dinosaur wallet, even across world changes.
	local raidCoins = result.mode == "BossRaid" and type(rewards.raid) == "table"
	local coinsTitle = string.upper(if raidCoins then KT.coinsTitle else Dragons.coinName(game:GetService("Players").LocalPlayer, KT.coinsTitle))
	local coinLabel = coinsTitle
	if friendFactor ~= nil and friendFactor > 0 then
		coinLabel = string.format("%s ×%s", coinsTitle, (string.gsub(string.format("%.2f", friendFactor), "%.?0+$", "")))
	end
	local rows = {}
	-- 21.12.2026 Weihnachts-Boss: Geschenke (Server: ChristmasBossService)
	local presents = math.max(tonumber(rewards.presents) or 0, 0)
	if presents > 0 then
		table.insert(rows, { key = "presents", icon = "gift", family = "progress", label = "Presents", value = presents, color = TC.accent })
	end
	if result.mode == "BossRaid" then
		-- Only count eggs actually credited. The receipt mirrors this grant.
		local eggs = tonumber(rewards.eggs) or 0
		if eggs > 0 then
			local kind = if rewards.eggId == "Special" then "Special " elseif rewards.eggId == "Coin" then "Coin " else ""
			local label = kind .. (if eggs == 1 then "Egg" else "Eggs")
			table.insert(rows, { key = "eggs", icon = "egg", family = "amber", label = label, value = eggs, color = TC.accent })
		end
	end
	local xp = math.max(tonumber(rewards.xpPerDino) or 0, 0)
	if xp > 0 then
		table.insert(rows, { key = "xp", icon = "xp", family = "amber", label = KT.rowXp, value = xp, color = TC.level, sub = KT.rowXpSub })
	end
	if rewards.countsForLuck == true then
		local luck = math.max(tonumber(rewards.luck) or 0, 0)
		table.insert(rows, { key = "rebirth", icon = "rebirth", family = "collect", barFamily = "green", label = KT.rowRebirth, value = luck, color = TC.luck, check = luck <= 0 })
	end
	local seasonXp = math.max(tonumber(rewards.seasonXp) or 0, 0)
	if seasonXp > 0 then
		table.insert(rows, { key = "season", icon = "season", family = "social", barFamily = "social", label = KT.rowSeason, value = seasonXp, color = SEASON_COLOR })
	end
	if fossils > 0 then
		table.insert(rows, { key = "fossils", icon = "currency", family = "blue", label = KT.rowFossils, value = fossils, color = TC.fossils, sub = if trainerFossils > 0 then KT.rowFossilsTrainer else nil })
	end
	local streak = if result.won == true then math.floor(tonumber(rewards.winStreak) or 0) else 0
	return { coins = coins, coinLabel = coinLabel, raidCoins = raidCoins, trainerCoins = trainerCoins, streak = streak, rows = rows }
end

local function scaledText(opts: { [string]: any }, maxSize: number, parent: Instance): TextLabel
	opts.size = maxSize
	local label = Kit.text(opts, parent)
	label.TextScaled = true
	Kit.new("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 8 }, label)
	return label
end

local function bigNumber(value: number): string
	return if value < 1000000 then Kit.integer(value) else Kit.abbreviate(value)
end

local function easeOut(k: number): number
	return 1 - (1 - k) ^ 3
end

--- 16.12.2026 (Wunsch des Nutzers): Titel der Tafel = Kampfart (SIEG!/NIEDERLAGE steht im Banner darüber).
local function titleFor(modeKey: string, result: any): string
	if modeKey == "Trainer" then
		return if type(result.trainerId) == "string" and string.find(string.lower(result.trainerId), "boss") ~= nil then KT.vsBoss else KT.vsTrainer
	elseif string.find(modeKey, "Friend") ~= nil then
		return KT.vsFriendly
	elseif type(result.eventBoss) == "string" then
		local boss = Config.Battle.getBoss(result.eventBoss)
		return if boss ~= nil then string.upper(boss.displayName) else KT.vsRaid
	elseif string.find(modeKey, "Raid") ~= nil then
		return KT.vsRaid
	end
	return KT.vsRanked
end

--- 16.12.2026 (Wunsch des Nutzers): Belohnungen gestapelt. Inhalt füllt die Resthöhe von `stack` (UIFlexItem).
function Results:buildRewards(result: any, stack: Frame, modeKey: string, compact: boolean)
	local model = rewardModel(result)
	local rows = model.rows
	local gap = if compact then KR.gapCompact else KR.gap
	-- Auf flachen Bildschirmen stehen Fortschritt und Titel nebeneinander.
	local inline = Kit.getViewport().Y < (if #rows > 4 then 620 else 520)
	local content: Frame = Kit.new("Frame", {
		Name = "Rewards",
		Size = UDim2.new(1, 0, 0, 100),
		LayoutOrder = 3,
		ZIndex = 6,
	}, stack)
	Kit.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, content)

	if model.coins <= 0 and #rows == 0 then
		local modeDef = (Config.Battle.modes :: any)[modeKey]
		local side = if inline then 44 else 62
		local empty = Kit.new("Frame", {
			Name = "Empty", AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.82, 0, 0, side + 10),
			BackgroundColor3 = TC.white, BackgroundTransparency = 0,
			gradient = { top = ROW_BACK, bottom = TC.field },
			stroke = { color = TC.outline, thickness = 2 },
			corner = Theme.corner.card, ZIndex = 7,
		}, content)
		Kit.icon("battle", side, empty, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0), Rotation = -10, ZIndex = 8,
		})
		scaledText({
			text = if type(result.rewards) == "table" and result.rewards.pending == true then "Your presents come when the battle is over!"
				elseif modeDef ~= nil and modeDef.rewards == false then T.rewardNoneFriendly else T.rewardNone,
			color = TC.textDim,
			Position = UDim2.new(0, side + 22, 0, 6),
			Size = UDim2.new(1, -side - 36, 1, -12),
			ZIndex = 8,
		}, if compact then 20 else 24, empty)
		return
	end

	local started = os.clock()
	local counters = {} -- { label, target, at, seconds, prefix, big? }
	local bars = {} -- { key, fill, text, from, to, shown, at, gained, row }

	local function appear(frame: GuiObject, delay: number)
		local scale = Kit.new("UIScale", { Name = "Appear", Scale = 0.3 }, frame)
		frame.Visible = false
		task.delay(delay, function()
			if scale.Parent ~= nil then
				frame.Visible = true
				TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end)
	end

	-- Münz-Stapel links
	local heroShare = if #rows == 0 then 1 elseif model.coins <= 0 then 0 else KR.heroShare
	local heroIcon: GuiObject? = nil
	if model.coins > 0 then
		local hero: Frame = Kit.new("Frame", {
			Name = "CoinStack",
			Size = UDim2.new(heroShare, if #rows > 0 then -gap / 2 else 0, 1, 0),
			BackgroundColor3 = TC.white,
			BackgroundTransparency = 0,
			ZIndex = 7,
			corner = Theme.corner.card,
			stroke = { color = TC.outline, thickness = Theme.stroke.card },
			gradient = Theme.families.amber,
		}, content)
		Look.rim(hero, 0.46)
		if #rows == 0 then
			hero.AnchorPoint = Vector2.new(0.5, 0)
			hero.Position = UDim2.fromScale(0.5, 0)
			hero.Size = UDim2.new(KR.heroShare, 0, 1, 0)
		end
		-- Zusatzzeilen unten (Trainer-Bonus, Siegesserie); bei zwei Zeilen rückt alles etwas hoch
		local extras = {}
		if model.trainerCoins > 0 then
			table.insert(extras, string.format(KT.coinsTrainer, Kit.abbreviate(model.trainerCoins)))
		end
		if model.streak > 1 then
			table.insert(extras, "🔥 " .. string.format(KT.coinsStreak, model.streak))
		end
		local lift = if #extras > 1 then 0.08 elseif #extras == 1 then 0.025 else -0.035
		local artY = 0.295 - lift * 0.6
		local rays = Kit.rays(hero, false, 8)
		rays.Position = UDim2.fromScale(0.5, artY)
		rays.SizeConstraint = Enum.SizeConstraint.RelativeYY
		rays.Size = UDim2.fromScale(artY * 2, artY * 2)
		local icon = Kit.icon(if not model.raidCoins and (require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any).isActive(game:GetService("Players").LocalPlayer) then "dragonScales" else "coinStack", 80, hero, {
			Name = "CoinIcon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, artY),
			Size = UDim2.fromScale(0.76, if #extras > 1 then 0.32 else 0.39),
			ZIndex = 9,
		})
		Kit.new("UIAspectRatioConstraint", { AspectRatio = 1 }, icon)
		heroIcon = icon
		local value = scaledText({
			Name = "CoinValue",
			text = "+0",
			font = "number",
			color = TC.white,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.6 - lift),
			Size = UDim2.fromScale(0.92, 0.2),
			ZIndex = 10,
		}, if compact then KR.coinNumberCompact else KR.coinNumber, hero)
		scaledText({
			Name = "CoinLabel",
			text = model.coinLabel,
			font = "title",
			color = TC.white,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.75 - lift),
			Size = UDim2.fromScale(0.9, 0.11),
			ZIndex = 10,
		}, if compact then 16 else 22, hero)
		if #extras > 0 then
			local chip: Frame = Kit.new("Frame", {
				Name = "Extras",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, if compact then -4 else -6),
				Size = UDim2.fromScale(0.91, 0.1 * #extras + 0.015),
				BackgroundColor3 = TC.outline,
				BackgroundTransparency = 0.32,
				ZIndex = 9,
				corner = Theme.corner.field,
			}, hero)
			scaledText({
				text = table.concat(extras, "\n"),
				color = TC.white,
				Size = UDim2.fromScale(0.94, 0.88),
				Position = UDim2.fromScale(0.03, 0.06),
				ZIndex = 10,
			}, if compact then 11 else 15, chip)
		end
		appear(hero, 0.12)
		table.insert(counters, { label = value, target = model.coins, at = 0.3, seconds = KR.countSeconds, prefix = "+", big = true })
	end

	-- Zeilen rechts, nacheinander
	if #rows > 0 then
		local rowGap = if inline then 5 else 8
		local list: Frame = Kit.new("Frame", {
			Name = "Rows",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(1 - heroShare, if heroShare > 0 then -gap / 2 else 0, 1, 0),
			ZIndex = 6,
			list = { dir = "V", gap = rowGap, ha = "Center", va = "Center" },
		}, content)
		local slots = math.max(#rows, KR.minRows)
		local labelSize = if compact then KR.rowLabelCompact else KR.rowLabel
		for index, data in rows do
			local row: Frame = Kit.new("Frame", {
				Name = "Row_" .. data.key,
				Size = UDim2.new(1, 0, 1 / slots, -rowGap * (slots - 1) / slots),
				LayoutOrder = index,
				BackgroundColor3 = ROW_BACK,
				BackgroundTransparency = 0,
				ZIndex = 7,
				corner = if inline then 7 else Theme.corner.card,
				stroke = { color = TC.outline, thickness = Theme.stroke.field },
				list = { dir = "H", gap = if inline then 6 else 10, va = "Center" },
				pad = { l = if inline then 3 else 5, r = if inline then 7 else 12 },
			})
			-- Icon in farbigem Kasten
			local box: Frame = Kit.new("Frame", {
				Name = "IconBox",
				Size = UDim2.new(1, 0, 1, if inline then -5 else -9),
				LayoutOrder = 1,
				BackgroundColor3 = TC.white,
				BackgroundTransparency = 0,
				ZIndex = 8,
				corner = if inline then 5 else Theme.corner.button,
				stroke = { color = TC.outline, thickness = if inline then 1.4 else 2 },
				gradient = (Theme.families :: any)[data.family] or Theme.families.collect,
			}, row)
			Kit.new("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
			Kit.icon(data.icon, 40, box, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.93, 0.93),
				ZIndex = 9,
			})
			-- Name und darunter Balken oder Nebentext
			local middle: Frame = Kit.new("Frame", {
				Name = "Middle",
				Size = UDim2.new(0, 40, 1, if inline then -4 else -7),
				LayoutOrder = 2,
				ZIndex = 8,
			}, row)
			Kit.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, middle)
			local bar: any = nil
			if data.key == "rebirth" then
				bar = rebirthBar(data.value)
			elseif data.key == "season" then
				bar = seasonBar(data.value)
			end
			local hasLower = bar ~= nil or data.sub ~= nil
			local detailPosition = if inline then UDim2.fromScale(0.47, 0.2) else UDim2.fromScale(0, 0.57)
			local detailSize = if inline then UDim2.fromScale(0.53, 0.6) else UDim2.fromScale(1, 0.4)
			scaledText({
				Name = "Label",
				text = data.label,
				font = "title",
				align = "Left",
				Position = UDim2.fromScale(0, if hasLower and not inline then 0 else 0.15),
				Size = UDim2.fromScale(if hasLower and inline then 0.445 else 1, if hasLower and not inline then 0.48 else 0.7),
				ZIndex = 9,
			}, labelSize, middle)
			if bar ~= nil then
				local track: Frame = Kit.new("Frame", {
					Name = "Bar",
					Position = detailPosition,
					Size = detailSize,
					BackgroundColor3 = TC.outline,
					BackgroundTransparency = 0,
					ZIndex = 9,
					corner = Theme.corner.round,
					stroke = { color = TC.outline, thickness = 1.5 },
				}, middle)
				local fill: Frame = Kit.new("Frame", {
					Name = "Fill",
					Size = UDim2.fromScale(bar.from, 1),
					BackgroundColor3 = TC.white,
					BackgroundTransparency = 0,
					ZIndex = 10,
					corner = Theme.corner.round,
					gradient = (Theme.families :: any)[data.barFamily or data.family] or Theme.families.green,
				}, track)
				local barText = scaledText({
					Name = "BarText",
					text = "",
					color = TC.white,
					Size = UDim2.fromScale(1, 0.92),
					Position = UDim2.fromScale(0, 0.04),
					ZIndex = 11,
				}, if compact then 11 else 15, track)
				table.insert(bars, {
					key = data.key,
					fill = fill,
					text = barText,
					from = bar.from,
					to = bar.to,
					shown = bar.from,
					at = 0.45 + index * KR.rowDelay + 0.25,
					gained = data.value,
					tier = bar.tier,
					max = bar.max,
				})
			elseif data.sub ~= nil then
				scaledText({
					Name = "Sub",
					text = data.sub,
					color = TC.textDim,
					align = "Left",
					Position = detailPosition,
					Size = detailSize,
					ZIndex = 9,
				}, if compact then 11 else 15, middle)
			end
			-- Wert rechts
			local value = scaledText({
				Name = "Value",
				text = if data.check then "✔" else "+0",
				font = "number",
				color = data.color,
				align = "Right",
				Size = UDim2.new(if inline then 0.21 else 0.27, 0, 1, if inline then -4 else -10),
				LayoutOrder = 3,
				ZIndex = 9,
			}, if compact then KR.rowValueCompact else KR.rowValue, row)
			if not data.check then
				table.insert(counters, { label = value, target = data.value, at = 0.45 + index * KR.rowDelay + 0.1, seconds = KR.rowCountSeconds, prefix = "+" })
			end
			row.Parent = list
			appear(row, 0.45 + index * KR.rowDelay)
		end
	end

	-- Balken folgen neuen Client-Zuständen (Server schickt Rebirth/Saison oft kurz nach Kampfende)
	local st = menuState()
	if st ~= nil and type(st.on) == "function" and #bars > 0 then
		self.offs = self.offs or {}
		for _, key in { "rebirth", "season" } do
			local ok, off = pcall(st.on, key, function()
				for _, b in bars do
					if b.key == key then
						local fresh = if key == "rebirth" then rebirthBar(b.gained) else seasonBar(b.gained)
						if fresh ~= nil and math.abs(fresh.to - b.to) > 0.001 then
							b.from = b.shown
							b.to = fresh.to
							b.tier = fresh.tier
							b.max = fresh.max
							b.at = math.max(b.at, os.clock() - started)
						end
					end
				end
			end)
			if ok and type(off) == "function" then
				table.insert(self.offs, off)
			end
		end
	end

	-- Hochzählen und Balken
	local popped = false
	Kit.fx.animate(content, function()
		local t = os.clock() - started
		for _, c in counters do
			local k = math.clamp((t - c.at) / c.seconds, 0, 1)
			local n = math.floor(c.target * easeOut(k) + 0.5)
			c.label.Text = c.prefix .. (if c.big then bigNumber(n) else Kit.abbreviate(n))
		end
		if not popped and heroIcon ~= nil and t >= 0.3 + KR.countSeconds then
			popped = true
			Kit.fx.pop(heroIcon, 0.75, 0.35)
		end
		for _, b in bars do
			local k = math.clamp((t - b.at) / 0.7, 0, 1)
			b.shown = b.from + (b.to - b.from) * easeOut(k)
			b.fill.Size = UDim2.fromScale(b.shown, 1)
			b.fill.Visible = b.shown > 0.001
			local pct = math.floor(b.shown * 100 + 0.0001)
			if b.key == "rebirth" then
				b.text.Text = if b.shown >= 0.9999 then KT.rowRebirthReady else string.format(KT.rowRebirthBar, pct)
			elseif b.max then
				b.text.Text = KT.rowSeasonMax
			else
				-- state.tier = erreichte Stufen; der Balken führt zur nächsten
				b.text.Text = string.format(KT.rowSeasonBar, pct, (tonumber(b.tier) or 0) + 1)
			end
		end
	end)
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
	-- 16.12.2026 (Wunsch des Nutzers): Platz für das Banner über dem Fenster. Reicht die Höhe nicht (Handy),
	-- wird die Tafel niedriger und rückt nach unten.
	local bannerH = if compact then KR.bannerHeightCompact else KR.bannerHeight
	local reserve = bannerH + KR.bannerGap
	local viewport = Kit.getViewport()
	local short = viewport.Y < 520
	local subtitle = REASON_TEXT[result.reason] or ""
	if type(result.message) == "string" and result.message ~= "" then
		subtitle = result.message
	end
	local eventBoss = type(result.eventBoss) == "string"
	if eventBoss then
		if type(result.message) ~= "string" and not aborted then
			subtitle = if won then "The whole server won together!" else "He got away. Try again next time!"
		end
	elseif modeKey == "BossRaid" and won and type(result.rewards) == "table" then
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
	local duration = Util.formatTime(tonumber(result.duration) or 0)
	local inHeader = short and subtitle ~= "" and #subtitle <= 23
	local bottomNeed = buttonH * Theme.sizes.footerOverhang + 4
	local summary = rewardModel(result)
	local empty = summary.coins <= 0 and #summary.rows == 0
	local normalHeight = if empty then (if short then 206 else 284) else KR.height
	local panelH = math.min(normalHeight, viewport.Y - reserve - 4 - bottomNeed)
	panelH = math.max(math.floor(panelH), 160)
	local shift = math.max(0, reserve + 4 - (viewport.Y - panelH) / 2)
	if shift > 0 then
		holder.Position = UDim2.fromOffset(2000, 2000 + math.ceil(shift))
	end
	local panel = Kit.panel({
		name = "Result",
		-- 16.12.2026 (Wunsch des Nutzers): SIEG!/NIEDERLAGE steht nur noch im Banner, hier die Kampfart
		title = titleFor(modeKey, result),
		info = if inHeader then `{subtitle} · {duration}` else duration,
		infoIcon = if inHeader then nil else "timer",
		icon = if aborted then "pause" elseif won then "trophy" else "ko", -- 11.12.2026 Bilder aus Config/UiIcons statt Emoji
		family = if aborted then "collect" elseif won then "amber" else "progress",
		size = Vector2.new(KR.width, panelH),
		topSpace = reserve, -- 19.12.2026: Banner über der Tafel beim Hochrücken auf dem Handy einrechnen
		parent = holder,
		onClose = function()
			self.ctx.onClose()
		end,
		-- 21.12.2026: Der Event-Boss kommt nach Zeitplan, darum kein NOCHMAL
		footer = if eventBoss then {
			{ text = KT.lobby, color = "confirm", size = Vector2.new(buttonW, buttonH), onClick = function()
				self.ctx.onLobby()
			end },
		} else {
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
		list = { dir = "V", gap = if short then 6 else 10, ha = "Center", va = "Center" },
	}, body)

	-- Lange Meldungen bekommen eine eigene Zeile. So bleibt auch die Zeit sichtbar.
	if subtitle ~= "" and not inHeader then
		scaledText({
			Name = "Subtitle",
			text = subtitle,
			color = TC.textDim,
			Size = UDim2.new(1, 0, 0, if short then 17 else 23),
			LayoutOrder = 1,
			ZIndex = 6,
		}, if short then 14 else 18, stack)
	end

	-- 16.12.2026 (Wunsch des Nutzers): Belohnungen gestapelt (Münz-Stapel links, Zeilen rechts)
	self:buildRewards(result, stack, modeKey, compact)

	-- Kampfwerte
	local stats = if type(result.stats) == "table" then result.stats else nil
	if stats ~= nil then
		local chips: Frame = Kit.new("Frame", {
			Name = "Stats",
			Size = UDim2.new(1, 0, 0, if short then 24 else 44),
			LayoutOrder = 9,
			BackgroundColor3 = TC.field,
			corner = Theme.corner.field,
			stroke = { color = TC.outline, thickness = 2 },
			ZIndex = 6,
			list = { dir = "H", ha = "Center", va = "Center" },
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
				Size = UDim2.fromScale(1 / #entries, 1),
				LayoutOrder = index,
				ZIndex = 7,
			}, chips)
			if index > 1 then
				Kit.new("Frame", {
					Name = "Divider",
					Position = UDim2.fromScale(0, 0.2),
					Size = UDim2.new(0, 1, 0.6, 0),
					BackgroundColor3 = TC.fieldStroke,
					ZIndex = 8,
				}, chip)
			end
			if not short then
				scaledText({
					Name = "Label",
					text = entry[1],
					color = TC.textDim,
					Position = UDim2.fromOffset(4, 3),
					Size = UDim2.new(1, -8, 0, 15),
					ZIndex = 8,
				}, 14, chip)
			end
			scaledText({
				Name = "Value",
				text = if short then `{entry[1]} {entry[2]}` else entry[2],
				font = "number",
				color = entry[3],
				Position = UDim2.fromOffset(4, if short then 3 else 18),
				Size = UDim2.new(1, -8, 0, if short then 18 else 23),
				ZIndex = 8,
			}, if short then 13 else 21, chip)
		end
	end

	-- 15.12.2026 (Wunsch des Nutzers): grosses, einfaches Banner: SIEG! / NIEDERLAGE / ABGEBROCHEN
	-- 16.12.2026 (Wunsch des Nutzers): sitzt über dem Fenster (nicht mehr über der Titelleiste), kräftiger
	-- Farbverlauf statt grauer Box, weisse Schrift mit Kontur, beim Sieg zwei Sterne.
	local panelFrame = holder:FindFirstChild("Panel_Ergebnis")
	local family = if aborted then Theme.families.collect elseif won then Theme.families.green else Theme.families.progress
	local bannerW = if compact then KR.bannerWidthCompact else KR.bannerWidth
	local banner: Frame = Kit.new("Frame", {
		Name = "ErgebnisBanner",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = if panelFrame ~= nil then UDim2.new(0.5, 0, 0, -KR.bannerGap) else UDim2.new(0.5, 0, 0, bannerH + 8),
		Size = UDim2.fromOffset(bannerW, bannerH),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 70,
		corner = Theme.corner.card,
		stroke = { color = TC.outline, thickness = Theme.stroke.card },
		gradient = family,
	}, panelFrame or holder)
	Look.rim(banner, 0.49)
	Kit.studs(banner, bannerW, bannerH, Theme.studs.headerTransparency, 71, Theme.corner.card)
	scaledText({
		Name = "BannerText",
		text = if aborted then KT.resultAborted elseif won then KT.resultWin else KT.resultLoss,
		font = "title",
		color = TC.white,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, if won then -bannerH else -14, 0.74, 0),
		ZIndex = 72,
		textStroke = if compact then 3 else 4,
	}, if compact then KR.bannerTextCompact else KR.bannerText, banner)
	if won then
		for _, side in { 0, 1 } do
			Kit.icon("star", math.floor(bannerH * 0.9), banner, {
				Name = "Star",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(side, 0.5),
				Rotation = if side == 0 then -14 else 14,
				ZIndex = 73,
			})
		end
	end
	local bannerStart = banner.Position
	banner.Position = bannerStart - UDim2.fromOffset(0, 80)
	TweenService:Create(banner, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = bannerStart }):Play()
	if won then
		local pulse = Kit.new("UIScale", { Name = "Pulse" }, banner)
		Kit.fx.pulse(pulse, "Scale", 1, 1.04, 0.7)
	end

	panel.open()
	if won then
		local layer: Frame = Kit.new("Frame", { Name = "Confetti", Size = UDim2.fromScale(1, 1), ZIndex = 60 }, holder)
		pcall(Util.confetti, layer, 70)
	end
end

function Results:hide()
	-- 16.12.2026 (Wunsch des Nutzers): Abmelden von den Client-Zuständen (Balken)
	local offs = self.offs
	self.offs = nil
	if offs ~= nil then
		for _, off in offs do
			pcall(off)
		end
	end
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
