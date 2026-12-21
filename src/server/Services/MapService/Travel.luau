--!strict
--[[
	Travel – Reisen zwischen den Zeitaltern (nur live). Jedes Zeitalter ist eine Kopie derselben Lobby; das
	Zeitalter-Portal (Zone "AgePortal", Prompt-Attribut LobbyAction = "AgeTravel") führt in die Lobby des nächsten
	Zeitalters.

	Sperre: Die Map kennt keine Anforderung. Sie fragt die Spiellogik über einen Haken:
	    MapService.setAgeGate(function(player, fromAge, toAge): (boolean, string?) ... end)
	true = darf reisen; false + optionaler Hinweis-Text = gesperrt. Ohne Haken gilt Config/Map.luau
	agePortal.openWithoutGate (Standard false = gesperrt). Beim letzten Zeitalter ist das Portal immer zu.
	Ein gesperrtes Portal kann man nicht betreten: Der Server versetzt nicht und schickt den Hinweis
	(Remote Lobby.Notice). Die Barriere am Portal ist in Stufe A ein fester Platzhalter; Stufe B blendet sie pro
	Spieler aus (Spieler-Attribut NextAgeOpen, das Travel.refresh setzt).

	Spieler-Attribute (Server setzt, Client liest):
	  Age          Zeitalter, in dem der Spieler gerade ist (Start: Heim-Zeitalter)
	  NextAgeOpen  true, wenn das Portal seines Zeitalters für ihn offen ist
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript) :: any

local Teleport = require(script.Parent.Teleport)

local Travel = {}

export type Gate = (player: Player, fromAge: string, toAge: string) -> (boolean, string?)

type Deps = {
	config: any,
	getRoot: () -> Instance?,
	getSpawn: (ageId: string) -> SpawnLocation?,
}

local deps: Deps? = nil
local gate: Gate? = nil
local lastTravel: { [Player]: number } = {}

-- 17.12.2026 Zeitmaschine (TimeMachineService): Haken vor dem Hineinlaufen ins Portal.
-- true = erledigt (Travel reist nicht), false = wie bisher.
local touchHook: ((player: Player, zone: Instance?) -> boolean)? = nil
function Travel.setTouchHook(fn: ((player: Player, zone: Instance?) -> boolean)?)
	touchHook = fn
end

--- Haken der Spiellogik setzen (nil = zurück zu agePortal.openWithoutGate).
function Travel.setGate(fn: Gate?)
	gate = fn
	for _, player in Players:GetPlayers() do
		Travel.refresh(player)
	end
end

--- Zeitalter des Spielers (Attribut Age, sonst Heim-Zeitalter).
function Travel.getAge(player: Player): string
	local cfg = if deps then deps.config else nil
	local age = player:GetAttribute("Age")
	if type(age) == "string" and cfg and cfg.getAge(age) then
		return age
	end
	return if cfg then cfg.ages[1].id else ""
end

--- Darf der Spieler vom Zeitalter `fromAge` (Standard: sein aktuelles) ins nächste? Rückgabe: ok, Hinweis, Ziel.
function Travel.canEnterNext(player: Player, fromAge: string?): (boolean, string?, string?)
	local cfg = if deps then deps.config else nil
	if not cfg then
		return false, nil, nil
	end
	local from = fromAge or Travel.getAge(player)
	local target = cfg.nextAge(from)
	if not target then
		return false, cfg.fill(cfg.text.ageLast, { first = cfg.ages[1].name }), nil
	end
	local locked = cfg.fill(cfg.text.ageLocked, { age = target.name })
	if gate then
		local ok, allowed, reason = pcall(gate, player, from, target.id)
		if not ok then
			warn(`[Map] Zeitalter-Haken fehlgeschlagen: {allowed}`)
			return false, locked, target.id
		end
		if allowed == true then
			return true, nil, target.id
		end
		return false, if type(reason) == "string" then reason else locked, target.id
	end
	if cfg.agePortal.openWithoutGate == true then
		return true, nil, target.id
	end
	return false, locked, target.id
end

--- Spieler-Attribut NextAgeOpen neu setzen (z. B. nachdem sich die Anforderung erfüllt hat).
function Travel.refresh(player: Player)
	local ok = Travel.canEnterNext(player)
	player:SetAttribute("NextAgeOpen", ok)
end

--- Spieler in die Lobby eines Zeitalters versetzen (Spawn des Zeitalters) und RespawnLocation umstellen.
--- Für Portal und Spiellogik (z. B. Rebirth -> Heim-Zeitalter). Rückgabe: true, wenn versetzt.
function Travel.teleportToAge(player: Player, ageId: string): boolean
	if not deps then
		return false
	end
	local spawn = deps.getSpawn(ageId)
	if not spawn then
		return false
	end
	player.RespawnLocation = spawn
	player:SetAttribute("Age", ageId)
	Travel.refresh(player)
	local target = spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2 + 3.5, 0)
	if Teleport.characterParts(player) then
		return Teleport.to(player, target)
	end
	-- Ohne Figur: die nächste Figur erscheint am neuen RespawnLocation.
	return true
end

--- 15.12.2026 (Wunsch des Nutzers): Zeitalter setzen OHNE zu teleportieren (Heim-Zeitalter, RespawnLocation, Attribut).
--- Für den Rückweg aus dem Park und das Anmelden: die Figur wird vom Aufrufer versetzt.
function Travel.setAge(player: Player, ageId: string): boolean
	if not deps then
		return false
	end
	local spawn = deps.getSpawn(ageId)
	if not spawn then
		return false
	end
	player.RespawnLocation = spawn
	player:SetAttribute("Age", ageId)
	Travel.refresh(player)
	return true
end

function Travel.start(d: Deps)
	deps = d
	local cfg = d.config
	local notice = Net.event("Lobby", "Notice")

	local function tell(player: Player, message: string, denied: boolean?)
		if player.Parent then
			notice:FireClient(player, { message = message, zone = "AgePortal", denied = denied })
		end
	end

	-- 12.12.2026 (Wunsch des Nutzers: in das Portal laufen statt "Reisen" drücken): gemeinsamer Weg für Prompt
	-- und Hineinlaufen (Teil TravelTrigger, Tag AgeTravelTrigger). quiet = true: Hinweise höchstens alle 4 s.
	local lastDenied: { [Player]: number } = {}
	local function travelFrom(player: Player, model: Instance?, quiet: boolean)
		local now = os.clock()
		if now - (lastTravel[player] or 0) < cfg.agePortal.cooldownSeconds then
			return
		end
		-- Ausgangs-Zeitalter = das des Portals (nicht das Attribut: der Spieler steht davor)
		local fromAge = if model then model:GetAttribute("Age") else nil
		if type(fromAge) ~= "string" then
			return
		end
		local function deny(message: string, denied: boolean?)
			if quiet and now - (lastDenied[player] or 0) < 4 then
				return
			end
			lastDenied[player] = now
			tell(player, message, denied)
		end
		if Teleport.isBusy(player) then
			deny(cfg.text.ageBusy)
			return
		end
		local ok, reason, target = Travel.canEnterNext(player, fromAge)
		if not ok or not target then
			deny(reason or "", true)
			return
		end
		lastTravel[player] = now
		if Travel.teleportToAge(player, target) then
			local def = cfg.getAge(target)
			tell(player, cfg.fill(cfg.text.ageWelcome, { age = if def then def.name else target }), false)
		end
	end

	local function zoneOf(part: Instance): Instance?
		local node = part.Parent
		while node and node ~= workspace do
			if type(node:GetAttribute("Age")) == "string" then
				return node
			end
			node = node.Parent
		end
		return nil
	end

	local function hookTrigger(trigger: Instance)
		if not trigger:IsA("BasePart") then
			return
		end
		(trigger :: BasePart).Touched:Connect(function(hit: BasePart)
			if hit.Name ~= "HumanoidRootPart" then
				return
			end
			local character = hit.Parent
			local player = if character then Players:GetPlayerFromCharacter(character) else nil
			if not player then
				return
			end
			local root = d.getRoot()
			if not root or not trigger:IsDescendantOf(root) then
				return
			end
			-- 17.12.2026 Zeitmaschine (TimeMachineService): erst den Haken fragen
			local zone = zoneOf(trigger)
			if touchHook then
				local okHook, handled = pcall(touchHook, player, zone)
				if okHook and handled == true then
					return
				end
			end
			travelFrom(player, zone, true)
		end)
	end
	for _, trigger in CollectionService:GetTagged("AgeTravelTrigger") do
		hookTrigger(trigger)
	end
	CollectionService:GetInstanceAddedSignal("AgeTravelTrigger"):Connect(hookTrigger)

	local function onTriggered(prompt: ProximityPrompt, player: Player)
		if prompt:GetAttribute("LobbyAction") ~= "AgeTravel" then
			return
		end
		local root = d.getRoot()
		if not root or not prompt:IsDescendantOf(root) then
			return
		end
		local anchor = prompt.Parent
		local _, hrp = Teleport.characterParts(player)
		if not anchor or not anchor:IsA("BasePart") or not hrp then
			return
		end
		if (hrp.Position - anchor.Position).Magnitude > prompt.MaxActivationDistance + cfg.agePortal.serverDistanceSlack then
			return
		end
		if not Net.rateLimit(player, "Map.Travel", 1) then
			return
		end
		travelFrom(player, anchor.Parent, false)
	end

	local function onPlayer(player: Player)
		if player:GetAttribute("Age") == nil then
			player:SetAttribute("Age", cfg.ages[1].id)
		end
		Travel.refresh(player)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
		lastDenied[player] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
end

return Travel
