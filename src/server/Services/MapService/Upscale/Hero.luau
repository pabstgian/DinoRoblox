--!strict
--[[
	MapService/Upscale/Hero – setzt die hochwertigen Blender-Modelle aus ServerStorage.MapModels.Hero in die Welten
	(19.12.2026, Wunsch des Nutzers: alle Modelle und Skelette in hoher Qualität).

	Jedes Welt-Modul darf eine Liste angeben:
	    World.heroes = { lobby = { eintrag, ... }, arena = { eintrag, ... } }
	    eintrag = {
	        model = "TempelDrache",              -- Name in ServerStorage.MapModels.Hero
	        cf = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0),  -- Welt-Koordinaten der Welt (Nullpunkt Lobby-Platz), Y = Standfläche
	        scale = 1,                           -- optional
	        replace = { "Statue", "UpStatue" },  -- optional: Namens-Anfänge alter Teile, die dafür verschwinden
	        radius = 40,                         -- optional: nur alte Teile in diesem Abstand (waagrecht) zu cf
	        collide = false,                     -- optional
	        colors = { Altname = Color3 },       -- optional: Farbe je Modell-Teil (Attribut Farbe oder Name)
	    }
	Fehlt das Modell in ServerStorage, passiert nichts und die alten Teile bleiben stehen.
]]

local ServerStorage = game:GetService("ServerStorage")

local Hero = {}

local function matches(name: string, list: { string }): boolean
	for _, prefix in list do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function removeOld(folder: Instance, list: { string }, center: Vector3, radius: number?)
	local gone: { Instance } = {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and matches(d.Name, list) then
			local delta = d.Position - center
			if radius == nil or Vector2.new(delta.X, delta.Z).Magnitude <= radius then
				table.insert(gone, d)
			end
		end
	end
	for _, d in gone do
		d:Destroy()
	end
end

--- folder: Region-Ordner (bestehende Teile), out: neuer Upscale-Ordner, origin: Nullpunkt der Welt.
function Hero.place(list: { any }?, folder: Instance, out: Instance, origin: CFrame, counter: any)
	local maps = ServerStorage:FindFirstChild("MapModels")
	local library = maps and maps:FindFirstChild("Hero")
	if list == nil or library == nil then
		return
	end
	for _, e in list do
		local template = library:FindFirstChild(e.model)
		if template and template:IsA("Model") then
			local cf = origin * e.cf
			if e.replace then
				local center = if e.replaceAt then (origin * CFrame.new(e.replaceAt)).Position else cf.Position
				removeOld(folder, e.replace, center, e.radius)
				removeOld(out, e.replace, center, e.radius)
			end
			local copy = template:Clone()
			if e.scale and e.scale ~= 1 then
				copy:ScaleTo(copy:GetScale() * e.scale)
			end
			copy:PivotTo(cf)
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = e.collide == true
					d.CanQuery = e.collide == true
					d.CanTouch = false
					local color = e.colors and (e.colors[d.Name] or e.colors[d:GetAttribute("Farbe") or ""])
					if color then
						d.Color = color
					end
					counter.n += 1
				end
			end
			copy.Parent = out
		end
	end
end

return Hero
