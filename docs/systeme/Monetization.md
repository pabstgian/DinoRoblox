# Robux und Saison-Pass (Agent 20)

Dienste:

| Datei | Inhalt |
|---|---|
| `src/server/Services/MonetizationService/init.luau` | Gamepass-Besitz, Wirkungen, **einziger** `ProcessReceipt`-Handler, Kauf-Anfragen, Chancen-Anzeige, Glückstrank benutzen |
| `src/server/Services/MonetizationService/Odds.luau` | Chancen-Tabellen für die Anzeige vor dem Kauf (rechnet über `Luck.rarityProbabilities`) |
| `src/server/Services/MonetizationService/Signal.luau` | kleines Signal für `PassChanged` / `OwnershipLoaded` |
| `src/server/Services/MonetizationService/Boosts.luau` | Shop-Ausbau 08.12.2026: Server-Glück, "Nach dem Einschlag", Meteor-Nuke (Zustand pro Server, nur aus `ProcessReceipt`) |
| `src/client/Controllers/ShopFxController/` | Shop-Ausbau 08.12.2026: Ansage-Banner, Meteor-Effekt, versteinerte Dinos (nur Optik) |
| `src/client/Controllers/MenuController/BoostHud.luau`, `BoostInfo.luau` | Shop-Ausbau 08.12.2026: Leiste "aktive Boosts" mit Restzeit |
| `src/server/Services/SeasonPassService/init.luau` | Saison, Pass-XP, Stufen, Belohnungen abholen, Premium, Saisonwechsel |
| `src/shared/Config/Monetization.luau` | Gamepasses, Dev-Products, IDs, Preise, Dienst-Einstellungen, Studio-Testmodus |
| `src/shared/Config/SeasonPass.luau` | Stufen, XP, Belohnungen, Saison-Kalender |

**Stand:** Von Hand geschrieben und gegengelesen, **nicht in Studio gelaufen** (kein Luau-Compiler vorhanden).
Abgeglichen mit dem Code am 07.12.2026 (Fehler-Runde Teil A): Kauf-Fenster `promptedAt` (Agent 35),
Gegenprüfung nach dem Kauf und bestätigter Besitz für Plätze, neue Inventar- und Saison-Pass-Werte.
**Shop-Ausbau 08.12.2026** (Designer-Entscheid 07.12.2026, viele Robux-Angebote): neue Gamepässe, Tränke,
Max-Glück, Server-Glück, Meteor-Nuke, Rebirth-Skip, multiplikatives Glück. Details in Abschnitt 11.

---

## 1. Grundregeln der Sicherheit

- Der Client kann **nie** "gekauft" melden. Es gibt kein Remote, das etwas gutschreibt. Der Client darf nur
  um ein Kauf-Fenster bitten (`RequestPurchase`); geöffnet wird es vom Server.
- **Gamepass-Besitz** kommt nur von Roblox: `UserOwnsGamePassAsync` beim Beitritt und das Server-Ereignis
  `PromptGamePassPurchaseFinished`. Das Ereignis gilt als fälschbar (docs/systeme/Sicherheit.md, S1): Es
  zählt nur nach einem Kauf-Fenster, das der Server selbst geöffnet hat, und nur für die Sitzung.
  **Dauerhafte Wirkungen** (Inventar- und Begleiter-Plätze im Spielstand) gibt es nur, wenn
  `UserOwnsGamePassAsync` den Besitz bestätigt hat (`state.confirmed`).
- **Dev-Products** werden nur in `MarketplaceService.ProcessReceipt` gutgeschrieben. Es gibt im ganzen Spiel
  genau **einen** Handler (in `MonetizationService:Init()`). Kein anderer Dienst darf `ProcessReceipt` setzen.
- Gutschrift über `Data.processReceipt(player, purchaseId, grant)`: pro `PurchaseId` genau einmal, Belohnung
  und Beleg im selben unteilbaren Schritt, `PurchaseGranted` erst nach erfolgreichem Speichern.
- **Wirkungen werden nie aufaddiert**, sondern bei jedem Beitritt aus Basis + Besitz berechnet und gesetzt
  (`Data.setInventorySlots` schrumpft nie, `Data.setCompanionSlots` setzt den Zielwert).

---

## 2. Gamepasses

| Schlüssel | Name | Wirkung | Wer wendet an | Preis (Anzeige) |
|---|---|---|---|---|
| `Luck2x` | 2× Glück | Glück × 2 (`Luck.gamepassMultipliers`; von 2×/3× zählt der höchste) | DrawService (`hasPassEffect`) | 499 |
| `Luck3x` | 3× Glück | Glück × 3, ersetzt 2× Glück | DrawService, **nur bestätigter Besitz** | 999 |
| `InventorySlots` | Mehr Inventarplätze | +`Draw.inventory.gamepassExtraSlots` (150; Basis `startSlots` 100, also 250) | **MonetizationService** (`setInventorySlots`, nur bei bestätigtem Besitz) | 199 |
| `VipLounge` | VIP-Lounge | Zugang zur Lounge | Lobby über `MonetizationService.hasVip(player)` | 299 |
| `TripleOpen` | Triple Open | 3 Karten pro Zug | DrawService (`ownsPass`) | 399 |
| `AutoOpen` | Auto Open | zieht automatisch weiter | DrawService (`ownsPass`) | 299 |
| `FastOpen` | Fast Open | 1 s statt 3 s pro Zug | DrawService (`ownsPass`) | 249 |
| `CompanionSlots5` | 5 Pet-Plätze (Welle A: vorher Begleiter-Slots) | insgesamt 5 Plätze, Pets bringen Münzen (kein Glück) | **MonetizationService** (`setCompanionSlots`) und CompanionService (`ownsPassConfirmed`), nur bei bestätigtem Besitz | 99 |
| `CompanionSlots10` | 10 Pet-Plätze | insgesamt 10 Plätze | **MonetizationService** | 249 |
| `CompanionSlots20` | 20 Pet-Plätze | insgesamt 20 Plätze | **MonetizationService** | 499 |
| `DoubleFossils` | Doppelte Fossilien | Fossilien aus Kämpfen und Verkauf × 2 (`passEffects`) | BattleService, InventoryService (`getRewardMultiplier`), **nur bestätigt** | 349 |
| `DoubleXp` | Doppelte XP | Dino-XP aus Kämpfen × 2 | BattleService, **nur bestätigt** | 299 |
| `PlaytimeDouble` | Spielzeit-Belohnungen ×2 | jede Spielzeit-Belohnung doppelt (2 Dinos, doppelte Zeit/Fossilien) | PlaytimeService, **nur bestätigt** | 249 |
| `RebirthDiscount` | Rebirth −50 % | Fossilien-Preis des Rebirths × 0,5 | RebirthService, **nur bestätigt** | 399 |

Anzeigenamen im Shop: `VipLounge` = "VIP", `AutoOpen` = "Auto-Ziehen", `FastOpen` = "Schnell ziehen".
**Neue Pässe** (`needsConfirmation = true`) wirken nur bei von Roblox bestätigtem Besitz
(`MonetizationService.hasPassEffect` → `ownsPassConfirmed`, Sicherheit S1). Nach einem Kauf im Spiel steht
"wird aktiv, sobald Roblox den Kauf bestätigt" (`status.gamepasses[].pending = true`), bis `verifyPurchase`
die Bestätigung hat (meist nach 3–15 s, spätestens beim nächsten Beitritt).

Pet-Plätze (vorher Begleiter-Slots): die **höchste** besessene Stufe zählt (nicht addiert), ohne Pass 3 (`Companions.freeSlots`). Welle A 08.12.2026: dazu +1 ab Rebirth 10 (`Companions.getMaxSlots(owned, rebirths)`, auch in `refreshEffects`), höchstens 20.

### Besitz-Abfrage

Zustand pro Spieler (nur im Arbeitsspeicher): `owned` (besessen), `checked` (sichere Antwort von
`UserOwnsGamePassAsync`), `confirmed` (`UserOwnsGamePassAsync` meldete "besessen"), `promptedAt`
(Schlüssel → `os.clock()`, wann der Server das Kauf-Fenster geöffnet hat), `simulated` (Studio-Test).

1. Beim Beitritt: für jeden Gamepass mit echter ID gleichzeitig `UserOwnsGamePassAsync`, je bis 4 Versuche
   (Wartezeit 1, 2, 4 s). "Besessen" setzt `owned`, `checked` und `confirmed`.
2. Scheitert eine Abfrage endgültig, gilt der Pass vorerst als nicht besessen; erneuter Versuch nach 60 s
   (höchstens 5-mal), sonst beim nächsten Beitritt.
3. Sind alle Antworten da: `OwnershipLoaded(player)` feuert, Wirkungen werden angewendet.
4. Kauf im Spiel (`onGamePassPurchaseFinished`):
   - Argumente werden auf Typen geprüft (sie könnten vom Client stammen), unbekannte IDs und ID 0 ignoriert.
   - `wasPurchased = false`: Meldung "Kauf abgebrochen.", der Merker `promptedAt` bleibt stehen.
   - `wasPurchased = true` **und** der Server hat dieses Kauf-Fenster in den letzten 900 s geöffnet
     (`promptedAt`, Konstante `GAMEPASS_PROMPT_WINDOW_SECONDS`; ein Fenster = eine Gutschrift): `owned` für die
     Sitzung, `PassChanged`, Meldung an den Client. Danach fragt `verifyPurchase` Roblox nach 3, 15, 60 und
     180 s (`ownershipCheck.purchaseVerifyDelays`). Erst bei "besessen" kommen Inventar- und Begleiter-Plätze.
   - `wasPurchased = true` **ohne** Server-Fenster: Warnung im Log, Nachfrage bei `UserOwnsGamePassAsync`
     (höchstens alle 10 s pro Spieler), nur bei "besessen" Gutschrift, sonst Meldung "Der Kauf konnte nicht
     bestätigt werden …".
5. `PassChanged` feuert auch, wenn die Abfrage beim Beitritt einen Pass findet (vorher lieferte `ownsPass`
   false). Wer Werte zwischenspeichert, sollte darauf hören.
6. `ownsPass` = `owned` (Sitzungs-Wirkungen: 2× Glück, Öffnen-Pässe, VIP). `ownsPassConfirmed` = `owned`
   und `confirmed` (Plätze im Spielstand, die nie schrumpfen).

STUDIO-TEST: `UserOwnsGamePassAsync` merkt sich Antworten. Ob es nach einem Kauf im selben Server schon
"besessen" meldet, ist ungeprüft. Wenn nicht, kommen die Plätze erst beim nächsten Beitritt.

### Platzhalter-ID 0

Alle IDs stehen noch auf `0`. Ein Eintrag mit ID 0 gilt als **nicht besessen bzw. nicht kaufbar**, einmal pro
Schlüssel kommt eine Warnung ins Log. `RequestPurchase` antwortet mit `notConfigured`.

### Studio-Testmodus (`Monetization.studioTest`)

Wirkt nur, wenn `RunService:IsStudio()` **und** `enabled = true`:

- `ownedPasses = { Luck2x = true, ... }`: diese Gamepasses gelten als gekauft.
- `simulatePurchases = true`: Kauf-Anfragen für Einträge mit ID 0 werden simuliert. Gamepass gilt bis zum
  Verlassen als gekauft, Dev-Product wird über den normalen Beleg-Weg mit `PurchaseId = "STUDIO_<GUID>"`
  gutgeschrieben (wird gespeichert!).

Begleiter-Slots werden im Studio-Testmodus nie verkleinert. Im Studio-Testmodus gilt simulierter oder in
`ownedPasses` eingetragener Besitz auch als bestätigt.

---

## 3. Dev-Products

| Schlüssel | Name | Wirkung | Preis (Anzeige) |
|---|---|---|---|
| `LuckPotion30` | Glückstrank ×2 (30 Min.) | `Data.addPotionTime(player, "LuckPotion", 1800)`: Glück × 2. Läuft ein Trank, wird die Zeit **angehängt**. | 49 |
| `LuckPotion2x15` | Glückstrank ×2 (15 Min.) | `LuckPotion` +900 s | 25 |
| `LuckPotion5x15` | Glückstrank ×5 (15 Min.) | `LuckPotionX5` +900 s | 99 |
| `LuckPotion10x15` | Glückstrank ×10 (15 Min.) | `LuckPotionX10` +900 s | 249 |
| `MaxLuck10` | Max-Glück (10 Min.) | `MaxLuck` +600 s: Sieg-Glück zählt als voll (Deckel der Stufe), dazu × 2 | 399 |
| `RebirthSkip` | Rebirth ohne Fossilien | +1 in `profile.extra.Shop.rebirthSkips` (höchstens 10 vor dem Kauf); der nächste Rebirth kostet 0 Fossilien, Bedingungen bleiben | 299 |
| `FossilsSmall` | Fossilien-Päckchen | +1'500 Fossilien | 49 |
| `FossilsMedium` | Fossilien-Kiste | +8'000 Fossilien | 249 |
| `FossilsLarge` | Fossilien-Truhe | +20'000 Fossilien | 499 |
| `FossilsHuge` | Fossilien-Berg | +45'000 Fossilien | 999 |
| `FossilsGiant` | Fossilien-Vulkan | +100'000 Fossilien | 1'999 |
| `ServerLuck2x` | Server-Glück ×2 | ×2 für ALLE im Server, 15 Min. (Abschnitt 11) | 499 |
| `ServerLuck5x` | Server-Glück ×5 | ×5 für ALLE im Server, 15 Min. | 1'999 |
| `MeteorNuke` | Meteor-Nuke | Einschlag in der Lobby, Dinos 25 s versteinert (nur Optik), Käufer 10 Min. Max-Glück + Trophäe, alle anderen ×2 für 5 Min. (Abschnitt 11) | 4'999 |
| `SeasonPassPremium` | Saison-Pass Premium | Premium-Spur der **laufenden** Saison (`Data.setSeasonPremium`). Pro Saison neu kaufbar. | 499 |

**Premium als Dev-Product oder Gamepass:** Entschieden über die Konfig. Steht `SeasonPassPremium` in
`products` (Standard), ist es ein Dev-Product pro Saison. Verschiebt der Designer den Eintrag nach
`gamepasses`, gilt Premium einmal gekauft für alle Saisons (der Dienst überträgt den Besitz bei jedem
Saisonstart in den Spielstand).

**Premium doppelt gekauft** (zwei Kauf-Fenster gleichzeitig offen): Die Robux sind bezahlt, also bekommt der
Spieler `Monetization.duplicatePremiumCompensation` (20'000) Fossilien statt nichts. Normalerweise verhindert
`RequestPurchase` das (Antwort `alreadyOwned`).

### Ablauf ProcessReceipt

```
ProcessReceipt(receiptInfo)
 ├─ Produkt-ID unbekannt (nicht in Config / ID 0)  → Log, NotProcessedYet
 ├─ Spieler nicht auf diesem Server                 → NotProcessedYet (Roblox versucht es später)
 ├─ Profil noch nicht geladen → Data.waitForProfile(player, 60)
 │     └─ Spieler geht / Laden scheitert            → NotProcessedYet
 ├─ (Premium) SeasonPassService.ensureSeason       → Saisonwechsel vorher erledigen
 ├─ grant bauen (wartet nie, gibt true/false zurück)
 │     └─ keine Wirkung im Code (Dienst fehlt)      → NotProcessedYet
 └─ Data.processReceipt(player, PurchaseId, grant)
       ├─ PurchaseId schon verbucht → grant wird NICHT aufgerufen, nur sicherstellen, dass gespeichert ist
       ├─ grant + Beleg im selben Schritt, dann sofort speichern
       ├─ gespeichert          → PurchaseGranted (+ Meldung "PurchaseResult" an den Client, nur beim 1. Mal)
       └─ Speichern scheitert  → NotProcessedYet (nächster Aufruf vergibt nichts doppelt)
```

Fehler im Handler werden abgefangen und ergeben `NotProcessedYet`.

| Fall | Ergebnis |
|---|---|
| Roblox ruft denselben Kauf zweimal auf | Beleg ist verbucht, keine zweite Gutschrift |
| Spieler geht während des Kaufs | Beleg + Belohnung werden beim Verlassen gespeichert; sonst `NotProcessedYet` und Gutschrift beim nächsten Beitritt |
| Server stürzt nach der Gutschrift, vor dem Speichern ab | Belohnung und Beleg fehlen beide → nächster Aufruf vergibt genau einmal |
| Client feuert Kauf-Remotes | öffnet höchstens ein Roblox-Kauf-Fenster; gutgeschrieben wird nur über `ProcessReceipt` |

---

## 4. Chancen-Anzeige (Roblox-Regel)

Bei bezahlten Zufallsitems müssen die Chancen **vor** dem Kauf sichtbar sein. Geprüft wurde, welche Käufe
Zufall beeinflussen (`Monetization.oddsEffects`):

| Angebot | Art | Was angezeigt wird |
|---|---|---|
| `Luck2x` | `luckGamepass` | Chancen jetzt und mit 2× Glück (bzw. Hinweis "besitzt du schon") |
| `LuckPotion30`, `LuckPotion2x15/5x15/10x15` | `luckPotion` | Chancen jetzt und mit dieser Trank-Stufe (läuft sie schon: "verlängert nur"; stärkere läuft: Hinweis) |
| `Luck3x` | `luckGamepass` | Chancen jetzt und mit 3× Glück |
| `MaxLuck10` | `maxLuck` | Chancen jetzt und mit Max-Glück (Sieg-Glück voll + ×2) |
| `ServerLuck2x`, `ServerLuck5x` | `serverLuck` | Chancen jetzt und mit Server-Glück (gilt für alle, endet mit dem Server) |
| `MeteorNuke` | `meteorNuke` | Chancen jetzt und mit Max-Glück (Käufer); Hinweis auf ×2 für alle anderen |
| `FossilsHuge/Giant`, `DoubleFossils` | `packs` | Chancen pro Ei in jedem Fossil-Ei und Spezial-Ei (Eier statt Packs 09.12.2026) |
| `PlaytimeDouble` | `playtime` | Zeilen `odds.lines`: je Dino-Belohnung Seltenheit und Zahl der möglichen Arten (gleich verteilt) |
| `TripleOpen`, `AutoOpen`, `FastOpen` | `moreDraws` | gleiche Chancen; 3 Eier pro Kauf, Auto-Kauf eines Eis bzw. kürzerer Kauf-Abstand |
| `CompanionSlots5/10/20` | `companions` | gleiche Chancen + Münzen/s pro Pet-Seltenheit (`petCoins`, Welle A; vorher Glück pro Begleiter-Seltenheit) |
| `FossilsSmall/Medium/Large` | `packs` | Chancen pro Ei in jedem Fossil-Ei und Spezial-Ei (Zweitwährung kauft Eier) |
| `SeasonPassPremium` | `seasonPass` | Ei-Chancen + Chancen mit Glückstrank (Premium-Belohnungen) |
| `InventorySlots`, `VipLounge`, `DoubleXp`, `RebirthDiscount`, `RebirthSkip` | – | kein Zufall |

Jede Anzeige enthält zusätzlich die **reinen Basis-Chancen** (Glück 1), die Chancen mit dem **aktuellen Glück**
des Spielers und die **festen Varianten-Chancen** (Glück verändert sie nie).

**Durchsetzung durch den Server:** `RequestPurchase` öffnet das Kauf-Fenster für diese Angebote erst, wenn dem
Spieler die Chancen in den letzten 600 s (`oddsConfirmWindowSeconds`) geschickt wurden (über
`GetOddsForPurchase` oder die Antwort `oddsRequired`). Sonst antwortet es mit `code = "oddsRequired"` und den
Chancen; die UI zeigt sie und fragt dann erneut.

Berechnung: immer über `Luck.rarityProbabilities(totalLuck, extraMultiplier)` (Formel gehört Agent 15).
Shop-Ausbau 08.12.2026: Glück jetzt **und** mit dem Kauf rechnet `Luck.compute` mit den Eingaben des Ziehens
(`DrawService.getLuckInputs`, sonst Ersatz aus dem Profil ohne Begleiter). Mit dem Kauf wird nur der Faktor
dieser Art ersetzt (höchste Stufe zählt), z. B. `potionMultiplier = max(jetzt, 5)`. So stimmen Anzeige und Ziehen
überein, auch mit Deckeln.

Die Seltenheits-Chancen gelten in allen drei Portalen gleich (Portale unterscheiden sich nur im Dino-Pool).

---

## 5. Saison-Pass

### Saison

- Saison `n` hat die ID `S<n>`, beginnt bei `schedule.firstSeasonStartUnix + (n-1) × 56 Tage` (UTC) und
  läuft 56 Tage. Saison 1 = 01.12.2026 bis 26.01.2027.
- Beim Laden eines Profils, vor jeder XP-Gutschrift, jedem Abholen, jedem Premium-Kauf und alle 15 s für alle
  Spieler: `ensureSeason`. Ist die Saison im Spielstand alt:
  1. **Alte Saison abschliessen:** alle erreichten, nicht abgeholten Belohnungen werden gutgeschrieben
     (`autoClaimOnSeasonEnd`), Eintrag in `profile.extra.SeasonPass.history` (letzte 20 Saisons).
  2. `Data.startSeason(player, neueId)`: XP 0, Premium aus, nichts abgeholt.
- Ist die Saison im Spielstand **neuer** als die dieses Servers (Uhr hinkt), wird nichts zurückgesetzt.

### Stufen und XP

50 Stufen. Stufe n braucht `100 + 4 × (n-1)` XP (`xpPerTier`, growth bis 07.12.2026: 10), gesamt 9'900 XP
(vorher 17'250). 50 Pass-XP pro Sieg, 15 pro Niederlage, 60 pro gewonnenem Boss-Raid
(`Battle.bossRaid.rewards.seasonPassXp`); der Kampf ruft `MonetizationService.addSeasonXp`. Also 198 Siege
für Stufe 50 (vorher 345). Unbelohnte Kämpfe (Aufgabe, AFK, Tagesgrenzen, siehe docs/systeme/Battle.md 5.1)
bringen keine Pass-XP.

### Belohnungen

| Stufe | XP gesamt | Siege (à 50) | Gratis (bewusst schwach) | Premium |
|---|---|---|---|---|
| 1–4, 6–9, … (sonst) | | | – | 75 Fossilien |
| 5 | 540 | 11 | 25 Fossilien | 1× Glückstrank |
| 10 | 1'180 | 24 | 40 Fossilien | Fossil-Ei (Platz 5) |
| 12 | 1'464 | 30 | – | +10 Inventarplätze |
| 15 | 1'920 | 39 | 40 Fossilien | 2× Glückstrank |
| 20 | 2'760 | 56 | 60 Fossilien | 2× Fossil-Ei (Platz 5) |
| 24 | 3'504 | 71 | – | +10 Inventarplätze |
| 25 | 3'700 | 74 | 1× Glückstrank | Fossil-Ei (Platz 6) |
| 30 | 4'740 | 95 | 60 Fossilien | 3× Glückstrank |
| 35 | 5'880 | 118 | 80 Fossilien | Fossil-Ei (Platz 6) |
| 36 | 6'120 | 123 | – | +10 Inventarplätze |
| 40 | 7'120 | 143 | 80 Fossilien | 2× Fossil-Ei (Platz 6) |
| 45 | 8'460 | 170 | 100 Fossilien | 5× Glückstrank |
| 50 | 9'900 | 198 | Trophäe `SeasonFree_<Saison>` | Spezial-Ei |

Summe Gratis: 485 Fossilien, 1 Trank, 1 Trophäe. Summe Premium (zusätzlich): 2'775 Fossilien, 4× Fossil-Ei
(Platz 5), 4× Fossil-Ei (Platz 6), 1 Spezial-Ei, 11 Tränke, +30 Inventarplätze. Premium-Spieler holen beide
Spuren ab.

Eier statt Packs 09.12.2026: Die Pack-Belohnungen (`packId` SmallPack / BigPack / MegaPack, Typ `Pack`) sind Eier:
Fossil-Ei Platz 5 / Fossil-Ei Platz 6 / Spezial-Ei des **höchsten offenen Zeitalters** beim Abholen
(`Eggs.fromLegacyPack`). `SeasonPass.packRewardMode = "Egg"`: das Ei öffnet sich sofort (`DrawService.grantPack`,
`Draw.Result` mit `source = "PackReward"`); fehlt der Platz oder klappt es nicht, gibt es den Ei-Preis × Anzahl als
Fossilien. Beim automatischen Abholen am Saisonende immer als Gutschrift. Offen (Designer): Ei-Preise sind viel
kleiner als die alten Pack-Preise (Trias-Fossil-Ei 20 statt Kleines Pack 250); die Premium-Spur ist in Fossilien
gerechnet deutlich weniger wert, je nach Zeitalter.

Belohnungs-Typen:

| Typ | Vergabe |
|---|---|
| `Currency` | `Data.addCurrency` |
| `LuckPotion` | `Data.addPotionStock(player, "LuckPotion", count)` → Vorrat; der Spieler aktiviert ihn über `Monetization.UsePotion` |
| `Pack` | Ei-Belohnung (09.12.2026): `packRewardMode = "Egg"` öffnet das Ei über `DrawService.grantPack` (darf kurz warten, die Stufe ist schon markiert), Ersatz-Gutschrift des Ei-Preises bei vollem Inventar; `"Currency"` = immer Gutschrift |
| `Trophy` | `Data.grantTrophy(player, "<trophyId>_<seasonId>")` (je Saison eigene Trophäe) |
| `InventorySlots` | `Data.addInventorySlots` + Merken in `profile.extra.SeasonPass.bonusInventorySlots` (geht beim Neuberechnen mit dem Gamepass nicht verloren) |

### Nie doppelt

Abholen: erst alles prüfen (erreicht, Premium, nicht abgeholt, Belohnung vergebbar inkl. Grenzen für
Trank-Arten und Trophäen), dann `Data.claimSeasonTier` und im selben Atemzug ohne Warten vergeben. Scheitert
das Vergeben trotzdem, wird die Stufe wieder freigegeben (Log-Warnung). Der Client schickt nur Spur + Stufe.

---

## 6. Remotes

Alle über `Net` (`ReplicatedStorage.Remotes.<System>.<Name>`). Antworten der RemoteFunctions haben immer
`{ ok: boolean, code: string, message: string (deutsch), ... }`.

### System `Monetization`

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `RequestPurchase` | RemoteFunction | Client → Server | `key: string` | `code`: `prompted`, `simulated`, `oddsRequired` (+ `odds`), `alreadyOwned`, `notConfigured`, `unknownKey`, `notLoaded`, `notReady`, `promptFailed`, `rateLimited`, `invalidArgument`, Shop-Ausbau: `serverLuckFull`, `nukeCooldown` (+ `availableAt`), `nukeBusy`, `rebirthSkipFull`. Öffnet nur das Roblox-Kauf-Fenster. |
| `GetOddsForPurchase` | RemoteFunction | Client → Server | `key: string` | `odds` (siehe unten) oder `code = "noRandomness"` |
| `GetStatus` | RemoteFunction | Client → Server | – | `status` (siehe unten) |
| `UsePotion` | RemoteFunction | Client → Server | – | Glückstrank aus dem Vorrat aktivieren. `expiresAt`, `serverTime` bzw. `noStock` |
| `StatusChanged` | RemoteEvent | Server → Client | `status` | nach Kauf, Trank, Premium-Änderung, Beitritt |
| `PurchaseResult` | RemoteEvent | Server → Client | `{ key, kind = "gamepass"/"product", success, message, pending? }` | Kauf abgeschlossen oder abgebrochen (`pending`: neuer Pass wartet auf Roblox-Bestätigung) |
| `Boosts` | RemoteEvent | Server → Client | Boosts-Nutzlast | Shop-Ausbau: bei jeder Änderung, beim Beitritt, alle 30 s (siehe Abschnitt 11) |
| `GetBoosts` | RemoteFunction | Client → Server | – | Boosts-Nutzlast direkt (2/s) |
| `Announcement` | RemoteEvent | Server → alle | `{ kind = "serverLuck"/"meteorNuke", title, subtitle, buyerName, buyerUserId, multiplier, seconds, serverTime }` | grosses Banner für alle |
| `MeteorStrike` | RemoteEvent | Server → alle | `{ id, buyerName, buyerUserId, impactPosition, startedAt, impactAt, endsAt, fallSeconds, knockdownSeconds, serverTime }` | Meteor-Effekt, Dinos versteinert bis `endsAt` (nur Optik) |

`status = { ready, serverTime, gamepasses = { {key, displayName, description, priceRobux, owned, pending, available, showsOdds, tab, order, needsConfirmation} }, products = { {key, displayName, description, priceRobux, currencyAmount?, available, showsOdds, owned?, tab, order, grantKind?, multiplier?, seconds?, blockedCode?, blockedText?, availableAt?} }, vip, seasonPassPremium, luckPotion = {id, expiresAt, stock, active, durationSeconds, multiplier}, currencyName, potions = { {id, multiplier, expiresAt, active} }, maxLuck = {expiresAt, active, multiplier}, rebirthSkips, boosts }`

`odds = { key, displayName, effect, note, currentLuck, base, current, withPurchase? = {luck, rarities}, packs? = { {id, displayName, cardCount = 1, priceCurrency, currency, luckMultiplier, capMultiplier, age, kind, rarities} }, variants, petCoins? = { {id, displayName, coinsPerSecond} } (Welle A, ersetzt companionLuck), portalNote, lines? }`,
jede Chancen-Liste = `{ {id, displayName, probability (0..1), oneIn} }` von häufig nach selten.
`packs` = Eier gegen Fossilien (Fossil-Eier, Spezial-Eier; Eier statt Packs 09.12.2026), Chancen pro Ei mit
`Packs.eggOdds` (gleiche Formel wie DrawService).

### System `SeasonPass`

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `GetState` | RemoteFunction | Client → Server | – | `state` |
| `ClaimTier` | RemoteFunction | Client → Server | `track: "free"/"premium"`, `tier: number` | `code`: `ok`, `notReached`, `noReward`, `notPremium`, `alreadyClaimed`, `limitReached`, `grantFailed`, …; `reward` |
| `ClaimAll` | RemoteFunction | Client → Server | – | `claimed = { {track, tier, reward} }` |
| `State` | RemoteEvent | Server → Client | `state` | nach jeder Änderung am Pass |
| `XpGained` | RemoteEvent | Server → Client | `{ amount, xp, tier, previousTier }` | nach `addSeasonXp` (für "Stufe erreicht!") |

`state = { season = {id, index, displayName, startsAt, endsAt}, serverTime, xp, tier, tierCount, xpIntoTier, xpForNextTier, premium, premiumOffer = {key, priceRobux, displayName, available}, claimedFree, claimedPremium, claimable = {free, premium}, tiers = { {tier, totalXp, free = reward?, premium = reward?} }, xpPerWin }`,
`reward = { type, amount?, count?, packId?, slots?, trophyId?, eggId?, eggName?, eggKind?, age?, currencyAmount?, currencyId?, text }`
(Ei-Belohnung: Ei im jetzigen Fortschritt, `currencyAmount` = Ersatz-Gutschrift). `ClaimTier`/`ClaimAll` liefern je
Belohnung zusätzlich `grantedAs = "egg" | "credit"`.

Premium kaufen: `Monetization.RequestPurchase("SeasonPassPremium")`.

---

## 7. Funktionen für andere Dienste

| Funktion | Zweck |
|---|---|
| `MonetizationService.ownsPass(player, key)` | Vertrag. Wartet nie. `"SeasonPassPremium"` = Premium der laufenden Saison. |
| `MonetizationService.PassChanged` | Vertrag. `(player, key)` nach Kauf im Spiel und wenn die Beitritts-Abfrage einen Pass findet |
| `MonetizationService.addSeasonXp(player, amount)` | Vertrag. Leitet an `SeasonPassService.addXp` weiter. Rückgabe `(ok, code)` |
| `MonetizationService.hasVip(player)` | VIP-Lounge (Lobby, Agent 27) |
| `MonetizationService.ownsPassConfirmed(player, key)` | Besitz von Roblox bestätigt (`UserOwnsGamePassAsync`). Für dauerhafte Wirkungen; CompanionService nutzt es für die Begleiter-Plätze |
| `MonetizationService.OwnershipLoaded`, `isOwnershipLoaded(player)` | Beitritts-Abfrage fertig |
| `MonetizationService.getLuckPotionId()`, `isLuckPotionActive(player)` | Glückstrank (für DrawService) |
| `MonetizationService.refreshEffects(player)` | Inventar-/Begleiter-Plätze neu anwenden (idempotent) |
| `MonetizationService.hasPassEffect(player, key)` | Shop-Ausbau: wirkt der Pass? Pässe mit `needsConfirmation` nur bestätigt, sonst wie `ownsPass` |
| `MonetizationService.getLuckPasses(player)` | Glück-Pässe mit Wirkung `{ Luck2x = true, Luck3x = true }` |
| `MonetizationService.getRewardMultiplier(player, kind)` | `"fossils"`, `"xp"`, `"playtime"`, `"rebirthPrice"` (Config `passEffects`), 1 = keine Wirkung |
| `MonetizationService.getServerLuck(player)` | `(Faktor, Quelle "serverLuck"/"afterglow"/nil, Ablaufzeit)` für DrawService |
| `MonetizationService.getBoosts(player)` | Boosts-Nutzlast |
| `MonetizationService.getRebirthSkips(player)`, `useRebirthSkip(player)` | Rebirth-Skip-Guthaben lesen / 1 verbrauchen (RebirthService, wartet nie) |
| `MonetizationService.isLuckPassBoostActive(player)` | Gratis-Zeit-Boost "2× Glück" läuft |
| `SeasonPassService.ensureSeason(player)`, `isPremium(player)`, `getCurrentSeason()` | Saison |

**Für das Ziehen (Agent 15):** Der Glückstrank steht im Spielstand unter der ID
`Monetization.luckPotionId = "LuckPotion"` → `Data.isPotionActive(player, "LuckPotion")` bzw.
`MonetizationService.isLuckPotionActive(player)`. Legt Agent 15 in `Luck.potion` ein Feld `id` an, benutzt
dieser Dienst automatisch diese ID.

**Für Begleiter (Agent 21):** Die Slot-Zahl im Spielstand (`profile.companionSlots`) setzt dieser Dienst.
`CompanionService.getSlots` kann sie einfach lesen. `CompanionService.computeMaxSlots` hebt sie selbst nur
über `ownsPassConfirmed` an (Fallback `ownsPass`, falls die Funktion fehlt).

---

## 8. Muss der Designer noch eintragen

1. **Echte IDs** in `Config/Monetization.luau` (alle 15 Gamepasses in `local gamepasses`, 15 Dev-Products in
   `local products`, Feld `id`), nach dem Anlegen im Creator Hub. Bis dahin: nicht kaufbar, Warnung im Log.
   Nur Zahlen eintragen (die Simulation liest die Listen als Literale).
2. **Preise** im Creator Hub festlegen und `priceRobux` (nur Anzeige) angleichen. Platzhalter-Preise:
   Abschnitt 11.1.
3. **Roblox-Regeln vor dem Veröffentlichen prüfen** (Abschnitt 11.6).
4. **Saisonstart** `SeasonPass.schedule.firstSeasonStartUnix` (Standard 01.12.2026 UTC) – nach dem Start nie
   mehr ändern, ebenso `seasonLengthDays` und `idPrefix`.
5. Optional Saison-Namen in `SeasonPass.seasonDisplayNames`.
6. Entscheiden: Premium pro Saison (Dev-Product, Standard) oder einmalig (Gamepass).
7. `studioTest.enabled` vor dem Veröffentlichen auf `false` lassen (wirkt ohnehin nur in Studio).
8. Sound-IDs für die neuen Plätze in `Config/Sounds.luau` (Abschnitt 11.5).

---

## 9. Gesetzte Werte (offen, änderbar)

| Wert | Standard | Datei |
|---|---|---|
| Glückstrank-ID im Spielstand | `"LuckPotion"` | `Monetization.luckPotionId` |
| Ersatz bei doppeltem Premium-Kauf | 20'000 Fossilien | `Monetization.duplicatePremiumCompensation` |
| Gamepass-Abfrage | 4 Versuche (1/2/4 s), Neuversuch nach 60 s, höchstens 5-mal | `Monetization.ownershipCheck` |
| Gegenprüfung nach einem Kauf im Spiel | nach 3, 15, 60, 180 s | `Monetization.ownershipCheck.purchaseVerifyDelays` |
| Kauf-Fenster gilt als erwartet | 900 s nach `RequestPurchase` | `MonetizationService` (`GAMEPASS_PROMPT_WINDOW_SECONDS`) |
| Gültigkeit der Chancen-Anzeige vor dem Kauf | 600 s | `Monetization.oddsConfirmWindowSeconds` |
| Welche Käufe Chancen zeigen | siehe Abschnitt 4 | `Monetization.oddsEffects` |
| Studio-Testmodus | aus | `Monetization.studioTest` |
| Saison 1 Start | 01.12.2026 00:00 UTC (`1796083200`) | `SeasonPass.schedule` |
| Saison-ID | `S<n>` | `SeasonPass.schedule.idPrefix` |
| Ei-Belohnung (früher Pack) | Ei direkt öffnen, Ersatz-Gutschrift des Ei-Preises bei vollem Inventar | `SeasonPass.packRewardMode` |
| Trophäe je Saison | `SeasonFree_S1`, `SeasonFree_S2`, … | `SeasonPass.trophyPerSeason` |
| Offene Belohnungen bei Saisonende | automatisch gutschreiben | `SeasonPass.autoClaimOnSeasonEnd` |
| Inventarplätze in der Premium-Spur | +10 auf Stufe 12, 24, 36 | `SeasonPass.premium.overrides` |
| Verlauf abgeschlossener Saisons | letzte 20 | `SeasonPassService` (`HISTORY_MAX`) |
| Prüfintervall Saisonwechsel | 15 s | `SeasonPassService` (`ROLLOVER_CHECK_SECONDS`) |
| Höchste Pass-XP pro Aufruf | 100'000 | `SeasonPassService` (`MAX_XP_PER_CALL`) |
| Rate-Limits | Kauf 1/s, Chancen 4/s, Status 2/s, Trank 1/s, Abholen 5/s, Alle abholen 1/s, Saison-Status 2/s; Kauf-Ereignis ohne Fenster bzw. mit unbekannter ID: Nachfrage/Log höchstens 0,1/s | Dienste |
| Pass-XP pro Stufe | `100 + 4 × (Stufe - 1)`, gesamt 9'900 | `SeasonPass.xpPerTier` |
| Pass-XP pro Kampf | Sieg 50, Niederlage 15, Boss-Raid-Sieg 60 | `SeasonPass.xpPerWin/xpPerLoss`, `Battle.bossRaid.rewards.seasonPassXp` |

---

## 10. In Studio zu testen

| # | Test | Erwartet |
|---|---|---|
| 1 | Start mit allen IDs 0 | je eine Warnung pro Pass/Produkt, nichts kaufbar, `ownsPass` immer false |
| 2 | `studioTest.enabled = true`, `ownedPasses = { InventorySlots = true, CompanionSlots10 = true }` | Inventar 250 (100 + 150), Begleiter-Slots 10; erneut beitreten: weiterhin 250/10 (nicht 400) |
| 3 | Studio-Test: `RequestPurchase("LuckPotion30")` zweimal | 1. Antwort `oddsRequired` mit Chancen, 2. `simulated`; Trank 30 Min.; nochmals kaufen: 60 Min. |
| 4 | Studio-Test: `RequestPurchase("FossilsSmall")` | +1'500 Fossilien genau einmal, gespeichert |
| 5 | Echte Test-IDs, Dev-Product kaufen, Server während des Speicherns stoppen | Gutschrift genau einmal (beim nächsten Beitritt) |
| 6 | Premium kaufen, `ClaimTier("premium", 5)` zweimal | 1× Trank im Vorrat, 2. Aufruf `alreadyClaimed` |
| 7 | `SeasonPass.schedule.firstSeasonStartUnix` um 56 Tage zurück, Server neu | alte Saison abgeschlossen, offene Belohnungen gutgeschrieben, XP 0, Premium aus, Verlauf in `extra.SeasonPass.history` |
| 8 | Client feuert `ClaimTier` mit Stufe 50 ohne XP | `notReached` |
| 9 | `MonetizationService.addSeasonXp(player, 50)` | `XpGained` und `State` beim Client |
| 10 | Echte Test-ID, Inventar-Pass im Spiel kaufen | Sitzungs-Wirkung sofort; Plätze nach der Gegenprüfung (≤ 180 s) oder erst beim nächsten Beitritt (Log-Warnung "nicht bestätigt") |
| 11 | Echte Test-ID, `SignalPromptGamePassPurchaseFinished(player, id, true)` ohne `RequestPurchase` | Warnung im Log, kein Pass (Sicherheit.md D5) |
| 12 | Shop-Ausbau: Studio-Test, `RequestPurchase("ServerLuck5x")` zweimal (Chancen, dann Kauf) | Banner für alle "… hat Server-Glück ×5 gekauft!", HUD-Leiste 15:00 bei allen, Glück ×5 in der Aufschlüsselung; dritter Kauf in Folge: nach 60 Min. Restzeit `serverLuckFull` |
| 13 | Shop-Ausbau: Studio-Test, `MeteorNuke` kaufen | Banner, Meteor fällt 3 s auf die Lobby, Kamera wackelt, alle Dino-Modelle 25 s versteinert, dann normal; Käufer Max-Glück 10 Min. + Trophäe; die anderen "Nach dem Einschlag" ×2 für 5 Min.; zweiter Kauf: `nukeCooldown` (Studio: 30 s) |
| 14 | Shop-Ausbau: `Luck3x` mit echter Test-ID kaufen | Meldung "wird aktiv, sobald Roblox …", nach ≤ 15 s "ist jetzt aktiv", Glück-Pass ×3 |
| 15 | Shop-Ausbau: `RebirthSkip` kaufen, dann Rebirth | Rebirth-Fenster zeigt "Rebirth-Skip: kein Fossilien-Preis (1 übrig)", Preis 0; danach Guthaben 0 |

---

## 11. Shop-Ausbau 08.12.2026 (Robux-Angebote)

Designer-Entscheid 07.12.2026: viele Gamepässe und Direktkäufe, "unendlich Glück", Server-Glück für alle,
Meteor-Nuke. Alle Werte stehen in `src/shared/Config/Monetization.luau` (Angebote, Texte, Anzeige) und
`src/shared/Config/Luck.luau` (Faktoren, Deckel, Reihenfolge). **Alle IDs sind 0** (Platzhalter).

### 11.1 Angebote und Platzhalter-Preise (Robux)

Der Designer trägt die echte ID ins Feld `id` des Eintrags ein (`local gamepasses` bzw. `local products` in
`Config/Monetization.luau`) und gleicht `priceRobux` an den Preis im Creator Hub an (`priceRobux` ist nur Anzeige;
Roblox verlangt im Kauf-Fenster immer den Preis aus dem Creator Hub).

| Reiter | Schlüssel | Anzeige | Robux | Wirkt |
|---|---|---|---|---|
| Gamepässe | `Luck2x` | 2× Glück | 499 | dauerhaft ×2 |
| Gamepässe | `Luck3x` | 3× Glück | 999 | dauerhaft ×3 (ersetzt ×2), bestätigt |
| Gamepässe | `FastOpen` | Schnell ziehen | 249 | 1 s pro Zug |
| Gamepässe | `AutoOpen` | Auto-Ziehen | 299 | zieht weiter |
| Gamepässe | `TripleOpen` | Triple Open | 399 | 3 Karten pro Zug |
| Gamepässe | `InventorySlots` | Mehr Inventarplätze | 199 | +150 Plätze |
| Gamepässe | `CompanionSlots5/10/20` | Pet-Plätze (Welle A) | 99 / 249 / 499 | 5 / 10 / 20 Plätze, Münzen statt Glück |
| Gamepässe | `VipLounge` | VIP | 299 | Lounge |
| Gamepässe | `DoubleFossils` | Doppelte Fossilien | 349 | Kampf + Verkauf ×2, bestätigt |
| Gamepässe | `DoubleXp` | Doppelte XP | 299 | Dino-XP ×2, bestätigt |
| Gamepässe | `PlaytimeDouble` | Spielzeit-Belohnungen ×2 | 249 | Belohnungen ×2, bestätigt |
| Gamepässe | `RebirthDiscount` | Rebirth −50 % | 399 | Rebirth-Preis ×0,5, bestätigt |
| Tränke & Boosts | `LuckPotion2x15` | Glückstrank ×2 (15 Min.) | 25 | |
| Tränke & Boosts | `LuckPotion30` | Glückstrank ×2 (30 Min.) | 49 | |
| Tränke & Boosts | `LuckPotion5x15` | Glückstrank ×5 (15 Min.) | 99 | |
| Tränke & Boosts | `LuckPotion10x15` | Glückstrank ×10 (15 Min.) | 249 | |
| Tränke & Boosts | `MaxLuck10` | Max-Glück (10 Min.) | 399 | Sieg-Glück voll + ×2 |
| Tränke & Boosts | `RebirthSkip` | Rebirth ohne Fossilien | 299 | nächster Rebirth 0 Fossilien |
| Fossilien | `FossilsSmall` … `FossilsGiant` | Päckchen bis Vulkan | 49 / 249 / 499 / 999 / 1'999 | 1'500 / 8'000 / 20'000 / 45'000 / 100'000 |
| Server | `ServerLuck2x` | Server-Glück ×2 | 499 | alle im Server, 15 Min. |
| Server | `ServerLuck5x` | Server-Glück ×5 | 1'999 | alle im Server, 15 Min. |
| Server | `MeteorNuke` | Meteor-Nuke | 4'999 | siehe 11.4 |
| (Saison-Pass-Fenster) | `SeasonPassPremium` | Saison-Pass Premium | 499 | |

Wirkung eines Produkts: Feld `grant` (`kind` = `potion`, `maxLuck`, `rebirthSkip`, `serverLuck`, `meteorNuke`;
ohne `grant`: `currencyAmount` bzw. Premium). Reiter und Reihenfolge: `tab`, `order`, `Monetization.ui.tabs`.
Ei-Bündel für Robux (früher Pack-Bündel, optional im Auftrag) gibt es noch nicht: ein Gratis-Ei
(`DrawService.grantPack`) wartet und darf darum nicht in `ProcessReceipt` laufen (offen, siehe STAND).

### 11.2 Glück-Stapelung (Designer-Vorgabe: prozentual = multiplikativ)

`Luck.compute`, Reihenfolge `Luck.stacking.order`:

```
Gesamtglück = (Basis + Sieg-Glück)   -- Grundglück (Begleiter-Glück entfällt seit Welle A 08.12.2026)
              × Serie × Rebirth-Faktor F × Glück-Pass (2/3, höchster) × Gratis-Boost "2× Glück"
              × Glückstrank (höchste Stufe 2/5/10) × Max-Glück (2) × Server-Glück (höchstes: 2/5 oder
                "Nach dem Einschlag" 2) × Event
```

- Verschiedene Arten multiplizieren sich. Von **derselben** Art zählt die höchste Stufe (2×- und 3×-Pass;
  Trank ×2 und ×5; Server-Glück ×2 und ×5): sonst wäre "endlos stapeln" möglich. Jede Trank-/Server-Stufe hat
  ihren eigenen Zeitzähler, die schwächere läuft im Hintergrund weiter.
- Deckel pro Faktor: `Luck.stacking.caps` (Pass 3, Gratis-Boost 2, Trank 10, Max-Glück 2, Server 5, Event 10).
  `maxBoostProduct = 0` (aus). Gesamtglück höchstens `maxTotalLuck`. Der eigentliche Deckel pro Karte bleibt
  `rarityMaxProbability` (Secret höchstens 1 zu 1'000).
- Max-Glück: Sieg-Glück zählt als voll (`Luck.capFor(rebirths)`), dazu ×2. Es zählt **nicht** fürs Welten-Glück
  (`permanent`) und nicht für die Rebirth-Bedingung.
- Rebirth-Faktor F (`Config/Rebirth.getLuckFactor`, nicht geändert) ist ein Faktor im Produkt. Zusätzlich ist
  F das Tempo der Siege bis zum Deckel (`Luck.getEarnedLuck`). OFFEN für den Rebirth-Agenten: F wirkt dadurch vor
  dem Deckel doppelt.
- Aufschlüsselung an den Client (`Draw.LuckUpdate`): alle Faktoren einzeln, `order`, `activeBoosts`
  (laufende Boosts mit Restzeit für die HUD-Leiste).

### 11.3 Server-Glück (`Monetization.serverLuck`)

- Kauf → `Boosts.grantServerLuck` (nur aus `ProcessReceipt`): Stufe `x2`/`x5` läuft `seconds` (900) länger.
  Jede Stufe hat einen eigenen Zähler; es zählt die höchste aktive.
- Deckel: Kauf-Fenster nur, wenn Restzeit der Stufe + 15 Min. ≤ `maxQueuedSeconds` (60 Min.), sonst
  `serverLuckFull`. In der Gutschrift harter Deckel `hardMaxSeconds` (120 Min.), es wird nie abgelehnt.
- Ansage an alle (`Announcement`, Banner mit Käufer-Name), HUD-Leiste bei allen, Glück sofort neu
  (`DrawService.refreshPlayer` für alle).
- Zustand nur im Arbeitsspeicher dieses Servers: schliesst der Server, endet das Server-Glück (Text im Kauf).
  Ein Kauf auf einem anderen Server wirkt nur dort.

### 11.4 Meteor-Nuke (`Monetization.meteorNuke`)

Kein dauerhafter Verlust für andere (kein Griefing): Inventare, Parks und Kämpfe bleiben unberührt.

1. Kauf-Fenster nur, wenn kein Meteor läuft, keiner wartet und die Abklingzeit vorbei ist (`cooldownSeconds`
   600 s pro Server ab dem Einschlag; Studio-Test `studioTest.nukeCooldownSeconds` 30 s). Sonst `nukeCooldown`
   (+ `availableAt`) bzw. `nukeBusy`.
2. Gutschrift (`ProcessReceipt`): Käufer bekommt Max-Glück (`buyerMaxLuckSeconds` 600 s) und die Trophäe
   `MeteorNuke` ("Meteor-Bezwinger"). Zwei gleichzeitige Kauf-Fenster: der zweite Meteor wartet in einer Schlange
   (höchstens `queueMax` 3) und schlägt nach der Abklingzeit ein. Ist die Schlange voll, bleibt der Kauf offen
   (`NotProcessedYet`, Roblox versucht es später).
3. Einschlag: `Announcement` + `MeteorStrike` an alle. Client: Meteor fällt `fallSeconds` (3 s) auf LobbySpawn +
   `impactOffset`, Explosion, Kamera-Wackeln, Bildschirm-Blitz (nicht im Kampf, `ui.quietInBattle`), alle
   Dino-Modelle (Tag `DinoModel` in workspace) `knockdownSeconds` (25 s) versteinert/umgefallen, dann wieder normal.
4. Ab dem Einschlag: "Nach dem Einschlag" ×2 für 5 Min. für alle **ausser** dem Käufer (`afterglow`).
5. Später Beitretende lesen `GetBoosts().nuke.active` und zeigen den Rest.

### 11.5 Shop-Anzeige

- Reiter `Monetization.ui.tabs`: Gamepässe, Tränke & Boosts, Fossilien, Server (+ Packs gegen Fossilien).
  Preise aus der Config, Chancen vor jedem Kauf mit Zufall (Abschnitt 4).
- HUD-Leiste "aktive Boosts" mit Restzeit: `MenuController/BoostHud.luau`, eigenes ScreenGui DisplayOrder 14.
- Server-Ansagen: grosses Banner `ShopFxController/Banner.luau`, eigenes Band "Ansagen" 40–49 (Banner 40,
  Meteor-Blitz 41), Regel in `docs/SCHNITTSTELLEN.md`.
- Sound-Plätze (leer = stumm, IDs trägt der Designer in `Config/Sounds.luau` ein): `shopOpen`,
  `serverLuckAnnounce`, `meteorFall`, `meteorImpact`, `dinoPetrify`, `dinoRevive`, `boostStart`, `boostEnd`.

### 11.6 Roblox-Regeln: vor dem Veröffentlichen prüfen (Designer)

Kein Rechtsrat; die aktuellen Texte im Creator Hub sind massgebend.

1. **Paid Random Items:** Für alles, was mit Robux (direkt oder über die gekaufte Zweitwährung Fossilien) einen
   Zufallsinhalt kauft oder Zufallschancen verändert, müssen die Chancen vor dem Kauf sichtbar sein. Umgesetzt:
   `oddsEffects` + Server-Sperre `oddsRequired` (Abschnitt 4) für Packs, Glück-Pässe, Tränke, Max-Glück,
   Server-Glück, Meteor-Nuke, Spielzeit ×2, Saison-Pass. Prüfen: Texte verständlich, Chancen auch im Pack-Fenster.
2. **Länder mit Einschränkungen für Paid Random Items:** Roblox meldet das pro Spieler über `PolicyService`
   (`GetPolicyInfoForPlayerAsync`, Feld `ArePaidRandomItemsRestricted`). **Noch nicht eingebaut** (offen): dort
   müssten Fossilien-Käufe für Packs bzw. Packs gesperrt werden.
3. **Experience Guidelines / Fragebogen** im Creator Hub: "Paid Random Items" und Kauf-Angebote korrekt
   angeben. Den Namen "Meteor-Nuke" und den Einschlag-Effekt (Explosion, Kamera-Wackeln) gegen die
   Inhalts-Einstufung (Gewalt) prüfen; notfalls umbenennen (nur `displayName`).
4. **Developer Products:** jede Gutschrift idempotent über `ProcessReceipt` (umgesetzt). Server-Glück endet mit
   dem Server: der Kauf-Text sagt das (`texts.serverEndsNote`), damit es keine irreführende Erwartung gibt.
5. **Faire Darstellung:** Preise im Spiel = Preise im Creator Hub (`priceRobux` angleichen oder später live über
   `MarketplaceService:GetProductInfo` lesen). Keine Werbeversprechen wie "garantiert Secret".
6. **Server-weite Käufe:** Wirkung nur positiv für andere (Server-Glück, ×2 nach dem Einschlag), nur kurz Optik
   bei den Dinos. Name des Käufers in der Ansage = `DisplayName` (kein freier Text, keine Chat-Filterung nötig).
7. **Handel:** Mit Robux gekaufte Dinge (Fossilien, Dinos aus Packs) dürfen nie gegen Robux oder Geld getauscht
   werden (Handel ist nur Dino gegen Dino im selben Server).

### 11.7 Sicherheits-Checkliste (Shop-Ausbau)

Ausführlich in `docs/systeme/Sicherheit.md`, Abschnitt "Shop-Ausbau 08.12.2026".

- [x] Idempotenz: jede neue Gutschrift läuft in `Data.processReceipt` (PurchaseId gespeichert, grant wartet nie).
- [x] Server-Glück, Nachglühen und Meteor kann kein Remote auslösen; die neuen Remotes sind nur Anzeige
      (`Boosts`, `Announcement`, `MeteorStrike`) und Abfrage (`GetBoosts`, 2/s).
- [x] Nuke-Abklingzeit, Schlange und Server-Glück-Deckel prüft der Server (`RequestPurchase` und Gutschrift).
- [x] Neue Gamepässe nur mit bestätigtem Besitz (`needsConfirmation`, `ownsPassConfirmed`).
- [x] Max-Glück zählt nicht für Welten und Rebirth-Bedingung.
- [ ] STUDIO-TEST: zwei Käufe gleichzeitig (Server-Glück, Meteor), Server-Neustart mit offenem Kauf.
