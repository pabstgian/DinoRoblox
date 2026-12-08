--!strict
--[[
	Regions/Eiszeit – Ebene Eiszeit (3 Zonen, Etappen Eiszeit_1 bis Eiszeit_3) als Platzhalter (Neubau Phase 1).
	Phase 2: Agent "Ebene 4 Eiszeit". Dieses Modul gehört ihm allein.

	Heute: gemeinsamer Platzhalter-Bau (MapService/Level.luau): Boden je Zone, Felswände, ein Zeitportal pro Zone.
	Phase 2 ersetzt den Aufruf von Level.build durch eigenen Bau im Ordner rc.folder. Regeln (docs/systeme/Map.md 6):
	  - nur innerhalb von Map.getLayout().regions.Eiszeit bauen, Boden-Oberkante level.floorY;
	  - Portale weiter über Level.portal(rc, zone, parent) (Vertrag) oder mit denselben Namen und Attributen;
	  - Teile-Budget Config/Map.luau budgets.Eiszeit einhalten, Deko ohne Kollision.
]]

local Contracts = require(script.Parent.Parent.Contracts)
local Level = require(script.Parent.Parent.Level)

local Eiszeit = {}

function Eiszeit.build(rc: Contracts.RegionCtx)
	local level = Level.find(rc, "Eiszeit")
	if level == nil then
		warn("[Map] Ebene Eiszeit fehlt im Layout (Config/Map.luau levels.list).")
		return
	end
	Level.build(rc, level)
end

return Eiszeit
