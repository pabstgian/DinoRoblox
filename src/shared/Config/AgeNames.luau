--[[
	Englische Anzeige-Namen der Zeitalter (20.12.2026, Wunsch des Nutzers: Englisch ist Grundsprache).
	Die IDs (Trias, Jura, Kreide, Eiszeit) bleiben deutsch, weil Spielstände, Karten und Objekte sie als
	Schlüssel nutzen. Nur für Texte: AgeNames.of(id) gibt den englischen Namen, unbekannte Werte unverändert.
	Deutsche Spieler bekommen "Trias" usw. über die Übersetzungstabelle zurück.
]]
local AgeNames = {}
AgeNames.map = {
	Trias = "Triassic",
	Jura = "Jurassic",
	Kreide = "Cretaceous",
	Eiszeit = "Ice Age",
} :: { [string]: string }
function AgeNames.of(id: any): any
	if type(id) == "string" then
		return AgeNames.map[id] or id
	end
	return id
end
return AgeNames
