--!strict
--[[
	PlotBuilder – baut die Server-Hülle einer Park-Parzelle (Neubau 13.12.2026, Wunsch des Nutzers).

	Server: das Gelände (Land.luau, Terrain, einmal je Parzellen-Nummer). Unsichtbare Sperrwände gibt es seit
	14.12.2026 nicht mehr (Wunsch des Nutzers): Zaun, Pflanzen, Felsen und Bäume sind selbst fest. Mehr nicht: Zaun, Tor, Pflanzen, Felsen, Terminal, Ankunftskreis
	und die laufenden Dinos baut jeder Client selbst, nur in der Nähe (ParkController/Scenery + Wander), sonst würden
	40 Parks mit je über tausend Teilen an alle Spieler repliziert (Streaming ist aus).

	Das Modell trägt die Attribute PlotIndex, OwnerUserId und OwnerName. Alle Masse stehen in Config/Park.luau.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)
local Land = require(script.Parent.Land)
local TycoonConfig = require(ReplicatedStorage.Shared.Config.ParkTycoon)

local PlotBuilder = {}

local function getRoot(): Instance
	local name = ParkConfig.world.folderName
	local existing = Workspace:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

--- Legt den Ordner im Workspace an (vor dem ersten Spieler aufrufen).
function PlotBuilder.init()
	getRoot()
end

--- Baut Parzelle `plotIndex` für einen Besitzer. Gibt das Modell zurück (Parent = Workspace.Parks).
--- Wartet nicht: das Gelände entsteht im Hintergrund (beim ersten Mal ein paar Frames).
function PlotBuilder.build(plotIndex: number, ownerName: string, ownerUserId: number): Model
	-- Park zum Ausbauen (14.12.2026): das Terrain baut ParkService/Tycoon nach dem Stand des Besitzers
	task.spawn(function()
		if TycoonConfig.enabled then
			return
		end
		local ok, err = pcall(Land.build, plotIndex)
		if not ok then
			warn(`[ParkService] Gelände von Parzelle {plotIndex} fehlgeschlagen: {err}`)
		end
	end)

	local model = Instance.new("Model")
	model.Name = "Plot_" .. tostring(plotIndex)
	model:SetAttribute("PlotIndex", plotIndex)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("OwnerName", ownerName)

	model.Parent = getRoot()
	return model
end

return PlotBuilder
