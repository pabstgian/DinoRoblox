--!nonstrict
--[[
	Animations/AttackSignatures.luau – Signatur-Angriff je Dino-Art (19.12.2026, Wunsch des Nutzers: "für jeden Dino
	oder fast jeden Dino eine andere Angriffsanimation ... richtig krass").

	Nur Daten. Jede Art hat drei Texte:
	    1  Szenen der Bubble-/Super-Attacke, mit "|" getrennt (höchstens zwei; die zweite mit getauschten Farben)
	    2  Einschläge (AttackImpacts.HITS), mit "+" getrennt (der erste ist der wichtigste)
	    3  kleine Fassung für den Normalangriff (eine Szene)
	Szene = Name aus AttackScenes/2/3, danach Angaben "schlüssel=wert". Farben kommen aus AttackRecipes.
	Die Bewegung des Dinos steht weiter in AttackRecipes (move, hits, tempo …).

	    Signatures.get(id)            -> { scenes, hits, mini } oder nil
	    Signatures.mix(a, b)          -> Mischung zweier Arten (Hybride): Szene von a, Szene von b, beide Einschläge
]]

local S = {}

local LIST = {
	-------------------------------------------------------------------- Grosse Räuber
	TyrannosaurusRex = { "jaws kind=rex el=sun n=2 scale=1.2 | meteor kind=rock el=fire n=3", "column+quake+blast", "jaws kind=rex el=sun scale=1.15" },
	Giganotosaurus = { "jaws kind=rex el=lava from=ground scale=1.25 | fissure el=lava", "blast+crater+bite", "jaws kind=rex el=lava from=side" },
	Carcharodontosaurus = { "jaws kind=shark el=crystal n=3 scale=1.1 | claws kind=scythe el=crystal cut=side", "cut+nova+bite", "jaws kind=shark el=crystal" },
	Allosaurus = { "claws kind=scythe el=metal cut=cross n=3 scale=1.15 | jaws kind=blade el=metal from=sky", "cut+glass+bite", "claws kind=talon el=metal" },
	Spinosaurus = { "spikes kind=plate pattern=row el=water scale=1.15 | jaws kind=croc el=water from=side", "crown+cut+quake", "jaws kind=croc el=water" },
	Tarbosaurus = { "jaws kind=rex el=sand scale=1.15 | vortex el=sand", "crater+bite", "jaws kind=rex el=sand from=sky" },
	Daspletosaurus = { "jaws kind=rex el=void from=sky n=2", "implode+bite", "jaws kind=rex el=void" },
	Yutyrannus = { "jaws kind=rex el=snow | storm kind=hail el=snow", "nova+bite", "jaws kind=rex el=snow" },
	Acrocanthosaurus = { "jaws kind=blade el=ice from=side n=2", "nova+bite", "jaws kind=blade el=ice" },
	Torvosaurus = { "jaws kind=blade el=fire n=2 | stream el=fire", "blast+bite", "jaws kind=blade el=fire" },
	Albertosaurus = { "jaws kind=blade el=bone tear=0.18", "bite+crater", "jaws kind=blade el=bone" },
	Gorgosaurus = { "jaws kind=needle el=fire from=side n=2", "cut+blast", "jaws kind=needle el=fire" },
	Megalosaurus = { "jaws kind=rex el=bone from=side", "crater+bite", "jaws kind=rex el=bone" },
	Majungasaurus = { "jaws kind=rex el=mud tear=0.25 twist=0.8", "splat+bite", "jaws kind=rex el=mud" },
	Mapusaurus = { "pack kind=raptor el=fire n=3 scale=1.35", "bite+blast", "jaws kind=blade el=fire from=side" },
	Yangchuanosaurus = { "club kind=axe el=bone path=sweep", "cut+crater", "club kind=axe el=bone path=sweep" },
	Ceratosaurus = { "drill el=fire", "column+blast", "horns kind=uni el=fire" },
	Carnotaurus = { "horns kind=bull el=lava", "blast+crater", "horns kind=bull el=lava" },
	Cryolophosaurus = { "prison kind=crystal el=ice", "nova+gust", "spikes kind=crystal pattern=fan el=ice n=4" },
	Dilophosaurus = { "storm kind=rain el=gas | stream el=gas", "splat+implode", "volley kind=thorn el=gas n=4" },
	Monolophosaurus = { "sonic kind=spike el=sun n=3", "column+glass", "club kind=skull el=sun path=punch" },
	Guanlong = { "disc kind=crest el=metal", "nova+cut", "claws kind=hook el=metal cut=down" },
	Eoraptor = { "claws kind=talon el=sand", "cut+crater", "claws kind=talon el=sand" },
	Herrerasaurus = { "claws kind=talon el=fire cut=cross n=3", "blast+cut", "claws kind=talon el=fire" },
	Staurikosaurus = { "jaws kind=needle el=bone", "bite+gust", "jaws kind=needle el=bone" },
	Sinraptor = { "claws kind=talon el=crystal cut=side n=2", "cut+nova", "claws kind=talon el=crystal cut=side" },
	Liliensternus = { "jaws kind=needle el=sun n=3 | disc kind=sun el=sun", "bite+column", "jaws kind=needle el=sun" },
	Coelophysis = { "pack kind=raptor el=spirit n=5 surround=1", "cut+bite", "pack kind=raptor el=spirit n=1" },
	Postosuchus = { "cage kind=ribs el=bone n=5 | jaws kind=croc el=bone", "bite+implode", "jaws kind=croc el=bone" },

	-------------------------------------------------------------------- Raptoren und Läufer
	Velociraptor = { "pack kind=raptor el=crystal n=4 | claws kind=hook el=crystal", "cut+nova", "claws kind=hook el=crystal" },
	Utahraptor = { "claws kind=hook el=fire cut=cross n=4 scale=1.15", "cut+blast", "claws kind=hook el=fire cut=cross n=2" },
	Deinonychus = { "claws kind=hook el=feather cut=down", "cut+gust", "claws kind=hook el=feather" },
	Troodon = { "volley kind=blade pose=orbit el=crystal n=7", "zap+nova", "volley kind=blade el=crystal n=4" },
	Microraptor = { "dive kind=eagle el=void n=4 scale=0.62", "implode+cut", "pack kind=bird el=void n=1" },
	Compsognathus = { "pack kind=raptor el=leaf n=4 scale=0.6", "bite+bloom", "pack kind=raptor el=leaf n=2 scale=0.6" },
	Oviraptor = { "meteor kind=egg el=crystal n=1", "nova+implode", "jaws kind=beak el=crystal" },
	Gallimimus = { "vortex el=wind travels=1 scale=0.85", "gust+crater", "pack kind=raptor el=wind n=1" },
	Deinocheirus = { "claws kind=paw el=wood cut=side", "bloom+cut", "claws kind=paw el=wood cut=side" },
	Therizinosaurus = { "claws kind=scythe el=leaf cut=cross n=4 scale=1.2", "cut+bloom", "claws kind=scythe el=leaf" },
	Baryonyx = { "claws kind=hook el=water cut=up n=2", "crown+cut", "claws kind=hook el=water cut=up" },
	Suchomimus = { "geyser el=water n=4", "crown+bite", "jaws kind=croc el=water from=ground" },
	Dodo = { "meteor kind=egg el=feather n=5", "splat+gust", "jaws kind=beak el=feather" },

	-------------------------------------------------------------------- Hornträger und Panzer
	Triceratops = { "horns kind=tri el=rock scale=1.25 | spikes kind=spike pattern=row el=rock", "quake+crater", "horns kind=tri el=rock" },
	Torosaurus = { "horns kind=tri el=storm | storm el=storm", "zap+crater", "horns kind=tri el=storm" },
	Styracosaurus = { "horns kind=crown el=lava", "blast+nova", "horns kind=crown el=lava" },
	Kosmoceratops = { "shield kind=frill el=crystal", "bloom+nova", "shield kind=frill el=crystal" },
	Protoceratops = { "shield kind=frill el=sand", "crater+gust", "jaws kind=beak el=sand" },
	Pachyrhinosaurus = { "club kind=anvil el=ice path=punch", "nova+glass", "club kind=anvil el=ice path=punch" },
	Psittacosaurus = { "volley kind=quill pose=halo el=leaf n=8", "bloom+bite", "volley kind=quill el=leaf n=4" },
	Pachycephalosaurus = { "club kind=skull el=metal path=punch", "glass+quake", "club kind=skull el=metal path=punch" },
	Stygimoloch = { "horns kind=crown el=void", "implode+glass", "horns kind=crown el=void" },
	Ankylosaurus = { "club kind=ball el=lava path=over scale=1.3", "crater+blast", "club kind=ball el=lava path=sweep" },
	Euoplocephalus = { "club kind=ball el=rock path=sweep", "crater+glass", "club kind=ball el=rock path=sweep" },
	Nodosaurus = { "monolith kind=plate el=rock n=3", "crater+bloom", "shield kind=plate el=rock" },
	Desmatosuchus = { "shield kind=plate el=metal", "glass+crater", "shield kind=plate el=metal" },
	Doedicurus = { "club kind=morning el=rock path=sweep", "crater+nova", "club kind=morning el=rock path=sweep" },
	Stegosaurus = { "monolith kind=plate el=lava n=5 | whip kind=spiked el=lava", "blast+crater+cut", "whip kind=spiked el=lava" },
	Kentrosaurus = { "volley kind=thorn pose=fan el=crystal n=9", "nova+cut", "volley kind=thorn pose=fan el=crystal n=4" },
	Huayangosaurus = { "spikes kind=spike pattern=zig el=bone", "crater+bite", "whip kind=spiked el=bone" },
	Gigantspinosaurus = { "spikes kind=thorn pattern=fan el=metal", "cut+glass", "spikes kind=thorn pattern=fan el=metal n=4" },
	Scelidosaurus = { "spikes kind=plate pattern=row el=leaf", "bloom+crater", "whip el=leaf" },

	-------------------------------------------------------------------- Langhälse
	Brachiosaurus = { "monolith kind=pillar el=rock n=6 scale=1.2 | club kind=foot el=rock path=down scale=1.1", "quake+column+crater", "club kind=foot el=rock path=down" },
	Argentinosaurus = { "club kind=foot el=rock path=down scale=1.4", "quake+crater", "club kind=foot el=rock path=down scale=1.2" },
	Diplodocus = { "whip el=wind n=3 scale=1.2 | vortex el=wind", "glass+gust+cut", "whip el=wind" },
	Brontosaurus = { "storm kind=storm el=storm scale=1.15 | club kind=hoof el=storm path=down", "zap+quake", "club kind=hoof el=storm path=down" },
	Apatosaurus = { "arms kind=neck el=rock n=3", "quake+bloom", "club kind=anvil el=rock path=down" },
	Supersaurus = { "whip el=sand n=2 scale=1.35 | wave el=sand", "quake+gust", "whip el=sand scale=1.2" },
	Dreadnoughtus = { "fissure el=sun scale=1.2", "quake+column", "club kind=foot el=sand path=down" },
	Mamenchisaurus = { "whip el=ice n=2 | club kind=anvil el=ice path=down", "nova+quake", "club kind=anvil el=ice path=down" },
	Barosaurus = { "arms kind=vine el=leaf n=4", "bloom+quake", "arms kind=vine el=leaf n=2" },
	Amargasaurus = { "volley kind=quill pose=orbit el=bone n=9", "bite+nova", "volley kind=quill el=bone n=4" },
	Camarasaurus = { "spikes kind=pillar pattern=row el=wood", "crater+bloom", "club kind=anvil el=wood path=down" },
	Saltasaurus = { "fissure el=sand", "crater+gust", "spikes kind=spike pattern=ring el=sand n=5" },
	Melanorosaurus = { "club kind=hoof el=mud path=down n=2", "quake+splat", "club kind=hoof el=mud path=down" },
	Plateosaurus = { "wave el=sand | claws kind=paw el=sand", "crater+cut", "claws kind=paw el=sand" },
	Mussaurus = { "disc kind=ball el=leaf scale=0.8", "bloom+gust", "club kind=skull el=leaf path=punch" },

	-------------------------------------------------------------------- Entenschnäbel und Verwandte
	Parasaurolophus = { "sonic kind=notes el=crystal n=5", "gust+glass", "sonic kind=round el=crystal n=1" },
	Corythosaurus = { "sonic kind=round el=sun n=5", "glass+column", "sonic kind=round el=sun n=2" },
	Edmontosaurus = { "sonic kind=hex el=leaf n=3", "quake+bloom", "club kind=hoof el=leaf path=down" },
	Maiasaura = { "arms kind=root el=wood n=3", "bloom+crater", "arms kind=root el=wood n=2" },
	Iguanodon = { "spikes kind=thorn pattern=cross el=leaf", "bloom+cut", "horns kind=pike el=leaf" },
	Ouranosaurus = { "meteor kind=sun el=sun n=1", "column+blast", "disc kind=sun el=sun" },

	-------------------------------------------------------------------- Segel, Echsen, Krokodile, Schlangen
	Dimetrodon = { "disc kind=sun el=fire scale=1.25 | stream el=fire", "blast+column+cut", "disc kind=sun el=fire" },
	Megalania = { "stream el=gas", "splat+bite", "jaws kind=needle el=gas" },
	Sarcosuchus = { "jaws kind=croc el=leaf tear=0.3 spin=22", "splat+bloom", "jaws kind=croc el=leaf" },
	Deinosuchus = { "jaws kind=croc el=mud from=ground scale=1.25 n=2", "splat+crown", "jaws kind=croc el=mud" },
	Titanoboa = { "coil kind=serpent el=void scale=1.15 | portal kind=tooth el=void", "implode+bite+splat", "coil kind=serpent el=void" },
	Beelzebufo = { "whip el=mud | club kind=fist el=mud path=down", "splat+quake", "whip el=mud" },

	-------------------------------------------------------------------- Meer
	Megalodon = { "jaws kind=shark el=water from=ground scale=1.5 | wave el=water scale=1.25 own=1", "crown+quake+bite", "jaws kind=shark el=water from=ground scale=1.2" },
	Mosasaurus = { "jaws kind=croc el=water from=ground scale=1.35 | geyser el=water n=4", "crown+bite+splat", "jaws kind=croc el=water from=side" },
	Shonisaurus = { "club kind=fluke el=water path=down scale=1.3 | vortex el=water whirl=1 scale=1.25 own=1", "crown+implode+quake", "club kind=fluke el=water path=down" },
	Liopleurodon = { "vortex el=water whirl=1 | jaws kind=blade el=void from=ground scale=1.2", "implode+crown", "jaws kind=blade el=void from=ground" },
	Basilosaurus = { "wave el=water twin=1 scale=1.2 | coil kind=eel el=water", "crown+column", "club kind=fluke el=water path=sweep" },
	Kronosaurus = { "bubble el=water", "crown+bite", "jaws kind=blade el=water" },
	Elasmosaurus = { "arms kind=neck el=water n=3", "crown+cut", "jaws kind=needle el=water from=sky" },
	Plesiosaurus = { "disc kind=moon el=water n=2", "crown+gust", "club kind=fluke el=water path=punch" },
	Nothosaurus = { "coil kind=eel el=water | geyser el=water n=2", "crown+bite", "coil kind=eel el=water" },
	Ichthyosaurus = { "pack kind=fish el=water n=3 scale=1.15", "crown+glass", "pack kind=fish el=water n=1 scale=1.2" },
	Tanystropheus = { "horns kind=pike el=water scale=1.3 | spikes kind=pillar pattern=ring el=water", "crown+glass", "horns kind=pike el=water" },
	Kairuku = { "volley kind=icicle pose=fan el=ice n=7", "nova+crown", "pack kind=fish el=ice n=1" },

	-------------------------------------------------------------------- Luft
	Quetzalcoatlus = { "dive kind=ptero el=metal scale=1.35 | meteor kind=spear el=metal n=3", "cut+quake", "jaws kind=beak el=metal from=sky" },
	Pteranodon = { "dive kind=ptero el=storm", "zap+gust", "dive kind=ptero el=storm scale=0.8" },
	Pterodactylus = { "meteor kind=spear el=sun n=4", "column+cut", "pack kind=bird el=sun n=1" },
	Dimorphodon = { "dive kind=ptero el=spirit n=3 scale=0.7", "nova+gust", "pack kind=bird el=spirit n=2" },
	Eudimorphodon = { "dive kind=manta el=water n=2 scale=0.9", "crown+cut", "pack kind=bird el=water n=1" },
	Rhamphorhynchus = { "horns kind=pike el=wind", "gust+glass", "horns kind=pike el=wind" },
	Tapejara = { "disc kind=crest el=sun n=2", "bloom+column", "disc kind=crest el=sun" },
	Archaeopteryx = { "volley kind=feather pose=halo el=feather n=12", "gust+cut", "volley kind=feather el=feather n=5" },
	Argentavis = { "vortex el=feather travels=1 | dive kind=eagle el=feather", "gust+cut", "claws kind=talon el=feather" },

	-------------------------------------------------------------------- Säugetiere
	Mammoth = { "horns kind=twin el=ice scale=1.3 | wave el=snow", "nova+quake+crater", "horns kind=twin el=ice" },
	Sabertooth = { "jaws kind=sabre el=ice scale=1.25 | pack kind=wolf el=ice n=2", "nova+cut+bite", "jaws kind=sabre el=ice" },
	Direwolf = { "pack kind=wolf el=storm n=5 surround=1", "zap+bite", "pack kind=wolf el=storm n=1" },
	DireBear = { "claws kind=paw el=ice cut=cross n=2 scale=1.2", "nova+crater", "claws kind=paw el=ice" },
	Gigantopithecus = { "club kind=fist el=rock path=down n=3 | volley kind=rock pose=lift el=rock n=6", "quake+crater", "club kind=fist el=rock path=down" },
	Megatherium = { "claws kind=scythe el=bone cut=up | monolith kind=crystal el=ice n=3", "quake+cut", "claws kind=scythe el=bone cut=up" },
	Paraceratherium = { "club kind=foot el=snow path=down n=3", "quake+nova", "club kind=foot el=snow path=down" },
	WoollyRhino = { "horns kind=uni el=snow", "crater+nova", "horns kind=uni el=snow" },
	Megaloceros = { "horns kind=antler el=wood", "bloom+quake", "horns kind=antler el=wood" },
	Andrewsarchus = { "portal kind=tooth el=void", "implode+bite", "jaws kind=rex el=void from=ground" },
	Thylacoleo = { "claws kind=paw el=bone", "cut+bite", "claws kind=paw el=bone" },
	Chalicotherium = { "claws kind=scythe el=ice n=2", "cut+nova", "claws kind=scythe el=ice" },
	Daeodon = { "horns kind=twin el=lava", "blast+bite", "horns kind=twin el=lava" },
	Procoptodon = { "club kind=fist el=sand path=punch", "gust+crater", "club kind=fist el=sand path=punch" },
	Castoroides = { "club kind=log el=wood path=over", "crown+crater", "club kind=log el=wood path=over" },

	-------------------------------------------------------------------- Göttlich (Malgrath; Aureon hat AureonFx)
	Malgrath = { "portal kind=hand el=void scale=1.35 | claws kind=scythe el=void cut=cross n=3 scale=1.2", "implode+zap+quake", "claws kind=scythe el=void" },

	-- Shop- und Secret-Ei-Dinos: grosse Attacke kommt aus SpecialFx, hier Super-Zugabe und Normalangriff
	Mechatyrann = { "jaws kind=rex el=metal", "glass+zap", "jaws kind=rex el=metal" },
	Phantomraptor = { "pack kind=raptor el=void n=3", "implode+cut", "claws kind=hook el=void" },
	Myzelosaurus = { "arms kind=root el=gas", "splat+bloom", "volley kind=thorn pose=lift el=gas n=4" },
	Bluetenhorn = { "horns kind=tri el=leaf", "bloom+gust", "horns kind=tri el=leaf" },
	Runenpanzer = { "club kind=morning el=crystal path=over", "glass+nova", "club kind=morning el=crystal path=sweep" },
	Sternschwinge = { "meteor kind=star el=sun n=5", "column+nova", "meteor kind=star el=sun n=1" },
	Solarphoenix = { "dive kind=dragon el=fire", "blast+column", "pack kind=bird el=fire n=1" },
	Korallviathan = { "coil kind=serpent el=water", "crown+implode", "coil kind=serpent el=water" },
	Chronodon = { "disc kind=saw el=metal", "glass+column", "disc kind=saw el=metal" },
	Aurorasaurus = { "sonic kind=round el=ice n=4", "nova+column", "sonic kind=hex el=ice n=2" },
	-- 20.12.2026 Kronarok (Bestenlisten-Belohnung): goldene Krone, danach violette Kiefer aus dem Himmel
	Kronarok = { "horns kind=crown el=sun scale=1.3 | jaws kind=rex el=void from=sky n=2 scale=1.2", "crown+implode+quake", "claws kind=hook el=sun" },
	-- 21.12.2026 Weihnachts-Dinos (Config/Christmas.egg); "gift" = Geschenk (AttackScenes3)
	XmasRaptor = { "pack kind=raptor el=wood n=3 scale=1.2 | volley kind=blade el=crystal n=5", "cut+bloom", "claws kind=talon el=crystal cut=cross" },
	XmasAnky = { "disc kind=ball el=snow scale=1.25 | club kind=ball el=snow path=over scale=1.15", "nova+crater", "club kind=ball el=snow path=sweep" },
	XmasLongneck = { "wave el=snow scale=1.25 | monolith kind=crystal el=ice n=5", "quake+nova+crater", "club kind=foot el=snow path=down" },
	XmasTrike = { "meteor kind=ice el=ice n=5 scale=1.2 | horns kind=tri el=ice scale=1.25", "glass+nova+quake", "horns kind=tri el=ice" },
	SantaRex = { "meteor kind=gift el=bone n=5 scale=1.35 | jaws kind=rex el=snow scale=1.15", "crown+blast+quake", "jaws kind=rex el=snow" },
}
S.LIST = LIST

local function parseScene(text)
	local spec
	for word in string.gmatch(text, "%S+") do
		if spec == nil then
			spec = { form = word }
		else
			local k, v = string.match(word, "^(%w+)=(.+)$")
			if k then
				spec[k] = tonumber(v) or v
			end
		end
	end
	return spec
end

--- Eigene Signatur nachtragen (Drachen, 21.12.2026, aus Attacks); vorhandene bleiben.
function S.add(id, row)
	LIST[id] = LIST[id] or row
end

local cache = {}
function S.get(id)
	local row = LIST[id]
	if row == nil then
		return nil
	end
	local sig = cache[id]
	if sig == nil then
		sig = { scenes = {}, hits = string.split(row[2], "+"), mini = parseScene(row[3]) }
		for part in string.gmatch(row[1], "[^|]+") do
			table.insert(sig.scenes, parseScene(part))
		end
		cache[id] = sig
	end
	return sig
end

--[[
	Hybrid: die Hauptszene des ersten Elternteils und die des zweiten schlagen gemeinsam ein, dazu je ein Einschlag.
	Sind beide Szenen gleich gebaut, kommt die zweite aus einer anderen Richtung bzw. nimmt die Nebenszene.
	key (Id des Hybrids) entscheidet, welcher Elternteil den Normalangriff liefert.
]]
function S.mix(a, b, key)
	local A, B = S.get(a), S.get(b)
	if A == nil or B == nil then
		return A or B
	end
	local first, second = table.clone(A.scenes[1]), table.clone(B.scenes[1])
	if first.form == second.form then
		if B.scenes[2] and B.scenes[2].form ~= first.form then
			second = table.clone(B.scenes[2])
		elseif A.scenes[2] and A.scenes[2].form ~= second.form then
			first = table.clone(A.scenes[2])
		elseif first.form == "jaws" then
			second.from = if (first.from or "front") == "ground" then "sky" else "ground"
		elseif first.form == "claws" then
			second.cut = if first.cut == "side" then "up" else "side"
		elseif first.form == "club" then
			second.path = if first.path == "sweep" then "down" else "sweep"
		end
	end
	-- Stoff tauschen: jede Szene trägt auch etwas vom anderen Elternteil
	first.n = if first.n then math.max(1, math.ceil(first.n * 0.7)) else nil
	second.n = if second.n then math.max(1, math.ceil(second.n * 0.7)) else nil
	local sum = 0
	for i = 1, #(key or "") do
		sum += string.byte(key, i)
	end
	local mini = table.clone(if sum % 2 == 0 then A.mini else B.mini)
	mini.el = if sum % 2 == 0 then B.mini.el else A.mini.el
	local hits = { A.hits[1] }
	for _, h in { B.hits[1], B.hits[2], A.hits[2] } do
		if h and not table.find(hits, h) then
			table.insert(hits, h)
		end
	end
	return { scenes = { first, second }, hits = hits, mini = mini, second = 1 }
end

return S
