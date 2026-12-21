--!strict
--[[
	MapService/Upscale – Qualitäts-Ausbau je Welt (19.12.2026, Wunsch des Nutzers: "jede einzelne Welt upscalen, höhere
	Qualität, mehr Details"). Ein Kind-Modul je Welt, jedes mit zwei Funktionen:

	    return { lobby = function(k, ctx, env) end, arena = function(k, ctx, env) end }

	  k    Helfer aus SkyWorldBuilder.kit() (part, rect, disc, beam, rod, fill, crystal, cluster, palm, pine, column, lamp, ...)
	  ctx  Bau-Kontext, Nullpunkt = Nullpunkt der Welt (Mitte Lobby-Platz). Neue Teile landen im Ordner "Upscale".
	  env  { folder = bestehender Ordner (Lobby/Arena), world, theme, layout, rng, floorY, centerZ, sky: boolean }

	Haupt-Welten (Trias, Jura, Kreide, Eiszeit): MapService.buildAge ruft applyMain nach jeder Region auf (Laufzeit).
	Drachenwelten (Tempel, Kristall, Feuer, Eis): applySky baut in den gespeicherten Ordner, SkyWorldBuilder.build ruft es auf.
	Fehler in einer Welt stoppen die anderen nicht.
]]

local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")

local Upscale = {}

local function builder(): Instance
	-- Vorschau (Edit) legt eine Kopie von SkyWorldBuilder neben die Kopie von MapService
	local near = (script.Parent :: Instance).Parent :: Instance
	return near:FindFirstChild("SkyWorldBuilder") or ServerScriptService.Server.Services.SkyWorldBuilder
end

local function kit(): any
	return (require(builder() :: ModuleScript) :: any).kit()
end

local function run(world: string, region: string, folder: Instance, origin: CFrame, env: any, counter: any?): number
	local module = script:FindFirstChild(world)
	if module == nil then
		return 0
	end
	local count = counter or { n = 0 }
	local before = count.n
	local out = Instance.new("Folder")
	out.Name = "Upscale"
	local ok, err = pcall(function()
		local k = kit()
		local build = (require(module :: ModuleScript) :: any)[string.lower(region)]
		if build == nil then
			return
		end
		env.rng = k.M.Util.rng(9100 + #world * 37 + (if region == "Arena" then 5 else 0))
		build(k, k.M.Blocks.new(out, origin, count), env)
	end)
	if not ok then
		warn(`[Upscale] {world}/{region} fehlgeschlagen: {err}`)
	end
	-- 19.12.2026: Blender-Modelle (World.heroes, siehe Kind-Modul Hero)
	local okHero, errHero = pcall(function()
		local heroes = (require(module :: ModuleScript) :: any).heroes
		if heroes then
			(require(script.Hero) :: any).place(heroes[string.lower(region)], folder, out, origin, count)
		end
	end)
	if not okHero then
		warn(`[Upscale] {world}/{region} Modelle fehlgeschlagen: {errHero}`)
	end
	-- 19.12.2026: gemeinsamer Bausatz aller Lobbys (Portal, Treppen, Laternen, Banner ..., siehe Kind-Modul LobbyStil)
	if region == "Lobby" then
		local okStil, errStil = pcall(function()
			(require(script.LobbyStil) :: any).apply(world, folder, out, origin, count, env.sky == true)
		end)
		if not okStil then
			warn(`[Upscale] {world}/{region} LobbyStil fehlgeschlagen: {errStil}`)
		end
	end
	local old = folder:FindFirstChild("Upscale")
	if old then
		old:Destroy()
	end
	out:SetAttribute("PartCount", count.n - before)
	out.Parent = folder
	return count.n - before
end

--- Haupt-Welt: nach dem Bau der Region (rc aus MapService.buildAge). Andere Regionen als Lobby/Arena: nichts.
function Upscale.applyMain(rc: any, region: string, counter: any?): number
	if region ~= "Lobby" and region ~= "Arena" then
		return 0
	end
	return run(rc.age.id, region, rc.folder, rc.origin, {
		folder = rc.folder, world = rc.age.id, theme = rc.theme, layout = rc.layout, floorY = -40, centerZ = 214, sky = false,
	}, counter)
end

--- Drachenwelt: baut Lobby/Upscale und Arena/Upscale des Sets neu. Rückgabe: Teile Lobby, Teile Arena.
function Upscale.applySky(setId: string): (number, number)
	local k = kit()
	local world = Workspace:FindFirstChild(k.M.Sky.folderName)
	local set = world and world:FindFirstChild(setId)
	if set == nil then
		return 0, 0
	end
	local origin = CFrame.new(set:GetAttribute("Origin") :: Vector3)
	local result = {}
	for _, region in { "Lobby", "Arena" } do
		local folder = set:FindFirstChild(region)
		table.insert(result, if folder then run(setId, region, folder, origin, {
			folder = folder, world = setId, theme = k.M.Sky.themes[setId], layout = k.M.Map.getLayout(), floorY = -40, centerZ = 224, sky = true,
		}) else 0)
		task.wait()
	end
	-- 19.12.2026: einfache Klotz-Bäume (k.palm, k.pine) gleich wieder durch die Baumvorlagen ersetzen
	local okTrees, errTrees = pcall(function()
		local trees = builder():FindFirstChild("SkyTrees")
		if trees then
			(require(trees :: ModuleScript) :: any).apply(set, setId, k)
		end
	end)
	if not okTrees then
		warn(`[Upscale] {setId}/Bäume fehlgeschlagen: {errTrees}`)
	end
	return result[1], result[2]
end

return Upscale
