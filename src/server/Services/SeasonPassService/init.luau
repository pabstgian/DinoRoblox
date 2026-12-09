--!strict
--[[
	SeasonPassService (Agent 20) – Saison-Pass mit Gratis- und Premium-Spur.

	Werte: Config/SeasonPass.luau (Stufen, XP, Belohnungen, Saison-Kalender).
	Spielstand: profile.seasonPass (seasonId, xp, premium, claimedFree, claimedPremium) über die
	Data-API; dazu profile.extra.SeasonPass = { bonusInventorySlots, history }.

	Öffentliche Funktionen (für andere Dienste):
	    SeasonPassService.addXp(player, amount): (boolean, string?)   -- über MonetizationService.addSeasonXp
	    SeasonPassService.ensureSeason(player): boolean               -- Saisonwechsel nachholen (wartet nicht)
	    SeasonPassService.isPremium(player): boolean
	    SeasonPassService.grantPremiumFromPurchase(player): (boolean, boolean)  -- NUR aus ProcessReceipt
	    SeasonPassService.getCurrentSeason(): SeasonInfo

	Eier statt Packs 09.12.2026: Belohnungen vom Typ "Pack" sind Eier (SmallPack/BigPack/MegaPack -> Fossil-Ei 5 /
	Fossil-Ei 6 / Spezial-Ei des höchsten offenen Zeitalters, Eggs.fromLegacyPack). SeasonPass.packRewardMode "Egg":
	beim Abholen über ClaimTier/ClaimAll öffnet DrawService.grantPack das Ei (darf kurz warten, die Stufe ist dann
	schon markiert); fehlt der Platz oder klappt es nicht, gibt es den Ei-Preis × Anzahl als Gutschrift. Beim
	automatischen Abholen am Saisonende immer Gutschrift (wartet nie).

	Sicherheit:
	- Belohnungen nie doppelt: Data.claimSeasonTier markiert die Stufe, erst danach wird vergeben. Alles, was beim
	  Vergeben scheitern könnte, wird VORHER geprüft (Ei-Belohnung: Ersatz-Gutschrift, falls das Ei nicht geht).
	- Der Client schickt nur "Stufe X der Spur Y abholen"; erreicht, Premium und Belohnung prüft
	  der Server.

	Beschreibung und Remotes: docs/systeme/Monetization.md
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local SeasonPass = require(ConfigFolder:WaitForChild("SeasonPass")) :: any
local Monetization = require(ConfigFolder:WaitForChild("Monetization")) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy")) :: any
-- Eier statt Packs 09.12.2026: Ei-Belohnungen (Eggs.fromLegacyPack), Art-Namen (Packs.texts.kindNames)
local Eggs = require(ConfigFolder:WaitForChild("Eggs")) :: any
local Packs = require(ConfigFolder:WaitForChild("Packs")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Net = require(Shared:WaitForChild("Net")) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data")) :: any

local SYSTEM = "SeasonPass"
local PREMIUM_KEY = "SeasonPassPremium"
local ROLLOVER_CHECK_SECONDS = 15
local HISTORY_MAX = 20
local MAX_XP_PER_CALL = 100000

local SeasonPassService = {}

local remotes: { [string]: any } = {}

local function getMonetizationService(): any?
	local module = script.Parent:FindFirstChild("MonetizationService")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- Eier statt Packs 09.12.2026: DrawService verzögert laden (Ei-Belohnungen öffnen). nil, wenn er fehlt.
local function getDrawService(): any?
	local module = script.Parent:FindFirstChild("DrawService")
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

--- Premium als Gamepass (einmal kaufen, gilt für alle Saisons) statt als Dev-Product.
local function isGamepassMode(): boolean
	return Monetization.productByKey[PREMIUM_KEY] == nil and Monetization.gamepassByKey[PREMIUM_KEY] ~= nil
end

local function getPotionId(): string
	local fromLuck = Luck.potion and Luck.potion.id
	if type(fromLuck) == "string" and #fromLuck > 0 then
		return fromLuck
	end
	return Monetization.luckPotionId
end

---------------------------------------------------------------------------
-- Saison
---------------------------------------------------------------------------

function SeasonPassService.getCurrentSeason(): any
	return SeasonPass.getSeason(os.time())
end

--- true, wenn `seasonId` die laufende Saison ist (oder eine neuere: Uhr dieses Servers hinkt).
local function isCurrentOrNewer(seasonId: string, current: any): boolean
	if seasonId == current.id then
		return true
	end
	local index = SeasonPass.parseSeasonIndex(seasonId)
	return index ~= nil and index > current.index
end

---------------------------------------------------------------------------
-- Belohnungen
---------------------------------------------------------------------------

local function trophyIdFor(reward: any, seasonId: string): string
	local base = reward.trophyId or "Season"
	if SeasonPass.trophyPerSeason and seasonId ~= "" then
		return `{base}_{seasonId}`
	end
	return base
end

local function positiveInt(value: any): number?
	if type(value) == "number" and value == value and value >= 1 and value % 1 == 0 and value < 1e12 then
		return value
	end
	return nil
end

--[[
	Eier statt Packs 09.12.2026: Ei einer Belohnung vom Typ "Pack". packId = Ei-Id oder alte Pack-ID
	(SmallPack/BigPack/MegaPack -> Eggs.fromLegacyPack mit profile.ageProgress: Fossil-Ei 5 / 6 / Spezial-Ei des
	höchsten offenen Zeitalters). nil = ungültig.
]]
local function rewardEgg(reward: any, profile: any): any?
	if type(reward.packId) ~= "string" then
		return nil
	end
	local egg = Eggs.get(reward.packId)
	if egg ~= nil then
		return egg
	end
	local progress = if type(profile) == "table" and type(profile.ageProgress) == "table" then profile.ageProgress else nil
	return Eggs.fromLegacyPack(reward.packId, progress)
end

--- Ersatz-Gutschrift einer Ei-Belohnung: Preis des Eis × Anzahl in seiner Währung. (nil, nil) = ungültig.
local function eggCredit(reward: any, profile: any): (number?, string?)
	local egg = rewardEgg(reward, profile)
	if egg == nil or type(egg.price) ~= "number" then
		return nil, nil
	end
	return egg.price * (positiveInt(reward.count) or 1), egg.currency
end

--- Text und Daten einer Belohnung für die UI. profile = Spielstand (für Ei-Belohnungen: Zeitalter).
local function describeReward(reward: any?, seasonId: string, profile: any?): { [string]: any }?
	if reward == nil then
		return nil
	end
	local currencyName = Economy.currency.displayName
	local t = reward.type
	local text = "?"
	local egg = if t == "Pack" then rewardEgg(reward, profile) else nil
	local creditAmount, creditCurrency = nil, nil
	if t == "Currency" then
		text = `{reward.amount or 0} {currencyName}`
	elseif t == "LuckPotion" then
		local minutes = math.floor(Luck.potion.durationSeconds / 60)
		text = `{reward.count or 1}× Glückstrank ({minutes} Min.)`
	elseif t == "Pack" then
		creditAmount, creditCurrency = eggCredit(reward, profile)
		local kindNames = Packs.texts.kindNames or {}
		text = Packs.fill(SeasonPass.eggRewardTemplate or "{count}× {kind}: {name}", {
			count = positiveInt(reward.count) or 1,
			kind = if egg then (kindNames[egg.kind] or "Ei") else "Ei",
			name = if egg then egg.displayName else tostring(reward.packId),
		})
	elseif t == "Trophy" then
		text = "Saison-Trophäe"
	elseif t == "InventorySlots" then
		text = `+{reward.slots or 0} Inventarplätze`
	end
	return {
		type = t,
		amount = reward.amount,
		count = reward.count,
		packId = reward.packId,
		slots = reward.slots,
		trophyId = if t == "Trophy" then trophyIdFor(reward, seasonId) else nil,
		-- Ei-Belohnung: Ei im jetzigen Fortschritt, Ersatz-Gutschrift (falls das Ei nicht geöffnet werden kann)
		eggId = if egg then egg.id else nil,
		eggName = if egg then egg.displayName else nil,
		eggKind = if egg then egg.kind else nil,
		age = if egg then egg.age else nil,
		currencyAmount = creditAmount,
		currencyId = creditCurrency,
		text = text,
	}
end

--[[
	Prüft VOR dem Markieren der Stufe, ob die Belohnung sicher vergeben werden kann.
	So kann zwischen claimSeasonTier und Vergeben nichts mehr scheitern.
]]
local function canGrant(profile: any, reward: any, seasonId: string): (boolean, string?)
	local t = reward.type
	if t == "Currency" then
		if type(reward.amount) ~= "number" or reward.amount < 0 or reward.amount % 1 ~= 0 then
			return false, "invalidReward"
		end
		return true, nil
	elseif t == "LuckPotion" then
		if positiveInt(reward.count) == nil then
			return false, "invalidReward"
		end
		local potionId = getPotionId()
		if profile.potions[potionId] == nil then
			local count = 0
			for _ in profile.potions do
				count += 1
			end
			if count >= Data.Config.MaxPotionTypes then
				return false, "limitReached"
			end
		end
		return true, nil
	elseif t == "Pack" then
		local amount, currency = eggCredit(reward, profile)
		if amount == nil or (currency ~= "Fossils" and currency ~= "Coins") then
			return false, "invalidReward"
		end
		return true, nil
	elseif t == "Trophy" then
		local trophyId = trophyIdFor(reward, seasonId)
		if #trophyId > Data.Config.MaxIdLength then
			return false, "invalidReward"
		end
		if profile.trophies[trophyId] == nil then
			local count = 0
			for _ in profile.trophies do
				count += 1
			end
			if count >= Data.Config.MaxTrophies then
				return false, "limitReached"
			end
		end
		return true, nil
	elseif t == "InventorySlots" then
		if positiveInt(reward.slots) == nil then
			return false, "invalidReward"
		end
		return true, nil
	end
	return false, "invalidReward"
end

--- Eier statt Packs 09.12.2026: Ersatz-Gutschrift einer Ei-Belohnung (Fossilien bzw. Münzen). Wartet nie.
local function grantEggCredit(player: Player, amount: number, currency: string?): boolean
	if amount <= 0 then
		return true
	end
	if currency == "Coins" then
		local _, err = Data.addCoins(player, amount, "seasonPass")
		return err == nil
	end
	local ok = Data.addCurrency(player, amount)
	return ok == true
end

--[[
	Vergibt eine Belohnung. Vorher canGrant prüfen. Wartet nie, AUSSER bei einer Ei-Belohnung mit
	packRewardMode "Egg" und creditOnly ~= true (DrawService.grantPack fragt evtl. Gamepässe ab).
	Rückgabe: (vergeben, Art "egg"/"credit"/nil).
]]
local function grantReward(player: Player, reward: any, seasonId: string, creditOnly: boolean?): (boolean, string?)
	local t = reward.type
	if t == "Currency" then
		if reward.amount == 0 then
			return true
		end
		local ok = Data.addCurrency(player, reward.amount)
		return ok == true
	elseif t == "LuckPotion" then
		-- In den Vorrat; der Spieler aktiviert ihn selbst (Monetization.UsePotion).
		local ok = Data.addPotionStock(player, getPotionId(), reward.count)
		return ok == true
	elseif t == "Pack" then
		local profile = Data.getProfile(player)
		local egg = rewardEgg(reward, profile)
		local amount, currency = eggCredit(reward, profile)
		if egg == nil or amount == nil then
			return false, nil
		end
		local count = positiveInt(reward.count) or 1
		if SeasonPass.packRewardMode == "Egg" and creditOnly ~= true and Data.getFreeSlots(player) >= count then
			-- STUDIO-TEST: Premium-Stufe 10 abholen: Fossil-Ei 5 des höchsten offenen Zeitalters öffnet sich
			-- (Draw.Result source "PackReward"); mit vollem Inventar kommt stattdessen der Ei-Preis als Fossilien.
			local drawService = getDrawService()
			if drawService and type(drawService.grantPack) == "function" then
				local callOk, ok, code = pcall(drawService.grantPack, player, egg.id, nil, count)
				if callOk and ok == true then
					return true, "egg"
				end
				warn(`[SeasonPass] Ei {egg.id} für {player.Name} nicht geöffnet ({tostring(if callOk then code else ok)}), Gutschrift.`)
			end
		end
		return grantEggCredit(player, amount :: number, currency), "credit"
	elseif t == "Trophy" then
		local _, err = Data.grantTrophy(player, trophyIdFor(reward, seasonId))
		return err == nil -- (false, nil) = schon vorhanden, gilt als vergeben
	elseif t == "InventorySlots" then
		local ok = Data.addInventorySlots(player, reward.slots)
		if ok ~= true then
			return false
		end
		-- Bonus merken, damit MonetizationService ihn beim Neuberechnen (Basis + Gamepass +
		-- Bonus) berücksichtigt. Nie zurückgenommen.
		Data.update(player, function(profile)
			if type(profile.extra) ~= "table" then
				return
			end
			local extra = profile.extra.SeasonPass
			if type(extra) ~= "table" then
				extra = {}
				profile.extra.SeasonPass = extra
			end
			local previous = if type(extra.bonusInventorySlots) == "number" then extra.bonusInventorySlots else 0
			extra.bonusInventorySlots = previous + reward.slots
		end)
		return true
	end
	return false
end

--[[
	Holt eine Stufe ab. Wartet nie (alles in einem unteilbaren Schritt), ausser beim Öffnen einer Ei-Belohnung
	(creditOnly ~= true, siehe grantReward; die Stufe ist dann schon markiert).
	Rückgabe: (true, "ok", reward, Art "egg"/"credit"/nil) oder (false, Fehlercode).
]]
local function claimTier(player: Player, track: string, tier: number, creditOnly: boolean?): (boolean, string, any?, string?)
	local profile = Data.getProfile(player)
	if profile == nil then
		return false, "notLoaded", nil
	end
	local pass = profile.seasonPass
	local seasonId = pass.seasonId
	if tier > SeasonPass.tierForXp(pass.xp) then
		return false, "notReached", nil
	end
	local reward = SeasonPass.getReward(track, tier)
	if reward == nil then
		return false, "noReward", nil
	end
	if track == "premium" and not pass.premium then
		return false, "notPremium", nil
	end
	local claimedList = if track == "premium" then pass.claimedPremium else pass.claimedFree
	if table.find(claimedList, tier) then
		return false, "alreadyClaimed", nil
	end
	local can, why = canGrant(profile, reward, seasonId)
	if not can then
		return false, why or "invalidReward", nil
	end

	local claimed, claimErr = Data.claimSeasonTier(player, track, tier)
	if not claimed then
		return false, claimErr or "claimFailed", nil
	end
	local granted, grantedAs = grantReward(player, reward, seasonId, creditOnly)
	if not granted then
		-- Sollte dank canGrant nie passieren. Stufe wieder freigeben, damit nichts verloren geht.
		Data.update(player, function(p)
			local list = if track == "premium" then p.seasonPass.claimedPremium else p.seasonPass.claimedFree
			local index = table.find(list, tier)
			if index then
				table.remove(list, index)
			end
		end)
		warn(`[SeasonPass] Belohnung {track}/{tier} für {player.Name} nicht vergeben, Stufe wieder freigegeben.`)
		return false, "grantFailed", nil
	end
	return true, "ok", reward, grantedAs
end

--- Alle erreichten, noch offenen Stufen abholen. Rückgabe: Liste { track, tier, reward, grantedAs }.
--- creditOnly = true: Ei-Belohnungen als Gutschrift (Saisonende, wartet nie).
local function claimAll(player: Player, creditOnly: boolean?): { { track: string, tier: number, reward: any, grantedAs: string? } }
	local results = {}
	local profile = Data.getProfile(player)
	if profile == nil then
		return results
	end
	local reached = SeasonPass.tierForXp(profile.seasonPass.xp)
	for _, track in { "free", "premium" } do
		if track == "premium" and not profile.seasonPass.premium then
			continue
		end
		for tier = 1, reached do
			if SeasonPass.getReward(track, tier) ~= nil then
				local ok, _, reward, grantedAs = claimTier(player, track, tier, creditOnly)
				if ok then
					table.insert(results, { track = track, tier = tier, reward = reward, grantedAs = grantedAs })
				end
			end
		end
	end
	return results
end

---------------------------------------------------------------------------
-- Saisonwechsel
---------------------------------------------------------------------------

--- Schliesst die alte Saison ab: erreichte, offene Belohnungen gutschreiben, Verlauf merken.
local function closeSeason(player: Player, profile: any)
	local old = profile.seasonPass
	local oldSeasonId = old.seasonId
	local reachedTier = SeasonPass.tierForXp(old.xp)
	local wasPremium = old.premium
	local oldXp = old.xp

	local autoClaimed = 0
	if SeasonPass.autoClaimOnSeasonEnd then
		-- Eier statt Packs 09.12.2026: Ei-Belohnungen hier als Gutschrift (wartet nie, keine Enthüllung beim Beitritt)
		autoClaimed = #claimAll(player, true)
	end

	Data.update(player, function(p)
		if type(p.extra) ~= "table" then
			return
		end
		local extra = p.extra.SeasonPass
		if type(extra) ~= "table" then
			extra = {}
			p.extra.SeasonPass = extra
		end
		local history = if type(extra.history) == "table" then extra.history else {}
		table.insert(history, {
			seasonId = oldSeasonId,
			xp = oldXp,
			tier = reachedTier,
			premium = wasPremium,
			autoClaimed = autoClaimed,
			closedAt = os.time(),
		})
		while #history > HISTORY_MAX do
			table.remove(history, 1)
		end
		extra.history = history
	end)
end

--- Premium als Gamepass: Besitz in den Spielstand der laufenden Saison übertragen.
local function syncGamepassPremium(player: Player)
	if not isGamepassMode() then
		return
	end
	local profile = Data.getProfile(player)
	if profile == nil or profile.seasonPass.premium then
		return
	end
	local monetization = getMonetizationService()
	if monetization and monetization.ownsPass(player, PREMIUM_KEY) then
		Data.setSeasonPremium(player, true)
	end
end

--[[
	Stellt den Pass des Spielers auf die laufende Saison. Bei einer neuen Saison wird die alte
	abgeschlossen (offene Belohnungen gutgeschrieben) und der Fortschritt zurückgesetzt.
	Wartet nie. Rückgabe: true, wenn gewechselt wurde.
]]
function SeasonPassService.ensureSeason(player: Player): boolean
	if not isPlayer(player) then
		return false
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return false
	end
	local current = SeasonPassService.getCurrentSeason()
	local seasonId = profile.seasonPass.seasonId
	if isCurrentOrNewer(seasonId, current) then
		syncGamepassPremium(player)
		return false
	end
	if seasonId ~= "" then
		closeSeason(player, profile)
	end
	local _, err = Data.startSeason(player, current.id)
	if err then
		warn(`[SeasonPass] startSeason({current.id}) für {player.Name}: {tostring(err)}`)
		return false
	end
	syncGamepassPremium(player)
	return true
end

function SeasonPassService.isPremium(player: Player): boolean
	if not isPlayer(player) then
		return false
	end
	local profile = Data.getProfile(player)
	if profile ~= nil and profile.seasonPass.premium then
		if isCurrentOrNewer(profile.seasonPass.seasonId, SeasonPassService.getCurrentSeason()) then
			return true
		end
	end
	if isGamepassMode() then
		local monetization = getMonetizationService()
		return monetization ~= nil and monetization.ownsPass(player, PREMIUM_KEY) == true
	end
	return false
end

--[[
	NUR aus ProcessReceipt (über Data.processReceipt) aufrufen. Wartet nie.
	Rückgabe: (vergeben, ersatzweiseWährung). Hat der Spieler Premium in dieser Saison schon
	(zwei Kauf-Fenster gleichzeitig), bekommt er Monetization.duplicatePremiumCompensation
	Fossilien, denn die Robux sind schon bezahlt.
]]
function SeasonPassService.grantPremiumFromPurchase(player: Player): (boolean, boolean)
	if not Data.isLoaded(player) then
		return false, false
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	if profile == nil then
		return false, false
	end
	if profile.seasonPass.premium then
		local amount = math.floor(Monetization.duplicatePremiumCompensation or 0)
		warn(`[SeasonPass] {player.Name} kaufte Premium doppelt in {profile.seasonPass.seasonId}: Ersatz {amount}.`)
		if amount <= 0 then
			return true, true
		end
		local ok = Data.addCurrency(player, amount)
		return ok == true, true
	end
	local ok = Data.setSeasonPremium(player, true)
	return ok == true, false
end

---------------------------------------------------------------------------
-- Pass-XP
---------------------------------------------------------------------------

--- Pass-XP gutschreiben (Kampf nach Sieg, über MonetizationService.addSeasonXp). Wartet nie.
function SeasonPassService.addXp(player: Player, amount: number): (boolean, string?)
	if not isPlayer(player) then
		return false, "invalidArgument"
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 1 or amount == math.huge then
		return false, "invalidAmount"
	end
	local xpAmount = math.min(math.floor(amount), MAX_XP_PER_CALL)
	if not Data.isLoaded(player) then
		return false, "notLoaded"
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	if profile == nil then
		return false, "notLoaded"
	end
	local previousTier = SeasonPass.tierForXp(profile.seasonPass.xp)
	local ok, err = Data.addSeasonXp(player, xpAmount)
	if not ok then
		return false, err
	end
	profile = Data.getProfile(player)
	if profile and remotes.XpGained then
		local tier = SeasonPass.tierForXp(profile.seasonPass.xp)
		remotes.XpGained:FireClient(player, {
			amount = xpAmount,
			xp = profile.seasonPass.xp,
			tier = tier,
			previousTier = previousTier,
		})
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Zustand für die UI
---------------------------------------------------------------------------

local function countClaimable(profile: any, track: string, reached: number): number
	if track == "premium" and not profile.seasonPass.premium then
		return 0
	end
	local claimedList = if track == "premium" then profile.seasonPass.claimedPremium else profile.seasonPass.claimedFree
	local n = 0
	for tier = 1, reached do
		if SeasonPass.getReward(track, tier) ~= nil and not table.find(claimedList, tier) then
			n += 1
		end
	end
	return n
end

local function buildState(player: Player): { [string]: any }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	local current = SeasonPassService.getCurrentSeason()
	local pass = profile.seasonPass
	local seasonId = if pass.seasonId ~= "" then pass.seasonId else current.id
	local seasonIndex = SeasonPass.parseSeasonIndex(seasonId) or current.index
	local season = SeasonPass.getSeasonByIndex(seasonIndex)

	local tier = SeasonPass.tierForXp(pass.xp)
	local xpIntoTier = 0
	local xpForNextTier = 0
	if tier < SeasonPass.tierCount then
		xpIntoTier = pass.xp - SeasonPass.totalXpForTier(tier)
		xpForNextTier = SeasonPass.xpForTier(tier + 1)
	end

	local tiers = {}
	for t = 1, SeasonPass.tierCount do
		table.insert(tiers, {
			tier = t,
			totalXp = SeasonPass.totalXpForTier(t),
			free = describeReward(SeasonPass.getReward("free", t), seasonId, profile),
			premium = describeReward(SeasonPass.getReward("premium", t), seasonId, profile),
		})
	end

	local premiumProduct = Monetization.productByKey[PREMIUM_KEY] or Monetization.gamepassByKey[PREMIUM_KEY]
	local studioSimulation = RunService:IsStudio()
		and Monetization.studioTest.enabled == true
		and Monetization.studioTest.simulatePurchases == true

	return {
		season = {
			id = season.id,
			index = season.index,
			displayName = season.displayName,
			startsAt = season.startsAt,
			endsAt = season.endsAt,
		},
		serverTime = os.time(),
		xp = pass.xp,
		tier = tier,
		tierCount = SeasonPass.tierCount,
		xpIntoTier = xpIntoTier,
		xpForNextTier = xpForNextTier,
		premium = SeasonPassService.isPremium(player),
		premiumOffer = if premiumProduct
			then {
				key = PREMIUM_KEY,
				priceRobux = premiumProduct.priceRobux,
				displayName = premiumProduct.displayName,
				available = premiumProduct.id ~= 0 or studioSimulation,
			}
			else nil,
		claimedFree = table.clone(pass.claimedFree),
		claimedPremium = table.clone(pass.claimedPremium),
		claimable = {
			free = countClaimable(profile, "free", tier),
			premium = countClaimable(profile, "premium", tier),
		},
		tiers = tiers,
		xpPerWin = SeasonPass.xpPerWin,
	}
end

local pushScheduled: { [Player]: boolean } = {}

local function pushState(player: Player)
	if pushScheduled[player] then
		return
	end
	pushScheduled[player] = true
	task.delay(0.25, function()
		pushScheduled[player] = nil
		if player.Parent == nil then
			return
		end
		local ok, state = pcall(buildState, player)
		if ok and state then
			remotes.State:FireClient(player, state)
		elseif not ok then
			warn(`[SeasonPass] Zustand für {player.Name} fehlgeschlagen: {tostring(state)}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Remote-Handler
---------------------------------------------------------------------------

local MESSAGES: { [string]: string } = {
	ok = "Belohnung abgeholt!",
	notLoaded = "Dein Spielstand wird noch geladen.",
	notReached = "Diese Stufe hast du noch nicht erreicht.",
	noReward = "Auf dieser Stufe gibt es nichts abzuholen.",
	notPremium = "Dafür brauchst du die Premium-Spur.",
	alreadyClaimed = "Diese Belohnung hast du schon abgeholt.",
	limitReached = "Das geht gerade nicht (Grenze erreicht).",
	invalidReward = "Diese Belohnung ist falsch eingestellt.",
	grantFailed = "Die Belohnung konnte nicht vergeben werden. Bitte versuche es später nochmals.",
	invalidArgument = "Ungültige Anfrage.",
	rateLimited = "Bitte warte einen Moment.",
	internalError = "Etwas ist schiefgelaufen. Bitte versuche es nochmals.",
}

local function reply(ok: boolean, code: string, extra: { [string]: any }?): { [string]: any }
	local result: { [string]: any } = { ok = ok, code = code, message = MESSAGES[code] or MESSAGES.internalError }
	if extra then
		for k, v in extra do
			result[k] = v
		end
	end
	return result
end

local function onGetState(player: Player): { [string]: any }
	if not Net.rateLimit(player, "SeasonPass.GetState", 2) then
		return reply(false, "rateLimited")
	end
	if not Data.isLoaded(player) then
		return reply(false, "notLoaded")
	end
	SeasonPassService.ensureSeason(player)
	return reply(true, "ok", { state = buildState(player) })
end

local function onClaimTier(player: Player, track: any, tier: any): { [string]: any }
	if not Net.rateLimit(player, "SeasonPass.ClaimTier", 5) then
		return reply(false, "rateLimited")
	end
	if track ~= "free" and track ~= "premium" then
		return reply(false, "invalidArgument")
	end
	if type(tier) ~= "number" or tier ~= tier or tier % 1 ~= 0 or tier < 1 or tier > SeasonPass.tierCount then
		return reply(false, "invalidArgument")
	end
	if not Data.isLoaded(player) then
		return reply(false, "notLoaded")
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	local seasonId = if profile then profile.seasonPass.seasonId else ""
	local ok, code, reward, grantedAs = claimTier(player, track, tier)
	pushState(player)
	return reply(ok, code, {
		track = track,
		tier = tier,
		reward = describeReward(reward, seasonId, Data.getProfile(player)),
		-- Eier statt Packs 09.12.2026: "egg" = Ei geöffnet (Draw.Result folgt), "credit" = Gutschrift
		grantedAs = grantedAs,
	})
end

local function onClaimAll(player: Player): { [string]: any }
	if not Net.rateLimit(player, "SeasonPass.ClaimAll", 1) then
		return reply(false, "rateLimited")
	end
	if not Data.isLoaded(player) then
		return reply(false, "notLoaded")
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	local seasonId = if profile then profile.seasonPass.seasonId else ""
	local claimed = claimAll(player)
	local list = {}
	local current = Data.getProfile(player)
	for _, entry in claimed do
		table.insert(list, {
			track = entry.track,
			tier = entry.tier,
			reward = describeReward(entry.reward, seasonId, current),
			grantedAs = entry.grantedAs,
		})
	end
	pushState(player)
	if #list == 0 then
		return reply(false, "noReward", { claimed = list })
	end
	return reply(true, "ok", { claimed = list })
end

local function safeHandler(name: string, handler: (Player, ...any) -> { [string]: any })
	return function(player: Player, ...: any)
		local ok, result = pcall(handler, player, ...)
		if ok then
			return result
		end
		warn(`[SeasonPass] {name} für {player.Name}: {tostring(result)}`)
		return reply(false, "internalError")
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

local function onProfileLoaded(player: Player)
	local ok, err = pcall(SeasonPassService.ensureSeason, player)
	if not ok then
		warn(`[SeasonPass] ensureSeason für {player.Name}: {tostring(err)}`)
	end
	pushState(player)
end

function SeasonPassService:Init()
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.ClaimTier = Net.func(SYSTEM, "ClaimTier")
	remotes.ClaimAll = Net.func(SYSTEM, "ClaimAll")
	remotes.State = Net.event(SYSTEM, "State")
	remotes.XpGained = Net.event(SYSTEM, "XpGained")

	remotes.GetState.OnServerInvoke = safeHandler("GetState", onGetState)
	remotes.ClaimTier.OnServerInvoke = safeHandler("ClaimTier", onClaimTier)
	remotes.ClaimAll.OnServerInvoke = safeHandler("ClaimAll", onClaimAll)
end

function SeasonPassService:Start()
	Data.ProfileLoaded:Connect(onProfileLoaded)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		if what == "seasonPass" then
			pushState(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pushScheduled[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			onProfileLoaded(player)
		end
	end

	-- Premium als Gamepass: nach Kauf im Spiel oder Besitz-Abfrage übernehmen.
	local monetization = getMonetizationService()
	if monetization then
		monetization.PassChanged:Connect(function(player: Player, key: string)
			if key == PREMIUM_KEY then
				pcall(syncGamepassPremium, player)
				pushState(player)
			end
		end)
	end

	-- Saisonwechsel während der Server läuft.
	local lastSeasonId = SeasonPassService.getCurrentSeason().id
	print(`[SeasonPass] Laufende Saison: {lastSeasonId}`)
	task.spawn(function()
		while true do
			task.wait(ROLLOVER_CHECK_SECONDS)
			local current = SeasonPassService.getCurrentSeason()
			if current.id ~= lastSeasonId then
				print(`[SeasonPass] Saisonwechsel {lastSeasonId} -> {current.id}`)
				lastSeasonId = current.id
			end
			for _, player in Players:GetPlayers() do
				if Data.isLoaded(player) then
					local ok, changed = pcall(SeasonPassService.ensureSeason, player)
					if ok and changed then
						pushState(player)
					end
				end
			end
		end
	end)
end

return SeasonPassService
