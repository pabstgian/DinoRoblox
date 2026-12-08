--!strict
--[[
	Worlds.luau – Welten-Aufstieg mit Etappen (Designer-Entscheid 07.12.2026, Etappen "mega fast-paced" 08.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Worlds = require(game:GetService("ReplicatedStorage").Shared.Config.Worlds)

	Welten und Etappen:
	- Vier Welten (Portale) in `Worlds.order`: Trias, Jura, Kreide, Eiszeit. Jede Welt hat 3 Etappen (I, II, III),
	  zusammen 12 Etappen in `Worlds.stages` (Reihenfolge = Reihenfolge der Freischaltung). Etappen-ID =
	  "<Welt>_<Nummer>", z. B. "Jura_2" (Anzeige "Jura II").
	- Die Arten einer Welt sind nach Stärke (Kampfwert, Data.getCombatRating auf Level 1) auf ihre 3 Etappen
	  verteilt, JE SELTENHEIT: die schwächsten in Etappe I, die stärksten in Etappe III. So bietet jede Etappe alle
	  Seltenheiten an, wo der Pool es hergibt. `dinoIds` = Heim-Arten der Etappe (jede Art hat genau EINE
	  Heim-Etappe). Regel bei wenigen Arten einer Seltenheit in einer Welt:
	    3 und mehr  in Drittel (Rest in die unteren Etappen),
	    2           schwächere in I, stärkere in III,
	    1           in I (früheste Etappe).
	  Fehlt einer Etappe eine Seltenheit, LEIHT sie die Art(en) der nächstliegenden Etappe derselben Welt
	  (`borrowed`; bei gleichem Abstand beide). Entscheid und Begründung: docs/balancing.md 17.3. Darum bleiben die
	  Chancen je Seltenheit in jeder Etappe gleich (Anzeige "1 zu N" unverändert) und Secret ist in jeder Etappe
	  möglich. Erzeugt mit dem Kampfwert aus tools/sim/audit.py; `python -I tools/sim/progression.py` prüft die
	  Verteilung und meldet Abweichungen.
	- Etappen-Bonus (`stageBonus`): Dinos (Arten) aus Etappe II sind ×1,1, aus Etappe III ×1,25 so stark (Kampfwert),
	  Etappe I ×1. Er hängt an der Heim-Etappe der ART (auch geliehene Arten behalten ihren Heim-Bonus). Hybride
	  zählen zur höchsten Etappe ihrer Eltern. Wirkt auf HP, Angriff und Verteidigung (je × Bonus^(1/3),
	  Shared.Data.getStageStatFactor) über Config/Leveling.luau getStats (Kampf und Anzeige), den Ersatzweg in
	  BattleService/Fighters und den Stärkewert im Matchmaking. Data.getCombatRating bleibt der Grund-Kampfwert
	  der Art (ohne Etappen-Bonus, gleich wie tools/sim/audit.py; danach ist die Aufteilung sortiert).
	  Begründung: Etappe III kommt im Durchgang ca. 3–4 Min. später als Etappe I derselben Welt; ×1,25 Kampfwert
	  (≈ +7,7 % Werte, ungefähr 15 Level) macht den Aufstieg spürbar, ohne die Seltenheit zu überholen
	  (nächste Seltenheit ≈ +15 % Werte, Balance.RarityStrength). docs/balancing.md 17.3.

	Freischaltung:
	- Die Etappen öffnen sich NACHEINANDER über das WELTEN-GLÜCK: das dauerhafte Glück aus Basis, Siegen und Zügen
	  (Pets geben seit Welle A 08.12.2026 kein Glück), mit Rebirth-Faktor (Luck.compute -> `permanent`). Serie, Gamepässe, Tränke, Zeit-Boosts und
	  Events zählen NICHT (countTemporaryBoosts = false).
	- Die Schwelle jeder Etappe SKALIERT mit dem Rebirth (mega fast-paced 08.12.2026): Schwelle = share ×
	  Luck.capFor(r) × Rebirth-Faktor(r), gerundet auf 2 gültige Stellen. So muss man sich in jedem Durchgang wieder
	  durch alle Welten arbeiten. Anzeige: "Ab X Glück" (lockedText mit der Rebirth-Zahl des Spielers).
	- Eine offene Etappe bleibt offen bis zum nächsten Rebirth (dann wieder nur Trias I, `startStage`).
	- Eine WELT gilt als offen, wenn ihre Etappe I offen ist (Lobby-Portal begehbar). Welt-IDs in Listen und
	  Abfragen bedeuten "Etappe I dieser Welt" (bestehende Spielstände mit { "Trias", "Jura" } werden so übernommen).
	- Der SERVER entscheidet (RebirthService schaltet frei, DrawService lässt nur offene Etappen zu). Der Client
	  zeigt nur an (Spieler-Attribute WorldsUnlocked und WorldLuck, Remotes in docs/systeme/Rebirth.md).

	Werte und Begründung (Simulation, Spieler mit 30 Min./Tag): docs/balancing.md Abschnitt 17.
	Ziel im 1. Durchgang: Jura ca. Min. 2–3, Kreide ca. Min. 5–7, Eiszeit ca. Min. 9–11, Eiszeit III Min. 11–13.
]]

local Luck = require(script.Parent.Luck)

local Worlds = {}

--- false = Welten-Sperre aus (alle Portale und Etappen offen). Rebirth braucht dann nur Deckel und Preis.
Worlds.enabled = true

--- Reihenfolge der Welten (IDs aus Config/Portals.luau).
Worlds.order = { "Trias", "Jura", "Kreide", "Eiszeit" }

--- Startwelt eines neuen Spielers und nach jedem Rebirth. Immer offen.
Worlds.startWorld = "Trias"

--- Start-Etappe (immer offen). = Etappe I der Startwelt.
Worlds.startStage = "Trias_1"

--- Anzeige der Etappen-Nummer.
Worlds.romanNumerals = { "I", "II", "III" }

--- Etappen-Bonus auf die Stärke (Kampfwert) nach der Heim-Etappe einer Art (Index = Etappe 1/2/3).
--- Designer-Vorschlag ×1,1 / ×1,25: klein genug, dass die Seltenheit wichtiger bleibt (ein Gewöhnlich-Dino aus
--- Etappe III ist mit ca. 1'550 Kampfwert noch schwächer als ein Ungewöhnlich-Dino aus Etappe I mit ca. 1'700),
--- gross genug, dass "neue, stärkere Dinos" spürbar sind. Wirkt als Faktor Bonus^(1/3) auf HP, Angriff und
--- Verteidigung (Kampfwert ~ Faktor³). OFFEN, Standard (docs/balancing.md 17.3).
Worlds.stageBonus = { 1, 1.1, 1.25 }

export type StageDef = {
	id: string,
	world: string,
	stage: number,
	name: string,
	--- Anteil an (Deckel × Rebirth-Faktor), ab dem sich die Etappe öffnet.
	share: number,
	--- Heim-Arten (nach Kampfwert je Seltenheit verteilt).
	dinoIds: { string },
	--- Geliehene Arten (fehlende Seltenheit aus der nächstliegenden Etappe derselben Welt).
	borrowed: { string },
}

--[[
	Die 12 Etappen in Freischalt-Reihenfolge. `share` = Anteil an (Luck.capFor(r) × Rebirth-Faktor(r)).
	OFFEN, Standardwerte aus der Simulation (docs/balancing.md 17): 1. Durchgang eines neuen Spielers
	(ca. 120 Welten-Glück pro Spielminute aus Zügen und Siegen): Trias II Min. 1, Jura I Min. 3, Kreide I Min. 6,
	Eiszeit I Min. 9, Eiszeit III Min. 12, Rebirth Min. 15 (Preis). Spätere Durchgänge: gleiche Reihenfolge,
	gestreckt mit dem Deckel (Durchgang 3: Eiszeit III ca. Min. 15, Durchgang 10: ca. Min. 49).
	Die Arten-Listen NICHT von Hand umsortieren: tools/sim/progression.py prüft sie gegen den Kampfwert.
]]
Worlds.stages = {
	{ id = "Trias_1", world = "Trias", stage = 1, name = "Trias I", share = 0,
		dinoIds = { "Melanorosaurus", "Mussaurus", "Desmatosuchus", "Nothosaurus", "Plateosaurus", "Herrerasaurus", "Postosuchus", "Dimetrodon", "Shonisaurus" },
		borrowed = {} },
	{ id = "Trias_2", world = "Trias", stage = 2, name = "Trias II", share = 0.06,
		dinoIds = { "Eoraptor", "Eudimorphodon", "Liliensternus" },
		borrowed = { "Plateosaurus", "Tanystropheus", "Herrerasaurus", "Postosuchus", "Dimetrodon", "Shonisaurus" } },
	{ id = "Trias_3", world = "Trias", stage = 3, name = "Trias III", share = 0.12,
		dinoIds = { "Staurikosaurus", "Coelophysis", "Tanystropheus" },
		borrowed = { "Herrerasaurus", "Postosuchus", "Dimetrodon", "Shonisaurus" } },
	{ id = "Jura_1", world = "Jura", stage = 1, name = "Jura I", share = 0.2,
		dinoIds = { "Scelidosaurus", "Barosaurus", "Gigantspinosaurus", "Dimorphodon", "Camarasaurus", "Mamenchisaurus", "Yangchuanosaurus", "Brontosaurus", "Archaeopteryx", "Diplodocus", "Liopleurodon", "Stegosaurus", "Brachiosaurus" },
		borrowed = {} },
	{ id = "Jura_2", world = "Jura", stage = 2, name = "Jura II", share = 0.28,
		dinoIds = { "Huayangosaurus", "Compsognathus", "Ichthyosaurus", "Cryolophosaurus", "Plesiosaurus", "Kentrosaurus", "Ceratosaurus", "Apatosaurus" },
		borrowed = { "Diplodocus", "Dilophosaurus", "Liopleurodon", "Torvosaurus", "Stegosaurus", "Allosaurus", "Brachiosaurus" } },
	{ id = "Jura_3", world = "Jura", stage = 3, name = "Jura III", share = 0.36,
		dinoIds = { "Pterodactylus", "Guanlong", "Monolophosaurus", "Sinraptor", "Rhamphorhynchus", "Supersaurus", "Megalosaurus", "Dilophosaurus", "Torvosaurus", "Allosaurus" },
		borrowed = { "Brachiosaurus" } },
	{ id = "Kreide_1", world = "Kreide", stage = 1, name = "Kreide I", share = 0.45,
		dinoIds = { "Edmontosaurus", "Pachyrhinosaurus", "Saltasaurus", "Nodosaurus", "Maiasaura", "Torosaurus", "Yutyrannus", "Euoplocephalus", "Amargasaurus", "Mapusaurus", "Albertosaurus", "Pachycephalosaurus", "Sarcosuchus", "Acrocanthosaurus", "Utahraptor", "Ankylosaurus", "Triceratops", "Argentinosaurus", "Dreadnoughtus", "Giganotosaurus", "TyrannosaurusRex" },
		borrowed = {} },
	{ id = "Kreide_2", world = "Kreide", stage = 2, name = "Kreide II", share = 0.55,
		dinoIds = { "Corythosaurus", "Stygimoloch", "Ouranosaurus", "Gallimimus", "Oviraptor", "Tapejara", "Iguanodon", "Styracosaurus", "Daspletosaurus", "Parasaurolophus", "Baryonyx", "Kronosaurus", "Deinocheirus", "Velociraptor", "Therizinosaurus", "Quetzalcoatlus", "Spinosaurus" },
		borrowed = { "TyrannosaurusRex" } },
	{ id = "Kreide_3", world = "Kreide", stage = 3, name = "Kreide III", share = 0.65,
		dinoIds = { "Troodon", "Protoceratops", "Kosmoceratops", "Microraptor", "Psittacosaurus", "Majungasaurus", "Suchomimus", "Gorgosaurus", "Deinonychus", "Beelzebufo", "Tarbosaurus", "Elasmosaurus", "Carnotaurus", "Deinosuchus", "Pteranodon", "Carcharodontosaurus", "Mosasaurus" },
		borrowed = { "TyrannosaurusRex" } },
	{ id = "Eiszeit_1", world = "Eiszeit", stage = 1, name = "Eiszeit I", share = 0.76,
		dinoIds = { "Castoroides", "Dodo", "Chalicotherium", "Doedicurus", "WoollyRhino", "Andrewsarchus", "DireBear", "Gigantopithecus", "Sabertooth", "Titanoboa", "Megalodon" },
		borrowed = {} },
	{ id = "Eiszeit_2", world = "Eiszeit", stage = 2, name = "Eiszeit II", share = 0.86,
		dinoIds = { "Procoptodon", "Megalania", "Megaloceros", "Thylacoleo", "Megatherium", "Paraceratherium" },
		borrowed = { "Titanoboa", "Mammoth", "Megalodon" } },
	{ id = "Eiszeit_3", world = "Eiszeit", stage = 3, name = "Eiszeit III", share = 0.95,
		dinoIds = { "Kairuku", "Daeodon", "Direwolf", "Argentavis", "Basilosaurus", "Mammoth" },
		borrowed = { "Megalodon" } },
} :: { StageDef }

--- true = auch Serie, Gamepass, Trank, Zeit-Boost und Events zählen für die Freischaltung (Gesamtglück).
--- Standard false (siehe oben).
Worlds.countTemporaryBoosts = false

--- So oft (Sekunden) prüft der Server zusätzlich zu den Ereignissen (Sieg, Zug, Begleiter, Laden), ob eine Etappe
--- aufgeht. mega fast-paced 08.12.2026: 10 -> 5 (Etappen gehen im Minutentakt auf).
Worlds.checkIntervalSeconds = 5

--- Texte für Spieler. {portal} = Anzeigename ("Jura-Portal" bzw. "Jura II"), {luck} = Schwelle,
--- {have} = aktuelles Welten-Glück, {stage} = Etappen-Name.
Worlds.texts = {
	--- Kurzschild über einem gesperrten Portal und an gesperrten Etappen.
	lockedShort = "Ab {luck} Glück",
	--- Ausführlich (Portal-Fenster, Tooltip).
	lockedLong = "Gesperrt. {portal} öffnet sich ab {luck} Glück. Du hast {have}.",
	--- Meldung, wenn jemand ein gesperrtes Portal / eine gesperrte Etappe benutzen will (Server-Antwort).
	lockedNotice = "{portal} ist noch gesperrt. Es öffnet sich ab {luck} Glück.",
	--- Meldung und Effekt, wenn eine Welt aufgeht (Etappe I).
	unlockedTitle = "Neue Welt offen!",
	unlockedBody = "Das {portal} ist offen. Ab jetzt kannst du dort ziehen.",
	--- Meldung, wenn eine weitere Etappe einer offenen Welt aufgeht (II, III).
	stageUnlockedTitle = "Neue Etappe offen!",
	stageUnlockedBody = "{stage} ist offen: neue, stärkere Dinos.",
	--- Bestehender Spielstand: beim ersten Laden mit Welten-Sperre.
	migratedBody = "Neu: Welten und Etappen öffnen sich über dein Glück. Offen für dich: {list}.",
	--- Name des Werts in der Anzeige.
	luckName = "Welten-Glück",
	luckHint = "Zählt dein dauerhaftes Glück: Basis, Siege und Züge (mit Rebirth-Faktor). Serie, 2× Glück, Trank und Boosts zählen nicht.",
	--- Alle Etappen offen.
	allOpen = "Alle Welten und Etappen sind offen.",
	--- Nächste Etappe: "Nächste Etappe: Kreide II ab 820 Glück".
	nextWorld = "Nächste Etappe: {portal} ab {luck} Glück",
	--- Etappen-Wahl im Portal-Fenster.
	stageChoice = "Etappe wählen",
	--- Bonus-Hinweis einer Etappe. {bonus} = "×1,1".
	stageBonusText = "Dinos dieser Etappe: {bonus} Stärke",
}

---------------------------------------------------------------------------
-- Aufbau (Client und Server gleich)
---------------------------------------------------------------------------

local worldIndexById: { [string]: number } = {}
for index, id in Worlds.order do
	worldIndexById[id] = index
end

local stageById: { [string]: StageDef } = {}
local stageIndexById: { [string]: number } = {}
local stagesByWorld: { [string]: { StageDef } } = {}
--- Heim-Etappe (1/2/3) jeder Art.
local homeStageByDino: { [string]: number } = {}
--- Etappen-IDs in Freischalt-Reihenfolge.
Worlds.stageOrder = {} :: { string }
for index, def in Worlds.stages do
	stageById[def.id] = def
	stageIndexById[def.id] = index
	table.insert(Worlds.stageOrder, def.id)
	local list = stagesByWorld[def.world]
	if list == nil then
		list = {}
		stagesByWorld[def.world] = list
	end
	table.insert(list, def)
	for _, dinoId in def.dinoIds do
		if homeStageByDino[dinoId] == nil then
			homeStageByDino[dinoId] = def.stage
		end
	end
end

---------------------------------------------------------------------------
-- Hilfen (Client und Server gleich)
---------------------------------------------------------------------------

--- Position der WELT in der Reihenfolge (1 = Startwelt) oder nil. Für Etappen-IDs: Position ihrer Welt.
function Worlds.indexOf(portalId: string): number?
	local def = stageById[portalId]
	if def then
		return worldIndexById[def.world]
	end
	return worldIndexById[portalId]
end

--- true für bekannte Welt- ODER Etappen-IDs.
function Worlds.isValid(portalId: any): boolean
	return type(portalId) == "string" and (worldIndexById[portalId] ~= nil or stageById[portalId] ~= nil)
end

--- true für eine bekannte Etappen-ID ("Jura_2").
function Worlds.isStage(id: any): boolean
	return type(id) == "string" and stageById[id] ~= nil
end

--- Etappe (Definition) oder nil.
function Worlds.getStage(id: string): StageDef?
	return stageById[id]
end

--- Position der Etappe in der Freischalt-Reihenfolge (1..12) oder nil.
function Worlds.stageIndexOf(id: string): number?
	return stageIndexById[id]
end

--- Etappen einer Welt (I, II, III).
function Worlds.stagesOf(worldId: string): { StageDef }
	return stagesByWorld[worldId] or {}
end

--- Welt einer Etappe (oder die Welt-ID selbst; unbekannte IDs unverändert).
function Worlds.worldOf(id: string): string
	local def = stageById[id]
	return if def then def.world else id
end

--- Etappen-ID für eine Welt-ID (Etappe I) oder die Etappen-ID selbst; nil für unbekannte IDs.
function Worlds.toStage(id: any): string?
	if type(id) ~= "string" then
		return nil
	end
	if stageById[id] then
		return id
	end
	local list = stagesByWorld[id]
	if list and list[1] then
		return list[1].id
	end
	return nil
end

--- Anzeigename: Etappe "Jura II", Welt-ID unverändert (der Aufrufer nimmt dann Portals.get(id).displayName).
function Worlds.stageName(id: string): string
	local def = stageById[id]
	return if def then def.name else id
end

--- Arten im Zieh-Pool einer Etappe (Heim-Arten und geliehene, ohne Doppelte). Unbekannte ID: leere Liste.
function Worlds.getPool(stageId: string): { string }
	local def = stageById[stageId]
	if def == nil then
		return {}
	end
	local list: { string } = {}
	for _, id in def.dinoIds do
		if table.find(list, id) == nil then
			table.insert(list, id)
		end
	end
	for _, id in def.borrowed do
		if table.find(list, id) == nil then
			table.insert(list, id)
		end
	end
	return list
end

--- Heim-Etappe (1/2/3) einer Art. Hybride: höchste Etappe ihrer Eltern (`parents` = { a, b } aus
--- Config/Hybrids.luau, vom Aufrufer übergeben, weil Worlds Hybrids nicht lädt). Unbekannt: 1.
function Worlds.getHomeStage(dinoId: string, parents: { string }?): number
	local stage = homeStageByDino[dinoId]
	if stage then
		return stage
	end
	local best = 1
	if type(parents) == "table" then
		for _, parentId in parents do
			best = math.max(best, homeStageByDino[parentId] or 1)
		end
	end
	return best
end

--- Etappen-Bonus (Kampfwert-Faktor) für eine Heim-Etappe 1/2/3.
function Worlds.getStageBonus(stage: number?): number
	local value = Worlds.stageBonus[math.clamp(math.floor(Luck.finite(stage, 1)), 1, #Worlds.stageBonus)]
	return math.max(Luck.finite(value, 1), 0.01)
end

--- Faktor auf HP, Angriff und Verteidigung für eine Heim-Etappe (Bonus^(1/3), Kampfwert ~ Faktor³).
function Worlds.getStageStatFactor(stage: number?): number
	return Worlds.getStageBonus(stage) ^ (1 / 3)
end

--- Schwelle auf 2 gültige Stellen runden (lesbare Schilder): 135 -> 140, 1'234 -> 1'200, 8 -> 8.
function Worlds.roundThreshold(value: number): number
	local v = Luck.finite(value, 0)
	if v <= 0 then
		return 0
	end
	local digits = math.floor(math.log10(v) + 1e-9)
	local step = 10 ^ math.max(digits - 1, 0)
	return math.floor(v / step + 0.5) * step
end

--- Welten-Glück, ab dem sich eine Etappe (oder Welt-ID = ihre Etappe I) bei `rebirths` Rebirths öffnet.
--- = share × Luck.capFor(r) × Rebirth-Faktor(r), gerundet. Start-Etappe 0, unbekannte IDs math.huge.
function Worlds.getThreshold(portalId: string, rebirths: number?): number
	local stageId = Worlds.toStage(portalId)
	if stageId == nil then
		return math.huge
	end
	if stageId == Worlds.startStage then
		return 0
	end
	local def = stageById[stageId]
	local share = Luck.finite(def.share, math.huge)
	if share <= 0 then
		return 0
	end
	local scale = Luck.capFor(rebirths) * Luck.getRebirthMultiplier(rebirths)
	return Worlds.roundThreshold(share * scale)
end

--- Bereinigte Liste offener Etappen: Welt-IDs werden zu ihrer Etappe I, nur gültige IDs, ohne Doppelte, in fester
--- Reihenfolge, Start-Etappe immer dabei.
function Worlds.normalize(list: any): { string }
	local set: { [string]: boolean } = { [Worlds.startStage] = true }
	if type(list) == "table" then
		for _, id in list do
			local stageId = Worlds.toStage(id)
			if stageId then
				set[stageId] = true
			end
		end
	end
	local result: { string } = {}
	for _, id in Worlds.stageOrder do
		if set[id] then
			table.insert(result, id)
		end
	end
	return result
end

--- Etappen, die das Welten-Glück `luck` bei `rebirths` Rebirths erreicht. Nacheinander: hört bei der ersten nicht
--- erreichten Schwelle auf.
function Worlds.reachedBy(luck: number, rebirths: number?): { string }
	local value = Luck.finite(luck, 0)
	local result: { string } = {}
	for _, id in Worlds.stageOrder do
		if value >= Worlds.getThreshold(id, rebirths) then
			table.insert(result, id)
		else
			break
		end
	end
	if #result == 0 then
		table.insert(result, Worlds.startStage)
	end
	return result
end

--- true, wenn `portalId` (Etappe oder Welt = deren Etappe I) in der Liste offener Etappen steht (oder die Sperre
--- aus ist). Portale AUSSERHALB von Worlds.order (z. B. ein späteres Event-Portal) gelten als offen; ob es das
--- Portal gibt, prüft der Aufrufer (DrawService: Pool vorhanden).
function Worlds.isUnlocked(unlocked: { string }?, portalId: string): boolean
	if not Worlds.enabled then
		return true
	end
	if type(portalId) ~= "string" then
		return false
	end
	local stageId = Worlds.toStage(portalId)
	if stageId == nil then
		return true -- nicht Teil des Aufstiegs
	end
	if stageId == Worlds.startStage then
		return true
	end
	if type(unlocked) ~= "table" then
		return false
	end
	if table.find(unlocked, stageId) ~= nil then
		return true
	end
	-- Rohe (nicht bereinigte) Liste mit Welt-ID: Welt-ID = Etappe I
	local def = stageById[stageId]
	return def ~= nil and def.stage == 1 and table.find(unlocked, def.world) ~= nil
end

--- Offene Etappen aus einem Profil (profile.worlds.unlocked), bereinigt. Ohne Feld: nur die Start-Etappe.
function Worlds.unlockedInProfile(profile: any): { string }
	if not Worlds.enabled then
		return table.clone(Worlds.stageOrder)
	end
	local worlds = if type(profile) == "table" then profile.worlds else nil
	local list = if type(worlds) == "table" then worlds.unlocked else nil
	return Worlds.normalize(list)
end

--- true, wenn das Portal / die Etappe für dieses Profil offen ist.
function Worlds.isUnlockedInProfile(profile: any, portalId: string): boolean
	return Worlds.isUnlocked(Worlds.unlockedInProfile(profile), portalId)
end

--- Erste gesperrte Etappe in der Reihenfolge (nil = alle offen).
function Worlds.nextLocked(unlocked: { string }?): string?
	if not Worlds.enabled then
		return nil
	end
	for _, id in Worlds.stageOrder do
		if not Worlds.isUnlocked(unlocked, id) then
			return id
		end
	end
	return nil
end

--- Höchste offene Etappe einer Welt (nil = Welt gesperrt).
function Worlds.bestStage(unlocked: { string }?, worldId: string): string?
	local best: string? = nil
	for _, def in Worlds.stagesOf(Worlds.worldOf(worldId)) do
		if Worlds.isUnlocked(unlocked, def.id) then
			best = def.id
		end
	end
	return best
end

--- Offene WELTEN (Etappe I offen), in Reihenfolge.
function Worlds.unlockedWorlds(unlocked: { string }?): { string }
	local result: { string } = {}
	for _, id in Worlds.order do
		if Worlds.isUnlocked(unlocked, id) then
			table.insert(result, id)
		end
	end
	return result
end

--- Offene Etappen als Text für das Spieler-Attribut WorldsUnlocked ("Trias_1,Trias_2") und zurück.
--- decode versteht auch alte Werte mit Welt-IDs ("Trias,Jura").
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

--- "Ab 550 Glück" für ein Portal oder eine Etappe bei `rebirths` Rebirths.
function Worlds.lockedText(portalId: string, rebirths: number?): string
	return Worlds.fill(Worlds.texts.lockedShort, { luck = Luck.formatInteger(Worlds.getThreshold(portalId, rebirths)) })
end

return Worlds
