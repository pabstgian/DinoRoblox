--!strict
--[[
	Regions/Trias – Ebene Trias (3 Zonen, Etappen Trias_1 bis Trias_3) als Platzhalter (Neubau Phase 1).
	Phase 2: Agent "Gang + Ebene 1 Trias". Dieses Modul gehört ihm allein.

	Heute: gemeinsamer Platzhalter-Bau (MapService/Level.luau): Boden je Zone, Felswände, ein Zeitportal pro Zone.
	Phase 2 ersetzt den Aufruf von Level.build durch eigenen Bau im Ordner rc.folder. Regeln (docs/systeme/Map.md 6):
	  - nur innerhalb von Map.getLayout().regions.Trias bauen, Boden-Oberkante level.floorY;
	  - Portale weiter über Level.portal(rc, zone, parent) (Vertrag) oder mit denselben Namen und Attributen;
	  - Teile-Budget Config/Map.luau budgets.Trias einhalten, Deko ohne Kollision.
]]

local Contracts = require(script.Parent.Parent.Contracts)
local Level = require(script.Parent.Parent.Level)

local Trias = {}

function Trias.build(rc: Contracts.RegionCtx)
	local level = Level.find(rc, "Trias")
	if level == nil then
		warn("[Map] Ebene Trias fehlt im Layout (Config/Map.luau levels.list).")
		return
	end
	Level.build(rc, level)
end

return Trias
