--!strict
--[[
	Limited.luau – Haken für zeitlich limitierte Dinos (Fehler-Runde B, 07.12.2026, ABGLEICH Nr. 83).

	Der Prompt verlangt: "Events mit limitierten Dinos später leicht ergänzbar". Es gibt KEINE Events im Spiel.
	Diese Liste ist darum LEER und hat keine Wirkung. Sie ist nur der vorbereitete Haken.

	Ein Eintrag steuert, WANN ein Dino in den Eiern liegt (Serverzeit, os.time(), UTC). Eier statt Packs 09.12.2026:
	gezogen wird nur noch aus Eiern (Config/Eggs.luau); das Zusatz-Portal heisst jetzt Zusatz-Ei (`eggs`).

	    Limited.dinos = {
	        -- Nur vom 24. bis 31.12.2026 ziehbar (liegt sonst normal in seinem Ei laut Eggs.luau):
	        TyrannosaurusRex = { availableFrom = "2026-12-24T00:00:00Z", availableUntil = "2027-01-01T00:00:00Z" },
	        -- Event-Dino, der in keinem Ei steht: nur im Zeitraum zusätzlich im Kreide-Spezial-Ei:
	        -- Rexatops = { availableFrom = 1798761600, availableUntil = 1799366400, eggs = { "Kreide_7" } },
	    }

	- availableFrom / availableUntil: ISO-Zeit in UTC ("YYYY-MM-DDTHH:MM:SSZ") oder Unix-Sekunden. Fehlt ein
	  Wert, ist diese Seite offen. Ausserhalb des Zeitraums ist der Dino nicht ziehbar (in keinem Ei).
	- eggs (optional): zusätzlich in diese Eier legen (Ei-Ids "Kreide_7"), solange der Zeitraum läuft. Die Seltenheit
	  muss im Ei ziehbar sein (Secret nur im Spezial-Ei, Ungewöhnlich nie), sonst lässt DrawService ihn weg.
	- portals (VERALTET seit 09.12.2026): Zusatz-Portale des alten Gratis-Ziehens. DrawService liest das Feld nicht
	  mehr (Limited.extraPortals bleibt nur für ältere Leser).
	- Die Seltenheit kommt wie immer aus Shared.Data (Dino) bzw. HybridStats. Der Dino braucht ein Modell.
	- Wer den Dino schon besitzt, behält ihn. Lexikon, Handel und Park sind davon nicht betroffen.

	Wirkung: DrawService baut die Ei-Pools beim Start und prüft alle `checkSeconds`, ob ein Zeitraum begonnen oder
	geendet hat. Dann baut er die Pools neu. Die Chancen-Anzeige (Draw.GetOdds/GetPacks) zeigt immer den aktuellen
	Pool. Doku: docs/systeme/Draw.md (Abschnitt "Zeitlich limitierte Dinos").
]]

export type Entry = {
	availableFrom: (string | number)?,
	availableUntil: (string | number)?,
	--- Eier statt Packs 09.12.2026: Zusatz-Eier (Ei-Ids) im Zeitraum
	eggs: { string }?,
	--- veraltet (09.12.2026), siehe oben
	portals: { string }?,
	--- 18.12.2026: true = Limited-Dino aus dem Shop-Paket (LimitedService.grantRandom). Liegt in keinem Ei.
	shop: boolean?,
}

local Dragons = require(script.Parent:WaitForChild("Dragons") :: ModuleScript) :: any

local Limited = {}

--- [dinoId] = Entry.
--- 18.12.2026 (Auftrag des Nutzers): die 5 Limited-Dinos des Shop-Pakets. Ohne Zeitraum und ohne `eggs`: DrawService
--- legt sie in kein Ei (sie stehen in keinem Ei-Pool). Erhalt nur über ServerScriptService.Server.Services.
--- LimitedService.grantRandom (Shop-Paket). Stärke: siehe Kopf von LimitedService.
Limited.dinos = {
	Mechatyrann = { shop = true },
	Phantomraptor = { shop = true },
	Myzelosaurus = { shop = true },
	Bluetenhorn = { shop = true },
	Runenpanzer = { shop = true },
} :: { [string]: Entry }

--- 18.12.2026: true, wenn die Art ein Limited-Dino aus dem Shop-Paket ist (Schild "LIMITED", nur LimitedService).
function Limited.isShopDino(dinoId: string?): boolean
	-- 21.12.2026: auch die Limited-Drachen (Config/Dragons.extraSlots)
	local entry = if type(dinoId) == "string" then Limited.dinos[Dragons.sourceOf(dinoId)] else nil
	return entry ~= nil and entry.shop == true
end

--- 18.12.2026: alle Limited-Dinos des Shop-Pakets (sortiert).
function Limited.shopDinos(): { string }
	local ids: { string } = {}
	for dinoId, entry in Limited.dinos do
		if entry.shop == true then
			table.insert(ids, dinoId)
		end
	end
	table.sort(ids)
	return ids
end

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

--- Eier statt Packs 09.12.2026: Zusatz-Eier eines limitierten Dinos (nur solange er verfügbar ist). Sonst leer.
function Limited.extraEggs(dinoId: string, now: number): { string }
	local entry = Limited.dinos[dinoId]
	if entry == nil or entry.eggs == nil or not Limited.isAvailable(dinoId, now) then
		return {}
	end
	return entry.eggs
end

--- Veraltet (09.12.2026, kein Gratis-Ziehen am Portal mehr): zusätzliche Portale eines limitierten Dinos (nur
--- solange er verfügbar ist). Sonst leer. DrawService liest das nicht mehr.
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
