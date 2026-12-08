--!strict
--[[
	Worlds.luau – Welten-Aufstieg (Designer-Entscheid 07.12.2026): Reihenfolge der Portale und Glück-Schwellen.

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Worlds = require(game:GetService("ReplicatedStorage").Shared.Config.Worlds)

	Regeln:
	- Die Portale öffnen sich NACHEINANDER in `Worlds.order` (Trias, Jura, Kreide, Eiszeit). Ein neuer Spieler
	  startet in `startWorld` (Trias). Gesperrte Portale sind in der Lobby sichtbar gesperrt ("Ab X Glück").
	- Freigeschaltet wird über das WELTEN-GLÜCK: das dauerhafte Glück aus Basis, Siegen und Begleitern, mit
	  Rebirth-Faktor (Luck.compute -> `permanent`). Serie, Gamepass "2× Glück", Glückstrank, Zeit-Boosts und
	  Event-Faktoren zählen NICHT (countTemporaryBoosts = false): eine Welt soll nicht durch einen 15-Minuten-Boost
	  oder einen Kauf aufgehen, und die Schwellen bleiben für alle Spieler gleich lesbar.
	- Eine offene Welt bleibt offen, bis zum nächsten Rebirth (dann wieder nur startWorld, siehe Config/Rebirth.luau).
	- Der SERVER entscheidet (RebirthService schaltet frei, DrawService lässt nur offene Portale zu). Der Client
	  zeigt nur an (Spieler-Attribute WorldsUnlocked und WorldLuck, Remotes in docs/systeme/Rebirth.md).
	- Bestehende Spielstände (vor 07.12.2026, alle Portale offen): beim Laden öffnet RebirthService sofort alle
	  Welten, deren Schwelle das Welten-Glück schon erreicht. Die übrigen sind danach gesperrt.

	Werte und Begründung (Simulation, Spieler mit 30 Min./Tag): docs/balancing.md Abschnitt 16.
	Ziel im ersten Durchgang: Jura nach ca. der 1. Sitzung, Kreide nach 2–3 Tagen, Eiszeit nach 5–7 Tagen.
]]

local Luck = require(script.Parent.Luck)

local Worlds = {}

--- false = Welten-Sperre aus (alle Portale offen wie vor dem 07.12.2026). Rebirth braucht dann nur Deckel und Preis.
Worlds.enabled = true

--- Reihenfolge, in der sich die Portale öffnen (IDs aus Config/Portals.luau).
Worlds.order = { "Trias", "Jura", "Kreide", "Eiszeit" }

--- Startwelt eines neuen Spielers und nach jedem Rebirth. Immer offen.
Worlds.startWorld = "Trias"

--- Welten-Glück, ab dem sich ein Portal öffnet (aufsteigend). OFFEN, Standard aus der Simulation
--- (docs/balancing.md 16). Kurz-Spieler (30 Min./Tag), 1. Durchgang: Jura nach ca. 16 Min. (1. Sitzung),
--- Kreide an Tag 3, Eiszeit an Tag 6 (Ziel: 1. Sitzung / Tag 2–3 / Tag 5–7). Jeder Sieg gibt 50 × Rebirth-Faktor,
--- dazu das Begleiter-Glück; darum öffnen sich die Welten in späteren Durchgängen schneller.
Worlds.thresholds = {
	Trias = 0,
	Jura = 150,
	Kreide = 550,
	Eiszeit = 1100,
} :: { [string]: number }

--- true = auch Serie, Gamepass, Trank, Zeit-Boost und Events zählen für die Freischaltung (Gesamtglück).
--- Standard false (siehe oben).
Worlds.countTemporaryBoosts = false

--- So oft (Sekunden) prüft der Server zusätzlich zu den Ereignissen (Sieg, Begleiter, Laden), ob eine Welt aufgeht.
Worlds.checkIntervalSeconds = 10

--- Texte für Spieler. {portal} = Anzeigename ("Jura-Portal"), {luck} = Schwelle, {have} = aktuelles Welten-Glück.
Worlds.texts = {
	--- Kurzschild über einem gesperrten Portal und im Portal-Fenster.
	lockedShort = "Ab {luck} Glück",
	--- Ausführlich (Portal-Fenster, Tooltip).
	lockedLong = "Gesperrt. Das {portal} öffnet sich ab {luck} Glück. Du hast {have}.",
	--- Meldung, wenn jemand ein gesperrtes Portal benutzen will (Server-Antwort).
	lockedNotice = "Das {portal} ist noch gesperrt. Es öffnet sich ab {luck} Glück.",
	--- Meldung und Effekt, wenn eine Welt aufgeht.
	unlockedTitle = "Neue Welt offen!",
	unlockedBody = "Das {portal} ist offen. Ab jetzt kannst du dort ziehen.",
	--- Bestehender Spielstand: beim ersten Laden mit Welten-Sperre.
	migratedBody = "Neu: Welten öffnen sich über dein Glück. Offen für dich: {list}.",
	--- Name des Werts in der Anzeige.
	luckName = "Welten-Glück",
	luckHint = "Zählt dein dauerhaftes Glück: Basis, Siege und Begleiter (mit Rebirth-Faktor). Serie, 2× Glück, Trank und Boosts zählen nicht.",
	--- Alle Welten offen.
	allOpen = "Alle Welten sind offen.",
	--- Nächste Welt: "Nächste Welt: Kreide-Portal ab 550 Glück".
	nextWorld = "Nächste Welt: {portal} ab {luck} Glück",
}

---------------------------------------------------------------------------
-- Hilfen (Client und Server gleich)
---------------------------------------------------------------------------

local indexById: { [string]: number } = {}
for index, id in Worlds.order do
	indexById[id] = index
end

--- Position in der Reihenfolge (1 = Startwelt) oder nil.
function Worlds.indexOf(portalId: string): number?
	return indexById[portalId]
end

function Worlds.isValid(portalId: any): boolean
	return type(portalId) == "string" and indexById[portalId] ~= nil
end

--- Schwelle (Welten-Glück) eines Portals; unbekannte Portale: math.huge (nie offen).
function Worlds.getThreshold(portalId: string): number
	if portalId == Worlds.startWorld then
		return 0
	end
	local value = Worlds.thresholds[portalId]
	if type(value) ~= "number" or value ~= value then
		return math.huge
	end
	return math.max(value, 0)
end

--- Bereinigte Liste offener Welten: nur gültige IDs, ohne Doppelte, in fester Reihenfolge, Startwelt immer dabei.
function Worlds.normalize(list: any): { string }
	local set: { [string]: boolean } = { [Worlds.startWorld] = true }
	if type(list) == "table" then
		for _, id in list do
			if Worlds.isValid(id) then
				set[id] = true
			end
		end
	end
	local result: { string } = {}
	for _, id in Worlds.order do
		if set[id] then
			table.insert(result, id)
		end
	end
	return result
end

--- Welten, die das Welten-Glück `luck` erreicht. Nacheinander: hört bei der ersten nicht erreichten Schwelle auf.
function Worlds.reachedBy(luck: number): { string }
	local value = Luck.finite(luck, 0)
	local result: { string } = {}
	for _, id in Worlds.order do
		if value >= Worlds.getThreshold(id) then
			table.insert(result, id)
		else
			break
		end
	end
	if #result == 0 then
		table.insert(result, Worlds.startWorld)
	end
	return result
end

--- true, wenn `portalId` in der Liste offener Welten steht (oder die Sperre aus ist).
--- Portale AUSSERHALB von Worlds.order (z. B. ein späteres Event-Portal) sind nicht Teil des Aufstiegs und
--- gelten als offen; ob es das Portal gibt, prüft der Aufrufer (DrawService: Pool vorhanden).
function Worlds.isUnlocked(unlocked: { string }?, portalId: string): boolean
	if not Worlds.enabled then
		return true
	end
	if type(portalId) ~= "string" then
		return false
	end
	if portalId == Worlds.startWorld or indexById[portalId] == nil then
		return true
	end
	if type(unlocked) ~= "table" then
		return false
	end
	return table.find(unlocked, portalId) ~= nil
end

--- Offene Welten aus einem Profil (profile.worlds.unlocked), bereinigt. Ohne Feld: nur die Startwelt.
function Worlds.unlockedInProfile(profile: any): { string }
	if not Worlds.enabled then
		return table.clone(Worlds.order)
	end
	local worlds = if type(profile) == "table" then profile.worlds else nil
	local list = if type(worlds) == "table" then worlds.unlocked else nil
	return Worlds.normalize(list)
end

--- true, wenn das Portal für dieses Profil offen ist.
function Worlds.isUnlockedInProfile(profile: any, portalId: string): boolean
	return Worlds.isUnlocked(Worlds.unlockedInProfile(profile), portalId)
end

--- Erste gesperrte Welt in der Reihenfolge (nil = alle offen).
function Worlds.nextLocked(unlocked: { string }?): string?
	if not Worlds.enabled then
		return nil
	end
	for _, id in Worlds.order do
		if not Worlds.isUnlocked(unlocked, id) then
			return id
		end
	end
	return nil
end

--- Offene Welten als Text für das Spieler-Attribut WorldsUnlocked ("Trias,Jura") und zurück.
function Worlds.encode(unlocked: { string }): string
	return table.concat(Worlds.normalize(unlocked), ",")
end

function Worlds.decode(text: any): { string }
	local list: { string } = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			table.insert(list, id)
		end
	end
	return Worlds.normalize(list)
end

--- Text mit Platzhaltern füllen: Worlds.fill(Worlds.texts.lockedShort, { luck = "550" }).
function Worlds.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

--- "Ab 550 Glück" für ein Portal.
function Worlds.lockedText(portalId: string): string
	return Worlds.fill(Worlds.texts.lockedShort, { luck = Luck.formatInteger(Worlds.getThreshold(portalId)) })
end

return Worlds
