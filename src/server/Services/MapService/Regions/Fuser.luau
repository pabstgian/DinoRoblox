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
	HQ-Umbau 11.12.2026 (Wunsch des Nutzers): steht in der Fusions-Nische (Config/Map.luau lobby.fuserNook)
	direkt am Boden, ohne Podest und Treppe: flache Riffelblech-Platte (Look.fuser.base) mit Leuchtkanten und
	Warnstreifen. Mehr Details und Material-Texturen (DiamondPlate, Metal, CorrodedMetal, Glas, Neon, ForceField):
	Rückgehäuse mit Wandpaneelen, Lüftungslamellen, Status-Bildschirmen, Pegelbalken, Nieten, Warnbalken,
	Abgas-Schloten (Dampf), Seitentürmen und Warnleuchten; Kern mit dreistufigem Sockel, Bolzenkranz, 6 Streben mit
	Haltern, DNA-Doppelhelix im Glas, 4 Energie-Ringen, gestuftem Deckel und Tesla-Spule; Seitentanks mit Füssen,
	Käfig-Stäben, Pegelmarken und Handrad; 2 Einfüll-Kapseln vorne (schwebende Kugel, Rohr zum Kern); 2 Bedienpulte
	mit Tastatur, Antenne, Druckanzeige und Hebel; Bodenkabel, Fusions-Feld vor der Maschine, Poller.
	Masse wachsen waagrecht mit k = Breite / 56, senkrecht mit kv = Höhe / 38.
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
	local color: Color3 = cfg.stationColors[def.zone]
	local model, c = Kit.zoneFor(rc, def, rc.folder)
	local w, dd, h = def.size[1], def.size[2], def.height
	local k = w / 56
	local kv = h / 38
	local B = lf.base or 0.8
	local MD, MT = col.metalDark, col.metal
	local METAL, PLATE = mat.metal, mat.plate
	local RUST = Enum.Material.CorrodedMetal
	local SMOOTH = Enum.Material.SmoothPlastic
	local GLASS = Enum.Material.Glass
	local YELLOW = Color3.fromRGB(255, 197, 49)
	local BLACKISH = Color3.fromRGB(32, 32, 38)
	local RED = Color3.fromRGB(255, 61, 110)
	local GREEN = Color3.fromRGB(91, 224, 91)
	local ORANGE = Color3.fromRGB(255, 140, 40)
	local panelCol = MT:Lerp(MD, 0.45)
	local copper: Color3 = Look.colors.copper

	-- Warnstreifen (gelb/schwarz) entlang x von x0 bis x1 bei z, Höhe y
	local function hazard(name: string, x0: number, x1: number, z: number, y: number, depth: number, n: number)
		local seg = (x1 - x0) / n
		for i = 0, n - 1 do
			Blocks.box(c, name, V3(x0 + (i + 0.5) * seg, y, z), V3(seg, 0.12, depth), if i % 2 == 0 then YELLOW else BLACKISH, Kit.deco(SMOOTH))
		end
	end
	-- Nieten-Reihe auf einer Vorderseite (Blick -z)
	local function rivets(name: string, x0: number, x1: number, y: number, z: number, n: number)
		for i = 0, n - 1 do
			local x = x0 + (x1 - x0) * (if n > 1 then i / (n - 1) else 0.5)
			Kit.cylZ(c, name, x, y, z - 0.18, z, 0.45, MD, Kit.deco(METAL))
		end
	end

	-------------------------------------------------------------------
	-- Bodenplatte (Achteck, direkt am Boden), Riffelblech, Leuchtkanten, Warnstreifen
	-------------------------------------------------------------------
	local ch = 8 * k
	local baseCol = MD:Lerp(MT, 0.35)
	Blocks.box(c, "BasePlate", V3(0, B / 2, 0), V3(w, B, dd - 2 * ch), baseCol, Kit.solid(PLATE))
	Blocks.box(c, "BasePlate", V3(0, B / 2, 0), V3(w - 2 * ch, B, dd), baseCol, Kit.solid(PLATE))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Blocks.box(c, "BaseCorner", V3(sx * (w / 2 - ch), B / 2, sz * (dd / 2 - ch)), V3(ch * math.sqrt(2), B, ch * math.sqrt(2)), baseCol, Kit.solid(PLATE, { yaw = 45 }))
		end
	end
	local inner = w - 2 * ch - 2
	Blocks.box(c, "BaseInlay", V3(0, B + 0.06, 1), V3(inner, 0.12, dd - 2 * ch - 4), MT, Kit.deco(PLATE))
	local trimFront = Blocks.box(c, "BaseTrim", V3(0, B - 0.25, -dd / 2 - 0.1), V3(w - 2 * ch, 0.35, 0.25), color, Kit.deco(NEON))
	Kit.fx(trimFront, "Pulse")
	for _, sx in { -1, 1 } do
		local side = Blocks.box(c, "BaseTrim", V3(sx * (w / 2 + 0.1), B - 0.25, 0), V3(0.25, 0.35, dd - 2 * ch), color, Kit.deco(NEON))
		Kit.fx(side, "Pulse", { Phase = 0.5 })
		-- Abschrägung vorne
		local cx, cz = sx * (w / 2 - ch / 2), -dd / 2 + ch / 2
		Blocks.box(c, "BaseTrim", V3(cx + sx * 0.07, B - 0.25, cz - 0.07), V3(ch * math.sqrt(2), 0.35, 0.25), color, Kit.deco(NEON, { yaw = sx * 45 }))
	end
	hazard("BaseHazard", -(w / 2 - ch), w / 2 - ch, -dd / 2 + 1.2, B + 0.07, 1.6, 14)

	-------------------------------------------------------------------
	-- Rückgehäuse: Fuss, Körper, Paneele, Lamellen, Bildschirme, Pegelbalken, Nieten, Warnbalken
	-------------------------------------------------------------------
	local HW, HH, HD = 40 * k, 24 * kv, 10
	local hz = dd / 2 - HD / 2 - 1
	local zf = hz - HD / 2 -- Vorderseite des Gehäuses
	Blocks.box(c, "HousingFoot", V3(0, B + 0.8, hz), V3(HW + 1.6, 1.6, HD + 1.4), MD, Kit.solid(RUST))
	local housing = Blocks.box(c, "Housing", V3(0, B + 1.6 + (HH - 1.6) / 2, hz), V3(HW, HH - 1.6, HD), MT, Kit.solid(METAL))
	Kit.slot(housing, "FuserHousing")
	Blocks.box(c, "HousingTop", V3(0, B + HH + 0.5, hz), V3(HW + 2, 1, HD + 2), MD, Kit.solid(METAL))
	Blocks.box(c, "HousingTrim", V3(0, B + HH - 0.6, zf - 0.08), V3(HW, 0.3, 0.2), color, Kit.deco(NEON))
	hazard("HousingHazard", -HW / 2 + 0.5, HW / 2 - 0.5, zf - 0.1, B + HH + 1.06, 1.6, 16)
	local px0, px1 = 12.5 * k, HW / 2 - 1
	local pw = px1 - px0
	for _, sx in { -1, 1 } do
		local pcx = sx * (px0 + pw / 2)
		-- Wandpaneel mit Fugen
		Blocks.box(c, "HousingPanel", V3(pcx, B + 2 + (HH - 4) / 2, zf - 0.1), V3(pw, HH - 4, 0.2), panelCol, Kit.deco(METAL))
		for _, f in { -0.33, 0.33 } do
			Blocks.box(c, "PanelSeam", V3(pcx + f * pw, B + 2 + (HH - 4) / 2, zf - 0.22), V3(0.18, HH - 4, 0.06), MD, Kit.deco(METAL))
		end
		-- Lüftungslamellen unten
		for i = 0, 5 do
			Blocks.part(c, "HousingVent", CFrame.new(pcx, B + 3 + i * 0.75, zf - 0.35) * CFrame.Angles(math.rad(-30), 0, 0), V3(pw - 2, 0.12, 0.6), MD, Kit.deco(METAL))
		end
		-- Status-Bildschirm mit Rahmen
		local sy = B + HH * 0.62
		Blocks.box(c, "ScreenBezel", V3(pcx, sy, zf - 0.3), V3(pw * 0.7, 4.2, 0.3), BLACKISH, Kit.deco(METAL))
		local screen = Blocks.box(c, "StatusScreen", V3(pcx, sy, zf - 0.47), V3(pw * 0.62, 3.4, 0.08), color:Lerp(Kit.WHITE, 0.15), Kit.deco(NEON))
		Kit.fx(screen, "Pulse", { Phase = if sx < 0 then 0 else 0.9 })
		-- Pegelbalken
		for i, bc in { GREEN, YELLOW, RED } do
			local bar = Blocks.box(c, "LevelBar", V3(pcx - pw * 0.25 + (i - 1) * pw * 0.25, B + HH * 0.42, zf - 0.3), V3(pw * 0.15, 1.1 + i * 0.3, 0.2), bc, Kit.deco(NEON))
			Kit.fx(bar, "Pulse", { Phase = i * 0.6 + (if sx < 0 then 0 else 0.3) })
		end
		rivets("Rivet", px0 + 0.6, px1 - 0.6, B + HH - 1.4, zf - 0.2, 5)
		rivets("Rivet", px0 + 0.6, px1 - 0.6, B + 2.4, zf - 0.2, 5)
		-- Seitenturm mit Bändern, Deckel und Leuchtring
		local tx = sx * (HW / 2 + 2.4)
		Kit.cylY(c, "Tower", tx, B, B + HH + 4, hz, 4.6, MT, Kit.solid(METAL))
		for _, y in { B + 2, B + HH * 0.5, B + HH } do
			Kit.cylY(c, "TowerBand", tx, y, y + 0.6, hz, 5.2, MD, Kit.deco(METAL))
		end
		Kit.cylY(c, "TowerCap", tx, B + HH + 4, B + HH + 4.8, hz, 5.4, MD, Kit.solid(METAL))
		local tring = Kit.cylY(c, "TowerGlow", tx, B + HH + 2.6, B + HH + 3.1, hz, 4.8, color, Kit.deco(NEON))
		Kit.fx(tring, "Pulse", { Phase = if sx < 0 then 0.2 else 1.1 })
		-- Warnleuchte auf dem Turm
		local beacon = Kit.ball(c, "WarnBeacon", V3(tx, B + HH + 5.6, hz), 1.6, ORANGE, Kit.deco(NEON))
		Kit.fx(beacon, "Pulse", { Phase = if sx < 0 then 0 else 0.7 })
		Kit.light(beacon, ORANGE, 12, 0.8)
		-- Abgas-Schlot mit Dampf
		local ex = sx * 11 * k
		Kit.cylY(c, "Stack", ex, B + HH + 1, B + HH + 6.5, hz + 1.5, 3, MD, Kit.solid(RUST))
		for _, y in { B + HH + 2.5, B + HH + 5 } do
			Kit.cylY(c, "StackRing", ex, y, y + 0.4, hz + 1.5, 3.5, MT, Kit.deco(METAL))
		end
		local vent = Kit.cylY(c, "SteamVent", ex, B + HH + 6.5, B + HH + 7.1, hz + 1.5, 3.7, MD, Kit.deco(METAL))
		Kit.role(vent, "Steam")
		Kit.emitter(vent, "fuserSteam")
	end

	-------------------------------------------------------------------
	-- Kern: Sockel (3 Stufen, Bolzen), Kragen, Glas, Energie, Hülle, Ringe, Helix, Streben, Bänder, Deckel, Spule
	-------------------------------------------------------------------
	local cz = 0
	local top = h - 6 * kv
	local y1, y2, y3 = B + 1.2, B + 2.4, B + 3.4
	local coreBase = Kit.cylY(c, "CoreBase", 0, B, y1, cz, 25 * k, MD, Kit.solid(METAL))
	Kit.slot(coreBase, "FuserCore")
	Kit.cylY(c, "CoreBase", 0, y1, y2, cz, 22.5 * k, MT, Kit.solid(PLATE))
	Kit.cylY(c, "CoreBase", 0, y2, y3, cz, 20 * k, MD, Kit.solid(METAL))
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		Kit.cylY(c, "CoreBolt", math.cos(a) * 11.7 * k, y1, y1 + 0.3, cz + math.sin(a) * 11.7 * k, 0.6, MT:Lerp(Kit.WHITE, 0.2), Kit.deco(METAL))
	end
	local collar = Kit.cylY(c, "CoreCollar", 0, y3, y3 + 0.6, cz, 18.2 * k, color, Kit.deco(NEON))
	Kit.fx(collar, "Pulse")
	local gd = 16.5 * k
	local glass = Kit.cylY(c, "Glass", 0, y3 + 0.6, top, cz, gd, col.glass, Kit.solid(GLASS, { transparency = 0.62, shadow = false }))
	glass.Reflectance = 0.25
	local energy = Kit.cylY(c, "Energy", 0, y3 + 1, top - 1, cz, 5.5 * k, color, Kit.deco(NEON))
	Kit.role(energy, "Core")
	Kit.light(energy, color, 26, 1.2)
	Kit.emitter(energy, "fuserEnergy")
	local shell = Kit.cylY(c, "EnergyShell", 0, y3 + 1, top - 1, cz, 11.5 * k, fc.shell, Kit.deco(Enum.Material.ForceField, { transparency = 0.6 }))
	Kit.role(shell, "Shell")
	local span = top - y3 - 2
	for i = 1, 4 do
		local y = y3 + 1 + span * i / 5
		local ring = Kit.cylY(c, "EnergyRing", 0, y, y + 0.45, cz, 13.6 * k, fc.ring, Kit.deco(NEON, { transparency = 0.2 }))
		Kit.role(ring, "Ring")
		ring:SetAttribute("Phase", i * 1.6)
	end
	-- DNA-Doppelhelix um die Energie-Säule
	local hr = 3.9 * k
	local hy0, hy1 = y3 + 2.5, top - 2.5
	local nh = 10
	for i = 0, nh - 1 do
		local t = i / (nh - 1)
		local y = hy0 + (hy1 - hy0) * t
		local a = t * math.pi * 3
		local p1 = V3(math.cos(a) * hr, y, cz + math.sin(a) * hr)
		local p2 = V3(-math.cos(a) * hr, y, cz - math.sin(a) * hr)
		Kit.ball(c, "HelixNode", p1, 1.1, fc.pipe, Kit.deco(NEON))
		Kit.ball(c, "HelixNode", p2, 1.1, fc.pipeAlt, Kit.deco(NEON))
		if i % 2 == 0 then
			Kit.cylBetween(c, "HelixRung", p1, p2, 0.3, fc.ring, Kit.deco(NEON, { transparency = 0.3 }))
		end
	end
	-- Streben mit Haltern
	local sr = 9 * k
	for i = 0, 5 do
		-- Winkel 0, 60, ... : vorne (-z) bleibt die Mitte frei, Blick auf Helix und Energie
		local a = i * math.pi / 3
		local sx, sz = math.cos(a) * sr, cz + math.sin(a) * sr
		Blocks.box(c, "CoreStrut", V3(sx, (y3 + top) / 2, sz), V3(1, top - y3, 1), MD, Kit.solid(METAL, { yaw = -math.deg(a) }))
		for _, y in { y3 + 0.8, top - 0.8 } do
			Blocks.box(c, "StrutBracket", V3(sx, y, sz), V3(1.8, 1.4, 1.8), MT, Kit.deco(METAL, { yaw = -math.deg(a) }))
		end
	end
	for i = 1, 3 do
		local y = y3 + span * (i - 0.5) / 3 + 1
		Kit.cylY(c, "CoreBand", 0, y, y + 0.7, cz, gd + 1.2, MD, Kit.deco(METAL))
	end
	-- Deckel gestuft, Leuchtring, Bolzen, Kuppel
	Kit.cylY(c, "CoreCap", 0, top, top + 2, cz, 20 * k, MD, Kit.solid(METAL))
	local capGlow = Kit.cylY(c, "CapGlow", 0, top + 2, top + 2.3, cz, 18.6 * k, color, Kit.deco(NEON))
	Kit.fx(capGlow, "Pulse", { Phase = 0.4 })
	Kit.cylY(c, "CoreCap", 0, top + 2.3, top + 3.3, cz, 17 * k, MT, Kit.solid(PLATE))
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Kit.cylY(c, "CapBolt", math.cos(a) * 9.3 * k, top + 2, top + 2.35, cz + math.sin(a) * 9.3 * k, 0.6, MT:Lerp(Kit.WHITE, 0.2), Kit.deco(METAL))
	end
	Kit.ellipsoid(c, "CoreDome", CFrame.new(0, top + 3.3, cz), V3(15 * k, 5, 15 * k), MT, Kit.solid(METAL))
	-- Tesla-Spule mit Kupfer-Ringen und Funken-Spitze
	Kit.cylY(c, "CoilRod", 0, top + 5, top + 12, cz, 1, MD, Kit.solid(METAL))
	for i, d in { 5, 4.3, 3.6, 2.9 } do
		local y = top + 5.6 + (i - 1) * 1.5
		Kit.cylY(c, "CoilRing", 0, y, y + 0.5, cz, d, copper, Kit.deco(Enum.Material.Metal))
	end
	local tip = Kit.ball(c, "CoilTip", V3(0, top + 12.6, cz), 2.2, fc.ring, Kit.deco(NEON))
	Kit.role(tip, "Spark")
	Kit.emitter(tip, "fuserSparks")

	-------------------------------------------------------------------
	-- Seitentanks: Füsse, Sockel, Glas, Flüssigkeit, Käfig, Pegel, Handrad, Deckel
	-------------------------------------------------------------------
	local tz = 5 * k
	local tankTop = B + 2 + 15 * kv
	local td = 9.4 * k
	for _, side in { -1, 1 } do
		local tx = side * 19.5 * k
		local liq = if side < 0 then fc.liquid else fc.liquidAlt
		for _, f in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			Blocks.box(c, "TankFoot", V3(tx + f[1] * td * 0.38, B + 0.5, tz + f[2] * td * 0.38), V3(1.4, 1, 1.4), MD, Kit.deco(RUST, { yaw = 45 }))
		end
		local tankBase = Kit.cylY(c, "TankBase", tx, B + 0.5, B + 1.5, tz, td + 1.2, MD, Kit.solid(METAL))
		Kit.slot(tankBase, "FuserTank")
		Kit.cylY(c, "TankBase", tx, B + 1.5, B + 2, tz, td + 0.4, MT, Kit.solid(PLATE))
		local tg = Kit.cylY(c, "TankGlass", tx, B + 2, tankTop, tz, td, col.glass, Kit.solid(GLASS, { transparency = 0.45, shadow = false }))
		tg.Reflectance = 0.25
		local liquid = Kit.cylY(c, "TankLiquid", tx, B + 2.1, B + 2.1 + 10 * kv, tz, td - 0.8, liq, Kit.deco(NEON, { transparency = 0.2 }))
		Kit.role(liquid, "Liquid")
		Kit.emitter(liquid, "fuserBubbles")
		for i = 0, 3 do
			local a = math.pi / 4 + i * math.pi / 2
			Kit.cylY(c, "TankBar", tx + math.cos(a) * (td / 2 + 0.3), B + 2, tankTop, tz + math.sin(a) * (td / 2 + 0.3), 0.5, MD, Kit.deco(METAL))
		end
		Kit.cylY(c, "TankBand", tx, (B + 2 + tankTop) / 2, (B + 2 + tankTop) / 2 + 0.5, tz, td + 0.9, MD, Kit.deco(METAL))
		for i = 1, 3 do
			local y = B + 2 + (tankTop - B - 2) * i / 4
			Blocks.box(c, "TankTick", V3(tx, y, tz - td / 2 - 0.15), V3(1.4, 0.18, 0.1), Kit.WHITE, Kit.deco(NEON))
		end
		Kit.cylY(c, "TankCap", tx, tankTop, tankTop + 1.5, tz, td + 1.2, MD, Kit.solid(METAL))
		Kit.ellipsoid(c, "TankDome", CFrame.new(tx, tankTop + 1.5, tz), V3(td - 1, 3, td - 1), MT, Kit.solid(METAL))
		-- Handrad vorne am Sockel
		local vz = tz - td / 2 - 0.9
		Kit.cylZ(c, "ValveStem", tx + side * 2.4, B + 1.2, vz + 0.2, vz + 1, 0.4, MD, Kit.deco(METAL))
		Kit.cylZ(c, "ValveWheel", tx + side * 2.4, B + 1.2, vz, vz + 0.2, 1.8, RED, Kit.deco(SMOOTH))
		Blocks.box(c, "ValveSpoke", V3(tx + side * 2.4, B + 1.2, vz - 0.05), V3(1.6, 0.2, 0.1), MD, Kit.deco(METAL))
		Blocks.box(c, "ValveSpoke", V3(tx + side * 2.4, B + 1.2, vz - 0.05), V3(0.2, 1.6, 0.1), MD, Kit.deco(METAL))
	end

	-------------------------------------------------------------------
	-- Rohre (Pink/Lila) mit Flanschen, Schellen und Leuchtringen
	-------------------------------------------------------------------
	local py = top + 1
	for _, side in { -1, 1 } do
		local tx = side * 19.5 * k
		local pc = if side < 0 then fc.pipe else fc.pipeAlt
		Kit.cylY(c, "PipeUp", tx, tankTop + 2.5, py, tz, 1.8, pc, Kit.solid(SMOOTH))
		Kit.cylY(c, "PipeFlange", tx, tankTop + 2.5, tankTop + 3, tz, 2.6, MD, Kit.deco(METAL))
		Kit.ball(c, "PipeElbow", V3(tx, py, tz), 2.6, pc, Kit.deco(SMOOTH))
		local over = V3(side * 10 * k, py, cz)
		Kit.cylBetween(c, "PipeOver", V3(tx, py, tz), over, 1.8, pc, Kit.solid(SMOOTH))
		Kit.cylBetween(c, "PipeFlange", V3(tx, py, tz):Lerp(over, 0.9), V3(tx, py, tz):Lerp(over, 0.95), 2.6, MD, Kit.deco(METAL))
		for i, y in { tankTop + 5, tankTop + 9 } do
			if y + 0.6 < py - 1 then
				local ring = Kit.cylY(c, "PipeRing", tx, y, y + 0.6, tz, 2.6, pc:Lerp(WHITE, 0.3), Kit.deco(NEON))
				Kit.role(ring, "PipeRing")
				ring:SetAttribute("Phase", i * 0.8 + (if side < 0 then 0 else 0.4))
			end
		end
		-- Bodenrohr Tank -> Kern-Sockel mit Schellen
		local a0, a1 = V3(side * 15 * k, B + 0.9, tz), V3(side * 11.5 * k, B + 0.9, cz + 1)
		Kit.cylBetween(c, "PipeLow", a0, a1, 1.4, if side < 0 then fc.pipeAlt else fc.pipe, Kit.deco(SMOOTH))
		Kit.cylBetween(c, "PipeClamp", a0:Lerp(a1, 0.45), a0:Lerp(a1, 0.55), 1.9, MD, Kit.deco(METAL))
	end
	for _, entry in { { -6, B + 9 * kv, fc.pipe }, { 6, B + 18 * kv, fc.pipeAlt } } do
		local x, y, pc = entry[1] :: number, entry[2] :: number, entry[3] :: Color3
		Kit.cylBetween(c, "PipeBack", V3(x * k, y, zf), V3(x * k, y, cz + gd / 2 - 0.3), 1.8, pc, Kit.solid(SMOOTH))
		Kit.cylZ(c, "PipeFlange", x * k, y, zf - 0.6, zf, 2.8, MD, Kit.deco(METAL))
	end

	-------------------------------------------------------------------
	-- Einfüll-Kapseln vorne (je ein Dino hinein, Rohr zum Kern)
	-------------------------------------------------------------------
	for _, side in { -1, 1 } do
		local px, pz = side * 17 * k, -15 * k
		local oc = if side < 0 then fc.liquid else fc.liquidAlt
		Kit.cylY(c, "PodBase", px, B, B + 1, pz, 6.6, MD, Kit.solid(METAL))
		local pring = Kit.cylY(c, "PodGlow", px, B + 1, B + 1.3, pz, 6, oc, Kit.deco(NEON))
		Kit.fx(pring, "Pulse", { Phase = if side < 0 then 0.3 else 1.2 })
		Kit.cylY(c, "PodRim", px, B + 1.3, B + 1.8, pz, 5.6, MT, Kit.solid(PLATE))
		local pg = Kit.cylY(c, "PodGlass", px, B + 1.8, B + 5.4, pz, 5, col.glass, Kit.solid(GLASS, { transparency = 0.5, shadow = false }))
		pg.Reflectance = 0.25
		local orb = Kit.ball(c, "PodOrb", V3(px, B + 3.6, pz), 2, oc, Kit.deco(NEON, { transparency = 0.1 }))
		Kit.role(orb, "Ring")
		orb:SetAttribute("Phase", if side < 0 then 0.5 else 2.0)
		Kit.cylY(c, "PodCap", px, B + 5.4, B + 6, pz, 5.6, MD, Kit.solid(METAL))
		Kit.ellipsoid(c, "PodDome", CFrame.new(px, B + 6, pz), V3(5, 2, 5), MT, Kit.solid(METAL))
		Kit.ball(c, "PodLamp", V3(px, B + 7, pz), 0.7, oc, Kit.deco(NEON))
		local p0, p1 = V3(px - side * 2.6, B + 0.7, pz + 1.5), V3(side * 9.5 * k, B + 0.7, cz - 7 * k)
		Kit.cylBetween(c, "PodPipe", p0, p1, 1.2, oc, Kit.deco(SMOOTH))
		Kit.cylBetween(c, "PipeClamp", p0:Lerp(p1, 0.5), p0:Lerp(p1, 0.58), 1.7, MD, Kit.deco(METAL))
	end

	-------------------------------------------------------------------
	-- Bedienpulte: Körper, Bildschirm mit Rahmen, Tastatur, Knöpfe, Druckanzeige, Hebel, Antenne, Lüftung
	-------------------------------------------------------------------
	local buttons = { RED, GREEN, YELLOW }
	for _, side in { -1, 1 } do
		local x, z = side * 8 * k, -17 * k
		Blocks.box(c, "ConsoleFoot", V3(x, B + 0.2, z), V3(7.6, 0.4, 3.6), MD, Kit.deco(RUST))
		local console = Blocks.box(c, "Console", V3(x, B + 1.7, z), V3(7, 3, 3), MD, Kit.solid(METAL))
		Kit.slot(console, "FuserConsole")
		Kit.wedge(c, "ConsoleTop", CFrame.new(x, B + 3.8, z), V3(7, 1.2, 3), MD, Kit.solid(METAL))
		local alpha = math.atan2(1.2, 3)
		local function onSlope(dx: number, along: number, out: number, size: Vector3, cc: Color3, name: string)
			local cf = CFrame.new(x + dx, B + 3.8, z) * CFrame.Angles(math.pi / 2 - alpha, 0, 0)
			return Blocks.part(c, name, cf * CFrame.new(0, along, -out), size, cc, Kit.deco(NEON))
		end
		local bez = onSlope(0, 0.35, 0.08, V3(5.8, 1.9, 0.1), BLACKISH, "ScreenBezel")
		bez.Material = METAL
		local screen = onSlope(0, 0.35, 0.15, V3(5.2, 1.5, 0.06), color, "ConsoleScreen")
		Kit.fx(screen, "Pulse", { Phase = if side < 0 then 0.3 else 1.0 })
		for i = 0, 5 do
			local key = onSlope(-2.5 + i * 1.0, -1.0, 0.1, V3(0.7, 0.45, 0.12), if i % 2 == 0 then Kit.WHITE else fc.ring, "ConsoleKey")
			key.Material = SMOOTH
		end
		for i, bc in buttons do
			Kit.cylZ(c, "ConsoleButton", x - 2.6 + (i - 1) * 1.0, B + 1.8, z - 1.65, z - 1.45, 0.6, bc, Kit.deco(NEON))
		end
		for i = 0, 2 do
			Blocks.box(c, "ConsoleVent", V3(x - 2.6 + 1.0, B + 0.9 + i * 0.35, z - 1.53), V3(3, 0.12, 0.08), BLACKISH, Kit.deco(METAL))
		end
		Kit.cylZ(c, "GaugeRim", x + 1.8, B + 1.9, z - 1.68, z - 1.5, 2.1, MT, Kit.deco(METAL))
		Kit.cylZ(c, "GaugeDial", x + 1.8, B + 1.9, z - 1.72, z - 1.52, 1.8, WHITE, Kit.deco(SMOOTH))
		local needle = Blocks.box(c, "GaugeNeedle", V3(x + 1.8, B + 1.9 + 0.35, z - 1.8), V3(0.15, 0.8, 0.1), RED, Kit.deco(SMOOTH))
		Kit.role(needle, "Needle")
		-- Drehpunkt = Mitte der Anzeige (0.35 unter der Nadel-Mitte, lokal)
		needle:SetAttribute("PivotOffset", 0.35)
		Kit.cylBetween(c, "Lever", V3(x + 2.8, B + 4.4, z + 0.5), V3(x + 2.8, B + 6, z), 0.3, MT, Kit.deco(METAL))
		Kit.ball(c, "LeverKnob", V3(x + 2.8, B + 6.1, z - 0.05), 0.8, RED, Kit.deco(SMOOTH))
		Kit.cylY(c, "Antenna", x - side * 3, B + 4.4, B + 7.4, z + 1.1, 0.2, MD, Kit.deco(METAL))
		local at = Kit.ball(c, "AntennaTip", V3(x - side * 3, B + 7.5, z + 1.1), 0.5, GREEN, Kit.deco(NEON))
		Kit.fx(at, "Pulse", { Phase = if side < 0 then 0.1 else 0.8 })
		-- Bodenkabel Pult -> Kern
		for j, cc in { BLACKISH, color:Lerp(BLACKISH, 0.4) } do
			local off = (j - 1.5) * 0.9
			Kit.cylBetween(c, "FloorCable", V3(x + off, B + 0.25, z + 1.5), V3(side * 4 * k + off, B + 0.25, cz - 9.5 * k), 0.45, cc, Kit.deco(SMOOTH))
		end
	end

	-------------------------------------------------------------------
	-- Fusions-Feld vorne, Leuchtspur zum Kern, Poller an den Ecken
	-------------------------------------------------------------------
	local padZ = -dd / 2 + 4.6
	local pad = Kit.cylY(c, "FusionPad", 0, B, B + 0.2, padZ, 5.4, color, Kit.deco(NEON))
	Kit.fx(pad, "Pulse", { Phase = 0.6 })
	Kit.cylY(c, "FusionPadPlate", 0, B, B + 0.26, padZ, 4.4, MT, Kit.deco(PLATE))
	for _, lx in { -1, 1 } do
		Blocks.box(c, "FloorLight", V3(lx * 1.6, B + 0.14, (padZ + 2.7 + cz - 12 * k) / 2), V3(0.4, 0.1, math.max(1, cz - 12 * k - padZ - 2.7)), color, Kit.deco(NEON))
	end
	for _, sx in { -1, 1 } do
		for _, zz in { -dd / 2 + ch + 1.5, dd / 2 - ch - 1.5 } do
			local bx = sx * (w / 2 - 1.5)
			Kit.cylY(c, "Bollard", bx, B, B + 1.4, zz, 1, YELLOW, Kit.solid(SMOOTH))
			Kit.cylY(c, "BollardBand", bx, B + 0.6, B + 0.9, zz, 1.05, BLACKISH, Kit.deco(SMOOTH))
			Kit.cylY(c, "BollardTop", bx, B + 1.4, B + 1.6, zz, 0.9, color, Kit.deco(NEON))
		end
	end

	-- STUDIO-TEST: Prompt vor dem Fusions-Feld erreichbar, Name über der Spule lesbar?
	Contracts.finishZone(rc, model, c, V3(0, 3, -(dd / 2 + 5)), V3(0, h + cfg.labels.above, 0))
	model:SetAttribute("Working", false)
	Kit.fx(model, "Fuser")
	models[rc.age.id] = model
end

return Fuser
