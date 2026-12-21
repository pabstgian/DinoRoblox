--!strict
--[[
	SnowPark – Winter-Kleid für Parks, solange das Weihnachts-Event läuft (21.12.2026, Wunsch des Nutzers: alle Parks sind dann
	von selbst verschneit, kein Kauf). Nur auf dem Client. Danach ist alles wieder wie vorher.

	Für jede Park-Art gleich benutzbar (Dino-Park: ParkController/Scenery; später Drachen-Park, Unterwasser-Park):
	    if SnowPark.active() then
	        snow = SnowPark.build({
	            parent = Ordner, base = CFrame der Parzelle, y = Bodenhöhe darin, phone = Handy?, radius = halbe Parkgrösse,
	            trees = { { x, z, Höhe } }, snowmen = { { x, z, Drehung in Grad } }, presents = { { x, z, Grösse } },
	            ground = { Enum.Material.… },   -- Terrain-Materialien, die weiss werden (weglassen = Gras und Wiese)
	        })
	    end
	    snow.step(dt)      jede Frame (Schneefall folgt der Kamera, Boden wird weiss, solange man in diesem Park ist)
	    snow.destroy()     Event vorbei oder Park abgebaut

	Terrain-Farben gelten für die ganze Welt, aber nur auf diesem Client. Darum sind sie nur weiss, solange die Kamera im Park
	ist; danach kommt die alte Farbe zurück.
]]

local Workspace = game:GetService("Workspace")

local Christmas: any = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript)
local Models: any = require(script.Parent:WaitForChild("ChristmasModels") :: ModuleScript)

local SnowPark = {}

local SETTINGS = {
	--- Schnee am Boden: bläulich und gedämpft, nicht grell
	groundColor = Color3.fromRGB(186, 204, 222),
	groundMaterials = { Enum.Material.Grass, Enum.Material.LeafyGrass },
	--- Schneefall: Fläche und Höhe über der Kamera, Flocken je Sekunde
	area = 110, above = 26, rate = 42, ratePhone = 14,
	margin = 90,
}

function SnowPark.active(): boolean
	return Christmas.isActive()
end

---------------------------------------------------------------------------
-- Boden: alte Farben merken und zurückgeben
---------------------------------------------------------------------------
local original: { [Enum.Material]: Color3 } = {}
local holder: any = nil -- der Park, in dem man gerade ist

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
end

local function whiten(materials: { Enum.Material })
	local terrain = Workspace.Terrain
	for _, material in materials do
		local now = terrain:GetMaterialColor(material)
		if not same(now, SETTINGS.groundColor) then
			original[material] = now
			terrain:SetMaterialColor(material, SETTINGS.groundColor)
		end
	end
end

local function restore()
	for material, color in original do
		Workspace.Terrain:SetMaterialColor(material, color)
	end
	table.clear(original)
end

---------------------------------------------------------------------------

local function block(parent: Instance, size: Vector3, cf: CFrame)
	local p = Instance.new("Part")
	p.Name = "Collider"
	p.Anchored = true
	p.Transparency = 1
	p.CanQuery, p.CanTouch, p.CastShadow = false, false, false
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
end

export type Spec = {
	parent: Instance, base: CFrame, y: number, phone: boolean, radius: number,
	trees: { { number } }?, snowmen: { { number } }?, presents: { { number } }?, ground: { Enum.Material }?,
}

function SnowPark.build(spec: Spec): any
	local self: any = {}
	local folder = Instance.new("Folder")
	folder.Name = "SnowPark"
	local materials = spec.ground or SETTINGS.groundMaterials

	local function at(x: number, z: number, yaw: number?): CFrame
		return spec.base * CFrame.new(x, spec.y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	end
	for _, t in spec.trees or {} do
		local tree = Models.tree(t[3], spec.phone)
		tree:PivotTo(at(t[1], t[2]))
		block(tree, Vector3.new(t[3] * 0.3, t[3] * 0.7, t[3] * 0.3), at(t[1], t[2]) * CFrame.new(0, t[3] * 0.35, 0))
		tree.Parent = folder
	end
	for _, s in spec.snowmen or {} do
		local man = Models.snowman()
		man:PivotTo(at(s[1], s[2], s[3]))
		block(man, Vector3.new(2.6, 6, 2.6), at(s[1], s[2]) * CFrame.new(0, 3, 0))
		man.Parent = folder
	end
	local paper = { Models.colors.red, Models.colors.green, Color3.fromHex("#2F8FE0"), Models.colors.gold }
	for i, p in spec.presents or {} do
		local present = Models.present(p[3], paper[(i - 1) % #paper + 1], if i % 4 == 0 then Models.colors.red else Models.colors.white)
		present:PivotTo(at(p[1], p[2], i * 37))
		present.Parent = folder
	end

	local sky = Instance.new("Part")
	sky.Name = "SnowFall"
	sky.Anchored = true
	sky.Transparency = 1
	sky.CanCollide, sky.CanQuery, sky.CanTouch, sky.CastShadow = false, false, false, false
	sky.Size = Vector3.new(SETTINGS.area, 1, SETTINGS.area)
	sky.CFrame = at(0, 0) + Vector3.new(0, 60, 0)
	local flakes = Instance.new("ParticleEmitter")
	flakes.Name = "Flakes"
	flakes.Texture = "rbxasset://textures/particles/SquareParticle.png"
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Color = ColorSequence.new(Color3.fromRGB(240, 247, 255))
	flakes.LightInfluence = 0.5
	flakes.Size = NumberSequence.new(0.26, 0.2)
	flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.25), NumberSequenceKeypoint.new(1, 1) })
	flakes.Lifetime = NumberRange.new(6, 9)
	flakes.Speed = NumberRange.new(4, 6.5)
	flakes.SpreadAngle = Vector2.new(14, 14)
	flakes.Acceleration = Vector3.new(0.35, 0, 0.2)
	flakes.RotSpeed = NumberRange.new(-60, 60)
	flakes.Rate = if spec.phone then SETTINGS.ratePhone else SETTINGS.rate
	flakes.Enabled = false
	flakes.Parent = sky
	sky.Parent = folder
	folder.Parent = spec.parent

	local acc = 1
	local inside = false
	function self.step(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local eye = camera.CFrame.Position
		local rel = spec.base:PointToObjectSpace(eye)
		local reach = spec.radius + SETTINGS.margin
		inside = math.abs(rel.X) < reach and math.abs(rel.Z) < reach
		flakes.Enabled = inside
		if inside then
			local look = camera.CFrame.LookVector
			sky.CFrame = CFrame.new(eye + Vector3.new(look.X * 30, SETTINGS.above, look.Z * 30))
			if holder ~= self then
				restore()
				holder = self
			end
			whiten(materials)
		elseif holder == self then
			holder = nil
			restore()
		end
	end

	function self.destroy()
		if holder == self then
			holder = nil
			restore()
		end
		folder:Destroy()
	end
	return self
end

return SnowPark
