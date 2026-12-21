--!strict
--[[
	ZFix – entfernt Z-Fighting (Flackern) in der fertig gebauten Map.
	12.12.2026 (Wunsch des Nutzers: "nichts mehr im Boden wackelt oder glitscht", auch bei den Bestenlisten).

	Problem: Viele Klötze liegen mit einer Fläche exakt in derselben Ebene wie ein anderer Klotz
	(Bodenstreifen, Risse, Rahmen-Ecken, Treppen-Segmente, Bestenlisten-Rahmen). Seit die Map
	MaterialVariants mit Mustern hat (Sim-Stil), flackern auch gleichfarbige Überlappungen,
	weil jede Fläche ihr eigenes Muster-Raster hat.

	Lösung: Nach dem Bau alle Quader-Flächen nach Richtung sortieren, deckungsgleiche Ebenen
	(Abstand < TOL) mit echter Überlappung finden und pro Ebene "Schichten" vergeben: die grösste
	Fläche bleibt, jede weitere wird um STEP × Schicht nach aussen verlängert (nur diese eine Seite,
	die Gegenseite bleibt, wo sie war). Unsichtbar klein, aber genug gegen das Flackern.
	Verankerte Quader, seit 21.12.2026 auch Zylinder (Deckel) und Keile (Boden, Rücken, Seiten); MeshParts und
	unsichtbare Teile bleiben unberührt. Die Drachenwelt ist gespeichert und wurde einmal so bereinigt (Edit-Modus).
	Aufruf: MapService:Init nach dem Bau (task.spawn, blockiert den Start nicht).

	17.12.2026 schneller (Bäume- und Performance-Sitzung), gleiches Ergebnis:
	  - Teile unter einer Instanz mit Attribut ZFixSkip = true werden ausgelassen (Voxel-Bäume).
	  - Flächenliste nur einmal bauen; ab Durchgang 2 werden nur die Flächen der zuletzt geänderten Teile
	    neu berechnet und nur Ebenen-Gruppen geprüft, in denen eine solche Fläche liegt (alle anderen waren
	    schon im Durchgang davor ohne Änderung, ihr Ergebnis wäre gleich).
	  - In einer Ebene nur Flächen in denselben Rasterzellen vergleichen (eine Ebene umfasst oft die ganze Map).
	  - Pausen nach Rechenzeit (FRAME_BUDGET) statt nach Zählern.
]]

local ZFix = {}

local STEP = 0.04 -- Studs pro Schicht
local TOL = 0.02 -- Ebenen gelten als gleich, wenn sie näher als das sind
local MIN_OVERLAP = 0.05 -- so viel müssen sich zwei Flächen mindestens überdecken
local MAX_LEVEL = 5
local CELL = 32 -- Rasterzelle (Studs) für den Nachbar-Index
local PAD = 0.1 -- Rand um jede Fläche im Index
local BIG_CELLS = 256 -- Flächen über so vielen Zellen landen in einer eigenen Liste (gegen alle geprüft)
local FRAME_BUDGET = 0.03 -- Sekunden Rechenzeit pro Frame, dann task.wait() (nur beim Serverstart)

type Face = {
	part: Part,
	axis: number, -- 1 = X, 2 = Y, 3 = Z (Teil-Achse)
	sign: number, -- +1 / -1
	d: number,
	c: Vector3,
	u: Vector3,
	hu: number,
	v: Vector3,
	hv: number,
	area: number,
	level: number,
	dirty: boolean, -- neu berechnet seit dem letzten Durchgang
	dead: boolean, -- ersetzt (Teil wurde verlängert)
}

local function q(x: number): number
	return math.floor(x * 50 + 0.5)
end

local function cellKey(x: number, y: number, z: number): number
	return ((x + 50000) * 100000 + (y + 50000)) * 100000 + (z + 50000)
end

local function overlaps(a: Face, b: Face): boolean
	for _, axis in { a.u, a.v, b.u, b.v } do
		local ca, cb = a.c:Dot(axis), b.c:Dot(axis)
		local ra = math.abs(a.u:Dot(axis)) * a.hu + math.abs(a.v:Dot(axis)) * a.hv
		local rb = math.abs(b.u:Dot(axis)) * b.hu + math.abs(b.v:Dot(axis)) * b.hv
		if math.min(ca + ra, cb + rb) - math.max(ca - ra, cb - rb) <= MIN_OVERLAP then
			return false
		end
	end
	return true
end

local function eligible(p: Instance): boolean
	local part = p :: Part
	if p:IsA("Part") then
		if part.Shape ~= Enum.PartType.Block and part.Shape ~= Enum.PartType.Cylinder then
			return false
		end
	elseif not p:IsA("WedgePart") then
		return false
	end
	return part.Anchored
		and part.Transparency < 0.95
		and part.Size.X > 0.01
		and part.Size.Y > 0.01
		and part.Size.Z > 0.01
end

type State = {
	groups: { [string]: { Face } },
	faces: { [Part]: { Face } },
	tick0: number,
}

local function breathe(st: State)
	if os.clock() - st.tick0 > FRAME_BUDGET then
		task.wait()
		st.tick0 = os.clock()
	end
end

--- Die 6 Flächen eines Teils (neu berechnet, als dirty markiert) in die Gruppen eintragen.
local function addFaces(st: State, p: Part)
	local cf, sz = p.CFrame, p.Size
	local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local half = { sz.X / 2, sz.Y / 2, sz.Z / 2 }
	local wedge = p:IsA("WedgePart")
	local cylinder = not wedge and p.Shape == Enum.PartType.Cylinder
	if cylinder then
		local r = math.min(half[2], half[3])
		half[2], half[3] = r, r
	end
	local mine = {}
	for i = 1, 3 do
		local j, k = (i % 3) + 1, ((i + 1) % 3) + 1
		for _, sign in { 1, -1 } do
			-- Zylinder: nur die Deckel (X); Keil: Boden (-Y), Rücken (+Z) und Seiten (X), nicht die Schräge
			if (cylinder and i ~= 1) or (wedge and ((i == 2 and sign > 0) or (i == 3 and sign < 0))) then
				continue
			end
			local n = axes[i] * sign
			local c = cf.Position + n * half[i]
			local key = q(n.X) .. "," .. q(n.Y) .. "," .. q(n.Z)
			local list = st.groups[key]
			if list == nil then
				list = {}
				st.groups[key] = list
			end
			local f: Face = {
				part = p,
				axis = i,
				sign = sign,
				d = n:Dot(c),
				c = c,
				u = axes[j],
				hu = half[j],
				v = axes[k],
				hv = half[k],
				area = 4 * half[j] * half[k],
				level = 0,
				dirty = true,
				dead = false,
			}
			table.insert(list, f)
			table.insert(mine, f)
		end
	end
	local old = st.faces[p]
	if old then
		for _, f in old do
			f.dead = true
		end
	end
	st.faces[p] = mine
end

--- Schichten in einer Gruppe deckungsgleicher Flächen vergeben (Raster-Index statt jede mit jeder).
local function resolveCluster(st: State, cluster: { Face }, grow: { [Part]: { number } }): number
	local conflicts = 0
	table.sort(cluster, function(a: Face, b: Face)
		return a.area > b.area
	end)
	local hash: { [number]: { Face } } = {}
	local big: { Face } = {}
	for ai = 1, #cluster do
		local fa = cluster[ai]
		local u, v = fa.u, fa.v
		local ex = math.abs(u.X) * fa.hu + math.abs(v.X) * fa.hv + PAD
		local ey = math.abs(u.Y) * fa.hu + math.abs(v.Y) * fa.hv + PAD
		local ez = math.abs(u.Z) * fa.hu + math.abs(v.Z) * fa.hv + PAD
		local c = fa.c
		local x0, x1 = math.floor((c.X - ex) / CELL), math.floor((c.X + ex) / CELL)
		local y0, y1 = math.floor((c.Y - ey) / CELL), math.floor((c.Y + ey) / CELL)
		local z0, z1 = math.floor((c.Z - ez) / CELL), math.floor((c.Z + ez) / CELL)
		local isBig = (x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1) > BIG_CELLS
		local used: { [number]: boolean } = {}
		local seen: { [Face]: boolean } = {}
		local function test(fb: Face)
			if not seen[fb] then
				seen[fb] = true
				if fb.part ~= fa.part and overlaps(fa, fb) then
					used[fb.level] = true
					conflicts += 1
				end
			end
		end
		for _, fb in big do
			test(fb)
		end
		if isBig then
			for bi = 1, ai - 1 do
				test(cluster[bi])
			end
		else
			for cx = x0, x1 do
				for cy = y0, y1 do
					for cz = z0, z1 do
						local bucket = hash[cellKey(cx, cy, cz)]
						if bucket then
							for _, fb in bucket do
								test(fb)
							end
						end
					end
				end
			end
		end
		local level = 0
		while used[level] do
			level += 1
		end
		fa.level = math.min(level, MAX_LEVEL)
		if fa.level > 0 then
			local g = grow[fa.part]
			if g == nil then
				g = { 0, 0, 0, 0, 0, 0 }
				grow[fa.part] = g
			end
			local slot = (fa.axis - 1) * 2 + (if fa.sign > 0 then 1 else 2)
			g[slot] = math.max(g[slot], fa.level * STEP)
		end
		if isBig then
			table.insert(big, fa)
		else
			for cx = x0, x1 do
				for cy = y0, y1 do
					for cz = z0, z1 do
						local key = cellKey(cx, cy, cz)
						local bucket = hash[key]
						if bucket == nil then
							bucket = {}
							hash[key] = bucket
						end
						table.insert(bucket, fa)
					end
				end
			end
		end
		breathe(st)
	end
	return conflicts
end

--- Ein Durchgang über alle Gruppen; geprüft werden nur Ebenen mit mindestens einer dirty-Fläche.
--- Gibt (Anzahl Konflikte, geänderte Teile) zurück.
local function pass(st: State): (number, { Part })
	local conflicts = 0
	local grow: { [Part]: { number } } = {}
	for key, list in st.groups do
		-- ersetzte Flächen entfernen
		local live = {}
		local anyDirty = false
		for _, f in list do
			if not f.dead then
				table.insert(live, f)
				if f.dirty then
					anyDirty = true
				end
			end
		end
		st.groups[key] = live
		if anyDirty then
			table.sort(live, function(a: Face, b: Face)
				return a.d < b.d
			end)
			local i = 1
			while i <= #live do
				local j = i
				local dirty = live[i].dirty
				while j < #live and live[j + 1].d - live[j].d < TOL do
					j += 1
					dirty = dirty or live[j].dirty
				end
				if j > i and dirty then
					conflicts += resolveCluster(st, table.move(live, i, j, 1, {}), grow)
				end
				i = j + 1
			end
			for _, f in live do
				f.dirty = false
			end
		end
		breathe(st)
	end

	local changed = {}
	for p, g in grow do
		-- Achse 3 = -LookVector = lokales +Z, daher passt der Objektraum direkt
		p.Size += Vector3.new(g[1] + g[2], g[3] + g[4], g[5] + g[6])
		p.CFrame = p.CFrame * CFrame.new((g[1] - g[2]) / 2, (g[3] - g[4]) / 2, (g[5] - g[6]) / 2)
		table.insert(changed, p)
	end
	return conflicts, changed
end

--- Mehrere Durchgänge, weil verlängerte Teile seitlich neue (kleine) Überlappungen erzeugen können.
--- Gibt (Konflikte im 1. Durchgang, geänderte Teile gesamt, Durchgänge) zurück.
function ZFix.run(root: Instance, maxPasses: number?): (number, number, number)
	local st: State = { groups = {}, faces = {}, tick0 = os.clock() }
	-- Teile unter einer Instanz mit Attribut ZFixSkip = true auslassen (einmal vorab)
	local all = root:GetDescendants()
	local skip: { [Instance]: boolean } = {}
	for _, inst in all do
		if inst:GetAttribute("ZFixSkip") == true and not skip[inst] then
			for _, d in inst:GetDescendants() do
				skip[d] = true
			end
		end
	end
	for _, inst in all do
		if eligible(inst) and not skip[inst] then
			addFaces(st, inst :: Part)
			breathe(st)
		end
	end
	local first, total, passes = 0, 0, 0
	for k = 1, maxPasses or 6 do
		local c, changed = pass(st)
		passes = k
		if k == 1 then
			first = c
		end
		total += #changed
		if #changed == 0 then
			break
		end
		for _, p in changed do
			addFaces(st, p)
		end
		task.wait()
		st.tick0 = os.clock()
	end
	return first, total, passes
end

return ZFix
