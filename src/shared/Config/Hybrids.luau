--!strict
--[[
	Hybrids.luau – alle 100 Hybride des DNA-Labors (exakt laut Prompt).

	Keine Stats (die schreibt Agent 2 nach src/shared/Data/).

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
	{ id = "Gigaspinus", displayName = "Gigaspinus", parents = { "Giganotosaurus", "Spinosaurus" }, strength = "höchster Rohschaden, aber langsam" }, -- 6
	{ id = "Allorex", displayName = "Allorex", parents = { "Allosaurus", "TyrannosaurusRex" }, strength = "ausgewogen, höhere Krit-Chance" }, -- 7
	{ id = "Carnoraptor", displayName = "Carnoraptor", parents = { "Carnotaurus", "Velociraptor" }, strength = "greift immer zuerst an" }, -- 8
	{ id = "Therizorex", displayName = "Therizorex", parents = { "Therizinosaurus", "TyrannosaurusRex" }, strength = "zwei Treffer pro Angriff" }, -- 9
	{ id = "Dilophoraptor", displayName = "Dilophoraptor", parents = { "Dilophosaurus", "Velociraptor" }, strength = "Giftangriffe mit hohem Tempo" }, -- 10
	{ id = "Utahspinus", displayName = "Utahspinus", parents = { "Utahraptor", "Spinosaurus" }, strength = "grosser Raptor mit Segel, Wasserbonus" }, -- 11
	{ id = "Baryraptor", displayName = "Baryraptor", parents = { "Baryonyx", "Velociraptor" }, strength = "stark gegen Wasser-Dinos" }, -- 12
	{ id = "Carcharex", displayName = "Carcharex", parents = { "Carcharodontosaurus", "TyrannosaurusRex" }, strength = "Blutung über Zeit" }, -- 13
	{ id = "Tarbogiga", displayName = "Tarbogiga", parents = { "Tarbosaurus", "Giganotosaurus" }, strength = "viel HP und viel Angriff" }, -- 14
	{ id = "Albertoraptor", displayName = "Albertoraptor", parents = { "Albertosaurus", "Utahraptor" }, strength = "Bonus für jeden Fleischfresser im Team" }, -- 15
	{ id = "Acrospinus", displayName = "Acrospinus", parents = { "Acrocanthosaurus", "Spinosaurus" }, strength = "Spezial lädt schneller" }, -- 16
	{ id = "Majungarex", displayName = "Majungarex", parents = { "Majungasaurus", "TyrannosaurusRex" }, strength = "wird bei wenig HP stärker" }, -- 17
	{ id = "Ceratorex", displayName = "Ceratorex", parents = { "Ceratosaurus", "TyrannosaurusRex" }, strength = "ignoriert einen Teil der Verteidigung" }, -- 18
	{ id = "Megalosuchus", displayName = "Megalosuchus", parents = { "Megalosaurus", "Suchomimus" }, strength = "robuster Allrounder" }, -- 19
	{ id = "Torvorex", displayName = "Torvorex", parents = { "Torvosaurus", "TyrannosaurusRex" }, strength = "schwerer Biss, betäubt manchmal" }, -- 20
	{ id = "Yutyraptor", displayName = "Yutyraptor", parents = { "Yutyrannus", "Velociraptor" }, strength = "gefiedert, kältefest, schnell" }, -- 21
	{ id = "Daspletogorgo", displayName = "Daspletogorgo", parents = { "Daspletosaurus", "Gorgosaurus" }, strength = "Chance auf Doppelbiss" }, -- 22
	{ id = "Mapugiga", displayName = "Mapugiga", parents = { "Mapusaurus", "Giganotosaurus" }, strength = "stärker mit anderen grossen Fleischfressern im Team" }, -- 23
	{ id = "Sinolophus", displayName = "Sinolophus", parents = { "Sinraptor", "Monolophosaurus" }, strength = "senkt das gegnerische Tempo" }, -- 24
	{ id = "Cryolophorex", displayName = "Cryolophorex", parents = { "Cryolophosaurus", "TyrannosaurusRex" }, strength = "Eis-Element, verlangsamt" }, -- 25
	{ id = "Deinoraptor", displayName = "Deinoraptor", parents = { "Deinonychus", "Microraptor" }, strength = "Sprungangriff aus der Luft" }, -- 26
	{ id = "Troodactyl", displayName = "Troodactyl", parents = { "Troodon", "Pterodactylus" }, strength = "sieht gegnerische Spezials früher" }, -- 27
	{ id = "Guanloraptor", displayName = "Guanloraptor", parents = { "Guanlong", "Velociraptor" }, strength = "Kombo-Muster leichter zu treffen" }, -- 28
	{ id = "Herrerarex", displayName = "Herrerarex", parents = { "Herrerasaurus", "TyrannosaurusRex" }, strength = "stark gegen Trias-Dinos" }, -- 29
	{ id = "Coelophoraptor", displayName = "Coelophoraptor", parents = { "Coelophysis", "Velociraptor" }, strength = "extrem schnell, wenig HP" }, -- 30
	{ id = "Stegorex", displayName = "Stegorex", parents = { "Stegosaurus", "TyrannosaurusRex" }, strength = "Rückschaden" }, -- 31
	{ id = "Ankyraptor", displayName = "Ankyraptor", parents = { "Ankylosaurus", "Velociraptor" }, strength = "schneller Panzer mit Keulenschwanz" }, -- 32
	{ id = "Spinokylus", displayName = "Spinokylus", parents = { "Spinosaurus", "Ankylosaurus" }, strength = "Panzer-Segel, stark in Wasser-Arenen" }, -- 33
	{ id = "Triceraptor", displayName = "Triceraptor", parents = { "Triceratops", "Velociraptor" }, strength = "schnelle Hornattacke" }, -- 34
	{ id = "Pachyraptor", displayName = "Pachyraptor", parents = { "Pachycephalosaurus", "Velociraptor" }, strength = "Kopfstoss betäubt" }, -- 35
	{ id = "Pachyrex", displayName = "Pachyrex", parents = { "Pachycephalosaurus", "TyrannosaurusRex" }, strength = "Kopfstoss plus Biss" }, -- 36
	{ id = "Kentrorex", displayName = "Kentrorex", parents = { "Kentrosaurus", "TyrannosaurusRex" }, strength = "Schulterstacheln, Rückschaden" }, -- 37
	{ id = "Gigatops", displayName = "Gigatops", parents = { "Giganotosaurus", "Triceratops" }, strength = "Riesen-Hornangriff" }, -- 38
	{ id = "Therizitops", displayName = "Therizitops", parents = { "Therizinosaurus", "Triceratops" }, strength = "hohe Verteidigung" }, -- 39
	{ id = "Carnotops", displayName = "Carnotops", parents = { "Carnotaurus", "Triceratops" }, strength = "erster Treffer doppelt" }, -- 40
	{ id = "Allostego", displayName = "Allostego", parents = { "Allosaurus", "Stegosaurus" }, strength = "ausgewogen mit Stachelplatten" }, -- 41
	{ id = "Nodorex", displayName = "Nodorex", parents = { "Nodosaurus", "TyrannosaurusRex" }, strength = "Krits gegen ihn schwächer" }, -- 42
	{ id = "Euoplorex", displayName = "Euoplorex", parents = { "Euoplocephalus", "TyrannosaurusRex" }, strength = "gepanzerter Kopf, Keulenschwanz" }, -- 43
	{ id = "Styracorex", displayName = "Styracorex", parents = { "Styracosaurus", "TyrannosaurusRex" }, strength = "Rückschaden bei Bissen" }, -- 44
	{ id = "Iguanorex", displayName = "Iguanorex", parents = { "Iguanodon", "TyrannosaurusRex" }, strength = "höhere Krit-Chance" }, -- 45
	{ id = "Pterorex", displayName = "Pterorex", parents = { "Pteranodon", "TyrannosaurusRex" }, strength = "Sturzflug-Spezial" }, -- 46
	{ id = "Quetzarex", displayName = "Quetzarex", parents = { "Quetzalcoatlus", "TyrannosaurusRex" }, strength = "riesiger Flieger mit viel HP" }, -- 47
	{ id = "Mosarex", displayName = "Mosarex", parents = { "Mosasaurus", "TyrannosaurusRex" }, strength = "heilt sich in Wasser-Arenen" }, -- 48
	{ id = "Sarcorex", displayName = "Sarcorex", parents = { "Sarcosuchus", "TyrannosaurusRex" }, strength = "Biss verlangsamt" }, -- 49
	{ id = "Deinospinus", displayName = "Deinospinus", parents = { "Deinosuchus", "Spinosaurus" }, strength = "Bonus gegen Wasser-Dinos" }, -- 50
	{ id = "Liogiga", displayName = "Liogiga", parents = { "Liopleurodon", "Giganotosaurus" }, strength = "Meeresmonster mit Riesenbiss" }, -- 51
	{ id = "Kronospinus", displayName = "Kronospinus", parents = { "Kronosaurus", "Spinosaurus" }, strength = "Wasser-Titan mit viel HP" }, -- 52
	{ id = "Tapejaraptor", displayName = "Tapejaraptor", parents = { "Tapejara", "Velociraptor" }, strength = "senkt gegnerischen Angriff" }, -- 53
	{ id = "Dimorphoraptor", displayName = "Dimorphoraptor", parents = { "Dimorphodon", "Velociraptor" }, strength = "schnelle Mehrfachtreffer" }, -- 54
	{ id = "Rhamphoraptor", displayName = "Rhamphoraptor", parents = { "Rhamphorhynchus", "Utahraptor" }, strength = "hohe Ausweichchance" }, -- 55
	{ id = "Archaeonychus", displayName = "Archaeonychus", parents = { "Archaeopteryx", "Deinonychus" }, strength = "Sprung- und Flugangriff" }, -- 56
	{ id = "Ichthyoraptor", displayName = "Ichthyoraptor", parents = { "Ichthyosaurus", "Velociraptor" }, strength = "schnellster Schwimmer" }, -- 57
	{ id = "Postorex", displayName = "Postorex", parents = { "Postosuchus", "TyrannosaurusRex" }, strength = "sehr starker erster Biss" }, -- 58
	{ id = "Baryosaurus", displayName = "Baryosaurus", parents = { "Baryonyx", "Mosasaurus" }, strength = "Spezial trifft doppelt" }, -- 59
	{ id = "Plesiorex", displayName = "Plesiorex", parents = { "Plesiosaurus", "TyrannosaurusRex" }, strength = "Fernbiss" }, -- 60
	{ id = "Stegotops", displayName = "Stegotops", parents = { "Stegosaurus", "Triceratops" }, strength = "Rückschaden" }, -- 61
	{ id = "Ankylotops", displayName = "Ankylotops", parents = { "Ankylosaurus", "Triceratops" }, strength = "höchste Verteidigung" }, -- 62
	{ id = "Brachiodocus", displayName = "Brachiodocus", parents = { "Brachiosaurus", "Diplodocus" }, strength = "Riesen-HP, Peitschenschwanz" }, -- 63
	{ id = "Argentibrachio", displayName = "Argentibrachio", parents = { "Argentinosaurus", "Brachiosaurus" }, strength = "meiste HP im Spiel, sehr langsam" }, -- 64
	{ id = "Dreadnokylus", displayName = "Dreadnokylus", parents = { "Dreadnoughtus", "Ankylosaurus" }, strength = "gepanzerter Riese" }, -- 65
	{ id = "Parasauridon", displayName = "Parasauridon", parents = { "Parasaurolophus", "Iguanodon" }, strength = "Ruf stärkt den Angriff des Teams" }, -- 66
	{ id = "Coryparasaur", displayName = "Coryparasaur", parents = { "Corythosaurus", "Parasaurolophus" }, strength = "Team-Angriff und -Verteidigung" }, -- 67
	{ id = "Pachytops", displayName = "Pachytops", parents = { "Pachycephalosaurus", "Triceratops" }, strength = "betäubt oft" }, -- 68
	{ id = "Stygitops", displayName = "Stygitops", parents = { "Stygimoloch", "Triceratops" }, strength = "Rückschaden" }, -- 69
	{ id = "Styracokylus", displayName = "Styracokylus", parents = { "Styracosaurus", "Ankylosaurus" }, strength = "Stachelkragen und Keulenschwanz" }, -- 70
	{ id = "Kosmotops", displayName = "Kosmotops", parents = { "Kosmoceratops", "Triceratops" }, strength = "höhere Krit-Chance" }, -- 71
	{ id = "Torotops", displayName = "Torotops", parents = { "Torosaurus", "Triceratops" }, strength = "Blocken wirkt stärker" }, -- 72
	{ id = "Pachyrhinokylus", displayName = "Pachyrhinokylus", parents = { "Pachyrhinosaurus", "Ankylosaurus" }, strength = "hohe Verteidigung" }, -- 73
	{ id = "Protoraptor", displayName = "Protoraptor", parents = { "Protoceratops", "Velociraptor" }, strength = "stärker, wenn er angegriffen wird" }, -- 74
	{ id = "Psittacotops", displayName = "Psittacotops", parents = { "Psittacosaurus", "Triceratops" }, strength = "durchbricht Panzer" }, -- 75
	{ id = "Amargadocus", displayName = "Amargadocus", parents = { "Amargasaurus", "Diplodocus" }, strength = "Rückschaden" }, -- 76
	{ id = "Mamenchibrachio", displayName = "Mamenchibrachio", parents = { "Mamenchisaurus", "Brachiosaurus" }, strength = "Fernangriff" }, -- 77
	{ id = "Supercamarus", displayName = "Supercamarus", parents = { "Supersaurus", "Camarasaurus" }, strength = "regeneriert HP im Kampf" }, -- 78
	{ id = "Ouranodon", displayName = "Ouranodon", parents = { "Ouranosaurus", "Iguanodon" }, strength = "mehr Tempo" }, -- 79
	{ id = "Saltakylus", displayName = "Saltakylus", parents = { "Saltasaurus", "Ankylosaurus" }, strength = "gepanzerter Langhals" }, -- 80
	{ id = "Maiamontus", displayName = "Maiamontus", parents = { "Maiasaura", "Edmontosaurus" }, strength = "heilt das Team bei einem K.O." }, -- 81
	{ id = "Gallovi", displayName = "Gallovi", parents = { "Gallimimus", "Oviraptor" }, strength = "sehr schnell, stiehlt Spezial-Energie" }, -- 82
	{ id = "Deinotheri", displayName = "Deinotheri", parents = { "Deinocheirus", "Therizinosaurus" }, strength = "Riesenklauen, hoher Schaden" }, -- 83
	{ id = "Gigantstego", displayName = "Gigantstego", parents = { "Gigantspinosaurus", "Stegosaurus" }, strength = "Schulterstacheln und Rückenplatten" }, -- 84
	{ id = "Huayangokentrus", displayName = "Huayangokentrus", parents = { "Huayangosaurus", "Kentrosaurus" }, strength = "Rückschaden" }, -- 85
	{ id = "Scelidokylus", displayName = "Scelidokylus", parents = { "Scelidosaurus", "Ankylosaurus" }, strength = "Verteidigung steigt im Kampf" }, -- 86
	{ id = "Plateobrachio", displayName = "Plateobrachio", parents = { "Plateosaurus", "Brachiosaurus" }, strength = "Bonus mit Trias-Dinos im Team" }, -- 87
	{ id = "Mussanorus", displayName = "Mussanorus", parents = { "Mussaurus", "Melanorosaurus" }, strength = "HP steigt alle 10 Sekunden" }, -- 88
	{ id = "Eoraptorex", displayName = "Eoraptorex", parents = { "Eoraptor", "TyrannosaurusRex" }, strength = "alle Werte leicht erhöht" }, -- 89
	{ id = "Staurikoraptor", displayName = "Staurikoraptor", parents = { "Staurikosaurus", "Velociraptor" }, strength = "schnell, höhere Krit-Chance" }, -- 90
	{ id = "Tanyplesio", displayName = "Tanyplesio", parents = { "Tanystropheus", "Plesiosaurus" }, strength = "Fernangriff" }, -- 91
	{ id = "Nothomosa", displayName = "Nothomosa", parents = { "Nothosaurus", "Mosasaurus" }, strength = "Spezial lädt schneller" }, -- 92
	{ id = "Shonichthys", displayName = "Shonichthys", parents = { "Shonisaurus", "Ichthyosaurus" }, strength = "viel HP" }, -- 93
	{ id = "Desmatokylus", displayName = "Desmatokylus", parents = { "Desmatosuchus", "Ankylosaurus" }, strength = "Rückschaden" }, -- 94
	{ id = "Dimetrorex", displayName = "Dimetrorex", parents = { "Dimetrodon", "TyrannosaurusRex" }, strength = "Spezial lädt schneller" }, -- 95
	{ id = "Eudipteryx", displayName = "Eudipteryx", parents = { "Eudimorphodon", "Pteranodon" }, strength = "schneller Flieger, Mehrfachbisse" }, -- 96
	{ id = "Compsorex", displayName = "Compsorex", parents = { "Compsognathus", "TyrannosaurusRex" }, strength = "klein, schnell, weicht aus" }, -- 97
	{ id = "Microspinus", displayName = "Microspinus", parents = { "Microraptor", "Spinosaurus" }, strength = "fliegender Spino" }, -- 98
	{ id = "Quetzamosa", displayName = "Quetzamosa", parents = { "Quetzalcoatlus", "Mosasaurus" }, strength = "Bonus in Luft und Wasser" }, -- 99
	{ id = "Brachirex", displayName = "Brachirex", parents = { "Brachiosaurus", "TyrannosaurusRex" }, strength = "riesige HP und starker Biss" }, -- 100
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
