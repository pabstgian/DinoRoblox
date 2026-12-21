--!nonstrict
--[[
	MenuController/PotionBag – "Tränke" im Inventar (Shop-Neubau 18.12.2026, Auftrag des Nutzers).

	Zeigt den Trank-Vorrat (gekaufte Tränke wirken NICHT sofort, sie landen hier) mit Anzahl und Knopf
	"Trinken", darunter die aktiven Tränke mit Restzeit. Daten: Monetization-Status `potionBag`
	({ entries = { key, name, count, multiplier, seconds }, active = { name, multiplier, expiresAt } }).
	Trinken: Remotes Monetization.UseBagPotion(key); der Server prüft alles.

		PotionBag.open(ctx)   öffnet das Fenster (Inventar-Leiste, Shop-Reiter "Tränke")
]]

local Client = script.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Theme = Kit.Theme

local SETTINGS = {
	size = Vector2.new(560, 430),
	sizeCompact = Vector2.new(470, 330),
	rowHeight = 64,
	rowHeightCompact = 54,
	useWidth = 140,
	useWidthCompact = 112,
	potionColor = { top = Color3.fromRGB(120, 210, 90), bottom = Color3.fromRGB(46, 122, 52) },
	activeColor = { top = Color3.fromRGB(255, 214, 110), bottom = Color3.fromRGB(196, 120, 30) },
}

local PotionBag = {}

local current = nil -- offenes Fenster (nur eines)
local listening = false

local function fmt(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

local function durationText(seconds: number): string
	if seconds >= 3600 and seconds % 3600 == 0 then
		return `{seconds // 3600} h`
	end
	return `{math.floor(seconds / 60)} min`
end

local function row(list: Instance, order: number, colors, compact: boolean): Frame
	return Kit.new("Frame", {
		Name = "Row" .. order,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, if compact then SETTINGS.rowHeightCompact else SETTINGS.rowHeight),
		BackgroundColor3 = Color3.new(1, 1, 1), -- Verlauf färbt (multipliziert)
		BackgroundTransparency = 0,
		corner = 12,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		gradient = colors,
	}, list)
end

local function render(sheet, ctx)
	local list = sheet.list
	Kit.clear(list)
	sheet.tickers = {}
	local compact = Kit.isCompact()
	local status = ctx.State.get("monetization")
	local bag = if type(status) == "table" and type(status.potionBag) == "table" then status.potionBag else nil
	local order = 1
	if bag == nil then
		Parts.line(list, "Loading potions …", order)
		return
	end
	local offset = (tonumber(bag.serverTime) or os.time()) - os.time()

	Parts.line(list, "Vorrat", order, { title = true, size = 22 })
	order += 1
	local entries = bag.entries or {}
	if #entries == 0 then
		Parts.line(list, "No potions in stock. You can get potions in the shop under \"Potions\".", order, { color = Color3.fromRGB(220, 230, 210) })
		order += 1
	end
	for _, e in entries do
		local r = row(list, order, SETTINGS.potionColor, compact)
		order += 1
		local h = if compact then SETTINGS.rowHeightCompact else SETTINGS.rowHeight
		local mult = tonumber(e.multiplier) or 0
		require(script.Parent:WaitForChild("ShopArt") :: ModuleScript).draw(if mult >= 10 then "potion10" elseif mult >= 5 then "potion5" else "potion2", h - 14, r, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
		})
		local useW = if compact then SETTINGS.useWidthCompact else SETTINGS.useWidth
		Kit.text({
			Name = "Name",
			text = e.name or e.id or "Potion",
			font = "title",
			size = if compact then 16 else 20,
			align = "Left",
			Position = UDim2.fromOffset(h + 2, 4),
			Size = UDim2.new(1, -(h + useW + 70), 0.55, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, r)
		Kit.text({
			Name = "Info",
			text = `lasts {durationText(tonumber(e.seconds) or 0)}`,
			size = if compact then 12 else 14,
			align = "Left",
			color = Color3.fromRGB(226, 244, 210),
			Position = UDim2.new(0, h + 2, 0.55, 0),
			Size = UDim2.new(1, -(h + useW + 70), 0.4, 0),
		}, r)
		Kit.text({
			Name = "Count",
			text = `×{tonumber(e.count) or 0}`,
			font = "number",
			size = if compact then 20 else 24,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(useW + 14), 0.5, 0),
			Size = UDim2.fromOffset(56, 30),
		}, r)
		local busy = false
		Kit.button({
			name = "Use",
			text = "Drink",
			color = "confirm",
			size = Vector2.new(useW, h - 16),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -8, 0.5, -2),
			parent = r,
			onClick = function()
				if busy then
					return
				end
				busy = true
				local ok, res = ctx.Remotes.invoke("Monetization", "UseBagPotion", e.key)
				busy = false
				local success = ok and type(res) == "table" and res.ok == true
				local msg = if type(res) == "table" then res.message else nil
				ctx.Kit.toast(msg or (if success then "Potion used!" else "That didn't work."), if success then "success" else "error")
				if success and type(res.potionBag) == "table" and type(status) == "table" then
					status.potionBag = res.potionBag
				end
				task.spawn(ctx.State.refreshMonetization)
				task.spawn(function()
					pcall(ctx.State.refreshBoosts)
				end)
				if sheet.isOpen() then
					render(sheet, ctx)
				end
			end,
		})
	end

	Parts.line(list, "Aktiv", order, { title = true, size = 22 })
	order += 1
	local active = bag.active or {}
	if #active == 0 then
		Parts.line(list, "No potion is active right now.", order, { color = Color3.fromRGB(220, 230, 210) })
		order += 1
	end
	for _, a in active do
		local r = row(list, order, SETTINGS.activeColor, compact)
		order += 1
		local h = if compact then SETTINGS.rowHeightCompact else SETTINGS.rowHeight
		Kit.icon("timer", h - 18, r, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
		Kit.text({
			Name = "Name",
			text = a.name or a.id or "Potion",
			font = "title",
			size = if compact then 16 else 20,
			align = "Left",
			Position = UDim2.fromOffset(h + 2, 0),
			Size = UDim2.new(1, -(h + 140), 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, r)
		local timer: TextLabel = Kit.text({
			Name = "Left",
			text = "",
			font = "number",
			size = if compact then 18 else 22,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(120, 30),
			align = "Right",
		}, r)
		local expiresAt = tonumber(a.expiresAt) or 0
		local function tick()
			local left = expiresAt - (os.time() + offset)
			timer.Text = if left > 0 then `⏱ {fmt(left)}` else "abgelaufen"
		end
		tick()
		table.insert(sheet.tickers, tick)
	end
end

function PotionBag.open(ctx)
	if current and current.isOpen() then
		render(current, ctx)
		return current
	end
	local compact = Kit.isCompact()
	local sheet
	sheet = Parts.sheet({
		name = "PotionBag",
		title = "Potions",
		icon = "luckPotion",
		family = "collect",
		size = if compact then SETTINGS.sizeCompact else SETTINGS.size,
		onClose = function()
			if current == sheet then
				current = nil
			end
		end,
	})
	current = sheet
	sheet.tickers = {}
	render(sheet, ctx)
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
			for _, fn in sheet.tickers do
				pcall(fn)
			end
			task.wait(1)
		end
	end)
	return sheet
end

return PotionBag
