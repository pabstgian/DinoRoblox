--!strict
--[[
	BattleUIController/Hud.luau – Anzeige während des Kampfes (Agent 26; UI-Stil-Runde 08.12.2026: Roblox-Stil).

	- Oben links die eigene Einheit, oben rechts der (erste) Gegner (gespiegelt): Besitzer-Marke (Seitenfarbe),
	  Seltenheit/Variante, Dino-Name (Seltenheitsfarbe, dunkler Text-Rand), Level-Marke, dicke runde HP-Leiste
	  mit dunklem Rand, Verlauf, Glanz und Nachlauf, Spezial- und Super-Leiste nebeneinander, Team-Punkte
	  (aktiv, K.O.) und Zustände. Weitere Einheiten (Boss-Raid: Mitspieler) klein darunter.
	  Alles beginnt unter der Roblox-Leiste (Util.topInset; die Kampf-ScreenGuis haben IgnoreGuiInset = true).
	- Oben Mitte: Kampfzeit in einer Pille, Modus und Arena, Knopf "Aufgeben", K.O.-Liste.
	- Mitte: Countdown, Banner (K.O., Super, Raserei, Kombo-Ergebnis), Schadenszahlen – mit dickem Text-Rand.
	- Unten rechts: grosser runder BLOCK-Knopf mit Zeit-Ring (schliesst sich genau beim Einschlag, grün im
	  Block-Fenster aus Rules.blockWindow) und rotem Bildschirmrand bei der Vorwarnung.
	- Unten links: grosser runder SUPER-Knopf (füllt sich mit der Super-Leiste, leuchtet und pulsiert, wenn voll).

	Die HUD liest den Kampfzustand (ctx.state, gepflegt von init.luau) und rechnet nichts mit Wert.
	Ladeleisten werden zwischen zwei Server-Meldungen fortgeschrieben: charge + rate × (jetzt - Meldung).
]]

local Debris = game:GetService("Debris")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local BattleShared = Util.loadShared("Battle")
local Rules = BattleShared.Rules
local Events = BattleShared.Events
local BattleConfig = Util.Config.Battle

local C = Settings.colors
local T = Settings.texts
local H = Settings.hud
local TS = Settings.textSize
local ST = Settings.style

local HK = Events.HitKind
local HF = Events.HitFlag
local BC = Events.BlockCode

local Hud = {}
Hud.__index = Hud

---------------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------------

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

local function chargeNow(unit: any, now: number): number
	local base = unit.charge or 0
	local rate = unit.chargeRate or 0
	local since = math.max(now - (unit.chargeAt or now), 0)
	return math.clamp(base + rate * since, 0, 1)
end

local function activeDino(unit: any): any
	return unit.dinos[unit.active] or unit.dinos[1]
end

local function rowFrame(parent: Instance, heightScale: number, order: number): Frame
	return Util.create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, heightScale),
		LayoutOrder = order,
		Parent = parent,
	})
end

local function shortName(name: string, maxLength: number): string
	if utf8.len(name) ~= nil and (utf8.len(name) :: number) > maxLength then
		local cut = utf8.offset(name, maxLength)
		if cut ~= nil then
			return string.sub(name, 1, cut - 1) .. "."
		end
	end
	return name
end

--- Runde Marke mit Text (Besitzer, Level): Pille mit dunklem Rand, weisse Schrift mit Rand.
local function pill(props: { [string]: any }, color: Color3, maxText: number): (Frame, TextLabel)
	local frame = Util.panel(props, { color = color, corner = "round", stroke = ST.stroke.thin })
	local label = Util.label("", {
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 0.86, 0),
		outline = 2,
		Parent = frame,
	}, maxText)
	return frame, label
end

--- Kleine Tasten-Marke an einem Rundknopf (nur mit Tastatur sichtbar).
local function keyBadge(parent: Instance, text: string, position: UDim2)
	local badge = Util.panel({
		Name = "KeyHint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(34, 24),
		ZIndex = 55,
		Parent = parent,
	}, { color = C.panelDark, corner = "round", stroke = ST.stroke.thin })
	Util.label(text, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 56,
		outline = 1.5,
		Parent = badge,
	}, 15)
end

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------

function Hud:_bigPanel(unit: any, parent: Instance, order: number): any
	local isAlly = unit.side == self.state.yourSide
	-- Gegner-Seite gespiegelt (rechts oben): Text rechtsbündig, Leisten füllen von rechts.
	local mirrored = not isAlly
	local sideColor = if isAlly then C.ally else C.enemy
	local near = if mirrored then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local far = if mirrored then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	local nearAnchor = if mirrored then Vector2.new(1, 0) else Vector2.zero
	local nearPos = if mirrored then UDim2.fromScale(1, 0) else UDim2.new()
	local farAnchor = if mirrored then Vector2.zero else Vector2.new(1, 0)
	local farPos = if mirrored then UDim2.new() else UDim2.fromScale(1, 0)

	local frame = Util.panel({
		Name = "Unit" .. unit.ref,
		BackgroundTransparency = 0.12,
		Size = UDim2.fromScale(1, 0.5),
		LayoutOrder = order,
		Parent = parent,
	}, { color = C.panelDark, corner = ST.corner.l, stroke = ST.stroke.card })
	Util.sizeLimit(frame, Vector2.new(220, 104), Vector2.new(420, 168))
	Util.create("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = frame,
	})
	Util.list(frame, Enum.FillDirection.Vertical, 2)

	-- Kopf: Besitzer-Marke (Seitenfarbe) und Seltenheit/Variante
	local header = rowFrame(frame, 0.16, 1)
	local _, owner = pill({
		Name = "Owner",
		AnchorPoint = nearAnchor,
		Position = nearPos,
		Size = UDim2.fromScale(0.42, 1),
		Parent = header,
	}, sideColor, TS.small)
	local tag = Util.label("", {
		AnchorPoint = farAnchor,
		Position = farPos,
		Size = UDim2.fromScale(0.56, 1),
		TextXAlignment = far,
		TextColor3 = C.textDim,
		outline = 1.5,
		Parent = header,
	}, TS.small)

	-- Dino-Name (Seltenheitsfarbe) und Level-Marke
	local dinoRow = rowFrame(frame, 0.2, 2)
	local dinoLabel = Util.label("", {
		Font = Settings.fonts.title,
		AnchorPoint = nearAnchor,
		Position = nearPos,
		Size = UDim2.fromScale(0.72, 1),
		TextXAlignment = near,
		outline = 2.5,
		Parent = dinoRow,
	}, TS.heading)
	local _, levelLabel = pill({
		Name = "Level",
		AnchorPoint = farAnchor,
		Position = farPos,
		Size = UDim2.fromScale(0.25, 0.94),
		Parent = dinoRow,
	}, C.accent, TS.normal)

	-- HP: dick, rund, dunkler Rand, Glanz, Nachlauf
	local hpRow = rowFrame(frame, 0.28, 3)
	local hpBar = Util.bar({
		color = C.hpHigh,
		trail = C.hpTrail,
		text = true,
		size = UDim2.fromScale(1, 1),
		corner = "round",
		stroke = ST.stroke.bar,
		gloss = true,
		reverse = mirrored,
		maxText = TS.normal,
		outline = 2,
		parent = hpRow,
	})

	-- Spezial (Ladung) und Super nebeneinander
	local barsRow = rowFrame(frame, 0.13, 4)
	local chargeBar = Util.bar({
		color = C.charge,
		text = true,
		size = UDim2.new(0.5, -3, 1, 0),
		anchor = nearAnchor,
		position = nearPos,
		corner = "round",
		stroke = ST.stroke.thin,
		reverse = mirrored,
		maxText = 12,
		outline = 1.5,
		parent = barsRow,
	})
	if chargeBar.label ~= nil then
		chargeBar.label.Text = `{Util.icon("special")} {T.special}`
	end
	local superBar = Util.bar({
		color = C.super,
		text = true,
		size = UDim2.new(0.5, -3, 1, 0),
		anchor = farAnchor,
		position = farPos,
		corner = "round",
		stroke = ST.stroke.thin,
		reverse = mirrored,
		maxText = 12,
		outline = 1.5,
		parent = barsRow,
	})

	-- Team-Punkte (Reihenfolge, K.O.) und Zustände
	local bottomRow = rowFrame(frame, 0.13, 5)
	local pipRow: Frame = Util.create("Frame", {
		Name = "Pips",
		BackgroundTransparency = 1,
		AnchorPoint = nearAnchor,
		Position = nearPos,
		Size = UDim2.fromScale(0.36, 1),
		Parent = bottomRow,
	})
	Util.list(
		pipRow,
		Enum.FillDirection.Horizontal,
		4,
		if mirrored then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
	)
	local pips = {}
	for index, dino in unit.dinos do
		local pipFrame = Util.panel({
			Name = "Pip" .. index,
			Size = UDim2.fromScale(1, 1),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			LayoutOrder = if mirrored then -index else index,
			Parent = pipRow,
		}, { color = C.panel, corner = "round", stroke = 2, strokeColor = Util.rarityColor(dino.rarity) })
		local stroke = pipFrame:FindFirstChildOfClass("UIStroke") :: UIStroke
		local label = Util.label(tostring(index), {
			Font = Settings.fonts.title,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
			outline = 1.5,
			Parent = pipFrame,
		}, 14)
		pips[index] = { frame = pipFrame, stroke = stroke, label = label }
	end

	local statusRow: Frame = Util.create("Frame", {
		Name = "Statuses",
		BackgroundTransparency = 1,
		AnchorPoint = farAnchor,
		Position = farPos,
		Size = UDim2.fromScale(0.62, 1),
		Parent = bottomRow,
	})
	Util.list(
		statusRow,
		Enum.FillDirection.Horizontal,
		3,
		if mirrored then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
	)

	return {
		kind = "big",
		mirrored = mirrored,
		frame = frame,
		owner = owner,
		tag = tag,
		dinoLabel = dinoLabel,
		levelLabel = levelLabel,
		hpBar = hpBar,
		chargeBar = chargeBar,
		superBar = superBar,
		pips = pips,
		statusRow = statusRow,
		statusKey = "",
	}
end

function Hud:_compactPanel(unit: any, parent: Instance, order: number): any
	local isAlly = unit.side == self.state.yourSide
	local frame = Util.panel({
		Name = "Unit" .. unit.ref,
		BackgroundTransparency = 0.18,
		Size = UDim2.fromScale(0.8, 0.14),
		LayoutOrder = order,
		Parent = parent,
	}, {
		color = C.panelDark,
		corner = ST.corner.m,
		stroke = ST.stroke.thin,
		strokeColor = if isAlly then C.ally else C.enemy,
	})
	Util.sizeLimit(frame, Vector2.new(160, 40), Vector2.new(320, 62))
	Util.padding(frame, 4)
	Util.list(frame, Enum.FillDirection.Vertical, 2)
	local line = rowFrame(frame, 0.44, 1)
	local dinoLabel = Util.label("", {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = if isAlly then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		outline = 1.5,
		Parent = line,
	}, TS.small)
	local hpRow = rowFrame(frame, 0.3, 2)
	local hpBar = Util.bar({
		color = C.hpHigh,
		trail = C.hpTrail,
		size = UDim2.fromScale(1, 1),
		corner = "round",
		stroke = ST.stroke.thin,
		reverse = not isAlly,
		parent = hpRow,
	})
	local chargeRow = rowFrame(frame, 0.14, 3)
	local chargeBar = Util.bar({
		color = C.charge,
		size = UDim2.fromScale(1, 1),
		corner = "round",
		reverse = not isAlly,
		parent = chargeRow,
	})
	return {
		kind = "compact",
		frame = frame,
		dinoLabel = dinoLabel,
		hpBar = hpBar,
		chargeBar = chargeBar,
	}
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

--[[
	ctx = {
		state,                          -- Kampfzustand (init.luau)
		onBlock = function(),           -- Block gedrückt (Zeitstempel nimmt init.luau)
		onSuper = function(),
		onForfeit = function(),
		screenPoint = function(ref, heightFactor) -> Vector2?,
	}
]]
function Hud.new(parent: Instance, ctx: any): any
	local self: any = setmetatable({}, Hud)
	self.ctx = ctx
	self.state = ctx.state
	self.panels = {} :: { [number]: any }
	self.feed = {} :: { any }
	self.warning = nil
	self.bannerToken = 0
	self.statusClock = 0
	self.lastCountdown = -1
	self.superReady = false
	self.superPending = false
	self.bin = Util.newBin()

	local root: Frame = Util.create("Frame", {
		Name = "Hud",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = parent,
	})
	self.root = root

	-- Bildschirmrand für die Block-Vorwarnung. Ein UIStroke (Border) liegt ausserhalb des Rahmens: ein
	-- bildschirmgrosser Rahmen hätte den roten Rand ganz ausserhalb des Bildschirms (unsichtbar). Darum ist der
	-- Rahmen rundum um die Rand-Dicke kleiner, und der Rand endet genau am Bildschirmrand (uiview, 08.12.2026).
	-- STUDIO-TEST: roter Rand bei der Block-Vorwarnung an allen vier Seiten sichtbar?
	local edgeThickness = Settings.block.edgeThickness
	local edge: Frame = Util.create("Frame", {
		Name = "WarningEdge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -2 * edgeThickness, 1, -2 * edgeThickness),
		Visible = false,
		ZIndex = 1,
		Parent = root,
	})
	self.edgeStroke = Util.stroke(edge, C.block, edgeThickness, 0.3)
	self.edgeStroke.LineJoinMode = Enum.LineJoinMode.Miter -- eckig wie der Bildschirm
	self.edge = edge

	-- Spalten (unter der Roblox-Leiste)
	local top = Util.topInset()
	local left: Frame = Util.create("Frame", {
		Name = "Left",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, top),
		Size = UDim2.fromScale(0.37, 0.6),
		ZIndex = 2,
		Parent = root,
	})
	Util.list(left, Enum.FillDirection.Vertical, 6)
	local right: Frame = Util.create("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, top),
		Size = UDim2.fromScale(0.37, 0.6),
		ZIndex = 2,
		Parent = root,
	})
	Util.list(right, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Right)

	local leftCount, rightCount = 0, 0
	local primaryEnemy: any = nil
	for _, unit in self.state.order do
		if unit.side ~= self.state.yourSide and (primaryEnemy == nil or unit.slot < primaryEnemy.slot) then
			primaryEnemy = unit
		end
	end
	local you = self.state.units[self.state.you]
	if you ~= nil then
		leftCount += 1
		self.panels[you.ref] = self:_bigPanel(you, left, leftCount)
	end
	if primaryEnemy ~= nil then
		rightCount += 1
		self.panels[primaryEnemy.ref] = self:_bigPanel(primaryEnemy, right, rightCount)
	end
	for _, unit in self.state.order do
		if self.panels[unit.ref] == nil then
			if unit.side == self.state.yourSide then
				leftCount += 1
				self.panels[unit.ref] = self:_compactPanel(unit, left, leftCount)
			else
				rightCount += 1
				self.panels[unit.ref] = self:_compactPanel(unit, right, rightCount)
			end
		end
	end

	-- Mitte oben: Zeit, Modus, Aufgeben, K.O.-Liste. Bleibt ganz oben (die Roblox-Leiste hat in der Mitte
	-- keine Knöpfe), damit oberhalb der Kombo-Kreise (Rules.getLayout) Platz bleibt. Die Überschrift der
	-- Kombo-Kreise steht seit dem uiview-Abgleich (08.12.2026) unter den Kreisen (ComboView.luau).
	-- STUDIO-TEST: mit der neuen Roblox-Leiste prüfen, ob oben Mitte wirklich frei ist.
	local center: Frame = Util.create("Frame", {
		Name = "Center",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, ST.topMargin + 2),
		Size = UDim2.fromScale(0.2, 0.36),
		ZIndex = 2,
		Parent = root,
	})
	Util.list(center, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Center)
	local timerPill = Util.panel({
		Name = "TimerPill",
		BackgroundTransparency = 0.1,
		Size = UDim2.fromScale(0.72, 0.2),
		LayoutOrder = 1,
		Parent = center,
	}, { color = C.panelDark, corner = "round", stroke = ST.stroke.button })
	Util.sizeLimit(timerPill, Vector2.new(104, 40), Vector2.new(176, 58))
	Util.label(Util.icon("timer"), {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.06, 0.5),
		Size = UDim2.fromScale(0.26, 0.7),
		outline = false,
		Parent = timerPill,
	}, 26)
	self.timer = Util.label("0:00", {
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.94, 0.5),
		Size = UDim2.fromScale(0.64, 0.86),
		outline = 2.5,
		Parent = timerPill,
	}, TS.heading + 8)
	self.subtitle = Util.label(`{Util.modeName(self.state.mode)} · {Util.arenaName(self.state.arena)}`, {
		Size = UDim2.fromScale(1, 0.09),
		TextColor3 = C.textDim,
		outline = 1.5,
		LayoutOrder = 2,
		Parent = center,
	}, TS.small)
	self.forfeitButton = Util.button(`{Util.icon("forfeit")} {T.forfeit}`, {
		BackgroundColor3 = C.buttonBad,
		Size = UDim2.fromScale(0.64, 0.13),
		LayoutOrder = 3,
		Parent = center,
	}, function()
		self:_confirmForfeit()
	end, TS.small + 2)
	Util.sizeLimit(self.forfeitButton, Vector2.new(120, 40), Vector2.new(180, 46))
	local feedFrame: Frame = Util.create("Frame", {
		Name = "Feed",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1.6, 0.44),
		LayoutOrder = 4,
		Parent = center,
	})
	Util.list(feedFrame, Enum.FillDirection.Vertical, 1, Enum.HorizontalAlignment.Center)
	self.feedFrame = feedFrame

	-- Banner und Countdown (gross, dicker dunkler Rand)
	self.banner = Util.label("", {
		Name = "Banner",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromScale(0.8, 0.15),
		Visible = false,
		ZIndex = 40,
		outline = ST.bigTextStroke,
		Parent = root,
	}, TS.banner)
	self.bannerScale = Util.create("UIScale", { Parent = self.banner })
	self.subBanner = Util.label("", {
		Name = "SubBanner",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromScale(0.7, 0.07),
		Visible = false,
		ZIndex = 40,
		outline = 3,
		Parent = root,
	}, TS.heading)
	self.subBannerScale = Util.create("UIScale", { Parent = self.subBanner })
	self.countdown = Util.label("", {
		Name = "Countdown",
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.3, 0.28),
		TextColor3 = C.accent,
		Visible = false,
		ZIndex = 41,
		outline = ST.bigTextStroke + 1,
		Parent = root,
	}, TS.big)
	self.countdownScale = Util.create("UIScale", { Parent = self.countdown })

	-- Schadenszahlen
	self.numbers = Util.create("Frame", {
		Name = "Numbers",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 30,
		Parent = root,
	})

	self:_buildButtons()
	self:_buildConfirm()

	for ref in self.panels do
		self:refreshUnit(ref)
	end
	return self
end

function Hud:_buildButtons()
	local root = self.root
	local showKeys = Util.hasKeyboard()
	local SB = Settings.block

	-- BLOCK: grosser runder Knopf unten rechts (Daumen)
	local block: TextButton = Util.create("TextButton", {
		Name = "Block",
		AutoButtonColor = false,
		BackgroundColor3 = C.buttonNeutral,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.fromScale(SB.buttonScale, SB.buttonScale),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Text = "",
		ZIndex = 50,
		Parent = root,
	})
	Util.round(block)
	-- Fehler-Runde C: kein allgemeiner Klick-Sound (SoundController-Haken), Block hat eigene Sounds.
	block:SetAttribute("AutoClickSound", false)
	self.blockStroke = Util.stroke(block, C.outline, ST.circleStroke)
	Util.gradient(block, "button")
	Util.sizeLimit(block, Vector2.new(SB.buttonMinPx, SB.buttonMinPx), Vector2.new(SB.buttonMaxPx, SB.buttonMaxPx))
	self.blockScale = Util.create("UIScale", { Parent = block })
	-- STUDIO-TEST: Ein Tipp auf Icon oder Beschriftung (Kinder, nicht Active) muss den Block auslösen.
	Util.label(Util.icon("block"), {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.5, 0.42),
		ZIndex = 51,
		outline = false,
		Parent = block,
	}, 64)
	Util.label(T.block, {
		Name = "Caption",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.75),
		Size = UDim2.fromScale(0.8, 0.24),
		ZIndex = 52,
		outline = 2.5,
		Parent = block,
	}, 30)
	-- Zeit-Ring: ist beim Einschlag genau so gross wie der Knopf (kein UIPadding am Knopf, sonst stimmt die Grösse nicht).
	local ring: Frame = Util.create("Frame", {
		Name = "TimingRing",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(SB.ringScale, SB.ringScale),
		Visible = false,
		ZIndex = 53,
		Parent = block,
	})
	Util.round(ring)
	self.blockRingStroke = Util.stroke(ring, C.block, 6)
	self.blockRing = ring
	if showKeys then
		keyBadge(block, Settings.keyHints.block, UDim2.fromScale(0.86, 0.14))
	end
	block.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			self:pressBlock()
		end
	end)
	self.blockButton = block

	-- Block-Ergebnis über dem Knopf (in root, damit der Tipp-Bereich des Knopfs gleich bleibt; folgt der
	-- tatsächlichen Knopf-Grösse, die durch buttonMinPx/buttonMaxPx begrenzt ist)
	local resultLabel = Util.label("", {
		Name = "BlockResult",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1 - SB.buttonScale, -30),
		Size = UDim2.fromScale(0.3, 0.06),
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = false,
		ZIndex = 52,
		outline = 3,
		Parent = root,
	}, TS.heading)
	local blockScale: UIScale = self.blockScale
	local function placeResult()
		-- ohne die Drück-Federung (UIScale) gerechnet, damit das Ergebnis beim Drücken nicht springt
		local height = block.AbsoluteSize.Y / math.max(blockScale.Scale, 0.01)
		if height > 1 then
			resultLabel.Position = UDim2.new(1, -18, 1, -18 - height - 10)
		end
	end
	self.bin.add(block:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeResult))
	placeResult()
	self.blockResultLabel = resultLabel

	-- SUPER: grosser runder Knopf unten links; die Füllung ist ein Verlauf von unten nach oben
	local super: TextButton = Util.create("TextButton", {
		Name = "Super",
		AutoButtonColor = false,
		BackgroundColor3 = C.text, -- weiss: die Farbe kommt aus dem Füll-Verlauf (superGradient)
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.fromScale(Settings.superButtonScale, Settings.superButtonScale),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Text = "",
		ZIndex = 50,
		Parent = root,
	})
	Util.round(super)
	-- Fehler-Runde C: kein allgemeiner Klick-Sound (SoundController-Haken), Super hat eigene Sounds.
	super:SetAttribute("AutoClickSound", false)
	self.superStroke = Util.stroke(super, C.outline, ST.circleStroke)
	Util.sizeLimit(
		super,
		Vector2.new(Settings.superButtonMinPx, Settings.superButtonMinPx),
		Vector2.new(Settings.superButtonMaxPx, Settings.superButtonMaxPx)
	)
	self.superGradient = Util.create("UIGradient", { Rotation = 270, Parent = super })
	self.superScale = Util.create("UIScale", { Parent = super })
	self.superIcon = Util.label(Util.icon("super"), {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromScale(0.48, 0.4),
		ZIndex = 51,
		outline = false,
		Parent = super,
	}, 56)
	self.superCaption = Util.label("", {
		Name = "Caption",
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.74),
		Size = UDim2.fromScale(0.78, 0.26),
		ZIndex = 52,
		outline = 2.5,
		Parent = super,
	}, 28)
	if showKeys then
		keyBadge(super, Settings.keyHints.super, UDim2.fromScale(0.14, 0.14))
	end
	super.Activated:Connect(function()
		self:pressSuper()
	end)
	self.superButton = super
	self:_setSuperFill(0, false)
end

function Hud:_buildConfirm()
	local overlay: TextButton = Util.create("TextButton", {
		Name = "ForfeitConfirm",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = C.overlay,
		BackgroundTransparency = 0.4,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 80,
		Parent = self.root,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	local box = Util.panel({
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.46, 0.42),
		ZIndex = 81,
		Parent = overlay,
	}, { color = C.window, corner = ST.corner.xl, stroke = ST.stroke.window })
	Util.sizeLimit(box, Vector2.new(280, 180), Vector2.new(440, 250))
	Util.padding(box, 14)
	Util.label(T.forfeitTitle, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 0.3),
		ZIndex = 82,
		outline = 3,
		Parent = box,
	}, TS.title)
	Util.label(T.forfeitQuestion, {
		Position = UDim2.fromScale(0, 0.31),
		Size = UDim2.fromScale(1, 0.25),
		TextColor3 = C.textDim,
		ZIndex = 82,
		Parent = box,
	}, TS.normal)
	Util.button(T.yes, {
		BackgroundColor3 = C.buttonBad,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(0.47, 0.34),
		ZIndex = 82,
		Parent = box,
	}, function()
		overlay.Visible = false
		self.ctx.onForfeit()
	end)
	Util.button(T.no, {
		BackgroundColor3 = C.buttonNeutral,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromScale(0.47, 0.34),
		ZIndex = 82,
		Parent = box,
	}, function()
		overlay.Visible = false
	end)
	self.confirm = overlay
	self.confirmBox = box
end

function Hud:_confirmForfeit()
	if self.state.ended then
		return
	end
	self.confirm.Visible = true
	Util.popIn(self.confirmBox)
end

---------------------------------------------------------------------------
-- Einheiten
---------------------------------------------------------------------------

--- Statische Angaben, HP, Super-Leiste, Team-Reihenfolge und Zustände einer Einheit neu zeichnen.
function Hud:refreshUnit(ref: number)
	local panel = self.panels[ref]
	local unit = self.state.units[ref]
	if panel == nil or unit == nil then
		return
	end
	local dino = activeDino(unit)
	local maxHp = math.max(dino.maxHp or 1, 1)
	local hp = if unit.defeated then 0 else math.max(dino.hp or 0, 0)
	local fraction = hp / maxHp
	local hpText = if unit.defeated then T.ko else `{Util.formatNumber(hp)} / {Util.formatNumber(maxHp)}`
	panel.hpBar.set(fraction, hpText)
	panel.hpBar.setColor(Util.hpColor(fraction))

	local rarityColor = Util.rarityColor(dino.rarity)
	local fighterName = Util.fighterName(dino)
	local ownerName = if unit.isYou then T.you else (unit.name or "?")
	if unit.left then
		ownerName ..= " (weg)"
	end

	if panel.kind == "big" then
		panel.owner.Text = shortName(ownerName, 16)
		local variant = Util.variantName(dino.variant)
		local rarity = Util.rarityName(dino.rarity)
		panel.tag.Text = if variant ~= "" then `{variant} · {rarity}` else rarity
		panel.tag.TextColor3 = if variant ~= "" then Util.variantColor(dino.variant) else rarityColor
		panel.dinoLabel.Text = fighterName
		panel.dinoLabel.TextColor3 = rarityColor
		panel.levelLabel.Text = string.format(T.level, dino.level or 1)
		self:_refreshSuper(unit, panel)
		for index, pip in panel.pips do
			local entry = unit.dinos[index]
			if entry ~= nil then
				local isActive = index == unit.active and not unit.defeated
				local isNext = index == unit.active and not unit.onField and not unit.defeated
				if not entry.alive then
					pip.frame.BackgroundColor3 = C.panelDark
					pip.label.TextColor3 = C.bad
					pip.label.Text = Util.icon("ko")
					pip.stroke.Color = C.outline
					pip.stroke.Transparency = 0.3
					pip.stroke.Thickness = 1.5
				else
					local entryColor = Util.rarityColor(entry.rarity)
					pip.frame.BackgroundColor3 = if isActive then entryColor else C.panel
					pip.label.TextColor3 = if isActive then C.text else C.textDim
					pip.label.Text = tostring(index)
					pip.stroke.Color = if isActive then C.outline else entryColor
					pip.stroke.Transparency = if isActive or isNext then 0 else 0.3
					pip.stroke.Thickness = if isActive or isNext then 2.5 else 1.5
				end
			end
		end
		self:_refreshStatuses(unit, panel)
	else
		panel.dinoLabel.Text = `{ownerName} · {fighterName} {string.format(T.level, dino.level or 1)}`
		panel.dinoLabel.TextColor3 = if unit.defeated then C.textDim else rarityColor
	end
end

function Hud:_refreshSuper(unit: any, panel: any)
	if panel.superBar == nil then
		return
	end
	local maxCharge: number = BattleConfig.super.maxCharge
	local value = math.clamp(unit.super or 0, 0, maxCharge)
	local ready = value >= maxCharge
	panel.superBar.set(value / maxCharge, if ready then T.superReady else `{Util.icon("super")} {T.super}`)
	panel.superBar.setColor(if ready then C.superFull else C.super)
	if unit.isYou then
		self:_setSuperFill(value / maxCharge, ready and not unit.defeated and unit.pending == nil)
	end
end

function Hud:_refreshStatuses(unit: any, panel: any)
	local now = Rules.now()
	local ids = {}
	for statusId, entry in unit.statuses do
		if entry.untilAt < 0 or entry.untilAt > now then
			table.insert(ids, statusId)
		end
	end
	table.sort(ids)
	local parts = {}
	for _, id in ids do
		table.insert(parts, `{id}:{unit.statuses[id].value}`)
	end
	local key = table.concat(parts, ",")
	if key == panel.statusKey then
		return
	end
	panel.statusKey = key
	for _, child in panel.statusRow:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, id in ids do
		if order > H.maxStatusChips then
			break
		end
		local def = Settings.statusNames[id]
		if def ~= nil then
			local entry = unit.statuses[id]
			local text = def.text
			if id == Events.Status.Bleed then
				text = Settings.bleedNames[entry.value] or text
			elseif id == Events.Status.Stack then
				text = string.format(text, entry.value)
			end
			local chip = Util.panel({
				Size = UDim2.new(1 / H.maxStatusChips, -3, 1, 0),
				LayoutOrder = if panel.mirrored then -order else order,
				Parent = panel.statusRow,
			}, { color = if def.good then C.statusGood else C.statusBad, corner = "round", stroke = 1.5 })
			Util.label(text, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.9, 0.86),
				TextStrokeTransparency = 0.4,
				Parent = chip,
			}, 11)
		end
	end
end

--- Alle Panels neu zeichnen (z. B. nach einem Abgleich).
function Hud:refreshAll()
	for ref in self.panels do
		self:refreshUnit(ref)
	end
end

---------------------------------------------------------------------------
-- Super und Block
---------------------------------------------------------------------------

function Hud:_setSuperFill(fraction: number, ready: boolean)
	local f = math.clamp(fraction, 0, 1)
	local filled = if ready then C.superFull else C.super
	local empty = C.panelDark
	if f <= 0.001 then
		self.superGradient.Color = ColorSequence.new(empty)
	elseif f >= 0.999 then
		self.superGradient.Color = ColorSequence.new(filled)
	else
		self.superGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, filled),
			ColorSequenceKeypoint.new(math.max(f - 0.001, 0.0005), filled),
			ColorSequenceKeypoint.new(f, empty),
			ColorSequenceKeypoint.new(1, empty),
		})
	end
	self.superCaption.Text = if ready then T.superBanner else `{math.floor(f * 100 + 0.5)}%`
	self.superStroke.Color = if ready then C.superFull else C.outline
	self.superStroke.Thickness = if ready then ST.circleStroke + 2 else ST.circleStroke
	self.superStroke.Transparency = 0
	self.superReady = ready
	if not ready then
		self.superPending = false
		self.superScale.Scale = 1
	end
end

function Hud:pressSuper()
	if not self.superReady or self.superPending or self.state.ended then
		return
	end
	self.superPending = true
	Util.tween(self.superScale, 0.08, { Scale = 0.9 })
	task.delay(0.08, function()
		Util.tween(self.superScale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	self.ctx.onSuper()
end

function Hud:pressBlock()
	if self.state.ended then
		return
	end
	Util.tween(self.blockScale, 0.06, { Scale = 0.9 })
	task.delay(0.06, function()
		Util.tween(self.blockScale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	self.ctx.onBlock()
end

--[[
	Block-Vorwarnung (Ereignis BlockWarning). warning = { attackerRef, impactAt, isSuper, blockBonus? } oder nil.
	Block-Fenster: Rules.blockWindow(impactAt, blockBonus) (blockBonus = Rebirth-Trait, Welle D 08.12.2026).
]]
function Hud:setBlockWarning(warning: any)
	if warning == nil then
		self.warning = nil
		self.edge.Visible = false
		self.blockRing.Visible = false
		self.blockButton.BackgroundColor3 = C.buttonNeutral
		self.blockStroke.Color = C.outline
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
	self.blockRing.Visible = true
	self:showSubBanner(T.blockWarning, C.block, 0.8)
	playSound("blockWarning")
end

function Hud:blockResult(success: boolean, code: number)
	local text: string
	local color: Color3
	if success then
		text = string.format(T.blockOk, math.floor(BattleConfig.block.damageReduction * 100 + 0.5))
		color = C.good
		playSound("block")
	elseif code == BC.TooEarly then
		text, color = T.blockTooEarly, C.warn
		playSound("blockFail")
	elseif code == BC.TooLate then
		text, color = T.blockTooLate, C.warn
		playSound("blockFail")
	elseif code == BC.Whiff then
		text, color = T.blockWhiff, C.textDim
	else
		text, color = T.blockLocked, C.textDim
	end
	local label = self.blockResultLabel
	label.Text = text
	label.TextColor3 = color
	Util.setTextTransparency(label, 0)
	label.Visible = true
	local token = os.clock()
	self.blockResultToken = token
	task.delay(Settings.block.resultSeconds, function()
		if self.blockResultToken == token and label.Parent ~= nil then
			label.Visible = false
		end
	end)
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
	banner.TextColor3 = color or C.text
	-- Kurzer Tween auf 0 überschreibt ein noch laufendes Ausblenden des vorigen Banners.
	Util.setTextTransparency(banner, 0)
	Util.fadeText(banner, 0.05, 0)
	banner.Visible = true
	self.bannerScale.Scale = 0.4
	Util.tween(self.bannerScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds or H.bannerSeconds, function()
		if self.bannerToken ~= token or banner.Parent == nil then
			return
		end
		Util.fadeText(banner, 0.3, 1)
		task.delay(0.3, function()
			if self.bannerToken == token then
				banner.Visible = false
			end
		end)
	end)
end

function Hud:showSubBanner(text: string, color: Color3?, seconds: number?)
	local label = self.subBanner
	label.Text = text
	label.TextColor3 = color or C.text
	Util.setTextTransparency(label, 0)
	label.Visible = true
	self.subBannerScale.Scale = 0.7
	Util.tween(self.subBannerScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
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
	local label = Util.label(text, {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(1, 1 / H.feedLines),
		TextColor3 = color or C.text,
		outline = 1.5,
		Parent = self.feedFrame,
	}, TS.small + 1)
	table.insert(self.feed, { label = label, at = os.clock() })
	for index, entry in self.feed do
		entry.label.LayoutOrder = index
	end
	while #self.feed > H.feedLines do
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
	local point = self.ctx.screenPoint(targetRef, 0.95)
	if point == nil then
		return
	end
	local text = Util.formatNumber(amount)
	local color = C.damageNormal
	local size = TS.damage
	if Events.hasFlag(flags, HF.Dodged) then
		text = T.dodged
		color = C.textDim
	else
		if kind == HK.Special then
			color = C.damageSpecial
			size = TS.damageBig
		elseif kind == HK.Super then
			color = C.damageSuper
			size = TS.damageBig
		elseif kind == HK.Dot then
			color = C.damageDot
			size = TS.damage - 8
		elseif kind == HK.Reflect then
			color = C.damageReflect
			size = TS.damage - 8
		end
		if Events.hasFlag(flags, HF.Crit) then
			text = `{text}  {T.crit}`
			size += 6
		end
		if Events.hasFlag(flags, HF.Blocked) then
			text = `{text}\n{Util.icon("block")} {T.blockedTag}`
		elseif Events.hasFlag(flags, HF.Shielded) then
			text = `{text}\n{T.shieldTag}`
		end
	end
	self:_floatText(point, text, color, size)
end

function Hud:healNumber(ref: number, amount: number)
	local point = self.ctx.screenPoint(ref, 0.95)
	if point ~= nil then
		self:_floatText(point, "+" .. Util.formatNumber(amount), C.heal, TS.damage - 4)
	end
end

--- Name der Spezial über dem Angreifer.
function Hud:specialPopup(ref: number, text: string, color: Color3)
	local point = self.ctx.screenPoint(ref, 1.25)
	if point ~= nil then
		self:_floatText(point, text, color, TS.heading)
	end
end

function Hud:_floatText(point: Vector2, text: string, color: Color3, size: number)
	local jitter = math.random(-28, 28)
	local label = Util.label(text, {
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(point.X + jitter, point.Y),
		Size = UDim2.fromOffset(280, size * 2.2),
		TextColor3 = color,
		ZIndex = 31,
		outline = math.clamp(size * 0.09, 2, ST.bigTextStroke),
		Parent = self.numbers,
	}, size)
	local scale: UIScale = Util.create("UIScale", { Scale = 0.5, Parent = label })
	Util.tween(scale, 0.14, { Scale = 1.1 }, Enum.EasingStyle.Back)
	Util.tween(label, H.damageNumberSeconds, {
		Position = UDim2.fromOffset(point.X + jitter, point.Y - H.damageNumberRise),
	})
	Util.fadeText(label, H.damageNumberSeconds * 0.5, 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, H.damageNumberSeconds * 0.5)
	Debris:AddItem(label, H.damageNumberSeconds + 0.1)
end

---------------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------------

function Hud:update(now: number)
	local state = self.state

	-- Countdown und Kampfzeit
	if now < state.startAt then
		local left = math.ceil(state.startAt - now)
		if left ~= self.lastCountdown then
			self.lastCountdown = left
			self.countdown.Text = tostring(left)
			self.countdown.Visible = true
			self.countdownScale.Scale = 1.6
			Util.tween(self.countdownScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		self.timer.Text = Util.formatTime(0)
	else
		if self.lastCountdown ~= 0 then
			local wasCounting = self.lastCountdown > 0
			self.lastCountdown = 0
			self.countdown.Visible = false
			if wasCounting and not state.ended then
				self:showBanner(T.countdownGo, C.accent, 0.8)
			end
		end
		if not state.ended then
			self.timer.Text = Util.formatTime(now - state.startAt)
		end
		self.timer.TextColor3 = if state.enrage then C.bad else C.text
	end

	-- Ladeleisten und "Als Nächstes"
	for ref, panel in self.panels do
		local unit = state.units[ref]
		if unit ~= nil then
			local charge = if unit.onField and not unit.defeated then chargeNow(unit, now) else 0
			panel.chargeBar.setInstant(charge)
			panel.chargeBar.setColor(if charge >= 0.999 then C.chargeFull else C.charge)
			if panel.kind == "big" then
				if not unit.onField and not unit.defeated and (unit.enterAt or 0) > 0 then
					local dino = activeDino(unit)
					local wait = math.max((unit.enterAt or now) - now, 0)
					panel.dinoLabel.Text = string.format(T.nextIn, Util.fighterName(dino), wait)
				elseif unit.defeated then
					panel.dinoLabel.Text = T.noDinoLeft
				end
			end
		end
	end

	-- Zustände 4× pro Sekunde (abgelaufene ausblenden)
	if now - self.statusClock > 0.25 then
		self.statusClock = now
		for ref, panel in self.panels do
			local unit = state.units[ref]
			if unit ~= nil and panel.kind == "big" then
				self:_refreshStatuses(unit, panel)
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
		if now >= warning.from and now <= warning.to then
			self.blockRingStroke.Color = C.blockWindow
			self.blockButton.BackgroundColor3 = C.blockWindow
			self.blockStroke.Color = C.blockWindow
		elseif now < warning.from then
			self.blockRingStroke.Color = C.block
			self.blockButton.BackgroundColor3 = C.block:Lerp(C.buttonNeutral, pulse * 0.6)
			self.blockStroke.Color = C.block
		else
			self.blockRingStroke.Color = C.textDim
		end
		self.edgeStroke.Transparency = 0.15 + 0.5 * pulse
		if now > warning.to + 0.4 then
			self:setBlockWarning(nil)
		end
	end

	-- Super-Knopf pulsiert, wenn bereit
	if self.superReady and not self.superPending then
		self.superScale.Scale = 1 + 0.06 * math.sin(now * 8)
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

--- Kampf vorbei: Eingabeknöpfe aus.
function Hud:setEnded()
	self:setBlockWarning(nil)
	self.confirm.Visible = false
	self.forfeitButton.Visible = false
	self.blockButton.Visible = false
	self.superButton.Visible = false
	self.countdown.Visible = false
end

function Hud:destroy()
	self.bin.clean()
	self.root:Destroy()
end

return Hud
