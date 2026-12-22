--!strict
--[[
	Config/TimeMachine.luau – Zeitmaschine im Zeitalter-Portal (17.12.2026, Wunsch des Nutzers).

	Ab `requiredRebirths` Rebirths wird das Zeitalter-Portal in der Mitte der Lobby (alle 4 Zeitalter) für diesen
	Spieler zur Zeitmaschine (Modell: Shared/TimeMachineModel, Client: Controllers/TimeMachineController).
	21.12.2026 (Wunsch des Nutzers): Die Zeitmaschine erscheint erst, wenn man am Reise-Schild eine Drachenwelt wählt
	(Config/Travel, Services/TravelMenuService). Die Absätze darunter beschreiben den Stand davor.
	Hineinlaufen bringt in die Drachenwelt (Insel über dem eigenen Zeitalter, Config/MapLook/SkyWorld sets), aber
	erst, wenn der letzte Boss (`bossAge`, Stufe `bossStep` in profile.ageProgress) im laufenden Durchgang besiegt ist.
	19.12.2026 (Wunsch des Nutzers): vorher bleibt das normale Portal stehen. Erst mit beidem (Rebirths und Boss) steht
	dort die Zeitmaschine (Modell aus Blender: Shared/TimeMachineMesh, Ersatz: Shared/TimeMachineModel). Vorher reist
	Hineinlaufen wie bisher ins nächste Zeitalter (wenn offen), sonst Hinweis, was noch fehlt. Nach dem Boss führt Hineinlaufen immer in die Drachenwelt (auch in Trias bis Kreide).

	Rückweg: in das Portal in der Mitte der Insel laufen. Wer von der Insel fällt, landet wieder auf der Insel.
	Wer stirbt, erscheint wie immer in der Lobby (RespawnLocation bleibt die Lobby).
	Server: Services/TimeMachineService (prüft alles selbst). Nur Zahlen, Texte und Tabellen.
]]

local TimeMachine = {}

--- Ab so vielen Rebirths steht die Zeitmaschine da (Spieler-Attribut Rebirths, RebirthService).
--- 21.12.2026 (Wunsch des Nutzers): 2 statt 3, damit Spieler die Drachenwelt früher sehen.
TimeMachine.requiredRebirths = 2

--- Letzter Boss: Zeitalter und Stufe in profile.ageProgress (4 = Boss besiegt), Trainer-ID für den Namen.
TimeMachine.bossAge = "Eiszeit"
TimeMachine.bossStep = 4
TimeMachine.bossId = "Eiszeit_Boss"

--- Landepunkt auf der Insel (lokal je Set: Mitte Lobby-Platz auf Bodenhöhe, +Z Süden), Blick nach Norden.
TimeMachine.landing = { 0, 4, 34 }

--- Absturz: so viele Studs unter dem Inselboden zurück auf die Insel. Prüf-Takt in Sekunden.
TimeMachine.fallBelow = 45
TimeMachine.checkEvery = 0.5

--- Client: Animation nur bis zu diesem Abstand (Studs), Bildrate der Animation.
TimeMachine.animateWithin = 260
TimeMachine.animateFps = 30

--- Spieler-Attribute (Server setzt, Client liest).
TimeMachine.attributes = {
	state = "TimeMachine", -- "hidden" (zu wenig Rebirths), "locked" (Boss fehlt), "open"
	world = "InDrachenwelt", -- Set-ID (z. B. "Tempel"), solange der Spieler in der Drachenwelt ist
	trip = "Zeitreise", -- Set-ID, solange die Kamerafahrt läuft (19.12.2026)
}

--- 19.12.2026 (Wunsch des Nutzers): Kamerafahrt beim Hineinlaufen (Client: TimeMachineController/Reise). Der Server
--- versetzt nach `jumpAfter` Sekunden und räumt nach `length` Sekunden auf. Fehlt der Ordner `models` in
--- ReplicatedStorage oder ein Modell darin, reist der Server sofort (alter heller Übergang).
--- Läuft je Spieler nur beim allerersten Mal (Flag `seenFlag` in profile.tutorial.flags, bleibt auch nach Rebirths)
--- und lässt sich nicht überspringen. Danach reist der Server immer sofort.
TimeMachine.trip = {
	seenFlag = "ZeitreiseGesehen",
	models = "ZeitreiseModelle",
	needs = { "ZeitTunnel", "ZeitUhr", "FlugDrache" },
	jumpAfter = 2.4,
	length = 12.6,
	maxWait = 3, -- so lange wartet der Client höchstens in Weiss auf den Server
	eras = { -- rückwärts durch die Zeit
		{ id = "Eiszeit", name = "Ice Age", years = 20000 },
		{ id = "Kreide", name = "Cretaceous", years = 66e6 },
		{ id = "Jura", name = "Jurassic", years = 150e6 },
		{ id = "Trias", name = "Triassic", years = 230e6 },
	},
	sets = { Tempel = "Temple of the Dragons", Kristall = "Crystal World", Feuer = "Fire World", Eis = "Ice World" },
	text = {
		start = "Time is running backwards!",
		years = "%s years ago",
		million = "%s million years ago",
		dragons = "Age of the Dragons",
		unknown = "before all time",
		world = "Dragon World",
	},
}

TimeMachine.text = {
	title = "Time Machine",
	--- 19.12.2026 (Wunsch des Nutzers): kurze Tafel rechts mit Pfeilen am Boden (PortalGuideController).
	guideStep = "New World",
	guideTitle = "Next world open!",
	guideBody = "Go to the Travel sign and pick a Dragon World.",
	guideLabel = "Travel",
	busy = "Finish your battle or trade first.",
	welcome = "Welcome to {world}!", -- ohne "the", siehe Config/Travel
	fallen = "Whoops! Back to the island.",
}

return TimeMachine
