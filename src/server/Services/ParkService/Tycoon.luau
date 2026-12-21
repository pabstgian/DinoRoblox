--!strict
--[[
	Tycoon – Park zum Ausbauen, Server-Teil (14.12.2026, Wunsch des Nutzers).

	- Liest/speichert den Stand in profile.extra.ParkTycoon (Config/ParkTycoon.luau).
	- Baut das Terrain der Parzelle je nach Stand neu (Erde ausserhalb, Gras in der Fläche, Wasserbecken,
	  Schnee/Eis, Felswand des Wasserfalls). Läuft bei jedem Öffnen und nach jedem Kauf.
	- Baut die vier runden Kauf-Felder (nur Teile des Servers, wenige) und verkauft beim Drauflaufen die nächste
	  Stufe (nur der Besitzer, Münzen über Data.spendCoins).
	- Schreibt den Stand als Attribute ans Parzellen-Modell; den Rest (Bäume, Gehege, Wasserfall, Eis, Polarlicht)
	  baut jeder Client selbst (ParkController/Tycoon), wie die übrige Park-Kulisse.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local ParkConfig = require(ReplicatedStorage.Shared.Config.Park)
local T = require(ReplicatedStorage.Shared.Config.ParkTycoon)
local ParkThemes = require(ReplicatedStorage.Shared.Config.ParkThemes) -- 21.12.2026: Drachen-Park und Unterwasser-Park
local Dragons = require(ReplicatedStorage.Shared.Config.Dragons) :: any
local ThemaLand = require(script.Parent.ThemaLand)
local ParkKit = require(ReplicatedStorage.Shared.ParkKit)
local Data = require(script.Parent.Parent.Parent.Data)

local Tycoon = {}

export type State = T.State

--- 20.12.2026 (Park im Lobby-Stil): Clients sehen ServerStorage nicht. Darum kommen die neuesten Baum-Modelle
--- (volle und "_Mid"-Fassung), die Berg-Ketten und die Lobby-Modelle (Zeitportal, Laterne, Bank, Kübel, Banner,
--- Feuerschale) einmal nach ReplicatedStorage.ParkModels. Bau: ParkController/Tycoon, Kulisse und Scenery.
do
	local ok, err = pcall(function()
		if ReplicatedStorage:FindFirstChild("ParkModels") then
			return
		end
		local mm = game:GetService("ServerStorage"):FindFirstChild("MapModels")
		if mm == nil then
			return
		end
		local out = Instance.new("Folder")
		out.Name = "ParkModels"
		local trees, lod, hero = mm:FindFirstChild("Trees"), nil, mm:FindFirstChild("Hero")
		lod = trees and trees:FindFirstChild("LOD")
		for _, n in { "Baum_Rund", "Baum_Hoch", "Baum_Urzeit", "Baum_Herbst", "Baum_Schnee", "Baum_Rund_Schnee", "Baum_Urzeit_Schnee", "Baum_Sakura", "Baum_Tempel", "Baum_Kristall" } do
			local src = trees and trees:FindFirstChild(n)
			if src then
				src:Clone().Parent = out
			end
			for _, suffix in { "_Mid", "_Far" } do
				local low = lod and lod:FindFirstChild(n .. suffix)
				if low then
					low:Clone().Parent = out
				end
			end
		end
		for _, n in { "Kette1", "Kette2", "Kette3", "ZeitPortal", "Laterne", "Bank", "Pflanzkuebel", "Banner", "Feuerschale", "DrachenStatue" } do
			local src = hero and hero:FindFirstChild(n)
			if src then
				src:Clone().Parent = out
			end
		end
		local sea = mm:FindFirstChild("See")
		for _, n in { "Seeberg1", "Seeberg2", "Seeberg3" } do -- Unterwasser-Park (21.12.2026)
			local src = sea and sea:FindFirstChild(n)
			if src then
				src:Clone().Parent = out
			end
		end
		out.Parent = ReplicatedStorage
	end)
	if not ok then
		warn("[ParkService/Tycoon] ParkModels: " .. tostring(err))
	end
end

local M = Enum.Material
--- 21.12.2026: jeder Park (Dino, Drachen, Unterwasser) hat seinen eigenen Ausbau. Alles gilt je Parzelle.
local states: { [number]: State } = {}
local models: { [number]: Model } = {}
local ownerOf: { [number]: Player } = {}
--- Parzellen eines Spielers: Park-Art -> Nummer.
local plotsOf: { [Player]: { [string]: number } } = {}
local busy: { [Player]: boolean } = {}
local lastTouch: { [Player]: number } = {}
local terrainState: { [number]: string } = {}

local purchaseSound: string? = nil
local errorSound: string? = nil
pcall(function()
	local Sounds = require(ReplicatedStorage.Shared.Config.Sounds) :: any
	purchaseSound = Sounds.purchase and Sounds.purchase.id
	errorSound = Sounds.error and Sounds.error.id
end)

---------------------------------------------------------------------------
-- Stand
---------------------------------------------------------------------------

local function readState(player: Player, theme: string): State
	local profile = Data.getProfile(player)
	local raw = profile and (profile :: any).extra and (profile :: any).extra[ParkThemes.themes[theme].extraKey]
	return T.sanitize(raw) -- rechnet alte Stände (ohne v) auf 7 Parkstufen um (T.migrate)
end

function Tycoon.getState(player: Player, theme: string?): State
	local id = theme or "dino"
	local mine = plotsOf[player]
	local index = if mine then mine[id] else nil
	return (if index then states[index] else nil) or readState(player, id)
end

--- So viele Dinos darf der Spieler in diesem Park ausstellen (theme nil = Dino-Park).
function Tycoon.capacity(player: Player, theme: string?): number
	if not T.enabled then
		return ParkConfig.slotCount
	end
	return T.capacity(Tycoon.getState(player, theme), T.bonusOf(Data.getProfile(player)))
end

---------------------------------------------------------------------------
-- Terrain
---------------------------------------------------------------------------

local function key(state: State): string
	return `{state.area}/{state.water}/{state.ice}`
end

--- Grosser Dino-See (15.12.2026, Wunsch des Nutzers): Becken mit gewelltem Ufer und sanftem Strand statt
--- senkrechter Wände (Config/ParkTycoon bigLake). Schreibt die Voxel direkt (Terrain:WriteVoxelChannels):
--- Wiese -> heller Strand (Limestone; Sand ist an diesem Ort orange) -> Kies an der Wasserlinie -> heller Grund im
--- Flachwasser -> Sand -> Erde/Schlamm in der Tiefe.
--- Wird vor den anderen Seen und Becken gebaut (die halten Abstand, ParkTycoon getLakes).
local function smooth01(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function buildBigLake(base: CFrame)
	local L = T.bigLake
	if not L then
		return
	end
	local terrain = Workspace.Terrain
	local reach = L.r + 6 + L.beach + 6
	local lo = base * Vector3.new(L.x - reach, L.water - L.depth - 8, L.z - reach)
	local hi = base * Vector3.new(L.x + reach, 8, L.z + reach)
	local region = Region3.new(lo, hi):ExpandToGrid(4)
	local ch = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local mats, occ, liq = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
	local size = ch.Size
	local corner = region.CFrame.Position - region.Size / 2
	local inv = base:Inverse()
	-- Festes Terrain erscheint 2 Studs über dem Feldwert (Wiese: Feld 0 -> sichtbar T.groundY = 2), Wasser genau auf
	-- dem Feldwert. Ufer-Feldhöhe so, dass der Strand genau an der Wasserlinie ins Wasser läuft.
	local shoreS = L.water - T.groundY
	local function noise(x: number, z: number, s: number, seed: number): number
		return math.noise(x / s, z / s, seed)
	end
	for ix = 1, size.X do
		for iz = 1, size.Z do
			local lp = inv * Vector3.new(corner.X + (ix - 0.5) * 4, 0, corner.Z + (iz - 0.5) * 4)
			local x, z = lp.X, lp.Z
			-- t > 0: an Land (Abstand zur Wasserlinie), t < 0: im Wasser
			local t = -T.lakeInset(x, z) + noise(x, z, 9, 7.3) * 1.5
			if t < L.beach + 4 then
				local s: number
				local mat: Enum.Material
				local n = noise(x, z, 7, 3.1)
				if t >= L.beach then
					-- Übergang zur Wiese
					s = 0
					mat = M.LeafyGrass
				elseif t >= 0 then
					-- Strand: fällt sanft von der Wiese zum Wasser ab
					local u = t / L.beach
					s = shoreS * (1 - smooth01(u)) + noise(x, z, 5, 9.7) * 0.5 * u * (1 - u)
					if u > 0.55 + n * 0.3 then
						mat = M.LeafyGrass
					elseif u < 0.12 + n * 0.2 then
						mat = if n > 0.1 then M.Pebble else M.Limestone
					else
						mat = M.Limestone
					end
				else
					-- Seegrund: flaches Ufer, dann tiefer
					local v = math.clamp(-t / (L.r * 0.6), 0, 1)
					s = shoreS - 0.6 - (L.depth - 0.6) * smooth01(v)
					mat = if v < 0.2 + n * 0.15 then M.Limestone elseif v < 0.42 + n * 0.2 then M.Sand elseif n > 0.15 then M.Ground else M.Mud
				end
				for iy = 1, size.Y do
					local bottom = corner.Y + (iy - 1) * 4 - base.Position.Y
					local o = math.clamp((s - bottom) / 4, 0, 1)
					occ[ix][iy][iz] = o
					mats[ix][iy][iz] = if o > 0 then mat else M.Air
					liq[ix][iy][iz] = if t < 1.5 and bottom < L.water then math.clamp((L.water - bottom) / 4, 0, 1) else 0
				end
			end
		end
	end
	terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liq })
	-- Findlinge halb im Strand (nicht am Steg)
	local rng = Random.new(4242)
	local dockAngle = math.atan2(L.dockDir.Y, L.dockDir.X)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		if math.abs((a - dockAngle + math.pi) % (2 * math.pi) - math.pi) > 0.45 then
			local rr = T.lakeRadius(a) + rng:NextNumber(1, 5)
			local bx, bz = L.x + math.cos(a) * rr, L.z + math.sin(a) * rr
			local r = rng:NextNumber(1.8, 3.4)
			terrain:FillBall((base * CFrame.new(bx, L.water - r * 0.3, bz)).Position, r, if i % 3 == 0 then M.Slate else M.Rock)
			if i % 2 == 0 then
				terrain:FillBall((base * CFrame.new(bx + r, L.water - r * 0.45, bz - r * 0.6)).Position, r * 0.6, M.Rock)
			end
		end
	end
end

--- Hügel rund um den Park (20.12.2026, Wunsch des Nutzers: ruhiger Hintergrund statt flacher Wiese, Berge sanft
--- und tief). Flach bis 40 Studs vor dem Zaun bzw. hinter dem Vorplatz, dann sanft ansteigend bis ~46 Studs vor der
--- Bergkette (Client: ParkController/Kulisse). Am Rand der Rasterzelle wieder flach (Nachbar-Parks).
--- Nur Spalten ausserhalb des flachen Bereichs werden geschrieben (Lesen-Ändern-Schreiben je Kachel).
local HILL = T.hill
local hillHeight = T.hillHeight

local function buildHills(base: CFrame)
	local terrain = Workspace.Terrain
	local tile = 64
	local R = HILL.reach
	local top = HILL.height + 16
	for tx = -R, R - 1, tile do
		for tz = -R, R - 1, tile do
			local any = hillHeight(tx + tile / 2, tz + tile / 2) > 0
			for _, cx in { tx, tx + tile } do
				for _, cz in { tz, tz + tile } do
					if hillHeight(cx, cz) > 0 then
						any = true
					end
				end
			end
			if any then
				local lo = base * Vector3.new(tx, -8, tz)
				local hi = base * Vector3.new(tx + tile, top, tz + tile)
				local region = Region3.new(lo, hi):ExpandToGrid(4)
				local ch = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
				local mats, occ, liq = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
				local size = ch.Size
				local corner = region.CFrame.Position - region.Size / 2
				local changed = false
				for ix = 1, size.X do
					for iz = 1, size.Z do
						local x = corner.X + (ix - 0.5) * 4 - base.Position.X
						local z = corner.Z + (iz - 0.5) * 4 - base.Position.Z
						local h = hillHeight(x, z)
						if h > 0 then
							changed = true
							local n = math.noise(x / 40, z / 40, 9.1)
							local mat = if h > 34 and n > 0.2 then M.Rock
								elseif n > 0.3 then M.Grass
								elseif n < -0.42 then M.Ground
								else M.LeafyGrass
							for iy = 1, size.Y do
								local bottom = corner.Y + (iy - 1) * 4 - base.Position.Y
								local o = math.clamp((h - bottom) / 4, 0, 1)
								occ[ix][iy][iz] = o
								mats[ix][iy][iz] = if o > 0 then mat else M.Air
								liq[ix][iy][iz] = 0
							end
						end
					end
				end
				if changed then
					terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liq })
				end
				task.wait()
			end
		end
	end
end

--- Kleiner See mit gewelltem Ufer und Strand (20.12.2026). Gefroren (im Schnee): Eisfläche knapp unter der Wiese,
--- Gletscher-Rand, Schnee-Ufer, kein Wasser.
local function buildSmallLake(base: CFrame, l: T.Lake, frozen: boolean)
	local terrain = Workspace.Terrain
	local beach = 6
	local waterY = -1 -- sichtbarer Wasserspiegel
	local depth = math.clamp(l.r * 0.28, 3, 7)
	local reach = l.r * 1.25 + beach + 4
	local region = Region3.new(base * Vector3.new(l.x - reach, -16, l.z - reach), base * Vector3.new(l.x + reach, 8, l.z + reach)):ExpandToGrid(4)
	local ch = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local mats, occ, liq = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
	local size = ch.Size
	local corner = region.CFrame.Position - region.Size / 2
	local shoreS = waterY - T.groundY
	for ix = 1, size.X do
		for iz = 1, size.Z do
			local x = corner.X + (ix - 0.5) * 4 - base.Position.X
			local z = corner.Z + (iz - 0.5) * 4 - base.Position.Z
			local dx, dz = x - l.x, z - l.z
			local t = math.sqrt(dx * dx + dz * dz) - T.lakeEdge(l, math.atan2(dz, dx)) -- > 0 an Land
			if t < beach + 2 then
				local n = math.noise(x / 7, z / 7, 3.3)
				local s: number
				local mat: Enum.Material
				local water = false
				if t >= beach then
					s, mat = 0, if frozen then M.Snow else M.LeafyGrass
				elseif t >= 0 then
					local u = t / beach
					s = shoreS * (1 - smooth01(u))
					if frozen then
						mat = if u < 0.35 then M.Glacier else M.Snow
					else
						mat = if u > 0.6 + n * 0.25 then M.LeafyGrass elseif u < 0.15 + n * 0.15 and n > 0.1 then M.Pebble else M.Limestone
					end
				else
					local v = math.clamp(-t / (l.r * 0.55), 0, 1)
					if frozen then
						s = shoreS + 0.6
						mat = if -t < 2.5 + n * 1.5 then M.Glacier else M.Ice
					else
						s = shoreS - 0.6 - (depth - 0.6) * smooth01(v)
						mat = if v < 0.25 + n * 0.15 then M.Limestone elseif v < 0.5 then M.Sand else M.Ground
						water = true
					end
				end
				for iy = 1, size.Y do
					local bottom = corner.Y + (iy - 1) * 4 - base.Position.Y
					local o = math.clamp((s - bottom) / 4, 0, 1)
					occ[ix][iy][iz] = o
					mats[ix][iy][iz] = if o > 0 then mat else M.Air
					liq[ix][iy][iz] = if water and t < 1 and bottom < waterY then math.clamp((waterY - bottom) / 4, 0, 1) else 0
				end
			end
		end
	end
	terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liq })
end

--- Schnee der Eis-Ecke als weiche, ausfransende Fläche (20.12.2026, Wunsch des Nutzers: keine gerade Kante).
--- Färbt nur Wiese/Erde um (Wege, Strände, Pflaster, Eis bleiben).
local SNOWABLE = { [M.Grass] = true, [M.LeafyGrass] = true, [M.Ground] = true, [M.Mud] = true }
local function paintSnow(base: CFrame, iz: T.IceZone)
	local terrain = Workspace.Terrain
	local m = 30
	local region = Region3.new(base * Vector3.new(iz.x0 - m, -8, iz.z0 - m), base * Vector3.new(iz.x1 + m, 8, iz.z1 + m)):ExpandToGrid(4)
	local ch = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy" })
	local mats = ch.SolidMaterial
	local size = ch.Size
	local corner = region.CFrame.Position - region.Size / 2
	for ix = 1, size.X do
		for jz = 1, size.Z do
			local x = corner.X + (ix - 0.5) * 4 - base.Position.X
			local z = corner.Z + (jz - 0.5) * 4 - base.Position.Z
			local dither = math.noise(x / 5.3, z / 5.3, 6.6) * 0.07
			if T.snowMask(iz, x, z) + dither < 1 then
				local col = mats[ix]
				for iy = 1, size.Y do
					if SNOWABLE[col[iy][jz]] then
						col[iy][jz] = M.Snow
					end
				end
			end
		end
	end
	terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = ch.SolidOccupancy })
end

type Rect = { x0: number, x1: number, z0: number, z1: number }

local function rectAround(x: number, z: number, r: number): Rect
	return { x0 = x - r, x1 = x + r, z0 = z - r, z1 = z + r }
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

--- Schnittfläche zweier Rechtecke (nil = keine).
local function intersect(a: Rect, b: Rect): Rect?
	if not overlaps(a, b) then
		return nil
	end
	return { x0 = math.max(a.x0, b.x0), x1 = math.min(a.x1, b.x1), z0 = math.max(a.z0, b.z0), z1 = math.min(a.z1, b.z1) }
end

--- Bereiche, in denen Wasserbecken, Fels und Eis-Ecke dieses Stands Terrain verändern (mit Rand).
local function waterRects(state: State): { Rect }
	local wz = T.waterZone(state)
	if wz == nil then
		return {}
	end
	local list = { rectAround(wz.x, wz.z, wz.r + 9) }
	if wz.cliff then
		table.insert(list, rectAround(wz.cliff.X, wz.cliff.Y, 28))
	end
	return list
end

local function iceRects(state: State): { Rect }
	local iz = T.iceZone(state)
	if iz == nil then
		return {}
	end
	return { { x0 = iz.x0 - 30, x1 = iz.x1 + 30, z0 = iz.z0 - 30, z1 = iz.z1 + 30 } } -- 20.12.2026: Schneerand franst aus
end

local builtState: { [number]: State } = {}

--- Baut das Terrain der Parzelle nach `state`. Darf warten.
--- 20.12.2026 (Wunsch des Nutzers: Ausbauten ruckeln am Handy): `prev` = Stand, der schon im Gelände steht. Dann
--- werden nur die Bereiche geräumt und neu gefüllt, die sich ändern, und was davon berührt wird. Jede
--- Terrain-Änderung geht an alle Geräte und muss dort neu gezeichnet werden. Ohne `prev` (erster Aufbau) oder wenn
--- die Fläche schrumpft (Rebirth, neuer Besitzer): alles neu.
local function buildPlotTerrain(plotIndex: number, state: State, prev: State?)
	local terrain = Workspace.Terrain
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local half = ParkConfig.size / 2
	local cell = ParkConfig.world.pitch.X
	local function block(cx: number, cy: number, cz: number, sx: number, sy: number, sz: number, material: Enum.Material, yaw: number?)
		terrain:FillBlock(base * CFrame.new(cx, cy, cz) * CFrame.Angles(0, yaw or 0, 0), Vector3.new(sx, sy, sz), material)
	end
	local function disc(cx: number, cz: number, r: number, material: Enum.Material, y: number?, h: number?)
		terrain:FillCylinder(base * CFrame.new(cx, y or -2, cz), h or 4, r, material)
	end
	local function ball(cx: number, cy: number, cz: number, r: number, material: Enum.Material)
		terrain:FillBall((base * CFrame.new(cx, cy, cz)).Position, r, material)
	end

	local x0, x1, z0, z1 = T.rect(state.area)
	local area: Rect = { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
	-- Dunklere Rasenflecken ausserhalb der Fläche (gleiche Zufallsfolge wie immer; `rng` geht danach an die Eis-Ecke)
	local rng = Random.new(plotIndex * 13 + 5)
	local flecks: { { x: number, z: number, r: number } } = {}
	for _ = 1, 18 do
		local fx, fz, fr = rng:NextNumber(-half, half), rng:NextNumber(-half, half), rng:NextNumber(3, 7)
		table.insert(flecks, { x = fx, z = fz, r = fr })
	end

	-- `touched`: alle Bereiche, die in diesem Lauf verändert werden
	local touched: { Rect } = {}
	local full = prev == nil or prev.area > state.area
	if prev and not full then
		if prev.area ~= state.area or prev.water ~= state.water then
			for _, list in { waterRects(prev), waterRects(state) } do
				table.move(list, 1, #list, #touched + 1, touched)
			end
		end
		if prev.area ~= state.area or prev.ice ~= state.ice then
			for _, list in { iceRects(prev), iceRects(state) } do
				table.move(list, 1, #list, #touched + 1, touched)
			end
		end
		for _, l in T.getLakes() do
			if T.lakeVisible(prev, l) ~= T.lakeVisible(state, l) or T.lakeFrozen(prev, l) ~= T.lakeFrozen(state, l) then
				table.insert(touched, rectAround(l.x, l.z, l.r * 1.25 + 8))
			end
		end
		if prev.area ~= state.area then
			for _, f in flecks do
				local covered = intersect(rectAround(f.x, f.z, f.r + 2), area)
				if covered then
					table.insert(touched, covered)
				end
			end
		end
		-- Räumen: Luft über dem Boden, darunter wieder Wiese
		for i, r in table.clone(touched) do
			local w, d = r.x1 - r.x0, r.z1 - r.z0
			local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
			block(cx, 24, cz, w, 48, d, M.Air)
			block(cx, -8, cz, w, 16, d, M.LeafyGrass)
			if i % 3 == 0 then
				task.wait()
			end
		end
	else
		-- Alles über dem Boden räumen (alte Stufen), Grundplatte neu
		local extent = cell + 120
		block(0, 40, 0, ParkConfig.size + 40, 80, ParkConfig.size + 40, M.Air)
		block(0, -8, 0, extent, 16, extent, M.LeafyGrass)
		task.wait()
		buildHills(base) -- 20.12.2026: Tal mit sanften Hügeln rund um den Park
	end
	--- true, wenn der Bereich neu gefüllt werden muss. Was neu gefüllt wird, zählt für alles Spätere als berührt.
	local function needs(r: Rect): boolean
		if full then
			return true
		end
		for _, t in touched do
			if overlaps(t, r) then
				table.insert(touched, r)
				return true
			end
		end
		return false
	end
	local function needsAny(list: { Rect }): boolean
		local hit = false
		for _, r in list do
			hit = needs(r) or hit
		end
		return hit
	end

	-- Ausserhalb der Fläche: grüne Wiese (Wunsch des Nutzers 14.12.2026: keine Erde), etwas dunkler als die
	-- gekaufte Fläche. Farben dieses Ortes: Grass = Olivgrün, LeafyGrass = sattes Grün.
	for _, f in flecks do
		local box = rectAround(f.x, f.z, f.r + 2)
		local covered = intersect(box, area)
		local inside = covered ~= nil
			and covered.x0 == box.x0
			and covered.x1 == box.x1
			and covered.z0 == box.z0
			and covered.z1 == box.z1
		if not inside and needs(box) then
			disc(f.x, f.z, f.r, M.Grass)
			if covered then
				block((covered.x0 + covered.x1) / 2, -2, (covered.z0 + covered.z1) / 2, covered.x1 - covered.x0, 4, covered.z1 - covered.z0, M.LeafyGrass)
			end
		end
	end
	-- Weg vom Tor
	if needs({ x0 = -4.5, x1 = 4.5, z0 = T.front - 24, z1 = T.front }) then
		block(0, -2, T.front - 12, 9, 4, 24, M.Sand)
	end
	-- Vorplatz und Ankunftskreis (wie Land.luau)
	local f = ParkConfig.front
	if needs({ x0 = -f.plazaHalfWidth, x1 = f.plazaHalfWidth, z0 = half - 2, z1 = half + f.plazaDepth - 2 }) then
		block(0, -2, half + f.plazaDepth / 2 - 2, f.plazaHalfWidth * 2, 4, f.plazaDepth, M.Pavement)
		disc(0, half + f.spawnDistance, f.spawnRadius + 4, M.Slate)
	end
	if full then
		task.wait()
	end

	-- Grosser Dino-See (15.12.2026): immer da, vor den anderen Seen
	local L = T.bigLake
	if L and needs(rectAround(L.x, L.z, L.r + L.beach + 12)) then
		buildBigLake(base)
		task.wait()
	end

	-- Seen der Parkfläche (gross und klein)
	-- 20.12.2026: feste Seen über den ganzen Park, gewelltes Ufer; im Schnee gefroren
	for _, l in T.getLakes() do
		if T.lakeVisible(state, l) and needs(rectAround(l.x, l.z, l.r * 1.25 + 8)) then
			buildSmallLake(base, l, T.lakeFrozen(state, l))
			task.wait()
		end
	end

	-- Wasserbecken: hintere linke Ecke, Fels des Wasserfalls in der Ecke am Rand
	local wz = T.waterZone(state)
	if wz and needsAny(waterRects(state)) then
		local r = wz.r
		local c = base * CFrame.new(wz.x, 0, wz.z)
		disc(wz.x, wz.z, r + 5, M.Sand)
		if state.water >= 2 then
			for i = 1, 10 do
				local a = i * 0.63 + 0.2
				ball(wz.x + math.cos(a) * (r + 3), -0.5, wz.z + math.sin(a) * (r + 3), 1.6 + (i % 3) * 0.6, M.Pebble)
			end
		end
		terrain:FillCylinder(c * CFrame.new(0, -8, 0), 16, r + 3, M.Sand)
		terrain:FillCylinder(c * CFrame.new(0, 3, 0), 22, r, M.Air)
		local depth = if state.water >= 3 then 7 else 5
		terrain:FillCylinder(c * CFrame.new(0, -1 - depth / 2, 0), depth, r, M.Water)
		task.wait()
		local cl = wz.cliff
		if cl then
			local cr = T.cliffRadius
			local d = wz.dir
			local yaw = math.atan2(-d.X, -d.Y)
			-- Felsmassiv in der Ecke, Wasserrinne oben läuft Richtung See
			ball(cl.X, -6, cl.Y, cr + 6, M.Rock)
			ball(cl.X - 6, 4, cl.Y + 4, cr - 2, M.Basalt)
			ball(cl.X + 4, 2, cl.Y - 6, cr - 3, M.Rock)
			block(cl.X, 13, cl.Y, cr * 1.7, 26, cr * 1.7, M.Basalt, yaw)
			block(cl.X - d.X * 3, 25, cl.Y - d.Y * 3, cr * 1.3, 6, cr * 1.2, M.Rock, yaw)
			ball(cl.X - 7, 27, cl.Y + 2, 6, M.LeafyGrass)
			ball(cl.X + 2, 27, cl.Y - 7, 6, M.LeafyGrass)
			block(cl.X + d.X * 2, 29, cl.Y + d.Y * 2, 7, 4, cr, M.Air, yaw)
			block(cl.X + d.X * 2, 27.5, cl.Y + d.Y * 2, 7, 3, cr, M.Water, yaw)
			task.wait()
		end
	end

	-- Eiszeit-Ecke: hintere rechte Ecke, ganzer Boden Schnee, gefrorener See, Höhle, Gletscher
	local iz = T.iceZone(state)
	if iz and needsAny(iceRects(state)) then
		-- 20.12.2026: weiche, ausfransende Schneefläche statt Rechteck (T.snowMask)
		paintSnow(base, iz)
		-- Schneewehen (nur wo Schnee liegt, nicht auf Seen)
		for i = 1, 6 + state.ice * 3 do
			local x = rng:NextNumber(iz.x0 + 4, iz.x1 - 4)
			local z = rng:NextNumber(iz.z0 + 4, iz.z1 - 4)
			local onLake = false
			for _, l in T.getLakes() do
				if T.lakeVisible(state, l) and (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r * 1.2 + 8) ^ 2 then
					onLake = true
				end
			end
			if not onLake and T.snowMask(iz, x, z) < 0.85 and (iz.lakeR <= 0 or (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 > (iz.lakeR + 6) ^ 2) then
				ball(x, -1.5, z, rng:NextNumber(3, 6), M.Snow)
			end
		end
		task.wait()
		if iz.lakeR > 0 then
			-- Gefrorener See: flache Eisfläche mit Gletscher-Rand
			disc(iz.lakeX, iz.lakeZ, iz.lakeR + 2, M.Glacier)
			disc(iz.lakeX, iz.lakeZ, iz.lakeR, M.Ice)
		end
		if state.ice >= 3 then
			-- Eishöhle in der Ecke, Öffnung zur Park-Mitte (-X, +Z)
			local hr = 8 + state.ice * 4 -- 14.12.2026: grössere Ecke, grössere Höhle (vorher 2,5 je Stufe)
			local hx, hz = iz.caveX, iz.caveZ
			ball(hx, -hr * 0.35, hz, hr, M.Glacier)
			ball(hx + 4, hr * 0.38, hz - 4, hr * 0.62, M.Snow)
			ball(hx, -1, hz, hr * 0.55, M.Air)
			block(hx - hr * 0.45, 2, hz + hr * 0.45, hr * 0.55, 7, hr * 0.9, M.Air, math.rad(45))
			disc(hx, hz, hr * 0.55, M.Ice, -2, 4)
			task.wait()
		end
		if state.ice >= 4 then
			-- Gletscher entlang der zwei Parkränder in der Ecke
			-- 14.12.2026: Gletscher über die ganze (grössere) Ecke verteilt, höher
			local span = (iz.x1 - iz.x0)
			for i = 0, 7 do
				local h = 20 - i * 1.8
				local off = span * 0.18 + i * span * 0.1
				ball(iz.x1 - 5, 2 + h * 0.4, iz.z0 + off, h * 0.75, M.Glacier)
				ball(iz.x1 - 5, 2 + h * 0.9, iz.z0 + off, h * 0.4, M.Snow)
				ball(iz.x1 - off, 2 + h * 0.4, iz.z0 + 5, h * 0.75, M.Glacier)
				ball(iz.x1 - off, 2 + h * 0.9, iz.z0 + 5, h * 0.4, M.Snow)
			end
			task.wait()
		end
	end
end

local wanted: { [number]: State } = {}
local building: { [number]: boolean } = {}

--- Bringt das Terrain der Parzelle auf den Stand `state`. Läuft schon ein Aufbau, übernimmt der den neuesten Stand
--- gleich danach (nie zwei Aufbauten derselben Parzelle zur gleichen Zeit).
function Tycoon.buildTerrain(plotIndex: number, state: State)
	wanted[plotIndex] = state
	if building[plotIndex] then
		return
	end
	building[plotIndex] = true
	while true do
		local goal = wanted[plotIndex]
		if terrainState[plotIndex] == key(goal) then
			break
		end
		local build: (number, any, any) -> () = if ParkThemes.of(plotIndex) == "dino" then buildPlotTerrain else ThemaLand.build
		local ok, err = pcall(build, plotIndex, goal, builtState[plotIndex])
		terrainState[plotIndex] = key(goal)
		if ok then
			builtState[plotIndex] = table.clone(goal)
		else
			builtState[plotIndex] = nil :: any -- halb gebaut: beim nächsten Mal alles neu
			warn(`[ParkService] Ausbau-Terrain Parzelle {plotIndex}: {err}`)
		end
	end
	building[plotIndex] = nil :: any
end

---------------------------------------------------------------------------
-- Kauf-Felder
---------------------------------------------------------------------------

local function newPart(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k2, v in props do
		(p :: any)[k2] = v
	end
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, name: string, r: number, h: number, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	return newPart(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, r * 2, r * 2),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
	})
end

local function textLabel(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, stroke: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = ""
	if stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = stroke
		s.Color = Color3.fromRGB(20, 28, 24)
		s.Parent = l
	end
	l.Parent = parent
	return l
end

type Pad = { line: string, plotIndex: number, model: Model, parts: { [string]: BasePart }, ring: BasePart, core: BasePart, title: TextLabel, stage: TextLabel, price: TextLabel, note: TextLabel, flashUntil: number }

--- 21.12.2026 (Wunsch des Nutzers): alle Pads einfach grün; grau, solange die Stufe noch gesperrt ist.
local PAD_GREEN = { Rand = Color3.fromRGB(60, 143, 53), Deck = Color3.fromRGB(99, 207, 76), Kreis = Color3.fromRGB(139, 232, 112), Mitte = Color3.fromRGB(99, 207, 76) }
local PAD_LOCKED = { Rand = Color3.fromRGB(92, 98, 94), Deck = Color3.fromRGB(140, 148, 142), Kreis = Color3.fromRGB(166, 174, 168), Mitte = Color3.fromRGB(140, 148, 142) }
local function paintPad(pad: Pad, set: { [string]: Color3 })
	for name, p in pad.parts do
		p.Color = set[name]
	end
end

local pads: { [number]: { [string]: Pad } } = {}

--- Preis einer Stufe in der Währung des Parks (Coins oder Dragon Scales) und als Text.
local function priceOf(plotIndex: number, stage: any): number
	return stage.price * ParkThemes.get(plotIndex).priceFactor
end
local function moneyText(plotIndex: number, amount: number): string
	if ParkThemes.get(plotIndex).currency == "scales" then
		return `{Dragons.amountText(amount)} Scales`
	end
	return `{T.formatNumber(amount)} coins`
end

local function setPadText(pad: Pad)
	local theme = ParkThemes.of(pad.plotIndex)
	local state = states[pad.plotIndex]
	if state == nil then
		return
	end
	local info = T.info[pad.line]
	local n, stage = T.nextStage(pad.line, state)
	pad.title.Text = ParkThemes.title(theme, pad.line, info.title)
	if n == nil or stage == nil then
		pad.stage.Text = "All bought"
		pad.price.Text = "MAX"
		pad.price.TextColor3 = Color3.fromRGB(255, 225, 90)
		pad.note.Text = ""
		paintPad(pad, PAD_GREEN)
		return
	end
	local needs = T.needs(pad.line, n)
	local locked = needs > state.area
	local extra = ""
	if pad.line == "area" then
		extra = ` · {T.area[n].dinos} Dinos`
	end
	pad.stage.Text = `Stage {n}: {ParkThemes.stageName(theme, pad.line, n, stage.name)}{extra}`
	pad.price.Text = moneyText(pad.plotIndex, priceOf(pad.plotIndex, stage))
	if locked then
		pad.price.TextColor3 = Color3.fromRGB(190, 190, 190)
		pad.note.Text = `Park level {needs} first`
		paintPad(pad, PAD_LOCKED)
	else
		pad.price.TextColor3 = Color3.fromRGB(255, 225, 90)
		pad.note.Text = "Step on to buy"
		paintPad(pad, PAD_GREEN)
	end
end

local function flash(pad: Pad, text: string, color: Color3)
	pad.note.Text = text
	pad.note.TextColor3 = color
	pad.flashUntil = os.clock() + 2
	task.delay(2.05, function()
		if os.clock() >= pad.flashUntil then
			pad.note.TextColor3 = Color3.new(1, 1, 1)
		end
	end)
end

local function playSound(parent: Instance, id: string?)
	if not id then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.7
	s.RollOffMaxDistance = 80
	s.Parent = parent
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end

local function refreshAll(plotIndex: number)
	local list = pads[plotIndex]
	if list then
		for _, pad in list do
			if os.clock() >= pad.flashUntil then
				setPadText(pad)
			else
				task.delay(pad.flashUntil - os.clock() + 0.05, function()
					if pads[plotIndex] == list then
						setPadText(pad)
					end
				end)
			end
		end
	end
end

local function writeAttributes(plotIndex: number)
	local model = models[plotIndex]
	local state = states[plotIndex]
	local player = ownerOf[plotIndex]
	if model and state and player then
		model:SetAttribute("Tycoon_area", state.area)
		model:SetAttribute("Tycoon_fence", state.fence)
		model:SetAttribute("Tycoon_water", state.water)
		model:SetAttribute("Tycoon_ice", state.ice)
		model:SetAttribute("Tycoon_rock", state.rock)
		model:SetAttribute("Tycoon_cap", Tycoon.capacity(player, ParkThemes.of(plotIndex)))
	end
end

local onChanged: ((player: Player, plotIndex: number) -> ())? = nil

--- 20.12.2026: Plätze mit Robux gekauft (MonetizationService -> ParkService.capacityChanged).
function Tycoon.capacityChanged(player: Player)
	for _, index in table.clone(plotsOf[player] or {}) do
		writeAttributes(index)
		if onChanged then
			onChanged(player, index)
		end
	end
end

--- Wird nach jedem Kauf aufgerufen (ParkService: Kapazität an die Clients).
function Tycoon.setChangedCallback(fn: (player: Player, plotIndex: number) -> ())
	onChanged = fn
end

--- Setzt den Stand (Kauf oder Test) und baut alles nach.
function Tycoon.apply(index: number, state: State)
	local player = ownerOf[index]
	if player == nil then
		return
	end
	states[index] = state
	writeAttributes(index)
	refreshAll(index)
	task.spawn(function()
		local ok, err = pcall(Tycoon.buildTerrain, index, state)
		if not ok then
			warn(`[ParkService] Ausbau-Terrain Parzelle {index}: {err}`)
		end
	end)
	if onChanged then
		task.spawn(onChanged, player, index)
	end
end

--- 15.12.2026: Ausbau beim Rebirth zurücksetzen (das Profil hat den Ausbau aller Parks schon gelöscht).
function Tycoon.reset(player: Player)
	for _, index in table.clone(plotsOf[player] or {}) do
		Tycoon.apply(index, T.sanitize(nil))
	end
end

local function purchase(player: Player, pad: Pad)
	if busy[player] then
		return
	end
	local plotIndex = pad.plotIndex
	local theme = ParkThemes.get(plotIndex)
	local state = states[plotIndex]
	if state == nil or ownerOf[plotIndex] ~= player then
		return
	end
	local n, stage = T.nextStage(pad.line, state)
	if n == nil or stage == nil then
		return
	end
	if T.needs(pad.line, n) > state.area then
		flash(pad, `Buy park level {T.needs(pad.line, n)} first`, Color3.fromRGB(255, 170, 120))
		playSound(pad.core, errorSound)
		return
	end
	busy[player] = true
	local price = priceOf(plotIndex, stage)
	local scales = theme.currency == "scales"
	local ok, err = true, nil :: string?
	if scales ~= Dragons.isActive(player) then
		ok, err = false, "wrongWallet" -- Konto passt nicht zum Park (Ortswechsel gerade im Gang)
	elseif price > 0 then
		ok, err = Data.spendCoins(player, price, "parkTycoon")
	end
	if not ok then
		busy[player] = false
		if err == "insufficientCoins" then
			local have = Data.getCoins(player) or 0
			flash(pad, `You need {moneyText(plotIndex, price - have)} more`, Color3.fromRGB(255, 120, 110))
		else
			flash(pad, "Not possible right now", Color3.fromRGB(255, 120, 110))
		end
		playSound(pad.core, errorSound)
		return
	end
	local line = pad.line
	local saved = Data.update(player, function(profile: any)
		local extra = profile.extra
		if type(extra) ~= "table" then
			error("profile.extra fehlt")
		end
		local cur = T.sanitize(extra[theme.extraKey])
		local now = (cur :: any)[line] :: number
		if now + 1 ~= n then
			error("Stufe passt nicht")
		end
		(cur :: any)[line] = n
		extra[theme.extraKey] = { v = 2, area = cur.area, fence = cur.fence, water = cur.water, ice = cur.ice, rock = cur.rock }
		return true
	end)
	if not saved then
		if price > 0 then
			Data.addCoins(player, price, "parkTycoonRefund", scales)
		end
		busy[player] = false
		flash(pad, "Error while saving", Color3.fromRGB(255, 120, 110))
		return
	end
	local newState = table.clone(state);
	(newState :: any)[line] = n
	Tycoon.apply(plotIndex, newState)
	flash(pad, `Bought: {ParkThemes.stageName(theme.id, line, n, stage.name)}!`, Color3.fromRGB(150, 255, 140))
	playSound(pad.core, purchaseSound)
	-- Kurzer Puls auf dem Feld
	local ring = pad.ring
	local size0 = ring.Size
	ring.Size = size0 + Vector3.new(0, 1.6, 1.6)
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = size0 }):Play()
	task.wait(0.6)
	busy[player] = false
end

local function buildPad(player: Player, model: Model, plotIndex: number, line: string): Pad
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local pos = T.pads[line]
	local info = T.info[line]
	local r = T.padRadius
	-- 21.12.2026 (Wunsch des Nutzers): einfache runde grüne Pads und schlichte, kleinere Schilder (Shared/ParkKit).
	local cf = base * CFrame.new(pos.X, T.groundY - 0.1, pos.Y)
	local holder = Instance.new("Model")
	holder.Name = "BuyPad_" .. line
	holder:SetAttribute("Line", line)
	local padModel = ParkKit.build("Pad", cf, holder, { collide = true })
	local signModel = ParkKit.build("PadSign", cf * CFrame.new(0, 0, -r - 1), holder, { collide = true })
	local parts: { [string]: BasePart } = {}
	for name in PAD_GREEN do
		parts[name] = padModel:FindFirstChild(name) :: BasePart
	end
	local ring, core = parts.Rand, parts.Mitte
	-- Unsichtbarer Auslöser (hoch, damit Füsse ihn sicher treffen; das Pad ist 0.7 hoch)
	local trigger = newPart(holder, {
		Name = "Trigger",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4.5, (r - 0.3) * 2, (r - 0.3) * 2),
		CFrame = cf * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanTouch = true,
	})
	-- Text auf der Tafel des Schilds (Tafel schaut zum Spawn = lokale +Z-Seite = Fläche "Back")
	local board = signModel:FindFirstChild("Panel") :: BasePart
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Label"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Adornee = board
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local title = textLabel(frame, "Title", UDim2.fromScale(0.05, 0.04), UDim2.fromScale(0.9, 0.27), info.color, 2)
	local stageL = textLabel(frame, "Stage", UDim2.fromScale(0.05, 0.33), UDim2.fromScale(0.9, 0.2), Color3.new(1, 1, 1), 1.5)
	local price = textLabel(frame, "Price", UDim2.fromScale(0.05, 0.54), UDim2.fromScale(0.9, 0.25), Color3.fromRGB(255, 225, 90), 2)
	local note = textLabel(frame, "Note", UDim2.fromScale(0.05, 0.8), UDim2.fromScale(0.9, 0.16), Color3.new(1, 1, 1), 1.5)
	gui.Parent = holder
	holder.Parent = model
	local pad: Pad = { line = line, plotIndex = plotIndex, model = holder, parts = parts, ring = ring, core = core, title = title, stage = stageL, price = price, note = note, flashUntil = 0 }
	trigger.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if character == nil or Players:GetPlayerFromCharacter(character) ~= player then
			return
		end
		local now = os.clock()
		if (lastTouch[player] or 0) + 1.2 > now then
			return
		end
		lastTouch[player] = now
		purchase(player, pad)
	end)
	return pad
end

-- Nur Studio: Test-Haken, um Stufen direkt zu setzen (für Bilder/Tests, ohne Münzen, wird nicht gespeichert).
-- ServerStorage.ParkTycoonTest:Fire(player, { area = 3, fence = 2, water = 2, ice = 1 }, "dragon") – ohne Park-Art: Dino-Park
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableEvent")
	hook.Name = "ParkTycoonTest"
	hook.Event:Connect(function(player: Player, raw: any, theme: string?)
		local mine = plotsOf[player]
		local index = if mine then mine[theme or "dino"] else nil
		if index then
			if type(raw) == "table" then
				raw.v = 2 -- Test-Stand ist schon im neuen Format (7 Parkstufen)
			end
			Tycoon.apply(index, T.sanitize(raw))
		end
	end)
	hook.Parent = game:GetService("ServerStorage")
end

--- Park geöffnet (Spielstand geladen): Stand lesen, Attribute, Terrain, Kauf-Felder.
function Tycoon.open(player: Player, model: Model, plotIndex: number)
	if not T.enabled then
		return
	end
	local theme = ParkThemes.of(plotIndex)
	local mine = plotsOf[player] or {}
	mine[theme] = plotIndex
	plotsOf[player] = mine
	ownerOf[plotIndex] = player
	models[plotIndex] = model
	states[plotIndex] = readState(player, theme)
	local list = {}
	for _, line in T.lines do
		list[line] = buildPad(player, model, plotIndex, line)
	end
	pads[plotIndex] = list
	Tycoon.apply(plotIndex, states[plotIndex])
end

function Tycoon.close(player: Player)
	for _, index in plotsOf[player] or {} do
		states[index] = nil :: any
		models[index] = nil :: any
		pads[index] = nil :: any
		ownerOf[index] = nil :: any
	end
	plotsOf[player] = nil
	busy[player] = nil
	lastTouch[player] = nil
end

return Tycoon
