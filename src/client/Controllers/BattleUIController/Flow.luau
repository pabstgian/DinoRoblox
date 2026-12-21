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
	    Beide Teams als 3D-Gruppenbild vor der Kulisse des Kampf-Zeitalters.
	    opts = { arena, age, onClosed }. Der Server gibt den Countdown vor.
]]

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Hud = require(script.Parent:WaitForChild("Hud") :: ModuleScript)

local Base = require(script.Parent.Parent.Parent.UIStyle.Kit.Base)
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
		name = "Search",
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

local TeamPortrait = require(script.Parent.TeamPortrait)
local landscape = require(script.Parent.VersusLandscape)
local center = Vector2.new(.5, .5)
local pos = UDim2.fromScale
local ink = Color3.fromHex("100D23")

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

local function buildVs(root: ScreenGui, state: any, opts: { [string]: any }?): any
	local V = K.vs
	local boss = Flow.isBossFight(state)
	local age = (opts and opts.age) or (state.trainer and state.trainer.age) or "Trias"
	local player = game:GetService("Players").LocalPlayer
	local canvas: CanvasGroup = Kit.new("CanvasGroup", {
		Name = "Canvas", Size = pos(1,1), BackgroundColor3 = ink,
	}, root)
	local size = canvas.AbsoluteSize
	local scale = math.clamp(math.min(size.Y / 800, size.X / 1200), .32, 1.75)
	local function px(n: number): number
		return math.max(1, math.round(n * scale))
	end
	local enemyColor = if boss then V.boss else V.enemy
	local function panel(name: string, x: number, y: number, w: number, h: number, z: number, color: Color3)
		return Kit.new("Frame", { Name=name, AnchorPoint=center, Position=pos(x,y), Size=pos(w,h),
			ZIndex=z, BackgroundColor3=color }, canvas)
	end
	local function label(name: string, text: string, x: number, y: number, width: number, fontSize: number, z: number, color: Color3)
		local obj = Kit.text({ Name=name, text=text, font="title", color=color, TextScaled=true,
			AnchorPoint=center, Position=pos(x,y), Size=UDim2.new(width,0,0,px(fontSize*1.28)),
			textStroke=px(math.max(2,fontSize*.072)), ZIndex=z }, canvas)
		Kit.new("UITextSizeConstraint", { MaxTextSize = px(fontSize) }, obj)
		return obj
	end
	landscape(canvas, age)
	for _,right in {false,true} do
		local tint = panel("TeamLight", if right then .75 else .25, .5, .5, 1, 2, if right then enemyColor else V.ally)
		Base.gradient(tint,{rotation=if right then 180 else 0,transparency=NumberSequence.new(.76,1)})
	end
	local slash = panel("Seam",.5,.5,.009,1.5,4,ink)
	slash.Rotation = math.min(9, 5 * size.X / math.max(1,size.Y))
	for _,i in {-1,0,1} do
		Kit.new("Frame",{Position=pos(.5+i*.58,.5),AnchorPoint=center,Size=pos(if i==0 then .38 else .22,1),
			BackgroundColor3=if i==0 then TC.white elseif i<0 then V.ally else enemyColor},slash)
	end
	for _,bottom in {false,true} do
		local shade = panel("Shade",.5,if bottom then .89 else .11,1,.22,5,ink)
		Base.gradient(shade,{rotation=if bottom then -90 else 90,transparency=NumberSequence.new(if bottom then .04 else .41,1)})
	end
	label("Mode",vsTitle(state),.5,.052,.44,40,6,if boss then TC.accent else TC.white)
	label("Arena",require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(age) .. "  ·  " .. Util.arenaName(state.arena),.5,.108,.42,21,6,Color3.fromHex("FFE595"))

	local function side(unit: any, mirrored: boolean)
		if not unit then return end
		local x = if mirrored then .755 else .245
		local accent = if mirrored then enemyColor else V.ally
		local column = Kit.new("Frame", {
			Name = if mirrored then "EnemySide" else "OwnSide", AnchorPoint = center,
			Position = pos(if mirrored then 1.18 else -.18,.51), Size = pos(.47,.72), ZIndex = 3,
		}, canvas)
		local ok, err = pcall(TeamPortrait.mount, column, unit, mirrored, opts and opts.arena, accent)
		if not ok then warn("[BattleUI] TeamPortrait",err) end
		tween(column,.42,{Position=pos(x,.51)},Enum.EasingStyle.Quart)
		local name = if unit.isYou then player.DisplayName else tostring(unit.name or "?")
		local band = panel("NameFade",x,.921,.51,.17,6,if mirrored then (if boss then V.bossDark else V.enemyDark) else V.allyDark)
		Base.gradient(band,{rotation=90,transparency=NumberSequence.new({
			NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.64,.24),NumberSequenceKeypoint.new(1,.13)})})
		label("Name",name,x,.897,.37,42,7,TC.white)
		local sub = label("Role",Hud.subtitleOf(state,unit),x,.955,.34,21,7,Color3.fromHex("FFF0BA"))
		sub.Font = Theme.fonts.number
	end
	side(state.units[state.you],false)
	for _,unit in state.order do
		if unit.side ~= state.yourSide then
			side(unit,true)
			break
		end
	end

	local vs = label("VS",KT.vs,.5,.47,.18,132,8,TC.white)
	vs.Font = Enum.Font.GothamBlack
	vs.Rotation = -10
	Base.gradient(vs,{top=Color3.fromHex("FFF8A0"),bottom=Color3.fromHex("FF9100")})
	local vsScale = Kit.new("UIScale",{Scale=2.5},vs)
	tween(vsScale,.38,{Scale=1},Enum.EasingStyle.Back)
	local cdSize = px(90)
	local badge = panel("Countdown",.5,.905,0,0,9,TC.white)
	badge.Size = UDim2.fromOffset(cdSize,cdSize)
	Base.corner(badge,999)
	Base.stroke(badge,{color=ink,thickness=px(5)})
	Base.gradient(badge,Theme.buttons.amber)
	local number = Kit.text({Name="Number",text="3",font="title",size=px(54),
		Size=pos(1,1),ZIndex=10,textStroke=px(4)},badge)
	local numberScale = Kit.new("UIScale",{},badge)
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

function Flow.vs(state: any, opts: { [string]: any }?): any
	local player = game:GetService("Players").LocalPlayer
	-- Separate GUI so the scenery fills the top inset and camera cutouts too.
	local root: ScreenGui = Kit.new("ScreenGui", {
		Name = "KampfVs", DisplayOrder = 34, ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player.PlayerGui)
	local ok, result = pcall(buildVs, root, state, opts)
	if not ok then
		root:Destroy()
		error(result)
	end
	return result
end

return Flow
