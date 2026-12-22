--!strict
--[[
	PlaytimeService – Spielzeit-Belohnungen (Designer-Entscheid "fast-paced", 07.12.2026).

	Der SERVER zählt und entscheidet alles. Der Client meldet nur "ich bin aktiv" (gedrosselt) und zeigt an.

	Welle E 08.12.2026 (ersetzt die UTC-Tag-Regeln unten, wo sie sich widersprechen):
	- Die Zeit zählt PRO SERVER-SITZUNG. profile.playtime.day ist die Sitzungs-ID (os.time() beim Beginn),
	  playtime.lastSeen wird bei jedem Speichern der Sekunden und beim Verlassen gestempelt.
	- Beim Laden (ensureSession): lastSeen höchstens session.resumeSeconds alt -> dieselbe Sitzung weiter (kein
	  Gewinn durch Rejoin). Sonst neue Sitzung; verdiente, nicht abgeholte Belohnungen der alten Sitzung ins
	  Abhol-Fach (ausser dem Sitzungs-Pass). Profile ohne lastSeen (UTC-Tag-Stufen): neue Sitzung, alte Stufen
	  werden über gleiche minutes-Werte verrechnet. Kein Wechsel während des Spielens.
	- Neue Arten: "Coins" (Data.addCoins, Grund "playtime"; amount oder petSeconds × Pet-Münzen/s) und
	  "SessionPass" (MonetizationService.grantSessionPass, nur Arbeitsspeicher, nie im Abhol-Fach; alle Pässe da:
	  sessionPass.fallbackAmount Fossilien).
	- "Alle überspringen" (Robux, Produkt PlaytimeSkipAll): Remote Playtime.SkipAll öffnet das Kauf-Fenster,
	  die Gutschrift ruft PlaytimeService.skipAll (Sekunden der Sitzung auf die letzte Stufe).
	- Gratis-Dinos werden nicht mehr für den Rebirth gemerkt (Dinos bleiben beim Rebirth).

	Regeln (Konfig: src/shared/Config/PlaytimeRewards.luau, Doku: docs/systeme/PlaytimeRewards.md):
	- (bis Welle E) Pro UTC-Tag (os.time() // dayLengthSeconds) gibt es nach `minutes` Minuten AKTIVER Spielzeit je eine
	  Belohnung (PlaytimeRewards.rewards). Aktiv = Eingabe (Remote Playtime.Activity) oder Bewegung des
	  HumanoidRootPart (Server prüft selbst) in den letzten `afkSeconds`.
	- Der Zähler setzt sich nur beim Wechsel des UTC-Tages zurück, nicht beim Neubeitritt. Wer über
	  Mitternacht UTC spielt, wechselt live in den neuen Tag.
	- Verdiente, nicht abgeholte Belohnungen des alten Tages kommen beim Tageswechsel ins Abhol-Fach
	  (profile.mailbox). Dinos, die wegen vollem Inventar nicht passen, ebenso. Gleichartige Einträge werden
	  zusammengelegt (Dino je Seltenheit, Trank je ID, Boost je Gamepass, Währung). Das Abhol-Fach wird beim
	  Beitritt und bei jedem Abholen ausgeliefert, soweit Platz ist.
	- Belohnungsarten: "Dino" (zufällige Art der Seltenheit aus den OFFENEN Zeitaltern des Spielers (Eier statt
	  Packs 09.12.2026: Arten aller Eier eines offenen Zeitalters, Config/Eggs.luau; offen = Boss davor besiegt,
	  profile.ageProgress; die Art wird erst bei der Auslieferung gewählt), Variante None, Level 1, über
	  Data.addDino: Lexikon trägt der Spielstand selbst ein, Bestenlisten/Lexikon reagieren auf "dinos"),
	  "Potion" (Data.addPotionTime, sofort aktiv), "Currency" (Data.addCurrency), "Boost" (Gamepass AUF ZEIT:
	  Trank-Eintrag boostPotionPrefix .. passKey; DrawService wertet ihn wie den Gamepass).
	- Doppel-Abholung: Server prüft Tag + claimed, Remote gedrosselt, Prüfen und Vergeben ohne Warten (unteilbar).
	- Speichern: Sekunden im Speicher zählen, alle saveIntervalSeconds, beim Abholen, beim Tageswechsel und beim
	  Verlassen (ProfileReleasing / PlayerRemoving) per Data.update ins Profil schreiben.
	- Münzen-Wirtschaft 08.12.2026: dieselben aktiven Sekunden zählen auch über ALLE Tage (playtime.total). Meilensteine
	  (PlaytimeRewards.milestones) werden beim Erreichen automatisch vergeben: "AutoOpen" nach 60 Min. setzt
	  Data.setUnlock(player, "AutoOpen", true) (Profil-Flag, kein Gamepass-Besitz); DrawService wertet es wie den Pass.

	Öffentliche Funktionen (Vertrag docs/SCHNITTSTELLEN.md, "Ergänzungen fast-paced (07.12.2026)"):
	  PlaytimeService.getState(player): { ... }?          Stand wie Remote Playtime.State
	  PlaytimeService.claim(player, what): { ... }         what = minutes (Zahl) | "mailbox" | "all"; Antwort wie Playtime.Claim
	  PlaytimeService.markActive(player)                   Aktivität melden (z. B. aus anderen Diensten)
	  PlaytimeService.isBoostActive(player, passKey): boolean
	  PlaytimeService.getBoostExpiry(player, passKey): number   Server-Unixzeit, 0 = kein Boost
	  PlaytimeService.flush(player)                        gezählte Sekunden jetzt ins Profil schreiben
	  PlaytimeService.addMailboxEntry(profile, entry): boolean   Welle B 08.12.2026: Dino-Eintrag ins Abhol-Fach, NUR
	                                                       im Data.update-Callback (Wochen-Champion, LeaderboardService)
	  PlaytimeService.notify(player, messages?)            Welle B 08.12.2026: Stand + Meldungen an den Client
	  PlaytimeService.canSkipAll(player): (boolean, code)  Welle E 08.12.2026: "Alle überspringen" möglich?
	  PlaytimeService.skipAll(player): (boolean, code)     Welle E 08.12.2026: Kauf-Gutschrift, wartet nie

	Remotes (System "Playtime", über Shared.Net): State (Server -> Client), GetState (Func), Claim (Func),
	Activity (Client -> Server), SkipAll (Func, Welle E). Felder: docs/systeme/PlaytimeRewards.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Config: any = require(ConfigFolder :: ModuleScript)
-- Nicht in Config/init.luau eingetragen (Ordnerregel): direkt laden.
local PlaytimeRewards: any = require(ConfigFolder:WaitForChild("PlaytimeRewards") :: ModuleScript)
local Limited: any = require(ConfigFolder:WaitForChild("Limited") :: ModuleScript)
local Rebirth: any = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
-- 16.12.2026: Geld-Trank / Knochen-Trank (kind = "Potion", potionId "CoinPotion"/"BonePotion"), Name für Meldungen
local IncomePotions: any = require(ConfigFolder:WaitForChild("IncomePotions") :: ModuleScript)
-- Eier statt Packs 09.12.2026: Belohnungs-Dinos nur aus den offenen Zeitaltern des Spielers (vorher Worlds-Etappen).
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
-- Welle B 08.12.2026: Wochen-Champion (Bestenlisten) liefert über das Abhol-Fach; Texte aus Config/Leaderboards.
local LeaderboardsConfig: any = require(ConfigFolder:WaitForChild("Leaderboards") :: ModuleScript)
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
-- Spielstand-Dienst. Startet sich beim ersten require selbst.
local Data: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local Rarities = Config.Rarities
local Portals = Config.Portals
local Luck = Config.Luck
local Economy = Config.Economy
local Monetization = Config.Monetization

local SYSTEM = "Playtime"

local PlaytimeService = {}

---------------------------------------------------------------------------
-- Konfiguration (mit Ersatzwerten, falls ein Feld fehlt)
---------------------------------------------------------------------------

local function num(value: any, default: number): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return default
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) <= 9007199254740991
end

local function isIdString(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= 64 and string.match(value, "^[%w_]+$") ~= nil
end

local ENABLED = PlaytimeRewards.enabled ~= false
-- Welle E 08.12.2026: Sitzung statt UTC-Tag (PlaytimeRewards.session)
local SESSION_CONFIG: any = if type(PlaytimeRewards.session) == "table" then PlaytimeRewards.session else {}
local RESUME_SECONDS = math.max(math.floor(num(SESSION_CONFIG.resumeSeconds, 30 * 60)), 0)
--- Deckel der Sitzungs-Sekunden; validateRewards hebt ihn mindestens auf die letzte Stufe.
local sessionMaxSeconds = math.max(math.floor(num(SESSION_CONFIG.maxSeconds, 24 * 60 * 60)), 60)
--- Erlaubte Uhren-Abweichung zwischen Servern beim Weitermachen (lastSeen in der Zukunft).
local CLOCK_SKEW_SECONDS = 120
--- AFK (keine neuen Sekunden): lastSeen höchstens so oft stempeln (ein Drittel von resumeSeconds, mindestens das
--- Speicher-Intervall). So bleibt die Sitzung auch nach einem Absturz erhalten, ohne alle 30 s ein Data.update.
local STAMP_INTERVAL = math.max(RESUME_SECONDS / 3, num(PlaytimeRewards.saveIntervalSeconds, 30), 5)
local AFK_SECONDS = math.max(num(PlaytimeRewards.afkSeconds, 300), 10)
local BOOST_PREFIX: string = if type(PlaytimeRewards.boostPotionPrefix) == "string"
	then PlaytimeRewards.boostPotionPrefix
	else "Boost_"
local MAILBOX_MAX = math.max(math.floor(num(PlaytimeRewards.mailboxMax, 50)), 1)
local ENTRY_MAX_COUNT = math.max(math.floor(num(PlaytimeRewards.mailboxEntryMaxCount, 1000)), 1)
local TICK_SECONDS = math.max(num(PlaytimeRewards.tickSeconds, 1), 0.25)
local MAX_TICK_SECONDS = math.max(num(PlaytimeRewards.maxTickSeconds, 5), TICK_SECONDS)
local SAVE_INTERVAL = math.max(num(PlaytimeRewards.saveIntervalSeconds, 30), 5)
local SYNC_INTERVAL = math.max(num(PlaytimeRewards.stateSyncSeconds, 30), 5)
local MOVE_CHECK_SECONDS = math.max(num(PlaytimeRewards.movementCheckSeconds, 5), 1)
local MOVE_MIN_STUDS = math.max(num(PlaytimeRewards.movementMinStuds, 2), 0.1)
local ACTIVITY_RATE = math.max(num(PlaytimeRewards.activityRatePerSecond, 0.1), 0.01)
local CLAIM_RATE = math.max(num(PlaytimeRewards.claimRatePerSecond, 2), 0.1)
local GETSTATE_RATE = math.max(num(PlaytimeRewards.getStateRatePerSecond, 2), 0.1)
-- Grenzen wie im Spielstand (DataConfig: MaxPotionSeconds 365 Tage, Währung).
local MAX_POTION_SECONDS = 365 * 24 * 60 * 60
local MAX_ENTRY_AMOUNT = 1e15 -- 21.12.2026: vorher 1e12, zu wenig für Dragon Scales
local MAX_PENDING_MESSAGES = 20

local texts: { [string]: any } = if type(PlaytimeRewards.texts) == "table" then PlaytimeRewards.texts else {}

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

local function text(key: string, values: { [string]: any }?): string
	local template = texts[key]
	if type(template) ~= "string" then
		return key
	end
	return fill(template, values)
end

---------------------------------------------------------------------------
-- Belohnungen (geprüft beim Start)
---------------------------------------------------------------------------

type Reward = {
	minutes: number,
	kind: string,
	label: string,
	rarity: string?,
	potionId: string?,
	passKey: string?,
	seconds: number?,
	amount: number?,
	--- Welle E 08.12.2026: "Coins": so viele Sekunden Pet-Einkommen, wenn das mehr ist als amount.
	petSeconds: number?,
	--- Welle E 08.12.2026: grosses Feld ("OP") in der Leiste.
	big: boolean?,
	--- 21.12.2026 (Index-Belohnung), nur "Dino": feste Variante, aus dem höchsten offenen Zeitalter, Hybrid
	variant: string?,
	best: boolean?,
	hybrid: boolean?,
	--- 22.12.2026 (Tagesbelohnung), nur "Dino" mit best: Drache statt Dino
	dragon: boolean?,
}

local rewards: { Reward } = {}
local rewardByMinutes: { [number]: Reward } = {}

local function isAllowedBoost(passKey: any): boolean
	local allowed = PlaytimeRewards.allowedBoostPasses
	return type(passKey) == "string" and type(allowed) == "table" and table.find(allowed, passKey) ~= nil
end

local function checkReward(raw: any): (Reward?, string?)
	if type(raw) ~= "table" then
		return nil, "keine Tabelle"
	end
	local minutes = raw.minutes
	if not isInteger(minutes) or minutes < 1 or minutes > 1440 then
		return nil, "minutes muss eine ganze Zahl von 1 bis 1440 sein"
	end
	local kind = raw.kind
	local label: string = if type(raw.label) == "string" and raw.label ~= "" then raw.label else tostring(kind)
	local reward: Reward = { minutes = minutes, kind = tostring(kind), label = label }
	if kind == "Dino" then
		if type(raw.rarity) ~= "string" or Rarities.get(raw.rarity) == nil then
			return nil, `unbekannte Seltenheit {tostring(raw.rarity)}`
		end
		reward.rarity = raw.rarity
		if raw.variant ~= nil then
			if type(raw.variant) ~= "string" or not Config.Variants.isValidId(raw.variant) then
				return nil, `unbekannte Variante {tostring(raw.variant)}`
			end
			reward.variant = raw.variant
		end
		reward.best = if raw.best == true then true else nil
		reward.hybrid = if raw.hybrid == true then true else nil
		reward.dragon = if raw.dragon == true then true else nil
	elseif kind == "Perk" then
		-- 21.12.2026: Gamepass für immer; amount = Ersatz in Fossilien, wenn der Spieler ihn schon hat
		if type(raw.passKey) ~= "string" or Monetization.gamepassByKey[raw.passKey] == nil then
			return nil, `unbekannter passKey {tostring(raw.passKey)}`
		end
		if not isInteger(raw.amount) or raw.amount < 1 or raw.amount > MAX_ENTRY_AMOUNT then
			return nil, "amount fehlt oder ungültig"
		end
		reward.passKey = raw.passKey
		reward.amount = raw.amount
	elseif kind == "Potion" then
		local potionId = raw.potionId or PlaytimeRewards.defaultPotionId or Luck.potion.id
		if not isIdString(potionId) then
			return nil, `ungültige potionId {tostring(potionId)}`
		end
		if not isInteger(raw.seconds) or raw.seconds < 1 or raw.seconds > MAX_POTION_SECONDS then
			return nil, "seconds fehlt oder ungültig"
		end
		reward.potionId = potionId
		reward.seconds = raw.seconds
	elseif kind == "Boost" then
		if not isAllowedBoost(raw.passKey) then
			return nil, `passKey {tostring(raw.passKey)} steht nicht in allowedBoostPasses`
		end
		if not isIdString(BOOST_PREFIX .. raw.passKey) then
			return nil, "boostPotionPrefix .. passKey ist keine gültige Trank-ID"
		end
		if not isInteger(raw.seconds) or raw.seconds < 1 or raw.seconds > MAX_POTION_SECONDS then
			return nil, "seconds fehlt oder ungültig"
		end
		reward.passKey = raw.passKey
		reward.seconds = raw.seconds
	elseif kind == "Currency" then
		if not isInteger(raw.amount) or raw.amount < 1 or raw.amount > MAX_ENTRY_AMOUNT then
			return nil, "amount fehlt oder ungültig"
		end
		reward.amount = raw.amount
	elseif kind == "Coins" then
		-- Welle E 08.12.2026: Münzen, amount oder petSeconds × Pet-Münzen/s (der grössere Wert)
		if not isInteger(raw.amount) or raw.amount < 1 or raw.amount > MAX_ENTRY_AMOUNT then
			return nil, "amount fehlt oder ungültig"
		end
		if raw.petSeconds ~= nil and (not isInteger(raw.petSeconds) or raw.petSeconds < 0 or raw.petSeconds > 86400) then
			return nil, "petSeconds muss eine ganze Zahl von 0 bis 86400 sein"
		end
		reward.amount = raw.amount
		reward.petSeconds = raw.petSeconds
	elseif kind == "SessionPass" then
		-- Welle E 08.12.2026: zufälliger Gamepass für die Sitzung (MonetizationService.grantSessionPass)
		local config = PlaytimeRewards.sessionPass
		if type(config) ~= "table" or type(config.pool) ~= "table" or #config.pool == 0 then
			return nil, "sessionPass.pool fehlt oder ist leer"
		end
	else
		return nil, `unbekannte Art {tostring(kind)}`
	end
	reward.big = raw.big == true
	return reward, nil
end

local function validateRewards()
	table.clear(rewards)
	table.clear(rewardByMinutes)
	local list = PlaytimeRewards.rewards
	if type(list) ~= "table" then
		warn("[PlaytimeService] PlaytimeRewards.rewards fehlt – keine Belohnungen.")
		return
	end
	for index, raw in list do
		local reward, why = checkReward(raw)
		if reward == nil then
			warn(`[PlaytimeService] rewards[{index}] wird ignoriert: {why}`)
		elseif rewardByMinutes[reward.minutes] ~= nil then
			warn(`[PlaytimeService] rewards[{index}]: minutes = {reward.minutes} doppelt – wird ignoriert.`)
		else
			rewardByMinutes[reward.minutes] = reward
			table.insert(rewards, reward)
		end
	end
	table.sort(rewards, function(a: Reward, b: Reward): boolean
		return a.minutes < b.minutes
	end)
	-- Welle E 08.12.2026: der Sitzungs-Deckel reicht immer bis zur letzten Stufe
	local last = rewards[#rewards]
	if last ~= nil then
		sessionMaxSeconds = math.max(sessionMaxSeconds, last.minutes * 60)
	end
end

--- Münzen-Wirtschaft 08.12.2026: Meilensteine über ALLE Tage (PlaytimeRewards.milestones). Heute nur Art "Unlock".
type Milestone = {
	id: string,
	minutes: number,
	kind: string,
	unlock: string,
	label: string,
}

local milestones: { Milestone } = {}

local function validateMilestones()
	table.clear(milestones)
	local list = PlaytimeRewards.milestones
	if type(list) ~= "table" then
		return
	end
	local seen: { [string]: boolean } = {}
	for index, raw in list do
		local why: string? = nil
		if type(raw) ~= "table" or not isIdString(raw.id) then
			why = "id fehlt oder ungültig"
		elseif not isInteger(raw.minutes) or raw.minutes < 1 or raw.minutes > 1e6 then
			why = "minutes muss eine ganze Zahl >= 1 sein"
		elseif raw.kind ~= "Unlock" or not isIdString(raw.unlock) then
			why = `unbekannte Art {tostring(raw.kind)} oder unlock fehlt`
		elseif seen[raw.id] then
			why = `id {raw.id} doppelt`
		end
		if why ~= nil then
			warn(`[PlaytimeService] milestones[{index}] wird ignoriert: {why}`)
		else
			seen[raw.id] = true
			table.insert(milestones, {
				id = raw.id,
				minutes = raw.minutes,
				kind = raw.kind,
				unlock = raw.unlock,
				label = if type(raw.label) == "string" and raw.label ~= "" then raw.label else raw.id,
			})
		end
	end
	table.sort(milestones, function(a: Milestone, b: Milestone): boolean
		return a.minutes < b.minutes
	end)
end

---------------------------------------------------------------------------
-- Andere Dienste (verzögert, pcall)
---------------------------------------------------------------------------

local function getService(name: string): any
	local parent = script.Parent
	if parent == nil then
		return nil
	end
	local instance = parent:FindFirstChild(name)
	if instance == nil or not instance:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, instance :: ModuleScript)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- DrawService soll Glück und Zieh-Zustand neu schicken (Boost/Trank begonnen). Wartet nie.
local function refreshDraw(player: Player)
	local draw = getService("DrawService")
	if draw and type(draw.refreshPlayer) == "function" then
		local ok, err = pcall(draw.refreshPlayer, player)
		if not ok then
			warn(`[PlaytimeService] DrawService.refreshPlayer: {err}`)
		end
	end
end

--- Besitzt der Spieler den Gamepass schon? Nur für den Meldungstext. Standard false.
local function ownsPass(player: Player, key: string): boolean
	local service = getService("MonetizationService")
	if service and type(service.ownsPass) == "function" then
		local ok, result = pcall(service.ownsPass, player, key)
		return ok and result == true
	end
	return false
end

--- Shop-Ausbau 08.12.2026: Faktor der Spielzeit-Belohnungen (Gamepass "PlaytimeDouble", nur bestätigter Besitz,
--- MonetizationService.getRewardMultiplier). Ganze Zahl 1..10. Wartet nie.
local function rewardFactor(player: Player): number
	local service = getService("MonetizationService")
	if service and type(service.getRewardMultiplier) == "function" then
		local ok, value = pcall(service.getRewardMultiplier, player, "playtime")
		if ok and type(value) == "number" and value == value then
			return math.clamp(math.floor(value + 1e-9), 1, 10)
		end
	end
	return 1
end

local function saveSoon(player: Player)
	task.spawn(function()
		local ok, err = pcall(Data.saveNow, player)
		if not ok then
			warn(`[PlaytimeService] saveNow für {player.Name}: {err}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Dino-Arten nach Portal und Seltenheit (gefiltert nach Config/Limited – wie DrawService).
-- Rebirth/Welten 07.12.2026: pro Portal getrennt, damit nur Arten aus offenen Welten vergeben werden.
---------------------------------------------------------------------------

local rng = Random.new()
--- speciesPool[portalId][rarityId] = { dinoId, ... }
local speciesPool: { [string]: { [string]: { string } } } = {}
local speciesSignature: string? = nil

local function getSpeciesPool(): { [string]: { [string]: { string } } }
	local now = os.time()
	local signature = Limited.signature(now)
	if signature == speciesSignature then
		return speciesPool
	end
	local byPortal: { [string]: { [string]: { string } } } = {}
	local function add(portalId: string, id: string)
		local rarity = GameData.getRarity(id)
		if type(rarity) ~= "string" or Rarities.get(rarity) == nil then
			return
		end
		local byRarity = byPortal[portalId]
		if byRarity == nil then
			byRarity = {}
			byPortal[portalId] = byRarity
		end
		local list = byRarity[rarity]
		if list == nil then
			list = {}
			byRarity[rarity] = list
		end
		if table.find(list, id) == nil then
			table.insert(list, id)
		end
	end
	for _, portal in Portals.list do
		for _, id in portal.dinoIds do
			if Limited.isAvailable(id, now) then
				add(portal.id, id)
			end
		end
	end
	-- Limitierte Dinos, die in ihrem Zeitraum zusätzlich in einem Portal liegen (wie DrawService.buildPools)
	for id in Limited.dinos do
		for _, portalId in Limited.extraPortals(id, now) do
			add(portalId, id)
		end
	end
	-- Eier statt Packs 09.12.2026: Arten aller Eier eines Zeitalters (Schlüssel = Zeitalter-ID, wie das Portal).
	-- Limitierte Dinos mit Zusatz-Portal = Zeitalter sind oben schon über Limited.extraPortals dabei.
	for _, egg in Eggs.list do
		for _, id in egg.pool do
			if Limited.isAvailable(id, now) then
				add(egg.age, id)
			end
		end
	end
	for _, byRarity in byPortal do
		for _, list in byRarity do
			table.sort(list)
		end
	end
	speciesPool = byPortal
	speciesSignature = signature
	return byPortal
end

--- Zufällige Art der Seltenheit aus den offenen Zeitaltern des Spielers (Eier statt Packs 09.12.2026).
--- Hat die Seltenheit dort keine Art: nächst häufigere Stufe.
--- Rückgabe: (dinoId, tatsächliche Seltenheit) oder (nil, Seltenheit).
--- Shop-Ausbau 08.12.2026 (Chancen-Anzeige): alle möglichen Arten für `rarityId` (gleiche Regel wie pickSpecies).
--- Rückgabe: (Arten, tatsächliche Seltenheit). Leere Liste = keine Art.
--- Welle B 08.12.2026: `allWorlds` = true nimmt alle Welten (Wochen-Champion: der Preis wird nie herabgestuft).
local function candidatesFor(player: Player, rarityId: string, allWorlds: boolean?): ({ string }, string)
	local def = Rarities.get(rarityId)
	if def == nil then
		return {}, rarityId
	end
	local pool = getSpeciesPool()
	local profile = Data.getProfile(player)
	-- Eier statt Packs 09.12.2026: offene ZEITALTER (Eggs.isAgeOpen über profile.ageProgress); ohne Profil nur
	-- das Start-Zeitalter.
	local open: { string } = {}
	if not allWorlds then
		local progress = if profile and type(profile.ageProgress) == "table" then profile.ageProgress else nil
		for _, age in Eggs.ageOrder do
			if Eggs.isAgeOpen(progress, age) then
				table.insert(open, age)
			end
		end
		if #open == 0 then
			table.insert(open, Eggs.ageOrder[1])
		end
	end
	-- Portale ausserhalb der Zeitalter (z. B. Event-Portal) gelten als offen. Mit allWorlds: alle Pools.
	for portalId in pool do
		if (allWorlds or Eggs.ageIndex(portalId) == nil) and table.find(open, portalId) == nil then
			table.insert(open, portalId)
		end
	end
	for order = def.order, 1, -1 do
		local id = Rarities.list[order].id
		local candidates: { string } = {}
		for _, portalId in open do
			local byRarity = pool[portalId]
			local list = if byRarity then byRarity[id] else nil
			if list then
				for _, dinoId in list do
					if table.find(candidates, dinoId) == nil then
						table.insert(candidates, dinoId)
					end
				end
			end
		end
		if #candidates > 0 then
			return candidates, id
		end
	end
	return {}, rarityId
end

local function pickSpecies(player: Player, rarityId: string, allWorlds: boolean?): (string?, string)
	local candidates, id = candidatesFor(player, rarityId, allWorlds)
	if #candidates > 0 then
		return candidates[rng:NextInteger(1, #candidates)], id
	end
	return nil, rarityId
end

--- 22.12.2026 (Tagesbelohnung Tag 7): alle Drachen dieser Seltenheit aus dem höchsten offenen Drachen-Tempel (wer noch nie dort
--- war: aus dem ersten).
local function bestDragons(player: Player, rarityId: string): { string }
	local profile = Data.getProfile(player)
	local age = Eggs.highestOpenAge(if profile then Dragons.progressOf(profile, true) else nil)
	local byRarity = getSpeciesPool()[age]
	local list: { string } = {}
	for _, dinoId in (if byRarity then byRarity[rarityId] else nil) or {} do
		local id = Dragons.idFor(dinoId)
		if id ~= nil then
			table.insert(list, id)
		end
	end
	return list
end

--- 21.12.2026 (Index-Belohnung): Art aus dem HÖCHSTEN offenen Zeitalter. Ohne passende Art: pickSpecies.
local function pickBest(player: Player, rarityId: string, dragon: boolean?): (string?, string)
	if dragon == true then
		local dragons = bestDragons(player, rarityId)
		if #dragons > 0 then
			return dragons[rng:NextInteger(1, #dragons)], rarityId
		end
	end
	local profile = Data.getProfile(player)
	local age = Eggs.highestOpenAge(if profile then Dragons.progressOf(profile, false) else nil)
	local byRarity = getSpeciesPool()[age]
	local list = if byRarity then byRarity[rarityId] else nil
	if list and #list > 0 then
		return list[rng:NextInteger(1, #list)], rarityId
	end
	return pickSpecies(player, rarityId)
end

--- 21.12.2026 (Index-Belohnung): Hybrid auf dem Stand des Spielers: der spätere Elternteil stammt aus dem höchsten
--- offenen Zeitalter, Seltenheit mindestens `minRarity`. used = schon vergebene (jeder nur einmal).
local function pickHybrid(player: Player, minRarity: string, used: { [string]: boolean }): (string?, string)
	local profile = Data.getProfile(player)
	local age = Eggs.highestOpenAge(if profile then Dragons.progressOf(profile, false) else nil)
	local target = Eggs.ageIndex(age) or 1
	local minDef = Rarities.get(minRarity)
	local minOrder = if minDef then minDef.order else 1
	local list: { string } = {}
	for _, def in Config.Hybrids.list do
		local rarity = GameData.getRarity(def.id)
		local rarityDef = if type(rarity) == "string" then Rarities.get(rarity) else nil
		if not used[def.id] and rarityDef and rarityDef.order >= minOrder then
			local newest = 0
			for _, parent in def.parents do
				local parentAge = Eggs.ageOf(parent)
				newest = math.max(newest, if parentAge then Eggs.ageIndex(parentAge) or 0 else 0)
			end
			if newest == target then
				table.insert(list, def.id)
			end
		end
	end
	if #list == 0 then
		return nil, minRarity
	end
	local id = list[rng:NextInteger(1, #list)]
	used[id] = true
	return id, GameData.getRarity(id) :: string
end

local function dinoName(dinoId: string): string
	local def = Config.Dinos.get(dinoId)
	if def then
		return def.displayName
	end
	local hybrid = Config.Hybrids.get(dinoId)
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

local function rarityName(rarityId: string): string
	local def = Rarities.get(rarityId)
	return if def then def.displayName else rarityId
end

---------------------------------------------------------------------------
-- Abhol-Fach (reine Listen-Helfer)
---------------------------------------------------------------------------

local function entryKey(entry: any): string
	-- mega fast-paced 08.12.2026: beim Rebirth zurückgelegte Gratis-Dinos (returned) bleiben ein eigener Eintrag
	local returned = if entry.returned == true then "|returned" else ""
	-- Welle B 08.12.2026: jeder Wochen-Champion-Gewinn ist ein eigener Eintrag (nie zusammengelegt).
	local champion = if type(entry.champion) == "string" then "|champion:" .. entry.champion else ""
	local world = if entry.dragon == true then "|dragon" else "" -- 21.12.2026: Scales und Münzen nie zusammenlegen
	-- 21.12.2026: Dinos mit Variante, aus dem höchsten Zeitalter oder Hybride nie mit normalen zusammenlegen
	local special = if entry.kind == "Dino" and (entry.variant ~= nil or entry.best == true or entry.hybrid == true)
		then `|{tostring(entry.variant)}|{entry.best == true}|{entry.hybrid == true}`
		else ""
	return `{tostring(entry.kind)}|{tostring(entry.rarity or entry.potionId or entry.passKey or "")}{returned}{champion}{world}{special}`
end

--- Welle E 08.12.2026: Münzen einer "Coins"-Belohnung: amount oder petSeconds × Pet-Münzen/s (CompanionService,
--- gedeckelt), der grössere Wert. Ohne Spieler oder CompanionService: amount. Wartet nie.
local function coinsFor(reward: Reward, player: Player?): number
	local base = math.floor(num(reward.amount, 0)) * Dragons.scaled(player, 1, "Coins")
	local petSeconds = num(reward.petSeconds, 0)
	if player == nil or petSeconds <= 0 then
		return base
	end
	local companions = getService("CompanionService")
	if companions and type(companions.getCoinsPerSecond) == "function" then
		local ok, rate = pcall(companions.getCoinsPerSecond, player)
		if ok and type(rate) == "number" and rate == rate and rate > 0 and rate < math.huge then
			return math.min(math.max(base, math.floor(rate * petSeconds)), MAX_ENTRY_AMOUNT)
		end
	end
	return base
end

--- Shop-Ausbau 08.12.2026: `factor` = Gamepass "Spielzeit-Belohnungen ×2" (ganze Zahl >= 1): Dinos zählen
--- mehrfach, Trank/Boost-Zeit, Fossilien und (Welle E) Münzen werden multipliziert. Der Sitzungs-Pass nicht.
--- Welle E 08.12.2026: `player` für "Coins" (Pet-Einkommen zum Zeitpunkt des Abholens bzw. Verschiebens).
local function rewardToEntry(reward: Reward, factor: number?, player: Player?): { [string]: any }
	local f = math.clamp(math.floor(num(factor, 1)), 1, 10)
	-- 21.12.2026: Geld gehört zur Welt, in der es verdient wurde (dragon = Scales/Crystals, auch später aus dem Abhol-Fach)
	local dragon = if Dragons.isActive(player) then true else nil
	if reward.kind == "SessionPass" then
		return { kind = "SessionPass" }
	elseif reward.kind == "Coins" then
		return { kind = "Coins", amount = math.min(coinsFor(reward, player) * f, MAX_ENTRY_AMOUNT), dragon = dragon }
	elseif reward.kind == "Dino" then
		return { kind = "Dino", rarity = reward.rarity, count = f, variant = reward.variant, best = reward.best, hybrid = reward.hybrid, dragon = reward.dragon }
	elseif reward.kind == "Perk" then
		return {
			kind = "Perk",
			passKey = reward.passKey,
			amount = math.min(num(reward.amount, 0) * Dragons.scaled(player, 1, "Fossils"), MAX_ENTRY_AMOUNT),
			dragon = dragon,
		}
	elseif reward.kind == "Potion" then
		return { kind = "Potion", potionId = reward.potionId, seconds = num(reward.seconds, 0) * f }
	elseif reward.kind == "Boost" then
		return { kind = "Boost", passKey = reward.passKey, seconds = num(reward.seconds, 0) * f }	end
	return {
		kind = "Currency",
		amount = math.min(num(reward.amount, 0) * f * Dragons.scaled(player, 1, "Fossils"), MAX_ENTRY_AMOUNT),
		dragon = dragon,
	}
end

--- Legt `entry` ins Abhol-Fach `list` (gleichartiger Eintrag wird zusammengelegt). Ändert `list`.
--- false = Fach voll (mailboxMax Einträge und kein gleichartiger).
local function mergeEntry(list: { any }, entry: { [string]: any }): boolean
	-- Welle E 08.12.2026: der Sitzungs-Pass kommt nie ins Abhol-Fach (gilt nur auf dem Server, nicht speicherbar)
	if entry.kind == "SessionPass" then
		return false
	end
	local key = entryKey(entry)
	for _, existing in list do
		if type(existing) == "table" and entryKey(existing) == key then
			if entry.kind == "Dino" then
				existing.count = math.min(math.floor(num(existing.count, 0)) + math.floor(num(entry.count, 1)), ENTRY_MAX_COUNT)
			elseif entry.kind == "Currency" or entry.kind == "Coins" then
				existing.amount = math.min(math.floor(num(existing.amount, 0)) + math.floor(num(entry.amount, 0)), MAX_ENTRY_AMOUNT)
			else
				existing.seconds =
					math.min(math.floor(num(existing.seconds, 0)) + math.floor(num(entry.seconds, 0)), MAX_POTION_SECONDS)
			end
			return true
		end
	end
	if #list >= MAILBOX_MAX then
		return false
	end
	table.insert(list, table.clone(entry))
	return true
end

--- Anzahl Dinge im Abhol-Fach (Dinos zählen einzeln).
local function countMailbox(profile: any): number
	local count = 0
	if type(profile.mailbox) ~= "table" then
		return 0
	end
	for _, entry in profile.mailbox do
		if type(entry) == "table" then
			if entry.kind == "Dino" then
				count += math.max(math.floor(num(entry.count, 1)), 0)
			else
				count += 1
			end
		end
	end
	return count
end

---------------------------------------------------------------------------
-- Vergeben (wartet nie)
---------------------------------------------------------------------------

type Flags = { refreshDraw: boolean, dinos: { any }? }

local function minutesText(seconds: number): number
	return math.max(math.floor(seconds / 60 + 0.5), 1)
end

--[[
	Liefert einen Eintrag aus (Belohnung oder Abhol-Fach). Wartet nie.
	Rückgabe: (ausgeliefert, Fehlercode?). Dino: Anzahl ausgelieferter Dinos (höchstens freie Plätze),
	sonst 1 (ausgeliefert) oder 0. Fehlercodes: "inventoryFull", "failed".
]]
local function grantEntry(player: Player, entry: any, label: string?, messages: { string }, flags: Flags): (number, string?)
	local kind = entry.kind
	if kind == "Dino" then
		local wanted = math.max(math.floor(num(entry.count, 1)), 0)
		if wanted == 0 then
			return 0, nil
		end
		local free = Data.getFreeSlots(player)
		local count = math.min(wanted, free)
		if count <= 0 then
			return 0, "inventoryFull"
		end
		local delivered = 0
		-- Welle B 08.12.2026: Wochen-Champion (entry.champion): Art aus ALLEN Welten, feste Variante (entry.variant),
		-- kein Gratis-Dino für den Rebirth, eigener Name in der Meldung.
		local isChampion = type(entry.champion) == "string"
		local variant = if type(entry.variant) == "string" and Config.Variants.isValidId(entry.variant)
			then entry.variant
			else "None"
		if isChampion then
			label = label or LeaderboardsConfig.weekly.texts.label
		end
		local isHybrid = entry.hybrid == true
		local usedHybrids: { [string]: boolean } = {}
		for _ = 1, count do
			local wantedRarity: string = if type(entry.rarity) == "string" then entry.rarity else "Common"
			local dinoId: string?, rarity: string
			if isHybrid then
				dinoId, rarity = pickHybrid(player, wantedRarity, usedHybrids)
			elseif entry.best == true then
				dinoId, rarity = pickBest(player, wantedRarity, entry.dragon == true)
			else
				dinoId, rarity = pickSpecies(player, wantedRarity, isChampion)
			end
			if dinoId == nil then
				warn(`[PlaytimeService] Keine Dino-Art für Seltenheit {tostring(entry.rarity)} – Konfiguration prüfen.`)
				return delivered, "failed"
			end
			-- Wie DrawService: Data.addDino trägt den Dino selbst ins Lexikon ein; Lexikon- und
			-- Bestenlisten-Dienst reagieren auf ProfileChanged "dinos". Kein Zug: totalDraws bleibt.
			local ok, uid, err, isNew = pcall(Data.addDino, player, {
				dinoId = dinoId,
				variant = variant,
				level = 1,
				isHybrid = isHybrid,
				-- 21.12.2026: Preis-Dinos (Bestenliste, Index) mit Heim-Ei, damit sie gleich stark sind wie aus dem Ei gezogene
				-- (ein Secret ohne Ei hatte nur die halben Werte)
				egg = if not isHybrid and (isChampion or entry.best == true) then Eggs.homeEggOf(dinoId) else nil,
			})
			if not ok or uid == nil then
				local code = if ok then tostring(err) else "error"
				if code ~= "inventoryFull" then
					warn(`[PlaytimeService] addDino({dinoId}) für {player.Name} abgelehnt: {if ok then code else tostring(uid)}`)
				end
				return delivered, if code == "inventoryFull" then "inventoryFull" else "failed"
			end
			delivered += 1
			if flags.dinos then
				table.insert(flags.dinos, { dinoId = dinoId, variant = variant, rarity = rarityName(rarity), name = dinoName(dinoId), hybrid = isHybrid })
			end
			-- Welle E 08.12.2026: Gratis-Dinos werden nicht mehr gemerkt (Data.addRebirthGifts). Alle Dinos bleiben
			-- beim Rebirth; vorher kamen Gratis-Dinos nach dem Rebirth zurück in den Briefkasten.
			table.insert(
				messages,
				text(if isNew == true then "gotDinoNew" else "gotDino", {
					label = label or text("mailboxLabel"),
					-- Welle B 08.12.2026: Variante nennen, wenn es nicht die normale ist (Wochen-Champion: Gold).
					name = if variant ~= "None"
						then `{dinoName(dinoId)} ({rarityName(rarity)}, {Config.Variants.get(variant).displayName})`
						else `{dinoName(dinoId)} ({rarityName(rarity)})`,
				})
			)
			-- 22.12.2026: im Inventar steht nur, was zur Welt gehört
			local isDragon = Dragons.isDragon(dinoId)
			if isDragon ~= Dragons.isActive(player) then
				table.insert(messages, `{dinoName(dinoId)} {text(if isDragon then "waitsDragon" else "waitsDino", {})}`)
			end
		end
		return delivered, nil
	elseif kind == "Potion" or kind == "Boost" then
		local seconds = math.floor(num(entry.seconds, 0))
		if seconds < 1 then
			return 0, "failed"
		end
		seconds = math.min(seconds, MAX_POTION_SECONDS)
		local potionId: string
		local name: string
		local owned = false
		if kind == "Boost" then
			if not isAllowedBoost(entry.passKey) then
				warn(`[PlaytimeService] Boost {tostring(entry.passKey)} ist nicht (mehr) erlaubt – bleibt liegen.`)
				return 0, "failed"
			end
			potionId = BOOST_PREFIX .. entry.passKey
			local pass = Monetization.gamepassByKey and Monetization.gamepassByKey[entry.passKey]
			name = if pass then pass.displayName else entry.passKey
			-- Shop-Ausbau 08.12.2026: "2× Glück" stapelt seit der multiplikativen Glück-Regel mit dem Gamepass,
			-- der Hinweis "Gamepass schon aktiv" gilt nur noch für Boosts, die nicht stapeln (FastOpen).
			owned = entry.passKey ~= "Luck2x" and ownsPass(player, entry.passKey)
		else
			potionId = if type(entry.potionId) == "string"
				then entry.potionId
				else (PlaytimeRewards.defaultPotionId or Luck.potion.id)
			local isLuckPotion = type(Luck.potion.potionIds) == "table" and table.find(Luck.potion.potionIds, potionId) ~= nil
			local income = IncomePotions.byId[potionId]
			local tier: any = nil
			for _, t in Luck.potionTiers do
				if t.id == potionId and not isLuckPotion then
					tier = t
				end
			end
			name = if isLuckPotion then text("potionName")
				elseif income then income.name
				elseif tier then `{text("potionName")} ×{tier.multiplier}`
				else potionId
		end
		local ok, expiresAt, err = pcall(Data.addPotionTime, player, potionId, seconds)
		if not ok or expiresAt == nil then
			warn(`[PlaytimeService] addPotionTime({potionId}) für {player.Name}: {if ok then tostring(err) else tostring(expiresAt)}`)
			return 0, "failed"
		end
		flags.refreshDraw = true
		local key = if kind == "Potion" then "gotPotion" elseif owned then "gotBoostOwned" else "gotBoost"
		table.insert(messages, text(key, { name = name, minutes = minutesText(seconds) }))
		return 1, nil
	elseif kind == "Perk" then
		-- 21.12.2026 (Index-Belohnung "alles"): Gamepass für immer. Schon da: Ersatz in Fossilien.
		local service = getService("MonetizationService")
		if service == nil or type(service.grantPerk) ~= "function" then
			return 0, "failed"
		end
		local ok, result = pcall(service.grantPerk, player, entry.passKey)
		if not ok then
			warn(`[PlaytimeService] grantPerk({tostring(entry.passKey)}) für {player.Name}: {tostring(result)}`)
			return 0, "failed"
		end
		if result == "granted" then
			local pass = Monetization.gamepassByKey[entry.passKey]
			table.insert(messages, text("gotPerk", { name = if pass then pass.displayName else entry.passKey }))
			flags.refreshDraw = true
			return 1, nil
		elseif result == "owned" then
			return grantEntry(player, { kind = "Currency", amount = entry.amount, dragon = entry.dragon }, label, messages, flags)
		end
		return 0, "failed" -- Besitz noch nicht geladen: bleibt im Abhol-Fach
	elseif kind == "Currency" then
		local amount = math.floor(num(entry.amount, 0))
		if amount < 1 then
			return 0, "failed"
		end
		local ok, success, err, credited = pcall(Data.addCurrency, player, amount, "playtime", entry.dragon == true) -- Rebirth-Bonus +15 % pro Rebirth
		if not ok or success ~= true then
			warn(`[PlaytimeService] addCurrency({amount}) für {player.Name}: {if ok then tostring(err) else tostring(success)}`)
			return 0, "failed"
		end
		table.insert(
			messages,
			text("gotCurrency", { amount = Luck.formatInteger(num(credited, amount)), currency = if entry.dragon == true then Dragons.crystalsName else Economy.currency.displayName })
		)
		return 1, nil
	elseif kind == "Coins" then
		-- Welle E 08.12.2026: Münzen (Hauptwährung), Grund "playtime" (Bestenliste/Statistik)
		local amount = math.floor(num(entry.amount, 0))
		if amount < 1 then
			return 0, "failed"
		end
		local _, err, credited = Data.addCoins(player, amount, "playtime", entry.dragon == true)
		if err ~= nil then
			warn(`[PlaytimeService] addCoins({amount}) für {player.Name}: {tostring(err)}`)
			return 0, "failed"
		end
		table.insert(messages, text("gotCoins", { amount = Luck.formatInteger(num(credited, amount)) }))
		return 1, nil
	elseif kind == "SessionPass" then
		-- Welle E 08.12.2026: zufälliger Gamepass bis zum Verlassen des Servers (nur Arbeitsspeicher,
		-- MonetizationService). Doppelt verhindert: claimed der Sitzung (claimReward) und state.sessionPass dort.
		-- STUDIO-TEST: 60-Min.-Belohnung (minutes im Studio auf 1) holen: Pass wirkt sofort, Shop zeigt "(Sitzung)",
		-- nach Rejoin ist er weg und die Belohnung bleibt abgeholt (kein zweiter Pass).
		local config = PlaytimeRewards.sessionPass or {}
		local fallback = Dragons.scaled(player, math.max(math.floor(num(config.fallbackAmount, 0)), 0), "Fossils")
		local service = getService("MonetizationService")
		local key: string? = nil
		local code: string? = "notReady"
		if service and type(service.grantSessionPass) == "function" then
			local ok, resultKey, resultCode = pcall(service.grantSessionPass, player, config.pool)
			if ok then
				key, code = resultKey, resultCode
			else
				warn(`[PlaytimeService] grantSessionPass für {player.Name}: {resultKey}`)
				code = "failed"
			end
		end
		if key ~= nil then
			-- 16.12.2026 (Wunsch des Nutzers): Saison-Pass Premium ist ein Dev-Product (productByKey)
			local pass = (Monetization.gamepassByKey and Monetization.gamepassByKey[key])
				or (Monetization.productByKey and Monetization.productByKey[key])
			table.insert(messages, text("gotSessionPass", { name = if pass then pass.displayName else key }))
			flags.refreshDraw = true
			return 1, nil
		end
		if code == "noneLeft" or code == "alreadyActive" then
			-- alle Pässe schon da (oder schon ein Sitzungs-Pass aktiv): Ersatz in Fossilien
			if fallback < 1 then
				return 1, nil
			end
			local ok, success, err = pcall(Data.addCurrency, player, fallback)
			if not ok or success ~= true then
				warn(`[PlaytimeService] Ersatz-Fossilien für {player.Name}: {if ok then tostring(err) else tostring(success)}`)
				return 0, "failed"
			end
			table.insert(
				messages,
				text(
					"gotSessionPassFallback",
					{ amount = Luck.formatInteger(fallback), currency = Economy.currency.displayName }
				)
			)
			return 1, nil
		end
		-- "notReady" (Besitz-Abfrage läuft noch) oder Fehler: nicht abhaken, später nochmal
		return 0, "failed"
	end
	warn(`[PlaytimeService] Unbekannte Art im Abhol-Fach: {tostring(kind)}`)
	return 0, "failed"
end

---------------------------------------------------------------------------
-- Zustand pro Spieler (nur Arbeitsspeicher)
---------------------------------------------------------------------------

type PlayerState = {
	--- Profil geladen und Tag geprüft: ab jetzt wird gezählt.
	ready: boolean,
	--- Gezählte, noch nicht ins Profil geschriebene Sekunden (mit Bruchteil).
	pending: number,
	--- os.clock()-Zeiten
	lastTick: number,
	lastActivity: number,
	lastMoveCheck: number,
	lastFlush: number,
	--- Welle E 08.12.2026: os.clock() des letzten lastSeen-Stempels im Profil
	lastStamp: number,
	lastSync: number,
	lastPosition: Vector3?,
	afk: boolean,
	--- "bereit"-Meldung schon geschickt (minutes), gilt für `notifiedDay`.
	notifiedDay: number,
	notified: { [number]: boolean },
	--- Client hat GetState gefragt, hört also zu. Vorher werden Meldungen gesammelt.
	clientReady: boolean,
	pendingMessages: { string },
}

local states: { [Player]: PlayerState } = {}
local remotes: { [string]: any } = {}

local function newState(player: Player): PlayerState
	local existing = states[player]
	if existing then
		return existing
	end
	local now = os.clock()
	local st: PlayerState = {
		ready = false,
		pending = 0,
		lastTick = now,
		lastActivity = now,
		lastMoveCheck = now,
		lastFlush = now,
		lastStamp = now,
		lastSync = now,
		lastPosition = nil,
		afk = false,
		notifiedDay = -1,
		notified = {},
		clientReady = false,
		pendingMessages = {},
	}
	states[player] = st
	return st
end

local function getProfile(player: Player): any
	local ok, profile = pcall(Data.getProfile, player)
	if ok and type(profile) == "table" and type(profile.playtime) == "table" then
		return profile
	end
	return nil
end

local function isClaimed(profile: any, minutes: number): boolean
	return type(profile.playtime.claimed) == "table" and table.find(profile.playtime.claimed, minutes) ~= nil
end

--- Aktive Sekunden der Sitzung: Profil + noch nicht geschriebene.
local function totalSeconds(profile: any, st: PlayerState): number
	return math.floor(num(profile.playtime.seconds, 0) + st.pending)
end

--[[
	Schreibt die gezählten ganzen Sekunden ins Profil (Data.update, wartet nie).
	Welle E 08.12.2026: setzt dabei playtime.lastSeen = os.time() (Sitzung weiterführen beim Wiederkommen).
	`stamp` = true schreibt lastSeen auch ohne neue Sekunden (AFK, Verlassen, regelmässiges Speichern).
]]
local function flush(player: Player, st: PlayerState, stamp: boolean?)
	st.lastFlush = os.clock()
	local whole = math.max(math.floor(st.pending), 0)
	if whole <= 0 and stamp ~= true then
		return
	end
	local now = os.time()
	local ok, applied = Data.update(player, function(p: any)
		local playtime = p.playtime
		if whole > 0 then
			playtime.seconds = math.clamp(math.floor(num(playtime.seconds, 0)) + whole, 0, sessionMaxSeconds)
			-- Münzen-Wirtschaft 08.12.2026: Spielzeit über alle Tage (Meilensteine)
			playtime.total = math.clamp(math.floor(num(playtime.total, 0)) + whole, 0, 9007199254740991)
		end
		playtime.lastSeen = now
		return true
	end)
	if ok and applied == true then
		st.pending -= whole
		st.lastStamp = os.clock()
	end
end

--[[
	Welle E 08.12.2026: Sitzung prüfen (nur beim Laden des Profils, kein Wechsel während des Spielens).
	- Weiter in derselben Sitzung, wenn playtime.lastSeen höchstens session.resumeSeconds zurückliegt (kurzer
	  Rejoin, Serverwechsel, Absturz): Sekunden und Abgeholtes bleiben. So bringt Neu-Beitreten nichts.
	- Sonst neue Sitzung (playtime.day = os.time()): verdiente, nicht abgeholte Belohnungen der alten Sitzung
	  kommen ins Abhol-Fach (ausser dem Sitzungs-Pass), dann seconds = 0, claimed = {}.
	- Fehlt lastSeen (Profil von vor Welle E, UTC-Tag-Stufen): neue Sitzung; die alten Sekunden und Haken werden
	  mit der neuen Tabelle verrechnet (gleiche minutes-Werte, bereit und nicht abgeholt -> Abhol-Fach).
	Unteilbar (ein Data.update). Rückgabe: true = neue Sitzung begonnen.
	STUDIO-TEST: resumeSeconds = 60: 5 Min. spielen, verlassen, nach 30 s wieder beitreten -> Zähler läuft weiter;
	nach 2 Min. -> neue Sitzung, nicht abgeholte Belohnungen im Abhol-Fach.
]]
local function ensureSession(player: Player, st: PlayerState, messages: { string }?): boolean
	local profile = getProfile(player)
	if profile == nil then
		return false
	end
	local now = os.time()
	local playtime = profile.playtime
	local sessionId = num(playtime.day, 0)
	local lastSeen = playtime.lastSeen
	if
		type(lastSeen) == "number"
		and sessionId > 0
		and RESUME_SECONDS > 0
		and now - lastSeen <= RESUME_SECONDS
		and now - lastSeen >= -CLOCK_SKEW_SECONDS
	then
		return false
	end
	-- Einträge vorher bauen (Münzen mit dem Pet-Einkommen von jetzt), im Callback nur noch prüfen und eintragen.
	local factor = rewardFactor(player) -- Shop-Ausbau 08.12.2026
	local seconds = num(playtime.seconds, 0)
	local entries: { { minutes: number, entry: { [string]: any } } } = {}
	if sessionId > 0 then
		for _, reward in rewards do
			if reward.kind ~= "SessionPass" and seconds >= reward.minutes * 60 and not isClaimed(profile, reward.minutes) then
				table.insert(entries, { minutes = reward.minutes, entry = rewardToEntry(reward, factor, player) })
			end
		end
	end
	local moved = 0
	local lost = 0
	local ok, applied = Data.update(player, function(p: any)
		local pt = p.playtime
		if num(pt.day, 0) ~= sessionId then
			return false
		end
		if type(p.mailbox) ~= "table" then
			p.mailbox = {}
		end
		for _, item in entries do
			if type(pt.claimed) == "table" and table.find(pt.claimed, item.minutes) ~= nil then
				continue
			end
			if mergeEntry(p.mailbox, item.entry) then
				moved += 1
			else
				lost += 1
			end
		end
		pt.day = now
		pt.seconds = 0
		pt.claimed = {}
		pt.lastSeen = now
		return true
	end)
	st.pending = 0
	if lost > 0 then
		warn(`[PlaytimeService] {player.Name}: Abhol-Fach voll ({MAILBOX_MAX}) – {lost} Belohnung(en) der alten Sitzung verfallen.`)
	end
	if moved > 0 then
		-- nach dem laufenden (unteilbaren) Abschnitt speichern
		task.defer(function()
			pcall(Data.saveNow, player)
		end)
		if messages then
			table.insert(messages, text("movedToMailboxSession"))
		end
	end
	return ok and applied == true
end

--- Meldet einmal pro Sitzung und Belohnung, dass sie bereit ist (Welle E 08.12.2026: Sitzung statt Tag). Rückgabe: Texte der neu bereiten.
local function collectNewlyReady(player: Player, st: PlayerState): { string }
	local labels: { string } = {}
	if not ENABLED then
		return labels
	end
	local profile = getProfile(player)
	if profile == nil then
		return labels
	end
	local day = num(profile.playtime.day, 0)
	if st.notifiedDay ~= day then
		st.notifiedDay = day
		st.notified = {}
	end
	local total = totalSeconds(profile, st)
	for _, reward in rewards do
		if not st.notified[reward.minutes] and total >= reward.minutes * 60 and not isClaimed(profile, reward.minutes) then
			st.notified[reward.minutes] = true
			table.insert(labels, reward.label)
		end
	end
	return labels
end

---------------------------------------------------------------------------
-- Meilensteine über alle Tage (Münzen-Wirtschaft 08.12.2026, Designer: Auto-Ziehen gratis nach 1 Std.)
---------------------------------------------------------------------------

--- Aktive Sekunden über ALLE Tage: Profil (playtime.total) + noch nicht geschriebene.
local function allTimeSeconds(profile: any, st: PlayerState): number
	return math.floor(num(profile.playtime.total, 0) + st.pending)
end

local function hasUnlock(player: Player, key: string): boolean
	if type(Data.hasUnlock) ~= "function" then
		return false
	end
	local ok, result = pcall(Data.hasUnlock, player, key)
	return ok and result == true
end

--- Meilensteine, deren Freischaltung in dieser Sitzung abgelehnt wurde (nicht jede Sekunde neu versuchen).
local milestoneFailed: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

--[[
	Vergibt erreichte Meilensteine automatisch (wartet nie). Erst die gezählten Sekunden schreiben (damit der Stand
	zur Freischaltung passt), dann Data.setUnlock. Der Server zählt selbst; der Client kann nichts beschleunigen
	(gleiche AFK-Regeln wie die Tages-Belohnungen). Rückgabe: true, wenn etwas neu freigeschaltet wurde.
	STUDIO-TEST: `milestones[1].minutes` auf 1 setzen, 1 Min. aktiv spielen: Meldung kommt, Auto-Ziehen ist frei,
	nach Rejoin und nach einem Rebirth weiterhin frei.
]]
local function checkMilestones(player: Player, st: PlayerState, messages: { string }): boolean
	if not ENABLED or #milestones == 0 then
		return false
	end
	local profile = getProfile(player)
	if profile == nil then
		return false
	end
	local total = allTimeSeconds(profile, st)
	local granted = false
	local failed = milestoneFailed[player]
	for _, milestone in milestones do
		local skip = failed ~= nil and failed[milestone.id] == true
		if not skip and total >= milestone.minutes * 60 and not hasUnlock(player, milestone.unlock) then
			flush(player, st)
			local ok, err, isNew = Data.setUnlock(player, milestone.unlock, true)
			if ok then
				if isNew then
					granted = true
					table.insert(messages, text("milestoneGot", { label = milestone.label }))
					if milestone.unlock == "AutoOpen" then
						table.insert(messages, text("autoOpenUnlocked"))
					end
				end
			else
				warn(`[PlaytimeService] Meilenstein {milestone.id} für {player.Name}: {tostring(err)}`)
				if err ~= "notLoaded" then
					failed = failed or {}
					failed[milestone.id] = true
					milestoneFailed[player] = failed
				end
			end
		end
	end
	if granted then
		refreshDraw(player) -- Draw.State: hasAutoOpen = true
		saveSoon(player)
	end
	return granted
end

---------------------------------------------------------------------------
-- Stand für den Client
---------------------------------------------------------------------------

--- Welle E 08.12.2026: Preis eines Dev-Products aus Config/Monetization (nur Anzeige). 0 = unbekannt.
local function productPrice(key: string): number
	local byKey = Monetization.productByKey
	local product = if type(byKey) == "table" then byKey[key] else nil
	return if product then math.max(math.floor(num(product.priceRobux, 0)), 0) else 0
end

local function skipAllConfig(): (boolean, string)
	local config = PlaytimeRewards.skipAll
	if type(config) ~= "table" or config.enabled == false then
		return false, "PlaytimeSkipAll"
	end
	return true, if type(config.productKey) == "string" then config.productKey else "PlaytimeSkipAll"
end

--- Welle E 08.12.2026: Sekunden, ab denen alle Belohnungen der Sitzung bereit sind (letzte Stufe).
local function lastRewardSeconds(): number
	local last = rewards[#rewards]
	return if last then last.minutes * 60 else 0
end

--- Welle E 08.12.2026: true, wenn mindestens eine Belohnung der Sitzung weder abgeholt noch bereit ist.
local function hasLockedReward(profile: any, st: PlayerState): boolean
	local total = totalSeconds(profile, st)
	for _, reward in rewards do
		if not isClaimed(profile, reward.minutes) and total < reward.minutes * 60 then
			return true
		end
	end
	return false
end

--- Welle E 08.12.2026: Knopf "Alle überspringen" (Robux) für Playtime.State.skipAll.
local function buildSkipAll(_player: Player, st: PlayerState, profile: any): { [string]: any }
	local enabled, productKey = skipAllConfig()
	local price = productPrice(productKey)
	return {
		enabled = enabled and ENABLED,
		available = enabled and ENABLED and hasLockedReward(profile, st),
		productKey = productKey,
		price = price,
		label = text("skipAllLabel"),
		priceText = text("skipAllPrice", { price = Luck.formatInteger(price) }),
	}
end

--- Welle E 08.12.2026: Gamepass der Sitzung (MonetizationService.getSessionPass) für Playtime.State.sessionPass.
local function buildSessionPass(player: Player): { [string]: any }?
	local service = getService("MonetizationService")
	if service == nil or type(service.getSessionPass) ~= "function" then
		return nil
	end
	local ok, key = pcall(service.getSessionPass, player)
	if not ok or type(key) ~= "string" then
		return nil
	end
	-- 16.12.2026 (Wunsch des Nutzers): auch Dev-Product (Saison-Pass Premium)
	local pass = (Monetization.gamepassByKey and Monetization.gamepassByKey[key])
		or (Monetization.productByKey and Monetization.productByKey[key])
	local name = if pass then pass.displayName else key
	return { key = key, name = name, text = text("sessionPassActive", { name = name }), hint = text("sessionPassLost") }
end

--- Phase 2 UI 09.12.2026: laufende Gratis-Zeit-Boosts aus der Spielzeit (Auto Open, Triple Open, Fast Open) für
--- die Boost-Leiste oben im HUD: { { id = "pass_<Key>", passKey, label, expiresAt } }, nach Ablauf sortiert.
--- "Luck2x" fehlt absichtlich: der steht schon in der Glück-Aufschlüsselung (activeBoosts "luckBoost").
local function buildTimeBoosts(player: Player): { { [string]: any } }
	local list = {}
	local now = os.time()
	local allowed = if type(PlaytimeRewards.allowedBoostPasses) == "table" then PlaytimeRewards.allowedBoostPasses else {}
	for _, passKey in allowed do
		if passKey ~= "Luck2x" then
			local expiresAt = PlaytimeService.getBoostExpiry(player, passKey)
			if expiresAt > now then
				local pass = Monetization.gamepassByKey and Monetization.gamepassByKey[passKey]
				local name = if pass and type(pass.displayName) == "string" then pass.displayName else passKey
				table.insert(list, { id = "pass_" .. passKey, passKey = passKey, label = name, expiresAt = expiresAt })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.expiresAt < b.expiresAt
	end)
	return list
end

---------------------------------------------------------------------------
-- 13.12.2026 (Wunsch des Nutzers): Login-Serie (tägliche Belohnungen, PlaytimeRewards.daily)
-- Ein Tag = UTC-Tag. Gespeichert in profile.playtime.loginDay (UTC-Tag der letzten Abholung) und
-- profile.playtime.loginStreak (Serienlänge bis dahin). Ein ausgelassener Tag setzt die Serie auf Tag 1 zurück.
---------------------------------------------------------------------------

local DAILY: any = if type(PlaytimeRewards.daily) == "table" then PlaytimeRewards.daily else {}
local dailyRewards: { any } = if type(DAILY.rewards) == "table" then DAILY.rewards else {}
local DAILY_ON = DAILY.enabled ~= false and #dailyRewards > 0

local function utcDay(): number
	return os.time() // 86400
end

--- (Tag in der Reihe, der heute dran ist bzw. heute abgeholt wurde; heute schon abgeholt; Serienlänge inkl. heute)
local function dailyInfo(profile: any): (number, boolean, number)
	local playtime = if type(profile) == "table" then profile.playtime else nil
	local last = if type(playtime) == "table" then math.floor(num(playtime.loginDay, 0)) else 0
	local streak = if type(playtime) == "table" then math.max(math.floor(num(playtime.loginStreak, 0)), 0) else 0
	local today = utcDay()
	local n = 1
	local claimed = false
	if last == today and streak > 0 then
		n = streak
		claimed = true
	elseif last == today - 1 then
		n = streak + 1
	end
	return ((n - 1) % math.max(#dailyRewards, 1)) + 1, claimed, n
end

--- 22.12.2026: Menge für die Anzeige MIT Rebirth-Bonus (Data.addCoins/addCurrency rechnen ihn beim Gutschreiben dazu;
--- vorher stand auf dem Feld weniger, als man bekam).
local function shownAmount(profile: any, display: any): number?
	if type(display.amount) ~= "number" then
		return nil
	end
	local record = if type(profile) == "table" then profile.rebirth else nil
	local count = if type(record) == "table" then tonumber(record.count) or 0 else 0
	local factor = if display.kind == "Coins" then Rebirth.getCoinFactor(count)
		elseif display.kind == "Currency" then Rebirth.getFossilFactor(count)
		else 1
	return math.floor(display.amount * math.max(factor, 1))
end

--- 22.12.2026: Dino für das Bild auf dem Feld: eine Art, die man wirklich bekommen kann (gleiche Auswahl wie pickBest).
local function previewDino(player: Player, reward: any, index: number): string?
	if reward.kind ~= "Dino" or type(reward.rarity) ~= "string" then
		return nil
	end
	local profile = Data.getProfile(player)
	local list: { string }? = nil
	if reward.best == true and reward.dragon == true then
		list = bestDragons(player, reward.rarity)
	elseif reward.best == true then
		local age = Eggs.highestOpenAge(if profile then Dragons.progressOf(profile, false) else nil)
		local byRarity = getSpeciesPool()[age]
		list = if byRarity then byRarity[reward.rarity] else nil
	end
	if list == nil or #list == 0 then
		list = (candidatesFor(player, reward.rarity))
	end
	local found = list :: { string }
	return if #found > 0 then found[(index - 1) % #found + 1] else nil
end

local function buildDaily(player: Player, profile: any): { [string]: any }
	if not DAILY_ON then
		return { enabled = false }
	end
	local pos, claimed, n = dailyInfo(profile)
	local list = {}
	for i, reward in dailyRewards do
		local status = if i < pos or (i == pos and claimed) then "claimed" elseif i == pos then "ready" else "locked"
		local display = rewardToEntry(reward, 1, player)
		table.insert(list, {
			day = i,
			label = reward.label,
			kind = reward.kind,
			rarity = reward.rarity,
			variant = reward.variant,
			dragon = reward.dragon,
			previewDino = previewDino(player, reward, i),
			big = reward.big == true,
			amount = shownAmount(profile, display),
			seconds = display.seconds,
			passKey = reward.passKey,
			status = status,
		})
	end
	return {
		enabled = true,
		day = pos,
		claimedToday = claimed,
		streak = if claimed then n else n - 1,
		nextIn = math.max((utcDay() + 1) * 86400 - os.time(), 0),
		rewards = list,
	}
end

--- Tagesbelohnung vergeben und abhaken (wartet nie). Rückgabe: Fehlercode oder nil.
local function claimDaily(player: Player, messages: { string }, flags: Flags): string?
	local profile = getProfile(player)
	if profile == nil then
		return "notLoaded"
	end
	if not DAILY_ON then
		return "disabled"
	end
	local pos, claimed, n = dailyInfo(profile)
	if claimed then
		return "dailyAlready"
	end
	local reward = dailyRewards[pos]
	local today = utcDay()
	local entry = rewardToEntry(reward, 1, player)
	local function mark(p: any)
		p.playtime.loginDay = today
		p.playtime.loginStreak = n
	end
	if entry.kind == "Dino" and Data.getFreeSlots(player) < 1 then
		-- Inventar voll: ins Abhol-Fach und abhaken in EINEM Schritt
		local ok, applied = Data.update(player, function(p: any)
			if num(p.playtime.loginDay, 0) == today then
				return false
			end
			if not mergeEntry(p.mailbox, entry) then
				return false
			end
			mark(p)
			return true
		end)
		if not ok or applied ~= true then
			return "mailboxFull"
		end
		table.insert(messages, text("toMailbox", { label = reward.label }))
		return nil
	end
	local delivered, code = grantEntry(player, entry, reward.label, messages, flags)
	if delivered <= 0 then
		return code or "failed"
	end
	-- direkt nach dem Vergeben abhaken (kein Warten dazwischen)
	Data.update(player, function(p: any)
		mark(p)
	end)
	return nil
end

local function buildState(player: Player, st: PlayerState?): { [string]: any }
	local profile = getProfile(player)
	if profile == nil or st == nil or not st.ready then
		return { enabled = ENABLED, loaded = false, serverTime = os.time() }
	end
	local playtime = profile.playtime
	local total = totalSeconds(profile, st)
	local list = {}
	local readyCount = 0
	local claimedCount = 0
	local nextReward: Reward? = nil
	-- Phase 2 UI 09.12.2026: Faktor des Gamepasses "Spielzeit ×2" für die Anzeige-Mengen der Felder
	local displayFactor = rewardFactor(player)
	for _, reward in rewards do
		local status: string
		if isClaimed(profile, reward.minutes) then
			status = "claimed"
			claimedCount += 1
		elseif total >= reward.minutes * 60 then
			status = "ready"
			readyCount += 1
		else
			status = "locked"
			if nextReward == nil then
				nextReward = reward
			end
		end
		-- Welle E 08.12.2026: big = grosses Feld ("OP"), statusText fertig für die Leiste
		-- Phase 2 UI 09.12.2026: amount (Münzen/Fossilien) und seconds (Trank/Boost) wie beim Abholen jetzt
		-- (mit Faktor, Münzen mit Pet-Einkommen), passKey für das Icon. Nur Anzeige, vergeben wird beim Abholen.
		local display = rewardToEntry(reward, displayFactor, player)
		table.insert(list, {
			minutes = reward.minutes,
			label = reward.label,
			kind = reward.kind,
			status = status,
			big = reward.big == true,
			amount = shownAmount(profile, display),
			seconds = display.seconds,
			passKey = reward.passKey,
			statusText = if status == "claimed"
				then text("statusClaimed")
				elseif status == "ready" then text("statusReady")
				else nil,
			remaining = if status == "locked" then math.max(reward.minutes * 60 - total, 0) else 0,
		})
	end
	local day = num(playtime.day, 0)
	-- Münzen-Wirtschaft 08.12.2026: Meilensteine über alle Tage (z. B. Auto-Ziehen gratis nach 60 Min.)
	local allTime = allTimeSeconds(profile, st)
	local milestoneList = {}
	local nextMilestone: Milestone? = nil
	for _, milestone in milestones do
		local done = hasUnlock(player, milestone.unlock)
		if not done and nextMilestone == nil then
			nextMilestone = milestone
		end
		table.insert(milestoneList, {
			id = milestone.id,
			minutes = milestone.minutes,
			label = milestone.label,
			unlock = milestone.unlock,
			status = if done then "claimed" elseif allTime >= milestone.minutes * 60 then "ready" else "locked",
			remaining = if done then 0 else math.max(milestone.minutes * 60 - allTime, 0),
		})
	end
	return {
		enabled = ENABLED,
		loaded = true,
		day = day,
		seconds = total,
		allTimeSeconds = allTime,
		milestones = milestoneList,
		nextMilestoneLabel = if nextMilestone then nextMilestone.label else nil,
		nextMilestoneIn = if nextMilestone then math.max(nextMilestone.minutes * 60 - allTime, 0) else nil,
		afk = st.afk,
		afkSeconds = AFK_SECONDS,
		counting = ENABLED and not st.afk,
		rewards = list,
		total = #rewards,
		readyCount = if ENABLED then readyCount else 0,
		claimedCount = claimedCount,
		nextMinutes = if nextReward then nextReward.minutes else nil,
		nextLabel = if nextReward then nextReward.label else nil,
		nextIn = if nextReward then math.max(nextReward.minutes * 60 - total, 0) else nil,
		mailboxCount = countMailbox(profile),
		rewardMultiplier = rewardFactor(player), -- Shop-Ausbau 08.12.2026: Gamepass "Spielzeit-Belohnungen ×2"
		-- Welle E 08.12.2026: Sitzung statt UTC-Tag. dayEndsIn fällt weg (kein Tageswechsel mehr).
		sessionId = day, -- = day (Server-Unixzeit des Sitzungsbeginns)
		resumeSeconds = RESUME_SECONDS,
		title = text("sessionTitle"),
		allDoneText = text("allDoneSession"),
		skipAll = buildSkipAll(player, st, profile),
		sessionPass = buildSessionPass(player),
		timeBoosts = buildTimeBoosts(player), -- Phase 2 UI 09.12.2026: Boost-Leiste im HUD
		daily = buildDaily(player, profile), -- 13.12.2026: Login-Serie
		serverTime = os.time(),
	}
end

local function bufferMessages(st: PlayerState, list: { string })
	for _, message in list do
		if #st.pendingMessages >= MAX_PENDING_MESSAGES then
			table.remove(st.pendingMessages, 1)
		end
		table.insert(st.pendingMessages, message)
	end
end

--- Schickt den Stand (mit neu bereiten Belohnungen und Meldungen). Hört der Client noch nicht zu,
--- werden Meldungen gesammelt und mit der Antwort auf GetState geschickt.
local function pushState(player: Player, st: PlayerState, newlyReady: { string }?, messages: { string }?)
	st.lastSync = os.clock()
	if not st.clientReady then
		if newlyReady then
			local readyTexts = {}
			for _, label in newlyReady do
				table.insert(readyTexts, text("ready", { label = label }))
			end
			bufferMessages(st, readyTexts)
		end
		if messages then
			bufferMessages(st, messages)
		end
		return
	end
	if remotes.State == nil or player.Parent ~= Players then
		return
	end
	local payload = buildState(player, st)
	if newlyReady and #newlyReady > 0 then
		payload.newlyReady = newlyReady
	end
	if messages and #messages > 0 then
		payload.messages = messages
	end
	remotes.State:FireClient(player, payload)
end

---------------------------------------------------------------------------
-- Abholen
---------------------------------------------------------------------------

--- Liefert das Abhol-Fach aus, soweit Platz ist (wartet nie).
--- Rückgabe: (etwas ausgeliefert, Dinos blieben wegen vollem Inventar liegen).
local function deliverMailbox(player: Player, messages: { string }, flags: Flags): (boolean, boolean)
	local profile = getProfile(player)
	if profile == nil or type(profile.mailbox) ~= "table" or #profile.mailbox == 0 then
		return false, false
	end
	local remaining: { any } = {}
	local anyDelivered = false
	local blocked = false
	for _, raw in profile.mailbox do
		if type(raw) ~= "table" then
			continue
		end
		-- Kopie: die Profil-Tabelle selbst wird nur im Data.update unten ersetzt.
		local entry = table.clone(raw)
		local delivered, code = grantEntry(player, entry, nil, messages, flags)
		if delivered > 0 then
			anyDelivered = true
		end
		if entry.kind == "Dino" then
			local left = math.max(math.floor(num(entry.count, 1)) - delivered, 0)
			if left > 0 then
				entry.count = left
				table.insert(remaining, entry)
				if code == "inventoryFull" then
					blocked = true
				end
			end
		elseif delivered == 0 then
			-- nicht ausgeliefert (z. B. Fehler): liegen lassen, nichts verlieren
			table.insert(remaining, entry)
		end
	end
	if anyDelivered then
		-- Direkt nach dem Vergeben, ohne Warten dazwischen: unteilbar.
		Data.update(player, function(p: any)
			p.mailbox = remaining
		end)
	end
	return anyDelivered, blocked
end

--- Eine Belohnung der laufenden Sitzung abholen (wartet nie). Rückgabe: nil = Erfolg, sonst Fehlercode.
local function claimReward(player: Player, st: PlayerState, reward: Reward, messages: { string }, flags: Flags): string?
	local profile = getProfile(player)
	if profile == nil then
		return "notLoaded"
	end
	local day = num(profile.playtime.day, 0)
	if isClaimed(profile, reward.minutes) then
		return "alreadyClaimed"
	end
	if totalSeconds(profile, st) < reward.minutes * 60 then
		return "notReady"
	end
	-- Shop-Ausbau 08.12.2026: ×2-Gamepass. Welle E 08.12.2026: player für "Coins" (Pet-Einkommen)
	local entry = rewardToEntry(reward, rewardFactor(player), player)

	if entry.kind == "Dino" and Data.getFreeSlots(player) < 1 then
		-- Inventar voll: ins Abhol-Fach und abhaken in EINEM Schritt.
		local ok, applied = Data.update(player, function(p: any)
			local playtime = p.playtime
			if num(playtime.day, 0) ~= day or table.find(playtime.claimed, reward.minutes) ~= nil then
				return false
			end
			if not mergeEntry(p.mailbox, entry) then
				return false
			end
			table.insert(playtime.claimed, reward.minutes)
			return true
		end)
		if not ok or applied ~= true then
			return "mailboxFull"
		end
		table.insert(messages, text("toMailbox", { label = reward.label }))
		return nil
	end

	local delivered, code = grantEntry(player, entry, reward.label, messages, flags)
	if delivered <= 0 then
		return code or "failed"
	end
	-- Shop-Ausbau 08.12.2026: mehrere Dinos (×2-Gamepass), aber nicht alle passten: Rest ins Abhol-Fach.
	local leftover = if entry.kind == "Dino" then math.max(math.floor(num(entry.count, 1)) - delivered, 0) else 0
	local leftoverLost = false
	-- Direkt nach dem Vergeben abhaken (kein Warten dazwischen: unteilbar).
	Data.update(player, function(p: any)
		if leftover > 0 then
			leftoverLost = not mergeEntry(p.mailbox, {
				kind = "Dino",
				rarity = entry.rarity,
				count = leftover,
				variant = entry.variant,
				best = entry.best,
				hybrid = entry.hybrid,
			})
		end
		if table.find(p.playtime.claimed, reward.minutes) == nil then
			table.insert(p.playtime.claimed, reward.minutes)
		end
	end)
	if leftover > 0 then
		if leftoverLost then
			warn(`[PlaytimeService] {player.Name}: Abhol-Fach voll – {leftover} Dino(s) aus "{reward.label}" verfallen.`)
		else
			table.insert(messages, text("toMailbox", { label = reward.label }))
		end
	end
	return nil
end

local function makeResult(ok: boolean, code: string, granted: { string }, state: { [string]: any }?): { [string]: any }
	return {
		ok = ok,
		code = code,
		message = if code == "ok" then nil else text(code),
		granted = granted,
		state = state,
	}
end

--[[
	Abholen. what = minutes (Zahl): diese Belohnung; "mailbox": nur das Abhol-Fach; "all": Abhol-Fach und alle
	bereiten Belohnungen. Wartet nie. Rückgabe wie Remote Playtime.Claim:
	{ ok, code, message?, granted = { Text, ... }, state }
	code: "ok" | "notLoaded" | "disabled" | "invalid" | "notReady" | "alreadyClaimed" | "nothing" |
	      "mailboxFull" | "inventoryFull" | "failed"  (ok = true mit anderem code: teilweise abgeholt)
]]
function PlaytimeService.claim(player: Player, what: any): { [string]: any }
	local granted: { string } = {}
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return makeResult(false, "invalid", granted, nil)
	end
	local st = states[player]
	if st == nil or not st.ready or not Data.isLoaded(player) then
		return makeResult(false, "notLoaded", granted, nil)
	end
	local isNumber = type(what) == "number"
	if not (isNumber and isInteger(what)) and what ~= "mailbox" and what ~= "all" and what ~= "daily" then
		return makeResult(false, "invalid", granted, buildState(player, st))
	end

	-- ===== AB HIER OHNE WARTEN (unteilbar) =====
	-- Welle E 08.12.2026: kein Tageswechsel mehr (Sitzung wird nur beim Laden geprüft)
	flush(player, st)

	local flags: Flags = { refreshDraw = false }
	local anyOk = false
	local problem: string? = nil

	if what == "mailbox" or what == "all" then
		local delivered, blocked = deliverMailbox(player, granted, flags)
		if delivered then
			anyOk = true
		end
		if blocked then
			problem = "inventoryFull"
		end
	end

	-- 13.12.2026: Login-Serie: Tagesbelohnung mit "daily" und mit "all" (Knopf "Abholen (N)")
	if what == "daily" or what == "all" then
		local claimedToday = true
		if DAILY_ON then
			local _, done = dailyInfo(getProfile(player))
			claimedToday = done
		end
		if DAILY_ON and not claimedToday then
			local err = claimDaily(player, granted, flags)
			if err == nil then
				anyOk = true
			else
				problem = err
			end
		elseif what == "daily" then
			problem = if DAILY_ON then "dailyAlready" else "disabled"
		end
	end

	if what == "all" then
		if ENABLED then
			for _, reward in rewards do
				local profile = getProfile(player)
				if profile == nil then
					problem = "notLoaded"
					break
				end
				if not isClaimed(profile, reward.minutes) and totalSeconds(profile, st) >= reward.minutes * 60 then
					local err = claimReward(player, st, reward, granted, flags)
					if err == nil then
						anyOk = true
					else
						problem = err
					end
				end
			end
		end
	elseif isNumber then
		if not ENABLED then
			problem = "disabled"
		else
			local reward = rewardByMinutes[what]
			if reward == nil then
				problem = "invalid"
			else
				local err = claimReward(player, st, reward, granted, flags)
				if err == nil then
					anyOk = true
				else
					problem = err
				end
			end
		end
	end
	-- ===== Ende unteilbar =====

	if flags.refreshDraw then
		refreshDraw(player)
	end
	if anyOk then
		saveSoon(player)
	end
	local code = problem or (if anyOk then "ok" else "nothing")
	return makeResult(anyOk, code, granted, buildState(player, st))
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

--- Stand wie Remote Playtime.State (nil, wenn der Spieler unbekannt ist).
--[[
	Shop-Ausbau 08.12.2026 (Chancen-Anzeige vor dem Kauf von "Spielzeit-Belohnungen ×2"): eine Textzeile pro
	Dino-Belohnung mit fester Seltenheit und der Zahl möglicher Arten (gleich verteilt, offene Welten des Spielers).
	Wartet nie.
]]
function PlaytimeService.getOddsLines(player: Player): { string }
	local lines: { string } = {}
	for _, reward in rewards do
		if reward.kind == "Dino" and type(reward.rarity) == "string" then
			local candidates, rarity = candidatesFor(player, reward.rarity)
			local n = #candidates
			if n > 0 then
				table.insert(
					lines,
					`{reward.label} ({reward.minutes} min): rarity {rarityName(rarity)}, one of {n} species (1 in {n} each), normal variant.`
				)
			end
		elseif reward.kind == "SessionPass" then
			-- Welle E 08.12.2026: gleich wahrscheinlich unter den Pässen des Pools, die der Spieler noch nicht hat
			local config = PlaytimeRewards.sessionPass or {}
			local names: { string } = {}
			for _, key in (if type(config.pool) == "table" then config.pool else {}) do
				-- 16.12.2026 (Wunsch des Nutzers): auch Dev-Product (Saison-Pass Premium)
				local pass = (Monetization.gamepassByKey and Monetization.gamepassByKey[key])
					or (Monetization.productByKey and Monetization.productByKey[key])
				table.insert(names, if pass then pass.displayName else tostring(key))
			end
			local fallback = math.floor(num(config.fallbackAmount, 0))
			table.insert(
				lines,
				if #names == 1
					then `{reward.label} ({reward.minutes} min): fixed, no randomness. If you already own it: {fallback} {Economy.currency.displayName}.`
					else `{reward.label} ({reward.minutes} min): a random game pass you don't own yet, all equally likely ({table.concat(names, ", ")}). Lasts until you leave the server. If you own all: {fallback} {Economy.currency.displayName}.`
			)
		elseif reward.kind == "Coins" then
			-- Welle E 08.12.2026
			table.insert(
				lines,
				`{reward.label} ({reward.minutes} min): fixed, {Luck.formatInteger(num(reward.amount, 0))} coins or {math.floor(num(reward.petSeconds, 0))} s of pet income (whichever is higher), no randomness.`
			)
		else
			table.insert(lines, `{reward.label} ({reward.minutes} min): fixed, no randomness.`)
		end
	end
	return lines
end

function PlaytimeService.getState(player: Player): { [string]: any }?
	local st = states[player]
	if st == nil then
		return nil
	end
	return buildState(player, st)
end

--- Aktivität melden (Eingabe, Bewegung, oder aus einem anderen Dienst). Wartet nie.
function PlaytimeService.markActive(player: Player)
	local st = states[player]
	if st == nil then
		return
	end
	st.lastActivity = os.clock()
	if st.afk then
		st.afk = false
		if st.ready then
			pushState(player, st, nil, nil)
		end
	end
end

--- Welle A 08.12.2026: true, wenn der Spieler gerade AFK ist (seit `afkSeconds` keine Eingabe/Bewegung)
--- oder noch nicht erfasst wird (Profil nicht geladen). Rechnet live, wartet nie. Für das Pet-Einkommen
--- (CompanionService). STUDIO-TEST: mit afkSeconds = 30 prüfen, dass Pets nach 30 s ohne Eingabe stoppen.
function PlaytimeService.isAfk(player: Player): boolean
	local st = states[player]
	if st == nil or not st.ready then
		return true
	end
	return st.afk or (os.clock() - st.lastActivity > AFK_SECONDS)
end

--- Ablaufzeit des Zeit-Boosts für den Gamepass `passKey` (Server-Unixzeit, 0 = keiner).
function PlaytimeService.getBoostExpiry(player: Player, passKey: string): number
	if not isAllowedBoost(passKey) then
		return 0
	end
	local ok, value = pcall(Data.getPotionExpiry, player, BOOST_PREFIX .. passKey)
	return if ok then num(value, 0) else 0
end

--- true, solange der Zeit-Boost für den Gamepass `passKey` wirkt (kein echter Besitz).
function PlaytimeService.isBoostActive(player: Player, passKey: string): boolean
	return PlaytimeService.getBoostExpiry(player, passKey) > os.time()
end

--- Gezählte Sekunden jetzt ins Profil schreiben (wartet nie).
function PlaytimeService.flush(player: Player)
	local st = states[player]
	if st and st.ready then
		flush(player, st)
	end
end

--[[
	Welle B 08.12.2026 (Wochen-Champion, LeaderboardService/Weekly.luau): legt `entry` ins Abhol-Fach von `profile`.
	NUR innerhalb eines Data.update-Callbacks aufrufen (ändert die Profil-Tabelle, wartet nie). So kann der Aufrufer
	seinen eigenen Merker im selben Schritt setzen (unteilbar).
	Erlaubt sind Dino-Einträge { kind = "Dino", rarity, count?, variant?, champion? }. `champion` (Text) macht den
	Eintrag einmalig (nie zusammengelegt) und lässt die Art aus allen Welten wählen.
	Rückgabe: true = eingetragen, false = ungültig oder Fach voll (mailboxMax).
]]
function PlaytimeService.addMailboxEntry(profile: any, entry: any): boolean
	if type(profile) ~= "table" or type(entry) ~= "table" or entry.kind ~= "Dino" then
		return false
	end
	if type(entry.rarity) ~= "string" or Rarities.get(entry.rarity) == nil then
		return false
	end
	local clean: { [string]: any } = {
		kind = "Dino",
		rarity = entry.rarity,
		count = math.clamp(math.floor(num(entry.count, 1)), 1, ENTRY_MAX_COUNT),
	}
	if type(entry.variant) == "string" and Config.Variants.isValidId(entry.variant) then
		clean.variant = entry.variant
	end
	if isIdString(entry.champion) then
		clean.champion = entry.champion
	end
	if type(profile.mailbox) ~= "table" then
		profile.mailbox = {}
	end
	return mergeEntry(profile.mailbox, clean)
end

--[[
	13.12.2026 (Index-Belohnung je Seltenheit, Gruppen-Board; Wunsch des Nutzers): vergibt eine Liste von Belohnungen
	im Format von Config/PlaytimeRewards (kind = "Coins" | "Currency" | "Potion" | "Boost" | "Dino", ohne minutes;
	"Dino" zusätzlich count?). Was nicht ausgeliefert werden kann (Inventar voll, Fehler), kommt ins Abhol-Fach.
	Der Aufrufer merkt sich das Abholen VORHER selbst (Data.update), damit nichts doppelt vergeben wird.
	Meldungen gehen wie bei den Spielzeit-Belohnungen an den Spieler (notify). Wartet nie.
	Rückgabe: (true, Meldungen, Dinos) oder (false, Fehlercode): "notLoaded" oder "invalid" (dann wurde nichts vergeben).
	Dinos = die ausgelieferten Dinos { dinoId, variant, rarity, name, hybrid } (Index: Bildschirm je Dino, 22.12.2026).
]]
function PlaytimeService.grantRewards(player: Player, list: any, label: string?, quiet: (boolean | string)?): (boolean, any, { any }?)
	if getProfile(player) == nil then
		return false, "notLoaded"
	end
	if type(list) ~= "table" or #list == 0 then
		return false, "invalid"
	end
	local entries: { { [string]: any } } = {}
	for index, raw in list do
		if type(raw) ~= "table" then
			return false, "invalid"
		end
		local spec = table.clone(raw)
		spec.minutes = 1
		spec.label = if type(label) == "string" then label else nil
		local reward, why = checkReward(spec)
		if reward == nil or reward.kind == "SessionPass" then
			warn(`[PlaytimeService] grantRewards[{index}] ungültig: {why or "SessionPass nicht erlaubt"}`)
			return false, "invalid"
		end
		local entry = rewardToEntry(reward, 1, player)
		if entry.kind == "Dino" then
			entry.count = math.clamp(math.floor(num(raw.count, 1)), 1, ENTRY_MAX_COUNT)
		end
		table.insert(entries, entry)
	end
	local messages: { string } = {}
	local flags: Flags = { refreshDraw = false, dinos = {} }
	local leftover: { { [string]: any } } = {}
	local dinoMessages: { string } = {}
	for _, entry in entries do
		local first = #messages + 1
		local delivered, _code = grantEntry(player, entry, label, messages, flags)
		if entry.kind == "Dino" then
			for i = first, #messages do
				table.insert(dinoMessages, messages[i])
			end
			local left = math.max(math.floor(num(entry.count, 1)) - delivered, 0)
			if left > 0 then
				local rest = table.clone(entry)
				rest.count = left
				table.insert(leftover, rest)
			end
		elseif delivered <= 0 then
			table.insert(leftover, entry)
		end
	end
	if #leftover > 0 then
		local stored = 0
		Data.update(player, function(p: any)
			if type(p.mailbox) ~= "table" then
				p.mailbox = {}
			end
			for _, entry in leftover do
				if mergeEntry(p.mailbox, entry) then
					stored += 1
				end
			end
		end)
		if stored > 0 then
			table.insert(messages, text("toMailbox", { label = label or text("mailboxLabel") }))
		end
		if stored < #leftover then
			warn(`[PlaytimeService] grantRewards: {#leftover - stored} Eintrag/Einträge für {player.Name} passten nicht ins Abhol-Fach.`)
		end
	end
	if flags.refreshDraw then
		refreshDraw(player)
	end
	saveSoon(player)
	-- 16.12.2026: quiet (Meteor-Krater) = keine Meldung pro Belohnung, nur der Hinweis aufs Abhol-Fach
	local shown = messages
	-- 21.12.2026: quiet = "dinos" (Index): nur welche Dinos es wurden, der Rest steht im Belohnungs-Fenster
	if quiet == true or quiet == "dinos" then
		shown = if quiet == "dinos" then dinoMessages else {}
		local note = text("toMailbox", { label = label or text("mailboxLabel") })
		for _, m in messages do
			if m == note then
				table.insert(shown, m)
			end
		end
	end
	PlaytimeService.notify(player, if #shown > 0 then shown else nil)
	return true, messages, flags.dinos
end

--- Welle B 08.12.2026: schickt den Stand (Abhol-Fach-Zahl) mit Meldungen an den Spieler. Hört der Client noch nicht
--- zu, kommen die Meldungen mit der Antwort auf GetState. Wartet nie.
function PlaytimeService.notify(player: Player, messages: { string }?)
	local st = states[player]
	if st == nil then
		return
	end
	if not st.ready then
		if messages then
			bufferMessages(st, messages)
		end
		return
	end
	pushState(player, st, nil, if messages and #messages > 0 then messages else nil)
end

--[[
	Welle E 08.12.2026: Darf "Alle überspringen" gekauft werden? Wartet nie.
	Rückgabe: (true, "ok") oder (false, Code): "skipAllDisabled" (aus), "notLoaded", "skipAllNotNeeded" (jede
	Belohnung der Sitzung ist schon bereit oder abgeholt). MonetizationService prüft das vor dem Kauf-Fenster.
]]
function PlaytimeService.canSkipAll(player: Player): (boolean, string)
	local enabled = skipAllConfig()
	if not ENABLED or not enabled then
		return false, "skipAllDisabled"
	end
	local st = states[player]
	if st == nil or not st.ready or not Data.isLoaded(player) then
		return false, "notLoaded"
	end
	local profile = getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	if not hasLockedReward(profile, st) then
		return false, "skipAllNotNeeded"
	end
	return true, "ok"
end

--[[
	Welle E 08.12.2026: "Alle überspringen" ausführen (nach dem Robux-Kauf, MonetizationService-Gutschrift).
	Setzt die Sekunden der Sitzung auf die letzte Stufe: alle Belohnungen sind sofort abholbar (auch der
	Sitzungs-Pass). Die Spielzeit über alle Tage (playtime.total) zählt das NICHT mit. WARTET NIE (Kauf-Gutschrift).
	Rückgabe: (true, "ok") oder (false, Code wie canSkipAll). Bei false erstattet MonetizationService.
	STUDIO-TEST: Produkt PlaytimeSkipAll im Studio kaufen: alle Felder "Abholen", danach "Alle abholen" gibt alles.
]]
function PlaytimeService.skipAll(player: Player): (boolean, string)
	local can, code = PlaytimeService.canSkipAll(player)
	if not can then
		return false, code
	end
	local st = states[player] :: PlayerState
	flush(player, st, true)
	local target = lastRewardSeconds()
	local ok, applied = Data.update(player, function(p: any)
		local playtime = p.playtime
		playtime.seconds = math.clamp(math.max(math.floor(num(playtime.seconds, 0)), target), 0, sessionMaxSeconds)
		playtime.lastSeen = os.time()
		return true
	end)
	if not ok or applied ~= true then
		return false, "notLoaded"
	end
	local newlyReady = collectNewlyReady(player, st)
	pushState(player, st, if #newlyReady > 0 then newlyReady else nil, { text("skipAllDone") })
	-- kein saveSoon: Data.processReceipt speichert nach der Gutschrift selbst
	return true, "ok"
end

---------------------------------------------------------------------------
-- Nur Admin-Panel (ConsoleTests, 22.12.2026): nächste Belohnung sofort bereit, die Anzeige oben erscheint
---------------------------------------------------------------------------

--- login = Tagesbelohnung statt Spielzeit-Belohnung. Sind alle abgeholt, beginnt die Reihe von vorne.
function PlaytimeService.testReady(player: Player, login: boolean): boolean
	local st, profile = states[player], getProfile(player)
	if st == nil or not st.ready or profile == nil or not ENABLED then
		return false
	end
	if login then
		Data.update(player, function(p: any)
			p.playtime.loginDay = utcDay() - 1
		end)
		local pos = dailyInfo(getProfile(player))
		pushState(player, st, { text("dailyReady", { day = pos }) }, nil)
		return true
	end
	flush(player, st, true)
	local target: number? = nil
	for _, reward in rewards do
		if not isClaimed(profile, reward.minutes) then
			target = reward.minutes
			if totalSeconds(profile, st) < reward.minutes * 60 then
				break
			end
		end
	end
	local again = target == nil
	local goal: number = target or rewards[1].minutes
	Data.update(player, function(p: any)
		if again then
			p.playtime.claimed = {}
			p.playtime.seconds = 0
		end
		p.playtime.seconds = math.max(math.floor(num(p.playtime.seconds, 0)), goal * 60)
	end)
	st.notified = {}
	pushState(player, st, collectNewlyReady(player, st), nil)
	return true
end

---------------------------------------------------------------------------
-- Takt: zählen, AFK, Speichern, Abgleich
---------------------------------------------------------------------------

local function getRootPosition(player: Player): Vector3?
	local character = player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function tickPlayer(player: Player, st: PlayerState, now: number)
	if not st.ready or not Data.isLoaded(player) then
		st.lastTick = now
		return
	end
	local dt = math.clamp(now - st.lastTick, 0, MAX_TICK_SECONDS)
	st.lastTick = now
	local dirty = false

	-- Bewegung (grob): HumanoidRootPart weiter als MOVE_MIN_STUDS bewegt
	-- STUDIO-TEST: Teleport (Portal, Kampf-Arena, Respawn) zählt auch als Bewegung; Stehen in der Zieh-UI ohne
	-- Eingabe wird nach afkSeconds "Pausiert". Mit afkSeconds = 30 prüfen.
	if now - st.lastMoveCheck >= MOVE_CHECK_SECONDS then
		st.lastMoveCheck = now
		local position = getRootPosition(player)
		local last = st.lastPosition
		if position and last and (position - last).Magnitude >= MOVE_MIN_STUDS then
			st.lastActivity = now
		end
		if position then
			st.lastPosition = position
		end
	end

	local afk = now - st.lastActivity > AFK_SECONDS
	if afk ~= st.afk then
		st.afk = afk
		dirty = true
	end

	-- Welle E 08.12.2026: kein Tageswechsel mehr. Die Sitzung läuft, bis der Spieler länger als
	-- session.resumeSeconds weg ist (geprüft beim nächsten Laden, ensureSession).
	local messages: { string } = {}

	if ENABLED and not afk then
		st.pending += dt
	end

	local newlyReady = collectNewlyReady(player, st)
	if #newlyReady > 0 then
		dirty = true
	end
	-- Münzen-Wirtschaft 08.12.2026: Meilensteine über alle Tage (Auto-Ziehen nach 60 Min.)
	if checkMilestones(player, st, messages) then
		dirty = true
	end

	if now - st.lastFlush >= SAVE_INTERVAL then
		-- Welle E 08.12.2026: ohne neue Sekunden (AFK) lastSeen nur alle STAMP_INTERVAL stempeln (Absturz: Sitzung
		-- bleibt erhalten, weil der Stempel höchstens resumeSeconds / 3 alt ist)
		flush(player, st, now - st.lastStamp >= STAMP_INTERVAL)
	end

	if dirty or #messages > 0 or now - st.lastSync >= SYNC_INTERVAL then
		pushState(
			player,
			st,
			if #newlyReady > 0 then newlyReady else nil,
			if #messages > 0 then messages else nil
		)
	end
end

---------------------------------------------------------------------------
-- Spieler
---------------------------------------------------------------------------

local function onProfileLoaded(player: Player)
	if player.Parent ~= Players then
		return
	end
	local st = newState(player)
	if st.ready then
		return
	end
	local now = os.clock()
	st.ready = true
	st.pending = 0
	st.lastTick = now
	st.lastActivity = now
	st.lastFlush = now
	st.lastMoveCheck = now
	st.lastPosition = getRootPosition(player)
	st.afk = false

	local messages: { string } = {}
	-- Welle E 08.12.2026: Sitzung weiterführen oder neu beginnen (Schutz gegen Rejoin-Farm)
	if not ensureSession(player, st, messages) then
		-- weiter in derselben Sitzung: Zeitstempel sofort erneuern
		flush(player, st, true)
	end
	-- Abhol-Fach beim Beitritt ausliefern, soweit Platz ist.
	local flags: Flags = { refreshDraw = false }
	local delivered = deliverMailbox(player, messages, flags)
	if flags.refreshDraw then
		refreshDraw(player)
	end
	if delivered then
		saveSoon(player)
	end
	local newlyReady = collectNewlyReady(player, st)
	-- 13.12.2026: Login-Serie: Tagesbelohnung bereit -> Banner beim Beitreten
	if DAILY_ON then
		local pos, claimedToday = dailyInfo(getProfile(player))
		if not claimedToday then
			table.insert(newlyReady, text("dailyReady", { day = pos }))
		end
	end
	checkMilestones(player, st, messages) -- Münzen-Wirtschaft 08.12.2026
	pushState(player, st, if #newlyReady > 0 then newlyReady else nil, if #messages > 0 then messages else nil)
end

--- Letzte Gelegenheit vor dem Speichern beim Verlassen: gezählte Sekunden schreiben (wartet nie).
local function onProfileReleasing(player: Player)
	local st = states[player]
	if st and st.ready then
		flush(player, st, true) -- Welle E 08.12.2026: lastSeen stempeln (Weitermachen beim Wiederkommen)
	end
end

local function onPlayerAdded(player: Player)
	newState(player)
end

local function onPlayerRemoving(player: Player)
	local st = states[player]
	if st and st.ready and Data.isLoaded(player) then
		flush(player, st, true)
	end
	states[player] = nil
end

---------------------------------------------------------------------------
-- Remote-Handler (Client schickt nur Wünsche; alles wird geprüft)
---------------------------------------------------------------------------

local function onActivity(player: Player)
	if not Net.rateLimit(player, "Playtime.Activity", ACTIVITY_RATE) then
		return
	end
	PlaytimeService.markActive(player)
end

local function onGetState(player: Player): any
	if not Net.rateLimit(player, "Playtime.GetState", GETSTATE_RATE) then
		return nil
	end
	if player.Parent ~= Players then
		return nil
	end
	-- Zustand auch anlegen, wenn der Client vor dem Laden des Profils fragt: dann kommen alle späteren
	-- Stände als Playtime.State.
	-- STUDIO-TEST: Beitritt mit gefülltem Abhol-Fach: Meldungen kommen genau einmal (Puffer pendingMessages).
	local st = newState(player)
	st.clientReady = true
	local payload = buildState(player, st)
	if #st.pendingMessages > 0 then
		payload.messages = st.pendingMessages
		st.pendingMessages = {}
	end
	return payload
end

--- Welle E 08.12.2026: Knopf "Alle überspringen". Prüft und öffnet das Robux-Kauf-Fenster
--- (MonetizationService.requestPurchase). Die Wirkung kommt erst mit der Kauf-Gutschrift (PlaytimeService.skipAll).
--- Antwort: eigene Ablehnung { ok = false, code, message } oder die Antwort von MonetizationService.requestPurchase
--- (code "oddsRequired" + odds beim ersten Druck, danach ok = true und das Roblox-Kauf-Fenster).
local function onSkipAll(player: Player): any
	if not Net.rateLimit(player, "Playtime.SkipAll", 1) then
		return { ok = false, code = "tooFast", message = text("tooFast") }
	end
	local can, code = PlaytimeService.canSkipAll(player)
	if not can then
		return { ok = false, code = code, message = text(code) }
	end
	local _, productKey = skipAllConfig()
	local service = getService("MonetizationService")
	if service == nil or type(service.requestPurchase) ~= "function" then
		return { ok = false, code = "skipAllDisabled", message = text("skipAllDisabled") }
	end
	local ok, result = pcall(service.requestPurchase, player, productKey)
	if not ok or type(result) ~= "table" then
		warn(`[PlaytimeService] SkipAll-Kauf für {player.Name}: {result}`)
		return { ok = false, code = "failed", message = text("failed") }
	end
	-- Antwort von MonetizationService.requestPurchase durchreichen (z. B. "oddsRequired" mit odds: Chancen zeigen,
	-- dann SkipAll nochmal aufrufen; ok = true: Kauf-Fenster offen)
	return result
end

local function onClaim(player: Player, what: any): any
	if not Net.rateLimit(player, "Playtime.Claim", CLAIM_RATE) then
		return makeResult(false, "tooFast", {}, nil)
	end
	local st = states[player]
	if st then
		st.clientReady = true
	end
	PlaytimeService.markActive(player)
	return PlaytimeService.claim(player, what)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function PlaytimeService:Init()
	validateRewards()
	validateMilestones() -- Münzen-Wirtschaft 08.12.2026
	remotes.State = Net.event(SYSTEM, "State")
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Claim = Net.func(SYSTEM, "Claim")
	remotes.Activity = Net.event(SYSTEM, "Activity")
	remotes.SkipAll = Net.func(SYSTEM, "SkipAll") -- Welle E 08.12.2026
end

function PlaytimeService:Start()
	remotes.Activity.OnServerEvent:Connect(onActivity)
	remotes.GetState.OnServerInvoke = function(player: Player): any
		local ok, payload = pcall(onGetState, player)
		if not ok then
			warn(`[PlaytimeService] GetState für {player.Name}: {payload}`)
			return nil
		end
		return payload
	end
	remotes.Claim.OnServerInvoke = function(player: Player, what: any): any
		local ok, payload = pcall(onClaim, player, what)
		if not ok then
			warn(`[PlaytimeService] Claim für {player.Name}: {payload}`)
			return makeResult(false, "failed", {}, nil)
		end
		return payload
	end
	-- Welle E 08.12.2026: "Alle überspringen" (Robux)
	remotes.SkipAll.OnServerInvoke = function(player: Player): any
		local ok, payload = pcall(onSkipAll, player)
		if not ok then
			warn(`[PlaytimeService] SkipAll für {player.Name}: {payload}`)
			return { ok = false, code = "failed", message = text("failed") }
		end
		return payload
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	Data.ProfileLoaded:Connect(function(player: Player)
		local ok, err = pcall(onProfileLoaded, player)
		if not ok then
			warn(`[PlaytimeService] Beitritt {player.Name}: {err}`)
		end
	end)
	Data.ProfileReleasing:Connect(function(player: Player)
		local ok, err = pcall(onProfileReleasing, player)
		if not ok then
			warn(`[PlaytimeService] Verlassen {player.Name}: {err}`)
		end
	end)
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			task.spawn(onProfileLoaded, player)
		end
	end

	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			local now = os.clock()
			for player, st in states do
				if player.Parent == Players then
					local ok, err = pcall(tickPlayer, player, st, now)
					if not ok then
						warn(`[PlaytimeService] Takt {player.Name}: {err}`)
					end
				end
			end
		end
	end)
end

return PlaytimeService
