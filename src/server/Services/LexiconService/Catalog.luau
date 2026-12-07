--!strict
--[[
	LexiconService/Catalog.luau – der feste Katalog des Dino-Lexikons und die Rechenhelfer dazu.

	Der Katalog entsteht beim Laden aus den Config-Dateien (keine Doppelpflege):
	  1. Trias, Jura, Kreide, Eiszeit: die Dinos der Portale (Config.Portals.order, Reihenfolge wie dort)
	  2. Fantasy: die Mythisch-/Secret-Fantasy-Dinos (Data.FantasyDinos, sortiert nach Portal, dann ID)
	  3. Hybrids: alle Hybride (Config.Hybrids, Reihenfolge wie dort)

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
local GameData = loadShared("Shared", "Data")

export type Entry = {
	index: number,
	id: string,
	--- "Dino", "Fantasy" oder "Hybrid".
	kind: string,
	--- "Trias", "Jura", "Kreide", "Eiszeit", "Fantasy" oder "Hybrids".
	category: string,
	--- Zeitportal (nur Dino und Fantasy), sonst nil.
	portal: string?,
	isHybrid: boolean,
	--- Anzahl Plätze dieses Eintrags (Dino: alle Varianten, Hybrid: 1).
	slots: number,
	--- Bits der Varianten, die dieser Eintrag haben kann (Hybrid: nur None).
	allowedMask: number,
}

export type Category = {
	id: string,
	displayName: string,
	first: number,
	last: number,
	entries: number,
	slots: number,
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
Catalog.FORMAT_VERSION = 2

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

local function addEntry(id: string, kind: string, category: string, portal: string?, isHybrid: boolean)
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

-- 1. Die Portale (Reihenfolge Config.Portals.order)
for _, portalId in Config.Portals.order do
	local portal = Config.Portals.byId[portalId]
	if portal then
		local category = openCategory(portal.id, portal.eraName)
		for _, dinoId in portal.dinoIds do
			if Config.Dinos.byId[dinoId] then
				addEntry(dinoId, "Dino", portal.id, portal.id, false)
			else
				warn(`[Lexicon] Dino '{dinoId}' steht in Portals, aber nicht in Dinos und fehlt im Lexikon.`)
			end
		end
		closeCategory(category)
	end
end

-- 2. Fantasy-Dinos (stabile Reihenfolge: Portal, dann ID)
do
	local portalRank: { [string]: number } = {}
	for index, portalId in Config.Portals.order do
		portalRank[portalId] = index
	end
	local fantasy: { { id: string, portal: string } } = {}
	for id, def in GameData.FantasyDinos do
		table.insert(fantasy, { id = id, portal = def.portal })
	end
	table.sort(fantasy, function(a, b)
		local ra = portalRank[a.portal] or 99
		local rb = portalRank[b.portal] or 99
		if ra ~= rb then
			return ra < rb
		end
		return a.id < b.id
	end)
	-- Fantasy-Dinos sind derzeit entfernt (Data/FantasyDinos.luau leer): dann keine leere Kategorie anzeigen.
	if #fantasy > 0 then
		local category = openCategory("Fantasy", "Fantasy-Dinos")
		for _, item in fantasy do
			addEntry(item.id, "Fantasy", "Fantasy", item.portal, false)
		end
		closeCategory(category)
	end
end

-- 3. Hybride
do
	local category = openCategory("Hybrids", "Hybride")
	for _, hybrid in Config.Hybrids.list do
		addEntry(hybrid.id, "Hybrid", "Hybrids", nil, true)
	end
	closeCategory(category)
end

Catalog.entries = entries
Catalog.byId = byId
Catalog.categories = categories
Catalog.categoryById = categoryById
Catalog.entryCount = #entries
--- Alle Plätze: Dinos × Varianten + Hybride × 1 (z. B. 124 × 7 + 50 × 1 = 918).
local totalSlots = 0
for _, entry in entries do
	totalSlots += entry.slots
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
function Catalog.computeProgress(masks: { number }): Progress
	local totalFound = 0
	local totalEntriesFound = 0
	local categoryCounts: { [string]: Count } = {}

	for _, category in categories do
		local found = 0
		local entriesFound = 0
		for index = category.first, category.last do
			local mask = masks[index] or 0
			if mask ~= 0 then
				entriesFound += 1
				found += popcount[mask] or 0
			end
		end
		categoryCounts[category.id] = {
			found = found,
			total = category.slots,
			percent = percentOf(found, category.slots),
			entriesFound = entriesFound,
			entries = category.entries,
		}
		totalFound += found
		totalEntriesFound += entriesFound
	end

	local variantCounts: { [string]: VariantCount } = {}
	for index, variantId in variantIds do
		local bit = bit32.lshift(1, index - 1)
		local found = 0
		local total = 0
		for entryIndex, entry in entries do
			-- Nur Einträge, die diese Variante haben können (Hybride nur bei None).
			if bit32.btest(entry.allowedMask, bit) then
				total += 1
				local mask = masks[entryIndex] or 0
				if mask ~= 0 and bit32.btest(mask, bit) then
					found += 1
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
			total = Catalog.slotCount,
			percent = percentOf(totalFound, Catalog.slotCount),
			entriesFound = totalEntriesFound,
			entries = #entries,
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
		}
	end
	publicCatalog = {
		version = Catalog.FORMAT_VERSION,
		variants = table.clone(variantIds),
		categories = publicCategories,
		entries = publicEntries,
		entryCount = #entries,
		slotCount = Catalog.slotCount,
	}
	return publicCatalog
end

return Catalog
