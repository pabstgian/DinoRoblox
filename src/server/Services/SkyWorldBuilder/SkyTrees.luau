--!strict
--[[
	SkyTrees – ersetzt die einfachen Klotz-Bäume der Drachenwelt durch die Voxel-Baumvorlagen (19.12.2026, Wunsch des
	Nutzers: "Sie sollen die Baumvorlagen bei allen benutzen").

	    SkyTrees.apply(setFolder, setId, kit)      -- kit = SkyWorldBuilder.kit(), darf fehlen

	Aufruf nach dem Details-Schritt (SkyWorldBuilder.build und buildDetails), auch nach einem Neubau von Arena/Boden oder
	Lobby/Upscale. Mehrfach aufrufbar: gleiche Standorte ergeben gleiche Bäume (fester Zufall je Standort).

	Ablauf:
	  1. Alte Bäume (Helfer palm / roundTree / pine, Teile-Namen in LEGACY) über ihr unterstes Stamm-Stück finden:
	     Fusspunkt und Höhe (aus dem Stamm-Durchmesser).
	  2. Dazu die Standorte früherer Läufe (Attribut "Sites" am Ordner Trees), ausser ihr Unterordner wurde neu gebaut.
	  3. Alte Teile löschen, je Region den Ordner Trees neu füllen: Vorlage aus ServerStorage.MapModels.Trees, Fuss per
	     Strahl auf dem Boden. Ist der Stammfuss verbaut oder hängt er über einer Kante, rückt der Baum bis 9 Studs weiter.
	     Findet sich dort nichts, sucht ein zweiter Durchgang bis 45 Studs, aber nur auf offenem Boden (FAR_GROUND):
	     keine Bühne, kein Weg, keine Bodenzeichnung, keine Station.
	Verarbeitete Unterordner tragen das Attribut "TreesDone". Fehlt es, wurde der Ordner neu gebaut: Seine alten
	Standorte gelten dann nicht mehr, nur was jetzt darin steht.

	Die Ordner liegen je Region (Lobby/Trees, Arena/Trees, Satellites/Trees, Details/Trees): Die Kampf-Arena
	(Client, BattleUIController.PrivateArena) kopiert nur den Ordner Arena, und der Client hängt Details ausserhalb des
	Sets aus. So bleiben die Bäume jeweils bei ihrer Region.
]]

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SkyTrees = {}

local V3 = Vector3.new
local CF = CFrame.new
local TAU = math.pi * 2

local FOLDER = "Trees"
local REGIONS = { "Lobby", "Arena", "Satellites", "Details" }
--- Teile-Namen der alten Bäume.
local LEGACY = {
	PalmTrunk = true, PalmFrond = true, Coconut = true, TreeTrunk = true, TreeLeaves = true,
	PineTrunk = true, PineTier = true, PineSnow = true,
}
--- Stamm-Teil: Art und Verhältnis Stamm-Durchmesser zu Baumhöhe in den alten Helfern.
local TRUNKS: { [string]: { kind: string, ratio: number } } = {
	PalmTrunk = { kind = "palm", ratio = 0.11 },
	TreeTrunk = { kind = "round", ratio = 0.12 },
	PineTrunk = { kind = "pine", ratio = 0.09 },
}
--- Kleinkram, der weder Boden noch Hindernis ist.
local IGNORE = { "Bush", "Flower", "Grass", "Fern", "Leaf", "Leaves", "Vine", "Hang", "Mushroom", "Root", "Overhang", "Pebble", "Blob", "Particle", "Icicle", "Blossom" }

--- Vorlagen je Set und alter Art: { Name, Gewicht, Höhen-Faktor? }. Passt die Krone nicht, kommt die nächste der Liste.
--- Der Faktor hält breite Formen klein, wenn sie eine schmale Tanne ersetzen.
local CHOICE: { [string]: { [string]: { { any } } } } = {
	Tempel = {
		palm = { { "Baum_Palme", 72 }, { "Baum_Tempel", 28 } },
		planter = { { "Baum_Palme", 1 } },
		round = { { "Baum_Tempel", 1 } },
		pine = { { "Baum_Hoch", 1 } },
	},
	Kristall = {
		palm = { { "Baum_Kristall", 1 } },
		round = { { "Baum_Kristall", 1 } },
		pine = { { "Baum_Hoch_Kristall", 1 } },
	},
	Feuer = {
		palm = { { "Baum_Vulkan", 1 } },
		round = { { "Baum_Vulkan", 70 }, { "Baum_Herbst", 30 } },
		pine = { { "Baum_Hoch_Vulkan", 1 } },
	},
	Eis = {
		palm = { { "Baum_Urzeit_Schnee", 1 } },
		round = { { "Baum_Rund_Schnee", 1 } },
		pine = { { "Baum_Schnee", 66 }, { "Baum_Urzeit_Schnee", 20, 0.75 }, { "Baum_Rund_Schnee", 14, 0.9 } },
	},
}
local GROW = { 1.15, 1.3 } -- neue Höhe je alter Höhe
local MIN_HEIGHT = 14
--- Pflanzkübel (Lobby/Upscale): Jeder Kübel mit dieser Erde bekommt einen Baum, auch wenn dort kein alter Baum stand.
local PLANTER_SOIL = "UpPlanterSoil"
local PLANTER_HEIGHT = 14.5 -- wie eine alte Höhe (GROW kommt dazu)
local SINK = 0.08 -- so tief steckt der Fuss im Boden
local STAMP = "TreesDone"
local NEAR = { from = 0, to = 9, step = 1.8, spots = 10 } -- erste Suche um den alten Standort (Studs)
local FAR = { from = 10, to = 45, step = 2.5, spots = 24 } -- Ersatz-Suche, wenn dort alles verbaut ist
local FAR_GROUND = { "ArenaFloor", "IslandTop", "SchneeKante", "Grass" } -- Boden, auf dem die Ersatz-Suche stehen darf
local FAR_CLEAR = 1.5 -- zusätzlicher freier Rand um den Stammfuss

--- Frei zu haltende Flächen (Set-Koordinaten): Rechtecke { x0, x1, z0, z1 } und Kreise { x, z, r }.
local KEEP_RECT = { { -10, 10, -10, 60 }, { -130, 130, 149, 309 } }
local KEEP_DISC = { { 0, 0, 24 }, { 40, 33, 10 }, { 34, 92, 10 }, { 0, 98, 14 } }

type Site = { region: string, src: string, kind: string, x: number, y: number, z: number, h: number }

local function library(): Instance?
	local maps = ServerStorage:FindFirstChild("MapModels")
	return maps and maps:FindFirstChild("Trees")
end

type Measure = { r: number, h: number, foot: number }

--- Masse einer Vorlage (unskaliert): Kronen-Radius, Höhe, Radius des Stammfusses samt Wurzeln.
local sizes: { [string]: Measure } = {}
local function measure(name: string): Measure?
	if sizes[name] then
		return sizes[name]
	end
	local lib = library()
	local src = lib and lib:FindFirstChild(name)
	if not (src and src:IsA("Model")) then
		return nil
	end
	local box, size = src:GetBoundingBox()
	local off = src:GetPivot():PointToObjectSpace(box.Position)
	local foot = 2
	local pivot = src:GetPivot()
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Stamm" then
			local p = pivot:PointToObjectSpace(d.Position)
			if p.Y - d.Size.Y / 2 < 0.3 then
				local x, z = math.abs(p.X) + d.Size.X / 2, math.abs(p.Z) + d.Size.Z / 2
				foot = math.max(foot, math.sqrt(x * x + z * z))
			end
		end
	end
	sizes[name] = { r = math.max(size.X, size.Z) / 2, h = off.Y + size.Y / 2, foot = foot }
	return sizes[name]
end

local function keepFree(x: number, z: number, r: number): boolean
	for _, k in KEEP_RECT do
		if x > k[1] - r and x < k[2] + r and z > k[3] - r and z < k[4] + r then
			return true
		end
	end
	for _, k in KEEP_DISC do
		if (x - k[1]) ^ 2 + (z - k[2]) ^ 2 < (k[3] + r) ^ 2 then
			return true
		end
	end
	return false
end

--- Name des direkten Unterordners von `region`, in dem `d` liegt.
local function sourceOf(region: Instance, d: Instance): string
	local cur = d
	while cur.Parent and cur.Parent ~= region do
		cur = cur.Parent :: Instance
	end
	return cur.Name
end

--- Alte Bäume einer Region: Standorte und alle zugehörigen Teile.
local function legacySites(region: Instance, origin: Vector3): ({ Site }, { BasePart })
	local parts: { BasePart } = {}
	local trunks = {}
	for _, d in region:GetDescendants() do
		if LEGACY[d.Name] and d:IsA("BasePart") then
			table.insert(parts, d)
			if TRUNKS[d.Name] then
				local half = d.CFrame.XVector * d.Size.X / 2
				local a, b = d.Position - half, d.Position + half
				if a.Y > b.Y then
					a, b = b, a
				end
				table.insert(trunks, { part = d, foot = a, top = b })
			end
		end
	end
	local sites: { Site } = {}
	for _, t in trunks do
		local base = true -- unterstes Stück: kein anderes Stamm-Stück endet hier
		for _, o in trunks do
			if o ~= t and o.part.Parent == t.part.Parent and (o.top - t.foot).Magnitude < 1.2 then
				base = false
				break
			end
		end
		if base then
			local info = TRUNKS[t.part.Name]
			local p = t.foot - origin
			table.insert(sites, {
				region = region.Name, src = sourceOf(region, t.part), kind = info.kind,
				x = p.X, y = p.Y, z = p.Z, h = t.part.Size.Y / info.ratio,
			})
		end
	end
	for _, d in region:GetDescendants() do
		if d.Name == PLANTER_SOIL and d:IsA("BasePart") then
			local p = d.Position - origin
			local taken = false
			for _, s in sites do
				if math.abs(s.x - p.X) < 3 and math.abs(s.z - p.Z) < 3 then
					taken = true
				end
			end
			for _, m in region:GetDescendants() do -- Vorlage, die ein anderes Modul in den Kübel gestellt hat
				if not taken and m:IsA("Model") and string.sub(m.Name, 1, 5) == "Baum_" and (m.Parent :: Instance).Name ~= FOLDER then
					taken = (m:GetPivot().Position - d.Position).Magnitude < 5
				end
			end
			if not taken then
				table.insert(sites, {
					region = region.Name, src = sourceOf(region, d), kind = "palm",
					x = p.X, y = p.Y + d.Size.Y / 2, z = p.Z, h = PLANTER_HEIGHT,
				})
			end
		end
	end
	return sites, parts
end

--- Alle Teile des Sets, die Boden oder Hindernis sein können.
local function solids(setFolder: Instance): { BasePart }
	local list: { BasePart } = {}
	local function walk(inst: Instance)
		for _, c in inst:GetChildren() do
			if c:IsA("BasePart") then
				local ok = not LEGACY[c.Name] and c.Transparency < 0.95
				if ok then
					for _, word in IGNORE do
						if string.find(c.Name, word, 1, true) then
							ok = false
							break
						end
					end
				end
				if ok then
					table.insert(list, c)
				end
			end
			if not (c:IsA("Model") and string.sub(c.Name, 1, 5) == "Baum_") then
				walk(c)
			end
		end
	end
	for _, name in REGIONS do
		local f = setFolder:FindFirstChild(name)
		if f then
			walk(f)
		end
	end
	return list
end

--- Führt fn mit abfragbaren Teilen rund um `pos` aus (Deko ist sonst für Strahlen unsichtbar) und stellt alles zurück.
local function withQuery(all: { BasePart }, pos: Vector3, reach: number, fn: ({ BasePart }) -> any): any
	local near: { BasePart } = {}
	local changed: { BasePart } = {}
	for _, p in all do
		if p.Parent and (p.Position - pos).Magnitude < reach + p.Size.Magnitude / 2 then
			table.insert(near, p)
			if not p.CanQuery then
				p.CanQuery = true
				table.insert(changed, p)
			end
		end
	end
	local ok, result = pcall(fn, near)
	for _, p in changed do
		p.CanQuery = false
	end
	if not ok then
		error(result)
	end
	return result
end

local function pickOrder(list: { { any } }, rng: Random): { { any } }
	local total = 0
	for _, e in list do
		total += e[2]
	end
	local roll = rng:NextNumber(0, total)
	local first = 1
	for i, e in list do
		roll -= e[2]
		if roll <= 0 then
			first = i
			break
		end
	end
	local order = { list[first] }
	for i, e in list do
		if i ~= first then
			table.insert(order, e)
		end
	end
	return order
end

type Plan = { name: string, scale: number, pos: Vector3, yaw: number, r: number }

--- Sucht Vorlage, Grösse und Standplatz für einen Standort.
local function plan(site: Site, setId: string, origin: Vector3, all: { BasePart }, trees: { { pos: Vector3, r: number } }): Plan?
	local choice = CHOICE[setId]
	local kind = if site.src == "Upscale" and site.region == "Lobby" and choice.planter then "planter" else site.kind
	local list = choice[kind]
	local seed = math.floor(math.abs(site.x * 37.1 + site.z * 91.7 + site.y * 13.3) * 10) % 1000003
	local rng = Random.new(seed)
	local order = pickOrder(list, rng)
	local height = math.max(MIN_HEIGHT, site.h * rng:NextNumber(GROW[1], GROW[2]))
	local yaw = rng:NextNumber(0, TAU)
	local foot = origin + V3(site.x, site.y, site.z)

	return withQuery(all, foot, 80, function(near: { BasePart }): Plan?
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Include
		ray.FilterDescendantsInstances = near
		local over = OverlapParams.new()
		over.FilterType = Enum.RaycastFilterType.Include
		over.FilterDescendantsInstances = near

		local openOnly = false -- Ersatz-Suche: nur offener Boden
		local function groundAt(x: number, z: number): number?
			local hit = Workspace:Raycast(V3(x, foot.Y + 3, z), V3(0, -8, 0), ray)
			if hit == nil or (openOnly and not table.find(FAR_GROUND, hit.Instance.Name)) then
				return nil
			end
			return hit.Position.Y
		end
		--- Standplatz für einen Stamm mit Radius r: überall Boden, nichts im Weg.
		local function stand(x: number, z: number, r: number): number?
			local y = groundAt(x, z)
			if y == nil or math.abs(y - foot.Y) > 1.5 then
				return nil
			end
			for i = 0, 7 do
				local a = i / 8 * TAU
				local e = groundAt(x + math.cos(a) * r, z + math.sin(a) * r)
				if e == nil or math.abs(e - y) > 0.25 then
					return nil
				end
			end
			if #Workspace:GetPartBoundsInBox(CF(x, y + 4.6, z), V3(r * 1.4, 7.6, r * 1.4), over) > 0 then
				return nil
			end
			return y
		end

		local best: Plan? = nil
		local bestCost = math.huge
		local function search(S: typeof(NEAR), clear: number)
			for index, entry in order do
				local name: string = entry[1]
				local m = measure(name)
				if m then
					local scale = height * (entry[3] or 1) / m.h
					local trunkR = m.foot * scale + clear
					local crownR = m.r * scale
					for ring = 0, math.round((S.to - S.from) / S.step) do
						local d = S.from + ring * S.step
						local n = if d == 0 then 1 else S.spots
						for i = 1, n do
							local a = i / n * TAU
							local x, z = foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d
							if d > 0 and keepFree(x - origin.X, z - origin.Z, trunkR) then
								continue
							end
							local y = stand(x, z, trunkR)
							if y then
								-- Krone: Bauteile und Nachbar-Bäume in der oberen Hälfte
								local c = crownR * 1.45
								local cost = d * 0.6 + (index - 1) * 5
								cost += 4 * math.min(5, #Workspace:GetPartBoundsInBox(CF(x, y + height * 0.72, z), V3(c, height * 0.5, c), over))
								for _, t in trees do
									local gap = V3(t.pos.X - x, 0, t.pos.Z - z).Magnitude
									local want = (t.r + crownR) * 0.72
									if math.abs(t.pos.Y - y) < 25 and gap < want then
										cost += (want - gap) * 1.6
									end
								end
								if cost < bestCost then
									bestCost = cost
									best = { name = name, scale = scale, pos = V3(x, y, z), yaw = yaw, r = crownR }
								end
							end
						end
					end
				end
			end
		end
		search(NEAR, 0)
		if best == nil then
			openOnly = true
			search(FAR, FAR_CLEAR)
		end
		return best
	end)
end

--- Alle alten Bäume eines Sets durch Vorlagen ersetzen. Rückgabe: Anzahl Bäume, Anzahl Teile.
function SkyTrees.apply(setFolder: Instance, setId: string, _kit: any?): (number, number)
	local lib = library()
	if lib == nil or CHOICE[setId] == nil then
		warn(`[SkyTrees] {setId}: Vorlagen (ServerStorage.MapModels.Trees) oder Set fehlen, nichts geändert.`)
		return 0, 0
	end
	for _, list in CHOICE[setId] do
		for _, e in list do
			if measure(e[1]) == nil then
				warn(`[SkyTrees] {setId}: Vorlage {e[1]} fehlt, nichts geändert.`)
				return 0, 0
			end
		end
	end
	local origin = setFolder:GetAttribute("Origin")
	if typeof(origin) ~= "Vector3" then
		warn(`[SkyTrees] {setId}: Attribut Origin fehlt.`)
		return 0, 0
	end

	-- 1. Standorte sammeln, alte Teile und alte Ordner weg
	-- (neue Ordner stehen sofort mit "Sites" im Set: Bricht ein Lauf ab oder laufen zwei zugleich, gehen keine Standorte verloren)
	local sites: { [string]: { Site } } = {}
	local folders: { [string]: Folder } = {}
	for _, regionName in REGIONS do
		local region = setFolder:FindFirstChild(regionName)
		if region then
			local found, parts = legacySites(region, origin)
			local fresh = {}
			for _, s in found do
				fresh[s.src] = true
			end
			local old = region:FindFirstChild(FOLDER)
			if old then
				local ok, known = pcall(function()
					return HttpService:JSONDecode(old:GetAttribute("Sites") :: string)
				end)
				if ok and type(known) == "table" then
					for _, s in known do
						local src = region:FindFirstChild(s.src)
						if not fresh[s.src] and src and src:GetAttribute(STAMP) then
							table.insert(found, s)
						end
					end
				end
				old:Destroy()
			end
			for _, p in parts do
				p:Destroy()
			end
			table.sort(found, function(a, b)
				if a.x ~= b.x then
					return a.x < b.x
				end
				return a.z < b.z
			end)
			sites[regionName] = found
			for _, c in region:GetChildren() do
				c:SetAttribute(STAMP, true)
			end
			if #found > 0 then
				local folder = Instance.new("Folder")
				folder.Name = FOLDER
				folder:SetAttribute("Sites", HttpService:JSONEncode(found))
				folder.Parent = region
				folders[regionName] = folder
			end
		end
	end
	task.wait()

	-- 2. Schon stehende Vorlagen-Bäume (SkyDetails) als Nachbarn
	local trees = {}
	for _, d in setFolder:GetDescendants() do
		if d:IsA("Model") and string.sub(d.Name, 1, 5) == "Baum_" then
			local _, size = d:GetBoundingBox()
			table.insert(trees, { pos = d:GetPivot().Position, r = math.max(size.X, size.Z) / 2 })
		end
	end

	-- 3. Setzen
	local all = solids(setFolder)
	local count, total = 0, 0
	for _, regionName in REGIONS do
		local list = sites[regionName]
		local folder = folders[regionName]
		if list and folder then
			local n = 0
			for i, s in list do
				local p = plan(s, setId, origin, all, trees)
				if p then
					local model = (lib:FindFirstChild(p.name) :: Model):Clone()
					model:ScaleTo(p.scale)
					model:PivotTo(CF(p.pos - V3(0, SINK, 0)) * CFrame.Angles(0, p.yaw, 0))
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							d.Anchored = true
							d.CanTouch = false
							n += 1
						end
					end
					model.Parent = folder
					table.insert(trees, { pos = p.pos, r = p.r })
					count += 1
				else
					warn(`[SkyTrees] {setId}/{regionName}: kein fester Platz bei ({math.round(s.x)}, {math.round(s.y)}, {math.round(s.z)}), Baum weggelassen.`)
				end
				if i % 3 == 0 then
					task.wait()
				end
			end
			folder:SetAttribute("PartCount", n)
			total += n
		end
	end
	return count, total
end

return SkyTrees
