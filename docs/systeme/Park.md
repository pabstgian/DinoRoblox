# Dino-Park / Museum (Agent 22)

Dateien:

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Park.luau` | alle Werte, Platz-Geometrie (Platz-Nummer -> Position), Namens-/Seltenheits-Helfer. Nicht in `Config/init.luau` eingetragen: `require(ReplicatedStorage.Shared.Config.Park)` |
| `src/server/Services/ParkService/init.luau` | Dienst: Parzellen, Ausstellen, Synchronisation, Besuchen, Remotes |
| `.../ParkService/PlotBuilder.luau` | baut die leichte Hülle einer Parzelle (15 Teile) |
| `.../ParkService/Teleport.luau` | sicheres Versetzen, Rückweg zur Lobby |
| `src/client/Controllers/ParkController/init.luau` | baut Sockel, Schilder und Dino-Modelle lokal, nur in der Nähe |

Noch **nicht in Studio gelaufen** (kein Compiler). Testliste: Abschnitt 8.

## 1. Architektur-Entscheidung: Client baut die Dinos

Gewählt: **Der Client baut die Dino-Modelle aus Daten. Der Server baut nur die Parzellen-Hülle.**

| | Server baut alles | Client baut aus Daten (gewählt) |
|---|---|---|
| Replizierte Teile (40 volle Parks) | ~324'000 (40 × 60 × ~135) | ~600 (nur Hülle, 15 × 40) |
| Netzwerk | jedes Teil, jede Änderung | ~50 Byte je Platz, ~3.6 KB je vollem Park, einmal beim Beitritt |
| Distanz-Ausblenden | nur über Roblox-Streaming, sonst alles beim Client | eigene Auswahl: nächste N Dinos, Rest wird nie gebaut |
| Handy-Schutz | kaum (alles wird repliziert) | harte Obergrenze `maxDinos` pro Client |
| Server-Speicher / -Zeit | hoch (Instanzen, Replikation) | kaum (nur Tabellen) |
| Nachteil | – | Dino-Modelle sind kein Teil der Welt-Instanzen (kein Server-Raycast, kein Serverseitiges Anfassen); Clients bauen selbst (~ms je Dino) |

Der Nachteil spielt keine Rolle: Dino-Statuen sind reine Anzeige. Was Wert hat (wer was ausstellt),
entscheidet weiter allein der Server (Spielstand `profile.park.placements`). Der Client kann nichts
ausstellen, was ihm nicht gehört.

Der Server baut bewusst auch Zaun, Tor und Namensschild "Park von <Name>" selbst (15 Teile je Parzelle):
Sie sind klein, müssen für alle gleich sein und geben dem Streaming etwas, woran es sich orientiert.

## 2. Aufbau

- **Ort:** Parzellen im Raster ab `world.origin = (6000, 0, 0)` (weit von der Lobby), 5 pro Reihe,
  Abstand 250 × 200 Studs, höchstens `maxPlots = 40` gleichzeitig. Server legt sie in `Workspace.Parks/Plot_<n>` an.
- **Parzelle** (200 × 148 Studs): Boden, Weg, Zaun (5 Studs, dazu unsichtbare Sperrwand 40 Studs),
  Tor mit Pfeilern und Balken, Schild "Park von <Anzeigename>" (innen und aussen lesbar).
  Tor und Ankunft liegen bei +Z.
- **Plätze:** 10 × 6 = 60, Schlüssel `"p1"` .. `"p60"` (= `Data.setParkPlacement`-Schlüssel), je 18 × 18 Studs,
  Reihe 1 vorn am Eingang. Die Position folgt nur aus der Nummer (`Park.getSlotCFrame`), `x/z/rotation` im Spielstand bleiben ungenutzt.
- **Zuweisung:** beim Beitritt die niedrigste freie Parzelle (`PlayerAdded`), geöffnet für alle, sobald der Spielstand
  geladen ist. Freigabe bei `PlayerRemoving` (Besucher werden in die Lobby geschickt, Parzelle zerstört).
  Gibt es mehr Spieler als `maxPlots`, hat der Überzählige keinen Park (Warnung im Log).
- **Sockel pro Platz** (Client): Sockel 14 × 1.2 × 14 Studs, Farbstreifen in der Seltenheits-Farbe (ab Mythisch Neon),
  Dino mit Blick zum Eingang, Schild (BillboardGui, 3–4 Zeilen): Grössenschild der Seltenheit (z. B. GIGANTISCH),
  Name, `Seltenheit · Variante · Lv N`. Variante sichtbar über Farbe/Material des Modells (DinoBuilder).
- **Grösse:** `DinoBuilder.scaleFor(level, rarity)` (Seltenheit × Level) × `display.baseScale 0.45`,
  begrenzt auf 16 Studs Länge/Breite und 26 Studs Höhe (damit nichts in den Nachbarplatz ragt; sehr grosse Arten
  wie Sauropoden der hohen Seltenheiten sind deshalb gleich gross begrenzt, der Unterschied bleibt im Schild und Farbstreifen).
- **Leere Plätze** sieht nur der Besitzer (flacher Sockel + Interaktion "Dino ausstellen"). Besucher sehen nur belegte Plätze.

## 3. Remotes (System `Park`)

Alle über `Net.event("Park", Name)` / `Net.func("Park", Name)`. Tabellen vom Server enthalten nur
String-Schlüssel und Arrays (keine Zahlen-Schlüssel mit Lücken).

### Client -> Server

| Name | Parameter | Wirkung |
|---|---|---|
| `Place` (Event) | `uid: string, slotKey: string` | Dino auf Platz stellen. Antwort: `Result` |
| `Remove` (Event) | `slotKey: string` | Platz räumen. Antwort: `Result` |
| `Visit` (Event) | `userId: number` | zum Park dieses Spielers (im selben Server) teleportieren. Eigene UserId = eigener Park. Antwort: `Result`, `Location` |
| `Return` (Event) | – | zurück in die Lobby. Antwort: `Result`, `Location` |
| `GetState` (Func) | – | `{ plots = { {index, userId, name, rev, slots} }, slotCount, myPlotIndex?, myPlacements }` (nil bei Überlast) |
| `GetParkList` (Func) | – | Array `{ userId, name, plotIndex, parkScore, dinoCount, rarityScore, isSelf }`, absteigend nach `parkScore`. `parkScore` = Summe Raritätswert der ausgestellten Dinos, `rarityScore` = `profile.stats.rarityScore` (Agent 23) |

### Server -> Client

| Name | Parameter | Bedeutung |
|---|---|---|
| `PlotOpened` | `plotIndex, userId, name, rev, slots` | Park ist offen. `slots[slotKey] = { d = dinoId, v = variant, l = level, f = true? }` (`f` nur bei fossilisierten Dinos, Fehler-Runde B: Modell 5 % grösser). Ändern sich nur `l` oder `f`, wächst das Modell auf dem Client sanft, statt neu gebaut zu werden. |
| `PlotClosed` | `plotIndex` | Park weg (Besitzer ging) |
| `SlotChanged` | `plotIndex, rev, slotKey, entry \| false` | ein Platz hat sich geändert (`false` = leer). `rev` steigt; Clients ignorieren Älteres |
| `MyState` | `plotIndex, placements, slotCount` | nur an den Besitzer: `placements[slotKey] = uid` (für die UI) |
| `Location` | `"Lobby"` oder `"Park", ownerUserId, ownerName, plotIndex` | wo der Spieler gerade ist |
| `Result` | `action, ok, message, slotKey?` | Antwort auf eine Anfrage. `action` = `Place`, `Remove`, `Visit`, `Return`. `message` ist deutscher Text |

Die uid verlässt den Server nur zum Besitzer (`MyState`). Alle anderen sehen nur `{ d, v, l, f? }`.

### Öffentliche Funktionen (Dienste)

`ParkService.getPlotIndex(player)`, `isInPark(player)`, `getParkScore(player)`, `getPlacedCount(player)` (alle ohne Warten).
Genutzt von anderen Diensten, mit `pcall` oder Prüfung, falls der Dienst fehlt.
Der Park ruft `BattleService.isInBattle` und `TradeService.isTrading` lose auf (fehlt der Dienst: kein Sperrgrund).

### Client-API für die UI (Welle 3)

`ParkController` (Controller): Signale `SlotSelected(slotKey, uid?)`, `Results`, `MyStateChanged`, `LocationChanged`;
Funktionen `place`, `remove`, `visit`, `returnToLobby`, `getParkList`, `getMyPlacements`, `getLocation`, `setMaxDinos`, `getDebugCounts`.
`SlotSelected` kommt von einem ProximityPrompt am Sockel im eigenen Park (Welt-Interaktion, keine Menü-UI).

## 4. Prüfungen und Sicherheit

- Alle Parameter werden geprüft: Typ, Länge (uid ≤ 64), Platz-Schlüssel nur genau `p1`..`p60`, UserId ganzzahlig.
- Besitz: `profile.dinos[uid]` des **eigenen** Profils. Fremde uids -> `notOwned`. Dinos im Handel (`tradeId`) -> abgelehnt (zusätzlich vom Spielstand).
- Platz belegt -> abgelehnt (`allowReplace = false`). Derselbe Dino auf demselben Platz ist ein Nullbefehl.
  Ein Dino, der schon auf einem anderen Platz steht, wird verschoben (macht der Spielstand: höchstens ein Platz je Dino, höchstens 60 Plätze).
- Spam: `Net.rateLimit` 5/s für Ausstellen und Entfernen zusammen, 1/s fürs Reisen, Liste 1/s, Zustand 0.5/s.
  Änderungen werden `syncDelay = 0.15 s` gesammelt, nur echte Unterschiede erzeugen `SlotChanged`.
- **Dino verschwindet aus dem Park** (verkauft, gehandelt, fusioniert): der Spielstand räumt den Platz selbst
  (`deleteDino`) und meldet `ProfileChanged`. Der Dienst hört auf `park`, `dinos`, `trade`, `update`, `inventory`,
  vergleicht danach den Spielstand mit dem zuletzt gesendeten Stand und sendet die Unterschiede. Gleiches gilt für Level-Änderungen (Grösse/Schild).
  Zusätzlich heilt er Plätze, deren Dino fehlt.
- Reisen: nicht im Kampf (`BattleService.isInBattle`), nicht im Handel (`TradeService.isTrading`), nur mit lebendem Charakter.
  Nur Parks, die geöffnet sind (Spielstand geladen, Spieler im Server). Offline-Parks gibt es nicht.
  Streaming: `RequestStreamAroundAsync` vor dem Versetzen (nur bei `StreamingEnabled`).
  Ein neuerer Reiseauftrag löst einen älteren ab (Token). Verlässt der Besitzer den Server, werden Besucher zurück in die Lobby geschickt.
  Tod/Respawn = wieder Lobby.
- Aufräumen beim Verlassen: Parzelle zerstört, Besucher zurück, alle Merker (Ort, Token, Sync) gelöscht. Client zerstört Sockel und Modelle bei `PlotClosed`.

## 5. Lobby-Anbindung (Agent 27)

- Spawn-Teil der Lobby mit dem Tag `LobbySpawn` versehen (CollectionService) oder `SpawnLocation` / Teil `LobbySpawn` nennen.
  Sonst Rückweg = gemerkte Position vor dem Besuch, danach irgendein `SpawnLocation`, danach `lobby.fallbackPosition`.
- Das Parkportal in der Lobby: UI ruft `ParkController.visit(Players.LocalPlayer.UserId)` (eigener Park) oder zeigt `getParkList()`.

## 6. Leistungs-Abschätzung

Gemessen an `src/shared/ModelData` (111 Modelle): Teile pro Dino bei `detail = "low"`: **107 bis 160, Median 132, Durchschnitt 133** (full: Ø 220).
`animated = false`: keine Gelenke, keine Welds, kein AnimationController; alle Teile verankert, `CanCollide/CanTouch/CanQuery = false`.

Je Platz: 133 (Dino) + 2 (Sockel + Farbstreifen) + 1 BillboardGui ≈ **135 Teile**.

| Größe | Rechnung | Teile |
|---|---|---|
| ein voller Park | 60 × 135 | ~8'100 |
| alle Parks (40), wenn der Server alles baut | 40 × 8'100 | ~324'000 (nicht tragbar) |
| Server mit Client-Bau: Hüllen | 40 × 15 | 600 (+ 80 SurfaceGuis) |
| Client PC, volle Auswahl | `maxDinos` 60 × 135 + eigene leere Sockel | ≤ ~8'200 |
| Client Handy | `maxDinos` 20 × 135 + eigene leere Sockel (≤ 60) | ≤ ~2'800 |
| Client in der Lobby (kein Park in Reichweite) | – | 0 |

Weitere Massnahmen: Schatten der Park-Dinos nur am PC; Schilder nur bis 60 (PC) / 40 (Handy) Studs sichtbar;
Modelle werden in einer Warteschlange gebaut (PC: 2 pro Durchgang, Zeitbudget 4 ms; Handy: 1 alle 0.05 s, 3 ms),
die nächsten zuerst; Entfernen mit 15 Studs Hysterese gegen Flackern; Regenbogen-Farbwechsel nur 5 mal pro Sekunde und für höchstens 6 Modelle;
Auswahl-Durchlauf alle 0.3 s (PC) / 0.4 s (Handy), nur Parks innerhalb der Reichweite werden angeschaut.
Netzwerk: ~50 Byte je Platz; voller Park ~3.6 KB; 40 volle Parks ~144 KB einmalig beim Beitritt (`GetState`); danach nur Änderungen.

`Workspace.StreamingEnabled = true` wird empfohlen (Parzellen sind `ModelStreamingMode.Atomic`); der Park-Bau ist davon unabhängig.

## 7. Gesetzte Werte (alle in `Config/Park.luau`)

| Wert | Standard |
|---|---|
| Ursprung / Raster / Abstand / maxPlots | `(6000, 0, 0)` / 5 Spalten / `250 × 200` / 40 |
| Plätze | 10 × 6 = 60, Zelle 18 Studs, Parzelle 200 × 148 |
| Sockel | 14 Studs, 1.2 hoch (leer 0.4), Farbstreifen 0.3, Neon ab Mythisch |
| Anzeige | `baseScale 0.45`, max. 16 Studs Länge/Breite, 26 Höhe, Blick zum Eingang |
| Render PC / Handy: `maxDinos` | 60 / 20 |
| Render PC / Handy: `dinoDistance` | 130 / 80 Studs |
| Render PC / Handy: `signDistance` | 60 / 40 Studs |
| Hysterese, Auswahl-Intervall PC / Handy | 15 Studs, 0.3 s / 0.4 s |
| Ersetzen eines belegten Platzes | aus (`allowReplace = false`) |
| `syncDelay` | 0.15 s |
| Rate-Limits (pro s) | Ausstellen 5, Reisen 1, Liste 1, Zustand 0.5 |
| Besuch | Ankunft 8 Studs hinter dem Tor, 3.5 Studs hoch, Streaming-Wartezeit 5 s |
| Lobby-Tag | `LobbySpawn`, Ersatz `(0, 10, 0)` |

Handy-Erkennung: `TouchEnabled and not KeyboardEnabled`. Änderungsvorschlag an Agent 1: `Park` in `Config/init.luau` eintragen (hier verboten).

## 8. In Studio zu testen

1. Beitritt: Parzelle erscheint bei (6000, 0, 0), Tor-Schild zeigt den Anzeigenamen, zweiter Spieler bekommt Parzelle 2.
2. `ParkController.place(uid, "p1")`: Dino steht mit Sockel, Schild und Variante; Fremde uid und `"p61"`, `"p01"`, `nil` werden abgelehnt (`Result`).
3. Dino verkaufen / fusionieren / handeln: verschwindet bei allen Clients nach ~0.2 s. Level-Up: Schild und Grösse ändern sich.
4. Zweiter Client besucht den Park: Teleport hinter dem Tor, Dinos werden nach und nach gebaut, nur die nächsten 60 (PC) / 20 (Handy-Emulation).
5. Besitzer verlässt den Server: Besucher landen in der Lobby, Sockel verschwinden.
6. `ParkController.getDebugCounts()` beim Durchlaufen mehrerer Parks: `dinos` überschreitet `maxDinos` nie.
7. Prüfen: Pyramiden-Zähne (low hat keine), `Model:ScaleTo` mit `animated = false`, Rainbow-Update, Glas-Look von Diamond auf dem Handy, BillboardGui-Grösse, ProximityPrompt-Darstellung auf Touch.
8. Teleport mit `StreamingEnabled = true`: kein Durchfallen.

## 9. Unsicherheiten

- Kein Compiler, nichts gelaufen. Typfehler (`--!strict`) sind möglich, vor allem bei Instanz-Pfaden.
- Bau-Kosten eines Dinos auf schwachen Handys (Klonen + `ScaleTo` + `applyVariant`) sind geschätzt; Stellschrauben: `maxDinos`, `buildInterval`, `buildsPerStep`.
- Werte der Config werden bei Handy `table.clone`-d; `setMaxDinos` wirkt nur auf den Client.
- Die Lobby (Agent 27) existiert noch nicht: Rückweg nutzt Tag `LobbySpawn` oder Ersatz.
- `ParkController` erwartet `Rarities`, `Variants`, `DinoBuilder`, `ModelData` im Shared-Ordner; fehlt ein Dino-Modell, benutzt DinoBuilder den Platzhalter (Rex).
