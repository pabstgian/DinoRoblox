--!strict
--[[
	21.12.2026 (Wunsch des Nutzers): keine Sperrzonen mehr. Der Drachen-Schlitten darf überall über die Insel, auch über
	Portal und Eier-Tribüne; er hebt sich von selbst über alles, was im Weg steht (Modules/DragonFlight).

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
	--- Eier-Tribüne (nur für den Boden-Schlitten in der Dino-Lobby: dort darf er hoch): Kreissektor um centerZ, Richtung -Z
	tribune = { centerZ = 28, radius = 99, angle = 42 },
	--- 22.12.2026 (Wunsch des Nutzers): Grenze genau an der Eier-Tribüne, niemand kommt dahinter oder daneben hinaus.
	--- back = Abstand vom Mittelpunkt (0, centerZ) bis zur Grenze vor der Rückwand (Wand bei 209, davor passen die Drachen),
	--- side = Winkel der Seitenwände, flank = so weit darüber hinaus, plaza = Hinterkante des Platzes neben der Tribüne
	behind = { back = 199, segments = 4, side = 38, flank = 2, plaza = -53 },

	--- Weiches Bremsen: ab hier wird er zur Grenze hin langsamer; hinter der Grenze schiebt es ihn sanft zurück
	brake = 18, pushPerStud = 2.5, pushMax = 14,

	--- Server: erst darüber hinaus wird zurückgeholt
	server = {
		tolerance = 8.5, top = 92, bottom = -8, -- top: etwas über der Decke (fly.high in Config/ChristmasRides)
		--- so viele Messungen in Folge, Dauer des Zurückholens, danach so oft in so vielen Sekunden = absteigen
		checks = 2, seconds = 0.6, pulls = 3, window = 12,
		--- Aufsteigen nur, wenn man höchstens so weit hinter dem Rand steht
		mountInside = 8,
		--- Boden-Schlitten: höher als das über dem Platz = auf einem Dach (Tribüne ausgenommen)
		roof = 9,
	},

	--- Schleier: ab diesem Abstand sichtbar
	veil = { distance = 26, length = 46, height = 26, ribbons = 16, ribbonsPhone = 8, snow = 26, snowPhone = 9 },
}

return RideBounds
