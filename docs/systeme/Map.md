# Neue Map: Main Lobby mit Riesen-Arena, 4 Zeitalter (Neubau Phase 2, Stufe A Graubox)

Stand 08.12.2026. Auftrag: `referenzen/Map-Lobby-Arena_Prompt.md`. Vorlage: `referenzen/Referenzen/13_Main-Lobby-Arena.png`.
Der Ordner `referenzen/` ist lokal und gitignored.

Die neue Map ist seit 09.12.2026 **eingeschaltet** (`Map.enabled = true`, `mode = "auto"`). `LobbyService` baut die alte Lobby dann nicht mehr (`newMapReplacesLobby`), setzt aber weiter Grundlicht, Hinweise und Wegweiser. Zurück zur alten Lobby: `Map.enabled = false`. In Studio noch nicht geprüft.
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
| `.../MapService/Regions/Backdrop.luau` | Wiese, Wald-Blöcke, Berg-Ring |
| `.../MapService/Regions/Lobby.luau` | Platz, Mauer, Eier-Tribüne mit 28 Eiern, Glaswand, Bänke, Spawn, alle Stationen ausser der Fusions-Maschine |
| `.../MapService/Regions/Fuser.luau` | Fusions-Maschine (Zone `Lab`) |
| `.../MapService/Regions/Arena.luau` | abgesenkte Arena: Sandboden, Mauern, Zaun, Tribünen, Masten, Mittelkreis, Krater, Kampf-Marker |
| `tools/mapview/` | Python-Renderer, siehe Abschnitt 8 |

Gelöscht wurden: `Level.luau`, `Regions/Corridor.luau`, `Regions/Trias.luau`, `Regions/Jura.luau`, `Regions/Kreide.luau`,
`Regions/Eiszeit.luau` und `Regions/LuckWalls.luau`. Die Map hat keine Ebenen, keinen Gang, keine Zonen I/II/III und keine
Glückswände mehr. Mit der Eier-Tribüne (09.12.2026) entfällt die VIP-Loge der neuen Map: `MapService/Vip.luau` ist
gelöscht, die Station `VipLounge`, `Map.vip` und die VIP-Marker gibt es nicht mehr. Die VIP-Gamepass-Vorteile ausserhalb
der Map bleiben, ebenso die alte Lobby (`LobbyService`, `Config/Lobby`).

## 1. Schalter und Betriebsart

| Wert | Standard | Wirkung |
|---|---|---|
| `Map.enabled` | `false` | `false`: MapService baut nichts. `true`: Bau beim `Init` |
| `Map.mode` | `"auto"` | `auto`: Steht `Workspace.Lobby` (alte Lobby), wird eine Vorschau gebaut, sonst live. `live` und `preview` erzwingen die Betriebsart |
| `Map.folderName` | `"MapNeu"` | Ordner in `Workspace` |
| `Map.preview.offset` | `{-1600, 0, 0}` | Die Vorschau verschiebt alle Zeitalter um 1600 Studs nach Westen |
| `Map.preview.namePrefix` | `"Vorschau_"` | Vorsilbe für Vertrags-Namen in der Vorschau |

- **Live:** Die Verträge sind aktiv: Tags, `ZonePrompt`, Kauf-Prompts der Eier, Spawns, `RespawnLocation` und Reisen. Live erst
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
| Trias (Heim) | (0, 0, 0) | rötlich-trocken, Wüste/Steppe: Boden `#C98A5A`, Pflaster `#EED9AE`, roter Sandstein `#9E4A30`, Arena-Sand `#E8BC86` mit roten Steinen `#B4502E` | Jura |
| Jura | (0, 0, -4000) | sattgrün, üppig: Boden `#4AAE34`, Wasser `#39C4FF`, Arena-Erde `#8E6E46` mit Gras-Flecken `#5DAE3A`, Mauern Schiefer | Kreide |
| Kreide | (0, 0, -8000) | warm-vulkanisch: Basalt `#5A4E4A` / `#3A302E`, Arena-Basalt `#4C4240`, Lava `#FF6A1A`, Blüten `#E8A0C0` | Eiszeit |
| Eiszeit | (0, 0, -12000) | weiss-blau: Boden `#E8F4FF`, Arena-Schnee `#F2F7FC` mit Eis `#A8DCF4`, Fels `#6E8FB0` | – (letztes Zeitalter, Portal dauerhaft zu) |

- Eine Kopie reicht von x -900 bis 900 und von z -700 bis 1150 (y -44 bis 260). Der Abstand von 4000 lässt also
  2150 Studs Luft. In der Vorschau sind alle Kopien um x -1600 verschoben.
- `Map.ageAt(worldPos)` und `MapService.ageAt` liefern das Zeitalter an einer Weltposition.
- Theme-Schlüssel (Map-Polish 09.12.2026, angehängt, nichts umbenannt): `sandAlt` (zweite Arena-Boden-Farbe),
  `ageColor` (Leitfarbe = Banner), `portal` (Portal-Kugel/-Strudel), `portalGlow` (Leuchtsteine am Portal), nur
  Kreide `lava`, nur Eiszeit `ice`. Leser setzen einen Ersatzwert. Geändert: `matSand` (Trias Sand, Jura Ground,
  Kreide Basalt, Eiszeit Snow), `matConcrete` (Trias Sandstone, Jura Slate, Kreide Basalt), `matRock` Trias Sandstone.

## 3. Grundriss und Masse (ein Zeitalter, lokal)

Koordinaten: Der Ursprung liegt in der Mitte des Lobby-Platzes auf Bodenhöhe. +X zeigt nach Osten, **-Z nach Norden**.
Die Lobby liegt im Norden, die Arena im Süden (+Z). Masse in Studs, 1 m = 3,5 Studs (`Map.scale.studsPerMeter`).

Map-Polish 09.12.2026 (Entscheid des Nutzers): Der Platz ist grösser (320 × 210 statt 240 × 160). Die Regel "Arena
mindestens 3× Platz-Fläche" fällt weg. Die Fusions-Maschine steht in der Nordost-Ecke, das Zeitalter-Portal ist neu
(3 Rippen mit schwebender Kugel). Entscheid: `docs/NEUBAU_ENTSCHEIDE.md`.

```
   Norden (-Z)
   z -288  ╭──────╮  Eier-Tribüne (Design B): 4 Felsterrassen im Bergmassiv (Trias unten, Eiszeit
   z -105 ┌╯──────╰┐  oben), je 7 Eier, hinten 382 breit, oben y 52, Grotte; Spawn bei z -80
          │ Lobby  │  Platz 320 × 210, Ecken vorne abgeschrägt (70)
 Park-    │ Portal │  Bestenlisten NW (-112, -60), Fusion NO (112, -60), Portal (0, -8),
 Nische ──┤        │  Handel SW (-116, 62), Park-Portal in der Nische x -202..-160
   z  105  \______/   Bänke z 87..99, Glaswand 180 breit, 60 hoch
   z  107 ┌────────┐
          │ Arena  │  Sand 400 × 310 (Achteck), Boden y -40, Mauer 100 hoch (Krone y 60)
          │        │  Tribünen aussen W/O/S, 4 Flutlichtmasten 110
   z  417 └────────┘
   Süden (+Z)    Rundherum Wiese, 3 Wald-Ringe, 18 Berge (Höhe 110 bis 260)
```

| Mass | Studs | Meter | Hinweis |
|---|---|---|---|
| Lobby-Platz | 320 × 210 | 91,4 × 60 | Fläche 62 300 Studs² (ohne Ecken, ohne Tribüne und Nische) |
| Arena (Sand, innen) | 400 × 310 | 114,3 × 88,6 | Fläche 113 800 Studs², Ecken abgeschrägt |
| Verhältnis Arena / Lobby | 1,83 | | Nur Anzeige. Die Regel "mindestens 3" fällt seit 09.12.2026 weg |
| Arena-Boden | y -40 | -11,4 | Die Arena ist abgesenkt |
| Arena-Mauer | 100 hoch (y -40 bis 60) | 28,6 | > Riesen-Dino 25 m = 87,5 Studs. Die Mauer ragt nur 60 über den Lobby-Boden |
| Glaswand | 180 breit, 60 hoch | 51,4 × 17,1 | Oben bündig mit der Mauerkrone |
| Eier-Tribüne | 382 × 183 (z -105 bis -288), oben y 52 | 109 × 52 | 4 Felsterrassen 10 / 12 / 14 / 16 hoch, Bögen um (0, 22), Öffnung ±38°, Abschnitt "Eier-Tribüne" |
| Fusions-Maschine | 68 × 68, 42 hoch | 19,4 × 12 | Nordost-Ecke, schräg zur Platz-Mitte (`face = 120`) |
| Zeitalter-Portal | Sockel 70 Durchmesser, Spitze 52 hoch | 20 × 14,9 | 3 Rippen, Kugel 24 Durchmesser (Mitte 24 über dem Boden) |
| Muster-Feld | 92 × 92 | 26,3 | Unter dem Portal |
| Flutlichtmasten | 110 hoch | 31,4 | An den 4 abgeschrägten Ecken, aussen |
| Berge | 110 bis 260 hoch | bis 74 | Ring um (0, 150), Radius 700 × 640 |
| Arena-Mitte | (0, -40, 262) | | Marker `ArenaCenter`; Kämpfer bei x ±80 (`FighterA`, `FighterB`) |

**Wegzeiten** vom Spawn (0, -80) zum Prompt jeder Station. Gerechnet in Luftlinie mit 16 Studs/s (Standard-WalkSpeed).
Die Werte rechnet `tools/mapview/mapview.py` bei jedem Lauf.

| Ziel | Studs | Sekunden |
|---|---|---|
| Eier-Shop (Shop, Prompt am Fuss der Tribüne) | 20 | 1,2 |
| Zeitalter-Portal (AgePortal) | 34 | 2,1 |
| Eier Stufe 1 Trias (vor dem Spezial-Ei, über die Treppe) | 46 | 2,9 |
| Eier Stufe 2 Jura | 70 | 4,4 |
| Eier Stufe 3 Kreide | 95 | 5,9 |
| Eier Stufe 4 Eiszeit | 121 | 7,6 |
| Fusions-Maschine (Lab) | 85 | 5,3 |
| Bestenlisten (Leaderboards) | 109 | 6,8 |
| Kampf-Terminal (Battle) | 171 | 10,7 |
| Handels-Ecke (Trade) | 173 | 10,8 |
| Park-Portal (Park) | 200 | 12,5 |
| Platz quer (West bis Ost) | 320 | 20,0 |
| Tribüne hinten bis Glaswand | 307 | 19,2 |

Die Wege auf die Stufen laufen vom Spawn zum Fuss der Treppe im Gang, die Treppen hinauf und auf der Stufe zum
Spezial-Ei (Python-Rechnung, Luftlinie je Stück). Die Reise zwischen den Zeitaltern ist ein Teleport. Sie kostet keine
Laufzeit.

### Stationen (`Map.stations`)

| id | Zone (Vertrag) | Region | Lage (x, z) | Blick | Inhalt |
|---|---|---|---|---|---|
| `EggShop` | `Shop` | Lobby | (0, -105) | Süden | Eier-Tribüne mit 28 Eiern (`Config/Eggs.luau`), Kauf-Punkt `EggPrompt` je Ei, Zonen-Prompt am Fuss |
| `Leaderboards` | `Leaderboards` | Lobby | (-112, -60) | schräg zur Mitte (Südost) | Nordwest-Ecke. 2 Tafeln mit allen 9 Listen (5 + 4), je Liste ein `LobbyBoard` |
| `AgePortal` | `AgePortal` (neu) | Lobby | (0, -8) | Norden (Spawn-Seite) | 3 Rippen mit Krone, schwebende Kugel `Plane`, Sperre `LockBarrier` + `LockSign` |
| `Fusion` | `Lab` | Fuser | (112, -60) | schräg zur Mitte (Südwest) | Nordost-Ecke. Podest, Treppe, Glaszylinder, Tanks, Rohre, Pulte |
| `ParkPortal` | `Park` | Lobby | (-190, -2) | Osten | Ovales Portal in der Nische ausserhalb der Westmauer |
| `BattleTerminal` | `Battle` | Lobby | (0, 97) | Norden | Pult im Mittelgang der Bänke, vor der Glaswand |
| `Trade` | `Trade` | Lobby | (-116, 62) | schräg zur Mitte (Nordost) | Handels-Ecke an der Südwest-Abschrägung |

Die Grundflächen der Stationen am Boden halten mindestens 8 Studs Abstand (`layout.py`, `STATION_GAP`). Für den
Eier-Shop zählt die ganze Tribüne (`getLayout().lobby.tribuneOutline`). Der kleinste Abstand ist Eier-Tribüne zu
Fusions-Maschine mit 26, zu den Bestenlisten 38. Die VIP-Loge entfällt (09.12.2026).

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
| Teil "Plane" und Kugeln mit Tag "LobbySwirl" (Attribut `SwirlPhase`) | Zeitalter-Portal (seit 09.12.2026 die schwebende Kugel), Park-Portal | Portal-Animation (Client) |
| Teile mit Attribut `LockVisual = true` (`LockBarrier`, `LockNode`, `LockRay`, `LockSign`) | Zeitalter-Portal | Stufe B: Client blendet sie bei `NextAgeOpen` aus |
| Teil mit Tag "LobbyBoard", Attribut `BoardId`, SurfaceGui `BoardGui` | Bestenlisten | `Boards.luau` (unverändert) |
| Model `EggDisplay_<EggId>` (`MeshSlot = "EggDisplay"`) mit Ei-Model `Egg_<EggId>` (`MeshSlot = "Egg"`), Attribute `EggId`, `PackId` (= EggId), `Age`, `EggSlot`, `EggKind` | Eier-Tribüne, 28 je Kopie | Spiellogik, Shop-UI, LobbyFxController |
| Marker `EggPrompt` (Attribute `PackId`, `EggId`) mit ProximityPrompt `EggBuyPrompt`, Attribute `PackId`, `EggId`, `LobbyAction = "EggBuy"` | je Ei | Shop-UI (Client) → `Draw.BuyPack(eggId)` |
| Spieler-Attribut `UnlockedEggs` (Ids mit Komma, `Eggs.isUnlocked`) | Spieler | LobbyFxController (Sperre "Locked" pro Spieler) |
| Marker `ArenaCenter`, `FighterA`, `FighterB`; Ordner-Attribute `ArenaOrigin`, `UseForBattles` | Arena | später der Kampf-Client |

Die Zonen-Namen sind dieselben wie bisher: `Shop`, `Leaderboards`, `Lab`, `Park`, `Battle`, `Trade`. Neu ist
`AgePortal`. `VipLounge` gibt es in der neuen Map nicht mehr (die alte Lobby behält sie). Zieh-Portale (`Portal_<Welt>` mit `PortalId`) gibt es in der neuen Map nicht mehr.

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
- **Sperre sichtbar:** Eine rote Energie-Hülle liegt um die Portal-Kugel, 3 Projektor-Knoten an den Rippen strahlen
  auf sie, dazu das niedrige Schild "Gesperrt" vorne am Sockel. Der Client (`LobbyFxController`) blendet das pro
  Spieler über `NextAgeOpen` aus und dimmt sonst die Kugel (`LockDim`).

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
- `Map.getArenaOrigin(Zeitalter)` liefert die Arena-Mitte, für Trias (0, -40, 262) (vor dem Polish 09.12.2026: 237).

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
- Jeder Lauf druckt die Prüfung (Mauer > Riesen-Dino, Glas bündig, Stationen auf dem Platz, Grundflächen der
  Stationen mindestens 8 auseinander, Spawn, Zonen, keine Überlappung der Zeitalter, freie Bereiche), die Masse und die
  Wegzeiten. Das Verhältnis Arena / Platz steht in der Masstabelle, ist aber seit 09.12.2026 keine Regel mehr.
- In den Übersichten stehen alle Namensschilder obenauf und überdecken sich nicht (ein weiter entferntes Schild rückt
  nach oben). Im Spiel und in den Nah-Ansichten verdecken Wände und Glas sie wie in Roblox.

| Ansicht | Bild | Inhalt |
|---|---|---|
| `uebersicht` | `01_uebersicht.png` | Trias schräg von oben (Süden), wie das Referenzbild, alle Namen |
| `draufsicht` | `02_draufsicht.png` | Draufsicht mit Massketten, Flächen, Verhältnis, Wegzeiten |
| `spawn` | `03_spawn.png` | Augenhöhe am Spawn, Blick nach Süden |
| `baenke` | `04_baenke_arena.png` | Von den Bänken durch die Glaswand; Avatar, 5-m-Dino und 25-m-Dino in der Arena |
| `zurueck` | `05_arena_zurueck.png` | Aus der Arena zurück zur Lobby, mit Vergleichsfiguren |
| `portal` | `10_portal_gesperrt.png`, `11_portal_offen.png` | Zeitalter-Portal nah, schräg vom Spawn aus, mit Avatar: gesperrt und offen (`NextAgeOpen`) |
| `eier` | `12_eier_tribuene.png`, `13_eier_nah.png` | Eier-Tribüne vom Platz (Trias offen, Rest gesperrt, Scheiben-Durchmesser je Stufe) und nah (Trias-Spezial-Ei offen, Trias_4 gesperrt) |
| `trias`, `jura`, `kreide`, `eiszeit` | `06` bis `09_uebersicht_<zeitalter>.png` | Je Zeitalter dieselbe Übersicht im eigenen Theme |

Teile je Zeitalter (Budget-Zählung mit Markern, Stand 09.12.2026 mit Eier-Tribüne): Lobby 1560/1900, Fuser 98/300,
Arena 1486 bis 1579/1800, Backdrop 1170 bis 1180/1200. Eine Kopie hat rund 4400 bis 4500 Teile. (Stufe A: Backdrop 259, Lobby 226, Fuser 16,
Arena 71.)

In allen Bildern ist die Ei-Sperre wie auf dem Client nachgestellt: Trias offen, Jura bis Eiszeit gesperrt
(`detail_lobby.DEMO_UNLOCKED`, `set_egg_state`). Angenähert sind Licht, Schatten (Projektion auf y = 0) und Dunst. Als Schrift-Ersatz dienen Segoe UI Black statt
LuckiestGuy und Arial Rounded statt FredokaOne.

## 9. Abweichungen vom Referenzbild

- **Verhältnis Arena / Lobby:** Im Bild ist die Arena etwa 1,7-mal so gross wie die Lobby. Stufe A hielt die Regel ≥ 3
  ein (Platz 240 × 160). Seit dem Polish 09.12.2026 fällt die Regel weg: Der Platz ist 320 × 210, das Verhältnis 1,83,
  also nahe am Bild.
- **Arena abgesenkt:** Die Mauer muss höher als 87,5 sein. Der Boden liegt deshalb bei -40, und die Mauer ragt nur 60
  über die Lobby. Die Bänke stehen dicht an der Glaswand (z 87 bis 99), damit man die Arena-Mitte sieht.
- **Bestenlisten:** 2 grosse Tafeln zeigen alle 9 Listen. Das Bild zeigt nur 2 einfache Tafeln.
- **Lexikon** hat keine Station, sondern einen HUD-Knopf. Eine **VIP-Loge** gibt es seit 09.12.2026 nicht mehr (an
  ihrer Stelle steht die Eier-Tribüne). Der **Handel** steht an der Südwest-Abschrägung, die **Fusions-Maschine** in der Nordost-Ecke (Gegenstück zu den Bestenlisten im
  Nordwesten).
- **Zeitalter-Portal:** Statt eines Rings steht ein 3D-Gerüst aus 3 gebogenen Rippen mit schwebender Kugel (Skizze
  des Nutzers, 09.12.2026).
- **Park-Portal:** Es steht in einer Nische ausserhalb der Westmauer. So bleibt der Platz frei.
- **Kulisse:** Berge und Wald sind in Stufe A Keile und Quader. Tribünen um die Arena gibt es nur im Westen, Osten und
  Süden, weil im Norden die Glaswand steht.
- **Masten** stehen aussen an den abgeschrägten Ecken. Dazu kommen Lampen an den Glas-Ecken.

## 10. Offene Punkte

- **Stufe B** ist gebaut (Abschnitte "Stufe B" unten), aber noch nicht in Studio geprüft. Die Sperre blendet der
  `LobbyFxController` pro Spieler aus (`NextAgeOpen`).
- **Spiellogik auf 4 Zeitalter umstellen:** Liste in `docs/NEUBAU_ENTSCHEIDE.md`. Bis dahin ist das Portal gesperrt
  (kein Haken).
- **Umschalten:** erledigt am 09.12.2026. Bei `Map.enabled = true` überspringt `LobbyService` den Bau der alten Lobby. Der `LobbyController` wählt je Zonen-Name das nächste Modell (jedes Zeitalter hat dieselben Zonen). Die VIP-Lounge und die Zonen `Portal_*` und `Lexicon` gibt es in der neuen Map nicht.
- **Kampf-Umzug:** `useForBattles` und der Kampf-Client folgen später (Abschnitt 7).
- **Leistung:** 4 Kopien mit je rund 4400 bis 4500 Teilen sind dauernd geladen. StreamingEnabled bzw. den
  Streaming-Radius prüfen. Die Kopien liegen 4000 Studs auseinander.
- **Wegzeiten** sind mit dem grösseren Platz länger: Park-Portal 12,5 s, Handel und Kampf-Terminal knapp 11 s vom
  Spawn (Abschnitt 3).
- **Eier-Tribüne:** Die Spiellogik setzt `UnlockedEggs` und verarbeitet `EggBuy` (Kauf über `Draw.BuyPack(eggId)`).
  Bis dahin sind in der neuen Map alle Eier gesperrt. Die Platzhalter (Scheibe, Nest, Ei) tauscht später ein fertiges
  Modell je Ei (`MeshSlot = "EggDisplay"`), skaliert auf den Scheiben-Durchmesser der Stufe.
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
6. Eier-Tribüne: Treppen in beiden Gängen begehbar (Stufen je 1 hoch), seitlich kein Absprung (unsichtbare Grenze).
   Ohne `UnlockedEggs` alle Eier dunkel mit "Locked"; mit `UnlockedEggs = "Trias_1,Trias_2"` werden genau diese hell,
   schweben und drehen sich. Kauf-Prompts (8 Studs) der Nachbar-Eier stören sich nicht.
7. Sicht von den Bänken: Arena-Mitte und Kämpfer sichtbar. Ein Riesen-Dino (87,5) bleibt unter der Mauerkrone.
8. Zeitalter-Portal: Die Spiral-Arme drehen um die Senkrechte, die Kugeln kreisen in der Kugel. Prompt vor dem Sockel
   (14 Studs) erreichbar. Gesperrt: rote Hülle, Strahlen und Schild sichtbar, offen: alles weg, Kugel hell.

## Stufe B: Arena

Ausbau der Riesen-Arena im Zeitalter-Theme (08.12.2026). Masse und Lage bleiben in `Config/Map.luau` (`arena`,
`getLayout().arena`), das Aussehen steht in `Config/MapLook/Arena.luau`.

**Dateien**

| Datei | Inhalt |
|---|---|
| `Regions/Arena.luau` | Bau-Ablauf, Attribute, `setFightActive`, `setArenaType`, `getFolder` |
| `Regions/ArenaDetail/Util.luau` | Zufall (Park-Miller), Teile-Helfer, Kanten-Rahmen, gemeinsame Werte (`kit`) |
| `Regions/ArenaDetail/Floor.luau` | Boden (Material je Zeitalter), unregelmässige Flecken, Rand, Mittelkreis, Start-Linien, Krater (jeder anders), Risse, Steine, Spurrillen, Büschel |
| `Regions/ArenaDetail/Walls.luau` | Mauer-Platten (Material je Zeitalter), Pfeiler, Fugen, Krone, Sockel, Zaun, Banner, zwei Tore, Strebepfeiler aussen |
| `Regions/ArenaDetail/Decor.luau` | Zeitalter-Deko (Boden und Mauern), siehe unten |
| `Regions/ArenaDetail/Stands.luau` | Holztribünen West/Ost/Süd, Zuschauer (eine Vorlage, geklont) |
| `Regions/ArenaDetail/Masts.luau` | vier Flutlichtmasten mit Kopf, Lampen, SpotLights, Licht-Kegel (alles aus) |
| `Regions/ArenaDetail/Board.luau` | Anzeigetafel über der Südtribüne mit SurfaceGui-Platz |
| `Regions/ArenaDetail/Types.luau` | Schichten Land / Wasser / Luft |
| `src/client/Controllers/ArenaFxController.luau` | Flutlicht an/aus, lokaler Vorrang für Licht und Typ, Tafel-Modus, Lava-Pulsieren |
| `tools/mapview/detail_arena.py` | Python-Nachbau (gleiche Zufallsfolge), Kontroll-Bilder `a01`..`a10` (`a08`..`a10` alle Zeitalter) |

**Ordner** `MapNeu/<Zeitalter>/Arena`: `Floor`, `Walls`, `Stands`, `Crowd`, `Masts`, `Board`, `Decor`, `Types`, `Marker`.

**Zeitalter-Stil (Map-Polish 09.12.2026)**

Jede Arena ist auf einen Blick zu erkennen. Werte: `MapLook/Arena.luau` `ages`, `floorMaterials`, `decor`, Farben
aus `Map.themes` (`sand`, `sandAlt`, `concrete`, `matSand`, `matConcrete`, `lava`, `ice`).

| Zeitalter | Boden | Mauern | Deko (`Decor`, Zufall seed + 5) |
|---|---|---|---|
| Trias | heller Sand, rote Sandstein-Haufen | roter Sandstein, dunkelrote Fugen | `RedRock`, dürre Ocker-Büschel `DryTuft` |
| Jura | Erde, Gras-Flecken, Pfützen, Krater mit Wasser | moosiger Schiefer, Moos auf der Krone | `GrassPatch`, `Puddle`, `Fern` am Mauerfuss, `Vine` an den Mauern, Wasserfall mit Teich (Nordwest-Mauer) |
| Kreide | Basalt, glühende Risse, Krater mit Lava-Kern | Basalt | Lava-Bahnen `LavaFlow` auf Kruste, Lava-Becken mit PointLight, Basalt-Säulen |
| Eiszeit | Schnee, Eisflächen, Krater mit Eis | Beton mit Reif-Band, Schnee auf der Krone | Schneewehen (Keile), Eiszapfen an der Krone |

- Die hellen Rechtecke (`FloorPatch`) sind weg. Statt dessen `FloorBlob`: je Fleck eine grosse Scheibe und ein
  versetzter Nebenlappen, etwas dunkler als der Boden (Eiszeit: Eisflächen). Flecken auf dem Rand-Streifen fallen weg.
- Krater: Grube und Kern versetzt, Grössen zufällig, Brandfleck mit Nebenlappen, 4–9 Randsteine mit Lücke, 2–5 Risse.
- Glühende Teile (Neon) tragen das Attribut `LavaGlow`; `ArenaFxController` lässt sie langsam pulsieren
  (Endlos-Tween je Teil, `decor.Kreide.pulse`).

**Attribute am Ordner Arena**

| Attribut | Bedeutung |
|---|---|
| `Lights` | Flutlicht an/aus. Der Client schaltet Lampen (Neon), SpotLights und Beams. |
| `FightActive` | Ein Kampf läuft in dieser Arena. `setFightActive` setzt auch `Lights`. |
| `ArenaType` | `"Land"` (Standard), `"Wasser"`, `"Luft"` |
| `ArenaOrigin`, `UseForBattles` | wie Stufe A |
| `SpectatorCount`, `PartBudget` | Anzahl Zuschauer, Teile-Budget aus MapLook (1800) |

Bildschirm `Board/Scoreboard/ArenaScreen`: Attribute `ArenaScreen = true`, `ScreenSlot = "Main"`,
`ScreenMode = "Idle" | "Live" | "Replay"`. SurfaceGui `ScreenGui` > `Holder` > `Top` (`Left`, `Vs`, `Right`), `Status`.
Keine Daten-Anbindung. Der Client setzt nur den `Status`-Text nach `ScreenMode`.

**Hooks (Kämpfe ziehen noch nicht um)**

- Server: `Regions/Arena.setFightActive(ageId, on)` bei Kampf-Beginn/-Ende, `Regions/Arena.setArenaType(ageId, kind)`
  vor dem Kampf. Aufrufer: der Kampf-Server, sobald `Map.arena.useForBattles = true`. Vorschlag: Weiterleitung in
  `MapService` (`MapService.setArenaFight`, `MapService.setArenaType`).
- Client: `ArenaFxController.setFightActive(ageId?, on?)` und `ArenaFxController.setArenaType(ageId?, kind?)` (lokaler
  Vorrang, `nil` = wieder dem Server folgen). Aufrufer: `BattleUIController`, solange Kämpfe client-seitig laufen.

**Leistung**

- Teile je Kopie (Python-Zählung, Budget 1800): Trias 1486, Jura 1566, Kreide 1498, Eiszeit 1579 (vorher überall
  1417), davon etwa 410 Zuschauer-Teile (172 Figuren).
- Deko ohne Kollision, ohne Abfrage, ohne Schatten. Schatten nur bei grossen Teilen (Mauern, Tribünen, Masten, Tafel).
- Lichter und Beams beim Bau aus. Kein Server-Loop. Der Client arbeitet nur über Ereignisse und Tweens.
- Masten als Model mit `ModelStreamingMode = Atomic`.
- `MeshSlot`: `Spectator`, `FloodlightMast`, `FloodlightHead`, `Scoreboard`, `ScoreboardCrown`, `Flag`, `Banner`, `ArenaGate`, `ArenaWater`,
  `RockPillar`, Steine (`Rock`, `Boulder`, `RedRock`, ...), `Fern`, `Waterfall`, `LavaFlow`, `LavaPool`, `BasaltColumn`,
  `SnowDrift`.
- Roblox begrenzt `SpotLight.Range` auf 60. Die Köpfe stehen höher. Darum leuchten Füll-Lichter (`FloodFill`, 50 über
  dem Sand) den Boden aus. Der Kegel vom Kopf ist ein Beam.

**Offen / Studio-Test**

- `Config/Map.luau budgets.Arena` steht noch auf 160. MapService warnt darum je Zeitalter. Vorschlag: 1800.
- Boden-Schichten (Abstand 0,15) aus 300+ Studs auf Flimmern prüfen (auch Deko-Schichten `decor`/`decor2`).
- Lava-Pulsieren (rund 40 Endlos-Tweens in der Kreide-Arena), Licht der Lava-Becken, Eiszapfen-Keile von unten.
- Flutlicht bei Nacht: Helligkeit, Kegel, Flackern. Streaming: Masten kommen spät an.
- Zuschauer-Figuren und Tafel später gegen Meshes tauschen (`MeshSlot`).

## Stufe B: Lobby

Ausbau der Main Lobby und der Fusions-Maschine (08.12.2026). Jede Zeitalter-Kopie nimmt Farben und Materialien aus
`Map.themes` (über `LobbyDetail/Kit.style`, mit Ersatzwerten aus `Config/MapLook/Lobby.luau`). Masse und Lagen bleiben
in `Config/Map.luau`, alle neuen Aussehens-Werte stehen in `Config/MapLook/Lobby.luau`.

**Polish 09.12.2026** (Lobby grösser, Fusions-Maschine, neues Portal):

- Platz 320 × 210 (Abschrägung 70, Glaswand weiter 180 breit). Stationen neu verteilt (Abschnitt 3), Spawn (0, -80),
  Bänke z 87..99 (die Eier stehen seit der Eier-Tribüne auf den Stufen), Muster-Feld 92 (Kreis 40, Innenscheibe 36). Deko nur neu verteilt, gleiche Anzahl
  (8 Laternen, 11 Pflanzkübel, 4 Bänke). Die Wege laufen von Tribüne, Glaswand, Park-Durchgang und Fusions-Treppe ins
  Muster-Feld; der Fusions-Weg kommt schräg gerade aus der Treppe.
- Fusions-Maschine in der Nordost-Ecke (112, -60), Blick schräg zur Platz-Mitte (`face = 120`). Bestenlisten als
  Gegenstück in der Nordwest-Ecke (-112, -60, `face = -120`). Handels-Ecke an der Südwest-Abschrägung (`face = -45`).
- Zeitalter-Portal neu (`Map.ring`, `Look.portal`): runder Sockel aus 3 Stufen (70 / 62 / 54) mit Leucht-Ring; 3
  gebogene Rippen (Bézier-Kurve, je 8 Stein-Stücke, oben schmaler, Metall-Bänder an den Gelenken 2, 4, 6, Leuchtsteine
  aussen und innen) von den Füssen (Radius 24, mit Sporn) zur Spitze auf 52; Krone mit Kragen, Kappe, Juwel und Dorn.
  Die Rippen stehen vorne rechts, hinten und vorne links, die Kugel bleibt vom Spawn aus frei. Kugel (Durchmesser 24,
  Mitte 24): `Plane` (Neon, durchscheinend), dunklere Innenkugel (Tiefe), heller Kern mit Funkeln, 3 Spiral-Arme auf
  der Oberfläche (Model `SwirlArms`, Fx `Spin` mit `Axis = "Y"`), 3 Kugeln `LobbySwirl` kreisen zwischen Kern und
  Hülle, unsichtbare Hülle `SwirlFx` mit Sog-Partikeln nach innen, Licht und Brummen. Farben je Zeitalter aus dem
  Theme (`portal` Kugel, `portalGlow` Leuchtsteine), Ersatz in `Look.portal.colors`. Prompt-Anker 3 Studs vor dem Sockel.
- `Contracts.portalCore` kennt die Form `"sphere"` (Kugel-Bahnen rund um die Mitte, `orbRadius`). `Blocks.part` kennt
  `shape = "Ball"`.

**Eier-Tribüne 09.12.2026** (ersetzt die Eier-Shop-Tribüne mit 10 Eiern und die VIP-Loge), seit 09.12.2026
**Design B "In den Berg gehauen"** (Entscheid des Nutzers, ersetzt die Stein-Tribüne mit Rückwand und Fahnen):

- Grundriss (`Map.lobby.tribune`): 4 Felsterrassen als Ring-Sektoren um den Punkt (0, 22), Öffnung ±38°,
  Vorderkante der untersten Stufe 161 vor dem Mittelpunkt (z -139, davor ein Vorplatz bis zur Platz-Hinterkante
  z -105). Tiefen 28 / 34 / 40 / 47, Höhe je Stufe 10 / 12 / 14 / 16 (`rise` als Liste; oben y 10, 22, 36, 52).
  Hinterkante 310 (z -288), dort 382 breit. Je Stufe 16 Bogen-Stücke (`segments`) mit versetzter Vorderkante und
  Deckplatte mit Überstand, Felsbrocken an der Kante. Unten Trias, dann Jura, Kreide, Eiszeit (`Map.ages`).
- Die Felswand dahinter und daneben ist Terrain: Bergmassiv `Land.massif` (Höhenfeld mit Flügeln, Plateau,
  Felsbändern per FillBlock, 2 Wasserfälle links und rechts, Bäume auf Absätzen), gebaut von
  `Regions/LandDetail/Massif.luau` im Backdrop (gleiche Rechnung wie `tools/mapview/massif.py`).
- Begehbar über 2 Gänge (±8,8°) mit Treppen je Stufe: so viele Tritte wie die Stufe hoch ist (je 1 hoch,
  `stepDepth` 2 tief), 16 breit (`stairWidth`). Links und rechts jeder Treppe eine Felsrippe (Sockel + Keil),
  innen mit Goldleiste (Rahmen der Spezial-Eier), aussen mit Zeitalter-Schild. Seitlich eine unsichtbare Grenze
  (`boundary` 40 hoch, `-- STUDIO-TEST`).
- Mitte oben: Grotte in der Felswand (`Land.massif.grotto` 50 breit, 44 tief; Bogen aus 5 Steinen, Goldrahmen,
  Kristalle, Aussehen `Look.tribune.grotto`) mit dem Eiszeit-Spezial-Ei und darüber dem Schild "Dino-Eier"
  (`MeshSlot = "TribuneSign"`). Kristalle neben den Spezial-Eiern der Stufen 1-3.
- Links auf der glatten Felsfläche ein Stollen mit Holzrahmen und Gold-Brocken, Gold in den Stufen-Wänden zwischen
  den Münzen-Eiern. Rechts eine Ausgrabung: Skelett aus Knochen in der Felswand, je Stufe Knochen, Bernstein und
  Rippen in der Stufen-Wand bei den Fossil-Eiern.
- Eier je Stufe aus `Eggs.forAge(age)`: Slots 1-4 links (Münzen), Spezial (Slot 7) in der Mitte zwischen den
  Gängen, Fossil-Slots 5-6 rechts (`Map.eggs.cells`, `fossilSlots`). Jedes Ei steht 2 Studs vor der Hinterkante
  (`back`); das Eiszeit-Spezial-Ei steht 18 weiter hinten in der Grotte (`specialRecess`).
- **Scheiben-Durchmesser je Stufe** (`Map.eggs.disc`, nach hinten grösser): Münzen-Eier Trias 13, Jura 18,
  Kreide 23, Eiszeit 28. Fossil- und Spezial-Eier × 1,3 (`fossilScale`, `specialScale`: 16,9 / 23,4 / 29,9 /
  36,4), Spezial dazu ein Goldring 0,8 breit. Scheiben-Höhe 1,2 × Massstab (Massstab = Scheibe / 13). Das ist das
  Mass für das fertige Modell je Ei.
- **Fertige Ei-Modelle:** Liegt in Studio unter `ServerStorage/MapModels/Eggs` ein Model (oder MeshPart) mit dem
  Namen der EggId (z. B. `Trias_1`, importiert aus `assets/eggs/pc/<EggId>.glb`), ersetzt eine Kopie davon Scheibe,
  Nest und Ei (`EggModel_<EggId>`, `MeshSlot = "EggModel"`). Skaliert auf die grösste waagrechte Kante =
  Scheiben-Durchmesser, Unterkante auf der Stufe, Blick lokal -Z zum Platz. Jedes Teil bekommt `OpenColor` /
  `LockedColor` (gesperrt dunkler); Licht und Funkeln des Spezial-Eis hängen am grössten Teil. Preis, Schloss,
  Kauf-Punkt und Spezial-Rahmen (über die Modell-Höhe gehoben) bleiben. Fehlt das Modell, bleiben die Platzhalter.
  Python-Vorschau: `tools/mapview/eggmodels.py` liest die gleichen .glb.
- Ein Ei-Ensemble (Model `EggDisplay_<EggId>`, `MeshSlot = "EggDisplay"`, Masse relativ zum Durchmesser D aus
  `Look.eggs`): runde Scheibe im Boden-Ton des Zeitalters mit Rand in der Ei-Farbe `accent` (plus 3 Rand-Steine),
  Nest aus brauner Mulde und 5 Zweigen (aussen 0,64 D, innen 0,4 D), Ei-Model `Egg_<EggId>` (`MeshSlot = "Egg"`,
  0,46 D breit, 0,62 D hoch, Farbe `color`, Muster nach Art: Coins 3 Tupfen, Fossils 2 Bänder und 1 Tupfen, Spezial
  1 Band und 2 Tupfen). Preis-Schild schräg vor der Scheibe (Name und Preis, Münze oder Fossil aus Teilen),
  Schloss mit Bügel und Schild "Locked". Spezial: Goldring, 2 Goldpfosten mit Schild "SPECIAL", Aura, Licht und
  Funkeln. 23 Teile je Ei, 28 je Spezial-Ei.
- Attribute an beiden Models: `EggId`, `PackId` (= EggId), `Age`, `EggSlot`, `EggKind`. Preis aus `Eggs.price` /
  `Eggs.currency` (pcall; fehlt er, steht "?"). Format: bis 9999 ganz, dann K und M mit Komma ("1,5M").
- Kauf-Punkt je Ei: Marker `EggPrompt` vor dem Preis-Schild, 3 über der Stufe, mit `EggBuyPrompt` (nur live,
  8 Studs). Der Zonen-Prompt `Shop` steht am Fuss der Tribüne vor der Mitte, das Zonen-Schild über dem Treppen-Gang.
- **Sperre pro Spieler:** Jedes Teil trägt `OpenColor` / `LockedColor` und `OpenTransparency` /
  `LockedTransparency`. Der Server baut alles gesperrt (Ei dunkel `lockedShell`, Schloss sichtbar, Licht und Funkeln
  aus). Der `LobbyFxController` (Fx `EggDisplay`) liest das Spieler-Attribut `UnlockedEggs` und fragt
  `Eggs.isUnlocked(player, eggId)`. Offen: Farben aus `OpenColor`, Schloss und "Locked" weg, Ei schwebt und dreht.
  Gesperrt: Ei steht still auf dem Nest. Er reagiert auf Änderungen des Attributs (und prüft alle 3 s). Fehlt das
  Attribut oder `Config/Eggs`, bleibt alles gesperrt.
- Gleiche Eier in allen 4 Zeitalter-Kopien, alle von Spielstart an sichtbar. Fusion und Bestenlisten bleiben stehen
  (Abstand 26 und 38). Das Terrain spart den Umriss der Tribüne aus (`lobby.tribuneOutline`, Land-Plan).

**Dateien**

| Datei | Inhalt |
|---|---|
| `Regions/Lobby.luau` | Ablauf: Boden, Muster-Feld, Mauer, Tribüne, Glaswand, Bänke, Deko, Stationen (je Schritt `pcall`) |
| `Regions/LobbyDetail/Kit.luau` | Theme-Stil, Formen (Zylinder, Kugel, Ellipsoid, Keil, Balken), Vorlagen (Bank, Laterne, Pflanzkübel), Partikel, Lichter, `MeshSlot`, Tag `LobbyFx` |
| `Regions/LobbyDetail/Plaza.luau` | Pflaster, Platten-Rand, Wege, Spawn-Medaillon, Muster-Feld, Mauer mit Abdeckplatte und Pfeilern, Deko |
| `Regions/LobbyDetail/Tribune.luau` | Eier-Tribüne Design B: 4 Felsterrassen, Vorplatz, 2 Treppen-Gänge in Felsrippen mit Goldleiste und Stufen-Schildern, Grotte mit Schild "Dino-Eier", Stollen mit Gold, Ausgrabung mit Skelett, Grenze |
| `Regions/LobbyDetail/EggDisplays.luau` | 28 Ei-Ensembles (Scheibe, Nest, Ei, Preis, Schloss, Kauf-Punkt), Preis-Format, Sperr-Attribute, fertige Ei-Modelle aus `ServerStorage/MapModels/Eggs` |
| `Regions/LobbyDetail/Glass.luau` | Glaswand (Glas, Metallrahmen, Sprossen, Handlauf), Eck-Pfeiler mit Lampen, Zuschauerbänke |
| `Regions/LobbyDetail/Stations.luau` | Spawn, Eier-Shop (Zone am Fuss der Tribüne, ruft `EggDisplays`), Bestenlisten, Kampf-Terminal, Handels-Ecke |
| `Regions/LobbyDetail/Portals.luau` | Zeitalter-Portal (3 Rippen, schwebende Kugel, Sperre) und Park-Portal |
| `Regions/Fuser.luau` | Fusions-Maschine, Hook `setWorking` / `pulse` |
| `src/client/Controllers/LobbyFxController.luau` | Ei-Sperre pro Spieler (`UnlockedEggs`), offene Eier schweben und drehen, Strudel dreht (Zeitalter-Portal um die Senkrechte, `Axis = "Y"`), Pulsieren, Portal-Sperre pro Spieler, Fusion läuft |
| `tools/mapview/detail_lobby.py` | Python-Nachbau (gleiche Masse und Teile-Zahl), Kontroll-Bilder |

**Verträge** (unverändert): `LobbySpawn`, Zonen mit Tag `LobbyZone` und `ZonePrompt`, Tafeln `LobbyBoard`/`BoardId`,
Portal `Plane` und Kugeln `LobbySwirl`, Prompt-Attribut `LobbyAction = "AgeTravel"`, Zonen-Attribut `TargetAge`,
Sperr-Teile mit `LockVisual`. VIP-Marker und Prompts `VipEnter` / `VipExit` entfallen mit der VIP-Loge (09.12.2026).

**Neu**

- Eier: 28 Ensembles `EggDisplay_<EggId>` auf der Eier-Tribüne (oben, "Eier-Tribüne 09.12.2026"). Ei-Model
  `Egg_<EggId>` mit Schale `EggShell` (Block mit SpecialMesh Sphere), Fx `Egg`.
- Kauf-Punkt je Ei: Marker `EggPrompt` (Attribute `PackId`, `EggId`) mit ProximityPrompt `EggBuyPrompt` (nur live,
  8 Studs), Attribute `PackId` (= EggId), `EggId` und `LobbyAction = "EggBuy"`. Die Shop-UI hört auf dem Client auf
  `ProximityPromptService.PromptTriggered` und filtert `prompt:GetAttribute("LobbyAction") == "EggBuy"`. Danach
  zeigt sie die Bestätigung wie im Shop-Fenster und kauft über den bestehenden Weg `Draw.BuyPack(packId)`.
- Portal-Sperre: rote Energie-Hülle um die Kugel (ForceField), 3 rote Projektor-Knoten an den Rippen mit Strahl zur
  Hülle und das niedrige Schild „Gesperrt“ mit der Anforderung tragen `LockVisual`. Kugel-Teile tragen `LockDim`. Der Client blendet die Sperre aus, wenn das Spieler-Attribut
  `NextAgeOpen` true ist und das Portal im Zeitalter des Spielers steht. Sonst dimmt er Strudel, Partikel und Licht.
  Optional ersetzt das Spieler-Attribut `NextAgeHint` (Text) die Anforderungs-Zeile auf dem Schild.
- Fusions-Maschine: Attribut `Working` am Zonen-Model `Lab`. Server-Hook in `Regions/Fuser.luau`:
  `Fuser.setWorking(ageId?, on)` und `Fuser.pulse(ageId?, seconds?)` (Standard `Look.fuser.pulseSeconds`). LabService
  soll nach einer erfolgreichen Fusion `Fuser.pulse(MapService.getAgeOf(player))` aufrufen.
- Effekte: Tag `LobbyFx` mit Attribut `Fx` (`Egg`, `EggDisplay`, `Spin`, `Pulse`, `Portal`, `Fuser`), Rollen in der Maschine über
  `FxRole`. Kein Vertrag, darum auch in der Vorschau gesetzt. Der Controller tut nichts, solange `Map.enabled` false
  ist oder `Workspace.MapNeu` fehlt.

**Leistung**

- Design B (09.12.2026): Lobby 1783/1900, Fusions-Maschine 98/300, Backdrop 1170 bis 1180/1200 (mit Massiv-Bäumen
  und Fällen; das Massiv selbst ist Terrain). Python-Zählung, Marker mitgezählt.
- Vorher (Stein-Tribüne): 1658 Teile je Kopie (Lobby 1560, Fusions-Maschine 98; Budget 2200). Davon
  Eier-Tribüne 218 und 28 Eier 664 (plus 2 für die Shop-Zone). Vor der Eier-Tribüne waren es 1004 (Lobby 906, mit
  alter Tribüne, 10 Eiern und VIP-Loge). `Map.budgets` steht auf Lobby 1900 und Fuser 300.
- Deko ohne Kollision, ohne Abfrage, ohne Schatten. Boden-Auflagen (Rand, Wege, Muster-Feld) sind reine Deko.
- Bewegung nur auf dem Client: offene Eier und Strudel-Arme über `PivotTo` in Kamera-Nähe (`Look.fx.distance`), Pulsieren
  über TweenService, kein Server-Loop. Partikel mit kleiner Rate. Funken und Dampf laufen nur bei `Working`.
- `MeshSlot`: `EggDisplay`, `Egg`, `Banner`, `TribuneSign`, `Bench`, `Lantern`, `PlanterBush`, `PlanterTree`, `AgePortalBase`,
  `AgePortalRibs`, `ParkPortalRing`, `PortalStele`, `GlassPillar`, `BoardScreen`, `BattleTerminal`, `TradeCounter`,
  `Crate`, `Barrel`, `FuserCore`, `FuserHousing`, `FuserTank`, `FuserConsole`.

**Offen / Studio-Test**

- Sog-Partikel des Portals: entstehen auf der unsichtbaren Hülle `SwirlFx` (Kugel) und fliegen nach innen. Wirkung
  prüfen.
- ForceField-Hülle um die Kugel sichtbar genug? Sonst Neon mit `ring.barrier.transparency`.
- Spiral-Arme drehen als Model um die senkrechte Achse (`PivotTo`, 30 Teile). Ruckelfrei in Kamera-Nähe?
- Kauf-Prompts (8 Studs) und Zonen-Prompt des Shops (14 Studs) nebeneinander bedienbar? Die Kauf-Punkte der
  Nachbar-Eier liegen 14 bis 20 auseinander (`OnePerButton`: der nächste Prompt gewinnt). Am Trias-Spezial-Ei liegt
  der Zonen-Prompt rund 13 entfernt.
- Eier-Tribüne: Treppen mit Standard-Charakter begehbar (Tritt 1 hoch, 2 tief)? Felsrippen nicht besteigbar?
  Seitliche Grenze dicht genug? Sieht man vom Platz alle 4 Stufen und das Spezial-Ei in der Grotte?
- Massiv (Design B, Landschafts-Polish 09.12.2026): ruhiges Höhenfeld (wenig Rauschen, Raster geglättet
  `massif.smooth`, Material je Zelle), gestaffelte Gipfel (Hauptgipfel 400 hinten Mitte), im Kessel um die Tribüne
  keine Gipfel (`massif.basin`), Felsbänder durchgehend (Absatz je Wand und Band, kein Zufalls-Versatz, keine
  Überhänge), unter den Bändern bleibt das Gelände am Fuss der Wand. In Roblox ist das Terrain weicher als die
  Dreiecke der Vorschau.
- Massiv (Design B): `Massif.selfTest(M)` gegen die Sollwerte im Kopf von `LandDetail/Massif.luau`; Dauer von
  ReadVoxels/WriteVoxels beim Start (4 Kopien); passt das Terrain an Stufen-Seiten und Grotte ohne Lücke?
- Fertige Ei-Modelle: nach dem Import unter `ServerStorage/MapModels/Eggs` Grösse, Blickrichtung und Farbe
  gesperrt/offen prüfen.
- Wechsel gesperrt/offen ohne Flackern (SurfaceGuis, Licht, Funkeln)?
- Lichtkegel der Glaswand-Lampen in die Arena, Blendung vom Platz.
- Klänge `Look.sounds` (Portal-Brummen, Maschine) haben noch keine IDs und bleiben stumm.

## Stufe B: Land

Landschaft rund um Lobby und Arena je Zeitalter (08.12.2026): Terrain, Wald, Schneeberge, Licht und Stimmung.
Masse und Berg-Ring bleiben in `Config/Map.luau` (`backdrop`, `getLayout`), Farben im Theme (`Map.themes`), alle
neuen Werte in `Config/MapLook/Land.luau`.

**Dateien**

| Datei | Inhalt |
|---|---|
| `Regions/Backdrop.luau` | Bau-Ablauf: Plan, Terrain, Berge, Wald; eigene Budget-Warnung (`Land.budget`) |
| `Regions/LandDetail/Plan.luau` | Lagen (nur Rechnung): Terrain-Zeilen, Hügel, Berg-Füsse, Felsen, Gipfel, Bäume, Büsche |
| `Regions/LandDetail/Terrain.luau` | `Workspace.Terrain`: FillBlock/FillBall/FillCylinder/FillWedge, `SetMaterialColor` |
| `Regions/LandDetail/Mountains.luau` | Gipfel-Würfel mit Schneekappe, Kreide-Vulkane (Neon, PointLight, Rauch) |
| `Regions/LandDetail/Trees.luau` | Baum-Vorlagen (9 Arten × 5 Grössen × 3 Detail-Stufen), Klone, Ausdünnen, Büsche, `buildAt` (ein Baum an Ort) |
| `Regions/LandDetail/Massif.luau` | Design B: Bergmassiv hinter der Eier-Tribüne (Höhenfeld per ReadVoxels/WriteVoxels in Blöcken, Felsbänder per FillBlock, Bäume, Fälle), `selfTest` |
| `tools/mapview/massif.py` | Python-Rechnung des Massivs (gleiches Höhenfeld, gleicher Zufall `hash01`) |
| `src/client/Controllers/AgeAtmosphereController.luau` | Licht und Stimmung des Zeitalters, in dem der Spieler steht |
| `tools/mapview/detail_land.py` | Python-Nachbau (gleiche Zufallsfolge), Zählung und Prüfung (`python -I -B detail_land.py`) |
| `tools/mapview/render.py` | Licht und Stimmung je Zeitalter (Marker `_Look`), Wolken, Sonne, Dunst, Farbkorrektur |

**Aufbau**

- Terrain: Grundschicht in 4-Stud-Zeilen bis `outerFactor` × Berg-Ring, ohne Platz, Tribüne, Park-Nische und Arena
  (Arena-Polygon + 4 Studs = Mauermitte). Dazu Hügel (FillBall-Kuppen), Wege, Flecken (Kleckse aus 3 Scheiben),
  zwei Teiche, Felsen, Berg-Füsse (Wiese und Geröll als Keile).
  Jedes Zeitalter hat eigene Terrain-Materialien, weil `SetMaterialColor` für die ganze Welt gilt (Python prüft das).
- Zeitalter (Map-Polish 09.12.2026, `Land.terrain.ages`): Trias Wüste/Steppe (Sand-Boden ocker-rot, rote Erde,
  Salzpfannen statt Teichen, 30/18 Fels-Gruppen aus rotem Sandstein), Jura sattgrün mit drei Teichen mehr
  (`ponds`, Kies-Ufer), Kreide dunkle Wiese mit Lava-Feldern (`CrackedLava`) und Basalt, Eiszeit Schnee mit
  Gletscher-Flecken und drei gefrorenen Seen mehr. Je Zeitalter: `ponds` (zusätzlich), `rockGroups`.
- Berge: Gipfel = auf die Ecke gestellter Würfel (dreiseitige Spitze), Schnee = kleinerer Würfel mit gleicher
  Drehung. Vorderer Ring aus `Map.backdrop.mountains` (Höhe × 0,85, radial × 1,12), hinterer Ring aus
  `Land.mountains.back` (höher, im Dunst). Kreide: zwei Vulkane hinten mit Glut, Lava-Bahnen, Licht und Rauch,
  dazu zwei nahe Vulkane hinter der Lobby (`Land.mountains.ages.Kreide.near`, Ring `"near"` im Plan), die man in
  der Übersicht sieht (links und rechts oben). Bäume halten Abstand (`Plan.inMountain`).
  Die Ringe überlappen, die Kartengrenze bleibt dicht. Die Berge reichen über `groundExtent` hinaus (bis etwa
  x ±1320, z −1390 … +1350 lokal); in der Vorschau bleibt der Ost-Fuss westlich von x = −325 (Welt).
- Wald: Raster mit Hainen (2–3 Bäume gleicher Art), Wiese am Platz locker, zum Bergfuss dicht. Arten: Trias dürre
  Nadelbäume und Palmfarne, Jura Baumfarne, Araukarien, Ginkgos, Kreide Magnolien (Blüten) und Mammutbäume,
  Eiszeit dunkle Tannen mit Schnee und Birken. Detail nach Abstand zum Platz: near (< 100), mid (< 210), far.
- Licht: `AgeAtmosphereController` (Client) setzt Lighting, Atmosphere, Sky (`SunAngularSize`), Clouds,
  ColorCorrection, Bloom, SunRays und Wasserfarbe je Zeitalter mit weichem Übergang (2,5 s). Ausserhalb der
  Zeitalter (Park, alte Lobby) gilt wieder der Stand vorher. `LobbyBloom`/`LobbyColor` sind im Zeitalter lokal aus.
  Tut nichts bei `Map.enabled = false` oder ohne `Workspace.MapNeu`. Licht je Zeitalter stärker getrennt: Trias
  heiss-staubig, Jura klar und frisch, Kreide später Nachmittag mit Asche-Dunst, Eiszeit kalt-blau.
- Wetter (Client): unsichtbarer Kasten `AgeWeather` über der Kamera (folgt ihr per RenderStepped, nur solange
  Wetter läuft) mit ParticleEmittern aus `Land.atmosphere.ages[...].weather`: Trias Staub, Jura Pollen, Kreide
  Asche und Glut, Eiszeit Schnee. `render.py` zeichnet die Teilchen als Flocken.

**Hooks**

- Keine Pflicht-Aufrufe. Der Client liest die Position der Figur (`Map.ageAt`), ohne Figur das Spieler-Attribut `Age`
  (setzt MapService/Travel).
- Attribute am Ordner `MapNeu/<Zeitalter>/Backdrop`: `Trees`, `TreesDropped`, `MountainParts`.

**Leistung**

- Teile je Kopie (Python-Zählung, Budget 1200): Trias 1179, Jura 1180, Kreide 1177, Eiszeit 1178. Davon Berge
  166 (Kreide 182 mit den nahen Vulkanen), Büsche 14, Rest Bäume (Trias 287, Jura 375, Kreide 265, Eiszeit 193).
  Terrain zählt nicht.
- Passt der Wald nicht ins Budget, fallen gleichmässig verteilt ferne Bäume weg (`budgetReserve` 20 bleibt frei).
- Bäume sind Klone weniger Vorlagen (`MeshSlot = "Tree<Art>"`). Berge `MeshSlot = "MountainPeak"`, `"MountainSnow"`,
  `"Volcano"`. Alles ohne Kollision, ohne Abfrage; Schatten nur nahe Bäume und Büsche. Rauch: Rate 2.
- `Map.backdrop.forest` (Wald-Blöcke Stufe A) wird nicht mehr gebaut.
- Vorschlag (nicht umgesetzt): Wald-Models mit `LevelOfDetail = StreamingMesh`, sobald Streaming an ist.

**Offen / Studio-Test**

- Füll-Zeit des Terrains beim Serverstart (4 Kopien, je etwa 800 Füll-Aufrufe, 12 FillBall-Kuppen).
- Terrain-Ränder an Platz und Arena (Teil-Voxel) unter den Böden? Wasser-/Eis-Teiche, Wasserfarbe je Zeitalter.
- Clouds lokal (Client) anlegen und ändern; Übergang beim Teleport zwischen Zeitaltern.
- Vulkan-Rauch und -Licht aus der Ferne, nahe Vulkane neben Hügeln (Terrain-Kuppen können aus den Flanken ragen).
- Wetter-Teilchen: Dichte auf Handys, Sicht im Kampf, Wechsel beim Teleport.
