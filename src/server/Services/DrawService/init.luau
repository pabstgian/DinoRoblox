--!strict
--[[
	DrawService (Agent 15; Neubau "Eier statt Packs" 09.12.2026) – Eier kaufen und öffnen, Glück, Auto Open,
	Chancen-Anzeige, Server-Ansagen.

	Der SERVER entscheidet alles: Preis, Freischaltung, Kauf-Abstand, Seltenheit, Dino, Variante, Glück.
	Der Client schickt nur Wünsche ("kaufe Ei Kreide_3") und zeigt Ergebnisse an.

	Eier statt Packs 09.12.2026 (Entscheide des Nutzers, Brief "Eier-Spiellogik"):
	- Die 10 Packs und das Gratis-Ziehen am Portal sind entfallen. Es gibt 28 Eier (Config/Eggs.luau, Quelle der
	  Wahrheit; Adapter und Chancen-Formel in Config/Packs.luau). 1 Ei = 1 Dino. Alle Eier kosten (Münzen oder
	  Fossilien). Draw.RequestDraw bleibt als Remote bestehen, lehnt aber immer ab (Code "noFreeDraw").
	- Kauf Draw.BuyPack(eggId, count?): count 1 oder 3 (Triple Open, nur mit Gamepass), Preis × count mit
	  Trait-Rabatt, Platz für ALLE Eier, Kauf-Abstand Packs.purchaseCooldown (Fast Open kürzer). Unteilbar über
	  Data.exchange (spendCoins bzw. spend).
	- Freischaltung je Durchgang: Eggs.isUnlockedIn(profile.ageProgress, eggId) (Profilfeld von AgeService/Agent C;
	  fehlt es, ist nur Trias_1 offen). Geprüft vor dem Warten UND im unteilbaren Teil (Rebirth dazwischen).
	- Auto Open = Auto-Kauf DIESES Eis (Draw.SetAutoOpen(true, eggId)); mit Triple Open 3 auf einmal (weniger, wenn
	  Geld oder Platz nur für 1–2 reichen). Stoppt mit Hinweis bei Geldmangel, vollem Inventar, gesperrtem Ei.
	- Jedes geöffnete Ei zählt als Glücks-Zug (Data.addLuckDraws +1 je Ei, Luck.luckPerDraw) und stats.packsOpened
	  +1 je Ei (Bestenliste); stats.totalDraws zählt die Dinos. Geschenkte Eier (grantPack) zählen genauso.
	- Würfeln (Packs.eggOdds, gleiche Formel wie die Anzeige): Seltenheit mit Glück × egg.luckMultiplier, Deckel ×
	  egg.capMultiplier, nur ziehbare Seltenheiten (Uncommon nie, Secret nur im Spezial-Ei), Rebirth-Traits; fehlt
	  die Seltenheit im Ei: nächste darunter, sonst darüber. Dino gleich verteilt aus dem Pool dieser Seltenheit.
	  Variante: eigener Wurf, feste Chancen × Rebirth-Traits × egg.variantMultipliers (Spezial-Ei), KEIN Glück.
	  Zufall: Random.new() auf dem Server.
	- Pools je Ei zur Laufzeit aus Eggs.list (Seltenheit der Art aus Shared.Data, GameData.getRarity), gefiltert
	  nach Config/Limited.luau (Zeiträume, Zusatz-Eier `eggs`).
	Die Etappen-/Portal-Zieh-Logik (Worlds-Etappen, resolvePortal, Portal-Pools, Stufen-Pools) ist entfernt.

	Ablauf eines Kaufs (performEggOpen):
	  1. Eingaben prüfen (Ei, Profil geladen, Ei offen).
	  2. Gamepässe und Begleiter-Glück holen (darf warten).
	  3. AB HIER OHNE WARTEN (unteilbar): Ei offen, Kauf-Abstand, Preis, freie Plätze, Glück, Würfeln,
	     Data.exchange, Kauf-Abstand weiterschalten, Zähler. Zwei Anfragen können sich nicht überholen.
	  4. Ergebnis an den Client (Draw.Result), Ansage, bei Episch und seltener bzw. nach Ausgaben sofort speichern.

	Öffentliche Funktionen (Vertrag docs/SCHNITTSTELLEN.md, docs/systeme/Draw.md):
	  DrawService.getTotalLuck(player): number
	  DrawService.getLuckBreakdown(player): { ... }
	  DrawService.getLuckInputs(player)             Eingaben für Luck.compute (MonetizationService), kann warten
	  DrawService.getOdds(player, eggId)            EggView eines Eis (wie Remote GetOdds), kann warten
	  DrawService.getPacks(player)                  Eier-Liste (wie Remote GetPacks), kann warten
	  DrawService.grantPack(player, packId, portalId?, count?)  Gratis-Ei(er) (Saison-Pass), wartet evtl. kurz.
	                                                packId = Ei-Id oder alte Pack-ID (SmallPack/BigPack/MegaPack ->
	                                                Eggs.fromLegacyPack; portalId = Zeitalter, falls offen)
	  DrawService.isEggUnlocked(player, eggId)      Ei in diesem Durchgang offen? Wartet nie.
	  DrawService.isPortalUnlocked(player, id)      Ei-Id oder Zeitalter offen? (alter Name, wartet nie)
	  DrawService.isDrawing(player)                 Kauf/Auto Open läuft gerade (RebirthService sperrt dann)
	  DrawService.refreshPlayer(player)             Glück + Zieh-Zustand neu schicken
	  DrawService.setEventActive(eventId, active)   Event-Glück an/aus (Luck.eventMultipliers)
	  DrawService.stopAutoOpen(player), DrawService.isAutoOpenRunning(player)
	  DrawService.getDinoName(dinoId)
	Glück (unverändert seit Shop-Ausbau 08.12.2026): Faktoren multiplikativ (Luck.compute, Luck.stacking.order),
	Gratis-Zeit-Boosts (PlaytimeService) wirken wie die Gamepässe "Luck2x"/"FastOpen"/"AutoOpen" (hasPassOrBoost).

	Remotes und Felder: docs/systeme/Draw.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigModule = Shared:WaitForChild("Config")
local Config: any = require(ConfigModule :: ModuleScript)
-- Eier statt Packs 09.12.2026: Eier (Quelle der Wahrheit) und Adapter mit der Chancen-Formel
local Eggs: any = require(ConfigModule:WaitForChild("Eggs") :: ModuleScript)
local Packs: any = require(ConfigModule:WaitForChild("Packs") :: ModuleScript)
-- Zeitlich limitierte Dinos (Haken, Fehler-Runde B 07.12.2026). Liste ist leer = keine Wirkung.
local Limited: any = require(ConfigModule:WaitForChild("Limited") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Traits (Seltenheit/Varianten relativ, Ei-Rabatt), direkt laden.
local Traits: any = require(ConfigModule:WaitForChild("Traits") :: ModuleScript)
-- fast-paced 07.12.2026: Zeit-Boosts aus den Spielzeit-Belohnungen (Config/PlaytimeRewards.luau, Trank-Eintrag
-- boostPotionPrefix .. Gamepass-Schlüssel). Fehlt die Datei, gibt es keine Boosts.
local PlaytimeRewards: any = nil
do
	local playtimeModule = ConfigModule:FindFirstChild("PlaytimeRewards")
	if playtimeModule ~= nil and playtimeModule:IsA("ModuleScript") then
		local ok, loaded = pcall(require, playtimeModule :: ModuleScript)
		if ok and type(loaded) == "table" then
			PlaytimeRewards = loaded
		end
	end
end
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
-- Spielstand-Dienst. Startet sich beim ersten require selbst (BOSS_NOTIZEN: früh laden).
local PlayerData: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local Announcer = require(script:WaitForChild("Announcer") :: ModuleScript)

local Luck = Config.Luck
local MonetizationConfig = Config.Monetization -- Shop-Ausbau 08.12.2026: Texte der aktiven Boosts
local Rarities = Config.Rarities
local Variants = Config.Variants
local Draw = Config.Draw
local Dinos = Config.Dinos
local Hybrids = Config.Hybrids

local SYSTEM = "Draw"

local DrawService = {}

---------------------------------------------------------------------------
-- Zustand (nur im Arbeitsspeicher des Servers)
---------------------------------------------------------------------------

type PlayerState = {
	--- os.clock()-Zeit, ab der der nächste Ei-Kauf erlaubt ist (minus Packs.cooldownToleranceSeconds).
	nextPackAt: number,
	autoEnabled: boolean,
	--- Eier statt Packs 09.12.2026: Ei, das Auto Open kauft.
	autoEgg: string?,
	--- Wird bei jedem Start/Stopp von Auto Open erhöht; alte Schleifen beenden sich daran.
	autoToken: number,
	lastLuckSignature: string?,
	luckSending: boolean,
	--- fast-paced 07.12.2026: zuletzt geschickter Boost-Zustand (State-Nachricht), Ablauf erkennen.
	lastBoostSignature: string?,
	--- Rebirth 07.12.2026: os.clock() des letzten Kaufs (DrawService.isDrawing).
	lastDrawActivity: number,
}

local states: { [Player]: PlayerState } = {}
local passCache: { [Player]: { [string]: { value: boolean, at: number } } } = {}
local activeEvents: { [string]: boolean } = {}
--- Eier statt Packs 09.12.2026: eggPools[eggId][rarityId] = { dinoId, ... } (nach Limited gefiltert).
local eggPools: { [string]: { [string]: { string } } } = {}
--- Arten je Ei in Ei-Reihenfolge (langweilig -> krass, dann limitierte Zusatz-Arten), für die Anzeige.
local eggPoolOrder: { [string]: { string } } = {}
local remotes: { [string]: any } = {}

local rng = Random.new()

local function nextNumber(): number
	return rng:NextNumber()
end

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local finite: (any, number) -> number = Luck.finite

local function fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

--- Anderen Dienst verzögert laden (Vertrag: nie oben in der Datei). nil, wenn er fehlt oder kaputt ist.
local function getService(name: string): any
	local parent = script.Parent
	if parent == nil then
		return nil
	end
	local instance = parent:FindFirstChild(name)
	if instance == nil or not instance:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, instance)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local function isPresent(player: Player): boolean
	return states[player] ~= nil and player.Parent == Players
end

--- Anzeigename eines Dinos oder Hybriden.
function DrawService.getDinoName(dinoId: string): string
	local def = Dinos.get(dinoId)
	if def then
		return def.displayName
	end
	local hybrid = Hybrids.get(dinoId)
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

--- Zeitalter einer Art für die Anzeige (Kartenrücken): Heim-Ei (Eggs.ageOf), sonst Config/Dinos portal.
--- nil für Unbekannte und Hybride.
local function cardWorld(dinoId: string): string?
	local age = Eggs.ageOf(dinoId)
	if age ~= nil then
		return age
	end
	local def = Dinos.get(dinoId)
	return if def then def.portal else nil
end

local function notify(player: Player, code: string, values: { [string]: any }?)
	if remotes.Notice == nil or player.Parent ~= Players then
		return
	end
	local template = Draw.messages[code] or Draw.messages.failed
	remotes.Notice:FireClient(player, {
		code = code,
		message = fill(template, values),
		values = values,
	})
end

--- Kopie einer Tabelle mit allen Untertabellen (Remote-Antworten: keine geteilten Verweise).
local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = deepCopy(item)
	end
	return result
end

---------------------------------------------------------------------------
-- Freischaltung (Eier statt Packs 09.12.2026: Trainer/Boss je Zeitalter, profile.ageProgress)
---------------------------------------------------------------------------

--- So lange nach einem Kauf gilt der Spieler als "zieht gerade" (Rebirth wird abgelehnt).
local DRAW_BUSY_SECONDS = 2

--- Fortschritt des Durchgangs aus dem Profil (Agent C, profile.ageProgress). nil = fehlt (nur Trias_1 offen).
local function progressOf(profile: any): { [string]: number }?
	if type(profile) ~= "table" then
		return nil
	end
	local progress = profile.ageProgress
	return if type(progress) == "table" then progress else nil
end

--- true, wenn das Ei für diesen Spieler in diesem Durchgang offen ist. Wartet nie. Ohne Profil: false.
function DrawService.isEggUnlocked(player: Player, eggId: string): boolean
	local profile = PlayerData.getProfile(player)
	if profile == nil or type(eggId) ~= "string" then
		return false
	end
	return Eggs.isUnlockedIn(progressOf(profile), eggId)
end

--- Alter Name (Rebirth/Welten 07.12.2026), bleibt für andere Dienste: Ei-Id -> Ei offen?, Zeitalter-Id ->
--- Zeitalter offen? Sonst false. Wartet nie.
function DrawService.isPortalUnlocked(player: Player, portalId: string): boolean
	if type(portalId) ~= "string" then
		return false
	end
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return false
	end
	local progress = progressOf(profile)
	if Eggs.get(portalId) ~= nil then
		return Eggs.isUnlockedIn(progress, portalId)
	end
	if Eggs.ageIndex(portalId) ~= nil then
		return Eggs.isAgeOpen(progress, portalId)
	end
	return false
end

--- Werte für die Meldung "eggLocked" ({egg}, {hint}).
local function lockedValues(player: Player?, egg: any): { [string]: any }
	local profile = if player then PlayerData.getProfile(player) else nil
	return {
		egg = egg.displayName,
		eggId = egg.id,
		age = egg.age,
		unlockStep = egg.unlockStep,
		hint = Packs.lockedText(egg.id, progressOf(profile)) or "",
	}
end

--- 13.12.2026 (Wunsch des Nutzers): Eier eines Zeitalters öffnet man nur, wenn man in diesem Zeitalter ist
--- (Spieler-Attribut "Age", setzt MapService/Travel). Ohne Attribut (Karte läuft nicht): keine Sperre.
--- 13.12.2026 (später): Eier früherer Zeitalter gehen auch ("im nächsten Zeitalter die Eier vom letzten auch
--- öffnen können, die vom nächsten nicht"). Gesperrt sind nur Eier eines späteren Zeitalters.
local function inEggAge(player: Player, egg: any): boolean
	local current = player:GetAttribute("Age")
	if type(current) ~= "string" then
		return true
	end
	if current == egg.age then
		return true
	end
	local currentIndex = Eggs.ageIndex(current)
	local eggIndex = Eggs.ageIndex(egg.age)
	if currentIndex == nil or eggIndex == nil then
		return true
	end
	return eggIndex <= currentIndex
end

local function markDrawActivity(player: Player)
	local state = states[player]
	if state then
		state.lastDrawActivity = os.clock()
	end
end

--- true, solange ein Kauf oder Auto Open läuft (für RebirthService). Wartet nie.
function DrawService.isDrawing(player: Player): boolean
	local state = states[player]
	if state == nil then
		return false
	end
	return state.autoEnabled or (os.clock() - state.lastDrawActivity) < DRAW_BUSY_SECONDS
end

---------------------------------------------------------------------------
-- Pools je Ei und Seltenheit (Eier statt Packs 09.12.2026)
---------------------------------------------------------------------------

local limitedSignature = ""

--- Zusatz-Eier eines limitierten Dinos (Limited.extraEggs, nur im Zeitraum). Fehlt die Funktion: keine.
local function limitedExtraEggs(dinoId: string, now: number): { string }
	if type(Limited.extraEggs) ~= "function" then
		return {}
	end
	local ok, result = pcall(Limited.extraEggs, dinoId, now)
	return if ok and type(result) == "table" then result else {}
end

--[[
	Baut die Pools aller Eier zur Laufzeit aus Eggs.list (nichts hart kodiert). Seltenheit der Art aus Shared.Data
	(GameData.getRarity). Nicht ziehbare Seltenheiten (Uncommon) und Secret ausserhalb des Spezial-Eis kommen nicht
	in den Pool (Warnung). Zeitlich limitierte Dinos (Config/Limited.luau) nur, solange ihr Zeitraum läuft
	(Serverzeit os.time(), UTC); Zusatz-Eier `eggs` legen sie im Zeitraum zusätzlich in diese Eier.
]]
local function buildPools()
	local now = os.time()
	limitedSignature = Limited.signature(now)
	table.clear(eggPools)
	table.clear(eggPoolOrder)

	local extraByEgg: { [string]: { string } } = {}
	for dinoId in Limited.dinos do
		for _, eggId in limitedExtraEggs(dinoId, now) do
			if type(eggId) == "string" and Eggs.get(eggId) ~= nil then
				local list = extraByEgg[eggId]
				if list == nil then
					list = {}
					extraByEgg[eggId] = list
				end
				table.insert(list, dinoId)
			end
		end
	end

	for _, egg in Eggs.list do
		local byRarity: { [string]: { string } } = {}
		for _, rarityId in Rarities.ids do
			byRarity[rarityId] = {}
		end
		local order: { string } = {}
		local seen: { [string]: boolean } = {}

		local function add(id: string)
			if seen[id] then
				return
			end
			seen[id] = true
			local rarity = GameData.getRarity(id)
			if rarity == nil or byRarity[rarity] == nil then
				warn(`[DrawService] Dino '{id}' (Ei {egg.id}) hat keine gültige Seltenheit – nicht im Pool.`)
				return
			end
			local planned = Eggs.rarityPlan[id]
			if planned ~= nil and planned ~= rarity then
				warn(`[DrawService] Dino '{id}' (Ei {egg.id}): Seltenheit {rarity} weicht von Eggs.rarityPlan ({planned}) ab.`)
			end
			if not Packs.isRarityAllowed(rarity, egg) then
				warn(`[DrawService] Dino '{id}' (Ei {egg.id}): Seltenheit {rarity} ist in diesem Ei nicht ziehbar – nicht im Pool.`)
				return
			end
			table.insert(byRarity[rarity], id)
			table.insert(order, id)
		end

		for _, id in egg.pool do
			if Limited.isAvailable(id, now) then
				add(id)
			end
		end
		for _, id in extraByEgg[egg.id] or {} do
			add(id)
		end

		for _, list in byRarity do
			table.sort(list)
		end
		if #order == 0 then
			warn(`[DrawService] Ei {egg.id} hat gerade keine ziehbaren Dinos – Kauf nicht möglich.`)
		else
			eggPools[egg.id] = byRarity
			eggPoolOrder[egg.id] = order
		end
	end
end

---------------------------------------------------------------------------
-- Gamepässe, Begleiter, Trank
---------------------------------------------------------------------------

--- Münzen-Wirtschaft 08.12.2026: dauerhaft freigeschaltete Wirkung ohne Gamepass-Besitz (profile.unlocks, z. B.
--- "AutoOpen" nach 60 Min. Spielzeit über alle Tage, PlaytimeService). Wird nicht zwischengespeichert. Wartet nie.
local function hasUnlock(player: Player, key: string): boolean
	if type(PlayerData.hasUnlock) ~= "function" then
		return false
	end
	local ok, result = pcall(PlayerData.hasUnlock, player, key)
	return ok and result == true
end

--- Besitzt der Spieler den Gamepass? Fragt MonetizationService (Agent 20), Standard false.
--- Kann warten (Roblox-Abfrage). Ergebnis wird Draw.passCacheSeconds zwischengespeichert.
--- Münzen-Wirtschaft 08.12.2026: "AutoOpen" gilt auch mit der Freischaltung aus der Spielzeit (kein Besitz).
--- STUDIO-TEST: mit `unlocks.AutoOpen` ohne Gamepass Auto-Ziehen starten; Shop darf den Pass nicht mehr verlangen.
local function ownsPass(player: Player, key: string): boolean
	if key == "AutoOpen" and hasUnlock(player, "AutoOpen") then
		return true
	end
	-- Welle E 08.12.2026: Gratis-Zeit-Boost "Boost_AutoOpen" (Spielzeit 30 Min.) wirkt wie der Pass. Direkt aus dem
	-- Spielstand gelesen (nicht über den 30-s-Cache), damit der Ablauf sofort greift (autoLoop stoppt dann).
	-- STUDIO-TEST: Spielzeit-Belohnung 30 Min. holen, Auto Open starten, nach Ablauf stoppt es mit autoStoppedPass.
	-- Welle F 09.12.2026: "TripleOpen" wirkt als Zeit-Boost genauso (Spielzeit-Belohnung 30 Min.)
	if (key == "AutoOpen" or key == "TripleOpen") and PlaytimeRewards and type(PlaytimeRewards.boostPotionPrefix) == "string" then
		local okExpiry, expiry = pcall(PlayerData.getPotionExpiry, player, PlaytimeRewards.boostPotionPrefix .. key)
		if okExpiry and finite(expiry, 0) > os.time() then
			return true
		end
	end
	local byPlayer = passCache[player]
	local entry = byPlayer and byPlayer[key]
	if entry and os.clock() - entry.at < Draw.passCacheSeconds then
		return entry.value
	end

	local value = false
	local cacheable = true
	local service = getService("MonetizationService")
	if service and type(service.ownsPass) == "function" then
		-- Shop-Ausbau 08.12.2026: hasPassEffect (neue Pässe wirken nur bei bestätigtem Besitz, Sicherheit S1)
		local check = if type(service.hasPassEffect) == "function" then service.hasPassEffect else service.ownsPass
		local ok, result = pcall(check, player, key)
		value = ok and result == true
		-- Vor dem Ende der Besitz-Abfrage beim Beitritt meldet MonetizationService false:
		-- dieses false nicht zwischenspeichern, sonst fehlt der Gamepass bis zu 30 s.
		if not value and type(service.isOwnershipLoaded) == "function" then
			local okLoaded, loaded = pcall(service.isOwnershipLoaded, player)
			cacheable = okLoaded and loaded == true
		end
	end

	-- nur speichern, solange der Spieler da ist (sonst Speicherleck nach PlayerRemoving)
	if cacheable and states[player] ~= nil and player.Parent == Players then
		byPlayer = passCache[player]
		if byPlayer == nil then
			byPlayer = {}
			passCache[player] = byPlayer
		end
		byPlayer[key] = { value = value, at = os.clock() }
	end
	return value
end

--- fast-paced 07.12.2026: Ablaufzeit des Gratis-Zeit-Boosts für den Gamepass `key` (Spielzeit-Belohnung,
--- Trank-Eintrag PlaytimeRewards.boostPotionPrefix .. key, nur PlaytimeRewards.allowedBoostPasses).
--- Server-Unixzeit, 0 = keiner. Liest den Spielstand direkt, NICHT über den 30-s-Pass-Cache. Wartet nie.
local function getBoostExpiry(player: Player, key: string): number
	local config = PlaytimeRewards
	if config == nil or type(config.boostPotionPrefix) ~= "string" or type(config.allowedBoostPasses) ~= "table" then
		return 0
	end
	if table.find(config.allowedBoostPasses, key) == nil then
		return 0
	end
	local ok, value = pcall(PlayerData.getPotionExpiry, player, config.boostPotionPrefix .. key)
	if not ok then
		return 0
	end
	return finite(value, 0)
end

--- fast-paced 07.12.2026: true, solange der Zeit-Boost für den Gamepass `key` wirkt (kein echter Besitz).
local function isBoostActive(player: Player, key: string): boolean
	return getBoostExpiry(player, key) > os.time()
end

--- fast-paced 07.12.2026: Gamepass ODER aktiver Zeit-Boost. Der Boost wirkt wie der Gamepass und stapelt
--- nicht mit ihm (wer den Pass hat, bekommt nichts extra). Kann warten (Gamepass-Abfrage).
local function hasPassOrBoost(player: Player, key: string): boolean
	if isBoostActive(player, key) then
		return true
	end
	return ownsPass(player, key)
end

--- Shop-Ausbau 08.12.2026: Glück-Gamepässe mit Wirkung ({ Luck2x = true, Luck3x = true }). Der Gratis-Boost
--- zählt hier NICHT (eigener Faktor playtimeBoost). Kann warten (Gamepass-Abfrage, 30-s-Cache).
local function getLuckPasses(player: Player): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for key in Luck.gamepassMultipliers do
		if ownsPass(player, key) then
			owned[key] = true
		end
	end
	return owned
end

--- fast-paced 07.12.2026: Kennung des Boost-Zustands für die State-Nachricht (Beginn/Ablauf erkennen).
local function boostSignature(player: Player): string
	-- Welle E 08.12.2026: AutoOpen-Boost dazu (Spielzeit-Belohnung 30 Min.)
	return `{getBoostExpiry(player, "FastOpen")}|{getBoostExpiry(player, "Luck2x")}|{getBoostExpiry(player, "AutoOpen")}|{isBoostActive(player, "FastOpen")}|{isBoostActive(player, "Luck2x")}|{isBoostActive(player, "AutoOpen")}|{getBoostExpiry(player, "TripleOpen")}|{isBoostActive(player, "TripleOpen")}`
end

--- Begleiter-Glück (CompanionService, Agent 21). Standard 0. Kann warten.
local function getCompanionLuck(player: Player): number
	local service = getService("CompanionService")
	if service and type(service.getLuckBonus) == "function" then
		local ok, result = pcall(service.getLuckBonus, player)
		if ok then
			return math.clamp(finite(result, 0), 0, Luck.maxCompanionLuck)
		end
	end
	return 0
end

--- Welle E 08.12.2026: Pet-Glück in Prozent (CompanionService.getPetLuckPercent, dort schon mit
--- Companions.petLuck.maxPercent gedeckelt; Luck.compute deckelt den Faktor zusätzlich mit caps.pets). Standard 0.
--- Wartet nie (CompanionService liest nur das Profil).
local function getPetLuckPercent(player: Player): number
	local service = getService("CompanionService")
	if service and type(service.getPetLuckPercent) == "function" then
		local ok, result = pcall(service.getPetLuckPercent, player)
		if ok then
			return math.max(finite(result, 0), 0)
		end
	end
	return 0
end

--- Shop-Ausbau 08.12.2026: Ablaufzeiten aller Glück-Tränke (Stufen ×2/×5/×10, alte Ersatz-IDs, Max-Glück).
--- { [potionId] = Server-Unixzeit }. Wartet nie.
local function getPotionExpiries(player: Player): { [string]: number }
	local expiries: { [string]: number } = {}
	for _, potionId in Luck.getLuckPotionIds() do
		local ok, value = pcall(PlayerData.getPotionExpiry, player, potionId)
		expiries[potionId] = if ok then finite(value, 0) else 0
	end
	return expiries
end

--- Shop-Ausbau 08.12.2026: Server-Glück für den Spieler (MonetizationService/Boosts). Wartet nie.
--- Rückgabe: (Faktor, Quelle "serverLuck"/"afterglow"/nil, Ablaufzeit).
local function getServerLuck(player: Player): (number, string?, number)
	local service = getService("MonetizationService")
	if service and type(service.getServerLuck) == "function" then
		local ok, multiplier, source, expiresAt = pcall(service.getServerLuck, player)
		if ok and type(multiplier) == "number" then
			return math.max(finite(multiplier, 1), 1), source, finite(expiresAt, 0)
		end
	end
	return 1, nil, 0
end

local function getActiveEventIds(): { string }
	local list: { string } = {}
	for eventId, active in activeEvents do
		if active then
			table.insert(list, eventId)
		end
	end
	table.sort(list)
	return list
end

---------------------------------------------------------------------------
-- Glück
---------------------------------------------------------------------------

local function defaultBreakdown(): { [string]: any }
	local total = math.max(finite(Luck.baseLuck, 1), 1)
	return {
		loaded = false,
		base = Luck.baseLuck,
		wins = 0,
		luckWins = 0,
		luckDraws = 0, -- mega fast-paced 08.12.2026: Glücks-Züge im Durchgang
		luckPerDraw = Luck.luckPerDraw,
		earnedCap = Luck.capFor(0), -- fast-paced 07.12.2026: Deckel über capFor (Rebirth-System: Anzahl übergeben)
		luckPerWin = Luck.luckPerWin,
		companions = 0,
		pets = 1, -- Welle E 08.12.2026
		petsText = "×1",
		petLuckPercent = 0,
		additive = Luck.baseLuck,
		streak = 1,
		streakCount = 0,
		gamepass = 1,
		hasLuckPass = false,
		luckBoostActive = false, -- fast-paced 07.12.2026
		luckBoostExpiresAt = 0, -- fast-paced 07.12.2026
		potion = 1,
		potionActive = false,
		potionExpiresAt = 0,
		event = 1,
		activeEvents = {},
		total = total,
		totalText = Luck.formatLuck(total),
		-- Rebirth 07.12.2026: Anzahl, Faktor F (auf Siege und Begleiter), dauerhaftes Glück (Welten-Glück)
		rebirths = 0,
		rebirth = 1,
		rebirthText = Luck.formatMultiplier(1),
		companionsRaw = 0,
		permanent = Luck.baseLuck,
		capReached = false,
		-- Shop-Ausbau 08.12.2026
		gamepassKey = nil,
		playtimeBoost = 1,
		potionId = nil,
		maxLuck = 1,
		maxLuckActive = false,
		maxLuckExpiresAt = 0,
		server = 1,
		serverSource = nil,
		serverExpiresAt = 0,
		boostProduct = 1,
		boostCapped = false,
		earnedReal = 0,
		order = Luck.stacking.order,
		activeBoosts = {},
	}
end

--- Glück aus dem Profil und den schon geholten Werten. Wartet NIE.
--- Shop-Ausbau 08.12.2026: luckPasses = Glück-Gamepässe mit Wirkung (getLuckPasses), Faktor = höchster.
--- Gibt (Aufschlüsselung, Eingaben für Luck.compute) zurück.
local function buildBreakdown(
	player: Player,
	luckPasses: { [string]: boolean },
	companionLuck: number
): ({ [string]: any }?, { [string]: any }?)
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil, nil
	end
	local now = os.time()
	local battle = profile.battle or {}
	local luckWins = math.max(math.floor(finite(battle.luckWins, 0)), 0)
	local streakCount = math.max(math.floor(finite(battle.winStreak, 0)), 0)
	local eventIds = getActiveEventIds()
	-- Rebirth 07.12.2026: Anzahl aus profile.rebirth.count (Faktor und Deckel in Luck.compute)
	local rebirthRecord = profile.rebirth
	local rebirths = if type(rebirthRecord) == "table" then math.max(math.floor(finite(rebirthRecord.count, 0)), 0) else 0
	-- mega fast-paced 08.12.2026: Glücks-Züge im Durchgang (profile.rebirth.draws)
	local luckDraws = if type(rebirthRecord) == "table" then math.max(math.floor(finite(rebirthRecord.draws, 0)), 0) else 0

	-- Shop-Ausbau 08.12.2026: alle Faktoren einzeln (Luck.stacking.order), multipliziert in Luck.compute.
	local gamepassMultiplier = Luck.getGamepassMultiplier(luckPasses)
	local gamepassKey: string? = nil
	for key, multiplier in Luck.gamepassMultipliers do
		if luckPasses[key] and multiplier == gamepassMultiplier then
			gamepassKey = key
		end
	end
	-- fast-paced 07.12.2026: Gratis-Zeit-Boost "2× Glück" (seit Shop-Ausbau eigener Faktor)
	local luckBoostExpiresAt = getBoostExpiry(player, "Luck2x")
	local luckBoostActive = luckBoostExpiresAt > now
	local expiries = getPotionExpiries(player)
	local potionMultiplier, potionExpiresAt, potionId = Luck.getPotionTier(expiries, now)
	local maxLuckExpiresAt = expiries[Luck.maxLuck.id] or 0
	local maxLuckActive = maxLuckExpiresAt > now
	local serverMultiplier, serverSource, serverExpiresAt = getServerLuck(player)
	-- Welle E 08.12.2026: Pet-Glück (Prozent, Faktor 1 + p/100 in Luck.compute)
	local petLuckPercent = getPetLuckPercent(player)

	local inputs = {
		totalWins = luckWins,
		luckDraws = luckDraws,
		rebirths = rebirths,
		streak = streakCount,
		companionLuck = companionLuck,
		gamepassMultiplier = gamepassMultiplier,
		playtimeBoostActive = luckBoostActive,
		potionMultiplier = potionMultiplier,
		maxLuckActive = maxLuckActive,
		serverMultiplier = serverMultiplier,
		activeEventIds = eventIds,
		petLuckPercent = petLuckPercent, -- Welle E 08.12.2026
	}
	local result = Luck.compute(inputs)
	local nextTier = Luck.getNextStreakTier(streakCount)
	local potionActive = result.potion > 1

	-- Laufende Boosts mit Restzeit (HUD-Leiste), nach Ablaufzeit sortiert.
	local texts = if type(MonetizationConfig) == "table" and type(MonetizationConfig.texts) == "table"
		then MonetizationConfig.texts
		else {}
	local activeBoosts = {}
	local function addBoost(id: string, label: any, multiplier: number, expiresAt: number)
		if multiplier > 1 and expiresAt > now then
			table.insert(activeBoosts, {
				id = id,
				label = if type(label) == "string" then label else id,
				multiplier = multiplier,
				multiplierText = Luck.formatMultiplier(multiplier),
				expiresAt = expiresAt,
			})
		end
	end
	addBoost("luckBoost", texts.luckBoostLabel, result.playtimeBoost, luckBoostExpiresAt)
	addBoost("potion", texts.potionLabel, result.potion, potionExpiresAt)
	addBoost("maxLuck", texts.maxLuckLabel, result.maxLuck, maxLuckExpiresAt)
	addBoost(
		"server",
		if serverSource == "afterglow" then texts.afterglowLabel else texts.serverLuckLabel,
		result.server,
		serverExpiresAt
	)
	table.sort(activeBoosts, function(a, b)
		return a.expiresAt < b.expiresAt
	end)

	return {
		loaded = true,
		base = result.base, -- Basisglück
		wins = result.earned, -- erspieltes Glück aus Siegen UND Zügen (mit Max-Glück: Deckel)
		luckWins = luckWins, -- gezählte Glücks-Siege
		luckDraws = luckDraws, -- mega fast-paced 08.12.2026: gezählte Glücks-Züge im Durchgang
		earnedCap = result.earnedCap, -- Rebirth 07.12.2026: Deckel der aktuellen Stufe = Luck.capFor(rebirths)
		-- mega fast-paced 08.12.2026: Glück pro Sieg / pro Zug OHNE Rebirth-Faktor (F wirkt genau einmal, im Produkt)
		luckPerWin = Luck.luckPerWin,
		luckPerDraw = Luck.luckPerDraw,
		companions = result.companions, -- Begleiter-Glück (Shop-Ausbau 08.12.2026: ohne Faktor, F wirkt im Produkt)
		-- Welle E 08.12.2026: Pet-Glück als Faktor (gedeckelt mit Luck.stacking.caps.pets) und in Prozent
		pets = result.pets,
		petsText = Luck.formatMultiplier(result.pets),
		petLuckPercent = result.petLuckPercent,
		additive = result.additive, -- Grundglück: Basis + Siege + Begleiter
		streak = result.streak, -- Serien-Multiplikator
		streakCount = streakCount, -- Siege in Folge
		nextStreakWins = if nextTier then nextTier.wins else nil,
		nextStreakMultiplier = if nextTier then nextTier.multiplier else nil,
		gamepass = result.gamepass, -- Faktor des höchsten Glück-Passes (1/2/3)
		gamepassKey = gamepassKey, -- Shop-Ausbau 08.12.2026: "Luck2x"/"Luck3x"/nil
		hasLuckPass = gamepassMultiplier > 1 or luckBoostActive, -- Pass ODER Zeit-Boost (fast-paced 07.12.2026)
		luckBoostActive = luckBoostActive, -- fast-paced 07.12.2026: Gratis-Boost aktiv
		luckBoostExpiresAt = luckBoostExpiresAt, -- fast-paced 07.12.2026: Server-Unixzeit, 0 = keiner
		playtimeBoost = result.playtimeBoost, -- Shop-Ausbau 08.12.2026: Faktor des Gratis-Boosts (eigener Faktor)
		potion = result.potion, -- Faktor der höchsten aktiven Trank-Stufe
		potionActive = potionActive,
		potionExpiresAt = potionExpiresAt, -- Server-Unixzeit (dieser Stufe)
		potionId = potionId, -- Shop-Ausbau 08.12.2026
		maxLuck = result.maxLuck, -- Shop-Ausbau 08.12.2026: Faktor Max-Glück
		maxLuckActive = maxLuckActive,
		maxLuckExpiresAt = maxLuckExpiresAt,
		server = result.server, -- Shop-Ausbau 08.12.2026: Server-Glück (oder Nach dem Einschlag)
		serverSource = serverSource,
		serverExpiresAt = serverExpiresAt,
		boostProduct = result.boostProduct, -- Produkt ALLER Faktoren
		boostCapped = result.boostCapped,
		earnedReal = result.earnedReal, -- Siegglück ohne Max-Glück
		order = Luck.stacking.order,
		activeBoosts = activeBoosts,
		event = result.event, -- Event-Multiplikator (Produkt)
		activeEvents = eventIds,
		total = result.total,
		totalText = Luck.formatLuck(result.total),
		-- Rebirth 07.12.2026
		rebirths = result.rebirths, -- Anzahl Rebirths
		rebirth = result.rebirth, -- Rebirth-Faktor F (1 = keiner), Faktor im Produkt
		rebirthText = Luck.formatMultiplier(result.rebirth),
		companionsRaw = result.companionsRaw, -- Begleiter-Glück ohne Faktor (gedeckelt mit maxCompanionLuck)
		permanent = result.permanent, -- dauerhaftes Glück = Welten-Glück (Config/Worlds.luau)
		capReached = result.earnedReal >= result.earnedCap - 1e-9,
	},
		inputs
end

--- Shop-Ausbau 08.12.2026: Eingaben für Luck.compute, wie beim Ziehen (MonetizationService rechnet damit die
--- Chancen MIT einem Kauf). Kann warten (Gamepass-Abfrage, Begleiter-Glück). nil = Profil nicht geladen.
function DrawService.getLuckInputs(player: Player): { [string]: any }?
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	local _, inputs = buildBreakdown(player, getLuckPasses(player), getCompanionLuck(player))
	return inputs
end

--- Alle Glücks-Boni einzeln (Vertrag). Kann warten (Gamepass-Abfrage).
function DrawService.getLuckBreakdown(player: Player): { [string]: any }
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return defaultBreakdown()
	end
	-- Shop-Ausbau 08.12.2026: Glück-Pässe (2×/3×); der Gratis-Boost ist ein eigener Faktor in buildBreakdown
	local luckPasses = getLuckPasses(player)
	local companionLuck = getCompanionLuck(player)
	return buildBreakdown(player, luckPasses, companionLuck) or defaultBreakdown()
end

--- Gesamtglück für die Anzeige (Vertrag). Kann warten.
function DrawService.getTotalLuck(player: Player): number
	return DrawService.getLuckBreakdown(player).total
end

local function luckSignature(b: { [string]: any }): string
	return table.concat({
		string.format("%.6f", b.total),
		tostring(b.luckWins),
		tostring(b.luckDraws), -- mega fast-paced 08.12.2026
		tostring(b.streakCount),
		tostring(b.companions),
		string.format("%.4f", tonumber(b.pets) or 1), -- Welle E 08.12.2026: Pet-Glück
		tostring(b.hasLuckPass),
		tostring(b.luckBoostExpiresAt), -- fast-paced 07.12.2026: verlängerter Boost = neue Anzeige
		tostring(b.potionActive),
		tostring(b.potionExpiresAt),
		tostring(b.event),
		tostring(b.rebirths), -- Rebirth 07.12.2026
		-- Shop-Ausbau 08.12.2026: Pass-Stufe, Trank-Stufe, Max-Glück, Server-Glück
		tostring(b.gamepass),
		tostring(b.potionId),
		tostring(b.maxLuckExpiresAt),
		tostring(b.server),
		tostring(b.serverSource),
		tostring(b.serverExpiresAt),
	}, "|")
end

--- Schickt dem Spieler sein Glück, wenn es sich geändert hat (oder immer mit force).
local function sendLuck(player: Player, force: boolean?)
	local state = states[player]
	if state == nil or state.luckSending or remotes.LuckUpdate == nil then
		return
	end
	state.luckSending = true
	local ok, breakdown = pcall(DrawService.getLuckBreakdown, player)
	local current = states[player]
	if current then
		current.luckSending = false
	end
	if not ok then
		warn(`[DrawService] Glück für {player.Name}: {breakdown}`)
		return
	end
	if current == nil or player.Parent ~= Players or not breakdown.loaded then
		return
	end
	local signature = luckSignature(breakdown)
	if force or signature ~= current.lastLuckSignature then
		current.lastLuckSignature = signature
		remotes.LuckUpdate:FireClient(player, breakdown)
	end
end

---------------------------------------------------------------------------
-- Chancen-Anzeige (Roblox-Regel: Chancen vor dem Kauf sichtbar)
---------------------------------------------------------------------------

--[[
	Eier statt Packs 09.12.2026: EggView eines Eis (Vertrag Brief "Eier-Spiellogik", docs/systeme/Draw.md 6):
	  { id, age, tier, slot, kind, displayName, currency, price (nach Rabatt), basePrice, unlocked, unlockStep,
	    luckMultiplier, capMultiplier, cardCount = 1, odds = { [rarityId] = { p, oneIn, capped } },
	    pool = { { dinoId, name, rarity } }, variants = { [variantId] = p } }
	Zusätzlich: currencyName, allowSecret, lockedText (nil = offen), canAfford (nur mit balances).
	odds = effektive Chancen nach dem Rückgriff (Packs.eggOdds, dieselbe Formel wie beim Würfeln), mit dem
	eigenen Glück und den Rebirth-Traits. Wartet nie.
]]
local function buildEggView(
	egg: any,
	totalLuck: number,
	bonuses: any?,
	progress: { [string]: number }?,
	balances: { coins: number, fossils: number }?
): { [string]: any }
	local pool = eggPools[egg.id]
	local odds: { [string]: any } = {}
	if pool ~= nil then
		local effective, capped = Packs.eggOdds(totalLuck, egg, pool, bonuses)
		for _, rarity in Rarities.list do
			local p = math.clamp(finite(effective[rarity.id], 0), 0, 1)
			odds[rarity.id] = {
				p = p,
				oneIn = if p > 0 then 1 / p else 0,
				capped = capped[rarity.id] == true,
			}
		end
	else
		for _, rarity in Rarities.list do
			odds[rarity.id] = { p = 0, oneIn = 0, capped = false }
		end
	end

	local poolList = {}
	for _, dinoId in eggPoolOrder[egg.id] or {} do
		table.insert(poolList, {
			dinoId = dinoId,
			name = DrawService.getDinoName(dinoId),
			rarity = GameData.getRarity(dinoId),
		})
	end

	local variantFactors = Packs.variantMultipliers(egg, Traits.variantMultipliers(bonuses))
	local variants: { [string]: number } = {}
	for id, p in Variants.getProbabilities(variantFactors) do
		variants[id] = p
	end

	local discount = if bonuses then bonuses.packDiscount else 0
	local price = Traits.discounted(egg.price, discount)
	local unlocked = Eggs.isUnlockedIn(progress, egg.id)
	local balance = if balances == nil
		then nil
		elseif egg.currency == "Coins" then balances.coins
		else balances.fossils
	return {
		id = egg.id,
		age = egg.age,
		tier = egg.tier,
		slot = egg.slot,
		kind = egg.kind,
		displayName = egg.displayName,
		currency = egg.currency,
		currencyName = Packs.currencyName(egg),
		price = price,
		basePrice = egg.price,
		unlocked = unlocked,
		unlockStep = egg.unlockStep,
		lockedText = if unlocked then nil else Packs.lockedText(egg.id, progress),
		luckMultiplier = egg.luckMultiplier,
		capMultiplier = egg.capMultiplier,
		cardCount = 1,
		allowSecret = egg.allowSecret == true,
		odds = odds,
		pool = poolList,
		variants = variants,
		canAfford = if balance ~= nil then balance >= price else nil,
	}
end

--[[
	Eier statt Packs 09.12.2026: Eier-Liste für einen Spieler (Remote Draw.GetPacks). Kann warten (Glück, Pässe).
	Rückgabe nil ohne geladenes Profil. Vertrag:
	  { eggs = { EggView }, packs = (gleiche Liste), ages = { { id, open, step } }, currencyNames,
	    tripleOpen = boolean, purchaseCooldownSeconds }
	Zusätzlich: luck, luckText, coins, fossils, note.
]]
function DrawService.getPacks(player: Player): { [string]: any }?
	if PlayerData.getProfile(player) == nil then
		return nil
	end
	local total = DrawService.getTotalLuck(player)
	local hasTriple = ownsPass(player, "TripleOpen")
	local hasFast = hasPassOrBoost(player, "FastOpen")
	-- nach dem Warten neu lesen (Rebirth/Kauf dazwischen)
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil
	end
	local progress = progressOf(profile)
	local bonuses = Traits.forProfile(profile)
	local coins = PlayerData.getCoins(player)
	local fossils = PlayerData.getCurrency(player)
	local balances = { coins = coins, fossils = fossils }
	local eggs = {}
	for _, egg in Eggs.list do
		table.insert(eggs, buildEggView(egg, total, bonuses, progress, balances))
	end
	local ages = {}
	for _, age in Eggs.ageOrder do
		table.insert(ages, { id = age, open = Eggs.isAgeOpen(progress, age), step = Eggs.stepOf(progress, age) })
	end
	return {
		eggs = eggs,
		-- gleiche Liste (eigene Kopie: Remote-Antworten ohne geteilte Verweise)
		packs = deepCopy(eggs),
		ages = ages,
		currencyNames = { Coins = Packs.currencyNames.Coins, Fossils = Packs.currencyNames.Fossils },
		tripleOpen = hasTriple,
		purchaseCooldownSeconds = Packs.purchaseCooldown(hasFast),
		luck = total,
		luckText = Luck.formatLuck(total),
		coins = coins,
		fossils = fossils,
		note = "Glück wirkt nur auf die Seltenheit. Die Varianten-Chancen sind fest. Jedes Ei zählt als Glücks-Zug.",
	}
end

--- EggView eines Eis mit dem Glück, dem Rabatt und dem Fortschritt des Spielers (Remote GetOdds). Kann warten.
--- nil für unbekannte Eier oder ohne geladenes Profil.
function DrawService.getOdds(player: Player, eggId: string): { [string]: any }?
	local egg = Eggs.get(eggId)
	if egg == nil or PlayerData.getProfile(player) == nil then
		return nil
	end
	local total = DrawService.getTotalLuck(player)
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil
	end
	local balances = { coins = PlayerData.getCoins(player), fossils = PlayerData.getCurrency(player) }
	return buildEggView(egg, total, Traits.forProfile(profile), progressOf(profile), balances)
end

---------------------------------------------------------------------------
-- Würfeln und Ausliefern
---------------------------------------------------------------------------

type Card = { dinoId: string, rarity: string, variant: string, isNewSpecies: boolean }

--[[
	Eier statt Packs 09.12.2026: `count` Eier würfeln. Seltenheit mit Packs.eggOdds (Glück × luckMultiplier,
	Ei-Deckel, nur erlaubte Seltenheiten, Rebirth-Traits, Rückgriff darunter/darüber) – dieselben Chancen, die
	die Anzeige zeigt. Art gleich verteilt aus dem Pool dieser Seltenheit. Variante unabhängig (feste Chancen ×
	Traits × egg.variantMultipliers, KEIN Glück). Wartet nie. nil nur bei kaputter Konfiguration.
]]
local function rollEggCards(egg: any, pool: { [string]: { string } }, count: number, totalLuck: number, bonuses: any?): { Card }?
	local effective = Packs.eggOdds(totalLuck, egg, pool, bonuses)
	local variantFactors = Packs.variantMultipliers(egg, Traits.variantMultipliers(bonuses))
	local cards: { Card } = {}
	for index = 1, count do
		local rolled = Luck.pickRarity(effective, rng:NextNumber())
		-- Sicherung gegen Rundung (Common hat im Fossil-Ei die Chance 0): gleiche Rückgriff-Regel
		local rarity = Packs.resolveRarity(pool, rolled)
		local list = if rarity then pool[rarity] else nil
		if rarity == nil or list == nil or #list == 0 then
			warn(`[DrawService] Kein Dino für Ei {egg.id}/{rolled} – Konfiguration prüfen.`)
			return nil
		end
		local dinoId = list[rng:NextInteger(1, #list)]
		local variant = Variants.pick(nextNumber, variantFactors)
		cards[index] = { dinoId = dinoId, rarity = rarity, variant = variant, isNewSpecies = false }
	end
	return cards
end

--- Markiert Karten, deren Art noch gar nicht im Lexikon steht (vor dem Hinzufügen aufrufen).
local function markNewSpecies(player: Player, cards: { Card })
	local profile = PlayerData.getProfile(player)
	local book = if profile and profile.lexicon then profile.lexicon.dinos else nil
	local seen: { [string]: boolean } = {}
	for _, card in cards do
		local known = book ~= nil and book[card.dinoId] ~= nil
		card.isNewSpecies = not known and not seen[card.dinoId]
		seen[card.dinoId] = true
	end
end

local function toSpecs(cards: { Card }, eggId: string?): { { [string]: any } }
	local specs = {}
	for index, card in cards do
		-- 13.12.2026: Herkunfts-Ei merken (Stärke, Shared.Data.getDinoStatFactor)
		specs[index] = { dinoId = card.dinoId, variant = card.variant, egg = eggId }
	end
	return specs
end

local function saveSoon(player: Player)
	task.spawn(function()
		local ok, err = pcall(PlayerData.saveNow, player)
		if not ok then
			warn(`[DrawService] saveNow für {player.Name} fehlgeschlagen: {err}`)
		end
	end)
end

type DeliverInfo = {
	--- "Pack" (Kauf) | "Auto" (Auto Open) | "PackReward" (Geschenk, z. B. Saison-Pass)
	source: string,
	egg: any,
	cards: { Card },
	uids: { string },
	isNew: { boolean }?,
	luck: number,
	cooldown: number?,
	wanted: number,
	alwaysSave: boolean,
}

--- Ergebnis an den Client, Ansagen, Speichern. Wird erst NACH dem erfolgreichen Speichern im
--- Profil aufgerufen (Karte gehört dem Spieler schon).
local function deliver(player: Player, info: DeliverInfo)
	local saveFrom = Rarities.get(Draw.saveNowFromRarity)
	local saveOrder = if saveFrom then saveFrom.order else 4
	local needSave = info.alwaysSave
	local payloadCards = {}

	for index, card in info.cards do
		local rarityDef = Rarities.get(card.rarity)
		local variantDef = Variants.get(card.variant)
		local entry = {
			uid = info.uids[index],
			dinoId = card.dinoId,
			name = DrawService.getDinoName(card.dinoId),
			rarity = card.rarity,
			rarityName = if rarityDef then rarityDef.displayName else card.rarity,
			rarityOrder = if rarityDef then rarityDef.order else 1,
			color = if rarityDef then rarityDef.color else nil,
			sizeLabel = if rarityDef then rarityDef.sizeLabel else nil,
			variant = card.variant,
			variantName = if variantDef then variantDef.displayName else card.variant,
			-- neu im Lexikon: diese Kombination Dino + Variante zum ersten Mal
			isNewEntry = info.isNew ~= nil and info.isNew[index] == true,
			-- neu im Lexikon: diese Art überhaupt zum ersten Mal
			isNewSpecies = card.isNewSpecies,
			announced = rarityDef ~= nil and rarityDef.serverAnnouncement == true,
			-- Zeitalter der Art (Heim-Ei, Kartenrücken)
			portal = cardWorld(card.dinoId),
		}
		payloadCards[index] = entry
		if rarityDef and rarityDef.order >= saveOrder then
			needSave = true
		end
		if entry.announced then
			Announcer.announce(player, entry)
		end
	end

	if needSave then
		-- Verbindungsabbruch / Absturz: die Karte ist trotzdem gespeichert
		saveSoon(player)
	end

	local state = states[player]
	local egg = info.egg
	if remotes.Result and player.Parent == Players then
		remotes.Result:FireClient(player, {
			source = info.source, -- "Pack" | "Auto" | "PackReward"
			-- Eier statt Packs 09.12.2026: portal = Zeitalter des Eis (Hintergrund der Enthüllung), keine Etappe mehr
			portal = egg.age,
			stage = nil,
			stageName = nil,
			eggId = egg.id,
			eggName = egg.displayName,
			eggKind = egg.kind,
			eggSlot = egg.slot,
			age = egg.age,
			count = #payloadCards,
			-- alte Felder (packId = eggId)
			packId = egg.id,
			packName = egg.displayName,
			packTier = egg.tier,
			packCurrency = egg.currency,
			cards = payloadCards,
			luck = info.luck,
			luckText = Luck.formatLuck(info.luck),
			luckMultiplier = egg.luckMultiplier,
			cooldownSeconds = info.cooldown,
			nextDrawIn = if state then math.max(state.nextPackAt - os.clock(), 0) else 0,
			freeSlots = PlayerData.getFreeSlots(player),
			wanted = info.wanted,
		})
	end
end

--- Werte für den Hinweis "insufficientFunds" in der Währung des Eis.
local function fundsValues(egg: any, price: number): { [string]: any }
	return { currency = Packs.currencyName(egg), price = Luck.formatInteger(price), currencyId = egg.currency }
end

--- Eier je Kauf aus der Anfrage: Triple Open (Draw.tripleOpenCardsPerDraw) oder 1. Geschenke: 1..Packs.maxEggsPerOpen.
local function eggCount(requested: any, gift: boolean): number
	if type(requested) ~= "number" or requested ~= requested then
		return 1
	end
	local n = math.floor(requested)
	if gift then
		return math.clamp(n, 1, math.max(math.floor(finite(Packs.maxEggsPerOpen, 10)), 1))
	end
	return if n == Draw.tripleOpenCardsPerDraw then n else 1
end

--[[
	Ei(er) öffnen. mode: "Buy" (Draw.BuyPack), "Auto" (Auto Open), "Gift" (grantPack: ohne Kosten, ohne Sperre und
	ohne Kauf-Abstand). Rückgabe: (true) oder (false, Code, Werte für den Hinweis).
	Codes: invalidEgg, left, notLoaded, eggLocked, noTriplePass, stopped, tooFast (+ retryIn), inventoryFull,
	packFull (+ count), insufficientFunds (+ currency, price, currencyId), failed.
]]
local function performEggOpen(
	player: Player,
	eggId: any,
	requestedCount: any,
	mode: string,
	autoToken: number?
): (boolean, string?, { [string]: any }?)
	local egg = Eggs.get(eggId)
	if egg == nil then
		return false, "invalidEgg", nil
	end
	local isGift = mode == "Gift"
	local isAuto = mode == "Auto"
	local count = eggCount(requestedCount, isGift)
	if not isPresent(player) then
		return false, "left", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	local pool = eggPools[egg.id]
	if pool == nil then
		return false, "invalidEgg", nil
	end
	if not isGift and not DrawService.isEggUnlocked(player, egg.id) then
		return false, "eggLocked", lockedValues(player, egg)
	end
	if not isGift and not inEggAge(player, egg) then
		return false, "wrongAge", { egg = egg.displayName, age = egg.age }
	end
	markDrawActivity(player)

	-- Darf warten:
	local hasTriple = ownsPass(player, "TripleOpen")
	local hasFast = hasPassOrBoost(player, "FastOpen") -- fast-paced 07.12.2026: Gamepass oder Zeit-Boost
	local luckPasses = getLuckPasses(player) -- Shop-Ausbau 08.12.2026 (Gratis-Boost: eigener Faktor)
	local companionLuck = getCompanionLuck(player)
	if mode == "Buy" and count > 1 and not hasTriple then
		return false, "noTriplePass", nil
	end
	if isAuto then
		count = Draw.getCardsPerDraw(hasTriple)
	end

	-- ===== AB HIER OHNE WARTEN (unteilbar) =====
	local state = states[player]
	if state == nil or player.Parent ~= Players then
		return false, "left", nil
	end
	if autoToken ~= nil and (not state.autoEnabled or state.autoToken ~= autoToken) then
		return false, "stopped", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	-- nochmal ohne Warten (ein Rebirth während der Pass-Abfrage setzt den Fortschritt zurück)
	if not isGift and not DrawService.isEggUnlocked(player, egg.id) then
		return false, "eggLocked", lockedValues(player, egg)
	end
	pool = eggPools[egg.id]
	if pool == nil then
		return false, "invalidEgg", nil
	end
	local now = os.clock()
	if not isGift and now < state.nextPackAt - finite(Packs.cooldownToleranceSeconds, 0) then
		return false, "tooFast", { retryIn = state.nextPackAt - now }
	end

	-- Welle D 08.12.2026: Rebirth-Traits (Ei-Rabatt, Seltenheit, Varianten), serverseitig aus dem Profil
	-- STUDIO-TEST: Trait-Rabatt: Eier-Fenster zeigt den gesenkten Preis, der Kauf zieht genau diesen × Anzahl ab.
	local traitBonuses = Traits.forProfile(PlayerData.getProfile(player))
	local unitPrice = if isGift then 0 else Traits.discounted(egg.price, traitBonuses.packDiscount)
	local payCoins = egg.currency == "Coins"
	local balance = if payCoins then PlayerData.getCoins(player) else PlayerData.getCurrency(player)
	local free = PlayerData.getFreeSlots(player)
	if isAuto then
		-- Auto Open mit Triple Open: so viele Eier, wie Geld und Platz zulassen (mindestens 1)
		if free <= 0 then
			return false, "inventoryFull", { actions = "sell,buySlots" }
		end
		local affordable = if unitPrice > 0 then math.floor(balance / unitPrice) else count
		if affordable <= 0 then
			return false, "insufficientFunds", fundsValues(egg, unitPrice)
		end
		count = math.max(math.min(count, free, affordable), 1)
	end
	if free < count then
		return false, "packFull", { count = count, actions = "sell,buySlots" }
	end
	local price = unitPrice * count
	if balance < price then
		return false, "insufficientFunds", fundsValues(egg, price)
	end

	local breakdown = buildBreakdown(player, luckPasses, companionLuck)
	if breakdown == nil then
		return false, "notLoaded", nil
	end
	local cards = rollEggCards(egg, pool, count, breakdown.total, traitBonuses)
	if cards == nil then
		return false, "failed", nil
	end
	markNewSpecies(player, cards)

	-- Währung weg + Dinos dazu in EINEM Schritt (alles oder nichts)
	local request: { [string]: any } = { add = toSpecs(cards, egg.id) }
	if price > 0 then
		if payCoins then
			request.spendCoins = price
			request.reason = "egg"
		else
			request.spend = price
		end
	end
	local ok, err, uids, isNew = PlayerData.exchange(player, request :: any)
	if not ok or uids == nil then
		if err == "insufficientFunds" or err == "insufficientCoins" then
			return false, "insufficientFunds", fundsValues(egg, price)
		elseif err == "inventoryFull" then
			return false, "packFull", { count = count, actions = "sell,buySlots" }
		elseif err ~= "notLoaded" then
			warn(`[DrawService] Ei-Kauf {egg.id} für {player.Name} abgelehnt: {err}`)
		end
		return false, if err == "notLoaded" then err else "failed", nil
	end

	-- Kauf-Abstand weiterschalten. Der Plan rückt immer um einen vollen Abstand weiter, darum kann die Toleranz
	-- nicht wiederholt ausgenutzt werden. Geschenke lassen ihn unberührt.
	local cooldown: number? = nil
	if not isGift then
		cooldown = Packs.purchaseCooldown(hasFast)
		state.nextPackAt = math.max(now, state.nextPackAt) + (cooldown :: number)
	end
	PlayerData.incrementStat(player, "totalDraws", #uids)
	-- Bestenliste (LeaderboardService liest stats.packsOpened): +1 je Ei, gekauft und geschenkt
	PlayerData.incrementStat(player, "packsOpened", #uids)
	-- Eier statt Packs 09.12.2026: jedes Ei ist ein Glücks-Zug (Luck.luckPerDraw)
	PlayerData.addLuckDraws(player, #uids)
	state.lastDrawActivity = os.clock() -- Rebirth 07.12.2026
	-- ===== Ende unteilbar =====

	deliver(player, {
		source = if isGift then "PackReward" elseif isAuto then "Auto" else "Pack",
		egg = egg,
		cards = cards,
		uids = uids,
		isNew = isNew,
		luck = breakdown.total,
		cooldown = cooldown,
		wanted = count,
		-- Währung wurde ausgegeben: immer gleich speichern
		alwaysSave = price > 0,
	})
	return true, nil, nil
end

--[[
	Gratis-Ei(er) vergeben (z. B. Saison-Pass). Wartet evtl. kurz (Gamepass-Abfrage). Ohne Kosten, ohne Kauf-Abstand,
	auch wenn das Ei gesperrt ist (Belohnung). packId = Ei-Id oder alte Pack-ID (SmallPack/BigPack/MegaPack):
	Eggs.fromLegacyPack mit dem Fortschritt des Spielers (Fossil-Ei 5 / 6 / Spezial-Ei des höchsten offenen
	Zeitalters); portalId (optional) = Zeitalter für alte Pack-IDs, nur wenn es offen ist. count 1..Packs.maxEggsPerOpen.
	Rückgabe (true) oder (false, Code) – z. B. "packFull", "invalidEgg", "notLoaded".
]]
function DrawService.grantPack(player: Player, packId: string, portalId: string?, count: number?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "left"
	end
	local progress = progressOf(PlayerData.getProfile(player))
	local egg = Eggs.get(packId)
	if egg == nil and type(packId) == "string" then
		local slot = Eggs.legacyPackSlots[packId]
		if slot ~= nil and type(portalId) == "string" and Eggs.isAgeOpen(progress, portalId) then
			egg = Eggs.at(portalId, slot)
		end
		if egg == nil then
			egg = Eggs.fromLegacyPack(packId, progress)
		end
	end
	if egg == nil then
		return false, "invalidEgg"
	end
	local ok, code = performEggOpen(player, egg.id, count or 1, "Gift", nil)
	return ok, code
end

---------------------------------------------------------------------------
-- Auto Open (Eier statt Packs 09.12.2026: Auto-Kauf eines Eis)
---------------------------------------------------------------------------

local function buildState(player: Player): { [string]: any }?
	local hasTriple = ownsPass(player, "TripleOpen")
	local hasFast = hasPassOrBoost(player, "FastOpen") -- fast-paced 07.12.2026: Gamepass oder Zeit-Boost
	local hasAuto = ownsPass(player, "AutoOpen")
	local hasLuck = hasPassOrBoost(player, "Luck2x") -- fast-paced 07.12.2026: Gamepass oder Zeit-Boost
	local state = states[player]
	if state == nil then
		return nil
	end
	-- fast-paced 07.12.2026: Boost-Zustand merken (die Glück-Prüfschleife erkennt daran Beginn/Ablauf)
	state.lastBoostSignature = boostSignature(player)
	local autoEgg = if state.autoEgg then Eggs.get(state.autoEgg) else nil
	local perPurchase = Draw.getCardsPerDraw(hasTriple)
	return {
		hasTripleOpen = hasTriple,
		hasFastOpen = hasFast,
		hasAutoOpen = hasAuto,
		-- Münzen-Wirtschaft 08.12.2026: true = Auto Open aus der Spielzeit (60 Min.) freigeschaltet, kein Gamepass
		autoOpenUnlocked = hasUnlock(player, "AutoOpen"),
		hasLuck2x = hasLuck,
		-- fast-paced 07.12.2026: Ablaufzeit der Gratis-Zeit-Boosts (Server-Unixzeit, 0 = keiner)
		fastOpenBoostExpiresAt = getBoostExpiry(player, "FastOpen"),
		luck2xBoostExpiresAt = getBoostExpiry(player, "Luck2x"),
		-- Welle E 08.12.2026: Ablaufzeit des Gratis-Auto-Open (Spielzeit 30 Min.), 0 = keiner
		autoOpenBoostExpiresAt = getBoostExpiry(player, "AutoOpen"),
		-- Eier statt Packs 09.12.2026: Eier pro Kauf (Triple Open 3), Kauf-Abstand (Fast Open kürzer)
		eggsPerPurchase = perPurchase,
		cardsPerDraw = perPurchase,
		cooldownSeconds = Packs.purchaseCooldown(hasFast),
		nextDrawIn = math.max(state.nextPackAt - os.clock(), 0),
		autoOpen = state.autoEnabled,
		autoEgg = state.autoEgg,
		autoPortal = if autoEgg then autoEgg.age else nil,
		freeDraw = false,
		freeSlots = PlayerData.getFreeSlots(player),
	}
end

local function sendState(player: Player)
	if remotes.State == nil then
		return
	end
	local ok, payload = pcall(buildState, player)
	if ok and payload and player.Parent == Players then
		remotes.State:FireClient(player, payload)
	end
end

local function sendAutoState(player: Player, reason: string?, values: { [string]: any }?)
	local state = states[player]
	if state == nil or remotes.AutoOpenState == nil or player.Parent ~= Players then
		return
	end
	local egg = if state.autoEgg then Eggs.get(state.autoEgg) else nil
	local template = if reason then Draw.messages[reason] else nil
	remotes.AutoOpenState:FireClient(player, {
		enabled = state.autoEnabled,
		eggId = state.autoEgg,
		eggName = if egg then egg.displayName else nil,
		portal = if egg then egg.age else nil,
		reason = reason,
		message = if template then fill(template, values) else nil,
		values = values,
	})
end

--- Stoppt Auto Open (mit Grund für den Hinweis, oder nil = vom Spieler gestoppt). Wartet nie.
local function stopAuto(player: Player, reason: string?, values: { [string]: any }?)
	local state = states[player]
	if state == nil or not state.autoEnabled then
		return
	end
	state.autoEnabled = false
	state.autoToken += 1
	sendAutoState(player, reason, values)
end

local function autoLoop(player: Player, token: number)
	while true do
		local state = states[player]
		if state == nil or state.autoToken ~= token or not state.autoEnabled or player.Parent ~= Players then
			return
		end
		if not ownsPass(player, "AutoOpen") then
			local current = states[player]
			if current and current.autoToken == token then
				stopAuto(player, "autoStoppedPass")
			end
			return
		end

		local callOk, ok, code, values = pcall(performEggOpen, player, state.autoEgg, nil, "Auto", token)

		state = states[player]
		if state == nil or state.autoToken ~= token or player.Parent ~= Players then
			return
		end
		if not callOk then
			warn(`[DrawService] Auto Open für {player.Name}: {ok}`)
			stopAuto(player, "autoStoppedError")
			return
		end
		if not ok then
			if code == "insufficientFunds" then
				-- STUDIO-TEST: Auto Open mit Geld für 2 Eier starten: 2 Käufe, dann Stopp mit autoStoppedFunds.
				stopAuto(player, "autoStoppedFunds", values)
				notify(player, "insufficientFunds", values)
				return
			elseif code == "inventoryFull" or code == "packFull" then
				stopAuto(player, "autoStoppedFull")
				notify(player, "inventoryFull", { actions = "sell,buySlots" })
				return
			elseif code == "eggLocked" then
				-- nach einem Rebirth ist das Ei wieder gesperrt
				stopAuto(player, "autoStoppedLocked", values)
				notify(player, "eggLocked", values)
				return
			elseif code == "wrongAge" then
				-- 13.12.2026: in ein anderes Zeitalter gereist
				stopAuto(player, "autoStoppedError")
				notify(player, "wrongAge", values)
				return
			elseif code == "stopped" or code == "left" then
				return
			elseif code ~= "tooFast" then
				stopAuto(player, "autoStoppedError")
				return
			end
		elseif Draw.autoOpen.stopWhenInventoryFull and PlayerData.getFreeSlots(player) <= 0 then
			stopAuto(player, "autoStoppedFull")
			notify(player, "inventoryFull", { actions = "sell,buySlots" })
			return
		end

		task.wait(math.max(state.nextPackAt - os.clock(), Draw.autoOpen.minWaitSeconds))
	end
end

local function startAuto(player: Player, requestedEgg: any)
	if player:GetAttribute("InBossRaid") then return end
	local state = states[player]
	if state == nil then
		return
	end
	-- ohne Ei-Id: das zuletzt gewählte Ei
	local egg = Eggs.get(if type(requestedEgg) == "string" then requestedEgg else (state.autoEgg or ""))
	if egg == nil then
		notify(player, "invalidEgg")
		sendAutoState(player, nil)
		return
	end
	if not PlayerData.isLoaded(player) then
		notify(player, "notLoaded")
		return
	end
	if eggPools[egg.id] == nil then
		notify(player, "invalidEgg")
		sendAutoState(player, nil)
		return
	end
	if not DrawService.isEggUnlocked(player, egg.id) then
		notify(player, "eggLocked", lockedValues(player, egg))
		sendAutoState(player, nil)
		return
	end
	if not inEggAge(player, egg) then
		notify(player, "wrongAge", { egg = egg.displayName, age = egg.age })
		sendAutoState(player, nil)
		return
	end
	local owns = ownsPass(player, "AutoOpen") -- darf warten
	state = states[player]
	if state == nil or player.Parent ~= Players then
		return
	end
	if not owns then
		notify(player, "noAutoPass")
		sendAutoState(player, nil)
		return
	end
	if PlayerData.getFreeSlots(player) <= 0 then
		notify(player, "inventoryFull", { actions = "sell,buySlots" })
		sendAutoState(player, nil)
		return
	end
	state.autoEgg = egg.id
	if state.autoEnabled then
		-- läuft schon: nur das Ei wechseln
		sendAutoState(player, nil)
		return
	end
	state.autoEnabled = true
	state.autoToken += 1
	local token = state.autoToken
	sendAutoState(player, nil)
	task.spawn(autoLoop, player, token)
end

function DrawService.stopAutoOpen(player: Player)
	stopAuto(player, nil)
end

function DrawService.isAutoOpenRunning(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.autoEnabled
end

--- fast-paced 07.12.2026: Glück (Draw.LuckUpdate) und Zieh-Zustand (Draw.State, hasFastOpen/hasLuck2x) sofort
--- neu an den Client schicken, z. B. nachdem PlaytimeService einen Zeit-Boost oder Trank gewährt hat.
--- Wartet nie (eigene Threads). Den Ablauf eines Boosts erkennt die Glück-Prüfschleife in Start selbst.
function DrawService.refreshPlayer(player: Player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or states[player] == nil then
		return
	end
	task.spawn(sendLuck, player, false)
	task.spawn(sendState, player)
end

---------------------------------------------------------------------------
-- Events (Haken für später)
---------------------------------------------------------------------------

--- Schaltet ein Event-Glück an/aus. Der Faktor steht in Config.Luck.eventMultipliers[eventId].
function DrawService.setEventActive(eventId: string, active: boolean)
	if type(eventId) ~= "string" then
		return
	end
	activeEvents[eventId] = if active then true else nil
	for player in states do
		task.spawn(sendLuck, player, false)
	end
end

---------------------------------------------------------------------------
-- Spieler
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	states[player] = {
		nextPackAt = 0,
		autoEnabled = false,
		autoEgg = nil,
		autoToken = 0,
		lastLuckSignature = nil,
		luckSending = false,
		lastBoostSignature = nil, -- fast-paced 07.12.2026
		lastDrawActivity = 0, -- Rebirth 07.12.2026
	}
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	if state then
		-- Auto Open endet sofort: die Schleife sieht den fehlenden Zustand / neuen Token
		state.autoEnabled = false
		state.autoToken += 1
	end
	states[player] = nil
	passCache[player] = nil
end

---------------------------------------------------------------------------
-- Remote-Handler
---------------------------------------------------------------------------

--- Eier statt Packs 09.12.2026: Gratis-Ziehen gibt es nicht mehr. Die Remote bleibt (ältere Clients warten sonst)
--- und lehnt immer mit "noFreeDraw" ab.
local function handleDrawRequest(player: Player, _portalId: any)
	if not Net.rateLimit(player, "Draw.RequestDraw", Draw.requestsPerSecond) then
		return
	end
	if states[player] == nil then
		return
	end
	notify(player, "noFreeDraw")
end

--- Draw.SetAutoOpen(enabled, eggId?): true = Auto-Kauf dieses Eis (läuft es schon: Ei wechseln), false = stoppen.
local function handleSetAutoOpen(player: Player, enabled: any, eggId: any)
	if not Net.rateLimit(player, "Draw.SetAutoOpen", 2) then
		return
	end
	if type(enabled) ~= "boolean" or states[player] == nil then
		return
	end
	if enabled then
		startAuto(player, eggId)
	else
		stopAuto(player, nil)
	end
end

--- Draw.BuyPack(eggId, count?): count 1 (Standard) oder 3 (Triple Open).
local function handleBuyPack(player: Player, eggId: any, count: any)
	if player:GetAttribute("InBossRaid") then return end
	if not Net.rateLimit(player, "Draw.BuyPack", 4) then
		notify(player, "tooFast")
		return
	end
	if type(eggId) ~= "string" or states[player] == nil then
		return
	end
	-- Welle E 08.12.2026: Kauf läuft -> Rebirth gesperrt (DrawService.isDrawing), auch während der Prüfungen
	-- vor dem eigentlichen Öffnen (Sicherheit: kein Reset mitten im Kauf)
	markDrawActivity(player)
	local callOk, ok, code, values = pcall(performEggOpen, player, eggId, count, "Buy", nil)
	if not callOk then
		warn(`[DrawService] Ei-Kauf für {player.Name} fehlgeschlagen: {ok}`)
		notify(player, "failed")
		return
	end
	if ok or code == nil or code == "left" then
		return
	end
	notify(player, code, values)
end

local function handleGetOdds(player: Player, eggId: any): any
	if not Net.rateLimit(player, "Draw.GetOdds", 4) then
		return nil
	end
	if type(eggId) ~= "string" then
		return nil
	end
	return DrawService.getOdds(player, eggId)
end

--- Eier-Liste (Remote Draw.GetPacks). Argumente werden ignoriert.
local function handleGetPacks(player: Player): any
	if not Net.rateLimit(player, "Draw.GetPacks", 4) then
		return nil
	end
	return DrawService.getPacks(player)
end

local function handleGetLuck(player: Player): any
	if not Net.rateLimit(player, "Draw.GetLuck", 4) then
		return nil
	end
	return DrawService.getLuckBreakdown(player)
end

local function handleGetState(player: Player): any
	if not Net.rateLimit(player, "Draw.GetState", 4) then
		return nil
	end
	return buildState(player)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function DrawService:Init()
	buildPools()

	remotes.RequestDraw = Net.event(SYSTEM, "RequestDraw")
	remotes.SetAutoOpen = Net.event(SYSTEM, "SetAutoOpen")
	remotes.BuyPack = Net.event(SYSTEM, "BuyPack")
	remotes.Result = Net.event(SYSTEM, "Result")
	remotes.Notice = Net.event(SYSTEM, "Notice")
	remotes.AutoOpenState = Net.event(SYSTEM, "AutoOpenState")
	remotes.State = Net.event(SYSTEM, "State")
	remotes.LuckUpdate = Net.event(SYSTEM, "LuckUpdate")
	remotes.Announcement = Net.event(SYSTEM, "Announcement")
	remotes.GetOdds = Net.func(SYSTEM, "GetOdds")
	remotes.GetLuck = Net.func(SYSTEM, "GetLuck")
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.GetPacks = Net.func(SYSTEM, "GetPacks") -- Welle B 08.12.2026
end

function DrawService:Start()
	-- Zeitlich limitierte Dinos: Pools neu bauen, sobald ein Zeitraum beginnt oder endet (nur wenn die
	-- Liste in Config/Limited.luau Einträge hat; leer = keine Schleife).
	if Limited.hasEntries() then
		task.spawn(function()
			while true do
				task.wait(math.max(5, tonumber(Limited.checkSeconds) or 30))
				local ok, err = pcall(function()
					if Limited.signature(os.time()) ~= limitedSignature then
						buildPools()
						print("[DrawService] Pools neu gebaut (zeitlich limitierte Dinos):", limitedSignature)
					end
				end)
				if not ok then
					warn(`[DrawService] Prüfung limitierte Dinos fehlgeschlagen: {err}`)
				end
			end
		end)
	end

	remotes.RequestDraw.OnServerEvent:Connect(handleDrawRequest)
	remotes.SetAutoOpen.OnServerEvent:Connect(handleSetAutoOpen)
	remotes.BuyPack.OnServerEvent:Connect(handleBuyPack)
	remotes.GetOdds.OnServerInvoke = handleGetOdds
	remotes.GetLuck.OnServerInvoke = handleGetLuck
	remotes.GetState.OnServerInvoke = handleGetState
	remotes.GetPacks.OnServerInvoke = handleGetPacks -- Welle B 08.12.2026

	Announcer.start(remotes.Announcement, Rarities, Draw)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	PlayerData.ProfileLoaded:Connect(function(player: Player)
		if player.Parent ~= Players then
			return
		end
		onPlayerAdded(player)
		task.spawn(sendLuck, player, true)
		task.spawn(sendState, player)
	end)
	-- Letzte Gelegenheit vor dem Speichern beim Verlassen: Auto Open sofort beenden (wartet nicht)
	PlayerData.ProfileReleasing:Connect(function(player: Player)
		local state = states[player]
		if state then
			state.autoEnabled = false
			state.autoToken += 1
		end
	end)
	PlayerData.ProfileChanged:Connect(function(player: Player, what: string)
		-- mega fast-paced 08.12.2026: "rebirth" = Glücks-Züge (jedes Ei hebt das erspielte Glück)
		-- Welle E 08.12.2026: "dinos" (Pet-Level ändert das Pet-Glück). Rebirth auffüllen ruft refreshPlayer selbst.
		if what == "battle" or what == "potions" or what == "companions" or what == "rebirth" or what == "dinos" then
			task.spawn(sendLuck, player, false)
		end
	end)
	for _, player in Players:GetPlayers() do
		if PlayerData.isLoaded(player) then
			task.spawn(sendLuck, player, true)
			task.spawn(sendState, player)
		end
	end

	-- Gamepass im Spiel gekauft: Zwischenspeicher leeren, Anzeige aktualisieren
	local monetization = getService("MonetizationService")
	if monetization and monetization.PassChanged ~= nil then
		local ok, err = pcall(function()
			monetization.PassChanged:Connect(function(player: Player, key: string)
				local byPlayer = passCache[player]
				if byPlayer and type(key) == "string" then
					byPlayer[key] = nil
				end
				task.spawn(sendLuck, player, false)
				task.spawn(sendState, player)
			end)
		end)
		if not ok then
			warn(`[DrawService] MonetizationService.PassChanged nicht verbunden: {err}`)
		end
	end

	-- Glück regelmässig prüfen (Trank läuft ab, Begleiter gewechselt, Event an/aus)
	task.spawn(function()
		while true do
			task.wait(Draw.luckUpdateIntervalSeconds)
			for player, state in states do
				if PlayerData.isLoaded(player) then
					task.spawn(sendLuck, player, false)
					-- fast-paced 07.12.2026: Zeit-Boost begonnen/verlängert/abgelaufen -> Draw.State neu
					-- (hasFastOpen, hasLuck2x). Das Glück selbst erkennt sendLuck an seiner Kennung.
					-- STUDIO-TEST: Boost "2× Glück" 1 Min. (Studio): Glück-Anzeige und Zieh-UI wechseln beim Start
					-- sofort und beim Ablauf nach höchstens luckUpdateIntervalSeconds zurück.
					if state.lastBoostSignature ~= nil and boostSignature(player) ~= state.lastBoostSignature then
						task.spawn(sendState, player)
					end
				end
			end
		end
	end)
end

return DrawService
