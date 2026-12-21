--!strict
-- Party selection only. BattleUIController owns the entire fight and its results.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local Raids = script.Parent.Parent:WaitForChild("Raids")
local RaidController = {}

local openLobby: (() -> ())? = nil
local pendingOpen = false

function RaidController.open()
	if openLobby then openLobby() else pendingOpen = true end
end

function RaidController:Start()
	local remote = ReplicatedStorage:WaitForChild("BossRaids") :: RemoteEvent
	local guiRoot = player:WaitForChild("PlayerGui")
	local Lobby = require(Raids:WaitForChild("UiLobby") :: ModuleScript)
	local Kit = require(Raids:WaitForChild("UiKit") :: ModuleScript)
	local Battle = require(script.Parent.BattleUIController)
	local Menu = require(script.Parent.MenuController)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BossRaids"
	gui.DisplayOrder = 43
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = guiRoot
	local root = Kit.box(gui, "View", 0, 0, 0, 0, Kit.C.dim)
	root.Size = UDim2.fromScale(1, 1)
	root.Active = true
	local notice = Kit.text(gui, "Notice", "", 0, 0, 0, 0, 24, Kit.C.coins)
	notice.AnchorPoint = Vector2.new(0.5, 0.5)
	notice.Position = UDim2.fromScale(0.5, 0.5)
	notice.Size = UDim2.fromScale(0.85, 0.11)
	notice.BackgroundColor3 = Kit.C.outline
	notice.BackgroundTransparency = 0.12
	notice.ZIndex = 10
	notice.Visible = false
	Kit.round(notice, 15)

	local rooms: any = {}
	local redraw: ((any, number) -> ())? = nil
	local raidPrompt: ProximityPrompt? = nil
	local serial = 0

	local function inBattle(): boolean
		return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true or Battle.isInBattleView()
	end

	local function refreshPrompt()
		if raidPrompt and raidPrompt.Parent then
			raidPrompt.Enabled = not gui.Enabled and not inBattle()
		end
	end

	-- Never hide or re-enable other ScreenGuis. Battle.Started and BossRaids
	-- can arrive in either order, and the normal HUD may already be on screen.
	local function dismiss()
		if gui.Enabled then
			gui.Enabled = false
			redraw = nil
			notice.Visible = false
			root:ClearAllChildren()
		end
		refreshPrompt()
	end

	local function cancel()
		if not gui.Enabled then return end
		if not inBattle() then remote:FireServer("Leave") end
		dismiss()
	end

	local function send(action: string, arg: any?)
		if gui.Enabled and not inBattle() then remote:FireServer(action, arg) end
	end

	local function layout()
		if not gui.Enabled or root.AbsoluteSize.X < 50 or root.AbsoluteSize.Y < 50 then return end
		root:ClearAllChildren()
		local update = Lobby.new(root, send, cancel)
		redraw = update
		update(rooms, player.UserId)
	end

	openLobby = function()
		if gui.Enabled or inBattle() then return end
		Battle.close()
		Menu.closeAll()
		gui.Enabled = true
		refreshPrompt()
		layout()
		send("List")
	end

	remote.OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Lobby" then
			rooms = payload.rooms
			if redraw then redraw(rooms, player.UserId) end
		elseif kind == "Started" then
			dismiss()
		elseif kind == "Error" and gui.Enabled then
			serial += 1
			local id = serial
			notice.Text = tostring(payload)
			notice.Visible = true
			task.delay(2.7, function()
				if serial == id then notice.Visible = false end
			end)
		end
	end)

	-- The native battle controller sets BattleViewOpen when it accepts Started.
	-- InBattle also covers reconnects, before a view has finished loading.
	local function battleChanged()
		if inBattle() then dismiss() else refreshPrompt() end
	end
	player:GetAttributeChangedSignal("InBattle"):Connect(battleChanged)
	player:GetAttributeChangedSignal("BattleViewOpen"):Connect(battleChanged)

	local pendingLayout = false
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not gui.Enabled or pendingLayout then return end
		pendingLayout = true
		task.delay(0.1, function()
			pendingLayout = false
			layout()
		end)
	end)
	Input.InputBegan:Connect(function(input, consumed)
		if gui.Enabled and not consumed and input.KeyCode == Enum.KeyCode.ButtonB and not Input:GetFocusedTextBox() then
			cancel()
		end
	end)

	local function attachShrine(child: Instance)
		if child.Name ~= "ArenaRaidShrine" then return end
		local portal = child:WaitForChild("Portal", 10)
		if not portal or portal:FindFirstChild("RaidPrompt") then return end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RaidPrompt"
		prompt.ActionText = "Boss Raids"
		prompt.ObjectText = "2–4 players"
		prompt.MaxActivationDistance = 5.7
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(RaidController.open)
		prompt.Parent = portal
		raidPrompt = prompt
		refreshPrompt()
	end
	workspace.ChildAdded:Connect(attachShrine)
	for _, child in workspace:GetChildren() do
		if child.Name == "ArenaRaidShrine" then task.spawn(attachShrine, child) end
	end
	if pendingOpen then RaidController.open() end
end
return RaidController
