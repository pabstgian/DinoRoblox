# Neue Map: Grundriss und graue Klötze (Neubau Phase 1, Agent P1-MAP)

Stand 08.12.2026. Die neue Map ist **ausgeschaltet** (`Map.enabled = false`): Die alte Lobby von `LobbyService` läuft
unverändert weiter. Phase 1 liefert nur Grundriss, graue Klötze und die Verträge als Platzhalter. Optik, Deko, Licht
und die Server-Prüfung der Glückswände baut Phase 2.

Noch **nicht in Studio gelaufen** (nur `rojo build`, `check_requires` und der Python-Nachbau). Unsichere Stellen tragen
`-- STUDIO-TEST:`.

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Map.luau` | alle Masse, Farben, Texte, Stationen und `Map.getLayout()` (Grundriss als Daten). Eine Quelle für Luau und Python |
| `src/server/Services/MapService/init.luau` | Dienst: Schalter, Betriebsart, Bau in `Workspace.MapNeu`, Teile-Budget, Spawn, API |
| `.../MapService/Blocks.luau` | Bau-Helfer: Quader (`box` = Mitte, `rect` = Grenzen), Rampe, Marker, Licht, Schild, Name, Prompt |
| `.../MapService/Contracts.luau` | Verträge: Zone, Spawn, Bestenlisten-Tafel, Portal-Kern (`Plane`, `LobbySwirl`) |
| `.../MapService/Level.luau` | gemeinsamer Bauer einer Ebene (Böden, Seitenwände, 3 Portale) |
| `.../MapService/Vip.luau` | VIP-Zutritt im Live-Betrieb (gleiche Regeln wie `LobbyService`) |
| `.../MapService/Regions/Lobby.luau` | Platz, Terrassen, Tribüne, Kamm, Trichter, Spawn, Stationen |
| `.../MapService/Regions/Fuser.luau` | Hybrid-Fuser (Platz-Mitte) |
| `.../MapService/Regions/Corridor.luau` | Gang mit Torbögen und Schild |
| `.../MapService/Regions/Trias.luau`, `Jura.luau`, `Kreide.luau`, `Eiszeit.luau` | je eine Ebene (rufen `Level.build`) |
| `.../MapService/Regions/LuckWalls.luau` | Gürtel zwischen den Zeitaltern (Rampe, Plattform) und alle Glückswände |
| `tools/mapview/` | Python-Renderer: `mapcfg.py` (liest Config), `layout.py` (Port von `getLayout`, Prüfung), `scene.py` (Port der Bauer), `mapview.py` (Ansichten); `geom.py`, `render.py`, `texts.py` aus `tools/lobbyview` kopiert |

## 1. Schalter und Betriebsart

| Wert | Standard | Wirkung |
|---|---|---|
| `Map.enabled` | `false` | `false`: MapService baut nichts. `true`: Bau beim `Init` |
| `Map.mode` | `"auto"` | `auto`: steht `Workspace.Lobby` (alte Lobby), dann Vorschau, sonst live. `live` / `preview` erzwingen |
| `Map.folderName` | `"MapNeu"` | Ordner in `Workspace` |
| `Map.origin` | `{0, 0, 0}` | Nullpunkt live (Mitte Lobby-Platz, Bodenhöhe) |
| `Map.preview.offset` | `{-1600, 0, 0}` | Vorschau steht 1600 Studs westlich der alten Lobby |
| `Map.preview.namePrefix` | `"Vorschau_"` | Vorsilbe für Vertrags-Namen in der Vorschau |

- **Live:** Verträge aktiv: Tags, `ZonePrompt`, `SpawnLocation.Enabled`, `Players.RespawnLocation`, VIP-Handler. Steht
  die alte Lobby noch, warnt der Dienst (zwei Spawns, doppelte Zonen). Phase 2 schaltet dann `LobbyService` ab.
- **Vorschau:** gleiche Klötze, aber keine Tags, keine Prompts, Spawn aus, Namen mit Vorsilbe. So kann man die Map in
  Studio ansehen, ohne die laufende Lobby zu stören.
- Vor dem Bau prüft `Map.findKeepOutConflict` die freien Bereiche (`Map.keepOut`: Park um (6000, 0, 0), Kampf-Arena um
  (0, 900, 9000)). Bei einem Treffer baut der Dienst nicht und warnt.
- `MapNeu` trägt die Attribute `Mode`, `Origin`, `PartCount`. Jeder Regions-Ordner trägt `PartCount`. Über dem Budget
  (`Map.budgets`) warnt der Dienst.

## 2. Grundriss

Koordinaten im Map-Rahmen: Ursprung = Mitte Lobby-Platz am Boden, +X = Osten, **-Z = Norden**. Masse in Studs.
Der Weg führt vom Spawn nach Norden: Lobby, Gang, dann vier Ebenen hintereinander.

```
   Norden (-Z)
   z -1834 ┌────────────┐ Abschluss-Wand (30 tief, 90 hoch)
           │ Eiszeit    │ Boden y 18  III / II / I     Seitenwände 30, Wandhöhe 84
   z -1436 ├══ Gürtel ══┤ grosse Glückswand Eiszeit I (z -1424)
           │ Kreide     │ Boden y 12
   z -1028 ├══ Gürtel ══┤ grosse Glückswand Kreide I (z -1016)
           │ Jura       │ Boden y 6
   z  -620 ├══ Gürtel ══┤ grosse Glückswand Jura I (z -608)
           │ Trias      │ Boden y 0     zwischen I/II und II/III je eine kleine Glückswand
   z  -212 └──┐      ┌──┘
              │ Gang │  72 breit, 72 lang
   z  -140 ┌──┘      └──┐ Trichter (offene Nordseite): 140, dann 100 breit
           │   Platz    │ 200 × 200, Terrassen-Berge im Westen, Süden, Osten
   z   256 └────────────┘ Bergkamm
   Süden (+Z)            x von -256 bis 256
```

| Bereich | x | z | Boden y | Höhe |
|---|---|---|---|---|
| Lobby-Platz | -100 bis 100 | -100 bis 100 | 0 | – |
| Terrassen (W, S, O) | 4 Stufen je 24 tief | bis ±196 | Oberkanten 12 / 24 / 36 / 48 | – |
| Tribüne (Süd-Mitte) | -56 bis 56 | 124 bis 196 | 18 Stufen, je 2 hoch, 4 tief | bis 48 |
| Bergkamm | 196 bis 256 (aussen) | dito | – | W 112/134/104, S 104/128/146/120, O 108/140/116 |
| Trichter Band 1 / 2 | offen ±70 / ±50 | -100 bis -120 / -120 bis -140 | 0 | Wände 56 |
| Gang | -36 bis 36 | -140 bis -212 | 0 | Wände 48 (bis ±130, Flanken bis ±256), Torbögen 36 + 8 |
| Ebene (je) | Boden ±100, Wände bis ±130 | 3 Zonen à 120 + 2 Fugen à 4 = 368 | 0 / 6 / 12 / 18 | Wände 70 / 74 / 78 / 84 |
| Gürtel (je) | ±100 | 40 (Rampe 16 + Plattform 24) | steigt 6 | Seitenwände = höhere der Nachbarn |
| Abschluss | ±130 | -1804 bis -1834 | 18 | 90 |
| **Ganze Map** | **-256 bis 256** | **256 bis -1834** | – | **y -4 bis 146** |

### Zonen, Portale, Glückswände

| Etappe | Name | Zone (`Zone`) | z | Boden y | Portal (x, z) | Wand davor (z) | Glück (0 Rebirths) | Weg vom Spawn |
|---|---|---|---|---|---|---|---|---|
| `Trias_1` | Trias I | `Portal_Trias` | -212 bis -332 | 0 | (0, -272) | – | 0 | 333 / 21 s |
| `Trias_2` | Trias II | `Portal_Trias_2` | -336 bis -456 | 0 | (0, -396) | klein -334 | 90 | 456 / 29 s |
| `Trias_3` | Trias III | `Portal_Trias_3` | -460 bis -580 | 0 | (0, -520) | klein -458 | 180 | 580 / 36 s |
| `Jura_1` | Jura I | `Portal_Jura` | -620 bis -740 | 6 | (0, -680) | gross -608 | 300 | 739 / 46 s |
| `Jura_2` | Jura II | `Portal_Jura_2` | -744 bis -864 | 6 | (0, -804) | klein -742 | 420 | 863 / 54 s |
| `Jura_3` | Jura III | `Portal_Jura_3` | -868 bis -988 | 6 | (0, -928) | klein -866 | 540 | 987 / 62 s |
| `Kreide_1` | Kreide I | `Portal_Kreide` | -1028 bis -1148 | 12 | (0, -1088) | gross -1016 | 680 | 1147 / 72 s |
| `Kreide_2` | Kreide II | `Portal_Kreide_2` | -1152 bis -1272 | 12 | (0, -1212) | klein -1150 | 830 | 1271 / 79 s |
| `Kreide_3` | Kreide III | `Portal_Kreide_3` | -1276 bis -1396 | 12 | (0, -1336) | klein -1274 | 980 | 1395 / 87 s |
| `Eiszeit_1` | Eiszeit I | `Portal_Eiszeit` | -1436 bis -1556 | 18 | (0, -1496) | gross -1424 | 1'100 | 1555 / 97 s |
| `Eiszeit_2` | Eiszeit II | `Portal_Eiszeit_2` | -1560 bis -1680 | 18 | (0, -1620) | klein -1558 | 1'300 | 1679 / 105 s |
| `Eiszeit_3` | Eiszeit III | `Portal_Eiszeit_3` | -1684 bis -1804 | 18 | (0, -1744) | klein -1682 | 1'400 | 1803 / 113 s |

- Die Glück-Spalte zeigt nur das Ergebnis von `Worlds.getThreshold(id, 0)` heute. Kein Code liest feste Zahlen:
  Schilder und Attribute holen die Schwelle zur Laufzeit (`Regions/LuckWalls.luau`).
- "Weg vom Spawn" = Luftlinie bis zum Portal und Zeit bei WalkSpeed 16.
- `Map.stageAt(localPos)` liefert die Etappe am Ort. Eine Zone beginnt an der Mitte ihrer Wand (Fuge bzw. Gürtel-Plattform).

### Stationen der Lobby (`Map.stations`)

| Station | Zone | Lage (x, z) | Grösse (B × T × H) | Blick | Hinweis |
|---|---|---|---|---|---|
| Hybrid-Fuser | `Lab` | (0, -8) | 44 × 32 × 26 | Süden (180) | Platz-Mitte, eigene Region `Fuser` |
| Kampf-Tor | `Battle` | (0, 92) | 44 × 16 × 30 | Norden (0) | Südrand, vor der Tribüne |
| Bestenlisten | `Leaderboards` | (-98, 0) | 152 × 4 × 26 | Osten (-90) | Wand am Fuss der West-Terrassen, 9 Tafeln aus `Config/Leaderboards` |
| Shop | `Shop` | (-58, -58) | 26 × 18 × 16 | -135 (zur Mitte) | Nordwest-Ecke |
| Handels-Ecke | `Trade` | (58, -58) | 26 × 18 × 14 | 135 (zur Mitte) | Nordost-Ecke |
| Dino-Park | `Park` | (96, 4) | 32 × 10 × 26 | Westen (90) | Tor am Fuss der Ost-Terrassen |
| VIP-Lounge | `VipLounge` | (-78, 112) | 36 × 22 × 14 | Norden (0) | Haus auf Terrasse 1 (y 12), Tür unten bei (-78, 100) |
| Spawn | – | (44, 58) | 14 × 0.6 × 14 | 20 | schräg vor dem Fuser: Blick auf Fuser und Gang |

`face` = Grad um Y wie `CFrame.Angles(0, rad(face), 0)`: 0 = Norden, 90 = Westen, 180 = Süden, -90 = Osten. Jede
Station hat einen eigenen Rahmen am Boden, lokal -Z = vorne.

## 3. Entscheid: ein Zeitportal pro Zone (12 Portale)

Jede der 12 Zonen hat ein eigenes Portal in ihrer Mitte (Blick nach Süden, zum ankommenden Spieler).

Begründung:
- Die kleinen Glückswände zwischen den Zonen ergeben nur Sinn, wenn hinter jeder Wand etwas Neues wartet. Mit einem
  Portal pro Ebene müsste der Spieler für Stufe III durch zwei Wände zurück zum Portal am Ebenen-Anfang.
- Die Etappen-ID ist eindeutig: `PortalId` = Etappen-ID (`"Jura_2"`). `DrawService` nimmt Etappen-IDs schon an.
- Mehr Ziele auf dem Weg nach Norden: Jede neue Stufe ist ein sichtbarer Fortschritt (Lauf-Belohnung, Referenz 10).

Namen:
- Stufe I behält den alten Zonen-Namen `Portal_<Welt>` (`Portal_Trias` usw.). In `Config/Worlds.luau` ist die
  Welt-ID gleich der Etappe I, und Tutorial, Wegweiser und DrawUI kennen diese Namen
  (`Map.portals.stageOneLegacyName = true`).
- Stufe II und III heissen `Portal_<Etappen-ID>` (`Portal_Jura_2`).
- Jedes Portal-Model trägt zusätzlich `StageId`, `World`, `Stage` (1 bis 3) und `StageOrder` (1 bis 12).

## 4. Glückswände (Datenmodell, Phase 1 nur Platzhalter)

`Map.getLayout().walls` bzw. `Map.getLuckWalls()` rechnet die Wände aus den Ebenen. Keine Liste mit festen Zahlen.

| Feld | Bedeutung |
|---|---|
| `id` | `"Wall_<Etappe>"`, z. B. `Wall_Jura_1` |
| `kind` | `"big"` zwischen zwei Zeitaltern (auf der Gürtel-Plattform), `"small"` zwischen zwei Zonen (in der Fuge) |
| `stageId`, `world` | die Etappe, die diese Wand sperrt (Etappe direkt dahinter) |
| `z`, `floorY`, `halfWidth` | Lage der Wand-Mitte (Map-Rahmen), Bodenhöhe, halbe Breite (= `levels.floorHalf`) |
| `height`, `thickness` | aus `Map.luckWalls.big` / `.small` |

Gebaut (`Regions/LuckWalls.luau`):
- Wand-Teil: Neon, `wallLocked`-Farbe, halbtransparent, `CanCollide = Map.luckWalls.collide` (Phase 1: `false`).
  Attribute `LuckWall = true`, `Kind`, `StageId`, `World`, `Threshold0` (Schwelle bei 0 Rebirths, nur Info). Tag
  `MapLuckWall` (nur live).
- Pfeiler bzw. Pfosten, Schild nach Süden mit Attributen `StageId` und `SignKind = "LuckWall"`.
  - Gross: `"{stage}"` / `"Benötigt {luck} Glück"`.
  - Klein: zwei Schilder `"{stage}: ab {luck} Glück"`.
- Die Schwelle kommt immer aus `Worlds.getThreshold(stageId, 0)` und wird mit `Luck.formatInteger` geschrieben.

Phase 2 (nicht gebaut):
- Client färbt jede Wand nach `Worlds.isUnlocked` (offen: `wallOpen`) und zeigt die eigene Schwelle (Rebirths).
- Server prüft beim Durchgehen und schiebt Spieler ohne Freischaltung um `Map.luckWalls.pushBack` (10) zurück. Für
  diese Prüfung gibt es schon `Map.stageAt(localPos)` bzw. `MapService.stageAt(worldPos)`.

## 5. Verträge (aktiv nur live)

| Vertrag | Wo | Inhalt |
|---|---|---|
| Spawn | `Regions/Lobby` über `Contracts.spawn` | `SpawnLocation` `LobbySpawn`, Tag `LobbySpawn`, `Neutral`, `Duration 0`. Live: `Players.RespawnLocation`, Figur wird beim Start hingesetzt |
| Zonen | `Contracts.zone` + `Contracts.finishZone` | Model mit `Zone`, `Kind`, `DisplayName`, `ActionText`, `AccentColor`, `PortalId` (Portale), `StationId` (Stationen), `MapRegion`, `Placeholder = true`; `ModelStreamingMode = Atomic`; PrimaryPart `PromptAnchor` mit `ZonePrompt`; Marker `Label` mit BillboardGui `NameGui`; Tag `LobbyZone` |
| Portale | `Level.portal` + `Contracts.portalCore` | Teil `Plane` (Neon, Transparenz 0.35, PointLight), Kugeln `Swirl1..3` mit Tag `LobbySwirl` und Attribut `SwirlPhase` |
| Tafeln | `Contracts.board` | Teil `Board_<BoardId>`, Tag `LobbyBoard`, Attribut `BoardId`, `BoardGui > Root > Title, Header (Rank, Name, Value), Row1..10 (Rank, Name, Value), Footer, Status` |
| VIP | `Regions/Lobby` (vip) + `Vip.luau` | Marker `VipOutside` (vor der Tür), `VipInside`, `VipExitAnchor` mit `VipExitPrompt` (`LobbyAction = VipExit`); `ZonePrompt` der Lounge mit `LobbyAction = VipEnter` |

- Zonen-Namen der Stationen wie bisher: `Lab` (Fuser), `Battle`, `Leaderboards`, `Shop`, `Trade`, `Park`, `VipLounge`.
- In der Vorschau tragen Spawn, Zonen und Tafeln die Vorsilbe `Vorschau_`. Es gibt keine Tags, keine Prompts und keinen
  aktiven Spawn.
- `Vip.luau` arbeitet nur live und nur für Prompts unter `MapNeu`. Er nutzt das Remote `Lobby.Notice` mit.
- Das Wegweiser-Attribut (`LobbyGuide`) setzt weiter `LobbyService`. Für die neue Map ist das ein offener Punkt.

## 6. Phase 2: So baust du deinen Bereich

Jede Region ist ein eigenes Modul `MapService/Regions/<Name>.luau` mit `build(rc: Contracts.RegionCtx)`. Es gehört
einem Agenten allein. Reihenfolge: `Map.regionOrder`.

`rc` enthält:
- `folder` (eigener Ordner `MapNeu/<Name>`), `origin` (Map-Nullpunkt), `config` (= `Config/Map`), `layout` (=
  `Map.getLayout()`), `live`, `prefix`;
- `blocks` (Bau-Kontext im Map-Rahmen, zählt die Teile);
- `zones`, `walls`, `spawn` (Ablage für MapService).

Regeln:
1. Nur innerhalb von `rc.layout.regions[<Name>]` bauen (x/z-Rechteck). Die Boden-Oberkante bleibt `floorY` der Ebene,
   damit Gürtel, Wände und `stageAt` passen.
2. Masse nur in `Config/Map.luau` ändern, nie im Bau-Modul. Danach `tools/mapview/layout.py` nachziehen und
   `mapview.py` laufen lassen (die Grundriss-Prüfung muss "ok" melden).
3. Verträge über `Contracts` bauen (`zone`, `finishZone`, `spawn`, `board`, `portalCore`) oder mit genau denselben
   Namen, Attributen und Tags. Zonen-Namen nicht ändern.
4. Portale der Ebenen weiter über `Level.portal(rc, zone, parent)` oder gleichwertig. `zone` kommt aus `level.zones`.
5. Keine festen Glück-Zahlen. Schwellen immer über `Worlds.getThreshold`.
6. Teile-Budget `Map.budgets[<Name>]` einhalten (Handy). MapService warnt beim Überschreiten. Kleine Deko:
   `collide = false`, `shadow = false`.
7. Farben aus `Map.palette` (Stil-System) und `Theme`. Keine eigenen Farben erfinden. `Map.blockout` ist nur für die
   grauen Klötze.
8. Den Python-Port `tools/mapview/scene.py` beim Umbau mitziehen und die Bilder neu rendern.
9. Unsichere Stellen mit `-- STUDIO-TEST:` markieren.

Bau-Hinweise je Ebene stehen in `Map.levels.list[i].highlights` (Trias: roter Sandstein, Salzseen; Jura: Dschungel,
Wasserfälle; Kreide: Basalt, Vulkane in der Ferne; Eiszeit: Schnee, Gletscher, Polarlicht).

## 7. API (`MapService`)

| Funktion | Rückgabe |
|---|---|
| `isEnabled()` | `Map.enabled` |
| `isBuilt()`, `isLive()` | gebaut? live (Verträge aktiv)? |
| `getRoot()` | Ordner `Workspace.MapNeu` oder `nil` |
| `getOrigin()` | Map-Nullpunkt (Welt) |
| `toLocal(worldPos)` | Position im Map-Rahmen |
| `stageAt(worldPos)` | Etappen-ID am Ort oder `nil` |
| `getSpawn()` | `SpawnLocation` (nur live) |
| `getZone(zoneName)` | Zonen-Model |
| `getLuckWall(wallId)` | Teil der Glückswand (`"Wall_Jura_1"`) |

`Config/Map.luau` (geteilt, Client und Server): `getLayout()`, `getZone(id)`, `getLevel(worldId)`, `getLuckWalls()`,
`getStation(id)`, `stageAt(localPos)`, `portalZoneName(stageId)`, `getOrigin(preview)`, `findKeepOutConflict(origin)`,
`fill(template, values)`.

## 8. Renderer `tools/mapview`

```
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py                 # alle Bilder nach build/mapview/
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py --out <Ordner> karte spawn
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py --list
```

| Ansicht | Bild | Inhalt |
|---|---|---|
| `karte` | `01_karte.png` | ganze Map von oben (Norden rechts), Bereiche, Schwellen, Wände, Masskette |
| `lobby` | `02_lobby_oben.png` | Lobby von oben (Norden oben), Stationen, Spawn mit Blickrichtung, Masse |
| `spawn` | `03_spawn.png` | Blick vom Spawn (Kamera hinter der Figur) |
| `gang` | `04_gang.png` | Blick vom Platz in den Gang bis Trias I |
| `ebene` | `05_ebene_trias.png` | Trias von nah: Zonen, Portale, kleine Wände |
| `wand` | `06_glueckswand.png` | grosse Glückswand Jura I mit Gürtel |
| `vogel` | `07_vogelschau.png` | ganze Map schräg von Südosten |

Angenähert: Licht, Schatten und Dunst. Schrift-Ersatz: Segoe UI Black statt LuckiestGuy, Arial Rounded statt
FredokaOne. Die Bilder vermerken das.

## 9. Offene Punkte

- **Lexikon** hat keine Station. Es liegt im HUD-Index. Falls eine Ecke gewünscht ist: Phase 2 Lobby.
- **Lange Wege:** Eiszeit III liegt etwa 1800 Studs (rund 113 s) vom Spawn. Schnellreise (Teleport zur höchsten offenen
  Etappe oder Portal-Netz in der Lobby) entscheiden.
- **Wegweiser** (`LobbyGuide`, Tutorial) kennt nur die alten Zonen. Umstellung auf die neue Map in Phase 2.
- **DrawUI** registriert `Portal_<Welt>`-Zonen für die Welten in `Portals.order`. Für `Portal_<Etappe>` greift der
  Ersatzweg über das Attribut `PortalId` (`LobbyController` öffnet `DrawUIController.open(PortalId)`). In Studio prüfen.
- **Glückswände:** Server-Prüfung, Zurückschieben und Client-Färbung fehlen (Phase 2).
- **Licht und Atmosphäre** setzt die Map noch nicht. `LightingSetup` der alten Lobby bleibt aktiv.
- **Leistung:** ferne Ebenen sind dauernd geladen. Für Handys StreamingEnabled bzw. Streaming-Radius und LOD für
  Fern-Landmarken prüfen.
- **Umschalten:** `LobbyService` baut weiter die alte Lobby. Für den Live-Betrieb muss Phase 2 sie abschalten (sonst
  zwei Spawns).
- Ausserhalb der Map gibt es noch kein Gelände (die Schlucht schwebt). Phase 2 baut Hintergrund und Horizont.

## 10. Studio-Testliste (nach dem Einschalten)

1. `Map.enabled = true`, `mode = "auto"`: Vorschau bei x -1600, Log `[Map] gebaut (preview) ...`, keine Warnung.
2. Teile je Region (`PartCount`) unter dem Budget.
3. `mode = "live"` mit abgeschaltetem `LobbyService`: Spawn auf `LobbySpawn`, Blick auf Fuser und Gang.
4. Zonen-Prompts der Stationen öffnen die gewohnten Fenster. Portal-Prompts öffnen die Ziehung der richtigen Etappe.
5. `PortalLocks` verhüllt gesperrte Portale vor `Plane`. Die Kugeln kreisen.
6. Bestenlisten füllen sich (`Boards.luau`).
7. VIP: Besitzer kommen hinein und hinaus, andere bekommen den Hinweis.
8. Glückswände: Schilder lesbar, Schwellen stimmen mit `Worlds.getThreshold` überein, alle laufen durch (Phase 1).
