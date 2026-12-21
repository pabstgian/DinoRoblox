--!strict
--[[
	TimeMachineService – Zeitmaschine im Zeitalter-Portal -> Drachenwelt (17.12.2026, Wunsch des Nutzers).
	Werte und Texte: ReplicatedStorage.Shared.Config.TimeMachine. Modell/Optik: Client (Controllers/TimeMachineController).

	Ablauf:
	  - Ab Config.requiredRebirths Rebirths (Spieler-Attribut Rebirths, RebirthService) ist das Portal in der Mitte
	    jeder Lobby für diesen Spieler eine Zeitmaschine, sobald auch der letzte Boss besiegt ist (Attribut
	    TimeMachine = "open"; "locked" = nur der Boss fehlt, "hidden" = Rebirths fehlen: normales Portal).
	  - "open" erst, wenn im laufenden Durchgang der letzte Boss besiegt ist (AgeService.getProgress()[bossAge] >=
	    bossStep). Dann bringt Hineinlaufen (TravelTrigger des Portals, Haken Travel.setTouchHook) auf die
	    Drachenwelt-Insel über dem Zeitalter des Portals (Config/MapLook/SkyWorld sets).
	  - "locked": das Portal reist wie bisher ins nächste Zeitalter (Travel), die Drachenwelt bleibt zu.
	  - Rückweg: in das Portal in der Mitte der Insel laufen (unsichtbare Kugel, hier gebaut, nur zur Laufzeit, Ordner
	    Workspace.ZeitmaschineRueckweg) ->
	    Spawn des Zeitalters (Travel.teleportToAge). Absturz unter die Insel -> zurück auf die Insel.
	  - Tod in der Drachenwelt: RespawnLocation bleibt die Lobby, Attribut InDrachenwelt wird gelöscht.

	Spieler-Attribute (Server setzt): TimeMachine ("hidden"/"locked"/"open"), InDrachenwelt (Set-ID oder nil).
	Alles wird hier geprüft (Rebirths, Boss, Kampf/Handel, Abstand, Sperrzeit); der Client zeigt nur an.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local Sky: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Dragons: any = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript)
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)

local mapFolder = script.Parent:WaitForChild("MapService")
local Travel: any = require(mapFolder:WaitForChild("Travel") :: ModuleScript)
local Teleport: any = require(mapFolder:WaitForChild("Teleport") :: ModuleScript)

local TimeMachineService = {}

local ATTR_STATE: string = Cfg.attributes.state
local ATTR_WORLD: string = Cfg.attributes.world

local ATTR_TRIP: string = Cfg.attributes.trip
local PlayerData: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local lastJump: { [Player]: number } = {}
local lastNotice: { [Player]: number } = {}
local tripSeen: { [Player]: boolean } = {} -- Kamerafahrt in dieser Sitzung gesehen (falls Speichern scheitert)
local notice: RemoteEvent? = nil
local bossName: string = Cfg.bossFallbackName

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
		notice:FireClient(player, { message = message, zone = "AgePortal", denied = denied })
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

--- 19.12.2026: was am Portal der Eiszeit noch fehlt (Rebirths oder nur der Boss).
local function missingText(state: string): string
	local text = if state == "hidden" then Cfg.text.rebirthNotice else Cfg.text.lockedNotice
	return fill(text, { boss = bossName, count = tostring(Cfg.requiredRebirths) })
end

function TimeMachineService.refresh(player: Player)
	if player.Parent then
		local state = TimeMachineService.getState(player)
		player:SetAttribute(ATTR_STATE, state)
		-- Schild am Portal (LobbyFxController liest NextAgeHint): nur im letzten Zeitalter, solange etwas fehlt
		local atEnd = player:GetAttribute("Age") == Cfg.bossAge and state ~= "open"
		player:SetAttribute("NextAgeHint", if atEnd then missingText(state) else nil)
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

--- Text "gesperrt" mit Boss-Namen (für Hinweise).
function TimeMachineService.lockedText(): string
	return missingText("locked")
end

---------------------------------------------------------------------------
-- Reisen
---------------------------------------------------------------------------

--- 20.12.2026 (nur mit Config/Dragons.live): Die Inseln öffnen sich der Reihe nach wie die Zeitalter. Ist die Insel über
--- `ageId` noch zu oder ihr Boss schon besiegt, geht es auf die weiteste offene Insel. Sind alle Bosse besiegt: freie Wahl.
local function islandFor(player: Player, ageId: string): string
	if not Dragons.live then
		return ageId
	end
	local progress = Dragons.savedProgress(PlayerData.getProfile(player))
	if Eggs.stepOf(progress, Eggs.ageOrder[#Eggs.ageOrder]) >= Eggs.BOSS_STEP then
		return ageId
	end
	if Eggs.isAgeOpen(progress, ageId) and Eggs.stepOf(progress, ageId) < Eggs.BOSS_STEP then
		return ageId
	end
	return Eggs.highestOpenAge(progress)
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
			tell(player, Cfg.text.welcome, false)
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
local function startTrip(player: Player, ageId: string)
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
			tell(player, Cfg.text.welcome, false)
		end
	end)
end

--- Zurück in die Lobby des Zeitalters unter der Insel.
function TimeMachineService.returnToLobby(player: Player): boolean
	local ageId = player:GetAttribute("DrachenweltAge")
	if type(ageId) ~= "string" then
		ageId = Travel.getAge(player)
	end
	player:SetAttribute(ATTR_WORLD, nil)
	player:SetAttribute("DrachenweltAge", nil)
	if Travel.teleportToAge(player, ageId :: string) then
		tell(player, Cfg.text.back, false)
		return true
	end
	return false
end

--- Haken für Travel: Hineinlaufen ins Zeitalter-Portal. true = erledigt (Travel reist nicht).
local function onPortalTouched(player: Player, zone: Instance?): boolean
	local state = TimeMachineService.getState(player)
	local ageId = if zone then zone:GetAttribute("Age") else nil
	if type(ageId) ~= "string" then
		return false
	end
	if state ~= "open" then
		-- Zeitmaschine noch aus: Travel reist wie bisher (oder meldet die eigene Sperre). Nur am letzten Zeitalter
		-- (kein nächstes) der Hinweis auf den letzten Boss.
		local _, _, target = Travel.canEnterNext(player, ageId)
		if target ~= nil then
			return false
		end
		tell(player, missingText(state), true, true)
		return true
	end
	local now = os.clock()
	if now - (lastJump[player] or 0) < Cfg.cooldownSeconds or player:GetAttribute(ATTR_TRIP) ~= nil then
		return true
	end
	if Teleport.isBusy(player) then
		tell(player, Cfg.text.busy, true, true)
		return true
	end
	lastJump[player] = now
	startTrip(player, islandFor(player, ageId))
	return true
end

---------------------------------------------------------------------------
-- Rück-Portale auf den Inseln (nur zur Laufzeit, nicht gespeichert)
---------------------------------------------------------------------------

local function buildReturnPortals()
	-- eigener Ordner (nicht in Workspace.Drachenwelt: den baut SkyWorldBuilder, das soll ihn nicht stören)
	local old = Workspace:FindFirstChild("ZeitmaschineRueckweg")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "ZeitmaschineRueckweg"
	root.Parent = Workspace
	local rt = Cfg.returnTrigger
	for _, set in Sky.sets do
		local _, origin = setFor(set.age)
		if origin then
			local trigger = Instance.new("Part")
			trigger.Name = "ReturnPortal_" .. set.id
			trigger.Shape = Enum.PartType.Ball
			trigger.Size = Vector3.new(rt.size, rt.size, rt.size)
			trigger.Position = origin + Vector3.new(rt.center[1], rt.center[2], rt.center[3])
			trigger.Anchored = true
			trigger.CanCollide = false
			trigger.CanQuery = false
			trigger.CanTouch = true
			trigger.Transparency = 1
			trigger:SetAttribute("Set", set.id)
			trigger:SetAttribute("Age", set.age)
			local gui = Instance.new("BillboardGui")
			gui.Name = "ReturnLabel"
			gui.Size = UDim2.fromOffset(168, 32)
			gui.StudsOffsetWorldSpace = Vector3.new(0, rt.size / 2 + 9, 0)
			gui.MaxDistance = 160
			gui.LightInfluence = 0
			gui.AlwaysOnTop = false
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.LuckiestGuy
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.Text = Cfg.text.returnLabel
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = Color3.fromRGB(60, 40, 70)
			stroke.Parent = label
			label.Parent = gui
			gui.Parent = trigger
			trigger.Parent = root
			trigger.Touched:Connect(function(hit: BasePart)
				if hit.Name ~= "HumanoidRootPart" then
					return
				end
				local character = hit.Parent
				local player = if character then Players:GetPlayerFromCharacter(character) else nil
				if not player then
					return
				end
				local now = os.clock()
				if now - (lastJump[player] or 0) < Cfg.cooldownSeconds then
					return
				end
				if (hit.Position - trigger.Position).Magnitude > Cfg.maxTriggerDistance then
					return
				end
				lastJump[player] = now
				if player:GetAttribute("DrachenweltAge") == nil then
					player:SetAttribute("DrachenweltAge", set.age)
				end
				TimeMachineService.returnToLobby(player)
			end)
		end
	end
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
			if type(setId) == "string" and type(ageId) == "string" then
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

function TimeMachineService:Init()
	-- Name des letzten Bosses aus Config/Trainers (falls vorhanden)
	local ok, trainers = pcall(function()
		return require(ConfigFolder:WaitForChild("Trainers") :: ModuleScript)
	end)
	if ok and type(trainers) == "table" then
		local found: string? = nil
		local function scan(t: any, depth: number)
			if found or depth > 4 or type(t) ~= "table" then
				return
			end
			if t.id == Cfg.bossId and type(t.name) == "string" then
				found = t.name
				return
			end
			for _, v in t do
				scan(v, depth + 1)
			end
		end
		scan(trainers, 0)
		if found then
			bossName = found
		end
	end
end

function TimeMachineService:Start()
	notice = Net.event("Lobby", "Notice")
	if type(Travel.setTouchHook) == "function" then
		Travel.setTouchHook(function(player: Player, zone: Instance?): boolean
			local okHook, handled = pcall(onPortalTouched, player, zone)
			return okHook and handled == true
		end)
	else
		warn("[TimeMachine] Travel.setTouchHook fehlt: Zeitmaschine kann nicht reisen.")
	end
	buildReturnPortals()

	local function onPlayer(player: Player)
		TimeMachineService.refresh(player)
		player:GetAttributeChangedSignal("Rebirths"):Connect(function()
			TimeMachineService.refresh(player)
		end)
		player:GetAttributeChangedSignal("AgeProgress"):Connect(function()
			TimeMachineService.refresh(player)
		end)
		player:GetAttributeChangedSignal("Age"):Connect(function()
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
		lastJump[player] = nil
		lastNotice[player] = nil
		tripSeen[player] = nil
	end)
	task.spawn(watchFalls)
end

return TimeMachineService
