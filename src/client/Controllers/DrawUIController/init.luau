--!strict
--[[
	DrawUIController (Agent 25, Welle 3) – Zieh-UI der 4 Portale (Trias, Jura, Kreide, Eiszeit).

	Öffentlich:
	    DrawUIController.open(portalId)      Portal-Fenster öffnen (oder auf ein anderes Portal wechseln)
	    DrawUIController.close()             Fenster schliessen
	    DrawUIController.isOpen(): boolean
	    DrawUIController.showOdds(portalId)  Chancen-Anzeige eines Portals (auch ohne offenes Fenster)
	    DrawUIController.getLuck(): any?     letzte Glück-Aufschlüsselung vom Server (oder nil)
	    DrawUIController.LuckChanged         Signal (:Connect(fn(breakdown))) – z. B. für eine Glücksanzeige im HUD

	Öffnen in der Welt: LobbyController.onZone("Portal_<id>", …) (Agent 27, verzögert geladen, pcall).
	Vor dem Öffnen: MenuController.closeAll() (Agent 28, verzögert, pcall).

	Welten-System (07.12.2026): gesperrte Portale (Spieler-Attribut WorldsUnlocked, UI/WorldLock.luau) öffnen das
	Fenster mit Sperre (Worlds.texts.lockedLong); Ziehen und Auto Open sind dort gesperrt (Server prüft trotzdem,
	Draw.Notice "portalLocked"). Sound "portalLocked" (Config/Sounds.luau).

	Etappen (mega fast-paced 08.12.2026): Jede Welt (Trias, Jura, Kreide, Eiszeit = Worlds.order) hat 3 Etappen
	(I, II, III, Etappen-ID "Jura_2"). Das Fenster zeigt Reiter I / II / III (PortalWindow.setStages); gesperrte
	Etappen zeigen "Ab X Glück" (Worlds.lockedText mit der Rebirth-Zahl) und lassen sich nicht wählen. Standard ist die
	höchste offene Etappe (Worlds.bestStage); läuft Auto Open in einer Etappe dieser Welt, ist beim Öffnen diese
	gewählt. ALLE Anfragen (RequestDraw, SetAutoOpen, GetOdds) gehen mit der gewählten ETAPPEN-ID (requestKey);
	fehlt das Attribut WorldsUnlocked noch, mit der Welt-ID (der Server nimmt dann die höchste offene Etappe).
	Portale ausserhalb von Worlds.order (Event-Portale) haben keine Reiter. Draw.State/AutoOpenState melden
	autoPortal als Etappen-ID; Vergleiche mit dem Fenster laufen über isAutoAt (Welt-IDs eines alten Servers zählen
	für die ganze Welt). Draw.Result: portal = Welt, stage = Etappe ("Nochmal ziehen" nimmt die Etappe).

	Der Server entscheidet alles mit Wert (Cooldown, Karten, Glück, Gamepässe). Der Client sendet nur
	Anfragen (Draw.RequestDraw, Draw.SetAutoOpen, Monetization.RequestPurchase) und zeigt an, was der
	Server schickt. Ein Klick-Schutz (pending) verhindert Doppel-Anfragen; Spam beantwortet der Server
	ohnehin nicht.

	TEILE
	    Settings.luau     alle offenen Werte (Zeiten, Farben, Sounds, Grenzen)
	    Gui.luau          kleine UI-Hilfen (Instanzen, Knöpfe, Tweens, Maid, Signal, Sounds)
	    Fx.luau           2D-Effekte (Partikel, Strahlen, Blitze, Schockwellen, Kamera-Wackeln, Meteor)
	    CardView.luau     Karte mit 3D-Dino (ViewportFrame, DinoBuilder), Werten und Umdrehen
	    RarityShow.luau   die 7 Seltenheits-Animationen
	    VariantFx.luau    Varianten-Effekt obendrauf (Gold, Diamant, Schatten, Neon, Galaxie, Regenbogen)
	    Reveal.luau       Bühne: Warteschlange, Überspringen, Schnell-Modus, mehrere Karten
	    Banners.luau      Server-Ansagen für alle, Secret-Strahl und Musik-Stopp
	    Hud.luau          Hinweise (Toasts) und Auto-Open-Anzeige
	    OddsPanel.luau    Chancen-Tabellen (Portal und vor Käufen)
	    PortalWindow.luau das Portal-Fenster

	Doku: docs/systeme/DrawUI.md
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

local Settings = require(script:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script:WaitForChild("Gui") :: ModuleScript)
local Hud = require(script:WaitForChild("Hud") :: ModuleScript)
local Banners = require(script:WaitForChild("Banners") :: ModuleScript)
local Reveal = require(script:WaitForChild("Reveal") :: ModuleScript)
local OddsPanel = require(script:WaitForChild("OddsPanel") :: ModuleScript)
local PortalWindow = require(script:WaitForChild("PortalWindow") :: ModuleScript)
local WorldLock = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)
local Worlds = WorldLock.Worlds -- Config/Worlds.luau (Etappen, mega fast-paced 08.12.2026)

local C = Settings.colors
local DrawConfig = Config.Draw

local localPlayer = Players.LocalPlayer

local DrawUIController = {}

--- Signal: neue Glück-Aufschlüsselung vom Server (Draw.LuckUpdate / GetLuck).
DrawUIController.LuckChanged = Gui.signal()

---------------------------------------------------------------------------
-- Zustand (nur Anzeige; die Wahrheit liegt beim Server)
---------------------------------------------------------------------------

local remotes: { [string]: any } = {}
local built = false
local windowOpen = false
local currentPortal: string? = nil

local state = {
	loaded = false,
	hasTripleOpen = false,
	hasFastOpen = false,
	hasAutoOpen = false,
	autoOpenUnlocked = false,
	hasLuck2x = false,
	cardsPerDraw = DrawConfig.cardsPerDraw :: number,
	cooldownSeconds = DrawConfig.cooldownSeconds :: number,
	autoOpen = false,
	autoPortal = nil :: string?,
	freeSlots = nil :: number?,
	slots = nil :: number?,
}

local nextDrawAt = 0 -- os.clock(), ab wann der Server den nächsten Zug annimmt (Schätzung)
local pendingUntil = 0 -- Klick-Schutz: bis dahin keine neue Anfrage (Antwort steht aus)
local lastRequestPortal: string? = nil
local queuedDraw: thread? = nil
local cooldownRetries = 0 -- nachgeholte Klicks nach "cooldown" in Folge (höchstens 2)
local autoPendingUntil = 0
local fastMode = Settings.fastModeDefault == true
local luck: any = nil
local lastAutoText: string? = nil
local purchaseBusy = false
--- Etappen (mega fast-paced 08.12.2026): gewählte Etappe je Welt (nil = höchste offene, folgt neuen Etappen).
local chosenStage: { [string]: string } = {}
--- Etappe (bzw. Portal), deren Chancen das Fenster gerade zeigt (Wechsel -> Chancen neu laden).
local shownOddsKey: string? = nil

type OddsEntry = { data: any, at: number, luckTotal: number? }
local oddsCache: { [string]: OddsEntry } = {}
local oddsFetching: { [string]: boolean } = {}
local oddsScheduled: { [string]: boolean } = {}
local oddsWanted: string? = nil -- Chancen-Anzeige öffnen, sobald diese Chancen da sind

local windowStep: RBXScriptConnection? = nil

local ACTION_DRAW = "DrawUI_Draw"
local ACTION_CLOSE = "DrawUI_Close"
local ACTION_ODDS = "DrawUI_Odds"
local ACTION_PRIMARY = "DrawUI_RevealPrimary"
local ACTION_SECONDARY = "DrawUI_RevealSecondary"

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

local function usingGamepad(): boolean
	return UserInputService:GetLastInputType().Name:sub(1, 7) == "Gamepad"
end

local function luckTotal(): number?
	if type(luck) == "table" and type(luck.total) == "number" then
		return luck.total
	end
	return nil
end

local function portalName(portalId: string?): string
	-- mega fast-paced 08.12.2026: Etappen-ID -> "Jura II" (z. B. autoPortal)
	if portalId ~= nil and Worlds.isStage(portalId) then
		return Worlds.stageName(portalId)
	end
	local portal = if portalId then Config.Portals.get(portalId) else nil
	return if portal then portal.displayName else (portalId or "Portal")
end

--- Anderen Controller verzögert laden und eine Funktion aufrufen (pcall). Gibt true zurück, wenn es
--- die Funktion gab.
local function callController(controllerName: string, fnNames: { string }, ...: any): boolean
	local folder = script.Parent
	local module = if folder then folder:FindFirstChild(controllerName) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return false
	end
	local ok, controller = pcall(require, module :: ModuleScript)
	if not ok or type(controller) ~= "table" then
		return false
	end
	for _, fnName in fnNames do
		local fn = (controller :: any)[fnName]
		if type(fn) == "function" then
			local callOk, err = pcall(fn, ...)
			if not callOk then
				warn(`[DrawUI] {controllerName}.{fnName} fehlgeschlagen: {err}`)
			end
			return true
		end
	end
	return false
end

--- Sound über den SoundController (Config/Sounds.luau), verzögert und in pcall.
local function playSound(key: string)
	callController("SoundController", { "play" }, key)
end

--- Welten-Sperre (nur Anzeige; der Server entscheidet).
local function isLocked(portalId: string?): boolean
	return WorldLock.isLocked(portalId)
end

local function lockedNotice(portalId: string): string
	-- mega fast-paced 08.12.2026: Etappe II/III -> "Jura II ist noch gesperrt. Es öffnet sich ab X Glück."
	-- (Worlds.texts.lockedNotice; die Draw-Vorlage "Das {portal} …" passt nur zu Portal-Namen).
	-- Etappe I = die Welt selbst ("Das Jura-Portal ist noch gesperrt …").
	if Worlds.isStage(portalId) then
		local def = Worlds.getStage(portalId)
		if def ~= nil and def.stage > 1 then
			return WorldLock.lockedNotice(portalId)
		end
		portalId = Worlds.worldOf(portalId)
	end
	local template = DrawConfig.messages and DrawConfig.messages.portalLocked
	if type(template) == "string" and template ~= "" then
		return WorldLock.Worlds.fill(template, {
			portal = WorldLock.portalName(portalId),
			luck = WorldLock.thresholdText(portalId),
		})
	end
	return WorldLock.lockedNotice(portalId)
end

--- true für ein Welt-Portal mit Etappen (Worlds.order). Event-Portale und Etappen-IDs: false.
local function isWorldPortal(portalId: string?): boolean
	return type(portalId) == "string" and table.find(Worlds.order, portalId) ~= nil
end

--[[
	Ziel aller Anfragen für ein Portal (mega fast-paced 08.12.2026):
	  - Welt-Portal: gewählte Etappe (wenn offen), sonst die höchste offene; Welt gesperrt: die Welt-ID (Sperre zeigt
	    den Portal-Namen). Fehlt das Attribut WorldsUnlocked noch: gewählte Etappe oder die Welt-ID (der Server nimmt
	    dann die höchste offene Etappe).
	  - Etappen-IDs und andere Portale bleiben, wie sie sind.
]]
local function requestKey(portalId: string?): string?
	if portalId == nil or not isWorldPortal(portalId) then
		return portalId
	end
	local world: string = portalId
	local chosen = chosenStage[world]
	local unlocked = WorldLock.unlocked()
	if unlocked == nil and Worlds.enabled then
		return chosen or world
	end
	if chosen ~= nil and Worlds.isUnlocked(unlocked, chosen) then
		return chosen
	end
	return Worlds.bestStage(unlocked, world) or world
end

--- true, wenn Auto Open gerade an `key` (Etappe oder Portal) läuft. Ein alter Server meldet die Welt-ID: dann zählt
--- jede Etappe dieser Welt.
local function isAutoAt(key: string?): boolean
	local auto = state.autoPortal
	if not state.autoOpen or auto == nil or key == nil then
		return false
	end
	if auto == key then
		return true
	end
	if Worlds.isStage(auto) and Worlds.isStage(key) then
		return false
	end
	return Worlds.worldOf(auto) == Worlds.worldOf(key)
end

local function getRemote(kind: string, system: string, name: string): any
	local getter = if kind == "func" then Net.func else Net.event
	local ok, remote = pcall(getter, system, name)
	if ok then
		return remote
	end
	warn(`[DrawUI] Remote {system}.{name} fehlt: {remote}`)
	return nil
end

---------------------------------------------------------------------------
-- Controller-Schnittstelle für die Teile (ctrl)
---------------------------------------------------------------------------

local ctrl = {}

-- Chancen laden (weiter unten, "Chancen"); hier schon bekannt, weil refreshWindow sie bei einem Etappen-Wechsel braucht.
local fetchOdds: (portalId: string, force: boolean?) -> ()

local function refreshWindow()
	if not built then
		return
	end
	PortalWindow.setStages(ctrl.getStageInfo(currentPortal))
	PortalWindow.setLock(ctrl.getLockInfo(currentPortal))
	PortalWindow.setPasses(ctrl.getState())
	PortalWindow.setInventory(state.freeSlots, state.slots, state.cardsPerDraw)
	Reveal.refreshBar()
	-- mega fast-paced 08.12.2026: andere Etappe (Wahl, neue Etappe offen, Rebirth) -> Chancen dieser Etappe
	local key = requestKey(currentPortal)
	if windowOpen and key ~= nil and key ~= shownOddsKey then
		shownOddsKey = key
		local cached = oddsCache[key]
		PortalWindow.setOdds(if cached then cached.data else nil)
		fetchOdds(key, false)
	end
end

local function updateAutoChip()
	if not built then
		return
	end
	if state.autoOpen and not windowOpen and not inBattle() then
		Hud.setAuto({
			portalName = portalName(state.autoPortal),
			lastText = lastAutoText,
			onStop = function()
				ctrl.setAutoOpen(false, nil)
			end,
		})
	else
		Hud.setAuto(nil)
	end
end

function ctrl.getState(): any
	return {
		loaded = state.loaded,
		hasTripleOpen = state.hasTripleOpen,
		hasFastOpen = state.hasFastOpen,
		hasAutoOpen = state.hasAutoOpen,
		autoOpenUnlocked = state.autoOpenUnlocked,
		hasLuck2x = state.hasLuck2x,
		cardsPerDraw = state.cardsPerDraw,
		cooldownSeconds = state.cooldownSeconds,
		autoOpen = state.autoOpen,
		autoPortal = state.autoPortal,
		autoPending = os.clock() < autoPendingUntil,
		-- mega fast-paced 08.12.2026: läuft Auto Open an der gewählten Etappe des Fensters? Name des Orts ("Jura II").
		autoHere = isAutoAt(requestKey(currentPortal)),
		autoName = if state.autoPortal then portalName(state.autoPortal) else nil,
		freeSlots = state.freeSlots,
		slots = state.slots,
	}
end

--[[
	Etappen-Reiter für das Fenster (mega fast-paced 08.12.2026). nil = Portal ohne Etappen (Event-Portal).
	{ title, world, bonusText?, stages = { { id, name, roman, stage, locked, lockedText?, selected, autoHere } } }
]]
function ctrl.getStageInfo(portalId: string?): any
	if portalId == nil or not isWorldPortal(portalId) then
		return nil
	end
	local world: string = portalId
	local key = requestKey(world)
	local list = {}
	for _, def in Worlds.stagesOf(world) do
		local locked = isLocked(def.id)
		table.insert(list, {
			id = def.id,
			name = def.name,
			roman = Worlds.romanNumerals[def.stage] or tostring(def.stage),
			stage = def.stage,
			locked = locked,
			lockedText = if locked then WorldLock.lockedShort(def.id) else nil,
			selected = def.id == key,
			autoHere = state.autoOpen and isAutoAt(def.id) and Worlds.isStage(state.autoPortal),
		})
	end
	-- Etappen-Bonus nur für II und III (Etappe I = Grundstärke)
	local selected = if key then Worlds.getStage(key) else nil
	local bonusText: string? = nil
	if selected ~= nil and selected.stage > 1 then
		bonusText = Worlds.fill(Worlds.texts.stageBonusText, {
			bonus = Config.Luck.formatMultiplier(Worlds.getStageBonus(selected.stage)),
		})
	elseif selected ~= nil then
		bonusText = "Etappe II und III: stärkere Dinos"
	end
	return {
		title = Worlds.texts.stageChoice,
		world = world,
		bonusText = bonusText,
		stages = list,
	}
end

--- Reiter angetippt: Etappe wählen (gesperrt -> Hinweis, keine Wahl).
function ctrl.selectStage(stageId: string)
	if not Worlds.isStage(stageId) then
		return
	end
	local world = Worlds.worldOf(stageId)
	if currentPortal ~= world then
		return
	end
	if isLocked(stageId) then
		ctrl.onLockedClicked(stageId)
		return
	end
	if requestKey(world) == stageId then
		return
	end
	-- Die höchste offene Etappe nicht fest merken: dann rückt die Wahl mit, wenn die nächste aufgeht.
	local unlocked = WorldLock.unlocked()
	local best = if unlocked ~= nil or not Worlds.enabled then Worlds.bestStage(unlocked, world) else nil
	chosenStage[world] = if best == stageId then nil else stageId
	refreshWindow()
end

function ctrl.getLuck(): any
	return luck
end

--- Sperre eines Portals für das Fenster: { locked, short, long, hint } oder nil (offen).
function ctrl.getLockInfo(portalId: string?): any
	if portalId == nil or not isLocked(portalId) then
		return nil
	end
	local have = WorldLock.worldLuck()
	if have == nil and type(luck) == "table" and type(luck.permanent) == "number" then
		have = luck.permanent
	end
	return {
		locked = true,
		short = WorldLock.lockedShort(portalId),
		long = WorldLock.lockedLong(portalId, have),
		hint = WorldLock.Worlds.texts.luckHint,
	}
end

--- Klick auf die Sperre im Fenster (oder Ziehen-Versuch an einem gesperrten Portal).
function ctrl.onLockedClicked(portalId: string)
	playSound("portalLocked")
	Hud.toast(lockedNotice(portalId), { color = C.bad })
end

function ctrl.hasFastOpen(): boolean
	return state.hasFastOpen
end

function ctrl.isFastMode(): boolean
	return state.hasFastOpen and fastMode
end

function ctrl.setFastMode(on: boolean)
	fastMode = on == true
	refreshWindow()
end

function ctrl.close()
	DrawUIController.close()
end

local function sendDraw(portalId: string)
	local remote = remotes.RequestDraw
	if remote == nil then
		Hud.toast("Verbindung zum Portal fehlt noch. Einen Moment bitte.")
		return
	end
	pendingUntil = os.clock() + Settings.pendingTimeoutSeconds
	lastRequestPortal = portalId
	remote:FireServer(portalId)
end

--- Zug genau einmal senden, sobald der (geschätzte) Cooldown vorbei ist.
local function queueDraw(portalId: string)
	if queuedDraw ~= nil then
		return
	end
	queuedDraw = task.delay(math.max(nextDrawAt - os.clock(), 0) + 0.03, function()
		queuedDraw = nil
		if os.clock() >= pendingUntil and not state.autoOpen then
			sendDraw(portalId)
		end
	end)
end

--- Gratis-Zug anfragen. Der Server prüft Cooldown, Inventar und Portal; hier nur Klick-Schutz.
--- mega fast-paced 08.12.2026: Welt-Portal -> gewählte Etappe (requestKey); Etappen-IDs gehen unverändert.
function ctrl.requestDraw(portalId: string?)
	local id = requestKey(portalId or currentPortal)
	if id == nil or Config.Portals.get(Worlds.worldOf(id)) == nil then
		return
	end
	if isLocked(id) then
		ctrl.onLockedClicked(id)
		return
	end
	if state.autoOpen then
		Hud.toast("Auto Open läuft. Stoppe es, um selbst zu ziehen.")
		return
	end
	local now = os.clock()
	if now < pendingUntil or queuedDraw ~= nil then
		return
	end
	local remaining = nextDrawAt - now
	if remaining > 0 then
		if remaining <= Settings.cooldownRetryMaxSeconds then
			queueDraw(id)
		end
		return
	end
	sendDraw(id)
end

--- Zustand des Ziehen-Knopfs (Fenster und "Nochmal ziehen" in der Show).
function ctrl.getDrawButtonState(portalId: string?): any
	local now = os.clock()
	local cooldown = math.max(state.cooldownSeconds or 1, 0.05)
	local remaining = math.max(nextDrawAt - now, 0)
	local progress = math.clamp(1 - remaining / cooldown, 0, 1)
	local per = state.cardsPerDraw or 1
	local sub = `{per} {if per == 1 then "Karte" else "Karten"} · gratis · alle {Gui.formatSeconds(cooldown)}`
	if remotes.RequestDraw == nil then
		return { enabled = false, label = "LÄDT …", againLabel = "Lädt …", sub = "Verbindung zum Portal", progress = 0 }
	end
	local shownPortal = requestKey(portalId or currentPortal)
	if shownPortal ~= nil and isLocked(shownPortal) then
		return {
			enabled = false,
			label = "GESPERRT",
			againLabel = "Gesperrt",
			sub = WorldLock.lockedShort(shownPortal),
			progress = 1,
		}
	end
	if state.autoOpen then
		return {
			enabled = false,
			label = "AUTO OPEN LÄUFT",
			againLabel = "Auto Open läuft",
			sub = "Stoppe Auto Open, um selbst zu ziehen.",
			progress = 1,
		}
	end
	if now < pendingUntil or queuedDraw ~= nil then
		return { enabled = false, label = "…", againLabel = "…", sub = sub, progress = progress }
	end
	if remaining > 0 then
		return {
			enabled = false,
			label = "ZIEHEN",
			againLabel = `Nochmal ({Gui.formatSeconds(remaining)})`,
			sub = `Bereit in {Gui.formatSeconds(remaining)}`,
			progress = progress,
			remaining = remaining,
		}
	end
	return { enabled = true, label = "ZIEHEN", againLabel = "Nochmal ziehen", sub = sub, progress = 1 }
end

function ctrl.setAutoOpen(on: boolean, requested: string?)
	if os.clock() < autoPendingUntil then
		return
	end
	-- mega fast-paced 08.12.2026: Welt-Portal -> gewählte Etappe (der Server meldet sie als autoPortal zurück)
	local portalId = requestKey(requested)
	if on and portalId ~= nil and isLocked(portalId) then
		ctrl.onLockedClicked(portalId)
		return
	end
	if on and not state.hasAutoOpen then
		ctrl.purchase("AutoOpen")
		return
	end
	local remote = remotes.SetAutoOpen
	if remote == nil then
		return
	end
	if on and portalId == nil then
		return
	end
	autoPendingUntil = os.clock() + Settings.autoPendingSeconds
	if on then
		remote:FireServer(true, portalId)
	else
		remote:FireServer(false)
	end
	refreshWindow()
	task.delay(Settings.autoPendingSeconds + 0.05, refreshWindow)
end

---------------------------------------------------------------------------
-- Chancen
---------------------------------------------------------------------------

--- Schlüssel einer Chancen-Antwort: Etappe (mega fast-paced 08.12.2026), sonst Portal. Wie OddsPanel.currentPortal().
local function oddsKeyOf(odds: any): string?
	if type(odds) ~= "table" then
		return nil
	end
	if type(odds.stage) == "string" then
		return odds.stage
	end
	return if type(odds.portal) == "string" then odds.portal else nil
end

--- portalId = Schlüssel der Anfrage (Etappe, Portal oder Welt-ID ohne Attribut).
local function applyOdds(portalId: string, odds: any)
	if windowOpen and requestKey(currentPortal) == portalId then
		PortalWindow.setOdds(odds)
	end
	local shown = OddsPanel.currentPortal()
	if oddsWanted == portalId then
		oddsWanted = nil
		OddsPanel.showPortal(odds)
	elseif shown ~= nil and (shown == portalId or shown == oddsKeyOf(odds)) then
		OddsPanel.updatePortal(odds)
	end
end

-- fetchOdds ist oben (vor refreshWindow) deklariert.
fetchOdds = function(portalId: string, force: boolean?)
	local cached = oddsCache[portalId]
	if cached then
		applyOdds(portalId, cached.data)
		local fresh = cached.luckTotal == luckTotal()
		if fresh and not force then
			return
		end
		local age = os.clock() - cached.at
		if age < Settings.oddsRefreshSeconds then
			if not oddsScheduled[portalId] then
				oddsScheduled[portalId] = true
				task.delay(Settings.oddsRefreshSeconds - age + 0.05, function()
					oddsScheduled[portalId] = nil
					fetchOdds(portalId, true)
				end)
			end
			return
		end
	end
	local remote = remotes.GetOdds
	if remote == nil or oddsFetching[portalId] then
		return
	end
	oddsFetching[portalId] = true
	task.spawn(function()
		local ok, odds = pcall(function()
			return remote:InvokeServer(portalId)
		end)
		oddsFetching[portalId] = nil
		if ok and type(odds) == "table" then
			oddsCache[portalId] = { data = odds, at = os.clock(), luckTotal = luckTotal() }
			applyOdds(portalId, odds)
		elseif oddsWanted == portalId then
			oddsWanted = nil
			Hud.toast("Die Chancen konnten nicht geladen werden. Versuch es nochmal.")
		end
	end)
end

function ctrl.openOdds(portalId: string?)
	-- mega fast-paced 08.12.2026: Welt-Portal -> Chancen der gewählten Etappe
	local id = requestKey(portalId or currentPortal)
	if id == nil then
		return
	end
	local cached = oddsCache[id]
	if cached then
		OddsPanel.showPortal(cached.data)
		fetchOdds(id, false)
	else
		oddsWanted = id
		fetchOdds(id, true)
	end
end

---------------------------------------------------------------------------
-- Käufe (nur Kauf-Fenster anfragen; der Server öffnet es und schreibt gut)
---------------------------------------------------------------------------

local PURCHASE_TEXT: { [string]: string } = {
	alreadyOwned = "Das hast du schon!",
	notConfigured = "Dieser Kauf ist noch nicht verfügbar.",
	unknownKey = "Diesen Kauf gibt es nicht.",
	notLoaded = "Dein Spielstand lädt noch. Einen Moment bitte.",
	notReady = "Einen Moment bitte, dann nochmal versuchen.",
	promptFailed = "Das Kauf-Fenster konnte nicht geöffnet werden.",
	rateLimited = "Nicht so schnell!",
}

local function invokePurchase(key: string, confirmedOdds: boolean)
	local remote = remotes.RequestPurchase
	if remote == nil then
		Hud.toast("Käufe sind gerade nicht verfügbar.")
		return
	end
	if purchaseBusy then
		return
	end
	purchaseBusy = true
	task.spawn(function()
		local ok, response = pcall(function()
			return remote:InvokeServer(key)
		end)
		purchaseBusy = false
		if not ok or type(response) ~= "table" then
			Hud.toast("Das hat nicht geklappt. Versuch es nochmal.")
			return
		end
		local code = response.code
		if code == "prompted" then
			return -- Roblox-Kauffenster ist offen; neuer Besitz kommt über Draw.State
		end
		if code == "simulated" then
			Hud.toast(if type(response.message) == "string" then response.message else "Kauf (Studio-Test) ausgeführt.", { color = C.good })
			return
		end
		if code == "oddsRequired" and type(response.odds) == "table" and not confirmedOdds then
			-- Chancen zeigen; erst nach "Kaufen" erneut fragen
			OddsPanel.showPurchase(response.odds, function()
				OddsPanel.hide()
				invokePurchase(key, true)
			end)
			return
		end
		local text = if type(response.message) == "string" and response.message ~= ""
			then response.message
			else PURCHASE_TEXT[tostring(code)] or "Das hat nicht geklappt. Versuch es nochmal."
		Hud.toast(text)
	end)
end

function ctrl.purchase(key: string)
	invokePurchase(key, false)
end

function ctrl.buySlots()
	ctrl.purchase("InventorySlots")
end

function ctrl.openInventory()
	DrawUIController.close()
	Reveal.closeAll()
	if not callController("MenuController", { "open", "openWindow" }, "Inventory") then
		if not callController("MenuController", { "openInventory" }) then
			Hud.toast("Das Inventar ist noch nicht verfügbar.")
		end
	end
end

---------------------------------------------------------------------------
-- Show-Rückmeldungen
---------------------------------------------------------------------------

function ctrl.stopMusic()
	Banners.stopMusic()
end

function ctrl.onCardRevealed(card: any)
	Banners.onCardRevealed(card)
end

local function overlayAction(actionName: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if OddsPanel.isOpen() then
		return Enum.ContextActionResult.Pass
	end
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	-- Controller: ist ein Knopf der Show ausgewählt, drückt A diesen Knopf (kein doppeltes Auslösen)
	-- STUDIO-TEST: Reihenfolge GuiService-Auswahl vs. ContextActionService mit Controller prüfen
	if input.KeyCode == Enum.KeyCode.ButtonA and GuiService.SelectedObject ~= nil then
		return Enum.ContextActionResult.Pass
	end
	if actionName == ACTION_PRIMARY then
		Reveal.primaryAction()
	else
		Reveal.secondaryAction()
	end
	return Enum.ContextActionResult.Sink
end

function ctrl.onRevealVisibleChanged(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(
			ACTION_PRIMARY,
			overlayAction,
			false,
			Enum.ContextActionPriority.High.Value + 10,
			Enum.KeyCode.Space,
			Enum.KeyCode.Return,
			Enum.KeyCode.ButtonA
		)
		ContextActionService:BindActionAtPriority(
			ACTION_SECONDARY,
			overlayAction,
			false,
			Enum.ContextActionPriority.High.Value + 10,
			Enum.KeyCode.Backspace,
			Enum.KeyCode.ButtonB
		)
	else
		ContextActionService:UnbindAction(ACTION_PRIMARY)
		ContextActionService:UnbindAction(ACTION_SECONDARY)
		if windowOpen and usingGamepad() then
			GuiService.SelectedObject = PortalWindow.getDrawButton()
		end
	end
end

---------------------------------------------------------------------------
-- Server-Nachrichten
---------------------------------------------------------------------------

local function applyState(s: any)
	if type(s) ~= "table" then
		return
	end
	state.loaded = true
	state.hasTripleOpen = s.hasTripleOpen == true
	state.hasFastOpen = s.hasFastOpen == true
	-- Münzen-Wirtschaft 08.12.2026: Auto-Ziehen aus der Spielzeit freigeschaltet (autoOpenUnlocked) gilt wie der
	-- Gamepass (kein Kauf-Dialog mehr, Chip zeigt An/Aus). Der Server prüft beim SetAutoOpen selbst.
	state.autoOpenUnlocked = s.autoOpenUnlocked == true
	state.hasAutoOpen = s.hasAutoOpen == true or state.autoOpenUnlocked
	state.hasLuck2x = s.hasLuck2x == true
	if type(s.cardsPerDraw) == "number" then
		state.cardsPerDraw = s.cardsPerDraw
	end
	if type(s.cooldownSeconds) == "number" then
		state.cooldownSeconds = s.cooldownSeconds
	end
	if type(s.nextDrawIn) == "number" then
		nextDrawAt = os.clock() + s.nextDrawIn
	end
	state.autoOpen = s.autoOpen == true
	state.autoPortal = if state.autoOpen and type(s.autoPortal) == "string" then s.autoPortal else nil
	if type(s.freeSlots) == "number" then
		state.freeSlots = s.freeSlots
	end
	refreshWindow()
	updateAutoChip()
end

local function applyLuck(breakdown: any)
	if type(breakdown) ~= "table" then
		return
	end
	local before = luckTotal()
	luck = breakdown
	if built then
		PortalWindow.setLuck(breakdown)
	end
	DrawUIController.LuckChanged:Fire(breakdown)
	if before ~= luckTotal() then
		-- Chancen hängen vom Glück ab: offene Anzeigen neu laden (gedrosselt)
		-- mega fast-paced 08.12.2026: Schlüssel = gewählte Etappe (OddsPanel meldet ebenfalls die Etappe)
		local key = requestKey(currentPortal)
		if windowOpen and key then
			fetchOdds(key, false)
		end
		local shown = OddsPanel.currentPortal()
		if shown and shown ~= key then
			fetchOdds(shown, false)
		end
	end
end

local function summary(cards: { any }): string?
	local best: any = nil
	for _, card in cards do
		if best == nil or (tonumber(card.rarityOrder) or 0) > (tonumber(best.rarityOrder) or 0) then
			best = card
		end
	end
	if best == nil then
		return nil
	end
	local variant = if type(best.variantName) == "string" and best.variant ~= "None" then `{best.variantName} ` else ""
	local text = `{variant}{best.name or best.dinoId} ({best.rarityName or best.rarity})`
	if #cards > 1 then
		return `Zuletzt {#cards} Karten, beste: {text}`
	end
	return `Zuletzt: {text}`
end

local function onResult(result: any)
	if type(result) ~= "table" then
		return
	end
	local source = result.source
	if source == "Draw" or source == "Auto" then
		pendingUntil = 0
		cooldownRetries = 0
		if type(result.nextDrawIn) == "number" then
			nextDrawAt = os.clock() + result.nextDrawIn
		end
	end
	if type(result.cooldownSeconds) == "number" then
		state.cooldownSeconds = result.cooldownSeconds
	end
	if type(result.freeSlots) == "number" then
		state.freeSlots = result.freeSlots
	end
	local cards = if type(result.cards) == "table" then result.cards else {}
	if #cards > 0 then
		PortalWindow.addFeed(cards)
	end
	if source == "Auto" then
		lastAutoText = summary(cards)
		updateAutoChip()
	end
	if not Reveal.push(result) then
		-- keine Show (kleiner Auto-Zug, Stau): eigene Ansagen dieser Karten sofort freigeben
		for _, card in cards do
			Banners.onCardRevealed(card)
		end
	end
	refreshWindow()
end

local function onNotice(notice: any)
	if type(notice) ~= "table" then
		return
	end
	local code = tostring(notice.code or "failed")
	local values = if type(notice.values) == "table" then notice.values else {}
	local message = if type(notice.message) == "string" and notice.message ~= ""
		then notice.message
		else (DrawConfig.messages[code] or DrawConfig.messages.failed)
	pendingUntil = 0
	if code == "cooldown" then
		-- kein Fehler: Zeit nachstellen und den Klick (wenn knapp) nachholen
		local retryIn = tonumber(values.retryIn)
		if retryIn then
			nextDrawAt = os.clock() + retryIn
			if
				lastRequestPortal
				and retryIn <= Settings.cooldownRetryMaxSeconds
				and not state.autoOpen
				and cooldownRetries < 2
			then
				cooldownRetries += 1
				queueDraw(lastRequestPortal)
				return
			end
		end
		Hud.toast(message)
		return
	end
	if code == "inventoryFull" or code == "partialDraw" then
		if code == "inventoryFull" then
			state.freeSlots = 0
			refreshWindow()
		end
		Hud.toast(message, {
			color = C.bad,
			actions = {
				{ text = "Verkaufen", fn = ctrl.openInventory },
				{ text = "Plätze kaufen", fn = ctrl.buySlots },
			},
		})
		return
	end
	if code == "portalLocked" then
		-- Server lehnt ein gesperrtes Portal ab (Ziehen, Auto Open, Pack)
		playSound("portalLocked")
		Hud.toast(message, { color = C.bad })
		refreshWindow()
		return
	end
	if code == "noAutoPass" then
		Hud.toast(message, { actions = { {
			text = "Auto Open holen",
			fn = function()
				ctrl.purchase("AutoOpen")
			end,
		} } })
		return
	end
	Hud.toast(message)
end

local function onAutoState(s: any)
	if type(s) ~= "table" then
		return
	end
	autoPendingUntil = 0
	state.autoOpen = s.enabled == true
	state.autoPortal = if state.autoOpen and type(s.portal) == "string" then s.portal else nil
	if not state.autoOpen then
		lastAutoText = nil
		if queuedDraw then
			pcall(task.cancel, queuedDraw)
			queuedDraw = nil
		end
	end
	if type(s.message) == "string" and s.message ~= "" then
		if s.reason == "autoStoppedFull" then
			Hud.toast(s.message, {
				color = C.bad,
				actions = {
					{ text = "Verkaufen", fn = ctrl.openInventory },
					{ text = "Plätze kaufen", fn = ctrl.buySlots },
				},
			})
		else
			Hud.toast(s.message, { color = if s.reason then C.bad else nil })
		end
	end
	refreshWindow()
	updateAutoChip()
end

local function onInventory(snapshot: any)
	if type(snapshot) ~= "table" then
		return
	end
	if type(snapshot.free) == "number" then
		state.freeSlots = snapshot.free
	end
	if type(snapshot.slots) == "number" then
		state.slots = snapshot.slots
	end
	refreshWindow()
end

---------------------------------------------------------------------------
-- Verbindung zum Server
---------------------------------------------------------------------------

local function connectDraw()
	local first = getRemote("event", "Draw", "Result")
	if first == nil then
		return -- Ordner "Draw" fehlt: keine weiteren 30-s-Wartezeiten
	end
	first.OnClientEvent:Connect(onResult)
	local notice = getRemote("event", "Draw", "Notice")
	if notice then
		notice.OnClientEvent:Connect(onNotice)
	end
	local autoState = getRemote("event", "Draw", "AutoOpenState")
	if autoState then
		autoState.OnClientEvent:Connect(onAutoState)
	end
	local stateEvent = getRemote("event", "Draw", "State")
	if stateEvent then
		stateEvent.OnClientEvent:Connect(applyState)
	end
	local luckEvent = getRemote("event", "Draw", "LuckUpdate")
	if luckEvent then
		luckEvent.OnClientEvent:Connect(applyLuck)
	end
	local announcement = getRemote("event", "Draw", "Announcement")
	if announcement then
		announcement.OnClientEvent:Connect(function(entry: any)
			Banners.handle(entry)
		end)
	end
	remotes.SetAutoOpen = getRemote("event", "Draw", "SetAutoOpen")
	remotes.GetOdds = getRemote("func", "Draw", "GetOdds")
	remotes.GetLuck = getRemote("func", "Draw", "GetLuck")
	remotes.GetState = getRemote("func", "Draw", "GetState")
	remotes.RequestDraw = getRemote("event", "Draw", "RequestDraw")
	refreshWindow()

	-- Anfangszustand (State kommt beim Laden des Profils auch von selbst)
	for _ = 1, 5 do
		local okState, s = pcall(function()
			return remotes.GetState and remotes.GetState:InvokeServer()
		end)
		if okState and type(s) == "table" then
			applyState(s)
			break
		end
		task.wait(3)
	end
	local okLuck, breakdown = pcall(function()
		return remotes.GetLuck and remotes.GetLuck:InvokeServer()
	end)
	if okLuck then
		applyLuck(breakdown)
	end
	local key = requestKey(currentPortal)
	if windowOpen and key then
		fetchOdds(key, true)
	end
end

local function connectOthers()
	task.spawn(function()
		remotes.RequestPurchase = getRemote("func", "Monetization", "RequestPurchase")
	end)
	task.spawn(function()
		local update = getRemote("event", "Inventory", "Update")
		if update then
			update.OnClientEvent:Connect(onInventory)
		end
	end)
end

local function registerZones()
	local folder = script.Parent
	local module = if folder then folder:WaitForChild("LobbyController", Settings.lobbyControllerWaitSeconds) else nil
	if module == nil or not module:IsA("ModuleScript") then
		warn("[DrawUI] LobbyController nicht gefunden – Portale öffnen nur über DrawUIController.open().")
		return
	end
	local ok, lobby = pcall(require, module :: ModuleScript)
	if not ok or type(lobby) ~= "table" or type((lobby :: any).onZone) ~= "function" then
		warn("[DrawUI] LobbyController.onZone fehlt – Portale öffnen nur über DrawUIController.open().")
		return
	end
	for _, id in Config.Portals.order do
		local portalId: string = id
		local okZone, err = pcall((lobby :: any).onZone, Settings.zonePrefix .. portalId, function(_zoneName: string, zone: Model?, _info: any?)
			local attribute = if zone then zone:GetAttribute("PortalId") else nil
			DrawUIController.open(if type(attribute) == "string" then attribute else portalId)
		end)
		if not okZone then
			warn(`[DrawUI] Anmeldung Zone {Settings.zonePrefix}{portalId} fehlgeschlagen: {err}`)
		end
	end
end

---------------------------------------------------------------------------
-- Eingabe (Tastatur / Controller) im Fenster
---------------------------------------------------------------------------

local function windowAction(actionName: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not windowOpen or Reveal.isVisible() then
		return Enum.ContextActionResult.Pass
	end
	if actionName == ACTION_DRAW then
		if OddsPanel.isOpen() then
			return Enum.ContextActionResult.Pass
		end
		ctrl.requestDraw(currentPortal)
	elseif actionName == ACTION_CLOSE then
		if OddsPanel.isOpen() then
			OddsPanel.hide()
		else
			DrawUIController.close()
		end
	elseif actionName == ACTION_ODDS then
		if OddsPanel.isOpen() then
			OddsPanel.hide()
		else
			ctrl.openOdds(currentPortal)
		end
	end
	return Enum.ContextActionResult.Sink
end

local function bindWindow(on: boolean)
	if on then
		local priority = Enum.ContextActionPriority.High.Value
		ContextActionService:BindActionAtPriority(ACTION_DRAW, windowAction, false, priority, Enum.KeyCode.ButtonX, Enum.KeyCode.Return)
		ContextActionService:BindActionAtPriority(ACTION_CLOSE, windowAction, false, priority, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
		ContextActionService:BindActionAtPriority(ACTION_ODDS, windowAction, false, priority, Enum.KeyCode.ButtonY)
	else
		ContextActionService:UnbindAction(ACTION_DRAW)
		ContextActionService:UnbindAction(ACTION_CLOSE)
		ContextActionService:UnbindAction(ACTION_ODDS)
	end
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function ensureBuilt(): boolean
	if built then
		return true
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui", 30)
	if playerGui == nil then
		return false
	end
	if built then
		return true
	end
	built = true
	Hud.init(playerGui)
	Banners.init(playerGui, ctrl)
	Reveal.init(playerGui, ctrl)
	PortalWindow.init(playerGui, ctrl)
	local oddsScreen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawOdds",
		DisplayOrder = Settings.displayOrder.odds,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	OddsPanel.init(oddsScreen)
	PortalWindow.setLuck(luck)
	refreshWindow()
	return true
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function DrawUIController.open(portalId: string)
	-- mega fast-paced 08.12.2026: auch eine Etappen-ID ("Jura_2") öffnet das Fenster ihrer Welt mit dieser Etappe
	local requestedStage: string? = nil
	if type(portalId) == "string" and Worlds.isStage(portalId) then
		requestedStage = portalId
		portalId = Worlds.worldOf(portalId)
	end
	if type(portalId) ~= "string" or Config.Portals.get(portalId) == nil then
		warn(`[DrawUI] Unbekanntes Portal: {portalId}`)
		return
	end
	if inBattle() then
		if built then
			Hud.toast("Während eines Kampfes kannst du nicht ziehen.")
		end
		return
	end
	if not ensureBuilt() then
		return
	end
	callController("MenuController", { "closeAll" })
	local switched = currentPortal ~= portalId
	-- Etappe: beim Öffnen (und beim Wechsel der Welt) wieder die höchste offene, ausser eine Etappe wurde verlangt
	-- oder Auto Open läuft in einer Etappe dieser Welt (dann diese).
	if requestedStage ~= nil then
		chosenStage[portalId] = requestedStage
	elseif switched or not windowOpen then
		local auto = state.autoPortal
		chosenStage[portalId] = if state.autoOpen and auto ~= nil and Worlds.isStage(auto) and Worlds.worldOf(auto) == portalId
			then auto
			else nil
	end
	currentPortal = portalId
	PortalWindow.setPortal(portalId)
	PortalWindow.setLuck(luck)
	local key = requestKey(portalId) or portalId
	shownOddsKey = key
	if oddsCache[key] then
		PortalWindow.setOdds(oddsCache[key].data)
	end
	refreshWindow()
	if isLocked(portalId) then
		playSound("portalLocked")
	end
	if not windowOpen then
		windowOpen = true
		PortalWindow.show(true)
		bindWindow(true)
		if windowStep == nil then
			windowStep = RunService.RenderStepped:Connect(function(dt: number)
				PortalWindow.update(dt)
			end)
		end
	end
	local shownOdds = OddsPanel.currentPortal()
	if switched and shownOdds ~= nil and Worlds.worldOf(shownOdds) ~= portalId then
		OddsPanel.hide()
	end
	fetchOdds(key, false)
	updateAutoChip()
	if usingGamepad() and not Reveal.isVisible() then
		GuiService.SelectedObject = PortalWindow.getDrawButton()
	end
end

function DrawUIController.close()
	if not windowOpen then
		return
	end
	windowOpen = false
	PortalWindow.show(false)
	bindWindow(false)
	if windowStep then
		windowStep:Disconnect()
		windowStep = nil
	end
	local screen = PortalWindow.getScreen()
	local selected = GuiService.SelectedObject
	if screen and selected and selected:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	updateAutoChip()
end

function DrawUIController.isOpen(): boolean
	return windowOpen
end

--- Chancen-Anzeige eines Portals (z. B. aus einem Shop- oder Lexikon-Fenster).
function DrawUIController.showOdds(portalId: string)
	-- mega fast-paced 08.12.2026: Welt-ID (gewählte bzw. höchste offene Etappe) oder Etappen-ID
	if type(portalId) ~= "string" or Config.Portals.get(Worlds.worldOf(portalId)) == nil then
		return
	end
	if not ensureBuilt() then
		return
	end
	ctrl.openOdds(portalId)
end

function DrawUIController.getLuck(): any
	return luck
end

---------------------------------------------------------------------------
-- Lebenszyklus (Main.client.luau)
---------------------------------------------------------------------------

function DrawUIController:Init()
	-- nichts, das wartet: alles in Start
end

function DrawUIController:Start()
	if not ensureBuilt() then
		warn("[DrawUI] PlayerGui fehlt – Zieh-UI nicht aufgebaut.")
		return
	end
	task.spawn(connectDraw)
	connectOthers()
	task.spawn(registerZones)

	local function onBattleChanged()
		local on = inBattle()
		if on then
			DrawUIController.close()
			OddsPanel.hide()
		end
		Reveal.setPaused(on)
		updateAutoChip()
	end
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(onBattleChanged)
	-- Welten-System: Welt geht auf oder Welten-Glück ändert sich -> Sperre im Fenster neu zeichnen
	WorldLock.onChanged(refreshWindow)
	if inBattle() then
		onBattleChanged()
	end
end

return DrawUIController
