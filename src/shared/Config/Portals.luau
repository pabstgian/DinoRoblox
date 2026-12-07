--!strict
--[[
	Portals.luau – die vier Zeitportale zum Ziehen (Trias, Jura, Kreide, Eiszeit).

	Jedes Portal hat seinen eigenen Kartenpool (dinoIds): 15 + 31 + 55 + 23 = 124 Tiere.
	Trias, Jura und Kreide sind die Listen aus dem Prompt (Kreide plus Beelzebufo).
	Das Eiszeit-Portal (07.12.2026, Designer) enthält Tiere aus dem Känozoikum. Das sind
	keine Dinosaurier, sie werden im Spiel aber wie Dinos behandelt.
	Die IDs müssen mit Dinos.luau übereinstimmen (jeder Dino steht in genau einem Portal).
	Neue Portale: hier eintragen, in Portals.order ergänzen, Dinos.luau (PortalId) und
	Packs.defaultPortals anpassen. Alles andere (Ziehen, Lexikon, Chancen) liest diese Liste.

	- displayName  Name des Portals im Spiel
	- eraName      Name des Zeitalters (für Karten: "Zeitalter")
	- eraText      Zeitspanne als Text (nur Anzeige, leicht änderbar)
	- dinoIds      Kartenpool dieses Portals (Seltenheit aus Data/DinoStats)
	- fantasyDinoIds  Fantasy-/Sonder-Dinos dieses Portals (Data/FantasyDinos), derzeit leer.
	               Seltenheit steht im Daten-Modul. Der Ziehdienst prüft beim Start, dass
	               Portal und Seltenheit dort übereinstimmen, und ergänzt fehlende Einträge
	               aus Data.getFantasyPool (Warnung im Log).
]]

export type PortalDef = {
	id: string,
	displayName: string,
	eraName: string,
	eraText: string,
	dinoIds: { string },
	fantasyDinoIds: { string },
}

local list: { PortalDef } = {
	{
		id = "Trias",
		displayName = "Trias-Portal",
		eraName = "Trias",
		eraText = "vor ca. 252 bis 201 Mio. Jahren",
		dinoIds = {
			"Coelophysis",
			"Herrerasaurus",
			"Plateosaurus",
			"Eoraptor",
			"Liliensternus",
			"Mussaurus",
			"Staurikosaurus",
			"Melanorosaurus",
			"Postosuchus",  -- *
			"Nothosaurus",  -- *
			"Shonisaurus",  -- *
			"Eudimorphodon",  -- *
			"Desmatosuchus",  -- *
			"Tanystropheus",  -- *
			"Dimetrodon",  -- *
		},
		fantasyDinoIds = {}, -- Fantasy-Dinos entfernt (07.12.2026); Mythisch/Secret = echte Dinos aus dinoIds
	},
	{
		id = "Jura",
		displayName = "Jura-Portal",
		eraName = "Jura",
		eraText = "vor ca. 201 bis 145 Mio. Jahren",
		dinoIds = {
			"Brachiosaurus",
			"Stegosaurus",
			"Allosaurus",
			"Diplodocus",
			"Apatosaurus",
			"Brontosaurus",
			"Dilophosaurus",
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
			"Scelidosaurus",
			"Cryolophosaurus",
			"Supersaurus",
			"Barosaurus",
			"Yangchuanosaurus",
			"Sinraptor",
			"Huayangosaurus",
			"Dimorphodon",  -- *
			"Rhamphorhynchus",  -- *
			"Pterodactylus",  -- *
			"Plesiosaurus",  -- *
			"Liopleurodon",  -- *
			"Ichthyosaurus",  -- *
		},
		fantasyDinoIds = {}, -- Fantasy-Dinos entfernt (07.12.2026); Mythisch/Secret = echte Dinos aus dinoIds
	},
	{
		id = "Kreide",
		displayName = "Kreide-Portal",
		eraName = "Kreide",
		eraText = "vor ca. 145 bis 66 Mio. Jahren",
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
			"Troodon",
			"Baryonyx",
			"Suchomimus",
			"Albertosaurus",
			"Tarbosaurus",
			"Acrocanthosaurus",
			"Carcharodontosaurus",
			"Edmontosaurus",
			"Maiasaura",
			"Corythosaurus",
			"Styracosaurus",
			"Pachyrhinosaurus",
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
			"Yutyrannus",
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
			"Elasmosaurus",  -- *
			"Kronosaurus",  -- *
			"Sarcosuchus",  -- *
			"Deinosuchus",  -- *
			"Beelzebufo",  -- * (Riesenfrosch, 07.12.2026)
		},
		fantasyDinoIds = {}, -- Fantasy-Dinos entfernt (07.12.2026); Mythisch/Secret = echte Dinos aus dinoIds
	},
	{
		-- Eiszeit-Portal (07.12.2026): Tiere aus dem Känozoikum, keine Dinosaurier (alle *).
		-- Nicht alle lebten in der Eiszeit im engen Sinn (z. B. Titanoboa, Basilosaurus); der Name
		-- ist der Spielname des Portals, das Zeitalter heisst Känozoikum (Erdneuzeit).
		id = "Eiszeit",
		displayName = "Eiszeit-Portal",
		eraName = "Känozoikum",
		eraText = "vor ca. 66 Mio. Jahren bis vor wenigen Jahrhunderten",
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
		},
		fantasyDinoIds = {},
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

--- Fantasy-Dinos (Mythisch/Secret) eines Portals; leere Liste bei unbekannter ID.
function Portals.getFantasyDinoIds(id: string): { string }
	local portal = byId[id]
	if portal then
		return portal.fantasyDinoIds
	end
	return {}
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
