--!strict
--[[
	BattleUIController/Fighter.luau – eckige Kämpfer-Figur (22.12.2026, Wunsch des Nutzers). Nur Teile, nichts aus dem Netz.

	Dieselbe Figur für das Bild der Gegnersuche (Flow) und für die Bots (Arena, VS-Bildschirm, rundes Bild im Kampf). Bots
	bekommen aus ihrem Namen ein eigenes Aussehen (Settings.outfitOf): Stirnband, Mütze, Stachelhaare oder Dino-Kapuze.

	    Fighter.build({ skin, shirt, pants, band = Color3, gear = "band" | "cap" | "spikes" | "hood" | "crown",
	                    mouth = "teeth" | "smirk", scar, paint, necklace = boolean, bust = true (ohne Beine) }) --> Model
	Blick nach -Z, Füsse bei y = 0, PrimaryPart = HumanoidRootPart (unsichtbar).
]]

local Fighter = {}

local BLACK, WHITE = Color3.fromRGB(14, 12, 18), Color3.fromRGB(250, 250, 245)
local SCAR, CORD = Color3.fromRGB(190, 80, 50), Color3.fromRGB(90, 55, 30)
local HAIR, GOLD = Color3.fromRGB(42, 26, 20), Color3.fromRGB(255, 205, 50)

function Fighter.build(look: { [string]: any }): Model
	local skin: Color3, shirt: Color3, band: Color3 = look.skin, look.shirt, look.band
	local cf, turn, rad, pi = CFrame.new, CFrame.Angles, math.rad, math.pi
	local model = Instance.new("Model")
	model.Name = "Fighter"
	local function part(size: Vector3, at: CFrame, color: Color3, class: string?): BasePart
		local p = Instance.new(class or "Part") :: any
		p.Size, p.Color, p.CFrame = size, color, at
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = model
		return p
	end
	local function spike(at: CFrame, w: number, h: number, d: number, color: Color3)
		part(Vector3.new(d, h, w / 2), at * cf(-w / 4, 0, 0) * turn(0, pi / 2, 0), color, "WedgePart")
		part(Vector3.new(d, h, w / 2), at * cf(w / 4, 0, 0) * turn(0, -pi / 2, 0), color, "WedgePart")
	end
	local root = part(Vector3.new(2, 2, 1), cf(0, 2.85, 0), shirt)
	root.Name, root.Transparency = "HumanoidRootPart", 1
	model.PrimaryPart = root
	-- Beine, Gürtel
	if look.bust ~= true then
		local pants: Color3 = look.pants or BLACK
		for _, s in { -1, 1 } do
			part(Vector3.new(0.98, 1.6, 1), cf(s * 0.5, 1.07, 0), pants)
			part(Vector3.new(1.02, 0.32, 1.16), cf(s * 0.5, 0.16, -0.07), BLACK)
		end
		part(Vector3.new(2.06, 0.28, 1.06), cf(0, 1.98, 0), CORD)
		part(Vector3.new(0.42, 0.3, 0.08), cf(0, 1.98, -0.55), GOLD)
	end
	-- Schultern, Hals
	part(Vector3.new(2, 2, 1), cf(0, 2.85, 0), shirt)
	for _, s in { -1, 1 } do
		local arm = cf(s * 1.52, 2.8, 0) * turn(0, 0, s * 0.07)
		part(Vector3.new(1, 2, 1), arm, skin)
		if look.bust ~= true then
			part(Vector3.new(1.05, 0.62, 1.05), arm * cf(0, 0.7, 0), shirt)
			part(Vector3.new(1.05, 0.24, 1.05), arm * cf(0, -0.45, 0), band)
		end
	end
	part(Vector3.new(0.72, 0.4, 0.72), cf(0, 3.95, 0), skin:Lerp(BLACK, 0.25))
	-- Kopf
	local center = cf(0, 4.68, -0.12) * turn(rad(-7), 0, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale = Enum.MeshType.Head, Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = part(Vector3.new(2, 1, 1), center, skin)
	local function on(degrees: number, y: number, z: number?): CFrame
		return center * turn(0, rad(degrees), 0) * cf(0, y, -(z or 0.6))
	end
	local gear: string = look.gear or "band"
	if gear == "band" then
		-- Stirnband mit zwei Enden
		part(Vector3.new(1.3, 0.24, 1.3), center * cf(0, 0.36, 0), band)
		part(Vector3.new(0.2, 0.75, 0.08), center * cf(0.75, 0.1, 0.55) * turn(0.3, 0, 0.5), band)
		part(Vector3.new(0.2, 0.6, 0.08), center * cf(0.9, 0.28, 0.55) * turn(0.3, 0, 0.95), band)
	elseif gear == "cap" then
		part(Vector3.new(1.34, 0.42, 1.34), center * cf(0, 0.52, 0), band)
		part(Vector3.new(1.2, 0.1, 0.62), center * cf(0, 0.36, -0.92) * turn(rad(-6), 0, 0), band:Lerp(BLACK, 0.3))
		part(Vector3.new(0.4, 0.26, 0.06), center * cf(0, 0.54, -0.68), WHITE)
	elseif gear == "spikes" then
		-- wilde Stachelhaare mit Farbe an den Spitzen
		part(Vector3.new(1.3, 0.3, 1.3), center * cf(0, 0.5, 0.04), HAIR)
		part(Vector3.new(1.3, 0.8, 0.4), center * cf(0, 0.2, 0.48), HAIR)
		for i = -2, 2 do
			spike(center * cf(i * 0.27, 0.86 - math.abs(i) * 0.06, -0.38) * turn(0.3, 0, -i * 0.16), 0.34, 0.52, 0.3, HAIR)
			spike(center * cf(i * 0.27, 0.98 - math.abs(i) * 0.07, 0.02) * turn(0, 0, -i * 0.2), 0.36, 0.66, 0.3, band)
			spike(center * cf(i * 0.27, 0.84 - math.abs(i) * 0.06, 0.4) * turn(-0.4, 0, -i * 0.2), 0.34, 0.52, 0.3, HAIR)
		end
	elseif gear == "hood" then
		-- Dino-Kapuze: Kopf mit Augen und Zähnen über der Stirn, Zacken auf dem Rücken
		local dark = band:Lerp(BLACK, 0.35)
		part(Vector3.new(1.5, 0.46, 1.75), center * cf(0, 0.66, -0.08), band)
		part(Vector3.new(1.5, 1.3, 0.3), center * cf(0, 0, 0.66), band)
		for _, s in { -1, 1 } do
			part(Vector3.new(0.18, 1.2, 1.1), center * cf(s * 0.7, 0, 0.2), band)
			part(Vector3.new(0.12, 0.26, 0.28), center * cf(s * 0.77, 0.76, -0.5), WHITE)
			part(Vector3.new(0.14, 0.2, 0.12), center * cf(s * 0.775, 0.76, -0.55), BLACK)
			part(Vector3.new(0.16, 0.08, 0.05), center * cf(s * 0.3, 0.78, -0.97), dark)
		end
		for i = -2, 2 do
			spike(center * cf(i * 0.27, 0.36, -0.86) * turn(0, 0, pi), 0.2, 0.2, 0.1, WHITE)
		end
		for i = 0, 2 do
			spike(center * cf(0, 1.04, -0.35 + i * 0.42) * turn(0, pi / 2, 0), 0.38, 0.36, 0.16, dark)
		end
	else
		part(Vector3.new(1.36, 0.34, 1.36), center * cf(0, 0.6, 0), GOLD)
		for i = -1, 1 do
			spike(center * cf(i * 0.44, 0.94, -0.6), 0.42, 0.42, 0.14, GOLD)
			spike(center * cf(i * 0.44, 0.94, 0.6), 0.42, 0.42, 0.14, GOLD)
		end
		part(Vector3.new(0.22, 0.22, 0.08), center * cf(0, 0.6, -0.7), Color3.fromRGB(225, 30, 60))
	end
	-- Augen, Brauen, Kriegsbemalung
	for _, s in { -1, 1 } do
		part(Vector3.new(0.27, 0.19, 0.06), on(-s * 23, 0.07), WHITE)
		part(Vector3.new(0.11, 0.15, 0.08), on(-s * 19, 0.05), BLACK)
		part(Vector3.new(0.42, 0.11, 0.12), on(-s * 22, 0.19) * turn(0, 0, s * 0.42), BLACK)
		if look.paint then
			part(Vector3.new(0.26, 0.06, 0.05), on(-s * 36, -0.12) * turn(0, 0, s * 0.2), band)
			part(Vector3.new(0.26, 0.06, 0.05), on(-s * 36, -0.22) * turn(0, 0, s * 0.2), band)
		end
	end
	if look.scar then
		part(Vector3.new(0.05, 0.5, 0.05), on(27, 0.05, 0.61) * turn(0, 0, 0.25), SCAR)
	end
	if look.mouth == "smirk" then
		part(Vector3.new(0.4, 0.07, 0.06), on(-2, -0.32) * turn(0, 0, 0.12), BLACK)
		part(Vector3.new(0.16, 0.07, 0.06), on(-17, -0.27) * turn(0, 0, 0.75), BLACK)
	else
		-- zusammengebissene Zähne
		part(Vector3.new(0.56, 0.2, 0.06), on(0, -0.31), BLACK)
		for i = -2, 2 do
			part(Vector3.new(0.095, 0.075, 0.05), on(i * 10, -0.26, 0.62), WHITE)
			part(Vector3.new(0.095, 0.065, 0.05), on(i * 10, -0.36, 0.62), WHITE)
		end
	end
	if look.necklace then
		for i = -3, 3 do
			spike(cf(i * 0.24, 3.62 + math.abs(i) * 0.055, -0.55) * turn(0, 0, pi), 0.17, 0.3, 0.12, WHITE)
		end
		part(Vector3.new(1.75, 0.06, 0.06), cf(0, 3.82, -0.54), CORD)
	end
	return model
end

return Fighter
