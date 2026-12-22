--!strict
--[[
	BattleUIController/Hud.luau – Anzeige während des Kampfes. P2-UI Kampf 09.12.2026: neu im Stil
	"Sonniges Urzeittal" (UIStyle/Kit, Theme; Masse und Farben Settings.kampf.hud, Nachbau
	tools/uiview/neu/screens_kampf.py).

	Aufbau (Kit-Band "battle", virtuelle Pixel):
	- Oben links: eigene Karte (Avatar, Name, "Du") und darunter die RESERVE: die zwei anderen Team-Dinos als
	  Bilder (K.O. = grau mit rotem Kreuz). Im Boss-Raid darunter die Mitspieler (Spielerliste im Kampf).
	- Oben rechts: Gegner-Karte (Avatar bzw. Klötzchen-Gesicht, Name, Trainer/Boss) und seine Reserve klein.
	- Oben Mitte: Kampfzeit, Modus · Arena, Knopf "Aufgeben" (eigenes Bestätigungsfenster im Band "battle"),
	  K.O.-Liste.
	- Über jedem Dino (Welt-Ebene, folgt Arena:screenPoint): Name in Seltenheitsfarbe, Level, HP-Leiste mit Zahl,
	  dünne Spezial-Leiste und Zustände.
	- Unten Mitte: Fähigkeits-Leiste (aktiver Dino, SPEZIAL- und SUPER-Leiste) mit grossem runden SUPER-Knopf,
	  der leuchtet und pulsiert, wenn die Super-Leiste voll ist.
	- Unten rechts: grosser runder BLOCK-Knopf mit Zeit-Ring (schliesst sich beim Einschlag, grün im
	  Block-Fenster aus Rules.blockWindow) und rotem Bildschirmrand bei der Vorwarnung.
	- Unten links bleibt frei (Joystick-Bereich; im Kampf sind die Figur-Steuerungen ohnehin aus).
	- Mitte: Banner, Unter-Banner, Countdown (nur wenn kein VS-Bildschirm läuft: ctx.hideCountdown).

	Welt-Ebene (Schilder, Schadenszahlen): ctx-Elternteil `parent` = Frame im ScreenGui BattleViewUI
	(IgnoreGuiInset = true, echte Pixel); Grösse über UIScale = Kit.getScale(). Die feste HUD liegt im Kit-Band.
	Die HUD liest den Kampfzustand (ctx.state, gepflegt von init.luau) und rechnet nichts mit Wert.
	Ladeleisten werden zwischen zwei Server-Meldungen fortgeschrieben: charge + rate × (jetzt - Meldung).
	STUDIO-TEST: Lage der Schilder über den Dinos, Avatar-Bilder, Handy-Grössen, Block-Ring.
]]

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local TrainerRig = require(script.Parent:WaitForChild("TrainerRig") :: ModuleScript)
local Fighter = require(script.Parent:WaitForChild("Fighter") :: ModuleScript)
local Look = require(script.Parent:WaitForChild("BattleLook") :: ModuleScript)
local Feedback = require(script.Parent:WaitForChild("BattleFeedback") :: ModuleScript)
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Portrait = require(script.Parent:WaitForChild("Portrait") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local Events = BattleShared.Events
local BattleConfig = Util.Config.Battle

local Theme = Kit.Theme
local TC = Theme.colors
local T = Settings.texts
local K = Settings.kampf
local KH = K.hud
local KT = K.texts
local H = Settings.hud

local HK = Events.HitKind
local HF = Events.HitFlag
local BC = Events.BlockCode

local Hud = {}
Hud.__index = Hud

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

local function tween(obj: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(obj, info, props):Play()
end

local function chargeNow(unit: any, now: number): number
	local base = unit.charge or 0
	local rate = unit.chargeRate or 0
	local since = math.max(now - (unit.chargeAt or now), 0)
	return math.clamp(base + rate * since, 0, 1)
end

local function activeDino(unit: any): any
	return unit.dinos[unit.active] or unit.dinos[1] or {}
end

local function hpColor(fraction: number): Color3
	if fraction > 0.5 then
		return KH.hpHigh
	elseif fraction > 0.25 then
		return KH.hpMid
	end
	return KH.hpLow
end

local function rarityColor(rarity: string?): Color3
	local ok, color = pcall(Theme.rarityTextColor, rarity or "Common")
	if ok and typeof(color) == "Color3" then
		return color
	end
	return TC.text
end

--[[
	Leiste im Kit-Stil: dunkles Feld, dicker Rand, runde Enden, Füllung mit Verlauf und Glanz, Text mittig.
	Rückgabe { frame, set(fraction, text?), setColor(color) }.
]]
local violet = Theme.families.social
-- Die Lichtkante steckt im Verlauf. Auch bei fast leerem Balken kann nichts überstehen.
local fillShading = ColorSequence.new({
	ColorSequenceKeypoint.new(0, TC.white),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(242, 249, 255)),
	ColorSequenceKeypoint.new(0.47, Color3.fromRGB(218, 229, 246)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 197, 219)),
})
local function bar(parent: Instance, props: { [string]: any }): any
	local frame: Frame = Kit.new("Frame", {
		Name = props.name or "Bar",
		Size = props.size,
		Position = props.position,
		AnchorPoint = props.anchor,
		LayoutOrder = props.layoutOrder or 0,
		BackgroundColor3 = TC.panelBottom,
		BackgroundTransparency = 0,
		ZIndex = props.zIndex or 2,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = props.stroke or Theme.stroke.field },
	}, parent)
	local z = frame.ZIndex
	local fill: Frame = Kit.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = props.color or KH.hpHigh,
		BackgroundTransparency = 0,
		ZIndex = z + 1,
		corner = Theme.corner.round,
	}, frame)
	Kit.new("UIGradient", { Rotation = 90, Color = fillShading }, fill)
	-- Die dünnen Ladeleisten über den Dinos und bei Mitspielern brauchen keine Textebene.
	local label: TextLabel? = nil
	if props.textSize then
		local inset = if props.icon then props.textSize + 8 else 4
		if props.icon then
			Kit.icon(props.icon, props.textSize + 3, frame, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, inset * 0.58, 0.5, 0),
				ZIndex = z + 2,
			})
		end
		label = Kit.text({
			Name = "Text",
			text = "",
			font = "number",
			size = props.textSize,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -2 * inset, 0, props.textSize + 1),
			TextScaled = true,
			textStroke = 1.7,
			ZIndex = z + 3,
		}, frame)
	end
	local trail = if props.name == "Hp" then Feedback.health(frame, fill) else nil
	local handle = { frame = frame, fill = fill, label = label }
	function handle.set(fraction: number, text: string?)
		local f = math.clamp(fraction, 0, 1)
		if trail then trail(f) end
		fill.Visible = f > 0.002
		fill.Size = UDim2.fromScale(f, 1)
		if label and text ~= nil and label.Text ~= text then
			label.Text = text
		end
	end
	function handle.setColor(color: Color3)
		fill.BackgroundColor3 = color
	end
	return handle
end

--- Rundes Avatar-Bild: echte Spieler mit Kopfbild, Trainer mit R15-Porträt, Bots mit Klötzchen-Gesicht (Outfit aus dem Namen).
function Hud.avatar(parent: Instance, unit: any, size: number, props: { [string]: any }?): Frame
	local outfit = Settings.outfitOf(unit.name)
	local frame: Frame = Kit.new("Frame", {
		Name = "Avatar",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = outfit.shirt,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = Theme.stroke.button },
	}, parent)
	for key, value in props or {} do
		(frame :: any)[key] = value
	end
	if unit.trainerId then
		TrainerRig.portrait(frame, unit.trainerId)
		return frame
	end
	local userId = tonumber(unit.userId)
	if userId ~= nil and userId > 0 then
		local image: ImageLabel = Kit.new("ImageLabel", {
			Name = "Headshot",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = frame.ZIndex + 1,
			corner = Theme.corner.round,
		}, frame)
		task.spawn(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			end)
			if ok and type(content) == "string" and image.Parent ~= nil then
				image.Image = content
			end
		end)
	else
		-- 22.12.2026: Kopf der Kämpfer-Figur (gleiche wie in der Arena), bei Bossen mit Krone
		local view: ViewportFrame = Kit.new("ViewportFrame", {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(165, 160, 165),
			LightColor = Color3.fromRGB(255, 245, 220),
			LightDirection = Vector3.new(0.7, -0.9, 0.75),
			ZIndex = frame.ZIndex + 1,
			corner = Theme.corner.round,
		}, frame)
		if unit.boss == true then
			outfit.gear = "crown"
		end
		outfit.bust = true
		Fighter.build(outfit).Parent = view
		local camera = Instance.new("Camera")
		camera.FieldOfView = 20
		camera.CFrame = CFrame.lookAt(Vector3.new(-1.3, 4.7, -7), Vector3.new(0, 4.72, 0))
		camera.Parent = view
		view.CurrentCamera = camera
	end
	return frame
end

--- Unterzeile einer Gegner-Karte: Trainer/Boss mit Zeitalter, sonst "Gegner".
function Hud.subtitleOf(state: any, unit: any): string
	if unit.isYou then
		return KT.youSub
	end
	local trainer = state.trainer
	if unit.side ~= state.yourSide and type(trainer) == "table" then
		if trainer.kind == "Boss" then
			return string.format(KT.bossSub, tostring(trainer.age or ""))
		end
		return string.format(KT.trainerSub, tonumber(trainer.step) or 1, tostring(trainer.age or ""))
	end
	if unit.boss == true then
		return KT.boss
	end
	return if unit.side == state.yourSide then KT.youSub else KT.botSub
end

function Hud.new(parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Hud)
	self.ctx = ctx
	self.state = ctx.state
	self.compact = Kit.isCompact()
	self.plates = {} :: { [number]: any }
	self.feed = {} :: { any }
	self.warning = nil
	self.bannerToken = 0
	self.statusClock = 0
	self.lastCountdown = -1
	self.superReady = false
	self.superPending = false
	self.superPressedAt = 0
	self.ended = false
	self.connections = {} :: { RBXScriptConnection }

	local state = self.state
	local c = self.compact
	local function pick(pc: number, compact: number): number
		return if c then compact else pc
	end
	self.pick = pick

	-- Einheiten: eigene, Haupt-Gegner (kleinste ref der anderen Seite), Mitspieler (Boss-Raid)
	local own = state.units[state.you]
	local enemy: any = nil
	local mates: { any } = {}
	for _, unit in state.order do
		if unit.side ~= state.yourSide then
			if enemy == nil then
				enemy = unit
			end
		elseif unit ~= own then
			table.insert(mates, unit)
		end
	end
	for _, unit in state.order do
		local dino = activeDino(unit)
		unit.boss = type(dino.boss) == "table"
	end
	self.own = own
	self.enemy = enemy
	self.mates = mates

	local root: Frame = Kit.new("Frame", { Name = "KampfHud", Size = UDim2.fromScale(1, 1), ZIndex = 1 }, Kit.screen("battle"))
	self.root = root
	local margin = KH.margin

	-- Rand-Warnung (Block)
	local edge: Frame = Kit.new("Frame", {
		Name = "Edge",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 1,
	}, root)
	self.edgeStroke = Kit.new("UIStroke", { Color = KH.block, Thickness = 10, Transparency = 0.3 }, edge)
	self.edge = edge

	-- Spieler-Karten und Reserve
	self.reserve = {} :: { [number]: any }
	self.enemyReserve = {} :: { [number]: any }
	if own ~= nil then
		self.ownChip = self:_chip(own, false, UDim2.fromOffset(margin, margin))
		local column: Frame = Kit.new("Frame", {
			Name = "Reserve",
			Position = UDim2.fromOffset(margin, margin + pick(KH.chipHeight, KH.chipHeightCompact) + 8),
			Size = UDim2.fromOffset(pick(KH.reserveSize, KH.reserveSizeCompact) + 8, 300),
			ZIndex = 2,
			list = { dir = "V", gap = 6, ha = "Left" },
		}, root)
		Kit.text({
			Name = "Label",
			text = KT.reserve,
			Visible = #own.dinos > 1,
			font = "title",
			size = pick(14, 11),
			align = "Left",
			Size = UDim2.new(1, 0, 0, pick(18, 14)),
			LayoutOrder = 0,
			ZIndex = 3,
		}, column)
		for i = 1, 2 do
			self.reserve[i] = Portrait.new(column, { size = pick(KH.reserveSize, KH.reserveSizeCompact), layoutOrder = i, zIndex = 3 })
		end
		-- Mitspieler (Boss-Raid): kleine Zeilen unter der Reserve
		self.mateRows = {} :: { [number]: any }
		for index, mate in mates do
			if index > 3 then
				break
			end
			local row: Frame = Kit.new("Frame", {
				Name = "Mate",
				Size = UDim2.fromOffset(pick(150, 120), pick(30, 24)),
				LayoutOrder = 10 + index,
				BackgroundColor3 = TC.field,
				BackgroundTransparency = 0.1,
				ZIndex = 3,
				corner = Theme.corner.field,
				stroke = { color = TC.outline, thickness = 2 },
			}, column)
			Kit.text({
				text = tostring(mate.name or "?"),
				size = pick(12, 10),
				align = "Left",
				Position = UDim2.fromOffset(6, 1),
				Size = UDim2.new(1, -12, 0.5, 0),
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 4,
			}, row)
			local hp = bar(row, {
				size = UDim2.new(1, -12, 0.36, 0),
				position = UDim2.new(0, 6, 0.56, 0),
				zIndex = 4,
				stroke = 1.5,
			})
			self.mateRows[mate.ref] = hp
		end
	end
	if enemy ~= nil then
		self.enemyChip = self:_chip(enemy, true, UDim2.new(1, -margin, 0, margin))
		local row: Frame = Kit.new("Frame", {
			Name = "EnemyReserve",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -margin, 0, margin + pick(KH.chipHeight, KH.chipHeightCompact) + 8),
			Size = UDim2.fromOffset(200, pick(KH.enemyReserveSize, KH.enemyReserveSizeCompact)),
			ZIndex = 2,
			list = { dir = "H", gap = 6, ha = "Right" },
		}, root)
		for i = 1, 2 do
			self.enemyReserve[i] = Portrait.new(row, { size = pick(KH.enemyReserveSize, KH.enemyReserveSizeCompact), layoutOrder = i, zIndex = 3 })
		end
	end

	-- Oben Mitte: Kampfzeit, Modus · Arena, Aufgeben, K.O.-Liste
	local top: Frame = Kit.new("Frame", {
		Name = "Top",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, margin),
		Size = UDim2.fromOffset(KH.timerWidth, pick(KH.timerHeight, KH.timerHeightCompact)),
		BackgroundColor3 = TC.field,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = Theme.stroke.button },
	}, root)
	Look.panel(top, TC.panelTop, TC.panelBottom, Theme.corner.header)
	Kit.icon("timer", pick(33, 27), top, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, pick(8, 12), 0.5, 0),
		Rotation = -9,
		ZIndex = 4,
	})
	self.timer = Kit.text({
		Name = "Timer",
		text = "0:00",
		font = "number",
		size = pick(30, 25),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.new(1, -49, 0, pick(30, 25)),
		TextScaled = true,
		ZIndex = 4,
	}, top)
	local modeName = if type(state.trainer) == "table"
		then (if state.trainer.kind == "Boss" then KT.vsBoss else KT.vsTrainer)
		else Util.modeName(state.mode)
	self.subtitle = Kit.text({
		Name = "Subtitle",
		text = `{modeName} · {Util.arenaName(state.arena)}`,
		size = pick(14, 11),
		color = TC.textDim,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 5),
		Size = UDim2.fromOffset(pick(310, 232), pick(16, 13)),
		TextScaled = true,
		ZIndex = 4,
	}, top)
	Look.type(self.timer, pick(3, 2.5))
	Look.type(self.subtitle, pick(2, 1.7))
	self.modeCaption = self.subtitle.Text
	local forfeitSize = pick(46, 40)
	self.forfeitButton = Kit.button({
		name = "Forfeit",
		icon = "🏳️",
		color = "deny",
		size = Vector2.new(forfeitSize, forfeitSize),
		anchor = Vector2.new(0, 0.5),
		position = UDim2.new(1, 10, 0.5, 0),
		parent = top,
		zIndex = 4,
		onClick = function()
			self:_confirmForfeit()
		end,
	})
	local feed: Frame = Kit.new("Frame", {
		Name = "Feed",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, margin + pick(KH.timerHeight, KH.timerHeightCompact) + pick(26, 20)),
		Size = UDim2.fromOffset(420, KH.feedLines * pick(20, 16)),
		ZIndex = 3,
		list = { dir = "V", gap = 0, ha = "Center" },
	}, root)
	self.feedFrame = feed

	-- Mitte: Banner, Unter-Banner, Countdown
	self.banner = Kit.text({
		Name = "Banner",
		text = "",
		font = "title",
		size = pick(64, 42),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.235),
		Size = UDim2.fromOffset(900, 80),
		Visible = false,
		ZIndex = 20,
		textStroke = 5,
	}, root)
	self.bannerScale = Kit.new("UIScale", {}, self.banner)
	-- Der grosse Schriftzug (K.O.!, VICTORY!) liegt auf der K.O.-Liste: solange er steht, macht sie Platz
	self.banner:GetPropertyChangedSignal("Visible"):Connect(function()
		feed.Visible = not self.banner.Visible
	end)
	self.subBanner = Kit.text({
		Name = "SubBanner",
		text = "",
		font = "title",
		size = pick(28, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.215),
		Size = UDim2.fromOffset(700, 40),
		Visible = false,
		ZIndex = 20,
		textStroke = 3,
	}, root)
	self.subBannerScale = Kit.new("UIScale", {}, self.subBanner)
	self.countdown = Kit.text({
		Name = "Countdown",
		text = "",
		font = "title",
		size = pick(110, 72),
		color = TC.accent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromOffset(300, 130),
		Visible = false,
		ZIndex = 21,
		textStroke = 6,
	}, root)
	self.countdownScale = Kit.new("UIScale", {}, self.countdown)

	-- Welt-Ebene: Schilder und Zahlen (echte Pixel, UIScale = Kit.getScale())
	self.numbers = Util.create("Frame", {
		Name = "Numbers",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 30,
		Parent = parent,
	})
	self.plateLayer = Util.create("Frame", {
		Name = "Plates",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = parent,
	})
	for _, unit in state.order do
		self.plates[unit.ref] = self:_plate(unit)
	end

	self:_placeTop()
	table.insert(self.connections, root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_placeTop()
	end))
	self:_buildBottom()
	Look.type(self.banner,6)
	Look.type(self.subBanner,3)
	Look.type(self.countdown,7)
	self:refreshAll()
	return self
end

--- Spieler-Karte oben links (eigene) oder oben rechts (Gegner, gespiegelt).
function Hud:_chip(unit: any, mirrored: boolean, position: UDim2): any
	local pick = self.pick
	local h = pick(KH.chipHeight, KH.chipHeightCompact)
	local w = pick(KH.chipWidth, KH.chipWidthCompact)
	local sideColor = if unit.side == self.state.yourSide then Theme.families.blue else Theme.families.progress
	local chip: Frame = Kit.new("Frame", {
		Name = if mirrored then "EnemyChip" else "OwnChip",
		AnchorPoint = Vector2.new(if mirrored then 1 else 0, 0),
		Position = position,
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
	}, self.root)
	Look.panel(chip, sideColor.top, sideColor.bottom, Theme.corner.header)
	local avatarSize = h + pick(10, 6)
	Hud.avatar(chip, unit, avatarSize, {
		AnchorPoint = Vector2.new(if mirrored then 1 else 0, 0.5),
		Position = UDim2.new(if mirrored then 1 else 0, if mirrored then 6 else -6, 0.5, 0),
		ZIndex = 4,
	})
	local textX = avatarSize + 2
	local name = Kit.text({
		Name = "Name",
		text = if unit.isYou then (Players.LocalPlayer.DisplayName) else tostring(unit.name or "?"),
		font = "title",
		size = pick(19, 15),
		align = if mirrored then "Right" else "Left",
		Position = UDim2.fromOffset(if mirrored then 10 else textX, 3),
		Size = UDim2.new(1, -textX - 10, 0.48, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, chip)
	local sub = Kit.text({
		Name = "Sub",
		text = Hud.subtitleOf(self.state, unit),
		size = pick(13, 11),
		color = if unit.boss == true or (not unit.isYou and type(self.state.trainer) == "table" and self.state.trainer.kind == "Boss")
			then TC.accent
			else TC.textDim,
		align = if mirrored then "Right" else "Left",
		Position = UDim2.new(0, if mirrored then 10 else textX, 0.52, 0),
		Size = UDim2.new(1, -textX - 10, 0.34, 0),
		TextScaled = true,
		ZIndex = 5,
	}, chip)
	Look.type(name, pick(2.3, 1.9))
	Look.type(sub, pick(1.8, 1.5))
	-- Das Schild ist am Handy schmaler (neben den Roblox-Knöpfen): lange Namen werden kleiner statt abgeschnitten
	name.TextScaled = true
	name.Size = UDim2.new(1, -textX - 10, 0, pick(21, 17))
	name.Position = UDim2.fromOffset(if mirrored then 10 else textX, pick(5, 4))
	return { frame = chip, name = name, sub = sub, baseSub = sub.Text }
end

--- 22.12.2026 (Wunsch des Nutzers): Uhr und Aufgeben ganz oben auf der Höhe der Roblox-Leiste. Das eigene Schild sitzt
--- links in der Ecke direkt unter den Roblox-Knöpfen, der Gegner rechts auf gleicher Höhe, die Reserven darunter.
--- Alles in virtuellen Pixeln, 0 = unter der Leiste.
function Hud:_placeTop()
	local root = self.root
	if root.AbsoluteSize.X < 1 then
		return
	end
	local pick, margin = self.pick, KH.margin
	local s = math.max(Kit.getScale(), 0.01)
	local camera = Workspace.CurrentCamera
	local wide = camera == nil or camera.ViewportSize.X > camera.ViewportSize.Y
	local bar = if wide then GuiService:GetGuiInset().Y / s else 0
	local chipY = if bar > 0 then 4 else margin
	local below = chipY + pick(KH.chipHeight, KH.chipHeightCompact) + 8
	if self.ownChip then
		self.ownChip.frame.Position = UDim2.fromOffset(margin, chipY)
		local column = root:FindFirstChild("Reserve")
		if column then
			column.Position = UDim2.fromOffset(margin, below)
		end
	end
	if self.enemyChip then
		self.enemyChip.frame.Position = UDim2.new(1, -margin, 0, chipY)
		local row = root:FindFirstChild("EnemyReserve")
		if row then
			row.Position = UDim2.new(1, -margin, 0, below)
		end
	end
	local timerY = if bar > 0 then 8 - bar else margin
	local top = root:FindFirstChild("Top")
	if top then
		top.Position = UDim2.new(0.5, 0, 0, timerY)
	end
	self.feedFrame.Position = UDim2.new(0.5, 0, 0, timerY + pick(KH.timerHeight, KH.timerHeightCompact) + pick(26, 20))
	self.edge.Position = UDim2.fromOffset(0, -bar)
	self.edge.Size = UDim2.new(1, 0, 1, bar)
end

--- 22.12.2026 (Wunsch des Nutzers: am Handy soll nichts überlappen): läge ein Dino-Schild (Mitte x, Unterkante y) auf den
--- festen Schildern oben, rückt es darunter, neben die Reserve links rückt es nach rechts. Rückgabe: neue Mitte, Unterkante.
function Hud:_clearTop(x: number, y: number, scale: number): (number, number)
	local half, high = KH.plateWidth * scale / 2, KH.plateHeight * scale
	local origin = self.plateLayer.AbsolutePosition
	for _, name in { "Reserve", "OwnChip", "EnemyChip", "EnemyReserve", "Top" } do
		local fixed = self.root:FindFirstChild(name)
		if fixed and fixed.Visible then
			local at, size = fixed.AbsolutePosition - origin, fixed.AbsoluteSize
			local list = fixed:FindFirstChildWhichIsA("UIListLayout")
			if list then
				local content = list.AbsoluteContentSize
				if name == "EnemyReserve" then
					at += Vector2.new(size.X - content.X, 0)
				end
				size = content
			end
			local bottom = at.Y + size.Y + (if name == "Top" then 24 else 8) * scale -- unter der Uhr steht der Modus
			if x + half > at.X and x - half < at.X + size.X and y - high < bottom and y > at.Y then
				if name == "Reserve" then
					x = at.X + size.X + 6 * scale + half
				else
					y = bottom + high
				end
			end
		end
	end
	return x, y
end

--- Schild über einem Dino (Welt-Ebene).
function Hud:_plate(unit: any): any
	local own = unit.side == self.state.yourSide
	local frame: Frame = Kit.new("Frame", {
		Name = "Plate" .. tostring(unit.ref),
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(KH.plateWidth, KH.plateHeight),
		Visible = false,
		ZIndex = 5,
	}, self.plateLayer)
	local scale = Kit.new("UIScale", { Scale = Kit.getScale() }, frame)
	local level = Kit.new("Frame", {
		Name = "Level",
		Size = UDim2.fromOffset(25, 25),
		Position = UDim2.fromOffset(0, -1),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		gradient = if own then Theme.families.blue else Theme.families.progress,
		ZIndex = 7,
		corner = Theme.corner.round,
		stroke = { color = TC.outline, thickness = 2.5 },
	}, frame)
	local levelText = Kit.text({
		text = "1", font = "number", size = 15, TextScaled = true,
		Position = UDim2.fromOffset(2, 4), Size = UDim2.new(1, -4, 1, -8), ZIndex = 8,
	}, level)
	local name = Kit.text({
		Name = "Name",
		text = "",
		font = "title",
		size = 19,
		align = "Left",
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -32, 0, 23),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	}, frame)
	Look.type(name, 2.25)
	Look.type(levelText, 1.65)
	local hp = bar(frame, {
		name = "Hp",
		size = UDim2.new(1, 0, 0, KH.plateHpHeight),
		position = UDim2.fromOffset(0, 30),
		zIndex = 6,
		icon = "hp",
		textSize = 14,
		stroke = 2.5,
	})
	local charge = bar(frame, {
		name = "Charge",
		size = UDim2.new(0.7, 0, 0, 7),
		position = UDim2.new(0.15, 0, 0, 30 + KH.plateHpHeight + 3),
		zIndex = 6,
		color = KH.charge,
		stroke = 1.5,
	})
	local status = Kit.text({
		Name = "Status",
		text = "",
		size = 12,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -5),
		Size = UDim2.new(1, 4, 0, 13),
		TextScaled = true,
		ZIndex = 7,
	}, frame)
	return { frame = frame, scale = scale, level = levelText, name = name, hp = hp, charge = charge, status = status, statusKey = "" }
end

--- Fähigkeits-Leiste unten, SUPER- und BLOCK-Knopf.
function Hud:_buildBottom()
	local pick = self.pick
	local root = self.root
	local margin = KH.margin
	local barW, barH = pick(KH.barWidth, KH.barWidthCompact), pick(KH.barHeight, KH.barHeightCompact)
	local superSize = pick(KH.superSize, KH.superSizeCompact)
	local blockSize = pick(KH.blockSize, KH.blockSizeCompact)

	local abilityBar: Frame = Kit.new("Frame", {
		Name = "AbilityBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -superSize * 0.25, 1, -margin),
		Size = UDim2.fromOffset(barW, barH),
		BackgroundColor3 = TC.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
	}, root)
	Look.panel(abilityBar, TC.panelTop, TC.panelBottom, Theme.corner.panel)
	self.abilityBar = abilityBar
	local portraitSize = barH - 14
	self.activePortrait = Portrait.new(abilityBar, {
		size = portraitSize,
		position = UDim2.fromOffset(8, 7),
		zIndex = 4,
	})
	local left = portraitSize + 18
	local right = superSize * 0.81
	local levelWidth = pick(70, 56)
	self.activeName = Kit.text({
		Name = "ActiveName",
		text = "",
		font = "title",
		size = pick(17, 14),
		align = "Left",
		Position = UDim2.fromOffset(left, pick(5, 3)),
		Size = UDim2.new(1, -left - right - levelWidth, 0, pick(20, 16)),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	}, abilityBar)
	Look.type(self.activeName, pick(2, 1.6))
	self.activeLevel = Kit.text({
		Name = "ActiveLevel",
		text = "",
		font = "number",
		color = TC.level,
		align = "Right",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -right, 0, pick(7, 5)),
		Size = UDim2.fromOffset(levelWidth - 4, pick(16, 13)),
		TextScaled = true,
		ZIndex = 4,
	}, abilityBar)
	local barHeight = pick(19, 15)
	self.specialBar = bar(abilityBar, {
		name = "Special",
		size = UDim2.new(1, -left - right, 0, barHeight),
		position = UDim2.fromOffset(left, pick(28, 22)),
		color = KH.charge,
		icon = "special",
		textSize = pick(14, 11),
		zIndex = 4,
	})
	self.superBar = bar(abilityBar, {
		name = "Super",
		size = UDim2.new(1, -left - right, 0, barHeight),
		position = UDim2.fromOffset(left, pick(28, 22) + barHeight + pick(6, 5)),
		color = violet.top,
		icon = "star",
		textSize = pick(14, 11),
		zIndex = 4,
	})

	-- grosser runder SUPER-Knopf, ragt rechts aus der Leiste
	local superButton = Kit.button({
		name = "Super",
		text = KT.super,
		color = violet,
		round = true,
		size = Vector2.new(superSize, superSize),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.new(1, -superSize * 0.1, 0.5, -barH * 0.24),
		textSize = pick(22, 17),
		parent = abilityBar,
		zIndex = 6,
		onClick = function()
			self:pressSuper()
		end,
	})
	superButton.button:SetAttribute("AutoClickSound", false)
	self.superButton = superButton
	Look.type(superButton.label, pick(2.6, 2))
	-- Das Motiv und die Beschriftung teilen dieselbe Druck- und Pulsbewegung.
	local content = superButton.body:FindFirstChild("Content")
	if content and content:IsA("Frame") then
		content.Position = UDim2.fromScale(0, 0.19)
		Kit.icon("star", math.floor(superSize * 0.44), superButton.body, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.33),
			Rotation = -10,
			ZIndex = 9,
		})
	end
	self.superScale = Kit.new("UIScale", { Name = "Pulse" }, superButton.button)
	self.superGlow = Kit.new("UIStroke", {
		Name = "Glow",
		Color = KH.superFull,
		Thickness = 0,
		Transparency = 0.1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, superButton.body)
	-- 13.12.2026 (Wunsch des Nutzers: "wenn die Super parat ist, sollte man es besser erkennen"): bei voller Leiste
	-- laufen goldene Ringe vom Knopf nach aussen, darüber hüpft "JETZT!" (mit Tastatur: Taste R)
	local ping: Frame = Kit.new("Frame", {
		Name = "Ping",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Visible = false,
	}, superButton.button)
	Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ping)
	self.superPing = ping
	self.superPingStroke = Kit.new("UIStroke", {
		Color = KH.superFull,
		Thickness = pick(6, 4),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, ping)
	self.superCallout = Kit.text({
		Name = "Callout",
		text = "NOW!",
		font = "title",
		size = pick(22, 16),
		color = KH.superFull,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -16),
		Size = UDim2.fromOffset(200, 28),
		ZIndex = 9,
		Visible = false,
	}, superButton.button)

	-- 11.12.2026 (Wunsch des Nutzers): der alte BLOCK-Knopf unten rechts ist weg. Geblockt wird über die Block-Bubble
	-- (erscheint bei der Vorwarnung) oder die Tasten aus Settings.keys.block. blockHolder ist nur noch ein
	-- unsichtbarer Halter für den Ring; blockButton ein leerer Ersatz (setColor).
	local BBL = Settings.block.bubble
	local blockHolder: Frame = Kit.new("Frame", {
		Name = "BlockHolder",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(BBL.x, 0, BBL.y, math.floor(BBL.maxPx * 0.5) + 18),
		Size = UDim2.fromOffset(blockSize, 30),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, root)
	local _ = blockSize
	self.blockButton = { setColor = function(_color: string) end }
	self.blockHolder = blockHolder
	self.blockScale = Kit.new("UIScale", { Name = "Press" }, blockHolder)
	local ring: Frame = Kit.new("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Settings.block.ringScale, Settings.block.ringScale),
		Visible = false,
		ZIndex = 9,
		corner = Theme.corner.round,
	}, blockHolder)
	self.blockRingStroke = Kit.new("UIStroke", { Color = KH.block, Thickness = 6 }, ring)
	self.blockRing = ring
	-- Tasten-Hinweise am PC
	if not Kit.isTouch() then
		local hints = Settings.keyHints :: any
		local function hint(parentFrame: Instance, text: any)
			if type(text) ~= "string" or text == "" then
				return
			end
			local key = Kit.text({
				Name = "KeyHint",
				text = text,
				font = "number",
				size = pick(16, 13),
				color = TC.white,
				BackgroundColor3 = TC.field,
				BackgroundTransparency = 0,
				corner = 6,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.88, 0.9),
				Size = UDim2.fromOffset(pick(28, 22), pick(25, 21)),
				ZIndex = 11,
			}, parentFrame)
			Look.rim(key, 0.53)
		end
		if type(hints) == "table" then
			hint(superButton.button, hints.super)
		end
	end
end

---------------------------------------------------------------------------
-- Aufgeben (eigenes Fenster im Band "battle", Kit.confirm läge darunter)
---------------------------------------------------------------------------

function Hud:_confirmForfeit()
	if self.ended or self.confirm ~= nil then
		return
	end
	local overlay: TextButton = Kit.new("TextButton", {
		Name = "ForfeitConfirm",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(-2000, -2000),
		Size = UDim2.new(1, 4000, 1, 4000),
		BackgroundColor3 = TC.dim,
		BackgroundTransparency = Theme.anim.dimTransparency,
		ZIndex = 40,
		textStroke = false,
	}, self.root)
	overlay:SetAttribute("AutoClickSound", false)
	local holder: Frame = Kit.new("Frame", {
		Name = "Holder",
		Position = UDim2.fromOffset(2000, 2000),
		Size = UDim2.new(1, -4000, 1, -4000),
		ZIndex = 41,
	}, overlay)
	local panel: any
	local function close()
		if self.confirm == nil then
			return
		end
		self.confirm = nil
		panel.close()
		task.delay(0.3, function()
			overlay:Destroy()
		end)
	end
	panel = Kit.panel({
		name = "Forfeit",
		title = T.forfeitTitle,
		icon = "🏳️",
		family = "progress",
		size = Vector2.new(440, 230),
		parent = holder,
		onClose = close,
		footer = {
			{ text = T.yes, color = "deny", size = Vector2.new(150, Theme.sizes.buttonHeight), onClick = function()
				close()
				self.ctx.onForfeit()
			end },
			{ text = T.no, color = "info", size = Vector2.new(150, Theme.sizes.buttonHeight), onClick = close },
		},
	})
	Kit.text({
		text = T.forfeitQuestion,
		size = Theme.textSize.large,
		Size = UDim2.fromScale(1, 1),
		TextWrapped = true,
		ZIndex = 5,
	}, panel.body)
	overlay.Activated:Connect(close)
	self.confirm = panel
	panel.open()
end

---------------------------------------------------------------------------
-- Einheiten zeichnen
---------------------------------------------------------------------------

--- Reserve einer Einheit: alle Team-Dinos ausser dem aktiven, in Team-Reihenfolge.
local function reserveOf(unit: any): { any }
	local list = {}
	for index, dino in unit.dinos do
		if index ~= unit.active then
			table.insert(list, dino)
		end
	end
	return list
end

function Hud:refreshUnit(ref: number)
	local unit = self.state.units[ref]
	if unit == nil then
		return
	end
	local dino = activeDino(unit)
	local maxHp = math.max(dino.maxHp or 1, 1)
	local hp = if unit.defeated then 0 else math.max(dino.hp or 0, 0)
	local fraction = hp / maxHp

	local plate = self.plates[ref]
	if plate ~= nil then
		plate.hp.set(fraction, if unit.defeated then T.ko else Util.formatNumber(hp))
		plate.hp.setColor(hpColor(fraction))
		plate.name.Text = Util.fighterName(dino)
		plate.name.TextColor3 = rarityColor(dino.rarity)
		plate.level.Text = tostring(dino.level or 1)
		self:_refreshStatuses(unit, plate)
	end
	local mateBar = self.mateRows and self.mateRows[ref]
	if mateBar ~= nil then
		mateBar.set(fraction)
		mateBar.setColor(hpColor(fraction))
	end

	local portraits = if unit == self.own then self.reserve elseif unit == self.enemy then self.enemyReserve else nil
	if portraits ~= nil then
		local list = reserveOf(unit)
		for index, portrait in portraits do
			local entry = list[index]
			portrait.frame.Visible = entry ~= nil
			if entry ~= nil then
				portrait.set(entry)
				portrait.setKo(entry.alive == false or unit.defeated)
			end
		end
	end
	if unit == self.own then
		self.activePortrait.set(dino)
		self.activePortrait.setKo(unit.defeated)
		self.activeName.Text = Util.fighterName(dino)
		self.activeLevel.Text = string.format(T.level, dino.level or 1)
		self.activeName.TextColor3 = rarityColor(dino.rarity)
		self:_refreshSuper(unit)
	end
	local chip = if unit == self.own then self.ownChip elseif unit == self.enemy then self.enemyChip else nil
	if chip ~= nil and unit.left then
		chip.sub.Text = chip.baseSub .. " (gone)"
	end
end

function Hud:_refreshSuper(unit: any)
	local maxCharge: number = BattleConfig.super.maxCharge
	local value = math.clamp(unit.super or 0, 0, maxCharge)
	-- 13.12.2026: auch während der eigenen Spezial-Kombo klickbar (der Server merkt den Klick und löst danach aus);
	-- nur während die Super selbst läuft nicht
	local superRunning = unit.pending ~= nil and unit.pending.isSuper == true
	local ready = value >= maxCharge and not unit.defeated and not superRunning
	local fraction = value / maxCharge
	self.superBar.set(fraction, if value >= maxCharge then KT.superReady else `{KT.super} {math.floor(fraction * 100 + 0.5)}%`)
	self.superBar.setColor(if value >= maxCharge then KH.superFull else violet.top)
	if ready ~= self.superReady then
		self.superButton.setColor(if ready then "amber" else violet)
		self.superGlow.Thickness = if ready then 5 else 0
		if ready then
			self.superButton.sweep()
		end
	end
	self.superReady = ready
	if not ready then
		self.superPending = false
		self.superScale.Scale = 1
	end
end

function Hud:_refreshStatuses(unit: any, plate: any)
	local now = Rules.now()
	local ids = {}
	for statusId, entry in unit.statuses do
		if entry.untilAt < 0 or entry.untilAt > now then
			table.insert(ids, statusId)
		end
	end
	table.sort(ids)
	local parts, keyParts = {}, {}
	local anyBad = false
	for order, id in ids do
		local entry = unit.statuses[id]
		table.insert(keyParts, `{id}:{entry.value}`)
		local def = Settings.statusNames[id]
		if def ~= nil and order <= H.maxStatusChips then
			local text = def.text
			if id == Events.Status.Bleed then
				text = Settings.bleedNames[entry.value] or text
			elseif id == Events.Status.Stack then
				text = string.format(text, entry.value)
			end
			table.insert(parts, text)
			anyBad = anyBad or not def.good
		end
	end
	local key = table.concat(keyParts, ",")
	if key == plate.statusKey then
		return
	end
	plate.statusKey = key
	plate.status.Text = table.concat(parts, " · ")
	plate.status.TextColor3 = if anyBad then KH.hpLow else KH.hpHigh
end

--- Alles neu zeichnen (z. B. nach einem Abgleich).
function Hud:refreshAll()
	for _, unit in self.state.order do
		self:refreshUnit(unit.ref)
	end
end

---------------------------------------------------------------------------
-- Super und Block
---------------------------------------------------------------------------

local function press(scale: UIScale)
	tween(scale, 0.07, { Scale = 0.9 })
	task.delay(0.07, function()
		tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
end

function Hud:pressSuper()
	if not self.superReady or self.superPending or self.state.ended then
		return
	end
	self.superPending = true
	self.superPressedAt = os.clock()
	press(self.superScale)
	self.ctx.onSuper()
end

function Hud:pressBlock()
	if self.state.ended then
		return
	end
	local bubble = self.blockBubble
	press(if bubble ~= nil then bubble.scale else self.blockScale)
	self.ctx.onBlock()
end

--[[
	Block-Bubble (11.12.2026, Wunsch des Nutzers): bei der Vorwarnung erscheint in der Mitte eine rote Schild-Bubble
	im Stil der Kombo-Kreise (Schatten, Lippe, Glanz, dunkle Kontur). Ein Ring schrumpft bis zum Einschlag auf die
	Bubble: weiss = noch zu früh, grün = Block-Fenster (50 %), gold = perfekt (100 %, BattleConfig.block
	.perfectSeconds). Antippen = Block (wie der BLOCK-Knopf und Q). Kein Gegenschlag.
]]
local function newInstance(className: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	if parent ~= nil then
		inst.Parent = parent
	end
	return inst
end

local function roundCorner(parent: Instance)
	newInstance("UICorner", { CornerRadius = UDim.new(0.5, 0) }, parent)
end

local function shieldImage(): string?
	local ok, icons = pcall(function()
		local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(shared:WaitForChild("Config"):WaitForChild("UiIcons") :: ModuleScript) :: any
	end)
	if ok and type(icons) == "table" then
		local id = (icons :: any).assetIds and (icons :: any).assetIds.shield
		if type(id) == "string" and string.sub(id, 1, 13) == "rbxassetid://" then
			return id
		end
	end
	return nil
end

function Hud:_hideBlockBubble(result: string?)
	local bubble = self.blockBubble
	if bubble == nil then
		return
	end
	self.blockBubble = nil
	local BB = Settings.block.bubble
	if result == nil then
		bubble.holder:Destroy()
		return
	end
	-- Ergebnis: perfekt / geblockt = kurz grösser und gold bzw. grün, verfehlt = grau zusammenfallen
	local color = if result == "perfect" then KH.blockPerfect elseif result == "ok" then KH.blockWindow else TC.textDim
	bubble.button.BackgroundColor3 = color
	bubble.ringStroke.Color = color
	if result == "fail" then
		TweenService:Create(bubble.scale, TweenInfo.new(BB.popOut, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
	else
		tween(bubble.scale, BB.popOut, { Scale = 1.25 })
	end
	task.delay(BB.popOut + 0.05, function()
		bubble.holder:Destroy()
	end)
end

function Hud:_showBlockBubble()
	self:_hideBlockBubble(nil)
	local BB = Settings.block.bubble
	-- 11.12.2026 (Nutzer: Block-Kreis lag unter den Angriffs-Kreisen): Die Bubble liegt in der Welt-Ebene
	-- self.numbers (ScreenGui BattleViewUI, ZIndex 30) statt in der Kit-HUD (Band "battle", DisplayOrder 30). Die
	-- Kombo-Kreise liegen in BattleViewUI (DisplayOrder 32, ZIndex 20), darum war die Bubble immer darunter.
	-- Welt-Ebene = echte Pixel: minPx/maxPx mal Kit.getScale(). Lage rechts neben dem Kreis-Bereich (Settings.block.bubble).
	local layer = self.numbers
	local uiScale = Kit.getScale()
	local height = layer.AbsoluteSize.Y
	local size = math.floor(math.clamp(height * BB.scale, BB.minPx * uiScale, BB.maxPx * uiScale))
	local outline = TC.outline or Color3.fromRGB(13, 14, 18)
	local holder = newInstance("Frame", {
		Name = "BlockBubble",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(BB.x, BB.y),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, layer)
	local scale = newInstance("UIScale", { Scale = 0.3 }, holder)
	-- Zeit-Ring (dunkle Kontur aussen, farbiger Ring)
	local ring = newInstance("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(BB.ringScale, BB.ringScale),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, holder)
	roundCorner(ring)
	local ringOutline = newInstance("Frame", {
		Name = "RingOutline",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, ring)
	roundCorner(ringOutline)
	newInstance("UIStroke", { Color = outline, Thickness = BB.ringThickness + 4 }, ringOutline)
	local ringStroke = newInstance("UIStroke", { Color = TC.text, Thickness = BB.ringThickness }, ring)
	-- Schatten und Lippe unter der Bubble
	local shadow = newInstance("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, BB.lip + 4),
		BackgroundColor3 = outline,
		BackgroundTransparency = 0.6,
		ZIndex = 41,
	}, holder)
	roundCorner(shadow)
	local lip = newInstance("Frame", {
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, BB.lip),
		BackgroundColor3 = KH.block:Lerp(Color3.new(0, 0, 0), 1 - BB.lipFactor),
		ZIndex = 42,
	}, holder)
	roundCorner(lip)
	newInstance("UIStroke", { Color = outline, Thickness = 3 }, lip)
	local button = newInstance("TextButton", {
		Name = "Button",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = KH.block,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 43,
	}, holder)
	roundCorner(button)
	Look.tile(button,.7,66)
	newInstance("UIStroke", { Color = outline, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local gloss = newInstance("Frame", {
		Name = "Gloss",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromScale(0.62, 0.28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = BB.glossTransparency,
		ZIndex = 44,
	}, button)
	roundCorner(gloss)
	local image = shieldImage()
	if image ~= nil then
		newInstance("ImageLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(0.58, 0.58),
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 45,
		}, button)
	else
		newInstance("TextLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(0.6, 0.6),
			BackgroundTransparency = 1,
			Text = "🛡️",
			TextScaled = true,
			ZIndex = 45,
		}, button)
	end
	button.MouseButton1Down:Connect(function()
		self:pressBlock()
	end)
	tween(scale, BB.popIn, { Scale = 1 }, Enum.EasingStyle.Back)
	self.blockBubble = { holder = holder, scale = scale, ring = ring, ringStroke = ringStroke, button = button }
end

-- A normal hit identifies one player on contact. A special telegraphs the
-- whole party before impact. Reuse the timer caption, leaving taps and the
-- server's actual block window untouched.
function Hud:raidTarget(ref: number, targetRef: number?, area: boolean)
	if self.state.mode ~= "BossRaid" or not self.enemy or self.enemy.ref ~= ref then return end
	if targetRef == nil then
		self.raidArea = false
		self.focusUntil = nil
		self.subtitle.Text = self.modeCaption
		self.subtitle.TextColor3 = TC.textDim
	elseif self.ended or self.enemy.defeated then
		return
	elseif area then
		self.raidArea = true
		self.focusUntil = nil
		self.subtitle.Text = "AREA ATTACK · ALL PLAYERS"
		self.subtitle.TextColor3 = KH.block
	elseif not self.raidArea then
		local target = self.state.units[targetRef]
		if not target or target.side ~= self.state.yourSide then return end
		self.focusUntil = Rules.now() + 1
		self.subtitle.Text = if target.isYou then "BOSS TARGET · YOU" else `BOSS TARGET · {target.name}`
		self.subtitle.TextColor3 = if target.isYou then KH.block else TC.accent
	end
end

--[[
	Block-Vorwarnung (Ereignis BlockWarning). warning = { attackerRef, impactAt, isSuper, blockBonus? } oder nil.
	Block-Fenster: Rules.blockWindow(impactAt, blockBonus).
]]
function Hud:setBlockWarning(warning: any)
	if warning == nil then
		-- Bubble: Ergebnis aus blockResult (perfekt / geblockt), sonst verpasst (nur wenn eine Warnung lief)
		local result = self.blockBubbleResult or (if self.warning ~= nil then "fail" else nil)
		self.blockBubbleResult = nil
		self:_hideBlockBubble(result)
		self.warning = nil
		self.edge.Visible = false
		self.blockRing.Visible = false
		self.blockMode = nil
		self.blockButton.setColor("info")
		return
	end
	local from, to = Rules.blockWindow(warning.impactAt, warning.blockBonus)
	self.warning = {
		attackerRef = warning.attackerRef,
		impactAt = warning.impactAt,
		from = from,
		to = to,
		shownAt = Rules.now(),
		isSuper = warning.isSuper,
	}
	self.edge.Visible = true
	self.blockBubbleResult = nil
	self:_showBlockBubble()
	self:showSubBanner(if self.raidArea then `ALL PLAYERS · {T.blockWarning}` else T.blockWarning, KH.block, 0.8)
	playSound("blockWarning")
end

function Hud:blockResult(success: boolean, code: number)
	local text: string
	local color: Color3
	if success and code == BC.Perfect then
		text, color = T.blockPerfect, KH.blockPerfect
		self.blockBubbleResult = "perfect"
		playSound("block")
		-- Kampf-Sounds 11.12.2026: heller Klang zusätzlich zum Block (Config/Sounds blockPerfect)
		playSound("blockPerfect")
	elseif success then
		text = string.format(T.blockOk, math.floor(BattleConfig.block.damageReduction * 100 + 0.5))
		color = KH.blockWindow
		self.blockBubbleResult = "ok"
		playSound("block")
	elseif code == BC.TooEarly then
		text, color = T.blockTooEarly, KH.hpMid
		playSound("blockFail")
	elseif code == BC.TooLate then
		text, color = T.blockTooLate, KH.hpMid
		playSound("blockFail")
	elseif code == BC.Whiff then
		text, color = T.blockWhiff, TC.textDim
	else
		text, color = T.blockLocked, TC.textDim
	end
	if self.subBanner.Text == T.blockWarning then self.subBanner.Visible = false end
	Feedback.block(self.numbers, text, color, success and code == BC.Perfect)
	if code ~= BC.Whiff and code ~= BC.Locked then
		self:setBlockWarning(nil)
	end
end

---------------------------------------------------------------------------
-- Banner, Liste, Zahlen
---------------------------------------------------------------------------

function Hud:showBanner(text: string, color: Color3?, seconds: number?)
	self.bannerToken += 1
	local token = self.bannerToken
	local banner = self.banner
	banner.Text = text
	banner.TextColor3 = color or TC.text
	Util.fadeText(banner, .04, 0)
	banner.Visible = true
	self.bannerScale.Scale = 0.4
	tween(self.bannerScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds or H.bannerSeconds, function()
		if self.bannerToken ~= token or banner.Parent == nil then
			return
		end
		Util.fadeText(banner, .24, 1)
		task.delay(0.3, function()
			if self.bannerToken == token then
				banner.Visible = false
			end
		end)
	end)
end

function Hud:showSubBanner(text: string, color: Color3?, seconds: number?)
	if self.ended then
		return -- "BLOCK!" lag sonst auf "VICTORY!" / "DEFEAT"
	end
	local label = self.subBanner
	label.Text = text
	label.TextColor3 = color or TC.text
	label.Visible = true
	label.Position = UDim2.fromScale(.5, if self.banner.Visible then .32 else .215)
	self.subBannerScale.Scale = 0.7
	tween(self.subBannerScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	local token = os.clock()
	self.subToken = token
	task.delay(seconds or H.bannerSeconds, function()
		if self.subToken == token and label.Parent ~= nil then
			label.Visible = false
		end
	end)
end

--- Eintrag in der K.O.-/Ereignis-Liste oben Mitte.
function Hud:addFeed(text: string, color: Color3?)
	local label = Kit.text({
		text = text,
		font = "title",
		size = self.pick(15, 12),
		color = color or TC.text,
		Size = UDim2.new(1, 0, 0, self.pick(20, 16)),
		ZIndex = 4,
	}, self.feedFrame)
	table.insert(self.feed, { label = label, at = os.clock() })
	for index, entry in self.feed do
		entry.label.LayoutOrder = index
	end
	while #self.feed > KH.feedLines do
		local first = table.remove(self.feed, 1)
		if first ~= nil then
			first.label:Destroy()
		end
	end
end

--[[
	Schadenszahl über dem getroffenen Dino. kind = Events.HitKind, flags = Events.HitFlag.
]]
function Hud:damageNumber(targetRef: number, amount: number, kind: number, flags: number)
	local point = self.ctx.screenPoint(targetRef, 0.61)
	if not point then return end
	if Events.hasFlag(flags, HF.Dodged) then
		Feedback.hit(self, targetRef, point, T.dodged, TC.white, 30, nil, nil)
		return
	end
	local crit = Events.hasFlag(flags, HF.Crit)
	local blocked = Events.hasFlag(flags, HF.Blocked)
	local shielded = Events.hasFlag(flags, HF.Shielded)
	local heavy = kind == HK.Super or crit
	local minor = kind == HK.Dot or kind == HK.Reflect
	local tag = if blocked then T.blockedTag elseif shielded then T.shieldTag elseif crit then T.crit else nil
	local tint = if blocked or shielded then "64EAFF" elseif heavy then "FFCD23" elseif minor then "E6A3FF"
		elseif kind == HK.Special then "FF8135" else "FF464B"
	local weight = if heavy then 2 elseif kind == HK.Special then 1 else nil
	local size = if heavy then 56 elseif minor then 27 elseif weight then 45 else 37
	local score = (if amount > 0 then "−" else "") .. Util.formatNumber(amount)
	Feedback.hit(self,targetRef,point,score,Color3.fromHex(tint),size,tag,weight)
end

function Hud:healNumber(ref: number, amount: number)
	local point = self.ctx.screenPoint(ref,.68)
	if point then
		Feedback.hit(self,ref,point,"+" .. Util.formatNumber(amount),Color3.fromHex("64FF55"),35,nil,1)
	end
end

function Hud:specialPopup(ref: number, text: string, color: Color3)
	local point = self.ctx.screenPoint(ref,1.25)
	if point then Feedback.text(self.numbers,point,text,color,30) end
end

function Hud:update(now: number)
	local state = self.state
	if (self.focusUntil and now >= self.focusUntil) or (self.raidArea and self.enemy.defeated) then
		self:raidTarget(self.enemy.ref, nil, false)
	end

	-- Countdown (nur ohne VS-Bildschirm) und Kampfzeit
	if now < state.startAt then
		local left = math.ceil(state.startAt - now)
		if left ~= self.lastCountdown then
			self.lastCountdown = left
			if not self.ctx.hideCountdown then
				self.countdown.Text = tostring(left)
				self.countdown.Visible = true
				self.countdownScale.Scale = 1.6
				tween(self.countdownScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end
		self.timer.Text = Util.formatTime(0)
	else
		if self.lastCountdown ~= 0 then
			local wasCounting = self.lastCountdown > 0
			self.lastCountdown = 0
			self.countdown.Visible = false
			if wasCounting and not state.ended and not self.ctx.hideCountdown then
				self:showBanner(T.countdownGo, TC.accent, 0.8)
			end
		end
		if not state.ended then
			self.timer.Text = Util.formatTime(now - state.startAt)
		end
		self.timer.TextColor3 = if state.enrage then KH.hpLow else TC.white
	end

	-- Schilder folgen den Dinos, Ladeleisten
	local scale = Kit.getScale()
	for ref, plate in self.plates do
		local unit = state.units[ref]
		local point = if unit ~= nil and not unit.defeated and not unit.benched and not self.ended then self.ctx.screenPoint(ref, 1.02) else nil
		if point ~= nil and unit ~= nil then
			plate.frame.Visible = true
			-- Keep the heads clear when the two fighters lunge towards each other.
			local width = self.plateLayer.AbsoluteSize.X
			local inset = math.min(width/2, KH.plateWidth*scale/2+4)
			local side = if unit.side == state.yourSide then -1 else 1
			local x = math.clamp(point.X+side*13*scale, inset, width-inset)
			plate.frame.Position = UDim2.fromOffset(self:_clearTop(x, point.Y - 23 * scale, scale))
			plate.scale.Scale = scale
			local charge = if unit.onField then chargeNow(unit, now) else 0
			plate.charge.set(charge)
			plate.charge.setColor(if charge >= 0.999 then KH.chargeFull else KH.charge)
		else
			plate.frame.Visible = false
		end
	end
	local own = self.own
	if own ~= nil then
		local charge = if own.onField and not own.defeated then chargeNow(own, now) else 0
		local text = KT.special
		if not own.onField and not own.defeated and (own.enterAt or 0) > 0 then
			local wait = math.max((own.enterAt or now) - now, 0)
			text = string.format(T.nextIn, Util.fighterName(activeDino(own)), wait)
		elseif own.defeated then
			text = T.noDinoLeft
		end
		self.specialBar.set(charge, text)
		self.specialBar.setColor(if charge >= 0.999 then KH.chargeFull else KH.charge)
	end

	-- Zustände 4× pro Sekunde (abgelaufene ausblenden)
	if now - self.statusClock > 0.25 then
		self.statusClock = now
		for ref, plate in self.plates do
			local unit = state.units[ref]
			if unit ~= nil then
				self:_refreshStatuses(unit, plate)
			end
		end
	end

	-- Block-Ring
	local warning = self.warning
	if warning ~= nil then
		local total = math.max(warning.impactAt - warning.shownAt, 0.2)
		local k = math.clamp((warning.impactAt - now) / total, 0, 1)
		local size = 1 + (Settings.block.ringScale - 1) * k
		self.blockRing.Size = UDim2.fromScale(size, size)
		local pulse = 0.5 + 0.5 * math.sin(now * 20)
		local mode: string
		if now >= warning.from and now <= warning.to then
			self.blockRingStroke.Color = KH.blockWindow
			mode = "window"
		elseif now < warning.from then
			self.blockRingStroke.Color = KH.block
			mode = "warn"
		else
			self.blockRingStroke.Color = TC.textDim
			mode = "late"
		end
		-- Block-Bubble: eigener Ring schliesst sich genauso, gold im Perfekt-Fenster
		local bubble = self.blockBubble
		if bubble ~= nil then
			local bubbleSize = 1 + (Settings.block.bubble.ringScale - 1) * k
			bubble.ring.Size = UDim2.fromScale(bubbleSize, bubbleSize)
			local perfectSeconds = tonumber(BattleConfig.block.perfectSeconds) or 0
			if mode == "window" and math.abs(now - warning.impactAt) <= perfectSeconds then
				bubble.ringStroke.Color = KH.blockPerfect
			elseif mode == "window" then
				bubble.ringStroke.Color = KH.blockWindow
			elseif mode == "warn" then
				bubble.ringStroke.Color = TC.text
			else
				bubble.ringStroke.Color = TC.textDim
			end
		end
		if mode ~= self.blockMode then
			self.blockMode = mode
			self.blockButton.setColor(if mode == "window" then "confirm" elseif mode == "warn" then "deny" else "info")
		end
		self.edgeStroke.Transparency = 0.15 + 0.5 * pulse
		if now > warning.to + 0.4 then
			self:setBlockWarning(nil)
		end
	end

	-- Super-Knopf pulsiert, wenn bereit
	-- 13.12.2026: Sicherheitsnetz – kam nach dem Klick nichts (z. B. Paket verloren), nach 6 s wieder klickbar
	-- (eine gemerkte Super wartet höchstens bis zum Ende der laufenden Spezial-Kombo, ca. 4 s)
	if self.superPending and self.superReady and os.clock() - (self.superPressedAt or 0) > 6 then
		self.superPending = false
	end
	local superShow = self.superReady and not self.superPending and not self.state.ended
	if superShow then
		self.superScale.Scale = 1 + 0.065 * math.sin(now * 8)
		self.superGlow.Transparency = 0.1 + 0.4 * (0.5 + 0.5 * math.sin(now * 8))
		-- 13.12.2026: Ring läuft alle 0,8 s nach aussen und verblasst; "JETZT!" hüpft
		local phase = (now / 0.8) % 1
		self.superPing.Size = UDim2.fromScale(1 + 0.38 * phase, 1 + 0.38 * phase)
		self.superPingStroke.Transparency = phase
		self.superCallout.Position = UDim2.new(0.5, 0, 0, -8 - math.floor(8 * math.abs(math.sin(now * 5))))
	end
	if self.superPing.Visible ~= superShow then
		self.superPing.Visible = superShow
		self.superCallout.Visible = superShow
	end

	-- Liste: alte Einträge ausblenden
	local clock = os.clock()
	for index = #self.feed, 1, -1 do
		local entry = self.feed[index]
		if clock - entry.at > H.feedSeconds then
			entry.label:Destroy()
			table.remove(self.feed, index)
		end
	end
end

--- Kampf vorbei: Eingabeknöpfe und Schilder aus.
function Hud:setEnded()
	self.ended = true
	if self.raidArea or self.focusUntil then self:raidTarget(self.enemy.ref, nil, false) end
	self:setBlockWarning(nil)
	if self.confirm ~= nil then
		local panel = self.confirm
		self.confirm = nil
		panel.close()
	end
	self.forfeitButton.button.Visible = false
	self.abilityBar.Visible = false
	self.blockHolder.Visible = false
	self.subBanner.Visible = false
	-- 12.12.2026 (Wunsch des Nutzers): Reserven oben links/rechts weg, sie überlappten den Siegesbildschirm
	for _, child in self.root:GetChildren() do
		if child:IsA("GuiObject") and (child.Name == "Reserve" or child.Name == "EnemyReserve") then
			child.Visible = false
		end
	end
	self.countdown.Visible = false
	for _, plate in self.plates do
		plate.frame.Visible = false
	end
end

function Hud:destroy()
	for _, connection in self.connections do
		connection:Disconnect()
	end
	self.root:Destroy()
	self.numbers:Destroy()
	self.plateLayer:Destroy()
end

return Hud
