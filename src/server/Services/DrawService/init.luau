--!strict
--[[
	DrawService (Agent 15) – Karten ziehen, Glück, Auto Open, Packs, Server-Ansagen.

	Der SERVER entscheidet alles: Cooldown, Seltenheit, Dino, Variante, Glück, Preis.
	Der Client schickt nur Wünsche ("ziehe im Kreide-Portal") und zeigt Ergebnisse an.

	Ablauf eines Zugs (performDraw):
	  1. Eingaben prüfen (Portal, Profil geladen).
	  2. Gamepässe und Begleiter-Glück holen (darf warten).
	  3. AB HIER OHNE WARTEN (unteilbar): Cooldown, freie Plätze, Glück, Würfeln,
	     Data.addDinos, Cooldown weiterschalten. Zwei Anfragen können sich nicht überholen.
	  4. Ergebnis an den Client, Ansage, bei Episch und seltener sofort speichern.

	Würfeln: Seltenheit (mit Glück) -> Dino aus dem Portal-Pool dieser Seltenheit ->
	Variante (unabhängig, feste Chancen, KEIN Glück). Zufall: Random.new() auf dem Server.

	Öffentliche Funktionen (Vertrag docs/SCHNITTSTELLEN.md):
	  DrawService.getTotalLuck(player): number
	  DrawService.getLuckBreakdown(player): { ... }
	Zusätzlich:
	  DrawService.getOdds(player, portalId)        Chancen-Tabelle (wie Remote GetOdds)
	  DrawService.grantPack(player, packId, portalId?) Gratis-Pack (z. B. Saison-Pass), wartet
	  DrawService.setEventActive(eventId, active)  Event-Glück an/aus (Luck.eventMultipliers)
	  DrawService.stopAutoOpen(player), DrawService.isAutoOpenRunning(player)
	  DrawService.getDinoName(dinoId)
	  DrawService.refreshPlayer(player)            Glück + Zieh-Zustand neu schicken (fast-paced 07.12.2026)
	  DrawService.isPortalUnlocked(player, portalId) Welt offen? (Rebirth/Welten 07.12.2026, Config/Worlds.luau)
	  DrawService.isDrawing(player)                Zug/Pack/Auto Open läuft gerade (RebirthService sperrt dann)
	Rebirth/Welten 07.12.2026: Ziehen, Auto Open und Packs nur an offenen Portalen (Code "portalLocked"),
	Prüfung vor dem Warten UND im unteilbaren Teil (ein Rebirth dazwischen setzt die Welten zurück).
	mega fast-paced 08.12.2026: Etappen. Jede Welt hat 3 Etappen mit eigenem Pool (Config/Worlds.luau stages,
	Heim-Arten + geliehene). portalId darf eine Etappen-ID ("Jura_2") ODER eine Welt-ID sein; eine Welt-ID zieht
	in der höchsten offenen Etappe dieser Welt (resolvePortal). Jeder Zug am Portal (manuell und Auto Open, nicht
	Packs) zählt als Glücks-Zug (Data.addLuckDraws, +1 pro Zug; Luck.luckPerDraw). Result trägt portal (Welt),
	stage und stageName. Chancen-Anzeige markiert Seltenheiten am Deckel (capped, "1 zu N (Höchstwert)").
	fast-paced 07.12.2026: Gratis-Zeit-Boosts (PlaytimeService) wirken wie die Gamepässe "Luck2x"/"FastOpen"
	(hasPassOrBoost), ohne zu stapeln. Doku: docs/systeme/PlaytimeRewards.md.
	Shop-Ausbau 08.12.2026: Glück stapelt multiplikativ (Luck.compute, Reihenfolge Luck.stacking.order).
	Der Gratis-Boost "2× Glück" ist dort ein EIGENER Faktor (stapelt mit dem Glück-Pass). Neu:
	  DrawService.getLuckInputs(player)            Eingaben für Luck.compute (für die Chancen vor dem Kauf), kann warten
	Glück-Pässe 2×/3× (höchster zählt), Trank-Stufen ×2/×5/×10 (höchste zählt), Max-Glück, Server-Glück
	(MonetizationService.getServerLuck). Aufschlüsselung mit activeBoosts für die HUD-Leiste.
	Welle B 08.12.2026 (10 Packs, Config/Packs.luau, Economy.packs): 7 Münzen-Packs (Stufe 1–7, fester Pool der Stufe
	= Etappen bis maxStage, keine Portalwahl, Etappen-Sperre nur mit Packs.requireStageUnlocked) und 3 Spezial-Packs
	gegen Fossilien (Etappe wählbar). Pack-Karten: Packs.rarityProbabilities (Glück × luckMultiplier, Deckel ×
	capMultiplier). Kauf unteilbar über Data.exchange (spendCoins bzw. spend). stats.packsOpened +1 pro Pack.
	Neu: Remote Draw.GetPacks (Function) mit der Shop-Liste (docs/systeme/Draw.md 6).

	Remotes und Felder: docs/systeme/Draw.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigModule = Shared:WaitForChild("Config")
local Config: any = require(ConfigModule :: ModuleScript)
local Packs: any = require(ConfigModule:WaitForChild("Packs") :: ModuleScript)
-- Zeitlich limitierte Dinos (Haken, Fehler-Runde B 07.12.2026). Liste ist leer = keine Wirkung.
local Limited: any = require(ConfigModule:WaitForChild("Limited") :: ModuleScript)
-- Rebirth/Welten 07.12.2026: nur freigeschaltete Portale (profile.worlds.unlocked, Config/Worlds.luau).
local Worlds: any = require(ConfigModule:WaitForChild("Worlds") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Traits (Seltenheit/Varianten relativ, Pack-Rabatt), direkt laden.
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
local Portals = Config.Portals
local Draw = Config.Draw
local Dinos = Config.Dinos
local Hybrids = Config.Hybrids
local Economy = Config.Economy

local SYSTEM = "Draw"

local DrawService = {}

---------------------------------------------------------------------------
-- Zustand (nur im Arbeitsspeicher des Servers)
---------------------------------------------------------------------------

type PlayerState = {
	--- os.clock()-Zeit, ab der der nächste Zug erlaubt ist (minus Toleranz).
	nextDrawAt: number,
	--- os.clock()-Zeit, ab der der nächste Pack-Kauf erlaubt ist.
	nextPackAt: number,
	autoEnabled: boolean,
	autoPortal: string?,
	--- Wird bei jedem Start/Stopp von Auto Open erhöht; alte Schleifen beenden sich daran.
	autoToken: number,
	lastLuckSignature: string?,
	luckSending: boolean,
	--- fast-paced 07.12.2026: zuletzt geschickter Boost-Zustand (State-Nachricht), Ablauf erkennen.
	lastBoostSignature: string?,
	--- Rebirth 07.12.2026: os.clock() des letzten Zugs/Packs (DrawService.isDrawing).
	lastDrawActivity: number,
}

local states: { [Player]: PlayerState } = {}
local passCache: { [Player]: { [string]: { value: boolean, at: number } } } = {}
local activeEvents: { [string]: boolean } = {}
--- pools[portalId][rarityId] = { dinoId, ... }
local pools: { [string]: { [string]: { string } } } = {}
--- Welle B 08.12.2026: Stufen-Pools der Münzen-Packs, packPools[packId][rarityId] = { dinoId, ... }.
--- Bewusst getrennt von `pools`: eine Pack-ID darf nie als Portal für Gratis-Züge gelten (resolvePortal).
local packPools: { [string]: { [string]: { string } } } = {}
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

--- Welle B 08.12.2026: Welt (Portal-ID) einer Art für die Anzeige, nil für Unbekannte und Hybride.
local function cardWorld(dinoId: string): string?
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

---------------------------------------------------------------------------
-- Welten-Sperre (Rebirth/Welten 07.12.2026, Config/Worlds.luau)
---------------------------------------------------------------------------

--- So lange nach einem Zug/Pack gilt der Spieler als "zieht gerade" (Rebirth wird abgelehnt).
local DRAW_BUSY_SECONDS = 2

--- true, wenn das Portal für diesen Spieler offen ist. Wartet nie. Ohne geladenes Profil: false.
function DrawService.isPortalUnlocked(player: Player, portalId: string): boolean
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return false
	end
	return Worlds.isUnlockedInProfile(profile, portalId)
end

--- Anzeigename eines Portals oder einer Etappe ("Jura II").
local function portalLabel(portalId: string): string
	if Worlds.isStage(portalId) then
		return Worlds.stageName(portalId)
	end
	local def = Portals.get(portalId)
	return if def then def.displayName else portalId
end

--- Rebirth-Zahl des Spielers (Schwellen skalieren damit, mega fast-paced 08.12.2026).
local function rebirthsOf(player: Player?): number
	local profile = if player then PlayerData.getProfile(player) else nil
	local record = if type(profile) == "table" then profile.rebirth else nil
	return if type(record) == "table" then math.max(math.floor(tonumber(record.count) or 0), 0) else 0
end

--- Werte für die Meldung "portalLocked" ({portal}, {luck}). Schwelle mit der Rebirth-Zahl des Spielers.
local function lockedValues(portalId: string, player: Player?): { [string]: any }
	return {
		portal = portalLabel(portalId),
		luck = Luck.formatInteger(Worlds.getThreshold(portalId, rebirthsOf(player))),
		portalId = portalId,
	}
end

local function markDrawActivity(player: Player)
	local state = states[player]
	if state then
		state.lastDrawActivity = os.clock()
	end
end

--- true, solange ein Zug, ein Pack oder Auto Open läuft (für RebirthService). Wartet nie.
function DrawService.isDrawing(player: Player): boolean
	local state = states[player]
	if state == nil then
		return false
	end
	return state.autoEnabled or (os.clock() - state.lastDrawActivity) < DRAW_BUSY_SECONDS
end

---------------------------------------------------------------------------
-- Kartenpools pro Portal und Seltenheit
---------------------------------------------------------------------------

local limitedSignature = ""

--- Baut die Pools aller Portale. Zeitlich limitierte Dinos (Config/Limited.luau) nur, solange ihr
--- Zeitraum läuft (Serverzeit os.time(), UTC).
local function buildPools()
	local now = os.time()
	limitedSignature = Limited.signature(now)
	for _, portal in Portals.list do
		local byRarity: { [string]: { string } } = {}
		for _, rarityId in Rarities.ids do
			byRarity[rarityId] = {}
		end
		local seen: { [string]: boolean } = {}

		local function add(id: string)
			if seen[id] then
				return
			end
			local rarity = GameData.getRarity(id)
			if rarity == nil or byRarity[rarity] == nil then
				warn(`[DrawService] Dino '{id}' (Portal {portal.id}) hat keine gültige Seltenheit – nicht im Pool.`)
				return
			end
			seen[id] = true
			table.insert(byRarity[rarity], id)
		end

		for _, id in portal.dinoIds do
			if Limited.isAvailable(id, now) then
				add(id)
			end
		end
		-- Limitierte Dinos, die in ihrem Zeitraum zusätzlich in diesem Portal liegen
		for id in Limited.dinos do
			for _, extraPortal in Limited.extraPortals(id, now) do
				if extraPortal == portal.id then
					add(id)
				end
			end
		end
		-- Fehler-Runde C (docs/ABGLEICH.md V4): Fantasy-Dinos (Portals.fantasyDinoIds, Data.getFantasyPool)
		-- entfernt. Mythisch und Secret sind echte Dinos aus dinoIds.

		for rarityId, list in byRarity do
			table.sort(list)
			if #list == 0 then
				warn(`[DrawService] Portal {portal.id} hat keine Dinos der Seltenheit {rarityId} – Zug fällt auf die nächsthäufigere Seltenheit zurück.`)
			end
		end
		pools[portal.id] = byRarity
	end

	-- mega fast-paced 08.12.2026: ein Pool pro Etappe (Heim-Arten + geliehene). Limitierte Dinos mit
	-- Zusatz-Portal = Welt liegen in allen drei Etappen dieser Welt (oder nur in der genannten Etappe).
	for _, stage in Worlds.stages do
		local byRarity: { [string]: { string } } = {}
		for _, rarityId in Rarities.ids do
			byRarity[rarityId] = {}
		end
		local seen: { [string]: boolean } = {}
		local function add(id: string)
			if seen[id] then
				return
			end
			local rarity = GameData.getRarity(id)
			if rarity == nil or byRarity[rarity] == nil then
				warn(`[DrawService] Dino '{id}' (Etappe {stage.id}) hat keine gültige Seltenheit – nicht im Pool.`)
				return
			end
			seen[id] = true
			table.insert(byRarity[rarity], id)
		end
		for _, id in Worlds.getPool(stage.id) do
			if Limited.isAvailable(id, now) then
				add(id)
			end
		end
		for id in Limited.dinos do
			for _, extraPortal in Limited.extraPortals(id, now) do
				if extraPortal == stage.world or extraPortal == stage.id then
					add(id)
				end
			end
		end
		for rarityId, list in byRarity do
			table.sort(list)
			if #list == 0 then
				warn(`[DrawService] Etappe {stage.id} hat keine Dinos der Seltenheit {rarityId} – Zug fällt auf die nächsthäufigere Seltenheit zurück.`)
			end
		end
		pools[stage.id] = byRarity
	end

	-- Welle B 08.12.2026: Stufen-Pools der Münzen-Packs = Vereinigung der Etappen-Pools bis maxStage (schon
	-- nach Limited gefiltert). Limitierte Dinos mit Zusatz-Portal kommen über die Etappen-Pools mit.
	table.clear(packPools)
	for _, pack in Packs.list() do
		if Packs.isValid(pack) and Packs.hasTierPool(pack) then
			local byRarity: { [string]: { string } } = {}
			for _, rarityId in Rarities.ids do
				byRarity[rarityId] = {}
			end
			local seen: { [string]: boolean } = {}
			for _, stageId in Packs.getPoolStages(pack) do
				local stagePool = pools[stageId]
				if stagePool then
					for rarityId, list in stagePool do
						local target = byRarity[rarityId]
						if target then
							for _, id in list do
								if not seen[id] then
									seen[id] = true
									table.insert(target, id)
								end
							end
						end
					end
				end
			end
			for _, list in byRarity do
				table.sort(list)
			end
			packPools[pack.id] = byRarity
		end
	end
end

--[[
	mega fast-paced 08.12.2026: Welt-ID -> höchste offene Etappe dieser Welt (gesperrte Welt: ihre Etappe I, damit
	die Sperr-Meldung kommt). Etappen-IDs und andere Portale (Event) bleiben. nil = kein Pool.
	Wartet nie.
]]
local function resolvePortal(player: Player?, portalId: any): string?
	if type(portalId) ~= "string" then
		return nil
	end
	local id = portalId
	if Worlds.enabled and not Worlds.isStage(id) and Worlds.indexOf(id) ~= nil then
		local profile = if player then PlayerData.getProfile(player) else nil
		local best = if profile then Worlds.bestStage(Worlds.unlockedInProfile(profile), id) else nil
		id = best or Worlds.toStage(id) or id
	end
	if pools[id] == nil then
		return nil
	end
	return id
end

--- Dino aus einem Pool (Seltenheit -> Arten). Ist der Pool einer Seltenheit leer, die nächsthäufigere Seltenheit.
--- Rückgabe: (dinoId, tatsächliche Seltenheit) oder (nil, Seltenheit).
--- Welle B 08.12.2026: auch für die Stufen-Pools der Münzen-Packs.
local function pickFromPool(byRarity: { [string]: { string } }?, rarityId: string): (string?, string)
	local def = Rarities.get(rarityId)
	if byRarity == nil or def == nil then
		return nil, rarityId
	end
	for order = def.order, 1, -1 do
		local id = Rarities.list[order].id
		local list = byRarity[id]
		if list and #list > 0 then
			return list[rng:NextInteger(1, #list)], id
		end
	end
	return nil, rarityId
end

--- Dino aus dem Pool eines Portals bzw. einer Etappe (wie pickFromPool).
local function pickDino(portalId: string, rarityId: string): (string?, string)
	return pickFromPool(pools[portalId], rarityId)
end

--- Chancen so, wie sie in einem Pool wirklich wirken (leere Pools fallen auf die nächsthäufigere
--- Seltenheit zurück). Für ehrliche Anzeige. Welle B 08.12.2026: Pool als Tabelle (auch Pack-Pools).
local function effectiveFromPool(byRarity: { [string]: { string } }?, probabilities: { [string]: number }): { [string]: number }
	local result: { [string]: number } = {}
	for _, rarity in Rarities.list do
		result[rarity.id] = 0
	end
	for index = #Rarities.list, 1, -1 do
		local id = Rarities.list[index].id
		local p = probabilities[id] or 0
		local target = id
		if byRarity then
			for order = index, 1, -1 do
				local candidate = Rarities.list[order].id
				local list = byRarity[candidate]
				if list and #list > 0 then
					target = candidate
					break
				end
			end
		end
		result[target] += p
	end
	return result
end

--- Chancen so, wie sie im Portal (Etappe) wirklich wirken.
local function effectiveProbabilities(portalId: string, probabilities: { [string]: number }): { [string]: number }
	return effectiveFromPool(pools[portalId], probabilities)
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
	if key == "AutoOpen" and PlaytimeRewards and type(PlaytimeRewards.boostPotionPrefix) == "string" then
		local okExpiry, expiry = pcall(PlayerData.getPotionExpiry, player, PlaytimeRewards.boostPotionPrefix .. "AutoOpen")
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
	return `{getBoostExpiry(player, "FastOpen")}|{getBoostExpiry(player, "Luck2x")}|{getBoostExpiry(player, "AutoOpen")}|{isBoostActive(player, "FastOpen")}|{isBoostActive(player, "Luck2x")}|{isBoostActive(player, "AutoOpen")}`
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

--- capped = true: Seltenheit liegt am Deckel (rarityMaxProbability), Anzeige "1 zu N (Höchstwert)".
local function oddsEntry(p: number, capped: boolean?): { [string]: any }
	local probability = math.clamp(finite(p, 0), 0, 1)
	return {
		probability = probability,
		oneIn = if probability > 0 then 1 / probability else 0,
		text = Luck.formatOneIn(probability, capped),
		percent = Luck.formatPercent(probability),
		capped = capped == true,
	}
end

--- Welle B 08.12.2026: ist ein Münzen-Pack wegen Packs.requireStageUnlocked gesperrt? (Standard: nie). Wartet nie.
local function packStageLocked(pack: any, profile: any): boolean
	if not Packs.requireStageUnlocked or pack.maxStage == nil or not Packs.hasTierPool(pack) then
		return false
	end
	return profile == nil or not Worlds.isUnlockedInProfile(profile, pack.maxStage)
end

--[[
	Welle B 08.12.2026: Pack-Liste für Shop und Chancen-Anzeige (Roblox-Regel: Chancen vor dem Kauf sichtbar).
	Chancen pro Karte ehrlich: eigenes Glück × Pack-Faktor, Pack-Deckel (Packs.rarityProbabilities), Pool der Stufe
	(Münzen-Packs) bzw. der Etappe portalId (Spezial-Packs; nil = Start-Etappe). Wartet nie.
	balances (optional) = { coins, fossils } -> Feld canAfford; profile (optional) -> locked/lockedText.
	Felder: docs/systeme/Draw.md Abschnitt 6.
]]
local function buildPackList(
	totalLuck: number,
	portalId: string?,
	balances: { coins: number, fossils: number }?,
	profile: any,
	bonuses: any?
): { { [string]: any } }
	local result = {}
	-- Welle D 08.12.2026: Rebirth-Traits (Seltenheit relativ, Pack-Rabatt). bonuses = Traits.forProfile(profile).
	local discount = if bonuses then bonuses.packDiscount else 0
	for _, pack in Packs.list() do
		if Packs.isValid(pack) then
			local tierPool = Packs.hasTierPool(pack)
			local byRarity = if tierPool then packPools[pack.id] else pools[portalId or Worlds.startStage]
			local raw, capped = Packs.rarityProbabilities(totalLuck, pack)
			raw = Traits.applyRarityChances(raw, bonuses)
			local packOdds = effectiveFromPool(byRarity, raw)
			local price = Traits.discounted(pack.price, discount)
			local packRarities = {}
			for _, rarity in Rarities.list do
				local entry = oddsEntry(packOdds[rarity.id], capped[rarity.id])
				entry.id = rarity.id
				entry.name = rarity.displayName
				entry.order = rarity.order
				entry.color = rarity.color
				table.insert(packRarities, entry)
			end
			local balance = if balances == nil
				then nil
				elseif pack.currency == "Coins" then balances.coins
				else balances.fossils
			local locked = profile ~= nil and packStageLocked(pack, profile)
			table.insert(result, {
				id = pack.id,
				name = pack.displayName,
				description = pack.description,
				order = pack.order,
				-- Welle D 08.12.2026: Preis mit Trait-Rabatt (der Server verlangt genau diesen); priceBase = ohne
				price = price,
				priceText = Luck.formatInteger(price),
				priceShort = Luck.formatLarge(price),
				priceBase = pack.price,
				discountPct = if price < pack.price then math.floor(discount * 100 + 0.5) else nil,
				cardCount = pack.cardCount,
				luckMultiplier = pack.luckMultiplier,
				luckMultiplierText = Luck.formatMultiplier(pack.luckMultiplier),
				portalChoice = pack.portalChoice,
				rarities = packRarities,
				-- Welle B 08.12.2026
				kind = if pack.currency == "Coins" then "coins" else "fossils",
				currency = pack.currency,
				currencyName = Packs.currencyName(pack),
				tier = pack.tier,
				tierName = Packs.tierName(pack),
				capMultiplier = pack.capMultiplier,
				capMultiplierText = Luck.formatMultiplier(pack.capMultiplier),
				capNote = if pack.capMultiplier > 1
					then Packs.fill(Packs.texts.capNote, { cap = Luck.formatMultiplier(pack.capMultiplier) })
					else nil,
				poolText = Packs.poolText(pack),
				poolStages = if tierPool then Packs.getPoolStages(pack) else nil,
				maxStage = pack.maxStage,
				canAfford = if balance ~= nil then balance >= price and not locked else nil,
				locked = locked,
				lockedText = if locked and pack.maxStage
					then Packs.fill(Packs.texts.stageLocked, { stage = Worlds.stageName(pack.maxStage) })
					else nil,
			})
		end
	end
	return result
end

local function buildOdds(portalId: string, totalLuck: number, bonuses: any?): { [string]: any }?
	-- mega fast-paced 08.12.2026: Etappen-ID -> Portal ihrer Welt (Name, Farbe), Pool der Etappe
	local portal = Portals.get(Worlds.worldOf(portalId))
	local byRarity = pools[portalId]
	if portal == nil or byRarity == nil then
		return nil
	end
	local base = effectiveProbabilities(portalId, Luck.rarityProbabilities(1))
	-- Welle D 08.12.2026: Rebirth-Traits heben Seltenheiten relativ an (nach dem Glück-Deckel)
	local current = effectiveProbabilities(portalId, Traits.applyRarityChances(Luck.rarityProbabilities(totalLuck), bonuses))
	local cappedNow = Luck.cappedRarities(totalLuck)

	local rarities = {}
	for _, rarity in Rarities.list do
		local list = byRarity[rarity.id] or {}
		local dinos = {}
		for _, dinoId in list do
			table.insert(dinos, { id = dinoId, name = DrawService.getDinoName(dinoId) })
		end
		local count = math.max(#list, 1)
		table.insert(rarities, {
			id = rarity.id,
			name = rarity.displayName,
			order = rarity.order,
			color = rarity.color,
			base = oddsEntry(base[rarity.id]),
			current = oddsEntry(current[rarity.id], cappedNow[rarity.id]),
			capped = cappedNow[rarity.id] == true,
			-- Chance auf einen bestimmten Dino dieser Seltenheit (gleich verteilt im Pool)
			perDinoBase = oddsEntry(base[rarity.id] / count),
			perDinoCurrent = oddsEntry(current[rarity.id] / count),
			dinos = dinos,
		})
	end

	local variantProbabilities = Variants.getProbabilities(Traits.variantMultipliers(bonuses))
	local variants = {}
	for _, variant in Variants.list do
		local entry = oddsEntry(variantProbabilities[variant.id] or 0)
		entry.id = variant.id
		entry.name = variant.displayName
		entry.order = variant.order
		table.insert(variants, entry)
	end

	-- Welle B 08.12.2026: gemeinsame Pack-Liste (Münzen-Packs mit Stufen-Pool, Spezial-Packs mit dieser Etappe)
	local packs = buildPackList(totalLuck, portalId, nil, nil, bonuses)

	local stageDef = Worlds.getStage(portalId)
	return {
		portal = portal.id,
		portalName = portal.displayName,
		-- mega fast-paced 08.12.2026: Etappe (nil bei Portalen ausserhalb der Welten)
		stage = if stageDef then stageDef.id else nil,
		stageName = if stageDef then stageDef.name else nil,
		stageNumber = if stageDef then stageDef.stage else nil,
		stageBonus = if stageDef then Worlds.getStageBonus(stageDef.stage) else nil,
		stageBonusText = if stageDef
			then Worlds.fill(Worlds.texts.stageBonusText, {
				bonus = Luck.formatMultiplier(Worlds.getStageBonus(stageDef.stage)),
			})
			else nil,
		luck = totalLuck,
		luckText = Luck.formatLuck(totalLuck),
		rarities = rarities,
		variants = variants,
		packs = packs,
		currency = Economy.currency.displayName,
		note = "Glück wirkt nur auf die Seltenheit. Die Varianten-Chancen sind fest.",
	}
end

--[[
	Welle B 08.12.2026: Shop-Liste der Packs für einen Spieler (Remote Draw.GetPacks). Kann warten (Glück).
	portalId (optional) = Etappe/Welt für die Chancen der Spezial-Packs; gesperrt oder nil: höchste offene Etappe
	der Startwelt. Rückgabe nil ohne geladenes Profil. Felder: docs/systeme/Draw.md Abschnitt 6.
]]
function DrawService.getPacks(player: Player, portalId: string?): { [string]: any }?
	local profile = PlayerData.getProfile(player)
	if profile == nil then
		return nil
	end
	local stage = resolvePortal(player, portalId)
	if stage == nil or not DrawService.isPortalUnlocked(player, stage) then
		stage = resolvePortal(player, Worlds.startWorld) or Worlds.startStage
	end
	local total = DrawService.getTotalLuck(player)
	local coins = PlayerData.getCoins(player)
	local fossils = PlayerData.getCurrency(player)
	local current = PlayerData.getProfile(player) or profile
	local list = buildPackList(total, stage, { coins = coins, fossils = fossils }, current, Traits.forProfile(current))
	return {
		packs = list,
		stage = stage,
		stageName = Worlds.stageName(stage :: string),
		luck = total,
		luckText = Luck.formatLuck(total),
		coins = coins,
		fossils = fossils,
		currencyNames = { Coins = Packs.currencyNames.Coins, Fossils = Packs.currencyNames.Fossils },
		groups = {
			{ id = "coins", title = Packs.texts.coinGroup, currency = "Coins" },
			{ id = "fossils", title = Packs.texts.fossilGroup, currency = "Fossils" },
		},
		requireStageUnlocked = Packs.requireStageUnlocked == true,
		purchaseCooldownSeconds = Packs.purchaseCooldownSeconds,
		note = "Glück wirkt nur auf die Seltenheit. Die Varianten-Chancen sind fest. Packs zählen nicht als Glücks-Zug.",
	}
end

--- Chancen eines Portals mit dem Glück des Spielers und Basis-Chancen. Kann warten.
function DrawService.getOdds(player: Player, portalId: string): { [string]: any }?
	local resolved = resolvePortal(player, portalId)
	if resolved == nil then
		return nil
	end
	local total = DrawService.getTotalLuck(player)
	return buildOdds(resolved, total, Traits.forProfile(PlayerData.getProfile(player)))
end

---------------------------------------------------------------------------
-- Würfeln und Ausliefern
---------------------------------------------------------------------------

type Card = { dinoId: string, rarity: string, variant: string, isNewSpecies: boolean }

--- Würfelt `count` Karten. Wartet nie. nil nur bei kaputter Konfiguration.
local function rollCards(
	portalId: string,
	count: number,
	totalLuck: number,
	extraMultiplier: number?,
	bonuses: any?
): { Card }?
	-- Welle D 08.12.2026: Rebirth-Traits (Seltenheit relativ, Varianten-Faktoren); bonuses = Traits.forProfile
	local probabilities = Traits.applyRarityChances(Luck.rarityProbabilities(totalLuck, extraMultiplier), bonuses)
	local variantFactors = Traits.variantMultipliers(bonuses)
	local cards: { Card } = {}
	for index = 1, count do
		local rolled = Luck.pickRarity(probabilities, rng:NextNumber())
		local dinoId, rarity = pickDino(portalId, rolled)
		if dinoId == nil then
			warn(`[DrawService] Kein Dino für {portalId}/{rolled} – Konfiguration prüfen.`)
			return nil
		end
		-- Variante: eigener Wurf, feste Chancen, Glück spielt KEINE Rolle (nur Rebirth-Traits)
		local variant = Variants.pick(nextNumber, variantFactors)
		cards[index] = { dinoId = dinoId, rarity = rarity, variant = variant, isNewSpecies = false }
	end
	return cards
end

--- Welle B 08.12.2026: Pack-Karten würfeln. Seltenheit mit Packs.rarityProbabilities (Glück × Pack-Faktor,
--- Pack-Deckel), Art aus `byRarity` (Stufen-Pool oder Etappe), Variante unabhängig (feste Chancen, KEIN Glück).
--- Wartet nie. nil nur bei kaputter Konfiguration.
local function rollPackCards(byRarity: { [string]: { string } }?, pack: any, totalLuck: number, bonuses: any?): { Card }?
	local probabilities = Traits.applyRarityChances(Packs.rarityProbabilities(totalLuck, pack), bonuses)
	local variantFactors = Traits.variantMultipliers(bonuses)
	local cards: { Card } = {}
	for index = 1, pack.cardCount do
		local rolled = Luck.pickRarity(probabilities, rng:NextNumber())
		local dinoId, rarity = pickFromPool(byRarity, rolled)
		if dinoId == nil then
			warn(`[DrawService] Kein Dino für Pack {pack.id}/{rolled} – Konfiguration prüfen.`)
			return nil
		end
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

local function toSpecs(cards: { Card }): { { [string]: any } }
	local specs = {}
	for index, card in cards do
		specs[index] = { dinoId = card.dinoId, variant = card.variant }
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
	source: string,
	--- Etappe/Portal des Zugs. Welle B 08.12.2026: nil bei Münzen-Packs (Karten aus mehreren Welten).
	portal: string?,
	packId: string?,
	cards: { Card },
	uids: { string },
	isNew: { boolean }?,
	luck: number,
	luckMultiplier: number,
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
			-- Welle B 08.12.2026: Welt der Art (Kartenrücken), v. a. für Münzen-Packs ohne gemeinsames Portal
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
	if remotes.Result and player.Parent == Players then
		local stageDef = if info.portal then Worlds.getStage(info.portal) else nil
		local packInfo = if info.packId then Packs.get(info.packId) else nil
		remotes.Result:FireClient(player, {
			source = info.source, -- "Draw" | "Auto" | "Pack" | "PackReward"
			-- mega fast-paced 08.12.2026: portal = Welt (wie bisher), stage/stageName = Etappe
			-- Welle B 08.12.2026: bei Münzen-Packs portal = nil (Karten tragen ihre Welt in cards[i].portal)
			-- STUDIO-TEST: Client-Enthüllung mit portal = nil (Münzen-Pack) prüfen, bevor der neue Shop live geht.
			portal =if info.portal then Worlds.worldOf(info.portal) else nil,
			stage = if stageDef then stageDef.id else nil,
			stageName = if stageDef then stageDef.name else nil,
			packId = info.packId,
			packName = if packInfo then packInfo.displayName else nil,
			packTier = if packInfo then packInfo.tier else nil,
			packCurrency = if packInfo then packInfo.currency else nil,
			cards = payloadCards,
			luck = info.luck,
			luckText = Luck.formatLuck(info.luck),
			luckMultiplier = info.luckMultiplier,
			cooldownSeconds = info.cooldown,
			nextDrawIn = if state then math.max(state.nextDrawAt - os.clock(), 0) else 0,
			freeSlots = PlayerData.getFreeSlots(player),
			wanted = info.wanted,
		})
	end
end

--[[
	Ein Zug (Gratis-Zug, manuell oder Auto Open).
	Rückgabe: (true) oder (false, Code). Codes: invalidPortal, notLoaded, left, stopped,
	cooldown (+ Restzeit), inventoryFull, portalLocked (Rebirth/Welten 07.12.2026), failed.
]]
local function performDraw(player: Player, requestedPortal: any, source: string, autoToken: number?): (boolean, string?, number?)
	-- mega fast-paced 08.12.2026: Welt-ID -> höchste offene Etappe
	local portalId = resolvePortal(player, requestedPortal)
	if portalId == nil then
		return false, "invalidPortal", nil
	end
	if not isPresent(player) then
		return false, "left", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	if not DrawService.isPortalUnlocked(player, portalId) then
		return false, "portalLocked", nil
	end
	markDrawActivity(player)

	-- Darf warten:
	local hasTriple = ownsPass(player, "TripleOpen")
	local hasFast = hasPassOrBoost(player, "FastOpen") -- fast-paced 07.12.2026: Gamepass oder Zeit-Boost
	local luckPasses = getLuckPasses(player) -- Shop-Ausbau 08.12.2026 (Gratis-Boost: eigener Faktor)
	local companionLuck = getCompanionLuck(player)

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
	-- Rebirth/Welten 07.12.2026: nochmal ohne Warten (ein Rebirth während der Pass-Abfrage setzt die Welten zurück)
	if not DrawService.isPortalUnlocked(player, portalId) then
		return false, "portalLocked", nil
	end

	local now = os.clock()
	if now < state.nextDrawAt - Draw.cooldownToleranceSeconds then
		return false, "cooldown", state.nextDrawAt - now
	end

	local free = PlayerData.getFreeSlots(player)
	if free <= 0 then
		return false, "inventoryFull", nil
	end
	local wanted = Draw.getCardsPerDraw(hasTriple)
	local count = wanted
	if count > free then
		if not Draw.allowPartialDraw then
			return false, "inventoryFull", nil
		end
		count = free
	end

	local breakdown = buildBreakdown(player, luckPasses, companionLuck)
	if breakdown == nil then
		return false, "notLoaded", nil
	end
	local cards = rollCards(portalId, count, breakdown.total, nil, Traits.forProfile(PlayerData.getProfile(player)))
	if cards == nil then
		return false, "failed", nil
	end
	markNewSpecies(player, cards)

	local uids, err, isNew = PlayerData.addDinos(player, toSpecs(cards))
	if uids == nil then
		if err ~= "inventoryFull" and err ~= "notLoaded" then
			warn(`[DrawService] addDinos für {player.Name} abgelehnt: {err}`)
		end
		return false, if err == "inventoryFull" or err == "notLoaded" then err else "failed", nil
	end

	-- Cooldown weiterschalten. Der Plan rückt immer um einen vollen Cooldown weiter, darum kann
	-- die Toleranz nicht wiederholt ausgenutzt werden (höchstens einmal 0.15 s früher).
	local cooldown = Draw.getCooldownSeconds(hasFast)
	state.nextDrawAt = math.max(now, state.nextDrawAt) + cooldown
	PlayerData.incrementStat(player, "totalDraws", #uids)
	-- mega fast-paced 08.12.2026: ein Glücks-Zug pro Zug am Portal (Triple Open zählt einmal)
	PlayerData.addLuckDraws(player, 1)
	state.lastDrawActivity = os.clock() -- Rebirth 07.12.2026
	-- ===== Ende unteilbar =====

	deliver(player, {
		source = source,
		portal = portalId,
		packId = nil,
		cards = cards,
		uids = uids,
		isNew = isNew,
		luck = breakdown.total,
		luckMultiplier = 1,
		cooldown = cooldown,
		wanted = wanted,
		alwaysSave = false,
	})

	if count < wanted then
		notify(player, "partialDraw", { drawn = count, wanted = wanted, actions = "sell,buySlots" })
	end
	return true, nil, nil
end

--- Welle B 08.12.2026: Werte für den Hinweis "insufficientFunds" in der Währung des Packs.
local function fundsValues(pack: any, price: number): { [string]: any }
	return { currency = Packs.currencyName(pack), price = Luck.formatInteger(price), currencyId = pack.currency }
end

--[[
	Pack öffnen. free = true: ohne Kosten und ohne Kauf-Cooldown (Belohnungen, z. B. Saison-Pass).
	Rückgabe: (true) oder (false, Code, Werte für den Hinweis).
	Welle B 08.12.2026: Münzen-Packs (Stufen-Pool, portalId wird ignoriert) zahlen mit Münzen (Data.exchange
	spendCoins), Spezial-Packs mit Fossilien (spend) aus der gewählten offenen Etappe.
]]
local function performPackOpen(
	player: Player,
	packId: any,
	portalId: any,
	free: boolean
): (boolean, string?, { [string]: any }?)
	local pack = Packs.get(packId)
	if pack == nil or not Packs.isValid(pack) then
		return false, "invalidPack", nil
	end
	if not isPresent(player) then
		return false, "left", nil
	end
	if not PlayerData.isLoaded(player) then
		return false, "notLoaded", nil
	end
	local tierPool = Packs.hasTierPool(pack)
	-- portal = Etappe des Zugs (Spezial-Packs) oder nil (Münzen-Packs: Pool der Stufe aus mehreren Welten)
	local portal: string? = nil
	if tierPool then
		if packPools[pack.id] == nil then
			return false, "invalidPack", nil
		end
		-- Hebel Packs.requireStageUnlocked (Standard aus: Packs sind die Abkürzung über die Etappen)
		if packStageLocked(pack, PlayerData.getProfile(player)) then
			return false, "portalLocked", lockedValues(pack.maxStage :: string, player)
		end
	elseif pack.portalChoice then
		-- mega fast-paced 08.12.2026: Etappe oder Welt (= höchste offene Etappe)
		local resolved = resolvePortal(player, portalId)
		if resolved == nil then
			return false, "invalidPortal", nil
		end
		-- Rebirth/Welten 07.12.2026: nur offene Portale
		if not DrawService.isPortalUnlocked(player, resolved) then
			return false, "portalLocked", lockedValues(resolved, player)
		end
		portal = resolved
	else
		-- Rebirth/Welten 07.12.2026: Zufallsportal nur aus den offenen Portalen des Spielers
		-- (mega fast-paced 08.12.2026: je Welt die höchste offene Etappe)
		local candidates: { string } = {}
		for _, candidate in Packs.defaultPortals do
			local resolved = resolvePortal(player, candidate)
			if resolved ~= nil and DrawService.isPortalUnlocked(player, resolved) then
				table.insert(candidates, resolved)
			end
		end
		if #candidates == 0 then
			return false, "invalidPortal", nil
		end
		portal = candidates[rng:NextInteger(1, #candidates)]
	end
	markDrawActivity(player)

	-- Darf warten:
	local luckPasses = getLuckPasses(player) -- Shop-Ausbau 08.12.2026 (Gratis-Boost: eigener Faktor)
	local companionLuck = getCompanionLuck(player)

	-- ===== AB HIER OHNE WARTEN (unteilbar) =====
	local state = states[player]
	if state == nil or player.Parent ~= Players then
		return false, "left", nil
	end
	-- Rebirth/Welten 07.12.2026: nochmal ohne Warten (ein Rebirth während der Pass-Abfrage setzt die Welten zurück)
	if portal ~= nil and not DrawService.isPortalUnlocked(player, portal) then
		return false, "portalLocked", lockedValues(portal, player)
	end
	if tierPool and packStageLocked(pack, PlayerData.getProfile(player)) then
		return false, "portalLocked", lockedValues(pack.maxStage :: string, player)
	end
	local now = os.clock()
	if not free and now < state.nextPackAt then
		return false, "tooFast", nil
	end
	if PlayerData.getFreeSlots(player) < pack.cardCount then
		return false, "packFull", { count = pack.cardCount }
	end
	-- Welle D 08.12.2026: Rebirth-Traits (Pack-Rabatt, Seltenheit, Varianten), serverseitig aus dem Profil
	-- STUDIO-TEST: Trait Pack-Rabatt: Shop zeigt den gesenkten Preis, der Kauf zieht genau diesen ab.
	local traitBonuses = Traits.forProfile(PlayerData.getProfile(player))
	local price = if free then 0 else Traits.discounted(pack.price, traitBonuses.packDiscount)
	local payCoins = pack.currency == "Coins"
	local balance = if payCoins then PlayerData.getCoins(player) else PlayerData.getCurrency(player)
	if balance < price then
		return false, "insufficientFunds", fundsValues(pack, price)
	end

	local breakdown = buildBreakdown(player, luckPasses, companionLuck)
	if breakdown == nil then
		return false, "notLoaded", nil
	end
	local byRarity = if tierPool then packPools[pack.id] else pools[portal :: string]
	local cards = rollPackCards(byRarity, pack, breakdown.total, traitBonuses)
	if cards == nil then
		return false, "failed", nil
	end
	markNewSpecies(player, cards)

	-- Währung weg + Karten dazu in EINEM Schritt (alles oder nichts)
	local request: { [string]: any } = { add = toSpecs(cards) }
	if payCoins then
		request.spendCoins = price
		request.reason = "pack"
	else
		request.spend = price
	end
	local ok, err, uids, isNew = PlayerData.exchange(player, request :: any)
	if not ok or uids == nil then
		if err == "insufficientFunds" or err == "insufficientCoins" then
			return false, "insufficientFunds", fundsValues(pack, price)
		elseif err == "inventoryFull" then
			return false, "packFull", { count = pack.cardCount }
		elseif err ~= "notLoaded" then
			warn(`[DrawService] Pack-Kauf für {player.Name} abgelehnt: {err}`)
		end
		return false, if err == "notLoaded" then err else "failed", nil
	end
	if not free then
		state.nextPackAt = now + Packs.purchaseCooldownSeconds
	end
	PlayerData.incrementStat(player, "totalDraws", #uids)
	-- Welle B 08.12.2026: Bestenliste "Meiste geöffnete Packs" (LeaderboardService liest stats.packsOpened).
	-- Zählt jedes geöffnete Pack (gekauft und geschenkt). Packs zählen NICHT als Glücks-Zug.
	PlayerData.incrementStat(player, "packsOpened", 1)
	state.lastDrawActivity = os.clock() -- Rebirth 07.12.2026
	-- ===== Ende unteilbar =====

	deliver(player, {
		source = if free then "PackReward" else "Pack",
		portal = portal,
		packId = pack.id,
		cards = cards,
		uids = uids,
		isNew = isNew,
		luck = breakdown.total,
		luckMultiplier = pack.luckMultiplier,
		cooldown = nil,
		wanted = pack.cardCount,
		-- Währung wurde ausgegeben: immer gleich speichern
		alwaysSave = price > 0,
	})
	return true, nil, nil
end

--- Gratis-Pack vergeben (z. B. Saison-Pass-Belohnung, Agent 20). Wartet evtl. kurz.
--- portalId nil = zufälliges Portal. Rückgabe (true) oder (false, Code) – z. B. "packFull".
--- Rebirth/Welten 07.12.2026: zufälliges Portal nur aus den offenen Welten; ein gesperrtes portalId fällt
--- auf ein zufälliges offenes Portal zurück (die Belohnung geht nicht verloren).
function DrawService.grantPack(player: Player, packId: string, portalId: string?): (boolean, string?)
	local portal = resolvePortal(player, portalId)
	if portal ~= nil and not DrawService.isPortalUnlocked(player, portal) then
		portal = nil
	end
	if portal == nil then
		local candidates: { string } = {}
		for _, candidate in Packs.defaultPortals do
			local resolved = resolvePortal(player, candidate)
			if resolved ~= nil and DrawService.isPortalUnlocked(player, resolved) then
				table.insert(candidates, resolved)
			end
		end
		if #candidates == 0 then
			candidates = { Worlds.startStage }
		end
		portal = candidates[rng:NextInteger(1, #candidates)]
	end
	local ok, code = performPackOpen(player, packId, portal, true)
	return ok, code
end

---------------------------------------------------------------------------
-- Auto Open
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
	return {
		hasTripleOpen = hasTriple,
		hasFastOpen = hasFast,
		hasAutoOpen = hasAuto,
		-- Münzen-Wirtschaft 08.12.2026: true = Auto-Ziehen aus der Spielzeit (60 Min.) freigeschaltet, kein Gamepass
		autoOpenUnlocked = hasUnlock(player, "AutoOpen"),
		hasLuck2x = hasLuck,
		-- fast-paced 07.12.2026: Ablaufzeit der Gratis-Zeit-Boosts (Server-Unixzeit, 0 = keiner)
		fastOpenBoostExpiresAt = getBoostExpiry(player, "FastOpen"),
		luck2xBoostExpiresAt = getBoostExpiry(player, "Luck2x"),
		-- Welle E 08.12.2026: Ablaufzeit des Gratis-Auto-Open (Spielzeit 30 Min.), 0 = keiner
		autoOpenBoostExpiresAt = getBoostExpiry(player, "AutoOpen"),
		cardsPerDraw = Draw.getCardsPerDraw(hasTriple),
		cooldownSeconds = Draw.getCooldownSeconds(hasFast),
		nextDrawIn = math.max(state.nextDrawAt - os.clock(), 0),
		autoOpen = state.autoEnabled,
		autoPortal = state.autoPortal,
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

local function sendAutoState(player: Player, reason: string?)
	local state = states[player]
	if state == nil or remotes.AutoOpenState == nil or player.Parent ~= Players then
		return
	end
	remotes.AutoOpenState:FireClient(player, {
		enabled = state.autoEnabled,
		portal = state.autoPortal,
		reason = reason,
		message = if reason then Draw.messages[reason] else nil,
	})
end

--- Stoppt Auto Open (mit Grund für den Hinweis, oder nil = vom Spieler gestoppt). Wartet nie.
local function stopAuto(player: Player, reason: string?)
	local state = states[player]
	if state == nil or not state.autoEnabled then
		return
	end
	state.autoEnabled = false
	state.autoToken += 1
	sendAutoState(player, reason)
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

		local callOk, ok, code = pcall(performDraw, player, state.autoPortal, "Auto", token)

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
			if code == "inventoryFull" then
				stopAuto(player, "autoStoppedFull")
				notify(player, "inventoryFull", { actions = "sell,buySlots" })
				return
			elseif code == "portalLocked" then
				-- Rebirth/Welten 07.12.2026: Welt nach einem Rebirth wieder gesperrt
				stopAuto(player, "autoStoppedError")
				notify(player, "portalLocked", lockedValues(state.autoPortal or "", player))
				return
			elseif code ~= "cooldown" then
				stopAuto(player, "autoStoppedError")
				return
			end
		elseif Draw.autoOpen.stopWhenInventoryFull and PlayerData.getFreeSlots(player) <= 0 then
			stopAuto(player, "autoStoppedFull")
			notify(player, "inventoryFull", { actions = "sell,buySlots" })
			return
		end

		task.wait(math.max(state.nextDrawAt - os.clock(), Draw.autoOpen.minWaitSeconds))
	end
end

local function startAuto(player: Player, requestedPortal: any)
	-- mega fast-paced 08.12.2026: Welt-ID -> höchste offene Etappe
	local portalId = resolvePortal(player, requestedPortal)
	if portalId == nil then
		notify(player, "invalidPortal")
		return
	end
	if not PlayerData.isLoaded(player) then
		notify(player, "notLoaded")
		return
	end
	if not DrawService.isPortalUnlocked(player, portalId) then
		notify(player, "portalLocked", lockedValues(portalId, player)) -- Rebirth/Welten 07.12.2026
		sendAutoState(player, nil)
		return
	end
	local owns = ownsPass(player, "AutoOpen") -- darf warten
	local state = states[player]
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
	state.autoPortal = portalId
	if state.autoEnabled then
		-- läuft schon: nur das Portal wechseln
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
		nextDrawAt = 0,
		nextPackAt = 0,
		autoEnabled = false,
		autoPortal = nil,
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

local function handleDrawRequest(player: Player, portalId: any)
	if not Net.rateLimit(player, "Draw.RequestDraw", Draw.requestsPerSecond) then
		return
	end
	if states[player] == nil then
		return
	end
	local callOk, ok, code, retryIn = pcall(performDraw, player, portalId, "Draw", nil)
	if not callOk then
		warn(`[DrawService] Zug für {player.Name} fehlgeschlagen: {ok}`)
		notify(player, "failed")
		return
	end
	if ok or code == nil or code == "left" or code == "stopped" then
		return
	end
	if code == "cooldown" then
		notify(player, "cooldown", { retryIn = math.max(finite(retryIn, 0), 0) })
	elseif code == "inventoryFull" then
		notify(player, "inventoryFull", { actions = "sell,buySlots" })
	elseif code == "portalLocked" then
		local resolved = resolvePortal(player, portalId) or (if type(portalId) == "string" then portalId else "")
		notify(player, code, lockedValues(resolved, player)) -- Rebirth/Welten 07.12.2026
	else
		notify(player, code)
	end
end

local function handleSetAutoOpen(player: Player, enabled: any, portalId: any)
	if not Net.rateLimit(player, "Draw.SetAutoOpen", 2) then
		return
	end
	if type(enabled) ~= "boolean" or states[player] == nil then
		return
	end
	if enabled then
		startAuto(player, portalId)
	else
		stopAuto(player, nil)
	end
end

local function handleBuyPack(player: Player, packId: any, portalId: any)
	if not Net.rateLimit(player, "Draw.BuyPack", 2) then
		notify(player, "tooFast")
		return
	end
	if type(packId) ~= "string" or states[player] == nil then
		return
	end
	-- Welle E 08.12.2026: Pack-Kauf läuft -> Rebirth gesperrt (DrawService.isDrawing), auch während der Prüfungen
	-- vor dem eigentlichen Öffnen (Sicherheit: kein Reset mitten im Kauf)
	markDrawActivity(player)
	local callOk, ok, code, values = pcall(performPackOpen, player, packId, portalId, false)
	if not callOk then
		warn(`[DrawService] Pack für {player.Name} fehlgeschlagen: {ok}`)
		notify(player, "failed")
		return
	end
	if ok or code == nil or code == "left" then
		return
	end
	notify(player, code, values)
end

local function handleGetOdds(player: Player, portalId: any): any
	if not Net.rateLimit(player, "Draw.GetOdds", 4) then
		return nil
	end
	if type(portalId) ~= "string" then
		return nil
	end
	return DrawService.getOdds(player, portalId)
end

--- Welle B 08.12.2026: Shop-Liste aller Packs (Remote Draw.GetPacks). portalId optional: Etappe für die Chancen
--- der Spezial-Packs (Standard: höchste offene Etappe der Startwelt).
local function handleGetPacks(player: Player, portalId: any): any
	if not Net.rateLimit(player, "Draw.GetPacks", 4) then
		return nil
	end
	return DrawService.getPacks(player, if type(portalId) == "string" then portalId else nil)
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
		-- mega fast-paced 08.12.2026: "rebirth" = Glücks-Züge (jeder Zug hebt das erspielte Glück)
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
