--!strict
-- Lobby only. BattleService owns the fight, input timing, disconnects and rewards.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent
local Data = require(Services.Parent.Data)
local BattleService = require(Services.BattleService)
local RaidService = {}

type Room = {
	id: string,
	members: {Player},
	starting: boolean,
	timeout: thread?,
}

local bosses: {[string]: boolean} = {CinderKing = true, Frostveil = true, Stormhorn = true}
local remote: RemoteEvent
local rooms: {[string]: Room} = {}
local joined: {[Player]: Room} = {}
local limits: {[Player]: any} = {}

local function errorMessage(player: Player, message: string)
	remote:FireClient(player, "Error", message)
end

local function lobby(to: Player?)
	local summaries = {}
	for id, room in rooms do
		local members = {}
		for _, p in room.members do
			table.insert(members, {userId = p.UserId, name = p.DisplayName})
		end
		summaries[id] = {leader = room.members[1].UserId, members = members, active = room.starting}
	end
	if to then
		remote:FireClient(to, "Lobby", {rooms = summaries})
	else
		remote:FireAllClients("Lobby", {rooms = summaries})
	end
end

local function unlock(player: Player)
	joined[player] = nil
	player:SetAttribute("InBossRaid", nil)
end

local function cancelTimer(room: Room)
	if room.timeout then
		task.cancel(room.timeout)
		room.timeout = nil
	end
end

local function resetTimer(room: Room)
	cancelTimer(room)
	room.timeout = task.delay(180, function()
		if rooms[room.id] ~= room then return end
		rooms[room.id] = nil
		for _, player in room.members do
			unlock(player)
			errorMessage(player, "The party timed out. Join again to retry.")
		end
		lobby(nil)
	end)
end

local function leave(player: Player)
	local room = joined[player]
	if not room then return end
	unlock(player)
	local index = table.find(room.members, player)
	if index then table.remove(room.members, index) end
	if #room.members == 0 then
		cancelTimer(room)
		rooms[room.id] = nil
	elseif not room.starting then
		resetTimer(room)
	end
	lobby(nil)
end

local function conflict(player: Player): string?
	if player.Parent ~= Players or not Data.isLoaded(player) then return "Waiting for player data." end
	if player:GetAttribute("InBattle") or require(Services.MatchmakingService).isSearching(player) then
		return "Finish your battle or leave matchmaking first."
	end
	if require(Services.TradeService).isTrading(player) then return "Finish trading first." end
	if require(Services.DrawService).isDrawing(player) then return "Finish opening eggs first." end
	return nil
end

local function join(player: Player, id: any)
	if type(id) ~= "string" or not bosses[id] then return errorMessage(player, "Choose a raid boss.") end
	if joined[player] then return errorMessage(player, "Leave your current party first.") end
	local busy = conflict(player)
	if busy then return errorMessage(player, busy) end
	if Data.getDinoCount(player) == 0 then return errorMessage(player, "Hatch a dinosaur first.") end
	local room: Room = rooms[id] or {id = id, members = {}, starting = false, timeout = nil}
	if room.starting then return errorMessage(player, "This party is starting a raid.") end
	if #room.members >= 4 then return errorMessage(player, "This party is full.") end
	table.insert(room.members, player)
	rooms[id], joined[player] = room, room
	player:SetAttribute("InBossRaid", true)
	resetTimer(room)
	lobby(nil)
end

local function start(player: Player, room: Room)
	if room.starting then return end
	if room.members[1] ~= player then return errorMessage(player, "Only the party leader can start.") end
	if #room.members < 2 or #room.members > 4 then return errorMessage(player, "Raids need 2 to 4 players.") end
	for _, member in room.members do
		if conflict(member) then return errorMessage(player, member.DisplayName .. " is busy. Try again shortly.") end
	end

	-- The normal validator rejects lobby locks. Hand them over as one unit
	-- and let native raid validation select owned dinosaurs for empty slots.
	room.starting = true
	cancelTimer(room)
	local members = table.clone(room.members)
	for _, member in members do
		member:SetAttribute("InBossRaid", nil)
	end
	local ok, battleId, code, _, culprit = pcall(BattleService.startBattle, {
		mode = "BossRaid", bossId = room.id, sides = {members},
	})
	if not ok then warn("[Raid] Battle start failed", battleId) end
	if rooms[room.id] ~= room then return end
	if ok and battleId ~= nil then
		rooms[room.id] = nil
		for _, member in room.members do
			joined[member] = nil
			remote:FireClient(member, "Started", {bossId = room.id})
		end
	else
		room.starting = false
		for _, member in room.members do
			member:SetAttribute("InBossRaid", true)
		end
		resetTimer(room)
		if culprit and (code == "notEnoughDinos" or code == "teamIncomplete" or code == "teamDinoInvalid") then
			errorMessage(player, culprit.DisplayName .. " needs an available dinosaur.")
		else
			errorMessage(player, "The battle could not start. Please try again.")
		end
	end
	lobby(nil)
end

local function request(player: Player, action: any, arg: any)
	if player.Parent ~= Players or type(action) ~= "string" or #action > 12 then return end
	local now = workspace:GetServerTimeNow()
	local limit = limits[player]
	if not limit or now >= limit.untilTime then
		limit = {untilTime = now + 1, count = 0}
		limits[player] = limit
	end
	limit.count += 1
	if limit.count > 14 and action ~= "Leave" then return end
	local room = joined[player]
	if action == "List" then
		lobby(player)
	elseif action == "Leave" then
		if room and not room.starting then leave(player) end
	elseif action == "Join" then
		if limit.joined then return errorMessage(player, "Please wait a moment.") end
		limit.joined = true
		join(player, arg)
	elseif room and action == "Start" then
		if limit.started then return end
		limit.started = true
		start(player, room)
	end
end

function RaidService:Start()
	remote = Instance.new("RemoteEvent")
	remote.Name = "BossRaids"
	remote.OnServerEvent:Connect(request)
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		limits[player] = nil
	end)
	remote.Parent = ReplicatedStorage
end

return RaidService
