# Begleiter (CompanionService + CompanionController, Agent 21)

Dinos laufen dem Spieler in der Lobby nach wie Pets und geben passiv Glück. Sie kämpfen nicht mit. Der Server
entscheidet, wer welche Begleiter hat und wie viel Glück sie geben. Der Client baut die Modelle nur zur Anzeige.

**Stand:** Code geschrieben und von Hand gegengelesen, aber noch nicht in Roblox Studio gelaufen (kein
Luau-Compiler vorhanden). Liste der Dinge, die in Studio zu prüfen sind: Abschnitt 8.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/server/Services/CompanionService/init.luau` | Server: ausrüsten/ablegen, Slots, Glück, Replikation |
| `src/client/Controllers/CompanionController/init.luau` | Client: Modelle bauen, Formation, Bewegung, LOD, Pool |
| `src/client/Controllers/CompanionController/ProceduralAnim.luau` | Platzhalter-Animation (Walk/Idle) über die Motor6D-Gelenke, austauschbar |
| `src/shared/Config/Companions.luau` | Slots, Varianten-Faktor, Glücks-Deckel, alle Darstellungs- und Leistungswerte |

Gelesen (nicht geändert): `Config/Luck.luau` (`companionLuck`), `Config/Leveling.luau`, `Config/Variants.luau`,
`Shared/Data` (`getRarity`), `Shared/Modules/DinoBuilder.luau`, `Shared/ModelData`, `Server/Data` (Spielstand).

## 2. Spielstand und Slots

Gespeichert wird im Profil: `profile.companions` (Liste der uids) und `profile.companionSlots`. Der Dienst schreibt
nur über `Data.setCompanions` und `Data.setCompanionSlots`. Das Data-Modul prüft in einem Schritt: eigene uid, nicht im
Handel (`tradeId`), keine Doppelten, höchstens `companionSlots`. Ein Dino darf gleichzeitig im Kampf-Team und
Begleiter sein (Begleiter kämpfen nicht).

**Slots:** 3 gratis (`Companions.freeSlots`), mit Gamepass `CompanionSlots5/10/20` die GESAMTE Zahl 5/10/20 (höchste
Stufe zählt). Der Dienst fragt `MonetizationService.ownsPass(player, key)` in `pcall` (fehlt der Dienst oder die
Funktion: Standard 3). Geprüft wird beim Laden des Profils, bei `MonetizationService.PassChanged` und beim
Ausrüsten, wenn alle Plätze belegt sind.

**Slots werden nur erhöht, nie automatisch gesenkt.** So kann ein Fehler bei der Gamepass-Abfrage keinen Spieler
seine Begleiter kosten. Folge: Ein zurückerstatteter Gamepass senkt die Slots nicht (nur manuell über
`Data.setCompanionSlots`). Der Client kann die Slot-Zahl nie beeinflussen.

## 3. Remotes (System "Companion", `ReplicatedStorage.Remotes.Companion.<Name>`)

Der Server prüft jeden Parameter (Typ, Länge, Besitz). Tempolimit: `Config.Companions.requestsPerSecond` (4/s, Burst 8).

| Name | Typ | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `Equip` | RemoteFunction | Client -> Server | `uid: string` | `(ok: boolean, code: string?, text: string?)`. Bereits ausgerüstet = `true`. |
| `Unequip` | RemoteFunction | Client -> Server | `uid: string` | `(ok, code, text)`. Nicht ausgerüstet = `true`. |
| `SetAll` | RemoteFunction | Client -> Server | `uids: {string}` (Reihenfolge = Formation, höchstens 20) | `(ok, code, text)`. Alles oder nichts. |
| `GetState` | RemoteFunction | Client -> Server | – | `State` (siehe unten) oder `nil` |
| `State` | RemoteEvent | Server -> Besitzer | `State` | wird bei jeder Änderung (und beim Laden) an den Besitzer geschickt |

`State = { slots: number, maxSlots: number (20), uids: {string}, luckBonus: number }`. `luckBonus` ist das gesamte
Begleiter-Glück (für die Anzeige "alle aktiven Boni"; die Zahl für das Ziehen kommt aus `DrawService`).

Fehlercodes (`code`, dazu deutscher `text`): `invalidArgument`, `notLoaded`, `notOwned`, `inTrade`, `noFreeSlot`
(oder `tooMany` von Data), `duplicate`, `rateLimited`, `error`.

Es gibt kein Remote pro Frame. Positionen berechnet jeder Client selbst aus der Spielerposition.

## 4. Replikation an alle Clients (ohne Modelle)

Der Server setzt am **Player** das Attribut `Companions` (String):

```
DinoId,Variante,Level[,F];DinoId,Variante,Level[,F];...   z.B.  TyrannosaurusRex,Gold,12;Velociraptor,None,999,F
```

`,F` (seit der Fehler-Runde B, 07.12.2026) = fossilisiert: Der Client baut das Modell 5 % grösser
(`DinoBuilder.scaleFor(..., fossil)`). Ändert sich Level oder Fossil, wächst das Modell sanft (`DinoBuilder.tweenScale`).
Über jedem Begleiter steht ein Grössenschild (Name, Seltenheit, Variante, Level), abschaltbar über `NAMEPLATE` oben in
`CompanionController/init.luau`.

Nur ausgerüstete Begleiter (höchstens `companionSlots`), in der Formations-Reihenfolge, **ohne uids**. Leer = keine.
Jeder Client hört mit `GetAttributeChangedSignal("Companions")` und baut die Modelle lokal. Neue Spieler bekommen das
Attribut beim Beitritt automatisch. Das Attribut wird nur geschrieben, wenn sich der Text ändert (auch Level-Ups
ändern ihn, weil die Grösse vom Level abhängt).

**Kampf:** Der Client hört auf das Spieler-Attribut **`InBattle`** (boolean). `BattleService` (Agent 16) setzt es
auf `true`, solange der Spieler in einem Kampf ist, und danach auf `false`/`nil`. Bei `true` sind die Begleiter
dieses Spielers bei allen ausgeblendet. (Beim Schreiben dieses Dokuments setzt BattleService das Attribut noch nicht
nachweislich: Absprache mit Agent 16 nötig, siehe Abschnitt 8.)

## 5. Glück-Formel

```
Begleiter-Glück je Begleiter = Luck.companionLuck[Seltenheit] × Companions.variantLuckMultiplier[Variante]
CompanionService.getLuckBonus(player) = min( Summe über alle ausgerüsteten Begleiter, Companions.maxLuckBonus )
```

- `getLuckBonus` ist ADDITIV (`Luck.compute`: `baseLuck + erspielt + Begleiter`). Serie, Gamepass 2×, Trank und
  Event-Multiplikatoren multipliziert `DrawService` danach darüber. Der Event-Haken (`Luck.eventMultipliers`) liegt
  dort; hier wird nichts multipliziert.
- Gezählt werden höchstens `companionSlots` Begleiter (Absicherung, falls die Liste länger wäre).
- Die Seltenheit kommt aus `Shared.Data.getRarity(dinoId)` (Dino, Hybrid und Fantasy). Unbekannt = 0 (Warnung einmal).
- Ohne Profil: `0`.

**Entscheidung Varianten:** Die Varianten-CHANCEN beim Ziehen bleiben fest und unberührt (Prompt, `Variants.luau`).
Begleiter-Glück nach Variante ist erlaubt und hier gesetzt als kleiner Bonus (Standard, OFFEN):

| None | Gold | Diamond | Shadow | Neon | Galaxy | Rainbow |
|---|---|---|---|---|---|---|
| ×1 | ×1.10 | ×1.20 | ×1.35 | ×1.50 | ×1.75 | ×2.00 |

Beispiele: Epic ohne Variante 0.04, Epic Gold 0.044, Secret Rainbow 0.60. 20 Slots voller Secret = 6.0, voller
Secret-Rainbow = 12.0, gedeckelt auf `maxLuckBonus` (seit der Fehler-Runde 07.12.2026: 1'000, vorher 10; mit
Deckel 10 waren die Slot-Gamepässe wertlos, docs/balancing.md 13.2 Befund 4). Zum Vergleich: erspieltes Glück bis 5'000, Basis 1.

**Hinweis für DrawService (Agent 15):** `Luck.compute` rechnet Begleiter-Glück nur aus Seltenheiten
(`companionRarityIds`) und kennt den Varianten-Faktor nicht. Für das Ziehen soll `CompanionService.getLuckBonus(player)`
(Zahl) benutzt werden, nicht `companionRarityIds`. `Luck.compute` müsste dafür einen fertigen Begleiter-Wert annehmen.

## 6. Darstellung (Client)

- **Eigener Aufbau pro Client:** Für jeden Spieler im Server (auch den eigenen) gibt es einen "Besitzer"-Eintrag mit
  seinen Begleitern. Modelle entstehen erst, wenn der Begleiter sichtbar sein soll (Budget, Distanz, kein Kampf),
  höchstens `buildsPerFrame` (1) pro Frame, und werden mit `DinoBuilder.build(id, { detail = "low", animated = true,
  anchored = true, castShadow = false, scale = ... })` gebaut (Variante sichtbar, Regenbogen färbt alle 0.25 s um).
- **Grösse:** `DinoBuilder.scaleFor(level, Seltenheit) × sizeFactor (0.35)`, begrenzt auf `minScale 0.2 .. maxScale 1.0`
  und auf höchstens 9 Studs Länge / 8 Studs Höhe. Seltene Dinos bleiben so grösser als gewöhnliche, aber ein
  Secret-Dino füllt die Lobby nicht aus.
- **Formation:** Reihen hinter dem Spieler (3 pro Reihe, `followDistance 5`), jede Reihe zentriert. Plätze richten
  sich nach der Blickrichtung des Spielers (geglättet) und nach der Grösse der Begleiter. Reihenfolge = Reihenfolge
  im Attribut.
- **Bewegung:** weiche Annäherung an den Platz (`followSharpness 6`, höchstens 48 Studs/s), springt neben den
  Spieler, wenn weiter als 60 Studs weg (Teleport, Respawn). Blickrichtung: beim Laufen in Bewegungsrichtung, im
  Stand wie der Spieler. Höhe: Raycast von oben auf den Boden (nur bei Bewegung oder alle 1 s, höchstens 8 pro Frame
  für alle Begleiter, Charaktere ausgeschlossen, Wasser und nicht kollidierende Teile ignoriert), geglättet.
  Flugsaurier/Vögel schweben 2-2.5 Studs über dem Boden, Meeresreptilien 0.8.
- **Animation:** `CompanionController.playAnim(model, "Walk" | "Idle")`. Walk ab 1.5 Studs/s, Idle unter 0.6 (mit
  Hysterese). `ProceduralAnim.luau` dreht dafür `Motor6D.Transform` von Beinen, Knien, Füssen, Armen, Rumpf, Hals/Kopf,
  Schwanz, Flügeln und Flossen (Gelenk-Namen wie `docs/modelle.md` Abschnitt 6, fehlende Gelenke werden übersprungen).
  **Austausch:** Agent 34 liefert ein Modul mit `attach(model, info)`, `detach(model)`, `play(model, name)` und
  optional `step(model, dt, speed)` und ruft `CompanionController.setAnimProvider(neuesModul)`. Echte Animationen
  brauchen kein `step`.
- **Aufräumen:** Verlässt ein Spieler den Server, gehen seine Modelle in den Pool (oder werden zerstört), alle
  Verbindungen werden getrennt. Respawn: der Besitzer sucht seine `HumanoidRootPart` neu (bis dahin ausgeblendet),
  die Begleiter springen neben den neuen Charakter. Ändert sich die Liste, bleiben Modelle gleicher (Dino, Variante)
  erhalten und werden nur neu skaliert.
- **Öffentliche Funktionen:** `playAnim`, `setAnimProvider`, `setEnabled(bool)` (alle ausblenden),
  `setShowOthers(bool)` (nur die Begleiter anderer ausblenden), `getVisibleCount()`, `getQuality()`. Eine Einstellungs-UI
  kann damit später "Begleiter verstecken" anbieten.

## 7. Leistung

### Grenzen (alle in `Config.Companions.visual`)

| Wert | Desktop | Handy (Touch, keine Tastatur) |
|---|---|---|
| sichtbare Begleiter gesamt (`maxVisibleTotal`) | 30 | 10 |
| davon eigene (`maxOwnVisible`) | 20 | 6 |
| je fremder Spieler (`maxPerOtherPlayer`) | 4 | 2 |
| Modelle neu bauen pro Frame (`buildsPerFrame`) | 1 | 1 |
| Pool unsichtbarer Modelle (`poolSize`) | 16 | 10 |

Eigene Begleiter haben Vorrang, dann nach Abstand zur Kamera. Die Glücks-Wirkung hängt nicht an der Sichtbarkeit:
auch Begleiter, die wegen der Grenze nicht gezeigt werden, zählen bei `getLuckBonus`.

- **Distanz-LOD** (Abstand Kamera - Spieler): bis 60 Studs jede Frame; 60-140 Studs nur ~15-mal pro Sekunde
  (Position und Animation); weiter als 140 Studs ausgeblendet (Modell zurück in den Pool, kein Rechnen).
  Stehende Begleiter aktualisieren nur ~20-mal pro Sekunde.
- **Automatische Qualität:** Misst alle 2 s die FPS. Unter 30 FPS (bei mindestens 3 sichtbaren Begleitern) sinkt der
  Faktor um 0.15 (mindestens 0.35), über 50 FPS steigt er um 0.05. Der Faktor skaliert die Grenzen für gesamt und
  eigene (eigene nie unter `minOwnVisible = 3`).
- **Keine Physik:** Root verankert, alle Teile `CanCollide/CanTouch/CanQuery = false`, kein Humanoid, keine
  Netzwerk-Besitzer. **Kein Server-Verkehr pro Frame** (nur Attribut-Änderungen und das `State`-Event bei Änderung).
- Sichtbarkeits-Auswahl nur alle 0.25 s; ein einziger `RenderStepped`-Handler für alle Begleiter.

### Abschätzung (Teile)

Aus `partCountLow` aller 111 Modelle in `ModelData`: **min 107, Median 132, Mittel ~133, max 160 Teile** pro Begleiter
mit `detail = "low"` (jedes Teil hat zusätzlich ein Weld, dazu 20-30 Motor6D; rund 300 Instanzen pro Modell).

| Fall | Modelle | Teile (× ~133) |
|---|---|---|
| Handy, nur eigene (3 Slots gratis) | 3 | ~400 |
| Handy, Grenze eigene | 6 | ~800 |
| Handy, Grenze gesamt (ein paar Fremde dabei) | 10 | ~1'330 |
| Handy, schlechteste Qualität (Faktor 0.35: 3 eigene, 4 gesamt) | 4 | ~530 |
| Desktop, 20 eigene Slots | 20 | ~2'660 |
| Desktop, Grenze gesamt | 30 | ~4'000 |

Zum Vergleich: ohne Begleiter-Grenze ergäbe ein volles Lobby mit 20 Spielern à 3 Begleitern 60 Modelle = ~8'000
Teile. Auf dem Handy sind das 10 Begleiter (~1'330 Teile) statt 60 (~8'000): rund 6× weniger. Die Teile eines
Modells bewegen sich nur über ein `PivotTo` (ein Aufruf pro Begleiter) und ~20 `Transform`-Schreibzugriffe
(Animation), nicht pro Teil.

Reserve, falls es auf schwachen Handys trotzdem ruckelt (Werte in `Companions.visual.mobile`): `maxVisibleTotal`
und `maxOwnVisible` senken, `maxPerOtherPlayer` auf 1, `farDistance` auf ~90, `adaptive.lowFps` auf 40. Weitere
Hebel in `DinoBuilder` (nicht meine Datei): für ferne Begleiter `animated = false` oder die Variante "Diamond"
(Glas, durchsichtig) auf dem Handy als normales Material zeigen.

## 8. Gesetzte Werte (alle OFFEN, Standardwerte) und Unsicherheiten

Gesetzt in `src/shared/Config/Companions.luau`:

| Wert | Standard |
|---|---|
| `freeSlots`, Gamepass-Stufen | 3; 5, 10, 20 (unverändert) |
| `variantLuckMultiplier` | None 1, Gold 1.10, Diamond 1.20, Shadow 1.35, Neon 1.50, Galaxy 1.75, Rainbow 2.00 |
| `maxLuckBonus` | 10 |
| `requestsPerSecond` | 4 |
| Grösse | `sizeFactor` 0.35, `minScale` 0.2, `maxScale` 1.0, `maxLength` 9, `maxHeight` 8 |
| Formation | 3 Spalten, `followDistance` 5, `rowGap` 1.5, `sideGap` 1.5 |
| Bewegung | `followSharpness` 6, `headingSharpness` 5, `turnSharpness` 8, `groundSharpness` 14, `maxFollowSpeed` 48, `teleportDistance` 60, `walkSpeedOn/Off` 1.5/0.6 |
| Boden | `rayUp` 4, `rayDepth` 40, `rayMoveThreshold` 0.6, `rayRefreshSeconds` 1, `rayMinInterval` 0.1, `rayBudgetPerFrame` 8 |
| Schweben | Pterosaur 2.5, Avian 2.0, MarineReptile 0.8 |
| LOD | `nearDistance` 60, `farDistance` 140, `midInterval` 1/15, `idleInterval` 1/20, `visibilityInterval` 0.25 |
| Qualität | Abtastung 2 s, 30/50 FPS, Schritt 0.15, Erholung 0.05, Minimum 0.35 |

**Unsicherheiten / in Studio prüfen:**
1. Läuft `Motor6D.Transform` auf einem verankerten Root mit unverankerten, verschweissten Teilen ohne Animator-Track
   wie erwartet (Pose zeigt sich, keine Physik-Kosten)? Wenn nicht: `Part.Anchored` der Träger anpassen (DinoBuilder).
2. Vorzeichen der Beinschwünge (positive Drehung um X = Fuss nach vorn), Kniebeugung und Flügelschlag in
   `ProceduralAnim.luau` (Konstanten oben in der Datei). Die Ruhepose der Modelle ist eine Laufpose; Idle zeigt sie unverändert.
3. `model:PivotTo` pro Frame bei ~133 verschweissten Teilen: Kosten auf einem echten schwachen Handy messen
   (MicroProfiler). Falls zu teuer: `Root.CFrame` direkt setzen oder Mid-Intervall senken.
4. `InBattle`: `BattleService` muss das Spieler-Attribut `InBattle` setzen (boolean, auch für den Gegner im
   Freundeskampf). Bis dahin bleiben Begleiter im Kampf sichtbar. Falls Agent 16 einen anderen Namen wählt, genügt
   die Konstante `ATTR_BATTLE` im Controller.
5. `Luck.compute` kennt den Varianten-Faktor nicht (siehe Abschnitt 5): Absprache mit Agent 15.
6. Rojo/`StreamingEnabled`: Fremde Charaktere ausserhalb des Streaming-Radius fehlen, deren Begleiter sind dann
   ausgeblendet (gewollt).
7. Level-Ups ändern die Modellgrösse (`ScaleTo`); in Studio prüfen, dass die Gelenk-Offsets mitskalieren
   (sonst `DinoBuilder.Settings.useScaleTo = false`: der Controller baut dann neu, statt zu skalieren).
8. Fossilisierte Dinos bekommen das Zusatz-Wachstum (`modelScaleBonus`) bei Begleitern nicht (nicht im Attribut).
9. Ein Menü zum Ausrüsten gibt es noch nicht (Welle 3). Die UI nutzt `Equip`/`Unequip`/`SetAll`/`GetState`/`State`.
