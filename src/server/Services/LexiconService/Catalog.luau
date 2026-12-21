--!strict
--[[
	LexiconService/Catalog.luau – der feste Katalog des Dino-Lexikons und die Rechenhelfer dazu.

	Der Katalog entsteht beim Laden aus den Config-Dateien (keine Doppelpflege):
	  1. Trias, Jura, Kreide, Eiszeit: die Dinos der Portale (Config.Portals.order, Reihenfolge wie dort)
	  2. Hybrids: alle Hybride (Config.Hybrids, Reihenfolge wie dort)
	  3. Ruheständler (Eier 09.12.2026): die Arten ohne Ei (Config/Eggs.luau Eggs.isRetired, Liste
	     Eggs.retiredDinos) in der Reihenfolge von Config.Dinos, Kategorie = ihr Zeitalter (Dinos.luau `portal`),
	     Feld `retired = true`. Sie stehen am ENDE des Katalogs, damit die Nummern der zählenden Einträge lückenlos
	     bleiben (erst alle Arten mit Ei, dann die Hybride).
	     Nachtrag 09.12.2026 (Entscheid des Nutzers): Alle 124 Arten liegen in einem Ei, Eggs.retiredDinos ist leer.
	     Block 3 ist damit leer; er bleibt als Haken, falls später eine Art ihr Ei verliert.
	(Fehler-Runde C, docs/ABGLEICH.md V4: die Fantasy-Kategorie ist entfernt, Mythisch/Secret sind echte Dinos.)

	Zählen (Eier statt Packs, 09.12.2026, Designer-Entscheid): Die Gesamtzahl sind die Arten mit Ei (je
	7 Varianten-Plätze) und die Hybride (1 Platz). Seit dem Nachtrag (alle 124 Arten mit Ei):
	174 Einträge, 918 Plätze, wie vor den Eiern; seit den Hybriden 51-100 (14.12.2026) 224 Einträge, 968 Plätze;
	seit 101-150 (19.12.2026) 274 Einträge, 1018 Plätze. Ein Ruheständler zählt nur, wenn
	man ihn hat (irgendeine Variante im Lexikon): dann zählt er als Eintrag, und seine GEFUNDENEN Varianten zählen
	als Plätze (gefunden = gesamt, er wird nie mehr gezogen; so bleibt 100 % erreichbar und sinkt nie).
	Kategorie-Felder first/last/entries/slots beschreiben nur den Block der zählenden Einträge (ohne Ruheständler);
	retiredEntries = Ruheständler dieser Kategorie im Katalog.

	Jeder Eintrag hat einen festen Index (1..N, in genau dieser Reihenfolge) und bis zu 7 Varianten-Plätze.
	Der Zustand eines Eintrags ist eine Maske (0..127): Bit k-1 gehört zur k-ten Variante in
	Config.Variants.list (None = Bit 0, Gold = Bit 1, ... Rainbow = Bit 6).

	Hybride haben nur EINEN Platz (Variante None): Das Labor erzeugt sie immer ohne Variante
	(Config.Lab result.variant = "None", Designregel). Würden sie 7 Plätze zählen, blieben 300 Plätze für
	immer leer und 100 % wären unmöglich (docs/balancing.md 13.2, Befund 3). Findet sich in einem Profil
	trotzdem eine andere Variante eines Hybrids (alter Stand), zählt sie als dieser eine Platz.

	Dieses Modul ist reine Rechnung und kennt keine Spieler.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadShared(...: string): any
	local node: Instance = ReplicatedStorage
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Config = loadShared("Shared", "Config")
-- Eier statt Packs (09.12.2026): Eggs.isRetired (Eggs.luau lädt nichts, keine Kreis-Abhängigkeit)
local Eggs = loadShared("Shared", "Config", "Eggs")

export type Entry = {
	index: number,
	id: string,
	--- "Dino" oder "Hybrid".
	kind: string,
	--- "Trias", "Jura", "Kreide", "Eiszeit" oder "Hybrids".
	category: string,
	--- Zeitportal (nur Dino), sonst nil.
	portal: string?,
	isHybrid: boolean,
	--- Anzahl Plätze dieses Eintrags (Dino: alle Varianten, Hybrid: 1).
	slots: number,
	--- Bits der Varianten, die dieser Eintrag haben kann (Hybrid: nur None).
	allowedMask: number,
	--- Eier 09.12.2026: true = Art ohne Ei (zählt nur, wenn gefunden; steht am Ende des Katalogs).
	retired: boolean,
}

export type Category = {
	id: string,
	displayName: string,
	--- Bereich der zählenden Einträge (ohne Ruheständler)
	first: number,
	last: number,
	entries: number,
	slots: number,
	--- Eier 09.12.2026: Ruheständler dieser Kategorie (am Ende des Katalogs)
	retiredEntries: number,
}

export type Count = {
	found: number,
	total: number,
	percent: number,
	entriesFound: number,
	entries: number,
}

export type VariantCount = {
	found: number,
	total: number,
	percent: number,
}

export type Progress = {
	total: Count,
	categories: { [string]: Count },
	variants: { [string]: VariantCount },
}

local Catalog = {}

--- Version des Katalog-Formats (der Client kann damit einen Zwischenspeicher prüfen).
--- 2: Hybride haben nur 1 Platz (Feld `slots` je Eintrag).
--- 3 (Eier 09.12.2026): Feld `retired` je Eintrag, Ruheständler am Ende, Kategorie-Feld `retiredEntries`,
---   Katalog-Felder `countedEntries` / `retiredCount`; slotCount ohne Ruheständler.
Catalog.FORMAT_VERSION = 3

---------------------------------------------------------------------------
-- Varianten und Bits
---------------------------------------------------------------------------

local variantIds: { string } = {}
local variantBit: { [string]: number } = {}
for index, variant in Config.Variants.list do
	variantIds[index] = variant.id
	variantBit[variant.id] = bit32.lshift(1, index - 1)
end
assert(#variantIds >= 1 and #variantIds <= 8, "[Lexicon] Es sind 1 bis 8 Varianten möglich (eine Maske passt in ein Byte).")

Catalog.variantIds = variantIds
Catalog.variantBit = variantBit

local variantCount = #variantIds
--- Maske mit allen Varianten (Dinos).
local fullMask = bit32.lshift(1, variantCount) - 1
--- Maske nur mit der Variante None (Hybride). Fehlt None in der Config, gilt die erste Variante.
local hybridMask = variantBit["None"] or 1

--- Anzahl gesetzter Bits je Maske 0..255.
local popcount: { [number]: number } = {}
for mask = 0, 255 do
	local count = 0
	local rest = mask
	while rest > 0 do
		count += rest % 2
		rest = bit32.rshift(rest, 1)
	end
	popcount[mask] = count
end

---------------------------------------------------------------------------
-- Katalog aufbauen
---------------------------------------------------------------------------

local entries: { Entry } = {}
local byId: { [string]: Entry } = {}
local categories: { Category } = {}
local categoryById: { [string]: Category } = {}

local function addEntry(id: string, kind: string, category: string, portal: string?, isHybrid: boolean, retired: boolean?)
	if byId[id] then
		warn(`[Lexicon] ID '{id}' kommt im Katalog doppelt vor und wird übersprungen.`)
		return
	end
	local entry: Entry = {
		index = #entries + 1,
		id = id,
		kind = kind,
		category = category,
		portal = portal,
		isHybrid = isHybrid,
		slots = if isHybrid then 1 else variantCount,
		allowedMask = if isHybrid then hybridMask else fullMask,
		retired = retired == true,
	}
	table.insert(entries, entry)
	byId[id] = entry
end

local function openCategory(id: string, displayName: string): Category
	local category: Category = {
		id = id,
		displayName = displayName,
		first = #entries + 1,
		last = #entries,
		entries = 0,
		slots = 0,
		retiredEntries = 0,
	}
	table.insert(categories, category)
	categoryById[id] = category
	return category
end

local function closeCategory(category: Category)
	category.last = #entries
	category.entries = category.last - category.first + 1
	local slots = 0
	for index = category.first, category.last do
		slots += entries[index].slots
	end
	category.slots = slots
end

local function isRetired(dinoId: string): boolean
	local ok, result = pcall(Eggs.isRetired, dinoId)
	return ok and result == true
end

-- 1. Die Portale (Reihenfolge Config.Portals.order). Seit 09.12.2026 stehen dort nur Arten mit Ei (alle 124).
for _, portalId in Config.Portals.order do
	local portal = Config.Portals.byId[portalId]
	if portal then
		local category = openCategory(portal.id, portal.eraName)
		for _, dinoId in portal.dinoIds do
			if Config.Dinos.byId[dinoId] == nil then
				warn(`[Lexicon] Dino '{dinoId}' steht in Portals, aber nicht in Dinos und fehlt im Lexikon.`)
			elseif isRetired(dinoId) then
				-- kommt unten als Ruheständler (Block 3)
				warn(`[Lexicon] Dino '{dinoId}' hat kein Ei, steht aber in Portals; zählt als Ruheständler.`)
			else
				addEntry(dinoId, "Dino", portal.id, portal.id, false)
			end
		end
		closeCategory(category)
	end
end

-- Fehler-Runde C (docs/ABGLEICH.md V4): Die Kategorie "Fantasy" (Data.FantasyDinos) ist entfernt.

-- 2. Hybride
do
	local category = openCategory("Hybrids", "Hybrids")
	for _, hybrid in Config.Hybrids.list do
		addEntry(hybrid.id, "Hybrid", "Hybrids", nil, true)
	end
	closeCategory(category)
end

-- 3. Ruheständler (Eier 09.12.2026): Arten ohne Ei am Ende, Kategorie = ihr Zeitalter. Zählen nur, wenn gefunden.
local countedEntries = #entries
for _, dino in Config.Dinos.list do
	if byId[dino.id] == nil then
		local category = categoryById[dino.portal]
		if category == nil then
			warn(`[Lexicon] Dino '{dino.id}': Zeitalter '{dino.portal}' fehlt in Portals.order, nicht im Lexikon.`)
		elseif isRetired(dino.id) then
			addEntry(dino.id, "Dino", dino.portal, dino.portal, false, true)
			category.retiredEntries += 1
		else
			warn(`[Lexicon] Dino '{dino.id}' hat ein Ei, steht aber in keinem Portal (Portals.dinoIds); fehlt im Lexikon.`)
		end
	end
end

Catalog.entries = entries
Catalog.byId = byId
Catalog.categories = categories
Catalog.categoryById = categoryById
--- Alle Katalog-Einträge inkl. Ruheständler (Länge der Masken, 274 seit 19.12.2026).
Catalog.entryCount = #entries
--- Zählende Einträge ohne Ruheständler (Eier 09.12.2026, Nachtrag: 124 Arten mit Ei + 150 Hybride = 274, seit 19.12.2026).
Catalog.countedEntries = countedEntries
--- Ruheständler im Katalog (Eggs.retiredDinos; seit dem Nachtrag 09.12.2026: 0).
Catalog.retiredCount = #entries - countedEntries
--- Feste Plätze ohne Ruheständler: Arten mit Ei × Varianten + Hybride × 1 (Nachtrag 09.12.2026:
--- 124 × 7 + 50 × 1 = 918, wie vor den Eiern; seit 19.12.2026 mit 150 Hybriden 124 × 7 + 150 × 1 = 1018). Gefundene Ruheständler kommen je Spieler dazu (Catalog.computeProgress).
local totalSlots = 0
for _, entry in entries do
	if not entry.retired then
		totalSlots += entry.slots
	end
end
Catalog.slotCount = totalSlots

---------------------------------------------------------------------------
-- Masken aus dem Profil
---------------------------------------------------------------------------

--- Liest das Lexikon eines Profils (profile.lexicon) und liefert eine Liste von Masken, eine pro Katalog-Eintrag.
--- Unbekannte IDs und unbekannte Varianten im Profil werden ignoriert.
function Catalog.computeMasks(lexicon: any): { number }
	local masks: { number } = table.create(#entries, 0)
	if type(lexicon) ~= "table" then
		return masks
	end
	local dinoBook = lexicon.dinos
	local hybridBook = lexicon.hybrids
	for index, entry in entries do
		local book = if entry.isHybrid then hybridBook else dinoBook
		local row = if type(book) == "table" then book[entry.id] else nil
		if type(row) == "table" then
			local mask = 0
			for variantId, found in row do
				if found == true then
					local bit = variantBit[variantId]
					if bit then
						mask = bit32.bor(mask, bit)
					end
				end
			end
			if entry.slots == 1 then
				-- Ein-Platz-Eintrag (Hybrid): irgendeine gefundene Variante füllt den einen Platz.
				mask = if mask ~= 0 then entry.allowedMask else 0
			else
				mask = bit32.band(mask, entry.allowedMask)
			end
			masks[index] = mask
		end
	end
	return masks
end

local function percentOf(found: number, total: number): number
	if total <= 0 then
		return 0
	end
	if found >= total then
		return 100
	end
	-- Eine Nachkommastelle, abgerundet: 99,96 % zeigt 99,9 und nie 100.
	return math.floor(found / total * 1000) / 10
end

--- Fortschritt gesamt, je Kategorie und je Variante.
--- Eier 09.12.2026: Ruheständler (entry.retired) zählen nur, wenn gefunden: dann +1 Eintrag (gefunden und gesamt)
--- und je gefundener Variante +1 Platz (gefunden und gesamt). Nicht gefundene Ruheständler zählen gar nicht.
function Catalog.computeProgress(masks: { number }): Progress
	local totalFound = 0
	local totalSlots = 0
	local totalEntriesFound = 0
	local totalEntries = 0
	local categoryCounts: { [string]: Count } = {}
	local rows: { [string]: { found: number, total: number, entriesFound: number, entries: number } } = {}

	for _, category in categories do
		rows[category.id] = { found = 0, total = 0, entriesFound = 0, entries = 0 }
	end
	for index, entry in entries do
		local row = rows[entry.category]
		if row then
			local mask = masks[index] or 0
			local bits = if mask ~= 0 then popcount[mask] or 0 else 0
			if entry.retired then
				if mask ~= 0 then
					row.found += bits
					row.total += bits
					row.entriesFound += 1
					row.entries += 1
				end
			else
				row.total += entry.slots
				row.entries += 1
				if mask ~= 0 then
					row.found += bits
					row.entriesFound += 1
				end
			end
		end
	end
	for _, category in categories do
		local row = rows[category.id]
		categoryCounts[category.id] = {
			found = row.found,
			total = row.total,
			percent = percentOf(row.found, row.total),
			entriesFound = row.entriesFound,
			entries = row.entries,
		}
		totalFound += row.found
		totalSlots += row.total
		totalEntriesFound += row.entriesFound
		totalEntries += row.entries
	end

	local variantCounts: { [string]: VariantCount } = {}
	for index, variantId in variantIds do
		local bit = bit32.lshift(1, index - 1)
		local found = 0
		local total = 0
		for entryIndex, entry in entries do
			-- Nur Einträge, die diese Variante haben können (Hybride nur bei None).
			if bit32.btest(entry.allowedMask, bit) then
				local mask = masks[entryIndex] or 0
				local has = mask ~= 0 and bit32.btest(mask, bit)
				-- Ruheständler: nur gefundene Varianten zählen (Eier 09.12.2026)
				if not entry.retired or has then
					total += 1
					if has then
						found += 1
					end
				end
			end
		end
		variantCounts[variantId] = {
			found = found,
			total = total,
			percent = percentOf(found, total),
		}
	end

	return {
		total = {
			found = totalFound,
			total = totalSlots,
			percent = percentOf(totalFound, totalSlots),
			entriesFound = totalEntriesFound,
			entries = totalEntries,
		},
		categories = categoryCounts,
		variants = variantCounts,
	}
end

--- Packt die Masken in einen Puffer (1 Byte pro Eintrag, Reihenfolge = Katalog).
function Catalog.encode(masks: { number }): buffer
	local count = #entries
	local packed = buffer.create(count)
	for index = 1, count do
		buffer.writeu8(packed, index - 1, masks[index] or 0)
	end
	return packed
end

---------------------------------------------------------------------------
-- Öffentlicher Katalog (für den Client, einmal gebaut)
---------------------------------------------------------------------------

local publicCatalog: any = nil

--- Der Katalog, wie ihn der Client bekommt. Enthält bewusst NUR ID, Art, Kategorie und Zeitportal:
--- keine Namen, keine Seltenheit, keine Werte (das sind die Details, die erst nach dem Fund gezeigt werden).
--- Eier 09.12.2026: `retired = true` bei Arten ohne Ei (der Client zeigt sie nur, wenn gefunden).
function Catalog.getPublic(): any
	if publicCatalog then
		return publicCatalog
	end
	local publicEntries = {}
	for index, entry in entries do
		publicEntries[index] = {
			id = entry.id,
			kind = entry.kind,
			category = entry.category,
			portal = entry.portal,
			--- Plätze des Eintrags: 1 = nur Variante None (Hybrid), sonst alle Varianten.
			slots = entry.slots,
			--- Eier 09.12.2026: Art ohne Ei (nur anzeigen und zählen, wenn gefunden), sonst nil
			retired = if entry.retired then true else nil,
		}
	end
	local publicCategories = {}
	for index, category in categories do
		publicCategories[index] = {
			id = category.id,
			displayName = category.displayName,
			first = category.first,
			last = category.last,
			entries = category.entries,
			slots = category.slots,
			retiredEntries = category.retiredEntries,
		}
	end
	publicCatalog = {
		version = Catalog.FORMAT_VERSION,
		variants = table.clone(variantIds),
		categories = publicCategories,
		entries = publicEntries,
		--- alle Einträge inkl. Ruheständler (Länge der Masken)
		entryCount = #entries,
		--- Plätze ohne Ruheständler (gefundene Ruheständler kommen im Fortschritt dazu)
		slotCount = Catalog.slotCount,
		--- Eier 09.12.2026: zählende Einträge (ohne Ruheständler) und Anzahl Ruheständler
		countedEntries = Catalog.countedEntries,
		retiredCount = Catalog.retiredCount,
	}
	return publicCatalog
end

return Catalog
