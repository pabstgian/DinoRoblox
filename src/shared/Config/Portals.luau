--!strict
--[[
	Portals.luau – die drei Zeitportale zum Ziehen (Trias, Jura, Kreide).

	Jedes Portal hat seinen eigenen Kartenpool (dinoIds). Die Listen sind exakt
	die Listen aus dem Prompt: 15 + 31 + 54 = 100 Dinos. Die IDs müssen mit
	Dinos.luau übereinstimmen (jeder Dino steht in genau einem Portal).

	- displayName  Name des Portals im Spiel
	- eraName      Name des Zeitalters (für Karten: "Zeitalter")
	- eraText      Zeitspanne als Text (nur Anzeige, leicht änderbar)
	- dinoIds      Kartenpool dieses Portals (die 100 echten Dinos, Seltenheit aus Data/DinoStats)
	- fantasyDinoIds  Mythisch-/Secret-Fantasy-Dinos dieses Portals (Data/FantasyDinos).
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
		fantasyDinoIds = {
			"LavaDimetrodon", -- Mythisch
			"GeisterHerrerasaurus", -- Mythisch
			"MorgenrotEoraptor", -- Secret
		},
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
		fantasyDinoIds = {
			"KristallStegosaurus", -- Mythisch
			"FrostCryolophosaurus", -- Mythisch
			"GewitterBrachiosaurus", -- Mythisch
			"ZeitrissAllosaurus", -- Secret
		},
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
		},
		fantasyDinoIds = {
			"MeteorRex", -- Mythisch
			"SturmQuetzalcoatlus", -- Mythisch
			"TiefseeMosasaurus", -- Mythisch
			"PolarlichtSpinosaurus", -- Secret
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
Portals.order = { "Trias", "Jura", "Kreide" }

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
