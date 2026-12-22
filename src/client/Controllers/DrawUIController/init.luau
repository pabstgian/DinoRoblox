--!strict
--[[
	DrawUIController (Agent 25, Welle 3) – Zieh-Show, Ansagen und Auto Open der Eier.

	Umbau "Eier statt Packs" (09.12.2026): Es gibt kein Gratis-Ziehen und kein Portal-Fenster mehr. Gezogen wird nur
	über Eier (Config/Eggs.luau, 1 Ei = 1 Dino), gekauft im Eier-Reiter des Shops (MenuController/Windows/Shop.luau)
	oder an einem Ei-Prompt der neuen Lobby (LobbyAction "EggBuy", MenuController). Dieser Controller zeigt weiter das
	Aufdecken (Reveal), die Server-Ansagen (Banners), Hinweise (Hud) und den Auto-Open-Chip. Keine Zonen
	"Portal_<id>" mehr (früher registerZones).

	Öffentlich (Vertrag, docs/NEUBAU_BESTAND.md):
	    DrawUIController.open(id)            öffnet den Eier-Reiter des Shops: Zeitalter ("Jura"), alte Etappe
	                                         ("Jura_2") oder Ei ("Jura_5", dann gleich mit dem Ei-Fenster)
	    DrawUIController.close()             schliesst die Chancen-Anzeige (kein eigenes Fenster mehr)
	    DrawUIController.isOpen(): boolean   immer false (kein eigenes Vollbild-Fenster mehr)
	    DrawUIController.showOdds(id)        Ei-Fenster mit Chancen (Ei-ID) bzw. Eier-Reiter (Zeitalter)
	    DrawUIController.getLuck(): any?     letzte Glück-Aufschlüsselung vom Server (oder nil)
	    DrawUIController.LuckChanged         Signal (:Connect(fn(breakdown)))
	    DrawUIController.AutoChanged         Signal: Auto-Open-Zustand neu (16.12.2026, Knopf am Ei im EggPreviewController)
	16.12.2026 (Wunsch des Nutzers): Während die Enthüllung offen ist, steht die Figur still (Abschnitt
	"Bewegungssperre") und der Ei-Prompt öffnet nichts. Auto Open stoppt, sobald man vom Ei weggeht.
	Neu (Eier):
	    DrawUIController.getState(): table   Gamepässe, Auto Open (autoEgg), Inventar (für den Shop)
	    DrawUIController.setAutoOpen(on, eggId?)   Auto-Kauf dieses Eis an/aus (ohne Pass: Kauf-Fenster)
	    DrawUIController.buyEgg(eggId, count?)     Ei direkt öffnen (Tribüne: E = 1, T = 3), 10.12.2026
	    DrawUIController.hasTripleOpen(): boolean  Triple Open vorhanden (Server-Stand)

	Remotes (System "Draw", Vertrag mit DrawService, Brief "Eier statt Packs"):
	    Result (Karten, source "Pack"/"Auto"/"PackReward", packId = Ei-ID, packName), Notice, AutoOpenState, State,
	    LuckUpdate, Announcement, SetAutoOpen(enabled, eggId?), BuyPack(eggId, count) (nur "Nochmal öffnen" in der
	    Show), GetLuck, GetState. RequestDraw und GetOdds nutzt der Client nicht mehr.
	Auto Open: Der Server meldet das Ei in AutoOpenState/State; gelesen werden (der Reihe nach) eggId, egg, autoEgg,
	packId, autoPortal, portal (alter Server: Portal/Etappe).

	Der Server entscheidet alles mit Wert (Preis, Karten, Glück, Gamepässe). Der Client sendet nur Anfragen und zeigt
	an, was der Server schickt.

	TEILE
	    Settings.luau     alle offenen Werte (Zeiten, Farben, Sounds, Grenzen)
	    Gui.luau          kleine UI-Hilfen (Instanzen, Knöpfe, Tweens, Maid, Signal, Sounds)
	    Fx.luau           2D-Effekte (Partikel, Strahlen, Blitze, Schockwellen, Kamera-Wackeln, Meteor)
	    CardView.luau     Karte mit 3D-Dino (ViewportFrame, DinoBuilder), Werten und Umdrehen
	    RarityShow.luau   die 7 Seltenheits-Animationen
	    VariantFx.luau    Varianten-Effekt obendrauf (Gold, Diamant, Schatten, Neon, Galaxie, Regenbogen)
	    Reveal.luau       Bühne: Warteschlange, Überspringen, Schnell-Modus, mehrere Karten, "Nochmal öffnen"
	    Banners.luau      Server-Ansagen für alle, Secret-Strahl und Musik-Stopp
	    Hud.luau          Hinweise (Toasts) und Auto-Open-Anzeige
	    OddsPanel.luau    Chancen-Tabelle vor Gamepass-Käufen (Monetization "oddsRequired")
	    PortalWindow.luau veraltet (09.12.2026), wird nicht mehr geladen

	Doku: docs/systeme/DrawUI.md
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local Eggs = require(Shared:WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript)

local Settings = require(script:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script:WaitForChild("Gui") :: ModuleScript)
local Hud = require(script:WaitForChild("Hud") :: ModuleScript)
local Banners = require(script:WaitForChild("Banners") :: ModuleScript)
local Reveal = require(script:WaitForChild("Reveal") :: ModuleScript)
local OddsPanel = require(script:WaitForChild("OddsPanel") :: ModuleScript)
local AdLuck = require(script:WaitForChild("AdLuck") :: ModuleScript) :: any
local WorldLock = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)

local C = Settings.colors
local DrawConfig = Config.Draw

local localPlayer = Players.LocalPlayer

local DrawUIController = {}

--- Signal: neue Glück-Aufschlüsselung vom Server (Draw.LuckUpdate / GetLuck).
DrawUIController.LuckChanged = Gui.signal()
--- 16.12.2026: Signal: Auto-Open-Zustand geändert (Server-Antwort, Klick, Wartezeit). Ohne Argumente.
DrawUIController.AutoChanged = Gui.signal()

---------------------------------------------------------------------------
-- Zustand (nur Anzeige; die Wahrheit liegt beim Server)
---------------------------------------------------------------------------

local remotes: { [string]: any } = {}
local built = false

local state = {
	loaded = false,
	hasTripleOpen = false,
	hasFastOpen = false,
	hasAutoOpen = false,
	autoOpenUnlocked = false,
	hasLuck2x = false,
	cardsPerDraw = DrawConfig.cardsPerDraw :: number,
	autoOpen = false,
	--- Ei, das Auto Open gerade kauft (alter Server: Portal/Etappe).
	autoEgg = nil :: string?,
	freeSlots = nil :: number?,
	slots = nil :: number?,
}

--- Kauf-Abstand (os.clock()): ab wann der Server den nächsten Ei-Kauf annimmt (Schätzung, nur für "Nochmal öffnen").
local nextBuyAt = 0
local buyCooldown = 1.5
--- Klick-Schutz "Nochmal öffnen": bis dahin keine neue Anfrage (Antwort steht aus).
local pendingUntil = 0
local autoPendingUntil = 0
local fastMode = Settings.fastModeDefault == true
local luck: any = nil
local lastAutoText: string? = nil
local purchaseBusy = false

local ACTION_PRIMARY = "DrawUI_RevealPrimary"
local ACTION_SECONDARY = "DrawUI_RevealSecondary"

--- Notice-Codes eines Ei-Kaufs, die "Verkaufen / Plätze kaufen" anbieten.
local FULL_CODES = { inventoryFull = true, packFull = true, partialDraw = true }
--- Notice-Codes einer Sperre (Ei oder Zeitalter): Sound "portalLocked".
local LOCK_CODES = { eggLocked = true, portalLocked = true, ageLocked = true }

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

--- Name eines Eis ("Knochenbrecher-Ei"), sonst Zeitalter/Portal, sonst die ID.
local function eggName(id: string?): string
	if id == nil then
		return "Egg"
	end
	local egg = Eggs.get(id)
	if egg ~= nil then
		-- in einer Drachen-Arena heisst das Ei wie auf dem Schild (Config/DragonEggs)
		local DragonEggs = require(Shared.Config.DragonEggs) :: any
		return DragonEggs.displayName(localPlayer:GetAttribute("InDrachenwelt"), id) or egg.displayName
	end
	return WorldLock.portalName(id)
end

--- Ei-ID aus einem Zustand des Servers (siehe Kopf: eggId, egg, autoEgg, packId, autoPortal, portal).
local function autoKeyOf(s: any): string?
	for _, field in { "eggId", "egg", "autoEgg", "packId", "autoPortal", "portal" } do
		local value = s[field]
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	return nil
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

--- Eier-Reiter des Shops öffnen (MenuController). args: { age?, egg?, odds? }.
local function openEggShop(args: { [string]: any }?): boolean
	local merged: { [string]: any } = { tab = "packs" }
	if args then
		for key, value in args do
			merged[key] = value
		end
	end
	return callController("MenuController", { "open" }, "Shop", merged)
end

--- Config/Packs (Agent B, Adapter über Eggs), verzögert und in pcall geladen. false = nicht ladbar.
local packsConfig: any = nil
local function getPacks(): any
	if packsConfig == nil then
		packsConfig = false
		local module = Shared:WaitForChild("Config"):FindFirstChild("Packs")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then
				packsConfig = result
			end
		end
	end
	return if packsConfig == false then nil else packsConfig
end

--- Kauf-Abstand laut Config/Packs (Packs.purchaseCooldown), sonst Draw.State bzw. 1,5 s.
local function purchaseCooldown(): number
	local packs = getPacks()
	if type(packs) == "table" and type(packs.purchaseCooldown) == "function" then
		local ok, value = pcall(packs.purchaseCooldown, state.hasFastOpen)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	return buyCooldown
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

local function updateAutoChip()
	-- 16.12.2026: Auto-Open-Knopf am Ei (EggPreviewController) neu zeichnen
	DrawUIController.AutoChanged:Fire()
	if not built then
		return
	end
	if state.autoOpen and not inBattle() then
		Hud.setAuto({
			portalName = eggName(state.autoEgg),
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
		autoOpen = state.autoOpen,
		autoEgg = state.autoEgg,
		--- veraltet: wie autoEgg (alte Leser)
		autoPortal = state.autoEgg,
		autoPending = false, -- 21.12.2026: kein Warte-Zustand mehr, der Knopf schaltet sofort um (setAutoOpen)
		autoName = if state.autoEgg then eggName(state.autoEgg) else nil,
		freeSlots = state.freeSlots,
		slots = state.slots,
	}
end

function ctrl.getLuck(): any
	return luck
end

function ctrl.hasFastOpen(): boolean
	return state.hasFastOpen
end

function ctrl.isFastMode(): boolean
	return state.hasFastOpen and fastMode
end

function ctrl.hasAutoOpen(): boolean
	return state.hasAutoOpen
end

function ctrl.isAutoOpen(): boolean
	return state.autoOpen
end

--- 22.12.2026: Auto-Ei ist fertig gezeigt, der Server kauft das nächste.
function ctrl.autoShown()
	if remotes.AutoShown then
		remotes.AutoShown:FireServer()
	end
end

function ctrl.setFastMode(on: boolean)
	fastMode = on == true
	Reveal.refreshBar()
end

function ctrl.close()
	DrawUIController.close()
end

--- Ei kaufen (nur "Nochmal öffnen" in der Show; der Shop schickt selbst). Der Server prüft alles.
local function buyEgg(eggId: string, count: number)
	local remote = remotes.BuyPack
	if remote == nil then
		Hud.toast("The egg shop is not connected yet. One moment please.")
		return
	end
	pendingUntil = os.clock() + Settings.pendingTimeoutSeconds
	if count > 1 then
		remote:FireServer(eggId, count)
	else
		remote:FireServer(eggId)
	end
end

local function showEggLock(egg: Eggs.EggInfo)
	if WorldLock.isAgeOpen(egg.age) then
		local fight = WorldLock.fight(egg.age, egg.unlockStep)
		if fight and type(fight.name) == "string" and fight.name ~= "" then
			Hud.toast(fight.name, {
				locked = true,
				detail = `{require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(egg.age)} · {WorldLock.fightLabel(egg.age, egg.unlockStep, false)}`,
			})
			return
		end
	end
	Hud.toast(WorldLock.eggLockText(egg.id, true), { locked = true })
end

--[[
	"Nochmal öffnen" in der Show (Reveal.again): dasselbe Ei mit derselben Anzahl nochmal kaufen. Früher Gratis-Zug am
	Portal. Kein Ei (alter Aufruf mit Portal/Zeitalter): Eier-Reiter öffnen.
]]
function ctrl.requestDraw(key: string?, count: number?)
	local egg = if key then Eggs.get(key) else nil
	if egg == nil then
		Reveal.closeAll()
		openEggShop({ age = WorldLock.ageOf(key) })
		return
	end
	if not WorldLock.isEggUnlocked(egg.id) then
		playSound("portalLocked")
		showEggLock(egg)
		return
	end
	if state.autoOpen then
		Hud.toast("Auto Open is running. Stop it to buy yourself.")
		return
	end
	local now = os.clock()
	if now < pendingUntil or now < nextBuyAt then
		return
	end
	local wanted = math.clamp(math.floor(tonumber(count) or 1), 1, 3)
	if wanted > 1 and not state.hasTripleOpen then
		wanted = 1
	end
	buyEgg(egg.id, wanted)
end

--- Zustand des Knopfs "Nochmal öffnen" (Reveal). key = Ei-ID.
function ctrl.getDrawButtonState(key: string?): any
	local now = os.clock()
	local cooldown = math.max(purchaseCooldown(), 0.05)
	local remaining = math.max(nextBuyAt - now, 0)
	local progress = math.clamp(1 - remaining / cooldown, 0, 1)
	if remotes.BuyPack == nil then
		return { enabled = false, againLabel = "Loading …", againIcon = "🥚", progress = 0 }
	end
	local egg = if key then Eggs.get(key) else nil
	if egg ~= nil and not WorldLock.isEggUnlocked(egg.id) then
		return { enabled = false, againLabel = "Locked", againIcon = "🔒", progress = 1 }
	end
	if state.autoOpen then
		return { enabled = false, againLabel = "Auto Open is running", againIcon = "🥚", progress = 1 }
	end
	if now < pendingUntil then
		return { enabled = false, againLabel = "…", againIcon = "🥚", progress = progress }
	end
	if remaining > 0 then
		return {
			enabled = false,
			againLabel = `Again ({Gui.formatSeconds(remaining)})`,
			againIcon = "🥚",
			progress = progress,
			remaining = remaining,
		}
	end
	return { enabled = true, againLabel = "Open again", againIcon = "🥚", progress = 1 }
end

--- Auto Open (Auto-Kauf) eines Eis an/aus. Ohne Pass: Kauf-Fenster. Der Server prüft alles.
function ctrl.setAutoOpen(on: boolean, eggId: string?)
	if os.clock() < autoPendingUntil and state.autoOpen == on and (not on or state.autoEgg == eggId) then
		return -- schon unterwegs
	end
	if on then
		local egg = if eggId then Eggs.get(eggId) else nil
		if egg == nil then
			return
		end
		if not WorldLock.isEggUnlocked(egg.id) then
			playSound("portalLocked")
			showEggLock(egg)
			return
		end
		if not state.hasAutoOpen then
			ctrl.purchase("AutoOpen")
			return
		end
	end
	local remote = remotes.SetAutoOpen
	if remote == nil then
		Hud.toast("Auto Open is not available right now.")
		return
	end
	local mark = os.clock() + Settings.autoPendingSeconds
	autoPendingUntil = mark
	if on then
		remote:FireServer(true, eggId)
	else
		remote:FireServer(false)
	end
	-- 21.12.2026 (Wunsch des Nutzers): sofort AN bzw. AUS zeigen; die Antwort des Servers (onAutoState) korrigiert das
	state.autoOpen = on
	state.autoEgg = if on then eggId else nil
	if not on then
		lastAutoText = nil
	end
	Reveal.refreshBar()
	updateAutoChip()
	if on then
		task.delay(4, function()
			if autoPendingUntil == mark and state.autoOpen then -- keine Antwort: läuft nicht
				autoPendingUntil = 0
				state.autoOpen = false
				state.autoEgg = nil
				Reveal.refreshBar()
				updateAutoChip()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Käufe (nur Kauf-Fenster anfragen; der Server öffnet es und schreibt gut)
---------------------------------------------------------------------------

local PURCHASE_TEXT: { [string]: string } = {
	alreadyOwned = "You already have this!",
	notConfigured = "This purchase is not available yet.",
	unknownKey = "This purchase does not exist.",
	notLoaded = "Your save is still loading. One moment please.",
	notReady = "One moment please, then try again.",
	promptFailed = "The purchase window could not be opened.",
	rateLimited = "Not so fast!",
}

local function invokePurchase(key: string, confirmedOdds: boolean)
	local remote = remotes.RequestPurchase
	if remote == nil then
		Hud.toast("Purchases are not available right now.")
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
			Hud.toast("That didn't work. Try again.")
			return
		end
		local code = response.code
		if code == "prompted" then
			return -- Roblox-Kauffenster ist offen; neuer Besitz kommt über Draw.State
		end
		if code == "simulated" then
			Hud.toast(if type(response.message) == "string" then response.message else "Purchase (Studio test) done.", { color = C.good })
			return
		end
		if code == "oddsRequired" and type(response.odds) == "table" and not confirmedOdds then
			-- Chancen zeigen; erst nach "Kaufen" erneut fragen
			-- 22.12.2026: dieselbe Tafel wie im Shop (OddsPanel nur als Ersatz)
			local function buy()
				OddsPanel.hide()
				invokePurchase(key, true)
			end
			if not callController("MenuController", { "showOdds" }, response.odds, buy) then
				OddsPanel.showPurchase(response.odds, buy)
			end
			return
		end
		local text = if type(response.message) == "string" and response.message ~= ""
			then response.message
			else PURCHASE_TEXT[tostring(code)] or "That didn't work. Try again."
		Hud.toast(text)
	end)
end

function ctrl.purchase(key: string)
	invokePurchase(key, false)
end

function ctrl.buySlots()
	ctrl.purchase("InventoryPlus") -- 20.12.2026: +500 Plätze, mehrmals kaufbar
end

function ctrl.openInventory()
	Reveal.closeAll()
	if not callController("MenuController", { "open", "openWindow" }, "Inventory") then
		if not callController("MenuController", { "openInventory" }) then
			Hud.toast("The inventory is not available yet.")
		end
	end
end

function ctrl.openEggShop()
	Reveal.closeAll()
	if not openEggShop(nil) then
		Hud.toast("The shop is not available yet.")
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

---------------------------------------------------------------------------
-- Bewegungssperre während der Enthüllung (16.12.2026, Wunsch des Nutzers)
---------------------------------------------------------------------------
--[[
	Solange die Bühne (Reveal) offen ist, kann die Figur weder laufen noch springen. Gleicher Weg wie im Kampf
	(BattleUIController.setControls): Steuerung des PlayerModule aus (Tastatur, Controller, Handy-Stick und
	Sprung-Knopf), Figur sofort anhalten. Dazu sind alle ProximityPrompts aus (der Ei-Prompt E/T kann kein weiteres
	Ei kaufen) und bleiben nach dem Schliessen noch Settings.promptGraceSeconds für Ei-Käufe gesperrt.
	Freigabe: sobald die Bühne zu ist (auch nach Fehler, "Weiter", closeAll, Kampf-Pause), beim Tod (die neue Figur
	wird nur wieder gesperrt, wenn die Show noch läuft) und über die Prüfschleife in Start (Sperre ohne offene Bühne
	= sofort lösen). Im Kampf gibt nur der Kampf die Steuerung frei (BattleUIController).
]]
local moveLocked = false
local promptsWereEnabled: boolean? = nil
local promptBlockedUntil = 0

local function playerControls(): any
	local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	local module = if playerScripts then playerScripts:FindFirstChild("PlayerModule") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controls = pcall(function()
		return (require :: any)(module):GetControls()
	end)
	return if ok then controls else nil
end

local function applyControls(enabled: boolean)
	local controls = playerControls()
	if controls == nil then
		return
	end
	pcall(function()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

local function haltCharacter()
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid:Move(Vector3.zero)
		humanoid.Jump = false
	end
end

local function setMoveLock(on: boolean)
	if on == moveLocked then
		return
	end
	moveLocked = on
	if on then
		applyControls(false)
		haltCharacter()
		if promptsWereEnabled == nil then
			promptsWereEnabled = ProximityPromptService.Enabled
			ProximityPromptService.Enabled = false
		end
	else
		promptBlockedUntil = os.clock() + Settings.promptGraceSeconds
		if promptsWereEnabled ~= nil then
			ProximityPromptService.Enabled = promptsWereEnabled
			promptsWereEnabled = nil
		end
		if not inBattle() then
			applyControls(true)
		end
	end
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
	setMoveLock(on) -- 16.12.2026: Figur steht still, solange die Bühne offen ist
	AdLuck.setWanted(on) -- 22.12.2026: "Watch Ad for 2x Luck" rechts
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
	-- Münzen-Wirtschaft 08.12.2026: Auto Open aus der Spielzeit freigeschaltet (autoOpenUnlocked) gilt wie der
	-- Gamepass (kein Kauf-Dialog). Der Server prüft beim SetAutoOpen selbst.
	state.autoOpenUnlocked = s.autoOpenUnlocked == true
	state.hasAutoOpen = s.hasAutoOpen == true or state.autoOpenUnlocked
	state.hasLuck2x = s.hasLuck2x == true
	if type(s.cardsPerDraw) == "number" then
		state.cardsPerDraw = s.cardsPerDraw
	end
	-- Eier statt Packs 09.12.2026: State meldet den Kauf-Abstand als cooldownSeconds (GetPacks: purchaseCooldownSeconds)
	local cooldown = tonumber(s.purchaseCooldownSeconds) or tonumber(s.cooldownSeconds)
	if cooldown ~= nil and cooldown > 0 then
		buyCooldown = cooldown
	end
	state.autoOpen = s.autoOpen == true
	state.autoEgg = if state.autoOpen then autoKeyOf(s) else nil
	if type(s.freeSlots) == "number" then
		state.freeSlots = s.freeSlots
	end
	Reveal.refreshBar()
	updateAutoChip()
end

local function applyLuck(breakdown: any)
	if type(breakdown) ~= "table" then
		return
	end
	luck = breakdown
	DrawUIController.LuckChanged:Fire(breakdown)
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
		return `Last: {#cards} dinos, best: {text}`
	end
	return `Last: {text}`
end

local function onResult(result: any)
	if type(result) ~= "table" then
		return
	end
	local source = result.source
	if source == "Pack" or source == "Auto" or source == "Draw" then
		pendingUntil = 0
		local wait = tonumber(result.nextDrawIn) or tonumber(result.nextBuyIn) or purchaseCooldown()
		nextBuyAt = os.clock() + math.max(wait, 0)
	end
	if type(result.freeSlots) == "number" then
		state.freeSlots = result.freeSlots
	end
	local cards = if type(result.cards) == "table" then result.cards else {}
	if source == "Auto" then
		lastAutoText = summary(cards)
		updateAutoChip()
	end
	if not Reveal.push(result) then
		-- keine Show (kleiner Auto-Kauf, Stau): eigene Ansagen dieser Karten sofort freigeben
		for _, card in cards do
			Banners.onCardRevealed(card)
		end
		if source == "Auto" then
			ctrl.autoShown()
		end
	end
end

local function onNotice(notice: any)
	if type(notice) ~= "table" then
		return
	end
	local code = tostring(notice.code or "failed")
	local message = if type(notice.message) == "string" and notice.message ~= ""
		then notice.message
		else (DrawConfig.messages[code] or DrawConfig.messages.failed)
	pendingUntil = 0
	if code == "cooldown" or code == "tooFast" then
		-- kein echter Fehler: Kauf-Abstand nachstellen, keine Meldung (der Knopf zeigt die Restzeit)
		local values = if type(notice.values) == "table" then notice.values else {}
		local retryIn = tonumber(values.retryIn)
		if retryIn then
			nextBuyAt = os.clock() + retryIn
		end
		if code == "tooFast" then
			Hud.toast(message)
		end
		return
	end
	if code == "noFreeDraw" then
		-- Eier statt Packs 09.12.2026: Gratis-Ziehen gibt es nicht mehr (alter Knopf, Tutorial, Makro)
		Hud.toast(message, { actions = { { text = "🥚 Open eggs", fn = ctrl.openEggShop } } })
		return
	end
	if FULL_CODES[code] then
		if code == "inventoryFull" then
			state.freeSlots = 0
			-- Die beiden Knöpfe erklären die Optionen bereits. Eigene Servertexte bleiben erhalten.
			if message == DrawConfig.messages.inventoryFull then
				message = "Your inventory is full!"
			end
		end
		Hud.toast(message, {
			color = C.bad,
			actions = {
				{ text = "Sell", fn = ctrl.openInventory },
				{ text = "Buy slots", fn = ctrl.buySlots },
			},
		})
		return
	end
	if LOCK_CODES[code] then
		playSound("portalLocked")
		Hud.toast(message, { locked = true })
		return
	end
	if code == "noAutoPass" then
		Hud.toast(message, { actions = { {
			text = "Get Auto Open",
			fn = function()
				ctrl.purchase("AutoOpen")
			end,
		} } })
		return
	end
	if code == "noTriplePass" then
		Hud.toast(message, { actions = { {
			text = "Get Triple Open",
			fn = function()
				ctrl.purchase("TripleOpen")
			end,
		} } })
		return
	end
	Hud.toast(message, { color = if code == "insufficientFunds" then C.bad else nil })
end

local function onAutoState(s: any)
	if type(s) ~= "table" then
		return
	end
	autoPendingUntil = 0
	state.autoOpen = s.enabled == true
	state.autoEgg = if state.autoOpen then autoKeyOf(s) else nil
	if not state.autoOpen then
		lastAutoText = nil
	end
	if type(s.message) == "string" and s.message ~= "" then
		if s.reason == "autoStoppedFull" then
			Hud.toast(s.message, {
				color = C.bad,
				actions = {
					{ text = "Sell", fn = ctrl.openInventory },
					{ text = "Buy slots", fn = ctrl.buySlots },
				},
			})
		else
			Hud.toast(s.message, { color = if s.reason then C.bad else nil })
		end
	end
	Reveal.refreshBar()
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
	remotes.AutoShown = getRemote("event", "Draw", "AutoShown")
	remotes.BuyPack = getRemote("event", "Draw", "BuyPack")
	remotes.GetLuck = getRemote("func", "Draw", "GetLuck")
	remotes.GetState = getRemote("func", "Draw", "GetState")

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
	local oddsScreen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawOdds",
		DisplayOrder = Settings.displayOrder.odds,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	OddsPanel.init(oddsScreen)
	return true
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

--[[
	Früher: Portal-Fenster öffnen. Jetzt: Eier-Reiter des Shops (MenuController) für das Zeitalter der ID. Eine Ei-ID
	öffnet gleich das Ei-Fenster (Chancen, Inhalt, Kaufen). Rückgabe true, wenn der Shop aufging.
]]
function DrawUIController.open(id: string?): boolean
	if inBattle() then
		if built then
			Hud.toast("You can't open eggs during a battle.")
		end
		return false
	end
	local egg = if type(id) == "string" then Eggs.get(id) else nil
	local age = if egg then egg.age else WorldLock.ageOf(id)
	local opened = openEggShop({ age = age, egg = if egg then egg.id else nil })
	if not opened and built then
		Hud.toast("The shop is not available yet.")
	end
	return opened
end

--- Kein eigenes Fenster mehr: schliesst nur die Chancen-Anzeige (Gamepass-Kauf).
function DrawUIController.close()
	if built and OddsPanel.isOpen() then
		OddsPanel.hide()
	end
end

--- Immer false: die Zieh-UI hat kein eigenes Vollbild-Fenster mehr (Shop = MenuController).
function DrawUIController.isOpen(): boolean
	return false
end

--- Ei-Fenster mit Chancen (Ei-ID) bzw. Eier-Reiter (Zeitalter).
function DrawUIController.showOdds(id: string)
	if type(id) ~= "string" then
		return
	end
	local egg = Eggs.get(id)
	openEggShop({ age = if egg then egg.age else WorldLock.ageOf(id), egg = if egg then egg.id else nil, odds = true })
end

function DrawUIController.getLuck(): any
	return luck
end

--- Zustand für andere Fenster (Shop): Gamepässe, Auto Open (autoEgg, autoName), Inventar.
function DrawUIController.getState(): any
	return ctrl.getState()
end

--[[
	Ei direkt öffnen (10.12.2026, Ei-Prompt der Tribüne: E = 1, T = 3). Gleiche Prüfungen wie "Nochmal öffnen"
	(gesperrt, Auto Open, Kauf-Abstand, 3 nur mit Triple Open); der Server prüft alles noch einmal (Draw.BuyPack).
]]
function DrawUIController.buyEgg(eggId: string, count: number?)
	if inBattle() then
		if built then
			Hud.toast("You can't open eggs during a battle.")
		end
		return
	end
	if type(eggId) ~= "string" or Eggs.get(eggId) == nil or not ensureBuilt() then
		return
	end
	-- 16.12.2026 (Wunsch des Nutzers, Doppel-Öffnen): Solange die Enthüllung offen ist und kurz danach öffnet der
	-- Ei-Prompt nichts. Früher kaufte E während der Show (oder beim Weiterdrücken) schon das nächste Ei, sobald der
	-- Kauf-Abstand (1,5 s) um war.
	if Reveal.isVisible() or os.clock() < promptBlockedUntil then
		return
	end
	ctrl.requestDraw(eggId, count or 1)
end

--- 19.12.2026: true, solange ein Ei gekauft wird, sich öffnet oder eine Show wartet ("Neu im Lexikon" wartet darauf).
function DrawUIController.isRevealBusy(): boolean
	return built and (Reveal.isBusy() or os.clock() < pendingUntil)
end

--- Hat der Spieler Triple Open (Gamepass oder Zeit-Boost)? Stand vom Server (Draw-Zustand).
function DrawUIController.hasTripleOpen(): boolean
	return state.hasTripleOpen == true
end

--- Auto Open (Auto-Kauf) eines Eis an/aus (Shop). Ohne Pass öffnet sich das Kauf-Fenster.
function DrawUIController.setAutoOpen(on: boolean, eggId: string?)
	if not ensureBuilt() then
		return
	end
	ctrl.setAutoOpen(on == true, eggId)
end

--- Gamepass-Kauf über Monetization.RequestPurchase (mit Chancen-Pflicht, OddsPanel). Für den Shop.
function DrawUIController.purchase(key: string)
	if not ensureBuilt() then
		return
	end
	ctrl.purchase(key)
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
	-- Auto Open wartet, solange das Werbevideo läuft: die nächsten Eier haben dann schon das Glück
	AdLuck.onWatching = function(on: boolean)
		if not on then
			Reveal.setPaused(inBattle())
		elseif ctrl.isAutoOpen() then
			Reveal.setPaused(true)
		end
	end

	local function onBattleChanged()
		local on = inBattle()
		if on then
			OddsPanel.hide()
		end
		Reveal.setPaused(on)
		updateAutoChip()
	end
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(onBattleChanged)
	-- Ei geht auf / Rebirth: Knopf "Nochmal öffnen" neu zeichnen
	WorldLock.onChanged(function()
		Reveal.refreshBar()
	end)
	if inBattle() then
		onBattleChanged()
	end

	-- Profile loading may have already completed before the client subscribed.
	local giftShown = false
	local function showGift()
		local ids = localPlayer:GetAttribute("GodlyHatchGift")
		if giftShown or type(ids) ~= "string" or ids == "" then return end
		giftShown = true
		task.spawn(function()
			if not game:IsLoaded() then game.Loaded:Wait() end
			local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(1.5)
			while not workspace.CurrentCamera or workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable do
				task.wait(.25)
			end
			for _, id in string.split(ids, ",") do Reveal.godly(id, false) end
		end)
	end
	localPlayer:GetAttributeChangedSignal("GodlyHatchGift"):Connect(showGift)
	showGift()

	-- 16.12.2026 (Wunsch des Nutzers): Bewegungssperre nie hängen lassen. Tod: frei; neue Figur während einer
	-- laufenden Show: wieder sperren. Prüfschleife: Sperre ohne offene Bühne sofort lösen.
	local function watchCharacter(character: Model)
		if moveLocked then
			if Reveal.isVisible() then
				applyControls(false) -- neue Figur: Steuerung sicher wieder aus
			else
				setMoveLock(false)
			end
		end
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				if moveLocked then
					applyControls(true)
				end
			end)
		end
	end
	localPlayer.CharacterAdded:Connect(watchCharacter)
	if localPlayer.Character then
		task.spawn(watchCharacter, localPlayer.Character)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			if moveLocked and not Reveal.isVisible() then
				setMoveLock(false)
			end
		end
	end)

	-- 16.12.2026 (Wunsch des Nutzers): Auto Open stoppt sofort, wenn der Spieler vom Ei weggeht (weiter als
	-- Config.Draw.autoOpen.maxEggDistance vom Kauf-Punkt). Der Server prüft dasselbe vor jedem Kauf.
	local anchors: { [string]: { BasePart } } = {}
	local scannedAt = -math.huge
	local function anchorsOf(eggId: string): { BasePart }
		local list = anchors[eggId]
		local valid = list ~= nil and #list > 0
		if valid then
			for _, part in list :: { BasePart } do
				if not part:IsDescendantOf(workspace) then
					valid = false
					break
				end
			end
		end
		if not valid and os.clock() - scannedAt >= 10 then
			scannedAt = os.clock()
			table.clear(anchors)
			for _, inst in workspace:QueryDescendants("ProximityPrompt") do -- 20.12.2026: ohne Hänger bei Auto Open
				if inst:IsA("ProximityPrompt") and inst:GetAttribute("LobbyAction") == "EggBuy" then
					local id = inst:GetAttribute("PackId") or inst:GetAttribute("EggId")
					local parent = inst.Parent
					if type(id) == "string" and parent ~= nil and parent:IsA("BasePart") then
						anchors[id] = anchors[id] or {}
						table.insert(anchors[id], parent)
					end
				end
			end
			list = anchors[eggId]
		end
		return list or {}
	end
	task.spawn(function()
		while true do
			task.wait(Settings.autoAwayCheckSeconds)
			local eggId = state.autoEgg
			if state.autoOpen and eggId ~= nil and os.clock() >= autoPendingUntil then
				local character = localPlayer.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				local list = anchorsOf(eggId)
				if root and root:IsA("BasePart") and #list > 0 then
					local best = math.huge
					for _, part in list do
						best = math.min(best, (part.Position - root.Position).Magnitude)
					end
					local limit = tonumber(DrawConfig.autoOpen and DrawConfig.autoOpen.maxEggDistance) or 20
					if best > limit then
						Hud.toast(DrawConfig.messages.autoStoppedAway or "Auto Open stopped.", { color = C.bad })
						ctrl.setAutoOpen(false, nil)
					end
				end
			end
		end
	end)
end

return DrawUIController
