--!nonstrict
--[[
	ChristmasDecor – Weihnachts-Schmuck für alle Dinos und Drachen (21.12.2026, Wunsch des Nutzers). Nur Optik, kein Bonus.
	Entwurf (vom Nutzer abgenommen): docs/weihnachten/entwurf, Bilder A1 bis A7.

	Während des Events (Christmas.isActive) trägt jeder Dino Schmuck passend zur Art. Schals und Bänder werden aus dem
	Querschnitt der echten Bauteile berechnet (Geometry.fit) und liegen darum bei jeder Art aussen an. Der Plan einer Art
	wird einmal in kleinen Portionen gerechnet und dann für alle Modelle dieser Art benutzt.

	    ChristmasDecor.apply(model, opts?)   Schmuck an ein Modell von DinoBuilder.build (darf schon stehen und skaliert sein)
	        opts.lite      wenige Teile (Handy, LOD)
	        opts.noSleigh  ohne Schlitten (Kampf)
	        opts.done      Funktion(höher): Schmuck ist dran oder weg, so viel ragt er über den Körper (fürs Namensschild)
	    ChristmasDecor.remove(model)         Schmuck weg, Modell nicht mehr beobachten
	    ChristmasDecor.setEnabled(on)        Einstellung "Christmas outfits"
	    ChristmasDecor.sleighDragon()        Id des stärksten Drachen (er zieht den Schlitten)
	    ChristmasDecor.sleighRoom(id, scale) Platz hinter dem Drachen für den Schlitten (0 = keiner)
	    ChristmasDecor.Changed               Ereignis: Event oder Einstellung hat gewechselt

	Ändert sich das Event oder die Einstellung, zieht das Modul alle beobachteten Modelle von selbst um.
	Weihnachts-Dinos und der Boss haben eigenen Schmuck und bekommen keinen (auch Modelle mit Attribut NoChristmasDecor).
]]

local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local Modules = Shared:WaitForChild("Modules")
local Christmas = require(Shared:WaitForChild("Config"):WaitForChild("Christmas")) :: any
local Dragons = require(Shared.Config:WaitForChild("Dragons")) :: any
local Data = require(Shared:WaitForChild("Data")) :: any
local DinoBuilder = require(Modules:WaitForChild("DinoBuilder")) :: any
local Geometry = require(script:WaitForChild("Geometry")) :: any
local Outfits = require(script:WaitForChild("Outfits")) :: any

local ChristmasDecor = {}

local FOLDER = "XmasDecor"
ChristmasDecor.folderName = FOLDER

--------------------------------------------------------------------------------
-- Welche Art trägt was
--------------------------------------------------------------------------------
local HAT = { "hat" }
local HAT_SCARF = { "hat", "scarf" }
local HAT_RIBBON = { "hat", "ribbon" }
local DEER = { "antlers", "nose" }
local LONGNECK = { "lights", "antlers", "nose" }
local FRILL = { "horns", "frill", "nose" }
local DRAGON = { "wings", "ice", "flakes" }
local DRAGON_SLEIGH = { "wings", "hat", "flakes" }

-- Säugetiere und andere, bei denen der Körperbau nicht zur Art passt
local SPECIAL: { [string]: { string } } = {
	Mammoth = HAT_SCARF,
	Megatherium = HAT_SCARF,
	Gigantopithecus = HAT, -- Kopf sitzt direkt zwischen den Schultern
	WoollyRhino = HAT_SCARF,
	Megaloceros = { "lights", "nose" }, -- hat schon ein Geweih
	Kairuku = HAT_SCARF,
	EisGolem = HAT_SCARF,
	EisNashorn = HAT_SCARF,
	Andrewsarchus = HAT_SCARF,
	Daeodon = HAT_SCARF,
	DireBear = HAT_SCARF,
	Frostgar = HAT,
	Acrobear = HAT_SCARF,
	Maiabear = HAT_SCARF,
	Mapusarchus = HAT_SCARF,
	Tarbodaeon = HAT_SCARF,
	Eoraptor = HAT,
	Eiswolf = HAT_SCARF,
	UrzeitWolf = HAT_SCARF,
	FrostSaebelzahntiger = HAT_SCARF,
	FrostBison = { "scarf", "nose" },
	Mammorok = HAT_SCARF,
	Mammutrex = HAT_SCARF,
	PanzerMammut = HAT_SCARF,
}

local RARE = { Rare = true, Epic = true, Legendary = true, Mythic = true, Secret = true, Godly = true, Special = true }

local ownDecor: { [string]: boolean } = {}
if Christmas.egg and Christmas.egg.dinos then
	for k, v in Christmas.egg.dinos do
		local id = if type(v) == "table" then v.id or v.dinoId or k elseif type(v) == "string" then v else k
		if type(id) == "string" then
			ownDecor[id] = true
		end
	end
end
for _, dragon in Christmas.eggFor("dragon").dinos do -- 22.12.2026: auch die 5 Weihnachts-Drachen bringen ihren Schmuck selbst mit
	ownDecor[dragon.id] = true
end
for _, id in { "XmasRaptor", "XmasAnky", "XmasLongneck", "XmasTrike", "SantaRex", "SantaClausRex", "KrampusDragon" } do
	ownDecor[id] = true
end
for _, boss in Christmas.bosses or { Christmas.boss } do -- 22.12.2026: beide Bosse
	ownDecor[boss.id] = true
end

local strongest: string? = nil
function ChristmasDecor.sleighDragon(): string
	if not strongest then
		local best, id = -1, ""
		for dragonId, entry in Dragons.byId do
			local ok, r = pcall(Data.getCombatRating, dragonId)
			if ok and (entry :: any).kind ~= "Christmas" and not (entry :: any).parents and type(r) == "number" and r > best then
				best, id = r, dragonId
			end
		end
		strongest = id
	end
	return strongest :: string
end

local function isDragon(id: string): boolean
	return Dragons.byId[id] ~= nil or id:sub(1, 7) == "Dragon_"
end

local function eatsMeat(id: string, plan: string): boolean
	local tags = Data.getTags(id)
	if type(tags) == "table" and #tags > 0 then
		return table.find(tags, "Fleischfresser") ~= nil
	end
	return plan == "BigTheropod" or plan == "Raptor" or plan == "Sprawler" or plan == "Other"
end

-- Kragen vorhanden? (Säugetiere mit gleichem Körperbau haben keinen)
local function hasFrill(model: Model): boolean
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local n = tostring(p:GetAttribute("PartName") or p.Name):lower()
			if n:find("^frillrim") or n:find("^fr_base") then
				return true
			end
		end
	end
	return false
end

-- Schmuck einer Art während des Events, nil = keiner
function ChristmasDecor.itemsFor(id: string, model: Model): { string }?
	if ownDecor[id] then
		return nil
	end
	if isDragon(id) then
		return if id == ChristmasDecor.sleighDragon() then DRAGON_SLEIGH else DRAGON
	end
	local modelId = model:GetAttribute("ModelId")
	local special = SPECIAL[id] or (type(modelId) == "string" and SPECIAL[modelId]) or nil
	if special then
		return special
	end
	local plan = tostring(model:GetAttribute("BodyPlan"))
	local meat = eatsMeat(id, plan)
	if plan == "Avian" or plan == "Pterosaur" then
		return HAT
	elseif plan == "MarineReptile" then
		return HAT_RIBBON
	elseif plan == "Sauropod" and not meat then
		return LONGNECK
	elseif not meat and hasFrill(model) then
		return FRILL
	elseif not meat then
		return DEER
	elseif plan == "BigTheropod" or RARE[tostring(Data.getRarity(id))] then
		return HAT_SCARF
	end
	return HAT
end

--------------------------------------------------------------------------------
-- Pläne (einmal pro Bauplan, Detail und Schmuck)
--------------------------------------------------------------------------------
local plans: { [string]: any } = {}
local waiting: { [string]: { any } } = {}
local queue: { () -> () } = {}
local working = false

local function computePlan(id: string, detail: string, items: { string }, lite: boolean, sleigh: boolean): any
	local model = DinoBuilder.build(id, { scale = 1, animated = true, detail = detail, castShadow = false })
	if not model then
		return { parts = {}, beams = {}, flakes = false }
	end
	Geometry.beginSlice()
	local ctx = Geometry.collect(model)
	local key = model:GetAttribute("ModelId")
	local plan = Outfits.plan(ctx, items, lite, if type(key) == "string" then key else id)
	-- wie weit der Schmuck über den Körper ragt (Grundhaltung, Massstab 1)
	local y1, z1, x1 = -math.huge, -math.huge, 0
	for _, c in ctx.convs do
		for _, v in c.verts do
			y1, z1 = math.max(y1, v.Y), math.max(z1, v.Z)
			if c.joint == "Body" then
				x1 = math.max(x1, math.abs(v.X))
			end
		end
	end
	local top = y1
	for _, s in plan.parts do
		local carrier = model:FindFirstChild(s.j)
		if carrier and carrier:IsA("BasePart") and model.PrimaryPart then
			local cf = model.PrimaryPart.CFrame:ToObjectSpace(carrier.CFrame * s.cf)
			local h = s.s / 2
			top = math.max(top, cf.Y + math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z)
		end
	end
	plan.rise = math.max(0, top - y1)
	if sleigh then
		local body = ctx.joints.Body.pos
		-- Schlitten so gross, dass die Lehne etwa bis zum Rücken des Drachen reicht
		local k = math.clamp((body.Y + 0.6) / 3.6, 0.5, 2.6)
		plan.sleigh = { k = k, z = z1 + 3.4 * k, body = body, side = x1, len = 6.6 * k }
	end
	ctx.convs, ctx.core, ctx.rest, ctx.head = nil, nil, nil, nil
	model:Destroy()
	return plan
end
ChristmasDecor.computePlan = computePlan

local function pump()
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1) :: () -> ()
			local ok, err = pcall(job)
			if not ok then
				warn("[ChristmasDecor] " .. tostring(err))
			end
		end
		working = false
	end)
end

--------------------------------------------------------------------------------
-- Ans Modell bauen
--------------------------------------------------------------------------------
local function proto(class: string, shape: Enum.PartType?): BasePart
	local p = Instance.new(class) :: any
	if shape then
		p.Shape = shape
	end
	p.Name = FOLDER
	p.Anchored = false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end
local PROTO = { P = proto("Part", Enum.PartType.Block), B = proto("Part", Enum.PartType.Ball), W = proto("WedgePart") }

local function hang(p: BasePart, carrier: BasePart, offset: CFrame)
	p.CFrame = carrier.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = carrier, p
	w.C0 = offset
	w.Parent = p
end

local function sized(cf: CFrame, k: number): CFrame
	return cf.Rotation + cf.Position * k
end

local function basis(dir: Vector3?): CFrame
	if not dir then
		return CFrame.identity
	end
	local up = if math.abs(dir.Y) > 0.9 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
	local z = dir:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.zero, dir.Unit, z:Cross(dir).Unit, z)
end

local function beam(folder: Instance, p0: BasePart, p1: BasePart, a0: CFrame, a1: CFrame, w: number, c0: number, c1: number, segments: number)
	local x, y = Instance.new("Attachment"), Instance.new("Attachment")
	x.CFrame, y.CFrame = a0, a1
	x.Parent, y.Parent = p0, p1
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = x, y
	b.Width0, b.Width1 = w, w
	b.CurveSize0, b.CurveSize1 = c0, c1
	b.Segments = segments
	b.FaceCamera = true
	b.LightInfluence = 1
	b.Color = ColorSequence.new(Outfits.wire)
	b.Transparency = NumberSequence.new(0)
	b.Parent = folder
	return b
end

local function snow(folder: Instance, carrier: BasePart, k: number)
	local box = PROTO.P:Clone()
	box.Transparency = 1
	box.Size = Vector3.new(5, 1, 6) * k
	hang(box, carrier, CFrame.new(0, 1.8 * k, 0))
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/SquareParticle.png"
	e.Rate = 5
	e.Lifetime = NumberRange.new(1.8, 2.8)
	e.Speed = NumberRange.new(0.1, 0.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -0.9 * k, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Size = NumberSequence.new(0.16 * k)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#EAF6FF"))
	e.LightInfluence = 0.4
	e.Parent = box
	box.Parent = folder
end

local function sleighTo(folder: Instance, model: Model, map: { [string]: BasePart }, info: any, scale: number, lite: boolean)
	local root = model.PrimaryPart
	local Models = Modules:FindFirstChild("ChristmasModels")
	if not root or not Models then
		return
	end
	local ok, sleigh = pcall(function()
		return (require(Models) :: any).sleigh({ low = lite, rider = false })
	end)
	if not ok or not sleigh then
		return
	end
	local k = info.k * scale
	local at = CFrame.new(0, 0, info.z * scale)
	local base = sleigh.PrimaryPart and sleigh.PrimaryPart.CFrame or CFrame.identity
	local front: BasePart? = nil
	for _, p in sleigh:GetDescendants() do
		if p:IsA("BasePart") and p ~= sleigh.PrimaryPart then
			local cf = base:Inverse() * p.CFrame
			p.Size *= k
			p.Name = FOLDER
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
			hang(p, root, at * sized(cf, k))
			p.Parent = folder
			if not front or cf.Z < -2 then
				front = p
			end
		end
	end
	sleigh:Destroy()
	-- Zügel: zwei durchhängende Seile vom Körper zum Schlitten
	local body = map.Body
	if body and front then
		for _, s in { -1, 1 } do
			local p0 = Vector3.new(s * info.side * 0.9, info.body.Y, info.body.Z) * scale
			local p1 = (at * CFrame.new(s * 1.12 * k, 1.35 * k, -2.9 * k)).Position
			local w0, w1 = root.CFrame * p0, root.CFrame * p1
			local a0 = body.CFrame:ToObjectSpace(CFrame.new(w0) * root.CFrame.Rotation * CFrame.Angles(0, math.rad(-90), 0))
			local a1 = (front :: BasePart).CFrame:ToObjectSpace(CFrame.new(w1) * root.CFrame.Rotation * CFrame.Angles(0, math.rad(-90), 0))
			local b = beam(folder, body, front :: BasePart, a0, a1, 0.12 * k, 0, 0, 4)
			b.Color = ColorSequence.new(Color3.fromHex("#6B3F1D"))
		end
	end
end

local function attach(model: Model, plan: any, key: string, opts: any)
	local scale = model:GetScale()
	local map: { [string]: BasePart } = {}
	for _, c in model:GetDescendants() do
		if c:IsA("BasePart") and not map[c.Name] then
			map[c.Name] = c
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder:SetAttribute("Key", key)
	local made: { [any]: BasePart } = {}
	for _, s in plan.parts do
		local carrier = map[s.j]
		if carrier then
			local p = PROTO[s.k]:Clone()
			p.Size = s.s * scale
			p.Color = s.c
			p.Material = s.m
			hang(p, carrier, sized(s.cf, scale))
			p.Parent = folder
			made[s] = p
		end
	end
	for _, b in plan.beams do
		local p0, p1 = made[b.a], made[b.b]
		if p0 and p1 then
			beam(folder, p0, p1, basis(b.ta), basis(b.tb), b.w * scale, b.ca * scale, b.cb * scale, if b.ta then 6 else 1)
		end
	end
	if plan.flakes and map.Body then
		snow(folder, map.Body, scale)
	end
	if plan.sleigh and not opts.noSleigh then
		sleighTo(folder, model, map, plan.sleigh, scale, opts.lite == true)
	end
	folder.Parent = model
	if opts.done then
		task.spawn(opts.done, (plan.rise or 0) * scale)
	end
end

--------------------------------------------------------------------------------
-- Beobachten
--------------------------------------------------------------------------------
local enabled = true
local watched: { [Model]: any } = {}
local links: { [Model]: RBXScriptConnection } = {}
local listening = false
local changed = Instance.new("BindableEvent")
ChristmasDecor.Changed = changed.Event

local function clearFolder(model: Model, opts: any?)
	local f = model:FindFirstChild(FOLDER)
	if f then
		f:Destroy()
		if opts and opts.done then
			task.spawn(opts.done, 0)
		end
	end
end

local function update(model: Model)
	local opts = watched[model]
	if not opts then
		return
	end
	local id = tostring(model:GetAttribute("DinoId"))
	local items: { string }? = nil
	if enabled and Christmas.isActive() and model:GetAttribute("NoChristmasDecor") ~= true then
		items = ChristmasDecor.itemsFor(id, model)
	end
	if not items then
		opts.want = nil
		clearFolder(model, opts)
		return
	end
	local detail = tostring(model:GetAttribute("Detail") or "full")
	local lite = opts.lite == true
	local sleigh = items == DRAGON_SLEIGH
	local key = `{model:GetAttribute("ModelId")}|{detail}|{lite}|{table.concat(items, "+")}|{sleigh}`
	opts.want = key
	local have = model:FindFirstChild(FOLDER)
	if have and have:GetAttribute("Key") == key then
		if opts.done then
			task.spawn(opts.done, if plans[key] then (plans[key].rise or 0) * model:GetScale() else 0)
		end
		return
	end
	clearFolder(model)
	local plan = plans[key]
	if plan then
		attach(model, plan, key, opts)
		return
	end
	if waiting[key] then
		table.insert(waiting[key], model)
		return
	end
	waiting[key] = { model }
	table.insert(queue, function()
		local ok, result = pcall(computePlan, id, detail, items, lite, sleigh)
		local list = waiting[key]
		waiting[key] = nil
		if not ok then
			result = { parts = {}, beams = {}, flakes = false }
			warn(`[ChristmasDecor] {id}: Schmuck nicht berechnet`)
		end
		plans[key] = result
		for _, m in list do
			local o = watched[m]
			if o and o.want == key and not m:FindFirstChild(FOLDER) then
				attach(m, result, key, o)
			end
		end
	end)
	pump()
end

function ChristmasDecor.refresh()
	local list = {}
	for model in watched do
		list[#list + 1] = model
	end
	for _, model in list do
		update(model)
	end
	changed:Fire()
end

function ChristmasDecor.apply(model: Model?, opts: { lite: boolean?, noSleigh: boolean?, done: ((number) -> ())? }?)
	if not model then
		return
	end
	if not listening then
		listening = true
		Workspace:GetAttributeChangedSignal(Christmas.activeAttribute or "ChristmasActive"):Connect(ChristmasDecor.refresh)
	end
	watched[model] = if opts then table.clone(opts) :: any else {}
	if not links[model] then
		links[model] = model.Destroying:Connect(function()
			watched[model] = nil
			links[model] = nil
		end)
	end
	update(model)
end

function ChristmasDecor.remove(model: Model?)
	if not model then
		return
	end
	watched[model] = nil
	local link = links[model]
	if link then
		link:Disconnect()
		links[model] = nil
	end
	clearFolder(model)
end

function ChristmasDecor.setEnabled(on: boolean)
	if enabled ~= on then
		enabled = on
		ChristmasDecor.refresh()
	end
end

--- So viel ragt der Schmuck gerade über den Körper (Studs), 0 ohne Schmuck.
function ChristmasDecor.riseOf(model: Model): number
	local f = model:FindFirstChild(FOLDER)
	local plan = f and plans[f:GetAttribute("Key")]
	return if plan then (plan.rise or 0) * model:GetScale() else 0
end

function ChristmasDecor.sleighRoom(id: string, scale: number): number
	if enabled and Christmas.isActive() and isDragon(id) and id == ChristmasDecor.sleighDragon() then
		return 7.5 * scale
	end
	return 0
end

return ChristmasDecor
