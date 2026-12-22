--!strict
--[[
	Data/Migrations.luau – bringt ein geladenes Profil auf den aktuellen Stand.

	Ablauf von Migrations.prepare (läuft im Arbeitsspeicher, NACH dem Laden, schreibt nichts):
	  1. Migration: für jede alte Schema-Version ein Schritt, bis SCHEMA_VERSION erreicht ist.
	  2. Reconcile: fehlende Felder werden mit den Standardwerten ergänzt.
	  3. Aufräumen: Verweise auf nicht mehr vorhandene Dinos entfernen, Werte in gültige
	     Bereiche bringen, Handels-Sperren mit den offenen Handeln abgleichen.

	Schlägt etwas fehl, liefert prepare (false, Grund). Der Aufrufer lädt das Profil dann
	NICHT (Spieler wird gekickt) und überschreibt nichts im DataStore.

	NEUE SCHEMA-VERSION ANLEGEN
	  1. In src/shared/Types/Profile.luau SCHEMA_VERSION um 1 erhöhen.
	  2. Unten in `steps` einen Schritt [alteVersion] = function(data) ... end ergänzen,
	     der die Daten von alteVersion auf alteVersion + 1 umbaut.
	  Schritte dürfen nicht warten und müssen auch mit unvollständigen Daten zurechtkommen.
	  Alte Schritte nie löschen (Spieler können nach Monaten zurückkommen).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.DataConfig)
local Util = require(script.Parent.Util)

local ProfileTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"):WaitForChild("Profile"))

local Migrations = {}

--- steps[n] baut Daten von Version n auf Version n + 1 um.
local steps: { [number]: (data: any) -> () } = {
	-- Beispiel für später:
	-- [1] = function(data)
	-- 	data.neuesFeld = data.altesFeld
	-- 	data.altesFeld = nil
	-- end,
}

--- Standardprofil mit den Werten aus der Konfig.
function Migrations.createDefault(now: number): ProfileTypes.Profile
	return ProfileTypes.createDefault(now, {
		inventorySlots = Config.DefaultInventorySlots,
		companionSlots = Config.DefaultCompanionSlots,
		victoryAnimation = Config.DefaultVictoryAnimation,
		-- Eier statt Packs 09.12.2026: neue Profile starten mit Eggs.startCoins. Reconcile gibt diesen Wert auch
		-- sehr alten Profilen ohne Feld coins (vor 08.12.2026); bestehende Münzen bleiben unberührt.
		startCoins = Config.DefaultStartCoins,
	})
end

--- Eier statt Packs 09.12.2026: Shared.Config.Eggs (nicht in Config/init) per FindFirstChild + pcall, wie Worlds.
local function loadEggs(): any
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local configFolder = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
	local module = if configFolder then configFolder:FindFirstChild("Eggs") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, loaded = pcall(require, module :: ModuleScript)
		if ok and type(loaded) == "table" and type((loaded :: any).ageOrder) == "table" then
			return loaded
		end
	end
	return nil
end

local function clampInteger(value: any, minimum: number, maximum: number, fallback: number): number
	if not Util.isFiniteNumber(value) then
		return fallback
	end
	return math.clamp(math.floor(value), minimum, maximum)
end

--- Entfernt aus einer uid-Liste alles, was kein vorhandener Dino ist, sowie Doppelte.
local function cleanUidList(list: any, dinos: { [string]: any }, maxLength: number): { string }
	local result: { string } = {}
	if type(list) ~= "table" then
		return result
	end
	local seen: { [string]: boolean } = {}
	for _, uid in list do
		if #result >= maxLength then
			break
		end
		if type(uid) == "string" and dinos[uid] ~= nil and not seen[uid] then
			seen[uid] = true
			table.insert(result, uid)
		end
	end
	return result
end

local function cleanNumberList(list: any, maximum: number): { number }
	local result: { number } = {}
	if type(list) ~= "table" then
		return result
	end
	local seen: { [number]: boolean } = {}
	for _, value in list do
		if Util.isInteger(value) and value >= 1 and value <= maximum and not seen[value] then
			seen[value] = true
			table.insert(result, value)
		end
	end
	return result
end

local function sanitize(data: any, notes: { string })
	local now = os.time()

	-- Offene Handel: nur wohlgeformte Einträge behalten.
	for tradeId, pending in data.pendingTrades do
		local valid = type(tradeId) == "string"
			and type(pending) == "table"
			and type(pending.give) == "table"
			and Util.isArray(pending.give)
			and Util.isFiniteNumber(pending.partnerUserId)
		if valid then
			pending.receiveCount = clampInteger(pending.receiveCount, 0, Config.TradeMaxDinosPerSide, 0)
			pending.createdAt = clampInteger(pending.createdAt, 0, Config.MaxSafeInteger, now)
		else
			table.insert(notes, `pendingTrades.{tostring(tradeId)}: unlesbarer Eintrag entfernt`)
			data.pendingTrades[tradeId] = nil
		end
	end

	-- Dinos
	for uid, dino in data.dinos do
		if type(uid) ~= "string" or type(dino) ~= "table" or type(dino.dinoId) ~= "string" then
			table.insert(notes, `dinos.{tostring(uid)}: unlesbarer Eintrag entfernt`)
			data.dinos[uid] = nil
			continue
		end
		dino.uid = uid
		if type(dino.variant) ~= "string" then
			dino.variant = "None"
		end
		dino.level = clampInteger(dino.level, 1, Config.MaxDinoLevel, 1)
		dino.xp = clampInteger(dino.xp, 0, Config.MaxDinoXp, 0)
		dino.fossilized = dino.fossilized == true
		dino.isHybrid = dino.isHybrid == true
		dino.obtainedAt = clampInteger(dino.obtainedAt, 0, Config.MaxSafeInteger, now)
		if dino.locked ~= true then
			dino.locked = nil
		end
		-- 13.12.2026: Herkunfts-Ei (Text wie "Trias_4" oder nil)
		if dino.egg ~= nil and (type(dino.egg) ~= "string" or #dino.egg > Config.MaxIdLength) then
			dino.egg = nil
		end
		-- 21.12.2026 (Wunsch des Nutzers): Bestenlisten-Dino Kronarok immer mit Eiszeit-Stärke, auch schon vergebene
		if dino.dinoId == "Kronarok" then
			dino.egg = "Eiszeit_7"
		end
		-- Sicherheit C2 08.12.2026: Herkunft "Handel" (nur true oder nil)
		if dino.traded ~= true then
			dino.traded = nil
		end
		-- Handels-Sperre nur behalten, wenn es den offenen Handel noch gibt.
		if dino.tradeId ~= nil and (type(dino.tradeId) ~= "string" or data.pendingTrades[dino.tradeId] == nil) then
			dino.tradeId = nil
		end
	end

	-- Jeder Dino eines offenen Handels ist gesperrt.
	for tradeId, pending in data.pendingTrades do
		for _, uid in pending.give do
			local dino = if type(uid) == "string" then data.dinos[uid] else nil
			if dino then
				dino.tradeId = tradeId
			end
		end
	end

	-- Zahlen in gültige Bereiche
	data.inventorySlots = clampInteger(data.inventorySlots, 1, Config.MaxInventorySlots, Config.DefaultInventorySlots)
	data.companionSlots =
		clampInteger(data.companionSlots, 0, Config.MaxCompanionSlots, Config.DefaultCompanionSlots)
	data.currency = clampInteger(data.currency, 0, Config.MaxCurrency, 0)
	-- Münzen-Wirtschaft 08.12.2026 (ältere Profile bekommen coins = 0 und unlocks = {} per reconcile).
	data.coins = clampInteger(data.coins, 0, Config.MaxCoins, 0)
	do
		local unlocks: { [string]: boolean } = {}
		local count = 0
		if type(data.unlocks) == "table" then
			for key, value in data.unlocks do
				if count < Config.MaxUnlocks and Util.isIdString(key, Config.MaxIdLength) and value == true then
					unlocks[key] = true
					count += 1
				end
			end
		end
		data.unlocks = unlocks
	end

	local battle = data.battle
	battle.wins = clampInteger(battle.wins, 0, Config.MaxSafeInteger, 0)
	battle.losses = clampInteger(battle.losses, 0, Config.MaxSafeInteger, 0)
	battle.winStreak = clampInteger(battle.winStreak, 0, Config.MaxSafeInteger, 0)
	battle.bestWinStreak = clampInteger(battle.bestWinStreak, 0, Config.MaxSafeInteger, 0)
	battle.luckWins = clampInteger(battle.luckWins, 0, Config.MaxSafeInteger, 0)
	-- Tageszähler (neu seit 07.12.2026; ältere Profile bekommen ihn per reconcile mit day = 0).
	-- Nur Text-Schlüssel mit Zahl >= 0 behalten. Ein alter Tag wird erst beim nächsten Kampf zurückgesetzt.
	local daily = battle.daily
	daily.day = clampInteger(daily.day, 0, Config.MaxSafeInteger, 0)
	daily.bot = clampInteger(daily.bot, 0, Config.MaxSafeInteger, 0)
	daily.raid = clampInteger(daily.raid, 0, Config.MaxSafeInteger, 0)
	for key, count in daily.pairs do
		if type(key) ~= "string" or type(count) ~= "number" then
			daily.pairs[key] = nil
		else
			daily.pairs[key] = clampInteger(count, 0, Config.MaxSafeInteger, 0)
		end
	end

	local seasonPass = data.seasonPass
	seasonPass.xp = clampInteger(seasonPass.xp, 0, Config.MaxSeasonXp, 0)
	seasonPass.claimedFree = cleanNumberList(seasonPass.claimedFree, Config.MaxSeasonTier)
	seasonPass.claimedPremium = cleanNumberList(seasonPass.claimedPremium, Config.MaxSeasonTier)

	for potionId, potion in data.potions do
		if type(potionId) ~= "string" or type(potion) ~= "table" then
			data.potions[potionId] = nil
		else
			potion.expiresAt = clampInteger(potion.expiresAt, 0, Config.MaxSafeInteger, 0)
			potion.stock = clampInteger(potion.stock, 0, Config.MaxPotionStock, 0)
		end
	end

	-- Verweise auf Dinos
	data.team = cleanUidList(data.team, data.dinos, Config.TeamSize)
	data.companions = cleanUidList(data.companions, data.dinos, Config.MaxCompanionSlots)
	if type(data.park.placements) ~= "table" then
		data.park.placements = {}
	end
	for slotKey, placement in data.park.placements do
		local valid = type(slotKey) == "string"
			and type(placement) == "table"
			and type(placement.uid) == "string"
			and data.dinos[placement.uid] ~= nil
		if not valid then
			data.park.placements[slotKey] = nil
		end
	end

	-- 21.12.2026 (Wunsch des Nutzers): nach einem Rebirth stehen Park-Dinos nur noch im Park, die alte Park-Sperre ist weg.
	-- Einmalig: im Park gerettete Dinos (saved), deren Zeitalter noch zu ist, werden Ausstellungsstücke im Park;
	-- alle anderen (Zeitalter schon offen) sind ab jetzt normale Dinos.
	do
		local placed: { [string]: boolean } = {}
		for slotKey, placement in data.park.placements do
			if placed[placement.uid] then
				data.park.placements[slotKey] = nil -- nie doppelt
			end
			placed[placement.uid] = true
		end
		if type(data.extra) == "table" and data.extra.ParkExhibits ~= true then
			local eggs = loadEggs()
			local progress = if type(data.ageProgress) == "table" then data.ageProgress else {}
			local slot = 1
			for uid, dino in data.dinos do
				if dino.saved ~= true then
					continue
				end
				local index = if eggs ~= nil and type(eggs.savedAgeIndex) == "function" then eggs.savedAgeIndex(dino) else nil
				local open = index == nil or index <= 1 or eggs.isAgeOpen(progress, eggs.ageOrder[index])
				dino.saved = nil
				if open or placed[uid] or dino.paid == true or dino.tradeId ~= nil then
					continue
				end
				while data.park.placements["p" .. slot] ~= nil do
					slot += 1
				end
				if slot <= Config.MaxParkPlacements then
					data.park.placements["p" .. slot] = { uid = uid }
					placed[uid] = true
					dino.saved = true
				end
			end
			data.extra.ParkExhibits = true
		end
		for uid, dino in data.dinos do
			if dino.saved ~= nil and not (dino.saved == true and placed[uid]) then
				dino.saved = nil
			end
		end
		for _, area in { "team", "companions" } do
			local list = data[area]
			for i = #list, 1, -1 do
				local dino = data.dinos[list[i]]
				if dino ~= nil and dino.saved == true then -- nur Ausstellungsstücke, andere Park-Dinos bleiben im Team
					table.remove(list, i)
				end
			end
		end
	end

	-- Belege: nur Texte, ohne Lücken
	local receipts: { string } = {}
	for _, purchaseId in data.receipts do
		if type(purchaseId) == "string" then
			table.insert(receipts, purchaseId)
		end
	end
	data.receipts = receipts

	-- Spielzeit-Belohnungen (fast-paced 07.12.2026, PlaytimeService; ältere Profile bekommen playtime und
	-- mailbox per reconcile). Zahlen klemmen, Listen säubern, Abhol-Fach auf PlaytimeRewards.mailboxMax kürzen.
	do
		local playtime = data.playtime
		playtime.day = clampInteger(playtime.day, 0, Config.MaxSafeInteger, 0)
		playtime.seconds = clampInteger(playtime.seconds, 0, Config.MaxSafeInteger, 0)
		playtime.claimed = cleanNumberList(playtime.claimed, 1440) -- minutes-Werte, höchstens ein Tag
		-- Münzen-Wirtschaft 08.12.2026: Spielzeit über alle Tage. Enthält die Sekunden des laufenden Tages,
		-- darum nie kleiner als seconds (ältere Profile starten so mit den Sekunden des Tages).
		playtime.total = math.max(clampInteger(playtime.total, 0, Config.MaxSafeInteger, 0), playtime.seconds)
		-- Welle E 08.12.2026: Spielzeit pro Server-Sitzung. lastSeen = letzte gezählte Sekunde (os.time).
		-- Fehlt es (älteres Profil), beginnt PlaytimeService beim Laden eine neue Sitzung.
		if playtime.lastSeen ~= nil then
			playtime.lastSeen = clampInteger(playtime.lastSeen, 0, Config.MaxSafeInteger, 0)
		end

		local mailboxMax = 50 -- Ersatz, falls Config/PlaytimeRewards fehlt
		local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
		local configFolder = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
		local playtimeModule = if configFolder then configFolder:FindFirstChild("PlaytimeRewards") else nil
		if playtimeModule ~= nil and playtimeModule:IsA("ModuleScript") then
			local ok, playtimeConfig = pcall(require, playtimeModule :: ModuleScript)
			if ok and type(playtimeConfig) == "table" and Util.isInteger((playtimeConfig :: any).mailboxMax) then
				mailboxMax = math.max((playtimeConfig :: any).mailboxMax, 0)
			end
		end

		local mailbox: { any } = {}
		local dropped = 0
		if type(data.mailbox) == "table" then
			for _, entry in data.mailbox do
				if type(entry) ~= "table" or type(entry.kind) ~= "string" then
					dropped += 1
					continue
				end
				if #mailbox >= mailboxMax then
					dropped += 1
					continue
				end
				local clean: { [string]: any } = { kind = entry.kind }
				-- Welle B 08.12.2026: "variant" (feste Variante) und "champion" (Wochen-Champion, einmaliger Eintrag)
				for _, key in { "rarity", "potionId", "passKey", "variant", "champion" } do
					if type(entry[key]) == "string" then
						clean[key] = entry[key]
					end
				end
				for _, key in { "count", "seconds", "amount" } do
					if entry[key] ~= nil then
						clean[key] = clampInteger(entry[key], 0, Config.MaxSafeInteger, 0)
					end
				end
				-- mega fast-paced 08.12.2026: beim Rebirth zurückgelegter Gratis-Dino
				if entry.returned == true then
					clean.returned = true
				end
				if entry.dragon == true then -- 21.12.2026: Scales/Crystals der Drachenwelt
					clean.dragon = true
				end
				for _, key in { "best", "hybrid" } do -- 21.12.2026: Index-Belohnung
					if entry[key] == true then
						clean[key] = true
					end
				end
				table.insert(mailbox, clean)
			end
		end
		if dropped > 0 then
			table.insert(notes, `mailbox: {dropped} unlesbare oder überzählige Einträge entfernt`)
		end
		data.mailbox = mailbox
	end

	-- Rebirth und Welten (Rebirth/Welten 07.12.2026; ältere Profile bekommen beide Felder per reconcile).
	-- Zahlen klemmen; Welten: nur bekannte IDs ohne Doppelte, Startwelt immer dabei (Config/Worlds.luau,
	-- per FindFirstChild + pcall wie PlaytimeRewards; fehlt die Config, nur Format prüfen).
	do
		local rebirth = data.rebirth
		rebirth.count = clampInteger(rebirth.count, 0, Config.MaxRebirths, 0)
		rebirth.lastAt = clampInteger(rebirth.lastAt, 0, Config.MaxSafeInteger, 0)
		rebirth.spent = clampInteger(rebirth.spent, 0, Config.MaxSafeInteger, 0)
		-- mega fast-paced 08.12.2026: Glücks-Züge und Gratis-Dinos des Durchgangs
		rebirth.draws = clampInteger(rebirth.draws, 0, Config.MaxSafeInteger, 0)
		local gifts: { string } = {}
		if type(rebirth.gifts) == "table" then
			for _, uid in rebirth.gifts do
				if
					Util.isIdString(uid, Config.MaxIdLength)
					and table.find(gifts, uid) == nil
					and #gifts < Config.MaxRebirthGifts
				then
					table.insert(gifts, uid)
				end
			end
		end
		rebirth.gifts = gifts

		-- Welle D 08.12.2026: Traits (bleiben für immer). Nur Format prüfen: unbekannte IDs bleiben gespeichert
		-- (Config könnte sie später wieder führen), wirken aber nicht (Traits.getBonuses kennt sie nicht).
		local traits: { [string]: number } = {}
		local traitCount = 0
		if type(rebirth.traits) == "table" then
			for id, stacks in rebirth.traits do
				if
					traitCount < Config.MaxTraits
					and Util.isIdString(id, Config.MaxIdLength)
					and type(stacks) == "number"
					and stacks == stacks
					and stacks >= 1
				then
					traits[id] = clampInteger(stacks, 1, Config.MaxTraitStacks, 1)
					traitCount += 1
				end
			end
		end
		rebirth.traits = traits
		local offer: { string } = {}
		if type(rebirth.pendingTraitOffer) == "table" then
			for _, id in rebirth.pendingTraitOffer do
				if
					#offer < Config.MaxTraitOffer
					and Util.isIdString(id, Config.MaxIdLength)
					and table.find(offer, id) == nil
				then
					table.insert(offer, id)
				end
			end
		end
		rebirth.pendingTraitOffer = offer
		rebirth.traitPicks = clampInteger(rebirth.traitPicks, 0, Config.MaxSafeInteger, 0)

		local worldsConfig: any = nil
		local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
		local configFolder = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
		local worldsModule = if configFolder then configFolder:FindFirstChild("Worlds") else nil
		if worldsModule ~= nil and worldsModule:IsA("ModuleScript") then
			local ok, loaded = pcall(require, worldsModule :: ModuleScript)
			if ok and type(loaded) == "table" and type((loaded :: any).normalize) == "function" then
				worldsConfig = loaded
			end
		end

		local before = data.worlds.unlocked
		local cleaned: { string } = {}
		local seen: { [string]: boolean } = {}
		if type(before) == "table" then
			for _, id in before do
				if Util.isIdString(id, Config.MaxIdLength) and not seen[id] and #cleaned < Config.MaxWorlds then
					seen[id] = true
					table.insert(cleaned, id)
				end
			end
		end
		if worldsConfig ~= nil then
			local ok, normalized = pcall(worldsConfig.normalize, cleaned)
			if ok and type(normalized) == "table" then
				cleaned = normalized
			end
		elseif not seen[ProfileTypes.DEFAULT_START_WORLD] then
			table.insert(cleaned, 1, ProfileTypes.DEFAULT_START_WORLD)
		end
		if type(before) ~= "table" or #before ~= #cleaned then
			table.insert(notes, `worlds.unlocked: bereinigt ({#cleaned} offen)`)
		end
		data.worlds.unlocked = cleaned
	end

	-- Eier statt Packs 09.12.2026: Fortschritt je Zeitalter (ältere Profile bekommen {} per reconcile; ihre alten
	-- Etappen-Freischaltungen in worlds.unlocked verfallen, Worlds.normalize behält dort nur Zeitalter-IDs).
	-- Nur bekannte Zeitalter (Eggs.ageOrder; fehlt Eggs, nur Format prüfen), ganze Zahl 0..MaxAgeStep.
	-- Einträge mit 0 fallen weg (fehlend = 0).
	do
		local eggs = loadEggs()
		local before = data.ageProgress
		local cleaned: { [string]: number } = {}
		local kept = 0
		local total = 0
		if type(before) == "table" then
			for age, step in before do
				total += 1
				if
					kept < Config.MaxAges
					and Util.isIdString(age, Config.MaxIdLength)
					and (eggs == nil or table.find(eggs.ageOrder, age) ~= nil)
					and type(step) == "number"
					and step == step
				then
					local value = clampInteger(step, 0, Config.MaxAgeStep, 0)
					if value > 0 then
						cleaned[age] = value
						kept += 1
					end
				end
			end
		end
		if type(before) ~= "table" or kept ~= total then
			table.insert(notes, `ageProgress: bereinigt ({kept} Zeitalter mit Fortschritt)`)
		end
		data.ageProgress = cleaned
		-- 21.12.2026 (Wunsch des Nutzers): Weihnachts-Dinos wachsen mit (Config/Christmas.growDinos)
		if eggs ~= nil and type(eggs.highestOpenAge) == "function" then
			local ok, err = pcall(function()
				local christmas = require(ReplicatedStorage.Shared.Config.Christmas) :: any
				-- 22.12.2026 (Wunsch des Nutzers): der Gratis-Dino wächst mit. Schon abgeholte erkennt man an der gleichen
				-- Zeit wie der Abhol-Vermerk (extra.FreeDino.at); getauschte und gezogene Exemplare haben sie nicht.
				local freeDino = require(ReplicatedStorage.Shared.Config.FreeDino) :: any
				local claim = if type(data.extra) == "table" then data.extra.FreeDino else nil
				if type(claim) == "table" and type(claim.at) == "number" then
					for _, dino in data.dinos do
						if dino.dinoId == claim.claimed and dino.variant == freeDino.variant and dino.egg == nil
							and dino.traded ~= true and dino.obtainedAt >= claim.at and dino.obtainedAt <= claim.at + 2
						then
							dino.egg = eggs.growPrefix .. eggs.ageOrder[1]
							break
						end
					end
				end
				christmas.growDinos(data.dinos, eggs.highestOpenAge(cleaned) .. "_7")
			end)
			if not ok then
				table.insert(notes, `Weihnachts-Dinos: {tostring(err)}`)
			end
		end
	end
end

--[[
	Bringt ein geladenes Profil auf den aktuellen Stand (Migration, Reconcile, Aufräumen).
	Ändert `data` direkt. Rückgabe: (true, nil) oder (false, Grund).
	Bei false darf das Profil nicht benutzt und nicht gespeichert werden.
]]
function Migrations.prepare(data: any, userId: number): (boolean, string?)
	if type(data) ~= "table" then
		return false, "Profil ist keine Tabelle"
	end

	local version = data.schemaVersion
	if not Util.isInteger(version) or version < 1 then
		return false, `ungültige schemaVersion ({tostring(version)})`
	end
	if version > ProfileTypes.SCHEMA_VERSION then
		return false, `Profil hat neuere Schema-Version {version} (Server kennt {ProfileTypes.SCHEMA_VERSION})`
	end

	-- 1. Migration
	while version < ProfileTypes.SCHEMA_VERSION do
		local step = steps[version]
		if step == nil then
			return false, `Migrationsschritt für Version {version} fehlt`
		end
		step(data)
		version += 1
		data.schemaVersion = version
	end

	-- 2. Reconcile
	local errors: { string } = {}
	Util.reconcile(data, Migrations.createDefault(os.time()), "profile", errors)
	if #errors > 0 then
		return false, `falsche Datentypen: {table.concat(errors, "; ")}`
	end

	-- 3. Aufräumen
	local notes: { string } = {}
	sanitize(data, notes)
	for _, note in notes do
		warn(`[Data] Profil {userId}: {note}`)
	end

	return true, nil
end

return Migrations
