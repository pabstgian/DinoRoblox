--!strict
-- Nur aus dem autorisierten, gegen Kampf und Handel gesperrten DevConsoleService.
-- Der Client wählt Art bzw. eigene UID. Herkunft, Besitz und Kaufstatus bleiben beim Server.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ConfigModule = Shared:WaitForChild("Config") :: ModuleScript
local Config: any = require(ConfigModule)
local Eggs: any = require(ConfigModule:WaitForChild("Eggs") :: ModuleScript)
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local Data: any = require(script.Parent:WaitForChild("Data") :: ModuleScript)

local ConsoleDinos = {}
local Leveling = Config.Leveling
local MAX_COUNT = 10

type Species = { id: string, name: string, rarity: string, portal: string, isHybrid: boolean }
local dinos: {Species} = {}
local speciesIndex: {[string]: number} = {}
local variants: {{id: string, name: string}} = {}
local variantIndex: {[string]: number} = {}

-- byId umfasst auch Secret- und Limited-Arten. Die kontogebundenen Godlys
-- behalten ihren eigenen Vergabeweg. Gegner und Drachen sind keine Dino-Arten.
local function register(def: any, hybrid: boolean)
	local rarity = GameData.getRarity(def.id)
	if not rarity or rarity == "Godly" then
		return
	end
	table.insert(dinos, {
		id = def.id, name = def.displayName, rarity = rarity,
		portal = if hybrid then "Hybrid" else def.portal, isHybrid = hybrid,
	})
end

for _, def in Config.Dinos.byId do
	if Eggs.ageIndex(def.portal) then
		register(def, false)
	end
end
for _, def in Config.Hybrids.list do
	if Config.Dinos.byId[def.parents[1]] and Config.Dinos.byId[def.parents[2]] then
		register(def, true)
	end
end
table.sort(dinos, function(a, b)
	if a.portal ~= b.portal then
		return (Eggs.ageIndex(a.portal) or math.huge) < (Eggs.ageIndex(b.portal) or math.huge)
	end
	return a.name < b.name
end)
for i, def in dinos do
	speciesIndex[def.id] = i
end
for i, def in Config.Variants.list do
	variants[i] = { id = def.id, name = def.displayName }
	variantIndex[def.id] = i
end

local function editable(profile: any, dino: any): boolean
	return dino ~= nil and dino.tradeId == nil and speciesIndex[dino.dinoId] ~= nil
		and variantIndex[dino.variant] ~= nil
		and (not Eggs.vaultAge or not Eggs.vaultAge(dino, profile.ageProgress))
end

function ConsoleDinos.catalog(player: Player)
	local profile = Data.getProfile(player)
	local owned: {{any}} = {}
	if profile then
		-- Inventare können 5000 Tiere enthalten. Namen, Varianten und Seltenheiten
		-- nur ein Mal übertragen, die Kopien referenzieren die beiden Listen.
		for uid, dino in profile.dinos do
			if editable(profile, dino) then
				table.insert(owned, {
					uid, speciesIndex[dino.dinoId], dino.level, dino.xp,
					variantIndex[dino.variant], dino.fossilized == true, dino.egg,
				})
			end
		end
		table.sort(owned, function(a, b)
			local at, bt = profile.dinos[a[1]].obtainedAt, profile.dinos[b[1]].obtainedAt
			return if at == bt then a[1] < b[1] else at > bt
		end)
	end
	return {
		dinos = dinos, ownedDinos = owned, variants = variants,
		maxDinoLevel = Leveling.maxLevel, maxDinoCount = MAX_COUNT, freeDinoSlots = Data.getFreeSlots(player),
	}
end

local function fail(message: string)
	return { ok = false, message = message }
end

local function integer(value: any, low: number, high: number): boolean
	return type(value) == "number" and value >= low and value <= high and value % 1 == 0
end

-- Die echten Kampfwerte berechnet Leveling.getStats aus diesen Feldern und
-- dem bestehenden Herkunfts-Ei. Keine wirkungslosen Werte ins Profil schreiben.
local function settings(input: any, current: any): (any, string?)
	if type(input) ~= "table" or (current and next(input) == nil) then
		return nil, "Bitte Dino-Werte angeben."
	end
	for field in input do
		if field ~= "level" and field ~= "xp" and field ~= "variant" and field ~= "fossilized"
			and (field ~= "count" or current ~= nil) then
			return nil, "Ungültiges Dino-Feld."
		end
	end
	local level = if input.level ~= nil then input.level elseif current then current.level else Leveling.startLevel
	if not integer(level, Leveling.startLevel, Leveling.maxLevel) then
		return nil, `Level muss zwischen {Leveling.startLevel} und {Leveling.maxLevel} liegen.`
	end
	local xp = if input.xp ~= nil then input.xp elseif current and current.level == level then current.xp else 0
	local maximum = math.max(0, Leveling.xpForLevel(level) - 1)
	if not integer(xp, 0, maximum) then
		return nil, `Level {level} erlaubt 0 bis {maximum} XP.`
	end
	local variant = if input.variant ~= nil then input.variant elseif current then current.variant else "None"
	if type(variant) ~= "string" or not variantIndex[variant] then
		return nil, "Unbekannte Variante."
	end
	local fossil = if input.fossilized ~= nil then input.fossilized else current ~= nil and current.fossilized == true
	if type(fossil) ~= "boolean" then
		return nil, "Ungültiger Fossil-Status."
	end
	return { level = level, xp = xp, variant = variant, fossilized = fossil }, nil
end

function ConsoleDinos.grant(player: Player, key: any, input: any)
	if type(key) ~= "string" or not speciesIndex[key] then
		return fail("Unbekannte Dino-Art.")
	end
	local spec, err = settings(input, nil)
	if not spec then
		return fail(err or "Ungültige Dino-Werte.")
	end
	local count = if input.count == nil then 1 else input.count
	if not integer(count, 1, MAX_COUNT) then
		return fail(`Bitte 1 bis {MAX_COUNT} Dinos auswählen.`)
	end
	local free = Data.getFreeSlots(player)
	if count > free then
		return fail(`Nicht genug Platz im Inventar. Freie Plätze: {free}.`)
	end

	local def = dinos[speciesIndex[key]]
	spec.dinoId = def.id
	spec.isHybrid = def.isHybrid
	-- Data prüft das ganze Paket vor dem Einfügen, erzeugt UIDs und pflegt das
	-- Lexikon. Bis zum Setzen des Handelsschutzes wartet keine dieser Funktionen.
	local uids = Data.addDinos(player, table.create(count, spec))
	if not uids then
		return fail("Dinos konnten nicht hinzugefügt werden.")
	end
	local protected = true
	for _, uid in uids do
		if not Data.setDinoLocked(player, uid, true) then
			protected = false
		end
	end
	local status = if protected then "und geschützt." else "– Schutz im Inventar prüfen!"
	return { ok = true, message = `{count}× {def.name} hinzugefügt {status}`, uid = uids[1] }
end

function ConsoleDinos.edit(player: Player, uid: any, input: any)
	local profile = Data.getProfile(player)
	local dino = if profile and type(uid) == "string" then profile.dinos[uid] else nil
	if not editable(profile, dino) then
		return fail("Dieser Dino ist nicht verfügbar. Bitte neu auswählen.")
	end
	local spec, err = settings(input, dino)
	if not spec then
		return fail(err or "Ungültige Dino-Werte.")
	end

	-- Alle Prüfungen sind abgeschlossen. Die folgenden Datenaufrufe warten nie.
	-- Das Lexikon behält auch die frühere Variante. Der Test-Schalter für den
	-- Fossil-Bonus vergibt keine Trophäen und simuliert keinen Level-Aufstieg.
	if spec.variant ~= dino.variant then
		local _, reason = Data.markLexicon(player, dino.dinoId, spec.variant, dino.isHybrid == true)
		if reason then
			return fail("Variante konnte nicht eingetragen werden.")
		end
	end
	if spec.variant ~= dino.variant or spec.fossilized ~= dino.fossilized then
		local ok = Data.update(player, function(live: any)
			local target = live.dinos[uid]
			target.variant = spec.variant
			target.fossilized = spec.fossilized
		end)
		if not ok then
			return fail("Dino konnte nicht geändert werden.")
		end
	end
	if not Data.setDinoProgress(player, uid, spec.level, spec.xp) then
		return fail("Level und XP konnten nicht geändert werden.")
	end
	local def = dinos[speciesIndex[dino.dinoId]]
	return { ok = true, message = `{def.name} aktualisiert · Level {spec.level} · {spec.xp} XP`, uid = uid }
end

return ConsoleDinos
