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

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Monetization = require(ConfigFolder:WaitForChild("Monetization")) :: any
local Draw = require(ConfigFolder:WaitForChild("Draw")) :: any
local Companions = require(ConfigFolder:WaitForChild("Companions")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy")) :: any
local Net = require(Shared:WaitForChild("Net")) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data")) :: any

local Signal = require(script:WaitForChild("Signal"))
local Odds = require(script:WaitForChild("Odds"))

local SYSTEM = "Monetization"
local SEASON_PREMIUM_KEY = "SeasonPassPremium"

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
function MonetizationService.ownsPass(player: Player, key: string): boolean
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
	if isStudioTest() and (Monetization.studioTest.ownedPasses[key] == true or state.simulated[key] == true) then
		return true
	end
	if pass.id == 0 then
		warnOnce(`placeholder:{key}`, `Gamepass "{key}" hat noch die Platzhalter-ID 0 und gilt als nicht gekauft.`)
		return false
	end
	return state.owned[key] == true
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
	if isStudioTest() and (Monetization.studioTest.ownedPasses[key] == true or state.simulated[key] == true) then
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

---------------------------------------------------------------------------
-- Wirkungen anwenden (idempotent: Zielwert berechnen und setzen, nie aufaddieren)
---------------------------------------------------------------------------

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
	local inventoryTarget = Draw.getInventorySlots(hasInventoryPass) + getBonusInventorySlots(profile)
	if inventoryTarget > profile.inventorySlots then
		local ok, err = Data.setInventorySlots(player, inventoryTarget)
		if not ok then
			warn(`[Monetization] Inventarplätze für {player.Name} nicht gesetzt: {tostring(err)}`)
		end
	end

	-- Begleiter: Gesamtzahl der höchsten besessenen Stufe (5/10/20), sonst gratis.
	local ownedKeys: { [string]: boolean } = {}
	for _, tier in Companions.tiers do
		if ownsConfirmed(player, tier.gamepassKey) then
			ownedKeys[tier.gamepassKey] = true
		end
	end
	local companionTarget = Companions.getMaxSlots(ownedKeys)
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

local function isAvailable(entry: any): boolean
	return entry.id ~= 0 or (isStudioTest() and Monetization.studioTest.simulatePurchases == true)
end

local function buildStatus(player: Player): { [string]: any }
	local state = states[player]
	local gamepasses = {}
	for _, pass in Monetization.gamepasses do
		table.insert(gamepasses, {
			key = pass.key,
			displayName = pass.displayName,
			description = pass.description,
			priceRobux = pass.priceRobux,
			owned = MonetizationService.ownsPass(player, pass.key),
			available = isAvailable(pass),
			showsOdds = Monetization.oddsEffects[pass.key] ~= nil,
		})
	end
	local products = {}
	for _, product in Monetization.products do
		table.insert(products, {
			key = product.key,
			displayName = product.displayName,
			description = product.description,
			priceRobux = product.priceRobux,
			currencyAmount = product.currencyAmount,
			available = isAvailable(product),
			showsOdds = Monetization.oddsEffects[product.key] ~= nil,
			owned = if product.key == SEASON_PREMIUM_KEY
				then MonetizationService.ownsPass(player, SEASON_PREMIUM_KEY)
				else nil,
		})
	end

	local potionId = MonetizationService.getLuckPotionId()
	local profile = Data.getProfile(player)
	local potion = profile and profile.potions[potionId]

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
	}
end

local pushScheduled: { [Player]: boolean } = {}

--- Schickt dem Client den Status (gebündelt: höchstens alle 0.25 s).
local function pushStatus(player: Player)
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

local function sendPurchaseResult(player: Player, result: { [string]: any })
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
	state.owned[key] = true
	if confirmed then
		state.checked[key] = true
		state.confirmed[key] = true
	end
	MonetizationService.refreshEffects(player)
	if not before and MonetizationService.ownsPass(player, key) then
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
	task.spawn(checkAllPasses, player)
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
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
		sendPurchaseResult(player, { key = pass.key, kind = "gamepass", success = false, message = "Kauf abgebrochen." })
		return
	end

	-- Ein Server-Fenster gilt für genau eine Gutschrift.
	local promptedAt = state.promptedAt[pass.key]
	state.promptedAt[pass.key] = nil
	local expected = promptedAt ~= nil and os.clock() - promptedAt <= GAMEPASS_PROMPT_WINDOW_SECONDS

	if expected then
		print(`[Monetization] Gamepass "{pass.key}" im Spiel gekauft: {player.Name} ({player.UserId}).`)
		-- Fehler-Runde 07.12.2026: nur vorläufig (Sitzung), dauerhafte Wirkungen erst nach verifyPurchase.
		markOwned(player, pass.key, false)
		task.spawn(verifyPurchase, player, state, pass)
		sendPurchaseResult(player, {
			key = pass.key,
			kind = "gamepass",
			success = true,
			message = `Danke! {pass.displayName} ist jetzt aktiv.`,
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
				message = `Danke! {pass.displayName} ist jetzt aktiv.`,
			})
		else
			-- STUDIO-TEST: UserOwnsGamePassAsync merkt sich Antworten. Nach einem echten Kauf im Spiel
			-- kann hier noch "nicht besessen" kommen; beim nächsten Beitritt stimmt die Antwort.
			sendPurchaseResult(player, {
				key = pass.key,
				kind = "gamepass",
				success = false,
				message = "Der Kauf konnte nicht bestätigt werden. Falls du gekauft hast, tritt dem Spiel bitte neu bei.",
			})
		end
	end)
end

--- Nur für die Meldung "abgebrochen". Gutgeschrieben wird ausschliesslich in ProcessReceipt.
local function onProductPurchaseFinished(userId: number, productId: number, isPurchased: boolean)
	if isPurchased then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	local product = Monetization.getProductById(productId)
	if player and product then
		sendPurchaseResult(player, { key = product.key, kind = "product", success = false, message = "Kauf abgebrochen." })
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
	if product.key == "LuckPotion30" then
		local potionId = MonetizationService.getLuckPotionId()
		local seconds = math.floor(Luck.potion.durationSeconds)
		return function(): boolean
			-- addPotionTime hängt an eine laufende Wirkung an (Zeit addiert sich).
			local expiresAt = Data.addPotionTime(player, potionId, seconds)
			info.message = `Glückstrank aktiv! Er wirkt {math.floor(seconds / 60)} Minuten länger.`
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
					`Du hattest Premium in dieser Saison schon. Dafür bekommst du {Monetization.duplicatePremiumCompensation} {Economy.currency.displayName}.`
			else
				info.message = "Premium-Spur freigeschaltet! Hol dir deine Belohnungen ab."
			end
			return ok == true
		end
	end

	local amount = product.currencyAmount
	if type(amount) == "number" and amount > 0 and amount % 1 == 0 then
		return function(): boolean
			local ok = Data.addCurrency(player, amount)
			info.message = `{amount} {Economy.currency.displayName} gutgeschrieben!`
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

	if product.key == SEASON_PREMIUM_KEY then
		-- Saisonwechsel vor dem Gutschreiben erledigen (wartet nicht).
		local seasonPass = getService("SeasonPassService")
		if seasonPass and type(seasonPass.ensureSeason) == "function" then
			pcall(seasonPass.ensureSeason, player)
		end
	end

	local info = { message = "" }
	local grant = makeGrant(player, product, info)
	if grant == nil then
		warnOnce(`nogrant:{product.key}`, `Produkt "{product.key}" hat keine Wirkung im Code. Kauf bleibt offen.`)
		return false
	end

	local alreadyDone = Data.hasReceipt(player, purchaseId)
	local granted = Data.processReceipt(player, purchaseId, grant)
	if granted and not alreadyDone then
		sendPurchaseResult(player, { key = product.key, kind = "product", success = true, message = info.message })
		pushStatus(player)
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
--- Config/PlaytimeRewards.boostPotionPrefix .. "Luck2x"). Wirkt wie der Gamepass, stapelt nicht mit ihm.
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

--- Gesamtglück jetzt: vom Ziehen (Agent 15), sonst Ersatzrechnung mit Luck.compute.
local function getCurrentLuck(player: Player): number
	local drawService = getService("DrawService")
	if drawService and type(drawService.getTotalLuck) == "function" then
		local ok, value = pcall(drawService.getTotalLuck, player)
		if ok and type(value) == "number" and value == value and value > 0 and value < math.huge then
			return value
		end
	end
	local profile = Data.getProfile(player)
	if profile then
		local ok, breakdown = pcall(Luck.compute, {
			totalWins = profile.battle.luckWins,
			-- Rebirth 07.12.2026: Faktor und Deckel der aktuellen Stufe
			rebirths = if type(profile.rebirth) == "table" then profile.rebirth.count else 0,
			streak = profile.battle.winStreak,
			-- fast-paced 07.12.2026: Gamepass oder Zeit-Boost
			hasLuckGamepass = MonetizationService.ownsPass(player, "Luck2x") or hasLuckBoost(player),
			potionActive = MonetizationService.isLuckPotionActive(player),
		})
		if ok and type(breakdown) == "table" and type(breakdown.total) == "number" then
			return breakdown.total
		end
	end
	return Luck.baseLuck
end

local function buildOdds(player: Player, key: string): { [string]: any }?
	local effect = Monetization.oddsEffects[key]
	if effect == nil then
		return nil
	end
	local entry = Monetization.gamepassByKey[key] or Monetization.productByKey[key]
	-- fast-paced 07.12.2026: der Zeit-Boost "2× Glück" zählt wie der Gamepass (er steckt schon im
	-- Gesamtglück von DrawService); luckBoostOnly = Boost ohne echten Besitz (eigener Hinweistext).
	local ownsLuck = MonetizationService.ownsPass(player, "Luck2x")
	local luckBoost = hasLuckBoost(player)
	return Odds.build(key, effect, {
		displayName = if entry then entry.displayName else key,
		currentLuck = getCurrentLuck(player),
		hasLuckGamepass = ownsLuck or luckBoost,
		luckBoostOnly = luckBoost and not ownsLuck,
		potionActive = MonetizationService.isLuckPotionActive(player),
	})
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

--- Studio-Test: Kauf ohne Roblox simulieren (nur RunService:IsStudio() + studioTest.enabled).
local function simulatePurchase(player: Player, key: string)
	if not isStudioTest() then
		return
	end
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
				message = `Studio-Test: {pass.displayName} simuliert gekauft.`,
			})
			pushStatus(player)
		end
		return
	end
	local product = Monetization.productByKey[key]
	if product then
		local purchaseId = "STUDIO_" .. HttpService:GenerateGUID(false)
		if not processPurchase(player, product, purchaseId) then
			sendPurchaseResult(player, {
				key = key,
				kind = "product",
				success = false,
				message = "Studio-Test: Gutschrift fehlgeschlagen.",
			})
		end
	end
end

local function onRequestPurchase(player: Player, key: any): { [string]: any }
	if not Net.rateLimit(player, "Monetization.RequestPurchase", 1) then
		return reply(false, "rateLimited", "Bitte warte einen Moment.")
	end
	if not validKey(key) then
		return reply(false, "invalidArgument", "Ungültige Anfrage.")
	end
	local state = states[player]
	if state == nil then
		return reply(false, "notReady", "Bitte warte einen Moment.")
	end

	local pass = Monetization.gamepassByKey[key]
	local product = Monetization.productByKey[key]
	local entry = pass or product
	if entry == nil then
		return reply(false, "unknownKey", "Dieses Angebot gibt es nicht.")
	end

	if pass and MonetizationService.ownsPass(player, key) then
		return reply(false, "alreadyOwned", "Das besitzt du schon.")
	end
	if product then
		if not Data.isLoaded(player) then
			return reply(false, "notLoaded", "Dein Spielstand wird noch geladen.")
		end
		if key == SEASON_PREMIUM_KEY and MonetizationService.ownsPass(player, SEASON_PREMIUM_KEY) then
			return reply(false, "alreadyOwned", "Du hast Premium in dieser Saison schon.")
		end
	end

	local simulate = entry.id == 0 and isStudioTest() and Monetization.studioTest.simulatePurchases == true
	if entry.id == 0 and not simulate then
		warnOnce(`notconfigured:{key}`, `Kauf von "{key}" angefragt, aber die ID ist noch 0 (Platzhalter).`)
		return reply(false, "notConfigured", "Dieses Angebot ist noch nicht verfügbar.")
	end

	-- Chancen-Anzeige: Bei Angeboten, die Zufall beeinflussen, öffnet der Server das
	-- Kauf-Fenster erst, nachdem er dem Spieler die Chancen geschickt hat.
	if Monetization.oddsEffects[key] ~= nil then
		local shownAt = state.oddsShownAt[key]
		if shownAt == nil or os.clock() - shownAt > Monetization.oddsConfirmWindowSeconds then
			local odds = buildOdds(player, key)
			state.oddsShownAt[key] = os.clock()
			return reply(false, "oddsRequired", "Schau dir zuerst die Chancen an.", { odds = odds })
		end
	end

	if simulate then
		task.spawn(simulatePurchase, player, key)
		return reply(true, "simulated", "Studio-Test: Kauf wird simuliert.")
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
		return reply(false, "promptFailed", "Das Kauf-Fenster konnte nicht geöffnet werden.")
	end
	if pass then
		-- Agent 35: merken, dass der Server dieses Fenster geöffnet hat (siehe onGamePassPurchaseFinished).
		state.promptedAt[key] = os.clock()
	end
	return reply(true, "prompted", "")
end

local function onGetOdds(player: Player, key: any): { [string]: any }
	if not Net.rateLimit(player, "Monetization.GetOdds", 4) then
		return reply(false, "rateLimited", "Bitte warte einen Moment.")
	end
	if not validKey(key) then
		return reply(false, "invalidArgument", "Ungültige Anfrage.")
	end
	local state = states[player]
	if state == nil then
		return reply(false, "notReady", "Bitte warte einen Moment.")
	end
	if Monetization.gamepassByKey[key] == nil and Monetization.productByKey[key] == nil then
		return reply(false, "unknownKey", "Dieses Angebot gibt es nicht.")
	end
	local odds = buildOdds(player, key)
	if odds == nil then
		return reply(true, "noRandomness", "Dieses Angebot beeinflusst keine Zufallschancen.")
	end
	state.oddsShownAt[key] = os.clock()
	return reply(true, "ok", "", { odds = odds })
end

local function onGetStatus(player: Player): { [string]: any }
	if not Net.rateLimit(player, "Monetization.GetStatus", 2) then
		return reply(false, "rateLimited", "Bitte warte einen Moment.")
	end
	if states[player] == nil then
		return reply(false, "notReady", "Bitte warte einen Moment.")
	end
	return reply(true, "ok", "", { status = buildStatus(player) })
end

local function onUsePotion(player: Player): { [string]: any }
	if not Net.rateLimit(player, "Monetization.UsePotion", 1) then
		return reply(false, "rateLimited", "Bitte warte einen Moment.")
	end
	if not Data.isLoaded(player) then
		return reply(false, "notLoaded", "Dein Spielstand wird noch geladen.")
	end
	local expiresAt, err =
		Data.usePotionFromStock(player, MonetizationService.getLuckPotionId(), math.floor(Luck.potion.durationSeconds))
	if expiresAt == nil then
		if err == "noStock" then
			return reply(false, "noStock", "Du hast keinen Glückstrank im Vorrat.")
		end
		return reply(false, tostring(err), "Der Trank konnte nicht benutzt werden.")
	end
	pushStatus(player)
	return reply(true, "ok", "Glückstrank aktiv!", { expiresAt = expiresAt, serverTime = os.time() })
end

--- Hüllt einen Handler: Fehler gehen ins Log, der Client bekommt eine saubere Antwort.
local function safeHandler(name: string, handler: (Player, ...any) -> { [string]: any })
	return function(player: Player, ...: any)
		local ok, result = pcall(handler, player, ...)
		if ok then
			return result
		end
		warn(`[Monetization] {name} für {player.Name}: {tostring(result)}`)
		return reply(false, "internalError", "Etwas ist schiefgelaufen. Bitte versuche es nochmals.")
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

	remotes.RequestPurchase.OnServerInvoke = safeHandler("RequestPurchase", onRequestPurchase)
	remotes.GetOddsForPurchase.OnServerInvoke = safeHandler("GetOddsForPurchase", onGetOdds)
	remotes.GetStatus.OnServerInvoke = safeHandler("GetStatus", onGetStatus)
	remotes.UsePotion.OnServerInvoke = safeHandler("UsePotion", onUsePotion)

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
