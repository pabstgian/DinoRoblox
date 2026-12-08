--!strict
--[[
	Regions/Fuser – Hybrid-Fuser in der Mitte der Lobby als Platzhalter (Neubau Phase 1).
	Phase 2: Agent "Hybrid-Fuser" (Gerät nach Referenz 09: Sockel, Glaskuppeln links und rechts, Röhren dahinter,
	Bildschirm vorne; silberne und dunkle Metallteile, Bernstein-Akzente, DNA-Spirale in den Röhren).

	Vertrag: Zonen-Model "Lab" (Zone = "Lab", Kind = "Lab") wie das alte DNA-Labor, damit MenuController und
	LobbyController ohne Änderung das Fuser-Menü öffnen. Anzeigename "Hybrid-Fuser" (Config/Map.luau text.zones).
	Lage und Grösse: Config/Map.luau stations (id "Fuser"). Vorne (Prompt, Bildschirm) zeigt zum Spawn.
	Python-Port: tools/mapview/scene.py (build_fuser).
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Fuser = {}

local V3 = Vector3.new

function Fuser.build(rc: Contracts.RegionCtx)
	local cfg = rc.config
	local bo = cfg.blockout
	local def: any = nil
	for _, station in cfg.stations do
		if station.id == "Fuser" then
			def = station
		end
	end
	if def == nil then
		warn("[Map] Station Fuser fehlt in Config/Map.luau.")
		return
	end
	local info = cfg.text.zones[def.zone]
	local frame = CFrame.new(def.pos[1], def.floorY or 0, def.pos[2]) * CFrame.Angles(0, math.rad(def.face), 0)
	local model, ctx = Contracts.zone(rc, rc.folder, {
		zone = def.zone,
		kind = def.kind,
		displayName = info.name,
		action = info.action,
		color = bo.accent,
		frame = frame,
		attributes = { StationId = def.id },
	})
	local w, d, h = def.size[1], def.size[2], def.height
	local neon = { material = Enum.Material.Neon, shadow = false }

	Blocks.box(ctx, "Base", V3(0, 0.6, 0), V3(w, 1.2, d), bo.floorAlt, { shadow = false })
	Blocks.box(ctx, "Core", V3(0, 1.2 + h * 0.35, 2), V3(w * 0.4, h * 0.7, d * 0.5), bo.terrace)
	for _, side in { -1, 1 } do
		Blocks.box(ctx, "Dome", V3(side * w * 0.32, 1.2 + 6, 0), V3(12, 12, 12), bo.floorAlt, { transparency = 0.35 })
		Blocks.box(ctx, "Tube", V3(side * 6, 1.2 + (h - 1.2) / 2, d / 2 - 3), V3(3, h - 1.2, 3), bo.accent, neon)
	end
	local screen = Blocks.box(ctx, "Screen", V3(0, 5, -d / 2 + 2), V3(w * 0.4, 6, 1), bo.accent, neon)
	Blocks.light(screen, bo.accent, 20, 1)
	-- STUDIO-TEST: Prompt vor dem Bildschirm erreichbar (14 Studs), Name über der Kuppel lesbar?
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 3)), V3(0, h + cfg.labels.above, 0))
end

return Fuser
