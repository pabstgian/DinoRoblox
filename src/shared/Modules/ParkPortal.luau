--!strict
--[[
	ParkPortal – das eine Portal zwischen Lobby und Park (22.12.2026, Wunsch des Nutzers: "ein schönes, stilistisches,
	simples Portal in Blender, für beide Richtungen").

	Benutzt von: MapService/Regions/LobbyDetail/Portals.parkPortal (Dino-Lobbys, Drachen-Inseln, Unterwasserwelt) und
	ParkController/Scenery (Rückkehr-Portal in allen Parks).
	Modell: ReplicatedStorage.ParkPortalModell, sechs Unions ohne Upload, gebaut nach Dino-Werbung/Blender/parkportal.py.
	Fuss auf y = 0, Vorderseite -Z (Rückseite gleich), Stufe 0.5 hoch, Öffnung 8.9 breit und bis zum Boden offen.
	Farben je Welt: LOOK { Stein, Dunkel, Gold, Akzent, Flaeche, Strudel }.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ParkPortal = {}

local V3 = Vector3.new
local CF = CFrame.new

--- Masse bei Massstab 1: Mitte des Strudels, Öffnung (Breite, Höhe ab Stufe), Stufe, Oberkante.
ParkPortal.swirlY = 6.9
ParkPortal.opening = { 8.6, 11.4 }
ParkPortal.step = 0.5
ParkPortal.top = 18.3

local PARTS = { "Stein", "Dunkel", "Gold", "Akzent", "Flaeche", "Strudel" }
local LOOK: { [string]: { string } } = {
	-- Dino-Lobbys
	Trias = { "E6CB96", "B98E5E", "F2B33D", "22A79A", "25A9BC", "B5F2EA" },
	Jura = { "D3D2AC", "8E8A66", "E3B549", "3E9B46", "2C9A63", "C2F0B8" },
	Kreide = { "C9BBD0", "7D6C8C", "F0A23C", "7E48B8", "6A3FB0", "DCC2FF" },
	Eiszeit = { "E3EEF7", "8FAAC4", "F0B545", "2F8FCB", "2C8FD0", "D6F0FF" },
	-- Drachen-Inseln
	Tempel = { "F6E3B6", "C09A5C", "FFC531", "0F8C95", "1FA6A6", "C8F6EC" },
	Kristall = { "BDB0E8", "6F5FB0", "FFC75A", "B845B0", "8440D0", "F4C8F8" },
	Feuer = { "9A8A82", "5A4C49", "FF9A3C", "B8382A", "D0561C", "FFE0A0" },
	Eis = { "EEF4FA", "8FAFD0", "F2B84A", "3F88CC", "3A97DC", "DCF4FF" },
	-- Unterwasserwelt
	Riff = { "F4D3A6", "C98F78", "FFC531", "E8657A", "1F9CC0", "C6FFF4" },
	Stadt = { "CFE0D0", "7FA596", "F2B62E", "157A6A", "1F9C8A", "CFFBE6" },
	Vulkan = { "8D7B90", "5A4860", "FFB627", "C2472E", "A0407E", "FFC79A" },
	Tiefsee = { "8FB4DC", "4F6FB0", "BFE9F2", "5B4FD0", "4450B8", "A8F4EC" },
	-- Parks (Config/ParkThemes)
	dino = { "E6CB96", "B98E5E", "F2B33D", "22A79A", "25A9BC", "B5F2EA" },
	dragon = { "CFC0B4", "7E5A54", "F4BE48", "B8382A", "D0561C", "FFE0A0" },
	ocean = { "F4D3A6", "C98F78", "FFC531", "E8657A", "1F9CC0", "C6FFF4" },
}

export type Gate = {
	model: Model,
	--- leuchtende Fläche (Licht hängt daran), Mitte der Öffnung
	surface: BasePart,
	--- Strudel: Teil und Model (Drehpunkt = Mitte), dreht um die eigene Z-Achse
	swirl: BasePart,
	spin: Model,
	color: Color3,
	glow: Color3,
}

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

--- Ersatz ohne Modell (sollte nie nötig sein): Pfosten, Sturz, Fläche.
local function simple(): Model
	local m = Instance.new("Model")
	local white = Color3.new(1, 1, 1)
	block(m, "Dunkel", V3(18.4, 0.5, 7), CF(0, 0.25, 0), white)
	block(m, "Stein", V3(3.4, 12.6, 3.4), CF(-6.4, 6.8, 0), white)
	block(m, "Stein", V3(3.4, 12.6, 3.4), CF(6.4, 6.8, 0), white)
	block(m, "Gold", V3(17, 3, 4), CF(0, 14.4, 0), white)
	block(m, "Akzent", V3(4, 4, 4.8), CF(0, 14.6, 0), white)
	block(m, "Flaeche", V3(9.4, 12.4, 0.5), CF(0, 6.7, 0), white)
	block(m, "Strudel", V3(4, 4, 0.9), CF(0, ParkPortal.swirlY, 0), white)
	m.WorldPivot = CFrame.identity
	return m
end

--[[
	Stellt das Portal auf `cf` (Fuss, -Z = vorne). world = Schlüssel aus LOOK (unbekannt = Trias).
	Fest sind nur die Stufe und die beiden Pfosten (unsichtbare Blöcke), die Mitte ist frei zum Durchlaufen.
]]
function ParkPortal.place(parent: Instance, cf: CFrame, world: string, scale: number?): Gate
	local s = scale or 1
	local look = LOOK[world] or LOOK.Trias
	local source = ReplicatedStorage:FindFirstChild("ParkPortalModell")
	local model = if source and source:IsA("Model") then source:Clone() else simple()
	model.Name = "ParkPortalBau"
	if s ~= 1 then
		model:ScaleTo(s)
	end
	model:PivotTo(cf)
	local surface: BasePart, swirl: BasePart
	for _, p in model:GetChildren() do
		local i = table.find(PARTS, p.Name)
		if i and p:IsA("BasePart") then
			p.Color = Color3.fromHex(look[i])
			if p.Name == "Flaeche" then
				surface = p
				p.Transparency = 0.12
			elseif p.Name == "Strudel" then
				swirl = p
				p.Transparency = 0.15
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex(look[5])
	light.Range = 18
	light.Brightness = 0.5
	light.Shadows = false
	light.Parent = surface

	local spin = Instance.new("Model")
	spin.Name = "StrudelDreh"
	swirl.Parent = spin
	spin.WorldPivot = cf * CF(0, ParkPortal.swirlY * s, 0)
	spin.Parent = model

	for _, b in {
		{ V3(18.4, ParkPortal.step, 7), V3(0, ParkPortal.step / 2, 0) },
		{ V3(3.7, 15, 4), V3(-6.4, 7.5, 0) },
		{ V3(3.7, 15, 4), V3(6.4, 7.5, 0) },
	} do
		local p = block(model, "PortalKollision", b[1] * s, cf * CF(b[2] * s), Color3.fromHex(look[1]))
		p.Transparency = 1
		p.CanCollide = true
		p.CastShadow = false
	end
	model.Parent = parent
	return {
		model = model, surface = surface, swirl = swirl, spin = spin,
		color = Color3.fromHex(look[5]), glow = Color3.fromHex(look[6]),
	}
end

return ParkPortal
