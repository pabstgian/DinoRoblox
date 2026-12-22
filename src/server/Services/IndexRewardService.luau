--!strict
--[[
	IndexRewardService – Belohnung, wenn ALLE Dinos einer Seltenheit im Index (Lexikon) gefunden sind.
	13.12.2026, Idee #22 in docs/RETENTION_IDEEN.md (Wunsch des Nutzers). Werte: Config/IndexRewards.luau.

	Stufen = Reiter im Index-Fenster: Seltenheit der Art (Shared.Data.getRarity) oder "Hybrids".
	Vollständig = jeder zählende Katalog-Eintrag der Stufe hat mindestens eine gefundene Variante (Arten ohne Ei,
	retired, zählen nicht mit). Fund-Stand aus dem Profil (LexiconService/Catalog.computeMasks), nie vom Client.
	Einmal pro Stufe: profile.extra.IndexRewards.claimed[Stufe] = Unix-Zeit. Erst merken (Data.update, wartet
	nicht, also kein doppeltes Abholen), dann vergeben (PlaytimeService.grantRewards, Rest ins Abhol-Fach).

	Remotes (System "IndexReward"):
	  Func  GetState ()        -> State
	  Func  Claim (tierId)     -> { ok, code?, message?, state }
	  Event State              Server -> Client: State (nach Lexikon-Änderung und nach dem Abholen)
	State = { enabled, claimable, tiers = { [id] = { found, total, complete, claimed } } }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local IndexRewards: any = require(Shared:WaitForChild("Config"):WaitForChild("IndexRewards") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)
local Catalog: any = require(script.Parent:WaitForChild("LexiconService"):WaitForChild("Catalog") :: ModuleScript)

local SYSTEM = "IndexReward"
--- 21.12.2026: neuer Merker, weil die Belohnungen neu sind (Spiel noch nicht veröffentlicht, alte Test-Abholungen zählen nicht).
local EXTRA_KEY = "IndexRewards2"
--- Stufe "alles gefunden": alle Dinos und alle Hybride zusammen.
local ALL_TIER = "All"
local HYBRID_TIER = "Hybrids"
--- Änderungen am Lexikon sammeln (Sekunden), dann einmal neu schicken.
local PUSH_DELAY = 0.5

local IndexRewardService = {}
local remotes: { [string]: any } = {}
local scheduled: { [Player]: boolean } = {}

--- Stufe jedes Katalog-Eintrags (einmal berechnet).
local tierOfIndex: { [number]: string } = {}
for index, entry in Catalog.entries do
	if entry.isHybrid then
		tierOfIndex[index] = HYBRID_TIER
	else
		local ok, rarity = pcall(GameData.getRarity, entry.id)
		tierOfIndex[index] = if ok and type(rarity) == "string" then rarity else "Common"
	end
end

local function claimedOf(profile: any): { [string]: number }
	local extra = if type(profile) == "table" then profile.extra else nil
	local record = if type(extra) == "table" then extra[EXTRA_KEY] else nil
	local claimed = if type(record) == "table" then record.claimed else nil
	return if type(claimed) == "table" then claimed else {}
end

local function stateOf(player: Player)
	local profile = Data.getProfile(player)
	local state = { enabled = IndexRewards.enabled == true and profile ~= nil, claimable = 0, tiers = {} }
	if profile == nil then
		return state
	end
	local masks = Catalog.computeMasks(profile.lexicon)
	local counts: { [string]: { found: number, total: number } } = {}
	for index, entry in Catalog.entries do
		local found = (masks[index] or 0) ~= 0
		if entry.retired ~= true or found then
			local tier = tierOfIndex[index]
			local c = counts[tier]
			if c == nil then
				c = { found = 0, total = 0 }
				counts[tier] = c
			end
			c.total += 1
			if found then
				c.found += 1
			end
		end
	end
	local all = { found = 0, total = 0 }
	for _, c in counts do
		all.found += c.found
		all.total += c.total
	end
	counts[ALL_TIER] = all
	local claimed = claimedOf(profile)
	for id, c in counts do
		local complete = c.total > 0 and c.found >= c.total
		local isClaimed = claimed[id] ~= nil
		state.tiers[id] = { found = c.found, total = c.total, complete = complete, claimed = isClaimed }
		if state.enabled and complete and not isClaimed and IndexRewards.byId[id] ~= nil then
			state.claimable += 1
		end
	end
	return state
end

local function push(player: Player)
	if player.Parent == Players and remotes.State then
		remotes.State:FireClient(player, stateOf(player))
	end
end

local function schedulePush(player: Player)
	if scheduled[player] then
		return
	end
	scheduled[player] = true
	task.delay(PUSH_DELAY, function()
		scheduled[player] = nil
		local ok, err = pcall(push, player)
		if not ok then
			warn(`[IndexReward] State für {player.Name}: {err}`)
		end
	end)
end

local function reply(player: Player, ok: boolean, code: string?, message: string?)
	return {
		ok = ok,
		code = code,
		message = message or (if code then IndexRewards.texts[code] or IndexRewards.texts.failed else nil),
		state = stateOf(player),
	}
end

local function tierName(id: string): string
	if id == HYBRID_TIER then
		return "Hybrids"
	elseif id == ALL_TIER then
		return "Everything"
	end
	local ok, Rarities = pcall(function()
		return (require(Shared.Config :: ModuleScript) :: any).Rarities
	end)
	local def = if ok and Rarities then Rarities.get(id) else nil
	return if def then def.displayName else id
end

local function claim(player: Player, tierId: any)
	if not Net.rateLimit(player, "IndexReward.Claim", 1) then
		return reply(player, false, "failed")
	end
	if type(tierId) ~= "string" or IndexRewards.byId[tierId] == nil then
		return reply(player, false, "failed")
	end
	local state = stateOf(player)
	local tier = state.tiers[tierId]
	if not state.enabled or tier == nil then
		return reply(player, false, "failed")
	elseif tier.claimed then
		return reply(player, false, "alreadyClaimed")
	elseif not tier.complete then
		return reply(player, false, "notComplete")
	end
	local PlaytimeService: any = require(script.Parent:WaitForChild("PlaytimeService") :: ModuleScript)
	-- Erst merken (wartet nicht): zwei gleichzeitige Aufrufe können nicht beide durchkommen.
	local okUpdate, marked = Data.update(player, function(profile: any)
		if claimedOf(profile)[tierId] ~= nil then
			return false
		end
		if type(profile.extra) ~= "table" then
			profile.extra = {}
		end
		local record = profile.extra[EXTRA_KEY]
		if type(record) ~= "table" or type(record.claimed) ~= "table" then
			record = { claimed = {} }
			profile.extra[EXTRA_KEY] = record
		end
		record.claimed[tierId] = os.time()
		return true
	end)
	if not okUpdate or marked ~= true then
		return reply(player, false, "alreadyClaimed")
	end
	local name = tierName(tierId)
	local label = `{IndexRewards.texts.label} ({name})`
	-- quiet = true: die Dinos zeigt der Client gross (UIStyle/DinoReveal), den Rest das Belohnungs-Fenster
	local okGrant, granted, detail, dinos = pcall(PlaytimeService.grantRewards, player, IndexRewards.byId[tierId].rewards, label, true)
	if not okGrant or granted ~= true then
		-- nichts vergeben: Marke zurücknehmen, damit der Spieler es nochmal versuchen kann
		warn(`[IndexReward] {tierId} für {player.Name} nicht vergeben: {tostring(if okGrant then detail else granted)}`)
		Data.update(player, function(profile: any)
			local record = if type(profile.extra) == "table" then profile.extra[EXTRA_KEY] else nil
			if type(record) == "table" and type(record.claimed) == "table" then
				record.claimed[tierId] = nil
			end
		end)
		push(player)
		return reply(player, false, "failed")
	end
	push(player)
	local answer: any = reply(player, true, nil, (string.gsub(IndexRewards.texts.done, "{tier}", name)))
	answer.dinos = dinos
	return answer
end

function IndexRewardService:Init()
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Claim = Net.func(SYSTEM, "Claim")
	remotes.State = Net.event(SYSTEM, "State")
end

function IndexRewardService:Start()
	remotes.GetState.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "IndexReward.GetState", 2) then
			return nil
		end
		local ok, result = pcall(stateOf, player)
		return if ok then result else nil
	end
	remotes.Claim.OnServerInvoke = function(player: Player, tierId: any)
		local ok, result = pcall(claim, player, tierId)
		if ok then
			return result
		end
		warn(`[IndexReward] Claim: {result}`)
		return { ok = false, code = "failed", message = IndexRewards.texts.failed }
	end
	Data.ProfileLoaded:Connect(schedulePush)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		-- wie LexiconService: "dinos" (Ziehen, Labor), "trade" (Handel), "lexicon" (direkter Eintrag)
		if what == "dinos" or what == "trade" or what == "lexicon" then
			schedulePush(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		scheduled[player] = nil
	end)
end

return IndexRewardService
