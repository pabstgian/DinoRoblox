--!strict
--[[
	ChristmasModels – Modelle für die Dinge aus dem Weihnachts-Shop (21.12.2026): Schlitten, Rentier-Raptor, Christbaum, Schneemann,
	Geschenk. Alles aus einfachen Teilen, ohne Uploads. Entwurf: docs/weihnachten/entwurf (sleigh, C1_lobby).

	Alle Modelle: Boden = y 0, vorne = -Z, PrimaryPart "Root" (unsichtbar) im Ursprung, verankert, ohne Kollision und
	Schatten. Der Aufrufer versetzt mit model:PivotTo(...) oder hängt mit ChristmasModels.weld(model) alles an Root (dann bewegt root.CFrame das ganze Modell).

	    ChristmasModels.sleigh({ low = false, rider = false })   rider = Platz für die Beine (keine Geschenke vorne)
	    ChristmasModels.reindeer(animated?, team?)   Rentier-Raptor zum Reiten (braucht DinoBuilder), mit Zaumzeug für die
	        Zügel (Attachments "ReinL", "ReinR"). team = vor dem Schlitten: bunte Lichter im Geweih, kein Zaumzeug
	    ChristmasModels.reindeerLite()   derselbe aus wenigen Teilen (Handy, andere Spieler), schon an Root gehängt.
	        ChristmasModels.trot(model, Schritt, Stärke) bewegt Beine und Schwanz
	    ChristmasModels.tree(height, low)    ChristmasModels.snowman()    ChristmasModels.present(size, Farbe, Band)
]]

local ChristmasModels = {}

local hex = Color3.fromHex
local C = {
	red = hex("#C81E28"),
	dred = hex("#8E1119"),
	white = hex("#F3F8FC"),
	gold = hex("#FFC93C"),
	green = hex("#1F8A43"),
	pine = hex("#1F5A40"),
	pine2 = hex("#2A6B4D"),
	brown = hex("#6B3F1D"),
	sack = hex("#7B4D2A"),
	cream = hex("#F2E2C4"),
	black = hex("#1C1C22"),
	skin = hex("#F2C29B"),
	carrot = hex("#FF7A1A"),
}
ChristmasModels.colors = C
ChristmasModels.lights = { hex("#FF3B3B"), hex("#FFD23B"), hex("#3BFF74"), hex("#3BB6FF"), hex("#FF6BE6") }

local V, A = Vector3.new, CFrame.Angles
local rad = math.rad

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function new(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = V(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.Parent = model
	model.PrimaryPart = root
	return model
end

local function box(model: Instance, cf: CFrame, size: Vector3, color: Color3, neon: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = model
	return p
end

local function ball(model: Instance, cf: CFrame, d: number, color: Color3, neon: boolean?): Part
	return box(model, cf, V(d, d, d), color, neon, Enum.PartType.Ball)
end

--- Rundstab von a nach b
local function rod(model: Instance, a: Vector3, b: Vector3, d: number, color: Color3): Part
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	return box(model, cf * A(0, rad(90), 0), V(length, d, d), color, false, Enum.PartType.Cylinder)
end

local function bow(model: Instance, cf: CFrame, s: number, color: Color3)
	for _, k in { -1, 1 } do
		box(model, cf * at(k * 0.52 * s, 0.14 * s, 0) * A(0, 0, rad(k * 20)), V(0.95 * s, 0.62 * s, 0.4 * s), color)
	end
	box(model, cf, V(0.42 * s, 0.42 * s, 0.5 * s), color)
end

local function gift(model: Instance, cf: CFrame, s: number, color: Color3, ribbon: Color3)
	box(model, cf * at(0, s / 2, 0), V(s, s, s), color)
	box(model, cf * at(0, s / 2, 0), V(s * 1.03, s * 1.02, s * 0.2), ribbon)
	box(model, cf * at(0, s / 2, 0), V(s * 0.2, s * 1.02, s * 1.03), ribbon)
	bow(model, cf * at(0, s * 1.1, 0), s * 0.38, ribbon)
end

--- Alle Teile fest an "Root" hängen. Root bleibt verankert: ein root.CFrame = ... je Bild bewegt das ganze Modell.
function ChristmasModels.weld(model: Model): Model
	local root = model.PrimaryPart :: BasePart
	local origin = root.CFrame
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = root, p
			w.C0 = origin:ToObjectSpace(p.CFrame)
			w.Parent = p
			p.Massless = true
			p.Anchored = false
		end
	end
	return model
end

--- Rentier-Raptor zum Reiten: der Velociraptor in Rentier-Farben mit Geweih, roter Nase, Glöckchen-Kragen und Decke.
--- Bewegliches Modell (Shared.Animations), Root verankert. Grösse schon passend zum Reiter.
function ChristmasModels.reindeer(animated: boolean?, team: boolean?): Model
	local DinoBuilder = require(script.Parent.DinoBuilder) :: any
	local m: Model = DinoBuilder.build("Velociraptor", {
		variant = "None", scale = 1, detail = "low", animated = animated ~= false, anchored = true, castShadow = false,
	})
	m.Name = "ReindeerRaptor"
	m:SetAttribute("NoChristmasDecor", true) -- trägt schon seinen eigenen Schmuck
	local coat: { [string]: Color3 } = {
		g = hex("#8F5E36"), gl = hex("#AD7A4A"), gd = hex("#6E4526"), gdd = hex("#4C2E18"), b = hex("#F2E2C4"), bd = hex("#D9C39C"),
	}
	local joints: { [string]: BasePart } = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local color = coat[tostring(p:GetAttribute("Role"))]
			if color then
				p.Color = color
			end
			if p.Name == "Head" or p.Name == "Body" or p.Name == "Neck" then
				joints[p.Name] = p
			end
		end
	end
	local origin = (m.PrimaryPart :: BasePart).CFrame
	local extra = Instance.new("Model")
	extra.Name = "Reindeer"
	--- Teile aus fn an ein Gelenk hängen
	local function on(joint: string, fn: (Instance) -> ())
		local carrier = joints[joint] or m.PrimaryPart
		local group = Instance.new("Folder")
		fn(group)
		for _, p in group:GetChildren() do
			local part = p :: BasePart
			part.CFrame = origin * part.CFrame
			if animated ~= false then
				local w = Instance.new("Weld")
				w.Part0, w.Part1 = carrier, part
				w.C0 = carrier.CFrame:ToObjectSpace(part.CFrame)
				w.Parent = part
				part.Massless = true
				part.Anchored = false
			end
			part.Parent = extra
		end
	end
	on("Head", function(g)
		local horn = hex("#E8D3A8")
		for _, k in { -1, 1 } do
			local a, b, c, d = V(k * 0.14, 3.2, -3.3), V(k * 0.42, 3.75, -3.1), V(k * 0.6, 4.35, -3.15), V(k * 0.46, 4.85, -3.4)
			rod(g, a, b, 0.15, horn)
			rod(g, b, c, 0.13, horn)
			rod(g, c, d, 0.11, horn)
			rod(g, b, b + V(k * 0.12, 0.28, -0.5), 0.1, horn)
			rod(g, c, c + V(k * 0.42, 0.3, 0.05), 0.1, horn)
			rod(g, c, c + V(k * -0.05, 0.42, 0.35), 0.1, horn)
			if team then
				for i, spot in { b, c, d, c + V(k * 0.42, 0.3, 0.05) } do
					ball(g, CFrame.new(spot), 0.2, ChristmasModels.lights[(i + k) % 5 + 1], true)
				end
			end
		end
		ball(g, at(0, 3.06, -4.66), 0.36, hex("#FF2B2B"), true)
		if not team then
			-- Zaumzeug: Nasenriemen, Backenriemen und zwei Goldringe. Daran hängen die Zügel ("ReinL", "ReinR"; Client).
			box(g, at(0, 2.9, -4.0), V(0.37, 0.3, 0.12), C.dred)
			for _, k in { -1, 1 } do
				rod(g, V(k * 0.2, 2.84, -4.0), V(k * 0.31, 2.74, -3.3), 0.07, C.dred)
				local ring = ball(g, at(k * 0.32, 2.74, -3.84), 0.17, C.gold)
				local spot = Instance.new("Attachment")
				spot.Name = if k < 0 then "ReinL" else "ReinR"
				spot.Axis = Vector3.new(0, -1, 0)
				spot.Parent = ring
			end
		end
	end)
	on("Neck", function(g)
		box(g, at(0, 2.42, -2.72) * A(rad(38), 0, 0), V(0.66, 0.68, 0.22), C.red)
		for _, x in { -0.24, 0, 0.24 } do
			ball(g, at(x, 2.02, -2.92), 0.2, C.gold)
		end
	end)
	on("Body", function(g)
		box(g, at(0, 2.72, -0.75), V(0.98, 0.14, 1.5), C.red)
		for _, k in { -1, 1 } do
			box(g, at(k * 0.52, 2.35, -0.75), V(0.1, 0.8, 1.5), C.red)
			box(g, at(k * 0.53, 1.96, -0.75), V(0.12, 0.12, 1.54), C.gold)
		end
		box(g, at(0, 2.86, -0.02) * A(rad(-14), 0, 0), V(0.86, 0.34, 0.2), C.white)
	end)
	extra.Parent = m
	DinoBuilder.setScale(m, ChristmasModels.REINDEER_SCALE)
	return m
end
ChristmasModels.REINDEER_SCALE = 1.2
--- Laufen wie ein Rentier (22.12.2026, Wunsch des Nutzers): weite, weiche Sprünge statt schneller Trippelschritte.
--- Profil für Animations.attach(model, { profile = ... }); Bewegung: Animations/Locomotion "prance".
ChristmasModels.PRANCE = { prance = true, stepHz = 1.35, strideK = 9, minStepHz = 0.95, maxStepHz = 1.45, hopHeight = 0.36, prancePitch = 0.15, hindSwing = 0.6, hindKnee = 0.8 }
function ChristmasModels.prance(offset: number?): any
	local profile = table.clone(ChristmasModels.PRANCE) :: any
	profile.prancePhase = offset or 0
	return profile
end

--- Rentier-Raptor aus rund 40 Teilen, gleich gross wie reindeer(). Alles an Root gehängt, Beine und Schwanz an
--- eigenen Gelenken ("LegL", "LegR", "Tail"), die ChristmasModels.trot dreht.
function ChristmasModels.reindeerLite(): Model
	local m = new("ReindeerRaptorLite")
	m:SetAttribute("NoChristmasDecor", true)
	local root = m.PrimaryPart :: BasePart
	local coat, light, dark, cream, horn = hex("#8F5E36"), hex("#AD7A4A"), hex("#4C2E18"), hex("#F2E2C4"), hex("#E8D3A8")
	-- Rumpf, Hals, Kopf
	box(m, at(0, 2.55, -1.75) * A(rad(6), 0, 0), V(0.96, 1.06, 2.2), coat)
	box(m, at(0, 2.02, -1.8) * A(rad(6), 0, 0), V(0.7, 0.12, 2.0), cream)
	box(m, at(0, 3.0, -3.1) * A(rad(38), 0, 0), V(0.6, 0.66, 1.3), coat)
	box(m, at(0, 3.62, -4.05), V(0.58, 0.52, 0.95), coat)
	box(m, at(0, 3.55, -4.95), V(0.44, 0.32, 1.1), light)
	box(m, at(0, 3.22, -4.75) * A(rad(-10), 0, 0), V(0.34, 0.12, 1.3), cream)
	ball(m, at(0, 3.67, -5.59), 0.43, hex("#FF2B2B"), true)
	for _, k in { -1, 1 } do
		box(m, at(k * 0.3, 3.72, -4.2), V(0.06, 0.22, 0.24), hex("#FFC93C"))
		box(m, at(k * 0.32, 3.72, -4.24), V(0.06, 0.2, 0.09), C.black)
		-- Geweih mit Lichtern
		local a, b, c, d = V(k * 0.17, 3.84, -3.96), V(k * 0.5, 4.5, -3.72), V(k * 0.72, 5.22, -3.78), V(k * 0.55, 5.82, -4.08)
		rod(m, a, b, 0.18, horn)
		rod(m, b, c, 0.16, horn)
		rod(m, c, d, 0.13, horn)
		rod(m, c, c + V(k * 0.5, 0.36, 0.06), 0.12, horn)
		ball(m, CFrame.new(d), 0.24, ChristmasModels.lights[k + 2], true)
		ball(m, CFrame.new(c), 0.24, ChristmasModels.lights[k + 4], true)
		-- Arme
		box(m, at(k * 0.44, 2.2, -3.0) * A(rad(-30), 0, 0), V(0.2, 0.7, 0.3), coat)
		box(m, at(k * 0.46, 1.8, -3.3) * A(rad(35), 0, 0), V(0.14, 0.6, 0.2), dark)
		-- Decke
		box(m, at(k * 0.56, 2.7, -0.9), V(0.12, 0.96, 1.8), C.red)
		box(m, at(k * 0.57, 2.26, -0.9), V(0.14, 0.14, 1.85), C.gold)
	end
	box(m, at(0, 3.2, -0.9), V(1.14, 0.16, 1.8), C.red)
	box(m, at(0, 2.9, -3.26) * A(rad(38), 0, 0), V(0.78, 0.82, 0.26), C.red)
	ball(m, at(0, 2.42, -3.5), 0.28, C.gold)
	ChristmasModels.weld(m)
	-- bewegliche Gruppen: erstes Teil trägt die anderen
	local function group(name: string, pivot: Vector3, parts: { Part })
		local carrier = parts[1]
		for i, p in parts do
			local w = Instance.new("Weld")
			w.Name = if i == 1 then name else "Hold"
			w.Part0, w.Part1 = if i == 1 then root else carrier, p
			if i == 1 then
				w.C0 = CFrame.new(pivot)
				w.C1 = p.CFrame:ToObjectSpace(CFrame.new(pivot))
			else
				w.C0 = carrier.CFrame:ToObjectSpace(p.CFrame)
			end
			w.Parent = if i == 1 then root else p
		end
		for _, p in parts do
			p.Massless = true
			p.Anchored = false
		end
	end
	for _, k in { -1, 1 } do
		group(if k < 0 then "LegL" else "LegR", V(k * 0.42, 2.3, -1.2), {
			box(m, at(k * 0.42, 1.95, -1.3) * A(rad(18), 0, 0), V(0.46, 1.0, 0.8), coat),
			box(m, at(k * 0.42, 1.1, -1.05) * A(rad(-28), 0, 0), V(0.32, 1.0, 0.34), light),
			box(m, at(k * 0.42, 0.45, -1.05) * A(rad(20), 0, 0), V(0.26, 0.75, 0.26), dark),
			box(m, at(k * 0.42, 0.09, -1.3), V(0.42, 0.18, 0.75), dark),
		})
	end
	group("Tail", V(0, 2.65, -0.7), {
		box(m, at(0, 2.68, -0.1), V(0.6, 0.54, 1.3), coat),
		box(m, at(0, 2.78, 1.1) * A(rad(-5), 0, 0), V(0.38, 0.34, 1.3), light),
		box(m, at(0, 2.94, 2.7) * A(rad(-6), 0, 0), V(0.22, 0.2, 2.1), dark),
	})
	return m
end

--- Laufen: step zählt Schritte (2 Pi = beide Beine einmal), amount 0 = steht, 1 = Galopp. steer = Kurve (rad, + = links).
function ChristmasModels.trot(model: Model, step: number, amount: number, steer: number?)
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	-- 22.12.2026: Galopp wie ein Rentier, beide Beine fast zusammen (das rechte etwas später)
	for name, turn in { LegL = -math.sin(step) * 0.7, LegR = -math.sin(step - 0.55) * 0.7 } do
		local w = root:FindFirstChild(name) :: Weld?
		if w then
			w.C0 = CFrame.new(w.C0.Position) * A(turn * amount, 0, 0)
		end
	end
	local tail = root:FindFirstChild("Tail") :: Weld?
	if tail then
		tail.C0 = CFrame.new(tail.C0.Position) * A(-math.sin(step - 0.8) * 0.22 * amount, math.sin(step * 0.5) * 0.12 * (0.4 + amount) - (steer or 0) * 0.8, 0)
	end
end

--- Sprung zu trot: Höhe und Nicken des ganzen Modells (gleicher Schritt, gleiche Stärke).
function ChristmasModels.hop(step: number, amount: number): CFrame
	return CFrame.new(0, (0.5 - 0.5 * math.cos(step)) * 0.95 * amount, 0) * A(math.sin(step) * 0.13 * amount, 0, 0)
end

function ChristmasModels.present(size: number, color: Color3?, ribbon: Color3?): Model
	local model = new("Present")
	gift(model, CFrame.identity, size, color or C.red, ribbon or C.white)
	return model
end

function ChristmasModels.sleigh(opts: { low: boolean?, rider: boolean? }?): Model
	local low = opts ~= nil and opts.low == true
	local rider = opts ~= nil and opts.rider == true
	local m = new("SantaSleigh")
	-- Seitenteile: { z, Unterkante, Höhe }
	local side = { { -2.05, 1.25, 1.0 }, { -1.4, 1.0, 1.15 }, { -0.6, 0.95, 1.1 }, { 0.3, 1.0, 1.2 }, { 1.1, 1.05, 1.55 }, { 1.75, 1.1, 2.05 } }
	if low then
		for _, k in { -1, 1 } do
			box(m, at(k * 1.12, 0.16, -0.2), V(0.2, 0.2, 5.2), C.gold)
			box(m, at(k * 1.12, 0.9, -2.95), V(0.2, 1.4, 0.2), C.gold)
			box(m, at(k * 1.12, 0.6, 0), V(0.16, 0.9, 2.8), C.gold)
			box(m, at(k * 1.12, 1.55, -0.9), V(0.16, 1.1, 3.1), C.red)
			box(m, at(k * 1.12, 2.0, 1.35), V(0.16, 1.9, 1.5), C.red)
			box(m, at(k * 1.12, 2.2, -0.9), V(0.34, 0.24, 3.1), C.white)
			box(m, at(k * 1.12, 3.0, 1.35), V(0.34, 0.24, 1.5), C.white)
		end
		box(m, at(0, 0.95, -0.1), V(2.2, 0.22, 3.9), C.dred)
		box(m, at(0, 1.8, -2.5), V(2.3, 1.5, 0.24), C.red)
		box(m, at(0, 2.5, 2.15) * A(rad(8), 0, 0), V(2.35, 2.5, 0.2), C.red)
		box(m, at(0, 1.45, 0.35), V(2.05, 0.6, 0.85), C.cream)
		ball(m, at(-0.1, 2.35, 1.3), 1.9, C.sack)
		return m
	end
	-- Kufen
	local run = { { 2.5, 0.55 }, { 2.2, 0.2 }, { 1.2, 0.1 }, { -1.6, 0.1 }, { -2.5, 0.3 }, { -3.05, 0.8 }, { -3.1, 1.35 }, { -2.75, 1.62 }, { -2.45, 1.4 } }
	for _, k in { -1, 1 } do
		local x = k * 1.12
		for i = 1, #run - 1 do
			local a, b = V(x, run[i][2], run[i][1]), V(x, run[i + 1][2], run[i + 1][1])
			local dir = (b - a).Unit * 0.05
			rod(m, a - dir, b + dir, 0.2, C.gold)
		end
		for _, z in { -1.3, 0, 1.3 } do
			rod(m, V(x, 0.1, z), V(k * 0.98, 0.95, z + 0.1), 0.16, C.gold)
		end
		for _, z in { -1.3, 1.3 } do
			rod(m, V(x, 0.5, z), V(x, 0.5, z - 0.9 * math.sign(z)), 0.1, C.gold)
		end
		-- Wanne
		for i, s in side do
			local z, y, h = s[1], s[2], s[3]
			box(m, at(x, y + h / 2, z), V(0.16, h, 0.86), C.red)
			box(m, at(x, y + h + 0.06, z), V(0.3, 0.16, 0.88), C.gold)
			box(m, at(x, y + h + 0.17, z), V(0.35, 0.13, 0.8), C.white)
			if i > 1 and i < 6 then
				box(m, at(k * 1.215, y + h * 0.42, z) * A(rad(45), 0, 0), V(0.05, 0.34, 0.34), C.gold)
				box(m, at(k * 1.235, y + h * 0.42, z) * A(rad(45), 0, 0), V(0.05, 0.17, 0.17), hex("#28C06A"), true)
			end
			local light = ball(m, at(k * 1.31, y + h - 0.12 - 0.18 * ((i - 1) % 2), z), 0.18, ChristmasModels.lights[(i - 1) % 5 + 1], true)
			light.Name = "Light"
			local nxt = side[i + 1]
			if nxt then
				local a = V(k * 1.3, y + h - 0.12 - 0.18 * ((i - 1) % 2), z)
				local b = V(k * 1.3, nxt[2] + nxt[3] - 0.12 - 0.18 * (i % 2), nxt[1])
				rod(m, a, b, 0.05, hex("#1B4A2C"))
				local mid = ball(m, CFrame.new((a + b) / 2), 0.16, ChristmasModels.lights[(i + 1) % 5 + 1], true)
				mid.Name = "Light"
			end
		end
		box(m, at(k * 1.22, 1.15, -0.2), V(0.06, 0.1, 3.7), C.gold)
		-- Laternen vorne
		box(m, at(k * 1.2, 2.75, -2.05), V(0.1, 0.7, 0.1), C.gold)
		ball(m, at(k * 1.2, 3.2, -2.05), 0.34, hex("#FFD27A"), true)
		box(m, at(k * 1.2, 3.42, -2.05), V(0.4, 0.1, 0.4), C.gold)
		box(m, at(k * 1.2, 2.99, -2.05), V(0.4, 0.08, 0.4), C.gold)
	end
	box(m, at(0, 0.95, -0.1), V(2.2, 0.22, 3.9), C.dred)
	-- Bug mit Kranz und Schleife
	for i, f in { { 1.25, -2.4, -20 }, { 1.75, -2.62, -8 }, { 2.25, -2.6, 14 } } do
		box(m, at(0, f[1], f[2]) * A(rad(f[3]), 0, 0), V(2.25, 0.58, 0.2), if i % 2 == 1 then C.red else C.dred)
	end
	box(m, at(0, 2.58, -2.5), V(2.45, 0.18, 0.32), C.gold)
	for i = 0, 9 do
		local a = i / 10 * 2 * math.pi
		box(m, at(math.cos(a) * 0.42, 1.85 + math.sin(a) * 0.42, -2.82) * A(0, 0, a), V(0.24, 0.32, 0.2), if i % 2 == 0 then hex("#1F7A40") else hex("#2F9A55"))
		if i % 3 == 0 then
			ball(m, at(math.cos(a) * 0.42, 1.85 + math.sin(a) * 0.42, -2.95), 0.13, hex("#FF3B3B"))
		end
	end
	bow(m, at(0, 1.45, -2.98), 0.42, C.red)
	-- Rückwand
	box(m, at(0, 2.35, 2.12) * A(rad(8), 0, 0), V(2.35, 2.5, 0.2), C.red)
	box(m, at(0, 3.62, 2.32) * A(rad(8), 0, 0), V(2.5, 0.2, 0.36), C.gold)
	box(m, at(0, 3.76, 2.34) * A(rad(8), 0, 0), V(2.45, 0.14, 0.4), C.white)
	for _, a in { 0, 45 } do
		box(m, at(0, 2.5, 2.27) * A(rad(8), 0, 0) * A(0, 0, rad(a)), V(0.75, 0.75, 0.06), C.gold)
	end
	-- Bank, Sack, Geschenke
	box(m, at(0, 1.3, 0.35), V(2.05, 0.5, 0.8), C.brown)
	box(m, at(0, 1.62, 0.35), V(1.98, 0.24, 0.84), C.cream)
	ball(m, at(-0.1, 2.3, 1.4), 1.8, C.sack)
	box(m, at(-0.1, 3.2, 1.4), V(0.8, 0.14, 0.8), C.gold)
	box(m, at(-0.1, 3.42, 1.4) * A(0, rad(20), 0), V(0.95, 0.34, 0.95), hex("#8A5A33"))
	gift(m, at(0.76, 1.75, 1.05) * A(0, rad(12), 0), 0.6, hex("#2F8FE0"), C.white)
	gift(m, at(-0.84, 1.75, 1.0) * A(0, rad(-12), 0), 0.5, C.green, C.red)
	gift(m, at(0.1, 3.5, 1.4) * A(0, rad(35), rad(10)), 0.55, hex("#F2C230"), C.red)
	if not rider then
		gift(m, at(0.45, 1.06, -1.35) * A(0, rad(14), 0), 0.85, hex("#D64BD0"), C.white)
		gift(m, at(-0.5, 1.06, -1.2) * A(0, rad(-18), 0), 0.95, hex("#F2C230"), C.red)
	end
	-- Zuckerstange und Glöckchen
	for i = 0, 5 do
		box(m, at(0.93, 1.35 + i * 0.26, -1.75), V(0.16, 0.26, 0.16), if i % 2 == 0 then hex("#E01B2A") else C.white)
	end
	for i = 0, 4 do
		ball(m, at(-0.9 + i * 0.45, 1.0, -2.75), 0.22, C.gold)
	end
	return m
end

--- Schweissnähte von Hand anwenden: ausserhalb der Welt (ViewportFrame) bewegt Roblox geschweisste Teile nicht mit.
local function solve(model: Model)
	local welds: { [Instance]: { Weld } } = {}
	for _, w in model:GetDescendants() do
		if w:IsA("Weld") and w.Part0 and w.Part1 then
			local list = welds[w.Part0 :: any] or {}
			table.insert(list, w)
			welds[w.Part0 :: any] = list
		end
	end
	local function walk(part: BasePart, depth: number)
		for _, w in welds[part] or {} do
			local child = w.Part1 :: BasePart
			child.CFrame = part.CFrame * w.C0 * w.C1:Inverse()
			if depth < 8 then
				walk(child, depth + 1)
			end
		end
	end
	walk(model.PrimaryPart :: BasePart, 1)
end

--- Schlitten mit Gespann als stehendes Bild (Shop). team = Config/ChristmasRides ... team
function ChristmasModels.sleighTeam(team: { any }, fine: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "SleighTeam"
	ChristmasModels.sleigh().Parent = m
	local z = 0
	local from = { [-1] = V(-0.8, 2.6, -2.5), [1] = V(0.8, 2.6, -2.5) }
	for i, pair in team do
		z -= pair.forward
		for _, side in { -1, 1 } do
			local deer = if fine then ChristmasModels.reindeer(false, true) else ChristmasModels.reindeerLite()
			if fine then
				deer:PivotTo(at(side * pair.side, 0, z))
			else
				ChristmasModels.trot(deer, i * 1.9 + side, 0.8);
				(deer.PrimaryPart :: BasePart).CFrame = at(side * pair.side, 0, z)
				solve(deer)
			end
			deer.Parent = m
			local to = V(side * pair.side, 3, z - 2.6)
			rod(m, from[side], to, 0.09, C.gold)
			from[side] = to
		end
	end
	return m
end

--- Christbaum im Stil der Lobby: eckige Lagen in Dunkelgrün, dazwischen Schnee, bunte Kugeln, Stern.
function ChristmasModels.tree(height: number, low: boolean?): Model
	local m = new("ChristmasTree")
	local k = height / 24
	box(m, at(0, 1.6 * k, 0), V(2.2, 3.2, 2.2) * k, hex("#5E402C"))
	local layers = if low then 4 else 6
	local step = 17 / layers
	local n = 0
	for i = 0, layers - 1 do
		local w = (12.5 - i * (10.2 / (layers - 1))) * k
		local y = (3.6 + i * step) * k
		local green = if i % 2 == 0 then C.pine else C.pine2
		-- Kreuz aus zwei Platten = achteckiger Umriss mit nur 2 Teilen
		box(m, at(0, y, 0), V(w, step * 0.55 * k, w * 0.66), green)
		box(m, at(0, y, 0), V(w * 0.66, step * 0.55 * k + 0.02, w), green)
		local s = w * 0.86
		box(m, at(0, y + step * 0.48 * k, 0), V(s, step * 0.45 * k, s * 0.64), C.white)
		box(m, at(0, y + step * 0.48 * k, 0), V(s * 0.64, step * 0.45 * k + 0.02, s), C.white)
		if not low then
			local spots = if i < 3 then 6 else 4
			for q = 0, spots - 1 do
				n += 1
				local a = q / spots * 2 * math.pi + i * 0.6
				local dx, dz = math.cos(a), math.sin(a)
				-- Rand des Kreuzes in Richtung a
				local r1 = math.min(w / 2 / math.max(math.abs(dx), 1e-3), w * 0.33 / math.max(math.abs(dz), 1e-3))
				local r2 = math.min(w * 0.33 / math.max(math.abs(dx), 1e-3), w / 2 / math.max(math.abs(dz), 1e-3))
				local r = math.max(r1, r2)
				local bulb = box(m, at(dx * r, y - step * 0.22 * k, dz * r) * A(0, -a, 0), V(0.95, 0.95, 0.95) * k, ChristmasModels.lights[n % 5 + 1], n % 2 == 0)
				bulb.Name = if n % 2 == 0 then "Light" else "Bauble"
			end
		end
	end
	local top = (3.6 + 17 - step * 0.2) * k
	box(m, at(0, top + 0.6 * k, 0), V(1, 1.6, 1) * k, C.white)
	for _, a in { 0, 45 } do
		local star = box(m, at(0, top + 2.4 * k, 0) * A(0, 0, rad(a)), V(2.1, 2.1, 0.7) * k, hex("#FFD84A"), true)
		star.Name = "Star"
	end
	return m
end

function ChristmasModels.snowman(): Model
	local m = new("Snowman")
	ball(m, at(0, 1.35, 0), 3.1, C.white)
	ball(m, at(0, 3.35, 0), 2.3, C.white)
	ball(m, at(0, 4.95, 0), 1.7, C.white)
	for _, x in { -0.3, 0.3 } do
		ball(m, at(x, 5.2, -0.74), 0.22, C.black)
	end
	for _, y in { 3.0, 3.6 } do
		ball(m, at(0, y, -1.12), 0.24, C.black)
	end
	rod(m, V(0, 4.95, -0.7), V(0, 4.88, -1.5), 0.26, C.carrot)
	box(m, at(0, 4.25, 0), V(1.7, 0.34, 1.7), C.red)
	box(m, at(0.6, 3.75, -0.95) * A(rad(-14), 0, 0), V(0.42, 1.1, 0.18), C.red)
	box(m, at(0, 5.72, 0), V(1.9, 0.16, 1.9), C.black)
	box(m, at(0, 6.2, 0), V(1.25, 0.95, 1.25), C.black)
	box(m, at(0, 5.92, 0), V(1.3, 0.24, 1.3), C.red)
	rod(m, V(-1, 3.6, 0), V(-2.2, 4.5, -0.2), 0.16, C.brown)
	rod(m, V(1, 3.6, 0), V(2.2, 4.3, -0.3), 0.16, C.brown)
	return m
end

return ChristmasModels
