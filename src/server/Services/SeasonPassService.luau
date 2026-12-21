--!strict
--[[
	SeasonPassService (Agent 20; Umbau 16.12.2026, Wunsch des Nutzers) – Saison-Pass mit Gratis- und Premium-Spur.

	Werte: Config/SeasonPass.luau (50 Stufen, Monatssaison, XP, Belohnungstabelle `rewards`).
	Spielstand: profile.seasonPass (seasonId, xp, premium, claimedFree, claimedPremium) über die Data-API;
	dazu profile.extra.SeasonPass = { bonusInventorySlots, history, pendingEggs }.

	Umbau 16.12.2026:
	- Saison = Kalendermonat (UTC), Config.SeasonPass.getSeason.
	- Premium gilt für die laufende Saison. Quellen (premiumSource):
	    "purchase" Dev-Product "SeasonPassPremium" (profile.seasonPass.premium, wird beim Saisonwechsel zurückgesetzt)
	    "vip"      Gamepass "VipLounge" (Config.SeasonPass.vip.passKey): Premium in JEDER Saison
	    "session"  Spielzeit-Belohnung: Sitzungs-Pass "SeasonPassPremium" (MonetizationService.grantSessionPass, nur
	               Arbeitsspeicher). Abgeholtes bleibt, offene Premium-Stufen sind nach der Sitzung wieder gesperrt.
	- VIP: zusätzlich +vip.xpBonus Pass-XP aus Kämpfen (+25 %).
	- Pass-Eier (Typ "PassEgg"): DrawService.grantPassEgg(player, kind) öffnet das echte, höchste offene Ei der Art
	  (Vertrag der Hybrid-Ei-Sitzung). Fehlt die Funktion noch: Ersatz über DrawService.grantPack (Knochen-/Spezial-
	  Ei) bzw. getBestEggId (Münz-/Premium-Ei); Hybrid wartet ("eggNotReady", Stufe bleibt abholbar).
	  Inventar voll: nichts vergeben, Stufe bleibt abholbar.
	- Robux-Skip: Dev-Product "SeasonPassSkip" -> grantTierSkip (genau eine Stufe weiter).

	Öffentliche Funktionen (für andere Dienste):
	    SeasonPassService.addXp(player, amount): (boolean, string?)      -- über MonetizationService.addSeasonXp
	    SeasonPassService.ensureSeason(player): boolean                  -- Saisonwechsel nachholen (wartet nicht)
	    SeasonPassService.isPremium(player): boolean                     -- Kauf, VIP oder Sitzung
	    SeasonPassService.hasLastingPremium(player): boolean             -- Kauf oder VIP (ohne Sitzung)
	    SeasonPassService.getPremiumSource(player): string?              -- "purchase" | "vip" | "session" | nil
	    SeasonPassService.grantPremiumFromPurchase(player): (boolean, boolean)  -- NUR aus ProcessReceipt
	    SeasonPassService.canSkip(player): boolean                       -- noch nicht auf der letzten Stufe
	    SeasonPassService.grantTierSkip(player): (boolean, boolean)      -- NUR aus ProcessReceipt; (ok, ausgeglichen)
	    SeasonPassService.getCurrentSeason(): SeasonInfo

	Remotes (Net, System "SeasonPass"): GetState, ClaimTier(track, tier), ClaimAll (Funktionen), State, XpGained.

	Sicherheit:
	- Belohnungen nie doppelt: Data.claimSeasonTier markiert die Stufe, erst danach wird vergeben. Scheitert das
	  Vergeben, wird die Stufe wieder freigegeben. Was vorher prüfbar ist (Platz, Trank-Grenze), wird vorher geprüft.
	- Der Client schickt nur "Stufe X der Spur Y abholen"; erreicht, Premium und Belohnung prüft der Server.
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
local Eggs = require(ConfigFolder:WaitForChild("Eggs")) :: any
local Packs = require(ConfigFolder:WaitForChild("Packs")) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck")) :: any
local Dragons = require(ConfigFolder:WaitForChild("Dragons")) :: any -- 21.12.2026: Belohnungen in der Währung am Ort des Spielers
local Net = require(Shared:WaitForChild("Net")) :: any
local Data = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data")) :: any

local SYSTEM = "SeasonPass"
local PREMIUM_KEY = SeasonPass.premiumKey or "SeasonPassPremium"
local SKIP_KEY = (SeasonPass.skip and SeasonPass.skip.productKey) or "SeasonPassSkip"
local VIP_KEY = (SeasonPass.vip and SeasonPass.vip.passKey) or "VipLounge"
local ROLLOVER_CHECK_SECONDS = 15
local HISTORY_MAX = 20
local MAX_XP_PER_CALL = 100000
local EGG_KINDS = { Coin = true, Fossil = true, Special = true, Hybrid = true, Premium = true }

local SeasonPassService = {}

local remotes: { [string]: any } = {}

--- Dienst verzögert laden (gegenseitige Abhängigkeiten). nil, wenn er fehlt.
local function getService(name: string): any?
	local module = script.Parent:FindFirstChild(name)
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

local function getPotionId(): string
	local fromLuck = Luck.potion and Luck.potion.id
	if type(fromLuck) == "string" and #fromLuck > 0 then
		return fromLuck
	end
	return Monetization.luckPotionId
end

local function positiveInt(value: any): number?
	if type(value) == "number" and value == value and value >= 1 and value % 1 == 0 and value < 1e12 then
		return value
	end
	return nil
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
-- Premium (16.12.2026: Kauf, VIP, Sitzung)
---------------------------------------------------------------------------

--- VIP-Gamepass (Premium in jeder Saison). Wartet nie.
local function isVip(player: Player): boolean
	local monetization = getService("MonetizationService")
	if monetization == nil then
		return false
	end
	if type(monetization.hasPassEffect) == "function" then
		local ok, result = pcall(monetization.hasPassEffect, player, VIP_KEY)
		return ok and result == true
	end
	local ok, result = pcall(monetization.ownsPass, player, VIP_KEY)
	return ok and result == true
end

--- Gekauftes Premium der laufenden Saison (Spielstand).
local function hasPurchasedPremium(player: Player): boolean
	local profile = Data.getProfile(player)
	if profile == nil or not profile.seasonPass.premium then
		return false
	end
	return isCurrentOrNewer(profile.seasonPass.seasonId, SeasonPassService.getCurrentSeason())
end

--- Premium aus der Spielzeit-Belohnung (Sitzungs-Pass "SeasonPassPremium"), nur bis Sitzungsende.
local function hasSessionPremium(player: Player): boolean
	local monetization = getService("MonetizationService")
	if monetization == nil or type(monetization.getSessionPass) ~= "function" then
		return false
	end
	local ok, key = pcall(monetization.getSessionPass, player)
	return ok and key == PREMIUM_KEY
end

function SeasonPassService.getPremiumSource(player: Player): string?
	if not isPlayer(player) then
		return nil
	end
	if isVip(player) then
		return "vip"
	end
	if hasPurchasedPremium(player) then
		return "purchase"
	end
	if hasSessionPremium(player) then
		return "session"
	end
	return nil
end

function SeasonPassService.isPremium(player: Player): boolean
	return SeasonPassService.getPremiumSource(player) ~= nil
end

--- Kauf oder VIP (ohne Sitzungs-Premium): dann ist ein weiterer Kauf in dieser Saison sinnlos.
function SeasonPassService.hasLastingPremium(player: Player): boolean
	if not isPlayer(player) then
		return false
	end
	return isVip(player) or hasPurchasedPremium(player)
end

---------------------------------------------------------------------------
-- Pass-Eier (Vertrag mit der Hybrid-Ei-Sitzung, verzögert und mit Ersatz)
---------------------------------------------------------------------------

--- Ersatz-Ei-Id, solange DrawService.grantPassEgg fehlt. nil = kein Ersatz (Hybrid).
local function fallbackEggId(player: Player, kind: string, drawService: any): string?
	if kind == "Hybrid" then
		return nil
	end
	local profile = Data.getProfile(player)
	local progress = if type(profile) == "table" and type(profile.ageProgress) == "table" then profile.ageProgress else nil
	if kind == "Fossil" or kind == "Special" then
		local ok, egg = pcall(Eggs.fromLegacyPack, if kind == "Fossil" then "BigPack" else "MegaPack", progress)
		return if ok and type(egg) == "table" then egg.id else nil
	end
	if type(drawService.getBestEggId) == "function" then
		local ok, eggId = pcall(drawService.getBestEggId, player)
		if ok and type(eggId) == "string" then
			return eggId
		end
	end
	return nil
end

--- Kann ein Pass-Ei dieser Art gerade vergeben werden (Funktion oder Ersatz vorhanden)? Wartet nie.
local function canOpenPassEgg(kind: string): boolean
	local drawService = getService("DrawService")
	if drawService == nil then
		return false
	end
	if type(drawService.grantPassEgg) == "function" then
		return true
	end
	return kind ~= "Hybrid" and type(drawService.grantPack) == "function"
end

--- Öffnet EIN Pass-Ei (echte Enthüllung). Darf warten. Rückgabe: (ok, code).
local function openPassEgg(player: Player, kind: string): (boolean, string?)
	local drawService = getService("DrawService")
	if drawService == nil then
		return false, "notReady"
	end
	if type(drawService.grantPassEgg) == "function" then
		local callOk, ok, code = pcall(drawService.grantPassEgg, player, kind)
		if not callOk then
			warn(`[SeasonPass] grantPassEgg({kind}) für {player.Name}: {tostring(ok)}`)
			return false, "failed"
		end
		return ok == true, if ok == true then nil else (if type(code) == "string" then code else "failed")
	end
	-- Ersatz bis zum Vertrag (16.12.2026)
	local eggId = fallbackEggId(player, kind, drawService)
	if eggId == nil or type(drawService.grantPack) ~= "function" then
		return false, "notReady"
	end
	local callOk, ok, code = pcall(drawService.grantPack, player, eggId, nil, 1)
	if not callOk then
		warn(`[SeasonPass] grantPack({eggId}) für {player.Name}: {tostring(ok)}`)
		return false, "failed"
	end
	return ok == true, if ok == true then nil else (if type(code) == "string" then code else "failed")
end

--- Vorschau eines Pass-Eis: { eggId?, displayName, shell? }. Wartet nie (Vertrag), sonst Ersatz aus der Config.
local function passEggPreview(player: Player, kind: string): { [string]: any }
	local look = SeasonPass.eggKinds[kind] or { name = "Egg", icon = "egg" }
	local result: { [string]: any } = { displayName = look.name, icon = look.icon, kind = kind }
	local drawService = getService("DrawService")
	if drawService and type(drawService.getPassEggPreview) == "function" then
		local ok, preview = pcall(drawService.getPassEggPreview, player, kind)
		if ok and type(preview) == "table" then
			if type(preview.displayName) == "string" then
				result.displayName = preview.displayName
			end
			result.eggId = if type(preview.eggId) == "string" then preview.eggId else nil
			result.shell = if type(preview.shell) == "string" then preview.shell else nil
		end
	end
	return result
end

--- Ei-Guthaben (Saisonende): { [kind]: count } in profile.extra.SeasonPass.pendingEggs.
local function addPendingEggs(player: Player, kind: string, count: number)
	Data.update(player, function(profile)
		if type(profile.extra) ~= "table" then
			return
		end
		local extra = profile.extra.SeasonPass
		if type(extra) ~= "table" then
			extra = {}
			profile.extra.SeasonPass = extra
		end
		local pending = if type(extra.pendingEggs) == "table" then extra.pendingEggs else {}
		pending[kind] = math.min((tonumber(pending[kind]) or 0) + count, 500)
		extra.pendingEggs = pending
	end)
end

local function getPendingEggs(profile: any): { [string]: number }
	local extra = if type(profile) == "table" and type(profile.extra) == "table" then profile.extra.SeasonPass else nil
	local pending = if type(extra) == "table" and type(extra.pendingEggs) == "table" then extra.pendingEggs else {}
	local result: { [string]: number } = {}
	for kind, count in pending do
		if EGG_KINDS[kind] and type(count) == "number" and count >= 1 then
			result[kind] = math.floor(count)
		end
	end
	return result
end

--- Ändert das Ei-Guthaben einer Art um delta (nie unter 0). Wartet nie.
local function changePendingEgg(player: Player, kind: string, delta: number)
	Data.update(player, function(profile)
		local extra = if type(profile.extra) == "table" then profile.extra.SeasonPass else nil
		if type(extra) ~= "table" or type(extra.pendingEggs) ~= "table" then
			return
		end
		local value = math.max((tonumber(extra.pendingEggs[kind]) or 0) + delta, 0)
		extra.pendingEggs[kind] = if value > 0 then value else nil
	end)
end

--- Öffnet Ei-Guthaben aus alten Saisons, soweit Platz ist. Darf warten. Rückgabe: Liste { eggKind }.
local function redeemPendingEggs(player: Player): { string }
	local opened: { string } = {}
	for kind, count in getPendingEggs(Data.getProfile(player)) do
		for _ = 1, count do
			if Data.getFreeSlots(player) < 1 or not canOpenPassEgg(kind) then
				break
			end
			-- zuerst abziehen (nie doppelt), bei Fehler zurückgeben
			changePendingEgg(player, kind, -1)
			local ok = openPassEgg(player, kind)
			if not ok then
				changePendingEgg(player, kind, 1)
				break
			end
			table.insert(opened, kind)
		end
	end
	return opened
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

--- Alte Ei-Belohnung (Typ "Pack").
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

local function eggCredit(reward: any, profile: any): (number?, string?)
	local egg = rewardEgg(reward, profile)
	if egg == nil or type(egg.price) ~= "number" then
		return nil, nil
	end
	return egg.price * (positiveInt(reward.count) or 1), egg.currency
end

local function potionMultiplier(potionId: string): number
	for _, tierDef in (if type(Luck.potionTiers) == "table" then Luck.potionTiers else {}) do
		if type(tierDef) == "table" and tierDef.id == potionId and type(tierDef.multiplier) == "number" then
			return tierDef.multiplier
		end
	end
	return if type(Luck.potion.multiplier) == "number" then Luck.potion.multiplier else 2
end

--- Text und Daten einer Belohnung für die UI. previews = Cache je Ei-Art (eine Abfrage pro Zustand).
local function describeReward(
	reward: any?,
	seasonId: string,
	profile: any?,
	player: Player?,
	previews: { [string]: any }?
): { [string]: any }?
	if reward == nil then
		return nil
	end
	local currencyName = Economy.currency.displayName
	local t = reward.type
	local text = "?"
	local result: { [string]: any } = { type = t }
	if t == "Currency" then
		-- 21.12.2026: in der Drachenwelt Crystals, gleiche Menge wie beim Abholen (grantReward)
		result.amount = Dragons.scaled(player, tonumber(reward.amount) or 0, "Fossils")
		text = `{result.amount} {Dragons.fossilName(player, currencyName)}`
	elseif t == "LuckPotion" then
		local minutes = math.floor(Luck.potion.durationSeconds / 60)
		text = `{reward.count or 1}× luck potion ×{potionMultiplier(getPotionId())} ({minutes} min)`
		result.count = reward.count
		result.multiplier = potionMultiplier(getPotionId())
	elseif t == "PotionTime" then
		local minutes = math.floor((tonumber(reward.seconds) or 0) / 60)
		local multiplier = potionMultiplier(reward.potionId)
		text = `Luck potion ×{multiplier} ({minutes} min, active right away)`
		result.potionId = reward.potionId
		result.seconds = reward.seconds
		result.multiplier = multiplier
	elseif t == "PassEgg" then
		local kind = reward.eggKind
		local preview: any = nil
		if previews ~= nil and previews[kind] ~= nil then
			preview = previews[kind]
		elseif player ~= nil then
			preview = passEggPreview(player, kind)
			if previews ~= nil then
				previews[kind] = preview
			end
		else
			local look = SeasonPass.eggKinds[kind] or { name = "Egg", icon = "egg" }
			preview = { displayName = look.name, icon = look.icon }
		end
		local count = positiveInt(reward.count) or 1
		text = `{count}× {preview.displayName}`
		result.eggKind = kind
		result.count = count
		result.eggId = preview.eggId
		result.eggName = preview.displayName
		result.shell = preview.shell
		result.icon = preview.icon
	elseif t == "Pack" then
		local egg = rewardEgg(reward, profile)
		local kindNames = Packs.texts.kindNames or {}
		text = Packs.fill(SeasonPass.eggRewardTemplate or "{count}× {kind}: {name}", {
			count = positiveInt(reward.count) or 1,
			kind = if egg then (kindNames[egg.kind] or "Egg") else "Egg",
			name = if egg then egg.displayName else tostring(reward.packId),
		})
		result.count = reward.count
		result.eggId = if egg then egg.id else nil
		result.eggName = if egg then egg.displayName else nil
	elseif t == "Trophy" then
		text = "Season trophy"
		result.trophyId = trophyIdFor(reward, seasonId)
	elseif t == "InventorySlots" then
		text = `+{reward.slots or 0} inventory slots`
		result.slots = reward.slots
	end
	result.text = text
	return result
end

local function potionSlotFree(profile: any, potionId: string): boolean
	if profile.potions[potionId] ~= nil then
		return true
	end
	local count = 0
	for _ in profile.potions do
		count += 1
	end
	return count < Data.Config.MaxPotionTypes
end

--[[
	Prüft VOR dem Markieren der Stufe, ob die Belohnung vergeben werden kann.
	creditOnly = true (Saisonende): Eier kommen ins Ei-Guthaben, kein Platz nötig.
]]
local function canGrant(player: Player, profile: any, reward: any, seasonId: string, creditOnly: boolean?): (boolean, string?)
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
		if not potionSlotFree(profile, getPotionId()) then
			return false, "limitReached"
		end
		return true, nil
	elseif t == "PotionTime" then
		if type(reward.potionId) ~= "string" or positiveInt(reward.seconds) == nil then
			return false, "invalidReward"
		end
		if not potionSlotFree(profile, reward.potionId) then
			return false, "limitReached"
		end
		return true, nil
	elseif t == "PassEgg" then
		local count = positiveInt(reward.count)
		if not EGG_KINDS[reward.eggKind] or count == nil or count > (SeasonPass.maxEggsPerTier or 5) then
			return false, "invalidReward"
		end
		if creditOnly then
			return true, nil
		end
		if not canOpenPassEgg(reward.eggKind) then
			return false, "eggNotReady"
		end
		if Data.getFreeSlots(player) < count then
			return false, "inventoryFull"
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

local function grantEggCredit(player: Player, amount: number, currency: string?): boolean
	if amount <= 0 then
		return true
	end
	if currency == "Coins" then
		local _, err = Data.addCoins(player, Dragons.scaled(player, amount, "Coins"), "seasonPass")
		return err == nil
	end
	local ok = Data.addCurrency(player, Dragons.scaled(player, amount, "Fossils"))
	return ok == true
end

--[[
	Vergibt eine Belohnung. Vorher canGrant prüfen. Wartet nur beim Öffnen von Eiern (PassEgg, altes "Pack").
	Rückgabe: (vergeben, Art "egg"/"credit"/"pending"/nil, Anzahl geöffneter Eier).
]]
local function grantReward(player: Player, reward: any, seasonId: string, creditOnly: boolean?): (boolean, string?, number?)
	local t = reward.type
	if t == "Currency" then
		if reward.amount == 0 then
			return true
		end
		local ok = Data.addCurrency(player, Dragons.scaled(player, reward.amount, "Fossils"))
		return ok == true
	elseif t == "LuckPotion" then
		-- In den Vorrat; der Spieler aktiviert ihn selbst (Monetization.UsePotion).
		local ok = Data.addPotionStock(player, getPotionId(), reward.count)
		return ok == true
	elseif t == "PotionTime" then
		local expiresAt = Data.addPotionTime(player, reward.potionId, reward.seconds)
		return type(expiresAt) == "number"
	elseif t == "PassEgg" then
		local count = positiveInt(reward.count) or 1
		if creditOnly then
			addPendingEggs(player, reward.eggKind, count)
			return true, "pending", 0
		end
		-- STUDIO-TEST: Stufe 1 (Münz-Ei) abholen: echtes Ei öffnet sich mit Enthüllung (Draw.Result).
		local opened = 0
		for _ = 1, count do
			local ok, code = openPassEgg(player, reward.eggKind)
			if not ok then
				if opened == 0 then
					warn(`[SeasonPass] Pass-Ei {reward.eggKind} für {player.Name} nicht geöffnet ({tostring(code)}).`)
					return false, code
				end
				break
			end
			opened += 1
		end
		if opened < count then
			-- Rest nicht verlieren: als Ei-Guthaben (öffnet sich mit "Alle abholen")
			addPendingEggs(player, reward.eggKind, count - opened)
		end
		return true, "egg", opened
	elseif t == "Pack" then
		local profile = Data.getProfile(player)
		local egg = rewardEgg(reward, profile)
		local amount, currency = eggCredit(reward, profile)
		if egg == nil or amount == nil then
			return false
		end
		local count = positiveInt(reward.count) or 1
		if SeasonPass.packRewardMode == "Egg" and creditOnly ~= true and Data.getFreeSlots(player) >= count then
			local drawService = getService("DrawService")
			if drawService and type(drawService.grantPack) == "function" then
				local callOk, ok = pcall(drawService.grantPack, player, egg.id, nil, count)
				if callOk and ok == true then
					return true, "egg", count
				end
			end
		end
		return grantEggCredit(player, amount :: number, currency), "credit"
	elseif t == "Trophy" then
		local _, err = Data.grantTrophy(player, trophyIdFor(reward, seasonId))
		return err == nil
	elseif t == "InventorySlots" then
		local ok = Data.addInventorySlots(player, reward.slots)
		if ok ~= true then
			return false
		end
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
	Holt eine Stufe ab. Wartet nur beim Öffnen von Eiern (die Stufe ist dann schon markiert; scheitert das erste Ei,
	wird sie wieder freigegeben). Rückgabe: (true, "ok", reward, Art) oder (false, Fehlercode).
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
	local premiumOk = track == "premium" and SeasonPassService.isPremium(player)
	if track == "premium" and not premiumOk then
		return false, "notPremium", nil
	end
	local claimedList = if track == "premium" then pass.claimedPremium else pass.claimedFree
	if table.find(claimedList, tier) then
		return false, "alreadyClaimed", nil
	end
	local can, why = canGrant(player, profile, reward, seasonId, creditOnly)
	if not can then
		return false, why or "invalidReward", nil
	end

	local claimed, claimErr = Data.claimSeasonTier(player, track, tier, premiumOk)
	if not claimed then
		return false, claimErr or "claimFailed", nil
	end
	local granted, grantedAs = grantReward(player, reward, seasonId, creditOnly)
	if not granted then
		Data.update(player, function(p)
			local list = if track == "premium" then p.seasonPass.claimedPremium else p.seasonPass.claimedFree
			local index = table.find(list, tier)
			if index then
				table.remove(list, index)
			end
		end)
		if grantedAs == "inventoryFull" then
			return false, "inventoryFull", nil
		end
		warn(`[SeasonPass] Belohnung {track}/{tier} für {player.Name} nicht vergeben, Stufe wieder freigegeben.`)
		return false, if reward.type == "PassEgg" then "eggNotReady" else "grantFailed", nil
	end
	return true, "ok", reward, grantedAs
end

--- Alle erreichten, offenen Stufen abholen (zuerst Gratis, dann Premium). creditOnly = Saisonende.
--- Rückgabe: (Liste { track, tier, reward, grantedAs }, Anzahl gesperrt wegen vollem Inventar).
local function claimAll(player: Player, creditOnly: boolean?): ({ { track: string, tier: number, reward: any, grantedAs: string? } }, number)
	local results = {}
	local blockedFull = 0
	local profile = Data.getProfile(player)
	if profile == nil then
		return results, 0
	end
	local reached = SeasonPass.tierForXp(profile.seasonPass.xp)
	local premium = SeasonPassService.isPremium(player)
	for _, track in { "free", "premium" } do
		if track == "premium" and not premium then
			continue
		end
		for tier = 1, reached do
			if player.Parent == nil then
				return results, blockedFull
			end
			if SeasonPass.getReward(track, tier) ~= nil then
				local ok, code, reward, grantedAs = claimTier(player, track, tier, creditOnly)
				if ok then
					table.insert(results, { track = track, tier = tier, reward = reward, grantedAs = grantedAs })
				elseif code == "inventoryFull" then
					blockedFull += 1
				end
			end
		end
	end
	return results, blockedFull
end

---------------------------------------------------------------------------
-- Saisonwechsel
---------------------------------------------------------------------------

--- Schliesst die alte Saison ab: erreichte, offene Belohnungen gutschreiben (Eier als Guthaben), Verlauf merken.
local function closeSeason(player: Player, profile: any)
	local old = profile.seasonPass
	local oldSeasonId = old.seasonId
	local reachedTier = SeasonPass.tierForXp(old.xp)
	local wasPremium = SeasonPassService.isPremium(player)
	local oldXp = old.xp

	local autoClaimed = 0
	if SeasonPass.autoClaimOnSeasonEnd then
		autoClaimed = #(claimAll(player, true))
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

--[[
	Stellt den Pass des Spielers auf die laufende Saison. Bei einer neuen Saison wird die alte abgeschlossen und der
	Fortschritt (auch gekauftes Premium) zurückgesetzt. Wartet nie. Rückgabe: true, wenn gewechselt wurde.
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
	return true
end

--[[
	NUR aus ProcessReceipt (über Data.processReceipt) aufrufen. Wartet nie.
	Rückgabe: (vergeben, ersatzweiseWährung). Hat der Spieler gekauftes Premium in dieser Saison schon, gibt es
	Monetization.duplicatePremiumCompensation Fossilien (Robux sind schon bezahlt). VIP oder Sitzungs-Premium
	hindern den Kauf nicht (VIP blockt das Kauf-Fenster vorher).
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
		local ok = Data.addCurrency(player, Dragons.scaled(player, amount, "Fossils"))
		return ok == true, true
	end
	local ok = Data.setSeasonPremium(player, true)
	return ok == true, false
end

---------------------------------------------------------------------------
-- Pass-XP
---------------------------------------------------------------------------

local function fireXpGained(player: Player, amount: number, previousTier: number, vipBonus: number?)
	local profile = Data.getProfile(player)
	if profile and remotes.XpGained then
		remotes.XpGained:FireClient(player, {
			amount = amount,
			vipBonus = vipBonus,
			xp = profile.seasonPass.xp,
			tier = SeasonPass.tierForXp(profile.seasonPass.xp),
			previousTier = previousTier,
		})
	end
end

--- Pass-XP gutschreiben (Kampf, über MonetizationService.addSeasonXp). VIP: +vip.xpBonus. Wartet nie.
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
	-- 16.12.2026 (Wunsch des Nutzers): VIP bekommt mehr Pass-XP
	local vipBonus = 0
	local bonusShare = tonumber(SeasonPass.vip and SeasonPass.vip.xpBonus) or 0
	if bonusShare > 0 and bonusShare <= 10 and isVip(player) then
		vipBonus = math.floor(xpAmount * bonusShare + 0.5)
	end
	local previousTier = SeasonPass.tierForXp(profile.seasonPass.xp)
	local ok, err = Data.addSeasonXp(player, xpAmount + vipBonus)
	if not ok then
		return false, err
	end
	fireXpGained(player, xpAmount + vipBonus, previousTier, if vipBonus > 0 then vipBonus else nil)
	return true, nil
end

--- true, solange die letzte Stufe noch nicht erreicht ist (Robux-Skip sinnvoll). Wartet nie.
function SeasonPassService.canSkip(player: Player): boolean
	if not isPlayer(player) or not Data.isLoaded(player) then
		return false
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	return profile ~= nil and SeasonPass.tierForXp(profile.seasonPass.xp) < SeasonPass.tierCount
end

--[[
	NUR aus ProcessReceipt (Dev-Product "SeasonPassSkip"). Genau eine Stufe weiter: XP bis zum Anfang der nächsten
	Stufe. Schon auf der letzten Stufe: skip.refundFossils als Ausgleich. Wartet nie.
	Rückgabe: (vergeben, ausgeglichen).
]]
function SeasonPassService.grantTierSkip(player: Player): (boolean, boolean)
	if not Data.isLoaded(player) then
		return false, false
	end
	SeasonPassService.ensureSeason(player)
	local profile = Data.getProfile(player)
	if profile == nil then
		return false, false
	end
	local xp = profile.seasonPass.xp
	local tier = SeasonPass.tierForXp(xp)
	if tier >= SeasonPass.tierCount then
		local refund = math.floor(tonumber(SeasonPass.skip and SeasonPass.skip.refundFossils) or 0)
		if refund <= 0 then
			return true, true
		end
		local ok = Data.addCurrency(player, Dragons.scaled(player, refund, "Fossils"))
		return ok == true, true
	end
	local needed = math.max(SeasonPass.totalXpForTier(tier + 1) - xp, 1)
	local ok = Data.addSeasonXp(player, needed)
	if ok then
		fireXpGained(player, needed, tier, nil)
	end
	return ok == true, false
end

---------------------------------------------------------------------------
-- Zustand für die UI
---------------------------------------------------------------------------

local function countClaimable(profile: any, track: string, reached: number, premium: boolean): number
	if track == "premium" and not premium then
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

local function offerOf(key: string, isPass: boolean): { [string]: any }?
	local entry = if isPass then Monetization.gamepassByKey[key] else Monetization.productByKey[key]
	if entry == nil then
		return nil
	end
	local studioSimulation = RunService:IsStudio()
		and Monetization.studioTest.enabled == true
		and Monetization.studioTest.simulatePurchases == true
	return {
		key = key,
		priceRobux = entry.priceRobux,
		displayName = entry.displayName,
		description = entry.description,
		available = entry.id ~= 0 or studioSimulation,
	}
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

	local previews: { [string]: any } = {}
	local tiers = {}
	for t = 1, SeasonPass.tierCount do
		table.insert(tiers, {
			tier = t,
			totalXp = SeasonPass.totalXpForTier(t),
			free = describeReward(SeasonPass.getReward("free", t), seasonId, profile, player, previews),
			premium = describeReward(SeasonPass.getReward("premium", t), seasonId, profile, player, previews),
		})
	end

	local source = SeasonPassService.getPremiumSource(player)
	local premium = source ~= nil
	local pendingEggs = getPendingEggs(profile)
	local pendingTotal = 0
	for _, count in pendingEggs do
		pendingTotal += count
	end

	return {
		season = {
			id = season.id,
			index = season.index,
			displayName = season.displayName,
			monthName = season.monthName,
			startsAt = season.startsAt,
			endsAt = season.endsAt,
		},
		serverTime = os.time(),
		xp = pass.xp,
		tier = tier,
		tierCount = SeasonPass.tierCount,
		xpIntoTier = xpIntoTier,
		xpForNextTier = xpForNextTier,
		premium = premium,
		premiumSource = source,
		premiumOffer = offerOf(PREMIUM_KEY, false),
		skipOffer = offerOf(SKIP_KEY, false),
		vipOffer = offerOf(VIP_KEY, true),
		vipXpBonus = SeasonPass.vip and SeasonPass.vip.xpBonus or 0,
		claimedFree = table.clone(pass.claimedFree),
		claimedPremium = table.clone(pass.claimedPremium),
		claimable = {
			free = countClaimable(profile, "free", tier, premium),
			premium = countClaimable(profile, "premium", tier, premium),
			pendingEggs = pendingTotal,
		},
		pendingEggs = pendingEggs,
		eggKinds = SeasonPass.eggKinds,
		tiers = tiers,
		xpPerWin = SeasonPass.xpPerWin,
		xpPerLoss = SeasonPass.xpPerLoss,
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
	ok = "Reward claimed!",
	notLoaded = "Your save is still loading.",
	notReached = "You haven't reached this level yet.",
	noReward = "There is nothing to claim right now.",
	notPremium = "You need the premium track for this.",
	alreadyClaimed = "You already claimed this reward.",
	limitReached = "That's not possible right now (limit reached).",
	invalidReward = "This reward is set up wrong.",
	inventoryFull = "Your inventory is full. Make space, then claim the egg.",
	eggNotReady = "This egg can't be opened right now. You can still claim the level later.",
	grantFailed = "The reward could not be given. Please try again later.",
	invalidArgument = "Invalid request.",
	rateLimited = "Please wait a moment.",
	busy = "One moment, the last rewards are still being opened.",
	internalError = "Something went wrong. Please try again.",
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

--- Ein Abholen pro Spieler gleichzeitig (Eier öffnen dauert, Enthüllungen nacheinander).
local busy: { [Player]: boolean } = {}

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
	if busy[player] then
		return reply(false, "busy")
	end
	busy[player] = true
	local callOk, ok, code, reward, grantedAs = pcall(function()
		SeasonPassService.ensureSeason(player)
		return claimTier(player, track, tier)
	end)
	busy[player] = nil
	if not callOk then
		error(ok)
	end
	pushState(player)
	local profile = Data.getProfile(player)
	local seasonId = if profile then profile.seasonPass.seasonId else ""
	return reply(ok, code, {
		track = track,
		tier = tier,
		reward = describeReward(reward, seasonId, profile, player, nil),
		-- "egg" = Ei geöffnet (Enthüllung folgt über Draw.Result), "credit" = Gutschrift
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
	if busy[player] then
		return reply(false, "busy")
	end
	busy[player] = true
	local callOk, claimed, blockedFull, pendingOpened = pcall(function()
		SeasonPassService.ensureSeason(player)
		local list, blocked = claimAll(player)
		local opened = redeemPendingEggs(player)
		return list, blocked, opened
	end)
	busy[player] = nil
	if not callOk then
		error(claimed)
	end
	local profile = Data.getProfile(player)
	local seasonId = if profile then profile.seasonPass.seasonId else ""
	local previews: { [string]: any } = {}
	local list = {}
	for _, entry in claimed do
		table.insert(list, {
			track = entry.track,
			tier = entry.tier,
			reward = describeReward(entry.reward, seasonId, profile, player, previews),
			grantedAs = entry.grantedAs,
		})
	end
	for _, kind in pendingOpened do
		local look = SeasonPass.eggKinds[kind] or { name = "Egg" }
		table.insert(list, {
			track = "pending",
			tier = 0,
			reward = { type = "PassEgg", eggKind = kind, count = 1, text = `1× {look.name} (last season)` },
			grantedAs = "egg",
		})
	end
	pushState(player)
	if #list == 0 then
		return reply(false, if blockedFull > 0 then "inventoryFull" else "noReward", { claimed = list, blockedFull = blockedFull })
	end
	return reply(true, "ok", { claimed = list, blockedFull = blockedFull })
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
		busy[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			onProfileLoaded(player)
		end
	end

	-- Premium-Quellen (VIP gekauft, Sitzungs-Premium aus der Spielzeit) ändern den Zustand.
	local monetization = getService("MonetizationService")
	if monetization and monetization.PassChanged then
		monetization.PassChanged:Connect(function(player: Player, key: string)
			if key == PREMIUM_KEY or key == VIP_KEY then
				pushState(player)
			end
		end)
	end
	if monetization and monetization.OwnershipLoaded then
		monetization.OwnershipLoaded:Connect(function(player: Player)
			pushState(player)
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
