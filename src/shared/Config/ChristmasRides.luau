--!strict
--[[
	ChristmasRides.luau – Werte der Reittiere aus dem Weihnachts-Shop (21.12.2026): Santa-Schlitten und Rentier-Raptor.
	NICHT in Config/init eingetragen, direkt laden. Kauf und Preis: Config/Christmas.shop (gleiche id).
	Server: ChristmasItemsService, Client: ChristmasRideController.

	NEUES GEFÄHRT: Eintrag in list (id = id in Config/Christmas.shop, Besitz = Attribut "Xmas_<id>"). Dazu ein Modul in
	Shared/Modules mit dem Namen aus `module` (fehlt es, gibt es das Gefährt noch nicht, kein Knopf):
	    ride(opts) -> Model        opts = { fine = eigener PC, phone = Handy, low = weit weg }. Boden = y 0, vorne = -Z,
	                               PrimaryPart "Root" verankert, alles daran gehängt (ChristmasModels.weld)
	    follow(model, dt, now, info) freiwillig, je Bild, nachdem das Modell steht (Gespann, Spur)
	    step(model, dt, now, info) freiwillig, je Bild. info = { speed, turn (rad/s), ground (Vector3), player, own }.
	                               Rückgabe: Höhe über dem Boden in Studs (schwebt) oder nil
	`world`: "dino" | "dragon" | nil (überall). Zwei Gefährte dürfen dieselbe Taste haben, wenn ihre Welten verschieden sind.
	Tempo, Anfahren, Drehen, Sitzhöhe: Felder wie unten. Prüfung beim Server gilt für alle gleich.
]]

local Machine = require(script.Parent:WaitForChild("TimeMachine") :: ModuleScript) :: any

local ChristmasRides = {}

--- Spieler-Attribut (Server): womit der Spieler gerade fährt ("Sleigh" | "Reindeer"), sonst nil.
ChristmasRides.attribute = "XmasRide"
--- Spieler-Attribut (Server): true = Dino-Spur ausgeschaltet.
ChristmasRides.trailOffAttribute = "XmasTrailOff"

ChristmasRides.list = {
	{
		id = "Sleigh", icon = "sleigh", label = "Sleigh",
		key = Enum.KeyCode.V, gamepad = Enum.KeyCode.DPadUp,
		--- Tempo in Studs/s (Laufen 16, Sprint 26), Anfahren (Studs/s je Sekunde), Drehen (höchstens Grad/s), ease = so
		--- schnell kommt er in die Kurve hinein und wieder heraus (klein = träge und weich)
		speed = 46, accel = 26, turn = 130, ease = 4,
		--- so viel höher sitzt der Reiter, und so weit liegt der Sitz hinter der Modellmitte
		raise = 0.1, seat = 0.35,
		--- Gespann (Wunsch des Nutzers): 4 Rentier-Raptoren in zwei Paaren. forward = so weit vor dem Schlitten (erstes Paar)
		--- oder vor dem Paar dahinter, side = Abstand zur Mitte. reach = so weit voraus bremst er vor Wänden.
		world = "dino",
		team = { { forward = 6.6, side = 1.75 }, { forward = 8.4, side = 1.4 } }, reach = 23,
	},
	{
		id = "Reindeer", icon = "reindeer", label = "Reindeer",
		key = Enum.KeyCode.G, gamepad = Enum.KeyCode.DPadRight,
		speed = 34, accel = 40, turn = 235, ease = 6,
		raise = 1.25, seat = -0.9,
	},
	{
		-- Drachen-Schlitten: Modell und Flug kommen aus Shared/Modules/DragonSleigh (andere Sitzung)
		id = "DragonSleigh", icon = "dragonSleigh", label = "Sleigh", module = "DragonSleigh",

		key = Enum.KeyCode.V, gamepad = Enum.KeyCode.DPadUp,
		speed = 50, accel = 26, turn = 125, ease = 3.5,
		raise = 0.1, seat = 0.35,
		world = "dragon", reach = 24,
		--- Flug (Shared/Modules/DragonFlight): high = Decke über dem Platz, low = so viel Luft bleibt immer unter den Kufen
		--- (über Boden, Tribüne, Eiern, Bäumen), start = Höhe beim Aufsteigen, climb = Studs/s mit den Tasten, auto = so
		--- schnell hebt er sich von selbst über Hindernisse. Rand der Inseln: Config/RideBounds.
		--- 22.12.2026 (Wunsch des Nutzers): In Fahrt nach oben schauen = steigen, nach unten = sinken und landen. sight =
		--- Neigung der Kamera in Grad { ab hier, ab hier voll }; dazwischen (normale Sicht rund -15) bleibt die Höhe.
		--- ground = höchstes Tempo am Boden, dort laufen die Drachen. curve = so viel davon bleibt in der engsten Kurve.
		fly = { low = 5, high = 80, start = 9, climb = 18, auto = 36, ground = 32, curve = 0.88, sight = { up = { -2, 14 }, down = { -30, -50 } } },
	},
}
ChristmasRides.byId = {} :: { [string]: any }
for _, ride in ChristmasRides.list do
	ChristmasRides.byId[ride.id] = ride
end

--- In welcher Welt ist der Spieler? "dino" oder "dragon" (Server-Attribut)
function ChristmasRides.worldOf(player: Player): string
	return if player:GetAttribute(Machine.attributes.world) ~= nil then "dragon" else "dino"
end

--- Ist das Gefährt fertig gebaut? Der Server verkauft es sonst nicht (MonetizationService/ShopPacks).
function ChristmasRides.ready(id: string): boolean
	local def = ChristmasRides.byId[id]
	return def ~= nil and def.soon ~= true
		and (def.module == nil or script.Parent.Parent.Modules:FindFirstChild(def.module) ~= nil)
end

--- Gibt es dieses Gefährt, und passt es zur Welt des Spielers? (Besitz prüft der Aufrufer)
function ChristmasRides.fits(player: Player, def: any): boolean
	-- XmasRideTest (setzt nur der Server, Admin-Panel): auch noch nicht freigegebene Gefährte fahren; verkauft wird nichts
	return (def.world == nil or def.world == ChristmasRides.worldOf(player))
		and (ChristmasRides.ready(def.id) or player:GetAttribute("XmasRideTest") == true)
end

--- Server-Prüfung
ChristmasRides.server = {
	checkSeconds = 0.25,
	--- erlaubt: Tempo x tolerance + slack Studs/s. So viele Messungen in Folge darüber = absteigen und Pause.
	tolerance = 1.35, slack = 8, strikes = 5, blockSeconds = 6,
	--- weiter als so viele Studs in einer Messung = Teleport (Reise, Park, Portal): absteigen
	teleportStuds = 60,
}

--- Anzeige
ChristmasRides.view = {
	--- ab hier das einfache Schlitten-Modell, ab hier gar keines
	lowDistance = 70, lowDistancePhone = 35, hideDistance = 260,
}

ChristmasRides.texts = {
	busy = "You can't ride right now.",
	wait = "Please wait a moment.",
	flySpace = "Not enough space to take off. Step into the open!",
	flyKeys = "Look up to fly higher, look down to land! (or Space / C)",
	flyKeysGamepad = "Look up to fly higher, look down to land! (or R2 / L2)",
	flyKeysTouch = "Look up to fly higher, look down to land!",
}

return ChristmasRides
