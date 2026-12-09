# Leveln, Kampfwerte, Wachstum, Fossilisieren (Agent 19)

Dienst: `src/server/Services/LevelingService/init.luau`. Zahlen und reine Rechenfunktionen: `src/shared/Config/Leveling.luau` (Server und Client benutzen dieselben Funktionen, damit die UI dieselben Zahlen zeigt).

**Stand:** von Hand gegengelesen, noch **nicht in Roblox Studio gelaufen** (kein Luau-Compiler vorhanden). Die XP-Tabelle stammt aus einem Python-Skript, das dieselbe Formel rechnet.

## 1. Aufrufe für andere Dienste

```lua
local Leveling = function() return require(script.Parent.LevelingService) end
```

| Funktion | Zweck |
|---|---|
| `addXp(player, uid, amount): (newLevel, leveledUp, errorCode?)` | XP vergeben (Kampf nach jedem Kampf für die 3 Team-Dinos). Mehrere Level-Ups auf einmal möglich, Deckel 999. Kein Remote dafür. |
| `getStats(dinoInstance): {hp, attack, defense, speed}` | Kampfwerte inkl. Basiswerte (Dino/Hybrid), Level, Variante, Fossil-Bonus. `dinoInstance` = Profil-Eintrag (`dinoId`, `level`, `variant`, `fossilized`). |
| `LevelUp:Connect(function(player, info))` | Signal bei jedem Level-Up (Inhalt wie Remote `LevelUp`). |
| `Fossilized:Connect(function(player, info))` | Signal nach erfolgreichem Fossilisieren. |

Rückgabe von `addXp`:

| Fall | Rückgabe |
|---|---|
| Erfolg | `(neuesLevel, true/false)` |
| Dino schon auf 999 | `(999, false, "maxLevel")`, nichts geändert |
| Dino im Handel | `(Level, false, "inTrade")`, XP verfallen (siehe Unsicherheiten) |
| uid fremd, gelöscht oder ungültig | `(0, false, "notOwned" / "invalidArgument")` |
| Menge NaN, Unendlich, 0, negativ, < 1 | `(0, false, "invalidAmount")` |
| Profil nicht geladen | `(0, false, "notLoaded")` |

`getStats` bei unbekannter Dino-ID oder kaputter Eingabe: Platzhalterwerte (ausgewogener Gewöhnlich-Dino) und eine Warnung im Log, damit ein Kampf nie abstürzt.

Für Client-UI (ohne Dienst): `Config.Leveling.getStats(dino)`, `Config.Leveling.computeStats(base, level, fossilized, variant)`, `Config.Leveling.xpForLevel(level)`, `Config.Leveling.getLevelScale(level, fossilized?)`.

### Regeln für den Kampf (Agent 16)

- `addXp` pro Dino **genau einmal pro Kampf** aufrufen (der Dienst kennt keine Kampf-ID und kann Doppelaufrufe nicht erkennen).
- Menge aus `Economy.xpPerWin` / `xpPerLoss` (oder `Battle.bossRaid.rewards.xpPerDino`) nehmen, nie vom Client.
- Werte beim Kampfstart mit `getStats` holen. Level-Ups gelten erst für den nächsten Kampf.
- Während eines Kampfes nicht fossilisieren lassen: `BattleService.isInBattle(player)` muss `true` liefern, solange der Kampf läuft (der Dienst fragt das beim Fossilisieren ab).

## 2. Formeln

### XP-Kurve

```
xpForLevel(n) = max(1, floor(baseXp + growth × n ^ exponent))      n = 1 … 998
```

`xpForLevel(n)` = XP von Level n auf n+1. Level 999 braucht nichts mehr (0). Gespeichert wird pro Dino `level` und `xp` (XP **innerhalb** des Levels, bei 999 immer 0).

Gesetzte Werte (fast-paced 07.12.2026): `baseXp = 10`, `growth = 0.12`, `exponent = 1.34`. Gesamt bis Level 100: **3'365 XP**, bis Level 999: **544'597 XP** (vorher `25 / 0.15 / 1.3`: 4'990 / 540'702 XP).

### Kampfwerte

```
Wert = Basiswert × (1 + 0.005 × (Level − 1))       Level-Faktor (Balance.levelMultiplier; bis 07.12.2026 0.02)
               × (1 + Varianten-Bonus)              Gold 2 % … Rainbow 12 % (Balance.VariantStatBonus)
               × Fossil-Faktor                      1.10 wenn fossilisiert
               × Ei-Faktor                          Bonus^(1/3) des Heim-Eis (Data.getStageStatFactor)
```

- **Ei-Faktor** (Eier statt Packs, 09.12.2026; vorher Etappen-Faktor aus `Config/Worlds.luau` `stageBonus`, mega
  fast-paced 08.12.2026): `Shared.Data.getStageStatFactor(id)` = `Eggs.statBonusOf(id)^(1/3)`
  (`Config/Eggs.luau` `statBonusBySlot`: Ei-Platz 1–2 ×1, 3–4 ×1,1, Fossil-Ei 5–6 und Secret ×1,25; Arten ohne Ei
  ×1). Im Kampfwert (∝ Faktor³) also ×1 / ×1,1 / ×1,25. Hybride: höchster Faktor ihrer Eltern.
  `Leveling.getStats` rechnet ihn ein (Kampf, Anzeige), `Leveling.computeStats(…, stageFactor?)` nimmt ihn als
  5. Parameter. `Data.getCombatRating` bleibt ohne diesen Faktor (Grund-Kampfwert der Art, wie `tools/sim/audit.py`).

- Gilt für HP, Angriff, Verteidigung. Jeder Wert wird einzeln auf ganze Zahlen gerundet.
- **Tempo** skaliert nicht mit Level und Variante (sonst fiele der Angriffstakt unter die Grenze von 0.8 s). Nur der Fossil-Faktor wirkt auch aufs Tempo (`fossilize.affectsSpeed = true`). Höchster Fall (Stand 09.12.2026, nach der Seltenheits-Umrechnung der Eier): Dilophoraptor 157 × 1.10 = 173, unter der Grenze (Tempo 225 = 0.8 s). Vorher stand hier Ichthyoraptor 177.
- Passive der Hybride sind **nicht** eingerechnet (Kampfsystem). `Balance.strengthValue` (Matchmaking) kennt den Fossil-Bonus nicht.

Beispiel Tyrannosaurus rex (Basis HP 2060, Angriff 168, Verteidigung 143, Tempo 104; Werte von vor der Hochstufung zu Secret, Level-Faktor 0.005 seit 07.12.2026):

| Zustand | HP | Angriff | Verteidigung | Tempo |
|---|---|---|---|---|
| Level 1 | 2'060 | 168 | 143 | 104 |
| Level 10 | 2'153 | 176 | 149 | 104 |
| Level 50 | 2'565 | 209 | 178 | 104 |
| Level 100 | 3'080 | 251 | 214 | 104 |
| Level 100, Gold | 3'141 | 256 | 218 | 104 |
| Level 250 | 4'625 | 377 | 321 | 104 |
| Level 500 | 7'200 | 587 | 500 | 104 |
| Level 999 | 12'339 | 1'006 | 857 | 104 |
| Level 999, fossilisiert | 13'573 | 1'107 | 942 | 114 |
| Level 999, Rainbow, fossilisiert | 15'202 | 1'240 | 1'055 | 114 |

### Modellwachstum

```
t     = (Level − 1) / 998
scale = min(1.6, 1 + 0.6 × t ^ 0.5)           (Level-Anteil)
Fossil: scale × 1.05
Gesamtgrösse = Rarities.modelScale × scale    (macht DinoBuilder.scaleFor)
```

| Level | 1 | 2 | 10 | 25 | 50 | 100 | 250 | 500 | 750 | 999 |
|---|---|---|---|---|---|---|---|---|---|---|
| Level-Faktor | 1.000 | 1.019 | 1.057 | 1.093 | 1.133 | 1.189 | 1.300 | 1.424 | 1.520 | 1.600 |
| fossilisiert | 1.050 | 1.070 | 1.110 | 1.148 | 1.190 | 1.248 | 1.365 | 1.495 | 1.596 | 1.680 |

Prüfung: Der Faktor steigt monoton von 1.0 bis 1.6 und ist hart bei 1.6 gedeckelt (`modelGrowth.maxScale`). Die Kurve ist vorne steil (die ersten Level wachsen sichtbar, ca. +2 % pro Level), hinten flach. Grösstes Modell: Secret (3.3) × 1.6 × 1.05 = 5.5-fach der Gewöhnlich-Grösse, nur bei Secret Level 999 fossilisiert.
`DinoBuilder.scaleFor(level, rarity)` ruft `getLevelScale(level)` mit einem Argument auf, das passt. Der Fossil-Bonus (+5 %) kommt dort **nicht** an, solange DinoBuilder `fossilized` nicht übergibt (Vorschlag an Agent 3: `getLevelScale(level, fossilized)`).

## 3. XP-Tabelle: Kämpfe bis Level

Annahmen: Economy `xpPerWin = 120`, `xpPerLoss = 40` (je Team-Dino), 2.5 Minuten pro Kampf samt Suche und Ergebnis (Kampf selbst ca. 80 s). 50 % Siegquote ist der Normalfall bei fairem Matchmaking (Ø 80 XP pro Kampf).

| Level | XP gesamt | XP bis zum nächsten Level | Nur Siege | 70 % Siege | 50 % Siege | Nur Niederlagen | Dauer bei 50 % |
|---|---|---|---|---|---|---|---|
| 2 | 10 | 10 | 0.1 | 0.1 | 0.1 | 0.2 | – |
| 5 | 40 | 11 | 0.3 | 0.4 | 0.5 | 1.0 | – |
| **10** | 96 | 12 | **0.8** | 1.0 | **1.2** | 2.4 | 3 Min. |
| 12 | 120 | 13 | 1.0 | 1.2 | 1.5 | 3.0 | 4 Min. |
| 25 | 320 | 18 | 2.7 | 3.3 | 4.0 | 8.0 | 10 Min. |
| **50** | 939 | 32 | **7.8** | 9.8 | **11.7** | 23.5 | 29 Min. |
| **100** | 3'365 | 67 | **28** | 35 | **42** | 84 | 1.8 Std. |
| **250** | 23'220 | 206 | **194** | 242 | **290** | 580 | 12 Std. |
| **500** | 110'558 | 506 | **921** | 1'152 | **1'382** | 2'764 | 58 Std. |
| 750 | 280'608 | 864 | 2'338 | 2'923 | 3'508 | 7'015 | 146 Std. |
| **999** | 544'597 | – | **4'538** | 5'673 | **6'807** | 13'615 | 284 Std. |

Stand fast-paced 07.12.2026 (`baseXp 10`, `growth 0.12`, `exponent 1.34`). Zahlen sind Kämpfe pro Dino (alle 3 Team-Dinos bekommen pro Kampf dieselben XP). Der erste Sieg (120 XP) bringt einen neuen Dino von Level 1 auf **Level 12**, die erste Niederlage (40 XP) auf Level 5: mehrere Level-Ups schon im ersten Kampf.

Einschätzung: Level 10 im ersten Kampf, Level 50 in der ersten halben Stunde Kampf, Level 100 nach 42 Kämpfen. Ein Spieler mit 30 Min./Tag (davon die Hälfte Kampf, 6 Kämpfe) erreicht Level 100 an Tag 8 (Simulation, `docs/balancing.md` 14/15). Level 999 bleibt bei rund 6'800 Kämpfen ein Langzeitziel (Normal-Spieler Tag 284, Hardcore Tag 95). Der letzte Aufstieg kostet 1'263 XP, das 126-fache des ersten (10 XP).

Vorher (bis 07.12.2026, `25 / 0.15 / 1.3`): Level 10 nach 232 XP, Level 100 nach 4'990 XP (62 Kämpfe), Level 999 nach 540'702 XP; der erste Sieg brachte Level 5.

### Warum die Kurve angepasst wurde

**fast-paced 07.12.2026:** Designer-Vorgabe „mehrere Level-Ups pro Kampf in der ersten Sitzung, Level 100 nach ca.
1 Woche (30 Min./Tag), Grenze 999 bleibt". Kleinere Grund-XP (10 statt 25) machen die ersten Level sehr schnell; der
grössere Exponent (1.34 statt 1.3) hält die Gesamt-XP bis 999 etwa gleich (544'597).

Frühere Anpassung (Agent 19):

Die Standardkurve von Agent 1 (`growth 0.2`, `exponent 1.45`) brauchte 1'845'268 XP: Level 999 nach rund 23'000 Kämpfen pro Dino bei 50 % Siegen, das sind knapp 1'000 Stunden. Das ist praktisch unerreichbar, auch für sehr aktive Spieler. Neu `growth 0.15`, `exponent 1.3` (Gesamt 540'702 XP): erste Level praktisch unverändert schnell (Level 10 nach ca. 3 Kämpfen, wie vorher), spätere Level deutlich günstiger. Level 999 bleibt trotzdem ein klares Langzeitziel (rund 6'800 Kämpfe).

Skript zum Nachrechnen: `python -I leveling_curve_a19.py` (Scratchpad der Sitzung; rechnet dieselbe Formel, `python -I leveling_curve_a19.py <base> <growth> <exponent>` für andere Werte).

## 4. Remotes (System "Leveling")

Alle unter `ReplicatedStorage.Remotes.Leveling.<Name>` (über `Net.event` / `Net.func`).

| Name | Typ | Richtung | Parameter / Inhalt |
|---|---|---|---|
| `XpGained` | RemoteEvent | Server → Client | `{ uid, dinoId, gained, level, xp, xpNeeded, leveledUp }` nach jedem `addXp` (XP-Balken im Ergebnis-Bildschirm). `xpNeeded` = XP für das nächste Level (0 bei 999). |
| `LevelUp` | RemoteEvent | Server → Client | Nur bei Level-Up: `{ uid, dinoId, variant, rarity, oldLevel, newLevel, levelsGained, maxed, modelScaleFrom, modelScaleTo, statsBefore, stats }`. `modelScaleFrom/To` = Gesamtgrösse (Seltenheit × Level × Fossil) für die Wachstums-Animation (Model:ScaleTo). `stats` / `statsBefore` = `{hp, attack, defense, speed}` für die Anzeige "+HP". |
| `PrepareFossilize` | RemoteFunction | Client → Server | `(uid: string)`. Schritt 1: prüft alles und liefert die Vorschau. |
| `ConfirmFossilize` | RemoteFunction | Client → Server | `(uid: string, token: string)`. Schritt 2: führt aus. |
| `Fossilized` | RemoteEvent | Server → Client | Nach Erfolg: `{ uid, dinoId, variant, rarity, level, trophyId, trophyIsNew, modelScaleFrom, modelScaleTo, statsBefore, stats }` (für die Prestige-Animation). |

**Client-Hörer (Fehler-Runde B, 07.12.2026):** `GrowthController` hört auf `XpGained` (bei `leveledUp`: der eigene
Kampf-Dino wächst sanft, `DinoBuilder.tweenScale`) und auf `Fossilized` (Partikel, Farbblitz und Meldung an allen
sichtbaren eigenen Modellen dieses Dinos). Begleiter und Park wachsen über ihre eigenen Server-Daten (Attribut
`Companions` mit `,F`, Park-Eintrag `f`). Der Fossil-Grössenbonus (+5 %, `fossilize.modelScaleBonus`) wirkt jetzt
überall über `DinoBuilder.scaleFor(level, rarity, dinoId, fossil)`. `MenuController` hört weiter auf `LevelUp` (Meldung).

Es gibt **kein** Remote, um XP zu vergeben. Der Client kann nur Fossilisieren anfragen.

### Fossilisieren: zwei Schritte

1. Client: `PrepareFossilize(uid)`. Antwort bei Erfolg:
   ```lua
   { ok = true, token = "<einmalig>", expiresIn = 30, uid, dinoId, displayName, level,
     statMultiplier = 1.1, modelScaleBonus = 0.05, resetsLevel = false,
     statsBefore = {...}, statsAfter = {...},
     title = "Dino fossilisieren?", lines = { <deutsche Zeilen> },
     confirmText = "Ja, fossilisieren", cancelText = "Abbrechen" }
   ```
   Die UI zeigt `title` und `lines` und fragt nach. Beispieltext (Standardwerte):
   - "Tyrannosaurus rex (Level 999) wird fossilisiert."
   - "Du bekommst dafür:"
   - "• eine Fossil-Trophäe, die dir für immer gehört"
   - "• dauerhaft +10 % auf die Kampfwerte dieses Dinos"
   - "• ein um 5 % grösseres Modell"
   - "Der Dino behält sein Level und bleibt spielbar. Er wird nicht verbraucht."
   - "Das kann nicht rückgängig gemacht werden."
2. Client: `ConfirmFossilize(uid, token)` nach dem Tippen auf "Ja". Antwort: `{ ok = true, message = "<Name> wurde fossilisiert! …", ...Inhalt von Fossilized }`.

Fehlerantwort immer `{ ok = false, error = <Code>, message = <deutscher Text> }`:

| Code | Text |
|---|---|
| `invalidArgument` | Ungültige Anfrage. |
| `notLoaded` | Dein Spielstand ist noch nicht geladen. |
| `notOwned` | Diesen Dino besitzt du nicht. |
| `alreadyFossilized` | Dieser Dino ist schon fossilisiert. |
| `levelTooLow` | Nur Dinos auf Level 999 können fossilisiert werden. |
| `inTrade` | Während eines Handels kannst du nichts fossilisieren. |
| `inBattle` | Im Kampf kannst du nichts fossilisieren. |
| `tooFast` | Bitte warte einen Moment. (Limit 2 Anfragen pro Sekunde und Remote) |
| `expired` | Die Bestätigung ist abgelaufen. Bitte starte das Fossilisieren neu. |
| `noRequest` | Bitte starte das Fossilisieren zuerst und bestätige danach. |
| `limitReached` | Du hast die Höchstzahl an Fossil-Trophäen erreicht. |
| `internalError` | Fossilisieren ist gerade nicht möglich. Versuche es später noch einmal. |

Sicherheit: Der Token ist eine GUID, gilt für genau diese uid, genau einmal und höchstens 30 Sekunden (`fossilize.confirmSeconds`). Bei der Bestätigung wird **alles noch einmal geprüft** (Level, Besitz, Kampf, Handel). Danach `Data.fossilizeDino` (Kennzeichen + Eintrag in `fossilTrophies`, einmal pro Dino, braucht Level 999), dann `Data.grantTrophy`, dann `saveNow`.

Trophäe: `Fossil_<dinoId>` (z. B. `Fossil_TyrannosaurusRex`), pro Art einmal (höchstens 174 von 500 möglichen Trophäen-Plätzen). Jedes Fossilisieren (auch jede Variante) steht zusätzlich in `profile.fossilTrophies` (Dino, Variante, Zeit). `stats.fossilized` zählt der Spielstand-Dienst.

## 5. Gesetzte Werte (alle in `src/shared/Config/Leveling.luau`)

| Wert | Standard | Bemerkung |
|---|---|---|
| `maxLevel` | 999 | |
| `xpCurve.baseXp / growth / exponent` | 10 / 0.12 / 1.34 | **geändert** fast-paced 07.12.2026 (vorher 25 / 0.15 / 1.3, davor 25 / 0.2 / 1.45), Begründung in Abschnitt 3 und `docs/balancing.md` 15 |
| `maxXpPerCall` | 5'000 | neu: Obergrenze pro `addXp`-Aufruf (Schutz). Höchster Standardwert: Boss-Raid 150 XP |
| `modelGrowth.maxGrowth / curve / maxScale` | 0.6 / 0.5 / 1.6 | unverändert, geprüft |
| `fossilize.requiredLevel` | 999 | |
| `fossilize.statMultiplier` | 1.10 | +10 % auf Kampfwerte, dauerhaft |
| `fossilize.affectsSpeed` | true | neu: Bonus wirkt auch aufs Tempo |
| `fossilize.modelScaleBonus` | 0.05 | +5 % Modellgrösse |
| `fossilize.resetsLevel` | false | Level bleibt (wenn `true`: Dino startet nach dem Fossilisieren auf Level 1, Bonus bleibt) |
| `fossilize.grantsTrophy` | true | |
| `fossilize.trophyPrefix` | `"Fossil_"` | neu |
| `fossilize.confirmSeconds` | 30 | neu: Gültigkeit der Bestätigung |

Neue Funktionen in `Config/Leveling.luau`: `applyXp`, `computeStats`, `getStats`; `getLevelScale` hat einen optionalen zweiten Parameter `fossilized`. `xpForLevel` liefert jetzt mindestens 1 (verhindert Endlosschleifen bei falscher Konfiguration) und alle Funktionen vertragen NaN und Kommazahlen.

## 6. XP-Exploit-Prüfung

- XP gibt es nur über `addXp` (Server). Kein Remote, der XP oder Level setzt.
- Fremde oder gelöschte uids: `Data.getDino(player, uid)` sucht nur im Profil dieses Spielers, sonst `notOwned`, nichts wird geändert.
- Menge: nur endliche Zahlen >= 1 (NaN, ±Unendlich, 0, negativ abgelehnt), abgerundet, auf `maxXpPerCall` begrenzt. `Data.setDinoProgress` prüft Level (ganze Zahl 1…999) und XP (endlich, >= 0) zusätzlich.
- Lesen und Schreiben passieren ohne Wartezeit zwischen beiden (unteilbar), zwei gleichzeitige Aufrufe können sich nicht überschreiben.
- Dino im Handel (`tradeId`): keine XP (der Spielstand-Dienst lehnt ebenfalls ab).
- Fehler beim Senden an den Client werfen nie nach aussen (Kampf-Ende bleibt stabil).
- Fossilisieren: Rate-Limit, einmaliger Token, doppelte Prüfung, nur Level 999, einmal pro Dino (`alreadyFossilized`).

## 7. Unsicherheiten und Hinweise

- **Noch nicht in Studio gelaufen.** Tippfehler oder Typ-Warnungen sind möglich.
- **XP-Kurve, Fossil-Bonus und Modellwachstum sind Standardwerte** und im Spiel zu fühlen, nicht zu berechnen. Besonders zu prüfen: ob 280 Stunden für Level 999 passt und ob +10 % Fossil-Bonus als Prestige reicht (bei Level 999 ist er gegenüber Faktor 21 durch Level klein, aber dauerhaft).
- **XP für Dinos im Handel verfallen.** Das Handelssystem soll Spieler im Kampf nicht handeln lassen (und umgekehrt), dann tritt es nicht auf.
- **Kein Schutz gegen doppelte `addXp`-Aufrufe** durch den Kampf (siehe Regeln in Abschnitt 1).
- **Matchmaking:** `Balance.strengthValue` und `Config/Matchmaking.luau` berücksichtigen den Fossil-Bonus (+10 %) nicht. Bei Bedarf Agent 24 informieren.
- **DinoBuilder** wendet den Fossil-Modellbonus nur an, wenn `getLevelScale(level, fossilized)` mit zwei Argumenten aufgerufen wird (Agent 3, nicht in meinem Ordner).
- **Fehlen `BattleService`/`TradeService`,** gilt "nicht im Kampf / nicht im Handel" als erfüllt. Der Spielstand-Dienst sperrt Dinos im Handel (`tradeId`) und `Data.isTradeBusy` wird ebenfalls geprüft.
- **Max-Level erreicht:** `saveNow` wird sofort angestossen, ebenso nach dem Fossilisieren.
