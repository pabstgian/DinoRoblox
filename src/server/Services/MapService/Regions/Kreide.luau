--!strict
--[[
	Regions/Kreide – Ebene Kreide (3 Zonen, Etappen Kreide_1 bis Kreide_3) als Platzhalter (Neubau Phase 1).
	Phase 2: Agent "Ebene 3 Kreide". Dieses Modul gehört ihm allein.

	Heute: gemeinsamer Platzhalter-Bau (MapService/Level.luau): Boden je Zone, Felswände, ein Zeitportal pro Zone.
	Phase 2 ersetzt den Aufruf von Level.build durch eigenen Bau im Ordner rc.folder. Regeln (docs/systeme/Map.md 6):
	  - nur innerhalb von Map.getLayout().regions.Kreide bauen, Boden-Oberkante level.floorY;
	  - Portale weiter über Level.portal(rc, zone, parent) (Vertrag) oder mit denselben Namen und Attributen;
	  - Teile-Budget Config/Map.luau budgets.Kreide einhalten, Deko ohne Kollision.
]]

local Contracts = require(script.Parent.Parent.Contracts)
local Level = require(script.Parent.Parent.Level)

local Kreide = {}

function Kreide.build(rc: Contracts.RegionCtx)
	local level = Level.find(rc, "Kreide")
	if level == nil then
		warn("[Map] Ebene Kreide fehlt im Layout (Config/Map.luau levels.list).")
		return
	end
	Level.build(rc, level)
end

return Kreide
