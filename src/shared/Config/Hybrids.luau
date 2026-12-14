--!strict
--[[
	Hybrids.luau – die 100 Hybride des DNA-Labors: 1-50 die auffälligsten aus den 100 des Prompts,
	51-100 neu seit 14.12.2026 (Eltern nur aus Dinos, die in 1-50 nie Elternteil sind).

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
	{ id = "Rexatops", displayName = "Rexatops", parents = { "TyrannosaurusRex", "Triceratops" }, strength = "erster Angriff doppelt, starker Biss" }, -- 1
	{ id = "Raptorex", displayName = "Raptorex", parents = { "Velociraptor", "TyrannosaurusRex" }, strength = "schnell und hoher Biss-Schaden" }, -- 2
	{ id = "Spinorex", displayName = "Spinorex", parents = { "Spinosaurus", "TyrannosaurusRex" }, strength = "hoher Angriff, Bonus in Wasser-Arenen" }, -- 3
	{ id = "Ankyrex", displayName = "Ankyrex", parents = { "Ankylosaurus", "TyrannosaurusRex" }, strength = "hohe Verteidigung und hoher Angriff" }, -- 4
	{ id = "Raptoryx", displayName = "Raptoryx", parents = { "Velociraptor", "Pteranodon" }, strength = "fliegt, sehr schnell, weicht oft aus" }, -- 5
	{ id = "Carnoraptor", displayName = "Carnoraptor", parents = { "Carnotaurus", "Velociraptor" }, strength = "greift immer zuerst an" }, -- 6
	{ id = "Therizorex", displayName = "Therizorex", parents = { "Therizinosaurus", "TyrannosaurusRex" }, strength = "zwei Treffer pro Angriff" }, -- 7
	{ id = "Dilophoraptor", displayName = "Dilophoraptor", parents = { "Dilophosaurus", "Velociraptor" }, strength = "Giftangriffe mit hohem Tempo" }, -- 8
	{ id = "Yutyraptor", displayName = "Yutyraptor", parents = { "Yutyrannus", "Velociraptor" }, strength = "gefiedert, kältefest, schnell" }, -- 9
	{ id = "Troodactyl", displayName = "Troodactyl", parents = { "Troodon", "Pterodactylus" }, strength = "sieht gegnerische Spezials früher" }, -- 10
	{ id = "Stegorex", displayName = "Stegorex", parents = { "Stegosaurus", "TyrannosaurusRex" }, strength = "Rückschaden" }, -- 11
	{ id = "Ankyraptor", displayName = "Ankyraptor", parents = { "Ankylosaurus", "Velociraptor" }, strength = "schneller Panzer mit Keulenschwanz" }, -- 12
	{ id = "Spinokylus", displayName = "Spinokylus", parents = { "Spinosaurus", "Ankylosaurus" }, strength = "Panzer-Segel, stark in Wasser-Arenen" }, -- 13
	{ id = "Triceraptor", displayName = "Triceraptor", parents = { "Triceratops", "Velociraptor" }, strength = "schnelle Hornattacke" }, -- 14
	{ id = "Pachyrex", displayName = "Pachyrex", parents = { "Pachycephalosaurus", "TyrannosaurusRex" }, strength = "Kopfstoss plus Biss" }, -- 15
	{ id = "Therizitops", displayName = "Therizitops", parents = { "Therizinosaurus", "Triceratops" }, strength = "hohe Verteidigung" }, -- 16
	{ id = "Iguanorex", displayName = "Iguanorex", parents = { "Iguanodon", "TyrannosaurusRex" }, strength = "höhere Krit-Chance" }, -- 17
	{ id = "Pterorex", displayName = "Pterorex", parents = { "Pteranodon", "TyrannosaurusRex" }, strength = "Sturzflug-Spezial" }, -- 18
	{ id = "Quetzarex", displayName = "Quetzarex", parents = { "Quetzalcoatlus", "TyrannosaurusRex" }, strength = "riesiger Flieger mit viel HP" }, -- 19
	{ id = "Mosarex", displayName = "Mosarex", parents = { "Mosasaurus", "TyrannosaurusRex" }, strength = "heilt sich in Wasser-Arenen" }, -- 20
	{ id = "Sarcorex", displayName = "Sarcorex", parents = { "Sarcosuchus", "TyrannosaurusRex" }, strength = "Biss verlangsamt" }, -- 21
	{ id = "Deinospinus", displayName = "Deinospinus", parents = { "Deinosuchus", "Spinosaurus" }, strength = "Bonus gegen Wasser-Dinos" }, -- 22
	{ id = "Liogiga", displayName = "Liogiga", parents = { "Liopleurodon", "Giganotosaurus" }, strength = "Meeresmonster mit Riesenbiss" }, -- 23
	{ id = "Kronospinus", displayName = "Kronospinus", parents = { "Kronosaurus", "Spinosaurus" }, strength = "Wasser-Titan mit viel HP" }, -- 24
	{ id = "Tapejaraptor", displayName = "Tapejaraptor", parents = { "Tapejara", "Velociraptor" }, strength = "senkt gegnerischen Angriff" }, -- 25
	{ id = "Archaeonychus", displayName = "Archaeonychus", parents = { "Archaeopteryx", "Deinonychus" }, strength = "Sprung- und Flugangriff" }, -- 26
	{ id = "Ichthyoraptor", displayName = "Ichthyoraptor", parents = { "Ichthyosaurus", "Velociraptor" }, strength = "schnellster Schwimmer" }, -- 27
	{ id = "Postorex", displayName = "Postorex", parents = { "Postosuchus", "TyrannosaurusRex" }, strength = "sehr starker erster Biss" }, -- 28
	{ id = "Baryosaurus", displayName = "Baryosaurus", parents = { "Baryonyx", "Mosasaurus" }, strength = "Spezial trifft doppelt" }, -- 29
	{ id = "Plesiorex", displayName = "Plesiorex", parents = { "Plesiosaurus", "TyrannosaurusRex" }, strength = "Fernbiss" }, -- 30
	{ id = "Stegotops", displayName = "Stegotops", parents = { "Stegosaurus", "Triceratops" }, strength = "Rückschaden" }, -- 31
	{ id = "Ankylotops", displayName = "Ankylotops", parents = { "Ankylosaurus", "Triceratops" }, strength = "sehr hohe Verteidigung" }, -- 32 (07.12.2026: Ankyrex als Secret jetzt höher)
	{ id = "Dreadnokylus", displayName = "Dreadnokylus", parents = { "Dreadnoughtus", "Ankylosaurus" }, strength = "gepanzerter Riese" }, -- 33
	{ id = "Pachytops", displayName = "Pachytops", parents = { "Pachycephalosaurus", "Triceratops" }, strength = "betäubt oft" }, -- 34
	{ id = "Styracokylus", displayName = "Styracokylus", parents = { "Styracosaurus", "Ankylosaurus" }, strength = "Stachelkragen und Keulenschwanz" }, -- 35
	{ id = "Protoraptor", displayName = "Protoraptor", parents = { "Protoceratops", "Velociraptor" }, strength = "stärker, wenn er angegriffen wird" }, -- 36
	{ id = "Amargadocus", displayName = "Amargadocus", parents = { "Amargasaurus", "Diplodocus" }, strength = "Rückschaden" }, -- 37
	{ id = "Mamenchibrachio", displayName = "Mamenchibrachio", parents = { "Mamenchisaurus", "Brachiosaurus" }, strength = "Fernangriff" }, -- 38
	{ id = "Saltakylus", displayName = "Saltakylus", parents = { "Saltasaurus", "Ankylosaurus" }, strength = "gepanzerter Langhals" }, -- 39
	{ id = "Gallovi", displayName = "Gallovi", parents = { "Gallimimus", "Oviraptor" }, strength = "sehr schnell, stiehlt Spezial-Energie" }, -- 40
	{ id = "Deinotheri", displayName = "Deinotheri", parents = { "Deinocheirus", "Therizinosaurus" }, strength = "Riesenklauen, hoher Schaden" }, -- 41
	{ id = "Plateobrachio", displayName = "Plateobrachio", parents = { "Plateosaurus", "Brachiosaurus" }, strength = "Bonus mit Trias-Dinos im Team" }, -- 42
	{ id = "Tanyplesio", displayName = "Tanyplesio", parents = { "Tanystropheus", "Plesiosaurus" }, strength = "Fernangriff" }, -- 43
	{ id = "Shonichthys", displayName = "Shonichthys", parents = { "Shonisaurus", "Ichthyosaurus" }, strength = "viel HP" }, -- 44
	{ id = "Desmatokylus", displayName = "Desmatokylus", parents = { "Desmatosuchus", "Ankylosaurus" }, strength = "Rückschaden" }, -- 45
	{ id = "Dimetrorex", displayName = "Dimetrorex", parents = { "Dimetrodon", "TyrannosaurusRex" }, strength = "Spezial lädt schneller" }, -- 46
	{ id = "Compsorex", displayName = "Compsorex", parents = { "Compsognathus", "TyrannosaurusRex" }, strength = "klein, schnell, weicht aus" }, -- 47
	{ id = "Microspinus", displayName = "Microspinus", parents = { "Microraptor", "Spinosaurus" }, strength = "fliegender Spino" }, -- 48
	{ id = "Quetzamosa", displayName = "Quetzamosa", parents = { "Quetzalcoatlus", "Mosasaurus" }, strength = "Bonus in Luft und Wasser" }, -- 49
	{ id = "Brachirex", displayName = "Brachirex", parents = { "Brachiosaurus", "TyrannosaurusRex" }, strength = "riesige HP und starker Biss" }, -- 50
	-- 51-100: neu 14.12.2026 (Auftrag des Nutzers: 50 weitere Hybride im selben Stil, nur aus Dinos, die vorher
	-- nie Elternteil waren; Namen und Stärken von 51-60 aus docs/KI-Prompt_Dino-Spiel.md).
	{ id = "Megalosuchus", displayName = "Megalosuchus", parents = { "Megalosaurus", "Suchomimus" }, strength = "robuster Allrounder" }, -- 51
	{ id = "Daspletogorgo", displayName = "Daspletogorgo", parents = { "Daspletosaurus", "Gorgosaurus" }, strength = "Chance auf Doppelbiss" }, -- 52
	{ id = "Sinolophus", displayName = "Sinolophus", parents = { "Sinraptor", "Monolophosaurus" }, strength = "senkt das gegnerische Tempo" }, -- 53
	{ id = "Albertoraptor", displayName = "Albertoraptor", parents = { "Albertosaurus", "Utahraptor" }, strength = "Bonus für jeden Fleischfresser im Team" }, -- 54
	{ id = "Coryparasaur", displayName = "Coryparasaur", parents = { "Corythosaurus", "Parasaurolophus" }, strength = "Team-Angriff und -Verteidigung" }, -- 55
	{ id = "Supercamarus", displayName = "Supercamarus", parents = { "Supersaurus", "Camarasaurus" }, strength = "regeneriert HP im Kampf" }, -- 56
	{ id = "Maiamontus", displayName = "Maiamontus", parents = { "Maiasaura", "Edmontosaurus" }, strength = "heilt das Team bei einem K.O." }, -- 57
	{ id = "Huayangokentrus", displayName = "Huayangokentrus", parents = { "Huayangosaurus", "Kentrosaurus" }, strength = "Rückschaden" }, -- 58
	{ id = "Mussanorus", displayName = "Mussanorus", parents = { "Mussaurus", "Melanorosaurus" }, strength = "HP steigt alle 10 Sekunden" }, -- 59
	{ id = "Rhamphoraptor", displayName = "Rhamphoraptor", parents = { "Rhamphorhynchus", "Utahraptor" }, strength = "hohe Ausweichchance" }, -- 60
	{ id = "Basilodon", displayName = "Basilodon", parents = { "Basilosaurus", "Megalodon" }, strength = "Meeres-Titan, heilt sich in Wasser-Arenen" }, -- 61
	{ id = "Brontomammoth", displayName = "Brontomammoth", parents = { "Brontosaurus", "Mammoth" }, strength = "Stosszahn-Riese mit riesigen HP" }, -- 62
	{ id = "Carcharosaber", displayName = "Carcharosaber", parents = { "Carcharodontosaurus", "Sabertooth" }, strength = "Säbelbiss, mehr Schaden bei normalen Angriffen" }, -- 63
	{ id = "Allowolf", displayName = "Allowolf", parents = { "Allosaurus", "Direwolf" }, strength = "Rudeljäger, greift immer zuerst an" }, -- 64
	{ id = "Elasmoboa", displayName = "Elasmoboa", parents = { "Elasmosaurus", "Titanoboa" }, strength = "Würgegriff aus dem Wasser, verlangsamt" }, -- 65
	{ id = "Beelzelania", displayName = "Beelzelania", parents = { "Beelzebufo", "Megalania" }, strength = "Giftbiss, Blutung über Zeit" }, -- 66
	{ id = "Dimorphavis", displayName = "Dimorphavis", parents = { "Dimorphodon", "Argentavis" }, strength = "Sturzflug, erster Treffer doppelt" }, -- 67
	{ id = "Nothoruku", displayName = "Nothoruku", parents = { "Nothosaurus", "Kairuku" }, strength = "schnellster Schwimmer, Bonus in Wasser-Arenen" }, -- 68
	{ id = "Psittadodo", displayName = "Psittadodo", parents = { "Psittacosaurus", "Dodo" }, strength = "zäher Schnabel, Krits gegen ihn schwächer" }, -- 69
	{ id = "Eocoptodon", displayName = "Eocoptodon", parents = { "Eoraptor", "Procoptodon" }, strength = "Sprungtritte, sehr schnell" }, -- 70
	{ id = "Stygipithecus", displayName = "Stygipithecus", parents = { "Stygimoloch", "Gigantopithecus" }, strength = "Brustklopfen und Kopfstoss betäuben" }, -- 71
	{ id = "Apatotherium", displayName = "Apatotherium", parents = { "Apatosaurus", "Megatherium" }, strength = "Riesenkrallen und Langhals, viel HP" }, -- 72
	{ id = "Ouranotherium", displayName = "Ouranotherium", parents = { "Ouranosaurus", "Chalicotherium" }, strength = "Rückensegel und Hakenklauen, mehr Tempo" }, -- 73
	{ id = "Woollyrhinosaurus", displayName = "Woollyrhinosaurus", parents = { "WoollyRhino", "Pachyrhinosaurus" }, strength = "kältefest, Hornstoss betäubt" }, -- 74
	{ id = "Kosmoceros", displayName = "Kosmoceros", parents = { "Kosmoceratops", "Megaloceros" }, strength = "Prunkkragen mit Geweih, Spezial lädt schneller" }, -- 75
	{ id = "Mapusarchus", displayName = "Mapusarchus", parents = { "Mapusaurus", "Andrewsarchus" }, strength = "Riesenkiefer, Biss senkt Verteidigung" }, -- 76
	{ id = "Thylacophysis", displayName = "Thylacophysis", parents = { "Thylacoleo", "Coelophysis" }, strength = "schnelle Mehrfachtreffer mit Krallen" }, -- 77
	{ id = "Pachyrhinodon", displayName = "Pachyrhinodon", parents = { "Pachyrhinosaurus", "Daeodon" }, strength = "stärker, wenn er angegriffen wird" }, -- 78
	{ id = "Acrobear", displayName = "Acrobear", parents = { "Acrocanthosaurus", "DireBear" }, strength = "Bärenkraft, wird bei wenig HP stärker" }, -- 79
	{ id = "Euoplocurus", displayName = "Euoplocurus", parents = { "Euoplocephalus", "Doedicurus" }, strength = "Keulenschwanz, sehr hohe Verteidigung" }, -- 80
	{ id = "Nodocastor", displayName = "Nodocastor", parents = { "Nodosaurus", "Castoroides" }, strength = "Biber-Panzer, Blocken wirkt stärker" }, -- 81
	{ id = "Torospinus", displayName = "Torospinus", parents = { "Torosaurus", "Gigantspinosaurus" }, strength = "Riesenkragen und Schulterstacheln, Rückschaden" }, -- 82
	{ id = "Scelidostern", displayName = "Scelidostern", parents = { "Scelidosaurus", "Liliensternus" }, strength = "Schuppenpanzer, Verteidigung steigt im Kampf" }, -- 83
	{ id = "Ceratolophus", displayName = "Ceratolophus", parents = { "Ceratosaurus", "Cryolophosaurus" }, strength = "Hornkamm, ignoriert einen Teil der Verteidigung" }, -- 84
	{ id = "Yanglong", displayName = "Yanglong", parents = { "Yangchuanosaurus", "Guanlong" }, strength = "Kombo-Muster leichter zu treffen" }, -- 85
	{ id = "Majungabufo", displayName = "Majungabufo", parents = { "Majungasaurus", "Beelzebufo" }, strength = "Giftschleim senkt gegnerischen Angriff" }, -- 86
	{ id = "Argentitherium", displayName = "Argentitherium", parents = { "Argentinosaurus", "Paraceratherium" }, strength = "riesige HP, sehr langsam" }, -- 87
	{ id = "Baroboa", displayName = "Baroboa", parents = { "Barosaurus", "Titanoboa" }, strength = "Würgehals stiehlt Spezial-Energie" }, -- 88
	{ id = "Torvoleo", displayName = "Torvoleo", parents = { "Torvosaurus", "Thylacoleo" }, strength = "Pranke betäubt manchmal" }, -- 89
	{ id = "Tarboceros", displayName = "Tarboceros", parents = { "Tarbosaurus", "Megaloceros" }, strength = "Geweih-Tyrann, erster Treffer doppelt" }, -- 90
	{ id = "Herreralania", displayName = "Herreralania", parents = { "Herrerasaurus", "Megalania" }, strength = "stark gegen Trias-Dinos" }, -- 91
	{ id = "Eudistaurus", displayName = "Eudistaurus", parents = { "Eudimorphodon", "Staurikosaurus" }, strength = "schnell, höhere Krit-Chance" }, -- 92
	{ id = "Saberdon", displayName = "Saberdon", parents = { "Sabertooth", "Megalodon" }, strength = "Zähne von Hai und Säbelkatze, Bisse bluten" }, -- 93
	{ id = "Allokentrus", displayName = "Allokentrus", parents = { "Allosaurus", "Kentrosaurus" }, strength = "Schulterstacheln, Rückschaden bei Bissen" }, -- 94
	{ id = "Procopithecus", displayName = "Procopithecus", parents = { "Procoptodon", "Gigantopithecus" }, strength = "Box-Kombo, oft zwei Treffer pro Angriff" }, -- 95
	{ id = "Doeditherium", displayName = "Doeditherium", parents = { "Doedicurus", "Megatherium" }, strength = "Panzer-Faultier, Verteidigung steigt bei Treffern" }, -- 96
	{ id = "Elasmorhynchus", displayName = "Elasmorhynchus", parents = { "Elasmosaurus", "Rhamphorhynchus" }, strength = "Fernangriff aus der Luft" }, -- 97
	{ id = "Edmontogorgo", displayName = "Edmontogorgo", parents = { "Edmontosaurus", "Gorgosaurus" }, strength = "zäher Jäger, Effekte wirken schwächer" }, -- 98
	{ id = "Coelosternus", displayName = "Coelosternus", parents = { "Coelophysis", "Liliensternus" }, strength = "extrem schnell, wenig HP" }, -- 99
	{ id = "Dodoraptor", displayName = "Dodoraptor", parents = { "Dodo", "Eoraptor" }, strength = "flinker Picker, weicht oft aus" }, -- 100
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
