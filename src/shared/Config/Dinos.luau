--!strict
--[[
	Dinos.luau – Stammliste aller 124 Dinos (Welle 1, Agent 1; Eiszeit-Portal 07.12.2026; Eier 09.12.2026).

	Enthält NUR Identität: ID, Anzeigename, Portal/Zeitalter, isDinosaur.
	Stats, Seltenheit, Fähigkeiten und Fakten stehen in src/shared/Data/ (Agent 2).

	- id          Wissenschaftlicher Name in PascalCase ohne Leer-/Sonderzeichen
	              (Tyrannosaurus rex -> TyrannosaurusRex). Wird überall als Schlüssel verwendet.
	- displayName Anzeigename (hier zentral änderbar, z. B. für deutsche Namen).
	- portal      Zeitportal / Zeitalter: "Trias", "Jura", "Kreide" oder "Eiszeit".
	- isDinosaur  false = im Prompt mit * markiert: kein echter Dinosaurier
	              (Flugsaurier, Meeresreptil usw.), passt aber zum Thema.
	              Alle Eiszeit-Tiere und Beelzebufo sind false, werden aber wie Dinos behandelt.
	              Ihr displayName ist der englische Name wie in ARK (Direwolf, Woolly Rhino, Dire Bear …),
	              sonst der wissenschaftliche Name (Designer-Wunsch 07.12.2026).

	Reihenfolge = Portal-Reihenfolge Trias, Jura, Kreide, Eiszeit, dann wie im Prompt.
	Die Listen in Portals.luau müssen exakt dieselben IDs enthalten.

	Eier statt Packs (09.12.2026, Designer-Entscheid): Es wird nur noch aus Eiern gezogen (Config/Eggs.luau).
	- Alle 124 Einträge bleiben (alte Spielstände, Handel, Hybride, Lexikon).
	- 10 Arten ziehen um (Eggs.movedDinos): `portal` = Zeitalter ihres Eis. Sie stehen am Ende ihres neuen Abschnitts
	  (Kommentar "vorher ..."). Dilophosaurus, Scelidosaurus, Dimorphodon, Ichthyosaurus: Jura → Trias;
	  Cryolophosaurus (Jura), Edmontosaurus, Pachyrhinosaurus, Troodon, Yutyrannus, Elasmosaurus (Kreide) → Eiszeit.
	- Nachtrag 09.12.2026 (Entscheid des Nutzers): Alle 124 Arten liegen in einem Ei, auch Barosaurus und die
	  19 Kreide-Arten, die zuerst ohne Ei waren. Eggs.retiredDinos ist leer.
	- Regel zu Portals.luau seit 09.12.2026: `Portals.dinoIds` = genau die Arten MIT Ei, jede im Portal ihres
	  `portal` hier (= Eggs.ageOf). Eine Art in Eggs.retiredDinos stünde NUR hier, nicht in Portals.dinoIds.
	  Je Zeitalter: Trias 19, Jura 26, Kreide 50, Eiszeit 29 (alle mit Ei).
]]

export type PortalId = "Trias" | "Jura" | "Kreide" | "Eiszeit"

export type DinoDef = {
	id: string,
	displayName: string,
	portal: PortalId,
	isDinosaur: boolean,
}

local list: { DinoDef } = {
	-- Trias (19: 15 + 4 umgezogen aus Jura, Eier 09.12.2026)
	{ id = "Coelophysis", displayName = "Coelophysis", portal = "Trias", isDinosaur = true },
	{ id = "Herrerasaurus", displayName = "Herrerasaurus", portal = "Trias", isDinosaur = true },
	{ id = "Plateosaurus", displayName = "Plateosaurus", portal = "Trias", isDinosaur = true },
	{ id = "Eoraptor", displayName = "Eoraptor", portal = "Trias", isDinosaur = true },
	{ id = "Liliensternus", displayName = "Liliensternus", portal = "Trias", isDinosaur = true },
	{ id = "Mussaurus", displayName = "Mussaurus", portal = "Trias", isDinosaur = true },
	{ id = "Staurikosaurus", displayName = "Staurikosaurus", portal = "Trias", isDinosaur = true },
	{ id = "Melanorosaurus", displayName = "Melanorosaurus", portal = "Trias", isDinosaur = true },
	{ id = "Dilophosaurus", displayName = "Dilophosaurus", portal = "Trias", isDinosaur = true }, -- 09.12.2026: vorher Jura
	{ id = "Scelidosaurus", displayName = "Scelidosaurus", portal = "Trias", isDinosaur = true }, -- 09.12.2026: vorher Jura
	{ id = "Postosuchus", displayName = "Postosuchus", portal = "Trias", isDinosaur = false },
	{ id = "Nothosaurus", displayName = "Nothosaurus", portal = "Trias", isDinosaur = false },
	{ id = "Shonisaurus", displayName = "Shonisaurus", portal = "Trias", isDinosaur = false },
	{ id = "Eudimorphodon", displayName = "Eudimorphodon", portal = "Trias", isDinosaur = false },
	{ id = "Desmatosuchus", displayName = "Desmatosuchus", portal = "Trias", isDinosaur = false },
	{ id = "Tanystropheus", displayName = "Tanystropheus", portal = "Trias", isDinosaur = false },
	{ id = "Dimetrodon", displayName = "Dimetrodon", portal = "Trias", isDinosaur = false },
	{ id = "Dimorphodon", displayName = "Dimorphodon", portal = "Trias", isDinosaur = false }, -- 09.12.2026: vorher Jura
	{ id = "Ichthyosaurus", displayName = "Ichthyosaurus", portal = "Trias", isDinosaur = false }, -- 09.12.2026: vorher Jura
	-- Jura (26)
	{ id = "Brachiosaurus", displayName = "Brachiosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Stegosaurus", displayName = "Stegosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Allosaurus", displayName = "Allosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Diplodocus", displayName = "Diplodocus", portal = "Jura", isDinosaur = true },
	{ id = "Apatosaurus", displayName = "Apatosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Brontosaurus", displayName = "Brontosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Ceratosaurus", displayName = "Ceratosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Compsognathus", displayName = "Compsognathus", portal = "Jura", isDinosaur = true },
	{ id = "Archaeopteryx", displayName = "Archaeopteryx", portal = "Jura", isDinosaur = true },
	{ id = "Megalosaurus", displayName = "Megalosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Torvosaurus", displayName = "Torvosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Kentrosaurus", displayName = "Kentrosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Camarasaurus", displayName = "Camarasaurus", portal = "Jura", isDinosaur = true },
	{ id = "Mamenchisaurus", displayName = "Mamenchisaurus", portal = "Jura", isDinosaur = true },
	{ id = "Monolophosaurus", displayName = "Monolophosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Guanlong", displayName = "Guanlong", portal = "Jura", isDinosaur = true },
	{ id = "Gigantspinosaurus", displayName = "Gigantspinosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Supersaurus", displayName = "Supersaurus", portal = "Jura", isDinosaur = true },
	{ id = "Barosaurus", displayName = "Barosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Yangchuanosaurus", displayName = "Yangchuanosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Sinraptor", displayName = "Sinraptor", portal = "Jura", isDinosaur = true },
	{ id = "Huayangosaurus", displayName = "Huayangosaurus", portal = "Jura", isDinosaur = true },
	{ id = "Rhamphorhynchus", displayName = "Rhamphorhynchus", portal = "Jura", isDinosaur = false },
	{ id = "Pterodactylus", displayName = "Pterodactylus", portal = "Jura", isDinosaur = false },
	{ id = "Plesiosaurus", displayName = "Plesiosaurus", portal = "Jura", isDinosaur = false },
	{ id = "Liopleurodon", displayName = "Liopleurodon", portal = "Jura", isDinosaur = false },
	-- Kreide (50)
	{ id = "TyrannosaurusRex", displayName = "Tyrannosaurus rex", portal = "Kreide", isDinosaur = true },
	{ id = "Triceratops", displayName = "Triceratops", portal = "Kreide", isDinosaur = true },
	{ id = "Velociraptor", displayName = "Velociraptor", portal = "Kreide", isDinosaur = true },
	{ id = "Spinosaurus", displayName = "Spinosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Ankylosaurus", displayName = "Ankylosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Parasaurolophus", displayName = "Parasaurolophus", portal = "Kreide", isDinosaur = true },
	{ id = "Pachycephalosaurus", displayName = "Pachycephalosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Giganotosaurus", displayName = "Giganotosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Carnotaurus", displayName = "Carnotaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Iguanodon", displayName = "Iguanodon", portal = "Kreide", isDinosaur = true },
	{ id = "Deinonychus", displayName = "Deinonychus", portal = "Kreide", isDinosaur = true },
	{ id = "Utahraptor", displayName = "Utahraptor", portal = "Kreide", isDinosaur = true },
	{ id = "Therizinosaurus", displayName = "Therizinosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Argentinosaurus", displayName = "Argentinosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Gallimimus", displayName = "Gallimimus", portal = "Kreide", isDinosaur = true },
	{ id = "Oviraptor", displayName = "Oviraptor", portal = "Kreide", isDinosaur = true },
	{ id = "Baryonyx", displayName = "Baryonyx", portal = "Kreide", isDinosaur = true },
	{ id = "Suchomimus", displayName = "Suchomimus", portal = "Kreide", isDinosaur = true },
	{ id = "Albertosaurus", displayName = "Albertosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Tarbosaurus", displayName = "Tarbosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Acrocanthosaurus", displayName = "Acrocanthosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Carcharodontosaurus", displayName = "Carcharodontosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Maiasaura", displayName = "Maiasaura", portal = "Kreide", isDinosaur = true },
	{ id = "Corythosaurus", displayName = "Corythosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Styracosaurus", displayName = "Styracosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Protoceratops", displayName = "Protoceratops", portal = "Kreide", isDinosaur = true },
	{ id = "Psittacosaurus", displayName = "Psittacosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Euoplocephalus", displayName = "Euoplocephalus", portal = "Kreide", isDinosaur = true },
	{ id = "Microraptor", displayName = "Microraptor", portal = "Kreide", isDinosaur = true },
	{ id = "Dreadnoughtus", displayName = "Dreadnoughtus", portal = "Kreide", isDinosaur = true },
	{ id = "Saltasaurus", displayName = "Saltasaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Majungasaurus", displayName = "Majungasaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Ouranosaurus", displayName = "Ouranosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Amargasaurus", displayName = "Amargasaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Stygimoloch", displayName = "Stygimoloch", portal = "Kreide", isDinosaur = true },
	{ id = "Deinocheirus", displayName = "Deinocheirus", portal = "Kreide", isDinosaur = true },
	{ id = "Nodosaurus", displayName = "Nodosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Torosaurus", displayName = "Torosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Daspletosaurus", displayName = "Daspletosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Gorgosaurus", displayName = "Gorgosaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Mapusaurus", displayName = "Mapusaurus", portal = "Kreide", isDinosaur = true },
	{ id = "Kosmoceratops", displayName = "Kosmoceratops", portal = "Kreide", isDinosaur = true },
	{ id = "Pteranodon", displayName = "Pteranodon", portal = "Kreide", isDinosaur = false },
	{ id = "Quetzalcoatlus", displayName = "Quetzalcoatlus", portal = "Kreide", isDinosaur = false },
	{ id = "Tapejara", displayName = "Tapejara", portal = "Kreide", isDinosaur = false },
	{ id = "Mosasaurus", displayName = "Mosasaurus", portal = "Kreide", isDinosaur = false },
	{ id = "Kronosaurus", displayName = "Kronosaurus", portal = "Kreide", isDinosaur = false },
	{ id = "Sarcosuchus", displayName = "Sarcosuchus", portal = "Kreide", isDinosaur = false },
	{ id = "Deinosuchus", displayName = "Deinosuchus", portal = "Kreide", isDinosaur = false },
	{ id = "Beelzebufo", displayName = "Beelzebufo", portal = "Kreide", isDinosaur = false },
	-- Eiszeit (29), Känozoikum: 23 Tiere (keine Dinosaurier) + 6 umgezogen aus Jura/Kreide (Eier 09.12.2026)
	{ id = "Megalodon", displayName = "Megalodon", portal = "Eiszeit", isDinosaur = false },
	{ id = "Titanoboa", displayName = "Titanoboa", portal = "Eiszeit", isDinosaur = false },
	{ id = "Mammoth", displayName = "Mammoth", portal = "Eiszeit", isDinosaur = false },
	{ id = "Paraceratherium", displayName = "Paraceratherium", portal = "Eiszeit", isDinosaur = false },
	{ id = "Sabertooth", displayName = "Sabertooth", portal = "Eiszeit", isDinosaur = false },
	{ id = "Basilosaurus", displayName = "Basilosaurus", portal = "Eiszeit", isDinosaur = false },
	{ id = "Argentavis", displayName = "Argentavis", portal = "Eiszeit", isDinosaur = false },
	{ id = "DireBear", displayName = "Dire Bear", portal = "Eiszeit", isDinosaur = false },
	{ id = "Megatherium", displayName = "Megatherium", portal = "Eiszeit", isDinosaur = false },
	{ id = "Gigantopithecus", displayName = "Gigantopithecus", portal = "Eiszeit", isDinosaur = false },
	{ id = "WoollyRhino", displayName = "Woolly Rhino", portal = "Eiszeit", isDinosaur = false },
	{ id = "Megaloceros", displayName = "Megaloceros", portal = "Eiszeit", isDinosaur = false },
	{ id = "Direwolf", displayName = "Direwolf", portal = "Eiszeit", isDinosaur = false },
	{ id = "Thylacoleo", displayName = "Thylacoleo", portal = "Eiszeit", isDinosaur = false },
	{ id = "Andrewsarchus", displayName = "Andrewsarchus", portal = "Eiszeit", isDinosaur = false },
	{ id = "Doedicurus", displayName = "Doedicurus", portal = "Eiszeit", isDinosaur = false },
	{ id = "Daeodon", displayName = "Daeodon", portal = "Eiszeit", isDinosaur = false },
	{ id = "Megalania", displayName = "Megalania", portal = "Eiszeit", isDinosaur = false },
	{ id = "Chalicotherium", displayName = "Chalicotherium", portal = "Eiszeit", isDinosaur = false },
	{ id = "Dodo", displayName = "Dodo", portal = "Eiszeit", isDinosaur = false },
	{ id = "Castoroides", displayName = "Castoroides", portal = "Eiszeit", isDinosaur = false },
	{ id = "Procoptodon", displayName = "Procoptodon", portal = "Eiszeit", isDinosaur = false },
	{ id = "Kairuku", displayName = "Kairuku", portal = "Eiszeit", isDinosaur = false },
	{ id = "Cryolophosaurus", displayName = "Cryolophosaurus", portal = "Eiszeit", isDinosaur = true }, -- 09.12.2026: vorher Jura
	{ id = "Edmontosaurus", displayName = "Edmontosaurus", portal = "Eiszeit", isDinosaur = true }, -- 09.12.2026: vorher Kreide
	{ id = "Pachyrhinosaurus", displayName = "Pachyrhinosaurus", portal = "Eiszeit", isDinosaur = true }, -- 09.12.2026: vorher Kreide
	{ id = "Troodon", displayName = "Troodon", portal = "Eiszeit", isDinosaur = true }, -- 09.12.2026: vorher Kreide
	{ id = "Yutyrannus", displayName = "Yutyrannus", portal = "Eiszeit", isDinosaur = true }, -- 09.12.2026: vorher Kreide
	{ id = "Elasmosaurus", displayName = "Elasmosaurus", portal = "Eiszeit", isDinosaur = false }, -- 09.12.2026: vorher Kreide
}

local byId: { [string]: DinoDef } = {}
for _, dino in list do
	byId[dino.id] = dino
end

-- Battle and preview lookups only. Do not add these to portal, collection or random pools.
byId.Aureon = { id = "Aureon", displayName = "Aureon", portal = "Kreide", isDinosaur = true }
byId.Malgrath = { id = "Malgrath", displayName = "Malgrath", portal = "Kreide", isDinosaur = true }
-- 18.12.2026 Secret-Ei-Dinos (nur aus den 5 Robux-Secret-Eiern, Config/SecretEggs.luau): nicht in list/Portalen/Eiern.
byId.Sternschwinge = { id = "Sternschwinge", displayName = "Sternschwinge", portal = "Eiszeit", isDinosaur = false }
byId.Solarphoenix = { id = "Solarphoenix", displayName = "Solar Phoenix", portal = "Eiszeit", isDinosaur = true }
byId.Korallviathan = { id = "Korallviathan", displayName = "Korallviathan", portal = "Eiszeit", isDinosaur = false }
byId.Chronodon = { id = "Chronodon", displayName = "Chronodon", portal = "Eiszeit", isDinosaur = true }
byId.Aurorasaurus = { id = "Aurorasaurus", displayName = "Aurorasaurus", portal = "Eiszeit", isDinosaur = true }
-- 18.12.2026 Limited-Dinos (nur Shop-Paket, Config/Limited.luau): wie Godly nur hier, nicht in list/Portalen/Eiern.
byId.Mechatyrann = { id = "Mechatyrann", displayName = "Mechatyrann", portal = "Kreide", isDinosaur = true }
byId.Phantomraptor = { id = "Phantomraptor", displayName = "Phantomraptor", portal = "Kreide", isDinosaur = true }
byId.Myzelosaurus = { id = "Myzelosaurus", displayName = "Myzelosaurus", portal = "Jura", isDinosaur = true }
byId.Bluetenhorn = { id = "Bluetenhorn", displayName = "Blossomhorn", portal = "Kreide", isDinosaur = true }
byId.Runenpanzer = { id = "Runenpanzer", displayName = "Runenpanzer", portal = "Kreide", isDinosaur = true }
-- 20.12.2026 Kronarok: nur Bestenlisten-Belohnung (Wochen-Top-3, LeaderboardService/Weekly.luau). Nicht in list/Portalen/Eiern.
byId.Kronarok = { id = "Kronarok", displayName = "Kronarok", portal = "Kreide", isDinosaur = true }

-- 21.12.2026 Weihnachts-Event: 5 Limited-Dinos, nur aus dem Weihnachts-Ei (Config/Christmas.egg). Nur in byId: in keinem
-- Portal, keinem normalen Ei und nicht im Index-Katalog. Bleiben nach dem Event gültig (gekauft = behalten).
byId.XmasRaptor = { id = "XmasRaptor", displayName = "Gingerbread Raptor", portal = "Eiszeit", isDinosaur = true }
byId.XmasAnky = { id = "XmasAnky", displayName = "Snowman Ankylosaurus", portal = "Eiszeit", isDinosaur = true }
byId.XmasLongneck = { id = "XmasLongneck", displayName = "Snowman Longneck", portal = "Eiszeit", isDinosaur = true }
byId.XmasTrike = { id = "XmasTrike", displayName = "Icicle Triceratops", portal = "Eiszeit", isDinosaur = true }
byId.SantaRex = { id = "SantaRex", displayName = "Santa Rex", portal = "Eiszeit", isDinosaur = true }

-- 20.12.2026: Drachen der Drachenwelt, sobald Config/Dragons.live = true ist (nur hier, nicht in list)
;(require :: any)(script.Parent:WaitForChild("Dragons")).extendDinos(byId)

local Dinos = {}

Dinos.list = list
Dinos.byId = byId
Dinos.count = #list

--- Gibt die Definition zurück oder nil, wenn die ID unbekannt ist.
function Dinos.get(id: string): DinoDef?
	return byId[id]
end

--- Ist das eine gültige Dino-ID?
function Dinos.isValidId(id: string): boolean
	return byId[id] ~= nil
end

--- Alle Dinos eines Portals (neue Tabelle, Reihenfolge wie in der Liste).
function Dinos.getByPortal(portal: PortalId): { DinoDef }
	local result: { DinoDef } = {}
	for _, dino in list do
		if dino.portal == portal then
			table.insert(result, dino)
		end
	end
	return result
end

return Dinos
