--!strict
--[[
	SeaReleaseGuard – entfernt die Unterwasserwelt beim Serverstart, solange sie nicht freigegeben ist (Config/SeaRelease).
	Eigenes Script und kein Service, damit es sofort läuft und nicht erst nach dem Kartenbau. In Studio bleibt alles stehen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local world = Workspace:FindFirstChild("Unterwasserwelt")
local ok, available = pcall(function(): boolean
	local Release = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SeaRelease") :: ModuleScript) :: any
	return Release.available()
end)
if world and not (ok and available == true) then
	world:Destroy()
end
