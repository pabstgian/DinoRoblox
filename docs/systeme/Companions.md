# Pets, vorher "Begleiter" (CompanionService + CompanionController, Agent 21, Welle A 08.12.2026)

**Welle A (Designer-Entscheid 08.12.2026):** Die ausgerüsteten Dinos heissen im Spiel **"Pets"** (vorher
"Begleiter"). Sie geben **nur Münzen** pro Sekunde, **kein Glück mehr**. Münzen gibt es nur bei aktiver Spielzeit.
Ab Rebirth 10 gibt es einen Pet-Platz mehr. Die Gamepässe für Begleiter-Plätze heissen "Pet-Plätze" und bringen
Münzen statt Glück. Code-Namen bleiben (`Companion`, `companions`, `CompanionSlots5/10/20`). Neu: Abschnitt 5
(Münzen-Formel, aktive Spielzeit, Offline-Einkommen) und 5a (Rebirth-Platz).

**Welle E (Designer-Entscheid 08.12.2026, NEUBAU_ENTSCHEIDE.md):** Pets geben wieder **Münzen UND Glück**, je nach
**Pet-Profil** der Art (Abschnitt 5b). Das Glück wirkt als Faktor in `Luck.compute` (gedeckelt, nicht für die Zonen).
Neu: Remote **`EquipBest`** („Beste ausrüsten"). Beim Rebirth bleiben die Pets (Dinos bleiben, auf Level 1).
Der Satz „nur Münzen, kein Glück" oben gilt damit nicht mehr.

Dinos laufen dem Spieler in der Lobby nach. Sie kämpfen nicht mit. Der Server entscheidet, wer welche Pets hat und
wie viele Münzen sie bringen. Der Client baut die Modelle nur zur Anzeige.

**Stand:** Code geschrieben und von Hand gegengelesen, aber noch nicht in Roblox Studio gelaufen (kein
Luau-Compiler vorhanden). Liste der Dinge, die in Studio zu prüfen sind: Abschnitt 8.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/server/Services/CompanionService/init.luau` | Server: ausrüsten/ablegen, Plätze, Münzen-Einkommen, Replikation |
| `src/client/Controllers/CompanionController/init.luau` | Client: Modelle bauen, Formation, Bewegung, LOD, Pool, Münzen-Schilder |
| `src/client/Controllers/CompanionController/CoinFx.luau` | Client (Welle A): Schild "+X Münzen/s", schwebende "+N" |
| `src/client/Controllers/CompanionController/ProceduralAnim.luau` | Platzhalter-Animation (Walk/Idle) über die Motor6D-Gelenke, austauschbar |
| `src/shared/Config/Companions.luau` | Plätze, Rebirth-Bonusplätze, Münzen-Formel (`getPetIncome`), alle Darstellungs- und Leistungswerte |
| `src/shared/Config/Economy.luau` | `Economy.coins.petIncome`: Münzen-Werte der Pets (Welle A) |

Gelesen (nicht geändert): `Config/Leveling.luau`, `Config/Variants.luau`, `Shared/Data` (`getRarity`, `getKind`),
`Shared/Modules/DinoBuilder.luau`, `Shared/ModelData`, `Server/Data` (Spielstand, `Data.addCoins`),
`PlaytimeService` (AFK).

## 2. Spielstand und Slots

Gespeichert wird im Profil: `profile.companions` (Liste der uids) und `profile.companionSlots`. Der Dienst schreibt
nur über `Data.setCompanions` und `Data.setCompanionSlots`. Das Data-Modul prüft in einem Schritt: eigene uid, nicht im
Handel (`tradeId`), keine Doppelten, höchstens `companionSlots`. Ein Dino darf gleichzeitig im Kampf-Team und
Begleiter sein (Begleiter kämpfen nicht).

**Plätze:** 3 gratis (`Companions.freeSlots`), mit Gamepass `CompanionSlots5/10/20` ("Pet-Plätze") die GESAMTE Zahl
5/10/20 (höchste Stufe zählt), dazu der Rebirth-Bonus (Abschnitt 5a), höchstens `Companions.maxSlots` = 20. Der
Dienst fragt `MonetizationService.ownsPassConfirmed` (sonst `ownsPass`) in `pcall` (fehlt der Dienst oder die
Funktion: Standard 3). Geprüft wird beim Laden des Profils, bei `MonetizationService.PassChanged`, bei einer neuen
Rebirth-Zahl und beim Ausrüsten, wenn alle Plätze belegt sind. `MonetizationService.refreshEffects` rechnet mit
derselben Funktion `Companions.getMaxSlots(owned, rebirths)`.

**Slots werden nur erhöht, nie automatisch gesenkt.** So kann ein Fehler bei der Gamepass-Abfrage keinen Spieler
seine Begleiter kosten. Folge: Ein zurückerstatteter Gamepass senkt die Slots nicht (nur manuell über
`Data.setCompanionSlots`). Der Client kann die Slot-Zahl nie beeinflussen.

## 3. Remotes (System "Companion", `ReplicatedStorage.Remotes.Companion.<Name>`)

Der Server prüft jeden Parameter (Typ, Länge, Besitz). Tempolimit: `Config.Companions.requestsPerSecond` (4/s, Burst 8).

| Name | Typ | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `Equip` | RemoteFunction | Client -> Server | `uid: string` | `(ok: boolean, code: string?, text: string?)`. Bereits ausgerüstet = `true`. |
| `Unequip` | RemoteFunction | Client -> Server | `uid: string` | `(ok, code, text)`. Nicht ausgerüstet = `true`. |
| `GetState` | RemoteFunction | Client -> Server | – | `State` (siehe unten) oder `nil` |
| `State` | RemoteEvent | Server -> Besitzer | `State` | wird bei jeder Änderung (und beim Laden) an den Besitzer geschickt |
| `Income` | RemoteEvent | Server -> Besitzer | `Income` | Welle A: nach jeder Münz-Gutschrift der Pets (nur Anzeige) |
| `EquipBest` | RemoteFunction | Client -> Server | `mode: nil \| "balanced" \| "coins" \| "luck"` | Welle E: Server wählt die besten eigenen Dinos für alle Plätze. `(ok, code, text)`: Erfolg `code = "done"` (Text `equipBestDone`) oder `"same"` (`equipBestSame`, nichts geändert); Fehler `nothing`, `invalidArgument`, `notLoaded`, `rateLimited`, `error` … |

`State = { slots, maxSlots (20), uids: {string}, luckBonus (immer 0, Welle A), coinsPerSecond, petIncome: {number},
earning: boolean, tickSeconds, rebirthBonusSlots, nextBonusRebirths? }`. Welle E dazu: `luckPercent` (Pet-Glück
aller Pets in Prozent, gedeckelt), `luckText` („+12 %"), `luckMaxPercent` (100), `petLuck: {number}` (Prozent je
Pet, gleiche Reihenfolge wie `uids`), `petProfiles: [{ id, name, coins, luck }]` (alle Profile für die Legende),
`equipBestLabel`.
- `coinsPerSecond`: Münzen/s aller Pets (gedeckelt mit `petIncome.maxPerSecond`), auch während AFK.
- `petIncome[i]`: Münzen/s des Pets `uids[i]`.
- `earning = false`: der Spieler ist AFK, der Server schreibt gerade nichts gut (Anzeige "Pausiert").
- `rebirthBonusSlots`: Plätze aus Rebirths (0 oder 1); `nextBonusRebirths`: Rebirth-Zahl des nächsten Bonusplatzes
  (nil = keiner mehr).

`Income = { amount, seconds, perSecond, perPet: {number}, coins }` (`coins` = neuer Münzstand). Offline-Gutschrift
(Designer-Entscheid 08.12.2026, ein paar Sekunden nach dem Laden): `{ amount, seconds, offline = true, coins, perSecond,
message? }`; `message` = "Willkommen zurück! Deine Pets haben X Münzen verdient (Zeit)." (nur ab 60 s Abwesenheit),
der MenuController zeigt sie als Meldung mit Belohnungs-Ton.

Fehlercodes (`code`, dazu deutscher `text`, jetzt mit "Pet"): `invalidArgument`, `notLoaded`, `notOwned`, `inTrade`,
`noFreeSlot` (oder `tooMany` von Data), `duplicate`, `rateLimited`, `error`.

Server-Funktionen: `CompanionService.getCoinsPerSecond(player)`, `CompanionService.isEarning(player)`,
`getSlots`, `getEquipped`. `CompanionService.getLuckBonus(player)` ist veraltet und gibt immer 0. Welle E:
`CompanionService.getPetLuckPercent(player)` (Prozent, gedeckelt; DrawService gibt es als `petLuckPercent` an
`Luck.compute`) und `CompanionService.getRebirthPreview(player)` (`{ coinsNow, coinsAfter, luckNow, luckAfter,
luckNowText, luckAfterText }`, „after" = dieselben Pets auf Level 1).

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

Welle A: Attribut **`PetCoinsPerSecond`** (Zahl) am Player = Münzen/s aller Pets, **0 solange AFK**. Für HUD/UI;
der CompanionController zeigt damit "Pausiert" an (Rate 0 bei vorhandenen Pets).
Jeder Client hört mit `GetAttributeChangedSignal("Companions")` und baut die Modelle lokal. Neue Spieler bekommen das
Attribut beim Beitritt automatisch. Das Attribut wird nur geschrieben, wenn sich der Text ändert (auch Level-Ups
ändern ihn, weil die Grösse vom Level abhängt).

**Kampf:** Der Client hört auf das Spieler-Attribut **`InBattle`** (boolean). `BattleService` (Agent 16) setzt es
auf `true`, solange der Spieler in einem Kampf ist, und danach auf `false`/`nil`. Bei `true` sind die Begleiter
dieses Spielers bei allen ausgeblendet. (Beim Schreiben dieses Dokuments setzt BattleService das Attribut noch nicht
nachweislich: Absprache mit Agent 16 nötig, siehe Abschnitt 8.)

## 5. Münzen-Formel (Welle A 08.12.2026, ersetzt das Begleiter-Glück)

**Kein Glück mehr:** `Luck.compute` ignoriert `companionLuck`/`companionRarityIds` und setzt `companions` und
`companionsRaw` immer auf 0 (Felder bleiben für alte Leser). `Luck.companionLuck` ist überall 0,
`Luck.maxCompanionLuck` = 0, `Companions.maxLuckBonus` = 0, `CompanionService.getLuckBonus` gibt 0. Das Welten-Glück
(`permanent`) zählt nur noch Basis, Siege und Züge.

```
Münzen/s je Pet = baseByRarity[Seltenheit] × min(1 + perLevel × (Level − 1), maxLevelFactor)
                  × variantMultiplier[Variante] × (Hybrid ? hybridMultiplier : 1)
Münzen/s gesamt = min(Summe über die ausgerüsteten Pets, maxPerSecond)
```

Werte in `Economy.coins.petIncome`, Formel `Companions.getPetIncome(rarity, variant, level, isHybrid)` (Server und
Client-Anzeige rechnen gleich). Gezählt werden höchstens `companionSlots` Pets. Seltenheit aus
`Shared.Data.getRarity` (unbekannt = 0, Warnung einmal), Hybrid aus `dino.isHybrid`.

| Seltenheit | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|---|
| Münzen/s (Level 1) | 0,5 | 1 | 2,5 | 6 | 25 | 250 | 2'500 |
| verdient eigenen Verkaufspreis in | 10 s | 20 s | 32 s | 50 s | 100 s | 200 s | 400 s |

Level +2 % je Level (Level 10 ×1,18, 50 ×1,98, 100 ×2,98; Schutz `maxLevelFactor` 25). Variante: Gold ×1,5,
Diamond ×2, Shadow ×3, Neon ×5, Galaxy ×8, Rainbow ×12. Hybrid ×2. Beispiele: Episch Level 20 = 8,3/s; Legendär
Gold Level 30 = 59/s; Mythisch-Hybrid Level 50 = 990/s. Drei frühe Pets (Selten, Ungewöhnlich, Gewöhnlich, Level 5)
= 4,3/s = ca. 260 Münzen/Min.; zum Vergleich ein Sieg 2'000 Münzen (`Economy.coins.battleReward`, A1).

**Gutschrift (Server, gegen Manipulation):**
- Eine Schleife (1 s) für alle Spieler; je Spieler alle `tickSeconds` (5) eine Gutschrift über
  `Data.addCoins(player, n, "pets")`. Zeit = `os.clock()` des Servers seit der letzten Gutschrift, höchstens
  `maxElapsedSeconds` (15) auf einmal. Bruchteile wandern als `carry` (< 1) in die nächste Gutschrift.
- Die Rate kommt nur aus dem Profil (Seltenheit, Level, Variante, Hybrid). Der Client schickt nichts.
- **Nur aktive Spielzeit:** Ist der Spieler AFK (`PlaytimeService`: keine Eingabe/Bewegung seit
  `PlaytimeRewards.afkSeconds` = 5 Min.), gibt es nichts; die Zeit wird verworfen, nicht nachgeholt. Abfrage über
  `PlaytimeService.isAfk(player)`, falls vorhanden, sonst `PlaytimeService.getState(player).afk`. Kampf, Ziehen und
  Laufen zählen als aktiv (Pets sind im Kampf nur ausgeblendet).
- Rebirth: Münzen gehen auf 0 (A1, `Data.rebirth`). Welle E: die Pets bleiben ausgerüstet, fallen aber auf
  Level 1 (kleinere Rate). Vorher: alle Dinos und damit alle Pets weg, Rate 0.

**Offline-Einkommen (Designer-Entscheid 08.12.2026, ersetzt "offline nichts" aus Welle A):** Pets verdienen auch
offline, aber höchstens für 1 Stunde. Keine Aktivitätspflicht; das Online-Einkommen (nur aktive Zeit, S15) bleibt.

    Münzen = min(gespeicherte Rate, aktuelle Rate) × min(Sekunden weg, offlineMaxSeconds = 3600) × offlineFactor (1)
    (offlineCap = 0: kein Münzen-Deckel; > 0 würde zusätzlich deckeln)

- Stempel (Server-Uhr `os.time()`): `profile.extra.Pets = { lastSeen, rate }` über `Data.setPetOfflineStamp`. Gestempelt
  wird beim Verlassen (`ProfileReleasing`) und alle `offlineStampSeconds` (60 s) während des Spiels, damit ein
  Server-Absturz höchstens 60 s doppelt zählt. Rate = Münzen/s der beim Stempeln ausgerüsteten Pets mit allen
  Faktoren (Level, Variante, Hybrid, Trait "Pet-Fleiss"), gedeckelt mit `maxPerSecond`.
- Beim Laden (`ProfileLoaded`, einmal pro Sitzung): `Data.takePetOfflineStamp` liest und löscht den Stempel in EINEM
  Schritt. Darum kein Doppel-Gutschreiben bei Rejoin oder Server-Wechsel (Sitzungssperre des Profils: der neue
  Server lädt erst nach dem Speichern des alten). Erst danach wird wieder gestempelt.
- Uhr: `os.time() - lastSeen <= 0` (Stempel aus der Zukunft, andere Server-Uhr) gibt nichts. Ungültige Stempel werden
  gelöscht. Der Client schickt nichts.
- Rebirth: Die Gutschrift geht beim Laden in den laufenden Durchgang (Münzen sind Durchgangs-Währung); ein späterer
  Rebirth setzt sie mit allen Münzen auf 0. Nichts wird über einen Rebirth gerettet: Nach dem Rebirth stempelt der
  Server spätestens beim Verlassen (und alle 60 s) die neue Rate (ohne Pets 0), und beim Laden zählt die KLEINERE
  von gespeicherter und aktueller Rate.
- Meldung: `offlineText` nach `offlineNoticeDelaySeconds` (6 s), nur ab `offlineNoticeMinSeconds` (60 s); kürzere
  Abwesenheit (Server-Wechsel) nur als schwebende Zahl.
- Zahlen (Simulation, `docs/balancing.md` 21.6): Kurz-Spieler (30 Min./Tag) bekommen am Tag 30 ca. 59 % ihrer
  Münzen offline, Normal 26 %, Hardcore 11 %.

## 5b. Pet-Profile und Pet-Glück (Welle E 08.12.2026)

Jede Art hat ein **Profil** (`Companions.petProfiles`), das Münzen und Glück verteilt. Summe immer 2: kein Profil ist
insgesamt besser.

| Profil-ID | Name | Münzen × | Glück × | Zuordnung (Rolle aus `Shared/Data/DinoStats`) |
|---|---|---|---|---|
| `Hoard` | Schatzsucher | 1,5 | 0,5 | Tank |
| `Hunter` | Jäger | 1,2 | 0,8 | Damage |
| `Balanced` | Allrounder | 1 | 1 | Balanced |
| `Charm` | Glücksbringer | 0,6 | 1,4 | Speed |

Reihenfolge der Zuordnung: `petProfileOverrides[dinoId]`, sonst Rolle (`petProfileByRole`), sonst (Hybride, Arten
ohne Rolle) stabil per Hash der ID aus `petProfileHashList`.

    Münzen/s je Pet = getPetIncome(...) × Profil.coins                       (Formel Abschnitt 5)
    Glück % je Pet  = petLuck.baseByRarity × min(1 + perLevel × (Level − 1), maxLevelFactor)
                      × variantMultiplier × (Hybrid ? hybridMultiplier : 1) × Profil.luck
    Pet-Glück       = min(Summe aller ausgerüsteten Pets, petLuck.maxPercent = 100)
    Faktor in Luck.compute = 1 + Pet-Glück / 100, höchstens Luck.stacking.caps.pets = ×2

Basis (`Companions.petLuck.baseByRarity`, Prozent): Gewöhnlich 0,5, Ungewöhnlich 1, Selten 2, Episch 4, Legendär 8,
Mythisch 15, Secret 30. Level +1 % je Level (höchstens ×3), Varianten Gold ×1,2 … Rainbow ×3, Hybrid ×1,5. Das
Pet-Glück zählt **nicht** für die Zonen (`Luck.petLuckCountsForWorlds = false`), nur beim Ziehen. Alle Werte OFFEN
(`docs/balancing.md` 22).

**Beste ausrüsten** (`EquipBest`): Server prüft die Plätze (`refreshSlots`), nimmt nur eigene Dinos ohne
`tradeId` (der Client schickt keine UIDs, fremde UIDs sind darum unmöglich), bewertet jedes mit
`bestWeights.coins × Münzen-Anteil + bestWeights.luck × Glück-Anteil` (Anteil am eigenen Bestand; Glück über dem
Deckel zählt nicht) und füllt die Plätze gierig. Gleichstand: schon ausgerüstete zuerst, dann UID. Modus `"coins"`
bzw. `"luck"` nimmt nur einen Wert. Nichts anders: Code `"same"`.

**Offline-Einkommen** bleibt wie in Abschnitt 5 (gespeicherte Rate = Münzen/s MIT Profil-Faktor). Pet-Glück wirkt
offline nicht (es gibt offline nichts zu ziehen).

**UI-Spezifikation (Welle E, für den Client-Neubau).**

- Pet-Fenster, Kopf: „{coinsPerSecond} Münzen/s" (`Companions.texts.coinsLine`) und „Pet-Glück: +12 %"
  (`luckLine` mit `State.luckText`); bei `luckPercent >= luckMaxPercent` dahinter „(Höchstwert)" (`luckCapped`).
- Je Pet-Karte: Münzen/s (`State.petIncome[i]`), Glück (`State.petLuck[i]`, als „+x %" mit
  `Companions.formatLuckPercent`) und Profil-Name. Legende aus `State.petProfiles`: „Schatzsucher: Münzen ×1,5,
  Glück ×0,5" (`profileLine`).
- Knopf „Beste ausrüsten" (`State.equipBestLabel`), optional Untermenü „Meiste Münzen" (`equipBestCoins`, mode
  `"coins"`) und „Meistes Glück" (`equipBestLuck`, mode `"luck"`). Aufruf
  `Companion.EquipBest:InvokeServer(mode)`; Antwort `(ok, code, text)` → `text` als Toast. Danach kommt `State` von
  selbst.
- Glück-Anzeige im HUD: `Draw.LuckUpdate` hat neu `pets` (Faktor), `petsText` („×1,12") und `petLuckPercent`.

## 5a. Rebirth-Platz (Welle A)

`Companions.rebirthBonusSlots = { { rebirths = 10, slots = 1 } }`: ab dem 10. Rebirth 1 Pet-Platz mehr. Der Bonus
kommt ZU den gratis Plätzen bzw. zur Pass-Stufe dazu (3 -> 4, Pass 5 -> 6, 10 -> 11), höchstens 20 (Pass 20 bleibt
20, weil `DataConfig.MaxCompanionSlots` = 20). Rebirths gehen nie verloren, also sinkt der Platz nie.
`CompanionService` prüft bei `ProfileChanged "rebirth"` nur, wenn sich die Rebirth-Zahl geändert hat (das Ereignis
feuert auch bei jedem Zug), und hebt dann `companionSlots` an. Beim Laden gilt dasselbe (bestehende Profile mit
10+ Rebirths bekommen den Platz sofort).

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
- **Münzen (Welle A, `CoinFx.luau`, Werte `Companions.visual.income`):** Über jedem EIGENEN sichtbaren Pet steht
  "+X Münzen/s" (BillboardGui `PetCoinRate`, gelb, über dem Grössenschild gestapelt, bis 60 Studs sichtbar). Der
  Wert kommt aus derselben Formel wie beim Server (`Companions.getPetIncome`). Ist das Attribut `PetCoinsPerSecond`
  0 bei vorhandenen Pets (AFK), steht dort grau "Pausiert". Bei jedem `Companion.Income` steigen über den eigenen
  sichtbaren Pets "+N" auf (Anteil nach ihrer Rate, höchstens `maxFloatsPerCredit` = 6, 1,4 s, verblassen); ohne
  sichtbares Pet und bei Offline-Gutschrift eine grössere Zahl über dem Spieler. Fremde Pets bekommen kein Schild
  (Leistung, Übersicht). Schilder werden beim Zurücklegen in den Pool entfernt.

## 7. Leistung

### Grenzen (alle in `Config.Companions.visual`)

| Wert | Desktop | Handy (Touch, keine Tastatur) |
|---|---|---|
| sichtbare Begleiter gesamt (`maxVisibleTotal`) | 30 | 10 |
| davon eigene (`maxOwnVisible`) | 20 | 6 |
| je fremder Spieler (`maxPerOtherPlayer`) | 4 | 2 |
| Modelle neu bauen pro Frame (`buildsPerFrame`) | 1 | 1 |
| Pool unsichtbarer Modelle (`poolSize`) | 16 | 10 |

Eigene Begleiter haben Vorrang, dann nach Abstand zur Kamera. Die Münzen hängen nicht an der Sichtbarkeit: auch
Pets, die wegen der Grenze nicht gezeigt werden, bringen Münzen (Server). Server-Verkehr der Münzen: ein
`Income`-Event alle 5 s an den Besitzer, dazu `Inventory.Coins` von A1 (über `Data.CoinsChanged`).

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
| `rebirthBonusSlots` (Welle A) | ab Rebirth 10 +1 Platz; `maxSlots` 20 |
| `variantLuckMultiplier`, `maxLuckBonus` | veraltet seit Welle A: alle 1 bzw. 0, ohne Wirkung (nur für `tools/sim`) |
| `requestsPerSecond` | 4 |
| `visual.income` (Welle A) | Schild an, `rateLabelOffset` 1.2, `rateLabelMaxDistance` 60, schwebende Zahlen an, `floatRise` 3.5, `floatSeconds` 1.4, `maxFloatsPerCredit` 6, `pausedText` "Pausiert" |
| `Economy.coins.petIncome` (Welle A) | Basis 0,5 / 1 / 2,5 / 6 / 25 / 250 / 2'500; `perLevel` 0,02, `maxLevelFactor` 25; Varianten 1 / 1,5 / 2 / 3 / 5 / 8 / 12; Hybrid ×2; `tickSeconds` 5, `maxElapsedSeconds` 15, `maxPerSecond` 10'000'000; Offline (08.12.2026): `offlineEnabled` true, `offlineMaxSeconds` 3600, `offlineFactor` 1, `offlineCap` 0 (kein Deckel), `offlineStampSeconds` 60, `offlineNoticeDelaySeconds` 6, `offlineNoticeMinSeconds` 60 |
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
5. ~~`Luck.compute` kennt den Varianten-Faktor nicht~~: erledigt, Pets geben seit Welle A kein Glück mehr.
6. Rojo/`StreamingEnabled`: Fremde Charaktere ausserhalb des Streaming-Radius fehlen, deren Begleiter sind dann
   ausgeblendet (gewollt).
7. Level-Ups ändern die Modellgrösse (`ScaleTo`); in Studio prüfen, dass die Gelenk-Offsets mitskalieren
   (sonst `DinoBuilder.Settings.useScaleTo = false`: der Controller baut dann neu, statt zu skalieren).
8. Fossilisierte Dinos bekommen das Zusatz-Wachstum (`modelScaleBonus`) bei Begleitern nicht (nicht im Attribut).
9. Das Team-Fenster (Reiter Begleiter) nutzt `Equip`/`Unequip`/`GetState`/`State`. `SetAll` (alle auf einmal) ist seit
   Fehler-Runde C entfernt (kein Aufrufer, `docs/ABGLEICH.md` V4).
10. Welle A, Münzen: (a) AFK nach 5 Min. -> Schild "Pausiert", keine Münzen; nach Bewegung wieder Münzen (mit
   `PlaytimeRewards.afkSeconds = 30` testen). (b) Alle 5 s steigt "+N" über den Pets auf, der Münzstand wächst um
   dieselbe Summe. (c) `BillboardGui.SizeOffset` (positives Y = nach oben?): das Münzen-Schild muss über dem
   Grössenschild stehen, nicht darauf. (d) Rebirth 10 (Admin: `RebirthService.rebirth`): 4. Platz erscheint ohne
   Neu-Beitritt. (e) Ein Pet leveln: Schild zeigt sofort die höhere Rate. (f) Gamepass "20 Pet-Plätze" + Rebirth 10:
   bleibt 20.
11. Welle A: Das Team-Fenster zeigt noch die Glück-Pille "Glück-Bonus deiner Begleiter" (`luckBonus`, jetzt 0) und die
   Zieh-UI eine Zeile "Begleiter +0" (UI-Agent: auf `coinsPerSecond` bzw. weglassen umstellen).
