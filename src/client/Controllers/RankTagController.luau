--!strict
--[[
	RankTagController – Rang-Schrift über dem Spielernamen (20.12.2026, Wunsch des Nutzers).

	Über jedem Spieler (auch dem eigenen) steht nur der Name der Stufe im gewerteten 1 gegen 1, z. B. "GOLD",
	in der Farbe der Stufe mit dunkler Kontur (Schrift LuckiestGuy, wie die Holzschilder der Lobby). Kein Rahmen,
	kein Schild (Wunsch des Nutzers). Stufen aus Config/Leaderboards.rank.tiers (Bronze, Silber, Gold, Diamant,
	Legende); Diamant und Legende bekommen einen umlaufenden Farbverlauf in der Schrift.

	Quelle: Attribut "RankPoints" am Spieler (setzt nur der Server, BattleService). Ohne Attribut keine Schrift.
	Die BillboardGui liegt im eigenen PlayerGui (Adornee = Kopf), sie repliziert nicht.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Leaderboards = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript) :: any

local SETTINGS = {
	--- Grösse in Studs (wächst und schrumpft mit dem Abstand wie der Roblox-Name).
	size = UDim2.fromScale(5, 1),
	--- Über dem Kopf, knapp oberhalb des normalen Roblox-Namens.
	offset = Vector3.new(0, 3.1, 0),
	maxDistance = 90,
	strokeColor = Color3.fromHex("#2A1A0E"),
	--- Farbverlauf (Grad pro Sekunde) ab dieser Stufen-Nummer (4 = Diamant).
	spinFromTier = 4,
	spinSpeed = 120,
}

local RankTagController = {}

local localPlayer = Players.LocalPlayer

type Tag = { gui: BillboardGui, label: TextLabel, gradient: UIGradient, spin: boolean }

local tags: { [Player]: Tag } = {}
local connections: { [Player]: { RBXScriptConnection } } = {}

local function makeTag(): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "RankTag"
	gui.Size = SETTINGS.size
	gui.StudsOffset = SETTINGS.offset
	gui.MaxDistance = SETTINGS.maxDistance
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Active = false

	local label = Instance.new("TextLabel")
	label.Name = "Tier"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.AutoLocalize = false
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = SETTINGS.strokeColor
	stroke.Thickness = 2.5
	stroke.Parent = label
	local gradient = Instance.new("UIGradient")
	gradient.Parent = label

	return { gui = gui, label = label, gradient = gradient, spin = false }
end

local function refresh(player: Player)
	local tag = tags[player]
	local points = player:GetAttribute("RankPoints")
	local character = player.Character
	local head = if character then character:FindFirstChild("Head") else nil
	if type(points) ~= "number" or head == nil or not head:IsA("BasePart") then
		if tag then
			tag.gui.Enabled = false
		end
		return
	end
	if tag == nil then
		tag = makeTag()
		tags[player] = tag
	end
	local tier, index = Leaderboards.tierOf(points)
	tag.label.Text = string.upper(tier.name)
	tag.spin = index >= SETTINGS.spinFromTier
	tag.gradient.Color = if tag.spin
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, tier.color),
			ColorSequenceKeypoint.new(0.5, tier.color2),
			ColorSequenceKeypoint.new(1, tier.color),
		})
		else ColorSequence.new(tier.color)
	tag.gradient.Rotation = 0
	tag.gui.Adornee = head
	tag.gui.Parent = localPlayer:FindFirstChildOfClass("PlayerGui")
	tag.gui.Enabled = true
end

local function track(player: Player)
	if connections[player] then
		return
	end
	local list = {}
	table.insert(list, player:GetAttributeChangedSignal("RankPoints"):Connect(function()
		refresh(player)
	end))
	table.insert(list, player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Head", 10)
		refresh(player)
	end))
	connections[player] = list
	if player.Character then
		task.spawn(function()
			(player.Character :: Model):WaitForChild("Head", 10)
			refresh(player)
		end)
	end
end

local function untrack(player: Player)
	for _, connection in connections[player] or {} do
		connection:Disconnect()
	end
	connections[player] = nil
	local tag = tags[player]
	if tag then
		tag.gui:Destroy()
		tags[player] = nil
	end
end

function RankTagController:Start()
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	local offset = 0
	RunService.Heartbeat:Connect(function(dt: number)
		offset = (offset + dt * SETTINGS.spinSpeed / 360) % 2
		for _, tag in tags do
			if tag.spin and tag.gui.Enabled then
				tag.gradient.Offset = Vector2.new(offset - 1, 0)
			end
		end
	end)
end

return RankTagController
