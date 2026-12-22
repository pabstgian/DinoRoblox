--!strict
--[[
	LabService/Evaluate.luau – prüft ein Eltern-Paar und baut die Vorschau.

	Wird von Vorschau UND Fusion benutzt: Beide rechnen also identisch.

	WICHTIG (Duplizieren verhindern):
	- getExternalState() fragt andere Dienste (Kampf, Handel). Das darf warten.
	- run() liest nur den Spielstand und WARTET NIE. Wer danach sofort Data.exchange aufruft,
	  hat zwischen Prüfung und Tausch keine Lücke. Data.exchange prüft Besitz, Handel-Sperre,
	  Schutz und Guthaben zusätzlich selbst und atomar.
	- run() ändert nichts am Spielstand.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerRoot = ServerScriptService:WaitForChild("Server")

local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local LabConfig = require(Shared:WaitForChild("Config"):WaitForChild("Lab") :: ModuleScript)
-- Welle D 08.12.2026: Rebirth-Trait "Fusion günstiger" (nicht in Config/init.luau, direkt laden)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Traits = require(Shared:WaitForChild("Config"):WaitForChild("Traits") :: ModuleScript) :: any
local StatsData = require(Shared:WaitForChild("Data") :: ModuleScript)
local ProfileTypes = require(Shared:WaitForChild("Types"):WaitForChild("Profile") :: ModuleScript)
local Data = require(ServerRoot:WaitForChild("Data") :: ModuleScript)

type DinoInstance = ProfileTypes.DinoInstance
type Profile = ProfileTypes.Profile
type Payload = { [string]: any }

export type ExternalState = {
	inBattle: boolean,
	trading: boolean,
	--- LevelingService.getStats, falls vorhanden (reine Rechnung).
	getStats: ((...any) -> ...any)?,
}

export type Evaluation = {
	--- false = Anfrage ungültig (kein Vorschau-Inhalt, nur errorCode/errorText).
	ok: boolean,
	errorCode: string?,
	errorText: string?,
	--- true = Fusion wäre jetzt erlaubt (keine Blocker, Hybrid vorhanden).
	canFuse: boolean,
	--- Vorschau für den Client (nur einfache Daten, keine Verweise auf den Spielstand).
	preview: Payload?,
	--- Schlüssel, der den geprüften Zustand beschreibt (nur wenn es einen Hybriden gibt).
	previewKey: string?,
	--- Beschreibung des neuen Dinos für Data.exchange (nur wenn canFuse).
	spec: Payload?,
	cost: number,
}

local Evaluate = {}

---------------------------------------------------------------------------
-- Andere Dienste (verzögert laden, in pcall, Standard = nicht beschäftigt)
---------------------------------------------------------------------------

--- Lädt eine Funktion eines anderen Dienstes oder liefert nil (Dienst/Funktion fehlt).
--- require kann warten (Dienst lädt noch): nur über getExternalState aufrufen.
local function resolveServiceFunction(serviceName: string, functionName: string): ((...any) -> ...any)?
	local servicesFolder = ServerRoot:FindFirstChild("Services")
	local moduleScript = if servicesFolder then servicesFolder:FindFirstChild(serviceName) else nil
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		return nil
	end
	local okRequire, service = pcall(require, moduleScript)
	if not okRequire or type(service) ~= "table" then
		return nil
	end
	local fn = service[functionName]
	if type(fn) ~= "function" then
		return nil
	end
	return fn
end

local function askService(serviceName: string, functionName: string, player: Player): boolean
	local fn = resolveServiceFunction(serviceName, functionName)
	if fn == nil then
		return false
	end
	local okCall, result = pcall(fn, player)
	return okCall and result == true
end

--- Fragt Kampf- und Handelsdienst und lädt LevelingService.getStats. DARF WARTEN.
--- Danach run() aufrufen (wartet nicht).
function Evaluate.getExternalState(player: Player): ExternalState
	local inBattle = askService("BattleService", "isInBattle", player)
	local trading = askService("TradeService", "isTrading", player)
	return {
		inBattle = inBattle,
		trading = trading,
		getStats = resolveServiceFunction("LevelingService", "getStats"),
	}
end

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function isUid(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= 64
end

local function nameOf(dinoId: string): string
	local dino = Config.Dinos.get(dinoId)
	if dino then
		return dino.displayName
	end
	local hybrid = Config.Hybrids.get(dinoId)
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

local function rarityOrder(rarityId: string?): number
	if rarityId == nil then
		return 0
	end
	local rarity = Config.Rarities.get(rarityId)
	return if rarity then rarity.order else 0
end

local function variantName(variantId: string): string
	local variant = Config.Variants.get(variantId)
	return if variant then variant.displayName else variantId
end

--- Werte eines Dinos. Nimmt LevelingService.getStats, wenn vorhanden (gleiche Zahlen wie im Kampf),
--- sonst die Basiswerte auf dem Level aus Shared.Data. Lädt keine Module (kann nicht warten).
local function statsOf(dino: DinoInstance, external: ExternalState): { [string]: number }?
	local getStats = external.getStats
	if getStats ~= nil then
		local okCall, stats = pcall(getStats, dino)
		if
			okCall
			and type(stats) == "table"
			and type(stats.hp) == "number"
			and type(stats.attack) == "number"
			and type(stats.defense) == "number"
			and type(stats.speed) == "number"
		then
			return { hp = stats.hp, attack = stats.attack, defense = stats.defense, speed = stats.speed }
		end
	end
	local base = StatsData.getStatsAtLevel(dino.dinoId, dino.level)
	if base then
		return { hp = base.hp, attack = base.attack, defense = base.defense, speed = base.speed }
	end
	return nil
end

local function isInList(list: { string }, uid: string): boolean
	return table.find(list, uid) ~= nil
end

local function isInPark(profile: Profile, uid: string): boolean
	for _, placement in profile.park.placements do
		if placement.uid == uid then
			return true
		end
	end
	return false
end

--- Hat der Spieler diesen Hybriden schon einmal selbst erschaffen? (profile.extra.Lab.created)
function Evaluate.hasCreated(profile: Profile, hybridId: string): boolean
	local lab = profile.extra.Lab
	if type(lab) ~= "table" then
		return false
	end
	local created = lab.created
	return type(created) == "table" and created[hybridId] == true
end

--- Kennt der Spieler diesen Hybriden schon (selbst erschaffen oder eine Variante im Lexikon, z. B. ertauscht)?
--- Nur Anzeige: der Fuser zeigt dann Bild und Name statt Silhouette (Phase 2 UI, 09.12.2026).
function Evaluate.isDiscovered(profile: Profile, hybridId: string): boolean
	if Evaluate.hasCreated(profile, hybridId) then
		return true
	end
	local lexicon = (profile :: any).lexicon
	local book = if type(lexicon) == "table" then (if Dragons.isDragon(hybridId) then lexicon.dinos else lexicon.hybrids) else nil
	local entry = if type(book) == "table" then book[hybridId] else nil
	if type(entry) == "table" then
		for _, has in entry do
			if has == true then
				return true
			end
		end
	end
	return false
end

--- Level des neuen Hybriden nach LabConfig.result.
local function resultLevel(a: DinoInstance, b: DinoInstance): number
	local mode = LabConfig.result.levelMode
	local level: number
	if mode == "ParentMax" then
		level = math.max(a.level, b.level)
	elseif mode == "ParentAverage" then
		level = math.floor((a.level + b.level) / 2)
	else
		level = LabConfig.result.level
	end
	return math.clamp(math.floor(level), 1, Config.Leveling.maxLevel)
end

--- 15.12.2026 (Wunsch des Nutzers): Die Variante wird vererbt. Der Hybrid bekommt zu je 50 % die Variante von
--- Elternteil A oder B (zwei Regenbogen = 100 % Regenbogen, Regenbogen + normal = 50/50, Regenbogen + Gold = 50/50).
local function parentVariant(dino: DinoInstance): string
	return if Config.Variants.isValidId(dino.variant) then dino.variant else "None"
end

local function variantLabel(variantId: string): string
	return if variantId == "None" then "normal" else variantName(variantId)
end

local function variantChances(a: string, b: string): ({ Payload }, string)
	if a == b then
		return { { id = a, name = variantLabel(a), percent = 100 } }, `100 % {variantLabel(a)}`
	end
	return {
		{ id = a, name = variantLabel(a), percent = 50 },
		{ id = b, name = variantLabel(b), percent = 50 },
	}, `50 % {variantLabel(a)}, 50 % {variantLabel(b)}`
end

local function resultVariant(): string
	local variantId = LabConfig.result.variant
	if Config.Variants.isValidId(variantId) then
		return variantId
	end
	return "None"
end

local function describeParent(dino: DinoInstance, external: ExternalState): Payload
	local rarityId = StatsData.getRarity(dino.dinoId)
	local rarity = if rarityId then Config.Rarities.get(rarityId) else nil
	return {
		uid = dino.uid,
		dinoId = dino.dinoId,
		name = nameOf(dino.dinoId),
		isHybrid = dino.isHybrid,
		rarity = rarityId,
		rarityName = if rarity then rarity.displayName else nil,
		variant = dino.variant,
		variantName = variantName(dino.variant),
		level = dino.level,
		fossilized = dino.fossilized,
		stats = statsOf(dino, external),
	}
end

--- Schlüssel des geprüften Zustands. Unabhängig von der Reihenfolge der Eltern.
local function buildPreviewKey(hybridId: string, cost: number, a: DinoInstance, b: DinoInstance): string
	local function part(dino: DinoInstance): string
		return `{dino.uid}/{dino.dinoId}/{dino.variant}/{dino.level}/{if dino.fossilized then 1 else 0}`
	end
	local partA = part(a)
	local partB = part(b)
	if partA > partB then
		partA, partB = partB, partA
	end
	return `{hybridId}|{cost}|{partA}|{partB}`
end

--- Faktor für die Anzeige: 1.712 -> "1,7".
local function formatFactor(value: number): string
	return (string.gsub(string.format("%.1f", value), "%.", ","))
end

local function ratingOf(dinoId: string, level: number, variant: string?, fossilized: boolean?): number?
	local okCall, rating = pcall(StatsData.getCombatRating, dinoId, level, variant, fossilized)
	if okCall and type(rating) == "number" and rating == rating and rating > 0 then
		return rating
	end
	return nil
end

--- Stärke-Vergleich Eltern gegen Hybrid (fast-paced 07.12.2026). Kampfwert = Data.getCombatRating
--- (wie tools/sim/audit.py). "jetzt" = Eltern mit ihrem Level, ihrer Variante und Fossil, Hybrid wie er entsteht.
--- "gleiches Level" = beide auf dem Hybrid-Level ohne Variante (die Designer-Vorgabe ×1,5 bis ×2).
--- nil, wenn ein Kampfwert fehlt. STUDIO-TEST: Texte und Zahlen im Labor-Fenster ansehen.
local function buildComparison(
	hybridId: string,
	level: number,
	variantId: string,
	parentDinos: { DinoInstance }
): Payload?
	local T = LabConfig.texts
	local hybridNow = ratingOf(hybridId, level, variantId, false)
	if hybridNow == nil then
		return nil
	end
	local parentRows: { Payload } = {}
	local strongerId: string? = nil
	local strongerSame = 0
	local strongestNowId: string? = nil
	local strongestNowLevel = 0
	local strongestNowRating = 0
	for _, dino in parentDinos do
		local now = ratingOf(dino.dinoId, dino.level, dino.variant, dino.fossilized)
		local same = ratingOf(dino.dinoId, level, "None", false)
		if now == nil or same == nil then
			return nil
		end
		table.insert(parentRows, {
			uid = dino.uid,
			name = nameOf(dino.dinoId),
			level = dino.level,
			rating = math.floor(now + 0.5),
			ratingSameLevel = math.floor(same + 0.5),
		})
		if same > strongerSame then
			strongerId, strongerSame = dino.dinoId, same
		end
		if now > strongestNowRating then
			strongestNowId, strongestNowLevel, strongestNowRating = dino.dinoId, dino.level, now
		end
	end
	if strongerId == nil or strongestNowId == nil then
		return nil
	end
	local factorSame = hybridNow / strongerSame
	local factorNow = hybridNow / strongestNowRating
	local text: string
	if factorNow < 1 then
		text = LabConfig.format(T.strengthWeaker, {
			name = nameOf(strongestNowId),
			level = strongestNowLevel,
			factor = formatFactor(factorNow),
		})
	else
		text = LabConfig.format(T.strengthStronger, { name = nameOf(strongestNowId), factor = formatFactor(factorNow) })
	end
	return {
		hybridRating = math.floor(hybridNow + 0.5),
		parents = parentRows,
		--- Hybrid / stärkerer Elternteil, beide auf dem Hybrid-Level ohne Variante.
		factorSameLevel = factorSame,
		factorSameLevelText = formatFactor(factorSame),
		sameLevelText = LabConfig.format(T.strengthSameLevel, {
			name = nameOf(strongerId),
			factor = formatFactor(factorSame),
		}),
		--- Hybrid / stärkster Elternteil so wie er jetzt ist (Level, Variante, Fossil).
		factorNow = factorNow,
		hybridWeakerNow = factorNow < 1,
		text = text,
	}
end

local function fail(code: string, text: string): Evaluation
	return {
		ok = false,
		errorCode = code,
		errorText = text,
		canFuse = false,
		preview = nil,
		previewKey = nil,
		spec = nil,
		cost = 0,
	}
end

---------------------------------------------------------------------------
-- Prüfung
---------------------------------------------------------------------------

--- Prüft das Paar und baut die Vorschau. WARTET NIE, ändert nichts.
--- `uidA`/`uidB` kommen vom Client und sind beliebig (any).
function Evaluate.run(player: Player, uidA: any, uidB: any, external: ExternalState): Evaluation
	local T = LabConfig.texts

	if not isUid(uidA) or not isUid(uidB) then
		return fail("invalidArgument", T.invalidArgument)
	end
	if uidA == uidB then
		return fail("sameDino", T.sameDino)
	end
	local profile: Profile? = Data.getProfile(player)
	if profile == nil then
		return fail("notLoaded", T.notLoaded)
	end
	local dinoA: DinoInstance? = profile.dinos[uidA]
	local dinoB: DinoInstance? = profile.dinos[uidB]
	if dinoA == nil or dinoB == nil then
		return fail("notOwned", T.notOwned)
	end

	local currencyInfo = Config.Economy.currency
	local blockers: { Payload } = {}
	local warnings: { Payload } = {}

	local function block(code: string, text: string, uid: string?)
		table.insert(blockers, { code = code, text = text, uid = uid })
	end

	-- 1. Sperren des Spielers
	if external.inBattle then
		block("inBattle", T.inBattle, nil)
	end
	if external.trading or Data.isTradeBusy(player) then
		block("tradeBusy", T.tradeBusy, nil)
	end

	-- 2. Sperren der einzelnen Dinos
	local parentDinos: { DinoInstance } = { dinoA, dinoB }
	local parents: { Payload } = {}
	for _, dino in parentDinos do
		table.insert(parents, describeParent(dino, external))
		local vars = { name = nameOf(dino.dinoId) }
		if dino.tradeId ~= nil then
			block("inTrade", LabConfig.format(T.inTrade, vars), dino.uid)
		end
		if dino.locked == true then
			block("locked", LabConfig.format(T.locked, vars), dino.uid)
		end
		if LabConfig.blockIfInTeam and isInList(profile.team, dino.uid) then
			block("inTeam", LabConfig.format(T.inTeam, vars), dino.uid)
		end
		if LabConfig.blockIfCompanion and isInList(profile.companions, dino.uid) then
			block("isCompanion", LabConfig.format(T.isCompanion, vars), dino.uid)
		end
		if LabConfig.blockIfInPark and isInPark(profile, dino.uid) then
			block("inPark", LabConfig.format(T.inPark, vars), dino.uid)
		end
	end

	-- 3. Gibt es einen Hybriden?
	local hybridDef: any = nil
	local noHybridCode = "noHybrid"
	local noHybridText = T.noHybrid
	if dinoA.isHybrid or dinoB.isHybrid or Dragons.kindOf(dinoA.dinoId) == "Hybrid" or Dragons.kindOf(dinoB.dinoId) == "Hybrid" then
		noHybridText = T.noHybridParentIsHybrid
	elseif dinoA.dinoId == dinoB.dinoId then
		noHybridText = T.noHybridSameSpecies
	else
		-- 22.12.2026: zwei Drachen ergeben einen Hybrid-Drachen (Config/DragonHybrids), nur in der Drachenwelt (dort zahlt man Crystals)
		hybridDef = Config.Hybrids.getHybridFor(dinoA.dinoId, dinoB.dinoId) or Dragons.getHybridFor(dinoA.dinoId, dinoB.dinoId)
	end
	local isDragonHybrid = hybridDef ~= nil and Dragons.isDragon(hybridDef.id)
	if isDragonHybrid and not Dragons.isActive(player) then
		block("otherWorld", "Dragons can only be fused in the Dragon World.", nil)
	end
	local statsTable: any = if isDragonHybrid then StatsData.DinoStats else StatsData.HybridStats
	local hybridStat = if hybridDef then statsTable[hybridDef.id] else nil
	if hybridDef ~= nil and hybridStat == nil then
		-- In der Config gelistet, aber ohne Werte: nicht erschaffbar.
		hybridDef = nil
		noHybridCode = "hybridUnavailable"
		noHybridText = T.hybridUnavailable
	end
	if hybridDef == nil then
		block(noHybridCode, noHybridText, nil)
	end

	-- 4. Kosten (fast-paced 07.12.2026): nach der Seltenheit des selteneren Elternteils (= Hybrid-Seltenheit)
	local rarityA = StatsData.getRarity(dinoA.dinoId)
	local rarityB = StatsData.getRarity(dinoB.dinoId)
	local costRarity = if hybridStat ~= nil then hybridStat.rarity else Config.Economy.rarerRarity(rarityA, rarityB)
	-- Welle D 08.12.2026: Rebirth-Trait "Fusion günstiger" (aus dem Profil, gedeckelt; Vorschau-Schlüssel enthält ihn)
	-- 21.12.2026: in der Drachenwelt Crystals (× Dragons.fossilFactor)
	local worldFactor = Dragons.scaled(player, 1, "Fossils")
	local cost = Traits.discounted(LabConfig.getCost(costRarity, costRarity) * worldFactor, Traits.forProfile(profile).fusionDiscount)
	local balance = profile.currency
	local missing = math.max(0, cost - balance)
	if missing > 0 then
		block(
			"insufficientFunds",
			LabConfig.format(T.insufficientFunds, {
				missing = missing,
				cost = cost,
				currency = currencyInfo.displayName,
			}),
			nil
		)
	end

	-- 5. Hybrid, Warnungen, Schlüssel
	local hybridInfo: Payload? = nil
	local spec: Payload? = nil
	local previewKey: string? = nil
	local level = 1
	local variantA, variantB = "None", "None"
	if hybridDef ~= nil and hybridStat ~= nil then
		level = resultLevel(dinoA, dinoB)
		variantA, variantB = parentVariant(dinoA), parentVariant(dinoB)
		-- Vorschau: bei gleicher Variante sicher diese, sonst die Standard-Variante (gewürfelt wird beim Fusionieren)
		local variantId = if variantA == variantB then variantA else resultVariant()
		local chances, chanceText = variantChances(variantA, variantB)
		local previewDino: DinoInstance = {
			uid = "preview",
			dinoId = hybridDef.id,
			variant = variantId,
			level = level,
			xp = 0,
			fossilized = false,
			isHybrid = not isDragonHybrid, -- Hybrid-Drachen stehen in DinoStats (Dragons.kindOf)
			obtainedAt = 0,
		}
		local rarity = Config.Rarities.get(hybridStat.rarity)
		hybridInfo = {
			dinoId = hybridDef.id,
			name = hybridDef.displayName,
			rarity = hybridStat.rarity,
			rarityName = if rarity then rarity.displayName else hybridStat.rarity,
			strength = hybridDef.strength,
			level = level,
			variant = variantId,
			variantName = variantName(variantId),
			stats = statsOf(previewDino, external),
			special = { name = hybridStat.special.name, description = hybridStat.special.description },
			passive = if hybridStat.passive then { description = hybridStat.passive.description } else nil,
			--- true = noch nie selbst erschaffen -> Enthüllungs-Animation.
			firstTime = not Evaluate.hasCreated(profile, hybridDef.id),
			--- true = schon bekannt (erschaffen oder im Lexikon) -> Fuser zeigt Bild und Name, sonst Silhouette.
			discovered = Evaluate.isDiscovered(profile, hybridDef.id),
			--- Stärke-Vergleich Eltern gegen Hybrid (nil, wenn ein Kampfwert fehlt).
			comparison = buildComparison(hybridDef.id, level, variantId, parentDinos),
			--- 15.12.2026: Chancen der Variante (Liste { id, name, percent }) und Satz dazu
			variantChances = chances,
			variantText = LabConfig.format(T.variantChance, { chances = chanceText }),
		}
		spec = {
			dinoId = hybridDef.id,
			variant = variantId,
			level = level,
			xp = 0,
			isHybrid = not isDragonHybrid,
			fossilized = false,
		}
		previewKey = buildPreviewKey(hybridDef.id, cost, dinoA, dinoB)

		local levelFrom = LabConfig.warnings.levelFrom
		local rarityFromOrder = rarityOrder(LabConfig.warnings.rarityFrom)
		-- 15.12.2026: Variante wird vererbt -> ein klarer Satz mit den Chancen, ganz vorne (auch in der Bestätigung)
		if variantA ~= "None" or variantB ~= "None" then
			table.insert(warnings, 1, {
				code = "variantChance",
				severity = "high",
				text = LabConfig.format(T.variantChance, { chances = select(2, variantChances(variantA, variantB)) }),
			})
		end
		for _, dino in parentDinos do
			local parentName = nameOf(dino.dinoId)
			-- 19.12.2026: Dinos aus Team und Park sind erlaubt; die Fusion nimmt sie dort heraus (ProfileOps.deleteDino)
			local places: { string } = {}
			-- 22.12.2026: auch das Team der anderen Welt (Dragons.restingTeam)
			if isInList(profile.team, dino.uid) or isInList(profile.companions, dino.uid) or isInList(Dragons.restingTeam(profile), dino.uid) then
				table.insert(places, T.placeTeam)
			end
			if isInPark(profile, dino.uid) then
				table.insert(places, T.placePark)
			end
			if #places > 0 then
				table.insert(warnings, {
					code = "leavesPlaces",
					severity = "high",
					uid = dino.uid,
					text = LabConfig.format(T.leavesPlaces, { name = parentName, places = table.concat(places, " and ") }),
				})
			end
			if dino.fossilized then
				table.insert(warnings, {
					code = "fossilized",
					severity = "high",
					uid = dino.uid,
					text = LabConfig.format(T.fossilized, { name = parentName }),
				})
			end
			if dino.level >= levelFrom and dino.level > level then
				table.insert(warnings, {
					code = "levelLost",
					severity = "high",
					uid = dino.uid,
					text = LabConfig.format(
						T.levelLost,
						{ name = parentName, level = dino.level, resultLevel = level }
					),
				})
			end
			local parentRarityId = StatsData.getRarity(dino.dinoId)
			if rarityFromOrder > 0 and rarityOrder(parentRarityId) >= rarityFromOrder then
				local parentRarity = if parentRarityId then Config.Rarities.get(parentRarityId) else nil
				table.insert(warnings, {
					code = "rareParent",
					severity = "info",
					uid = dino.uid,
					text = LabConfig.format(T.rareParent, {
						name = parentName,
						rarity = if parentRarity then parentRarity.displayName else "?",
					}),
				})
			end
		end
	end

	local canFuse = #blockers == 0 and hybridInfo ~= nil and spec ~= nil

	local preview: Payload = {
		ok = true,
		canFuse = canFuse,
		hasHybrid = hybridInfo ~= nil,
		--- Hauptsatz für den Spieler, wenn es keinen Hybriden gibt (sonst nil).
		message = if hybridInfo == nil then noHybridText else nil,
		parents = parents,
		hybrid = hybridInfo,
		cost = cost,
		currencyId = currencyInfo.id,
		currencyName = currencyInfo.displayName,
		currencyBalance = balance,
		canAfford = missing == 0,
		missing = missing,
		--- uids, die bei der Fusion verbraucht werden.
		consumes = { dinoA.uid, dinoB.uid },
		consumesText = LabConfig.format(T.consumes, {
			a = nameOf(dinoA.dinoId),
			b = nameOf(dinoB.dinoId),
			cost = cost,
			currency = currencyInfo.displayName,
		}),
		warnings = warnings,
		blockers = blockers,
		--- Für Lab.Fuse mitschicken (bestätigt: "ich habe genau diese Vorschau gesehen").
		previewKey = previewKey,
	}

	return {
		ok = true,
		errorCode = nil,
		errorText = nil,
		canFuse = canFuse,
		preview = preview,
		previewKey = previewKey,
		spec = if canFuse then spec else nil,
		cost = cost,
		--- 15.12.2026: die beiden möglichen Varianten (LabService würfelt beim Fusionieren)
		variantOptions = if canFuse then { variantA, variantB } else nil,
	}
end

--- 15.12.2026: für LabService (Ergebnis nach dem Würfeln der Variante)
Evaluate.variantName = variantName
Evaluate.statsOf = statsOf

return Evaluate
