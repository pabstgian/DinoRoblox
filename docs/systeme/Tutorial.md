# Tutorial: Neuer-Spieler-Weg

Ein kurzer, geführter Ablauf für neue Spieler: erstes Ei öffnen, Team aus 3 Dinos setzen, erster Kampf.

**Eier statt Packs (09.12.2026):** Es gibt kein Gratis-Ziehen mehr. Neue Spieler starten mit 300 Münzen, das Ei
`Trias_1` kostet 100: drei Eier ergeben genau das erste Team. Der erste Kampf ist Trainer 1 von Trias
(`Config/Trainers.luau`). Die Schritte unten sind darauf umgestellt.
Danach erscheint er nie wieder. Das Tutorial vergibt nichts von Wert.

**Stand:** von Hand gegengelesen, `rojo build` läuft, **nicht in Roblox Studio gelaufen** (kein Luau-Compiler).
Unsichere Stellen sind im Code mit `-- STUDIO-TEST:` markiert, Testliste in Abschnitt 9.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Tutorial.luau` | Schritte, Texte, Zeiten, Anzeige, Sounds, Werte für den fairen ersten Kampf. Nicht in `Config/init.luau`: `require(ReplicatedStorage.Shared.Config.Tutorial)` |
| `src/server/Services/TutorialService/init.luau` | Server: Fortschritt prüfen und speichern (Data-API), Remotes, Nachholen |
| `src/client/Controllers/TutorialController/init.luau` | Client: Tafel mit Hinweisen und Knöpfen, Wegweiser-Pfeil, Kampf-Hinweis, Erkennung des Fortschritts |
| `src/client/Controllers/LobbyController/init.luau` | kleine Einfügung: `LobbyController.setGuide(zoneName?, label?)` (Abschnitt 6) |
| `src/client/UI/TeamSuggest.luau` | Fehler-Runde C: gemeinsame Regel "stärkstes Team" (auch Knopf "Vorschlag" im Team-Fenster) |
| `src/server/Services/MatchmakingService/init.luau` | Fehler-Runde C: fragt `getFirstBattleSettings` ab (Abschnitt 7) |

Vorher (Befund): Der Wegweiser zeigte nur zum Trias-Portal, solange der Spieler keinen Dino hatte (Attribut
`LobbyGuide`, LobbyService). Team und erster Kampf hatten keine Führung. Das Tutorial-Feld im Spielstand
(`profile.tutorial`, `Data.setTutorialStep/Completed/Flag`) hatte keinen Nutzer (`docs/ABGLEICH.md` Nr. 88, 106, Teil C Nr. 7).

## 2. Ablauf

| Nr. | `id` | Ziel | Hinweis und Knöpfe | erledigt, wenn (Server prüft) |
|---|---|---|---|---|
| 1 | `Draw` | erstes Ei öffnen | Pfeil zum Eier-Shop (Zone `Shop`), Knopf «Eier öffnen» (`DrawUIController.open("Trias_1")`, öffnet den Dialog des Eis) | mindestens 1 Dino |
| 2 | `Team` | Team aus 3 Dinos | Unter 3 Dinos: Balken «1 / 3 Dinos», Pfeil zum Eier-Shop, «Eier öffnen». Ab 3 Dinos: «Team öffnen» (`MenuController.open("Team", { tab = "team" })`) und «Vorschlag übernehmen» | volles Team (`Config.Battle.teamSize`) |
| 3 | `Battle` | erster Kampf | Pfeil zur Kampf-Arena, «Kampf öffnen» (`BattleUIController.openTrainer("Trias")`, Reiter «Trainer»), dort «Kämpfen» bei Trainer 1. Startet der Spieler stattdessen die 1v1-Suche: «Gegner wird gesucht». Beim Kampfbeginn 7 s Hinweis zu Kreisen und BLOCK. Team unvollständig: «Team öffnen» | ein Kampf beendet (nicht abgebrochen) oder Kampfbilanz > 0 |
| – | – | Abschluss | Tafel «Geschafft!», schliesst nach 20 s oder per Knopf | – |

- **Überspringen:** Knopf oben in der Tafel, mit Rückfrage in der Tafel selbst («Weiter lernen» / «Ja, überspringen»).
- **Nie wieder:** Nach Abschluss oder Überspringen ist `completed = true` im Spielstand. Der Client zeigt dann nichts mehr.
- **Alte Spielstände:** Ist beim Laden schon alles erfüllt (z. B. Kampfbilanz > 0), schliesst der Server still ab
  (Flag `autoCompleted`). Teilweise erfüllt: das Tutorial beginnt beim ersten offenen Schritt.
- **Vorschlag übernehmen:** Der Client nimmt die 3 stärksten Dinos aus dem letzten `Inventory.Update` (Seltenheit, dann
  Level; Dinos im Handel nicht) und schickt sie mit dem vorhandenen `Battle.SetTeam(uids)`. Der Server prüft wie immer.

## 3. Spielstand

Nur über die Data-API (`src/server/Data`, nicht geändert):

| Feld | Bedeutung | geschrieben mit |
|---|---|---|
| `profile.tutorial.step` | Anzahl erledigter Schritte, 0 bis 3 | `Data.setTutorialStep(player, step)` |
| `profile.tutorial.completed` | fertig oder übersprungen, bleibt true | `Data.setTutorialCompleted(player, true)` |
| `profile.tutorial.flags` | `finished`, `skipped` oder `autoCompleted` | `Data.setTutorialFlag(player, flag, true)` |

Gelesen wird mit `Data.getProfile(player)` (Team, Kampfbilanz) und `Data.getDinoCount(player)`.

## 4. Remotes (System `Tutorial`, über `Shared.Net`)

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `GetState` | RemoteFunction | Client → Server | – | `State` |
| `Advance` | RemoteEvent | Client → Server | `step: number` (Nummer des erledigten Schritts, 1 bis 3) | Antwort als `State` mit `code` |
| `Skip` | RemoteEvent | Client → Server | – | Antwort als `State` mit `code` |
| `State` | RemoteEvent | Server → Client | `State` | beim Laden des Spielstands, nach jeder Änderung (solange das Tutorial läuft), als Antwort auf `Advance` und `Skip` |

```lua
State = {
  ok,          -- false: Spielstand nicht geladen ("notLoaded"), zu schnell ("tooFast") oder Fehler ("failed")
  code,        -- nil oder Ergebnis der Anfrage (siehe unten)
  enabled,     -- Config.Tutorial.enabled
  step,        -- erledigte Schritte (0 .. stepCount)
  stepCount,   -- Anzahl Schritte (3)
  completed,   -- true: fertig oder übersprungen
  skipped,     -- true: übersprungen
  dinoCount,   -- Dinos im Inventar
  teamCount,   -- Dinos im Team
  teamSize,    -- Config.Battle.teamSize (3)
}
```

Codes: `notLoaded`, `invalidStep` (keine ganze Zahl 1 bis 3), `alreadyDone` (nicht vorwärts), `notReady` (Bedingung
nicht erfüllt), `alreadyCompleted` (Abschluss war schon), `skipDisabled`, `failed`, `tooFast`.

Ratenbegrenzung (`Net.rateLimit`, Burst = 2x): `GetState` 1/s, `Advance` 2/s, `Skip` 0,5/s (`Config.Tutorial.server.rateLimits`).

## 5. Server-Regeln (TutorialService)

- **Gültige Schritt-Nummer:** ganze Zahl, 1 bis Anzahl Schritte. Alles andere: `invalidStep`, nichts geändert.
- **Nur vorwärts:** `step` muss grösser sein als der gespeicherte Schritt. Sonst `alreadyDone`.
- **Bedingung am Spielstand:** `Draw` = `Data.getDinoCount >= 1`, `Team` = `#profile.team >= teamSize`,
  `Battle` = in dieser Sitzung `BattleService.BattleEnded` mit dem Spieler (Grund nicht `Aborted`) oder
  `battle.wins + battle.losses >= 1`. Eine spätere Bedingung gilt auch für die früheren (ein Kampf braucht ein Team).
- **Abschluss einmalig:** `completed` wird genau einmal auf true gesetzt (beim letzten Schritt oder beim Überspringen),
  danach ändert der Dienst nichts mehr.
- **Nachholen:** Bei `Data.ProfileLoaded`, `Data.ProfileChanged` (`dinos`, `team`, `battle`, `update`, `trade`), bei
  `BattleEnded` und bei `GetState` rückt der Server selbst auf den höchsten erfüllten Schritt vor. Die Meldung des
  Clients ist damit nur schneller, nicht nötig.
- Nichts von Wert: keine Währung, keine Dinos, keine XP.

Öffentliche Funktionen (Server, mit Punkt, warten nie):

| Funktion | Zweck |
|---|---|
| `TutorialService.getState(player)` | wie `State`, oder nil ohne Spielstand |
| `TutorialService.isActive(player)` | läuft das Tutorial? |
| `TutorialService.getFirstBattleSettings(player)` | Werte für den fairen ersten Kampf (Abschnitt 7) oder nil |

## 6. Client (TutorialController)

**Erkennung** (nur vorhandene Remotes und Attribute, alles verzögert und in `pcall`):

| Quelle | Wofür |
|---|---|
| `Draw.Result` | erste Karte gezogen: `Advance(1)` |
| `Inventory.Update` | Anzahl Dinos und `inTeam`: Balken, Knöpfe, `Advance(2)`; Grundlage für den Team-Vorschlag (`TeamSuggest.pick`) |
| `Battle.Ended` | Kampf vorbei (nicht `Aborted`): `Advance(3)` |
| Attribut `InBattle` | Tafel ausblenden, Kampf-Hinweis zeigen |
| `Matchmaking.Status`, `Battle.QueueState`, `Battle.Started` | Text «Gegner wird gesucht» |
| `Tutorial.State` / `GetState` | Stand, Zähler, Abschluss |

**Anzeige:** eigenes ScreenGui `DinoTutorial`, gebaut mit `UI/Kit.luau` und `UI/Theme.luau` (nur benutzt), gleiche
Skalierung wie die Menüs (`Kit.getScale`). DisplayOrder 15: über den Menüs (10), unter Zieh-UI und Kampf-UI.

- Tafel rechts mittig: «Schritt 1 von 3», Überspringen, Titel, Text, Balken, Knöpfe. Nach jedem Schritt leuchtet der
  Rahmen kurz grün, Sound `reward` (falls belegt).
- Ist ein Fenster offen (`MenuController.isOpen()`, `DrawUIController.isOpen()`, `BattleUIController.isOpen()`), steht
  statt der Tafel ein kleiner, nicht klickbarer Hinweis oben links («Wähle 3 Dinos für dein Team.»).
- Im Kampf: alles aus, ausser beim ersten Kampf 7 s ein Hinweis oben Mitte (DisplayOrder kurz auf
  `ui.battleTipDisplayOrder`, nicht klickbar).

**Wegweiser in der Welt:** `LobbyController.setGuide(zoneName?, label?)` (neu, kleine Einfügung). Pfeil und Text zur
Zone (`Portal_Trias` bzw. `Battle`), Vorrang vor dem Attribut `LobbyGuide`. `setGuide(nil)` gibt an das Attribut zurück
(dann gilt wieder der alte Wegweiser für Spieler ohne Dino). Mit Tutorial-Wegweiser zeigt der LobbyController seinen
eigenen Hinweis-Toast nicht.

Öffentlich: `TutorialController.isActive()`, `TutorialController.getStep()` (`"Draw"`, `"Team"`, `"Battle"` oder nil).

### Stand 13.12.2026 (Anzeige und Pfeile)

- Anzeige im neuen UI-Stil: `TutorialController/View.luau` (UIStyle/Kit, Farben Blau/Grün/Bernstein/Rot, Bilder aus
  `Config/UiIcons`). Der Controller baut weiter mit `buildView` auf, was zu sehen ist, und übergibt es an `View`
  (Tafel rechts mit "Schritt x von 4" und Punkten, Chip, Kampf-Tipp, Dialog "Überspringen?", Abschluss-Fenster mit
  "2× GLÜCK für 15 Minuten").
- Pfeile (`TutorialController/Arrow.luau`): Türkis statt Gelb (auf dem Sandboden gut sichtbar). Feste Wege aus
  `Config.Tutorial.arrow.routes` statt PathfindingService: zum ersten Ei über die linke Treppe auf die Tribüne und
  dann nach links; zum Kampf-Terminal die Treppe runter und gerade links am Portal vorbei. Die Punkte gelten für
  die Lobby bei Z = 0 und werden je `lobbyStride` (4000) verschoben. Spitzen liegen per Raycast auf dem Boden.

## 7. Fairer erster Kampf (seit Fehler-Runde C angeschlossen)

Ohne Tutorial gilt der normale 1v1-Ablauf: Suche, nach 25 s ein Bot mit ±5 % der Team-Stärke und Können 0,35 bis 0,7
(`docs/systeme/Matchmaking.md`). Für den **ersten Kampf im Tutorial** liefert `TutorialService.getFirstBattleSettings(player)`
die Werte aus `Config.Tutorial.firstBattle`, aber nur, solange der Spieler beim Schritt `Battle` ist **und** noch keinen
Kampf beendet hat (`battleSeen` in der Sitzung, `battle.wins + battle.losses` im Spielstand). Sonst nil.

| Wert | Standard | Wirkung in MatchmakingService |
|---|---|---|
| `botWaitSeconds` | 5 | Bot schon nach 5 s statt `Config.Matchmaking.bot.waitSeconds` (25) |
| `strengthFactor` | 0,85 | Bot-Team-Stärke × 0,85 (statt ±5 % Streuung) |
| `skill` | 0,3 | Bot-Können fest 0,3 (statt 0,35 bis 0,7) |
| `preferBot` | true | keinen echten Gegner suchen, gleich den Bot |

Umsetzung (`MatchmakingService/init.luau`, Fehler-Runde C): `join` speichert die Werte im Eintrag (`entry.firstBattle`,
verzögert über `callService`), `refreshEntries` frischt sie in jedem Takt auf. `matchPlayers` überspringt Einträge mit
`preferBot` (nur wenn `Config.Matchmaking.bot.enabled`), `matchBots` nimmt `botWaitSeconds` je Eintrag, `startBotMatch`
rechnet die Ziel-Stärke × `strengthFactor` ohne Streuung und setzt das Können fest auf `skill`. BattleService braucht
nichts. Fehlt TutorialService oder ist `enabled = false`: normale Suche.

STUDIO-TEST: Ein Team aus Level-1-Dinos lässt sich evtl. nicht schwächer bauen (Level-Untergrenze in `BotTeam`); dann
ist der Bot gleich stark, aber mit Können 0,3. Geht das Bot-Team gar nicht, baut BattleService das alte Ersatz-Team
(ohne Abschwächung).

## 8. Offene Werte (alle in `src/shared/Config/Tutorial.luau`)

| Wert | Standard | Bedeutung |
|---|---|---|
| `enabled`, `allowSkip` | true, true | Tutorial an, Überspringen erlaubt |
| `steps[*].zone`, `portal`, `egg`, `trainer` | `Shop`/`Trias`/`Trias_1`, `Battle`/`{ age = "Trias", step = 1 }` | Ziel des Pfeils und des Knopfs (`egg` vor `portal`; `trainer` öffnet den Trainer-Reiter) |
| `server.rateLimits` | 1 / 2 / 0,5 pro s | GetState / Advance / Skip |
| `firstBattle.*` | 5 s, 0,85, 0,3, true | fairer erster Kampf (Abschnitt 7) |
| `timing.startDelaySeconds` | 3 | erste Abfrage nach dem Start |
| `timing.stateAttempts`, `stateRetrySeconds` | 10, 3 | Wiederholung, solange der Spielstand lädt |
| `timing.pollSeconds` | 0,4 | Takt für «Fenster offen?» |
| `timing.advanceRetrySeconds` | 2 | gleiche Meldung frühestens wieder |
| `timing.battleTipSeconds` | 7 | Kampf-Hinweis |
| `timing.doneAutoHideSeconds` | 20 | «Geschafft!» schliesst selbst |
| `ui.displayOrder`, `battleTipDisplayOrder` | 15, 34 | Ebenen |
| `ui.panel*`, `chip*`, `tip*` | rechts mittig 300 (kompakt 250), oben links, oben Mitte 460 | Lage und Breite |
| `sounds.stepDone`, `finished` | `reward` | Sound-Schlüssel aus `Config/Sounds.luau` |

## 9. Studio-Testliste

1. Neues Konto mit 300 Münzen: nach etwa 3 s erscheint die Tafel «Schritt 1 von 3», Pfeil und Text über dem
   Eier-Shop. Kein doppelter Hinweis-Toast des LobbyControllers.
2. «Eier öffnen» öffnet den Dialog von `Trias_1`; dabei wird die Tafel zum Chip oben links. Ein Ei öffnen: nach der
   Enthüllung Schritt 2, Rahmen leuchtet grün.
3. Schritt 2 mit 1 bis 2 Dinos: Balken «1 / 3 Dinos», Pfeil zum Eier-Shop. Nach 3 Eiern sind die Münzen weg (300). Mit 3 Dinos: «Team öffnen» öffnet das
   Team-Fenster, «Vorschlag übernehmen» setzt die 3 stärksten (Team-Fenster zeigt sie nach dem Update).
4. Schritt 3: Pfeil zur Kampf-Arena, «Kampf öffnen» öffnet den Reiter «Trainer» von Trias, «Kämpfen» bei Trainer 1
   startet den Trainer-Kampf (Eier 09.12.2026). Wer stattdessen «Gegner suchen» wählt: nach 5 s Bot-Kampf
   (Abschnitt 7), kein echter Gegner, auch wenn ein zweiter Spieler sucht. Zweiter Kampf: wieder normal.
   Beim Kampfbeginn Hinweis oben Mitte, Kreise darunter lassen sich tippen.
5. Kampfende: «Geschafft!» erscheint, sobald das Ergebnis-/Kampf-Fenster zu ist. Rejoin: kein Tutorial mehr.
6. Überspringen: Rückfrage in der Tafel, «Ja, überspringen» blendet alles aus. Rejoin: kein Tutorial.
7. Altes Konto mit Kampfbilanz: kein Tutorial, Flag `autoCompleted`.
8. Handy (844 x 390) und PC (1920 x 1080): Tafel verdeckt weder HUD noch Sprung-Knopf, Chip verdeckt kein Fenster-X.
9. Server-Log: keine `[Tutorial]`-Warnungen. Falsche `Advance`-Werte (z. B. 99, -1, 1.5, "x") ändern nichts.

## 10. Bekannte Grenzen

- Seit Fehler-Runde C hat auch das Team-Fenster einen Knopf "Vorschlag"; beide nutzen `UI/TeamSuggest.luau`
  (Seltenheit, dann Level, dann uid; Dinos im Handel nicht).
- Der faire erste Kampf gilt nur für den allerersten Kampf; wer das Tutorial überspringt, bekommt ihn nicht.
- Ohne `LobbyController.setGuide` (ältere Fassung) fehlt nur der Pfeil zu Kampf-Arena; die Tafel geht trotzdem.
- `docs/systeme/Lobby.md` nennt `setGuide` noch nicht (Abschnitt 3 dort, gehört dem Lobby-Bereich).
