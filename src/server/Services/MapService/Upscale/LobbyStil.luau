--!strict
--[[
	MapService/Upscale/LobbyStil – gemeinsamer Bausatz für alle acht Lobbys (19.12.2026, Wunsch des Nutzers: Portal und
	Lobbys im gleichen Qualitätsstil wie die Zeitmaschine).

	Läuft am Ende von Upscale.run für die Region Lobby (Haupt-Welten zur Laufzeit, Drachenwelten gespeichert) und
	tauscht einfache Teile gegen Blender-Modelle aus ServerStorage.MapModels.Hero:
	  Portal       ZeitPortal (Dino-Schädel in den Haupt-Welten, Drache am Rück-Portal), liegt IM Stations-Model
	  Tribüne      Treppe (je Lauf ein Netz), Stufenwand (Relief vor jeder Stufe), eigene Farben für Deck und Vorplatz
	  Deko         Laterne, Bank, BankLang, Pflanzkuebel, Feuerschale, Lagerfeuer, Banner, DrachenStatue, Kristalle
	Alte Teile: wer trägt (Kollision, Licht, Partikel) oder als Anker dient, wird unsichtbar, der Rest verschwindet.
	Fehlt ein Modell, bleiben die alten Teile stehen. Farben: LOOK je Welt, Schlüssel = Platzhalter-Farbe im Modell.
]]

local ServerStorage = game:GetService("ServerStorage")

local LobbyStil = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad

--- stein hell/mittel/dunkel, metall hell/dunkel, rune/hell, portal dunkel..hell, haut mittel/dunkel/hell, tuch dunkel/hell
local LOOK: { [string]: any } = {
	Trias = {
		stein = { "EBCB98", "CF8F5C", "8A4527" }, metall = { "E3A046", "A9552A" }, rune = { "2FD6C8", "CFFFF6" },
		portal = { "0A2F5C", "1C62B8", "2FA0EE", "69D4FF", "C6F2FF" }, deck = "E9CFA0", deckMat = "Concrete", vorplatz = "DDB57E",
		wand = "8A4527", pflanze = { "Trias" }, deko = { "Trias" },
	},
	Jura = {
		stein = { "C3C9A6", "8E9A7C", "4F5F49" }, metall = { "E3B549", "8F6A2A" }, rune = { "4DB428", "C2F08E" },
		portal = { "0A3324", "0E5C36", "178F3E", "44C757", "BDF2A0" }, deck = "A9BC84", deckMat = "Concrete", vorplatz = "B9BE9C",
		wand = "4F5F49", pflanze = { "Jura" }, deko = { "Jura" },
	},
	Kreide = {
		stein = { "A79CB4", "75698A", "3B3348" }, metall = { "F0A23C", "99531F" }, rune = { "8A2FE0", "D6A8FF" },
		portal = { "1F0842", "43129A", "7420D0", "B057F2", "E6C0FF" }, deck = "8E83A0", deckMat = "Concrete", vorplatz = "857A99",
		wand = "3B3348", pflanze = { "Kreide" }, deko = { "Kreide" },
	},
	Eiszeit = {
		stein = { "E3EEF7", "A9C2D8", "56708F" }, metall = { "F0B545", "A4692A" }, rune = { "25A5E8", "B2E6FF" },
		portal = { "103468", "1A57B0", "2588DC", "5BB9F2", "CBEEFF" }, deck = "DCEAF5", deckMat = "Snow", vorplatz = "B7CBDD",
		wand = "56708F", pflanze = { "Eiszeit" }, deko = { "Eiszeit" },
	},
	Tempel = {
		stein = { "FFF1D0", "E2C48C", "B08848" }, metall = { "FFC531", "B5761A" }, rune = { "1FD9CE", "D2FFFA" },
		portal = { "06404A", "0C7680", "17ABA9", "55D8CE", "C6FAF0" }, deck = "F7E6BE", deckMat = "Concrete",
		wand = "B08848", pflanze = { "Trias" }, deko = { "Trias" }, haut = { "EBAA30", "B4731A", "FFDB7C" }, tuch = { "0F7C95", "22B5AA" },
	},
	Kristall = {
		stein = { "BDB0E8", "8372C4", "4A3C7E" }, metall = { "FFC75A", "A2649A" }, rune = { "E048C8", "FFB8F0" },
		portal = { "280E60", "5A20BC", "9434E0", "DE6CF2", "FFCBFA" }, deck = "A497DC", deckMat = "Concrete",
		wand = "4A3C7E", pflanze = { "Kristall" }, deko = {}, haut = { "9468EA", "5B38AE", "CDB2FF" }, tuch = { "7A2FB8", "C04FE0" },
	},
	Feuer = {
		stein = { "8D7F7A", "5F5451", "332B2B" }, metall = { "FF9A3C", "8E4A1E" }, rune = { "FF6A1A", "FFD98A" },
		portal = { "4A0A06", "A02406", "E8480C", "FF9320", "FFE08A" }, deck = "726662", deckMat = "Concrete",
		wand = "332B2B", pflanze = { "Kristall" }, deko = { "Kreide" }, haut = { "C4402A", "6E1E1C", "FF8A4A" }, tuch = { "8E1A1A", "D8391F" },
	},
	Eis = {
		stein = { "F4F8FC", "B4CBE2", "4A6A9C" }, metall = { "F2B84A", "A8742A" }, rune = { "2AAEEA", "B8EAFF" },
		portal = { "0E3578", "1A57B8", "2A8EE0", "66C4F8", "CDEFFF" }, deck = "D5E4F2", deckMat = "Concrete",
		wand = "4A6A9C", pflanze = { "Eiszeit" }, deko = { "Eiszeit" }, haut = { "86C8F0", "4786C4", "E2F8FF" }, tuch = { "2C5CA8", "57A4EA" },
	},
}

--- Vorderkanten der vier Tribünen-Stufen: Oberkante, Höhe, Breite eines Bogen-Stücks.
local TIER_TOP = { 7, 15, 24, 35 }
local TIER_RISE = { 7, 8, 9, 11 }
local TIER_WIDTH = { 9.15, 10.65, 12.55, 14.85 }
local FOCUS = V3(0, 0, 28) -- Mitte der Bögen
local FLIGHT_X = { [7] = 0, [8] = 30, [9] = 60, [11] = 90 } -- Lage der Läufe im Modell Treppe

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--- 19.12.2026 (Wunsch des Nutzers: durch Treppenränder und Feuerlaternen kann man durchlaufen): feste, unsichtbare Körper.
--- Die Modelle selbst bleiben ohne Kollision (viele Dreiecke). Masse im Modell-Raum: { Mitte, Grösse }.
local SOLID_MODELS: { [string]: { { Vector3 } } } = {
	Laterne = { { V3(0, 4.9, -0.2), V3(1.8, 9.8, 2) } },
	Feuerschale = { { V3(0, 1.9, 0), V3(3.8, 3.8, 3.8) } },
	Banner = { { V3(0, 1.2, 0), V3(3.1, 2.4, 3.1) }, { V3(0, 11, 0), V3(1.2, 20, 1.2) } },
	DrachenStatue = { { V3(0, 1.6, 0), V3(9.2, 3.2, 9.2) }, { V3(0, 8, 0.4), V3(5.5, 10, 7) } },
}
--- Einfache Deko-Teile der Lobby-Ausbauten, gegen die man läuft.
local SOLID_NAMES: { [string]: boolean } = {
	LanternStem = true, LanternShell = true, LaterneSockel = true, LaterneFuss = true, EckPfosten = true, BogenBein = true,
	BogenFuss = true, UpEdgeGate = true, UpPavilionColumn = true, UpPostCap = true, ColumnShaft = true, RuinDrum = true,
}
--- Läufe im Modell Treppe: Anfang der Rampe (z), Mitte des vorderen Pfostens (z, 0 = keiner), Höhe oben.
local FLIGHT_EDGE: { [number]: { number } } = { [7] = { -11, -12, 8.2 }, [8] = { -12.5, 0, 9.2 }, [9] = { -13, -14, 10.2 }, [11] = { -17, -18, 12.2 } }

function LobbyStil.solids(folder: Instance, home: Instance): number
	local old = home:FindFirstChild("Fest")
	if old then
		old:Destroy()
	end
	local group = Instance.new("Folder")
	group.Name = "Fest"
	local n = 0
	local function solid(class: string, cf: CFrame, size: Vector3)
		local p = Instance.new(class) :: BasePart
		p.Name = "DekoKollision"
		p.Anchored, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false
		p.Transparency = 1
		p.Size = size
		p.CFrame = cf
		p.Parent = group
		n += 1
	end
	for _, m in home:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local boxes = SOLID_MODELS[m.Name]
		if boxes then
			local s = m:GetScale()
			for _, b in boxes do
				solid("Part", m:GetPivot() * CF(b[1] * s), b[2] * s)
			end
		elseif m.Name == "Treppe" then
			local part = m:FindFirstChildWhichIsA("BasePart")
			local count = part and tonumber(string.match(part.Name, "^L(%d+)$"))
			local edge = count and FLIGHT_EDGE[count]
			if edge then
				local frame = m:GetPivot() * CF(FLIGHT_X[count :: number], 0, 0)
				local from, to, top = edge[1], 0.8, edge[3]
				local long, low = to - from, top + 0.61 * from
				for _, side in { -1, 1 } do
					local x, z = side * 6.6, (from + to) / 2
					solid("Part", frame * CF(x, low / 2, z), V3(1.1, low, long))
					solid("WedgePart", frame * CF(x, (low + top) / 2, z), V3(1.1, top - low, long))
					if edge[2] ~= 0 then
						solid("Part", frame * CF(side * 6.7, 1.45, edge[2]), V3(1.4, 2.9, 1.6))
					end
				end
			end
		end
	end
	for _, d in folder:GetDescendants() do
		if SOLID_NAMES[d.Name] and d:IsA("BasePart") then
			d.CanCollide = true
		end
	end
	group.Parent = home
	return n
end

function LobbyStil.apply(world: string, folder: Instance, out: Instance, origin: CFrame, counter: any, sky: boolean)
	local look = LOOK[world]
	local maps = ServerStorage:FindFirstChild("MapModels")
	local library = maps and maps:FindFirstChild("Hero")
	if look == nil or library == nil then
		return
	end
	local home = Instance.new("Folder")
	home.Name = "LobbyStil"
	home.Parent = out

	local tint: { [string]: Color3 } = {
		C9B99A = hex(look.stein[1]), A8977A = hex(look.stein[2]), ["6E6250"] = hex(look.stein[3]),
		E8A936 = hex(look.metall[1]), A66A1C = hex(look.metall[2]),
		["3FC9FF"] = hex(look.rune[1]), C9F3FF = hex(look.rune[2]),
		["10204F"] = hex(look.portal[1]), ["1C49A8"] = hex(look.portal[2]), ["2F86F0"] = hex(look.portal[3]),
		["69C8FF"] = hex(look.portal[4]), E6FAFF = hex(look.portal[5]),
	}
	if look.haut then
		tint["5B7FD6"], tint["3B57A6"], tint["8FB2F5"] = hex(look.haut[1]), hex(look.haut[2]), hex(look.haut[3])
	end
	local cloth: { [string]: Color3 } = {}
	if look.tuch then
		cloth.B3202C, cloth.D63A42 = hex(look.tuch[1]), hex(look.tuch[2])
	end

	--- Kopie eines Modells; keep(name) wählt Teile aus.
	local function place(name: string, cf: CFrame, scale: number?, keep: ((string) -> boolean)?, parent: Instance?): Model?
		local template = library:FindFirstChild(name)
		if not (template and template:IsA("Model")) then
			return nil
		end
		local copy = template:Clone()
		copy:SetAttribute("Fertig", nil)
		for _, d in copy:GetChildren() do
			if d:IsA("BasePart") then
				if keep and not keep(d.Name) then
					d:Destroy()
				else
					local key = d:GetAttribute("Farbe") :: string?
					local color = key and (if string.find(d.Name, "Haut") then (cloth[key] or tint[key]) else tint[key])
					if color then
						d.Color = color
					end
					counter.n += 1
				end
			end
		end
		if scale and scale ~= 1 then
			copy:ScaleTo(scale)
		end
		copy:PivotTo(cf)
		copy.Parent = parent or home
		return copy
	end

	local all: { BasePart } = {}
	for _, root in { folder, out } do
		if root ~= folder or not out:IsDescendantOf(folder) then
			for _, d in root:GetDescendants() do
				if d:IsA("BasePart") and d:FindFirstAncestor("LobbyStil") == nil then
					table.insert(all, d)
				end
			end
		end
	end
	local oldUpscale = folder:FindFirstChild("Upscale")
	local function list(prefixes: { string }, exact: boolean?): { BasePart }
		local found = {}
		for _, p in all do
			if p.Parent and not (oldUpscale and oldUpscale ~= out and p:IsDescendantOf(oldUpscale)) then
				for _, prefix in prefixes do
					if p.Name == prefix or (not exact and string.sub(p.Name, 1, #prefix) == prefix) then
						table.insert(found, p)
						break
					end
				end
			end
		end
		return found
	end
	local function hide(p: BasePart)
		p.Transparency = 1
		p.CastShadow = false
		for _, c in p:GetChildren() do
			if c:IsA("Decal") or c:IsA("SurfaceGui") then
				c:Destroy()
			end
		end
	end
	--- Trägt, leuchtet oder Anker: unsichtbar. Sonst weg.
	local function retire(parts: { BasePart }, anchorName: string?)
		for _, p in parts do
			if p.CanCollide or p.Name == anchorName or p:FindFirstChildWhichIsA("Light", true) or p:FindFirstChildWhichIsA("ParticleEmitter", true) then
				hide(p)
			else
				p:Destroy()
			end
		end
	end
	local function near(parts: { BasePart }, pos: Vector3, radius: number): { BasePart }
		local found = {}
		for _, p in parts do
			local d = p.Position - pos
			if d.X * d.X + d.Z * d.Z <= radius * radius then
				table.insert(found, p)
			end
		end
		return found
	end
	local function bottom(p: BasePart): Vector3
		local c, s = p.CFrame, p.Size / 2
		local h = math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z
		return p.Position - V3(0, h, 0)
	end
	--- Blick (waagrecht) von pos nach target, Standfläche y.
	local function facing(pos: Vector3, target: Vector3): CFrame
		local flat = V3(target.X, pos.Y, target.Z)
		return if (flat - pos).Magnitude < 0.01 then CF(pos) else CFrame.lookAt(pos, flat)
	end
	local has = function(name: string): boolean
		return library:FindFirstChild(name) ~= nil
	end
	local focus = origin * FOCUS

	local function portal()
		if not has("ZeitPortal") then
			return
		end
		for _, dais in list({ "Dais3" }, true) do
			local model = dais.Parent :: Instance
			local stele = model:FindFirstChild("Stele")
			local base = model:FindFirstChild("BaseInner")
			if not (stele and stele:IsA("BasePart") and base and base:IsA("BasePart")) then
				continue
			end
			for _, c in model:GetChildren() do
				local n = c.Name
				if n == "PortalRibs" or n == "SwirlArms" or n == "ZeitPortal" or n == "PortalKollision" or string.sub(n, 1, 5) == "Crown"
					or n == "BaseRivet" or n == "LockNode" or n == "LockRay" or n == "SwirlInner" or n == "SwirlCore" or string.match(n, "^Swirl%d") then
					c:Destroy()
				elseif n == "Plane" and c:IsA("BasePart") then
					c.Transparency = 1
					c.CastShadow = false
				elseif n == "LockBarrier" and c:IsA("BasePart") then
					c.Size = V3(17.4, 17.4, 17.4)
				end
			end
			local center = V3(dais.Position.X, base.Position.Y + 0.1, dais.Position.Z)
			local front = if sky then origin.Position + V3(0, 0, 100) else origin.Position - V3(0, 0, 100)
			local frame = facing(center, front)
			local want: { [string]: boolean } = { Teil = true, Runen = true, Trichter = true, Splitter = true }
			if sky then
				want.Drache, want.DracheHaut = true, true
			else
				want.Dino = true
			end
			for _, d in look.deko do
				want[d] = true
			end
			local gate = place("ZeitPortal", frame, 1, function(name)
				return want[name] == true or string.sub(name, 1, 7) == "Strudel"
			end, model)
			if gate then
				-- Strudel und Splitter drehen sich beim Client (LobbyFxController: Fx Spin um die Z-Achse des Drehpunkts)
				local hub = frame * CF(0, 10.2, 0)
				for prefix, speed in { StrudelAV = 0.9, StrudelBV = 1.35, StrudelAH = -0.9, StrudelBH = -1.35, Splitter = 0.16 } do
					local spin = Instance.new("Model")
					spin.Name = prefix
					for _, p in gate:GetChildren() do
						if p:IsA("BasePart") and p.Name == prefix then
							p.Parent = spin
						end
					end
					spin.WorldPivot = hub
					spin:SetAttribute("Fx", "Spin")
					spin:SetAttribute("Speed", speed)
					spin:AddTag("LobbyFx")
					spin.Parent = gate
				end
				if not sky then
					for _, p in gate:GetDescendants() do
						if p:IsA("BasePart") and (p.Name == "Trichter" or string.sub(p.Name, 1, 7) == "Strudel") then
							p:SetAttribute("LockDim", true)
						end
					end
				end
			end
			-- Kollision: Sockel-Seiten mit Säulen (kein Durchlaufen) und der Steg in der Mitte
			local function block(cf: CFrame, size: Vector3)
				local p = Instance.new("Part")
				p.Name = "PortalKollision"
				p.Anchored, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false
				p.Transparency = 1
				p.Size = size
				p.CFrame = frame * cf
				p.Parent = model
				counter.n += 1
			end
			for _, s in { -1, 1 } do
				block(CF(s * 9.6, 6, 0), V3(8, 12, 8.6))
				block(CF(s * 16.6, 5, 0), V3(5, 10, 5))
			end
			block(CF(0, 0.35, 0), V3(9, 0.75, 30))
			-- Schild neben den Aufgang (vorher mitten davor)
			local side = frame * CF(12.6, 2.4 - center.Y + origin.Position.Y, -17.6) * ANG(0, rad(-22), 0)
			stele.CFrame = side
			local lock = model:FindFirstChild("LockSign")
			if lock and lock:IsA("BasePart") then
				lock.CFrame = side * CF(0, 0, -0.55)
			end
			local label = model:FindFirstChild("Label")
			if label and label:IsA("BasePart") then
				label.CFrame = CF(center.X, origin.Position.Y + 42, center.Z)
			end
		end
	end

	--- 21.12.2026 (Wunsch des Nutzers): Das Portal zu den Parks in den Dino-Lobbys sieht aus wie das Portal im normalen
	--- Park (ParkController/Scenery "ReturnPortal"): gleiches Modell ZeitPortal, kleiner, passend in die Nische.
	local function parkPortal()
		if sky or not has("ZeitPortal") then
			return
		end
		local S = 0.66
		local stay = { ParkTravelTrigger = true, PromptAnchor = true, Label = true, SwirlFx = true, Plane = true }
		for _, trip in list({ "ParkTravelTrigger" }, true) do
			local model = trip.Parent :: Instance
			local center = V3(trip.Position.X + 1.5, origin.Position.Y, trip.Position.Z)
			local frame = facing(center, center + V3(100, 0, 0))
			local want: { [string]: boolean } = { Teil = true, Runen = true, Trichter = true, Splitter = true, Dino = true }
			for _, d in look.deko do
				want[d] = true
			end
			local gate = place("ZeitPortal", frame, S, function(name)
				return want[name] == true or string.sub(name, 1, 7) == "Strudel"
			end, model)
			if gate == nil then
				continue
			end
			for _, c in model:GetChildren() do
				if c ~= gate and not stay[c.Name] and (c:IsA("BasePart") or c:IsA("Model")) then
					c:Destroy()
				end
			end
			local hub = frame * CF(0, 10.2 * S, 0)
			local shift = hub.Position - trip.Position
			for _, name in { "ParkTravelTrigger", "SwirlFx", "Plane" } do
				local p = model:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					p.CFrame += shift
				end
			end
			trip.Size = V3(1.6, 15.2 * S, 15.2 * S)
			local plane = model:FindFirstChild("Plane")
			if plane and plane:IsA("BasePart") then
				hide(plane)
				plane.CanCollide = false
			end
			for prefix, speed in { StrudelAV = 0.9, StrudelBV = 1.35, StrudelAH = -0.9, StrudelBH = -1.35, Splitter = 0.16 } do
				local spin = Instance.new("Model")
				spin.Name = prefix
				for _, p in gate:GetChildren() do
					if p:IsA("BasePart") and p.Name == prefix then
						p.Parent = spin
					end
				end
				spin.WorldPivot = hub
				spin:SetAttribute("Fx", "Spin")
				spin:SetAttribute("Speed", speed)
				spin:AddTag("LobbyFx")
				spin.Parent = gate
			end
			-- Seiten fest, die Mitte ist frei zum Durchlaufen
			for _, b in { { V3(-9.6, 6, 0), V3(8, 12, 8.6) }, { V3(9.6, 6, 0), V3(8, 12, 8.6) }, { V3(0, 0.35, 0), V3(9, 0.75, 30) } } do
				local p = Instance.new("Part")
				p.Name = "PortalKollision"
				p.Anchored, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false
				p.Transparency = 1
				p.Size = b[2] * S
				p.CFrame = frame * CF(b[1] * S)
				p.Parent = model
				counter.n += 1
			end
		end
	end

	local function tribune()
		local flat = (Enum.Material :: any)[look.deckMat]
		-- Deck: ruhige Platten, Wände dunkler, Vorplatz eigene Farbe (keine Fels-Struktur von unten bis oben)
		for _, p in list({ "TierDeck" }) do
			p.Color, p.Material, p.MaterialVariant = hex(look.deck), flat, ""
		end
		for _, p in list({ "Forecourt" }, true) do
			if look.vorplatz then
				p.Color, p.Material, p.MaterialVariant = hex(look.vorplatz), flat, ""
			end
		end
		if not sky then
			-- Saum zwischen Platz und Vorplatz: deckt die gezackten Kanten der Bogen-Stücke (Wunsch des Nutzers)
			for _, e in { { 0, 0.1, -55.9, 132, 0.16, 5, look.stein[2], flat }, { 0, 0.13, -53.3, 132, 0.2, 0.5, look.metall[1], Enum.Material.Metal },
				{ 0, 0.13, -58.5, 132, 0.2, 0.5, look.metall[1], Enum.Material.Metal } } do
				local p = Instance.new("Part")
				p.Name = "VorplatzSaum"
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Size = V3(e[4], e[5], e[6])
				p.CFrame = origin * CF(e[1], e[2] - 0.02, e[3])
				p.Color, p.Material = hex(e[7]), e[8]
				p.Parent = home
				counter.n += 1
			end
		end
		if world == "Trias" then
			-- Pflaster in einer Art: Wege, Portal-Feld und Sockel ohne die grossen Fels-Steine
			for name, color in { Path = look.stein[2], FieldBase = look.stein[1], FieldInner = look.stein[2], Dais1 = look.stein[3], Dais2 = look.stein[2], Dais3 = look.stein[1], SpawnMedallion = look.stein[2] } do
				for _, p in list({ name }, true) do
					p.Color, p.Material, p.MaterialVariant = hex(color), flat, ""
				end
			end
		end
		local walls = list(if sky then { "TribuneTier" } else { "Tier1", "Tier2", "Tier3", "Tier4" }, true)
		local template = library:FindFirstChild("Stufenwand")
		for i, p in walls do
			local top = p.Position.Y + p.Size.Y / 2 - origin.Position.Y
			local k = 1
			for j, t in TIER_TOP do
				if math.abs(top - t) < math.abs(top - TIER_TOP[k]) then
					k = j
				end
			end
			if sky then
				p.Color, p.Material, p.MaterialVariant = hex(look.deck), flat, ""
			else
				p.Color, p.Material, p.MaterialVariant = hex(look.wand), Enum.Material.SmoothPlastic, ""
			end
			local dir = p.CFrame.LookVector
			if dir:Dot(focus - p.Position) < 0 then
				dir = -dir
			end
			local foot = p.Position + dir * (p.Size.Z / 2)
			foot = V3(foot.X, origin.Position.Y + TIER_TOP[k] - TIER_RISE[k], foot.Z)
			if template then
				local frame = CFrame.lookAt(foot, foot + dir)
				local tag, shift = if i % 2 == 0 then "WA" else "WB", if i % 2 == 0 then 0 else 20
				local sx, sy = TIER_WIDTH[k] / 10, (TIER_RISE[k] - 0.8) / 6.2
				for _, d in template:GetChildren() do
					if d:IsA("BasePart") and d.Name == tag then
						local c = d:Clone()
						local pos = d.Position - V3(shift, 0, 0)
						c.Size = V3(d.Size.X * sx, d.Size.Y * sy, d.Size.Z)
						c.CFrame = frame * CF(pos.X * sx, pos.Y * sy, pos.Z) * d.CFrame.Rotation
						c.Color = tint[d:GetAttribute("Farbe") :: string] or d.Color
						c.CastShadow = false
						c.Name = "Stufenwand"
						c.Parent = home
						counter.n += 1
					end
				end
			end
		end
		-- Treppen: je Lauf ein Netz, die alten Stufen tragen unsichtbar weiter
		local steps = list(if sky then { "TribuneStep" } else { "Stair1", "Stair2", "Stair3", "Stair4" }, true)
		local flights: { [string]: { BasePart } } = {}
		for _, p in steps do
			local key = `{if p.Position.X > origin.Position.X then "R" else "L"}{math.floor(bottom(p).Y - origin.Position.Y + 0.5)}`
			flights[key] = flights[key] or {}
			table.insert(flights[key], p)
		end
		if has("Treppe") then
			for _, flight in flights do
				table.sort(flight, function(a, b)
					return a.Size.Y < b.Size.Y
				end)
				local n = #flight
				local shift = FLIGHT_X[n]
				if shift then
					local low, high = flight[1].Position, flight[n].Position
					local up = V3(high.X - low.X, 0, high.Z - low.Z).Unit
					local at = high + up * 0.75
					at = V3(at.X, bottom(flight[n]).Y, at.Z)
					place("Treppe", CFrame.lookAt(at, at - up) * CF(-shift, 0, 0), 1, function(name)
						return name == "L" .. n
					end)
					for _, p in flight do
						hide(p)
					end
				end
			end
			for _, p in list({ "StairTread" }) do
				hide(p)
			end
			for _, p in list({ "StairEdge" }, true) do
				p:Destroy()
			end
		end
		if not sky then
			-- Stufen-Schilder vor das Relief, Klötzchen-Deko (Gold, Bernstein, Rippen) an den Stufen weg
			for _, p in list({ "TierSign" }) do
				local d = focus - p.Position
				p.CFrame += V3(d.X, 0, d.Z).Unit * 0.75
			end
			for _, p in list({ "GoldOre", "WallRib", "DigBone", "Amber" }, true) do
				if p.Position.Y - origin.Position.Y < 34 then
					p:Destroy()
				end
			end
			local sticks = list({ "Crystal" }, true)
			if has("Kristalle") then
				while #sticks > 0 do
					local group, rest, sum = {}, {}, Vector3.zero
					for _, p in sticks do
						if (p.Position - sticks[1].Position).Magnitude < 7 then
							table.insert(group, p)
							sum += p.Position
						else
							table.insert(rest, p)
						end
					end
					local mid = sum / #group
					local floor = origin.Position.Y
					for _, t in TIER_TOP do
						if mid.Y > origin.Position.Y + t - 0.5 then
							floor = origin.Position.Y + t
						end
					end
					place("Kristalle", facing(V3(mid.X, floor, mid.Z), focus), 0.85)
					for _, p in group do
						p:Destroy()
					end
					sticks = rest
				end
			end
		end
	end

	local function props()
		if has("Laterne") then
			for _, p in list(if sky then { "LampPole" } else { "LanternPole" }, true) do
				local foot = bottom(p)
				foot = V3(foot.X, if sky then foot.Y else origin.Position.Y, foot.Z)
				place("Laterne", facing(foot, origin.Position), if sky then 1.1 else 1)
			end
			retire(list(if sky then { "LampPole", "LampHead", "LampCap", "LampTop", "LampBase" } else { "LanternBase", "LanternPole", "LanternHead", "LanternCap" }, true), "LampPole")
		end
		for _, b in { { "PlazaBench", "Bank" }, { "Bench", "BankLang" } } do
			if has(b[2]) then
				local backs = list({ b[1] .. "Back" }, true)
				for _, seat in list({ b[1] .. "Seat" }, true) do
					local back, best = nil, 5
					for _, q in backs do
						local d = (q.Position - seat.Position).Magnitude
						if d < best then
							back, best = q, d
						end
					end
					if back then
						local pos = V3(seat.Position.X, bottom(seat).Y - 1.95, seat.Position.Z)
						local away = seat.Position - back.Position
						place(b[2], CFrame.lookAt(pos, pos + V3(away.X, 0, away.Z)), 1)
					end
				end
				for _, p in list({ b[1] }) do
					if sky or p.CanCollide or p.Name == b[1] .. "Seat" then
						hide(p)
					else
						p:Destroy()
					end
				end
			end
		end
		if has("Pflanzkuebel") then
			local trunks = list({ "PlanterTrunk" }, true)
			for i, box in list({ "PlanterBox" }, true) do
				local tree = #near(trunks, box.Position, 1) > 0
				local foot = bottom(box)
				place("Pflanzkuebel", CF(foot) * ANG(0, i * 0.8, 0), box.Size.X / 3 * (if tree then 1.75 else 1.15), function(name)
					return name == "Teil" or name == "Runen" or table.find(look.pflanze, name) ~= nil
				end)
			end
			retire(list({ "PlanterBox", "PlanterBush", "PlanterLeaves", "PlanterSoil", "PlanterTrunk" }, true))
		end
		if has("Feuerschale") then
			-- { Anker, Namens-Anfänge, Grösse }
			local bowls = ({
				Trias = { "BowlStem", { "Bowl" }, 1 }, Eiszeit = { "TorchBowl", { "Torch", "Flame" }, 1.05 },
				Tempel = { "UpBowlFoot", { "UpBowl" }, 0.72 }, Feuer = { "BrazierFoot", { "Brazier" }, 1.35 },
			} :: any)[world]
			if bowls then
				local anchors = list({ bowls[1] }, true)
				local old = list(bowls[2])
				for _, a in anchors do
					local foot = bottom(a)
					if world == "Eiszeit" then
						foot = V3(foot.X, origin.Position.Y, foot.Z)
					end
					place("Feuerschale", facing(foot, origin.Position), bowls[3])
					retire(near(old, a.Position, 4.5), bowls[1])
				end
			end
		end
		if world == "Eiszeit" and has("Lagerfeuer") then
			local at = origin * V3(-53, 0, -34)
			retire(near(list({ "FireAsh", "FireStone", "FireLog", "Flame", "Spit", "LogSeat", "LogFur" }), at, 13))
			local camp = place("Lagerfeuer", CF(at) * ANG(0, rad(35), 0), 1)
			if camp then
				-- Flammen: aussen durchscheinend, dazu ein Feuer-Effekt und warmes Licht
				for _, p in camp:GetChildren() do
					if p:IsA("BasePart") and p.Name == "Flamme" then
						local key = p:GetAttribute("Farbe")
						if key == "FF5A1A" then
							p.Transparency = 0.45
							local h = p.Size.Y
							p.Size = V3(p.Size.X * 0.86, h * 0.8, p.Size.Z * 0.86)
							p.CFrame -= V3(0, h * 0.1, 0)
						end
					end
				end
				local core = Instance.new("Part")
				core.Name = "FeuerKern"
				core.Anchored, core.CanCollide, core.CanTouch, core.CanQuery, core.CastShadow = true, false, false, false, false
				core.Transparency = 1
				core.Size = V3(2.4, 0.4, 2.4)
				core.CFrame = CF(at + V3(0, 1.2, 0))
				local fire = Instance.new("Fire")
				fire.Size, fire.Heat = 7, 9
				fire.Color, fire.SecondaryColor = hex("FF9A2E"), hex("FF4A12")
				fire.Parent = core
				local light = Instance.new("PointLight")
				light.Color, light.Brightness, light.Range = hex("FFB060"), 1.2, 22
				light.Parent = core
				core.Parent = camp
				counter.n += 1
			end
		end
		if sky and has("Banner") then
			retire(list({ "UpStandard" }))
			for _, p in { V3(-30, 0, -61), V3(30, 0, -61), V3(-46, 0, -55), V3(46, 0, -55) } do
				local at = origin * p
				place("Banner", facing(at, at + V3(0, 0, 10)), 0.95)
			end
		end
		if sky and has("DrachenStatue") then
			local old = list({ "Statue" })
			for _, plinth in list({ "StatuePlinth" }, true) do
				local head: BasePart? = nil
				for _, p in near(old, plinth.Position, 9) do
					if p.Name == "StatueSnout" or (head == nil and p.Name == "StatueHead") then
						head = p
					end
				end
				local foot = bottom(plinth)
				local target = plinth:GetAttribute("Blick") :: Vector3?
				if head then
					target = head.Position - plinth.Position
					plinth:SetAttribute("Blick", target)
				end
				local dir = target or (origin.Position - foot)
				place("DrachenStatue", facing(foot, foot + dir), if world == "Tempel" then 0.78 else 1.05)
			end
			retire(old, "StatuePlinth")
		end
	end

	for name, step in { Portal = portal, ParkPortal = parkPortal, Tribuene = tribune, Deko = props } do
		local ok, err = pcall(step)
		if not ok then
			warn(`[LobbyStil] {world}/{name} fehlgeschlagen: {err}`)
		end
	end
	local okSolid, made = pcall(LobbyStil.solids, folder, home)
	if okSolid then
		counter.n += made
	else
		warn(`[LobbyStil] {world}/Fest fehlgeschlagen: {made}`)
	end
end

return LobbyStil
