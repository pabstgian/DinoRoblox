--!strict
--[[
	RideBounds.luau – Grenzen für fliegende und fahrende Weihnachts-Gefährte (21.12.2026). Direkt laden (nicht in Config/init).
	Rechnen: Shared/Modules/RideBounds. Sichtbarer Schleier: Shared/Modules/RideVeil.

	Alle Masse in Studs, lokal zur Lobby: Mitte des Platzes = 0/0/0, Boden y = 0, Süden (Arena) = +Z. Alle vier Drachen-Inseln
	und alle vier Dino-Lobbys haben denselben Grundriss.
]]

local RideBounds = {
	--- Nullpunkte: Dino-Lobby i liegt bei z = step * (i - 1), die Drachen-Insel genau darüber
	count = 4, step = -4000, dragonY = 650,
	--- So weit um den Nullpunkt gilt eine Lobby
	reach = 330, below = -80, above = 260,

	--- Abstand zum Insel-Rand (Umriss: Config/MapLook/SkyWorld.lobbyHull)
	rim = 9,
	--- Süden: nicht über Sitzbänke, Kampf-Pult, Glaswand und Arena
	south = 45,
	--- Eier-Tribüne: Kreissektor um centerZ, Richtung Norden (-Z)
	tribune = { centerZ = 28, radius = 99, angle = 42 },
	--- Sperrzonen { xMin, xMax, zMin, zMax } (Abstand schon drin)
	boxes = {
		{ name = "Portal", -32, 32, -29, 29 },
		{ name = "Park", -123, -89, -18, 16 },
		{ name = "Lab", 58, 116, -31, 31 },
		{ name = "Leaderboards", -88, -49, 5, 60 },
	},

	--- Zusätzlich je Drachen-Insel (Tempel, Kristall, Feuer, Eis): Statuen, Bäume und grosse Kristalle, die in die Flughöhe
	--- ragen. Am 21.12.2026 aus dem Place ausgemessen; steht dort etwas Neues, hier eine Zeile ergänzen.
	islands = {
		{
			{ name = "Tree", -128, -116, -80, -73 },
			{ name = "Tree", -123, -115, -25, -18 },
			{ name = "Tree", -122, -106, -104, -90 },
			{ name = "Tree", -116, -101, -57, -43 },
			{ name = "Tree", -109, -97, 15, 27 },
			{ name = "Tree", -100, -93, -26, -21 },
			{ name = "Statue", -82, -49, -56, -32 },
			{ name = "Statue", 49, 71, -56, -32 },
			{ name = "Tree", 69, 77, 32, 41 },
			{ name = "Tree", 74, 83, -57, -46 },
			{ name = "Tree", 98, 112, -58, -45 },
			{ name = "Tree", 120, 134, -107, -92 },
		},
		{
			{ name = "Tree", -124, -117, -76, -66 },
			{ name = "Crystal", -124, -107, -110, -87 },
			{ name = "Crystal", -121, -72, 12, 50 },
			{ name = "Crystal", -109, -91, -55, -34 },
			{ name = "Statue", 70, 101, 22, 49 },
			{ name = "Crystal", 101, 130, -73, -43 },
			{ name = "Crystal", 113, 127, -115, -98 },
			{ name = "Tree", 114, 126, -93, -81 },
		},
		{
			{ name = "Crystal", -125, -107, -111, -88 },
			{ name = "Tree", -124, -112, -42, -36 },
			{ name = "Tree", -118, -106, -79, -66 },
			{ name = "Crystal", -109, -88, -56, -36 },
			{ name = "Statue", -103, -72, 23, 50 },
			{ name = "Statue", 70, 101, 22, 49 },
			{ name = "Tree", 90, 105, -46, -37 },
			{ name = "Crystal", 96, 112, -67, -51 },
			{ name = "Tree", 106, 115, -80, -73 },
			{ name = "Crystal", 111, 129, -123, -94 },
		},
		{
			{ name = "Tree", -124, -98, -85, -52 },
			{ name = "Tree", -120, -112, -101, -93 },
			{ name = "Tree", -104, -95, -49, -40 },
			{ name = "Tree", 102, 111, -58, -49 },
			{ name = "Tree", 117, 131, -109, -94 },
			{ name = "Tree", 121, 129, -69, -59 },
			{ name = "Tree", 123, 131, -90, -82 },
		},
	},

	--- Weihnachts-Hütte (Modules/ChristmasLobby.standAt.sky): nur solange das Event läuft
	eventBox = { name = "Hut", -73, -43, -17, 13 },

	--- Weiches Bremsen: ab hier wird er zur Grenze hin langsamer; hinter der Grenze schiebt es ihn sanft zurück
	brake = 18, pushPerStud = 2.5, pushMax = 14,

	--- Server: erst darüber hinaus wird zurückgeholt
	server = {
		tolerance = 7, top = 27, bottom = -8,
		--- so viele Messungen in Folge, Dauer des Zurückholens, danach so oft in so vielen Sekunden = absteigen
		checks = 2, seconds = 0.6, pulls = 3, window = 12,
		--- Aufsteigen nur, wenn man höchstens so tief in einer Sperrzone steht
		mountInside = 5,
		--- Boden-Schlitten: höher als das über dem Platz = auf einem Dach (Tribüne ausgenommen)
		roof = 9,
	},

	--- Schleier: ab diesem Abstand sichtbar
	veil = { distance = 26, length = 46, height = 26, ribbons = 16, ribbonsPhone = 8, snow = 26, snowPhone = 9 },
}

return RideBounds
