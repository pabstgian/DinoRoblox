--!strict
--[[
	CoinFx – Münzen-Anzeige über den EIGENEN Pets (Welle A 08.12.2026, nur Anzeige).

	- Schild "+X Münzen/s" (BillboardGui "PetCoinRate") am Pet-Modell, über dem Grössenschild ("Nameplate").
	  Solange der Server wegen AFK nichts gutschreibt: "Pausiert" (grau).
	- Schwebende "+N" bei jeder Gutschrift (Remote Companion.Income): steigen auf und verblassen.

	Alle Beträge entscheidet der Server (CompanionService). Werte: Config.Companions.visual.income.
	Benutzt von CompanionController/init.luau.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CoinFx = {}

local LABEL_NAME = "PetCoinRate"
local COIN_COLOR = Color3.fromRGB(255, 206, 60)
local PAUSED_COLOR = Color3.fromRGB(190, 190, 200)
local STROKE_COLOR = Color3.fromRGB(60, 38, 0)
local LABEL_WIDTH = 150
local LABEL_HEIGHT = 24
local FLOAT_WIDTH = 140
local FLOAT_HEIGHT = 30
--- Abstand zwischen Grössenschild und Münzen-Schild (Pixel).
local STACK_GAP = 4

local settings: { [string]: any } = {}

--- Werte aus Config.Companions.visual.income übernehmen (nil = Standard).
function CoinFx.configure(income: any)
	settings = if type(income) == "table" then income else {}
end

local function num(key: string, default: number): number
	local value = settings[key]
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return value
end

--- Schild am Modell setzen oder erneuern. `height` = Modellhöhe in Studs (Massstab eingerechnet).
-- STUDIO-TEST: SizeOffset (positives Y = nach oben?) und Abstand zum Grössenschild bei kleinen/grossen Pets.
function CoinFx.setRate(model: Model, height: number, text: string, paused: boolean)
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local gui = model:FindFirstChild(LABEL_NAME)
	local label: TextLabel
	if gui ~= nil and gui:IsA("BillboardGui") then
		label = gui:FindFirstChild("Text") :: TextLabel
	else
		local newGui = Instance.new("BillboardGui")
		newGui.Name = LABEL_NAME
		newGui.AlwaysOnTop = false
		newGui.LightInfluence = 0
		newGui.Active = false
		newGui.Size = UDim2.fromOffset(LABEL_WIDTH, LABEL_HEIGHT)
		local newLabel = Instance.new("TextLabel")
		newLabel.Name = "Text"
		newLabel.Size = UDim2.fromScale(1, 1)
		newLabel.BackgroundTransparency = 1
		newLabel.Font = Enum.Font.GothamBold
		newLabel.TextSize = 16
		newLabel.TextStrokeColor3 = STROKE_COLOR
		newLabel.TextStrokeTransparency = 0.2
		newLabel.Parent = newGui
		newGui.Parent = model
		gui = newGui
		label = newLabel
	end
	local billboard = gui :: BillboardGui
	billboard.Adornee = root
	billboard.MaxDistance = num("rateLabelMaxDistance", 60)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, math.max(height, 0) + num("rateLabelOffset", 1.2), 0)
	-- Über das Grössenschild stapeln (gleicher Ankerpunkt, nach oben verschoben um dessen halbe Höhe).
	local nameplate = model:FindFirstChild("Nameplate")
	local shiftPixels = 0
	if nameplate ~= nil and nameplate:IsA("BillboardGui") and nameplate.Enabled then
		shiftPixels = nameplate.Size.Y.Offset / 2 + STACK_GAP + LABEL_HEIGHT / 2
	end
	billboard.SizeOffset = Vector2.new(0, shiftPixels / LABEL_HEIGHT)
	if label ~= nil then
		label.Text = text
		label.TextColor3 = if paused then PAUSED_COLOR else COIN_COLOR
	end
end

--- Schild entfernen (Modell geht zurück in den Pool oder gehört nicht mehr dem eigenen Spieler).
function CoinFx.clear(model: Model)
	local gui = model:FindFirstChild(LABEL_NAME)
	if gui ~= nil then
		gui:Destroy()
	end
end

--- Schwebende Zahl an einer Welt-Position (steigt auf, verblasst, verschwindet).
function CoinFx.float(position: Vector3, text: string, big: boolean?)
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain == nil then
		return
	end
	local seconds = math.max(num("floatSeconds", 1.4), 0.2)
	local rise = num("floatRise", 3.5)

	local anchor = Instance.new("Attachment")
	anchor.Name = "PetCoinFloat"
	anchor.Position = position -- Terrain liegt im Ursprung: Position = Welt-Position
	anchor.Parent = terrain

	local gui = Instance.new("BillboardGui")
	gui.Name = "PetCoinFloat"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Active = false
	gui.MaxDistance = num("rateLabelMaxDistance", 60) * 1.5
	local scale = if big then 1.4 else 1
	gui.Size = UDim2.fromOffset(FLOAT_WIDTH * scale, FLOAT_HEIGHT * scale)
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = COIN_COLOR
	label.TextStrokeColor3 = STROKE_COLOR
	label.TextStrokeTransparency = 0.1
	label.Parent = gui
	gui.Parent = anchor

	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = position + Vector3.new(0, rise, 0) }):Play()
	local fade = TweenInfo.new(seconds * 0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, seconds * 0.5)
	TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(seconds + 0.1, function()
		anchor:Destroy()
	end)
end

return CoinFx
