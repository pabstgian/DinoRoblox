--!strict
--[[
	FriendService – Glück-Bonus mit Freunden (20.12.2026, Wunsch des Nutzers).

	Ist mindestens ein Roblox-Freund im selben Server, bekommt der Spieler das Attribut "FriendBonus" = true. DrawService
	gibt es als friendMultiplier an Luck.compute weiter (+10 %, Config/Luck.friendMultiplier; mehrere Freunde bringen nicht
	mehr). Geprüft wird beim Beitritt. Werden zwei Spieler erst im Server Freunde, gilt der Bonus ab dem nächsten Beitritt.
	Client: Controllers/ExtraButtonsController (Knopf "Freunde", Einladen).
]]

local Players = game:GetService("Players")

local ATTRIBUTE = "FriendBonus"

local FriendService = {}
--- Spieler -> Freunde in diesem Server
local friends: { [Player]: { [Player]: boolean } } = {}

local function refresh(player: Player)
	if player.Parent ~= Players then
		return
	end
	local list = friends[player]
	local active = list ~= nil and next(list) ~= nil
	if (player:GetAttribute(ATTRIBUTE) == true) == active then
		return
	end
	player:SetAttribute(ATTRIBUTE, active)
	local ok, DrawService: any = pcall(require, script.Parent:FindFirstChild("DrawService") :: ModuleScript)
	if ok and type(DrawService) == "table" and type(DrawService.refreshPlayer) == "function" then
		pcall(DrawService.refreshPlayer, player)
	end
end

local function areFriends(player: Player, other: Player): boolean
	local ok, result = pcall(function()
		return player:IsFriendsWithAsync(other.UserId)
	end)
	return ok and result == true
end

local function onAdded(player: Player)
	if friends[player] then
		return
	end
	friends[player] = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and friends[other] and areFriends(player, other) then
			-- Die Abfrage wartet: beide müssen noch da sein
			if friends[player] and friends[other] then
				friends[player][other] = true
				friends[other][player] = true
				refresh(player)
				refresh(other)
			end
		end
		if friends[player] == nil then
			return
		end
	end
end

function FriendService:Start()
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		friends[player] = nil
		for other, list in friends do
			if list[player] then
				list[player] = nil
				refresh(other)
			end
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onAdded, player)
	end
end

return FriendService
