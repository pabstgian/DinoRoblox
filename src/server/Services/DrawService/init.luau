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
-- 20.12.2026 (Wunsch des Nutzers): Drachenwelt, Drachen statt Dinos mit denselben Chancen (wirkt nur mit Dragons.live)
local Dragons: any = require(ConfigModule:WaitForChild("Dragons") :: ModuleScript)
local DragonEggNames: any = require(ConfigModule:WaitForChild("DragonEggs") :: ModuleScript)
local Packs: any = require(ConfigModule:WaitForChild("Packs") :: ModuleScript)
-- Zeitlich limitierte Dinos (Haken, Fehler-Runde B 07.12.2026). Liste ist leer = keine Wirkung.
local Limited: any = require(ConfigModule:WaitForChild("Limited") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Traits (Seltenheit/Varianten relativ, Ei-Rabatt), direkt laden.
local Traits: any = require(ConfigModule:WaitForChild("Traits") :: ModuleScript)
-- 16.12.2026: Geld-Trank / Knochen-Trank (Boost-Leiste oben im HUD, activeBoosts)
local IncomePotions: any = require(ConfigModule:WaitForChild("IncomePotions") :: ModuleScript)
-- 18.12.2026 Secret-Eier (Robux): feste Prozente je Dino, Config/SecretEggs.luau
local SecretEggs: any = require(ConfigModule:WaitForChild("SecretEggs") :: ModuleScript)
-- 21.12.2026 Weihnachts-Event: Inhalt und feste Chancen des Weihnachts-Eis
local ChristmasConfig: any = require(ConfigModule:WaitForChild("Christmas") :: ModuleScript)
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
-- 21.12.2026 (Wunsch des Nutzers): der Glücksbalken ("Mythic guaranteed") ist weg, samt Garantie.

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
	--- 22.12.2026: der Client hat das letzte Auto-Ei fertig gezeigt (Remote AutoShown).
	autoShown: boolean?,
	lastLuckSignature: string?,
	luckSending: boolean,
	--- fast-paced 07.12.2026: zuletzt geschickter Boost-Zustand (State-Nachricht), Ablauf erkennen.
	lastBoostSignature: string?,
	--- Rebirth 07.12.2026: os.clock() des letzten Kaufs (DrawService.isDrawing).
	lastDrawActivity: number,
	--- 16.12.2026 (Wunsch des Nutzers, Doppel-Öffnen): true, solange ein Draw.BuyPack bearbeitet wird. Weitere
	--- Anfragen in dieser Zeit verwirft der Server (eine nach der anderen, auch wenn der Kauf auf den Pass wartet).
	buyBusy: boolean?,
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
	return Eggs.isUnlockedIn(Dragons.progressFor(player, profile), eggId)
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
	local DragonEggs = require(ConfigModule:WaitForChild("DragonEggs") :: ModuleScript) :: any
	local dragonName = if player then DragonEggs.displayName(player:GetAttribute("InDrachenwelt"), egg.id) else nil
	return {
		egg = dragonName or egg.displayName,
		eggId = egg.id,
		age = egg.age,
		unlockStep = egg.unlockStep,
		hint = Packs.lockedText(egg.id, Dragons.progressFor(player, profile)) or "",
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
		friends = 1,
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
		-- 20.12.2026: FriendService setzt das Attribut (nur der Server; Änderungen des Clients kommen hier nie an)
		friendMultiplier = if player:GetAttribute("FriendBonus") == true then Luck.friendMultiplier else 1,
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
	-- 20.12.2026: jeder aktive Trank einzeln mit eigener Restzeit (sie zählen zusammen)
	for i, active in Luck.getActivePotions(expiries, now) do
		addBoost(if i == 1 then "potion" else "potion:" .. active.id, texts.potionLabel, active.multiplier, active.expiresAt)
	end
	addBoost("maxLuck", texts.maxLuckLabel, result.maxLuck, maxLuckExpiresAt)
	addBoost(
		"server",
		if serverSource == "afterglow" then texts.afterglowLabel else texts.serverLuckLabel,
		result.server,
		serverExpiresAt
	)
	-- 16.12.2026 (Wunsch des Nutzers): Geld-Trank / Knochen-Trank wie der Glückstrank oben im HUD (Symbol + Restzeit,
	-- Marke "+20 %"). Kein Glück: sie stehen nur in dieser Liste, nicht in Luck.compute.
	for _, def in IncomePotions.list do
		local okExpiry, expiry = pcall(PlayerData.getPotionExpiry, player, def.id)
		local expiresAt = if okExpiry then finite(expiry, 0) else 0
		if expiresAt > now then
			table.insert(activeBoosts, {
				id = def.id,
				label = def.name,
				multiplier = 1 + def.bonus,
				multiplierText = IncomePotions.bonusText(def),
				expiresAt = expiresAt,
			})
		end
	end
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
		friends = result.friends, -- 20.12.2026: 1.1 mit Freund im Server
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
	-- 16.12.2026: Geld-/Knochen-Trank stehen nur in activeBoosts; ihre Ablaufzeiten gehören in die Signatur
	local incomeParts: { string } = {}
	if type(b.activeBoosts) == "table" then
		for _, boost in b.activeBoosts do
			if type(boost) == "table" and (IncomePotions.byId[boost.id] ~= nil or string.find(boost.id, "^potion") ~= nil) then
				table.insert(incomeParts, `{boost.id}={boost.expiresAt}`)
			end
		end
	end
	return table.concat({
		table.concat(incomeParts, ","),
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
	balances: { coins: number, fossils: number }?,
	dragonSet: string? -- 20.12.2026: Drachen-Insel des Spielers (Inhalt, Name und Preis der Drachenwelt)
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
	for _, sourceId in eggPoolOrder[egg.id] or {} do
		local dinoId = if dragonSet then Dragons.idFor(sourceId) or sourceId else sourceId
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
	local basePrice = egg.price * (if dragonSet then Dragons.moneyFactor(egg.currency) else 1)
	local price = Traits.discounted(basePrice, discount)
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
		displayName = DragonEggNames.displayName(dragonSet, egg.id) or egg.displayName,
		currency = egg.currency,
		currencyName = Packs.currencyName(egg),
		price = price,
		basePrice = basePrice,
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
	local progress = Dragons.progressFor(player, profile)
	local dragonSet = if Dragons.isActive(player) then player:GetAttribute(Dragons.worldAttribute) else nil
	local bonuses = Traits.forProfile(profile)
	local coins = PlayerData.getCoins(player)
	local fossils = PlayerData.getCurrency(player)
	local balances = { coins = coins, fossils = fossils }
	local eggs = {}
	for _, egg in Eggs.list do
		table.insert(eggs, buildEggView(egg, total, bonuses, progress, balances, dragonSet))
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
		note = "Luck only affects rarity. Variant odds are fixed. Every egg counts as a luck draw.",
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
	local dragonSet = if Dragons.isActive(player) then player:GetAttribute(Dragons.worldAttribute) else nil
	return buildEggView(egg, total, Traits.forProfile(profile), Dragons.progressFor(player, profile), balances, dragonSet)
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
--- 15.12.2026 (Wunsch des Nutzers): 5 Gewöhnliche hintereinander -> der nächste Dino ist mindestens Episch.
local PITY_RANK: { [string]: number } = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7 }
local PITY_COMMON_STREAK = 5
local function pityRarity(rarity: string?, pool: any, streak: number): string?
	if rarity ~= nil and streak >= PITY_COMMON_STREAK and (PITY_RANK[rarity] or 0) < PITY_RANK.Epic then
		return Packs.resolveRarity(pool, "Epic") or rarity
	end
	return rarity
end

--- secret (18.12.2026): Eintrag aus Config/SecretEggs -> feste Prozente je Dino statt Seltenheits-Chancen;
--- boughtLuck = nur gekauftes Glück (hebt bei Secret-Eiern nur die Secret-Chance).
local function rollEggCards(egg: any, pool: { [string]: { string } }, count: number, totalLuck: number, bonuses: any?, player: Player?, secret: any?, boughtLuck: number?): { Card }?
	local effective = Packs.eggOdds(totalLuck, egg, pool, bonuses)
	local variantFactors = Packs.variantMultipliers(egg, Traits.variantMultipliers(bonuses))
	local cards: { Card } = {}
	local streak = 0
	local savedProfile = if player then PlayerData.getProfile(player) else nil
	if savedProfile and type(savedProfile.extra) == "table" and type(savedProfile.extra.DrawPity) == "number" then
		streak = savedProfile.extra.DrawPity
	end
	for index = 1, count do
		local rolled: any = nil
		local rarity: string? = nil
		local fixedDino: string? = nil
		local originEgg: string? = nil -- 21.12.2026: eigenes Herkunfts-Ei je Karte (Weihnachts-Ei)
		if secret ~= nil and type(secret.roll) == "function" then
			-- 21.12.2026 Weihnachts-Ei: feste Prozente je Dino (Config/Christmas), kein Glück, kein Pity
			fixedDino, rarity, originEgg = secret.roll(rng:NextNumber())
			rolled = rarity
		elseif secret ~= nil then
			-- Secret-Ei: feste Prozente je Dino (Config/SecretEggs), kein Pity
			fixedDino, rarity = SecretEggs.roll(secret.id, rng:NextNumber(), boughtLuck)
			rolled = rarity
		else
			rolled = Luck.pickRarity(effective, rng:NextNumber())
			-- Sicherung gegen Rundung (Common hat im Fossil-Ei die Chance 0): gleiche Rückgriff-Regel
			rarity = pityRarity(Packs.resolveRarity(pool, rolled), pool, streak)
		end
		local list = if rarity then pool[rarity] else nil
		if rarity == nil or list == nil or #list == 0 then
			warn(`[DrawService] Kein Dino für Ei {egg.id}/{rolled} – Konfiguration prüfen.`)
			return nil
		end
		-- Secret-Ei: fester Dino
		local dinoId = if fixedDino ~= nil then fixedDino else list[rng:NextInteger(1, #list)]
		local variant = Variants.pick(nextNumber, variantFactors)
		cards[index] = { dinoId = dinoId, rarity = rarity, variant = variant, isNewSpecies = false, egg = originEgg or egg.id, originEgg = originEgg } :: any
		streak = if rarity == "Common" then streak + 1 else 0
	end
	if player ~= nil then
		PlayerData.update(player, function(p: any)
			p.extra = p.extra or {}
			p.extra.DrawPity = streak
		end)
	end
	return cards
end

--- Markiert Karten, deren Art noch gar nicht im Lexikon steht (vor dem Hinzufügen aufrufen).
local function markNewSpecies(player: Player, cards: { Card })
	local profile = PlayerData.getProfile(player)
	local lexicon = if profile then profile.lexicon else nil
	local seen: { [string]: boolean } = {}
	for _, card in cards do
		-- 16.12.2026 (Wunsch des Nutzers): Hybride (Pass-Hybrid-Ei) stehen im Lexikon unter hybrids
		local book = if lexicon == nil then nil elseif Hybrids.isValidId(card.dinoId) then lexicon.hybrids else lexicon.dinos
		local known = type(book) == "table" and book[card.dinoId] ~= nil
		card.isNewSpecies = not known and not seen[card.dinoId]
		seen[card.dinoId] = true
	end
end

local function toSpecs(cards: { Card }, eggId: string?, paid: boolean?): { { [string]: any } }
	local specs = {}
	for index, card in cards do
		-- 13.12.2026: Herkunfts-Ei merken (Stärke, Shared.Data.getDinoStatFactor)
		-- 16.12.2026 (Wunsch des Nutzers): Hybrid aus dem Pass-Hybrid-Ei: isHybrid, ohne Herkunfts-Ei (wie im Labor,
		-- kein Knochen-Ei-Bonus)
		local hybrid = Hybrids.isValidId(card.dinoId)
		specs[index] = {
			dinoId = card.dinoId,
			variant = card.variant,
			egg = if hybrid then nil else (card :: any).originEgg or eggId,
			paid = if paid then true else nil,
			isHybrid = if hybrid then true else nil,
		}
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
	console: boolean?,
	--- 16.12.2026 Saison-Pass-Eier: Anzeigename statt egg.displayName, eigene Schale ("Hybrid"), Pass-Art
	eggName: string?,
	shell: string?,
	passKind: string?,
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
			announced = not info.console and rarityDef ~= nil and rarityDef.serverAnnouncement == true,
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
	-- 19.12.2026 (Wunsch des Nutzers): in einer Drachen-Arena gekaufte Eier zeigen beim Öffnen das Drachen-Ei und seinen
	-- Namen. Nur Anzeige: Preis, Chancen und Inhalt stehen hier schon fest.
	-- 21.12.2026: info.dragon = im Shop der Drachenwelt gekauftes Ei (auch wenn es erst später und woanders aufgeht)
	if info.shell == nil and info.eggName == nil and (info.source == "Pack" or info.source == "Auto" or (info :: any).dragon) then
		local DragonEggs = require(ConfigModule:WaitForChild("DragonEggs") :: ModuleScript) :: any
		local setId = player:GetAttribute("InDrachenwelt")
		if setId == nil and (info :: any).dragon then
			setId = "Tempel" -- Name und Schale hängen nur am Ei, jede Insel gibt dasselbe
		end
		local dragon = DragonEggs.modelName(setId, egg.id)
		if dragon then
			info.shell = DragonEggs.shellPrefix .. dragon
			info.eggName = DragonEggs.displayName(setId, egg.id)
		end
	end
	if remotes.Result and player.Parent == Players then
		remotes.Result:FireClient(player, {
			source = info.source, -- "Pack" | "Auto" | "PackReward"
			-- Eier statt Packs 09.12.2026: portal = Zeitalter des Eis (Hintergrund der Enthüllung), keine Etappe mehr
			portal = egg.age,
			stage = nil,
			stageName = nil,
			eggId = egg.id,
			eggName = info.eggName or egg.displayName,
			-- 16.12.2026 Saison-Pass: Schale der Enthüllung ("Hybrid") und Pass-Art (Coin/Fossil/Special/Premium/Hybrid)
			eggShell = info.shell,
			passKind = info.passKind,
			eggKind = egg.kind,
			eggSlot = egg.slot,
			age = egg.age,
			count = #payloadCards,
			-- alte Felder (packId = eggId)
			packId = egg.id,
			packName = info.eggName or egg.displayName,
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
local function fundsValues(egg: any, price: number, player: Player): { [string]: any }
	local name = Packs.currencyName(egg)
	if egg.currency == "Coins" then
		name = Dragons.coinName(player, name) -- 21.12.2026: Drachenwelt "Dragon Scales"
	else
		name = Dragons.fossilName(player, name) -- 21.12.2026: Drachenwelt "Dragon Crystals"
	end
	return { currency = name, price = Luck.formatInteger(price), currencyId = egg.currency }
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
	autoToken: number?,
	paid: boolean?, -- 15.12.2026: Robux-Ei (Dinos kommen in den Tresor)
	forcedVariant: string?, -- 15.12.2026 Meteor-Krater: alle Dinos dieses Eis bekommen diese Variante (nil = normal gewürfelt)
	-- 16.12.2026 Saison-Pass-Eier: pool = eigener Pool statt eggPools (Hybrid-Ei), eggName/shell/passKind für die Enthüllung
	passOverride: { pool: { [string]: { string } }?, eggName: string?, shell: string?, passKind: string?, secret: any?, dragon: boolean? }?
): (boolean, string?, { [string]: any }?)
	local egg = Eggs.get(eggId)
	if egg == nil then
		return false, "invalidEgg", nil
	end
	local isConsole = mode == "Console"
	local isGift = mode == "Gift" or isConsole
	local isAuto = mode == "Auto"
	local count = eggCount(requestedCount, isGift)
	if isConsole and (count ~= requestedCount or (count ~= 1 and count ~= 3)) then
		return false, "invalidCount", nil
	end
	if not isPresent(player) then
		return false, "left", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	local pool = if passOverride and passOverride.pool then passOverride.pool else eggPools[egg.id]
	if pool == nil then
		return false, "invalidEgg", nil
	end
	if not isGift and not DrawService.isEggUnlocked(player, egg.id) then
		return false, "eggLocked", lockedValues(player, egg)
	end
	if not isGift and not inEggAge(player, egg) then
		return false, "wrongAge", { egg = egg.displayName, age = require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(egg.age) }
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
	if isConsole and (state.autoEnabled or state.buyBusy or PlayerData.isTradeBusy(player) or player:GetAttribute("InBattle") or player:GetAttribute("InBossRaid")) then
		return false, "busy", nil
	end
	-- nochmal ohne Warten (ein Rebirth während der Pass-Abfrage setzt den Fortschritt zurück)
	if not isGift and not DrawService.isEggUnlocked(player, egg.id) then
		return false, "eggLocked", lockedValues(player, egg)
	end
	pool = if passOverride and passOverride.pool then passOverride.pool else eggPools[egg.id]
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
	-- 20.12.2026: gekauftes Ei in der Drachenwelt (Geschenke und Pass-Eier geben weiter Dinos)
	-- 21.12.2026: Eier aus dem Shop der Drachenwelt bringen passOverride.dragon mit
	local isDragon = (not isGift and passOverride == nil and Dragons.isActive(player))
		or (passOverride ~= nil and passOverride.dragon == true and Dragons.live)
	local basePrice = egg.price * (if isDragon then Dragons.moneyFactor(egg.currency) else 1)
	local unitPrice = if isGift then 0 else Traits.discounted(basePrice, traitBonuses.packDiscount)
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
			return false, "insufficientFunds", fundsValues(egg, unitPrice, player)
		end
		count = math.max(math.min(count, free, affordable), 1)
	end
	if free < count then
		return false, "packFull", { count = count, actions = "sell,buySlots" }
	end
	local price = unitPrice * count
	if balance < price then
		return false, "insufficientFunds", fundsValues(egg, price, player)
	end

	local breakdown = buildBreakdown(player, luckPasses, companionLuck)
	if breakdown == nil then
		return false, "notLoaded", nil
	end
	local secretEgg = if passOverride then passOverride.secret else nil
	-- 18.12.2026 Secret-Ei: nur gekauftes Glück. 20.12.2026: addiert (Pass + Tränke + Max-Glück + Server-Glück)
	local boughtLuck = Luck.addFactors({ breakdown.gamepass, breakdown.potion, breakdown.maxLuck, breakdown.server })
	local cards = rollEggCards(egg, pool, count, breakdown.total, traitBonuses, player, secretEgg, boughtLuck)
	if cards == nil then
		return false, "failed", nil
	end
	if forcedVariant ~= nil then
		for _, card in cards do
			card.variant = forcedVariant
		end
	end
	if isDragon then
		-- gewürfelt wird wie beim Dino-Ei (gleiche Chancen, Pity, Glücksbalken), danach die Art durch ihren Drachen ersetzt
		for _, card in cards do
			card.dinoId = Dragons.idFor(card.dinoId) or card.dinoId
		end
	end
	markNewSpecies(player, cards)

	-- Währung weg + Dinos dazu in EINEM Schritt (alles oder nichts)
	local request: { [string]: any } = { add = toSpecs(cards, egg.id, paid) }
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
			return false, "insufficientFunds", fundsValues(egg, price, player)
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
		if isAuto then
			cooldown = math.min(cooldown :: number, finite(Draw.autoOpen.intervalSeconds, 1)) -- 21.12.2026
		end
		state.nextPackAt = math.max(now, state.nextPackAt) + (cooldown :: number)
	end
	-- Testöffnungen geben echte Dinos, aber keine Ranglistenpunkte oder dauerhaftes Extra-Glück.
	if not isConsole then
		PlayerData.incrementStat(player, "totalDraws", #uids)
		-- Bestenliste (LeaderboardService liest stats.packsOpened): +1 je Ei, gekauft und geschenkt
		PlayerData.incrementStat(player, "packsOpened", #uids)
		-- Eier statt Packs 09.12.2026: jedes Ei ist ein Glücks-Zug (Luck.luckPerDraw)
		PlayerData.addLuckDraws(player, #uids)
	end
	state.lastDrawActivity = os.clock() -- Rebirth 07.12.2026
	-- ===== Ende unteilbar =====

	deliver(player, {
		console = isConsole,
		source = if isGift then "PackReward" elseif isAuto then "Auto" else "Pack",
		egg = egg,
		cards = cards,
		uids = uids,
		isNew = isNew,
		luck = breakdown.total,
		cooldown = cooldown,
		wanted = count,
		-- Währung wurde ausgegeben: immer gleich speichern; Saison-Pass-Ei: auch (Belohnung, 16.12.2026)
		alwaysSave = price > 0 or passOverride ~= nil,
		eggName = if passOverride then passOverride.eggName else nil,
		shell = if passOverride then passOverride.shell else nil,
		passKind = if passOverride then passOverride.passKind else nil,
		dragon = isDragon,
	} :: any)
	return true, nil, nil
end

--- Nur serverintern über die freigegebene Konsole. Kein Kauf und keine öffentliche Ansage.
function DrawService.grantConsoleEgg(player: Player, eggId: string, count: number): (boolean, string?)
	local ok, code = performEggOpen(player, eggId, count, "Console", nil)
	return ok, code
end

--[[
	Gratis-Ei(er) vergeben (z. B. Saison-Pass). Wartet evtl. kurz (Gamepass-Abfrage). Ohne Kosten, ohne Kauf-Abstand,
	auch wenn das Ei gesperrt ist (Belohnung). packId = Ei-Id oder alte Pack-ID (SmallPack/BigPack/MegaPack):
	Eggs.fromLegacyPack mit dem Fortschritt des Spielers (Fossil-Ei 5 / 6 / Spezial-Ei des höchsten offenen
	Zeitalters); portalId (optional) = Zeitalter für alte Pack-IDs, nur wenn es offen ist. count 1..Packs.maxEggsPerOpen.
	Rückgabe (true) oder (false, Code) – z. B. "packFull", "invalidEgg", "notLoaded".
]]
--- dragon (21.12.2026) = im Shop der Drachenwelt gekauft: Fortschritt, Name und Inhalt der Drachenwelt.
function DrawService.grantPack(player: Player, packId: string, portalId: string?, count: number?, paid: boolean?, dragon: boolean?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "left"
	end
	local progress = if dragon then Dragons.savedProgress(PlayerData.getProfile(player)) else progressOf(PlayerData.getProfile(player))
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
	local ok, code = performEggOpen(player, egg.id, count or 1, "Gift", nil, paid, nil, if dragon then { dragon = true } else nil)
	return ok, code
end

--[[
	Meteor-Krater (15.12.2026): das BESTE Ei, das der Spieler gerade öffnen darf (höchster Ei-Bonus unter den offenen Eiern,
	Eggs.unlockedIds). Rückgabe Ei-Id oder nil (kein Profil).
]]
function DrawService.getBestEggId(player: Player): string?
	local progress = progressOf(PlayerData.getProfile(player))
	local bestId: string? = nil
	local bestBonus = -1
	for _, id in Eggs.unlockedIds(progress) do
		local bonus = Eggs.eggBonusOf(id) or 0
		if bonus > bestBonus then
			bestId, bestBonus = id, bonus
		end
	end
	return bestId
end

--[[
	16.12.2026 (Wunsch des Nutzers): höchstes offenes MÜNZ-Ei des Spielers (höchster Ei-Bonus unter den offenen Eiern mit
	kind "Coins"; dieselbe Regel zeigt die Vorschau im Client, EggPreviewController.bestCoinEggId). Rückgabe Ei-Id oder nil.
]]
function DrawService.getBestCoinEggId(player: Player, dragon: boolean?): string?
	local progress = if dragon then Dragons.savedProgress(PlayerData.getProfile(player)) else progressOf(PlayerData.getProfile(player))
	local bestId: string? = nil
	local bestBonus = -1
	for _, id in Eggs.unlockedIds(progress) do
		local info = Eggs.get(id)
		local bonus = Eggs.eggBonusOf(id) or 0
		if info ~= nil and info.kind == "Coins" and bonus > bestBonus then
			bestId, bestBonus = id, bonus
		end
	end
	return bestId
end

--[[
	Meteor-Krater (15.12.2026): ein Gratis-Ei aus dem besten offenen Ei des Spielers.
	16.12.2026 (Wunsch des Nutzers): aus dem höchsten offenen MÜNZ-Ei (getBestCoinEggId), vorher aus dem besten offenen Ei
	überhaupt (getBestEggId, also auch Fossil- und Spezial-Ei). variantId = feste Variante (z. B. "Gold"),
	nil oder "None" = ganz normal gewürfelt. Wie grantPack: Geschenk (kein Preis), Ergebnis kommt als Ei-Enthüllung zum Client.
	Rückgabe (ok, Code, eiId) – Code z. B. "packFull", "notLoaded", "invalidEgg".
]]
function DrawService.grantMeteorEgg(player: Player, variantId: string?): (boolean, string?, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "left", nil
	end
	local eggId = DrawService.getBestCoinEggId(player)
	if eggId == nil then
		return false, "invalidEgg", nil
	end
	local forced: string? = nil
	if type(variantId) == "string" and variantId ~= "None" and Variants.isValidId(variantId) then
		forced = variantId
	end
	local ok, code = performEggOpen(player, eggId, 1, "Gift", nil, nil, forced)
	return ok, code, eggId
end

---------------------------------------------------------------------------
-- Saison-Pass-Eier (16.12.2026, Wunsch des Nutzers; Vertrag mit SeasonPassService)
---------------------------------------------------------------------------

--[[
	kind "Coin" | "Fossil" | "Special" | "Premium" | "Hybrid" (Namen: Eggs.passEggs, Modelle: EggModel.buildPassEgg).
	  Coin     höchstes offenes Münz-Ei (höchster Ei-Bonus unter den offenen Eiern mit kind "Coins")
	  Fossil   höchstes offenes Fossil-Ei; noch keins offen: Fossil-Ei Platz 5 des höchsten offenen Zeitalters
	  Special  Spezial-Ei (Platz 7) des höchsten offenen Zeitalters (auch wenn es noch gesperrt ist)
	  Premium  höchstes offenes Ei überhaupt (wie getBestEggId)
	  Hybrid   garantierter Hybrid: mindestens ein Elternteil liegt im Pool des höchsten offenen Eis; Seltenheit mit
	           derselben Formel wie das Ei (Glück × luckMultiplier, Deckel, Secret nur im Spezial-Ei). Hat das Ei keinen
	           passenden Hybriden: das nächstbeste offene Ei (absteigender Ei-Bonus, also frühere Eier/Zeitalter).
	Alle gratis, normale Enthüllung beim Spieler (Draw.Result, source "PackReward").
]]
local PASS_KINDS: { [string]: boolean } = { Coin = true, Fossil = true, Special = true, Premium = true, Hybrid = true }

local function passName(kind: string): string
	local def = if type(Eggs.passEggs) == "table" then Eggs.passEggs[kind] else nil
	return if def and type(def.displayName) == "string" then def.displayName else kind
end

local function byBonus(x: any, y: any): boolean
	return (Eggs.eggBonusOf(x.id) or 0) > (Eggs.eggBonusOf(y.id) or 0)
end

--- Offene Eier mit Pool, bestes zuerst (höchster Ei-Bonus). eggKind filtert ("Coins"/"Fossils"/"Special").
local function openEggsByBonus(progress: any, eggKind: string?): { any }
	local list = {}
	for _, id in Eggs.unlockedIds(progress) do
		local info = Eggs.get(id)
		if info ~= nil and eggPools[id] ~= nil and (eggKind == nil or info.kind == eggKind) then
			table.insert(list, info)
		end
	end
	table.sort(list, byBonus)
	return list
end

--- Hybride, bei denen mindestens ein Elternteil im (Server-)Pool des Eis liegt, nach Seltenheit. Nur Seltenheiten,
--- die in diesem Ei ziehbar sind (Packs.isRarityAllowed: Secret nur im Spezial-Ei). Rückgabe Pool und Anzahl.
local function hybridPoolOf(egg: any): ({ [string]: { string } }, number)
	local inEgg: { [string]: boolean } = {}
	for _, id in eggPoolOrder[egg.id] or egg.pool do
		inEgg[id] = true
	end
	local pool: { [string]: { string } } = {}
	for _, rarityId in Rarities.ids do
		pool[rarityId] = {}
	end
	local count = 0
	for _, hybrid in Hybrids.list do
		if inEgg[hybrid.parents[1]] or inEgg[hybrid.parents[2]] then
			local rarity = GameData.getRarity(hybrid.id)
			if rarity ~= nil and pool[rarity] ~= nil and Packs.isRarityAllowed(rarity, egg) then
				table.insert(pool[rarity], hybrid.id)
				count += 1
			end
		end
	end
	for _, list in pool do
		table.sort(list)
	end
	return pool, count
end

--- Ei, aus dessen Pool das Hybrid-Ei kommt, und der Hybrid-Pool (nil = keiner gefunden).
local function hybridSource(progress: any): (any, { [string]: { string } }?)
	local candidates = openEggsByBonus(progress, nil)
	-- Sicherung: alle Eier, bestes zuerst (kommt mit den heutigen Daten nie vor, jedes Ei hat Hybride)
	local rest = table.clone(Eggs.list)
	table.sort(rest, byBonus)
	for _, list in { candidates, rest } do
		for _, info in list do
			if eggPools[info.id] ~= nil then
				local pool, count = hybridPoolOf(info)
				if count > 0 then
					return info, pool
				end
			end
		end
	end
	return nil, nil
end

--- Echtes Ei einer Pass-Art für diesen Spieler (und beim Hybrid-Ei den Hybrid-Pool). Wartet nie.
local function passEggFor(player: Player, kind: string, dragon: boolean?): (any, { [string]: { string } }?)
	local progress = if dragon then Dragons.savedProgress(PlayerData.getProfile(player)) else progressOf(PlayerData.getProfile(player))
	if kind == "Coin" then
		return openEggsByBonus(progress, "Coins")[1] or Eggs.get("Trias_1"), nil
	elseif kind == "Fossil" then
		return openEggsByBonus(progress, "Fossils")[1] or Eggs.at(Eggs.highestOpenAge(progress), 5), nil
	elseif kind == "Special" then
		return Eggs.at(Eggs.highestOpenAge(progress), 7), nil
	elseif kind == "Premium" then
		return openEggsByBonus(progress, nil)[1] or Eggs.get("Trias_1"), nil
	elseif kind == "Hybrid" then
		if dragon then -- 21.12.2026: Hybrid-Drachen der höchsten offenen Insel, Seltenheit nach dem höchsten offenen Ei
			local egg = openEggsByBonus(progress, nil)[1] or Eggs.get("Trias_1")
			local inEgg: { [string]: boolean } = {} -- 22.12.2026: dazu die Fusions-Hybride mit einem Elternteil in diesem Ei
			for _, id in eggPoolOrder[egg.id] or egg.pool do
				inEgg[id] = true
			end
			return egg, Dragons.hybridPool(egg.age, inEgg, function(rarityId: string): boolean
				return Packs.isRarityAllowed(rarityId, egg)
			end)
		end
		return hybridSource(progress)
	end
	return nil, nil
end

--- Normale Chancen (Glück 1) des Eis, das der Spieler bei dieser Art jetzt bekäme (MonetizationService/Odds):
--- Ei-ID, { [Seltenheit] = Chance }. nil, wenn es kein Ei gibt.
function DrawService.passEggOdds(player: Player, kind: string, dragon: boolean?): (string?, { [string]: number }?)
	local egg, pool = passEggFor(player, kind, dragon)
	if egg == nil or (kind == "Hybrid" and pool == nil) then
		return nil, nil
	end
	local odds = Packs.eggOdds(1, egg, pool, nil)
	return egg.id, odds
end

--[[
	Saison-Pass: ein Gratis-Ei der Art kind öffnen (normale Enthüllung wie gekauft). Wartet evtl. kurz (Gamepass-Abfrage).
	Rückgabe (true) oder (false, Code): "inventoryFull" (nichts vergeben, Stufe bleibt abholbar), "notReady" (Profil
	nicht geladen / Spieler weg), "failed" (unbekannte Art oder Fehler).
]]
--- dragon (21.12.2026): Ei aus einem Paket, das im Shop der Drachenwelt gekauft wurde (Hybrid: Config/Dragons.hybridPool).
function DrawService.grantPassEgg(player: Player, kind: string, dragon: boolean?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not isPresent(player) then
		return false, "notReady"
	end
	if type(kind) ~= "string" or not PASS_KINDS[kind] then
		return false, "failed"
	end
	if not PlayerData.isLoaded(player) then
		return false, "notReady"
	end
	if PlayerData.getFreeSlots(player) <= 0 then
		return false, "inventoryFull"
	end
	local isDragon = dragon == true and Dragons.live
	local egg, hybridPool = passEggFor(player, kind, isDragon)
	if egg == nil or (kind == "Hybrid" and hybridPool == nil) then
		warn(`[DrawService] Pass-Ei {kind} für {player.Name}: kein Ei gefunden`)
		return false, "failed"
	end
	local override = {
		pool = hybridPool,
		eggName = if kind == "Hybrid" then passName(kind) else nil,
		shell = if kind == "Hybrid" then "Hybrid" else nil,
		passKind = if isDragon and kind ~= "Hybrid" then nil else kind,
		dragon = isDragon,
	}
	local ok, code = performEggOpen(player, egg.id, 1, "Gift", nil, nil, nil, override)
	if ok then
		return true, nil
	end
	if code == "packFull" or code == "inventoryFull" then
		return false, "inventoryFull"
	end
	if code == "notLoaded" or code == "left" then
		return false, "notReady"
	end
	return false, "failed"
end

--[==[
	18.12.2026 Secret-Eier (Robux, Config/SecretEggs): count Eier des Secret-Eis eggId öffnen (normale Enthüllung).
	Die Dinos kommen in den Tresor (paid). Werte/Varianten wie im Basis-Ei SecretEggs.baseEgg (Gletscherkaiser-Ei),
	aus dessen Pool die 4 festen Dinos stammen. Aufrufer: MonetizationService.ShopPacks (je Ei count = 1).
	Rückgabe (true) oder (false, Code): "inventoryFull" (nichts vergeben, später nochmal), "notReady" (Profil nicht
	geladen / Spieler weg / Secret-Dino fehlt in Data), "invalidEgg", "failed".
]==]
-- dragon (21.12.2026): im Shop der Drachenwelt gekauft -> gleiche Chancen, jede Art als ihr Drache
function DrawService.grantSecretEggs(player: Player, count: number?, eggId: string, dragon: boolean?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not isPresent(player) then
		return false, "notReady"
	end
	local secret = if type(eggId) == "string" then SecretEggs.byId[eggId] else nil
	if secret == nil then
		return false, "invalidEgg"
	end
	if not PlayerData.isLoaded(player) then
		return false, "notReady"
	end
	local problems = SecretEggs.validate(GameData)
	if #problems > 0 then
		warn(`[DrawService] Secret-Ei {eggId} noch nicht bereit: {table.concat(problems, "; ")}`)
		return false, "notReady"
	end
	local n = math.clamp(math.floor(finite(count, 1)), 1, math.max(math.floor(finite(Packs.maxEggsPerOpen, 10)), 1))
	if PlayerData.getFreeSlots(player) < n then
		return false, "inventoryFull"
	end
	local base = Eggs.get(SecretEggs.baseEgg)
	if base == nil then
		warn(`[DrawService] Secret-Ei: Basis-Ei {SecretEggs.baseEgg} fehlt`)
		return false, "failed"
	end
	local pool: { [string]: { string } } = {}
	for _, slot in SecretEggs.slots do
		local rarity = SecretEggs.rarityOfSlot[slot]
		pool[rarity] = pool[rarity] or {}
		table.insert(pool[rarity], secret[slot])
	end
	local override = {
		pool = pool,
		eggName = secret.displayName,
		shell = "Secret_" .. secret.model,
		passKind = "Secret",
		secret = secret,
		dragon = dragon == true,
	}
	local ok, code = performEggOpen(player, base.id, n, "Gift", nil, true, nil, override)
	if ok then
		return true, nil
	end
	if code == "packFull" or code == "inventoryFull" then
		return false, "inventoryFull"
	end
	if code == "notLoaded" or code == "left" then
		return false, "notReady"
	end
	return false, "failed"
end

--[==[
	21.12.2026 Weihnachts-Ei (Config/Christmas.egg): ist alles da (5 Dinos mit Werten, Seltenheit und Modell)?
	ChristmasService verkauft Eier nur, wenn das true ist.
]==]
--- world (22.12.2026) = "dino" | "dragon": welches der beiden Weihnachts-Eier (Christmas.eggFor).
local christmasReady: { [string]: boolean } = {}
function DrawService.christmasEggReady(world: string?): boolean
	local christmasEgg = ChristmasConfig.eggFor(world)
	if christmasReady[christmasEgg.id] then
		return true
	end
	local total = 0
	for _, entry in christmasEgg.dinos do
		local ok, rarity = pcall(GameData.getRarity, entry.id)
		if not ok or rarity ~= entry.rarity or not Config.Dinos.isValidId(entry.id) then
			return false
		end
		if entry.strength ~= "highest" and Eggs.get(entry.strength) == nil then
			return false
		end
		total += entry.percent
	end
	christmasReady[christmasEgg.id] = math.abs(total - 100) < 0.01
	return christmasReady[christmasEgg.id]
end

--[==[
	21.12.2026 Weihnachts-Ei: count Eier öffnen (normale Enthüllung, Varianten wie jedes andere Ei). Feste Chancen aus
	Christmas.rollEgg, Glück ändert daran nichts. Die Dinos kommen in den Tresor (paid) und überleben den Rebirth.
	Herkunfts-Ei (Stärke): "highest" = Spezial-Ei des höchsten offenen Zeitalters, sonst eine feste Ei-Id. Danach wachsen sie mit (ProfileOps).
	Kostet hier nichts; Bezahlen und Zurückgeben macht der Aufrufer (ChristmasService.openEggs).
	world (22.12.2026, Wunsch des Nutzers): "dragon" = Ei der Drachenwelt mit 5 Drachen, Stärke nach der höchsten offenen
	Drachen-Insel; sonst das Dino-Ei.
	Rückgabe (true) oder (false, Code): "inventoryFull", "notReady", "failed".
]==]
function DrawService.grantChristmasEggs(player: Player, count: number?, world: string?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not isPresent(player) or not PlayerData.isLoaded(player) then
		return false, "notReady"
	end
	local christmasEgg = ChristmasConfig.eggFor(world)
	if not DrawService.christmasEggReady(world) then
		warn(`[DrawService] Weihnachts-Ei {christmasEgg.id} noch nicht bereit (Config/Christmas und Data prüfen)`)
		return false, "notReady"
	end
	local n = math.clamp(math.floor(finite(count, 1)), 1, math.max(math.floor(finite(Packs.maxEggsPerOpen, 10)), 1))
	if PlayerData.getFreeSlots(player) < n then
		return false, "inventoryFull"
	end
	local limited = getService("LimitedService")
	local base = if limited then Eggs.get(limited.eggFor(player, world == "dragon")) else nil
	if base == nil then
		return false, "failed"
	end
	local pool: { [string]: { string } } = {}
	for _, entry in christmasEgg.dinos do
		pool[entry.rarity] = pool[entry.rarity] or {}
		table.insert(pool[entry.rarity], entry.id)
	end
	local override = {
		pool = pool,
		eggName = christmasEgg.displayName,
		shell = "Secret_" .. christmasEgg.model,
		passKind = "Secret",
		dragon = world == "dragon",
		secret = {
			roll = function(value: number): (string, string, string)
				local entry = ChristmasConfig.rollEgg(value, christmasEgg)
				return entry.id, entry.rarity, if entry.strength == "highest" then base.id else entry.strength
			end,
		},
	}
	local ok, code = performEggOpen(player, base.id, n, "Gift", nil, true, nil, override)
	if ok then
		return true, nil
	end
	if code == "packFull" or code == "inventoryFull" then
		return false, "inventoryFull"
	end
	if code == "notLoaded" or code == "left" then
		return false, "notReady"
	end
	return false, "failed"
end

--[[
	Saison-Pass: welches Ei man jetzt bekäme (nur Anzeige, wartet nie).
	Rückgabe { eggId: string?, displayName: string, shell: string, passName: string, sourceEggName: string? }.
	eggId = echtes Ei (beim Hybrid-Ei: das Ei, aus dessen Pool die Eltern kommen), displayName = Name für die Anzeige
	(echter Ei-Name; Hybrid: "Hybrid-Ei"), shell = Art für EggModel.buildPassEgg(shell, eggId).
]]
function DrawService.getPassEggPreview(player: Player, kind: string): { [string]: any }
	local key = if type(kind) == "string" and PASS_KINDS[kind] then kind else nil
	if key == nil then
		return { eggId = nil, displayName = "Egg", shell = tostring(kind), passName = "Egg" }
	end
	local egg: any = nil
	if typeof(player) == "Instance" and player:IsA("Player") then
		local ok, found = pcall(passEggFor, player, key)
		egg = if ok then found else nil
	end
	return {
		eggId = if egg then egg.id else nil,
		displayName = if key == "Hybrid" or egg == nil then passName(key) else egg.displayName,
		shell = key,
		passName = passName(key),
		sourceEggName = if egg then egg.displayName else nil,
	}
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

--[[
	16.12.2026 (Wunsch des Nutzers): Auto Open nur, solange der Spieler beim Ei steht. Kauf-Punkte der Tribüne sind
	ProximityPrompts mit Attribut LobbyAction "EggBuy" und PackId = Ei-ID (MapService/Regions/LobbyDetail/EggDisplays).
	Sie werden je Ei gemerkt; fehlt einer, sucht der Server höchstens alle 15 s neu. Wartet nie.
]]
local EGG_PROMPT_ACTION = "EggBuy"
local eggAnchors: { [string]: { BasePart } } = {}
local anchorsScannedAt = -math.huge

local function scanEggAnchors()
	anchorsScannedAt = os.clock()
	table.clear(eggAnchors)
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("ProximityPrompt") and inst:GetAttribute("LobbyAction") == EGG_PROMPT_ACTION then
			local id = inst:GetAttribute("PackId") or inst:GetAttribute("EggId")
			local parent = inst.Parent
			if type(id) == "string" and parent ~= nil and parent:IsA("BasePart") then
				local list = eggAnchors[id]
				if list == nil then
					list = {}
					eggAnchors[id] = list
				end
				table.insert(list :: { BasePart }, parent)
			end
		end
	end
end

local function anchorsOf(eggId: string): { BasePart }
	local list = eggAnchors[eggId]
	local valid = list ~= nil and #list > 0
	if valid then
		for _, part in list :: { BasePart } do
			if not part:IsDescendantOf(workspace) then
				valid = false
				break
			end
		end
	end
	if not valid and os.clock() - anchorsScannedAt >= 15 then
		scanEggAnchors()
		list = eggAnchors[eggId]
	end
	return list or {}
end

--- Abstand der Figur zum nächsten Kauf-Punkt des Eis (Studs). nil = kein Kauf-Punkt bekannt (Map fehlt: keine
--- Prüfung). math.huge = keine lebende Figur (Tod, Respawn).
local function distanceToEgg(player: Player, eggId: string): number?
	local anchors = anchorsOf(eggId)
	if #anchors == 0 then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return math.huge
	end
	local best = math.huge
	for _, part in anchors do
		best = math.min(best, (part.Position - (root :: BasePart).Position).Magnitude)
	end
	return best
end

local function nearEgg(player: Player, eggId: string): boolean
	local distance = distanceToEgg(player, eggId)
	return distance == nil or distance <= (tonumber(Draw.autoOpen.maxEggDistance) or 20)
end

--- 22.12.2026 (Wunsch des Nutzers): Auto Open zeigt jedes Ei; das nächste kauft der Server erst, wenn der Client die
--- Show fertig meldet (AutoShown), spätestens nach so vielen Sekunden. Der Kauf-Abstand (nextPackAt) gilt weiter.
local AUTO_SHOWN_TIMEOUT = 45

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
		-- 16.12.2026 (Wunsch des Nutzers): vom Ei weggelaufen, gestorben, teleportiert oder anderes Zeitalter: stoppen
		state = states[player]
		if state == nil or state.autoToken ~= token or not state.autoEnabled then
			return
		end
		if not nearEgg(player, state.autoEgg or "") then
			stopAuto(player, "autoStoppedAway")
			return
		end

		state.autoShown = false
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

		if ok then
			local deadline = os.clock() + AUTO_SHOWN_TIMEOUT
			while not state.autoShown and os.clock() < deadline do
				task.wait(0.05)
				if states[player] ~= state or state.autoToken ~= token or not state.autoEnabled then
					return
				end
			end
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
		notify(player, "wrongAge", { egg = egg.displayName, age = require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(egg.age) })
		sendAutoState(player, nil)
		return
	end
	-- 16.12.2026 (Wunsch des Nutzers): Auto Open startet nur beim Ei (auch aus dem Shop)
	if not nearEgg(player, egg.id) then
		notify(player, "autoNeedEgg")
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
		buyBusy = false, -- 16.12.2026
	}
	-- 16.12.2026 (Wunsch des Nutzers): Tod / neue Figur (Respawn, Teleport mit neuer Figur) beendet Auto Open
	player.CharacterRemoving:Connect(function()
		stopAuto(player, "autoStoppedAway")
	end)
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
	if not Net.rateLimit(player, "Draw.SetAutoOpen", 4) then
		-- 21.12.2026: der Knopf schaltet sofort um; bei zu schnellem Klicken den echten Zustand zurückmelden
		if states[player] ~= nil then
			sendAutoState(player, nil)
		end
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

--- Draw.AutoShown(): das letzte Auto-Ei ist fertig gezeigt (autoLoop wartet darauf).
local function handleAutoShown(player: Player)
	if not Net.rateLimit(player, "Draw.AutoShown", 4) then
		return
	end
	local state = states[player]
	if state ~= nil and state.autoEnabled then
		state.autoShown = true
	end
end

--- Draw.BuyPack(eggId, count?): count 1 (Standard) oder 3 (Triple Open).
local function handleBuyPack(player: Player, eggId: any, count: any)
	if player:GetAttribute("InBossRaid") then return end
	if not Net.rateLimit(player, "Draw.BuyPack", 4) then
		notify(player, "tooFast")
		return
	end
	local buyState = states[player]
	if type(eggId) ~= "string" or buyState == nil then
		return
	end
	-- 16.12.2026 (Wunsch des Nutzers, Doppel-Öffnen): eine Anfrage nach der anderen. Kommt eine zweite, während die
	-- erste noch läuft (z. B. auf die Gamepass-Abfrage wartet), wird sie still verworfen. Der Kauf-Abstand
	-- (nextPackAt) gilt danach wie bisher.
	if buyState.buyBusy then
		return
	end
	-- Kein Kauf von Hand, solange Auto Open läuft (der Client sperrt das auch; hier für alle Wege)
	if buyState.autoEnabled then
		notify(player, "autoRunning")
		return
	end
	buyState.buyBusy = true
	-- Welle E 08.12.2026: Kauf läuft -> Rebirth gesperrt (DrawService.isDrawing), auch während der Prüfungen
	-- vor dem eigentlichen Öffnen (Sicherheit: kein Reset mitten im Kauf)
	markDrawActivity(player)
	local callOk, ok, code, values = pcall(performEggOpen, player, eggId, count, "Buy", nil)
	buyState.buyBusy = false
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
	remotes.AutoShown = Net.event(SYSTEM, "AutoShown")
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
	remotes.AutoShown.OnServerEvent:Connect(handleAutoShown)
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
