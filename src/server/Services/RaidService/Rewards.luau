--!strict
-- The server's victory handler supplies the raid ID, roster size and participating UIDs.
-- Each eligible player gets their own prize, including players on a two-person team.
local Players = game:GetService("Players")
local Battle = require(game:GetService("ReplicatedStorage").Shared.Config.Battle) :: any
local Services = script.Parent.Parent
local Data = require(Services.Parent.Data) :: any
local Monetization = require(Services.MonetizationService) :: any

local Rewards = {}
local prizes: { [string]: { coins: number, eggs: number } } = {
	CinderKing = { coins = 12000, eggs = 2 },
	Frostveil = { coins = 18000, eggs = 3 },
	Stormhorn = { coins = 25000, eggs = 4 },
}

local function failed(code: string)
	return { coins = 0, eggs = 0, repeatWin = false, error = code }
end

local function validTeam(player: Player, team: { string }): boolean
	if type(team) ~= "table" or #team < 1 or #team > Battle.teamSize then
		return false
	end
	local seen: { [string]: boolean } = {}
	for i, uid in team do
		if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > #team
			or type(uid) ~= "string" or seen[uid] then
			return false
		end
		local dino = Data.getDino(player, uid)
		if not dino or dino.tradeId then
			return false
		end
		seen[uid] = true
	end
	for i = 1, #team do
		if not team[i] then return false end
	end
	return true
end

function Rewards.grant(player: Player, bossId: string, partySize: number, team: { string }, raidId: string): any
	local prize = prizes[bossId]
	if not prize or type(partySize) ~= "number" or partySize % 1 ~= 0 or partySize < 2 or partySize > 4
		or type(raidId) ~= "string" or #raidId == 0 or #raidId > 96 then
		return failed("invalidRaid")
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players or not Data.isLoaded(player) then
		return failed("notLoaded")
	end
	if not validTeam(player, team) then
		return failed("invalidTeam")
	end

	local day = math.floor(os.time() / 86400)
	local ok, reward = Data.update(player, function(profile: any): any
		-- Share the UTC allowance with BattleService. Preserve unrelated battle counters.
		local daily = profile.battle.daily
		if not daily or daily.day ~= day then
			daily = { day = day, pairs = {}, bot = 0, raid = 0 }
		end
		local count = tonumber(daily.raid) or 0
		local ledger = profile.extra.CoopRaids or { claims = {}, wins = {} }
		if ledger.claims[raidId] then return failed("duplicate") end
		if count >= Battle.dailyLimits.raidBattles then return failed("dailyLimit") end
		local prev = ledger.wins[bossId]
		local repeatWin = prev == day
		local amount = if repeatWin then prize.coins / 2 else prize.coins

		-- Mark first so synchronous coin listeners cannot trigger a second grant.
		-- Keep yesterday's receipts across midnight, bounded by two daily allowances.
		for id, stamp in ledger.claims do
			if stamp < day - 1 then ledger.claims[id] = nil end
		end
		profile.extra.CoopRaids = ledger
		profile.battle.daily = daily
		daily.raid = count + 1
		ledger.claims[raidId] = day
		ledger.wins[bossId] = day
		-- The non-yielding wallet API applies boosts, balance limits and notifications.
		-- Explicitly credit the dinosaur wallet even if the player has switched worlds.
		local _, err, paid = Data.addCoins(player, amount, "raid", false)
		if err then
			daily.raid = count
			ledger.claims[raidId] = nil
			ledger.wins[bossId] = prev
			return failed(err)
		end
		return {
			coins = paid,
			eggId = if repeatWin then "Coin" else "Special",
			eggs = if repeatWin then 1 else prize.eggs,
			repeatWin = repeatWin,
		}
	end)
	if not ok then return failed("notLoaded") end
	if reward.error then return reward end

	-- The persistent gift queue waits for free slots and opens after the result panel.
	-- Older place builds lack it. Only compensate a definite rejection, never an
	-- ambiguous exception following a possible write.
	local queue = Monetization.queueFreeEggs
	local accepted = false
	if queue then
		local called, queued = pcall(queue, player, reward.eggId, reward.eggs, 6)
		if not called then
			warn(`[Raid] Gift queue error for {player.UserId} in {raidId}: {queued}`)
			reward.error = "eggQueue"
			reward.eggId, reward.eggs = nil, 0
			return reward
		end
		accepted = queued == true
	end
	if not accepted then
		local credit = reward.eggs * (if reward.repeatWin then 1000 else 3000)
		local _, err, added = Data.addCoins(player, credit, "raid", false)
		reward.eggId, reward.eggs = nil, 0
		reward.coins += added
		reward.error = err
	end
	return reward
end

return Rewards
