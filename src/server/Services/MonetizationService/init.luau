--!strict
--[[
	MonetizationService (Agent 20) – sichere Robux-Abwicklung.

	Vertrag (docs/SCHNITTSTELLEN.md):
	    MonetizationService.ownsPass(player, key): boolean
	    MonetizationService.PassChanged            Signal (player, key)
	    MonetizationService.addSeasonXp(player, amount)

	Zusätzlich:
	    MonetizationService.hasVip(player): boolean               -- VIP-Lounge (Lobby)
	    MonetizationService.isOwnershipLoaded(player): boolean    -- Gamepass-Abfrage beim Beitritt fertig
	    MonetizationService.ownsPassConfirmed(player, key): boolean -- von Roblox bestätigt (für Plätze im Spielstand)
	    MonetizationService.OwnershipLoaded                        Signal (player)
	    MonetizationService.getLuckPotionId(): string              -- ID des Glückstranks im Spielstand
	    MonetizationService.isLuckPotionActive(player): boolean
	    MonetizationService.refreshEffects(player)                 -- Inventar-/Begleiter-Plätze neu anwenden

	Shop-Ausbau 08.12.2026 (alle warten nie):
	    MonetizationService.hasPassEffect(player, key): boolean     -- wirkt der Pass? (needsConfirmation: nur bestätigt)
	    MonetizationService.getLuckPasses(player): { [key]: true }  -- Glück-Pässe mit Wirkung (Luck.gamepassMultipliers)
	    MonetizationService.getRewardMultiplier(player, kind): number -- "fossils" | "xp" | "playtime" | "rebirthPrice"
	    MonetizationService.getServerLuck(player): (Faktor, Quelle?, Ablaufzeit) -- Server-Glück / Nach dem Einschlag
	    MonetizationService.getBoosts(player): Boosts-Nutzlast        -- Vertrag Monetization.Boosts
	    MonetizationService.getRebirthSkips(player): number          -- Guthaben "Rebirth ohne Fossilien"
	    MonetizationService.useRebirthSkip(player): boolean          -- verbraucht 1 (Data.update, wartet nie)
	    MonetizationService.isLuckPassBoostActive(player): boolean   -- Gratis-Zeit-Boost "2× Glück" läuft

	Welle E 08.12.2026 (Regel-Umbau):
	    MonetizationService.grantSessionPass(player, pool): (key?, code?) -- Gamepass der Sitzung (Spielzeit 60 Min.),
	                                                                 höchstens einer pro Sitzung, nie gespeichert
	    MonetizationService.getSessionPass(player): string?          -- Schlüssel oder nil
	    MonetizationService.isPurchasing(player): boolean            -- Dev-Product-Kauf-Fenster offen (Rebirth-Sperre)
	    MonetizationService.requestPurchase(player, key): Antwort    -- wie Remote RequestPurchase (für andere Dienste)
	  Gamepass der Sitzung: ownsPass und hasPassEffect = true, ownsPassConfirmed = false (keine dauerhaften
	  Plätze), Status-Feld gamepasses[].sessionActive; kaufen bleibt möglich (owned = echter Besitz).
	  Neue Grants: rebirthFill (RebirthService.fillLuck, sonst Guthaben extra.Shop.luckFills), playtimeSkipAll
	  (PlaytimeService.skipAll, sonst Fossilien-Ausgleich), traitReroll (RebirthService.rerollTraitOffer, sonst
	  Guthaben extra.Shop.traitRerolls). Inventar-Ziel + gekaufte "Mehr Platz"-Stufen (extra.Shop.slotUpgrades).

	Grundsätze:
	- Gamepass-Besitz kommt NUR von Roblox (UserOwnsGamePassAsync beim Beitritt,
	  PromptGamePassPurchaseFinished auf dem Server). Der Client kann nie "gekauft" melden.
	  Agent 35: Das Ereignis PromptGamePassPurchaseFinished gilt als fälschbar. Es zählt nur nach
	  einem Kauf-Fenster, das der Server selbst geöffnet hat (siehe onGamePassPurchaseFinished und
	  docs/systeme/Sicherheit.md, Befund S1).
	  Fehler-Runde 07.12.2026: Dauerhafte Wirkungen (Inventar- und Begleiter-Plätze im Spielstand) gibt es
	  nur nach einer Bestätigung durch UserOwnsGamePassAsync (state.confirmed). Ein Kauf-Ereignis allein
	  schaltet nur die Sitzungs-Wirkungen frei; danach prüft der Server bei Roblox nach (verifyPurchase).
	- Dev-Products werden NUR in ProcessReceipt gutgeschrieben (genau EIN Handler im Spiel: hier),
	  über Data.processReceipt (genau einmal pro PurchaseId, sofort gespeichert).
	- Wirkungen werden idempotent aus Basis + Besitz berechnet und gesetzt, nie aufaddiert.

	Beschreibung, Remotes und Tabellen: docs/systeme/Monetization.md
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local PolicyService = game:GetService("PolicyService")
local AdService = game:GetService("AdService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Monetization = require(ConfigFolder:WaitForChild("Monetization")) :: any
local Draw = require(ConfigFolder:WaitForChild("Draw")) :: any
local Companions = require(ConfigFolder:WaitForChild("Companions")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy")) :: any
local Eggs = require(ConfigFolder:WaitForChild("Eggs")) :: any
local Dragons = require(ConfigFolder:WaitForChild("Dragons")) :: any -- 21.12.2026: Shop der Drachenwelt
-- Welle D 08.12.2026: Rebirth-Traits (Chancen-Anzeige vor Robux-Käufen)
local Traits = require(ConfigFolder:WaitForChild("Traits")) :: any
local Net = require(Shared:WaitForChild("Net")) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data")) :: any

local Signal = require(script:WaitForChild("Signal"))
local Odds = require(script:WaitForChild("Odds"))
-- Shop-Ausbau 08.12.2026: Server-Glück, Nach dem Einschlag, Meteor-Nuke
local Boosts = require(script:WaitForChild("Boosts"))
-- Shop-Neubau 18.12.2026: Pakete, Trank-Vorrat, Dauer-Vorteile (Config/ShopPacks.luau)
local ShopPacks = require(script:WaitForChild("ShopPacks"))

local SYSTEM = "Monetization"
local SEASON_PREMIUM_KEY = "SeasonPassPremium"
-- 16.12.2026 (Wunsch des Nutzers): Robux-Skip im Saison-Pass (eine Stufe weiter)
local SEASON_SKIP_KEY = "SeasonPassSkip"

local MonetizationService = {}

--- Fire(player, key): Besitz eines Gamepasses hat sich geändert (Kauf im Spiel, oder beim
--- Beitritt festgestellt, nachdem ownsPass vorher false geliefert hat).
MonetizationService.PassChanged = Signal.new()
--- Fire(player): Gamepass-Abfrage beim Beitritt ist abgeschlossen (alle Antworten sicher da).
MonetizationService.OwnershipLoaded = Signal.new()

---------------------------------------------------------------------------
-- Zustand pro Spieler (nur im Arbeitsspeicher; Besitz liegt bei Roblox)
---------------------------------------------------------------------------

type PlayerState = {
	owned: { [string]: boolean }, -- Gamepass-Schlüssel -> besessen (Roblox oder Kauf-Ereignis nach Server-Fenster)
	checked: { [string]: boolean }, -- Schlüssel -> sichere Antwort von UserOwnsGamePassAsync erhalten
	-- Fehler-Runde 07.12.2026: Schlüssel -> UserOwnsGamePassAsync hat "besessen" gemeldet. Nur das zählt
	-- für dauerhafte Wirkungen (Plätze im Spielstand). owned ohne confirmed = vorläufig (nur Sitzung).
	confirmed: { [string]: boolean },
	simulated: { [string]: boolean }, -- Studio-Test: simuliert gekauft
	ownershipLoaded: boolean,
	rechecks: number,
	oddsShownAt: { [string]: number }, -- Schlüssel -> os.clock(), wann die Chancen geschickt wurden
	-- Agent 35: Schlüssel -> os.clock(), wann der SERVER das Kauf-Fenster für diesen Gamepass
	-- geöffnet hat. Ohne diesen Eintrag wird ein "gekauft"-Ereignis nicht blind geglaubt.
	promptedAt: { [string]: number },
	-- Welle E 08.12.2026: Gamepass der Sitzung (Spielzeit-Belohnung 60 Min.). Wirkt wie besessen, bis der Spieler
	-- den Server verlässt. NIE gespeichert, nie bestätigt (ownsConfirmed bleibt false), nicht handelbar.
	sessionPass: string?,
	-- Welle E 08.12.2026: os.clock(), wann der Server ein Kauf-Fenster für ein Dev-Product geöffnet hat
	-- (RebirthService sperrt den Rebirth solange, siehe isPurchasing). nil = keins offen.
	productPromptAt: number?,
}

-- Agent 35: So lange nach dem Öffnen des Kauf-Fensters gilt ein "gekauft"-Ereignis als erwartet.
-- Grosszügig, weil der Spieler im Fenster erst noch Robux nachkaufen kann.
local GAMEPASS_PROMPT_WINDOW_SECONDS = 900

local states: { [Player]: PlayerState } = {}
local warnedOnce: { [string]: boolean } = {}

local remotes: { [string]: any } = {}

local function warnOnce(id: string, message: string)
	if warnedOnce[id] then
		return
	end
	warnedOnce[id] = true
	warn(`[Monetization] {message}`)
end

--- 13.12.2026: Team-Test (DevConsoleService erkennt ihn und ruft enableDevTest). Dort ist RunService:IsStudio() auf
--- dem Server false; die Test-Konsole soll trotzdem Pässe und Produkte geben können.
local devTestServer = false
local canUseLiveConsole = require(ServerScriptService.Server.CanUseLiveConsole)

-- Live-Zugriff gilt nur für diesen Spieler. Der normale Shop bleibt im Kaufmodus.
local function canUseConsoleGrants(player: Player): boolean
	return RunService:IsStudio() or devTestServer or canUseLiveConsole(player)
end

local function isStudioTest(): boolean
	return RunService:IsStudio() and Monetization.studioTest.enabled == true
end

--- Anderen Dienst verzögert laden (Kreis-Abhängigkeiten vermeiden). nil, wenn er fehlt.
local function getService(name: string): any?
	local module = script.Parent:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local function isPlayer(value: any): boolean
	return typeof(value) == "Instance" and value:IsA("Player")
end

--- 20.12.2026: Funnel "Shop" (FunnelService): 2 = Kauf-Fenster offen, 3 = gekauft.
local function shopFunnel(player: Player, step: number, key: string)
	local funnel = getService("FunnelService")
	if funnel and type(funnel.shopStep) == "function" then
		pcall(funnel.shopStep, player, step, key)
	end
end

local function isSeasonPremiumProduct(): boolean
	return Monetization.productByKey[SEASON_PREMIUM_KEY] ~= nil
end

function MonetizationService.getLuckPotionId(): string
	-- Falls das Ziehen (Agent 15) die ID in Luck.potion festlegt, gilt diese.
	local fromLuck = Luck.potion and Luck.potion.id
	if type(fromLuck) == "string" and #fromLuck > 0 then
		return fromLuck
	end
	return Monetization.luckPotionId
end

function MonetizationService.isLuckPotionActive(player: Player): boolean
	if not isPlayer(player) then
		return false
	end
	return Data.isPotionActive(player, MonetizationService.getLuckPotionId()) == true
end

---------------------------------------------------------------------------
-- Gamepass-Besitz
---------------------------------------------------------------------------

--[[
	true, wenn der Spieler den Gamepass `key` besitzt (Schlüssel aus Config/Monetization.luau).
	Wartet nie. Vor dem Ende der Abfrage beim Beitritt: false (PassChanged meldet später).
	"SeasonPassPremium": Premium-Spur der laufenden Saison (Dev-Product, im Spielstand).
	Platzhalter-ID 0: immer false (ausser Studio-Testmodus).
]]
local function ownsPassRaw(player: Player, key: string): boolean
	if not isPlayer(player) or type(key) ~= "string" then
		return false
	end

	local pass = Monetization.gamepassByKey[key]
	if pass == nil then
		if key == SEASON_PREMIUM_KEY and isSeasonPremiumProduct() then
			local seasonPass = getService("SeasonPassService")
			if seasonPass and type(seasonPass.isPremium) == "function" then
				local ok, result = pcall(seasonPass.isPremium, player)
				return ok and result == true
			end
			return false
		end
		warnOnce(`unknown:{key}`, `ownsPass: unbekannter Schlüssel "{key}" (siehe Config/Monetization.luau).`)
		return false
	end

	local state = states[player]
	if state == nil then
		return false
	end
	if isStudioTest() and Monetization.studioTest.ownedPasses[key] == true then
		return true
	end
	if state.simulated[key] == true and canUseConsoleGrants(player) then
		return true
	end
	-- Shop-Neubau 18.12.2026: Dauer-Vorteil aus einem Paket (Turbo, Skelett) zählt wie der gekaufte Pass
	if ShopPacks.hasPerk(player, key) then
		return true
	end
	if pass.id == 0 then
		warnOnce(`placeholder:{key}`, `Gamepass "{key}" hat noch die Platzhalter-ID 0 und gilt als nicht gekauft.`)
		return false
	end
	return state.owned[key] == true
end

--- Welle E 08.12.2026: Besitz inklusive Gamepass der Sitzung (Spielzeit 60 Min.). Ohne den Sitzungs-Pass:
--- ownsPassRaw (Kauf-Fenster, Shop-Anzeige "besessen").
function MonetizationService.ownsPass(player: Player, key: string): boolean
	if isPlayer(player) and type(key) == "string" then
		local state = states[player]
		if state ~= nil and state.sessionPass == key then
			return true
		end
	end
	return ownsPassRaw(player, key)
end

--- VIP-Lounge (für die Lobby).
function MonetizationService.hasVip(player: Player): boolean
	return MonetizationService.ownsPass(player, "VipLounge")
end

function MonetizationService.isOwnershipLoaded(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.ownershipLoaded
end

--[[
	Fehler-Runde 07.12.2026 (Sicherheit S1): Besitz, den Roblox per UserOwnsGamePassAsync bestätigt hat.
	Grundlage für dauerhafte Wirkungen (Inventar- und Begleiter-Plätze), weil ein gefälschtes
	Kauf-Ereignis sonst Plätze für immer freischalten würde (setInventorySlots verkleinert nie).
	Studio-Testmodus: wie ownsPass.
]]
local function ownsConfirmed(player: Player, key: string): boolean
	local pass = Monetization.gamepassByKey[key]
	local state = states[player]
	if pass == nil or state == nil then
		return false
	end
	if isStudioTest() and Monetization.studioTest.ownedPasses[key] == true then
		return true
	end
	if state.simulated[key] == true and canUseConsoleGrants(player) then
		return true
	end
	-- Shop-Neubau 18.12.2026: Paket-Vorteil ist per ProcessReceipt bezahlt (bestätigt)
	if ShopPacks.hasPerk(player, key) then
		return true
	end
	return pass.id ~= 0 and state.confirmed[key] == true and state.owned[key] == true
end

--- Öffentlich für CompanionService (Begleiter-Plätze sind dauerhaft im Spielstand).
function MonetizationService.ownsPassConfirmed(player: Player, key: string): boolean
	if not isPlayer(player) or type(key) ~= "string" then
		return false
	end
	return ownsConfirmed(player, key)
end

--[[
	Shop-Ausbau 08.12.2026: Wirkt der Gamepass? Pässe mit needsConfirmation (alle neuen Pässe) wirken NUR bei
	von Roblox bestätigtem Besitz (ownsPassConfirmed, Sicherheit S1). Ältere Pässe wie bisher über ownsPass
	(Sitzungs-Wirkung nach einem Server-Kauf-Fenster). Wartet nie.
]]
function MonetizationService.hasPassEffect(player: Player, key: string): boolean
	if not isPlayer(player) or type(key) ~= "string" then
		return false
	end
	-- Welle E 08.12.2026: Gamepass der Sitzung wirkt sofort (Geschenk, keine Roblox-Bestätigung nötig)
	local state = states[player]
	if state ~= nil and state.sessionPass == key then
		return true
	end
	local pass = Monetization.gamepassByKey[key]
	if pass ~= nil and pass.needsConfirmation == true then
		return ownsConfirmed(player, key)
	end
	return MonetizationService.ownsPass(player, key)
end

---------------------------------------------------------------------------
-- Welle E 08.12.2026: Gamepass der Sitzung (PlaytimeRewards.sessionPass) und laufender Kauf
---------------------------------------------------------------------------

-- Vorwärts-Deklaration: pushStatus steht weiter unten (braucht buildStatus).
local pushStatus: (player: Player) -> ()
--- Store 10.12.2026: vorab deklariert (Ei-Guthaben meldet sich vor der Definition weiter unten)
local sendPurchaseResult: (player: Player, result: { [string]: any }) -> ()

--- Schlüssel des Gamepasses der Sitzung oder nil.
function MonetizationService.getSessionPass(player: Player): string?
	local state = if isPlayer(player) then states[player] else nil
	return if state then state.sessionPass else nil
end

--[[
	Vergibt einen zufälligen Gamepass aus `pool` (Schlüssel) für diese Sitzung. Nur Pässe, die der Spieler noch
	nicht hat (auch kein gleich starker oder stärkerer Glück-Pass, kein freigeschaltetes Auto Open
	(profile.unlocks); ein laufender Zeit-Boost schliesst nichts aus). Höchstens
	EINER pro Sitzung (state.sessionPass): ein zweiter Aufruf gibt (nil, "alreadyActive"). WARTET NIE.
	Rückgabe: (Schlüssel, nil) oder (nil, "alreadyActive" | "noneLeft" | "notReady").
	Der Aufrufer (PlaytimeService) gibt bei "noneLeft" einen Ersatz (sessionPass.fallbackAmount Fossilien).
]]
function MonetizationService.grantSessionPass(player: Player, pool: { string }): (string?, string?)
	local state = if isPlayer(player) then states[player] else nil
	if state == nil then
		return nil, "notReady"
	end
	if state.sessionPass ~= nil then
		return nil, "alreadyActive"
	end
	-- Besitz noch nicht von Roblox geladen: sonst könnte ein schon gekaufter Pass gewürfelt werden
	if not state.ownershipLoaded then
		return nil, "notReady"
	end
	local drawService = getService("DrawService")
	local luckNow = Luck.getGamepassMultiplier(MonetizationService.getLuckPasses(player))
	local candidates: { string } = {}
	for _, key in (if type(pool) == "table" then pool else {}) do
		-- 16.12.2026 (Wunsch des Nutzers): auch Saison-Pass Premium (Dev-Product) als Sitzungs-Pass; endet mit der Sitzung
		local isSeasonPremium = key == SEASON_PREMIUM_KEY and isSeasonPremiumProduct()
		if type(key) ~= "string" or (Monetization.gamepassByKey[key] == nil and not isSeasonPremium) or table.find(candidates, key) ~= nil then
			continue
		end
		if MonetizationService.hasPassEffect(player, key) or ownsPassRaw(player, key) then
			continue
		end
		local luckMultiplier = Luck.gamepassMultipliers[key]
		if luckMultiplier ~= nil and luckNow >= luckMultiplier then
			continue
		end
		-- Dauerhafte Freischaltung ohne Pass (profile.unlocks, z. B. Auto Open aus dem alten 60-Min.-Meilenstein).
		-- Zeit-Boosts (Boost_AutoOpen 30 Min.) schliessen den Pass NICHT aus: der Sitzungs-Pass hält länger.
		if type(Data.hasUnlock) == "function" then
			local ok, has = pcall(Data.hasUnlock, player, key)
			if ok and has == true then
				continue
			end
		end
		table.insert(candidates, key)
	end
	if #candidates == 0 then
		return nil, "noneLeft"
	end
	local key = candidates[Random.new():NextInteger(1, #candidates)]
	state.sessionPass = key
	print(`[Monetization] {player.Name}: Gamepass der Sitzung {key}`)
	MonetizationService.PassChanged:Fire(player, key)
	pushStatus(player)
	if drawService and type(drawService.refreshPlayer) == "function" then
		task.defer(function()
			pcall(drawService.refreshPlayer, player)
		end)
	end
	return key, nil
end

--- true, solange ein vom Server geöffnetes Kauf-Fenster für ein Dev-Product offen ist (höchstens
--- Monetization.purchaseBusySeconds). RebirthService sperrt dann den Rebirth ("buying"). Wartet nie.
function MonetizationService.isPurchasing(player: Player): boolean
	local state = if isPlayer(player) then states[player] else nil
	if state == nil or state.productPromptAt == nil then
		return false
	end
	local limit = tonumber(Monetization.purchaseBusySeconds) or 20
	if os.clock() - state.productPromptAt > limit then
		state.productPromptAt = nil
		return false
	end
	return true
end

--- Glück-Gamepässe mit Wirkung: { Luck2x = true, Luck3x = true }. Faktor: Luck.getGamepassMultiplier (höchster).
function MonetizationService.getLuckPasses(player: Player): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for key in Luck.gamepassMultipliers do
		if Monetization.gamepassByKey[key] ~= nil and MonetizationService.hasPassEffect(player, key) then
			owned[key] = true
		end
	end
	return owned
end

--[[
	Shop-Ausbau 08.12.2026: Faktor der Gamepass-Wirkungen einer Art (Config Monetization.passEffects):
	"fossils" (Kampf-Fossilien und Verkauf), "xp" (Dino-XP aus Kämpfen), "playtime" (Spielzeit-Belohnungen),
	"rebirthPrice" (Fossilien-Preis des Rebirths, 0.5 = −50 %). 1 = keine Wirkung. Wartet nie.
]]
function MonetizationService.getRewardMultiplier(player: Player, kind: string): number
	if not isPlayer(player) or type(kind) ~= "string" then
		return 1
	end
	local result = 1
	for key, effect in Monetization.passEffects do
		if type(effect) == "table" and effect.kind == kind and MonetizationService.hasPassEffect(player, key) then
			local multiplier = effect.multiplier
			if type(multiplier) == "number" and multiplier == multiplier and multiplier > 0 and multiplier < 100 then
				result *= multiplier
			end
		end
	end
	return result
end

--- Shop-Ausbau 08.12.2026: Server-Glück für diesen Spieler: (Faktor, Quelle "serverLuck"/"afterglow"/nil, Ablaufzeit).
function MonetizationService.getServerLuck(player: Player?): (number, string?, number)
	local ok, multiplier, source, expiresAt = pcall(Boosts.getForPlayer, player)
	if not ok or type(multiplier) ~= "number" then
		return 1, nil, 0
	end
	return multiplier, source, if type(expiresAt) == "number" then expiresAt else 0
end

--- Shop-Ausbau 08.12.2026: Boosts-Nutzlast (Vertrag Monetization.Boosts) für diesen Spieler.
function MonetizationService.getBoosts(player: Player?): { [string]: any }
	return Boosts.build(player)
end

---------------------------------------------------------------------------
-- Shop-Ausbau 08.12.2026: Rebirth-Skip (profile.extra.Shop.rebirthSkips)
---------------------------------------------------------------------------

local function readRebirthSkips(profile: any): number
	local shop = type(profile) == "table" and type(profile.extra) == "table" and profile.extra.Shop
	local value = if type(shop) == "table" then shop.rebirthSkips else nil
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.floor(value)
end

function MonetizationService.getRebirthSkips(player: Player): number
	if not isPlayer(player) then
		return 0
	end
	return readRebirthSkips(Data.getProfile(player))
end

--- Verbraucht einen Rebirth-Skip. Wartet nie (Data.update). RebirthService ruft das im selben Schritt wie
--- Data.rebirth auf. Rückgabe: true = verbraucht.
function MonetizationService.useRebirthSkip(player: Player): boolean
	if not isPlayer(player) then
		return false
	end
	local ok, used = Data.update(player, function(profile: any): boolean
		local count = readRebirthSkips(profile)
		if count <= 0 then
			return false
		end
		profile.extra.Shop.rebirthSkips = count - 1
		return true
	end)
	return ok == true and used == true
end

---------------------------------------------------------------------------
-- Wirkungen anwenden (idempotent: Zielwert berechnen und setzen, nie aufaddieren)
---------------------------------------------------------------------------

--- Welle E 08.12.2026: Guthaben im Shop-Teil des Profils (extra.Shop[field]), nie negativ.
local function readShopCount(profile: any, field: string): number
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	local value = if type(shop) == "table" then shop[field] else nil
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.floor(value)
end

--- Welle E 08.12.2026: Guthaben im Shop-Teil um `delta` erhöhen (im Grant, wartet nie). Rückgabe: (ok, neuer Stand).
local function addShopCount(player: Player, field: string, delta: number): (boolean, number)
	local ok, total = Data.update(player, function(profile: any): number
		local shop = profile.extra.Shop
		if type(shop) ~= "table" then
			shop = {}
			profile.extra.Shop = shop
		end
		local current = readShopCount(profile, field)
		shop[field] = current + delta
		return shop[field]
	end)
	return ok == true, tonumber(total) or 0
end

---------------------------------------------------------------------------
-- Store 10.12.2026: Münzen, Robux-Eier (Guthaben extra.Shop.eggCredits) und Packs
---------------------------------------------------------------------------

--- Ganze Zahl mit Apostroph ("25'000").
local function fmtInt(n: number): string
	local text = tostring(math.floor(n))
	local out = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1'")))
	return (string.gsub(out, "^(-?)'", "%1"))
end

--- Höchstes offenes Zeitalter des Spielers (Eggs.highestOpenAge, mindestens "Trias"). Wartet nie.
--- dragon (21.12.2026) = Fortschritt der Drachenwelt.
local function highestAgeOf(player: Player, dragon: boolean?): string
	return Eggs.highestOpenAge(Dragons.progressOf(Data.getProfile(player), dragon))
end

--- Münzen eines Angebots: times × Preis des Münzen-Eis Monetization.coinsEggSlot im höchsten offenen Zeitalter.
--- dragon: Dragon Scales, gerechnet mit den Ei-Preisen der Drachenwelt.
local function coinsFor(player: Player, times: any, dragon: boolean?): number
	local t = math.max(math.floor(tonumber(times) or 0), 0)
	if t <= 0 then
		return 0
	end
	local prices = Eggs.prices[highestAgeOf(player, dragon)]
	local price = if type(prices) == "table" then tonumber(prices[Monetization.coinsEggSlot or 4]) else nil
	return t * math.max(math.floor(price or 0), 0) * (if dragon then Dragons.coinFactor else 1)
end

--- 22.12.2026 Münz-Pakete: times × Ei-Preis (coinsFor) oder petSeconds × Pet-Münzen/s, das Grössere. Auf zwei Stellen
--- abgerundet, damit die Karte die genaue Menge zeigt. Höchstens der halbe Höchststand. Wartet nie.
local function coinPackAmount(player: Player, grant: any, dragon: boolean): number
	local amount = coinsFor(player, grant.times, dragon)
	local petSeconds = math.max(tonumber(grant.petSeconds) or 0, 0)
	local companions = if petSeconds > 0 and dragon == (Dragons.isActive(player) == true) then getService("CompanionService") else nil
	if companions and type(companions.getCoinsPerSecond) == "function" then
		local ok, rate = pcall(companions.getCoinsPerSecond, player)
		if ok and type(rate) == "number" and rate == rate and rate > 0 and rate < math.huge then
			amount = math.max(amount, rate * petSeconds)
		end
	end
	amount = math.floor(math.min(amount, Data.Config.MaxCoins / 2))
	if amount < 100 then
		return amount
	end
	local step = 10 ^ (#string.format("%.0f", amount) - 2)
	return amount // step * step
end

--- Zuletzt gezeigte Menge je Münz-Paket: genau diese wird verkauft, auch wenn das Einkommen inzwischen anders ist.
local shownCoins: { [Player]: { [string]: { amount: number, dragon: boolean } } } = {}

local function coinOffer(player: Player, product: any): (number, boolean)
	local dragon = Dragons.isActive(player) == true
	local shown = shownCoins[player] and shownCoins[player][product.key]
	if shown and shown.dragon == dragon then
		return shown.amount, dragon
	end
	return coinPackAmount(player, product.grant, dragon), dragon
end

--- Name des Eis, das ein Robux-Ei-Angebot gibt ("BigPack" = Fossil-Ei 6, "MegaPack" = Spezial-Ei 7). nil = unbekannt.
local function eggNameFor(player: Player, pack: any, dragon: boolean?): string?
	local slot = if type(pack) == "string" then Eggs.legacyPackSlots[pack] else nil
	if slot == nil then
		return nil
	end
	local egg = Eggs.at(highestAgeOf(player, dragon), slot)
	if egg and dragon then
		return (require(ConfigFolder:WaitForChild("DragonEggs")) :: any).displayName("Tempel", egg.id) or egg.displayName
	end
	return if egg then egg.displayName else nil
end

--- Hat der Spieler dieses Einmal-Angebot schon gekauft (extra.Shop.bought[key])?
local function boughtBefore(profile: any, key: string): boolean
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	local list = if type(shop) == "table" then shop.bought else nil
	return type(list) == "table" and list[key] == true
end

--[[
	Roblox-Regel "Paid random items": In manchen Ländern dürfen bezahlte Zufallsitems nicht verkauft werden
	(PolicyService.ArePaidRandomItemsRestricted). true = gesperrt, false = erlaubt, nil = Abfrage läuft noch.
	Schlägt die Abfrage fehl, bleibt es gesperrt (im Live-Spiel) und wird später nochmal versucht.
]]
local paidRandomRestricted: { [Player]: boolean } = {}
--- 21.12.2026: PolicyService.IsPaidItemTradingAllowed (Dinos tauschen). nil = Abfrage läuft noch.
local paidTradingAllowed: { [Player]: boolean } = {}

local function checkPolicy(player: Player, attempt: number?)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if player.Parent == nil then
		return
	end
	if ok and type(info) == "table" then
		paidRandomRestricted[player] = info.ArePaidRandomItemsRestricted == true
		paidTradingAllowed[player] = info.IsPaidItemTradingAllowed == true
	elseif RunService:IsStudio() then
		-- Studio kennt keine Länder-Regeln: erlauben, damit man testen kann
		paidRandomRestricted[player] = false
		paidTradingAllowed[player] = true
	else
		paidRandomRestricted[player] = true
		paidTradingAllowed[player] = false
		-- 21.12.2026: anfangs schnell, dann jede Minute weiter versuchen (sonst bliebe der Shop bis zum Verlassen zu)
		local n = (attempt or 1) + 1
		task.delay(math.min(5 * n, 60), checkPolicy, player, n)
	end
	-- 22.12.2026: Glück gegen Werbung nur dort, wo auch Glück gegen Robux erlaubt ist
	player:SetAttribute(Monetization.adLuck.allowedAttribute, paidRandomRestricted[player] == false)
	if pushStatus then
		pushStatus(player)
	end
end

--- 21.12.2026: Darf dieser Spieler Dinos tauschen? true / false, nil = Abfrage läuft noch (TradeService).
function MonetizationService.isTradingAllowed(player: Player): boolean?
	return paidTradingAllowed[player]
end

--- 21.12.2026: Sperre nach Länder-Regel für ein Angebot (Pass oder Produkt): (Code, Text) oder nil.
--- Alles ausser Monetization.allowedWhenRandomRestricted ist in gesperrten Ländern nicht kaufbar.
local function regionBlock(player: Player, key: string): (string?, string?)
	if Monetization.allowedWhenRandomRestricted[key] == true then
		return nil, nil
	end
	local restricted = paidRandomRestricted[player]
	if restricted == nil then
		return "policyPending", "Checking …"
	elseif restricted then
		return "paidRandomRestricted", Monetization.texts.paidRandomRestricted
	end
	return nil, nil
end

--- Ei-Guthaben (extra.Shop.eggCredits[pack]) um `delta` ändern. Wartet nie. Rückgabe: (ok, neuer Stand).
local function addEggCredits(player: Player, pack: string, delta: number): (boolean, number)
	local ok, total = Data.update(player, function(profile: any): number
		local shop = profile.extra.Shop
		if type(shop) ~= "table" then
			shop = {}
			profile.extra.Shop = shop
		end
		local credits = shop.eggCredits
		if type(credits) ~= "table" then
			credits = {}
			shop.eggCredits = credits
		end
		local current = tonumber(credits[pack]) or 0
		local value = math.max(math.floor(current + delta), 0)
		credits[pack] = if value > 0 then value else nil
		return value
	end)
	return ok == true, tonumber(total) or 0
end

--- Erstes offenes Ei-Guthaben (pack, Anzahl) oder nil.
local function nextEggCredit(player: Player): (string?, number)
	local profile = Data.getProfile(player)
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	local credits = if type(shop) == "table" then shop.eggCredits else nil
	if type(credits) ~= "table" then
		return nil, 0
	end
	for pack, count in credits do
		if type(pack) == "string" and type(count) == "number" and count >= 1 and Eggs.legacyPackSlots[(string.gsub(pack, ShopPacks.dragonSuffix .. "$", ""))] ~= nil then
			return pack, math.floor(count)
		end
	end
	return nil, 0
end

local redeeming: { [Player]: boolean } = {}

--[[
	Öffnet gekaufte Robux-Eier (Guthaben). Läuft höchstens einmal pro Spieler. Zuerst wird das Guthaben abgezogen,
	dann geöffnet (DrawService.grantPack, ohne Kosten); geht das Öffnen nicht (Inventar voll), kommt es zurück
	und es wird nach Monetization.eggCredits.retrySeconds erneut versucht.
]]
local function redeemEggCredits(player: Player)
	if redeeming[player] then
		return
	end
	redeeming[player] = true
	task.spawn(function()
		local cfg = Monetization.eggCredits or {}
		local maxPer = math.max(math.floor(tonumber(cfg.maxPerOpen) or 10), 1)
		local retrySeconds = math.max(tonumber(cfg.retrySeconds) or 30, 5)
		local maxRetries = math.max(math.floor(tonumber(cfg.maxRetries) or 20), 0)
		local tries = 0
		local cap = maxPer
		local told = false
		while player.Parent ~= nil and tries <= maxRetries do
			local pack, count = nextEggCredit(player)
			if pack == nil then
				break
			end
			local drawService = getService("DrawService")
			if drawService == nil or type(drawService.grantPack) ~= "function" then
				tries += 1
				task.wait(retrySeconds)
				continue
			end
			local n = math.min(count, cap)
			local took = addEggCredits(player, pack, -n)
			if not took then
				break
			end
			local basePack, dragons = string.gsub(pack, ShopPacks.dragonSuffix .. "$", "") -- Eier aus dem Shop der Drachenwelt
			local ok, opened, code = pcall(drawService.grantPack, player, basePack, nil, n, true, dragons > 0)
			if ok and opened == true then
				cap = maxPer
			else
				addEggCredits(player, pack, n)
				if ok and code == "packFull" and n > 1 then
					cap = 1 -- nicht genug Platz für alle: einzeln weiter
				else
					tries += 1
					if not told then
						told = true
						local left = select(2, nextEggCredit(player))
						sendPurchaseResult(player, {
							key = "EggCredits",
							kind = "product",
							success = false,
							message = Monetization.fill(Monetization.texts.eggsWaiting, { count = left }),
						})
					end
					task.wait(retrySeconds)
				end
			end
		end
		redeeming[player] = nil
	end)
end

--- Zusätzliche Inventarplätze aus dem Saison-Pass (SeasonPassService führt sie in extra.SeasonPass).
local function getBonusInventorySlots(profile: any): number
	local extra = profile.extra and profile.extra.SeasonPass
	if type(extra) ~= "table" then
		return 0
	end
	local bonus = extra.bonusInventorySlots
	if type(bonus) ~= "number" or bonus ~= bonus or bonus < 0 then
		return 0
	end
	return math.floor(bonus)
end

--- true, wenn alle Begleiter-Gamepasses echte IDs haben und Roblox sicher geantwortet hat.
--- Nur dann dürfen Begleiter-Slots auch verkleinert werden (z. B. nach einer Rückerstattung).
local function companionOwnershipIsDefinitive(state: PlayerState): boolean
	if isStudioTest() then
		return false
	end
	for _, tier in Companions.tiers do
		local pass = Monetization.gamepassByKey[tier.gamepassKey]
		if pass == nil or pass.id == 0 or not state.checked[tier.gamepassKey] then
			return false
		end
	end
	return true
end

function MonetizationService.refreshEffects(player: Player)
	local state = states[player]
	if state == nil or not Data.isLoaded(player) then
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return
	end

	-- Inventar: Basis (+ Gamepass) + Saison-Pass-Bonus. setInventorySlots schrumpft nie, also
	-- ist mehrfaches Anwenden (jeder Beitritt) harmlos.
	-- Fehler-Runde 07.12.2026: nur bestätigter Besitz (ownsConfirmed), siehe Sicherheit S1.
	local hasInventoryPass = ownsConfirmed(player, "InventorySlots")
	-- Welle E 08.12.2026: + gekaufte "Mehr Platz"-Stufen (extra.Shop.slotUpgrades), sonst würde ein später
	-- gekaufter Gamepass sie überdecken (setInventorySlots hebt nur auf das Ziel an).
	local boughtSlots = Draw.getBoughtSlots(readShopCount(profile, "slotUpgrades"))
	-- 20.12.2026: Robux-Käufe "+500 Inventarplätze" (extra.Shop.inventoryPlus)
	local plusSlots = readShopCount(profile, "inventoryPlus") * Monetization.inventoryPlus.slots
	local inventoryTarget = Draw.getInventorySlots(hasInventoryPass) + getBonusInventorySlots(profile) + boughtSlots + plusSlots
	if inventoryTarget > profile.inventorySlots then
		local ok, err = Data.setInventorySlots(player, inventoryTarget)
		if not ok then
			warn(`[Monetization] Inventarplätze für {player.Name} nicht gesetzt: {tostring(err)}`)
		end
	end

	-- Pets (vorher Begleiter): Gesamtzahl der höchsten besessenen Stufe (5/10/20), sonst gratis, plus
	-- Rebirth-Bonusplatz (Welle A 08.12.2026: ab Rebirth 10 +1). Ohne die Rebirths würde ein Verkleinern nach
	-- einer Rückerstattung den Bonusplatz wieder wegnehmen.
	local ownedKeys: { [string]: boolean } = {}
	for _, tier in Companions.tiers do
		if ownsConfirmed(player, tier.gamepassKey) then
			ownedKeys[tier.gamepassKey] = true
		end
	end
	local rebirthRecord = (profile :: any).rebirth
	local rebirthCount = if type(rebirthRecord) == "table" and type(rebirthRecord.count) == "number"
		then rebirthRecord.count
		else 0
	local companionTarget = Companions.getMaxSlots(ownedKeys, rebirthCount)
	local current = profile.companionSlots
	if
		companionTarget > current
		or (companionTarget < current and state.ownershipLoaded and companionOwnershipIsDefinitive(state))
	then
		local ok, err = Data.setCompanionSlots(player, companionTarget)
		if not ok then
			warn(`[Monetization] Begleiter-Slots für {player.Name} nicht gesetzt: {tostring(err)}`)
		end
	end
end

---------------------------------------------------------------------------
-- Status an den Client
---------------------------------------------------------------------------

--- Kauf ohne echte ID simulieren? Nur in Studio: mit studioTest.enabled, oder Angebote mit studioBuy (22.12.2026).
local function canSimulate(entry: any): boolean
	return entry.id == 0
		and RunService:IsStudio()
		and Monetization.studioTest.simulatePurchases == true
		and (isStudioTest() or entry.studioBuy == true)
end

local function isAvailable(entry: any): boolean
	return entry.id ~= 0 or canSimulate(entry)
end

--- Shop-Ausbau 08.12.2026: Faktor einer Trank-ID (Luck.potionTiers / Luck.potion), 1 = unbekannt.
local function potionMultiplier(potionId: any): number
	for _, tier in Luck.potionTiers do
		if tier.id == potionId then
			return tier.multiplier
		end
	end
	if potionId == Luck.potion.id then
		return Luck.potion.multiplier
	end
	return 1
end

--- Shop-Ausbau 08.12.2026: Warum ein Produkt gerade nicht kaufbar ist (Server prüft dasselbe in
--- onRequestPurchase). Rückgabe: (Code, fertiger Text, availableAt) oder nil.
local function blockedReason(player: Player, product: any): (string?, string?, number?)
	-- Store 10.12.2026: Einmal-Angebote (Starter Pack) und Länder ohne bezahlte Zufallsitems
	if product.oncePerPlayer == true and boughtBefore(Data.getProfile(player), product.key) then
		return "oncePerPlayer", Monetization.texts.oncePerPlayer, nil
	end
	local regionCode, regionText = regionBlock(player, product.key)
	if regionCode ~= nil then
		return regionCode, regionText, nil
	end
	-- Shop-Neubau 18.12.2026: Pakete (BALD, Zeitfenster, erster Kampf, Ende, schon alles)
	local packCode, packText, packAt = ShopPacks.blocked(player, product)
	if packCode ~= nil then
		return packCode, packText, packAt
	end
	local grant = product.grant
	if type(grant) ~= "table" then
		return nil, nil, nil
	end
	if grant.kind == "coins" then
		-- 22.12.2026: über dem Höchststand ginge gekauftes Geld verloren
		if Data.getCoins(player) + coinOffer(player, product) > Data.Config.MaxCoins then
			return "coinsFull", Monetization.texts.coinsFull, nil
		end
	elseif grant.kind == "serverLuck" then
		local ok, code, text = Boosts.checkServerLuck(grant.tier)
		if not ok then
			return code, text, nil
		end
	elseif grant.kind == "meteorNuke" then
		local ok, code, text, availableAt = Boosts.checkNuke()
		if not ok then
			return code, text, availableAt
		end
	elseif grant.kind == "rebirthSkip" then
		local maxStock = math.max(math.floor(tonumber(Monetization.rebirthSkip.maxStock) or 10), 1)
		local count = MonetizationService.getRebirthSkips(player)
		if count + math.max(math.floor(tonumber(grant.count) or 1), 1) > maxStock then
			return "rebirthSkipFull", Monetization.fill(Monetization.texts.rebirthSkipFull, { count = count }), nil
		end
	elseif grant.kind == "rebirthFill" then
		-- Welle E 08.12.2026: nur, wenn das Glück noch nicht am Deckel ist und kein Guthaben-Stau entsteht
		local count = readShopCount(Data.getProfile(player), "luckFills")
		local maxStock = math.max(math.floor(tonumber(Monetization.rebirthFill and Monetization.rebirthFill.maxStock) or 3), 1)
		if count >= maxStock then
			return "rebirthFillFull", Monetization.fill(Monetization.texts.rebirthFillFull, { count = count }), nil
		end
		local rebirthService = getService("RebirthService")
		if rebirthService and type(rebirthService.canFill) == "function" then
			local okCall, can, code = pcall(rebirthService.canFill, player)
			if okCall and can ~= true then
				if code == "skipNotNeeded" or code == "maxReached" then
					return "rebirthFillNotNeeded", Monetization.texts.rebirthFillNotNeeded, nil
				end
				return tostring(code or "unavailable"), Monetization.texts.rebirthFillNotNeeded, nil
			end
		end
	elseif grant.kind == "playtimeSkipAll" then
		local playtime = getService("PlaytimeService")
		if playtime and type(playtime.canSkipAll) == "function" then
			local okCall, can = pcall(playtime.canSkipAll, player)
			if okCall and can ~= true then
				return "playtimeSkipAllNotNeeded", Monetization.texts.playtimeSkipAllNotNeeded, nil
			end
		end
	elseif grant.kind == "inventoryPlus" or grant.kind == "parkPlus" then
		if readShopCount(Data.getProfile(player), grant.kind) >= Monetization[grant.kind].max then
			return "oncePerPlayer", "You already have all upgrades.", nil
		end
	elseif grant.kind == "traitReroll" then
		local count = readShopCount(Data.getProfile(player), "traitRerolls")
		local maxStock = math.max(math.floor(tonumber(Monetization.traitReroll and Monetization.traitReroll.maxStock) or 5), 1)
		if count >= maxStock then
			return "traitRerollFull", Monetization.fill(Monetization.texts.traitRerollFull, { count = count }), nil
		end
	end
	return nil, nil, nil
end

local function buildStatus(player: Player): { [string]: any }
	local state = states[player]
	local gamepasses = {}
	for _, pass in Monetization.gamepasses do
		-- Welle E 08.12.2026: "owned" = echter Besitz (kaufbar, solange nur der Gamepass der Sitzung wirkt)
		local owned = ownsPassRaw(player, pass.key)
		local sessionActive = state ~= nil and state.sessionPass == pass.key
		local regionCode, regionText = regionBlock(player, pass.key)
		table.insert(gamepasses, {
			key = pass.key,
			displayName = pass.displayName,
			description = pass.description,
			priceRobux = pass.priceRobux,
			owned = owned,
			sessionActive = sessionActive,
			sessionText = if sessionActive then Monetization.texts.sessionPassOwned else nil,
			-- Shop-Ausbau 08.12.2026: Kauf-Ereignis da, Roblox-Bestätigung fehlt (Pass wirkt erst danach)
			pending = owned and pass.needsConfirmation == true and not ownsConfirmed(player, pass.key),
			available = isAvailable(pass),
			showsOdds = Monetization.oddsEffects[pass.key] ~= nil,
			tab = pass.tab,
			order = pass.order,
			icon = pass.icon,
			tier = pass.tier,
			needsConfirmation = pass.needsConfirmation == true,
			blockedCode = regionCode, -- 21.12.2026: Länder-Regel
			blockedText = regionText,
		})
	end
	local products = {}
	for _, product in Monetization.products do
		local grant = if type(product.grant) == "table" then product.grant else nil
		local grantKind = if grant then grant.kind else nil
		local multiplier: number? = nil
		local seconds: number? = nil
		if grantKind == "potion" then
			multiplier = potionMultiplier(grant.potionId)
			seconds = grant.seconds
		elseif grantKind == "maxLuck" then
			multiplier = Luck.maxLuck.multiplier
			seconds = grant.seconds
		elseif grantKind == "serverLuck" then
			local tier = Monetization.serverLuck.tiers[grant.tier]
			multiplier = if tier then tier.multiplier else nil
			seconds = if tier then tier.seconds else nil
		elseif grantKind == "meteorNuke" then
			multiplier = Monetization.meteorNuke.afterglow.multiplier
			seconds = Monetization.meteorNuke.afterglow.seconds
		end
		local coinAmount: number? = nil
		if grantKind == "coins" then
			-- 22.12.2026: genau diese Menge zeigt die Karte und bekommt der Käufer
			local inDragons = Dragons.isActive(player) == true
			coinAmount = coinPackAmount(player, grant, inDragons)
			shownCoins[player] = shownCoins[player] or {}
			shownCoins[player][product.key] = { amount = coinAmount :: number, dragon = inDragons }
		end
		local blockedCode, blockedText, availableAt = blockedReason(player, product)
		-- Store 10.12.2026: was die Karte zeigt (Münzen dieses Spielers, Ei-Name, Pack-Inhalt)
		local contents: { [string]: any }? = nil
		local dragon = Dragons.isActive(player) -- 21.12.2026: Scales, Crystals und Drachen-Eier
		if grantKind == "coins" then
			contents = { coins = coinAmount }
		elseif grantKind == "eggs" then
			contents = { eggs = math.max(math.floor(tonumber(grant.count) or 1), 1), eggName = eggNameFor(player, grant.pack, dragon), eggPack = grant.pack }
		elseif grantKind == "bundle" then
			local eggs = if type(grant.eggs) == "table" then grant.eggs else nil
			local potion = if type(grant.potion) == "table" then grant.potion else nil
			contents = {
				coins = coinsFor(player, grant.coins, dragon),
				fossils = math.max(math.floor(tonumber(grant.fossils) or 0), 0) * (if dragon then Dragons.fossilFactor else 1),
				potionMultiplier = if potion then potionMultiplier(potion.potionId) else nil,
				potionSeconds = if potion then potion.seconds else nil,
				maxLuckSeconds = grant.maxLuck,
				eggs = if eggs then math.max(math.floor(tonumber(eggs.count) or 1), 1) else nil,
				eggName = if eggs then eggNameFor(player, eggs.pack, dragon) else nil,
				eggPack = if eggs then eggs.pack else nil,
			}
		end
		local onceBought = product.oncePerPlayer == true and boughtBefore(Data.getProfile(player), product.key)
		table.insert(products, {
			key = product.key,
			displayName = if dragon then Dragons.shopText(product.displayName) else product.displayName,
			description = if coinAmount
				then `{Dragons.amountText(coinAmount)} {if dragon then Dragons.scalesName else "coins"}. Grows with your progress.`
				elseif dragon then Dragons.shopText(product.description or "")
				else product.description,
			priceRobux = product.priceRobux,
			currencyAmount = if dragon and product.currencyAmount then product.currencyAmount * Dragons.fossilFactor else product.currencyAmount,
			available = isAvailable(product),
			showsOdds = Monetization.oddsEffects[product.key] ~= nil,
			owned = if product.key == SEASON_PREMIUM_KEY
				then MonetizationService.ownsPass(player, SEASON_PREMIUM_KEY)
				elseif onceBought then true
				else nil,
			tab = product.tab,
			order = product.order,
			icon = if dragon and grantKind == "coins" then "coins" else product.icon,
			tier = product.tier,
			oncePerPlayer = product.oncePerPlayer == true,
			contents = contents,
			grantKind = grantKind,
			multiplier = multiplier,
			seconds = seconds,
			blockedCode = blockedCode,
			blockedText = blockedText,
			availableAt = availableAt,
			pack = ShopPacks.describe(player, product), -- Shop-Neubau 18.12.2026
		})
	end

	local potionId = MonetizationService.getLuckPotionId()
	local profile = Data.getProfile(player)
	local potion = profile and profile.potions[potionId]

	-- Shop-Ausbau 08.12.2026: alle Glückstrank-Stufen und Max-Glück
	local now = os.time()
	local potions = {}
	for _, tier in Luck.potionTiers do
		local expiresAt = Data.getPotionExpiry(player, tier.id)
		table.insert(potions, {
			id = tier.id,
			multiplier = tier.multiplier,
			expiresAt = expiresAt,
			active = expiresAt > now,
		})
	end
	local maxLuckExpiresAt = Data.getPotionExpiry(player, Luck.maxLuck.id)

	return {
		ready = state ~= nil and state.ownershipLoaded,
		serverTime = os.time(),
		gamepasses = gamepasses,
		products = products,
		vip = MonetizationService.hasVip(player),
		seasonPassPremium = MonetizationService.ownsPass(player, SEASON_PREMIUM_KEY),
		luckPotion = {
			id = potionId,
			expiresAt = if potion then potion.expiresAt else 0,
			stock = if potion then potion.stock else 0,
			active = MonetizationService.isLuckPotionActive(player),
			durationSeconds = Luck.potion.durationSeconds,
			multiplier = Luck.potion.multiplier,
		},
		currencyName = Economy.currency.displayName,
		potions = potions,
		maxLuck = {
			expiresAt = maxLuckExpiresAt,
			active = maxLuckExpiresAt > now,
			multiplier = Luck.maxLuck.multiplier,
		},
		rebirthSkips = MonetizationService.getRebirthSkips(player),
		boosts = Boosts.build(player),
		-- Shop-Neubau 18.12.2026: Trank-Vorrat und aktive Tränke (Inventar "Tränke"), Dauer-Vorteile, Rahmen
		potionBag = ShopPacks.bagStatus(player),
		frames = ShopPacks.getFrames(player),
		frameChoice = ShopPacks.getFrameChoice(player), -- 21.12.2026: gewählter Kartenrahmen
		packEggs = ShopPacks.queued(player),
		secretChoice = ShopPacks.getSecretChoice(player), -- gewähltes Secret-Ei (Config.SecretEggs-ID)
	}
end

local pushScheduled: { [Player]: boolean } = {}

--- Schickt dem Client den Status (gebündelt: höchstens alle 0.25 s).
function pushStatus(player: Player)
	if pushScheduled[player] then
		return
	end
	pushScheduled[player] = true
	task.delay(0.25, function()
		pushScheduled[player] = nil
		if player.Parent == nil or states[player] == nil then
			return
		end
		local ok, status = pcall(buildStatus, player)
		if ok then
			remotes.StatusChanged:FireClient(player, status)
		else
			warn(`[Monetization] Status für {player.Name} fehlgeschlagen: {tostring(status)}`)
		end
	end)
end

function sendPurchaseResult(player: Player, result: { [string]: any })
	if player.Parent ~= nil then
		remotes.PurchaseResult:FireClient(player, result)
	end
end

---------------------------------------------------------------------------
-- Besitz-Abfrage bei Roblox
---------------------------------------------------------------------------

--- Fragt Roblox mit Wiederholungen. Rückgabe: (sichereAntwort, besessen).
local function queryOwnership(player: Player, passId: number): (boolean, boolean)
	local cfg = Monetization.ownershipCheck
	local delay = cfg.retryDelaySeconds
	for attempt = 1, cfg.attempts do
		if player.Parent == nil then
			return false, false
		end
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return true, result == true
		end
		if attempt < cfg.attempts then
			warn(`[Monetization] UserOwnsGamePassAsync({passId}) für {player.Name} fehlgeschlagen (Versuch {attempt}): {tostring(result)}`)
			task.wait(delay)
			delay *= 2
		else
			warn(`[Monetization] UserOwnsGamePassAsync({passId}) für {player.Name} endgültig fehlgeschlagen: {tostring(result)}`)
		end
	end
	return false, false
end

--- Markiert einen Gamepass als besessen. Feuert PassChanged nur, wenn sich etwas geändert hat.
--- confirmed = true nur nach "besessen" von UserOwnsGamePassAsync (Fehler-Runde 07.12.2026, Sicherheit S1).
--- Ein Kauf-Ereignis allein (confirmed = false) setzt weder checked noch confirmed.
local function markOwned(player: Player, key: string, confirmed: boolean)
	local state = states[player]
	if state == nil then
		return
	end
	local before = MonetizationService.ownsPass(player, key)
	-- Shop-Ausbau 08.12.2026: Pässe mit needsConfirmation wirken erst nach der Bestätigung.
	local effectBefore = MonetizationService.hasPassEffect(player, key)
	state.owned[key] = true
	if confirmed then
		state.checked[key] = true
		state.confirmed[key] = true
	end
	MonetizationService.refreshEffects(player)
	if
		(not before and MonetizationService.ownsPass(player, key))
		or (not effectBefore and MonetizationService.hasPassEffect(player, key))
	then
		MonetizationService.PassChanged:Fire(player, key)
	end
	pushStatus(player)
end

local function checkAllPasses(player: Player)
	local state = states[player]
	if state == nil then
		return
	end

	local toCheck = {}
	for _, pass in Monetization.gamepasses do
		if pass.id ~= 0 and not state.checked[pass.key] then
			table.insert(toCheck, pass)
		end
	end

	-- Alle Abfragen gleichzeitig, dann gemeinsam auswerten.
	local remaining = #toCheck
	local finished = Signal.new()
	for _, pass in toCheck do
		task.spawn(function()
			local definitive, owned = queryOwnership(player, pass.id)
			if states[player] == state and definitive then
				state.checked[pass.key] = true
				if owned and not state.confirmed[pass.key] then
					markOwned(player, pass.key, true)
				end
			end
			remaining -= 1
			if remaining == 0 then
				finished:Fire()
			end
		end)
	end
	if remaining > 0 then
		finished:Wait()
	end

	if states[player] ~= state or player.Parent == nil then
		return
	end

	local allDefinitive = true
	for _, pass in Monetization.gamepasses do
		if pass.id ~= 0 and not state.checked[pass.key] then
			allDefinitive = false
			break
		end
	end

	if not state.ownershipLoaded and allDefinitive then
		state.ownershipLoaded = true
		MonetizationService.refreshEffects(player)
		MonetizationService.OwnershipLoaded:Fire(player)
		pushStatus(player)
	elseif not allDefinitive then
		-- Bis dahin gilt "nicht besessen"; Slots werden in der Zeit nie verkleinert.
		MonetizationService.refreshEffects(player)
		pushStatus(player)
		if state.rechecks < Monetization.ownershipCheck.maxRechecks then
			state.rechecks += 1
			task.delay(Monetization.ownershipCheck.recheckSeconds, function()
				if states[player] == state then
					checkAllPasses(player)
				end
			end)
		else
			warn(`[Monetization] Gamepass-Besitz von {player.Name} konnte nicht vollständig geprüft werden. Beim nächsten Beitritt erneut.`)
		end
	end
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	local state: PlayerState = {
		owned = {},
		checked = {},
		simulated = {},
		ownershipLoaded = false,
		rechecks = 0,
		oddsShownAt = {},
		promptedAt = {},
		confirmed = {},
	}
	states[player] = state
	-- 21.12.2026: Drachenwelt betreten/verlassen -> Shop neu schicken; gezeigte Chancen gelten nicht mehr
	player:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(function()
		table.clear(state.oddsShownAt)
		pushStatus(player)
	end)
	task.spawn(checkAllPasses, player)
	-- Store 10.12.2026: Länder-Regel für Robux-Eier abfragen, offene Ei-Guthaben öffnen
	task.spawn(checkPolicy, player)
	task.spawn(function()
		if Data.waitForProfile(player, 60) ~= nil then
			redeemEggCredits(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
	paidRandomRestricted[player] = nil
	paidTradingAllowed[player] = nil
	shownCoins[player] = nil
	pushScheduled[player] = nil
end

--[[
	Fehler-Runde 07.12.2026 (Sicherheit S1): Server-Gegenprüfung nach einem Kauf-Ereignis mit Server-Fenster.
	Fragt Roblox mehrmals (Config.Monetization.ownershipCheck.purchaseVerifyDelays). Bei "besessen" werden
	die dauerhaften Wirkungen (Plätze) gutgeschrieben. Kommt nie eine Bestätigung, bleibt es bei den
	Sitzungs-Wirkungen; beim nächsten Beitritt entscheidet die normale Abfrage.
	STUDIO-TEST: UserOwnsGamePassAsync merkt sich Antworten. Prüfen, ob die Antwort nach einem echten Kauf
	im selben Server schon "besessen" liefert (sonst gibt es die Plätze erst beim nächsten Beitritt).
]]
local function verifyPurchase(player: Player, state: PlayerState, pass: any)
	local delays = Monetization.ownershipCheck.purchaseVerifyDelays or { 3, 15, 60, 180 }
	for _, delaySeconds in delays do
		task.wait(delaySeconds)
		if states[player] ~= state or player.Parent == nil then
			return
		end
		if state.confirmed[pass.key] then
			return
		end
		local definitive, owned = queryOwnership(player, pass.id)
		if states[player] ~= state or player.Parent == nil then
			return
		end
		if definitive and owned then
			markOwned(player, pass.key, true)
			if pass.needsConfirmation == true then
				-- Shop-Ausbau 08.12.2026: neue Pässe wirken erst jetzt.
				sendPurchaseResult(player, {
					key = pass.key,
					kind = "gamepass",
					success = true,
					message = `{pass.displayName} is now active!`,
				})
			end
			return
		end
	end
	warn(`[Monetization] Kauf von "{pass.key}" durch {player.Name} ({player.UserId}) wurde von Roblox nicht bestätigt. Plätze erst nach Bestätigung (spätestens beim nächsten Beitritt).`)
end

--- Kauf eines Gamepasses im Spiel (MarketplaceService.PromptGamePassPurchaseFinished).
-- Agent 35: Die frühere Annahme "der Client kann das Ereignis nicht auslösen" ist NICHT gesichert.
-- Laut mehreren DevForum-Berichten können Exploiter das Ereignis mit wasPurchased = true fälschen
-- (umstritten, eine offizielle Aussage von Roblox dazu fehlt). Darum vorsichtshalber:
--   1. Typen prüfen (die Argumente können vom Client stammen).
--   2. "gekauft" nur glauben, wenn der SERVER kurz vorher genau dieses Kauf-Fenster geöffnet hat
--      (onRequestPurchase). Ein Fenster gilt für genau eine Gutschrift.
--   3. Ohne passendes Fenster: Roblox fragen (UserOwnsGamePassAsync) und nur bei "besessen" gutschreiben.
-- STUDIO-TEST: Das schliesst die Lücke NICHT ganz. Wer zuerst RequestPurchase schickt und dann das
-- Ereignis fälscht, kommt weiterhin durch (falls das Fälschen funktioniert). Restrisiko und
-- Auswege: docs/systeme/Sicherheit.md, Befund S1.
local function onGamePassPurchaseFinished(player: any, gamePassId: any, wasPurchased: any)
	if not isPlayer(player) or type(gamePassId) ~= "number" or type(wasPurchased) ~= "boolean" then
		return
	end
	local pass = Monetization.getGamepassById(gamePassId)
	if pass == nil then
		-- Agent 35: Meldung gedrosselt (ein gefälschtes Ereignis soll das Log nicht fluten).
		if Net.rateLimit(player, "Monetization.PassFinishedUnknown", 0.1) then
			warn(`[Monetization] Kauf eines unbekannten Gamepasses {gamePassId} durch {player.Name} (nicht in Config).`)
		end
		return
	end
	local state = states[player]
	if state == nil or pass.id == 0 then
		return
	end

	if not wasPurchased then
		-- Der Merker bleibt stehen: Öffnet der Client das Fenster doppelt, meldet Roblox unter
		-- Umständen erst "abgebrochen" und danach den echten Kauf. Der darf nicht verloren gehen.
		sendPurchaseResult(player, { key = pass.key, kind = "gamepass", success = false, message = "Purchase cancelled." })
		return
	end

	-- Ein Server-Fenster gilt für genau eine Gutschrift.
	local promptedAt = state.promptedAt[pass.key]
	state.promptedAt[pass.key] = nil
	local expected = promptedAt ~= nil and os.clock() - promptedAt <= GAMEPASS_PROMPT_WINDOW_SECONDS

	if expected then
		print(`[Monetization] Gamepass "{pass.key}" im Spiel gekauft: {player.Name} ({player.UserId}).`)
		shopFunnel(player, 3, pass.key)
		-- Fehler-Runde 07.12.2026: nur vorläufig (Sitzung), dauerhafte Wirkungen erst nach verifyPurchase.
		markOwned(player, pass.key, false)
		task.spawn(verifyPurchase, player, state, pass)
		sendPurchaseResult(player, {
			key = pass.key,
			kind = "gamepass",
			success = true,
			-- Shop-Ausbau 08.12.2026: neue Pässe wirken erst nach der Roblox-Bestätigung (verifyPurchase).
			message = if pass.needsConfirmation == true
				then Monetization.fill(Monetization.texts.pendingConfirmation, { name = pass.displayName })
				else `Thank you! {pass.displayName} is now active.`,
			pending = pass.needsConfirmation == true,
		})
		return
	end

	-- Kein Server-Fenster offen: nicht glauben, sondern Roblox fragen (wartet, darum eigener Thread).
	-- Höchstens eine Prüfung alle 10 Sekunden pro Spieler (Schutz gegen Ereignis-Spam).
	if not Net.rateLimit(player, "Monetization.PassFinishedUnprompted", 0.1) then
		return
	end
	warn(
		`[Monetization] "Gekauft"-Ereignis für "{pass.key}" von {player.Name} ({player.UserId}) ohne Kauf-Fenster des Servers. Besitz wird bei Roblox geprüft.`
	)
	task.spawn(function()
		local definitive, owned = queryOwnership(player, pass.id)
		if states[player] ~= state or player.Parent == nil then
			return
		end
		if definitive and owned then
			markOwned(player, pass.key, true)
			sendPurchaseResult(player, {
				key = pass.key,
				kind = "gamepass",
				success = true,
				message = `Thank you! {pass.displayName} is now active.`,
			})
		else
			-- STUDIO-TEST: UserOwnsGamePassAsync merkt sich Antworten. Nach einem echten Kauf im Spiel
			-- kann hier noch "nicht besessen" kommen; beim nächsten Beitritt stimmt die Antwort.
			sendPurchaseResult(player, {
				key = pass.key,
				kind = "gamepass",
				success = false,
				message = "The purchase could not be confirmed. If you bought it, please rejoin the game.",
			})
		end
	end)
end

--- Nur für die Meldung "abgebrochen". Gutgeschrieben wird ausschliesslich in ProcessReceipt.
local function onProductPurchaseFinished(userId: number, productId: number, isPurchased: boolean)
	-- Welle E 08.12.2026: abgebrochen -> Kauf-Sperre sofort weg; gekauft -> bis der Beleg verarbeitet ist
	-- (processPurchase), höchstens Monetization.purchaseBusySeconds.
	if not isPurchased then
		local buyer = Players:GetPlayerByUserId(userId)
		local buyerState = if buyer then states[buyer] else nil
		if buyerState then
			buyerState.productPromptAt = nil
		end
	end
	if isPurchased then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	local product = Monetization.getProductById(productId)
	if player and product then
		sendPurchaseResult(player, { key = product.key, kind = "product", success = false, message = "Purchase cancelled." })
	end
end

---------------------------------------------------------------------------
-- Dev-Products: ProcessReceipt (EINZIGER Handler im Spiel)
---------------------------------------------------------------------------

--[[
	Liefert die grant-Funktion für Data.processReceipt. Sie wartet NIE und gibt true/false zurück.
	`info.message` wird für die Meldung an den Spieler gefüllt.
	Rückgabe nil: Produkt kann gerade nicht vergeben werden (z. B. Saison-Pass-Dienst fehlt).
]]
local function makeGrant(player: Player, product: any, info: { message: string }): (() -> boolean)?
	-- Shop-Ausbau 08.12.2026: Wirkung aus Config (product.grant). Alles hier wartet NIE.
	local grant = if type(product.grant) == "table" then product.grant else nil
	local kind = if grant then grant.kind else nil

	-- Shop-Neubau 18.12.2026: Pakete (Config/ShopPacks.luau)
	if kind == "pack" then
		return ShopPacks.makeGrant(player, product, info)
	end

	-- 20.12.2026 (Wunsch des Nutzers): mehr Inventarplätze, beliebig oft bis Monetization.inventoryPlus.max
	if kind == "inventoryPlus" then
		return function(): boolean
			local ok = addShopCount(player, "inventoryPlus", 1)
			if ok then
				MonetizationService.refreshEffects(player)
			end
			info.message = `+{Monetization.inventoryPlus.slots} inventory slots!`
			return ok
		end
	end
	-- 20.12.2026 (Wunsch des Nutzers): mehr Dinos im Park, beliebig oft bis Monetization.parkPlus.max
	if kind == "parkPlus" then
		return function(): boolean
			local ok = addShopCount(player, "parkPlus", 1)
			info.message = `+{Monetization.parkPlus.slots} slots in your park!`
			local park = getService("ParkService")
			if ok and park and type(park.capacityChanged) == "function" then
				task.defer(park.capacityChanged, player)
			end
			return ok
		end
	end

	if kind == "potion" then
		local potionId = grant.potionId
		local seconds = math.floor(tonumber(grant.seconds) or 0)
		if type(potionId) ~= "string" or seconds <= 0 then
			return nil
		end
		local multiplier = potionMultiplier(potionId)
		if grant.instant == true then -- 22.12.2026: Werbe-Belohnung, wirkt sofort
			return function(): boolean
				if type(Data.addPotionTime(player, potionId, seconds)) ~= "number" then
					return false
				end
				player:SetAttribute(Monetization.adLuck.untilAttribute, os.time() + seconds)
				info.message = Monetization.adLuck.texts.done
					:gsub("{times}", Luck.formatMultiplier(multiplier))
					:gsub("{minutes}", tostring(math.floor(seconds / 60)))
				return true
			end
		end
		return function(): boolean
			-- Shop-Neubau 18.12.2026: gekaufte Tränke gehen zuerst in den Vorrat (Inventar "Tränke"), wirken beim Benutzen
			local ok = ShopPacks.addBag(player, potionId, seconds, 1)
			info.message =
				`Luck potion {Luck.formatMultiplier(multiplier)} is in your inventory under "Potions". Drink it whenever you want!`
			return ok
		end
	end

	if kind == "maxLuck" then
		local seconds = math.floor(tonumber(grant.seconds) or 0)
		if seconds <= 0 then
			return nil
		end
		return function(): boolean
			local expiresAt = Data.addPotionTime(player, Luck.maxLuck.id, seconds)
			info.message =
				`Max luck active! For {math.floor(seconds / 60)} minutes your win luck counts as full, plus {Luck.formatMultiplier(Luck.maxLuck.multiplier)}.`
			return type(expiresAt) == "number"
		end
	end

	if kind == "rebirthSkip" then
		local count = math.max(math.floor(tonumber(grant.count) or 1), 1)
		return function(): boolean
			-- Bezahlt ist bezahlt: der Deckel maxStock wirkt nur vor dem Kauf-Fenster (onRequestPurchase).
			local ok, total = Data.update(player, function(profile: any): number
				local shop = profile.extra.Shop
				if type(shop) ~= "table" then
					shop = {}
					profile.extra.Shop = shop
				end
				local current = readRebirthSkips(profile)
				shop.rebirthSkips = current + count
				return shop.rebirthSkips
			end)
			info.message = `Rebirth without fossils added! You now have {tostring(total)}.`
			return ok == true
		end
	end

	-- Welle E 08.12.2026: Überspringen (Glück bis zum Deckel). Bezahlt ist bezahlt: ist das Glück beim Ankommen
	-- schon am Deckel, wird ein Guthaben gemerkt (extra.Shop.luckFills, gratis beim nächsten Rebirth.Skip).
	if kind == "rebirthFill" then
		local rebirthService = getService("RebirthService")
		if rebirthService == nil or type(rebirthService.fillLuck) ~= "function" then
			warn("[Monetization] RebirthService fehlt: Überspringen bleibt offen (NotProcessedYet).")
			return nil
		end
		return function(): boolean
			local filled, code = rebirthService.fillLuck(player, false)
			if filled then
				info.message = Monetization.texts.rebirthFillDone
				return true
			end
			if code == "notLoaded" then
				return false
			end
			local ok, total = addShopCount(player, "luckFills", 1)
			info.message = Monetization.fill(Monetization.texts.rebirthFillStored, { count = total })
			return ok
		end
	end

	-- Welle E 08.12.2026: Spielzeit "Alle überspringen" (Sitzung). Nichts mehr offen: Fossilien als Ausgleich.
	if kind == "playtimeSkipAll" then
		local playtime = getService("PlaytimeService")
		if playtime == nil or type(playtime.skipAll) ~= "function" then
			warn("[Monetization] PlaytimeService fehlt: Alle überspringen bleibt offen (NotProcessedYet).")
			return nil
		end
		return function(): boolean
			local skipped, code = playtime.skipAll(player)
			if skipped then
				info.message = Monetization.texts.playtimeSkipAllDone
				return true
			end
			if code == "notLoaded" then
				return false
			end
			local amount = math.max(math.floor(tonumber(Monetization.playtimeSkipAll and Monetization.playtimeSkipAll.refundFossils) or 0), 0)
			if amount <= 0 then
				info.message = Monetization.texts.playtimeSkipAllNotNeeded
				return true
			end
			amount = Dragons.scaled(player, amount, "Fossils")
			local ok = Data.addCurrency(player, amount)
			info.message = Monetization.fill(
				Monetization.texts.playtimeSkipAllRefund,
				{ amount = amount, currency = Economy.currency.displayName }
			)
			return ok == true
		end
	end

	-- Welle E 08.12.2026: Trait-Angebot neu würfeln. Kein Angebot offen: Guthaben (extra.Shop.traitRerolls).
	if kind == "traitReroll" then
		local rebirthService = getService("RebirthService")
		if rebirthService == nil or type(rebirthService.rerollTraitOffer) ~= "function" then
			warn("[Monetization] RebirthService fehlt: Trait-Reroll bleibt offen (NotProcessedYet).")
			return nil
		end
		return function(): boolean
			local rolled, code = rebirthService.rerollTraitOffer(player, false)
			if rolled then
				info.message = Monetization.texts.traitRerollDone
				return true
			end
			if code == "notLoaded" then
				return false
			end
			local ok, total = addShopCount(player, "traitRerolls", 1)
			info.message = Monetization.fill(Monetization.texts.traitRerollStored, { count = total })
			return ok
		end
	end

	if kind == "serverLuck" then
		local tier = grant.tier
		local def = Monetization.serverLuck.tiers[tier]
		if def == nil then
			return nil
		end
		return function(): boolean
			local ok = Boosts.grantServerLuck(player, tier)
			info.message =
				`Thank you! Server luck {Luck.formatMultiplier(def.multiplier)} is running for everyone on this server. {Monetization.texts.serverEndsNote}`
			return ok == true
		end
	end

	if kind == "meteorNuke" then
		local cfg = Monetization.meteorNuke
		local seconds = math.max(math.floor(tonumber(cfg.buyerMaxLuckSeconds) or 0), 0)
		return function(): boolean
			-- Zuerst prüfen, dann ändern: ist die Schlange voll, bleibt der Kauf offen (nichts halb gutgeschrieben).
			-- STUDIO-TEST: Meteor-Kauf im Studio-Test: kein "grant hat gewartet" im Log, Trophäe + Max-Glück genau einmal.
			if not Boosts.canQueueNuke() then
				return false
			end
			local readyNow = Boosts.checkNuke()
			local queued = not readyNow
			if seconds > 0 then
				Data.addPotionTime(player, Luck.maxLuck.id, seconds)
			end
			if type(cfg.trophyId) == "string" then
				Data.grantTrophy(player, cfg.trophyId)
			end
			local ok = Boosts.grantNuke(player)
			info.message = `Meteor {if queued then "ordered: it strikes after the cooldown" else "incoming"}! You have {math.floor(seconds / 60)} min of max luck and the trophy "{cfg.trophyName}".`
			return ok == true
		end
	end

	-- Münz-Pakete: die Menge, die beim Öffnen des Kauf-Fensters auf der Karte stand (22.12.2026), sonst neu gerechnet
	if kind == "coins" then
		local noted, notedDragon = ShopPacks.coinsOf(player, product.key)
		local dragon = if noted then notedDragon else (info :: any).dragon == true
		local amount = noted or coinPackAmount(player, grant, dragon)
		if amount <= 0 then
			return nil
		end
		return function(): boolean
			local _, err = Data.addCoins(player, amount, "robux", dragon)
			info.message = if dragon
				then `{Dragons.amountText(amount)} {Dragons.scalesName} added!`
				else Monetization.fill(Monetization.texts.coinsDone, { amount = Dragons.amountText(amount) })
			return err == nil
		end
	end

	-- Store 10.12.2026: Robux-Eier -> Guthaben, gleich danach geöffnet (redeemEggCredits wartet ausserhalb)
	if kind == "eggs" then
		local pack = grant.pack
		local count = math.max(math.floor(tonumber(grant.count) or 1), 1)
		if type(pack) ~= "string" or Eggs.legacyPackSlots[pack] == nil then
			return nil
		end
		return function(): boolean
			local dragon = (info :: any).dragon == true
			local ok = addEggCredits(player, if dragon then pack .. ShopPacks.dragonSuffix else pack, count)
			info.message = Monetization.fill(Monetization.texts.eggsDone, { count = count, egg = eggNameFor(player, pack, dragon) or "Eggs" })
			if ok then
				task.defer(redeemEggCredits, player)
			end
			return ok
		end
	end

	-- Store 10.12.2026: Packs (Starter/Advanced/Premium). Bezahlt ist bezahlt: einzelne Teile, die nicht gehen,
	-- werden gemeldet, aber der Beleg gilt (sonst gäbe es beim nächsten Versuch die anderen Teile doppelt).
	if kind == "bundle" then
		local dragon = (info :: any).dragon == true
		local coins = coinsFor(player, grant.coins, dragon)
		local fossils = math.max(math.floor(tonumber(grant.fossils) or 0), 0) * (if dragon then Dragons.fossilFactor else 1)
		local potion = if type(grant.potion) == "table" then grant.potion else nil
		local maxLuck = math.max(math.floor(tonumber(grant.maxLuck) or 0), 0)
		local eggs = if type(grant.eggs) == "table" and type(grant.eggs.pack) == "string" and Eggs.legacyPackSlots[grant.eggs.pack] ~= nil
			then grant.eggs
			else nil
		return function(): boolean
			if product.oncePerPlayer == true then
				Data.update(player, function(profile: any)
					local shop = profile.extra.Shop
					if type(shop) ~= "table" then
						shop = {}
						profile.extra.Shop = shop
					end
					if type(shop.bought) ~= "table" then
						shop.bought = {}
					end
					shop.bought[product.key] = true
				end)
			end
			if coins > 0 then
				local _, err = Data.addCoins(player, coins, "robux", dragon)
				if err then
					warn(`[Monetization] {product.key}: Münzen für {player.Name} nicht gutgeschrieben ({err})`)
				end
			end
			if fossils > 0 and Data.addCurrency(player, fossils, nil, dragon) ~= true then
				warn(`[Monetization] {product.key}: Fossilien für {player.Name} nicht gutgeschrieben`)
			end
			if potion and type(potion.potionId) == "string" and (tonumber(potion.seconds) or 0) > 0 then
				-- Shop-Neubau 18.12.2026: in den Trank-Vorrat statt sofort
				ShopPacks.addBag(player, potion.potionId, math.floor(tonumber(potion.seconds) :: number), 1)
			end
			if maxLuck > 0 then
				Data.addPotionTime(player, Luck.maxLuck.id, maxLuck)
			end
			if eggs then
				local count = math.max(math.floor(tonumber(eggs.count) or 1), 1)
				if addEggCredits(player, if dragon then eggs.pack .. ShopPacks.dragonSuffix else eggs.pack, count) then
					task.defer(redeemEggCredits, player)
				end
			end
			info.message = Monetization.fill(Monetization.texts.bundleDone, { name = product.displayName })
			return true
		end
	end

	if product.key == "LuckPotion30" then
		local potionId = MonetizationService.getLuckPotionId()
		local seconds = math.floor(Luck.potion.durationSeconds)
		return function(): boolean
			-- addPotionTime hängt an eine laufende Wirkung an (Zeit addiert sich).
			local expiresAt = Data.addPotionTime(player, potionId, seconds)
			info.message = `Luck potion active! It lasts {math.floor(seconds / 60)} minutes longer.`
			return type(expiresAt) == "number"
		end
	end

	if product.key == SEASON_PREMIUM_KEY then
		local seasonPass = getService("SeasonPassService")
		if seasonPass == nil or type(seasonPass.grantPremiumFromPurchase) ~= "function" then
			warn("[Monetization] SeasonPassService fehlt: Premium-Kauf bleibt offen (NotProcessedYet).")
			return nil
		end
		return function(): boolean
			local ok, compensated = seasonPass.grantPremiumFromPurchase(player)
			if compensated then
				info.message =
					`You already had premium this season. You get {Monetization.duplicatePremiumCompensation} {Economy.currency.displayName} instead.`
			else
				info.message = "Premium track unlocked! Claim your rewards."
			end
			return ok == true
		end
	end

	-- 16.12.2026 (Wunsch des Nutzers): Robux-Skip, genau eine Stufe weiter
	if product.key == SEASON_SKIP_KEY then
		local seasonPass = getService("SeasonPassService")
		if seasonPass == nil or type(seasonPass.grantTierSkip) ~= "function" then
			warn("[Monetization] SeasonPassService fehlt: Skip-Kauf bleibt offen (NotProcessedYet).")
			return nil
		end
		return function(): boolean
			local ok, refunded = seasonPass.grantTierSkip(player)
			if refunded then
				info.message = "You were already at the last level. You get fossils instead."
			else
				info.message = "Season pass: one level further!"
			end
			return ok == true
		end
	end

	local amount = product.currencyAmount
	if type(amount) == "number" and amount > 0 and amount % 1 == 0 then
		return function(): boolean
			local dragon = (info :: any).dragon == true
			local total = if dragon then amount * Dragons.fossilFactor else amount
			local ok = Data.addCurrency(player, total, nil, dragon)
			info.message = `{Dragons.amountText(total)} {if dragon then Dragons.crystalsName else Economy.currency.displayName} added!`
			return ok == true
		end
	end

	return nil
end

--- Verarbeitet einen Beleg. Rückgabe: true = PurchaseGranted, false = NotProcessedYet.
--- Gemeinsam für echte Käufe (ProcessReceipt) und den Studio-Test.
local function processPurchase(player: Player, product: any, purchaseId: string): boolean
	-- Profil laden lassen (ProcessReceipt kommt oft direkt beim Beitritt). Geht der Spieler,
	-- liefert waitForProfile nil -> NotProcessedYet, Roblox versucht es beim nächsten Beitritt.
	if not Data.isLoaded(player) then
		if Data.waitForProfile(player, 60) == nil then
			return false
		end
	end

	if product.key == SEASON_PREMIUM_KEY or product.key == SEASON_SKIP_KEY then -- 16.12.2026: auch Skip
		-- Saisonwechsel vor dem Gutschreiben erledigen (wartet nicht).
		local seasonPass = getService("SeasonPassService")
		if seasonPass and type(seasonPass.ensureSeason) == "function" then
			pcall(seasonPass.ensureSeason, player)
		end
	end

	-- 21.12.2026: dragon = in der Drachenwelt gekauft (gemerkt beim Öffnen des Kauf-Fensters)
	local info = { message = "", dragon = ShopPacks.worldOf(player, product.key) }
	local grant = makeGrant(player, product, info)
	if grant == nil then
		warnOnce(`nogrant:{product.key}`, `Produkt "{product.key}" hat keine Wirkung im Code. Kauf bleibt offen.`)
		return false
	end

	local alreadyDone = Data.hasReceipt(player, purchaseId)
	local granted = Data.processReceipt(player, purchaseId, grant)
	-- Welle E 08.12.2026: Kauf ist angekommen, Rebirth-Sperre ("buying") aufheben
	local promptState = states[player]
	if promptState then
		promptState.productPromptAt = nil
	end
	if granted and not alreadyDone then
		ShopPacks.clearWorld(player, product.key)
		shopFunnel(player, 3, product.key)
		sendPurchaseResult(player, { key = product.key, kind = "product", success = true, message = info.message })
		pushStatus(player)
		-- Shop-Ausbau 08.12.2026: Glück sofort neu schicken (Trank, Max-Glück, Server-Glück)
		local drawService = getService("DrawService")
		if drawService and type(drawService.refreshPlayer) == "function" then
			pcall(drawService.refreshPlayer, player)
		end
	end
	return granted == true
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local productId = receiptInfo.ProductId
	local purchaseId = receiptInfo.PurchaseId
	local userId = receiptInfo.PlayerId

	local product = if type(productId) == "number" then Monetization.getProductById(productId) else nil
	if product == nil then
		warn(
			`[Monetization] ProcessReceipt: unbekanntes Produkt {tostring(productId)} (Spieler {tostring(userId)}, Kauf {tostring(purchaseId)}). Bleibt offen.`
		)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if type(purchaseId) ~= "string" or type(userId) ~= "number" then
		warn("[Monetization] ProcessReceipt: Beleg ohne PurchaseId/PlayerId.")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local player = Players:GetPlayerByUserId(userId)
	if player == nil then
		-- Nicht auf diesem Server: Roblox versucht es später erneut (z. B. beim nächsten Beitritt).
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if processPurchase(player, product, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

---------------------------------------------------------------------------
-- Chancen-Anzeige
---------------------------------------------------------------------------

--- fast-paced 07.12.2026: Gratis-Zeit-Boost "2× Glück" aus den Spielzeit-Belohnungen (Trank-Eintrag
--- Config/PlaytimeRewards.boostPotionPrefix .. "Luck2x"). Shop-Ausbau 08.12.2026 (multiplikativ): eigener
--- Faktor Luck.playtimeBoostMultiplier, stapelt mit dem Gamepass.
--- pcall-sicher: fehlt Config/PlaytimeRewards oder ist "Luck2x" nicht erlaubt, gibt es keinen Boost.
local function hasLuckBoost(player: Player): boolean
	local ok, active = pcall(function(): boolean
		local module = ConfigFolder:FindFirstChild("PlaytimeRewards")
		if module == nil or not module:IsA("ModuleScript") then
			return false
		end
		local config = require(module :: ModuleScript) :: any
		if type(config.boostPotionPrefix) ~= "string" or type(config.allowedBoostPasses) ~= "table" then
			return false
		end
		if table.find(config.allowedBoostPasses, "Luck2x") == nil then
			return false
		end
		return Data.isPotionActive(player, config.boostPotionPrefix .. "Luck2x") == true
	end)
	return ok and active == true
end

function MonetizationService.isLuckPassBoostActive(player: Player): boolean
	return isPlayer(player) and hasLuckBoost(player)
end

--[[
	Shop-Ausbau 08.12.2026: Eingaben für Luck.compute (gleiche wie beim Ziehen). Vom Ziehen
	(DrawService.getLuckInputs, mit Begleiter-Glück), sonst Ersatz aus dem Profil. Kann warten.
]]
local function getLuckInputs(player: Player): { [string]: any }
	local drawService = getService("DrawService")
	if drawService and type(drawService.getLuckInputs) == "function" then
		local ok, inputs = pcall(drawService.getLuckInputs, player)
		if ok and type(inputs) == "table" then
			return inputs
		end
	end
	local profile = Data.getProfile(player)
	local now = os.time()
	local expiries: { [string]: number } = {}
	for _, id in Luck.getLuckPotionIds() do
		expiries[id] = Data.getPotionExpiry(player, id)
	end
	local potionFactor = Luck.getPotionTier(expiries, now)
	local serverFactor = MonetizationService.getServerLuck(player)
	return {
		totalWins = if profile then profile.battle.luckWins else 0,
		-- mega fast-paced 08.12.2026: Glücks-Züge im Durchgang zählen mit
		luckDraws = if profile and type(profile.rebirth) == "table" then profile.rebirth.draws else 0,
		-- Rebirth 07.12.2026: Faktor und Deckel der aktuellen Stufe
		rebirths = if profile and type(profile.rebirth) == "table" then profile.rebirth.count else 0,
		streak = if profile then profile.battle.winStreak else 0,
		gamepassMultiplier = Luck.getGamepassMultiplier(MonetizationService.getLuckPasses(player)),
		playtimeBoostActive = hasLuckBoost(player),
		potionMultiplier = potionFactor,
		maxLuckActive = (expiries[Luck.maxLuck.id] or 0) > now,
		serverMultiplier = serverFactor,
	}
end

local function computeLuck(inputs: { [string]: any }): number
	local ok, breakdown = pcall(Luck.compute, inputs)
	if ok and type(breakdown) == "table" and type(breakdown.total) == "number" then
		return breakdown.total
	end
	return Luck.baseLuck
end

--- Kopie der Eingaben mit Änderungen.
local function withInputs(inputs: { [string]: any }, changes: { [string]: any }): { [string]: any }
	local copy = table.clone(inputs)
	for k, v in changes do
		copy[k] = v
	end
	return copy
end

--- Chancen eines Angebots (22.12.2026 neu, Wunsch des Nutzers: nur die normalen Chancen je Ei und ein Satz, siehe Odds).
local function buildOdds(player: Player, key: string): { [string]: any }?
	local effect = Monetization.oddsEffects[key]
	if effect == nil then
		return nil
	end
	local product = Monetization.productByKey[key]
	local entry = Monetization.gamepassByKey[key] or product
	local grant = if product and type(product.grant) == "table" then product.grant else nil
	local inputs = getLuckInputs(player)
	local dragon = Dragons.isActive(player) == true
	local info: { [string]: any } = {
		displayName = if entry then entry.displayName else key,
		dragon = dragon,
		eggIds = {},
		views = {},
	}
	--- Eier des höchsten offenen Zeitalters (Plätze first bis last) als Reiter
	local function addSlots(first: number, last: number)
		local age = highestAgeOf(player, dragon)
		for slot = first, last do
			local egg = Eggs.at(age, slot)
			if egg then
				table.insert(info.eggIds, egg.id)
			end
		end
	end

	if effect == "traitReroll" then
		return Odds.build(key, effect, info)
	elseif effect == "playtime" or effect == "playtimeSkip" then
		-- Zufall ist nur der Gamepass der Sitzung (alle gleich wahrscheinlich)
		local PlaytimeRewards = require(ConfigFolder:WaitForChild("PlaytimeRewards")) :: any
		local rows = {}
		for _, passKey in (PlaytimeRewards.sessionPass or {}).pool or {} do
			local pass = Monetization.gamepassByKey[passKey] or Monetization.productByKey[passKey]
			table.insert(rows, { name = if pass then pass.displayName else passKey, text = "Equal" })
		end
		if #rows == 1 then
			rows[1].text = "100%"
		end
		table.insert(info.views, {
			id = "SessionPass",
			name = if #rows == 1 then rows[1].name else "Random game pass",
			first = "Game pass",
			column = "Chance",
			hint = if #rows == 1 then "Always this pass, until you leave the server." else "All have the same chance. Passes you own are skipped.",
			rows = rows,
		})
	elseif effect == "seasonPass" then
		local draw = getService("DrawService")
		for _, egg in { { "Coin", "Coin Egg" }, { "Fossil", "Bone Egg" }, { "Special", "Special Egg" }, { "Hybrid", "Hybrid Egg" }, { "Premium", "Premium Egg" } } do
			local view = Odds.passView(draw, player, egg[1], false, egg[2])
			if view then
				table.insert(info.views, view)
			end
		end
	elseif effect == "coinEggs" then
		addSlots(1, 4)
	elseif effect == "robuxEggs" then
		if grant and grant.kind == "pack" then
			info.views = ShopPacks.oddsViews(player, product)
		else
			local pack = if grant and grant.kind == "eggs"
				then grant.pack
				elseif grant and grant.kind == "bundle" and type(grant.eggs) == "table" then grant.eggs.pack
				else nil
			local slot = if type(pack) == "string" then Eggs.legacyPackSlots[pack] else nil
			if slot then
				addSlots(slot, slot)
			end
		end
	else
		addSlots(5, 7)
	end

	if effect == "luckGamepass" then
		info.multiplier = Luck.gamepassMultipliers[key] or Luck.gamepassMultiplier
		info.alreadyActive = (tonumber(inputs.gamepassMultiplier) or 1) >= info.multiplier
	elseif effect == "luckPotion" then
		local potionId = if grant then grant.potionId else Luck.potion.id
		info.multiplier = potionMultiplier(potionId)
		info.minutes = math.floor((tonumber(grant and grant.seconds) or Luck.potion.durationSeconds) / 60)
		info.alreadyActive = Data.getPotionExpiry(player, potionId) > os.time()
	elseif effect == "maxLuck" then
		info.minutes = math.floor((tonumber(grant and grant.seconds) or 600) / 60)
	elseif effect == "serverLuck" then
		local tier = if grant then Monetization.serverLuck.tiers[grant.tier] else nil
		info.multiplier = if tier then tier.multiplier else 1
		info.minutes = math.floor((if tier then tier.seconds else 0) / 60)
		info.higherActive = (tonumber(inputs.serverMultiplier) or 1) > info.multiplier
	elseif effect == "meteorNuke" then
		info.minutes = math.floor((tonumber(Monetization.meteorNuke.buyerMaxLuckSeconds) or 0) / 60)
	elseif effect == "rebirthFill" then
		info.alreadyActive = Luck.winsToFill(tonumber(inputs.totalWins) or 0, tonumber(inputs.rebirths) or 0, tonumber(inputs.luckDraws) or 0) <= 0
	end
	return Odds.build(key, effect, info :: any)
end

---------------------------------------------------------------------------
-- Remote-Handler (Client schickt nur Wünsche; jeder Parameter wird geprüft)
---------------------------------------------------------------------------

local function reply(ok: boolean, code: string, message: string, extra: { [string]: any }?): { [string]: any }
	local result: { [string]: any } = { ok = ok, code = code, message = message }
	if extra then
		for k, v in extra do
			result[k] = v
		end
	end
	return result
end

local function validKey(key: any): boolean
	return type(key) == "string" and #key > 0 and #key <= 64
end

--- Studio-Test: Kauf ohne Roblox simulieren. Prüft NICHT selbst, ob Studio läuft (Aufrufer: simulatePurchase,
--- MonetizationService.devGrant). Rückgabe: true, wenn es den Schlüssel gibt und die Gutschrift lief.
local function simulateGrant(player: Player, key: string): boolean
	local pass = Monetization.gamepassByKey[key]
	if pass then
		local state = states[player]
		if state then
			local before = MonetizationService.ownsPass(player, key)
			state.simulated[key] = true
			MonetizationService.refreshEffects(player)
			if not before then
				MonetizationService.PassChanged:Fire(player, key)
			end
			sendPurchaseResult(player, {
				key = key,
				kind = "gamepass",
				success = true,
				message = `Console: {pass.displayName} activated for this session.`,
			})
			pushStatus(player)
			return true
		end
		return false
	end
	local product = Monetization.productByKey[key]
	if product then
		local purchaseId = "STUDIO_" .. HttpService:GenerateGUID(false)
		if not processPurchase(player, product, purchaseId) then
			sendPurchaseResult(player, {
				key = key,
				kind = "product",
				success = false,
				message = "The purchase could not be credited.",
			})
			return false
		end
		return true
	end
	return false
end

--- 22.12.2026 (Wunsch des Nutzers): Werbevideo für 2x Glück. Roblox zeigt das Video und schickt danach den Beleg an
--- ProcessReceipt; hier wird im Live-Spiel nie gutgeschrieben. Studio hat keine Werbung: dort direkt gutschreiben.
local watchingAd: { [Player]: boolean } = {}
local function onWatchAdLuck(player: Player): { [string]: any }
	local ad = Monetization.adLuck
	if not Net.rateLimit(player, "Monetization.WatchAdLuck", 1) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	local product = Monetization.productByKey[ad.productKey]
	if not ad.enabled or product == nil or product.id == 0 or not Data.isLoaded(player) then
		return reply(false, "none", ad.texts.none)
	end
	local code, text = regionBlock(player, product.key)
	if code then
		return reply(false, code, text or "")
	end
	if (tonumber(player:GetAttribute(ad.untilAttribute)) or 0) > os.time() then
		return reply(false, "active", ad.texts.active)
	end
	if watchingAd[player] then
		return reply(false, "busy", ad.texts.busy)
	end
	watchingAd[player] = true
	local ok, result = pcall(function(): any
		local reward = AdService:CreateAdRewardFromDevProductId(product.id)
		if ad.placementId then
			return AdService:ShowRewardedVideoAdAsync(player, reward, ad.placementId)
		end
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	watchingAd[player] = nil
	if ok and result == Enum.ShowAdResult.ShowCompleted then
		return reply(true, "ok", "")
	elseif ok and result == Enum.ShowAdResult.ShowInterrupted then
		return reply(false, "stopped", ad.texts.stopped)
	end
	if RunService:IsStudio() then
		return reply(simulateGrant(player, product.key), "studio", "")
	end
	if not ok then
		warnOnce("adLuck", `Werbevideo: {tostring(result)}`)
	end
	return reply(false, "none", ad.texts.none)
end

--- Studio-Test: Kauf ohne Roblox simulieren (nur wenn canSimulate(entry), also nie im Live-Spiel).
local function simulatePurchase(player: Player, key: string)
	if not RunService:IsStudio() then
		return
	end
	simulateGrant(player, key)
end

--[[
	13.12.2026 Test-Konsole (DevConsoleService, Wunsch des Nutzers): Gamepass oder Dev-Product geben wie ein Kauf,
	ohne Robux. In Studio und Team-Test sowie für die serverseitig freigegebene Person im Live-Spiel.
	Ein Konsolenpass gilt bis zum Verlassen. Produkte werden dem jeweiligen Spielstand gutgeschrieben.
]]
--- Team-Test freischalten (nur DevConsoleService, nachdem es den Team-Test erkannt hat).
function MonetizationService.enableDevTest()
	devTestServer = true
end

function MonetizationService.devGrant(player: Player, key: string): boolean
	if not canUseConsoleGrants(player) or not validKey(key) then
		return false
	end
	return simulateGrant(player, key)
end

--- 13.12.2026 Test-Konsole: simulierten Gamepass wieder wegnehmen. Echte Käufe bleiben.
function MonetizationService.devRevokePass(player: Player, key: string): boolean
	if not canUseConsoleGrants(player) or not validKey(key) then
		return false
	end
	local state = states[player]
	if state == nil or state.simulated[key] ~= true then
		return false
	end
	state.simulated[key] = nil
	MonetizationService.refreshEffects(player)
	MonetizationService.PassChanged:Fire(player, key)
	pushStatus(player)
	return true
end

--[[
	Kauf-Fenster öffnen (nach allen Prüfungen). Gemeinsam für das Remote RequestPurchase und andere Dienste
	(Welle E 08.12.2026: Rebirth.Skip, Rebirth.RerollTraits, Playtime.SkipAll über MonetizationService.requestPurchase).
	Kein eigenes Rate-Limit (der Aufrufer hat eins).
]]
local function requestPurchase(player: Player, key: any): { [string]: any }
	if not validKey(key) then
		return reply(false, "invalidArgument", "Invalid request.")
	end
	local state = states[player]
	if state == nil then
		return reply(false, "notReady", "Please wait a moment.")
	end

	local pass = Monetization.gamepassByKey[key]
	local product = Monetization.productByKey[key]
	local entry = pass or product
	if entry == nil then
		return reply(false, "unknownKey", "This offer does not exist.")
	end

	-- Welle E 08.12.2026: ownsPassRaw, damit ein nur in der Sitzung geschenkter Pass gekauft werden kann
	if pass and ownsPassRaw(player, key) then
		if pass.needsConfirmation == true and not ownsConfirmed(player, key) then
			return reply(false, "alreadyOwned", Monetization.fill(Monetization.texts.pendingConfirmation, { name = pass.displayName }))
		end
		return reply(false, "alreadyOwned", "You already own this.")
	end
	-- Shop-Ausbau 08.12.2026: schwächerer Glück-Pass bringt nichts, wenn ein stärkerer wirkt (es zählt der höchste).
	if pass and Luck.gamepassMultipliers[key] ~= nil then
		-- Welle E 08.12.2026: ohne den Gamepass der Sitzung (der endet beim Verlassen)
		local lasting = MonetizationService.getLuckPasses(player)
		if state.sessionPass ~= nil and not ownsPassRaw(player, state.sessionPass) then
			lasting[state.sessionPass] = nil
		end
		local current = Luck.getGamepassMultiplier(lasting)
		if current >= Luck.gamepassMultipliers[key] then
			return reply(false, "alreadyOwned", "You already have an equal or stronger Luck Pass.")
		end
	end
	-- 21.12.2026: Länder-Regel für Pässe (Produkte: blockedReason)
	if pass then
		local regionCode, regionText = regionBlock(player, key)
		if regionCode ~= nil then
			return reply(false, regionCode, regionText or "Not for sale right now.")
		end
	end
	if product then
		if not Data.isLoaded(player) then
			return reply(false, "notLoaded", "Your save is still loading.")
		end
		-- 16.12.2026 (Wunsch des Nutzers): Sitzungs-Premium (Spielzeit) blockt den Kauf nicht, VIP und Kauf schon
		if key == SEASON_PREMIUM_KEY then
			local seasonPass = getService("SeasonPassService")
			local lasting = false
			if seasonPass and type(seasonPass.hasLastingPremium) == "function" then
				local ok, result = pcall(seasonPass.hasLastingPremium, player)
				lasting = ok and result == true
			else
				lasting = ownsPassRaw(player, SEASON_PREMIUM_KEY)
			end
			if lasting then
				return reply(false, "alreadyOwned", "You already have premium this season.")
			end
		end
		if key == SEASON_SKIP_KEY then
			local seasonPass = getService("SeasonPassService")
			if seasonPass == nil or type(seasonPass.canSkip) ~= "function" then
				return reply(false, "notReady", "The season pass is not ready right now.")
			end
			local ok, result = pcall(seasonPass.canSkip, player)
			if not ok or result ~= true then
				return reply(false, "alreadyOwned", "You are already at the last level.")
			end
		end
		-- Shop-Ausbau 08.12.2026: Server-Glück-Deckel, Nuke-Abklingzeit, Rebirth-Skip-Vorrat (Server prüft).
		local blockedCode, blockedText, availableAt = blockedReason(player, product)
		if blockedCode ~= nil then
			return reply(false, blockedCode, blockedText or "Not for sale right now.", { availableAt = availableAt })
		end
		if product.oneWindow == true and MonetizationService.isPurchasing(player) then
			return reply(false, "notReady", "Please wait a moment.") -- 21.12.2026: Schlitten nie doppelt verkaufen
		end
	end

	local simulate = canSimulate(entry)
	if entry.id == 0 and not simulate then
		warnOnce(`notconfigured:{key}`, `Kauf von "{key}" angefragt, aber die ID ist noch 0 (Platzhalter).`)
		return reply(false, "notConfigured", "This offer is not available yet.")
	end

	-- Chancen-Anzeige: Bei Angeboten, die Zufall beeinflussen, öffnet der Server das
	-- Kauf-Fenster erst, nachdem er dem Spieler die Chancen geschickt hat.
	if Monetization.oddsEffects[key] ~= nil then
		local shownAt = state.oddsShownAt[key]
		if shownAt == nil or os.clock() - shownAt > Monetization.oddsConfirmWindowSeconds then
			local odds = buildOdds(player, key)
			state.oddsShownAt[key] = os.clock()
			return reply(false, "oddsRequired", "Look at the odds first.", { odds = odds })
		end
	end

	if product then
		ShopPacks.noteWorld(player, key) -- 21.12.2026: Dino- oder Drachenwelt, gilt bis zur Gutschrift
		if product.grant and product.grant.kind == "coins" then
			if not ShopPacks.noteCoins(player, key, coinOffer(player, product)) then
				return reply(false, "notReady", "Please wait a moment.")
			end
		end
	end
	if simulate then
		shopFunnel(player, 2, key)
		task.spawn(simulatePurchase, player, key)
		return reply(true, "simulated", "Studio test: purchase is simulated.")
	end

	local ok, err = pcall(function()
		if pass then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		else
			MarketplaceService:PromptProductPurchase(player, entry.id)
		end
	end)
	if not ok then
		warn(`[Monetization] Kauf-Fenster für {key} ({player.Name}) fehlgeschlagen: {tostring(err)}`)
		return reply(false, "promptFailed", "The purchase window could not be opened.")
	end
	shopFunnel(player, 2, key)
	if pass then
		-- Agent 35: merken, dass der Server dieses Fenster geöffnet hat (siehe onGamePassPurchaseFinished).
		state.promptedAt[key] = os.clock()
	else
		-- Welle E 08.12.2026: Dev-Product-Fenster offen -> Rebirth gesperrt (isPurchasing)
		state.productPromptAt = os.clock()
	end
	return reply(true, "prompted", "")
end

local function onRequestPurchase(player: Player, key: any): { [string]: any }
	if not Net.rateLimit(player, "Monetization.RequestPurchase", 1) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	return requestPurchase(player, key)
end

--- Welle E 08.12.2026: öffentlich für andere Dienste (Rebirth.Skip, Rebirth.RerollTraits, Playtime.SkipAll).
--- Gleiche Prüfungen und Antwort wie das Remote RequestPurchase (inkl. "oddsRequired" mit Chancen). Wartet nicht
--- (das Kauf-Fenster öffnet Roblox selbst).
function MonetizationService.requestPurchase(player: Player, key: string): { [string]: any }
	if not isPlayer(player) then
		return reply(false, "invalidArgument", "Invalid request.")
	end
	local ok, result = pcall(requestPurchase, player, key)
	if ok then
		return result
	end
	warn(`[Monetization] requestPurchase({tostring(key)}) für {player.Name}: {tostring(result)}`)
	return reply(false, "internalError", "Something went wrong. Please try again.")
end

local function onGetOdds(player: Player, key: any): { [string]: any }
	if not Net.rateLimit(player, "Monetization.GetOdds", 4) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	if not validKey(key) then
		return reply(false, "invalidArgument", "Invalid request.")
	end
	local state = states[player]
	if state == nil then
		return reply(false, "notReady", "Please wait a moment.")
	end
	if Monetization.gamepassByKey[key] == nil and Monetization.productByKey[key] == nil then
		return reply(false, "unknownKey", "This offer does not exist.")
	end
	local odds = buildOdds(player, key)
	if odds == nil then
		return reply(true, "noRandomness", "This offer does not affect any random odds.")
	end
	state.oddsShownAt[key] = os.clock()
	return reply(true, "ok", "", { odds = odds })
end

local function onGetStatus(player: Player): { [string]: any }
	if not Net.rateLimit(player, "Monetization.GetStatus", 2) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	if states[player] == nil then
		return reply(false, "notReady", "Please wait a moment.")
	end
	return reply(true, "ok", "", { status = buildStatus(player) })
end

local function onUsePotion(player: Player): { [string]: any }
	if not Net.rateLimit(player, "Monetization.UsePotion", 1) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	if not Data.isLoaded(player) then
		return reply(false, "notLoaded", "Your save is still loading.")
	end
	local expiresAt, err =
		Data.usePotionFromStock(player, MonetizationService.getLuckPotionId(), math.floor(Luck.potion.durationSeconds))
	if expiresAt == nil then
		if err == "noStock" then
			return reply(false, "noStock", "You have no luck potion in stock.")
		end
		return reply(false, tostring(err), "The potion could not be used.")
	end
	pushStatus(player)
	return reply(true, "ok", "Luck potion active!", { expiresAt = expiresAt, serverTime = os.time() })
end

--- Shop-Neubau 18.12.2026: Trank aus dem Vorrat benutzen (Inventar "Tränke"). key = "LuckPotionX5@900" oder "stock:LuckPotion".
local function onUseBagPotion(player: Player, key: any): { [string]: any }
	if not Net.rateLimit(player, "Monetization.UseBagPotion", 1) then
		return reply(false, "rateLimited", "Please wait a moment.")
	end
	local ok, code, text = ShopPacks.useBag(player, key)
	if ok then
		pushStatus(player)
		local drawService = getService("DrawService")
		if drawService and type(drawService.refreshPlayer) == "function" then
			pcall(drawService.refreshPlayer, player)
		end
	end
	return reply(ok, code, text, { potionBag = ShopPacks.bagStatus(player) })
end

--- Studio-Test (nur Studio): Zeitfenster "age" | "rebirth" jetzt öffnen.
function MonetizationService.devOpenWindow(player: Player, which: string): boolean
	if not (RunService:IsStudio() or devTestServer) then
		return false
	end
	local ok = ShopPacks.devOpenWindow(player, which)
	pushStatus(player)
	return ok
end

--- Shop-Neubau 18.12.2026: Dauer-Vorteil aus einem Paket (für MeteorEventService: "MeteorLoot2x").
function MonetizationService.hasPerk(player: Player, key: string): boolean
	return isPlayer(player) and ShopPacks.hasPerk(player, key)
end

--- 21.12.2026 (Index-Belohnung "alles"): Gamepass für immer. Rückgabe: "granted" | "owned" | "notReady" | "failed".
function MonetizationService.grantPerk(player: Player, key: string): string
	if not isPlayer(player) or Monetization.gamepassByKey[key] == nil then
		return "failed"
	elseif not MonetizationService.isOwnershipLoaded(player) then
		return "notReady"
	elseif ownsPassRaw(player, key) then
		return "owned"
	end
	return if ShopPacks.grantPerk(player, key) then "granted" else "failed"
end

--- 21.12.2026 (Weihnachts-Shop): eigenen Kartenrahmen gleich anlegen.
function MonetizationService.chooseFrame(player: Player, id: string): boolean
	return isPlayer(player) and ShopPacks.setFrameChoice(player, id)
end

--- 21.12.2026 (Video-Codes, CodesService): `count` Gratis-Eier der Art ("Coin" = höchstes offenes Münz-Ei) vergeben.
function MonetizationService.queueFreeEggs(player: Player, kind: string, count: number, delay: number?): boolean
	return isPlayer(player) and ShopPacks.addEggs(player, kind, count, delay)
end

--- Hüllt einen Handler: Fehler gehen ins Log, der Client bekommt eine saubere Antwort.
local function safeHandler(name: string, handler: (Player, ...any) -> { [string]: any })
	return function(player: Player, ...: any)
		local ok, result = pcall(handler, player, ...)
		if ok then
			return result
		end
		warn(`[Monetization] {name} für {player.Name}: {tostring(result)}`)
		return reply(false, "internalError", "Something went wrong. Please try again.")
	end
end

---------------------------------------------------------------------------
-- Saison-Pass (Vertrag: addSeasonXp liegt hier, Logik im SeasonPassService)
---------------------------------------------------------------------------

--- Pass-XP gutschreiben (Kampf nach Sieg). Rückgabe: (ok, Fehlercode).
function MonetizationService.addSeasonXp(player: Player, amount: number): (boolean, string?)
	local seasonPass = getService("SeasonPassService")
	if seasonPass and type(seasonPass.addXp) == "function" then
		local ok, result, err = pcall(seasonPass.addXp, player, amount)
		if ok then
			return result == true, err
		end
		warn(`[Monetization] addSeasonXp: {tostring(result)}`)
		return false, "internalError"
	end
	-- Ersatz, falls der Saison-Pass-Dienst fehlt.
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false, "invalidAmount"
	end
	return Data.addSeasonXp(player, math.floor(amount))
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function MonetizationService:Init()
	-- Genau EIN ProcessReceipt-Handler im ganzen Spiel.
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local ok, decision = pcall(processReceipt, receiptInfo)
		if ok then
			return decision
		end
		warn(`[Monetization] ProcessReceipt-Fehler: {tostring(decision)}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	remotes.RequestPurchase = Net.func(SYSTEM, "RequestPurchase")
	remotes.GetOddsForPurchase = Net.func(SYSTEM, "GetOddsForPurchase")
	remotes.GetStatus = Net.func(SYSTEM, "GetStatus")
	remotes.UsePotion = Net.func(SYSTEM, "UsePotion")
	remotes.StatusChanged = Net.event(SYSTEM, "StatusChanged")
	remotes.PurchaseResult = Net.event(SYSTEM, "PurchaseResult")

	-- Shop-Ausbau 08.12.2026: Server-Boosts (Remotes Boosts, GetBoosts, Announcement, MeteorStrike; nur Anzeige)
	Boosts.init({
		Net = Net,
		studioCooldownSeconds = function(): number?
			if isStudioTest() then
				local value = Monetization.studioTest.nukeCooldownSeconds
				return if type(value) == "number" then value else nil
			end
			return nil
		end,
		onChanged = function()
			local drawService = getService("DrawService")
			for _, player in Players:GetPlayers() do
				if states[player] ~= nil then
					pushStatus(player)
				end
				if drawService and type(drawService.refreshPlayer) == "function" then
					pcall(drawService.refreshPlayer, player)
				end
			end
		end,
	})

	remotes.RequestPurchase.OnServerInvoke = safeHandler("RequestPurchase", onRequestPurchase)
	remotes.GetOddsForPurchase.OnServerInvoke = safeHandler("GetOddsForPurchase", onGetOdds)
	remotes.GetStatus.OnServerInvoke = safeHandler("GetStatus", onGetStatus)
	remotes.UsePotion.OnServerInvoke = safeHandler("UsePotion", onUsePotion)
	-- 22.12.2026: Werbevideo für 2x Glück
	remotes.WatchAdLuck = Net.func(SYSTEM, "WatchAdLuck")
	remotes.WatchAdLuck.OnServerInvoke = safeHandler("WatchAdLuck", onWatchAdLuck)
	-- Shop-Neubau 18.12.2026
	remotes.UseBagPotion = Net.func(SYSTEM, "UseBagPotion")
	remotes.UseBagPotion.OnServerInvoke = safeHandler("UseBagPotion", onUseBagPotion)
	-- 18.12.2026: Secret-Ei vor dem Kauf wählen (Shop-Reiter "Eier")
	remotes.SetSecretChoice = Net.func(SYSTEM, "SetSecretChoice")
	remotes.SetSecretChoice.OnServerInvoke = safeHandler("SetSecretChoice", function(player: Player, eggId: any)
		if not Net.rateLimit(player, "Monetization.SetSecretChoice", 0.3) then
			return reply(false, "rateLimited", "Please wait a moment.")
		end
		local ok = ShopPacks.setSecretChoice(player, eggId)
		if ok then
			pushStatus(player)
		end
		return reply(ok, if ok then "ok" else "invalid", if ok then "Egg chosen." else "This egg does not exist.", { secretChoice = ShopPacks.getSecretChoice(player) })
	end)
	-- 21.12.2026: Kartenrahmen wählen (Inventar, FrameBag)
	remotes.SetCardFrame = Net.func(SYSTEM, "SetCardFrame")
	remotes.SetCardFrame.OnServerInvoke = safeHandler("SetCardFrame", function(player: Player, id: any)
		if not Net.rateLimit(player, "Monetization.SetCardFrame", 3) then
			return reply(false, "rateLimited", "Please wait a moment.")
		end
		local ok = ShopPacks.setFrameChoice(player, id)
		if ok then
			pushStatus(player)
		end
		return reply(ok, if ok then "ok" else "invalid", if ok then "Card frame changed!" else "You don't own this frame yet.")
	end)
	ShopPacks.init({
		Data = Data,
		Monetization = Monetization,
		getService = getService,
		ownsPassRaw = ownsPassRaw,
		pushStatus = function(player: Player)
			pushStatus(player)
		end,
		sendPurchaseResult = function(player: Player, result: { [string]: any })
			sendPurchaseResult(player, result)
		end,
		onPerks = function(player: Player, keys: { string })
			for _, key in keys do
				if Monetization.gamepassByKey[key] ~= nil then
					MonetizationService.PassChanged:Fire(player, key)
				end
			end
			MonetizationService.refreshEffects(player)
			pushStatus(player)
		end,
	})

	for _, pass in Monetization.gamepasses do
		if pass.id == 0 then
			warnOnce(`placeholder:{pass.key}`, `Gamepass "{pass.key}" hat noch die Platzhalter-ID 0 und gilt als nicht gekauft.`)
		end
	end
	for _, product in Monetization.products do
		if product.id == 0 then
			warnOnce(`placeholderProduct:{product.key}`, `Dev-Product "{product.key}" hat noch die Platzhalter-ID 0 und ist nicht kaufbar.`)
		end
	end
	if isStudioTest() then
		warn("[Monetization] STUDIO-TESTMODUS aktiv: Gamepasses/Käufe können simuliert werden (nur in Studio).")
	end
end

function MonetizationService:Start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onGamePassPurchaseFinished)
	MarketplaceService.PromptProductPurchaseFinished:Connect(onProductPurchaseFinished)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Boosts.start() -- Shop-Ausbau 08.12.2026
	ShopPacks.start() -- Shop-Neubau 18.12.2026
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	Data.ProfileLoaded:Connect(function(player: Player)
		MonetizationService.refreshEffects(player)
		pushStatus(player)
	end)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		if what == "potions" or what == "seasonPass" then
			pushStatus(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			MonetizationService.refreshEffects(player)
			pushStatus(player)
		end
	end
end

return MonetizationService
