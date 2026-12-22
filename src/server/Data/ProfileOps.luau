--!strict
--[[
	Data/ProfileOps.luau – alle Änderungen an einem Profil als reine, geprüfte Operationen.

	Regeln für JEDE Funktion hier:
	- Sie arbeitet nur auf der übergebenen Profil-Tabelle und wartet nie (kein Yield).
	  Dadurch ist jede Operation unteilbar: erst alles prüfen, dann alles ändern.
	- Schlägt die Prüfung fehl, wird NICHTS geändert und ein Fehlercode (Text) zurückgegeben.
	- Sie weiss nichts von Spielern, Sitzungen oder DataStores (das macht Sessions/init).

	Andere Systeme rufen diese Funktionen nicht direkt auf, sondern über die API in init.luau.

	Fehlercodes: "invalidArgument", "invalidDinoId", "unknownDinoId", "invalidVariant",
	"invalidLevel", "invalidXp", "invalidAmount", "inventoryFull", "notOwned", "inTrade",
	"locked", "duplicate", "insufficientFunds", "tooMany", "alreadyClaimed", "notPremium",
	"alreadyFossilized", "levelTooLow", "limitReached", "noStock", "pendingLimit".
	Rebirth (07.12.2026): "stale", "maxReached", "capNotReached", "worldLocked".
	Münzen (08.12.2026): "insufficientCoins".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.DataConfig)
local Util = require(script.Parent.Util)

local ProfileTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"):WaitForChild("Profile"))
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs) :: any
local Dragons = require(ReplicatedStorage.Shared.Config.Dragons) :: any
local Christmas = require(ReplicatedStorage.Shared.Config.Christmas) :: any

type Profile = ProfileTypes.Profile
type DinoInstance = ProfileTypes.DinoInstance

--- Beschreibung eines neuen Dinos. Die uid vergibt immer der Daten-Dienst.
export type DinoSpec = {
	dinoId: string,
	variant: string?, -- Standard "None"
	level: number?, -- Standard 1
	xp: number?, -- Standard 0
	isHybrid: boolean?, -- Standard false
	fossilized: boolean?, -- Standard false
	paid: boolean?, -- mit Robux geöffnet
}

--- Auftrag für ProfileOps.exchange (alles oder nichts).
export type ExchangeRequest = {
	remove: { string }?, -- uids, die verbraucht werden
	spend: number?, -- Zweitwährung, die abgezogen wird
	earn: number?, -- Zweitwährung, die gutgeschrieben wird
	earnCoins: number?, -- Münzen-Wirtschaft 08.12.2026: Münzen, die gutgeschrieben werden (Verkauf)
	spendCoins: number?, -- Münzen-Wirtschaft 08.12.2026: Münzen, die abgezogen werden (z. B. Packs, Welle B)
	add: { DinoSpec }?, -- neue Dinos
	allowLocked: boolean?, -- true: auch vom Spieler geschützte Dinos entfernen
	reason: string?, -- Münzen-Wirtschaft 08.12.2026: Grund für Data.CoinsChanged (z. B. "sell"), nur Anzeige
}

export type BattleOptions = {
	countsForRecord: boolean?, -- Standard true: zählt für wins/losses
	countsForStreak: boolean?, -- Standard true: zählt für die Siegesserie
	countsForLuck: boolean?, -- Standard true: Sieg zählt für luckWins
}

local ProfileOps = {}

---------------------------------------------------------------------------
-- Prüfer für Dino-IDs (optional, von aussen gesetzt)
---------------------------------------------------------------------------

local dinoIdValidator: ((dinoId: string, isHybrid: boolean) -> boolean)? = nil

-- Einmaliges, kontogebundenes Geschenk. Die Empfänger-ID kommt nur von der
-- geladenen Server-Sitzung, niemals aus DinoSpec, Handel oder einem Remote.
local GODLY_RECIPIENT = 1970751260 -- CrosseKrabbe11
local GODLY_PAIR = { "Aureon", "Malgrath" }
-- 20.12.2026 Kronarok: Bestenlisten-Belohnung (LeaderboardService/Weekly.luau), kontogebunden wie die Godlys:
-- kommt gesperrt ins Inventar, der Schutz lässt sich nicht lösen, nie handelbar.
local BOUND_REWARD = { "Kronarok" }

local function mayCollect(dinoId: string, isHybrid: boolean, godlyGrant: boolean?): boolean
	if table.find(GODLY_PAIR, dinoId) then
		return godlyGrant == true and not isHybrid
	end
	local validate = dinoIdValidator
	return validate == nil or validate(dinoId, isHybrid)
end

--- Setzt eine Zusatzprüfung für Dino-IDs (z. B. gegen die Listen in Shared.Config/Shared.Data).
--- Unveröffentlichte Dinos bleiben auch ohne zusätzlichen Prüfer gesperrt.
function ProfileOps.setDinoIdValidator(validator: ((dinoId: string, isHybrid: boolean) -> boolean)?)
	dinoIdValidator = validator
end

---------------------------------------------------------------------------
-- Zählen und Plätze
---------------------------------------------------------------------------

-- Anzahl Dinos pro Profil-Tabelle (wird nicht gespeichert; schwache Schlüssel).
local dinoCounts: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

--- Zählt die Dinos neu durch (nach direkten Änderungen an profile.dinos nötig).
function ProfileOps.recount(profile: Profile): number
	local count = 0
	for _ in profile.dinos do
		count += 1
	end
	dinoCounts[profile] = count
	return count
end

function ProfileOps.getDinoCount(profile: Profile): number
	local count = dinoCounts[profile]
	if count == nil then
		return ProfileOps.recount(profile)
	end
	return count
end

--- Plätze, die für eingehende Dinos offener Handel reserviert sind.
function ProfileOps.getReservedSlots(profile: Profile): number
	local reserved = 0
	for _, pending in profile.pendingTrades do
		local net = pending.receiveCount - #pending.give
		if net > 0 then
			reserved += net
		end
	end
	return reserved
end

--[[
	21.12.2026 (Wunsch des Nutzers, zweite Fassung):
	  - Dino in den Park stellen: er bleibt im Inventar und im Team und steht zusätzlich im Park.
	  - Rebirth: er verschwindet aus Inventar und Team, bleibt aber im Park. Dann ist er ein Ausstellungsstück
	    (dino.saved = true): braucht keinen Inventar-Platz, man kann ihn nicht benutzen, nur freilassen (releaseParkDino).
	Er bleibt in profile.dinos, der Park-Platz zeigt auf ihn.
]]
--- uid -> true für alle Ausstellungsstücke (stehen im Park, liegen nicht im Inventar).
function ProfileOps.exhibitSet(profile: Profile): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, placement in profile.park.placements do
		local dino: any = profile.dinos[placement.uid]
		if dino ~= nil and dino.saved == true then
			set[placement.uid] = true
		end
	end
	return set
end

--- Anzahl Dinos im Inventar (ohne Ausstellungsstücke).
function ProfileOps.getInventoryCount(profile: Profile): number
	return ProfileOps.getDinoCount(profile) - Util.countKeys(ProfileOps.exhibitSet(profile))
end

--- Freie Inventarplätze (nie negativ).
function ProfileOps.getFreeSlots(profile: Profile): number
	local free = profile.inventorySlots - ProfileOps.getInventoryCount(profile) - ProfileOps.getReservedSlots(profile)
	return math.max(0, free)
end

---------------------------------------------------------------------------
-- Interne Bausteine
---------------------------------------------------------------------------

local function removeFromList(list: { string }, uid: string)
	local index = table.find(list, uid)
	while index do
		table.remove(list, index)
		index = table.find(list, uid)
	end
end

--- Prüft eine uid-Liste: echte Liste aus Texten, ohne Doppelte, höchstens maxLength.
local function checkUidList(uids: any, maxLength: number): (boolean, string?)
	if type(uids) ~= "table" or not Util.isArray(uids) then
		return false, "invalidArgument"
	end
	if #uids > maxLength then
		return false, "tooMany"
	end
	local seen: { [string]: boolean } = {}
	for _, uid in uids do
		if type(uid) ~= "string" then
			return false, "invalidArgument"
		end
		if seen[uid] then
			return false, "duplicate"
		end
		seen[uid] = true
	end
	return true, nil
end

local function markLexiconRaw(profile: Profile, dinoId: string, variant: string, isHybrid: boolean): boolean
	local book = if isHybrid then profile.lexicon.hybrids else profile.lexicon.dinos
	local entry = book[dinoId]
	if entry == nil then
		entry = {}
		book[dinoId] = entry
	end
	if entry[variant] then
		return false
	end
	entry[variant] = true
	return true
end

--- Baut aus einer Beschreibung einen fertigen Dino (mit neuer uid) oder liefert einen Fehlercode.
local function buildDino(profile: Profile, spec: any, now: number, godlyGrant: boolean?): (DinoInstance?, string?)
	if type(spec) ~= "table" then
		return nil, "invalidArgument"
	end

	local dinoId = spec.dinoId
	if not Util.isIdString(dinoId, Config.MaxIdLength) then
		return nil, "invalidDinoId"
	end
	if spec.isHybrid ~= nil and type(spec.isHybrid) ~= "boolean" then
		return nil, "invalidArgument"
	end
	if spec.fossilized ~= nil and type(spec.fossilized) ~= "boolean" then
		return nil, "invalidArgument"
	end
	-- 13.12.2026: Herkunfts-Ei (z. B. "Trias_4"), optional
	if spec.egg ~= nil and not Util.isIdString(spec.egg, Config.MaxIdLength) then
		return nil, "invalidArgument"
	end
	local isHybrid = spec.isHybrid == true
	if not mayCollect(dinoId, isHybrid, godlyGrant) then
		return nil, "unknownDinoId"
	end

	local variant = if spec.variant == nil then "None" else spec.variant
	if type(variant) ~= "string" or not Config.Variants[variant] then
		return nil, "invalidVariant"
	end

	local level = if spec.level == nil then 1 else spec.level
	if not Util.isInteger(level) or level < 1 or level > Config.MaxDinoLevel then
		return nil, "invalidLevel"
	end

	local xp = if spec.xp == nil then 0 else spec.xp
	if not Util.isFiniteNumber(xp) or xp < 0 or xp > Config.MaxDinoXp then
		return nil, "invalidXp"
	end

	local uid = Util.newId()
	while profile.dinos[uid] ~= nil do
		uid = Util.newId()
	end

	local dino: DinoInstance = {
		uid = uid,
		dinoId = dinoId,
		variant = variant,
		level = level,
		xp = math.floor(xp),
		fossilized = spec.fossilized == true,
		isHybrid = isHybrid,
		obtainedAt = now,
		egg = spec.egg,
		paid = if spec.paid == true then true else nil,
	}
	return dino, nil
end

--- 21.12.2026 (Wunsch des Nutzers): Weihnachts-Dinos wachsen mit dem Spieler. Ihr Herkunfts-Ei (Stärke) ist immer das
--- Spezial-Ei des höchsten offenen Dino-Zeitalters. Rückgabe: Anzahl geänderter Dinos.
local function growEggOf(profile: Profile): string
	return Eggs.highestOpenAge(profile.ageProgress) .. "_7"
end
local function growChristmasDinos(profile: Profile): number
	return Christmas.growDinos(profile.dinos, growEggOf(profile))
end

--- Trägt einen fertigen Dino ein. Rückgabe: true, wenn das Lexikon dadurch einen neuen Eintrag bekam.
local function insertDino(profile: Profile, dino: DinoInstance): boolean
	local count = ProfileOps.getDinoCount(profile)
	if Christmas.isGrowing(dino) then -- auch nach einem Handel: gleich auf dem Stand des neuen Besitzers
		Christmas.growDinos({ dino }, growEggOf(profile))
	end
	profile.dinos[dino.uid] = dino
	dinoCounts[profile] = count + 1
	local highest = profile.stats.highestLevel or 0
	if dino.level > highest then
		profile.stats.highestLevel = dino.level
	end
	return markLexiconRaw(profile, dino.dinoId, dino.variant, dino.isHybrid)
end

--- Nur für das einmalige Geschenk und die freigeschaltete Test-Konsole.
--- Ergänzt fehlende Godlys gemeinsam, auch bei vollem Inventar. Kein Beleg für Test-Vergaben.
function ProfileOps.grantMissingGodlies(profile: Profile, now: number, revealed: {string}?): number?
	local owned: { [string]: boolean } = {}
	for _, dino in profile.dinos do
		if table.find(GODLY_PAIR, dino.dinoId) then
			owned[dino.dinoId] = true
		end
	end
	local gifts: { DinoInstance } = {}
	for _, id in GODLY_PAIR do
		if not owned[id] then
			local gift, err = buildDino(profile, { dinoId = id }, now, true)
			if gift == nil then
				warn(`[Data] Godly-Geschenk {id}: {err}`)
				return nil
			end
			gift.locked = true
			table.insert(gifts, gift)
		end
	end
	for _, gift in gifts do
		insertDino(profile, gift)
		if revealed then table.insert(revealed, gift.dinoId) end
	end
	return #gifts
end

--- Einmaliges Geschenk beim Laden vor ProfileLoaded.
function ProfileOps.grantGodlyPair(profile: Profile, userId: number, now: number, revealed: {string}?): boolean
	if userId ~= GODLY_RECIPIENT or profile.extra.GodlyPairGrantedAt ~= nil then
		return false
	end
	if ProfileOps.grantMissingGodlies(profile, now, revealed) == nil then
		return false
	end
	profile.extra.GodlyPairGrantedAt = now
	return true
end

--- Löscht einen Dino samt aller Verweise (Team, Begleiter, Park). Ohne Prüfung.
local function deleteDino(profile: Profile, uid: string)
	if profile.dinos[uid] == nil then
		return
	end
	local count = ProfileOps.getDinoCount(profile)
	removeFromList(profile.team, uid)
	removeFromList(profile.companions, uid)
	for slotKey, placement in profile.park.placements do
		if placement.uid == uid then
			profile.park.placements[slotKey] = nil
		end
	end
	profile.dinos[uid] = nil
	dinoCounts[profile] = count - 1
end

--- 15.12.2026: liegt der Dino im Tresor (Robux-Dino, Zeitalter noch zu)?
local function vaulted(profile: any, dino: any): boolean
	return Eggs.vaultAge(dino, profile.ageProgress) ~= nil
end

local function checkRemovable(profile: Profile, uid: any, allowLocked: boolean): (boolean, string?)
	if type(uid) ~= "string" then
		return false, "invalidArgument"
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		return false, "notOwned"
	end
	if dino.tradeId ~= nil then
		return false, "inTrade"
	end
	if ProfileOps.exhibitSet(profile)[uid] then
		return false, "inPark"
	end
	if vaulted(profile, dino) then
		return false, "vaultLocked"
	end
	if dino.locked == true and not allowLocked then
		return false, "locked"
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Dinos
---------------------------------------------------------------------------

--[[
	Fügt mehrere Dinos hinzu (alle oder keinen).
	Rückgabe bei Erfolg: (uids, nil, isNew) – isNew[i] == true, wenn Dino i einen neuen
	Lexikon-Eintrag ergab. Bei Fehler: (nil, Fehlercode).
]]
function ProfileOps.addDinos(
	profile: Profile,
	specs: any,
	now: number,
	ignoreCapacity: boolean?
): ({ string }?, string?, { boolean }?)
	if type(specs) ~= "table" or not Util.isArray(specs) or #specs == 0 then
		return nil, "invalidArgument", nil
	end
	if #specs > Config.MaxDinosPerCall then
		return nil, "tooMany", nil
	end

	local built: { DinoInstance } = {}
	for index = 1, #specs do
		local dino, err = buildDino(profile, specs[index], now)
		if dino == nil then
			return nil, err, nil
		end
		built[index] = dino
	end

	if not ignoreCapacity and ProfileOps.getFreeSlots(profile) < #built then
		return nil, "inventoryFull", nil
	end

	local uids: { string } = {}
	local isNew: { boolean } = {}
	for index, dino in built do
		uids[index] = dino.uid
		isNew[index] = insertDino(profile, dino)
	end
	return uids, nil, isNew
end

--[[
	Entfernt mehrere Dinos (alle oder keinen). Dinos im Handel können nie entfernt werden,
	vom Spieler geschützte nur mit allowLocked.
	Rückgabe: (true, nil, entfernteDinos) oder (false, Fehlercode).
]]
function ProfileOps.removeDinos(
	profile: Profile,
	uids: any,
	allowLocked: boolean?
): (boolean, string?, { DinoInstance }?)
	local okList, listErr = checkUidList(uids, Config.MaxDinosPerCall)
	if not okList then
		return false, listErr, nil
	end
	if #uids == 0 then
		return false, "invalidArgument", nil
	end
	for _, uid in uids do
		local ok, err = checkRemovable(profile, uid, allowLocked == true)
		if not ok then
			return false, err, nil
		end
	end

	local removed: { DinoInstance } = {}
	for _, uid in uids do
		table.insert(removed, profile.dinos[uid])
		deleteDino(profile, uid)
	end
	return true, nil, removed
end

--- Welle B 08.12.2026 (Bestenliste "Meiste Münzen"): zählt gutgeschriebene Münzen in stats.coinsEarned mit.
--- Ausgeben und Rebirth senken den Zähler nie. Nur wenn Platz für die Statistik ist (MaxStats).
local function countCoinsEarned(profile: Profile, added: number)
	-- 21.12.2026: Dragon Scales sind keine Münzen
	if added <= 0 or type(profile.stats) ~= "table" or Dragons.inWallet(profile) then
		return
	end
	local earned = profile.stats.coinsEarned
	if earned ~= nil or Util.countKeys(profile.stats) < Config.MaxStats then
		profile.stats.coinsEarned = math.min((tonumber(earned) or 0) + added, Config.MaxSafeInteger)
	end
end

--[[
	Tausch in einem Schritt (alles oder nichts): Dinos verbrauchen, Währung abziehen und
	gutschreiben, neue Dinos hinzufügen. Für Fusion, Verkauf und Pack-Kauf.
	Rückgabe: (true, nil, neueUids, isNew) oder (false, Fehlercode).
]]
function ProfileOps.exchange(
	profile: Profile,
	request: any,
	now: number
): (boolean, string?, { string }?, { boolean }?)
	if type(request) ~= "table" then
		return false, "invalidArgument", nil, nil
	end

	local removeUids: { string } = request.remove or {}
	local addSpecs: { any } = request.add or {}
	local spend: number = if request.spend == nil then 0 else request.spend
	local earn: number = if request.earn == nil then 0 else request.earn
	-- Münzen-Wirtschaft 08.12.2026: Münzen im selben unteilbaren Schritt
	local earnCoins: number = if request.earnCoins == nil then 0 else request.earnCoins
	local spendCoins: number = if request.spendCoins == nil then 0 else request.spendCoins
	local allowLocked = request.allowLocked == true

	-- 1. Prüfen
	local okList, listErr = checkUidList(removeUids, Config.MaxDinosPerCall)
	if not okList then
		return false, listErr, nil, nil
	end
	for _, uid in removeUids do
		local ok, err = checkRemovable(profile, uid, allowLocked)
		if not ok then
			return false, err, nil, nil
		end
	end

	if not Util.isInteger(spend) or spend < 0 or not Util.isInteger(earn) or earn < 0 then
		return false, "invalidAmount", nil, nil
	end
	if profile.currency < spend then
		return false, "insufficientFunds", nil, nil
	end
	if not Util.isInteger(earnCoins) or earnCoins < 0 or not Util.isInteger(spendCoins) or spendCoins < 0 then
		return false, "invalidAmount", nil, nil
	end
	if (tonumber(profile.coins) or 0) < spendCoins then
		return false, "insufficientCoins", nil, nil
	end

	if type(addSpecs) ~= "table" or not Util.isArray(addSpecs) then
		return false, "invalidArgument", nil, nil
	end
	if #addSpecs > Config.MaxDinosPerCall then
		return false, "tooMany", nil, nil
	end
	local built: { DinoInstance } = {}
	for index = 1, #addSpecs do
		local dino, err = buildDino(profile, addSpecs[index], now)
		if dino == nil then
			return false, err, nil, nil
		end
		built[index] = dino
	end
	if ProfileOps.getFreeSlots(profile) + #removeUids < #built then
		return false, "inventoryFull", nil, nil
	end

	-- 2. Ändern (ab hier kann nichts mehr fehlschlagen)
	for _, uid in removeUids do
		deleteDino(profile, uid)
	end
	profile.currency = math.min(profile.currency - spend + earn, Config.MaxCurrency)
	if earnCoins ~= 0 or spendCoins ~= 0 then
		profile.coins = math.min((tonumber(profile.coins) or 0) - spendCoins + earnCoins, Config.MaxCoins)
		countCoinsEarned(profile, earnCoins) -- Welle B 08.12.2026: Verkaufserlös zählt für "Meiste Münzen"
	end

	local uids: { string } = {}
	local isNew: { boolean } = {}
	for index, dino in built do
		uids[index] = dino.uid
		isNew[index] = insertDino(profile, dino)
	end
	return true, nil, uids, isNew
end

--- Setzt Level und XP eines Dinos. Nicht möglich, solange der Dino im Handel steckt.
function ProfileOps.setDinoProgress(profile: Profile, uid: any, level: any, xp: any): (boolean, string?)
	if type(uid) ~= "string" then
		return false, "invalidArgument"
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		return false, "notOwned"
	end
	if dino.tradeId ~= nil then
		return false, "inTrade"
	end
	if not Util.isInteger(level) or level < 1 or level > Config.MaxDinoLevel then
		return false, "invalidLevel"
	end
	if not Util.isFiniteNumber(xp) or xp < 0 or xp > Config.MaxDinoXp then
		return false, "invalidXp"
	end
	dino.level = level
	dino.xp = math.floor(xp)
	local highest = profile.stats.highestLevel or 0
	if level > highest then
		profile.stats.highestLevel = level
	end
	return true, nil
end

--- Setzt oder löst den Spieler-Schutz eines Dinos.
function ProfileOps.setDinoLocked(profile: Profile, uid: any, locked: any): (boolean, string?)
	if type(uid) ~= "string" or type(locked) ~= "boolean" then
		return false, "invalidArgument"
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		return false, "notOwned"
	end
	if dino.tradeId ~= nil then
		return false, "inTrade"
	end
	if not locked and (table.find(GODLY_PAIR, dino.dinoId) or table.find(BOUND_REWARD, dino.dinoId)) then
		return false, "locked"
	end
	dino.locked = if locked then true else nil
	return true, nil
end

--- Fossilisiert einen Dino auf Max-Level: setzt das Kennzeichen und legt eine Trophäe an.
function ProfileOps.fossilizeDino(profile: Profile, uid: any, now: number): (boolean, string?)
	if type(uid) ~= "string" then
		return false, "invalidArgument"
	end
	local dino = profile.dinos[uid]
	if dino == nil then
		return false, "notOwned"
	end
	if dino.tradeId ~= nil then
		return false, "inTrade"
	end
	if ProfileOps.exhibitSet(profile)[uid] then
		return false, "inPark"
	end
	if vaulted(profile, dino) then
		return false, "vaultLocked"
	end
	if dino.fossilized then
		return false, "alreadyFossilized"
	end
	if dino.level < Config.FossilizeRequiredLevel then
		return false, "levelTooLow"
	end
	if #profile.fossilTrophies >= Config.MaxFossilTrophies then
		return false, "limitReached"
	end

	dino.fossilized = true
	table.insert(profile.fossilTrophies, {
		dinoId = dino.dinoId,
		variant = dino.variant,
		isHybrid = dino.isHybrid,
		fossilizedAt = now,
	})
	profile.stats.fossilized = (profile.stats.fossilized or 0) + 1
	return true, nil
end

---------------------------------------------------------------------------
-- Inventarplätze
---------------------------------------------------------------------------

--- Setzt die Zahl der Inventarplätze. Schrumpft nie, höchstens MaxInventorySlots.
function ProfileOps.setInventorySlots(profile: Profile, slots: any): (boolean, string?)
	if not Util.isInteger(slots) or slots < 1 then
		return false, "invalidAmount"
	end
	local target = math.min(slots, Config.MaxInventorySlots)
	if target > profile.inventorySlots then
		profile.inventorySlots = target
	end
	return true, nil
end

--- Erhöht die Zahl der Inventarplätze um `amount` (höchstens bis MaxInventorySlots).
function ProfileOps.addInventorySlots(profile: Profile, amount: any): (boolean, string?)
	if not Util.isInteger(amount) or amount < 1 then
		return false, "invalidAmount"
	end
	profile.inventorySlots = math.min(profile.inventorySlots + amount, Config.MaxInventorySlots)
	return true, nil
end

---------------------------------------------------------------------------
-- Zwei Konten: Dino-Welt und Drachenwelt (21.12.2026, Config/Dragons.inWallet)
---------------------------------------------------------------------------

local function walletAmount(value: any, max: number): number
	local n = tonumber(value) or 0
	return if n == n then math.clamp(math.floor(n), 0, max) else 0
end

--- Aktives Konto wechseln: true = Scales und Crystals, false = Münzen und Fossilien. Rückgabe: true, wenn gewechselt.
--- Beim ersten Mal gibt es Start-Scales im gleichen Verhältnis wie die Start-Münzen (reicht für die ersten Eier).
function ProfileOps.switchWallet(profile: Profile, on: boolean): boolean
	if Dragons.inWallet(profile) == on then
		return false
	end
	local extra: any = profile.extra
	local other = extra.DragonWallet
	local coins, currency = ProfileTypes.DEFAULT_START_COINS * Dragons.coinFactor, 0
	if type(other) == "table" then
		coins, currency = other.coins, other.currency
	end
	extra.DragonWallet = {
		on = on,
		coins = walletAmount(profile.coins, Config.MaxCoins),
		currency = walletAmount(profile.currency, Config.MaxCurrency),
	}
	profile.coins = walletAmount(coins, Config.MaxCoins)
	profile.currency = walletAmount(currency, Config.MaxCurrency)
	return true
end

--- Führt eine Operation auf dem Konto der Welt `dragon` aus (nil = aktives Konto). `operation` darf nicht warten.
function ProfileOps.onWallet(profile: Profile, dragon: boolean?, operation: (...any) -> ...any, ...: any): ...any
	if dragon == nil or not ProfileOps.switchWallet(profile, dragon) then
		return operation(profile, ...)
	end
	local results = table.pack(operation(profile, ...))
	ProfileOps.switchWallet(profile, not dragon)
	return table.unpack(results, 1, results.n)
end

---------------------------------------------------------------------------
-- Zweitwährung
---------------------------------------------------------------------------

function ProfileOps.addCurrency(profile: Profile, amount: any): (boolean, string?)
	if not Util.isInteger(amount) or amount < 0 then
		return false, "invalidAmount"
	end
	profile.currency = math.min(profile.currency + amount, Config.MaxCurrency)
	return true, nil
end

--- Zieht Währung ab. Schlägt fehl (ohne Änderung), wenn nicht genug da ist. Wird nie negativ.
function ProfileOps.spendCurrency(profile: Profile, amount: any): (boolean, string?)
	if not Util.isInteger(amount) or amount < 0 then
		return false, "invalidAmount"
	end
	if profile.currency < amount then
		return false, "insufficientFunds"
	end
	profile.currency -= amount
	return true, nil
end

---------------------------------------------------------------------------
-- Münzen (Hauptwährung, Münzen-Wirtschaft 08.12.2026)
---------------------------------------------------------------------------

--- Schreibt Münzen gut (ganze Zahl >= 0; höchstens bis MaxCoins). Rückgabe: (true, nil, neuer Stand).
function ProfileOps.addCoins(profile: Profile, amount: any): (boolean, string?, number?)
	if not Util.isInteger(amount) or amount < 0 then
		return false, "invalidAmount", nil
	end
	local before = tonumber(profile.coins) or 0
	local balance = math.min(before + amount, Config.MaxCoins)
	profile.coins = balance
	countCoinsEarned(profile, balance - before) -- Welle B 08.12.2026: Bestenliste "Meiste Münzen"
	return true, nil, balance
end

--- Zieht Münzen ab. Bei zu wenig Guthaben: (false, "insufficientCoins"), nichts wird geändert. Wird nie negativ.
function ProfileOps.spendCoins(profile: Profile, amount: any): (boolean, string?, number?)
	if not Util.isInteger(amount) or amount < 0 then
		return false, "invalidAmount", nil
	end
	local current = tonumber(profile.coins) or 0
	if current < amount then
		return false, "insufficientCoins", nil
	end
	profile.coins = current - amount
	return true, nil, profile.coins
end

--- Setzt oder löscht eine dauerhafte Freischaltung (profile.unlocks[key], kein Gamepass-Besitz).
--- Rückgabe: (true, nil, neu) – neu = true, wenn die Freischaltung vorher fehlte.
function ProfileOps.setUnlock(profile: Profile, key: any, value: any): (boolean, string?, boolean?)
	if not Util.isIdString(key, Config.MaxIdLength) or type(value) ~= "boolean" then
		return false, "invalidArgument", nil
	end
	if type(profile.unlocks) ~= "table" then
		profile.unlocks = {}
	end
	local unlocks = profile.unlocks
	local had = unlocks[key] == true
	if value then
		if not had and Util.countKeys(unlocks) >= Config.MaxUnlocks then
			return false, "tooMany", nil
		end
		unlocks[key] = true
	else
		unlocks[key] = nil
	end
	return true, nil, value and not had
end

---------------------------------------------------------------------------
-- Team, Begleiter, Park
---------------------------------------------------------------------------

local function checkOwnedList(profile: Profile, uids: any, maxLength: number): (boolean, string?)
	local okList, listErr = checkUidList(uids, maxLength)
	if not okList then
		return false, listErr
	end
	local parked = ProfileOps.exhibitSet(profile)
	for _, uid in uids do
		local dino = profile.dinos[uid]
		if dino == nil then
			return false, "notOwned"
		end
		if dino.tradeId ~= nil then
			return false, "inTrade"
		end
		if parked[uid] then
			return false, "inPark"
		end
		if vaulted(profile, dino) then
			return false, "vaultLocked"
		end
	end
	return true, nil
end

--- Setzt das Kampf-Team: 0 bis TeamSize eigene Dinos, ohne Doppelte.
function ProfileOps.setTeam(profile: Profile, uids: any): (boolean, string?)
	local ok, err = checkOwnedList(profile, uids, Config.TeamSize)
	if not ok then
		return false, err
	end
	profile.team = table.clone(uids)
	return true, nil
end

--- 22.12.2026 (Wunsch des Nutzers: in der Drachenwelt nur Drachen, in der Dino-Welt nur Dinos): jede Welt merkt sich ihr
--- Team. Das der anderen Welt liegt in profile.extra.WorldTeam (on = Drachen-Team ist gerade aktiv). Freie Plätze füllt
--- das bisherige Team auf, damit man ohne eigene Drachen weiter kämpfen kann und nie mit leerem Team ankommt.
--- Rückgabe: true, wenn gewechselt.
function ProfileOps.switchTeam(profile: Profile, on: boolean): boolean
	local extra: any = profile.extra
	local saved = if type(extra.WorldTeam) == "table" then extra.WorldTeam else nil
	if (saved ~= nil and saved.on == true) == on then
		return false
	end
	local exhibits = ProfileOps.exhibitSet(profile)
	local team: { string } = {}
	local function add(list: { string }, ownOnly: boolean)
		for _, uid in list do
			local dino = profile.dinos[uid]
			if
				dino ~= nil
				and #team < Config.TeamSize
				and table.find(team, uid) == nil
				and not exhibits[uid]
				and not vaulted(profile, dino)
				and (not ownOnly or Dragons.isDragon(dino.dinoId) == on)
			then
				table.insert(team, uid)
			end
		end
	end
	add(Dragons.restingTeam(profile), true)
	add(profile.team, false)
	extra.WorldTeam = { on = on, team = table.clone(profile.team) }
	profile.team = team
	return true
end

--- Setzt die Begleiter: höchstens companionSlots eigene Dinos, ohne Doppelte.
function ProfileOps.setCompanions(profile: Profile, uids: any): (boolean, string?)
	local ok, err = checkOwnedList(profile, uids, profile.companionSlots)
	if not ok then
		return false, err
	end
	profile.companions = table.clone(uids)
	return true, nil
end

--- Setzt die Zahl der Begleiter-Slots (0..MaxCompanionSlots). Überzählige Begleiter werden abgelegt.
function ProfileOps.setCompanionSlots(profile: Profile, slots: any): (boolean, string?)
	if not Util.isInteger(slots) or slots < 0 or slots > Config.MaxCompanionSlots then
		return false, "invalidAmount"
	end
	profile.companionSlots = slots
	while #profile.companions > slots do
		table.remove(profile.companions)
	end
	return true, nil
end

--- Räumt einen Park-Platz ohne Prüfung (nur für kaputte Plätze, ParkService). Der Dino liegt danach im Inventar.
function ProfileOps.clearParkSlot(profile: Profile, slotKey: any): (boolean, string?)
	if not Util.isIdString(slotKey, Config.MaxIdLength) then
		return false, "invalidArgument"
	end
	local placement = profile.park.placements[slotKey]
	if placement ~= nil then
		local dino = profile.dinos[placement.uid]
		if dino ~= nil then
			(dino :: any).saved = nil
		end
		profile.park.placements[slotKey] = nil
	end
	return true, nil
end

--- uids eines Parks in Platz-Reihenfolge ("p1", "p2", ...). prefix (21.12.2026) = Park: "p" Dino, "d" Drachen, "o" Unterwasser
--- (Config/ParkThemes); nil = Dino-Park.
function ProfileOps.parkOrder(profile: Profile, prefix: string?): { string }
	local first = prefix or "p"
	local rows: { { uid: string, index: number } } = {}
	for slotKey, placement in profile.park.placements do
		if string.sub(slotKey, 1, 1) == first and profile.dinos[placement.uid] ~= nil then
			local index = tonumber(string.match(slotKey, "^%a(%d+)$")) or math.huge
			table.insert(rows, { uid = placement.uid, index = index })
		end
	end
	table.sort(rows, function(a, b)
		return if a.index == b.index then a.uid < b.uid else a.index < b.index
	end)
	local list: { string } = {}
	for _, row in rows do
		table.insert(list, row.uid)
	end
	return list
end

--[[
	Setzt die ganze Auswahl eines Parks in einem Schritt (Reihenfolge = Platz 1, 2, ...; alles oder nichts).
	prefix wie parkOrder. Ein Dino steht immer nur in einem Park: wer hier dazukommt, verlässt den anderen Park.
	Inventar, Team und Begleiter ändern sich dabei nicht.
	Ausstellungsstücke (dino.saved) bleiben immer, auch wenn sie in der Liste fehlen.
	Mehr als `capacity` Dinos gehen nur, wenn keiner dazukommt (nach dem Rebirth ist der Park wieder klein).
	Rückgabe: (true, nil) oder (false, Fehlercode).
]]
function ProfileOps.setParkDisplay(profile: Profile, uids: any, capacity: number, prefix: string?): (boolean, string?)
	local first = prefix or "p"
	local okList, listErr = checkUidList(uids, Config.MaxParkPlacements)
	if not okList then
		return false, listErr
	end
	local before = ProfileOps.parkOrder(profile, first)
	local parked: { [string]: boolean } = {}
	for _, uid in before do
		parked[uid] = true
	end
	local list: { string } = table.clone(uids)
	local wanted: { [string]: boolean } = {}
	for _, uid in list do
		wanted[uid] = true
	end
	for _, uid in before do
		if (profile.dinos[uid] :: any).saved == true and not wanted[uid] then
			wanted[uid] = true
			table.insert(list, uid)
		end
	end

	local added = 0
	for _, uid in list do
		local dino = profile.dinos[uid]
		if dino == nil then
			return false, "notOwned"
		end
		if not parked[uid] then
			if dino.tradeId ~= nil then
				return false, "inTrade"
			end
			if vaulted(profile, dino) then
				return false, "vaultLocked"
			end
			added += 1
		end
	end
	if #list > Config.MaxParkPlacements or (added > 0 and #list > capacity) then
		return false, "limitReached"
	end

	-- Ändern (ab hier kann nichts mehr fehlschlagen)
	local placements = {}
	for slotKey, placement in profile.park.placements do
		if string.sub(slotKey, 1, 1) ~= first and not wanted[placement.uid] then
			placements[slotKey] = placement -- andere Parks bleiben, wie sie sind
		end
	end
	for index, uid in list do
		placements[first .. index] = { uid = uid }
	end
	profile.park.placements = placements :: any
	return true, nil
end

--- Lässt ein Ausstellungsstück frei: der Dino ist danach weg, der Park-Platz frei.
function ProfileOps.releaseParkDino(profile: Profile, uid: any): (boolean, string?)
	local dino = if type(uid) == "string" then profile.dinos[uid] else nil
	if dino == nil then
		return false, "notOwned"
	end
	if (dino :: any).saved ~= true or not ProfileOps.exhibitSet(profile)[uid] or dino.tradeId ~= nil then
		return false, "invalidArgument"
	end
	deleteDino(profile, uid)
	return true, nil
end

---------------------------------------------------------------------------
-- Lexikon
---------------------------------------------------------------------------

--- Trägt eine Kombination ins Lexikon ein. Rückgabe: (istNeu, Fehlercode).
function ProfileOps.markLexicon(profile: Profile, dinoId: any, variant: any, isHybrid: any): (boolean, string?)
	if not Util.isIdString(dinoId, Config.MaxIdLength) then
		return false, "invalidDinoId"
	end
	if type(variant) ~= "string" or not Config.Variants[variant] then
		return false, "invalidVariant"
	end
	if type(isHybrid) ~= "boolean" then
		return false, "invalidArgument"
	end
	if not mayCollect(dinoId, isHybrid) then
		return false, "unknownDinoId"
	end
	return markLexiconRaw(profile, dinoId, variant, isHybrid), nil
end

---------------------------------------------------------------------------
-- Kampf und Glück
---------------------------------------------------------------------------

--- Verbucht ein Kampfergebnis (Siege, Niederlagen, Serie, Glücks-Siege) in einem Schritt.
function ProfileOps.recordBattleResult(profile: Profile, won: any, options: any): (boolean, string?)
	if type(won) ~= "boolean" or (options ~= nil and type(options) ~= "table") then
		return false, "invalidArgument"
	end
	local countsForRecord = options == nil or options.countsForRecord ~= false
	local countsForStreak = options == nil or options.countsForStreak ~= false
	local countsForLuck = options == nil or options.countsForLuck ~= false

	local battle = profile.battle
	if won then
		if countsForRecord then
			battle.wins += 1
		end
		if countsForLuck then
			battle.luckWins += 1
		end
		if countsForStreak then
			battle.winStreak += 1
			if battle.winStreak > battle.bestWinStreak then
				battle.bestWinStreak = battle.winStreak
			end
		end
	else
		if countsForRecord then
			battle.losses += 1
		end
		if countsForStreak then
			battle.winStreak = 0
		end
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Saison-Pass
---------------------------------------------------------------------------

--- Stellt sicher, dass der Pass zur Saison `seasonId` gehört. Bei einer anderen Saison wird
--- der Fortschritt zurückgesetzt. Rückgabe: (true, nil) wenn zurückgesetzt wurde,
--- (false, nil) wenn die Saison schon stimmte, (false, Fehlercode) bei Fehler.
function ProfileOps.startSeason(profile: Profile, seasonId: any): (boolean, string?)
	if not Util.isIdString(seasonId, Config.MaxIdLength) then
		return false, "invalidArgument"
	end
	if profile.seasonPass.seasonId == seasonId then
		return false, nil
	end
	profile.seasonPass = {
		seasonId = seasonId,
		xp = 0,
		premium = false,
		claimedFree = {},
		claimedPremium = {},
	}
	return true, nil
end

function ProfileOps.addSeasonXp(profile: Profile, amount: any): (boolean, string?)
	if not Util.isInteger(amount) or amount < 0 then
		return false, "invalidAmount"
	end
	profile.seasonPass.xp = math.min(profile.seasonPass.xp + amount, Config.MaxSeasonXp)
	return true, nil
end

function ProfileOps.setSeasonPremium(profile: Profile, premium: any): (boolean, string?)
	if type(premium) ~= "boolean" then
		return false, "invalidArgument"
	end
	profile.seasonPass.premium = premium
	return true, nil
end

--- Markiert eine Stufe als eingelöst. Schlägt fehl, wenn sie schon eingelöst ist
--- ("alreadyClaimed") oder die Premium-Spur nicht freigeschaltet ist ("notPremium").
--- Ob genug Pass-XP da sind, prüft der Aufrufer (er kennt die XP-Tabelle).
--- 16.12.2026 (Wunsch des Nutzers): premiumOverride = true, wenn der Server Premium anders bestätigt hat
--- (VIP oder Sitzungs-Premium aus der Spielzeit-Belohnung). Abgeholtes bleibt so gespeichert.
function ProfileOps.claimSeasonTier(profile: Profile, track: any, tier: any, premiumOverride: any?): (boolean, string?)
	if track ~= "free" and track ~= "premium" then
		return false, "invalidArgument"
	end
	if not Util.isInteger(tier) or tier < 1 or tier > Config.MaxSeasonTier then
		return false, "invalidArgument"
	end
	local seasonPass = profile.seasonPass
	if track == "premium" and not seasonPass.premium and premiumOverride ~= true then
		return false, "notPremium"
	end
	local claimed = if track == "premium" then seasonPass.claimedPremium else seasonPass.claimedFree
	if table.find(claimed, tier) then
		return false, "alreadyClaimed"
	end
	table.insert(claimed, tier)
	return true, nil
end

---------------------------------------------------------------------------
-- Tränke
---------------------------------------------------------------------------

local function getOrCreatePotion(profile: Profile, potionId: any, now: number?): (ProfileTypes.Potion?, string?)
	if not Util.isIdString(potionId, Config.MaxIdLength) then
		return nil, "invalidArgument"
	end
	local potion = profile.potions[potionId]
	if potion == nil then
		-- 16.12.2026 (Geld-/Knochen-Trank): voll? Einen abgelaufenen Eintrag ohne Vorrat entfernen (wirkt nicht mehr,
		-- Ablaufzeit in der Vergangenheit = gleich wie nie aktiv), damit ein neuer Trank-Typ Platz hat.
		if type(now) == "number" and Util.countKeys(profile.potions) >= Config.MaxPotionTypes then
			for id, entry in profile.potions do
				if entry.expiresAt <= now and entry.stock <= 0 then
					profile.potions[id] = nil
					break
				end
			end
		end
		if Util.countKeys(profile.potions) >= Config.MaxPotionTypes then
			return nil, "limitReached"
		end
		potion = { expiresAt = 0, stock = 0 }
		profile.potions[potionId] = potion
	end
	return potion, nil
end

local function extendPotion(potion: ProfileTypes.Potion, seconds: number, now: number)
	local base = math.max(potion.expiresAt, now)
	potion.expiresAt = math.min(base + seconds, now + Config.MaxPotionSeconds)
end

--- Verlängert die Wirkzeit eines Tranks um `seconds` (hängt an eine laufende Wirkung an).
--- Rückgabe: (neue Ablaufzeit als Server-Unixzeit, nil) oder (nil, Fehlercode).
function ProfileOps.addPotionTime(profile: Profile, potionId: any, seconds: any, now: number): (number?, string?)
	if not Util.isInteger(seconds) or seconds < 1 or seconds > Config.MaxPotionSeconds then
		return nil, "invalidAmount"
	end
	local potion, err = getOrCreatePotion(profile, potionId, now)
	if potion == nil then
		return nil, err
	end
	extendPotion(potion, seconds, now)
	return potion.expiresAt, nil
end

--- Legt `count` Tränke in den Vorrat (noch nicht aktiv).
function ProfileOps.addPotionStock(profile: Profile, potionId: any, count: any): (boolean, string?)
	if not Util.isInteger(count) or count < 1 then
		return false, "invalidAmount"
	end
	local potion, err = getOrCreatePotion(profile, potionId)
	if potion == nil then
		return false, err
	end
	potion.stock = math.min(potion.stock + count, Config.MaxPotionStock)
	return true, nil
end

--- Benutzt einen Trank aus dem Vorrat und verlängert die Wirkzeit um `seconds`.
--- Rückgabe: (neue Ablaufzeit, nil) oder (nil, Fehlercode; "noStock" wenn keiner da ist).
function ProfileOps.usePotionFromStock(
	profile: Profile,
	potionId: any,
	seconds: any,
	now: number
): (number?, string?)
	if not Util.isInteger(seconds) or seconds < 1 or seconds > Config.MaxPotionSeconds then
		return nil, "invalidAmount"
	end
	if type(potionId) ~= "string" then
		return nil, "invalidArgument"
	end
	local potion = profile.potions[potionId]
	if potion == nil or potion.stock < 1 then
		return nil, "noStock"
	end
	potion.stock -= 1
	extendPotion(potion, seconds, now)
	return potion.expiresAt, nil
end

---------------------------------------------------------------------------
-- Kauf-Belege (ProcessReceipt)
---------------------------------------------------------------------------

function ProfileOps.hasReceipt(profile: Profile, purchaseId: any): boolean
	return type(purchaseId) == "string" and table.find(profile.receipts, purchaseId) ~= nil
end

--- Merkt sich einen verarbeiteten Kauf. Rückgabe: (istNeu, Fehlercode).
function ProfileOps.recordReceipt(profile: Profile, purchaseId: any): (boolean, string?)
	if type(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 128 then
		return false, "invalidArgument"
	end
	if table.find(profile.receipts, purchaseId) then
		return false, nil
	end
	table.insert(profile.receipts, purchaseId)
	while #profile.receipts > Config.ReceiptHistoryMax do
		table.remove(profile.receipts, 1)
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Einstellungen, Tutorial, Statistik, Trophäen
---------------------------------------------------------------------------

--- Setzt eine Einstellung (Text bis 64 Zeichen, Zahl oder Wahrheitswert). value = nil löscht sie.
function ProfileOps.setSetting(profile: Profile, key: any, value: any): (boolean, string?)
	if not Util.isIdString(key, Config.MaxIdLength) then
		return false, "invalidArgument"
	end
	local valueType = type(value)
	if value == nil then
		profile.settings[key] = nil
		return true, nil
	elseif valueType == "string" then
		if #value > Config.MaxSettingStringLength or utf8.len(value) == nil then
			return false, "invalidArgument"
		end
	elseif valueType == "number" then
		if not Util.isFiniteNumber(value) then
			return false, "invalidArgument"
		end
	elseif valueType ~= "boolean" then
		return false, "invalidArgument"
	end
	if profile.settings[key] == nil and Util.countKeys(profile.settings) >= Config.MaxSettings then
		return false, "limitReached"
	end
	profile.settings[key] = value
	return true, nil
end

function ProfileOps.setTutorialStep(profile: Profile, step: any): (boolean, string?)
	if not Util.isInteger(step) or step < 0 or step > 100000 then
		return false, "invalidArgument"
	end
	profile.tutorial.step = step
	return true, nil
end

function ProfileOps.setTutorialCompleted(profile: Profile, completed: any): (boolean, string?)
	if type(completed) ~= "boolean" then
		return false, "invalidArgument"
	end
	profile.tutorial.completed = completed
	return true, nil
end

function ProfileOps.setTutorialFlag(profile: Profile, flag: any, value: any): (boolean, string?)
	if not Util.isIdString(flag, Config.MaxIdLength) or type(value) ~= "boolean" then
		return false, "invalidArgument"
	end
	local flags = profile.tutorial.flags
	if not value then
		flags[flag] = nil
		return true, nil
	end
	if flags[flag] == nil and Util.countKeys(flags) >= Config.MaxTutorialFlags then
		return false, "limitReached"
	end
	flags[flag] = true
	return true, nil
end

local function checkStat(profile: Profile, key: any, value: any): (boolean, string?)
	if not Util.isIdString(key, Config.MaxIdLength) or not Util.isFiniteNumber(value) then
		return false, "invalidArgument"
	end
	if profile.stats[key] == nil and Util.countKeys(profile.stats) >= Config.MaxStats then
		return false, "limitReached"
	end
	return true, nil
end

function ProfileOps.setStat(profile: Profile, key: any, value: any): (boolean, string?)
	local ok, err = checkStat(profile, key, value)
	if not ok then
		return false, err
	end
	profile.stats[key] = value
	return true, nil
end

--- Erhöht eine Statistik um `delta` (auch negativ). Rückgabe: (true, nil) oder (false, Fehlercode).
function ProfileOps.incrementStat(profile: Profile, key: any, delta: any): (boolean, string?)
	local ok, err = checkStat(profile, key, delta)
	if not ok then
		return false, err
	end
	local newValue = (profile.stats[key] or 0) + delta
	if not Util.isFiniteNumber(newValue) then
		return false, "invalidArgument"
	end
	profile.stats[key] = newValue
	return true, nil
end

--- Setzt eine Statistik nur, wenn der neue Wert grösser ist (Rekorde).
function ProfileOps.setStatMax(profile: Profile, key: any, value: any): (boolean, string?)
	local ok, err = checkStat(profile, key, value)
	if not ok then
		return false, err
	end
	local current = profile.stats[key]
	if current == nil or value > current then
		profile.stats[key] = value
	end
	return true, nil
end

--- Vergibt eine permanente Trophäe. Rückgabe: (istNeu, Fehlercode).
function ProfileOps.grantTrophy(profile: Profile, trophyId: any, now: number): (boolean, string?)
	if not Util.isIdString(trophyId, Config.MaxIdLength) then
		return false, "invalidArgument"
	end
	if profile.trophies[trophyId] ~= nil then
		return false, nil
	end
	if Util.countKeys(profile.trophies) >= Config.MaxTrophies then
		return false, "limitReached"
	end
	profile.trophies[trophyId] = now
	return true, nil
end

---------------------------------------------------------------------------
-- Rebirth und Welten (Rebirth/Welten 07.12.2026, RebirthService)
---------------------------------------------------------------------------

--- Auftrag für ProfileOps.rebirth. Die Werte berechnet RebirthService aus Config/Rebirth.luau,
--- Config/Luck.luau und Config/Worlds.luau; hier wird nur gegen das Profil geprüft.
export type RebirthSpec = {
	--- Erwartete aktuelle Anzahl Rebirths (Schutz gegen doppelte/veraltete Bestätigung).
	expectedCount: number,
	--- Preis in Fossilien (ganze Zahl >= 0).
	price: number,
	--- mega fast-paced 08.12.2026: erspieltes Glück (Glücks-Siege × luckPerWin + rebirth.draws × luckPerDraw)
	--- muss mindestens minEarnedLuck sein (= Deckel Luck.capFor(count)). Ersetzt minLuckWins.
	minEarnedLuck: number,
	luckPerWin: number,
	luckPerDraw: number,
	--- Diese Welt muss offen sein (nil = keine Bedingung).
	requiredWorld: string?,
	--- Welt nach dem Rebirth (einzige offene Welt).
	startWorld: string,
	--- Höchstzahl Rebirths.
	maxCount: number,
	--- Trophäe für die neue Stufe (nil = keine).
	trophyId: string?,
	--- Statistik-Schlüssel für die Anzahl (nil = keiner).
	statKey: string?,
	--- Welle E 08.12.2026: Start-Glück der AKTUELLEN Stufe (Luck.startLuckFor(count)); zählt zum erspielten Glück
	--- für die Deckel-Prüfung (minEarnedLuck). nil = 0.
	startLuck: number?,
	--- Veraltet seit Welle E 08.12.2026 (Dinos bleiben, keine Rückgabe in den Briefkasten mehr): wird ignoriert.
	rarityOf: ((dinoId: string) -> string?)?,
	mailboxMax: number?,
	--- Welle D 08.12.2026 (Rebirth-Traits): neues Angebot (vom RebirthService vorher gewürfelt, Trait-IDs).
	--- Wird nach dem Rebirth in rebirth.pendingTraitOffer gespeichert (nil/leer = kein Angebot).
	traitOffer: { string }?,
	--- true = Rebirth abgelehnt ("traitPending"), solange ein Angebot offen ist (Traits.enabled).
	requireTraitChosen: boolean?,
}

export type RebirthResult = {
	count: number,
	price: number,
	--- Münzen-Wirtschaft 08.12.2026: Münzen vor dem Rebirth (danach 0).
	coinsLost: number,
	--- Anzahl gelöschter Dinos. Welle E 08.12.2026: immer 0 (Dinos bleiben), Feld bleibt für ältere Leser.
	removed: number,
	--- Welle E 08.12.2026: Dinos und Hybride, die bleiben (alle).
	kept: number,
	--- Welle E 08.12.2026: davon auf Level 1 / XP 0 zurückgesetzt (die vorher höher waren).
	levelReset: number,
	--- true, wenn die Trophäe neu vergeben wurde.
	trophyNew: boolean,
	--- mega fast-paced 08.12.2026: Gratis-Dinos, die in den Briefkasten zurückgelegt wurden / verfallen sind.
	--- Welle E 08.12.2026: immer 0 (keine Rückgabe mehr).
	giftsReturned: number,
	giftsLost: number,
	--- Welle D 08.12.2026: Anzahl Karten im neuen Trait-Angebot (0 = keins).
	traitOffer: number,
}

--[[
	19.12.2026 (Wunsch des Nutzers: "falls du welche speichern willst, geh jetzt zum Park"): Welche Dinos überstehen
	den nächsten Rebirth? uid -> Grund. Muss VOR dem Zurücksetzen von ageProgress und park.placements laufen.
	  "paid"  Robux-Dino (Tresor)      "gift"  einmaliges Godly-Geschenk oder mitwachsender Gratis-Dino (22.12.2026)
	  "park"  steht gerade im Park
	21.12.2026: "park" bekommt dino.saved = true und bleibt für immer im Park (siehe ProfileOps.exhibitSet), Inventar und Team verlieren ihn.
]]
function ProfileOps.rebirthKeeps(profile: Profile): { [string]: string }
	local parked: { [string]: boolean } = {}
	for _, placement in profile.park.placements do
		parked[placement.uid] = true
	end
	local result: { [string]: string } = {}
	for uid, dino in profile.dinos do
		if dino.paid == true then
			result[uid] = "paid"
		elseif profile.extra.GodlyPairGrantedAt ~= nil and table.find(GODLY_PAIR, dino.dinoId) ~= nil then
			result[uid] = "gift"
		elseif Eggs.growAge(dino.egg) ~= nil then
			result[uid] = "gift"
		elseif parked[uid] then
			result[uid] = "park"
		end
	end
	return result
end

--[[
	Rebirth des ganzen Kontos in EINEM Schritt (erst alles prüfen, dann alles ändern, wartet nie).
	Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md): ALLE Dinos und Hybride BLEIBEN (Inventar, Team, Pets, Park,
	Favoriten, Sperren, fossilisiert bleibt fossilisiert); nur ihr Level geht auf 1 und ihre XP auf 0.
	Setzt Glücks-Siege, Glücks-Züge, Siegesserie und Welten zurück, zieht den Preis ab und erhöht rebirth.count.
	Münzen-Wirtschaft 08.12.2026: setzt die Münzen (coins) auf 0.
	Unberührt: Dinos (bis auf Level/XP), Lexikon, Trophäen, Fossil-Trophäen, Statistiken, Saison-Pass, Tränke,
	Plätze, Briefkasten (mailbox), Freischaltungen (unlocks), Traits.
	Abgelehnt (ohne Änderung), solange ein Handel vorbereitet ist oder ein Dino in einem Handel steckt.
]]
function ProfileOps.rebirth(profile: Profile, spec: any, now: number): (boolean, string?, RebirthResult?)
	if type(spec) ~= "table" then
		return false, "invalidArgument", nil
	end
	local expectedCount = spec.expectedCount
	local price = spec.price
	local minEarnedLuck = spec.minEarnedLuck
	local luckPerWin = spec.luckPerWin
	local luckPerDraw = spec.luckPerDraw
	local maxCount = spec.maxCount
	if not Util.isInteger(expectedCount) or not Util.isInteger(price) then
		return false, "invalidArgument", nil
	end
	for _, value in { minEarnedLuck, luckPerWin, luckPerDraw } do
		if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
			return false, "invalidArgument", nil
		end
	end
	if not Util.isInteger(maxCount) or price < 0 or maxCount < 1 then
		return false, "invalidArgument", nil
	end
	-- Welle E 08.12.2026: Start-Glück (zählt zum erspielten Glück der aktuellen Stufe)
	local startLuck = if spec.startLuck == nil then 0 else spec.startLuck
	if type(startLuck) ~= "number" or startLuck ~= startLuck or startLuck < 0 or startLuck == math.huge then
		return false, "invalidArgument", nil
	end
	if not Util.isIdString(spec.startWorld, Config.MaxIdLength) then
		return false, "invalidArgument", nil
	end
	if spec.requiredWorld ~= nil and not Util.isIdString(spec.requiredWorld, Config.MaxIdLength) then
		return false, "invalidArgument", nil
	end
	if spec.trophyId ~= nil and not Util.isIdString(spec.trophyId, Config.MaxIdLength) then
		return false, "invalidArgument", nil
	end
	if spec.statKey ~= nil and not Util.isIdString(spec.statKey, Config.MaxIdLength) then
		return false, "invalidArgument", nil
	end
	-- Welle D 08.12.2026: Trait-Angebot (Format prüfen, Kopie anlegen)
	local traitOffer: { string } = {}
	if spec.traitOffer ~= nil then
		if type(spec.traitOffer) ~= "table" or not Util.isArray(spec.traitOffer) or #spec.traitOffer > Config.MaxTraitOffer then
			return false, "invalidArgument", nil
		end
		for _, id in spec.traitOffer do
			if not Util.isIdString(id, Config.MaxIdLength) or table.find(traitOffer, id) ~= nil then
				return false, "invalidArgument", nil
			end
			table.insert(traitOffer, id)
		end
	end

	local record = profile.rebirth
	if record.count ~= expectedCount then
		return false, "stale", nil
	end
	-- Welle D 08.12.2026: offenes Trait-Angebot sperrt den nächsten Rebirth (erst wählen)
	local pendingOffer = record.pendingTraitOffer
	local hasPending = type(pendingOffer) == "table" and #pendingOffer > 0
	if spec.requireTraitChosen == true and hasPending then
		return false, "traitPending", nil
	end
	local newCount = record.count + 1
	if newCount > math.min(maxCount, Config.MaxRebirths) then
		return false, "maxReached", nil
	end
	-- Handel: kein vorbereiteter Handel, kein Dino mit Handels-Sperre
	if next(profile.pendingTrades) ~= nil then
		return false, "inTrade", nil
	end
	for _, dino in profile.dinos do
		if dino.tradeId ~= nil then
			return false, "inTrade", nil
		end
	end
	-- mega fast-paced 08.12.2026: Deckel über Siege UND Züge (Luck.getEarnedLuck ohne Deckel)
	-- Welle E 08.12.2026: plus Start-Glück der aktuellen Stufe
	local earned = startLuck + profile.battle.luckWins * luckPerWin + (tonumber(record.draws) or 0) * luckPerDraw
	if earned + 1e-6 < minEarnedLuck then
		return false, "capNotReached", nil
	end
	if spec.requiredWorld ~= nil and table.find(profile.worlds.unlocked, spec.requiredWorld) == nil then
		return false, "worldLocked", nil
	end
	-- 21.12.2026: bezahlt wird immer mit Fossilien, nie mit Crystals
	local _, fossils = Dragons.balanceOf(profile, false)
	if fossils < price then
		return false, "insufficientFunds", nil
	end

	-- Optionale Teile (blockieren den Rebirth nie): Statistik und Trophäe nur, wenn Platz ist.
	local statKey: string? = spec.statKey
	if statKey ~= nil and profile.stats[statKey] == nil and Util.countKeys(profile.stats) >= Config.MaxStats then
		statKey = nil
	end
	local trophyId: string? = spec.trophyId
	if trophyId ~= nil then
		if profile.trophies[trophyId] ~= nil or Util.countKeys(profile.trophies) >= Config.MaxTrophies then
			trophyId = nil
		end
	end

	-- Welle E 08.12.2026: keine Rückgabe von Gratis-Dinos mehr (sie bleiben ja im Inventar).

	-- ===== Ab hier nur noch Zuweisungen (nichts kann mehr scheitern) =====
	ProfileOps.switchWallet(profile, false)
	local removedDinos = ProfileOps.getDinoCount(profile)
	local coinsLost = tonumber(profile.coins) or 0
	-- Welle E 08.12.2026: Dinos bleiben, nur Level 1 und XP 0. Team, Pets, Park, Favoriten und Sperren
	-- bleiben unverändert (Verweise auf dieselben uids).
	-- 15.12.2026 (Wunsch des Nutzers): voller Reset. Weg: alle Dinos/Hybride, Team, Pets, Park samt Ausbau,
	-- Favoriten, Münzen. Bleibt: Lexikon, Trophäen, Traits, Fossilien, Tränke, Käufe, Statistiken.
	-- Tresor und das einmalige Godly-Geschenk bleiben auf Level 1.
	-- 19.12.2026 (Wunsch des Nutzers): Dinos im Park bleiben auch, siehe ProfileOps.rebirthKeeps.
	local kept = 0
	local keeps = ProfileOps.rebirthKeeps(profile)
	for uid, dino in profile.dinos do
		local why = keeps[uid]
		if why ~= nil then
			dino.level = 1
			dino.xp = 0
			if why == "park" then
				(dino :: any).saved = true
			end
			kept += 1
		else
			profile.dinos[uid] = nil
		end
	end
	ProfileOps.recount(profile) -- sonst zählt das Inventar die alten Dinos weiter
	table.clear(profile.team)
	table.clear(profile.companions)
	-- 21.12.2026 (Wunsch des Nutzers): die Dinos im Park bleiben dort stehen (nur der Ausbau geht zurück)
	for slotKey, placement in profile.park.placements do
		if profile.dinos[placement.uid] == nil then
			profile.park.placements[slotKey] = nil
		end
	end
	if type(profile.extra) == "table" then
		local extra: any = profile.extra
		extra.ParkTycoon = nil
		extra.ParkTycoonDragon = nil -- 21.12.2026: alle drei Parks beginnen neu (Config/ParkThemes extraKey)
		extra.ParkTycoonOcean = nil
		extra.DrawPity = 0
		extra.DragonProgress = nil -- 20.12.2026: Drachenwelt beginnt wie die Dino-Zeitalter neu
		extra.WorldTeam = nil -- 22.12.2026: beide Teams leer
		if type(extra.DragonWallet) == "table" then -- Scales wie die Münzen neu, Crystals bleiben wie die Fossilien
			extra.DragonWallet.coins = ProfileTypes.DEFAULT_START_COINS * Dragons.coinFactor
		end
		if type(extra.Inventory) == "table" then
			local old = extra.Inventory.favorites
			local favorites = {}
			if type(old) == "table" then
				for key, value in old do
					if type(key) == "string" and profile.dinos[key] then
						favorites[key] = value
					elseif type(value) == "string" and profile.dinos[value] then
						table.insert(favorites, value)
					end
				end
			end
			extra.Inventory.favorites = favorites
		end
	end

	profile.battle.luckWins = 0
	profile.battle.winStreak = 0
	record.draws = 0
	record.gifts = {}

	table.clear(profile.worlds.unlocked)
	table.insert(profile.worlds.unlocked, spec.startWorld) -- Start-Zeitalter (Worlds.startStage = "Trias")
	-- Eier statt Packs 09.12.2026: Trainer-/Boss-Fortschritt aller Zeitalter zurück (Eier wieder nur Trias_1).
	profile.ageProgress = {}
	growChristmasDinos(profile) -- 21.12.2026: Weihnachts-Dinos beginnen wieder klein

	profile.currency -= price
	-- Münzen-Wirtschaft 08.12.2026 (Designer): Münzen auf 0. Fossilien bleiben (minus Preis).
	-- Startmünzen wie ein neuer Spieler, damit man wieder Eier kaufen kann
	profile.coins = ProfileTypes.DEFAULT_START_COINS
	record.count = newCount
	record.lastAt = now
	record.spent = math.min(record.spent + price, Config.MaxSafeInteger)

	if statKey ~= nil then
		profile.stats[statKey] = newCount
	end
	if trophyId ~= nil then
		profile.trophies[trophyId] = now
	end
	-- Welle D 08.12.2026: neues Angebot speichern (ein offenes wird nie überschrieben). Traits bleiben unberührt.
	local offerStored = 0
	if #traitOffer > 0 and not hasPending then
		record.pendingTraitOffer = traitOffer
		offerStored = #traitOffer
	end

	-- Welle E 08.12.2026: Inventar-Favoriten (profile.extra.Inventory.favorites[uid]) bleiben, die Dinos sind noch da.

	return true, nil, {
		count = newCount,
		price = price,
		coinsLost = coinsLost,
		removed = removedDinos - kept,
		kept = kept,
		levelReset = 0,
		trophyNew = trophyId ~= nil,
		giftsReturned = 0,
		giftsLost = 0,
		traitOffer = offerStored,
	}
end

--[[
	Welle D 08.12.2026 (Rebirth-Traits): wählt Karte `index` aus dem gespeicherten Angebot
	(profile.rebirth.pendingTraitOffer). expectedId = die ID, die der Client gesehen hat (muss passen, sonst
	"stale"). maxStacks = höchste Stapelzahl dieses Traits (der Aufrufer rechnet sie aus Config/Traits).
	Danach: Stapel +1, traitPicks +1, Angebot leer. Rückgabe: (true, nil, id, Stapel) oder (false, Fehlercode).
	Fehler: noOffer, invalidArgument, stale, capped, limitReached. Bei Fehler ist NICHTS geändert.
]]
function ProfileOps.chooseTrait(profile: Profile, index: any, expectedId: any, maxStacks: any): (boolean, string?, string?, number?)
	local record = profile.rebirth
	local offer = record.pendingTraitOffer
	if type(offer) ~= "table" or #offer == 0 then
		return false, "noOffer", nil, nil
	end
	if not Util.isInteger(index) or index < 1 or index > #offer then
		return false, "invalidArgument", nil, nil
	end
	local id = offer[index]
	if not Util.isIdString(id, Config.MaxIdLength) then
		return false, "invalidArgument", nil, nil
	end
	if expectedId ~= nil and expectedId ~= id then
		return false, "stale", nil, nil
	end
	if not Util.isInteger(maxStacks) or maxStacks < 1 then
		return false, "invalidArgument", nil, nil
	end
	if type(record.traits) ~= "table" then
		record.traits = {}
	end
	local current = tonumber(record.traits[id]) or 0
	local limit = math.min(maxStacks, Config.MaxTraitStacks)
	if current >= limit then
		return false, "capped", nil, nil
	end
	if current <= 0 and Util.countKeys(record.traits) >= Config.MaxTraits then
		return false, "limitReached", nil, nil
	end

	-- ===== Ab hier nur Zuweisungen =====
	local stacks = math.floor(current) + 1
	record.traits[id] = stacks
	record.traitPicks = math.min((tonumber(record.traitPicks) or 0) + 1, Config.MaxSafeInteger)
	record.pendingTraitOffer = {}
	return true, nil, id, stacks
end

--[[
	Welle D 08.12.2026: speichert ein Angebot (vom Server gewürfelt). Nur wenn keins offen ist, außer
	replace = true (nur für ungültig gewordene Angebote nach einer Config-Änderung). Leeres Angebot = keins.
	Rückgabe: (true) oder (false, Fehlercode: offerOpen, invalidArgument, unchanged).
]]
function ProfileOps.setTraitOffer(profile: Profile, offer: any, replace: any): (boolean, string?)
	if type(offer) ~= "table" or not Util.isArray(offer) or #offer > Config.MaxTraitOffer then
		return false, "invalidArgument"
	end
	local copy: { string } = {}
	for _, id in offer do
		if not Util.isIdString(id, Config.MaxIdLength) or table.find(copy, id) ~= nil then
			return false, "invalidArgument"
		end
		table.insert(copy, id)
	end
	local record = profile.rebirth
	local current = record.pendingTraitOffer
	local hasPending = type(current) == "table" and #current > 0
	if hasPending and replace ~= true then
		return false, "offerOpen"
	end
	if not hasPending and #copy == 0 then
		return false, "unchanged"
	end
	record.pendingTraitOffer = copy
	return true, nil
end

--- mega fast-paced 08.12.2026: zählt Glücks-Züge im laufenden Durchgang (profile.rebirth.draws).
--- count = ganze Zahl >= 1 (Karten einer Ziehung). Rückgabe: (true) oder (false, Fehlercode).
function ProfileOps.addLuckDraws(profile: Profile, count: any): (boolean, string?)
	if not Util.isInteger(count) or count < 1 then
		return false, "invalidArgument"
	end
	local record = profile.rebirth
	record.draws = math.min((tonumber(record.draws) or 0) + count, Config.MaxSafeInteger)
	return true, nil
end

--- Welle E 08.12.2026 (Robux "Glück auffüllen", Produkt RebirthFill): erhöht die Glücks-Siege im laufenden Durchgang
--- (profile.battle.luckWins) um `wins` (ganze Zahl >= 1). Der Aufrufer rechnet die fehlenden Siege aus
--- (Luck.winsToFill). Rückgabe: (true) oder (false, Fehlercode).
function ProfileOps.addLuckWins(profile: Profile, wins: any): (boolean, string?)
	if not Util.isInteger(wins) or wins < 1 then
		return false, "invalidArgument"
	end
	profile.battle.luckWins = math.min((tonumber(profile.battle.luckWins) or 0) + wins, Config.MaxSafeInteger)
	return true, nil
end

export type SlotPurchaseSpec = {
	--- Gekaufte Stufen, die der Aufrufer gesehen hat (profile.extra.Shop.slotUpgrades; sonst "stale").
	expectedStep: number,
	--- Preis in Fossilien (Draw.getSlotUpgrade) und Plätze dieser Stufe.
	price: number,
	slots: number,
}

--[[
	Welle E 08.12.2026 ("Mehr Platz" für Fossilien, Draw.inventory.slotUpgrade): zieht den Preis ab, erhöht
	profile.inventorySlots um spec.slots und zählt die Stufe in profile.extra.Shop.slotUpgrades (EIN Schritt).
	Fehler: invalidArgument, stale, limitReached (über Config.MaxInventorySlots), insufficientFunds.
	Rückgabe: (true, nil, neue Stufe, neue Plätze) oder (false, Fehlercode). Bei Fehler ist NICHTS geändert.
]]
function ProfileOps.buyInventorySlots(profile: Profile, spec: any): (boolean, string?, number?, number?)
	if type(spec) ~= "table" then
		return false, "invalidArgument", nil, nil
	end
	local expectedStep, price, slots = spec.expectedStep, spec.price, spec.slots
	if not Util.isInteger(expectedStep) or not Util.isInteger(price) or not Util.isInteger(slots) then
		return false, "invalidArgument", nil, nil
	end
	if expectedStep < 0 or price < 0 or slots < 1 then
		return false, "invalidArgument", nil, nil
	end
	local shop = profile.extra.Shop
	if shop ~= nil and type(shop) ~= "table" then
		return false, "invalidArgument", nil, nil
	end
	local current = if shop ~= nil and Util.isInteger(shop.slotUpgrades) then math.max(shop.slotUpgrades, 0) else 0
	if current ~= expectedStep then
		return false, "stale", nil, nil
	end
	if profile.inventorySlots + slots > Config.MaxInventorySlots then
		return false, "limitReached", nil, nil
	end
	if profile.currency < price then
		return false, "insufficientFunds", nil, nil
	end

	if shop == nil then
		shop = {}
		profile.extra.Shop = shop
	end
	profile.currency -= price
	profile.inventorySlots += slots
	shop.slotUpgrades = current + 1
	return true, nil, current + 1, profile.inventorySlots
end

--- mega fast-paced 08.12.2026: merkt Gratis-Dinos aus der Spielzeit (UIDs) für die Rückgabe beim Rebirth.
--- Doppelte werden übersprungen; ist die Liste voll, fallen die ältesten heraus.
function ProfileOps.addRebirthGifts(profile: Profile, uids: any): (boolean, string?)
	if type(uids) ~= "table" or not Util.isArray(uids) or #uids > Config.MaxRebirthGifts then
		return false, "invalidArgument"
	end
	local record = profile.rebirth
	if type(record.gifts) ~= "table" then
		record.gifts = {}
	end
	local added = false
	for _, uid in uids do
		if Util.isIdString(uid, Config.MaxIdLength) and table.find(record.gifts, uid) == nil then
			table.insert(record.gifts, uid)
			added = true
		end
	end
	while #record.gifts > Config.MaxRebirthGifts do
		table.remove(record.gifts, 1)
	end
	return added, if added then nil else "unchanged"
end

--- Schaltet Welten frei (hängt fehlende IDs an profile.worlds.unlocked an). `ids` hat der Aufrufer
--- schon gegen Config/Worlds.luau geprüft. Rückgabe: (true) wenn mindestens eine neu ist, sonst (false, nil).
--[[
	Eier statt Packs 09.12.2026: Trainer-/Boss-Sieg in einem Zeitalter (AgeService.recordFightWin).
	Setzt profile.ageProgress[age] = step, wenn step genau der nächste Kampf ist (bisheriger Stand + 1).
	Ob das Zeitalter offen und bekannt ist, prüft der Aufrufer (Config/Eggs.luau nextFight).
	Rückgabe: (true) oder (false, Code): "invalidArgument", "stale" (step ist nicht der nächste Kampf),
	"limitReached" (zu viele Zeitalter).
]]
--- dragon (20.12.2026): derselbe Ablauf für die Drachenwelt, gespeichert in profile.extra.DragonProgress.
--- Dritte Rückgabe (21.12.2026): so viele Weihnachts-Dinos wurden dabei stärker (neues Zeitalter offen).
function ProfileOps.recordAgeFight(profile: Profile, age: any, step: any, dragon: any): (boolean, string?, number?)
	if not Util.isIdString(age, Config.MaxIdLength) then
		return false, "invalidArgument"
	end
	if not Util.isInteger(step) or step < 1 or step > Config.MaxAgeStep then
		return false, "invalidArgument"
	end
	local progress: { [string]: number } = profile.ageProgress
	if dragon == true then
		local extra: any = profile.extra
		if type(extra.DragonProgress) ~= "table" then
			extra.DragonProgress = {}
		end
		progress = extra.DragonProgress
	end
	local current = progress[age]
	local currentStep = if type(current) == "number" and current == current then math.floor(current) else 0
	if step ~= currentStep + 1 then
		return false, "stale"
	end
	if progress[age] == nil and Util.countKeys(progress) >= Config.MaxAges then
		return false, "limitReached"
	end
	progress[age] = step
	return true, nil, growChristmasDinos(profile)
end

--- Eier statt Packs 09.12.2026: Fortschritt aller Zeitalter leeren (AgeService.resetRun ausserhalb des Rebirths).
--- Rückgabe: (true) bei Änderung, (false, nil) wenn schon leer.
function ProfileOps.resetAgeProgress(profile: Profile): (boolean, string?)
	if next(profile.ageProgress) == nil then
		return false, nil
	end
	profile.ageProgress = {}
	growChristmasDinos(profile)
	return true, nil
end

function ProfileOps.unlockWorlds(profile: Profile, ids: any): (boolean, string?)
	if type(ids) ~= "table" or not Util.isArray(ids) or #ids > Config.MaxWorlds then
		return false, "invalidArgument"
	end
	local unlocked = profile.worlds.unlocked
	local toAdd: { string } = {}
	for _, id in ids do
		if not Util.isIdString(id, Config.MaxIdLength) then
			return false, "invalidArgument"
		end
		if table.find(unlocked, id) == nil and table.find(toAdd, id) == nil then
			table.insert(toAdd, id)
		end
	end
	if #toAdd == 0 then
		return false, nil
	end
	if #unlocked + #toAdd > Config.MaxWorlds then
		return false, "limitReached"
	end
	for _, id in toAdd do
		table.insert(unlocked, id)
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026, CompanionService)
---------------------------------------------------------------------------

--[[
	Merkt Zeitpunkt (os.time des Servers) und Münzen/s der ausgerüsteten Pets in profile.extra.Pets
	(lastSeen, rate). Andere Felder unter extra.Pets bleiben. Rückgabe: (true) oder (false, "invalidArgument").
]]
function ProfileOps.setPetOfflineStamp(profile: Profile, time: any, rate: any): (boolean, string?)
	if not Util.isInteger(time) or time < 0 or time > Config.MaxSafeInteger then
		return false, "invalidArgument"
	end
	if type(rate) ~= "number" or rate ~= rate or rate < 0 or rate == math.huge then
		return false, "invalidArgument"
	end
	if type(profile.extra) ~= "table" then
		profile.extra = {}
	end
	local pets = profile.extra.Pets
	if type(pets) ~= "table" then
		pets = {}
		profile.extra.Pets = pets
	end
	pets.lastSeen = time
	pets.rate = rate
	return true, nil
end

--[[
	Nimmt den Stempel: liest UND löscht ihn in einem Schritt (so zählt jede Abwesenheit höchstens einmal).
	Rückgabe: (true, nil, lastSeen, rate) oder (false, "none") ohne gültigen Stempel (ein kaputter wird gelöscht).
]]
function ProfileOps.takePetOfflineStamp(profile: Profile): (boolean, string?, number?, number?)
	local pets = if type(profile.extra) == "table" then profile.extra.Pets else nil
	if type(pets) ~= "table" or pets.lastSeen == nil then
		return false, "none", nil, nil
	end
	local lastSeen = pets.lastSeen
	local rate = pets.rate
	pets.lastSeen = nil
	pets.rate = nil
	if not Util.isInteger(lastSeen) or type(rate) ~= "number" or rate ~= rate or rate < 0 or rate == math.huge then
		return true, "invalid", nil, nil
	end
	return true, nil, lastSeen, rate
end

---------------------------------------------------------------------------
-- Handel (nur von Trade.luau benutzt)
---------------------------------------------------------------------------

--- Prüft, ob dieses Profil die genannten Dinos in einen Handel geben darf.
function ProfileOps.checkTradeOffer(profile: Profile, uids: any): (boolean, string?)
	local okList, listErr = checkUidList(uids, Config.TradeMaxDinosPerSide)
	if not okList then
		return false, listErr
	end
	for _, uid in uids do
		local dino = profile.dinos[uid]
		if dino == nil then
			return false, "notOwned"
		end
		if dino.tradeId ~= nil then
			return false, "inTrade"
		end
		if dino.locked == true or table.find(GODLY_PAIR, dino.dinoId) or table.find(BOUND_REWARD, dino.dinoId) then
			return false, "locked"
		end
		if ProfileOps.exhibitSet(profile)[uid] then
			return false, "inPark"
		end
		if vaulted(profile, dino) then
			return false, "vaultLocked"
		end
	end
	if Util.countKeys(profile.pendingTrades) >= Config.MaxPendingTrades then
		return false, "pendingLimit"
	end
	return true, nil
end

--- Bereitet einen Handel vor: sperrt die abzugebenden Dinos und trägt den offenen Handel ein.
--- Vorher mit checkTradeOffer prüfen.
function ProfileOps.prepareTrade(
	profile: Profile,
	tradeId: string,
	partnerUserId: number,
	give: { string },
	receiveCount: number,
	now: number
)
	for _, uid in give do
		local dino = profile.dinos[uid]
		if dino then
			dino.tradeId = tradeId
		end
	end
	profile.pendingTrades[tradeId] = {
		partnerUserId = partnerUserId,
		give = table.clone(give),
		receiveCount = receiveCount,
		createdAt = now,
	}
end

--- true, wenn der vorbereitete Handel noch vollständig ist (Eintrag da, alle Dinos da und gesperrt).
function ProfileOps.isTradePrepared(profile: Profile, tradeId: string): boolean
	local pending = profile.pendingTrades[tradeId]
	if pending == nil then
		return false
	end
	for _, uid in pending.give do
		local dino = profile.dinos[uid]
		if dino == nil or dino.tradeId ~= tradeId then
			return false
		end
	end
	return true
end

--- Kopien der abzugebenden Dinos für das Handels-Journal (ohne Sperren).
function ProfileOps.exportTradeDinos(profile: Profile, tradeId: string): { any }
	local result: { any } = {}
	local pending = profile.pendingTrades[tradeId]
	if pending == nil then
		return result
	end
	for _, uid in pending.give do
		local dino = profile.dinos[uid]
		if dino then
			table.insert(result, {
				uid = dino.uid,
				dinoId = dino.dinoId,
				variant = dino.variant,
				level = dino.level,
				xp = dino.xp,
				fossilized = dino.fossilized,
				isHybrid = dino.isHybrid,
				obtainedAt = dino.obtainedAt,
				egg = dino.egg,
				paid = dino.paid,
			})
		end
	end
	return result
end

--- Bricht einen vorbereiteten Handel ab: Sperren lösen, Eintrag entfernen. Nichts wird übertragen.
--- Rückgabe: true, wenn es den Eintrag gab.
function ProfileOps.abortTrade(profile: Profile, tradeId: string): boolean
	local pending = profile.pendingTrades[tradeId]
	if pending == nil then
		return false
	end
	for _, uid in pending.give do
		local dino = profile.dinos[uid]
		if dino and dino.tradeId == tradeId then
			dino.tradeId = nil
		end
	end
	profile.pendingTrades[tradeId] = nil
	return true
end

--[[
	Führt einen beschlossenen Handel in diesem Profil aus: eigene Dinos weg, fremde dazu.
	Wirkt nur, solange der offene Handel noch eingetragen ist. Dadurch ist die Funktion
	beliebig oft aufrufbar, ohne dass etwas doppelt passiert.
	`incoming` = Dinos aus dem Journal (behalten ihre uid).
	Rückgabe: true, wenn ausgeführt wurde.
]]
function ProfileOps.applyTrade(profile: Profile, tradeId: string, incoming: { any }, now: number): boolean
	local pending = profile.pendingTrades[tradeId]
	if pending == nil then
		return false
	end

	for _, uid in pending.give do
		deleteDino(profile, uid)
	end

	for _, source in incoming do
		local valid = type(source) == "table" and type(source.uid) == "string" and type(source.dinoId) == "string"
		if valid and profile.dinos[source.uid] == nil then
			local level = if Util.isFiniteNumber(source.level)
				then math.clamp(math.floor(source.level), 1, Config.MaxDinoLevel)
				else 1
			local xp = if Util.isFiniteNumber(source.xp)
				then math.clamp(math.floor(source.xp), 0, Config.MaxDinoXp)
				else 0
			local dino: DinoInstance = {
				uid = source.uid,
				dinoId = source.dinoId,
				variant = if type(source.variant) == "string" then source.variant else "None",
				level = level,
				xp = xp,
				fossilized = source.fossilized == true,
				isHybrid = source.isHybrid == true,
				obtainedAt = now,
				egg = if Util.isIdString(source.egg, Config.MaxIdLength) then source.egg else nil, -- 13.12.2026
				-- Sicherheit C2 08.12.2026: Herkunft "Handel". Getauschte Dinos zählen nicht für "Seltenster Dino"
				-- und "Höchstes Dino-Level" (LeaderboardService/Scores.ownedBest): sonst reicht eine Gruppe einen
				-- Secret-Dino herum und füllt die Wochen-Liste (Gleichstand = alle Wochen-Champion).
				traded = true,
				paid = if source.paid == true then true else nil,
			}
			insertDino(profile, dino)
		end
	end

	profile.pendingTrades[tradeId] = nil
	profile.stats.tradesCompleted = (profile.stats.tradesCompleted or 0) + 1
	return true
end

return ProfileOps
