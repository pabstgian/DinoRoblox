--!nonstrict
--[[
	Windows/Rebirth.luau – Rebirth-Fenster (Rebirth- und Welten-System, 07.12.2026).

	Zeigt:
	  - Stufe, Rebirth-Faktor jetzt und danach, erspieltes Glück bis zum Deckel (Balken)
	  - die drei Bedingungen (Welt offen, Glück-Deckel, Preis) mit Balken und Haken
	  - Welten-Liste mit Schwelle und offen/gesperrt, Welten-Glück, nächste Welt
	  - ROT: was verloren geht (loses) und wie viele Dinos; was bleibt (keeps); was man bekommt (gains);
	    Briefkasten-Hinweis, wenn Dinos im Briefkasten liegen
	  - grosser Knopf "Rebirth" -> Rebirth.Prepare -> rote Bestätigung mit HALTEN (Rebirth.confirm.holdSeconds,
	    0 = zweiter Klick) -> Rebirth.Confirm(token). Doppelklick-Schutz, abgelaufenes Token -> neu Prepare.

	Remotes (System "Rebirth", Vertrag mit dem RebirthService): GetState, State (über MenuController/State,
	Schlüssel "rebirth"), Prepare, Confirm. Rebirth.Done und Rebirth.WorldUnlocked hört der MenuController global
	(Effekte in MenuController/RebirthFx.luau). Der SERVER prüft alles; das Fenster zeigt nur an.
	Öffnen: ctx.open("Rebirth") (Menü-Knopf "Rebirth", HUD-Anzeige "Rebirth N · ×F").
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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
	buttonWidth = 230,
	buttonWidthCompact = 170,
	dialogWidth = 540,
	holdButtonHeight = 66,
	--- Ein Token gilt im Client als abgelaufen, wenn weniger als so viele Sekunden übrig sind (dann neu Prepare).
	tokenSafetySeconds = 2,
	--- Fehlermeldung im Fenster so lange zeigen (Sekunden).
	errorSeconds = 8,
	--- Halten: so schnell läuft der Balken beim Loslassen zurück (Anteil pro Sekunde).
	holdDrainPerSecond = 2.5,
	--- Tasten, die wie Halten wirken (Tastatur / Controller).
	holdKeys = { Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
	--- Schutz, falls der Server nie antwortet: danach darf wieder geklickt werden (Sekunden).
	-- STUDIO-TEST: Server antwortet normalerweise sofort; 20 s nur als Notausgang.
	busyTimeoutSeconds = 20,
	colors = {
		loseBg = Color3.fromRGB(62, 20, 26),
		loseText = Color3.fromRGB(255, 150, 150),
		gainBg = Color3.fromRGB(24, 52, 36),
		keepBg = Color3.fromRGB(30, 38, 56),
		mailBg = Color3.fromRGB(28, 44, 70),
		holdFill = Color3.fromRGB(255, 96, 64),
		holdBg = Color3.fromRGB(120, 28, 32),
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
	local dialog = nil -- offener Bestätigungsdialog (Tabelle) oder nil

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

	local function stopSound(sound: Sound?)
		if sound ~= nil and sound.Parent ~= nil then
			pcall(function()
				sound:Stop()
				sound:Destroy()
			end)
		end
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
		Kit.new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.45, 0, 1, 0),
			Text = textOr(cond.text, ""),
			TextSize = Theme.textSize.small + 1,
			TextColor3 = if met then C.success else C.textDim,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, top)
		Kit.progress({
			parent = row,
			height = 12,
			layoutOrder = 2,
			value = math.clamp(tonumber(cond.progress) or (if met then 1 else 0), 0, 1),
			color = if met then C.success else C.info,
		})
		return row
	end

	local function worldRow(parent, world, order: number)
		local row = Kit.new("Frame", {
			Name = "World_" .. tostring(world.id),
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = order,
		}, parent)
		local unlocked = world.unlocked == true
		Kit.new("TextLabel", {
			Size = UDim2.new(0.5, 0, 1, 0),
			Text = textOr(world.name, tostring(world.id)),
			Font = Theme.font.bold,
			TextSize = Theme.textSize.body - 1,
			TextColor3 = if unlocked then C.text else C.textDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local threshold = textOr(world.thresholdText, Luck.formatInteger(tonumber(world.threshold) or 0))
		Kit.new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -96, 0, 0),
			Size = UDim2.new(0.5, -100, 1, 0),
			Text = if (tonumber(world.threshold) or 0) > 0 then `ab {threshold} Glück` else "Startwelt",
			TextSize = Theme.textSize.small + 1,
			TextColor3 = C.textDim,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
		local badge = Kit.new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(88, 22),
			BackgroundColor3 = if unlocked then C.success else C.panelLight,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
		}, row)
		Kit.new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			Text = if unlocked then "Offen" else "Gesperrt",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.tiny + 1,
			TextColor3 = if unlocked then C.textDark else C.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, badge)
		if not unlocked then
			Kit.tooltip(row, textOr(world.lockedText, Worlds.lockedText(tostring(world.id))))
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
			text = if busy then "…" else Rebirth.texts.buttonLabel,
			enabled = can and not busy and dialog == nil,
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
			statusLabel.Text = "Alle Bedingungen erfüllt. Lies genau, was du verlierst."
			statusLabel.TextColor3 = C.success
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
	-- Bestätigung (rot, Halten oder zweiter Klick)
	---------------------------------------------------------------------------
	local function closeDialog()
		local d = dialog
		if d == nil then
			return
		end
		dialog = nil
		for _, connection in d.connections do
			connection:Disconnect()
		end
		stopSound(d.chargeSound)
		if d.dim and d.dim.Parent then
			d.dim:Destroy()
		end
		updateBar()
	end

	local function openDialog(prepared)
		closeDialog()
		local state = getState() or {}
		local holdSeconds = tonumber(state.holdSeconds) or tonumber(Rebirth.confirm.holdSeconds) or 0
		local d = {
			token = prepared.token,
			expiresAt = os.clock() + (tonumber(prepared.expiresIn) or Rebirth.confirm.tokenSeconds),
			holding = false,
			holdKey = nil,
			progress = 0,
			confirming = false,
			connections = {},
			chargeSound = nil,
		}
		dialog = d

		local layer = Kit.getLayer("overlay")
		local dim = Kit.new("TextButton", {
			Name = "RebirthConfirmDim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.overlay,
			BackgroundTransparency = 0.3,
			Text = "",
			AutoButtonColor = false,
			Active = true,
		}, layer)
		dim:SetAttribute("AutoClickSound", false)
		d.dim = dim
		local frame = Kit.new("Frame", {
			Name = "RebirthConfirm",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.94, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = C.window,
			BackgroundTransparency = 0,
			Active = true,
			corner = Theme.corner.l,
			stroke = { color = C.danger, thickness = 3 },
			pad = Theme.spacing.l,
			list = { dir = "V", gap = Theme.spacing.s },
		}, dim)
		Kit.new("UISizeConstraint", { MaxSize = Vector2.new(SETTINGS.dialogWidth, 4000) }, frame)

		local nextCount = (tonumber(state.count) or 0) + 1
		Kit.label({
			parent = frame,
			text = `Rebirth {nextCount} starten?`,
			textSize = Theme.textSize.header,
			bold = true,
			color = C.danger,
			layoutOrder = 1,
		})
		Kit.label({
			parent = frame,
			text = Rebirth.texts.confirmWarning,
			textSize = Theme.textSize.large,
			bold = true,
			color = SETTINGS.colors.loseText,
			layoutOrder = 2,
		})
		local dinoCount = tonumber(state.dinoCount)
		if dinoCount ~= nil then
			Kit.label({
				parent = frame,
				text = `Du verlierst {Kit.fmt.int(dinoCount)} {if dinoCount == 1 then "Dino" else "Dinos"}.`,
				textSize = Theme.textSize.body,
				bold = true,
				color = SETTINGS.colors.loseText,
				layoutOrder = 3,
			})
		end
		if (tonumber(state.mailboxDinos) or 0) > 0 then
			Kit.label({
				parent = frame,
				text = Rebirth.texts.mailboxHint,
				textSize = Theme.textSize.small + 1,
				color = C.info:Lerp(C.text, 0.4),
				layoutOrder = 4,
			})
		end
		local gainsText = `Danach: Rebirth-Faktor {textOr(state.nextFactorText, "?")}, Glück-Deckel {textOr(state.nextCapText, "?")}.`
		Kit.label({ parent = frame, text = gainsText, textSize = Theme.textSize.small + 1, color = C.success, layoutOrder = 5 })
		-- Shop-Ausbau 08.12.2026: priceNote (z. B. "Rebirth −50 % aktiv") als zweite Zeile unter dem Preis
		local priceNote = if type(state.priceNote) == "string" and state.priceNote ~= "" then state.priceNote else nil
		if type(state.priceText) == "string" then
			Kit.label({
				parent = frame,
				text = `Preis: {state.priceText} {textOr(state.currencyName, "Fossilien")}`
					.. (if priceNote then `\n{priceNote}` else ""),
				textSize = Theme.textSize.small + 1,
				color = C.currency,
				layoutOrder = 6,
			})
		elseif priceNote then
			Kit.label({
				parent = frame,
				text = priceNote,
				textSize = Theme.textSize.small,
				color = C.currency,
				layoutOrder = 6,
			})
		end
		local message = Kit.label({
			parent = frame,
			text = "",
			textSize = Theme.textSize.small + 1,
			bold = true,
			color = C.warning,
			layoutOrder = 7,
		})
		message.Visible = false

		-- Halte-Knopf (oder zweiter Klick)
		local clickMode = holdSeconds <= 0
		local idleText = if clickMode then Rebirth.texts.confirmClickLabel else Rebirth.texts.confirmLabel
		local holdButton = Kit.new("TextButton", {
			Name = "Hold",
			Size = UDim2.new(1, 0, 0, SETTINGS.holdButtonHeight),
			LayoutOrder = 8,
			BackgroundColor3 = SETTINGS.colors.holdBg,
			BackgroundTransparency = 0,
			Text = "",
			AutoButtonColor = false,
			ClipsDescendants = true,
			Selectable = true,
			corner = Theme.corner.m,
			stroke = { color = C.danger, thickness = 2 },
		}, frame)
		holdButton:SetAttribute("AutoClickSound", false)
		local fill = Kit.new("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = SETTINGS.colors.holdFill,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
		}, holdButton)
		local holdLabel = Kit.new("TextLabel", {
			Name = "Text",
			Size = UDim2.fromScale(1, 1),
			Text = idleText,
			Font = Theme.font.black,
			TextSize = Theme.textSize.large,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		}, holdButton)
		d.holdButton = holdButton

		local cancelButton = Kit.button({
			parent = frame,
			text = "Abbrechen",
			style = "secondary",
			size = UDim2.new(1, 0, 0, Theme.sizes.buttonHeight),
			layoutOrder = 9,
			onClick = function()
				if d.confirming then
					return
				end
				closeDialog()
			end,
		})

		local function setMessage(text: string?)
			if text == nil or text == "" then
				message.Visible = false
			else
				message.Text = text
				message.Visible = true
			end
		end

		local function resetHold()
			d.holding = false
			d.holdKey = nil
			d.progress = 0
			stopSound(d.chargeSound)
			d.chargeSound = nil
			fill.Size = UDim2.fromScale(0, 1)
			holdLabel.Text = idleText
			Kit.setButton(cancelButton, { enabled = true })
		end

		--- Bestätigen: Token prüfen (abgelaufen -> neu Prepare), dann Confirm.
		local function confirm()
			if d.confirming or dialog ~= d then
				return
			end
			d.confirming = true
			d.holding = false
			stopSound(d.chargeSound)
			d.chargeSound = nil
			holdLabel.Text = "…"
			setMessage(nil)
			Kit.setButton(cancelButton, { enabled = false })
			setBusy(true)
			task.spawn(function()
				if os.clock() > d.expiresAt - SETTINGS.tokenSafetySeconds then
					local okPrepare, prepared2 = Remotes.invoke("Rebirth", "Prepare")
					if dialog ~= d then
						setBusy(false)
						return
					end
					if not okPrepare or type(prepared2) ~= "table" or prepared2.ok ~= true or type(prepared2.token) ~= "string" then
						setBusy(false)
						d.confirming = false
						resetHold()
						setMessage(Util.messageOf(prepared2, Rebirth.messages.failed))
						playSound("error")
						return
					end
					d.token = prepared2.token
					d.expiresAt = os.clock() + (tonumber(prepared2.expiresIn) or Rebirth.confirm.tokenSeconds)
				end
				local ok, result = Remotes.invoke("Rebirth", "Confirm", d.token)
				setBusy(false)
				if ok and type(result) == "table" and result.ok == true then
					closeDialog()
					clearError()
					-- Effekt und Sound kommen mit Rebirth.Done (MenuController/RebirthFx.luau).
					task.delay(0.5, function()
						State.refreshRebirth()
					end)
					return
				end
				local code = if type(result) == "table" then result.code else nil
				if not ok then
					-- Keine Antwort: der Rebirth kann trotzdem passiert sein. Nicht automatisch wiederholen.
					closeDialog()
					local text = "Keine Antwort vom Server. Prüf deinen Stand, bevor du es nochmal versuchst."
					showError(text)
					Kit.toast(text, "warning", 6)
					playSound("error")
					task.spawn(State.refreshRebirth)
					return
				end
				local text = Util.messageOf(result, Rebirth.messages[tostring(code)] or Rebirth.messages.failed)
				if code == "tokenExpired" or code == "tokenInvalid" then
					-- Neues Token beim nächsten Halten holen
					d.expiresAt = 0
					d.confirming = false
					if dialog == d then
						resetHold()
						setMessage(text)
					end
					playSound("error")
					return
				end
				closeDialog()
				showError(text)
				Kit.toast(text, "warning", 5)
				playSound("error")
				task.spawn(State.refreshRebirth)
			end)
		end

		local function beginHold(key: any)
			if d.confirming or dialog ~= d or d.holding then
				return
			end
			d.holding = true
			d.holdKey = key
			setMessage(nil)
			stopSound(d.chargeSound)
			d.chargeSound = playSound("rebirthCharge")
		end

		local function endHold(key: any)
			if not d.holding or (key ~= nil and d.holdKey ~= key) then
				return
			end
			d.holding = false
			d.holdKey = nil
			stopSound(d.chargeSound)
			d.chargeSound = nil
		end

		if clickMode then
			table.insert(d.connections, holdButton.Activated:Connect(function()
				confirm()
			end))
		else
			table.insert(d.connections, holdButton.InputBegan:Connect(function(input: InputObject)
				local t = input.UserInputType
				if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
					beginHold(t)
				end
			end))
			-- Loslassen auch ausserhalb des Knopfs erkennen
			table.insert(d.connections, UserInputService.InputEnded:Connect(function(input: InputObject)
				local t = input.UserInputType
				if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
					endHold(t)
				elseif t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 7) == "Gamepad" then
					endHold(input.KeyCode)
				end
			end))
			-- Tastatur / Controller: Enter, Leertaste oder A halten
			-- STUDIO-TEST: Controller A bei ausgewähltem Halte-Knopf (GuiService) löst nichts doppelt aus?
			table.insert(d.connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
				if UserInputService:GetFocusedTextBox() ~= nil then
					return
				end
				if table.find(SETTINGS.holdKeys, input.KeyCode) ~= nil then
					if processed and input.KeyCode ~= Enum.KeyCode.ButtonA then
						return
					end
					beginHold(input.KeyCode)
				end
			end))
			table.insert(d.connections, RunService.RenderStepped:Connect(function(dt: number)
				if dialog ~= d or d.confirming then
					return
				end
				if d.holding then
					d.progress = math.min(1, d.progress + dt / holdSeconds)
					local remaining = math.max(0, holdSeconds * (1 - d.progress))
					holdLabel.Text = (string.gsub(string.format("Halten … %.1f s", remaining), "%.", ",", 1))
					if d.progress >= 1 then
						fill.Size = UDim2.fromScale(1, 1)
						confirm()
						return
					end
				elseif d.progress > 0 then
					d.progress = math.max(0, d.progress - dt * SETTINGS.holdDrainPerSecond)
					if d.progress <= 0 then
						holdLabel.Text = idleText
					end
				end
				fill.Size = UDim2.fromScale(d.progress, 1)
			end))
		end

		-- Kampf beginnt: Dialog zu (nicht, während der Server antwortet). Fenster zu: siehe onClose.
		table.insert(d.connections, localPlayer:GetAttributeChangedSignal("InBattle"):Connect(function()
			if localPlayer:GetAttribute("InBattle") == true and not d.confirming then
				closeDialog()
			end
		end))

		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = holdButton
		end
		updateBar()
	end

	local function startRebirth()
		if busy or dialog ~= nil then
			return
		end
		local state = getState()
		if state == nil or state.canRebirth ~= true then
			return
		end
		clearError()
		setBusy(true)
		task.spawn(function()
			local ok, prepared = Remotes.invoke("Rebirth", "Prepare")
			setBusy(false)
			if not handle.isOpen() then
				return
			end
			if ok and type(prepared) == "table" and prepared.ok == true and type(prepared.token) == "string" then
				openDialog(prepared)
				return
			end
			local code = if type(prepared) == "table" then prepared.code else nil
			local text = if ok
				then Util.messageOf(prepared, Rebirth.messages[tostring(code)] or Rebirth.messages.failed)
				else "Rebirth ist gerade nicht verfügbar. Versuch es gleich nochmal."
			showError(text)
			Kit.toast(text, "warning")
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
		line(
			summary,
			`Nach dem Rebirth: Faktor {textOr(state.nextFactorText, "?")} auf Glück aus Siegen und Begleitern, Glück-Deckel {textOr(state.nextCapText, "?")}.`,
			3,
			C.success
		)
		local earned = tonumber(state.earned) or 0
		local cap = tonumber(state.cap) or 0
		Kit.progress({
			parent = summary,
			layoutOrder = 4,
			height = 22,
			value = if cap > 0 then earned / cap else 0,
			color = C.luck,
			text = `Erspieltes Glück {textOr(state.earnedText, Kit.fmt.int(earned))} / {textOr(state.capText, Kit.fmt.int(cap))}   ·   {Kit.fmt.int(tonumber(state.luckWins) or 0)} / {Kit.fmt.int(tonumber(state.winsForCap) or 0)} Glücks-Siege`,
		})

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

		-- Links: Welten
		local worlds = panel(left, 2, { name = "Worlds", gap = 4 })
		title(worlds, "Welten", 1)
		local luckLine = line(
			worlds,
			`{Worlds.texts.luckName}: {textOr(state.worldLuckText, Kit.fmt.int(tonumber(state.worldLuck) or 0))}`,
			2,
			C.luck,
			true
		)
		Kit.tooltip(luckLine, Worlds.texts.luckHint)
		local worldList = if type(state.worlds) == "table" then table.clone(state.worlds) else {}
		table.sort(worldList, function(a, b)
			return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
		end)
		for index, world in worldList do
			if type(world) == "table" then
				worldRow(worlds, world, index + 2)
			end
		end
		line(worlds, textOr(state.nextWorldText, Worlds.texts.allOpen), 40, C.textDim, false, Theme.textSize.small + 1)
		line(worlds, Worlds.texts.luckHint, 41, C.textDim, false, Theme.textSize.tiny + 1)

		-- Rechts: Verlust (ROT)
		local lose = panel(right, 1, { name = "Loses", color = SETTINGS.colors.loseBg, stroke = C.danger, strokeThickness = 2.5, gap = 5 })
		title(lose, "Das verlierst du", 1, C.danger)
		local dinoCount = tonumber(state.dinoCount)
		if dinoCount ~= nil then
			line(
				lose,
				`{Kit.fmt.int(dinoCount)} {if dinoCount == 1 then "Dino geht" else "Dinos gehen"} verloren.`,
				2,
				SETTINGS.colors.loseText,
				true,
				Theme.textSize.large
			)
		end
		for index, text in listOf(state.loses, Rebirth.texts.loses) do
			line(lose, `– {text}`, index + 2, SETTINGS.colors.loseText)
		end

		-- Briefkasten
		local mailbox = tonumber(state.mailboxDinos) or 0
		if mailbox > 0 then
			local mail = panel(right, 2, { name = "Mailbox", color = SETTINGS.colors.mailBg, stroke = C.info, gap = 4 })
			line(mail, `Im Briefkasten: {Kit.fmt.int(mailbox)} {if mailbox == 1 then "Dino" else "Dinos"}`, 1, C.text, true)
			line(mail, Rebirth.texts.mailboxHint, 2, C.textDim, false, Theme.textSize.small + 1)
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
		onClose = function()
			if dialog ~= nil and not dialog.confirming then
				closeDialog()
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
		textSize = Theme.textSize.large,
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
