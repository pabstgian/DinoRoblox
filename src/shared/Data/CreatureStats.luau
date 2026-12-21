--!strict
--[[
	CreatureStats.luau – die 48 Kreaturen (Bilder "Roblox_Dinosaurier_48_Kreaturen", 12.12.2026) als Gegner der
	Trainer und Bosse (Config/Trainers.luau: 12 Kreaturen je Zeitalter, alle 16 Kämpfe).

	Kreaturen sind KEINE Arten: nicht in DinoStats, nicht in Eiern, Lexikon, Handel oder im Spielstand (der
	Dino-ID-Prüfer in Main.server.luau lässt sie nicht zu). Sie kämpfen nur als Bot-Gegner.

	Je Kreatur:
	  displayName  Anzeigename
	  age          Zeitalter, in dem sie kämpft
	  shapeFrom    bestehender Dino, von dem das Modell abgeleitet ist (tools/modelgen/fantasy/<Id>.py)
	  statsFrom    der Dino, dessen Platz sie im Trainer-Team übernimmt. Werte (HP, Angriff, Verteidigung, Tempo),
	               Seltenheit, Ei-/Zeitalter-Faktor und Combo kommen von ihm: Level, Können und Stärke jedes Kampfs
	               bleiben genau wie vorher (Kalibrierung docs/systeme/Trainer.md). Plätze sind nach ähnlicher
	               Rolle gewählt (Panzer auf Tank-Plätze, Raptoren auf Tempo-Plätze …).
	  attackFrom   bestehender Dino, dessen Attacke sie abschaut: Spezial (Name, Beschreibung, Typ, Parameter) und
	               die Angriffs-Animation (Animations/AttackRecipes, Bewegung + Effekte), nur in eigenen Farben.
	               Stärke der Spezial: power = Balance.Special.basePower[Seltenheit] − typeCost[Typ] (wie jede Art).
	  color/color2 Effekt-Farben der Bubble-Attacke (Namen aus Animations/Attacks.COLORS)
	  tags         Lebensraum (Land/Wasser/Luft) + Zeitalter (+ Fleischfresser/Riese), für Arena-Boni

	Nachschlagen (rein, ohne require: Abhängigkeiten werden übergeben, damit Data/init nichts im Kreis lädt):
	    CreatureStats.get(id)                               -> Eintrag oder nil
	    CreatureStats.special(id, DinoStats, Balance)       -> Spezial-Tabelle (Kopie) oder nil
	    CreatureStats.attackRecipe(id, recipeList)          -> Angriffs-Rezept (Kopie mit eigenen Farben) oder nil
]]

export type Creature = {
	displayName: string,
	age: string,
	shapeFrom: string,
	statsFrom: string,
	attackFrom: string,
	color: string,
	color2: string,
	tags: { string },
	fact: string,
}

local list: { [string]: Creature } = {
	---------------------------------------------------------------- Trias: Feuer, Glut, Asche, Wüste, Urzeit
	GlutPlateosaurus = { displayName = "Glut-Plateosaurus", age = "Trias", shapeFrom = "Plateosaurus",
		statsFrom = "Melanorosaurus", attackFrom = "Plateosaurus", color = "fire", color2 = "ember",
		tags = { "Land", "Trias" }, fact = "A longneck with glowing back spikes from the Volcano Valley." },
	UrzeitWolf = { displayName = "Urzeit-Wolf", age = "Trias", shapeFrom = "Direwolf",
		statsFrom = "Mussaurus", attackFrom = "Andrewsarchus", color = "earth", color2 = "sand",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "A shaggy steppe wolf with golden eyes." },
	VulkanEchse = { displayName = "Vulkan-Echse", age = "Trias", shapeFrom = "Megalania",
		statsFrom = "Melanorosaurus", attackFrom = "Dimetrodon", color = "lava", color2 = "fire",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Its basalt scales glow like lava in the gaps." },
	SandRaptor = { displayName = "Sand-Raptor", age = "Trias", shapeFrom = "Velociraptor",
		statsFrom = "Mussaurus", attackFrom = "Deinonychus", color = "sand", color2 = "earth",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Camouflaged with rock plates, it lurks in the desert." },
	FeuerFlugsaurier = { displayName = "Feuer-Flugsaurier", age = "Trias", shapeFrom = "Dimorphodon",
		statsFrom = "Eudimorphodon", attackFrom = "Dimorphodon", color = "fire", color2 = "ember",
		tags = { "Luft", "Trias", "Fleischfresser" }, fact = "Its wings flicker red and orange like flames." },
	AscheCoelophysis = { displayName = "Asche-Coelophysis", age = "Trias", shapeFrom = "Coelophysis",
		statsFrom = "Coelophysis", attackFrom = "Coelophysis", color = "crimson", color2 = "rock",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Fast as a spark, gray as ash." },
	KnochenRaptor = { displayName = "Knochen-Raptor", age = "Trias", shapeFrom = "Velociraptor",
		statsFrom = "Eudimorphodon", attackFrom = "Majungasaurus", color = "bone", color2 = "earth",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "It wears bones as armor on its shoulders and legs." },
	FeuerRaptor = { displayName = "Feuer-Raptor", age = "Trias", shapeFrom = "Velociraptor",
		statsFrom = "Coelophysis", attackFrom = "Liliensternus", color = "fire", color2 = "sun",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Flame spikes blaze on its head, back and tail." },
	GlutDilophosaurus = { displayName = "Glut-Dilophosaurus", age = "Trias", shapeFrom = "Dilophosaurus",
		statsFrom = "Liliensternus", attackFrom = "Dilophosaurus", color = "lava", color2 = "ember",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Its double crests glow like hot coal." },
	UrzeitHerrerasaurus = { displayName = "Urzeit-Herrerasaurus", age = "Trias", shapeFrom = "Herrerasaurus",
		statsFrom = "Herrerasaurus", attackFrom = "Herrerasaurus", color = "crimson", color2 = "amber",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "A striped hunter from the early days of the dinosaurs." },
	LavahornDinosaurier = { displayName = "Lavahorn-Dinosaurier", age = "Trias", shapeFrom = "Carnotaurus",
		statsFrom = "Ichthyosaurus", attackFrom = "Carnotaurus", color = "lava", color2 = "fire",
		tags = { "Land", "Trias", "Fleischfresser" }, fact = "Its horns glow orange like fresh lava." },
	Ignathor = { displayName = "Ignathor", age = "Trias", shapeFrom = "TyrannosaurusRex",
		statsFrom = "Postosuchus", attackFrom = "TyrannosaurusRex", color = "lava", color2 = "fire",
		tags = { "Land", "Trias", "Fleischfresser", "Riese" }, fact = "A tyrant of basalt, crossed by cracks of lava." },

	---------------------------------------------------------------- Jura: Wald, Gift, Sumpf, Stein, Panzer
	StachelRaptor = { displayName = "Stachel-Raptor", age = "Jura", shapeFrom = "Velociraptor",
		statsFrom = "Monolophosaurus", attackFrom = "Sinraptor", color = "jungle", color2 = "amber",
		tags = { "Land", "Jura", "Fleischfresser" }, fact = "Orange spikes run from its head to the tip of its tail." },
	SumpfRauisuchier = { displayName = "Sumpf-Rauisuchier", age = "Jura", shapeFrom = "Postosuchus",
		statsFrom = "Sinraptor", attackFrom = "Postosuchus", color = "moss", color2 = "earth",
		tags = { "Land", "Jura", "Fleischfresser" }, fact = "It lurks in the mud, only its brown scales stick out." },
	GiftSalamander = { displayName = "Gift-Salamander", age = "Jura", shapeFrom = "Megalania",
		statsFrom = "Ceratosaurus", attackFrom = "Megalania", color = "toxic", color2 = "venom",
		tags = { "Land", "Jura", "Fleischfresser" }, fact = "Its green spots glow: a warning of its poison." },
	Dornenechse = { displayName = "Dornenechse", age = "Jura", shapeFrom = "Ankylosaurus",
		statsFrom = "Yangchuanosaurus", attackFrom = "Desmatosuchus", color = "moss", color2 = "sand",
		tags = { "Land", "Jura" }, fact = "Every armor plate carries a sharp spike." },
	PanzerAmphibie = { displayName = "Panzer-Amphibie", age = "Jura", shapeFrom = "Megalania",
		statsFrom = "Plesiosaurus", attackFrom = "Beelzebufo", color = "water", color2 = "moss",
		tags = { "Wasser", "Jura", "Fleischfresser" }, fact = "Half frog, half lizard, with gray stone plates." },
	SchildkroetenDino = { displayName = "Turtle Dino", age = "Jura", shapeFrom = "Doedicurus",
		statsFrom = "Brontosaurus", attackFrom = "Nodosaurus", color = "leaf", color2 = "earth",
		tags = { "Land", "Jura" }, fact = "In danger it pulls back under its brown domed shell." },
	SteinPanzerechse = { displayName = "Stein-Panzerechse", age = "Jura", shapeFrom = "Doedicurus",
		statsFrom = "Mamenchisaurus", attackFrom = "Euoplocephalus", color = "rock", color2 = "steel",
		tags = { "Land", "Jura" }, fact = "Its armor is as hard as a boulder." },
	Brontar = { displayName = "Brontar", age = "Jura", shapeFrom = "Gigantopithecus",
		statsFrom = "Megalosaurus", attackFrom = "Pachycephalosaurus", color = "earth", color2 = "rock",
		tags = { "Land", "Jura", "Fleischfresser" }, fact = "A horned colossus with stone armor on its shoulders." },
	PanzerStegosaurus = { displayName = "Panzer-Stegosaurus", age = "Jura", shapeFrom = "Stegosaurus",
		statsFrom = "Supersaurus", attackFrom = "Stegosaurus", color = "moss", color2 = "earth",
		tags = { "Land", "Jura" }, fact = "Moss-green armor pads protect its hips and shoulders." },
	Spharion = { displayName = "Spharion", age = "Jura", shapeFrom = "Sabertooth",
		statsFrom = "Archaeopteryx", attackFrom = "Argentavis", color = "gold", color2 = "sand",
		tags = { "Luft", "Jura", "Fleischfresser" }, fact = "A winged lion sphinx with a pharaoh's headdress." },
	Gorath = { displayName = "Gorath", age = "Jura", shapeFrom = "Gigantopithecus",
		statsFrom = "Torvosaurus", attackFrom = "DireBear", color = "rock", color2 = "earth",
		tags = { "Land", "Jura", "Fleischfresser", "Riese" }, fact = "It walks on its fists, which are covered in stone guards." },
	Terragorn = { displayName = "Terragorn", age = "Jura", shapeFrom = "Ignarok",
		statsFrom = "Allosaurus", attackFrom = "Giganotosaurus", color = "earth", color2 = "gold",
		tags = { "Land", "Jura", "Fleischfresser", "Riese" }, fact = "An earth dragon with stone armor and brown wings." },

	---------------------------------------------------------------- Kreide: Schatten, Gift, Blitz, Eisen, Drachen
	BlitzRaptor = { displayName = "Blitz-Raptor", age = "Kreide", shapeFrom = "Velociraptor",
		statsFrom = "Ouranosaurus", attackFrom = "Gorgosaurus", color = "volt", color2 = "storm",
		tags = { "Land", "Kreide", "Fleischfresser" }, fact = "Veins of lightning flash across its midnight-blue body." },
	GiftCeratops = { displayName = "Gift-Ceratops", age = "Kreide", shapeFrom = "Styracosaurus",
		statsFrom = "Pachycephalosaurus", attackFrom = "Styracosaurus", color = "poison", color2 = "venom",
		tags = { "Land", "Kreide" }, fact = "The tips of its horns glow poison green." },
	SchattenRaptor = { displayName = "Schatten-Raptor", age = "Kreide", shapeFrom = "Velociraptor",
		statsFrom = "Velociraptor", attackFrom = "Velociraptor", color = "void", color2 = "shadow",
		tags = { "Land", "Kreide", "Fleischfresser" }, fact = "Black as night, only the violet plates shimmer." },
	FelsTriceratops = { displayName = "Fels-Triceratops", age = "Kreide", shapeFrom = "Triceratops",
		statsFrom = "Baryonyx", attackFrom = "Torosaurus", color = "rock", color2 = "sand",
		tags = { "Land", "Kreide" }, fact = "Gray rock plates grow from its frill and back." },
	EisenAnkylosaurus = { displayName = "Eisen-Ankylosaurus", age = "Kreide", shapeFrom = "Ankylosaurus",
		statsFrom = "Deinocheirus", attackFrom = "Ankylosaurus", color = "steel", color2 = "white",
		tags = { "Land", "Kreide" }, fact = "Armor, spikes and club shine like iron." },
	Magmarok = { displayName = "Magmarok", age = "Kreide", shapeFrom = "Gigantopithecus",
		statsFrom = "Therizinosaurus", attackFrom = "Argentinosaurus", color = "lava", color2 = "fire",
		tags = { "Land", "Kreide", "Riese" }, fact = "A golem of basalt with magma flowing in its gaps." },
	DonnerPteranodon = { displayName = "Donner-Pteranodon", age = "Kreide", shapeFrom = "Pteranodon",
		statsFrom = "Carnotaurus", attackFrom = "Pteranodon", color = "storm", color2 = "volt",
		tags = { "Luft", "Kreide", "Fleischfresser" }, fact = "Yellow veins of lightning run through its wings." },
	Mammorok = { displayName = "Mammorok", age = "Kreide", shapeFrom = "Mammoth",
		statsFrom = "Kronosaurus", attackFrom = "Doedicurus", color = "rock", color2 = "steel",
		tags = { "Land", "Kreide", "Riese" }, fact = "An armored mammoth with a spiked club on its tail." },
	StachelTriceratops = { displayName = "Stachel-Triceratops", age = "Kreide", shapeFrom = "Triceratops",
		statsFrom = "Triceratops", attackFrom = "Triceratops", color = "ruby", color2 = "steel",
		tags = { "Land", "Kreide" }, fact = "Red spikes cover its frill and back." },
	Ignarok = { displayName = "Ignarok", age = "Kreide", shapeFrom = "Pteranodon",
		statsFrom = "Pteranodon", attackFrom = "Quetzalcoatlus", color = "fire", color2 = "lava",
		tags = { "Luft", "Kreide", "Fleischfresser", "Riese" }, fact = "A lava dragon with a glowing chest and wings." },
	Hydragon = { displayName = "Hydragon", age = "Kreide", shapeFrom = "Ignarok",
		statsFrom = "Ankylosaurus", attackFrom = "Titanoboa", color = "jungle", color2 = "gold",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" }, fact = "Three heads, three mouths: the hydra attacks from all sides." },
	NachtSpinosaurus = { displayName = "Nacht-Spinosaurus", age = "Kreide", shapeFrom = "Spinosaurus",
		statsFrom = "Spinosaurus", attackFrom = "Spinosaurus", color = "arcane", color2 = "void",
		tags = { "Land", "Kreide", "Fleischfresser", "Riese" }, fact = "Its sail glows violet in the dark." },

	---------------------------------------------------------------- Eiszeit: Eis, Frost, Schnee, Kristall
	FrostBison = { displayName = "Frost-Bison", age = "Eiszeit", shapeFrom = "WoollyRhino",
		statsFrom = "Chalicotherium", attackFrom = "Pachyrhinosaurus", color = "ice", color2 = "frost",
		tags = { "Land", "Eiszeit" }, fact = "Snow lies on its hump, its horns are made of ice." },
	EisNashorn = { displayName = "Eis-Nashorn", age = "Eiszeit", shapeFrom = "WoollyRhino",
		statsFrom = "Megaloceros", attackFrom = "WoollyRhino", color = "ice", color2 = "cyan",
		tags = { "Land", "Eiszeit" }, fact = "Its horn is a single blue ice crystal." },
	Eiswolf = { displayName = "Eiswolf", age = "Eiszeit", shapeFrom = "Direwolf",
		statsFrom = "Direwolf", attackFrom = "Direwolf", color = "ice", color2 = "frost",
		tags = { "Land", "Eiszeit", "Fleischfresser" }, fact = "Ice crystals grow from its neck, back and paws." },
	KristallEchse = { displayName = "Kristall-Echse", age = "Eiszeit", shapeFrom = "Megalania",
		statsFrom = "Megalania", attackFrom = "Cryolophosaurus", color = "ice", color2 = "cyan",
		tags = { "Land", "Eiszeit", "Fleischfresser" }, fact = "Large blue crystals rise from its back." },
	FrostSaebelzahntiger = { displayName = "Frost Sabertooth", age = "Eiszeit", shapeFrom = "Sabertooth",
		statsFrom = "Thylacoleo", attackFrom = "Sabertooth", color = "ice", color2 = "frost",
		tags = { "Land", "Eiszeit", "Fleischfresser" }, fact = "An ice-white tiger with steel-blue stripes." },
	Frostgar = { displayName = "Frostgar", age = "Eiszeit", shapeFrom = "Gigantopithecus",
		statsFrom = "Gigantopithecus", attackFrom = "Gigantopithecus", color = "frost", color2 = "ice",
		tags = { "Land", "Eiszeit", "Riese" }, fact = "A grim yeti with ice crystals on its back and arms." },
	PanzerMammut = { displayName = "Panzer-Mammut", age = "Eiszeit", shapeFrom = "Mammoth",
		statsFrom = "WoollyRhino", attackFrom = "Paraceratherium", color = "rock", color2 = "frost",
		tags = { "Land", "Eiszeit", "Riese" }, fact = "Round stone plates protect its head, back and shoulders." },
	Schneeraptor = { displayName = "Schneeraptor", age = "Eiszeit", shapeFrom = "Velociraptor",
		statsFrom = "Cryolophosaurus", attackFrom = "Utahraptor", color = "ice", color2 = "white",
		tags = { "Land", "Eiszeit", "Fleischfresser" }, fact = "White as snow, with blue ice spikes." },
	EisGolem = { displayName = "Eis-Golem", age = "Eiszeit", shapeFrom = "DireBear",
		statsFrom = "Megatherium", attackFrom = "Megatherium", color = "ice", color2 = "deep",
		tags = { "Land", "Eiszeit", "Riese" }, fact = "A beast of ice blocks with dark blue gaps." },
	Chimorax = { displayName = "Chimorax", age = "Eiszeit", shapeFrom = "Sabertooth",
		statsFrom = "Andrewsarchus", attackFrom = "Thylacoleo", color = "ice", color2 = "storm",
		tags = { "Luft", "Eiszeit", "Fleischfresser" }, fact = "A winged ice chimera with ram horns." },
	FrostDrache = { displayName = "Frost-Drache", age = "Eiszeit", shapeFrom = "Ignarok",
		statsFrom = "DireBear", attackFrom = "Acrocanthosaurus", color = "frost", color2 = "ice",
		tags = { "Luft", "Eiszeit", "Fleischfresser", "Riese" }, fact = "Its wings glow ice blue." },
	Mammutrex = { displayName = "Mammutrex", age = "Eiszeit", shapeFrom = "Mammoth",
		statsFrom = "Mammoth", attackFrom = "Mammoth", color = "ice", color2 = "cyan",
		tags = { "Land", "Eiszeit", "Riese" }, fact = "A dark mammoth in ice armor, crossed by glowing veins." },
}

local CreatureStats = {}

CreatureStats.list = list

--- Eintrag einer Kreatur oder nil.
function CreatureStats.get(id: any): Creature?
	return if type(id) == "string" then list[id] else nil
end

function CreatureStats.isCreature(id: any): boolean
	return type(id) == "string" and list[id] ~= nil
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

--- Spezial der Kreatur: abgeschaut von attackFrom (Name, Beschreibung, Typ, Parameter), Stärke nach der Seltenheit
--- des Platzes (statsFrom): basePower[Seltenheit] − typeCost[Typ]. dinoStats = Data.DinoStats, balance = Data.Balance.
function CreatureStats.special(id: string, dinoStats: any, balance: any): any
	local c = list[id]
	if c == nil or type(dinoStats) ~= "table" then
		return nil
	end
	local src = dinoStats[c.attackFrom]
	local slot = dinoStats[c.statsFrom]
	if src == nil or slot == nil or type(src.special) ~= "table" then
		return nil
	end
	local special = deepCopy(src.special)
	local sp = if type(balance) == "table" then balance.Special else nil
	if type(sp) == "table" and type(sp.basePower) == "table" and type(sp.typeCost) == "table" then
		local base = sp.basePower[slot.rarity]
		if type(base) == "number" then
			special.power = math.floor((base - (sp.typeCost[special.type] or 0)) * 100 + 0.5) / 100
		end
	end
	return special
end

--- Angriffs-Rezept der Kreatur: Kopie des Rezepts von attackFrom (recipeList = AttackRecipes.list), Bubble-Attacke
--- in den Farben der Kreatur. nil, wenn es keine Kreatur ist oder attackFrom kein Rezept hat.
function CreatureStats.attackRecipe(id: string, recipeList: any): any
	local c = list[id]
	if c == nil or type(recipeList) ~= "table" then
		return nil
	end
	local src = recipeList[c.attackFrom]
	if type(src) ~= "table" then
		return nil
	end
	local rec = deepCopy(src)
	for _, key in { "bubble", "super" } do
		local part = rec[key]
		if type(part) == "table" then
			part.color = c.color
			part.color2 = c.color2
		end
	end
	return rec
end

return CreatureStats
