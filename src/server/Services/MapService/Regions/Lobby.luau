--!strict
--[[
	Regions/Lobby – Lobby-Schlucht als graue Klötze (Neubau Phase 1). Phase 2: Agent "Lobby-Schlucht".

	Baut in MapNeu/Lobby:
	  Ground     Platz-Boden und Boden der Trichter-Bänder
	  Mountains  Terrassen (W, S, O), Tribüne (Mitte Süd), Bergkamm, Trichter-Wände (Nord)
	  Stations   Spawn und alle Stationen mit region = "Lobby" (Kampf-Tor, Bestenlisten, Shop, Handel, Park, VIP)
	Den Hybrid-Fuser baut Regions/Fuser (eigener Agent).

	Masse: Config/Map.luau (lobby, spawn, stations, boards, vip). Lage: Map.getLayout().lobby.
	Python-Port: tools/mapview/scene.py (build_lobby). Bei Änderungen dort nachziehen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Leaderboards = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript
) :: any

local Lobby = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--- Stations-Rahmen im Map-Rahmen: Boden der Station, lokal -Z = vorne.
local function frameOf(def: any): CFrame
	return CFrame.new(def.pos[1], def.floorY or 0, def.pos[2]) * CFrame.Angles(0, math.rad(def.face), 0)
end

local function zoneFor(rc: Contracts.RegionCtx, def: any, parent: Instance): (Model, Blocks.Ctx)
	local info = rc.config.text.zones[def.zone]
	return Contracts.zone(rc, parent, {
		zone = def.zone,
		kind = def.kind,
		displayName = info.name,
		action = info.action,
		color = rc.config.blockout.accent,
		frame = frameOf(def),
		attributes = { StationId = def.id },
	})
end

---------------------------------------------------------------------------
-- Boden und Berge
---------------------------------------------------------------------------

local function ground(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local L = rc.layout.lobby
	local ctx = Blocks.sub(rc.blocks, parent)
	local thick = cfg.lobby.floorThickness
	local p = L.plaza
	Blocks.rect(ctx, "PlazaFloor", p.xMin, p.xMax, p.zMin, p.zMax, -thick, 0, cfg.blockout.floor, { shadow = false })
	for i, band in L.funnel do
		Blocks.rect(ctx, "FunnelFloor" .. i, -band.openHalf, band.openHalf, band.zMin, band.zMax, -thick, 0, cfg.blockout.floor, { shadow = false })
	end
end

local function mountains(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local lobby = cfg.lobby
	local L = rc.layout.lobby
	local bo = cfg.blockout
	local ctx = Blocks.sub(rc.blocks, parent)
	local thick = lobby.floorThickness
	local half = lobby.plazaHalf
	local outer = L.outerHalf
	local ridgeInner = L.ridgeInner
	local stands = lobby.stands
	local sh = stands.halfWidth

	-- Terrassen: jede Stufe ein Block je Seite, von der Innenkante bis zum Bergkamm.
	for _, tier in L.tiers do
		local i, inner, top = tier.index, tier.inner, tier.top
		Blocks.rect(ctx, "TierW" .. i, -ridgeInner, -inner, -half, ridgeInner, -thick, top, bo.terrace)
		Blocks.rect(ctx, "TierE" .. i, inner, ridgeInner, -half, ridgeInner, -thick, top, bo.terrace)
		if i >= stands.fromTier then
			Blocks.rect(ctx, "TierS" .. i .. "W", -ridgeInner, -sh, inner, ridgeInner, -thick, top, bo.terrace)
			Blocks.rect(ctx, "TierS" .. i .. "E", sh, ridgeInner, inner, ridgeInner, -thick, top, bo.terrace)
		else
			Blocks.rect(ctx, "TierS" .. i, -ridgeInner, ridgeInner, inner, ridgeInner, -thick, top, bo.terrace)
		end
	end

	-- Tribüne: feine Stufen in der Mitte des Südbergs, ab Stufe `fromTier` (gleiche Neigung wie die Terrassen).
	local from = math.clamp(stands.fromTier, 1, #L.tiers)
	local baseTop = if from > 1 then L.tiers[from - 1].top else 0
	local zStart = L.tiers[from].inner
	local rise = lobby.terraces.rise
	local steps = math.floor((#L.tiers - from + 1) * rise / stands.stepRise + 0.5)
	for k = 1, steps do
		Blocks.rect(
			ctx,
			"StandStep" .. k,
			-sh,
			sh,
			zStart + (k - 1) * stands.stepDepth,
			ridgeInner,
			baseTop,
			baseTop + k * stands.stepRise,
			bo.floorAlt
		)
	end

	-- Bergkamm: gleich lange Abschnitte mit eigener Höhe.
	local ridge = lobby.ridge
	local westLen = (outer + half) / #ridge.west
	for j, h in ridge.west do
		local z0 = -half + (j - 1) * westLen
		Blocks.rect(ctx, "RidgeW" .. j, -outer, -ridgeInner, z0, z0 + westLen, -thick, h, bo.cliff)
	end
	local eastLen = (outer + half) / #ridge.east
	for j, h in ridge.east do
		local z0 = -half + (j - 1) * eastLen
		Blocks.rect(ctx, "RidgeE" .. j, ridgeInner, outer, z0, z0 + eastLen, -thick, h, bo.cliff)
	end
	local southLen = 2 * outer / #ridge.south
	for j, h in ridge.south do
		local x0 = -outer + (j - 1) * southLen
		Blocks.rect(ctx, "RidgeS" .. j, x0, x0 + southLen, ridgeInner, outer, -thick, h, bo.cliff)
	end

	-- Trichter: Wände der offenen Nordseite, Band für Band enger bis zur Gang-Breite.
	for i, band in L.funnel do
		Blocks.rect(ctx, "FunnelW" .. i, -outer, -band.openHalf, band.zMin, band.zMax, -thick, lobby.funnel.height, bo.cliff)
		Blocks.rect(ctx, "FunnelE" .. i, band.openHalf, outer, band.zMin, band.zMax, -thick, lobby.funnel.height, bo.cliff)
	end
end

---------------------------------------------------------------------------
-- Stationen (Platzhalter mit Vertrag)
---------------------------------------------------------------------------

--- Tor (Kampf-Tor, Park-Eingang): zwei Pfeiler, Sturz, dunkle Öffnung, Bernstein-Band.
local function gate(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local bo = rc.config.blockout
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	for _, side in { -1, 1 } do
		Blocks.box(ctx, "Pillar", V3(side * (w / 2 - 3), h / 2, 0), V3(6, h, d), bo.terrace)
	end
	Blocks.box(ctx, "Lintel", V3(0, h - 3, 0), V3(w, 6, d), bo.cliff)
	Blocks.box(ctx, "Opening", V3(0, (h - 6) / 2, d / 2 - 0.5), V3(w - 12, h - 6, 1), bo.opening)
	Blocks.box(ctx, "Accent", V3(0, h - 3, -d / 2 - 0.3), V3(w - 4, 2, 0.6), bo.accent, { material = Enum.Material.Neon, shadow = false })
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 3)), V3(0, h + rc.config.labels.above, 0))
end

--- Stand (Shop, Handels-Ecke): Sockel, Rückwand, Theke mit Bernstein-Kante, Dach.
local function stand(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local bo = rc.config.blockout
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	Blocks.box(ctx, "Base", V3(0, 0.5, 0), V3(w, 1, d), bo.floorAlt, { shadow = false })
	Blocks.box(ctx, "Back", V3(0, h / 2, d / 2 - 2), V3(w, h, 4), bo.terrace)
	Blocks.box(ctx, "Counter", V3(0, 2, -d / 2 + 2.5), V3(w - 4, 4, 3), bo.terrace)
	Blocks.box(ctx, "Accent", V3(0, 3, -d / 2 + 0.85), V3(w - 4, 1.2, 0.3), bo.accent, { material = Enum.Material.Neon, shadow = false })
	Blocks.box(ctx, "Roof", V3(0, h + 0.5, 0), V3(w + 2, 1, d + 2), bo.cliff)
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 3)), V3(0, h + rc.config.labels.above, 0))
end

--- Bestenlisten-Wand: Rückwand am Terrassen-Fuss, eine Tafel je Liste (Config/Leaderboards.order).
local function boards(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local bo = cfg.blockout
	local b = cfg.boards
	local model, ctx = zoneFor(rc, def, parent)
	local w, d, h = def.size[1], def.size[2], def.height
	Blocks.box(ctx, "BoardWall", V3(0, h / 2, 0), V3(w, h, d), bo.terrace)
	local order: { string } = Leaderboards.order or {}
	local n = #order
	local bw, bh = b.size[1], b.size[2]
	for i, boardId in order do
		local x = (i - (n + 1) / 2) * b.spacing
		local y = b.bottom + bh / 2
		Blocks.box(ctx, "BoardFrame", V3(x, y, -d / 2 - 0.2), V3(bw + 1.6, bh + 1.6, 0.4), bo.accent, { shadow = false })
		Contracts.board(rc, ctx, boardId, Leaderboards.byId and Leaderboards.byId[boardId], CFrame.new(x, y, -d / 2 - 0.6), V3(bw, bh, 0.4))
	end
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 5)), V3(0, h + cfg.labels.above, 0))
end

--- VIP-Lounge: geschlossenes Haus auf Terrasse 1, goldene Tür unten am Terrassen-Fuss, Marker für das Versetzen.
local function vip(rc: Contracts.RegionCtx, def: any, parent: Instance)
	local cfg = rc.config
	local bo = cfg.blockout
	local v = cfg.vip
	local model, ctx = zoneFor(rc, def, parent)
	local frame = frameOf(def)
	local w, d, h = def.size[1], def.size[2], def.height
	-- Haus (geschlossen: hinein nur per Server)
	Blocks.box(ctx, "Floor", V3(0, 0.3, 0), V3(w, 0.6, d), bo.floorAlt, { shadow = false })
	Blocks.box(ctx, "WallFront", V3(0, h / 2, -d / 2 + 0.75), V3(w, h, 1.5), bo.terrace)
	Blocks.box(ctx, "WallBack", V3(0, h / 2, d / 2 - 0.75), V3(w, h, 1.5), bo.terrace)
	for _, side in { -1, 1 } do
		Blocks.box(ctx, "WallSide", V3(side * (w / 2 - 0.75), h / 2, 0), V3(1.5, h, d - 3), bo.terrace)
	end
	Blocks.box(ctx, "Roof", V3(0, h + 0.5, 0), V3(w + 2, 1, d + 2), bo.cliff)
	Blocks.box(ctx, "RoofAccent", V3(0, h + 1.2, -d / 2 - 0.6), V3(w, 0.8, 0.8), bo.accent, { material = Enum.Material.Neon, shadow = false })

	-- Tür am Terrassen-Fuss (Platz-Ebene), im Map-Rahmen
	local doorX, doorZ = v.door[1], v.door[2]
	local dw, dh = v.doorSize[1], v.doorSize[2]
	local mapCtx = Blocks.sub(rc.blocks, model)
	Blocks.rect(mapCtx, "DoorFrame", doorX - dw / 2 - 2, doorX + dw / 2 + 2, doorZ - 1.4, doorZ, 0, dh + 2, bo.terrace)
	local door = Blocks.rect(mapCtx, "Door", doorX - dw / 2, doorX + dw / 2, doorZ - 2, doorZ - 1.4, 0, dh, bo.accent, { material = Enum.Material.Neon, shadow = false })
	if door then
		Blocks.light(door, bo.accent, 18, 1)
	end

	-- Marker (Vertrag): Hüfte der Figur ca. 3,5 Studs über dem Boden
	local outsidePos = V3(doorX, 3.5, doorZ - v.outsideDistance)
	Blocks.marker(mapCtx, "VipOutside", CFrame.lookAt(outsidePos, V3(0, 3.5, 0)))
	Blocks.marker(ctx, "VipInside", CFrame.lookAt(V3(0, 0.6 + 3.5, 2), V3(0, 0.6 + 3.5, d)))
	local exitAnchor = Blocks.marker(ctx, "VipExitAnchor", CFrame.new(0, 2.2, -d / 2 + 4))
	if rc.live then
		local exitPrompt = Blocks.prompt(exitAnchor, cfg.text.vipExitObject, cfg.text.vipExitAction, cfg.prompt, "VipExitPrompt")
		exitPrompt:SetAttribute("LobbyAction", "VipExit")
	end

	-- Prompt-Anker und Name an der Tür (Stations-Rahmen der Lounge)
	local anchorLocal = frame:PointToObjectSpace(V3(doorX, 3, doorZ - 4))
	local labelLocal = frame:PointToObjectSpace(V3(doorX, dh + cfg.labels.above, doorZ - 2))
	local anchor = Contracts.finishZone(rc, model, ctx, anchorLocal, labelLocal)
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "VipEnter")
	end
end

local builders: { [string]: (rc: Contracts.RegionCtx, def: any, parent: Instance) -> () } = {
	Battle = gate,
	Park = gate,
	Shop = stand,
	Trade = stand,
	Leaderboards = boards,
	Vip = vip,
}

local function stations(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	-- Spawn: auf dem Platz, Blick wie `face`
	local sp = cfg.spawn
	local size = V3(sp.size[1], sp.size[2], sp.size[3])
	local spawnCf = CFrame.new(sp.pos[1], size.Y / 2, sp.pos[2]) * CFrame.Angles(0, math.rad(sp.face), 0)
	Contracts.spawn(rc, Blocks.sub(rc.blocks, parent), spawnCf, size, cfg.blockout.spawn)

	for _, def in cfg.stations do
		if def.region == "Lobby" then
			local builder = builders[def.kind]
			if builder then
				local ok, err = pcall(builder, rc, def, parent)
				if not ok then
					warn(`[Map] Station {def.id} fehlgeschlagen: {err}`)
				end
			else
				warn(`[Map] Kein Bauplan für Station {def.id} (Art {def.kind}).`)
			end
		end
	end
end

function Lobby.build(rc: Contracts.RegionCtx)
	ground(rc, folderIn(rc.folder, "Ground"))
	mountains(rc, folderIn(rc.folder, "Mountains"))
	stations(rc, folderIn(rc.folder, "Stations"))
end

return Lobby
