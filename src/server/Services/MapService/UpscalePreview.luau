--!strict
--[[
	MapService/UpscalePreview – nur für den Edit-Modus: zeigt eine Haupt-Welt (die sonst erst zur Laufzeit entsteht) in
	Workspace.UPSCALE_VORSCHAU/<Welt> an ihrer echten Stelle, ohne Prompts, Tags und aktive Spawns, ohne Landschaft.
	Aufruf über eine frische Kopie (sonst liefert require alte Stände), siehe UPSCALE_REGELN.md:
	    main("Trias")  Haupt-Welt als Vorschau     sky("Tempel")  Drachenwelt-Ausbau im gespeicherten Set neu bauen
	Vor dem Speichern des Place: clear().
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Preview = {}
local FOLDER = "UPSCALE_VORSCHAU"

local function rootFolder(): Folder
	local r = Workspace:FindFirstChild(FOLDER)
	if r == nil then
		r = Instance.new("Folder");
		(r :: Folder).Name = FOLDER;
		(r :: Folder).Parent = Workspace
	end
	return r :: Folder
end

function Preview.main(ageId: string): { [string]: number }
	local MS = script.Parent :: Instance
	local Map = require(ReplicatedStorage.Shared.Config.Map) :: any
	local Blocks = require(MS:FindFirstChild("Blocks") :: ModuleScript) :: any
	local Upscale = require(MS:FindFirstChild("Upscale") :: ModuleScript) :: any
	local regions = MS:FindFirstChild("Regions") :: Instance
	local origin = CFrame.new(Map.getAgeOrigin(ageId, false))
	local age, index = nil, 1
	for i, a in Map.ages do
		if a.id == ageId then
			age, index = a, i
		end
	end
	local out = Instance.new("Folder")
	out.Name = ageId
	local counts = {}
	for _, name in { "Lobby", "Fuser", "Arena" } do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = out
		local counter = { n = 0 }
		local rc = {
			name = name, folder = folder, origin = origin, age = age, ageIndex = index, theme = Map.getTheme(ageId), config = Map,
			layout = Map.getLayout(), live = false, prefix = Map.preview.namePrefix,
			blocks = Blocks.new(folder, origin, counter, Blocks.material(Map.blockout.material)), zones = {}, points = {}, spawn = { value = nil },
		}
		local ok, err = pcall((require(regions:FindFirstChild(name) :: ModuleScript) :: any).build, rc)
		if not ok then
			warn(`[Vorschau] {ageId}/{name}: {err}`)
		end
		counts[name] = counter.n
		counts[name .. "_Upscale"] = Upscale.applyMain(rc, name, counter)
		task.wait()
	end
	local parent = rootFolder()
	local old = parent:FindFirstChild(ageId)
	if old then
		old:Destroy()
	end
	out.Parent = parent
	return counts
end

--- Baut Lobby/Upscale und Arena/Upscale neu. Die Baumvorlagen setzt applySky danach selbst (SkyTrees.apply), hier kein zweiter Aufruf.
function Preview.sky(setId: string): { [string]: number }
	local a, b = (require((script.Parent :: Instance):FindFirstChild("Upscale") :: ModuleScript) :: any).applySky(setId)
	return { Lobby = a, Arena = b }
end

function Preview.clear()
	local r = Workspace:FindFirstChild(FOLDER)
	if r then
		r:Destroy()
	end
end

return Preview
