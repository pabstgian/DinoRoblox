--!strict
--[[
	Worlds.luau – VERALTET seit "Eier statt Packs" 09.12.2026. Nur noch dünne Hülle für bestehende Aufrufer.

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Worlds = require(game:GetService("ReplicatedStorage").Shared.Config.Worlds)

	Was sich geändert hat (docs/systeme/Trainer.md, docs/systeme/Rebirth.md):
	- Keine Glücks-Schwellen und keine 12 Etappen mehr. Es gibt 4 Zeitalter (Config/Eggs.luau ageOrder: Trias, Jura,
	  Kreide, Eiszeit) mit je 7 Eiern. Ein Zeitalter öffnet sich, wenn der Spieler den BOSS des Zeitalters davor
	  besiegt (profile.ageProgress, Eggs.isAgeOpen). Trias ist immer offen. Ein Rebirth setzt alles zurück.
	- Neue Logik direkt in Config/Eggs.luau (isAgeOpen, nextFight, unlockedIds) und im Server-Dienst AgeService.
	- Die Funktionen hier bleiben, damit ältere Aufrufer (Client, DrawService, Python-Werkzeuge) nicht brechen.
	  Eine "Etappe" ist jetzt ein ZEITALTER (Etappen-ID = Zeitalter-ID, z. B. "Jura"). Alte Etappen-IDs
	  ("Jura_2") und Ei-IDs ("Jura_5") werden in Abfragen als ihr Zeitalter gelesen (toStage), in gespeicherten
	  Listen (normalize) aber verworfen: alte Etappen-Freischaltungen verfallen.
	- Stärke-Bonus einer Art kommt aus ihrem Heim-Ei (Eggs.statBonusOf). getHomeStage/getStageStatFactor rechnen
	  ihn in die alte Stufe 1/2/3 von `stageBonus` um (gleiches Ergebnis wie Eggs.statBonusOf).

	Die Felder `enabled`, `order`, `startWorld`, `startStage`, `stages`, `stageBonus`, `countTemporaryBoosts`,
	`texts` und `romanNumerals` müssen einfache Werte bleiben: tools/sim/luau_values.py, tools/lobbyview und
	tools/uiview lesen sie als Text. `stages[*].dinoIds` steht darum leer in der Datei und wird beim Laden aus
	Config/Eggs.luau gefüllt (alle Arten der Eier des Zeitalters).
]]

local Eggs = require(script.Parent.Eggs)

local Worlds = {}

--- false = Zeitalter-Sperre aus (alle Zeitalter offen). Rebirth braucht dann nur Deckel und Preis.
--- Eier statt Packs 09.12.2026: wirkt nur noch auf die Hüllen-Funktionen hier (unlockedInProfile, isUnlocked).
Worlds.enabled = true

--- Reihenfolge der Zeitalter. = Config/Eggs.luau ageOrder (hier als Text für die Python-Werkzeuge).
Worlds.order = { "Trias", "Jura", "Kreide", "Eiszeit" }

--- Startzeitalter eines neuen Spielers und nach jedem Rebirth. Immer offen.
Worlds.startWorld = "Trias"

--- Veraltet: Start-"Etappe" = Startzeitalter (bis 09.12.2026 "Trias_1").
Worlds.startStage = "Trias"

--- Veraltet: Anzeige der alten Etappen-Nummern I/II/III.
Worlds.romanNumerals = { "I", "II", "III" }

--- Veraltet: Stärke-Stufen (Kampfwert-Faktor) 1/2/3. = die verschiedenen Werte von Eggs.statBonusBySlot
--- (Ei-Platz 1–2: ×1, 3–4: ×1,1, 5–7: ×1,25). getHomeStage rechnet Eggs.statBonusOf in diese Stufen um.
Worlds.stageBonus = { 1, 1.1, 1.25 }

export type StageDef = {
	--- Zeitalter-ID (bis 09.12.2026 Etappen-ID "Trias_1").
	id: string,
	world: string,
	--- Immer 1 (ein Zeitalter hat keine Etappen mehr).
	stage: number,
	name: string,
	--- Veraltet (Glücks-Schwelle): immer 0.
	share: number,
	--- Alle Arten der Eier des Zeitalters (beim Laden aus Config/Eggs.luau gefüllt).
	dinoIds: { string },
	--- Veraltet: immer leer.
	borrowed: { string },
}

--- Die 4 Zeitalter als "Etappen" (veraltet, siehe oben). dinoIds werden beim Laden gefüllt.
Worlds.stages = {
	{ id = "Trias", world = "Trias", stage = 1, name = "Trias", share = 0, dinoIds = {}, borrowed = {} },
	{ id = "Jura", world = "Jura", stage = 1, name = "Jura", share = 0, dinoIds = {}, borrowed = {} },
	{ id = "Kreide", world = "Kreide", stage = 1, name = "Kreide", share = 0, dinoIds = {}, borrowed = {} },
	{ id = "Eiszeit", world = "Eiszeit", stage = 1, name = "Eiszeit", share = 0, dinoIds = {}, borrowed = {} },
} :: { StageDef }

--- Veraltet (Glücks-Freischaltung gibt es nicht mehr). Bleibt für die Python-Werkzeuge.
Worlds.countTemporaryBoosts = false

--- Veraltet: früher Prüf-Takt der Glücks-Freischaltung. RebirthService nutzt ihn nur noch für den Takt, in dem
--- er die Rebirth-Attribute nachführt.
Worlds.checkIntervalSeconds = 5

--- Texte für Spieler. {portal} = Anzeigename des Zeitalters, {stage} = Name, {list} = Liste, {bonus} = "×1,1".
--- Eier statt Packs 09.12.2026: kein {luck} mehr (Freischaltung über Trainer und Boss). Alte Aufrufer, die
--- {luck}/{have} übergeben, schaden nicht (Platzhalter fehlen einfach).
Worlds.texts = {
	--- Kurzschild über einem gesperrten Portal.
	lockedShort = "Boss besiegen",
	--- Ausführlich (Portal-Fenster, Tooltip).
	lockedLong = "Gesperrt. {portal} öffnet sich, wenn du den Boss des Zeitalters davor besiegst.",
	--- Meldung, wenn jemand ein gesperrtes Portal benutzen will (Server-Antwort).
	lockedNotice = "{portal} ist noch gesperrt. Besiege zuerst den Boss des Zeitalters davor.",
	--- Meldung und Effekt, wenn ein Zeitalter aufgeht.
	unlockedTitle = "Neues Zeitalter offen!",
	unlockedBody = "{portal} ist offen. Dort warten neue Eier und neue Trainer.",
	--- Meldung, wenn im Zeitalter ein weiteres Ei aufgeht (nach einem Trainer-Sieg).
	stageUnlockedTitle = "Neues Ei offen!",
	stageUnlockedBody = "{stage} ist offen: neue, stärkere Dinos.",
	--- Bestehender Spielstand: beim ersten Laden nach der Umstellung.
	migratedBody = "Neu: Zeitalter öffnen sich über Trainer und Bosse. Offen für dich: {list}.",
	--- Name des Glücks-Werts in der Anzeige (veraltet, Glück öffnet nichts mehr).
	luckName = "Glück",
	luckHint = "Zeitalter öffnen sich über Trainer-Kämpfe: Besiege die 3 Trainer und den Boss eines Zeitalters.",
	--- Alle Zeitalter offen.
	allOpen = "Alle Zeitalter sind offen.",
	--- Nächstes Zeitalter.
	nextWorld = "Nächstes Zeitalter: {portal} (Boss besiegen)",
	--- Auswahl im Portal-Fenster.
	stageChoice = "Zeitalter wählen",
	--- Bonus-Hinweis. {bonus} = "×1,1".
	stageBonusText = "Dinos dieses Eis: {bonus} Stärke",
}

---------------------------------------------------------------------------
-- Aufbau (Client und Server gleich)
---------------------------------------------------------------------------

local function finite(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

local ageIndexById: { [string]: number } = {}
for index, id in Worlds.order do
	ageIndexById[id] = index
end

local stageById: { [string]: StageDef } = {}
--- Zeitalter-IDs in Reihenfolge (veraltet: "Etappen-Reihenfolge").
Worlds.stageOrder = {} :: { string }
for _, def in Worlds.stages do
	stageById[def.id] = def
	table.insert(Worlds.stageOrder, def.id)
	-- Arten aller Eier des Zeitalters (ohne Doppelte), aus Config/Eggs.luau.
	local ids: { string } = {}
	for _, egg in Eggs.forAge(def.id) do
		for _, dinoId in egg.pool do
			if table.find(ids, dinoId) == nil then
				table.insert(ids, dinoId)
			end
		end
	end
	def.dinoIds = ids
end

--- Zeitalter zu einer ID: Zeitalter-ID selbst, alte Etappen-ID oder Ei-ID ("Jura_2", "Jura_5" -> "Jura"); sonst nil.
local function ageOfId(id: any): string?
	if type(id) ~= "string" then
		return nil
	end
	if ageIndexById[id] ~= nil then
		return id
	end
	local age, digits = string.match(id, "^(%a+)_(%d+)$")
	if age ~= nil and ageIndexById[age] ~= nil and tonumber(digits) ~= nil then
		return age
	end
	return nil
end

---------------------------------------------------------------------------
-- Hüllen (Client und Server gleich)
---------------------------------------------------------------------------

--- Position des Zeitalters (1 = Trias) oder nil. Alte Etappen-/Ei-IDs: Position ihres Zeitalters.
function Worlds.indexOf(portalId: string): number?
	local age = ageOfId(portalId)
	return if age then ageIndexById[age] else nil
end

--- true für bekannte Zeitalter-IDs und alte Etappen-/Ei-IDs eines bekannten Zeitalters.
function Worlds.isValid(portalId: any): boolean
	return ageOfId(portalId) ~= nil
end

--- true für eine Zeitalter-ID (veraltet: "Etappen-ID").
function Worlds.isStage(id: any): boolean
	return type(id) == "string" and stageById[id] ~= nil
end

--- Zeitalter-Eintrag (StageDef) zu einer Zeitalter-ID oder nil.
function Worlds.getStage(id: string): StageDef?
	return stageById[id]
end

--- Position des Zeitalters (1..4) oder nil (nur Zeitalter-IDs).
function Worlds.stageIndexOf(id: string): number?
	return if stageById[id] then ageIndexById[id] else nil
end

--- "Etappen" eines Zeitalters: genau ein Eintrag (das Zeitalter selbst) oder leer.
function Worlds.stagesOf(worldId: string): { StageDef }
	local age = ageOfId(worldId)
	local def = if age then stageById[age] else nil
	return if def then { def } else {}
end

--- Zeitalter zu einer ID (alte Etappen-/Ei-IDs -> ihr Zeitalter; unbekannte IDs unverändert).
function Worlds.worldOf(id: string): string
	return ageOfId(id) or id
end

--- Zeitalter-ID zu einer ID (siehe worldOf); nil für unbekannte IDs.
function Worlds.toStage(id: any): string?
	return ageOfId(id)
end

--- Anzeigename des Zeitalters; unbekannte IDs unverändert.
function Worlds.stageName(id: string): string
	local age = ageOfId(id)
	local def = if age then stageById[age] else nil
	return if def then def.name else id
end

--- Alle Arten der Eier des Zeitalters (ohne Doppelte). Unbekannte ID: leere Liste. Gezogen wird nur aus Eiern
--- (Config/Eggs.luau pool); diese Liste ist nur noch eine Übersicht.
function Worlds.getPool(stageId: string): { string }
	local age = ageOfId(stageId)
	local def = if age then stageById[age] else nil
	return if def then table.clone(def.dinoIds) else {}
end

--- Stärke-Stufe 1/2/3 aus einem Kampfwert-Faktor (höchste Stufe, deren Bonus nicht über `bonus` liegt).
local function stageForBonus(bonus: number): number
	local best = 1
	for index, value in Worlds.stageBonus do
		if finite(value, 1) <= bonus + 1e-9 then
			best = math.max(best, index)
		end
	end
	return best
end

--- Stärke-Stufe (1/2/3) einer Art nach ihrem Heim-Ei (Eggs.statBonusOf). Hybride (und Arten ohne Ei): höchste Stufe
--- ihrer Eltern (`parents` = { a, b } aus Config/Hybrids.luau, vom Aufrufer übergeben). Unbekannt: 1.
function Worlds.getHomeStage(dinoId: string, parents: { string }?): number
	if type(dinoId) == "string" and Eggs.homeEggOf(dinoId) ~= nil then
		return stageForBonus(Eggs.statBonusOf(dinoId))
	end
	local best = 1
	if type(parents) == "table" then
		for _, parentId in parents do
			if type(parentId) == "string" and Eggs.homeEggOf(parentId) ~= nil then
				best = math.max(best, stageForBonus(Eggs.statBonusOf(parentId)))
			end
		end
	end
	return best
end

--- Bonus (Kampfwert-Faktor) für eine Stärke-Stufe 1/2/3.
function Worlds.getStageBonus(stage: number?): number
	local value = Worlds.stageBonus[math.clamp(math.floor(finite(stage, 1)), 1, #Worlds.stageBonus)]
	return math.max(finite(value, 1), 0.01)
end

--- Faktor auf HP, Angriff und Verteidigung für eine Stärke-Stufe (Bonus^(1/3), Kampfwert ~ Faktor³).
function Worlds.getStageStatFactor(stage: number?): number
	return Worlds.getStageBonus(stage) ^ (1 / 3)
end

--- Zahl auf 2 gültige Stellen runden (unverändert, für alte Anzeigen): 135 -> 140, 1'234 -> 1'200, 8 -> 8.
function Worlds.roundThreshold(value: number): number
	local v = finite(value, 0)
	if v <= 0 then
		return 0
	end
	local digits = math.floor(math.log10(v) + 1e-9)
	local step = 10 ^ math.max(digits - 1, 0)
	return math.floor(v / step + 0.5) * step
end

--- Veraltet: Glücks-Schwelle. Es gibt keine mehr: 0 für bekannte IDs, math.huge für unbekannte.
--- Ob ein Zeitalter offen ist, sagt unlockedInProfile / Eggs.isAgeOpen.
function Worlds.getThreshold(portalId: string, _rebirths: number?): number
	return if ageOfId(portalId) ~= nil then 0 else math.huge
end

--- Bereinigte Liste offener Zeitalter: nur Zeitalter-IDs (alte Etappen-IDs fallen weg), ohne Doppelte, in fester
--- Reihenfolge, Startzeitalter immer dabei.
function Worlds.normalize(list: any): { string }
	local set: { [string]: boolean } = { [Worlds.startStage] = true }
	if type(list) == "table" then
		for _, id in list do
			if type(id) == "string" and stageById[id] ~= nil then
				set[id] = true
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

--- Veraltet: Glück öffnet nichts mehr. Liefert immer { startStage }.
function Worlds.reachedBy(_luck: number, _rebirths: number?): { string }
	return { Worlds.startStage }
end

--- true, wenn das Zeitalter von `portalId` (auch alte Etappen-/Ei-ID) in der Liste offener Zeitalter steht (oder die
--- Sperre aus ist). IDs ausserhalb der Zeitalter (z. B. ein späteres Event-Portal) gelten als offen.
function Worlds.isUnlocked(unlocked: { string }?, portalId: string): boolean
	if not Worlds.enabled then
		return true
	end
	if type(portalId) ~= "string" then
		return false
	end
	local age = ageOfId(portalId)
	if age == nil then
		return true -- nicht Teil des Aufstiegs
	end
	if age == Worlds.startStage then
		return true
	end
	return type(unlocked) == "table" and table.find(unlocked, age) ~= nil
end

--- Offene Zeitalter eines Profils aus profile.ageProgress (Eggs.isAgeOpen). Ohne Feld: nur das Startzeitalter.
function Worlds.unlockedInProfile(profile: any): { string }
	if not Worlds.enabled then
		return table.clone(Worlds.stageOrder)
	end
	local progress = if type(profile) == "table" and type(profile.ageProgress) == "table" then profile.ageProgress else nil
	local result: { string } = {}
	for _, age in Worlds.stageOrder do
		if Eggs.isAgeOpen(progress, age) then
			table.insert(result, age)
		end
	end
	if #result == 0 then
		table.insert(result, Worlds.startStage)
	end
	return result
end

--- true, wenn das Zeitalter von `portalId` für dieses Profil offen ist.
function Worlds.isUnlockedInProfile(profile: any, portalId: string): boolean
	return Worlds.isUnlocked(Worlds.unlockedInProfile(profile), portalId)
end

--- Erstes gesperrtes Zeitalter in der Reihenfolge (nil = alle offen).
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

--- Das Zeitalter selbst, wenn offen (nil = gesperrt). Veraltet: "höchste offene Etappe einer Welt".
function Worlds.bestStage(unlocked: { string }?, worldId: string): string?
	local age = ageOfId(worldId)
	if age == nil or stageById[age] == nil then
		return nil
	end
	return if Worlds.isUnlocked(unlocked, age) then age else nil
end

--- Offene Zeitalter in Reihenfolge.
function Worlds.unlockedWorlds(unlocked: { string }?): { string }
	local result: { string } = {}
	for _, id in Worlds.order do
		if Worlds.isUnlocked(unlocked, id) then
			table.insert(result, id)
		end
	end
	return result
end

--- Offene Zeitalter als Text für das alte Spieler-Attribut WorldsUnlocked ("Trias,Jura") und zurück.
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

--- Text mit Platzhaltern füllen: Worlds.fill(Worlds.texts.lockedLong, { portal = "Jura" }).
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

--- Kurzschild für ein gesperrtes Zeitalter ("Boss besiegen"). `rebirths` wird nicht mehr gebraucht.
function Worlds.lockedText(_portalId: string, _rebirths: number?): string
	return Worlds.texts.lockedShort
end

return Worlds
