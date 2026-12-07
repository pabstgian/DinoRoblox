--!strict
--[[
	Limited.luau – Haken für zeitlich limitierte Dinos (Fehler-Runde B, 07.12.2026, ABGLEICH Nr. 83).

	Der Prompt verlangt: "Events mit limitierten Dinos später leicht ergänzbar". Es gibt KEINE Events im Spiel.
	Diese Liste ist darum LEER und hat keine Wirkung. Sie ist nur der vorbereitete Haken.

	Ein Eintrag steuert, WANN ein Dino im Zieh-Pool liegt (Serverzeit, os.time(), UTC):

	    Limited.dinos = {
	        -- Nur vom 24. bis 31.12.2026 ziehbar (liegt sonst normal im Portal laut Portals.luau):
	        TyrannosaurusRex = { availableFrom = "2026-12-24T00:00:00Z", availableUntil = "2027-01-01T00:00:00Z" },
	        -- Event-Dino, der in keinem Portal steht: nur im Zeitraum im Portal Kreide:
	        -- Rexatops = { availableFrom = 1798761600, availableUntil = 1799366400, portals = { "Kreide" } },
	    }

	- availableFrom / availableUntil: ISO-Zeit in UTC ("YYYY-MM-DDTHH:MM:SSZ") oder Unix-Sekunden. Fehlt ein
	  Wert, ist diese Seite offen. Ausserhalb des Zeitraums ist der Dino nicht ziehbar (auch nicht in Packs).
	- portals (optional): zusätzlich in diese Portale legen, solange der Zeitraum läuft.
	- Die Seltenheit kommt wie immer aus Shared.Data (Dino) bzw. HybridStats. Der Dino braucht ein Modell.
	- Wer den Dino schon besitzt, behält ihn. Lexikon, Handel und Park sind davon nicht betroffen.

	Wirkung: DrawService baut die Pools beim Start und prüft alle `checkSeconds`, ob ein Zeitraum begonnen oder
	geendet hat. Dann baut er die Pools neu. Die Chancen-Anzeige (Draw.GetOdds) zeigt immer den aktuellen Pool.
	Doku: docs/systeme/Draw.md (Abschnitt "Zeitlich limitierte Dinos").
]]

export type Entry = {
	availableFrom: (string | number)?,
	availableUntil: (string | number)?,
	portals: { string }?,
}

local Limited = {}

--- [dinoId] = Entry. LEER = keine Wirkung (Standard, es gibt keine Events).
Limited.dinos = {} :: { [string]: Entry }

--- So oft prüft DrawService, ob sich der Pool wegen eines Zeitraums ändert (Sekunden).
Limited.checkSeconds = 30

--- Zeit-Angabe in Unix-Sekunden (UTC). nil = keine Angabe oder ungültig.
function Limited.toUnix(value: (string | number)?): number?
	if type(value) == "number" then
		return value
	end
	if type(value) == "string" and value ~= "" then
		local ok, dt = pcall(DateTime.fromIsoDate, value)
		if ok and dt then
			return dt.UnixTimestamp
		end
		warn(`[Config.Limited] Ungültige Zeit '{value}' (Format YYYY-MM-DDTHH:MM:SSZ).`)
	end
	return nil
end

--- true, wenn der Dino zur Zeit `now` (Unix-Sekunden) ziehbar ist. Nicht gelistete Dinos: immer true.
function Limited.isAvailable(dinoId: string, now: number): boolean
	local entry = Limited.dinos[dinoId]
	if entry == nil then
		return true
	end
	local from = Limited.toUnix(entry.availableFrom)
	local untilTime = Limited.toUnix(entry.availableUntil)
	if from ~= nil and now < from then
		return false
	end
	if untilTime ~= nil and now >= untilTime then
		return false
	end
	return true
end

--- Zusätzliche Portale eines limitierten Dinos (nur solange er verfügbar ist). Sonst leer.
function Limited.extraPortals(dinoId: string, now: number): { string }
	local entry = Limited.dinos[dinoId]
	if entry == nil or entry.portals == nil or not Limited.isAvailable(dinoId, now) then
		return {}
	end
	return entry.portals
end

--- true, wenn mindestens ein Eintrag existiert (sonst braucht DrawService nichts zu prüfen).
function Limited.hasEntries(): boolean
	return next(Limited.dinos) ~= nil
end

--- Kennung des aktuellen Zustands (welche Einträge gerade verfügbar sind). Ändert sie sich, Pools neu bauen.
function Limited.signature(now: number): string
	local ids: { string } = {}
	for dinoId in Limited.dinos do
		if Limited.isAvailable(dinoId, now) then
			table.insert(ids, dinoId)
		end
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

return Limited
