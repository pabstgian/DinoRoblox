--!strict
--[[
	LobbyDetail/Stations – Spawn und alle Stationen mit region = "Lobby" (Stufe B, 08.12.2026).

	  Spawn        Vertrag Contracts.spawn ("LobbySpawn" im Heim-Zeitalter), helle Platte auf dem Medaillon
	  EggShop      Zone "Shop" am Fuss der Eier-Tribüne (Prompt vor der Mitte der untersten Stufe) und die 28 Eier
	               (LobbyDetail/EggDisplays: Model "EggDisplay_<EggId>" je Ei mit Scheibe, Nest, Ei "Egg_<EggId>",
	               Preisschild, Schloss "Locked", Kauf-Punkt "EggPrompt" mit ProximityPrompt "EggBuyPrompt" (nur live),
	               Attribute PackId = EggId und LobbyAction = "EggBuy"). Die Shop-UI hört auf
	               ProximityPromptService.PromptTriggered (Client), filtert LobbyAction == "EggBuy" und kauft nach
	               der Bestätigung über Draw.BuyPack(PackId). Die Tribüne selbst baut LobbyDetail/Tribune.
	  Leaderboards Zone "Leaderboards": 2 Bildschirme mit Leuchtkante ("ScreenGlow"), Metallrahmen, Kappe mit Titel,
	               Lampen, 2 Beinen je Bildschirm; darauf die Tafeln (Vertrag Contracts.board, Tag LobbyBoard, BoardId)
	  AgePortal / Park   LobbyDetail/Portals
	  Battle       Zone "Battle": Pult mit Schrägfläche ("Kämpfen"), Leuchtstreifen, Anzeigetafel, Lampen-Säulen
	  Trade        Zone "Trade": Markt-Stand aus Holz, Theke, gestreifte Markise, Schild, Karten, Kisten, Fass, Hocker
	Die VIP-Loge entfällt seit der Eier-Tribüne (09.12.2026).
	Masse: Config/Map.luau (stations, spawn, eggs, boards). Aussehen: Config/MapLook/Lobby.luau.
	Python-Port: tools/mapview/detail_lobby.py (egg_shop, boards, battle_terminal, trade_stand, stations).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocks = require(script.Parent.Parent.Parent.Blocks)
local Contracts = require(script.Parent.Parent.Parent.Contracts)
local Kit = require(script.Parent.Kit)
local Portals = require(script.Parent.Portals)
local EggDisplays = require(script.Parent.EggDisplays)

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Leaderboards = require(ConfigFolder:WaitForChild("Leaderboards") :: ModuleScript) :: any

local Look = Kit.Look
local WHITE = Kit.WHITE
local NEON = Kit.NEON

local Stations = {}

local V3 = Vector3.new

---------------------------------------------------------------------------
-- Eier-Tribüne (Station EggShop)
---------------------------------------------------------------------------

--- Zone "Shop" am Fuss der Eier-Tribüne (Prompt vor der Mitte der untersten Stufe, Name vor den Treppen) und die 28 Eier
--- (LobbyDetail/EggDisplays). Die Tribüne selbst baut LobbyDetail/Tribune.
local function eggShop(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local T = rc.layout.tribune
	local model = Kit.zoneFor(rc, def, parent)
	EggDisplays.build(rc, st, parent)
	local ctx = Blocks.sub(rc.blocks, model, Kit.frameOf(def))
	local foot = T.center.z - T.tiers[1].front
	Contracts.finishZone(rc, model, ctx, Kit.toLocal(def, 0, 3, foot + 5), Kit.toLocal(def, 0, 5, foot + 14))
end

---------------------------------------------------------------------------
-- Bestenlisten
---------------------------------------------------------------------------

--[[
	Preis-Schild über den Tafeln (16.12.2026, Wunsch des Nutzers). Hier nur das Gerüst:
	  "RewardSign"     unsichtbare Fläche (Tag "RewardSign", Vorderseite lokal -Z); Tafel im Spiel-Stil,
	                   Preis und Countdown baut der Client (LobbyController/Boards.luau)
	  "RewardPedestal" Sockel oben auf dem Schild, Marker "RewardDinoSpot" (Tag "RewardDinoSpot"): dort stellt der
	                   Client den Preis-Dino hin (Config/Leaderboards.weekly.showcase)
	`bottom` = Unterkante des Schilds; Rückgabe = Oberkante inkl. Dino.

	16.12.2026 (Wunsch des Nutzers: "richtiges Schild, Holzstil"): echtes Holzschild statt Metall-Haltern.
	  Rückwand aus Planken, dicker Rahmen aus Balken (steht vor der Schrift vor, wirft Schatten), Eck-Klötze mit
	  Messing-Nägeln, Kopfleiste oben (darauf der Sockel), zwei Holzpfosten hinten mit Füssen.
	Die Fläche "RewardSign" bleibt gleich gross (36 × 11); der Rahmen liegt aussen herum.
]]
local function rewardSign(rc: Contracts.RegionCtx, c: Blocks.Ctx, st: Kit.Style, bottom: number): number
	local col, mat = st.col, st.mat
	local width, height, z = 36, 11, 1.2
	local fw = 1.0 -- Rahmenbalken (Breite)
	local frameZ, frameD = 1.3, 1.4 -- Rahmen von z 0.6 bis 2.0: 0.5 vor der Schrift (z 1.1)
	local capH, capD = 0.9, 3.4 -- Kopfleiste
	local face = Blocks.part(c, "RewardSign", CFrame.new(0, bottom + height / 2, z), V3(width, height, 0.2), col.metalDark, { shadow = false, collide = false })
	face.Transparency = 1
	face:SetAttribute("SignWidth", width)
	face:SetAttribute("SignHeight", height)
	Contracts.tag(rc, face, "RewardSign")
	-- 20.12.2026 (Wunsch des Nutzers: "im Blender ein schönes Modell"): Blender-Modell statt Bauteilen, wenn die
	-- Vorlage ServerStorage.MapModels.Hero.Preisschild da ist (tools/blender/preisschild, Asset 85234585202258).
	-- Pivot der Vorlage = Unterkante Mitte der Fläche, Fläche bei z = 1.2. Holzrahmen mit Goldleiste, Giebel mit
	-- Krone, Balkon mit rundem Sockel (Mitte z = -0.8, Oberkante 17.6 über der Unterkante); Leuchtring und Marker
	-- bleiben Bauteile. Fehlt die Vorlage, baut der alte Code unten das Holzgerüst aus Teilen.
	local mapModels = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local heroes = if mapModels then mapModels:FindFirstChild("Hero") else nil
	local template = if heroes then heroes:FindFirstChild("Preisschild") else nil
	if template and template:IsA("Model") then
		local sign = template:Clone()
		sign.Name = "RewardSignModel"
		sign:PivotTo(c.origin * CFrame.new(0, bottom, 0))
		sign.Parent = c.parent
		local deckTop = bottom + 17.6
		local pz = -0.8
		local glow = Kit.cylY(c, "RewardPedestalGlow", 0, deckTop, deckTop + 0.25, pz, 7.9, Color3.fromRGB(120, 230, 255), Kit.deco(NEON))
		Kit.fx(glow, "Pulse", { Phase = 0.3 })
		local dinoSpot = Blocks.marker(c, "RewardDinoSpot", CFrame.new(0, deckTop + 0.25, pz))
		Contracts.tag(rc, dinoSpot, "RewardDinoSpot")
		local showH = if Leaderboards.weekly and Leaderboards.weekly.showcase then Leaderboards.weekly.showcase.height or 11 else 11
		return deckTop + 0.25 + showH
	end
	local y0, y1 = bottom, bottom + height
	local midY = (y0 + y1) / 2
	-- Rückwand: waagrechte Planken, abwechselnd heller und dunkler (von hinten sichtbar)
	local planks = 5
	local plankDark = col.wood:Lerp(col.woodDark, 0.45)
	for i = 1, planks do
		local ph = height / planks
		Blocks.box(c, "RewardPlank", V3(0, y0 + (i - 0.5) * ph, 1.6), V3(width + 0.2, ph - 0.06, 0.6), if i % 2 == 0 then col.wood else plankDark, Kit.solid(mat.planks))
	end
	-- Rahmen aus Balken
	local outerW = width + 2 * fw
	Blocks.box(c, "RewardFrame", V3(0, y1 + fw / 2, frameZ), V3(outerW, fw, frameD), col.woodDark, Kit.solid(mat.wood))
	Blocks.box(c, "RewardFrame", V3(0, y0 - fw / 2, frameZ), V3(outerW, fw, frameD), col.woodDark, Kit.solid(mat.wood))
	for _, lx in { -1, 1 } do
		Blocks.box(c, "RewardFrame", V3(lx * (width / 2 + fw / 2), midY, frameZ), V3(fw, height, frameD), col.woodDark, Kit.solid(mat.wood))
	end
	-- Eck-Klötze mit Messing-Nagel
	for _, lx in { -1, 1 } do
		for _, cy in { y0 - fw / 2, y1 + fw / 2 } do
			local cx = lx * (width / 2 + fw / 2)
			Blocks.box(c, "RewardCorner", V3(cx, cy, frameZ - 0.05), V3(fw + 0.5, fw + 0.5, frameD + 0.2), col.wood, Kit.solid(mat.wood))
			Kit.cylZ(c, "RewardNail", cx, cy, frameZ - frameD / 2 - 0.3, frameZ - frameD / 2 - 0.1, 0.7, col.gold, Kit.deco(mat.metal))
		end
	end
	-- Kopfleiste über dem Rahmen (trägt den Sockel), vorne eine dunkle Zierleiste
	local capY0 = y1 + fw
	local top = capY0 + capH
	Blocks.box(c, "RewardCap", V3(0, capY0 + capH / 2, frameZ), V3(outerW + 2.4, capH, capD), col.woodLight, Kit.solid(mat.planks))
	Blocks.box(c, "RewardCapTrim", V3(0, capY0 + 0.15, frameZ - capD / 2 - 0.1), V3(outerW + 2.0, 0.3, 0.3), col.woodDark, Kit.deco(mat.wood))
	for _, lx in { -1, 1 } do
		Kit.ball(c, "RewardFinial", V3(lx * (outerW / 2 + 0.6), top + 0.45, frameZ), 1.1, col.wood, Kit.deco(mat.wood))
	end
	-- Holzpfosten hinter dem Schild (statt Metall-Haltern), mit Fuss
	for _, lx in { -1, 1 } do
		local px = lx * (width / 2 - 4)
		Blocks.box(c, "RewardPost", V3(px, (y0 - 1.4 + capY0) / 2, 2.5), V3(1.4, capY0 - (y0 - 1.4), 1.4), col.woodDark, Kit.solid(mat.wood))
		Blocks.box(c, "RewardPostFoot", V3(px, y0 - 0.9, 1.4), V3(1.8, 1.0, 3.0), col.wood, Kit.solid(mat.planks))
	end
	-- Sockel für den Dino (oben auf der Kopfleiste): Holzscheibe mit Leuchtring
	local pedestal = Kit.cylY(c, "RewardPedestal", 0, top, top + 0.9, z + 0.2, 14, col.woodDark, Kit.solid(mat.wood))
	pedestal.CanCollide = false
	local ring = Kit.cylY(c, "RewardPedestalGlow", 0, top + 0.9, top + 1.15, z + 0.2, 14.6, Color3.fromRGB(120, 230, 255), Kit.deco(NEON))
	Kit.fx(ring, "Pulse", { Phase = 0.3 })
	local spot = Blocks.marker(c, "RewardDinoSpot", CFrame.new(0, top + 1.15, z + 0.2))
	Contracts.tag(rc, spot, "RewardDinoSpot")
	local dinoHeight = if Leaderboards.weekly and Leaderboards.weekly.showcase then Leaderboards.weekly.showcase.height or 11 else 11
	return top + 1.15 + dinoHeight
end

local function boards(rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance)
	local cfg = rc.config
	local b = cfg.boards
	local lb = Look.boards
	local col, mat = st.col, st.mat
	local color = cfg.stationColors.Leaderboards
	local model, c = Kit.zoneFor(rc, def, parent)
	-- 10.12.2026: `show` wählt die Listen (sonst alle aus Leaderboards.order); rowsPerScreen 1 = eine Liste je Bildschirm
	local order: { string } = if type(b.show) == "table" then b.show else Leaderboards.order or {}
	local bw, bh = b.size[1], b.size[2]
	local first = 1
	local rowsPer: number = b.rowsPerScreen or 2
	local screenH = rowsPer * bh + (rowsPer + 1) * b.gapY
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
		local only = if b.titleFromBoard and #ids == 1 and Leaderboards.byId then Leaderboards.byId[ids[1]] else nil
		if only and type(only.displayName) == "string" then
			title = only.displayName
		end
		Blocks.sign(c, "ScreenTitle", CFrame.new(sx, capY + lb.capHeight + lb.signHeight / 2, 0.2), V3(if only then b.screenWidth - 0.4 else b.screenWidth - 4, lb.signHeight, 0.4), color, {
			Kit.line(title, WHITE, nil, "LuckiestGuy"),
		}, WHITE, 30)
		for _, lx in { -1, 1 } do
			Blocks.box(c, "ScreenLamp", V3(sx + lx * (b.screenWidth / 2 - 3), capY + 0.2, -1.8), V3(1.6, 0.8, 1.2), col.glow, Kit.deco(NEON))
		end
		local legH = midY - gh / 2 - fw
		local legOffset = math.min(lb.legOffset, b.screenWidth / 2 - 1.2)
		for _, lx in { -1, 1 } do
			local x = sx + lx * legOffset
			Blocks.box(c, "ScreenLeg", V3(x, legH / 2, 0.3), V3(1.6, legH, 1.6), col.metalDark, Kit.solid(mat.metal))
			Blocks.box(c, "ScreenFoot", V3(x, 1.0, 0.3), V3(3.2, 0.4, 3.2), col.metalDark, Kit.deco(mat.metal))
		end
		-- Tafeln (Vertrag): Raster mit ceil(n/rowsPer) Spalten, rowsPer Reihen
		local cols = math.ceil(#ids / rowsPer)
		for j, boardId in ids do
			local r = (j - 1) // cols
			local cc = (j - 1) % cols
			local inRow = math.min(cols, #ids - r * cols)
			local x = sx + (cc - (inRow - 1) / 2) * (bw + b.gapX)
			local y = top - b.gapY - bh / 2 - r * (bh + b.gapY)
			Contracts.board(rc, c, boardId, Leaderboards.byId and Leaderboards.byId[boardId], CFrame.new(x, y, -0.7), V3(bw, bh, 0.4))
		end
	end
	local screenTop = b.bottom + screenH + 1.2 / 2 + fw + lb.capHeight + lb.signHeight
	local signTop = rewardSign(rc, c, st, screenTop + 1.2)
	Contracts.finishZone(rc, model, c, V3(0, 3, -6), V3(0, signTop + 5, 0))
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
	-- 13.12.2026 (Wunsch des Nutzers): Live-Fernseher statt zweitem "Kampfarena"-Schild. Der Bildschirm bleibt ein
	-- Schild (Ersatz-Text, falls der Client nichts zeigt); der Client (ArenaTVController) legt darauf per Tag
	-- "ArenaLiveTV" eine Mini-Arena im ViewportFrame und blendet das Schild aus.
	local display = Blocks.sign(c, "Display", CFrame.new(0, 8.8, 2.2), V3(10, 5.6, 0.6), col.screen, {
		Kit.line(string.upper(lt.battleTitle), color, 1.3, "LuckiestGuy"),
		Kit.line(lt.battleSub, WHITE, 0.8),
	}, WHITE, 24)
	game:GetService("CollectionService"):AddTag(display, "ArenaLiveTV")
	Blocks.box(c, "TVBezel", V3(0, 8.8, 2.45), V3(11, 6.6, 0.7), col.metalDark, Kit.solid(mat.metal))
	Blocks.box(c, "TVTop", V3(0, 12.3, 2.4), V3(11.6, 0.4, 1.2), col.metalDark, Kit.solid(mat.metal))
	Blocks.box(c, "TVStrip", V3(0, 5.75, 2.05), V3(9, 0.2, 0.1), color, Kit.deco(NEON))
	local onAir = Kit.ball(c, "TVOnAir", V3(4.95, 11.75, 2.05), 0.45, Color3.fromRGB(255, 59, 59), Kit.deco(NEON))
	Kit.fx(onAir, "Pulse", { Phase = 0.3 })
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
-- Spawn und Verteilung
---------------------------------------------------------------------------

local builders: { [string]: (rc: Contracts.RegionCtx, st: Kit.Style, def: any, parent: Instance) -> () } = {
	Shop = eggShop,
	Leaderboards = boards,
	AgePortal = Portals.agePortal,
	Park = Portals.parkPortal,
	Battle = battleTerminal,
	Trade = tradeStand,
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
