--!strict
--[[
	SkyMaterials – legt die Sim-Materialien (MaterialService/SimStyle, wie die Haupt-Lobby) auf ein Drachenwelt-Set.

	MaterialService hat Basis-Overrides (Rock -> "Sim Rock", Grass -> "Sim Grass" usw.): Es reicht, das
	Grundmaterial zu setzen. Ausnahme "Stufe": Plastic + MaterialVariant "Sim Stufe".
	Regeln (Teilname -> Klasse, Klasse -> Material je Thema) stehen in Config.MapLook.SkyWorld.materials.
	Nur Teile mit SmoothPlastic werden geändert: Neon, Glas, Metall, Stoff, Eis und die Ei-Modelle bleiben.
	Farben bleiben gleich (die Textur wird mit der Teilfarbe eingefärbt). Keine neuen Teile.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyMaterials = {}

local function config(): any
	local sky = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript) :: any
	return sky.materials
end

--- Setzt die Materialien im ganzen Set-Ordner. Gibt die Zahl geänderter Teile zurück.
function SkyMaterials.apply(setFolder: Instance, setId: string): number
	local cfg = config()
	if not cfg then
		return 0
	end
	local theme = cfg.themes[setId]
	if not theme then
		return 0
	end
	local skip = cfg.skipAncestors or {}
	local changed = 0
	for i, d in setFolder:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic then
			local class = cfg.classes[d.Name]
			local mat = class and theme[class]
			if mat then
				local blocked = false
				for _, a in skip do
					if d:FindFirstAncestor(a) then
						blocked = true
						break
					end
				end
				if not blocked then
					if mat == "Stufe" then
						d.Material = Enum.Material.Plastic
						d.MaterialVariant = "Sim Stufe"
					else
						d.Material = (Enum.Material :: any)[mat]
					end
					changed += 1
				end
			end
		end
		if i % 2000 == 0 then
			task.wait()
		end
	end
	setFolder:SetAttribute("SimMaterials", changed)
	return changed
end

--- Macht apply rückgängig (zurück auf SmoothPlastic), z. B. für Vorher-Bilder.
function SkyMaterials.revert(setFolder: Instance): number
	local cfg = config()
	if not cfg then
		return 0
	end
	local keep = {
		[Enum.Material.SmoothPlastic] = true, [Enum.Material.Neon] = true, [Enum.Material.Glass] = true,
		[Enum.Material.Metal] = true, [Enum.Material.Fabric] = true, [Enum.Material.Ice] = true,
	}
	local n = 0
	for _, d in setFolder:GetDescendants() do
		if d:IsA("BasePart") and cfg.classes[d.Name] and not keep[d.Material]
			and (d.Material ~= Enum.Material.Plastic or d.MaterialVariant == "Sim Stufe") then
			d.Material = Enum.Material.SmoothPlastic
			d.MaterialVariant = ""
			n += 1
		end
	end
	return n
end

return SkyMaterials
