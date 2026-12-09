--!strict
--[[
	Regions/Fuser – Fusions-Maschine in der Nordost-Ecke des Platzes, Stufe B (Ausbau, 08.12.2026; seit dem
	Map-Polish 09.12.2026 in der Ecke rechts neben der Tribüne, schräg zur Platz-Mitte gedreht, face = 120).

	Vertrag: Zonen-Model "Lab" (Zone = "Lab", Kind = "Lab") wie das alte DNA-Labor, damit MenuController und
	LobbyController ohne Änderung das Fusions-Menü öffnen. Anzeigename "Fusions-Maschine" (Config/Map.luau
	text.zones). Lage und Grösse: Config/Map.luau stations (id "Fusion"). Vorne (Treppe, Prompt) zeigt zur Platz-Mitte.

	Aufbau (Innenmasse für 56 Studs Breite entworfen, wachsen mit k = Breite / 56):
	  achteckiges Podest mit Riffelblech und Leuchtkante, Treppe mit Geländer, Rückgehäuse mit Lüftung, Lampen und
	  2 Dampf-Ventilen; Kern: Sockel, Leuchtkragen, Glaszylinder, Energie-Säule (Neon), ForceField-Hülle, 3 schwebende
	  Energie-Ringe, Streben, Bänder, Deckel, Kuppel, Spule mit Funken-Spitze; 2 Seitentanks mit Flüssigkeit und
	  Blasen; Rohre in Pink und Lila mit Leuchtringen; 2 Bedienpulte mit Bildschirm, Knöpfen, Druckanzeige, Hebel.
	Effekte: Tag "LobbyFx", Attribut Fx = "Fuser" am Zonen-Model, Teile mit FxRole (Core, Shell, Ring, Spark, Steam,
	Liquid, PipeRing, Needle). Attribut `Working` am Zonen-Model: der LobbyFxController lässt die Maschine dann
	heller leuchten, Funken sprühen, Dampf ablassen, schneller pulsieren und die Druckanzeige steigen.

	Hook für andere Systeme (nur Server):
	  Fuser.setWorking(ageId?, on)      Working setzen (ageId nil = alle Zeitalter-Kopien)
	  Fuser.pulse(ageId?, seconds?)     Working für `seconds` (Standard Look.fuser.pulseSeconds), dann wieder aus
	  Fuser.getModel(ageId): Model?
	Aufrufen soll es LabService nach einer erfolgreichen Fusion (Lab.Fuse):
	  Fuser.pulse(MapService.getAgeOf(player))
	Ohne Map (Map.enabled = false) gibt es keine Modelle, die Aufrufe tun dann nichts.
	Python-Port: tools/mapview/detail_lobby.py (build_fuser).
]]

local Blocks = require(script.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Contracts)
local Kit = require(script.Parent.LobbyDetail.Kit)

local Look = Kit.Look
local WHITE = Kit.WHITE
local NEON = Kit.NEON

local Fuser = {}

local V3 = Vector3.new

--- Gebaute Maschinen je Zeitalter (nur, was dieser Server gebaut hat) und Puls-Zähler gegen überlappende Pulse.
local models: { [string]: Model } = {}
local pulseToken: { [string]: number } = {}

local function eachModel(ageId: string?, fn: (string, Model) -> ())
	if ageId then
		local model = models[ageId]
		if model and model.Parent then
			fn(ageId, model)
		end
		return
	end
	for id, model in models do
		if model.Parent then
			fn(id, model)
		end
	end
end

--- Fusion läuft (true) oder ruht (false). ageId nil = alle Kopien.
function Fuser.setWorking(ageId: string?, on: boolean)
	eachModel(ageId, function(id: string, model: Model)
		pulseToken[id] = (pulseToken[id] or 0) + 1
		model:SetAttribute("Working", on == true)
	end)
end

--- Working für `seconds` Sekunden einschalten (überlappende Pulse verlängern).
function Fuser.pulse(ageId: string?, seconds: number?)
	local duration = if type(seconds) == "number" and seconds > 0 then seconds else Look.fuser.pulseSeconds
	eachModel(ageId, function(id: string, model: Model)
		local token = (pulseToken[id] or 0) + 1
		pulseToken[id] = token
		model:SetAttribute("Working", true)
		task.delay(duration, function()
			if pulseToken[id] == token and model.Parent then
				model:SetAttribute("Working", false)
			end
		end)
	end)
end

function Fuser.getModel(ageId: string): Model?
	return models[ageId]
end

function Fuser.build(rc: Contracts.RegionCtx)
	local cfg = rc.config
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
	local st = Kit.style(rc)
	local col, mat = st.col, st.mat
	local lf = Look.fuser
	local fc = lf.colors
	local color = cfg.stationColors[def.zone]
	local model, c = Kit.zoneFor(rc, def, rc.folder)
	local w, dd, h = def.size[1], def.size[2], def.height
	local k = w / 56
	local pod = lf.podium
	local ch = lf.chamfer
	local podCol = col.stone:Lerp(col.metal, 0.5)

	-- Podest (Achteck), Riffelblech, Leuchtkante
	Blocks.box(c, "Podium", V3(0, pod / 2, 0), V3(w, pod, dd - 2 * ch), podCol, Kit.solid(mat.stone))
	Blocks.box(c, "Podium", V3(0, pod / 2, 0), V3(w - 2 * ch, pod, dd), podCol, Kit.solid(mat.stone))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Blocks.box(c, "PodiumCorner", V3(sx * (w / 2 - ch), pod / 2, sz * (dd / 2 - ch)), V3(ch * math.sqrt(2), pod, ch * math.sqrt(2)), podCol, Kit.solid(mat.stone, { yaw = 45 }))
		end
	end
	local pl = w - 2 * ch - 4
	Blocks.box(c, "PodiumPlate", V3(0, pod + 0.15, 0), V3(pl, 0.3, pl), col.metal, Kit.solid(mat.plate, { shadow = false }))
	local trim = Blocks.box(c, "PodiumTrim", V3(0, pod - 1, -dd / 2 - 0.15), V3(w - 2 * ch, 0.5, 0.3), color, Kit.deco(NEON))
	Kit.fx(trim, "Pulse")

	-- Treppe mit Geländer
	local nst = math.floor(lf.steps)
	local sd = lf.stepDepth
	local sw = 16 * k
	for i = 1, nst do
		Blocks.rect(c, "Stairs" .. i, -sw / 2, sw / 2, -dd / 2 - (nst + 1 - i) * sd, -dd / 2, 0, i * pod / nst, col.stoneLight, Kit.solid(mat.stone, { shadow = false }))
	end
	local zb, zt = -dd / 2 - nst * sd + sd / 2, -dd / 2 - sd / 2
	for _, side in { -1, 1 } do
		local x = side * (sw / 2 - 0.3)
		Kit.cylBetween(c, "StairRail", V3(x, pod / nst + 3, zb), V3(x, pod + 3, zt), 0.35, col.metalDark, Kit.deco(mat.metal))
		Kit.cylY(c, "StairPost", x, pod / nst, pod / nst + 3, zb, 0.45, col.metalDark, Kit.deco(mat.metal))
		Kit.cylY(c, "StairPost", x, pod, pod + 3, zt, 0.45, col.metalDark, Kit.deco(mat.metal))
	end

	-- Rückgehäuse mit Lüftung, Lampen, Dampf-Ventilen
	local hz = dd / 2 - 8
	local housing = Blocks.box(c, "Housing", V3(0, pod + 10, hz), V3(34 * k, 20, 12), col.metal, Kit.solid(mat.metal))
	Kit.slot(housing, "FuserHousing")
	Blocks.box(c, "HousingTop", V3(0, pod + 20.5, hz), V3(34 * k + 2, 1, 14), col.metalDark, Kit.solid(mat.metal))
	for i = 0, 2 do
		Blocks.box(c, "HousingVent", V3(0, pod + 13 + i * 2, hz - 6.1), V3(26 * k, 0.6, 0.3), col.metalDark, Kit.deco(mat.metal))
	end
	for _, lx in { -1, 1 } do
		local lamp = Blocks.box(c, "HousingLight", V3(lx * 15 * k, pod + 17, hz - 6.2), V3(1.4, 1.4, 0.4), color, Kit.deco(NEON))
		Kit.fx(lamp, "Pulse", { Phase = if lx < 0 then 0 else 0.7 })
	end
	for _, lx in { -1, 1 } do
		local vent = Blocks.box(c, "SteamVent", V3(lx * 12 * k, pod + 21.75, hz + 2), V3(2, 1.5, 2), col.metalDark, Kit.deco(mat.metal))
		Kit.role(vent, "Steam")
		Kit.emitter(vent, "fuserSteam")
	end

	-- Kern: Sockel, Kragen, Glas, Energie, Hülle, Ringe, Streben, Bänder, Deckel, Kuppel, Spule
	local cz = 4 * k
	local top = h - 3
	local coreBase = Kit.cylY(c, "CoreBase", 0, pod, pod + 3, cz, 20 * k, col.metalDark, Kit.solid(mat.metal))
	Kit.slot(coreBase, "FuserCore")
	local collar = Kit.cylY(c, "CoreCollar", 0, pod + 3, pod + 3.8, cz, 17.4 * k, color, Kit.deco(NEON))
	Kit.fx(collar, "Pulse")
	local glass = Kit.cylY(c, "Glass", 0, pod + 3, top, cz, 16 * k, col.glass, Kit.solid(Enum.Material.Glass, { transparency = 0.55, shadow = false }))
	glass.Reflectance = 0.2
	local energy = Kit.cylY(c, "Energy", 0, pod + 4, top - 1, cz, 6 * k, color, Kit.deco(NEON))
	Kit.role(energy, "Core")
	Kit.light(energy, color, 24, 1.2)
	Kit.emitter(energy, "fuserEnergy")
	local shell = Kit.cylY(c, "EnergyShell", 0, pod + 4, top - 1, cz, 12 * k, fc.shell, Kit.deco(Enum.Material.ForceField, { transparency = 0.6 }))
	Kit.role(shell, "Shell")
	for i, y in { pod + 9, pod + 17, pod + 25 } do
		local ring = Kit.cylY(c, "EnergyRing", 0, y, y + 0.5, cz, 13.4 * k, fc.ring, Kit.deco(NEON, { transparency = 0.2 }))
		Kit.role(ring, "Ring")
		ring:SetAttribute("Phase", i * 2.1)
	end
	local sr = 8.6 * k
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		Blocks.box(c, "CoreStrut", V3(math.cos(a) * sr, (pod + 3 + top) / 2, cz + math.sin(a) * sr), V3(1.2, top - pod - 3, 1.2), col.metalDark, Kit.solid(mat.metal))
	end
	for _, y in { pod + 13, pod + 24 } do
		Kit.cylY(c, "CoreBand", 0, y, y + 1, cz, 16 * k + 1.2, col.metalDark, Kit.deco(mat.metal))
	end
	Kit.cylY(c, "CoreCap", 0, top, top + 3, cz, 20 * k, col.metalDark, Kit.solid(mat.metal))
	Kit.ellipsoid(c, "CoreDome", CFrame.new(0, top + 3, cz), V3(16 * k, 6, 16 * k), col.metal, Kit.solid(mat.metal))
	Kit.cylY(c, "CoilRod", 0, top + 5, top + 11, cz, 1, col.metalDark, Kit.solid(mat.metal))
	for _, y in { top + 7, top + 9 } do
		Kit.cylY(c, "CoilRing", 0, y, y + 0.5, cz, 4, Look.colors.copper, Kit.deco(mat.metal))
	end
	local tip = Kit.ball(c, "CoilTip", V3(0, top + 11.5, cz), 2, fc.ring, Kit.deco(NEON))
	Kit.role(tip, "Spark")
	Kit.emitter(tip, "fuserSparks")

	-- Seitentanks mit Flüssigkeit und Blasen
	local tz = 8 * k
	local tankTop = pod + 1.5 + 14 * k
	for _, side in { -1, 1 } do
		local tx = side * 19 * k
		local liq = if side < 0 then fc.liquid else fc.liquidAlt
		local tankBase = Kit.cylY(c, "TankBase", tx, pod, pod + 1.5, tz, 10 * k, col.metalDark, Kit.solid(mat.metal))
		Kit.slot(tankBase, "FuserTank")
		local tg = Kit.cylY(c, "TankGlass", tx, pod + 1.5, tankTop, tz, 9 * k, col.glass, Kit.solid(Enum.Material.Glass, { transparency = 0.45, shadow = false }))
		tg.Reflectance = 0.2
		local liquid = Kit.cylY(c, "TankLiquid", tx, pod + 1.6, pod + 1.6 + 10 * k, tz, 8.2 * k, liq, Kit.deco(NEON, { transparency = 0.2 }))
		Kit.role(liquid, "Liquid")
		Kit.emitter(liquid, "fuserBubbles")
		Kit.cylY(c, "TankCap", tx, tankTop, tankTop + 1.5, tz, 10 * k, col.metalDark, Kit.solid(mat.metal))
		Kit.ellipsoid(c, "TankDome", CFrame.new(tx, tankTop + 1.5, tz), V3(8 * k, 3, 8 * k), col.metal, Kit.solid(mat.metal))
	end

	-- Rohre (Pink/Lila) mit Leuchtringen
	local py = top + 1.5
	for _, side in { -1, 1 } do
		local tx = side * 19 * k
		local pc = if side < 0 then fc.pipe else fc.pipeAlt
		Kit.cylY(c, "PipeUp", tx, tankTop + 2.5, py, tz, 1.8, pc, Kit.solid(Enum.Material.SmoothPlastic))
		Kit.ball(c, "PipeElbow", V3(tx, py, tz), 2.6, pc, Kit.deco(Enum.Material.SmoothPlastic))
		Kit.cylBetween(c, "PipeOver", V3(tx, py, tz), V3(side * 10 * k, py, cz + 1), 1.8, pc, Kit.solid(Enum.Material.SmoothPlastic))
		for i, y in { tankTop + 6, tankTop + 11 } do
			local ring = Kit.cylY(c, "PipeRing", tx, y, y + 0.6, tz, 2.6, pc:Lerp(WHITE, 0.3), Kit.deco(NEON))
			Kit.role(ring, "PipeRing")
			ring:SetAttribute("Phase", i * 0.8 + (if side < 0 then 0 else 0.4))
		end
		Kit.cylBetween(c, "PipeLow", V3(side * 15 * k, pod + 1, tz), V3(side * 10 * k, pod + 1, cz), 1.6, if side < 0 then fc.pipeAlt else fc.pipe, Kit.deco(Enum.Material.SmoothPlastic))
	end
	for _, entry in { { -6, pod + 9, fc.pipe }, { 6, pod + 19, fc.pipeAlt } } do
		local x, y, pc = entry[1] :: number, entry[2] :: number, entry[3] :: Color3
		Kit.cylBetween(c, "PipeBack", V3(x * k, y, hz - 6), V3(x * k, y, cz + 8 * k - 0.3), 1.8, pc, Kit.solid(Enum.Material.SmoothPlastic))
		Kit.cylZ(c, "PipeFlange", x * k, y, hz - 6.6, hz - 5.8, 2.8, col.metalDark, Kit.deco(mat.metal))
	end

	-- Bedienpulte mit Bildschirm, Knöpfen, Druckanzeige und Hebel
	local red = Color3.fromRGB(255, 61, 110)
	local buttons = { red, Color3.fromRGB(91, 224, 91), Color3.fromRGB(255, 197, 49) }
	for _, side in { -1, 1 } do
		local x, z = side * 11 * k, -14 * k
		local console = Blocks.box(c, "Console", V3(x, pod + 1.5, z), V3(7, 3, 3), col.metalDark, Kit.solid(mat.metal))
		Kit.slot(console, "FuserConsole")
		Kit.wedge(c, "ConsoleTop", CFrame.new(x, pod + 3.6, z), V3(7, 1.2, 3), col.metalDark, Kit.solid(mat.metal))
		local alpha = math.atan2(1.2, 3)
		local screen = Blocks.part(c, "ConsoleScreen", CFrame.new(x, pod + 3.6 + math.cos(alpha) * 0.1, z - math.sin(alpha) * 0.1) * CFrame.Angles(math.pi / 2 - alpha, 0, 0), V3(5.4, 2.2, 0.15), color, Kit.deco(NEON))
		Kit.fx(screen, "Pulse", { Phase = if side < 0 then 0.3 else 1.0 })
		for i, bc in buttons do
			Kit.cylZ(c, "ConsoleButton", x - 2.6 + (i - 1) * 1.0, pod + 1.6, z - 1.65, z - 1.45, 0.6, bc, Kit.deco(NEON))
		end
		Kit.cylZ(c, "GaugeDial", x + 1.8, pod + 1.7, z - 1.7, z - 1.5, 1.8, WHITE, Kit.deco(Enum.Material.SmoothPlastic))
		local needle = Blocks.box(c, "GaugeNeedle", V3(x + 1.8, pod + 1.7 + 0.35, z - 1.78), V3(0.15, 0.8, 0.1), red, Kit.deco(Enum.Material.SmoothPlastic))
		Kit.role(needle, "Needle")
		-- Drehpunkt = Mitte der Anzeige (0.35 unter der Nadel-Mitte, lokal)
		needle:SetAttribute("PivotOffset", 0.35)
		Kit.cylBetween(c, "Lever", V3(x + 2.8, pod + 4.2, z + 0.5), V3(x + 2.8, pod + 5.8, z), 0.3, col.metal, Kit.deco(mat.metal))
		Kit.ball(c, "LeverKnob", V3(x + 2.8, pod + 5.9, z - 0.05), 0.8, red, Kit.deco(Enum.Material.SmoothPlastic))
	end
	for _, lx in { -1, 1 } do
		Blocks.box(c, "FloorLight", V3(lx * 10 * k, pod + 0.35, -dd / 2 + 9), V3(0.6, 0.12, 12), color, Kit.deco(NEON))
	end

	-- STUDIO-TEST: Prompt vor der Treppe erreichbar (14 Studs), Name über dem Zylinder lesbar?
	Contracts.finishZone(rc, model, c, V3(0, 3, -(dd / 2 + 10)), V3(0, h + cfg.labels.above, 0))
	model:SetAttribute("Working", false)
	Kit.fx(model, "Fuser")
	models[rc.age.id] = model
end

return Fuser
