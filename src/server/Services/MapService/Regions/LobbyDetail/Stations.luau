--!strict
--[[
	LobbyDetail/Stations – Spawn und alle Stationen mit region = "Lobby" (Stufe B, 08.12.2026).

	  Spawn        Vertrag Contracts.spawn ("LobbySpawn" im Heim-Zeitalter), helle Platte auf dem Medaillon
	  EggShop      Zone "Shop": 10 Eier (Map.eggs.list) als glänzende Ei-Modelle (Model "EggModel_<Pack>", Fx "Egg":
	               der Client lässt sie schweben und drehen). Schale "Egg_<Pack>" (Block mit SpecialMesh Sphere,
	               Attribute PackId, EggIndex, MeshSlot "Egg"), zwei Musterbänder, drei Tupfen, bei seltenen Packs
	               Aura, Licht und Funkeln (Look.eggs.glow). Sockel mit Säule, Teller, Leuchtring und Namensschild.
	               Kauf-Punkt je Ei: Marker "EggPrompt" (Attribut PackId) mit ProximityPrompt "EggBuyPrompt" (nur
	               live), Attribute PackId und LobbyAction = "EggBuy". Die Shop-UI hört auf
	               ProximityPromptService.PromptTriggered (Client), filtert LobbyAction == "EggBuy" und kauft nach
	               der Bestätigung über Draw.BuyPack(PackId) (wie Windows/Shop.luau).
	  Leaderboards Zone "Leaderboards": 2 Bildschirme mit Leuchtkante ("ScreenGlow"), Metallrahmen, Kappe mit Titel,
	               Lampen, 2 Beinen je Bildschirm; darauf die Tafeln (Vertrag Contracts.board, Tag LobbyBoard, BoardId)
	  AgePortal / Park   LobbyDetail/Portals
	  Battle       Zone "Battle": Pult mit Schrägfläche ("Kämpfen"), Leuchtstreifen, Anzeigetafel, Lampen-Säulen
	  Trade        Zone "Trade": Markt-Stand aus Holz, Theke, gestreifte Markise, Schild, Karten, Kisten, Fass, Hocker
	  Vip          Zone "VipLounge" oben auf der Tribüne: Fenster-Front mit Goldrahmen, Tür (Neon), Schild, Sofa,
	               Glastisch, Absperrkordel; Marker VipOutside, VipInside, VipExitAnchor (Vertrag, Vip.luau),
	               Prompt-Attribut LobbyAction = VipEnter (Tür) und VipExit (innen, nur live)
	Masse: Config/Map.luau (stations, spawn, eggs, boards, vip). Aussehen: Config/MapLook/Lobby.luau.
	Python-Port: tools/mapview/detail_lobby.py (egg_shop, boards, battle_terminal, trade_stand, vip_lounge, stations).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)
local Portals = require(script.Parent.Portals)

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Leaderboards = require(ConfigFolder:WaitForChild("Leaderboards") :: ModuleScript) :: any

local Look = Kit.Look
local WHITE, BLACK = Kit.WHITE, Kit.BLACK
local NEON = Kit.NEON

local Stations = {}

local V3 = Vector3.new

--- Anzeigename eines Packs (Config/Packs), Ersatz = ID.
local packsModule: any = nil
local function packName(id: string): string
	if packsModule == nil then
		local ok, result = pcall(function()
			return require(ConfigFolder:WaitForChild("Packs") :: ModuleScript)
		end)
		packsModule = if ok then result else false
	end
	if packsModule then
		local ok, info = pcall(packsModule.get, id)
		if ok and type(info) == "table" and type(info.displayName) == "string" then
			return info.displayName
		end
	end
	return id
end

--- Radius einer Ei-Ellipse (Halbachsen egg[1]/2, egg[2]/2) in der Höhe h über der Mitte.
local function eggRadius(egg: { number }, h: number): number
	local a, b = egg[1] / 2, egg[2] / 2
	return a * math.sqrt(math.max(0, 1 - (h / b) ^ 2))
end

---------------------------------------------------------------------------
-- Dino-Eier-Shop
---------------------------------------------------------------------------

local function eggShop(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local e = cfg.eggs
	local le = Look.eggs
	local col, mat = st.col, st.mat
	local model = Kit.zoneFor(rc, def, parent)
	local mapCtx = Blocks.sub(rc.blocks, model)
	local half = math.ceil(#e.list / 2)
	local ped, egg = e.pedestal, e.egg
	local promptCfg = table.clone(cfg.prompt)
	promptCfg.maxActivationDistance = le.promptDistance
	for i, entry in e.list do
		local side = if i <= half then -1 else 1
		local j = if i <= half then half - i + 1 else i - half
		local x = side * (e.firstX + (j - 1) * e.spacing)
		local z = e.z + (j - 1) * e.arc
		local c: Color3 = entry.color
		local glow: number = le.glow[entry.pack] or 0
		local name = packName(entry.pack)
		-- Sockel: Platte, Säule, Teller, Leuchtring, Namensschild
		local pl, ph = le.plinth, ped[2]
		local plinth = Blocks.box(mapCtx, "EggPlinth", V3(x, pl / 2, z), V3(ped[1] + 0.8, pl, ped[3] + 0.8), col.stoneDark, Kit.solid(mat.stone))
		Kit.slot(plinth, "EggPedestal")
		Kit.cylY(mapCtx, "EggColumn", x, pl, ph - le.plate, z, ped[1] - 1, col.stoneLight, Kit.solid(mat.stone))
		Kit.cylY(mapCtx, "EggPlate", x, ph - le.plate, ph, z, ped[1], if glow >= 2 then col.gold else col.metal, Kit.solid(mat.metal))
		Kit.cylY(mapCtx, "EggRing", x, ph, ph + le.ring, z, ped[1] - 0.6, c, Kit.deco(NEON))
		local nameSign = Blocks.sign(
			mapCtx,
			"EggName",
			CFrame.new(x, (pl + ph - le.plate) / 2, z + (ped[1] - 1) / 2 + 0.05) * CFrame.Angles(0, math.pi, 0),
			V3(ped[1] - 1.6, 1.0, 0.2),
			col.screen,
			{ Kit.line(name, WHITE, nil, "FredokaOne") },
			WHITE,
			40
		)
		Kit.decoSign(nameSign)

		-- Ei-Modell (schwebt und dreht sich auf dem Client)
		local cy = ph + le.ring + le.hover + egg[2] / 2
		local eggModel = Kit.model(model, "EggModel_" .. entry.pack)
		local ectx = Blocks.sub(mapCtx, eggModel)
		local shell = Kit.ellipsoid(ectx, "Egg_" .. entry.pack, CFrame.new(x, cy, z), V3(egg[1], egg[2], egg[3]), c, Kit.deco(Enum.Material.SmoothPlastic))
		shell.Reflectance = le.reflectance
		shell:SetAttribute("PackId", entry.pack)
		shell:SetAttribute("EggIndex", i)
		Kit.slot(shell, "Egg")
		local h1 = -0.2
		local r1 = eggRadius(egg, h1)
		Kit.cylY(ectx, "EggBand", x, cy + h1 - 0.275, cy + h1 + 0.275, z, 2 * r1 + 0.16, c:Lerp(WHITE, 0.55), Kit.deco(if glow >= 2 then NEON else Enum.Material.SmoothPlastic))
		local h2 = egg[2] / 2 * 0.45
		local r2 = eggRadius(egg, h2)
		Kit.cylY(ectx, "EggBand", x, cy + h2 - 0.175, cy + h2 + 0.175, z, 2 * r2 + 0.16, c:Lerp(BLACK, 0.25), Kit.deco(Enum.Material.SmoothPlastic))
		for s, h in { -egg[2] / 2 * 0.5, egg[2] / 2 * 0.2, egg[2] / 2 * 0.72 } do
			-- Python: ang = i * 1.7 + s * 2.1 mit i ab 1 und s ab 0
			local ang = i * 1.7 + (s - 1) * 2.1
			local rr = eggRadius(egg, h) - 0.12
			Kit.ball(ectx, "EggSpot", V3(x + math.cos(ang) * rr, cy + h, z + math.sin(ang) * rr), le.spot, c:Lerp(WHITE, 0.7), Kit.deco(Enum.Material.SmoothPlastic))
		end
		if glow >= 2 then
			Kit.ellipsoid(ectx, "EggAura", CFrame.new(x, cy, z), V3(egg[1] * 1.2, egg[2] * 1.16, egg[3] * 1.2), c, Kit.deco(NEON, { transparency = 0.82 }))
		end
		if glow >= 1 then
			Kit.light(shell, c, 10, if glow >= 2 then 1.2 else 0.6)
			Kit.emitter(shell, "eggSparkle")
		end
		eggModel.WorldPivot = mapCtx.origin * CFrame.new(x, cy, z)
		Kit.fx(eggModel, "Egg", { Phase = i * 0.7, PackId = entry.pack })

		-- Kauf-Punkt je Ei (bleibt stehen, während das Ei schwebt)
		local marker = Blocks.marker(mapCtx, "EggPrompt", CFrame.new(x, 3, z + ped[3] / 2 + 2))
		marker:SetAttribute("PackId", entry.pack)
		if rc.live then
			-- STUDIO-TEST: Kauf-Prompts (8 Studs) und Zonen-Prompt (14 Studs) stören sich nicht (OnePerButton)?
			local prompt = Blocks.prompt(marker, name, le.actionText, promptCfg, le.promptName)
			prompt:SetAttribute("PackId", entry.pack)
			prompt:SetAttribute("LobbyAction", le.action)
		end
	end
	local ctx = Blocks.sub(rc.blocks, model, Kit.frameOf(def))
	local tr = cfg.lobby.tribune
	Contracts.finishZone(
		rc,
		model,
		ctx,
		Kit.toLocal(def, 0, 3, e.z + 6),
		Kit.toLocal(def, 0, tr.roofHeight + tr.roofThickness + cfg.labels.above, def.pos[2] - 16)
	)
end

---------------------------------------------------------------------------
-- Bestenlisten
---------------------------------------------------------------------------

local function boards(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local b = cfg.boards
	local lb = Look.boards
	local col, mat = st.col, st.mat
	local color = cfg.stationColors.Leaderboards
	local model, c = Kit.zoneFor(rc, def, parent)
	local order: { string } = Leaderboards.order or {}
	local bw, bh = b.size[1], b.size[2]
	local first = 1
	local screenH = 2 * bh + 3 * b.gapY
	local nScreens = #b.perScreen
	local totalW = nScreens * b.screenWidth + (nScreens - 1) * b.screenGap + 4
	Blocks.box(c, "BoardPlinth", V3(0, 0.4, 0.3), V3(totalW, 0.8, 5), col.stoneDark, Kit.solid(mat.stone))
	local fw = lb.frame
	for s, count in b.perScreen do
		local ids = {}
		for i = first, math.min(#order, first + count - 1) do
			table.insert(ids, order[i])
		end
		first += count
		local sx = (s - (nScreens + 1) / 2) * (b.screenWidth + b.screenGap)
		local top = b.bottom + screenH
		local midY = b.bottom + screenH / 2
		local screen = Blocks.box(c, "Screen", V3(sx, midY, 0), V3(b.screenWidth, screenH, 1), col.screen)
		Kit.slot(screen, "BoardScreen")
		local glowPart = Blocks.box(c, "ScreenGlow", V3(sx, midY, 0.3), V3(b.screenWidth + 1.2, screenH + 1.2, 0.6), color, Kit.solid(NEON, { shadow = false }))
		Kit.fx(glowPart, "Pulse", { Phase = s * 0.6 })
		local gw, gh = b.screenWidth + 1.2, screenH + 1.2
		Blocks.box(c, "ScreenFrame", V3(sx, midY + gh / 2 + fw / 2, 0), V3(gw + 2 * fw, fw, 2), col.metalDark, Kit.solid(mat.metal))
		Blocks.box(c, "ScreenFrame", V3(sx, midY - gh / 2 - fw / 2, 0), V3(gw + 2 * fw, fw, 2), col.metalDark, Kit.solid(mat.metal))
		for _, lx in { -1, 1 } do
			Blocks.box(c, "ScreenFrame", V3(sx + lx * (gw / 2 + fw / 2), midY, 0), V3(fw, gh, 2), col.metalDark, Kit.solid(mat.metal))
		end
		local capY = midY + gh / 2 + fw
		Blocks.box(c, "ScreenCap", V3(sx, capY + lb.capHeight / 2, 0.2), V3(gw + 2 * fw + 1.2, lb.capHeight, 3.2), col.metalDark, Kit.solid(mat.metal))
		local title: string = lb.titles[((s - 1) % #lb.titles) + 1]
		Blocks.sign(c, "ScreenTitle", CFrame.new(sx, capY + lb.capHeight + lb.signHeight / 2, 0.2), V3(b.screenWidth - 4, lb.signHeight, 0.4), color, {
			Kit.line(title, WHITE, nil, "LuckiestGuy"),
		}, WHITE, 30)
		for _, lx in { -1, 1 } do
			Blocks.box(c, "ScreenLamp", V3(sx + lx * (b.screenWidth / 2 - 3), capY + 0.2, -1.8), V3(1.6, 0.8, 1.2), col.glow, Kit.deco(NEON))
		end
		local legH = midY - gh / 2 - fw
		for _, lx in { -1, 1 } do
			local x = sx + lx * lb.legOffset
			Blocks.box(c, "ScreenLeg", V3(x, legH / 2, 0.3), V3(1.6, legH, 1.6), col.metalDark, Kit.solid(mat.metal))
			Blocks.box(c, "ScreenFoot", V3(x, 1.0, 0.3), V3(3.2, 0.4, 3.2), col.metalDark, Kit.deco(mat.metal))
		end
		-- Tafeln (Vertrag): Raster mit ceil(n/2) Spalten, 2 Reihen
		local cols = math.ceil(#ids / 2)
		for j, boardId in ids do
			local r = (j - 1) // cols
			local cc = (j - 1) % cols
			local inRow = math.min(cols, #ids - r * cols)
			local x = sx + (cc - (inRow - 1) / 2) * (bw + b.gapX)
			local y = top - b.gapY - bh / 2 - r * (bh + b.gapY)
			Contracts.board(rc, c, boardId, Leaderboards.byId and Leaderboards.byId[boardId], CFrame.new(x, y, -0.7), V3(bw, bh, 0.4))
		end
	end
	Contracts.finishZone(rc, model, c, V3(0, 3, -6), V3(0, def.height + cfg.labels.above, 0))
end

---------------------------------------------------------------------------
-- Kampf-Terminal, Handels-Ecke
---------------------------------------------------------------------------

local function battleTerminal(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local lt = Look.text
	local col, mat = st.col, st.mat
	local color = cfg.stationColors.Battle
	local model, c = Kit.zoneFor(rc, def, parent)
	local w, dd, h = def.size[1], def.size[2], def.height
	Blocks.box(c, "Plinth", V3(0, 0.3, 0), V3(w, 0.6, dd + 0.4), col.stoneDark, Kit.solid(mat.stone))
	local console = Blocks.box(c, "Console", V3(0, 0.6 + 1.7, 0.4), V3(w - 2, 3.4, 4), col.metalDark, Kit.solid(mat.metal))
	Kit.slot(console, "BattleTerminal")
	-- Schrägfläche: Keil hoch hinten (+Z), Bildschirm liegt auf der Schräge (Normale nach vorne oben)
	Kit.wedge(c, "ConsoleTop", CFrame.new(0, 4.0 + 0.7, 0.4), V3(w - 2, 1.4, 4), col.metalDark, Kit.solid(mat.metal))
	local alpha = math.atan2(1.4, 4)
	local ny, nz = math.cos(alpha), -math.sin(alpha)
	Blocks.sign(c, "DeskScreen", CFrame.new(0, 4.7 + ny * 0.12, 0.4 + nz * 0.12) * CFrame.Angles(math.pi / 2 - alpha, 0, 0), V3(w - 6, 3.6, 0.2), col.screen, {
		Kit.line(string.upper(lt.battleDesk), color, nil, "LuckiestGuy"),
	}, WHITE, 30)
	Blocks.box(c, "Strip", V3(0, 3.2, 0.4 - 2 - 0.15), V3(w - 2, 0.5, 0.3), color, Kit.deco(NEON))
	for _, lx in { -1, 1 } do
		Blocks.box(c, "DisplayLeg", V3(lx * 6, 5, 2.2), V3(0.8, 2, 0.8), col.metalDark, Kit.solid(mat.metal))
	end
	Blocks.sign(c, "Display", CFrame.new(0, 8.25, 2.2), V3(w - 4, 4.5, 0.6), col.screen, {
		Kit.line(string.upper(lt.battleTitle), color, 1.3, "LuckiestGuy"),
		Kit.line(lt.battleSub, WHITE, 0.8),
	}, WHITE, 24)
	for _, lx in { -1, 1 } do
		Blocks.box(c, "LampPillar", V3(lx * (w / 2 - 0.4), 0.6 + 2.5, 0), V3(1.2, 5, 1.2), col.metalDark, Kit.solid(mat.metal))
		local cube = Blocks.box(c, "LampCube", V3(lx * (w / 2 - 0.4), 5.6 + 0.8, 0), V3(1.6, 1.6, 1.6), color, Kit.deco(NEON))
		Kit.fx(cube, "Pulse", { Phase = if lx < 0 then 0 else 0.7 })
	end
	Contracts.finishZone(rc, model, c, V3(0, 3, -(dd / 2 + 3)), V3(0, h + cfg.labels.above + 4, 0))
end

local function tradeStand(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local lt = Look.text
	local col, mat = st.col, st.mat
	local color = cfg.stationColors[def.zone]
	local fabric = Blocks.material(Look.materials.fabric)
	local model, c = Kit.zoneFor(rc, def, parent)
	local w, dd, h = def.size[1], def.size[2], def.height
	Blocks.box(c, "Base", V3(0, 0.3, 0), V3(w, 0.6, dd), col.woodLight, Kit.solid(mat.planks))
	Blocks.box(c, "Back", V3(0, 0.6 + 4.5, dd / 2 - 0.4), V3(w, 9, 0.8), col.woodDark, Kit.solid(mat.planks))
	for _, lx in { -1, 1 } do
		Blocks.box(c, "SideWall", V3(lx * (w / 2 - 0.4), 0.6 + 2, 0.5), V3(0.8, 4, dd - 2), col.wood, Kit.solid(mat.planks))
	end
	local counter = Blocks.box(c, "Counter", V3(0, 0.6 + 1.7, -dd / 2 + 2.6), V3(w - 4, 3.4, 2.2), col.wood, Kit.solid(mat.planks))
	Kit.slot(counter, "TradeCounter")
	Blocks.box(c, "CounterTop", V3(0, 4.2, -dd / 2 + 2.6), V3(w - 3, 0.4, 2.8), col.woodLight, Kit.solid(mat.wood))
	Blocks.box(c, "Accent", V3(0, 3.0, -dd / 2 + 1.45), V3(w - 5, 0.5, 0.2), color, Kit.deco(NEON))
	for _, lx in { -1, 1 } do
		Blocks.box(c, "Post", V3(lx * (w / 2 - 0.4), 0.6 + 4, -dd / 2 + 0.6), V3(0.8, 8, 0.8), col.woodDark, Kit.solid(mat.wood))
	end
	-- Markise: vorne tiefer (Drehung um X mit negativem Winkel senkt das -Z-Ende)
	local yB, yF = 11, 8.6
	local zB, zF = dd / 2, -dd / 2 - 0.6
	local theta = -math.atan2(yB - yF, zB - zF)
	local slope = math.sqrt((zB - zF) ^ 2 + (yB - yF) ^ 2)
	local n = 6
	for i = 0, n - 1 do
		local x = -w / 2 + (i + 0.5) * w / n
		Blocks.part(c, "Awning", CFrame.new(x, (yB + yF) / 2, (zB + zF) / 2) * CFrame.Angles(theta, 0, 0), V3(w / n, 0.4, slope), if i % 2 == 0 then color else WHITE, Kit.solid(fabric))
	end
	Blocks.box(c, "Valance", V3(0, yF - 0.5, zF), V3(w, 1.0, 0.25), color, Kit.deco(fabric))
	Blocks.sign(c, "TradeSign", CFrame.new(0, yB + 1.5, dd / 2 - 0.4), V3(12, 2.6, 0.4), color, {
		Kit.line(string.upper(lt.tradeSign), WHITE, nil, "LuckiestGuy"),
	}, WHITE, 30)
	local rarities = { Color3.fromRGB(176, 92, 255), Color3.fromRGB(255, 176, 32), Color3.fromRGB(63, 169, 255) }
	for i, rcol in rarities do
		local k = i - 1
		Blocks.part(c, "Card", CFrame.new(-3 + k * 3, 4.4 + 0.85, -dd / 2 + 2.9) * CFrame.Angles(math.rad(-15), math.rad(-10 + k * 10), 0), V3(1.2, 1.7, 0.1), rcol, Kit.deco(nil))
	end
	local crate = Blocks.box(c, "Crate", V3(w / 2 + 1.6, 1.2, -dd / 2 + 2), V3(2.4, 2.4, 2.4), col.woodLight, Kit.solid(mat.planks))
	Kit.slot(crate, "Crate")
	Blocks.box(c, "Crate", V3(w / 2 + 1.6, 3.3, -dd / 2 + 2.2), V3(1.8, 1.8, 1.8), col.wood, Kit.solid(mat.planks, { yaw = 15 }))
	local barrel = Kit.cylY(c, "Barrel", -w / 2 - 1.6, 0, 3, -dd / 2 + 2, 2.2, col.woodDark, Kit.solid(mat.wood))
	Kit.slot(barrel, "Barrel")
	local lamp = Kit.ball(c, "Lantern", V3(0, yF - 1.4, zF + 1.2), 1.2, col.glow, Kit.deco(NEON))
	Kit.light(lamp, col.glow, 14, 0.8)
	for _, lx in { -1, 1 } do
		Kit.cylY(c, "StoolLeg", lx * 4, 0, 2.2, -dd / 2 - 2.5, 0.5, col.metalDark, Kit.solid(mat.metal))
		Kit.cylY(c, "StoolSeat", lx * 4, 2.2, 2.6, -dd / 2 - 2.5, 1.8, col.woodLight, Kit.solid(mat.wood))
	end
	Contracts.finishZone(rc, model, c, V3(0, 3, -(dd / 2 + 3)), V3(0, h + cfg.labels.above, 0))
end

---------------------------------------------------------------------------
-- VIP-Loge
---------------------------------------------------------------------------

local function vipLounge(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local v = cfg.vip
	local lv = Look.vip
	local lc = Look.colors
	local col, mat = st.col, st.mat
	local color = cfg.stationColors.VipLounge
	local model, c = Kit.zoneFor(rc, def, parent)
	local w, dd, h = def.size[1], def.size[2], def.height
	local gold = col.gold
	Blocks.box(c, "Floor", V3(0, 0.3, 0), V3(w, 0.6, dd), color:Lerp(BLACK, 0.2), Kit.solid(mat.fabric, { shadow = false }))
	Blocks.box(c, "WallBack", V3(0, h / 2, dd / 2 - 0.75), V3(w, h, 1.5), color, Kit.solid(mat.concrete))
	for _, side in { -1, 1 } do
		Blocks.box(c, "WallSide", V3(side * (w / 2 - 0.75), h / 2, 0), V3(1.5, h, dd - 3), color, Kit.solid(mat.concrete))
	end
	Blocks.box(c, "Ceiling", V3(0, h - 0.5, 0), V3(w + 1.2, 1, dd + 1.2), color:Lerp(BLACK, 0.3), Kit.solid(mat.concrete))
	Blocks.box(c, "CeilingTrim", V3(0, h - 1.3, 0), V3(w + 1.4, 0.6, dd + 1.4), gold, Kit.deco(mat.metal))
	-- Front: Brüstung, Fenster, Türpfeiler, Eck-Pilaster, Sturz
	local dw, dh = v.doorSize[1], v.doorSize[2]
	local zf = -dd / 2 + 0.75
	local sill, win = lv.sill, lv.window
	local xo = w / 2
	local xi = dw / 2 + 1
	for _, side in { -1, 1 } do
		local x0: number = if side < 0 then -xo else xi
		local x1: number = if side < 0 then -xi else xo
		Blocks.rect(c, "FrontSill", x0, x1, zf - 0.75, zf + 0.75, 0, sill, color, Kit.solid(mat.concrete))
		Blocks.rect(c, "FrontWindow", x0, x1, zf - 0.3, zf + 0.3, sill, sill + win, col.glass, { transparency = 0.5, material = Enum.Material.Glass, shadow = false })
		Blocks.box(c, "DoorPier", V3(side * (dw / 2 + 0.5), (sill + win) / 2, zf), V3(1, sill + win, 1.6), gold, Kit.solid(mat.metal))
		Blocks.box(c, "CornerPilaster", V3(side * (w / 2 - 0.5), h / 2, zf - 0.2), V3(1, h, 1.8), gold, Kit.solid(mat.metal))
	end
	Blocks.rect(c, "FrontLintel", -xo, xo, zf - 0.75, zf + 0.75, sill + win, h - 1, color, Kit.solid(mat.concrete))
	local door = Blocks.box(c, "Door", V3(0, dh / 2, -dd / 2 - 0.3), V3(dw, dh, 0.6), cfg.blockout.accent, Kit.solid(NEON, { transparency = 0.2, shadow = false }))
	-- Tür bleibt fest: hinein nur per Prompt (Vip.luau prüft den Pass und versetzt)
	Kit.light(door, cfg.blockout.accent, 18, 1)
	Blocks.sign(c, "VipSign", CFrame.new(0, sill + win + (h - 1 - sill - win) / 2, zf - 0.9), V3(10, 2.0, 0.2), color, {
		Kit.line(Look.text.vipSign, gold, nil, "LuckiestGuy"),
	}, WHITE, 30)
	-- Innen: Sofa, Glastisch
	local so = lv.sofa
	local sofa = Blocks.box(c, "Sofa", V3(0, 0.6 + so[2] / 2, dd / 2 - 1.5 - so[3] / 2), V3(so[1], so[2], so[3]), lc.cushion, Kit.solid(mat.fabric))
	Kit.slot(sofa, "VipSofa")
	Blocks.box(c, "SofaBack", V3(0, 0.6 + so[2] + 1.2, dd / 2 - 1.5 - 0.5), V3(so[1], 2.4, 1), lc.cushion, Kit.solid(mat.fabric))
	Kit.cylY(c, "TableFoot", 0, 0.6, 2.0, -0.5, 0.6, gold, Kit.solid(mat.metal))
	Kit.cylY(c, "TableTop", 0, 2.0, 2.3, -0.5, 3, col.glass, Kit.solid(Enum.Material.Glass, { transparency = 0.3 }))
	-- Absperrkordel vor der Tür
	local rz = -dd / 2 - lv.ropeDistance
	local rx = lv.ropeHalf
	for _, side in { -1, 1 } do
		Kit.cylY(c, "RopePost", side * rx, 0.6, 3.2, rz, 0.5, gold, Kit.deco(mat.metal))
	end
	Kit.cylBetween(c, "Rope", V3(-rx, 2.7, rz), V3(rx, 2.7, rz), 0.3, lc.velvet, Kit.deco(mat.fabric))
	-- Marker (Vertrag): Hüfte der Figur ca. 3,5 Studs über dem Boden
	Blocks.marker(c, "VipOutside", CFrame.lookAt(V3(0, 3.5, -dd / 2 - v.outsideDistance), V3(0, 3.5, -dd / 2 - v.outsideDistance - 10)))
	Blocks.marker(c, "VipInside", CFrame.lookAt(V3(0, 0.6 + 3.5, 1), V3(0, 0.6 + 3.5, -dd)))
	local exitAnchor = Blocks.marker(c, "VipExitAnchor", CFrame.new(0, 2.2, -dd / 2 + 2.5))
	if rc.live then
		local exitPrompt = Blocks.prompt(exitAnchor, cfg.text.vipExitObject, cfg.text.vipExitAction, cfg.prompt, "VipExitPrompt")
		exitPrompt:SetAttribute("LobbyAction", "VipExit")
	end
	local anchor = Contracts.finishZone(rc, model, c, V3(0, 3, -dd / 2 - 3), V3(0, h - 2, -dd / 2 - 1.5))
	local prompt = anchor:FindFirstChild(cfg.prompt.name)
	if prompt then
		prompt:SetAttribute("LobbyAction", "VipEnter")
	end
end

---------------------------------------------------------------------------
-- Spawn und Verteilung
---------------------------------------------------------------------------

local builders: { [string]: (rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance) -> () } = {
	Shop = eggShop,
	Leaderboards = boards,
	AgePortal = Portals.agePortal,
	Park = Portals.parkPortal,
	Battle = battleTerminal,
	Trade = tradeStand,
	Vip = vipLounge,
}

function Stations.build(rc: Contracts.RegionCtx, st: Kit.Style, parent: Instance)
	local cfg = rc.config
	-- Spawn: vor der Tribüne, Blick wie `face`
	local sp = cfg.spawn
	local size = V3(sp.size[1], sp.size[2], sp.size[3])
	local spawnCf = CFrame.new(sp.pos[1], size.Y / 2, sp.pos[2]) * CFrame.Angles(0, math.rad(sp.face), 0)
	local spawn = Contracts.spawn(rc, Blocks.sub(rc.blocks, parent), spawnCf, size, st.col.plaza:Lerp(WHITE, 0.6))
	-- Stein statt Muster-Material: plazaAlt ist in der Eiszeit Ice (rutschig)
	spawn.Material = st.mat.stone

	for _, def in cfg.stations do
		if def.region == "Lobby" then
			local builder = builders[def.kind]
			if builder then
				local ok, err = pcall(builder, rc, st, def, parent)
				if not ok then
					warn(`[Map] {rc.age.id}: Station {def.id} fehlgeschlagen: {err}`)
				end
			else
				warn(`[Map] Kein Bauplan für Station {def.id} (Art {def.kind}).`)
			end
		end
	end
end

return Stations
