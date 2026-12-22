--!nonstrict
-- ERZEUGT von tools/attacks/drachen.py aus tools/attacks/drachen*.txt, nicht von Hand ändern.
--[[
	Animations/DragonAttacks – eigene Angriffe der Drachen, auch Secret, Limited und Hybrid (21.12.2026, Wunsch des Nutzers).
	Schlüssel = Modell-Name (Config/Dragons, Spalte model). Gelesen von Animations/Attacks, nur mit Dragons.live.
	recipe    wie ein Eintrag in AttackRecipes (normal, bubble); der Super spielt bubble
	signature wie eine Zeile in AttackSignatures (Szenen, Einschläge, kleine Szene)
]]
local L = {}

L.Mosling = {
	recipe = {
		normal = { move = "headbutt", tempo = 1.05, follow = "hop", fx = { "leaves" } },
		bubble = { move = "bodySlam", jump = 0.4, source = "body", color = "moss", color2 = "leaf", fx = { "leaves", "dust" } },
	},
	signature = { "disc kind=ball el=leaf roll=1 scale=0.9", "bloom+crater", "club kind=skull el=leaf path=punch scale=0.8" },
}
L.Rankwing = {
	recipe = {
		normal = { move = { "dive", "wingBuffet" }, hits = 2, tempo = 1.25, follow = "hop", fx = { "leaves", "slash:1" } },
		bubble = { move = "wingGust", jump = 0.5, source = "wing", color = "jungle", color2 = "rose", fx = { "warp", "leaves", "spiral" } },
	},
	signature = { "arms kind=vine el=leaf n=6", "bloom+implode", "volley kind=blade el=leaf n=3" },
}
L.Verdrakon = {
	recipe = {
		normal = { move = { "tailSwing", "tailWhip" }, hits = 2, tempo = 0.9, follow = "stomp", fx = { "thud", "dust" } },
		bubble = { move = "stomp", hits = 2, rear = 0.7, roar = true, source = "tail", color = "sand", color2 = "jungle", fx = { "meteor", "quake", "spikeBurst", "dust" } },
	},
	signature = { "monolith kind=pillar el=rock n=5 | arms kind=root el=leaf n=4", "quake+crater+bloom", "club kind=log el=rock path=sweep" },
}
L.Pebblit = {
	recipe = {
		normal = { move = "snap", tempo = 1.2, tilt = 0.1, follow = "recoil", fx = { "drop" } },
		bubble = { move = "tailWhip", spin = 2, source = "tail", color = "rock", color2 = "sand", fx = { "slash:2", "dust" } },
	},
	signature = { "disc kind=saw el=rock scale=0.8", "crater+cut", "volley kind=rock el=rock n=2" },
}
L.Gorgolith = {
	recipe = {
		normal = { move = { "dive", "rake" }, hits = 2, jump = 0.5, follow = "proud", fx = { "claw", "dust" } },
		bubble = { move = "strike", roar = true, source = "head", color = "rock", color2 = "ember", fx = { "frame", "beam:energy", "crack", "dust" } },
	},
	signature = { "prison kind=crystal el=rock", "glass+quake", "claws kind=talon el=rock cut=down" },
}
L.Monolithar = {
	recipe = {
		normal = { move = { "rearSwipe", "stomp" }, hits = 2, tempo = 0.85, rear = 0.5, follow = "roar", fx = { "thud", "ring" } },
		bubble = { move = "smash", hits = 2, rear = 0.8, roar = true, source = "foot", color = "rock", color2 = "cyan", fx = { "sigil", "quake", "nova", "spikeBurst" } },
	},
	signature = { "fissure el=crystal scale=1.2 | monolith kind=plate el=rock n=4", "quake+column+crater", "club kind=fist el=rock path=down scale=0.9" },
}
L.Slithik = {
	recipe = {
		normal = { move = "snap", tempo = 1.45, tilt = 0.2, follow = "shake", fx = { "bite" } },
		bubble = { move = "strike", source = "head", color = "venom", color2 = "rose", fx = { "glow", "star" } },
	},
	signature = { "sonic kind=round el=gas n=3", "implode+splat", "jaws kind=needle el=gas scale=0.8" },
}
L.Plumazol = {
	recipe = {
		normal = { move = { "wingBuffet", "peck" }, hits = 2, tempo = 1.15, follow = "proud", fx = { "feathers", "spark" } },
		bubble = { move = "wingGust", hits = 2, roar = true, source = "wing", color = "gold", color2 = "teal", fx = { "aura", "feathers", "blades:4", "mist" } },
	},
	signature = { "vortex el=feather travels=1", "gust+column", "volley kind=feather el=sun n=5" },
}
L.Ouroborox = {
	recipe = {
		normal = { move = { "tailWhip", "tailSwing", "bodySlam" }, hits = 3, spin = 1, follow = "spinBack", fx = { "slash:1", "ring" } },
		bubble = { move = "coil", hits = 2, spin = 2, source = "body", color = "gold", color2 = "jungle", fx = { "spiral", "suck", "bigRing", "shock", "glow" } },
	},
	signature = { "coil kind=serpent el=sun scale=1.2 | disc kind=saw el=metal scale=1.1", "implode+cut+quake", "disc kind=saw el=metal scale=0.8" },
}
L.Maskrit = {
	recipe = {
		normal = { move = "headSwing", tempo = 1.3, follow = "shake", fx = { "push" } },
		bubble = { move = "pounce", roar = true, source = "head", color = "teal", color2 = "ruby", fx = { "roarWave", "smoke" } },
	},
	signature = { "club kind=skull el=wood path=down scale=1.1", "implode+gust", "club kind=skull el=wood path=sweep scale=0.8" },
}
L.Templargon = {
	recipe = {
		normal = { move = { "ram", "frontSwipe" }, hits = 2, reach = 0.8, follow = "proud", fx = { "thud", "spark" } },
		bubble = { move = "stomp", rear = 0.6, roar = true, source = "front", color = "gold", color2 = "teal", fx = { "aura", "rail", "beam:energy", "glow" } },
	},
	signature = { "stream el=sun scale=1.15 | shield kind=plate el=metal", "column+glass", "shield kind=plate el=metal scale=0.8" },
}
L.Personax = {
	recipe = {
		normal = { move = { "armSwipe", "strike", "headSwing" }, hits = 3, roarMid = true, twist = 0.2, follow = "spinBack", fx = { "slash:1", "star" } },
		bubble = { move = "pounce", hits = 3, jump = 0.6, source = "body", color = "arcane", color2 = "gold", fx = { "sigil", "warp", "missiles:4", "frame", "smoke" } },
	},
	signature = { "pack kind=raptor el=void n=4 surround=1 scale=1.2 | portal kind=hand el=void", "implode+cut+zap", "disc kind=crest el=wood scale=0.9" },
}
L.Jadefin = {
	recipe = {
		normal = { move = { "tailSlap", "flipperSlap" }, hits = 2, tempo = 1.15, follow = "tailFlick", fx = { "splash" } },
		bubble = { move = "breachBite", jump = 1, source = "tail", color = "teal", color2 = "amber", fx = { "warp", "splash", "ring" } },
	},
	signature = { "pack kind=fish el=water n=3 scale=1.2", "crown+gust", "club kind=fluke el=water path=sweep scale=0.8" },
}
L.Leojade = {
	recipe = {
		normal = { move = { "frontSwipe", "rake" }, hits = 2, tempo = 1.05, rear = 0.2, follow = "roar", fx = { "claw", "ring" } },
		bubble = { move = "bite", rear = 0.4, roar = true, source = "mouth", color = "toxic", color2 = "gold", fx = { "roarWave", "bigRing", "shock", "glow" } },
	},
	signature = { "sonic kind=hex el=crystal n=4", "glass+gust", "claws kind=paw el=crystal cut=side" },
}
L.Jadelong = {
	recipe = {
		normal = { move = { "strike", "coil", "headSwing" }, hits = 3, tilt = 0.3, roarMid = true, follow = "proud", fx = { "star", "ring" } },
		bubble = { move = "coil", hits = 3, jump = 1, roar = true, source = "mouth", color = "jungle", color2 = "gold", fx = { "aura", "spiral", "comet", "beam:energy", "explosion" } },
	},
	signature = { "dive kind=dragon el=leaf scale=1.25 | coil kind=serpent el=sun", "column+bloom+quake", "meteor kind=sun el=sun n=1 scale=0.8" },
}
L.Twinscale = {
	recipe = {
		normal = { move = { "bite", "snap" }, hits = 2, tempo = 1.3, tilt = 0.25, follow = "shake", fx = { "bite", "spark" } },
		bubble = { move = "bite", hits = 2, source = "mouth", color = "leaf", color2 = "gold", fx = { "orb", "missiles:2", "nova" } },
	},
	signature = { "pack kind=raptor el=leaf n=2 surround=1", "bloom+column", "jaws kind=blade el=leaf from=side scale=0.85" },
}
L.Trihydron = {
	recipe = {
		normal = { move = { "snap", "bite", "snap" }, hits = 3, tempo = 1.1, tilt = 0.3, follow = "shake", fx = { "bite", "splash" } },
		bubble = { move = "strike", hits = 3, roar = true, source = "mouth", color = "poison", color2 = "moss", fx = { "beam:water", "geyser", "splash", "mist" } },
	},
	signature = { "geyser el=gas n=3 scale=1.2 | jaws kind=needle el=gas n=3", "splat+crown+bite", "jaws kind=needle el=gas from=side" },
}
L.Septahydra = {
	recipe = {
		normal = { move = { "bite", "snap", "bite", "snap" }, hits = 4, tempo = 1.1, tilt = 0.35, roarMid = true, follow = "roar", fx = { "bite", "ring" } },
		bubble = { move = "strike", hits = 4, rear = 0.4, roar = true, source = "mouth", color = "water", color2 = "gold", fx = { "frame", "rainbow", "beam:energy", "nova", "explosion" } },
	},
	signature = { "stream el=crystal scale=1.3 | arms kind=neck el=water n=7", "column+nova+crown", "arms kind=neck el=water n=3 scale=0.9" },
}
L.Solkaiser = {
	recipe = {
		normal = { move = { "strike", "wingBuffet", "frontSwipe", "stomp" }, hits = 4, rear = 0.5, roarMid = true, follow = "proud", fx = { "star", "ring" } },
		bubble = { move = "wingGust", hits = 2, jump = 0.4, rear = 0.6, roar = true, source = "head", color = "gold", color2 = "sun", fx = { "aura", "sigil", "beam:laser", "explosion", "bigRing", "glow" } },
	},
	signature = { "meteor kind=sun el=sun n=1 scale=1.5 | storm kind=storm el=sun scale=1.2", "column+blast+quake", "meteor kind=spear el=sun n=1" },
}
L.Shardling = {
	recipe = {
		normal = { move = "ram", tempo = 1.2, follow = "hop", fx = { "jab:2" } },
		bubble = { move = "headbutt", source = "back", color = "cyan", color2 = "rose", fx = { "missiles:3", "sparkles" } },
	},
	signature = { "volley kind=thorn pose=halo el=crystal n=8", "nova+cut", "spikes kind=crystal pattern=fan el=crystal n=3" },
}
L.Splintail = {
	recipe = {
		normal = { move = { "tailWhip", "scoop" }, hits = 2, tempo = 1.2, follow = "tailFlick", fx = { "jab", "spark" } },
		bubble = { move = "tailWhip", rear = 0.3, source = "tail", color = "arcane", color2 = "venom", fx = { "tracer", "spikes", "sparkles" } },
	},
	signature = { "spikes kind=crystal pattern=ring el=crystal", "nova+splat", "whip kind=spiked el=crystal scale=0.85" },
}
L.Razorquartz = {
	recipe = {
		normal = { move = { "rake", "rake", "tailWhip" }, hits = 3, tempo = 1.3, twist = 0.15, follow = "proud", fx = { "slash:1", "spark" } },
		bubble = { move = "pounce", hits = 4, source = "claw", color = "amber", color2 = "white", fx = { "warp", "slash:5", "sparks:4", "frame" } },
	},
	signature = { "claws kind=scythe el=crystal cut=cross n=5", "cut+glass", "claws kind=scythe el=crystal cut=side" },
}
L.Shatterhorn = {
	recipe = {
		normal = { move = { "gore", "ram" }, hits = 2, reach = 1.2, follow = "recoil", fx = { "thud", "spark" } },
		bubble = { move = "ram", hits = 2, reach = 1.5, roar = true, source = "horn", color = "teal", color2 = "white", fx = { "rail", "spikeBurst", "crack", "sparkles" } },
	},
	signature = { "horns kind=uni el=crystal scale=1.35 | monolith kind=crystal el=crystal n=4", "glass+quake+nova", "horns kind=uni el=crystal" },
}
L.Quartzling = {
	recipe = {
		normal = { move = "headbutt", tempo = 1.35, follow = "shake", fx = { "spark" } },
		bubble = { move = "snap", windup = 1.4, source = "mouth", color = "rose", color2 = "arcane", fx = { "burst", "mist" } },
	},
	signature = { "storm kind=hail el=crystal scale=0.8", "glass+gust", "club kind=skull el=crystal path=punch scale=0.75" },
}
L.Cavernip = {
	recipe = {
		normal = { move = { "dive", "bite" }, hits = 2, tempo = 1.3, follow = "hop", fx = { "bite", "ring" } },
		bubble = { move = "bite", hits = 3, roar = true, source = "mouth", color = "arcane", color2 = "cyan", fx = { "roarWave", "ring", "shock" } },
	},
	signature = { "sonic kind=round el=spirit n=4", "glass+gust", "jaws kind=needle el=spirit from=sky scale=0.85" },
}
L.Druzark = {
	recipe = {
		normal = { move = { "armSwipe", "smash" }, hits = 2, tempo = 0.95, follow = "shake", fx = { "claw", "thud" } },
		bubble = { move = "smash", rear = 0.4, roar = true, source = "front", color = "arcane", color2 = "rose", fx = { "orb", "beam:energy", "burst", "shock" } },
	},
	signature = { "stream el=crystal scale=1.1", "blast+nova", "club kind=fist el=crystal path=punch" },
}
L.Amethron = {
	recipe = {
		normal = { move = { "neckSlam", "headSwing" }, hits = 2, tempo = 0.85, follow = "stomp", fx = { "thud", "star" } },
		bubble = { move = "neckSlam", hits = 2, rear = 0.5, source = "foot", color = "arcane", color2 = "void", fx = { "sigil", "quake", "spikes", "sparkles" } },
	},
	signature = { "spikes kind=crystal pattern=row el=crystal scale=1.25 | spikes kind=crystal pattern=ring el=crystal", "quake+nova+glass", "club kind=anvil el=crystal path=down" },
}
L.Glimdrake = {
	recipe = {
		normal = { move = "wingBuffet", tempo = 1.3, follow = "hop", fx = { "star" } },
		bubble = { move = "dive", source = "wing", color = "rose", color2 = "cyan", fx = { "rainbow", "star" } },
	},
	signature = { "wave el=crystal scale=0.8", "bloom+gust", "pack kind=bird el=crystal n=1 scale=0.8" },
}
L.Spectrill = {
	recipe = {
		normal = { move = { "wingBuffet", "wingGust" }, hits = 2, tempo = 1.2, follow = "proud", fx = { "star", "feathers" } },
		bubble = { move = "wingGust", hits = 3, source = "wing", color = "ruby", color2 = "cyan", fx = { "missiles:6", "star", "rainbow" } },
	},
	signature = { "volley kind=feather pose=halo el=crystal n=10", "nova+bloom", "volley kind=blade pose=fan el=crystal n=3" },
}
L.Prismwing = {
	recipe = {
		normal = { move = { "wingBuffet", "rake" }, hits = 2, tempo = 1.15, tilt = 0.15, follow = "proud", fx = { "slash:1", "star" } },
		bubble = { move = "wingGust", rear = 0.3, source = "wing", color = "white", color2 = "arcane", fx = { "rail", "chain", "rainbow", "nova" } },
	},
	signature = { "storm kind=storm el=crystal", "zap+glass", "claws kind=scythe el=crystal cut=up" },
}
L.Iridrax = {
	recipe = {
		normal = { move = { "wingBuffet", "rake", "wingGust" }, hits = 3, tempo = 1.1, roarMid = true, follow = "proud", fx = { "feathers", "slash:1" } },
		bubble = { move = "wingGust", hits = 3, rear = 0.4, roar = true, source = "wing", color = "teal", color2 = "arcane", fx = { "sigil", "missiles:7", "blades:5", "sparkles", "glow" } },
	},
	signature = { "volley kind=feather pose=halo el=feather n=14 scale=1.2 | volley kind=blade pose=orbit el=crystal n=8", "cut+nova+column", "volley kind=feather pose=fan el=feather n=6" },
}
L.Lunapup = {
	recipe = {
		normal = { move = "bite", tempo = 1.3, tilt = 0.15, follow = "hop", fx = { "bite" } },
		bubble = { move = "hop", roar = true, source = "mouth", color = "arc", color2 = "arcane", fx = { "meteor", "star" } },
	},
	signature = { "disc kind=moon el=spirit scale=0.85", "crater+nova", "jaws kind=blade el=spirit scale=0.75" },
}
L.Crescenta = {
	recipe = {
		normal = { move = { "bodySlam", "tailWhip" }, hits = 2, tempo = 1.2, follow = "spinBack", fx = { "slash:1" } },
		bubble = { move = "tailWhip", spin = 1, source = "body", color = "steel", color2 = "arc", fx = { "blades:2", "slash:4", "ring" } },
	},
	signature = { "disc kind=moon el=metal scale=1.2", "cut+gust", "disc kind=crest el=metal scale=0.85" },
}
L.Noctilune = {
	recipe = {
		normal = { move = { "dive", "peck" }, hits = 2, tempo = 1.05, follow = "proud", fx = { "claw", "feathers" } },
		bubble = { move = "dive", jump = 0.8, source = "claw", color = "deep", color2 = "arc", fx = { "frame", "smoke", "warp", "slash:3" } },
	},
	signature = { "dive kind=eagle el=void scale=1.2", "implode+cut", "claws kind=talon el=feather cut=down" },
}
L.Selendrake = {
	recipe = {
		normal = { move = { "wingBuffet", "wingGust", "stomp" }, hits = 3, tempo = 0.9, follow = "proud", fx = { "slash:1", "ring" } },
		bubble = { move = "wingGust", hits = 2, rear = 0.5, roar = true, source = "body", color = "steel", color2 = "water", fx = { "aura", "wave", "splash", "mist" } },
	},
	signature = { "wave el=water scale=1.3 | disc kind=moon el=metal", "crown+gust+cut", "disc kind=moon el=metal scale=0.8" },
}
L.Eclipsar = {
	recipe = {
		normal = { move = { "wingBuffet", "headSwing", "tailWhip" }, hits = 3, roarMid = true, follow = "proud", fx = { "star", "ring" } },
		bubble = { move = "wingGust", hits = 2, jump = 0.5, roar = true, source = "head", color = "shadow", color2 = "sun", fx = { "frame", "suck", "beam:void", "explosion", "glow" } },
	},
	signature = { "disc kind=moon el=void scale=1.3 | disc kind=sun el=sun scale=1.3", "implode+column+blast", "disc kind=moon el=void" },
}
L.Opalisk = {
	recipe = {
		normal = { move = { "strike", "snap" }, hits = 2, tempo = 1.3, follow = "settle", fx = { "jab", "star" } },
		bubble = { move = "pounce", source = "mouth", color = "rose", color2 = "teal", fx = { "warp", "smoke", "burst" } },
	},
	signature = { "whip el=crystal n=2", "splat+nova", "whip el=crystal scale=0.8" },
}
L.Opaline = {
	recipe = {
		normal = { move = { "wingBuffet", "wingBuffet" }, hits = 2, tempo = 1.05, follow = "proud", fx = { "feathers", "ripple:3" } },
		bubble = { move = "wingGust", spin = 2, source = "wing", color = "foam", color2 = "rose", fx = { "spiral", "feathers", "wave", "sparkles" } },
	},
	signature = { "vortex el=feather scale=1.1", "gust+bloom", "volley kind=feather el=feather n=3" },
}
L.Opalgor = {
	recipe = {
		normal = { move = { "stomp", "bodySlam" }, hits = 2, tempo = 0.85, follow = "stomp", fx = { "thud", "dust" } },
		bubble = { move = "bodySlam", hits = 2, rear = 0.5, source = "foot", color = "ember", color2 = "teal", fx = { "quake", "crack", "explosion", "sparkles" } },
	},
	signature = { "fissure el=crystal scale=1.3 | club kind=morning el=crystal path=over", "quake+nova+blast", "club kind=foot el=crystal path=down" },
}
L.Kaleidra = {
	recipe = {
		normal = { move = { "tailWhip", "tailSwing", "gore" }, hits = 3, roarMid = true, follow = "tailFlick", fx = { "slash:1", "star" } },
		bubble = { move = "tailWhip", hits = 3, spin = 1, source = "tail", color = "rose", color2 = "cyan", fx = { "sigil", "rail", "rainbow", "spikeBurst", "nova" } },
	},
	signature = { "spikes kind=crystal pattern=cross el=crystal scale=1.25 | horns kind=pike el=crystal scale=1.2", "glass+nova+cut", "horns kind=pike el=crystal" },
}
L.Starwhelp = {
	recipe = {
		normal = { move = { "tailSwing", "hop" }, hits = 2, tempo = 1.25, follow = "hop", fx = { "star" } },
		bubble = { move = "dive", jump = 0.9, source = "tail", color = "sun", color2 = "deep", fx = { "comet", "star", "ring" } },
	},
	signature = { "meteor kind=star el=sun n=3", "column+gust", "meteor kind=star el=sun n=1 scale=0.8" },
}
L.Cometail = {
	recipe = {
		normal = { move = { "dive", "lunge" }, hits = 2, tempo = 1.35, reach = 1, follow = "spinBack", fx = { "spark", "ring" } },
		bubble = { move = "dive", hits = 2, jump = 1, source = "tail", color = "cyan", color2 = "ember", fx = { "warp", "comet", "burst", "embers" } },
	},
	signature = { "meteor kind=rock el=fire n=1 scale=1.3", "blast+gust", "horns kind=pike el=sun scale=0.9" },
}
L.Constellar = {
	recipe = {
		normal = { move = { "gore", "frontSwipe" }, hits = 2, rear = 0.4, follow = "proud", fx = { "star", "claw" } },
		bubble = { move = "stomp", rear = 0.7, roar = true, source = "horn", color = "deep", color2 = "sun", fx = { "sigil", "chain", "star", "explosion" } },
	},
	signature = { "storm kind=storm el=spirit scale=1.2 | meteor kind=star el=sun n=6", "zap+column+nova", "horns kind=antler el=spirit" },
}
L.Nebulon = {
	recipe = {
		normal = { move = { "armSwipe", "rake", "tailWhip" }, hits = 3, roarMid = true, follow = "roar", fx = { "claw", "star" } },
		bubble = { move = "armSwipe", hits = 2, rear = 0.4, roar = true, source = "front", color = "void", color2 = "rose", fx = { "frame", "suck", "beam:void", "bigRing", "explosion" } },
	},
	signature = { "vortex el=void whirl=1 scale=1.35 | meteor kind=star el=spirit n=5", "implode+blast+nova", "claws kind=paw el=void cut=side" },
}
L.Crystarion = {
	recipe = {
		normal = { move = { "tailSlap", "stomp", "tailWhip", "neckSlam" }, hits = 4, tempo = 0.9, rear = 0.6, roarMid = true, follow = "proud", fx = { "thud", "star" } },
		bubble = { move = "stomp", hits = 3, rear = 1, roar = true, source = "tail", color = "cyan", color2 = "arcane", fx = { "aura", "sigil", "meteor", "spikeBurst", "bigRing", "sparkles" } },
	},
	signature = { "meteor kind=spear el=crystal n=12 scale=1.3 | prison kind=crystal el=crystal scale=1.2", "glass+column+quake", "club kind=morning el=crystal path=down scale=1.1" },
}
L.Emberchick = {
	recipe = {
		normal = { move = "peck", tempo = 1.5, follow = "hop", fx = { "peck" } },
		bubble = { move = "hop", hits = 3, jump = 0.4, source = "foot", color = "ember", color2 = "fire", fx = { "embers", "ring" } },
	},
	signature = { "disc kind=ball el=fire scale=0.75", "blast+gust", "jaws kind=beak el=fire scale=0.7" },
}
L.Cindercub = {
	recipe = {
		normal = { move = "frontSwipe", tempo = 1.35, follow = "hop", fx = { "claw" } },
		bubble = { move = "pounce", source = "claw", color = "ember", color2 = "arcane", fx = { "embers", "burst" } },
	},
	signature = { "disc kind=ball el=fire roll=1 scale=0.9", "blast+bloom", "claws kind=paw el=fire scale=0.8" },
}
L.Flamling = {
	recipe = {
		normal = { move = "bite", tempo = 1.25, follow = "recoil", fx = { "flames" } },
		bubble = { move = "snap", windup = 1.5, power = 1.3, source = "mouth", color = "fire", color2 = "ember", fx = { "breath:fire" } },
	},
	signature = { "stream el=fire scale=0.9", "blast+gust", "jaws kind=rex el=fire scale=0.7" },
}
L.Sparkdrake = {
	recipe = {
		normal = { move = "armSwipe", tempo = 1.4, follow = "hop", fx = { "spark" } },
		bubble = { move = "armSwipe", hits = 2, source = "claw", color = "volt", color2 = "ruby", fx = { "burst", "sparks:3" } },
	},
	signature = { "storm kind=storm el=storm scale=0.8", "zap+blast", "claws kind=paw el=storm scale=0.75" },
}
L.Lanternis = {
	recipe = {
		normal = { move = { "bodySlam", "headSwing" }, hits = 2, tempo = 1.1, follow = "proud", fx = { "thud", "star" } },
		bubble = { move = "wingGust", source = "body", color = "ruby", color2 = "gold", fx = { "orb", "missiles:5", "star" } },
	},
	signature = { "volley kind=shell pose=lift el=fire n=7", "blast+column", "disc kind=sun el=fire scale=0.75" },
}
L.Torchback = {
	recipe = {
		normal = { move = { "tailSwing", "bodySlam" }, hits = 2, tempo = 1.05, follow = "tailFlick", fx = { "flames", "thud" } },
		bubble = { move = "stomp", source = "back", color = "gold", color2 = "fire", fx = { "embers", "flames", "crack" } },
	},
	signature = { "fissure el=fire scale=0.95", "blast+crater", "club kind=log el=fire path=over scale=0.85" },
}
L.Stokehorn = {
	recipe = {
		normal = { move = { "ram", "gore" }, hits = 2, reach = 1, follow = "stomp", fx = { "thud", "spark" } },
		bubble = { move = "ram", hits = 3, reach = 1.3, source = "front", color = "ember", color2 = "steel", fx = { "smoke", "warp", "explosion", "mist" } },
	},
	signature = { "horns kind=bull el=metal n=3 scale=1.1", "blast+glass", "horns kind=bull el=metal" },
}
L.Pyrostrix = {
	recipe = {
		normal = { move = { "kick", "pounce" }, hits = 2, tempo = 1.2, jump = 0.5, follow = "hop", fx = { "flames", "claw" } },
		bubble = { move = "kick", hits = 3, spin = 1, source = "foot", color = "rose", color2 = "ember", fx = { "spiral", "flames", "slash:3", "explosion" } },
	},
	signature = { "vortex el=fire travels=1 scale=1.15 | claws kind=talon el=fire cut=up n=2", "blast+gust+cut", "claws kind=talon el=fire cut=up" },
}
L.Ashling = {
	recipe = {
		normal = { move = "wingBuffet", tempo = 1.4, follow = "settle", fx = { "dust" } },
		bubble = { move = "wingGust", spin = 1, source = "wing", color = "rock", color2 = "ember", fx = { "smoke", "burst" } },
	},
	signature = { "vortex el=sand scale=0.75", "gust+blast", "storm kind=rain el=sand scale=0.6" },
}
L.Sootling = {
	recipe = {
		normal = { move = "ram", tempo = 1.25, follow = "recoil", fx = { "thud" } },
		bubble = { move = "bodySlam", hits = 2, jump = 0.5, source = "body", color = "shadow", color2 = "ember", fx = { "dust", "embers" } },
	},
	signature = { "disc kind=ball el=lava scale=0.85", "crater+blast", "club kind=skull el=lava path=punch scale=0.75" },
}
L.Smokrill = {
	recipe = {
		normal = { move = { "strike", "bite" }, hits = 2, tempo = 1.15, tilt = 0.25, follow = "shake", fx = { "bite", "dust" } },
		bubble = { move = "coil", source = "mouth", color = "shadow", color2 = "white", fx = { "smoke", "suck", "bite" } },
	},
	signature = { "coil kind=eel el=gas", "implode+bite", "jaws kind=needle el=void scale=0.9" },
}
L.Cinderbeak = {
	recipe = {
		normal = { move = { "dive", "bite" }, hits = 2, tempo = 1.2, follow = "proud", fx = { "bite", "feathers" } },
		bubble = { move = "dive", hits = 3, jump = 0.8, source = "claw", color = "crimson", color2 = "ember", fx = { "tracer", "slash:3", "embers" } },
	},
	signature = { "dive kind=eagle el=fire n=3 scale=0.75", "cut+blast", "jaws kind=beak el=fire from=sky scale=0.85" },
}
L.Cindermaw = {
	recipe = {
		normal = { move = { "clamp", "shakeBite" }, hits = 2, reach = 0.7, follow = "shake", fx = { "bite", "flames" } },
		bubble = { move = "clamp", hits = 2, roar = true, source = "mouth", color = "lava", color2 = "shadow", fx = { "suck", "bite", "breath:fire", "smoke" } },
	},
	signature = { "jaws kind=rex el=lava from=ground scale=1.2", "bite+blast", "jaws kind=rex el=lava tear=0.2" },
}
L.Pompeior = {
	recipe = {
		normal = { move = { "rake", "frontSwipe" }, hits = 2, tempo = 1.1, follow = "settle", fx = { "claw", "dust" } },
		bubble = { move = "pounce", roar = true, source = "body", color = "rock", color2 = "lava", fx = { "glow", "crack", "burst", "smoke" } },
	},
	signature = { "volley kind=rock pose=orbit el=lava n=8", "glass+blast", "claws kind=talon el=lava cut=side" },
}
L.Fumadrake = {
	recipe = {
		normal = { move = { "frontSwipe", "stomp" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "dust", "thud" } },
		bubble = { move = "stomp", hits = 2, rear = 0.4, source = "back", color = "rock", color2 = "fire", fx = { "smoke", "meteor", "explosion", "embers" } },
	},
	signature = { "meteor kind=rock el=lava n=4", "crater+blast", "club kind=fist el=lava path=sweep" },
}
L.Phoenash = {
	recipe = {
		normal = { move = { "tailWhip", "wingBuffet", "peck" }, hits = 3, tempo = 1.1, follow = "proud", fx = { "feathers", "flames" } },
		bubble = { move = "wingGust", jump = 1, roar = true, source = "body", color = "fire", color2 = "gold", fx = { "aura", "burst", "feathers", "explosion" } },
	},
	signature = { "dive kind=eagle el=fire scale=1.35 | volley kind=feather pose=halo el=fire n=10", "blast+column+gust", "whip el=fire scale=0.9" },
}
L.Grimsoot = {
	recipe = {
		normal = { move = { "armSwipe", "rake", "armSwipe" }, hits = 3, tempo = 0.95, twist = 0.2, follow = "settle", fx = { "slash:1", "dust" } },
		bubble = { move = "armSwipe", hits = 2, spin = 1, source = "claw", color = "shadow", color2 = "fire", fx = { "warp", "smoke", "slash:4", "embers" } },
	},
	signature = { "claws kind=scythe el=void cut=side scale=1.35 | portal kind=hand el=fire", "cut+implode", "claws kind=scythe el=void cut=down" },
}
L.Magmalet = {
	recipe = {
		normal = { move = "rake", tempo = 1.4, follow = "settle", fx = { "slash:1" } },
		bubble = { move = "breachBite", jump = 0.6, source = "ground", color = "lava", color2 = "fire", fx = { "dust", "geyser" } },
	},
	signature = { "geyser el=lava n=2 scale=0.85", "crater+blast", "claws kind=talon el=lava scale=0.75" },
}
L.Slagback = {
	recipe = {
		normal = { move = "tailSlap", tempo = 0.95, follow = "tailFlick", fx = { "drop" } },
		bubble = { move = "bodySlam", twist = 0.4, source = "back", color = "rock", color2 = "lava", fx = { "missiles:3", "dust" } },
	},
	signature = { "volley kind=rock pose=lift el=lava n=5 scale=0.9", "crater+splat", "club kind=fluke el=lava path=down scale=0.8" },
}
L.Moltusk = {
	recipe = {
		normal = { move = { "scoop", "gore" }, hits = 2, reach = 0.6, follow = "shake", fx = { "thud", "flames" } },
		bubble = { move = "gore", rear = 0.3, source = "mouth", color = "lava", color2 = "bone", fx = { "breath:fire", "geyser", "splash" } },
	},
	signature = { "storm kind=rain el=lava", "splat+blast", "horns kind=twin el=lava scale=0.9" },
}
L.Calderon = {
	recipe = {
		normal = { move = { "headbutt", "ram" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "thud", "dust" } },
		bubble = { move = "stomp", windup = 1.4, source = "back", color = "moss", color2 = "lava", fx = { "quake", "geyser", "embers" } },
	},
	signature = { "geyser el=lava n=1 scale=1.3", "blast+quake", "club kind=skull el=rock path=down scale=0.9" },
}
L.Fissuron = {
	recipe = {
		normal = { move = { "bite", "rake" }, hits = 2, tempo = 1.15, reach = 0.8, follow = "shake", fx = { "bite", "flames" } },
		bubble = { move = "lunge", hits = 2, reach = 1.4, source = "ground", color = "lava", color2 = "shadow", fx = { "crack", "flames", "spikeBurst", "smoke" } },
	},
	signature = { "fissure el=lava scale=1.15", "crater+cut", "jaws kind=croc el=lava scale=0.9" },
}
L.Basaltor = {
	recipe = {
		normal = { move = { "clamp", "stomp" }, hits = 2, tempo = 0.9, follow = "stomp", fx = { "bite", "thud" } },
		bubble = { move = "stomp", hits = 2, rear = 0.3, source = "foot", color = "shadow", color2 = "fire", fx = { "quake", "spikes", "explosion", "dust" } },
	},
	signature = { "spikes kind=pillar pattern=row el=lava scale=1.1", "quake+blast", "jaws kind=blade el=rock from=ground" },
}
L.Vulkarion = {
	recipe = {
		normal = { move = { "stomp", "stomp", "headbutt" }, hits = 3, tempo = 0.8, rear = 0.4, follow = "stomp", fx = { "thud", "dust" } },
		bubble = { move = "bodySlam", hits = 3, rear = 0.7, roar = true, source = "back", color = "lava", color2 = "rock", fx = { "smoke", "meteor", "quake", "explosion" } },
	},
	signature = { "meteor kind=rock el=lava n=7 scale=1.2 | geyser el=lava n=3", "blast+crater+quake", "club kind=foot el=lava path=down" },
}
L.Moltenarch = {
	recipe = {
		normal = { move = { "tailWhip", "tailWhip", "frontSwipe" }, hits = 3, tempo = 0.95, roarMid = true, follow = "tailFlick", fx = { "slash:1", "flames" } },
		bubble = { move = "tailSlap", hits = 3, rear = 0.4, roar = true, source = "tail", color = "lava", color2 = "ember", fx = { "embers", "crack", "geyser", "shock", "explosion" } },
	},
	signature = { "arms kind=neck el=lava n=8 scale=1.25 | fissure el=lava scale=1.2", "quake+blast+splat", "whip el=lava n=2" },
}
L.Flarelet = {
	recipe = {
		normal = { move = "bodySlam", tempo = 1.3, follow = "hop", fx = { "star" } },
		bubble = { move = "hop", windup = 1.6, source = "body", color = "ember", color2 = "rose", fx = { "glow", "explosion" } },
	},
	signature = { "meteor kind=sun el=fire n=1 scale=0.85", "blast+column", "disc kind=ball el=sun scale=0.65" },
}
L.Snapwing = {
	recipe = {
		normal = { move = "bite", tempo = 1.6, follow = "shake", fx = { "bite" } },
		bubble = { move = "bite", hits = 4, tempo = 1.4, source = "mouth", color = "fire", color2 = "white", fx = { "bite", "sparks:2" } },
	},
	signature = { "jaws kind=blade el=fire n=4 scale=0.75", "bite+blast", "jaws kind=blade el=fire scale=0.75" },
}
L.Blazeglide = {
	recipe = {
		normal = { move = { "tailSwing", "wingBuffet" }, hits = 2, tempo = 1.2, follow = "spinBack", fx = { "slash:1", "flames" } },
		bubble = { move = "dive", jump = 1, source = "body", color = "fire", color2 = "sun", fx = { "warp", "comet", "flames" } },
	},
	signature = { "dive kind=manta el=fire scale=1.2", "blast+gust", "whip el=fire n=2 scale=0.75" },
}
L.Pyrohawk = {
	recipe = {
		normal = { move = { "dive", "rake" }, hits = 2, tempo = 1.35, follow = "proud", fx = { "claw", "flames" } },
		bubble = { move = "dive", tempo = 1.2, jump = 1, source = "claw", color = "crimson", color2 = "sun", fx = { "tracer", "shock", "embers" } },
	},
	signature = { "dive kind=ptero el=fire scale=1.1", "zap+blast", "claws kind=hook el=fire cut=down scale=0.9" },
}
L.Dualflare = {
	recipe = {
		normal = { move = { "tailWhip", "tailWhip" }, hits = 2, twist = 0.2, follow = "tailFlick", fx = { "flames", "slash:1" } },
		bubble = { move = "tailWhip", hits = 2, spin = 1, source = "tail", color = "water", color2 = "fire", fx = { "spiral", "rail", "nova", "embers" } },
	},
	signature = { "drill el=fire scale=1.1", "nova+blast", "claws kind=scythe el=fire cut=cross n=2 scale=0.85" },
}
L.Scorchsail = {
	recipe = {
		normal = { move = { "headSwing", "tailSwing" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "slash:1", "flames" } },
		bubble = { move = "stomp", rear = 0.5, roar = true, source = "back", color = "fire", color2 = "crimson", fx = { "aura", "wave", "flames", "embers" } },
	},
	signature = { "wave el=fire scale=1.15", "blast+gust", "spikes kind=plate pattern=row el=fire n=4" },
}
L.Wyvernox = {
	recipe = {
		normal = { move = { "tailSlap", "tailWhip", "bite" }, hits = 3, tempo = 0.95, follow = "roar", fx = { "thud", "bite" } },
		bubble = { move = "dive", hits = 2, jump = 1, roar = true, source = "mouth", color = "crimson", color2 = "fire", fx = { "warp", "breath:fire", "explosion", "smoke" } },
	},
	signature = { "dive kind=dragon el=fire scale=1.3 | stream el=fire", "blast+quake+cut", "club kind=morning el=metal path=over" },
}
L.Serafyr = {
	recipe = {
		normal = { move = { "coil", "strike", "coil" }, hits = 3, tempo = 1.1, follow = "proud", fx = { "feathers", "flames" } },
		bubble = { move = "coil", hits = 2, jump = 0.5, spin = 1, source = "body", color = "gold", color2 = "ruby", fx = { "aura", "spiral", "flames", "explosion" } },
	},
	signature = { "coil kind=serpent el=fire scale=1.25 | volley kind=feather pose=orbit el=sun n=6", "column+blast", "volley kind=feather el=fire n=6" },
}
L.Helionox = {
	recipe = {
		normal = { move = { "wingGust", "wingBuffet", "dive" }, hits = 3, roarMid = true, follow = "proud", fx = { "flames", "ring" } },
		bubble = { move = "wingGust", hits = 2, jump = 0.6, roar = true, source = "wing", color = "sun", color2 = "lava", fx = { "aura", "suck", "glow", "nova", "explosion" } },
	},
	signature = { "prison kind=crystal el=sun scale=1.3 | stream el=sun scale=1.2", "implode+column+blast", "wave el=fire scale=0.9" },
}
L.Shadefang = {
	recipe = {
		normal = { move = { "bite", "snap" }, hits = 2, tempo = 1.45, reach = 0.8, follow = "settle", fx = { "bite" } },
		bubble = { move = "pounce", hits = 3, source = "mouth", color = "shadow", color2 = "ruby", fx = { "warp", "slash:3", "smoke" } },
	},
	signature = { "pack kind=wolf el=void n=3", "cut+implode", "jaws kind=blade el=void scale=0.85" },
}
L.Glassclaw = {
	recipe = {
		normal = { move = { "rake", "rake" }, hits = 2, tempo = 1.35, tilt = 0.15, follow = "shake", fx = { "claw" } },
		bubble = { move = "rake", hits = 2, source = "claw", color = "rose", color2 = "shadow", fx = { "missiles:4", "slash:2", "sparkles" } },
	},
	signature = { "volley kind=blade pose=fan el=crystal n=8", "glass+cut", "claws kind=hook el=crystal cut=up scale=0.9" },
}
L.Bladeback = {
	recipe = {
		normal = { move = { "bodySlam", "tailWhip" }, hits = 2, twist = 0.3, follow = "stomp", fx = { "slash:1", "spark" } },
		bubble = { move = "tailWhip", hits = 3, spin = 2, source = "back", color = "steel", color2 = "lava", fx = { "blades:3", "sparks:4", "slash:4", "embers" } },
	},
	signature = { "disc kind=saw el=metal scale=1.2", "cut+blast", "spikes kind=plate pattern=fan el=metal n=4" },
}
L.Nightfin = {
	recipe = {
		normal = { move = { "breachBite", "tailSlap" }, hits = 2, tempo = 1.05, follow = "tailFlick", fx = { "bite", "dust" } },
		bubble = { move = "breachBite", jump = 1, source = "mouth", color = "deep", color2 = "cyan", fx = { "frame", "warp", "bite", "splash" } },
	},
	signature = { "jaws kind=shark el=void from=ground scale=1.2", "bite+crater", "jaws kind=shark el=void from=side" },
}
L.Obsidile = {
	recipe = {
		normal = { move = { "snap", "clamp" }, hits = 2, reach = 0.6, tilt = 0.35, follow = "tailFlick", fx = { "bite", "splash" } },
		bubble = { move = "clamp", hits = 2, twist = 0.9, source = "mouth", color = "shadow", color2 = "lava", fx = { "suck", "bite", "spiral", "explosion" } },
	},
	signature = { "jaws kind=croc el=lava spin=20 tear=0.3 scale=1.1", "bite+splat", "jaws kind=croc el=crystal from=side" },
}
L.Vulknight = {
	recipe = {
		normal = { move = { "armSwipe", "ram", "strike" }, hits = 3, reach = 0.8, follow = "proud", fx = { "thud", "spark" } },
		bubble = { move = "ram", reach = 1.6, roar = true, source = "tail", color = "steel", color2 = "fire", fx = { "rail", "warp", "flames", "explosion" } },
	},
	signature = { "horns kind=pike el=fire scale=1.35 | shield kind=plate el=metal", "glass+blast+cut", "shield kind=shell el=metal scale=0.85" },
}
L.Doublemaw = {
	recipe = {
		normal = { move = { "bite", "tailSwing", "bite" }, hits = 3, tempo = 1.05, follow = "shake", fx = { "bite", "flames" } },
		bubble = { move = "bite", hits = 2, spin = 1, roar = true, source = "mouth", color = "fire", color2 = "lava", fx = { "orb", "breath:fire", "geyser", "explosion" } },
	},
	signature = { "jaws kind=rex el=fire from=side n=2 scale=1.15 | geyser el=lava n=3", "bite+blast+splat", "jaws kind=rex el=fire from=side" },
}
L.Blackgate = {
	recipe = {
		normal = { move = { "clamp", "headbutt", "clamp" }, hits = 3, tempo = 0.85, follow = "stomp", fx = { "bite", "thud" } },
		bubble = { move = "clamp", hits = 2, rear = 0.3, source = "mouth", color = "shadow", color2 = "ember", fx = { "frame", "spikes", "shock", "explosion" } },
	},
	signature = { "cage kind=thorns el=metal n=6 scale=1.2 | jaws kind=blade el=metal from=ground", "glass+implode+quake", "cage kind=ribs el=metal n=3" },
}
L.Obsidianth = {
	recipe = {
		normal = { move = { "breachBite", "coil", "tailSlap" }, hits = 3, roarMid = true, follow = "roar", fx = { "splash", "flames" } },
		bubble = { move = "breachBite", hits = 2, jump = 0.9, roar = true, source = "mouth", color = "lava", color2 = "shadow", fx = { "suck", "wave", "geyser", "explosion", "smoke" } },
	},
	signature = { "wave el=lava scale=1.3 | coil kind=serpent el=lava scale=1.15", "crown+blast+quake", "coil kind=eel el=lava scale=0.9" },
}
L.Lambflare = {
	recipe = {
		normal = { move = { "headbutt", "hop" }, hits = 2, tempo = 1.2, follow = "hop", fx = { "thud" } },
		bubble = { move = "ram", roar = true, source = "body", color = "foam", color2 = "fire", fx = { "embers", "burst", "smoke" } },
	},
	signature = { "storm kind=hail el=fire scale=0.85", "blast+bloom", "horns kind=twin el=fire scale=0.75" },
}
L.Capriflam = {
	recipe = {
		normal = { move = { "frontSwipe", "gore" }, hits = 2, tempo = 1.1, rear = 0.3, follow = "proud", fx = { "thud", "flames" } },
		bubble = { move = "stomp", hits = 2, jump = 1, source = "foot", color = "ember", color2 = "bone", fx = { "dust", "quake", "flames" } },
	},
	signature = { "monolith kind=pillar el=lava n=3", "crater+blast", "club kind=hoof el=fire path=punch scale=0.9" },
}
L.Spiralhorn = {
	recipe = {
		normal = { move = { "gore", "strike" }, hits = 2, tempo = 1.25, reach = 0.8, follow = "recoil", fx = { "spark", "flames" } },
		bubble = { move = "gore", reach = 1.6, spin = 2, source = "horn", color = "lava", color2 = "steel", fx = { "spiral", "rail", "sparks:5", "explosion" } },
	},
	signature = { "drill el=lava scale=1.2", "cut+blast", "drill el=metal scale=0.8" },
}
L.Ramgoroth = {
	recipe = {
		normal = { move = { "headbutt", "ram", "headbutt" }, hits = 3, tempo = 0.85, reach = 0.8, follow = "roar", fx = { "thud", "ring" } },
		bubble = { move = "ram", reach = 1.5, rear = 0.5, roar = true, source = "horn", color = "bone", color2 = "lava", fx = { "warp", "shock", "bigRing", "quake" } },
	},
	signature = { "club kind=anvil el=lava path=punch scale=1.35 | sonic kind=spike el=lava n=3", "quake+blast+crater", "club kind=anvil el=rock path=over" },
}
L.Pyrocerion = {
	recipe = {
		normal = { move = { "gore", "headSwing", "trample" }, hits = 3, tempo = 1.05, follow = "proud", fx = { "flames", "leaves" } },
		bubble = { move = "gore", rear = 0.6, roar = true, source = "horn", color = "fire", color2 = "leaf", fx = { "sigil", "flames", "spikes", "embers" } },
	},
	signature = { "horns kind=antler el=fire scale=1.3 | arms kind=root el=fire n=6", "bloom+blast+column", "horns kind=antler el=fire" },
}
L.Cornukhan = {
	recipe = {
		normal = { move = { "tailWhip", "gore", "tailSwing" }, hits = 3, reach = 0.8, roarMid = true, follow = "shake", fx = { "slash:1", "thud" } },
		bubble = { move = "ram", hits = 2, reach = 1.8, roar = true, source = "horn", color = "crimson", color2 = "gold", fx = { "rail", "flames", "frame", "shock", "explosion" } },
	},
	signature = { "horns kind=bull el=lava scale=1.4 | cage kind=thorns el=fire n=8", "blast+quake+cut", "club kind=axe el=metal path=sweep" },
}
L.Infernarch = {
	recipe = {
		normal = { move = { "frontSwipe", "wingBuffet", "bite", "stomp" }, hits = 4, rear = 0.7, roarMid = true, follow = "roar", fx = { "flames", "claw" } },
		bubble = { move = "wingGust", hits = 3, jump = 0.4, rear = 0.7, roar = true, source = "head", color = "fire", color2 = "gold", fx = { "aura", "frame", "meteor", "explosion", "bigRing", "embers" } },
	},
	signature = { "meteor kind=sun el=fire n=1 scale=1.6 | fissure el=lava scale=1.3", "blast+column+quake+crater", "claws kind=paw el=fire cut=cross n=2 scale=1.15" },
}
L.Frostling = {
	recipe = {
		normal = { move = "snap", tempo = 1.3, follow = "hop", fx = { "frost" } },
		bubble = { move = "bodySlam", source = "body", color = "foam", color2 = "ice", fx = { "frost", "ring" } },
	},
	signature = { "disc kind=ball el=snow roll=1 scale=0.95", "crater+nova", "volley kind=rock el=snow n=1 scale=0.8" },
}
L.Snowbun = {
	recipe = {
		normal = { move = { "kick", "kick" }, hits = 2, tempo = 1.25, jump = 0.3, follow = "hop", fx = { "thud", "frost" } },
		bubble = { move = "stomp", jump = 1, source = "foot", color = "foam", color2 = "rose", fx = { "warp", "frost", "ring" } },
	},
	signature = { "club kind=foot el=snow path=down", "crater+gust", "club kind=foot el=snow path=punch scale=0.8" },
}
L.Yetidrake = {
	recipe = {
		normal = { move = { "armSwipe", "armSwipe" }, hits = 2, tempo = 0.95, twist = 0.2, follow = "shake", fx = { "thud", "claw" } },
		bubble = { move = "smash", rear = 0.6, roar = true, source = "claw", color = "ice", color2 = "gold", fx = { "quake", "meteor", "frost", "dust" } },
	},
	signature = { "meteor kind=ice el=ice n=1 scale=1.4", "glass+crater", "claws kind=paw el=snow cut=side" },
}
L.Fenrimor = {
	recipe = {
		normal = { move = { "shakeBite", "pounce", "bite" }, hits = 3, tempo = 1.15, follow = "shake", fx = { "bite", "frost" } },
		bubble = { move = "pounce", hits = 3, roar = true, source = "mouth", color = "frost", color2 = "storm", fx = { "roarWave", "warp", "slash:3", "frost" } },
	},
	signature = { "pack kind=wolf el=snow n=6 surround=1 scale=1.1 | sonic kind=round el=ice n=3", "bite+nova+gust", "jaws kind=blade el=ice from=side" },
}
L.Humfrost = {
	recipe = {
		normal = { move = "peck", tempo = 1.6, follow = "hop", fx = { "jab" } },
		bubble = { move = "peck", hits = 4, tempo = 1.6, source = "mouth", color = "ice", color2 = "venom", fx = { "tracer", "sparks:3" } },
	},
	signature = { "volley kind=icicle pose=orbit el=ice n=8 scale=0.8", "cut+nova", "volley kind=icicle el=ice n=1" },
}
L.Frostmite = {
	recipe = {
		normal = { move = { "gore", "headbutt" }, hits = 2, tempo = 1.1, follow = "settle", fx = { "thud", "spark" } },
		bubble = { move = "ram", windup = 1.3, source = "back", color = "teal", color2 = "frost", fx = { "frost", "missiles:4", "spikeBurst" } },
	},
	signature = { "volley kind=icicle pose=fan el=ice n=9", "nova+glass", "horns kind=twin el=ice scale=0.75" },
}
L.Cranivor = {
	recipe = {
		normal = { move = { "snap", "wingBuffet" }, hits = 2, tempo = 1.25, follow = "proud", fx = { "peck", "feathers" } },
		bubble = { move = "wingGust", hits = 2, source = "wing", color = "frost", color2 = "ruby", fx = { "blades:4", "feathers", "slash:3", "frost" } },
	},
	signature = { "volley kind=blade pose=fan el=ice n=10 scale=1.1", "cut+nova", "jaws kind=beak el=ice" },
}
L.Borealyx = {
	recipe = {
		normal = { move = { "rake", "pounce", "rake" }, hits = 3, tempo = 1.05, follow = "proud", fx = { "claw", "feathers" } },
		bubble = { move = "dive", hits = 2, jump = 1, roar = true, source = "wing", color = "arc", color2 = "gold", fx = { "aura", "feathers", "nova", "mist" } },
	},
	signature = { "vortex el=snow scale=1.25 | dive kind=eagle el=ice", "gust+nova+cut", "claws kind=talon el=ice cut=down" },
}
L.Rimewaddle = {
	recipe = {
		normal = { move = "wingBuffet", tempo = 1.45, follow = "shake", fx = { "push" } },
		bubble = { move = "lunge", reach = 1.5, source = "body", color = "ice", color2 = "white", fx = { "wave", "frost" } },
	},
	signature = { "wave el=snow scale=0.8", "gust+crown", "club kind=fluke el=ice path=sweep scale=0.7" },
}
L.Rimeboar = {
	recipe = {
		normal = { move = { "gore", "ram" }, hits = 2, reach = 0.9, follow = "stomp", fx = { "thud", "frost" } },
		bubble = { move = "ram", reach = 1.4, source = "horn", color = "frost", color2 = "earth", fx = { "dust", "wave", "frost" } },
	},
	signature = { "wave el=snow twin=1", "crater+gust", "horns kind=twin el=ice" },
}
L.Frostlynx = {
	recipe = {
		normal = { move = { "tailWhip", "rake" }, hits = 2, tempo = 1.3, follow = "tailFlick", fx = { "slash:1", "frost" } },
		bubble = { move = "rake", hits = 3, reach = 1, source = "tail", color = "ice", color2 = "steel", fx = { "warp", "slash:4", "frost", "mist" } },
	},
	signature = { "claws kind=scythe el=ice cut=side n=3", "cut+gust", "claws kind=hook el=ice cut=side scale=0.9" },
}
L.Hoarfang = {
	recipe = {
		normal = { move = { "frontSwipe", "rearSwipe" }, hits = 2, tempo = 0.75, rear = 0.6, follow = "settle", fx = { "claw", "frost" } },
		bubble = { move = "rearSwipe", windup = 1.8, power = 1.5, rear = 1, source = "claw", color = "frost", color2 = "storm", fx = { "mist", "frame", "slash:4", "nova" } },
	},
	signature = { "claws kind=paw el=ice cut=down scale=1.4 | storm kind=hail el=snow", "quake+nova+cut", "claws kind=paw el=snow cut=down" },
}
L.Rimelord = {
	recipe = {
		normal = { move = { "gore", "stomp", "trample", "gore" }, hits = 4, tempo = 0.85, rear = 0.4, roarMid = true, follow = "proud", fx = { "thud", "frost" } },
		bubble = { move = "trample", hits = 4, rear = 0.5, roar = true, source = "foot", color = "ice", color2 = "gold", fx = { "aura", "quake", "spikeBurst", "frost", "bigRing" } },
	},
	signature = { "spikes kind=pillar pattern=row el=ice scale=1.3 | horns kind=twin el=ice scale=1.3", "quake+glass+nova", "horns kind=twin el=ice scale=1.1" },
}
L.Glaciling = {
	recipe = {
		normal = { move = "gore", tempo = 1.2, follow = "recoil", fx = { "frost" } },
		bubble = { move = "ram", reach = 1.5, source = "body", color = "ice", color2 = "teal", fx = { "wave", "crack" } },
	},
	signature = { "disc kind=shell el=ice scale=0.85", "glass+crown", "horns kind=uni el=ice scale=0.75" },
}
L.Slidewyrm = {
	recipe = {
		normal = { move = { "tailSlap", "bodySlam" }, hits = 2, tempo = 1.05, follow = "tailFlick", fx = { "thud", "splash" } },
		bubble = { move = "lunge", reach = 1.8, source = "body", color = "arc", color2 = "ice", fx = { "warp", "frost", "wave" } },
	},
	signature = { "pack kind=fish el=ice n=1 scale=1.4", "crown+gust", "club kind=fluke el=water path=down scale=0.85" },
}
L.Crevator = {
	recipe = {
		normal = { move = { "scoop", "smash" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "claw", "dust" } },
		bubble = { move = "smash", hits = 2, rear = 0.5, source = "ground", color = "ice", color2 = "amber", fx = { "crack", "quake", "spikeBurst", "mist" } },
	},
	signature = { "fissure el=ice scale=1.15", "crater+glass", "claws kind=scythe el=ice cut=up scale=0.9" },
}
L.Bergarok = {
	recipe = {
		normal = { move = { "frontSwipe", "stomp", "bodySlam" }, hits = 3, tempo = 0.8, rear = 0.4, follow = "stomp", fx = { "thud", "frost" } },
		bubble = { move = "bodySlam", hits = 2, rear = 0.6, roar = true, source = "back", color = "ice", color2 = "deep", fx = { "crack", "meteor", "quake", "frost" } },
	},
	signature = { "monolith kind=crystal el=ice n=1 scale=1.5 | meteor kind=ice el=ice n=4", "glass+quake+crater", "club kind=fist el=ice path=down" },
}
L.Glacierion = {
	recipe = {
		normal = { move = { "stomp", "bite", "trample" }, hits = 3, tempo = 0.8, rear = 0.3, roarMid = true, follow = "roar", fx = { "thud", "ring" } },
		bubble = { move = "trample", hits = 3, rear = 0.5, roar = true, source = "foot", color = "ice", color2 = "white", fx = { "quake", "wave", "frost", "spikeBurst", "mist" } },
	},
	signature = { "wave el=ice scale=1.35 own=1 | jaws kind=sabre el=ice scale=1.2", "quake+nova+glass", "jaws kind=sabre el=ice from=side" },
}
L.Abyssling = {
	recipe = {
		normal = { move = { "snap", "headSwing" }, hits = 2, tempo = 1.1, follow = "settle", fx = { "star", "bite" } },
		bubble = { move = "clamp", source = "head", color = "deep", color2 = "cyan", fx = { "frame", "glow", "bite" } },
	},
	signature = { "jaws kind=needle el=void from=ground", "implode+bite", "meteor kind=star el=water n=1 scale=0.7" },
}
L.Coralwyrm = {
	recipe = {
		normal = { move = { "flipperSlap", "tailSlap" }, hits = 2, tempo = 1.05, follow = "tailFlick", fx = { "splash", "bubbles" } },
		bubble = { move = "bite", hits = 2, roar = true, source = "mouth", color = "water", color2 = "ruby", fx = { "roarWave", "bubbles", "wave", "splash" } },
	},
	signature = { "bubble el=water scale=1.15", "crown+gust", "club kind=fluke el=water path=punch scale=0.95" },
}
L.Veilwing = {
	recipe = {
		normal = { move = { "wingBuffet", "tailWhip" }, hits = 2, tempo = 1.15, tilt = 0.15, follow = "proud", fx = { "ripple:3", "frost" } },
		bubble = { move = "wingGust", spin = 1, source = "wing", color = "rose", color2 = "ice", fx = { "spiral", "frost", "burst", "mist" } },
	},
	signature = { "coil kind=vine el=ice", "nova+implode", "whip el=ice scale=0.85" },
}
L.Narwyrm = {
	recipe = {
		normal = { move = { "gore", "strike", "gore" }, hits = 3, tempo = 1.2, reach = 0.7, follow = "proud", fx = { "jab:3", "splash" } },
		bubble = { move = "breachBite", jump = 1, roar = true, source = "horn", color = "water", color2 = "gold", fx = { "rail", "crack", "geyser", "frost" } },
	},
	signature = { "horns kind=pike el=ice scale=1.4 | geyser el=water n=4", "glass+crown+crater", "horns kind=pike el=ice" },
}
L.Leviafrost = {
	recipe = {
		normal = { move = { "bodySlam", "breachBite", "tailSlap" }, hits = 3, tempo = 0.95, roarMid = true, follow = "roar", fx = { "splash", "bite" } },
		bubble = { move = "breachBite", hits = 2, jump = 0.8, roar = true, source = "mouth", color = "deep", color2 = "ice", fx = { "suck", "spiral", "geyser", "frost", "explosion" } },
	},
	signature = { "vortex el=ice whirl=1 scale=1.35 | jaws kind=needle el=water from=ground scale=1.25", "implode+crown+bite", "wave el=water scale=0.95" },
}
L.Auroret = {
	recipe = {
		normal = { move = { "tailSwing", "tailWhip" }, hits = 2, tempo = 1.3, follow = "hop", fx = { "star", "ring" } },
		bubble = { move = "tailWhip", jump = 0.4, source = "tail", color = "toxic", color2 = "arcane", fx = { "missiles:5", "sparkles", "glow" } },
	},
	signature = { "volley kind=quill pose=lift el=spirit n=5", "bloom+nova", "volley kind=quill el=spirit n=2" },
}
L.Ribbonar = {
	recipe = {
		normal = { move = { "tailWhip", "strike" }, hits = 2, tempo = 1.25, follow = "spinBack", fx = { "slash:1", "ripple:3" } },
		bubble = { move = "coil", hits = 2, source = "body", color = "toxic", color2 = "rose", fx = { "spiral", "rail", "suck", "glow" } },
	},
	signature = { "coil kind=vine el=spirit scale=1.15", "implode+cut", "whip el=spirit n=2 scale=0.8" },
}
L.Boreastor = {
	recipe = {
		normal = { move = { "armSwipe", "wingBuffet", "stomp" }, hits = 3, tempo = 1.05, follow = "roar", fx = { "thud", "spark" } },
		bubble = { move = "stomp", hits = 3, roar = true, source = "wing", color = "storm", color2 = "volt", fx = { "aura", "storm", "chain", "shock" } },
	},
	signature = { "storm kind=storm el=storm scale=1.3 | sonic kind=round el=storm n=4", "zap+quake+gust", "sonic kind=hex el=storm n=1" },
}
L.Skystrider = {
	recipe = {
		normal = { move = { "stomp", "kick", "stomp" }, hits = 3, tempo = 0.95, rear = 0.6, follow = "proud", fx = { "ring", "star" } },
		bubble = { move = "trample", hits = 4, jump = 0.7, source = "foot", color = "arc", color2 = "rose", fx = { "aura", "sigil", "star", "nova" } },
	},
	signature = { "monolith kind=pillar el=spirit n=6 scale=1.2 | meteor kind=star el=spirit n=4", "column+nova+quake", "club kind=hoof el=spirit path=down" },
}
L.Auroravel = {
	recipe = {
		normal = { move = { "tailSlap", "tailWhip", "wingBuffet" }, hits = 3, tempo = 0.95, roarMid = true, follow = "proud", fx = { "ring", "star" } },
		bubble = { move = "wingGust", hits = 3, jump = 0.6, roar = true, source = "mouth", color = "toxic", color2 = "arcane", fx = { "aura", "roarWave", "wave", "blades:6", "glow" } },
	},
	signature = { "sonic kind=notes el=spirit n=7 scale=1.2 | wave el=spirit scale=1.3 twin=1", "column+cut+nova", "club kind=fluke el=spirit path=sweep" },
}
L.Glaciakhan = {
	recipe = {
		normal = { move = { "strike", "armSwipe", "tailSlap", "bite" }, hits = 4, reach = 0.8, roarMid = true, follow = "proud", fx = { "jab:3", "frost" } },
		bubble = { move = "strike", hits = 3, rear = 0.7, roar = true, source = "claw", color = "ice", color2 = "cyan", fx = { "frame", "aura", "frost", "spikeBurst", "nova", "bigRing" } },
	},
	signature = { "prison kind=crystal el=ice scale=1.4 | horns kind=tri el=ice scale=1.3", "glass+nova+quake+column", "horns kind=tri el=ice" },
}
L.Gravitor = {
	recipe = {
		normal = { move = { "armSwipe", "tailWhip", "rake" }, hits = 3, roarMid = true, twist = 0.2, follow = "roar", fx = { "claw", "ring" } },
		bubble = { move = "armSwipe", hits = 3, jump = 0.4, rear = 0.5, roar = true, source = "front", color = "void", color2 = "ember", fx = { "aura", "suck", "sigil", "beam:void", "bigRing", "explosion" } },
	},
	signature = { "disc kind=ball el=void scale=1.6 | vortex el=void whirl=1 own=1 scale=1.4", "implode+column+quake", "disc kind=saw el=void" },
}
L.Solarion = {
	recipe = {
		normal = { move = { "wingBuffet", "strike", "wingBuffet" }, hits = 3, jump = 0.3, roarMid = true, follow = "proud", fx = { "star", "flames" } },
		bubble = { move = "dive", hits = 3, jump = 1, roar = true, source = "body", color = "sun", color2 = "ember", fx = { "aura", "rail", "comet", "explosion", "bigRing", "glow" } },
	},
	signature = { "disc kind=sun el=sun scale=1.6 | meteor kind=sun el=fire n=3", "column+blast+nova", "disc kind=sun el=sun scale=0.85" },
}
L.Perlathan = {
	recipe = {
		normal = { move = { "tailSlap", "breachBite", "flipperSlap" }, hits = 3, roarMid = true, follow = "tailFlick", fx = { "splash", "ring" } },
		bubble = { move = "breachBite", hits = 2, jump = 0.9, roar = true, source = "body", color = "foam", color2 = "rose", fx = { "aura", "orb", "wave", "splash", "bubbles", "rainbow" } },
	},
	signature = { "disc kind=shell el=water scale=1.5 | wave el=water twin=1 own=1 scale=1.3", "crown+nova+gust", "disc kind=ball el=crystal scale=0.9" },
}
L.Chronarch = {
	recipe = {
		normal = { move = { "tailWhip", "frontSwipe", "tailWhip" }, hits = 3, tempo = 1.1, roarMid = true, follow = "settle", fx = { "slash:1", "ring" } },
		bubble = { move = "stomp", hits = 3, rear = 0.6, roar = true, source = "front", color = "sand", color2 = "deep", fx = { "aura", "sigil", "spiral", "frame", "shock", "sparkles" } },
	},
	signature = { "vortex el=sand whirl=1 scale=1.4 | meteor kind=spear el=metal n=12 scale=1.1", "implode+cut+quake", "meteor kind=spear el=metal n=2 scale=0.8" },
}
L.Auroryx = {
	recipe = {
		normal = { move = { "gore", "wingBuffet", "gore" }, hits = 3, rear = 0.3, roarMid = true, follow = "proud", fx = { "star", "slash:1" } },
		bubble = { move = "ram", hits = 2, reach = 1.5, rear = 0.5, roar = true, source = "horn", color = "toxic", color2 = "rose", fx = { "aura", "warp", "rail", "blades:6", "nova", "glow" } },
	},
	signature = { "horns kind=twin el=spirit scale=1.5 | storm kind=storm el=spirit scale=1.3", "column+zap+nova", "horns kind=twin el=spirit" },
}
L.Argusar = {
	recipe = {
		normal = { move = { "tailSwing", "rake", "tailSwing" }, hits = 3, roarMid = true, follow = "proud", fx = { "feathers", "claw" } },
		bubble = { move = "tailWhip", hits = 3, rear = 0.4, roar = true, source = "tail", color = "gold", color2 = "ruby", fx = { "aura", "sigil", "frame", "missiles:7", "beam:laser", "explosion" } },
	},
	signature = { "volley kind=feather pose=halo el=metal n=16 scale=1.3 | stream el=sun scale=1.2", "column+cut+blast", "volley kind=feather pose=fan el=metal n=5" },
}
L.Runegard = {
	recipe = {
		normal = { move = { "smash", "frontSwipe", "smash" }, hits = 3, tempo = 0.85, rear = 0.4, roarMid = true, follow = "stomp", fx = { "thud", "ring" } },
		bubble = { move = "smash", hits = 3, rear = 0.8, roar = true, source = "foot", color = "ruby", color2 = "gold", fx = { "aura", "sigil", "quake", "spikeBurst", "bigRing", "embers" } },
	},
	signature = { "club kind=fist el=lava path=down n=2 scale=1.5 | monolith kind=plate el=rock n=6", "quake+crater+column", "club kind=fist el=rock path=punch" },
}
L.Voltaris = {
	recipe = {
		normal = { move = { "pounce", "snap", "rake" }, hits = 3, tempo = 1.35, reach = 0.8, roarMid = true, follow = "shake", fx = { "spark", "claw" } },
		bubble = { move = "lunge", hits = 4, reach = 1.6, roar = true, source = "body", color = "volt", color2 = "storm", fx = { "aura", "storm", "warp", "chain", "shock", "sparks:5" } },
	},
	signature = { "storm kind=storm el=storm scale=1.5 | pack kind=raptor el=storm n=4 surround=1", "zap+blast+quake", "storm kind=storm el=storm scale=0.7" },
}
L.Stellantler = {
	recipe = {
		normal = { move = { "gore", "trample", "gore" }, hits = 3, tempo = 1.05, rear = 0.4, roarMid = true, follow = "proud", fx = { "star", "ring" } },
		bubble = { move = "gore", hits = 2, rear = 0.7, roar = true, source = "horn", color = "white", color2 = "gold", fx = { "aura", "sigil", "chain", "comet", "star", "glow" } },
	},
	signature = { "horns kind=antler el=sun scale=1.5 | meteor kind=star el=sun n=9 scale=1.1", "column+nova+gust", "horns kind=antler el=sun" },
}
L.Dreadflare = {
	recipe = {
		normal = { move = { "bite", "wingBuffet", "tailSwing" }, hits = 3, roarMid = true, follow = "roar", fx = { "flames", "bite" } },
		bubble = { move = "strike", hits = 3, rear = 0.5, roar = true, source = "mouth", color = "water", color2 = "arcane", fx = { "aura", "frame", "suck", "breath:fire", "explosion", "smoke" } },
	},
	signature = { "stream el=spirit scale=1.5 | portal kind=hand el=void scale=1.3", "blast+implode+quake", "jaws kind=rex el=spirit scale=1.1" },
}
L.Frostvine = {
	recipe = {
		normal = { move = { "wingBuffet", "tailWhip" }, hits = 2, tempo = 1.2, follow = "hop", fx = { "leaves", "frost" } },
		bubble = { move = "wingGust", jump = 0.4, source = "wing", color = "leaf", color2 = "ice", fx = { "leaves", "frost", "spiral" } },
	},
	signature = { "arms kind=vine el=ice n=5", "bloom+nova", "whip el=leaf n=2 scale=0.8" },
}
L.Magmolith = {
	recipe = {
		normal = { move = { "rake", "headbutt" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "claw", "embers" } },
		bubble = { move = "smash", rear = 0.5, roar = true, source = "claw", color = "rock", color2 = "lava", fx = { "crack", "quake", "burst", "embers" } },
	},
	signature = { "monolith kind=pillar el=lava n=4 scale=1.15", "crater+blast", "club kind=skull el=lava path=over scale=0.9" },
}
L.Gemgrove = {
	recipe = {
		normal = { move = { "frontSwipe", "tailSwing" }, hits = 2, tempo = 0.95, follow = "proud", fx = { "leaves", "spark" } },
		bubble = { move = "stomp", rear = 0.6, roar = true, source = "back", color = "foam", color2 = "arcane", fx = { "aura", "leaves", "spikeBurst", "rainbow" } },
	},
	signature = { "spikes kind=crystal pattern=ring el=crystal scale=1.25 | arms kind=root el=leaf n=6", "bloom+glass+nova", "volley kind=thorn el=crystal n=4" },
}
L.Glaciohydra = {
	recipe = {
		normal = { move = { "bite", "snap", "bite" }, hits = 3, tempo = 1.05, tilt = 0.35, roarMid = true, follow = "roar", fx = { "bite", "frost" } },
		bubble = { move = "strike", hits = 4, rear = 0.4, roar = true, source = "mouth", color = "ice", color2 = "gold", fx = { "aura", "breath:frost", "frost", "spikeBurst", "mist" } },
	},
	signature = { "arms kind=neck el=ice n=5 scale=1.3 | storm kind=hail el=ice scale=1.2", "nova+bite+glass", "arms kind=neck el=ice n=2 scale=0.9" },
}
L.Emberbat = {
	recipe = {
		normal = { move = { "dive", "snap" }, hits = 2, tempo = 1.4, follow = "hop", fx = { "bite", "flames" } },
		bubble = { move = "dive", hits = 3, jump = 0.7, source = "wing", color = "ember", color2 = "rose", fx = { "embers", "ring", "slash:3" } },
	},
	signature = { "pack kind=bird el=fire n=5", "blast+glass", "pack kind=bird el=fire n=2 scale=0.8" },
}
L.Jadegeode = {
	recipe = {
		normal = { move = { "ram", "frontSwipe" }, hits = 2, tempo = 0.95, follow = "stomp", fx = { "thud", "star" } },
		bubble = { move = "ram", rear = 0.3, roar = true, source = "front", color = "jungle", color2 = "arcane", fx = { "orb", "crack", "nova", "sparkles" } },
	},
	signature = { "disc kind=ball el=crystal roll=1 scale=1.3", "glass+crater", "disc kind=ball el=crystal scale=0.75" },
}
L.Frosthorn = {
	recipe = {
		normal = { move = { "gore", "stomp" }, hits = 2, tempo = 0.95, reach = 0.8, follow = "recoil", fx = { "thud", "frost" } },
		bubble = { move = "gore", hits = 2, reach = 1.2, rear = 0.5, roar = true, source = "horn", color = "frost", color2 = "arcane", fx = { "warp", "frost", "spikeBurst", "crack" } },
	},
	signature = { "horns kind=twin el=crystal scale=1.4 | spikes kind=crystal pattern=fan el=ice", "glass+quake+nova", "horns kind=twin el=crystal scale=0.95" },
}
L.Prismagma = {
	recipe = {
		normal = { move = { "rake", "wingBuffet", "tailWhip" }, hits = 3, roarMid = true, follow = "proud", fx = { "flames", "star" } },
		bubble = { move = "wingGust", hits = 3, rear = 0.5, roar = true, source = "wing", color = "lava", color2 = "cyan", fx = { "sigil", "rainbow", "beam:laser", "geyser", "explosion" } },
	},
	signature = { "stream el=crystal scale=1.4 | geyser el=lava n=4 scale=1.1", "glass+blast+column", "claws kind=scythe el=crystal cut=cross n=2" },
}
L.Aurorabeak = {
	recipe = {
		normal = { move = { "dive", "peck" }, hits = 2, tempo = 1.3, follow = "proud", fx = { "peck", "feathers" } },
		bubble = { move = "dive", hits = 2, jump = 0.9, source = "claw", color = "toxic", color2 = "ember", fx = { "comet", "feathers", "glow" } },
	},
	signature = { "dive kind=ptero el=spirit scale=1.15", "cut+gust", "jaws kind=beak el=spirit from=sky scale=0.85" },
}
L.Quartzsaw = {
	recipe = {
		normal = { move = { "bodySlam", "tailSwing" }, hits = 2, tempo = 1.1, follow = "stomp", fx = { "slash:1", "spark" } },
		bubble = { move = "bodySlam", hits = 3, spin = 2, source = "back", color = "rose", color2 = "lava", fx = { "blades:4", "sparks:4", "embers", "sparkles" } },
	},
	signature = { "disc kind=saw el=crystal roll=1 scale=1.35", "cut+glass", "spikes kind=plate pattern=row el=crystal n=4" },
}
L.Cryophoenix = {
	recipe = {
		normal = { move = { "wingBuffet", "wingGust" }, hits = 2, tempo = 1.1, follow = "proud", fx = { "feathers", "frost" } },
		bubble = { move = "wingGust", jump = 1, roar = true, source = "body", color = "ice", color2 = "ember", fx = { "aura", "frost", "feathers", "nova" } },
	},
	signature = { "dive kind=eagle el=ice scale=1.4 | volley kind=icicle pose=halo el=ice n=12", "nova+gust+column", "volley kind=feather el=ice n=5" },
}
L.Templekhan = {
	recipe = {
		normal = { move = { "ram", "gore", "stomp" }, hits = 3, rear = 0.4, roarMid = true, follow = "stomp", fx = { "thud", "dust" } },
		bubble = { move = "ram", hits = 2, reach = 1.7, rear = 0.5, roar = true, source = "horn", color = "gold", color2 = "ember", fx = { "aura", "rail", "quake", "flames", "shock" } },
	},
	signature = { "monolith kind=pillar el=sun n=6 scale=1.3 | horns kind=bull el=metal scale=1.35", "quake+crater+blast", "horns kind=bull el=sun n=2" },
}
L.Thornmite = {
	recipe = {
		normal = { move = { "headbutt", "gore" }, hits = 2, tempo = 1.15, follow = "settle", fx = { "thud", "leaves" } },
		bubble = { move = "ram", source = "back", color = "moss", color2 = "frost", fx = { "leaves", "missiles:4", "frost" } },
	},
	signature = { "cage kind=thorns el=ice n=4", "cut+bloom", "spikes kind=thorn pattern=row el=leaf n=3" },
}
L.Opalcrane = {
	recipe = {
		normal = { move = { "peck", "wingBuffet" }, hits = 2, tempo = 1.2, follow = "proud", fx = { "peck", "ripple:3" } },
		bubble = { move = "wingGust", hits = 2, spin = 1, source = "wing", color = "rose", color2 = "teal", fx = { "spiral", "feathers", "rainbow", "star" } },
	},
	signature = { "volley kind=feather pose=orbit el=crystal n=10 scale=1.1", "bloom+cut", "claws kind=talon el=crystal cut=side scale=0.9" },
}
L.Lavafang = {
	recipe = {
		normal = { move = { "shakeBite", "pounce" }, hits = 2, tempo = 1.15, follow = "shake", fx = { "bite", "flames" } },
		bubble = { move = "pounce", hits = 3, rear = 0.3, roar = true, source = "mouth", color = "lava", color2 = "ice", fx = { "roarWave", "flames", "frost", "explosion" } },
	},
	signature = { "pack kind=wolf el=lava n=3 surround=1 scale=1.25 | jaws kind=sabre el=ice scale=1.15", "bite+blast+nova", "jaws kind=sabre el=lava from=side" },
}
L.Moonglacier = {
	recipe = {
		normal = { move = { "wingBuffet", "stomp", "tailSwing" }, hits = 3, tempo = 0.9, rear = 0.4, roarMid = true, follow = "proud", fx = { "ring", "frost" } },
		bubble = { move = "stomp", hits = 2, jump = 0.4, rear = 0.7, roar = true, source = "tail", color = "arc", color2 = "arcane", fx = { "aura", "meteor", "frost", "spikeBurst", "glow" } },
	},
	signature = { "disc kind=moon el=ice scale=1.6 | prison kind=crystal el=crystal scale=1.2", "glass+crater+nova", "disc kind=moon el=ice scale=0.85" },
}
L.XmasDragonGinger = {
	recipe = {
		normal = { move = { "pounce", "rake", "headbutt" }, hits = 3, tempo = 1.25, jump = 0.4, follow = "hop", fx = { "claw", "sparkles" } },
		bubble = { move = "wingGust", hits = 3, jump = 0.6, roar = true, source = "body", color = "amber", color2 = "rose", fx = { "warp", "missiles:4", "star", "sparks:3" } },
	},
	signature = { "meteor kind=cookie el=sun n=6 scale=1.35 | volley kind=gumdrop pose=orbit el=snow n=9 scale=1.1", "splat+bloom+crater", "volley kind=gumdrop pose=fan el=snow n=4" },
}
L.XmasDragonSnow = {
	recipe = {
		normal = { move = { "headSwing", "tailSwing", "bodySlam" }, hits = 3, power = 1.15, follow = "shake", fx = { "thud", "mist" } },
		bubble = { move = "wingBuffet", spin = 1, rear = 0.4, roar = true, source = "wing", color = "frost", color2 = "white", fx = { "aura", "storm", "frost", "mist" } },
	},
	signature = { "vortex el=snow whirl=1 scale=1.4 | volley kind=snowball pose=orbit el=snow n=12 scale=1.2", "gust+nova+crown", "volley kind=snowball pose=lift el=snow n=4" },
}
L.XmasDragonCandy = {
	recipe = {
		normal = { move = { "armSwipe", "tailWhip", "bite" }, hits = 3, reach = 0.9, roarMid = true, follow = "proud", fx = { "slash:1", "star" } },
		bubble = { move = "tailWhip", spin = 2, rear = 0.4, roar = true, source = "tail", color = "ruby", color2 = "white", fx = { "aura", "spiral", "blades:4", "shock", "sparkles" } },
	},
	signature = { "disc kind=mint el=crystal roll=1 n=3 scale=0.85 | volley kind=cane pose=halo el=crystal n=10 scale=1.25", "glass+cut+nova", "disc kind=mint el=crystal roll=1 scale=0.85" },
}
L.XmasDragonIce = {
	recipe = {
		normal = { move = { "gore", "wingBuffet", "tailWhip" }, hits = 3, reach = 0.8, roarMid = true, follow = "proud", fx = { "frost", "spark" } },
		bubble = { move = "ram", hits = 2, jump = 0.3, rear = 0.6, roar = true, source = "horn", color = "ice", color2 = "arc", fx = { "aura", "sigil", "frost", "missiles:6", "nova" } },
	},
	signature = { "disc kind=flake el=ice scale=1.7 | volley kind=icicle pose=fan el=ice n=14 scale=1.2", "glass+nova+column", "disc kind=flake el=ice scale=0.9" },
}
L.XmasDragonKrampus = {
	recipe = {
		normal = { move = { "rake", "bite", "tailWhip" }, hits = 3, rear = 0.3, roarMid = true, twist = 0.2, follow = "roar", fx = { "claw", "flames" } },
		bubble = { move = "strike", hits = 3, jump = 0.4, rear = 0.7, roar = true, source = "mouth", color = "ember", color2 = "ruby", fx = { "aura", "sigil", "breath:fire", "flames", "bigRing", "explosion" } },
	},
	signature = { "meteor kind=bell el=fire n=5 scale=1.5 | coil kind=chain el=metal scale=1.35", "blast+quake+implode", "meteor kind=bell el=fire n=1 scale=0.9" },
}

return { list = L }
