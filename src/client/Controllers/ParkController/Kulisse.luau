--!strict
--[[
	Kulisse – ruhiger Hintergrund des Parks (20.12.2026, Wunsch des Nutzers: Berge wie in der Lobby statt
	grüner Ebene; Berge tiefer und weniger steil; keine kahle Rampe hinter dem Vorplatz).

	- Bergkranz aus den Lobby-Ketten (ReplicatedStorage.ParkModels.Kette1-3, kopiert von ParkService/Tycoon):
	  vorderer Ring r 640, hinterer Ring r 720, flach gedrückt (Höhe × 0.62) und bis unter die Hügel versenkt.
	  Hinten rechts (Seite der Eiszeit-Ecke) mit der Eiszeit-Textur, sonst Jura.
	- Waldgürtel auf den Hügeln des Servers (Config/ParkTycoon hillHeight): Baum-Modelle in LOD-Fassung
	  ("_Mid" nah, "_Far" weit weg), hinten rechts verschneit. Alles verankert, ohne Kollision.
	build(plotIndex, parent, lite, winter?) -> { destroy: () -> () }, baut über mehrere Bilder verteilt.
	winter (Weihnachts-Event, Shared/Modules/SnowPark): alle Berge und Bäume verschneit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park") :: ModuleScript)
local T = require(ConfigFolder:WaitForChild("ParkTycoon") :: ModuleScript)

local ParkPixel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ParkPixel") :: ModuleScript)
local TycoonScenery = require(script.Parent:WaitForChild("Tycoon") :: ModuleScript) :: any

local Kulisse = {}

local RAMP_JURA = "rbxassetid://125864115220650"
local RAMP_EIS = "rbxassetid://124907409706706"

local function src(name: string): Model?
	local root = ReplicatedStorage:FindFirstChild("ParkModels")
	local m = root and root:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

local function prep(m: Model, shadow: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = shadow
		end
	end
end

--- Winkel im Sektor hinten rechts (Eiszeit-Ecke liegt bei +X / -Z)?
local function icySector(x: number, z: number): boolean
	local a = math.atan2(-z, x) -- 0 = rechts, +pi/2 = hinten
	return a > 0.15 and a < 1.45
end

function Kulisse.build(plotIndex: number, parent: Instance, lite: boolean, winter: boolean?)
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local G = T.groundY
	local folder = Instance.new("Folder")
	folder.Name = "Kulisse"
	folder.Parent = parent
	local alive = true

	local function mountain(name: string, x: number, z: number, scale: number, flat: number, sink: number, icy: boolean)
		local s = src(name)
		if s == nil then
			return
		end
		local m = s:Clone()
		prep(m, false)
		m:ScaleTo(scale)
		local mp = m:FindFirstChildWhichIsA("MeshPart", true)
		if mp then
			-- weniger steil: nur die Höhe stauchen (Pivot bleibt am selben Punkt des Netzes)
			local piv = m:GetPivot()
			local rel = piv:ToObjectSpace(mp.CFrame)
			mp.Size = Vector3.new(mp.Size.X, mp.Size.Y * flat, mp.Size.Z)
			mp.CFrame = piv * CFrame.new(rel.Position.X, rel.Position.Y * flat, rel.Position.Z) * rel.Rotation
			mp.TextureID = if icy then RAMP_EIS else RAMP_JURA
		end
		local _, size = m:GetBoundingBox()
		local bottomOff = m:GetPivot().Y - (m:GetBoundingBox().Y - size.Y / 2)
		local a = math.atan2(x, -z)
		local h = T.hillHeight(x, z)
		local y = G + h - sink + bottomOff
		m:PivotTo(base * CFrame.new(x, y, z) * CFrame.Angles(0, -a, 0))
		m.Parent = folder
	end

	local TREES = { "Baum_Rund", "Baum_Urzeit", "Baum_Hoch", "Baum_Rund", "Baum_Herbst", "Baum_Hoch" }
	local SNOWY = { Baum_Rund = "Baum_Rund_Schnee", Baum_Herbst = "Baum_Rund_Schnee", Baum_Urzeit = "Baum_Urzeit_Schnee", Baum_Hoch = "Baum_Schnee" }
	local function tree(x: number, z: number, scale: number, yaw: number, kind: string, far: boolean)
		local name = if winter or icySector(x, z) then (SNOWY[kind] or kind) else kind
		local s = src(name .. (if far then "_Far" else "_Mid")) or src(name .. "_Mid")
		if s == nil then
			return
		end
		local m = s:Clone()
		prep(m, not far and not lite)
		m:ScaleTo(scale)
		m:PivotTo(base * CFrame.new(x, G + T.hillHeight(x, z) - 0.8, z) * CFrame.Angles(0, yaw, 0))
		m.Parent = folder
	end

	local jobs: { () -> () } = {}
	-- Bergkranz: vorne 12, hinten 10 (Handy: 9 / 0)
	local rng = Random.new(7300 + plotIndex)
	local front = if lite then 9 else 12
	for i = 1, front do
		local a = (i / front) * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local r = 640 + rng:NextNumber(-25, 25)
		local x, z = math.sin(a) * r, -math.cos(a) * r + 40
		table.insert(jobs, function()
			mountain("Kette" .. ((i % 3) + 1), x, z, rng:NextNumber(0.5, 0.6), 0.62, rng:NextNumber(55, 85), winter == true or icySector(x, z))
		end)
	end
	if not lite then
		for i = 1, 10 do
			local a = ((i + 0.5) / 10) * math.pi * 2
			local r = 730 + rng:NextNumber(-20, 20)
			local x, z = math.sin(a) * r, -math.cos(a) * r + 40
			table.insert(jobs, function()
				mountain("Kette" .. (((i + 1) % 3) + 1), x, z, rng:NextNumber(0.66, 0.76), 0.6, rng:NextNumber(40, 70), winter == true or icySector(x, z))
			end)
		end
	end

	-- Waldgürtel: zufällige Punkte zwischen dem Park-Kasten (+14) und r 560, dichter nahe am Park
	local H = T.hill
	local half = ParkConfig.size / 2
	local want = if lite then 90 else 190
	local placed = 0
	local tries = 0
	local trng = Random.new(5100 + plotIndex)
	while placed < want and tries < want * 6 do
		tries += 1
		local x = trng:NextNumber(-560, 560)
		local z = trng:NextNumber(-560, 600)
		-- Abstand zum Kasten des Parks samt Vorplatz
		local dx = math.max(0, math.abs(x) - half)
		local dz = math.max(0, -half - z, z - H.frontBox)
		local d = math.sqrt(dx * dx + dz * dz)
		local r = math.sqrt(x * x + (z - 40) ^ 2)
		if d < 14 or r > 590 then
			continue
		end
		-- dichter nahe am Park: Wahrscheinlichkeit sinkt mit dem Abstand
		if trng:NextNumber() > 1.15 - d / 420 then
			continue
		end
		placed += 1
		local far = d > 230
		local kind = TREES[trng:NextInteger(1, #TREES)]
		local sc = trng:NextNumber(0.55, 0.95) * (if far then 1.15 else 1)
		local yaw = trng:NextNumber(0, math.pi * 2)
		table.insert(jobs, function()
			tree(x, z, sc, yaw, kind, far)
		end)
	end

	-- Zusatz-Parks (21.12.2026): eigene Umgebung aus Themen/<Art>.kulisse statt Bergen und Wald
	local theme = TycoonScenery.themeModule(plotIndex)
	if theme then
		table.clear(jobs)
		local ok, err = pcall(theme.kulisse, {
			lite = lite,
			base = base,
			rng = Random.new(8100 + plotIndex % 40),
			W = function(x: number, y: number, z: number): CFrame
				return base * CFrame.new(x, y + G, z)
			end,
			job = function(fn: () -> ())
				table.insert(jobs, fn)
			end,
			place = function(name: string, cf: CFrame, scale: number): Model
				return (ParkPixel.place(name, cf, scale, folder))
			end,
			tree = function(name: string, cf: CFrame, scale: number, color: Color3?): Model?
				local s = src(name .. "_Mid") or src(name)
				if s == nil then
					return nil
				end
				local m = s:Clone()
				prep(m, false)
				if color then -- Seeberge: Farbe wie die Felsen (die Netze haben nur Hell-Dunkel)
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							d.Color = color
						end
					end
				end
				m:ScaleTo(scale)
				m:PivotTo(cf)
				m.Parent = folder
				return m
			end,
			part = function(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number?): Part
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Size = size
				p.CFrame = cf
				p.Color = color
				p.Material = material
				p.Transparency = transparency or 0
				p.Parent = folder
				return p
			end,
		})
		if not ok then
			warn("[ParkController] Umgebung: " .. tostring(err))
		end
	end

	task.spawn(function()
		local t0 = os.clock()
		for _, fn in jobs do
			if not alive then
				return
			end
			local ok, err = pcall(fn)
			if not ok then
				warn("[ParkController] Kulisse: " .. tostring(err))
			end
			if os.clock() - t0 > (if lite then 0.003 else 0.006) then
				task.wait()
				t0 = os.clock()
			end
		end
	end)

	return {
		destroy = function()
			alive = false
			folder:Destroy()
		end,
	}
end

return Kulisse
