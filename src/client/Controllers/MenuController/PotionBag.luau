--!nonstrict
--[[
	MenuController/PotionBag – "Tränke" im Inventar (Shop-Neubau 18.12.2026, neu gestaltet 22.12.2026).

	Oben "Active now": je wirkendem Trank eine farbige Karte (grosse Flasche, Wirkung, Restzeit als laufender Balken),
	ohne aktiven Trank ein freundlicher Hinweis. Darunter "Your potions": der Vorrat als Karten (Flasche in der Farbe der
	Stärke, Anzahl, Wirkung, Dauer, Knopf "Use"). Gekaufte Tränke wirken NICHT sofort, sie landen hier.
	Daten: Monetization-Status `potionBag`
	({ entries = { key, id, name, count, multiplier, seconds }, active = { id, name, multiplier, expiresAt } }).
	Trinken: Remotes Monetization.UseBagPotion(key); der Server prüft alles.
	Bewegung (Flasche schwebt, Blasen, Licht) läuft über Kit.fx.animate und endet mit dem Fenster.

		PotionBag.open(ctx)   öffnet das Fenster (Inventar-Leiste, Shop-Reiter "Tränke")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Aura = require(UIStyle:WaitForChild("Aura") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Packs = require(Config:WaitForChild("ShopPacks") :: ModuleScript) :: any
local IncomePotions = require(Config:WaitForChild("IncomePotions") :: ModuleScript) :: any
local Theme = Kit.Theme
local C = Theme.colors
local CENTER = Vector2.new(0.5, 0.5)

--- Masse (virtuelle Pixel), zweiter Satz = Handy quer.
local SETTINGS = {
	pc = {
		size = Vector2.new(680, 560),
		section = 30,
		activeHeight = 112,
		activeHeightMany = 92, -- ab drei aktiven Tränken (zwei Reihen)
		barHeight = 26,
		top = 8, -- Abstand der ersten Textzeile
		stockColumns = 3,
		stockHeight = 230,
		artHeight = 104,
		button = 44,
		name = 17,
		effect = 25,
		small = 14,
	},
	compact = {
		size = Vector2.new(570, 330),
		section = 22,
		activeHeight = 74,
		activeHeightMany = 74,
		barHeight = 18,
		top = 5,
		stockColumns = 2,
		stockHeight = 94,
		artHeight = 82, -- quadratisches Bild links
		button = 40,
		name = 14,
		effect = 19,
		small = 11,
	},
	gap = 10,
	corner = 14,
	lowSeconds = 30, -- ab hier wird die Restzeit rot
	--- Übliche Wirkzeiten (Sekunden). Der Server schickt nur das Ende: ein voller Balken = nächste Stufe darüber.
	steps = { 300, 600, 900, 1800, 3600, 7200, 14400, 28800, 86400 },
}

--- Farbe je Trank (oben hell, unten satt).
local COLORS = {
	green = { top = Color3.fromRGB(168, 242, 120), bottom = Color3.fromRGB(38, 164, 82) },
	blue = { top = Color3.fromRGB(124, 208, 255), bottom = Color3.fromRGB(34, 96, 226) },
	fire = { top = Color3.fromRGB(255, 190, 92), bottom = Color3.fromRGB(232, 66, 40) },
	gold = { top = Color3.fromRGB(255, 232, 110), bottom = Color3.fromRGB(240, 146, 20) },
	ice = { top = Color3.fromRGB(206, 240, 248), bottom = Color3.fromRGB(84, 146, 186) },
	purple = { top = Color3.fromRGB(214, 160, 255), bottom = Color3.fromRGB(122, 56, 222) },
}

--- Bild und Farbe der Tränke ohne Glücksflasche (gleiche Bilder wie die Boost-Leiste oben im HUD).
local SPECIAL = {
	CoinPotion = { icon = "coinStack", colors = COLORS.gold, unit = "coins" },
	BonePotion = { icon = "currency", colors = COLORS.ice, unit = "fossils" },
	CoinDouble = { icon = "moneyBag", colors = COLORS.gold, effect = "Double coins" },
	MaxLuck = { icon = "limitedStar", colors = COLORS.purple },
}

local PotionBag = {}

local current = nil -- offenes Fenster (nur eines)
local listening = false
--- Volle Zeit je Trank für den Balken: [Trank-ID] = { expiresAt, total }. Überlebt das Schliessen.
local totals = {}

local function fmt(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

--- Bild, Farbe, kurzer Name und Wirkung eines Tranks aus Vorrat oder aktiver Liste.
local function describe(entry)
	local id = tostring(entry.id or "")
	local mult = tonumber(entry.multiplier) or tonumber(Packs.potionMultiplier[id]) or 0
	local special = SPECIAL[id]
	local income = IncomePotions.byId[id]
	local info = {
		icon = if mult >= 10 then "luckPotion10" elseif mult >= 5 then "luckPotion5" else "luckPotion",
		colors = if mult >= 10 then COLORS.fire elseif mult >= 5 then COLORS.blue else COLORS.green,
		name = if Packs.potionMultiplier[id] then Packs.potionNames[id] or "Luck Potion" else entry.name or Packs.potionNames[id] or "Potion",
		effect = if mult > 1 then `×{mult} luck` else "Boost",
	}
	if special then
		info.icon = special.icon
		info.colors = special.colors
		info.effect = special.effect or info.effect
	end
	if income then
		info.name = income.name
		info.effect = `{string.gsub(IncomePotions.bonusText(income), " ", "")} {if special then special.unit else income.currency}`
	end
	return info
end

--- Volle Zeit für den Balken. Nachgetrunken (neues, späteres Ende): der Balken ist wieder voll.
local function totalFor(id: string, expiresAt: number, left: number): number
	local known = totals[id]
	if known and known.expiresAt == expiresAt then
		return known.total
	end
	local total = left
	if known == nil or known.expiresAt > expiresAt or known.expiresAt <= Util.serverNow() then
		for _, step in SETTINGS.steps do
			if step >= left - 2 then
				total = step
				break
			end
		end
	end
	totals[id] = { expiresAt = expiresAt, total = math.max(total, 1) }
	return totals[id].total
end

--- Text, der nie aus seinem Feld läuft.
local function fitText(opts, parent): TextLabel
	local label = Kit.text(opts, parent)
	label.TextScaled = true
	Kit.new("UITextSizeConstraint", { MaxTextSize = opts.size, MinTextSize = 8 }, label)
	return label
end

--- Flasche mit Licht. bubbles = true: kleine Blasen steigen auf (aktive Tränke).
local function bottle(art: Frame, size: number, info, z: number, bubbles: boolean)
	local glow = Aura.glow(art, C.white, 0.75, z)
	glow.Size = UDim2.fromScale(1.1, 1.1)
	local icon = Kit.icon(info.icon, size, art, {
		Name = "Bottle",
		AnchorPoint = CENTER,
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = z + 2,
	})
	local dots = {}
	if bubbles then
		for i = 1, 5 do
			local d = math.max(4, math.floor(size * (0.05 + 0.025 * (i % 3))))
			dots[i] = Kit.new("Frame", {
				Name = "Bubble" .. i,
				AnchorPoint = CENTER,
				Size = UDim2.fromOffset(d, d),
				BackgroundColor3 = info.colors.top:Lerp(C.white, 0.6),
				BackgroundTransparency = 1,
				ZIndex = z + 1 + (i % 2) * 2,
				corner = Theme.corner.round,
			}, art)
		end
	end
	local phase = math.random() * 6
	local lift = if bubbles then 0.035 else 0.02
	Kit.fx.animate(art, function(now)
		local wave = math.sin(now * 2.2 + phase)
		icon.Position = UDim2.fromScale(0.5, 0.5 + wave * lift)
		glow.BackgroundTransparency = 0.33 + wave * 0.12
		if bubbles then
			icon.Rotation = math.sin(now * 1.5 + phase) * 4
			for i, dot in dots do
				local t = (now * 0.42 + i * 0.2 + phase) % 1
				local side = if i % 2 == 0 then 1 else -1
				dot.Position = UDim2.fromScale(0.5 + side * (0.2 + 0.05 * (i % 3)) + math.sin(t * 7 + i) * 0.03, 0.85 - t * 0.75)
				dot.BackgroundTransparency = 1 - math.sin(t * math.pi) * 0.85
			end
		end
	end)
	return icon
end

--- Heller Innenrand wie an Knöpfen und Tafeln.
local function rim(frame: GuiObject, transparency: number)
	Kit.new("UIStroke", {
		Name = "Rim",
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = C.white,
		Thickness = 2,
		Transparency = transparency,
	}, frame)
end

--- Kleine dunkle Marke (Anzahl, Dauer).
local function tag(parent: Instance, name: string, text: string, icon: string?, h: number, z: number, props)
	local frame = Kit.new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(0, h),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.outline,
		BackgroundTransparency = 0.15,
		ZIndex = z,
		corner = Theme.corner.round,
		list = { dir = "H", gap = 3, ha = "Center", va = "Center" },
		pad = { l = if icon then 4 else 8, r = 8 },
	}, parent)
	for key, value in props do
		frame[key] = value
	end
	if icon then
		Kit.icon(icon, math.floor(h * 0.82), frame, { LayoutOrder = 1, ZIndex = z + 1 })
	end
	Kit.text({
		Name = "Text",
		text = text,
		font = "number",
		size = math.floor(h * 0.62),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = z + 1,
	}, frame)
	return frame
end

--- Umbrechende Reihe für Karten.
local function shelf(list: Instance, name: string, order: number): Frame
	local frame = Kit.new("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, -4, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		list = { dir = "H", gap = SETTINGS.gap, ha = "Center", va = "Top" },
		pad = { l = 2, r = 2, t = 4, b = 8 },
	}, list)
	local layout = frame:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.Wraps = true
	end
	return frame
end

local function columnWidth(columns: number): UDim
	return UDim.new(1 / columns, -math.ceil(SETTINGS.gap * (columns - 1) / columns) - 1)
end

--- Hinweis-Karte (nichts aktiv, nichts im Vorrat).
local function emptyCard(list: Instance, name: string, order: number, m, title: string, text: string): Frame
	local h = m.activeHeight - 8
	local frame = Kit.new("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, -6, 0, h),
		BackgroundColor3 = C.trackTop,
		BackgroundTransparency = 0.45,
		corner = SETTINGS.corner,
	}, list)
	rim(frame, 0.72)
	local icon = Kit.icon("luckPotion", h - 20, frame, {
		Name = "Bottle",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		ZIndex = 3,
	})
	if icon:IsA("ImageLabel") then -- leere Flasche: blass
		icon.ImageColor3 = Color3.fromRGB(176, 204, 190)
		icon.ImageTransparency = 0.35
	end
	fitText({
		Name = "Title",
		text = title,
		font = "title",
		size = m.effect - 2,
		align = "Left",
		Position = UDim2.new(0, h + 8, 0.5, -m.effect - 2),
		Size = UDim2.new(1, -(h + 20), 0, m.effect + 2),
		ZIndex = 3,
	}, frame)
	fitText({
		Name = "Text",
		text = text,
		size = m.small + 1,
		align = "Left",
		color = C.textDim,
		Position = UDim2.new(0, h + 8, 0.5, 3),
		Size = UDim2.new(1, -(h + 20), 0, m.small + 6),
		ZIndex = 3,
	}, frame)
	return frame
end

--- Karte eines wirkenden Tranks. Rückgabe: (Karte, tick() -> false, sobald er abgelaufen ist).
local function activeCard(parent: Instance, order: number, entry, m, columns: number, h: number)
	local info = describe(entry)
	local card = Kit.new("Frame", {
		Name = "Active_" .. tostring(entry.id),
		LayoutOrder = order,
		Size = UDim2.new(columnWidth(columns), UDim.new(0, h)),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = SETTINGS.corner,
		stroke = { color = C.outline, thickness = 3 },
		gradient = info.colors,
	}, parent)
	rim(card, 0.45)
	local art = Kit.new("Frame", {
		Name = "Art",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.fromOffset(h, h),
		ZIndex = 3,
	}, card)
	bottle(art, h - 16, info, 3, true)
	local x = h + 8
	local on = tag(card, "On", "ACTIVE", nil, m.small + 6, 5, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -9, 0, m.top),
	})
	on.BackgroundColor3 = Theme.buttons.confirm.bottom:Lerp(C.outline, 0.45)
	fitText({
		Name = "Name",
		text = info.name,
		font = "title",
		size = m.name,
		align = "Left",
		Position = UDim2.fromOffset(x, m.top),
		Size = UDim2.new(1, -(x + m.small * 5 + 22), 0, m.name + 3),
		ZIndex = 5,
	}, card)
	fitText({
		Name = "Effect",
		text = info.effect,
		font = "title",
		size = m.effect + 2,
		align = "Left",
		color = info.colors.top:Lerp(C.white, 0.55),
		Position = UDim2.fromOffset(x, m.top + m.name + 3),
		Size = UDim2.new(1, -(x + 12), 0, m.effect + 5),
		ZIndex = 5,
	}, card)
	local bar = Kit.progress({
		name = "Time",
		parent = card,
		color = { top = C.white, bottom = info.colors.top },
		anchor = Vector2.new(0, 1),
		position = UDim2.new(0, x, 1, -m.top),
		size = UDim2.new(1, -(x + 12), 0, m.barHeight),
		value = 0,
		max = 1,
		text = "",
	})
	bar.frame.ZIndex = 5
	local track = bar.frame:FindFirstChildOfClass("UIGradient")
	if track then
		track.Color = ColorSequence.new(Theme.shade(info.colors.bottom, 0.42), Theme.shade(info.colors.bottom, 0.62))
	end
	local label = bar.frame:FindFirstChild("Text")
	local expiresAt = tonumber(entry.expiresAt) or 0
	local total = totalFor(tostring(entry.id), expiresAt, expiresAt - Util.serverNow())
	local shown = -1
	local function tick(): boolean
		local left = math.max(0, math.ceil(expiresAt - Util.serverNow()))
		if left ~= shown then
			shown = left
			bar.set(left, total, `{fmt(left)} left`)
			if label then
				label.TextColor3 = if left <= SETTINGS.lowSeconds then Theme.buttons.deny.top:Lerp(C.white, 0.35) else C.text
			end
		end
		return left > 0
	end
	tick()
	return card, tick
end

--- Karte eines Tranks im Vorrat (PC: hoch, Bild oben. Handy: quer, Bild links).
local function stockCard(parent: Instance, order: number, entry, m, compact: boolean, onUse)
	local info = describe(entry)
	local h = m.stockHeight
	local count = tonumber(entry.count) or 0
	local card = Kit.new("Frame", {
		Name = "Potion_" .. tostring(entry.key),
		LayoutOrder = order,
		Size = UDim2.new(columnWidth(m.stockColumns), UDim.new(0, h)),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		corner = SETTINGS.corner,
		stroke = { color = C.outline, thickness = 3 },
		gradient = { top = C.panelTop, bottom = C.panelBottom },
	}, parent)
	rim(card, 0.35)
	local art = Kit.new("Frame", {
		Name = "Art",
		Position = UDim2.fromOffset(6, 6),
		Size = if compact then UDim2.fromOffset(m.artHeight, m.artHeight) else UDim2.new(1, -12, 0, m.artHeight),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		ZIndex = 3,
		corner = SETTINGS.corner - 4,
		stroke = { color = C.outline, thickness = 2 },
		gradient = info.colors,
	}, card)
	rim(art, 0.5)
	local view = Kit.new("Frame", {
		Name = "View",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if compact then -3 else -2),
		Size = UDim2.fromOffset(m.artHeight, m.artHeight),
		ZIndex = 3,
	}, art)
	bottle(view, m.artHeight - (if compact then 22 else 20), info, 3, false)
	tag(art, "Count", `×{count}`, nil, if compact then 20 else 28, 8, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
	})
	tag(art, "Duration", Packs.durationText(tonumber(entry.seconds) or 0), "timer", if compact then 18 else 24, 8, {
		AnchorPoint = Vector2.new(0.5, if compact then 1 else 0.5),
		Position = UDim2.new(0.5, 0, 1, if compact then -3 else 0),
	})
	local x = if compact then m.artHeight + 14 else 8
	local y = if compact then 4 else m.artHeight + 19
	local align = if compact then "Left" else "Center"
	fitText({
		Name = "Name",
		text = info.name,
		font = "title",
		size = m.name,
		align = align,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.new(1, -(x + 8), 0, m.name + 3),
		ZIndex = 5,
	}, card)
	fitText({
		Name = "Effect",
		text = info.effect,
		font = "title",
		size = m.effect,
		align = align,
		color = info.colors.top,
		Position = UDim2.fromOffset(x, y + m.name + 2),
		Size = UDim2.new(1, -(x + 8), 0, m.effect + 4),
		ZIndex = 5,
	}, card)
	local use = Kit.button({
		name = "Use",
		text = "Use",
		icon = info.icon,
		color = "confirm",
		size = Vector2.new(100, m.button),
		anchor = Vector2.new(0, 1),
		position = UDim2.new(0, x, 1, -8),
		parent = card,
		zIndex = 6,
		onClick = function()
			onUse(entry)
		end,
	})
	use.button.Size = UDim2.new(1, -(x + (if compact then 9 else 8)), 0, m.button)
	return card
end

--- Kennung des Inhalts: nur bei Änderung neu bauen (der Status kommt oft).
local function signature(bag): string
	if bag == nil then
		return "loading"
	end
	local keys = { tostring(Kit.isCompact()) }
	for _, e in bag.entries or {} do
		table.insert(keys, `{e.key}={e.count}`)
	end
	local now = Util.serverNow()
	for _, a in bag.active or {} do
		if (tonumber(a.expiresAt) or 0) > now then
			table.insert(keys, `{a.id}@{a.expiresAt}`)
		end
	end
	return table.concat(keys, "|")
end

local function render(sheet, ctx, force: boolean?)
	local list = sheet.list
	local status = ctx.State.get("monetization")
	local bag = if type(status) == "table" and type(status.potionBag) == "table" then status.potionBag else nil
	local sig = signature(bag)
	if sig == sheet.signature and not force then
		return
	end
	sheet.signature = sig
	sheet.tickers = {}
	local scroll = list.CanvasPosition
	Kit.clear(list)
	local compact = Kit.isCompact()
	local m = if compact then SETTINGS.compact else SETTINGS.pc
	if bag == nil then
		Parts.line(list, "Loading potions …", 1)
		return
	end
	local entries = bag.entries or {}
	local now = Util.serverNow()
	local active = {}
	for _, a in bag.active or {} do
		if (tonumber(a.expiresAt) or 0) > now then
			table.insert(active, a)
		end
	end

	-- Oben: was wirkt gerade
	Parts.section(list, "Active", "timer", "Active now", 1).Size = UDim2.new(1, -8, 0, m.section)
	if #active == 0 then
		emptyCard(list, "NoneActive", 2, m, "No potion active",
			if #entries > 0 then "Use one below and get luckier right away!" else "Potions make rare dinos much more likely!")
	else
		local row = shelf(list, "ActiveRow", 2)
		local columns = math.min(2, #active)
		local cardH = if #active > 2 then m.activeHeightMany else m.activeHeight
		for i, a in active do
			-- bei ungerader Zahl füllt der letzte die ganze Reihe
			local card, tick = activeCard(row, i, a, m, if i == #active and i % 2 == 1 then 1 else columns, cardH)
			table.insert(sheet.tickers, tick)
			if sheet.fresh == a.id then
				Kit.fx.pop(card, 0.8, 0.35)
			end
		end
	end
	sheet.fresh = nil

	-- Darunter: der Vorrat
	Parts.section(list, "Stock", "luckPotion", "Your potions", 3).Size = UDim2.new(1, -8, 0, m.section)
	if #entries == 0 then
		local card = emptyCard(list, "NoStock", 4, m, "No potions left", "You can get more in the shop.")
		if ctx.open then
			local w = if compact then 104 else 136
			for _, name in { "Title", "Text" } do
				local label = card:FindFirstChild(name)
				if label then
					label.Size -= UDim2.fromOffset(w + 10, 0)
				end
			end
			Kit.button({
				name = "Shop",
				text = "Shop",
				icon = "shop",
				color = "amber",
				size = Vector2.new(w, m.button),
				anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -12, 0.5, 0),
				parent = card,
				zIndex = 4,
				onClick = function()
					sheet.close()
					ctx.open("Shop", { tab = "potions" })
				end,
			})
		end
		return
	end

	local function use(entry)
		if sheet.busy then
			return
		end
		sheet.busy = true
		local ok, res = ctx.Remotes.invoke("Monetization", "UseBagPotion", entry.key)
		sheet.busy = false
		local success = ok and type(res) == "table" and res.ok == true
		local info = describe(entry)
		if success then
			ctx.Kit.toast(`{info.name} active: {info.effect}!`, "success")
		else
			ctx.Kit.toast((if type(res) == "table" then res.message else nil) or "That didn't work.", "error")
		end
		if success and type(res.potionBag) == "table" then
			local now2 = ctx.State.get("monetization")
			if type(now2) == "table" then
				now2.potionBag = res.potionBag
			end
			sheet.fresh = entry.id
		end
		task.spawn(ctx.State.refreshMonetization)
		task.spawn(function()
			pcall(ctx.State.refreshBoosts)
		end)
		if sheet.isOpen() then
			render(sheet, ctx)
		end
	end
	local shelfRow = shelf(list, "StockRow", 4)
	for i, entry in entries do
		stockCard(shelfRow, i, entry, m, compact, use)
	end
	Parts.line(list, "Same potion again = more time. Different potions add up!", 5, {
		size = m.small,
		align = "Center",
		color = C.textDim,
	})
	list.CanvasPosition = scroll
end

function PotionBag.open(ctx)
	if current and current.isOpen() then
		render(current, ctx)
		return current
	end
	local sheet
	sheet = Parts.sheet({
		name = "PotionBag",
		title = "Potions",
		icon = "luckPotion",
		family = "collect",
		size = (if Kit.isCompact() then SETTINGS.compact else SETTINGS.pc).size,
		onClose = function()
			if current == sheet then
				current = nil
			end
		end,
	})
	current = sheet
	sheet.tickers = {}
	render(sheet, ctx, true)
	if not listening then
		listening = true
		ctx.State.on("monetization", function()
			if current and current.isOpen() then
				render(current, ctx)
			end
		end)
	end
	task.spawn(ctx.State.refreshMonetization)
	task.spawn(function()
		while current == sheet and sheet.isOpen() do
			local ended = false
			for _, tick in sheet.tickers do
				local ok, running = pcall(tick)
				ended = ended or (ok and running == false)
			end
			if ended then
				render(sheet, ctx) -- abgelaufen: Karte verschwindet
			end
			task.wait(0.25)
		end
	end)
	return sheet
end

return PotionBag
