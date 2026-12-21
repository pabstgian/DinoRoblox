--!strict
--[[
	SeaWorldBuilder – baut die "Unterwasserwelt" (21.12.2026): vier Zonen am Meeresgrund (Riff, Stadt, Vulkan, Tiefsee).
	Bauplan: ReplicatedStorage.Shared.Config.MapLook.SeaWorld. Lobby und Arena haben dieselben Masse und Bauteile wie die
	Drachenwelt (Helfer aus SkyWorldBuilder.kit()), Modelle liegen in ServerStorage.MapModels.See (aus Blender).

	NUR Optik: keine Prompts, keine Teleports, keine Spawns. Kein Init, kein Start, baut von selbst nichts. Das Ergebnis
	liegt fest in Workspace.Unterwasserwelt/<Zone>.

	Neu bauen (Studio-Befehlsleiste, Edit-Modus; eine alte Zone gleichen Namens wird ersetzt):
	    require(game.ServerScriptService.Server.Services.SeaWorldBuilder).build("Riff")
	    require(game.ServerScriptService.Server.Services.SeaWorldBuilder).buildAll()
	Nur einen Teil neu bauen (Umgebung, Lobby, Arena, Leben):
	    require(game.ServerScriptService.Server.Services.SeaWorldBuilder).build("Riff", { Lobby = true })
	Licht-Vorschau: .preview("Riff"), zurück: .preview()

	Kind-Module: Teile (Helfer, Modelle), Umgebung (Meeresgrund, Felsen, Blase, Inseln), Lobby, Arena, Leben (Tiere).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SeaWorldBuilder = {}

local function config(): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("SeaWorld") :: ModuleScript)
end

local function findSet(id: string): any
	for _, s in config().sets do
		if s.id == id then
			return s
		end
	end
	return nil
end

--[[
	Führt fn aus, während die Helfer der Drachenwelt den Bauplan und die Zeitalter-Lage der Unterwasserwelt lesen. Danach
	steht alles wieder wie vorher, auch nach einem Fehler.
]]
local function withSea(k: any, set: any, fn: () -> ())
	local M = k.M
	local Sea = config()
	local oldSky, oldMap = M.Sky, M.Map
	local map = table.clone(oldMap)
	map.ages = {}
	for i, a in oldMap.ages do
		local b = table.clone(a)
		if a.id == set.age then
			b.origin = set.origin
		end
		map.ages[i] = b
	end
	M.Sky, M.Map = Sea, map
	for id, look in Sea.stationLook do
		k.stationLook[id] = look
	end
	local ok, err = pcall(fn)
	M.Sky, M.Map = oldSky, oldMap
	for id in Sea.stationLook do
		k.stationLook[id] = nil
	end
	if not ok then
		warn(`[SeaWorld] {set.id}: {err}`)
	end
end

local ORDER = { "Umgebung", "Lobby", "Arena", "Leben" }

--- Baut eine Zone (nur = Auswahl der Teile, sonst alles). Rückgabe: Ordner, Teilezahl, Fehlerliste.
function SeaWorldBuilder.build(setId: string, nur: { [string]: boolean }?): (Folder?, number, { string })
	local Sea = config()
	local set = findSet(setId)
	local errors: { string } = {}
	if set == nil then
		return nil, 0, { `Unbekannte Zone {setId}` }
	end
	local k = (require(script.Parent:WaitForChild("SkyWorldBuilder") :: ModuleScript) :: any).kit()
	local T = require(script:WaitForChild("Teile") :: ModuleScript) :: any
	local root = Workspace:FindFirstChild(Sea.folderName)
	if root == nil then
		local f = Instance.new("Folder")
		f.Name = Sea.folderName
		f.Parent = Workspace
		root = f
	end
	local origin = Vector3.new(set.origin[1], set.origin[2] + set.height, set.origin[3])
	local folder = (root :: Instance):FindFirstChild(setId) :: Folder?
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = setId
		f.Parent = root
		folder = f
	end
	local zone = folder :: Folder
	zone:SetAttribute("Age", set.age)
	zone:SetAttribute("Origin", origin)

	withSea(k, set, function()
		local th = Sea.themes[setId]
		local env = { k = k, T = T, Sea = Sea, set = set, th = th, origin = origin, zone = zone }
		for i, name in ORDER do
			if nur and not nur[name] then
				continue
			end
			local old = zone:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local region = Instance.new("Folder")
			region.Name = name
			region.Parent = zone
			local rng = k.M.Util.rng(9001 + i * 977 + #setId * 53)
			local function step(stepName: string, localCf: CFrame?, fn: (any) -> ())
				local f = Instance.new("Folder")
				f.Name = stepName
				local ctx = k.M.Blocks.new(f, CFrame.new(origin) * (localCf or CFrame.identity), { n = 0 })
				local ok, err = pcall(fn, ctx)
				if not ok then
					table.insert(errors, `{setId}/{name}/{stepName}: {err}`)
					warn(`[SeaWorld] {setId}/{name}/{stepName} fehlgeschlagen: {err}`)
				end
				f.Parent = region
				task.wait()
			end
			local ok, err = pcall(function()
				(require(script:WaitForChild(name) :: ModuleScript) :: any).build(env, step, rng)
			end)
			if not ok then
				table.insert(errors, `{setId}/{name}: {err}`)
			end
		end
	end)
	T.materials(zone, setId)
	-- deckungsgleiche Flächen trennen (kein Flackern), wie bei Karte und Drachenwelt
	local okFix, fixErr = pcall(function()
		local ZFix = require(script.Parent:WaitForChild("MapService"):WaitForChild("ZFix") :: ModuleScript) :: any
		for _, name in { "Umgebung", "Lobby", "Arena" } do
			local region = zone:FindFirstChild(name)
			if region and (nur == nil or nur[name]) then
				ZFix.run(region, 10)
			end
		end
	end)
	if not okFix then
		table.insert(errors, `{setId}/ZFix: {fixErr}`)
	end
	local parts = 0
	for _, d in zone:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	zone:SetAttribute("PartCount", parts)
	return zone, parts, errors
end

function SeaWorldBuilder.buildAll(): { [string]: number }
	local result = {}
	for _, s in config().sets do
		local _, n = SeaWorldBuilder.build(s.id)
		result[s.id] = n
		task.wait()
	end
	return result
end

--- Licht einer Zone in Studio ansehen; ohne setId zurück auf den alten Stand (vor dem Speichern zurücknehmen!).
function SeaWorldBuilder.preview(setId: string?)
	local PROPS = { "ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "ColorShift_Top" }
	local ATMOS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	for _, n in { "SeeVorschauFarbe", "SeeVorschauBloom" } do
		local e = Lighting:FindFirstChild(n)
		if e then
			e:Destroy()
		end
	end
	if setId == nil then
		for _, p in PROPS do
			local v = Lighting:GetAttribute("SeeAlt_" .. p)
			if v ~= nil then
				(Lighting :: any)[p] = v
				Lighting:SetAttribute("SeeAlt_" .. p, nil)
			end
		end
		for _, p in ATMOS do
			local v = Lighting:GetAttribute("SeeAltA_" .. p)
			if v ~= nil and atm then
				(atm :: any)[p] = v
			end
			Lighting:SetAttribute("SeeAltA_" .. p, nil)
		end
		return
	end
	if Lighting:GetAttribute("SeeAlt_ClockTime") == nil then
		for _, p in PROPS do
			Lighting:SetAttribute("SeeAlt_" .. p, (Lighting :: any)[p])
		end
		for _, p in ATMOS do
			if atm then
				Lighting:SetAttribute("SeeAltA_" .. p, (atm :: any)[p])
			end
		end
	end
	local s = config().sky.themes[setId]
	local l, a = s.lighting, s.atmosphere
	Lighting.ClockTime, Lighting.GeographicLatitude, Lighting.Brightness, Lighting.ExposureCompensation = l.clockTime, l.latitude, l.brightness, l.exposure
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = l.ambient, l.outdoorAmbient, l.colorShiftTop
	if atm then
		atm.Density, atm.Offset, atm.Color, atm.Decay, atm.Glare, atm.Haze = a.density, a.offset, a.color, a.decay, a.glare, a.haze
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SeeVorschauFarbe"
	cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = s.color.brightness, s.color.contrast, s.color.saturation, s.color.tint
	cc.Parent = Lighting
	local bl = Instance.new("BloomEffect")
	bl.Name = "SeeVorschauBloom"
	bl.Intensity, bl.Size, bl.Threshold = s.bloom.intensity, s.bloom.size, s.bloom.threshold
	bl.Parent = Lighting
end

return SeaWorldBuilder
