--!strict
--[[
	SkyWorldBuilder.SkyDecor – Himmel der Drachenwelt (16.12.2026).

	Baut je Set den Ordner Workspace.Drachenwelt/<Set>/Himmel mit fliegender Deko. Bauplan:
	Config/MapLook/SkyWorld.luau `sky.themes[<Set>].decor`.

	Upscale 19.12.2026: gemalter Himmel in Ebenen. Weiche Flächen (Horizont-Verlauf, Galaxie, Schein, Ringe,
	Polarlicht, Lichtstrahlen, Sterne) sind Frames mit UIGradient auf unsichtbaren Platten (`sheet`, SurfaceGui ohne
	Bilder): weich, scharf auf jede Entfernung, 1 Teil je Platte, nicht überstrahlt (kein Neon). Beams gehen hier
	NICHT: Studio blendet sie ab etwa 800 Studs aus. MaxDistance muss gesetzt sein, sonst zeichnet Roblox nichts.
	Von hinten nach vorn: Horizont, Galaxie, Gestirne, Wolkenbänke, Polarlicht, ferne Inseln, Wolkenmeer, Sterne.

	  Horizont        Ring aus Platten mit Farbverlauf, auf der Sonnenseite andere Farben
	  Wolken          Wolkenmeer (Voxel-Wolken) und Wolkenbänke am Horizont in mehreren Ebenen
	  Sterne          vierstrahlige Glanz-Sterne, in Gruppen auf langsamen Kreisbahnen
	  Funkeln         unsichtbarer Kasten mit ParticleEmitter (Roblox-Standard-Textur, kein Upload)
	  Gestirne        Sonne mit Strahlen, Mond mit Schattierung und Kratern, Ringplanet mit Streifen, Galaxie-Band, Nebel
	  FerneInseln     schwebende Inseln in der Ferne mit Tempel, Kristallen, Vulkan oder Eisspitzen
	  Sternschnuppen  Kopf und Schweif, fliegen im Client von selbst
	  Themen-Ordner   Laternen und Vögel (Tempel), Kristall-Ringe (Kristall), Glutbrocken (Feuer),
	                  Polarlicht und Eisberge (Eis)
	Alles Anchored, ohne Kollision und Abfrage, ohne Schatten. Keine Skripte, keine Prompts, keine Tags.

	Bewegung macht der Client (Controllers/SkyWorldSkyController). Er liest an Modellen die Attribute:
	  SkyAnim   "spin" | "orbit" | "bob" | "rise" | "streak" | "shimmer"
	  SkyPivot  CFrame, Bezugslage beim Bau
	  SkySpeed  Grad/s (spin, orbit, bob-Drehung), Studs/s (rise), Tempo (shimmer)
	  SkyCenter Vector3, Mitte der Kreisbahn (orbit)
	  SkyAmp, SkyPeriod, SkyPhase   Schweben (bob), Zyklus (streak)
	  SkyHeight Steighöhe (rise); SkyPhase = Höhe beim Bau
	  SkyMove   Vector3, Flugweg (streak); SkyShow = sichtbarer Anteil des Zyklus
	  SkyWave   je Teil, Phase des Schimmerns (shimmer)

	Studio-Vorschau des Themen-Lichts (nur Edit-Modus, schreibt Lighting und legt "SkyPreview*"-Objekte an; die alten
	Werte stehen als Attribute daneben und kommen mit preview() ohne Set zurück):
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).previewSky("Kristall")
	    require(game.ServerScriptService.Server.Services.SkyWorldBuilder).previewSky()
	Vor dem Speichern die Vorschau zurücknehmen.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SkyDecor = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

--- Farbe dunkler (k < 0) oder heller (k > 0).
local function tone(c: Color3, k: number): Color3
	return if k < 0 then c:Lerp(Color3.new(0, 0, 0), -k) else c:Lerp(WHITE, k)
end

local function cfgs(): (any, any)
	local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local SW = require(config:WaitForChild("MapLook"):WaitForChild("SkyWorld") :: ModuleScript) :: any
	local Map = require(config:WaitForChild("Map") :: ModuleScript) :: any
	return SW, Map
end

---------------------------------------------------------------------------
-- Grund-Helfer
---------------------------------------------------------------------------

local function P(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, o: any?): BasePart
	local opts = o or {}
	local p: BasePart
	if opts.wedge then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if opts.ball then
			q.Shape = Enum.PartType.Ball
		end
		p = q
	end
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = if opts.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = opts.t or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function ball(parent: Instance, name: string, pos: Vector3, d: number, color: Color3, o: any?): BasePart
	local opts = table.clone(o or {})
	opts.ball = true
	return P(parent, name, CF(pos), V3(d, d, d), color, opts)
end

--- Stab von p nach q, quadratischer Querschnitt w.
local function beam(parent: Instance, name: string, p: Vector3, q: Vector3, w: number, color: Color3, o: any?): BasePart?
	local d = q - p
	if d.Magnitude < 0.01 then
		return nil
	end
	return P(parent, name, CFrame.lookAt((p + q) / 2, q), V3(w, w, d.Magnitude), color, o)
end

local function group(parent: Instance, name: string, anim: string?, pivot: CFrame?, attrs: { [string]: any }?): Model
	local m = Instance.new("Model")
	m.Name = name
	if anim then
		m:SetAttribute("SkyAnim", anim)
		m:SetAttribute("SkyPivot", pivot or CFrame.identity)
		for k, v in attrs or {} do
			m:SetAttribute(k, v)
		end
	end
	m.Parent = parent
	return m
end

local function finish(m: Model, pivot: CFrame?)
	if pivot then
		m.WorldPivot = pivot
	end
end

local function pick(r: Random, list: { any }): any
	return list[r:NextInteger(1, #list)]
end

--- Welt-Lage aus lokalen Set-Koordinaten.
local function W(ctx: any, x: number, y: number, z: number): Vector3
	return ctx.origin + V3(x, y, z)
end

--- Ist (x, z) frei von Inseln? (hole: Arena-Innere zählt als frei)
local function isFree(ctx: any, x: number, z: number, hole: boolean?): boolean
	local sky = ctx.sky
	if hole then
		local h = sky.arenaHole
		if x > h[1] and x < h[2] and z > h[3] and z < h[4] then
			return true
		end
	end
	for _, b in sky.keepOut do
		if x > b[1] and x < b[2] and z > b[3] and z < b[4] then
			return false
		end
	end
	for _, s in ctx.th.satellites do
		local m = s.r + sky.satMargin
		if (x - s.x) ^ 2 + (z - s.z) ^ 2 < m * m then
			return false
		end
	end
	return true
end

--- n freie Punkte (Vector2 x, z) im Ring rMin..rMax um die Set-Mitte, mindestens `gap` auseinander.
local function nearPoints(ctx: any, n: number, rMin: number, rMax: number, gap: number?): { Vector2 }
	local r = ctx.rng
	local g = gap or 40
	local out: { Vector2 } = {}
	local tries = 0
	while #out < n and tries < n * 80 do
		tries += 1
		local a = r:NextNumber(0, TAU)
		local d = r:NextNumber(rMin, rMax)
		local x, z = ctx.cx + math.sin(a) * d, ctx.cz + math.cos(a) * d
		if isFree(ctx, x, z) then
			local ok = true
			for _, q in out do
				if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < g * g then
					ok = false
					break
				end
			end
			if ok then
				table.insert(out, Vector2.new(x, z))
			end
		end
	end
	return out
end

--- Kristall-Spitze: zwei Keile Rücken an Rücken, First zeigt entlang +Y von cf.
local function tip(parent: Instance, cf: CFrame, w: number, h: number, color: Color3, o: any?)
	local opts = table.clone(o or {})
	opts.wedge = true
	P(parent, "KristallSpitze", cf * CF(0, h / 2, -w / 4), V3(w, h, w / 2), color, opts)
	P(parent, "KristallSpitze", cf * ANG(0, math.pi, 0) * CF(0, h / 2, -w / 4), V3(w, h, w / 2), color, opts)
end

--- Kristall (Fuss bei cf): Körper, Spitze oben, bei `double` auch unten.
local function crystal(parent: Instance, cf: CFrame, w: number, h: number, color: Color3, o: any?, double: boolean?)
	local body = cf * ANG(0, math.pi / 4, 0)
	local light = if o and o.shade then tone(color, 0.14) else color
	local deep = if o and o.shade then tone(color, -0.35) else color
	P(parent, "Kristall", body * CF(0, h / 2, 0), V3(w, h, w), color, o)
	tip(parent, body * CF(0, h, 0), w, w * 0.9, light, o)
	if double then
		tip(parent, body * ANG(math.pi, 0, 0), w, w * 0.9, deep, o)
	end
end

---------------------------------------------------------------------------
-- Gemalte Platten (SurfaceGui ohne Bilder)
---------------------------------------------------------------------------

-- reicht für den eigenen Himmel (Horizont bis ~2900); der Himmel des Nachbar-Sets bleibt auch im Edit-Modus weg
local GUI_DISTANCE = 3000

--- Unsichtbare Platte, Vorderseite (-Z von cf) bemalt. `both`: auch die Rückseite. Rückgabe: Gui-Liste, Teil.
local function sheet(parent: Instance, name: string, cf: CFrame, w: number, h: number, cw: number, ch: number, both: boolean?): ({ SurfaceGui }, BasePart)
	local p = P(parent, name, cf, V3(w, h, 1), WHITE, { t = 1 })
	local list = {}
	for _, face in if both then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Bild"
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		g.CanvasSize = Vector2.new(cw, ch)
		g.LightInfluence = 0
		g.Brightness = 1
		g.MaxDistance = GUI_DISTANCE
		g.ClipsDescendants = true
		g.Active = false
		g.Parent = p
		table.insert(list, g)
	end
	return list, p
end

--- Fläche, Lage (Mitte) und Grösse als Anteil der Platte. o: round, rot, grad (ColorSequence), alpha (NumberSequence), gradRot.
local function paint(g: Instance, x: number, y: number, w: number, h: number, color: Color3, t: number, o: any?): Frame
	local opts = o or {}
	local f = Instance.new("Frame")
	f.Name = "Farbe"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = t
	f.BorderSizePixel = 0
	f.Rotation = opts.rot or 0
	if opts.round then
		local u = Instance.new("UICorner")
		u.CornerRadius = UDim.new(0.5, 0)
		u.Parent = f
	end
	if opts.grad or opts.alpha then
		local gr = Instance.new("UIGradient")
		gr.Rotation = opts.gradRot or 0
		if opts.grad then
			f.BackgroundColor3 = WHITE
			gr.Color = opts.grad
		end
		if opts.alpha then
			gr.Transparency = opts.alpha
		end
		gr.Parent = f
	end
	f.Parent = g
	return f
end

--- Weicher runder Schein aus n Kreisen, aussen `outer`, innen `inner`. w, h = Durchmesser (Anteil), a = Deckkraft je Kreis.
local function glow(g: Instance, x: number, y: number, w: number, h: number, inner: Color3, outer: Color3, n: number, a: number)
	for i = n, 1, -1 do
		local k = i / n
		paint(g, x, y, w * k, h * k, inner:Lerp(outer, k), 1 - a, { round = true })
	end
end

--- Kreis-Linie (UIStroke nach aussen). o: y = Mitte (Anteil), sy = Streckung in y (Platte nicht quadratisch), alpha, gradRot.
local function circleLine(g: Instance, d: number, px: number, color: Color3, t: number, o: any?)
	local opts = o or {}
	local f = paint(g, 0.5, opts.y or 0.5, d, d * (opts.sy or 1), color, 1, { round = true })
	local s = Instance.new("UIStroke")
	s.Thickness = px
	s.Color = color
	s.Transparency = t
	if opts.alpha then
		local gr = Instance.new("UIGradient")
		gr.Transparency = opts.alpha
		gr.Rotation = opts.gradRot or 0
		gr.Parent = s
	end
	s.Parent = f
end

local function lookToCenter(ctx: any, pos: Vector3): CFrame
	return CFrame.lookAt(pos, W(ctx, ctx.cx, 40, ctx.cz))
end

--- Farbe aus Stufen { { Lage 0..1, Farbe, Durchsicht } }.
local function stopAt(stops: { any }, k: number): (Color3, number)
	local prev = stops[1]
	for _, s in stops do
		if k <= s[1] then
			local d = s[1] - prev[1]
			local q = if d > 0 then (k - prev[1]) / d else 0
			return prev[2]:Lerp(s[2], q), prev[3] + (s[3] - prev[3]) * q
		end
		prev = s
	end
	return prev[2], prev[3]
end

--[[
	Horizont: Ring aus Platten mit senkrechtem Verlauf, stops = { Höhe lokal, Farbe, Durchsicht } von unten nach oben
	(erste und letzte Höhe = Unter- und Oberkante). `sunStops` (gleiche Höhen) Richtung `sunDir` (Grad, 0 = Süden,
	90 = Osten). stars = gemalte Sterne je Platte (der Verlauf verdeckt die echten).
	Damit nirgends Kanten oder Nähte zu sehen sind:
	- oben läuft der Verlauf auf Durchsicht 1 aus, unten schliesst die Scheibe "Tiefe" in der Farbe der Unterkante;
	- zwei Reihen übereinander (ein Teil ist höchstens 2048 hoch), bei SPLIT muss die Durchsicht 0 sein;
	- Nachbar-Platten überlappen um LAP Studs, im Überlapp hat jede die Wurzel der Durchsicht, zusammen genau der Verlauf;
	- Roblox zeichnet Platten nach Tiefe der Mitte entlang der Blickrichtung: der Ring muss viel weiter weg sein (r 2500)
	  als Mond, Sonne und Planet (um 1100), sonst verdeckt er am Bildrand Teile davon.
]]
local function horizon(ctx: any, parent: Instance, spec: any)
	local n, R = spec.n or 24, spec.r
	local yLow, yHigh = spec.stops[1][1], spec.stops[#spec.stops][1]
	local w = 2 * R * math.tan(math.pi / n)
	local K, LAP, SPLIT = 16, 14, 340
	local S = if spec.sunStops then 9 else 1 -- Farbspalten je Platte (nur zur Sonne hin ändert sich die Farbe)
	local full = w + LAP
	for row, range in { { yLow, SPLIT + 10 }, { SPLIT, yHigh } } do
		local y0, y1 = range[1], range[2]
		local h = y1 - y0
		for i = 1, n do
			-- Platte 1 genau im Süden: so steht im Edit-Modus keine Platte des Nachbar-Sets als Strich im Bild
			local a = (i - 1) / n * TAU
			local pos = W(ctx, ctx.cx + math.sin(a) * R, (y0 + y1) / 2, ctx.cz + math.cos(a) * R)
			local g = sheet(parent, "Horizont", CFrame.lookAt(pos, W(ctx, ctx.cx, (y0 + y1) / 2, ctx.cz)), full, h, 128, 512)[1]
			for q = 0, S + 1 do
				local edge = q == 0 or q == S + 1
				local cw = if edge then LAP else (w - LAP) / S
				local x = if q == 0 then LAP / 2 elseif edge then full - LAP / 2 else LAP + (q - 0.5) * cw
				local aa = a + math.atan((full / 2 - x) / R) -- links im Bild = grösserer Winkel
				local warm = 0
				if spec.sunStops then
					warm = math.max(0, math.cos(aa - rad(spec.sunDir))) ^ (spec.sunPower or 1.5)
				end
				local cols, alphas = {}, {}
				for j = 0, K do
					local y = y1 - j / K * h -- UI-Verlauf läuft von oben nach unten
					local c, t = stopAt(spec.stops, y)
					if warm > 0 then
						local c2, t2 = stopAt(spec.sunStops, y)
						c, t = c:Lerp(c2, warm), t + (t2 - t) * warm
					end
					table.insert(cols, ColorSequenceKeypoint.new(j / K, c))
					table.insert(alphas, NumberSequenceKeypoint.new(j / K, math.clamp(if edge then math.sqrt(math.max(t, 0)) else t, 0, 1)))
				end
				paint(g, x / full, 0.5, cw / full, 1, WHITE, 0, { grad = ColorSequence.new(cols), alpha = NumberSequence.new(alphas), gradRot = 90 })
			end
			if row == 2 then
				for _ = 1, spec.stars or 0 do
					local st = ctx.rng:NextNumber() ^ 3 * 7 + 4.5 -- Durchmesser in Studs
					paint(g, ctx.rng:NextNumber(0.03, 0.97), ctx.rng:NextNumber(0.02, 0.98), st / full, st / h, WHITE, ctx.rng:NextNumber(0.1, 0.55), { round = true })
				end
			end
		end
	end
	local c = W(ctx, ctx.cx, -450, ctx.cz)
	local g = sheet(parent, "Tiefe", CFrame.lookAt(c, c + Vector3.yAxis, Vector3.zAxis), 2048, 2048, 512, 512)[1]
	for i = 0, 5 do
		paint(g, 0.5, 0.5, 1 - i * 0.025, 1 - i * 0.025, spec.stops[1][2], 0.5, { round = true })
	end
end

--- 19.12.2026: Farb-Boden unter dem Set (Kacheln mit gemeinsamen Kreisen, unbeleuchtet), damit die Inseln in der Luft schweben.
local function depthFloor(ctx: any, parent: Instance, cfg: any, colors: { Color3 })
	local T, radii = cfg.tile, cfg.radii
	local tiles = {}
	for ix = -2, 2 do
		for iz = -2, 2 do
			table.insert(tiles, { ix, iz })
		end
	end
	for _, iz in { -6, -5, -4, -3, 3, 4, 5, 6 } do -- Nachbar-Welten liegen in Z-Richtung
		table.insert(tiles, { 0, iz })
	end
	for _, t in tiles do
		local dx, dz = t[1] * T, t[2] * T
		-- Nachbar-Kacheln überlappen und liegen abwechselnd 1 Stud höher: keine Ritzen, kein Flackern
		local lift = (t[1] + t[2]) % 2
		local S = T + 48
		local c = W(ctx, ctx.cx + dx, cfg.y + lift, ctx.cz + dz)
		local g, p = sheet(parent, "Tiefe", CFrame.lookAt(c, c + Vector3.yAxis, Vector3.zAxis), S, S, 512, 512)
		local gui = g[1]
		gui.MaxDistance = 20000
		local near = math.sqrt(math.max(0, math.abs(dx) - S / 2) ^ 2 + math.max(0, math.abs(dz) - S / 2) ^ 2)
		local far = math.sqrt((math.abs(dx) + S / 2) ^ 2 + (math.abs(dz) + S / 2) ^ 2)
		local o = p.CFrame:PointToObjectSpace(W(ctx, ctx.cx, cfg.y + lift, ctx.cz))
		local rings = {}
		for q = 1, #radii - 1 do
			for k = 1, 3 do
				local r = radii[q] + (radii[q + 1] - radii[q]) * k / 3
				if r > near then
					table.insert(rings, { r = r, color = colors[q]:Lerp(colors[q + 1], k / 3) })
					if r >= far then
						break -- deckt die ganze Kachel
					end
				end
			end
			if #rings > 0 and rings[#rings].r >= far then
				break
			end
		end
		if #rings == 0 or rings[#rings].r < far then
			paint(gui, 0.5, 0.5, 1, 1, colors[#colors], 0)
		end
		for q = #rings, 1, -1 do
			-- Vorderseite: rechts im Bild = -X des Teils
			local d = 2 * rings[q].r / S
			paint(gui, 0.5 - o.X / S, 0.5 - o.Y / S, d, d, rings[q].color, 0, { round = true })
		end
	end
end

---------------------------------------------------------------------------
-- Gemeinsame Teile
---------------------------------------------------------------------------

--[[
	Voxel-Wolken (17.12.2026, Wunsch Nutzer): Pixel-Stil wie die Voxel-Bäume (ServerStorage.MapModels.Trees).
	Eine Wolke = Würfelgitter (Kantenlänge s * CLOUD_PIXEL), Form aus 3–5 Ellipsoiden mit flachem Boden.
	Oberste Würfel weiss (einzelne leicht getönt), unterste Lage in der Themenfarbe getönt, dazwischen fast weiss.
	Gleichfarbige Würfel einer Lage werden zu Quadern zusammengefasst (Läufe in X, dann gleiche Läufe in Z):
	Treppenkanten (Pixel-Look) bleiben, Teile werden gespart. Undurchsichtig, sonst sieht man die inneren Kanten.
]]
local CLOUD_PIXEL = 0.32 -- Würfel = 30 % der Wolkengrösse s
local CLOUD_SCALE = 1.3 -- grösser als die alten Block-Wolken ...
local CLOUD_COUNT = 0.45 -- ... dafür weniger (Anteil von spec.count)
local CLOUD_WHITE = Color3.new(1, 1, 1)

local function cloudPuff(parent: Instance, pos: Vector3, s: number, r: Random, colors: { Color3 }, topColor: Color3?)
	s *= CLOUD_SCALE
	local v = s * CLOUD_PIXEL
	local base = CF(pos) * ANG(0, r:NextNumber(0, TAU), 0)
	local c1 = colors[1]
	local c2 = colors[2] or c1
	local c3 = colors[3] or c2
	-- mit topColor: Themen-Farben voll (oben topColor, Mitte c1, unten c2), sonst fast weiss
	local cTop = topColor or CLOUD_WHITE
	local cAcc = cTop:Lerp(c3, if topColor then 0.3 else 0.12)
	local cMid = if topColor then c1 else CLOUD_WHITE:Lerp(c1, 0.15)
	local cLow = if topColor then c2 else CLOUD_WHITE:Lerp(c2, 0.38)
	-- Form: flacher Grundkörper und 2–4 Buckel oben
	local lobes = { { Vector3.zero, Vector3.new(s * 1.35, s * 0.42, s * 0.8) } }
	local n = r:NextInteger(2, 4)
	for i = 1, n do
		local k = (i - (n + 1) / 2) / n
		local rad = s * r:NextNumber(0.42, 0.62)
		table.insert(lobes, {
			Vector3.new(k * s * 1.8 + r:NextNumber(-0.15, 0.15) * s, s * 0.22 + rad * 0.35, r:NextNumber(-0.25, 0.25) * s),
			Vector3.new(rad, rad * 0.85, rad),
		})
	end
	local function inside(p: Vector3): boolean
		for _, l in lobes do
			local d = p - l[1]
			if (d.X / l[2].X) ^ 2 + (d.Y / l[2].Y) ^ 2 + (d.Z / l[2].Z) ^ 2 <= 1 then
				return true
			end
		end
		return false
	end
	local nx, ny, nz = math.ceil(s * 2.4 / v), math.ceil(s * 1.3 / v), math.ceil(s * 1.6 / v)
	local yMin = -math.floor(s * 0.2 / v)
	local grid: { [number]: { [number]: { [number]: boolean } } } = {}
	local top: { [number]: number } = {}
	local low: { [number]: number } = {}
	for iy = yMin, ny do
		for iz = -nz, nz do
			for ix = -nx, nx do
				if inside(Vector3.new(ix * v, iy * v, iz * v)) then
					grid[iy] = grid[iy] or {}
					grid[iy][iz] = grid[iy][iz] or {}
					grid[iy][iz][ix] = true
					local key = ix * 1000 + iz
					if not top[key] or iy > top[key] then
						top[key] = iy
					end
					if not low[key] or iy < low[key] then
						low[key] = iy
					end
				end
			end
		end
	end
	local function colorAt(ix: number, iy: number, iz: number): Color3
		local key = ix * 1000 + iz
		if iy == top[key] then
			return if (ix * 3 + iz * 5) % 7 == 0 then cAcc else cTop
		elseif iy == low[key] then
			return cLow
		end
		return cMid
	end
	for iy, layer in grid do
		local zs = {}
		for iz in layer do
			table.insert(zs, iz)
		end
		table.sort(zs)
		local open: { [string]: any } = {}
		local rects = {}
		for _, iz in zs do
			local xs = {}
			for ix in layer[iz] do
				table.insert(xs, ix)
			end
			table.sort(xs)
			local nextOpen: { [string]: any } = {}
			local i = 1
			while i <= #xs do
				local x0 = xs[i]
				local c = colorAt(x0, iy, iz)
				local x1 = x0
				while i + 1 <= #xs and xs[i + 1] == x1 + 1 and colorAt(xs[i + 1], iy, iz) == c do
					i += 1
					x1 = xs[i]
				end
				local key = `{x0}:{x1}:{c:ToHex()}`
				local o = open[key]
				if o and o.z1 == iz - 1 then
					o.z1 = iz
					nextOpen[key] = o
				else
					local q = { x0 = x0, x1 = x1, z0 = iz, z1 = iz, c = c }
					table.insert(rects, q)
					nextOpen[key] = q
				end
				i += 1
			end
			open = nextOpen
		end
		for _, q in rects do
			P(parent, "Wolke", base * CF((q.x0 + q.x1) / 2 * v, iy * v, (q.z0 + q.z1) / 2 * v),
				V3((q.x1 - q.x0 + 1) * v, v, (q.z1 - q.z0 + 1) * v), q.c)
		end
	end
end

local function clouds(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	for i = 1, math.max(1, math.floor(spec.count * CLOUD_COUNT)) do
		local a = r:NextNumber(0, TAU)
		local d = math.sqrt(r:NextNumber(0.01, 1)) * 900
		-- unter den Inseln tief (Jet-Flammen, Fels-Zapfen), weiter draussen auch höher
		local y = if d < 480 then r:NextNumber(-265, -225) else r:NextNumber(-220, -90)
		local s = r:NextNumber(28, 55)
		local pos = W(ctx, ctx.cx + math.sin(a) * d, y, ctx.cz + math.cos(a) * d)
		cloudPuff(parent, pos, s, r, spec.colors, spec.top)
		if spec.glow and i % 3 == 0 then
			P(parent, "Glut", CF(pos - V3(0, s * 0.3, 0)), V3(s * 2.1, s * 0.25, s * 1.3), spec.glow, { neon = true, t = 0.55 })
		end
	end
end

--[[
	Wolkenbänke am Horizont: Treppen-Silhouetten aus Würfeln (cell), je Ebene ein Ring. Zwei Reihen hintereinander
	(vorn niedriger), jede Lage zu langen Quadern zusammengefasst: grosse Wolkentürme aus rund 10 Teilen.
	layer: count, r, y, cell, w (Würfel breit), h (Würfel hoch), colors { oben, Mitte, unten }, under (leuchtende Unterseite),
	sunColors + sunDir (Farben auf der Sonnenseite), arc = { von, bis } Grad (0 = Süden, 90 = Osten).
]]
local function cloudBanks(ctx: any, parent: Instance, layers: { any })
	local r = ctx.rng
	for li, L in layers do
		local from, to = rad(if L.arc then L.arc[1] else 0), rad(if L.arc then L.arc[2] else 360)
		for i = 1, L.count do
			local a = from + (i - 0.5 + r:NextNumber(-0.22, 0.22)) / L.count * (to - from) + li * 0.21
			local R = L.r * r:NextNumber(0.95, 1.05)
			local pos = W(ctx, ctx.cx + math.sin(a) * R, L.y + r:NextNumber(-0.6, 0.6) * L.cell, ctx.cz + math.cos(a) * R)
			local base = CFrame.lookAt(pos, W(ctx, ctx.cx, 0, ctx.cz) + V3(0, pos.Y - ctx.origin.Y, 0)) * ANG(0, r:NextNumber(-0.2, 0.2), 0)
			local warm = if L.sunColors then math.max(0, math.cos(a - rad(L.sunDir))) ^ 1.5 else 0
			local function col(k: number): Color3 -- 0 unten .. 1 oben
				local function mix(c: { Color3 }): Color3
					return if k > 0.5 then c[2]:Lerp(c[1], (k - 0.5) * 2) else c[3]:Lerp(c[2], k * 2)
				end
				local c = mix(L.colors)
				return if warm > 0 then c:Lerp(mix(L.sunColors), warm) else c
			end
			local nx = r:NextInteger(math.ceil(L.w * 0.75), L.w)
			local tops = {}
			local bumps = r:NextInteger(2, 3)
			for b = 1, bumps do
				tops[b] = { c = (b - 0.5 + r:NextNumber(-0.25, 0.25)) / bumps * nx, r = nx / bumps * r:NextNumber(0.5, 0.8), h = L.h * r:NextNumber(0.55, 1) }
			end
			for row = 0, 1 do
				local height = {}
				local maxH = 0
				for ix = 0, nx do
					local h = 1
					for _, t in tops do
						local q = (ix - t.c - row * 0.8) / t.r
						if math.abs(q) < 1 then
							h = math.max(h, t.h * math.sqrt(1 - q * q) * (if row == 1 then 0.5 else 1))
						end
					end
					-- Enden auslaufen lassen
					h = math.min(h, 1 + 1.4 * math.min(ix, nx - ix))
					height[ix] = math.floor(h + 0.5)
					maxH = math.max(maxH, height[ix])
				end
				for iy = 0, maxH - 1 do
					local x0 = nil
					for ix = 0, nx + 1 do
						local on = ix <= nx and height[ix] > iy
						if on and x0 == nil then
							x0 = ix
						elseif not on and x0 then
							local len = ix - x0
							P(parent, "Wolkenbank", base * CF(((x0 + ix - 1) / 2 - nx / 2) * L.cell, iy * L.cell * 0.8, -row * L.cell * 1.1),
								V3(len * L.cell, L.cell * 0.8, L.cell * 1.15), col((iy + 0.5) / math.max(L.h, 1)))
							x0 = nil
						end
					end
				end
			end
			if L.under then
				P(parent, "Glut", base * CF(0, -L.cell * 0.46, -L.cell * 0.4), V3(nx * L.cell * 0.82, L.cell * 0.12, L.cell * 1.6), L.under, { neon = true })
			end
		end
	end
end

--- Glanz-Stern: zwei feine Strahlen, die nach aussen verblassen, und ein kleiner Kern mit Schein. Eine Platte.
local function sparkle(ctx: any, parent: Instance, pos: Vector3, L: number, color: Color3, r: Random)
	local guis = sheet(parent, "Stern", lookToCenter(ctx, pos) * ANG(0, 0, r:NextNumber(-0.2, 0.2)), L * 2.6, L * 2.6, 96, 96)
	local g = guis[1]
	local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	glow(g, 0.5, 0.5, 0.5, 0.5, color, color, 5, 0.09)
	paint(g, 0.5, 0.5, 0.035, 1, color, 0, { alpha = fade, gradRot = 90 })
	paint(g, 0.5, 0.5, 0.72, 0.035, color, 0, { alpha = fade })
	paint(g, 0.5, 0.5, 0.11, 0.11, tone(color, 0.6), 0, { round = true })
end

--- Sterne in drei Gruppen, jede kreist langsam um die Set-Mitte (abwechselnd links und rechts herum).
local function sparkles(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	local center = W(ctx, ctx.cx, 0, ctx.cz)
	local groups = {}
	for g = 1, 3 do
		local speed = r:NextNumber(1.5, 3) * (if g % 2 == 0 then -1 else 1)
		groups[g] = group(parent, `Sterne{g}`, "orbit", CF(center), { SkyCenter = center, SkySpeed = speed })
	end
	for i = 1, spec.count do
		local a = r:NextNumber(0, TAU)
		local d = r:NextNumber(150, 700)
		local pos = W(ctx, ctx.cx + math.sin(a) * d, r:NextNumber(175, 400), ctx.cz + math.cos(a) * d)
		sparkle(ctx, groups[(i - 1) % 3 + 1], pos, r:NextNumber(spec.size[1], spec.size[2]), pick(r, spec.colors), r)
	end
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local function particles(ctx: any, parent: Instance, spec: any)
	-- spec.y = Höhen-Bereich: bleibt über Arena und Lobby (in die Kampf-Arena fliegt keine Himmel-Deko)
	local y0, y1 = spec.y[1], spec.y[2]
	local box = P(parent, "Funkeln", CF(W(ctx, ctx.cx, (y0 + y1) / 2, ctx.cz)), V3(1100, y1 - y0, 1100), WHITE, { t = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Funkeln"
	if spec.texture then
		e.Texture = spec.texture
	end
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = spec.rate
	e.Lifetime = NumberRange.new(spec.lifetime[1], spec.lifetime[2])
	e.Speed = NumberRange.new(0, if (spec.rise or 0) > 1 then 2 else 0.4)
	if spec.speed then
		e.Speed = NumberRange.new(spec.speed[1], spec.speed[2])
	end
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = V3(0, spec.rise or 0, 0)
	e.Size = NumberSequence.new({ kp(0, 0), kp(0.5, spec.size), kp(1, 0) })
	e.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 0.05), kp(0.8, 0.05), kp(1, 1) })
	e.Color = ColorSequence.new(spec.color, spec.color2 or spec.color)
	e.LightEmission = spec.emission or 1
	e.LightInfluence = 0
	e.Brightness = spec.brightness or 2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = box
end

--[[
	Gemalte Himmelskugel auf einer Platte (Mitte der Platte, Durchmesser D als Anteil): Grundfarbe, `inside` malt die
	Oberfläche, danach Schatten quer (shadeRot = Richtung zur dunklen Seite, 0 = rechts, 90 = unten), dunkler Rand und
	heller Saum auf der Lichtseite. Gemalt statt Kugel-Teile: Neon-Kugeln werden hier reinweiss oder vom Dunst grau.
]]
local function paintBall(g: Instance, D: number, px: number, spec: any, inside: (() -> ())?)
	local kn = NumberSequenceKeypoint.new
	local c = spec.colors
	paint(g, 0.5, 0.5, D, D, WHITE, 0, { round = true, grad = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c[1]), ColorSequenceKeypoint.new(0.45, c[1]:Lerp(c[2], 0.6)), ColorSequenceKeypoint.new(1, c[2]),
	}), gradRot = spec.shadeRot })
	if inside then
		inside()
	end
	local k = spec.shade or 0.85
	paint(g, 0.5, 0.5, D * 1.002, D * 1.002, c[3], 0, { round = true, gradRot = spec.shadeRot, alpha = NumberSequence.new({
		kn(0, 1), kn(0.42, 1), kn(0.62, 1 - k * 0.3), kn(0.8, 1 - k * 0.75), kn(1, 1 - k),
	}) })
	for i = 1, 6 do
		local w = D * 0.012 * i
		circleLine(g, D - w * 2, w * px, c[3], 0.88)
	end
	circleLine(g, D * 0.985, D * 0.0085 * px, spec.rim or tone(c[1], 0.4), 0.1, { gradRot = spec.shadeRot, alpha = NumberSequence.new({ kn(0, 0), kn(0.3, 0.4), kn(0.55, 1), kn(1, 1) }) })
end

--[[
	Mond: gemalte Kugel mit Meeren und Kratern, weicher Schein dahinter. Lagen u, v auf der Scheibe (-1..1, v nach oben).
	glow = { inner, outer, size, n, a }. corona = { ring, flare }: Sonnenfinsternis mit Feuerkranz. cracks = glühende Risse.
]]
local function moon(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	local pos = W(ctx, spec.pos[1], spec.pos[2], spec.pos[3])
	local m = group(parent, "Mond")
	local gl = spec.glow
	local px = 1024
	local W2 = spec.d * gl.size
	local D = 1 / gl.size
	local g = sheet(m, "Mond", lookToCenter(ctx, pos), W2, W2, px, px)[1]
	glow(g, 0.5, 0.5, 1, 1, gl.inner, gl.outer, gl.n or 20, gl.a or 0.04)
	if spec.corona then
		local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 1) })
		for i = 1, 16 do
			local rot, len, w = i / 16 * 180 + r:NextNumber(-5, 5), r:NextNumber(0.5, 0.95), r:NextNumber(0.008, 0.03)
			paint(g, 0.5, 0.5, len, w * 2, spec.corona.flare, 0.5, { rot = rot, alpha = fade })
			paint(g, 0.5, 0.5, len * 0.85, w * 0.8, spec.corona.flare, 0, { rot = rot, alpha = fade })
		end
		for i = 7, 1, -1 do
			paint(g, 0.5, 0.5, D * (1.03 + i * 0.03), D * (1.03 + i * 0.03), spec.corona.ring, 0.78, { round = true })
		end
		paint(g, 0.5, 0.5, D * 1.04, D * 1.04, tone(spec.corona.ring, 0.45), 0.05, { round = true })
	end
	paintBall(g, D, px, spec, function()
		for _, q in spec.seas or {} do
			for i = 1, 3 do
				local d = D * q[3] * (1.15 - i * 0.12)
				paint(g, 0.5 + q[1] * D / 2, 0.5 - q[2] * D / 2, d, d * (q[4] or 0.85), spec.sea, 0.72, { round = true, rot = q[1] * 60 })
			end
		end
		for _, q in spec.craters or {} do
			local x, y, d = 0.5 + q[1] * D / 2, 0.5 - q[2] * D / 2, D * q[3]
			-- zum Rand hin schmaler (Kugel-Perspektive)
			local far = math.sqrt(q[1] * q[1] + q[2] * q[2])
			local squash = math.sqrt(math.max(0.2, 1 - far * far))
			local rot = math.deg(math.atan2(-q[2], q[1]))
			local lx, ly = math.cos(rad(spec.shadeRot)) * d * 0.07, math.sin(rad(spec.shadeRot)) * d * 0.07
			paint(g, x + lx, y + ly, d * 1.22 * squash, d * 1.22, spec.craterRim, 0.25, { round = true, rot = rot })
			paint(g, x, y, d * squash, d, spec.crater, 0.1, { round = true, rot = rot })
			paint(g, x + lx * 1.6, y + ly * 1.6, d * 0.74 * squash, d * 0.74, spec.craterFloor, 0.15, { round = true, rot = rot })
		end
	end)
	if spec.cracks then
		for _ = 1, 5 do
			local x, y, a = r:NextNumber(-0.45, 0.45), r:NextNumber(-0.45, 0.45), r:NextNumber(0, TAU)
			for k = 1, 5 do
				local len = r:NextNumber(0.12, 0.2)
				local nx, ny = x + math.cos(a) * len, y + math.sin(a) * len
				if nx * nx + ny * ny < 0.78 then
					local mx, my = 0.5 + (x + nx) / 2 * D / 2, 0.5 + (y + ny) / 2 * D / 2
					local L = len * D / 2 * 1.08
					paint(g, mx, my, L, D * 0.03, spec.cracks, 0.72, { rot = math.deg(a), round = true })
					paint(g, mx, my, L, D * (0.013 - k * 0.0012), tone(spec.cracks, 0.2), 0.05, { rot = math.deg(a) })
					x, y = nx, ny
				end
				a += r:NextNumber(-1, 1)
			end
		end
	end
	finish(m, CF(pos))
end

--- Gemalte Abendsonne: Scheibe, Schein und Strahlenkranz auf einer Platte. Liegt in Richtung der echten Sonne.
local function sun(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	local pos = W(ctx, spec.pos[1], spec.pos[2], spec.pos[3])
	local m = group(parent, "Sonne")
	local g = sheet(m, "Sonne", lookToCenter(ctx, pos), spec.size, spec.size, 1024, 1024)[1]
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(0.7, 0.86), NumberSequenceKeypoint.new(1, 1),
	})
	for i = 1, spec.rays do
		local rot = i / spec.rays * 180 + r:NextNumber(-4, 4)
		local len, w = r:NextNumber(0.7, 1), r:NextNumber(0.012, 0.03)
		paint(g, 0.5, 0.5, len, w * 2.2, spec.ray, 0.35, { rot = rot, alpha = fade })
		paint(g, 0.5, 0.5, len * 0.9, w, spec.ray, 0, { rot = rot, alpha = fade })
	end
	glow(g, 0.5, 0.5, 0.75, 0.75, spec.inner, spec.outer, 18, 0.055)
	local d = spec.d / spec.size
	paint(g, 0.5, 0.5, d * 1.16, d * 1.16, spec.inner, 0.55, { round = true })
	paint(g, 0.5, 0.5, d, d, spec.disc, 0, { round = true, grad = ColorSequence.new(tone(spec.disc, 0.35), spec.inner), gradRot = 90 })
	finish(m, CF(pos))
end

--- Schräge Lichtbahnen aus den Wolken: Platten mit je 5 schmalen Verläufen.
local function shafts(ctx: any, parent: Instance, list: { any })
	local r = ctx.rng
	for _, q in list do
		local a = rad(q.dir)
		local pos = W(ctx, ctx.cx + math.sin(a) * q.r, q.y, ctx.cz + math.cos(a) * q.r)
		local g = sheet(parent, "Lichtbahn", CFrame.lookAt(pos, W(ctx, ctx.cx, q.y, ctx.cz)) * ANG(0, 0, rad(q.lean)), q.w, q.h, 256, 256)[1]
		for i = 1, 5 do
			local a0 = r:NextNumber(0.74, 0.86)
			local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.18, a0), NumberSequenceKeypoint.new(1, 1) })
			local w = r:NextNumber(0.07, 0.2)
			paint(g, (i - 0.5) / 5, 0.5, w, r:NextNumber(0.8, 1), q.color, 0, { alpha = fade, gradRot = 90 })
			paint(g, (i - 0.5) / 5, 0.5, w * 0.5, r:NextNumber(0.7, 0.95), q.color, 0, { alpha = fade, gradRot = 90 })
		end
	end
end

--[[
	Ringplanet: gemalte Kugel mit Wolkenstreifen (bands = { Höhe -1..1 von unten nach oben, Farbe }, weich gemischt),
	Wirbel-Flecken, Schatten. Ringsystem auf zwei Platten: hintere Hälfte hinter, vordere vor dem Planeten.
	rings = { Durchmesser / d, Breite / d, Farbe, Durchsicht }. moonlet = kleiner Mond auf einer Kreisbahn (orbit).
]]
local function planet(ctx: any, parent: Instance, spec: any)
	local pos = W(ctx, spec.pos[1], spec.pos[2], spec.pos[3])
	local d = spec.d
	local face = lookToCenter(ctx, pos)
	local px = 1024
	local gl = spec.glow
	local halo = sheet(parent, "Schein", face * CF(0, 0, d * 0.1), d * gl.size, d * gl.size, 512, 512)[1]
	glow(halo, 0.5, 0.5, 1, 1, gl.inner, gl.outer, 20, gl.a)
	local body = group(parent, "Planet")
	local D = 0.96
	local g = sheet(body, "Planet", face * ANG(0, 0, rad(spec.roll)), d / D, d / D, px, px)[1]
	paintBall(g, D, px, spec, function()
		local S = 96
		for i = 1, S do
			local v = (i - 0.5) / S * 2 - 1 -- -1 oben .. 1 unten
			local y = -v
			local prev, col = spec.bands[1], spec.bands[#spec.bands][2]
			for _, b in spec.bands do
				if y <= b[1] then
					local span = b[1] - prev[1]
					local q = if span > 0 then (y - prev[1]) / span else 1
					col = prev[2]:Lerp(b[2], math.clamp((q - 0.5) * 3.5 + 0.5, 0, 1))
					break
				end
				prev = b
			end
			local half = math.sqrt(math.max(0, 1 - v * v))
			paint(g, 0.5, 0.5 + v * D / 2, half * D * 0.985, D / S * 1.15, col, 0)
		end
		for _, q in spec.storms do
			paint(g, 0.5 + q[1] * D / 2, 0.5 - q[2] * D / 2, D * q[3] * 1.35, D * q[3] * 0.6, spec.stormRim, 0.6, { round = true })
			paint(g, 0.5 + q[1] * D / 2, 0.5 - q[2] * D / 2, D * q[3], D * q[3] * 0.42, spec.storm, 0.6, { round = true })
			paint(g, 0.5 + q[1] * D / 2, 0.5 - q[2] * D / 2, D * q[3] * 0.6, D * q[3] * 0.22, spec.stormRim, 0.5, { round = true })
		end
	end)
	finish(body, CF(pos))
	-- Ringe
	local rings = group(parent, "Ringe")
	local size = d * spec.ringSize
	local axis = face * ANG(0, 0, rad(spec.roll)) * ANG(rad(spec.tilt), 0, 0)
	for _, dir in { 1, -1 } do
		local out = axis.LookVector * dir
		local right = axis.RightVector
		local cf = CFrame.fromMatrix(pos + out * size / 4, right, out, right:Cross(out))
		for _, rg in sheet(rings, if dir == 1 then "RingVorn" else "RingHinten", cf, size, size / 2, 1024, 512, true) do
			for _, q in spec.rings do
				circleLine(rg, q[1] / spec.ringSize, q[2] / spec.ringSize * 1024, if dir == 1 then q[3] else tone(q[3], -0.12), q[4], { y = 1, sy = 2 })
			end
		end
	end
	finish(rings, CF(pos))
	if spec.moonlet then
		local q = spec.moonlet
		local p = pos + V3(d * q.r, d * 0.12, 0)
		local mm = group(parent, "Planetenmond", "orbit", CF(p), { SkyCenter = pos, SkySpeed = 7 })
		ball(mm, "Planetenmond", p, d * 0.13, q.color, { neon = true })
		finish(mm, CF(p))
	end
end

--[[
	Galaxie-Band: überlappende Platten entlang eines Grosskreises über das Set. Jede Platte trägt weiche Schein-Wolken,
	die ganz auf ihr Platz haben (aussen Grundton, innen heller Kern, dunkle Staubwolken): keine Nähte, keine Kanten.
	Dazu gemalte Sterne, dichter in der Mitte.
]]
local function galaxy(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	local c = W(ctx, ctx.cx, 0, ctx.cz)
	local a = rad(spec.dir)
	local u = V3(math.sin(a), 0, math.cos(a))
	local side = V3(math.cos(a), 0, -math.sin(a))
	local v = (Vector3.yAxis * math.cos(rad(spec.tilt)) + side * math.sin(rad(spec.tilt))).Unit
	local n, R = spec.n, spec.r
	local t0, t1 = rad(spec.from), rad(spec.to)
	local len, wid = spec.length, spec.width
	local px = 800
	local py = math.floor(px * wid / len)
	for i = 1, n do
		local f = (i - 0.5) / n -- 0..1 entlang des Bandes
		local t = t0 + f * (t1 - t0)
		local rr = R - (i % 2) * 25 -- abwechselnd, damit die Reihenfolge beim Zeichnen fest bleibt
		local dir = u * math.cos(t) + v * math.sin(t)
		local tan = v * math.cos(t) - u * math.sin(t)
		local cf = CFrame.fromMatrix(c + dir * rr, tan, (dir:Cross(tan)).Unit, dir) -- Vorderseite (-Z) zur Mitte
		local g = sheet(parent, "Galaxie", cf, len, wid, px, py)[1]
		local k = math.clamp(math.min(f, 1 - f) / 0.25, 0.25, 1) -- Enden schwächer
		local cA, cB = spec.colors[1]:Lerp(spec.colors[2], f), spec.colors[3]:Lerp(spec.colors[4], math.clamp(f * 1.4 - 0.2, 0, 1))
		local bulge = 0.7 + 0.5 * math.exp(-((f - 0.42) / 0.16) ^ 2) -- heller Kern der Galaxie
		glow(g, 0.5, 0.5, 1, 1, cA, spec.colors[1], 18, 0.034 * k)
		for j = 1, 3 do
			local x, y = 0.24 + j * 0.13 + r:NextNumber(-0.04, 0.04), 0.5 + r:NextNumber(-0.09, 0.09)
			glow(g, x, y, r:NextNumber(0.36, 0.5), r:NextNumber(0.26, 0.42) * bulge, cB, cA, 14, 0.04 * k * bulge)
		end
		glow(g, 0.5, 0.5 + r:NextNumber(-0.03, 0.03), 0.74, 0.15 * bulge, tone(cB, 0.4), cB, 12, 0.05 * k * bulge)
		for j = 1, 3 do
			glow(g, 0.2 + j * 0.15 + r:NextNumber(-0.05, 0.05), 0.53 + r:NextNumber(-0.05, 0.07), r:NextNumber(0.2, 0.34), r:NextNumber(0.05, 0.1), spec.dust, spec.dust, 8, 0.07 * k)
		end
		for _ = 1, spec.stars do
			local q = (r:NextNumber(-1, 1) + r:NextNumber(-1, 1) + r:NextNumber(-1, 1)) / 3
			local ps = r:NextNumber() ^ 2.5 * 4 + 2
			paint(g, r:NextNumber(0.08, 0.92), 0.5 + q * 0.5, ps / px, ps / py, pick(r, spec.starColors), r:NextNumber(0, 0.35), { round = true })
		end
	end
end

--- Nebel: überlagerte weiche Scheine auf einer Platte je Nebel, dazu ein paar Sterne.
local function nebulae(ctx: any, parent: Instance, list: { any })
	local r = ctx.rng
	for i, n in list do
		local pos = W(ctx, n.pos[1], n.pos[2], n.pos[3])
		local g = sheet(parent, `Nebel{i}`, lookToCenter(ctx, pos) * ANG(0, 0, r:NextNumber(-0.5, 0.5) * (n.flat or 1)), n.d * 2.6, n.d * 1.7 * (n.flat or 1), 640, 418)[1]
		for k = 1, 7 do
			local x, y = 0.5 + (k - 4) * 0.08, 0.5 + r:NextNumber(-0.12, 0.12)
			local w = r:NextNumber(0.24, 0.4)
			local c = n.colors[(k - 1) % #n.colors + 1]
			glow(g, x, y, w, w * r:NextNumber(0.9, 1.4), c, c, 14, n.a or 0.024)
		end
		for _ = 1, n.stars or 14 do
			local px = r:NextNumber(2, 4.5)
			paint(g, r:NextNumber(0.2, 0.8), r:NextNumber(0.2, 0.8), px / 640, px / 418, WHITE, r:NextNumber(0.1, 0.4), { round = true })
		end
	end
end

--- Sternschnuppe oder Meteor: Kopf vorne, Schweif dahinter; der Client lässt sie entlang SkyMove fliegen.
local function streak(parent: Instance, start: Vector3, dir: Vector3, L: number, color: Color3, meteor: boolean, r: Random)
	local travel = r:NextNumber(380, 520)
	local m = group(parent, if meteor then "Meteor" else "Sternschnuppe", "streak", CF(start), {
		SkyMove = dir * travel,
		SkyPeriod = r:NextNumber(9, 16),
		SkyPhase = r:NextNumber(0, 16),
		SkyShow = 0.45,
	})
	local look = CFrame.lookAt(start, start + dir)
	local hd = L * 0.11
	if meteor then
		P(m, "Brocken", look * ANG(0.4, 0.7, 0.2), V3(hd * 1.3, hd * 1.1, hd * 1.2), Color3.fromRGB(60, 40, 36))
		P(m, "Kopf", look, V3(hd, hd, hd), Color3.fromRGB(255, 236, 180), { neon = true, t = 0.2 })
	else
		ball(m, "Kopf", start, hd, WHITE, { neon = true })
	end
	local seg = L / 5
	for i = 1, 5 do
		local th = hd * (1 - (i - 1) * 0.16) * 0.8
		P(m, "Schweif", look * CF(0, 0, (i - 0.5) * seg + hd * 0.3), V3(th, th, seg * 1.02), color, { neon = true, t = 0.1 + i * 0.14 })
	end
	finish(m, CF(start))
end

local function streaks(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	for i = 1, spec.count do
		local a = (i / spec.count) * TAU + r:NextNumber(-0.4, 0.4)
		local d = r:NextNumber(600, 880)
		local start = W(ctx, ctx.cx + math.sin(a) * d, r:NextNumber(380, 560), ctx.cz + math.cos(a) * d)
		local b = a + math.pi / 2 + r:NextNumber(-0.5, 0.5)
		local dir = V3(math.sin(b), -r:NextNumber(0.3, 0.55), math.cos(b)).Unit
		streak(parent, start, dir, if spec.meteor then r:NextNumber(50, 75) else r:NextNumber(40, 60), spec.color, spec.meteor == true, r)
	end
end

---------------------------------------------------------------------------
-- Ferne Inseln
---------------------------------------------------------------------------

local TOP: { [string]: (any, Model, CFrame, number, any, any) -> () } = {}

function TOP.temple(ctx: any, m: Model, base: CFrame, R: number, spec: any, th: any)
	local stone = th.stone
	P(m, "Stufe", base * CF(0, R * 0.05, 0), V3(R * 0.9, R * 0.1, R * 0.75), stone)
	P(m, "Stufe", base * CF(0, R * 0.15, 0), V3(R * 0.74, R * 0.1, R * 0.6), th.concrete)
	local ch = R * 0.42
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			P(m, "Saeule", base * CF(sx * R * 0.3, R * 0.2 + ch / 2, sz * R * 0.23), V3(R * 0.08, ch, R * 0.08), th.plaza)
		end
	end
	local yr = R * 0.2 + ch
	P(m, "Dach", base * CF(0, yr + R * 0.03, 0), V3(R * 0.8, R * 0.06, R * 0.62), th.gold)
	local gh, gz = R * 0.2, R * 0.31
	P(m, "Giebel", base * CF(0, yr + R * 0.06 + gh / 2, -gz / 2), V3(R * 0.8, gh, gz), th.banner, { wedge = true })
	P(m, "Giebel", base * CF(0, yr + R * 0.06 + gh / 2, gz / 2) * ANG(0, math.pi, 0), V3(R * 0.8, gh, gz), th.banner, { wedge = true })
	local wl = R * 2.2
	P(m, "Wasserfall", base * CF(R * 0.55, -wl / 2 + R * 0.02, R * 0.8 + 1), V3(R * 0.35, wl, 2), th.water, { neon = true, t = 0.35 })
	P(m, "Gischt", base * CF(R * 0.55, -wl, R * 0.8 + 1), V3(R * 0.6, R * 0.25, R * 0.4), WHITE, { t = 0.3 })
end

function TOP.crystals(ctx: any, m: Model, base: CFrame, R: number, spec: any, th: any)
	local r = ctx.rng
	local cols = spec.crystals or { th.crystal, th.crystal2, th.banner }
	for i = 1, 3 do
		local h = R * r:NextNumber(0.5, 1)
		local w = R * r:NextNumber(0.14, 0.22)
		local cf = base * CF(r:NextNumber(-0.45, 0.45) * R, 0, r:NextNumber(-0.35, 0.35) * R)
		crystal(m, cf * ANG(r:NextNumber(-0.3, 0.3), r:NextNumber(0, TAU), r:NextNumber(-0.3, 0.3)), w, h, cols[i], { shade = true })
	end
end

function TOP.volcano(ctx: any, m: Model, base: CFrame, R: number, spec: any, th: any)
	local y = 0
	for i, s in { { 1.2, 0.3 }, { 0.85, 0.3 }, { 0.55, 0.3 } } do
		local h = R * s[2]
		P(m, "Kegel", base * CF(0, y + h / 2, 0) * ANG(0, i * 0.4, 0), V3(R * s[1], h, R * s[1] * 0.9), if i == 2 then spec.rock2 else spec.rock)
		y += h
	end
	P(m, "Lava", base * CF(0, y + 0.3, 0) * ANG(0, 1.2, 0), V3(R * 0.36, 1.2, R * 0.32), th.lava, { neon = true })
	for k = 1, 2 do
		local a = k * 2.4
		local top = (base * CF(math.cos(a) * R * 0.16, y, math.sin(a) * R * 0.16)).Position
		local bot = (base * CF(math.cos(a) * R * 0.62, 0.5, math.sin(a) * R * 0.5)).Position
		beam(m, "Lavabach", top, bot, R * 0.07, th.lava, { neon = true })
	end
	-- Rauchsäule: wird nach oben breiter, heller und zieht zur Seite
	for k = 1, 5 do
		local g = k / 5
		P(m, "Rauch", base * CF(R * 0.16 * k * g, y + R * (0.12 + 0.27 * k), R * 0.05 * k) * ANG(0, k * 0.5, 0), V3(R * (0.34 + 0.16 * k), R * 0.3, R * (0.3 + 0.14 * k)),
			spec.smoke[1]:Lerp(spec.smoke[2], g))
	end
end

function TOP.ice(ctx: any, m: Model, base: CFrame, R: number, spec: any, th: any)
	local r = ctx.rng
	local cols = { th.crystal, th.crystal2, WHITE }
	for i = 1, 3 do
		local h = R * r:NextNumber(0.6, 1.25)
		local w = R * r:NextNumber(0.18, 0.3)
		local cf = base * CF(r:NextNumber(-0.45, 0.45) * R, 0, r:NextNumber(-0.35, 0.35) * R)
		crystal(m, cf * ANG(r:NextNumber(-0.2, 0.2), r:NextNumber(0, TAU), r:NextNumber(-0.2, 0.2)), w, h, cols[i], { t = 0.05 })
	end
end

local function farIslands(ctx: any, parent: Instance, spec: any, th: any)
	local r = ctx.rng
	local topper = TOP[spec.kind]
	for i = 1, spec.count do
		local a = (i / spec.count) * TAU + r:NextNumber(-0.35, 0.35)
		local d = r:NextNumber(640, 900)
		local R = r:NextNumber(45, 85)
		local pos = W(ctx, ctx.cx + math.sin(a) * d, r:NextNumber(-40, 220), ctx.cz + math.cos(a) * d)
		local m = group(parent, `Insel{i}`, "bob", CF(pos), {
			SkyAmp = r:NextNumber(5, 10),
			SkyPeriod = r:NextNumber(10, 16),
			SkyPhase = r:NextNumber(0, 16),
			SkySpeed = 0,
		})
		local base = CF(pos) * ANG(0, r:NextNumber(0, TAU), 0)
		P(m, "Wiese", base * CF(0, -R * 0.06, 0), V3(2 * R, R * 0.12, 1.6 * R), spec.top)
		local y = -R * 0.12
		for k, L in { { 0.95, 0.3, 0.86 }, { 0.72, 0.32, 0.64 }, { 0.48, 0.34, 0.42 }, { 0.24, 0.4, 0.22 } } do
			local h = R * L[2]
			P(m, "Fels", base * CF(0, y - h / 2, 0) * ANG(0, r:NextNumber(-0.25, 0.25), 0), V3(2 * R * L[1], h, 1.6 * R * L[3]), if k % 2 == 0 then spec.rock2 else spec.rock)
			y -= h * 0.92
		end
		if topper then
			topper(ctx, m, base, R, spec, th)
		end
		finish(m, CF(pos))
	end
end

---------------------------------------------------------------------------
-- Themen-Teile
---------------------------------------------------------------------------

--- Himmelslaternen: steigen auf (rise), unten ein- und oben ausgeblendet. Nur ausserhalb von Arena und Lobby (keepOut).
local function lanterns(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	local pts = nearPoints(ctx, spec.count, 140, 640, 34)
	for _, p in pts do
		local H = r:NextNumber(280, 440)
		local y0 = r:NextNumber(-180, -60)
		local phase = r:NextNumber(0, H)
		local pos = W(ctx, p.X, y0 + phase, p.Y)
		local cf = CF(pos) * ANG(0, r:NextNumber(0, TAU), 0)
		local m = group(parent, "Laterne", "rise", cf, { SkyHeight = H, SkySpeed = r:NextNumber(3.5, 6.5), SkyPhase = phase })
		local s = r:NextNumber(4, 6.5)
		P(m, "Licht", cf, V3(s, s * 1.35, s), if r:NextNumber() < 0.5 then spec.body else spec.body2, { neon = true, t = 0.05 })
		P(m, "Deckel", cf * CF(0, s * 0.74, 0), V3(s * 1.15, s * 0.16, s * 1.15), spec.cap)
		finish(m, cf)
	end
end

--- Vogelschwärme in V-Form auf einer Kreisbahn um das Set.
local function birds(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	for k = 1, spec.flocks do
		local a = (k / spec.flocks) * TAU + r:NextNumber(-0.3, 0.3)
		local R = r:NextNumber(440, 540)
		local y = r:NextNumber(160, 240)
		local center = W(ctx, ctx.cx, y, ctx.cz)
		local p0 = W(ctx, ctx.cx + math.cos(a) * R, y, ctx.cz + math.sin(a) * R)
		local rel = p0 - center
		local sign = if k % 2 == 0 then 1 else -1
		local fwd = V3(rel.Z, 0, -rel.X).Unit * sign
		local m = group(parent, `Schwarm{k}`, "orbit", CF(p0), { SkyCenter = center, SkySpeed = r:NextNumber(3.5, 5) * sign })
		local head = CFrame.lookAt(p0, p0 + fwd)
		for b = 0, 4 do
			local side = if b == 0 then 0 else (if b % 2 == 1 then 1 else -1) * math.ceil(b / 2)
			local look = head * CF(side * 16, r:NextNumber(-3, 3), math.abs(side) * 14)
			P(m, "Fluegel", look * CF(-4, 1.2, 0) * ANG(0, 0, -0.35), V3(9, 0.8, 4), spec.color)
			P(m, "Fluegel", look * CF(4, 1.2, 0) * ANG(0, 0, 0.35), V3(9, 0.8, 4), spec.color)
		end
		finish(m, CF(p0))
	end
end

--- Ring aus doppelspitzigen Kristallen, kreist um `center`.
local function shardRing(ctx: any, parent: Instance, name: string, center: Vector3, R: number, n: number, y0: number, y1: number, speed: number, colors: { Color3 })
	local r = ctx.rng
	local m = group(parent, name, "orbit", CF(center), { SkyCenter = center, SkySpeed = speed })
	for i = 1, n do
		local a = (i / n) * TAU + r:NextNumber(-0.12, 0.12)
		local pos = center + V3(math.cos(a) * R, r:NextNumber(y0, y1), math.sin(a) * R)
		local h = r:NextNumber(14, 26)
		local w = h * r:NextNumber(0.28, 0.38)
		local cf = CF(pos) * ANG(r:NextNumber(-0.5, 0.5), r:NextNumber(0, TAU), r:NextNumber(-0.5, 0.5))
		crystal(m, cf * CF(0, -h / 2, 0), w, h, pick(r, colors), { shade = true }, true)
	end
	finish(m, CF(center))
end

local function emberRocks(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	for _, p in nearPoints(ctx, spec.count, 200, 650, 50) do
		local pos = W(ctx, p.X, r:NextNumber(-40, 220), p.Y)
		local m = group(parent, "Glutbrocken", "bob", CF(pos), {
			SkyAmp = r:NextNumber(5, 12),
			SkyPeriod = r:NextNumber(6, 11),
			SkyPhase = r:NextNumber(0, 10),
			SkySpeed = r:NextNumber(-12, 12),
		})
		local s = r:NextNumber(8, 20)
		local rot = CF(pos) * ANG(r:NextNumber(0, TAU), r:NextNumber(0, TAU), r:NextNumber(0, TAU))
		P(m, "Brocken", rot, V3(s, s * r:NextNumber(0.6, 0.9), s * r:NextNumber(0.7, 1)), spec.rock)
		P(m, "Glut", rot * ANG(0, 0.5, 0.3), V3(s * 1.08, s * 0.12, s * 0.14), spec.crack, { neon = true })
		if r:NextNumber() < 0.5 then
			P(m, "Glut", rot * ANG(0.7, 0, 0), V3(s * 0.14, s * 0.7, s * 1.05), spec.crack, { neon = true })
		end
		finish(m, CF(pos))
	end
end

local function bergs(ctx: any, parent: Instance, spec: any)
	local r = ctx.rng
	for _, p in nearPoints(ctx, spec.count, 220, 650, 60) do
		local pos = W(ctx, p.X, r:NextNumber(-60, 160), p.Y)
		local m = group(parent, "Eisberg", "bob", CF(pos), {
			SkyAmp = r:NextNumber(4, 9),
			SkyPeriod = r:NextNumber(8, 13),
			SkyPhase = r:NextNumber(0, 10),
			SkySpeed = r:NextNumber(-4, 4),
		})
		local s = r:NextNumber(10, 24)
		local base = CF(pos) * ANG(0, r:NextNumber(0, TAU), 0)
		local c = spec.colors
		P(m, "Eisberg", base, V3(s * 1.6, s * 0.5, s * 1.2), c[1])
		P(m, "Eisberg", base * CF(0, -s * 0.55, 0) * ANG(0, 0.5, 0), V3(s * 1.1, s * 0.7, s * 0.9), c[2])
		P(m, "Eisberg", base * CF(s * 0.1, -s * 1.1, 0) * ANG(0.3, 1.1, 0.2), V3(s * 0.5, s * 0.7, s * 0.45), c[3])
		if r:NextNumber() < 0.6 then
			crystal(m, base * CF(s * 0.3, s * 0.2, 0), s * 0.3, s * 0.7, c[2], { t = 0.05 })
		end
		finish(m, CF(pos))
	end
end

--[[
	Polarlicht: geschwungene Vorhänge. Die Platten folgen der Kurve lückenlos, jede mit 4 feinen Lichtbahnen (Verlauf
	unten hell, oben durchsichtig, Höhe und Stärke aus Rauschen). Farben wandern entlang des Vorhangs. Jede Platte ist
	ein eigenes "bob"-Modell mit versetzter Phase: im Client läuft eine Welle durch den Vorhang.
]]
local function aurora(ctx: any, parent: Instance, spec: any)
	local kn = NumberSequenceKeypoint.new
	for ci, c in spec.curtains do
		local folder = group(parent, `Vorhang{ci}`)
		local n = c.n
		local a0, a1 = rad(c.from), rad(c.to)
		local function at(f: number): Vector3
			local a = a0 + (a1 - a0) * f
			local R = c.r + math.sin(f * TAU * (c.waves or 1.6) + ci) * (c.sway or 75) + math.sin(f * TAU * 4.3 + ci * 2) * 16
			return W(ctx, ctx.cx + math.sin(a) * R, c.y + math.sin(f * TAU * 0.9 + ci * 1.7) * 45, ctx.cz + math.cos(a) * R)
		end
		for i = 1, n do
			local p, q = at((i - 1) / n), at(i / n)
			local f = (i - 0.5) / n
			local mid = (p + q) / 2
			local flat = V3(q.X - p.X, 0, q.Z - p.Z)
			local normal = flat.Unit:Cross(Vector3.yAxis)
			if normal:Dot(W(ctx, ctx.cx, c.y, ctx.cz) - mid) < 0 then
				normal = -normal
			end
			local h = c.h
			local cf = CFrame.lookAt(mid + V3(0, h / 2, 0), mid + V3(0, h / 2, 0) + normal)
			local m = group(folder, "Bahn", "bob", cf, { SkyAmp = 12, SkyPeriod = 11, SkyPhase = f * 22 + ci * 3, SkySpeed = 0 })
			local g = sheet(m, "Polarlicht", cf, flat.Magnitude, h, 64, 256)[1]
			-- Farben: entlang des Vorhangs von Satz 1 zu Satz 2
			local k = 0.5 + 0.5 * math.sin(f * TAU * 0.8 + ci * 1.9)
			local low, midC, high = c.a[1]:Lerp(c.b[1], k), c.a[2]:Lerp(c.b[2], k), c.a[3]:Lerp(c.b[3], k)
			local grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, high), ColorSequenceKeypoint.new(0.45, midC:Lerp(high, 0.35)),
				ColorSequenceKeypoint.new(0.78, low), ColorSequenceKeypoint.new(0.95, tone(low, 0.35)), ColorSequenceKeypoint.new(1, low),
			})
			local ends = math.clamp(math.min(f, 1 - f) / 0.14, 0, 1)
			local flip = if (cf.RightVector):Dot(flat) > 0 then 1 else -1
			local S = 4
			for j = 1, S do
				local ff = (i - 1 + (j - 0.5) / S) / n
				local no = math.noise(ff * 26 + ci * 7, ci * 3.1) + 0.5 * math.noise(ff * 70, ci * 5.7)
				local a = math.clamp(0.62 + no * 0.5, 0.25, 0.92) * ends * (c.alpha or 1)
				local hh = math.clamp(0.82 + no * 0.35, 0.5, 1)
				local x = (j - 0.5) / S
				if flip == 1 then
					x = 1 - x
				end
				paint(g, x, 1 - hh / 2, 1 / S, hh, WHITE, 0, { grad = grad, gradRot = 90, alpha = NumberSequence.new({
					kn(0, 1), kn(0.35, 1 - a * 0.3), kn(0.7, 1 - a * 0.72), kn(0.89, 1 - a), kn(0.95, 1 - a * 0.45), kn(1, 1),
				}) })
			end
			finish(m, cf)
		end
	end
end

---------------------------------------------------------------------------
-- Bau
---------------------------------------------------------------------------

--- Baut Workspace.Drachenwelt/<Set>/Himmel neu. Rückgabe: Teilezahl des Himmels.
function SkyDecor.build(setFolder: Instance, setId: string): number
	local SW, Map = cfgs()
	local sky = SW.sky
	local old = setFolder:FindFirstChild("Himmel")
	if old then
		old:Destroy()
	end
	local spec = sky and sky.themes[setId]
	if spec == nil or spec.decor == nil then
		return 0
	end
	local d = spec.decor
	local th = SW.themes[setId]
	local origin = setFolder:GetAttribute("Origin") :: Vector3
	local c = Map.getLayout().arena.center
	local ctx = {
		origin = origin,
		rng = Random.new(d.seed or 1),
		cx = sky.center[1],
		cz = sky.center[2],
		sky = sky,
		th = th,
		arena = V3(c.x, 0, c.z + SW.arenaShift),
	}
	local f = Instance.new("Folder")
	f.Name = "Himmel"
	local function step(name: string, fn: (Folder) -> ())
		local sf = Instance.new("Folder")
		sf.Name = name
		local ok, err = pcall(fn, sf)
		if not ok then
			warn(`[SkyWorld] {setId}/Himmel/{name} fehlgeschlagen: {err}`)
		end
		sf.Parent = f
	end

	if d.horizon and sky.painted then
		step("Horizont", function(sf)
			horizon(ctx, sf, d.horizon)
		end)
	end
	if sky.depth and spec.sky.depth then
		step("Tiefe", function(sf)
			depthFloor(ctx, sf, sky.depth, spec.sky.depth)
		end)
	end
	step("Wolken", function(sf)
		clouds(ctx, sf, d.clouds)
		if d.banks then
			cloudBanks(ctx, sf, d.banks)
		end
	end)
	step("Sterne", function(sf)
		sparkles(ctx, sf, d.sparkles)
		particles(ctx, sf, d.particles)
		if d.ash then
			particles(ctx, sf, d.ash)
		end
	end)
	step("Gestirne", function(sf)
		if not sky.painted then
			return -- im Himmelsbild enthalten
		end
		if d.galaxy then
			galaxy(ctx, sf, d.galaxy)
		end
		if d.sun then
			sun(ctx, sf, d.sun)
		end
		if d.shafts then
			shafts(ctx, sf, d.shafts)
		end
		if d.moon then
			moon(ctx, sf, d.moon)
		end
		if d.planet then
			planet(ctx, sf, d.planet)
		end
		if d.nebulae then
			nebulae(ctx, sf, d.nebulae)
		end
	end)
	step("FerneInseln", function(sf)
		farIslands(ctx, sf, d.islands, th)
	end)
	step("Sternschnuppen", function(sf)
		streaks(ctx, sf, d.streaks)
	end)
	if d.lanterns then
		step("Laternen", function(sf)
			lanterns(ctx, sf, d.lanterns)
		end)
	end
	if d.birds then
		step("Voegel", function(sf)
			birds(ctx, sf, d.birds)
		end)
	end
	if d.shards then
		step("KristallRinge", function(sf)
			local a = W(ctx, ctx.arena.X, 0, ctx.arena.Z)
			shardRing(ctx, sf, "RingArena", a, 250, d.shards.inner, 150, 200, 4, d.shards.colors)
			shardRing(ctx, sf, "RingAussen", W(ctx, ctx.cx, 0, ctx.cz), 480, d.shards.outer, 190, 280, -2.5, d.shards.colors)
		end)
	end
	if d.rocks then
		step("Glutbrocken", function(sf)
			emberRocks(ctx, sf, d.rocks)
		end)
	end
	if d.aurora and sky.painted then
		step("Polarlicht", function(sf)
			aurora(ctx, sf, d.aurora)
		end)
	end
	if d.bergs then
		step("Eisberge", function(sf)
			bergs(ctx, sf, d.bergs)
		end)
	end

	local n = 0
	for _, x in f:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
		end
	end
	f:SetAttribute("PartCount", n)
	-- Sim-Texturen wie beim Voll-Bau, aber nur auf die Himmel-Teile
	pcall(function()
		(require((script.Parent :: Instance):FindFirstChild("SkyMaterials") :: ModuleScript) :: any).apply(f, setId)
		f:SetAttribute("SimMaterials", nil)
	end)
	f.Parent = setFolder
	return n
end

---------------------------------------------------------------------------
-- Licht-Werte (gleiche Zuordnung wie Controllers/SkyWorldSkyController)
---------------------------------------------------------------------------

--- Nur den Farb-Boden (Himmel/Tiefe) eines Sets neu bauen, der restliche Himmel bleibt.
function SkyDecor.buildDepth(setFolder: Instance, setId: string, config: any?): number
	local SW = config or cfgs()
	local sky = SW.sky
	local himmel = setFolder:FindFirstChild("Himmel")
	local colors = sky.themes[setId].sky.depth
	if himmel == nil or colors == nil then
		return 0
	end
	local old = himmel:FindFirstChild("Tiefe")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Tiefe"
	depthFloor({ origin = setFolder:GetAttribute("Origin"), cx = sky.center[1], cz = sky.center[2] }, f, sky.depth, colors)
	f.Parent = himmel
	return #f:GetChildren()
end

--- Himmelsbilder eines Themas als Sky-Eigenschaften (leer, wenn keine da sind).
function SkyDecor.box(spec: any): { [string]: any }
	local out: { [string]: any } = {}
	for side, id in spec.sky.box or {} do
		out["Skybox" .. string.upper(string.sub(side, 1, 1)) .. string.sub(side, 2)] = `rbxassetid://{id}`
	end
	return out
end

--- Zielwerte eines Themas je Objekt-Art.
function SkyDecor.goals(spec: any): { [string]: { [string]: any } }
	local l, a = spec.lighting, spec.atmosphere
	local skyGoals = SkyDecor.box(spec)
	skyGoals.StarCount, skyGoals.MoonAngularSize, skyGoals.SunAngularSize = spec.sky.stars, spec.sky.moon, spec.sky.sun
	skyGoals.CelestialBodiesShown = spec.sky.box == nil
	return {
		lighting = {
			ClockTime = l.clockTime,
			GeographicLatitude = l.latitude,
			Brightness = l.brightness,
			ExposureCompensation = l.exposure,
			Ambient = l.ambient,
			OutdoorAmbient = l.outdoorAmbient,
			ColorShift_Top = l.colorShiftTop,
		},
		atmosphere = { Density = a.density, Offset = a.offset, Color = a.color, Decay = a.decay, Glare = a.glare, Haze = a.haze },
		sky = skyGoals,
		clouds = { Cover = spec.clouds.cover, Density = spec.clouds.density, Color = spec.clouds.color },
		color = { Brightness = spec.color.brightness, Contrast = spec.color.contrast, Saturation = spec.color.saturation, TintColor = spec.color.tint },
		bloom = { Intensity = spec.bloom.intensity, Size = spec.bloom.size, Threshold = spec.bloom.threshold },
		sunRays = { Intensity = spec.sunRays.intensity, Spread = spec.sunRays.spread },
	}
end

---------------------------------------------------------------------------
-- Studio-Vorschau (Edit-Modus)
---------------------------------------------------------------------------

local PREFIX = "SkyPreview"

--- Eigenschaften setzen; beim ersten Mal die alten Werte als Attribute "SkyPreview_<Name>" sichern.
local function touch(inst: Instance, props: { [string]: any })
	if inst.Name:sub(1, #PREFIX) ~= PREFIX and not inst:GetAttribute(PREFIX .. "Touched") then
		for k in props do
			inst:SetAttribute(PREFIX .. "_" .. k, (inst :: any)[k])
		end
		inst:SetAttribute(PREFIX .. "Touched", true)
	end
	for k, v in props do
		(inst :: any)[k] = v
	end
end

local function unpreview()
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local list: { Instance } = { Lighting }
	for _, x in Lighting:GetChildren() do
		table.insert(list, x)
	end
	if terrain then
		for _, x in terrain:GetChildren() do
			table.insert(list, x)
		end
	end
	for _, inst in list do
		if inst.Name:sub(1, #PREFIX) == PREFIX then
			inst:Destroy()
		elseif inst:GetAttribute(PREFIX .. "Touched") then
			for name, v in inst:GetAttributes() do
				if name:sub(1, #PREFIX + 1) == PREFIX .. "_" then
					pcall(function()
						(inst :: any)[name:sub(#PREFIX + 2)] = v
					end)
					inst:SetAttribute(name, nil)
				end
			end
			inst:SetAttribute(PREFIX .. "Touched", nil)
		end
	end
end

local function findOrMake(parent: Instance, className: string, name: string): Instance
	local inst = parent:FindFirstChildOfClass(className)
	if inst then
		return inst
	end
	local x = Instance.new(className)
	x.Name = name
	x.Parent = parent
	return x
end

--- Themen-Licht eines Sets in Studio zeigen (Edit-Modus). Ohne setId: alte Werte zurück.
--- `moveCamera`: Kamera auf die Lobby des Sets, Blick nach Süden zur Arena.
function SkyDecor.preview(setId: string?, moveCamera: boolean?)
	unpreview()
	if setId == nil then
		return
	end
	local SW = cfgs()
	local spec = SW.sky.themes[setId]
	if spec == nil then
		warn(`[SkyWorld] Kein Himmel für {setId}`)
		return
	end
	local g = SkyDecor.goals(spec)
	touch(Lighting, g.lighting)
	touch(findOrMake(Lighting, "Atmosphere", PREFIX .. "Atmosphere"), g.atmosphere)
	touch(findOrMake(Lighting, "Sky", PREFIX .. "Sky"), g.sky)
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		pcall(function()
			touch(findOrMake(terrain, "Clouds", PREFIX .. "Clouds"), g.clouds)
		end)
	end
	for key, className in { color = "ColorCorrectionEffect", bloom = "BloomEffect", sunRays = "SunRaysEffect" } do
		local e = Instance.new(className)
		e.Name = PREFIX .. className
		for k, v in g[key] do
			(e :: any)[k] = v
		end
		e.Parent = Lighting
	end
	if moveCamera then
		local root = Workspace:FindFirstChild(SW.folderName)
		local folder = root and root:FindFirstChild(setId)
		local origin = folder and folder:GetAttribute("Origin")
		local cam = Workspace.CurrentCamera
		if typeof(origin) == "Vector3" and cam then
			cam.CFrame = CFrame.lookAt(origin + V3(0, 45, -60), origin + V3(0, 90, 400))
		end
	end
end

return SkyDecor
