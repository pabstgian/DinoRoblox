--!nonstrict
--[[
	Windows/Rebirth.luau – Rebirth-Fenster (Rebirth- und Welten-System, 07.12.2026).

	Zeigt:
	  - Stufe, Rebirth-Faktor jetzt und danach, erspieltes Glück bis zum Deckel (Balken)
	  - die drei Bedingungen (Welt offen, Glück-Deckel, Preis) mit Balken und Haken
	  - Welten-Liste mit Schwelle und offen/gesperrt, Welten-Glück, nächste Welt
	  - ROT: was verloren geht (loses) und wie viele Dinos; was bleibt (keeps); was man bekommt (gains);
	    Briefkasten-Hinweis, wenn Dinos im Briefkasten liegen
	  - (alt, bis 08.12.2026, ersetzt durch Request, siehe unten:) grosser Knopf "Rebirth" -> Rebirth.Prepare ->
	    rote Bestätigung mit HALTEN (Rebirth.confirm.holdSeconds, 0 = zweiter Klick) -> Rebirth.Confirm(token).
	    Doppelklick-Schutz, abgelaufenes Token -> neu Prepare.

	mega fast-paced 08.12.2026 (Designer: "Rebirth mit einem Druck"):
	  - EIN Druck: der grosse Knopf zeigt state.buttonLabel ("Rebirth jetzt (×1,56)") und ruft sofort
	    Rebirth.Request (ersetzt Prepare/Confirm, kein Halten, kein zweiter Dialog, kein Token). Bis die Antwort da
	    ist, ist der Knopf gesperrt ("…"); Fehler -> Server-Meldung unten rot und als Toast.
	  - Darum steht der Verlust gut sichtbar im Fenster: rote Liste (loses) mit confirmWarning oben, dazu
	    confirmWarning in der Leiste neben dem Knopf, sobald der Rebirth möglich ist. giftHint (Gratis-Dinos aus der
	    Spielzeit gehen zurück in den Briefkasten) beim Briefkasten.
	  - Fortschritt: erspieltes Glück X / Deckel Y aus Siegen UND Zügen (luckWins, luckDraws, luckPerWin,
	    luckPerDraw).
	  - Welten-Liste: 12 Etappen kompakt als 4 Zeilen (Welt) × 3 Felder (I, II, III); gesperrte mit lockedText
	    ("Ab X Glück"), die nächste Etappe hervorgehoben.

	Remotes (System "Rebirth", Vertrag mit dem RebirthService): GetState, State (über MenuController/State,
	Schlüssel "rebirth"), Request. Rebirth.Done und Rebirth.WorldUnlocked hört der MenuController global
	(Effekte in MenuController/RebirthFx.luau). Der SERVER prüft alles; das Fenster zeigt nur an.
	Öffnen: ctx.open("Rebirth") (Menü-Knopf "Rebirth", HUD-Anzeige "Rebirth N · ×F", HUD-Knopf "Rebirth bereit!").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rebirth = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Worlds = require(ConfigFolder:WaitForChild("Worlds") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	width = 1000,
	height = 640,
	columnGap = 12,
	barHeight = 66,
	barHeightCompact = 58,
	--- mega fast-paced 08.12.2026: breiter (230 -> 260, kompakt 170 -> 190), der Knopf zeigt "Rebirth jetzt (×1,56)".
	-- STUDIO-TEST: Passt "Rebirth jetzt (×1,56)" (bzw. ×86,74 nach 20 Rebirths) in den Knopf, auch kompakt (bricht um)?
	buttonWidth = 260,
	buttonWidthCompact = 190,
	--- Fehlermeldung im Fenster so lange zeigen (Sekunden).
	errorSeconds = 8,
	--- Schutz, falls der Server nie antwortet: danach darf wieder geklickt werden (Sekunden).
	-- STUDIO-TEST: Server antwortet normalerweise sofort; 20 s nur als Notausgang.
	busyTimeoutSeconds = 20,
	--- Welten-Liste (mega fast-paced 08.12.2026): Höhe einer Welt-Zeile mit 3 Etappen-Feldern, Breite des Welt-Namens.
	-- STUDIO-TEST: 4 Zeilen × 3 Felder in der linken Spalte (PC) und untereinander (Handy) lesbar? "Ab 12'000 Glück"
	-- passt in ein Feld (TextScaled bis 8 px)?
	stageRowHeight = 42,
	worldNameWidth = 84,
	stageGap = 6,
	colors = {
		loseBg = Color3.fromRGB(62, 20, 26),
		loseText = Color3.fromRGB(255, 150, 150),
		gainBg = Color3.fromRGB(24, 52, 36),
		keepBg = Color3.fromRGB(30, 38, 56),
		mailBg = Color3.fromRGB(28, 44, 70),
		--- Etappen-Felder: offen (grün, dunkel) und gesperrt.
		stageOpenBg = Color3.fromRGB(30, 96, 52),
		stageLockedBg = Color3.fromRGB(26, 30, 46),
	},
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local C = Theme.colors

	local handle = {}
	local scroll = nil
	local statusLabel = nil
	local errorLabel = nil
	local rebirthButton = nil
	local busy = false
	local busyToken = 0
	local errorToken = 0
	local loadFailed = false

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function playSound(key: string): Sound?
		local sound = ctx.getController("SoundController")
		if sound ~= nil and type(sound.play) == "function" then
			local ok, result = pcall(sound.play, key)
			if ok and typeof(result) == "Instance" then
				return result
			end
		end
		return nil
	end

	local function textOr(value: any, fallback: string): string
		if type(value) == "string" and value ~= "" then
			return value
		end
		return fallback
	end

	local function getState()
		local state = State.get("rebirth")
		if type(state) == "table" then
			return state
		end
		return nil
	end

	--- Ersatztexte aus Config, falls der Server ein Feld nicht schickt.
	local function fallbackGains(state): { string }
		local list = {}
		for _, line in Rebirth.texts.gains do
			table.insert(list, Rebirth.fill(line, {
				factor = textOr(state.nextFactorText, Luck.formatMultiplier(Rebirth.getLuckFactor((state.count or 0) + 1))),
				cap = textOr(state.nextCapText, Luck.formatInteger(Luck.capFor((state.count or 0) + 1))),
			}))
		end
		return list
	end

	local function listOf(value: any, fallback: { string }): { string }
		if type(value) == "table" and #value > 0 then
			return value
		end
		return fallback
	end

	--- Text des grossen Knopfs: state.buttonLabel ("Rebirth jetzt (×1,56)"), sonst aus Config (mega fast-paced 08.12.2026).
	local function buttonLabel(state): string
		if state == nil then
			return Rebirth.texts.buttonLabel
		end
		if type(state.buttonLabel) == "string" and state.buttonLabel ~= "" then
			return state.buttonLabel
		end
		local count = tonumber(state.count) or 0
		local factor = textOr(state.nextFactorText, Luck.formatMultiplier(Rebirth.getLuckFactor(count + 1)))
		return Rebirth.fill(Rebirth.texts.buttonReadyLabel, { factor = factor })
	end

	local function plural(count: number, one: string, many: string): string
		return `{Kit.fmt.int(count)} {if count == 1 then one else many}`
	end

	local function showError(text: string)
		errorToken += 1
		local mine = errorToken
		if errorLabel then
			errorLabel.Text = text
			errorLabel.Visible = true
		end
		task.delay(SETTINGS.errorSeconds, function()
			if mine == errorToken and errorLabel then
				errorLabel.Visible = false
			end
		end)
	end

	local function clearError()
		errorToken += 1
		if errorLabel then
			errorLabel.Visible = false
		end
	end

	---------------------------------------------------------------------------
	-- Bausteine
	---------------------------------------------------------------------------
	local function panel(parent, order: number, opts)
		local o = opts or {}
		return Kit.new("Frame", {
			Name = o.name or "Panel",
			Size = o.size or UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			BackgroundColor3 = o.color or C.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			stroke = if o.stroke then { color = o.stroke, thickness = o.strokeThickness or 1.5 } else nil,
			pad = Theme.spacing.m,
			list = { dir = "V", gap = o.gap or 6 },
		}, parent)
	end

	local function title(parent, text: string, order: number, color: Color3?)
		return Kit.label({
			parent = parent,
			text = text,
			textSize = Theme.textSize.large,
			bold = true,
			color = color or C.text,
			layoutOrder = order,
		})
	end

	local function line(parent, text: string, order: number, color: Color3?, bold: boolean?, size: number?)
		return Kit.label({
			parent = parent,
			text = text,
			textSize = size or Theme.textSize.body - 1,
			bold = bold == true,
			color = color or C.text,
			layoutOrder = order,
		})
	end

	--- Runder Haken (erfüllt) oder leerer Kreis (offen), aus Frames gebaut.
	local function checkIcon(parent, met: boolean)
		local icon = Kit.new("Frame", {
			Name = "Check",
			Position = UDim2.fromOffset(0, 1),
			Size = UDim2.fromOffset(24, 24),
			BackgroundColor3 = if met then C.success else C.panelDark,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = if met then nil else { color = C.stroke, thickness = 2 },
		}, parent)
		if met then
			-- STUDIO-TEST: Haken aus zwei gedrehten Balken – sitzt er mittig?
			Kit.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(8, 14),
				Size = UDim2.fromOffset(8, 3),
				Rotation = 45,
				BackgroundColor3 = C.textDark,
				BackgroundTransparency = 0,
			}, icon)
			Kit.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(14, 11.5),
				Size = UDim2.fromOffset(14, 3),
				Rotation = -48,
				BackgroundColor3 = C.textDark,
				BackgroundTransparency = 0,
			}, icon)
		end
		return icon
	end

	local function conditionRow(parent, cond, order: number)
		local met = cond.met == true
		local row = Kit.new("Frame", {
			Name = "Condition_" .. tostring(cond.id),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			list = { dir = "V", gap = 4 },
		}, parent)
		local top = Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1 }, row)
		checkIcon(top, met)
		Kit.new("TextLabel", {
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(0.55, -32, 1, 0),
			Text = textOr(cond.label, tostring(cond.id)),
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body - 1,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, top)
		-- mega fast-paced 08.12.2026: Deckel-Text ist länger ("… Glück (aus Siegen und Zügen)"): verkleinert sich statt
		-- abgeschnitten zu werden.
		local value = Kit.new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.45, 0, 1, 0),
			Text = textOr(cond.text, ""),
			TextSize = Theme.textSize.small + 1,
			TextScaled = true,
			TextColor3 = if met then C.success else C.textDim,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, top)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small + 1, MinTextSize = 9 }, value)
		Kit.progress({
			parent = row,
			height = 12,
			layoutOrder = 2,
			value = math.clamp(tonumber(cond.progress) or (if met then 1 else 0), 0, 1),
			color = if met then C.success else C.info,
		})
		return row
	end

	--- Etappen-Liste vom Server (state.worlds, 12 Etappen) oder Ersatz aus Config/Worlds mit den Spieler-Attributen
	--- (alter Server). Einträge: { id, name, world, stage, order, threshold, unlocked, lockedText }.
	local function stageEntries(state): { any }
		local list = {}
		if type(state.worlds) == "table" then
			for _, entry in state.worlds do
				if type(entry) == "table" and type(entry.id) == "string" then
					table.insert(list, entry)
				end
			end
		end
		if #list > 0 then
			return list
		end
		local raw = localPlayer:GetAttribute("WorldsUnlocked")
		local unlocked = if type(raw) == "string" then Worlds.decode(raw) else nil
		local rebirths = tonumber(state.count) or 0
		for index, id in Worlds.stageOrder do
			local def = Worlds.getStage(id)
			table.insert(list, {
				id = id,
				name = Worlds.stageName(id),
				world = if def then def.world else id,
				stage = if def then def.stage else 1,
				order = index,
				threshold = Worlds.getThreshold(id, rebirths),
				unlocked = Worlds.isUnlocked(unlocked, id),
				lockedText = Worlds.lockedText(id, rebirths),
			})
		end
		return list
	end

	--- Ein Etappen-Feld (I, II, III) mit "Offen" bzw. "Ab X Glück".
	local function stageCell(parent, entry, order: number, isNext: boolean, rebirths: number)
		local unlocked = entry.unlocked == true
		local stageNumber = math.clamp(math.floor(tonumber(entry.stage) or 1), 1, 3)
		local roman = Worlds.romanNumerals[stageNumber] or tostring(stageNumber)
		local name = textOr(entry.name, Worlds.stageName(tostring(entry.id)))
		local locked = textOr(entry.lockedText, Worlds.lockedText(tostring(entry.id), rebirths))
		local cell = Kit.new("Frame", {
			Name = "Stage_" .. tostring(entry.id),
			Size = UDim2.new(1 / 3, -SETTINGS.stageGap * 2 / 3, 1, 0),
			LayoutOrder = order,
			BackgroundColor3 = if unlocked then SETTINGS.colors.stageOpenBg else SETTINGS.colors.stageLockedBg,
			BackgroundTransparency = 0,
			corner = Theme.corner.s,
			stroke = if isNext
				then { color = C.luck, thickness = 2 }
				elseif unlocked then { color = C.success, thickness = 1.5 }
				else { color = C.stroke, thickness = 1.5 },
		}, parent)
		Kit.new("TextLabel", {
			Name = "Roman",
			Position = UDim2.fromOffset(0, 2),
			Size = UDim2.new(1, 0, 0, 18),
			Text = roman,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body - 1,
			TextColor3 = if unlocked then C.text else C.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, cell)
		local status = Kit.new("TextLabel", {
			Name = "Status",
			Position = UDim2.fromOffset(3, 20),
			Size = UDim2.new(1, -6, 1, -22),
			Text = if unlocked then "Offen" else locked,
			Font = if isNext then Theme.font.bold else Theme.font.regular,
			TextSize = Theme.textSize.tiny + 1,
			TextScaled = true,
			TextColor3 = if unlocked then C.text elseif isNext then C.luck else C.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, cell)
		Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.tiny + 1, MinTextSize = 8 }, status)
		Kit.tooltip(cell, if unlocked then `{name}: offen` else `{name}: {locked}`)
		return cell
	end

	--- Eine Welt-Zeile: Name links, rechts die 3 Etappen-Felder.
	local function worldRow(parent, worldId: string, entries: { any }, order: number, nextId: string?, rebirths: number)
		local anyOpen = false
		for _, entry in entries do
			if entry.unlocked == true then
				anyOpen = true
				break
			end
		end
		local row = Kit.new("Frame", {
			Name = "World_" .. worldId,
			Size = UDim2.new(1, 0, 0, SETTINGS.stageRowHeight),
			LayoutOrder = order,
		}, parent)
		Kit.new("TextLabel", {
			Size = UDim2.new(0, SETTINGS.worldNameWidth - 6, 1, 0),
			Text = worldId,
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body - 1,
			TextColor3 = if anyOpen then C.text else C.textDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local cells = Kit.new("Frame", {
			Name = "Stages",
			Position = UDim2.fromOffset(SETTINGS.worldNameWidth, 0),
			Size = UDim2.new(1, -SETTINGS.worldNameWidth, 1, 0),
			list = { dir = "H", gap = SETTINGS.stageGap },
		}, row)
		for index, entry in entries do
			stageCell(cells, entry, index, entry.id == nextId, rebirths)
		end
		return row
	end

	---------------------------------------------------------------------------
	-- Knopf und Status unten
	---------------------------------------------------------------------------
	local function updateBar()
		if rebirthButton == nil then
			return
		end
		local state = getState()
		local can = state ~= nil and state.enabled ~= false and state.canRebirth == true
		Kit.setButton(rebirthButton, {
			text = if busy then "…" else buttonLabel(state),
			enabled = can and not busy,
		})
		if statusLabel == nil then
			return
		end
		if state == nil then
			statusLabel.Text = if loadFailed then "Rebirth ist gerade nicht verfügbar." else "Lade ..."
			statusLabel.TextColor3 = C.textDim
		elseif state.enabled == false then
			statusLabel.Text = Rebirth.messages.disabled
			statusLabel.TextColor3 = C.textDim
		elseif state.loaded == false then
			statusLabel.Text = Rebirth.messages.notLoaded
			statusLabel.TextColor3 = C.textDim
		elseif (tonumber(state.count) or 0) >= (tonumber(state.maxCount) or Rebirth.maxCount) then
			statusLabel.Text = Rebirth.messages.maxReached
			statusLabel.TextColor3 = C.warning
		elseif type(state.blockedText) == "string" and state.blockedText ~= "" then
			statusLabel.Text = state.blockedText
			statusLabel.TextColor3 = C.warning
		elseif state.canRebirth == true then
			-- mega fast-paced 08.12.2026: ein Druck, kein zweiter Dialog – die Warnung steht direkt neben dem Knopf.
			statusLabel.Text = Rebirth.texts.confirmWarning
			statusLabel.TextColor3 = SETTINGS.colors.loseText
		else
			statusLabel.Text = "Erfülle alle drei Bedingungen für den Rebirth."
			statusLabel.TextColor3 = C.textDim
		end
	end

	local function setBusy(on: boolean)
		busy = on
		busyToken += 1
		local mine = busyToken
		if on then
			task.delay(SETTINGS.busyTimeoutSeconds, function()
				if mine == busyToken and busy then
					busy = false
					updateBar()
				end
			end)
		end
		updateBar()
	end

	---------------------------------------------------------------------------
	-- Rebirth auslösen (ein Druck, mega fast-paced 08.12.2026)
	---------------------------------------------------------------------------
	--- Ruft Rebirth.Request. Der Knopf bleibt bis zur Antwort gesperrt (der Server schützt zusätzlich mit Sperre,
	--- Mindestabstand und Rate-Limit). Antwort: { ok = true, count, giftsReturned } oder { ok = false, code, message }.
	local function startRebirth()
		if busy then
			return
		end
		local state = getState()
		if state == nil or state.canRebirth ~= true then
			return
		end
		clearError()
		setBusy(true)
		task.spawn(function()
			local ok, result = Remotes.invoke("Rebirth", "Request")
			setBusy(false)
			if ok and type(result) == "table" and result.ok == true then
				clearError()
				-- Effekt und Sound kommen mit Rebirth.Done (MenuController/RebirthFx.luau).
				task.delay(0.5, function()
					State.refreshRebirth()
				end)
				return
			end
			if not ok then
				-- Keine Antwort: der Rebirth kann trotzdem passiert sein. Nicht automatisch wiederholen.
				local text = "Keine Antwort vom Server. Prüf deinen Stand, bevor du es nochmal versuchst."
				showError(text)
				Kit.toast(text, "warning", 6)
				playSound("error")
				task.spawn(State.refreshRebirth)
				return
			end
			local code = if type(result) == "table" then result.code else nil
			local text = Util.messageOf(result, Rebirth.messages[tostring(code)] or Rebirth.messages.failed)
			showError(text)
			Kit.toast(text, "warning", 5)
			playSound("error")
			task.spawn(State.refreshRebirth)
		end)
	end

	---------------------------------------------------------------------------
	-- Rendern
	---------------------------------------------------------------------------
	local function renderLoading(text: string)
		Kit.label({
			parent = scroll,
			text = text,
			textSize = Theme.textSize.body,
			color = C.textDim,
			align = "Center",
			layoutOrder = 1,
		})
	end

	local function render()
		if scroll == nil then
			return
		end
		local oldPosition = scroll.CanvasPosition
		Kit.clear(scroll)
		updateBar()
		local state = getState()
		if state == nil then
			renderLoading(if loadFailed then "Rebirth ist gerade nicht verfügbar. Versuch es später nochmal." else "Rebirth wird geladen ...")
			return
		end
		if state.enabled == false then
			renderLoading(Rebirth.messages.disabled)
			return
		end
		if state.loaded == false then
			renderLoading(Rebirth.messages.notLoaded)
			return
		end
		local compact = Kit.isCompact()
		local count = tonumber(state.count) or 0

		-- 1. Übersicht
		local summary = panel(scroll, 1, { name = "Summary", color = C.panelDark, stroke = C.accent, gap = 6 })
		Kit.label({
			parent = summary,
			text = `Rebirths: {Kit.fmt.int(count)}   ·   {Rebirth.texts.factorName} {textOr(state.factorText, Luck.formatMultiplier(Rebirth.getLuckFactor(count)))}`,
			textSize = Theme.textSize.header,
			bold = true,
			color = C.accent,
			layoutOrder = 1,
		})
		line(summary, Rebirth.texts.subtitle, 2, C.textDim)
		-- mega fast-paced 08.12.2026: der Faktor wirkt im Produkt auf das ganze Glück (Rebirth.texts.gains).
		line(
			summary,
			`Nach dem Rebirth: Faktor {textOr(state.nextFactorText, "?")} auf dein ganzes Glück, Glück-Deckel {textOr(state.nextCapText, "?")}.`,
			3,
			C.success
		)
		local earned = tonumber(state.earned) or 0
		local cap = tonumber(state.cap) or 0
		-- mega fast-paced 08.12.2026: erspieltes Glück aus Siegen UND Zügen (vorher nur "Glücks-Siege").
		Kit.progress({
			parent = summary,
			layoutOrder = 4,
			height = 22,
			value = if cap > 0 then earned / cap else 0,
			color = C.luck,
			text = `Erspieltes Glück {textOr(state.earnedText, Kit.fmt.int(earned))} / {textOr(state.capText, Kit.fmt.int(cap))} (aus Siegen und Zügen)`,
		})
		local wins = tonumber(state.luckWins) or 0
		local draws = tonumber(state.luckDraws) or 0
		local perWin = tonumber(state.luckPerWin) or Luck.luckPerWin
		local perDraw = tonumber(state.luckPerDraw) or Luck.luckPerDraw
		line(
			summary,
			`In diesem Durchgang: {plural(wins, "Sieg", "Siege")} (je +{Kit.fmt.int(perWin)} Glück) und {plural(draws, "Zug", "Züge")} (je +{Kit.fmt.int(perDraw)} Glück).`,
			5,
			C.textDim,
			false,
			Theme.textSize.small + 1
		)

		-- 2. Zwei Spalten (Handy: untereinander)
		local columns = Kit.new("Frame", {
			Name = "Columns",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			list = { dir = if compact then "V" else "H", gap = SETTINGS.columnGap },
		}, scroll)
		local columnSize = if compact then UDim2.new(1, 0, 0, 0) else UDim2.new(0.5, -SETTINGS.columnGap / 2, 0, 0)
		local left = Kit.new("Frame", {
			Name = "Left",
			Size = columnSize,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = if compact then 2 else 1,
			list = { dir = "V", gap = 10 },
		}, columns)
		local right = Kit.new("Frame", {
			Name = "Right",
			Size = columnSize,
			AutomaticSize = Enum.AutomaticSize.Y,
			-- Handy: erst lesen, was verloren geht, dann die Bedingungen
			LayoutOrder = if compact then 1 else 2,
			list = { dir = "V", gap = 10 },
		}, columns)

		-- Links: Bedingungen
		local conditions = panel(left, 1, { name = "Conditions", gap = 8 })
		title(conditions, "Bedingungen", 1)
		local list = if type(state.conditions) == "table" then state.conditions else {}
		for index, cond in list do
			if type(cond) == "table" then
				conditionRow(conditions, cond, index + 1)
			end
		end
		line(
			conditions,
			`Du hast {textOr(state.currencyText, "?")} {textOr(state.currencyName, "Fossilien")}. Preis: {textOr(state.priceText, Kit.fmt.int(tonumber(state.price) or 0))}.`,
			50,
			C.currency,
			false,
			Theme.textSize.small + 1
		)
		-- Shop-Ausbau 08.12.2026: Hinweis zum Preis (Rebirth −50 % / Rebirth-Skip), klein. Fehlt er: nichts.
		if type(state.priceNote) == "string" and state.priceNote ~= "" then
			line(conditions, state.priceNote, 51, C.success, false, Theme.textSize.tiny + 1)
		end

		-- Links: Welten (mega fast-paced 08.12.2026: 4 Welten × 3 Etappen)
		local worlds = panel(left, 2, { name = "Worlds", gap = 4 })
		title(worlds, "Welten und Etappen", 1)
		local luckLine = line(
			worlds,
			`{Worlds.texts.luckName}: {textOr(state.worldLuckText, Kit.fmt.int(tonumber(state.worldLuck) or 0))}`,
			2,
			C.luck,
			true
		)
		Kit.tooltip(luckLine, Worlds.texts.luckHint)
		local byWorld: { [string]: { any } } = {}
		for _, entry in stageEntries(state) do
			local worldId = if type(entry.world) == "string" then entry.world else Worlds.worldOf(tostring(entry.id))
			local group = byWorld[worldId]
			if group == nil then
				group = {}
				byWorld[worldId] = group
			end
			table.insert(group, entry)
		end
		local nextId = if type(state.nextWorld) == "string" then state.nextWorld else nil
		for index, worldId in Worlds.order do
			local group = byWorld[worldId]
			if group then
				table.sort(group, function(a, b)
					return (tonumber(a.stage) or 0) < (tonumber(b.stage) or 0)
				end)
				worldRow(worlds, worldId, group, index + 2, nextId, count)
			end
		end
		line(worlds, textOr(state.nextWorldText, Worlds.texts.allOpen), 40, C.textDim, false, Theme.textSize.small + 1)
		line(worlds, Worlds.texts.luckHint, 41, C.textDim, false, Theme.textSize.tiny + 1)

		-- Rechts: Verlust (ROT)
		local lose = panel(right, 1, { name = "Loses", color = SETTINGS.colors.loseBg, stroke = C.danger, strokeThickness = 2.5, gap = 5 })
		title(lose, "Das verlierst du", 1, C.danger)
		-- mega fast-paced 08.12.2026: kein zweiter Dialog mehr, darum die Warnung hier gross.
		line(lose, Rebirth.texts.confirmWarning, 2, SETTINGS.colors.loseText, true)
		local dinoCount = tonumber(state.dinoCount)
		if dinoCount ~= nil then
			line(
				lose,
				`{Kit.fmt.int(dinoCount)} {if dinoCount == 1 then "Dino geht" else "Dinos gehen"} verloren.`,
				3,
				SETTINGS.colors.loseText,
				true,
				Theme.textSize.large
			)
		end
		for index, text in listOf(state.loses, Rebirth.texts.loses) do
			line(lose, `– {text}`, index + 3, SETTINGS.colors.loseText)
		end

		-- Briefkasten und Gratis-Dinos (giftHint, mega fast-paced 08.12.2026)
		local mailbox = tonumber(state.mailboxDinos) or 0
		local giftHint = if type(state.giftHint) == "string" and state.giftHint ~= "" then state.giftHint else nil
		if mailbox > 0 or giftHint ~= nil then
			local mail = panel(right, 2, { name = "Mailbox", color = SETTINGS.colors.mailBg, stroke = C.info, gap = 4 })
			if mailbox > 0 then
				line(mail, `Im Briefkasten: {Kit.fmt.int(mailbox)} {if mailbox == 1 then "Dino" else "Dinos"}`, 1, C.text, true)
				line(mail, Rebirth.texts.mailboxHint, 2, C.textDim, false, Theme.textSize.small + 1)
			end
			if giftHint ~= nil then
				line(mail, giftHint, 3, C.info:Lerp(C.text, 0.4), true, Theme.textSize.small + 1)
			end
		end

		-- Was bleibt
		local keep = panel(right, 3, { name = "Keeps", color = SETTINGS.colors.keepBg, gap = 4 })
		title(keep, "Das bleibt", 1)
		for index, text in listOf(state.keeps, Rebirth.texts.keeps) do
			line(keep, `· {text}`, index + 1, C.text, false, Theme.textSize.small + 1)
		end

		-- Was man bekommt
		local gain = panel(right, 4, { name = "Gains", color = SETTINGS.colors.gainBg, stroke = C.success, gap = 4 })
		title(gain, "Das bekommst du", 1, C.success)
		for index, text in listOf(state.gains, fallbackGains(state)) do
			line(gain, `+ {text}`, index + 1, C.text)
		end

		task.defer(function()
			if scroll and scroll.Parent then
				scroll.CanvasPosition = oldPosition
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local win = Kit.window({
		title = Rebirth.texts.title,
		name = "Rebirth",
		width = SETTINGS.width,
		height = SETTINGS.height,
		onOpen = function()
			playSound("rebirthOpen")
			local ok = State.refreshRebirth()
			if not ok and State.get("rebirth") == nil then
				loadFailed = true
				render()
			end
		end,
	})

	local compact = Kit.isCompact()
	local barHeight = if compact then SETTINGS.barHeightCompact else SETTINGS.barHeight
	scroll = Kit.scrollList({
		parent = win.content,
		name = "Body",
		size = UDim2.new(1, 0, 1, -(barHeight + 8)),
		gap = 10,
		pad = { r = 10, b = 6 },
	})
	local bar = Kit.new("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, barHeight),
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		stroke = { color = C.danger, thickness = 1.5 },
	}, win.content)
	local buttonWidth = if compact then SETTINGS.buttonWidthCompact else SETTINGS.buttonWidth
	statusLabel = Kit.new("TextLabel", {
		Name = "Status",
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -(buttonWidth + 36), 0.5, -2),
		Text = "",
		TextSize = Theme.textSize.small + 1,
		Font = Theme.font.bold,
		TextWrapped = true,
		TextColor3 = C.textDim,
	}, bar)
	Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small + 1, MinTextSize = 9 }, statusLabel)
	statusLabel.TextScaled = true
	errorLabel = Kit.new("TextLabel", {
		Name = "Error",
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.new(1, -(buttonWidth + 36), 0.5, -4),
		Text = "",
		TextSize = Theme.textSize.small + 1,
		Font = Theme.font.bold,
		TextWrapped = true,
		TextColor3 = C.danger,
		Visible = false,
	}, bar)
	Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.small + 1, MinTextSize = 9 }, errorLabel)
	errorLabel.TextScaled = true
	rebirthButton = Kit.button({
		parent = bar,
		name = "RebirthButton",
		text = Rebirth.texts.buttonLabel,
		style = "danger",
		width = buttonWidth,
		height = barHeight - 14,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -8, 0.5, 0),
		textSize = if compact then Theme.textSize.body else Theme.textSize.large,
		enabled = false,
		onClick = startRebirth,
	})

	State.on("rebirth", function()
		loadFailed = false
		if win.isOpen() then
			render()
		else
			updateBar()
		end
	end)

	handle.open = function()
		win.open()
		render()
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
