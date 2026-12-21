--!strict
--[[
	ModelData – Bauteil-Daten aller Dino-Modelle.

	Die Dateien in Dinos/, Hybrids/ und Fantasy/ werden von tools/modelgen/build.py erzeugt
	(nicht von Hand ändern). Gebaut wird daraus zur Laufzeit mit Shared.Modules.DinoBuilder.

	    local ModelData = require(ReplicatedStorage.Shared.ModelData)
	    local def = ModelData.get("TyrannosaurusRex")   -- nil, wenn es (noch) kein Modell gibt

	Format einer Datei (format = 1):
	    id, bodyPlan, format, partCount, partCountLow, size = {x, y, z} (Studs bei Massstab 1)
	    palette = { g = {r,g,b}, gl = ..., ... }            -- 11 Farbrollen, 0..1
	    joints  = { { name, parent, x, y, z }, ... }         -- Drehpunkte, Eltern zuerst; "Root" am Boden (0,0,0)
	    parts   = { { name, joint, role, shape, lod, {sx,sy,sz}, {x,y,z}, {qx,qy,qz,qw}?, mat = "Neon"? }, ... }
	              shape: "B" Block, "W" Keil (WedgePart), "P" Pyramide (CornerWedgePart)
	              lod:   1 = immer, 2 = nur bei detail "full"
	              Position relativ zum Gelenk-Drehpunkt, Rotation als Quaternion (fehlt = keine Drehung)
	Koordinaten: Roblox-Achsen, Modell schaut nach -Z (LookVector), Y = oben, Boden = Y 0.
]]

export type PartRow = { any }
export type JointRow = { any }
export type ModelDef = {
	id: string,
	bodyPlan: string,
	format: number,
	partCount: number,
	partCountLow: number,
	size: { number },
	palette: { [string]: { number } },
	joints: { JointRow },
	parts: { PartRow },
}

-- 18.12.2026: "Special" = Special-Dinos (zuerst die 5 Limited aus dem Shop-Paket; Modelle aus ServerStorage.SpecialDinos_Entwurf)
local FOLDERS = { "Dinos", "Hybrids", "Fantasy", "Godly", "Special", "Dragons" } -- 20.12.2026: "Dragons" = Drachen der Drachenwelt (Config/Dragons, Spalte model)

local ModelData = {}

local cache: { [string]: ModelDef } = {}

local function findModule(id: string): ModuleScript?
	for _, folderName in FOLDERS do
		local folder = script:FindFirstChild(folderName)
		if folder then
			local m = folder:FindFirstChild(id)
			if m and m:IsA("ModuleScript") then
				return m
			end
		end
	end
	return nil
end

--- Modell-Daten zu einer Dino-/Hybrid-/Fantasy-ID oder nil.
function ModelData.get(id: string): ModelDef?
	local hit = cache[id]
	if hit then
		return hit
	end
	local m = findModule(id)
	if not m then
		return nil
	end
	local ok, data = pcall(require, m)
	if not ok or type(data) ~= "table" then
		warn("[ModelData] Laden fehlgeschlagen: " .. id .. " – " .. tostring(data))
		return nil
	end
	local def = data :: ModelDef
	cache[id] = def
	return def
end

--- true, wenn es Modell-Daten zu dieser ID gibt.
function ModelData.has(id: string): boolean
	return findModule(id) ~= nil
end

--- Alle vorhandenen Modell-IDs (sortiert).
function ModelData.list(): { string }
	local out = {}
	for _, folderName in FOLDERS do
		local folder = script:FindFirstChild(folderName)
		if folder then
			for _, child in folder:GetChildren() do
				if child:IsA("ModuleScript") then
					table.insert(out, child.Name)
				end
			end
		end
	end
	table.sort(out)
	return out
end

return ModelData
