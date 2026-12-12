--!strict
--[[
	TutorialController – Neuer-Spieler-Weg auf dem Client. Doku: docs/systeme/Tutorial.md.
	Werte und Texte: src/shared/Config/Tutorial.luau (direkt per require).

	ABLAUF (Schritte aus Config.Tutorial.steps)
	  1. Draw    erste Karte am Trias-Portal ziehen (Pfeil zum Portal, Knopf "Portal öffnen")
	  2. Team    Team aus 3 Dinos setzen. Zu wenige Dinos: weiter ziehen (Fortschrittsbalken, Pfeil zum Portal).
	             Sonst Knöpfe "Team öffnen" (MenuController) und "Vorschlag übernehmen" (die 3 stärksten Dinos
	             über Battle.SetTeam; der Server prüft das Team wie immer). Auswahl: UI/TeamSuggest.luau
	             (dieselbe Logik wie der Knopf "Vorschlag" im Team-Fenster)
	  3. Battle  erster Kampf (Pfeil zur Kampf-Arena, Knopf "Kampf öffnen", kurzer Hinweis beim Kampfbeginn)
	  Danach "Geschafft!" und nie wieder: der Server speichert `completed`. "Überspringen" geht jederzeit.
	  Eier statt Packs 09.12.2026: Karten gibt es nur noch aus Eiern (kein Gratis-Ziehen am Portal). Draw und Team
	  zeigen darum auf den Eier-Shop (Zone "Shop" statt "Portal_Trias", Knopf "Eier öffnen" = DrawUIController.open
	  -> Eier-Reiter des Shops für das Zeitalter). Solange Config/Tutorial.luau noch Portal-Texte hat, ersetzt
	  EGG_TEXTS sie hier (nur Texte, die "Portal", "Karte" oder "zieh" enthalten).

	Der Client zeigt nur an. Fortschritt speichert und prüft der TutorialService (Server). Der Client erkennt
	Fortschritt an vorhandenen Remotes und Attributen und meldet ihn mit Tutorial.Advance(step):
	    Draw.Result (erste Karte), Inventory.Update (Anzahl Dinos, inTeam), Battle.Ended (Kampf vorbei),
	    Spieler-Attribut "InBattle", Matchmaking.Status / Battle.QueueState (Suche läuft), Battle.Started.
	Eigene Remotes (System "Tutorial"): GetState, Advance, Skip, State. Keine Remotes auf dem Client angelegt.

	Andere Controller nur verzögert und mit pcall: LobbyController.setGuide (Wegweiser-Pfeil),
	DrawUIController.open/isOpen, MenuController.open/isOpen, BattleUIController.open/isOpen, SoundController.play.
	UI-Bausteine: UI/Kit.luau und UI/Theme.luau (nur benutzt). Eigenes ScreenGui "DinoTutorial"
	(DisplayOrder 15: über den Menüs, unter Zieh- und Kampf-UI). Ist ein Fenster offen, wird die Tafel zu einem
	kleinen, nicht klickbaren Hinweis (Chip); im Kampf ist alles ausgeblendet ausser dem Kampf-Hinweis.

	ÖFFENTLICH (mit Punkt)
	    TutorialController.isActive(): boolean   läuft das Tutorial gerade?
	    TutorialController.getStep(): string?    id des aktuellen Schritts ("Draw", "Team", "Battle") oder nil
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local controllersFolder = script.Parent
local UIFolder = controllersFolder.Parent:WaitForChild("UI")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Tutorial") :: ModuleScript) :: any
local Kit = require(UIFolder:WaitForChild("Kit") :: ModuleScript) :: any
local Theme = require(UIFolder:WaitForChild("Theme") :: ModuleScript) :: any
local TeamSuggest = require(UIFolder:WaitForChild("TeamSuggest") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local SYSTEM = "Tutorial"
--- Shared.Battle.Events.EndReason.Aborted: abgebrochene Kämpfe zählen nicht.
local REASON_ABORTED = "Aborted"
--- Controller mit Vollbild-Fenstern (isOpen): solange eines offen ist, nur der Chip.
local WINDOW_CONTROLLERS = { "MenuController", "DrawUIController", "BattleUIController" }

--- Eier statt Packs 09.12.2026: Ersatz-Texte für die Schritte Draw/Team (siehe Kopf) und Wegweiser-Zone.
local EGG_TEXTS: { [string]: { [string]: string } } = {
	Draw = {
		title = "Dein erstes Ei",
		body = "Willkommen! Folge dem gelben Pfeil zum Eier-Shop und öffne dein erstes Ei.",
		guideLabel = "Hier öffnest du dein erstes Ei!",
		action = "Eier öffnen",
		chip = "Wähle ein Ei und tipp auf «Öffnen»!",
	},
	Team = {
		needMoreOne = "Für ein Team brauchst du 3 Dinos. Öffne noch 1 Ei.",
		needMoreMany = "Für ein Team brauchst du 3 Dinos. Öffne noch %d Eier.",
		guideLabel = "Hier öffnest du weitere Eier!",
		actionDraw = "Eier öffnen",
		chipDraw = "Öffne weitere Eier für dein Team.",
	},
}
local EGG_ZONE = "Shop"

--- Texte eines Schritts; alte Portal-/Zieh-Texte durch EGG_TEXTS ersetzt.
local function stepTexts(step: any): { [string]: any }
	local base = if type(step.text) == "table" then step.text else {}
	local eggTexts = EGG_TEXTS[step.id]
	if eggTexts == nil then
		return base
	end
	local merged = table.clone(base)
	for key, text in eggTexts do
		local old = base[key]
		if type(old) ~= "string" or string.find(old, "Portal") or string.find(old, "Karte") or string.find(string.lower(old), "zieh") then
			merged[key] = text
		end
	end
	return merged
end

--- Wegweiser-Zone: "Portal_<Zeitalter>" gibt es fürs Ziehen nicht mehr -> Eier-Shop.
local function stepZone(step: any): string?
	local zone = step.zone
	if type(zone) == "string" and string.sub(zone, 1, 7) == "Portal_" then
		return EGG_ZONE
	end
	return zone
end

local TutorialController = {}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local started = false
--- Letzter Stand vom Server (Tutorial.State / GetState) oder nil.
local server: any = nil
local dinoCount = 0
local teamCount = 0
local teamSize = 3
--- Letzter Inventar-Schnappschuss (für den Team-Vorschlag).
local lastInventory: any = nil
local drewCard = false
local battleFinished = false
local searching = false
local inBattle = false
local windowOpen = false
local confirmingSkip = false
--- Lokal übersprungen (wartet auf die Bestätigung des Servers).
local dismissed = false
--- Das Tutorial lief beim ersten Stand dieser Sitzung (nur dann gibt es "Geschafft!").
local wasActive = false
local doneVisible = false
local doneShownAt: number? = nil
local suggesting = false
local advanceSentAt: { [number]: number } = {}

local refresh: () -> ()
local runAction: (action: string) -> ()

---------------------------------------------------------------------------
-- Remotes (nur über Shared.Net) und andere Controller (verzögert, pcall)
---------------------------------------------------------------------------

local remoteCache: { [string]: any } = {}

--- Remote über Shared.Net. Wartet beim ersten Mal bis zu 30 s, darum nur aus eigenem Thread aufrufen.
local function getRemote(kind: string, system: string, name: string): any?
	local key = `{kind}:{system}.{name}`
	local cached = remoteCache[key]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local ok, remote = pcall(if kind == "func" then Net.func else Net.event, system, name)
	if ok and remote ~= nil then
		remoteCache[key] = remote
		return remote
	end
	remoteCache[key] = false
	warn(`[Tutorial] Remote {system}.{name} nicht gefunden.`)
	return nil
end

--- Hört auf ein RemoteEvent (Server -> Client). Fehler im Handler werden nur gemeldet.
local function listen(system: string, name: string, handler: (...any) -> ())
	task.spawn(function()
		local remote = getRemote("event", system, name)
		if remote == nil then
			return
		end
		remote.OnClientEvent:Connect(function(...)
			local ok, err = pcall(handler, ...)
			if not ok then
				warn(`[Tutorial] {system}.{name}: {tostring(err)}`)
			end
		end)
	end)
end

local controllerCache: { [string]: any } = {}

local function getController(name: string): any?
	local cached = controllerCache[name]
	if cached ~= nil then
		return cached
	end
	local module = controllersFolder:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controller = pcall(require, module :: ModuleScript)
	if ok and type(controller) == "table" then
		controllerCache[name] = controller
		return controller
	end
	return nil
end

--- Ruft controller.fnName(...) auf, falls vorhanden. Rückgabe: (aufgerufen, Ergebnis).
local function callController(name: string, fnName: string, quiet: boolean, ...: any): (boolean, any)
	local controller = getController(name)
	local fn = if controller then controller[fnName] else nil
	if type(fn) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		if not quiet then
			warn(`[Tutorial] {name}.{fnName} fehlgeschlagen: {tostring(result)}`)
		end
		return false, nil
	end
	return true, result
end

local function playSound(key: any)
	if type(key) ~= "string" or key == "" then
		return
	end
	task.spawn(callController, "SoundController", "play", true, key)
end

local function anyWindowOpen(): boolean
	for _, name in WINDOW_CONTROLLERS do
		local called, open = callController(name, "isOpen", true)
		if called and open == true then
			return true
		end
	end
	return false
end

--- Wegweiser in der Welt (LobbyController.setGuide). nil = zurück zum Standard (Attribut LobbyGuide).
local guideKey: string? = nil
local function setGuide(zone: string?, label: string?)
	local key = if zone then `{zone}|{label or ""}` else ""
	if key == guideKey then
		return
	end
	guideKey = key
	callController("LobbyController", "setGuide", false, zone, label)
end

---------------------------------------------------------------------------
-- Schritte
---------------------------------------------------------------------------

local function stepCount(): number
	return #Config.steps
end

--- Nummer des Schritts, an dem der Spieler gerade ist (1-basiert).
local function currentIndex(): number
	local done = if server then tonumber(server.step) or 0 else 0
	return done + 1
end

local function currentStep(): any?
	return Config.steps[currentIndex()]
end

--- Texte des Schritts mit dieser id (auch wenn er nicht der aktuelle ist).
local function textsOf(id: string): { [string]: any }
	for _, step in Config.steps do
		if step.id == id then
			return stepTexts(step)
		end
	end
	return {}
end

local function isActive(): boolean
	return started
		and Config.enabled ~= false
		and server ~= nil
		and server.enabled ~= false
		and server.completed ~= true
		and not dismissed
end

--- Meldet dem Server einen erledigten Schritt (er prüft selbst). Gleiche Meldung höchstens alle paar Sekunden.
local function requestAdvance(step: number)
	if not isActive() or (tonumber(server.step) or 0) >= step then
		return
	end
	local now = os.clock()
	local last = advanceSentAt[step]
	if last ~= nil and now - last < Config.timing.advanceRetrySeconds then
		return
	end
	advanceSentAt[step] = now
	task.spawn(function()
		local remote = getRemote("event", SYSTEM, "Advance")
		if remote then
			remote:FireServer(step)
		end
	end)
end

--- Prüft mit dem, was der Client gesehen hat, ob der aktuelle Schritt erledigt ist.
local function checkProgress()
	if not isActive() then
		return
	end
	local index = currentIndex()
	local step = Config.steps[index]
	if step == nil then
		return
	end
	local done = false
	if step.id == "Draw" then
		done = drewCard or dinoCount >= 1
	elseif step.id == "Team" then
		done = teamCount >= teamSize
	elseif step.id == "Battle" then
		done = battleFinished
	end
	if done then
		requestAdvance(index)
	end
end

---------------------------------------------------------------------------
-- Anzeige: was soll die Tafel zeigen?
---------------------------------------------------------------------------

type Button = { text: string, style: string, action: string }

type View = {
	key: string,
	stepText: string,
	title: string,
	body: string,
	progress: { value: number, text: string }?,
	buttons: { Button },
	canSkip: boolean,
	chip: string?,
	guideZone: string?,
	guideLabel: string?,
	done: boolean,
}

local function buildView(): View?
	if doneVisible then
		return {
			key = "done",
			stepText = "",
			title = Config.text.doneTitle,
			body = Config.text.doneBody,
			progress = nil,
			buttons = { { text = Config.text.doneButton, style = "success", action = "closeDone" } },
			canSkip = false,
			chip = nil,
			guideZone = nil,
			guideLabel = nil,
			done = true,
		}
	end
	if not isActive() then
		return nil
	end
	local index = currentIndex()
	local step = Config.steps[index]
	if step == nil then
		return nil
	end
	local t = stepTexts(step)
	local view: View = {
		key = "",
		stepText = string.format(Config.text.stepOf, index, stepCount()),
		title = t.title or "",
		body = t.body or "",
		progress = nil,
		buttons = {},
		canSkip = Config.allowSkip ~= false,
		chip = t.chip,
		guideZone = stepZone(step),
		guideLabel = t.guideLabel,
		done = false,
	}

	if step.id == "Draw" then
		view.buttons = { { text = t.action, style = "primary", action = "openPortal" } }
	elseif step.id == "Team" then
		if dinoCount < teamSize then
			local missing = teamSize - dinoCount
			view.body = if missing == 1 then t.needMoreOne else string.format(t.needMoreMany, missing)
			view.progress = {
				value = dinoCount / teamSize,
				text = string.format(t.progress, dinoCount, teamSize),
			}
			view.chip = t.chipDraw
			view.buttons = { { text = t.actionDraw, style = "primary", action = "openPortal" } }
		else
			view.guideZone = nil
			view.buttons = {
				{ text = t.actionOpen, style = "primary", action = "openTeam" },
				{ text = t.actionSuggest, style = "secondary", action = "suggestTeam" },
			}
		end
	elseif step.id == "Battle" then
		if teamCount < teamSize then
			view.body = t.teamMissing
			view.guideZone = nil
			view.chip = nil
			view.buttons = { { text = t.actionTeam, style = "primary", action = "openTeam" } }
		elseif searching then
			view.body = t.searching
			view.chip = t.searching
		else
			view.buttons = { { text = t.action, style = "primary", action = "openBattle" } }
		end
	end

	if confirmingSkip then
		view.body = Config.text.skipConfirm
		view.progress = nil
		view.canSkip = false
		view.buttons = {
			{ text = Config.text.skipNo, style = "secondary", action = "skipNo" },
			{ text = Config.text.skipYes, style = "danger", action = "skipYes" },
		}
	end

	local keyParts = { tostring(index), view.body, if view.progress then view.progress.text else "", tostring(view.canSkip) }
	for _, button in view.buttons do
		table.insert(keyParts, button.action)
	end
	view.key = table.concat(keyParts, "|")
	return view
end

---------------------------------------------------------------------------
-- Anzeige: Bausteine (UI/Kit, UI/Theme)
---------------------------------------------------------------------------

type Panel = {
	frame: Frame,
	stroke: UIStroke?,
	header: Frame,
	step: TextLabel,
	skip: TextButton,
	title: TextLabel,
	body: TextLabel,
	progress: any,
	buttons: Frame,
}

local gui: ScreenGui? = nil
local root: Frame? = nil
local panel: Panel? = nil
local chipFrame: Frame? = nil
local chipLabel: TextLabel? = nil
local tipFrame: Frame? = nil
local tipLabel: TextLabel? = nil
local renderedKey: string? = nil
local tipToken = 0

--- Eigenes ScreenGui mit derselben Skalierung wie die Menüs (virtuelle Pixel, Kit.getScale).
local function ensureGui(): Frame
	local existing = root
	local screenGui = gui
	if existing and screenGui and screenGui.Parent then
		return existing
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "DinoTutorial"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = Config.ui.displayOrder
	screen.Parent = playerGui

	local frame: Frame = Kit.new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1) }, screen)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	-- STUDIO-TEST: Skalierung wie das Menü (Handy grösser), Tafel bleibt im Bild.
	local function rescale()
		local factor: number = tonumber(Kit.getScale()) or 1
		if factor <= 0 then
			factor = 1
		end
		scale.Scale = factor
		frame.Size = UDim2.fromScale(1 / factor, 1 / factor)
	end
	pcall(Kit.getGui) -- legt das Menü-ScreenGui an; erst dann stimmt Kit.getScale()
	rescale()
	Kit.onViewportChanged(function()
		rescale()
	end)

	gui = screen
	root = frame
	panel = nil
	chipFrame = nil
	chipLabel = nil
	tipFrame = nil
	tipLabel = nil
	renderedKey = nil
	return frame
end

local function panelWidth(): number
	return if Kit.isCompact() then Config.ui.panelWidthCompact else Config.ui.panelWidth
end

local function ensurePanel(): Panel
	local existing = panel
	if existing and existing.frame.Parent then
		return existing
	end
	local parent = ensureGui()
	local ui = Config.ui
	local frame: Frame = Kit.new("Frame", {
		Name = "Panel",
		AnchorPoint = ui.panelAnchor,
		Position = ui.panelPosition,
		Size = UDim2.fromOffset(panelWidth(), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.window,
		BackgroundTransparency = 0.04,
		Active = true,
		Visible = false,
		corner = Theme.corner.l,
		stroke = { color = Theme.colors.accent, thickness = 2 },
		pad = Theme.spacing.m,
		list = { dir = "V", gap = Theme.spacing.s },
	}, parent)

	local headerHeight: number = Theme.sizes.buttonHeightSmall
	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, headerHeight),
		LayoutOrder = 1,
	}, frame)
	local stepLabel: TextLabel = Kit.label({
		parent = header,
		name = "Step",
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.accent,
		bold = true,
		wrap = false,
		size = UDim2.new(1, -118, 1, 0),
	})
	local skip: TextButton = Kit.button({
		parent = header,
		name = "Skip",
		text = Config.text.skip,
		style = "ghost",
		size = UDim2.fromOffset(112, headerHeight),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		textSize = Theme.textSize.small,
		onClick = function()
			runAction("skip")
		end,
	})
	local title: TextLabel = Kit.label({
		parent = frame,
		name = "Title",
		text = "",
		textSize = Theme.textSize.large,
		bold = true,
		layoutOrder = 2,
	})
	local body: TextLabel = Kit.label({
		parent = frame,
		name = "Body",
		text = "",
		textSize = Theme.textSize.body,
		color = Theme.colors.text,
		layoutOrder = 3,
	})
	local progress = Kit.progress({
		parent = frame,
		value = 0,
		text = "",
		color = Theme.colors.success,
		layoutOrder = 4,
	})
	progress.frame.Visible = false
	local buttons: Frame = Kit.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, Theme.sizes.buttonHeight),
		LayoutOrder = 5,
		list = { dir = "H", gap = Theme.spacing.s },
	}, frame)

	local created: Panel = {
		frame = frame,
		stroke = frame:FindFirstChildOfClass("UIStroke"),
		header = header,
		step = stepLabel,
		skip = skip,
		title = title,
		body = body,
		progress = progress,
		buttons = buttons,
	}
	panel = created
	renderedKey = nil
	return created
end

local function renderPanel(view: View)
	local p = ensurePanel()
	p.frame.Size = UDim2.fromOffset(panelWidth(), 0)
	p.frame.Visible = true
	if view.key == renderedKey then
		return
	end
	renderedKey = view.key

	p.header.Visible = view.stepText ~= "" or view.canSkip
	p.step.Text = view.stepText
	p.skip.Visible = view.canSkip
	p.title.Text = view.title
	p.body.Text = view.body
	local progress = view.progress
	if progress then
		p.progress.frame.Visible = true
		p.progress.set(progress.value, progress.text)
	else
		p.progress.frame.Visible = false
	end

	Kit.clear(p.buttons)
	local count = #view.buttons
	p.buttons.Visible = count > 0
	local gap: number = Theme.spacing.s
	for index, button in view.buttons do
		local action = button.action
		Kit.button({
			parent = p.buttons,
			name = action,
			text = button.text,
			style = button.style,
			size = UDim2.new(1 / count, -gap * (count - 1) / count, 1, 0),
			textSize = Theme.textSize.small + 1,
			layoutOrder = index,
			onClick = function()
				runAction(action)
			end,
		})
	end
end

--- Kurz-Hinweis, solange ein Fenster offen ist. Nicht klickbar (Active = false).
local function ensureChip(): (Frame, TextLabel)
	local existingFrame = chipFrame
	local existingLabel = chipLabel
	if existingFrame and existingLabel and existingFrame.Parent then
		return existingFrame, existingLabel
	end
	local parent = ensureGui()
	local ui = Config.ui
	local frame: Frame = Kit.new("Frame", {
		Name = "Chip",
		AnchorPoint = ui.chipAnchor,
		Position = ui.chipPosition,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.08,
		Visible = false,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.accent, thickness = 1.5 },
		pad = { l = 12, r = 12, t = 6, b = 6 },
	}, parent)
	-- STUDIO-TEST: Text bricht bei chipMaxWidth um (AutomaticSize + UISizeConstraint).
	local label: TextLabel = Kit.new("TextLabel", {
		Name = "Text",
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Text = "",
		TextWrapped = true,
		TextSize = Theme.textSize.small + 1,
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.text,
	}, frame)
	Kit.new("UISizeConstraint", { MaxSize = Vector2.new(ui.chipMaxWidth, 200) }, label)
	chipFrame = frame
	chipLabel = label
	return frame, label
end

--- Hinweis beim Kampfbeginn (über der Kampf-Ansicht, nicht klickbar).
local function ensureTip(): (Frame, TextLabel)
	local existingFrame = tipFrame
	local existingLabel = tipLabel
	if existingFrame and existingLabel and existingFrame.Parent then
		return existingFrame, existingLabel
	end
	local parent = ensureGui()
	local ui = Config.ui
	local frame: Frame = Kit.new("Frame", {
		Name = "BattleTip",
		AnchorPoint = ui.tipAnchor,
		Position = ui.tipPosition,
		Size = UDim2.fromOffset(ui.tipWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.12,
		Visible = false,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.warning, thickness = 2 },
		pad = { l = 14, r = 14, t = 10, b = 10 },
	}, parent)
	local label: TextLabel = Kit.label({
		parent = frame,
		name = "Text",
		text = "",
		textSize = Theme.textSize.body,
		bold = true,
		align = "Center",
	})
	tipFrame = frame
	tipLabel = label
	return frame, label
end

local function hideTip()
	tipToken += 1
	if tipFrame then
		tipFrame.Visible = false
	end
	local screenGui = gui
	if screenGui then
		screenGui.DisplayOrder = Config.ui.displayOrder
	end
end

local function showBattleTip(text: string)
	local frame, label = ensureTip()
	label.Text = text
	frame.Visible = true
	local screenGui = gui
	if screenGui then
		-- STUDIO-TEST: über der Kampf-Ansicht (Config.Tutorial.ui.battleTipDisplayOrder); verdeckt keine
		-- Kombo-Kreise und fängt keine Eingaben (Frame und TextLabel mit Active = false).
		screenGui.DisplayOrder = Config.ui.battleTipDisplayOrder
	end
	tipToken += 1
	local token = tipToken
	task.delay(Config.timing.battleTipSeconds, function()
		if token == tipToken then
			hideTip()
		end
	end)
end

--- Rahmen der Tafel leuchtet kurz grün (Schritt geschafft).
local function flashPanel()
	local p = panel
	local stroke = if p then p.stroke else nil
	if stroke == nil then
		return
	end
	stroke.Color = Theme.colors.success
	TweenService:Create(stroke, TweenInfo.new(Config.timing.flashSeconds), { Color = Theme.colors.accent }):Play()
end

local function hideAll()
	local p = panel
	if p then
		p.frame.Visible = false
	end
	if chipFrame then
		chipFrame.Visible = false
	end
end

function refresh()
	if not started then
		return
	end
	local view = buildView()

	-- Pfeil in der Welt (LobbyController); im Kampf und ohne Tutorial zurück zum Standard.
	if view ~= nil and not view.done and not inBattle then
		setGuide(view.guideZone, view.guideLabel)
	else
		setGuide(nil, nil)
	end

	if view == nil then
		hideAll()
		return
	end

	if inBattle or windowOpen then
		local p = panel
		if p then
			p.frame.Visible = false
		end
		local chipText = view.chip
		if not inBattle and not view.done and not confirmingSkip and type(chipText) == "string" and chipText ~= "" then
			local frame, label = ensureChip()
			label.Text = chipText
			frame.Visible = true
		elseif chipFrame then
			chipFrame.Visible = false
		end
		return
	end

	if chipFrame then
		chipFrame.Visible = false
	end
	renderPanel(view)

	if view.done and doneShownAt == nil then
		doneShownAt = os.clock()
		task.delay(Config.timing.doneAutoHideSeconds, function()
			if doneVisible then
				doneVisible = false
				refresh()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Team-Vorschlag (clientseitig; der Server prüft Battle.SetTeam wie immer)
---------------------------------------------------------------------------

--- Die stärksten Dinos aus dem Schnappschuss: Seltenheit, dann Level. Dinos im Handel nicht.
--- Fehler-Runde C: gemeinsame Logik in UI/TeamSuggest.luau (auch der Knopf "Vorschlag" im Team-Fenster).
local function pickTeam(snapshot: any): { string }
	if type(snapshot) ~= "table" or type(snapshot.dinos) ~= "table" then
		return {}
	end
	return TeamSuggest.pick(snapshot.dinos, teamSize)
end

local function onInventory(snapshot: any)
	if type(snapshot) ~= "table" or type(snapshot.dinos) ~= "table" then
		return
	end
	lastInventory = snapshot
	local count, inTeam = 0, 0
	for _, dino in snapshot.dinos do
		if type(dino) == "table" then
			count += 1
			if dino.inTeam == true then
				inTeam += 1
			end
		end
	end
	dinoCount = count
	teamCount = inTeam
	if isActive() then
		refresh()
		checkProgress()
	end
end

local function suggestTeam()
	if suggesting then
		return
	end
	suggesting = true
	local texts = textsOf("Team")
	task.spawn(function()
		local ok, err = pcall(function()
			local snapshot = lastInventory
			if snapshot == nil then
				local getInventory = getRemote("func", "Inventory", "GetInventory")
				if getInventory then
					snapshot = getInventory:InvokeServer()
					onInventory(snapshot)
				end
			end
			local uids = pickTeam(snapshot)
			if #uids < teamSize then
				Kit.toast(texts.suggestTooFew or Config.text.notAvailable, "warning")
				return
			end
			local setTeam = getRemote("func", "Battle", "SetTeam")
			if setTeam == nil then
				Kit.toast(Config.text.notAvailable, "error")
				return
			end
			local response = setTeam:InvokeServer(uids)
			if type(response) == "table" and response.ok == true then
				teamCount = if type(response.team) == "table" then #response.team else #uids
				Kit.toast(texts.suggestDone or "", "success")
				checkProgress()
				refresh()
			else
				local message = if type(response) == "table" and type(response.message) == "string"
					then response.message
					else texts.suggestFailed or Config.text.notAvailable
				Kit.toast(message, "error")
			end
		end)
		suggesting = false
		if not ok then
			warn(`[Tutorial] Team-Vorschlag fehlgeschlagen: {tostring(err)}`)
			Kit.toast(Config.text.notAvailable, "error")
		end
	end)
end

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------

function runAction(action: string)
	if action == "openPortal" then
		local step = currentStep()
		-- Eier 09.12.2026: Ei-Id (step.egg, öffnet den Ei-Dialog) vor Zeitalter (step.portal, öffnet den Eier-Reiter)
		local portal = if step and type(step.egg) == "string"
			then step.egg
			elseif step and type(step.portal) == "string" then step.portal
			else "Trias"
		if not callController("DrawUIController", "open", false, portal) then
			Kit.toast(Config.text.notAvailable, "warning")
		end
	elseif action == "openTeam" then
		local called, result = callController("MenuController", "open", false, "Team", { tab = "team" })
		if not called or result == false then
			Kit.toast(Config.text.notAvailable, "warning")
		end
	elseif action == "openBattle" then
		-- Eier 09.12.2026: Schritt mit `trainer` öffnet den Trainer-Reiter des Zeitalters (BattleUIController.openTrainer)
		local step = currentStep()
		local trainer = if step and type(step.trainer) == "table" then step.trainer else nil
		if trainer and type(trainer.age) == "string" then
			if not callController("BattleUIController", "openTrainer", false, trainer.age) then
				Kit.toast(Config.text.notAvailable, "warning")
			end
		elseif not callController("BattleUIController", "open", false) then
			Kit.toast(Config.text.notAvailable, "warning")
		end
	elseif action == "suggestTeam" then
		suggestTeam()
	elseif action == "skip" then
		confirmingSkip = true
		refresh()
	elseif action == "skipNo" then
		confirmingSkip = false
		refresh()
	elseif action == "skipYes" then
		confirmingSkip = false
		dismissed = true
		hideTip()
		Kit.toast(Config.text.skipped, "info")
		task.spawn(function()
			local remote = getRemote("event", SYSTEM, "Skip")
			if remote then
				remote:FireServer()
			end
		end)
		refresh()
	elseif action == "closeDone" then
		doneVisible = false
		refresh()
	end
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------

local function onCompleted(skipped: boolean)
	confirmingSkip = false
	hideTip()
	if not skipped and wasActive and not dismissed then
		doneVisible = true
		doneShownAt = nil
		playSound(Config.sounds.finished)
	end
end

--- Stand vom Server übernehmen. Rückgabe: true, wenn gültig.
local function applyServerState(payload: any): boolean
	if type(payload) ~= "table" or payload.ok == false or type(payload.step) ~= "number" then
		return false
	end
	local previous = server
	server = payload
	if type(payload.dinoCount) == "number" then
		dinoCount = payload.dinoCount
	end
	if type(payload.teamCount) == "number" then
		teamCount = payload.teamCount
	end
	if type(payload.teamSize) == "number" and payload.teamSize >= 1 then
		teamSize = payload.teamSize
	end
	if previous == nil then
		wasActive = payload.completed ~= true and payload.enabled ~= false
	elseif payload.completed == true and previous.completed ~= true then
		onCompleted(payload.skipped == true)
	elseif payload.step > (tonumber(previous.step) or 0) then
		confirmingSkip = false
		playSound(Config.sounds.stepDone)
		flashPanel()
	end
	refresh()
	checkProgress()
	return true
end

local function onDrawResult(result: any)
	if type(result) == "table" and type(result.cards) == "table" and #result.cards > 0 then
		drewCard = true
		checkProgress()
	end
end

local function onBattleEnded(result: any)
	searching = false
	if type(result) == "table" and result.reason ~= REASON_ABORTED then
		battleFinished = true
	end
	checkProgress()
	refresh()
end

--- Matchmaking.Status und Battle.QueueState: { searching = boolean, ... }.
local function onSearchStatus(state: any)
	if type(state) ~= "table" then
		return
	end
	local now = state.searching == true
	if now ~= searching then
		searching = now
		refresh()
	end
end

local function onInBattleChanged()
	-- 12.12.2026 (Wunsch des Nutzers: nach dem Sieg überlappte der Hinweis oben links die Reserve): der Server setzt
	-- InBattle schon beim Kampfende zurück; die Kampf-Ansicht (Ergebnis) ist dann noch offen (BattleViewOpen, lokal).
	local now = localPlayer:GetAttribute("InBattle") == true or localPlayer:GetAttribute("BattleViewOpen") == true
	if now == inBattle then
		return
	end
	inBattle = now
	if now then
		searching = false
		local step = currentStep()
		local tip = if step and step.text then step.text.battleTip else nil
		if isActive() and step and step.id == "Battle" and type(tip) == "string" and tip ~= "" then
			showBattleTip(tip)
		end
	else
		hideTip()
	end
	refresh()
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

--- Fragt den Stand ab (der Spielstand lädt evtl. noch: Wiederholung). Kam schon ein State, nichts tun.
local function fetchState()
	local remote = getRemote("func", SYSTEM, "GetState")
	if remote == nil then
		return
	end
	for _ = 1, Config.timing.stateAttempts do
		if server ~= nil then
			return
		end
		local ok, payload = pcall(function()
			return remote:InvokeServer()
		end)
		if ok and applyServerState(payload) then
			return
		end
		task.wait(Config.timing.stateRetrySeconds)
	end
end

--- Takt: offene Fenster erkennen, Fortschritt prüfen. Endet, sobald das Tutorial vorbei ist.
local function pollLoop()
	while true do
		task.wait(Config.timing.pollSeconds)
		if server ~= nil and not isActive() and not doneVisible then
			refresh() -- räumt Tafel, Chip und Wegweiser weg
			break
		end
		if isActive() or doneVisible then
			local open = anyWindowOpen()
			if open ~= windowOpen then
				windowOpen = open
				refresh()
			end
			checkProgress()
		end
	end
end

function TutorialController.isActive(): boolean
	return isActive()
end

function TutorialController.getStep(): string?
	if not isActive() then
		return nil
	end
	local step = currentStep()
	return if step then step.id else nil
end

function TutorialController:Start()
	if Config.enabled == false then
		return
	end
	started = true
	inBattle = localPlayer:GetAttribute("InBattle") == true or localPlayer:GetAttribute("BattleViewOpen") == true
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(onInBattleChanged)
	localPlayer:GetAttributeChangedSignal("BattleViewOpen"):Connect(onInBattleChanged)

	listen(SYSTEM, "State", function(payload: any)
		applyServerState(payload)
	end)
	listen("Inventory", "Update", onInventory)
	listen("Draw", "Result", onDrawResult)
	listen("Battle", "Ended", onBattleEnded)
	listen("Battle", "Started", function()
		searching = false
		refresh()
	end)
	listen("Battle", "QueueState", onSearchStatus)
	listen("Matchmaking", "Status", onSearchStatus)

	task.delay(Config.timing.startDelaySeconds, fetchState)
	task.spawn(pollLoop)
end

return TutorialController
