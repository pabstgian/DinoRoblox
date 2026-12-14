--!strict
--[[
	Regions/Fuser – Fusions-Maschine in der Nordost-Ecke des Platzes, Stufe B (Ausbau, 08.12.2026; seit dem
	Map-Polish 09.12.2026 in der Ecke rechts neben der Tribüne, schräg zur Platz-Mitte gedreht, face = 120).

	Vertrag: Zonen-Model "Lab" (Zone = "Lab", Kind = "Lab") wie das alte DNA-Labor, damit MenuController und
	LobbyController ohne Änderung das Fusions-Menü öffnen. Anzeigename "Fusions-Maschine" (Config/Map.luau
	text.zones). Lage und Grösse: Config/Map.luau stations (id "Fusion"). Vorne (Treppe, Prompt) zeigt zur Platz-Mitte.

	Simulator-Design: zwei farblich getrennte Reagenz-Tanks speisen die rotierende Doppelhelix.
	Die Bewegungen nutzen den vorhandenen LobbyFxController (Spin, Pulse und Fuser).
	Die Funktion der Bedienpulte und die Schnittstelle zum Labor bleiben unverändert.

	Hook für andere Systeme (nur Server):
	  Fuser.setWorking(ageId?, on)      Working setzen (ageId nil = alle Zeitalter-Kopien)
	  Fuser.pulse(ageId?, seconds?)     Working für `seconds` (Standard Look.fuser.pulseSeconds), dann wieder aus
	  Fuser.getModel(ageId): Model?
	Aufrufen soll es LabService nach einer erfolgreichen Fusion (Lab.Fuse):
	  Fuser.pulse(MapService.getAgeOf(player))
	Ohne Map (Map.enabled = false) gibt es keine Modelle, die Aufrufe tun dann nichts.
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

-- Lokale Druckmotive auf den ebenen Teilen. Sie folgen der Beleuchtung, ohne
-- eine Textur im Katalog oder eine Änderung der globalen Materialien zu brauchen.
local function printFace(part: BasePart, color: Color3, shade: Color3): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LabPrint"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = .22
	gui.MaxDistance = 155
	gui.Active = false
	gui.ClipsDescendants = true
	gui.Parent = part
	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1,1)
	panel.BackgroundColor3 = WHITE
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE,.54)),
		ColorSequenceKeypoint.new(.09, color),
		ColorSequenceKeypoint.new(.64, color:Lerp(shade,.12)),
		ColorSequenceKeypoint.new(.65, color:Lerp(shade,.38)),
		ColorSequenceKeypoint.new(1, shade),
	})
	gradient.Parent = panel
	return panel
end

local function stripe(panel: Frame, x: number, y: number, w: number, h: number, tilt: number, color: Color3, alpha: number)
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(.5,.5)
	bar.Position = UDim2.fromScale(x,y)
	bar.Size = UDim2.fromScale(w,h)
	bar.BorderSizePixel = 0
	bar.Rotation = tilt
	bar.BackgroundTransparency = alpha
	bar.BackgroundColor3 = color
	bar.Parent = panel
end

local function scope(screen: BasePart, tint: Color3)
	local panel = printFace(screen, Color3.fromHex("172F60"),Color3.fromHex("080D29"))
	for i=1,9 do
		stripe(panel,i/10,.5,.008,1,0,tint,.8)
	end
	for i,h in { .22,.35,.19,.5,.8,.46,.25,.58,.31,.18,.4,.24 } do
		stripe(panel,(i-.5)/12,.5,.047,h,0,tint,0)
	end
	stripe(panel,.24,.5,.16,1.8,25,WHITE,.86)
end

-- Eigene Sim-Oberflächen der Map, mit glattem Ersatz für lokale Rojo-Builds.
local function applyFinishes(model: Model)
	local materials = game:GetService("MaterialService")
	local floor = materials:FindFirstChild("Sim Concrete",true)
	local enamel = materials:FindFirstChild("Sim Stufe",true)
	for _,piece in model:GetDescendants() do
		if not piece:IsA("BasePart") or piece.Material ~= Enum.Material.SmoothPlastic then continue end
		local name = piece.Name
		local variant = nil
		if name == "BasePlate" or name == "BaseCorner" or name == "BaseInlay" or name == "FusionPadPlate" then
			variant = floor
		elseif name == "CeramicTile" or name == "TankFoot" or name == "TankRim" or name == "HousingSpine"
			or name == "StrutBrace" or name == "Console" or name == "ReactorPanel" or name == "CoreCap" then
			variant = enamel
		end
		if variant and variant:IsA("MaterialVariant") then
			piece.Material = variant.BaseMaterial
			piece.MaterialVariant = variant.Name
		end
	end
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
	local lf = Look.fuser
	local fc = lf.colors
	local CYAN = Color3.fromHex("27E8F6")
	local PINK = Color3.fromHex("FF599F")
	local GOLD = Color3.fromHex("FFB92D")
	local BLUE = Color3.fromHex("2871D2")
	local PURPLE = Color3.fromHex("9338B7")
	local MINT = Color3.fromHex("96FFDE")
	local color = CYAN
	local model, c = Kit.zoneFor(rc, def, rc.folder)
	local w, dd, h = def.size[1], def.size[2], def.height
	local k = w / 56
	local kv = h / 38
	local B = lf.base or 0.8
	local MD, MT = Color3.fromHex("172549"), Color3.fromHex("E2F2FF")
	local SMOOTH = Enum.Material.SmoothPlastic
	local YELLOW = Color3.fromRGB(255, 197, 49)
	local BLACKISH = Color3.fromRGB(32, 32, 38)
	local RED = Color3.fromRGB(255, 61, 110)
	local GREEN = Color3.fromRGB(91, 224, 91)
	local panelCol = MD:Lerp(BLUE,.21)

	-- Warnstreifen (gelb/schwarz) entlang x von x0 bis x1 bei z, Höhe y
	local function hazard(name: string, x0: number, x1: number, z: number, y: number, depth: number, n: number)
		local seg = (x1 - x0) / n
		for i = 0, n - 1 do
			Blocks.box(c, name, V3(x0 + (i + 0.5) * seg, y, z), V3(seg, 0.12, depth), if i % 2 == 0 then YELLOW else BLACKISH, Kit.deco(SMOOTH))
		end
	end
	-------------------------------------------------------------------
	-- Bodenplatte (Achteck, direkt am Boden), Sim-Beton, Leuchtkanten, Warnstreifen
	-------------------------------------------------------------------
	local ch = 8 * k
	local baseCol = MD:Lerp(BLUE, 0.35)
	Blocks.box(c, "BasePlate", V3(0, B / 2, 0), V3(w, B, dd - 2 * ch), baseCol, Kit.solid(SMOOTH))
	Blocks.box(c, "BasePlate", V3(0, B / 2 - .01, 0), V3(w - 2 * ch, B, dd), baseCol, Kit.solid(SMOOTH))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Blocks.box(c, "BaseCorner", V3(sx * (w / 2 - ch), B / 2 - .02, sz * (dd / 2 - ch)), V3(ch * math.sqrt(2), B, ch * math.sqrt(2)), baseCol, Kit.solid(SMOOTH, { yaw = 45 }))
		end
	end
	local inner = w - 2 * ch - 2
	Blocks.box(c, "BaseInlay", V3(0, B + 0.06, 1), V3(inner, 0.12, dd - 2 * ch - 4), panelCol, Kit.deco(SMOOTH))
	local trimFront = Blocks.box(c, "BaseTrim", V3(0, B - 0.25, -dd / 2 - 0.1), V3(w - 2 * ch, 0.35, 0.25), color, Kit.deco(NEON))
	Kit.fx(trimFront, "Pulse")
	for _, sx in { -1, 1 } do
		local side = Blocks.box(c, "BaseTrim", V3(sx * (w / 2 + 0.1), B - 0.25, 0), V3(0.25, 0.35, dd - 2 * ch), color, Kit.deco(NEON))
		Kit.fx(side, "Pulse", { Phase = 0.5 })
		-- Abschrägung vorne
		local cx, cz = sx * (w / 2 - ch / 2), -dd / 2 + ch / 2
		Blocks.box(c, "BaseTrim", V3(cx + sx * 0.07, B - 0.25, cz - 0.07), V3(ch * math.sqrt(2), 0.35, 0.25), color, Kit.deco(NEON, { yaw = -sx * 45 }))
	end
	hazard("BaseHazard", -(w / 2 - ch), w / 2 - ch, -dd / 2 + 1.2, B + 0.07, 1.6, 14)

	-- Schichtaufbau der Maschine. Die Aussenseiten sind hell, die Innenseite
	-- der Kammer ist dunkel, damit man die beiden DNA-Stränge klar erkennt.
	local top = h - 8 * kv
	local cz = 0
	local function deck(name: string, y: number, height: number, d: number, tint: Color3, material: Enum.Material)
		return Kit.cylY(c, name, 0, y, y + height, cz, d*k, tint, Kit.solid(material))
	end
	local function armorRing(y: number, radius: number, tint: Color3)
		for i = 0, 11 do
			local angle = math.pi * i / 6
			local cf = CFrame.new(0,y,0) * CFrame.Angles(0,angle,0) * CFrame.new(0,0,-radius*k)
			Blocks.part(c,"CeramicTile",cf,V3(4.1*k,1.52,1),tint,Kit.deco(SMOOTH))
			Blocks.part(c,"TileInset",cf*CFrame.new(0,0,-.54),V3(2.5*k,.5,.12),MD,Kit.deco(SMOOTH))
			Blocks.part(c,"TileLamp",cf*CFrame.new(0,0,-.62),V3(1.8*k,.23,.08),GOLD,Kit.deco(NEON))
		end
	end

	-- Dunkler Hintergrund mit Lamellen, die die Energie optisch einrahmen.
	local wall = Blocks.box(c,"Housing",V3(0, B+13,12*k),V3(25*k,26,4*k),MD,Kit.solid(SMOOTH))
	Kit.slot(wall,"FuserHousing")
	for i=1,9 do
		local slat = Blocks.box(c,"ReactorPanel",V3(0,B+i*2.6,9.8*k),V3(20*k,2.4,.35),panelCol,Kit.deco(SMOOTH))
		local panel = printFace(slat,Color3.fromHex("254380"),Color3.fromHex("111D4F"))
		for col=0,8 do
			stripe(panel,(col+(i%2)*.5)/8,.5,.068,.57,45,Color3.fromHex("6DA7FF"),.79)
		end
	end
	for _,s in {-1,1} do
		local x = 11.3*k*s
		Blocks.box(c,"HousingSpine",V3(x,B+13,9.8*k),V3(2*k,26,2),MT,Kit.solid(SMOOTH))
		Blocks.box(c,"SpineLight",V3(x,B+13,9.8*k-1.1),V3(.5,24,.25),if s<0 then CYAN else PINK,Kit.deco(NEON))
	end

	-- Kammer mit freien Sichtachsen. Eine unsichtbare Kollisionshülle hält
	-- Figuren vom Rotor fern, ohne durchsichtige Teile im Inneren auszublenden.
	local coreBase = deck("CoreBase",B,1.4,25,MD,SMOOTH)
	Kit.slot(coreBase,"FuserCore")
	deck("Seal",B+1.4,.5,23.8,GOLD,NEON)
	deck("CoreBase",B+1.9,2,22.5,BLUE,SMOOTH)
	armorRing(B+2.9,11.25,MT)
	deck("CoreCollar",B+3.9,.7,21,MD,SMOOTH)
	local energy = deck("Energy",B+4.6,.4,18.8,MINT,NEON)
	Kit.role(energy,"Core")
	Kit.light(energy,MINT,19,1.05)
	Kit.emitter(energy,"fuserEnergy")
	local floorY = B+5
	Kit.cylY(c,"ChamberGuard",0,floorY,top,0,17*k,MD,Kit.solid(SMOOTH,{transparency=1,shadow=false}))
	local shell = Kit.cylY(c,"Containment",0,floorY,top,0,16.8*k,CYAN,Kit.deco(SMOOTH,{transparency=.9}))
	Kit.role(shell,"Shell")
	for _,s in {-1,1} do
		local x = 9.45*k*s
		local y = (floorY+top)/2
		local tint = if s<0 then CYAN else PINK
		Blocks.box(c,"CoreStrut",V3(x,y,0),V3(2.35,top-floorY,3.8),MD,Kit.solid(SMOOTH))
		Blocks.box(c,"StrutRail",V3(x,y,-2),V3(1.35,top-floorY-.8,.4),tint,Kit.deco(NEON))
		for _,yy in {floorY+2.2,top-2.2} do
			local brace = Blocks.box(c,"StrutBrace",V3(x,yy,0),V3(3.35,4.4,5),MT,Kit.deco(SMOOTH))
			local panel = printFace(brace,MT,Color3.fromHex("7CA6E2"))
			stripe(panel,.26,.5,.19,1.6,27,WHITE,.36)
			stripe(panel,.44,.5,.05,1.6,27,WHITE,.23)
			for _,endY in {.09,.91} do
				stripe(panel,.5,endY,.85,.05,0,BLUE,.3)
			end
			Blocks.box(c,"StrutTrim",V3(x,yy,-2.55),V3(3.35,.85,.2),BLUE,Kit.deco(SMOOTH))
			Kit.cylZ(c,"HexBolt",x,yy,-2.85,-2.6,.8,GOLD,Kit.deco(SMOOTH))
		end
	end

	-- Bewegliche Doppelhelix: ein Pivot, keine einzelnen Render-Schleifen.
	local rotor = Kit.model(model,"DNA")
	local mid = (floorY+top)/2
	local dna = Blocks.at(c,0,mid,0,0,rotor)
	local turns, count = math.pi*2.4, 16
	local function node(i: number, s: number): Vector3
		local t = i/count
		local a = (t-.5)*turns
		return V3(s*math.cos(a)*5.1*k,(t-.5)*(top-floorY-4),s*math.sin(a)*5.1*k)
	end
	for i=0,count do
		for _,s in {-1,1} do
			local tint = if s<0 then CYAN else PINK
			local at = node(i,s)
			Kit.ball(dna,"Nucleotide",at,1.68,tint,Kit.deco(NEON))
			if i<count then
				Kit.cylBetween(dna,"Backbone",at,node(i+1,s),1.16,tint,Kit.deco(SMOOTH))
			end
		end
		if i%2==0 then
			Kit.cylBetween(dna,"BasePair",node(i,-1),node(i,1),.55,WHITE,Kit.deco(SMOOTH))
		end
	end
	rotor.WorldPivot = dna.origin
	Kit.fx(rotor,"Spin",{Axis="Y",Speed=.83})

	-- Dach mit goldener Einfassung und leuchtendem Fusionszeichen.
	deck("CapGlow",top,.6,18.8,MINT,NEON)
	deck("CapSeal",top+.6,.7,21,MD,SMOOTH)
	deck("CoreCap",top+1.3,2,22.5,BLUE,SMOOTH)
	armorRing(top+2.3,11.25,MT)
	deck("CapTrim",top+3.3,.65,22.7,GOLD,SMOOTH)
	deck("CoreCap",top+3.95,1.1,20,MD,SMOOTH)
	Kit.ellipsoid(c,"ReactorDome",CFrame.new(0,top+5,0),V3(17*k,5,17*k),BLUE,Kit.solid(SMOOTH))
	local tip = deck("SparkPort",top+7,.7,6,GOLD,NEON)
	Kit.role(tip,"Spark")
	Kit.emitter(tip,"fuserSparks")
	local badgeY = top+3.4
	Kit.cylZ(c,"Medallion",0,badgeY,-11.9,-9,8,MD,Kit.deco(SMOOTH))
	Kit.cylZ(c,"GoldRim",0,badgeY,-12.2,-11.9,7.2,GOLD,Kit.deco(SMOOTH))
	Kit.cylZ(c,"Badge",0,badgeY,-12.35,-12.2,6,BLUE,Kit.deco(SMOOTH))
	for _,s in {-1,1} do
		Blocks.part(c,"Merge",CFrame.new(s*.9,badgeY+.25,-12.5)*CFrame.Angles(0,0,math.rad(35*s)),
			V3(2.8,.92,.3),WHITE,Kit.deco(NEON))
	end
	Blocks.box(c,"Merge",V3(0,badgeY-.78,-12.5),V3(.92,1.42,.3),WHITE,Kit.deco(NEON))

	-- Getrennte Reagenzien. Transluzentes SmoothPlastic statt Glas, damit
	-- Leuchtflüssigkeit, Pegel und Blasen auch aus der Entfernung sichtbar sind.
	local tz = 2*k
	local tankTop = B+18*kv
	for _,s in {-1,1} do
		local x = s*19.5*k
		local tint = if s<0 then CYAN else PINK
		local paint = if s<0 then BLUE else PURPLE
		local function drum(name: string, y: number, height: number, d: number, cc: Color3, material: Enum.Material)
			return Kit.cylY(c,name,x,y,y+height,tz,d*k,cc,Kit.solid(material))
		end
		local base = drum("TankBase",B,1.4,13.6,MD,SMOOTH)
		Kit.slot(base,"FuserTank")
		drum("TankFoot",B+1.4,2.3,12.4,MT,SMOOTH)
		drum("TankBand",B+3.7,.5,12.6,tint,NEON)
		drum("TankSeal",B+4.2,.9,12.2,paint,SMOOTH)
		Kit.cylY(c,"TankShell",x,B+5.1,tankTop,tz,11.5*k,tint,Kit.solid(SMOOTH,{transparency=.8,shadow=false}))
		local liquid = Kit.cylY(c,"TankLiquid",x,B+5.1,tankTop-2,tz,10.7*k,tint,Kit.deco(SMOOTH))
		Kit.role(liquid,"Liquid")
		Kit.emitter(liquid,"fuserBubbles")
		drum("LiquidSurface",tankTop-2,.48,10.7,tint,NEON)
		for _,dir in {-1,1} do
			Kit.cylY(c,"TankRail",x+dir*5.4*k,B+5.1,tankTop,tz-1.3,1,MD,Kit.solid(SMOOTH))
		end
		for i=1,5 do
			local y = B+5.2+i*1.92
			Blocks.box(c,"Gauge",V3(x,y,tz-5.8*k),V3(if i%2==1 then 3 else 1.6,.34,.16),WHITE,Kit.deco(SMOOTH))
		end
		drum("TankCap",tankTop,.85,12.4,paint,SMOOTH)
		drum("TankRim",tankTop+.85,1.7,12.6,MT,SMOOTH)
		-- Lackstreifen auf beiden Manschetten, tangential um die Behälter.
		for _,y in {B+2.55,tankTop+1.7} do
			local radius = if y<tankTop then 6.2*k else 6.3*k
			for i=-5,5 do
				local frame = CFrame.new(x,y,tz)*CFrame.Angles(0,i*.265,0)*CFrame.new(0,0,-radius-.035)
				Blocks.part(c,"CandyStripe",frame*CFrame.Angles(0,0,s*.42),V3(.79,1.48,.09),
					paint:Lerp(tint,.48),Kit.deco(SMOOTH))
			end
		end
		-- Zweiteiliger Glanzstreifen auf der Rundung des Behälters.
		for _,dir in {-1,1} do
			local frame = CFrame.new(x,0,tz)*CFrame.Angles(0,dir*.62,0)*CFrame.new(0,0,-5.78*k)
			for _,spec in {{.7,2.7,.47},{3.95,5.2,.23}} do
				local from,len,width = spec[1],spec[2],spec[3]
				Blocks.part(c,"BottleShine",frame*CFrame.new(0,tankTop-from-len*.5,0),
					V3(width,len,.08),WHITE,Kit.deco(SMOOTH,{transparency=.32,shadow=false}))
			end
		end
		drum("TankTrim",tankTop+2.55,.65,11.8,GOLD,SMOOTH)
		Kit.ellipsoid(c,"TankDome",CFrame.new(x,tankTop+3.2,tz),V3(10*k,4.4,10*k),paint,Kit.solid(SMOOTH))

		-- Grosse, geknickte Leitungen mit Manschetten und laufenden Energieringen.
		local a = V3(x,tankTop+4,tz)
		local b = V3(x,top-2.4,tz)
		local d = V3(s*14*k,top+2.3,0)
		Kit.cylBetween(c,"Supply",a,b,3.85,paint,Kit.solid(SMOOTH))
		Kit.cylBetween(c,"Elbow",b,d,3.85,paint,Kit.solid(SMOOTH))
		Kit.cylBetween(c,"Manifold",d,V3(s*10*k,d.Y,0),3.85,paint,Kit.solid(SMOOTH))
		Kit.ball(c,"PipeJoint",b,4.05,paint,Kit.deco(SMOOTH))
		Kit.ball(c,"PipeJoint",d,4.05,paint,Kit.deco(SMOOTH))
		for i,point in {a:Lerp(b,.28),b:Lerp(d,.32),b:Lerp(d,.73)} do
			local dir = if i==1 then Vector3.yAxis else (d-b).Unit
			Kit.cylBetween(c,"PipeClamp",point-dir*.68,point+dir*.68,4.35,MD,Kit.deco(SMOOTH))
			local ring = Kit.cylBetween(c,"PipeRing",point-dir*.32,point+dir*.32,4.47,tint,Kit.deco(NEON))
			Kit.role(ring,"PipeRing")
			ring:SetAttribute("Phase",i*.8)
		end
		local vent = Kit.cylY(c,"SteamVent",s*10,B+26,B+27,12*k,3.2,MT,Kit.deco(SMOOTH))
		Kit.role(vent,"Steam")
		Kit.emitter(vent,"fuserSteam")

		-- Vordere Einspeisung: schwebender Energiekristall, farblich wie der Tank.
		local px,pz = s*17*k,-14*k
		Kit.cylY(c,"PodBase",px,B,B+1.4,pz,6.5,MD,Kit.solid(SMOOTH))
		Kit.cylY(c,"PodRim",px,B+1.4,B+2.2,pz,6,MT,Kit.solid(SMOOTH))
		Kit.cylY(c,"PodGlow",px,B+2.2,B+2.5,pz,5,tint,Kit.deco(NEON))
		local gem = Blocks.part(c,"Catalyst",CFrame.new(px,B+5,pz)*CFrame.Angles(math.rad(35),0,math.rad(45)),
			V3(2.2,2.2,2.2),tint,Kit.deco(NEON))
		Kit.role(gem,"Ring")
		gem:SetAttribute("Phase",s*1.5)
		Kit.cylBetween(c,"Feed",V3(px,B+.65,pz),V3(x,B+.65,tz),1.2,paint,Kit.deco(SMOOTH))
	end

	-------------------------------------------------------------------
	-- Bedienpulte: Körper, Bildschirm mit Rahmen, Tastatur, Knöpfe, Druckanzeige, Hebel, Antenne, Lüftung
	-------------------------------------------------------------------
	local buttons = { RED, GREEN, YELLOW }
	for _, side in { -1, 1 } do
		local x, z = side * 8 * k, -17 * k
		Blocks.box(c, "ConsoleFoot", V3(x, B + 0.2, z), V3(7.6, 0.4, 3.6), MD, Kit.deco(SMOOTH))
		local console = Blocks.box(c, "Console", V3(x, B + 1.7, z), V3(7, 3, 3), BLUE, Kit.solid(SMOOTH))
		Kit.slot(console, "FuserConsole")
		local front = printFace(console,BLUE,MD)
		stripe(front,.31,.5,.15,2,26,WHITE,.84)
		stripe(front,.44,.5,.043,2,26,WHITE,.79)
		Kit.wedge(c, "ConsoleTop", CFrame.new(x, B + 3.8, z), V3(7, 1.2, 3), MD, Kit.solid(SMOOTH))
		local alpha = math.atan2(1.2, 3)
		local function onSlope(dx: number, along: number, out: number, size: Vector3, cc: Color3, name: string)
			local cf = CFrame.new(x + dx, B + 3.8, z) * CFrame.Angles(math.pi / 2 - alpha, 0, 0)
			return Blocks.part(c, name, cf * CFrame.new(0, along, -out), size, cc, Kit.deco(NEON))
		end
		local bez = onSlope(0, 0.35, 0.08, V3(5.8, 1.9, 0.1), BLACKISH, "ScreenBezel")
		bez.Material = SMOOTH
		local screen = onSlope(0, 0.35, 0.15, V3(5.2, 1.5, 0.06), if side<0 then CYAN else PINK, "ConsoleScreen")
		scope(screen,if side<0 then CYAN else PINK)
		Kit.fx(screen, "Pulse", { Phase = if side < 0 then 0.3 else 1.0 })
		for i = 0, 5 do
			local key = onSlope(-2.5 + i * 1.0, -1.0, 0.1, V3(0.7, 0.45, 0.12), if i % 2 == 0 then Kit.WHITE else fc.ring, "ConsoleKey")
			key.Material = SMOOTH
		end
		for i, bc in buttons do
			Kit.cylZ(c, "ConsoleButton", x - 2.6 + (i - 1) * 1.0, B + 1.8, z - 1.65, z - 1.45, 0.6, bc, Kit.deco(NEON))
		end
		for i = 0, 2 do
			Blocks.box(c, "ConsoleVent", V3(x - 2.6 + 1.0, B + 0.9 + i * 0.35, z - 1.53), V3(3, 0.12, 0.08), BLACKISH, Kit.deco(SMOOTH))
		end
		Kit.cylZ(c, "GaugeRim", x + 1.8, B + 1.9, z - 1.68, z - 1.5, 2.1, MT, Kit.deco(SMOOTH))
		Kit.cylZ(c, "GaugeDial", x + 1.8, B + 1.9, z - 1.72, z - 1.52, 1.8, WHITE, Kit.deco(SMOOTH))
		local needle = Blocks.box(c, "GaugeNeedle", V3(x + 1.8, B + 1.9 + 0.35, z - 1.8), V3(0.15, 0.8, 0.1), RED, Kit.deco(SMOOTH))
		Kit.role(needle, "Needle")
		-- Drehpunkt = Mitte der Anzeige (0.35 unter der Nadel-Mitte, lokal)
		needle:SetAttribute("PivotOffset", 0.35)
		Kit.cylBetween(c, "Lever", V3(x + 2.8, B + 4.4, z + 0.5), V3(x + 2.8, B + 6, z), 0.3, MT, Kit.deco(SMOOTH))
		Kit.ball(c, "LeverKnob", V3(x + 2.8, B + 6.1, z - 0.05), 0.8, RED, Kit.deco(SMOOTH))
		Kit.cylY(c, "Antenna", x - side * 3, B + 4.4, B + 7.4, z + 1.1, 0.2, MD, Kit.deco(SMOOTH))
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
	Kit.cylY(c, "FusionPadPlate", 0, B, B + 0.26, padZ, 4.4, MT, Kit.deco(SMOOTH))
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

	-- Die Beschriftung bleibt oberhalb der Kuppel und der Partikelquelle.
	Contracts.finishZone(rc, model, c, V3(0, 3, -(dd / 2 + 5)), V3(0, h + cfg.labels.above + 2, -4))
	model:SetAttribute("Working", false)
	applyFinishes(model)
	Kit.fx(model, "Fuser")
	models[rc.age.id] = model
end

return Fuser
