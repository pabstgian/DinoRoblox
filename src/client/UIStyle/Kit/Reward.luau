--!strict
--[[
	UIStyle/Kit/Reward.luau – Belohnungs-Fenster (13.12.2026, Wunsch des Nutzers: "alle Belohnungsfenster simpel,
	schön und in unserem Stil").

	Eine Tafel (Kit.panel, Band "dialogs") mit Kopfleiste in Familienfarbe, Blatt-Deko und Abdunkeln. Darin:
	Lichtstrahlen, die sich drehen, ein grosses Belohnungs-Icon, das aufspringt, die Menge gross und darunter
	ein kurzer Name. Mehrere Belohnungen: Kacheln nebeneinander. Ein Knopf "Super!" schliesst; ohne Klick
	schliesst sich das Fenster nach `autoClose` Sekunden. Kommen mehrere Belohnungen schnell nacheinander, stehen
	sie in einer Warteschlange und erscheinen nacheinander.

	    Kit.reward({ title = "BELOHNUNG!", items = { { icon = "coins", amount = "+2'500", label = "Münzen" } } })
	    Kit.reward({ title = "ABGEHOLT!", texts = { "+2'500 Münzen", "Glückstrank: +5 Min." } })
	    Kit.rewardItem("+50 Fossilien") --> { icon = "currency", amount = "+50", label = "Fossilien" }

	opts: title, icon (Kopfleiste, Standard "gift"), family (Standard "amber"), items | texts | rewards (Config-Liste
	      { text, icon } wie Config/IndexRewards und Config/Group), text (Unterzeile),
	      buttonText ("Super!"), autoClose (Sekunden, Standard 8; 0 = nur Knopf), sound ("claim"), onClose().
]]

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Button = require(script.Parent.Button)
local Panel = require(script.Parent.Panel)
local Theme = require(script.Parent.Parent.Theme)

local Reward = {}

local SETTINGS = {
	autoClose = 8,
	maxItems = 6,
	maxQueue = 6,
	raySpeed = 22, -- Grad pro Sekunde
	single = { width = 440, height = 330, icon = 128 },
	tile = { width = 128, height = 150, icon = 70, gap = 12 },
	multiHeight = 280,
}

--- Icon je Stichwort im Text (Reihenfolge = Vorrang). Nur Namen aus Config/UiIcons.
local KEYWORDS: { { string } } = {
	{ "münze", "coins" },
	{ "coin", "coins" },
	{ "fossil", "currency" },
	{ "glückstrank", "luckPotion" },
	{ "trank", "potion" },
	{ "potion", "potion" },
	{ "glück", "luck" },
	{ "xp", "xp" },
	{ "erfahrung", "xp" },
	{ "triple", "pack" },
	{ "auto", "draw" },
	{ "schnell", "speed" },
	{ "pass", "pass" },
	{ "boost", "boost" },
	{ "ei ", "egg" },
	{ "ei:", "egg" },
	{ "inventar", "inventory" },
	{ "troph", "trophy" },
	{ "dino", "dino" },
	{ "lexikon", "lexicon" },
	{ "titel", "trophy" },
	{ "rang", "trophy" },
}

--- Farbe der Menge je Icon (Münzen gold, Fossilien hell, sonst weiss).
local function amountColor(icon: string): Color3
	if icon == "coins" then
		return Theme.colors.coins
	elseif icon == "luck" then
		return Theme.colors.luck
	end
	return Theme.colors.text
end

export type Item = { icon: string, amount: string?, label: string? }

--- Macht aus einem Text des Servers ("+2'500 Münzen", "Glückstrank: +5 Min.") eine Belohnung.
function Reward.item(text: string): Item
	local clean = string.gsub(text, "^%s+", "")
	-- führende Emojis/Zeichen weg (z. B. "🏆 ")
	clean = string.gsub(clean, "^[\240-\244][\128-\191]*%s*", "")
	clean = string.gsub(clean, "×", "x")
	local lower = string.lower(clean)
	local icon = "gift"
	for _, pair in KEYWORDS do
		if string.find(lower, pair[1], 1, true) then
			icon = pair[2]
			break
		end
	end
	-- "+2'500 Münzen" / "2x Glück" / "1× Dino": Zahl vorn = Menge
	local amount, rest = string.match(clean, "^([%+%-]?%d[%d'%.,]*%s*[KMBT]?[xX]?)%s+(.+)$")
	if amount and rest then
		return { icon = icon, amount = amount, label = rest }
	end
	-- "Glückstrank: +5 Min." -> Menge hinten
	local head, tail = string.match(clean, "^(.-):%s*(.+)$")
	if head and tail and #tail <= 16 then
		return { icon = icon, amount = tail, label = head }
	end
	return { icon = icon, amount = nil, label = clean }
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

--- Strahlen hinter einem Icon (dreht sich, solange das Fenster lebt).
local function rays(parent: GuiObject, size: number, center: UDim2, zIndex: number)
	local holder: Frame = Base.new("Frame", {
		Name = "RayHolder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(size, size),
		ZIndex = zIndex,
	}, parent)
	local count = 8
	for i = 1, count do
		local bar: Frame = Base.new("Frame", {
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.16, 1),
			Rotation = (i - 1) * 180 / count,
			BackgroundColor3 = Theme.colors.accent, -- Bernstein: auf dem Mint-Hintergrund sichtbar
			BackgroundTransparency = 0,
			ZIndex = zIndex,
		}, holder)
		Base.gradient(bar, {
			rotation = 90,
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
	-- weicher Lichthof in der Mitte
	local glow: Frame = Base.new("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.62),
		BackgroundColor3 = Theme.colors.accent,
		BackgroundTransparency = 0.6,
		ZIndex = zIndex,
		corner = 999,
	}, holder)
	Fx.spin(holder, SETTINGS.raySpeed, holder)
	Fx.pulse(glow, "BackgroundTransparency", 0.5, 0.78, 0.8)
	return holder
end

--- Text mit Menge (gross) und Name (klein).
local function amountAndLabel(parent: Instance, item: Item, y: number, amountSize: number, labelSize: number, zIndex: number)
	local hasAmount = item.amount ~= nil and item.amount ~= ""
	if hasAmount then
		local label = Base.text({
			Name = "Amount",
			text = item.amount,
			font = "number",
			size = amountSize,
			color = amountColor(item.icon),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.new(1, -12, 0, amountSize + 4),
			TextScaled = true,
			ZIndex = zIndex,
		}, parent)
		Base.new("UITextSizeConstraint", { MaxTextSize = amountSize }, label)
	end
	local label = Base.text({
		Name = "Label",
		text = item.label or "",
		font = "title",
		size = labelSize,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if hasAmount then y + amountSize + 4 else y + 6),
		Size = UDim2.new(1, -12, 0, if hasAmount then labelSize + 6 else (labelSize + 6) * 2),
		TextWrapped = true,
		TextScaled = true, -- lange Namen werden kleiner statt abgeschnitten
		ZIndex = zIndex,
	}, parent)
	Base.new("UITextSizeConstraint", { MaxTextSize = labelSize, MinTextSize = 9 }, label)
end

local function buildSingle(body: Frame, item: Item, subtitle: string?)
	local S = SETTINGS.single
	local art: Frame = Base.new("Frame", {
		Name = "Art",
		Size = UDim2.new(1, 0, 0, S.icon + 20),
		ZIndex = 5,
		ClipsDescendants = false,
	}, body)
	rays(art, S.icon * 1.9, UDim2.fromScale(0.5, 0.5), 5)
	local icon = Button.icon(item.icon, S.icon, art, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 7,
	})
	Fx.pop(icon, 0.2, 0.45)
	Fx.pulse(icon, "Rotation", -6, 6, 0.9)
	local labelTop = S.icon + 20
	amountAndLabel(body, item, labelTop, Theme.textSize.huge, Theme.textSize.large, 8)
	if subtitle and subtitle ~= "" then
		-- direkt unter dem Namen (Menge + Name = huge + 4 + large + 6)
		local y = labelTop + Theme.textSize.huge + 4 + Theme.textSize.large + 10
		Base.text({
			Name = "Subtitle",
			text = subtitle,
			size = Theme.textSize.body,
			color = Theme.colors.text,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.new(1, -24, 0, 22),
			TextWrapped = true,
			ZIndex = 8,
		}, body)
	end
end

local function buildMany(body: Frame, items: { Item }, subtitle: string?)
	local T = SETTINGS.tile
	local row: Frame = Base.new("Frame", {
		Name = "Row",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.new(1, -16, 0, T.height),
		ZIndex = 5,
		list = { dir = "H", gap = T.gap, ha = "Center", va = "Center" },
	}, body)
	for i, item in items do
		local tile: Frame = Base.new("Frame", {
			Name = "Tile" .. i,
			Size = UDim2.fromOffset(T.width, T.height),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0,
			LayoutOrder = i,
			ZIndex = 5,
			ClipsDescendants = true,
			corner = Theme.corner.card,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
		}, row)
		rays(tile, T.width * 1.3, UDim2.new(0.5, 0, 0, T.icon / 2 + 12), 5)
		local icon = Button.icon(item.icon, T.icon, tile, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, T.icon / 2 + 12),
			ZIndex = 7,
		})
		amountAndLabel(tile, item, T.icon + 18, 28, 16, 8)
		-- nacheinander aufspringen
		local scale = Base.uiScale(tile, "Pop")
		scale.Scale = 0
		task.delay(0.08 * i, function()
			if tile.Parent then
				Fx.pop(tile, 0.3, 0.35)
				Fx.pop(icon, 0.4, 0.4)
			end
		end)
	end
	if subtitle and subtitle ~= "" then
		Base.text({
			Name = "Subtitle",
			text = subtitle,
			size = Theme.textSize.body,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, T.height + 22),
			Size = UDim2.new(1, -24, 0, 22),
			TextWrapped = true,
			ZIndex = 8,
		}, body)
	end
end

---------------------------------------------------------------------------
-- Warteschlange
---------------------------------------------------------------------------

local queue: { { [string]: any } } = {}
local showing = false
local current: Instance? = nil -- Tafel des offenen Fensters (wird es von aussen zerstört, läuft die Schlange weiter)
local showNext: () -> ()

local function present(opts: { [string]: any })
	local items: { Item } = {}
	if type(opts.items) == "table" then
		for _, it in opts.items do
			if type(it) == "table" then
				table.insert(items, {
					icon = tostring(it.icon or "gift"),
					amount = if it.amount ~= nil then tostring(it.amount) else nil,
					label = if it.label ~= nil then tostring(it.label) else nil,
				})
			end
		end
	end
	if type(opts.rewards) == "table" then
		for _, r in opts.rewards do
			if type(r) == "table" and type(r.text or r.label) == "string" then
				local it = Reward.item(r.text or r.label)
				if type(r.icon) == "string" and r.icon ~= "" then
					it.icon = r.icon
				end
				table.insert(items, it)
			end
		end
	end
	if type(opts.texts) == "table" then
		for _, text in opts.texts do
			if type(text) == "string" and text ~= "" then
				table.insert(items, Reward.item(text))
			end
		end
	end
	local extra = 0
	while #items > SETTINGS.maxItems do
		table.remove(items)
		extra += 1
	end
	if #items == 0 then
		showing = false
		showNext()
		return
	end
	local subtitle: string? = opts.text
	if extra > 0 then
		subtitle = (if subtitle then subtitle .. " " else "") .. `(+{extra} weitere)`
	end

	local single = #items == 1
	local T = SETTINGS.tile
	local width = if single then SETTINGS.single.width else math.max(440, #items * (T.width + T.gap) + 40)
	local height = if single then SETTINGS.single.height else SETTINGS.multiHeight
	if subtitle then
		height += if single then 30 else 26
	end

	local panel: any = nil
	local closed = false
	local function finish()
		if closed then
			return
		end
		closed = true
		if panel.isOpen() then
			panel.close()
		end
		task.delay(Theme.anim.closeTime + 0.05, function()
			panel.destroy()
			if type(opts.onClose) == "function" then
				task.spawn(opts.onClose)
			end
			showing = false
			showNext()
		end)
	end
	panel = Panel.new({
		name = "Reward",
		title = opts.title or "BELOHNUNG!",
		icon = opts.icon or "gift",
		family = opts.family or "amber",
		band = "dialogs",
		size = Vector2.new(width, height),
		closeOnDim = true,
		footer = {
			{
				text = opts.buttonText or "Super!",
				icon = "check",
				color = "confirm",
				sound = "click",
				size = Vector2.new(210, Theme.sizes.buttonHeight),
				onClick = finish,
			},
		},
		onClose = function()
			finish()
		end,
	})
	current = panel.holder
	if single then
		buildSingle(panel.body, items[1], subtitle)
	else
		buildMany(panel.body, items, subtitle)
	end
	panel.open()
	Base.sound(opts.sound or "claim")
	local seconds = if type(opts.autoClose) == "number" then opts.autoClose else SETTINGS.autoClose
	if seconds > 0 then
		task.delay(seconds, finish)
	end
end

showNext = function()
	if showing and current ~= nil and current.Parent == nil then
		showing = false
	end
	if showing then
		return
	end
	local opts = table.remove(queue, 1)
	if opts == nil then
		return
	end
	showing = true
	local ok, err = pcall(present, opts)
	if not ok then
		warn(`[Kit.reward] {err}`)
		showing = false
		showNext()
	end
end

--- Zeigt ein Belohnungs-Fenster (oder reiht es ein, wenn gerade eins offen ist). Siehe Kopf der Datei.
function Reward.show(opts: { [string]: any })
	if type(opts) ~= "table" then
		return
	end
	if #queue >= SETTINGS.maxQueue then
		table.remove(queue, 1)
	end
	table.insert(queue, opts)
	showNext()
end

return Reward
