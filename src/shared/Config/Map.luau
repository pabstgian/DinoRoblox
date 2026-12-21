--!strict
--[[
	Map.luau – Bauplan der neuen Map: Main Lobby mit Riesen-Kampfarena (Neubau Phase 2, Stufe A Graubox und Stufe B
	Ausbau 08.12.2026, Map-Polish 09.12.2026).

	Wird NICHT in Config/init.luau eingetragen. Direkt laden:

	    local Map = require(game:GetService("ReplicatedStorage").Shared.Config.Map)

	Aufbau (Referenzbild referenzen/Referenzen/13_Main-Lobby-Arena.webp, Auftrag referenzen/Map-Lobby-Arena_Prompt.md):
	  - EIN Bauplan: Lobby-Platz (Tribüne mit Eier-Shop, 2 Bestenlisten-Tafeln, Zeitalter-Portal in der Mitte,
	    Fusions-Maschine, Park-Portal, Bänke, Glaswand) und direkt davor die Kampfarena (abgesenkt), rundherum
	    Wiese, Wald und Berg-Kulisse.
	  - Dieser Bauplan steht VIERMAL in der Welt: je Zeitalter (Trias, Jura, Kreide, Eiszeit) eine Kopie an einem
	    eigenen Ort (Map.ages[i].origin). Gleiche Masse und Stationen, nur das Theme (Farben) unterscheidet sich.
	  - Das Zeitalter-Portal führt in die Lobby des nächsten Zeitalters. Ob ein Spieler darf, entscheidet die
	    Spiellogik über einen Haken (MapService.setAgeGate). Glückswände, Ebenen, Gang und Zonen I/II/III gibt es
	    nicht mehr (Entscheid 08.12.2026, docs/NEUBAU_ENTSCHEIDE.md).

	Eine Quelle für drei Leser:
	  - MapService (Server) baut daraus graue Klötze in Workspace.MapNeu, nur bei Map.enabled = true.
	  - Code in Server und Client fragt Lage und Masse über Map.getLayout(), Map.getAgeOrigin(...),
	    Map.getArenaOrigin(...) ab, statt Zahlen abzuschreiben.
	  - tools/mapview (Python) liest dieselben Tabellen und rendert die Bilder. Darum stehen in den Daten-Tabellen
	    nur Zahlen, Texte, Tabellen und hex("#RRGGBB"). Abgeleitete Werte rechnet Map.getLayout(). Der Python-Port
	    steht in tools/mapview/layout.py: bei Änderungen an getLayout dort nachziehen.

	Koordinaten (lokal je Zeitalter, Studs): Nullpunkt = Mitte des Lobby-Platzes auf Bodenhöhe. +X = Osten,
	-Z = Norden. Die Lobby liegt im Norden, die Arena im Süden (+Z). Welt = Nullpunkt des Zeitalters + lokal
	(keine Drehung). Blickrichtung `face` in Grad wie CFrame.Angles(0, math.rad(face), 0): 0 = Norden (-Z),
	90 = Westen (-X), 180 = Süden (+Z), -90 = Osten (+X).

	Masse: 1 m ≈ 3,5 Studs (Map.scale). Doku mit Masstabellen: docs/systeme/Map.md.

	Map-Polish 09.12.2026 (Entscheid des Nutzers): Platz grösser (320 × 210 statt 240 × 160), die Regel "Arena
	mindestens 3× Platz-Fläche" fällt weg (Arena bleibt 400 × 310). Fusions-Maschine in der Nordost-Ecke,
	Zeitalter-Portal neu als 3D-Gerüst aus 3 gebogenen Rippen mit schwebender Kugel (Map.ring).

	Eier-Tribüne 09.12.2026 (Auftrag des Nutzers): Die VIP-Loge entfällt. Statt Tribüne mit Eier-Shop steht hinter
	der Platz-Hinterkante eine grosse Stufen-Tribüne (Ring-Ausschnitt, nach oben breiter): 4 Stufen = 4 Zeitalter,
	je 7 Eier aus Config/Eggs.luau (Map.lobby.tribune, Map.eggs, getLayout().tribune).

	Lobby kleiner 10.12.2026 (Auftrag des Nutzers): Platz 260 × 170 statt 320 × 210. Tribüne und Bergmassiv rücken
	um 20 nach Süden mit, Stationen, Spawn, Bänke und Deko enger gesetzt (Map.lobby.plaza, Map.stations).

	Lobby ÷ 1,5 10.12.2026 (Auftrag des Nutzers): Lobby und Eier-Tribüne um den Faktor 1,5 kleiner (Platz 174 × 114,
	Tribüne, Eier, Stationen, Portal, Park-Portal, Bestenlisten, Deko in MapLook/Lobby, Fels nahe der Tribüne in
	MapLook/Land). Die Kampfarena bleibt gleich gross: Ihre Nordkante ist fest (arena.northHalf = 90), die Glaswand
	nur noch so breit wie die Platz-Vorderkante (120), daneben Arena-Mauer (Kanten GlassSideWest/-East).
	Was zum Spieler passt, bleibt: Tritt 1 hoch, Mauerhöhe, Bänke, Prompt-Weiten. Treppen 12 breit, Tritt 1,5 tief,
	damit oben zwischen zwei Treppen ein breiter Absatz bleibt.
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Map = {}

---------------------------------------------------------------------------
-- Schalter
---------------------------------------------------------------------------

--- Hauptschalter. false = MapService baut nichts, die alte Lobby (LobbyService) bleibt allein.
--- true (seit 09.12.2026): LobbyService baut die alte Lobby nicht mehr, MapService baut live (mode "auto").
Map.enabled = true

--- "auto": Steht die alte Lobby (Workspace.<preview.oldLobbyFolder>), baut MapService eine Vorschau daneben
--- (versetzt, Verträge stumm). Sonst baut er live mit aktiven Verträgen.
--- "live": immer live (erst, wenn LobbyService die alte Lobby nicht mehr baut). "preview": immer Vorschau.
Map.mode = "auto"

--- Ordner in Workspace.
Map.folderName = "MapNeu"

--- Vorschau neben der alten Lobby (Studio-Test): alle Zeitalter um `offset` versetzt. Verträge bekommen die
--- Vorsilbe, keine Tags, keine Prompts, Spawns aus. So stört die Vorschau die laufende Lobby nicht.
Map.preview = {
	offset = { -1600, 0, 0 },
	namePrefix = "Vorschau_",
	oldLobbyFolder = "Lobby",
}

---------------------------------------------------------------------------
-- Massstab (für Prüfung und Bilder)
---------------------------------------------------------------------------

Map.scale = {
	--- 1 m in Studs (Auftrag).
	studsPerMeter = 3.5,
	--- Lauftempo für die Wegzeiten in der Doku (Humanoid.WalkSpeed Standard).
	walkSpeed = 16,
	--- Vergleichsfiguren in den Bildern: Avatar (Studs), mittlerer Dino und Riesen-Dino (Meter).
	avatarHeight = 5,
	dinoMediumMeters = 5,
	dinoGiantMeters = 25,
}

---------------------------------------------------------------------------
-- Zeitalter (4 Kopien desselben Bauplans)
---------------------------------------------------------------------------

--[[
	Reihenfolge = Weg durch die Portale. `world` = Welt-ID aus Config/Worlds.luau. `origin` = Weltlage des
	Nullpunkts (Mitte Lobby-Platz) im Live-Betrieb. Die Orte liegen 4000 Studs auseinander (eine Kopie reicht mit
	Berg-Kulisse von z -700 bis +1150), weit weg vom Park (6000, 0, 0) und vom alten Kampf-Ort (0, 900, 9000).
	`theme` = Schlüssel in Map.themes. Das erste Zeitalter ist das Heim-Zeitalter: Sein Spawn trägt den Vertrag
	"LobbySpawn" (Name und Tag).
]]
Map.ages = {
	{ id = "Trias", world = "Trias", name = "Trias", origin = { 0, 0, 0 }, theme = "Trias" },
	{ id = "Jura", world = "Jura", name = "Jura", origin = { 0, 0, -4000 }, theme = "Jura" },
	{ id = "Kreide", world = "Kreide", name = "Kreide", origin = { 0, 0, -8000 }, theme = "Kreide" },
	{ id = "Eiszeit", world = "Eiszeit", name = "Eiszeit", origin = { 0, 0, -12000 }, theme = "Eiszeit" },
}

--- Zeitalter-Portal: Verhalten ohne Haken der Spiellogik (MapService.setAgeGate). false = gesperrt, bis die
--- Spiellogik einen Haken setzt. Das letzte Zeitalter hat kein nächstes: Portal dauerhaft zu (Hinweis lastAge).
Map.agePortal = {
	openWithoutGate = false,
	--- Server-Toleranz (Studs) über maxActivationDistance des Prompts.
	serverDistanceSlack = 12,
	--- Mindestabstand zwischen zwei Reisen eines Spielers (Sekunden).
	cooldownSeconds = 2,
}

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------

--- Map-Farben aus dem Stil-System (Auftrag "Map-Farben und Licht"). Für Stufe B.
Map.palette = {
	grass = hex("#6FD84A"),
	grassDark = hex("#4AAE34"),
	moss = hex("#5FCB3A"),
	rockCool = hex("#8C8F9E"),
	rockCoolDark = hex("#6E7180"),
	rockWarm = hex("#B07A4F"),
	sandstone = hex("#E8C98F"),
	sandstoneDark = hex("#D9B373"),
	water = hex("#39C4FF"),
	foam = hex("#FFFFFF"),
	wood = hex("#A0683A"),
	roof = hex("#E2553B"),
	--- Regel: alles, womit man interagieren kann, hat diesen Akzent, ein leichtes Leuchten und ein schwebendes Schild.
	accent = hex("#FFB627"),
}

--- Graubox (Stufe A): neutrale Teile. Werte aus dem Stil-System (Fels, Grau-Button, Tafel).
Map.blockout = {
	accent = hex("#FFB627"),
	spawn = hex("#FFFFFF"),
	sign = hex("#1F2347"),
	signText = hex("#FFFFFF"),
	glass = hex("#C8F4FF"),
	frame = hex("#6E7180"),
	lamp = hex("#FFE08A"),
	locked = hex("#FF5C7A"),
	line = hex("#FFFFFF"),
	material = "SmoothPlastic",
	--- Schrift der Platzhalter-Schilder (Stil-System: Titel LuckiestGuy, Text FredokaOne).
	titleFont = "LuckiestGuy",
	textFont = "FredokaOne",
}

--[[
	Stations-Farben der Graubox: jede Station eine eigene, klar unterscheidbare Farbe (gleich in allen Zeitaltern).
	Alle Werte aus src/client/UIStyle/Theme.luau (Familien, Buttons, Seltenheiten, Varianten).
]]
Map.stationColors = {
	Shop = hex("#FFC531"), -- Theme.families.economy (gelb): Tribüne mit Eier-Shop
	Leaderboards = hex("#4FC3FF"), -- Theme.buttons.info (blau)
	AgePortal = hex("#B05CFF"), -- Theme.rarities.Epic (violett)
	Lab = hex("#FF5C7A"), -- Theme.families.progress (pink-rot): Fusions-Maschine
	Park = hex("#2BFFB0"), -- Theme.variants.Neon (minze)
	Battle = hex("#FF8A3D"), -- Theme.colors.damage (orange): Kampf-Terminal, Arena-Akzente
	Trade = hex("#8CF03C"), -- Theme.families.social (grün)
	-- VipLounge entfällt seit 09.12.2026 (Eier-Tribüne statt VIP-Loge)
}

--[[
	Themes je Zeitalter (Graubox-Grundfarben, damit man die Kopien auf den Bildern unterscheidet). Stufe B ersetzt
	sie durch echte Materialien. Werte aus Map.palette, Theme und den Bau-Hinweisen der alten Ebenen.
	  ground  Wiese/Boden rundherum      plaza / plazaAlt  Pflaster, Muster-Feld      stone  Mauern, Tribüne
	  rock / snow  Berge, Schneekappen  forest  Wald-Blöcke   sand  Arena-Boden   concrete  Arena-Mauern
	  wood  Holztribünen, Bänke

	Stufe B (08.12.2026), gemeinsame Schlüssel für Lobby, Arena und Land. Materialien sind Enum.Material-NAMEN als
	String (Enum.Material[name]); wer sie liest, setzt einen Ersatzwert (theme.matStone or "Slate"). Farben hex().
	  matGround     Wiese/Boden rundherum (Terrain-tauglich: Grass, LeafyGrass, Ground, Snow ...)
	  matPlaza      Platz-Pflaster          matPlazaAlt  Muster-Feld, Mosaik, Kacheln
	  matStone      Mauern, Tribüne, Sockel  matRock      Fels, Berge, Arena-Aussenwand
	  matSnow       Schneekappen (Kreide: Lava-Kappen)   matWood  Tribünen, Bänke, Holz-Deko
	  matSand       Arena-Boden             matConcrete  Arena-Mauern, Glaswand-Pfosten
	  accent        Akzent (Leuchten, Schilder; überall gleich)   glow  Licht-/Neon-Ton des Zeitalters
	  foliage / foliageAlt  Laub, Nadeln, Wedel (Hauptton, zweiter Ton)   trunk  Baumstämme
	  water         Wasser, Becken           metal        Metall (Rahmen, Maschinen, Masten)

	Map-Polish "Themes stärker trennen" (09.12.2026): Werte geschärft (Trias rot-ocker, Jura sattgrün/moosig,
	Kreide Basalt mit Lava, Eiszeit Schnee/Eis; Arena-Boden je Zeitalter eigenes Material: Sand, Erde, Basalt,
	Schnee). Neue Schlüssel (angehängt, in allen Zeitaltern ausser lava/ice; Leser setzen einen Ersatzwert):
	  sandAlt       zweite Boden-Farbe der Arena (Trias rote Steine, Jura Gras-Flecken, Kreide dunkler Basalt,
	                Eiszeit Eisflächen)
	  ageColor      Leitfarbe des Zeitalters (Banner, Fahnen; gleich wie MapLook/Arena ages.banner)
	  portal        Farbe der Portal-Kugel / des Strudels (blau-Familie, je Zeitalter getönt)
	  portalGlow    Farbe der Leuchtsteine / Runen am Portal
	  lava          nur Kreide: Glut/Lava (Neon)        ice  nur Eiszeit: Eis (Eisflächen, Eiszapfen)
]]
Map.themes = {
	Trias = { -- rötlich-trocken: roter Sandstein, Salzseen, dürre Nadelbäume
		ground = hex("#C98A5A"),
		plaza = hex("#EED9AE"),
		plazaAlt = hex("#C2693F"),
		stone = hex("#B9714A"),
		rock = hex("#9E4A30"),
		snow = hex("#F4E6D0"),
		forest = hex("#7A8A3A"),
		sand = hex("#E8BC86"),
		concrete = hex("#B5795A"),
		wood = hex("#A0683A"),
		matGround = "Ground",
		matPlaza = "Sandstone",
		matPlazaAlt = "Cobblestone",
		matStone = "Sandstone",
		matRock = "Sandstone",
		matSnow = "Salt",
		matWood = "Wood",
		matSand = "Sand",
		matConcrete = "Sandstone",
		accent = hex("#FFB627"),
		glow = hex("#FFD27A"),
		foliage = hex("#8E8A3A"),
		foliageAlt = hex("#B49A42"),
		trunk = hex("#7A4A2C"),
		water = hex("#4FC8C0"),
		metal = hex("#8A6A50"),
		sandAlt = hex("#B4502E"),
		ageColor = hex("#E2553B"),
		portal = hex("#4FB8FF"),
		portalGlow = hex("#FFB24A"),
	},
	Jura = { -- sattgrün: Dschungel, Riesenfarne, türkise Teiche und Wasserfälle
		ground = hex("#4AAE34"),
		plaza = hex("#CDD3C4"),
		plazaAlt = hex("#39C4FF"),
		stone = hex("#7F8F7E"),
		rock = hex("#6B776E"),
		snow = hex("#FFFFFF"),
		forest = hex("#2F7A2A"),
		sand = hex("#8E6E46"),
		concrete = hex("#8C9888"),
		wood = hex("#A0683A"),
		matGround = "LeafyGrass",
		matPlaza = "Cobblestone",
		matPlazaAlt = "Slate",
		matStone = "Slate",
		matRock = "Rock",
		matSnow = "Snow",
		matWood = "Wood",
		matSand = "Ground",
		matConcrete = "Slate",
		accent = hex("#FFB627"),
		glow = hex("#FFE08A"),
		foliage = hex("#2E9A3E"),
		foliageAlt = hex("#6CC24A"),
		trunk = hex("#6B4A2E"),
		water = hex("#39C4FF"),
		metal = hex("#8C8F9E"),
		sandAlt = hex("#5DAE3A"),
		ageColor = hex("#4AAE34"),
		portal = hex("#3FE0D0"),
		portalGlow = hex("#9CFF6A"),
	},
	Kreide = { -- warm-vulkanisch: dunkler Basalt, glühende Lava, Vulkane, Magnolien-Blüten als Kontrast
		ground = hex("#5C6438"),
		plaza = hex("#A8968A"),
		plazaAlt = hex("#FF8A3D"),
		stone = hex("#5A4E4A"),
		rock = hex("#3A302E"),
		snow = hex("#FF8A3D"),
		forest = hex("#5E7A2A"),
		sand = hex("#4C4240"),
		concrete = hex("#5E5250"),
		wood = hex("#8A5530"),
		matGround = "Ground",
		matPlaza = "Cobblestone",
		matPlazaAlt = "Brick",
		matStone = "Basalt",
		matRock = "Basalt",
		matSnow = "CrackedLava",
		matWood = "Wood",
		matSand = "Basalt",
		matConcrete = "Basalt",
		accent = hex("#FFB627"),
		glow = hex("#FF8A3D"),
		foliage = hex("#3F7F2E"),
		foliageAlt = hex("#E8A0C0"),
		trunk = hex("#5A3A28"),
		water = hex("#3AA8B0"),
		metal = hex("#5A4E4A"),
		sandAlt = hex("#2C2422"),
		ageColor = hex("#FF8A3D"),
		portal = hex("#8A7BFF"),
		portalGlow = hex("#FF7A2A"),
		lava = hex("#FF6A1A"),
	},
	Eiszeit = { -- weiss-blau: Schnee, Eis, Gletscher, dunkle Tannen
		ground = hex("#E8F4FF"),
		plaza = hex("#C8F4FF"),
		plazaAlt = hex("#8FE9FF"),
		stone = hex("#8FB8D8"),
		rock = hex("#6E8FB0"),
		snow = hex("#FFFFFF"),
		forest = hex("#2A5A5A"),
		sand = hex("#F2F7FC"),
		concrete = hex("#A6BACB"),
		wood = hex("#7A6A5A"),
		matGround = "Snow",
		matPlaza = "Marble",
		matPlazaAlt = "Ice",
		matStone = "Slate",
		matRock = "Slate",
		matSnow = "Snow",
		matWood = "Wood",
		matSand = "Snow",
		matConcrete = "Concrete",
		accent = hex("#FFB627"),
		glow = hex("#8FE9FF"),
		foliage = hex("#1F4A44"),
		foliageAlt = hex("#2F6A5A"),
		trunk = hex("#4A3A30"),
		water = hex("#8FD8F8"),
		metal = hex("#8FB8D8"),
		sandAlt = hex("#A8DCF4"),
		ageColor = hex("#3FA9FF"),
		portal = hex("#8FE9FF"),
		portalGlow = hex("#E0F8FF"),
		ice = hex("#A8DCF4"),
	},
}

---------------------------------------------------------------------------
-- Lobby (Platz, Tribüne, Mauer, Glaswand)
---------------------------------------------------------------------------

Map.lobby = {
	floorThickness = 4,
	--- Platz: Rechteck um den Nullpunkt (x ±width/2, z ±depth/2). Die vorderen Ecken (Süden, zur Arena) sind um
	--- `frontChamfer` abgeschrägt; die Vorderkante (Breite width - 2 × frontChamfer) ist die Glaswand.
	--- Polish 09.12.2026: 320 × 210 (vorher 240 × 160). Die Glaswand bleibt 180 breit (Abschrägung 70), damit die
	--- Arena ihre Form behält; sie rutscht nur um 25 nach Süden.
	--- Lobby kleiner 10.12.2026 (Auftrag des Nutzers): 260 × 170 (Fläche -32 %). Glaswand bleibt 180 breit
	--- (Abschrägung 40). Eier-Tribüne und Massiv rücken um 20 nach Süden (gleicher Abstand zur Platz-Hinterkante).
	--- Lobby ÷ 1,5 (10.12.2026): 174 × 114, Abschrägung 27 (Glaswand 120 breit, vorher 260 × 170 / 40).
	plaza = { width = 174, depth = 114, frontChamfer = 27 },
	--- Niedrige Steinmauer rundherum (nicht an der Glaswand).
	wall = { height = 4, thickness = 3 },
	--- Unsichtbare Kartengrenze über der Mauer (Spieler bleiben auf Platz und Park-Nische).
	boundary = { height = 40 },
	--- Gemustertes Bodenfeld unter dem Zeitalter-Portal (Kantenlänge, Kachel). Grösser als der runde Portal-Sockel.
	portalField = { size = 56, tile = 10 },
	--[[
		Eier-Tribüne (09.12.2026, ersetzt Tribüne mit Eier-Shop und VIP-Loge): Stufen-Tribüne hinter der
		Platz-Hinterkante, wie ein Ausschnitt aus einem Amphitheater. Alle Stufen-Kanten sind Kreisbögen um `center`
		(Bogen zur Platzmitte), die Seiten laufen strahlenförmig nach aussen: Die Tribüne wird nach oben breiter.
		Stufe 1 (unten) = erstes Zeitalter (Trias), Stufe 4 (oben) = Eiszeit. Die Eier stehen hinten auf jeder Stufe
		(Map.eggs), davor läuft man. Treppen in den zwei Gängen neben dem Spezial-Ei (auch vom Platz auf Stufe 1).
		  center     Mittelpunkt der Bögen { x, z } (auf dem Platz). front = Radius der Vorderkante von Stufe 1
		             (Design B: center.z - front = -119, Vorplatz bis zur Platz-Hinterkante -85; vor dem
		             10.12.2026 -139 und -105)
		  halfAngle  halber Öffnungswinkel (Grad); die Vorder-Ecken der ersten Stufe ragen etwas auf den Platz
		  depths     Tiefe je Stufe (Radius-Zuwachs, unten nach oben). rise = Höhe je Stufe (Stufe k liegt auf k × rise)
		  segments   gerade Stücke je Bogen (Stufen mit Deckplatte und Zierband, Rückwand)
		  stairWidth / stepDepth  Treppen (Stufen je 1 hoch) in den Gängen, je Stufe eine Treppe pro Gang
		  side       Seite { Dicke der unsichtbaren Grenze und des Umrisses (nach aussen), – } (Design B: Fels statt
		             Brüstung)
		  boundary   unsichtbare Grenze über den Seiten (Höhe über der obersten Stufe)
	]]
	--[[
		Design B "In den Berg gehauen" (09.12.2026): Die Tribüne ist aus einer Felswand gehauen. Stufen =
		Felsterrassen, die Rückwand ist die Felswand selbst (Terrain, MapLook/Land.luau massif, LandDetail/Massif).
		Weiter Fächer (halfAngle 38, front 161): Die Vorder-Ecken der ersten Stufe liegen auf der Platz-Hinterkante
		(x ±99), davor in der Mitte ein Vorplatz (bis 34 tief). Die Eier werden nach hinten grösser (Map.eggs.disc),
		darum sind die Stufen nach oben tiefer (depths) und höher (rise je Stufe), damit man die oberen Eier über den
		unteren sieht. Zwei Felsrippen mit breiten Treppen (16 breit, Tritt 1 hoch und 2 tief, je Stufe so viele
		Tritte wie die Stufe hoch ist, Podest = Vorderteil der Stufe) trennen Münzen | Spezial | Fossil.
		  rise       Höhe je Stufe (Zahl = alle gleich, oder Liste unten nach oben)
		  forecourt  Vorplatz zwischen Platz-Hinterkante und Stufe 1 (gleiche Höhe wie der Platz)
		  backWall   { Abstand Felswand hinter der obersten Stufe, Höhe der Felsbank über der obersten Stufe }
		Lobby ÷ 1,5 (10.12.2026): center, front, depths, rise, backWall um 1,5 kleiner (vorher center z 42, front 161,
		depths 28/34/40/47, rise 10/12/14/16). Treppen 12 breit (vorher 16) und Tritt 1,5 tief (vorher 2): Der Absatz
		oben zwischen Treppe k und k+1 (depths[k] minus Lauf der nächsten Treppe) ist so 7 / 9,5 / 10,5 tief.
		STUDIO-TEST: Spieler läuft ohne Springen hoch und quer über jeden Absatz.
	]]
	tribune = {
		center = { 0, 28 },
		front = 107,
		halfAngle = 38,
		depths = { 19, 23, 27, 31 },
		rise = { 7, 8, 9, 11 },
		segments = 16,
		stairWidth = 12,
		stepDepth = 1.5,
		side = { 2, 4 },
		backWall = { 2, 27 },
		boundary = 40,
	},
	--- Park-Nische ausserhalb der Westmauer: Durchgang (z von, bis) und gepflasterte Nische (Tiefe nach Westen).
	parkNook = { opening = { -9, 7 }, depth = 28, z = { -16, 13 } },
	--- Fusions-Nische ausserhalb der Ostmauer (11.12.2026, Wunsch des Nutzers: Lobby hinter der Fusions-Maschine
	--- grösser): ganz offen zum Platz (z von, bis = Breite der Öffnung), Tiefe nach Osten. Die Maschine steht zur
	--- Hälfte darin (Config.Map stations, id "Fusion").
	fuserNook = { depth = 26, z = { -30, 30 } },
	--- Sitzbänke vor der Glaswand: Reihen (z), Mittelgang (halbe Breite), Bänke je Seite, Länge, Abstand, Masse.
	--- Hinterste Reihe 5 vor der Glaswand (z = depth/2), damit man die Arena-Mitte sieht. Lobby ÷ 1,5: Reihen,
	--- Gang und Länge kleiner, Bank selbst (Tiefe, Höhe) gleich, Reihenabstand 5 (Platz zum Durchgehen).
	benches = { rows = { 42, 47, 52 }, aisleHalf = 8, perSide = 3, length = 13, gap = 3, depth = 2.5, height = 2.5 },
}

--- Glaswand zwischen Lobby und Arena: steht auf der Platz-Vorderkante, oben bündig mit der Arena-Mauerkrone.
Map.glass = {
	thickness = 2,
	transparency = 0.7,
	--- Rahmen-Pfosten alle `postSpacing` Studs, Breite `post`, Rahmenleiste oben `rail`.
	postSpacing = 20,
	post = 2,
	rail = 2,
	--- Lampen an den Ecken (Mast, Höhe, Leuchtkopf).
	lampHeight = 30,
	lampHead = 4,
}

---------------------------------------------------------------------------
-- Arena (abgesenkt, direkt vor der Glaswand)
---------------------------------------------------------------------------

--[[
	Sandfläche innen: Rechteck width × depth mit abgeschrägten Ecken (Achteck). Die Nordkante ist so breit wie die
	Glaswand (Platz-Vorderkante); daraus folgt die nördliche Abschrägung in x, `northChamferZ` gibt ihre Tiefe.
	Der Boden liegt bei floorY (unter dem Lobby-Boden), die Mauern reichen von dort `wallHeight` hoch. So schaut
	auch ein Riesen-Dino (25 m = 87,5 Studs) nicht über die Mauer, und die Lobby blickt von oben in die Arena.
	Tiefe der Grube: Die Mauer ragt nur 60 über den Lobby-Boden (Referenzbild: niedrige Arena-Mauern). Von der
	hintersten Bank (Augen ~5,5 über dem Boden, 18 vor der Glaswand) sieht man den Sand ab ~130 Studs hinter dem
	Glas, also die Arena-Mitte und die Kämpfer ganz. Darum stehen die Bänke dicht an der Glaswand (lobby.benches).
	Lobby ÷ 1,5 (10.12.2026): Die Nordkante hängt nicht mehr an der Glaswand. Sie ist fest 2 × northHalf breit (wie
	vorher die Glaswand), damit die Arena gleich gross bleibt. Die Glaswand (Platz-Vorderkante, 120) sitzt in der
	Mitte der Nordkante, die Stücke links und rechts davon sind Arena-Mauer (Kanten GlassSideWest, GlassSideEast).
]]
Map.arena = {
	width = 400,
	depth = 310,
	northHalf = 90,
	northChamferZ = 70,
	southChamfer = 50,
	--- Abstand Platz-Vorderkante -> Sandfläche (Glas- und Stützmauer-Dicke).
	gap = 2,
	floorY = -40,
	floorThickness = 4,
	wallHeight = 100,
	wallThickness = 8,
	fenceHeight = 6,
	--- Holztribünen aussen an den Längsseiten (West/Ost) und kürzer im Süden. Erste Reihe über der Mauerkrone.
	stands = { rows = 6, southRows = 3, rowRise = 3, rowDepth = 5 },
	--- Flutlichtmasten an den vier abgeschrägten Ecken (aussen, Abstand zur Mauer).
	masts = { height = 110, size = 4, head = { 16, 8, 3 }, offset = 18 },
	--- Mittelkreis (weisse Linie) und Krater (Mitte relativ zur Arena-Mitte: dx, dz, Durchmesser).
	midCircle = { radius = 40, width = 2, segments = 24 },
	craters = {
		{ -110, -60, 26 },
		{ 120, -40, 20 },
		{ -60, 80, 22 },
		{ 100, 90, 18 },
	},
	--- Startpunkte der beiden Kämpfer (Abstand in x um die Arena-Mitte).
	fighterSpacing = 160,
	--[[
		Kampf-Ort. Seit 10.12.2026 laufen ALLE Kämpfe in der Map-Arena (useForBattles = true): der Kampf-Client
		nimmt Map.getArenaOrigin(Zeitalter) + Platz, alle anderen Spieler sehen den Kampf als Zuschauer am selben Ort
		(BattleService "Spectate", Client BattleUIController/init.luau, Abschnitt Zuschauen), aus der Lobby durch die Glaswand.
		false = alter Ort legacyOrigin (BattleUIController/Settings.luau arena.origin), ohne Zuschauer-Ort.
	]]
	useForBattles = true,
	legacyOrigin = { 0, 900, 9000 },
	--[[
		Kampfplätze { dx, dz } um die Arena-Mitte (Sandboden), je Zeitalter der Reihe nach belegt. -Z = Lobby-Seite.
		10.12.2026 (Auftrag des Nutzers): der erste Kampf steht genau in der Mitte. Weitere Plätze nur daneben
		(gleiche Höhe) oder dahinter, NIE zwischen Glaswand und Mitte, damit kein Kampf einen anderen verdeckt.
		x höchstens ±80, damit die schräge Kamera des Kämpfers (von -X/+Z) nicht hinter der Mauer landet.
		Ein Kampf braucht etwa 60 × 40 Studs.
	]]
	battleSlots = {
		{ 0, 0 },
		{ -80, 0 },
		{ 80, 0 },
		{ 0, 70 },
		{ -80, 70 },
		{ 80, 70 },
	},
	--[[
		Sichtgasse (10.12.2026): Streifen von der Glaswand bis etwas hinter die Arena-Mitte, |dx| < viewLane.halfWidth,
		dz < viewLane.behind. Dort setzt die Arena keine Steine und keine Zeitalter-Deko (ArenaDetail/Util.inViewLane),
		damit die Zuschauer an der Glaswand die Kämpfe frei sehen.
	]]
	viewLane = { halfWidth = 120, behind = 40 },
	--[[
		Vorschlag Arena-Typen (Balance.Battle.arenaTypes): eine Arena, Boden wechselt je Kampf.
		  Land    Sandboden wie gebaut.
		  Wasser  zwei flache Wasserbecken (Rechtecke relativ zur Mitte: dx, dz, Breite, Tiefe) fluten,
		          Ränder bleiben Sand (Kämpfer stehen knietief).
		  Luft    Felsinseln schweben über dem Boden (dx, dz, Grösse, Höhe), Wind-Säulen; Kamera höher.
		Gebaut wird in Stufe A nur Land. Die anderen sind Daten für Stufe B (Client tauscht den Boden).
	]]
	types = {
		Land = { floor = "sand" },
		Wasser = { pools = { { -90, 0, 150, 200 }, { 90, 0, 150, 200 } }, waterDepth = 3 },
		Luft = { islands = { { -100, 0, 70, 30 }, { 100, 0, 70, 30 }, { 0, -80, 50, 50 } } },
	},
}

---------------------------------------------------------------------------
-- Stationen
---------------------------------------------------------------------------

--[[
	Stationen der Lobby (Platzhalter mit Vertrag). pos = { x, z } (Rahmen-Mitte am Boden), face = Blickrichtung
	(vorne = Prompt-Seite), size = { Breite, Tiefe } im eigenen Rahmen, height = Platzhalter-Höhe, floorY = Boden
	(Standard 0). region = Bau-Modul in MapService/Regions, zone/kind = Vertrag (Zonen-Model).
	Zonen-Namen wie bisher: Shop, Leaderboards, Lab, Park, Battle, Trade. Neu: AgePortal. VipLounge entfällt.
	Lexicon hat keine Station (HUD-Knopf "Lexikon").
	Polish 09.12.2026 (Platz 320 × 210): Bestenlisten in der Nordwest-Ecke und Fusions-Maschine in der Nordost-Ecke,
	beide schräg zur Platzmitte gedreht (Gegenstücke links und rechts der Tribüne). Handels-Ecke an der
	Südwest-Abschrägung, Blick zur Platzmitte. Zeitalter-Portal in der Mitte (size = runder Sockel).
	Eier-Tribüne 09.12.2026: EggShop = Fuss der Eier-Tribüne (Mitte der Vorderkante, Zonen-Prompt davor). Grösse und
	Lage der Tribüne rechnet getLayout() aus lobby.tribune (Grundfläche getLayout().lobby.tribuneOutline; size hier
	nur der Prompt-Bereich am Fuss). Die VIP-Loge (VipLounge) entfällt.
	Lobby kleiner 10.12.2026 (Platz 260 × 170): gleiche Anordnung, enger gesetzt. Fusions-Maschine 56 × 56
	(Entwurfsgrösse von MapLook/Lobby fuser, vorher 68) bei (88, -30), Bestenlisten gespiegelt (-88, -30), Portal in
	der Platzmitte (0, 0), Handels-Ecke weiter hinten an der Abschrägung, Kampf-Terminal und Bänke 20 näher.
	Geprüft mit tools/mapview/layout.py check (keine Befunde, Abstand Fusion zu Tribüne und Portal je ~16).
	Lobby ÷ 1,5 10.12.2026: alle Lagen, Grössen und Höhen um 1,5 kleiner (Platz 174 × 114), gleiche Anordnung.
]]
Map.stations = {
	{ id = "EggShop", region = "Lobby", zone = "Shop", kind = "Shop", pos = { 0, -57 }, size = { 16, 5 }, height = 28, face = 180 },
	-- 10.12.2026: Bestenlisten in die hintere Ecke (Platz der Handels-Ecke), 4 Bildschirme mit je 1 Liste
	{ id = "Leaderboards", region = "Lobby", zone = "Leaderboards", kind = "Leaderboards", pos = { -68, 32 }, size = { 40, 1.4 }, height = 20, face = -60 },
	{ id = "AgePortal", region = "Lobby", zone = "AgePortal", kind = "AgePortal", pos = { 0, 0 }, size = { 47, 47 }, height = 46, face = 0 }, -- 12.12.2026: 40 -> 46 (höhere Krone)
	-- 11.12.2026 (Wunsch des Nutzers): Fusions-Maschine weiter nach hinten (vom Spawn weg Richtung Glaswand, z -20 -> 2)
	-- und grösser (37 -> 46, Höhe 28 -> 35; Innenmasse wachsen mit k = Breite/56). Blick genau zur Platzmitte (face 90).
	-- Grundfläche x 37..83, z -21..25: frei von der rechten Wand (x 87) und vom Portal (Radius ~24). Vorher pos { 59, -20 }, face 120.
	-- 11.12.2026 (2): Lobby nach hinten grösser (lobby.fuserNook, x 87..113), Maschine rückt hinein (Rückseite x 111),
	-- steht ohne Podest und Treppe direkt am Boden, Modell HQ (Regions/Fuser). Vorher pos { 60, 2 }, size { 46, 46 }, height 35.
	{ id = "Fusion", region = "Fuser", zone = "Lab", kind = "Lab", pos = { 87, 0 }, size = { 52, 48 }, height = 38, face = 90 },
	-- 14.12.2026 (Wunsch des Nutzers: Park-Portal etwas grösser, Map.parkRing 14 -> 16): 1 nach vorn (x -107 -> -106),
	-- damit der grössere Sockel hinten nicht weiter in die Nische ragt; Zone 15 -> 17, Höhe 20 -> 22.
	{ id = "ParkPortal", region = "Lobby", zone = "Park", kind = "Park", pos = { -106, -1 }, size = { 17, 4 }, height = 22, face = -90 },
	{ id = "BattleTerminal", region = "Lobby", zone = "Battle", kind = "Battle", pos = { 0, 51 }, size = { 12, 4 }, height = 6, face = 0 },
	-- 10.12.2026: Handels-Ecke entfernt, Handel nur noch über den HUD-Knopf "Handel"
}

--- Spawn je Zeitalter: vor der Eier-Tribüne, Blick nach Süden (Portal, Glaswand, Arena).
Map.spawn = {
	--- Heim-Zeitalter (erstes in Map.ages): Vertrag "LobbySpawn" (Name und Tag), wie die alte Lobby.
	name = "LobbySpawn",
	tag = "LobbySpawn",
	--- Alle Zeitalter (auch das Heim-Zeitalter): Tag "AgeSpawn", Attribut Age. Name "AgeSpawn_<Zeitalter>"
	--- ausser beim Heim-Zeitalter.
	ageTag = "AgeSpawn",
	agePrefix = "AgeSpawn_",
	pos = { 0, -40 },
	face = 180,
	size = { 8, 0.6, 8 },
}

--[[
	Eier auf der Eier-Tribüne (09.12.2026). Welche Eier es gibt, sagt Config/Eggs.luau (Vertrag der Spiellogik:
	Eggs.forAge(Zeitalter) liefert Platz 1..7 mit Art, Name, Farben). Stufe k der Tribüne = Map.ages[k]. Hier steht
	nur, WO und WIE GROSS die Eier stehen. Jedes Ei ist ein Ensemble (Model "EggDisplay_<EggId>", MeshSlot
	"EggDisplay"): runde Scheibe mit Rand im Theme des Eis, Nest, Ei. Die späteren Modelle (Ei + Nest + Scheibe aus
	einem Stück) werden auf den Scheiben-Durchmesser der Stufe skaliert (docs/systeme/Map.md, "Eier-Tribüne").
	  cells      Felder einer Stufe von links nach rechts (vom Platz aus gesehen): Zahl = Platz (Eggs slot),
	             "aisle" = Gang mit Treppe, "margin" = Rand. Breite in Einheiten: cellWidth (egg, special, aisle,
	             margin). Ein Feld ist ein Winkel-Ausschnitt; so werden die Felder nach oben breiter.
	  specialSlot  Platz des Spezial-Eis (breiteres Feld, Mitte)
	  disc       Durchmesser der runden Scheibe je Stufe (unten nach oben, mit Rand). Grösse von Nest und Ei wächst
	             mit (Massstab = disc[k] / disc[1], Anteile in MapLook/Lobby.luau eggs)
	  discHeight Höhe der Scheibe auf Stufe 1 (wächst mit dem Massstab)
	  specialScale  Spezial-Ei: Scheibe, Nest und Ei zusätzlich so viel grösser; specialFrame = Breite des
	             goldenen Rings um die Scheibe
	  back       Abstand Scheiben-Hinterkante zur nächsten Stufe bzw. Rückwand
]]
--[[
	Design B (09.12.2026): links die 4 Münzen-Eier (Platz 1-4), Mitte Spezial-Ei (7) in der Grotte, rechts die
	2 Fossil-Eier (5, 6) in der Ausgrabung. Fossil-Felder doppelt so breit (`fossil`), damit beide Flügel gleich
	breit sind und das Spezial-Ei auf der Platz-Achse steht. Gänge = Felsrippen mit Treppe. Eier nach hinten
	grösser: Münzen-Eier Ø 13 / 18 / 23 / 28, Fossil- und Spezial-Eier je × 1,3.
	  fossilSlots    Plätze mit Fossil-Feld (Breite cellWidth.fossil)
	  fossilScale    Fossil-Ei: Scheibe, Nest und Ei so viel grösser als das Münzen-Ei der Stufe
	  specialRecess  je Stufe: Spezial-Ei so weit nach hinten (oberste Stufe: in die Grotte der Felswand)
]]
--- Lobby ÷ 1,5 (10.12.2026): disc, discHeight, specialFrame, back, specialRecess um 1,5 kleiner (vorher Ø 13 / 18 /
--- 23 / 28). Gang-Feld breiter (aisle 2.0 statt 1.6), damit die Treppe (12 breit) mit Felsrippen in den Gang passt.
Map.eggs = {
	cells = { "margin", 1, 2, 3, 4, "aisle", 7, "aisle", 5, 6, "margin" },
	cellWidth = { egg = 1, fossil = 2, special = 1.4, aisle = 2.0, margin = 0.15 },
	fossilSlots = { 5, 6 },
	specialSlot = 7,
	disc = { 8.7, 12, 15.3, 18.7 },
	discHeight = 0.8,
	specialScale = 1.3,
	fossilScale = 1.3,
	specialFrame = 0.55,
	back = 1.3,
	specialRecess = { 0, 0, 0, 12 },
}

--[[
	Bestenlisten: 2 grosse Tafeln nebeneinander. Zusammen zeigen sie alle Listen aus Config/Leaderboards.order
	(9): Tafel 1 die ersten perScreen[1], Tafel 2 den Rest, je als Raster mit `cols` Spalten. Jede Liste ist ein
	eigenes Teil mit Tag LobbyBoard und BoardId (Vertrag, Boards.luau füllt es ohne Änderung).
]]
--- Lobby ÷ 1,5 (10.12.2026): Masse um 1,5 kleiner, pixelsPerStud × 1,5 (gleiche Pixel-Fläche, Texte passen weiter).
--- 10.12.2026: 4 Bildschirme mit je EINER Liste (`show`, von vorne gesehen rechts -> links), Titel oben = Name der Liste.
Map.boards = {
	size = { 8.4, 9.4 }, -- 21.12.2026: 4 statt 5 Tafeln, dafür breiter (vorher 7 / 8)
	gapX = 0.4,
	gapY = 0.5,
	cols = 1,
	perScreen = { 1, 1, 1, 1 },
	rowsPerScreen = 1,
	titleFromBoard = true,
	show = { "RarestDino", "Rank1v1", "Coins", "Playtime" }, -- 21.12.2026: nur noch 4 (Wunsch des Nutzers)
	screenWidth = 9.4,
	screenGap = 1.2,
	bottom = 3.3,
	rows = 10,
	pixelsPerStud = 60,
}

--[[
	Zeitalter-Portal (Polish 09.12.2026, nach Skizze des Nutzers): 3 gebogene Rippen laufen von einer gemeinsamen
	Spitze oben im Bogen zum Boden (120° versetzt, wie ein Dreibein-/Kuppel-Gerüst), die Füsse stehen auf einem
	runden Sockel. In der Mitte schwebt das Portal als leuchtende Kugel ("Plane", Vertrag). Ersetzt den Steinring.
	Masse im Stations-Rahmen: Mitte des Sockels am Boden, lokal -Z = vorne (Spawn-Seite), y nach oben.
	  base         runder Sockel: Durchmesser der drei Stufen { unten, Mitte, Platte }, je `baseStep` hoch
	  footRadius   Abstand der Rippen-Füsse von der Mitte (auf der Platte)
	  apex         Höhe der Spitze über dem Boden
	  curve        Rippen-Bogen als kubische Bézier-Kurve vom Fuss (Radius footRadius, Oberkante Platte) zur Spitze
	               (Radius 0, apex). Die zwei Steuerpunkte: { Anteil von footRadius, Anteil der Höhe Platte..Spitze }
	  ribs         Anzahl Rippen. ribYaw = Richtung der ersten Rippe in Grad ab vorne (im Uhrzeigersinn von oben):
	               60 = vorne rechts, dann hinten und vorne links. So bleibt die Kugel vom Spawn aus frei.
	  ribSegments  gerade Stücke je Rippe. ribSize = Querschnitt am Fuss { Breite, Dicke }, ribTaper = Anteil oben
	  sphere       Kugel-Durchmesser ("Plane"), sphereY = Höhe der Kugel-Mitte über dem Boden
	  swirlCount / swirlSize  Kugeln mit Tag LobbySwirl; orbRadius = Abstand ihrer Bahn-Mitte von der Kugel-Mitte
	  barrier      Sperre: rote Energie-Hülle um die Kugel (Durchmesser sphere + extra), Transparenz
]]
--- Lobby ÷ 1,5 (10.12.2026): alle Masse um 1,5 kleiner (vorher Sockel 70 / 62 / 54, Spitze 52, Kugel 24); Stufe 1 hoch.
--- 12.12.2026 (Wunsch des Nutzers: Portal etwas grösser, man läuft hinein): Sockel bleibt (Glaswand dahinter),
--- Spitze 35 -> 40, Rippen 2,4 x 2 -> 2,8 x 2,3, Kugel 16 -> 20 und tiefer (Mitte 16 -> 13,4: unten knapp über der
--- Platte, damit man hineinlaufen kann), Kugeln auf der Bahn 1,1 -> 1,3, Bahn 4,7 -> 6.
Map.ring = {
	base = { 47, 41, 36 },
	baseStep = 1,
	footRadius = 16,
	apex = 40,
	curve = { { 1.2, 0.4 }, { 0.42, 0.8 } },
	ribs = 3,
	ribYaw = 60,
	ribSegments = 8,
	ribSize = { 2.8, 2.3 },
	ribTaper = 0.6,
	sphere = 20,
	sphereY = 13.4,
	swirlCount = 3,
	swirlSize = 1.3,
	orbRadius = 6,
	barrier = { transparency = 0.45, extra = 2.3 },
}

--- Park-Portal: seit 14.12.2026 rund (Durchmesser width = height) mit runder Strudel-Scheibe (plane[1] =
--- Durchmesser), Stil je Zeitalter (LobbyDetail/Portals.parkPortal). Vorher hochkant stehendes Oval 12 × 19.
--- 14.12.2026 (Wunsch des Nutzers: etwas grösser, Durchspringen reist in den Park): Durchmesser 14 -> 16, Ring
--- 2,2 x 2,6 -> 2,5 x 2,9, Scheibe 9,4 -> 10,7. In der Scheibe liegt der unsichtbare Teil "ParkTravelTrigger"
--- (Tag ParkTravelTrigger, ParkService): wer hindurchspringt, landet auf dem Ankunftskreis des eigenen Parks.
Map.parkRing = {
	width = 16,
	height = 16,
	thickness = 2.5,
	depth = 2.9,
	segments = 24,
	base = 1,
	plane = { 10.7, 10.7 },
	swirlCount = 3,
	swirlSize = 0.8,
}

---------------------------------------------------------------------------
-- Kulisse (Wiese, Wald, Berge)
---------------------------------------------------------------------------

Map.backdrop = {
	--- Wiese rundherum: Oberkante (knapp unter dem Pflaster), Dicke, Ausdehnung (xMin, xMax, zMin, zMax).
	groundY = -0.4,
	groundThickness = 4,
	groundExtent = { -900, 900, -700, 1150 },
	--[[
		Berge: Ring um `center` (Mitte von Lobby + Arena). Je Berg { Winkel, Abstandsfaktor, Höhe, Breite }.
		Winkel im Uhrzeigersinn ab Norden (0 = Norden, 90 = Osten, 180 = Süden). Lage = center + (sin × radiusX × k,
		-cos × radiusZ × k). Ein Berg = zwei gekreuzte Keil-Paare (Grat quer zum Ring) + Schneekappe (oberer Anteil
		snowShare). Im Süden (Kamera-Seite der Übersicht) niedrige Hügel weiter weg, wie im Bild.
	]]
	mountains = {
		center = { 0, 150 },
		radiusX = 700,
		radiusZ = 640,
		crossShare = 0.7,
		snowShare = 0.3,
		list = {
			{ 0, 1.0, 260, 380 },
			{ 20, 1.05, 230, 340 },
			{ 40, 1.0, 210, 320 },
			{ 60, 0.95, 240, 340 },
			{ 80, 1.0, 200, 300 },
			{ 100, 1.0, 220, 320 },
			{ 120, 1.05, 190, 300 },
			{ 140, 1.12, 170, 280 },
			{ 160, 1.2, 130, 260 },
			{ 180, 1.25, 110, 300 },
			{ 200, 1.2, 130, 260 },
			{ 220, 1.12, 170, 280 },
			{ 240, 1.05, 190, 300 },
			{ 260, 1.0, 230, 320 },
			{ 280, 1.0, 200, 300 },
			{ 300, 0.95, 240, 340 },
			{ 320, 1.0, 220, 320 },
			{ 340, 1.05, 250, 360 },
		},
	},
	--- Wald-Blöcke (Platzhalter für Baumgruppen): Ringe um dasselbe Zentrum, Höhen reihum. Blöcke, die Lobby
	--- oder Arena berühren würden (clear-Abstand), lässt getLayout weg.
	forest = {
		rings = {
			{ radiusX = 300, radiusZ = 330, count = 30, size = 26, phase = 0 },
			{ radiusX = 370, radiusZ = 400, count = 40, size = 30, phase = 0.5 },
			{ radiusX = 450, radiusZ = 480, count = 48, size = 34, phase = 0.25 },
		},
		heights = { 30, 38, 26, 44, 34, 40, 28 },
		clear = 10,
	},
}

---------------------------------------------------------------------------
-- Texte, Prompts, Schilder
---------------------------------------------------------------------------

Map.text = {
	--- Zonen der Lobby: Name (Schild, Prompt) und Aktion (Prompt).
	zones = {
		Shop = { name = "Dino Egg Shop", action = "View eggs" },
		Leaderboards = { name = "Leaderboards", action = "Ansehen" },
		AgePortal = { name = "Era Portal", action = "Reisen" },
		Lab = { name = "Fusion Machine", action = "Fuse dinos" },
		Park = { name = "Portal to the Parks", action = "Enter park" },
		Battle = { name = "Battle Arena", action = "Fight" },
		Trade = { name = "Trade Corner", action = "Tauschen" },
	},
	agePortalNext = "to {age}",
	agePortalLast = "last era",
	ageLocked = "The portal to {age} is still locked.",
	ageLast = "This is the last era. A rebirth takes you back to {first}.",
	ageWelcome = "Welcome to {age}!",
	ageBusy = "You can't do that during a battle or trade.",
	lockedSign = "Locked",
	boardsLoading = "Loading leaderboard ...",
	boardsNote = "Updated every 5 minutes",
}

--- ProximityPrompt jeder Zone (wie Config/Lobby.luau `prompt`, eigene Kopie, damit die alte Datei wegfallen kann).
Map.prompt = {
	name = "ZonePrompt",
	maxActivationDistance = 14,
	holdDuration = 0,
	requiresLineOfSight = false,
}

--- Schwebende Namen über jeder Station (Regel: schwebendes Schild bei allem Interaktiven).
Map.labels = {
	--- Sichtweite: ganzer Platz (Diagonale ~380) und von den Bänken bis zur Tribüne.
	maxDistance = 380,
	size = { 182, 45 },
	--- Abstand über der Platzhalter-Höhe.
	above = 6,
	--- Zonen ohne schwebenden Namen (10.12.2026, Auftrag des Nutzers: Schild "Dino-Eier-Shop" weg; die Eier und
	--- ihre Preisschilder sprechen für sich).
	hidden = { Shop = true },
}

---------------------------------------------------------------------------
-- Leistung und freie Bereiche
---------------------------------------------------------------------------

--- Teile-Budget je Bau-Modul und Zeitalter (Richtwert Handy). MapService meldet Überschreitungen im Log.
Map.budgets = {
	Backdrop = 1600, -- 17.12.2026: mehr Voxel-Bäume (Performance freigegeben); vorher 1200, Stufe B (LAND 08.12.2026): Wald, Berge, Büsche; Terrain zählt nicht (MapLook/Land.luau budget)
	Lobby = 1900, -- Stufe B (Lobby-Ausbau 08.12.2026): Lobby + Fuser zusammen höchstens 2200
	Fuser = 700, -- 11.12.2026: HQ-Modell (vorher 300)
	Arena = 1800, -- Stufe B (ARENA 08.12.2026): Budget je Kopie, Python-Nachbau ca. 1417 Teile
}

--- Bau-Module je Zeitalter in Reihenfolge (MapService/Regions/<Name>.luau). Jedes baut in MapNeu/<Zeitalter>/<Name>.
Map.regionOrder = { "Backdrop", "Lobby", "Fuser", "Arena" }

--- Freie Bereiche in WELT-Koordinaten (min, max): Die Map darf sie nie berühren (auch nicht als Vorschau).
--- Der alte Kampf-Ort bleibt frei, bis die Kämpfe in die Arena umziehen (Map.arena.useForBattles).
Map.keepOut = {
	{ name = "Park", min = { 5700, -100, -300 }, max = { 9500, 400, 2150 } },
	{ name = "Battle Arena (old)", min = { -400, 600, 8500 }, max = { 400, 1300, 9500 } },
}

---------------------------------------------------------------------------
-- Layout (abgeleitet, Client und Server gleich; Port: tools/mapview/layout.py)
---------------------------------------------------------------------------

export type Rect = { xMin: number, xMax: number, zMin: number, zMax: number }
export type Point = { x: number, z: number }

local function rect(xMin: number, xMax: number, zMin: number, zMax: number): Rect
	return { xMin = xMin, xMax = xMax, zMin = zMin, zMax = zMax }
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.xMin < b.xMax and a.xMax > b.xMin and a.zMin < b.zMax and a.zMax > b.zMin
end

local function polygonArea(points: { Point }): number
	local sum = 0
	for i, p in points do
		local q = points[(i % #points) + 1]
		sum += p.x * q.z - q.x * p.z
	end
	return math.abs(sum) / 2
end

--- Wand-Kante von a nach b. Richtung (dx, dz) als Einheitsvektor; die Arena-Innenseite liegt bei (-dz, dx),
--- aussen bei (dz, -dx) (Polygon läuft von oben gesehen im Uhrzeigersinn, +Z = Süden).
local function edge(a: Point, b: Point, name: string): any
	local dx, dz = b.x - a.x, b.z - a.z
	local length = math.sqrt(dx * dx + dz * dz)
	return { name = name, a = a, b = b, length = length, dx = dx / length, dz = dz / length }
end

local cachedLayout: any = nil

--- Höhe der Tribünen-Stufe k (1..n): lobby.tribune.rise ist eine Zahl (alle gleich) oder eine Liste je Stufe.
function Map.tierRise(k: number): number
	local rise: any = Map.lobby.tribune.rise
	if type(rise) == "table" then
		return rise[k] or rise[#rise]
	end
	return rise
end

--[[
	Alle abgeleiteten Lagen im LOKALEN Rahmen eines Zeitalters (für alle Kopien gleich). Ergebnis wird gemerkt;
	nicht verändern. Felder:
	  lobby    plaza (Rect), outline (Punkte), front { xMin, xMax, z }, tribune (Rect um die Eier-Tribüne),
	           tribuneOutline (konvexe Punkte: Grundfläche nördlich der Platz-Hinterkante mit Seiten und
	           Felswand, für Terrain und Abstände), tribuneGap (halbe Lücke der Mauer an der Hinterkante),
	           tribuneTop, nook (Rect), opening { zMin, zMax }, area, floorY
	  tribune  Eier-Tribüne: center { x, z }, halfAngle (Bogenmass), unit (Winkel je Feld-Einheit), tiers
	           { { index, front, back, base, rise, top, disc, scale } } (Radien, Unter- und Oberkante, Höhe,
	           Scheiben-Durchmesser der Münzen-Eier, Massstab), back (Radius Felswand vorne), outer (Radius hinten),
	           top, wallTop, aisles (Winkel der Gänge), aisleHalf (halber Gang-Winkel), front (Radius Stufe 1),
	           plazaZ (z der Platz-Hinterkante), slots[tier][slot] = { x, z, angle, radius, face, scale, disc,
	           footprint, special, fossil, span } (Mitte der Scheibe auf der Stufe, face = Blick zur Bogen-Mitte wie
	           Map `face`, footprint = Scheibe + Goldring, span = { Winkel von, bis } des Feldes)
	  glass    { xMin, xMax, z, thickness, top }
	  arena    inner (Rect), polygon (Punkte), edges (Kanten ohne Glas), center { x, y, z }, floorY, wallTop, area,
	           standsRect, outer (Rect inkl. Mauern, Tribünen, Masten)
	  stations { [id] = Stations-Eintrag }, spawn { x, z, face }
	  mountains { { x, z, height, width, yaw } }, forest { { x, z, size, height } }
	  bounds   { xMin, xMax, zMin, zMax, yMin, yMax } (ein Zeitalter, lokal)
	  ratio    Arena-Fläche / Platz-Fläche (nur Anzeige; die Regel "mindestens 3" fällt seit 09.12.2026 weg)
]]
function Map.getLayout(): any
	if cachedLayout then
		return cachedLayout
	end
	local L: any = { stations = {} }

	-- Lobby-Platz
	local lc = Map.lobby
	local pl = lc.plaza
	local hw, hd, ch = pl.width / 2, pl.depth / 2, pl.frontChamfer
	local plaza = rect(-hw, hw, -hd, hd)

	-- Eier-Tribüne: Ring-Ausschnitt um tr.center. Winkel ab Norden (-Z), positiv nach Osten (+X).
	local tr = lc.tribune
	local eg = Map.eggs
	local tcx, tcz = tr.center[1], tr.center[2]
	local theta = math.rad(tr.halfAngle)
	local function polar(angle: number, r: number): (number, number)
		return tcx + math.sin(angle) * r, tcz - math.cos(angle) * r
	end
	local nTiers = #tr.depths
	local tiers = {}
	local r0 = tr.front
	local disc1 = eg.disc[1]
	local y = 0
	for k, d in tr.depths do
		local disc = eg.disc[k] or eg.disc[#eg.disc]
		local rise = Map.tierRise(k)
		tiers[k] = { index = k, front = r0, back = r0 + d, base = y, rise = rise, top = y + rise, disc = disc, scale = disc / disc1 }
		y += rise
		r0 += d
	end
	local rBack = r0
	local wallT = tr.backWall[1]
	-- Felder: Winkel je Einheit, Gänge, Mitte je Platz. Fossil-Felder (eggs.fossilSlots) haben die Breite
	-- cellWidth.fossil (Design B: doppelt, damit beide Flügel gleich breit sind).
	local cw = eg.cellWidth
	local fossilSlots: { [number]: boolean } = {}
	for _, s in eg.fossilSlots or {} do
		fossilSlots[s] = true
	end
	local function cellUnits(cell: any): number
		if cell == "aisle" then
			return cw.aisle
		elseif cell == "margin" then
			return cw.margin
		elseif cell == eg.specialSlot then
			return cw.special
		elseif type(cell) == "number" and fossilSlots[cell] then
			return cw.fossil or cw.egg
		end
		return cw.egg
	end
	local units = 0
	for _, cell in eg.cells do
		units += cellUnits(cell)
	end
	local unit = 2 * theta / units
	local aisles = {}
	local slotAngle: { [number]: number } = {}
	local slotSpan: { [number]: { number } } = {}
	local acc = -theta
	for _, cell in eg.cells do
		local width = cellUnits(cell) * unit
		local mid = acc + width / 2
		if cell == "aisle" then
			table.insert(aisles, mid)
		elseif type(cell) == "number" then
			slotAngle[cell] = mid
			slotSpan[cell] = { acc, acc + width }
		end
		acc += width
	end
	local recess = eg.specialRecess or {}
	local slots = {}
	for k, tier in tiers do
		slots[k] = {}
		for slot, angle in slotAngle do
			local special = slot == eg.specialSlot
			local fossil = fossilSlots[slot] == true
			local disc = tier.disc * (if special then eg.specialScale elseif fossil then (eg.fossilScale or 1) else 1)
			local footprint = disc + (if special then 2 * eg.specialFrame else 0)
			local radius = tier.back - eg.back - footprint / 2
			if special and recess[k] then
				radius += recess[k]
			end
			local x, z = polar(angle, radius)
			slots[k][slot] = {
				x = x,
				z = z,
				angle = angle,
				radius = radius,
				face = 180 - math.deg(angle),
				scale = disc / disc1,
				disc = disc,
				footprint = footprint,
				special = special,
				fossil = fossil,
				span = slotSpan[slot],
			}
		end
	end
	-- Grundfläche (konvex): Seiten (Grenze) aussen, Felswand hinten; vorne die Platz-Hinterkante
	local side = tr.side[1]
	local nWall = tr.segments
	local function sidePoint(dir: number, r: number): (number, number)
		local x, z = polar(dir * theta, r)
		-- aussen = weg von der Tribüne: Tangente (cos a, sin a) zeigt zu grösseren Winkeln, also aussen
		-- (dir · cos θ, sin θ) für die Seite bei a = dir · θ
		return x + dir * math.cos(theta) * side, z + math.sin(theta) * side
	end
	local function frontPoint(dir: number): Point
		-- Seitenlinie (aussen) schneidet z = -hd
		local _, zf = sidePoint(dir, 0)
		local r = (zf + hd) / math.cos(theta)
		local x, z = sidePoint(dir, r)
		return { x = x, z = z }
	end
	local tribuneOutline: { Point } = { frontPoint(-1) }
	local rOuter = rBack + wallT
	for i = 0, nWall do
		local x, z
		if i == 0 or i == nWall then
			x, z = sidePoint(if i == 0 then -1 else 1, rOuter)
		else
			x, z = polar(-theta + i * 2 * theta / nWall, rOuter / math.cos(theta / nWall))
		end
		table.insert(tribuneOutline, { x = x, z = z })
	end
	table.insert(tribuneOutline, frontPoint(1))
	local txMin, txMax, tzMin = math.huge, -math.huge, math.huge
	for _, p in tribuneOutline do
		txMin, txMax, tzMin = math.min(txMin, p.x), math.max(txMax, p.x), math.min(tzMin, p.z)
	end
	local tribune = rect(txMin, txMax, tzMin, -hd)
	L.tribune = {
		center = { x = tcx, z = tcz },
		halfAngle = theta,
		unit = unit,
		tiers = tiers,
		back = rBack,
		outer = rOuter,
		top = tiers[nTiers].top,
		wallTop = tiers[nTiers].top + tr.backWall[2],
		aisles = aisles,
		aisleHalf = cw.aisle * unit / 2,
		slots = slots,
		front = tr.front,
		plazaZ = -hd,
	}

	local nk = lc.parkNook
	local nook = rect(-hw - nk.depth, -hw, nk.z[1], nk.z[2])
	local fk = lc.fuserNook
	local fuserNook = if fk then rect(hw, hw + fk.depth, fk.z[1], fk.z[2]) else nil
	local outline = {
		{ x = -hw, z = -hd },
		{ x = hw, z = -hd },
		{ x = hw, z = hd - ch },
		{ x = hw - ch, z = hd },
		{ x = -hw + ch, z = hd },
		{ x = -hw, z = hd - ch },
	}
	L.lobby = {
		plaza = plaza,
		outline = outline,
		front = { xMin = -hw + ch, xMax = hw - ch, z = hd },
		tribune = tribune,
		tribuneOutline = tribuneOutline,
		tribuneGap = tribuneOutline[#tribuneOutline].x,
		tribuneTop = tiers[nTiers].top,
		nook = nook,
		fuserNook = fuserNook,
		opening = { zMin = nk.opening[1], zMax = nk.opening[2] },
		area = polygonArea(outline),
		floorY = 0,
	}

	-- Glaswand und Arena
	local a = Map.arena
	local frontHalf = hw - ch
	-- Nordkante der Arena fest (northHalf), unabhängig von der Platzbreite (Lobby ÷ 1,5, 10.12.2026). Polygon und
	-- Namen bleiben 8 Ecken (ArenaDetail/Util zählt darauf); poly[1] -> poly[2] ist die ganze Nordkante.
	local northHalf = math.max(a.northHalf or frontHalf, frontHalf)
	local zN = hd + a.gap
	local ax, zS = a.width / 2, hd + a.gap + a.depth
	local sc = a.southChamfer
	local poly = {
		{ x = -northHalf, z = zN },
		{ x = northHalf, z = zN },
		{ x = ax, z = zN + a.northChamferZ },
		{ x = ax, z = zS - sc },
		{ x = ax - sc, z = zS },
		{ x = -ax + sc, z = zS },
		{ x = -ax, z = zS - sc },
		{ x = -ax, z = zN + a.northChamferZ },
	}
	local names = { "Glass", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" }
	local edges = {}
	for i = 2, #poly do
		table.insert(edges, edge(poly[i], poly[(i % #poly) + 1], names[i]))
	end
	-- Nordkante ausserhalb der Glaswand: Arena-Mauer (gleiche Richtung wie die Glas-Kante, innen = Süden)
	if northHalf > frontHalf + 0.5 then
		table.insert(edges, edge({ x = -northHalf, z = zN }, { x = -frontHalf, z = zN }, "GlassSideWest"))
		table.insert(edges, edge({ x = frontHalf, z = zN }, { x = northHalf, z = zN }, "GlassSideEast"))
	end
	local wallTop = a.floorY + a.wallHeight
	L.glass = { xMin = -frontHalf, xMax = frontHalf, z = hd, thickness = Map.glass.thickness, top = wallTop }
	local st = a.stands
	local standDepth = st.rows * st.rowDepth
	local mastReach = a.wallThickness + a.masts.offset + a.masts.head[1]
	local outerX = ax + a.wallThickness + math.max(standDepth, mastReach)
	local outerZ = zS + a.wallThickness + math.max(st.southRows * st.rowDepth, mastReach)
	L.arena = {
		inner = rect(-ax, ax, zN, zS),
		polygon = poly,
		edges = edges,
		center = { x = 0, y = a.floorY, z = (zN + zS) / 2 },
		floorY = a.floorY,
		wallTop = wallTop,
		area = polygonArea(poly),
		standDepth = standDepth,
		outer = rect(-outerX, outerX, zN, outerZ),
	}
	L.ratio = L.arena.area / L.lobby.area

	-- Stationen, Spawn
	for _, def in Map.stations do
		L.stations[def.id] = def
	end
	L.spawn = { x = Map.spawn.pos[1], z = Map.spawn.pos[2], face = Map.spawn.face }

	-- Berge
	local bd = Map.backdrop
	local mc = bd.mountains
	local cx, cz = mc.center[1], mc.center[2]
	L.mountains = {}
	local yMax = wallTop + a.fenceHeight
	for _, m in mc.list do
		local ang = math.rad(m[1])
		table.insert(L.mountains, {
			x = cx + math.sin(ang) * mc.radiusX * m[2],
			z = cz - math.cos(ang) * mc.radiusZ * m[2],
			height = m[3],
			width = m[4],
			yaw = -m[1],
		})
		yMax = math.max(yMax, m[3])
	end

	-- Wald (ohne Blöcke, die Lobby oder Arena berühren)
	local fo = bd.forest
	local clear = fo.clear
	local keep = {
		rect(-hw - nk.depth - clear, hw + clear, tribune.zMin - clear, hd + clear),
		rect(L.arena.outer.xMin - clear, L.arena.outer.xMax + clear, L.arena.outer.zMin - clear, L.arena.outer.zMax + clear),
	}
	L.forest = {}
	local k = 0
	for _, ring in fo.rings do
		for i = 0, ring.count - 1 do
			local ang = (i + ring.phase) / ring.count * math.pi * 2
			local x = cx + math.sin(ang) * ring.radiusX
			local z = cz - math.cos(ang) * ring.radiusZ
			local s = ring.size
			local r = rect(x - s / 2, x + s / 2, z - s / 2, z + s / 2)
			local blocked = false
			for _, kr in keep do
				if overlaps(r, kr) then
					blocked = true
				end
			end
			if not blocked then
				k += 1
				table.insert(L.forest, { x = x, z = z, size = s, height = fo.heights[((k - 1) % #fo.heights) + 1] })
			end
		end
	end

	local ge = bd.groundExtent
	L.bounds = {
		xMin = ge[1],
		xMax = ge[2],
		zMin = ge[3],
		zMax = ge[4],
		yMin = a.floorY - a.floorThickness,
		yMax = math.max(yMax, Map.arena.masts.height),
	}
	cachedLayout = L
	return L
end

---------------------------------------------------------------------------
-- Zeitalter
---------------------------------------------------------------------------

--- Zeitalter nach ID ("Jura") oder Welt-ID, dazu sein Index in Map.ages. nil, wenn unbekannt.
function Map.getAge(id: string): (any, number?)
	for index, age in Map.ages do
		if age.id == id or age.world == id then
			return age, index
		end
	end
	return nil, nil
end

--- Nächstes Zeitalter (Portal-Ziel) oder nil beim letzten.
function Map.nextAge(id: string): any
	local _, index = Map.getAge(id)
	if index then
		return Map.ages[index + 1]
	end
	return nil
end

--- Heim-Zeitalter (Start, Ziel nach dem Rebirth).
function Map.firstAge(): any
	return Map.ages[1]
end

--- Theme-Farben eines Zeitalters (Ersatz: erstes Theme).
function Map.getTheme(id: string): any
	local age = Map.getAge(id)
	local key = if age then age.theme else id
	return Map.themes[key] or Map.themes[Map.ages[1].theme]
end

--- Weltlage des Nullpunkts eines Zeitalters (live oder Vorschau).
function Map.getAgeOrigin(id: string, preview: boolean?): Vector3
	local age = Map.getAge(id) or Map.ages[1]
	local o = age.origin
	local base = Vector3.new(o[1], o[2], o[3])
	if preview then
		local off = Map.preview.offset
		return base + Vector3.new(off[1], off[2], off[3])
	end
	return base
end

--- Zeitalter an einer Weltposition (innerhalb der Kulissen-Ausdehnung) oder nil.
function Map.ageAt(worldPos: Vector3, preview: boolean?): string?
	local b = Map.getLayout().bounds
	for _, age in Map.ages do
		local p = worldPos - Map.getAgeOrigin(age.id, preview)
		if p.X >= b.xMin and p.X <= b.xMax and p.Z >= b.zMin and p.Z <= b.zMax then
			return age.id
		end
	end
	return nil
end

--- Weltlage der Arena-Mitte (Sandboden) eines Zeitalters. Für den Kampf-Umzug (Map.arena.useForBattles).
function Map.getArenaOrigin(id: string?, preview: boolean?): Vector3
	local c = Map.getLayout().arena.center
	return Map.getAgeOrigin(id or Map.ages[1].id, preview) + Vector3.new(c.x, c.y, c.z)
end

--- Station nach id ("EggShop", "Fusion", ...).
function Map.getStation(id: string): any
	return Map.getLayout().stations[id]
end

--- Berührt eine Kopie (Kulissen-Ausdehnung) einen freien Bereich? Rückgabe: Name des Bereichs oder nil.
function Map.findKeepOutConflict(preview: boolean?): string?
	local b = Map.getLayout().bounds
	for _, age in Map.ages do
		local origin = Map.getAgeOrigin(age.id, preview)
		local minV = origin + Vector3.new(b.xMin, b.yMin, b.zMin)
		local maxV = origin + Vector3.new(b.xMax, b.yMax, b.zMax)
		for _, area in Map.keepOut do
			local aMin, aMax = area.min, area.max
			local overlap = minV.X < aMax[1] and maxV.X > aMin[1]
				and minV.Y < aMax[2] and maxV.Y > aMin[2]
				and minV.Z < aMax[3] and maxV.Z > aMin[3]
			if overlap then
				return area.name .. " (" .. age.id .. ")"
			end
		end
	end
	return nil
end

--- Text mit Platzhaltern füllen: Map.fill(Map.text.ageLocked, { age = "Jura" }).
function Map.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		-- 20.12.2026: Zeitalter-IDs als englische Namen anzeigen (Config.AgeNames)
		if key == "age" or key == "prev" or key == "first" then value = require(script.Parent.AgeNames).of(value) end
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

return Map
