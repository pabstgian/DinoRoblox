--!strict
--[[
	BattleUIController/Hud.luau – Anzeige während des Kampfes (Agent 26).

	- Oben links die eigene Einheit, oben rechts der (erste) Gegner, gross: Name, Dino, Level,
	  HP-Leiste mit Nachlauf, Spezial-Ladeleiste, Super-Leiste, Team-Reihenfolge (aktiv, K.O.,
	  "Als Nächstes"), Zustände. Weitere Einheiten (Boss-Raid: Mitspieler) klein darunter.
	- Oben Mitte: Kampfzeit, Modus und Arena, K.O.-Reihenfolge (Liste), Knopf "Aufgeben".
	- Mitte: Countdown, Banner (K.O., Super, Raserei, Kombo-Ergebnis), Schadenszahlen.
	- Unten rechts: BLOCK-Knopf mit Zeit-Ring (schliesst sich genau beim Einschlag, grün im
	  Block-Fenster aus Rules.blockWindow) und rotem Bildschirmrand bei der Vorwarnung.
	- Unten links: SUPER-Knopf (füllt sich mit der Super-Leiste, leuchtet wenn voll).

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

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------

function Hud:_bigPanel(unit: any, parent: Instance, order: number): any
	local isAlly = unit.side == self.state.yourSide
	local frame: Frame = Util.create("Frame", {
		Name = "Unit" .. unit.ref,
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.2,
		Size = UDim2.fromScale(1, 0.48),
		LayoutOrder = order,
		Parent = parent,
	})
	Util.corner(frame, 12)
	Util.stroke(frame, if isAlly then C.ally else C.enemy, 2, 0.2)
	Util.sizeLimit(frame, Vector2.new(200, 92), Vector2.new(430, 165))
	Util.padding(frame, 6)
	Util.list(frame, Enum.FillDirection.Vertical, 0)

	local header = rowFrame(frame, 0.16, 1)
	local owner = Util.label("", {
		Size = UDim2.fromScale(0.6, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if isAlly then C.ally else C.enemy,
		Parent = header,
	}, TS.small)
	local tag = Util.label("", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.4, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.textDim,
		Parent = header,
	}, TS.small)

	local dinoRow = rowFrame(frame, 0.17, 2)
	local dinoLabel = Util.label("", {
		Font = Settings.fonts.title,
		Size = UDim2.fromScale(0.74, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = dinoRow,
	}, TS.normal)
	local levelLabel = Util.label("", {
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.26, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = dinoRow,
	}, TS.normal)

	local hpRow = rowFrame(frame, 0.22, 3)
	local hpBar = Util.bar({
		color = C.hpHigh,
		trail = C.hpTrail,
		text = true,
		size = UDim2.fromScale(1, 0.86),
		position = UDim2.fromScale(0, 0.07),
		maxText = TS.normal,
		parent = hpRow,
	})

	local chargeRow = rowFrame(frame, 0.11, 4)
	local chargeBar = Util.bar({
		color = C.charge,
		text = true,
		size = UDim2.fromScale(1, 0.8),
		position = UDim2.fromScale(0, 0.1),
		corner = 4,
		maxText = 11,
		parent = chargeRow,
	})
	if chargeBar.label ~= nil then
		chargeBar.label.Text = T.special
	end

	local superRow = rowFrame(frame, 0.11, 5)
	local superBar = Util.bar({
		color = C.super,
		text = true,
		size = UDim2.fromScale(1, 0.8),
		position = UDim2.fromScale(0, 0.1),
		corner = 4,
		maxText = 11,
		parent = superRow,
	})

	local pipRow = rowFrame(frame, 0.13, 6)
	Util.list(pipRow, Enum.FillDirection.Horizontal, 4)
	local pips = {}
	for index, dino in unit.dinos do
		local pip: Frame = Util.create("Frame", {
			Name = "Pip" .. index,
			BackgroundColor3 = C.panelLight,
			Size = UDim2.new(1 / math.max(#unit.dinos, 3), -4, 1, 0),
			LayoutOrder = index,
			Parent = pipRow,
		})
		Util.corner(pip, 6)
		local stroke = Util.stroke(pip, Util.rarityColor(dino.rarity), 1.5, 0.3)
		local label = Util.label(`{index} {shortName(Util.fighterName(dino), 10)}`, {
			Size = UDim2.fromScale(1, 1),
			Parent = pip,
		}, 12)
		Util.padding(pip, 2)
		pips[index] = { frame = pip, stroke = stroke, label = label }
	end

	local statusRow = rowFrame(frame, 0.1, 7)
	Util.list(statusRow, Enum.FillDirection.Horizontal, 3)

	return {
		kind = "big",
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
	local frame: Frame = Util.create("Frame", {
		Name = "Unit" .. unit.ref,
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0.25,
		Size = UDim2.fromScale(0.78, 0.15),
		LayoutOrder = order,
		Parent = parent,
	})
	Util.corner(frame, 8)
	Util.stroke(frame, if isAlly then C.ally else C.enemy, 1.5, 0.35)
	Util.sizeLimit(frame, Vector2.new(150, 38), Vector2.new(320, 62))
	Util.padding(frame, 4)
	Util.list(frame, Enum.FillDirection.Vertical, 0)
	local line = rowFrame(frame, 0.48, 1)
	local dinoLabel = Util.label("", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = line,
	}, TS.small)
	local hpRow = rowFrame(frame, 0.32, 2)
	local hpBar = Util.bar({ color = C.hpHigh, trail = C.hpTrail, size = UDim2.fromScale(1, 0.9), corner = 4, parent = hpRow })
	local chargeRow = rowFrame(frame, 0.2, 3)
	local chargeBar = Util.bar({ color = C.charge, size = UDim2.fromScale(1, 0.8), position = UDim2.fromScale(0, 0.2), corner = 3, parent = chargeRow })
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

	-- Bildschirmrand für die Block-Vorwarnung
	local edge: Frame = Util.create("Frame", {
		Name = "WarningEdge",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 1,
		Parent = root,
	})
	self.edgeStroke = Util.stroke(edge, C.block, Settings.block.edgeThickness, 0.3)
	self.edge = edge

	-- Spalten
	local left: Frame = Util.create("Frame", {
		Name = "Left",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 10),
		Size = UDim2.fromScale(0.37, 0.62),
		ZIndex = 2,
		Parent = root,
	})
	Util.list(left, Enum.FillDirection.Vertical, 6)
	local right: Frame = Util.create("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromScale(0.37, 0.62),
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

	-- Mitte oben: Zeit, Modus, K.O.-Liste, Aufgeben
	local center: Frame = Util.create("Frame", {
		Name = "Center",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromScale(0.2, 0.34),
		ZIndex = 2,
		Parent = root,
	})
	Util.list(center, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Center)
	self.timer = Util.label("0:00", {
		Font = Settings.fonts.number,
		Size = UDim2.fromScale(1, 0.2),
		TextStrokeTransparency = 0.4,
		LayoutOrder = 1,
		Parent = center,
	}, TS.heading + 6)
	self.subtitle = Util.label(`{Util.modeName(self.state.mode)} · {Util.arenaName(self.state.arena)}`, {
		Size = UDim2.fromScale(1, 0.1),
		TextColor3 = C.textDim,
		TextStrokeTransparency = 0.6,
		LayoutOrder = 2,
		Parent = center,
	}, TS.small)
	self.forfeitButton = Util.button(T.forfeit, {
		BackgroundColor3 = C.buttonBad,
		Size = UDim2.fromScale(0.7, 0.12),
		LayoutOrder = 3,
		Parent = center,
	}, function()
		self:_confirmForfeit()
	end, TS.small)
	Util.sizeLimit(self.forfeitButton, Vector2.new(90, 26), Vector2.new(170, 40))
	local feedFrame: Frame = Util.create("Frame", {
		Name = "Feed",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1.6, 0.5),
		LayoutOrder = 4,
		Parent = center,
	})
	Util.list(feedFrame, Enum.FillDirection.Vertical, 1, Enum.HorizontalAlignment.Center)
	self.feedFrame = feedFrame

	-- Banner und Countdown
	self.banner = Util.label("", {
		Name = "Banner",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.7, 0.13),
		TextStrokeTransparency = 0.1,
		Visible = false,
		ZIndex = 40,
		Parent = root,
	}, TS.banner)
	self.bannerScale = Util.create("UIScale", { Parent = self.banner })
	self.subBanner = Util.label("", {
		Name = "SubBanner",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromScale(0.6, 0.06),
		TextStrokeTransparency = 0.2,
		Visible = false,
		ZIndex = 40,
		Parent = root,
	}, TS.heading)
	self.countdown = Util.label("", {
		Name = "Countdown",
		Font = Settings.fonts.number,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.3, 0.25),
		TextStrokeTransparency = 0.1,
		Visible = false,
		ZIndex = 41,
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

	-- BLOCK
	local block: TextButton = Util.create("TextButton", {
		Name = "Block",
		AutoButtonColor = false,
		BackgroundColor3 = C.buttonNeutral,
		BackgroundTransparency = 0.1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.fromScale(Settings.block.buttonScale, Settings.block.buttonScale),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Font = Settings.fonts.title,
		Text = T.block,
		TextColor3 = C.text,
		TextScaled = true,
		ZIndex = 50,
		Parent = root,
	})
	Util.round(block)
	-- Fehler-Runde C: kein allgemeiner Klick-Sound (SoundController-Haken), Block hat eigene Sounds.
	block:SetAttribute("AutoClickSound", false)
	self.blockStroke = Util.stroke(block, C.text, 3, 0.2)
	Util.create("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 10, Parent = block })
	Util.create("UIPadding", {
		PaddingTop = UDim.new(0.3, 0),
		PaddingBottom = UDim.new(0.3, 0),
		PaddingLeft = UDim.new(0.12, 0),
		PaddingRight = UDim.new(0.12, 0),
		Parent = block,
	})
	self.blockScale = Util.create("UIScale", { Parent = block })
	local ring: Frame = Util.create("Frame", {
		Name = "TimingRing",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Settings.block.ringScale, Settings.block.ringScale),
		Visible = false,
		ZIndex = 51,
		Parent = block,
	})
	Util.round(ring)
	self.blockRingStroke = Util.stroke(ring, C.block, 5)
	self.blockRing = ring
	if showKeys then
		Util.label(`[{Settings.keyHints.block}]`, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 2),
			Size = UDim2.new(1, 0, 0, 18),
			TextColor3 = C.textDim,
			TextStrokeTransparency = 0.5,
			ZIndex = 52,
			Parent = block,
		}, 14)
	end
	block.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			self:pressBlock()
		end
	end)
	self.blockButton = block

	self.blockResultLabel = Util.label("", {
		Name = "BlockResult",
		Font = Settings.fonts.title,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1 - Settings.block.buttonScale, -30),
		Size = UDim2.fromScale(0.3, 0.06),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0.2,
		Visible = false,
		ZIndex = 52,
		Parent = root,
	}, TS.heading)

	-- SUPER
	local super: TextButton = Util.create("TextButton", {
		Name = "Super",
		AutoButtonColor = false,
		BackgroundColor3 = C.text,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.fromScale(Settings.superButtonScale, Settings.superButtonScale),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Font = Settings.fonts.title,
		Text = T.super,
		TextColor3 = C.text,
		TextScaled = true,
		TextStrokeTransparency = 0.3,
		ZIndex = 50,
		Parent = root,
	})
	Util.round(super)
	-- Fehler-Runde C: kein allgemeiner Klick-Sound (SoundController-Haken), Super hat eigene Sounds.
	super:SetAttribute("AutoClickSound", false)
	self.superStroke = Util.stroke(super, C.super, 3, 0.2)
	Util.create("UITextSizeConstraint", { MaxTextSize = 28, MinTextSize = 10, Parent = super })
	Util.create("UIPadding", {
		PaddingTop = UDim.new(0.3, 0),
		PaddingBottom = UDim.new(0.3, 0),
		PaddingLeft = UDim.new(0.12, 0),
		PaddingRight = UDim.new(0.12, 0),
		Parent = super,
	})
	self.superGradient = Util.create("UIGradient", { Rotation = 270, Parent = super })
	self.superScale = Util.create("UIScale", { Parent = super })
	if showKeys then
		Util.label(`[{Settings.keyHints.super}]`, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 2),
			Size = UDim2.new(1, 0, 0, 18),
			TextColor3 = C.textDim,
			TextStrokeTransparency = 0.5,
			ZIndex = 52,
			Parent = super,
		}, 14)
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
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 80,
		Parent = self.root,
	})
	overlay:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	local box: Frame = Util.create("Frame", {
		BackgroundColor3 = C.window,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.36),
		ZIndex = 81,
		Parent = overlay,
	})
	Util.corner(box, 14)
	Util.stroke(box, C.buttonBad, 2)
	Util.sizeLimit(box, Vector2.new(260, 150), Vector2.new(480, 230))
	Util.padding(box, 12)
	Util.label(T.forfeitQuestion, {
		Size = UDim2.fromScale(1, 0.58),
		ZIndex = 82,
		Parent = box,
	}, TS.normal)
	Util.button(T.yes, {
		BackgroundColor3 = C.buttonBad,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(0.47, 0.32),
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
		Size = UDim2.fromScale(0.47, 0.32),
		ZIndex = 82,
		Parent = box,
	}, function()
		overlay.Visible = false
	end)
	self.confirm = overlay
end

function Hud:_confirmForfeit()
	if self.state.ended then
		return
	end
	self.confirm.Visible = true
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
		panel.owner.Text = ownerName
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
					pip.label.Text = `{index} {T.ko}`
					pip.stroke.Transparency = 0.7
				else
					pip.frame.BackgroundColor3 = if isActive then C.panelLight else C.panel
					pip.label.TextColor3 = if isActive then C.text else C.textDim
					pip.label.Text = `{index} {shortName(Util.fighterName(entry), 10)}`
					pip.stroke.Transparency = if isActive then 0 else 0.5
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
	panel.superBar.set(value / maxCharge, if ready then T.superReady else T.super)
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
			local chip: Frame = Util.create("Frame", {
				BackgroundColor3 = if def.good then C.statusGood else C.statusBad,
				Size = UDim2.fromScale(1 / H.maxStatusChips, 1),
				SizeConstraint = Enum.SizeConstraint.RelativeXY,
				LayoutOrder = order,
				Parent = panel.statusRow,
			})
			Util.corner(chip, 4)
			Util.label(text, { Size = UDim2.fromScale(1, 1), Parent = chip }, 11)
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
	self.superButton.Text = if ready then T.superBanner else `{T.super}\n{math.floor(f * 100 + 0.5)} %`
	self.superStroke.Color = if ready then C.superFull else C.super
	self.superStroke.Transparency = if ready then 0 else 0.4
	self.superReady = ready
	if not ready then
		self.superPending = false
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
	Block-Vorwarnung (Ereignis BlockWarning). warning = { attackerRef, impactAt, isSuper } oder nil.
	Block-Fenster: Rules.blockWindow(impactAt).
]]
function Hud:setBlockWarning(warning: any)
	if warning == nil then
		self.warning = nil
		self.edge.Visible = false
		self.blockRing.Visible = false
		self.blockButton.BackgroundColor3 = C.buttonNeutral
		self.blockStroke.Color = C.text
		return
	end
	local from, to = Rules.blockWindow(warning.impactAt)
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
	label.TextTransparency = 0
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
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.1
	banner.Visible = true
	self.bannerScale.Scale = 0.4
	Util.tween(self.bannerScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds or H.bannerSeconds, function()
		if self.bannerToken ~= token or banner.Parent == nil then
			return
		end
		Util.tween(banner, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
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
	label.TextTransparency = 0
	label.Visible = true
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
		Size = UDim2.fromScale(1, 1 / H.feedLines),
		TextColor3 = color or C.text,
		TextStrokeTransparency = 0.4,
		Parent = self.feedFrame,
	}, TS.small)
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
			text = `{text}\n{T.blockedTag}`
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
		Size = UDim2.fromOffset(260, size * 2.2),
		TextColor3 = color,
		TextStrokeTransparency = 0.05,
		ZIndex = 31,
		Parent = self.numbers,
	}, size)
	local scale: UIScale = Util.create("UIScale", { Scale = 0.5, Parent = label })
	Util.tween(scale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
	Util.tween(label, H.damageNumberSeconds, {
		Position = UDim2.fromOffset(point.X + jitter, point.Y - H.damageNumberRise),
	})
	Util.tween(label, H.damageNumberSeconds * 0.5, {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}, Enum.EasingStyle.Quad, Enum.EasingDirection.In, H.damageNumberSeconds * 0.5)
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
