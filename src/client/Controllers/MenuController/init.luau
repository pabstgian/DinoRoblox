--!nonstrict
--[[
	MenuController (Agent 28, Welle 3) – Menüs und gemeinsame UI-Bausteine.

	Baut das HUD (Währung, Glück, Plätze, Knöpfe) und alle Menü-Fenster: Inventar, Team (mit Pets), Shop,
	Saison-Pass, Handel, DNA-Labor, Lexikon, Bestenlisten, Einstellungen, Park und Rebirth (07.12.2026). Die Zieh-Show
	(DrawUIController) und die Kampf-Oberfläche (BattleUIController) gehören anderen Controllern; die HUD-Knöpfe rufen
	sie verzögert und in pcall auf.

	Eier statt Packs 09.12.2026: Gekauft wird im Eier-Reiter des Shops ("packs", MenuController/EggShop.luau). Ein
	ProximityPrompt der neuen Lobby mit Attribut LobbyAction = "EggBuy" und PackId = Ei-ID (MapService, Map.md
	"EggBuyPrompt") öffnet seit 10.12.2026 direkt 1 Ei (E), der Prompt "EggTriple" 3 Eier (T, nur mit Triple Open;
	vorher öffnete E den Shop mit dem Ei-Fenster). Geht ein Ei neu auf
	(Spieler-Attribut UnlockedEggs, nach einem Trainer-/Boss-Sieg), kommt eine kurze Meldung.

	Öffentlich (alles mit PUNKT aufrufen, nicht mit Doppelpunkt):
	    MenuController.closeAll()               alle Menü-Fenster schliessen (Zieh-UI ruft das vor dem Öffnen)
	    MenuController.open(id, args?)          Fenster öffnen (schliesst vorher die anderen). id siehe unten
	    MenuController.close(id)                ein Fenster schliessen
	    MenuController.toggle(id)               öffnen oder schliessen
	    MenuController.isOpen(id?)              ist ein Fenster (oder irgendeines) offen
	    MenuController.setBadge(id, text?)      roter Punkt am HUD-Knopf (nil entfernt ihn)

	Fenster-IDs und args:
	    "Inventory"     { select = uid? }
	    "Team"          { tab = "team" | "companions", pick = uid? }   ("Companions" ist ein Kürzel für den Pets-Reiter)
	    "Shop"          { tab = "passes" | "slots" | "luck" | "currency" | "packs", age = "Jura"?, egg = "Jura_5"? }
	                    Eier 09.12.2026: "packs" = Eier-Reiter (age wählt das Zeitalter, egg öffnet das Ei-Fenster).
	                    Shop-Ausbau 08.12.2026: Reiter aus Config/Monetization ui.tabs ("passes", "boosts", "currency",
	                    "server", "packs"); "slots" und "luck" gehen über ui.tabAliases weiter.
	    "SeasonPass", "Trade", "Lab", "Leaderboards" { board = id? }, "Settings"
	    "Lexicon"       { category = id? }
	    "Park"          {} (Liste) oder { slot = slotKey, uid = uid? } (Platz-Auswahl)
	    "Rebirth"       – (Rebirth-Fenster, 07.12.2026; Remotes Rebirth.*, Effekte in RebirthFx.luau)

	Shop-Ausbau 08.12.2026: Leiste "aktive Boosts" mit Restzeit (BoostHud.luau, eigenes ScreenGui, DisplayOrder 14).
	Banner der Server-Ansagen und der Meteor-Effekt gehören dem ShopFxController.

	Lobby: Die Zonen Lab, Park, Trade, Shop, Leaderboards, Lexicon und VipLounge werden (verzögert, mit Wiederholung,
	pcall) bei LobbyController.onZone angemeldet. Docs: docs/systeme/Menus.md.

	Der Server entscheidet alles mit Wert. Der Client zeigt nur an und schickt Anfragen (Remotes aus docs/systeme/*.md).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local controllersFolder = script.Parent
local UIFolder = controllersFolder.Parent:WaitForChild("UI")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Kit = require(UIFolder:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("Theme") :: ModuleScript)
local TeamSuggest = require(UIFolder:WaitForChild("TeamSuggest") :: ModuleScript) -- Fehler-Runde C (Team-Vorschlag)
local WorldLock = require(UIFolder:WaitForChild("WorldLock") :: ModuleScript) -- Zeitalter-Sperre und Fortschritt (Eier 09.12.2026)
local ConfigModule = require(Shared:WaitForChild("Config") :: ModuleScript)
local Data = require(Shared:WaitForChild("Data") :: ModuleScript)

local Util = require(script:WaitForChild("Util") :: ModuleScript)
local Remotes = require(script:WaitForChild("Remotes") :: ModuleScript)
local State = require(script:WaitForChild("State") :: ModuleScript)
local CardGrid = require(script:WaitForChild("CardGrid") :: ModuleScript)
local DinoInfo = require(script:WaitForChild("DinoInfo") :: ModuleScript)
local DinoPanel = require(script:WaitForChild("DinoPanel") :: ModuleScript)
local Actions = require(script:WaitForChild("Actions") :: ModuleScript)
local Purchase = require(script:WaitForChild("Purchase") :: ModuleScript)
local Hud = require(script:WaitForChild("Hud") :: ModuleScript)
local RebirthFx = require(script:WaitForChild("RebirthFx") :: ModuleScript) -- Rebirth/Welten-Effekte (07.12.2026)
local BoostHud = require(script:WaitForChild("BoostHud") :: ModuleScript) -- aktive Boosts (Shop-Ausbau 08.12.2026)
local TraitPick = require(script:WaitForChild("TraitPick") :: ModuleScript) -- Trait-Wahl nach Rebirth (Welle D 08.12.2026)
-- Welle D 08.12.2026: Rebirth-Traits (nicht in Config/init.luau, direkt laden)
local TraitsConfig = require(Shared:WaitForChild("Config"):WaitForChild("Traits") :: ModuleScript)
local windowsFolder = script:WaitForChild("Windows")

local MenuController = {}

---------------------------------------------------------------------------
-- Offene Werte (Standard, leicht änderbar)
---------------------------------------------------------------------------
local SETTINGS = {
	--- Fenster, die kurz nach dem Start schon gebaut werden (damit eingehende Handelsanfragen sofort erscheinen).
	preload = { "Trade" },
	preloadDelaySeconds = 2,
	--- Anmeldung bei LobbyController.onZone: so oft und in diesem Abstand (Sekunden) versuchen.
	zoneAttempts = 20,
	zoneRetrySeconds = 3,
	--- Dauer der Meldungen (Sekunden).
	levelUpToastSeconds = 4,
	tierToastSeconds = 5,
	--- Eier statt Packs 09.12.2026: Attribut-Wert des Ei-Prompts (MapService, Map.md) und Dauer der Meldung "Neu offen".
	eggPromptAction = "EggBuy",
	--- 10.12.2026: zweiter Ei-Prompt (Taste T, 3 Eier, nur mit Triple Open; EggPreviewController).
	eggTripleAction = "EggTriple",
	eggUnlockToastSeconds = 5,
}

--- Gültige Fenster-IDs (Dateiname in Windows/).
local WINDOW_IDS = {
	"Inventory",
	"Team",
	"Shop",
	"SeasonPass",
	"Trade",
	"Lab",
	"Lexicon",
	"Leaderboards",
	"Settings",
	"Park",
	"Rebirth",
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------
local ctx: any = nil
local hud: any = nil
local windows: { [string]: any } = {}
local failed: { [string]: boolean } = {}
local started = false
local localPlayer = Players.LocalPlayer
local controllerCache: { [string]: any } = {}
local rebirthFx: any = nil
local boostHud: any = nil -- Shop-Ausbau 08.12.2026
-- Welle D 08.12.2026: Trait-Wahl. traitAutoShow = der nächste Stand mit Angebot öffnet die Wahl (nach Rebirth,
-- nach einer Wahl mit weiterem Angebot, nach dem Kampf); traitShownOnce = beim Beitritt schon einmal gezeigt;
-- traitPickedKey = Karten der zuletzt gewählten Runde (nie dieselben Karten nochmal zeigen).
local traitPick: any = nil
local traitAutoShow = false
local traitShownOnce = false
local traitPickedKey: string? = nil

---------------------------------------------------------------------------
-- Andere Controller (verzögert und in pcall)
---------------------------------------------------------------------------
local function getController(name: string): any?
	local cached = controllerCache[name]
	if cached ~= nil then
		return cached
	end
	local module = controllersFolder:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		controllerCache[name] = result
		return result
	end
	return nil
end

--- Ruft `Controller.fnName(...)` auf (ohne self). Rückgabe: (aufgerufen, Ergebnis).
local function controllerCall(name: string, fnName: string, ...: any): (boolean, any)
	local controller = getController(name)
	if controller == nil then
		return false, nil
	end
	local fn = controller[fnName]
	if type(fn) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn(`[Menü] {name}.{fnName} fehlgeschlagen: {result}`)
		return false, nil
	end
	return true, result
end

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

---------------------------------------------------------------------------
-- Fenster (lazy gebaut)
---------------------------------------------------------------------------
local function getWindow(id: string): any?
	local existing = windows[id]
	if existing ~= nil then
		return existing
	end
	if failed[id] or table.find(WINDOW_IDS, id) == nil then
		return nil
	end
	local module = windowsFolder:FindFirstChild(id)
	if module == nil or not module:IsA("ModuleScript") then
		failed[id] = true
		warn(`[Menü] Fenster {id} fehlt.`)
		return nil
	end
	local okRequire, factory = pcall(require, module)
	if not okRequire or type(factory) ~= "function" then
		failed[id] = true
		warn(`[Menü] Fenster {id} konnte nicht geladen werden: {factory}`)
		return nil
	end
	local okBuild, handle = pcall(factory, ctx)
	if not okBuild or type(handle) ~= "table" then
		failed[id] = true
		warn(`[Menü] Fenster {id} konnte nicht gebaut werden: {handle}`)
		return nil
	end
	windows[id] = handle
	return handle
end

local function isHandleOpen(handle: any): boolean
	local ok, result = pcall(handle.isOpen)
	return ok and result == true
end

--- Schliesst das Zieh-Fenster und die Kampf-Lobby, damit sie nicht über den Menüs liegen.
local function closeForeign()
	local _, drawOpen = controllerCall("DrawUIController", "isOpen")
	if drawOpen == true then
		controllerCall("DrawUIController", "close")
	end
	local _, battleOpen = controllerCall("BattleUIController", "isOpen")
	if battleOpen == true then
		controllerCall("BattleUIController", "close")
	end
end

--- Schliesst alle Menü-Fenster (und deren Unterfenster). Das Zieh-UI ruft das vor dem Öffnen.
function MenuController.closeAll()
	if not started then
		return
	end
	pcall(Kit.closeAllWindows)
	for _, handle in windows do
		pcall(handle.close)
	end
	Kit.hideTooltip()
	if hud then
		hud.closePopup()
	end
end

--- Öffnet ein Fenster (schliesst vorher die anderen). Rückgabe: false, wenn es nicht ging.
function MenuController.open(id: string, args: any?): boolean
	if not started then
		return false
	end
	if id == "Companions" then
		id = "Team"
		args = { tab = "companions" }
	end
	if inBattle() then
		return false
	end
	local handle = getWindow(id)
	if handle == nil then
		Kit.toast("Dieses Fenster ist gerade nicht verfügbar.", "warning")
		return false
	end
	if not isHandleOpen(handle) then
		closeForeign()
		MenuController.closeAll()
	elseif hud then
		hud.closePopup()
	end
	local ok, err = pcall(handle.open, args)
	if not ok then
		warn(`[Menü] Fenster {id} öffnen fehlgeschlagen: {err}`)
		Kit.toast("Das Fenster konnte nicht geöffnet werden.", "warning")
		return false
	end
	return true
end

function MenuController.close(id: string)
	local handle = windows[id]
	if handle then
		pcall(handle.close)
	end
end

function MenuController.toggle(id: string)
	local handle = windows[id]
	if handle ~= nil and isHandleOpen(handle) then
		pcall(handle.close)
	else
		MenuController.open(id)
	end
end

--- Ist das Fenster `id` offen? Ohne id: irgendein Menü-Fenster.
function MenuController.isOpen(id: string?): boolean
	if id ~= nil then
		local handle = windows[id]
		return handle ~= nil and isHandleOpen(handle)
	end
	for _, handle in windows do
		if isHandleOpen(handle) then
			return true
		end
	end
	return false
end

--- HUD ein-/ausblenden (BattleUIController ruft das auf, falls vorhanden).
function MenuController.setHudVisible(visible: boolean)
	if hud then
		hud.setVisible(visible ~= false and not inBattle())
		if visible == false then
			MenuController.closeAll()
		end
	end
end

--- Roter Punkt am HUD-Knopf (id = Fenster-ID). text = nil entfernt ihn.
function MenuController.setBadge(id: string, text: string?)
	if hud then
		hud.setBadge(id, text)
	end
end

--[[
	Welle D 08.12.2026: zeigt die Trait-Wahl mit dem offenen Angebot (State "rebirth"). Im Kampf: später (nach dem
	Kampf). Nie dieselben Karten, die gerade gewählt wurden (Stand noch nicht da). Rückgabe: true, wenn sichtbar.
]]
function MenuController.showTraitPick(): boolean
	if traitPick == nil then
		return false
	end
	if traitPick.isOpen() then
		return true
	end
	if localPlayer:GetAttribute("InBattle") == true then
		traitAutoShow = true
		return false
	end
	local key = traitPick.offerKey()
	if key == "" or key == traitPickedKey then
		return false
	end
	traitAutoShow = false
	return traitPick.show()
end

--- Phase 2 UI 09.12.2026: Chancen-Dialog (Purchase.showDialog) für Käufe ausserhalb der Menü-Fenster
--- (PlaytimeController "Alle überspringen"). onBuy läuft nach "Weiter zum Kauf". Rückgabe: true, wenn gezeigt.
function MenuController.showOdds(odds: any, onBuy: (() -> ())?): boolean
	if ctx == nil or type(ctx.purchase) ~= "table" or type(odds) ~= "table" then
		return false
	end
	local ok, err = pcall(ctx.purchase.showDialog, odds, onBuy)
	if not ok then
		warn(`[Menü] Chancen-Dialog fehlgeschlagen: {err}`)
	end
	return ok
end

---------------------------------------------------------------------------
-- Kontext für die Fenster
---------------------------------------------------------------------------
local function buildContext()
	local context: any = {
		Kit = Kit,
		Theme = Theme,
		State = State,
		Remotes = Remotes,
		Util = Util,
		CardGrid = CardGrid,
		DinoInfo = DinoInfo,
		DinoPanel = DinoPanel,
		TeamSuggest = TeamSuggest,
		WorldLock = WorldLock,
		Config = {
			Rarities = ConfigModule.Rarities,
			Variants = ConfigModule.Variants,
			Portals = ConfigModule.Portals,
			Hybrids = ConfigModule.Hybrids,
			Dinos = ConfigModule.Dinos,
			Battle = ConfigModule.Battle,
			Leveling = ConfigModule.Leveling,
			Data = Data,
		},
		open = function(id: string, args: any?)
			return MenuController.open(id, args)
		end,
		close = function(id: string)
			MenuController.close(id)
		end,
		toggle = function(id: string)
			MenuController.toggle(id)
		end,
		closeAll = function()
			MenuController.closeAll()
		end,
		setBadge = function(id: string, text: string?)
			MenuController.setBadge(id, text)
		end,
		getController = getController,
		callController = function(name: string, fnName: string, ...: any): boolean
			local called = controllerCall(name, fnName, ...)
			return called
		end,
		-- Welle D 08.12.2026: Trait-Wahl öffnen (Rebirth-Fenster, Knopf "Trait wählen"). Rückgabe: true, wenn sichtbar.
		showTraitPick = function(): boolean
			return MenuController.showTraitPick()
		end,
	}
	context.actions = Actions.new(context)
	context.purchase = Purchase.new(context)
	return context
end

---------------------------------------------------------------------------
-- Meldungen vom Server (global, auch wenn das Fenster nie geöffnet wurde)
---------------------------------------------------------------------------
--- Optionale Meldungen (Level, Lexikon, Pass) lassen sich in den Einstellungen abschalten.
local function optionalToast(text: string, kind: string?, seconds: number?)
	if State.getSetting("notifications") == false then
		return
	end
	Kit.toast(text, kind, seconds)
end

local function listenGlobal()
	-- Antworten auf eigene Aktionen (Verkaufen u. a.): immer zeigen
	Remotes.listen("Inventory", "Notice", function(info)
		if type(info) ~= "table" or type(info.message) ~= "string" then
			return
		end
		-- 12.12.2026: "fed" (Verfüttern) zählt als Erfolg
		local success = info.code == "sold" or info.code == "soldFree" or info.code == "fed"
		Kit.toast(info.message, if success then "success" else "warning")
		-- Sound (SoundController, Config/Sounds): verkauft / Fehler
		controllerCall("SoundController", "play", if success then (if info.code == "fed" then "levelUp" else "sell") else "error")
	end)
	Remotes.listen("Monetization", "PurchaseResult", function(info)
		if type(info) ~= "table" or type(info.message) ~= "string" or info.message == "" then
			return
		end
		Kit.toast(info.message, if info.success then "success" else "warning", 5)
		controllerCall("SoundController", "play", if info.success then "purchase" else "error")
	end)

	-- Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): "Willkommen zurück! Deine Pets haben X Münzen verdient".
	-- Der Server schickt die Meldung (message) ein paar Sekunden nach dem Laden; ohne message (kurzer Server-Wechsel)
	-- zeigt nur der CompanionController die schwebende Zahl.
	Remotes.listen("Companion", "Income", function(payload)
		if type(payload) ~= "table" or payload.offline ~= true then
			return
		end
		if type(payload.message) == "string" and payload.message ~= "" then
			-- 13.12.2026: Belohnungs-Fenster im neuen Stil (UIStyle Kit.reward) statt Meldung
			local amount = tonumber(payload.amount)
			local shown = false
			if amount and amount > 0 then
				shown = pcall(function()
					local StyleKit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
					StyleKit.reward({
						title = "WILLKOMMEN ZURÜCK!",
						icon = "coins",
						items = { { icon = "coins", amount = "+" .. Kit.fmt.int(amount), label = "Münzen" } },
						text = "Deine Pets haben für dich gesammelt.",
						sound = "none",
					})
				end)
			end
			if not shown then
				Kit.toast(payload.message, "success", 8)
			end
			controllerCall("SoundController", "play", "reward")
		end
	end)

	-- Level-Aufstieg
	Remotes.listen("Leveling", "LevelUp", function(info)
		if type(info) ~= "table" or type(info.dinoId) ~= "string" then
			return
		end
		local name = Kit.dinoName(info.dinoId)
		if State.getSetting("notifications") ~= false then
			controllerCall("SoundController", "play", "levelUp") -- Sound nur mit der Meldung
		end
		if info.maxed then
			optionalToast(`{name} hat das Höchstlevel erreicht!`, "success", SETTINGS.levelUpToastSeconds)
		else
			optionalToast(`{name} ist jetzt Level {info.newLevel or "?"}!`, "success", SETTINGS.levelUpToastSeconds)
		end
	end)

	-- Lexikon
	-- STUDIO-TEST: Das Zieh-Fenster zeigt neue Einträge schon in seiner Enthüllung; dann erscheint diese Meldung doppelt
	-- (Einstellung "Benachrichtigungen" schaltet sie ab).
	Remotes.listen("Lexicon", "NewEntry", function(payload)
		if type(payload) ~= "table" or type(payload.entries) ~= "table" then
			return
		end
		local entries = payload.entries
		if #entries == 0 then
			return
		end
		if #entries > 1 then
			optionalToast(`{payload.message or "Neu im Lexikon!"} ({#entries} Einträge)`, "success")
			return
		end
		local entry = entries[1]
		local name = if type(entry.id) == "string" then Kit.dinoName(entry.id) else "?"
		if entry.isNewEntry then
			optionalToast(`Neu im Lexikon: {name}!`, "success")
		else
			optionalToast(`Neue Variante im Lexikon: {name} ({Theme.variantName(entry.variant)})`, "info")
		end
	end)

	-- Saison-Pass: Stufe erreicht
	Remotes.listen("SeasonPass", "XpGained", function(info)
		if type(info) ~= "table" then
			return
		end
		if type(info.tier) == "number" and type(info.previousTier) == "number" and info.tier > info.previousTier then
			optionalToast(`Saison-Pass: Stufe {info.tier} erreicht! Hol dir deine Belohnung ab.`, "success", SETTINGS.tierToastSeconds)
		end
	end)
	-- Rebirth und Welten (07.12.2026): Effekte, Meldung, roter Punkt am Menü-Knopf "Rebirth"
	Remotes.listen("Rebirth", "Done", function(payload)
		if type(payload) ~= "table" then
			payload = {}
		end
		if rebirthFx then
			local ok, err = pcall(rebirthFx.rebirthDone, payload)
			if not ok then
				warn(`[Menü] Rebirth-Effekt fehlgeschlagen: {err}`)
				Kit.toast(tostring(payload.title or "Rebirth!"), "success", 5)
			end
		else
			Kit.toast(tostring(payload.title or "Rebirth!"), "success", 5)
		end
		task.delay(0.5, function()
			State.refreshRebirth()
			State.refreshInventory()
		end)
		-- Welle D 08.12.2026: Trait-Wahl nach dem Rebirth-Effekt (Karten kommen mit State "rebirth")
		if payload.traitPending == true then
			traitShownOnce = true
			task.delay(tonumber(TraitsConfig.ui.delayAfterRebirthSeconds) or 3.2, function()
				traitAutoShow = true
				MenuController.showTraitPick()
			end)
		end
	end)
	Remotes.listen("Rebirth", "WorldUnlocked", function(payload)
		if type(payload) ~= "table" then
			return
		end
		local title = if type(payload.title) == "string" and payload.title ~= "" then payload.title else "Neues Zeitalter offen!"
		local body = if type(payload.body) == "string" then payload.body else ""
		-- mega fast-paced 08.12.2026: Etappe II/III (payload.stage > 1) geht im Minutentakt auf. Sie bekommt nur das
		-- kleinere Banner aus RebirthFx (mit payload.title/body), keine zusätzliche Meldung; im Kampf wartet das Banner,
		-- darum dort (und ohne RebirthFx) doch die Meldung.
		local stageOnly = (tonumber(payload.stage) or 1) > 1 and payload.reason ~= "migration"
		-- Meldung immer (auch im Kampf: Toasts liegen über allem); Effekt und Sound über RebirthFx
		if not stageOnly or rebirthFx == nil or localPlayer:GetAttribute("InBattle") == true then
			Kit.toast(if body ~= "" then `{title} {body}` else title, "success", if stageOnly then 4 else 6)
		end
		if rebirthFx then
			local ok, err = pcall(rebirthFx.worldUnlocked, payload)
			if not ok then
				warn(`[Menü] Welten-Effekt fehlgeschlagen: {err}`)
			end
		end
	end)
	State.on("rebirth", function(state)
		local can = type(state) == "table" and state.enabled ~= false and state.canRebirth == true
		-- Welle D 08.12.2026: offener Trait = auch "!"
		local pending = type(state) == "table" and state.traitPending == true
		MenuController.setBadge("Rebirth", if can or pending then "!" else nil)
		if traitPick == nil then
			return
		end
		if traitPick.isOpen() then
			traitPick.refresh()
		elseif pending and (traitAutoShow or not traitShownOnce) then
			-- Beim Beitritt mit offenem Angebot einmal zeigen; danach nur nach Rebirth/weiterem Angebot.
			traitShownOnce = true
			task.defer(MenuController.showTraitPick)
		end
	end)
	-- Nach dem Kampf eine aufgeschobene Trait-Wahl zeigen.
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(function()
		if localPlayer:GetAttribute("InBattle") ~= true and traitAutoShow then
			task.delay(1.5, MenuController.showTraitPick)
		end
	end)

	State.on("season", function(season)
		if type(season) ~= "table" then
			return
		end
		local claimable = season.claimable or {}
		local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0)
		MenuController.setBadge("SeasonPass", if count > 0 then tostring(count) else nil)
	end)
end

---------------------------------------------------------------------------
-- Lobby-Zonen
---------------------------------------------------------------------------
local ZONE_HANDLERS: { [string]: (zoneName: string, zone: any, info: any) -> () } = {
	Lab = function()
		MenuController.open("Lab")
	end,
	-- 14.12.2026 (Wunsch des Nutzers): E am Park-Portal reist direkt auf den Ankunftskreis des eigenen Parks.
	-- Die Liste der Parks bleibt über den HUD-Knopf "Parks". Ohne ParkController: Liste wie bisher.
	Park = function()
		local module = controllersFolder:FindFirstChild("ParkController")
		local ok, controller = pcall(require, module)
		if ok and type(controller) == "table" and type(controller.visit) == "function" then
			controller.visit(Players.LocalPlayer.UserId)
		else
			MenuController.open("Park")
		end
	end,
	Trade = function()
		MenuController.open("Trade")
	end,
	Shop = function()
		MenuController.open("Shop")
	end,
	Leaderboards = function()
		MenuController.open("Leaderboards")
	end,
	Lexicon = function()
		MenuController.open("Lexicon")
	end,
	-- Ohne Pass: Pass-Angebot zeigen. Besitzer werden vom Server hineingeschickt (kein Aufruf).
	VipLounge = function(_zoneName, _zone, info)
		if type(info) == "table" and info.denied then
			MenuController.open("Shop", { tab = "passes" })
		end
	end,
}

local function registerZones()
	task.spawn(function()
		for _ = 1, SETTINGS.zoneAttempts do
			local lobby = getController("LobbyController")
			if lobby ~= nil and type(lobby.onZone) == "function" then
				for zoneName, handler in ZONE_HANDLERS do
					local ok, err = pcall(lobby.onZone, zoneName, handler)
					if not ok then
						warn(`[Menü] onZone({zoneName}) fehlgeschlagen: {err}`)
					end
				end
				return
			end
			task.wait(SETTINGS.zoneRetrySeconds)
		end
		warn("[Menü] LobbyController nicht gefunden: Zonen öffnen keine Menü-Fenster.")
	end)
end

--[[
	Ei-Prompts der neuen Lobby (LobbyAction "EggBuy", PackId = Ei-ID). Seit 10.12.2026 (Wunsch des Nutzers): E öffnet
	direkt 1 Ei, der zweite Prompt "EggTriplePrompt" (Taste T, nur mit Triple Open, legt der EggPreviewController
	an, LobbyAction "EggTriple") öffnet 3. Die Chancen stehen dabei rechts in der Ei-Vorschau. Das Ei-Fenster im Shop
	öffnet sich über die Karten der Vorschau. Fehlt die Zieh-UI, wie früher das Ei-Fenster im Shop. Der
	LobbyController lässt Prompts mit LobbyAction liegen, darum hört das Menü selbst.
]]
local function connectEggPrompts()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer then
			return
		end
		local action = prompt:GetAttribute("LobbyAction")
		local count = if action == SETTINGS.eggPromptAction then 1 elseif action == SETTINGS.eggTripleAction then 3 else 0
		if count == 0 then
			return
		end
		local eggId = prompt:GetAttribute("PackId")
		if type(eggId) ~= "string" or eggId == "" then
			return
		end
		local draw = getController("DrawUIController")
		if draw ~= nil and type(draw.buyEgg) == "function" then
			draw.buyEgg(eggId, count)
			return
		end
		if not MenuController.open("Shop", { tab = "packs", egg = eggId }) and localPlayer:GetAttribute("InBattle") ~= true then
			Kit.toast("Der Shop ist gerade nicht verfügbar.", "warning")
		end
	end)
end

--- Eier statt Packs 09.12.2026: Meldung, wenn ein Ei neu aufgeht (Attribut UnlockedEggs wächst). Nicht beim ersten
--- Setzen (Laden) und nicht, wenn Eier wegfallen (Rebirth).
-- STUDIO-TEST: Nach einem Trainer-Sieg genau eine Meldung "Neu offen: …" (und keine doppelte mit dem Kampf-Ergebnis)?
local function watchEggUnlocks()
	local known: { [string]: boolean }? = nil
	local function read(): { [string]: boolean }?
		local raw = localPlayer:GetAttribute(WorldLock.attributes.eggs)
		if type(raw) ~= "string" then
			return nil
		end
		local set = {}
		for id in string.gmatch(raw, "[^,]+") do
			set[id] = true
		end
		return set
	end
	known = read()
	localPlayer:GetAttributeChangedSignal(WorldLock.attributes.eggs):Connect(function()
		local now = read()
		if now == nil then
			return
		end
		local before = known
		known = now
		if before == nil then
			return
		end
		local names = {}
		for id in now do
			if not before[id] then
				local egg = WorldLock.Eggs.get(id)
				table.insert(names, if egg then egg.displayName else id)
			end
		end
		if #names > 0 then
			table.sort(names)
			Kit.toast(`🥚 Neu offen: {table.concat(names, ", ")}`, "success", SETTINGS.eggUnlockToastSeconds)
		end
	end)
end

--- Park: Platz-Auswahl, wenn der Spieler am eigenen Sockel E drückt oder tippt.
local function connectPark()
	task.spawn(function()
		for _ = 1, SETTINGS.zoneAttempts do
			local park = getController("ParkController")
			if park ~= nil and park.SlotSelected ~= nil then
				local ok, err = pcall(function()
					park.SlotSelected:Connect(function(slotKey, uid)
						MenuController.open("Park", { slot = slotKey, uid = uid })
					end)
				end)
				if not ok then
					warn(`[Menü] ParkController.SlotSelected: {err}`)
				end
				return
			end
			task.wait(SETTINGS.zoneRetrySeconds)
		end
	end)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------
function MenuController:Init()
	-- Kontext und Fenster werden erst in Start gebaut (das ScreenGui braucht das PlayerGui).
end

function MenuController:Start()
	if started then
		return
	end
	local okContext, contextOrError = pcall(buildContext)
	if not okContext then
		warn(`[Menü] Start fehlgeschlagen: {contextOrError}`)
		return
	end
	ctx = contextOrError
	started = true

	State.start()
	local okHud, hudOrError = pcall(Hud.new, ctx)
	if okHud then
		hud = hudOrError
	else
		warn(`[Menü] HUD konnte nicht gebaut werden: {hudOrError}`)
	end

	local okFx, fxOrError = pcall(RebirthFx.new, ctx)
	if okFx then
		rebirthFx = fxOrError
	else
		warn(`[Menü] Rebirth-Effekte nicht verfügbar: {fxOrError}`)
	end

	-- Welle D 08.12.2026: Trait-Wahl (eigenes ScreenGui, DisplayOrder 16)
	local okPick, pickOrError = pcall(TraitPick.new, ctx)
	if okPick then
		traitPick = pickOrError
		traitPick.onPicked = function(result, offerKey: string)
			traitPickedKey = offerKey
			if type(result) == "table" and result.morePending == true then
				-- Nachholen: das nächste Angebot kommt mit State "rebirth"
				traitAutoShow = true
				task.delay(0.8, MenuController.showTraitPick)
			end
		end
		traitPick.onLater = function()
			traitAutoShow = false
		end
	else
		warn(`[Menü] Trait-Wahl nicht verfügbar: {pickOrError}`)
	end

	-- Shop-Ausbau 08.12.2026: Leiste "aktive Boosts" mit Restzeit
	local okBoosts, boostsOrError = pcall(BoostHud.new, ctx)
	if okBoosts then
		boostHud = boostsOrError
	else
		warn(`[Menü] Boost-Leiste nicht verfügbar: {boostsOrError}`)
	end

	listenGlobal()
	registerZones()
	connectPark()
	connectEggPrompts()
	watchEggUnlocks()

	-- Vorab bauen (nur kleine Fenster, die auf Server-Ereignisse hören müssen)
	task.delay(SETTINGS.preloadDelaySeconds, function()
		for _, id in SETTINGS.preload do
			getWindow(id)
		end
	end)
end

return MenuController
