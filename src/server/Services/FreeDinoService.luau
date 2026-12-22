--!strict
--[[
	FreeDinoService – Gratis-Limited-Dino einmal pro Spieler (10.12.2026, Config/FreeDino).

	Bedingung (Server prüft alles): höchstes offenes Zeitalter >= FreeDino.ageGoal ODER Rebirths >= rebirthGoal.
	Gemerkt in profile.extra.FreeDino.claimed (Dino-Id). Erst merken, dann Dino anlegen (beides wartet nicht,
	also kein doppeltes Abholen); klappt das Anlegen nicht, wird die Marke zurückgenommen.

	Remotes (System "FreeDino"):
	  GetState() -> State          Claim() -> { ok, code?, message?, state }
	  State (Server -> Client): State, wenn sich Zeitalter/Rebirth/Abholung ändern.
	State = { enabled, dinoId, variant, claimed, eligible, age, ageGoal, rebirths, rebirthGoal }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local FreeDino: any = require(ConfigFolder:WaitForChild("FreeDino") :: ModuleScript)
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local SYSTEM = "FreeDino"
local EXTRA_KEY = "FreeDino"

local FreeDinoService = {}
local remotes: { [string]: any } = {}

local function rebirthsOf(profile: any): number
	local record = if type(profile) == "table" then profile.rebirth else nil
	local count = if type(record) == "table" then tonumber(record.count) else nil
	return math.max(math.floor(count or 0), 0)
end

local function ageIndexOf(profile: any): number
	local progress = if type(profile) == "table" and type(profile.ageProgress) == "table" then profile.ageProgress else nil
	local ok, age = pcall(Eggs.highestOpenAge, progress)
	local index = if ok then Eggs.ageIndex(age) else nil
	return index or 1
end

local function claimedOf(profile: any): string?
	local extra = if type(profile) == "table" then profile.extra else nil
	local record = if type(extra) == "table" then extra[EXTRA_KEY] else nil
	return if type(record) == "table" and type(record.claimed) == "string" then record.claimed else nil
end

local function stateOf(player: Player)
	local profile = Data.getProfile(player)
	local age = ageIndexOf(profile)
	local rebirths = rebirthsOf(profile)
	return {
		enabled = FreeDino.enabled == true and profile ~= nil,
		dinoId = FreeDino.dinoId,
		variant = FreeDino.variant,
		claimed = claimedOf(profile) ~= nil,
		-- 20.12.2026: ageGoal oder rebirthGoal nil = diese Bedingung gibt es nicht
		eligible = (FreeDino.ageGoal ~= nil and age >= FreeDino.ageGoal)
			or (FreeDino.rebirthGoal ~= nil and rebirths >= FreeDino.rebirthGoal),
		age = age,
		ageGoal = FreeDino.ageGoal,
		rebirths = rebirths,
		rebirthGoal = FreeDino.rebirthGoal,
	}
end

local function push(player: Player)
	if player.Parent == Players and remotes.State then
		remotes.State:FireClient(player, stateOf(player))
	end
end

local function reply(player: Player, ok: boolean, code: string?)
	return {
		ok = ok,
		code = code,
		message = if code then FreeDino.texts[code] or FreeDino.texts.failed else nil,
		state = stateOf(player),
	}
end

local function claim(player: Player)
	if not Net.rateLimit(player, "FreeDino.Claim", 1) then
		return reply(player, false, "failed")
	end
	local state = stateOf(player)
	if not state.enabled then
		return reply(player, false, "failed")
	elseif state.claimed then
		return reply(player, false, "alreadyClaimed")
	elseif not state.eligible then
		return reply(player, false, "notYet")
	elseif Data.getFreeSlots(player) <= 0 then
		return reply(player, false, "inventoryFull")
	end
	-- Erst merken (wartet nicht), dann anlegen: zwei gleichzeitige Aufrufe können nicht beide durchkommen.
	local marked = Data.update(player, function(profile)
		if claimedOf(profile) ~= nil then
			return false
		end
		if type(profile.extra) ~= "table" then
			profile.extra = {}
		end
		profile.extra[EXTRA_KEY] = { claimed = FreeDino.dinoId, at = os.time() }
		return true
	end)
	if not marked then
		return reply(player, false, "alreadyClaimed")
	end
	-- 22.12.2026 (Wunsch des Nutzers): egg "Grow_…" = dieses Exemplar wächst mit (der Spielstand setzt gleich das offene Zeitalter)
	local uid, err = Data.addDino(player, {
		dinoId = FreeDino.dinoId, variant = FreeDino.variant, level = FreeDino.level, egg = Eggs.growPrefix .. Eggs.ageOrder[1],
	})
	if uid == nil then
		warn(`[FreeDino] addDino für {player.Name} abgelehnt: {tostring(err)}`)
		Data.update(player, function(profile)
			if type(profile.extra) == "table" then
				profile.extra[EXTRA_KEY] = nil
			end
		end)
		push(player)
		return reply(player, false, if err == "inventoryFull" then "inventoryFull" else "failed")
	end
	push(player)
	return reply(player, true, nil)
end

--- Nur Admin-Panel (ConsoleTests): Stand neu an den Client schicken.
function FreeDinoService.refresh(player: Player)
	push(player)
end

function FreeDinoService:Init()
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Claim = Net.func(SYSTEM, "Claim")
	remotes.State = Net.event(SYSTEM, "State")
end

function FreeDinoService:Start()
	remotes.GetState.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "FreeDino.GetState", 4) then
			return nil
		end
		return stateOf(player)
	end
	remotes.Claim.OnServerInvoke = function(player: Player)
		local ok, result = pcall(claim, player)
		if ok then
			return result
		end
		warn(`[FreeDino] Claim: {result}`)
		return { ok = false, code = "failed", message = FreeDino.texts.failed }
	end
	Data.ProfileLoaded:Connect(push)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		if what == "ages" or what == "rebirth" or what == "worlds" then
			push(player)
		end
	end)
end

return FreeDinoService
