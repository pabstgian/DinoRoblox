--!strict
--[[
	Regions/Arena – Riesen-Kampfarena eines Zeitalters (Stufe B: Ausbau im Zeitalter-Theme, Referenzbild: Stadion,
	rechteckig mit abgeschrägten Ecken, Sandboden, hohe Betonmauern mit Zaun, Holztribünen mit Zuschauern,
	Flutlichtmasten an den Ecken, Anzeigetafel). Direkt vor der Glaswand der Lobby, Boden 40 tiefer.

	Baut in MapNeu/<Zeitalter>/Arena (Bauteile in Regions/ArenaDetail/*):
	  Floor    Sand, Material-Flächen, festgetretener Rand, Mittelkreis, Start-Linien, Krater, Risse, Steine,
	           Spurrillen, Büschel (ArenaDetail/Floor)
	  Walls    Betonplatten mit Pfeilern, Fugen, Krone, Sockel, Zaun mit Gitter, Banner in Zeitalter-Farbe, zwei Tore,
	           Strebepfeiler aussen an den Schrägen, Stützmauer unter der Glaswand (ArenaDetail/Walls)
	  Stands   Holztribünen West, Ost, Süd: Unterbau, Sitzreihen, Bänke, Treppen, Geländer, Fahnen (ArenaDetail/Stands)
	  Crowd    Zuschauer aus EINER Vorlage, geklont und umgefärbt (ArenaDetail/Stands.crowd)
	  Masts    vier Flutlichtmasten mit Kopf, Lampen, SpotLights und Licht-Kegel, alles AUS (ArenaDetail/Masts)
	  Board    Anzeigetafel über der Südtribüne, SurfaceGui-Platz ohne Daten (ArenaDetail/Board)
	  Types    Schichten Land / Wasser / Luft, sichtbar nur der aktuelle Typ (ArenaDetail/Types)
	  Marker   ArenaCenter, FighterA, FighterB (rc.points, für den späteren Kampf-Umzug)

	Attribute am Ordner Arena (Client: ArenaFxController):
	  Lights (bool)        Flutlicht an/aus. Der Client schaltet Lampen, SpotLights und Licht-Kegel.
	  FightActive (bool)   ein Kampf läuft in dieser Arena (setzt auch Lights)
	  ArenaType (string)   "Land" (Standard), "Wasser", "Luft"
	  ArenaOrigin, UseForBattles, SpectatorCount, PartBudget

	Öffentlich (Server, mit PUNKT; Modul über MapService/Regions/Arena):
	  Arena.setFightActive(ageId, on)   Kampf-Beginn/-Ende: FightActive und Lights
	  Arena.setArenaType(ageId, kind)   Schicht umschalten (Server), Attribut ArenaType
	  Arena.getFolder(ageId)            Ordner MapNeu/<Zeitalter>/Arena
	Kämpfe laufen noch NICHT hier (Config/Map.luau arena.useForBattles = false), die Kampf-Logik bleibt unverändert.
	Spieler betreten die Arena nicht (Zuschauen durch die Glaswand).
	Masse: Config/Map.luau arena, Lage: Map.getLayout().arena, Aussehen: Config/MapLook/Arena.luau.
	Python-Nachbau für Kontroll-Bilder: tools/mapview/detail_arena.py (über scene.py build_arena).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)
local Util = require(script.Parent.ArenaDetail.Util)
local Floor = require(script.Parent.ArenaDetail.Floor)
local Walls = require(script.Parent.ArenaDetail.Walls)
local Stands = require(script.Parent.ArenaDetail.Stands)
local Masts = require(script.Parent.ArenaDetail.Masts)
local Board = require(script.Parent.ArenaDetail.Board)
local Types = require(script.Parent.ArenaDetail.Types)
local Decor = require(script.Parent.ArenaDetail.Decor)

local ArenaLook =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("Arena") :: ModuleScript) :: any

local Arena = {}

local V3 = Vector3.new

--- Gebaute Arenen je Zeitalter (bei einem Neubau überschrieben).
local folders: { [string]: Folder } = {}
local homeAge: string? = nil

local function markers(rc: Contracts.RegionCtx, ctx: Blocks.Ctx)
	local cfg = rc.config
	local c = rc.layout.arena.center
	local half = cfg.arena.fighterSpacing / 2
	local center = V3(c.x, c.y + 3, c.z)
	rc.points.ArenaCenter = Blocks.marker(ctx, "ArenaCenter", CFrame.new(center))
	rc.points.FighterA = Blocks.marker(ctx, "FighterA", CFrame.lookAt(center - V3(half, 0, 0), center))
	rc.points.FighterB = Blocks.marker(ctx, "FighterB", CFrame.lookAt(center + V3(half, 0, 0), center))
end

--- Ein Bauteil in eigenem Ordner; ein Fehler darin stoppt die anderen nicht.
local function step(rc: Contracts.RegionCtx, name: string, fn: (Blocks.Ctx) -> ())
	local ctx = Blocks.sub(rc.blocks, Util.folder(rc.folder, name))
	local ok, err = pcall(fn, ctx)
	if not ok then
		warn(`[Map] {rc.age.id}/Arena/{name} fehlgeschlagen: {err}`)
	end
end

function Arena.build(rc: Contracts.RegionCtx)
	local look = ArenaLook
	local K = Util.kit(rc, look)
	local fans = 0
	step(rc, "Floor", function(ctx)
		Floor.build(K, ctx)
	end)
	step(rc, "Walls", function(ctx)
		Walls.build(K, ctx)
	end)
	step(rc, "Stands", function(ctx)
		Stands.build(K, ctx)
	end)
	step(rc, "Crowd", function(ctx)
		fans = Stands.crowd(K, ctx)
	end)
	step(rc, "Masts", function(ctx)
		Masts.build(K, ctx)
	end)
	step(rc, "Board", function(ctx)
		Board.build(K, ctx)
	end)
	step(rc, "Decor", function(ctx)
		Decor.build(K, ctx)
	end)
	local ok, err = pcall(function()
		local types = Types.build(K, rc.blocks)
		Types.apply(types, look.types.default, look.types.default)
	end)
	if not ok then
		warn(`[Map] {rc.age.id}/Arena/Types fehlgeschlagen: {err}`)
	end
	step(rc, "Marker", function(ctx)
		markers(rc, ctx)
	end)

	local folder = rc.folder
	local c = rc.layout.arena.center
	folder:SetAttribute("ArenaOrigin", rc.origin * V3(c.x, c.y, c.z))
	folder:SetAttribute("UseForBattles", rc.config.arena.useForBattles == true)
	folder:SetAttribute("Lights", false)
	folder:SetAttribute("FightActive", false)
	folder:SetAttribute("ArenaType", look.types.default)
	folder:SetAttribute("SpectatorCount", fans)
	folder:SetAttribute("PartBudget", look.budget)
	folders[rc.age.id] = folder
	if rc.ageIndex == 1 then
		homeAge = rc.age.id
	end
	local count = rc.blocks.counter.n
	if count > look.budget then
		warn(`[Map] {rc.age.id}/Arena: {count} Teile, Budget {look.budget} (Config/MapLook/Arena.luau budget).`)
	end
end

--- Ordner MapNeu/<Zeitalter>/Arena (ohne Zeitalter: Heim-Zeitalter). nil, solange nicht gebaut.
function Arena.getFolder(ageId: string?): Folder?
	local id = ageId or homeAge
	if id == nil then
		return nil
	end
	local folder = folders[id]
	if folder == nil or folder.Parent == nil then
		return nil
	end
	return folder
end

--[[
	Kampf-Beginn (on = true) und -Ende (false) in der Arena eines Zeitalters: Attribute FightActive und Lights.
	Das Flutlicht schaltet der Client (ArenaFxController). Rückgabe false, wenn die Arena nicht gebaut ist.
	Aufrufen soll der Kampf-Server, sobald Kämpfe hier laufen (Map.arena.useForBattles).
]]
function Arena.setFightActive(ageId: string?, on: boolean): boolean
	local folder = Arena.getFolder(ageId)
	if folder == nil then
		return false
	end
	folder:SetAttribute("FightActive", on == true)
	folder:SetAttribute("Lights", on == true)
	return true
end

--- Arena-Typ "Land", "Wasser" oder "Luft" (unbekannt = Standard). Rückgabe: gesetzter Typ oder nil.
function Arena.setArenaType(ageId: string?, kind: string): string?
	local folder = Arena.getFolder(ageId)
	if folder == nil then
		return nil
	end
	local types = folder:FindFirstChild("Types")
	if types == nil then
		return nil
	end
	local chosen = Types.apply(types, kind, ArenaLook.types.default)
	folder:SetAttribute("ArenaType", chosen)
	return chosen
end

return Arena
