--!strict
--[[
	Animations/Profiles – Bewegungs-Parameter je Bauplan und Sonderfälle je Dino-Id.

	Ein Profil = BASE, überschrieben vom Bauplan (Modell-Attribut "BodyPlan"), dann vom Sonderfall der
	Dino-Id (Attribut "DinoId", sonst "ModelId"), dann von opts.profile beim Aufruf.

	Winkel in Radiant. Hals-/Schwanzwerte sind GESAMT-Winkel über die ganze Kette (Neck..Neck4,
	Tail1..TailN); das Modul verteilt sie auf die vorhandenen Gelenke. So sehen Dinos mit 1 oder 3
	Halsgelenken ähnlich aus.

	gait (Gangart):
	  "biped"       Zweibeiner (Beine abwechselnd, Arme klein gegengleich)
	  "quad"        Vierbeiner (Front*-Gelenke), frontLag = Phasenversatz Vorder- zu Hinterbein derselben Seite
	                (math.pi = Trab/Kreuzgang, math.pi/2 = Passgang-Folge schwerer Tiere)
	  "sprawl"      Spreizbeiner (Krokodile, Echsen): Rumpf schlängelt seitlich
	  "knuckle"     Knöchelgang (Arme als Vorderbeine, gegengleich zum Bein derselben Seite)
	  "hop"         Hüpfen, beide Hinterbeine gleichzeitig (Känguru, Frosch)
	  "fly"         Flügelschlag, Beine angezogen (Flugsaurier, Vögel)
	  "wingWalk"    Vierbeinig auf den gefalteten Flügeln (Quetzalcoatlus): Flügel = Vorderbeine
	  "swim"        Schwimmen; swimStyle "tail" (Schwanz seitlich), "flipper" (Flossen-Flug), "whale" (Schwanz auf/ab)
	  "flipperWalk" Beine hängen an Flossen-Gelenken (Nothosaurus): Flossen schwingen wie Beine
	  "slither"     Schlängeln über Body/Tail-Kette (Titanoboa)
	  "auto"        aus den vorhandenen Gelenken bestimmen

	attack / special / super: Bewegungs-Stil der Kampf-Animationen (siehe Actions.luau, Tabelle STYLES und
	SPECIALS). roarStyle: "roar", "rear" (aufrichten), "chestBeat" (Brust trommeln), "hiss" (Schlange).
]]

local PI = math.pi

local Profiles = {}

export type Profile = { [string]: any }

--- Grundwerte für alle Pläne.
Profiles.BASE = {
	gait = "auto",
	-- Schritt
	stepHz = 1.5, -- Schritte (Zyklen) pro Sekunde ohne Geschwindigkeits-Angabe, Rex-Grösse
	strideK = 4.0, -- Studs pro Zyklus = Hüfthöhe × strideK (fly/swim/slither: Körperlänge × strideK)
	minStepHz = 0.35,
	maxStepHz = 3.2,
	hindSwing = 0.5, -- Oberschenkel vor/zurück
	hindKnee = 0.75, -- Kniebeuge beim Vorschwingen
	footComp = 0.8, -- Fuss gleicht Bein aus (bleibt flach)
	frontSwing = 0.4,
	frontKnee = 0.55,
	frontLag = PI,
	armSwing = 0.15,
	armIdle = 0.04,
	lean = 0, -- Rumpf beim Laufen nach vorn neigen (Knöchelgang)
	-- Rumpf
	bob = 0.04, -- auf/ab, Anteil der Hüfthöhe
	roll = 0.04,
	sway = 0.05, -- Drehen um Y
	pitch = 0.02,
	undulate = 0, -- seitliches Schlängeln des Rumpfs (Spreizbeiner, Schwimmer)
	breathe = 0.012, -- Atmen, Anteil der Hüfthöhe
	shift = 1, -- Gewicht verlagern im Stand
	-- Hals/Kopf
	neckNod = 0.06,
	headNod = 0.06,
	neckIdle = 0.04,
	look = 0.22, -- Umschauen im Stand (Y)
	neckAction = 1, -- Faktor für Halsbewegung in Kampf-Animationen
	headBob = 0, -- Vogel-Kopfnicken beim Laufen (vor/zurück)
	-- Schwanz
	tailWag = 0.2,
	tailWagIdle = 0.1,
	tailLag = 0.8, -- Phasenversatz je Schwanzgelenk
	tailLift = 0.03,
	-- Kiefer (Ruhepose ist schon ~20° offen; negativ = weiter auf)
	jawIdle = 0.04,
	jawBite = 0.45,
	jawRoar = 0.6,
	jawClose = 0.2,
	-- Flügel / Flossen
	airborne = false,
	wingFlapIdle = 0,
	wingIdleHz = 1.0,
	wingFlapWalk = 0.7,
	wingHz = 2.2,
	wingSpread = true, -- Flügel in Kampf-Animationen aufspannen
	swimStyle = "tail",
	flipperAmp = 0.4,
	flipperSplay = 0.6, -- flipperWalk: wie stark die Flossen-Beine seitlich abstehen (0..1)
	hopHeight = 0.2, -- hop: Sprunghöhe, Anteil der Hüfthöhe
	-- Sonstiges
	frontAsArms = false, -- Front*-Gelenke sind Ärmchen (Psittacosaurus läuft zweibeinig)
	rearUp = 0.3, -- 0..1: wie weit sich das Tier aufrichten kann (Roar/Stomp/Rear)
	attack = "bite",
	special = "roarBite",
	super = nil, -- nil = wie special
	roarStyle = "roar",
}

--- Werte je Bauplan (überschreiben BASE).
Profiles.PLANS = {
	BigTheropod = {
		gait = "biped",
		stepHz = 1.25,
		hindSwing = 0.45,
		hindKnee = 0.7,
		armSwing = 0.1,
		bob = 0.035,
		roll = 0.035,
		tailWag = 0.18,
		attack = "bite",
		special = "roarBite",
		rearUp = 0.25,
	},
	Raptor = {
		gait = "biped",
		stepHz = 1.8,
		hindSwing = 0.58,
		hindKnee = 0.95,
		armSwing = 0.18,
		bob = 0.05,
		tailWag = 0.12, -- steife Schwänze
		tailWagIdle = 0.08,
		look = 0.3,
		attack = "pounce",
		special = "leapSlash",
	},
	Ornithopod = {
		gait = "auto", -- vierbeinig, wenn Front*-Gelenke da sind
		stepHz = 1.4,
		frontLag = PI / 2,
		jawClose = 0.08,
		attack = "tailSwing",
		special = "rearStomp",
		rearUp = 0.55,
	},
	Sauropod = {
		gait = "quad",
		stepHz = 0.9,
		strideK = 3.5,
		hindSwing = 0.3,
		hindKnee = 0.3,
		frontSwing = 0.28,
		frontKnee = 0.3,
		frontLag = PI / 2,
		bob = 0.02,
		roll = 0.05,
		sway = 0.03,
		neckNod = 0.03,
		headNod = 0.04,
		neckIdle = 0.04,
		look = 0.16,
		neckAction = 0.6,
		tailWag = 0.16,
		tailWagIdle = 0.08,
		jawBite = 0.3,
		jawRoar = 0.45,
		jawClose = 0.08,
		attack = "stomp",
		special = "rearStomp",
		rearUp = 0.6,
	},
	Ceratopsian = {
		gait = "quad",
		stepHz = 1.35,
		hindSwing = 0.42,
		hindKnee = 0.55,
		frontSwing = 0.38,
		frontKnee = 0.5,
		frontLag = PI / 2,
		look = 0.2,
		tailWag = 0.12,
		jawClose = 0.08,
		attack = "charge",
		special = "chargeRam",
		rearUp = 0.2,
	},
	Armored = {
		gait = "quad",
		stepHz = 1.15,
		hindSwing = 0.34,
		hindKnee = 0.45,
		frontSwing = 0.32,
		frontKnee = 0.45,
		frontLag = PI / 2,
		bob = 0.02,
		roll = 0.05,
		neckNod = 0.04,
		tailWag = 0.22,
		jawClose = 0.08,
		attack = "tailSwing",
		special = "spinTail",
		rearUp = 0.1,
	},
	Sprawler = {
		gait = "sprawl",
		stepHz = 1.25,
		hindSwing = 0.5,
		hindKnee = 0.45,
		frontSwing = 0.5,
		frontKnee = 0.45,
		frontLag = PI,
		bob = 0.02,
		roll = 0.02,
		sway = 0.02,
		undulate = 0.12,
		neckNod = 0.02,
		tailWag = 0.28,
		tailWagIdle = 0.1,
		jawBite = 0.6,
		jawRoar = 0.55,
		attack = "lunge",
		special = "deathRoll",
		rearUp = 0.1,
	},
	Pterosaur = {
		gait = "fly",
		airborne = true,
		strideK = 0.7,
		wingFlapIdle = 0.2,
		wingIdleHz = 1.0,
		wingFlapWalk = 0.7,
		wingHz = 1.8,
		hindSwing = 0.3,
		neckNod = 0.08,
		tailWag = 0.1,
		attack = "peck",
		special = "wingGust",
		rearUp = 0.2,
	},
	Avian = {
		gait = "fly",
		airborne = true,
		strideK = 0.7,
		wingFlapIdle = 0.15,
		wingIdleHz = 1.4,
		wingFlapWalk = 0.65,
		wingHz = 3.0,
		headBob = 0.06,
		tailWag = 0.1,
		attack = "peck",
		special = "wingGust",
	},
	MarineReptile = {
		gait = "swim",
		swimStyle = "tail",
		stepHz = 0.8,
		strideK = 0.6,
		minStepHz = 0.3,
		maxStepHz = 2.0,
		undulate = 0.06,
		tailWag = 0.34,
		tailWagIdle = 0.18,
		tailLag = 0.9,
		flipperAmp = 0.35,
		neckNod = 0.03,
		look = 0.12,
		jawBite = 0.55,
		attack = "lunge",
		special = "breachBite",
		rearUp = 0.3,
	},
	Other = {
		gait = "auto",
	},
}

--- Sonderfälle je Dino-Id (überschreiben den Bauplan). Hinweise aus den Modell-Runden (docs/STAND.md).
Profiles.SPECIALS = {
	Aureon = { groundWingBeat = true, wingFlapIdle = 0.21, wingIdleHz = 0.46, wingSpread = true, headBob = 0.05, roarStyle = "rear", rearUp = 0.38 },
	Malgrath = { groundWingBeat = true, wingFlapIdle = 0.28, wingIdleHz = 0.69, wingSpread = true, tailWagIdle = 0.13, headBob = 0.08, jawIdle = 0.09 },
	-- 18.12.2026 Limited-Dinos (aus Shared.Modules.SpecialFx.PROFILES)
	Phantomraptor = { attack = "pounce", special = "leapSlash" },
	Runenpanzer = { attack = "tailSwing", tailWagIdle = 0.14 },
	-- 18.12.2026 Secret-Ei-Dinos (aus Shared.Modules.SpecialFx.PROFILES)
	Sternschwinge = { wingFlapIdle = 0.6, wingFlapWalk = 0.8, wingIdleHz = 1.3 },
	Solarphoenix = { wingFlapIdle = 0.55, wingFlapWalk = 0.8, wingIdleHz = 1.6 },
	Chronodon = { attack = "tailSwing", tailWagIdle = 0.16 },
	-- Eiszeit-Säuger mit Ornithopod-Plan
	Gigantopithecus = {
		-- Knöchelgang: Arme (ArmUpper) laufen gegengleich zum Bein derselben Seite
		gait = "knuckle",
		stepHz = 1.2,
		hindSwing = 0.4,
		armSwing = 0.42,
		lean = 0.12,
		attack = "smash",
		special = "smash",
		roarStyle = "chestBeat",
		rearUp = 0.4,
	},
	Procoptodon = {
		-- Hüpfen: beide Beine gleichzeitig, Schwanz als Gegengewicht
		gait = "hop",
		stepHz = 1.1,
		strideK = 5.5,
		hindSwing = 0.6,
		hindKnee = 0.8,
		hopHeight = 0.22,
		attack = "kick",
		special = "doubleKick",
		rearUp = 0.5,
	},
	Megatherium = {
		-- Riesenfaultier: langsam, richtet sich zum Brüllen/Angriff auf
		gait = "biped",
		stepHz = 0.8,
		hindSwing = 0.3,
		hindKnee = 0.4,
		armSwing = 0.25,
		attack = "armSwipe",
		special = "rearSwipe",
		roarStyle = "rear",
		rearUp = 1.0,
	},
	Chalicotherium = {
		stepHz = 1.0,
		frontLag = PI / 2,
		attack = "frontSwipe",
		special = "rearSwipe",
		roarStyle = "rear",
		rearUp = 0.8,
	},
	-- Eiszeit-Säuger mit Ceratopsian-/Sauropod-/Armored-Plan
	DireBear = {
		stepHz = 1.2,
		frontLag = PI,
		attack = "frontSwipe",
		special = "rearSwipe",
		roarStyle = "rear",
		rearUp = 1.0,
		jawClose = 0.15,
	},
	Sabertooth = { stepHz = 1.7, frontLag = PI, pitch = 0.04, attack = "pounce", special = "leapSlash", jawRoar = 0.8, jawBite = 0.7, jawClose = 0.15 },
	Direwolf = { stepHz = 1.9, frontLag = PI, pitch = 0.04, attack = "pounce", special = "leapSlash", tailWag = 0.25, jawClose = 0.15 },
	Thylacoleo = { stepHz = 1.8, frontLag = PI, attack = "pounce", special = "leapSlash", jawClose = 0.15 },
	Andrewsarchus = { stepHz = 1.4, frontLag = PI, attack = "bite", special = "roarBite", jawClose = 0.15 },
	Daeodon = { stepHz = 1.5, frontLag = PI, attack = "charge", special = "chargeRam", jawClose = 0.15 },
	WoollyRhino = { stepHz = 1.3, frontLag = PI, attack = "charge", special = "chargeRam" },
	Megaloceros = { stepHz = 1.4, frontLag = PI, attack = "charge", special = "chargeRam", tailWag = 0.05 },
	Mammoth = { attack = "charge", special = "rearStomp", neckNod = 0.04, neckAction = 0.8 },
	Paraceratherium = { neckNod = 0.03 },
	Castoroides = { attack = "bite", special = "tailSlap", jawClose = 0.1 },
	-- Sauropoden: Hals fast senkrecht / langer Hebel -> kaum nicken
	Brachiosaurus = { neckNod = 0.008, neckIdle = 0.012, look = 0.07, neckAction = 0.3 },
	Barosaurus = { neckNod = 0.008, neckIdle = 0.012, look = 0.07, neckAction = 0.3 },
	Mamenchisaurus = { neckNod = 0.012, neckIdle = 0.015, look = 0.09, neckAction = 0.4 },
	Dreadnoughtus = { neckNod = 0.012, neckIdle = 0.015, look = 0.09, neckAction = 0.4 },
	-- Meeresreptilien
	Kronosaurus = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.1, tailWagIdle = 0.05, attack = "shakeBite" },
	Liopleurodon = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.1, tailWagIdle = 0.05, attack = "shakeBite" },
	Plesiosaurus = { swimStyle = "flipper", flipperAmp = 0.5, tailWag = 0.08, tailWagIdle = 0.04, attack = "strike" },
	Elasmosaurus = { swimStyle = "flipper", flipperAmp = 0.5, tailWag = 0.08, tailWagIdle = 0.04, attack = "strike", neckAction = 0.7 },
	Basilosaurus = { swimStyle = "whale", tailWag = 0.3 },
	Megalodon = { attack = "shakeBite", tailWag = 0.38 },
	Nothosaurus = {
		-- Beine hängen an den Flossen-Gelenken: Flossen schwingen wie Spreizbeine
		gait = "flipperWalk",
		stepHz = 1.2,
		hindSwing = 0.45,
		frontSwing = 0.45,
		undulate = 0.12,
		tailWag = 0.26,
		flipperSplay = 0.6,
		attack = "lunge",
		special = "deathRoll",
	},
	-- Flugsaurier / Vögel
	Quetzalcoatlus = {
		-- Steht auf den gefalteten Flügeln (Hände am Boden): kein Flügelschlag im Stand, die Flügel
		-- schwingen beim Laufen wie Vorderbeine.
		gait = "wingWalk",
		airborne = false,
		wingFlapIdle = 0,
		stepHz = 1.0,
		strideK = 3.5,
		frontSwing = 0.32,
		frontLag = PI / 2,
		hindSwing = 0.35,
		hindKnee = 0.5,
		wingSpread = false,
		neckAction = 0.8,
		attack = "peck",
		special = "strike",
	},
	Dodo = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.0, roll = 0.07, headBob = 0.08, wingSpread = false, attack = "peck", special = "pounce" },
	Kairuku = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.2, hindSwing = 0.28, hindKnee = 0.4, roll = 0.14, wingSpread = false, attack = "peck", special = "pounce" },
	-- Sonstige
	Titanoboa = {
		gait = "slither",
		stepHz = 0.7,
		strideK = 0.5,
		undulate = 0.45,
		tailLag = 0.9,
		attack = "strike",
		special = "coilStrike",
		roarStyle = "hiss",
		jawRoar = 0.8,
		jawBite = 0.8,
	},
	Beelzebufo = { gait = "hop", stepHz = 1.2, strideK = 5, hindSwing = 0.55, hindKnee = 0.6, hopHeight = 0.3, attack = "lunge", special = "lunge", tailWag = 0 },
	Psittacosaurus = { gait = "biped", frontAsArms = true, stepHz = 1.7, attack = "bite", special = "tailSwing" },
	-- Kurze, geknickte Beine: kleinere Schritte, damit nichts durch den Bauch schwingt
	Majungasaurus = { hindSwing = 0.36, hindKnee = 0.55 },
	Baryonyx = { hindSwing = 0.36, hindKnee = 0.55 },
	-- Kopfstösser
	Pachycephalosaurus = { attack = "headbutt", special = "headbuttCharge" },
	Stygimoloch = { attack = "headbutt", special = "headbuttCharge" },
	-- Arm-Angriffe
	Iguanodon = { attack = "armSwipe" },
	Plateosaurus = { attack = "armSwipe" },
	Therizinosaurus = { attack = "armSwipe", special = "rearSwipe", rearUp = 0.5 },
	Deinocheirus = { attack = "armSwipe", special = "rearSwipe", rearUp = 0.4 },
	-- Langhals-Spreizbeiner
	Tanystropheus = { attack = "strike", special = "strike", neckAction = 0.7 },

	------------------------------------------------------------------------ Hybride
	-- Quelle: Docstrings in tools/modelgen/hybrids/<Id>.py. Hybrid-Modelle haben eigene Modell-Daten
	-- (DinoId = ModelId = Hybrid-Id), Sonderfälle der Eltern gelten also NICHT automatisch. Hier stehen nur
	-- Hybride mit besonderer Haltung oder klar benannter Waffe; alle anderen laufen mit ihrem Bauplan.
	-- Nur Werte, die Locomotion/Actions lesen (attack = Actions.STYLES, special = SPECIAL_DEFS oder STYLES).

	-- Kopfstösser, Hörner, Rammböcke
	Pachytops = { attack = "headbutt", special = "headbuttCharge" }, -- Bison-Haltung, Kuppel als Rammbock
	Pachyrex = { attack = "headbutt" }, -- "Kopfstoss plus Biss": Spezial bleibt roarBite (BigTheropod)
	Carnoraptor = { attack = "charge" }, -- Rammbock-Haltung, Stierhörner nach vorn
	Triceraptor = { attack = "charge", special = "chargeRam" }, -- Sturmlauf mit gesenkten Horn-Lanzen
	Ankylotops = { attack = "charge" }, -- Horn-Lanzen vor dem Schild; Spezial bleibt spinTail (Keule)
	Dreadnokylus = { attack = "charge" }, -- kurzer waagrechter Hals als Rammbalken

	-- Rex-Kiefer auf Bauplänen mit Schnabel-Werten (jawClose 0.08): zuschnappen wie der T. rex (BASE 0.2)
	Rexatops = { attack = "bite", jawClose = 0.2 }, -- "starker Biss"; Spezial bleibt chargeRam (Stier-Haltung)
	Raptorex = { attack = "bite" }, -- "hoher Biss-Schaden" mit Rex-Schädel
	Pterorex = { attack = "bite", special = "leapSlash" }, -- Sturzflug-Spezial: Greif-Fänge schlagen nach vorn
	Brachirex = {
		-- Brachiosaurus-Hals (fast senkrecht, Kranhaken): kaum nicken; Rex-Kopf beisst
		neckNod = 0.008,
		neckIdle = 0.012,
		look = 0.07,
		neckAction = 0.3,
		attack = "bite",
		jawBite = 0.45,
		jawRoar = 0.6,
		jawClose = 0.2,
	},

	-- Skorpion-Schwänze (über den Rücken gebogen): wenig seitliches Pendeln
	Ankyrex = { attack = "bite", jawClose = 0.2, tailWag = 0.12, tailWagIdle = 0.05 }, -- Keule hoch, Rex-Kiefer
	Saltakylus = { attack = "tailSwing", special = "spinTail", tailWag = 0.1, tailWagIdle = 0.05 }, -- Keule über dem Rücken
	-- Schirm-Giftjäger: Drohhaltung wie eine Kobra (Halsstoss, Zischen mit zitternder Schwanzspitze)
	Dilophoraptor = { attack = "strike", roarStyle = "hiss", tailWag = 0.08, tailWagIdle = 0.05 },

	-- Keulen-/Stachelschwänze
	Ankyraptor = { special = "spinTail" }, -- Raptor mit Keulenschwanz
	Stegorex = { special = "spinTail" }, -- Thagomizer am hoch getragenen Schwanz
	Desmatokylus = { special = "spinTail" }, -- Untertassen-Panzer mit Keule: Keulenhieb statt Todesrolle
	Amargadocus = { attack = "tailSwing" }, -- Diplodocus-Peitschenschwanz

	-- Langhälse
	Mamenchibrachio = {
		-- Kranhals wie Mamenchisaurus: langer Hebel, kleine Hals-Ausschläge; "Fernangriff" = Halsstoss
		neckNod = 0.012,
		neckIdle = 0.015,
		look = 0.09,
		neckAction = 0.4,
		attack = "strike",
	},
	Plateobrachio = {
		-- zweibeinige Giraffe: senkrechter Hals wie Brachiosaurus; Plateosaurus-Daumenkrallen
		neckNod = 0.008,
		neckIdle = 0.012,
		look = 0.07,
		neckAction = 0.3,
		attack = "armSwipe",
	},
	Gallovi = { attack = "peck", neckNod = 0.02, neckIdle = 0.02 }, -- Periskop-Hals, Hakenschnabel

	-- Aufgerichtete Haltung
	Stegotops = {
		-- aufgebäumter Halb-Zweibeiner (Rumpf ~40° schräg, Huf-Vorderbeine in der Luft): richtet sich zum
		-- Brüllen weiter auf, Spezial = aufrichten und mit den Hufen schlagen; Angriff bleibt tailSwing (Thagomizer).
		-- STUDIO-TEST: rearUp kleiner als beim Ornithopod (0.55), weil der Rumpf schon schräg steht und der Schwanz
		-- als Stütze am Boden liegt (beim Aufrichten senkt er sich mit). Schwanz im Boden: rearUp weiter senken.
		roarStyle = "rear",
		special = "rearSwipe",
		rearUp = 0.35,
	},
	Therizorex = { attack = "armSwipe", special = "rearSwipe", rearUp = 0.5 }, -- Sensenklauen wie Therizinosaurus
	Therizitops = { attack = "armSwipe", special = "rearSwipe", rearUp = 0.4 }, -- steht schon ~45° aufrecht
	Baryosaurus = { hindSwing = 0.36, hindKnee = 0.55, attack = "armSwipe" }, -- geduckt wie Baryonyx, Daumen-Enterhaken
	Iguanorex = { attack = "frontSwipe" }, -- Hyänen-Vierbeiner, Daumen-Lanzen an den Vorderbeinen

	-- Knöchelgang
	Deinotheri = {
		-- Läuft auf den Knöcheln der Arme, die hier Front*-Gelenke sind. gait "knuckle" braucht ArmUpper*-Gelenke
		-- und fiele zurück; darum Vierbeiner im Kreuzgang: frontLag π = Arm gegengleich zum Bein derselben Seite
		-- (gleicher Takt wie "knuckle"). Kleine Ellbogen-Beuge, damit die Faust am Boden bleibt.
		-- STUDIO-TEST: FrontLower beugt wie ein Knie nach hinten (beim Knöchelgang des Gigantopithecus nach vorn).
		stepHz = 1.0,
		frontLag = PI,
		frontKnee = 0.2,
		attack = "frontSwipe",
		special = "rearSwipe",
		roarStyle = "rear",
	},

	-- Aufrechte Vierbeiner mit Bauplan Sprawler: die Hinterbeine hängen senkrecht (Rex-Säulenbeine). "sprawl"
	-- würde den Rumpf schlängeln und bei K.O. nur ¼ der hohen Hüfte absenken (Rumpf bliebe in der Luft).
	-- STUDIO-TEST: K.O.-Lage (liegt am Boden?).
	Sarcorex = { gait = "quad" }, -- Schubkarren-Haltung: hohe Rex-Beine, Rex-Ärmchen als Vorderbeine
	Postorex = { gait = "quad" }, -- Hyänen-Haltung, aufrechter Vierbeiner

	-- Flieger
	Quetzarex = {
		-- wie Quetzalcoatlus: steht auf den gefalteten Flügeln (Handknöchel am Boden), Flügel = Vorderbeine;
		-- Rex-Schädel beisst, Spezial = Halsstoss aus der Höhe
		gait = "wingWalk",
		airborne = false,
		wingFlapIdle = 0,
		stepHz = 1.0,
		strideK = 3.5,
		frontSwing = 0.32,
		frontLag = PI / 2,
		hindSwing = 0.35,
		hindKnee = 0.5,
		wingSpread = false,
		neckAction = 0.8,
		attack = "bite",
		special = "strike",
	},
	-- Sturzflug (Körper ~20° nach vorn-unten, Flügel nach hinten gezogen): gleitet mit wenig Flügelschlag,
	-- stösst mit der Speer-Schnauze zu. STUDIO-TEST: Flügelschlag-Stärke im Stand/Flug.
	Microspinus = { wingFlapIdle = 0.06, wingFlapWalk = 0.45, attack = "strike" },
	-- Rüttelflug wie ein Kolibri: schneller, kräftiger Flügelschlag auch im Stand. STUDIO-TEST: Frequenz.
	Troodactyl = { wingFlapIdle = 0.35, wingIdleHz = 2.2, wingHz = 2.6 },
	Quetzamosa = { tailWag = 0.3, tailWagIdle = 0.15, tailLag = 0.9 }, -- Schlangenleib schlängelt im Flug
	Tapejaraptor = { attack = "pounce" }, -- Greifvogel-Pose: Sichelkrallen nach vorn
	Raptoryx = { attack = "pounce" }, -- Sprung-Jäger (Velociraptor)
	Archaeonychus = { attack = "pounce" }, -- "Sprung- und Flugangriff": Sprung = Angriff, wingGust = Spezial

	-- Meeresreptilien: Flossen-Flug wie die Plesiosaurier-/Pliosaurier-Eltern
	Kronospinus = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.1, tailWagIdle = 0.05, attack = "shakeBite" },
	Liogiga = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.14, tailWagIdle = 0.06, attack = "shakeBite" },
	Plesiorex = {
		-- Schwanenhals fast senkrecht, Rex-Kopf beisst von oben ("Fernbiss"), Stummelschwanz
		swimStyle = "flipper",
		flipperAmp = 0.5,
		tailWag = 0.08,
		tailWagIdle = 0.04,
		neckIdle = 0.02,
		neckAction = 0.7,
		attack = "strike",
	},
	Tanyplesio = {
		-- Periskop-Hals senkrecht: kleine Hals-Ausschläge im Stand, Halsstoss ("Fernangriff")
		swimStyle = "flipper",
		flipperAmp = 0.5,
		tailWag = 0.14,
		tailWagIdle = 0.06,
		neckIdle = 0.015,
		look = 0.09,
		neckAction = 0.7,
		attack = "strike",
	},

	-- Hybride 51-100 (14.12.2026): Gelenke wie beim Säuger-/Sonder-Elternteil, darum dessen Werte übernommen
	-- (Gelenk-Gruppen mit tools/modelgen verglichen). Alle anderen laufen mit ihrem Bauplan.
	-- STUDIO-TEST: Haltung beim Aufrichten (rearUp) und Gangart im Play-Test ansehen.
	Apatotherium = {
		-- Riesenfaultier mit Apato-Hals: langsam, richtet sich auf; langer Hals nickt wenig
		gait = "biped",
		stepHz = 0.8,
		hindSwing = 0.3,
		hindKnee = 0.4,
		armSwing = 0.25,
		attack = "armSwipe",
		special = "rearSwipe",
		roarStyle = "rear",
		rearUp = 0.7,
		neckNod = 0.012,
		neckIdle = 0.015,
		neckAction = 0.4,
	},
	Doeditherium = {
		-- Panzer-Faultier mit Keulenschwanz: Krallenhieb, Spezial = Keulenschlag
		gait = "biped",
		stepHz = 0.8,
		hindSwing = 0.3,
		hindKnee = 0.4,
		armSwing = 0.25,
		attack = "armSwipe",
		special = "spinTail",
		roarStyle = "rear",
		rearUp = 0.6,
	},
	Stygipithecus = {
		-- Knöchelgang wie Gigantopithecus, Kuppel-Kopfstoss als Spezial
		gait = "knuckle",
		stepHz = 1.2,
		hindSwing = 0.4,
		armSwing = 0.42,
		lean = 0.12,
		attack = "smash",
		special = "headbuttCharge",
		roarStyle = "chestBeat",
		rearUp = 0.4,
	},
	Procopithecus = {
		-- hüpft wie Procoptodon, boxt mit den Affenarmen
		gait = "hop",
		stepHz = 1.1,
		strideK = 5.5,
		hindSwing = 0.6,
		hindKnee = 0.8,
		hopHeight = 0.22,
		attack = "smash",
		special = "doubleKick",
		roarStyle = "chestBeat",
		rearUp = 0.5,
	},
	Eocoptodon = {
		-- Känguru mit Raptor-Kopf: hüpft schneller als Procoptodon
		gait = "hop",
		stepHz = 1.3,
		strideK = 5.5,
		hindSwing = 0.6,
		hindKnee = 0.8,
		hopHeight = 0.22,
		attack = "kick",
		special = "doubleKick",
		rearUp = 0.5,
	},
	Ouranotherium = { stepHz = 1.0, frontLag = PI / 2, attack = "frontSwipe", special = "rearSwipe", roarStyle = "rear", rearUp = 0.8 }, -- wie Chalicotherium
	Mapusarchus = { stepHz = 1.4, frontLag = PI, attack = "bite", special = "roarBite", jawClose = 0.15 }, -- wie Andrewsarchus
	Pachyrhinodon = { stepHz = 1.5, frontLag = PI, attack = "charge", special = "chargeRam", jawClose = 0.15 }, -- wie Daeodon
	Woollyrhinosaurus = { stepHz = 1.3, frontLag = PI, attack = "charge", special = "chargeRam" }, -- wie WoollyRhino
	Kosmoceros = { stepHz = 1.4, frontLag = PI, attack = "charge", special = "chargeRam", tailWag = 0.05 }, -- wie Megaloceros
	Saberdon = { stepHz = 1.7, frontLag = PI, pitch = 0.04, attack = "pounce", special = "leapSlash", jawRoar = 0.8, jawBite = 0.7, jawClose = 0.15, tailWag = 0.3 }, -- Säbelkatze, Hai-Schwanz pendelt
	Allowolf = { stepHz = 1.9, frontLag = PI, pitch = 0.04, attack = "bite", special = "leapSlash", tailWag = 0.25, jawClose = 0.2 }, -- Wolf mit Allo-Kiefer
	Acrobear = { stepHz = 1.2, frontLag = PI, attack = "frontSwipe", special = "rearSwipe", roarStyle = "rear", rearUp = 1.0, jawClose = 0.15 }, -- wie DireBear
	Nodocastor = { attack = "bite", special = "tailSlap", jawClose = 0.1 }, -- wie Castoroides
	Brontomammoth = { attack = "charge", special = "rearStomp", neckNod = 0.04, neckAction = 0.8 }, -- wie Mammoth
	Argentitherium = { neckNod = 0.03 }, -- wie Paraceratherium
	Baroboa = { neckNod = 0.008, neckIdle = 0.012, look = 0.07, neckAction = 0.5, attack = "strike", roarStyle = "hiss" }, -- Barosaurus-Hals, Schlangenkopf stösst zu
	Elasmoboa = {
		-- Boa mit Flossen (Bauplan Other, keine Beine): schwimmt mit Flossen-Flug, Schlangenleib schlängelt mit
		swimStyle = "flipper",
		flipperAmp = 0.5,
		tailWag = 0.3,
		tailWagIdle = 0.12,
		tailLag = 0.9,
		neckAction = 0.7,
		attack = "strike",
		special = "coilStrike",
		roarStyle = "hiss",
		jawRoar = 0.8,
		jawBite = 0.8,
	},
	Elasmorhynchus = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.08, tailWagIdle = 0.04, attack = "strike", neckAction = 0.7 }, -- Flügel an den Vorderflossen schlagen mit
	Basilodon = { swimStyle = "whale", tailWag = 0.3, attack = "shakeBite" }, -- Wal-Leib, Hai-Biss
	Majungabufo = { gait = "hop", stepHz = 1.2, strideK = 5, hindSwing = 0.55, hindKnee = 0.6, hopHeight = 0.3, attack = "bite", special = "lunge", tailWag = 0 }, -- Frosch-Sprünge
	Dodoraptor = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.2, roll = 0.07, headBob = 0.08, wingSpread = false, attack = "peck", special = "pounce" }, -- wie Dodo, flinker
	Psittadodo = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.0, roll = 0.07, headBob = 0.08, wingSpread = false, attack = "peck", special = "pounce" }, -- wie Dodo
	Nothoruku = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.2, hindSwing = 0.28, hindKnee = 0.4, roll = 0.14, wingSpread = false, attack = "peck", special = "pounce" }, -- wie Kairuku

	-- Hybride 101-150 (19.12.2026): Werte vom Elternteil mit denselben Gelenken; alle anderen laufen mit ihrem Bauplan.
	-- STUDIO-TEST: Gangart und Aufrichten (rearUp) im Play-Test ansehen.
	Archaeotops = { gait = "quad", airborne = false, wingFlapIdle = 0.05, stepHz = 1.7, frontLag = PI, wingSpread = false, attack = "charge", special = "leapSlash" }, -- Greif: vier Beine, Flügel angelegt
	Giganokairuku = { gait = "biped", airborne = false, wingFlapIdle = 0.05, stepHz = 2.0, hindSwing = 0.28, hindKnee = 0.4, roll = 0.14, wingSpread = false, attack = "bite", special = "pounce", jawClose = 0.2 }, -- watschelt wie Kairuku
	Quetzarchus = {
		-- wie Quetzalcoatlus: geht auf den gefalteten Flügeln, Raubkopf beisst
		gait = "wingWalk",
		airborne = false,
		wingFlapIdle = 0,
		stepHz = 1.0,
		strideK = 3.5,
		frontSwing = 0.32,
		frontLag = PI / 2,
		hindSwing = 0.35,
		hindKnee = 0.5,
		wingSpread = false,
		neckAction = 0.8,
		attack = "bite",
		special = "strike",
	},
	Mapupithecus = {
		-- Knöchelgang wie Gigantopithecus
		gait = "knuckle",
		stepHz = 1.2,
		hindSwing = 0.4,
		armSwing = 0.42,
		lean = 0.12,
		attack = "smash",
		special = "smash",
		roarStyle = "chestBeat",
		rearUp = 0.4,
	},
	Majungodon = {
		-- hüpft wie Procoptodon, boxt mit den Armen
		gait = "hop",
		stepHz = 1.1,
		strideK = 5.5,
		hindSwing = 0.6,
		hindKnee = 0.8,
		hopHeight = 0.22,
		attack = "armSwipe",
		special = "doubleKick",
		rearUp = 0.5,
	},
	Stegobufo = { gait = "hop", stepHz = 1.2, strideK = 5, hindSwing = 0.55, hindKnee = 0.6, hopHeight = 0.3, attack = "lunge", special = "spinTail", tailWag = 0.05 }, -- Frosch-Sprünge, Stachelschwanz
	Daspletotherium = { stepHz = 1.0, frontLag = PI / 2, attack = "frontSwipe", special = "rearSwipe", roarStyle = "rear", rearUp = 0.8, jawClose = 0.2 }, -- wie Chalicotherium
	Maiabear = { stepHz = 1.2, frontLag = PI, attack = "frontSwipe", special = "rearSwipe", roarStyle = "rear", rearUp = 1.0, jawClose = 0.1 }, -- wie DireBear
	Direnychus = { stepHz = 1.9, frontLag = PI, pitch = 0.04, attack = "pounce", special = "leapSlash", tailWag = 0.25, jawClose = 0.15 }, -- wie Direwolf
	Cryolosaber = { stepHz = 1.7, frontLag = PI, pitch = 0.04, attack = "pounce", special = "leapSlash", jawRoar = 0.8, jawBite = 0.7, jawClose = 0.15 }, -- wie Sabertooth
	Troodosuchus = { gait = "quad", stepHz = 1.8, attack = "bite" }, -- aufrechter Läufer, darum nicht "sprawl"
	Basilocastor = { swimStyle = "whale", tailWag = 0.25, attack = "bite", special = "tailSlap", jawClose = 0.1 }, -- Wal-Leib, Biberschwanz
	Nodopleurodon = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.1, tailWagIdle = 0.05, attack = "shakeBite" },
	Kronokentrus = { swimStyle = "flipper", flipperAmp = 0.55, tailWag = 0.14, tailWagIdle = 0.06, attack = "shakeBite" },
	Tanymorphodon = { neckNod = 0.012, neckIdle = 0.015, neckAction = 0.7, attack = "strike", special = "strike" }, -- Harpunen-Hals
	Barogimoloch = { neckNod = 0.008, neckIdle = 0.012, look = 0.07, neckAction = 0.5, attack = "headbutt", special = "headbuttCharge" }, -- Kuppelkopf am Barosaurus-Hals
	Dreadnorhinus = { attack = "headbutt", special = "chargeRam", neckNod = 0.02 }, -- Rammbock
	Supertorosaurus = { neckNod = 0.008, neckIdle = 0.012, look = 0.07, neckAction = 0.3 },
	Guanlodocus = { neckNod = 0.012, neckIdle = 0.015, attack = "tailSwing" }, -- Peitschenschwanz
	Mamenchiraptor = { neckNod = 0.012, neckIdle = 0.015, look = 0.09, neckAction = 0.4, attack = "strike" },
	Compsobronto = { neckNod = 0.015, neckIdle = 0.015, attack = "strike", neckAction = 0.5 }, -- Langhals auf Raptor-Beinen
	Plesioraptor = { neckNod = 0.015, neckIdle = 0.015, attack = "strike", neckAction = 0.6 },
	Paracerolophus = { neckNod = 0.03 }, -- wie Paraceratherium
	Argentidurus = { neckNod = 0.015, special = "spinTail" }, -- Stachelkeule
	Mussosuchus = { attack = "bite", jawClose = 0.2, stepHz = 1.6 }, -- kurze Beine, grosser Biss
	Carcharosalta = { attack = "bite", jawClose = 0.2 },
	Gigantoplateus = { attack = "armSwipe" }, -- wie Plateosaurus
	Dodocheirus = { attack = "armSwipe", special = "armSwipe", roll = 0.07 }, -- Riesenpranken
	Yangjara = { attack = "bite" },
	Huayarrerasaurus = { special = "spinTail" }, -- Schwanzstacheln
	Torvoplocephalus = { special = "spinTail" }, -- Keulenschwanz
	Desmatoscelis = { attack = "charge" }, -- Schulterstacheln voran
	Iguanalosaurus = { attack = "frontSwipe", jawClose = 0.15 }, -- Daumendolche
	Kosmoceratosaurus = { attack = "bite", special = "chargeRam", jawClose = 0.2 },
	Yutyrhino = { attack = "charge", special = "chargeRam" }, -- Riesenhorn
	Tarbodaeon = { attack = "charge", special = "chargeRam", jawClose = 0.15 }, -- Keiler
	Albertotaurus = { attack = "charge", special = "chargeRam" }, -- Stier
	Gallimammoth = { attack = "charge", special = "chargeRam", neckNod = 0.03 }, -- Stosszähne voran
	Argentonyx = { attack = "pounce" }, -- Krallen voran
}

-- 21.12.2026: Drachen der Drachenwelt (Schlüssel = Modell-Name), Daten in DragonProfiles; 22.12.2026: DragonHybridProfiles
for _, name in { "DragonProfiles", "DragonHybridProfiles" } do
	for id, p in (require :: any)(script.Parent:WaitForChild(name)) do
		(Profiles.SPECIALS :: any)[id] = (Profiles.SPECIALS :: any)[id] or p
	end
end

local function copyInto(dst: Profile, src: { [string]: any }?)
	if src then
		for k, v in src do
			dst[k] = v
		end
	end
end

--- Profil für Bauplan + Dino-Id (+ optionale Überschreibungen).
function Profiles.resolve(plan: string, dinoId: string?, modelId: string?, extra: { [string]: any }?): Profile
	local p: Profile = {}
	copyInto(p, Profiles.BASE)
	copyInto(p, (Profiles.PLANS :: any)[plan] or Profiles.PLANS.Other)
	local special: any = nil
	if dinoId then
		special = (Profiles.SPECIALS :: any)[dinoId]
	end
	if not special and modelId then
		special = (Profiles.SPECIALS :: any)[modelId]
	end
	copyInto(p, special)
	copyInto(p, extra)
	return p
end

return Profiles
