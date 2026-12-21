--!strict
--[[
	EggModelService – Ei-Modelle für das Ei-Kino (11.12.2026).

	Die fertigen Ei-Modelle liegen in ServerStorage/MapModels/Eggs/<EggId> (Quelle, auch für die Eier-Tribüne,
	LobbyDetail/EggDisplays). Der Client sieht ServerStorage nicht: Init kopiert die Modelle einmal nach
	ReplicatedStorage/EggModels/<EggId>. DrawUIController/EggShow baut daraus das 3D-Ei, das sich beim Öffnen
	bewegt und zerspringt. Fehlt ein Modell, zeigt EggShow das alte Ei-Bild.

	Kopien: ohne PackageLink (keine zweite Paket-Kopie), alle Teile verankert, ohne Kollision, Abfrage und Schatten.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local EggModel = require(ReplicatedStorage.Shared.Modules.EggModel)
local EggModelService = {}

local FOLDER_NAME = "EggModels"

local function prepare(model: Instance)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("PackageLink") or descendant:IsA("Script") or descendant:IsA("LocalScript") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
		end
	end
end

function EggModelService:Init()
	local root = ServerStorage:FindFirstChild("MapModels")
	local source = root and root:FindFirstChild("Eggs")
	if source == nil then
		warn("[EggModelService] ServerStorage/MapModels/Eggs fehlt – Ei-Kino zeigt das Ei-Bild.")
		return
	end
	local old = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	local count = 0
	for _, template in source:GetChildren() do
		if template:IsA("Model") then
			local copy = template:Clone()
			EggModel.finish(copy, template.Name)
			prepare(copy)
			copy.Parent = folder
			count += 1
		end
	end
	-- 19.12.2026: Drachen-Eier der vier Arenen, Name "Drache_<Modell>" = result.eggShell (Config/DragonEggs)
	local DragonEggs = require(ReplicatedStorage.Shared.Config.DragonEggs) :: any
	local dragons = root and root:FindFirstChild(DragonEggs.folderName)
	if dragons then
		for _, template in dragons:GetChildren() do
			if template:IsA("Model") then
				local copy = template:Clone()
				prepare(copy)
				copy.Name = DragonEggs.shellPrefix .. template.Name
				copy.Parent = folder
				count += 1
			end
		end
	end
	folder.Parent = ReplicatedStorage
	print(`[EggModelService] {count} Ei-Modelle für den Client bereit.`)
end

return EggModelService
