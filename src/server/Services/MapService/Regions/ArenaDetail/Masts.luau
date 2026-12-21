--!strict
--[[
	ArenaDetail/Masts – Flutlichtmasten an den vier Schrägen (Stufe B).

	Je Mast ein Model "Mast<Kante>" (ModelStreamingMode Atomic: Kopf, Lampen und Lichter kommen zusammen an):
	  MastFooting, MastPole (unten dick, oben dünn), MastCollar, MastLadder, MastPlatform, MastRail
	  MastHead    Leuchtkopf, zielt auf einen Punkt zwischen Mitte und Mast (MeshSlot "FloodlightHead")
	              mit SpotLight "FloodSpot" (Face Front), Attachment "BeamStart" und Beam "FloodBeam"
	  FloodLamp   Lampen im Kopf (aus: Glas in lampOff; der Client macht sie an: Neon in lampOn)
	  FloodFill   unsichtbarer Anker über dem Sand mit SpotLight "FillSpot" (Face Bottom) und Attachment "BeamEnd"
	              auf dem Sand (Ende des Licht-Kegels)

	Alle Lichter und Beams sind beim Bau AUS (Enabled = false). Einschalten macht nur der Client
	(ArenaFxController, Attribut "Lights" am Arena-Ordner). Attribute für den Client:
	  FloodSpot/FillSpot: OnBrightness   Helligkeit im eingeschalteten Zustand
	  MastHead: MastIndex                Reihenfolge beim Anflackern (1..4)
	Roblox begrenzt SpotLight.Range auf 60. Die Köpfe stehen höher, darum kommt das Licht auf dem Sand von den
	FloodFill-Ankern; der Kegel vom Kopf ist ein Beam. STUDIO-TEST: Helligkeit und Kegel bei Nacht prüfen.
	Ausbau 19.12.2026 (Upscale, 8 Teile je Mast): MastSpine (zwei Holme neben dem Rohr), MastTie (Querriegel), MastStrut
	(Streben zur Plattform), MastFrame (Rahmen hinter dem Kopf in Banner-Farbe), MastVisor (Blende über den Lampen).
	Python-Nachbau (Stand vor dem Ausbau): tools/mapview/detail_arena.py build_masts.
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Util = require(script.Parent.Util)

local Masts = {}

local V3 = Vector3.new

local MAST_EDGES = { "NorthEast", "SouthEast", "SouthWest", "NorthWest" }

local function spot(parent: BasePart, name: string, face: Enum.NormalId, color: Color3, range: number, angle: number, brightness: number): SpotLight
	local light = Instance.new("SpotLight")
	light.Name = name
	light.Face = face
	light.Color = color
	light.Range = range
	light.Angle = angle
	light.Brightness = brightness
	light.Shadows = false
	light.Enabled = false
	light:SetAttribute("OnBrightness", brightness)
	light.Parent = parent
	return light
end

local function attachment(parent: BasePart, name: string, cf: CFrame): Attachment
	local att = Instance.new("Attachment")
	att.Name = name
	att.CFrame = cf
	att.Parent = parent
	return att
end

function Masts.build(K: Util.Kit, ctx: Blocks.Ctx)
	local m = K.a.masts
	local ml = K.look.masts
	local light = ml.light
	local beamLook = ml.beam
	local c = K.c
	local g = K.ground
	local H = m.height
	local metal = K.metal
	local lampOff: Color3 = ml.lampOff
	local lampOn: Color3 = ml.lampOn
	for index, name in MAST_EDGES do
		local e = Util.edge(K, name)
		if e == nil then
			continue
		end
		local model = Instance.new("Model")
		model.Name = "Mast" .. name
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		model:SetAttribute("MeshSlot", "FloodlightMast")
		model.Parent = ctx.parent
		local mc = Blocks.sub(ctx, model)

		local out = K.wt + m.offset
		local px = (e.a.x + e.b.x) / 2 + e.dz * out
		local pz = (e.a.z + e.b.z) / 2 - e.dx * out
		local vx, vz = c.x - px, c.z - pz
		local vl = math.sqrt(vx * vx + vz * vz)
		local ox, oz = -vx / vl, -vz / vl

		-- Fuss, Rohr, Leiter, Plattform
		local fx, fy, fz = ml.footing[1], ml.footing[2], ml.footing[3]
		Util.part(mc, "MastFooting", CFrame.new(px, g + fy / 2, pz), V3(fx, fy, fz), Util.tone(K.concrete, -0.1), {
			material = K.mConc,
			shadow = true,
		})
		local y0 = g + fy
		local sp = ml.split
		Util.part(mc, "MastPole", Util.vertical(px, y0, sp, pz), V3(sp - y0, ml.lower, ml.lower), metal, {
			material = "Metal",
			shape = "Cylinder",
			shadow = true,
		})
		Util.part(mc, "MastPole", Util.vertical(px, sp, H - 10, pz), V3(H - 10 - sp, ml.upper, ml.upper), metal, {
			material = "Metal",
			shape = "Cylinder",
			shadow = true,
		})
		Util.part(mc, "MastCollar", Util.vertical(px, sp - 0.6, sp + 0.6, pz), V3(1.2, ml.lower + 1.2, ml.lower + 1.2), Util.tone(metal, -0.2), {
			material = "Metal",
			shape = "Cylinder",
		})
		local lh = H - 14 - y0
		Util.part(
			mc,
			"MastLadder",
			CFrame.new(px + ox * (ml.lower / 2 + 0.3), y0 + lh / 2, pz + oz * (ml.lower / 2 + 0.3)) * CFrame.Angles(0, math.atan2(ox, oz), 0),
			V3(1.2, lh, 0.3),
			Util.tone(metal, -0.3),
			{ material = "Metal" }
		)
		local yaw = math.atan2(-vx, -vz)
		local pw, ph, pd = ml.platform[1], ml.platform[2], ml.platform[3]
		local platformCf = CFrame.new(px, H - 11, pz) * CFrame.Angles(0, yaw, 0)
		Util.part(mc, "MastPlatform", platformCf, V3(pw, ph, pd), Util.tone(metal, -0.15), { material = "DiamondPlate" })
		Util.part(mc, "MastRail", platformCf * CFrame.new(0, ph / 2 + 1.25, pd / 2 - 0.15), V3(pw, 2.5, 0.3), metal, { material = "Metal" })

		-- Kopf mit Lampen (zielt auf den Sand zwischen Mitte und Mast)
		local hx, hy, hz = ml.head[1], ml.head[2], ml.head[3]
		local aim = V3(c.x + ml.aimShare * (px - c.x), K.y, c.z + ml.aimShare * (pz - c.z))
		local headCf = CFrame.lookAt(V3(px, H - hy / 2 - 1, pz), aim)
		local head = Util.part(mc, "MastHead", headCf, V3(hx, hy, hz), Util.tone(metal, -0.3), {
			material = "Metal",
			mesh = "FloodlightHead",
			shadow = true,
		})
		head:SetAttribute("MastIndex", index)
		local cols, rows = ml.lamps[1], ml.lamps[2]
		local ls = ml.lampSize
		for ri = 0, rows - 1 do
			for ci = 0, cols - 1 do
				local lx = (ci - (cols - 1) / 2) * (hx / cols)
				local ly = (ri - (rows - 1) / 2) * (hy / rows)
				Util.part(mc, "FloodLamp", headCf * CFrame.new(lx, ly, -hz / 2 - 0.4), V3(ls, ls, 0.8), lampOff, { material = "Glass" })
			end
		end
		-- Ausbau: Gitter-Holme über der Mauerkrone, Streben, Rahmen und Blende am Kopf
		local base = CFrame.new(px, 0, pz) * CFrame.Angles(0, yaw, 0)
		local ya, yb = sp - 8, H - 11 - ph / 2
		for _, side in { -1, 1 } do
			Util.part(mc, "MastSpine", base * CFrame.new(side * 2.7, (ya + yb) / 2, 0), V3(1.2, yb - ya, 1.6), Util.tone(metal, -0.12), { material = "Metal" })
			local p, q = V3(side * 2.7, yb - 9, 0), V3(side * (pw / 2 - 1), yb, 0)
			local d = q - p
			Util.part(mc, "MastStrut", base * CFrame.new((p + q) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)), V3(d.Magnitude, 0.9, 0.9), metal, { material = "Metal" })
		end
		for _, share in { 0.42, 0.72 } do
			Util.part(mc, "MastTie", base * CFrame.new(0, ya + (yb - ya) * share, 0), V3(7.4, 1.4, 2.8), K.trim)
		end
		Util.part(mc, "MastFrame", headCf * CFrame.new(0, 0, hz / 2 + 0.3), V3(hx + 2.2, hy + 2.2, 0.8), K.banner)
		Util.part(mc, "MastVisor", headCf * CFrame.new(0, hy / 2 + 0.65, -1.4), V3(hx + 2.8, 0.8, hz + 3), Util.tone(metal, -0.4), { material = "Metal" })
		spot(head, "FloodSpot", Enum.NormalId.Front, lampOn, light.range, light.angle, light.brightness)

		-- Füll-Licht über dem Sand und Licht-Kegel vom Kopf zum Zielpunkt
		local fillLocal = CFrame.new(c.x + ml.fillShare * (px - c.x), K.y + ml.fillHeight, c.z + ml.fillShare * (pz - c.z))
		local fill = Util.anchor(mc, "FloodFill", fillLocal)
		spot(fill, "FillSpot", Enum.NormalId.Bottom, lampOn, light.fillRange, light.fillAngle, light.fillBrightness)
		local start = attachment(head, "BeamStart", CFrame.new(0, 0, -hz / 2 - 1))
		local finish = attachment(fill, "BeamEnd", CFrame.new(fill.CFrame:PointToObjectSpace(ctx.origin * aim)))
		local beam = Instance.new("Beam")
		beam.Name = "FloodBeam"
		beam.Attachment0 = start
		beam.Attachment1 = finish
		beam.Color = ColorSequence.new(lampOn)
		beam.Transparency = NumberSequence.new(beamLook.transparency, 1)
		beam.Width0 = beamLook.width0
		beam.Width1 = beamLook.width1
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = head
	end
end

return Masts
