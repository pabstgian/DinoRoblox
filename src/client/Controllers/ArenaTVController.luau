--!nonstrict
-- The arena owns the performance. Neither the TV nor the spectator count
-- controls its clock. Player battles temporarily take the stage.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Device = require(game:GetService("ReplicatedStorage").Shared.Modules.DeviceMode)
local live = script.Parent.Parent:WaitForChild("ArenaLive")
local Exhibition = require(live.Exhibition)
local Crowd = require(live.Crowd)
local CrowdAudio = require(live.CrowdAudio)
local Match = require(live.Match)
local ArenaFx = require(script.Parent.ArenaFxController)
local Sky = require(game:GetService("ReplicatedStorage").Shared.Config.MapLook.SkyWorld)
local player = Players.LocalPlayer
local Controller = {}

-- 22.12.2026 (Wunsch des Nutzers): Die vier Arenen der Drachenwelt haben denselben Schaukampf mit Drachen. Mitte =
-- Kampfboden aus DragonArenaService/Builder; die echten Stationen (Kampf-Pult) baut der Server beim ersten Besuch.
local function nearestSky(camera)
	local world = workspace:FindFirstChild(Sky.folderName)
	if not world then return end
	for _, set in world:GetChildren() do
		local origin = set:GetAttribute("Origin")
		local arena = set:FindFirstChild("Arena")
		if typeof(origin) ~= "Vector3" or not arena or not arena:FindFirstChild("Boden") then continue end
		local center = origin + Vector3.new(0,-39.6,214 + Sky.arenaShift)
		if (camera.CFrame.Position-center).Magnitude < 550 then
			local stations = workspace:FindFirstChild("DrachenweltStationen")
			local island = stations and stations:FindFirstChild(set.Name)
			local battle = island and island:FindFirstChild("Battle")
			return arena,center,battle and battle:FindFirstChild("Display"),set:GetAttribute("Age")
		end
	end
end

local function nearest()
	local map = workspace:FindFirstChild("MapNeu")
	local camera = workspace.CurrentCamera
	if not map or not camera then return end
	for _, age in map:GetChildren() do
		local arena = age:FindFirstChild("Arena")
		local marker = arena and arena:FindFirstChild("Marker")
		local point = marker and marker:FindFirstChild("ArenaCenter")
		if point and (camera.CFrame.Position-point.Position).Magnitude < 550 then
			local lobby = age:FindFirstChild("Lobby")
			local stations = lobby and lobby:FindFirstChild("Stations")
			local battle = stations and stations:FindFirstChild("Battle")
			local terminal = battle and battle:FindFirstChild("Display")
			return arena,point.Position - Vector3.yAxis * 2.82,terminal
		end
	end
	return nearestSky(camera)
end

local seed = 37
for i=1,#game.JobId do seed = (seed*31+game.JobId:byte(i)) % 10000019 end
local show, crowd, sound, board, current, match, shrine, shrinePart
local tv, tvPart -- HP-Anzeige über dem Kampf-Pult (ArenaLive/TerminalTv, 22.12.2026)
local nextCheck, lastClock, retry = 0,0,0

local function clearCrowd()
	if board then board:destroy() board=nil end
	if sound then sound:destroy() sound=nil end
	if crowd then crowd:destroy() crowd=nil end
	current = nil
end

local function stop()
	if show then
		if show.land then ArenaFx.setArenaType(show.land,nil) end
		show:destroy()
		show=nil
	end
	clearCrowd()
end

local function refresh(now, lite)
	local arena,center,terminal,dragonAge = nearest()
	match = Match.sample(now)
	if shrinePart ~= terminal or (shrinePart and not shrine) then
		if shrine then shrine:Destroy() shrine=nil end
		shrinePart = terminal
		if terminal and live:FindFirstChild("Shrine") then
			shrine = require(live.Shrine).new(terminal)
		end
	end
	if tvPart ~= terminal then
		if tv then tv:destroy() tv=nil end
		tvPart = terminal
		if terminal and live:FindFirstChild("TerminalTv") then
			tv = require(live.TerminalTv).new(terminal)
		end
	end
	if match or player:GetAttribute("InBattle") or player:GetAttribute("BattleViewOpen")
		or (arena and arena:GetAttribute("FightActive")) then
		arena = nil
	end
	if show and (show.arena ~= arena or show.lite ~= lite) then stop() end
	if arena and not show then
		local age = arena.Parent.Name
		-- A new server starts at the opening exchange. Late joiners seek to
		-- its current pose, even if they approach from a different lobby.
		local epoch = workspace:GetAttribute("ArenaShowEpoch")
		if typeof(epoch) ~= "number" then return end
		show = Exhibition.new(arena,center,seed,lite,epoch,dragonAge)
		if not dragonAge and arena:GetAttribute("ArenaType") ~= "Land" then
			show.land = age
			ArenaFx.setArenaType(age,"Land")
		end
	end
	if show then show:refresh() end
end

local function update()
	local now = workspace:GetServerTimeNow()
	if now < retry then return end
	local lite = Device.isPhone()
	if now >= nextCheck or match then
		nextCheck = now + 0.12
		refresh(now,lite)
	end
	if lite and now-lastClock < 1/34 then return end
	lastClock = now
	local data = if show then show:step(now) else match
	if tv then
		-- eigener Schutz: ein Fehler hier darf den Schaukampf nicht anhalten
		local ok,err = pcall(tv.step,tv,data,now)
		if not ok then
			warn("[ArenaLive] TerminalTv: ",err)
			tv:destroy()
			tv = nil
		end
	end
	Crowd.sweep(crowd)
	if not data then
		if current then clearCrowd() end
		return
	end
	if not current or current.arena ~= data.arena or current.seed ~= data.seed or crowd.lite ~= lite then
		clearCrowd()
		crowd = Crowd.new(data.arena,data.center,data.seed,lite,data.homeColor,data.awayColor,data.homeId,data.awayId)
		sound = CrowdAudio.new(crowd.folder,data.center)
		if not show and live:FindFirstChild("MatchBoard") then
			board = require(live.MatchBoard).new(data.arena,data.center)
		end
		current = data
	end
	crowd:step(now,data.intensity,data.focus,data.reaction,data.side)
	sound:step(now,data.intensity,data.reaction,data.boss)
	if board then board:step(data,now) end
end

function Controller:Start()
	player:WaitForChild("PlayerGui")
	local busy = false
	RunService.PreSimulation:Connect(function()
		if busy then return end
		busy = true
		local ok,err = xpcall(update,debug.traceback)
		if not ok then
			retry = workspace:GetServerTimeNow()+3
			warn("[ArenaLive] ",err)
			pcall(stop)
		end
		busy = false
	end)
end
return Controller
