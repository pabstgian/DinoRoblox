--!strict
--[[
	BattleUIController/PrivateArena.luau – private Arena für Trainer, Bosse, Raids, Bot-Kämpfe und jeden weiteren
	Spieler-Kampf (13.12.2026, Wunsch des Nutzers). Server: BattleService claimStage (info.private = true).

	Die Hauptarena eines Zeitalters (Workspace.MapNeu.<Zeitalter>.Arena) wird LOKAL kopiert, nur auf diesem Client,
	und um Settings.arena.privateOffset verschoben (weit weg von Map, Park und altem Kampf-Ort). Dort läuft der Kampf
	an derselben Stelle relativ zur Arena-Mitte wie in der Hauptarena, darum passen Kamera, Mauern und Boden gleich.
	Niemand sonst sieht diese Kopie. Die Kopie bleibt für das zuletzt benutzte Zeitalter stehen (nächster Kampf ohne
	Wartezeit), ein anderes Zeitalter ersetzt sie.

	PrivateArena.ensure(age) -> boolean   Kopie bereitstellen; false = keine Hauptarena gefunden
	PrivateArena.offset() -> Vector3
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local FOLDER_NAME = "PrivateArena"

local PrivateArena = {}

local current: Folder? = nil
local currentAge: string? = nil

function PrivateArena.offset(): Vector3
	local offset = (Settings.arena :: any).privateOffset
	return if typeof(offset) == "Vector3" then offset else Vector3.new(20000, 0, 0)
end

--- Teile und Modelle unter `node` um `offset` verschieben (Modelle als Ganzes, lose Teile einzeln).
local function shift(node: Instance, offset: Vector3)
	for _, child in node:GetChildren() do
		if child:IsA("Model") then
			child:PivotTo(child:GetPivot() + offset)
		elseif child:IsA("BasePart") then
			child.CFrame += offset
			shift(child, offset)
		else
			shift(child, offset)
		end
	end
end

function PrivateArena.ensure(age: string?): boolean
	local ageId = age or "Trias"
	if current ~= nil and current.Parent ~= nil and currentAge == ageId then
		return true
	end
	local map = Workspace:FindFirstChild("MapNeu")
	local ageFolder = if map then map:FindFirstChild(ageId) else nil
	local source = if ageFolder then ageFolder:FindFirstChild("Arena") else nil
	if source == nil then
		warn(`[BattleUI] Private Arena: keine Hauptarena für {ageId}`)
		return false
	end
	if current ~= nil then
		current:Destroy()
		current = nil
	end
	local copy = source:Clone()
	-- Tags weg: Controller, die Arena-Teile über CollectionService finden (Licht, TV, Prompts), sollen die Kopie
	-- nicht anfassen. Prompts und Skripte gehören nicht in eine reine Kulisse.
	for _, d in copy:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("ClickDetector") then
			d:Destroy()
		else
			for _, tag in CollectionService:GetTags(d) do
				CollectionService:RemoveTag(d, tag)
			end
		end
	end
	shift(copy, PrivateArena.offset())
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	copy.Parent = folder
	folder.Parent = Workspace
	current = folder
	currentAge = ageId
	return true
end

return PrivateArena
