--!nonstrict
--[[
	ShopFxController/Petrify.luau – Dinos versteinern und umfallen lassen (Meteor-Nuke, Shop-Ausbau 08.12.2026).

	Nur Optik, nur auf diesem Client. Kein Server-Zustand, niemand verliert etwas.

	- Betroffen: alle Modelle mit CollectionService-Tag "DinoModel" (DinoBuilder), die Nachkommen von workspace sind.
	  Nie Modelle in ViewportFrames/PlayerGui (die sind keine Nachkommen von workspace). Die Kampf-Arena
	  (workspace.BattleArena, BattleUIController) bleibt unberührt: ein laufender Kampf soll nicht einfrieren.
	- Versteinert: alle sichtbaren Teile grau (Slate, Helligkeit nach der alten Farbe), Partikel/Lichter aus,
	  Animationen über Shared.Animations gestoppt (Ruhepose). Danach fällt das Modell auf die Seite.
	- Attribut "Petrified" = true am Modell, solange es versteinert ist: CompanionController hält Begleiter dann an
	  (keine Bewegung, keine Animation), ParkController lässt den Regenbogen-Farbwechsel aus.
	- Bis `untilServerTime` (Server-Zeit); danach stehen alle wieder auf, Farben/Material/Lage zurück und Idle wieder
	  (nur bei Modellen, die vorher animiert waren).
	- Neue Modelle, die währenddessen erscheinen, werden sofort versteinert (ohne Fall-Animation).

	    Petrify.start(untilServerTime, { animate = true, onRevive = function() end })   -- erneut: verlängert nur
	    Petrify.reviveAll(animate?)   -- sofort zurück
	    Petrify.isActive(), Petrify.count()
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

--- Shared.Animations (fehlt es: Modelle bleiben nur grau, ohne Anhalten der Animation).
local Animations = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Animations") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[ShopFx] Shared.Animations fehlt: {result}`)
	return nil
end)()

local Petrify = {}

--- Offene Werte (Standard, leicht änderbar).
Petrify.Settings = {
	tag = "DinoModel",
	attribute = "Petrified",
	--- Stein-Farben: dunkle Teile -> stoneDark, helle Teile -> stoneLight (Muster bleibt erkennbar).
	stoneDark = Color3.fromRGB(78, 76, 74),
	stoneLight = Color3.fromRGB(150, 148, 142),
	material = Enum.Material.Slate,
	--- Umfallen: Drehung um die untere Längskante der Bounding-Box.
	-- STUDIO-TEST: Fallen die Dinos sauber auf die Seite (Lage der Längsachse je Modell)? Sonst knockAngle kleiner
	-- oder knockOver = false (dann nur versteinert).
	knockOver = true,
	knockAngle = 80,
	fallSeconds = 0.45,
	riseSeconds = 0.6,
	--- Leistung: höchstens so viele Modelle mit Fall-Animation (Rest fällt sofort), höchstens so viele insgesamt.
	maxAnimatedModels = 60,
	maxModels = 400,
	--- Ordner in workspace, deren Modelle nie versteinert werden.
	skipContainers = { BattleArena = true },
}

local S = Petrify.Settings

type Tip = { pivot: CFrame, edge: Vector3, axis: Vector3, angle: number }
type Record = {
	parts: { [BasePart]: { color: Color3, material: Enum.Material } },
	effects: { [Instance]: boolean },
	tip: Tip?,
	wasAnimated: boolean,
}
type Motion = { tip: Tip, from: number, to: number, start: number, duration: number, ease: (number) -> number, onDone: (() -> ())? }

local records: { [Model]: Record } = {}
local recordCount = 0
local motions: { [Model]: Motion } = {}
local driver: RBXScriptConnection? = nil
local connections: { RBXScriptConnection } = {}
local active = false
local untilTime = 0
local timerToken = 0
local onRevive: (() -> ())? = nil

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function easeIn(a: number): number
	return a * a
end

local function easeOut(a: number): number
	return 1 - (1 - a) * (1 - a)
end

local function stoneFor(color: Color3): Color3
	local luma = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	return S.stoneDark:Lerp(S.stoneLight, math.clamp(luma * 1.4, 0, 1))
end

local function isEligible(inst: Instance): boolean
	if not inst:IsA("Model") or not inst:IsDescendantOf(Workspace) then
		return false
	end
	local node = inst.Parent
	while node ~= nil and node ~= Workspace do
		if S.skipContainers[node.Name] then
			return false
		end
		node = node.Parent
	end
	return true
end

--- Drehung um die untere Längskante (k = 0 stehend, 1 umgefallen).
local function tipCFrame(tip: Tip, k: number): CFrame
	local rotation = CFrame.new(tip.edge) * CFrame.fromAxisAngle(tip.axis, tip.angle * k) * CFrame.new(-tip.edge)
	return rotation * tip.pivot
end

local function makeTip(model: Model): Tip?
	local ok, boxCFrame, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if not ok or typeof(boxCFrame) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return nil
	end
	local side = if math.random() < 0.5 then -1 else 1
	-- Kante unten auf der Seite, zu der das Modell fällt; Achse = Längsachse (LookVector) der Bounding-Box
	local edge = (boxCFrame :: CFrame) * Vector3.new(side * size.X / 2, -size.Y / 2, 0)
	return {
		pivot = model:GetPivot(),
		edge = edge,
		axis = (boxCFrame :: CFrame).LookVector,
		angle = math.rad(S.knockAngle) * side,
	}
end

local function ensureDriver()
	if driver ~= nil then
		return
	end
	driver = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for model, motion in motions do
			local a = math.clamp((now - motion.start) / motion.duration, 0, 1)
			local k = motion.from + (motion.to - motion.from) * motion.ease(a)
			if model.Parent ~= nil then
				pcall(model.PivotTo, model, tipCFrame(motion.tip, k))
			end
			if a >= 1 then
				motions[model] = nil
				if motion.onDone then
					task.spawn(motion.onDone)
				end
			end
		end
		if next(motions) == nil and driver ~= nil then
			driver:Disconnect()
			driver = nil
		end
	end)
end

local function startMotion(model: Model, tip: Tip, from: number, to: number, duration: number, ease: (number) -> number, onDone: (() -> ())?)
	motions[model] = { tip = tip, from = from, to = to, start = os.clock(), duration = math.max(duration, 0.05), ease = ease, onDone = onDone }
	ensureDriver()
end

local function countMotions(): number
	local n = 0
	for _ in motions do
		n += 1
	end
	return n
end

---------------------------------------------------------------------------
-- Versteinern / Aufwecken
---------------------------------------------------------------------------
local function petrifyModel(model: Model, animate: boolean)
	if records[model] ~= nil or recordCount >= S.maxModels or not isEligible(model) then
		return
	end
	local record: Record = { parts = {}, effects = {}, tip = nil, wasAnimated = false }
	records[model] = record
	recordCount += 1

	-- Animationen anhalten (Ruhepose); merken, ob danach wieder Idle laufen soll
	if Animations then
		local okPlaying, playing = pcall(Animations.isPlaying, model)
		record.wasAnimated = okPlaying and playing == true
		pcall(Animations.stop, model)
	end

	-- Farbe und Material: Stein. Unsichtbare Teile (Hitbox, Wurzel) bleiben, wie sie sind.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			if descendant.Transparency < 1 then
				record.parts[descendant] = { color = descendant.Color, material = descendant.Material }
				descendant.Color = stoneFor(descendant.Color)
				descendant.Material = S.material
			end
		elseif
			descendant:IsA("ParticleEmitter")
			or descendant:IsA("Trail")
			or descendant:IsA("Beam")
			or descendant:IsA("Light")
			or descendant:IsA("Fire")
			or descendant:IsA("Sparkles")
			or descendant:IsA("Smoke")
		then
			record.effects[descendant] = (descendant :: any).Enabled
			;(descendant :: any).Enabled = false
		end
	end
	pcall(model.SetAttribute, model, S.attribute, true)

	-- Umfallen
	if S.knockOver then
		local tip = makeTip(model)
		if tip then
			record.tip = tip
			if animate and countMotions() < S.maxAnimatedModels then
				startMotion(model, tip, 0, 1, S.fallSeconds + math.random() * 0.25, easeIn)
			else
				pcall(model.PivotTo, model, tipCFrame(tip, 1))
			end
		end
	end
end

local function restoreLooks(record: Record)
	for part, saved in record.parts do
		if part.Parent ~= nil then
			part.Color = saved.color
			part.Material = saved.material
		end
	end
	for effect, enabled in record.effects do
		if effect.Parent ~= nil then
			(effect :: any).Enabled = enabled
		end
	end
end

--- Modell zurück. animate = aufstehen (sonst sofort). inWorld = false: Modell hat workspace verlassen (kein Idle).
local function reviveModel(model: Model, animate: boolean, inWorld: boolean)
	local record = records[model]
	if record == nil then
		return
	end
	records[model] = nil
	recordCount = math.max(recordCount - 1, 0)
	motions[model] = nil
	restoreLooks(record)

	local function finish()
		pcall(model.SetAttribute, model, S.attribute, nil)
		if inWorld and record.wasAnimated and Animations and model:IsDescendantOf(Workspace) then
			pcall(Animations.play, model, "Idle")
		end
	end

	local tip = record.tip
	if tip then
		if animate and inWorld and model.Parent ~= nil then
			startMotion(model, tip, 1, 0, S.riseSeconds, easeOut, finish)
			return
		end
		pcall(model.PivotTo, model, tip.pivot)
	end
	finish()
end

local function disconnectAll()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

--- Alle Dinos bis untilServerTime versteinern. opts.animate (Standard true): umfallen mit Animation.
--- opts.onRevive: läuft einmal, wenn alle wieder aufstehen (z. B. Sound). Erneuter Aufruf verlängert nur.
function Petrify.start(untilServerTime: number, opts: { [string]: any }?)
	local o = opts or {}
	local animate = o.animate ~= false
	if type(o.onRevive) == "function" then
		onRevive = o.onRevive
	end
	untilTime = math.max(untilTime, tonumber(untilServerTime) or 0)
	if untilTime <= Workspace:GetServerTimeNow() then
		return
	end

	if not active then
		active = true
		-- Neue Modelle (Begleiter kommen aus dem Pool, Park-Plätze laden nach): sofort versteinern
		table.insert(connections, CollectionService:GetInstanceAddedSignal(S.tag):Connect(function(inst)
			if active then
				-- einen Frame warten: DinoBuilder setzt Farben/Lage evtl. erst nach dem Taggen
				task.defer(function()
					if active and inst:IsA("Model") then
						petrifyModel(inst, false)
					end
				end)
			end
		end))
		-- Modelle, die workspace verlassen (Pool, Zerstören): sofort zurück, damit sie sauber wiederverwendet werden
		table.insert(connections, CollectionService:GetInstanceRemovedSignal(S.tag):Connect(function(inst)
			if inst:IsA("Model") and records[inst] ~= nil then
				reviveModel(inst, false, false)
			end
		end))
	end
	for _, inst in CollectionService:GetTagged(S.tag) do
		if inst:IsA("Model") then
			petrifyModel(inst, animate)
		end
	end

	-- Uhr: bis untilTime warten (verlängerbar), dann alle aufwecken
	timerToken += 1
	local mine = timerToken
	task.spawn(function()
		while active and mine == timerToken do
			local left = untilTime - Workspace:GetServerTimeNow()
			if left <= 0 then
				break
			end
			task.wait(math.min(left, 1))
		end
		if active and mine == timerToken then
			Petrify.reviveAll(true)
		end
	end)
end

--- Alle sofort (oder mit Aufsteh-Animation) zurück.
function Petrify.reviveAll(animate: boolean?)
	local wasActive = active
	active = false
	untilTime = 0
	timerToken += 1
	disconnectAll()
	local list = {}
	for model in records do
		table.insert(list, model)
	end
	for _, model in list do
		local ok, err = pcall(reviveModel, model, animate ~= false, model:IsDescendantOf(Workspace))
		if not ok then
			warn(`[ShopFx] Aufwecken fehlgeschlagen: {err}`)
		end
	end
	local callback = onRevive
	onRevive = nil
	if wasActive and callback then
		task.spawn(callback)
	end
end

function Petrify.isActive(): boolean
	return active
end

function Petrify.count(): number
	return recordCount
end

return Petrify
