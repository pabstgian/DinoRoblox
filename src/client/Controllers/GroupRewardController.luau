--!nonstrict
--[[
	GroupRewardController – Gruppen-Board in der Lobby (13.12.2026, Idee #29, Server: GroupRewardService,
	Werte: Config/Group).

	- Antwort auf den Prompt am Board (Remote GroupReward.Result) als Meldung zeigen.
	- Kein Mitglied (Remote GroupReward.Join): Beitritts-Dialog von Roblox (GroupService:PromptJoinAsync). Tritt der
	  Spieler bei (oder war schon drin), gleich GroupReward.Claim aufrufen. Der Server prüft die Mitgliedschaft selbst.
	- Schon abgeholt: Text des Prompts am Board auf "Schon abgeholt" (nur bei diesem Spieler).
]]

local CollectionService = game:GetService("CollectionService")
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Group: any = require(Shared:WaitForChild("Config"):WaitForChild("Group") :: ModuleScript)
local OldKit: any = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)

local SYSTEM = "GroupReward"
local T = Group.texts

local GroupRewardController = {}

local claimed = false
local prompting = false

local function toast(text: string?, kind: string?)
	if type(text) == "string" and text ~= "" then
		pcall(OldKit.toast, text, kind or "info", 5)
	end
end

local function styleBoardPrompts()
	for _, prompt in CollectionService:GetTagged(Group.promptTag) do
		if prompt:IsA("ProximityPrompt") then
			prompt.ActionText = if claimed then T.promptClaimed else T.promptAction
		end
	end
end

local function applyState(state)
	if type(state) == "table" then
		claimed = state.claimed == true
		styleBoardPrompts()
	end
end

local function showResult(result)
	if type(result) ~= "table" then
		return
	end
	applyState(result.state)
	-- "notInGroup": der Beitritts-Dialog folgt (Join), keine zweite Meldung
	if result.code == "notInGroup" then
		return
	end
	-- 13.12.2026: Belohnungs-Fenster im neuen Stil (UIStyle Kit.reward) statt Meldung
	if result.ok then
		local shown = pcall(function()
			local StyleKit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
			StyleKit.reward({ title = "GROUP REWARD!", icon = "friend", rewards = result.rewards or Group.rewards, text = result.message })
		end)
		if shown then
			return
		end
	end
	toast(result.message, if result.ok then "success" elseif result.code == "alreadyClaimed" then "info" else "warning")
end

local function promptJoin(groupId: number, message: string?)
	if prompting or type(groupId) ~= "number" or groupId <= 0 then
		return
	end
	prompting = true
	toast(message, "info")
	local ok, status = pcall(function()
		return GroupService:PromptJoinAsync(groupId)
	end)
	prompting = false
	if not ok then
		warn(`[GroupReward] PromptJoinAsync: {status}`)
		return
	end
	if status == Enum.GroupMembershipStatus.Joined or status == Enum.GroupMembershipStatus.AlreadyMember then
		local okClaim, result = pcall(function()
			return Net.func(SYSTEM, "Claim"):InvokeServer()
		end)
		if okClaim then
			showResult(result)
		end
	end
end

function GroupRewardController:Start()
	local okResult, resultEvent = pcall(Net.event, SYSTEM, "Result")
	local okJoin, joinEvent = pcall(Net.event, SYSTEM, "Join")
	if not okResult or not okJoin then
		warn("[GroupReward] Remotes fehlen (Dienst nicht da?)")
		return
	end
	resultEvent.OnClientEvent:Connect(showResult)
	joinEvent.OnClientEvent:Connect(function(groupId, message)
		task.spawn(promptJoin, groupId, message)
	end)
	CollectionService:GetInstanceAddedSignal(Group.promptTag):Connect(function()
		task.defer(styleBoardPrompts)
	end)
	local ok, state = pcall(function()
		return Net.func(SYSTEM, "GetState"):InvokeServer()
	end)
	if ok then
		applyState(state)
	end
end

return GroupRewardController
