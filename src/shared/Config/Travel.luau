--!strict
--[[
	Config/Travel – Reise-Menü (21.12.2026, Wunsch des Nutzers): Ein kleines Schild neben dem Sockel öffnet ein Fenster mit
	allen Zeitaltern und Drachenwelten. Gewähltes baut sich auf dem Sockel auf: ein Zeitalter als Portal, eine Drachenwelt
	als Zeitmaschine. Vorher steht dort nichts, darum versperrt auch nichts mehr den Weg.

	Server: Services/TravelMenuService (Sperren, Reise). Client: Controllers/TimeMachineController (Tor bauen),
	MenuController/Windows/Travel (Fenster).
	id = "age:<Zeitalter>" oder "sky:<Zeitalter>" (Drachenwelt über diesem Zeitalter, Config/MapLook/SkyWorld sets).
	21.12.2026 (Wunsch des Nutzers): "sea:<Zeitalter>" = Zone der Unterwasserwelt (Config/MapLook/SeaWorld sets,
	Server: Services/SeaTravelService). Eine Zone ist offen, sobald die Drachenwelt des gleichen Zeitalters offen ist.
]]

local hex = Color3.fromHex

local Travel = {}

export type Place = {
	id: string,
	kind: string, -- "age" (Portal), "sky" (Zeitmaschine) oder "sea" (Kraken-Portal)
	age: string,
	name: string,
	top: Color3, -- Farben der Karte
	bottom: Color3,
	glow: Color3, -- Licht beim Aufbauen
}

Travel.places = {
	{ id = "age:Trias", kind = "age", age = "Trias", name = "Triassic", top = hex("#FFC867"), bottom = hex("#D9702B"), glow = hex("#FFB547") },
	{ id = "age:Jura", kind = "age", age = "Jura", name = "Jurassic", top = hex("#9BE868"), bottom = hex("#2C9150"), glow = hex("#7CFF6B") },
	{ id = "age:Kreide", kind = "age", age = "Kreide", name = "Cretaceous", top = hex("#FF9A7A"), bottom = hex("#C93B57"), glow = hex("#FF7A5C") },
	{ id = "age:Eiszeit", kind = "age", age = "Eiszeit", name = "Ice Age", top = hex("#A5EBFF"), bottom = hex("#3A8FE0"), glow = hex("#8FE6FF") },
	{ id = "sky:Trias", kind = "sky", age = "Trias", name = "Temple of the Dragons", top = hex("#5FE3D2"), bottom = hex("#137E86"), glow = hex("#2FE6D2") },
	{ id = "sky:Jura", kind = "sky", age = "Jura", name = "Crystal World", top = hex("#D99BFF"), bottom = hex("#7434D6"), glow = hex("#D873FF") },
	{ id = "sky:Kreide", kind = "sky", age = "Kreide", name = "Fire World", top = hex("#FF9B45"), bottom = hex("#CC2A1E"), glow = hex("#FF6A1A") },
	{ id = "sky:Eiszeit", kind = "sky", age = "Eiszeit", name = "Ice World", top = hex("#8FD8FF"), bottom = hex("#2660C4"), glow = hex("#66C4F8") },
	{ id = "sea:Trias", kind = "sea", age = "Trias", name = "Coral Reef", top = hex("#5FE0F0"), bottom = hex("#1684B8"), glow = hex("#8FFFF0") },
	{ id = "sea:Jura", kind = "sea", age = "Jura", name = "Sunken City", top = hex("#6FE0B4"), bottom = hex("#157A6A"), glow = hex("#A8FFD8") },
	{ id = "sea:Kreide", kind = "sea", age = "Kreide", name = "Volcano Trench", top = hex("#E0709A"), bottom = hex("#6A2A70"), glow = hex("#FF9A4A") },
	{ id = "sea:Eiszeit", kind = "sea", age = "Eiszeit", name = "Glowing Deep", top = hex("#7F9CFF"), bottom = hex("#2A2F9A"), glow = hex("#7FFFE8") },
} :: { Place }

-- 21.12.2026 (Wunsch des Nutzers): Unterwasserwelt nur in Studio (Config/SeaRelease). Im echten Spiel gibt es die Ziele nicht.
local seaHere: boolean = (require(script.Parent:WaitForChild("SeaRelease") :: ModuleScript) :: any).available()
if not seaHere then
	for i = #Travel.places, 1, -1 do
		if Travel.places[i].kind == "sea" then
			table.remove(Travel.places, i)
		end
	end
end

Travel.byId = {} :: { [string]: Place }
for _, place in Travel.places do
	Travel.byId[place.id] = place
end

--- Spieler-Attribut (Server setzt): gewähltes Ziel oder nil. Der Client baut danach das Tor.
Travel.attribute = "TravelTarget"
--- Spieler-Attribut (Server setzt): Zeitalter der Unterwasser-Zone, in der der Spieler ist, sonst nil.
Travel.seaAttribute = "UnterwasserAge"
--- Unterwasserwelt: Landepunkt (lokal, Blick zum Kraken-Portal), Höhe des Portal-Sockels, Grösse des Kraken-Portals auf
--- dem Sockel anderer Orte, Absturz-Tiefe, Umkreis der Zone, Prüf-Takt, Lage des Namens über dem Portal.
Travel.sea = {
	landing = { 0, 4, 34 }, platform = 3.85, gateScale = 0.731, fallBelow = 45, radius = 1400, checkEvery = 0.2,
	label = { 0, 31.5, 10 }, labels = "SeePortalSchilder",
}
--- Zone des Schilds (LobbyController, Pfeil des Tutorials).
Travel.zone = "Travel"
--- ReplicatedStorage: Portale als Vorlagen (je Ziel ein Model). Workspace: Schilder (Attribute Place, GateFrame).
Travel.templates = "ReiseTore"
Travel.signs = "ReiseSchilder"

--- Schild: Lage im Rahmen des Sockels (vorne = -Z), Drehung in Grad, Kreis davor (Studs). In Dino-Lobby und Drachenwelt
--- an der gleichen Stelle des Platzes, im Meer gegenüber.
Travel.sign = { x = 19.5, z = -21.5, turn = 32, ring = 6 }

--- Aufbauen beim Client (Sekunden). Der Server lässt erst nach `ready` hinein.
Travel.build = { seconds = 1.7, removeSeconds = 0.3, ready = 1.5 }
--- Hineinlaufen: halbe Breite, halbe Tiefe und Höhe um die Mitte des Tors (Studs), Takt des Servers (Sekunden).
Travel.enter = { x = 5.4, z = 5, height = 16, every = 0.1 }
--- So nah am Tor muss man stehen, um ein Ziel zu wählen (Studs).
Travel.maxDistance = 90
--- 22.12.2026 (Wunsch des Nutzers: der Christbaum steht immer da, ausser man wählt gerade ein Portal): Wer weiter weg ist
--- als maxDistance (Park, Arena), oder nach `seconds` nicht näher als `near` (Studs) am Tor steht, verliert die Wahl.
Travel.unused = { seconds = 45, near = 40 }

Travel.text = {
	title = "Travel",
	sign = "TRAVEL",
	signSub = if seaHere then "Eras & Worlds" else "Eras & Dragon Worlds",
	action = "Travel",
	eras = "Eras",
	worlds = "Dragon Worlds",
	seas = "Underwater Worlds",
	seaExit = "Back to the lobby",
	seaFallen = "Whoops! Back to the lobby bubble.",
	here = "You are here",
	go = "Travel",
	active = "Gate is open",
	beat = "Beat {boss}",
	beatWorld = "Beat the boss of the {world}",
	rebirths = "Reach {count} rebirths ({now}/{count})",
	busy = "Finish your battle or trade first.",
	far = "Go to the Travel sign first.",
	locked = "This place is still locked.",
	walkPortal = "Walk into the portal!",
	walkMachine = "Walk into the time machine!",
	welcome = "Welcome to {name}!", -- ohne "the": sonst mischt die Übersetzung ("Willkommen in the Triassic!")
}

function Travel.fill(text: string, values: { [string]: any }): string
	return (string.gsub(text, "{(%w+)}", function(key: string)
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

return Travel
