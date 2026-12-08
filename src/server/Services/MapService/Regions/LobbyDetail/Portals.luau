--!strict
--[[
	LobbyDetail/Portals – Zeitalter-Portal und Park-Portal (Stufe B, 08.12.2026).

	Zeitalter-Portal (Zone "AgePortal", Prompt-Attribut LobbyAction = "AgeTravel", Zonen-Attribut TargetAge):
	  Sockel aus zwei runden Stufen und Platte ("Base"), Steinring aus Segmenten mit dunkler Innenkante (Model
	  PortalRing, MeshSlot), 8 Leuchtsteine vorne und hinten (pulsieren), Schlussstein mit Juwelen, Stützen mit Keil.
	  Strudel: "Plane" mit Kugeln (Tag LobbySwirl, Contracts.portalCore), Rückseite, Innenscheibe, 3 Spiral-Arme
	  (Model SwirlArms, Fx "Spin": der Client dreht), heller Kern mit Funkeln, unsichtbarer Träger "SwirlFx" mit
	  Sog-Partikeln, Spotlicht nach vorne und optional Brummen (Look.sounds.portalHum).
	  Sperre (Attribut LockVisual): Energiebarriere (ForceField), 4 rote Projektor-Knoten, Schild "Gesperrt" mit
	  Anforderung vor der Steintafel "Nächstes Zeitalter". Strudel-Teile tragen LockDim. Das Zonen-Model trägt
	  Fx = "Portal": LobbyFxController blendet die Sperre pro Spieler aus (Spieler-Attribut NextAgeOpen = true im
	  eigenen Zeitalter) und dimmt sonst Strudel, Partikel und Licht. Die Sperre selbst prüft der Server (Travel).
	Park-Portal (Zone "Park"): kleines, ruhiges Oval mit Moos und Leuchtsteinen, Wasser-Strudel mit 2 langsamen
	  Armen und Schwebe-Partikeln, Wegweiser am Durchgang in der Westmauer.
	Masse: Config/Map.luau ring, parkRing. Aussehen: Config/MapLook/Lobby.luau portal, parkPortal, emitters, text.
	Python-Port: tools/mapview/detail_lobby.py (age_portal, park_portal).
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)

local Look = Kit.Look
local WHITE, BLACK = Kit.WHITE, Kit.BLACK
local NEON = Kit.NEON

local Portals = {}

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
	local base = r.base

	-- Sockel: zwei runde Stufen und Platte (Oberkante = base[2])
	Kit.cylY(c, "DaisLow", 0, 0, 1, 0, lp.daisLow, col.stoneLight, Kit.solid(mat.stone))
	Kit.cylY(c, "DaisHigh", 0, 1, 2, 0, lp.daisHigh, col.stone:Lerp(WHITE, 0.15), Kit.solid(mat.stone))
	Blocks.box(c, "Base", V3(0, base[2] - 0.5, 0), V3(base[1] - 2, 1, base[3] - 2), col.stone, Kit.solid(mat.stone))

	-- Steinring mit Innenkante, Leuchtsteinen, Schlussstein, Stützen
	local centerY = base[2] + r.outerRadius
	local mid = r.outerRadius - r.thickness / 2
	local ringModel = Kit.model(model, "PortalRing", "AgePortalRing")
	local rctx = Blocks.sub(c, ringModel)
	Blocks.ring(rctx, "Ring", centerY, mid, mid, r.thickness, r.depth, r.segments, col.ring, Kit.solid(mat.rock))
	local inner = r.outerRadius - r.thickness
	local lip = lp.lipThickness
	local lipR = inner + lip / 2 - 0.3
	Blocks.ring(rctx, "RingLip", centerY, lipR, lipR, lip, r.depth + 1, r.segments, col.ring:Lerp(BLACK, 0.3), Kit.deco(mat.rock))
	local rs = lp.runeSize
	local nr = math.floor(lp.runes)
	for _, face in { -1, 1 } do
		for k = 0, nr - 1 do
			local a = math.pi * 2 * (k + 0.5) / nr
			local rune = Blocks.part(
				rctx,
				"Rune",
				CFrame.new(math.cos(a) * mid, centerY + math.sin(a) * mid, face * (r.depth / 2 + rs[3] / 2 - 0.1)) * CFrame.Angles(0, 0, a),
				V3(rs[1], rs[2], rs[3]),
				pc.rune,
				Kit.deco(NEON)
			)
			Kit.fx(rune, "Pulse", { Phase = k * 0.35 })
		end
	end
	local ks = lp.keystone
	local ktop = centerY + r.outerRadius
	Blocks.box(c, "Keystone", V3(0, ktop - ks[2] / 2 + 1, 0), V3(ks[1], ks[2], ks[3]), col.stoneLight, Kit.solid(mat.stone))
	for _, face in { -1, 1 } do
		Kit.ball(c, "KeystoneGem", V3(0, ktop - ks[2] / 2 + 1, face * (ks[3] / 2 + 0.2)), 2.4, pc.rune, Kit.deco(NEON))
	end
	for _, side in { -1, 1 } do
		Blocks.box(c, "Buttress", V3(side * 14.5, base[2] + 3, 0), V3(5, 6, r.depth + 2), col.stone, Kit.solid(mat.stone))
		Kit.wedge(c, "ButtressSlope", CFrame.new(side * 19.5, base[2] + 3, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), V3(r.depth + 2, 6, 5), col.stone, Kit.solid(mat.stone))
	end

	-- Strudel: Plane (Vertrag) + Kugeln, Rückseite, Innenscheibe, Arme, Kern, Partikel-Träger
	local plane = Contracts.portalCore(rc, c, pc.swirl, {
		shape = "disk",
		width = r.planeDiameter,
		height = r.planeDiameter,
		centerY = centerY,
		swirlCount = r.swirlCount,
		swirlSize = r.swirlSize,
	})
	lockDim(plane)
	for i = 1, r.swirlCount do
		lockDim(model:FindFirstChild("Swirl" .. tostring(i)))
	end
	lockDim(Kit.cylZ(c, "SwirlBack", 0, centerY, 0.3, 0.7, r.planeDiameter + 0.4, pc.swirlBack, Kit.deco(NEON)))
	lockDim(Kit.cylZ(c, "SwirlInner", 0, centerY, -0.65, -0.35, r.planeDiameter * 0.62, pc.swirlInner, Kit.deco(NEON, { transparency = 0.3 })))
	local arms = Kit.model(model, "SwirlArms")
	local actx = Blocks.sub(c, arms)
	local na, ns = math.floor(lp.arms), math.floor(lp.armSegments)
	local rad = r.planeDiameter / 2
	for k = 0, na - 1 do
		local pts = armPoints(na, ns, 1.5, rad - 1, lp.armTurn, k)
		for i = 1, ns do
			local a, b = pts[i], pts[i + 1]
			local w = 1.1 * (1 - 0.5 * (i - 1) / ns)
			local arm = Kit.beam(actx, "SwirlArm", V3(a.X, centerY + a.Y, -0.8), V3(b.X, centerY + b.Y, -0.8), w, 0.25, pc.arm, Kit.deco(NEON, { transparency = 0.15 }))
			lockDim(arm)
		end
	end
	arms.WorldPivot = c.origin * CFrame.new(0, centerY, 0)
	Kit.fx(arms, "Spin", { Speed = Look.fx.swirlSpeed })
	local core = Kit.ball(c, "SwirlCore", V3(0, centerY, -0.9), 3.2, pc.core, Kit.deco(NEON))
	lockDim(core)
	Kit.emitter(core, "portalCore")
	local fxPart = Blocks.box(c, "SwirlFx", V3(0, centerY, 0), V3(r.planeDiameter + 1, r.planeDiameter + 1, 1), pc.swirl, { transparency = 1, collide = false, shadow = false })
	Kit.emitter(fxPart, "portalSuck")
	-- Spotlicht nach vorne (lokal -Z = Front des Teils)
	Kit.spot(fxPart, pc.swirl, 40, 2, Enum.NormalId.Front, 80)
	sound(fxPart, "portalHum")

	-- Sperre (LockVisual): Energiebarriere, Projektor-Knoten, Schild
	-- STUDIO-TEST: ForceField-Barriere sichtbar genug? Sonst Material Neon mit ring.barrier.transparency.
	local barrier = Kit.cylZ(c, "LockBarrier", 0, centerY, -(r.depth - 1) / 2, (r.depth - 1) / 2, r.planeDiameter + 2, bo.locked, Kit.deco(Enum.Material.ForceField, { transparency = r.barrier.transparency }))
	lockVisual(barrier)
	for k = 0, 3 do
		local a = math.pi / 4 + k * math.pi / 2
		local rr = inner + 0.4
		local node = Blocks.part(c, "LockNode", CFrame.new(math.cos(a) * rr, centerY + math.sin(a) * rr, -(r.depth / 2 + 0.7)) * CFrame.Angles(0, 0, a), V3(1.4, 1.4, 0.8), bo.locked, Kit.deco(NEON))
		lockVisual(node)
	end
	local sl = lp.stele
	local zs = lp.steleZ
	local target: string = if nextAge then nextAge.name else rc.age.name
	local stele = Blocks.sign(c, "Stele", CFrame.new(0, 2 + sl[2] / 2, zs), V3(sl[1], sl[2], sl[3]), col.stoneLight, {
		Kit.line(if nextAge then lt.portalNext else lt.portalLast, WHITE, 0.8),
		Kit.line(string.upper(target), col.accent, 1.4, "LuckiestGuy"),
	}, WHITE, 24)
	stele.Material = mat.stone
	Kit.slot(stele, "PortalStele")
	local first: string = ages[1].name
	local hint = if nextAge then cfg.fill(lt.lockHint, { age = nextAge.name }) else cfg.fill(lt.lastHint, { first = first })
	local lockSign = Blocks.sign(c, "LockSign", CFrame.new(0, 2 + sl[2] / 2, zs - sl[3] / 2 - 0.15), V3(sl[1] - 0.6, sl[2] - 0.4, 0.2), Look.colors.lockSign, {
		Kit.line(if nextAge then string.upper(lt.lockTitle) else string.upper(lt.portalLast), bo.locked, 1.2, "LuckiestGuy"),
		Kit.line(hint, WHITE, 0.9),
	}, WHITE, 24)
	Kit.decoSign(lockSign)
	lockVisual(lockSign)
	lockSign:SetAttribute("HintLine", "Line2")

	-- STUDIO-TEST: Prompt vor dem Ring erreichbar (Steintafel davor), Strudel-Kugeln kreisen in der Scheibe.
	local subtitle = if nextAge then cfg.fill(cfg.text.agePortalNext, { age = nextAge.name }) else cfg.text.agePortalLast
	local anchor = Contracts.finishZone(rc, model, c, V3(0, 3, -(base[3] / 2 + 3)), V3(0, def.height + cfg.labels.above, 0), subtitle)
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "AgeTravel")
	end
	Kit.fx(model, "Portal")
end

---------------------------------------------------------------------------
-- Park-Portal
---------------------------------------------------------------------------

function Portals.parkPortal(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local pr = cfg.parkRing
	local lp = Look.parkPortal
	local col, mat = st.col, st.mat
	local color = cfg.stationColors.Park
	local water = col.water
	local model, c = Kit.zoneFor(rc, def, parent)
	Blocks.box(c, "Base", V3(0, pr.base / 2, 0), V3(pr.width + 6, pr.base, pr.depth + 2), col.stone, Kit.solid(mat.stone))
	local stp = lp.step
	Blocks.box(c, "BaseStep", V3(0, stp[2] / 2, -(pr.depth + 2) / 2 - stp[3] / 2), V3(stp[1], stp[2], stp[3]), col.stoneLight, Kit.solid(mat.stone))
	local centerY = pr.base + pr.height / 2
	local ra = pr.width / 2 - pr.thickness / 2
	local rb = pr.height / 2 - pr.thickness / 2
	local ringCol = col.stone:Lerp(col.foliage, 0.18)
	local ringModel = Kit.model(model, "PortalRing", "ParkPortalRing")
	local rctx = Blocks.sub(c, ringModel)
	Blocks.ring(rctx, "Ring", centerY, ra, rb, pr.thickness, pr.depth, pr.segments, ringCol, Kit.solid(mat.rock))
	local lip = lp.lipThickness
	local ia = pr.width / 2 - pr.thickness + lip / 2 - 0.2
	local ib = pr.height / 2 - pr.thickness + lip / 2 - 0.2
	Blocks.ring(rctx, "RingLip", centerY, ia, ib, lip, pr.depth + 0.8, pr.segments, ringCol:Lerp(BLACK, 0.3), Kit.deco(mat.rock))
	local oa, ob = pr.width / 2, pr.height / 2
	for _, m in lp.moss do
		local a = math.rad(m[1])
		Kit.ball(rctx, "Moss", V3(math.cos(a) * oa, centerY + math.sin(a) * ob, -0.6), m[2], col.foliage, Kit.deco(mat.foliage))
	end
	for i, deg in lp.stones do
		local a = math.rad(deg)
		local stone = Blocks.part(rctx, "GlowStone", CFrame.new(math.cos(a) * ra, centerY + math.sin(a) * rb, -(pr.depth / 2 + 0.2)) * CFrame.Angles(0, 0, a), V3(1.6, 1.2, 0.5), color, Kit.deco(NEON))
		Kit.fx(stone, "Pulse", { Phase = i * 0.5 })
	end
	Contracts.portalCore(rc, c, water, {
		shape = "rect",
		width = pr.plane[1],
		height = pr.plane[2],
		centerY = centerY,
		swirlCount = pr.swirlCount,
		swirlSize = pr.swirlSize,
	})
	Blocks.box(c, "PlaneInner", V3(0, centerY, -0.4), V3(pr.plane[1] * 0.7, pr.plane[2] * 0.78, 0.3), water:Lerp(WHITE, 0.4), Kit.deco(NEON, { transparency = 0.4 }))
	local arms = Kit.model(model, "SwirlArms")
	local actx = Blocks.sub(c, arms)
	local na, ns = math.floor(lp.arms), math.floor(lp.armSegments)
	for k = 0, na - 1 do
		local pts = armPoints(na, ns, 0.8, pr.plane[1] / 2 - 0.6, 160, k)
		for i = 1, ns do
			local a, b = pts[i], pts[i + 1]
			Kit.beam(actx, "SwirlArm", V3(a.X, centerY + a.Y, -0.7), V3(b.X, centerY + b.Y, -0.7), 0.7, 0.2, water:Lerp(WHITE, 0.7), Kit.deco(NEON, { transparency = 0.2 }))
		end
	end
	arms.WorldPivot = c.origin * CFrame.new(0, centerY, 0)
	Kit.fx(arms, "Spin", { Speed = Look.fx.parkSwirlSpeed })
	local fxPart = Blocks.box(c, "SwirlFx", V3(0, centerY, 0), V3(pr.plane[1] - 1, pr.plane[2] - 2, 0.5), water, { transparency = 1, collide = false, shadow = false })
	Kit.emitter(fxPart, "parkDrift")
	Contracts.finishZone(rc, model, c, V3(0, 3, -6), V3(0, def.height + cfg.labels.above, 0))

	-- Wegweiser an der Durchgangs-Öffnung (Map-Rahmen, ausserhalb des Zonen-Models)
	local sp = lp.signpost
	local k = Blocks.sub(rc.blocks, parent, CFrame.new(sp[1], 0, sp[2]) * CFrame.Angles(0, math.rad(sp[3]), 0))
	Blocks.box(k, "SignPost", V3(0, 3, 0.3), V3(0.6, 6, 0.6), col.woodDark, Kit.solid(mat.wood))
	local sign = Blocks.sign(k, "ParkSign", CFrame.new(0, 5.2, 0), V3(6, 1.8, 0.3), col.wood, { Kit.line(Look.text.parkSign .. "  >", WHITE) }, WHITE, 30)
	sign.Material = mat.wood
end

return Portals
