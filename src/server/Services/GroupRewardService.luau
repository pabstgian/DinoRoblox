--!strict
--[[
	GroupRewardService – Gruppen-Board in der Lobby (13.12.2026, Idee #29 in docs/RETENTION_IDEEN.md, Wunsch des
	Nutzers). Werte: Config/Group.luau.

	Belohnung NUR für den Beitritt zur Roblox-Gruppe Group.groupId, EINMAL pro Spieler (profile.extra.GroupReward).
	Likes/Favoriten bringen nichts (nicht prüfbar, gegen die Roblox-Regeln); das Board ruft nur dazu auf.

	Ablauf:
	  1. Spieler löst den ProximityPrompt am Board aus (Tag Group.promptTag) oder der Client ruft Claim auf.
	  2. Server prüft: Gruppen-ID eingetragen, noch nicht abgeholt, Mitglied (Player:IsInGroupAsync; ist der
	     Server-Cache noch "nein", zusätzlich GroupService:GetGroupsAsync).
	  3. Mitglied: erst merken (Data.update), dann vergeben (PlaytimeService.grantRewards, Rest ins Abhol-Fach).
	     Kein Mitglied: Event "Join" an den Client, der zeigt den Beitritts-Dialog von Roblox
	     (GroupService:PromptJoinAsync) und ruft danach Claim auf.

	Remotes (System "GroupReward"):
	  Func  GetState ()  -> { enabled, ready, claimed }
	  Func  Claim ()     -> { ok, code?, message?, state }
	  Event Join         Server -> Client: (groupId, message)  – Beitritts-Dialog zeigen
	  Event Result       Server -> Client: { ok, code?, message?, state }  – Antwort auf den Prompt am Board
]]

local CollectionService = game:GetService("CollectionService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Group: any = require(Shared:WaitForChild("Config"):WaitForChild("Group") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Eggs: any = require(Shared:WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript)
local Monetization: any = require(Shared:WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local SYSTEM = "GroupReward"
local EXTRA_KEY = "GroupReward"
local T = Group.texts

local GroupRewardService = {}
local remotes: { [string]: any } = {}
local busy: { [Player]: boolean } = {}

local function groupId(): number
	local id = tonumber(Group.groupId)
	return if id and id > 0 then math.floor(id) else 0
end

local function claimedOf(profile: any): boolean
	local extra = if type(profile) == "table" then profile.extra else nil
	local record = if type(extra) == "table" then extra[EXTRA_KEY] else nil
	return type(record) == "table" and record.claimedAt ~= nil
end

local function stateOf(player: Player)
	local profile = Data.getProfile(player)
	return {
		enabled = Group.enabled == true and profile ~= nil,
		ready = groupId() > 0,
		claimed = claimedOf(profile),
	}
end

local function reply(player: Player, ok: boolean, code: string?, message: string?)
	return {
		ok = ok,
		code = code,
		message = message or (if code then T[code] or T.failed else nil),
		state = stateOf(player),
	}
end

--- Mitglied der Gruppe? Wartet (Web-Anfrage). Server-Cache: nach einem Beitritt im Spiel kann IsInGroupAsync noch
--- "nein" sagen, deshalb zusätzlich die Gruppenliste des Spielers.
local function isMember(player: Player, id: number): boolean
	local ok, result = pcall(function()
		return player:IsInGroupAsync(id)
	end)
	if ok and result == true then
		return true
	end
	local okList, groups = pcall(function()
		return GroupService:GetGroupsAsync(player.UserId)
	end)
	if okList and type(groups) == "table" then
		for _, info in groups do
			if type(info) == "table" and tonumber(info.Id) == id then
				return true
			end
		end
	end
	return false
end

local MAX_AMOUNT = 1e12 -- Grenze von PlaytimeService.grantRewards

--- 20.12.2026: Belohnung für diesen Spieler ausrechnen (percent, eggs; Config/Group.rewards). Wartet nie.
--- 21.12.2026: Mengen in Münzen und Fossilien; in der Drachenwelt rechnet PlaytimeService sie in Scales und Crystals um.
local function rewardsFor(player: Player): { any }
	local profile = Data.getProfile(player)
	local list = {}
	for _, raw in Group.rewards do
		local reward = table.clone(raw)
		if raw.kind == "Coins" or raw.kind == "Currency" then
			local have = if raw.kind == "Coins" then Data.getCoins(player) else Data.getCurrency(player)
			local worldFactor = Dragons.scaled(player, 1, if raw.kind == "Coins" then "Coins" else "Fossils")
			local amount = math.max(raw.amount, (tonumber(have) or 0) / worldFactor * (raw.percent or 0) / 100)
			if raw.eggs then
				local ok, price = pcall(function()
					return Eggs.prices[Eggs.highestOpenAge(Dragons.progressFor(player, profile))][Monetization.coinsEggSlot or 4]
				end)
				if ok and type(price) == "number" then
					amount = math.max(amount, raw.eggs * price)
				end
			end
			reward.amount = math.clamp(math.floor(amount), 1, MAX_AMOUNT)
			reward.text = string.gsub(raw.text, "{amount}", Dragons.amountText(reward.amount * worldFactor))
			reward.percent, reward.eggs = nil, nil
		end
		table.insert(list, reward)
	end
	return list
end

--- fromPrompt = true: am Board ausgelöst (kein Mitglied -> Beitritts-Dialog). Wartet (Gruppen-Abfrage).
local function claim(player: Player, fromPrompt: boolean)
	local state = stateOf(player)
	if not state.enabled then
		return reply(player, false, "failed")
	elseif not state.ready then
		return reply(player, false, "notReady")
	elseif state.claimed then
		return reply(player, false, "alreadyClaimed")
	end
	local id = groupId()
	if not isMember(player, id) then
		if fromPrompt and remotes.Join then
			remotes.Join:FireClient(player, id, T.notInGroup)
		end
		return reply(player, false, if fromPrompt then "notInGroup" else "stillNotInGroup")
	end
	if player.Parent ~= Players then
		return reply(player, false, "failed")
	end
	-- Erst merken (wartet nicht): zwei gleichzeitige Aufrufe können nicht beide durchkommen.
	local okUpdate, marked = Data.update(player, function(profile: any)
		if claimedOf(profile) then
			return false
		end
		if type(profile.extra) ~= "table" then
			profile.extra = {}
		end
		profile.extra[EXTRA_KEY] = { claimedAt = os.time(), groupId = id }
		return true
	end)
	if not okUpdate or marked ~= true then
		return reply(player, false, "alreadyClaimed")
	end
	local rewards = rewardsFor(player)
	local PlaytimeService: any = require(script.Parent:WaitForChild("PlaytimeService") :: ModuleScript)
	local okGrant, granted, detail = pcall(PlaytimeService.grantRewards, player, rewards, T.label)
	if not okGrant or granted ~= true then
		warn(`[GroupReward] für {player.Name} nicht vergeben: {tostring(if okGrant then detail else granted)}`)
		Data.update(player, function(profile: any)
			if type(profile.extra) == "table" then
				profile.extra[EXTRA_KEY] = nil
			end
		end)
		return reply(player, false, "failed")
	end
	local result: any = reply(player, true, nil, T.done)
	for _, reward in rewards do -- echte Mengen (Drachenwelt: Scales und Crystals), für das Belohnungs-Fenster
		if reward.kind == "Coins" or reward.kind == "Currency" then
			reward.amount = Dragons.scaled(player, reward.amount, if reward.kind == "Coins" then "Coins" else "Fossils")
		end
	end
	result.rewards = rewards
	return result
end

--- Gegen Doppelklicks und gleichzeitige Gruppen-Abfragen: ein Abholen pro Spieler auf einmal.
local function guardedClaim(player: Player, fromPrompt: boolean)
	if busy[player] or not Net.rateLimit(player, "GroupReward.Claim", 0.5) then
		return nil
	end
	busy[player] = true
	local ok, result = pcall(claim, player, fromPrompt)
	busy[player] = nil
	if ok then
		return result
	end
	warn(`[GroupReward] Claim: {result}`)
	return { ok = false, code = "failed", message = T.failed }
end

local function hookPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Triggered:Connect(function(player: Player)
		local result = guardedClaim(player, true)
		if result and remotes.Result and player.Parent == Players then
			remotes.Result:FireClient(player, result)
		end
	end)
end

--- Board-Vorlage (ServerStorage.<Group.board.template>) in die Lobby jedes Zeitalters stellen (Ordner
--- Workspace.GroupBoards). Lage aus Group.board: pos relativ zum Nullpunkt des Zeitalters, face im Uhrzeigersinn ab
--- Norden. Wartet, bis MapService die Map gebaut hat. Ohne Vorlage oder Map: kein Board (Warnung).
-- Bodenhöhe unter dem Board: höchster Treffer auf der Map (Workspace.MapNeu) unter Mitte, Pfosten und Stand,
-- damit nichts im Boden steckt. 19.12.2026: Was höher als 1,5 Studs ist (Statue, Zelt), zählt nicht als Boden. nil = kein Boden gefunden (dann gilt Group.board.floorY).
local function floorHeight(pos: Vector3, dir: Vector3): number?
	local mapFolder = Workspace:FindFirstChild("MapNeu")
	local params = RaycastParams.new()
	if mapFolder then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { mapFolder, Workspace.Terrain }
	else
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {}
	end
	local right = dir:Cross(Vector3.yAxis)
	local best: number? = nil
	for _, off in { { 0, 0 }, { -9, 0 }, { 9, 0 }, { 0, 2.5 }, { 0, -1.5 }, { -9, 1.5 }, { 9, 1.5 } } do
		local p = pos + right * off[1] + dir * off[2]
		local hit = Workspace:Raycast(Vector3.new(p.X, pos.Y + 40, p.Z), Vector3.new(0, -140, 0), params)
		if hit and hit.Position.Y < pos.Y + 1.5 and (best == nil or hit.Position.Y > (best :: number)) then
			best = hit.Position.Y
		end
	end
	return best
end

local function placeBoards()
	local spec = Group.board
	local template = if type(spec) == "table" then ServerStorage:FindFirstChild(spec.template) else nil
	if template == nil then
		warn("[GroupReward] Board-Vorlage fehlt in ServerStorage – kein Board in der Lobby.")
		return
	end
	local mapModule = script.Parent:FindFirstChild("MapService")
	local okMap, MapService = pcall(require, mapModule)
	if not okMap or type(MapService) ~= "table" or type(MapService.isBuilt) ~= "function" then
		warn("[GroupReward] MapService fehlt – kein Board in der Lobby.")
		return
	end
	for _ = 1, 240 do
		if MapService.isBuilt() then
			break
		end
		task.wait(0.5)
	end
	if not MapService.isBuilt() then
		warn("[GroupReward] Map nicht gebaut – kein Board in der Lobby.")
		return
	end
	local Map: any = require(Shared:WaitForChild("Config"):WaitForChild("Map") :: ModuleScript)
	local folder = Workspace:FindFirstChild("GroupBoards") or Instance.new("Folder")
	folder.Name = "GroupBoards"
	-- 13.12.2026: Der Pivot der Vorlage liegt in der Mitte der Tafel (8 Studs über dem Fuss), nicht am Boden. Ohne
	-- diesen Abstand steckte das Board halb im Boden. Abstand = Pivot bis Unterkante der Vorlage (Drehung um die
	-- Hochachse ändert ihn nicht).
	local templateBox, templateSize = template:GetBoundingBox()
	local footLift = template:GetPivot().Position.Y - (templateBox.Position.Y - templateSize.Y / 2)
	for _, age in Map.ages do
		local own = spec.ages and spec.ages[age.id] or {}
		local at = own.pos or spec.pos
		local angle = math.rad(tonumber(own.face or spec.face) or 0)
		local dir = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		local origin = MapService.getAgeOrigin(age.id)
		local pos = origin + Vector3.new(at[1], tonumber(spec.floorY) or 0, at[2])
		pos = Vector3.new(pos.X, floorHeight(pos, dir) or pos.Y, pos.Z)
		local board = template:Clone()
		board.Name = "GroupBoard_" .. age.id
		-- 13.12.2026 (Wunsch des Nutzers): Der Stein-Block "Stand" vor der Tafel soll weg sein. Er trägt den
		-- ProximityPrompt, darum bleibt er als unsichtbarer Halter stehen (kein Zusammenstoss, kein Schatten).
		local stand = board:FindFirstChild("Stand")
		if stand and stand:IsA("BasePart") then
			stand.Transparency = 1
			stand.CanCollide = false
			stand.CastShadow = false
			for _, d in stand:GetDescendants() do
				if d:IsA("Decal") or d:IsA("Texture") then
					d.Transparency = 1
				end
			end
		end
		local pivot = pos + Vector3.new(0, footLift, 0)
		board:PivotTo(CFrame.lookAt(pivot, pivot + dir))
		board.Parent = folder
	end
	folder.Parent = Workspace
end

function GroupRewardService:Init()
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Claim = Net.func(SYSTEM, "Claim")
	remotes.Join = Net.event(SYSTEM, "Join")
	remotes.Result = Net.event(SYSTEM, "Result")
end

function GroupRewardService:Start()
	remotes.GetState.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "GroupReward.GetState", 2) then
			return nil
		end
		return stateOf(player)
	end
	remotes.Claim.OnServerInvoke = function(player: Player)
		return guardedClaim(player, false) or { ok = false, code = "failed", message = T.failed }
	end
	for _, prompt in CollectionService:GetTagged(Group.promptTag) do
		hookPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal(Group.promptTag):Connect(hookPrompt)
	task.spawn(function()
		local ok, err = pcall(placeBoards)
		if not ok then
			warn(`[GroupReward] Board aufstellen: {err}`)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		busy[player] = nil
	end)
	if groupId() == 0 then
		print("[GroupReward] Config/Group.groupId ist 0 – Board zeigt 'bald', Abholen ist aus.")
	end
end

return GroupRewardService
