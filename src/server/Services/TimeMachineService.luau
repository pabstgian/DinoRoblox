--!strict
--[[
	TimeMachineService – Zeitmaschine im Zeitalter-Portal -> Drachenwelt (17.12.2026, Wunsch des Nutzers).
	Werte und Texte: ReplicatedStorage.Shared.Config.TimeMachine. Modell/Optik: Client (Controllers/TimeMachineController).

	21.12.2026 (Wunsch des Nutzers): Die Zeitmaschine steht nicht mehr fest auf dem Sockel. Man wählt am Reise-Schild eine
	Drachenwelt (Services/TravelMenuService), dann baut sie sich auf. Dieser Dienst sagt, ob sie offen ist (getState),
	und macht die Reise (travel). Zurück geht es über das gleiche Schild auf der Insel.

	Ablauf:
	  - Attribut TimeMachine: "hidden" = Rebirths fehlen, "locked" = nur der letzte Boss fehlt, "open".
	  - travel(player, ageId): Insel über dem Zeitalter (Config/MapLook/SkyWorld sets), beim ersten Mal mit Kamerafahrt.
	  - Absturz unter die Insel -> zurück auf die Insel.
	  - Tod in der Drachenwelt: RespawnLocation bleibt die Lobby, Attribut InDrachenwelt wird gelöscht.

	Spieler-Attribute (Server setzt): TimeMachine ("hidden"/"locked"/"open"), InDrachenwelt (Set-ID oder nil).
	Alles wird hier geprüft (Rebirths, Boss, Kampf/Handel, Abstand, Sperrzeit); der Client zeigt nur an.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Dragons: any = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript)

local mapFolder = script.Parent:WaitForChild("MapService")
local Travel: any = require(mapFolder:WaitForChild("Travel") :: ModuleScript)
local Teleport: any = require(mapFolder:WaitForChild("Teleport") :: ModuleScript)

local TimeMachineService = {}

local ATTR_STATE: string = Cfg.attributes.state
local ATTR_WORLD: string = Cfg.attributes.world

local ATTR_TRIP: string = Cfg.attributes.trip
local PlayerData: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local lastNotice: { [Player]: number } = {}
local tripSeen: { [Player]: boolean } = {} -- Kamerafahrt in dieser Sitzung gesehen (falls Speichern scheitert)
local notice: RemoteEvent? = nil

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function fill(text: string, values: { [string]: string }): string
	return (string.gsub(text, "{(%w+)}", function(key: string)
		return values[key] or ("{" .. key .. "}")
	end))
end

local function service(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function tell(player: Player, message: string, denied: boolean?, quiet: boolean?)
	local now = os.clock()
	if quiet and now - (lastNotice[player] or 0) < 4 then
		return
	end
	lastNotice[player] = now
	if notice and player.Parent then
		notice:FireClient(player, { message = message, zone = "Travel", denied = denied })
	end
end

local function rebirthsOf(player: Player): number
	return tonumber(player:GetAttribute("Rebirths")) or 0
end

local function bossBeaten(player: Player): boolean
	local ages = service("AgeService")
	if ages == nil or type(ages.getProgress) ~= "function" then
		return false
	end
	local ok, progress = pcall(ages.getProgress, player)
	if not ok or type(progress) ~= "table" then
		return false
	end
	return (tonumber(progress[Cfg.bossAge]) or 0) >= Cfg.bossStep
end

--- "hidden" (zu wenig Rebirths), "locked" (letzter Boss fehlt) oder "open".
function TimeMachineService.getState(player: Player): string
	if rebirthsOf(player) < Cfg.requiredRebirths then
		return "hidden"
	end
	return if bossBeaten(player) then "open" else "locked"
end

function TimeMachineService.refresh(player: Player)
	if player.Parent then
		player:SetAttribute(ATTR_STATE, TimeMachineService.getState(player))
	end
end

--- Drachenwelt-Set über einem Zeitalter: (Set-ID, Welt-Nullpunkt der Insel = Mitte Lobby-Platz, Bodenhöhe).
local function setFor(ageId: string): (string?, Vector3?)
	for _, set in Sky.sets do
		if set.age == ageId then
			return set.id, Map.getAgeOrigin(ageId, false) + Vector3.new(0, set.height, 0)
		end
	end
	return nil, nil
end

local function landingOf(origin: Vector3): CFrame
	local l = Cfg.landing
	local pos = origin + Vector3.new(l[1], l[2], l[3])
	return CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
end

---------------------------------------------------------------------------
-- Reisen
---------------------------------------------------------------------------

--- "Welcome to the Crystal World!" (21.12.2026: jede Drachenwelt hat ihren Namen)
local function welcome(setId: string): string
	return fill(Cfg.text.welcome, { world = Cfg.trip.sets[setId] or Cfg.trip.text.world })
end

--- In die Drachenwelt über `ageId`. Rückgabe true, wenn versetzt.
function TimeMachineService.travelToSky(player: Player, ageId: string, quiet: boolean?): boolean
	local setId, origin = setFor(ageId)
	if setId == nil or origin == nil then
		return false
	end
	if Teleport.to(player, landingOf(origin)) then
		if Dragons.live and player:GetAttribute("Age") ~= ageId then
			Travel.setAge(player, ageId) -- Trainer und Eier prüfen das Zeitalter der Insel
		end
		player:SetAttribute(ATTR_WORLD, setId)
		player:SetAttribute("DrachenweltAge", ageId)
		-- 19.12.2026: echte Stationen (Eier, Fusion, Tafeln, Park, Kampf) beim ersten Besuch bauen
		local arena = service("DragonArenaService")
		if arena and type(arena.ensure) == "function" then
			arena.ensure(setId)
		end
		if not quiet then
			tell(player, welcome(setId), false)
		end
		return true
	end
	return false
end

--- Kamerafahrt schon einmal gesehen? (Spielstand: profile.tutorial.flags)
local function hasSeenTrip(player: Player): boolean
	if tripSeen[player] then
		return true
	end
	local profile = PlayerData.getProfile(player)
	local flags = if profile and profile.tutorial then profile.tutorial.flags else nil
	return type(flags) == "table" and flags[Cfg.trip.seenFlag] == true
end

--- The server-side test console clears the saved flag and calls this to allow a same-session replay.
function TimeMachineService.clearTripCache(player: Player)
	tripSeen[player] = nil
end

local function markTripSeen(player: Player)
	tripSeen[player] = true
	local ok, err = PlayerData.setTutorialFlag(player, Cfg.trip.seenFlag, true)
	if not ok then
		warn("[TimeMachine] Kamerafahrt nicht als gesehen gespeichert: " .. tostring(err))
	end
end

--- 19.12.2026 (Wunsch des Nutzers): Reise mit Kamerafahrt, nur beim allerersten Mal. Attribut Zeitreise = Set-ID startet sie beim Client
--- (TimeMachineController/Reise), versetzt wird erst nach trip.jumpAfter. Vorher wird alles nochmals geprüft.
--- Aufrufer: TravelMenuService (hat Sperre, Kampf und Handel schon geprüft).
function TimeMachineService.travel(player: Player, ageId: string)
	local trip = Cfg.trip
	local setId = setFor(ageId)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local lib = ReplicatedStorage:FindFirstChild(trip.models)
	local ready = setId ~= nil and lib ~= nil and humanoid ~= nil and not hasSeenTrip(player)
	if ready then
		for _, name in trip.needs do
			ready = ready and (lib :: Instance):FindFirstChild(name) ~= nil
		end
	end
	if not ready then
		TimeMachineService.travelToSky(player, ageId)
		return
	end
	player:SetAttribute(ATTR_TRIP, setId)
	task.delay(trip.jumpAfter, function()
		if player.Parent == nil or player:GetAttribute(ATTR_TRIP) ~= setId then
			return
		end
		local same = player.Character == character and (humanoid :: Humanoid).Health > 0
		local busy = Teleport.isBusy(player)
		if not same or busy or not TimeMachineService.travelToSky(player, ageId, true) then
			player:SetAttribute(ATTR_TRIP, nil)
			if busy then
				tell(player, Cfg.text.busy, true)
			end
			return
		end
		markTripSeen(player)
		task.wait(trip.length - trip.jumpAfter)
		if player.Parent and player:GetAttribute(ATTR_TRIP) == setId then
			player:SetAttribute(ATTR_TRIP, nil)
			tell(player, welcome(setId :: string), false)
		end
	end)
end

---------------------------------------------------------------------------
-- Absturz-Schutz
---------------------------------------------------------------------------

local function watchFalls()
	while true do
		task.wait(Cfg.checkEvery)
		for _, player in Players:GetPlayers() do
			local setId = player:GetAttribute(ATTR_WORLD)
			local ageId = player:GetAttribute("DrachenweltAge")
			-- 21.12.2026: im Drachen-Park (ParkService, Attribut ParkThema) bleibt man in der Drachenwelt
			if type(setId) == "string" and type(ageId) == "string" and player:GetAttribute("ParkThema") == nil then
				local _, root = Teleport.characterParts(player)
				local _, origin = setFor(ageId)
				-- 19.12.2026: der Kampfboden der Drachenarena liegt 40 unter dem Platz (fallBelow muss darunter bleiben).
				-- Wer anders weggereist ist (Park, Rebirth, Zeitalter-Wechsel), ist weit weg: nur Attribute löschen,
				-- sonst holte der Absturz-Schutz ihn zurück auf die Insel.
				local away = if root and origin then root.Position - origin else Vector3.zero
				if root and origin and (Vector3.new(away.X, 0, away.Z).Magnitude > 900 or away.Y < -400) then
					player:SetAttribute(ATTR_WORLD, nil)
					player:SetAttribute("DrachenweltAge", nil)
				elseif root and origin and away.Y < -Cfg.fallBelow then
					if Teleport.to(player, landingOf(origin)) then
						tell(player, Cfg.text.fallen, false)
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function TimeMachineService:Start()
	notice = Net.event("Lobby", "Notice")
	local function onPlayer(player: Player)
		TimeMachineService.refresh(player)
		player:GetAttributeChangedSignal("Rebirths"):Connect(function()
			TimeMachineService.refresh(player)
		end)
		player:GetAttributeChangedSignal("AgeProgress"):Connect(function()
			TimeMachineService.refresh(player)
		end)
		player.CharacterAdded:Connect(function()
			-- neue Figur erscheint in der Lobby (RespawnLocation): nicht mehr in der Drachenwelt
			player:SetAttribute(ATTR_WORLD, nil)
			player:SetAttribute("DrachenweltAge", nil)
			player:SetAttribute(ATTR_TRIP, nil)
		end)
	end
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastNotice[player] = nil
		tripSeen[player] = nil
	end)
	task.spawn(watchFalls)
end

return TimeMachineService
