--!nonstrict
--[[
	MenuController/CurrencyHud.luau – Währungs-Anzeige unten links (16.12.2026, Wunsch des Nutzers).

	Vorlage: referenzen/bilder/2026-12-16/waehrung_anzeige.png. Je Zeile: grosses Icon links, dahinter ein dunkler,
	nach rechts auslaufender Balken mit grosser Zahl (weiss, dunkle Kontur). Zahlen kurz (Theme.abbreviate:
	"12,5K", "3,2M"). Ändert sich ein Wert, zählt die Zahl kurz hoch/runter und das Icon hüpft.
	Nur Anzeige: die Werte setzt Hud.luau (aus State, Server-Schnappschüsse).

	    local stack = CurrencyHud.new({
	        parent = container, rowHeight = 36, width = 170, gap = 4,
	        anchor = Vector2.new(0, 1), position = UDim2.new(0, 12, 1, -12), zIndex = 2,
	        rows = { { id = "Coins", icon = "coins" }, { id = "Luck", icon = "luck" }, ... },
	    })
	    stack.set("Coins", 12500)          -- mit Animation (erster Wert ohne)
	    stack.setText("Luck", "×1")       -- Text statt Zahl, Icon hüpft bei Änderung
	    stack.rows.Coins.frame             -- Zeile (für Klickfläche und Tooltip)
	    stack.frame, stack.height
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

local Theme = UIKit.Theme
local C = Theme.colors

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Balken: Deckkraft links (0 = voll) und rechts (1 = unsichtbar), Höhe relativ zur Zeile
	barAlphaLeft = 0.12,
	barAlphaRight = 1,
	barHeight = 0.8,
	--- Icon relativ zur Zeilenhöhe, Zahl relativ zur Zeilenhöhe
	iconScale = 1.35,
	textScale = 0.72,
	--- Zählen (s) und Hüpfen (Pixel nach oben, s)
	countSeconds = 0.45,
	hopHeight = 7,
	hopSeconds = 0.14,
}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

--- Kurz wie in der Vorlage: 999 -> "999", 12'500 -> "12,5K", 125'000 -> "125K", 3'210'000 -> "3,2M".
--- Abgerundet (nie mehr anzeigen, als man hat). Eine Nachkommastelle unter 100, sonst keine.
local function short(value: number): string
	local n = tonumber(value) or 0
	if n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end
	local index = 0
	while n >= 1000 and index < #SUFFIXES do
		n /= 1000
		index += 1
	end
	local text: string
	if n < 100 then
		local tenths = math.floor(n * 10 + 1e-9)
		text = if tenths % 10 == 0 then tostring(tenths // 10) else string.format("%d,%d", tenths // 10, tenths % 10)
	else
		text = tostring(math.floor(n + 1e-9))
	end
	return sign .. text .. SUFFIXES[index]
end

local CurrencyHud = {}
CurrencyHud.short = short

function CurrencyHud.new(opts)
	local h: number = opts.rowHeight or 36
	local width: number = opts.width or 170
	local gap: number = opts.gap or 4
	local z: number = opts.zIndex or 2
	local rowDefs = opts.rows or {}
	local totalH = #rowDefs * h + math.max(0, #rowDefs - 1) * gap

	local frame: Frame = UIKit.new("Frame", {
		Name = opts.name or "CurrencyStack",
		AnchorPoint = opts.anchor,
		Position = opts.position,
		Size = UDim2.fromOffset(width, totalH),
		ZIndex = z,
	}, opts.parent)

	local handle = { frame = frame, height = totalH, width = width, rows = {} }
	local alive = true

	for index, def in rowDefs do
		local row: Frame = UIKit.new("Frame", {
			Name = def.id,
			Position = UDim2.fromOffset(0, (index - 1) * (h + gap)),
			Size = UDim2.fromOffset(width, h),
			ZIndex = z,
		}, frame)
		-- dunkler Balken, läuft nach rechts aus
		local barH = math.floor(h * SETTINGS.barHeight)
		local bar: Frame = UIKit.new("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, math.floor(h * 0.45), 0.5, 0),
			Size = UDim2.new(1, -math.floor(h * 0.45), 0, barH),
			BackgroundColor3 = C.outline,
			BackgroundTransparency = 0,
			ZIndex = z,
			corner = math.floor(barH * 0.3),
		}, row)
		UIKit.new("UIGradient", {
			Rotation = 0,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, SETTINGS.barAlphaLeft),
				NumberSequenceKeypoint.new(0.5, SETTINGS.barAlphaLeft + 0.18),
				NumberSequenceKeypoint.new(1, SETTINGS.barAlphaRight),
			}),
		}, bar)
		local iconSize = math.floor(h * SETTINGS.iconScale)
		local icon: GuiObject = UIKit.icon(def.icon, iconSize, row, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, math.floor(h * 0.5), 0.5, 0),
			ZIndex = z + 2,
		})
		local iconHome = icon.Position
		local label: TextLabel = UIKit.text({
			Name = "Value",
			text = "0",
			font = "title",
			size = math.floor(h * SETTINGS.textScale),
			align = "Left",
			color = C.white,
			Position = UDim2.fromOffset(math.floor(h * 1.08), 0),
			Size = UDim2.new(1, -math.floor(h * 1.12), 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = z + 2,
			textStroke = math.max(2, math.floor(h * 0.08)),
		}, row)

		local state = { value = nil :: number?, shown = 0, conn = nil :: RBXScriptConnection? }

		local function hop()
			local up = TweenService:Create(
				icon,
				TweenInfo.new(SETTINGS.hopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = iconHome + UDim2.fromOffset(0, -SETTINGS.hopHeight) }
			)
			up.Completed:Connect(function()
				if icon.Parent then
					TweenService:Create(
						icon,
						TweenInfo.new(SETTINGS.hopSeconds * 1.6, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out),
						{ Position = iconHome }
					):Play()
				end
			end)
			up:Play()
			UIKit.fx.pop(icon, 1.25, SETTINGS.hopSeconds * 2.2)
		end

		local function set(value: number)
			local n = tonumber(value) or 0
			if n ~= n then
				n = 0
			end
			if state.value == n then
				return
			end
			local first = state.value == nil
			state.value = n
			if state.conn then
				state.conn:Disconnect()
				state.conn = nil
			end
			if first or not alive then
				state.shown = n
				label.Text = short(n)
				return
			end
			hop()
			local from = state.shown
			local started = os.clock()
			state.conn = RunService.Heartbeat:Connect(function()
				local t = math.clamp((os.clock() - started) / SETTINGS.countSeconds, 0, 1)
				local eased = 1 - (1 - t) ^ 3
				state.shown = from + (n - from) * eased
				label.Text = short(if t >= 1 then n else math.floor(state.shown + 0.5))
				if t >= 1 and state.conn then
					state.conn:Disconnect()
					state.conn = nil
				end
			end)
		end

		--- Text statt Zahl (z. B. Glück "×1"); bei Änderung hüpft das Icon.
		local function setText(text: string)
			local t = tostring(text)
			if label.Text == t and state.value ~= nil then
				return
			end
			local first = state.value == nil
			state.value = -1
			if state.conn then
				state.conn:Disconnect()
				state.conn = nil
			end
			label.Text = t
			if not first and alive then
				hop()
			end
		end

		handle.rows[def.id] = { frame = row, icon = icon, label = label, set = set, setText = setText }
		row.Destroying:Connect(function()
			if state.conn then
				state.conn:Disconnect()
				state.conn = nil
			end
		end)
	end

	function handle.set(id: string, value: number)
		local row = handle.rows[id]
		if row then
			row.set(value)
		end
	end

	function handle.setText(id: string, text: string)
		local row = handle.rows[id]
		if row then
			row.setText(text)
		end
	end

	function handle.destroy()
		alive = false
		frame:Destroy()
	end

	return handle
end

return CurrencyHud
