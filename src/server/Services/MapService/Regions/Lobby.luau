--!strict
--[[
	Regions/Lobby – Main Lobby eines Zeitalters, Stufe B (Ausbau, 08.12.2026; Stufe A Graubox: Commit 843acab).

	Baut in MapNeu/<Zeitalter>/Lobby, im Theme des Zeitalters (Map.themes über LobbyDetail/Kit.style):
	  Ground     Pflaster mit Platten-Rand, Wegen und Spawn-Medaillon, Park-Nische, Muster-Feld unter dem Portal
	             (LobbyDetail/Plaza)
	  Walls      niedrige Steinmauer mit Abdeckplatte und Pfeilern, unsichtbare Kartengrenze (Plaza.walls)
	  Tribune    Eier-Tribüne: 4 gebogene Stufen (Trias unten bis Eiszeit oben) mit Zierband in der Leitfarbe,
	             Treppen in 2 Gängen, Brüstungen mit Stufen-Schild, Rückwand mit Fahnen, Schild "Dino-Eier"
	             (LobbyDetail/Tribune). Die 28 Eier baut die Station EggShop (LobbyDetail/EggDisplays).
	  Glass      Glaswand mit Metallrahmen und Eck-Pfeilern mit Lampen (LobbyDetail/Glass)
	  Benches    Zuschauerbänke vor der Glaswand (Glass.benches)
	  Decor      Laternen, Pflanzkübel, Bänke auf dem Platz (Plaza.decor)
	  Stations   Spawn und alle Stationen mit region = "Lobby" (LobbyDetail/Stations, Portale: LobbyDetail/Portals)
	Die Fusions-Maschine baut Regions/Fuser, die Arena Regions/Arena.

	Verträge (unverändert): LobbySpawn, Zonen (Tag LobbyZone, ZonePrompt), Tafeln (LobbyBoard/BoardId), Portal
	(Plane/LobbySwirl, Prompt LobbyAction AgeTravel, Attribut TargetAge, Sperre LockVisual). Die VIP-Loge entfällt (09.12.2026).
	Neu: Kauf-Prompt je Ei ("EggBuyPrompt", LobbyAction = "EggBuy", PackId = EggId), Effekte über Tag "LobbyFx"
	(LobbyFxController). Masse: Config/Map.luau, Aussehen: Config/MapLook/Lobby.luau. Lage: Map.getLayout().
	Python-Port: tools/mapview/detail_lobby.py (build_lobby). Bei Änderungen dort nachziehen.
]]

local Contracts = require(script.Parent.Parent.Contracts)
local Kit = require(script.Parent.LobbyDetail.Kit)
local Plaza = require(script.Parent.LobbyDetail.Plaza)
local Tribune = require(script.Parent.LobbyDetail.Tribune)
local Glass = require(script.Parent.LobbyDetail.Glass)
local Stations = require(script.Parent.LobbyDetail.Stations)

local Lobby = {}

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--- Ein Bauschritt; ein Fehler stoppt die anderen nicht.
local function step(rc: Contracts.RegionCtx, label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(`[Map] {rc.age.id}/Lobby: {label} fehlgeschlagen: {err}`)
	end
end

function Lobby.build(rc: Contracts.RegionCtx)
	local st = Kit.style(rc)
	local ground = folderIn(rc.folder, "Ground")
	step(rc, "Boden", function()
		Plaza.ground(rc, st, ground)
	end)
	step(rc, "Muster-Feld", function()
		Plaza.field(rc, st, ground)
	end)
	local walls = folderIn(rc.folder, "Walls")
	step(rc, "Mauer", function()
		Plaza.walls(rc, st, walls)
	end)
	local tribune = folderIn(rc.folder, "Tribune")
	step(rc, "Tribüne", function()
		Tribune.build(rc, st, tribune)
	end)
	local glass = folderIn(rc.folder, "Glass")
	step(rc, "Glaswand", function()
		Glass.build(rc, st, glass)
	end)
	local benches = folderIn(rc.folder, "Benches")
	step(rc, "Bänke", function()
		Glass.benches(rc, st, benches)
	end)
	local decor = folderIn(rc.folder, "Decor")
	step(rc, "Deko", function()
		Plaza.decor(rc, st, decor)
	end)
	local stations = folderIn(rc.folder, "Stations")
	step(rc, "Stationen", function()
		Stations.build(rc, st, stations)
	end)
end

return Lobby
