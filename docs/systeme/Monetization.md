# Robux und Saison-Pass (Agent 20)

Dienste:

| Datei | Inhalt |
|---|---|
| `src/server/Services/MonetizationService/init.luau` | Gamepass-Besitz, Wirkungen, **einziger** `ProcessReceipt`-Handler, Kauf-Anfragen, Chancen-Anzeige, Glückstrank benutzen |
| `src/server/Services/MonetizationService/Odds.luau` | Chancen-Tabellen für die Anzeige vor dem Kauf (rechnet über `Luck.rarityProbabilities`) |
| `src/server/Services/MonetizationService/Signal.luau` | kleines Signal für `PassChanged` / `OwnershipLoaded` |
| `src/server/Services/SeasonPassService/init.luau` | Saison, Pass-XP, Stufen, Belohnungen abholen, Premium, Saisonwechsel |
| `src/shared/Config/Monetization.luau` | Gamepasses, Dev-Products, IDs, Preise, Dienst-Einstellungen, Studio-Testmodus |
| `src/shared/Config/SeasonPass.luau` | Stufen, XP, Belohnungen, Saison-Kalender |

**Stand:** Von Hand geschrieben und gegengelesen, **nicht in Studio gelaufen** (kein Luau-Compiler vorhanden).
Abgeglichen mit dem Code am 07.12.2026 (Fehler-Runde Teil A): Kauf-Fenster `promptedAt` (Agent 35),
Gegenprüfung nach dem Kauf und bestätigter Besitz für Plätze, neue Inventar- und Saison-Pass-Werte.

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
| `Luck2x` | 2× Glück | Glück × `Luck.gamepassMultiplier` (2) | DrawService (`ownsPass`) | 499 |
| `InventorySlots` | Mehr Inventarplätze | +`Draw.inventory.gamepassExtraSlots` (150; Basis `startSlots` 100, also 250) | **MonetizationService** (`setInventorySlots`, nur bei bestätigtem Besitz) | 199 |
| `VipLounge` | VIP-Lounge | Zugang zur Lounge | Lobby über `MonetizationService.hasVip(player)` | 299 |
| `TripleOpen` | Triple Open | 3 Karten pro Zug | DrawService (`ownsPass`) | 399 |
| `AutoOpen` | Auto Open | zieht automatisch weiter | DrawService (`ownsPass`) | 299 |
| `FastOpen` | Fast Open | 1 s statt 3 s pro Zug | DrawService (`ownsPass`) | 249 |
| `CompanionSlots5` | 5 Begleiter-Slots | insgesamt 5 Slots | **MonetizationService** (`setCompanionSlots`) und CompanionService (`ownsPassConfirmed`), nur bei bestätigtem Besitz | 99 |
| `CompanionSlots10` | 10 Begleiter-Slots | insgesamt 10 Slots | **MonetizationService** | 249 |
| `CompanionSlots20` | 20 Begleiter-Slots | insgesamt 20 Slots | **MonetizationService** | 499 |

Begleiter-Slots: die **höchste** besessene Stufe zählt (nicht addiert), ohne Pass 3 (`Companions.freeSlots`).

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
| `LuckPotion30` | Glückstrank (30 Min.) | `Data.addPotionTime(player, "LuckPotion", 1800)`: Glück × `Luck.potion.multiplier` (2). Läuft ein Trank, wird die Zeit **angehängt**. | 49 |
| `FossilsSmall` | Fossilien-Päckchen | +1'500 Fossilien | 49 |
| `FossilsMedium` | Fossilien-Kiste | +8'000 Fossilien | 249 |
| `FossilsLarge` | Fossilien-Truhe | +20'000 Fossilien | 499 |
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
| `LuckPotion30` | `luckPotion` | Chancen jetzt und mit Trank (läuft schon ein Trank: Hinweis "verlängert nur") |
| `TripleOpen`, `AutoOpen`, `FastOpen` | `moreDraws` | gleiche Chancen; mehr/schnellere Karten mit genau diesen Chancen |
| `CompanionSlots5/10/20` | `companions` | gleiche Chancen + Glück pro Begleiter-Seltenheit |
| `FossilsSmall/Medium/Large` | `packs` | Chancen pro Karte in jedem Pack (Zweitwährung kauft Packs) |
| `SeasonPassPremium` | `seasonPass` | Pack-Chancen + Chancen mit Glückstrank (Premium-Belohnungen) |
| `InventorySlots`, `VipLounge` | – | kein Zufall |

Jede Anzeige enthält zusätzlich die **reinen Basis-Chancen** (Glück 1), die Chancen mit dem **aktuellen Glück**
des Spielers und die **festen Varianten-Chancen** (Glück verändert sie nie).

**Durchsetzung durch den Server:** `RequestPurchase` öffnet das Kauf-Fenster für diese Angebote erst, wenn dem
Spieler die Chancen in den letzten 600 s (`oddsConfirmWindowSeconds`) geschickt wurden (über
`GetOddsForPurchase` oder die Antwort `oddsRequired`). Sonst antwortet es mit `code = "oddsRequired"` und den
Chancen; die UI zeigt sie und fragt dann erneut.

Berechnung: immer über `Luck.rarityProbabilities(totalLuck, extraMultiplier)` (Formel gehört Agent 15).
Aktuelles Glück: `DrawService.getTotalLuck(player)`, falls vorhanden; sonst Ersatzrechnung mit `Luck.compute`
(ohne Begleiter). Mit dem Kauf: aktuelles Glück × Faktor des Effekts (2× Glück bzw. Trank), weil beide in der
Formel Multiplikatoren sind.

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
| 10 | 1'180 | 24 | 40 Fossilien | Kleines Pack (als 250 Fossilien) |
| 12 | 1'464 | 30 | – | +10 Inventarplätze |
| 15 | 1'920 | 39 | 40 Fossilien | 2× Glückstrank |
| 20 | 2'760 | 56 | 60 Fossilien | 2× Kleines Pack (als 500 Fossilien) |
| 24 | 3'504 | 71 | – | +10 Inventarplätze |
| 25 | 3'700 | 74 | 1× Glückstrank | Grosses Pack (als 1'200 Fossilien) |
| 30 | 4'740 | 95 | 60 Fossilien | 3× Glückstrank |
| 35 | 5'880 | 118 | 80 Fossilien | Grosses Pack (als 1'200 Fossilien) |
| 36 | 6'120 | 123 | – | +10 Inventarplätze |
| 40 | 7'120 | 143 | 80 Fossilien | 2× Grosses Pack (als 2'400 Fossilien) |
| 45 | 8'460 | 170 | 100 Fossilien | 5× Glückstrank |
| 50 | 9'900 | 198 | Trophäe `SeasonFree_<Saison>` | Mega-Pack (als 5'000 Fossilien) |

Summe Gratis: 485 Fossilien, 1 Trank, 1 Trophäe. Summe Premium (zusätzlich): 2'775 + 10'550 = 13'325
Fossilien, 11 Tränke, +30 Inventarplätze. Premium-Spieler holen beide Spuren ab.

fast-paced 07.12.2026: Die Pack-Preise sind gesunken (250 / 1'200 / 5'000 statt 600 / 2'500 / 10'000). Die
Gutschrift folgt automatisch dem Preis (`SeasonPassService`, `packCurrency`). In Packs gerechnet bleibt die
Premium-Spur gleich viel wert, in Fossilien sinkt sie von 24'575 auf 13'325 (vorher 2'775 + 21'800). Offen
(Designer): Pack-Belohnungen höher ansetzen oder echte Packs vergeben (`DrawService.grantPack`).

Belohnungs-Typen:

| Typ | Vergabe |
|---|---|
| `Currency` | `Data.addCurrency` |
| `LuckPotion` | `Data.addPotionStock(player, "LuckPotion", count)` → Vorrat; der Spieler aktiviert ihn über `Monetization.UsePotion` |
| `Pack` | Gutschrift des Pack-Preises in Fossilien (`packRewardMode = "Currency"`), weil es keinen Vertrag gibt, mit dem das Ziehen ein Gratis-Pack vergibt |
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
| `RequestPurchase` | RemoteFunction | Client → Server | `key: string` | `code`: `prompted`, `simulated`, `oddsRequired` (+ `odds`), `alreadyOwned`, `notConfigured`, `unknownKey`, `notLoaded`, `notReady`, `promptFailed`, `rateLimited`, `invalidArgument`. Öffnet nur das Roblox-Kauf-Fenster. |
| `GetOddsForPurchase` | RemoteFunction | Client → Server | `key: string` | `odds` (siehe unten) oder `code = "noRandomness"` |
| `GetStatus` | RemoteFunction | Client → Server | – | `status` (siehe unten) |
| `UsePotion` | RemoteFunction | Client → Server | – | Glückstrank aus dem Vorrat aktivieren. `expiresAt`, `serverTime` bzw. `noStock` |
| `StatusChanged` | RemoteEvent | Server → Client | `status` | nach Kauf, Trank, Premium-Änderung, Beitritt |
| `PurchaseResult` | RemoteEvent | Server → Client | `{ key, kind = "gamepass"/"product", success, message }` | Kauf abgeschlossen oder abgebrochen |

`status = { ready, serverTime, gamepasses = { {key, displayName, description, priceRobux, owned, available, showsOdds} }, products = { {key, displayName, description, priceRobux, currencyAmount?, available, showsOdds, owned?} }, vip, seasonPassPremium, luckPotion = {id, expiresAt, stock, active, durationSeconds, multiplier}, currencyName }`

`odds = { key, displayName, effect, note, currentLuck, base, current, withPurchase? = {luck, rarities}, packs? = { {id, displayName, cardCount, priceCurrency, luckMultiplier, rarities} }, variants, companionLuck?, portalNote }`,
jede Chancen-Liste = `{ {id, displayName, probability (0..1), oneIn} }` von häufig nach selten.

### System `SeasonPass`

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `GetState` | RemoteFunction | Client → Server | – | `state` |
| `ClaimTier` | RemoteFunction | Client → Server | `track: "free"/"premium"`, `tier: number` | `code`: `ok`, `notReached`, `noReward`, `notPremium`, `alreadyClaimed`, `limitReached`, `grantFailed`, …; `reward` |
| `ClaimAll` | RemoteFunction | Client → Server | – | `claimed = { {track, tier, reward} }` |
| `State` | RemoteEvent | Server → Client | `state` | nach jeder Änderung am Pass |
| `XpGained` | RemoteEvent | Server → Client | `{ amount, xp, tier, previousTier }` | nach `addSeasonXp` (für "Stufe erreicht!") |

`state = { season = {id, index, displayName, startsAt, endsAt}, serverTime, xp, tier, tierCount, xpIntoTier, xpForNextTier, premium, premiumOffer = {key, priceRobux, displayName, available}, claimedFree, claimedPremium, claimable = {free, premium}, tiers = { {tier, totalXp, free = reward?, premium = reward?} }, xpPerWin }`,
`reward = { type, amount?, count?, packId?, slots?, trophyId?, currencyAmount?, text }`.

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

1. **Echte IDs** in `Config/Monetization.luau` (alle 9 Gamepasses, 5 Dev-Products), nach dem Anlegen im
   Creator Hub. Bis dahin: nicht kaufbar, Warnung im Log.
2. **Preise** im Creator Hub festlegen und `priceRobux` (nur Anzeige) angleichen.
3. **Saisonstart** `SeasonPass.schedule.firstSeasonStartUnix` (Standard 01.12.2026 UTC) – nach dem Start nie
   mehr ändern, ebenso `seasonLengthDays` und `idPrefix`.
4. Optional Saison-Namen in `SeasonPass.seasonDisplayNames`.
5. Entscheiden: Premium pro Saison (Dev-Product, Standard) oder einmalig (Gamepass).
6. `studioTest.enabled` vor dem Veröffentlichen auf `false` lassen (wirkt ohnehin nur in Studio).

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
| Pack-Belohnung | als Fossilien in Höhe des Pack-Preises | `SeasonPass.packRewardMode` |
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
