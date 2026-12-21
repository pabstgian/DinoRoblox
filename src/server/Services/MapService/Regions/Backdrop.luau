--!strict
--[[
	Regions/Backdrop – Landschaft eines Zeitalters rund um Lobby und Arena (Stufe B, LAND, 08.12.2026):
	  Terrain     Wiese, Wege, Flecken, Teiche, sanfte Hügel, Felsen, Berg-Füsse (Workspace.Terrain, LandDetail/Terrain)
	  Berge       Schneeberge als Horizont, zwei Ringe, Kreide mit Vulkanen (LandDetail/Mountains)
	  Wald        Bäume aus Vorlagen je Art, Grösse und Detail-Stufe, Büsche (LandDetail/Trees)
	  Massiv      Design B (Land.massif.enabled): Bergmassiv hinter der Eier-Tribüne, Terrain plus Bäume und Fälle
	              (LandDetail/Massif, gleiche Rechnung wie tools/mapview/massif.py)
	Lagen rechnet LandDetail/Plan (gleiche Rechnung wie tools/mapview/detail_land.py). Werte: Config/MapLook/Land.luau,
	Masse und Berg-Ring: Config/Map.luau (backdrop, getLayout), Farben: Theme des Zeitalters (rc.theme).
	Terrain bleibt aus Platz, Tribüne, Park-Nische und Arena draussen. Niemand kann die Kulisse betreten (Spieler
	bleiben auf Platz und Park-Nische), darum ohne Kollision. Licht und Stimmung je Zeitalter setzt der Client
	(AgeAtmosphereController). Budget: Land.budget je Kopie (Terrain zählt nicht); zu viele Bäume werden ausgedünnt.
	Python-Port: tools/mapview/scene.py (build_backdrop) -> detail_land.py.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(script.Parent.Parent.Contracts)
local Blocks = require(script.Parent.Parent.Blocks)
local Plan = require(script.Parent.LandDetail.Plan)
local LandTerrain = require(script.Parent.LandDetail.Terrain)
local Mountains = require(script.Parent.LandDetail.Mountains)
local Trees = require(script.Parent.LandDetail.Trees)
local Massif = require(script.Parent.LandDetail.Massif)
local Kulisse = require(script.Parent.LandDetail.Kulisse)

local Land =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("Land") :: ModuleScript) :: any

local Backdrop = {}

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--- Rollen ohne Terrain-Farbe melden (wie material_conflicts in detail_land.py). Die Rolle "fall" (Wasser, Lava,
--- Eis der Fälle) ist kein Fels und braucht keine Farbe; Water und Snow haben Standard-Farben.
local function checkColors(ageId: string)
	local spec = Land.terrain.ages[ageId] or Land.terrain.ages.Jura
	for role, name in spec.materials do
		if role ~= "fall" and spec.colors[name] == nil and name ~= "Water" and name ~= "Snow" then
			warn(`[Map] {ageId}/Backdrop: Farbe für {role} = {name} fehlt (Config/MapLook/Land.luau terrain.ages)`)
		end
	end
end

function Backdrop.build(rc: Contracts.RegionCtx)
	local ageId = rc.age.id
	-- Design B: Bergmassiv hinter der Eier-Tribüne (vor dem Plan: Hügel, Felsen, Bäume, Büsche bleiben draussen)
	local massif = if Land.massif and Land.massif.enabled then Massif.new(rc.config, rc.layout, Land, ageId) else nil
	local plan = Plan.make(rc.config, rc.layout, Land, ageId, massif)
	for _, issue in plan.issues do
		warn(`[Map] {ageId}/Backdrop: {issue} (Config/MapLook/Land.luau)`)
	end
	checkColors(ageId)

	if Land.terrain.enabled then
		local ok, err = pcall(LandTerrain.build, plan, Land, rc.origin)
		if not ok then
			warn(`[Map] {ageId}/Backdrop: Terrain fehlgeschlagen: {err}`)
		end
	end

	-- Massiv nach dem Terrain (überschreibt dort die Grundschicht); Teile (Bäume, Fälle) zählen wie die Berge
	local n0 = Blocks.count(rc.blocks)
	if massif then
		if not Land.terrain.enabled then
			LandTerrain.setColors(workspace.Terrain, Land.terrain.ages[ageId] or Land.terrain.ages.Jura)
		end
		local ok, err = pcall(Massif.build, massif, rc.blocks, rc.folder, rc.theme, rc.origin)
		if not ok then
			warn(`[Map] {ageId}/Backdrop: Massiv fehlgeschlagen: {err}`)
		end
	end

	local atmo = Land.atmosphere.ages[ageId]
	local haze: Color3 = if atmo then atmo.atmosphere.color else Color3.fromRGB(200, 196, 190)
	local mountains = folderIn(rc.folder, "Mountains")
	local hasKulisse = Kulisse.available(Land, ageId)
	local kulisseParts = 0
	if hasKulisse then
		-- 19.12.2026: Blender-Berge statt der Würfel-Berge
		local ok, err = pcall(function()
			kulisseParts = Kulisse.build(Land, ageId, rc.blocks, folderIn(rc.folder, "Kulisse"), rc.origin) -- Name liest SkyWorldSkyController
		end)
		if not ok then
			warn(`[Map] {ageId}/Backdrop: Kulisse fehlgeschlagen: {err}`)
		end
	else
		Mountains.build(plan, Land, rc.theme, Blocks.sub(rc.blocks, mountains), haze)
	end
	local used = Blocks.count(rc.blocks) - n0

	local allowed = Land.budget - Land.budgetReserve - used
	local counts = Trees.build(plan, Land, rc.theme, rc.blocks, rc.folder, allowed)

	local n = Blocks.count(rc.blocks)
	rc.folder:SetAttribute("Trees", counts.trees)
	rc.folder:SetAttribute("TreesDropped", counts.dropped)
	rc.folder:SetAttribute("MountainParts", used)
	rc.folder:SetAttribute("KulisseParts", kulisseParts)
	if n > Land.budget then
		warn(`[Map] {ageId}/Backdrop: {n} Teile, Budget {Land.budget} (Config/MapLook/Land.luau budget).`)
	end
end

return Backdrop
