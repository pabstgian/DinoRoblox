--!strict
--[[
	MapLook/SeaWorld – Bauplan der "Unterwasserwelt" (21.12.2026).

	Vier Zonen am Meeresgrund, je Zeitalter eine: Trias -> Riff (Korallenriff), Jura -> Stadt (Versunkene Stadt),
	Kreide -> Vulkan (Vulkangraben), Eiszeit -> Tiefsee (Leuchtende Tiefsee).

	Erbt alle Masse von MapLook/SkyWorld (Lobby-Umriss, Arena-Ring, Versatz der Arena), damit Lobby und Arena
	genau gleich gross sind wie in der Drachenwelt. Gebaut von ServerScriptService.Server.Services.SeaWorldBuilder,
	Licht und Bewegung: StarterPlayerScripts.Client.Controllers.SeaWorldController.

	NUR Optik: keine Teleports, keine Spawns, keine Prompts. Koordinaten lokal je Zone: Nullpunkt = Mitte Lobby-Platz
	auf Bodenhöhe, +X Osten, +Z Süden (Arena).
]]

local SkyWorld = require(script.Parent:WaitForChild("SkyWorld") :: ModuleScript) :: any

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local SeaWorld: any = table.clone(SkyWorld)

SeaWorld.folderName = "Unterwasserwelt"
SeaWorld.budget = 7000
SeaWorld.crowdMax = 170

--- Lage der Zonen in der Welt (weit weg von Karte, Park und Drachenwelt).
SeaWorld.sets = {
	{ id = "Riff", age = "Trias", height = 0, origin = { -7000, 0, 0 } },
	{ id = "Stadt", age = "Jura", height = 0, origin = { -7000, 0, -4000 } },
	{ id = "Vulkan", age = "Kreide", height = 0, origin = { -7000, 0, -8000 } },
	{ id = "Tiefsee", age = "Eiszeit", height = 0, origin = { -7000, 0, -12000 } },
}

--- Meeresgrund, Wasserspiegel und Luftblase über der Lobby (lokal).
SeaWorld.seabed = -62
SeaWorld.surface = 330
SeaWorld.bubble = { center = { 0, -6, -70 }, size = { 336, 236, 292 } }

--- Inseln in kleinen Luftblasen. detail = Bau-Funktion (SeaWorldBuilder/Umgebung).
SeaWorld.satellites = {
	{ x = -310, z = -120, dy = 38, r = 42, detail = "wrack" },
	{ x = -345, z = 185, dy = 18, r = 46, detail = "perle" },
	{ x = 325, z = -115, dy = 52, r = 42, detail = "tempel" },
	{ x = 350, z = 215, dy = 26, r = 46, detail = "garten" },
}

local base = {
	lipMat = "SmoothPlastic", matSand = "SmoothPlastic", matConcrete = "SmoothPlastic", matWood = "SmoothPlastic", matRock = "SmoothPlastic",
	satellites = {},
}
local function theme(t: { [string]: any }): any
	local out: any = table.clone(base)
	for k, v in t do
		out[k] = v
	end
	return out
end

--[[
	Farben je Zone. Schlüssel wie SkyWorld.themes (Mauern, Tribünen, Masten und Tafel lesen sie), dazu:
	  coral   Farben der Korallen und Pflanzen     canopy  Streifen der Muschel-Dächer (zwei Farben)
	  shell   Muscheln unter den Eiern             mosaik  drei Farben der Boden-Mosaike
	  dome    Luftblase                            tint    Farbe der Seeberge und Felsen
	  plants  Modelle der Pflanzen (Namen in ServerStorage.MapModels.See), je {Name, Gewicht, Grösse von, bis}
	  boss    Statue in der Arena                  shellTint  Tönung von Riesen-Muschel und Seepferden
]]
SeaWorld.themes = {
	Riff = theme({
		plaza = hex("#F7DFB4"), plazaAlt = hex("#1FB5C9"), stone = hex("#F4D3A6"), concrete = hex("#F29A86"), rock = hex("#B9766F"),
		sand = hex("#F3DFAE"), sandAlt = hex("#E6C88C"), dirt = hex("#D9A878"), lip = hex("#F6E2B0"), wood = hex("#E0A878"), trunk = hex("#B8785A"),
		metal = hex("#3F8C9C"), water = hex("#37C6DC"), gold = hex("#FFC531"), accent = hex("#FFC531"), glow = hex("#8FFFF0"),
		foliage = hex("#2FBF8A"), foliage2 = hex("#7FE0A0"), flame = hex("#8FFFF0"), flameCore = hex("#FFFFFF"), statue = hex("#FFC531"),
		portal = hex("#1FB5E0"), portalGlow = hex("#8FFFF0"), banner = hex("#FF5F8F"), trim = hex("#FFF3DC"), joint = hex("#D9777C"),
		crystal = hex("#4FE6F0"), crystal2 = hex("#FF7FC0"), park = hex("#2BFFB0"), glass = hex("#C8F8FF"), lamp = hex("#6FF0E4"), lava = hex("#4FE6F0"), ice = hex("#A8F0FF"),
		coral = { hex("#FF5F8F"), hex("#FF9A3D"), hex("#FFD84A"), hex("#B46CFF"), hex("#FF7FC0"), hex("#48E0B8"), hex("#FF6A5A") },
		canopy = { hex("#FF7F8F"), hex("#FFF3DC") }, shell = { hex("#FF9FB8"), hex("#FFC59A"), hex("#C9A0FF"), hex("#8FE6E0") },
		mosaik = { hex("#1FB5C9"), hex("#0F8FB0"), hex("#FF8F7F") }, dome = hex("#D6FBFF"), tint = hex("#C98F86"), boss = "Shonisaurus_statue", shellTint = hex("#FFFFFF"),
		plants = {
			{ "KoralleAst1", 5, 1.1, 2.2 }, { "KoralleAst2", 5, 1.1, 2.2 }, { "KoralleFaecher1", 4, 0.8, 1.6 }, { "KoralleFaecher2", 3, 0.8, 1.5 },
			{ "KoralleRohr1", 3, 1, 1.9 }, { "KoralleRohr2", 3, 1, 1.8 }, { "KoralleTisch1", 3, 0.8, 1.7 }, { "KoralleHirn1", 3, 0.8, 1.7 }, { "Anemone1", 3, 0.9, 1.6 }, { "Tang2", 1, 0.7, 1.1 },
		},
	}),
	Stadt = theme({
		plaza = hex("#CFE3D4"), plazaAlt = hex("#2F9C84"), stone = hex("#BFD6C8"), concrete = hex("#7FB3A2"), rock = hex("#5C7F78"),
		sand = hex("#D8D9AE"), sandAlt = hex("#B7C18E"), dirt = hex("#7E8F6A"), lip = hex("#DCE0B4"), wood = hex("#8A6A45"), trunk = hex("#5E4A34"),
		metal = hex("#4F7A72"), water = hex("#2FB59A"), gold = hex("#F2B62E"), accent = hex("#F2B62E"), glow = hex("#A8FFD8"),
		foliage = hex("#2F8F55"), foliage2 = hex("#7CC24E"), flame = hex("#A8FFD8"), flameCore = hex("#FFFFFF"), statue = hex("#F2B62E"),
		portal = hex("#1F9C8A"), portalGlow = hex("#A8FFD8"), banner = hex("#157A6A"), trim = hex("#F2B62E"), joint = hex("#5A8A7C"),
		crystal = hex("#5FE8C0"), crystal2 = hex("#F2B62E"), park = hex("#2BFFB0"), glass = hex("#D0FFEE"), lamp = hex("#8FF5C0"), lava = hex("#5FE8C0"), ice = hex("#A8F0E0"),
		coral = { hex("#3FA85A"), hex("#7CC24E"), hex("#B5CC4A"), hex("#2F8F7A"), hex("#E0A85A"), hex("#5FBF8A") },
		canopy = { hex("#1F8F7C"), hex("#F4E7B8") }, shell = { hex("#F4E0B0"), hex("#9FD8C0"), hex("#E8B86A"), hex("#CFE8E0") },
		mosaik = { hex("#2F9C84"), hex("#1B6F66"), hex("#E8B23C") }, dome = hex("#D8FFF0"), tint = hex("#6F9288"), boss = "Liopleurodon_statue", shellTint = hex("#C8F0B8"),
		plants = {
			{ "Tang1", 9, 0.9, 1.9 }, { "Tang2", 8, 0.9, 1.9 }, { "KoralleFaecher1", 2, 0.8, 1.4 }, { "KoralleHirn1", 2, 0.8, 1.6 }, { "Anemone1", 2, 0.9, 1.5 }, { "KoralleRohr2", 1, 1, 1.7 },
		},
	}),
	Vulkan = theme({
		plaza = hex("#8D7B90"), plazaAlt = hex("#FF7A2A"), stone = hex("#6B5668"), concrete = hex("#5E4A60"), rock = hex("#4D4157"),
		sand = hex("#75667C"), sandAlt = hex("#594C64"), dirt = hex("#3F3448"), lip = hex("#7C6C84"), wood = hex("#7A4A38"), trunk = hex("#4A3030"),
		metal = hex("#4A3E54"), water = hex("#7A4FC0"), gold = hex("#FFB627"), accent = hex("#FFB627"), glow = hex("#FF9A4A"),
		foliage = hex("#B0405A"), foliage2 = hex("#FF6A5A"), flame = hex("#FF8A3D"), flameCore = hex("#FFE08A"), statue = hex("#FFB627"),
		portal = hex("#B03A8A"), portalGlow = hex("#FF9A4A"), banner = hex("#D8402E"), trim = hex("#FFB627"), joint = hex("#352A3C"),
		crystal = hex("#FF7A2A"), crystal2 = hex("#D05CFF"), park = hex("#2BFFB0"), glass = hex("#FFDCC8"), lamp = hex("#FFC07A"), lava = hex("#FF6A1A"), ice = hex("#D0B0E8"),
		coral = { hex("#FF5A4A"), hex("#FF8A3D"), hex("#C04A8A"), hex("#8A4FC0"), hex("#FFB64A") },
		canopy = { hex("#C8382A"), hex("#3A3044") }, shell = { hex("#FF8A5A"), hex("#B86AC0"), hex("#FFB64A"), hex("#8A78A8") },
		mosaik = { hex("#4A3A58"), hex("#2E2438"), hex("#FF7A2A") }, dome = hex("#FFE4D8"), tint = hex("#5E4E68"), boss = "Mosasaurus_statue", shellTint = hex("#FFC090"),
		plants = {
			{ "Roehrenwurm1", 8, 0.9, 1.8 }, { "Schlot1", 4, 0.7, 1.4 }, { "Schlot2", 4, 0.7, 1.4 }, { "KoralleAst1", 2, 1, 1.8 }, { "KoralleFaecher2", 3, 0.8, 1.4 }, { "Anemone1", 2, 0.9, 1.5 },
		},
	}),
	Tiefsee = theme({
		plaza = hex("#8FB4DC"), plazaAlt = hex("#5B4FD0"), stone = hex("#7FA3D0"), concrete = hex("#4F6FB0"), rock = hex("#34508C"),
		sand = hex("#6E92C8"), sandAlt = hex("#5478B4"), dirt = hex("#2E4680"), lip = hex("#7FA6DC"), wood = hex("#4A5A8A"), trunk = hex("#33406A"),
		metal = hex("#33508A"), water = hex("#3F7FE0"), gold = hex("#7FF0FF"), accent = hex("#7FF0FF"), glow = hex("#7FFFE8"),
		foliage = hex("#4FE0D0"), foliage2 = hex("#B48CFF"), flame = hex("#7FF0FF"), flameCore = hex("#FFFFFF"), statue = hex("#D8F4FF"),
		portal = hex("#5B4FD0"), portalGlow = hex("#7FFFE8"), banner = hex("#6A4FE0"), trim = hex("#BFF6FF"), joint = hex("#24407A"),
		crystal = hex("#7FF0FF"), crystal2 = hex("#C08CFF"), park = hex("#2BFFB0"), glass = hex("#CFE8FF"), lamp = hex("#6FE8FF"), lava = hex("#7FFFE8"), ice = hex("#A8DCF4"),
		coral = { hex("#4FE0D0"), hex("#7F8CFF"), hex("#C08CFF"), hex("#5FB8FF"), hex("#FF8CE0") },
		canopy = { hex("#5B4FD0"), hex("#CFF4FF") }, shell = { hex("#8FE8FF"), hex("#B8A0FF"), hex("#7FB0FF"), hex("#E0F8FF") },
		mosaik = { hex("#4A5FD0"), hex("#2E3A9A"), hex("#7FF0FF") }, dome = hex("#D8ECFF"), tint = hex("#4A68A8"), boss = "Megalodon_statue", shellTint = hex("#A8B4FF"),
		plants = {
			{ "Leuchtpflanze1", 7, 0.8, 1.6 }, { "Leuchtpflanze2", 7, 0.8, 1.6 }, { "Eisnadel1", 5, 0.7, 1.6 }, { "Eisnadel2", 5, 0.7, 1.6 }, { "Anemone1", 2, 0.9, 1.5 }, { "KoralleFaecher1", 2, 0.8, 1.3 },
		},
	}),
}

--- Farben der Stationen (gleicher Aufbau wie STATION_LOOK in SkyWorldBuilder).
local function station(t: any, stone: string, light: string, dark: string, paint: string, paint2: string): any
	return {
		theme = {
			stone = t.stone, portal = t.portal, portalGlow = t.portalGlow, accent = t.gold, wood = t.wood, foliage = t.foliage,
			matStone = stone, matRock = stone, matWood = "Wood",
		},
		ribs = t.stone:Lerp(Color3.new(1, 1, 1), 0.25), band = t.gold, deep = t.portal:Lerp(Color3.new(), 0.6), arm = t.portalGlow,
		frame = t.metal, board = t.crystal,
		fuser = {
			dark = hex(dark), light = hex(light), paint = hex(paint), paint2 = hex(paint2), fluid = t.crystal, fluid2 = t.crystal2,
			trim = t.gold, energy = t.portalGlow, base = t.metal, panel = t.metal:Lerp(Color3.new(), 0.25), stripe = t.gold,
		},
	}
end
SeaWorld.stationLook = {
	Riff = station(SeaWorld.themes.Riff, "Sandstone", "#FFF3DC", "#1F4F5E", "#1F9CB5", "#FF7F6A"),
	Stadt = station(SeaWorld.themes.Stadt, "Marble", "#F2EFD8", "#1F4640", "#1F8272", "#C08A2A"),
	Vulkan = station(SeaWorld.themes.Vulkan, "Basalt", "#D8C4CC", "#2A2030", "#A8321E", "#7A3A8A"),
	Tiefsee = station(SeaWorld.themes.Tiefsee, "Marble", "#E4F4FF", "#1E2C5E", "#4A5FD0", "#7A58C8"),
}

--- Licht je Zone (nur Client, solange die Kamera in `zone` ist).
local function sky(clock: number, bright: number, exposure: number, amb: string, out: string, fog: string, decay: string, density: number, haze: number, tint: string, sat: number, water: string, rays: number): any
	return {
		lighting = { clockTime = clock, latitude = 20, brightness = bright, exposure = exposure, ambient = hex(amb), outdoorAmbient = hex(out), colorShiftTop = hex("#000000") },
		atmosphere = { density = density, offset = 0, color = hex(fog), decay = hex(decay), glare = 0, haze = haze },
		color = { brightness = 0, contrast = 0.07, saturation = sat, tint = hex(tint) },
		bloom = { intensity = 0.2, size = 20, threshold = 2 },
		water = hex(water), rays = rays,
	}
end
SeaWorld.sky = {
	enabled = true,
	zone = { xMin = -1500, xMax = 1500, yMin = -200, yMax = 1200, zMin = -1500, zMax = 1700 },
	checkInterval = 0.25,
	transitionSeconds = 2,
	center = { 0, 80 },
	themes = {
		Riff = sky(13.2, 2.3, -0.32, "#8E9EA4", "#AEBEC2", "#5FD0E6", "#2A9CC8", 0.3, 1.6, "#F2FDFF", 0.12, "#8FF0FF", 0.9),
		Stadt = sky(13.6, 2.1, -0.3, "#829A8E", "#A2B8AA", "#58C0A6", "#1F8A80", 0.33, 1.8, "#F0FFF6", 0.1, "#A8FFE0", 0.85),
		Vulkan = sky(14, 1.9, -0.15, "#7E6480", "#9C7C98", "#8A4A86", "#5A2A5E", 0.34, 1.9, "#FFF2EE", 0.12, "#D89AE0", 0.95),
		Tiefsee = sky(14, 1.7, -0.2, "#6078AC", "#7890C8", "#2F52B0", "#1A2F80", 0.33, 1.8, "#EEF4FF", 0.12, "#7FB0FF", 0.95),
	},
}

--[[
	Taucheranzug der Spieler (SeaSuitService, Server): an, solange die Figur in `sky.zone` einer Zone steht
	oder das Player-Attribut "SeaSuit" true ist (für andere Unterwasser-Orte). accents = Farbe je Zone.
]]
SeaWorld.suit = {
	enabled = true,
	checkInterval = 0.5,
	body = hex("#1E2A4A"), -- Neopren
	rubber = hex("#15171F"), -- Gummi: Gurte, Schläuche, Handschuhe
	vest = hex("#2F3B5E"),
	metal = hex("#C9D4DE"),
	glass = hex("#7FE3FF"),
	accent = hex("#FFC531"),
	accents = { Riff = hex("#FFC531"), Stadt = hex("#35D6A0"), Vulkan = hex("#FF7A2A"), Tiefsee = hex("#5CE6FF") },
}

return SeaWorld
