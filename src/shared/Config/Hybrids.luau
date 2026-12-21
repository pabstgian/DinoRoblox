--!strict
--[[
	Hybrids.luau – die 150 Hybride des DNA-Labors: 1-50 die auffälligsten aus den 100 des Prompts,
	51-100 neu seit 14.12.2026 (Eltern nur aus Dinos, die in 1-50 nie Elternteil sind),
	101-150 neu seit 19.12.2026 (vor allem Arten, die bis dahin nur einen Hybrid hatten).

	Keine Stats (die schreibt Agent 2 nach src/shared/Data/HybridStats.luau).

	Regeln (Designer-Entscheid 07.12.2026, "fast-paced"):
	- Seltenheit eines Hybrids = Seltenheit des SELTENEREN Elternteils, auch Mythisch und Secret.
	- Ein Hybrid ist VIEL stärker als sein stärkerer Elternteil: Kampfwert ×1,5 bis ×2,0 auf gleichem Level
	  (Data.getCombatRating, StatBonus-Passiv eingerechnet; Stand ×1,56–1,85, Median ×1,71).
	  Regel und Rechnung: Kopf von Shared/Data/HybridStats.luau, Prüfung: python -I tools/sim/audit.py.

	- id           Hybrid-ID (= ursprünglicher Hybridname, Schlüssel für Spielstand/Daten).
	                NICHT ändern, wenn der Spielstand schon existiert.
	- displayName  Anzeigename. Namen sind vorläufig und zentral hier änderbar;
	                nur diesen Wert ändern, nie die id.
	- parents      Paar der Eltern-Dino-IDs. Die Reihenfolge ist egal:
	                getHybridFor(a, b) == getHybridFor(b, a).
	- strength     Stärke des Hybriden als deutscher Text (Anzeige im Labor/Lexikon).

	Nicht gelistete Kombinationen ergeben keinen Hybriden (getHybridFor liefert nil);
	das Labor zeigt das vor dem Bestätigen an.
]]

export type HybridDef = {
	id: string,
	displayName: string,
	parents: { string },
	strength: string,
}

local list: { HybridDef } = {
	{ id = "Rexatops", displayName = "Rexatops", parents = { "TyrannosaurusRex", "Triceratops" }, strength = "double first attack, strong bite" }, -- 1
	{ id = "Raptorex", displayName = "Raptorex", parents = { "Velociraptor", "TyrannosaurusRex" }, strength = "fast with high bite damage" }, -- 2
	{ id = "Spinorex", displayName = "Spinorex", parents = { "Spinosaurus", "TyrannosaurusRex" }, strength = "high attack, bonus in water arenas" }, -- 3
	{ id = "Ankyrex", displayName = "Ankyrex", parents = { "Ankylosaurus", "TyrannosaurusRex" }, strength = "high defense and high attack" }, -- 4
	{ id = "Raptoryx", displayName = "Raptoryx", parents = { "Velociraptor", "Pteranodon" }, strength = "flies, very fast, dodges often" }, -- 5
	{ id = "Carnoraptor", displayName = "Carnoraptor", parents = { "Carnotaurus", "Velociraptor" }, strength = "always attacks first" }, -- 6
	{ id = "Therizorex", displayName = "Therizorex", parents = { "Therizinosaurus", "TyrannosaurusRex" }, strength = "two hits per attack" }, -- 7
	{ id = "Dilophoraptor", displayName = "Dilophoraptor", parents = { "Dilophosaurus", "Velociraptor" }, strength = "poison attacks at high speed" }, -- 8
	{ id = "Yutyraptor", displayName = "Yutyraptor", parents = { "Yutyrannus", "Velociraptor" }, strength = "feathered, cold-proof, fast" }, -- 9
	{ id = "Troodactyl", displayName = "Troodactyl", parents = { "Troodon", "Pterodactylus" }, strength = "sees enemy specials earlier" }, -- 10
	{ id = "Stegorex", displayName = "Stegorex", parents = { "Stegosaurus", "TyrannosaurusRex" }, strength = "reflect damage" }, -- 11
	{ id = "Ankyraptor", displayName = "Ankyraptor", parents = { "Ankylosaurus", "Velociraptor" }, strength = "fast armor with a club tail" }, -- 12
	{ id = "Spinokylus", displayName = "Spinokylus", parents = { "Spinosaurus", "Ankylosaurus" }, strength = "armored sail, strong in water arenas" }, -- 13
	{ id = "Triceraptor", displayName = "Triceraptor", parents = { "Triceratops", "Velociraptor" }, strength = "fast horn attack" }, -- 14
	{ id = "Pachyrex", displayName = "Pachyrex", parents = { "Pachycephalosaurus", "TyrannosaurusRex" }, strength = "headbutt plus bite" }, -- 15
	{ id = "Therizitops", displayName = "Therizitops", parents = { "Therizinosaurus", "Triceratops" }, strength = "high defense" }, -- 16
	{ id = "Iguanorex", displayName = "Iguanorex", parents = { "Iguanodon", "TyrannosaurusRex" }, strength = "higher crit chance" }, -- 17
	{ id = "Pterorex", displayName = "Pterorex", parents = { "Pteranodon", "TyrannosaurusRex" }, strength = "Sturzflug-Spezial" }, -- 18
	{ id = "Quetzarex", displayName = "Quetzarex", parents = { "Quetzalcoatlus", "TyrannosaurusRex" }, strength = "giant flyer with lots of HP" }, -- 19
	{ id = "Mosarex", displayName = "Mosarex", parents = { "Mosasaurus", "TyrannosaurusRex" }, strength = "heals in water arenas" }, -- 20
	{ id = "Sarcorex", displayName = "Sarcorex", parents = { "Sarcosuchus", "TyrannosaurusRex" }, strength = "bite slows" }, -- 21
	{ id = "Deinospinus", displayName = "Deinospinus", parents = { "Deinosuchus", "Spinosaurus" }, strength = "bonus against water dinos" }, -- 22
	{ id = "Liogiga", displayName = "Liogiga", parents = { "Liopleurodon", "Giganotosaurus" }, strength = "sea monster with a giant bite" }, -- 23
	{ id = "Kronospinus", displayName = "Kronospinus", parents = { "Kronosaurus", "Spinosaurus" }, strength = "water titan with lots of HP" }, -- 24
	{ id = "Tapejaraptor", displayName = "Tapejaraptor", parents = { "Tapejara", "Velociraptor" }, strength = "lowers the enemy's attack" }, -- 25
	{ id = "Archaeonychus", displayName = "Archaeonychus", parents = { "Archaeopteryx", "Deinonychus" }, strength = "jump and flying attack" }, -- 26
	{ id = "Ichthyoraptor", displayName = "Ichthyoraptor", parents = { "Ichthyosaurus", "Velociraptor" }, strength = "fastest swimmer" }, -- 27
	{ id = "Postorex", displayName = "Postorex", parents = { "Postosuchus", "TyrannosaurusRex" }, strength = "very strong first bite" }, -- 28
	{ id = "Baryosaurus", displayName = "Baryosaurus", parents = { "Baryonyx", "Mosasaurus" }, strength = "special hits twice" }, -- 29
	{ id = "Plesiorex", displayName = "Plesiorex", parents = { "Plesiosaurus", "TyrannosaurusRex" }, strength = "Fernbiss" }, -- 30
	{ id = "Stegotops", displayName = "Stegotops", parents = { "Stegosaurus", "Triceratops" }, strength = "reflect damage" }, -- 31
	{ id = "Ankylotops", displayName = "Ankylotops", parents = { "Ankylosaurus", "Triceratops" }, strength = "very high defense" }, -- 32 (07.12.2026: Ankyrex als Secret jetzt höher)
	{ id = "Dreadnokylus", displayName = "Dreadnokylus", parents = { "Dreadnoughtus", "Ankylosaurus" }, strength = "armored giant" }, -- 33
	{ id = "Pachytops", displayName = "Pachytops", parents = { "Pachycephalosaurus", "Triceratops" }, strength = "stuns often" }, -- 34
	{ id = "Styracokylus", displayName = "Styracokylus", parents = { "Styracosaurus", "Ankylosaurus" }, strength = "spiked frill and club tail" }, -- 35
	{ id = "Protoraptor", displayName = "Protoraptor", parents = { "Protoceratops", "Velociraptor" }, strength = "stronger when attacked" }, -- 36
	{ id = "Amargadocus", displayName = "Amargadocus", parents = { "Amargasaurus", "Diplodocus" }, strength = "reflect damage" }, -- 37
	{ id = "Mamenchibrachio", displayName = "Mamenchibrachio", parents = { "Mamenchisaurus", "Brachiosaurus" }, strength = "Fernangriff" }, -- 38
	{ id = "Saltakylus", displayName = "Saltakylus", parents = { "Saltasaurus", "Ankylosaurus" }, strength = "armored longneck" }, -- 39
	{ id = "Gallovi", displayName = "Gallovi", parents = { "Gallimimus", "Oviraptor" }, strength = "very fast, steals special energy" }, -- 40
	{ id = "Deinotheri", displayName = "Deinotheri", parents = { "Deinocheirus", "Therizinosaurus" }, strength = "giant claws, high damage" }, -- 41
	{ id = "Plateobrachio", displayName = "Plateobrachio", parents = { "Plateosaurus", "Brachiosaurus" }, strength = "bonus with Triassic dinos in the team" }, -- 42
	{ id = "Tanyplesio", displayName = "Tanyplesio", parents = { "Tanystropheus", "Plesiosaurus" }, strength = "Fernangriff" }, -- 43
	{ id = "Shonichthys", displayName = "Shonichthys", parents = { "Shonisaurus", "Ichthyosaurus" }, strength = "lots of HP" }, -- 44
	{ id = "Desmatokylus", displayName = "Desmatokylus", parents = { "Desmatosuchus", "Ankylosaurus" }, strength = "reflect damage" }, -- 45
	{ id = "Dimetrorex", displayName = "Dimetrorex", parents = { "Dimetrodon", "TyrannosaurusRex" }, strength = "special charges faster" }, -- 46
	{ id = "Compsorex", displayName = "Compsorex", parents = { "Compsognathus", "TyrannosaurusRex" }, strength = "small, fast, dodges" }, -- 47
	{ id = "Microspinus", displayName = "Microspinus", parents = { "Microraptor", "Spinosaurus" }, strength = "flying spino" }, -- 48
	{ id = "Quetzamosa", displayName = "Quetzamosa", parents = { "Quetzalcoatlus", "Mosasaurus" }, strength = "bonus in air and water" }, -- 49
	{ id = "Brachirex", displayName = "Brachirex", parents = { "Brachiosaurus", "TyrannosaurusRex" }, strength = "giant HP and a strong bite" }, -- 50
	-- 51-100: neu 14.12.2026 (Auftrag des Nutzers: 50 weitere Hybride im selben Stil, nur aus Dinos, die vorher
	-- nie Elternteil waren; Namen und Stärken von 51-60 aus docs/KI-Prompt_Dino-Spiel.md).
	{ id = "Megalosuchus", displayName = "Megalosuchus", parents = { "Megalosaurus", "Suchomimus" }, strength = "sturdy all-rounder" }, -- 51
	{ id = "Daspletogorgo", displayName = "Daspletogorgo", parents = { "Daspletosaurus", "Gorgosaurus" }, strength = "chance of a double bite" }, -- 52
	{ id = "Sinolophus", displayName = "Sinolophus", parents = { "Sinraptor", "Monolophosaurus" }, strength = "lowers the enemy's speed" }, -- 53
	{ id = "Albertoraptor", displayName = "Albertoraptor", parents = { "Albertosaurus", "Utahraptor" }, strength = "bonus for every carnivore in the team" }, -- 54
	{ id = "Coryparasaur", displayName = "Coryparasaur", parents = { "Corythosaurus", "Parasaurolophus" }, strength = "team attack and defense" }, -- 55
	{ id = "Supercamarus", displayName = "Supercamarus", parents = { "Supersaurus", "Camarasaurus" }, strength = "regenerates HP in battle" }, -- 56
	{ id = "Maiamontus", displayName = "Maiamontus", parents = { "Maiasaura", "Edmontosaurus" }, strength = "heals the team after a knockout" }, -- 57
	{ id = "Huayangokentrus", displayName = "Huayangokentrus", parents = { "Huayangosaurus", "Kentrosaurus" }, strength = "reflect damage" }, -- 58
	{ id = "Mussanorus", displayName = "Mussanorus", parents = { "Mussaurus", "Melanorosaurus" }, strength = "HP rises every 10 seconds" }, -- 59
	{ id = "Rhamphoraptor", displayName = "Rhamphoraptor", parents = { "Rhamphorhynchus", "Utahraptor" }, strength = "high dodge chance" }, -- 60
	{ id = "Basilodon", displayName = "Basilodon", parents = { "Basilosaurus", "Megalodon" }, strength = "sea titan, heals in water arenas" }, -- 61
	{ id = "Brontomammoth", displayName = "Brontomammoth", parents = { "Brontosaurus", "Mammoth" }, strength = "tusked giant with huge HP" }, -- 62
	{ id = "Carcharosaber", displayName = "Carcharosaber", parents = { "Carcharodontosaurus", "Sabertooth" }, strength = "saber bite, more damage with normal attacks" }, -- 63
	{ id = "Allowolf", displayName = "Allowolf", parents = { "Allosaurus", "Direwolf" }, strength = "pack hunter, always attacks first" }, -- 64
	{ id = "Elasmoboa", displayName = "Elasmoboa", parents = { "Elasmosaurus", "Titanoboa" }, strength = "stranglehold from the water, slows" }, -- 65
	{ id = "Beelzelania", displayName = "Beelzelania", parents = { "Beelzebufo", "Megalania" }, strength = "venom bite, bleeding over time" }, -- 66
	{ id = "Dimorphavis", displayName = "Dimorphavis", parents = { "Dimorphodon", "Argentavis" }, strength = "dive attack, double first hit" }, -- 67
	{ id = "Nothoruku", displayName = "Nothoruku", parents = { "Nothosaurus", "Kairuku" }, strength = "fastest swimmer, bonus in water arenas" }, -- 68
	{ id = "Psittadodo", displayName = "Psittadodo", parents = { "Psittacosaurus", "Dodo" }, strength = "tough beak, crits against it are weaker" }, -- 69
	{ id = "Eocoptodon", displayName = "Eocoptodon", parents = { "Eoraptor", "Procoptodon" }, strength = "jump kicks, very fast" }, -- 70
	{ id = "Stygipithecus", displayName = "Stygipithecus", parents = { "Stygimoloch", "Gigantopithecus" }, strength = "chest beating and headbutts stun" }, -- 71
	{ id = "Apatotherium", displayName = "Apatotherium", parents = { "Apatosaurus", "Megatherium" }, strength = "giant claws and a long neck, lots of HP" }, -- 72
	{ id = "Ouranotherium", displayName = "Ouranotherium", parents = { "Ouranosaurus", "Chalicotherium" }, strength = "back sail and hook claws, more speed" }, -- 73
	{ id = "Woollyrhinosaurus", displayName = "Woollyrhinosaurus", parents = { "WoollyRhino", "Pachyrhinosaurus" }, strength = "cold-proof, horn strike stuns" }, -- 74
	{ id = "Kosmoceros", displayName = "Kosmoceros", parents = { "Kosmoceratops", "Megaloceros" }, strength = "splendid frill with antlers, special charges faster" }, -- 75
	{ id = "Mapusarchus", displayName = "Mapusarchus", parents = { "Mapusaurus", "Andrewsarchus" }, strength = "giant jaws, bite lowers defense" }, -- 76
	{ id = "Thylacophysis", displayName = "Thylacophysis", parents = { "Thylacoleo", "Coelophysis" }, strength = "fast multi-hits with claws" }, -- 77
	{ id = "Pachyrhinodon", displayName = "Pachyrhinodon", parents = { "Pachyrhinosaurus", "Daeodon" }, strength = "stronger when attacked" }, -- 78
	{ id = "Acrobear", displayName = "Acrobear", parents = { "Acrocanthosaurus", "DireBear" }, strength = "bear strength, gets stronger at low HP" }, -- 79
	{ id = "Euoplocurus", displayName = "Euoplocurus", parents = { "Euoplocephalus", "Doedicurus" }, strength = "club tail, very high defense" }, -- 80
	{ id = "Nodocastor", displayName = "Nodocastor", parents = { "Nodosaurus", "Castoroides" }, strength = "beaver armor, blocking works better" }, -- 81
	{ id = "Torospinus", displayName = "Torospinus", parents = { "Torosaurus", "Gigantspinosaurus" }, strength = "giant frill and shoulder spikes, reflects damage" }, -- 82
	{ id = "Scelidostern", displayName = "Scelidostern", parents = { "Scelidosaurus", "Liliensternus" }, strength = "scale armor, defense rises during battle" }, -- 83
	{ id = "Ceratolophus", displayName = "Ceratolophus", parents = { "Ceratosaurus", "Cryolophosaurus" }, strength = "horn crest, ignores part of the defense" }, -- 84
	{ id = "Yanglong", displayName = "Yanglong", parents = { "Yangchuanosaurus", "Guanlong" }, strength = "combo pattern easier to hit" }, -- 85
	{ id = "Majungabufo", displayName = "Majungabufo", parents = { "Majungasaurus", "Beelzebufo" }, strength = "poison slime lowers the enemy's attack" }, -- 86
	{ id = "Argentitherium", displayName = "Argentitherium", parents = { "Argentinosaurus", "Paraceratherium" }, strength = "giant HP, very slow" }, -- 87
	{ id = "Baroboa", displayName = "Baroboa", parents = { "Barosaurus", "Titanoboa" }, strength = "strangling neck steals special energy" }, -- 88
	{ id = "Torvoleo", displayName = "Torvoleo", parents = { "Torvosaurus", "Thylacoleo" }, strength = "paw sometimes stuns" }, -- 89
	{ id = "Tarboceros", displayName = "Tarboceros", parents = { "Tarbosaurus", "Megaloceros" }, strength = "antlered tyrant, double first hit" }, -- 90
	{ id = "Herreralania", displayName = "Herreralania", parents = { "Herrerasaurus", "Megalania" }, strength = "strong against Triassic dinos" }, -- 91
	{ id = "Eudistaurus", displayName = "Eudistaurus", parents = { "Eudimorphodon", "Staurikosaurus" }, strength = "fast, higher crit chance" }, -- 92
	{ id = "Saberdon", displayName = "Saberdon", parents = { "Sabertooth", "Megalodon" }, strength = "teeth of shark and saber cat, bites cause bleeding" }, -- 93
	{ id = "Allokentrus", displayName = "Allokentrus", parents = { "Allosaurus", "Kentrosaurus" }, strength = "shoulder spikes, reflects bite damage" }, -- 94
	{ id = "Procopithecus", displayName = "Procopithecus", parents = { "Procoptodon", "Gigantopithecus" }, strength = "boxing combo, often two hits per attack" }, -- 95
	{ id = "Doeditherium", displayName = "Doeditherium", parents = { "Doedicurus", "Megatherium" }, strength = "armored sloth, defense rises when hit" }, -- 96
	{ id = "Elasmorhynchus", displayName = "Elasmorhynchus", parents = { "Elasmosaurus", "Rhamphorhynchus" }, strength = "ranged attack from the air" }, -- 97
	{ id = "Edmontogorgo", displayName = "Edmontogorgo", parents = { "Edmontosaurus", "Gorgosaurus" }, strength = "tough hunter, effects are weaker on it" }, -- 98
	{ id = "Coelosternus", displayName = "Coelosternus", parents = { "Coelophysis", "Liliensternus" }, strength = "extremely fast, low HP" }, -- 99
	{ id = "Dodoraptor", displayName = "Dodoraptor", parents = { "Dodo", "Eoraptor" }, strength = "nimble pecker, dodges often" }, -- 100
	-- 101-150: neu 19.12.2026 (Auftrag des Nutzers: 50 weitere Hybride im selben Stil; fast alle Arten kommen jetzt in
	-- mindestens zwei Hybriden vor, oft mit Partnern aus verschiedenen Seltenheiten).
	{ id = "Dimetrostaurus", displayName = "Dimetrostaurus", parents = { "Dimetrodon", "Staurikosaurus" }, strength = "sun sail, charges the special quickly" }, -- 101
	{ id = "Dilonorosaurus", displayName = "Dilonorosaurus", parents = { "Dilophosaurus", "Melanorosaurus" }, strength = "giant frill scares enemies, poison lasts long" }, -- 102
	{ id = "Mussosuchus", displayName = "Mussosuchus", parents = { "Postosuchus", "Mussaurus" }, strength = "short legs, giant bite" }, -- 103
	{ id = "Tanymorphodon", displayName = "Tanymorphodon", parents = { "Tanystropheus", "Eudimorphodon" }, strength = "ranged attack from the air with its harpoon neck" }, -- 104
	{ id = "Shonimorphodon", displayName = "Shonimorphodon", parents = { "Shonisaurus", "Dimorphodon" }, strength = "flying giant fish, strong in air and water" }, -- 105
	{ id = "Huayarrerasaurus", displayName = "Huayarrerasaurus", parents = { "Herrerasaurus", "Huayangosaurus" }, strength = "nimble spiked raider, reflects bite damage" }, -- 106
	{ id = "Gigantoplateus", displayName = "Gigantoplateus", parents = { "Plateosaurus", "Gigantspinosaurus" }, strength = "giant shoulder spikes, sharp thumb claws" }, -- 107
	{ id = "Desmatoscelis", displayName = "Desmatoscelis", parents = { "Desmatosuchus", "Scelidosaurus" }, strength = "spike fence, almost impossible to break" }, -- 108
	{ id = "Nothodactylus", displayName = "Nothodactylus", parents = { "Nothosaurus", "Pterodactylus" }, strength = "fisher from the sky, dodges" }, -- 109
	{ id = "Guanlodocus", displayName = "Guanlodocus", parents = { "Diplodocus", "Guanlong" }, strength = "dragon longneck, its call strengthens the team" }, -- 110
	{ id = "Nodopleurodon", displayName = "Nodopleurodon", parents = { "Liopleurodon", "Nodosaurus" }, strength = "armored sea raider, gets tougher when hit" }, -- 111
	{ id = "Compsobronto", displayName = "Compsobronto", parents = { "Brontosaurus", "Compsognathus" }, strength = "running longneck, very fast" }, -- 112
	{ id = "Apatouranus", displayName = "Apatouranus", parents = { "Apatosaurus", "Ouranosaurus" }, strength = "giant sail, heals over time" }, -- 113
	{ id = "Supertorosaurus", displayName = "Supertorosaurus", parents = { "Supersaurus", "Torosaurus" }, strength = "giant HP, neck shield high above" }, -- 114
	{ id = "Barogimoloch", displayName = "Barogimoloch", parents = { "Barosaurus", "Stygimoloch" }, strength = "headbutt from great height, sometimes stuns" }, -- 115
	{ id = "Mamenchiraptor", displayName = "Mamenchiraptor", parents = { "Mamenchisaurus", "Microraptor" }, strength = "longneck with feathered legs, dodges" }, -- 116
	{ id = "Camargasaurus", displayName = "Camargasaurus", parents = { "Camarasaurus", "Amargasaurus" }, strength = "spiky mane, effects are weaker on it" }, -- 117
	{ id = "Monoviraptor", displayName = "Monoviraptor", parents = { "Monolophosaurus", "Oviraptor" }, strength = "proud rooster, higher crit chance" }, -- 118
	{ id = "Psittasinraptor", displayName = "Psittasinraptor", parents = { "Sinraptor", "Psittacosaurus" }, strength = "parrot beak cracks the defense" }, -- 119
	{ id = "Yangjara", displayName = "Yangjara", parents = { "Yangchuanosaurus", "Tapejara" }, strength = "glowing sail crest lowers the defense" }, -- 120
	{ id = "Archaeotops", displayName = "Archaeotops", parents = { "Archaeopteryx", "Protoceratops" }, strength = "four-legged griffin, jumps and flutters" }, -- 121
	{ id = "Iguanalosaurus", displayName = "Iguanalosaurus", parents = { "Megalosaurus", "Iguanodon" }, strength = "dagger thumbs, hits sometimes cause bleeding" }, -- 122
	{ id = "Kosmoceratosaurus", displayName = "Kosmoceratosaurus", parents = { "Ceratosaurus", "Kosmoceratops" }, strength = "horn crown, furious at low HP" }, -- 123
	{ id = "Torvoplocephalus", displayName = "Torvoplocephalus", parents = { "Torvosaurus", "Euoplocephalus" }, strength = "club tail sometimes stuns" }, -- 124
	{ id = "Gallimammoth", displayName = "Gallimammoth", parents = { "Mammoth", "Gallimimus" }, strength = "mammoth on stilt legs, cold-proof" }, -- 125
	{ id = "Basilocastor", displayName = "Basilocastor", parents = { "Basilosaurus", "Castoroides" }, strength = "whale with a beaver tail, heals in water" }, -- 126
	{ id = "Giganokairuku", displayName = "Giganokairuku", parents = { "Giganotosaurus", "Kairuku" }, strength = "giant penguin, fast in water" }, -- 127
	{ id = "Carcharosalta", displayName = "Carcharosalta", parents = { "Carcharodontosaurus", "Saltasaurus" }, strength = "land shark, strong special ability" }, -- 128
	{ id = "Maiabear", displayName = "Maiabear", parents = { "DireBear", "Maiasaura" }, strength = "mother bear, heals the team after a knockout" }, -- 129
	{ id = "Direnychus", displayName = "Direnychus", parents = { "Direwolf", "Deinonychus" }, strength = "pack hunter, stronger with carnivores in the team" }, -- 130
	{ id = "Argentonyx", displayName = "Argentonyx", parents = { "Argentavis", "Baryonyx" }, strength = "giant fisher of the skies, attacks first" }, -- 131
	{ id = "Paracerolophus", displayName = "Paracerolophus", parents = { "Paraceratherium", "Parasaurolophus" }, strength = "hears every danger early, trumpets loudly" }, -- 132
	{ id = "Yutyrhino", displayName = "Yutyrhino", parents = { "Yutyrannus", "WoollyRhino" }, strength = "snow tyrant, rams with its giant horn" }, -- 133
	{ id = "Tarbodaeon", displayName = "Tarbodaeon", parents = { "Tarbosaurus", "Daeodon" }, strength = "wild boar, gets angrier when hit" }, -- 134
	{ id = "Daspletotherium", displayName = "Daspletotherium", parents = { "Daspletosaurus", "Chalicotherium" }, strength = "long hook arms, lots of damage" }, -- 135
	{ id = "Acrorythosaurus", displayName = "Acrorythosaurus", parents = { "Acrocanthosaurus", "Corythosaurus" }, strength = "helmet and sail, blocks more damage" }, -- 136
	{ id = "Argentidurus", displayName = "Argentidurus", parents = { "Argentinosaurus", "Doedicurus" }, strength = "walking fortress, gets tougher and tougher" }, -- 137
	{ id = "Troodosuchus", displayName = "Troodosuchus", parents = { "Deinosuchus", "Troodon" }, strength = "sprinting crocodile with night eyes" }, -- 138
	{ id = "Styracomimus", displayName = "Styracomimus", parents = { "Suchomimus", "Styracosaurus" }, strength = "spiky sun, strong against water dinos" }, -- 139
	{ id = "Majungodon", displayName = "Majungodon", parents = { "Majungasaurus", "Procoptodon" }, strength = "hopping boxer, often hits twice" }, -- 140
	{ id = "Albertotaurus", displayName = "Albertotaurus", parents = { "Albertosaurus", "Carnotaurus" }, strength = "fighting bull, double first hit" }, -- 141
	{ id = "Kronokentrus", displayName = "Kronokentrus", parents = { "Kronosaurus", "Kentrosaurus" }, strength = "swimming sea urchin, reflects damage" }, -- 142
	{ id = "Edmontosuchus", displayName = "Edmontosuchus", parents = { "Sarcosuchus", "Edmontosaurus" }, strength = "spoon bill, hits slow the enemy" }, -- 143
	{ id = "Dreadnorhinus", displayName = "Dreadnorhinus", parents = { "Dreadnoughtus", "Pachyrhinosaurus" }, strength = "living battering ram, lots of HP and defense" }, -- 144
	{ id = "Mapupithecus", displayName = "Mapupithecus", parents = { "Mapusaurus", "Gigantopithecus" }, strength = "giant ape with a predator's jaw, strong fists" }, -- 145
	{ id = "Quetzarchus", displayName = "Quetzarchus", parents = { "Andrewsarchus", "Quetzalcoatlus" }, strength = "winged wolf, steals special energy" }, -- 146
	{ id = "Cryolosaber", displayName = "Cryolosaber", parents = { "Cryolophosaurus", "Sabertooth" }, strength = "ice cat, slows enemies with cold" }, -- 147
	{ id = "Dodocheirus", displayName = "Dodocheirus", parents = { "Deinocheirus", "Dodo" }, strength = "round as a ball with giant paws, heals itself" }, -- 148
	{ id = "Plesioraptor", displayName = "Plesioraptor", parents = { "Plesiosaurus", "Eoraptor" }, strength = "water runner with paddles, very nimble" }, -- 149
	{ id = "Stegobufo", displayName = "Stegobufo", parents = { "Beelzebufo", "Stegosaurus" }, strength = "poison toad with a plated crest, poisons often" }, -- 150
}

local byId: { [string]: HybridDef } = {}
local byPair: { [string]: HybridDef } = {}

--- Schlüssel für ein Eltern-Paar, unabhängig von der Reihenfolge.
local function pairKey(idA: string, idB: string): string
	if idA <= idB then
		return idA .. "|" .. idB
	end
	return idB .. "|" .. idA
end

for _, hybrid in list do
	byId[hybrid.id] = hybrid
	byPair[pairKey(hybrid.parents[1], hybrid.parents[2])] = hybrid
end

local Hybrids = {}

Hybrids.list = list
Hybrids.byId = byId
Hybrids.count = #list

function Hybrids.get(id: string): HybridDef?
	return byId[id]
end

function Hybrids.isValidId(id: string): boolean
	return byId[id] ~= nil
end

--- Liefert den Hybriden für ein Eltern-Paar (Reihenfolge egal) oder nil.
function Hybrids.getHybridFor(idA: string, idB: string): HybridDef?
	return byPair[pairKey(idA, idB)]
end

return Hybrids
