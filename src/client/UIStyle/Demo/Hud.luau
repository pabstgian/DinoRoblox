--!strict
--[[
	UIStyle/Demo/Hud.luau – HUD-Skizze nach dem Auftrag (Kontrollpunkt Phase 1), nur Anzeige mit Beispielwerten:
	  unten links  Glück (Kleeblatt, Glückszahl, Serien-Multiplikator), darunter Münzen und Fossilien
	  links        runde Menü-Knöpfe: Store, Inventar, Index, Handel, Rebirth, Belohnungen (roter Punkt)
	  unten Mitte  grosser roter Knopf "KÄMPFEN"
	  oben         aktive Boosts mit Restzeit (Glückstrank, Server-Boost, Auto Open)
	Handy: Knöpfe 3 × 2 statt 2 × 3, alles kleiner, nichts überlappt. Öffnen: Entwickler-Schalter (Studio, F8).
	Phase 2 baut das echte HUD; diese Masse sind der Vorschlag.
]]

local UIStyle = script.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)

local Hud = {}

--- Beispielwerte der Skizze.
Hud.sample = {
	luck = 1300,
	streak = "×1,5",
	coins = 12500,
	fossils = 350,
	boosts = {
		{ icon = "potion", text = "4:32", label = "Glückstrank" },
		{ icon = "boost", text = "12:05", label = "Server-Boost" },
		{ icon = "draw", text = "28:10", label = "Auto Open" },
	},
	menu = {
		{ id = "Store", icon = "shop", label = "Store", family = "economy", badge = 0 },
		{ id = "Inventory", icon = "inventory", label = "Inventar", family = "collect", badge = 3 },
		{ id = "Index", icon = "lexicon", label = "Index", family = "collect", badge = 0 },
		{ id = "Trade", icon = "trade", label = "Handel", family = "social", badge = 1 },
		{ id = "Rebirth", icon = "rebirth", label = "Rebirth", family = "progress", badge = 0 },
		{ id = "Playtime", icon = "gift", label = "Belohnung", family = "economy", badge = 2 },
	},
}

local root: Frame? = nil

--- Masse je nach Platz (PC / Handy).
function Hud.metrics(compact: boolean): { [string]: number }
	return {
		margin = Theme.device.margin,
		button = if compact then Theme.sizes.hudSideButtonCompact else Theme.sizes.hudSideButton,
		cols = if compact then 3 else 2,
		gapX = if compact then 16 else 14, -- Handy: Platz für lange Beschriftungen
		gapY = if compact then 20 else 24, -- Platz für die Beschriftung unter dem Knopf
		currencyW = if compact then 128 else 160,
		currencyH = if compact then 34 else 40,
		luckW = if compact then 210 else 250,
		luckH = if compact then 52 else 62,
		fightW = if compact then 190 else Theme.sizes.fightButtonWidth,
		fightH = if compact then 62 else Theme.sizes.fightButtonHeight,
		boostW = if compact then 104 else 124,
		boostH = if compact then 34 else 40,
	}
end

local function build()
	local screen = Kit.screen("hud")
	local holder: Frame = Kit.new("Frame", { Name = "HudSkizze", Size = UDim2.fromScale(1, 1) }, screen)
	root = holder
	local m = Hud.metrics(Kit.isCompact())
	local s = Hud.sample

	-- unten links: Münzen und Fossilien
	Kit.currency({
		parent = holder,
		icon = "coins",
		value = s.coins,
		size = Vector2.new(m.currencyW, m.currencyH),
		anchor = Vector2.new(0, 1),
		position = UDim2.new(0, m.margin + m.currencyH * 0.3, 1, -m.margin),
	})
	Kit.currency({
		parent = holder,
		icon = "currency",
		value = s.fossils,
		size = Vector2.new(m.currencyW, m.currencyH),
		anchor = Vector2.new(0, 1),
		position = UDim2.new(0, m.margin + m.currencyH * 0.6 + m.currencyW + 8, 1, -m.margin),
	})

	-- Glück darüber (gross)
	local luckY = m.margin + m.currencyH + 10
	local luck: Frame = Kit.new("Frame", {
		Name = "Luck",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m.margin + m.luckH * 0.35, 1, -luckY),
		Size = UDim2.fromOffset(m.luckW, m.luckH),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
	}, holder)
	Kit.icon("luck", math.floor(m.luckH * 1.25), luck, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, m.luckH * 0.3, 0.5, 0),
		Rotation = -10,
		ZIndex = 3,
	})
	Kit.text({
		Name = "Value",
		text = Theme.abbreviate(s.luck),
		font = "title",
		size = math.floor(m.luckH * 0.62),
		align = "Left",
		TextColor3 = Theme.colors.luck,
		Position = UDim2.fromOffset(m.luckH * 0.95, -2),
		Size = UDim2.new(0.5, 0, 1, 0),
		ZIndex = 3,
	}, luck)
	Kit.text({
		Name = "Caption",
		text = "Glück",
		font = "text",
		size = Theme.textSize.tiny,
		align = "Left",
		Position = UDim2.new(0, m.luckH * 0.98, 1, -14),
		Size = UDim2.fromOffset(60, 12),
		ZIndex = 3,
	}, luck)
	local streak: Frame = Kit.new("Frame", {
		Name = "Streak",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(m.luckH * 1.15, m.luckH * 0.62),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = Theme.buttons.amber,
		ZIndex = 3,
	}, luck)
	Kit.text({
		Name = "Text",
		text = s.streak,
		font = "number",
		size = math.floor(m.luckH * 0.36),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
	}, streak)

	-- links: runde Menü-Knöpfe (über dem Glück)
	local rows = math.ceil(#s.menu / m.cols)
	local gridW = m.cols * m.button + (m.cols - 1) * m.gapX
	local gridH = rows * m.button + (rows - 1) * m.gapY + 14
	local menu: Frame = Kit.new("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m.margin + 4, 1, -(luckY + m.luckH + 16)),
		Size = UDim2.fromOffset(gridW, gridH),
	}, holder)
	for i, spec in s.menu do
		local col = (i - 1) % m.cols
		local row = (i - 1) // m.cols
		local b = Kit.roundButton({
			parent = menu,
			name = spec.id,
			icon = spec.icon,
			label = spec.label,
			color = (Theme.families :: any)[spec.family],
			size = m.button,
			position = UDim2.fromOffset(col * (m.button + m.gapX), row * (m.button + m.gapY)),
		})
		b.setBadge(spec.badge)
	end

	-- unten Mitte: KÄMPFEN
	Kit.button({
		parent = holder,
		name = "Fight",
		text = "KÄMPFEN",
		icon = "battle",
		color = "deny",
		size = Vector2.new(m.fightW, m.fightH),
		textSize = math.floor(m.fightH * 0.46),
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -m.margin),
	})

	-- oben: aktive Boosts
	local boosts: Frame = Kit.new("Frame", {
		Name = "Boosts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, m.margin),
		Size = UDim2.fromOffset(#s.boosts * (m.boostW + 10), m.boostH + 16),
		list = { dir = "H", gap = 10, ha = "Center" },
	}, holder)
	for i, spec in s.boosts do
		local pill: Frame = Kit.new("Frame", {
			Name = "Boost" .. i,
			Size = UDim2.fromOffset(m.boostW, m.boostH),
			LayoutOrder = i,
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
			gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
		}, boosts)
		Kit.icon(spec.icon, math.floor(m.boostH * 1.05), pill, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, m.boostH * 0.4, 0.5, 0),
			ZIndex = 3,
		})
		Kit.text({
			Name = "Time",
			text = spec.text,
			font = "number",
			size = math.floor(m.boostH * 0.55),
			Position = UDim2.fromOffset(m.boostH * 0.85, 0),
			Size = UDim2.new(1, -m.boostH * 0.9, 1, 0),
			ZIndex = 3,
		}, pill)
	end
end

function Hud.open()
	if root == nil then
		build()
	end
	local r = root
	if r then
		r.Visible = true
	end
end

function Hud.close()
	local r = root
	if r then
		r.Visible = false
	end
end

function Hud.isOpen(): boolean
	local r = root
	return r ~= nil and r.Visible
end

function Hud.toggle()
	if Hud.isOpen() then
		Hud.close()
	else
		Hud.open()
	end
end

return Hud
