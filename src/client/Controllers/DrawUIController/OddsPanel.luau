--!strict
--[[
	DrawUIController/OddsPanel.luau – Chancen-Anzeige (Agent 25).

	Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen vor dem Kauf sichtbar sein. Die Chancen
	jedes Portals sind darum immer mit einem Tipp erreichbar (Knopf "Chancen" im Portal-Fenster).

	  OddsPanel.showPortal(odds)            Draw.GetOdds-Tabelle: Seltenheiten (Basis, mit eigenem Glück,
	                                        pro Dino, Dino-Liste), feste Varianten-Chancen, Packs
	  OddsPanel.showPurchase(odds, onBuy)   Monetization-Chancen vor einem Kauf (RequestPurchase antwortet
	                                        mit "oddsRequired"), Knöpfe "Kaufen" / "Abbrechen"
	  OddsPanel.hide(), isOpen(), currentPortal()   (currentPortal = Etappen-ID der Chancen, mega fast-paced
	                                                08.12.2026; Portal-ID bei Portalen ohne Etappen)

	Alle Zahlen kommen vom Server und werden mit Config.Luck formatiert (überall gleich).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local Config: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Luck = Config.Luck

local C = Settings.colors

local OddsPanel = {}

local ui: { [string]: any } = {}
local openKind: string? = nil
local openPortal: string? = nil
local onBuyFn: (() -> ())? = nil
local expanded: { [string]: boolean } = {}
local lastPortalOdds: any = nil

local PANEL_SIZE = Vector2.new(720, 540)

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

function OddsPanel.init(screen: ScreenGui)
	local backdrop: TextButton = Gui.new("TextButton", {
		Name = "OddsBackdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Visible = false,
		ZIndex = 50,
		Parent = screen,
	})
	backdrop:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound (Fehler-Runde C)
	ui.backdrop = backdrop
	local panel: Frame = Gui.new("Frame", {
		Name = "OddsPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y),
		BackgroundColor3 = C.background,
		BorderSizePixel = 0,
		ZIndex = 51,
		Parent = backdrop,
	})
	Gui.corner(panel, 16)
	Gui.stroke(panel, C.stroke, 2, 0)
	ui.panel = panel
	ui.scale = Gui.new("UIScale", { Parent = panel })
	local function rescale()
		local abs = screen.AbsoluteSize
		ui.scale.Scale = math.clamp(math.min((abs.X - 24) / PANEL_SIZE.X, (abs.Y - 24) / PANEL_SIZE.Y), Settings.minScale, Settings.maxScale)
		-- 19.12.2026 (Wunsch des Nutzers): auf dem Handy nach oben (UI/TopLift)
		local TopLift = require(script.Parent.Parent.Parent.UI.TopLift) :: any
		panel.AnchorPoint = Vector2.new(0.5, TopLift.anchorY(abs.Y / 2, PANEL_SIZE.Y * ui.scale.Scale, 2, abs.Y))
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()

	ui.title = Gui.label({
		Position = UDim2.fromOffset(20, 12),
		Size = UDim2.new(1, -90, 0, 34),
		Text = "Odds",
		TextSize = 26,
		Font = Enum.Font.FredokaOne,
		Parent = panel,
	})
	ui.close = Gui.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(48, 48),
		Text = "X",
		BackgroundColor3 = C.panelLight,
		TextColor3 = C.text,
		Parent = panel,
	}, function()
		OddsPanel.hide()
	end)
	local scroll: ScrollingFrame = Gui.new("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(16, 64),
		Size = UDim2.new(1, -32, 1, -140),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.muted,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = panel,
	})
	Gui.list(scroll, Enum.FillDirection.Vertical, 6)
	ui.scroll = scroll

	local footer: Frame = Gui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -32, 0, 56),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	Gui.list(footer, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	ui.buy = Gui.button({
		LayoutOrder = 1,
		Size = UDim2.fromOffset(220, 52),
		Text = "Buy",
		Parent = footer,
	}, function()
		local fn = onBuyFn
		OddsPanel.hide()
		if fn then
			fn()
		end
	end)
	ui.cancel = Gui.button({
		LayoutOrder = 2,
		Size = UDim2.fromOffset(220, 52),
		Text = "Close",
		BackgroundColor3 = C.panelLight,
		TextColor3 = C.text,
		Parent = footer,
	}, function()
		OddsPanel.hide()
	end)
end

---------------------------------------------------------------------------
-- Zeilen
---------------------------------------------------------------------------

local rowOrder = 0

local function nextOrder(): number
	rowOrder += 1
	return rowOrder
end

local function clear()
	for _, child in ui.scroll:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	rowOrder = 0
end

local function heading(text: string)
	Gui.label({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -12, 0, 30),
		Text = text,
		TextSize = 20,
		TextColor3 = C.accent,
		Font = Enum.Font.FredokaOne,
		Parent = ui.scroll,
	})
end

local function note(text: string)
	if text == "" then
		return
	end
	Gui.label({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		TextSize = 15,
		TextColor3 = C.muted,
		Font = Settings.fontRegular,
		Parent = ui.scroll,
	})
end

--- Tabellenzeile: Spalten { text, Farbe? }, Breiten als Anteile.
local function row(cells: { { any } }, widths: { number }, opts: { header: boolean?, onClick: (() -> ())?, height: number? }?): GuiObject
	local o = opts or {}
	local height = o.height or 32
	local frame: GuiObject
	if o.onClick then
		frame = Gui.new("TextButton", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -12, 0, height),
			BackgroundColor3 = C.panel,
			BackgroundTransparency = 0,
			AutoButtonColor = true,
			Text = "",
			Parent = ui.scroll,
		})
		local fn = o.onClick :: () -> ()
		;(frame :: TextButton).Activated:Connect(function()
			fn()
		end)
	else
		frame = Gui.new("Frame", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -12, 0, height),
			BackgroundColor3 = if o.header then C.panelLight else C.panel,
			BorderSizePixel = 0,
			Parent = ui.scroll,
		})
	end
	Gui.corner(frame, 6)
	local x = 0
	for index, cell in cells do
		local width = widths[index] or 0.25
		Gui.label({
			Position = UDim2.new(x, 10, 0, 0),
			Size = UDim2.new(width, -14, 1, 0),
			Text = tostring(cell[1] or ""),
			TextColor3 = cell[2] or (if o.header then C.muted else C.text),
			TextSize = if o.header then 14 else 16,
			TextXAlignment = if index == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			Font = if o.header or index == 1 then Settings.font else Settings.fontRegular,
			Parent = frame,
		})
		x += width
	end
	return frame
end

local function oddsText(entry: any): string
	if type(entry) ~= "table" then
		return "–"
	end
	return tostring(entry.text or Luck.formatOneIn(entry.probability or 0))
end

local function percentText(entry: any): string
	if type(entry) ~= "table" then
		return ""
	end
	return tostring(entry.percent or Luck.formatPercent(entry.probability or 0))
end

local function rarityColor(id: string): Color3
	local def = Config.Rarities.get(id)
	return if def then def.color else C.text
end

---------------------------------------------------------------------------
-- Portal-Chancen (Draw.GetOdds)
---------------------------------------------------------------------------

local function renderPortal(odds: any)
	clear()
	-- mega fast-paced 08.12.2026: Etappe im Titel ("Chancen · Jura II"), Bonus der Etappe II/III als Hinweis
	local stageName = if type(odds.stageName) == "string" and odds.stageName ~= "" then odds.stageName else nil
	ui.title.Text = `Odds · {stageName or odds.portalName or odds.portal or ""}`
	note(`Your luck: {odds.luckText or "1"}. {odds.note or ""}`)
	if type(odds.stageBonusText) == "string" and odds.stageBonusText ~= "" and (tonumber(odds.stageNumber) or 1) > 1 then
		note(odds.stageBonusText)
	end

	heading("Rarity per card")
	local widths = { 0.28, 0.24, 0.26, 0.22 }
	row({ { "Rarity" }, { "Base (luck 1)" }, { "With your luck" }, { "One specific dino" } }, widths, { header = true })
	for _, rarity in odds.rarities or {} do
		local id = tostring(rarity.id)
		local count = if type(rarity.dinos) == "table" then #rarity.dinos else 0
		local arrow = if expanded[id] then "– " else "+ "
		row({
			{ arrow .. tostring(rarity.name or id) .. ` ({count})`, rarityColor(id) },
			{ oddsText(rarity.base) },
			{ `{oddsText(rarity.current)}  ({percentText(rarity.current)})`, C.text },
			{ oddsText(rarity.perDinoCurrent) },
		}, widths, {
			onClick = function()
				expanded[id] = not expanded[id]
				if lastPortalOdds then
					renderPortal(lastPortalOdds)
				end
			end,
		})
		if expanded[id] and count > 0 then
			local names = {}
			for _, dino in rarity.dinos do
				table.insert(names, tostring(dino.name or dino.id))
			end
			note(table.concat(names, ", "))
		end
	end

	heading("Variants (fixed – luck has no effect)")
	local vWidths = { 0.4, 0.3, 0.3 }
	row({ { "Variant" }, { "Chance" }, { "Prozent" } }, vWidths, { header = true })
	for _, variant in odds.variants or {} do
		if variant.id ~= "None" then
			local def = Config.Variants.get(variant.id)
			row({
				{ tostring(variant.name or variant.id), if def then def.color else C.text },
				{ oddsText(variant) },
				{ percentText(variant) },
			}, vWidths)
		end
	end
	note("On top of its rarity, every card can get a variant with these fixed odds.")

	if type(odds.packs) == "table" and #odds.packs > 0 then
		heading(`Packs (with {odds.currency or "second currency"})`)
		for _, pack in odds.packs do
			local parts = {}
			for _, r in pack.rarities or {} do
				if (r.probability or 0) > 0 then
					table.insert(parts, `{r.name}: {oddsText(r)}`)
				end
			end
			row({
				{ `{pack.name} · {pack.cardCount} Karten` },
				{ `{pack.priceText} {odds.currency or ""}` },
				{ `Luck {pack.luckMultiplierText or ""}` },
			}, { 0.5, 0.25, 0.25 })
			note(table.concat(parts, " · "))
		end
	end
end

---------------------------------------------------------------------------
-- Kauf-Chancen (Monetization.RequestPurchase -> oddsRequired)
---------------------------------------------------------------------------

local function oneIn(entry: any): string
	if type(entry) ~= "table" then
		return "–"
	end
	return Luck.formatOneIn(tonumber(entry.probability) or 0)
end

local function byId(list: any): { [string]: any }
	local map = {}
	if type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and entry.id then
				map[entry.id] = entry
			end
		end
	end
	return map
end

local function renderPurchase(odds: any)
	clear()
	ui.title.Text = `Odds before buying: {odds.displayName or odds.key or ""}`
	note(tostring(odds.note or ""))
	-- Shop-Ausbau 08.12.2026: zusätzliche Textzeilen vom Server (odds.lines, optional)
	if type(odds.lines) == "table" then
		for _, text in odds.lines do
			if type(text) == "string" then
				note(text)
			end
		end
	end
	local withPurchase = if type(odds.withPurchase) == "table" then odds.withPurchase else nil
	heading("Rarity per card")
	local widths = if withPurchase then { 0.28, 0.24, 0.24, 0.24 } else { 0.4, 0.3, 0.3 }
	local headerCells = { { "Rarity" }, { "Basis" }, { "Jetzt" } }
	if withPurchase then
		table.insert(headerCells, { "After purchase" })
	end
	row(headerCells, widths, { header = true })
	local base = byId(odds.base)
	local current = byId(odds.current)
	local after = byId(withPurchase and withPurchase.rarities)
	for _, rarity in Config.Rarities.list do
		local cells = {
			{ rarity.displayName, rarity.color },
			{ oneIn(base[rarity.id]) },
			{ oneIn(current[rarity.id]) },
		}
		if withPurchase then
			table.insert(cells, { oneIn(after[rarity.id]), C.good })
		end
		row(cells, widths)
	end
	if type(odds.currentLuck) == "number" then
		local text = `Your luck now: {Luck.formatLuck(odds.currentLuck)}`
		if withPurchase and type(withPurchase.luck) == "number" then
			text ..= ` · after purchase: {Luck.formatLuck(withPurchase.luck)}`
		end
		note(text)
	end
	if type(odds.packs) == "table" then
		for _, pack in odds.packs do
			heading(`{pack.displayName or pack.id} ({pack.cardCount or "?"} Karten)`)
			local parts = {}
			for _, r in pack.rarities or {} do
				table.insert(parts, `{r.displayName or r.id}: {oneIn(r)}`)
			end
			note(table.concat(parts, " · "))
		end
	end
	heading("Varianten (fest)")
	local parts = {}
	for _, v in odds.variants or {} do
		if v.id ~= "None" then
			table.insert(parts, `{v.displayName or v.id}: {oneIn(v)}`)
		end
	end
	note(table.concat(parts, " · "))
	note(tostring(odds.portalNote or ""))
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

local function present(kind: string)
	openKind = kind
	ui.backdrop.Visible = true
	ui.buy.Visible = kind == "purchase"
	ui.cancel.Text = if kind == "purchase" then "Cancel" else "Close"
	ui.scroll.CanvasPosition = Vector2.zero
	local last = UserInputService:GetLastInputType()
	if last.Name:sub(1, 7) == "Gamepad" then
		GuiService.SelectedObject = if kind == "purchase" then ui.buy else ui.cancel
	end
end

function OddsPanel.showPortal(odds: any)
	if type(odds) ~= "table" then
		return
	end
	lastPortalOdds = odds
	-- mega fast-paced 08.12.2026: Schlüssel = Etappe (odds.stage), sonst Portal; currentPortal() meldet ihn
	openPortal = odds.stage or odds.portal
	onBuyFn = nil
	renderPortal(odds)
	present("portal")
end

--- Aktualisiert die offene Portal-Anzeige (z. B. nach Glücksänderung), ohne Scroll-Position zu verlieren.
function OddsPanel.updatePortal(odds: any)
	if openKind ~= "portal" or type(odds) ~= "table" or (odds.stage or odds.portal) ~= openPortal then
		return
	end
	lastPortalOdds = odds
	local position = ui.scroll.CanvasPosition
	renderPortal(odds)
	ui.scroll.CanvasPosition = position
end

function OddsPanel.showPurchase(odds: any, onBuy: () -> ())
	if type(odds) ~= "table" then
		return
	end
	openPortal = nil
	onBuyFn = onBuy
	renderPurchase(odds)
	present("purchase")
end

function OddsPanel.hide()
	openKind = nil
	openPortal = nil
	onBuyFn = nil
	if ui.backdrop then
		ui.backdrop.Visible = false
	end
	local selected = GuiService.SelectedObject
	if selected and ui.backdrop and selected:IsDescendantOf(ui.backdrop) then
		GuiService.SelectedObject = nil
	end
end

function OddsPanel.isOpen(): boolean
	return openKind ~= nil
end

function OddsPanel.currentPortal(): string?
	return if openKind == "portal" then openPortal else nil
end

return OddsPanel
