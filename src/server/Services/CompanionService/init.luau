--!strict
--[[
	CompanionService – Begleiter ausrüsten/ablegen, Slots, Begleiter-Glück (Agent 21).

	Begleiter laufen dem Spieler in der Lobby nach (Darstellung: Client, CompanionController)
	und geben passiv Glück. Sie kämpfen nicht mit. Beschreibung: docs/systeme/Companions.md.

	Verträge (docs/SCHNITTSTELLEN.md):
	    CompanionService.getLuckBonus(player): number   -- für DrawService (additiv zum Glück)
	    CompanionService.getSlots(player): number       -- für die UI

	Der Spielstand liegt in profile.companions (uids) und profile.companionSlots (Data-Dienst).
	Dieser Dienst ändert beides NUR über Data.setCompanions / Data.setCompanionSlots.

	Slots: 3 gratis, mit Gamepass 5/10/20 (Config.Companions.tiers). profile.companionSlots wird
	nur ERHÖHT (nie automatisch gesenkt): so kann ein Fehler bei der Gamepass-Abfrage keine
	Begleiter ablegen. Der Client kann Slots nicht beeinflussen; die Obergrenze erzwingt Data.

	Replikation an alle Clients (ohne Modelle):
	    Player-Attribut "Companions" = "DinoId,Variante,Level[,F];DinoId,Variante,Level[,F];..." (F = fossilisiert)
	    (keine uids). Der Client baut daraus die Modelle selbst.

	Remotes (System "Companion"): siehe docs/systeme/Companions.md.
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

local CompanionsConfig = Config.Companions
local LuckConfig = Config.Luck

---------------------------------------------------------------------------
-- Konstanten
---------------------------------------------------------------------------

local SYSTEM = "Companion"
local ATTRIBUTE = "Companions"
local MAX_UID_LENGTH = 64
local HARD_MAX_SLOTS = 20

--- Texte für den Spieler (Deutsch), nach Fehlercode.
local ERROR_TEXT: { [string]: string } = {
	invalidArgument = "Ungültige Anfrage.",
	notLoaded = "Dein Spielstand ist noch nicht geladen.",
	notOwned = "Dieser Dino gehört dir nicht.",
	inTrade = "Dieser Dino ist gerade im Handel.",
	tooMany = "Alle Begleiter-Plätze sind belegt.",
	noFreeSlot = "Alle Begleiter-Plätze sind belegt.",
	duplicate = "Ein Dino kann nur einmal Begleiter sein.",
	rateLimited = "Bitte warte kurz.",
	error = "Das hat nicht geklappt. Versuche es nochmal.",
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local CompanionService = {}

local stateRemote: RemoteEvent? = nil
--- Letzter an den Besitzer gesendeter Zustand (Text), um doppelte Sendungen zu sparen.
local lastSignature: { [Player]: string } = {}

local monetizationCache: any = nil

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
		warn("[CompanionService] Keine Seltenheit für " .. tostring(dinoId) .. " – Begleiter-Glück 0")
	end
	return nil
end

--- Begleiter-Glück eines Dinos (Seltenheit × Varianten-Faktor).
local function luckOf(dino: any): number
	return CompanionsConfig.getLuckFor(LuckConfig.companionLuck, rarityOf(dino.dinoId), dino.variant)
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

--- Slots nach Gamepass-Besitz (3, 5, 10 oder 20). Kann warten. Fehlt der Dienst: Standard.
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
	return CompanionsConfig.getMaxSlots(owned)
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

local function buildState(profile: any): { [string]: any }
	local uids: { string } = {}
	local count = math.min(#profile.companions, profile.companionSlots)
	local luck = 0
	for i = 1, count do
		local uid = profile.companions[i]
		local dino = profile.dinos[uid]
		if dino ~= nil then
			uids[#uids + 1] = uid
			luck += luckOf(dino)
		end
	end
	return {
		slots = profile.companionSlots,
		maxSlots = HARD_MAX_SLOTS,
		uids = uids,
		luckBonus = math.min(luck, CompanionsConfig.maxLuckBonus),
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
	local state = buildState(profile)
	local signature = table.concat(state.uids, ",") .. "|" .. tostring(state.slots) .. "|" .. text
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

--- Summe des Begleiter-Glücks (additiv zum Basisglück; Faktoren wie Serie, Gamepass,
--- Trank und Event multipliziert DrawService danach). 0 ohne Profil.
function CompanionService.getLuckBonus(player: Player): number
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return 0
	end
	local total = 0
	local count = math.min(#profile.companions, profile.companionSlots)
	for i = 1, count do
		local dino = profile.dinos[profile.companions[i]]
		if dino ~= nil then
			total += luckOf(dino)
		end
	end
	return math.min(total, CompanionsConfig.maxLuckBonus)
end

--- Aktuelle Slot-Zahl (3 gratis, oder 5/10/20 nach Gamepass). Wartet nicht.
function CompanionService.getSlots(player: Player): number
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return CompanionsConfig.freeSlots
	end
	return profile.companionSlots
end

--- uids der ausgerüsteten Begleiter (Kopie, nur eigene). Für andere Dienste/UI.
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

local function setAll(player: Player, uids: any): (boolean, string?)
	if type(uids) ~= "table" or #uids > HARD_MAX_SLOTS then
		return false, "invalidArgument"
	end
	local list: { string } = {}
	for i = 1, #uids do
		local uid = uids[i]
		if type(uid) ~= "string" or #uid == 0 or #uid > MAX_UID_LENGTH then
			return false, "invalidArgument"
		end
		list[i] = uid
	end
	-- Schlüssel ausserhalb 1..n (z.B. Wörterbuch-Teile) sind nicht erlaubt.
	local keyCount = 0
	for _ in uids do
		keyCount += 1
	end
	if keyCount ~= #list then
		return false, "invalidArgument"
	end
	local profile = ProfileData.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	if #list > profile.companionSlots then
		refreshSlots(player)
		if ProfileData.getProfile(player) == nil then
			return false, "notLoaded"
		end
	end
	-- Data prüft Besitz, Handel, Doppelte und die Slot-Obergrenze in einem Schritt.
	return applyList(player, list)
end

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
-- Dienst
---------------------------------------------------------------------------

function CompanionService:Init()
	stateRemote = Net.event(SYSTEM, "State")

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

	local setAllFn = Net.func(SYSTEM, "SetAll")
	setAllFn.OnServerInvoke = function(player: Player, uids: any)
		return handle(player, "SetAll", function()
			return setAll(player, uids)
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
		return buildState(profile)
	end

	-- Profil geladen: Begleiter an alle melden, dann Slots nach Gamepass prüfen.
	ProfileData.ProfileLoaded:Connect(function(player: Player)
		publish(player)
		refreshSlots(player)
		publish(player)
	end)

	-- Begleiter, Dinos (Level, Verkauf, Handel) oder Slots haben sich geändert.
	ProfileData.ProfileChanged:Connect(function(player: Player, what: string)
		if what == "companions" or what == "dinos" or what == "trade" or what == "update" then
			publish(player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastSignature[player] = nil
	end)
end

function CompanionService:Start()
	-- Spieler, deren Profil schon geladen ist, bevor wir bereit waren.
	for _, player in Players:GetPlayers() do
		if ProfileData.isLoaded(player) then
			task.spawn(function()
				publish(player)
				refreshSlots(player)
				publish(player)
			end)
		end
	end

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
