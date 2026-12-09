--!nonstrict
--[[
	UIStyle/Screens/Inventar/Dialog.luau – Bestätigungs- und Hinweisfenster mit beliebig viel Inhalt (Phase 2 UI,
	Agent INVENTAR, 09.12.2026).

	Kit.confirm hat eine feste Höhe (ein kurzer Satz). Diese Tafel wächst mit dem Inhalt: Textzeilen (geschätzte
	Zeilenzahl) plus ein eigener Bereich (`build`, Höhe `height`). Auf kleinen Bildschirmen verkleinert Panel.fit die
	Tafel, dann scrollen die Zeilen. Band "dialogs" (über den Menüs), Kopfleiste in Familienfarbe, Fuss-Knöpfe hängen
	unter die Tafel wie überall. X-Knopf (und Abdunkeln, falls closeOnDim) = Nein.

	    local d = Dialog.open({
	        title = "VERKAUFEN", icon = "sell", family = "progress", width = 560,
	        lines = { "Text", { text = "Warnung", color = Theme.colors.accent } },
	        height = 120, build = function(area, d) ... end,          -- eigener Bereich unter den Zeilen
	        yes = { text = "Verkaufen", color = "deny", icon = "sell", sound = "sell", enabled = true },
	        no = { text = "Abbrechen", color = "info" },                 -- nil = nur ein Knopf
	        onYes = function(d) end, onNo = function() end, closeOnYes = true,
	    })
	    d.setYesEnabled(false)  d.setYesText("...")  d.close() (ohne onNo)  d.isOpen()  d.body  d.panel
]]

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)

local Dialog = {}

--- Offene Werte.
Dialog.SETTINGS = {
	width = 520,
	buttonWidth = 200,
	--- Schätzung der Zeilenlänge: mittlere Zeichenbreite = Schriftgrösse × charWidth.
	charWidth = 0.5,
	lineGap = 4,
	minContentHeight = 50,
}

--- Geschätzte Anzahl Bildschirmzeilen für eine Liste von Texten bei `width` Pixeln.
local function estimateRows(lines: { any }, width: number, textSize: number): number
	local perRow = math.max(8, math.floor(width / (textSize * Dialog.SETTINGS.charWidth)))
	local rows = 0
	for _, line in lines do
		local text = if type(line) == "table" then tostring(line.text or "") else tostring(line)
		local length = utf8.len(text) or #text
		rows += math.max(1, math.ceil(length / perRow))
	end
	return rows
end

--- Höhe der Tafel für eine Inhaltshöhe (gleiche Masse wie Panel.new). Auch vom Python-Nachbau benutzt.
function Dialog.panelHeight(contentHeight: number, hasFooter: boolean, compact: boolean): number
	local sz = Theme.sizes
	local headerH = if compact then sz.headerHeightCompact else sz.headerHeight
	local pad = if compact then Theme.spacing.s else Theme.spacing.m
	local footerInside = if hasFooter then sz.buttonHeight * (1 - sz.footerOverhang) + pad else 0
	return math.ceil(headerH + 2 * pad + footerInside + contentHeight)
end

--- Höhe der Textzeilen (geschätzt) bei Inhaltsbreite `bodyWidth`.
function Dialog.linesHeight(lines: { any }, bodyWidth: number, textSize: number): number
	if #lines == 0 then
		return 0
	end
	local rows = estimateRows(lines, bodyWidth - 24, textSize)
	return math.ceil(rows * (textSize + 6) + (#lines - 1) * Dialog.SETTINGS.lineGap + 8)
end

function Dialog.open(opts: { [string]: any })
	local S = Dialog.SETTINGS
	local sz = Theme.sizes
	local compact = Kit.isCompact()
	local width: number = opts.width or S.width
	local pad = if compact then Theme.spacing.s else Theme.spacing.m
	local headerH = if compact then sz.headerHeightCompact else sz.headerHeight
	local hasFooter = opts.yes ~= nil or opts.no ~= nil
	local footerInside = if hasFooter then sz.buttonHeight * (1 - sz.footerOverhang) + pad else 0
	local textSize: number = opts.textSize or (Theme.textSize.body + 1)
	local lines: { any } = opts.lines or (if opts.text then { opts.text } else {})
	local bodyW = width - 2 * pad - 4
	local linesH = Dialog.linesHeight(lines, bodyW, textSize)
	local extraH: number = opts.height or 0
	local gapH = if linesH > 0 and extraH > 0 then Theme.spacing.s else 0
	local contentH = math.max(linesH + gapH + extraH, S.minContentHeight)
	local want = Vector2.new(width, Dialog.panelHeight(contentH, hasFooter, compact))

	local handle: any = {}
	local state = "open" -- "open" | "yes" | "no" | "dismiss"
	local yesEnabled = not (opts.yes and opts.yes.enabled == false)
	local panel: any = nil

	local function cleanup()
		task.delay(Theme.anim.closeTime + 0.05, function()
			if panel then
				panel.destroy()
			end
		end)
	end

	local function finish(result: string)
		if state ~= "open" then
			return
		end
		state = result
		if panel.isOpen() then
			panel.close()
		end
		cleanup()
		if result == "yes" and opts.onYes then
			task.spawn(opts.onYes, handle)
		elseif result == "no" and opts.onNo then
			task.spawn(opts.onNo)
		end
	end

	local footer = {}
	if opts.yes then
		table.insert(footer, {
			text = opts.yes.text or "Ja",
			icon = if opts.yes.icon == false then nil else (opts.yes.icon or "check"),
			color = opts.yes.color or "confirm",
			size = Vector2.new(opts.yes.width or S.buttonWidth, sz.buttonHeight),
			sound = opts.yes.sound,
			onClick = function()
				if not yesEnabled or state ~= "open" then
					return
				end
				if opts.closeOnYes == false then
					if opts.onYes then
						task.spawn(opts.onYes, handle)
					end
				else
					finish("yes")
				end
			end,
		})
	end
	if opts.no then
		table.insert(footer, {
			text = opts.no.text or "Abbrechen",
			icon = opts.no.icon,
			color = opts.no.color or "deny",
			size = Vector2.new(opts.no.width or S.buttonWidth, sz.buttonHeight),
			onClick = function()
				finish("no")
			end,
		})
	end

	panel = Kit.panel({
		name = opts.name or "Dialog",
		title = opts.title or "",
		icon = opts.icon,
		family = opts.family or "collect",
		band = "dialogs",
		size = want,
		closeOnDim = opts.closeOnDim == true,
		footer = if #footer > 0 then footer else nil,
		onClose = function()
			-- X-Knopf oder Abdunkeln: wie Nein
			if state == "open" then
				state = "no"
				cleanup()
				if opts.onNo then
					task.spawn(opts.onNo)
				end
			end
		end,
	})
	local body: Frame = panel.body
	local bodyH = panel.size().Y - headerH - 2 * pad - footerInside

	local linesFrame: ScrollingFrame? = nil
	if #lines > 0 then
		local h = if extraH > 0 then math.max(36, math.min(linesH, bodyH - extraH - gapH)) else bodyH
		local frame: ScrollingFrame = Kit.scrollList({
			parent = body,
			name = "Lines",
			size = UDim2.new(1, 0, 0, h),
			gap = S.lineGap,
			pad = { l = 6, r = 10, t = 2, b = 2 },
		})
		for i, line in lines do
			local spec = if type(line) == "table" then line else { text = line }
			Kit.text({
				Name = "Line",
				text = tostring(spec.text or ""),
				size = spec.size or textSize,
				font = spec.font or "text",
				color = spec.color,
				align = spec.align or opts.align or "Center",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				LayoutOrder = i,
			}, frame)
		end
		linesFrame = frame
	end

	local area: Frame? = nil
	if opts.build then
		local y = if linesFrame then linesFrame.Size.Y.Offset + gapH else 0
		local a: Frame = Kit.new("Frame", {
			Name = "Content",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 1, -y),
		}, body)
		area = a
	end

	handle.panel = panel
	handle.body = body
	handle.area = area
	handle.isOpen = function()
		return state == "open"
	end
	--- Schliessen ohne onYes/onNo (z. B. Anfrage abgelaufen, Handel weitergegangen).
	handle.close = function()
		finish("dismiss")
	end
	handle.setYesEnabled = function(on: boolean)
		yesEnabled = on
		local b = panel.buttons[1]
		if b and opts.yes then
			b.setEnabled(on)
		end
	end
	handle.setYesText = function(text: string)
		local b = panel.buttons[1]
		if b and opts.yes then
			b.setText(text)
		end
	end
	handle.setTitle = function(text: string)
		panel.setTitle(text)
	end

	if opts.build and area then
		opts.build(area, handle)
	end
	if not yesEnabled then
		handle.setYesEnabled(false)
	end
	panel.open()
	return handle
end

--- Kurzer Hinweis mit einem OK-Knopf.
function Dialog.alert(opts: { [string]: any })
	return Dialog.open({
		title = opts.title or "HINWEIS",
		icon = opts.icon or "⚠️",
		family = opts.family or "collect",
		width = opts.width,
		lines = opts.lines or { opts.text or "" },
		yes = { text = opts.okText or "OK", color = "info", icon = false },
		onYes = opts.onClose,
		onNo = opts.onClose,
	})
end

return Dialog
