--!strict
--[[
	CompanionService – Pets (vorher "Begleiter") ausrüsten/ablegen, Plätze, Münzen-Einkommen (Agent 21, Welle A).

	Pets laufen dem Spieler in der Lobby nach (Darstellung: Client, CompanionController) und geben
	Münzen pro Sekunde, aber nur bei aktiver Spielzeit. Seit Welle A 08.12.2026 geben sie KEIN Glück mehr.
	Sie kämpfen nicht mit. Beschreibung: docs/systeme/Companions.md.

	Verträge (docs/SCHNITTSTELLEN.md):
	    CompanionService.getCoinsPerSecond(player): number  -- Münzen/s aller Pets (gedeckelt), für UI/andere Dienste
	    CompanionService.isEarning(player): boolean         -- false, solange der Spieler AFK ist
	    CompanionService.getSlots(player): number           -- für die UI
	    CompanionService.getLuckBonus(player): number       -- VERALTET, immer 0 (alte Aufrufer bleiben gültig)

	Münzen (Welle A): Alle petIncome.tickSeconds schreibt der Server Münzen gut (Data.addCoins, Grund "pets").
	Zeit = Server-Uhr (os.clock) seit der letzten Gutschrift, höchstens petIncome.maxElapsedSeconds pro
	Gutschrift (Deckel gegen Ruckler/Zeitsprünge). Die Rate rechnet nur der Server aus dem Profil
	(Config.Companions.getPetIncome); vom Client wird nichts angenommen. AFK (PlaytimeService) = keine Münzen.
	Rebirth-Trait "Münzen" (Welle D 08.12.2026, Config/Traits.luau): Rate × (1 + Bonus), vor dem Deckel.

	Offline (Designer-Entscheid 08.12.2026, petIncome.offline*): beim Beitritt einmal
	    Rate × min(Offline-Sekunden, offlineMaxSeconds = 3600) × offlineFactor (1).
	- Zeitstempel (os.time des Servers) und Rate merkt der Server beim Verlassen und alle offlineStampSeconds
	  (Data.setPetOfflineStamp, profile.extra.Pets = { lastSeen, rate }).
	- Beim Laden nimmt er den Stempel (lesen und löschen in EINEM Schritt, Data.takePetOfflineStamp): jede
	  Abwesenheit zählt höchstens einmal, auch bei Server-Wechsel und Rejoin (Münzen und Stempel stehen im selben
	  Spielstand). Zeit <= 0 (Uhr eines anderen Servers, Stempel aus der Zukunft) = nichts.
	- Rate = min(gemerkte Rate, Rate jetzt aus dem Profil): nach einem Rebirth (keine Pets) gibt es nichts, und
	  nichts lässt sich über einen Rebirth retten. Gutschrift auf die Münzen des laufenden Durchgangs.
	- Client: Remote Income mit offline = true und message ("Willkommen zurück! ..."), verzögert.

	Der Spielstand liegt in profile.companions (uids) und profile.companionSlots (Data-Dienst).
	Dieser Dienst ändert beides NUR über Data.setCompanions / Data.setCompanionSlots.

	Plätze: 3 gratis, mit Gamepass 5/10/20 (Config.Companions.tiers), dazu Rebirth-Bonus (ab Rebirth 10 +1,
	Config.Companions.rebirthBonusSlots). profile.companionSlots wird nur ERHÖHT (nie automatisch gesenkt):
	so kann ein Fehler bei der Gamepass-Abfrage keine Pets ablegen. Der Client kann Plätze nicht
	beeinflussen; die Obergrenze erzwingt Data.

	Replikation an alle Clients (ohne Modelle):
	    Player-Attribut "Companions" = "DinoId,Variante,Level[,F];DinoId,Variante,Level[,F];..." (F = fossilisiert)
	    (keine uids). Der Client baut daraus die Modelle selbst.

	Spieler-Attribut "PetCoinsPerSecond" (Zahl, nur Anzeige): Münzen/s aller Pets, 0 solange AFK.

	Remotes (System "Companion"): siehe docs/systeme/Companions.md. Neu (Welle A): "Income" (Server -> Besitzer)
	nach jeder Gutschrift.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

---------------------------------------------------------------------------
-- Laden (WaitForChild-Kette, Ergebnis als any: vermeidet Typ-Streit bei require)
---------------------------------------------------------------------------

local function loadModule(root: Instance, ...: string): any
	local node: Instance = root
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return require(node :: ModuleScript)
end

local Net = loadModule(ReplicatedStorage, "Shared", "Net")
local Config = loadModule(ReplicatedStorage, "Shared", "Config")
local DinoData: any = nil
do
	local ok, result = pcall(loadModule, ReplicatedStorage, "Shared", "Data")
	if ok then
		DinoData = result
	else
		warn("[CompanionService] Shared.Data nicht ladbar, Seltenheit unbekannt: " .. tostring(result))
	end
end
local ProfileData = loadModule(ServerScriptService, "Server", "Data")
-- Welle D 08.12.2026: Rebirth-Trait "Münzen" (Pet-Einkommen), direkt laden (nicht in Config/init.luau).
local Traits = loadModule(ReplicatedStorage, "Shared", "Config", "Traits")

local CompanionsConfig = Config.Companions

---------------------------------------------------------------------------
-- Konstanten
---------------------------------------------------------------------------

local SYSTEM = "Companion"
local ATTRIBUTE = "Companions"
--- Welle A 08.12.2026: Münzen/s aller Pets (nur Anzeige, 0 solange AFK).
local ATTR_RATE = "PetCoinsPerSecond"
local MAX_UID_LENGTH = 64
local HARD_MAX_SLOTS = 20
--- Grund für Data.addCoins (Statistik/Log).
local COIN_REASON = "pets"
local COIN_REASON_OFFLINE = "petsOffline"
--- Eigene Daten im Profil: profile.extra.Pets = { lastSeen, rate } für das Offline-Einkommen
--- (nur über Data.setPetOfflineStamp / Data.takePetOfflineStamp, Designer-Entscheid 08.12.2026).
--- Takt der Einkommens-Schleife (Sekunden). Gutschrift selbst alle petIncome.tickSeconds.
local LOOP_SECONDS = 1

--- Texte für den Spieler (Deutsch), nach Fehlercode.
local ERROR_TEXT: { [string]: string } = {
	invalidArgument = "Ungültige Anfrage.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	notOwned = "Dieser Dino gehört dir nicht.",
	inTrade = "Dieser Dino ist gerade im Handel.",
	tooMany = "Alle Pet-Plätze sind belegt.",
	noFreeSlot = "Alle Pet-Plätze sind belegt.",
	duplicate = "Ein Dino kann nur einmal Pet sein.",
	rateLimited = "Bitte warte kurz.",
	error = "Das hat nicht geklappt. Versuche es nochmal.",
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local CompanionService = {}

local stateRemote: RemoteEvent? = nil
local incomeRemote: RemoteEvent? = nil
--- Letzter an den Besitzer gesendeter Zustand (Text), um doppelte Sendungen zu sparen.
local lastSignature: { [Player]: string } = {}

--- Welle A 08.12.2026: Einkommen pro Spieler (nur Arbeitsspeicher, Server-Zeit os.clock).
type IncomeState = {
	lastCredit: number, -- os.clock() der letzten Gutschrift (oder des letzten Überspringens)
	carry: number, -- Bruchteil einer Münze, der beim nächsten Mal mitzählt (0 <= carry < 1)
	active: boolean, -- zuletzt gemessen: nicht AFK
	rebirths: number, -- zuletzt gesehene Rebirth-Zahl (Bonusplatz-Haken)
	-- Offline-Einkommen (08.12.2026): true, sobald der alte Stempel beim Laden genommen ist (erst dann wird neu
	-- gestempelt, sonst ginge die Abwesenheit verloren); os.clock() des letzten Stempels.
	offlineChecked: boolean,
	lastStamp: number,
}
local incomeStates: { [Player]: IncomeState } = {}
local warnedNoCoins = false

local monetizationCache: any = nil
local playtimeCache: any = nil

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local rarityWarned: { [string]: boolean } = {}

local function rarityOf(dinoId: string): string?
	if DinoData == nil or type(DinoData.getRarity) ~= "function" then
		return nil
	end
	local ok, rarity = pcall(DinoData.getRarity, dinoId)
	if ok and type(rarity) == "string" then
		return rarity
	end
	if not rarityWarned[dinoId] then
		rarityWarned[dinoId] = true
		warn("[CompanionService] Keine Seltenheit für " .. tostring(dinoId) .. " – Pet-Münzen 0")
	end
	return nil
end

--- Welle A 08.12.2026: Münzen pro Sekunde EINES Pets (Seltenheit, Level, Variante, Hybrid; nur Server-Daten).
local function incomeOf(dino: any): number
	return CompanionsConfig.getPetIncome(rarityOf(dino.dinoId), dino.variant, dino.level, dino.isHybrid == true)
end

--- Anzahl Rebirths aus dem Profil (0 ohne Eintrag).
local function rebirthsOf(profile: any): number
	local record = profile.rebirth
	local count = if type(record) == "table" then record.count else nil
	if type(count) ~= "number" or count ~= count or count < 0 then
		return 0
	end
	return math.floor(count)
end

--- Werte des Pet-Einkommens (Economy.coins.petIncome) mit sicheren Standards.
local function incomeNumber(key: string, default: number): number
	local cfg = CompanionsConfig.getPetIncomeConfig()
	local value = if cfg ~= nil then cfg[key] else nil
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end

--- MonetizationService nur verzögert und geschützt laden (anderer Agent baut ihn gleichzeitig).
local function getMonetization(): any
	if monetizationCache ~= nil then
		return monetizationCache
	end
	local ok, service = pcall(function()
		local module = (script.Parent :: Instance):FindFirstChild("MonetizationService")
		if module == nil then
			error("MonetizationService fehlt")
		end
		return require(module :: ModuleScript)
	end)
	if ok and type(service) == "table" then
		monetizationCache = service
		return service
	end
	return nil
end

--- PlaytimeService nur verzögert und geschützt laden (AFK-Erkennung, gehört Agent A1).
local function getPlaytime(): any
	if playtimeCache ~= nil then
		return playtimeCache
	end
	local ok, service = pcall(function()
		local module = (script.Parent :: Instance):FindFirstChild("PlaytimeService")
		if module == nil then
			error("PlaytimeService fehlt")
		end
		return require(module :: ModuleScript)
	end)
	if ok and type(service) == "table" then
		playtimeCache = service
		return service
	end
	return nil
end

--- true, wenn der Spieler gerade aktiv spielt (nicht AFK). Quelle: PlaytimeService (Eingabe/Bewegung in den
--- letzten PlaytimeRewards.afkSeconds). Fehlt der Dienst oder die Antwort: aktiv (STUDIO-TEST: AFK prüfen).
local function measureActive(player: Player): boolean
	local playtime = getPlaytime()
	if playtime == nil then
		return true
	end
	if type(playtime.isAfk) == "function" then
		local ok, afk = pcall(playtime.isAfk, player)
		if ok and type(afk) == "boolean" then
			return not afk
		end
	end
	if type(playtime.getState) == "function" then
		local ok, state = pcall(playtime.getState, player)
		if ok and type(state) == "table" and type(state.afk) == "boolean" then
			return not state.afk
		end
	end
	return true
end

--- Plätze nach Gamepass-Besitz (3, 5, 10 oder 20) plus Rebirth-Bonus. Kann warten. Fehlt der Dienst: Standard.
local function computeMaxSlots(player: Player): number
	local owned: { [string]: boolean } = {}
	local service = getMonetization()
	-- Fehler-Runde 07.12.2026 (Sicherheit S1): Plätze sind dauerhaft, darum nur von Roblox bestätigter
	-- Besitz (ownsPassConfirmed). Ein Kauf-Ereignis allein hebt die Plätze nicht an.
	local check = if service ~= nil then (service.ownsPassConfirmed or service.ownsPass) else nil
	if type(check) == "function" then
		for _, tier in CompanionsConfig.tiers do
			local ok, owns = pcall(check, player, tier.gamepassKey)
			if ok and owns == true then
				owned[tier.gamepassKey] = true
			end
		end
	end
	-- Welle A 08.12.2026: Rebirth-Bonusplatz (ab Rebirth 10). Profil erst NACH dem Warten lesen.
	local profile = ProfileData.getProfile(player)
	local rebirths = if profile ~= nil then rebirthsOf(profile) else 0
	return CompanionsConfig.getMaxSlots(owned, rebirths)
end

--- Hebt profile.companionSlots auf den Gamepass-Stand an (nie senken). Kann warten.
--- Gibt die aktuelle Slot-Zahl zurück.
local function refreshSlots(player: Player): number
	local target = computeMaxSlots(player)
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return CompanionsConfig.freeSlots
	end
	if target > profile.companionSlots and target <= HARD_MAX_SLOTS then
		ProfileData.setCompanionSlots(player, target)
		profile = ProfileData.getProfile(player)
		if profile == nil then
			return CompanionsConfig.freeSlots
		end
	end
	return profile.companionSlots
end

--- Text für alle Clients: "DinoId,Variante,Level[,F];..." (nur ausgerüstete, höchstens Slots viele).
--- ",F" am Ende = fossilisiert (Modell 5 % grösser, Fehler-Runde B 07.12.2026). Alte Clients lesen nur 3 Felder.
local function buildPublicText(profile: any): string
	local parts: { string } = {}
	local count = math.min(#profile.companions, profile.companionSlots)
	for i = 1, count do
		local dino = profile.dinos[profile.companions[i]]
		if dino ~= nil then
			local fossil = if dino.fossilized == true then ",F" else ""
			parts[#parts + 1] = `{dino.dinoId},{dino.variant},{dino.level}{fossil}`
		end
	end
	return table.concat(parts, ";")
end

--- Welle A 08.12.2026: Münzen/s aller ausgerüsteten Pets (gedeckelt) und je Pet (Reihenfolge wie die uids).
local function computeIncome(profile: any): (number, { number }, { string })
	local uids: { string } = {}
	local perPet: { number } = {}
	local total = 0
	local count = math.min(#profile.companions, profile.companionSlots)
	-- Welle D 08.12.2026: Rebirth-Trait "Münzen" (gedeckelt in Traits.getBonuses)
	local traitFactor = 1 + Traits.forProfile(profile).petCoinsPct
	for i = 1, count do
		local uid = profile.companions[i]
		local dino = profile.dinos[uid]
		if dino ~= nil then
			local rate = incomeOf(dino) * traitFactor
			uids[#uids + 1] = uid
			perPet[#perPet + 1] = rate
			total += rate
		end
	end
	return CompanionsConfig.capPetIncome(total), perPet, uids
end

local function isActiveNow(player: Player): boolean
	local st = incomeStates[player]
	return st == nil or st.active
end

local function buildState(player: Player, profile: any): { [string]: any }
	local total, perPet, uids = computeIncome(profile)
	local rebirths = rebirthsOf(profile)
	local nextBonus = CompanionsConfig.getNextRebirthBonus(rebirths)
	return {
		slots = profile.companionSlots,
		maxSlots = HARD_MAX_SLOTS,
		uids = uids,
		-- Welle A 08.12.2026: Pets geben kein Glück mehr (Feld bleibt 0 für alte Anzeigen).
		luckBonus = 0,
		-- Münzen pro Sekunde (gesamt, gedeckelt) und je Pet in uid-Reihenfolge (ungedeckelt).
		coinsPerSecond = total,
		petIncome = perPet,
		-- false = AFK, der Server schreibt gerade nichts gut ("Pausiert").
		earning = isActiveNow(player),
		tickSeconds = incomeNumber("tickSeconds", 5),
		-- Rebirth-Bonusplätze: jetzt, und ab welcher Rebirth-Zahl der nächste kommt (nil = keiner mehr).
		rebirthBonusSlots = CompanionsConfig.getRebirthBonusSlots(rebirths),
		nextBonusRebirths = if nextBonus ~= nil then nextBonus.rebirths else nil,
	}
end

--- Setzt das Attribut für alle und schickt dem Besitzer den Zustand (nur bei Änderung).
local function publish(player: Player)
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	local text = buildPublicText(profile)
	if player:GetAttribute(ATTRIBUTE) ~= text then
		player:SetAttribute(ATTRIBUTE, text)
	end
	local state = buildState(player, profile)
	local shownRate = if state.earning then state.coinsPerSecond else 0
	if player:GetAttribute(ATTR_RATE) ~= shownRate then
		player:SetAttribute(ATTR_RATE, shownRate)
	end
	local signature = table.concat(state.uids, ",")
		.. "|"
		.. tostring(state.slots)
		.. "|"
		.. text
		.. "|"
		.. tostring(state.coinsPerSecond)
		.. "|"
		.. tostring(state.earning)
		.. "|"
		.. tostring(state.rebirthBonusSlots)
	if lastSignature[player] ~= signature then
		lastSignature[player] = signature
		if stateRemote ~= nil then
			stateRemote:FireClient(player, state)
		end
	end
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen (Verträge)
---------------------------------------------------------------------------

--- VERALTET seit Welle A 08.12.2026 (Designer-Entscheid): Pets geben kein Glück mehr. Immer 0, damit alte
--- Aufrufer (DrawService, RebirthService) ohne Änderung weiterlaufen.
function CompanionService.getLuckBonus(_player: Player): number
	return 0
end

--- Welle A 08.12.2026: Münzen pro Sekunde aller ausgerüsteten Pets (gedeckelt), unabhängig von AFK.
--- 0 ohne Profil. Wartet nicht.
function CompanionService.getCoinsPerSecond(player: Player): number
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return 0
	end
	local total = computeIncome(profile)
	return total
end

--- Welle A 08.12.2026: true, wenn die Pets gerade Münzen bringen (Spieler nicht AFK). Wartet nicht.
function CompanionService.isEarning(player: Player): boolean
	return ProfileData.getProfile(player) ~= nil and isActiveNow(player)
end

--- Aktuelle Platz-Zahl (3 gratis, oder 5/10/20 nach Gamepass, plus Rebirth-Bonus). Wartet nicht.
function CompanionService.getSlots(player: Player): number
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return CompanionsConfig.freeSlots
	end
	return profile.companionSlots
end

--- uids der ausgerüsteten Pets (Kopie, nur eigene). Für andere Dienste/UI.
function CompanionService.getEquipped(player: Player): { string }
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return {}
	end
	return table.clone(profile.companions)
end

---------------------------------------------------------------------------
-- Ausrüsten / Ablegen
---------------------------------------------------------------------------

--- Schreibt die neue Liste über den Data-Dienst. Data prüft Besitz, Handel, Doppelte und Slots.
local function applyList(player: Player, list: { string }): (boolean, string?)
	local ok, code = ProfileData.setCompanions(player, list)
	if ok then
		publish(player)
		return true, nil
	end
	return false, if type(code) == "string" then code else "error"
end

local function equip(player: Player, uid: any): (boolean, string?)
	if type(uid) ~= "string" or #uid == 0 or #uid > MAX_UID_LENGTH then
		return false, "invalidArgument"
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	if profile.dinos[uid] == nil then
		return false, "notOwned"
	end
	if table.find(profile.companions, uid) ~= nil then
		return true, nil
	end
	if #profile.companions >= profile.companionSlots then
		-- Vielleicht wurde gerade ein Gamepass gekauft: Slots prüfen (kann warten).
		refreshSlots(player)
		profile = ProfileData.getProfile(player)
		if profile == nil then
			return false, "notLoaded"
		end
		if table.find(profile.companions, uid) ~= nil then
			return true, nil
		end
		if #profile.companions >= profile.companionSlots then
			return false, "noFreeSlot"
		end
	end
	-- Ab hier kein Warten mehr bis zum Schreiben: Liste frisch aus dem aktuellen Profil.
	local list = table.clone(profile.companions)
	table.insert(list, uid)
	return applyList(player, list)
end

local function unequip(player: Player, uid: any): (boolean, string?)
	if type(uid) ~= "string" or #uid == 0 or #uid > MAX_UID_LENGTH then
		return false, "invalidArgument"
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	local index = table.find(profile.companions, uid)
	if index == nil then
		return true, nil
	end
	local list = table.clone(profile.companions)
	table.remove(list, index)
	return applyList(player, list)
end

-- Fehler-Runde C (docs/ABGLEICH.md V4): setAll und das Remote Companion.SetAll entfernt (kein Client-Aufrufer;
-- das Team-Fenster nutzt Equip/Unequip).

--- Gemeinsamer Rahmen für alle Anfragen vom Client: Tempolimit, Fehlerschutz, Antworttext.
local function handle(player: Player, key: string, action: () -> (boolean, string?)): (boolean, string?, string?)
	if not Net.rateLimit(player, "Companion." .. key, CompanionsConfig.requestsPerSecond) then
		return false, "rateLimited", ERROR_TEXT.rateLimited
	end
	local ok, success, code = pcall(action)
	if not ok then
		warn("[CompanionService] " .. key .. " fehlgeschlagen: " .. tostring(success))
		return false, "error", ERROR_TEXT.error
	end
	if success then
		return true, nil, nil
	end
	local errorCode = if type(code) == "string" then code else "error"
	return false, errorCode, ERROR_TEXT[errorCode] or ERROR_TEXT.error
end

---------------------------------------------------------------------------
-- Münzen-Einkommen (Welle A 08.12.2026). Nur Server-Zeit, nur Server-Daten, mit Deckel.
---------------------------------------------------------------------------

local function getIncomeState(player: Player): IncomeState
	local st = incomeStates[player]
	if st == nil then
		local profile = ProfileData.getProfile(player)
		st = {
			lastCredit = os.clock(),
			carry = 0,
			active = true,
			rebirths = if profile ~= nil then rebirthsOf(profile) else 0,
			offlineChecked = false,
			lastStamp = os.clock(),
		}
		incomeStates[player] = st
	end
	return st
end

--- Schreibt Münzen über Data.addCoins gut (wartet nie). Rückgabe: (gutgeschrieben, neuer Stand?).
local function creditCoins(player: Player, amount: number, reason: string): (number, number?)
	if amount <= 0 then
		return 0, nil
	end
	local addCoins = (ProfileData :: any).addCoins
	if type(addCoins) ~= "function" then
		if not warnedNoCoins then
			warnedNoCoins = true
			warn("[CompanionService] Data.addCoins fehlt – Pets bringen noch keine Münzen")
		end
		return 0, nil
	end
	local ok, balance, err = pcall(addCoins, player, amount, reason)
	if not ok or err ~= nil or type(balance) ~= "number" then
		if not ok then
			warn("[CompanionService] Data.addCoins fehlgeschlagen: " .. tostring(balance))
		end
		return 0, nil
	end
	return amount, balance
end

--- Ein Takt für einen Spieler: alle tickSeconds AFK prüfen und gutschreiben. Wartet nie.
local function tickIncome(player: Player, now: number)
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	local st = getIncomeState(player)
	local elapsed = now - st.lastCredit
	if elapsed < math.max(incomeNumber("tickSeconds", 5), 1) then
		return
	end
	st.lastCredit = now

	-- Nur aktive Spielzeit zählt: AFK = keine Münzen (die Zeit wird verworfen, nicht nachgeholt).
	local active = measureActive(player)
	if active ~= st.active then
		st.active = active
		publish(player)
	end
	if not active then
		return
	end

	local rate, perPet = computeIncome(profile)
	if rate <= 0 then
		st.carry = 0
		return
	end
	-- Deckel: nie mehr als maxElapsedSeconds auf einmal (Server-Ruckler, Zeitsprung).
	local seconds = math.min(elapsed, math.max(incomeNumber("maxElapsedSeconds", 15), 1))
	local amount = rate * seconds + st.carry
	local whole = math.floor(amount)
	st.carry = math.clamp(amount - whole, 0, 0.999)
	if whole <= 0 then
		return
	end
	local credited, balance = creditCoins(player, whole, COIN_REASON)
	if credited <= 0 then
		st.carry = 0
		return
	end
	if incomeRemote ~= nil then
		incomeRemote:FireClient(player, {
			amount = credited,
			seconds = seconds,
			perSecond = rate,
			perPet = perPet,
			coins = balance,
		})
	end
end

--- Offline-Einkommen an? (petIncome.offlineEnabled, Dauer und Faktor > 0)
local function offlineEnabled(): boolean
	local cfg = CompanionsConfig.getPetIncomeConfig()
	return cfg ~= nil
		and cfg.offlineEnabled == true
		and incomeNumber("offlineMaxSeconds", 0) > 0
		and incomeNumber("offlineFactor", 0) > 0
end

--- Merkt Zeitpunkt (os.time des Servers) und Rate jetzt für das Offline-Einkommen (beim Verlassen und alle
--- offlineStampSeconds). Erst nachdem der alte Stempel beim Laden genommen ist. Wartet nie.
local function stampLastSeen(player: Player)
	local st = incomeStates[player]
	if st == nil or not st.offlineChecked or not offlineEnabled() then
		return
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	st.lastStamp = os.clock()
	local rate = computeIncome(profile)
	ProfileData.setPetOfflineStamp(player, os.time(), rate)
end

--- "45 Min." / "1 Std." für die Meldung.
local function awayText(seconds: number): string
	local minutes = math.max(math.floor(seconds / 60 + 0.5), 1)
	if minutes >= 60 then
		local hours = math.floor(minutes / 60)
		local rest = minutes % 60
		return if rest == 0 then `{hours} Std.` else `{hours} Std. {rest} Min.`
	end
	return `{minutes} Min.`
end

--[[
	Offline-Einkommen beim Laden (Designer-Entscheid 08.12.2026). Nimmt den Stempel in EINEM Schritt (lesen und
	löschen), rechnet Rate × min(Sekunden weg, offlineMaxSeconds) × offlineFactor mit
	Rate = min(gemerkte Rate, Rate jetzt) und schreibt die Münzen gut. Wartet nie (Meldung an den Client verzögert).
]]
local function grantOffline(player: Player)
	local st = getIncomeState(player)
	if st.offlineChecked then
		return
	end
	-- Ab jetzt darf neu gestempelt werden (auch wenn unten etwas schiefgeht: lieber kein Offline als doppelt).
	st.offlineChecked = true
	st.lastStamp = os.clock()
	if not offlineEnabled() then
		return
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	local ok, _, lastSeen, savedRate = ProfileData.takePetOfflineStamp(player)
	if not ok or type(lastSeen) ~= "number" or type(savedRate) ~= "number" then
		return
	end
	-- Server-Uhr. Negativ (Stempel aus der Zukunft, Uhr eines anderen Servers) = nichts; höchstens 1 Std.
	local away = os.time() - lastSeen
	if away <= 0 then
		return
	end
	away = math.min(away, math.max(incomeNumber("offlineMaxSeconds", 3600), 0))
	local currentRate = computeIncome(profile)
	local rate = math.min(CompanionsConfig.capPetIncome(savedRate), currentRate)
	local coins = math.floor(rate * away * math.max(incomeNumber("offlineFactor", 1), 0))
	local cap = math.floor(incomeNumber("offlineCap", 0))
	if cap > 0 then
		coins = math.min(coins, cap)
	end
	if coins <= 0 then
		return
	end
	local credited, balance = creditCoins(player, coins, COIN_REASON_OFFLINE)
	if credited <= 0 then
		return
	end
	print(`[CompanionService] {player.Name}: Offline-Einkommen {credited} Münzen ({away} s × {rate}/s)`)
	local cfg = CompanionsConfig.getPetIncomeConfig() or {}
	local message: string? = nil
	if away >= incomeNumber("offlineNoticeMinSeconds", 60) and type(cfg.offlineText) == "string" then
		message = (string.gsub(cfg.offlineText, "{(%w+)}", function(key: string): string
			if key == "coins" then
				return CompanionsConfig.formatRate(credited)
			elseif key == "time" then
				return awayText(away)
			end
			return "{" .. key .. "}"
		end))
	end
	-- STUDIO-TEST: Pets ausrüsten, Spiel verlassen, nach 2 Min. neu beitreten: Meldung "Willkommen zurück! Deine
	-- Pets haben X Münzen verdient (2 Min.)", X = Münzen/s × 120. Nach über 1 Std.: X = Münzen/s × 3600.
	task.delay(math.max(incomeNumber("offlineNoticeDelaySeconds", 6), 0), function()
		if player.Parent ~= Players or incomeRemote == nil then
			return
		end
		incomeRemote:FireClient(player, {
			amount = credited,
			seconds = away,
			offline = true,
			coins = balance,
			perSecond = rate,
			message = message,
		})
	end)
end

--- Rebirth-Haken (Welle A): ab Rebirth 10 ein Pet-Platz mehr. Prüft nur bei geänderter Rebirth-Zahl
--- (ProfileChanged "rebirth" feuert auch bei jedem Zug).
local function onRebirthChanged(player: Player)
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	local st = getIncomeState(player)
	local rebirths = rebirthsOf(profile)
	if rebirths == st.rebirths then
		return
	end
	local before = CompanionsConfig.getRebirthBonusSlots(st.rebirths)
	st.rebirths = rebirths
	if CompanionsConfig.getRebirthBonusSlots(rebirths) ~= before then
		task.spawn(function()
			refreshSlots(player)
			publish(player)
		end)
	else
		publish(player)
	end
end

---------------------------------------------------------------------------
-- Dienst
---------------------------------------------------------------------------

function CompanionService:Init()
	stateRemote = Net.event(SYSTEM, "State")
	incomeRemote = Net.event(SYSTEM, "Income")

	-- Client -> Server (RemoteFunction: Antwort = (ok, Code, Text))
	local equipFn = Net.func(SYSTEM, "Equip")
	equipFn.OnServerInvoke = function(player: Player, uid: any)
		return handle(player, "Equip", function()
			return equip(player, uid)
		end)
	end

	local unequipFn = Net.func(SYSTEM, "Unequip")
	unequipFn.OnServerInvoke = function(player: Player, uid: any)
		return handle(player, "Unequip", function()
			return unequip(player, uid)
		end)
	end

	local getStateFn = Net.func(SYSTEM, "GetState")
	getStateFn.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "Companion.GetState", CompanionsConfig.requestsPerSecond) then
			return nil
		end
		local profile = ProfileData.getProfile(player)
		if profile == nil then
			return nil
		end
		return buildState(player, profile)
	end

	-- Profil geladen: Pets an alle melden, Offline-Einkommen (falls an), dann Plätze nach Gamepass/Rebirth.
	ProfileData.ProfileLoaded:Connect(function(player: Player)
		getIncomeState(player)
		local okOffline, errOffline = pcall(grantOffline, player)
		if not okOffline then
			warn("[CompanionService] Offline-Einkommen fehlgeschlagen: " .. tostring(errOffline))
		end
		publish(player)
		refreshSlots(player)
		publish(player)
	end)

	-- Pets, Dinos (Level, Verkauf, Handel) oder Plätze haben sich geändert.
	ProfileData.ProfileChanged:Connect(function(player: Player, what: string)
		if what == "companions" or what == "dinos" or what == "trade" or what == "update" or what == "traits" then
			publish(player)
		elseif what == "rebirth" then
			onRebirthChanged(player)
		end
	end)

	-- Letzte Gelegenheit vor dem Speichern: Zeitpunkt und Rate fürs Offline-Einkommen merken (wartet nie).
	ProfileData.ProfileReleasing:Connect(function(player: Player)
		local ok, err = pcall(stampLastSeen, player)
		if not ok then
			warn("[CompanionService] Offline-Zeitpunkt nicht gemerkt: " .. tostring(err))
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastSignature[player] = nil
		incomeStates[player] = nil
	end)
end

function CompanionService:Start()
	-- Spieler, deren Profil schon geladen ist, bevor wir bereit waren.
	for _, player in Players:GetPlayers() do
		if ProfileData.isLoaded(player) then
			task.spawn(function()
				-- Profil kam vor Init: Offline-Einkommen hier nachholen (einmal pro Sitzung, offlineChecked)
				local okOffline, errOffline = pcall(grantOffline, player)
				if not okOffline then
					warn("[CompanionService] Offline-Einkommen fehlgeschlagen: " .. tostring(errOffline))
				end
				publish(player)
				refreshSlots(player)
				publish(player)
			end)
		end
	end

	-- Welle A 08.12.2026: Münzen-Einkommen. Eine Schleife für alle Spieler, Gutschrift je Spieler alle tickSeconds.
	task.spawn(function()
		while true do
			task.wait(LOOP_SECONDS)
			local now = os.clock()
			local stampEvery = math.max(incomeNumber("offlineStampSeconds", 60), 10)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(tickIncome, player, now)
				if not ok then
					warn("[CompanionService] Einkommen für " .. player.Name .. " fehlgeschlagen: " .. tostring(err))
				end
				-- Offline-Stempel auch während des Spielens (Schutz bei Server-Absturz)
				local st = incomeStates[player]
				if st ~= nil and st.offlineChecked and now - st.lastStamp >= stampEvery then
					local okStamp, errStamp = pcall(stampLastSeen, player)
					if not okStamp then
						warn("[CompanionService] Offline-Stempel für " .. player.Name .. ": " .. tostring(errStamp))
					end
				end
			end
		end
	end)

	-- Gamepass-Kauf im Spiel: Slots sofort erhöhen.
	local service = getMonetization()
	if service ~= nil and service.PassChanged ~= nil then
		local ok, err = pcall(function()
			service.PassChanged:Connect(function(player: Player, key: any)
				if type(key) == "string" and string.sub(key, 1, 14) == "CompanionSlots" then
					refreshSlots(player)
					publish(player)
				end
			end)
		end)
		if not ok then
			warn("[CompanionService] PassChanged nicht verbunden: " .. tostring(err))
		end
	end
end

return CompanionService
