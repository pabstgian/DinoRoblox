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

local Attacks = {}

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
	return type(id) == "string" and Attacks.HYBRID[sourceIds[id] or id] == true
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
	return rec or FALLBACK
end

--- true, wenn es für die Id ein eigenes Rezept gibt.
function Attacks.has(id: string?): boolean
	return type(id) == "string" and resolved[id] ~= nil
end

--- Teil-Rezept für einen Clip: "Attack" = normal, "Special" = bubble, "Super" = super oder bubble.
function Attacks.part(id: string?, clip: string): { [string]: any }?
	local rec = Attacks.get(id)
	if clip == "Attack" then
		return rec.normal
	elseif clip == "Special" then
		return rec.bubble
	elseif clip == "Super" then
		return rec.super or rec.bubble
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
