# Bestenlisten (LeaderboardService)

Agent 23, erweitert in Welle B (08.12.2026, Agent B2). Code: `src/server/Services/LeaderboardService/` (`init.luau`,
`Scores.luau`, `Names.luau`, `Weekly.luau`), Konfiguration: `src/shared/Config/Leaderboards.luau` (nicht in
`Config/init.luau` eingetragen, laden mit `require(ReplicatedStorage.Shared.Config.Leaderboards)`).

## Die neun Listen (Welle B 08.12.2026)

Jede Liste gibt es zweimal: als **Allzeit-Liste** (Anzeige: Lobby-Tafeln, Menü) und als **Wochen-Liste** (eigener
OrderedDataStore pro Woche, Belohnung "Wochen-Champion", Abschnitt "Wochen-Listen").

| ID | Anzeige | Allzeit-Wert | Quelle im Profil | OrderedDataStore | Wochenwert |
|---|---|---|---|---|---|
| `Wins` | Meiste Siege | belohnte Siege (Fehler-Runde C) | `stats.rewardedWins` (Ersatz: `battle.wins`) | `DinoLB_Wins_v1` | Zuwachs (`delta`) |
| `RarestDino` | Seltenster Dino | Punktzahl des seltensten je besessenen Dinos (ohne getauschte, C2) | `stats.bestRarityScore` (neu) | `DinoLB_RarestDino_v1` | bester Dino im Besitz in der Woche, ohne getauschte (`peak`) |
| `Coins` | Meiste Münzen | alle je verdienten Münzen | `stats.coinsEarned` (neu) | `DinoLB_Coins_v1` | Zuwachs (`delta`) |
| `WinRate` | Beste Siegquote | Promille Siege/Kämpfe, ab 50 Kämpfen | `stats.rewardedWins`, `battle.losses` (C2) | `DinoLB_WinRate_v1` | Quote der Woche, ab 50 Kämpfen in der Woche (`rate`) |
| `Battles` | Meiste Kämpfe | Kämpfe mit Belohnung (C2) | `stats.rewardedBattles` | `DinoLB_Battles_v1` | Zuwachs (`delta`) |
| `Packs` | Meiste Packs | geöffnete Packs | `stats.packsOpened` (B1, DrawService) | `DinoLB_Packs_v1` | Zuwachs (`delta`) |
| `Collection` | Seltenste Sammlung | Sammlungswert (Formel unten) | berechnet aus `dinos`, auch als `stats.rarityScore` | `DinoLB_Collection_v1` | aktueller Wert (`current`) |
| `Level` | Höchstes Dino-Level | höchstes je erreichtes Level | `stats.highestLevel` | `DinoLB_Level_v1` | höchstes Level im Besitz in der Woche, ohne getauschte (`peak`) |
| `Rebirths` | Meiste Rebirths | Anzahl Rebirths (07.12.2026) | `rebirth.count` (Ersatz: `stats.rebirths`) | `DinoLB_Rebirths_v1` | Zuwachs (`delta`) |

**Bisherige Listen geprüft (Designer-Auftrag):** alle vier bleiben. `Wins` (Siege) und `Battles` (Fleiss) messen
Verschiedenes; `Collection` (Breite des Besitzes) und `RarestDino` (ein Spitzen-Dino) auch; `Level` und `Rebirths` sind
Fortschritt. Damit sind es 9 Listen (Obergrenze laut Designer).

Nach einem Rebirth sind alle Dinos weg: `Collection` fällt dann auf 0 (gewollt, Lexikon bleibt). `RarestDino`, `Level`,
`Coins` und die Zähler bleiben (Statistiken überleben den Rebirth).

Schlüssel im Store = `tostring(UserId)`. Der Store-Name darf nach dem Start nicht geändert werden. Wer die Listen zurücksetzen will, erhöht bewusst das Suffix (`_v2`); der Dienst schreibt dann alle Werte von selbst neu (siehe "Was schon geschrieben ist").

**Meiste Siege (Fehler-Runde C):** Es zählen nur Siege, die eine Belohnung bekommen. `BattleService.grantRewards`
erhöht nach `Data.recordBattleResult` den Zähler `profile.stats[Leaderboards.wins.statKey]` (`rewardedWins`, über
`Data.incrementStat`), wenn der Sieg nicht `rewards.noReward` ist. Nicht gezählt: Tagesgrenzen (pro Gegner, Bot, Raid),
Aufgeben/Verlassen ohne Mindestdauer oder Schaden, Gegner hat nicht getippt (AFK), Freundeskämpfe (zählen gar nicht
in die Bilanz). `battle.wins` zählt weiter jeden Sieg (eigene Bilanz, Tutorial, Abzeichen).
Alter Spielstand ohne Zähler: Die Liste zeigt bis zum nächsten Sieg `battle.wins` (`Scores.winsValue`). Beim nächsten
Sieg setzt BattleService den Zähler einmal auf die bisherigen Siege (`battle.wins - 1`, ohne den gerade gezählten)
und zählt ab da nur belohnte. Alte unbelohnte Siege bleiben also drin (kein Rückrechnen möglich).

Gleichstand: Ein OrderedDataStore kann Gleichstände nicht auflösen; bei gleichem Wert ist die Reihenfolge Zufall. Das trifft vor allem Level 999 (Max-Level), die Siegquote 1000 ‰ und "Seltenster Dino". Für die **Wochen-Belohnung** ist das gelöst: Wer den gleichen Wert hat wie Platz 3, gewinnt auch (Abschnitt "Wochen-Listen").

## Formel "Seltenster Dino" (Entscheidung, Welle B 08.12.2026)

```
Punktzahl = Seltenheit.order × 100 + Variante.order × 10 + (Hybrid ? 5 : 0)
```

| Seltenheit | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|---|
| `order` × 100 | 100 | 200 | 300 | 400 | 500 | 600 | 700 |

| Variante | None | Gold | Diamond | Shadow | Neon | Galaxy | Rainbow |
|---|---|---|---|---|---|---|---|
| `order` × 10 | 0 | 10 | 20 | 30 | 40 | 50 | 60 |

Beispiele: Legendär normal 500, Legendär-Hybrid 505, Legendär Gold 510, Mythisch normal 600, Secret Rainbow 760.

- **Seltenheit zuerst:** Ein Mythisch-None (1 zu 3 Mio.) schlägt jeden Legendär-Rainbow. So versteht jeder die Liste
  ("wer hat den seltensten Dino?"), und die Varianten entscheiden innerhalb einer Seltenheit.
- **Hybrid-Bonus 5:** kleiner als ein Varianten-Schritt (Hybride haben nie eine Variante). Ein Hybrid schlägt den
  normalen Dino gleicher Seltenheit, aber keinen Gold-Dino.
- **Zurückrechenbar:** `Leaderboards.describeRarest(760)` = "Secret · Rainbow". Der Payload schickt das als `display`
  mit, die Anzeige kann statt der Zahl den Text zeigen.
- **Höchstwert, der je besessen wurde (bleibt nach dem Rebirth).** Begründung: Der Rebirth löscht alle Dinos, und das
  Spiel will viele Rebirths (Durchgänge von 15 bis 60 Min.). Zählte nur der aktuelle Besitz, fiele jeder Spieler bei
  jedem Rebirth aus der Liste, und die Liste bestrafte genau das, was das Spiel belohnt. Den aktuellen Besitz misst
  schon `Collection`. Gespeichert als `stats.bestRarityScore` (`Data.setStatMax`, nur steigend).
- Bestehende Spielstände starten mit dem besten Dino, den sie beim ersten Beitritt nach Welle B besitzen (frühere Dinos
  sind nicht bekannt).

## Siegquote, Kämpfe, Münzen (Welle B 08.12.2026)

- **Siegquote** = `floor(1000 × Siege / Kämpfe)` in Promille, Kämpfe = `battle.wins + battle.losses` (Kämpfe mit
  Wertung; Freundeskämpfe zählen nicht). Unter **50 Kämpfen** (`winRate.minBattles`) ist der Wert 0: der Spieler steht
  nicht in der Liste. Wochen-Liste: nur Siege und Kämpfe dieser Woche, ebenfalls ab 50 (`minBattlesWeekly`). Die
  Mindestzahl verhindert "1 Kampf, 1 Sieg = 100 %". Anzeige als Prozent: `Leaderboards.formatPermille(875)`
  = "87,5 %" (`display` im Payload). Wertebereich 0 bis 1000.
  **Sicherheit C2 08.12.2026:** Siege = nur belohnte Siege (`stats.rewardedWins`), Kämpfe = belohnte Siege + ALLE
  Niederlagen (`battle.losses`). Vorher zählte jeder Sieg: ein Zweitkonto, das sofort aufgibt, brachte 1000 ‰.
  Aufgeben schützt die eigene Quote nicht (die Niederlage zählt). `docs/systeme/Sicherheit.md` S14.
- **Meiste Kämpfe** = belohnte Kämpfe, Sieg oder Niederlage (`stats.rewardedBattles`, zählt `BattleService`; Sicherheit
  C2 S14). Aufgeben/Untätigkeit ohne Belohnung und Kämpfe über den Tagesgrenzen zählen nicht. Alter Spielstand ohne
  Zähler: `battle.wins + battle.losses`, beim nächsten Kampf startet der Zähler dort.
- **Meiste Münzen** = alle je gutgeschriebenen Münzen (`stats.coinsEarned`), nicht der Kontostand. Begründung: Der
  Kontostand fällt bei jedem Rebirth auf 0 und sinkt bei jedem Pack-Kauf. Als Liste würde er Spieler belohnen, die
  nicht kaufen und nicht rebirthen. `ProfileOps.addCoins` (Kämpfe, Pets, Spielzeit) und `ProfileOps.exchange`
  (`earnCoins`, Verkauf) zählen mit. Ausgeben (`spendCoins`) und der Rebirth senken den Zähler nie. Bestehende
  Spielstände starten bei 0.

## Formel "Seltenste Sammlung" (Entscheidung)

```
Kartenwert  = Config.Rarities.rarityScore(Seltenheit des Dinos) × variantFactor(Variante)
Sammlungswert = Summe der Kartenwerte aller VERSCHIEDENEN Karten im Inventar
```

- Eine Karte ist die Kombination **Dino-ID + Variante**. Jede Kombination zählt **einmal**, egal wie viele Kopien (Level und Fossil zählen nicht).
- Es zählt der **aktuelle Besitz** (Inventar), nicht das Lexikon. Verkaufte, fusionierte oder getauschte Karten zählen nicht mehr (der Wert kann also auch sinken).
- Seltenheit eines Hybriden = `HybridStats.rarity`. (Fantasy-Dinos gibt es seit Fehler-Runde C nicht mehr, `docs/ABGLEICH.md` V4.)

Werte (aus `Rarities.luau` und `Leaderboards.luau`, beide änderbar):

| Seltenheit | Common | Uncommon | Rare | Epic | Legendary | Mythic | Secret |
|---|---|---|---|---|---|---|---|
| `rarityScore` | 1 | 3 | 10 | 35 | 120 | 500 | 2500 |

| Variante | None | Gold | Diamond | Shadow | Neon | Galaxy | Rainbow |
|---|---|---|---|---|---|---|---|
| `variantFactor` | 1 | 1,5 | 2 | 3 | 4 | 6 | 10 |

Beispiele: Ein normaler Legendär-Dino zählt 120. In Gold sind es 120 × 1,5 = 180. Ein Secret-Dino als Rainbow zählt 2500 × 10 = 25'000.

Warum fair (nicht durch Masse an Gewöhnlichen schlagbar):

1. **Duplikate zählen nicht.** 500 Kopien desselben Gewöhnlichen sind 1 Punkt.
2. **Die Summe ist nach oben begrenzt** (124 Dinos × 7 Varianten + 50 Hybride × 1 = 918 Kombinationen, seit 14.12.2026 mit 100 Hybriden 968; Hybride haben nie eine Variante). Rechnerisch (Skript im Scratchpad, aus den Config-Dateien) ist der Maximalwert 572'962,5 Punkte (noch mit 7 Varianten je Hybrid gerechnet, also etwas zu hoch; die Anteile unten ändern sich dadurch kaum). Alle Gewöhnlich- und Ungewöhnlich-Dinos (die 100 normalen Dinos, alle 7 Varianten) zusammen machen **0,51 %** davon aus; Rare 1,3 %, Epic 7,7 %, Legendary 35,1 %, Mythic 19,2 %, Secret 36,0 %. Die Liste wird also von Legendär, Mythisch und Secret (und Rainbow/Galaxy-Varianten) entschieden.
3. **Eine seltene Variante schlägt Masse**: ein Rainbow-Common (10) ist so viel wert wie ein normaler Rare.
4. Hybride zählen mit ihrer Seltenheit (viele sind Legendär). Das belohnt das Labor, ist aber gewollt: Hybride sind Sammlungsziel. Wer das nicht will, setzt `collection.topN` (nur die N wertvollsten verschiedenen Karten, Standard 0 = alle).

Rundung: Summe auf eine ganze Zahl gerundet (OrderedDataStore speichert nur ganze Zahlen). Nicht-endliche oder negative Werte werden zu 0, Obergrenze `maxValue` = 1e15.

## Wie Werte entstehen und geschrieben werden

1. **Neu berechnen** (billig, aus dem Profil) bei `Data.ProfileChanged` mit `dinos`, `trade`, `battle`, `rebirth`, `coins` oder `stats` (Welle B: Münzen und Packs), bei `BattleService.BattleEnded` (alle Spieler, die im Ergebnis stecken; falls der Dienst oder das Signal fehlt, nur Log) und beim Laden/Verlassen. Gerechnet wird höchstens alle 5 s pro Spieler (Takt). `Scores.snapshot` liefert Allzeit-Werte und Rohwerte für die Woche.
2. `stats.rarityScore` wird per `Data.setStat` aktualisiert (Vorgabe aus `docs/speichern.md`), `stats.bestRarityScore` per `Data.setStatMax`.
3. **Slots:** Jede Liste hat zwei Schreib-Slots, Allzeit (`Wins`) und Woche (`W:Wins`). Wochen-Slots haben Vorrang (sie entscheiden die Belohnung).
4. **Nur bei Änderung schreiben:** Der Dienst merkt sich im Profil, was schon in der Liste steht: `extra.Leaderboard[<storeName>]` (Allzeit) und `extra.LeaderboardWeek.written[<ID>]` (Woche, gilt nur für diese Woche). Beim Beitritt gibt es daher **keinen** Schreibvorgang, wenn sich nichts geändert hat. Wer noch 0 hat, wird gar nicht geschrieben (steht nicht in der Liste).
5. **Gesammelt ins Profil (Welle B):** Diese Merker und der Wochen-Eintrag gehen höchstens alle 30 s in **einem** `Data.update` ins Profil (vorher ein `Data.update` pro Schreibvorgang; jedes löst `ProfileChanged("update")` aus, auf das z. B. der Begleiter-Dienst reagiert). Ein neuer Wochen-Eintrag wird sofort gesichert.
6. **Gedrosselt:** pro Spieler und Slot höchstens ein Schreibvorgang alle **300 s** (vorher 180 s), höchstens **10** pro 5-s-Takt (vorher 6), und nur wenn das Budget (`GetRequestBudgetForRequestType(SetIncrementSortedAsync)`) über der Reserve (8) liegt.
7. **Beim Verlassen** (`Data.ProfileReleasing`): Endwerte aus dem Profil, Merker ins Profil, sofort schreiben ohne Mindestabstand, 3 Versuche (Pause 2 s, 4 s), wartet bis 10 s auf Budget. Reserve dafür nur 2.
8. **Beim Herunterfahren** (`BindToClose`): offene Werte schreiben, höchstens 12 s warten (Data braucht bis 25 s parallel; Roblox erlaubt 30 s).
9. Schreibfehler: Wert bleibt vorgemerkt, nächster Versuch nach 60 s. Warnungen im Log höchstens einmal pro Minute.

Was schon geschrieben ist: Ein Spieler, der den Server verlässt, schreibt den Endwert, aber das Profil ist dann schon freigegeben (kein `extra`-Update mehr). Beim nächsten Beitritt wird dieser Wert deshalb **einmal** erneut geschrieben, wenn er sich vom zuletzt im Profil bestätigten Wert unterscheidet. Das ist gewollt (lieber ein Schreibvorgang zu viel als eine verlorene Aktualisierung).

## Wochen-Listen und Wochen-Champion (Welle B 08.12.2026)

**Entscheid: Ja, eigene Wochen-Listen** (ein OrderedDataStore pro Liste und Woche), Allzeit-Listen bleiben für die
Anzeige. Begründung: Allzeit-Listen werden nach wenigen Wochen von Altspielern besetzt (Zähler wachsen nur). Eine
Belohnung daraus ginge jede Woche an dieselben Spieler. Wochen-Listen starten jeden Montag leer. Das Budget reicht
(Abschnitt "Budget-Rechnung"): die Zahl der Schreibvorgänge ist über `maxWritesPerTick` gedeckelt, nicht über die Zahl
der Listen.

**Woche:** Montag 00:00 UTC bis Montag 00:00 UTC. Wochennummer = `(os.time() - 4 × 86400) // 604800` (Montag,
05.01.1970 = Woche 0). Anzeige "Woche vom 07.12.2026" (`Leaderboards.weekLabel`). Store-Name
`DinoLBW1_<ID>_<Woche>`, z. B. `DinoLBW1_Wins_2970` (Woche vom 07.12.2026).

**Wochenwert** (`Scores.weeklyValues`, Eintrag `extra.LeaderboardWeek` im Profil):

| Art | Listen | Wert |
|---|---|---|
| `delta` | Wins, Coins, Battles, Packs, Rebirths | Allzeit-Wert minus Startwert (Startwert = Wert beim ersten Sehen in dieser Woche) |
| `peak` | RarestDino, Level | höchster Wert der Woche von "bester Dino im Besitz" bzw. "höchstes Level im Besitz" (ohne getauschte Dinos, C2) |
| `rate` | WinRate | Siege und Kämpfe seit Wochenstart, Quote ab 50 Kämpfen in der Woche |
| `current` | Collection | aktueller Sammlungswert (nur wer in dieser Woche gespielt hat, steht drin) |

`extra.LeaderboardWeek = { week, base = { <ID> = Startwert, rateWins, rateBattles }, peak = { RarestDino, Level },
written = { <ID> = in der Wochen-Liste bestätigter Wert } }`. Kommt ein Spieler zum ersten Mal in einer Woche, sind
alle Startwerte = aktuelle Werte (Wochenwert 0).

**Wochenwechsel (online):** Der Takt merkt den Wechsel. Für jeden Spieler kommen die letzten Wochenwerte der alten
Woche, die noch nicht bestätigt in deren Liste stehen, in eine eigene Warteschlange ("finals") und werden vor allem
anderen geschrieben (verworfen, sobald die alte Woche abgeschlossen wird). Danach beginnt die neue Woche bei 0.

**Abschluss über alle Server** (`Weekly.luau`, Job alle 60 s):
1. Frühestens 15 Min. nach Wochenende (`closeDelaySeconds`) plus Zufall 0–10 Min. pro Server (`closeJitterSeconds`).
   Bis dahin haben alle Server ihre "finals" geschrieben (450 Schreibvorgänge bei 50 Spielern brauchen ca. 4 Min.).
2. `GetAsync("W<Woche>")` im DataStore `DinoLB_WeeklyWinners_v1`. Eintrag da: übernehmen, fertig.
3. Sonst die Top 10 jeder Wochen-Liste lesen (9 × `GetSortedAsync`). Ein Fehler: in 2 Min. erneut.
4. `UpdateAsync("W<Woche>")`: Steht schon ein Eintrag da (anderer Server war schneller), wird nichts geändert
   (Rückgabe `nil` im Transform). Sonst `{ week, closedAt, closedBy = JobId, boards = { <ID> = { { userId, value,
   rank } } } }`. **Der Wochen-Schlüssel ist die Sperre:** der erste Server gewinnt, alle anderen übernehmen seinen
   Eintrag. Er ändert sich danach nie mehr.
5. Auch die vorletzte Woche (`closeLookbackWeeks` = 2) wird noch abgeschlossen, falls zum Wochenwechsel kein Server lief.

**Gewinner:** Plätze 1 bis 3 jeder Wochen-Liste. **Gleichstand:** Wer den gleichen Wert hat wie der letzte belohnte
Platz, gewinnt auch (Rang geteilt), höchstens 10 Gewinner pro Liste. Wert 0 gewinnt nie. Bei 9 Listen also
mindestens 27 Gewinne pro Woche (ein Spieler kann in mehreren Listen gewinnen).

**Lieferung** (`Weekly.deliver`, beim Beitritt, sofort nach einem neu bekannten Eintrag und im Job-Takt):
- Für jede Woche der letzten 8 (`deliveryWeeks`), in der der Spieler Gewinner ist und der Merker
  `extra.WeeklyChampion.got["<Woche>_<ID>"]` fehlt: in **einem** `Data.update` Eintrag ins Abhol-Fach
  (`PlaytimeService.addMailboxEntry`) und Merker setzen. Unteilbar, die Sitzungssperre des Daten-Dienstes verhindert
  doppelte Vergabe auf zwei Servern. Danach `Data.grantTrophy("WeeklyChampion_<ID>_<Woche>")` und Meldung
  ("Wochen-Champion! Platz 2 in "Meiste Siege" (Woche vom 07.12.2026) ...") über `PlaytimeService.notify`.
- Abhol-Fach voll: Gewinn bleibt reserviert (kein Merker), Meldung einmal pro Sitzung, nächster Versuch im Job-Takt
  und beim nächsten Beitritt.
- Wer 8 Wochen nicht kommt, verliert den Gewinn (Merker älter als 9 Wochen werden aufgeräumt).

**Belohnung (Entscheid):** zufällige **legendäre** Art aus **allen** Welten (nicht nur den offenen; ein Preis wird nie
herabgestuft), Variante **Gold**, Level 1. Begründung Gold: Der Gewinn soll sich vom normal gezogenen Legendären
unterscheiden ("Wochen-Champion"), Gold ist die häufigste Variante (1 zu 10) und hebt den Dino nicht in eine andere
Liga (ein Gold-Legendär ist im "Seltenster Dino" 510, weniger als jeder Mythische). Keine neue Seltenheit, kein neues
Modell. Im Abhol-Fach: `{ kind = "Dino", rarity = "Legendary", count = 1, variant = "Gold", champion = "<Woche>_<ID>" }`,
eigener Eintrag (nie zusammengelegt), kein Gratis-Dino für den Rebirth (kommt nach einem Rebirth nicht zurück).
Meldung beim Abholen: "Wochen-Champion: Tyrannosaurus (Legendär, Gold)". Dazu **eine Trophäe pro Gewinn**
(`WeeklyChampion_<ID>_<Woche>`; Grenze 500 Trophäen pro Profil, siehe Unsicherheiten).

## Budget-Rechnung (50 Spieler pro Server, Welle B 08.12.2026)

Roblox-Grenzen je Server und Minute (laut Roblox-Doku zum Zeitpunkt des Schreibens, bitte vor dem Start in der aktuellen Doku prüfen):

| Anfrageart | Grenze | bei 50 Spielern |
|---|---|---|
| `SetIncrementSortedAsync` (Listen schreiben) | 30 + 5 × Spieler | **280 / min** |
| `GetSortedAsync` (Top-Liste lesen) | 5 + 2 × Spieler | **105 / min** |
| `GetAsync` (Gewinner-Eintrag) | 60 + 10 × Spieler | 560 / min |
| `UpdateAsync` (Gewinner-Eintrag) | 60 + 10 × Spieler | 560 / min |

(Die Profile des Daten-Dienstes laufen über `UpdateAsync`/`GetAsync`. Die Bestenlisten brauchen davon nur einen
Bruchteil (Gewinner-Eintrag, unten), es gibt keinen Konflikt.)

- **Schreiben, Dauerlast:** 18 Slots pro Spieler (9 Allzeit + 9 Woche). Worst Case (jeder Wert ändert sich ständig):
  50 × 18 / 5 Min. = 180 / min Bedarf. Der Takt deckelt bei **10 pro 5 s = 120 / min (43 % des Budgets)**; die
  Werte werden dann im Schnitt alle ca. 7,5 statt 5 Min. geschrieben. Realistisch ändern sich ständig: Münzen
  (Pets, alle 5 s), Kämpfe/Siege/Quote (pro Kampf), Sammlung/Seltenster Dino/Packs (beim Ziehen). Level und Rebirths
  selten.
- **Beitritt:** 0 Schreibvorgänge bei unverändertem Stand; sonst höchstens 18. 50 Beitritte in einer Minute laufen
  durch den Takt (120 / min), der Rest folgt in den nächsten Minuten.
- **Verlassen:** höchstens 18 sofortige Schreibvorgänge (nur geänderte), mit Reserve 2.
- **Wochenwechsel:** höchstens 50 × 9 = 450 "finals" pro Server, mit Vorrang im Takt: ca. 4 Min. (Abschluss
  frühestens nach 15 Min.).
- **Herunterfahren:** höchstens 12 s. Offen können bis 900 Werte sein (50 × 18); geschrieben wird, was das Budget
  hergibt (angespart bis zur Minutengrenze, also bis ca. 280). Der Rest: Allzeit-Werte werden beim nächsten Beitritt
  nachgeschrieben, Wochenwerte nur, wenn der Spieler in derselben Woche wiederkommt. STUDIO-TEST bei vollem Server.
- **Lesen:** 9 Allzeit-Listen (Top 50) + 9 Wochen-Listen (Top 10) alle 300 s (+ bis 30 s Zufall) = 3,6 / min (3 %
  des Budgets). Clients lösen **keinen** DataStore-Zugriff aus.
- **Wochen-Abschluss:** pro Server und Woche 1 `GetAsync`; nur wer noch keinen Eintrag findet, liest 9 Listen und macht
  1 `UpdateAsync`. Beim Serverstart 8 `GetAsync` (letzte 8 Wochen, danach im Speicher).
- **Namen:** `Players:GetNameFromUserIdAsync` hat kein DataStore-Budget, ist aber ein Web-Aufruf. Höchstens 150 neue Namen pro Lese-Runde, 0,2 s Pause dazwischen, Ergebnisse (auch Fehler, 10 Minuten) zwischengespeichert. Bis ein Name da ist, steht "Unbekannt".
- **Profil:** `extra.LeaderboardWeek` ca. 0,5 KB, `extra.WeeklyChampion` höchstens ca. 2 KB.
- **Payload:** 9 × 50 + 9 × 10 + Vorwochen-Gewinner = ca. 570 Einträge, ca. 25 KB pro Spieler alle 5 Min.
  (vorher 4 × 100 = 400 Einträge). Darum `topCount` 50 statt 100.

## Fehlerverhalten

- **Studio ohne API-Zugriff** (`studioMode = "auto"`): Ein Probe-Lesezugriff schlägt fehl, der Dienst schaltet die Bestenlisten aus und schreibt **eine** Warnung ins Log. `GetBoards` liefert `enabled = false`, `reason = "..."` und leere Listen; die eigenen Werte (`me`) und `stats.rarityScore` werden weiter berechnet. `studioMode = "off"`: immer aus, `"on"`: immer versuchen. Die Wochen-Belohnung ist dann auch aus (`weekly.enabled = false` im Payload).
- **Live-Ausfall des DataStores:** Schreiben bleibt vorgemerkt und wird wiederholt, Lesen behält die letzte Liste (`stale = true` im Payload) und versucht es nach 45 s, 90 s, ... bis zum normalen Intervall wieder. Das Spiel selbst läuft weiter; der Daten-Dienst ist unabhängig.
- **Wochen-Abschluss scheitert** (Lesen oder `UpdateAsync`): nächster Versuch nach 2 Min., auf jedem Server. Nichts wird halb geschrieben (Gewinner nur, wenn alle 9 Listen gelesen sind).
- Ein Fehler beim Berechnen eines Spielers betrifft nur diesen Spieler (pcall, Log).
- Kein `BattleService` / kein `BattleEnded` (Agent 16 noch nicht fertig): Siege werden trotzdem über `Data.ProfileChanged("battle")` erkannt (`recordBattleResult`). Der Dienst hängt sich nur zusätzlich an das Signal, falls es existiert.

## Manipulation

- Der Client kann nur `GetBoards` aufrufen. Es gibt keinen Parameter und keinen Schreibweg vom Client. Aufrufe sind auf 0,5/s begrenzt (Burst 1; bei Überschreitung `nil`).
- Alle Werte stammen aus dem Profil auf dem Server. Dort entscheiden Kampf, Ziehen, Leveln (`Data.recordBattleResult`, `addDino`, `setDinoProgress`). Der Dienst schreibt ausserdem nie einen Wert, der nicht endlich, nicht ganzzahlig oder grösser als `maxValue` ist.
- Die Wochen-Belohnung entscheidet nur der gespeicherte Gewinner-Eintrag; Lieferung nur über den Merker im Profil.
- Rest-Risiko ausserhalb dieses Dienstes: Win-Trading unter Freunden. Der Freundeskampf gibt standardmässig keine Siege/Belohnung (Boss-Notizen, Agent 16); Handel verschiebt nur Besitz (Sammlungswert wandert, entsteht nicht neu).
- **"Seltenster Dino" und Handel (behoben, Sicherheit C2 08.12.2026, S13):** Getauschte Dinos tragen `traded = true`
  (`ProfileOps.applyTrade`) und zählen weder für "Seltenster Dino" (Allzeit und Woche) noch für das Wochen-Level
  (`Scores.ownedBest`). Vorher hob ein im Freundeskreis herumgereichter Secret-Dino den Höchstwert aller Beteiligten,
  und bei Gleichstand gewannen alle (bis 10) den Wochen-Champion.

## Remotes (System `Leaderboard`, `ReplicatedStorage.Remotes.Leaderboard`)

| Name | Art | Richtung | Parameter | Inhalt |
|---|---|---|---|---|
| `GetBoards` | RemoteFunction | Client fragt | keine | Payload (unten) oder `nil` bei zu vielen Anfragen |
| `Updated` | RemoteEvent | Server → alle Clients | Payload | nach jedem Lesen der Listen (alle ca. 5 Minuten, jeder Spieler mit seinem `me`) |

Payload (Welle B 08.12.2026: neun Listen, `format`/`display`, `weekly`):

```lua
{
	enabled = true,          -- false: Bestenlisten aus (Studio ohne API), dann `reason` = Text
	reason = nil,
	ready = true,            -- false, bis der Server die Listen zum ersten Mal gelesen hat
	stale = false,           -- true: letztes Lesen fehlgeschlagen, Daten sind älter als refreshSeconds
	updatedAt = 1765000000,  -- os.time() des letzten Lesens (0 = noch nie)
	refreshSeconds = 300,
	topCount = 50,
	order = { "Wins", "RarestDino", "Coins", "WinRate", "Battles", "Packs", "Collection", "Level", "Rebirths" },
	boards = {               -- Allzeit-Listen
		Wins = {
			id = "Wins", displayName = "Meiste Siege", description = "...", unitLabel = "Siege",
			format = "number",   -- "number" | "rarity" | "permille" (Welle B)
			entries = { { rank = 1, userId = 123, name = "Spielername", value = 842 }, ... }, -- bis zu 50
		},
		RarestDino = { ..., format = "rarity",
			entries = { { rank = 1, userId = 9, name = "...", value = 760, display = "Secret · Rainbow" }, ... } },
		WinRate = { ..., format = "permille",
			entries = { { rank = 1, userId = 9, name = "...", value = 875, display = "87,5 %" }, ... } },
		...
	},
	weekly = {               -- Welle B 08.12.2026 (nil, wenn Config weekly.enabled = false)
		enabled = true,      -- false: Wochen-Belohnung aus (Studio ohne API)
		week = 2970, label = "Woche vom 07.12.2026",
		endsAt = 1797206400, -- Unixzeit Montag 00:00 UTC (Countdown "endet in ...")
		rewardPlaces = 3,
		rewardText = "Wochen-Champion: Dino (Legendär, Gold)",
		boards = { Wins = { id, displayName, description, unitLabel, format, entries = { ... bis zu 10 } }, ... },
		lastWinners = nil | { week = 2969, label = "Woche vom 30.11.2026",
			boards = { Wins = { { rank = 1, userId, name, value, display? }, ... }, ... } }, -- Top 3 + Gleichstand
	},
	me = {                    -- nur in der Antwort/dem Ereignis für diesen Spieler
		Wins = { value = 17, rank = nil, weekValue = 5, weekRank = 2 },   -- rank = nil: nicht in den Top 50
		RarestDino = { value = 510, rank = nil, display = "Legendär · Gold", weekValue = 510, weekRank = nil,
			weekDisplay = "Legendär · Gold" },
		...
	},
}
```

`display`/`weekDisplay` fehlen bei `format = "number"` (dann die Zahl zeigen). Gleicher Text ist auch auf dem Client
rechenbar: `Leaderboards.formatValue(boardId, value)`.

Grösse: ca. 570 Einträge à ca. 45 Byte = ca. 25 KB pro Spieler und Runde (alle 5 Min.).

`me.*.value` ist der live berechnete Wert (kann dem Listenwert vorauslaufen, weil nur alle 300 s geschrieben und alle 300 s gelesen wird). Die UI zeigt das als "Dein Wert". `weekValue` ebenso für die Wochen-Liste.

### UI-Spezifikation für den UI-Agenten (Welle B 08.12.2026)

Server und Lobby-Halle sind fertig; im Client fehlt nur die Anzeige.
- **Menü-Fenster "Bestenlisten"** (`MenuController/Windows/Leaderboards.luau`): Reiter aus `payload.order` (9 Listen,
  geht schon automatisch). Neu: Umschalter **"Allzeit" / "Diese Woche"** (`payload.boards` bzw.
  `payload.weekly.boards`). Wert-Spalte: `entry.display or Kit.fmt.int(entry.value)`; "Dein Wert" ebenso mit
  `me[id].display` bzw. `me[id].weekValue`/`weekDisplay`/`weekRank`. In der Wochen-Ansicht: Kopfzeile
  `weekly.label`, Countdown bis `weekly.endsAt`, Hinweis `weekly.rewardText` für die Plätze 1 bis
  `weekly.rewardPlaces` (Plätze 1–3 mit Pokal markieren). Darunter "Gewinner der Vorwoche" aus
  `weekly.lastWinners` (falls nicht nil). `weekly.enabled == false`: Wochen-Reiter ausgrauen.
- **Lobby-Tafeln** (`LobbyController/Boards.luau`): Wert-Spalte `entry.display or formatNumber(entry.value)` (sonst
  steht bei "Seltenster Dino" nur die Punktzahl, z. B. 760, und bei der Siegquote 875 ‰). Die Halle baut der Server
  (9 Tafeln, zwei Reihen), Attribut `BoardId` wie bisher.
- **Meldung "Wochen-Champion"** kommt als normale Playtime-Meldung (`Playtime.State.messages`, Toast) und der Preis
  liegt im Abhol-Fach (Leiste "Abholen"). Nichts Neues nötig.
- Remote-Namen unverändert: `Leaderboard.GetBoards` (Func), `Leaderboard.Updated` (Event).

## So bekommen die Lobby-Tafeln (Agent 27) die Daten

Die Tafeln sind Welt-Objekte mit `SurfaceGui`. Zwei gleichwertige Wege, Weg A ist empfohlen:

**A. Client-Skript (empfohlen, kein zusätzlicher Server-Code):** Jeder Client zeigt die Tafeln selbst an.

```lua
local Net = require(ReplicatedStorage.Shared.Net)
local getBoards = Net.func("Leaderboard", "GetBoards")
local updated = Net.event("Leaderboard", "Updated")

local function render(payload)
	if not payload.enabled then
		-- Text payload.reason zeigen (z. B. "Bestenlisten sind in Studio ausgeschaltet")
		return
	end
	local board = payload.boards.Wins          -- oder Collection / Level
	for i = 1, 10 do                           -- die Tafel zeigt z. B. die Top 10
		local entry = board.entries[i]         -- nil = Platz leer
		-- Rang, entry.name, entry.value zeigen
	end
end

render(getBoards:InvokeServer())    -- einmal beim Start (bei nil kurz warten und erneut fragen)
updated.OnClientEvent:Connect(render) -- danach nur noch das Ereignis
```

Jede Tafel gehört zu einer Liste: Attribut am Tafel-Part `BoardId` = eine ID aus `Leaderboards.order`. Die Reihenfolge und Texte (`displayName`, `description`, `unitLabel`, `format`) stehen im Payload. Welle B 08.12.2026: 9 Tafeln in zwei Reihen (5 unten, 4 oben, je 10 × 12 Studs, Abstand 11), Halle 57 Studs breit und ca. 35 Studs hoch (`BoardHall.luau`, Werte in `Config/Lobby.boards`: `perRow`, `compactSize`, `compactSpacing`, `rowGap`). Die Wert-Spalte der Tafeln verkleinert lange Zahlen selbst (TextScaled, 12–26 px).

**B. Server-Skript:** Wer die Tafel serverseitig füllt (z. B. `TextLabel.Text` setzen), nutzt `require(ServerScriptService.Server.Services.LeaderboardService)`:

```lua
local LeaderboardService = require(ServerScriptService.Server.Services.LeaderboardService)
local top10 = LeaderboardService.getBoard("Wins", 10)        -- { {rank, userId, name, value}, ... }
LeaderboardService.BoardsUpdated:Connect(function(payload) ... end)
```

Auch dann gilt: nur lesen, die zurückgegebene Tabelle nicht ändern.

## Server-API

| Funktion | Zweck |
|---|---|
| `LeaderboardService.getPayload(player?)` | derselbe Payload wie für Clients (mit `player`: inkl. `me`) |
| `LeaderboardService.getBoard(boardId, limit?)` | Einträge einer Liste, Rang 1 zuerst (nicht verändern) |
| `LeaderboardService.getValues(player)` | zuletzt berechnete Allzeit-Werte `{ [ID] = Wert }` (alle 9 Listen) |
| `LeaderboardService.getWeeklyValues(player)` | Welle B: zuletzt berechnete Wochenwerte `{ [ID] = Wert }` |
| `LeaderboardService.isEnabled()` | Bestenlisten aktiv? |
| `LeaderboardService.BoardsUpdated:Connect(fn(payload))` | nach jedem Lesen |

## Gesetzte Werte (alle in `Config/Leaderboards.luau`)

| Wert | Standard |
|---|---|
| Plätze pro Liste (`topCount`) | 50 (Welle B, vorher 100) |
| Lesen: Intervall / Zufall / erster Lesezeitpunkt / Pause zwischen Listen | 300 s / 0–30 s / 3 s / 1 s (Welle B, vorher 2 s) |
| Lesen: Wartezeit nach Fehler | 45 s, verdoppelt bis 300 s |
| Schreiben: Mindestabstand pro Spieler und Slot | 300 s (Welle B, vorher 180 s) |
| Schreiben: Takt / max. pro Takt | 5 s / 10 (Welle B, vorher 6) |
| Merker ins Profil (`persistSeconds`) | höchstens alle 30 s (Welle B) |
| Budget-Reserve normal / beim Verlassen | 8 / 2 |
| Schreiben: Wiederholung im Betrieb | nach 60 s |
| Verlassen: Versuche / Pause / max. Budget-Wartezeit | 3 / 2 s (verdoppelt) / 10 s |
| Herunterfahren: max. Wartezeit | 12 s |
| Namen: Zwischenspeicher / Pause / max. pro Runde / Fehler-Sperre | 1000 / 0,2 s / 150 / 600 s |
| Studio-Modus | `auto` |
| Varianten-Faktoren (Sammlung) | 1 / 1,5 / 2 / 3 / 4 / 6 / 10 |
| `collection.topN` | 0 (alle verschiedenen Karten) |
| `wins.statKey` (Zähler "Meiste Siege") | `rewardedWins` |
| Obergrenze Wert | 1e15 |
| `rarest`: Seltenheit / Variante / Hybrid | × 100 / × 10 / + 5 (Welle B) |
| `winRate.minBattles` / `minBattlesWeekly` | 50 / 50 (Welle B) |
| `weekly`: belohnte Plätze / max. Gewinner bei Gleichstand | 3 / 10 |
| `weekly`: Abschluss nach / Zufall / Takt / Wiederholung | 15 Min. / 0–10 Min. / 60 s / 120 s |
| `weekly`: Lieferung bis / Abschluss rückwirkend | 8 Wochen / 2 Wochen |
| `weekly`: Anzeige Top N | 10 |
| `weekly.reward` | Legendär, Gold, Level 1, alle Welten |
| Store-Namen | Allzeit `DinoLB_<ID>_v1`, Woche `DinoLBW1_<ID>_<Woche>`, Gewinner `DinoLB_WeeklyWinners_v1` |

## Unsicherheiten

- Die Roblox-Budgetgrenzen oben sind aus dem Gedächtnis der Doku übernommen; die Formel im Dienst nutzt aber nur `GetRequestBudgetForRequestType` (echter Wert zur Laufzeit), nicht die Zahlen.
- Das Ergebnis von `BattleService.BattleEnded` ist nicht bekannt (Agent 16 baut es gleichzeitig). Der Dienst sucht darin generisch nach `Player`-Instanzen (bis Tiefe 3) und verlässt sich im Kern auf `Data.ProfileChanged("battle")`.
- Die Formeln, die Varianten-Faktoren, die Punktzahl "Seltenster Dino" und die Mindestkämpfe sind Vorschläge (Designer bestätigen). Sie sind reine Konfiguration.
- Level-Liste und Gleichstand: siehe oben. `stats.highestLevel` ist ein Höchstwert "je erreicht"; ein Dino, der später verkauft wird, zählt weiter.
- **Trophäen-Grenze:** 500 pro Profil (`DataConfig.MaxTrophies`). Ein Spieler, der jede Woche in allen 9 Listen gewinnt,
  erreicht sie nach ca. 55 Wochen; danach kommt der Dino weiter, die Trophäe nicht (Log-Warnung). Abhilfe bei Bedarf:
  Trophäe pro Liste mit Zähler statt pro Woche.
- **Wochenwechsel und Uhren:** Jeder Server rechnet die Woche aus `os.time()` (UTC). Weicht eine Server-Uhr um
  Sekunden ab, landen die letzten Sekunden in der falschen Woche (unkritisch).
- **UpdateAsync-Rückgabe bei Abbruch** (Transform gibt `nil` zurück): Der Dienst nimmt dann den im Transform gesehenen
  Eintrag. STUDIO-TEST mit zwei Servern.
- Alte Wochen-Stores bleiben in Roblox liegen (je Woche bis zu 9 Stores mit einem Eintrag pro aktivem Spieler). Kein
  Aufräumen nötig, aber Speicher zählt.
- Nichts davon wurde in Roblox Studio ausgeführt (kein Compiler vorhanden). Luau-Syntax und Typen sind von Hand und mit
  einem Block-Zähler geprüft.

## In Studio zu testen (Welle B 08.12.2026)

1. Mit API-Zugriff starten: Log "Bestenlisten aktiv.", nach ca. 40 s erster Payload mit 9 Listen und `weekly`.
2. Ziehen, kämpfen, Packs öffnen: `me` aller 9 Listen und `weekValue` steigen; nach höchstens 5–8 Min. stehen die
   Werte in beiden Listen.
3. `stats.coinsEarned` steigt beim Verkauf und durch Pets, sinkt nicht beim Pack-Kauf und nicht beim Rebirth.
4. Rebirth: `RarestDino`, `Level`, Zähler bleiben; `Collection` fällt auf 0.
5. Siegquote: unter 50 Kämpfen kein Eintrag; ab 50 der Promille-Wert, `display` "x,y %".
6. Wochen-Abschluss testen: `weekly.epochOffsetSeconds` so setzen, dass die Woche in 2 Min. endet,
   `closeDelaySeconds = 30`, `closeJitterSeconds = 0`. Danach: Log "Woche ... abgeschlossen", Eintrag
   `DinoLB_WeeklyWinners_v1/W<Woche>`, Meldung "Wochen-Champion!", Abhol-Fach +1, Abholen gibt einen Legendären in
   Gold ("Wochen-Champion: ... (Legendär, Gold)"), Trophäe `WeeklyChampion_<ID>_<Woche>`.
7. Doppelt: Rejoin und zweiter Server: kein zweiter Gewinn (Merker `extra.WeeklyChampion.got`).
8. Abhol-Fach voll (50 Einträge): Meldung "Abhol-Fach voll", nach Abholen und Rejoin kommt der Gewinn.
9. Wochenwechsel online: Wochenwerte springen auf 0, die alten "finals" stehen in der alten Wochen-Liste.
10. Lobby: Halle mit 9 Tafeln in zwei Reihen, keine Überschneidung mit der Kampf-Arena (Seitenmauer, Feuerschale),
    obere Reihe vom Boden lesbar, Name "Bestenlisten" schwebt über dem Schild.
