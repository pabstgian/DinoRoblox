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
