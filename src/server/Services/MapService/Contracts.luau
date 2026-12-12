--!strict
--[[
	Contracts – Verträge der Lobby/Map als Platzhalter (docs/NEUBAU_BESTAND.md "Map-Verträge", docs/systeme/Map.md).

	Live (Verträge aktiv): echte Namen, Tags, Prompts, aktiver Spawn. Das erwarten LobbyController, DrawUI,
	PortalLocks, Boards, ParkService, ShopFx und der Meteor (MonetizationService/Boosts).
	Vorschau (neben der alten Lobby): gleiche Teile und Attribute, aber Namens-Vorsilbe, KEINE Tags, KEINE
	Prompts, Spawn aus. So findet der Client nur die alte Lobby.

	  Spawn    Heim-Zeitalter: SpawnLocation "LobbySpawn", Tag "LobbySpawn". Jedes Zeitalter: Tag "AgeSpawn",
	           Attribut Age (Name "AgeSpawn_<Zeitalter>" ausser im Heim-Zeitalter)
	  Zonen    Model mit Attributen Zone, DisplayName, ActionText, AccentColor, Kind, Age (PortalId nur bei
	           Zieh-Portalen, die es in der neuen Map nicht mehr gibt); Tag "LobbyZone"; PrimaryPart
	           "PromptAnchor" mit ProximityPrompt "ZonePrompt"
	  Portale  Teil "Plane" im Zonen-Model (Zeitalter-Portal: die schwebende Kugel), Kugeln mit Tag "LobbySwirl"
           und Attribut SwirlPhase
	  Tafeln   Teil mit Tag "LobbyBoard", Attribut BoardId, SurfaceGui
	           BoardGui > Root > Title, Header, Row1..N (Rank, Name, Value), Footer, Status
	  Eier     je Ei Marker "EggPrompt" mit ProximityPrompt "EggBuyPrompt" (Attribute PackId = EggId, LobbyAction =
	           "EggBuy"); die VIP-Loge (VipInside, VipOutside, VipExitAnchor) entfällt seit 09.12.2026
]]

local CollectionService = game:GetService("CollectionService")

local Blocks = require(script.Parent.Blocks)

local Contracts = {}

--- Kontext, den jedes Bau-Modul (Regions/*) bekommt.
export type RegionCtx = {
	--- Name des Bau-Moduls ("Backdrop", "Lobby", "Fuser", "Arena").
	name: string,
	--- Eigener Ordner der Region (MapNeu/<Zeitalter>/<name>).
	folder: Folder,
	--- Nullpunkt des Zeitalters in Welt-Koordinaten.
	origin: CFrame,
	--- Zeitalter (Eintrag aus Config/Map.luau ages), Index (1 = Heim-Zeitalter), Theme-Farben (Map.themes).
	age: any,
	ageIndex: number,
	theme: any,
	--- Config/Map.luau und Map.getLayout().
	config: any,
	layout: any,
	--- true = Verträge aktiv (Namen, Tags, Prompts, Spawn).
	live: boolean,
	--- Namens-Vorsilbe für Vertrags-Objekte ("" live).
	prefix: string,
	--- Bau-Kontext im Map-Rahmen, Teile landen in `folder`, Zähler je Region.
	blocks: Blocks.Ctx,
	--- Ablage für MapService (je Zeitalter): Zonen nach Zonen-Name, Marker nach Name, Spawn.
	zones: { [string]: Model },
	points: { [string]: BasePart },
	spawn: { value: SpawnLocation? },
}

export type ZoneSpec = {
	zone: string,
	kind: string,
	displayName: string,
	action: string,
	color: Color3,
	portalId: string?,
	attributes: { [string]: any }?,
	--- Stations-Rahmen im Map-Rahmen: Boden der Station, lokal -Z = vorne.
	frame: CFrame,
}

--- Tag nur im Live-Betrieb.
function Contracts.tag(rc: RegionCtx, inst: Instance, tag: string)
	if rc.live then
		CollectionService:AddTag(inst, tag)
	end
end

--- Name eines Vertrags-Objekts (Vorsilbe in der Vorschau).
function Contracts.name(rc: RegionCtx, name: string): string
	return rc.prefix .. name
end

--- Neues Zonen-Model (noch ohne Prompt). Rückgabe: Model und Bau-Kontext im Stations-Rahmen.
function Contracts.zone(rc: RegionCtx, parent: Instance, spec: ZoneSpec): (Model, Blocks.Ctx)
	local model = Instance.new("Model")
	model.Name = Contracts.name(rc, spec.zone)
	model:SetAttribute("Zone", spec.zone)
	model:SetAttribute("Kind", spec.kind)
	model:SetAttribute("DisplayName", spec.displayName)
	model:SetAttribute("ActionText", spec.action)
	model:SetAttribute("AccentColor", spec.color)
	if spec.portalId then
		model:SetAttribute("PortalId", spec.portalId)
	end
	if spec.attributes then
		for key, value in spec.attributes do
			model:SetAttribute(key, value)
		end
	end
	model:SetAttribute("Age", rc.age.id)
	model:SetAttribute("MapRegion", rc.name)
	model:SetAttribute("Placeholder", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	return model, Blocks.sub(rc.blocks, model, spec.frame)
end

--[[
	Schliesst eine Zone ab: unsichtbarer Anker "PromptAnchor" (PrimaryPart) bei `anchorLocal` (Stations-Rahmen),
	ProximityPrompt "ZonePrompt" (nur live), schwebender Name bei `labelLocal`, Tag "LobbyZone" (nur live).
]]
function Contracts.finishZone(
	rc: RegionCtx,
	model: Model,
	ctx: Blocks.Ctx,
	anchorLocal: Vector3,
	labelLocal: Vector3,
	subtitle: string?
): BasePart
	local cfg = rc.config
	local displayName = model:GetAttribute("DisplayName") :: string
	local action = model:GetAttribute("ActionText") :: string
	local color = model:GetAttribute("AccentColor") :: Color3

	local anchor = Blocks.marker(ctx, "PromptAnchor", CFrame.new(anchorLocal))
	if rc.live then
		Blocks.prompt(anchor, displayName, action, cfg.prompt)
	end
	local labelAnchor = Blocks.marker(ctx, "Label", CFrame.new(labelLocal))
	local labels = cfg.labels
	local zone = model:GetAttribute("Zone")
	-- Map.labels.hidden: Zonen ohne schwebenden Namen (10.12.2026: Eier-Shop)
	if not (type(labels.hidden) == "table" and type(zone) == "string" and labels.hidden[zone] == true) then
		Blocks.billboard(
			labelAnchor,
			displayName,
			subtitle,
			color,
			labels.maxDistance,
			Vector2.new(labels.size[1], labels.size[2]),
			Blocks.font(cfg.blockout.titleFont),
			Blocks.font(cfg.blockout.textFont)
		)
	end
	model.PrimaryPart = anchor
	Contracts.tag(rc, model, "LobbyZone")
	rc.zones[model:GetAttribute("Zone") :: string] = model
	return anchor
end

--[[
	Spawn (SpawnLocation) eines Zeitalters. `localCf` im Rahmen von `ctx` (Mitte, Blick = Spawn-Blick der Figur).
	Heim-Zeitalter (ageIndex 1): Name und Tag "LobbySpawn" (Vertrag für Park-Rückweg, Meteor, ShopFx). Alle: Tag
	"AgeSpawn" und Attribut Age, damit Spiellogik (Rebirth, Portal) jedes Zeitalter ansteuern kann.
]]
function Contracts.spawn(rc: RegionCtx, ctx: Blocks.Ctx, localCf: CFrame, size: Vector3, color: Color3): SpawnLocation
	local def = rc.config.spawn
	local home = rc.ageIndex == 1
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = Contracts.name(rc, if home then def.name else def.agePrefix .. rc.age.id)
	spawn.Anchored = true
	spawn.Size = size
	spawn.CFrame = ctx.origin * localCf
	spawn.Color = color
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
	-- STUDIO-TEST: Nur das Heim-Zeitalter ist aktiv; andere Zeitalter erreicht man per Versetzen
	-- (RespawnLocation setzt MapService). Mehrere aktive neutrale Spawns würden zufällig gewählt.
	spawn.Enabled = rc.live and home
	spawn.CanTouch = false
	for _, child in spawn:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	spawn:SetAttribute("Age", rc.age.id)
	if home then
		Contracts.tag(rc, spawn, def.tag)
	end
	Contracts.tag(rc, spawn, def.ageTag)
	spawn.Parent = ctx.parent
	ctx.counter.n += 1
	if rc.live then
		rc.spawn.value = spawn
	end
	return spawn
end

local function boardLabel(parent: Instance, name: string, text: string, size: UDim2, position: UDim2, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Text = text
	label.Font = font
	label.TextSize = 24
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

--[[
	Bestenlisten-Tafel mit dem SurfaceGui-Gerüst, das LobbyController/Boards.luau füllt (Namen = Vertrag).
	`boardDef` = Eintrag aus Config/Leaderboards (displayName, unitLabel). Optik in Phase 2 neu.
]]
function Contracts.board(rc: RegionCtx, ctx: Blocks.Ctx, boardId: string, boardDef: any, localCf: CFrame, size: Vector3): BasePart
	local cfg = rc.config
	local bo = cfg.blockout
	local text = cfg.text
	local rows: number = cfg.boards.rows
	local part = Blocks.part(ctx, Contracts.name(rc, "Board_" .. boardId), localCf, size, bo.sign, { shadow = false })
	part:SetAttribute("BoardId", boardId)

	local titleFont = Blocks.font(bo.titleFont)
	local textFont = Blocks.font(bo.textFont)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = cfg.boards.pixelsPerStud
	gui.LightInfluence = 0
	gui.ClipsDescendants = true

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = bo.sign
	root.BorderSizePixel = 0
	root.Parent = gui

	local title = boardLabel(root, "Title", if boardDef then boardDef.displayName else boardId, UDim2.fromScale(1, 0.105), UDim2.fromScale(0, 0), titleFont)
	title.BackgroundTransparency = 0
	title.BackgroundColor3 = bo.accent
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Center

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.fromScale(1, 0.045)
	header.Position = UDim2.fromScale(0, 0.105)
	header.Parent = root
	boardLabel(header, "Rank", "#", UDim2.fromScale(0.14, 1), UDim2.fromScale(0.03, 0), textFont)
	boardLabel(header, "Name", "Spieler", UDim2.fromScale(0.5, 1), UDim2.fromScale(0.18, 0), textFont)
	local unit = boardLabel(header, "Value", if boardDef then boardDef.unitLabel or "" else "", UDim2.fromScale(0.28, 1), UDim2.fromScale(0.69, 0), textFont)
	unit.TextXAlignment = Enum.TextXAlignment.Right

	local rowTop = 0.15
	local rowHeight = 0.77 / rows
	for i = 1, rows do
		local row = Instance.new("Frame")
		row.Name = "Row" .. tostring(i)
		row.BorderSizePixel = 0
		row.BackgroundTransparency = if i % 2 == 1 then 0.85 else 1
		row.Size = UDim2.fromScale(1, rowHeight)
		row.Position = UDim2.fromScale(0, rowTop + (i - 1) * rowHeight)
		row.Parent = root
		boardLabel(row, "Rank", "-", UDim2.fromScale(0.14, 1), UDim2.fromScale(0.03, 0), textFont)
		local nameLabel = boardLabel(row, "Name", "", UDim2.fromScale(0.5, 1), UDim2.fromScale(0.18, 0), textFont)
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local value = boardLabel(row, "Value", "", UDim2.fromScale(0.28, 1), UDim2.fromScale(0.69, 0), textFont)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextScaled = true
	end

	local footer = boardLabel(root, "Footer", text.boardsNote, UDim2.fromScale(1, 0.08), UDim2.fromScale(0, 0.92), textFont)
	footer.TextXAlignment = Enum.TextXAlignment.Center
	local status = boardLabel(root, "Status", text.boardsLoading, UDim2.fromScale(0.9, 0.77), UDim2.fromScale(0.05, 0.15), textFont)
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.ZIndex = 5

	gui.Parent = part
	Contracts.tag(rc, part, "LobbyBoard")
	return part
end

export type CoreSpec = {
	--- "disk" = runde Scheibe (Zylinder, Durchmesser width), "rect" = Rechteck width × height,
	--- "sphere" = Kugel (Durchmesser width, Zeitalter-Portal seit 09.12.2026).
	shape: string,
	width: number,
	height: number,
	--- Mitte der Fläche (Kugel) über dem Rahmen-Boden.
	centerY: number,
	swirlCount: number,
	swirlSize: number,
	--- Nur "sphere": Abstand der Kugel-Bahnen (LobbySwirl) von der Mitte. Jede Bahn liegt in der Tangential-Ebene.
	orbRadius: number?,
	--- Transparenz von "Plane" (Standard 0.35).
	transparency: number?,
}

--[[
	Kern eines Portals im Stations-Rahmen (lokal -Z = vorne): leuchtende Fläche bzw. Kugel "Plane" und Kugeln
	(Tag "LobbySwirl", Attribut SwirlPhase). Der Client (LobbyController) lässt die Kugeln in ihrer lokalen XY-Ebene
	um ihre Lage kreisen. Bei "sphere" stehen die Bahnen rund um die Mitte verteilt (Abstand orbRadius), jede
	Bahn-Ebene steht quer zur Richtung von der Mitte (Tangential-Ebene), so kreisen die Kugeln in der Portal-Kugel.
]]
function Contracts.portalCore(rc: RegionCtx, ctx: Blocks.Ctx, color: Color3, spec: CoreSpec): BasePart
	local plane: BasePart
	local neon = { collide = false, transparency = spec.transparency or 0.35, shadow = false, material = Enum.Material.Neon }
	if spec.shape == "disk" then
		-- Zylinder-Achse (lokal X) zeigt nach vorne: Drehung 90° um Y.
		local opts = table.clone(neon) :: Blocks.Opts
		opts.shape = "Cylinder"
		plane = Blocks.part(ctx, "Plane", CFrame.new(0, spec.centerY, 0) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.6, spec.width, spec.width), color, opts)
	elseif spec.shape == "sphere" then
		local opts = table.clone(neon) :: Blocks.Opts
		opts.shape = "Ball"
		plane = Blocks.part(ctx, "Plane", CFrame.new(0, spec.centerY, 0), Vector3.new(spec.width, spec.width, spec.width), color, opts)
	else
		plane = Blocks.part(ctx, "Plane", CFrame.new(0, spec.centerY, 0), Vector3.new(spec.width, spec.height, 0.5), color, neon)
	end
	Blocks.light(plane, color, 24, 1.2)
	local size = spec.swirlSize
	for i = 1, spec.swirlCount do
		local phase = (i - 1) * (math.pi * 2 / spec.swirlCount)
		local cf = CFrame.new(0, spec.centerY, -0.8)
		if spec.shape == "sphere" then
			cf = CFrame.new(0, spec.centerY, 0) * CFrame.Angles(0, phase, 0) * CFrame.new(0, 0, -(spec.orbRadius or 0))
		end
		local orb = Blocks.part(
			ctx,
			"Swirl" .. tostring(i),
			cf,
			Vector3.new(size, size, size),
			Color3.new(1, 1, 1):Lerp(color, 0.25),
			{ collide = false, shadow = false, material = Enum.Material.Neon }
		)
		orb:SetAttribute("SwirlPhase", phase)
		Contracts.tag(rc, orb, "LobbySwirl")
	end
	return plane
end

return Contracts
