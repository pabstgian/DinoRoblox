--!strict
--[[
	TradeService/DinoView.luau – baut die Anzeige-Daten eines Dinos für das Handelsfenster.

	Beide Spieler sollen genau sehen, was sie geben und bekommen. Deshalb schickt der Server zu
	jedem Dino im Angebot alle Angaben fertig mit (Art, Seltenheit, Variante, Level, Fossil,
	Hybrid). Der Client muss nichts selbst nachschlagen und kann nichts davon fälschen.

	Farben (Seltenheit, Variante) stehen in Shared.Config (Rarities.byId[id].color,
	Variants.byId[id].color) und werden nicht mitgeschickt.

	Fehlt Shared.Config oder Shared.Data (anderer Agent noch nicht fertig), gelten Ersatzwerte:
	Name = ID, Seltenheit unbekannt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local function tryRequire(name: string): any
	local ok, result = pcall(function(): any
		local module = Shared:WaitForChild(name, 10)
		return (require :: any)(module)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[Trade] Shared.{name} konnte nicht geladen werden, es gelten Ersatzwerte: {tostring(result)}`)
	return nil
end

local Config: any = tryRequire("Config")
local SharedData: any = tryRequire("Data")

export type View = {
	--- nil bei Einträgen aus dem Handels-Protokoll (dort wird keine uid gemerkt).
	uid: string?,
	dinoId: string,
	--- Anzeigename der Art ("Tyrannosaurus rex", "Rexatops", "Lava-Dimetrodon").
	name: string,
	--- "Dino" | "Hybrid" | "Fantasy"
	kind: string,
	--- Seltenheits-ID (Common … Secret) oder nil, wenn unbekannt.
	rarity: string?,
	--- Anzeigename der Seltenheit ("Legendär").
	rarityName: string,
	--- 1 = häufigste … 7 = seltenste, 0 = unbekannt (zum Sortieren).
	rarityOrder: number,
	--- Varianten-ID (None, Gold, …).
	variant: string,
	variantName: string,
	level: number,
	fossilized: boolean,
	isHybrid: boolean,
	--- Nur bei Hybriden: IDs und Anzeigenamen der beiden Eltern.
	parents: { string }?,
	parentNames: { string }?,
	--- Der Dino steht im Kampf-Team bzw. ist Begleiter bzw. steht im Park seines Besitzers.
	--- Beim Abschluss des Handels verschwindet er dort automatisch.
	inTeam: boolean,
	isCompanion: boolean,
	inPark: boolean,
}

local DinoView = {}

local function tableField(root: any, ...: string): any
	local node = root
	for _, key in { ... } do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return node
end

local function dinoName(dinoId: string): string?
	local def = tableField(Config, "Dinos", "byId", dinoId)
	if type(def) == "table" and type(def.displayName) == "string" then
		return def.displayName
	end
	return nil
end

--- Anzeigename, Art ("Dino"/"Hybrid"/"Fantasy"), Eltern-IDs (nur Hybrid).
local function lookupIdentity(dinoId: string, isHybrid: boolean): (string, string, { string }?)
	local hybrid = tableField(Config, "Hybrids", "byId", dinoId)
	if type(hybrid) == "table" then
		local parents: { string }? = nil
		if type(hybrid.parents) == "table" then
			local list: { string } = {}
			for _, parentId in hybrid.parents do
				if type(parentId) == "string" then
					table.insert(list, parentId)
				end
			end
			parents = list
		end
		local name = if type(hybrid.displayName) == "string" then hybrid.displayName else dinoId
		return name, "Hybrid", parents
	end

	local name = dinoName(dinoId)
	if name ~= nil then
		return name, "Dino", nil
	end

	local fantasy = tableField(SharedData, "FantasyDinos", dinoId)
	if type(fantasy) == "table" then
		local fantasyName = if type(fantasy.name) == "string" then fantasy.name else dinoId
		return fantasyName, "Fantasy", nil
	end

	return dinoId, if isHybrid then "Hybrid" else "Dino", nil
end

--- Seltenheits-ID, Anzeigename, Reihenfolge.
local function lookupRarity(dinoId: string): (string?, string, number)
	local rarityId: any = nil
	if type(SharedData) == "table" and type(SharedData.getRarity) == "function" then
		local ok, result = pcall(SharedData.getRarity, dinoId)
		if ok and type(result) == "string" then
			rarityId = result
		end
	end
	if rarityId == nil then
		return nil, "Unbekannt", 0
	end
	local def = tableField(Config, "Rarities", "byId", rarityId)
	if type(def) == "table" then
		local name = if type(def.displayName) == "string" then def.displayName else rarityId
		local order = if type(def.order) == "number" then def.order else 0
		return rarityId, name, order
	end
	return rarityId, rarityId, 0
end

local function lookupVariantName(variantId: string): string
	local def = tableField(Config, "Variants", "byId", variantId)
	if type(def) == "table" and type(def.displayName) == "string" then
		return def.displayName
	end
	return variantId
end

local function isInPark(profile: any, uid: string): boolean
	local placements = tableField(profile, "park", "placements")
	if type(placements) ~= "table" then
		return false
	end
	for _, placement in placements do
		if type(placement) == "table" and placement.uid == uid then
			return true
		end
	end
	return false
end

local function isInList(list: any, uid: string): boolean
	return type(list) == "table" and table.find(list, uid) ~= nil
end

--- true, wenn der Dino als Begleiter gewählt ist.
function DinoView.isCompanion(profile: any, uid: string): boolean
	return type(profile) == "table" and isInList(profile.companions, uid)
end

--- true, wenn der Dino im Park steht.
function DinoView.isInPark(profile: any, uid: string): boolean
	return isInPark(profile, uid)
end

--- true, wenn der Dino im Kampf-Team steht.
function DinoView.isInTeam(profile: any, uid: string): boolean
	return type(profile) == "table" and isInList(profile.team, uid)
end

local function build(
	uid: string?,
	dinoId: string,
	variant: string,
	level: number,
	fossilized: boolean,
	isHybrid: boolean,
	profile: any
): View
	local name, kind, parents = lookupIdentity(dinoId, isHybrid)
	local rarityId, rarityName, rarityOrder = lookupRarity(dinoId)

	local parentNames: { string }? = nil
	if parents ~= nil then
		local names: { string } = {}
		for _, parentId in parents do
			table.insert(names, dinoName(parentId) or parentId)
		end
		parentNames = names
	end

	local owned = uid ~= nil and profile ~= nil
	return {
		uid = uid,
		dinoId = dinoId,
		name = name,
		kind = kind,
		rarity = rarityId,
		rarityName = rarityName,
		rarityOrder = rarityOrder,
		variant = variant,
		variantName = lookupVariantName(variant),
		level = level,
		fossilized = fossilized,
		isHybrid = isHybrid or kind == "Hybrid",
		parents = parents,
		parentNames = parentNames,
		inTeam = owned and DinoView.isInTeam(profile, uid :: string),
		isCompanion = owned and DinoView.isCompanion(profile, uid :: string),
		inPark = owned and isInPark(profile, uid :: string),
	}
end

--- Anzeige-Daten für einen Dino aus dem Profil seines Besitzers.
function DinoView.fromDino(dino: any, ownerProfile: any): View
	return build(
		if type(dino.uid) == "string" then dino.uid else nil,
		if type(dino.dinoId) == "string" then dino.dinoId else "?",
		if type(dino.variant) == "string" then dino.variant else "None",
		if type(dino.level) == "number" then dino.level else 1,
		dino.fossilized == true,
		dino.isHybrid == true,
		ownerProfile
	)
end

--- Kurzform für das Handels-Protokoll im Spielstand (nur JSON-taugliche Werte, ohne uid).
function DinoView.toCompact(view: View): { [string]: any }
	return {
		dinoId = view.dinoId,
		variant = view.variant,
		level = view.level,
		fossilized = view.fossilized,
		isHybrid = view.isHybrid,
	}
end

--- Anzeige-Daten aus einem Protokoll-Eintrag (Gegenstück zu toCompact). nil bei kaputten Daten.
function DinoView.fromCompact(entry: any): View?
	if type(entry) ~= "table" or type(entry.dinoId) ~= "string" then
		return nil
	end
	return build(
		nil,
		entry.dinoId,
		if type(entry.variant) == "string" then entry.variant else "None",
		if type(entry.level) == "number" then entry.level else 1,
		entry.fossilized == true,
		entry.isHybrid == true,
		nil
	)
end

return DinoView
