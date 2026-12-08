# Neue Map: Main Lobby mit Riesen-Arena, 4 Zeitalter (Neubau Phase 2, Stufe A Graubox)

Stand 08.12.2026. Auftrag: `referenzen/Map-Lobby-Arena_Prompt.md`. Vorlage: `referenzen/Referenzen/13_Main-Lobby-Arena.png`.
Der Ordner `referenzen/` ist lokal und gitignored.

Die neue Map ist **ausgeschaltet** (`Map.enabled = false`). Die alte Lobby von `LobbyService` läuft unverändert weiter.
Stufe A liefert graue Klötze, Masse, Verträge und die Reise-Logik zwischen den Zeitaltern. Stufe B liefert Optik,
Materialien, Deko und Licht.

Die Map ist noch **nicht in Studio gelaufen**. Geprüft sind nur `rojo build`, `check_requires` und der Python-Nachbau.
Unsichere Stellen tragen `-- STUDIO-TEST:`.

Entscheide dazu: `docs/NEUBAU_ENTSCHEIDE.md`, Abschnitt "Map: Main Lobby mit Riesen-Arena".

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Map.luau` | Alle Masse, Farben, Themes, Texte, Stationen und Zeitalter. Dazu `Map.getLayout()` (abgeleitete Lagen). Eine Quelle für Luau und Python |
| `src/server/Services/MapService/init.luau` | Dienst: Schalter, Betriebsart, Bau je Zeitalter in `Workspace.MapNeu/<Zeitalter>/<Region>`, Teile-Budget, Spawns, API |
| `.../MapService/Blocks.luau` | Bau-Helfer: `part`, `box`, `rect`, `along` (Wand entlang einer Kante), `gable`, `ring`, `marker`, `sign`, `prompt`, Licht, Name |
| `.../MapService/Contracts.luau` | Verträge: Zone, Spawn, Bestenlisten-Tafel, Portal-Kern (`Plane`, `LobbySwirl`) |
| `.../MapService/Travel.luau` | Reisen zwischen den Zeitaltern: Portal-Prompt, Sperr-Haken, Teleport, Spieler-Attribute |
| `.../MapService/Teleport.luau` | Versetzen eines Spielers, Prüfung "im Kampf oder Handel" |
| `.../MapService/Vip.luau` | VIP-Zutritt im Live-Betrieb |
| `.../MapService/Regions/Backdrop.luau` | Wiese, Wald-Blöcke, Berg-Ring |
| `.../MapService/Regions/Lobby.luau` | Platz, Mauer, Tribüne, Glaswand, Bänke, Spawn, alle Stationen ausser der Fusions-Maschine |
| `.../MapService/Regions/Fuser.luau` | Fusions-Maschine (Zone `Lab`) |
| `.../MapService/Regions/Arena.luau` | abgesenkte Arena: Sandboden, Mauern, Zaun, Tribünen, Masten, Mittelkreis, Krater, Kampf-Marker |
| `tools/mapview/` | Python-Renderer, siehe Abschnitt 8 |

Gelöscht wurden: `Level.luau`, `Regions/Corridor.luau`, `Regions/Trias.luau`, `Regions/Jura.luau`, `Regions/Kreide.luau`,
`Regions/Eiszeit.luau` und `Regions/LuckWalls.luau`. Die Map hat keine Ebenen, keinen Gang, keine Zonen I/II/III und keine
Glückswände mehr.

## 1. Schalter und Betriebsart

| Wert | Standard | Wirkung |
|---|---|---|
| `Map.enabled` | `false` | `false`: MapService baut nichts. `true`: Bau beim `Init` |
| `Map.mode` | `"auto"` | `auto`: Steht `Workspace.Lobby` (alte Lobby), wird eine Vorschau gebaut, sonst live. `live` und `preview` erzwingen die Betriebsart |
| `Map.folderName` | `"MapNeu"` | Ordner in `Workspace` |
| `Map.preview.offset` | `{-1600, 0, 0}` | Die Vorschau verschiebt alle Zeitalter um 1600 Studs nach Westen |
| `Map.preview.namePrefix` | `"Vorschau_"` | Vorsilbe für Vertrags-Namen in der Vorschau |

- **Live:** Die Verträge sind aktiv: Tags, `ZonePrompt`, Spawns, `RespawnLocation`, VIP und Reisen. Live erst
  einschalten, wenn `LobbyService` die alte Lobby nicht mehr baut. Sonst gibt es zwei `LobbySpawn` und doppelte Zonen.
- **Vorschau:** Die Klötze sind gleich, aber es gibt keine Tags und keine Prompts. Die Spawns sind aus, und die Namen
  tragen die Vorsilbe. So stört die Vorschau die laufende Lobby nicht.
- Vor dem Bau prüft `Map.findKeepOutConflict` die freien Bereiche (`Map.keepOut`). Das sind der Park um (6000, 0, 0) und
  der alte Kampf-Ort um (0, 900, 9000). Bei einem Treffer baut der Dienst nicht und warnt.
- `MapNeu` trägt die Attribute `Mode` und `PartCount`. Jeder Zeitalter-Ordner trägt `Age`, `Origin` und `PartCount`.
  Jeder Regions-Ordner trägt `PartCount`. Liegt eine Region über dem Budget (`Map.budgets`), warnt der Dienst.

## 2. Vier Zeitalter, ein Bauplan

Jedes Zeitalter ist **dieselbe** Lobby mit Arena und Kulisse: gleiche Masse, gleiche Stationen. Nur das Theme
(`Map.themes`) unterscheidet sich. Die Kopien liegen weit auseinander. Der Nullpunkt jeder Kopie ist ein Config-Wert
(`Map.ages[i].origin`).

| Zeitalter | Nullpunkt (Welt, live) | Theme (Graubox) | Portal führt nach |
|---|---|---|---|
| Trias (Heim) | (0, 0, 0) | rötlich-trocken: Boden `#C98A5A`, Pflaster `#EED9AE`, Fels `#9C5A3C` | Jura |
| Jura | (0, 0, -4000) | sattgrün: Boden `#4AAE34`, Wasser-Akzent `#39C4FF` | Kreide |
| Kreide | (0, 0, -8000) | warm-vulkanisch: Basalt `#5A4E4A` / `#3E3434`, Glut-Kappen `#FF8A3D` | Eiszeit |
| Eiszeit | (0, 0, -12000) | weiss-blau: Boden `#E8F4FF`, Eis `#8FB8D8` | – (letztes Zeitalter, Portal dauerhaft zu) |

- Eine Kopie reicht von x -900 bis 900 und von z -700 bis 1150 (y -44 bis 260). Der Abstand von 4000 lässt also
  2150 Studs Luft. In der Vorschau sind alle Kopien um x -1600 verschoben.
- `Map.ageAt(worldPos)` und `MapService.ageAt` liefern das Zeitalter an einer Weltposition.

## 3. Grundriss und Masse (ein Zeitalter, lokal)

Koordinaten: Der Ursprung liegt in der Mitte des Lobby-Platzes auf Bodenhöhe. +X zeigt nach Osten, **-Z nach Norden**.
Die Lobby liegt im Norden, die Arena im Süden (+Z). Masse in Studs, 1 m = 3,5 Studs (`Map.scale.studsPerMeter`).

```
   Norden (-Z)
   z -124  ┌──────┐  Tribüne 120 breit (6 Reihen, VIP-Loge oben, Dach 32)
   z  -80 ┌┴──────┴┐  Eier-Shop: 10 Eier vor der Tribüne, Spawn bei z -54
          │ Lobby  │  Platz 240 × 160, Ecken vorne abgeschrägt (30)
 Park-    │ Portal │  Bestenlisten (-88, -62), Portal (0, -8), Fusion (84, -28),
 Nische ──┤        │  Handel (-104, 36), Park-Portal in der Nische x -162..-120
   z   80  \______/   Bänke z 62..74, Glaswand 180 breit, 60 hoch
   z   82 ┌────────┐
          │ Arena  │  Sand 400 × 310 (Achteck), Boden y -40, Mauer 100 hoch (Krone y 60)
          │        │  Tribünen aussen W/O/S, 4 Flutlichtmasten 110
   z  392 └────────┘
   Süden (+Z)    Rundherum Wiese, 3 Wald-Ringe, 18 Berge (Höhe 110 bis 260)
```

| Mass | Studs | Meter | Hinweis |
|---|---|---|---|
| Lobby-Platz | 240 × 160 | 68,6 × 45,7 | Fläche 37 500 Studs² (ohne Ecken, ohne Tribüne und Nische) |
| Arena (Sand, innen) | 400 × 310 | 114,3 × 88,6 | Fläche 113 800 Studs², Ecken abgeschrägt |
| **Verhältnis Arena / Lobby** | **3,03** | | Auftrag: mindestens 3 |
| Arena-Boden | y -40 | -11,4 | Die Arena ist abgesenkt |
| Arena-Mauer | 100 hoch (y -40 bis 60) | 28,6 | > Riesen-Dino 25 m = 87,5 Studs. Die Mauer ragt nur 60 über den Lobby-Boden |
| Glaswand | 180 breit, 60 hoch | 51,4 × 17,1 | Oben bündig mit der Mauerkrone |
| Tribüne | 120 × 44, oben y 18 | 34,3 × 12,6 | VIP-Loge oben auf dem Laufgang |
| Fusions-Maschine | 68 × 68, 42 hoch | 19,4 × 12 | |
| Zeitalter-Portal | Ring 36 Durchmesser, Höhe 39 | | Strudel-Scheibe 25 |
| Flutlichtmasten | 110 hoch | 31,4 | An den 4 abgeschrägten Ecken, aussen |
| Berge | 110 bis 260 hoch | bis 74 | Ring um (0, 150), Radius 700 × 640 |
| Arena-Mitte | (0, -40, 237) | | Marker `ArenaCenter`; Kämpfer bei x ±80 (`FighterA`, `FighterB`) |

**Wegzeiten** vom Spawn (0, -54) zum Prompt jeder Station. Gerechnet in Luftlinie mit 16 Studs/s (Standard-WalkSpeed).
Die Werte rechnet `tools/mapview/mapview.py` bei jedem Lauf.

| Ziel | Studs | Sekunden |
|---|---|---|
| Eier-Shop (Shop) | 13 | 0,8 |
| Zeitalter-Portal (AgePortal) | 36 | 2,2 |
| Fusions-Maschine (Lab) | 48 | 3,0 |
| VIP-Loge (VipLounge) | 57 | 3,6 |
| Bestenlisten (Leaderboards) | 85 | 5,3 |
| Kampf-Terminal (Battle) | 120 | 7,5 |
| Handels-Ecke (Trade) | 130 | 8,1 |
| Park-Portal (Park) | 153 | 9,6 |
| Platz quer (West bis Ost) | 240 | 15,0 |
| Tribüne hinten bis Glaswand | 204 | 12,8 |

Die Reise zwischen den Zeitaltern ist ein Teleport. Sie kostet keine Laufzeit.

### Stationen (`Map.stations`)

| id | Zone (Vertrag) | Region | Lage (x, z) | Blick | Inhalt |
|---|---|---|---|---|---|
| `EggShop` | `Shop` | Lobby | (0, -80) | Süden | Tribüne, 10 Eier auf Sockeln (Attribut `PackId`, Marker `EggPrompt` für Stufe B) |
| `Leaderboards` | `Leaderboards` | Lobby | (-88, -62) | schräg zur Mitte | 2 Tafeln mit allen 9 Listen (5 + 4), je Liste ein `LobbyBoard` |
| `AgePortal` | `AgePortal` (neu) | Lobby | (0, -8) | Norden (Spawn-Seite) | Steinring, Strudel `Plane`, Sperre `LockBarrier` + `LockSign` |
| `Fusion` | `Lab` | Fuser | (84, -28) | Westen | Podest, Treppe, Glaszylinder, Tanks, Rohre, Pulte |
| `ParkPortal` | `Park` | Lobby | (-150, -2) | Osten | Ovales Portal in der Nische ausserhalb der Westmauer |
| `BattleTerminal` | `Battle` | Lobby | (0, 72) | Norden | Pult im Mittelgang der Bänke, vor der Glaswand |
| `Trade` | `Trade` | Lobby | (-104, 36) | Osten | Handels-Ecke an der Westmauer |
| `VipLounge` | `VipLounge` | Lobby | (0, -119), y 18 | Süden | Loge oben auf der Tribüne, Tür zur Treppe |

`Lexicon` hat keine Station. Das Lexikon liegt im HUD ("Lexikon"-Knopf).

## 4. Verträge (nur live aktiv)

| Vertrag | Wo | Wer liest ihn |
|---|---|---|
| `SpawnLocation` "LobbySpawn" (Name und Tag) | nur Heim-Zeitalter (Trias) | ParkService, Meteor, ShopFx, LobbyController |
| `SpawnLocation` "AgeSpawn_<Zeitalter>" | Jura, Kreide, Eiszeit | Travel |
| Tag "AgeSpawn" + Attribut `Age` | alle 4 Spawns. Nur der Heim-Spawn ist `Enabled` | Travel, `MapService.getSpawn(ageId)` |
| Zonen-Model mit Tag "LobbyZone" | jede Station | LobbyController, DrawUI, Tutorial |
| … Attribute `Zone`, `Kind`, `DisplayName`, `ActionText`, `AccentColor`, `Age`, `MapRegion`, `Placeholder` | | |
| … PrimaryPart "PromptAnchor" mit ProximityPrompt "ZonePrompt" | | |
| Zone `AgePortal`: Attribut `TargetAge` (leer im letzten Zeitalter), Prompt-Attribut `LobbyAction = "AgeTravel"` | Portal | Travel (Server) |
| Teil "Plane" und Kugeln mit Tag "LobbySwirl" (Attribut `SwirlPhase`) | Zeitalter-Portal, Park-Portal | Portal-Animation (Client) |
| Teile mit Attribut `LockVisual = true` (`LockBarrier`, `LockSign`) | Zeitalter-Portal | Stufe B: Client blendet sie bei `NextAgeOpen` aus |
| Teil mit Tag "LobbyBoard", Attribut `BoardId`, SurfaceGui `BoardGui` | Bestenlisten | `Boards.luau` (unverändert) |
| Marker `VipInside`, `VipOutside`, `VipExitAnchor`; Prompt-Attribut `LobbyAction = "VipEnter"` / `"VipExit"` | VIP-Loge | `Vip.luau` |
| Marker `ArenaCenter`, `FighterA`, `FighterB`; Ordner-Attribute `ArenaOrigin`, `UseForBattles` | Arena | später der Kampf-Client |

Die Zonen-Namen sind dieselben wie bisher: `Shop`, `Leaderboards`, `Lab`, `Park`, `Battle`, `Trade`, `VipLounge`. Neu ist
`AgePortal`. Zieh-Portale (`Portal_<Welt>` mit `PortalId`) gibt es in der neuen Map nicht mehr.

## 5. Reisen zwischen den Zeitaltern (`Travel.luau`)

- Das Zeitalter-Portal führt immer in die Lobby des **nächsten** Zeitalters. Das Portal im letzten Zeitalter ist
  dauerhaft zu.
- **Sperre:** Die Map kennt keine Anforderung. Sie fragt die Spiellogik über einen Haken:

  ```lua
  MapService.setAgeGate(function(player, fromAge, toAge)
      return ok, "Hinweis-Text bei Sperre (optional)"
  end)
  ```

  Ohne Haken gilt `Map.agePortal.openWithoutGate` (Standard `false` = gesperrt). Wirft der Haken einen Fehler, gilt das
  Portal als gesperrt.
- **Ablauf am Portal** (Server):
  1. Der Prompt mit `LobbyAction = "AgeTravel"` wird ausgelöst.
  2. Der Server prüft den Abstand (+ `serverDistanceSlack` 12), das Rate-Limit "Map.Travel" und den Cooldown (2 s).
  3. Ist der Spieler im Kampf oder Handel, kommt der Hinweis `ageBusy`.
  4. Danach prüft der Server den Haken. Ergebnis: Teleport zum Spawn des Ziels, sonst Hinweis `ageLocked` oder
     `ageLast` über das Remote `Lobby.Notice`.
- **Rebirth:** Der Knopf ruft `MapService.teleportToAge(player, "Trias")`. Das setzt `RespawnLocation` und das Attribut
  `Age` und versetzt den Spieler auf den Spawn.
- **Spieler-Attribute** (Server setzt, Client liest): `Age` (aktuelles Zeitalter, Start: Trias) und `NextAgeOpen`
  (Portal offen?). Nach jeder Änderung an der Freischaltung muss die Spiellogik `MapService.refreshAgeGate(player)`
  rufen.
- **Sperre sichtbar:** Die rote Barriere vor dem Strudel und das Schild "Gesperrt" stehen in Stufe A fest. Stufe B
  blendet sie pro Spieler über `NextAgeOpen` aus.

## 6. API

**`MapService`** (Server, wartet nie):

| Funktion | Rückgabe |
|---|---|
| `isEnabled()`, `isBuilt()`, `isLive()` | Schalter, gebaut, live |
| `getRoot()` | `Workspace.MapNeu` oder `nil` |
| `getAgeOrigin(ageId?)` | Nullpunkt eines Zeitalters (Standard: Heim-Zeitalter) |
| `ageAt(worldPos)` | Zeitalter an einer Weltposition oder `nil` |
| `getSpawn(ageId?)` | `SpawnLocation` (nur live) |
| `getZone(zoneName, ageId?)` | Zonen-Model |
| `getPoint(name, ageId?)` | Marker, z. B. `ArenaCenter`, `FighterA`, `FighterB` |
| `getArenaOrigin(ageId?)` | Mitte des Arena-Bodens (Welt) |
| `getAgeOf(player)` | Attribut `Age`, sonst Heim-Zeitalter |
| `teleportToAge(player, ageId)` | `true`, wenn versetzt (nur live) |
| `setAgeGate(fn?)` | Haken `fn(player, fromAge, toAge) -> (boolean, string?)` |
| `canEnterNext(player)` | `(ok, Hinweis?, Ziel?)` |
| `refreshAgeGate(player)` | setzt `NextAgeOpen` neu |

**`Config/Map.luau`** (geteilt, Client und Server): `getLayout()`, `getAge(id)`, `nextAge(id)`, `firstAge()`,
`getTheme(id)`, `getAgeOrigin(id, preview?)`, `ageAt(worldPos, preview?)`, `getArenaOrigin(id?, preview?)`,
`getStation(id)`, `findKeepOutConflict(preview?)` und `fill(template, values)`.

## 7. Kampf-Ort (NICHT umgezogen)

Die Kämpfe laufen weiter client-seitig beim alten Ort (0, 900, 9000). Die neue Arena ist nur als Ort und Masse
vorbereitet:
- `Map.arena.useForBattles = false` und `Map.arena.legacyOrigin = {0, 900, 9000}`.
- `Map.getArenaOrigin(Zeitalter)` liefert die Arena-Mitte, für Trias (0, -40, 237).

Diese Dateien nutzen den alten Ort:

| Datei | Stelle |
|---|---|
| `src/client/Controllers/BattleUIController/Settings.luau` | Zeile 183 (`arena.origin`) |
| `src/client/Controllers/BattleUIController/Arena.luau` | Zeile 322, Kommentar Zeile 6 |
| `docs/systeme/Battle.md` | Zeilen 217, 233 |
| `docs/NEUBAU_BESTAND.md` | Zeile 44 |
| `tools/lobbyview/lobbyview.py` | Zeilen 290, 415 |
| `src/shared/Config/Map.luau` | `arena.legacyOrigin`, `keepOut` "Kampf-Arena (alt)" |

**Vorschlag Arena-Typen** (`Map.arena.types`, Daten für Stufe B): Es bleibt eine Arena, nur der Boden wechselt je Kampf.
- **Land:** Sand, so wie gebaut.
- **Wasser:** Zwei flache Becken fluten.
- **Luft:** Felsinseln schweben, die Kamera steht höher.

## 8. Renderer `tools/mapview`

```
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py                  # alle Bilder nach build/mapview/
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py --out <Ordner> uebersicht spawn
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py --list
"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/scene.py                    # Teile je Region und Zeitalter
```

- `mapcfg.py` liest die Config, `layout.py` ist der Port von `getLayout` mit Bauplan-Prüfung und Massen, `scene.py`
  ist der Port der Bau-Module und `mapview.py` macht die Ansichten.
- `geom.py`, `render.py` und `texts.py` stammen aus `tools/lobbyview`.
- Jeder Lauf druckt die Prüfung (Verhältnis ≥ 3, Mauer > Riesen-Dino, Glas bündig, Stationen auf dem Platz, Spawn,
  Zonen, keine Überlappung der Zeitalter, freie Bereiche), die Masse und die Wegzeiten.

| Ansicht | Bild | Inhalt |
|---|---|---|
| `uebersicht` | `01_uebersicht.png` | Trias schräg von oben (Süden), wie das Referenzbild, alle Namen |
| `draufsicht` | `02_draufsicht.png` | Draufsicht mit Massketten, Flächen, Verhältnis, Wegzeiten |
| `spawn` | `03_spawn.png` | Augenhöhe am Spawn, Blick nach Süden |
| `baenke` | `04_baenke_arena.png` | Von den Bänken durch die Glaswand; Avatar, 5-m-Dino und 25-m-Dino in der Arena |
| `zurueck` | `05_arena_zurueck.png` | Aus der Arena zurück zur Lobby, mit Vergleichsfiguren |
| `trias`, `jura`, `kreide`, `eiszeit` | `06` bis `09_uebersicht_<zeitalter>.png` | Je Zeitalter dieselbe Übersicht im eigenen Theme |

Teile je Zeitalter (Budget-Zählung mit Markern): Backdrop 259/300, Lobby 226/420, Fuser 16/60, Arena 71/160. Davon sind
540 sichtbare Teile. Die vier Kopien zusammen sind rund 2300 Teile.

Angenähert sind Licht, Schatten (Projektion auf y = 0) und Dunst. Als Schrift-Ersatz dienen Segoe UI Black statt
LuckiestGuy und Arial Rounded statt FredokaOne.

## 9. Abweichungen vom Referenzbild

- **Arena kleiner als im Bild:** Im Bild ist die Arena etwa 1,7-mal so gross wie die Lobby. Der Auftrag verlangt ≥ 3.
  Darum ist der Platz kleiner gewählt (240 × 160), und die Arena-Breite beträgt das 1,67-Fache der Platzbreite.
- **Arena abgesenkt:** Die Mauer muss höher als 87,5 sein. Der Boden liegt deshalb bei -40, und die Mauer ragt nur 60
  über die Lobby. Die Bänke stehen dicht an der Glaswand (z 62 bis 74), damit man die Arena-Mitte sieht.
- **Bestenlisten:** 2 grosse Tafeln zeigen alle 9 Listen. Das Bild zeigt nur 2 einfache Tafeln.
- **Lexikon** hat keine Station, sondern einen HUD-Knopf. Die **VIP-Loge** liegt oben auf der Tribüne, der **Handel**
  an der Westmauer.
- **Park-Portal:** Es steht in einer Nische ausserhalb der Westmauer. So bleibt der Platz frei.
- **Kulisse:** Berge und Wald sind in Stufe A Keile und Quader. Tribünen um die Arena gibt es nur im Westen, Osten und
  Süden, weil im Norden die Glaswand steht.
- **Masten** stehen aussen an den abgeschrägten Ecken. Dazu kommen Lampen an den Glas-Ecken.

## 10. Offene Punkte

- **Stufe B:** Materialien, Deko, Bäume, Licht und Atmosphäre fehlen noch. Die Sperre muss pro Spieler ausgeblendet
  werden (`NextAgeOpen`). Dazu kommen eigene Kauf-Punkte an den Eiern (`EggPrompt`) und die Arena-Typen.
- **Spiellogik auf 4 Zeitalter umstellen:** Liste in `docs/NEUBAU_ENTSCHEIDE.md`. Bis dahin ist das Portal gesperrt
  (kein Haken).
- **Umschalten:** `LobbyService` baut weiter die alte Lobby. Für den Live-Betrieb muss er abgeschaltet werden.
- **Kampf-Umzug:** `useForBattles` und der Kampf-Client folgen später (Abschnitt 7).
- **Leistung:** 4 Kopien mit je rund 570 Teilen sind dauernd geladen. StreamingEnabled bzw. den Streaming-Radius prüfen.
  Die Kopien liegen 4000 Studs auseinander.
- **LobbyController** kennt die Zone `AgePortal` noch nicht. Er zeigt den Ersatz-Hinweis. Die Reise selbst läuft auf dem
  Server.

## 11. Studio-Testliste (nach dem Einschalten)

1. `Map.enabled = true`, `mode = "auto"`: 4 Vorschau-Kopien bei x -1600, Log ohne Warnung, `PartCount` unter dem Budget.
2. `mode = "live"` mit abgeschaltetem `LobbyService`: Spawn auf `LobbySpawn` in Trias, Blick auf das Portal und die
   Arena.
3. Die Zonen-Prompts öffnen die gewohnten Fenster (Shop, Lab, Park, Battle, Trade). Die Bestenlisten füllen sich.
4. Zeitalter-Portal ohne Haken: Hinweis "gesperrt", kein Teleport. Mit Haken `true`: Teleport nach Jura, `Age = "Jura"`.
   Nach dem Tod respawnt der Spieler in Jura.
5. Eiszeit-Portal: Hinweis "letztes Zeitalter". `teleportToAge(player, "Trias")` bringt den Spieler zurück.
6. VIP: Besitzer kommen hinein und hinaus, andere bekommen den Hinweis.
7. Sicht von den Bänken: Arena-Mitte und Kämpfer sichtbar. Ein Riesen-Dino (87,5) bleibt unter der Mauerkrone.
