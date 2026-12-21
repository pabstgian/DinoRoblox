--!strict
-- The server supplies the calling Player. Never authorize using a name, client argument or attribute.
local Players = game:GetService("Players")
local LIVE_USER_ID = 1970751260 -- CrosseKrabbe11

return function(player: Player): boolean
	return typeof(player) == "Instance" and player:IsA("Player")
		and player.UserId == LIVE_USER_ID and player.Parent == Players
		and Players:GetPlayerByUserId(LIVE_USER_ID) == player
end
