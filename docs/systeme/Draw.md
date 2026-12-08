# Ziehen (DrawService, Agent 15)

Dateien:

| Datei | Inhalt |
|---|---|
| `src/server/Services/DrawService/init.luau` | Ziehen, Glück, Auto Open, Packs, Chancen-Anzeige |
| `src/server/Services/DrawService/Announcer.luau` | Warteschlange der Server-Ansagen |
| `src/shared/Config/Luck.luau` | Glück-Formel, Werte, Zahlen-Formatierung (Client und Server) |
| `src/shared/Config/Draw.luau` | Cooldowns, Triple/Auto/Fast Open, Ansagen, Texte, Inventar-Werte |
| `src/shared/Config/Packs.luau` | Packs (Preise kommen aus `Economy.packs`) |
| `src/shared/Config/Variants.luau` | Varianten-Chancen (fest, ein einziger Wurf) |
| `src/shared/Config/Portals.luau` | Kartenpools (`dinoIds`, alle Seltenheiten inkl. Mythisch/Secret) |

Der Server entscheidet alles. Der Client schickt nur Wünsche und zeigt an.

---

## 1. Ablauf eines Zugs

1. Client: `Draw.RequestDraw:FireServer("Kreide")`.
2. Server: Anfragen-Limit (`Draw.requestsPerSecond` = 5/s), Portal gültig, Profil geladen.
3. Gamepässe (`MonetizationService.ownsPass`, in `pcall`, Standard `false`, 30 s zwischengespeichert)
   und Begleiter-Glück (`CompanionService.getLuckBonus`, seit Welle A 08.12.2026 immer 0: Pets geben nur Münzen) holen. Hier darf gewartet werden.
4. **Ab hier ohne Warten (unteilbar):**
   - Cooldown: erlaubt, wenn `jetzt >= nextDrawAt - 0.15 s`. Danach
     `nextDrawAt = max(jetzt, nextDrawAt) + Cooldown` (3 s, mit Fast Open 1 s). Weil der Plan immer
     um einen vollen Cooldown weiterrückt, kann die Toleranz nicht wiederholt ausgenutzt werden.
   - Freie Plätze: 0 frei → kein Zug, Hinweis `inventoryFull`. Triple Open mit weniger als 3 freien
     Plätzen → so viele Karten wie Platz haben, Hinweis `partialDraw` (`Draw.allowPartialDraw`).
   - Gesamtglück berechnen → für jede Karte: Seltenheit würfeln (mit Glück) → Dino gleichverteilt aus
     dem Pool dieser Seltenheit im Portal → Variante unabhängig würfeln (feste Chancen, kein Glück).
     Zufall: ein `Random.new()` des Servers.
   - `Data.addDinos` (alles oder nichts), `stats.totalDraws` erhöhen.
5. Ergebnis `Draw.Result` an den Spieler, Ansage bei Legendär und seltener, bei Episch und seltener
   sofort `task.spawn(Data.saveNow)` (Verbindungsabbruch/Absturz → Karte bleibt).

Pools: echte Dinos aus `Portals.dinoIds` mit Seltenheit aus `Data/DinoStats`, auch Mythisch/Secret
(Fantasy-Dinos, `fantasyDinoIds` und `Data.getFantasyPool` sind seit Fehler-Runde C entfernt, `docs/ABGLEICH.md` V4).
Ist der Pool einer Seltenheit leer, fällt der Zug auf die nächsthäufigere Seltenheit zurück; die
Chancen-Anzeige rechnet das ehrlich mit ein. Aktuell sind alle Pools gefüllt
(Trias 5/4/3/2/1/2/1, Jura 10/8/6/4/3/3/1, Kreide 16/13/11/8/6/3/1 für Common…Secret).

### Auto Open

- `Draw.SetAutoOpen:FireServer(true, "Jura")` startet, `(false)` stoppt. Braucht Gamepass `AutoOpen`.
- Der Server zieht in einer eigenen Schleife weiter (gleicher Cooldown-Plan wie manuelle Züge, beide
  teilen sich `nextDrawAt` – zusammen nie schneller als erlaubt).
- Stopp mit Hinweis (`Draw.AutoOpenState.reason`): Inventar voll (`autoStoppedFull`), Gamepass weg
  (`autoStoppedPass`), Fehler (`autoStoppedError`). Stopp ohne Hinweis: Spieler stoppt, verlässt das
  Spiel (`PlayerRemoving`), Profil wird freigegeben (`ProfileReleasing`).
- Jeder Start/Stopp erhöht einen Token; alte Schleifen beenden sich. Ein Zug prüft den Token im
  unteilbaren Teil, darum zieht eine gestoppte Schleife nie noch eine Karte.

### Packs (Welle B 08.12.2026: Münzen-Packs Stufe 1–7 und Spezial-Packs)

- Zwei Arten, alle Werte in `Economy.packs` (Texte, Reihenfolge, Hebel in `Config/Packs.luau`):
  - **Münzen-Packs** `CoinPack1` … `CoinPack7` (`currency = "Coins"`, `tier` 1–7): Pool = alle Etappen von
    Trias I bis `maxStage` (je Stufe weiter: Trias III, Jura II, Kreide I, Kreide III, Eiszeit I, Eiszeit II,
    Eiszeit III). Der Pool hängt an der Stufe, NICHT an den eigenen Etappen: Packs sind die Abkürzung zu Arten
    späterer Etappen (gebremst durch Preis und Münzen-Reset beim Rebirth). Hebel `Packs.requireStageUnlocked`
    (Standard `false`): `true` sperrt eine Stufe, bis ihre `maxStage` im Durchgang offen ist (`portalLocked`).
    `portalId` wird ignoriert.
  - **Spezial-Packs** `SmallPack` / `BigPack` / `MegaPack` (`currency = "Fossils"`): Etappe frei wählbar
    (`portalChoice`), nur offene Etappen. Fossilien überleben den Rebirth.
- `Draw.BuyPack:FireServer("CoinPack3")` bzw. `Draw.BuyPack:FireServer("BigPack", "Kreide_2")`.
- Glücksfaktor (`luckMultiplier`) multipliziert das eigene Gesamtglück, wirkt NUR auf die Seltenheit.
  Deckel-Faktor (`capMultiplier`) hebt den Deckel von Legendär, Mythisch und Secret (`Economy.packCapRarities`)
  für dieses Pack (`Packs.rarityProbabilities`). Grund: Mythisch und Secret liegen ab etwa 30'000–40'000 Glück
  am Deckel, späte Durchgänge haben so viel Glück schon; erst der höhere Deckel macht höhere Stufen besser.
- Kauf unteilbar über `Data.exchange({ spendCoins = Preis, add = Karten, reason = "pack" })` (Münzen-Packs) bzw.
  `Data.exchange({ spend = Preis, add = Karten })` (Spezial-Packs). Nicht genug Platz für ALLE
  Karten (`packFull`) oder zu wenig Währung (`insufficientFunds`) → nichts passiert.
- Jedes geöffnete Pack (gekauft und geschenkt) zählt `stats.packsOpened` +1 (Bestenliste „Meiste geöffnete Packs“).
  `stats.totalDraws` zählt die Karten. Packs zählen NICHT als Glücks-Zug.
- Höchstens ein Kauf pro `Packs.purchaseCooldownSeconds` (1,5 s). Nach jedem Kauf wird gespeichert.
- `DrawService.grantPack(player, packId, portalId?)`: Gratis-Pack (z. B. Belohnungen), gleiche Regeln
  ohne Kosten.

### Server-Ansagen

- Ab Seltenheiten mit `Rarities.serverAnnouncement` (Legendär, Mythisch, Secret).
- Text: `Rarities.announceTemplate` → «Anna hat einen MYTHISCHEN Meteor-Rex gezogen!»
  (mit Variante: «… LEGENDÄREN Gold-Spinosaurus …»).
- **Secret** geht sofort an alle, mit `secret = true`, `stopMusic = true`, `rainbowBeam = true`
  (ganzer Server: Regenbogenstrahl, Musik stoppt). `userId` sagt, bei wem der Strahl steht.
- Alle anderen: Warteschlange, höchstens eine Ansage alle 2,5 s, seltenere zuerst.
  Ab 4 wartenden (oder über 12) werden alle wartenden Legendären zu einer Ansage gebündelt:
  «5 LEGENDÄRE Züge: Anna (Tyrannosaurus rex), Ben (Spinosaurus), … und 1 weitere!».
  Mythische werden nie gebündelt.
- Die UI soll Ansagen gestapelt am Rand zeigen (`displaySeconds` = 6), nie über dem Kampf.

---

## 2. Remotes (System `Draw`)

| Name | Art | Richtung | Parameter / Inhalt |
|---|---|---|---|
| `RequestDraw` | Event | Client → Server | `portalId: string` (`"Trias"`, `"Jura"`, `"Kreide"`) |
| `SetAutoOpen` | Event | Client → Server | `enabled: boolean`, `portalId: string?` (nötig bei `true`; bei laufendem Auto Open wechselt es das Portal) |
| `BuyPack` | Event | Client → Server | `packId: string`, `portalId: string?` (nur Spezial-Packs; bei Münzen-Packs ignoriert, Welle B 08.12.2026) |
| `Result` | Event | Server → Client | siehe unten |
| `Notice` | Event | Server → Client | `{ code, message, values? }` – Hinweistext auf Deutsch |
| `AutoOpenState` | Event | Server → Client | `{ enabled, portal?, reason?, message? }` |
| `State` | Event | Server → Client | `{ hasTripleOpen, hasFastOpen, hasAutoOpen, hasLuck2x, cardsPerDraw, cooldownSeconds, nextDrawIn, autoOpen, autoPortal?, freeSlots }` (beim Laden, nach Gamepass-Kauf) |
| `LuckUpdate` | Event | Server → Client | Glück-Aufschlüsselung (siehe unten), wenn sich etwas ändert (Prüfung alle 2 s und nach Kampf/Trank/Begleiter) |
| `Announcement` | Event | Server → alle | siehe unten |
| `GetOdds` | Function | Client → Server | `portalId` → Chancen-Tabelle (siehe unten) oder `nil` |
| `GetPacks` | Function | Client → Server | `portalId?` → Shop-Liste aller Packs (Abschnitt 6, Welle B 08.12.2026) oder `nil` |
| `GetLuck` | Function | Client → Server | → Glück-Aufschlüsselung |
| `GetState` | Function | Client → Server | → wie `State` |

Alle Anfragen sind pro Spieler begrenzt (`Net.rateLimit`): Ziehen 5/s, Auto Open 2/s, Pack 2/s,
Abfragen 4/s. Jeder Parameter wird geprüft (Typ, gültige ID).

### `Result`

```lua
{
  source = "Draw" | "Auto" | "Pack" | "PackReward",
  portal = "Kreide", packId = "BigPack"?,
  -- Welle B 08.12.2026: bei Münzen-Packs portal = nil und stage = nil (Pool aus mehreren Welten)
  packName?, packTier?, packCurrency?,   -- "Coins" | "Fossils" (nur bei Packs)
  cards = { {
    uid, dinoId, name,
    rarity, rarityName, rarityOrder, color, sizeLabel,   -- Seltenheit -> Animation
    variant, variantName,                                -- Varianten-Effekt obendrauf
    isNewEntry,    -- Kombination Dino+Variante neu im Lexikon
    isNewSpecies,  -- Art überhaupt neu im Lexikon
    announced,     -- es gibt eine Server-Ansage
    portal,        -- Welle B 08.12.2026: Heim-Welt der Art (für die Karte, auch bei Münzen-Packs)
  }, ... },
  luck, luckText, luckMultiplier,   -- Glück beim Zug (Pack-Faktor separat)
  cooldownSeconds, nextDrawIn,      -- für die Lade-Anzeige des Portals
  freeSlots, wanted,                -- wanted > #cards = Inventar war fast voll
}
```

### `Notice`-Codes

`cooldown` (`values.retryIn`), `inventoryFull` / `partialDraw` (`values.actions = "sell,buySlots"`:
Buttons «Verkaufen» und «Plätze kaufen» anbieten), `invalidPortal`, `notLoaded`, `noAutoPass`,
`invalidPack`, `insufficientFunds` (`values.currency` Anzeigename, `values.currencyId` = `"Coins"`/`"Fossils"`,
`values.price`), `packFull` (`values.count`), `tooFast`, `failed`, `portalLocked` (Rebirth/Welten 07.12.2026,
`values.portal`, `values.luck`: Portal noch gesperrt). Texte in `Draw.messages`.

**Welten-Sperre (07.12.2026):** Ziehen, Auto Open und Packs mit Portalwahl gehen nur an offenen Portalen
(`Config/Worlds.luau`, Profilfeld `worlds.unlocked`). Geprüft vor dem Warten und noch einmal im unteilbaren Teil.
Packs ohne Portalwahl und Gratis-Packs ziehen nur aus offenen Portalen. Regeln: `docs/systeme/Rebirth.md`.

### `Announcement`

```lua
{
  kind = "single" | "bundle", text,
  rarity, rarityName, rarityAnnounceName, rarityOrder, color,
  secret, stopMusic, rainbowBeam, displaySeconds,
  -- single:
  userId, playerName, displayName, dinoId, dinoName, variant, variantName,
  -- bundle:
  count, entries = { { userId, displayName, dinoId, dinoName, variant }, ... (höchstens 10) },
}
```

### Glück-Aufschlüsselung (`LuckUpdate`, `GetLuck`, `DrawService.getLuckBreakdown`)

```lua
{
  loaded,
  base,             -- Basisglück (1)
  wins, luckWins, luckPerWin, earnedCap,   -- Glück aus Siegen (= luckWins × luckPerWin, Deckel)
  companions,       -- Begleiter-Glück: seit Welle A 08.12.2026 immer 0 (Pets geben nur Münzen, Luck.compute ignoriert es)
  additive,         -- base + wins + companions (Grundglück)
  streak, streakCount, nextStreakWins?, nextStreakMultiplier?,  -- Serien-Multiplikator
  gamepass, gamepassKey, hasLuckPass,      -- Faktor des höchsten Glück-Passes (1/2/3)
  playtimeBoost, luckBoostActive, luckBoostExpiresAt,          -- Gratis-Boost "2× Glück" (eigener Faktor)
  potion, potionId, potionActive, potionExpiresAt,             -- höchste Trank-Stufe (Server-Unixzeit)
  maxLuck, maxLuckActive, maxLuckExpiresAt,                    -- Max-Glück (08.12.2026)
  server, serverSource, serverExpiresAt,                       -- Server-Glück / "afterglow" (08.12.2026)
  boostProduct, boostCapped, earnedReal, order,                -- Produkt aller Faktoren, Reihenfolge
  activeBoosts,                            -- { {id, label, multiplier, multiplierText, expiresAt} } für die HUD-Leiste
  event, activeEvents,                     -- Event-Multiplikator (Haken)
  total, totalText,                        -- Gesamtglück, z. B. "2'022"
  -- Rebirth 07.12.2026:
  rebirths, rebirth, rebirthText,          -- Anzahl Rebirths, Faktor F (Tempo der Siege und Faktor im Produkt)
  companionsRaw,                           -- Begleiter-Glück (gedeckelt, ohne Faktor)
  permanent,                               -- Welten-Glück = (base + Siege + Begleiter) × F, ohne Boosts
  capReached,                              -- Siegglück am Deckel Luck.capFor(r)
}
```

### Chancen (`GetOdds`, Roblox-Regel: Chancen vor dem Kauf sichtbar)

```lua
{
  portal, portalName, luck, luckText, currency, note,
  rarities = { { id, name, order, color,
                 base = Odds, current = Odds,                -- ohne / mit eigenem Glück
                 perDinoBase = Odds, perDinoCurrent = Odds,  -- ein bestimmter Dino
                 dinos = { { id, name }, ... } }, ... },     -- Common..Secret
  variants = { { id, name, order, probability, oneIn, text, percent }, ... },  -- fest
  packs = { PackEntry, ... },   -- alle 10 Packs, Felder wie in GetPacks (Abschnitt 6), ohne canAfford/locked
}
-- Odds = { probability, oneIn, text = "1 zu 150 Mio.", percent = "0,00000067 %" }
```

Die Texte erzeugt `Config/Luck.luau` (`formatOneIn`, `formatPercent`, `formatLuck`,
`formatInteger`, `formatLarge`, `formatMultiplier`). Die UI soll dieselben Funktionen benutzen,
damit Zahlen überall gleich aussehen: Apostroph als Tausendertrennung, Dezimalkomma, ab einer
Million «Mio.», ab einer Milliarde «Mrd.» («1 zu 300'000», «1 zu 1,25 Mio.», «1 zu 3 Mrd.»).

### Funktionen für andere Dienste

| Funktion | Zweck |
|---|---|
| `DrawService.getTotalLuck(player): number` | Gesamtglück (kann kurz warten: Gamepass-Abfrage) |
| `DrawService.getLuckBreakdown(player)` | Aufschlüsselung wie oben |
| `DrawService.getOdds(player, portalId)` | Chancen-Tabelle wie `GetOdds` |
| `DrawService.grantPack(player, packId, portalId?)` | Gratis-Pack, `(ok, code)` |
| `DrawService.getPacks(player, portalId?)` | Shop-Liste wie `GetPacks` (Welle B 08.12.2026) |
| `DrawService.setEventActive(eventId, active)` | Event-Glück an/aus (`Luck.eventMultipliers[eventId]`) |
| `DrawService.stopAutoOpen(player)`, `isAutoOpenRunning(player)` | Auto Open von aussen stoppen |
| `DrawService.getDinoName(dinoId)` | Anzeigename (Dino, Hybrid) |
| `DrawService.isPortalUnlocked(player, portalId)` | Portal für diesen Spieler offen? (Rebirth/Welten) |
| `DrawService.isDrawing(player)` | `true`, solange ein Zug läuft oder vor höchstens 2 s lief (RebirthService lehnt dann ab) |
| `DrawService.refreshPlayer(player)` | Glück-Aufschlüsselung neu senden (nach Rebirth) |

---

## 3. Glück-Formel

Stand fast-paced 07.12.2026 (Designer-Entscheid, Begründung und Simulation in `docs/balancing.md` 15).
Shop-Ausbau 08.12.2026 (Designer-Vorgabe): alle Faktoren werden **multipliziert** (Reihenfolge `Luck.stacking.order`,
Deckel `Luck.stacking.caps`; von derselben Art zählt die höchste Stufe). Details `docs/systeme/Monetization.md` 11.2.

```
Gesamtglück G = (1 + Glücks-Siege × 50 × F [max. Luck.capFor(Rebirths) = 1'500 bei 0 Rebirths] + Begleiter-Glück)
                × Serie (3 Siege ×1,2 · 5 ×1,5 · 10 ×2 · 20 ×3)
                × Rebirth-Faktor F
                × Glück-Pass (2× oder 3×, höchster) × Gratis-Boost "2× Glück" (×2, stapelt mit dem Pass)
                × Glückstrank (höchste aktive Stufe ×2 / ×5 / ×10) × Max-Glück (×2; Siege zählen dann als voll)
                × Server-Glück (×2 / ×5 oder "Nach dem Einschlag" ×2) × Event
                (höchstens 1'000'000)

Für jede Seltenheit ausser Common:
    p = min( G ^ e / N ,  Deckel )
Common = 1 − Summe
```

| Seltenheit | Basis 1 zu N | Exponent e | Deckel | vorher (bis 07.12.2026) |
|---|---|---|---|---|
| Gewöhnlich | Rest (72,98 %) | – | – (immer ≥ 38,2 %) | Rest (88,98 %) |
| Ungewöhnlich | 5 | 0,5 | 30 % | 10 / 0,5 / 30 % |
| Selten | 20 | 0,6 | 25 % | 100 / 0,6 / 25 % |
| Episch | 50 | 0,7 | 5 % (1 zu 20) | 5'000 / 0,7 / 10 % |
| Legendär | 5'000 | 1 | 0,7 % (1 zu 143) | 300'000 / 0,72 / 2 % |
| Mythisch | 3 Mio. | 1 | 1 % | 300 Mio. / 0,8 / 0,1 % |
| Secret | 150 Mio. | 1 | 0,1 % | 3 Mrd. / 0,7 / 0,01 % |

Warum so:
- Legendär, Mythisch und Secret haben Exponent 1: **doppeltes Glück = doppelte Chance** (bis zum Deckel). Das ist
  für Spieler lesbar, und der 2×-Glück-Gamepass hält genau, was er verspricht.
- Episch und Legendär erreichen ihre Deckel schon mit dem ersten Sieg (Glück 51). Ab dann bestimmen die Deckel, wie
  oft sie fallen (Episch etwa jede Minute, Legendär etwa alle 7 Min. Dauerziehen). Vor dem ersten Sieg: 1 zu 50 und
  1 zu 5'000. Darum lohnt sich der erste Kampf sofort.
- Mythisch und Secret bleiben glücksabhängig: Mit dem Glück-Deckel (1'500) plus Begleitern steigen sie bis etwa
  1 zu 1'500 bzw. 1 zu 75'000 pro Karte.
- Die Deckel summieren sich auf 0,618 < 1: **die Summe ist nie > 1**, Common bleibt mindestens 38,2 %, nichts wird
  umskaliert. Zusätzliche Sicherung `maxNonCommonShare = 0,9`.
- Alle Eingaben werden gegen NaN/±∞/negativ abgesichert (`Luck.finite`, `math.clamp`).
- Glück wirkt **nur** auf die Seltenheit. `Variants.pick` nimmt keinen Glück-Parameter.
- Der Deckel für erspieltes Glück wird immer über `Luck.capFor(rebirths)` gelesen (Haken für ein späteres
  Rebirth-System: jeder Rebirth +1'500, `Luck.capPerRebirth`). Die Anzeige (`earnedCap`) zeigt `capFor(0)`.

### Erwartete Züge bis zum ersten Treffer

Erwartung bei Wahrscheinlichkeit p pro Karte: 1/p Karten. Zeit = reine Zieh-Zeit bei Dauerziehen
(ohne Verkaufs-Pausen).

Spielertypen:
- **Neu**: 0 Siege, keine Serie, keine Begleiter, keine Pässe. G = 1. 1 Karte / 3 s = 1'200 Karten/Std.
- **Nach dem ersten Sieg**: G = 51. 1'200 Karten/Std.
- **Kurz, Tag 30** (30 Min./Tag, Simulation): Glück-Deckel 1'500 + Begleiter ca. 536, G ≈ 2'037. 1'200 Karten/Std.
- **Zahlend**: Deckel 1'500 + Begleiter 1'000, 2× Glück, Trank, Triple + Fast Open, ohne Serie.
  G = 2'501 × 2 × 2 = **10'004**. 3 Karten/s = 10'800 Karten/Std.

| Seltenheit | Neu: Chance | Neu: Zeit | 1 Sieg: Chance | 1 Sieg: Zeit | Kurz Tag 30: Chance | Kurz Tag 30: Zeit | Zahlend: Chance | Zahlend: Zeit |
|---|---|---|---|---|---|---|---|---|
| Ungewöhnlich | 1 zu 5 | sofort | 1 zu 3,3 | sofort | 1 zu 3,3 | sofort | 1 zu 3,3 | sofort |
| Selten | 1 zu 20 | 1 Min. | 1 zu 4 | sofort | 1 zu 4 | sofort | 1 zu 4 | sofort |
| Episch | 1 zu 50 | 2,5 Min. | 1 zu 20 | 1 Min. | 1 zu 20 | 1 Min. | 1 zu 20 | 7 s |
| Legendär | 1 zu 5'000 | 4,2 Std. | 1 zu 143 | 7 Min. | 1 zu 143 | 7 Min. | 1 zu 143 | 48 s |
| Mythisch | 1 zu 3 Mio. | 2'500 Std. | 1 zu 58'824 | 49 Std. | 1 zu 1'473 | 1,2 Std. | 1 zu 300 | 1,7 Min. |
| Secret | 1 zu 150 Mio. | 125'000 Std. | 1 zu 2,94 Mio. | 2'451 Std. | 1 zu 73'638 | 61 Std. | 1 zu 14'994 | 1,4 Std. |

Lesart: Episch und Legendär gibt es ab dem ersten Sieg regelmässig. Mythisch ist ein Ziel für die ersten Tage
(Kurz-Spieler im Median nach 2,7 Std. Spielzeit, mit Trank und Gratis-Boost aus den Spielzeit-Belohnungen), Secret
eines für die ersten Monate (Median 36,8 Std.). Ein zahlender Spieler mit allen Zieh- und Glücks-Pässen kommt etwa
40-mal schneller an Secret (Designer-Hinweis in `docs/balancing.md` 15.4). Die Tabelle von vor fast-paced steht in der
Git-Geschichte.

Geprüft mit einem Python-Skript (Nachrechnung der Formel, Sweep über G = 1 … 10⁹ inklusive NaN,
±∞ und negativ, Monte-Carlo mit je 10 Mio. Würfen bei G = 24'132, 965'280 und 10⁹, Varianten mit
10 Mio. Würfen): Summe immer genau 1, alle Chancen in [0, 1], Chance auf «mindestens Seltenheit X»
steigt mit dem Glück für jede Stufe, alle Häufigkeiten innerhalb 2,1 Standardabweichungen.

---

## 4. Gesetzte Standardwerte (alle OFFEN, zentral änderbar)

| Wert | Standard | Datei |
|---|---|---|
| Glück pro Sieg / Deckel | 50 / 1'500 über `Luck.capFor(rebirths)` (fast-paced 07.12.2026, vorher 1 / 5'000) | `Luck.luau` |
| Begleiter-Glück je Begleiter | Common 1, Uncommon 2, Rare 5, Epic 15, Legendary 40, Mythic 150, Secret 500 (CompanionService deckelt die Summe auf `Companions.maxLuckBonus` = 1'000) | `Luck.luau` |
| Exponenten / Deckel je Seltenheit | siehe Tabelle oben | `Luck.luau` |
| Gesamtglück höchstens | 1'000'000 (Packs dürfen ×100 darüber) | `Luck.luau` |
| Glückstrank | ×2, 30 Min., Trank-ID `LuckPotion` | `Luck.luau` (`potion`) |
| Cooldown-Toleranz | 0,15 s (einmalig, nicht stapelbar) | `Draw.luau` |
| Triple Open bei wenig Platz | zieht so viele Karten wie Platz haben | `Draw.allowPartialDraw` |
| Sofort speichern ab | Episch | `Draw.saveNowFromRarity` |
| Gamepass-Zwischenspeicher | 30 s (Kauf im Spiel leert ihn) | `Draw.passCacheSeconds` |
| Ziehen-Anfragen | höchstens 5/s | `Draw.requestsPerSecond` |
| Ansagen | alle 2,5 s, ab 4 wartenden Legendären bündeln, max. 12 wartend, 6 s Anzeige | `Draw.announcements` |
| Pack-Kauf-Abstand | 1,5 s | `Packs.purchaseCooldownSeconds` |
| Varianten | ein einziger Wurf, jede Variante exakt 1/N (vorher nacheinander gewürfelt, dadurch leicht ungenau) | `Variants.pick` |
| Varianten-Chancen | Gold 1 zu 10, Diamant 30, Schatten 100, Neon 400, Galaxie 1'500, Rainbow 6'000 (fast-paced 07.12.2026, vorher 25 / 100 / 400 / 1'500 / 6'000 / 25'000) | `Variants.luau` |
| Pack-Preise Spezial | Klein 250, Gross 1'200, Mega 5'000 Fossilien (fast-paced 07.12.2026, vorher 600 / 2'500 / 10'000), Glück ×100 / ×400 / ×1'000, Deckel ×2 / ×3 / ×5 (Welle B) | `Economy.packs` |
| Pack-Preise Münzen (Welle B 08.12.2026, Stufe 6/7 Welle C) | Stufe 1–7: 7'500 / 40'000 / 150'000 / 500'000 / 2 Mio. / 4 Mio. / 12 Mio. Münzen (C2: vorher 6 / 20 Mio.), 3 / 4 / 5 / 6 / 8 / 10 / 12 Karten, Glück ×3 / 5 / 8 / 12 / 20 / 30 / 50, Deckel ×1 / 1 / 1,5 / 2 / 3 / 4 / 5 | `Economy.packs` |
| Pack-Stufe braucht offene Etappe | aus (`false`) | `Packs.requireStageUnlocked` |

## 4a. Zeitlich limitierte Dinos (Haken, Fehler-Runde B 07.12.2026)

Der Prompt verlangt, dass Events mit limitierten Dinos später leicht ergänzbar sind. Es gibt keine Events, darum ist
die Liste **leer und ohne Wirkung**. Vorbereitet ist:

- `src/shared/Config/Limited.luau`: `Limited.dinos[dinoId] = { availableFrom?, availableUntil?, portals? }`.
  Zeiten als ISO-UTC (`"2026-12-24T00:00:00Z"`) oder Unix-Sekunden. Fehlt eine Seite, ist sie offen.
  `portals` legt den Dino nur im Zeitraum zusätzlich in diese Portale (Event-Dino, der in keinem Portal steht).
- `DrawService.buildPools()` lässt gelistete Dinos ausserhalb ihres Zeitraums weg (Serverzeit `os.time()`). Das gilt
  für Gratis-Züge, Triple, Auto Open und Packs, weil alle denselben Pool nutzen.
- Hat die Liste Einträge, prüft `DrawService` alle `Limited.checkSeconds` (30 s), ob ein Zeitraum begonnen oder geendet
  hat, und baut die Pools dann neu. `Draw.GetOdds` zeigt immer den aktuellen Pool (ehrliche Chancen).
- Nicht betroffen: Besitz, Lexikon (listet weiter alle Dinos), Handel, Park, Bot-Teams im Matchmaking.
- Ist ein Seltenheits-Pool im Zeitraum leer, greift die bestehende Regel (nächsthäufigere Seltenheit).

## 5. Offene Punkte / Hinweise an andere

- **Begleiter-Deckel** (Agent 21, `Companions.maxLuckBonus`): Fehler-Runde 07.12.2026 von 10 auf 1'000
  angehoben (passt zur Glücks-Skala in Tausenden, Slot-Gamepässe bringen wieder Glück).
- «2× Glück» verdoppelt die Glückszahl. Seit fast-paced (Exponent 1) verdoppelt das auch die Chance auf Legendär,
  Mythisch und Secret, solange sie unter ihrem Deckel liegt. Episch und Legendär liegen ab dem ersten Sieg am
  Deckel; dort bringt 2× Glück nichts mehr. Die Chancen-Anzeige zeigt die echte Wirkung.
- Zeit-Boosts aus den Spielzeit-Belohnungen (`Boost_Luck2x`, `Boost_FastOpen`) wirken wie der Gamepass
  (`hasPassOrBoost`, siehe `docs/systeme/PlaytimeRewards.md`).
- Packs: Seit fast-paced 250 / 1'200 / 5'000 Fossilien. Mit den neuen Chancen liegen Pack-Karten ab Glück ca. 300 am
  Mythisch-Deckel und ab ca. 1'500 am Secret-Deckel; dann war das Kleine Pack pro Fossil das beste. Welle B
  08.12.2026: gelöst über `capMultiplier` (Gross/Mega heben den Deckel stärker), Werte in `docs/balancing.md` 19.
- Welle B 08.12.2026: Robux-Pack-Bündel sind NICHT gebaut (offen, Entwurf in `docs/balancing.md` 19.5).
- Legendär fällt am Deckel etwa 8-mal pro Stunde Dauerziehen. Die Server-Ansage für Legendär
  (`Rarities.serverAnnouncement`) kann auf vollen Servern häufig werden (bündelt ab 4 wartenden). STUDIO-TEST.
- Auto Open läuft nur bis das Inventar voll ist; mit 100/250 Plätzen (seit 07.12.2026, vorher 50/150) braucht Dauerziehen das
  Filter-Verkaufen des InventoryService (`Inventory.SellFiltered`).
- Nicht in Studio gelaufen (kein Luau-Compiler). Testliste: Zug alle 3 s, Spam-Klick (nur jeder 3. s
  zählt), Triple mit 1–2 freien Plätzen, Auto Open bis voll, Auto Open + Verlassen, Pack ohne Geld,
  Pack ohne Platz, Secret-Ansage mit Konsolen-Befehl (`Luck.rarityMaxProbability` kurz hochsetzen).

---

## 6. UI-Spec Pack-Shop (Welle B 08.12.2026, für den UI-Agenten)

Server ist fertig, die Client-UI ist es NICHT (`Shop.luau` liest heute `GetOdds(...).packs` und zahlt alles mit
Fossilien). Was der Shop bekommt und schickt:

**Laden:** `Draw.GetPacks:InvokeServer(portalId?)` (Function, 4/s). `portalId` = Etappe/Welt für die Chancen der
Spezial-Packs; `nil` oder gesperrt → höchste offene Etappe der Startwelt. Neu laden beim Öffnen des Shops, nach
jedem `Result` mit `source = "Pack"` und wenn der Spieler die Etappe der Spezial-Packs wechselt. Antwort:

```lua
{
  packs = { PackEntry, ... },       -- Münzen-Packs Stufe 1–7, dann Spezial-Packs (nach `order`)
  stage, stageName,                 -- Etappe für die Spezial-Pack-Chancen
  luck, luckText,                   -- eigenes Glück (ohne Pack-Faktor)
  coins, fossils,                   -- Kontostände beim Abruf
  currencyNames = { Coins = "Münzen", Fossils = "Fossilien" },
  groups = { { id = "coins", title = "Packs gegen Münzen", currency = "Coins" },
             { id = "fossils", title = "Spezial-Packs gegen Fossilien", currency = "Fossils" } },
  requireStageUnlocked,             -- Hebel (Standard false)
  purchaseCooldownSeconds,          -- 1,5
  note,
}
PackEntry = {
  id, name, description, order,
  kind = "coins" | "fossils",       -- Gruppe (groups[i].id)
  currency = "Coins" | "Fossils", currencyName,
  price, priceText = "150'000", priceShort = "150'000" / "2 Mio.",
  cardCount, luckMultiplier, luckMultiplierText = "×8",
  capMultiplier, capMultiplierText = "×1,5", capNote?,   -- capNote nur bei capMultiplier > 1
  tier?, tierName? = "Stufe 3",     -- nur Münzen-Packs
  poolText = "Trias I bis Kreide I (67 Arten)" | "Etappe deiner Wahl (nur offene)",
  poolStages? = { "Trias_1", ... }, maxStage?,           -- nur Münzen-Packs
  portalChoice,                     -- true = Etappen-Auswahl zeigen (nur Spezial-Packs)
  canAfford, locked, lockedText?,   -- locked nur mit requireStageUnlocked = true
  rarities = { { id, name, order, color, probability, oneIn, text, percent, capped }, ... },
}
```

**Kaufen:** `Draw.BuyPack:FireServer(packId)` für Münzen-Packs, `Draw.BuyPack:FireServer(packId, stageId)` für
Spezial-Packs. Antwort kommt als `Draw.Result` (`source = "Pack"`, `packName`, `packTier`, `packCurrency`; bei
Münzen-Packs `portal = nil` und `stage = nil`, jede Karte trägt `cards[i].portal`) oder `Draw.Notice`
(`insufficientFunds` mit `values.currencyId`, `packFull`, `tooFast`, `portalLocked`, `invalidPortal`).

**Darstellung (Vorschlag):**

- Zwei Gruppen nach `groups`: oben „Packs gegen Münzen“ (7 Stufen als Leiter, `tierName`, `priceShort`),
  darunter „Spezial-Packs gegen Fossilien“ mit Etappen-Auswahl (`portalChoice`).
- Preis immer mit `currencyName` (bzw. Münz-/Fossil-Symbol nach `currency`), Kontostand der passenden Währung
  aus `State.getCoins()` bzw. `State.getCurrency()` (live) oder `coins`/`fossils` (Abruf).
- Kauf-Knopf grau, wenn der Kontostand nicht reicht (`canAfford` beim Abruf, live mit `price` vergleichen) oder
  `locked` (dann `lockedText`).
- Unter jedem Pack: `poolText`, `luckMultiplierText`, `capNote`, Chancen-Tabelle aus `rarities` (Roblox-Regel:
  Chancen vor dem Kauf sichtbar).
- `Reveal` bei `portal = nil`: Welt-Farbe/Hintergrund je Karte aus `cards[i].portal`, Titel aus `packName`.
  STUDIO-TEST: prüfen, dass die Reveal-Animation mit `portal = nil` nicht abbricht.
