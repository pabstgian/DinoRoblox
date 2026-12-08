# Inventar (InventoryService, Agent 15)

Datei: `src/server/Services/InventoryService/init.luau`. Werte und Texte: `Config/Draw.luau`
(`Draw.inventory`, `Draw.inventoryMessages`), Preise: `Economy.getSellPrice`.

## Aufgaben

- Inventar-Infos an den Client (Liste aller Dinos mit Verkaufspreis und Schutz-Grund).
- Dinos verkaufen gegen Zweitwährung: einzeln, als Liste oder per Filter.
- Sperren (`Data.setDinoLocked`) und Favoriten.
- Hinweis «Inventar voll» (Feld `full` im Schnappschuss; der Ziehdienst warnt zusätzlich vor dem Zug).
  Inventarplätze aus dem Gamepass setzt MonetizationService (Agent 20).

## Verkaufsregeln

Nicht verkaufbar (Grund-Code):

| Code | Grund |
|---|---|
| `inTrade` | `tradeId` gesetzt oder im Angebot eines offenen Handelsfensters (`TradeService.isDinoInTrade`) |
| `locked` | vom Spieler gesperrt |
| `favorite` | Favorit |
| `inTeam` | im Kampf-Team |
| `companion` | als Begleiter ausgerüstet |
| `inPark` | im Park aufgestellt |

Zusätzlich: Läuft gerade `Data.executeTrade` (`Data.isTradeBusy`), wird nichts verkauft (`trading`).

Ablauf (ohne Warten, dadurch unteilbar): alle uids prüfen → Preise summieren → `Data.exchange({ remove
= uids, earn = Summe })` je 50 Dinos, alle Aufrufe direkt hintereinander. Dinos und Währung
ändern sich im selben Schritt; es kann nichts doppelt oder verloren sein.

- **Liste** (`Sell`): alles oder nichts. Ist ein Dino geschützt, wird nichts verkauft und der Grund
  samt Dino-Name gemeldet.
- **Filter** (`SellFiltered`): verkauft nur passende UND verkaufbare Dinos, Geschützte werden
  übersprungen. Standard: nur ohne Variante (`variants = {"None"}`), keine Hybride, Dinos mit
  Level > 1 oder fossilisiert werden behalten (`keepLeveled`).
- Höchstens 500 Dinos pro Anfrage (`Draw.inventory.maxSellPerRequest`).

Preis: `Economy.getSellPrice(Seltenheit, Variante, istHybrid)` (Gewöhnlich, Ungewöhnlich, Selten 0; Episch 40,
Legendär 200, Mythisch 1'200, Secret 8'000; Varianten ×2 … ×60, Hybrid ×2, mindestens 0). Seit 07.12.2026
geben Gewöhnlich bis Selten keine Fossilien mehr (vorher 1 / 3 / 10, mindestens 1; `docs/balancing.md` 13.2,
Befund 1). Der Verkauf für 0 bleibt erlaubt und macht Platz frei; die Meldung ist dann `soldFree`.

## Remotes (System `Inventory`)

| Name | Art | Richtung | Parameter / Inhalt |
|---|---|---|---|
| `Sell` | Event | Client → Server | `uids: { string }` (1–500) |
| `SellFiltered` | Event | Client → Server | `filter = { rarities = {"Common", …}, variants = {"None", …}?, includeHybrids = false?, keepLeveled = true? }` |
| `SetLocked` | Event | Client → Server | `uid: string`, `locked: boolean` |
| `SetFavorite` | Event | Client → Server | `uid: string`, `favorite: boolean` |
| `PreviewSell` | Function | Client → Server | `("uids", uids)` oder `("filter", filter)` → `{ count, total, totalText, blocked, currencyName }` für den Bestätigungsdialog |
| `GetInventory` | Function | Client → Server | → Schnappschuss (siehe unten) |
| `Update` | Event | Server → Client | Schnappschuss, gesammelt (0,3 s) nach jeder Änderung an Dinos, Team, Begleitern, Park, Plätzen, Währung |
| `Notice` | Event | Server → Client | `{ code, message, values? }` |

Anfragen-Limit: 6/s je Art (`Draw.inventory.requestsPerSecond`), `GetInventory` 2/s.

### Schnappschuss

```lua
{
  dinos = { {
    uid, dinoId, name, rarity, rarityOrder, variant, level, xp,
    isHybrid, fossilized, obtainedAt,
    locked, favorite, inTrade, inTeam, companion, inPark,
    sellPrice, sellable, blockReason,   -- blockReason = Code aus der Tabelle oben oder nil
  }, ... },                             -- sortiert: seltene zuerst, dann Level, dann neueste
  slots, used, free, full,
  currency, currencyName, maxSellPerRequest,
}
```

### `Notice`-Codes

`sold` (`values = { count, earned, earnedAmount, currencyTotal }`), `soldFree` (gleiche Werte, Erlös 0), `nothingToSell`, `notOwned`,
`inTrade`, `trading`, `locked`, `favorite`, `inTeam`, `companion`, `inPark` (`values = { uid, name }`),
`tooMany`, `notLoaded`, `tooFast`, `failed`. Texte in `Draw.inventoryMessages`.

## Mehr Platz (Welle E 08.12.2026)

Weil die Dinos beim Rebirth jetzt bleiben, wächst das Inventar über die Rebirths. „Mehr Platz" kauft Plätze für
Fossilien, Stufe für Stufe (`Draw.inventory.slotUpgrade`, OFFEN):

| Stufe | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| Preis (Fossilien) | 40 | 80 | 150 | 250 | 400 | 600 | 900 | 1'300 | 1'800 | 2'500 |
| Plätze | +25 | +25 | +25 | +25 | +25 | +25 | +25 | +25 | +25 | +25 |

- Remote `BuySlots` (RemoteFunction, ohne Argument, 1/s). Der Server nimmt die nächste Stufe
  (`Draw.getSlotUpgrade(extra.Shop.slotUpgrades)`), bucht unteilbar über `Data.buyInventorySlots` (Preis ab,
  `inventorySlots` + 25, Stufe +1; `stale` schützt gegen Doppelklick) und schickt dazu ein `Notice`.
- Antwort `{ ok, code, message, slots?, slotUpgrade }`. Codes: `slotsBought` („+25 Plätze! Du hast jetzt 125
  Plätze."), `slotsMax`, `slotsDisabled`, `slotsNoFunds` („Dafür brauchst du 40 Fossilien."), `slotsLimit`,
  `tooFast`, `notLoaded`, `failed`.
- Die Plätze bleiben für immer (auch nach Rebirth). `MonetizationService.refreshEffects` rechnet die gekauften
  Stufen ins Inventar-Ziel ein, damit ein später gekaufter Gamepass sie nicht überdeckt.
- Schnappschuss neu `slotUpgrade = { enabled, bought, maxSteps, nextPrice? (nil = alles gekauft), nextSlots,
  boughtSlots, currency, currencyName, canAfford, maxed, title „Mehr Platz", buttonText „+25 Plätze für 40
  Fossilien" | „Alle Stufen gekauft" }`.

**UI-Spezifikation:** Im Inventar-Fenster neben „x / y Plätze" ein Knopf mit `slotUpgrade.buttonText`, grau wenn
`not canAfford` oder `maxed`. Druck → `Inventory.BuySlots:InvokeServer()`, `message` als Toast; der neue
Schnappschuss kommt von selbst (`Update`). Bei „Inventar voll" (Zieh-Meldung mit `actions = "sell,buySlots"`)
denselben Knopf anbieten.

**Hinweis Verkaufs-Filter:** `keepLeveled` schützt nach einem Rebirth nichts mehr (alle Dinos sind wieder Level 1).
Team, Pets, Park, Favoriten und Sperren schützen weiter.

## Favoriten

Gespeichert in `profile.extra.Inventory.favorites[uid] = true` über `Data.update` (der Spielstand
hat dafür kein eigenes Feld; `locked` ist der eingebaute Schutz). Beim Laden werden Favoriten von
Dinos entfernt, die es nicht mehr gibt (Handel, Fusion).

## Funktionen für andere Dienste

| Funktion | Zweck |
|---|---|
| `InventoryService.getInventory(player)` | Schnappschuss oder `nil` |
| `InventoryService.canSell(player, uid)` | `(true)` oder `(false, Grund)` |
| `InventoryService.isFavorite(player, uid)` | Favorit? |
| `InventoryService.getSellPrice(dino)` | Preis eines `DinoInstance` |

## Hinweise

- Das Labor (Agent 18) sollte Favoriten respektieren (`InventoryService.isFavorite`), falls Favoriten
  auch vor Fusion schützen sollen – aktuell schützen sie nur vor dem Verkauf.
- Bei sehr grossen Inventaren (Tausende Dinos) ist der Schnappschuss gross; dann auf
  Teil-Updates umstellen.
