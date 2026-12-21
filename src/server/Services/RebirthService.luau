--!strict
--[[
	RebirthService – Rebirth für das ganze Konto und Welten-Aufstieg (Designer-Entscheid 07.12.2026).

	Der SERVER entscheidet alles. Der Client zeigt nur an und schickt Wünsche (Request).
	Konfig: src/shared/Config/Rebirth.luau (Preis, Faktor, Trophäen, Texte) und src/shared/Config/Worlds.luau
	(Welten, Etappen und Glück-Schwellen). Doku: docs/systeme/Rebirth.md.

	Zeitalter (Eier statt Packs 09.12.2026, ersetzt Welten und Etappen mit Glücks-Schwellen):
	- Ein Zeitalter öffnet sich über Trainer und Boss (AgeService, profile.ageProgress, docs/systeme/Trainer.md),
	  NICHT mehr über Glück. checkWorlds schaltet nichts mehr frei, es setzt nur die Attribute neu.
	- Nach einem Rebirth ruft der Dienst AgeService.resetRun (Attribute neu, Teleport nach Trias). ageProgress
	  leert Data.rebirth im selben unteilbaren Schritt.
	- WorldsUnlocked (Attribut) = offene Zeitalter ("Trias,Jura"), WorldLuck = dauerhaftes Glück (nur Anzeige).

	Rebirth (RebirthService.rebirth):
	- Bedingungen: Glück-Deckel erreicht (Siege und Züge, Luck.isCapReached), Preis bezahlbar. Eier statt Packs
	  09.12.2026: KEIN Zeitalter nötig (Rebirth.requiredWorld = ""); ist es gesetzt, zählt Eggs.isAgeOpen.
	- Abgelehnt während Kampf, Handel (auch vorbereitet) und Ziehung/Auto Open (klare Meldung).
	- mega fast-paced 08.12.2026: EIN Druck. Remote Request führt sofort aus (kein Halten, kein zweiter Dialog,
	  kein Token mehr). Schutz gegen Doppelklick/Spam: Rate-Limit 1/s, Sperre pro Spieler (busy), Mindestabstand
	  Rebirth.confirm.cooldownSeconds nach einem Rebirth und expectedCount im Profil-Schritt (stale).
	- Ausführung OHNE Warten: alle Prüfungen und Data.rebirth (ein unteilbarer ProfileOps-Schritt) laufen im selben
	  Thread-Abschnitt. Scheitert etwas, ist nichts geändert. Danach sofort speichern (Data.saveNow im eigenen Thread).
	- Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md): ALLE Dinos und Hybride bleiben (Team, Pets, Park, Favoriten);
	  nur ihr Level fällt auf 1 (XP 0). Münzen auf 0, Fossilien minus Preis, Trainer/Bosse zurück (Trias). Das
	  erspielte Glück beginnt mit dem Start-Glück (Luck.startLuckFor, Rebirth.luckBonus). Pet-, Team- und
	  Inventar-Anzeigen rechnen über Data.ProfileChanged ("dinos", "companions", "team") neu.
	- Briefkasten (profile.mailbox) bleibt. Keine Rückgabe von Gratis-Dinos mehr (sie sind ja noch da).
	- Vorschau "Vorher -> Nachher" im Zustand (State.preview), Fortschritt (State.progress), Bestätigungs-Texte
	  (State.confirm). Überspringen mit Robux (Remote Skip, Produkt RebirthFill): füllt das Glück bis zum Deckel
	  (RebirthService.fillLuck im Kauf-Grant), der Fossilien-Preis bleibt.
	- Gesperrt zusätzlich während eines offenen Robux-Kauf-Fensters (MonetizationService.isPurchasing, "buying").

	Öffentliche Funktionen (Vertrag docs/SCHNITTSTELLEN.md, "Ergänzungen Rebirth (07.12.2026)"):
	  RebirthService.canRebirth(player): (boolean, string?)         Code aus Rebirth.messages
	  RebirthService.rebirth(player): (boolean, string?, { ... }?)  ohne Bestätigung (nur Server, z. B. Admin/Test)
	  RebirthService.getState(player): { ... }?                     wie Remote Rebirth.State
	  RebirthService.isPortalUnlocked(player, portalId): boolean    Zeitalter offen (profile.ageProgress)
	  RebirthService.getUnlockedPortals(player): { string }         offene Zeitalter
	  RebirthService.getWorldLuck(player): number                   dauerhaftes Glück (nur Anzeige)
	  RebirthService.checkWorlds(player)                            veraltet: Attribute und Zustand neu
	  RebirthService.fillLuck(player): (boolean, string?)           Welle E: Glück bis zum Deckel (Kauf-Grant)
	  RebirthService.canFill(player): (boolean, string?)            Welle E: ob Überspringen etwas bringt

	Traits (Welle D 08.12.2026, Config/Traits.luau, docs/systeme/Traits.md):
	- Beim Rebirth würfelt der Server 3 Traits (Traits.rollOffer) und speichert sie im selben unteilbaren Schritt
	  (profile.rebirth.pendingTraitOffer). Rejoin/Neu-Laden würfelt NICHT neu.
	- Der Spieler wählt eine Karte (Remote ChooseTrait: Index + ID, die er gesehen hat). Ohne Wahl bleibt das
	  Angebot offen; der NÄCHSTE Rebirth ist bis dahin gesperrt (Code "traitPending").
	- Nachholen: Rebirths ohne Wahl (rebirth.traitPicks < count, z. B. alte Spielstände) bekommen beim Laden und
	  nach jeder Wahl ein neues Angebot, eins nach dem anderen.
	- Wirkungen liest jeder Dienst selbst über Traits.forProfile(profile) (ProfileChanged "traits" nach der Wahl).

	Remotes (System "Rebirth", über Shared.Net): State (S->C), GetState (Func), Request (Func, mega fast-paced
	08.12.2026; ersetzt Prepare/Confirm), Done (S->C), WorldUnlocked (S->C, seit 09.12.2026 nicht mehr gesendet),
	ChooseTrait (Func, Welle D),
	Skip (Func, Welle E: Robux-Kauf "Überspringen" starten), RerollTraits (Func, Welle E: Neu würfeln).
	Spieler-Attribute: Rebirths, RebirthFactor, WorldsUnlocked (Zeitalter-IDs), WorldLuck, RebirthReady (Bedingungen
	erfüllt, für den leuchtenden HUD-Knopf "Rebirth bereit!").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Config: any = require(ConfigFolder :: ModuleScript)
-- Nicht in Config/init.luau eingetragen (Ordnerregel): direkt laden.
local Rebirth: any = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Worlds: any = require(ConfigFolder:WaitForChild("Worlds") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Traits
local Traits: any = require(ConfigFolder:WaitForChild("Traits") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
-- Spielstand-Dienst. Startet sich beim ersten require selbst.
local Data: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)
local ProfileOps: any = require(ServerScriptService.Server.Data:WaitForChild("ProfileOps") :: ModuleScript) -- nur lesen (rebirthKeeps)

local Luck = Config.Luck
local MonetizationConfig = Config.Monetization -- Shop-Ausbau 08.12.2026: Texte Rebirth-Rabatt/-Skip
local Portals = Config.Portals
local Economy = Config.Economy

local SYSTEM = "Rebirth"

local RebirthService = {}

---------------------------------------------------------------------------
-- Zustand (nur im Arbeitsspeicher)
---------------------------------------------------------------------------

type PlayerState = {
	--- true, solange ein Rebirth läuft (Sperre pro Spieler).
	busy: boolean,
	--- os.clock() des letzten Rebirths (Mindestabstand).
	lastRebirthAt: number,
	--- Kennung des zuletzt geschickten Zustands.
	lastSignature: string?,
	--- true, wenn eine Prüfung/Aussendung schon eingeplant ist (Entprellen).
	scheduled: boolean,
	--- true, nachdem die Prüfung beim Laden gelaufen ist.
	loadChecked: boolean,
}

local states: { [Player]: PlayerState } = {}
local remotes: { [string]: any } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Anderen Dienst verzögert laden (Vertrag: nie oben in der Datei). nil, wenn er fehlt oder kaputt ist.
local function getService(name: string): any
	local parent = script.Parent
	if parent == nil then
		return nil
	end
	local instance = parent:FindFirstChild(name)
	if instance == nil or not instance:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, instance)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- Ruft service[fnName](...) geschützt auf. Rückgabe: Ergebnis oder `default`.
local function callService(name: string, fnName: string, default: any, ...: any): any
	local service = getService(name)
	if service == nil or type(service[fnName]) ~= "function" then
		return default
	end
	local ok, result = pcall(service[fnName], ...)
	if not ok then
		warn(`[RebirthService] {name}.{fnName} fehlgeschlagen: {result}`)
		return default
	end
	return result
end

local function finite(value: any, default: number): number
	return Luck.finite(value, default)
end

local function getState(player: Player): PlayerState?
	return states[player]
end

local function ensureState(player: Player): PlayerState
	local state = states[player]
	if state == nil then
		state = {
			busy = false,
			lastRebirthAt = -math.huge,
			lastSignature = nil,
			scheduled = false,
			loadChecked = false,
		}
		states[player] = state
	end
	return state :: PlayerState
end

local function portalName(portalId: string): string
	local def = Portals.get(portalId)
	return if def then def.displayName else portalId
end

local function message(code: string): string
	return Rebirth.messages[code] or Rebirth.messages.failed
end

local function countOf(profile: any): number
	local record = profile.rebirth
	return Rebirth.normalizeCount(if type(record) == "table" then record.count else 0)
end

local function luckWinsOf(profile: any): number
	local battle = profile.battle
	return math.max(math.floor(finite(if type(battle) == "table" then battle.luckWins else 0, 0)), 0)
end

--- mega fast-paced 08.12.2026: Glücks-Züge im laufenden Durchgang (profile.rebirth.draws).
local function luckDrawsOf(profile: any): number
	local record = profile.rebirth
	return math.max(math.floor(finite(if type(record) == "table" then record.draws else 0, 0)), 0)
end

--- Name einer Welt (Portal) oder Etappe ("Jura II").
local function stageLabel(id: string): string
	if Worlds.isStage(id) then
		return Worlds.stageName(id)
	end
	return portalName(id)
end

--- Welle E 08.12.2026: höchstes Level unter allen Dinos und Hybriden (Vorschau "Höchstes Dino-Level").
local function highestLevelOf(profile: any): number
	local best = 1
	if type(profile.dinos) == "table" then
		for _, dino in profile.dinos do
			if type(dino) == "table" then
				best = math.max(best, math.floor(finite(dino.level, 1)))
			end
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Traits (Welle D 08.12.2026)
---------------------------------------------------------------------------

local traitRandom = Random.new()
local function traitRand(): number
	return traitRandom:NextNumber()
end

--- (gewählte Traits, offenes Angebot) aus dem Profil, nie nil.
local function traitRecord(profile: any): ({ [string]: number }, { string })
	local record = if type(profile) == "table" then profile.rebirth else nil
	local owned = if type(record) == "table" and type(record.traits) == "table" then record.traits else {}
	local offer = if type(record) == "table" and type(record.pendingTraitOffer) == "table"
		then record.pendingTraitOffer
		else {}
	return owned, offer
end

local function hasPendingTrait(profile: any): boolean
	if not Traits.enabled then
		return false
	end
	local _, offer = traitRecord(profile)
	return #offer > 0
end

--- Neues Angebot würfeln (wartet nie). Leer, wenn alles am Deckel ist oder etwas schiefgeht.
local function rollTraitOffer(profile: any): { string }
	local owned = traitRecord(profile)
	local ok, offer = pcall(Traits.rollOffer, traitRand, owned, if type(profile) == "table" then profile.lexicon else nil)
	if not ok or type(offer) ~= "table" then
		warn(`[RebirthService] Trait-Angebot würfeln fehlgeschlagen: {offer}`)
		return {}
	end
	return offer
end

local function stacksOf(owned: { [string]: number }, id: string): number
	return math.max(math.floor(finite(owned[id], 0)), 0)
end

--[[
	Sorgt für ein gültiges Angebot (wartet nie):
	- offenes Angebot mit unbekannter oder voller ID (nur nach einer Config-Änderung) -> ersetzt;
	- kein Angebot, aber weniger Wahlen als Rebirths (Nachholen) -> neues Angebot.
	Rückgabe: true, wenn sich das Angebot geändert hat.
]]
local function ensureTraitOffer(player: Player): boolean
	if not Traits.enabled then
		return false
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return false
	end
	local owned, offer = traitRecord(profile)
	if #offer > 0 then
		for _, id in offer do
			if not Traits.isValidId(id) or Traits.isCapped(id, stacksOf(owned, id)) then
				local ok = Data.setTraitOffer(player, rollTraitOffer(profile), true)
				return ok == true
			end
		end
		return false
	end
	local record = profile.rebirth
	local picks = math.max(math.floor(finite(if type(record) == "table" then record.traitPicks else 0, 0)), 0)
	if picks >= countOf(profile) then
		return false
	end
	local fresh = rollTraitOffer(profile)
	if #fresh == 0 then
		return false
	end
	local ok = Data.setTraitOffer(player, fresh, false)
	return ok == true
end

--- Eine Karte des Angebots für den Client.
local function traitCard(id: string, owned: { [string]: number }): { [string]: any }?
	local def = Traits.get(id)
	if def == nil then
		return nil
	end
	local stacks = stacksOf(owned, id)
	return {
		id = id,
		name = def.name,
		tier = def.tier,
		tierName = Traits.tierName(def.tier),
		icon = def.icon,
		text = Traits.describe(id),
		stacks = stacks,
		-- Welle E 08.12.2026: Stufe = Stapel. level = Stufe NACH der Wahl, currentLevel = jetzt.
		level = stacks + 1,
		currentLevel = stacks,
		levelText = if stacks > 0
			then Rebirth.fill(Traits.texts.levelUpText or "{from} -> {to}", { from = stacks, to = stacks + 1 })
			else Rebirth.fill(Traits.texts.levelText or "{level}", { level = 1 }),
		ownedText = if stacks > 0
			then Rebirth.fill(Traits.texts.ownedNow, { value = Traits.formatValue(def, Traits.valueFor(id, stacks)) })
			else nil,
	}
end

local tierRank: { [string]: number } = {}
for index, tier in Traits.tierOrder do
	tierRank[tier] = index
end

--- Gewählte Traits für die Übersicht (seltenste zuerst, dann Name).
local function ownedTraitList(owned: { [string]: number }): { { [string]: any } }
	local list: { { [string]: any } } = {}
	for id, stacks in owned do
		local def = if type(id) == "string" then Traits.get(id) else nil
		local n = if type(stacks) == "number" then math.max(math.floor(stacks), 0) else 0
		if def ~= nil and n >= 1 then
			table.insert(list, {
				id = id,
				name = def.name,
				tier = def.tier,
				tierName = Traits.tierName(def.tier),
				icon = def.icon,
				stacks = n,
				-- Welle E 08.12.2026: Stufe = Stapel
				level = n,
				levelText = Rebirth.fill(Traits.texts.levelText or "{level}", { level = n }),
				text = Traits.describe(id, Traits.valueFor(id, n)),
				capped = Traits.isCapped(id, n),
			})
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = tierRank[a.tier] or 0, tierRank[b.tier] or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.name < b.name
	end)
	return list
end

--- Begleiter-Glück ohne Rebirth-Faktor (CompanionService liest nur das Profil, wartet nicht).
local function companionLuckOf(player: Player): number
	return math.clamp(finite(callService("CompanionService", "getLuckBonus", 0, player), 0), 0, Luck.maxCompanionLuck)
end

--- Welten-Glück: dauerhaftes Glück (Basis + Siege + Begleiter, mit Rebirth-Faktor). Wartet nie, ausser
--- Worlds.countTemporaryBoosts ist an (dann Gesamtglück über DrawService, kann auf die Gamepass-Abfrage warten).
local function computeWorldLuck(player: Player, profile: any): number
	if Worlds.countTemporaryBoosts then
		local breakdown = callService("DrawService", "getLuckBreakdown", nil, player)
		if type(breakdown) == "table" and type(breakdown.total) == "number" then
			return breakdown.total
		end
	end
	local result = Luck.compute({
		totalWins = luckWinsOf(profile),
		luckDraws = luckDrawsOf(profile),
		rebirths = countOf(profile),
		streak = 0,
		companionLuck = companionLuckOf(player),
	})
	return result.permanent
end

--- Dinos im Briefkasten (bleiben beim Rebirth, Hinweis im Fenster).
local function mailboxDinos(profile: any): number
	local total = 0
	if type(profile.mailbox) == "table" then
		for _, entry in profile.mailbox do
			if type(entry) == "table" and entry.kind == "Dino" then
				total += math.max(math.floor(finite(entry.count, 1)), 0)
			end
		end
	end
	return total
end

local function dinoCount(player: Player): number
	return math.max(math.floor(finite(Data.getDinoCount(player), 0)), 0)
end

---------------------------------------------------------------------------
-- Attribute (HUD und Lobby lesen sie ohne Remote)
---------------------------------------------------------------------------

local function setAttributes(player: Player, profile: any, worldLuck: number?, ready: boolean?)
	if player.Parent ~= Players then
		return
	end
	local count = countOf(profile)
	player:SetAttribute("Rebirths", count)
	player:SetAttribute("RebirthFactor", Rebirth.getCoinFactor(count))
	player:SetAttribute("WorldsUnlocked", Worlds.encode(Worlds.unlockedInProfile(profile)))
	if worldLuck ~= nil then
		player:SetAttribute("WorldLuck", math.floor(worldLuck))
	end
	if ready ~= nil then
		-- mega fast-paced 08.12.2026: HUD-Knopf "Rebirth bereit!" (Bedingungen erfüllt; Kampf/Handel/Ziehung
		-- sperren erst beim Druck, mit Meldung).
		player:SetAttribute("RebirthReady", ready)
	end
end

---------------------------------------------------------------------------
-- Bedingungen
---------------------------------------------------------------------------

--- Zeitweise Sperren (Kampf, Handel, Ziehung, laufender Rebirth). Wartet nie.
--- ignoreBusy: true innerhalb von RebirthService.rebirth (dort ist die eigene Sperre absichtlich gesetzt).
local function blockedReason(player: Player, ignoreBusy: boolean?): string?
	local state = states[player]
	if not ignoreBusy and state ~= nil and state.busy then
		return "busy"
	end
	if callService("BattleService", "isInBattle", false, player) == true then
		return "inBattle"
	end
	if callService("TradeService", "isTrading", false, player) == true or Data.isTradeBusy(player) then
		return "inTrade"
	end
	if callService("DrawService", "isDrawing", false, player) == true then
		return "drawing"
	end
	-- Welle E 08.12.2026: offenes Robux-Kauf-Fenster (Pack, Trank, Überspringen ...). Der Grant kommt sonst mitten
	-- in den neuen Durchgang. STUDIO-TEST: Kauf-Fenster öffnen, Rebirth drücken -> Meldung "buying".
	if callService("MonetizationService", "isPurchasing", false, player) == true then
		return "buying"
	end
	return nil
end

type Evaluation = {
	count: number,
	factor: number,
	cap: number,
	earned: number,
	luckWins: number,
	luckDraws: number,
	winsForCap: number,
	drawsForCap: number,
	price: number,
	currency: number,
	worldOk: boolean,
	capOk: boolean,
	priceOk: boolean,
	maxOk: boolean,
	-- Shop-Ausbau 08.12.2026
	priceBase: number,
	priceNote: string?,
	rebirthSkips: number,
	useSkip: boolean,
	-- Welle E 08.12.2026: Start-Glück der aktuellen Stufe (zählt in `earned` schon mit)
	startLuck: number,
}

--[[
	Shop-Ausbau 08.12.2026: echter Rebirth-Preis. Rebirth-Skip (Produkt "RebirthSkip", Guthaben im Profil) macht
	den Preis 0 und wird beim Rebirth verbraucht; sonst Gamepass "Rebirth −50 %" (nur bestätigter Besitz,
	MonetizationService.getRewardMultiplier "rebirthPrice"). Wartet nie.
	Rückgabe: (Preis, Grundpreis, Hinweis?, Skip-Guthaben, Skip wird benutzt)
]]
local function effectivePrice(player: Player?, count: number): (number, number, string?, number, boolean)
	local base = Rebirth.getPrice(count)
	if player == nil then
		return base, base, nil, 0, false
	end
	local texts = if type(MonetizationConfig) == "table" then MonetizationConfig.texts else nil
	local skips = math.max(math.floor(finite(callService("MonetizationService", "getRebirthSkips", 0, player), 0)), 0)
	if skips > 0 and base > 0 then
		local note = if texts and type(texts.rebirthSkipNote) == "string"
			then Rebirth.fill(texts.rebirthSkipNote, { count = skips })
			else nil
		return 0, base, note, skips, true
	end
	local multiplier = finite(callService("MonetizationService", "getRewardMultiplier", 1, player, "rebirthPrice"), 1)
	if multiplier > 0 and multiplier < 1 and base > 0 then
		local price = math.max(math.floor(base * multiplier + 0.5), 0)
		local note = if texts and type(texts.rebirthDiscountNote) == "string"
			then Rebirth.fill(texts.rebirthDiscountNote, {
				percent = math.floor((1 - multiplier) * 100 + 0.5),
				price = Luck.formatInteger(base),
			})
			else nil
		return price, base, note, skips, false
	end
	return base, base, nil, skips, false
end

--- Bedingungen aus dem Profil (wartet nie). Shop-Ausbau 08.12.2026: mit `player` gilt der echte Preis
--- (Rabatt-Gamepass, Rebirth-Skip).
local function evaluate(profile: any, player: Player?): Evaluation
	local count = countOf(profile)
	local luckWins = luckWinsOf(profile)
	local luckDraws = luckDrawsOf(profile)
	local required = Rebirth.requiredWorld
	local worldOk = true
	if Worlds.enabled and type(required) == "string" and required ~= "" then
		worldOk = Worlds.isUnlockedInProfile(profile, required)
	end
	local price, priceBase, priceNote, skips, useSkip = effectivePrice(player, count)
	-- 21.12.2026: der Rebirth gehört zur Dino-Welt, also immer deren Konto (nie Scales/Crystals)
	local _, fossils = Dragons.balanceOf(profile, false)
	local currency = math.max(math.floor(finite(fossils, 0)), 0)
	return {
		priceBase = priceBase,
		priceNote = priceNote,
		rebirthSkips = skips,
		useSkip = useSkip,
		count = count,
		factor = Rebirth.getCoinFactor(count),
		cap = Luck.capFor(count),
		earned = Luck.getEarnedLuck(luckWins, count, luckDraws),
		startLuck = Luck.startLuckFor(count),
		luckWins = luckWins,
		luckDraws = luckDraws,
		winsForCap = Luck.winsForCap(count),
		drawsForCap = Luck.drawsForCap(count),
		price = price,
		currency = currency,
		worldOk = worldOk,
		capOk = Luck.isCapReached(luckWins, count, luckDraws),
		priceOk = currency >= price,
		maxOk = count < Rebirth.maxCount,
	}
end

--- Erster Grund, warum gerade kein Rebirth geht (nil = möglich). Wartet nie.
local function rejectReason(player: Player, profile: any?, ignoreBusy: boolean?): string?
	if not Rebirth.enabled then
		return "disabled"
	end
	if profile == nil then
		return "notLoaded"
	end
	if Dragons.isActive(player) then
		return "dragonWorld"
	end
	local e = evaluate(profile, player)
	if not e.maxOk then
		return "maxReached"
	end
	if not e.worldOk then
		return "worldLocked"
	end
	if not e.capOk then
		return "capNotReached"
	end
	if not e.priceOk then
		return "insufficientFunds"
	end
	-- Welle D 08.12.2026: erst den Trait wählen
	if hasPendingTrait(profile) then
		return "traitPending"
	end
	return blockedReason(player, ignoreBusy)
end

--- (true) wenn ein Rebirth jetzt möglich ist, sonst (false, Code). Wartet nie.
function RebirthService.canRebirth(player: Player): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "notLoaded"
	end
	local code = rejectReason(player, Data.getProfile(player))
	return code == nil, code
end

---------------------------------------------------------------------------
-- Zustand für den Client (Remote Rebirth.State)
---------------------------------------------------------------------------

local function fillGains(factorText: string, capText: string, startText: string?, fossilText: string?, luckText: string?): { string }
	local list: { string } = {}
	for _, line in Rebirth.texts.gains do
		-- Welle E 08.12.2026: Zeile mit {start} nur, wenn es Start-Glück gibt
		if string.find(line, "{start}", 1, true) ~= nil and startText == nil then
			continue
		end
		table.insert(list, Rebirth.fill(line, { factor = factorText, cap = capText, start = startText or "", fossilFactor = fossilText or "", luckFactor = luckText or "" }))
	end
	return list
end

--- 19.12.2026: ausgestellte Dinos im Park.
local function parkedCount(profile: any): number
	local n = 0
	for _ in profile.park.placements do
		n += 1
	end
	return n
end

--- Welle E 08.12.2026: höchste offene Etappe (Anzeige "Zone").
local function highestStageOf(profile: any): string
	local unlocked = Worlds.unlockedInProfile(profile)
	local best = Worlds.startStage
	for _, id in Worlds.stageOrder do
		if Worlds.isUnlocked(unlocked, id) then
			best = id
		end
	end
	return best
end

--- Welle E 08.12.2026: eine Zeile der Vorschau "Vorher -> Nachher".
local function previewRow(id: string, before: number, after: number, beforeText: string, afterText: string): { [string]: any }
	local labels = Rebirth.texts.preview or {}
	return {
		id = id,
		label = labels[id] or id,
		before = before,
		after = after,
		beforeText = beforeText,
		afterText = afterText,
		-- "up" = besser nach dem Rebirth, "down" = weniger, "same" = gleich (Farbe im Client)
		change = if after > before + 1e-9 then "up" elseif after < before - 1e-9 then "down" else "same",
	}
end

--[[
	Welle E 08.12.2026 (NEUBAU_ENTSCHEIDE.md, "Vorher -> Nachher als Daten"): Was ändert der nächste Rebirth?
	Reihenfolge = Anzeige. Zahlen wie nach dem Rebirth OHNE weitere Siege/Züge (Start-Glück zählt).
	Pet-Werte von CompanionService.getRebirthPreview (jetzt / auf Level 1); fehlt der Dienst, fallen die Zeilen weg.
]]
local function buildPreview(player: Player, profile: any, e: Evaluation, worldLuck: number, traitTotal: number): { { [string]: any } }
	local nextCount = e.count + 1
	local nextFactor = Rebirth.getCoinFactor(nextCount)
	local nextCap = Luck.capFor(nextCount)
	local nextStart = Luck.startLuckFor(nextCount)
	local rows: { { [string]: any } } = {}
	-- Feste Chancen 10.12.2026: keine Glück-Zeilen mehr (Glück-Basis, Start-Glück, Pet-Glück); Faktor = Münz-Faktor
	local luckNow = Rebirth.getLuckFactor(e.count)
	local luckNext = Rebirth.getLuckFactor(nextCount)
	table.insert(rows, previewRow("luck", luckNow, luckNext, Luck.formatMultiplier(luckNow), Luck.formatMultiplier(luckNext)))
	table.insert(rows, previewRow("factor", e.factor, nextFactor, Luck.formatMultiplier(e.factor), Luck.formatMultiplier(nextFactor)))
	-- Rebirth-Bonus 10.12.2026: +15 % Fossilien pro Rebirth
	local fossilNow = Rebirth.getFossilFactor(e.count)
	local fossilNext = Rebirth.getFossilFactor(nextCount)
	table.insert(rows, previewRow("fossilFactor", fossilNow, fossilNext, Luck.formatMultiplier(fossilNow), Luck.formatMultiplier(fossilNext)))
	if nextStart > 0 then
		table.insert(rows, previewRow("startLuck", e.startLuck, nextStart, Luck.formatInteger(e.startLuck), Luck.formatInteger(nextStart)))
	end
	table.insert(rows, previewRow("cap", e.cap, nextCap, Luck.formatInteger(e.cap), Luck.formatInteger(nextCap)))
	local coins = math.max(math.floor(finite((Dragons.balanceOf(profile, false)), 0)), 0)
	table.insert(rows, previewRow("coins", coins, 300, Luck.formatInteger(coins), "300"))
	local fossilsAfter = math.max(e.currency - e.price, 0)
	table.insert(rows, previewRow("fossils", e.currency, fossilsAfter, Luck.formatInteger(e.currency), Luck.formatInteger(fossilsAfter)))
	local stageNow = highestStageOf(profile)
	local stageIndexNow = table.find(Worlds.stageOrder, stageNow) or 1
	local stageIndexAfter = table.find(Worlds.stageOrder, Worlds.startStage) or 1
	table.insert(rows, previewRow("zone", stageIndexNow, stageIndexAfter, Worlds.stageName(stageNow), Worlds.stageName(Worlds.startStage)))
	local levelNow = highestLevelOf(profile)
	local dinosNow = math.floor(finite(Data.getDinoCount(player), 0))
	local paidNow = 0 -- Tresor: diese bleiben im Inventar (21.12.2026: Park-Dinos bleiben nur im Park, sie zählen nicht)
	for _, why in ProfileOps.rebirthKeeps(profile) do
		if why ~= "park" then
			paidNow += 1
		end
	end
	table.insert(rows, previewRow("dinoLevel", dinosNow, paidNow, tostring(dinosNow), tostring(paidNow)))
	local pets = callService("CompanionService", "getRebirthPreview", nil, player)
	if type(pets) == "table" then
		local coinsNow = finite(pets.coinsNow, 0)
		local coinsAfter = 0 -- voller Reset: keine Pets mehr
		table.insert(rows, previewRow("petCoins", coinsNow, coinsAfter, Luck.formatLarge(coinsNow), Luck.formatLarge(coinsAfter)))

	end
	if Traits.enabled then
		table.insert(rows, previewRow("traits", traitTotal, traitTotal + 1, tostring(traitTotal), tostring(traitTotal + 1)))
	end
	return rows
end

--- Welle E 08.12.2026: Überspringen (Rebirth.luckFill) an/aus und Produkt-Schlüssel.
local function fillEnabled(): boolean
	return type(Rebirth.luckFill) == "table" and Rebirth.luckFill.enabled == true
end

local function fillProductKey(): string
	local key = if type(Rebirth.luckFill) == "table" then Rebirth.luckFill.productKey else nil
	return if type(key) == "string" then key else "RebirthFill"
end

--- Welle E 08.12.2026: Robux-Preis eines Produkts für die Anzeige (Creator Hub bestimmt den echten Preis).
local function productPrice(key: string): number
	local product = if type(MonetizationConfig) == "table" and type(MonetizationConfig.productByKey) == "table"
		then MonetizationConfig.productByKey[key]
		else nil
	return if product then math.max(math.floor(finite(product.priceRobux, 0)), 0) else 0
end

--- Welle E 08.12.2026: Guthaben im Shop-Teil des Profils (profile.extra.Shop[field]), nie negativ.
local function shopCredit(profile: any, field: string): number
	local extra = if type(profile) == "table" then profile.extra else nil
	local shop = if type(extra) == "table" then extra.Shop else nil
	return if type(shop) == "table" then math.max(math.floor(finite(shop[field], 0)), 0) else 0
end

--- Gespeichertes Neu-Würfeln (profile.extra.Shop.traitRerolls, aus einem Kauf ohne offenes Angebot).
local function traitRerollCredit(profile: any): number
	return shopCredit(profile, "traitRerolls")
end

--- Gespeichertes "Überspringen" (profile.extra.Shop.luckFills, Kauf kam an, als das Glück schon am Deckel war).
local function luckFillCredit(profile: any): number
	return shopCredit(profile, "luckFills")
end

local function buildState(player: Player): { [string]: any }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	local e = evaluate(profile, player)
	local worldLuck = computeWorldLuck(player, profile)
	local unlocked = Worlds.unlockedInProfile(profile)
	local currencyName = Economy.currency.displayName
	local nextFactor = Rebirth.getCoinFactor(e.count + 1)
	local nextCap = Luck.capFor(e.count + 1)
	local reason = rejectReason(player, profile)

	-- mega fast-paced 08.12.2026: Etappen statt Welten (Liste `worlds` behält ihren Namen für den Client;
	-- jeder Eintrag ist eine Etappe mit Welt und Nummer). Schwellen mit der Rebirth-Zahl.
	local worlds: { any } = {}
	for index, id in Worlds.stageOrder do
		local def = Worlds.getStage(id)
		local threshold = Worlds.getThreshold(id, e.count)
		table.insert(worlds, {
			id = id,
			name = Worlds.stageName(id),
			world = if def then def.world else id,
			worldName = portalName(if def then def.world else id),
			stage = if def then def.stage else 1,
			order = index,
			threshold = threshold,
			thresholdText = Luck.formatInteger(threshold),
			unlocked = Worlds.isUnlocked(unlocked, id),
			lockedText = Worlds.lockedText(id, e.count),
		})
	end
	local nextWorldId = Worlds.nextLocked(unlocked)
	local nextWorldText = if nextWorldId
		then Worlds.fill(Worlds.texts.nextWorld, {
			portal = stageLabel(nextWorldId),
			luck = Luck.formatInteger(Worlds.getThreshold(nextWorldId, e.count)),
		})
		else Worlds.texts.allOpen

	local required = Rebirth.requiredWorld
	-- Eier statt Packs 09.12.2026: keine Glücks-Schwelle mehr, ein Zeitalter ist offen oder nicht.
	local worldProgress = if e.worldOk then 1 else 0
	local priceProgress = if e.price <= 0 then 1 else math.clamp(e.currency / e.price, 0, 1)

	-- Eier statt Packs 09.12.2026: Zeitalter-Bedingung nur, wenn Rebirth.requiredWorld gesetzt ist (Standard "":
	-- Rebirth in jedem Zeitalter). Offen heisst dann: Boss davor besiegt (keine Glücks-Schwelle mehr).
	local conditions: { any } = {}
	if type(required) == "string" and required ~= "" then
		table.insert(conditions, {
			id = "world",
			label = Rebirth.texts.conditionWorld,
			met = e.worldOk,
			progress = worldProgress,
			text = if e.worldOk then "Open" else Worlds.texts.lockedShort,
		})
	end
	for _, condition in {
		{
			id = "cap",
			label = Rebirth.texts.conditionCap,
			met = e.capOk,
			progress = if e.cap <= 0 then 1 else math.clamp(e.earned / e.cap, 0, 1),
			text = `{Luck.formatInteger(e.earned)} / {Luck.formatInteger(e.cap)} points (from wins and eggs)`,
		},
		{
			id = "price",
			label = Rebirth.fill(Rebirth.texts.conditionPrice, { price = Luck.formatInteger(e.price), currency = currencyName }),
			met = e.priceOk,
			progress = priceProgress,
			text = `{Luck.formatInteger(e.currency)} / {Luck.formatInteger(e.price)} {currencyName}`,
		},
	} do
		table.insert(conditions, condition)
	end
	-- 15.12.2026: Rebirth kostet keine Fossilien mehr -> Preis-Bedingung ausblenden
	if e.price <= 0 then
		for i = #conditions, 1, -1 do
			if conditions[i].id == "price" then
				table.remove(conditions, i)
			end
		end
	end

	local nextFactorText = Luck.formatMultiplier(nextFactor)
	local nextCapText = Luck.formatInteger(nextCap)
	-- Welle E 08.12.2026: keine Rückgabe von Gratis-Dinos mehr (Dinos bleiben)
	local giftCount = 0
	local nextStart = Luck.startLuckFor(e.count + 1)
	local nextStartText = if nextStart > 0 then Luck.formatInteger(nextStart) else nil
	-- Welle D 08.12.2026: Traits (Übersicht) und offenes Angebot (Karten)
	local ownedTraits, offerIds = traitRecord(profile)
	local traitList = ownedTraitList(ownedTraits)
	local traitTotal = 0
	for _, entry in traitList do
		traitTotal += entry.stacks
	end
	local offerCards: { { [string]: any } } = {}
	if Traits.enabled then
		for index, id in offerIds do
			local card = traitCard(id, ownedTraits)
			if card ~= nil then
				card.index = index
				table.insert(offerCards, card)
			end
		end
	end
	return {
		loaded = true,
		enabled = Rebirth.enabled == true,
		count = e.count,
		maxCount = Rebirth.maxCount,
		factor = e.factor,
		factorText = Luck.formatMultiplier(e.factor),
		nextFactor = nextFactor,
		nextFactorText = nextFactorText,
		cap = e.cap,
		capText = Luck.formatInteger(e.cap),
		nextCap = nextCap,
		nextCapText = nextCapText,
		earned = e.earned,
		earnedText = Luck.formatInteger(e.earned),
		luckWins = e.luckWins,
		winsForCap = e.winsForCap,
		-- mega fast-paced 08.12.2026: Züge zählen mit
		luckDraws = e.luckDraws,
		drawsForCap = e.drawsForCap,
		luckPerWin = Luck.luckPerWin,
		luckPerDraw = Luck.luckPerDraw,
		ready = e.maxOk and e.worldOk and e.capOk and e.priceOk,
		worldLuck = worldLuck,
		worldLuckText = Luck.formatInteger(worldLuck),
		price = e.price,
		priceText = Luck.formatInteger(e.price),
		-- Shop-Ausbau 08.12.2026: Grundpreis, Hinweis (Rabatt/Skip), Skip-Guthaben
		priceBase = e.priceBase,
		priceNote = e.priceNote,
		rebirthSkips = e.rebirthSkips,
		currency = e.currency,
		currencyText = Luck.formatInteger(e.currency),
		currencyName = currencyName,
		conditions = conditions,
		canRebirth = reason == nil,
		blockedCode = reason,
		blockedText = if reason then message(reason) else nil,
		worlds = worlds,
		nextWorld = nextWorldId,
		nextWorldText = nextWorldText,
		dinoCount = dinoCount(player),
		-- Münzen-Wirtschaft 08.12.2026: der Rebirth setzt die Münzen auf 0 (Anzeige in der Verlust-Liste)
		coins = (Dragons.balanceOf(profile, false)),
		coinsText = Luck.formatInteger((Dragons.balanceOf(profile, false))),
		mailboxDinos = mailboxDinos(profile),
		-- 19.12.2026: Warnung vor dem Rebirth: so viele Dinos stehen im Park und bleiben
		parkSaved = parkedCount(profile),
		parkCapacity = callService("ParkService", "getCapacity", 0, player),
		-- mega fast-paced 08.12.2026: Gratis-Dinos, die beim Rebirth in den Briefkasten zurückgehen
		giftCount = giftCount,
		giftHint = if giftCount > 0 then Rebirth.fill(Rebirth.texts.giftHint, { count = giftCount }) else nil,
		loses = table.clone(Rebirth.texts.loses),
		keeps = table.clone(Rebirth.texts.keeps),
		gains = fillGains(nextFactorText, nextCapText, nextStartText, Luck.formatMultiplier(Rebirth.getFossilFactor(e.count + 1)), Luck.formatMultiplier(Rebirth.getLuckFactor(e.count + 1))),
		fossilFactor = Rebirth.getFossilFactor(e.count),
		nextFossilFactor = Rebirth.getFossilFactor(e.count + 1),
		-- Welle E 08.12.2026: Start-Glück (jetzt / nach dem nächsten Rebirth), Vorschau, Fortschritt, Bestätigung, Überspringen
		startLuck = e.startLuck,
		startLuckText = Luck.formatInteger(e.startLuck),
		nextStartLuck = nextStart,
		nextStartLuckText = nextStartText or "0",
		preview = buildPreview(player, profile, e, worldLuck, traitTotal),
		progress = {
			current = e.earned,
			required = e.cap,
			ratio = if e.cap <= 0 then 1 else math.clamp(e.earned / e.cap, 0, 1),
			text = Rebirth.fill(Rebirth.texts.progressLabel, {
				current = Luck.formatInteger(e.earned),
				required = Luck.formatInteger(e.cap),
			}),
		},
		confirm = {
			title = Rebirth.texts.confirmTitle,
			warning = Rebirth.texts.confirmWarning,
			yes = Rebirth.texts.confirmYes,
			no = Rebirth.texts.confirmNo,
			losesTitle = Rebirth.texts.confirmLosesTitle,
			keepsTitle = Rebirth.texts.confirmKeepsTitle,
		},
		skip = {
			enabled = fillEnabled(),
			-- nur sinnvoll, solange der Deckel nicht erreicht ist (Server prüft beim Kauf nochmal)
			available = fillEnabled() and not e.capOk and e.maxOk,
			productKey = fillProductKey(),
			-- gespeichertes Überspringen (gratis beim nächsten Druck)
			stored = luckFillCredit(profile),
			price = productPrice(fillProductKey()),
			label = Rebirth.texts.skipLabel,
			priceText = Rebirth.fill(Rebirth.texts.skipPriceLabel, { price = productPrice(fillProductKey()) }),
			hint = Rebirth.texts.skipHint,
		},
		-- ein Druck: kein Halten mehr (0); der Knopf zeigt buttonLabel
		holdSeconds = Rebirth.confirm.holdSeconds,
		buttonLabel = Rebirth.fill(Rebirth.texts.buttonReadyLabel, { factor = nextFactorText }),
		-- Welle D 08.12.2026: Traits
		traitsEnabled = Traits.enabled == true,
		traits = traitList,
		traitTotal = traitTotal,
		traitOffer = offerCards,
		traitPending = #offerCards > 0,
		-- Welle E 08.12.2026: Neu würfeln (gespeichertes Guthaben, Robux-Preis)
		traitReroll = {
			enabled = Traits.enabled == true and type(Traits.reroll) == "table" and Traits.reroll.enabled == true,
			stored = traitRerollCredit(profile),
			storedText = if traitRerollCredit(profile) > 0
				then Rebirth.fill(Traits.texts.rerollStoredHint or "{count}", { count = traitRerollCredit(profile) })
				else nil,
			label = Traits.texts.rerollButton,
			price = productPrice(if type(Traits.reroll) == "table" then Traits.reroll.productKey else ""),
			priceText = Rebirth.fill(Traits.texts.rerollPrice or "{price} R$", {
				price = productPrice(if type(Traits.reroll) == "table" then Traits.reroll.productKey else ""),
			}),
		},
	}
end

function RebirthService.getState(player: Player): { [string]: any }?
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	return buildState(player)
end

local function signatureOf(payload: { [string]: any }): string
	local parts = {
		tostring(payload.count),
		tostring(payload.earned),
		tostring(payload.luckWins),
		string.format("%.3f", payload.worldLuck),
		tostring(payload.price),
		tostring(payload.currency),
		tostring(payload.blockedCode),
		tostring(payload.dinoCount),
		tostring(payload.mailboxDinos),
		tostring(payload.nextWorld),
		tostring(payload.luckDraws),
		tostring(payload.giftCount),
		tostring(payload.ready),
		-- Welle E 08.12.2026: gespeichertes Neu-Würfeln, Überspringen möglich. Münzen und Pet-Werte der Vorschau
		-- sind bewusst NICHT drin (ändern sich jede Sekunde); der Client holt beim Öffnen GetState.
		tostring(payload.traitReroll and payload.traitReroll.stored),
		tostring(payload.skip and payload.skip.available),
		tostring(payload.skip and payload.skip.stored),
	}
	-- Welle D 08.12.2026: Traits und Angebot
	for _, entry in payload.traits or {} do
		table.insert(parts, `{entry.id}:{entry.stacks}`)
	end
	table.insert(parts, "offer")
	for _, card in payload.traitOffer or {} do
		table.insert(parts, card.id)
	end
	for _, world in payload.worlds do
		table.insert(parts, if world.unlocked then "1" else "0")
	end
	return table.concat(parts, "|")
end

--- Schickt den Zustand, wenn er sich geändert hat (oder immer mit force). Setzt auch die Attribute.
local function sendState(player: Player, force: boolean?)
	local state = states[player]
	if state == nil or remotes.State == nil or player.Parent ~= Players then
		return
	end
	local ok, payload = pcall(buildState, player)
	if not ok then
		warn(`[RebirthService] Zustand für {player.Name}: {payload}`)
		-- 15.12.2026 (Rebirth-Bug): HUD "Rebirth bereit!" nie auf einem alten Stand stehen lassen
		local profileNow = Data.getProfile(player)
		if profileNow ~= nil then
			local okReady, reason = pcall(rejectReason, player, profileNow)
			player:SetAttribute("RebirthReady", okReady and reason == nil)
		end
		return
	end
	if payload == nil then
		return
	end
	local profile = Data.getProfile(player)
	if profile ~= nil then
		setAttributes(player, profile, payload.worldLuck, payload.ready == true)
	end
	local signature = signatureOf(payload)
	if force or signature ~= state.lastSignature then
		state.lastSignature = signature
		remotes.State:FireClient(player, payload)
	end
end

---------------------------------------------------------------------------
-- Welten freischalten
---------------------------------------------------------------------------

--[[
	Eier statt Packs 09.12.2026: VERALTET. Zeitalter öffnen sich nicht mehr über Glück, sondern über Trainer und
	Bosse (AgeService, profile.ageProgress). Bleibt als Hülle für bestehende Aufrufe ("luck" | "migration"):
	setzt nur die Rebirth-Attribute (WorldsUnlocked = offene Zeitalter, WorldLuck) neu und schaltet nichts frei.
	Das Remote WorldUnlocked bleibt angelegt, wird aber nicht mehr gesendet (Meldungen schickt AgeService über
	Age.State, Feld won).
]]
local function checkWorlds(player: Player, _reason: string)
	local profile = Data.getProfile(player)
	if profile == nil or player.Parent ~= Players then
		return
	end
	setAttributes(player, profile, computeWorldLuck(player, profile))
end

function RebirthService.checkWorlds(player: Player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	checkWorlds(player, "luck")
	sendState(player, false)
end

function RebirthService.isPortalUnlocked(player: Player, portalId: string): boolean
	local profile = Data.getProfile(player)
	if profile == nil then
		return false
	end
	return Worlds.isUnlockedInProfile(profile, portalId)
end

function RebirthService.getUnlockedPortals(player: Player): { string }
	local profile = Data.getProfile(player)
	if profile == nil then
		return { Worlds.startStage }
	end
	return Worlds.unlockedInProfile(profile)
end

function RebirthService.getWorldLuck(player: Player): number
	local profile = Data.getProfile(player)
	if profile == nil then
		return Luck.baseLuck
	end
	return computeWorldLuck(player, profile)
end

--- Welten-Prüfung und Aussendung entprellt (mehrere ProfileChanged direkt hintereinander = eine Runde).
local function schedule(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	if state.scheduled then
		return
	end
	state.scheduled = true
	task.delay(0.2, function()
		local current = states[player]
		if current == nil then
			return
		end
		current.scheduled = false
		if not Data.isLoaded(player) then
			return
		end
		local ok, err = pcall(checkWorlds, player, "luck")
		if not ok then
			warn(`[RebirthService] Welten-Prüfung {player.Name}: {err}`)
		end
		sendState(player, false)
	end)
end

---------------------------------------------------------------------------
-- Rebirth ausführen
---------------------------------------------------------------------------

--[[
	Führt den Rebirth aus (ein Druck: Remote Request ruft das direkt; Schutz über busy, Mindestabstand und
	expectedCount).
	Rückgabe: (true, nil, { count, price, removed, trophyId?, trophyName? }) oder (false, Code).
	Alles zwischen den Prüfungen und Data.rebirth wartet NICHT (unteilbar).
]]
function RebirthService.rebirth(player: Player): (boolean, string?, { [string]: any }?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "notLoaded", nil
	end
	local state = states[player]
	if state == nil or player.Parent ~= Players then
		return false, "notLoaded", nil
	end
	if state.busy then
		return false, "busy", nil
	end
	if os.clock() - state.lastRebirthAt < Rebirth.confirm.cooldownSeconds then
		return false, "tooFast", nil
	end

	-- ===== AB HIER OHNE WARTEN (unteilbar) =====
	state.busy = true
	local callOk, ok, code, result = pcall(function(): (boolean, string?, any)
		local profile = Data.getProfile(player)
		local reason = rejectReason(player, profile, true)
		if reason ~= nil then
			return false, reason, nil
		end
		local count = countOf(profile)
		local newCount = count + 1
		local trophyId, _ = Rebirth.trophyFor(newCount)
		-- Shop-Ausbau 08.12.2026: echter Preis (Rabatt-Gamepass oder Rebirth-Skip), im selben Schritt verbraucht
		local e = evaluate(profile, player)
		-- Eier statt Packs 09.12.2026: Ob ein verlangtes Zeitalter (Rebirth.requiredWorld) offen ist, prüft
		-- rejectReason/evaluate (e.worldOk über profile.ageProgress) direkt davor im selben Abschnitt ohne Warten.
		-- profile.worlds.unlocked ist veraltet und wird nicht mehr nachgeführt, darum hier KEINE
		-- Welten-Bedingung an ProfileOps.rebirth.
		local requiredStage: string? = nil
		local spec = {
			expectedCount = count,
			price = e.price,
			-- mega fast-paced 08.12.2026: Deckel über Siege und Züge
			minEarnedLuck = Luck.capFor(count),
			-- Welle E 08.12.2026: Start-Glück der aktuellen Stufe zählt mit
			startLuck = Luck.startLuckFor(count),
			luckPerWin = Luck.luckPerWin,
			luckPerDraw = Luck.luckPerDraw,
			requiredWorld = requiredStage,
			startWorld = Worlds.startStage, -- "Trias" (veraltetes Feld worlds.unlocked)
			maxCount = Rebirth.maxCount,
			trophyId = trophyId,
			statKey = Rebirth.statKey,
			-- Welle D 08.12.2026: neues Trait-Angebot (hier gewürfelt, im selben Schritt gespeichert) und Sperre,
			-- solange ein altes offen ist
			traitOffer = if Traits.enabled then rollTraitOffer(profile) else nil,
			requireTraitChosen = Traits.enabled == true,
		}
		local rebirthOk, rebirthCode, rebirthResult = Data.rebirth(player, spec)
		if rebirthOk and e.useSkip then
			-- Gleicher unteilbarer Schritt (wartet nie): Skip verbrauchen.
			if callService("MonetizationService", "useRebirthSkip", false, player) ~= true then
				warn(`[RebirthService] Rebirth-Skip von {player.Name} konnte nicht verbraucht werden.`)
			end
		end
		return rebirthOk, rebirthCode, rebirthResult
	end)
	state.busy = false
	-- ===== Ende unteilbar =====

	if not callOk then
		warn(`[RebirthService] Rebirth für {player.Name} fehlgeschlagen: {ok}`)
		return false, "failed", nil
	end
	if not ok then
		return false, code or "failed", nil
	end

	state.lastRebirthAt = os.clock()
	local newCount = result.count
	local trophyId, trophyName = Rebirth.trophyFor(newCount)
	local kept = math.max(math.floor(finite(result.kept, 0)), 0)
	local levelReset = math.max(math.floor(finite(result.levelReset, 0)), 0)
	print(
		`[RebirthService] {player.Name}: Rebirth {newCount} (Preis {result.price}, {kept} Dinos bleiben, {levelReset} auf Level 1 zurück, {result.coinsLost} Münzen weg)`
	)

	-- Sofort speichern (eigener Thread; Data.saveNow wartet). Der Rebirth ist schon im Profil, das nächste
	-- Speichern schreibt ihn als Ganzes (ein Schlüssel, ein UpdateAsync).
	-- STUDIO-TEST: Rebirth, dann sofort Spiel verlassen und neu beitreten: Rebirth-Zähler, ALLE Dinos noch da
	-- (Level 1, XP 0, Team/Pets/Park/Favoriten unverändert), Münzen 0, Fossilien minus Preis, Trias I (+ Trias II
	-- durch das Start-Glück) offen; Briefkasten unverändert.
	task.spawn(function()
		local saved, err = Data.saveNow(player)
		if not saved then
			warn(`[RebirthService] Speichern nach Rebirth für {player.Name}: {err} (Autosave versucht es weiter)`)
		end
	end)

	-- Laufende Suche beenden. Welle E 08.12.2026: das Team ist nicht mehr leer, aber alle Level sind jetzt 1
	-- (Stärkewert der Suche passt nicht mehr). Wartet nicht.
	if callService("MatchmakingService", "isSearching", false, player) == true then
		callService("MatchmakingService", "leave", nil, player)
	end

	local factor = Rebirth.getCoinFactor(newCount)
	local cap = Luck.capFor(newCount)
	local factorText = Luck.formatMultiplier(factor)
	local capText = Luck.formatInteger(cap)
	local donePayload = {
		count = newCount,
		factor = factor,
		factorText = factorText,
		cap = cap,
		capText = capText,
		trophyId = if result.trophyNew then trophyId else nil,
		trophyName = if result.trophyNew then trophyName else nil,
		title = Rebirth.fill(Rebirth.texts.doneTitle, { count = newCount }),
		body = Rebirth.fill(Rebirth.texts.doneBody, {
			factor = factorText,
			fossilFactor = Luck.formatMultiplier(Rebirth.getFossilFactor(newCount)),
			cap = capText,
		}),
		fossilFactor = Rebirth.getFossilFactor(newCount),
		-- Welle D 08.12.2026: Client öffnet nach dem Effekt die Trait-Wahl (Karten kommen mit Rebirth.State)
		traitPending = finite(result.traitOffer, 0) > 0,
		-- Welle E 08.12.2026: Dinos bleiben (Level 1), Start-Glück
		keptDinos = kept,
		levelReset = levelReset,
		startLuck = Luck.startLuckFor(newCount),
		startLuckText = Luck.formatInteger(Luck.startLuckFor(newCount)),
	}
	if remotes.Done and player.Parent == Players then
		remotes.Done:FireClient(player, donePayload)
	end
	-- Eier statt Packs 09.12.2026: Durchgang neu (Data.rebirth hat ageProgress im selben Schritt geleert):
	-- Attribute UnlockedEggs/AgeProgress/NextAgeOpen neu und Teleport nach Trias (nur wenn die Karte läuft).
	callService("AgeService", "resetRun", nil, player)
		callService("ParkService", "resetTycoon", nil, player)
	-- Glück und Zieh-Zustand neu an den Client (DrawService hört auch auf ProfileChanged "battle").
	callService("DrawService", "refreshPlayer", nil, player)
	task.spawn(sendState, player, true)
	-- Welle E 08.12.2026: kein automatisches Abholen des Briefkastens mehr (es kommen keine Gratis-Dinos zurück).
	-- Eier statt Packs 09.12.2026: Glück öffnet keine Zeitalter mehr; nur die Attribute nachführen.
	task.defer(function()
		local okWorlds, errWorlds = pcall(checkWorlds, player, "luck")
		if not okWorlds then
			warn(`[RebirthService] Attribute nach Rebirth {player.Name}: {errWorlds}`)
		end
		sendState(player, false)
	end)

	return true, nil, {
		count = newCount,
		price = result.price,
		removed = 0,
		kept = kept,
		levelReset = levelReset,
		trophyId = donePayload.trophyId,
		trophyName = donePayload.trophyName,
		giftsReturned = 0,
	}
end

---------------------------------------------------------------------------
-- Überspringen mit Robux (Welle E 08.12.2026, Produkt RebirthFill)
---------------------------------------------------------------------------

--- (true) wenn Überspringen jetzt etwas bringt, sonst (false, Code aus Rebirth.messages). Wartet nie.
function RebirthService.canFill(player: Player): (boolean, string?)
	if not fillEnabled() or not Rebirth.enabled then
		return false, "skipDisabled"
	end
	local profile = if typeof(player) == "Instance" and player:IsA("Player") then Data.getProfile(player) else nil
	if profile == nil then
		return false, "notLoaded"
	end
	local count = countOf(profile)
	if count >= Rebirth.maxCount then
		return false, "maxReached"
	end
	if Luck.winsToFill(luckWinsOf(profile), count, luckDrawsOf(profile)) <= 0 then
		return false, "skipNotNeeded"
	end
	return true, nil
end

--[[
	Kauf-Grant "RebirthFill" (MonetizationService, innerhalb von Data.processReceipt): erhöht die Glücks-Siege so,
	dass das erspielte Glück den Deckel der Stufe erreicht (Luck.winsToFill). WARTET NIE. Etappen und Zustand
	folgen im nächsten Takt (task.defer). Rückgabe: (true) oder (false, Code). Bei false gibt MonetizationService
	den Kauf als "nicht nötig" zurück (Grant schlägt fehl, Roblox versucht es später; siehe docs/systeme/Rebirth.md).
]]
function RebirthService.fillLuck(player: Player, useCredit: boolean?): (boolean, string?)
	local can, code = RebirthService.canFill(player)
	if not can then
		return false, code
	end
	local profile = Data.getProfile(player)
	local count = countOf(profile)
	local need = Luck.winsToFill(luckWinsOf(profile), count, luckDrawsOf(profile))
	if useCredit == true then
		-- Gespeichertes Überspringen verbrauchen und auffüllen in EINEM Schritt (wartet nie).
		local ok, result = Data.update(player, function(p: any): string
			local shop = p.extra.Shop
			local credit = if type(shop) == "table" and type(shop.luckFills) == "number"
				then math.max(math.floor(shop.luckFills), 0)
				else 0
			if credit < 1 then
				return "noCredit"
			end
			shop.luckFills = credit - 1
			p.battle.luckWins = math.min((tonumber(p.battle.luckWins) or 0) + need, 1e15)
			return "ok"
		end)
		if not ok or result ~= "ok" then
			return false, if ok then result else "failed"
		end
	else
		local ok, err = Data.addLuckWins(player, need)
		if not ok then
			return false, err or "failed"
		end
	end
	print(`[RebirthService] {player.Name}: Glück aufgefüllt (+{need} Glücks-Siege, Stufe {count})`)
	task.defer(function()
		local okWorlds, errWorlds = pcall(checkWorlds, player, "luck")
		if not okWorlds then
			warn(`[RebirthService] Etappen nach Auffüllen {player.Name}: {errWorlds}`)
		end
		callService("DrawService", "refreshPlayer", nil, player)
		sendState(player, true)
	end)
	return true, nil
end

---------------------------------------------------------------------------
-- Trait wählen (Welle D 08.12.2026)
---------------------------------------------------------------------------

local function traitFail(code: string, key: string): { [string]: any }
	return { ok = false, code = code, message = Traits.messages[key] or Traits.messages.failed }
end

--[[
	Wählt Karte `index` des gespeicherten Angebots. expectedId = ID der Karte, die der Client gezeigt hat (muss
	passen). Der Server prüft alles; der Client kann keine fremde ID und kein neues Würfeln erzwingen.
	Rückgabe: { ok = true, id, stacks, name, tier, text, toast, morePending } oder { ok = false, code, message }.
	Wartet nie.
]]
function RebirthService.chooseTrait(player: Player, index: any, expectedId: any): { [string]: any }
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return traitFail("notLoaded", "notLoaded")
	end
	if states[player] == nil or not Traits.enabled then
		return traitFail("notLoaded", if Traits.enabled then "notLoaded" else "noOffer")
	end
	if type(index) ~= "number" or index ~= index or index % 1 ~= 0 or index < 1 or index > Traits.offerSize + 2 then
		return traitFail("invalidArgument", "invalidChoice")
	end
	if expectedId ~= nil and (type(expectedId) ~= "string" or #expectedId > 64) then
		return traitFail("invalidArgument", "invalidChoice")
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return traitFail("notLoaded", "notLoaded")
	end
	local owned, offer = traitRecord(profile)
	if #offer == 0 then
		return traitFail("noOffer", "noOffer")
	end
	local id = offer[index]
	if type(id) ~= "string" then
		return traitFail("invalidArgument", "invalidChoice")
	end
	if not Traits.isValidId(id) or Traits.isCapped(id, stacksOf(owned, id)) then
		-- Nur nach einer Config-Änderung möglich: Angebot ersetzen, Client zeigt die neuen Karten.
		ensureTraitOffer(player)
		task.spawn(sendState, player, true)
		return traitFail("invalidArgument", "invalidChoice")
	end
	local ok, code, chosen, stacks = Data.chooseTrait(player, index, expectedId, Traits.maxStacks(id))
	if not ok or chosen == nil then
		task.spawn(sendState, player, true)
		local reason = code or "failed"
		local key = if reason == "noOffer" or reason == "notLoaded"
			then reason
			elseif reason == "stale" or reason == "invalidArgument" or reason == "capped"
				then "invalidChoice"
			else "failed"
		return traitFail(reason, key)
	end
	-- Nachholen (Rebirths ohne Wahl): nächstes Angebot gleich speichern.
	ensureTraitOffer(player)
	local def = Traits.get(chosen)
	local total = Traits.valueFor(chosen, stacks or 1)
	local text = Traits.describe(chosen, total)
	print(`[RebirthService] {player.Name}: Trait {chosen} gewählt (Stapel {stacks})`)
	-- Glück/Chancen/Packpreise neu an den Client (CompanionService/BattleService lesen das Profil selbst).
	callService("DrawService", "refreshPlayer", nil, player)
	task.spawn(sendState, player, true)
	return {
		ok = true,
		id = chosen,
		stacks = stacks,
		level = stacks, -- Welle E 08.12.2026: Stufe = Stapel nach der Wahl
		name = if def then def.name else chosen,
		tier = if def then def.tier else "Common",
		text = text,
		toast = Rebirth.fill(Traits.texts.pickedToast, { name = if def then def.name else chosen, text = text }),
		morePending = hasPendingTrait(Data.getProfile(player)),
	}
end

---------------------------------------------------------------------------
-- Trait-Angebot neu würfeln (Welle E 08.12.2026, Produkt TraitReroll)
---------------------------------------------------------------------------

local function sameOffer(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for _, id in a do
		if table.find(b, id) == nil then
			return false
		end
	end
	return true
end

--[[
	Würfelt das OFFENE Angebot neu (höchstens 3 Versuche, damit nicht genau dieselben Karten kommen).
	useCredit = true: verbraucht im selben Schritt 1 gespeichertes Neu-Würfeln. WARTET NIE (auch im Kauf-Grant).
	Rückgabe: (true) oder (false, Code: rerollDisabled, notLoaded, noOffer, noCredit, failed).
]]
function RebirthService.rerollTraitOffer(player: Player, useCredit: boolean?): (boolean, string?)
	if not Traits.enabled or type(Traits.reroll) ~= "table" or Traits.reroll.enabled ~= true then
		return false, "rerollDisabled"
	end
	local profile = if typeof(player) == "Instance" and player:IsA("Player") then Data.getProfile(player) else nil
	if profile == nil then
		return false, "notLoaded"
	end
	local _, offer = traitRecord(profile)
	if #offer == 0 then
		return false, "noOffer"
	end
	local fresh = rollTraitOffer(profile)
	for _ = 1, 2 do
		if #fresh == 0 or not sameOffer(fresh, offer) then
			break
		end
		fresh = rollTraitOffer(profile)
	end
	if #fresh == 0 then
		return false, "failed"
	end
	local ok, result = Data.update(player, function(p: any): string
		local record = p.rebirth
		local current = record.pendingTraitOffer
		if type(current) ~= "table" or #current == 0 then
			return "noOffer"
		end
		if useCredit == true then
			local shop = p.extra.Shop
			local credit = if type(shop) == "table" and type(shop.traitRerolls) == "number"
				then math.max(math.floor(shop.traitRerolls), 0)
				else 0
			if credit < 1 then
				return "noCredit"
			end
			shop.traitRerolls = credit - 1
		end
		record.pendingTraitOffer = table.clone(fresh)
		return "ok"
	end)
	if not ok or result ~= "ok" then
		return false, if ok then result else "failed"
	end
	print(`[RebirthService] {player.Name}: Trait-Angebot neu gewürfelt ({table.concat(fresh, ", ")})`)
	-- task.defer: auch aus dem Kauf-Grant aufrufbar (der darf nie warten)
	task.defer(sendState, player, true)
	return true, nil
end

---------------------------------------------------------------------------
-- Remote-Handler
---------------------------------------------------------------------------

--[[
	Welle E 08.12.2026: Remote Rebirth.Skip (Func). Prüft, ob Überspringen etwas bringt, und öffnet das
	Kauf-Fenster für das Produkt Rebirth.luckFill.productKey (MonetizationService.requestPurchase: Chancen-Hinweis,
	Platzhalter-ID 0 = "notConfigured"). Der Grant ruft RebirthService.fillLuck.
	Antwort: wie Monetization.RequestPurchase ({ ok, code, message, ... }).
	STUDIO-TEST: mit studioTest.simulatePurchases Überspringen drücken: Glück am Deckel, Etappen offen, Preis bleibt.
]]
local function handleSkip(player: Player): any
	if not Net.rateLimit(player, "Rebirth.Skip", 1) then
		return { ok = false, code = "tooFast", message = message("tooFast") }
	end
	local can, code = RebirthService.canFill(player)
	if not can then
		local reason = code or "failed"
		return { ok = false, code = reason, message = message(reason) }
	end
	-- Gespeichertes Überspringen zuerst (gratis)
	local profile = Data.getProfile(player)
	if profile ~= nil and luckFillCredit(profile) > 0 then
		local ok, fillCode = RebirthService.fillLuck(player, true)
		if not ok then
			local reason = fillCode or "failed"
			return { ok = false, code = reason, message = message(reason) }
		end
		return { ok = true, code = "filled", message = message("skipDone"), usedCredit = true }
	end
	local result = callService("MonetizationService", "requestPurchase", nil, player, fillProductKey())
	if type(result) ~= "table" then
		return { ok = false, code = "failed", message = message("failed") }
	end
	return result
end

--[[
	Welle E 08.12.2026: Remote Rebirth.RerollTraits (Func). Mit gespeichertem Guthaben (Traits.reroll.useStored)
	sofort neu würfeln, sonst Kauf-Fenster für das Produkt Traits.reroll.productKey (Grant würfelt neu).
	Antwort: { ok, code, message, usedCredit? } bzw. die Antwort von MonetizationService.requestPurchase.
]]
local function handleRerollTraits(player: Player): any
	if not Net.rateLimit(player, "Rebirth.RerollTraits", 1) then
		return traitFail("tooFast", "tooFast")
	end
	if not Traits.enabled or type(Traits.reroll) ~= "table" or Traits.reroll.enabled ~= true then
		return traitFail("rerollDisabled", "rerollDisabled")
	end
	local profile = Data.getProfile(player)
	if profile == nil then
		return traitFail("notLoaded", "notLoaded")
	end
	local _, offer = traitRecord(profile)
	if #offer == 0 then
		return traitFail("noOffer", "noOffer")
	end
	if Traits.reroll.useStored == true and traitRerollCredit(profile) > 0 then
		local ok, code = RebirthService.rerollTraitOffer(player, true)
		if not ok then
			local reason = code or "failed"
			return traitFail(reason, if Traits.messages[reason] then reason else "failed")
		end
		return { ok = true, code = "rerolled", message = Traits.messages.rerolled, usedCredit = true }
	end
	local result = callService("MonetizationService", "requestPurchase", nil, player, Traits.reroll.productKey)
	if type(result) ~= "table" then
		return traitFail("failed", "failed")
	end
	return result
end

-- STUDIO-TEST: Rebirth, dann "Später": Fenster zu, Rebirth-Fenster zeigt "Trait wählen", nächster Rebirth ist
-- gesperrt. Spiel verlassen und neu beitreten: dieselben 3 Karten (kein Neu-Würfeln). Wählen: Trait in der
-- Übersicht, Rebirth wieder frei. Über die Konsole ChooseTrait:InvokeServer(9) oder (1, "FremdeId"): abgelehnt.
local function handleChooseTrait(player: Player, index: any, expectedId: any): any
	if not Net.rateLimit(player, "Rebirth.ChooseTrait", 2) then
		return traitFail("tooFast", "tooFast")
	end
	local ok, result = pcall(RebirthService.chooseTrait, player, index, expectedId)
	if not ok then
		warn(`[RebirthService] Trait-Wahl für {player.Name}: {result}`)
		return traitFail("failed", "failed")
	end
	return result
end

local function handleGetState(player: Player): any
	if not Net.rateLimit(player, "Rebirth.GetState", 4) then
		return nil
	end
	return buildState(player)
end

--[[
	mega fast-paced 08.12.2026: EIN Druck (ersetzt Prepare/Confirm). Führt sofort aus.
	Schutz: Rate-Limit 1 pro Sekunde, Sperre pro Spieler (busy), Mindestabstand nach einem Rebirth
	(Rebirth.confirm.cooldownSeconds, Code "tooFast") und expectedCount im Profil-Schritt.
	Antwort: { ok = true, count, giftsReturned } oder { ok = false, code, message }.
]]
local function handleRequest(player: Player): any
	if not Net.rateLimit(player, "Rebirth.Request", 1) then
		return { ok = false, code = "tooFast", message = message("tooFast") }
	end
	local state = states[player]
	if state == nil then
		return { ok = false, code = "notLoaded", message = message("notLoaded") }
	end
	local ok, code, result = RebirthService.rebirth(player)
	if not ok then
		local reason = code or "failed"
		task.spawn(sendState, player, true)
		return { ok = false, code = reason, message = message(reason) }
	end
	return {
		ok = true,
		count = if result then result.count else nil,
		giftsReturned = if result then result.giftsReturned else nil,
	}
end

---------------------------------------------------------------------------
-- Spieler
---------------------------------------------------------------------------

local function onProfileLoaded(player: Player)
	if player.Parent ~= Players then
		return
	end
	local state = ensureState(player)
	-- Bestehende Spielstände: sofort alle erreichten Welten öffnen (Grund "migration").
	local ok, err = pcall(checkWorlds, player, "migration")
	if not ok then
		warn(`[RebirthService] Welten-Prüfung beim Laden {player.Name}: {err}`)
	end
	-- Welle D 08.12.2026: Angebot nachholen/prüfen (gespeichertes Angebot bleibt, kein Neu-Würfeln)
	local traitOk, traitErr = pcall(ensureTraitOffer, player)
	if not traitOk then
		warn(`[RebirthService] Trait-Angebot beim Laden {player.Name}: {traitErr}`)
	end
	state.loadChecked = true
	sendState(player, true)
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function RebirthService:Init()
	remotes.State = Net.event(SYSTEM, "State")
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.Request = Net.func(SYSTEM, "Request")
	remotes.Done = Net.event(SYSTEM, "Done")
	remotes.WorldUnlocked = Net.event(SYSTEM, "WorldUnlocked")
	remotes.ChooseTrait = Net.func(SYSTEM, "ChooseTrait") -- Welle D 08.12.2026
	remotes.Skip = Net.func(SYSTEM, "Skip") -- Welle E 08.12.2026: Überspringen mit Robux
	remotes.RerollTraits = Net.func(SYSTEM, "RerollTraits") -- Welle E 08.12.2026: Trait-Angebot neu würfeln
end

function RebirthService:Start()
	remotes.GetState.OnServerInvoke = handleGetState
	remotes.Request.OnServerInvoke = handleRequest
	remotes.ChooseTrait.OnServerInvoke = handleChooseTrait
	remotes.Skip.OnServerInvoke = handleSkip
	remotes.RerollTraits.OnServerInvoke = handleRerollTraits
	-- Traits lädt Shared.Data/Config.Dinos beim ersten Gebrauch: jetzt laden, damit der Rebirth-Schritt nie wartet.
	pcall(Traits.rollOffer, function()
		return 0
	end, {}, nil)

	Players.PlayerAdded:Connect(function(player: Player)
		ensureState(player)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	Data.ProfileLoaded:Connect(function(player: Player)
		task.spawn(onProfileLoaded, player)
	end)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		local state = states[player]
		if state == nil or not state.loadChecked then
			return
		end
		if
			what == "battle"
			or what == "companions"
			or what == "dinos"
			or what == "rebirth"
			or what == "currency"
			or what == "worlds"
			or what == "trade"
			or what == "update"
		then
			schedule(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		ensureState(player)
		if Data.isLoaded(player) then
			task.spawn(onProfileLoaded, player)
		end
	end

	-- Regelmässig prüfen (Begleiter geändert, Sperren Kampf/Handel/Ziehung vorbei, Welten).
	task.spawn(function()
		while true do
			task.wait(math.max(finite(Worlds.checkIntervalSeconds, 10), 2))
			for player, state in states do
				if state.loadChecked and Data.isLoaded(player) then
					task.spawn(function()
						local ok, err = pcall(checkWorlds, player, "luck")
						if not ok then
							warn(`[RebirthService] Welten-Prüfung {player.Name}: {err}`)
						end
						sendState(player, false)
					end)
				end
			end
		end
	end)
end

return RebirthService
