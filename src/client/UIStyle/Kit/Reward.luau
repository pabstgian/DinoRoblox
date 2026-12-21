--!strict
--[[
	UIStyle/Kit/Reward.luau – Belohnungs-Fenster (13.12.2026, Wunsch des Nutzers: "alle Belohnungsfenster simpel,
	schön und in unserem Stil").

	Eine Tafel (Kit.panel, Band "dialogs") mit Kopfleiste in Familienfarbe, Blatt-Deko und Abdunkeln. Darin:
	Ein grosses Belohnungs-Icon im sanften, funkelnden Licht, die Menge gross und darunter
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
	single = { width = 440, height = 352, icon = 128, amount = 42 },
	tile = { width = 128, height = 150, icon = 70, gap = 12 },
	multiHeight = 280,
}

--- Icon je Stichwort im Text (Reihenfolge = Vorrang). Nur Namen aus Config/UiIcons.
local KEYWORDS: { { string } } = {
	{ "münze", "coins" },
	{ "coin", "coins" },
	{ "fossil", "currency" },
	{ "glückstrank x10", "luckPotion10" },
	{ "luck potion x10", "luckPotion10" },
	{ "luck potion ×10", "luckPotion10" },
	{ "glückstrank x5", "luckPotion5" },
	{ "luck potion x5", "luckPotion5" },
	{ "luck potion ×5", "luckPotion5" },
	{ "glückstrank", "luckPotion" },
	{ "luck potion", "luckPotion" },
	{ "trank", "potion" },
	{ "potion", "potion" },
	{ "glück", "luck" },
	{ "luck", "luck" },
	{ "xp", "xp" },
	{ "erfahrung", "xp" },
	{ "experience", "xp" },
	{ "triple", "pack" },
	{ "auto", "draw" },
	{ "schnell", "speed" },
	{ "fast", "speed" },
	{ "pass", "pass" },
	{ "boost", "boost" },
	{ "ei ", "egg" },
	{ "ei:", "egg" },
	{ "egg", "egg" },
	{ "inventar", "inventory" },
	{ "troph", "trophy" },
	{ "dino", "dino" },
	{ "lexikon", "lexicon" },
	{ "index", "lexicon" },
	{ "titel", "trophy" },
	{ "title", "trophy" },
	{ "rang", "trophy" },
	{ "rank", "trophy" },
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

-- Die Farbe kommt vom Gewinn. Truhen, Münzen und Geschenke leuchten in Gold.
local tintByIcon: { [string]: Color3 } = {
	currency = Color3.fromHex("55DFFB"),
	luck = Theme.colors.luck,
	luckPotion = Theme.colors.luck,
	luckPotion5 = Color3.fromHex("71C2FF"),
	potion = Color3.fromHex("B584FF"),
	xp = Color3.fromHex("71C2FF"),
}

local function glowColor(icon: string): Color3
	return tintByIcon[icon] or Color3.fromHex("FFAD32")
end

local function artwork(parent: Frame, item: Item, single: boolean): GuiObject
	local size = if single then SETTINGS.single.icon else SETTINGS.tile.icon
	local position = UDim2.new(0.5, 0, 0, size / 2 + 12)
	local light = Fx.aura(parent, {
		color = glowColor(item.icon),
		zIndex = 5,
		strength = if single then 0.84 else 0.69,
		stars = if single then 6 else 4,
	})
	light.Position = position
	light.Size = if single then UDim2.fromOffset(284, 176) else UDim2.fromOffset(SETTINGS.tile.width, 94)
	local artKey = if item.icon == "pack" then "chestGold" else item.icon
	return Button.icon(artKey, size, parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		ZIndex = 7,
	})
end

--- Text mit Menge (gross) und Name (klein).
local function amountAndLabel(parent: Frame, item: Item, y: number, amountSize: number, labelSize: number)
	local hasAmount = item.amount ~= nil and item.amount ~= ""
	if hasAmount then
		Base.text({
			Name = "Amount",
			text = item.amount,
			font = "number",
			size = amountSize,
			color = amountColor(item.icon),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.new(1, -12, 0, amountSize),
			TextScaled = true,
			ZIndex = 8,
		}, parent)
	end
	-- Die Zeilenhöhe skaliert mit der Tafel. Ein fixes Pixel-Limit machte Namen auf grossen Displays winzig.
	local nameHeight = if hasAmount then math.max(20, labelSize) else labelSize + 10
	Base.text({
		Name = "Label",
		text = item.label or "",
		font = "title",
		size = labelSize,
		color = if hasAmount then Theme.colors.textDim else Theme.colors.text,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if hasAmount then y + amountSize + 4 else y + math.floor(amountSize * 0.5)),
		Size = UDim2.new(1, -12, 0, nameHeight),
		TextWrapped = true,
		TextScaled = true, -- lange Namen werden kleiner statt abgeschnitten
		ZIndex = 8,
	}, parent)
end

local artHeight = SETTINGS.single.icon + 24
local singleHeight = artHeight + SETTINGS.single.amount + Theme.textSize.large + 10

local function buildSingle(body: Frame, item: Item)
	local art: Frame = Base.new("Frame", {
		Name = "Art",
		Size = UDim2.new(1, 0, 0, artHeight),
		ZIndex = 5,
	}, body)
	local icon = artwork(art, item, true)
	Fx.pop(icon, 0.68, 0.36)
	local center = icon.Position
	Fx.animate(icon, function(now)
		icon.Position = center + UDim2.fromScale(0, 0.014 * math.sin(now * 2.1))
	end)
	amountAndLabel(body, item, artHeight, SETTINGS.single.amount, Theme.textSize.large)
end

local function buildMany(body: Frame, items: { Item })
	local T = SETTINGS.tile
	local row: Frame = Base.new("Frame", {
		Name = "Row",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, T.height),
		ZIndex = 5,
		list = { dir = "H", gap = T.gap, ha = "Center", va = "Center" },
	}, body)
	for i, item in items do
		-- Feste Plätze verhindern, dass die Nachbarkacheln beim Öffnen verrutschen.
		local slot = Base.new("Frame", {
			Name = "Slot" .. i,
			Size = UDim2.fromOffset(T.width, T.height),
			LayoutOrder = i,
			ZIndex = 5,
		}, row)
		local tile: Frame = Base.new("Frame", {
			Name = "Tile" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(T.width, T.height),
			BackgroundColor3 = Theme.colors.white,
			gradient = { top = Theme.colors.panelTop:Lerp(glowColor(item.icon), 0.17), bottom = Theme.colors.field },
			BackgroundTransparency = 0,
			ZIndex = 5,
			ClipsDescendants = true,
			corner = Theme.corner.card,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
		}, slot)
		local icon = artwork(tile, item, false)
		amountAndLabel(tile, item, T.icon + 18, 26, 17)
		-- nacheinander aufspringen
		local scale = Base.uiScale(tile, "Pop")
		scale.Scale = 0
		task.delay(0.08 * i, function()
			if tile.Parent then
				Fx.pop(tile, 0.82, 0.3)
				Fx.pop(icon, 0.62, 0.36)
			end
		end)
	end
end

-- Die Tafel kann beim Drehen des Handys schrumpfen. Alle Motive und Beschriftungen
-- zusammen einpassen, damit Menge und Unterzeile über dem Knopf bleiben.
local function buildContent(panel: Panel.PanelHandle, items: { Item }, subtitle: string?)
	local single = #items == 1
	local tile = SETTINGS.tile
	local width = math.max(SETTINGS.single.width - 40, #items * (tile.width + tile.gap) - tile.gap)
	local height = if single then singleHeight else tile.height
	local hasSubtitle = subtitle ~= nil and subtitle ~= ""
	local content = Base.new("Frame", {
		Name = "Content",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height + (if hasSubtitle then 30 else 0)),
		ZIndex = 5,
	}, panel.body)
	local fit = Base.uiScale(content, "Fit")
	local function resize(size: Vector2)
		local body = panel.body.Size
		fit.Scale = math.clamp(math.min(
			(size.X * body.X.Scale + body.X.Offset) / width,
			(size.Y * body.Y.Scale + body.Y.Offset) / content.Size.Y.Offset
		), 0.01, 1)
	end
	resize(panel.size())
	panel.onResize(resize)
	if single then
		buildSingle(content, items[1])
	else
		buildMany(content, items)
	end
	if hasSubtitle then
		Base.text({
			Name = "Subtitle",
			text = subtitle,
			size = Theme.textSize.body,
			color = Theme.colors.textDim,
			Position = UDim2.fromOffset(0, height + 4),
			Size = UDim2.new(1, 0, 0, Theme.textSize.body),
			TextWrapped = true,
			TextScaled = true,
			ZIndex = 8,
		}, content)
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
		subtitle = (if subtitle then subtitle .. " " else "") .. `(+{extra} more)`
	end

	local single = #items == 1
	local T = SETTINGS.tile
	local width = if single then SETTINGS.single.width else math.max(SETTINGS.single.width, #items * (T.width + T.gap) + 40)
	local height = if single then SETTINGS.single.height else SETTINGS.multiHeight
	if subtitle and subtitle ~= "" then
		height += 30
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
		title = opts.title or "REWARD!",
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
	buildContent(panel, items, subtitle)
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
