--!strict
--[[
	Portals.luau – die vier Zeitportale zum Ziehen (Trias, Jura, Kreide, Eiszeit).

	Jedes Portal hat seinen eigenen Kartenpool (dinoIds): 15 + 31 + 55 + 23 = 124 Tiere.
	Trias, Jura und Kreide sind die Listen aus dem Prompt (Kreide plus Beelzebufo).
	Das Eiszeit-Portal (07.12.2026, Designer) enthält Tiere aus dem Känozoikum. Das sind
	keine Dinosaurier, sie werden im Spiel aber wie Dinos behandelt.
	Die IDs müssen mit Dinos.luau übereinstimmen (jeder Dino steht in genau einem Portal).

	Eier statt Packs (09.12.2026, Designer-Entscheid): Gezogen wird aus Eiern (Config/Eggs.luau). Seitdem gilt:
	- dinoIds = die Arten MIT Ei im Zeitalter ihres Eis (Eggs.ageOf, = Dinos.luau `portal`). Reihenfolge wie
	  in Dinos.luau. Nachtrag 09.12.2026 (Entscheid des Nutzers): Alle 124 Arten liegen in einem Ei, also
	  Trias 19, Jura 26, Kreide 50, Eiszeit 29. Die Liste der Arten ohne Ei (Eggs.retiredDinos) ist leer.
	- Regel für später: Eine Art in Eggs.retiredDinos steht NICHT in dinoIds, nur in Dinos.luau (alte
	  Spielstände bleiben gültig). Grund: Wer noch aus dinoIds zieht oder verschenkt (alte Portal-Pools,
	  Spielzeit-Belohnungen), soll nie eine Art ohne Ei liefern.
	- 10 Arten sind umgezogen (Eggs.movedDinos, Kommentar "umgezogen"). Im Eiszeit-Portal stehen damit auch
	  6 Arten aus Jura/Kreide (Cryolophosaurus, Edmontosaurus, Pachyrhinosaurus, Troodon, Yutyrannus,
	  Elasmosaurus); das ist eine Spiel-Entscheidung, kein Fakt über ihre Lebenszeit.
	Neue Portale: hier eintragen, in Portals.order ergänzen und Dinos.luau (PortalId) anpassen. Alles andere (Ziehen, Lexikon, Chancen) liest diese Liste.

	- displayName  Name des Portals im Spiel
	- eraName      Name des Zeitalters (für Karten: "Zeitalter")
	- eraText      Zeitspanne als Text (nur Anzeige, leicht änderbar)
	- dinoIds      Kartenpool dieses Portals (Seltenheit aus Data/DinoStats); seit 09.12.2026 nur Arten mit Ei (alle 124)
	Fehler-Runde C (docs/ABGLEICH.md V4): Feld fantasyDinoIds und getFantasyDinoIds entfernt (Fantasy-Dinos
	gibt es nicht mehr). Zeitlich limitierte Dinos: Config/Limited.luau.
]]

export type PortalDef = {
	id: string,
	displayName: string,
	eraName: string,
	eraText: string,
	dinoIds: { string },
}

local list: { PortalDef } = {
	{
		id = "Trias",
		displayName = "Triassic Portal",
		eraName = "Trias",
		eraText = "about 252 to 201 million years ago",
		dinoIds = {
			"Coelophysis",
			"Herrerasaurus",
			"Plateosaurus",
			"Eoraptor",
			"Liliensternus",
			"Mussaurus",
			"Staurikosaurus",
			"Melanorosaurus",
			"Dilophosaurus",  -- umgezogen 09.12.2026 (vorher Jura)
			"Scelidosaurus",  -- umgezogen 09.12.2026 (vorher Jura)
			"Postosuchus",  -- *
			"Nothosaurus",  -- *
			"Shonisaurus",  -- *
			"Eudimorphodon",  -- *
			"Desmatosuchus",  -- *
			"Tanystropheus",  -- *
			"Dimetrodon",  -- *
			"Dimorphodon",  -- *, umgezogen 09.12.2026 (vorher Jura)
			"Ichthyosaurus",  -- *, umgezogen 09.12.2026 (vorher Jura)
		},
	},
	{
		id = "Jura",
		displayName = "Jurassic Portal",
		eraName = "Jura",
		eraText = "about 201 to 145 million years ago",
		dinoIds = {
			"Brachiosaurus",
			"Stegosaurus",
			"Allosaurus",
			"Diplodocus",
			"Apatosaurus",
			"Brontosaurus",
			"Ceratosaurus",
			"Compsognathus",
			"Archaeopteryx",
			"Megalosaurus",
			"Torvosaurus",
			"Kentrosaurus",
			"Camarasaurus",
			"Mamenchisaurus",
			"Monolophosaurus",
			"Guanlong",
			"Gigantspinosaurus",
			"Supersaurus",
			"Barosaurus",
			"Yangchuanosaurus",
			"Sinraptor",
			"Huayangosaurus",
			"Rhamphorhynchus",  -- *
			"Pterodactylus",  -- *
			"Plesiosaurus",  -- *
			"Liopleurodon",  -- *
		},
	},
	{
		id = "Kreide",
		displayName = "Cretaceous Portal",
		eraName = "Kreide",
		eraText = "about 145 to 66 million years ago",
		dinoIds = {
			"TyrannosaurusRex",
			"Triceratops",
			"Velociraptor",
			"Spinosaurus",
			"Ankylosaurus",
			"Parasaurolophus",
			"Pachycephalosaurus",
			"Giganotosaurus",
			"Carnotaurus",
			"Iguanodon",
			"Deinonychus",
			"Utahraptor",
			"Therizinosaurus",
			"Argentinosaurus",
			"Gallimimus",
			"Oviraptor",
			"Baryonyx",
			"Suchomimus",
			"Albertosaurus",
			"Tarbosaurus",
			"Acrocanthosaurus",
			"Carcharodontosaurus",
			"Maiasaura",
			"Corythosaurus",
			"Styracosaurus",
			"Protoceratops",
			"Psittacosaurus",
			"Euoplocephalus",
			"Microraptor",
			"Dreadnoughtus",
			"Saltasaurus",
			"Majungasaurus",
			"Ouranosaurus",
			"Amargasaurus",
			"Stygimoloch",
			"Deinocheirus",
			"Nodosaurus",
			"Torosaurus",
			"Daspletosaurus",
			"Gorgosaurus",
			"Mapusaurus",
			"Kosmoceratops",
			"Pteranodon",  -- *
			"Quetzalcoatlus",  -- *
			"Tapejara",  -- *
			"Mosasaurus",  -- *
			"Kronosaurus",  -- *
			"Sarcosuchus",  -- *
			"Deinosuchus",  -- *
			"Beelzebufo",  -- *
		},
	},
	{
		-- Eiszeit-Portal (07.12.2026): Tiere aus dem Känozoikum, keine Dinosaurier (alle *).
		-- Seit 09.12.2026 (Eier) zusätzlich 6 umgezogene Arten aus Jura/Kreide (am Ende der Liste).
		-- Nicht alle lebten in der Eiszeit im engen Sinn (z. B. Titanoboa, Basilosaurus); der Name
		-- ist der Spielname des Portals, das Zeitalter heisst Känozoikum (Erdneuzeit).
		id = "Eiszeit",
		displayName = "Ice Age Portal",
		eraName = "Cenozoic",
		eraText = "from about 66 million years ago to a few centuries ago",
		dinoIds = {
			"Megalodon",  -- *
			"Titanoboa",  -- *
			"Mammoth",  -- *
			"Paraceratherium",  -- *
			"Sabertooth",  -- *
			"Basilosaurus",  -- *
			"Argentavis",  -- *
			"DireBear",  -- *
			"Megatherium",  -- *
			"Gigantopithecus",  -- *
			"WoollyRhino",  -- *
			"Megaloceros",  -- *
			"Direwolf",  -- *
			"Thylacoleo",  -- *
			"Andrewsarchus",  -- *
			"Doedicurus",  -- *
			"Daeodon",  -- *
			"Megalania",  -- *
			"Chalicotherium",  -- *
			"Dodo",  -- *
			"Castoroides",  -- *
			"Procoptodon",  -- *
			"Kairuku",  -- *
			"Cryolophosaurus",  -- umgezogen 09.12.2026 (vorher Jura)
			"Edmontosaurus",  -- umgezogen 09.12.2026 (vorher Kreide)
			"Pachyrhinosaurus",  -- umgezogen 09.12.2026 (vorher Kreide)
			"Troodon",  -- umgezogen 09.12.2026 (vorher Kreide)
			"Yutyrannus",  -- umgezogen 09.12.2026 (vorher Kreide)
			"Elasmosaurus",  -- *, umgezogen 09.12.2026 (vorher Kreide)
		},
	},
}

local byId: { [string]: PortalDef } = {}
for _, portal in list do
	byId[portal.id] = portal
end

local Portals = {}

Portals.list = list
Portals.byId = byId
--- Portal-IDs in fester Reihenfolge (für Menüs, Lobby-Anordnung).
Portals.order = { "Trias", "Jura", "Kreide", "Eiszeit" }

function Portals.get(id: string): PortalDef?
	return byId[id]
end

--- Kartenpool (Dino-IDs) eines Portals; leere Liste bei unbekannter ID.
function Portals.getDinoIds(id: string): { string }
	local portal = byId[id]
	if portal then
		return portal.dinoIds
	end
	return {}
end

return Portals
