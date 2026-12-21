--!strict
--[=[
	LandDetail/Kulisse – Berg, Festung und Bergketten einer Dino-Welt (19.12.2026, Blender-Modelle aus
	ServerStorage.MapModels.Hero). Werte: Config/MapLook/Land.luau kulisse. Reine Kulisse: verankert, ohne Kollision.
	available(land, ageId)  true, wenn alle Modelle der Welt da sind (sonst baut Regions/Backdrop die alten Berge)
	build(land, ageId, ctx, folder, origin)  Rückgabe: Zahl der Teile
]=]

local ServerStorage = game:GetService("ServerStorage")

local Kulisse = {}

local function models(): Instance?
	local all = ServerStorage:FindFirstChild("MapModels")
	return if all then all:FindFirstChild("Hero") else nil
end

function Kulisse.available(land: any, ageId: string): boolean
	local cfg = land.kulisse
	local spec = cfg and cfg.enabled and cfg.ages[ageId]
	local root = models()
	if not spec or root == nil then
		return false
	end
	for _, name in { spec.berg, spec.festung, "Kette1", "Kette2", "Kette3" } do
		if root:FindFirstChild(name) == nil then
			warn(`[Map] {ageId}/Kulisse: Modell {name} fehlt, alte Berge werden gebaut.`)
			return false
		end
	end
	return true
end

function Kulisse.build(land: any, ageId: string, ctx: any, folder: Instance, origin: CFrame): number
	local cfg = land.kulisse
	local spec = cfg.ages[ageId]
	local root = models() :: Instance
	local n = 0
	local function place(name: string, cf: CFrame, scale: number)
		local m = (root:FindFirstChild(name) :: Instance):Clone() :: Model
		for _, d in m:GetDescendants() do
			if d:IsA("MeshPart") then
				n += 1
				if d:GetAttribute("Rampe") then
					d.TextureID = spec.ramp
				end
			end
		end
		if scale ~= 1 then
			m:ScaleTo(scale)
		end
		m:PivotTo(origin * cf)
		m.Parent = folder
	end
	place(spec.berg, CFrame.new(0, cfg.lift, 0), 1)
	place(spec.festung, CFrame.new(0, cfg.lift, 0), 1)
	for _, k in cfg.ketten do
		local a = math.rad(k[2])
		-- Vorderseite der Kette (+Z im Modell) schaut zur Mitte
		local cf = CFrame.new(cfg.center[1] + math.sin(a) * k[3], k[5], cfg.center[2] - math.cos(a) * k[3]) * CFrame.Angles(0, -a, 0)
		place("Kette" .. k[1], cf, k[4])
	end
	ctx.counter.n += n
	return n
end

return Kulisse
