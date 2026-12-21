--!strict
--[[
	TutorialController – Neuer-Spieler-Weg auf dem Client. Doku: docs/systeme/Tutorial.md.
	Werte und Texte: src/shared/Config/Tutorial.luau (direkt per require).

	ABLAUF (Schritte aus Config.Tutorial.steps, neu 13.12.2026, Wunsch des Nutzers)
	  1. Walk    zum ersten Ei laufen (Pfeil am Boden + schwebender Pfeil über dem Ei, Abstand in der Tafel)
	  2. Eggs    3 Eier öffnen (Zähler, Knopf "Ei öffnen" = DrawUIController.open(EggId))
	  3. Team    3 Dinos ins Team: "Team öffnen" (MenuController) oder "Vorschlag" (die 3 stärksten über
	             Battle.SetTeam; Auswahl UI/TeamSuggest.luau). Zu wenige Dinos: Knopf "Ei öffnen"
	  4. Battle  zum Kampf-Terminal laufen (Pfeil) und den ersten Kampf GEWINNEN (Niederlage: Text "lost")
	  Danach Fenster "Du hast das Tutorial geschafft!" mit der Startbelohnung (Server: Config.Tutorial.reward).
	  Überspringen geht jederzeit (ohne Belohnung). Pfeile: TutorialController/Arrow.luau; der Wegweiser des
	  LobbyController ist so lange aus (setGuideHidden).

	Der Client zeigt nur an. Fortschritt speichert und prüft der TutorialService (Server). Der Client erkennt
	Fortschritt an vorhandenen Remotes und Attributen und meldet ihn mit Tutorial.Advance(step):
	    Draw.Result (Eier geöffnet), Inventory.Update (Anzahl Dinos, inTeam), Battle.Ended (Sieg/Niederlage),
	    Spieler-Attribut "InBattle", Matchmaking.Status / Battle.QueueState (Suche läuft), Battle.Started.
	Eigene Remotes (System "Tutorial"): GetState, Advance, Skip, State. Keine Remotes auf dem Client angelegt.

	Andere Controller nur verzögert und mit pcall: LobbyController.setGuideHidden (Wegweiser aus),
	DrawUIController.open/isOpen, MenuController.open/isOpen, BattleUIController.open/isOpen, SoundController.play.
	Anzeige: TutorialController/View.luau (neuer UI-Stil, UIStyle/Kit, 13.12.2026); Meldungen UI/Kit.toast. Eigenes ScreenGui "DinoTutorial"
	(DisplayOrder 15: über dem HUD, unter Menüs). Bei offenen Fenstern ruht die Tafel, im Kampf bleibt nur der Kampf-Hinweis.

	ÖFFENTLICH (mit Punkt)
	    TutorialController.isActive(): boolean   läuft das Tutorial gerade?
	    TutorialController.getStep(): string?    id des aktuellen Schritts ("Walk", "Eggs", "Team", "Battle") oder nil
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
local Arrow = require(script:WaitForChild("Arrow") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local SYSTEM = "Tutorial"
--- Shared.Battle.Events.EndReason.Aborted: abgebrochene Kämpfe zählen nicht.
local REASON_ABORTED = "Aborted"
--- Controller mit Vollbild-Fenstern (isOpen): solange eines offen ist, ruht die Tafel.
local WINDOW_CONTROLLERS = { "MenuController", "DrawUIController", "BattleUIController" }

--- Texte eines Schritts.
local function stepTexts(step: any): { [string]: any }
	return if type(step.text) == "table" then step.text else {}
end

--- Pfeil-Ziel eines Schritts (Arrow.setTarget): target "egg" -> "egg:<EggId>", "zone:<Name>" bleibt, sonst nil.
local function stepTarget(step: any): string?
	local target = step.target
	if target == "egg" and type(step.egg) == "string" then
		return `egg:{step.egg}`
	end
	if type(target) == "string" and string.sub(target, 1, 5) == "zone:" then
		return target
	end
	return nil
end

--- Startbelohnung (Config.Tutorial.reward) oder nil.
local function rewardConfig(): any?
	local reward = Config.reward
	if type(reward) ~= "table" or reward.enabled == false then
		return nil
	end
	return reward
end

local function rewardMinutes(reward: any): number
	return math.floor((tonumber(reward.seconds) or 0) / 60 + 0.5)
end

--- Schritt Walk: so nah gilt als "angekommen" (etwas enger als die Server-Prüfung, damit sie sicher passt).
local WALK_RADIUS: number = ((Config.server and tonumber(Config.server.walkRadius)) or 24) * 0.8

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
--- 13.12.2026: geöffnete Eier (Server: stats.totalDraws) und wie viele es braucht.
local eggsOpened = 0
local eggsNeeded = 3
local battleWon = false
--- Letzter Kampf verloren (Text "lost" im Schritt Battle).
local battleLost = false
--- Abstand zum Pfeil-Ziel (Studs) beim letzten Takt.
local targetDistance: number? = nil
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
--- Server hat die Startbelohnung vergeben (State.rewardGranted).
local rewardGranted = false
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

--- Pfeile in der Welt (TutorialController/Arrow). Solange ein Ziel gesetzt ist, ist der Wegweiser des
--- LobbyController aus (zwei Pfeile wären verwirrend). nil = Pfeile weg, Wegweiser wieder normal.
local guideKey: string? = nil
local function setGuide(target: string?, label: string?)
	local key = if target then `{target}|{label or ""}` else ""
	if key == guideKey then
		return
	end
	guideKey = key
	Arrow.setTarget(target, label)
	callController("LobbyController", "setGuideHidden", true, target ~= nil)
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
	if step.id == "Walk" then
		-- der Server misst selbst nach; schon geöffnete Eier zählen auch
		local distance = targetDistance
		done = eggsOpened >= 1 or (distance ~= nil and distance <= WALK_RADIUS)
	elseif step.id == "Eggs" then
		done = eggsOpened >= eggsNeeded
	elseif step.id == "Team" then
		done = teamCount >= teamSize
	elseif step.id == "Battle" then
		done = battleWon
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
	title: string,
	body: string,
	progress: { value: number, text: string }?,
	buttons: { Button },
	canSkip: boolean,
	guideZone: string?,
	guideLabel: string?,
	done: boolean,
	family: string?,
	icon: string?,
	reward: string?,
}

--- Ei des Tutorials (erster Schritt mit `egg`), Standard "Trias_1".
local function eggOfSteps(): string
	for _, step in Config.steps do
		if type(step.egg) == "string" then
			return step.egg
		end
	end
	return "Trias_1"
end

local function buildView(): View?
	if doneVisible then
		return {
			key = "done",
			title = Config.text.doneTitle,
			body = Config.text.doneBody,
			progress = nil,
			buttons = { { text = Config.text.doneButton, style = "success", action = "closeDone" } },
			canSkip = false,
			guideZone = nil,
			guideLabel = nil,
			done = true,
			family = "green",
			icon = nil,
			reward = nil,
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
		title = t.title or "",
		body = t.body or "",
		progress = nil,
		buttons = {},
		canSkip = Config.allowSkip ~= false,
		guideZone = stepTarget(step),
		guideLabel = t.guideLabel,
		done = false,
		family = if type(step.family) == "string" then step.family else nil,
		icon = if type(step.icon) == "string" then step.icon else nil,
		reward = nil,
	}
	local reward = rewardConfig()
	if reward and type(Config.text.rewardHint) == "string" then
		view.reward = string.format(Config.text.rewardHint, tostring(reward.multiplierText or ""), rewardMinutes(reward))
	end

	if step.id == "Walk" then
		local distance = targetDistance
		if distance ~= nil and type(Config.text.distance) == "string" then
			view.progress = {
				value = math.clamp(1 - distance / 120, 0.05, 1),
				text = string.format(Config.text.distance, math.floor(distance / 2 + 0.5) * 2),
			}
		end
	elseif step.id == "Eggs" then
		local have = math.min(eggsOpened, eggsNeeded)
		if type(t.progress) == "string" then
			view.progress = { value = have / eggsNeeded, text = string.format(t.progress, have, eggsNeeded) }
		end
		if t.action then
			view.buttons = { { text = t.action, style = "primary", action = "openPortal" } }
		end
	elseif step.id == "Team" then
		if dinoCount < teamSize then
			local missing = teamSize - dinoCount
			view.body = if type(t.needMore) == "string" then string.format(t.needMore, missing) else view.body
			-- Kein Knopf "Ei öffnen" (14.12.2026): er öffnete das alte Portal-Fenster. Der Pfeil zeigt zum Ei.
			if type(t.actionEgg) == "string" then
				view.buttons = { { text = t.actionEgg, style = "primary", action = "openPortal" } }
			end
			-- Pfeil wieder zum ersten Ei
			view.guideZone = `egg:{eggOfSteps()}`
		else
			view.buttons = {
				{ text = t.actionOpen, style = "primary", action = "openTeam" },
				{ text = t.actionSuggest, style = "secondary", action = "suggestTeam" },
			}
		end
		if type(t.progress) == "string" then
			view.progress = {
				value = math.min(teamCount, teamSize) / teamSize,
				text = string.format(t.progress, math.min(teamCount, teamSize), teamSize),
			}
		end
	elseif step.id == "Battle" then
		if teamCount < teamSize then
			view.body = t.teamMissing
			view.guideZone = nil
			view.buttons = { { text = t.actionTeam, style = "primary", action = "openTeam" } }
		elseif searching then
			view.body = t.searching
		else
			if battleLost and type(t.lost) == "string" then
				view.body = t.lost
			end
			view.buttons = { { text = t.action, style = "primary", action = "openBattle" } }
		end
	elseif step.id == "Park" then
		view.buttons = {
			{ text = t.action, style = "primary", action = "openParkTerminal" },
			{ text = t.actionVisit, style = "secondary", action = "visitPark" },
		}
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

	local keyParts = { tostring(index), view.body, if view.progress then view.progress.text else "", tostring(view.canSkip), view.reward or "" }
	for _, button in view.buttons do
		table.insert(keyParts, button.action)
	end
	view.key = table.concat(keyParts, "|")
	return view
end

---------------------------------------------------------------------------
-- Anzeige: neuer UI-Stil (TutorialController/View.luau, UIStyle/Kit; 13.12.2026, Wunsch des Nutzers)
---------------------------------------------------------------------------
--[[
	Die Tafel rechts, der Kampf-Tipp, "Überspringen?" und das Abschluss-Fenster kommen aus View.luau
	(Farben Blau/Grün/Bernstein/Rot, Bilder nur aus Config/UiIcons). buildView oben bleibt, wie es ist; hier wird
	nur übersetzt: Knopf-Stil -> Bonbon-Farbe, Aktion -> Icon.
]]

local View = require(script:WaitForChild("View") :: ModuleScript) :: any
View.onAction(function(action: string)
	runAction(action)
end)

--- Knopf-Stil aus buildView -> Farbe von UIStyle/Kit.button.
local STYLE_COLOR: { [string]: string } = {
	primary = "confirm",
	success = "confirm",
	secondary = "info",
	danger = "deny",
	ghost = "inactive",
}

--- Icon je Aktion (Config/UiIcons).
local ACTION_ICON: { [string]: string } = {
	openPortal = "eggHatch",
	openTeam = "team",
	openBattle = "battle",
	openParkTerminal = "park",
	visitPark = "park",
	skipYes = "skip",
	closeDone = "check",
}

--- 19.12.2026: nur die eigene Tafel wegräumen. Nach dem Tutorial nutzt der PortalGuideController dieselbe Tafel.
local panelShown = false

local function renderPanel(view: View)
	local buttons = {}
	for _, button in view.buttons do
		table.insert(buttons, {
			text = button.text,
			color = STYLE_COLOR[button.style] or "confirm",
			icon = ACTION_ICON[button.action],
			action = button.action,
		})
	end
	local progress = view.progress
	View.render({
		key = `{view.family or ""}|{view.title}|{view.key}`,
		stepIndex = currentIndex(),
		stepCount = stepCount(),
		family = view.family or "amber",
		icon = view.icon or "egg",
		title = view.title,
		body = view.body,
		progress = if progress then { value = progress.value, max = 1, text = progress.text } else nil,
		buttons = buttons,
		canSkip = view.canSkip,
		rewardHint = view.reward,
	})
	panelShown = true
	View.setPanelVisible(true)
end

local function hideTip()
	View.hideTip()
end

local function showBattleTip(text: string)
	View.showTip(text)
end

--- Tafel leuchtet kurz grün und springt (Schritt geschafft).
local function flashPanel()
	View.flash()
end

--- Abschluss-Fenster in der Mitte (View.showDone): "Du hast das Tutorial geschafft!" mit der Startbelohnung.
local function showDone()
	if View.isDoneOpen() then
		return
	end
	local reward = rewardConfig()
	View.showDone({
		rewardGranted = reward ~= nil and rewardGranted,
		rewardSeconds = if reward then tonumber(reward.seconds) or 0 else 0,
	}, function()
		runAction("closeDone")
	end)
end

local function hideAll()
	if panelShown then
		panelShown = false
		View.setPanelVisible(false)
	end
	View.hideTip()
end

function refresh()
	if not started then
		return
	end
	local view = buildView()

	-- Pfeile in der Welt (Arrow); im Kampf ausgeblendet, ohne Tutorial weg.
	if view ~= nil and not view.done then
		setGuide(view.guideZone, view.guideLabel)
	else
		setGuide(nil, nil)
	end
	Arrow.setVisible(not inBattle)

	if view ~= nil and view.done then
		View.setPanelVisible(false)
		if not inBattle then
			showDone()
		end
		return
	end

	if view == nil then
		hideAll()
		return
	end

	if inBattle or windowOpen then
		View.setPanelVisible(false)
		return
	end

	renderPanel(view)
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
		-- Ei-Id (step.egg, öffnet den Ei-Dialog), sonst das Ei des Tutorials
		local portal = if step and type(step.egg) == "string" then step.egg else eggOfSteps()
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
	elseif action == "openParkTerminal" then
		local called, result = callController("MenuController", "open", false, "Park", { slot = "terminal" })
		if not called or result == false then
			Kit.toast(Config.text.notAvailable, "warning")
		end
	elseif action == "visitPark" then
		if not callController("ParkController", "visit", false, localPlayer.UserId) then
			Kit.toast(Config.text.notAvailable, "warning")
		end
	elseif action == "suggestTeam" then
		suggestTeam()
	elseif action == "skip" then
		-- 13.12.2026: Rückfrage als Dialog im neuen Stil (View.confirmSkip)
		View.confirmSkip(function()
			runAction("skipYes")
		end)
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
	if type(payload.eggsOpened) == "number" then
		eggsOpened = payload.eggsOpened
	end
	if type(payload.eggsNeeded) == "number" and payload.eggsNeeded >= 1 then
		eggsNeeded = payload.eggsNeeded
	end
	if type(payload.wins) == "number" and payload.wins > 0 then
		battleWon = true
	end
	rewardGranted = payload.rewardGranted == true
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
	-- jedes Ei gibt einen Dino; der Server schickt den genauen Stand (stats.totalDraws) gleich hinterher
	if type(result) == "table" and type(result.cards) == "table" and #result.cards > 0 then
		eggsOpened += #result.cards
		checkProgress()
		refresh()
	end
end

local function onBattleEnded(result: any)
	searching = false
	if type(result) == "table" and result.reason ~= REASON_ABORTED then
		if result.won == true then
			battleWon = true
			battleLost = false
		else
			battleLost = true
		end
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
			refresh() -- räumt Tafel und Wegweiser weg
			break
		end
		if isActive() or doneVisible then
			local open = anyWindowOpen()
			if open ~= windowOpen then
				windowOpen = open
				refresh()
			end
			local distance = if isActive() then Arrow.distance() else nil
			if distance ~= targetDistance then
				targetDistance = distance
				local step = currentStep()
				if step and step.id == "Walk" then
					refresh()
				end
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
