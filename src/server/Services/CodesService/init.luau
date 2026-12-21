--!strict
--[[
	CodesService – Codes einlösen (20.12.2026, Wunsch des Nutzers). Codes und Belohnungen: CodesService.List (liegt nur
	auf dem Server, damit niemand sie auslesen kann).

	Jeder Code geht einmal pro Spieler (profile.extra.Codes[CODE] = Zeitpunkt). Erst merken, dann vergeben
	(PlaytimeService.grantRewards, volles Inventar -> Abhol-Fach), bei einem Fehler wird die Marke zurückgenommen.
	Video-Codes (stages, 21.12.2026): Stufe = wie viele Video-Codes der Spieler schon hat + 1. Ihre Eier gehen in die
	Warteschlange der Paket-Eier (MonetizationService.queueFreeEggs) und warten dort, wenn das Inventar voll ist.

	Remote (System "Codes"): Func Redeem (text) -> { ok, message, rewards? }   Client: ExtraButtonsController
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)
local List: any = require(script:WaitForChild("List") :: ModuleScript)

local MAX_LENGTH = 24
local EGG_DELAY = 4 -- Sekunden, bis die Gratis-Eier aufgehen (zuerst das Belohnungs-Fenster lesen)
local TEXTS = {
	done = "Have fun with it!",
	unknown = "This code does not exist.",
	used = "You already redeemed this code.",
	wait = "Please wait a moment.",
	failed = "That didn't work. Try again in a moment.",
}

local CodesService = {}
local remote: any = nil
local byCode: { [string]: any } = {}

local function reply(ok: boolean, key: string, rewards: any?)
	return { ok = ok, code = key, message = (TEXTS :: any)[key], rewards = rewards }
end

--- Nummer der Stufe eines Video-Codes: schon eingelöste Video-Codes + 1 (höchstens die letzte Stufe).
local function stageOf(entry: any, used: any): number
	local count = 1
	for _, other in List do
		if other.stages ~= nil and used[string.upper(other.code)] ~= nil then
			count += 1
		end
	end
	return math.min(count, #entry.stages)
end

local function redeem(player: Player, text: any)
	if not Net.rateLimit(player, "Codes.Redeem", 1) then
		return reply(false, "wait")
	end
	if type(text) ~= "string" or #text > MAX_LENGTH * 2 then
		return reply(false, "unknown")
	end
	if not Data.isLoaded(player) then
		return reply(false, "wait")
	end
	local code = string.upper((string.gsub(text, "%s+", "")))
	local entry = byCode[code]
	if entry == nil then
		return reply(false, "unknown")
	end
	local ChristmasService: any = if entry.christmas then require(script.Parent:WaitForChild("ChristmasService") :: ModuleScript) else nil
	if ChristmasService and not ChristmasService.isActive() then
		return reply(false, "unknown")
	end
	local reward = entry
	local ok, marked = Data.update(player, function(profile: any)
		if type(profile.extra) ~= "table" then
			profile.extra = {}
		end
		local used = profile.extra.Codes
		if type(used) ~= "table" then
			used = {}
			profile.extra.Codes = used
		end
		if used[code] ~= nil then
			return false
		end
		if entry.stages ~= nil then
			reward = entry.stages[stageOf(entry, used)]
		end
		used[code] = os.time()
		return true
	end)
	if not ok then
		return reply(false, "failed")
	elseif marked ~= true then
		return reply(false, "used")
	end
	local PlaytimeService: any = require(script.Parent:WaitForChild("PlaytimeService") :: ModuleScript)
	local okGrant, granted, detail = pcall(PlaytimeService.grantRewards, player, reward.rewards, "Code " .. code, true)
	if not okGrant or granted ~= true then
		warn(`[Codes] {code} für {player.Name} nicht vergeben: {tostring(if okGrant then detail else granted)}`)
		Data.update(player, function(profile: any)
			local used = type(profile.extra) == "table" and profile.extra.Codes
			if type(used) == "table" then
				used[code] = nil
			end
		end)
		return reply(false, "failed")
	end
	local shown = {}
	for _, item in reward.rewards do
		table.insert(shown, { text = item.text, icon = item.icon })
	end
	if (reward.eggs or 0) > 0 then
		local MonetizationService: any = require(script.Parent:WaitForChild("MonetizationService") :: ModuleScript)
		local okEggs, queued = pcall(MonetizationService.queueFreeEggs, player, "Coin", reward.eggs, EGG_DELAY)
		if okEggs and queued == true then
			table.insert(shown, { text = reward.eggText, icon = "egg" })
		else
			warn(`[Codes] {code}: {reward.eggs} Ei(er) für {player.Name} nicht vergeben: {tostring(queued)}`)
		end
	end
	if ChristmasService and (reward.presents or 0) > 0 then
		if ChristmasService.addPresents(player, reward.presents, "code") then
			table.insert(shown, 1, { text = reward.presentsText, icon = "gift" })
		end
	end
	return reply(true, "done", shown)
end

function CodesService:Init()
	remote = Net.func("Codes", "Redeem")
	for _, entry in List do
		if entry.enabled ~= false then
			byCode[string.upper(entry.code)] = entry
		end
	end
end

function CodesService:Start()
	remote.OnServerInvoke = function(player: Player, text: any)
		local ok, result = pcall(redeem, player, text)
		if ok then
			return result
		end
		warn(`[Codes] Redeem: {result}`)
		return reply(false, "failed")
	end
end

return CodesService
