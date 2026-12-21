# DNA-Labor (LabService, Agent 18)

Zwei Dinos zu einem Hybriden fusionieren. Beide Eltern werden verbraucht, die Fusion kostet
Zweitwährung. Der Server entscheidet alles, der Client zeigt nur an.

**fast-paced 07.12.2026 (Designer):** „Man geht zur Maschine (DNA-Labor in der Lobby), zahlt ein bisschen von der
Zweitwährung und kriegt einen viel stärkeren." Umgesetzt:
- **Kosten nach Seltenheit** des selteneren Elternteils (= Seltenheit des Hybrids): Gewöhnlich 25, Ungewöhnlich 50,
  Selten 100, Episch 200, Legendär 400, Mythisch 1'000, Secret 2'500 Fossilien (`Economy.fusionCostByRarity`),
  × `Lab.costMultiplier` (Event-Haken). Vorher fest 250. Ein Spieler mit 30 Min./Tag fusioniert Gewöhnlich nach
  7 Min., Episch nach 25 Min., Legendär und Mythisch um Tag 7; dort begrenzen die Eltern, nicht der Preis
  (`docs/balancing.md` 15).
- **Hybrid viel stärker:** Seltenheit = seltenerer Elternteil, auch Mythisch/Secret; HP, Angriff und Verteidigung ×1,165
  (`Balance.HybridStatFactor`). Auf gleichem Level ×1,56 bis ×1,85 so stark wie der stärkere Elternteil (Median ×1,71,
  Tabelle pro Hybrid: `python -I tools/sim/audit.py`). Ein neuer Hybrid (Level 1) entspricht dem stärkeren Elternteil
  auf etwa Level 33–47.
- **Erreichbar:** Zone `Lab` in der Lobby („DNA-Labor", `Config/Lobby.luau`), Betreten öffnet das Fenster
  (`MenuController`, `ZONE_HANDLERS.Lab`); dazu der HUD-Knopf „DNA-Labor".
- **Anzeige vor dem Fusionieren:** Kopfzeile mit den Kosten je Seltenheit (`GetInfo.costRows`). In der Vorschau Kosten,
  Kampfwert beider Eltern (so wie sie jetzt sind), Kampfwert des Hybrids und der Satz „Der Hybrid ist ×1,7 so stark wie
  …" (`hybrid.comparison`). Ist ein Elternteil durch sein Level jetzt stärker, steht dort eine Warnung (gelb) und der
  Faktor auf gleichem Level. Derselbe Satz steht im Bestätigungs-Dialog.

**Stand:** Code geschrieben und von Hand gegengelesen, aber noch nicht in Roblox Studio gelaufen
(kein Luau-Compiler vorhanden). Die Hybrid-Tabelle wurde mit einem Python-Skript geprüft (siehe unten).

## Dateien

| Datei | Inhalt |
|---|---|
| `src/server/Services/LabService/init.luau` | Dienst: Remotes, Fusion, Spam-Schutz |
| `src/server/Services/LabService/Evaluate.luau` | Prüfung eines Eltern-Paars + Vorschau (für Vorschau und Fusion identisch) |
| `src/shared/Config/Lab.luau` | Einstellungen und alle Texte (NICHT in `Config/init.luau` eingetragen, Laden mit `require(ReplicatedStorage.Shared.Config.Lab)`) |

Gelesen (nicht geändert): `Config/Hybrids.luau` (`getHybridFor`, reihenfolgeunabhängig), `Config/Economy.luau`
(`fusionCostByRarity`, `rarerRarity`, `currency`), `Shared/Data` (Werte der Hybriden, `getCombatRating`), `Server/Data` (Spielstand).

## Ablauf

1. Der Spieler wählt 2 Dinos (uids) im Labor. Der Client ruft `Lab.Preview(uidA, uidB)`.
2. Der Server antwortet mit der Vorschau (Hybrid oder "Diese Kombination ergibt keinen Hybriden", Kosten,
   Guthaben, Sperren, Warnungen). Nicht gelistete Kombinationen sind damit **vor** dem Bestätigen sichtbar.
3. Der Spieler bestätigt. Der Client ruft `Lab.Fuse(uidA, uidB, previewKey)` mit dem `previewKey` aus der Vorschau.
4. Der Server prüft **alles neu** und führt `Data.exchange` aus: beide Eltern weg, Kosten abgezogen, Hybrid
   hinzugefügt, alles in einem Schritt oder gar nicht.
5. Antwort an den Client (Rückgabewert von `Fuse` und Event `Lab.Fused`). Beim ersten Mal dieses Hybriden ist
   `firstTime = true` (Enthüllungs-Animation).

Reihenfolge der Eltern ist egal (`Preview(a,b)` = `Preview(b,a)`, der `previewKey` ist in beiden gleich).
Dieselbe uid zweimal -> Fehler `sameDino`. Dieselbe Art zweimal (zwei Rex) -> kein Hybrid. Ein Hybrid als
Elternteil -> kein Hybrid ("Hybride können nicht noch einmal fusioniert werden").

## Remotes (System "Lab")

Alle über `Net` (`ReplicatedStorage.Remotes.Lab.<Name>`). Jede Antwort ist eine Tabelle mit `ok: boolean`.
Bei `ok = false`: `code: string`, `message: string` (deutscher Text für den Spieler), optional `preview` (frische Vorschau).

| Name | Typ | Richtung | Parameter | Antwort |
|---|---|---|---|---|
| `GetInfo` | RemoteFunction | Client -> Server | – | Kosten, Währung, Guthaben (siehe unten) |
| `Preview` | RemoteFunction | Client -> Server | `uidA: string, uidB: string` | Vorschau |
| `Fuse` | RemoteFunction | Client -> Server | `uidA, uidB, previewKey: string` | Ergebnis |
| `Fused` | RemoteEvent | Server -> Client | Ergebnis (wie bei `Fuse`) | nur bei Erfolg |

Die Enthüllungs-UI soll auf `Fused` hören (kommt auch, wenn der Aufruf von `Fuse` beim Client abbricht).
Fehler zeigt die UI aus dem Rückgabewert von `Fuse`. Pro Fusion gibt es `fusionNumber`: damit die Enthüllung
nur einmal läuft, falls UI Rückgabewert und Event beide auswertet.

### GetInfo -> Antwort

`{ ok, cost, costMin, costMax, costRows, costByRarity, currencyId, currencyName, currencyBalance, hybridCount, resultLevelMode, resultLevel, resultVariant, requirePreviewKey }`

- `costRows` (neu fast-paced): `{ { rarity, rarityName, cost }, ... }` von Gewöhnlich bis Secret, Kosten inklusive
  `costMultiplier`. `costByRarity` = dieselben Kosten als Tabelle `{ Common = 25, ... }`.
- `cost` = günstigste Fusion (`costMin`), bleibt für ältere Clients.

### Preview -> Antwort (ok = true)

```
{
  ok = true,
  canFuse: boolean,          -- true = Fusion wäre jetzt erlaubt (keine Blocker, Hybrid vorhanden)
  hasHybrid: boolean,        -- false = nicht gelistete Kombination
  message: string?,          -- nur wenn hasHybrid = false: "Diese Kombination ergibt keinen Hybriden." (oder genauerer Grund)
  parents: { {               -- beide Eltern in der Reihenfolge der Auswahl
    uid, dinoId, name, isHybrid, rarity, rarityName, variant, variantName,
    level, fossilized, stats: {hp, attack, defense, speed}?
  } },
  hybrid: {                  -- nil, wenn hasHybrid = false
    dinoId, name, rarity, rarityName, strength (Stärke-Text),
    level, variant, variantName,
    stats: {hp, attack, defense, speed}?,            -- Werte-Vorschau auf dem Start-Level
    special: {name, description}, passive: {description},
    firstTime: boolean,      -- true = erster selbst erschaffener Hybrid dieser Art
    discovered: boolean,     -- neu 09.12.2026 (Phase 2 UI): schon erschaffen ODER eine Variante im Lexikon (z. B. ertauscht);
                             -- nur Anzeige, der Fuser zeigt dann Bild und Name statt Silhouette (Evaluate.isDiscovered)
    comparison: {            -- neu fast-paced 07.12.2026; nil, wenn ein Kampfwert fehlt
      hybridRating,          -- Kampfwert des Hybrids auf dem Start-Level (Data.getCombatRating, gerundet)
      parents: { { uid, name, level, rating, ratingSameLevel } },  -- rating = so wie er jetzt ist
      factorSameLevel, factorSameLevelText,  -- Hybrid / stärkerer Elternteil auf dem Hybrid-Level ohne Variante
      sameLevelText,         -- "Auf gleichem Level ist der Hybrid ×1,7 so stark wie T. rex."
      factorNow,             -- Hybrid / stärkster Elternteil, so wie er jetzt ist
      hybridWeakerNow: boolean,
      text                   -- Hauptsatz: "Der Hybrid ist ×1,7 so stark wie …" oder Warnung (Lab.texts.strength*)
    }?
  }?,
  cost,                      -- nach Seltenheit des Hybrids (= selteneres Elternteil) × costMultiplier
  currencyId, currencyName, currencyBalance, canAfford, missing,
  consumes: {uidA, uidB},    -- werden verbraucht
  consumesText: string,      -- "Verbraucht werden X und Y sowie 250 Fossilien."
  warnings: { { code, severity = "high"|"info", text, uid } },
  blockers: { { code, text, uid? } },   -- Gründe, warum canFuse = false ist
  previewKey: string?        -- an Fuse mitschicken
}
```

Warnungen (`warnings`):

| code | severity | Bedeutung |
|---|---|---|
| `variantLost` | high | Elternteil hat eine Variante, sie geht verloren |
| `fossilized` | high | Elternteil ist fossilisiert (Fossil-Trophäe bleibt, der Dino ist weg) |
| `levelLost` | high | Elternteil mit Level >= `warnings.levelFrom` und höher als das Start-Level des Hybriden |
| `rareParent` | info | Elternteil ab Seltenheit `warnings.rarityFrom` (Standard Episch) |

Blocker (`blockers`; `canFuse` ist nur bei leerer Liste true): `inBattle`, `tradeBusy`, `inTrade`, `locked`,
`inTeam`, `isCompanion`, `inPark`, `noHybrid`, `hybridUnavailable`, `insufficientFunds`.

### Fuse -> Antwort

Erfolg:
```
{
  ok = true,
  hybrid = { uid, dinoId, name, rarity, rarityName, strength, level, variant, variantName, stats, special, passive,
             isHybrid = true, firstTime },
  firstTime: boolean,        -- Enthüllungs-Animation zeigen
  newLexiconEntry: boolean,  -- Lexikon-Eintrag (Hybrid, Variante None) ist neu
  consumed: { Eltern wie in der Vorschau },
  cost, currencyName, currencyBalance,   -- Guthaben NACH der Fusion
  fusionNumber                           -- Anzahl bisheriger Fusionen (stats.fusions)
}
```
Fehler: `{ ok = false, code, message, preview? }`. Codes: `rateLimited`, `busy`, `previewRequired`, `previewStale`,
`invalidArgument`, `sameDino`, `notOwned`, `notLoaded`, `internalError` sowie alle Blocker-Codes oben, und die
Codes von `Data.exchange` (`notOwned`, `inTrade`, `locked`, `insufficientFunds`, ...).

Bei `previewStale` hat sich ein Elternteil seit der Vorschau geändert (Level, Variante, ...): die UI zeigt die
mitgelieferte frische `preview` erneut zur Bestätigung.

## Prüfungen (Vorschau und Fusion)

- Beide uids Text, nicht gleich, beide im Besitz.
- Nicht im Kampf (`BattleService.isInBattle`), nicht im Handel (`TradeService.isTrading`, `Data.isTradeBusy`).
  Fehlt ein Dienst zur Laufzeit, gilt "nicht beschäftigt" (Aufruf in `pcall`).
- Pro Dino: nicht im Handel (`tradeId`), nicht geschützt (`locked`), nicht im Kampf-Team, kein Begleiter, nicht im Park.
  Team, Begleiter und Park sind **blockiert mit Text** (Standard, Schalter `Lab.blockIfInTeam/Companion/InPark`),
  denn `Data.exchange` würde den Dino sonst still aus Team, Begleitern und Park entfernen.
- Es gibt einen Hybriden für das Paar (`Hybrids.getHybridFor`) und er hat Werte in `Shared/Data/HybridStats`.
- Genug Zweitwährung.

## Kein Duplizieren

- `Evaluate.run` liest nur und **wartet nie**. `Fuse` fragt zuerst (darf warten) Kampf- und Handelsdienst, prüft
  dann alles neu und ruft **ohne Warten dazwischen** `Data.exchange` auf.
- `Data.exchange` ist atomar und prüft Besitz, Handel-Sperre (`tradeId`), Schutz, Guthaben und Platz selbst
  nochmals. Wer zuerst den Datenstand ändert, gewinnt: gleichzeitiger Handel/Verkauf derselben uid -> der zweite
  bekommt `notOwned` oder `inTrade`. Läuft ein Handel (Dino bekommt `tradeId`), scheitert die Fusion mit `inTrade`.
- Pro Spieler läuft nur eine Fusion gleichzeitig (Doppelklick -> `busy`). Zweiter Klick nach Erfolg -> `notOwned`.
- Spam: `Net.rateLimit` pro Spieler: `GetInfo` 2/s, `Preview` 4/s, `Fuse` 1/s (jeweils Burst das Doppelte).
- Ohne `previewKey` oder bei veraltetem Key wird nichts verbraucht.
- Fehler im Handler werden gefangen (`pcall`), der Spieler bekommt `internalError`; ein Fehler vor dem Tausch
  verbraucht nichts, der Tausch selbst ist alles oder nichts.

## Gesetzte Werte im Spielstand

Über `Data.exchange`: Eltern entfernt (und automatisch aus Team/Begleitern/Park), `currency` um die Kosten
verringert, neuer Dino:

| Feld | Wert |
|---|---|
| `dinoId` | Hybrid-ID (z. B. `Rexatops`) |
| `isHybrid` | `true` |
| `level` | 1 (OFFEN, `Lab.result`) |
| `xp` | 0 |
| `variant` | `"None"` (OFFEN, `Lab.result.variant`) |
| `fossilized` | `false` |
| `locked` | nicht gesetzt |

Danach (ohne Warten dazwischen):
- `Data.addDino`-Logik im Tausch trägt den Hybriden **selbst** ins Lexikon ein (`lexicon.hybrids[id].None`) und
  pflegt `stats.highestLevel`. `Data.exchange` meldet das als `isNew` -> `newLexiconEntry`.
- `stats.fusions` +1 (`Data.incrementStat`).
- `profile.extra.Lab.created[hybridId] = true` (`Data.update`): welche Hybride der Spieler schon **selbst
  erschaffen** hat. Daran hängt `firstTime`. Ein per Handel erhaltener Hybrid zählt nicht als "erschaffen".
- `Data.saveNow` (ohne Warten, höchstens ein wartendes Speichern pro Spieler), Schalter `Lab.saveAfterFusion`.

Nichts anderes wird geändert. Der Hybrid-Rarity-/Rarity-Score (`stats.rarityScore`) gehört Agent 23.

## Offene Werte (Standard, in `Config/Lab.luau`)

| Wert | Standard | Alternativen |
|---|---|---|
| Level des Hybriden | `levelMode = "Fixed"`, Level 1 | `"ParentAverage"` (Durchschnitt, abgerundet), `"ParentMax"` (höheres Elternteil) |
| Variante des Hybriden | `"None"` | Vererbung der besseren Variante würde die Regel "Varianten nur durch Ziehen" aufweichen: nur auf Wunsch des Designers |
| Fusionskosten | `Economy.fusionCostByRarity` nach Seltenheit des selteneren Elternteils (25 / 50 / 100 / 200 / 400 / 1'000 / 2'500, fast-paced 07.12.2026, vorher fest 250) x `costMultiplier` (1); `Lab.getCost(rarityA, rarityB)` | Faktor `costMultiplier` ist der Event-Haken, z. B. 0.5 |
| Team/Begleiter/Park-Eltern | blockiert | `blockIfInTeam/Companion/InPark = false` -> Dino wird still aus Team/Begleitern/Park entfernt |
| Warnung "Level geht verloren" ab | Level 10 | `warnings.levelFrom` |
| Hinweis "seltener Dino" ab | Episch | `warnings.rarityFrom` |
| `previewKey` Pflicht | ja | `requirePreviewKey = false` |
| Limits | Info 2/s, Vorschau 4/s, Fusion 1/s | `rateLimits` |

Texte stehen in `Lab.texts` und `Lab.errorTexts`.

## Hinweise für die UI (Welle 3)

- Zuerst `Preview`, dann Bestätigen mit `Fuse(uidA, uidB, preview.previewKey)`. Bei `canFuse = false` den
  Bestätigen-Knopf sperren und `message` bzw. `blockers[i].text` zeigen.
- Bei `hasHybrid = false` den Satz aus `message` zeigen ("Diese Kombination ergibt keinen Hybriden.").
- `warnings` mit `severity = "high"` deutlich (rot) anzeigen, vor allem Varianten und fossilisierte Eltern.
- Enthüllung: `Lab.Fused` mit `firstTime = true`; sonst nur kurze Ergebnis-Anzeige.
- Der Client darf keine Annahmen über Kosten oder Rezepte treffen. Rezepte (Eltern-Paare) stehen in
  `Config/Hybrids.luau`, werden aber erst durch die Vorschau eines **eigenen** Paares sichtbar.
  Ausnahme seit Phase 2 UI (09.12.2026, Wunsch "Filter passender Dinos"): Der Fuser (`Windows/Lab.luau`) filtert seine Liste
  mit `Config.Hybrids.getHybridFor` und zeigt nach Dino 1 nur eigene Dinos, die passen. Damit sieht man Paare unter den
  **eigenen** Dinos schon vor der Vorschau. Fehlende Arten nennt der Hinweis nicht (nur ihre Zahl). Entscheiden tut weiter
  nur der Server (`Preview`/`Fuse`).
- Silhouette in der Vorschau: `hybrid.discovered = false` (Ersatz bei älterem Server: `firstTime = true`).

## Geprüft mit Skript

`check_hybrids.py` (Scratchpad) liest `Config/Hybrids.luau`, `Config/Dinos.luau`, `Data/DinoStats.luau`, `Data/HybridStats.luau`:
50 Hybride, alle IDs eindeutig, alle 50 Eltern-Paare eindeutig und in **beiden** Reihenfolgen gefunden, alle Eltern
sind echte Dinos mit Werten, jeder Hybrid hat Werte (Seltenheit, Spezial, Passiv), von allen 4'950 möglichen Paaren
der 100 Dinos ergeben genau 100 einen Hybriden, gleiche Art zweimal ergibt keinen.

**Hybride 51–100 (14.12.2026):** 100 Hybride, Ids und Eltern-Paare eindeutig (Skript im Scratchpad, wie oben). Die
Eltern der neuen 50 sind die 77 Dinos, die in 1–50 nie Elternteil waren (23 davon zweimal). Das Labor liest
`Config.Hybrids.count` und braucht keine Änderung. Angriffe: `python -I -B tools/hybrids/check_attacks.py`.

## Nicht getestet (Studio-Testliste)

1. Vorschau mit gültigem Paar, vertauschter Reihenfolge, gleicher Art, gleicher uid, fremder uid.
2. Fusion: Eltern weg, Hybrid da, Kosten abgezogen, Lexikon-Eintrag, `Lab.Fused` kommt an, `firstTime` nur beim ersten Mal.
3. Doppelklick auf Bestätigen: genau eine Fusion.
4. Eltern im Team, Begleiter, Park, geschützt, im Handel, im Kampf: Fusion wird abgelehnt.
5. Handel starten, dann fusionieren (und umgekehrt): kein Duplikat.
6. Zu wenig Währung: abgelehnt, nichts verbraucht.
7. fast-paced: Kosten je Seltenheit in der Kopfzeile; Vorschau eines Mythisch- und eines Secret-Hybrids zeigt die
   richtigen Kosten (1'000 / 2'500) und den Stärke-Vergleich; Elternteil auf hohem Level zeigt die gelbe Warnung;
   Platz im kompakten Layout (Handy).
