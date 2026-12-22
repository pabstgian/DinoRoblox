--!nonstrict
--[=[
	DragonSleigh – Drachen-Schlitten der Drachenwelt (21.12.2026, Wunsch des Nutzers). Nur Modelle und Bewegung, keine Regeln.
	Entwurf: docs/weihnachten/entwurf (s_dragon_sleigh, A7). Dunkelrot, Gold, Eis, Schneeflocken (keine Schriftzeichen).
	Gezogen von zwei kleinen
	Drachen nebeneinander (Infernarch, etwas grösser als ein Spieler). Fahren und Fliegen: ChristmasRideController.

	Alle Modelle: Boden = y 0, vorne = -Z, PrimaryPart im Ursprung, ohne Kollision und Schatten (wie ChristmasModels).

	    DragonSleigh.build({ low = false, rider = false })  nur der Schlitten, verankert (danach ChristmasModels.weld)
	        rider = Platz für die Beine (keine Geschenke vorne), low = wenige Teile (Handy, weit weg)
	    DragonSleigh.dragon(quality)      ein Zugdrache mit Geschirr. quality "full" | "lite" (Handy, andere Spieler) | "far"
	    DragonSleigh.flap(dragon, state, dt, amount)  Flügelschlag; state = eigene Tabelle je Drache, amount 0 = schwebt, 1 = volles Tempo
	    DragonSleigh.reins(sleigh, dragon, side, parent)  Zügel mit Glöckchen; Rückgabe: update() je Bild
	    DragonSleigh.display(low)         fertiges Schaubild (Schlitten + 2 Drachen in Flugpose) für Shop-Bild oder Aussteller
	    DragonSleigh.ride(opts), DragonSleigh.follow(model, dt, now, info)   Anschluss ans Fahr-System (ChristmasRideController)
	    DragonSleigh.TEAM                 Lage der Drachen: so weit vor dem Schlitten, so weit neben der Mitte
]=]

local DragonSleigh = {}

DragonSleigh.DRAGON_ID = "Dragon_TyrannosaurusRex" -- Infernarch
DragonSleigh.DRAGON_SCALE = 0.64
DragonSleigh.TEAM = { forward = 9.6, side = 4.5, lift = 0.7 }
--- "far": so viele Teile behält ein Drache in der Ferne (full und lite behalten alles, sonst sieht er nicht wie ein Drache aus)
DragonSleigh.FAR_PARTS = 105

local hex = Color3.fromHex
local C = {
	red = hex("#8C1220"), dred = hex("#5A0A16"), red2 = hex("#B01A2A"),
	gold = hex("#FFC93C"), gold2 = hex("#D9962A"),
	ice = hex("#BFEFFF"), ice2 = hex("#7FD6FF"), rune = hex("#5FF0FF"),
	white = hex("#F3F8FC"), black = hex("#241218"), cream = hex("#F2E2C4"), sack = hex("#7B4D2A"), green = hex("#1F8A43"),
}
local V, A, rad = Vector3.new, CFrame.Angles, math.rad

local function at(x, y, z)
	return CFrame.new(x, y, z)
end

local function new(name)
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

local function finish(p, model, cf, size, color, neon)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = model
	return p
end

local function box(model, cf, size, color, neon, shape)
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	return finish(p, model, cf, size, color, neon)
end

local function ball(model, cf, d, color, neon)
	return box(model, cf, V(d, d, d), color, neon, Enum.PartType.Ball)
end

local function rod(model, a, b, d, color, neon)
	local cf = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	return box(model, cf * A(0, rad(90), 0), V((b - a).Magnitude, d, d), color, neon, Enum.PartType.Cylinder)
end

--- Spitze (Eiszapfen, Horn): eine spitze Pyramide, Fuss in a, Spitze in b
local function spike(model, a, b, w, color, neon)
	local up = b - a
	local cf = CFrame.lookAt((a + b) / 2, b, if math.abs(up.Unit.Z) > 0.95 then Vector3.xAxis else Vector3.zAxis) * A(rad(-90), 0, 0)
	finish(Instance.new("CornerWedgePart"), model, cf * at(-w / 4, 0, w / 4), V(w, up.Magnitude, w), color, neon)
end

--- Dreieck aus zwei Keilen (Flughaut)
local function tri(model, a, b, c, color, thick)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	finish(Instance.new("WedgePart"), model, CFrame.fromMatrix((a + b) / 2, right, up, back), V(thick, height, math.abs(ab:Dot(back))), color)
	finish(Instance.new("WedgePart"), model, CFrame.fromMatrix((a + c) / 2, -right, up, -back), V(thick, height, math.abs(ac:Dot(back))), color)
end

local function gift(model, cf, s, color, ribbon)
	box(model, cf * at(0, s / 2, 0), V(s, s, s), color)
	box(model, cf * at(0, s / 2, 0), V(s * 1.03, s * 1.02, s * 0.2), ribbon)
	box(model, cf * at(0, s / 2, 0), V(s * 0.2, s * 1.02, s * 1.03), ribbon)
	ball(model, cf * at(0, s * 1.08, 0), s * 0.32, ribbon)
end

--- Fläche aus vier Ecken (Reihenfolge rundum)
local function quad(model, a, b, c, d, color, thick)
	tri(model, a, b, c, color, thick)
	tri(model, a, c, d, color, thick)
end

--- Stange entlang mehrerer Punkte, mit runden Gelenken
local function path(model, points, d0, d1, color, joints)
	for i = 1, #points - 1 do
		local d = d0 + (d1 - d0) * (i - 1) / math.max(#points - 2, 1)
		rod(model, points[i], points[i + 1], d, color)
		if joints and i > 1 then
			ball(model, CFrame.new(points[i]), d, color)
		end
	end
end

--- Schneeflocke mit Raute in der Mitte. cf: Z zeigt nach aussen
local function snowflake(model, cf, d, neon)
	for i = 0, 2 do
		local arm = cf * A(0, 0, rad(i * 60))
		box(model, arm, V(d * 0.09, d, 0.07), C.rune, neon)
		for _, k in { -1, 1 } do
			box(model, arm * at(0, k * d * 0.33, 0) * A(0, 0, rad(45)), V(d * 0.2, d * 0.2, 0.06), C.rune, neon)
		end
	end
	box(model, cf * at(0, 0, 0.03) * A(0, 0, rad(45)), V(d * 0.24, d * 0.24, 0.08), C.white)
end

---------------------------------------------------------------------------
-- Schlitten
---------------------------------------------------------------------------
--- Seitenlinie: { z, Unterkante, Oberkante } – geschwungen von vorne bis zur hohen Lehne
local LINE = { { -2.75, 1.55, 3.05 }, { -2.2, 1.1, 2.5 }, { -1.4, 0.95, 2.12 }, { -0.4, 0.95, 2.05 }, { 0.5, 0.95, 2.35 }, { 1.2, 1.0, 3.0 }, { 1.8, 1.1, 3.75 }, { 2.35, 1.35, 4.35 } }
local LINE_LOW = { LINE[1], LINE[3], LINE[5], LINE[7], LINE[8] }
local RUN = { { 2.75, 1.0 }, { 2.5, 0.5 }, { 2.0, 0.18 }, { 1.3, 0.1 }, { -1.6, 0.1 }, { -2.5, 0.24 }, { -3.15, 0.65 }, { -3.5, 1.25 }, { -3.45, 1.85 }, { -3.05, 2.15 }, { -2.72, 1.95 }, { -2.78, 1.62 } }
local RUN_LOW = { RUN[1], RUN[3], RUN[5], RUN[6], RUN[8], RUN[10], RUN[12] }

--- Punkt auf der Seitenwand: t 0 = unten, 1 = oben
local function sidePoint(k, z, t)
	local a, b = LINE[1], LINE[2]
	for i = 1, #LINE - 1 do
		if z >= LINE[i][1] then
			a, b = LINE[i], LINE[i + 1]
		end
	end
	local u = (z - a[1]) / (b[1] - a[1])
	local low, top = a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
	return V(k * (1.02 + 0.38 * t), low + (top - low) * t, z)
end

--- Lage auf der Seitenwand, Z zeigt nach aussen, Y nach oben
local function sideFrame(k, z, t, out)
	local up = (sidePoint(k, z, 1) - sidePoint(k, z, 0)).Unit
	local right = Vector3.zAxis * -k
	local normal = right:Cross(up).Unit
	return CFrame.fromMatrix(sidePoint(k, z, t) + normal * (out or 0.08), right, up, normal)
end

--- Galionsfigur: der Kopf des Zugdrachen, in Gold und Eis
local FIGURE = { Neck = true, Neck2 = true, Neck3 = true, Head = true, Jaw = true }
local PALETTE = {
	c80003 = C.gold, ["6f0218"] = C.gold2, ["2e162b"] = C.dred, ffb915 = C.ice2, c96c07 = C.ice, ff6600 = C.red2, ffe24c = C.rune,
}
local function figurehead(model, low)
	local DinoBuilder = require(script.Parent.DinoBuilder)
	local source = DinoBuilder.build(DragonSleigh.DRAGON_ID, {
		variant = "None", scale = 0.46, detail = if low then "low" else "full", animated = true, anchored = true, castShadow = false,
	})
	local names = {}
	for _, d in source:GetDescendants() do
		if d:IsA("Motor6D") then
			names[d.Part1] = d.Name
		end
	end
	local base = source.PrimaryPart.CFrame
	for _, p in source:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.95 then
			local name = names[p]
			local weld = p:FindFirstChildOfClass("Weld")
			if not name and weld then
				name = names[if weld.Part0 == p then weld.Part1 else weld.Part0]
			end
			if name and FIGURE[name] then
				local copy = p:Clone()
				copy:ClearAllChildren()
				finish(copy, model, at(0, 0.62, -1.62) * base:ToObjectSpace(p.CFrame), p.Size, PALETTE[p.Color:ToHex()] or p.Color, p.Material == Enum.Material.Neon)
				copy.Name = "Figurehead"
			end
		end
	end
	source:Destroy()
end

--- Drachenflügel an der Lehne
local function backWing(m, k, low)
	local hip, elbow = V(k * 1.2, 3.1, 2.35), V(k * 2.15, 5.3, 2.75)
	local tips = { V(k * 3.55, 6.2, 3.35), V(k * 3.95, 4.95, 3.4), V(k * 3.5, 3.7, 3.25), V(k * 2.4, 2.75, 2.95) }
	path(m, { hip, elbow }, 0.26, 0.26, C.gold)
	for i, tip in tips do
		local after = tips[i + 1] or hip
		if low then
			tri(m, elbow, tip, after, if i % 2 == 1 then C.red2 else C.red, 0.1)
		else
			-- Haut mit Bogen am Rand: der Mittelpunkt liegt weiter innen
			local edge = (tip + after) / 2
			local mid = edge + (elbow - edge) * 0.2
			rod(m, elbow, tip, 0.15, C.gold)
			tri(m, elbow, tip, mid, C.red2, 0.07)
			tri(m, elbow, mid, after, C.red, 0.07)
			if i < 4 then
				spike(m, tip, tip + (tip - elbow).Unit * 0.42, 0.18, C.ice)
			end
		end
	end
	if not low then
		ball(m, CFrame.new(elbow), 0.4, C.gold)
		spike(m, elbow, elbow + V(k * 0.12, 0.85, 0.12), 0.28, C.ice2)
	end
end

function DragonSleigh.build(opts)
	local low = opts ~= nil and opts.low == true
	local rider = opts ~= nil and opts.rider == true
	local m = new("DragonSleigh")
	local line = if low then LINE_LOW else LINE
	for _, k in { -1, 1 } do
		-- Kufen, vorne eingerollt
		local run = {}
		for i, p in if low then RUN_LOW else RUN do
			run[i] = V(k * 1.15, p[2], p[1])
		end
		path(m, run, 0.26, if low then 0.24 else 0.17, C.gold, not low)
		-- geschwungene Seitenwand mit goldenem Rand
		local top, foot = {}, {}
		for i, p in line do
			top[i], foot[i] = sidePoint(k, p[1], 1), sidePoint(k, p[1], 0)
		end
		for i = 1, #line - 1 do
			quad(m, foot[i], top[i], top[i + 1], foot[i + 1], C.red, 0.14)
		end
		path(m, top, 0.24, 0.3, C.gold, not low)
		if low then
			rod(m, foot[2], foot[#foot - 1], 0.18, C.gold)
			for _, z in { -1.3, 1.2 } do
				rod(m, V(k * 1.15, 0.1, z), sidePoint(k, z, 0), 0.18, C.gold2)
			end
		else
			path(m, foot, 0.17, 0.17, C.gold2)
			for _, z in { -1.5, 0, 1.5 } do
				path(m, { V(k * 1.15, 0.12, z), V(k * 1.3, 0.5, z), sidePoint(k, z, 0) }, 0.17, 0.17, C.gold)
			end
			-- Drachenschuppen: versetzte Reihen, hinten höher
			for row = 0, 5 do
				for col = 0, 3 do
					local z = 0.72 + col * 0.42 + (row % 2) * 0.21
					if z < 2.2 then
						local bottom, high = sidePoint(k, z, 0).Y, sidePoint(k, z, 1).Y
						local t = (1.35 + row * 0.34 - bottom) / (high - bottom)
						if t > 0.12 and t < 0.86 then
							box(m, sideFrame(k, z, t, 0.1) * A(rad(7), 0, 0) * A(0, 0, rad(45)), V(0.36, 0.36, 0.07), if (row + col) % 3 == 0 then C.gold2 elseif row % 2 == 0 then C.red2 else C.dred)
						end
					end
				end
			end
			-- grosse Schneeflocke im goldenen Ring
			local cf = sideFrame(k, -0.95, 0.5, 0.1)
			for i = 0, 5 do
				local a, b = rad(i * 60), rad(i * 60 + 60)
				rod(m, cf * V(math.cos(a) * 0.52, math.sin(a) * 0.52, 0), cf * V(math.cos(b) * 0.52, math.sin(b) * 0.52, 0), 0.09, C.gold)
			end
			snowflake(m, cf, 0.86, true)
			for _, z in { -1.95, 0.05 } do
				box(m, sideFrame(k, z, 0.5, 0.1) * A(0, 0, rad(45)), V(0.3, 0.3, 0.1), C.gold)
				box(m, sideFrame(k, z, 0.5, 0.14) * A(0, 0, rad(45)), V(0.17, 0.17, 0.1), C.ice2)
			end
			-- Eiszapfen am Rand, ungleich lang
			for i, z in { -2.0, -1.6, -0.3, 0.3, 0.75, 1.3 } do
				local p = sidePoint(k, z, 1) + V(k * 0.1, -0.05, 0)
				spike(m, p, p - V(0, 0.26 + (i * 7 % 4) * 0.09, 0), 0.13, C.ice)
			end
			-- Laterne an geschwungenem Arm
			local hang = V(k * 1.95, 3.35, -2.2)
			path(m, { sidePoint(k, -2.2, 1), V(k * 1.5, 3.3, -2.2), V(k * 1.75, 3.6, -2.2), hang }, 0.11, 0.09, C.gold, true)
			box(m, CFrame.new(hang) * at(0, -0.12, 0), V(0.4, 0.08, 0.4), C.gold)
			box(m, CFrame.new(hang) * at(0, -0.4, 0), V(0.28, 0.46, 0.28), C.rune, true)
			box(m, CFrame.new(hang) * at(0, -0.67, 0), V(0.4, 0.08, 0.4), C.gold)
			spike(m, hang - V(0, 0.7, 0), hang - V(0, 1.0, 0), 0.16, C.gold)
		end
		backWing(m, k, low)
	end
	-- Boden, Bug, Lehne
	box(m, at(0, 1.0, -0.1), V(2.05, 0.16, 4.4), C.dred)
	local bl, br, tl, tr = sidePoint(-1, -2.75, 0), sidePoint(1, -2.75, 0), sidePoint(-1, -2.75, 1), sidePoint(1, -2.75, 1)
	quad(m, bl, tl, tr, br, C.red2, 0.16)
	quad(m, V(-1, 1, -2.2), bl, br, V(1, 1, -2.2), C.red, 0.14)
	rod(m, tl, tr, 0.24, C.gold)
	local kbl, kbr, ktl, ktr = sidePoint(-1, 2.35, 0), sidePoint(1, 2.35, 0), sidePoint(-1, 2.35, 1), sidePoint(1, 2.35, 1)
	local peak = V(0, 5.25, 2.5)
	quad(m, kbl, ktl, ktr, kbr, C.dred, 0.18)
	tri(m, ktl, peak, ktr, C.dred, 0.18)
	rod(m, ktl, peak, 0.26, C.gold)
	rod(m, ktr, peak, 0.26, C.gold)
	figurehead(m, low)
	-- Bank mit Fell
	box(m, at(0, 1.42, 0.45), V(2.1, 0.66, 0.9), C.dred)
	box(m, at(0, 1.8, 0.42), V(2.15, 0.2, 1.0), C.white)
	if low then
		ball(m, at(0, 2.5, 1.5), 1.7, C.sack)
		box(m, at(0, 3.2, 2.5) * A(0, 0, rad(45)), V(0.8, 0.8, 0.08), C.rune, true)
		return m
	end
	ball(m, CFrame.new(peak), 0.42, C.gold)
	spike(m, peak, peak + V(0, 1.0, 0.1), 0.34, C.ice2)
	for _, k in { -1, 1 } do
		local flip = V(k, 1, 1)
		spike(m, ktr * flip, ktr * flip + V(k * 0.12, 0.75, 0.08), 0.28, C.ice2)
		local half = (ktr * flip + peak) / 2
		spike(m, half, half + V(k * 0.12, 0.62, 0.06), 0.24, C.ice)
		spike(m, tr * flip, tr * flip + V(k * 0.18, 0.7, -0.15), 0.24, C.ice2)
		spike(m, V(k * 0.62, 1.5, -2.72), V(k * 0.75, 1.75, -3.3), 0.26, C.ice2)
	end
	-- Rückseite: Schneeflocke im Goldring, Goldrahmen, Edelstein
	for i = 0, 7 do
		local a, b = rad(i * 45), rad(i * 45 + 45)
		rod(m, V(math.cos(a) * 0.92, 3.3 + math.sin(a) * 0.92, 2.5), V(math.cos(b) * 0.92, 3.3 + math.sin(b) * 0.92, 2.5), 0.12, C.gold)
	end
	snowflake(m, at(0, 3.3, 2.5), 1.5, true)
	rod(m, kbl, kbr, 0.2, C.gold)
	rod(m, kbl, ktl, 0.18, C.gold)
	rod(m, kbr, ktr, 0.18, C.gold)
	box(m, at(0, 1.85, 2.45) * A(0, 0, rad(45)), V(0.42, 0.42, 0.12), C.gold)
	box(m, at(0, 1.85, 2.5) * A(0, 0, rad(45)), V(0.24, 0.24, 0.12), C.ice2)
	-- gepolsterte Lehne innen, mit Goldknöpfen
	box(m, at(0, 2.75, 2.2), V(2.1, 2.2, 0.16), C.red2)
	for y = 0, 1 do
		for x = -1, 1 do
			ball(m, at(x * 0.6, 2.9 + y * 0.6, 2.1), 0.16, C.gold)
		end
	end
	-- Sack und Geschenke hinter der Bank
	ball(m, at(-0.1, 2.3, 1.5), 1.6, C.sack)
	box(m, at(-0.1, 3.06, 1.5), V(0.7, 0.14, 0.7), C.gold)
	ball(m, at(-0.1, 3.3, 1.5), 0.62, C.sack)
	gift(m, at(0.68, 1.9, 1.35) * A(0, rad(12), rad(-6)), 0.62, hex("#2F8FE0"), C.white)
	gift(m, at(-0.8, 1.9, 1.3) * A(0, rad(-14), rad(6)), 0.52, C.green, C.gold)
	if not rider then
		gift(m, at(0.45, 1.08, -1.3) * A(0, rad(14), 0), 0.8, C.white, C.red2)
		gift(m, at(-0.48, 1.08, -1.15) * A(0, rad(-18), 0), 0.88, C.green, C.gold)
	end
	return m
end

---------------------------------------------------------------------------
-- Zugdrache
---------------------------------------------------------------------------
function DragonSleigh.dragon(quality)
	local DinoBuilder = require(script.Parent.DinoBuilder)
	local m = DinoBuilder.build(DragonSleigh.DRAGON_ID, {
		variant = "None", scale = DragonSleigh.DRAGON_SCALE, detail = if (quality or "full") == "full" then "full" else "low", animated = true, anchored = true, castShadow = false,
	})
	m.Name = "SleighDragon"
	m:SetAttribute("NoChristmasDecor", true)
	local root = m.PrimaryPart
	local carrier, parts = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("Motor6D") then
			carrier[d.Part1] = d.Name
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			if p ~= root and not carrier[p] then
				local s = p.Size
				table.insert(parts, { part = p, area = s.X * s.Y + s.Y * s.Z + s.X * s.Z })
			end
		end
	end
	-- Fernstufe: nur die kleinsten Teile weglassen, von jedem Gelenk bleiben die zwei grössten
	local limit = if quality == "far" then DragonSleigh.FAR_PARTS - 27 else #parts
	table.sort(parts, function(a, b)
		return a.area > b.area
	end)
	local perJoint = {}
	for _, entry in parts do
		local weld = entry.part:FindFirstChildOfClass("Weld")
		local holder = weld and (if weld.Part0 == entry.part then weld.Part1 else weld.Part0)
		if holder then
			if carrier[holder] == "Head" then
				entry.area *= 6 -- Hörner und Gesicht machen den Drachen aus
			end
			perJoint[holder] = (perJoint[holder] or 0) + 1
			if perJoint[holder] == 1 then
				entry.area += 1000
			elseif perJoint[holder] == 2 then
				entry.area += 500
			end
		end
	end
	table.sort(parts, function(a, b)
		return a.area > b.area
	end)
	for i = limit + 1, #parts do
		parts[i].part:Destroy()
	end
	-- Geschirr: Kranz-Kragen mit Glöckchen, Brustgurt und Decke
	local joints = {}
	for part, name in carrier do
		joints[name] = part
	end
	local s = DragonSleigh.DRAGON_SCALE
	local function on(name, fn)
		local holder = joints[name]
		local group = Instance.new("Folder")
		fn(group)
		for _, p in group:GetChildren() do
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = holder, p
			w.C0 = holder.CFrame:ToObjectSpace(root.CFrame * CFrame.new(p.Position * s) * p.CFrame.Rotation)
			p.Size *= s
			w.Parent = p
			p.Massless = true
			p.Anchored = false
			p.Name = "Harness"
			p.Parent = m
		end
		group:Destroy()
	end
	on("Neck", function(g)
		-- Kranz um den Halsansatz, quer zum Hals
		local ring = at(0, 3.72, -2.38) * A(rad(42.4), 0, 0)
		box(g, ring, V(1.06, 1.06, 0.3), C.green)
		box(g, ring * at(0, 0, 0.17), V(1.12, 1.12, 0.08), C.gold)
		box(g, ring * at(0, 0, -0.17), V(1.12, 1.12, 0.08), C.gold)
		if quality ~= "far" then
			for _, x in { -0.34, 0, 0.34 } do
				ball(g, ring * at(x, -0.62, 0), 0.3, C.gold)
			end
		end
	end)
	on("Body", function(g)
		local girth = at(0, 2.87, -1.5) * A(rad(35.8), 0, 0)
		box(g, girth, V(1.46, 1.66, 0.2), C.black)
		box(g, girth, V(1.5, 1.7, 0.08), C.gold)
	end)
	-- Zügel-Haken links und rechts am Kragen
	for _, k in { -1, 1 } do
		local hook = Instance.new("Attachment")
		hook.Name = if k < 0 then "ReinL" else "ReinR"
		hook.WorldCFrame = root.CFrame * CFrame.new(V(k * 0.76, 2.95, -1.4) * s)
		hook.Parent = joints.Body
		hook.WorldCFrame = root.CFrame * CFrame.new(V(k * 0.76, 2.95, -1.4) * s)
	end
	return m
end

local TUCK = { LegUpperL = -48, LegUpperR = -48, LegLowerL = -22, LegLowerR = -22, FootL = -30, FootR = -30, FrontUpperL = -58, FrontUpperR = -58, FrontLowerL = 62, FrontLowerR = 62, FrontFootL = -35, FrontFootR = -35 }
local TAIL = { Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4, Tail5 = 5 }

--- Am Boden (22.12.2026, Wunsch des Nutzers): Flügel nach hinten angelegt, Spitzen eingeklappt
local FOLD = {
	WingL = A(0, rad(78), 0) * A(0, 0, rad(15)), WingR = A(0, rad(-78), 0) * A(0, 0, rad(-15)),
	WingTipL = A(0, 0, rad(60)), WingTipR = A(0, 0, rad(-60)),
}
--- Beine: Gelenke von oben nach unten, Takt im Trab (über Kreuz) und im Galopp (Bogenmass)
local LEGS = {
	{ "LegUpperL", "LegLowerL", "FootL", 0, 0 }, { "LegUpperR", "LegLowerR", "FootR", math.pi, 0.6 },
	{ "FrontUpperL", "FrontLowerL", "FrontFootL", math.pi, math.pi + 0.3 }, { "FrontUpperR", "FrontLowerR", "FrontFootR", 0, math.pi + 0.9 },
}

--- Boden-Pose über die Flugpose mischen. walk 0..1 = wie weit am Boden, speed = Tempo. Rückgabe: Auf und Ab, Nicken.
function DragonSleigh.walk(model, state, dt, walk, speed, steer)
	local M = state.motors
	local k = 1 - math.exp(-6 * dt)
	state.step = (state.step or 0) + (math.clamp(speed / 9, 0, 1) - (state.step or 0)) * k
	state.gallop = (state.gallop or 0) + (math.clamp((speed - 16) / 10, 0, 1) - (state.gallop or 0)) * k
	state.gait = ((state.gait or state.phase) + dt * math.min(speed * 0.6, 14.5)) % (2 * math.pi)
	state.calm = (state.calm or state.phase) + dt
	local gallop, calm = state.gallop, state.calm
	local stride = state.step * (0.42 + 0.2 * gallop)
	local function blend(name, pose)
		local j = M[name]
		if j then
			j.Transform = j.Transform:Lerp(pose, walk)
		end
	end
	for _, leg in LEGS do
		local p = state.gait + leg[4] + (leg[5] - leg[4]) * gallop
		-- Fuss am Boden nach hinten, dann mit gebeugtem Knie nach vorne
		local thigh = math.cos(p) * stride
		local knee = -math.max(-math.sin(p), 0) * stride * 1.5
		for i, turn in { thigh, knee, -(thigh + knee) } do
			local j = M[leg[i]]
			if j then
				j.Transform = A(rad(TUCK[leg[i]]), 0, 0):Lerp(A(turn, 0, 0), walk)
			end
		end
	end
	for name, pose in FOLD do
		blend(name, pose)
	end
	-- Hals aufrecht, atmet ruhig und nickt im Schritt; Kopf bleibt waagrecht
	local nod = math.sin(calm * 1.5) * rad(1.2) + math.sin(state.gait * 2) * rad(1.6) * state.step - rad(5) * gallop
	for _, name in { "Neck", "Neck2", "Neck3" } do
		blend(name, A(nod, math.sin(calm * 0.5) * rad(3) * (1 - state.step) + steer * 0.38, 0))
	end
	blend("Head", A(-nod * 2.7, steer * 0.35, 0))
	for name, i in TAIL do
		blend(name, A(rad(1.5), math.sin(calm * 1.3 - 0.6 * i) * rad(4 + 3 * state.step) - steer * 0.3, 0))
	end
	return math.abs(math.sin(state.gait)) * 0.1 * state.step * (1 + gallop), math.sin(state.gait) * 0.05 * gallop * state.step
end

--- Flugpose und Flügelschlag. Rückgabe: Auf und Ab des Körpers (Studs), das der Aufrufer auf den Drachen gibt.
--- steer = Kurve in Radiant (+ = links): Hals schaut hinein, Schwanz schwingt nach.
function DragonSleigh.flap(model, state, dt, amount, steer)
	steer = steer or 0
	if state.motors == nil then
		state.motors = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") then
				state.motors[d.Name] = d
			end
		end
		state.phase = state.phase or 0
		for name, deg in TUCK do
			local j = state.motors[name]
			if j then
				j.Transform = A(rad(deg), 0, 0)
			end
		end
	end
	state.phase += dt * (5.6 + 5.2 * amount)
	local phase, M = state.phase, state.motors
	local beat = math.sin(phase)
	-- Flügel: aus der Ruhe (41 Grad nach oben) bis unter die Waagrechte, Spitzen hängen nach
	local wing = rad(26) + beat * rad(30 + 6 * amount)
	local tip = rad(4) + math.sin(phase - 1.05) * rad(24)
	for name, turn in { WingL = wing, WingR = -wing, WingTipL = tip, WingTipR = -tip } do
		local j = M[name]
		if j then
			j.Transform = A(0, 0, turn)
		end
	end
	-- Hals nach vorne gestreckt, Kopf bleibt waagrecht
	local reach = rad(-9 - 8 * amount) + math.sin(phase - 0.6) * rad(2.2)
	for _, name in { "Neck", "Neck2", "Neck3" } do
		if M[name] then
			M[name].Transform = A(reach, math.sin(phase * 0.31) * rad(3) + steer * 0.38, 0)
		end
	end
	if M.Head then
		M.Head.Transform = A(-reach * 2.7, steer * 0.35, 0)
	end
	if M.Jaw then
		M.Jaw.Transform = A(rad(-3) + math.sin(phase * 0.23) * rad(3), 0, 0)
	end
	if M.Sun then
		M.Sun.Transform = A(0, phase * 0.2, 0)
	end
	for name, i in TAIL do
		if M[name] then
			M[name].Transform = A(rad(5) + math.sin(phase - 0.5 * i) * rad(3), math.sin(phase * 0.42 - 0.7 * i) * rad(7) - steer * 0.3, 0)
		end
	end
	return math.sin(phase - 1.9) * 0.22
end

---------------------------------------------------------------------------
-- Zügel mit Glöckchen
---------------------------------------------------------------------------
local BELLS = { 0.28, 0.52, 0.76 }

--- side -1 links, 1 rechts. Glöckchen hängen durch, die Leinen (Beams) folgen von selbst.
function DragonSleigh.reins(sleigh, dragon, side, parent, bells)
	local anchor = Instance.new("Attachment")
	anchor.Name = "ReinHook"
	anchor.Position = V(side * 1.1, 2.6, -2.85)
	anchor.Parent = sleigh.PrimaryPart
	local lines = {}
	for _, name in { "ReinL", "ReinR" } do
		local hook = dragon:FindFirstChild(name, true)
		local line = { hook = hook, bells = {} }
		-- nur die innere Leine trägt Glöckchen
		local rings = bells ~= false and ((side < 0) == (name == "ReinR"))
		local last = anchor
		local function link(to)
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = last, to
			beam.Width0, beam.Width1 = 0.16, 0.16
			beam.Color = ColorSequence.new(C.gold)
			beam.LightInfluence = 1
			beam.Transparency = NumberSequence.new(0)
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Parent = parent
			last = to
		end
		if rings then
			for i in BELLS do
				local bell = ball(parent, CFrame.identity, 0.34, C.gold)
				bell.Name = "Bell"
				local spot = Instance.new("Attachment")
				spot.Position = V(0, 0.15, 0)
				spot.Parent = bell
				link(spot)
				line.bells[i] = bell
			end
		end
		link(hook)
		if rings then
			table.insert(lines, line)
		end
	end
	return function(now)
		local a = anchor.WorldPosition
		for _, line in lines do
			local b = line.hook.WorldPosition
			for i, bell in line.bells do
				local t = BELLS[i]
				bell.CFrame = CFrame.new(a:Lerp(b, t) - V(0, math.sin(t * math.pi) * 0.55 + math.sin(now * 9 + i * 1.7) * 0.05 + 0.15, 0))
			end
		end
	end
end

---------------------------------------------------------------------------
-- Anschluss ans Fahr-System (Vertrag: Config/ChristmasRides)
---------------------------------------------------------------------------
--- Modell -> { dragons, reins, emitters, bend, amount, pitch, y }
local teams = setmetatable({}, { __mode = "k" })

local function trail(parent, position, sparks, rate)
	local spot = Instance.new("Attachment")
	spot.Position = position
	spot.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate
	e.Enabled = false
	e.SpreadAngle = Vector2.new(35, 35)
	e.Rotation = NumberRange.new(0, 360)
	if sparks then
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(hex("#FFD36B"), hex("#7FE6FF"))
		e.LightEmission = 0.9
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.7, 1.3)
		e.Speed = NumberRange.new(1, 4)
		e.Acceleration = V(0, -3, 0)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(C.white)
		e.LightInfluence = 0.6
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.9) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Speed = NumberRange.new(1, 3)
		e.Acceleration = V(0, -4, 0)
	end
	e.Parent = spot
	return e
end

--- Modell zum Fahren: Schlitten (an der Wurzel befestigt) und zwei Drachen, die follow() vor ihm fliegen lässt
function DragonSleigh.ride(opts)
	local ChristmasModels = require(script.Parent.ChristmasModels)
	local simple = opts.low == true or opts.phone == true
	local model = ChristmasModels.weld(DragonSleigh.build({ rider = true, low = simple }))
	local root = model.PrimaryPart
	local team = { dragons = {}, reins = {}, emitters = {}, bend = 0, amount = 0, pitch = 0, y = nil }
	local quality = if opts.low then "far" elseif opts.fine then "full" else "lite"
	for _, side in { -1, 1 } do
		local dragon = DragonSleigh.dragon(quality)
		dragon.PrimaryPart.CFrame = root.CFrame * at(side * DragonSleigh.TEAM.side, DragonSleigh.TEAM.lift, -DragonSleigh.TEAM.forward)
		dragon.Parent = model
		table.insert(team.dragons, { model = dragon, side = side, flap = { phase = if side < 0 then 0 else 1.1 }, dip = 0 })
		if not opts.low then
			table.insert(team.reins, DragonSleigh.reins(model, dragon, side, model, not opts.phone))
		end
	end
	if not opts.low then
		for _, x in { -1.15, 1.15 } do
			table.insert(team.emitters, trail(root, V(x, 0.2, 2.5), false, if opts.phone then 6 else 14))
			table.insert(team.emitters, trail(root, V(x, 0.3, 2.6), true, if opts.phone then 5 else 12))
		end
	end
	teams[model] = team
	return model
end

--- Am Boden: so weit reicht ein Drache vor seine Mitte, und näher als NEAR kommt er dem Schlitten nie
local HALF, NEAR = 4.6, 5.2

--- Je Bild, nachdem der Schlitten steht: Drachen, Flügel, Zügel, Spur
function DragonSleigh.follow(model, dt, now, info)
	local team = teams[model]
	if team == nil then
		return
	end
	local k = 1 - math.exp(-5 * dt)
	local TEAM = DragonSleigh.TEAM
	local rise = if team.y then (info.ground.Y - team.y) / math.max(dt, 1e-3) else 0
	team.y = info.ground.Y
	-- zwei Stufen: die Drachen ziehen in die Kurve, Hals und Schwanz folgen weich
	team.bend += (math.clamp(info.turn * 0.2, -0.42, 0.42) - team.bend) * k
	team.steer = (team.steer or 0) + (team.bend - (team.steer or 0)) * (1 - math.exp(-7 * dt))
	team.amount += (math.clamp(info.speed / 40 + math.max(rise, 0) / 14, 0, 1) - team.amount) * k
	team.pitch += (math.clamp(rise * 0.03, -0.3, 0.3) - team.pitch) * k
	local base = model.PrimaryPart.CFrame * A(0, team.bend, 0)
	-- gelandet: waagrecht vor dem Schlitten, jeder Drache auf seinem eigenen Boden
	local walk = info.walk or 0
	local level = nil
	if walk > 0 then
		local ahead = V(base.LookVector.X, 0, base.LookVector.Z)
		level = CFrame.lookAlong(base.Position, if ahead.Magnitude > 0.01 then ahead.Unit else V(0, 0, -1))
		-- 22.12.2026: vor Wänden und in engen Gängen rücken die Drachen zum Schlitten, statt hineinzulaufen
		if now >= (team.nextRoom or 0) then
			team.nextRoom = now + (if info.own then 0.1 else 0.25)
			local dir, right = level.LookVector, level.RightVector
			local foot = V(level.X, info.ground.Y, level.Z)
			local function room(from)
				return math.clamp(info.free(from, dir, TEAM.forward + HALF) - HALF, NEAR, TEAM.forward)
			end
			local middle = room(foot)
			for _, d in team.dragons do
				local side = right * d.side
				d.goWide = math.clamp(info.free(foot, side, TEAM.side + 1.6) - 1.6, 1.7, TEAM.side)
				d.goFar = math.min(middle, room(foot + side * d.goWide))
			end
		end
	end
	for _, d in team.dragons do
		-- der innere Drache schlägt ruhiger und taucht ab, der äussere holt aus und steigt
		local outer = d.side * team.bend
		local dip = DragonSleigh.flap(d.model, d.flap, dt, math.clamp(team.amount + outer * 0.6, 0, 1), team.steer)
		local sway = math.sin(now * 0.9 + d.side) * 0.25
		local target = base * at(d.side * TEAM.side + sway, TEAM.lift + dip + team.pitch * 4 + outer * 1.8, -TEAM.forward - outer * 1.6)
			* A(team.pitch, team.steer * 0.35, team.bend * 0.95)
		if level then
			local near = 1 - math.exp(-7 * dt)
			d.wide = (d.wide or TEAM.side) + (d.goWide - (d.wide or TEAM.side)) * near
			d.far = (d.far or TEAM.forward) + (d.goFar - (d.far or TEAM.forward)) * near
			local spot = (level * at(d.side * d.wide, 0, -d.far - outer * 1.6)).Position
			-- eigene Rampe über die Stufen; gesucht wird dort, wo er nach der Steigung des Schlittens stehen müsste
			local guess = info.ground.Y + info.tilt * d.far
			local floor, tilt = info.ramp(d, V(spot.X, if d.y and math.abs(d.y - guess) < 9 then d.y else guess, spot.Z), level.LookVector)
			local goal = floor or guess
			d.y = if d.y and math.abs(d.y - goal) < 8 then d.y + (goal - d.y) * (1 - math.exp(-25 * dt)) else goal
			d.tilt = (d.tilt or 0) + ((if floor then tilt else info.tilt) - (d.tilt or 0)) * (1 - math.exp(-14 * dt))
			-- kein Boden unter ihm (Kante, schmale Brücke): dieser Drache fliegt weiter
			d.stand = (d.stand or 1) + ((if floor then 1 else 0) - (d.stand or 1)) * (1 - math.exp(-8 * dt))
			local on = walk * d.stand
			local hop, nick = DragonSleigh.walk(d.model, d.flap, dt, on, info.speed, team.steer)
			-- Pfoten liegen 0,13 über dem Nullpunkt des Modells
			local stand = CFrame.lookAlong(V(spot.X, d.y - 0.13 + hop, spot.Z), level.LookVector + V(0, d.tilt, 0))
			target = target:Lerp(stand * A(nick, team.steer * 0.35, 0), on)
			d.walked = true
		elseif d.walked then
			-- wieder in der Luft: Beine anziehen
			d.walked, d.y, d.track, d.tilt, d.stand = false, nil, nil, nil, nil
			for name, deg in TUCK do
				local j = d.flap.motors[name]
				if j then
					j.Transform = A(rad(deg), 0, 0)
				end
			end
		end
		d.model.PrimaryPart.CFrame = target
	end
	for _, update in team.reins do
		update(now)
	end
	local moving = info.speed > 5
	if moving ~= team.moving then
		team.moving = moving
		for _, e in team.emitters do
			e.Enabled = moving
		end
	end
end

---------------------------------------------------------------------------
-- Schaubild
---------------------------------------------------------------------------
--- Pose fest einbacken: Gelenke rechnen im Shop-Bild (ViewportFrame) und im Editor nicht. Danach ist der Drache starr.
function DragonSleigh.freeze(model)
	local links, placed = {}, {}
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") and j.Part0 and j.Part1 then
			links[j.Part0] = links[j.Part0] or {}
			table.insert(links[j.Part0], j)
		end
	end
	local function walk(part, cf)
		placed[part] = cf
		for _, j in links[part] or {} do
			if not placed[j.Part1] then
				walk(j.Part1, cf * j.C0 * (if j:IsA("Motor6D") then j.Transform else CFrame.identity) * j.C1:Inverse())
			end
		end
	end
	walk(model.PrimaryPart, model.PrimaryPart.CFrame)
	for _, list in links do
		for _, j in list do
			j:Destroy()
		end
	end
	for part, cf in placed do
		part.Anchored = true
		part.CFrame = cf
	end
	return model
end

function DragonSleigh.display(low)
	local m = Instance.new("Model")
	m.Name = "DragonSleighDisplay"
	local sleigh = DragonSleigh.build({ low = low })
	sleigh.Parent = m
	m.PrimaryPart = sleigh.PrimaryPart
	for _, side in { -1, 1 } do
		local dragon = DragonSleigh.dragon(if low then "lite" else "full")
		dragon.PrimaryPart.CFrame = at(side * DragonSleigh.TEAM.side, DragonSleigh.TEAM.lift, -DragonSleigh.TEAM.forward)
		dragon.Parent = m
		DragonSleigh.flap(dragon, { phase = 3.6 + side * 0.5 }, 0, 1)
		DragonSleigh.freeze(dragon)
		if not low then
			DragonSleigh.reins(sleigh, dragon, side, m)(0)
		end
	end
	return m
end

return DragonSleigh
