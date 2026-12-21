--!strict
--[[
	CompanionService – Pets (vorher "Begleiter") ausrüsten/ablegen, Plätze, Münzen-Einkommen (Agent 21, Welle A).

	Pets laufen dem Spieler in der Lobby nach (Darstellung: Client, CompanionController) und geben
	Münzen pro Sekunde, aber nur bei aktiver Spielzeit. Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md): Pets geben
	Münzen UND Glück. Jede Art hat ein Profil (Config.Companions.petProfiles: Schatzsucher/Jäger/Allrounder/
	Glücksbringer, nach Kampf-Rolle oder Override), das nur das Glück gewichtet. Pet-Glück ist ein Prozentwert
	(Companions.petLuck, Summe gedeckelt mit maxPercent), DrawService gibt ihn als petLuckPercent an Luck.compute
	(Faktor, Deckel Luck.stacking.caps.pets). Sie kämpfen nicht mit. Beschreibung: docs/systeme/Companions.md.

	Seit 10.12.2026 (Companions.petsFromTeam): Pets = Kampf-Team. Die Pet-Liste folgt profile.team (syncFromTeam),
	die Remotes Equip, Unequip und EquipBest antworten "teamOnly". Gamepässe "CompanionSlots*" bringen so nichts mehr.

	Verträge (docs/SCHNITTSTELLEN.md):
	    CompanionService.getCoinsPerSecond(player): number  -- Münzen/s aller Pets (gedeckelt), für UI/andere Dienste
	    CompanionService.isEarning(player): boolean         -- false, solange der Spieler AFK ist
	    CompanionService.getSlots(player): number           -- für die UI
	    CompanionService.getLuckBonus(player): number       -- VERALTET, immer 0 (additives Begleiter-Glück, alte Aufrufer)
	    CompanionService.getPetLuckPercent(player): number  -- Welle E: Pet-Glück in Prozent (gedeckelt), für DrawService
	    CompanionService.getRebirthPreview(player): {...}?  -- Welle E: Münzen/s und Glück % jetzt / auf Level 1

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
	- Rate = min(gemerkte Rate, Rate jetzt aus dem Profil): nichts lässt sich über einen Rebirth retten (Welle E:
	  Pets bleiben beim Rebirth, aber auf Level 1, also mit der kleineren Rate).
	  Gutschrift auf die Münzen des laufenden Durchgangs. Pet-Glück wirkt offline nicht (nur beim Ziehen).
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
	nach jeder Gutschrift. Neu (Welle E): "EquipBest" (Func, optional mode "balanced" | "coins" | "luck"): der
	SERVER wählt aus den eigenen Dinos (ohne Handel) die besten für alle Plätze; der Client schickt keine uids.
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
local Rebirth = loadModule(ReplicatedStorage, "Shared", "Config", "Rebirth")

local Dragons = loadModule(ReplicatedStorage, "Shared", "Config", "Dragons")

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
	invalidArgument = "Invalid request.",
	notLoaded = "Your save is not loaded yet.",
	notOwned = "This dino doesn't belong to you.",
	inTrade = "This dino is in a trade right now.",
	vaultLocked = "This dino is in the vault.",
	inPark = "This dino is in your park.",
	tooMany = "All pet slots are taken.",
	noFreeSlot = "All pet slots are taken.",
	duplicate = "A dino can only be a pet once.",
	nothing = "You have no dinos that can be pets.", -- Welle E 08.12.2026 (EquipBest)
	rateLimited = "Please wait a moment.",
	error = "That didn't work. Try again.",
	teamOnly = "Your pets are now your battle team. Build your team.", -- 10.12.2026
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

--- Welle E 08.12.2026: Kampf-Rolle einer Art (Shared.Data DinoStats[id].role; Hybride: nil -> Profil per Hash).
local function roleOf(dinoId: string): string?
	local stats = if DinoData ~= nil then DinoData.DinoStats else nil
	local entry = if type(stats) == "table" then stats[dinoId] else nil
	return if type(entry) == "table" and type(entry.role) == "string" then entry.role else nil
end

--- Welle E 08.12.2026: Profil-ID eines Pets (Override, sonst Rolle, sonst fester Hash).
local function profileIdOf(dino: any): string
	return CompanionsConfig.getPetProfileId(dino.dinoId, roleOf(dino.dinoId))
end

--- Welle E 08.12.2026: (Münzen/s, Glück %) EINES Pets mit Profil (Seltenheit, Level, Variante, Hybrid; nur
--- Server-Daten). levelOverride: z. B. 1 für die Rebirth-Vorschau.
--- scales (21.12.2026): der Spieler ist in der Drachenwelt. Nur dort verdienen Drachen mit Dragons.coinFactor (Scales),
--- in der Dino-Welt so viele Münzen wie ihre Dino-Art.
local function valuesOf(dino: any, levelOverride: number?, scales: boolean): (number, number)
	local coins, luck = CompanionsConfig.getPetValues(
		rarityOf(dino.dinoId),
		dino.variant,
		levelOverride or dino.level,
		dino.isHybrid == true,
		profileIdOf(dino),
		dino.egg,
		dino.dinoId
	)
	if not scales and Dragons.dinoOf(dino.dinoId) ~= nil then
		coins /= Dragons.coinFactor
	end
	return coins, luck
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

--- Das fünfte Feld liefert die berechnete Rate inklusive Traits. Alte Clients lesen nur die ersten vier.
local function buildPublicText(profile: any, perPet: { number }): string
	local parts: { string } = {}
	local count = math.min(#profile.companions, profile.companionSlots)
	for i = 1, count do
		local dino = profile.dinos[profile.companions[i]]
		if dino ~= nil then
			local fossil = if dino.fossilized == true then "F" else ""
			parts[#parts + 1] = `{dino.dinoId},{dino.variant},{dino.level},{fossil},{perPet[#parts + 1]}`
		end
	end
	return table.concat(parts, ";")
end

--- Welle A 08.12.2026: Münzen/s aller ausgerüsteten Pets (gedeckelt) und je Pet (Reihenfolge wie die uids).
--- Welle E 08.12.2026: dazu Pet-Glück in Prozent (gesamt gedeckelt, je Pet ungedeckelt). levelOverride = alle
--- Pets mit diesem Level rechnen (Rebirth-Vorschau).
local function computeIncome(profile: any, levelOverride: number?): (number, { number }, { string }, number, { number })
	local uids: { string } = {}
	local perPet: { number } = {}
	local perLuck: { number } = {}
	local total = 0
	local luckTotal = 0
	local count = math.min(#profile.companions, profile.companionSlots)
	-- Welle D 08.12.2026: Rebirth-Trait "Münzen" (gedeckelt in Traits.getBonuses)
	local traitFactor = 1 + Traits.forProfile(profile).petCoinsPct
	local scales = Dragons.inWallet(profile)
	for i = 1, count do
		local uid = profile.companions[i]
		local dino = profile.dinos[uid]
		if dino ~= nil then
			local coins, luck = valuesOf(dino, levelOverride, scales)
			local rate = coins * traitFactor
			uids[#uids + 1] = uid
			perPet[#perPet + 1] = rate
			perLuck[#perLuck + 1] = luck
			total += rate
			luckTotal += luck
		end
	end
	return CompanionsConfig.capPetIncome(total), perPet, uids, CompanionsConfig.capPetLuck(luckTotal), perLuck
end

local function isActiveNow(player: Player): boolean
	local st = incomeStates[player]
	return st == nil or st.active
end

-- Nur für die Anzeige. Data.addCoins wendet diesen Faktor bei der Auszahlung selbst an.
local function displayFactor(rebirths: number): number
	return if Rebirth.coinFactorApplies(COIN_REASON) then Rebirth.getCoinFactor(rebirths) else 1
end

local function buildState(player: Player, profile: any): { [string]: any }
	local total, perPet, uids, luckTotal, perLuck = computeIncome(profile)
	local rebirths = rebirthsOf(profile)
	local factor = displayFactor(rebirths)
	total *= factor
	for i, rate in perPet do perPet[i] = rate * factor end
	local nextBonus = CompanionsConfig.getNextRebirthBonus(rebirths)
	-- Welle E 08.12.2026: Profil je Pet (Reihenfolge wie uids)
	local profiles: { { [string]: any } } = {}
	for _, uid in uids do
		local dino = profile.dinos[uid]
		local id = if dino ~= nil then profileIdOf(dino) else "Balanced"
		local def = CompanionsConfig.getPetProfile(id)
		table.insert(profiles, { id = id, name = def.name, coins = def.coins, luck = def.luck })
	end
	local texts = CompanionsConfig.texts or {}
	return {
		slots = profile.companionSlots,
		maxSlots = HARD_MAX_SLOTS,
		uids = uids,
		-- Welle A 08.12.2026: additives Begleiter-Glück gibt es nicht mehr (Feld bleibt 0 für alte Anzeigen).
		luckBonus = 0,
		-- Welle E 08.12.2026: Pet-Glück in Prozent (gesamt gedeckelt) und je Pet, Profile je Pet
		luckPercent = luckTotal,
		luckText = CompanionsConfig.formatLuckPercent(luckTotal),
		luckMaxPercent = CompanionsConfig.petLuck.maxPercent,
		petLuck = perLuck,
		petProfiles = profiles,
		equipBestLabel = texts.equipBestLabel,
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
	local state = buildState(player, profile)
	local text = buildPublicText(profile, state.petIncome)
	if player:GetAttribute(ATTRIBUTE) ~= text then
		player:SetAttribute(ATTRIBUTE, text)
	end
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
		.. "|"
		.. tostring(state.luckPercent)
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

--- VERALTET seit Welle A 08.12.2026: additives Begleiter-Glück gibt es nicht mehr. Immer 0, damit alte Aufrufer
--- (RebirthService Welten-Glück) ohne Änderung weiterlaufen. Pet-Glück (Welle E) liefert getPetLuckPercent.
function CompanionService.getLuckBonus(_player: Player): number
	return 0
end

--- Welle E 08.12.2026: Pet-Glück in Prozent (Summe der ausgerüsteten Pets, gedeckelt mit petLuck.maxPercent).
--- DrawService gibt es als petLuckPercent an Luck.compute. Wirkt auch bei AFK (nur das Ziehen zählt). Wartet nie.
function CompanionService.getPetLuckPercent(player: Player): number
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return 0
	end
	local _, _, _, luckTotal = computeIncome(profile)
	return luckTotal
end

--- Welle E 08.12.2026: für die Rebirth-Vorschau (Rebirth.State.preview): Münzen/s und Pet-Glück jetzt und mit
--- denselben Pets auf Level 1 (nach dem Rebirth). nil ohne Profil. Wartet nie.
function CompanionService.getRebirthPreview(player: Player): { [string]: any }?
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return nil
	end
	local coinsNow, _, _, luckNow = computeIncome(profile)
	local coinsAfter, _, _, luckAfter = computeIncome(profile, 1)
	return {
		coinsNow = coinsNow * displayFactor(rebirthsOf(profile)),
		coinsAfter = coinsAfter * displayFactor(rebirthsOf(profile) + 1),
		luckNow = luckNow,
		luckAfter = luckAfter,
		luckNowText = CompanionsConfig.formatLuckPercent(luckNow),
		luckAfterText = CompanionsConfig.formatLuckPercent(luckAfter),
	}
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

--[[
	Welle E 08.12.2026: "Beste ausrüsten". Der SERVER wählt aus den EIGENEN Dinos (profile.dinos, ohne Handel)
	die besten für alle Plätze (profile.companionSlots); der Client schickt keine uids (fremde uids gibt es hier
	gar nicht, Data.setCompanions prüft Besitz/Handel/Doppelte trotzdem).
	Wert eines Kandidaten = wCoins × Münzen/S_c + wLuck × min(Glück, Rest bis Deckel)/S_l (gierig, Platz für Platz).
	S_c/S_l = höchster Einzelwert im Bestand (Normierung). mode: "balanced" (Companions.bestWeights), "coins", "luck".
	Gleichstand: schon ausgerüstete zuerst (keine unnötigen Wechsel), dann uid.
	Rückgabe: (ok, Code). Code "same" = schon die beste Auswahl (kein Schreiben). Kann warten (refreshSlots).
]]
local function equipBest(player: Player, mode: any): (boolean, string?)
	if mode ~= nil and mode ~= "balanced" and mode ~= "coins" and mode ~= "luck" then
		return false, "invalidArgument"
	end
	-- Plätze zuerst (kann warten), danach nichts mehr bis zum Schreiben.
	refreshSlots(player)
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	local slots = math.max(math.floor(tonumber(profile.companionSlots) or 0), 0)
	local weights = CompanionsConfig.bestWeights or { coins = 0.5, luck = 0.5 }
	local wCoins = if mode == "luck" then 0 else math.max(tonumber(weights.coins) or 0.5, 0)
	local wLuck = if mode == "coins" then 0 else math.max(tonumber(weights.luck) or 0.5, 0)
	if mode == "coins" then
		wCoins = 1
	elseif mode == "luck" then
		wLuck = 1
	end
	local traitFactor = 1 + Traits.forProfile(profile).petCoinsPct
	local equipped: { [string]: boolean } = {}
	for _, uid in profile.companions do
		equipped[uid] = true
	end

	type Candidate = { uid: string, coins: number, luck: number, equipped: boolean }
	local candidates: { Candidate } = {}
	local maxCoins, maxLuck = 0, 0
	local exhibits = ProfileData.exhibitSet(profile) -- 21.12.2026: Ausstellungsstücke sind nicht im Inventar
	for uid, dino in profile.dinos do
		if type(uid) == "string" and type(dino) == "table" and dino.tradeId == nil and not exhibits[uid] and require(game:GetService("ReplicatedStorage").Shared.Config.Eggs).vaultAge(dino, profile.ageProgress) == nil then
			local coins, luck = valuesOf(dino)
			coins *= traitFactor
			if coins > 0 or luck > 0 then
				table.insert(candidates, { uid = uid, coins = coins, luck = luck, equipped = equipped[uid] == true })
				maxCoins = math.max(maxCoins, coins)
				maxLuck = math.max(maxLuck, luck)
			end
		end
	end
	if #candidates == 0 or slots <= 0 then
		return false, "nothing"
	end

	local luckCap = tonumber(CompanionsConfig.petLuck and CompanionsConfig.petLuck.maxPercent) or 0
	local luckLeft = if luckCap > 0 then luckCap else math.huge
	local chosen: { string } = {}
	local taken: { [number]: boolean } = {}
	for _ = 1, math.min(slots, #candidates) do
		local bestIndex: number? = nil
		local bestScore = -math.huge
		for index, c in candidates do
			if taken[index] then
				continue
			end
			local score = 0
			if maxCoins > 0 then
				score += wCoins * c.coins / maxCoins
			end
			if maxLuck > 0 then
				score += wLuck * math.min(c.luck, luckLeft) / maxLuck
			end
			local better = score > bestScore + 1e-9
			if not better and bestIndex ~= nil and math.abs(score - bestScore) <= 1e-9 then
				local b = candidates[bestIndex]
				better = (c.equipped and not b.equipped) or (c.equipped == b.equipped and c.uid < b.uid)
			end
			if bestIndex == nil or better then
				bestIndex = index
				bestScore = score
			end
		end
		if bestIndex == nil then
			break
		end
		taken[bestIndex] = true
		local pick = candidates[bestIndex]
		table.insert(chosen, pick.uid)
		luckLeft = math.max(luckLeft - pick.luck, 0)
	end

	-- Schon dieselbe Auswahl? (Reihenfolge egal)
	if #chosen == #profile.companions then
		local same = true
		for _, uid in chosen do
			if not equipped[uid] then
				same = false
				break
			end
		end
		if same then
			return true, "same"
		end
	end
	return applyList(player, chosen)
end

--[[
	10.12.2026 (Wunsch des Nutzers): Pets = Kampf-Team (Companions.petsFromTeam). Die Pet-Liste folgt profile.team
	(Reihenfolge des Teams, ohne Dinos im Handel, höchstens companionSlots). Alles andere (Einkommen, Glück,
	Offline, Replikation an die Clients) bleibt unverändert und liest weiter profile.companions.
	Aufruf nach Laden des Profils und bei ProfileChanged "team", "dinos", "trade". Wartet nie.
]]
local function petsFromTeam(): boolean
	return CompanionsConfig.petsFromTeam == true
end

local function syncFromTeam(player: Player)
	if not petsFromTeam() then
		return
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return
	end
	local list: { string } = {}
	for _, uid in profile.team or {} do
		local dino = profile.dinos[uid]
		if dino ~= nil and dino.tradeId == nil and #list < profile.companionSlots and table.find(list, uid) == nil then
			table.insert(list, uid)
		end
	end
	if table.concat(list, ",") == table.concat(profile.companions, ",") then
		return
	end
	local ok, code = ProfileData.setCompanions(player, list)
	if not ok then
		warn("[CompanionService] Pets aus dem Team nicht übernommen: " .. tostring(code))
	end
end

--- Gemeinsamer Rahmen für alle Anfragen vom Client: Tempolimit, Fehlerschutz, Antworttext.
local function handle(player: Player, key: string, action: () -> (boolean, string?)): (boolean, string?, string?)
	if not Net.rateLimit(player, "Companion." .. key, CompanionsConfig.requestsPerSecond) then
		return false, "rateLimited", ERROR_TEXT.rateLimited
	end
	if petsFromTeam() then
		return false, "teamOnly", ERROR_TEXT.teamOnly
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
	local ok, balance, err, credited = pcall(addCoins, player, amount, reason)
	if not ok or err ~= nil or type(balance) ~= "number" then
		if not ok then
			warn("[CompanionService] Data.addCoins fehlgeschlagen: " .. tostring(balance))
		end
		return 0, nil
	end
	return credited or amount, balance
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
	local whole = math.floor(amount + 1e-9)
	st.carry = math.max(amount - whole, 0)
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
		return if rest == 0 then `{hours} h` else `{hours} h {rest} min`
	end
	return `{minutes} min`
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

	-- Welle E 08.12.2026: "Beste ausrüsten" (Server wählt, Antwort (ok, Code, Text)). Erfolg: Code "done"
	-- (Companions.texts.equipBestDone) oder "same" (equipBestSame, nichts geändert).
	local equipBestFn = Net.func(SYSTEM, "EquipBest")
	equipBestFn.OnServerInvoke = function(player: Player, mode: any)
		local resultCode: string? = nil
		local ok, code, text = handle(player, "EquipBest", function()
			local success, result = equipBest(player, mode)
			resultCode = result
			return success, result
		end)
		if ok then
			local bestTexts = CompanionsConfig.texts or {}
			if resultCode == "same" then
				return true, "same", bestTexts.equipBestSame
			end
			return true, "done", bestTexts.equipBestDone
		end
		return ok, code, text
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
		syncFromTeam(player)
		publish(player)
		refreshSlots(player)
		publish(player)
	end)

	-- Pets, Dinos (Level, Verkauf, Handel) oder Plätze haben sich geändert.
	ProfileData.ProfileChanged:Connect(function(player: Player, what: string)
		-- Pets = Kampf-Team (10.12.2026): Team, Verkauf, Handel ändern die Pet-Liste (feuert dann "companions")
		if what == "team" or what == "dinos" or what == "trade" then
			syncFromTeam(player)
		end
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
				syncFromTeam(player)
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
