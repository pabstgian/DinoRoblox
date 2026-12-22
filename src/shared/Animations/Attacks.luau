--!strict
--[[
	Animations/Attacks – Angriffs-Rezepte je Dino, Hybrid und Boss (Angriffsanimationen 11.12.2026).

	Daten: Animations/AttackRecipes.luau (ein Eintrag je Art bzw. Hybrid). Hier stehen nur Nachschlagen, Stufen,
	Farben und Ersatzwerte. Gelesen von Actions.luau (Bewegung, Shared) und BattleUIController/AttackFx (Effekte,
	Client). Doku mit Tabelle aller Angriffe: docs/systeme/Animations.md Abschnitt 11.

	    local Attacks = require(ReplicatedStorage.Shared.Animations.Attacks)
	    Attacks.get("TyrannosaurusRex")            -> Rezept { normal, bubble, super?, … } (nie nil: Ersatz)
	    Attacks.part("TyrannosaurusRex", "Special") -> Teil-Rezept für den Clip ("Attack", "Special", "Super")
	    Attacks.tier("TyrannosaurusRex", isBoss)   -> Bewegungs-Stufe 1..5
	    Attacks.fxTier(id, isBoss)                 -> Effekt-Stufe 1..5 (Hybride mindestens 4, Bosse 5)
	    Attacks.color("fire")                      -> Color3

	Stufen (Prompt "Abstufung nach Seltenheit"): 1 Gewöhnlich/Ungewöhnlich, 2 Selten/Episch, 3 Legendär,
	4 Mythisch, 5 Secret und Bosse. Hybride: Bewegung nach ihrer Seltenheit, Effekt mindestens 4 (Auftrag
	11.12.2026: "Jeder Hybrid soll einen eigenen extrem speziellen VFX kriegen").
	Trainer-Kreaturen übernehmen das Rezept von attackFrom mit eigenen Farben und zusätzlichem Super-Effekt.
]]

local Recipes = require(script.Parent:WaitForChild("AttackRecipes") :: ModuleScript)
-- 19.12.2026: Signatur-Angriff je Art (3D-Szenen, Einschläge), Hybride mischen beide Eltern
local Signatures = require(script.Parent:WaitForChild("AttackSignatures") :: ModuleScript) :: any

local CreatureStats = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("CreatureStats") :: ModuleScript)

-- Nur visuelle Verstärkung der Trainer-Super. Bewegung, Treffer und Grundeffekte
-- kommen aus attackFrom. Keine zweite Kopie der 48 Choreografien pflegen.
local FINISH = {
	-- Trias
	GlutPlateosaurus = "flames", UrzeitWolf = "claw", VulkanEchse = "spikeBurst",
	SandRaptor = "dust", FeuerFlugsaurier = "feathers", AscheCoelophysis = "smoke",
	KnochenRaptor = "bite", FeuerRaptor = "flames", GlutDilophosaurus = "burst",
	UrzeitHerrerasaurus = "bite", LavahornDinosaurier = "explosion", Ignathor = "crack",
	-- Jura
	StachelRaptor = "leaves", SumpfRauisuchier = "splash", GiftSalamander = "mist",
	Dornenechse = "leaves", PanzerAmphibie = "geyser", SchildkroetenDino = "wave",
	SteinPanzerechse = "crack", Brontar = "burst", PanzerStegosaurus = "crack",
	Spharion = "roarWave", Gorath = "claw", Terragorn = "spikeBurst",
	-- Kreide
	BlitzRaptor = "chain", GiftCeratops = "mist", SchattenRaptor = "sigil",
	FelsTriceratops = "spikeBurst", EisenAnkylosaurus = "sparks:3", Magmarok = "flames",
	DonnerPteranodon = "storm", Mammorok = "dust", StachelTriceratops = "shock",
	Ignarok = "explosion", Hydragon = "leaves", NachtSpinosaurus = "chain",
	-- Eiszeit
	FrostBison = "frost", EisNashorn = "spikeBurst", Eiswolf = "mist",
	KristallEchse = "sparkles", FrostSaebelzahntiger = "bite", Frostgar = "frost",
	PanzerMammut = "mist", Schneeraptor = "frost", EisGolem = "shock",
	Chimorax = "storm", FrostDrache = "roarWave", Mammutrex = "crack",
} :: { [string]: string }

-- Einmal beim Laden auflösen. Eigene Rezepte haben Vorrang. Die Originale
-- bleiben unverändert, auch wenn derselbe Dino auf der Spielerseite kämpft.
local resolved: { [string]: any } = table.clone(Recipes.list)
local sourceIds: { [string]: string } = {}
for id, creature in CreatureStats.list do
	if not resolved[id] then
		local rec = CreatureStats.attackRecipe(id, Recipes.list)
		if rec and rec.bubble then
			sourceIds[id] = creature.attackFrom
			if not rec.super then
				local super = table.clone(rec.bubble)
				super.fx = table.clone(rec.bubble.fx or {})
				super.scale = (rec.bubble.scale or 1) * 1.15
				local accent = FINISH[id]
				if accent and not table.find(super.fx, accent) then
					table.insert(super.fx, accent)
				end
				rec.super = super
			end
			resolved[id] = rec
		else
			warn(`[Attacks] Fehlendes Rezept für {id} ({creature.attackFrom})`)
		end
	end
end

-- 20.12.2026: Drachen kämpfen wie ihre Dino-Art, bis sie ein eigenes Rezept haben (Config/Dragons)
local Dragons = (require :: any)(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Dragons"))
if Dragons.live then
	-- 21.12.2026: eigenes Rezept und eigene Szene je Drache (Schlüssel = Modell-Name)
	local own = (require :: any)(script.Parent:WaitForChild("DragonAttacks")).list
	for id, slot in Dragons.byId do
		local entry = own[slot.model]
		if entry and not resolved[id] then
			resolved[id] = entry.recipe
			Signatures.add(id, entry.signature)
		end
		if not resolved[id] and resolved[slot.dino] and not slot.parents then -- Fusions-Hybride: Mischung der Eltern (parentsOf)
			resolved[id] = resolved[slot.dino]
			sourceIds[id] = slot.dino
		end
	end
end

-------------------------------------------------------------------------------- Hybride aus den Eltern (19.12.2026)
-- Eltern aus Config.Hybrids (byId[id].parents). Spät geladen, damit Config und Animationen sich nicht gegenseitig
-- laden. Neue Hybride ohne eigenes Rezept bekommen hier automatisch eines.
local hybridById: any = nil
local function parentsOf(id: string): { string }?
	if hybridById == nil then
		local ok, result = pcall(function()
			local config = script.Parent.Parent:WaitForChild("Config", 5)
			local m = config and config:FindFirstChild("Hybrids")
			return if m then (require(m :: ModuleScript) :: any) else nil
		end)
		local byId: any = {}
		if ok and type(result) == "table" then
			for key, entry in result.byId or {} do
				byId[key] = entry
			end
			for _, entry in result.list or {} do
				if type(entry) == "table" and entry.id then
					byId[entry.id] = entry
				end
			end
		end
		if Dragons.live then -- 22.12.2026: Hybrid-Drachen aus dem Labor
			for _, def in Dragons.fusions do
				byId[def.id] = def
			end
		end
		hybridById = byId
	end
	local entry = hybridById[id]
	local parents = entry and entry.parents
	return if type(parents) == "table" and parents[1] and parents[2] then parents else nil
end

--- Teil-Rezept aus zwei Eltern: Bewegung und Takt von a, zweite Bewegung und Eigenheiten von b.
local function mixPart(a: any, b: any): any
	local out = table.clone(a)
	local ma = if type(a.move) == "table" then a.move[1] else a.move
	local mb = if type(b.move) == "table" then b.move[1] else b.move
	local hits = tonumber(a.hits) or 1
	out.move = if hits >= 2 then { ma, mb } else (if ma == mb then ma else mb)
	out.follow = b.follow or a.follow
	out.tilt = a.tilt or b.tilt
	out.twist = b.twist or a.twist
	return out
end

local function hybridRecipe(id: string): any
	local parents = parentsOf(id)
	if parents == nil then
		return nil
	end
	local a, b = resolved[parents[1] ], resolved[parents[2] ]
	if a == nil or b == nil or a.normal == nil or b.normal == nil or a.bubble == nil or b.bubble == nil then
		return a or b
	end
	local bubble = mixPart(a.bubble, b.bubble)
	bubble.source = a.bubble.source
	bubble.color = a.bubble.color
	bubble.color2 = if b.bubble.color ~= a.bubble.color then b.bubble.color else (b.bubble.color2 or a.bubble.color2)
	bubble.scale = math.max(a.bubble.scale or 1, b.bubble.scale or 1)
	return { normal = mixPart(a.normal, b.normal), bubble = bubble }
end

-- Super: gleiche Schläge und gleicher Takt wie die Bubble-Attacke, aber mit viel grösserer Bewegung.
local function superFrom(bubble: any): any
	local super = table.clone(bubble)
	super.windup = math.clamp((tonumber(bubble.windup) or 1) * 1.35, 1.2, 1.9)
	super.power = math.clamp((tonumber(bubble.power) or 1) * 1.25, 1.1, 1.9)
	super.reach = math.max(tonumber(bubble.reach) or 0, 0.5)
	super.rear = math.max(tonumber(bubble.rear) or 0, 0.45)
	super.roar = true
	super.scale = (bubble.scale or 1) * 1.15
	return super
end
for _, rec in resolved do
	if rec.super == nil and rec.bubble ~= nil then
		rec.super = superFrom(rec.bubble)
	end
end

local Attacks = {}

--- Signatur-Angriff (Szenen, Einschläge, kleine Fassung) einer Art, eines Hybrids oder einer Trainer-Kreatur; nil = keiner.
local sigCache: { [string]: any } = {}
function Attacks.signature(id: string?): any
	if type(id) ~= "string" then
		return nil
	end
	local sig = sigCache[id]
	if sig == nil then
		local base = sourceIds[id] or id
		sig = Signatures.get(base)
		if sig == nil then
			local parents = parentsOf(base)
			sig = if parents then Signatures.mix(parents[1], parents[2], base) else nil
		end
		sigCache[id] = sig or false
	end
	return sig or nil
end

Attacks.RECIPES = resolved
Attacks.HYBRID = Recipes.hybrids

--- Seltenheit -> Stufe.
Attacks.TIERS = {
	Common = 1,
	Uncommon = 1,
	Rare = 2,
	Epic = 2,
	Legendary = 3,
	Mythic = 4,
	Secret = 5,
	Godly = 5,
} :: { [string]: number }

--- Effekt-Farben (Stil-Guide: kräftig, sonnig). Rezepte nennen die Farbe beim Namen.
Attacks.COLORS = {
	fire = Color3.fromRGB(255, 122, 40),
	ember = Color3.fromRGB(255, 190, 80),
	lava = Color3.fromRGB(255, 80, 20),
	sun = Color3.fromRGB(255, 230, 120),
	gold = Color3.fromRGB(255, 200, 50),
	amber = Color3.fromRGB(255, 170, 40),
	poison = Color3.fromRGB(120, 230, 60),
	venom = Color3.fromRGB(190, 255, 90),
	toxic = Color3.fromRGB(60, 200, 120),
	jungle = Color3.fromRGB(60, 200, 90),
	leaf = Color3.fromRGB(150, 230, 90),
	moss = Color3.fromRGB(110, 170, 60),
	wind = Color3.fromRGB(190, 255, 220),
	ice = Color3.fromRGB(170, 230, 255),
	frost = Color3.fromRGB(225, 245, 255),
	water = Color3.fromRGB(60, 170, 255),
	deep = Color3.fromRGB(30, 90, 200),
	foam = Color3.fromRGB(230, 250, 255),
	teal = Color3.fromRGB(40, 200, 190),
	cyan = Color3.fromRGB(80, 240, 240),
	storm = Color3.fromRGB(110, 190, 255),
	volt = Color3.fromRGB(255, 240, 90),
	arc = Color3.fromRGB(205, 225, 255),
	void = Color3.fromRGB(150, 70, 255),
	arcane = Color3.fromRGB(200, 110, 255),
	shadow = Color3.fromRGB(80, 45, 120),
	rose = Color3.fromRGB(255, 90, 160),
	ruby = Color3.fromRGB(230, 40, 70),
	crimson = Color3.fromRGB(215, 35, 55),
	earth = Color3.fromRGB(150, 105, 60),
	sand = Color3.fromRGB(235, 200, 130),
	rock = Color3.fromRGB(140, 130, 120),
	bone = Color3.fromRGB(245, 238, 220),
	white = Color3.fromRGB(255, 255, 255),
	steel = Color3.fromRGB(190, 200, 215),
} :: { [string]: Color3 }

function Attacks.color(name: any): Color3
	if typeof(name) == "Color3" then
		return name
	end
	return Attacks.COLORS[name] or Attacks.COLORS.white
end

-------------------------------------------------------------------------------- Seltenheit
local dataModule: any = nil
local function getData(): any
	if dataModule == nil then
		local ok, result = pcall(function()
			local shared = script.Parent.Parent
			local m = shared:FindFirstChild("Data")
			return if m and m:IsA("ModuleScript") then require(m) else nil
		end)
		dataModule = if ok and type(result) == "table" then result else false
	end
	return if dataModule == false then nil else dataModule
end

function Attacks.rarity(id: string?): string?
	if type(id) ~= "string" then
		return nil
	end
	local data = getData()
	if data and type(data.getRarity) == "function" then
		local ok, r = pcall(data.getRarity, sourceIds[id] or id)
		if ok and type(r) == "string" then
			return r
		end
	end
	return nil
end

function Attacks.isHybrid(id: string?): boolean
	if type(id) ~= "string" then
		return false
	end
	local base = sourceIds[id] or id
	return Attacks.HYBRID[base] == true or parentsOf(base) ~= nil
end

--- Bewegungs-Stufe 1..5 (Bosse 5).
function Attacks.tier(id: string?, isBoss: boolean?): number
	if isBoss then
		return 5
	end
	return Attacks.TIERS[Attacks.rarity(id) or "Common"] or 1
end

--- Effekt-Stufe 1..5: Bosse 5, Hybride mindestens 4.
function Attacks.fxTier(id: string?, isBoss: boolean?): number
	local t = Attacks.tier(id, isBoss)
	if Attacks.isHybrid(id) then
		t = math.max(t, 4)
	end
	return t
end

-------------------------------------------------------------------------------- Rezepte
local FALLBACK = {
	normal = { move = "bite", follow = "settle" },
	bubble = { move = "bite", roar = true, source = "mouth", color = "white", fx = { "orb", "bolt", "star", "ring" } },
}

--- Rezept einer Art, eines Hybrids oder einer Trainer-Kreatur (nie nil: Ersatz, damit ein fehlender Eintrag nichts kaputt macht).
function Attacks.get(id: string?): { [string]: any }
	local rec = if type(id) == "string" then resolved[id] else nil
	if rec == nil and type(id) == "string" then
		rec = hybridRecipe(id)
		if rec then
			-- nur Hybride mit bekannten Eltern; einmal gebaut, dann gemerkt
			if rec.super == nil and rec.bubble then
				rec.super = superFrom(rec.bubble)
			end
			resolved[id] = rec
		end
	end
	return rec or FALLBACK
end

--- true, wenn es für die Id ein eigenes Rezept gibt.
function Attacks.has(id: string?): boolean
	return type(id) == "string" and (resolved[id] ~= nil or parentsOf(id) ~= nil)
end

--- true: Super hat dieselbe Bewegung und dieselben Effekte wie der Spezial-Angriff (gilt auch für AttackFx).
Attacks.SUPER_WIE_SPEZIAL = true

--- Teil-Rezept für einen Clip: "Attack" = normal, "Special" = bubble, "Super" = wie Special (siehe oben).
function Attacks.part(id: string?, clip: string): { [string]: any }?
	local rec = Attacks.get(id)
	if clip == "Attack" then
		return rec.normal
	elseif clip == "Special" then
		return rec.bubble
	elseif clip == "Super" then
		-- 20.12.2026 (Wunsch des Nutzers): Super sieht gleich aus wie der Spezial-Angriff. rec.super bleibt ungenutzt
		-- stehen; zurück geht es mit Attacks.SUPER_WIE_SPEZIAL = false.
		return if Attacks.SUPER_WIE_SPEZIAL then rec.bubble else rec.super or rec.bubble
	end
	return nil
end

--- Alle Ids mit Rezept, sortiert (Testansicht, Doku).
function Attacks.ids(): { string }
	local out = {}
	for id in resolved do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

return Attacks
