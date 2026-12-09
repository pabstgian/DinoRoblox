# Ziehen (DrawService, Agent 15; Neubau „Eier statt Packs“ 09.12.2026)

Dateien:

| Datei | Inhalt |
|---|---|
| `src/server/Services/DrawService/init.luau` | Eier kaufen und öffnen, Glück, Auto Open, Chancen-Anzeige |
| `src/server/Services/DrawService/Announcer.luau` | Warteschlange der Server-Ansagen |
| `src/shared/Config/Eggs.luau` | **Quelle der Wahrheit:** 28 Eier (Preis, Währung, Pool, Glück-/Deckel-Faktor, Freischalt-Schritt, Varianten-Faktoren, `rarityPlan`) |
| `src/shared/Config/Packs.luau` | Adapter über die Eier (`Packs.list`/`Packs.get` als PackInfo) und **die** Chancen-Formel der Eier (`Packs.eggOdds`), Kauf-Abstand, Texte |
| `src/shared/Config/Luck.luau` | Glück-Formel, Werte, Zahlen-Formatierung (Client und Server) |
| `src/shared/Config/Draw.luau` | Triple/Auto/Fast Open, Ansagen, Texte (`Draw.messages`), Inventar-Werte |
| `src/shared/Config/Variants.luau` | Varianten-Chancen (fest, ein einziger Wurf) |
| `src/shared/Config/Limited.luau` | zeitlich limitierte Dinos (Haken, leer) |

Der Server entscheidet alles. Der Client schickt nur Wünsche und zeigt an.

**Was sich am 09.12.2026 geändert hat:** Die 10 Packs (7 Münzen-Packs, 3 Spezial-Packs) und das Gratis-Ziehen am
Portal sind entfallen. Es gibt 28 Eier: 4 Zeitalter (Trias, Jura, Kreide, Eiszeit) × 7 Plätze (Platz 1–4 Münzen,
5–6 Fossilien, 7 Spezial-Ei gegen Fossilien). **1 Ei = 1 Dino.** Alle Eier kosten. Neue Spieler starten mit
`Eggs.startCoins` Münzen (Profil, Agent C). Die Etappen-/Portal-Zieh-Logik (Etappen-Pools, `resolvePortal`,
Stufen-Pools der Münzen-Packs, Zufallsportal) ist aus dem DrawService entfernt.

---

## 1. Ablauf eines Kaufs

1. Client: `Draw.BuyPack:FireServer("Jura_3")` (1 Ei) bzw. `Draw.BuyPack:FireServer("Jura_3", 3)` (Triple Open).
2. Server: Anfragen-Limit (4/s), Ei gültig (Pool nicht leer), Profil geladen, **Ei offen**
   (`Eggs.isUnlockedIn(profile.ageProgress, eggId)`; fehlt `ageProgress`, ist nur `Trias_1` offen).
3. Gamepässe (`MonetizationService`, in `pcall`, 30 s zwischengespeichert) und Begleiter-Glück holen. Hier darf
   gewartet werden. `count = 3` ohne Gamepass „Triple Open“ → `noTriplePass`.
4. **Ab hier ohne Warten (unteilbar):**
   - Ei noch offen (ein Rebirth während der Pass-Abfrage setzt `ageProgress` zurück) → sonst `eggLocked`.
   - Kauf-Abstand: erlaubt, wenn `jetzt >= nextPackAt - 0,15 s`. Danach `nextPackAt = max(jetzt, nextPackAt) +
     Abstand` (`Packs.purchaseCooldownSeconds` 1,5 s, mit Fast Open `Packs.fastOpenCooldownSeconds` 0,75 s). Die
     Toleranz kann nicht wiederholt ausgenutzt werden. Zu früh → `tooFast`.
   - Preis = Ei-Preis mit Trait-Rabatt (`Traits.discounted`, `packDiscount`) × Anzahl. Platz für **alle** Eier
     (`packFull`), genug Geld (`insufficientFunds`).
   - Gesamtglück berechnen → für jedes Ei: Seltenheit würfeln (`Packs.eggOdds`, Abschnitt 1a) → Art gleich verteilt
     aus dem Pool dieser Seltenheit im Ei → Variante unabhängig würfeln. Zufall: ein `Random.new()` des Servers.
   - `Data.exchange({ spendCoins = Preis, reason = "egg", add = Dinos })` (Münzen-Eier) bzw.
     `Data.exchange({ spend = Preis, add = Dinos })` (Fossil-Eier, Spezial-Ei): alles oder nichts.
   - Zähler: `stats.totalDraws` + Dinos, `stats.packsOpened` +1 je Ei (Bestenliste), **`Data.addLuckDraws` +1 je Ei**
     (jedes Ei ist ein Glücks-Zug, `Luck.luckPerDraw`).
5. Ergebnis `Draw.Result` an den Spieler, Ansage bei Legendär und seltener. Nach jedem Kauf mit Ausgaben (und bei
   Episch und seltener) sofort `task.spawn(Data.saveNow)`.

### 1a. Chancen eines Eis (`Packs.eggOdds`, Server und Anzeige gleich)

1. `Packs.rarityProbabilities(Glück, Ei)`: wie `Luck.rarityProbabilities`, aber Glück × `egg.luckMultiplier` (nur
   Seltenheit, nie Varianten) und Deckel pro Karte × `egg.capMultiplier` für `Economy.packCapRarities` (Legendär,
   Mythisch, Secret). Nur ziehbare Seltenheiten (`Rarities.isDrawable(id, egg.allowSecret)`): **Ungewöhnlich nie,
   Secret nur im Spezial-Ei**. Rest = Gewöhnlich.
2. Rebirth-Traits heben Seltenheiten relativ an (`Traits.applyRarityChances`).
3. **Rückgriff auf den Pool:** Fehlt die gewürfelte Seltenheit im Ei, gilt die nächste vorhandene **darunter**, sonst
   die nächste **darüber** (`Packs.resolveRarity`). Fossil-Eier haben kein Gewöhnlich (fällt auf Selten), das
   Spezial-Ei liefert so mindestens Legendär.

Die Anzeige zeigt diese **effektiven** Chancen (nach dem Rückgriff). Der Server würfelt mit genau dieser Tabelle
(`Luck.pickRarity`) und sichert Rundungsreste noch einmal mit `Packs.resolveRarity` ab.

Varianten: `Variants.pick` mit Rebirth-Trait-Faktoren × `egg.variantMultipliers` (nur Spezial-Ei: Gold, Shiny ×3,
Rainbow, Shadow, Neon, Galaxy ×5; `Packs.variantMultipliers`). `Variants` deckelt jeden Faktor bei ×10.

### 1b. Pools je Ei

`DrawService.buildPools()` baut beim Start **zur Laufzeit aus `Eggs.list`** (nichts hart kodiert) einen Pool je Ei:
Arten aus `egg.pool`, Seltenheit aus `Shared.Data` (`GameData.getRarity`). Weicht sie von `Eggs.rarityPlan` ab, gibt
es eine Warnung. Arten mit einer im Ei nicht ziehbaren Seltenheit (Ungewöhnlich; Secret ausserhalb des Spezial-Eis)
kommen nicht in den Pool (Warnung). Gefiltert nach `Config/Limited.luau` (Abschnitt 4a). Ein Ei ohne ziehbare Art
ist nicht kaufbar (`invalidEgg`).

### Auto Open

- `Draw.SetAutoOpen:FireServer(true, "Kreide_2")` startet den **Auto-Kauf dieses Eis**, `(false)` stoppt. Läuft es
  schon, wechselt `(true, andereId)` das Ei. Ohne Ei-Id: das zuletzt gewählte Ei. Braucht Gamepass `AutoOpen`
  (oder die Freischaltung/den Zeit-Boost aus den Spielzeit-Belohnungen).
- Der Server kauft in einer eigenen Schleife (gleicher Kauf-Abstand wie manuelle Käufe, beide teilen `nextPackAt`).
  Mit Triple Open 3 Eier pro Kauf; reichen Geld oder Platz nur für 1–2, so viele.
- Stopp mit Hinweis (`Draw.AutoOpenState.reason`): Geldmangel (`autoStoppedFunds`), Inventar voll
  (`autoStoppedFull`), Ei gesperrt, z. B. nach einem Rebirth (`autoStoppedLocked`), Gamepass weg (`autoStoppedPass`),
  Fehler (`autoStoppedError`). Stopp ohne Hinweis: Spieler stoppt, verlässt das Spiel, Profil wird freigegeben.
- Jeder Start/Stopp erhöht einen Token; alte Schleifen beenden sich. Ein Kauf prüft den Token im unteilbaren Teil.

### Gratis-Zug (entfallen)

`Draw.RequestDraw` bleibt als Remote bestehen (ältere Clients warten sonst), lehnt aber **immer** mit dem
Notice-Code `noFreeDraw` ab („Ziehen geht jetzt über die Eier.“).

### Geschenkte Eier (`DrawService.grantPack`)

`grantPack(player, packId, portalId?, count?)`: Ei(er) ohne Kosten, ohne Kauf-Abstand und auch, wenn das Ei gesperrt
ist (Belohnung). `packId` = Ei-Id oder alte Pack-ID: `SmallPack` / `BigPack` / `MegaPack` → Fossil-Ei Platz 5 /
Fossil-Ei Platz 6 / Spezial-Ei des höchsten offenen Zeitalters (`Eggs.fromLegacyPack`). `portalId` (optional) =
Zeitalter für alte Pack-IDs, nur wenn es offen ist. Gleiche Zähler wie ein Kauf (`packsOpened`, Glücks-Zug).
`Draw.Result` mit `source = "PackReward"`. Rückgabe `(ok, code)`; wartet evtl. kurz (Gamepass-Abfrage).
Der Saison-Pass nutzt das (`SeasonPass.packRewardMode = "Egg"`, Ersatz-Gutschrift bei vollem Inventar,
`docs/systeme/Monetization.md`).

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
| `BuyPack` | Event | Client → Server | `eggId: string`, `count: number?` (1 = Standard, 3 = Triple Open, nur mit Gamepass) |
| `SetAutoOpen` | Event | Client → Server | `enabled: boolean`, `eggId: string?` (Auto-Kauf dieses Eis; ohne Id das zuletzt gewählte) |
| `RequestDraw` | Event | Client → Server | veraltet: lehnt immer mit `noFreeDraw` ab |
| `Result` | Event | Server → Client | siehe unten |
| `Notice` | Event | Server → Client | `{ code, message, values? }` – Hinweistext auf Deutsch |
| `AutoOpenState` | Event | Server → Client | `{ enabled, eggId?, eggName?, portal? (= Zeitalter), reason?, message?, values? }` |
| `State` | Event | Server → Client | `{ hasTripleOpen, hasFastOpen, hasAutoOpen, autoOpenUnlocked, hasLuck2x, fastOpenBoostExpiresAt, luck2xBoostExpiresAt, autoOpenBoostExpiresAt, eggsPerPurchase, cardsPerDraw (= eggsPerPurchase), cooldownSeconds (Kauf-Abstand), nextDrawIn (bis zum nächsten Kauf), autoOpen, autoEgg?, autoPortal? (= Zeitalter des Auto-Eis), freeDraw = false, freeSlots }` |
| `LuckUpdate` | Event | Server → Client | Glück-Aufschlüsselung (siehe unten), wenn sich etwas ändert (Prüfung alle 2 s und nach Kampf/Trank/Ei) |
| `Announcement` | Event | Server → alle | siehe unten |
| `GetPacks` | Function | Client → Server | – → Eier-Liste (Abschnitt 6) oder `nil` |
| `GetOdds` | Function | Client → Server | `eggId` → ein `EggView` (Abschnitt 6) oder `nil` |
| `GetLuck` | Function | Client → Server | → Glück-Aufschlüsselung |
| `GetState` | Function | Client → Server | → wie `State` |

Alle Anfragen sind pro Spieler begrenzt (`Net.rateLimit`): Kauf 4/s, Auto Open 2/s, `RequestDraw` 5/s,
Abfragen 4/s. Jeder Parameter wird geprüft (Typ, gültige ID; `count` ausser 3 gilt als 1).

### `Result`

```lua
{
  source = "Pack" | "Auto" | "PackReward",   -- Kauf, Auto Open, Geschenk (Saison-Pass)
  eggId, eggName, eggKind = "Coins" | "Fossils" | "Special", eggSlot, age, count,
  portal = age,                              -- Zeitalter des Eis (Hintergrund der Enthüllung)
  stage = nil, stageName = nil,              -- Etappen gibt es nicht mehr
  packId = eggId, packName = eggName, packTier = Stufe 1..4, packCurrency = "Coins" | "Fossils",  -- alte Felder
  cards = { {
    uid, dinoId, name,
    rarity, rarityName, rarityOrder, color, sizeLabel,   -- Seltenheit -> Animation
    variant, variantName,                                -- Varianten-Effekt obendrauf
    isNewEntry,    -- Kombination Dino+Variante neu im Lexikon
    isNewSpecies,  -- Art überhaupt neu im Lexikon
    announced,     -- es gibt eine Server-Ansage
    portal,        -- Zeitalter der Art (Heim-Ei, Eggs.ageOf)
  }, ... },        -- 1 Karte je Ei
  luck, luckText, luckMultiplier,   -- eigenes Glück beim Kauf, Glück-Faktor des Eis
  cooldownSeconds, nextDrawIn,      -- Kauf-Abstand (nil bei Geschenken), Restzeit bis zum nächsten Kauf
  freeSlots, wanted,                -- wanted = Eier des Kaufs
}
```

### `Notice`-Codes

| Code | Wann | `values` |
|---|---|---|
| `noFreeDraw` | `RequestDraw` (Gratis-Zug gibt es nicht mehr) | – |
| `invalidEgg` | unbekanntes Ei oder Ei ohne ziehbare Art | – |
| `eggLocked` | Ei in diesem Durchgang noch gesperrt | `egg` (Name), `eggId`, `age`, `unlockStep`, `hint` (z. B. „Besiege Trainer 2 in Jura.“, `Packs.lockedText`) |
| `noTriplePass` | `count = 3` ohne Gamepass „Triple Open“ | – |
| `insufficientFunds` | zu wenig Münzen/Fossilien | `currency` (Anzeigename), `currencyId` (`"Coins"`/`"Fossils"`), `price` (Gesamtpreis, formatiert) |
| `packFull` | nicht genug freie Plätze für alle Eier | `count`, `actions = "sell,buySlots"` |
| `inventoryFull` | Inventar voll (Auto Open) | `actions = "sell,buySlots"` (Buttons «Verkaufen» und «Plätze kaufen») |
| `tooFast` | Kauf-Abstand oder Anfragen-Limit | `retryIn?` |
| `noAutoPass`, `notLoaded`, `failed` | wie bisher | – |

Auto-Open-Gründe (`AutoOpenState.reason`, Text in `message`): `autoStoppedFunds` (`values` wie
`insufficientFunds`), `autoStoppedFull`, `autoStoppedLocked` (`values` wie `eggLocked`), `autoStoppedPass`,
`autoStoppedError`. Texte in `Draw.messages`. Veraltet und nicht mehr gesendet: `cooldown`, `partialDraw`,
`invalidPortal`, `portalLocked`, `invalidPack` (Texte bleiben für ältere Client-Stände).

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
  wins, luckWins, luckPerWin, luckDraws, luckPerDraw, earnedCap,   -- Glück aus Siegen und Eiern (Glücks-Züge), Deckel
  companions,       -- Begleiter-Glück: seit Welle A 08.12.2026 immer 0 (Pets geben nur Münzen, Luck.compute ignoriert es)
  pets, petsText, petLuckPercent,          -- Pet-Glück (Welle E)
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
  rebirths, rebirth, rebirthText,          -- Anzahl Rebirths, Faktor F
  companionsRaw, permanent, capReached,
}
```

Die Texte erzeugt `Config/Luck.luau` (`formatOneIn`, `formatPercent`, `formatLuck`, `formatInteger`, `formatLarge`,
`formatMultiplier`). Die UI soll dieselben Funktionen benutzen, damit Zahlen überall gleich aussehen: Apostroph als
Tausendertrennung, Dezimalkomma, ab einer Million «Mio.», ab einer Milliarde «Mrd.».

### Funktionen für andere Dienste

| Funktion | Zweck |
|---|---|
| `DrawService.getTotalLuck(player): number` | Gesamtglück (kann kurz warten: Gamepass-Abfrage) |
| `DrawService.getLuckBreakdown(player)` | Aufschlüsselung wie oben |
| `DrawService.getLuckInputs(player)` | Eingaben für `Luck.compute` (MonetizationService, Chancen mit einem Kauf) |
| `DrawService.getPacks(player)` | Eier-Liste wie `GetPacks` |
| `DrawService.getOdds(player, eggId)` | `EggView` wie `GetOdds` |
| `DrawService.grantPack(player, packId, portalId?, count?)` | Gratis-Ei(er), `(ok, code)` |
| `DrawService.isEggUnlocked(player, eggId)` | Ei in diesem Durchgang offen? Wartet nie |
| `DrawService.isPortalUnlocked(player, id)` | alter Name: Ei-Id → Ei offen?, Zeitalter → Zeitalter offen? Wartet nie |
| `DrawService.isDrawing(player)` | `true`, solange Auto Open läuft oder ein Kauf vor höchstens 2 s lief (RebirthService lehnt dann ab) |
| `DrawService.refreshPlayer(player)` | Glück und Zieh-Zustand neu senden (nach Rebirth, Boost) |
| `DrawService.setEventActive(eventId, active)` | Event-Glück an/aus (`Luck.eventMultipliers[eventId]`) |
| `DrawService.stopAutoOpen(player)`, `isAutoOpenRunning(player)` | Auto Open von aussen stoppen |
| `DrawService.getDinoName(dinoId)` | Anzeigename (Dino, Hybrid) |

---

## 3. Glück-Formel

Stand fast-paced 07.12.2026, Eier 09.12.2026 (Ungewöhnlich zieht nie, Selten nimmt es auf). Alle Faktoren werden
**multipliziert** (Reihenfolge `Luck.stacking.order`, Deckel `Luck.stacking.caps`; von derselben Art zählt die
höchste Stufe). Details `docs/systeme/Monetization.md` 11.2.

```
Gesamtglück G = (1 + (Glücks-Siege × 50 + Eier × luckPerDraw) × F [Deckel Luck.capFor(Rebirths)] + Begleiter-Glück)
                × Serie (3 Siege ×1,2 · 5 ×1,5 · 10 ×2 · 20 ×3)
                × Rebirth-Faktor F
                × Glück-Pass (2× oder 3×, höchster) × Gratis-Boost "2× Glück" (×2, stapelt mit dem Pass)
                × Glückstrank (höchste aktive Stufe ×2 / ×5 / ×10) × Max-Glück (×2)
                × Server-Glück (×2 / ×5 oder "Nach dem Einschlag" ×2) × Event
                (höchstens 1'000'000)

Für 1 Ei, jede ziehbare Seltenheit ausser Common:
    p = min( (G × egg.luckMultiplier) ^ e / N ,  Deckel × (egg.capMultiplier für Legendär/Mythisch/Secret) )
Common = 1 − Summe; danach Rückgriff auf den Pool des Eis (Abschnitt 1a)
```

| Seltenheit | Basis 1 zu N | Exponent e | Deckel (Faktor 1) | ziehbar |
|---|---|---|---|---|
| Gewöhnlich | Rest (78 %) | – | – (immer ≥ 43 %) | ja |
| Ungewöhnlich | – | – | 0 | **nie** (ID bleibt für alte Spielstände und Hybride) |
| Selten | 5 | 0,6 | 50 % | ja |
| Episch | 50 | 0,7 | 5 % (1 zu 20) | ja |
| Legendär | 5'000 | 1 | 0,7 % (1 zu 143) | ja |
| Mythisch | 3 Mio. | 1 | 1 % | ja |
| Secret | 150 Mio. | 1 | 1 zu 3'000 | nur Spezial-Ei |

Warum so:
- Legendär, Mythisch und Secret haben Exponent 1: **doppeltes Glück = doppelte Chance** (bis zum Deckel).
- Die Deckel summieren sich (Faktor 1, ohne Secret) auf 0,567 < 1: **die Summe ist nie > 1**, nichts wird
  umskaliert. Mit dem höchsten Deckel-Faktor (×5, Spezial-Ei) 0,637. Zusätzliche Sicherung `maxNonCommonShare = 0,9`.
- Alle Eingaben werden gegen NaN/±∞/negativ abgesichert (`Luck.finite`, `math.clamp`).
- Glück wirkt **nur** auf die Seltenheit. `Variants.pick` nimmt keinen Glück-Parameter.

Chance pro Ei mit Faktor 1 (Standard-Formel, VOR dem Ei-Faktor und dem Rückgriff auf den Pool):

| Seltenheit | G = 1 (neu) | G = 51 (1 Sieg) | G ≈ 2'037 | G ≈ 10'004 (zahlend) |
|---|---|---|---|---|
| Selten | 1 zu 5 | 1 zu 2 (Höchstwert) | 1 zu 2 (Höchstwert) | 1 zu 2 (Höchstwert) |
| Episch | 1 zu 50 | 1 zu 20 (Höchstwert) | 1 zu 20 (Höchstwert) | 1 zu 20 (Höchstwert) |
| Legendär | 1 zu 5'000 | 1 zu 143 (Höchstwert) | 1 zu 143 (Höchstwert) | 1 zu 143 (Höchstwert) |
| Mythisch | 1 zu 3 Mio. | 1 zu 58'824 | 1 zu 1'473 | 1 zu 300 |
| Secret (nur Spezial-Ei, vor Ei-Faktor) | 1 zu 150 Mio. | 1 zu 2,94 Mio. | 1 zu 73'638 | 1 zu 14'994 |

Die echten Chancen je Ei (mit Ei-Faktor, Deckel-Faktor und Pool) zeigt das Eier-Fenster (`GetPacks`/`GetOdds`).
Beispiel Glück 1: Trias_1 Gewöhnlich 78 %, Selten 22 %; Fossil-Ei Trias_5 Selten 94,5 %, Episch 5,5 %;
Spezial-Ei immer mindestens Legendär.

---

## 4. Gesetzte Standardwerte (alle OFFEN, zentral änderbar)

| Wert | Standard | Datei |
|---|---|---|
| Ei-Preise, Glück-/Deckel-Faktor je Platz, Freischalt-Schritt | siehe `Eggs.prices`, `luckMultiplierBySlot` (1 / 2 / 4 / 8 / 25 / 60 / 100), `capMultiplierBySlot` (1 / 1 / 1,5 / 2 / 3 / 4 / 5), `unlockStepBySlot` | `Eggs.luau` |
| Kauf-Abstand | 1,5 s, mit Fast Open 0,75 s, Toleranz 0,15 s | `Packs.purchaseCooldownSeconds`, `fastOpenCooldownSeconds`, `cooldownToleranceSeconds` |
| Eier pro Kauf | 1, Triple Open 3 | `Draw.cardsPerDraw`, `Draw.tripleOpenCardsPerDraw` |
| Geschenkte Eier auf einmal | höchstens 10 | `Packs.maxEggsPerOpen` |
| Deckel-Seltenheiten der Eier | Legendär, Mythisch, Secret | `Economy.packCapRarities` |
| Glück pro Sieg / Deckel | 50 / über `Luck.capFor(rebirths)` | `Luck.luau` |
| Gesamtglück höchstens | 1'000'000 (Ei-Faktoren dürfen ×100 darüber) | `Luck.luau` |
| Sofort speichern ab | Episch (und nach jedem Kauf mit Ausgaben) | `Draw.saveNowFromRarity` |
| Gamepass-Zwischenspeicher | 30 s (Kauf im Spiel leert ihn) | `Draw.passCacheSeconds` |
| Ansagen | alle 2,5 s, ab 4 wartenden Legendären bündeln, max. 12 wartend, 6 s Anzeige | `Draw.announcements` |
| Varianten | ein einziger Wurf, jede Variante exakt 1/N | `Variants.pick` |
| Varianten im Spezial-Ei | Gold, Shiny ×3; Rainbow, Shadow, Neon, Galaxy ×5 | `Eggs.specialVariantMultipliers` |
| Veraltet (wirken nicht mehr) | `Draw.cooldownSeconds`, `fastOpenCooldownSeconds`, `allowPartialDraw`, `Economy.packs` (leer) | bleiben für `tools/sim` |

## 4a. Zeitlich limitierte Dinos (Haken, Fehler-Runde B 07.12.2026)

Es gibt keine Events, darum ist die Liste **leer und ohne Wirkung**. Vorbereitet ist:

- `src/shared/Config/Limited.luau`: `Limited.dinos[dinoId] = { availableFrom?, availableUntil?, eggs? }`.
  Zeiten als ISO-UTC (`"2026-12-24T00:00:00Z"`) oder Unix-Sekunden. Fehlt eine Seite, ist sie offen.
  `eggs` (09.12.2026, ersetzt `portals`) legt den Dino nur im Zeitraum zusätzlich in diese Eier (Ei-Ids). Die
  Seltenheit muss im Ei ziehbar sein (Secret nur im Spezial-Ei). `portals` ist veraltet und wird nicht mehr gelesen.
- `DrawService.buildPools()` lässt gelistete Dinos ausserhalb ihres Zeitraums weg (Serverzeit `os.time()`).
- Hat die Liste Einträge, prüft `DrawService` alle `Limited.checkSeconds` (30 s), ob ein Zeitraum begonnen oder
  geendet hat, und baut die Pools dann neu. `GetPacks`/`GetOdds` zeigen immer den aktuellen Pool.
- Nicht betroffen: Besitz, Lexikon, Handel, Park, Bot-Teams.
- Ist eine Seltenheit im Ei im Zeitraum leer, greift der Rückgriff (darunter, sonst darüber).

## 5. Offene Punkte / Hinweise an andere

- Ei-Preise, Glück- und Deckel-Faktoren sind Startwerte (`Eggs.luau`, OFFEN, Simulation stimmt nach).
- Fossil-Eier ohne Gewöhnlich fallen fast immer auf Selten zurück (Trias_5 bei Glück 1: 94,5 % Selten). Gewollt
  (Regel „darunter, sonst darüber“), aber beim Balancing im Blick behalten.
- Geschenkte Eier zählen wie gekaufte als Glücks-Zug und für `packsOpened`.
- Die Bestenliste heisst noch „Meiste Packs“ (`Config/Leaderboards.luau`, fremder Bereich); sie zählt jetzt Eier.
- Nicht in Studio gelaufen (kein Luau-Compiler). STUDIO-TEST: Kauf Trias_1 mit 300 Startmünzen (3×), gesperrtes Ei
  (`eggLocked` mit Hinweis), Triple ohne/mit Pass, Spam-Klick (nur jeder 1,5. s), Fast Open 0,75 s, Auto Open bis
  das Geld fehlt (`autoStoppedFunds`), Auto Open + Rebirth (`autoStoppedLocked`), Kauf ohne Platz (`packFull`),
  Spezial-Ei liefert nie unter Legendär, Secret-Ansage (Deckel kurz hochsetzen), `RequestDraw` → `noFreeDraw`.

---

## 6. Eier-Liste und Chancen (Vertrag für den Client)

**Laden:** `Draw.GetPacks:InvokeServer()` (Function, 4/s). Neu laden beim Öffnen des Eier-Fensters, nach jedem
`Result` mit `source = "Pack"`/`"Auto"` und wenn sich `UnlockedEggs` (Spieler-Attribut) ändert. Antwort:

```lua
{
  eggs = { EggView, ... },          -- alle 28 Eier, Reihenfolge Eggs.list (Trias_1 … Eiszeit_7)
  packs = { EggView, ... },         -- gleiche Liste (Kopie, für alte Leser)
  ages = { { id = "Trias", open = true, step = 2 }, ... },   -- alle 4 Zeitalter, step 0..4 (4 = Boss besiegt)
  currencyNames = { Coins = "Münzen", Fossils = "Fossilien" },
  tripleOpen = boolean,             -- Gamepass Triple Open
  purchaseCooldownSeconds,          -- 1,5 bzw. 0,75 mit Fast Open
  -- zusätzlich:
  luck, luckText, coins, fossils, note,
}
EggView = {
  id, age, tier, slot, kind = "Coins" | "Fossils" | "Special", displayName,
  currency = "Coins" | "Fossils", price,      -- Preis für 1 Ei NACH Trait-Rabatt (der Server verlangt genau diesen)
  basePrice,                                  -- ohne Rabatt
  unlocked, unlockStep,                       -- in diesem Durchgang offen?, nötiger Schritt (0..4)
  luckMultiplier, capMultiplier, cardCount = 1,
  odds = { [rarityId] = { p, oneIn, capped } },   -- alle 7 Seltenheiten, effektiv nach dem Rückgriff; oneIn = 0 bei p = 0
  pool = { { dinoId, name, rarity }, ... },       -- Arten im Ei (langweilig -> krass)
  variants = { [variantId] = p },                 -- inkl. "None"; im Spezial-Ei mit den Varianten-Faktoren
  -- zusätzlich:
  currencyName, allowSecret, lockedText?,         -- lockedText nur bei gesperrten Eiern
  canAfford,                                      -- Kontostand beim Abruf reicht für 1 Ei
}
```

**Chancen vor dem Kauf:** `Draw.GetOdds:InvokeServer(eggId)` → ein `EggView` (gleiche Felder) oder `nil`.
`odds[...].p` mit `Luck.formatOneIn(p, capped)` / `Luck.formatPercent(p)` anzeigen (Roblox-Regel: Chancen vor
dem Kauf sichtbar).

**Kaufen:** `Draw.BuyPack:FireServer(eggId)` bzw. `Draw.BuyPack:FireServer(eggId, 3)` (nur mit `tripleOpen`).
Antwort als `Draw.Result` (`source = "Pack"`) oder `Draw.Notice` (`eggLocked`, `insufficientFunds`, `packFull`,
`noTriplePass`, `tooFast`, `invalidEgg`). Auto Open: `Draw.SetAutoOpen:FireServer(true, eggId)`.

**Map:** Die Eier stehen als Modelle auf der Eier-Tribüne (`EggId`, `PackId` = EggId, Attribut `UnlockedEggs` für
„Locked“), Kauf über den ProximityPrompt `EggBuyPrompt` → Client → `Draw.BuyPack(eggId)` (Vertrag in `Eggs.luau`).
