--!strict
-- DevConsoleService supplies the authorized caller. No target player or profile path comes from the client.
local Config = game:GetService("ReplicatedStorage").Shared.Config
local Luck = require(Config.Luck) :: any
local Rebirth = require(Config.Rebirth) :: any
local Data = require(script.Parent.Data) :: any
local services = script.Parent.Services
local barModule = services:FindFirstChild("LuckBarService")
local bar: any = if barModule then require(barModule :: ModuleScript) else nil
local machineModule = Config:FindFirstChild("TimeMachine")
local machine: any = if machineModule then require(machineModule :: ModuleScript) else nil

type Stat = { key: string, label: string, value: number, max: number, target: number? }
type Reply = { ok: boolean, message: string }
local ConsoleStats = {}

function ConsoleStats.catalog(player: Player): { Stat }
	local profile = Data.getProfile(player)
	if not profile then
		return {}
	end
	local count = profile.rebirth.count
	local list: { Stat } = {
		{ key = "coins", label = "Coins", value = profile.coins, max = Data.Config.MaxCoins },
		{ key = "fossils", label = "Fossils", value = profile.currency, max = Data.Config.MaxCurrency },
		{ key = "rebirths", label = "Rebirths", value = count, max = math.min(Rebirth.maxCount, Data.Config.MaxRebirths) },
	}
	if bar then
		local value, max = bar.get(player)
		table.insert(list, { key = "luckBar", label = "Glücksbalken", value = value, max = max })
	end
	-- Only edit the egg contribution to this run. Earned wins and lifetime egg counts stay intact.
	if Luck.luckPerDraw > 0 then
		local base = Luck.getEarnedLuck(profile.battle.luckWins, count, 0)
		local target = math.ceil((Luck.capFor(count) - base) / Luck.luckPerDraw)
		local draws = profile.rebirth.draws
		table.insert(list, {
			key = "draws", label = "Eier für Rebirth", value = draws,
			max = math.min(Data.Config.MaxSafeInteger, math.max(draws, Luck.drawsForCap(count))),
			target = target,
		})
	end
	return list
end

local function change(player: Player, key: any, amount: any, relative: boolean): Reply
	if type(key) ~= "string" or (relative and key ~= "coins" and key ~= "fossils") then
		return { ok = false, message = "Dieser Wert ist nicht einstellbar." }
	end
	if type(amount) ~= "number" or amount % 1 ~= 0 or (relative and amount == 0) then
		return { ok = false, message = "Gib eine ganze Zahl ein." }
	end
	local list = ConsoleStats.catalog(player)
	if #list == 0 then
		return { ok = false, message = "Your save is not loaded yet." }
	end
	local stat: Stat? = nil
	for _, row in list do
		if row.key == key then
			stat = row
			break
		end
	end
	if not stat then
		return { ok = false, message = "Dieser Wert ist nicht einstellbar." }
	end
	if math.abs(amount) > stat.max or (not relative and amount < 0) then
		return { ok = false, message = `Wähle einen Wert von 0 bis {Luck.formatInteger(stat.max)}.` }
	end
	local value = if relative then math.clamp(stat.value + amount, 0, stat.max) else amount
	if key == "rebirths" and machine and value < machine.requiredRebirths and player:GetAttribute(machine.attributes.world) then
		return { ok = false, message = "Kehre zuerst in die Dino-Welt zurück." }
	end
	local ok: boolean
	if key == "luckBar" then
		ok = bar.setValue(player, value)
	else
		-- Data.update marks the profile dirty and refreshes inventory. Using addCoins here
		-- would count test funds as lifetime earnings, including on the leaderboard.
		ok = Data.update(player, function(profile: any)
			if key == "coins" then
				profile.coins = value
			elseif key == "fossils" then
				profile.currency = value
			elseif key == "rebirths" then
				profile.rebirth.count = value
			elseif key == "draws" then
				profile.rebirth.draws = value
			end
		end)
	end
	if not ok then
		return { ok = false, message = "Spielstand konnte nicht aktualisiert werden." }
	end
	if key == "coins" then
		Data.CoinsChanged:Fire(player, value, value - stat.value, "devConsole")
	elseif key == "rebirths" or key == "draws" then
		-- Refresh replicated attributes and HUD without executing a rebirth or awarding its rewards.
		local rebirthService = require(services.RebirthService) :: any
		local drawService = require(services.DrawService) :: any
		rebirthService.checkWorlds(player)
		drawService.refreshPlayer(player)
	end
	return { ok = true, message = `{stat.label}: {Luck.formatInteger(stat.value)} → {Luck.formatInteger(value)}` }
end

function ConsoleStats.set(player: Player, key: any, amount: any): Reply
	return change(player, key, amount, false)
end

function ConsoleStats.adjust(player: Player, key: any, amount: any): Reply
	return change(player, key, amount, true)
end

return ConsoleStats
