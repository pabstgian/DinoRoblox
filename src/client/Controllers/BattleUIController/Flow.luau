--!strict
--[[
	BattleUIController/Flow.luau – Ladebildschirm "Suche Gegner" und VS-Bildschirm (P2-UI Kampf 09.12.2026).

	Stil "Sonniges Urzeittal" (UIStyle/Kit, Theme), Kit-Band "battle". Masse, Farben und Texte:
	Settings.kampf.search / vs / texts / tips. Nachbau: tools/uiview/neu/screens_kampf.py.

	Flow.search(ctx) -> { show(since), hide(), isVisible(), update(now), destroy() }
	    ctx = { onCancel() }. Tafel "SUCHE GEGNER" mit hüpfendem Dino, Suchzeit, Leiste bis zum Bot-Gegner
	    (Config.Matchmaking.bot.waitSeconds), wechselnden Kampf-Tipps und rotem ABBRECHEN.
	Flow.vs(state, opts) -> { update(now), close(), destroy() }
	    state = Kampfzustand aus init.luau (units, order, you, yourSide, arena, mode, startAt, trainer?).
	    Links die eigene Seite (blau), rechts der Gegner (rot; Boss violett): Avatar, Name, Unterzeile
	    (Trainer 2 · Trias / Boss · Jura / Gegner), Team als drei Kit-Karten. Mitte "VS", oben Modus und Arena,
	    unten Countdown 3-2-1 bis Started.startAt, danach "LOS!" und Ausblenden.
	STUDIO-TEST: Zeit zwischen Started und startAt (Config.Battle.startCountdownSeconds = 3), Kartenbau-Zeit.
]]

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Hud = require(script.Parent:WaitForChild("Hud") :: ModuleScript)

local Theme = Kit.Theme
local TC = Theme.colors
local K = Settings.kampf
local KT = K.texts

local Flow = {}

local function tween(obj: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(obj, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function botWaitSeconds(): number
	local ok, value = pcall(function()
		return Util.Config.Matchmaking.bot.waitSeconds
	end)
	return if ok and type(value) == "number" then value else 25
end

---------------------------------------------------------------------------
-- Ladebildschirm "Suche Gegner"
---------------------------------------------------------------------------

function Flow.search(ctx: any): any
	local compact = Kit.isCompact()
	local S = K.search
	local overlay: TextButton = Kit.new("TextButton", {
		Name = "KampfSuche",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(-2000, -2000),
		Size = UDim2.new(1, 4000, 1, 4000),
		BackgroundColor3 = TC.dim,
		BackgroundTransparency = Theme.anim.dimTransparency,
		Visible = false,
		ZIndex = 10,
		textStroke = false,
	}, Kit.screen("battle"))
	overlay:SetAttribute("AutoClickSound", false)
	local holder: Frame = Kit.new("Frame", {
		Name = "Holder",
		Position = UDim2.fromOffset(2000, 2000),
		Size = UDim2.new(1, -4000, 1, -4000),
		ZIndex = 11,
	}, overlay)
	local panel = Kit.panel({
		name = "Suche",
		title = KT.searchTitle,
		icon = "battle",
		family = "progress",
		size = if compact then Vector2.new(S.widthCompact, S.heightCompact) else Vector2.new(S.width, S.height),
		parent = holder,
		onClose = function()
			ctx.onCancel()
		end,
		footer = {
			{ text = KT.searchCancel, color = "deny", size = Vector2.new(S.cancelWidth, Theme.sizes.buttonHeight), onClick = function()
				ctx.onCancel()
			end },
		},
	})
	local body = panel.body
	local iconSize = if compact then S.iconSizeCompact else S.iconSize
	-- links: hüpfender Dino auf einem Sockel
	local stage: Frame = Kit.new("Frame", {
		Name = "Stage",
		Size = UDim2.new(0, iconSize + 20, 1, 0),
		ZIndex = 5,
	}, body)
	Kit.new("Frame", {
		Name = "Shadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, iconSize * 0.5),
		Size = UDim2.fromOffset(iconSize * 0.8, iconSize * 0.16),
		BackgroundColor3 = TC.outline,
		BackgroundTransparency = 0.55,
		ZIndex = 5,
		corner = Theme.corner.round,
	}, stage)
	local dino = Kit.text({
		Name = "Dino",
		text = "🦖",
		size = iconSize,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(iconSize + 10, iconSize + 10),
		ZIndex = 6,
	}, stage)
	-- rechts: Zeit, Leiste bis zum Bot, Tipp
	local textX = iconSize + 30
	local info: Frame = Kit.new("Frame", {
		Name = "Info",
		Position = UDim2.fromOffset(textX, 0),
		Size = UDim2.new(1, -textX, 1, 0),
		ZIndex = 5,
		list = { dir = "V", gap = if compact then 6 else 10, va = "Center" },
	}, body)
	local timeLabel = Kit.text({
		Name = "Time",
		text = "",
		font = "title",
		size = if compact then 18 else 24,
		align = "Left",
		Size = UDim2.new(1, 0, 0, if compact then 22 else 30),
		LayoutOrder = 1,
		ZIndex = 6,
	}, info)
	local wait = botWaitSeconds()
	local progress = Kit.progress({
		parent = info,
		color = "progress",
		value = 0,
		max = wait,
		text = "",
		layoutOrder = 2,
		size = UDim2.new(1, -6, 0, Theme.sizes.progressHeight),
	})
	local tipBox: Frame = Kit.new("Frame", {
		Name = "Tip",
		Size = UDim2.new(1, -6, 0, if compact then 64 else 96),
		LayoutOrder = 3,
		BackgroundColor3 = TC.field,
		BackgroundTransparency = 0,
		ZIndex = 6,
		corner = Theme.corner.field,
		stroke = { color = TC.fieldStroke, thickness = Theme.stroke.field },
		pad = { l = 10, r = 10, t = 6, b = 6 },
	}, info)
	Kit.text({
		Name = "Label",
		text = "💡 " .. KT.tipLabel,
		font = "title",
		size = if compact then 13 else 16,
		color = TC.accent,
		align = "Left",
		Size = UDim2.new(1, 0, 0, if compact then 16 else 20),
		ZIndex = 7,
	}, tipBox)
	local tipText = Kit.text({
		Name = "Text",
		text = K.tips[1] or "",
		size = if compact then 12 else 15,
		align = "Left",
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Position = UDim2.fromOffset(0, if compact then 18 else 24),
		Size = UDim2.new(1, 0, 1, if compact then -18 else -24),
		ZIndex = 7,
	}, tipBox)

	local since = 0
	local visible = false
	local stopAnim: (() -> ())? = nil
	local handle = {}
	function handle.show(searchSince: number?)
		since = searchSince or since
		if visible then
			return
		end
		visible = true
		overlay.Visible = true
		if panel.isOpen() then
			panel.holder.Visible = true
		else
			panel.open()
		end
		stopAnim = Kit.fx.animate(dino, function(now: number)
			local t = now * 3.2
			dino.Position = UDim2.new(0.5, 0, 0.5, -math.abs(math.sin(t)) * iconSize * 0.22)
			dino.Rotation = math.sin(t * 0.5) * 8
		end)
	end
	function handle.hide()
		if not visible then
			return
		end
		visible = false
		if stopAnim then
			stopAnim()
			stopAnim = nil
		end
		overlay.Visible = false
		-- onClose nicht auslösen (Abbrechen nur über den Knopf): Tafel sofort verstecken, Blur freigeben
		panel.hide()
	end
	function handle.isVisible(): boolean
		return visible
	end
	function handle.update(now: number)
		if not visible then
			return
		end
		local elapsed = math.max(now - since, 0)
		timeLabel.Text = string.format(KT.searchTime, Util.formatTime(elapsed))
		local left = wait - elapsed
		progress.set(math.min(elapsed, wait), wait, if left > 0 then string.format(KT.searchBot, Util.formatTime(left)) else KT.searchBotSoon)
		local tips = K.tips
		if #tips > 0 then
			tipText.Text = tips[math.floor(elapsed / K.search.tipSeconds) % #tips + 1]
		end
	end
	function handle.destroy()
		handle.hide()
		panel.destroy()
		overlay:Destroy()
	end
	return handle
end

---------------------------------------------------------------------------
-- VS-Bildschirm
---------------------------------------------------------------------------

--- Noppen im Hintergrund wie die Kit-Tafeln (leicht, damit die Fläche nicht leer wirkt).
local function studs(stage: Frame)
	if not Theme.studs.enabled then
		return
	end
	local vp = Kit.getViewport()
	local tile = 46
	local box: Frame = Kit.new("Frame", { Name = "Studs", Size = UDim2.fromScale(1, 1), ZIndex = 17 }, stage)
	local cols = math.ceil(vp.X / tile)
	local rows = math.ceil(vp.Y / tile)
	local made = 0
	for r = 0, rows do
		for c = 0, cols do
			if made > 400 then
				return
			end
			Kit.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(c * tile + tile / 2, r * tile + tile / 2),
				Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = TC.white,
				BackgroundTransparency = 0.9,
				ZIndex = 17,
				corner = Theme.corner.round,
			}, box)
			made += 1
		end
	end
end

--- Titel des Kampfes (Modus bzw. Trainer/Boss).
local function vsTitle(state: any): string
	local trainer = state.trainer
	if type(trainer) == "table" then
		return if trainer.kind == "Boss" then KT.vsBoss else KT.vsTrainer
	end
	local mode = Util.Config.Battle.resolveMode(state.mode) or state.mode
	if mode == "Friendly" then
		return KT.vsFriendly
	elseif mode == "BossRaid" then
		return KT.vsRaid
	end
	return KT.vsRanked
end

function Flow.isBossFight(state: any): boolean
	if type(state.trainer) == "table" and state.trainer.kind == "Boss" then
		return true
	end
	for _, unit in state.order do
		if unit.side ~= state.yourSide then
			local dino = unit.dinos[unit.active] or unit.dinos[1]
			if type(dino) == "table" and type(dino.boss) == "table" then
				return true
			end
		end
	end
	return false
end

function Flow.vs(state: any, opts: { [string]: any }?): any
	local compact = Kit.isCompact()
	local V = K.vs
	local function pick(pc: number, small: number): number
		return if compact then small else pc
	end
	local boss = Flow.isBossFight(state)
	local root: Frame = Kit.new("Frame", {
		Name = "KampfVs",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 15,
	}, Kit.screen("battle"))
	-- Streifen über der Roblox-Leiste (liegt ausserhalb des Kit-Bereichs), blendet mit aus
	local cover: Frame = Kit.new("Frame", {
		Name = "Cover",
		Position = UDim2.fromOffset(0, -120),
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = TC.dim,
		BackgroundTransparency = 0,
		ZIndex = 15,
	}, root)
	local canvas: CanvasGroup = Kit.new("CanvasGroup", {
		Name = "Canvas",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 15,
	}, root)
	local stage = canvas

	-- Hälften (über den Rand hinaus, damit die schräge Naht nirgends Lücken lässt)
	local enemyTop = if boss then V.boss else V.enemy
	local enemyBottom = if boss then V.bossDark else V.enemyDark
	-- Streifen links und rechts neben dem Kit-Bereich (Handy: Safe-Area der Kamera-Aussparung), blenden mit aus
	local sideCovers: { Frame } = {}
	for _, spec in { { x = 0, dx = -120, top = V.ally, bottom = V.allyDark }, { x = 1, dx = 0, top = enemyTop, bottom = enemyBottom } } do
		table.insert(sideCovers, Kit.new("Frame", {
			Name = "SideCover",
			Position = UDim2.new(spec.x, spec.dx, 0, -120),
			Size = UDim2.new(0, 120, 1, 240),
			BackgroundColor3 = TC.white,
			BackgroundTransparency = 0,
			ZIndex = 15,
			gradient = { top = spec.top, bottom = spec.bottom },
		}, root))
	end
	local function half(name: string, x: number, top: Color3, bottom: Color3, rotation: number)
		Kit.new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.5),
			Size = UDim2.fromScale(0.75, 1.8),
			Rotation = rotation,
			BackgroundColor3 = TC.white,
			BackgroundTransparency = 0,
			ZIndex = 16,
			gradient = { top = top, bottom = bottom },
		}, canvas)
	end
	half("Ally", 0.12, V.ally, V.allyDark, 10)
	half("Enemy", 0.88, enemyTop, enemyBottom, 10)
	-- Naht: heller Blitz-Streifen
	Kit.new("Frame", {
		Name = "Seam",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 14, 1.8, 0),
		Rotation = 10,
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 17,
		stroke = { color = TC.outline, thickness = 4 },
	}, canvas)
	studs(stage)

	-- oben: Modus und Arena
	Kit.text({
		Name = "Mode",
		text = vsTitle(state),
		font = "title",
		size = pick(40, 26),
		color = if boss then TC.accent else TC.white,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, pick(18, 6)),
		Size = UDim2.fromOffset(700, pick(48, 30)),
		ZIndex = 20,
		textStroke = 4,
	}, stage)
	Kit.text({
		Name = "Arena",
		text = "🏟️ " .. string.format(KT.vsArena, Util.arenaName(state.arena)),
		font = "number",
		size = pick(20, 14),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, pick(68, 36)),
		Size = UDim2.fromOffset(500, pick(26, 18)),
		ZIndex = 20,
	}, stage)

	-- Seiten
	local ownUnit = state.units[state.you]
	local enemyUnit: any = nil
	for _, unit in state.order do
		if unit.side ~= state.yourSide and enemyUnit == nil then
			enemyUnit = unit
		end
	end
	local function side(unit: any, mirrored: boolean)
		if unit == nil then
			return
		end
		local column: Frame = Kit.new("Frame", {
			Name = if mirrored then "EnemySide" else "OwnSide",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(if mirrored then 0.75 else 0.25, if compact then 0.56 else 0.53),
			Size = UDim2.new(0.46, 0, 0, pick(420, 250)),
			ZIndex = 20,
			list = { dir = "V", gap = pick(8, 4), ha = "Center", va = "Center" },
		}, stage)
		local avatarSize = pick(V.avatarSize, V.avatarSizeCompact)
		local avatar = Hud.avatar(column, unit, avatarSize, { LayoutOrder = 1, ZIndex = 21 })
		local ring = avatar:FindFirstChildOfClass("UIStroke")
		if ring ~= nil then
			ring.Thickness = pick(6, 4)
			ring.Color = TC.white
		end
		local name = if unit.isYou then game:GetService("Players").LocalPlayer.DisplayName else tostring(unit.name or "?")
		Kit.text({
			Name = "Name",
			text = name,
			font = "title",
			size = pick(34, 20),
			Size = UDim2.new(1, 0, 0, pick(40, 22)),
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 2,
			ZIndex = 21,
			textStroke = 3,
		}, column)
		local sub = Hud.subtitleOf(state, unit)
		Kit.text({
			Name = "Sub",
			text = sub,
			font = "number",
			size = pick(18, 12),
			color = if mirrored and boss then TC.accent else TC.textDim,
			Size = UDim2.new(1, 0, 0, pick(22, 14)),
			LayoutOrder = 3,
			ZIndex = 21,
		}, column)
		local team: Frame = Kit.new("Frame", {
			Name = "Team",
			Size = UDim2.new(1, 0, 0, pick(V.cardHeight, V.cardHeightCompact) + 4),
			LayoutOrder = 4,
			ZIndex = 21,
			list = { dir = "H", gap = pick(10, 5), ha = "Center", va = "Center" },
		}, column)
		for index, dino in unit.dinos do
			if index > 3 then
				break
			end
			Kit.card({
				parent = team,
				layoutOrder = index,
				size = Vector2.new(pick(V.cardWidth, V.cardWidthCompact), pick(V.cardHeight, V.cardHeightCompact)),
				item = {
					uid = tostring(index),
					dinoId = dino.id,
					name = Util.dinoName(dino.id),
					rarity = dino.rarity,
					variant = dino.variant,
					level = dino.level,
				},
			})
		end
		-- Hereinrutschen von der Seite
		column.Position = UDim2.fromScale(if mirrored then 1.25 else -0.25, column.Position.Y.Scale)
		tween(column, 0.45, { Position = UDim2.fromScale(if mirrored then 0.75 else 0.25, if compact then 0.56 else 0.53) }, Enum.EasingStyle.Back)
	end
	side(ownUnit, false)
	side(enemyUnit, true)

	-- Mitte: VS
	local vs = Kit.text({
		Name = "VS",
		text = KT.vs,
		font = "title",
		size = pick(V.vsSize, V.vsSizeCompact),
		color = TC.accent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(pick(V.vsSize, V.vsSizeCompact) * 2, pick(V.vsSize, V.vsSizeCompact) * 1.3),
		Rotation = -8,
		ZIndex = 25,
		textStroke = pick(8, 5),
	}, stage)
	local vsScale = Kit.new("UIScale", { Scale = 3 }, vs)
	tween(vsScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)

	-- unten: Countdown in einer runden Marke
	local cdSize = pick(V.countdownSize, V.countdownSizeCompact)
	local badge: Frame = Kit.new("Frame", {
		Name = "Countdown",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -pick(18, 8)),
		Size = UDim2.fromOffset(cdSize, cdSize),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 25,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = Theme.stroke.panel },
		gradient = Theme.buttons.amber,
	}, stage)
	local number = Kit.text({
		Name = "Number",
		text = "3",
		font = "title",
		size = math.floor(cdSize * 0.62),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 26,
		textStroke = 4,
	}, badge)
	local numberScale = Kit.new("UIScale", {}, badge)
	local ready = Kit.text({
		Name = "Ready",
		text = KT.vsReady,
		font = "title",
		size = pick(20, 14),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -6),
		Size = UDim2.fromOffset(400, pick(24, 16)),
		ZIndex = 26,
	}, badge)
	local _ = ready

	local handle = {}
	local lastShown = -1
	local closing = false
	function handle.update(now: number)
		if closing then
			return
		end
		local left = state.startAt - now
		if left > 0 then
			local shown = math.ceil(left)
			if shown ~= lastShown then
				lastShown = shown
				number.Text = tostring(shown)
				numberScale.Scale = 1.5
				tween(numberScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		elseif lastShown ~= 0 then
			lastShown = 0
			number.Text = KT.vsGo
			number.TextSize = math.floor(cdSize * 0.36)
			numberScale.Scale = 1.5
			tween(numberScale, 0.25, { Scale = 1.1 }, Enum.EasingStyle.Back)
		end
		if left < -K.vs.holdAfterStart then
			handle.close()
		end
	end
	function handle.close()
		if closing then
			return
		end
		closing = true
		tween(canvas, 0.35, { GroupTransparency = 1 })
		tween(cover, 0.35, { BackgroundTransparency = 1 })
		for _, frame in sideCovers do
			tween(frame, 0.35, { BackgroundTransparency = 1 })
		end
		task.delay(0.4, function()
			root:Destroy()
		end)
		if opts ~= nil and type(opts.onClosed) == "function" then
			opts.onClosed()
		end
	end
	function handle.destroy()
		closing = true
		root:Destroy()
	end
	return handle
end

return Flow
