--!strict
--[[
	LobbyDetail/Portals – Zeitalter-Portal und Park-Portal (Stufe B, 08.12.2026; neues Zeitalter-Portal 09.12.2026).

	Zeitalter-Portal (Zone "AgePortal", Prompt-Attribut LobbyAction = "AgeTravel", Zonen-Attribut TargetAge),
	nach Skizze des Nutzers ein 3D-Gerüst statt des flachen Steinrings:
	  Runder Sockel aus drei Stufen (MeshSlot AgePortalBase) mit Leucht-Ring auf der Platte. 3 gebogene Rippen
	  (Model PortalRibs, MeshSlot AgePortalRibs) laufen von einer gemeinsamen Spitze im Bogen zu den Füssen auf der
	  Platte (120° versetzt, Bézier-Kurve aus Map.ring.curve). Jede Rippe: gerade Stein-Stücke (verjüngt nach oben),
	  Metall-Bänder an den Gelenken, Leuchtsteine aussen und innen (pulsieren), Fuss-Block mit Sporn nach aussen.
	  Krone an der Spitze: Kragen, Kappe, Juwel mit Licht, Dorn.
	  In der Mitte schwebt das Portal als Kugel: "Plane" (Vertrag, Neon-Kugel, Contracts.portalCore "sphere") mit
	  Kugeln (Tag LobbySwirl), Innenkugel, hellem Kern mit Funkeln, 3 Spiral-Arme auf der Oberfläche (Model
	  SwirlArms, Fx "Spin" mit Axis = "Y": der Client dreht sie um die senkrechte Achse), unsichtbare Hülle
	  "SwirlFx" mit Sog-Partikeln nach innen, Licht und optional Brummen (Look.sounds.portalHum).
	  Sperre (Attribut LockVisual): rote Energie-Hülle (ForceField) um die Kugel, 3 rote Projektor-Knoten an den
	  Rippen mit Strahl zur Hülle, Schild "Gesperrt" mit Anforderung auf der niedrigen Steintafel vorne am Sockel
	  (verdeckt die Kugel vom Spawn aus nicht). Kugel-Teile tragen LockDim. Das Zonen-Model trägt Fx = "Portal":
	  LobbyFxController blendet die Sperre pro Spieler aus (Spieler-Attribut NextAgeOpen = true im eigenen
	  Zeitalter) und dimmt sonst Kugel, Partikel und Licht. Die Sperre selbst prüft der Server (Travel).
	  Farben: Kugel `st.col.portal`, Leuchtsteine `st.col.portalGlow` (Theme-Schlüssel portal / portalGlow, sonst
	  Look.portal.colors). Innenkugel dunkler (Richtung colors.deep) für Tiefe, Kern weiss.
Park-Portal (Zone "Park"): kleines, ruhiges Oval mit Moos und Leuchtsteinen, Wasser-Strudel mit 2 langsamen
	  Armen und Schwebe-Partikeln, Wegweiser am Durchgang in der Westmauer.
Masse: Config/Map.luau ring, parkRing. Aussehen: Config/MapLook/Lobby.luau portal, parkPortal, emitters, text.
Python-Port: tools/mapview/detail_lobby.py (age_portal, rib_profile, sphere_arm_points, park_portal).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look
local WHITE, BLACK = Kit.WHITE, Kit.BLACK
local NEON = Kit.NEON

local Portals = {}

local CollectionService = game:GetService("CollectionService")

local V3 = Vector3.new

--- Punkte eines Spiral-Arms (lokal x, y um die Mitte), von Radius r0 bis r1, Drehung `turn` Grad.
local function armPoints(nArms: number, nSeg: number, r0: number, r1: number, turn: number, kArm: number): { Vector2 }
	local pts = {}
	for i = 0, nSeg do
		local t = i / nSeg
		local a = kArm * 2 * math.pi / nArms + math.rad(turn) * t
		local r = r0 + (r1 - r0) * t
		table.insert(pts, Vector2.new(math.cos(a) * r, math.sin(a) * r))
	end
	return pts
end

--- Kubische Bézier-Kurve in der Ebene bei t (0..1).
local function bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: number): Vector2
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

--[[
	Profil einer Rippe (X = Abstand von der Achse, Y = Höhe über dem Boden) vom Fuss (footRadius, Oberkante Platte)
	zur Spitze (0, apex): ribSegments + 1 Punkte. Python: detail_lobby.rib_profile.
]]
local function ribProfile(r: any): { Vector2 }
	local baseTop = #r.base * r.baseStep
	local fr = r.footRadius
	local h = r.apex - baseTop
	local c1, c2 = r.curve[1], r.curve[2]
	local p0 = Vector2.new(fr, baseTop)
	local p1 = Vector2.new(fr * c1[1], baseTop + h * c1[2])
	local p2 = Vector2.new(fr * c2[1], baseTop + h * c2[2])
	local p3 = Vector2.new(0, r.apex)
	local n = math.floor(r.ribSegments)
	local pts = {}
	for i = 0, n do
		table.insert(pts, bezier(p0, p1, p2, p3, i / n))
	end
	return pts
end

--[[
	Punkte eines Spiral-Arms auf einer Kugel (Radius R, um die Mitte): vom oberen zum unteren Bereich (Polwinkel
	18°..162°), Drehung `turn` Grad um die senkrechte Achse. Python: detail_lobby.sphere_arm_points.
]]
local function sphereArmPoints(nArms: number, nSeg: number, radius: number, turn: number, kArm: number): { Vector3 }
	local pts = {}
	for i = 0, nSeg do
		local s = i / nSeg
		local theta = math.pi * (0.1 + 0.8 * s)
		local phi = kArm * 2 * math.pi / nArms + math.rad(turn) * s
		table.insert(pts, V3(radius * math.sin(theta) * math.cos(phi), radius * math.cos(theta), radius * math.sin(theta) * math.sin(phi)))
	end
	return pts
end

local function lockDim(part: Instance?)
	if part then
		part:SetAttribute("LockDim", true)
	end
end

local function lockVisual(part: Instance)
	part:SetAttribute("LockVisual", true)
end

--- Optionaler Klang an einem Teil (Look.sounds; leere ID = stumm).
local function sound(part: BasePart, key: string)
	local def = Look.sounds[key]
	if def == nil or type(def.id) ~= "string" or def.id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.Name = key
	s.SoundId = def.id
	s.Volume = def.volume or 0.5
	s.RollOffMaxDistance = def.distance or 60
	s.Looped = true
	s:SetAttribute("BaseVolume", s.Volume)
	s.Parent = part
end

---------------------------------------------------------------------------
-- Zeitalter-Portal
---------------------------------------------------------------------------

type Seg = { cf: CFrame, w: number, h: number, len: number }

function Portals.agePortal(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local r = cfg.ring
	local lp = Look.portal
	local lt = Look.text
	local pc = lp.colors
	local col, mat = st.col, st.mat
	local bo = cfg.blockout
	local ages = cfg.ages
	local nextAge = ages[rc.ageIndex + 1]
	local model, c = Kit.zoneFor(rc, def, parent, { TargetAge = if nextAge then nextAge.id else "" })
	local portalCol: Color3 = col.portal
	local runeCol: Color3 = col.portalGlow
	local stoneCol: Color3 = col.ring
	local metalCol: Color3 = col.metal:Lerp(pc.band, 0.6)
	local step: number = r.baseStep
	local baseTop = #r.base * step
	local sy: number = r.sphereY
	local center = V3(0, sy, 0)

	-- Sockel: drei runde Stufen, Leucht-Ring auf der Platte (Neon-Scheibe unter einer Steinscheibe)
	local shades = { col.stoneLight, col.stone:Lerp(WHITE, 0.15), col.stone }
	for i, d in r.base do
		local dais = Kit.cylY(c, "Dais" .. tostring(i), 0, (i - 1) * step, i * step, 0, d, shades[i] or col.stone, Kit.solid(mat.stone))
		if i == 1 then
			Kit.slot(dais, "AgePortalBase")
		end
	end
	-- 12.12.2026 (Wunsch des Nutzers: Qualität wie die Fusions-Maschine, weniger grelles Leuchten): Riffelblech-Bänder
	-- an den Stufen, Leucht-Ring als eingelassener Kristall (Glas) statt Neon-Scheibe, Nieten im Ring.
	for i, d in r.base do
		Kit.cylY(c, "DaisBand" .. tostring(i), 0, (i - 1) * step + 0.3, i * step - 0.3, 0, d + 0.35, metalCol:Lerp(BLACK, 0.35), Kit.deco(Enum.Material.DiamondPlate))
	end
	local gr = lp.glowRing
	Kit.cylY(c, "BaseGlow", 0, baseTop, baseTop + 0.12, 0, gr[1], portalCol:Lerp(BLACK, 0.2), Kit.deco(Enum.Material.Glass, { transparency = 0.15 }))
	Kit.cylY(c, "BaseInner", 0, baseTop, baseTop + 0.25, 0, gr[2], col.stoneLight, Kit.solid(mat.stone, { shadow = false }))
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local rr = (gr[1] + gr[2]) / 4
		Kit.ball(c, "BaseRivet", V3(math.cos(a) * rr, baseTop + 0.15, math.sin(a) * rr), 0.55, metalCol, Kit.deco(Enum.Material.Metal))
	end

	-- Rippen: Fuss mit Sporn, Stein-Stücke, Metall-Bänder, Leuchtsteine
	local prof = ribProfile(r)
	local n = #prof - 1
	local nRibs = math.floor(r.ribs)
	local w0, h0 = r.ribSize[1], r.ribSize[2]
	local taper: number = r.ribTaper
	local fo, sp, rs = lp.foot, lp.spur, lp.runeSize
	local ribModel = Kit.model(model, "PortalRibs", "AgePortalRibs")
	local rctx = Blocks.sub(c, ribModel)
	-- Gelenk für die Projektor-Knoten der Sperre: Höhe am nächsten zur Kugel-Mitte
	local lockJoint = 1
	for j = 1, n - 1 do
		if math.abs(prof[j + 1].Y - sy) < math.abs(prof[lockJoint + 1].Y - sy) then
			lockJoint = j
		end
	end
	local nodes: { CFrame } = {}
	for k = 0, nRibs - 1 do
		local psi = math.rad(r.ribYaw + k * 360 / nRibs)
		local dx, dz = math.sin(psi), -math.cos(psi)
		local function at(i: number): Vector3
			local p = prof[i + 1]
			return V3(dx * p.X, p.Y, dz * p.X)
		end
		-- Fuss-Block auf der Platte, Sporn nach aussen (Keil: hoch an der Rippe, lokal -Z = nach aussen)
		local footCf = CFrame.new(dx * r.footRadius, 0, dz * r.footRadius) * CFrame.Angles(0, -psi, 0)
		Blocks.part(rctx, "RibFoot", footCf * CFrame.new(0, baseTop + fo[2] / 2, 0), V3(fo[1], fo[2], fo[3]), col.stoneDark, Kit.solid(mat.stone))
		Kit.wedge(rctx, "RibSpur", footCf * CFrame.new(0, baseTop - step + sp[2] / 2, -(fo[3] / 2 + sp[3] / 2)), V3(sp[1], sp[2], sp[3]), col.stoneDark, Kit.solid(mat.stone))
		-- Stein-Stücke (an den Gelenken überlappend, oben schmaler). Lokal X = quer, Y = aussen, -Z = Richtung Spitze.
		local segs: { Seg } = {}
		local ov: number = lp.overlap
		for i = 1, n do
			local a, b = at(i - 1), at(i)
			local dir = (b - a).Unit
			local kk = 1 - (1 - taper) * (i - 0.5) / n
			local w, h = w0 * kk, h0 * kk
			local a2 = a - dir * (ov / 2)
			local b2 = if i == n then b else b + dir * (ov / 2)
			local len = (b2 - a2).Magnitude
			local cf = CFrame.lookAt((a2 + b2) / 2, b2)
			Blocks.part(rctx, "Rib", cf, V3(w, h, len), stoneCol, Kit.solid(mat.rock))
			segs[i] = { cf = cf, w = w, h = h, len = len }
		end
		-- Metall-Bänder an jedem bandEvery-ten Gelenk
		for j = 1, n - 1 do
			if j % lp.bandEvery == 0 then
				local s0, s1 = segs[j], segs[j + 1]
				local p = at(j)
				local dir = (s0.cf.LookVector + s1.cf.LookVector).Unit
				local bw = math.max(s0.w, s1.w) + lp.band
				local bh = math.max(s0.h, s1.h) + lp.band
				local bandCf = CFrame.lookAt(p, p + dir)
				Blocks.part(rctx, "RibBand", bandCf, V3(bw, bh, lp.bandLength), metalCol, Kit.deco(Enum.Material.DiamondPlate))
				-- 12.12.2026: Nieten aussen und an den Seiten des Bands
				for _, off in { V3(0, bh / 2, 0), V3(bw / 2, 0, 0), V3(-bw / 2, 0, 0) } do
					Kit.ball(rctx, "BandRivet", (bandCf * CFrame.new(off)).Position, 0.45, metalCol:Lerp(WHITE, 0.25), Kit.deco(Enum.Material.Metal))
				end
			end
		end
		-- Leuchtsteine aussen und innen auf jedem runeEvery-ten Stück (nicht auf dem obersten)
		for i = 1, n - 1 do
			if (i - 1) % lp.runeEvery == 0 then
				local s = segs[i]
				for _, side in { 1, -1 } do
					-- 12.12.2026: Kristall (Glas) in Metall-Fassung mit kleinem Leucht-Kern statt flacher Neon-Platte
					local runeCf = s.cf * CFrame.new(0, side * (s.h / 2 + rs[2] / 2 - 0.05), 0)
					Blocks.part(rctx, "RibRuneSeat", runeCf * CFrame.new(0, -side * 0.08, 0), V3(s.w * rs[1] + 0.35, rs[2], s.len * rs[3] + 0.35), metalCol:Lerp(BLACK, 0.3), Kit.deco(Enum.Material.Metal))
					Blocks.part(rctx, "RibRune", runeCf * CFrame.new(0, side * 0.12, 0), V3(s.w * rs[1], rs[2] + 0.1, s.len * rs[3]), runeCol:Lerp(BLACK, 0.15), Kit.deco(Enum.Material.Glass, { transparency = 0.2 }))
					local rune = Blocks.part(rctx, "RibRuneCore", runeCf * CFrame.new(0, side * 0.12, 0), V3(s.w * rs[1] * 0.45, rs[2] * 0.6, s.len * rs[3] * 0.45), runeCol, Kit.deco(NEON, { transparency = 0.35 }))
					Kit.fx(rune, "Pulse", { Phase = k * 0.5 + i * 0.3 })
				end
			end
		end
		-- Projektor-Knoten (Sperre) innen am Gelenk lockJoint, Blick zur Kugel-Mitte
		local hj = math.max(segs[lockJoint].h, segs[lockJoint + 1].h)
		local np = at(lockJoint) - V3(dx, 0, dz) * (hj / 2 + lp.lockNode[3] / 2)
		table.insert(nodes, CFrame.lookAt(np, center))
	end

	-- Krone an der Spitze: Kragen, Kappe, Juwel mit Licht, Dorn
	local cr = lp.crown
	local ap: number = r.apex
	Kit.cylY(c, "CrownCollar", 0, ap - cr.collarHeight, ap + 0.5, 0, cr.collar, metalCol, Kit.solid(mat.metal))
	Kit.ball(c, "CrownCap", V3(0, ap + 0.5, 0), cr.cap, stoneCol, Kit.solid(mat.rock))
	local gemY = ap + 0.5 + cr.cap / 2 - 0.4 + cr.gem / 2
	-- 12.12.2026: Juwel als Glas-Schale mit kleinerem Leucht-Kern
	Kit.ball(c, "CrownGemShell", V3(0, gemY, 0), cr.gem + 0.5, portalCol:Lerp(BLACK, 0.1), Kit.deco(Enum.Material.Glass, { transparency = 0.25 }))
	local gem = Kit.ball(c, "CrownGem", V3(0, gemY, 0), cr.gem * 0.6, portalCol, Kit.deco(NEON, { transparency = 0.2 }))
	Kit.fx(gem, "Pulse", { Phase = 0.9 })
	Kit.light(gem, portalCol, 20, 1)
	Kit.cylY(c, "CrownSpike", 0, gemY + cr.gem / 2 - 0.3, gemY + cr.gem / 2 + cr.spikeLength, 0, cr.spike, metalCol, Kit.deco(mat.metal))

	-- Kugel: Plane (Vertrag) mit Kugeln, Innenkugel, Kern, Spiral-Arme, Sog-Hülle
	local plane = Contracts.portalCore(rc, c, portalCol, {
		shape = "sphere",
		width = r.sphere,
		height = r.sphere,
		centerY = sy,
		swirlCount = r.swirlCount,
		swirlSize = r.swirlSize,
		orbRadius = r.orbRadius,
		transparency = 0.4,
	})
	lockDim(plane)
	-- 12.12.2026 (Wunsch des Nutzers: leuchtet zu komisch): Hülle als getöntes Glas statt Neon, Licht schwächer
	plane.Material = Enum.Material.Glass
	plane.Transparency = 0.12 -- 12.12.2026: weniger durchsichtig (Wunsch des Nutzers, vorher 0,5)
	local planeLight = plane:FindFirstChildWhichIsA("Light")
	if planeLight then
		planeLight.Brightness *= 0.6
	end
	for i = 1, r.swirlCount do
		lockDim(model:FindFirstChild("Swirl" .. tostring(i)))
	end
	-- Innenkugel ohne Neon (dunkler Schlund), halb durchsichtig: der helle Kern scheint durch
	lockDim(Kit.ball(c, "SwirlInner", center, r.sphere * lp.inner, portalCol:Lerp(pc.deep, lp.innerDeep), Kit.deco(Enum.Material.SmoothPlastic, { transparency = lp.innerTransparency })))
	local core = Kit.ball(c, "SwirlCore", center, r.sphere * lp.core * 0.75, pc.core:Lerp(portalCol, 0.35), Kit.deco(NEON, { transparency = 0.25 })) -- 12.12.2026: kleiner, getönt
	lockDim(core)
	Kit.emitter(core, "portalCore")
	local arms = Kit.model(model, "SwirlArms")
	local actx = Blocks.sub(c, arms)
	local na, ns = math.floor(lp.arms), math.floor(lp.armSegments)
	local armCol = portalCol:Lerp(pc.arm, 0.7)
	for k = 0, na - 1 do
		local pts = sphereArmPoints(na, ns, r.sphere / 2 + lp.armLift, lp.armTurn, k)
		for i = 1, ns do
			local a, b = center + pts[i], center + pts[i + 1]
			local mid = (a + b) / 2
			local w = lp.armWidth * (0.45 + 0.55 * math.sin(math.pi * (i - 0.5) / ns))
			-- Band liegt flach auf der Kugel: lokal Y zeigt von der Mitte weg
			local arm = Blocks.part(actx, "SwirlArm", CFrame.lookAt(mid, b, mid - center), V3(w, 0.3, (b - a).Magnitude), armCol, Kit.deco(NEON, { transparency = 0.5 })) -- 12.12.2026: durchsichtiger (vorher 0,15)
			lockDim(arm)
		end
	end
	arms.WorldPivot = c.origin * CFrame.new(0, sy, 0)
	Kit.fx(arms, "Spin", { Speed = Look.fx.swirlSpeed, Axis = "Y" })
	local fxPart = Kit.ball(c, "SwirlFx", center, r.sphere + lp.suckExtra, portalCol, { transparency = 1, collide = false, shadow = false })
	Kit.emitter(fxPart, "portalSuck")
	Kit.light(fxPart, portalCol, 40, 0.9) -- 12.12.2026: schwächer (vorher 1,6)
	sound(fxPart, "portalHum")

	-- Sperre (LockVisual): rote Energie-Hülle, Projektor-Knoten mit Strahl, Schild
	-- STUDIO-TEST: ForceField-Hülle sichtbar genug? Sonst Material Neon mit ring.barrier.transparency.
	local barrierD = r.sphere + r.barrier.extra
	local barrier = Kit.ball(c, "LockBarrier", center, barrierD, bo.locked, Kit.deco(Enum.Material.ForceField, { transparency = r.barrier.transparency }))
	lockVisual(barrier)
	local ln = lp.lockNode
	for _, ncf in nodes do
		lockVisual(Blocks.part(c, "LockNode", ncf, V3(ln[1], ln[2], ln[3]), bo.locked, Kit.deco(NEON)))
		local np = ncf.Position
		local toC = (center - np).Unit
		local ray = Kit.beam(c, "LockRay", np + toC * (ln[3] / 2), center - toC * (barrierD / 2), lp.lockRay, lp.lockRay, bo.locked, Kit.deco(NEON, { transparency = 0.25 }))
		lockVisual(ray)
	end
	local sl = lp.stele
	local zs = lp.steleZ
	local target: string = if nextAge then nextAge.name else rc.age.name
	local stele = Blocks.sign(c, "Stele", CFrame.new(0, baseTop + sl[2] / 2, zs), V3(sl[1], sl[2], sl[3]), col.stoneLight, {
		Kit.line(if nextAge then lt.portalNext else lt.portalLast, WHITE, 0.8),
		Kit.line(string.upper(target), col.accent, 1.4, "LuckiestGuy"),
	}, WHITE, 24)
	stele.Material = mat.stone
	Kit.slot(stele, "PortalStele")
	local first: string = ages[1].name
	local hint = if nextAge then cfg.fill(lt.lockHint, { age = nextAge.name }) else cfg.fill(lt.lastHint, { first = first })
	local lockSign = Blocks.sign(c, "LockSign", CFrame.new(0, baseTop + sl[2] / 2, zs - sl[3] / 2 - 0.15), V3(sl[1] - 0.6, sl[2] - 0.4, 0.2), Look.colors.lockSign, {
		Kit.line(if nextAge then string.upper(lt.lockTitle) else string.upper(lt.portalLast), bo.locked, 1.2, "LuckiestGuy"),
		Kit.line(hint, WHITE, 0.9),
	}, WHITE, 24)
	Kit.decoSign(lockSign)
	lockVisual(lockSign)
	lockSign:SetAttribute("HintLine", "Line2")

	-- STUDIO-TEST: Prompt vor dem Sockel erreichbar (14 Studs), Name über der Krone vom Spawn aus lesbar?
	local subtitle = if nextAge then cfg.fill(cfg.text.agePortalNext, { age = nextAge.name }) else cfg.text.agePortalLast
	local anchor = Contracts.finishZone(rc, model, c, V3(0, 3, -(r.base[1] / 2 + 3)), V3(0, def.height + cfg.labels.above, 0), subtitle)
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "AgeTravel")
		-- 12.12.2026 (Wunsch des Nutzers): kein "Reisen"-Knopf mehr, man läuft in die Kugel (TravelTrigger unten)
		if prompt:IsA("ProximityPrompt") then
			prompt.Enabled = false
		end
	end
	-- Unsichtbare Kugel in der Portal-Kugel: Hineinlaufen reist (MapService/Travel, Tag AgeTravelTrigger)
	local trigger = Kit.ball(c, "TravelTrigger", center, r.sphere - 1, portalCol, { transparency = 1, collide = false, shadow = false })
	trigger.CanTouch = true
	trigger.CanQuery = false
	CollectionService:AddTag(trigger, "AgeTravelTrigger")
	Kit.fx(model, "Portal")
end

---------------------------------------------------------------------------
-- Park-Portal
---------------------------------------------------------------------------

function Portals.parkPortal(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	--[[
		Park-Portal (14.12.2026, Wunsch des Nutzers: rund, schön, im Stil des Spiels). Kleiner Bruder des
		Zeitalter-Portals, aus denselben Bauteilen:
		  Sockel: zwei runde Stufen mit Riffelblech-Bändern, eingelassener Kristall-Ring (Glas) mit Nieten.
		  Ring: Stein-Segmente (Farbe col.ring, Material rock) wie die Rippen, Metall-Bänder (Riffelblech) mit Nieten
		  alle 45°, dazwischen Kristalle (Glas) in Metall-Fassung mit kleinem Leucht-Kern, vorn und hinten.
		  Innen ein dunkler Metall-Rand, unten eine Stein-Wiege mit Spornen, oben eine Krone mit Juwel.
		  Scheibe: getöntes Glas (kein grelles Neon), dunklere Innenscheibe, kleiner Kern, 2 durchsichtige Arme.
		Zeitalter-Farben aus dem Theme (portal, portalGlow). Kleine Akzente: Jura Moos an der Wiege, Eiszeit Schnee
		auf Krone und Wiege.
	]]
	local cfg = rc.config
	local pr = cfg.parkRing
	local lp = Look.parkPortal
	local pc = Look.portal.colors
	local col, mat = st.col, st.mat
	local ageId: string = rc.age and rc.age.id or "Trias"
	local portalCol: Color3 = col.portal or cfg.stationColors.Park
	local runeCol: Color3 = col.portalGlow or portalCol
	local stoneCol: Color3 = col.ring or col.stone
	local metalCol: Color3 = col.metal:Lerp(pc.band, 0.6)
	local darkMetal = metalCol:Lerp(BLACK, 0.35)
	local model, c = Kit.zoneFor(rc, def, parent)

	-- Sockel: zwei runde Stufen, Riffelblech-Bänder, Kristall-Ring mit Nieten
	local step = 0.8
	local steps = { pr.width + 7, pr.width + 3.5 }
	local shades = { col.stoneLight, col.stone:Lerp(WHITE, 0.15) }
	for i, d in steps do
		Kit.cylY(c, "Dais" .. tostring(i), 0, (i - 1) * step, i * step, 0, d, shades[i], Kit.solid(mat.stone))
		Kit.cylY(c, "DaisBand" .. tostring(i), 0, (i - 1) * step + 0.25, i * step - 0.25, 0, d + 0.3, darkMetal, Kit.deco(Enum.Material.DiamondPlate))
	end
	local baseTop = #steps * step
	local g1, g2 = steps[2] - 1.2, steps[2] - 2.6
	Kit.cylY(c, "BaseGlow", 0, baseTop, baseTop + 0.1, 0, g1, portalCol:Lerp(BLACK, 0.2), Kit.deco(Enum.Material.Glass, { transparency = 0.15 }))
	Kit.cylY(c, "BaseInner", 0, baseTop, baseTop + 0.2, 0, g2, col.stoneLight, Kit.solid(mat.stone, { shadow = false }))
	for i = 0, 9 do
		local a = math.rad(i * 36 + 18)
		local rr = (g1 + g2) / 4
		Kit.ball(c, "BaseRivet", V3(math.cos(a) * rr, baseTop + 0.12, math.sin(a) * rr), 0.45, metalCol, Kit.deco(Enum.Material.Metal))
	end

	-- Ring aus Stein-Segmenten (lokal X = radial, Y = Tiefe, Z = entlang des Rings)
	local R = pr.width / 2
	local thick, depth = pr.thickness, pr.depth
	local ra = R - thick / 2
	local centerY = baseTop + R + 1.2
	local n = 16
	local ringModel = Kit.model(model, "PortalRing", "ParkPortalRing")
	local rctx = Blocks.sub(c, ringModel)
	local function at(a: number, r: number?): Vector3
		local rr = r or ra
		return V3(math.cos(a) * rr, centerY + math.sin(a) * rr, 0)
	end
	local segLen = 2 * math.pi * ra / n
	for i = 0, n - 1 do
		local a0, a1 = i * 2 * math.pi / n, (i + 1) * 2 * math.pi / n
		local p0, p1 = at(a0), at(a1)
		local mid = (p0 + p1) / 2
		local cf = CFrame.lookAt(mid, p1, V3(0, 0, 1))
		Blocks.part(rctx, "Ring", cf, V3(thick, depth, segLen + 0.35), stoneCol, Kit.solid(mat.rock))
		-- Kristalle in der Mitte jedes zweiten Segments (zwischen den Bändern), vorn und hinten
		if i % 2 == 1 and not (i == 11 or i == 12) then
			for _, side in { 1, -1 } do
				-- Raute (45° gedreht) wie ein geschliffener Kristall
				local q = math.min(thick * 0.5, segLen * 0.42)
				local seatCf = cf * CFrame.new(0, side * (depth / 2 + 0.1), 0) * CFrame.Angles(0, math.rad(45), 0)
				Blocks.part(rctx, "RingRuneSeat", seatCf, V3(q + 0.35, 0.25, q + 0.35), darkMetal, Kit.deco(Enum.Material.Metal))
				Blocks.part(rctx, "RingRune", seatCf * CFrame.new(0, side * 0.12, 0), V3(q, 0.3, q), runeCol:Lerp(BLACK, 0.15), Kit.deco(Enum.Material.Glass, { transparency = 0.2 }))
				local core = Blocks.part(rctx, "RingRuneCore", seatCf * CFrame.new(0, side * 0.16, 0), V3(q * 0.4, 0.24, q * 0.4), runeCol, Kit.deco(NEON, { transparency = 0.4 }))
				Kit.fx(core, "Pulse", { Phase = i * 0.35 })
			end
		end
	end
	-- Metall-Bänder mit Nieten alle 45° (nicht unten an der Wiege)
	for j = 0, 7 do
		local a = j * math.pi / 4
		if j ~= 6 then
			local p = at(a)
			local tangent = V3(-math.sin(a), math.cos(a), 0)
			local bandCf = CFrame.lookAt(p, p + tangent, V3(0, 0, 1))
			local bw, bh = thick + 0.4, depth + 0.4
			Blocks.part(rctx, "RingBand", bandCf, V3(bw, bh, 0.9), metalCol, Kit.deco(Enum.Material.DiamondPlate))
			for _, off in { V3(bw * 0.25, bh / 2, 0), V3(-bw * 0.25, bh / 2, 0), V3(bw * 0.25, -bh / 2, 0), V3(-bw * 0.25, -bh / 2, 0), V3(bw / 2, 0, 0) } do
				Kit.ball(rctx, "BandRivet", (bandCf * CFrame.new(off)).Position, 0.38, metalCol:Lerp(WHITE, 0.25), Kit.deco(Enum.Material.Metal))
			end
		end
	end
	-- dunkler Metall-Rand innen und feiner Kristall-Saum
	local lipR = ra - thick / 2 - 0.15
	Blocks.ring(rctx, "RingLip", centerY, lipR, lipR, 0.5, depth - 0.3, 24, darkMetal, Kit.deco(Enum.Material.DiamondPlate))
	Blocks.ring(rctx, "RingGlow", centerY, lipR - 0.35, lipR - 0.35, 0.22, depth - 0.8, 24, runeCol:Lerp(BLACK, 0.1), Kit.deco(Enum.Material.Glass, { transparency = 0.25 }))

	-- Stein-Wiege unten mit zwei Spornen und Metall-Band
	local bottom = centerY - R
	local cradleH = bottom - baseTop + thick * 0.6
	Blocks.part(c, "Cradle", CFrame.new(0, baseTop + cradleH / 2, 0), V3(5.2, cradleH, depth + 0.9), col.stoneDark, Kit.solid(mat.stone))
	Blocks.part(c, "CradleBand", CFrame.new(0, baseTop + cradleH * 0.55, 0), V3(5.5, 0.7, depth + 1.2), metalCol, Kit.deco(Enum.Material.DiamondPlate))
	for _, sx in { 1, -1 } do
		Kit.wedge(c, "CradleSpur", CFrame.new(sx * 3.6, baseTop + 1.1, 0) * CFrame.Angles(0, sx * math.pi / 2, 0), V3(depth + 0.6, 2.2, 2), col.stoneDark, Kit.solid(mat.stone))
	end

	-- Krone oben: Kragen, Kappe, Juwel (Glas-Schale, kleiner Leucht-Kern) mit Licht
	local top = centerY + R
	Kit.cylY(c, "CrownCollar", 0, top - 0.6, top + 0.4, 0, depth + 0.6, metalCol, Kit.solid(mat.metal))
	Kit.ball(c, "CrownCap", V3(0, top + 0.5, 0), 2.4, stoneCol, Kit.solid(mat.rock))
	local gemY = top + 1.9
	Kit.ball(c, "CrownGemShell", V3(0, gemY, 0), 1.7, portalCol:Lerp(BLACK, 0.1), Kit.deco(Enum.Material.Glass, { transparency = 0.25 }))
	local gem = Kit.ball(c, "CrownGem", V3(0, gemY, 0), 0.9, portalCol, Kit.deco(NEON, { transparency = 0.2 }))
	Kit.fx(gem, "Pulse", { Phase = 0.9 })
	Kit.light(gem, portalCol, 14, 0.8)
	Kit.cylY(c, "CrownSpike", 0, gemY + 0.6, gemY + 1.6, 0, 0.35, metalCol, Kit.deco(mat.metal))

	-- Akzente je Zeitalter (dezent)
	if ageId == "Jura" then
		for _, m in { { -2.4, 1.1 }, { 2.3, 0.9 }, { -1.2, 0.7 } } do
			Kit.ball(c, "Moss", V3(m[1], baseTop + cradleH - 0.2, -((depth + 0.9) / 2 - 0.2)), m[2] * 1.6, col.foliage, Kit.deco(mat.foliage))
		end
	elseif ageId == "Eiszeit" then
		Kit.ball(c, "SnowCap", V3(0, top + 1.05, 0), 2.1, WHITE, Kit.deco(Enum.Material.Snow))
		Blocks.part(c, "CradleSnow", CFrame.new(0, baseTop + cradleH + 0.1, 0), V3(5.4, 0.35, depth + 1.1), WHITE, Kit.deco(Enum.Material.Snow))
	end

	-- Scheibe: getöntes Glas wie die Zeitalter-Kugel, dunklere Innenscheibe, kleiner Kern, 2 Arme
	local D = pr.plane[1]
	local plane = Contracts.portalCore(rc, c, portalCol, {
		shape = "disk",
		width = D,
		height = D,
		centerY = centerY,
		swirlCount = pr.swirlCount,
		swirlSize = pr.swirlSize,
		transparency = 0.4,
	})
	plane.Material = Enum.Material.Glass
	plane.Transparency = 0.15
	local planeLight = plane:FindFirstChildWhichIsA("Light")
	if planeLight then
		planeLight.Brightness *= 0.6
	end
	local diskY = CFrame.Angles(0, math.pi / 2, 0)
	local innerOpts = Kit.deco(Enum.Material.SmoothPlastic, { transparency = lp.innerTransparency or 0.35 })
	innerOpts.shape = "Cylinder"
	Blocks.part(c, "PlaneInner", CFrame.new(0, centerY, -0.35) * diskY, V3(0.2, D * 0.72, D * 0.72), portalCol:Lerp(pc.deep, 0.45), innerOpts)
	local coreOpts = Kit.deco(NEON, { transparency = 0.45 })
	coreOpts.shape = "Cylinder"
	Blocks.part(c, "PlaneCore", CFrame.new(0, centerY, -0.45) * diskY, V3(0.2, D * 0.14, D * 0.14), portalCol:Lerp(WHITE, 0.45), coreOpts)
	local arms = Kit.model(model, "SwirlArms")
	local actx = Blocks.sub(c, arms)
	-- weiche Spiral-Arme: viele kurze Stücke, getönt, durchsichtig
	local na, ns = math.max(2, math.floor(lp.arms)), 18
	local armCol = portalCol:Lerp(WHITE, 0.4)
	for k = 0, na - 1 do
		local pts = armPoints(na, ns, 0.8, D / 2 - 0.7, 220, k)
		for i = 1, ns do
			local a, b = pts[i], pts[i + 1]
			local w = 0.6 * (0.35 + 0.65 * math.sin(math.pi * (i - 0.5) / ns))
			Kit.beam(actx, "SwirlArm", V3(a.X, centerY + a.Y, -0.55), V3(b.X, centerY + b.Y, -0.55), w, 0.12, armCol, Kit.deco(NEON, { transparency = 0.6 }))
		end
	end
	arms.WorldPivot = c.origin * CFrame.new(0, centerY, 0)
	Kit.fx(arms, "Spin", { Speed = Look.fx.parkSwirlSpeed })
	local fxPart = Blocks.box(c, "SwirlFx", V3(0, centerY, 0), V3(D - 1, D - 1, 0.5), portalCol, { transparency = 1, collide = false, shadow = false })
	Kit.emitter(fxPart, "parkDrift")
	-- 14.12.2026 (Wunsch des Nutzers): unsichtbare Scheibe in der Öffnung. Durchspringen reist auf den Ankunftskreis
	-- des eigenen Parks (ParkService, Tag ParkTravelTrigger). Etwas kleiner als die Öffnung und dünner als der Ring:
	-- Wer nur davor steht oder am Ring entlangläuft, berührt sie nicht.
	local triggerOpts: any = { transparency = 1, collide = false, shadow = false }
	triggerOpts.shape = "Cylinder"
	local tripD = 2 * lipR - 0.4
	local trip = Blocks.part(c, "ParkTravelTrigger", CFrame.new(0, centerY, 0) * diskY, V3(math.max(depth - 0.6, 1), tripD, tripD), portalCol, triggerOpts)
	trip.CanTouch = true
	trip.CanQuery = false
	CollectionService:AddTag(trip, "ParkTravelTrigger")
	Contracts.finishZone(rc, model, c, V3(0, 3, -6), V3(0, def.height + cfg.labels.above, 0))

	-- Wegweiser an der Durchgangs-Öffnung (Map-Rahmen, ausserhalb des Zonen-Models)
	local sp = lp.signpost
	local k = Blocks.sub(rc.blocks, parent, CFrame.new(sp[1], 0, sp[2]) * CFrame.Angles(0, math.rad(sp[3]), 0))
	Blocks.box(k, "SignPost", V3(0, 3, 0.3), V3(0.6, 6, 0.6), col.woodDark, Kit.solid(mat.wood))
	local sign = Blocks.sign(k, "ParkSign", CFrame.new(0, 5.2, 0), V3(6, 1.8, 0.3), col.wood, { Kit.line(Look.text.parkSign .. "  >", WHITE) }, WHITE, 30)
	sign.Material = mat.wood
end

return Portals
