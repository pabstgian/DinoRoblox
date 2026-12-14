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
	Nur verankerte Part-Quader; MeshParts, Keile, Zylinder und unsichtbare Teile bleiben unberührt.
	Aufruf: MapService:Init nach dem Bau (task.spawn, blockiert den Start nicht).
]]

local ZFix = {}

local STEP = 0.04 -- Studs pro Schicht
local TOL = 0.02 -- Ebenen gelten als gleich, wenn sie näher als das sind
local MIN_OVERLAP = 0.05 -- so viel müssen sich zwei Flächen mindestens überdecken
local MAX_LEVEL = 5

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
}

local function q(x: number): number
	return math.floor(x * 50 + 0.5)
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
	if not p:IsA("Part") then
		return false
	end
	local part = p :: Part
	return part.Shape == Enum.PartType.Block
		and part.Anchored
		and part.Transparency < 0.95
		and part.Size.X > 0.01
		and part.Size.Y > 0.01
		and part.Size.Z > 0.01
end

--- Ein Durchgang. Gibt (Anzahl Konflikte, Anzahl geänderte Teile) zurück.
local function pass(root: Instance): (number, number)
	local groups: { [string]: { Face } } = {}
	local count = 0
	for _, inst in root:GetDescendants() do
		if eligible(inst) then
			local p = inst :: Part
			local cf, sz = p.CFrame, p.Size
			local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
			local half = { sz.X / 2, sz.Y / 2, sz.Z / 2 }
			for i = 1, 3 do
				local j, k = (i % 3) + 1, ((i + 1) % 3) + 1
				for _, sign in { 1, -1 } do
					local n = axes[i] * sign
					local c = cf.Position + n * half[i]
					local key = q(n.X) .. "," .. q(n.Y) .. "," .. q(n.Z)
					local list = groups[key]
					if list == nil then
						list = {}
						groups[key] = list
					end
					table.insert(list, {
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
					})
				end
			end
			count += 1
			if count % 1500 == 0 then
				task.wait()
			end
		end
	end

	local conflicts = 0
	local grow: { [Part]: { number } } = {}
	local checks = 0
	for _, list in groups do
		table.sort(list, function(a: Face, b: Face)
			return a.d < b.d
		end)
		local i = 1
		while i <= #list do
			local j = i
			while j < #list and list[j + 1].d - list[j].d < TOL do
				j += 1
			end
			if j > i then
				local cluster = table.move(list, i, j, 1, {})
				table.sort(cluster, function(a: Face, b: Face)
					return a.area > b.area
				end)
				for a = 1, #cluster do
					local fa = cluster[a]
					local used: { [number]: boolean } = {}
					for b = 1, a - 1 do
						local fb = cluster[b]
						if fb.part ~= fa.part and overlaps(fa, fb) then
							used[fb.level] = true
							conflicts += 1
						end
						checks += 1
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
					if checks > 20000 then
						checks = 0
						task.wait()
					end
				end
			end
			i = j + 1
		end
	end

	local changed = 0
	for p, g in grow do
		-- Achse 3 = -LookVector = lokales +Z, daher passt der Objektraum direkt
		p.Size += Vector3.new(g[1] + g[2], g[3] + g[4], g[5] + g[6])
		p.CFrame = p.CFrame * CFrame.new((g[1] - g[2]) / 2, (g[3] - g[4]) / 2, (g[5] - g[6]) / 2)
		changed += 1
	end
	return conflicts, changed
end

--- Mehrere Durchgänge, weil verlängerte Teile seitlich neue (kleine) Überlappungen erzeugen können.
--- Gibt (Konflikte im 1. Durchgang, geänderte Teile gesamt, Durchgänge) zurück.
function ZFix.run(root: Instance, maxPasses: number?): (number, number, number)
	local first, total, passes = 0, 0, 0
	for k = 1, maxPasses or 6 do
		local c, n = pass(root)
		passes = k
		if k == 1 then
			first = c
		end
		total += n
		if n == 0 then
			break
		end
		task.wait()
	end
	return first, total, passes
end

return ZFix
