--!strict
--[[
	Regions/Fuser – Fusions-Maschine rechts auf dem Platz als Graubox (Stufe A, Referenzbild: grosse Maschine auf
	eigenem Podest mit Treppe, Glaszylinder mit Energie, Seitentanks, Rohre, Bedienpulte).

	Vertrag: Zonen-Model "Lab" (Zone = "Lab", Kind = "Lab") wie das alte DNA-Labor, damit MenuController und
	LobbyController ohne Änderung das Fusions-Menü öffnen. Anzeigename "Fusions-Maschine" (Config/Map.luau
	text.zones). Lage und Grösse: Config/Map.luau stations (id "Fusion"). Vorne (Treppe, Prompt) zeigt zur Platz-Mitte.
	Python-Port: tools/mapview/scene.py (build_fuser).
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)

local Fuser = {}

local V3 = Vector3.new

function Fuser.build(rc: Contracts.RegionCtx)
	local cfg = rc.config
	local bo = cfg.blockout
	local def: any = nil
	for _, station in cfg.stations do
		if station.region == "Fuser" then
			def = station
		end
	end
	if def == nil then
		warn("[Map] Station der Fusions-Maschine fehlt in Config/Map.luau.")
		return
	end
	local info = cfg.text.zones[def.zone]
	local color = cfg.stationColors[def.zone]
	local frame = CFrame.new(def.pos[1], def.floorY or 0, def.pos[2]) * CFrame.Angles(0, math.rad(def.face), 0)
	local model, ctx = Contracts.zone(rc, rc.folder, {
		zone = def.zone,
		kind = def.kind,
		displayName = info.name,
		action = info.action,
		color = color,
		frame = frame,
		attributes = { StationId = def.id },
	})
	local w, d, h = def.size[1], def.size[2], def.height
	local podium = 5
	-- Innenteile wachsen mit der Podest-Breite (Entwurf für 56 Studs)
	local k = w / 56
	local neon = { material = Enum.Material.Neon, shadow = false }
	local up = CFrame.Angles(0, 0, math.pi / 2) -- Zylinder-Achse senkrecht

	-- Podest mit Treppe (Keil) zur Platz-Mitte
	Blocks.box(ctx, "Podium", V3(0, podium / 2, 0), V3(w, podium, d), rc.theme.stone)
	Blocks.part(ctx, "Stairs", CFrame.new(0, podium / 2, -d / 2 - 4), V3(16 * k, podium, 8), rc.theme.stone, { wedge = true, shadow = false })

	-- Glaszylinder mit Energie-Kern, Sockel und Deckel
	local tubeH = h - podium - 6
	Blocks.box(ctx, "CoreBase", V3(0, podium + 1.5, 4 * k), V3(20 * k, 3, 20 * k), bo.frame)
	Blocks.part(ctx, "Glass", CFrame.new(0, podium + 3 + tubeH / 2, 4 * k) * up, V3(tubeH, 16 * k, 16 * k), bo.glass, {
		shape = "Cylinder",
		transparency = 0.45,
		material = Enum.Material.Glass,
	})
	Blocks.part(ctx, "Energy", CFrame.new(0, podium + 3 + tubeH / 2, 4 * k) * up, V3(tubeH - 2, 6 * k, 6 * k), color, {
		shape = "Cylinder",
		material = Enum.Material.Neon,
		shadow = false,
	})
	Blocks.box(ctx, "CoreCap", V3(0, h - 1.5, 4 * k), V3(20 * k, 3, 20 * k), bo.frame)

	-- Seitentanks, Rohre, Bedienpulte
	for _, side in { -1, 1 } do
		Blocks.part(ctx, "Tank", CFrame.new(side * 19 * k, podium + 8 * k, 8 * k) * up, V3(16 * k, 9 * k, 9 * k), color, {
			shape = "Cylinder",
			transparency = 0.2,
		})
		Blocks.box(ctx, "Pipe", V3(side * 13 * k, podium + 17 * k, 8 * k), V3(12 * k, 2, 2), color, neon)
		Blocks.box(ctx, "Console", V3(side * 11 * k, podium + 2, -14 * k), V3(7, 4, 3), bo.frame)
		Blocks.box(ctx, "ConsoleScreen", V3(side * 11 * k, podium + 3, -14 * k - 1.6), V3(5, 2, 0.3), color, neon)
	end
	local light = model:FindFirstChild("Energy")
	if light and light:IsA("BasePart") then
		Blocks.light(light, color, 24, 1.2)
	end
	-- STUDIO-TEST: Prompt vor der Treppe erreichbar (14 Studs), Name über dem Zylinder lesbar?
	Contracts.finishZone(rc, model, ctx, V3(0, 3, -(d / 2 + 10)), V3(0, h + cfg.labels.above, 0))
end

return Fuser
