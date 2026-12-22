--!strict
--[[
	CompanionController – Begleiter-Dinos laufen dem Spieler nach (nur Anzeige, Agent 21).

	Jeder Client baut die Begleiter ALLER Spieler selbst aus dem Player-Attribut "Companions"
	("DinoId,Variante,Level[,F];..."), das CompanionService setzt. Es gibt keinen Server-Verkehr pro
	Frame und keine Physik: die Modelle sind verankert und werden per PivotTo bewegt.

	Fehler-Runde B (07.12.2026):
	  - ",F" = fossilisiert: Modell 5 % grösser (DinoBuilder.scaleFor mit fossil).
	  - Ändert sich Level oder Fossil eines Begleiters, wächst das Modell sanft (DinoBuilder.tweenScale).
	  - Kompaktes Schild über dem Kopf (CoinFx), abschaltbar über NAMEPLATE unten.

	Hört auf das Spieler-Attribut "InBattle" (boolean, setzt BattleService): ist es true, sind die
	Begleiter dieses Spielers ausgeblendet.

	Shop-Ausbau 08.12.2026: Trägt ein Begleiter-Modell das Attribut "Petrified" = true (Meteor-Nuke,
	ShopFxController/Petrify.luau), bleibt der Begleiter stehen (kein Folgen, keine Animation, kein Regenbogen).

	Leistung (Werte: Config.Companions.visual):
	  - Obergrenze sichtbarer Begleiter (gesamt, eigene, je fremder Spieler), Handy strenger
	  - Distanz-LOD: nah = jede Frame, mittel = ~15 Hz, fern = ausgeblendet (Modell zurück in den Pool)
	  - Modelle erst bauen, wenn sie sichtbar sein sollen, höchstens N pro Frame; Pool zum Wiederverwenden
	  - detail = "low", keine Schatten, Boden-Raycasts nur bei Bewegung und mit Budget pro Frame
	  - Automatische Qualität: bei wenig FPS werden weniger Begleiter gezeigt

	22.12.2026 (Wunsch des Nutzers): Eigene Begleiter bleiben bei jedem Zoom sichtbar. Fliegt der Spieler (Drachen-Schlitten),
	fliegen seine Begleiter mit Flügelschlag auf seiner Höhe hinterher (owner.air 0..1), bei allen Spielern gleich.

	Austauschbare Animation: CompanionController.playAnim(model, "Walk" | "Idle") und
	CompanionController.setAnimProvider(provider) (siehe ProceduralAnim.luau).

	Welle A 08.12.2026: Begleiter heissen im Spiel "Pets" und bringen Münzen. Über jedem EIGENEN Pet steht
	"+X/s" (Rate des Servers), bei jeder Gutschrift
	(Remote Companion.Income) ersetzt „+N“ kurz die Rate (CoinFx.luau). Spieler-Attribut "PetCoinsPerSecond" = 0 bei
	vorhandenen Pets heisst: der Server zahlt gerade nichts (AFK) -> Schild "Pausiert". Nur Anzeige.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ProceduralAnim = require(script:WaitForChild("ProceduralAnim") :: ModuleScript)
local CoinFx = require(script:WaitForChild("CoinFx") :: ModuleScript)

--- Schnittstelle der Animation (Details: ProceduralAnim.luau).
type AnimProvider = {
	attach: (model: Model, info: { length: number, height: number, scale: number, bodyPlan: string }) -> (),
	detach: (model: Model) -> (),
	play: (model: Model, name: string) -> (),
	step: ((model: Model, dt: number, speed: number) -> ())?,
	fly: ((model: Model, on: boolean) -> ())?,
}

local function loadShared(...: string): any
	local node: Instance = ReplicatedStorage:WaitForChild("Shared")
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return require(node :: ModuleScript)
end

local DinoBuilder = loadShared("Modules", "DinoBuilder")
local ChristmasDecor = loadShared("Modules", "ChristmasDecor") -- 21.12.2026
local ViewCull = loadShared("Modules", "ViewCull") -- 19.12.2026: Begleiter ausserhalb des Bildes nicht bewegen
local ModelData = loadShared("ModelData")
local Rides = loadShared("Config", "ChristmasRides") -- 22.12.2026: welches Gefährt fliegt
local Config = loadShared("Config")
local DinoData: any = nil
do
	local ok, result = pcall(loadShared, "Data")
	if ok then
		DinoData = result
	end
end

---------------------------------------------------------------------------
-- Konfiguration
---------------------------------------------------------------------------

local ATTR_LIST = "Companions"
local ATTR_BATTLE = "InBattle"
local LOD_NEAR = 1
local LOD_MID = 2
local HARD_MAX_ENTRIES = 20
local DEFAULT_UNIT = Vector3.new(2.5, 5.5, 12.5) -- Rex bei Massstab 1, wenn keine Modell-Daten da sind
--- Grössenschild über den Begleitern (Name, Seltenheit, Variante, Level). false = aus.
--- (Config/Companions.luau ist in dieser Runde gesperrt, darum hier.) STUDIO-TEST: bei vielen Begleitern zu voll?
local NAMEPLATE = true
--- Shop-Ausbau 08.12.2026: Meteor-Nuke. Trägt ein Begleiter-Modell dieses Attribut (true), ist es versteinert
--- (ShopFxController/Petrify.luau): der Begleiter bleibt stehen, ohne Bewegung, Animation und Regenbogen.
local ATTR_PETRIFIED = "Petrified"
--- Welle A 08.12.2026: Münzen/s aller eigenen Pets (Server, 0 = AFK oder keine Pets).
local ATTR_RATE = "PetCoinsPerSecond"

local V: any = Config.Companions.visual
local INCOME: any = if type(V.income) == "table" then V.income else { enabled = false }
CoinFx.configure(INCOME)
local DeviceMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
local PERF: any = if DeviceMode.isPhone() then V.mobile else V.desktop
DeviceMode.onChanged(function()
	PERF = if DeviceMode.isPhone() then V.mobile else V.desktop
end)

--- Mitfliegen: rise = so viel höher als die Kufen, back = so viel weiter hinten, lead = Anteil des Rückstands, der bei Tempo
--- ausgeglichen wird, sharpness = so straff folgen sie der Höhe, swap = Zeit für den Wechsel zwischen Laufen und Fliegen
local FLIGHT = { rise = 1.1, back = 2.5, lead = 0.75, sharpness = 6, swap = 0.22 }

local LocalPlayer = Players.LocalPlayer

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

type Entity = {
	id: string,
	variant: string,
	level: number,
	fossil: boolean,
	ownerUserId: number,
	rarity: string,
	rate: number,
	unit: Vector3, -- Grösse bei Massstab 1 (X Breite, Y Höhe, Z Länge)
	scale: number,
	width: number,
	length: number,
	offset: Vector3, -- Platz in der Formation (lokal zum Spieler, +Z = hinten)
	model: Model?,
	-- Bewegung
	pos: Vector3,
	yaw: number,
	moveYaw: number,
	speed: number,
	groundY: number,
	groundTarget: number,
	snapGround: boolean,
	needsSnap: boolean,
	lastRayPos: Vector3,
	nextRay: number,
	refreshAt: number,
	hover: number,
	bobPhase: number,
	-- Anzeige
	anim: string,
	acc: number,
	rainbowAcc: number,
	appliedPos: Vector3,
	appliedYaw: number,
	-- Mitfliegen
	flying: boolean?,
	swapAt: number?, -- Wechsel Laufen/Fliegen läuft bis dann
	airY: number?,
	airV: number,
	air: number, -- wie owner.air, dazu 1, wenn unter ihm (anders als unter dem Schlitten) kein naher Boden ist
	pitch: number,
	roll: number,
	ghost: boolean?, -- gerade unsichtbar, weil die Kamera in der Figur steckt
}

type Owner = {
	player: Player,
	entities: { Entity },
	listText: string,
	hrp: BasePart?,
	humanoid: Humanoid?,
	yaw: number,
	feetY: number,
	lastPos: Vector3?,
	velocity: Vector3, -- waagrecht, geglättet
	rise: number, -- senkrecht, geglättet
	riding: boolean, -- sitzt in einem Gefährt, das fliegen kann
	air: number, -- 0 = am Boden, 1 = fliegt
	airGoal: number,
	airSeen: number, -- letzte Messung
	nextFloor: number,
	dist: number,
	near: number, -- Abstand zur eigenen Figur (Reihenfolge, wenn nicht alle Platz haben)
	showCount: number,
	lod: number,
	removed: boolean,
	connections: { RBXScriptConnection },
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local CompanionController = {}

local provider: AnimProvider = ProceduralAnim
local owners: { [Player]: Owner } = {}
local activeOwners: { Owner } = {}
local candidates: { Owner } = {}
local buildQueue: { Entity } = {}
local buildQueueOwner: { [Entity]: Owner } = {}

local modelFolder: Folder? = nil
local pool: { { key: string, model: Model } } = {}
--- Shop-Ausbau 08.12.2026: Modelle, die zuletzt versteinert waren (danach die laufende Animation neu setzen).
local petrifiedModels: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true
local filterDirty = true
local raysLeft = 0

local enabled = true
local showOthers = true
local visDirty = true
local nextVisibility = 0
local visibleCount = 0

local quality = 1
local fpsTime = 0
local fpsFrames = 0

--- Welle A 08.12.2026: false = Server zahlt gerade keine Münzen (AFK), Schild "Pausiert".
local ownEarning = true

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local TWO_PI = math.pi * 2

local function lerpAngle(a: number, b: number, t: number): number
	local diff = (b - a + math.pi) % TWO_PI - math.pi
	return a + diff * t
end

local function rarityOf(dinoId: string): string
	if DinoData ~= nil and type(DinoData.getRarity) == "function" then
		local ok, rarity = pcall(DinoData.getRarity, dinoId)
		if ok and type(rarity) == "string" then
			return rarity
		end
	end
	return "Common"
end

local function unitOf(modelId: string): Vector3
	local def = ModelData.get(modelId)
	if def ~= nil then
		return Vector3.new(def.size[1], def.size[2], def.size[3])
	end
	return DEFAULT_UNIT
end

--- Massstab eines Begleiters: Seltenheit/Level wie überall, mal sizeFactor, begrenzt auf Länge/Höhe.
local function computeScale(unit: Vector3, level: number, rarity: string, dinoId: string?, fossil: boolean?): number
	local s = DinoBuilder.scaleFor(level, rarity, dinoId, fossil) * V.sizeFactor
	s = math.clamp(s, V.minScale, V.maxScale)
	if unit.Z * s > V.maxLength then
		s = V.maxLength / unit.Z
	end
	if unit.Y * s > V.maxHeight then
		s = V.maxHeight / unit.Y
	end
	return s
end

local function setEntityScale(e: Entity, scale: number)
	e.scale = scale
	e.width = e.unit.X * scale
	e.length = e.unit.Z * scale
end

---------------------------------------------------------------------------
-- Münzen-Anzeige (Welle A 08.12.2026, nur eigene Pets)
---------------------------------------------------------------------------

local function isOwn(e: Entity): boolean
	return LocalPlayer ~= nil and e.ownerUserId == LocalPlayer.UserId
end

local function refreshLabel(e: Entity)
	local model = e.model
	if not model or not NAMEPLATE or not DinoBuilder.Settings.nameplate.enabled then
		return
	end
	local def = Config.Dinos.get(e.id) or Config.Hybrids.get(e.id)
	local rate: string? = nil
	if isOwn(e) and INCOME.enabled and INCOME.rateLabel then
		rate = if ownEarning then "+" .. Config.Companions.formatRate(e.rate) .. "/s"
			else tostring(INCOME.pausedText or "Paused")
	end
	CoinFx.update(model, e.unit.Y * e.scale + ChristmasDecor.riseOf(model), if def then def.displayName else e.id,
		Config.Rarities.get(e.rarity), e.variant, e.level, e.fossil, rate, not ownEarning)
end

local function refreshOwnLabels()
	local owner = if LocalPlayer ~= nil then owners[LocalPlayer] else nil
	if owner == nil then
		return
	end
	for _, e in owner.entities do
		refreshLabel(e)
	end
end

--- Attribut PetCoinsPerSecond lesen: 0 bei vorhandenen Pets = der Server zahlt gerade nichts (AFK).
local function readEarning()
	if LocalPlayer == nil then
		return
	end
	local rate = LocalPlayer:GetAttribute(ATTR_RATE)
	local owner = owners[LocalPlayer]
	local hasPets = owner ~= nil and #owner.entities > 0
	local earning = not (hasPets and type(rate) == "number" and rate <= 0)
	if earning ~= ownEarning then
		ownEarning = earning
		refreshOwnLabels()
	end
end

--- Kurzes "+N" über den eigenen sichtbaren Pets nach einer Gutschrift (Anteil nach ihrer Rate).
local function onIncome(payload: any)
	if INCOME.enabled ~= true or INCOME.floating ~= true or type(payload) ~= "table" then
		return
	end
	local amount = tonumber(payload.amount) or 0
	if amount < 1 or LocalPlayer == nil then
		return
	end
	local owner = owners[LocalPlayer]
	local hrp = if owner ~= nil then owner.hrp else nil
	if payload.offline == true or owner == nil then
		if hrp ~= nil then
			CoinFx.float(hrp.Position + Vector3.new(0, 4, 0), "+" .. Config.Companions.formatRate(amount) .. " " .. (require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any).coinName(LocalPlayer), true)
		end
		return
	end
	local total = 0
	local shown: { Entity } = {}
	for i, e in owner.entities do
		local rate = e.rate
		total += rate
		if i <= owner.showCount and e.model ~= nil and rate > 0 then
			table.insert(shown, e)
		end
	end
	if total <= 0 then
		return
	end
	if #shown == 0 then
		if hrp ~= nil then
			CoinFx.float(hrp.Position + Vector3.new(0, 4, 0), "+" .. Config.Companions.formatRate(amount))
		end
		return
	end
	table.sort(shown, function(a: Entity, b: Entity): boolean
		return a.rate > b.rate
	end)
	local limit = math.max(math.floor(tonumber(INCOME.maxFloatsPerCredit) or 6), 1)
	for i = 1, math.min(#shown, limit) do
		local e = shown[i]
		local share = math.floor(amount * e.rate / total + 0.5)
		local model = e.model
		if share >= 1 and model ~= nil then
			CoinFx.credit(model, "+" .. Config.Companions.formatRate(share))
		end
	end
end

type ListInfo = { id: string, variant: string, level: number, fossil: boolean, rate: number }

local function parseList(text: string): { ListInfo }
	local out: { ListInfo } = {}
	if text == "" then
		return out
	end
	for _, chunk in string.split(text, ";") do
		if #out >= HARD_MAX_ENTRIES then
			break
		end
		local fields = string.split(chunk, ",")
		local id = fields[1]
		if type(id) == "string" and id ~= "" then
			local variant = fields[2]
			if type(variant) ~= "string" or not Config.Variants.isValidId(variant) then
				variant = "None"
			end
			local level = math.clamp(math.floor(tonumber(fields[3]) or 1), 1, Config.Leveling.maxLevel)
			table.insert(out, { id = id, variant = variant, level = level, fossil = fields[4] == "F", rate = tonumber(fields[5]) or 0 })
		end
	end
	return out
end

local function poolKey(e: Entity): string
	local key = e.id .. "|" .. e.variant
	if not DinoBuilder.Settings.useScaleTo then
		key ..= "|" .. string.format("%.3f", e.scale)
	end
	return key
end

---------------------------------------------------------------------------
-- Modelle: bauen, Pool, freigeben
---------------------------------------------------------------------------

local function poolPut(key: string, model: Model)
	model.Parent = nil
	table.insert(pool, { key = key, model = model })
	while #pool > PERF.poolSize do
		local oldest = table.remove(pool, 1)
		if oldest ~= nil then
			oldest.model:Destroy()
		end
	end
end

local function poolTake(key: string): Model?
	for i = #pool, 1, -1 do
		if pool[i].key == key then
			local entry = table.remove(pool, i)
			if entry ~= nil then
				return entry.model
			end
		end
	end
	return nil
end

local function attachAnim(e: Entity, model: Model)
	local plan = model:GetAttribute("BodyPlan")
	provider.attach(model, {
		length = e.length,
		height = e.unit.Y * e.scale,
		scale = e.scale,
		bodyPlan = if type(plan) == "string" then plan else "Other",
	})
	provider.play(model, e.anim)
end

--- 22.12.2026: Grosse Begleiter stehen genau dort, wo die Kamera hinter dem Spieler ist. Dann sah man nur noch eine
--- Farbfläche (das Innere des Dinos). Solange die Kamera in der Figur steckt, ist sie bei diesem Spieler unsichtbar.
local function setGhost(e: Entity, model: Model, on: boolean)
	e.ghost = on
	local value = if on then 1 else 0
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = value
		end
	end
end

local function clearView(e: Entity, model: Model, cameraPos: Vector3)
	local rel = (CFrame.new(e.pos) * CFrame.Angles(0, e.yaw, 0)):PointToObjectSpace(cameraPos)
	local margin = if e.ghost then 1.6 else 0.7 -- etwas Abstand, damit es an der Kante nicht flackert
	local inside = math.abs(rel.X) < e.width / 2 + margin
		and math.abs(rel.Z) < e.length / 2 + margin
		and rel.Y > -margin
		and rel.Y < e.unit.Y * e.scale + margin
	if inside ~= (e.ghost == true) then
		setGhost(e, model, inside)
	end
end

--- Modell einer Figur zurück in den Pool (oder zerstören). Die Figur selbst bleibt bestehen.
local function releaseModel(e: Entity)
	local model = e.model
	if model == nil then
		return
	end
	if e.ghost then
		setGhost(e, model, false)
	end
	e.model = nil
	e.needsSnap = true
	e.anim = "Idle"
	e.flying, e.swapAt, e.airY = false, nil, nil
	if provider.fly ~= nil then
		provider.fly(model, false)
	end
	provider.detach(model)
	CoinFx.clear(model) -- Welle A: Pool-Modelle können später einem anderen Spieler gehören
	poolPut(poolKey(e), model)
end

-- 21.12.2026: Dämpfung der Varianten liegt in Shared/Modules/VariantLook (gleich für Lobby und Park)
local VariantLook = require(game:GetService("ReplicatedStorage").Shared.Modules.VariantLook) :: any

--- 21.12.2026: Weihnachts-Schmuck (nur während des Events). Fremde Begleiter und Handy: wenige Teile.
local function dressUp(e: Entity, model: Model)
	ChristmasDecor.apply(model, {
		lite = DeviceMode.isPhone() or not isOwn(e),
		done = function()
			if e.model == model then
				refreshLabel(e) -- Schild über den Hut
				if e.ghost then
					setGhost(e, model, true) -- auch der neue Schmuck
				end
			end
		end,
	})
end

local failedIds: { [string]: boolean } = {}

--- Holt ein Modell aus dem Pool oder baut es. Gibt zurück, ob sich die Grösse (Formation) geändert hat.
local function createModel(e: Entity): boolean
	if failedIds[e.id] then
		return false
	end
	local key = poolKey(e)
	local pooled = poolTake(key)
	local model: Model
	if pooled ~= nil then
		model = pooled
		local current = model:GetAttribute("Scale")
		if type(current) ~= "number" or math.abs(current - e.scale) > 1e-3 then
			DinoBuilder.setScale(model, e.scale)
		end
		-- Pool-Modell kann von einem anderen Begleiter (anderes Level/Fossil/Besitzer) stammen
		model:SetAttribute("Level", e.level)
		model:SetAttribute("Fossil", e.fossil)
		model:SetAttribute("OwnerUserId", e.ownerUserId)
	else
		local ok, built = pcall(DinoBuilder.build, e.id, {
			variant = e.variant,
			scale = e.scale,
			level = e.level,
			rarity = e.rarity,
			fossil = e.fossil,
			ownerUserId = e.ownerUserId,
			nameplate = false,
			detail = "low",
			animated = true,
			anchored = true,
			castShadow = false,
		})
		if not ok then
			failedIds[e.id] = true
			warn("[CompanionController] Modell für " .. e.id .. " nicht baubar: " .. tostring(built))
			return false
		end
		model = built :: Model
		VariantLook.soften(model, e.variant)
	end

	local layoutChanged = false
	if model:GetAttribute("MissingModel") == true then
		-- Ersatzmodell: Grösse vom echten Ersatz übernehmen
		local modelId = model:GetAttribute("ModelId")
		if type(modelId) == "string" then
			local unit = unitOf(modelId)
			if unit ~= e.unit then
				e.unit = unit
				setEntityScale(e, computeScale(unit, e.level, e.rarity, e.id, e.fossil))
				DinoBuilder.setScale(model, e.scale)
				layoutChanged = true
			end
		end
	end

	local plan = model:GetAttribute("BodyPlan")
	e.hover = if type(plan) == "string" then (V.hoverByPlan[plan] or 0) else 0
	e.model = model
	e.anim = "Idle"
	e.needsSnap = true
	e.appliedPos = Vector3.new(1e9, 1e9, 1e9) -- erzwingt das erste PivotTo
	attachAnim(e, model)
	refreshLabel(e)
	dressUp(e, model)
	-- Erst in die Welt hängen, wenn es zum ersten Mal positioniert ist (siehe updateEntity).
	return layoutChanged
end

---------------------------------------------------------------------------
-- Figuren und Besitzer
---------------------------------------------------------------------------

local function newEntity(info: ListInfo, ownerUserId: number): Entity
	local rarity = rarityOf(info.id)
	local unit = unitOf(info.id)
	local scale = computeScale(unit, info.level, rarity, info.id, info.fossil)
	return {
		id = info.id,
		variant = info.variant,
		level = info.level,
		fossil = info.fossil,
		ownerUserId = ownerUserId,
		rarity = rarity,
		rate = info.rate,
		unit = unit,
		scale = scale,
		width = unit.X * scale,
		length = unit.Z * scale,
		offset = Vector3.zero,
		model = nil,
		pos = Vector3.zero,
		yaw = 0,
		moveYaw = 0,
		speed = 0,
		groundY = 0,
		groundTarget = 0,
		snapGround = true,
		needsSnap = true,
		lastRayPos = Vector3.zero,
		nextRay = 0,
		refreshAt = 0,
		hover = 0,
		bobPhase = math.random() * TWO_PI,
		anim = "Idle",
		acc = 0,
		rainbowAcc = 0,
		appliedPos = Vector3.zero,
		appliedYaw = 0,
		airV = 0,
		air = 0,
		pitch = 0,
		roll = 0,
	}
end

--- Plätze in der Formation: Reihen hinter dem Spieler, jede Reihe zentriert.
local function layoutOwner(owner: Owner)
	local list = owner.entities
	local n = #list
	local columns = V.columns
	local maxWidth = 0
	for _, e in list do
		maxWidth = math.max(maxWidth, e.width)
	end
	local cellX = maxWidth + V.sideGap
	local z: number = V.followDistance
	local first = 1
	while first <= n do
		local last = math.min(n, first + columns - 1)
		local depth = 0
		for i = first, last do
			depth = math.max(depth, list[i].length + ChristmasDecor.sleighRoom(list[i].id, list[i].scale))
		end
		local count = last - first + 1
		for i = first, last do
			local col = i - first
			-- Drache mit Schlitten läuft vorn in seinem Platz, der Schlitten braucht den Rest
			local sleigh = ChristmasDecor.sleighRoom(list[i].id, list[i].scale) > 0
			list[i].offset = Vector3.new((col - (count - 1) / 2) * cellX, 0, z + (if sleigh then list[i].length else depth) / 2)
		end
		z += depth + V.rowGap
		first = last + 1
	end
end

--- Passt die Figuren eines Besitzers an sein Attribut an. Gleiche (Dino, Variante) bleiben erhalten.
local function syncOwner(owner: Owner)
	local text = owner.player:GetAttribute(ATTR_LIST)
	if type(text) ~= "string" then
		text = ""
	end
	if text == owner.listText then
		return
	end
	owner.listText = text

	local infos = parseList(text)
	local old = owner.entities
	local used: { [Entity]: boolean } = {}
	local new: { Entity } = {}
	for _, info in infos do
		local match: Entity? = nil
		for _, e in old do
			if not used[e] and e.id == info.id and e.variant == info.variant then
				match = e
				break
			end
		end
		if match ~= nil then
			used[match] = true
			match.rate = info.rate
			if match.level ~= info.level or match.fossil ~= info.fossil then
				match.level = info.level
				match.fossil = info.fossil
				local model = match.model
				if model ~= nil then
					model:SetAttribute("Level", info.level)
					model:SetAttribute("Fossil", info.fossil)
				end
				local scale = computeScale(match.unit, info.level, match.rarity, match.id, info.fossil)
				if math.abs(scale - match.scale) > 1e-3 then
					setEntityScale(match, scale)
					if model ~= nil then
						if DinoBuilder.Settings.useScaleTo then
							-- Live-Wachstum (V3): sanft wachsen, danach die Animation mit den neuen Massen neu anhängen.
							-- STUDIO-TEST: Animation während des Wachsens (alte Masse) sieht ok aus?
							local entity = match
							DinoBuilder.tweenScale(model, scale, nil, function()
								if entity.model == model then
									provider.detach(model)
									attachAnim(entity, model)
								end
							end)
						else
							releaseModel(match)
						end
					end
				end
				if not isOwn(match) then refreshLabel(match) end
			end
			table.insert(new, match)
		else
			table.insert(new, newEntity(info, owner.player.UserId))
		end
	end
	for _, e in old do
		if not used[e] then
			releaseModel(e)
		end
	end
	owner.entities = new
	layoutOwner(owner)
	visDirty = true
	-- Welle A: Level/Variante geändert -> Münzen-Schilder der eigenen Pets neu.
	if owner.player == LocalPlayer then
		readEarning()
		refreshOwnLabels()
	end
end

local function removeOwner(player: Player)
	local owner = owners[player]
	if owner == nil then
		return
	end
	owner.removed = true
	owners[player] = nil
	for _, connection in owner.connections do
		connection:Disconnect()
	end
	table.clear(owner.connections)
	for _, e in owner.entities do
		releaseModel(e)
	end
	table.clear(owner.entities)
	filterDirty = true
	visDirty = true
end

local function addOwner(player: Player)
	if owners[player] ~= nil then
		return
	end
	local owner: Owner = {
		player = player,
		entities = {},
		listText = "",
		hrp = nil,
		humanoid = nil,
		yaw = 0,
		feetY = 0,
		lastPos = nil,
		velocity = Vector3.zero,
		rise = 0,
		riding = false,
		air = 0,
		airGoal = 0,
		airSeen = 0,
		nextFloor = 0,
		dist = 0,
		near = 0,
		showCount = 0,
		lod = LOD_NEAR,
		removed = false,
		connections = {},
	}
	owners[player] = owner
	table.insert(
		owner.connections,
		player:GetAttributeChangedSignal(ATTR_LIST):Connect(function()
			syncOwner(owner)
		end)
	)
	table.insert(
		owner.connections,
		player:GetAttributeChangedSignal(ATTR_BATTLE):Connect(function()
			visDirty = true
		end)
	)
	-- Neuer oder entfernter Charakter (Respawn): Bezugspunkt neu suchen, Begleiter springen neben ihn.
	local function onCharacterChanged()
		owner.hrp = nil
		owner.humanoid = nil
		filterDirty = true
		visDirty = true
	end
	table.insert(owner.connections, player.CharacterAdded:Connect(onCharacterChanged))
	table.insert(owner.connections, player.CharacterRemoving:Connect(onCharacterChanged))
	syncOwner(owner)
end

--- Sucht HumanoidRootPart und Humanoid des Spielers (nur wenn nötig).
local function refreshRig(owner: Owner)
	local hrp = owner.hrp
	if hrp ~= nil and hrp.Parent ~= nil then
		return
	end
	owner.hrp = nil
	owner.humanoid = nil
	local character = owner.player.Character
	if character == nil then
		return
	end
	local newHrp = character:FindFirstChild("HumanoidRootPart")
	if newHrp == nil or not newHrp:IsA("BasePart") then
		return
	end
	owner.hrp = newHrp
	owner.humanoid = character:FindFirstChildOfClass("Humanoid")
	local look = newHrp.CFrame.LookVector
	owner.yaw = math.atan2(-look.X, -look.Z)
	for _, e in owner.entities do
		e.needsSnap = true
	end
end

local function rebuildFilter()
	filterDirty = false
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

---------------------------------------------------------------------------
-- Sichtbarkeit: wer wird gezeigt (Budget, Distanz, Kampf), alle ~0.25 s
---------------------------------------------------------------------------

local function visibilityPass(now: number)
	nextVisibility = now + V.visibilityInterval
	visDirty = false
	if filterDirty then
		rebuildFilter()
	end

	local camera = Workspace.CurrentCamera
	local camPos = if camera ~= nil then camera.CFrame.Position else Vector3.zero
	-- 22.12.2026: Herauszoomen (bis CameraMaxZoomDistance = 400) blendet nichts aus. Vorher zählte nur der Abstand zur Kamera,
	-- darum verschwanden ab 140 Studs Zoom auch die eigenen Begleiter.
	local ownCharacter = LocalPlayer.Character
	local ownRoot = ownCharacter and ownCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	local center = if ownRoot ~= nil then ownRoot.Position else camPos
	local zoom = math.min((center - camPos).Magnitude, LocalPlayer.CameraMaxZoomDistance)

	table.clear(candidates)
	for player, owner in owners do
		owner.showCount = 0
		local active = enabled and #owner.entities > 0
		if active and player ~= LocalPlayer and not showOthers then
			active = false
		end
		if active and player:GetAttribute(ATTR_BATTLE) == true then
			active = false
		end
		if active then
			refreshRig(owner)
			local hrp = owner.hrp
			if hrp == nil then
				active = false
			else
				owner.dist = (hrp.Position - camPos).Magnitude
				owner.near = (hrp.Position - center).Magnitude
				if player ~= LocalPlayer and owner.dist > V.farDistance + zoom then
					active = false
				end
			end
		end
		if active then
			table.insert(candidates, owner)
		end
	end

	table.sort(candidates, function(a: Owner, b: Owner): boolean
		local aOwn = a.player == LocalPlayer
		local bOwn = b.player == LocalPlayer
		if aOwn ~= bOwn then
			return aOwn
		end
		return a.near < b.near
	end)

	local remaining = math.max(1, math.floor(PERF.maxVisibleTotal * quality + 0.5))
	table.clear(activeOwners)
	visibleCount = 0
	for _, owner in candidates do
		local own = owner.player == LocalPlayer
		local cap: number
		if own then
			cap = PERF.maxOwnVisible -- eigene fallen nie weg, auch wenn beim Herauszoomen die FPS sinken (22.12.2026)
		else
			cap = PERF.maxPerOtherPlayer
		end
		local n = math.min(#owner.entities, cap, if own then cap else math.max(remaining, 0))
		owner.showCount = n
		owner.lod = if not own and owner.dist > V.nearDistance then LOD_MID else LOD_NEAR
		remaining -= n
		visibleCount += n
		if n > 0 then
			table.insert(activeOwners, owner)
		end
	end

	-- Modelle freigeben (nicht mehr gewünscht) und fehlende zum Bauen vormerken.
	table.clear(buildQueue)
	table.clear(buildQueueOwner)
	for _, owner in owners do
		for i, e in owner.entities do
			if i > owner.showCount then
				if e.model ~= nil then
					releaseModel(e)
				end
			elseif e.model == nil then
				table.insert(buildQueue, e)
				buildQueueOwner[e] = owner
			end
		end
	end
end

local function processBuilds()
	local budget: number = PERF.buildsPerFrame
	while budget > 0 and #buildQueue > 0 do
		local e = table.remove(buildQueue, 1)
		if e ~= nil then
			local owner = buildQueueOwner[e]
			buildQueueOwner[e] = nil
			if owner ~= nil and not owner.removed and e.model == nil then
				if createModel(e) then
					layoutOwner(owner)
				end
				budget -= 1
			end
		end
	end
end

---------------------------------------------------------------------------
-- Bewegung pro Frame
---------------------------------------------------------------------------

--- standY = Höhe, auf der der Begleiter gerade steht: auf einer Treppe über dem Spieler beginnt der Strahl dort, sonst
--- startet er im Boden und der Begleiter versinkt. reach = so viel höher darf er stehen (sonst Dach, Brücke: es zählt der Spieler).
local function sampleGround(x: number, z: number, fromY: number, standY: number?, reach: number?): number?
	local stand = if standY ~= nil and standY - fromY < (reach or 0) then standY else fromY
	local top = math.max(fromY + V.rayUp, stand + 1.2)
	local result = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, fromY - V.rayDepth - top, 0), rayParams)
	if result ~= nil then
		return result.Position.Y
	end
	return nil
end

local function setAnim(e: Entity, model: Model, name: string)
	e.anim = name
	provider.play(model, name)
	if e.flying and provider.fly ~= nil then
		provider.fly(model, true) -- nach dem Versteinern ist die Pose neu
	end
end

local function updateEntity(owner: Owner, e: Entity, rot: CFrame, ownerPos: Vector3, dt: number, now: number)
	local model = e.model
	if model == nil then
		return
	end

	-- Shop-Ausbau 08.12.2026: versteinert (Meteor-Nuke) -> stehen bleiben, nichts bewegen/animieren.
	-- Danach die letzte Animation (Walk/Idle) neu setzen; ShopFxController hat sie beim Versteinern gestoppt.
	if model:GetAttribute(ATTR_PETRIFIED) == true then
		petrifiedModels[model] = true
		return
	end
	if petrifiedModels[model] then
		petrifiedModels[model] = nil
		setAnim(e, model, e.anim)
	end

	-- LOD: mittlere Distanz und stehende Begleiter nur teilweise aktualisieren
	e.acc += dt
	local interval = 0
	local air = e.air
	local wantFly = air > (if e.flying then 0.35 else 0.6)
	if owner.lod == LOD_MID then
		interval = if air > 0 then V.midInterval / 2 else V.midInterval
	elseif air > 0 or e.swapAt ~= nil then
		interval = 0 -- in der Luft jede Frame, sonst ruckelt die Höhe
	elseif e.anim == "Idle" then
		interval = V.idleInterval
	end
	if e.acc < interval and not e.needsSnap then
		return
	end
	local step = math.max(e.acc, 1e-3)
	e.acc = 0
	-- so viel höher oder tiefer als der Spieler darf er stehen: steiler ist keine Treppe
	local reach = 3 + 0.8 * math.sqrt((e.pos.X - ownerPos.X) ^ 2 + (e.pos.Z - ownerPos.Z) ^ 2)
	local airGoal = owner.air
	if owner.riding then
		airGoal = math.max(airGoal, math.clamp((owner.feetY - e.groundTarget - reach) / 3, 0, 1))
	end
	air = if e.needsSnap then owner.air else air + (airGoal - air) * (1 - math.exp(-12 * step))
	if airGoal == 0 and air < 0.01 then
		air = 0
	end
	e.air = air

	-- Zielplatz in der Formation
	local worldOffset = rot:VectorToWorldSpace(e.offset + Vector3.new(0, 0, FLIGHT.back * air))
		+ owner.velocity * (air * FLIGHT.lead / V.followSharpness)
	local dx = ownerPos.X + worldOffset.X - e.pos.X
	local dz = ownerPos.Z + worldOffset.Z - e.pos.Z
	local px = e.pos.X
	local pz = e.pos.Z
	local rawSpeed = 0
	local moved = false

	if e.needsSnap or dx * dx + dz * dz > V.teleportDistance * V.teleportDistance then
		px += dx
		pz += dz
		e.yaw = owner.yaw
		e.speed = 0
		e.needsSnap = false
		e.snapGround = true
		e.nextRay = 0
		e.lastRayPos = Vector3.new(math.huge, 0, math.huge) -- erzwingt Raycast
		e.groundY = owner.feetY
		e.groundTarget = owner.feetY
		e.airY, e.airV = if air > 0 then owner.feetY + FLIGHT.rise else nil, owner.rise
		if e.anim ~= "Idle" and not e.flying then
			setAnim(e, model, "Idle")
		end
	else
		local k = 1 - math.exp(-V.followSharpness * step)
		local mx = dx * k
		local mz = dz * k
		local len = math.sqrt(mx * mx + mz * mz)
		-- immer schneller als der Spieler: der Schlitten fliegt mit 50, mit festen 48 fielen sie zurück und sprangen dann nach
		local maxMove = math.max(V.maxFollowSpeed, owner.velocity.Magnitude * 1.4 + 12) * step
		if len > maxMove then
			local f = maxMove / len
			mx *= f
			mz *= f
			len = maxMove
		end
		px += mx
		pz += mz
		rawSpeed = len / step
		if len > 1e-4 then
			moved = true
			e.moveYaw = math.atan2(-mx, -mz)
		end
	end

	-- Geschwindigkeit glätten, Walk/Idle mit Hysterese
	e.speed += (rawSpeed - e.speed) * (1 - math.exp(-10 * step))
	if e.swapAt ~= nil then
		-- Wechsel zwischen Laufen und Fliegen über die Ruhepose, damit Beine und Flügel nicht springen
		if now >= e.swapAt then
			e.swapAt = nil
			e.flying = wantFly
			if provider.fly ~= nil then
				provider.fly(model, wantFly)
			end
			if wantFly then
				setAnim(e, model, "Walk")
			end
		end
	elseif wantFly ~= (e.flying == true) then
		e.swapAt = now + FLIGHT.swap
		if e.anim ~= "Idle" then
			setAnim(e, model, "Idle")
		end
	elseif e.flying then
		if e.anim ~= "Walk" then
			setAnim(e, model, "Walk")
		end
	elseif e.anim == "Idle" then
		if e.speed > V.walkSpeedOn then
			setAnim(e, model, "Walk")
		end
	elseif e.speed < V.walkSpeedOff then
		setAnim(e, model, "Idle")
	end

	-- Blickrichtung: beim Laufen in Bewegungsrichtung, im Stand wie der Spieler
	local walking = if e.flying or e.swapAt ~= nil then e.speed > V.walkSpeedOn else e.anim == "Walk"
	local targetYaw = if walking and moved then e.moveYaw else owner.yaw
	local yawBefore = e.yaw
	e.yaw = lerpAngle(e.yaw, targetYaw, 1 - math.exp(-V.turnSharpness * step))

	-- Boden: Raycast nur nach Bewegung (oder selten zur Sicherheit), mit Budget pro Frame
	local rx = px - e.lastRayPos.X
	local rz = pz - e.lastRayPos.Z
	if
		raysLeft > 0
		and now >= e.nextRay
		and (air > 0 or rx * rx + rz * rz > V.rayMoveThreshold * V.rayMoveThreshold or now >= e.refreshAt)
	then
		raysLeft -= 1
		e.nextRay = now + V.rayMinInterval
		e.refreshAt = now + V.rayRefreshSeconds
		e.lastRayPos = Vector3.new(px, 0, pz)
		local stand = if air > 0 then nil else e.groundY
		local ground = sampleGround(px, pz, owner.feetY, stand, reach)
		if air == 0 and ground ~= nil and ground < e.groundTarget - 3 then
			-- plötzlich tief: nur eine schmale Fuge zwischen zwei Stufen? Dann nicht hineinfallen
			local beside = sampleGround(px - math.sin(e.yaw) * 0.9, pz - math.cos(e.yaw) * 0.9, owner.feetY, stand, reach)
			ground = math.max(ground, beside or ground)
		end
		-- weit über dem Boden: kein Boden gefunden heisst dort "tief unten", nicht "auf Höhe des Spielers"
		e.groundTarget = ground or (if air > 0 then owner.feetY - V.rayDepth else owner.feetY)
		if e.snapGround then
			e.groundY = e.groundTarget
			e.snapGround = false
		end
	end
	e.groundY += (e.groundTarget - e.groundY) * (1 - math.exp(-V.groundSharpness * step))

	-- Anwenden (nur wenn sich etwas sichtbar ändert)
	local y = e.groundY
	if e.hover > 0 then
		y += e.hover + 0.25 * math.sin(now * 2 + e.bobPhase)
	end
	if air > 0 then
		-- Mitfliegen: auf Höhe des Schlittens (jeder etwas anders), über Dächer und Bäume steigt er weich hinweg (Feder)
		local goal = math.max(owner.feetY + FLIGHT.rise + 0.7 * math.sin(e.bobPhase * 3), e.groundTarget + 1)
		if e.airY == nil then
			e.airY, e.airV = y, 0
		end
		local k = FLIGHT.sharpness
		e.airV += ((goal - e.airY) * k * k + (owner.rise - e.airV) * 2 * k) * step
		e.airY += e.airV * step
		y += (e.airY + 0.3 * math.sin(now * 1.7 + e.bobPhase) - y) * air
	else
		e.airY = nil
	end
	-- in die Kurve legen, beim Steigen und Sinken die Nase heben und senken
	local turn = (e.yaw - yawBefore + math.pi) % TWO_PI - math.pi
	local lean = 1 - math.exp(-5 * step)
	e.pitch += (math.clamp((y - e.pos.Y) / step * 0.018, -0.35, 0.35) * air - e.pitch) * lean
	e.roll += (math.clamp(turn / step * 0.16, -0.4, 0.4) * air - e.roll) * lean
	local newPos = Vector3.new(px, y, pz)
	e.pos = newPos
	local delta = newPos - e.appliedPos
	if
		(air > 0 or delta:Dot(delta) > 1e-5 or math.abs(e.yaw - e.appliedYaw) > 1e-3)
		-- 19.12.2026: ausserhalb des Bildes nur rechnen; kommt der Begleiter ins Bild, springt er sofort an seinen Platz
		and (model.Parent == nil or ViewCull.isVisible(newPos, ViewCull.radiusOf(model)))
	then
		e.appliedPos = newPos
		e.appliedYaw = e.yaw
		model:PivotTo(CFrame.new(newPos) * CFrame.fromOrientation(e.pitch, e.yaw, e.roll))
	end
	if model.Parent == nil then
		model.Parent = modelFolder
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		clearView(e, model, camera.CFrame.Position)
	end

	local animStep = provider.step
	if animStep ~= nil then
		animStep(model, step, e.speed)
	end

	-- Regenbogen-Variante: Farbwechsel selten und nur nah
	if e.variant == "Rainbow" and owner.lod == LOD_NEAR then
		e.rainbowAcc += step
		if e.rainbowAcc >= V.rainbowInterval then
			e.rainbowAcc = 0
			DinoBuilder.setHueShift(model, (now * 0.1) % 1)
		end
	end
end

local function stepOwner(owner: Owner, dt: number, now: number)
	local hrp = owner.hrp
	if owner.removed or hrp == nil or hrp.Parent == nil then
		return
	end
	local cf = hrp.CFrame
	local pos = cf.Position
	local look = cf.LookVector
	if look.X * look.X + look.Z * look.Z > 0.01 then
		owner.yaw = lerpAngle(owner.yaw, math.atan2(-look.X, -look.Z), 1 - math.exp(-V.headingSharpness * dt))
	end
	local humanoid = owner.humanoid
	local hip = if humanoid ~= nil then humanoid.HipHeight else 2
	owner.feetY = pos.Y - (hrp.Size.Y * 0.5 + hip)

	-- Tempo des Spielers und: fliegt er gerade? (22.12.2026, gleiche Schwelle wie walk im ChristmasRideController)
	local last = owner.lastPos or pos
	owner.lastPos = pos
	local flat = Vector3.new(pos.X - last.X, 0, pos.Z - last.Z) / math.max(dt, 1e-3)
	if flat.Magnitude > 200 then
		owner.velocity, owner.rise = Vector3.zero, 0 -- Teleport
	else
		owner.velocity = owner.velocity:Lerp(flat, 1 - math.exp(-8 * dt))
		owner.rise += (math.clamp((pos.Y - last.Y) / math.max(dt, 1e-3), -40, 40) - owner.rise) * (1 - math.exp(-8 * dt))
	end
	local ride = Rides.byId[owner.player:GetAttribute(Rides.attribute)]
	owner.riding = ride ~= nil and ride.fly ~= nil
	if owner.riding then
		if now >= owner.nextFloor then
			owner.nextFloor = now + 0.1
			local floor = sampleGround(pos.X, pos.Z, owner.feetY)
			local seen = if floor ~= nil then math.clamp((owner.feetY - floor - 1.4) / 2.6, 0, 1) else 1
			-- erst zwei Messungen nah am Boden heissen "gelandet", nicht schon eine Laterne unter ihm
			owner.airGoal = math.max(seen, owner.airSeen)
			owner.airSeen = seen
		end
	else
		owner.airGoal, owner.airSeen = 0, 0
	end
	owner.air += (owner.airGoal - owner.air) * (1 - math.exp(-5 * dt))
	if owner.airGoal == 0 and owner.air < 0.01 then
		owner.air = 0
	end

	local rot = CFrame.Angles(0, owner.yaw, 0)
	local list = owner.entities
	for i = 1, owner.showCount do
		local e = list[i]
		if e ~= nil and e.model ~= nil then
			updateEntity(owner, e, rot, pos, dt, now)
		end
	end
end

---------------------------------------------------------------------------
-- Automatische Qualität
---------------------------------------------------------------------------

local function adaptQuality(dt: number)
	local a: any = V.adaptive
	if not a.enabled then
		return
	end
	fpsTime += dt
	fpsFrames += 1
	if fpsTime < a.sampleSeconds then
		return
	end
	local fps = fpsFrames / fpsTime
	fpsTime = 0
	fpsFrames = 0
	if fps < a.lowFps and visibleCount >= 3 then
		quality = math.max(a.minQuality, quality - a.step)
		visDirty = true
	elseif fps > a.highFps and quality < 1 then
		quality = math.min(1, quality + a.recover)
		visDirty = true
	end
end

local function onFrame(rawDt: number)
	local dt = math.min(rawDt, 0.1)
	local now = os.clock()
	adaptQuality(dt)
	if visDirty or now >= nextVisibility then
		visibilityPass(now)
	end
	processBuilds()
	raysLeft = V.rayBudgetPerFrame
	for _, owner in activeOwners do
		stepOwner(owner, dt, now)
	end
	CoinFx.layout(activeOwners, now)
end

---------------------------------------------------------------------------
-- Öffentliche Schnittstelle
---------------------------------------------------------------------------

--- Spielt "Walk" oder "Idle" auf einem Begleiter-Modell (über den aktuellen AnimProvider).
function CompanionController.playAnim(model: Model, name: string)
	provider.play(model, name)
end

--- Tauscht die Animation aus (z.B. echte Animator-Animationen von Agent 34).
function CompanionController.setAnimProvider(newProvider: AnimProvider)
	if newProvider == provider then
		return
	end
	local old = provider
	provider = newProvider
	for _, owner in owners do
		for _, e in owner.entities do
			local model = e.model
			if model ~= nil then
				old.detach(model)
				attachAnim(e, model)
			end
		end
	end
end

--- Alle Begleiter ein-/ausblenden (z.B. Einstellung "Begleiter verstecken").
function CompanionController.setEnabled(value: boolean)
	enabled = value
	visDirty = true
end

--- Begleiter anderer Spieler ein-/ausblenden (eigene bleiben).
function CompanionController.setShowOthers(value: boolean)
	showOthers = value
	visDirty = true
end

--- Anzahl gerade sichtbarer Begleiter (Debug/Anzeige).
function CompanionController.getVisibleCount(): number
	return visibleCount
end

--- Aktueller Qualitätsfaktor 0.35..1 (1 = volle Obergrenzen).
function CompanionController.getQuality(): number
	return quality
end

function CompanionController:Init() end

function CompanionController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "CompanionModels"
	folder.Parent = Workspace
	modelFolder = folder

	Players.PlayerAdded:Connect(addOwner)
	Players.PlayerRemoving:Connect(removeOwner)
	for _, player in Players:GetPlayers() do
		addOwner(player)
	end

	RunService.RenderStepped:Connect(onFrame)
	ChristmasDecor.Changed:Connect(function()
		for _, owner in owners do
			layoutOwner(owner)
		end
	end)

	-- Welle A 08.12.2026: Münzen-Anzeige. Attribut = Pausiert/aktiv, Remote Income = schwebende Zahlen.
	if LocalPlayer ~= nil then
		LocalPlayer:GetAttributeChangedSignal(ATTR_RATE):Connect(readEarning)
		readEarning()
	end
	task.spawn(function()
		local ok, remote = pcall(function()
			local Net = loadShared("Net")
			return Net.event("Companion", "Income")
		end)
		if ok and remote ~= nil then
			local incomeEvent = remote :: RemoteEvent
			incomeEvent.OnClientEvent:Connect(function(payload: any)
				local fine, err = pcall(onIncome, payload)
				if not fine then
					warn("[CompanionController] Münzen-Anzeige: " .. tostring(err))
				end
			end)
		else
			warn("[CompanionController] Remote Companion.Income fehlt: " .. tostring(remote))
		end
	end)
end

return CompanionController
