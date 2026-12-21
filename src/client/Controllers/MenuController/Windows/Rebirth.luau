--!nonstrict
--[[
	Windows/Rebirth.luau – Rebirth-Fenster im Stil «Sonniges Urzeittal» (Phase 2 UI, 09.12.2026, Agent REBIRTH).

	Nach Referenz 06_Rebirth (nur Aufbau übernommen):
	  - Tafel mit roter Kopfleiste (Theme.menuFamily.Rebirth = "progress"), ♻️-Icon schräg, rechts "♻️ N" (Rebirths).
	  - Vorher -> Nachher als grosse Kacheln, eine Zeile je Eintrag in SETTINGS.rows (aus state.preview des Servers):
	    Glück-Faktor (blau), Glück-Deckel (gelb), Münzen (gelb -> rot, weil sie weg sind). Weniger nach dem Rebirth
	    = rote Kachel, gleich = graue Kachel.
	  - Hinweiszeile (bereit: "Rebirth setzt Münzen und Dino-Level zurück", sonst der Grund vom Server), darunter der
	    grüne Glück-Balken (state.progress).
	  - Unten in der Tafel: "Rebirth" (grün, Fossilien-Preis als Pille) und "Überspringen" (violett, Robux-Preis).
	Ablauf:
	  - "Rebirth" öffnet zuerst die Warnung "BIST DU SICHER?" (showWarning, Band "dialogs"): Dinos gehen verloren, ausser
	    sie stehen im Park; dazu was man verliert und behält. Knöpfe: "Rebirth" (1 Sekunde halten), "Zum Park"
	    (Park-Terminal), "Zurück". Erst das Halten ruft Rebirth.Request. Danach schliesst
	    das Fenster; Effekt (RebirthFx) und die Trait-Wahl (TraitPick, Agent HUD) startet MenuController/init.luau
	    mit Rebirth.Done.
	  - Offenes Trait-Angebot (state.traitPending): der grüne Knopf wird gelb "Trait wählen" und ruft nur
	    ctx.showTraitPick() auf.
	  - "Überspringen" ruft Rebirth.Skip (docs/systeme/Rebirth.md 5a): gespeichertes Überspringen sofort, sonst
	    Chancen (oddsRequired, Dialog aus ctx.purchase) und danach das Roblox-Kauffenster.
	Regeln (docs/NEUBAU_ENTSCHEIDE.md): Münzen weg, Dinos bleiben (Level 1), Fossilien und Traits bleiben, Rebirth in
	jedem Zeitalter, danach Start in Trias, Überspringen kostet Robux. Der SERVER prüft alles; das Fenster zeigt an.

	Remotes (System "Rebirth"): GetState/State (über State, Schlüssel "rebirth"), Request, Skip.
	Öffnen: ctx.open("Rebirth") (HUD-Knopf, HUD-Anzeige, "Rebirth bereit!"). API: open, close, isOpen.
	Bild ohne Studio: tools/uiview/neu/screens_rebirth.py (gleiche Masse und Texte).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local RebirthConfig = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local TraitsConfig = require(ConfigFolder:WaitForChild("Traits") :: ModuleScript)

local UIStyle = script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)

-- Offene Werte (virtuelle Pixel, leicht änderbar). "Compact" = Handy quer (Kit.isCompact).
local SETTINGS = {
	size = Vector2.new(780, 500), -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	--- Vorher -> Nachher (Reihenfolge = Anzeige). id = Zeile aus state.preview (RebirthService.buildPreview),
	--- icon = UiIcons-Name, color = Kachelfarbe (Theme.buttons). Nach dem Rebirth weniger ("down") = "deny".
	rows = {
		{ id = "luck", icon = "luck", color = "info" },
		{ id = "factor", icon = "coins", color = "info" },
		{ id = "cap", icon = "trophy", color = "amber" },
		{ id = "coins", icon = "coins", color = "amber" },
	},
	rowHeight = 58,
	rowHeightCompact = 42,
	rowGap = 12,
	rowGapCompact = 4,
	labelWidth = 150,
	labelWidthCompact = 110,
	labelSize = 19,
	labelSizeCompact = 15,
	arrowWidth = 64,
	arrowWidthCompact = 44,
	statusHeight = 26,
	statusHeightCompact = 18,
	progressHeightCompact = 22,
	buttonWidth = 230,
	buttonWidthCompact = 196,
	buttonHeightCompact = 48,
	buttonGap = 18,
	--- Platz unter den Knöpfen für die Preis-Pille (hängt 13 px unter den Knopf).
	pillSpace = 13,
	--- Bestätigung "BIST DU SICHER?" (Kit.confirm): höchstens 4 Einträge je Liste mit etwa 26 Zeichen, sonst wird es
	--- auf dem Handy eng. Die ausführlichen Listen schickt der Server (state.loses / state.keeps, Config/Rebirth).
	confirmLoses = { "Dinos not in the park", "All coins (start: 300)", "Park upgrades", "Eras and eggs" },
	confirmKeeps = { "Dinos in the park (level 1) *", "Luck and money bonus", "Fossils, potions, traits", "Purchases, trophies, index" },
	confirmNote = "* Locked until their era is open again.",
	--- Warnfenster (19.12.2026, Wunsch des Nutzers): Grösse und Knopf-Breiten (Rebirth, Zum Park, Zurück).
	confirmSize = Vector2.new(690, 400),
	confirmButtons = { 230, 190, 160 },
	readyText = "Rebirth resets everything except bonuses and dinos in the park",
	loadingText = "Loading rebirth ...",
	loadFailedText = "Rebirth data is missing. Close the window and try again in a moment.",
	--- Notausgang, falls der Server nie antwortet: danach darf wieder geklickt werden (Sekunden).
	-- STUDIO-TEST: Server antwortet normalerweise sofort; 20 s nur als Notausgang.
	busyTimeoutSeconds = 20,
	--- Pfeil zwischen Vorher und Nachher: ASCII, damit LuckiestGuy ihn sicher hat (kein Emoji-Ersatz).
	arrowGlyph = ">",
}

--- Kurztext oder Ersatz.
local function textOr(value: any, fallback: string): string
	if type(value) == "string" and value ~= "" then
		return value
	end
	return fallback
end

return function(ctx)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local OldKit = ctx.Kit -- nur für Meldungen (Toasts liegen im eigenen ScreenGui, DisplayOrder 100)
	local messages = RebirthConfig.messages

	local handle = {}
	local panel = nil
	local rows = {} -- id -> { frame, label, before, after }
	local statusLabel = nil
	local progressBar = nil
	local rebirthButton = nil
	local skipButton = nil
	local compact = false
	local busy = false
	local busyToken = 0
	local skipBusy = false
	local loadFailed = false

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function toast(text: string, kind: string?, seconds: number?)
		if OldKit and type(OldKit.toast) == "function" then
			OldKit.toast(text, kind or "info", seconds)
		end
	end

	local function playSound(key: string)
		if type(ctx.callController) == "function" then
			ctx.callController("SoundController", "play", key)
		end
	end

	local function getState()
		local state = State.get("rebirth")
		if type(state) == "table" then
			return state
		end
		return nil
	end

	local function previewRow(state, id: string)
		for _, row in (if type(state.preview) == "table" then state.preview else {}) do
			if type(row) == "table" and row.id == id then
				return row
			end
		end
		return nil
	end

	--- Text der Preis-Pille unter einem Bonbon-Knopf (Kit.button mit pill) ändern.
	local function setPill(candy, text: string)
		local pill = candy.button:FindFirstChild("Pill")
		local price = pill and pill:FindFirstChild("Price")
		if price and price:IsA("TextLabel") then
			price.Text = text
		end
	end

	---------------------------------------------------------------------------
	-- Kachel (wie ein Bonbon-Knopf, aber ohne Klick): Lippe, Verlauf, Glanz, Icon links schräg, Wert gross
	---------------------------------------------------------------------------
	local function makeTile(parent: Instance, name: string, iconName: string, height: number)
		local lip = Theme.candy.lipHeight
		local radius = Theme.corner.button
		local frame = Kit.new("Frame", {
			Name = name,
			BackgroundColor3 = Theme.lipColor(Theme.buttons.info),
			BackgroundTransparency = 0,
			ZIndex = 2,
			corner = radius,
			stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
		}, parent)
		local body = Kit.new("Frame", {
			Name = "Body",
			Size = UDim2.new(1, 0, 1, -lip),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 3,
			corner = radius,
			gradient = Theme.buttons.info,
		}, frame)
		local gradient = body:FindFirstChildOfClass("UIGradient")
		local inset = Theme.candy.glossInset
		Kit.new("Frame", {
			Name = "Gloss",
			Position = UDim2.fromOffset(inset, math.max(2, inset - 2)),
			Size = UDim2.new(1, -2 * inset, Theme.candy.glossHeight, 0),
			BackgroundColor3 = Theme.colors.white,
			BackgroundTransparency = Theme.candy.glossTransparency,
			ZIndex = 4,
			corner = math.max(4, radius - 4),
			gradient = { rotation = 90, transparency = NumberSequence.new(0, 0.5) },
		}, body)
		local iconSize = math.floor((height - lip) * 0.86)
		Kit.icon(iconName, iconSize, body, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, 0),
			Rotation = -10,
			ZIndex = 5,
		})
		local textSize = math.floor((height - lip) * 0.58)
		local value = Kit.text({
			Name = "Value",
			text = "",
			font = "title",
			size = textSize,
			Position = UDim2.fromOffset(iconSize + 4, 0),
			Size = UDim2.new(1, -(iconSize + 12), 1, 0),
			TextScaled = true,
			ZIndex = 5,
		}, body)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = textSize
		limit.MinTextSize = 10
		limit.Parent = value
		return {
			frame = frame,
			set = function(text: string, color: string)
				local colors = Kit.tabColors(color)
				frame.BackgroundColor3 = Theme.lipColor(colors)
				if gradient then
					gradient.Color = Theme.sequence(colors)
				end
				value.Text = text
			end,
		}
	end

	---------------------------------------------------------------------------
	-- Anzeigen
	---------------------------------------------------------------------------
	local function render()
		if panel == nil then
			return
		end
		local state = getState()
		if state == nil then
			panel.setInfo("")
			statusLabel.Text = if loadFailed then SETTINGS.loadFailedText else SETTINGS.loadingText
			statusLabel.TextColor3 = Theme.colors.textDim
			for _, spec in SETTINGS.rows do
				local row = rows[spec.id]
				row.label.Text = textOr(RebirthConfig.texts.preview and RebirthConfig.texts.preview[spec.id], spec.id)
				row.before.set("…", "inactive")
				row.after.set("…", "inactive")
			end
			progressBar.set(0, 1, "…")
			rebirthButton.setColor("inactive")
			skipButton.button.Visible = false
			return
		end

		panel.setInfo(Kit.integer(tonumber(state.count) or 0))

		-- Vorher -> Nachher
		for _, spec in SETTINGS.rows do
			local row = rows[spec.id]
			local data = previewRow(state, spec.id)
			row.frame.Visible = data ~= nil
			if data then
				row.label.Text = textOr(data.label, spec.id)
				row.before.set(tostring(data.beforeText or data.before or ""), spec.color)
				local afterColor = if data.change == "down" then "deny" elseif data.change == "same" then "inactive" else spec.color
				row.after.set(tostring(data.afterText or data.after or ""), afterColor)
			end
		end

		-- Hinweiszeile: bereit (weiss) oder Grund vom Server (gelb)
		local status: string
		local ready = false
		if state.enabled == false then
			status = messages.disabled
		elseif state.traitPending == true then
			status = messages.traitPending
		elseif state.canRebirth == true then
			status = SETTINGS.readyText
			ready = true
		else
			status = textOr(state.blockedText, messages.failed)
		end
		statusLabel.Text = status
		statusLabel.TextColor3 = if ready then Theme.colors.text else Theme.colors.accent

		-- Glück-Balken
		local progress = if type(state.progress) == "table" then state.progress else {}
		local required = tonumber(progress.required) or 0
		progressBar.set(tonumber(progress.current) or 0, if required > 0 then required else 1, textOr(progress.text, ""))

		-- Knöpfe
		if busy then
			rebirthButton.setText("…")
			rebirthButton.setColor("inactive")
		elseif state.traitPending == true then
			rebirthButton.setText(textOr(TraitsConfig.texts and TraitsConfig.texts.pendingButton, "Choose trait"))
			rebirthButton.setColor("amber")
		else
			rebirthButton.setText(RebirthConfig.texts.buttonLabel)
			rebirthButton.setColor(if state.canRebirth == true then "confirm" else "inactive")
		end
		setPill(rebirthButton, if (tonumber(state.price) or 0) <= 0 then "Free" else textOr(state.priceText, Kit.integer(tonumber(state.price) or 0)))

		local skip = if type(state.skip) == "table" then state.skip else nil
		local showSkip = skip ~= nil and skip.enabled == true
		skipButton.button.Visible = showSkip
		if showSkip then
			skipButton.setColor(if skip.available == true and not skipBusy then "robux" else "inactive")
			setPill(skipButton, if (tonumber(skip.stored) or 0) > 0 then "Free" else `R$ {Kit.integer(tonumber(skip.price) or 0)}`)
		end
		-- ohne Überspringen steht "Rebirth" allein in der Mitte
		rebirthButton.button.AnchorPoint = if showSkip then Vector2.new(1, 1) else Vector2.new(0.5, 1)
		rebirthButton.button.Position = UDim2.new(0.5, if showSkip then -SETTINGS.buttonGap / 2 else 0, 1, -SETTINGS.pillSpace)
	end

	---------------------------------------------------------------------------
	-- Rebirth (Bestätigung, dann Rebirth.Request)
	---------------------------------------------------------------------------
	local function setBusy(value: boolean)
		busy = value
		busyToken += 1
		local mine = busyToken
		if value then
			task.delay(SETTINGS.busyTimeoutSeconds, function()
				if busy and busyToken == mine then
					busy = false
					render()
				end
			end)
		end
		render()
	end

	--- Ruft Rebirth.Request. Antwort: { ok = true, count } oder { ok = false, code, message }.
	local function startRebirth()
		if busy then
			return
		end
		local state = getState()
		if state == nil or state.canRebirth ~= true then
			return
		end
		setBusy(true)
		task.spawn(function()
			local ok, result = Remotes.invoke("Rebirth", "Request")
			setBusy(false)
			if ok and type(result) == "table" and result.ok == true then
				-- Effekt, Sound und danach die Trait-Wahl kommen mit Rebirth.Done (MenuController/init.luau).
				-- Fenster zu, damit nichts über dem Effekt und der Trait-Wahl liegt.
				handle.close()
				task.delay(0.5, State.refreshRebirth)
				return
			end
			if not ok then
				-- Keine Antwort: der Rebirth kann trotzdem passiert sein. Nicht automatisch wiederholen.
				toast("No answer from the server. Check your progress before you try again.", "warning", 6)
				playSound("error")
				task.spawn(State.refreshRebirth)
				return
			end
			local code = if type(result) == "table" then result.code else nil
			toast(Util.messageOf(result, messages[tostring(code)] or messages.failed), "warning", 5)
			playSound("error")
			task.spawn(State.refreshRebirth)
		end)
	end

	--- Warnung vor dem Rebirth (19.12.2026, Wunsch des Nutzers): Dinos im Park speichern, "Rebirth" nur mit Halten.
	local function showWarning(state)
		local texts = RebirthConfig.texts
		local saved = math.max(tonumber(state.parkSaved) or 0, 0)
		local capacity = math.max(tonumber(state.parkCapacity) or 0, saved)
		local warning = nil
		local closed = false
		local function finish(action: (() -> ())?)
			if closed then
				return
			end
			closed = true
			if warning.isOpen() then
				warning.close()
			end
			task.delay(Theme.anim.closeTime + 0.05, function()
				warning.destroy()
			end)
			if action then
				task.spawn(action)
			end
		end
		local widths = SETTINGS.confirmButtons
		local buttonH = Theme.sizes.buttonHeight
		warning = Kit.panel({
			name = "RebirthWarning",
			title = texts.confirmTitle,
			icon = "rebirth",
			family = "progress",
			band = "dialogs",
			size = SETTINGS.confirmSize,
			closeOnDim = false,
			footer = {
				{
					name = "Rebirth",
					text = texts.confirmHold,
					color = "amber",
					textSize = 22,
					size = Vector2.new(widths[1], buttonH),
					hold = RebirthConfig.confirm.holdSeconds,
					onClick = function()
						finish(startRebirth)
					end,
				},
				{
					name = "Park",
					text = texts.confirmParkButton,
					icon = "park",
					color = "confirm",
					textSize = 22,
					size = Vector2.new(widths[2], buttonH),
					onClick = function()
						finish(function()
							handle.close()
							ctx.open("Park", { slot = "terminal" })
						end)
					end,
				},
				{
					name = "Back",
					text = texts.confirmNo,
					color = "deny",
					textSize = 22,
					size = Vector2.new(widths[3], buttonH),
					onClick = function()
						finish(nil)
					end,
				},
			},
			onClose = function()
				finish(nil)
			end,
		})
		local body = warning.body
		local small = Kit.isCompact()
		local warnH = if small then 46 else 56
		local parkH = if small then 24 else 30
		local noteH = if small then 16 else 20
		Kit.text({
			Name = "Warning",
			text = texts.confirmWarning,
			font = "title",
			size = if small then 19 else 23,
			Size = UDim2.new(1, -16, 0, warnH),
			Position = UDim2.fromOffset(8, 0),
			TextWrapped = true,
		}, body)
		Kit.text({
			Name = "ParkCount",
			text = if saved > 0 then RebirthConfig.fill(texts.confirmPark, { saved = saved, capacity = capacity }) else texts.confirmPark0,
			font = "title",
			size = if small then 18 else 22,
			color = if saved > 0 then Theme.colors.check else Theme.colors.accent,
			Size = UDim2.new(1, -16, 0, parkH),
			Position = UDim2.fromOffset(8, warnH),
		}, body)
		local top = warnH + parkH + 4
		local function column(head: string, entries: { string }, color: Color3, x: number)
			local col = Kit.new("Frame", {
				Name = "Column",
				Position = UDim2.new(x, if x > 0 then 5 else 0, 0, top),
				Size = UDim2.new(0.5, -5, 1, -top - noteH),
				BackgroundColor3 = Theme.colors.field,
				BackgroundTransparency = 0,
				corner = Theme.corner.field,
				stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
				pad = { l = 10, r = 8, t = 5, b = 5 },
				list = { dir = "V", gap = 0, va = "Center" },
			}, body)
			local share = 1 / (#entries + 1)
			local function line(text: string, order: number, size: number, title: boolean)
				local label = Kit.text({
					Name = if title then "Head" else "Entry",
					text = text,
					font = if title then "title" else nil,
					size = size,
					align = "Left",
					color = if title then color else Theme.colors.text,
					Size = UDim2.fromScale(1, share),
					LayoutOrder = order,
					TextScaled = true,
				}, col)
				local limit = Instance.new("UITextSizeConstraint")
				limit.MaxTextSize = size
				limit.MinTextSize = 8
				limit.Parent = label
			end
			line(head, 0, 19, true)
			for i, entry in entries do
				line("• " .. entry, i, 16, false)
			end
		end
		column(texts.confirmLosesTitle, SETTINGS.confirmLoses, Theme.buttons.deny.top, 0)
		column(texts.confirmKeepsTitle, SETTINGS.confirmKeeps, Theme.buttons.confirm.top, 0.5)
		Kit.text({
			Name = "Note",
			text = SETTINGS.confirmNote,
			size = if small then 12 else 14,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, 2),
			Size = UDim2.new(1, -16, 0, noteH),
		}, body)
		warning.open()
	end

	local function onRebirthClick()
		if busy then
			return
		end
		local state = getState()
		if state == nil then
			return
		end
		if state.traitPending == true then
			-- Trait-Wahl gehört dem HUD (TraitPick); hier nur aufrufen.
			handle.close()
			local shown = type(ctx.showTraitPick) == "function" and ctx.showTraitPick() == true
			if not shown then
				toast("You can choose again in a moment (not during a battle).", "info", 4)
			end
			return
		end
		if state.canRebirth ~= true then
			toast(textOr(state.blockedText, messages.failed), "warning", 4)
			Kit.sound("error")
			return
		end
		showWarning(state)
	end

	---------------------------------------------------------------------------
	-- Überspringen (Rebirth.Skip, Robux)
	---------------------------------------------------------------------------
	local function requestSkip(retried: boolean)
		if skipBusy then
			return
		end
		skipBusy = true
		render()
		local ok, result = Remotes.invoke("Rebirth", "Skip")
		skipBusy = false
		render()
		if not ok or type(result) ~= "table" then
			toast("Skipping is not possible right now.", "warning")
			playSound("error")
			return
		end
		local code = result.code
		if code == "oddsRequired" and not retried then
			local purchase = ctx.purchase
			if type(result.odds) == "table" and purchase and type(purchase.showDialog) == "function" then
				-- STUDIO-TEST: Der Chancen-Dialog liegt (noch) im alten Kit "DinoMenus" (DisplayOrder 10) unter dieser
				-- Tafel (16). Darum zuerst das Fenster zu; "Weiter zum Kauf" fragt den Server erneut (dann ohne Chancen).
				handle.close()
				purchase.showDialog(result.odds, function()
					task.spawn(requestSkip, true)
				end)
			else
				toast(Util.messageOf(result, "The odds could not be loaded."), "warning")
				playSound("error")
			end
			return
		end
		if result.ok == true then
			if code == "filled" then
				toast(Util.messageOf(result, messages.skipDone), "success", 5)
				Kit.sound("claim")
			elseif code == "prompted" then
				toast("The Roblox purchase window was opened.", "info")
			elseif code == "simulated" then
				toast("Purchase simulated (Studio test only).", "info")
			end
			task.spawn(State.refreshRebirth)
			return
		end
		toast(Util.messageOf(result, messages[tostring(code)] or messages.skipDisabled), "warning", 5)
		playSound("error")
	end

	local function onSkipClick()
		local state = getState()
		if state == nil or skipBusy then
			return
		end
		local skip = if type(state.skip) == "table" then state.skip else nil
		if skip == nil or skip.enabled ~= true then
			toast(messages.skipDisabled, "info", 4)
			return
		end
		if skip.available ~= true then
			local full = type(state.progress) == "table" and (tonumber(state.progress.ratio) or 0) >= 1
			toast(if full then messages.skipNotNeeded else messages.skipDisabled, "info", 4)
			return
		end
		task.spawn(requestSkip, false)
	end

	---------------------------------------------------------------------------
	-- Aufbau (beim ersten Öffnen, dann ist die Bildschirmgrösse bekannt)
	---------------------------------------------------------------------------
	local function build()
		Kit.screen("menus")
		compact = Kit.isCompact()
		panel = Kit.panel({
			name = "Rebirth",
			title = RebirthConfig.texts.title,
			icon = "rebirth",
			family = Theme.menuFamily.Rebirth,
			size = SETTINGS.size,
			info = "",
			infoIcon = "rebirth",
		})
		local body = panel.body
		local rowH = if compact then SETTINGS.rowHeightCompact else SETTINGS.rowHeight
		local rowGap = if compact then SETTINGS.rowGapCompact else SETTINGS.rowGap
		local labelW = if compact then SETTINGS.labelWidthCompact else SETTINGS.labelWidth
		local arrowW = if compact then SETTINGS.arrowWidthCompact else SETTINGS.arrowWidth
		local statusH = if compact then SETTINGS.statusHeightCompact else SETTINGS.statusHeight
		local progressH = if compact then SETTINGS.progressHeightCompact else Theme.sizes.progressHeight
		local buttonH = if compact then SETTINGS.buttonHeightCompact else Theme.sizes.buttonHeight
		local buttonW = if compact then SETTINGS.buttonWidthCompact else SETTINGS.buttonWidth
		local gap = if compact then 8 else 12

		-- von unten nach oben: Knöpfe (mit Pille), Balken, Hinweis, darüber die Zeilen
		local buttonsTop = SETTINGS.pillSpace + buttonH
		local progressBottom = buttonsTop + gap
		local statusBottom = progressBottom + progressH + (if compact then 3 else 4)
		local rowsBottom = statusBottom + statusH + (if compact then 4 else 8)

		local rowsFrame = Kit.new("Frame", {
			Name = "Rows",
			Size = UDim2.new(1, 0, 1, -rowsBottom),
			list = { dir = "V", gap = rowGap, ha = "Center", va = "Center" },
		}, body)
		for i, spec in SETTINGS.rows do
			local frame = Kit.new("Frame", {
				Name = "Row_" .. spec.id,
				Size = UDim2.new(1, 0, 0, rowH),
				LayoutOrder = i,
			}, rowsFrame)
			local labelSize = if compact then SETTINGS.labelSizeCompact else SETTINGS.labelSize
			local label = Kit.text({
				Name = "Label",
				text = "",
				font = "title",
				size = labelSize,
				align = "Left",
				Size = UDim2.new(0, labelW - 8, 1, 0),
				TextScaled = true, -- "Glück-Faktor" ist ein Wort: lieber kleiner als abgeschnitten
			}, frame)
			local labelLimit = Instance.new("UITextSizeConstraint")
			labelLimit.MaxTextSize = labelSize
			labelLimit.MinTextSize = 10
			labelLimit.Parent = label
			local before = makeTile(frame, "Before", spec.icon, rowH)
			before.frame.Position = UDim2.new(0, labelW, 0, 0)
			before.frame.Size = UDim2.new(0.5, -(labelW + arrowW) / 2, 1, 0)
			Kit.text({
				Name = "Arrow",
				text = SETTINGS.arrowGlyph,
				font = "title",
				size = math.floor(rowH * 0.72),
				Position = UDim2.new(0.5, (labelW - arrowW) / 2, 0, 0),
				Size = UDim2.new(0, arrowW, 1, 0),
			}, frame)
			local after = makeTile(frame, "After", spec.icon, rowH)
			after.frame.Position = UDim2.new(0.5, (labelW + arrowW) / 2, 0, 0)
			after.frame.Size = UDim2.new(0.5, -(labelW + arrowW) / 2, 1, 0)
			rows[spec.id] = { frame = frame, label = label, before = before, after = after }
		end

		statusLabel = Kit.text({
			Name = "Status",
			text = "",
			font = "title",
			size = if compact then 15 else 19,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -statusBottom),
			Size = UDim2.new(1, -16, 0, statusH),
			TextScaled = true,
		}, body)
		local statusLimit = Instance.new("UITextSizeConstraint")
		statusLimit.MaxTextSize = if compact then 15 else 19
		statusLimit.MinTextSize = 9
		statusLimit.Parent = statusLabel

		progressBar = Kit.progress({
			name = "LuckBar",
			parent = body,
			color = "confirm",
			anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -progressBottom),
			size = UDim2.new(1, -24, 0, progressH),
			value = 0,
			max = 1,
			text = "",
		})

		rebirthButton = Kit.button({
			name = "RebirthButton",
			text = RebirthConfig.texts.buttonLabel,
			icon = "rebirth",
			color = "confirm",
			size = Vector2.new(buttonW, buttonH),
			anchor = Vector2.new(1, 1),
			position = UDim2.new(0.5, -SETTINGS.buttonGap / 2, 1, -SETTINGS.pillSpace),
			pill = { icon = "currency", text = "" },
			parent = body,
			onClick = onRebirthClick,
		})
		skipButton = Kit.button({
			name = "SkipButton",
			text = textOr(RebirthConfig.texts.skipLabel, "Skip"),
			icon = "boost",
			color = "robux",
			size = Vector2.new(buttonW, buttonH),
			anchor = Vector2.new(0, 1),
			position = UDim2.new(0.5, SETTINGS.buttonGap / 2, 1, -SETTINGS.pillSpace),
			pill = { text = "" },
			parent = body,
			onClick = onSkipClick,
		})
	end

	State.on("rebirth", function()
		loadFailed = false
		if panel and panel.isOpen() then
			render()
		end
	end)

	handle.open = function()
		if panel == nil then
			build()
		end
		panel.open()
		render()
		playSound("rebirthOpen")
		task.spawn(function()
			-- Münzen und Pet-Werte fehlen in der State-Signatur: beim Öffnen frisch holen (docs/systeme/Rebirth.md 5a)
			local ok = State.refreshRebirth()
			if not ok and getState() == nil then
				loadFailed = true
				render()
			end
		end)
	end
	handle.close = function()
		if panel then
			panel.close()
		end
	end
	handle.isOpen = function()
		return panel ~= nil and panel.isOpen()
	end
	return handle
end
