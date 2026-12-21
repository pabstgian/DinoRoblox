--!strict
--[[
	LexiconService – Dino-Lexikon (Sammelbuch), Server-Seite.

	Was der Dienst tut:
	- Er liefert dem Client die Sammlung: einen festen Katalog (274 Einträge: 124 Dinos × 7 Varianten
	  + 150 Hybride × 1 Platz, nur Variante None = 1018 Plätze, Stand 19.12.2026; Hybride haben nie eine Variante) und je Spieler eine kompakte Fund-Karte (1 Byte pro Eintrag, ein Bit pro Variante) samt Fortschritt in %.
	  Eier statt Packs (09.12.2026): Gezählt werden die Arten mit Ei und die Hybride (50, seit 14.12.2026 100, seit 19.12.2026 150). Seit dem Nachtrag
	  09.12.2026 liegen alle 124 Arten in einem Ei (174 Einträge, 918 Plätze). Arten ohne Ei (Config/Eggs.luau
	  retiredDinos, zurzeit keine) stünden am Ende des Katalogs (`retired = true`) und zählten nur, wenn der
	  Spieler sie gefunden hat (Details: Catalog.luau, docs/systeme/Lexicon.md).
	- Er merkt, wenn ein Spieler etwas Neues ins Lexikon bekommt (Ziehen, Labor, Handel ...), und schickt
	  das Ereignis "Neu im Lexikon!" an genau diesen Client.

	Der Dienst SCHREIBT NICHTS. Eingetragen wird das Lexikon vom Spielstand-Dienst selbst
	(Data.addDino / Data.markLexicon, auch beim Handel). Hier wird nur gelesen und verglichen.

	Remotes (System "Lexicon"), Details in docs/systeme/Lexicon.md:
	  Func  GetCatalog    () -> Katalog (statisch, ohne Namen/Seltenheit/Werte)
	  Func  GetCollection () -> { masks = buffer, progress = {...} }
	  Event NewEntry      Server -> Client: { message, entries = {...}, progress }

	Server-API (für andere Dienste und UI-Vorbereitung):
	  LexiconService.getEntries(player): { EntryState }?
	  LexiconService.getProgress(player): Progress?
	  LexiconService.isFound(player, id, variant?): boolean
	  LexiconService.getCatalog(): Katalog
	  LexiconService.NewEntry:Connect(fn(player, added))
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function loadModule(root: Instance, ...: string): any
	local node: Instance = root
	for _, name in { ... } do
		node = node:WaitForChild(name)
	end
	return (require :: any)(node)
end

local Net = loadModule(ReplicatedStorage, "Shared", "Net")
local Data = loadModule(ServerScriptService, "Server", "Data")
local Catalog = require(script.Catalog)

---------------------------------------------------------------------------
-- Einstellungen (Standardwerte, hier änderbar)
---------------------------------------------------------------------------

local SETTINGS = {
	--- Text der Meldung beim Neu-Eintrag.
	message = "New in the index!",
	--- Änderungen des Profils werden so lange gesammelt (Sekunden), dann wird einmal verglichen.
	--- Dreifach-Ziehen und Handel ergeben so ein einziges Ereignis.
	checkDelaySeconds = 0.25,
	--- Erlaubte Anfragen pro Sekunde und Spieler (Burst = das Doppelte).
	rateGetCatalog = 0.5,
	rateGetCollection = 1,
	--- So lange wartet GetCollection höchstens auf das Laden des Profils.
	profileWaitSeconds = 10,
}

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

export type EntryState = {
	index: number,
	id: string,
	kind: string,
	category: string,
	portal: string?,
	found: boolean,
	mask: number,
	variants: { [string]: boolean },
	--- Eier 09.12.2026: Art ohne Ei (zählt nur, wenn gefunden)
	retired: boolean,
}

export type AddedEntry = {
	index: number,
	id: string,
	kind: string,
	category: string,
	variant: string,
	--- true bei der ersten gefundenen Variante eines Eintrags (der Eintrag ist neu), sonst nur eine neue Variante.
	isNewEntry: boolean,
}

type PlayerState = {
	--- Zuletzt gemeldeter Stand (eine Maske pro Katalog-Eintrag).
	masks: { number },
	scheduled: boolean,
}

---------------------------------------------------------------------------
-- Kleines Signal (nur für andere Server-Dienste)
---------------------------------------------------------------------------

local function newSignal(): any
	local handlers: { { fn: (...any) -> () } } = {}
	local signal: any = {}
	function signal:Connect(fn: (...any) -> ())
		local entry = { fn = fn }
		table.insert(handlers, entry)
		return {
			Disconnect = function()
				local at = table.find(handlers, entry)
				if at then
					table.remove(handlers, at)
				end
			end,
		}
	end
	function signal:Fire(...: any)
		for _, entry in table.clone(handlers) do
			task.spawn(entry.fn, ...)
		end
	end
	return signal
end

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local LexiconService: any = {}

--- Signal (player, added: { AddedEntry }) – für andere Server-Dienste (z. B. Erfolge, später).
LexiconService.NewEntry = newSignal()

local states: { [Player]: PlayerState } = {}
local newEntryRemote: RemoteEvent
local getCatalogRemote: RemoteFunction
local getCollectionRemote: RemoteFunction

--- Legt den Ausgangsstand an (still, ohne Ereignis). nil, solange das Profil nicht geladen ist.
local function ensureState(player: Player): PlayerState?
	local existing = states[player]
	if existing then
		return existing
	end
	local profile = Data.getProfile(player)
	if not profile then
		return nil
	end
	local state: PlayerState = {
		masks = Catalog.computeMasks(profile.lexicon),
		scheduled = false,
	}
	states[player] = state
	return state
end

--- Vergleicht den aktuellen Stand mit dem zuletzt gemeldeten und meldet Neues.
local function check(player: Player)
	local state = states[player]
	if not state then
		return
	end
	local profile = Data.getProfile(player)
	if not profile then
		return
	end

	local newMasks = Catalog.computeMasks(profile.lexicon)
	local oldMasks = state.masks
	local added: { AddedEntry } = {}

	for index = 1, #newMasks do
		local newMask = newMasks[index]
		local oldMask = oldMasks[index] or 0
		if newMask ~= oldMask then
			local fresh = bit32.band(newMask, bit32.bnot(oldMask))
			if fresh ~= 0 then
				local entry = Catalog.entries[index]
				local flagged = false
				for variantIndex, variantId in Catalog.variantIds do
					if bit32.btest(fresh, bit32.lshift(1, variantIndex - 1)) then
						local isNewEntry = oldMask == 0 and not flagged
						flagged = flagged or isNewEntry
						table.insert(added, {
							index = index,
							id = entry.id,
							kind = entry.kind,
							category = entry.category,
							variant = variantId,
							isNewEntry = isNewEntry,
						})
					end
				end
			end
		end
	end

	-- Auch ohne Neues den Stand übernehmen (das Lexikon schrumpft nie, aber so bleibt es immer gleich).
	state.masks = newMasks

	if #added == 0 then
		return
	end

	newEntryRemote:FireClient(player, {
		message = SETTINGS.message,
		entries = added,
		progress = Catalog.computeProgress(newMasks),
	})
	LexiconService.NewEntry:Fire(player, added)
end

--- Plant einen Vergleich in einem Moment (mehrere Änderungen = ein Vergleich).
local function scheduleCheck(player: Player)
	local state = states[player]
	if not state then
		-- Gerade erst angelegt: Der Ausgangsstand enthält die Änderung schon, es gibt nichts zu melden.
		ensureState(player)
		return
	end
	if state.scheduled then
		return
	end
	state.scheduled = true
	task.delay(SETTINGS.checkDelaySeconds, function()
		state.scheduled = false
		if states[player] ~= state then
			return
		end
		local ok, err = pcall(check, player)
		if not ok then
			warn(`[Lexicon] Vergleich für {player.Name} fehlgeschlagen: {err}`)
		end
	end)
end

---------------------------------------------------------------------------
-- Server-API
---------------------------------------------------------------------------

--- Der Katalog (gleich für alle Spieler).
function LexiconService.getCatalog(): any
	return Catalog.getPublic()
end

--- Alle Einträge mit Fund-Zustand des Spielers, in Katalog-Reihenfolge. nil, wenn das Profil nicht geladen ist.
--- Liest direkt aus dem Profil (immer aktuell).
function LexiconService.getEntries(player: Player): { EntryState }?
	local profile = Data.getProfile(player)
	if not profile then
		return nil
	end
	local masks = Catalog.computeMasks(profile.lexicon)
	local result: { EntryState } = {}
	for index, entry in Catalog.entries do
		local mask = masks[index] or 0
		local variants: { [string]: boolean } = {}
		for variantIndex, variantId in Catalog.variantIds do
			if bit32.btest(mask, bit32.lshift(1, variantIndex - 1)) then
				variants[variantId] = true
			end
		end
		result[index] = {
			index = index,
			id = entry.id,
			kind = entry.kind,
			category = entry.category,
			portal = entry.portal,
			found = mask ~= 0,
			mask = mask,
			variants = variants,
			retired = entry.retired,
		}
	end
	return result
end

--- Fortschritt (gesamt, je Kategorie, je Variante). nil, wenn das Profil nicht geladen ist.
function LexiconService.getProgress(player: Player): Catalog.Progress?
	local profile = Data.getProfile(player)
	if not profile then
		return nil
	end
	return Catalog.computeProgress(Catalog.computeMasks(profile.lexicon))
end

--- true, wenn der Spieler den Eintrag gefunden hat. Ohne `variant`: irgendeine Variante.
function LexiconService.isFound(player: Player, id: string, variant: string?): boolean
	local entry = Catalog.byId[id]
	local profile = Data.getProfile(player)
	if not entry or not profile then
		return false
	end
	local book = if entry.isHybrid then profile.lexicon.hybrids else profile.lexicon.dinos
	local row = book[id]
	if type(row) ~= "table" then
		return false
	end
	if variant ~= nil then
		return row[variant] == true
	end
	for variantId in Catalog.variantBit do
		if row[variantId] == true then
			return true
		end
	end
	return false
end

--- Das, was der Client mit GetCollection bekommt. Benutzt den zuletzt gemeldeten Stand, damit Antwort
--- und NewEntry-Ereignisse zusammenpassen (ein Eintrag kommt nie zweimal als "neu").
function LexiconService.getSnapshot(player: Player): any?
	local profile = Data.getProfile(player) or Data.waitForProfile(player, SETTINGS.profileWaitSeconds)
	if not profile then
		return nil
	end
	local state = ensureState(player)
	if not state then
		return nil
	end
	-- 20.12.2026: gefundene Drachen (Ei-Vorschau der Drachenwelt); sie zählen nicht zum Lexikon-Fortschritt
	local dragons: { string } = {}
	local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
	if Dragons.live then
		for id in profile.lexicon.dinos do
			if Dragons.dinoOf(id) ~= nil then
				table.insert(dragons, id)
			end
		end
	end
	return {
		dragons = dragons,
		masks = Catalog.encode(state.masks),
		progress = Catalog.computeProgress(state.masks),
	}
end

---------------------------------------------------------------------------
-- Dienst
---------------------------------------------------------------------------

function LexiconService:Init()
	newEntryRemote = Net.event("Lexicon", "NewEntry")
	getCatalogRemote = Net.func("Lexicon", "GetCatalog")
	getCollectionRemote = Net.func("Lexicon", "GetCollection")

	-- Der Client darf nur lesen. Keine Parameter, nichts, was er verfälschen könnte.
	getCatalogRemote.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "Lexicon.GetCatalog", SETTINGS.rateGetCatalog) then
			return nil
		end
		return Catalog.getPublic()
	end

	getCollectionRemote.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "Lexicon.GetCollection", SETTINGS.rateGetCollection) then
			return nil
		end
		local ok, result = pcall(LexiconService.getSnapshot, player)
		if not ok then
			warn(`[Lexicon] GetCollection für {player.Name} fehlgeschlagen: {result}`)
			return nil
		end
		return result
	end
end

function LexiconService:Start()
	Data.ProfileLoaded:Connect(function(player: Player)
		ensureState(player)
	end)

	Data.ProfileChanged:Connect(function(player: Player, what: string)
		-- "dinos": Ziehen, Labor, Verkauf. "trade": Handel. "lexicon": direkter Eintrag.
		if what == "dinos" or what == "trade" or what == "lexicon" then
			scheduleCheck(player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)

	-- Spieler, deren Profil schon geladen ist, bevor dieser Dienst startet.
	for _, player in Players:GetPlayers() do
		ensureState(player)
	end

	print(
		`[Lexicon] bereit: {Catalog.countedEntries} Einträge, {Catalog.slotCount} Plätze (+ {Catalog.retiredCount} Ruheständler, zählen nur gefunden).`
	)
end

return LexiconService
