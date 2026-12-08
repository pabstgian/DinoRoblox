--!nonstrict
--[[
	MenuController/TraitPick.luau – Trait-Wahl nach einem Rebirth (Welle D 08.12.2026, Config/Traits.luau).

	Eigenes ScreenGui "TraitPick", DisplayOrder Traits.ui.displayOrder (16): über den Menüs (10) und der Boost-Leiste (14),
	unter Welten-Effekt (17), Rebirth-Effekt (18), Zieh-UI (20–29), Kampf-UI (30–39) und Toasts (100).

	    local pick = TraitPick.new(ctx)
	    pick.show()        -- zeigt das offene Angebot aus State "rebirth" (state.traitOffer); ohne Angebot: nichts
	    pick.hide()
	    pick.isOpen()
	    pick.refresh()     -- neu zeichnen, falls offen (nach State "rebirth")

	Drei grosse Karten in der Farbe ihrer Seltenheit (Theme.rarityColor: Gewöhnlich, Selten, Episch, Legendär) mit Icon,
	Name, Wirkung und "Hast du: …" (wenn schon gestapelt). "Wählen" ruft Rebirth.ChooseTrait(index, id). Der SERVER
	prüft alles (Index gehört zum gespeicherten Angebot, ID passt, kein Neu-Würfeln). "Später" schliesst nur: das Angebot
	bleibt offen (Rebirth-Fenster: "Trait wählen"), der nächste Rebirth ist bis dahin gesperrt.
	Nur Anzeige und Wunsch an den Server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Traits = require(ConfigFolder:WaitForChild("Traits") :: ModuleScript)

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Karten (virtuelle Pixel). Kompakt (Handy quer): Breite aus dem Platz, höchstens cardWidthCompact.
	cardWidth = 300,
	cardHeight = 340,
	cardWidthCompact = 270,
	cardHeightCompact = 236,
	cardGap = 18,
	cardGapCompact = 10,
	buttonHeight = 48,
	buttonHeightCompact = 40,
	laterWidth = 200,
	--- Abdunkelung dahinter (0 = schwarz, 1 = unsichtbar).
	dimTransparency = 0.3,
	--- Karten fliegen nacheinander ein (Sekunden Abstand).
	cardStagger = 0.08,
	--- Schutz, falls der Server nie antwortet: danach darf wieder geklickt werden (Sekunden).
	busyTimeoutSeconds = 15,
}

local TraitPick = {}

function TraitPick.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local C = Theme.colors
	local localPlayer = Players.LocalPlayer

	local handle = {}
	local gui: ScreenGui? = nil
	local busy = false
	local busyToken = 0
	--- Knöpfe der offenen Wahl mit ihrem Text (zum Zurücksetzen nach "…").
	local buttons: { { button: TextButton, label: string } } = {}

	local function playSound(key: string)
		local sound = ctx.getController("SoundController")
		if sound ~= nil and type(sound.play) == "function" then
			pcall(sound.play, key)
		end
	end

	local function offerOf(): ({ any }, any)
		local state = State.get("rebirth")
		if type(state) ~= "table" or type(state.traitOffer) ~= "table" then
			return {}, state
		end
		local list = {}
		for _, card in state.traitOffer do
			if type(card) == "table" and type(card.id) == "string" and type(card.index) == "number" then
				table.insert(list, card)
			end
		end
		return list, state
	end

	local function textOr(value: any, fallback: string): string
		if type(value) == "string" and value ~= "" then
			return value
		end
		return fallback
	end

	local function setBusy(on: boolean, clicked: TextButton?)
		busy = on
		busyToken += 1
		local mine = busyToken
		for _, entry in buttons do
			if entry.button.Parent ~= nil then
				Kit.setButton(entry.button, {
					enabled = not on,
					text = if on and entry.button == clicked then "…" else entry.label,
				})
			end
		end
		if on then
			task.delay(SETTINGS.busyTimeoutSeconds, function()
				if mine == busyToken and busy then
					setBusy(false)
					handle.refresh()
				end
			end)
		end
	end

	--- Kennung des offenen Angebots ("" = keins): die IDs der Karten.
	function handle.offerKey(): string
		local cards = offerOf()
		local ids = {}
		for _, card in cards do
			table.insert(ids, `{card.index}:{card.id}`)
		end
		return table.concat(ids, ",")
	end

	function handle.isOpen(): boolean
		return gui ~= nil and gui.Parent ~= nil
	end

	function handle.hide()
		if gui then
			gui:Destroy()
			gui = nil
		end
		table.clear(buttons)
		busy = false
		busyToken += 1
	end

	--- Wählt Karte `card` (Server prüft). Erfolg: Meldung, Fenster zu; kommt ein weiteres Angebot (Nachholen),
	--- erscheint es nach dem nächsten State "rebirth" (MenuController).
	local function choose(card, button: TextButton)
		if busy then
			return
		end
		setBusy(true, button)
		local key = handle.offerKey()
		task.spawn(function()
			local ok, result = Remotes.invoke("Rebirth", "ChooseTrait", card.index, card.id)
			if ok and type(result) == "table" and result.ok == true then
				playSound("reward")
				Kit.toast(textOr(result.toast, Traits.texts.pickedToast), "success", 6)
				handle.hide()
				if type(handle.onPicked) == "function" then
					pcall(handle.onPicked, result, key)
				end
				task.spawn(State.refreshRebirth)
				return
			end
			setBusy(false)
			local text = if ok and type(result) == "table"
				then textOr(result.message, Traits.messages.failed)
				else "Keine Antwort vom Server. Bitte nochmal."
			Kit.toast(text, "warning", 5)
			playSound("error")
			-- Neuer Stand (z. B. ersetztes Angebot) kommt mit State "rebirth" -> refresh()
			task.spawn(State.refreshRebirth)
		end)
	end

	--- Eine Karte in der Seltenheitsfarbe.
	local function buildCard(parent, card, order: number, width: number, height: number, compact: boolean)
		local tierColor = Theme.rarityColor(card.tier)
		local frame = Kit.new("Frame", {
			Name = "Card" .. tostring(order),
			Size = UDim2.fromOffset(width, height),
			LayoutOrder = order,
			BackgroundColor3 = C.panelDark:Lerp(tierColor, 0.22),
			BackgroundTransparency = 0,
			corner = Theme.corner.l,
			stroke = { color = tierColor, thickness = if card.tier == "Legendary" or card.tier == "Epic" then 5 else 4 },
			gradient = Theme.gradients.panel,
		}, parent)

		-- Band oben: Seltenheit
		local band = Kit.new("Frame", {
			Name = "Tier",
			Size = UDim2.new(1, 0, 0, if compact then 26 else 32),
			BackgroundColor3 = tierColor,
			BackgroundTransparency = 0,
			corner = Theme.corner.l,
		}, frame)
		Kit.new("TextLabel", {
			Name = "TierName",
			Size = UDim2.fromScale(1, 1),
			Text = textOr(card.tierName, Traits.tierName(card.tier)),
			Font = Theme.font.title,
			TextSize = if compact then Theme.textSize.body else Theme.textSize.large,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			textStroke = { color = C.outline, thickness = 2 },
		}, band)

		local buttonHeight = if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight
		local body = Kit.new("Frame", {
			Name = "Body",
			Position = UDim2.fromOffset(0, if compact then 28 else 36),
			Size = UDim2.new(1, 0, 1, -((if compact then 28 else 36) + buttonHeight + 14)),
			pad = { l = 10, r = 10, t = 2, b = 2 },
			list = { dir = "V", gap = if compact then 2 else 6, ha = "Center", va = "Center" },
		}, frame)
		Kit.new("TextLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(if compact then 40 else 64, if compact then 40 else 64),
			LayoutOrder = 1,
			Text = Theme.emoji(textOr(card.icon, "star")),
			TextSize = if compact then 30 else 48,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, body)
		Kit.label({
			parent = body,
			name = "Name",
			text = textOr(card.name, card.id),
			textSize = if compact then Theme.textSize.body + 1 else Theme.textSize.header,
			title = true,
			color = C.text,
			align = "Center",
			outline = { color = C.outline },
			layoutOrder = 2,
		})
		Kit.label({
			parent = body,
			name = "Effect",
			text = textOr(card.text, ""),
			textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body + 1,
			bold = true,
			color = C.text,
			align = "Center",
			layoutOrder = 3,
		})
		if type(card.ownedText) == "string" and card.ownedText ~= "" then
			Kit.label({
				parent = body,
				name = "Owned",
				text = card.ownedText,
				textSize = Theme.textSize.small,
				bold = true,
				color = C.textDim,
				align = "Center",
				layoutOrder = 4,
			})
		end

		local button: TextButton
		button = Kit.button({
			parent = frame,
			name = "Choose",
			text = Traits.texts.pickButton,
			style = "primary",
			width = width - 24,
			height = buttonHeight,
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -10),
			textSize = if compact then Theme.textSize.large else Theme.textSize.header,
			onClick = function()
				choose(card, button)
			end,
		})
		table.insert(buttons, { button = button, label = Traits.texts.pickButton })
		return frame
	end

	local function render()
		local cards, _state = offerOf()
		if #cards == 0 then
			handle.hide()
			return
		end
		if gui then
			gui:Destroy()
		end
		table.clear(buttons)
		busy = false

		local playerGui = localPlayer:WaitForChild("PlayerGui")
		local newGui = Instance.new("ScreenGui")
		newGui.Name = "TraitPick"
		newGui.ResetOnSpawn = false
		newGui.IgnoreGuiInset = false
		newGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		newGui.DisplayOrder = tonumber(Traits.ui.displayOrder) or 16
		newGui.Parent = playerGui
		gui = newGui

		local scale = math.max(Kit.getScale(), 0.1)
		local root = Kit.new("Frame", {
			Name = "Root",
			Size = UDim2.fromScale(1 / scale, 1 / scale),
		}, newGui)
		Kit.new("UIScale", { Scale = scale }, root)
		-- Abdunkelung (fängt Klicks ab)
		Kit.new("TextButton", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.overlay,
			BackgroundTransparency = SETTINGS.dimTransparency,
			Text = "",
			AutoButtonColor = false,
		}, root)

		local compact = Kit.isCompact()
		local viewport = Kit.getViewport()
		local gap = if compact then SETTINGS.cardGapCompact else SETTINGS.cardGap
		local width = SETTINGS.cardWidth
		local height = SETTINGS.cardHeight
		if compact then
			width = math.min(SETTINGS.cardWidthCompact, math.floor((viewport.X - 24 - gap * (#cards - 1)) / #cards))
			height = SETTINGS.cardHeightCompact
		end

		local column = Kit.new("Frame", {
			Name = "Column",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(math.max(width * #cards + gap * (#cards - 1), 320), 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			list = { dir = "V", gap = if compact then 6 else 12, ha = "Center" },
		}, root)
		Kit.label({
			parent = column,
			name = "Title",
			text = `{Theme.emoji("star")} {Traits.texts.pickTitle}`,
			textSize = if compact then Theme.textSize.header else Theme.textSize.title + 4,
			title = true,
			color = C.accent,
			align = "Center",
			outline = { color = C.outline },
			layoutOrder = 1,
		})
		Kit.label({
			parent = column,
			name = "Subtitle",
			text = Traits.texts.pickSubtitle,
			textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body + 1,
			bold = true,
			color = C.text,
			align = "Center",
			outline = { color = C.outline },
			layoutOrder = 2,
		})
		local row = Kit.new("Frame", {
			Name = "Cards",
			Size = UDim2.new(1, 0, 0, height),
			LayoutOrder = 3,
			list = { dir = "H", gap = gap, ha = "Center", va = "Center" },
		}, column)
		for index, card in cards do
			local frame = buildCard(row, card, index, width, height, compact)
			-- Einflug: von unten, nacheinander
			local scaleMod = Kit.new("UIScale", { Scale = 0.6 }, frame)
			task.delay((index - 1) * SETTINGS.cardStagger, function()
				if scaleMod.Parent ~= nil then
					TweenService:Create(scaleMod, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						Scale = 1,
					}):Play()
				end
			end)
		end
		local laterButton = Kit.button({
			parent = column,
			name = "Later",
			text = Traits.texts.laterButton,
			style = "secondary",
			width = SETTINGS.laterWidth,
			height = if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight,
			layoutOrder = 4,
			textSize = Theme.textSize.large,
			onClick = function()
				if busy then
					return
				end
				handle.hide()
				Kit.toast(Traits.texts.pendingHint, "info", 5)
				if type(handle.onLater) == "function" then
					handle.onLater()
				end
			end,
		})
		table.insert(buttons, { button = laterButton, label = Traits.texts.laterButton })
		playSound("flip")
	end

	--- Zeigt das offene Angebot (aus State "rebirth"). Ohne Angebot: nichts. Rückgabe: true, wenn sichtbar.
	-- STUDIO-TEST: Handy quer: 3 Karten und "Später" ohne Überlappung; Doppeltipp auf "Wählen" wählt nur einmal.
	function handle.show(): boolean
		local cards = offerOf()
		if #cards == 0 then
			handle.hide()
			return false
		end
		local ok, err = pcall(render)
		if not ok then
			warn(`[Menü] Trait-Wahl konnte nicht gezeigt werden: {err}`)
			handle.hide()
			return false
		end
		return handle.isOpen()
	end

	--- Neu zeichnen, falls offen (neues Angebot) oder schliessen (kein Angebot mehr). Während einer Anfrage nicht.
	function handle.refresh()
		if not handle.isOpen() or busy then
			return
		end
		local cards = offerOf()
		if #cards == 0 then
			handle.hide()
			return
		end
		-- Nur neu bauen, wenn sich die Karten geändert haben
		local same = #cards == #buttons - 1
		if same and gui then
			for index, card in cards do
				local frame = gui:FindFirstChild("Card" .. tostring(index), true)
				local nameLabel = if frame then frame:FindFirstChild("Name", true) else nil
				if nameLabel == nil or nameLabel.Text ~= textOr(card.name, card.id) then
					same = false
					break
				end
			end
		end
		if not same then
			pcall(render)
		end
	end

	return handle
end

return TraitPick
