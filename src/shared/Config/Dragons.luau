--!strict
--[[
	Config/Dragons – Plätze und Werte der Drachen (20.12.2026, Wunsch des Nutzers).

	Jede Dino-Art aus den Eiern hat genau einen Drachen-Platz. Der Drache übernimmt Seltenheit, Rolle, Spezial-Angriff
	und Ei seiner Dino-Art, nur HP, Angriff und Verteidigung sind × powerFactor. Darum gilt ohne eigene Tabellen:
	  - gleich viele Common/Rare/Epic/Legendary/Mythic/Secret und gleiche Chancen in jedem Ei,
	  - gleiche Abstände zwischen den Drachen wie zwischen den Dinos (auch nach späteren Dino-Änderungen),
	  - Trainer und Bosse der Drachenwelt = dieselben Kämpfe × powerFactor (BattleService.onStartTrainer).

	SO KOMMT EIN DRACHE INS SPIEL
	  1. Modell als ModuleScript in Shared/ModelData/Dragons ablegen (gleiches Format wie die Dinos).
	  2. Unten beim passenden Platz name = "Anzeigename" und model = "Name des ModuleScripts" eintragen.
	  3. Wenn Dragons.missing() leer ist: Dragons.live = true.
	Fehlt bei live = true ein Name, heisst der Drache "<Dino>-Drache"; fehlt ein Modell, erscheint das Dino-Modell.

	WICHTIG: live nach der Veröffentlichung nicht mehr auf false stellen und die Spalte dino nie ändern. Die Dino-Art
	steckt in der ID ("Dragon_Coelophysis"), und diese ID steht im Spielstand der Spieler.

	Dieses Modul lädt nichts (Data, Eggs und Dinos laden es beim Start).
]]

export type Slot = {
	dino: string,
	egg: string,
	name: string,
	model: string,
	special: string,
	text: string,
	--- nur extraSlots: Herkunft; Hybride haben eine eigene ID und ein Zeitalter
	kind: string?,
	id: string?,
	age: string?,
	rarity: string?,
	boost: number?,
	--- nur Fusions-Hybride (Config/DragonHybrids): Dino-Arten der beiden Eltern-Drachen
	parents: { string }?,
	--- 22.12.2026: id ist die ganze ID (ohne idPrefix), Weihnachts-Drachen aus Config/Christmas.dragonEgg
	fullId: boolean?,
	fact: string?,
}

local Dragons = {}

--- Hauptschalter. false = in der Drachenwelt bleibt alles wie bisher (Dino-Eier, Dino-Trainer, normale Preise).
Dragons.live = true

--- Der erste Common-Drache (Platz 1) macht etwa 1 Million Schaden: Melanorosaurus hat Angriff 94 auf Level 1.
Dragons.firstCommonAttack = 1000000
Dragons.powerFactor = Dragons.firstCommonAttack / 94

--- Vorschlag, noch nicht vom Nutzer bestätigt: Faktor auf Ei-Preise, Trainer-Belohnungen und Pet-Münzen der Drachenwelt.
Dragons.coinFactor = 50000
Dragons.fossilFactor = 50
--- 22.12.2026 (Wunsch des Nutzers: der erste Drachen-Trainer gab 260 Mio., es sollen rund 120 Mio. sein): Anteil der Münzen
--- gegen Trainer und Boss je Zeitalter (Einmal-Belohnung, Sieg, Wiederholung, Niederlage). Fehlt ein Zeitalter, gilt 1.
Dragons.trainerCoinShare = { Trias = 0.46 } :: { [string]: number }

--- 22.12.2026 (Wunsch des Nutzers: mit dem mitgebrachten Glück waren sie zu schwach): Faktor auf HP, Angriff und Verteidigung
--- je Zeitalter und Kampf (1–3 = Trainer, 4 = Boss), nur in der Drachenwelt. Fehlt einer, gilt 1.
Dragons.trainerStrength = {
	Trias = { [2] = 1.10, [3] = 1.10, [4] = 1.05 },
	Jura = { [1] = 1.05, [3] = 0.95 },
} :: { [string]: { [number]: number } }

function Dragons.trainerStrengthOf(age: string, step: number): number
	local steps = Dragons.trainerStrength[age]
	return if steps then steps[step] or 1 else 1
end

--- Münz-Faktor der Trainer und Bosse der Drachenwelt in diesem Zeitalter (coinFactor × Anteil).
function Dragons.trainerCoinFactor(age: string): number
	return Dragons.coinFactor * (Dragons.trainerCoinShare[age] or 1)
end

Dragons.idPrefix = "Dragon_"
--- Ab hier sind Drachen nach einem Rebirth wieder benutzbar (Anzeige im Tresor: "Ab Drachenwelt").
Dragons.vaultLabel = "Drachenwelt"
--- Spieler-Attribut des TimeMachineService (Set-ID, solange der Spieler auf einer Drachen-Insel ist).
Dragons.worldAttribute = "InDrachenwelt"

Dragons.slots = {
	-- Tempel 1: Moos-Ei (Trias_1)
	{ dino = "Melanorosaurus", egg = "Trias_1", name = "Mosling", model = "Mosling", special = "Moss Roll", text = "Wraps itself in its leaf wings and rolls right over the enemy." }, -- Common
	{ dino = "Eudimorphodon", egg = "Trias_1", name = "Rankwing", model = "Rankwing", special = "Vine Cage", text = "Vines shoot out of the ground and squeeze tight." }, -- Rare
	{ dino = "Herrerasaurus", egg = "Trias_1", name = "Verdrakon", model = "Verdrakon", special = "Temple Fall", text = "Pillars of an old temple rain down from the sky." }, -- Legendary
	-- Tempel 2: Fels-Ei (Trias_2)
	{ dino = "Mussaurus", egg = "Trias_2", name = "Pebblit", model = "Pebblit", special = "Pebble Top", text = "Spins through the enemy like a stone top." }, -- Common
	{ dino = "Coelophysis", egg = "Trias_2", name = "Gorgolith", model = "Gorgolith", special = "Petrify Gaze", text = "One glowing look turns the enemy to stone." }, -- Epic
	{ dino = "Liliensternus", egg = "Trias_2", name = "Monolithar", model = "Monolithar", special = "Rune Quake", text = "Ancient runes light up and the ground explodes." }, -- Legendary
	-- Tempel 3: Schlangen-Ei (Trias_3)
	{ dino = "Staurikosaurus", egg = "Trias_3", name = "Slithik", model = "Slithik", special = "Hood Flash", text = "Its hood snaps open and the glowing eyes blind the enemy." }, -- Common
	{ dino = "Desmatosuchus", egg = "Trias_3", name = "Plumazol", model = "Plumazol", special = "Feather Storm", text = "A whirlwind of golden feathers sweeps the arena." }, -- Epic
	{ dino = "Dilophosaurus", egg = "Trias_3", name = "Ouroborox", model = "Ouroborox", special = "Endless Circle", text = "The golden ring circles the enemy and pulls tight." }, -- Mythic
	-- Tempel 4: Masken-Ei (Trias_4)
	{ dino = "Eoraptor", egg = "Trias_4", name = "Maskrit", model = "Maskrit", special = "Scary Mask", text = "Its mask grows huge and scares the enemy silly." }, -- Common
	{ dino = "Plateosaurus", egg = "Trias_4", name = "Templargon", model = "Templargon", special = "Guardian Light", text = "Its armor lights up and a golden beam breaks out of its chest." }, -- Legendary
	{ dino = "Postosuchus", egg = "Trias_4", name = "Personax", model = "Personax", special = "Mask Dance", text = "Four mirror images attack from every side." }, -- Mythic
	-- Tempel 5: Jade-Ei (Trias_5)
	{ dino = "Dimorphodon", egg = "Trias_5", name = "Jadefin", model = "Jadefin", special = "Koi Leap", text = "Leaps through a ring of water and crashes down." }, -- Rare
	{ dino = "Ichthyosaurus", egg = "Trias_5", name = "Leojade", model = "Leojade", special = "Guardian Roar", text = "A roar so loud that you can see its rings of jade." }, -- Epic
	{ dino = "Dimetrodon", egg = "Trias_5", name = "Jadelong", model = "Jadelong", special = "Dragon Dance", text = "Circles high into the sky and falls as a beam of jade." }, -- Mythic
	-- Tempel 6: Hydra-Ei (Trias_6)
	{ dino = "Scelidosaurus", egg = "Trias_6", name = "Twinscale", model = "Twinscale", special = "Double Trouble", text = "Two heads argue, spit and hit together." }, -- Rare
	{ dino = "Nothosaurus", egg = "Trias_6", name = "Trihydron", model = "Trihydron", special = "Poison Fountains", text = "Three pillars of poison burst out of the swamp." }, -- Legendary
	{ dino = "Tanystropheus", egg = "Trias_6", name = "Septahydra", model = "Septahydra", special = "Seven Breaths", text = "Seven beams of color melt into one." }, -- Mythic
	-- Tempel 7: Sonnenkaiser-Ei (Trias_7)
	{ dino = "Shonisaurus", egg = "Trias_7", name = "Solkaiser", model = "Solkaiser", special = "Zenith", text = "The sun disc climbs to its peak and burns the arena with light." }, -- Secret
	-- Kristall 1: Splitter-Ei (Jura_1)
	{ dino = "Huayangosaurus", egg = "Jura_1", name = "Shardling", model = "Shardling", special = "Shard Shot", text = "All its crystal spikes fly off and grow right back." }, -- Common
	{ dino = "Monolophosaurus", egg = "Jura_1", name = "Splintail", model = "Splintail", special = "Crystal Venom", text = "Crystals grow around the enemy for a moment and burst." }, -- Rare
	{ dino = "Sinraptor", egg = "Jura_1", name = "Razorquartz", model = "Razorquartz", special = "Thousand Cuts", text = "A blur of quartz blades with one last flash." }, -- Epic
	{ dino = "Ceratosaurus", egg = "Jura_1", name = "Shatterhorn", model = "Shatterhorn", special = "Shard Front", text = "On impact a wall of crystal breaks out of the ground." }, -- Legendary
	-- Kristall 2: Geoden-Ei (Jura_2)
	{ dino = "Gigantspinosaurus", egg = "Jura_2", name = "Quartzling", model = "Quartzling", special = "Crystal Sneeze", text = "Sneezes a whole cloud of sparkling splinters." }, -- Common
	{ dino = "Compsognathus", egg = "Jura_2", name = "Cavernip", model = "Cavernip", special = "Echo Call", text = "Rings of sound bounce back again and again." }, -- Rare
	{ dino = "Yangchuanosaurus", egg = "Jura_2", name = "Druzark", model = "Druzark", special = "Geode Cannon", text = "The geode in its chest charges up and fires." }, -- Epic
	{ dino = "Brontosaurus", egg = "Jura_2", name = "Amethron", model = "Amethron", special = "Amethyst Forest", text = "Huge crystals shoot up out of the ground." }, -- Legendary
	-- Kristall 3: Prisma-Ei (Jura_3)
	{ dino = "Guanlong", egg = "Jura_3", name = "Glimdrake", model = "Glimdrake", special = "Rainbow Slide", text = "Glides through the enemy on a ribbon of color." }, -- Common
	{ dino = "Rhamphorhynchus", egg = "Jura_3", name = "Spectrill", model = "Spectrill", special = "Color Flicker", text = "Six flashes of color shoot out of its glass wings." }, -- Rare
	{ dino = "Plesiosaurus", egg = "Jura_3", name = "Prismwing", model = "Prismwing", special = "Light Break", text = "A ray of light jumps between all the prisms of its wings." }, -- Epic
	{ dino = "Liopleurodon", egg = "Jura_3", name = "Iridrax", model = "Iridrax", special = "Thousand Eyes", text = "Its fan opens wide and every single eye fires." }, -- Mythic
	-- Kristall 4: Mondstein-Ei (Jura_4)
	{ dino = "Camarasaurus", egg = "Jura_4", name = "Lunapup", model = "Lunapup", special = "Moon Howl", text = "Howls until a little moon falls down." }, -- Common
	{ dino = "Barosaurus", egg = "Jura_4", name = "Crescenta", model = "Crescenta", special = "Half Moon Cut", text = "Swings itself into one great arc of light." }, -- Rare
	{ dino = "Mamenchisaurus", egg = "Jura_4", name = "Noctilune", model = "Noctilune", special = "New Moon", text = "Everything goes dark, then it dives without a sound." }, -- Epic
	{ dino = "Supersaurus", egg = "Jura_4", name = "Selendrake", model = "Selendrake", special = "Tidal Moon", text = "The moon pulls a silver wave across the arena." }, -- Legendary
	{ dino = "Diplodocus", egg = "Jura_4", name = "Eclipsar", model = "Eclipsar", special = "Eclipse", text = "Sun and moon meet right above the enemy." }, -- Mythic
	-- Kristall 5: Opal-Ei (Jura_5)
	{ dino = "Pterodactylus", egg = "Jura_5", name = "Opalisk", model = "Opalisk", special = "Color Shift", text = "Vanishes in a swirl of colors and attacks from behind." }, -- Rare
	{ dino = "Archaeopteryx", egg = "Jura_5", name = "Opaline", model = "Opaline", special = "Swan Dance", text = "A pirouette with shining waves of opal." }, -- Epic
	{ dino = "Torvosaurus", egg = "Jura_5", name = "Opalgor", model = "Opalgor", special = "Opal Vein", text = "A glowing vein tears through the ground toward the enemy." }, -- Legendary
	{ dino = "Allosaurus", egg = "Jura_5", name = "Kaleidra", model = "Kaleidra", special = "Kaleidoscope", text = "Eight mirrored lances strike at the same time." }, -- Mythic
	-- Kristall 6: Sternen-Ei (Jura_6)
	{ dino = "Kentrosaurus", egg = "Jura_6", name = "Starwhelp", model = "Starwhelp", special = "Shooting Star", text = "Falls from the sky with a long shining tail." }, -- Rare
	{ dino = "Megalosaurus", egg = "Jura_6", name = "Cometail", model = "Cometail", special = "Comet Loop", text = "Flies out of the arena and comes back burning." }, -- Epic
	{ dino = "Apatosaurus", egg = "Jura_6", name = "Constellar", model = "Constellar", special = "Constellation", text = "Lines of starlight connect around the enemy and ignite." }, -- Legendary
	{ dino = "Stegosaurus", egg = "Jura_6", name = "Nebulon", model = "Nebulon", special = "Black Hole", text = "Pulls the enemy in and hurls it far away." }, -- Mythic
	-- Kristall 7: Kristallkönig-Ei (Jura_7)
	{ dino = "Brachiosaurus", egg = "Jura_7", name = "Crystarion", model = "Crystarion", special = "King's Verdict", text = "Twelve crystal swords fall in a circle." }, -- Secret
	-- Feuer 1: Glut-Ei (Kreide_1)
	{ dino = "Saltasaurus", egg = "Kreide_1", name = "Emberchick", model = "Emberchick", special = "Hot Hop", text = "Hops three times and leaves a ring of flames." }, -- Common
	{ dino = "Oviraptor", egg = "Kreide_1", name = "Cindercub", model = "Cindercub", special = "Spark Ball", text = "Rolls a ball of fire ahead like a toy." }, -- Common
	{ dino = "Maiasaura", egg = "Kreide_1", name = "Flamling", model = "Flamling", special = "Big Flame", text = "Spits a flame that is far too big and falls over." }, -- Common
	{ dino = "Psittacosaurus", egg = "Kreide_1", name = "Sparkdrake", model = "Sparkdrake", special = "Firecracker", text = "Claps its hands and it cracks like fireworks." }, -- Common
	{ dino = "Corythosaurus", egg = "Kreide_1", name = "Lanternis", model = "Lanternis", special = "Lantern Festival", text = "Many little lanterns rise into the sky and burst." }, -- Rare
	{ dino = "Ouranosaurus", egg = "Kreide_1", name = "Torchback", model = "Torchback", special = "Torch Parade", text = "A line of fire marches toward the enemy." }, -- Rare
	{ dino = "Pachycephalosaurus", egg = "Kreide_1", name = "Stokehorn", model = "Stokehorn", special = "Full Steam", text = "The furnace builds up steam, then it charges three times." }, -- Epic
	{ dino = "Velociraptor", egg = "Kreide_1", name = "Pyrostrix", model = "Pyrostrix", special = "Fire Trail", text = "Runs in circles until a whirl of fire rises." }, -- Legendary
	-- Feuer 2: Asche-Ei (Kreide_2)
	{ dino = "Gallimimus", egg = "Kreide_2", name = "Ashling", model = "Ashling", special = "Ash Whirl", text = "Flutters around the enemy and bursts into ash." }, -- Common
	{ dino = "Nodosaurus", egg = "Kreide_2", name = "Sootling", model = "Sootling", special = "Coal Ball", text = "Curls up and bounces around like a pinball." }, -- Common
	{ dino = "Parasaurolophus", egg = "Kreide_2", name = "Smokrill", model = "Smokrill", special = "Choking Fog", text = "Wraps the enemy in smoke and bites out of it." }, -- Rare
	{ dino = "Suchomimus", egg = "Kreide_2", name = "Cinderbeak", model = "Cinderbeak", special = "Triple Dive", text = "Circles above and dives three times." }, -- Rare
	{ dino = "Beelzebufo", egg = "Kreide_2", name = "Cindermaw", model = "Cindermaw", special = "Big Gulp", text = "Swallows the enemy and spits it out on fire." }, -- Epic
	{ dino = "Baryonyx", egg = "Kreide_2", name = "Pompeior", model = "Pompeior", special = "Awakening", text = "Its cracks light up and splinters of ash fly." }, -- Epic
	{ dino = "Deinocheirus", egg = "Kreide_2", name = "Fumadrake", model = "Fumadrake", special = "Ash Bombs", text = "Ash bombs shoot out of every chimney on its back." }, -- Epic
	{ dino = "Utahraptor", egg = "Kreide_2", name = "Phoenash", model = "Phoenash", special = "Rebirth", text = "Turns to ash and explodes as a bird of fire." }, -- Legendary
	{ dino = "Therizinosaurus", egg = "Kreide_2", name = "Grimsoot", model = "Grimsoot", special = "Last Ember", text = "Appears behind the enemy and mows with both scythes." }, -- Legendary
	-- Feuer 3: Magma-Ei (Kreide_3)
	{ dino = "Protoceratops", egg = "Kreide_3", name = "Magmalet", model = "Magmalet", special = "Underground", text = "Dives into the ground and shoots up under the enemy." }, -- Common
	{ dino = "Kosmoceratops", egg = "Kreide_3", name = "Slagback", model = "Slagback", special = "Lava Shake", text = "Shakes itself and lumps of lava fly in an arc." }, -- Common
	{ dino = "Torosaurus", egg = "Kreide_3", name = "Moltusk", model = "Moltusk", special = "Lava Shower", text = "Sprays a stream of lava over the enemy." }, -- Rare
	{ dino = "Styracosaurus", egg = "Kreide_3", name = "Calderon", model = "Calderon", special = "Eruption", text = "Ducks down and the crater on its back erupts." }, -- Rare
	{ dino = "Stygimoloch", egg = "Kreide_3", name = "Fissuron", model = "Fissuron", special = "Rift Run", text = "The ground tears open wherever it runs." }, -- Epic
	{ dino = "Carnotaurus", egg = "Kreide_3", name = "Basaltor", model = "Basaltor", special = "Basalt Break", text = "Pillars of basalt shoot up out of the ground." }, -- Epic
	{ dino = "Triceratops", egg = "Kreide_3", name = "Vulkarion", model = "Vulkarion", special = "Magma Rain", text = "Burning rocks fall all over the arena." }, -- Legendary
	{ dino = "Giganotosaurus", egg = "Kreide_3", name = "Moltenarch", model = "Moltenarch", special = "Lava Grip", text = "Arms of lava rise from the ground and strike." }, -- Mythic
	-- Feuer 4: Flammenflügel-Ei (Kreide_4)
	{ dino = "Iguanodon", egg = "Kreide_4", name = "Flarelet", model = "Flarelet", special = "Overload", text = "Its belly glows brighter and brighter, then bang." }, -- Common
	{ dino = "Euoplocephalus", egg = "Kreide_4", name = "Snapwing", model = "Snapwing", special = "Biting Frenzy", text = "Bites as fast as it can and does not let go." }, -- Common
	{ dino = "Amargasaurus", egg = "Kreide_4", name = "Blazeglide", model = "Blazeglide", special = "Wind Catcher", text = "Climbs with the wind and falls as a burning kite." }, -- Rare
	{ dino = "Majungasaurus", egg = "Kreide_4", name = "Pyrohawk", model = "Pyrohawk", special = "Hunting Dive", text = "Falls straight down, faster than sound." }, -- Rare
	{ dino = "Mapusaurus", egg = "Kreide_4", name = "Dualflare", model = "Dualflare", special = "Twin Flame", text = "Blue and orange fire twist into a single beam." }, -- Epic
	{ dino = "Dreadnoughtus", egg = "Kreide_4", name = "Scorchsail", model = "Scorchsail", special = "Fire Gust", text = "Its burning sail throws a wall of flames." }, -- Epic
	{ dino = "Acrocanthosaurus", egg = "Kreide_4", name = "Wyvernox", model = "Wyvernox", special = "Inferno Dive", text = "Breathes a line of fire while it flies over." }, -- Legendary
	{ dino = "Ankylosaurus", egg = "Kreide_4", name = "Serafyr", model = "Serafyr", special = "Fire Spiral", text = "Winds itself around the enemy in a spiral of fire." }, -- Legendary
	{ dino = "Spinosaurus", egg = "Kreide_4", name = "Helionox", model = "Helionox", special = "Solstice", text = "Its giant wings close around the enemy and glow." }, -- Mythic
	-- Feuer 5: Obsidian-Ei (Kreide_5)
	{ dino = "Albertosaurus", egg = "Kreide_5", name = "Shadefang", model = "Shadefang", special = "Shadow Run", text = "Three shadows strike one after the other." }, -- Rare
	{ dino = "Deinonychus", egg = "Kreide_5", name = "Glassclaw", model = "Glassclaw", special = "Glass Rain", text = "Throws its claws as a rain of glass shards." }, -- Rare
	{ dino = "Gorgosaurus", egg = "Kreide_5", name = "Bladeback", model = "Bladeback", special = "Saw Wheel", text = "Flips over and rolls ahead as a saw." }, -- Epic
	{ dino = "Kronosaurus", egg = "Kreide_5", name = "Nightfin", model = "Nightfin", special = "Deep Hunter", text = "Only the fin can be seen, then it leaps." }, -- Epic
	{ dino = "Sarcosuchus", egg = "Kreide_5", name = "Obsidile", model = "Obsidile", special = "Glass Roll", text = "Grabs hold and spins like a glass crocodile." }, -- Epic
	{ dino = "Daspletosaurus", egg = "Kreide_5", name = "Vulknight", model = "Vulknight", special = "Lance Ride", text = "Charges with a burning lance." }, -- Legendary
	{ dino = "Tarbosaurus", egg = "Kreide_5", name = "Doublemaw", model = "Doublemaw", special = "Crossfire", text = "Fire from the front and lava from behind." }, -- Legendary
	{ dino = "Deinosuchus", egg = "Kreide_5", name = "Blackgate", model = "Blackgate", special = "Locked In", text = "A gate of obsidian snaps shut around the enemy." }, -- Legendary
	{ dino = "Mosasaurus", egg = "Kreide_5", name = "Obsidianth", model = "Obsidianth", special = "Sea of Lava", text = "The arena turns to lava and it rises out of it." }, -- Mythic
	-- Feuer 6: Widderhorn-Ei (Kreide_6)
	{ dino = "Microraptor", egg = "Kreide_6", name = "Lambflare", model = "Lambflare", special = "Wool Fire", text = "Its wool catches fire and flies in all directions." }, -- Rare
	{ dino = "Tapejara", egg = "Kreide_6", name = "Capriflam", model = "Capriflam", special = "Cliff Jump", text = "Jumps up three pillars and stomps down hard." }, -- Rare
	{ dino = "Pteranodon", egg = "Kreide_6", name = "Spiralhorn", model = "Spiralhorn", special = "Double Drill", text = "Shoots through the enemy like a drill." }, -- Epic
	{ dino = "Argentinosaurus", egg = "Kreide_6", name = "Ramgoroth", model = "Ramgoroth", special = "Thunder Bash", text = "One hit sends out a giant shockwave." }, -- Legendary
	{ dino = "Quetzalcoatlus", egg = "Kreide_6", name = "Pyrocerion", model = "Pyrocerion", special = "Forest Fire", text = "Trees of fire grow all around the enemy." }, -- Legendary
	{ dino = "Carcharodontosaurus", egg = "Kreide_6", name = "Cornukhan", model = "Cornukhan", special = "Labyrinth", text = "Walls of fire close in, then it charges." }, -- Mythic
	-- Feuer 7: Infernokaiser-Ei (Kreide_7)
	{ dino = "TyrannosaurusRex", egg = "Kreide_7", name = "Infernarch", model = "Infernarch", special = "World Fire", text = "Its little sun grows huge and crashes down." }, -- Secret
	-- Eis 1: Schneeflaum-Ei (Eiszeit_1)
	{ dino = "Dodo", egg = "Eiszeit_1", name = "Frostling", model = "Frostling", special = "Little Avalanche", text = "Curls up and rolls bigger and bigger." }, -- Common
	{ dino = "Chalicotherium", egg = "Eiszeit_1", name = "Snowbun", model = "Snowbun", special = "Powder Jump", text = "Jumps out of sight and lands in a mountain of snow." }, -- Rare
	{ dino = "Megaloceros", egg = "Eiszeit_1", name = "Yetidrake", model = "Yetidrake", special = "Ice Block Throw", text = "Rips a block of ice out of the ground and throws it." }, -- Epic
	{ dino = "Direwolf", egg = "Eiszeit_1", name = "Fenrimor", model = "Fenrimor", special = "Call of the Pack", text = "Three ice dragons race through the enemy." }, -- Legendary
	-- Eis 2: Frostflügel-Ei (Eiszeit_2)
	{ dino = "Castoroides", egg = "Eiszeit_2", name = "Humfrost", model = "Humfrost", special = "Hover Storm", text = "Ten stings in a single second." }, -- Common
	{ dino = "Doedicurus", egg = "Eiszeit_2", name = "Frostmite", model = "Frostmite", special = "Shell Storm", text = "Its shoulder shells open and ice needles fly out." }, -- Rare
	{ dino = "Megalania", egg = "Eiszeit_2", name = "Cranivor", model = "Cranivor", special = "Ice Fan", text = "Its wings throw fans of ice as sharp as knives." }, -- Epic
	{ dino = "Gigantopithecus", egg = "Eiszeit_2", name = "Borealyx", model = "Borealyx", special = "Storm Wings", text = "Dives out of the middle of a snow tornado." }, -- Legendary
	-- Eis 3: Reif-Ei (Eiszeit_3)
	{ dino = "Kairuku", egg = "Eiszeit_3", name = "Rimewaddle", model = "Rimewaddle", special = "Belly Slide", text = "Slides all the way across the arena on its belly." }, -- Common
	{ dino = "Daeodon", egg = "Eiszeit_3", name = "Rimeboar", model = "Rimeboar", special = "Snow Plow", text = "Pushes a wall of snow ahead of itself." }, -- Rare
	{ dino = "Thylacoleo", egg = "Eiszeit_3", name = "Frostlynx", model = "Frostlynx", special = "Black Ice", text = "Glides without a sound and cuts in a zigzag." }, -- Epic
	{ dino = "Megatherium", egg = "Eiszeit_3", name = "Hoarfang", model = "Hoarfang", special = "Winter Sleep", text = "Falls asleep for a moment, then wakes up and strikes hard." }, -- Legendary
	{ dino = "Mammoth", egg = "Eiszeit_3", name = "Rimelord", model = "Rimelord", special = "Ice Age March", text = "Pillars of ice grow with every step." }, -- Mythic
	-- Eis 4: Gletscher-Ei (Eiszeit_4)
	{ dino = "Procoptodon", egg = "Eiszeit_4", name = "Glaciling", model = "Glaciling", special = "Ice Slide", text = "Slides right through the enemy on its belly." }, -- Common
	{ dino = "Edmontosaurus", egg = "Eiszeit_4", name = "Slidewyrm", model = "Slidewyrm", special = "Bobsled Run", text = "Races through a channel of ice at full speed." }, -- Rare
	{ dino = "WoollyRhino", egg = "Eiszeit_4", name = "Crevator", model = "Crevator", special = "Glacier Rift", text = "The ice breaks open right under the enemy." }, -- Epic
	{ dino = "DireBear", egg = "Eiszeit_4", name = "Bergarok", model = "Bergarok", special = "Breaking Berg", text = "The biggest peak breaks off its back and falls." }, -- Legendary
	{ dino = "Sabertooth", egg = "Eiszeit_4", name = "Glacierion", model = "Glacierion", special = "Ice Stream", text = "A whole glacier slides across the arena." }, -- Mythic
	-- Eis 5: Tiefeis-Ei (Eiszeit_5)
	{ dino = "Pachyrhinosaurus", egg = "Eiszeit_5", name = "Abyssling", model = "Abyssling", special = "Swallowed Dark", text = "Only its little light is left, then comes the bite." }, -- Rare
	{ dino = "Andrewsarchus", egg = "Eiszeit_5", name = "Coralwyrm", model = "Coralwyrm", special = "Pressure Wave", text = "An underwater roar sends out a wave of bubbles." }, -- Epic
	{ dino = "Cryolophosaurus", egg = "Eiszeit_5", name = "Veilwing", model = "Veilwing", special = "Cold Shock", text = "Its veils wrap around the enemy and freeze." }, -- Epic
	{ dino = "Argentavis", egg = "Eiszeit_5", name = "Narwyrm", model = "Narwyrm", special = "Icebreaker", text = "Bursts through the ice right under the enemy." }, -- Legendary
	{ dino = "Titanoboa", egg = "Eiszeit_5", name = "Leviafrost", model = "Leviafrost", special = "Devouring Whirl", text = "A whirl of ice pulls the enemy down, then come the jaws." }, -- Mythic
	-- Eis 6: Nordlicht-Ei (Eiszeit_6)
	{ dino = "Troodon", egg = "Eiszeit_6", name = "Auroret", model = "Auroret", special = "Northern Fire", text = "Five colorful lights fly in an arc." }, -- Rare
	{ dino = "Elasmosaurus", egg = "Eiszeit_6", name = "Ribbonar", model = "Ribbonar", special = "Ribbon Knot", text = "Ties itself around the enemy and pulls tight." }, -- Epic
	{ dino = "Yutyrannus", egg = "Eiszeit_6", name = "Boreastor", model = "Boreastor", special = "Thunder Front", text = "Every beat of its drums is a bolt of lightning." }, -- Legendary
	{ dino = "Paraceratherium", egg = "Eiszeit_6", name = "Skystrider", model = "Skystrider", special = "Sky Ladder", text = "Pillars of light fall one step at a time." }, -- Legendary
	{ dino = "Basilosaurus", egg = "Eiszeit_6", name = "Auroravel", model = "Auroravel", special = "Aurora Song", text = "Curtains of northern light cut through the arena." }, -- Mythic
	-- Eis 7: Frostkaiser-Ei (Eiszeit_7)
	{ dino = "Megalodon", egg = "Eiszeit_7", name = "Glaciakhan", model = "Glaciakhan", special = "Absolute Zero", text = "Everything freezes, time stands still, then the ice shatters." }, -- Secret
} :: { Slot }

--- Drachen, die in keinem normalen Ei liegen (21.12.2026, Wunsch des Nutzers): Limited-Paket, Secret-Eier und Hybrid-Ei
--- der Drachenwelt. Limited und Secret haben ihre eigene Dino-Art (Config/Limited, Config/SecretEggs), Chancen wie dort.
--- Hybrid-Drachen haben eine eigene ID (`id`); `dino` ist nur die Vorlage für Rolle und Werte. boost gleicht jede
--- Vorlage so aus, dass der Hybrid-Drache gleich viel stärker ist als normale Drachen seiner Insel und Seltenheit, wie es
--- die Dino-Hybride bei den Dinos sind (im Schnitt, Kampfwerte mit Art-Bonus; 21.12.2026, Wunsch des Nutzers). Je Insel
--- gibt es vier. ID und dino nach der Veröffentlichung nie ändern (stehen im Spielstand).
Dragons.extraSlots = {
	{ kind = "Limited", dino = "Mechatyrann", egg = "", name = "Voltaris", model = "Voltaris", special = "Thunderstrike", text = "Becomes lightning itself and strikes four times before the thunder." },
	{ kind = "Limited", dino = "Phantomraptor", egg = "", name = "Dreadflare", model = "Dreadflare", special = "Blue Inferno", text = "Breathes blue fire that burns hotter than any other flame." },
	{ kind = "Limited", dino = "Myzelosaurus", egg = "", name = "Argusar", model = "Argusar", special = "Hundred Eyes", text = "A hundred golden eyes open and each one fires a beam." },
	{ kind = "Limited", dino = "Bluetenhorn", egg = "", name = "Stellantler", model = "Stellantler", special = "Starfall Crown", text = "Its antlers call down the stars, one after the other." },
	{ kind = "Limited", dino = "Runenpanzer", egg = "", name = "Runegard", model = "Runegard", special = "Rune Hammer", text = "Two giant fists of stone fall while the red runes burn." },
	{ kind = "Secret", dino = "Sternschwinge", egg = "", name = "Gravitor", model = "Gravitor", special = "Event Horizon", text = "A black hole opens and nothing gets away, not even light." },
	{ kind = "Secret", dino = "Solarphoenix", egg = "", name = "Solarion", model = "Solarion", special = "Supernova", text = "Turns into a small sun and lets it burst." },
	{ kind = "Secret", dino = "Korallviathan", egg = "", name = "Perlathan", model = "Perlathan", special = "Pearl Tide", text = "A giant shell opens and floods the arena with shining waves." },
	{ kind = "Secret", dino = "Chronodon", egg = "", name = "Chronarch", model = "Chronarch", special = "Time Stop", text = "The clock strikes twelve, time freezes and every blow lands at once." },
	{ kind = "Secret", dino = "Aurorasaurus", egg = "", name = "Auroryx", model = "Auroryx", special = "Polar Night", text = "The sky goes dark, then its glowing horns light up the whole arena." },
	-- Tempel-Insel
	{ kind = "Hybrid", id = "Hybrid_Frostvine", age = "Trias", rarity = "Rare", dino = "Scelidosaurus", egg = "", boost = 0.725, name = "Frostvine", model = "Frostvine", special = "Frozen Garden", text = "Vines grab the enemy and freeze solid." },
	{ kind = "Hybrid", id = "Hybrid_Magmolith", age = "Trias", rarity = "Epic", dino = "Desmatosuchus", egg = "", boost = 1.088, name = "Magmolith", model = "Magmolith", special = "Living Statue", text = "The statue wakes up, and it is full of lava." },
	{ kind = "Hybrid", id = "Hybrid_Gemgrove", age = "Trias", rarity = "Legendary", dino = "Liliensternus", egg = "", boost = 1.686, name = "Gemgrove", model = "Gemgrove", special = "Crystal Bloom", text = "Flowers of crystal grow around the enemy and burst open." },
	{ kind = "Hybrid", id = "Hybrid_Glaciohydra", age = "Trias", rarity = "Mythic", dino = "Dilophosaurus", egg = "", boost = 1.669, name = "Glaciohydra", model = "Glaciohydra", special = "Five Winters", text = "Five heads breathe out five winters at the same time." },
	-- Kristall-Insel
	{ kind = "Hybrid", id = "Hybrid_Emberbat", age = "Jura", rarity = "Rare", dino = "Barosaurus", egg = "", boost = 0.880, name = "Emberbat", model = "Emberbat", special = "Ember Swarm", text = "Calls a swarm of burning bats out of the dark." },
	{ kind = "Hybrid", id = "Hybrid_Jadegeode", age = "Jura", rarity = "Epic", dino = "Mamenchisaurus", egg = "", boost = 0.911, name = "Jadegeode", model = "Jadegeode", special = "Geode Crash", text = "Rolls a giant geode over the enemy until it cracks open." },
	{ kind = "Hybrid", id = "Hybrid_Frosthorn", age = "Jura", rarity = "Legendary", dino = "Brontosaurus", egg = "", boost = 1.608, name = "Frosthorn", model = "Frosthorn", special = "Glacier Charge", text = "Lowers both horns and rams a glacier right into the enemy." },
	{ kind = "Hybrid", id = "Hybrid_Prismagma", age = "Jura", rarity = "Mythic", dino = "Diplodocus", egg = "", boost = 1.151, name = "Prismagma", model = "Prismagma", special = "Molten Prism", text = "Light breaks in its wings and comes out as seven beams of lava." },
	-- Feuer-Insel
	{ kind = "Hybrid", id = "Hybrid_Aurorabeak", age = "Kreide", rarity = "Rare", dino = "Torosaurus", egg = "", boost = 1.182, name = "Aurorabeak", model = "Aurorabeak", special = "Northern Dive", text = "Dives out of the northern lights with glowing claws." },
	{ kind = "Hybrid", id = "Hybrid_Quartzsaw", age = "Kreide", rarity = "Epic", dino = "Dreadnoughtus", egg = "", boost = 0.834, name = "Quartzsaw", model = "Quartzsaw", special = "Quartz Mill", text = "Its back becomes a spinning saw of glowing quartz." },
	{ kind = "Hybrid", id = "Hybrid_Cryophoenix", age = "Kreide", rarity = "Legendary", dino = "Argentinosaurus", egg = "", boost = 0.936, name = "Cryophoenix", model = "Cryophoenix", special = "Frozen Rebirth", text = "Bursts into ice and rises again even colder." },
	{ kind = "Hybrid", id = "Hybrid_Templekhan", age = "Kreide", rarity = "Mythic", dino = "Carcharodontosaurus", egg = "", boost = 1.125, name = "Templekhan", model = "Templekhan", special = "Temple Charge", text = "Runs through a row of temple pillars and takes them all along." },
	-- Eis-Insel
	{ kind = "Hybrid", id = "Hybrid_Thornmite", age = "Eiszeit", rarity = "Rare", dino = "Chalicotherium", egg = "", boost = 1.954, name = "Thornmite", model = "Thornmite", special = "Thorn Hedge", text = "A hedge of icy thorns grows all around the enemy." },
	{ kind = "Hybrid", id = "Hybrid_Opalcrane", age = "Eiszeit", rarity = "Epic", dino = "WoollyRhino", egg = "", boost = 0.902, name = "Opalcrane", model = "Opalcrane", special = "Opal Dance", text = "Dances around the enemy with feathers in every color." },
	{ kind = "Hybrid", id = "Hybrid_Lavafang", age = "Eiszeit", rarity = "Legendary", dino = "DireBear", egg = "", boost = 0.807, name = "Lavafang", model = "Lavafang", special = "Fire and Fang", text = "One bite burns, the next one freezes." },
	{ kind = "Hybrid", id = "Hybrid_Moonglacier", age = "Eiszeit", rarity = "Mythic", dino = "Sabertooth", egg = "", boost = 0.989, name = "Moonglacier", model = "Moonglacier", special = "Frozen Moon", text = "A moon of ice sinks down and breaks apart on the enemy." },
	-- 22.12.2026 (Wunsch des Nutzers): die 5 Drachen aus dem Weihnachts-Ei der Drachenwelt. Gleich stark wie der Weihnachts-Dino in
	-- der Spalte dino (× powerFactor) und wachsen gleich mit, aber mit dem Fortschritt der Drachenwelt (Data/ProfileOps).
	{ kind = "Christmas", id = "XmasDragonGinger", fullId = true, dino = "XmasRaptor", egg = "", name = "Gingerbread Dragon", model = "XmasDragonGinger", special = "Cookie Shower", text = "Giant gingerbread stars and gumdrops pelt the enemy.",
		fact = "Grows with you: stronger in every new world! Christmas dragon: baked from gingerbread, with wings full of icing and gumdrops." },
	{ kind = "Christmas", id = "XmasDragonSnow", fullId = true, dino = "XmasAnky", egg = "", name = "Snowman Dragon", model = "XmasDragonSnow", special = "Snowball Blizzard", text = "A blizzard grabs the enemy while snowballs fly in from every side.",
		fact = "Grows with you: stronger in every new world! Christmas dragon: a snowman that learned to fly, with a top hat, a scarf and a carrot nose." },
	{ kind = "Christmas", id = "XmasDragonCandy", fullId = true, dino = "XmasLongneck", egg = "", name = "Candy Cane Dragon", model = "XmasDragonCandy", special = "Peppermint Mill", text = "Giant peppermint wheels roll in and candy canes strike from above.",
		fact = "Grows with you: stronger in every new world! Christmas dragon: striped like a candy cane from its horns to its tail." },
	{ kind = "Christmas", id = "XmasDragonIce", fullId = true, dino = "XmasTrike", egg = "", name = "Icicle Dragon", model = "XmasDragonIce", special = "Frozen Snowflake", text = "A giant snowflake cuts through every armor, then icicles follow.",
		fact = "Grows with you: stronger in every new world! Christmas dragon: colorful lights hang on its antlers of ice and a gold star floats above its head." },
	{ kind = "Christmas", id = "XmasDragonKrampus", fullId = true, dino = "SantaRex", egg = "", name = "Krampus Dragon", model = "XmasDragonKrampus", special = "Bells of Krampus", text = "Burning bells fall from the sky while his chains hold the enemy.",
		fact = "Grows with you: stronger in every new world! Christmas dragon and the rarest one from the Christmas Dragon Egg. He visits everyone on the naughty list." },
} :: { Slot }

-- 22.12.2026 (Wunsch des Nutzers): Hybride aus dem DNA-Labor der Drachenwelt (Liste und Werte in Config/DragonHybrids)
for _, slot in (require :: any)(script.Parent:WaitForChild("DragonHybrids")) do
	table.insert(Dragons.extraSlots, slot)
end

local byId: { [string]: Slot } = {}
local byDino: { [string]: Slot } = {}
for _, list in { Dragons.slots, Dragons.extraSlots } do
	for _, slot in list do
		byId[if slot.fullId then slot.id :: string else Dragons.idPrefix .. (slot.id or slot.dino)] = slot
		if slot.id == nil then
			byDino[slot.dino] = slot
		end
	end
end
Dragons.byId = byId

--- Drachen-ID zu einer Dino-Art, nil ohne Platz.
function Dragons.idFor(dinoId: any): string?
	return if type(dinoId) == "string" and byDino[dinoId] then Dragons.idPrefix .. dinoId else nil
end

--- Dino-Art hinter einem Drachen, nil bei allem anderen.
function Dragons.dinoOf(id: any): string?
	local slot = if type(id) == "string" then byId[id] else nil
	return if slot then slot.dino else nil
end

--- 22.12.2026 (Wunsch des Nutzers): true bei jedem Drachen (auch Hybrid- und Weihnachts-Drachen), false bei Dinos.
--- Inventar und Team-Auswahl zeigen nur, was zur Welt des Spielers gehört.
function Dragons.isDragon(id: any): boolean
	return type(id) == "string" and (byId[id] ~= nil or string.sub(id, 1, 10) == "XmasDragon")
end

--- Team der Welt, in der der Spieler gerade nicht ist (Data/ProfileOps.switchTeam). Leer, wenn es keins gibt.
function Dragons.restingTeam(profile: any): { string }
	local extra = if type(profile) == "table" then profile.extra else nil
	local saved = if type(extra) == "table" then extra.WorldTeam else nil
	return if type(saved) == "table" and type(saved.team) == "table" then saved.team else {}
end

--- Art, nach der gerechnet wird: beim Drachen seine Dino-Art, sonst die ID selbst.
function Dragons.sourceOf(id: string): string
	return Dragons.dinoOf(id) or id
end

--- "Limited" | "Secret" | "Hybrid" | "Christmas" bei den Drachen aus extraSlots, sonst nil.
function Dragons.kindOf(id: any): string?
	local slot = if type(id) == "string" then byId[id] else nil
	return if slot then slot.kind else nil
end

--- Name des Drachen zu einer Dino-Art (Shop, Chancen), sonst die Dino-Art selbst.
function Dragons.nameFor(dinoId: string): string
	local slot = byDino[dinoId]
	return if slot and slot.name ~= "" then slot.name else dinoId
end

--- 22.12.2026: Fusions-Hybride { id, displayName, rarity, parents = { Drachen-ID, Drachen-ID } } (Form wie Config/Hybrids.list).
Dragons.fusions = {} :: { { id: string, displayName: string, rarity: string, parents: { string } } }
local fusionOf: { [string]: { [string]: any } } = {}
for _, slot in Dragons.extraSlots do
	local parents = slot.parents
	if parents ~= nil then
		local a, b = Dragons.idPrefix .. parents[1], Dragons.idPrefix .. parents[2]
		local def = { id = Dragons.idPrefix .. (slot.id :: string), displayName = slot.name, rarity = slot.rarity :: string, parents = { a, b } }
		table.insert(Dragons.fusions, def)
		fusionOf[a] = fusionOf[a] or {}
		fusionOf[b] = fusionOf[b] or {}
		fusionOf[a][b] = def
		fusionOf[b][a] = def
	end
end

--- Hybrid-Drache zu zwei Eltern-Drachen (Reihenfolge egal) oder nil.
function Dragons.getHybridFor(idA: any, idB: any): any
	local row = if Dragons.live and type(idA) == "string" then fusionOf[idA] else nil
	return if row and type(idB) == "string" then row[idB] else nil
end

--- Dino-Arten der beiden Eltern eines Fusions-Hybrids, sonst nil.
function Dragons.parentDinos(id: any): { string }?
	local slot = if type(id) == "string" then byId[id] else nil
	return if slot then slot.parents else nil
end

--- Hybrid-Drachen einer Insel nach Seltenheit (gleiche Form wie die Ei-Pools): { Rare = { id }, ... }.
--- 22.12.2026: dazu die Fusions-Hybride wie beim Hybrid-Ei der Dinos: ein Elternteil liegt im Ei (inEgg = Dino-Arten des
--- Eis) und allowed(Seltenheit) ist true. Ohne inEgg nur die Hybride der Insel.
function Dragons.hybridPool(age: string, inEgg: { [string]: boolean }?, allowed: ((string) -> boolean)?): { [string]: { string } }
	local pool: { [string]: { string } } = {}
	for _, slot in Dragons.extraSlots do
		local parents = slot.parents
		local fits = slot.age == age
		if parents ~= nil then
			fits = inEgg ~= nil and (inEgg[parents[1]] or inEgg[parents[2]]) == true and (allowed == nil or allowed(slot.rarity :: string))
		end
		if slot.kind == "Hybrid" and fits then
			local rarity = slot.rarity :: string
			pool[rarity] = pool[rarity] or {}
			table.insert(pool[rarity], Dragons.idPrefix .. (slot.id :: string))
		end
	end
	return pool
end

--- Werte-Faktor einer ID: powerFactor beim Drachen (Hybrid-Drachen × ihr boost), sonst 1.
function Dragons.powerOf(id: any): number
	local slot = if type(id) == "string" then byId[id] else nil
	if slot == nil then
		return 1
	end
	return Dragons.powerFactor * (slot.boost or 1)
end

--- Eingetragener Modell-Name (ModelData) oder nil.
function Dragons.modelOf(id: any): string?
	local slot = if type(id) == "string" then byId[id] else nil
	return if slot and slot.model ~= "" then slot.model else nil
end

--- true, wenn für diesen Spieler gerade die Drachen-Regeln gelten (Server und Client).
function Dragons.isActive(player: Player?): boolean
	return Dragons.live and player ~= nil and type(player:GetAttribute(Dragons.worldAttribute)) == "string"
end

--- Trainer-Fortschritt der Drachenwelt aus einem Profil (gleiche Form wie profile.ageProgress).
function Dragons.savedProgress(profile: any): { [string]: number }
	local extra = if type(profile) == "table" then profile.extra else nil
	local saved = if type(extra) == "table" then extra.DragonProgress else nil
	return if type(saved) == "table" then saved else {}
end

--- Fortschritt, der für den Spieler an seinem Ort gilt: Drachenwelt oder Dino-Zeitalter.
function Dragons.progressFor(player: Player?, profile: any): { [string]: number }?
	if Dragons.isActive(player) then
		return Dragons.savedProgress(profile)
	end
	local progress = if type(profile) == "table" then profile.ageProgress else nil
	return if type(progress) == "table" then progress else nil
end

--- Eigenes Konto der Drachenwelt (21.12.2026, Wunsch des Nutzers): Scales und Crystals gelten nur in der Drachenwelt,
--- Münzen und Fossilien nur in der Dino-Welt. profile.coins / profile.currency sind immer das Konto der Welt, in der der
--- Spieler gerade ist; das andere liegt in profile.extra.DragonWallet (on = Drachen-Konto ist gerade aktiv). Umgeschaltet
--- wird in Server/Data; gespeichert wird immer mit dem Dino-Konto in den normalen Feldern (Sessions.writeSession).
function Dragons.inWallet(profile: any): boolean
	local extra = if type(profile) == "table" then profile.extra else nil
	local wallet = if type(extra) == "table" then extra.DragonWallet else nil
	return type(wallet) == "table" and wallet.on == true
end

--- (Münzen, Fossilien) bzw. (Scales, Crystals) einer Welt, egal wo der Spieler gerade ist. Nur lesen.
function Dragons.balanceOf(profile: any, dragon: boolean): (number, number)
	if Dragons.inWallet(profile) == dragon then
		return tonumber(profile.coins) or 0, tonumber(profile.currency) or 0
	end
	local wallet = if type(profile.extra) == "table" then profile.extra.DragonWallet else nil
	if type(wallet) ~= "table" then
		return 0, 0
	end
	return tonumber(wallet.coins) or 0, tonumber(wallet.currency) or 0
end

--- Feste Belohnung in der Währung am Ort des Spielers: in der Drachenwelt mit dem Faktor der Drachenwelt.
function Dragons.scaled(player: Player?, amount: number, currency: string): number
	return if Dragons.isActive(player) then amount * Dragons.moneyFactor(currency) else amount
end

--- Faktor auf Preise und Belohnungen je Währung ("Coins" oder "Fossils").
function Dragons.moneyFactor(currency: any): number
	return if currency == "Coins" then Dragons.coinFactor else Dragons.fossilFactor
end

--- 21.12.2026 (Wunsch des Nutzers): In der Drachenwelt heissen die Münzen "Dragon Scales" und haben ein eigenes Bild
--- (Config/UiIcons dragonScales). Eigenes Konto, siehe Dragons.inWallet.
Dragons.scalesName = "Dragon Scales"
Dragons.scalesEmoji = "🐉"

--- Name der Münzen am Ort des Spielers (`normal` = Name ausserhalb der Drachenwelt).
function Dragons.coinName(player: Player?, normal: string?): string
	return if Dragons.isActive(player) then Dragons.scalesName else (normal or "Coins")
end

--- 21.12.2026 (Wunsch des Nutzers): Zweitwährung der Drachenwelt statt Fossilien (Config/UiIcons dragonCrystals).
--- Eigenes Konto wie bei den Scales.
Dragons.crystalsName = "Dragon Crystals"
Dragons.crystalsEmoji = "💎"

--- Name der Zweitwährung am Ort des Spielers (`normal` = Name ausserhalb der Drachenwelt).
function Dragons.fossilName(player: Player?, normal: string?): string
	return if Dragons.isActive(player) then Dragons.crystalsName else (normal or "Fossils")
end

--- Fortschritt der Drachenwelt (dragon = true) oder der Dino-Zeitalter, egal wo der Spieler gerade steht.
function Dragons.progressOf(profile: any, dragon: boolean?): { [string]: number }?
	if dragon then
		return Dragons.savedProgress(profile)
	end
	local progress = if type(profile) == "table" then profile.ageProgress else nil
	return if type(progress) == "table" then progress else nil
end

--- Ganze Zahl mit Kommas (1,500); ab einer Million kurz (2.5T).
function Dragons.amountText(n: number): string
	for _, step in { { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } } do
		if n >= step[1] :: number then
			return (string.gsub(string.format("%.2f", n / (step[1] :: number)), "%.?0+$", "")) .. (step[2] :: string)
		end
	end
	local text = string.reverse((string.gsub(string.reverse(tostring(math.floor(n))), "(%d%d%d)", "%1,")))
	return (string.gsub(text, "^,", ""))
end

local WORDS = {
	-- 22.12.2026 (Wunsch des Nutzers): Tränke heissen nach der Währung der Welt
	{ "Bone Potion", "Crystal Potion" },
	{ "bone potion", "crystal potion" },
	{ "Money Potion", "Dragon Scales Potion" },
	{ "money potion", "dragon scales potion" },
	{ "Fossil Egg", "Crystal Egg" },
	{ "Coin Egg", "Scale Egg" },
	{ "%f[%a]fossils%f[%A]", "crystals" },
	{ "%f[%a]Fossils%f[%A]", "Crystals" },
	{ "%f[%a]FOSSILS%f[%A]", "CRYSTALS" },
	{ "%f[%a]fossil price%f[%A]", "crystal price" },
	{ "%f[%a]Fossil factor%f[%A]", "Crystal factor" },
	{ "%f[%a]Fossil (%a+)", function(word: string): string?
		return if word == "Pouch" or word == "Crate" or word == "Chest" or word == "Mountain" or word == "Volcano"
			then "Crystal " .. word
			else nil
	end },
	{ "%f[%a]coins%f[%A]", "scales" },
	{ "%f[%a]Coins%f[%A]", "Scales" },
	{ "%f[%a]COINS%f[%A]", "SCALES" },
	{ "💰", Dragons.scalesEmoji },
	-- "🦴 Fossil" ist der Zustand eines Dinos, keine Währung
	{ "🦴( ?%a*)", function(rest: string): string?
		return if rest == " Fossil" then nil else Dragons.crystalsEmoji .. rest
	end },
} :: { { any } }

--- Text in den Worten der Drachenwelt: Münzen -> Scales, Fossilien -> Crystals. Zahlen bleiben.
--- "Fossil" allein (versteinerter Dino, Trophäe) bleibt stehen.
function Dragons.worldText(text: string): string
	if not (string.find(text, "ossil", 1, true) or string.find(text, "OSSIL", 1, true) or string.find(text, "oin", 1, true)
		or string.find(text, "otion", 1, true) or string.find(text, "OIN", 1, true) or string.find(text, "🦴", 1, true) or string.find(text, "💰", 1, true)) then
		return text
	end
	for _, word in WORDS do
		text = string.gsub(text, word[1], word[2])
	end
	return text
end

--- Shop-Texte: feste Mengen ("1,000 fossils", "50M coins") mit dem Faktor der Drachenwelt, dann worldText.
function Dragons.shopText(text: string): string
	text = string.gsub(text, "(%d[%d,]*) fossils", function(digits: string): string?
		local n = tonumber((string.gsub(digits, ",", "")))
		return if n then `{Dragons.amountText(n * Dragons.fossilFactor)} fossils` else nil
	end)
	text = string.gsub(text, "(%d+)M coins", function(digits: string): string?
		local n = tonumber(digits)
		return if n then `{Dragons.amountText(n * 1e6 * Dragons.coinFactor)} coins` else nil
	end)
	-- Pakete heissen in der Drachenwelt nach Drachen ("Limited Dragon Pack")
	text = string.gsub(text, "Dino", "Dragon")
	text = string.gsub(text, "dino", "dragon")
	return Dragons.worldText(text)
end

--- Plätze, denen Name oder Modell fehlt (leer = fertig für live = true).
function Dragons.missing(): { string }
	local result = {}
	for _, slot in Dragons.slots do
		if slot.name == "" or slot.model == "" then
			table.insert(result, `{slot.egg}: {Dragons.idPrefix}{slot.dino}`)
		end
	end
	return result
end

-- Kurze Wirkung hinter dem Text des Spezial-Angriffs (Spielsprache Englisch)
local EFFECT_TEXT: { [string]: string } = {
	Stun = "Stuns.", MultiHit = "Multi-hit.", Bleed = "Causes bleeding.", Shield = "Shields.", Weaken = "Weakens.",
	ArmorPierce = "Breaks armor.", Buff = "Powers up.", Heal = "Heals.", Slow = "Slows.", EnergySteal = "Steals energy.",
}

--- Trägt die Drachen in Shared.Data.DinoStats ein (nur live). limited = true hält sie aus Bot-Teams und Medianen heraus.
function Dragons.extendStats(stats: any)
	if not Dragons.live then
		return
	end
	for id, slot in byId do
		local source = stats[slot.dino]
		if source ~= nil and stats[id] == nil then
			local entry = table.clone(source)
			local power = Dragons.powerOf(id)
			entry.hp = source.hp * power
			entry.attack = source.attack * power
			entry.defense = source.defense * power
			entry.fact = slot.fact or "A dragon from the Dragon World."
			entry.limited = true
			-- eigener Name und Text des Spezial-Angriffs; Wirkung und Stärke bleiben die der Dino-Art (21.12.2026)
			if type(source.special) == "table" and slot.special ~= "" then
				entry.special = table.clone(source.special)
				entry.special.name = slot.special
				local params = source.special.params
				local effect = if type(params) == "table" and params.kind == "Poison" then "Poisons." else EFFECT_TEXT[source.special.type]
				entry.special.description = if effect then `{slot.text} {effect}` else slot.text
			end
			stats[id] = entry
		end
	end
end

--- Trägt die Drachen in Config.Dinos.byId ein (nur live), nicht in list, Portale oder Lexikon.
function Dragons.extendDinos(dinos: any)
	if not Dragons.live then
		return
	end
	for id, slot in byId do
		local source = dinos[slot.dino]
		if source ~= nil and dinos[id] == nil then
			local def = table.clone(source)
			def.id = id
			def.displayName = if slot.name ~= "" then slot.name else `{source.displayName} Dragon`
			dinos[id] = def
		end
	end
end

return Dragons
