--!strict
--[[
	Animations/AttackRecipes.luau – Angriffs-Rezepte aller 124 Arten und 100 Hybride (Angriffsanimationen 11.12.2026).

	Je Eintrag:
	  normal  Normalangriff (Bewegung, Felder in Choreo.luau) + fx = kleine Effekte am Ziel je Treffer-Marker
	  bubble  Bubble-Attacke (Bewegung wie oben) + source (Quelle der Effekte: mouth, head, horn, tail, foot, front,
	          claw, wing, body, back, ground) + color/color2 (Namen aus Attacks.COLORS) + fx (Bausteine aus
	          BattleUIController/AttackFxBlocks.luau, "name" oder "name:arg"; Phase ergibt sich aus dem Baustein)
	  super   (optional, später) eigener Super; fehlt er, spielt Super die Bubble-Attacke
	Stufen nach Seltenheit (Attacks.TIERS): 1 eine klare Bewegung / ein Baustein, 2 Zweitbewegung / 2–3 Bausteine,
	3 Choreografie mit Nachschlag / Kombination, 4 Sprung, Drehung, Aufrichten, Brüllen, 3 Treffer / Show-Moment,
	5 (Secret) die Spitze. Effekt-Extras je Stufe ergänzt AttackFx automatisch (Licht, Blitz, Schockwelle, Frame).
	Hybride: Bewegung mischt beide Eltern, Effekt-Stufe mindestens 4, jeder mit eigener Folge.
	Prüfung (vollständig, keine zwei gleich): python -I -B tools/attacks/check.py
]]

local R = {}

---------------------------------------------------------------------------------------------------- Trias
R.Coelophysis = {
	normal = { move = { "snap", "snap" }, hits = 2, tempo = 1.3, tilt = 0.18, reach = 0.6, follow = "hop", fx = { "bite" } },
	bubble = { move = { "pounce", "rake", "rake" }, hits = 3, jump = 0.5, source = "claw", color = "rose", color2 = "white", fx = { "warp", "slash:3", "sparks:2" } },
}
R.Herrerasaurus = {
	normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 0.8, tilt = 0.15, windup = 1.2, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = "bite", hits = 2, roar = true, source = "mouth", color = "crimson", color2 = "ember", fx = { "roarWave", "slash:2", "star", "smoke" } },
}
R.Plateosaurus = {
	normal = { move = { "rearSwipe", "rake" }, hits = 2, rear = 0.5, tempo = 0.85, follow = "stomp", fx = { "claw", "thud" } },
	bubble = { move = "rearSwipe", rear = 0.7, source = "claw", color = "sand", color2 = "gold", fx = { "rail", "tracer", "spikeBurst", "dust" } },
}
R.Eoraptor = {
	normal = { move = "snap", tempo = 1.4, follow = "hop", fx = { "bite" } },
	bubble = { move = "pounce", source = "mouth", color = "sun", fx = { "warp", "star" } },
}
R.Liliensternus = {
	normal = { move = { "pounce", "bite" }, hits = 2, jump = 0.5, reach = 0.7, tempo = 1.1, follow = "recoil", fx = { "claw", "bite" } },
	bubble = { move = { "hop", "pounce" }, hits = 2, jump = 1, source = "claw", color = "amber", color2 = "white", fx = { "warp", "blades:2", "slash:2", "ring" } },
}
R.Mussaurus = {
	normal = { move = "headbutt", tempo = 1.1, follow = "settle", fx = { "push" } },
	bubble = { move = "headbutt", source = "head", color = "leaf", fx = { "star", "leaves" } },
}
R.Staurikosaurus = {
	normal = { move = "snap", tempo = 1.6, tilt = 0.12, follow = "shake", fx = { "claw" } },
	bubble = { move = "lunge", source = "mouth", color = "white", fx = { "sparks:3" } },
}
R.Melanorosaurus = {
	normal = { move = "stomp", tempo = 0.9, follow = "settle", fx = { "thud" } },
	bubble = { move = "stomp", rear = 0.4, source = "foot", color = "earth", fx = { "dust" } },
}
R.Dilophosaurus = {
	normal = { move = { "snap", "rake", "bite" }, hits = 3, jump = 0.4, roarMid = true, tilt = 0.25, follow = "shake", fx = { "bite", "spark" } },
	bubble = { move = "strike", roar = true, source = "mouth", color = "poison", color2 = "venom", fx = { "roarWave", "beam:water", "splash", "flames" } },
}
R.Scelidosaurus = {
	normal = { move = { "tailSwing", "stomp" }, hits = 2, tempo = 0.95, follow = "settle", fx = { "thud" } },
	bubble = { move = "tailSwing", source = "tail", color = "moss", color2 = "leaf", fx = { "leaves", "spikes", "thud" } },
}
R.Postosuchus = {
	normal = { move = { "clamp", "shakeBite", "bite" }, hits = 3, reach = 1, rear = 0.3, roarMid = true, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = "clamp", hits = 2, roar = true, source = "mouth", color = "crimson", color2 = "shadow", fx = { "suck", "beam:void", "frame", "explosion", "smoke" } },
}
R.Nothosaurus = {
	normal = { move = { "lunge", "snap" }, hits = 2, reach = 0.8, twist = 0.15, follow = "tailFlick", fx = { "bite", "bubbles" } },
	bubble = { move = "clamp", source = "mouth", color = "water", color2 = "foam", fx = { "orb", "wave", "splash", "mist" } },
}
R.Shonisaurus = {
	normal = { move = { "breachBite", "flipperSlap", "flipperSlap", "bite" }, hits = 4, jump = 0.6, roarMid = true, follow = "roar", fx = { "splash", "bubbles" } },
	bubble = { move = "breachBite", hits = 2, roar = true, jump = 0.8, source = "mouth", color = "deep", color2 = "cyan", fx = { "aura", "wave", "geyser", "bigRing", "mist" } },
}
R.Eudimorphodon = {
	normal = { move = { "peck", "peck" }, hits = 2, tempo = 1.3, follow = "settle", fx = { "bite", "feathers" } },
	bubble = { move = "dive", hits = 2, source = "mouth", color = "cyan", color2 = "white", fx = { "warp", "sparks:2", "splash" } },
}
R.Desmatosuchus = {
	normal = { move = { "ram", "headSwing" }, hits = 2, reach = 0.9, follow = "recoil", fx = { "thud", "spark" } },
	bubble = { move = "ram", reach = 1.4, source = "body", color = "steel", color2 = "rock", fx = { "warp", "spikes", "dust" } },
}
R.Tanystropheus = {
	normal = { move = { "strike", "strike", "snap" }, rear = 0.4, hits = 3, tempo = 1.1, tilt = 0.3, roarMid = true, follow = "shake", fx = { "bite" } },
	bubble = { move = "strike", hits = 3, source = "mouth", color = "teal", color2 = "water", fx = { "rail", "beam:rail", "splash", "slash:3", "mist" } },
}
R.Dimetrodon = {
	normal = { move = { "bite", "clamp", "bite" }, hits = 3, rear = 0.4, roarMid = true, follow = "roar", fx = { "bite", "spark" } },
	bubble = { move = "bite", roar = true, source = "back", color = "fire", color2 = "lava", fx = { "embers", "comet", "explosion", "flames", "glow" } },
}
R.Dimorphodon = {
	normal = { move = { "peck", "wingBuffet" }, hits = 2, tempo = 1.2, follow = "settle", fx = { "feathers" } },
	bubble = { move = "wingGust", roar = true, source = "mouth", color = "arcane", color2 = "white", fx = { "roarWave", "star" } },
}
R.Ichthyosaurus = {
	normal = { move = { "lunge", "flipperSlap" }, hits = 2, jump = 0.3, follow = "tailFlick", fx = { "bubbles" } },
	bubble = { move = "breachBite", jump = 1, source = "mouth", color = "water", color2 = "white", fx = { "warp", "bolt", "splash" } },
}

---------------------------------------------------------------------------------------------------- Jura
R.Brachiosaurus = {
	normal = { move = { "stomp", "neckSlam", "stomp", "neckSlam" }, hits = 4, rear = 1, roarMid = true, tempo = 0.8, follow = "roar", fx = { "dust", "ring" } },
	bubble = { move = "bodySlam", hits = 2, rear = 1, roar = true, source = "foot", color = "earth", color2 = "gold", fx = { "aura", "quake", "spikeBurst", "dust", "glow" } },
}
R.Stegosaurus = {
	normal = { move = { "tailWhip", "tailWhip", "tailSwing" }, hits = 3, spin = 1, roarMid = true, follow = "tailFlick", fx = { "slash:1", "spark" } },
	bubble = { move = "tailWhip", spin = 1, hits = 2, source = "tail", color = "ruby", color2 = "ember", fx = { "embers", "blades:4", "slash:3", "spikeBurst", "flames" } },
}
R.Allosaurus = {
	normal = { move = { "bite", "bite", "shakeBite" }, hits = 3, reach = 1, jump = 0.3, roarMid = true, follow = "shake", fx = { "bite", "slash:1" } },
	bubble = { move = "bite", roar = true, hits = 2, source = "mouth", color = "crimson", color2 = "steel", fx = { "roarWave", "rail", "beam:laser", "slash:2", "explosion" } },
}
R.Diplodocus = {
	normal = { move = { "tailWhip", "tailWhip", "tailWhip" }, hits = 3, rear = 0.4, roarMid = true, follow = "tailFlick", fx = { "slash:1", "ring" } },
	bubble = { move = "tailWhip", hits = 3, rear = 0.5, source = "tail", color = "wind", color2 = "white", fx = { "suck", "blades:5", "sparks:4", "mist" } },
}
R.Apatosaurus = {
	normal = { move = { "neckSlam", "headSwing" }, hits = 2, tempo = 0.9, follow = "stomp", fx = { "thud", "ring" } },
	bubble = { move = "neckSlam", rear = 0.4, source = "head", color = "moss", color2 = "sand", fx = { "warp", "quake", "dust", "smoke" } },
}
R.Brontosaurus = {
	normal = { move = { "stomp", "stomp" }, hits = 2, rear = 0.6, tempo = 0.85, follow = "roar", fx = { "dust" } },
	bubble = { move = "bodySlam", rear = 0.8, source = "foot", color = "storm", color2 = "volt", fx = { "storm", "quake", "shock", "dust" } },
}
R.Ceratosaurus = {
	normal = { move = { "gore", "bite" }, hits = 2, reach = 1, tempo = 1.05, follow = "shake", fx = { "spark", "bite" } },
	bubble = { move = "gore", roar = true, source = "horn", color = "ember", color2 = "crimson", fx = { "rail", "bolt", "sparks:3", "explosion" } },
}
R.Compsognathus = {
	normal = { move = { "snap", "snap" }, hits = 2, tempo = 1.6, jump = 0.3, follow = "hop", fx = { "bite" } },
	bubble = { move = "hop", hits = 3, source = "mouth", color = "leaf", color2 = "white", fx = { "missiles:6", "sparks:3" } },
}
R.Archaeopteryx = {
	normal = { move = { "wingBuffet", "peck" }, hits = 2, jump = 0.4, follow = "hop", fx = { "feathers" } },
	bubble = { move = "wingGust", jump = 0.6, source = "wing", color = "wind", color2 = "white", fx = { "warp", "blades:3", "feathers" } },
}
R.Megalosaurus = {
	normal = { move = { "bite", "bite" }, hits = 2, reach = 0.9, tempo = 0.95, follow = "settle", fx = { "bite" } },
	bubble = { move = "bite", roar = true, source = "mouth", color = "amber", color2 = "earth", fx = { "roarWave", "crack", "explosion" } },
}
R.Torvosaurus = {
	normal = { move = { "rake", "bite", "shakeBite" }, hits = 3, reach = 0.8, tilt = 0.2, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = "clamp", roar = true, hits = 2, source = "mouth", color = "lava", color2 = "fire", fx = { "embers", "breath:fire", "explosion", "smoke" } },
}
R.Kentrosaurus = {
	normal = { move = { "tailSwing", "tailWhip" }, hits = 2, tempo = 1.1, follow = "tailFlick", fx = { "spark" } },
	bubble = { move = "tailWhip", spin = 1, source = "tail", color = "ruby", color2 = "bone", fx = { "blades:3", "slash:2" } },
}
R.Camarasaurus = {
	normal = { move = "neckSlam", tempo = 0.85, follow = "settle", fx = { "drop" } },
	bubble = { move = "stomp", source = "mouth", color = "jungle", fx = { "leaves", "ring" } },
}
R.Mamenchisaurus = {
	normal = { move = { "neckSlam", "strike" }, hits = 2, tempo = 0.9, tilt = 0.25, follow = "settle", fx = { "thud", "ring" } },
	bubble = { move = "neckSlam", hits = 2, source = "head", color = "frost", color2 = "teal", fx = { "orb", "bolt", "nova" } },
}
R.Monolophosaurus = {
	normal = { move = { "headbutt", "snap" }, hits = 2, reach = 0.7, follow = "settle", fx = { "thud" } },
	bubble = { move = "ram", reach = 1.2, source = "head", color = "sun", color2 = "amber", fx = { "warp", "star", "dust" } },
}
R.Guanlong = {
	normal = { move = "bite", tempo = 1.25, tilt = 0.2, follow = "settle", fx = { "sweep:down" } },
	bubble = { move = "snap", source = "head", color = "gold", fx = { "sparks:2", "star" } },
}
R.Gigantspinosaurus = {
	normal = { move = "ram", tempo = 1.0, follow = "settle", fx = { "jab:2" } },
	bubble = { move = "ram", source = "back", color = "steel", fx = { "spikeBurst" } },
}
R.Supersaurus = {
	normal = { move = { "tailWhip", "tailSwing" }, hits = 2, rear = 0.3, tempo = 0.85, follow = "tailFlick", fx = { "thud", "ring" } },
	bubble = { move = "tailWhip", hits = 2, source = "tail", color = "sand", color2 = "earth", fx = { "quake", "crack", "dust", "smoke" } },
}
R.Barosaurus = {
	normal = { move = { "stomp", "neckSlam" }, hits = 2, tempo = 0.85, follow = "settle", fx = { "leaves" } },
	bubble = { move = "neckSlam", source = "mouth", color = "jungle", color2 = "leaf", fx = { "orb", "leaves", "ring" } },
}
R.Yangchuanosaurus = {
	normal = { move = { "bite", "tailSwing" }, hits = 2, follow = "tailFlick", fx = { "bite", "thud" } },
	bubble = { move = "tailWhip", spin = 1, source = "tail", color = "earth", color2 = "sun", fx = { "warp", "quake", "shock" } },
}
R.Sinraptor = {
	normal = { move = { "bite", "rake" }, hits = 2, tilt = 0.2, reach = 0.6, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = "pounce", jump = 0.5, source = "mouth", color = "crimson", fx = { "sigil", "missiles:3", "slash:2" } },
}
R.Huayangosaurus = {
	normal = { move = "tailSwing", tempo = 1.1, follow = "tailFlick", fx = { "sweep:r" } },
	bubble = { move = "tailSwing", source = "tail", color = "bone", fx = { "slash:2" } },
}
R.Rhamphorhynchus = {
	normal = { move = { "dive", "peck" }, hits = 2, tempo = 1.2, follow = "settle", fx = { "bite" } },
	bubble = { move = "dive", source = "tail", color = "cyan", color2 = "wind", fx = { "tracer", "sparks:3" } },
}
R.Pterodactylus = {
	normal = { move = { "peck", "peck" }, hits = 2, tempo = 1.45, tilt = 0.15, follow = "hop", fx = { "feathers" } },
	bubble = { move = "dive", hits = 2, source = "mouth", color = "sun", color2 = "white", fx = { "missiles:3", "star" } },
}
R.Plesiosaurus = {
	normal = { move = { "flipperSlap", "strike" }, hits = 2, twist = 0.2, follow = "tailFlick", fx = { "bubbles" } },
	bubble = { move = "flipperSlap", spin = 1, source = "body", color = "water", color2 = "frost", fx = { "frost", "wave", "nova" } },
}
R.Liopleurodon = {
	normal = { move = { "breachBite", "shakeBite", "clamp" }, hits = 3, jump = 0.4, roarMid = true, follow = "shake", fx = { "bite", "bubbles" } },
	bubble = { move = "breachBite", roar = true, hits = 2, jump = 0.7, source = "mouth", color = "deep", color2 = "void", fx = { "suck", "beam:void", "geyser", "explosion", "mist" } },
}

---------------------------------------------------------------------------------------------------- Kreide
R.Aureon = {
	normal = { move = { "gore", "wingBuffet", "trample" }, hits = 3, reach = 1.1, rear = 0.25, follow = "proud", color = "gold", color2 = "cyan", fx = { "spark" } },
	-- The volley and impact are directed by AureonFx on the actual attack markers.
	bubble = { move = "solarDive", rear = .38, jump = .2, reach = .7, source = "horn", color = "gold", color2 = "cyan", fx = {} },
	super = { move = "solarDive", rear = .61, jump = .44, reach = .96, source = "horn", color = "sun", color2 = "cyan", fx = {} },
}
R.Malgrath = {
	normal = { move = { "bite", "rake", "shakeBite" }, hits = 3, tempo = 1.28, jump = 0.3, reach = 1.2, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = { "pounce", "clamp", "shakeBite" }, hits = 3, roar = true, jump = 0.7, source = "mouth", color = "crimson", color2 = "lava", fx = { "warp", "slash:3", "breath:fire", "explosion", "crack", "flames" } },
	super = { move = "shakeBite", roar = true, rear = 0.55, jump = 0.86, reach = 1.5, source = "mouth", color = "lava", color2 = "crimson", scale = 1.3, fx = { "suck", "roarWave", "beam:void", "slash:4", "frame", "explosion", "spikeBurst", "crack", "flames" } },
}
-- 18.12.2026 Limited-Dinos (Shop-Paket): Bewegung aus Shared.Modules.SpecialFx.RECIPES; die Effekte spielt SpecialFx
-- (BattleUIController.AttackFx), darum fx = {} beim Spezialangriff.
R.Mechatyrann = {
	normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 0.5, follow = "shake", fx = { "bite", "spark" } },
	bubble = { move = "strike", hits = 1, roar = true, windup = 1.2, source = "mouth", color = "storm", color2 = "white", fx = {} },
}
R.Phantomraptor = {
	normal = { move = { "pounce", "rake", "rake" }, hits = 3, jump = 1, reach = 1, tempo = 1.2, follow = "hop", fx = { "claw" } },
	bubble = { move = { "pounce", "rake" }, hits = 2, jump = 1, reach = 1, gap = 0.25, source = "claw", color = "venom", color2 = "white", fx = {} },
}
R.Myzelosaurus = {
	normal = { move = { "stomp", "neckSlam" }, hits = 2, rear = 0.6, tempo = 0.9, follow = "stomp", fx = { "dust", "ring" } },
	bubble = { move = "bodySlam", hits = 1, rear = 1, roar = true, source = "foot", color = "earth", color2 = "gold", fx = {} },
}
R.Bluetenhorn = {
	normal = { move = { "gore", "gore" }, hits = 2, reach = 0.8, follow = "stomp", fx = { "leaves", "spark" } },
	bubble = { move = "gore", hits = 1, rear = 0.4, roar = true, source = "horn", color = "rose", color2 = "white", fx = {} },
}
R.Runenpanzer = {
	normal = { move = { "tailWhip", "tailSwing" }, hits = 2, spin = 1, power = 1.4, follow = "tailFlick", fx = { "thud", "spark" } },
	bubble = { move = "tailWhip", hits = 1, spin = 1, power = 1.4, source = "tail", color = "frost", color2 = "white", fx = {} },
}
-- 20.12.2026 Kronarok (Bestenlisten-Belohnung): Kronenschlag = Krallen-Krallen-Biss. Effekte aus den Bausteinen (Stufe 5),
-- Super mit Sog, Rahmen und Stachel-Ausbruch.
R.Kronarok = {
	normal = { move = { "rake", "bite", "shakeBite" }, hits = 3, reach = 1.1, jump = 0.3, roarMid = true, follow = "roar", fx = { "claw", "bite" } },
	bubble = { move = { "pounce", "rake", "shakeBite" }, hits = 3, roar = true, jump = 0.6, reach = 1.1, source = "mouth", color = "gold", color2 = "void", fx = { "aura", "roarWave", "slash:3", "beam:energy", "explosion", "bigRing", "sparks:2" } },
	super = { move = "shakeBite", roar = true, rear = 0.55, jump = 0.8, reach = 1.4, source = "mouth", color = "gold", color2 = "arcane", scale = 1.3, fx = { "aura", "suck", "roarWave", "beam:energy", "slash:4", "frame", "explosion", "spikeBurst", "bigRing", "crack" } },
}
-- 21.12.2026 Weihnachts-Dinos (Config/Christmas.egg): Lebkuchen-Rudel, Riesen-Schneeball, Lawine, Eiszapfen, Geschenke
R.XmasRaptor = {
	normal = { move = { "pounce", "snap", "rake" }, hits = 3, jump = 0.5, tempo = 1.25, follow = "hop", fx = { "claw", "spark" } },
	bubble = { move = { "pounce", "rake", "snap" }, hits = 3, jump = 0.9, source = "front", color = "amber", color2 = "rose", fx = { "warp", "slash:3", "sparks:3", "star" } },
}
R.XmasAnky = {
	normal = { move = { "tailSwing", "headbutt" }, hits = 2, power = 1.2, follow = "tailFlick", fx = { "thud", "ring" } },
	bubble = { move = "tailWhip", spin = 1, power = 1.2, source = "tail", color = "frost", color2 = "ice", fx = { "orb", "frost", "nova", "mist" } },
}
R.XmasLongneck = {
	normal = { move = { "neckSlam", "stomp", "neckSlam" }, hits = 3, rear = 0.6, tempo = 0.9, follow = "settle", fx = { "thud", "dust" } },
	bubble = { move = "bodySlam", rear = 0.9, roar = true, source = "foot", color = "frost", color2 = "storm", fx = { "wave", "quake", "bigRing", "mist" } },
}
R.XmasTrike = {
	normal = { move = { "gore", "trample", "gore" }, hits = 3, reach = 0.9, roarMid = true, follow = "stomp", fx = { "spark", "chip" } },
	bubble = { move = { "stomp", "gore" }, hits = 2, rear = 0.5, roar = true, source = "horn", color = "ice", color2 = "cyan", fx = { "aura", "frost", "missiles:4", "spikeBurst", "nova", "mist" } },
}
R.SantaRex = {
	normal = { move = { "bite", "bite", "shakeBite" }, hits = 3, reach = 1.2, jump = 0.3, roarMid = true, follow = "roar", fx = { "bite", "star" } },
	bubble = { move = { "stomp", "bite", "shakeBite" }, hits = 3, roar = true, rear = 0.4, jump = 0.4, reach = 1.1, source = "back", color = "ruby", color2 = "gold", fx = { "aura", "roarWave", "missiles:5", "explosion", "bigRing", "sparks:3" } },
	super = { move = "shakeBite", roar = true, rear = 0.55, jump = 0.8, reach = 1.3, source = "back", color = "ruby", color2 = "gold", scale = 1.25, fx = { "aura", "suck", "roarWave", "missiles:6", "frame", "explosion", "spikeBurst", "bigRing", "star" } },
}
R.TyrannosaurusRex = {
	normal = { move = { "bite", "bite", "shakeBite", "bite" }, hits = 4, reach = 1.2, jump = 0.3, roar = true, roarMid = true, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = "bite", hits = 2, roar = true, rear = 0.3, source = "mouth", color = "gold", color2 = "fire", fx = { "aura", "roarWave", "beam:energy", "frame", "explosion", "bigRing", "flames" } },
}
R.Triceratops = {
	normal = { move = { "gore", "gore", "trample" }, hits = 3, reach = 0.9, follow = "stomp", fx = { "spark", "thud" } },
	bubble = { move = "gore", rear = 0.4, source = "horn", color = "amber", color2 = "earth", fx = { "warp", "missiles:3", "spikeBurst", "dust" } },
}
R.Velociraptor = {
	normal = { move = { "pounce", "rake", "rake" }, hits = 3, jump = 0.6, tempo = 1.3, follow = "hop", fx = { "claw" } },
	bubble = { move = { "pounce", "rake" }, hits = 2, jump = 1, source = "foot", color = "ruby", color2 = "white", fx = { "warp", "slash:4", "sparks:2", "smoke" } },
}
R.Spinosaurus = {
	normal = { move = { "clamp", "shakeBite", "rake" }, hits = 3, reach = 1, roarMid = true, rear = 0.3, follow = "roar", fx = { "bite", "splash" } },
	bubble = { move = "clamp", hits = 3, roar = true, source = "mouth", color = "water", color2 = "teal", fx = { "aura", "wave", "geyser", "slash:3", "mist" } },
}
R.Ankylosaurus = {
	normal = { move = { "tailSwing", "tailSwing" }, hits = 2, power = 1.3, follow = "tailFlick", fx = { "thud", "spark" } },
	bubble = { move = "tailWhip", spin = 1, source = "tail", color = "lava", color2 = "earth", fx = { "embers", "crack", "dust", "glow" } },
}
R.Parasaurolophus = {
	normal = { move = { "headSwing", "stomp" }, hits = 2, follow = "roar", fx = { "thud" } },
	bubble = { move = "stomp", roar = true, source = "head", color = "arcane", color2 = "sun", fx = { "roarWave", "ring" } },
}
R.Pachycephalosaurus = {
	normal = { move = { "ram", "headbutt" }, hits = 2, reach = 1, follow = "recoil", fx = { "thud", "star" } },
	bubble = { move = "headbutt", reach = 1.3, source = "head", color = "sun", color2 = "white", fx = { "warp", "star", "shock" } },
}
R.Giganotosaurus = {
	normal = { move = { "ram", "bite", "shakeBite" }, hits = 3, reach = 1.3, roarMid = true, jump = 0.2, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = "bite", hits = 2, roar = true, reach = 1.2, source = "mouth", color = "crimson", color2 = "ember", fx = { "aura", "roarWave", "warp", "frame", "burst", "dust" } },
}
R.Carnotaurus = {
	normal = { move = { "ram", "gore" }, hits = 2, reach = 1.2, tempo = 1.15, follow = "settle", fx = { "thud", "spark" } },
	bubble = { move = "ram", reach = 1.6, source = "head", color = "crimson", color2 = "sand", fx = { "warp", "quake", "star" } },
}
R.Iguanodon = {
	normal = { move = "armSwipe", tempo = 1.0, follow = "settle", fx = { "jab" } },
	bubble = { move = "armSwipe", source = "claw", color = "leaf", fx = { "tracer", "spark" } },
}
R.Deinonychus = {
	normal = { move = { "pounce", "kick" }, hits = 2, jump = 0.4, tempo = 1.25, follow = "hop", fx = { "claw" } },
	bubble = { move = "kick", jump = 0.7, source = "foot", color = "rose", color2 = "white", fx = { "warp", "slash:3" } },
}
R.Utahraptor = {
	normal = { move = { "pounce", "rake", "bite" }, hits = 3, jump = 0.5, reach = 0.8, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = { "rake", "rake" }, hits = 2, rear = 0.4, source = "claw", color = "crimson", color2 = "ember", fx = { "sigil", "blades:2", "slash:3", "flames" } },
}
R.Therizinosaurus = {
	normal = { move = { "rake", "rake", "rearSwipe" }, hits = 3, rear = 0.5, tempo = 0.95, follow = "proud", fx = { "claw" } },
	bubble = { move = "rearSwipe", rear = 0.8, hits = 2, source = "claw", color = "leaf", color2 = "white", fx = { "orb", "blades:4", "slash:4" } },
}
R.Argentinosaurus = {
	normal = { move = { "stomp", "bodySlam" }, hits = 2, rear = 0.8, tempo = 0.75, follow = "stomp", fx = { "dust", "ring" } },
	bubble = { move = "bodySlam", rear = 1, source = "foot", color = "earth", color2 = "rock", fx = { "quake", "spikes", "dust", "smoke" } },
}
R.Gallimimus = {
	normal = { move = "hop", tempo = 1.3, tilt = 0.3, follow = "settle", fx = { "steps:2" } },
	bubble = { move = "hop", source = "foot", color = "wind", fx = { "warp", "thud" } },
}
R.Oviraptor = {
	normal = { move = "peck", tempo = 1.3, tilt = 0.2, follow = "settle", fx = { "peck" } },
	bubble = { move = "peck", source = "mouth", color = "arcane", fx = { "suck", "spark" } },
}
R.Baryonyx = {
	normal = { move = { "rake", "clamp" }, hits = 2, reach = 0.7, follow = "shake", fx = { "claw", "splash" } },
	bubble = { move = "rake", hits = 2, source = "claw", color = "teal", color2 = "water", fx = { "orb", "slash:2", "splash" } },
}
R.Suchomimus = {
	normal = { move = { "clamp", "snap" }, hits = 2, tempo = 1.1, follow = "settle", fx = { "bite", "bubbles" } },
	bubble = { move = "clamp", hits = 2, source = "mouth", color = "water", color2 = "white", fx = { "sparks:2", "splash" } },
}
R.Albertosaurus = {
	normal = { move = { "bite", "snap" }, hits = 2, tempo = 1.15, reach = 0.5, follow = "roar", fx = { "bite" } },
	bubble = { move = "bite", roar = true, source = "mouth", color = "amber", color2 = "sun", fx = { "roarWave", "sparks:2", "thud" } },
}
R.Tarbosaurus = {
	normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 1, tilt = 0.18, follow = "recoil", fx = { "bite", "dust" } },
	bubble = { move = "bite", roar = true, source = "mouth", color = "sand", color2 = "ember", fx = { "roarWave", "crack", "dust", "smoke" } },
}
R.Acrocanthosaurus = {
	normal = { move = { "bite", "clamp" }, hits = 2, reach = 0.8, follow = "shake", fx = { "bite" } },
	bubble = { move = "clamp", roar = true, source = "mouth", color = "ice", color2 = "frost", fx = { "frost", "chain", "nova" } },
}
R.Carcharodontosaurus = {
	normal = { move = { "clamp", "bite", "shakeBite" }, hits = 3, rear = 0.4, twist = 0.2, roarMid = true, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = "bite", hits = 3, roar = true, source = "mouth", color = "ruby", color2 = "white", fx = { "suck", "missiles:5", "slash:3", "explosion", "smoke" } },
}
R.Maiasaura = {
	normal = { move = "headSwing", tempo = 0.95, follow = "settle", fx = { "sweep:l" } },
	bubble = { move = "stomp", source = "body", color = "leaf", fx = { "ring", "thud" } },
}
R.Corythosaurus = {
	normal = { move = { "headSwing", "stomp" }, hits = 2, tilt = 0.2, follow = "proud", fx = { "thud" } },
	bubble = { move = "stomp", roar = true, source = "head", color = "sun", color2 = "gold", fx = { "roarWave", "ring", "star" } },
}
R.Styracosaurus = {
	normal = { move = { "gore", "trample" }, hits = 2, reach = 0.9, follow = "stomp", fx = { "spark" } },
	bubble = { move = "ram", reach = 1.3, source = "horn", color = "ember", color2 = "sand", fx = { "warp", "spikeBurst" } },
}
R.Protoceratops = {
	normal = { move = "snap", tempo = 1.15, follow = "recoil", fx = { "leaves" } },
	bubble = { move = "bite", source = "mouth", color = "sand", fx = { "bite", "dust" } },
}
R.Psittacosaurus = {
	normal = { move = "peck", tempo = 1.35, follow = "hop", fx = { "peck:2" } },
	bubble = { move = "peck", source = "mouth", color = "leaf", fx = { "sparks:3" } },
}
R.Euoplocephalus = {
	normal = { move = "tailSwing", tempo = 0.9, follow = "settle", fx = { "chip" } },
	bubble = { move = "tailSwing", source = "tail", color = "rock", fx = { "dust" } },
}
R.Microraptor = {
	normal = { move = { "dive", "rake" }, hits = 2, jump = 0.5, follow = "hop", fx = { "claw", "feathers" } },
	bubble = { move = "dive", jump = 0.8, source = "claw", color = "void", color2 = "cyan", fx = { "warp", "slash:2" } },
}
R.Dreadnoughtus = {
	normal = { move = { "stomp", "stomp" }, hits = 2, rear = 0.5, tempo = 0.7, follow = "settle", fx = { "dust" } },
	bubble = { move = "bodySlam", rear = 0.6, source = "foot", color = "gold", color2 = "earth", fx = { "quake", "dust" } },
}
R.Saltasaurus = {
	normal = { move = "trample", tempo = 1.1, follow = "settle", fx = { "steps:3" } },
	bubble = { move = "trample", source = "foot", color = "sand", fx = { "spikeBurst" } },
}
R.Majungasaurus = {
	normal = { move = { "bite", "headbutt" }, hits = 2, reach = 0.6, follow = "settle", fx = { "bite" } },
	bubble = { move = "bite", source = "mouth", color = "teal", color2 = "sand", fx = { "tracer", "star" } },
}
R.Ouranosaurus = {
	normal = { move = { "tailSwing", "ram" }, hits = 2, follow = "settle", fx = { "thud" } },
	bubble = { move = "ram", reach = 1.2, source = "back", color = "sun", color2 = "fire", fx = { "embers", "star" } },
}
R.Amargasaurus = {
	normal = { move = { "neckSlam", "headSwing" }, hits = 2, follow = "settle", fx = { "spark" } },
	bubble = { move = "neckSlam", source = "back", color = "bone", color2 = "rock", fx = { "spikes", "spark" } },
}
R.Stygimoloch = {
	normal = { move = { "headbutt", "headSwing" }, hits = 2, reach = 0.8, tilt = 0.2, follow = "recoil", fx = { "spark", "thud" } },
	bubble = { move = "ram", reach = 1.4, source = "head", color = "void", color2 = "rose", fx = { "rail", "bolt", "spikeBurst" } },
}
R.Deinocheirus = {
	normal = { move = { "rake", "rake" }, hits = 2, rear = 0.3, follow = "settle", fx = { "claw" } },
	bubble = { move = "rearSwipe", rear = 0.6, source = "claw", color = "earth", color2 = "leaf", fx = { "orb", "slash:3", "dust" } },
}
R.Nodosaurus = {
	normal = { move = "ram", tempo = 0.8, follow = "recoil", fx = { "spark" } },
	bubble = { move = "bodySlam", source = "body", color = "moss", fx = { "ring", "dust" } },
}
R.Torosaurus = {
	normal = { move = { "gore", "headSwing" }, hits = 2, reach = 0.8, follow = "stomp", fx = { "thud" } },
	bubble = { move = "ram", reach = 1.3, source = "horn", color = "sun", color2 = "volt", fx = { "warp", "shock" } },
}
R.Daspletosaurus = {
	normal = { move = { "bite", "bite", "clamp" }, hits = 3, reach = 0.9, roar = true, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = "bite", roar = true, hits = 2, source = "mouth", color = "shadow", color2 = "crimson", fx = { "suck", "bolt", "explosion", "smoke" } },
}
R.Gorgosaurus = {
	normal = { move = { "snap", "bite" }, hits = 2, reach = 1, tempo = 1.2, follow = "settle", fx = { "bite" } },
	bubble = { move = "pounce", jump = 0.5, hits = 2, source = "mouth", color = "ember", color2 = "rose", fx = { "warp", "missiles:4", "sparks:2" } },
}
R.Mapusaurus = {
	normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 0.7, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = "shakeBite", source = "mouth", color = "crimson", color2 = "ruby", fx = { "sigil", "slash:3", "smoke" } },
}
R.Kosmoceratops = {
	normal = { move = "gore", tempo = 1.2, follow = "settle", fx = { "jab:3" } },
	bubble = { move = "headSwing", source = "horn", color = "rose", fx = { "sparks:3", "star" } },
}
R.Pteranodon = {
	normal = { move = { "dive", "peck" }, hits = 2, jump = 0.5, tempo = 1.1, follow = "proud", fx = { "feathers", "bite" } },
	bubble = { move = "dive", jump = 1, source = "mouth", color = "wind", color2 = "storm", fx = { "warp", "bolt", "ring" } },
}
R.Quetzalcoatlus = {
	normal = { move = { "strike", "peck", "strike" }, hits = 3, tempo = 0.95, tilt = 0.15, follow = "proud", fx = { "bite" } },
	bubble = { move = "strike", rear = 0.4, source = "mouth", color = "steel", color2 = "sun", fx = { "rail", "beam:laser", "sparks:3", "glow" } },
}
R.Tapejara = {
	normal = { move = { "peck", "wingBuffet" }, hits = 2, tilt = 0.2, follow = "proud", fx = { "feathers" } },
	bubble = { move = "wingGust", source = "head", color = "rose", color2 = "sun", fx = { "orb", "star" } },
}
R.Mosasaurus = {
	normal = { move = { "breachBite", "shakeBite", "bite" }, hits = 3, jump = 0.5, roarMid = true, follow = "tailFlick", fx = { "bite", "splash" } },
	bubble = { move = "breachBite", hits = 2, roar = true, jump = 0.9, source = "mouth", color = "deep", color2 = "water", fx = { "suck", "beam:water", "geyser", "explosion", "mist" } },
}
R.Kronosaurus = {
	normal = { move = { "lunge", "shakeBite" }, hits = 2, jump = 0.3, follow = "shake", fx = { "bite", "bubbles" } },
	bubble = { move = "breachBite", jump = 1, source = "mouth", color = "water", color2 = "foam", fx = { "warp", "geyser", "bite" } },
}
R.Sarcosuchus = {
	normal = { move = { "clamp", "lunge" }, hits = 2, twist = 0.4, follow = "settle", fx = { "bite" } },
	bubble = { move = "clamp", spin = 1, source = "mouth", color = "moss", color2 = "teal", fx = { "splash", "shock" } },
}
R.Deinosuchus = {
	normal = { move = { "lunge", "clamp", "clamp" }, hits = 3, reach = 1.1, twist = 0.3, follow = "spinBack", fx = { "bite", "splash" } },
	bubble = { move = "clamp", spin = 1, hits = 2, source = "mouth", color = "deep", color2 = "moss", fx = { "suck", "wave", "slash:2", "mist" } },
}
R.Beelzebufo = {
	normal = { move = { "hop", "snap" }, hits = 2, jump = 0.6, follow = "hop", fx = { "bite" } },
	bubble = { move = "hop", jump = 1, source = "mouth", color = "lava", color2 = "toxic", fx = { "warp", "explosion" } },
}

---------------------------------------------------------------------------------------------------- Eiszeit
R.Megalodon = {
	normal = { move = { "lunge", "shakeBite", "clamp", "bite" }, hits = 4, jump = 0.5, twist = 0.3, roarMid = true, follow = "shake", fx = { "bite", "splash" } },
	bubble = { move = "breachBite", hits = 3, roar = true, jump = 1, source = "mouth", color = "deep", color2 = "crimson", fx = { "aura", "suck", "wave", "frame", "geyser", "slash:4", "mist" } },
}
R.Titanoboa = {
	normal = { move = { "coil", "strike", "strike" }, rear = 0.5, hits = 3, roarMid = true, tilt = 0.25, follow = "shake", fx = { "bite" } },
	bubble = { move = "coil", roar = true, hits = 2, source = "mouth", color = "void", color2 = "rose", fx = { "sigil", "spiral", "shock", "smoke" } },
}
R.Mammoth = {
	normal = { move = { "gore", "trample", "trample" }, hits = 3, rear = 0.6, roarMid = true, follow = "roar", fx = { "thud", "dust" } },
	bubble = { move = "bodySlam", rear = 0.9, roar = true, source = "foot", color = "ice", color2 = "frost", fx = { "frost", "quake", "nova", "dust", "mist" } },
}
R.Paraceratherium = {
	normal = { move = { "trample", "trample" }, hits = 2, rear = 0.4, tempo = 0.8, follow = "stomp", fx = { "dust" } },
	bubble = { move = "trample", hits = 2, rear = 0.6, source = "foot", color = "sand", color2 = "frost", fx = { "quake", "crack", "nova" } },
}
R.Sabertooth = {
	normal = { move = { "pounce", "bite", "rake" }, hits = 3, jump = 0.7, roarMid = true, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = "pounce", jump = 1, hits = 2, source = "mouth", color = "ice", color2 = "white", fx = { "frost", "warp", "slash:4", "nova" } },
}
R.Basilosaurus = {
	normal = { move = { "flipperSlap", "breachBite", "tailSlap" }, hits = 3, jump = 0.5, roarMid = true, follow = "tailFlick", fx = { "splash" } },
	bubble = { move = "tailSlap", hits = 3, jump = 0.6, source = "tail", color = "water", color2 = "gold", fx = { "rail", "wave", "splash", "sparkles" } },
}
R.Argentavis = {
	normal = { move = { "wingBuffet", "dive", "peck" }, hits = 3, jump = 0.6, follow = "proud", fx = { "feathers" } },
	bubble = { move = "wingGust", hits = 3, jump = 0.8, source = "wing", color = "wind", color2 = "sand", fx = { "warp", "blades:5", "sparks:2", "feathers" } },
}
R.DireBear = {
	normal = { move = { "rake", "rake", "bodySlam" }, hits = 3, rear = 0.7, follow = "roar", fx = { "claw", "thud" } },
	bubble = { move = "frontSwipe", rear = 1, roar = true, source = "front", color = "ice", color2 = "earth", fx = { "roarWave", "quake", "shock", "dust" } },
}
R.Megatherium = {
	normal = { move = { "armSwipe", "rearSwipe" }, hits = 2, rear = 0.8, tempo = 0.85, follow = "proud", fx = { "claw" } },
	bubble = { move = "rearSwipe", rear = 1, source = "claw", color = "earth", color2 = "ice", fx = { "orb", "blades:3", "slash:3", "smoke" } },
}
R.Gigantopithecus = {
	normal = { move = { "smash", "smash" }, hits = 2, rear = 0.4, follow = "roar", fx = { "dust", "ring" } },
	bubble = { move = "smash", roar = true, rear = 0.6, source = "claw", color = "sun", color2 = "earth", fx = { "embers", "quake", "spikeBurst", "dust" } },
}
R.WoollyRhino = {
	normal = { move = { "trample", "gore" }, hits = 2, reach = 1, follow = "stomp", fx = { "thud", "spark" } },
	bubble = { move = "ram", reach = 1.5, source = "horn", color = "frost", color2 = "rock", fx = { "warp", "nova" } },
}
R.Megaloceros = {
	normal = { move = { "gore", "headSwing" }, hits = 2, tilt = 0.25, follow = "proud", fx = { "spark" } },
	bubble = { move = "gore", rear = 0.4, source = "horn", color = "leaf", color2 = "sun", fx = { "sigil", "blades:2", "star" } },
}
R.Direwolf = {
	normal = { move = { "pounce", "bite", "bite" }, hits = 3, jump = 0.5, tempo = 1.25, follow = "shake", fx = { "bite" } },
	bubble = { move = "pounce", hits = 3, jump = 0.8, source = "mouth", color = "storm", color2 = "ice", fx = { "frost", "missiles:5", "slash:3" } },
}
R.Thylacoleo = {
	normal = { move = { "pounce", "bite" }, hits = 2, jump = 0.5, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = "pounce", jump = 0.9, source = "claw", color = "amber", color2 = "bone", fx = { "warp", "star", "claw" } },
}
R.Andrewsarchus = {
	normal = { move = { "clamp", "shakeBite" }, hits = 2, tilt = 0.2, follow = "shake", fx = { "bite" } },
	bubble = { move = "clamp", roar = true, source = "mouth", color = "shadow", color2 = "arcane", fx = { "suck", "bite", "star" } },
}
R.Doedicurus = {
	normal = { move = { "scoop", "tailSwing" }, hits = 2, tempo = 0.9, follow = "tailFlick", fx = { "thud" } },
	bubble = { move = "tailWhip", spin = 1, source = "tail", color = "rock", color2 = "ice", fx = { "crack", "shock" } },
}
R.Daeodon = {
	normal = { move = { "ram", "bite" }, hits = 2, reach = 0.9, follow = "shake", fx = { "bite" } },
	bubble = { move = "bite", source = "mouth", color = "lava", color2 = "ember", fx = { "embers", "bite", "explosion" } },
}
R.Megalania = {
	normal = { move = { "lunge", "clamp" }, hits = 2, twist = 0.2, follow = "tailFlick", fx = { "bite" } },
	bubble = { move = "clamp", source = "mouth", color = "toxic", color2 = "poison", fx = { "breath:poison", "splash" } },
}
R.Chalicotherium = {
	normal = { move = { "frontSwipe", "rearSwipe" }, hits = 2, rear = 0.5, follow = "settle", fx = { "claw" } },
	bubble = { move = "rearSwipe", rear = 0.8, source = "claw", color = "steel", color2 = "frost", fx = { "blades:2", "slash:2" } },
}
R.Dodo = {
	normal = { move = "peck", tempo = 1.5, tilt = 0.25, follow = "hop", fx = { "feathers" } },
	bubble = { move = "peck", source = "mouth", color = "rose", fx = { "feathers", "star" } },
}
R.Castoroides = {
	normal = { move = "tailSlap", tempo = 1.0, follow = "settle", fx = { "ripple:3" } },
	bubble = { move = "tailSlap", source = "tail", color = "earth", fx = { "splash" } },
}
R.Procoptodon = {
	normal = { move = "kick", tempo = 1.1, follow = "hop", fx = { "sweep:up" } },
	bubble = { move = "kick", jump = 0.5, source = "foot", color = "sand", fx = { "star", "dust" } },
}
R.Kairuku = {
	normal = { move = "peck", tempo = 1.2, follow = "settle", fx = { "bubbles" } },
	bubble = { move = "dive", source = "mouth", color = "water", fx = { "bubbles", "splash" } },
}
R.Cryolophosaurus = {
	normal = { move = { "bite", "headSwing" }, hits = 2, tilt = 0.15, follow = "recoil", fx = { "bite" } },
	bubble = { move = "bite", roar = true, source = "head", color = "ice", color2 = "frost", fx = { "frost", "breath:frost", "nova" } },
}
R.Edmontosaurus = {
	normal = { move = { "tailSwing", "headSwing" }, hits = 2, follow = "settle", fx = { "leaves" } },
	bubble = { move = "stomp", source = "mouth", color = "jungle", color2 = "leaf", fx = { "leaves", "mist" } },
}
R.Pachyrhinosaurus = {
	normal = { move = { "ram", "gore" }, hits = 2, reach = 0.8, follow = "settle", fx = { "thud" } },
	bubble = { move = "ram", reach = 1.2, source = "horn", color = "frost", color2 = "steel", fx = { "warp", "star", "nova" } },
}
R.Troodon = {
	normal = { move = { "snap", "rake" }, hits = 2, tempo = 1.3, tilt = 0.2, follow = "hop", fx = { "claw" } },
	bubble = { move = "pounce", jump = 0.5, source = "head", color = "arcane", color2 = "cyan", fx = { "sigil", "tracer", "star" } },
}
R.Yutyrannus = {
	normal = { move = { "bite", "rake", "bite" }, hits = 3, reach = 0.7, follow = "proud", fx = { "bite", "feathers" } },
	bubble = { move = "bite", roar = true, source = "mouth", color = "ember", color2 = "frost", fx = { "embers", "comet", "feathers", "flames" } },
}
R.Elasmosaurus = {
	normal = { move = { "strike", "strike" }, hits = 2, tilt = 0.3, tempo = 1.1, follow = "tailFlick", fx = { "bite" } },
	bubble = { move = "strike", hits = 3, source = "mouth", color = "teal", color2 = "foam", fx = { "missiles:3", "splash" } },
}

---------------------------------------------------------------------------------------------------- Hybride
-- Bewegung: Mischung beider Eltern (nach Seltenheit des Hybrids). Effekt: eigene, besonders aufwendige Folge
-- (Auftrag 11.12.2026: "Jeder Hybrid soll einen eigenen extrem speziellen VFX kriegen"), Stufe mindestens 4.
R.Rexatops = {
	normal = { move = { "gore", "bite", "gore", "shakeBite" }, jump = 0.3, hits = 4, reach = 1.2, roar = true, roarMid = true, follow = "roar", fx = { "bite", "spark" } },
	bubble = { move = { "ram", "bite" }, hits = 2, reach = 1.4, roar = true, source = "horn", color = "gold", color2 = "amber", fx = { "aura", "roarWave", "missiles:3", "spiral", "frame", "explosion", "spikeBurst", "flames" } },
}
R.Raptorex = {
	normal = { move = { "pounce", "bite", "rake", "shakeBite" }, hits = 4, jump = 0.7, tempo = 1.25, roarMid = true, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = { "pounce", "bite", "rake" }, hits = 3, jump = 1, source = "mouth", color = "ruby", color2 = "gold", fx = { "warp", "suck", "missiles:6", "slash:4", "frame", "burst", "sparkles" } },
}
R.Spinorex = {
	normal = { move = { "clamp", "bite", "shakeBite", "rake" }, hits = 4, reach = 1.2, rear = 0.4, roarMid = true, follow = "roar", fx = { "bite", "splash" } },
	bubble = { move = "clamp", hits = 3, roar = true, rear = 0.5, source = "mouth", color = "water", color2 = "gold", fx = { "aura", "roarWave", "beam:water", "wave", "frame", "geyser", "explosion", "mist" } },
}
R.Ankyrex = {
	normal = { move = { "tailSwing", "bite", "tailWhip", "bite" }, hits = 4, spin = 1, roarMid = true, follow = "roar", fx = { "thud", "bite" } },
	bubble = { move = { "tailWhip", "bite" }, hits = 2, spin = 1, roar = true, source = "tail", color = "lava", color2 = "gold", fx = { "embers", "storm", "crack", "meteor", "frame", "explosion", "shock", "glow" } },
}
R.Raptoryx = {
	normal = { move = { "dive", "rake", "pounce" }, hits = 3, jump = 0.8, tempo = 1.2, follow = "proud", fx = { "claw", "feathers" } },
	bubble = { move = { "dive", "rake" }, hits = 2, jump = 1, source = "claw", color = "wind", color2 = "ruby", fx = { "warp", "sigil", "blades:4", "chain", "slash:4", "feathers", "sparkles" } },
}
R.Carnoraptor = {
	normal = { move = { "ram", "rake", "gore" }, hits = 3, reach = 1.2, tempo = 1.25, follow = "hop", fx = { "thud", "claw" } },
	bubble = { move = { "ram", "pounce" }, hits = 2, reach = 1.6, jump = 0.6, source = "head", color = "crimson", color2 = "ruby", fx = { "warp", "roarWave", "spikes", "quake", "slash:3", "star", "smoke" } },
}
R.Therizorex = {
	normal = { move = { "rake", "bite", "rake", "bite" }, hits = 4, rear = 0.6, roarMid = true, follow = "roar", fx = { "claw", "bite" } },
	bubble = { move = { "rearSwipe", "bite" }, hits = 3, rear = 0.9, roar = true, source = "claw", color = "leaf", color2 = "gold", fx = { "orb", "aura", "blades:6", "slash:5", "frame", "burst", "leaves", "flames" } },
}
R.Dilophoraptor = {
	normal = { move = { "strike", "rake", "snap" }, hits = 3, jump = 0.5, roarMid = true, tilt = 0.25, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = { "strike", "pounce" }, hits = 2, roar = true, jump = 0.7, source = "mouth", color = "venom", color2 = "poison", fx = { "roarWave", "sigil", "breath:poison", "missiles:4", "splash", "slash:2", "flames" } },
}
R.Yutyraptor = {
	normal = { move = { "pounce", "bite", "rake" }, hits = 3, jump = 0.6, tempo = 1.15, follow = "proud", fx = { "claw", "feathers" } },
	bubble = { move = { "pounce", "rake" }, hits = 3, jump = 0.9, source = "claw", color = "frost", color2 = "ember", fx = { "frost", "embers", "blades:4", "spiral", "nova", "slash:3", "feathers" } },
}
R.Troodactyl = {
	normal = { move = { "peck", "snap" }, hits = 2, tempo = 1.4, jump = 0.4, follow = "hop", fx = { "feathers", "bite" } },
	bubble = { move = "dive", hits = 2, jump = 0.8, source = "head", color = "arcane", color2 = "sun", fx = { "sigil", "rail", "tracer", "missiles:4", "star", "sparkles" } },
}
R.Stegorex = {
	normal = { move = { "tailWhip", "bite", "tailWhip", "shakeBite" }, hits = 4, spin = 1, roarMid = true, follow = "tailFlick", fx = { "slash:1", "bite" } },
	bubble = { move = { "tailWhip", "bite" }, hits = 3, spin = 1, roar = true, source = "back", color = "ruby", color2 = "gold", fx = { "embers", "roarWave", "blades:6", "spikes", "frame", "spikeBurst", "explosion", "flames" } },
}
R.Ankyraptor = {
	normal = { move = { "pounce", "tailSwing", "rake" }, hits = 3, jump = 0.5, spin = 1, follow = "hop", fx = { "claw", "thud" } },
	bubble = { move = { "pounce", "tailWhip" }, hits = 2, jump = 0.8, spin = 1, source = "tail", color = "lava", color2 = "ruby", fx = { "warp", "embers", "crack", "slash:3", "shock", "dust", "glow" } },
}
R.Spinokylus = {
	normal = { move = { "clamp", "tailSwing", "tailWhip" }, hits = 3, spin = 1, roarMid = true, follow = "tailFlick", fx = { "bite", "splash" } },
	bubble = { move = { "tailWhip", "clamp" }, hits = 2, spin = 1, roar = true, source = "back", color = "teal", color2 = "lava", fx = { "aura", "embers", "wave", "crack", "geyser", "explosion", "mist" } },
}
R.Triceraptor = {
	normal = { move = { "pounce", "gore", "rake" }, hits = 3, jump = 0.5, reach = 1, follow = "stomp", fx = { "spark", "claw" } },
	bubble = { move = { "gore", "pounce" }, hits = 2, jump = 0.7, source = "horn", color = "amber", color2 = "ruby", fx = { "rail", "warp", "missiles:3", "bolt", "spikeBurst", "slash:2", "dust" } },
}
R.Pachyrex = {
	normal = { move = { "ram", "bite", "headbutt", "shakeBite" }, jump = 0.4, hits = 4, reach = 1.3, roarMid = true, follow = "roar", fx = { "thud", "bite" } },
	bubble = { move = { "headbutt", "bite" }, hits = 2, reach = 1.5, roar = true, source = "head", color = "gold", color2 = "sun", fx = { "warp", "roarWave", "storm", "frame", "star", "shock", "explosion", "glow" } },
}
R.Therizitops = {
	normal = { move = { "rake", "gore", "rearSwipe" }, hits = 3, rear = 0.5, follow = "proud", fx = { "claw", "spark" } },
	bubble = { move = { "rearSwipe", "gore" }, hits = 2, rear = 0.8, source = "claw", color = "leaf", color2 = "amber", fx = { "orb", "sigil", "blades:3", "missiles:3", "slash:4", "spikeBurst", "leaves" } },
}
R.Iguanorex = {
	normal = { move = { "armSwipe", "bite", "frontSwipe", "shakeBite" }, rear = 0.5, hits = 4, reach = 1, roarMid = true, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = { "frontSwipe", "bite" }, hits = 2, roar = true, source = "claw", color = "leaf", color2 = "gold", fx = { "rail", "suck", "beam:laser", "tracer", "frame", "spikeBurst", "sparks:4", "glow" } },
}
R.Pterorex = {
	normal = { move = { "dive", "bite", "dive", "shakeBite" }, hits = 4, jump = 0.8, roarMid = true, follow = "proud", fx = { "bite", "feathers" } },
	bubble = { move = { "dive", "bite" }, hits = 2, jump = 1, roar = true, source = "mouth", color = "storm", color2 = "gold", fx = { "warp", "storm", "chain", "meteor", "frame", "explosion", "bigRing", "feathers" } },
}
R.Quetzarex = {
	normal = { move = { "strike", "bite", "neckSlam", "bite" }, hits = 4, rear = 0.5, roarMid = true, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = { "neckSlam", "bite" }, hits = 2, rear = 0.7, roar = true, source = "mouth", color = "sun", color2 = "steel", fx = { "aura", "storm", "beam:energy", "chain", "frame", "shock", "spikeBurst", "glow" } },
}
R.Mosarex = {
	normal = { move = { "breachBite", "bite", "shakeBite", "clamp" }, hits = 4, jump = 0.6, roarMid = true, follow = "roar", fx = { "bite", "splash" } },
	bubble = { move = { "breachBite", "bite" }, hits = 2, jump = 1, roar = true, source = "mouth", color = "deep", color2 = "gold", fx = { "aura", "suck", "wave", "beam:void", "frame", "geyser", "burst", "mist" } },
}
R.Sarcorex = {
	normal = { move = { "clamp", "bite", "clamp", "shakeBite" }, spin = 1, hits = 4, twist = 0.5, roarMid = true, follow = "spinBack", fx = { "bite", "splash" } },
	bubble = { move = { "clamp", "bite" }, hits = 2, spin = 1, roar = true, source = "mouth", color = "moss", color2 = "gold", fx = { "frost", "suck", "spiral", "wave", "frame", "nova", "shock", "mist" } },
}
R.Deinospinus = {
	normal = { move = { "lunge", "clamp", "rake" }, spin = 1, hits = 3, reach = 1.1, twist = 0.4, roarMid = true, follow = "spinBack", fx = { "bite", "bubbles" } },
	bubble = { move = { "clamp", "rake" }, hits = 2, spin = 1, source = "mouth", color = "deep", color2 = "teal", fx = { "rail", "wave", "spiral", "geyser", "slash:3", "splash", "mist" } },
}
R.Liogiga = {
	normal = { move = { "breachBite", "bite", "shakeBite" }, hits = 3, jump = 0.5, reach = 1.2, roarMid = true, follow = "roar", fx = { "bite", "splash" } },
	bubble = { move = { "breachBite", "clamp" }, hits = 2, jump = 0.9, roar = true, source = "mouth", color = "void", color2 = "crimson", fx = { "aura", "roarWave", "beam:void", "geyser", "burst", "dust", "mist" } },
}
R.Kronospinus = {
	normal = { move = { "breachBite", "clamp", "flipperSlap" }, hits = 3, jump = 0.6, roarMid = true, follow = "shake", fx = { "bite", "bubbles" } },
	bubble = { move = { "breachBite", "flipperSlap" }, hits = 3, jump = 1, roar = true, source = "back", color = "water", color2 = "volt", fx = { "storm", "aura", "wave", "chain", "geyser", "shock", "mist" } },
}
R.Tapejaraptor = {
	normal = { move = { "wingBuffet", "pounce", "rake" }, hits = 3, jump = 0.6, tilt = 0.2, follow = "proud", fx = { "claw", "feathers" } },
	bubble = { move = { "wingGust", "rake" }, hits = 2, jump = 0.8, source = "head", color = "rose", color2 = "arcane", fx = { "orb", "sigil", "beam:laser", "blades:3", "star", "slash:3", "sparkles" } },
}
R.Archaeonychus = {
	normal = { move = { "wingBuffet", "kick" }, hits = 2, jump = 0.6, tempo = 1.2, follow = "hop", fx = { "feathers", "claw" } },
	bubble = { move = { "pounce", "kick", "wingGust" }, hits = 3, jump = 1, source = "foot", color = "wind", color2 = "rose", fx = { "warp", "roarWave", "blades:4", "missiles:3", "slash:3", "feathers", "sparkles" } },
}
R.Ichthyoraptor = {
	normal = { move = { "lunge", "rake", "breachBite" }, hits = 3, jump = 0.5, tempo = 1.3, follow = "tailFlick", fx = { "claw", "bubbles" } },
	bubble = { move = { "breachBite", "rake" }, hits = 2, jump = 1, source = "mouth", color = "cyan", color2 = "ruby", fx = { "warp", "rail", "bolt", "wave", "splash", "slash:3", "bubbles" } },
}
R.Postorex = {
	normal = { move = { "clamp", "bite", "bite", "shakeBite" }, hits = 4, reach = 1.3, rear = 0.4, roarMid = true, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = { "clamp", "bite" }, hits = 2, roar = true, rear = 0.6, source = "mouth", color = "crimson", color2 = "gold", fx = { "suck", "roarWave", "beam:void", "spiral", "frame", "burst", "explosion", "smoke" } },
}
R.Baryosaurus = {
	normal = { move = { "rake", "clamp", "breachBite" }, jump = 0.4, hits = 3, reach = 0.9, roarMid = true, follow = "shake", fx = { "claw", "splash" } },
	bubble = { move = { "rake", "breachBite" }, hits = 2, jump = 0.6, source = "claw", color = "teal", color2 = "deep", fx = { "orb", "wave", "beam:water", "geyser", "slash:4", "splash", "mist" } },
}
R.Plesiorex = {
	normal = { move = { "strike", "bite", "strike", "shakeBite" }, rear = 0.4, hits = 4, tilt = 0.3, roarMid = true, follow = "roar", fx = { "bite", "bubbles" } },
	bubble = { move = { "strike", "bite" }, hits = 3, roar = true, source = "mouth", color = "teal", color2 = "gold", fx = { "rail", "frost", "beam:rail", "missiles:4", "frame", "nova", "splash", "mist" } },
}
R.Stegotops = {
	normal = { move = { "tailWhip", "gore", "tailSwing" }, hits = 3, rear = 0.5, spin = 1, roarMid = true, follow = "stomp", fx = { "slash:1", "spark" } },
	bubble = { move = { "rearSwipe", "tailWhip" }, hits = 2, rear = 0.8, spin = 1, source = "back", color = "ruby", color2 = "amber", fx = { "embers", "sigil", "blades:4", "missiles:3", "spikeBurst", "slash:3", "flames" } },
}
R.Ankylotops = {
	normal = { move = { "gore", "tailSwing", "trample" }, hits = 3, reach = 0.9, spin = 1, follow = "stomp", fx = { "thud", "spark" } },
	bubble = { move = { "ram", "tailWhip" }, hits = 2, reach = 1.3, spin = 1, source = "horn", color = "steel", color2 = "lava", fx = { "warp", "embers", "spikes", "crack", "spikeBurst", "dust", "glow" } },
}
R.Dreadnokylus = {
	normal = { move = { "stomp", "tailSwing", "bodySlam" }, hits = 3, rear = 0.7, tempo = 0.8, follow = "tailFlick", fx = { "dust", "ring" } },
	bubble = { move = { "bodySlam", "tailWhip" }, hits = 2, rear = 1, source = "foot", color = "gold", color2 = "lava", fx = { "aura", "embers", "quake", "crack", "spikeBurst", "dust", "glow" } },
}
R.Pachytops = {
	normal = { move = { "headbutt", "gore", "ram" }, hits = 3, reach = 1.1, follow = "recoil", fx = { "thud", "star" } },
	bubble = { move = { "ram", "headbutt" }, hits = 2, reach = 1.5, source = "head", color = "sun", color2 = "amber", fx = { "warp", "storm", "quake", "star", "shock", "spikeBurst", "glow" } },
}
R.Styracokylus = {
	normal = { move = { "gore", "tailWhip", "tailSwing" }, hits = 3, spin = 1, reach = 0.8, follow = "tailFlick", fx = { "spark", "thud" } },
	bubble = { move = { "tailWhip", "gore" }, hits = 2, spin = 1, source = "tail", color = "ember", color2 = "rock", fx = { "embers", "warp", "blades:3", "spikes", "spikeBurst", "slash:2", "smoke" } },
}
R.Protoraptor = {
	normal = { move = { "snap", "pounce", "rake" }, hits = 3, jump = 0.5, tempo = 1.2, follow = "hop", fx = { "bite", "claw" } },
	bubble = { move = { "pounce", "bite" }, hits = 2, jump = 0.8, source = "mouth", color = "sand", color2 = "ruby", fx = { "sigil", "warp", "missiles:4", "tracer", "star", "slash:2", "dust" } },
}
R.Amargadocus = {
	normal = { move = { "tailWhip", "neckSlam", "tailWhip" }, hits = 3, rear = 0.5, roarMid = true, follow = "tailFlick", fx = { "slash:1", "spark" } },
	bubble = { move = { "tailWhip", "neckSlam" }, hits = 3, rear = 0.6, source = "tail", color = "bone", color2 = "wind", fx = { "suck", "embers", "blades:6", "spikes", "sparks:4", "spikeBurst", "mist" } },
}
R.Mamenchibrachio = {
	normal = { move = { "neckSlam", "strike", "stomp", "neckSlam" }, hits = 4, rear = 0.8, roarMid = true, tilt = 0.2, follow = "roar", fx = { "thud", "ring" } },
	bubble = { move = { "neckSlam", "bodySlam" }, hits = 2, rear = 1, roar = true, source = "head", color = "frost", color2 = "gold", fx = { "aura", "orb", "beam:energy", "quake", "frame", "nova", "dust", "glow" } },
}
R.Saltakylus = {
	normal = { move = { "trample", "tailSwing", "tailWhip" }, hits = 3, spin = 1, follow = "tailFlick", fx = { "thud", "spark" } },
	bubble = { move = { "tailWhip", "trample" }, hits = 2, spin = 1, source = "tail", color = "sand", color2 = "lava", fx = { "embers", "frost", "crack", "quake", "spikeBurst", "dust", "smoke" } },
}
R.Gallovi = {
	normal = { move = "peck", tempo = 1.6, tilt = 0.3, follow = "hop", fx = { "spark" } },
	bubble = { move = { "hop", "peck" }, hits = 2, source = "mouth", color = "arcane", color2 = "wind", fx = { "warp", "suck", "missiles:5", "spiral", "star", "sparks:3", "sparkles" } },
}
R.Deinotheri = {
	normal = { move = { "rake", "rake", "rearSwipe" }, hits = 3, rear = 0.6, tempo = 0.85, follow = "stomp", fx = { "claw", "dust" } },
	bubble = { move = { "rearSwipe", "rake", "rake" }, hits = 3, rear = 0.9, source = "claw", color = "earth", color2 = "leaf", fx = { "orb", "aura", "blades:5", "quake", "slash:5", "dust", "leaves" } },
}
R.Plateobrachio = {
	normal = { move = { "rearSwipe", "neckSlam", "rake", "stomp" }, hits = 4, rear = 0.9, roarMid = true, follow = "proud", fx = { "claw", "dust" } },
	bubble = { move = { "rearSwipe", "neckSlam" }, hits = 2, rear = 1, roar = true, source = "claw", color = "gold", color2 = "earth", fx = { "aura", "rail", "tracer", "quake", "frame", "spikeBurst", "burst", "glow" } },
}
R.Tanyplesio = {
	normal = { move = { "strike", "flipperSlap", "strike" }, jump = 0.4, hits = 3, tilt = 0.3, roarMid = true, follow = "tailFlick", fx = { "bite", "bubbles" } },
	bubble = { move = { "strike", "strike" }, hits = 3, source = "mouth", color = "teal", color2 = "frost", fx = { "rail", "frost", "beam:rail", "bolt", "nova", "splash", "mist" } },
}
R.Shonichthys = {
	normal = { move = { "breachBite", "flipperSlap", "lunge", "bite" }, hits = 4, jump = 0.8, roarMid = true, follow = "roar", fx = { "splash", "bite" } },
	bubble = { move = { "breachBite", "flipperSlap" }, hits = 3, jump = 1, roar = true, source = "mouth", color = "cyan", color2 = "deep", fx = { "aura", "warp", "wave", "bolt", "frame", "geyser", "bigRing", "mist" } },
}
R.Desmatokylus = {
	normal = { move = { "ram", "tailSwing", "headSwing" }, hits = 3, reach = 0.9, spin = 1, follow = "recoil", fx = { "thud", "spark" } },
	bubble = { move = { "ram", "tailWhip" }, hits = 2, reach = 1.3, spin = 1, source = "body", color = "steel", color2 = "ember", fx = { "warp", "embers", "spikes", "quake", "spikeBurst", "sparks:3", "dust" } },
}
R.Dimetrorex = {
	normal = { move = { "bite", "clamp", "bite", "shakeBite" }, hits = 4, rear = 0.5, roar = true, roarMid = true, follow = "roar", fx = { "bite", "spark" } },
	bubble = { move = { "bite", "clamp" }, hits = 2, roar = true, rear = 0.5, source = "back", color = "fire", color2 = "gold", fx = { "embers", "aura", "comet", "breath:fire", "frame", "explosion", "flames", "glow" } },
}
R.Compsorex = {
	normal = { move = { "snap", "bite", "snap", "bite" }, roarMid = true, hits = 4, tempo = 1.6, jump = 0.6, spin = 1, follow = "hop", fx = { "bite" } },
	bubble = { move = { "hop", "bite", "snap" }, hits = 3, jump = 1, source = "mouth", color = "leaf", color2 = "gold", fx = { "warp", "orb", "missiles:7", "spiral", "frame", "sparks:5", "burst" } },
}
R.Microspinus = {
	normal = { move = { "dive", "clamp", "rake" }, roarMid = true, hits = 3, jump = 0.8, tempo = 1.15, follow = "proud", fx = { "claw", "splash" } },
	bubble = { move = { "dive", "clamp" }, hits = 2, jump = 1, source = "mouth", color = "void", color2 = "water", fx = { "warp", "orb", "beam:void", "wave", "slash:3", "splash", "sparkles" } },
}
R.Quetzamosa = {
	normal = { move = { "dive", "breachBite", "strike" }, hits = 3, jump = 0.7, roarMid = true, follow = "tailFlick", fx = { "bite", "splash" } },
	bubble = { move = { "dive", "breachBite" }, hits = 2, jump = 1, roar = true, source = "mouth", color = "storm", color2 = "deep", fx = { "storm", "suck", "meteor", "wave", "geyser", "shock", "mist" } },
}
R.Brachirex = {
	normal = { move = { "neckSlam", "bite", "stomp", "shakeBite" }, hits = 4, rear = 1, roarMid = true, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = { "neckSlam", "bite" }, hits = 2, rear = 1, roar = true, source = "mouth", color = "gold", color2 = "crimson", fx = { "aura", "roarWave", "meteor", "beam:energy", "frame", "burst", "quake", "flames" } },
}

-- Hybride 51-100 (14.12.2026): Bewegung mischt beide Eltern, Effekt-Folge je Hybrid eigen, Stufe mindestens 4.
R.Megalosuchus = {
	normal = { move = { "clamp", "bite", "snap", "bite" }, hits = 4, reach = 0.9, roarMid = true, follow = "settle", fx = { "bite", "bubbles" } },
	bubble = { move = { "clamp", "bite" }, hits = 2, roar = true, source = "mouth", color = "amber", color2 = "water", fx = { "roarWave", "suck", "crack", "wave", "splash", "sparks:3", "mist" } },
}
R.Daspletogorgo = {
	normal = { move = { "pounce", "bite", "bite", "clamp" }, hits = 4, jump = 0.4, roarMid = true, follow = "roar", fx = { "bite", "dust" } },
	bubble = { move = { "pounce", "bite", "shakeBite" }, hits = 3, jump = 0.6, roar = true, source = "mouth", color = "shadow", color2 = "ember", fx = { "suck", "warp", "missiles:4", "bolt", "frame", "explosion", "slash:2", "smoke" } },
}
R.Sinolophus = {
	normal = { move = { "headbutt", "bite", "rake" }, hits = 3, reach = 0.7, follow = "shake", fx = { "thud", "bite" } },
	bubble = { move = { "ram", "pounce" }, hits = 2, reach = 1.3, jump = 0.5, source = "head", color = "sun", color2 = "crimson", fx = { "sigil", "warp", "missiles:3", "tracer", "star", "dust", "glow" } },
}
R.Albertoraptor = {
	normal = { move = { "pounce", "rake", "bite", "snap" }, hits = 4, jump = 0.5, tempo = 1.15, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = { "rake", "bite", "rake" }, hits = 3, rear = 0.4, roar = true, source = "claw", color = "amber", color2 = "crimson", fx = { "roarWave", "sigil", "blades:3", "frame", "slash:4", "sparks:2", "flames" } },
}
R.Coryparasaur = {
	normal = { move = { "headSwing", "stomp", "headSwing" }, hits = 3, tilt = 0.2, follow = "proud", fx = { "thud", "ring" } },
	bubble = { move = { "stomp", "headSwing" }, hits = 2, roar = true, source = "head", color = "arcane", color2 = "gold", fx = { "roarWave", "aura", "chain", "ring", "star", "bigRing", "sparkles" } },
}
R.Supercamarus = {
	normal = { move = { "tailWhip", "neckSlam", "stomp" }, hits = 3, rear = 0.4, tempo = 0.85, follow = "tailFlick", fx = { "thud", "leaves" } },
	bubble = { move = { "tailWhip", "stomp" }, hits = 2, rear = 0.5, source = "tail", color = "jungle", color2 = "sand", fx = { "orb", "aura", "crack", "quake", "ring", "dust", "leaves" } },
}
R.Maiamontus = {
	normal = { move = { "headSwing", "tailSwing", "stomp" }, hits = 3, follow = "settle", fx = { "thud", "leaves" } },
	bubble = { move = { "stomp", "headSwing" }, hits = 2, source = "body", color = "leaf", color2 = "jungle", fx = { "aura", "orb", "wave", "ring", "burst", "leaves", "glow" } },
}
R.Huayangokentrus = {
	normal = { move = { "tailSwing", "tailWhip", "tailSwing" }, hits = 3, spin = 1, follow = "tailFlick", fx = { "spark", "slash:1" } },
	bubble = { move = { "tailWhip", "tailSwing" }, hits = 2, spin = 1, source = "tail", color = "bone", color2 = "ruby", fx = { "embers", "warp", "blades:4", "spikes", "spikeBurst", "slash:3", "sparkles" } },
}
R.Mussanorus = {
	normal = { move = { "headbutt", "stomp", "headbutt" }, hits = 3, tempo = 0.95, follow = "settle", fx = { "thud", "dust" } },
	bubble = { move = { "headbutt", "stomp" }, hits = 2, rear = 0.5, source = "head", color = "leaf", color2 = "earth", fx = { "orb", "rail", "quake", "star", "ring", "dust", "leaves" } },
}
R.Rhamphoraptor = {
	normal = { move = { "dive", "rake", "pounce" }, hits = 3, jump = 0.7, tempo = 1.2, follow = "proud", fx = { "claw", "feathers" } },
	bubble = { move = { "dive", "rake", "rake" }, hits = 3, jump = 1, source = "tail", color = "cyan", color2 = "crimson", fx = { "warp", "rail", "tracer", "blades:3", "slash:3", "sparks:3", "feathers" } },
}
R.Basilodon = {
	normal = { move = { "breachBite", "tailSlap", "shakeBite", "clamp" }, hits = 4, jump = 0.6, roarMid = true, follow = "shake", fx = { "bite", "splash" } },
	bubble = { move = { "breachBite", "tailSlap", "bite" }, hits = 3, jump = 1, roar = true, source = "mouth", color = "deep", color2 = "gold", fx = { "aura", "suck", "wave", "comet", "frame", "geyser", "slash:4", "sparkles" } },
}
R.Brontomammoth = {
	normal = { move = { "gore", "stomp", "trample", "bodySlam" }, hits = 4, rear = 0.7, roarMid = true, follow = "roar", fx = { "thud", "dust" } },
	bubble = { move = { "bodySlam", "gore" }, hits = 2, rear = 1, roar = true, source = "foot", color = "frost", color2 = "volt", fx = { "storm", "frost", "quake", "chain", "frame", "nova", "shock", "mist" } },
}
R.Carcharosaber = {
	normal = { move = { "pounce", "clamp", "bite", "shakeBite" }, hits = 4, jump = 0.5, roarMid = true, follow = "roar", fx = { "bite", "claw" } },
	bubble = { move = { "pounce", "bite" }, hits = 3, jump = 0.8, roar = true, source = "mouth", color = "ruby", color2 = "ice", fx = { "frost", "suck", "missiles:5", "blades:3", "frame", "slash:5", "explosion", "mist" } },
}
R.Allowolf = {
	normal = { move = { "pounce", "bite", "bite", "shakeBite" }, hits = 4, jump = 0.5, tempo = 1.2, roarMid = true, follow = "shake", fx = { "bite", "slash:1" } },
	bubble = { move = { "pounce", "bite", "rake" }, hits = 3, jump = 0.9, roar = true, source = "mouth", color = "storm", color2 = "crimson", fx = { "roarWave", "frost", "beam:laser", "missiles:4", "frame", "slash:3", "burst", "smoke" } },
}
R.Elasmoboa = {
	normal = { move = { "coil", "strike", "strike", "flipperSlap" }, hits = 4, rear = 0.4, tilt = 0.25, roarMid = true, follow = "tailFlick", fx = { "bite", "bubbles" } },
	bubble = { move = { "coil", "strike" }, hits = 3, roar = true, source = "mouth", color = "void", color2 = "teal", fx = { "sigil", "suck", "spiral", "wave", "frame", "geyser", "shock", "mist" } },
}
R.Beelzelania = {
	normal = { move = { "hop", "clamp", "lunge" }, hits = 3, jump = 0.5, twist = 0.2, follow = "tailFlick", fx = { "bite", "splash" } },
	bubble = { move = { "hop", "clamp" }, hits = 2, jump = 1, source = "mouth", color = "toxic", color2 = "lava", fx = { "warp", "embers", "breath:poison", "missiles:3", "explosion", "splash", "smoke" } },
}
R.Dimorphavis = {
	normal = { move = { "wingBuffet", "dive", "peck" }, hits = 3, jump = 0.6, follow = "proud", fx = { "feathers", "bite" } },
	bubble = { move = { "wingGust", "dive" }, hits = 2, jump = 1, roar = true, source = "mouth", color = "arcane", color2 = "wind", fx = { "roarWave", "warp", "blades:4", "comet", "star", "burst", "feathers" } },
}
R.Nothoruku = {
	normal = { move = { "dive", "lunge", "snap" }, hits = 3, jump = 0.5, tempo = 1.2, follow = "tailFlick", fx = { "bite", "bubbles" } },
	bubble = { move = { "dive", "clamp" }, hits = 2, jump = 0.9, source = "mouth", color = "water", color2 = "ice", fx = { "frost", "orb", "comet", "wave", "splash", "nova", "bubbles" } },
}
R.Psittadodo = {
	normal = { move = { "peck", "peck", "headSwing" }, hits = 3, tempo = 1.4, follow = "hop", fx = { "feathers", "bite" } },
	bubble = { move = { "peck", "hop" }, hits = 2, source = "mouth", color = "rose", color2 = "leaf", fx = { "orb", "warp", "missiles:3", "star", "sparks:4", "feathers", "sparkles" } },
}
R.Eocoptodon = {
	normal = { move = { "kick", "snap", "kick" }, hits = 3, jump = 0.4, tempo = 1.3, follow = "hop", fx = { "thud", "bite" } },
	bubble = { move = { "hop", "kick", "kick" }, hits = 3, jump = 0.8, source = "foot", color = "sun", color2 = "sand", fx = { "warp", "rail", "tracer", "star", "shock", "dust", "glow" } },
}
R.Stygipithecus = {
	normal = { move = { "smash", "headbutt", "smash" }, hits = 3, rear = 0.4, follow = "roar", fx = { "thud", "spark" } },
	bubble = { move = { "smash", "ram" }, hits = 2, rear = 0.6, reach = 1.3, roar = true, source = "head", color = "void", color2 = "sun", fx = { "roarWave", "embers", "bolt", "quake", "star", "spikeBurst", "shock", "dust" } },
}
R.Apatotherium = {
	normal = { move = { "armSwipe", "neckSlam", "rearSwipe" }, hits = 3, rear = 0.8, tempo = 0.85, follow = "proud", fx = { "claw", "ring" } },
	bubble = { move = { "rearSwipe", "neckSlam" }, hits = 2, rear = 1, source = "claw", color = "moss", color2 = "ice", fx = { "orb", "warp", "blades:3", "quake", "slash:4", "dust", "smoke" } },
}
R.Ouranotherium = {
	normal = { move = { "frontSwipe", "ram", "rearSwipe" }, hits = 3, rear = 0.5, follow = "settle", fx = { "claw", "thud" } },
	bubble = { move = { "ram", "rearSwipe" }, hits = 2, reach = 1.2, rear = 0.7, source = "back", color = "sun", color2 = "steel", fx = { "embers", "rail", "blades:2", "spikes", "star", "slash:2", "glow" } },
}
R.Woollyrhinosaurus = {
	normal = { move = { "ram", "gore", "trample" }, hits = 3, reach = 1, follow = "stomp", fx = { "thud", "spark" } },
	bubble = { move = { "ram", "gore" }, hits = 2, reach = 1.5, source = "horn", color = "frost", color2 = "steel", fx = { "frost", "warp", "spikes", "crack", "nova", "spikeBurst", "mist" } },
}
R.Kosmoceros = {
	normal = { move = { "gore", "headSwing", "gore" }, hits = 3, tilt = 0.25, follow = "proud", fx = { "spark", "star" } },
	bubble = { move = { "headSwing", "gore" }, hits = 2, rear = 0.4, source = "horn", color = "rose", color2 = "leaf", fx = { "sigil", "aura", "blades:3", "missiles:2", "star", "sparks:3", "sparkles" } },
}
R.Mapusarchus = {
	normal = { move = { "clamp", "shakeBite", "bite" }, hits = 3, tilt = 0.2, follow = "shake", fx = { "bite", "claw" } },
	bubble = { move = { "clamp", "shakeBite" }, hits = 2, roar = true, source = "mouth", color = "shadow", color2 = "crimson", fx = { "suck", "sigil", "beam:void", "slash:3", "burst", "star", "smoke" } },
}
R.Thylacophysis = {
	normal = { move = { "pounce", "snap", "rake", "snap" }, hits = 4, jump = 0.5, tempo = 1.3, follow = "hop", fx = { "claw", "bite" } },
	bubble = { move = { "pounce", "rake", "rake" }, hits = 3, jump = 0.9, source = "claw", color = "amber", color2 = "rose", fx = { "warp", "orb", "blades:2", "slash:4", "claw", "sparks:2", "sparkles" } },
}
R.Pachyrhinodon = {
	normal = { move = { "ram", "bite", "gore" }, hits = 3, reach = 0.9, follow = "shake", fx = { "thud", "bite" } },
	bubble = { move = { "ram", "bite" }, hits = 2, reach = 1.3, source = "horn", color = "lava", color2 = "frost", fx = { "embers", "warp", "crack", "star", "explosion", "thud", "smoke" } },
}
R.Acrobear = {
	normal = { move = { "rake", "bite", "frontSwipe", "clamp" }, hits = 4, rear = 0.6, roarMid = true, follow = "roar", fx = { "claw", "bite" } },
	bubble = { move = { "frontSwipe", "clamp" }, hits = 2, rear = 1, roar = true, source = "front", color = "ice", color2 = "earth", fx = { "roarWave", "frost", "chain", "quake", "nova", "shock", "dust", "glow" } },
}
R.Euoplocurus = {
	normal = { move = { "tailSwing", "scoop", "tailSwing" }, hits = 3, tempo = 0.9, follow = "tailFlick", fx = { "thud", "dust" } },
	bubble = { move = { "tailWhip", "tailSwing" }, hits = 2, spin = 1, source = "tail", color = "rock", color2 = "frost", fx = { "warp", "frost", "crack", "shock", "spikeBurst", "dust", "smoke" } },
}
R.Nodocastor = {
	normal = { move = { "ram", "tailSlap", "bite" }, hits = 3, tempo = 0.9, follow = "recoil", fx = { "thud", "splash" } },
	bubble = { move = { "tailSlap", "bodySlam" }, hits = 2, source = "tail", color = "earth", color2 = "moss", fx = { "orb", "rail", "wave", "ring", "splash", "thud", "mist" } },
}
R.Torospinus = {
	normal = { move = { "gore", "ram", "headSwing" }, hits = 3, reach = 0.9, follow = "stomp", fx = { "thud", "spark" } },
	bubble = { move = { "ram", "gore" }, hits = 2, reach = 1.4, source = "horn", color = "sun", color2 = "steel", fx = { "warp", "storm", "spikes", "shock", "spikeBurst", "slash:2", "glow" } },
}
R.Scelidostern = {
	normal = { move = { "pounce", "tailSwing", "bite" }, hits = 3, jump = 0.5, follow = "recoil", fx = { "claw", "thud" } },
	bubble = { move = { "hop", "pounce", "tailSwing" }, hits = 3, jump = 1, source = "claw", color = "moss", color2 = "amber", fx = { "warp", "aura", "blades:2", "spikes", "ring", "slash:2", "leaves" } },
}
R.Ceratolophus = {
	normal = { move = { "gore", "bite", "headSwing" }, hits = 3, reach = 1, follow = "recoil", fx = { "spark", "bite" } },
	bubble = { move = { "gore", "bite" }, hits = 2, roar = true, source = "horn", color = "ice", color2 = "ember", fx = { "frost", "rail", "breath:frost", "bolt", "sparks:3", "nova", "explosion" } },
}
R.Yanglong = {
	normal = { move = { "bite", "tailSwing", "snap" }, hits = 3, tilt = 0.2, follow = "tailFlick", fx = { "bite", "thud" } },
	bubble = { move = { "tailWhip", "snap" }, hits = 2, spin = 1, source = "head", color = "gold", color2 = "earth", fx = { "warp", "sigil", "quake", "tracer", "star", "sparks:2", "shock" } },
}
R.Majungabufo = {
	normal = { move = { "hop", "bite", "headbutt" }, hits = 3, jump = 0.6, follow = "hop", fx = { "bite", "thud" } },
	bubble = { move = { "hop", "bite" }, hits = 2, jump = 1, source = "mouth", color = "teal", color2 = "toxic", fx = { "warp", "suck", "breath:poison", "tracer", "star", "burst", "splash" } },
}
R.Argentitherium = {
	normal = { move = { "stomp", "trample", "bodySlam" }, hits = 3, rear = 0.8, tempo = 0.75, follow = "stomp", fx = { "dust", "ring" } },
	bubble = { move = { "bodySlam", "trample" }, hits = 2, rear = 1, source = "foot", color = "sand", color2 = "rock", fx = { "aura", "quake", "crack", "spikes", "nova", "dust", "smoke" } },
}
R.Baroboa = {
	normal = { move = { "neckSlam", "coil", "strike" }, hits = 3, rear = 0.4, tilt = 0.2, roarMid = true, follow = "shake", fx = { "bite", "leaves" } },
	bubble = { move = { "coil", "neckSlam" }, hits = 2, roar = true, source = "mouth", color = "jungle", color2 = "void", fx = { "sigil", "orb", "spiral", "chain", "frame", "ring", "leaves", "smoke" } },
}
R.Torvoleo = {
	normal = { move = { "rake", "bite", "pounce", "shakeBite" }, hits = 4, jump = 0.5, roarMid = true, follow = "shake", fx = { "claw", "bite" } },
	bubble = { move = { "pounce", "clamp" }, hits = 2, jump = 0.9, roar = true, source = "claw", color = "lava", color2 = "bone", fx = { "embers", "warp", "breath:fire", "frame", "slash:3", "star", "claw", "flames" } },
}
R.Tarboceros = {
	normal = { move = { "gore", "bite", "headSwing", "shakeBite" }, hits = 4, reach = 1, tilt = 0.2, roarMid = true, follow = "recoil", fx = { "spark", "bite" } },
	bubble = { move = { "gore", "bite" }, hits = 2, rear = 0.4, roar = true, source = "horn", color = "sand", color2 = "leaf", fx = { "roarWave", "sigil", "blades:2", "crack", "frame", "spikeBurst", "dust" } },
}
R.Herreralania = {
	normal = { move = { "lunge", "bite", "shakeBite" }, hits = 3, twist = 0.2, follow = "tailFlick", fx = { "bite", "claw" } },
	bubble = { move = { "lunge", "clamp" }, hits = 2, roar = true, source = "mouth", color = "crimson", color2 = "toxic", fx = { "roarWave", "embers", "breath:poison", "slash:2", "frame", "star", "smoke" } },
}
R.Eudistaurus = {
	normal = { move = { "peck", "snap", "dive" }, hits = 3, tempo = 1.5, follow = "hop", fx = { "bite", "feathers" } },
	bubble = { move = { "dive", "lunge" }, hits = 2, jump = 0.6, source = "mouth", color = "cyan", color2 = "white", fx = { "warp", "rail", "tracer", "sparks:4", "splash", "star", "sparkles" } },
}
R.Saberdon = {
	normal = { move = { "pounce", "breachBite", "shakeBite", "bite" }, hits = 4, jump = 0.6, twist = 0.3, roarMid = true, follow = "roar", fx = { "bite", "splash" } },
	bubble = { move = { "pounce", "breachBite", "bite" }, hits = 3, jump = 1, roar = true, source = "mouth", color = "deep", color2 = "ice", fx = { "aura", "frost", "wave", "missiles:6", "frame", "geyser", "slash:5", "mist" } },
}
R.Allokentrus = {
	normal = { move = { "bite", "tailWhip", "bite", "shakeBite" }, hits = 4, spin = 1, roarMid = true, follow = "tailFlick", fx = { "bite", "slash:1" } },
	bubble = { move = { "bite", "tailWhip" }, hits = 3, spin = 1, roar = true, source = "back", color = "crimson", color2 = "bone", fx = { "roarWave", "rail", "blades:5", "beam:laser", "frame", "spikeBurst", "slash:2", "explosion" } },
}
R.Procopithecus = {
	normal = { move = { "smash", "kick", "smash", "kick" }, hits = 4, jump = 0.4, rear = 0.3, follow = "hop", fx = { "thud", "dust" } },
	bubble = { move = { "kick", "smash" }, hits = 3, jump = 0.7, roar = true, source = "claw", color = "sun", color2 = "sand", fx = { "embers", "warp", "bolt", "quake", "star", "shock", "burst", "dust" } },
}
R.Doeditherium = {
	normal = { move = { "armSwipe", "tailSwing", "rearSwipe" }, hits = 3, rear = 0.6, tempo = 0.85, follow = "tailFlick", fx = { "claw", "thud" } },
	bubble = { move = { "rearSwipe", "tailWhip" }, hits = 2, rear = 0.9, spin = 1, source = "tail", color = "rock", color2 = "earth", fx = { "orb", "embers", "crack", "blades:3", "shock", "slash:3", "dust" } },
}
R.Elasmorhynchus = {
	normal = { move = { "dive", "strike", "strike" }, hits = 3, jump = 0.5, tilt = 0.3, follow = "tailFlick", fx = { "bite", "splash" } },
	bubble = { move = { "dive", "strike" }, hits = 3, jump = 0.9, source = "mouth", color = "teal", color2 = "wind", fx = { "rail", "warp", "missiles:4", "tracer", "splash", "sparks:2", "mist" } },
}
R.Edmontogorgo = {
	normal = { move = { "snap", "headSwing", "bite" }, hits = 3, reach = 0.9, tempo = 1.15, follow = "settle", fx = { "bite", "leaves" } },
	bubble = { move = { "pounce", "bite" }, hits = 2, jump = 0.5, source = "mouth", color = "ember", color2 = "jungle", fx = { "warp", "embers", "missiles:3", "crack", "burst", "leaves", "flames" } },
}
R.Coelosternus = {
	normal = { move = { "snap", "pounce", "snap", "bite" }, hits = 4, jump = 0.5, tempo = 1.45, follow = "hop", fx = { "bite", "claw" } },
	bubble = { move = { "hop", "pounce", "rake" }, hits = 3, jump = 1, source = "claw", color = "rose", color2 = "amber", fx = { "warp", "rail", "blades:3", "tracer", "slash:3", "ring", "sparks:3" } },
}
R.Dodoraptor = {
	normal = { move = { "peck", "snap", "peck" }, hits = 3, tempo = 1.5, tilt = 0.25, follow = "hop", fx = { "feathers", "bite" } },
	bubble = { move = { "hop", "peck", "peck" }, hits = 3, jump = 0.5, source = "mouth", color = "sun", color2 = "rose", fx = { "warp", "missiles:2", "tracer", "star", "feathers", "sparks:2", "rainbow" } },
}

--- Hybrid-Ids (Effekt-Stufe mindestens 4, siehe Attacks.fxTier).
local hybrids: { [string]: boolean } = {}
for _, id in {
	"Rexatops", "Raptorex", "Spinorex", "Ankyrex", "Raptoryx", "Carnoraptor", "Therizorex", "Dilophoraptor", "Yutyraptor",
	"Troodactyl", "Stegorex", "Ankyraptor", "Spinokylus", "Triceraptor", "Pachyrex", "Therizitops", "Iguanorex", "Pterorex",
	"Quetzarex", "Mosarex", "Sarcorex", "Deinospinus", "Liogiga", "Kronospinus", "Tapejaraptor", "Archaeonychus",
	"Ichthyoraptor", "Postorex", "Baryosaurus", "Plesiorex", "Stegotops", "Ankylotops", "Dreadnokylus", "Pachytops",
	"Styracokylus", "Protoraptor", "Amargadocus", "Mamenchibrachio", "Saltakylus", "Gallovi", "Deinotheri",
	"Plateobrachio", "Tanyplesio", "Shonichthys", "Desmatokylus", "Dimetrorex", "Compsorex", "Microspinus", "Quetzamosa",
	"Brachirex",
	-- 51-100 (14.12.2026)
	"Megalosuchus", "Daspletogorgo", "Sinolophus", "Albertoraptor", "Coryparasaur", "Supercamarus", "Maiamontus",
	"Huayangokentrus", "Mussanorus", "Rhamphoraptor", "Basilodon", "Brontomammoth", "Carcharosaber", "Allowolf",
	"Elasmoboa", "Beelzelania", "Dimorphavis", "Nothoruku", "Psittadodo", "Eocoptodon", "Stygipithecus", "Apatotherium",
	"Ouranotherium", "Woollyrhinosaurus", "Kosmoceros", "Mapusarchus", "Thylacophysis", "Pachyrhinodon", "Acrobear",
	"Euoplocurus", "Nodocastor", "Torospinus", "Scelidostern", "Ceratolophus", "Yanglong", "Majungabufo",
	"Argentitherium", "Baroboa", "Torvoleo", "Tarboceros", "Herreralania", "Eudistaurus", "Saberdon", "Allokentrus",
	"Procopithecus", "Doeditherium", "Elasmorhynchus", "Edmontogorgo", "Coelosternus", "Dodoraptor",
} do
	hybrids[id] = true
end

-- 18.12.2026 Secret-Ei-Dinos (aus Shared.Modules.SpecialFx.RECIPES)
R.Sternschwinge = { bubble = { color = "wind", color2 = "white", fx = {}, hits = 1, jump = 0.8, move = "wingGust", roar = true, source = "wing" }, normal = { follow = "proud", fx = { "feathers", "bite" }, hits = 2, jump = 0.6, move = { "dive", "peck" }, tempo = 1.1 } }
R.Solarphoenix = { bubble = { color = "fire", color2 = "gold", fx = {}, hits = 1, jump = 0.7, move = "wingGust", roar = true, source = "mouth" }, normal = { follow = "proud", fx = { "flames" }, hits = 2, jump = 0.5, move = { "peck", "wingBuffet" } } }
R.Korallviathan = { bubble = { color = "water", color2 = "teal", fx = {}, hits = 1, jump = 0.7, move = "breachBite", roar = true, source = "mouth" }, normal = { follow = "tailFlick", fx = { "bite", "splash" }, hits = 2, jump = 0.4, move = { "breachBite", "bite" } } }
R.Chronodon = { bubble = { color = "gold", color2 = "white", fx = {}, hits = 1, move = "tailSlap", power = 1.3, source = "tail", windup = 1.3 }, normal = { follow = "tailFlick", fx = { "thud", "spark" }, hits = 2, move = { "tailWhip", "tailSwing" }, power = 1.3, spin = 1 } }
R.Aurorasaurus = { bubble = { color = "frost", color2 = "white", fx = {}, hits = 1, move = "bite", rear = 0.4, roar = true, source = "mouth" }, normal = { follow = "shake", fx = { "bite", "frost" }, hits = 2, move = { "bite", "shakeBite" }, reach = 0.6 } }
return {
	list = R,
	hybrids = hybrids,
}
