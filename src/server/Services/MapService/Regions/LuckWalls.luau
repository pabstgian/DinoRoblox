--!strict
--[[
	Regions/LuckWalls – Gürtel zwischen den Zeitaltern, grosse Glückswände und kleine Zonen-Sperren (Phase 1:
	Datenmodell und Platzhalter). Phase 2: Agent "Glückswände (Optik + Server-Prüfung)".

	Baut in MapNeu/LuckWalls:
	  Belts   je Gürtel: Rampe (alte auf neue Bodenhöhe), Plattform, Felswände links und rechts
	  Walls   je Wand aus Map.getLuckWalls(): leuchtende Fläche (rot = gesperrt), Pfosten/Pfeiler, Schild

	Datenmodell (am Teil der Wandfläche, Name = Wand-ID, z. B. "Wall_Jura_1"):
	  Attribute LuckWall = true, Kind = "big" | "small", StageId, World, Threshold0 (Schwelle bei 0 Rebirths, nur
	  Anzeige); Tag "MapLuckWall" (nur live). Die Schwelle zählt immer zur Laufzeit: Worlds.getThreshold(StageId,
	  Rebirths des Spielers). Das Schild zeigt in Phase 1 den Wert bei 0 Rebirths; Phase 2 zeigt pro Spieler
	  (Client) Schwelle und Fortschritt und färbt die Wand grün, wenn Worlds.isUnlocked(...).
	Kollision: Config/Map.luau luckWalls.collide (Phase 1 false = alle laufen durch).
	Python-Port: tools/mapview/scene.py (build_luckwalls).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Worlds = require(ConfigFolder:WaitForChild("Worlds") :: ModuleScript) :: any
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript) :: any

local LuckWalls = {}

local V3 = Vector3.new

local function folderIn(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function belts(rc: Contracts.RegionCtx, parent: Instance)
	local cfg = rc.config
	local lv = cfg.levels
	local bo = cfg.blockout
	local ctx = Blocks.sub(rc.blocks, parent)
	local thick = cfg.lobby.floorThickness
	local fh = lv.floorHalf
	local outer = fh + lv.sideWallThickness
	local previous: any = nil
	for _, level in rc.layout.levels do
		local b = level.belt
		if b and previous then
			local id = level.id
			Blocks.rect(ctx, "BeltBase_" .. id, -fh, fh, b.rampZMin, b.zMax, -thick, b.fromY, bo.ramp, { shadow = false })
			Blocks.rampNorth(ctx, "BeltRamp_" .. id, -fh, fh, b.rampZMin, b.zMax, b.fromY, b.toY, bo.ramp, { shadow = false })
			Blocks.rect(ctx, "BeltPlatform_" .. id, -fh, fh, b.zMin, b.rampZMin, -thick, b.toY, bo.floor, { shadow = false })
			local top = math.max(previous.floorY + previous.wallHeight, level.floorY + level.wallHeight)
			Blocks.rect(ctx, "BeltWallW_" .. id, -outer, -fh, b.zMin, b.zMax, -thick, top, bo.cliff)
			Blocks.rect(ctx, "BeltWallE_" .. id, fh, outer, b.zMin, b.zMax, -thick, top, bo.cliff)
		end
		previous = level
	end
end

local function markWall(rc: Contracts.RegionCtx, part: BasePart, wall: any, threshold: number)
	part:SetAttribute("LuckWall", true)
	part:SetAttribute("Kind", wall.kind)
	part:SetAttribute("StageId", wall.stageId)
	part:SetAttribute("World", wall.world)
	part:SetAttribute("Threshold0", threshold)
	Contracts.tag(rc, part, "MapLuckWall")
	rc.walls[wall.id] = part
end

local function wallTexts(rc: Contracts.RegionCtx, wall: any): (string, string, number)
	local threshold = Worlds.getThreshold(wall.stageId, 0)
	local values = { stage = Worlds.stageName(wall.stageId), luck = Luck.formatInteger(threshold) }
	return rc.config.fill(rc.config.text.bigWallTitle, values),
		rc.config.fill(rc.config.text.bigWallBody, values),
		threshold
end

local function bigWall(rc: Contracts.RegionCtx, ctx: Blocks.Ctx, wall: any)
	local cfg = rc.config
	local bo = cfg.blockout
	local c = cfg.luckWalls.big
	local fh = wall.halfWidth
	local y = wall.floorY
	local z = wall.z
	local title, body, threshold = wallTexts(rc, wall)
	local part = Blocks.rect(ctx, wall.id, -fh + c.pillar, fh - c.pillar, z - c.thickness / 2, z + c.thickness / 2, y, y + c.height, bo.wallLocked, {
		collide = cfg.luckWalls.collide,
		transparency = c.transparency,
		shadow = false,
		material = Enum.Material.Neon,
	})
	if part then
		markWall(rc, part, wall, threshold)
	end
	for _, side in { -1, 1 } do
		local x0 = if side < 0 then -fh else fh - c.pillar
		Blocks.rect(ctx, "Pillar", x0, x0 + c.pillar, z - c.pillar / 2, z + c.pillar / 2, y, y + c.height + 4, bo.cliff)
	end
	-- Schild nach Süden (zur ankommenden Seite)
	local sw, sh = c.signSize[1], c.signSize[2]
	local sign = Blocks.sign(
		ctx,
		"Sign_" .. wall.stageId,
		CFrame.new(0, y + c.signBottom + sh / 2, z + c.thickness / 2 + 0.5) * CFrame.Angles(0, math.pi, 0),
		V3(sw, sh, 0.6),
		bo.sign,
		{
			{ text = title, color = bo.accent, weight = 1.1, font = Blocks.font(bo.titleFont) },
			{ text = body, weight = 1, font = Blocks.font(bo.textFont) },
		},
		bo.signText
	)
	sign:SetAttribute("StageId", wall.stageId)
	sign:SetAttribute("SignKind", "LuckWall")
end

local function smallWall(rc: Contracts.RegionCtx, ctx: Blocks.Ctx, wall: any)
	local cfg = rc.config
	local bo = cfg.blockout
	local c = cfg.luckWalls.small
	local fh = wall.halfWidth
	local y = wall.floorY
	local z = wall.z
	local threshold = Worlds.getThreshold(wall.stageId, 0)
	local text = cfg.fill(cfg.text.smallWall, { stage = Worlds.stageName(wall.stageId), luck = Luck.formatInteger(threshold) })
	local part = Blocks.rect(ctx, wall.id, -fh + c.post, fh - c.post, z - c.thickness / 2, z + c.thickness / 2, y, y + c.height, bo.wallLocked, {
		collide = cfg.luckWalls.collide,
		transparency = c.transparency,
		shadow = false,
		material = Enum.Material.Neon,
	})
	if part then
		markWall(rc, part, wall, threshold)
	end
	for _, x0 in { -fh, -c.post / 2, fh - c.post } do
		Blocks.rect(ctx, "Post", x0, x0 + c.post, z - c.post / 2, z + c.post / 2, y, y + c.height + 2, bo.cliff)
	end
	-- zwei Schilder nach Süden, links und rechts der mittleren Säule
	local sw, sh = c.signSize[1], c.signSize[2]
	for _, side in { -1, 1 } do
		local sign = Blocks.sign(
			ctx,
			"Sign_" .. wall.stageId,
			CFrame.new(side * fh / 2, y + c.signBottom + sh / 2, z + c.thickness / 2 + 0.3) * CFrame.Angles(0, math.pi, 0),
			V3(sw, sh, 0.4),
			bo.sign,
			{ { text = text, font = Blocks.font(bo.textFont) } },
			bo.signText
		)
		sign:SetAttribute("StageId", wall.stageId)
		sign:SetAttribute("SignKind", "LuckWall")
	end
end

function LuckWalls.build(rc: Contracts.RegionCtx)
	belts(rc, folderIn(rc.folder, "Belts"))
	local ctx = Blocks.sub(rc.blocks, folderIn(rc.folder, "Walls"))
	for _, wall in rc.layout.walls do
		local ok, err = pcall(if wall.kind == "big" then bigWall else smallWall, rc, ctx, wall)
		if not ok then
			warn(`[Map] Glückswand {wall.id} fehlgeschlagen: {err}`)
		end
	end
end

return LuckWalls
