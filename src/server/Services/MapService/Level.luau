--!strict
--[[
	Level – gemeinsamer Platzhalter-Bau einer Ebene (Zeitalter) mit 3 Zonen (Neubau Phase 1).

	Die Module Regions/Trias, Jura, Kreide, Eiszeit rufen Level.build(rc, level). Ein Phase-2-Agent ersetzt in
	SEINEM Modul den Aufruf durch eigenen Bau und kann Level.portal(...) weiter nutzen (Vertrag fertig).

	Baut pro Ebene (Ordner MapNeu/<Welt>):
	  Ground    Boden je Zone (abwechselnd hell/dunkel), Boden der Lücken zwischen den Zonen
	  Walls     Felswände links und rechts; bei der letzten Ebene den Abschluss im Norden
	  Portals   ein Zeitportal pro Zone (Zonen-Model, PortalId = Etappen-ID, Plane, LobbySwirl)
	Die Glückswände, Sperren und Gürtel baut Regions/LuckWalls.
	Python-Port: tools/mapview/scene.py (build_level). Bei Änderungen dort nachziehen.
]]

local Blocks = require(script.Parent.Blocks)
local Contracts = require(script.Parent.Contracts)

local Level = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--[[
	Zeitportal einer Zone als Platzhalter mit vollem Vertrag. `zone` = Eintrag aus Map.getLayout().zones.
	Rückgabe: das Zonen-Model.
]]
function Level.portal(rc: Contracts.RegionCtx, zone: any, parent: Instance): Model
	local cfg = rc.config
	local bo = cfg.blockout
	local p = cfg.portals
	local frame = CFrame.new(zone.portal.x, zone.floorY, zone.portal.z) * CFrame.Angles(0, math.rad(zone.portal.face), 0)
	local model, ctx = Contracts.zone(rc, parent, {
		zone = zone.zoneName,
		kind = "Portal",
		displayName = zone.name,
		action = cfg.text.portalAction,
		color = bo.accent,
		portalId = zone.stageId,
		frame = frame,
		attributes = { StageId = zone.stageId, World = zone.world, Stage = zone.stage, StageOrder = zone.order },
	})
	local w, d, h = p.size[1], p.size[2], p.height
	local pw = p.plane.width
	Blocks.box(ctx, "Step", V3(0, 0.5, 0), V3(w, 1, d), bo.floorAlt, { shadow = false })
	for _, side in { -1, 1 } do
		Blocks.box(ctx, "Pillar", V3(side * (pw / 2 + 2), 1 + (h - 6) / 2, 0), V3(4, h - 6, 4), bo.terrace)
	end
	Blocks.box(ctx, "Lintel", V3(0, h - 2.5, 0), V3(pw + 12, 5, 5), bo.cliff)
	Blocks.box(ctx, "Accent", V3(0, h - 2.5, -2.8), V3(pw + 8, 1.2, 0.4), bo.accent, { material = Enum.Material.Neon, shadow = false })
	Contracts.portalCore(rc, ctx, bo.accent)
	-- STUDIO-TEST: PortalLocks-Schleier und Etappen-Leiste vor "Plane" (Blick nach Süden) richtig?
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 2)), V3(0, h + cfg.labels.above, 0), cfg.text.portalAction)
	return model
end

--- Ganze Ebene als Platzhalter. `level` = Eintrag aus Map.getLayout().levels.
function Level.build(rc: Contracts.RegionCtx, level: any)
	local cfg = rc.config
	local lv = cfg.levels
	local bo = cfg.blockout
	local thick = cfg.lobby.floorThickness
	local fh = lv.floorHalf
	local outer = fh + lv.sideWallThickness
	local y = level.floorY

	local groundCtx = Blocks.sub(rc.blocks, folderIn(rc.folder, "Ground"))
	for i, zone in level.zones do
		local r = zone.rect
		local color = if i % 2 == 0 then bo.floorAlt else bo.floor
		Blocks.rect(groundCtx, "Floor_" .. zone.stageId, r.xMin, r.xMax, r.zMin, r.zMax, -thick, y, color, { shadow = false })
		if i > 1 then
			Blocks.rect(groundCtx, "Gap_" .. zone.stageId, -fh, fh, r.zMax, r.zMax + lv.zoneGap, -thick, y, bo.ramp, { shadow = false })
		end
	end

	local wallCtx = Blocks.sub(rc.blocks, folderIn(rc.folder, "Walls"))
	local R = level.rect
	Blocks.rect(wallCtx, "WallW", -outer, -fh, R.zMin, R.zMax, -thick, y + level.wallHeight, bo.cliff)
	Blocks.rect(wallCtx, "WallE", fh, outer, R.zMin, R.zMax, -thick, y + level.wallHeight, bo.cliff)
	if level.index == #rc.layout.levels then
		local cap = rc.layout.endCap
		local cr = cap.rect
		Blocks.rect(wallCtx, "EndCap", cr.xMin, cr.xMax, cr.zMin, cr.zMax, -thick, cap.floorY + cap.height, bo.cliff)
	end

	local portals = folderIn(rc.folder, "Portals")
	for _, zone in level.zones do
		local ok, err = pcall(Level.portal, rc, zone, portals)
		if not ok then
			warn(`[Map] Portal {zone.stageId} fehlgeschlagen: {err}`)
		end
	end
end

--- Ebene nach Welt-ID aus dem Layout.
function Level.find(rc: Contracts.RegionCtx, worldId: string): any
	for _, level in rc.layout.levels do
		if level.world == worldId then
			return level
		end
	end
	return nil
end

return Level
