# Matchmaking: versteckter Stärkewert, Gegnersuche, Ersatz-Bots (Agent 24)

Dienst: `src/server/Services/MatchmakingService/` mit `init.luau` (Suche, Remotes, Vertrag), `Strength.luau` (Stärkewert, nur Server) und `BotTeam.luau` (Bot-Team nach Stärkewert). Werte und Texte: `src/shared/Config/Matchmaking.luau`.

**Stand:** von Hand gegengelesen, `rojo build` läuft, **nicht in Roblox Studio gelaufen** (kein Luau-Compiler). Die Bot-Team-Rechnung wurde in Python mit denselben Formeln nachgerechnet (20'000 Zufallsteams: Abweichung vom Ziel höchstens 5 %, nur an den Grenzen Level 1 und 999).

**07.12.2026 (Hybride ×1,5–2):** Hybride sind jetzt viel stärker als ihre Eltern (Designer-Entscheid, `docs/balancing.md` 15). Der Hybrid-Faktor im Stärkewert ist deshalb **pro Hybrid** aus dem Kampfwert gerechnet statt fest 1,04 (Abschnitt 4), und das Bot-Team trifft auch bei Hybrid-Teams das Ziel (Abschnitt 6). Nachgerechnet in Python mit denselben Formeln (je 4'000 Zufallsteams, Level zufällig bzw. alle Level 1, 0 / 50 / 100 % Hybride): Abweichung des Bot-Teams vom Ziel im Median 0,01–0,05 %, höchstens 2,8 % (zufällige Level) bzw. 5,2 % (alle Level 1; tiefer als Gewöhnlich Level 1 geht nicht). Vorher bis 11 % bei zwei gleichen Hybriden nahe Level 999.

Designer-Entscheide: **11** (Matchmaking-Formel neu) ist hiermit umgesetzt. **6** (Freundeskampf ohne Belohnung) ist geprüft: `Config.Battle.modes.Friendly.rewards = false`, BattleService vergibt dann nichts.

## 1. Aufrufe für andere Dienste

```lua
local function Matchmaking() return require(script.Parent.MatchmakingService) end
```

Mit Punkt aufrufen. Keine Funktion wartet.

| Funktion | Zweck |
|---|---|
| `join(player, mode?): { ok, code?, message?, mode?, since? }` | Suche beginnen. `mode` = `"Ranked"` (Standard, auch `"Ranked1v1"`, `"1v1"`). |
| `leave(player): { ok, code?, message? }` | Suche abbrechen. |
| `isSearching(player): boolean` | Sucht der Spieler gerade? |
| `getStrength(player): number` | Versteckte Team-Stärke des aktuellen Teams (0 ohne Spielstand/Team). **Nur Server-Code, nie an den Client.** |
| `getTeamStrength(dinos): number` | Team-Stärke einer Liste `{ { dinoId, level, variant?, fossilized? }, … }`. Nur Server. |
| `buildBotTeam(player, strength?)` | Bot-Team mit der Stärke `strength` (Standard: die des Spielers), Vorlage = Team des Spielers. Rückgabe `{ { dinoId, level, variant, fossilized }, … }` oder `nil`. |

Der Dienst hört auf `BattleService.BattleStarted` (Teilnehmer verlassen die Suche) und `BattleService.BattleEnded` (Sperren nach Aufgeben).

## 2. Remotes (System `Matchmaking`, über `Shared.Net`)

```lua
local Net = require(ReplicatedStorage.Shared.Net)
local join = Net.func("Matchmaking", "Join")
local status = Net.event("Matchmaking", "Status")
```

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `Join` | RemoteFunction | Client → Server | `(mode?)` String, Standard `"Ranked"` | `{ ok, code?, message?, mode?, since? }` |
| `Leave` | RemoteFunction | Client → Server | – | `{ ok, code?, message? }` |
| `GetStatus` | RemoteFunction | Client → Server | – | `{ ok, searching, mode?, since?, modes = { "Ranked" } }` |
| `Status` | RemoteEvent | Server → Client | – | `{ searching, mode?, since?, code?, message?, battleId? }` |

- `since` ist Server-Zeit (`workspace:GetServerTimeNow()`). Die Wartezeit rechnet der Client selbst.
- `Status` kommt beim Beitritt (`searching = true`), beim Abbrechen (`code = "queueLeft"`), bei "Gegner gefunden" (`code = "matchFound"`, mit `battleId`), wenn ein anderer Kampf beginnt (`"battleStarted"`) und wenn der Spieler aus der Suche fliegt (Fehlercode, z. B. `"tradeStarted"`, Team-Fehler von BattleService). Danach schickt BattleService `Battle.Started`.
- **Kein Remote enthält den Stärkewert, das Suchfenster oder einen Hinweis, ob der Gegner ein Bot ist.** Es wird auch kein Attribut gesetzt (Attribute werden repliziert).
- Fehlercodes und Texte: `Config.Matchmaking.messages`. Team-Fehler kommen mit Code und Text von `BattleService.checkTeam` (`Config.Battle.messages`).
- Rate-Limits (`Net.rateLimit`, Burst = 2×): Join 1/s, Leave 2/s, GetStatus 2/s.

**Kompatibilität:** Die alten Kampf-Remotes funktionieren weiter. `Battle.JoinQueue` / `Battle.LeaveQueue` leiten in BattleService auf `join(player, "Ranked")` / `leave(player)` um, `Battle.GetState.searching` fragt `isSearching`, und der Dienst schickt jeden 1v1-Zustand zusätzlich über `Battle.QueueState` (`{ searching, since?, code?, message? }`). Neue UI soll die `Matchmaking`-Remotes nehmen.

## 3. Modi

| Modus (Prompt) | Wo | Remotes | Belohnung |
|---|---|---|---|
| 1v1 gegen Spieler (gewertet) | **MatchmakingService** (Stärkewert, Bot nur als Ersatz) | `Matchmaking.Join("Ranked")`, `Leave`, `GetStatus`, `Status` | ja (`Ranked1v1`) |
| Freundeskampf | BattleService (Herausforderung, geprüft) | `Battle.InviteFriend(targetUserId)`, `RespondInvite(fromUserId, accept)`, `CancelInvite()`, Ereignisse `InviteReceived`, `InviteClosed` | **keine** (Entscheid 6) |
| Boss-Raid | BattleService (Warteraum, geprüft) | `Battle.JoinRaid()`, `LeaveRaid()`, Ereignis `RaidLobby` | ja (`Config.Battle.bossRaid.rewards`) |

`Matchmaking.Join("Friendly")` antwortet mit `code = "friendlyViaInvite"`, `Join("Raid")` mit `code = "raidViaLobby"` (deutscher Hinweis-Text).

Geprüft in BattleService (nicht geändert):
- **Freundeskampf:** Einladung an einen Spieler auf demselben Server, Ablauf nach 30 s, Team-Prüfung, Start mit Modus `Friendly` ohne Belohnung. Ein Freund wird nicht nach Stärke gesucht (absichtlich: man wählt den Gegner selbst).
- **Boss-Raid:** ein Warteraum pro Server, 2–4 Spieler, Countdown 10 s ab 2 Spielern, sofort bei 4. Der Boss richtet sich nach dem Durchschnitt aller Spieler-Dinos (`Fighters.boss`), deshalb braucht der Raid keinen Stärke-Abgleich unter den Spielern. Ein einzelner Spieler bekommt keinen Raid (Mindestzahl 2, keine Bot-Mitspieler).
- Wer einen Raid oder Freundeskampf beginnt, verlässt die 1v1-Suche automatisch (`BattleStarted`). Wer in der 1v1-Suche einen Kampf bekommt, verlässt den Raid-Warteraum und seine Einladung (macht `startBattle`).

## 4. Stärkewert (Designer-Entscheid 11)

```
Dino-Stärke = Balance.strengthValue(Seltenheit, Level, Hybrid, Variante, Hybrid-Faktor) × Fossil-Faktor
            = 100 × Seltenheits-Gleichwert × Level-Faktor × (1 + Varianten-Bonus) × Hybrid-Faktor × Fossil-Faktor
Team-Stärke = Summe der 3 Team-Dinos
```

| Teil | Wert | Quelle |
|---|---|---|
| Seltenheits-Gleichwert | 1,00 / 1,151 / 1,322 / 1,474 / 1,683 / 1,943 / 2,184 | `Balance.RarityStrength` (Agent 2, Duell-Gleichwert aus dem Kampfmodell) |
| Level-Faktor | 1 + 0,005 × (Level − 1) (bis 07.12.2026: 0,02) | `Balance.levelMultiplier` (`Balance.Level.perLevel`) |
| Varianten-Bonus | Gold 2 % … Rainbow 12 % | `Balance.VariantStatBonus` (wirkt auch auf die Kampfwerte) |
| Hybrid-Faktor | pro Hybrid 1,170–1,226, Median 1,195 (bis 07.12.2026: fest 1,04) | `Strength.hybridFactor` → `Balance.hybridStrengthFactor(id)`; Ersatz `Balance.HybridStrengthFactor` (1,2) |
| Fossil-Faktor | 1,10 × 1,10^(1/3) ≈ 1,136 | `Leveling.fossilize.statMultiplier`, Tempo-Anteil über `Matchmaking.strength.speedExponent` |

**Hybrid-Faktor (seit 07.12.2026):**

```
Hybrid-Faktor = (Kampfwert des Hybrids / Median-Kampfwert der normalen Dinos seiner Seltenheit)^(1/3)
```

Kampfwert = `Data.getCombatRating(id)` (Formel in `Data/Balance.luau`, dieselbe Zahl wie `tools/sim/audit.py`). Der Kampfwert wächst mit der 3. Potenz eines Werte-Faktors (HP, Schaden und Haltbarkeit wachsen je mit), darum die dritte Wurzel: So ist der Hybrid-Faktor ein Werte-Faktor wie Seltenheits-Gleichwert und Level-Faktor (`RarityStrength` ist genauso aus den Kampfwert-Medianen entstanden). Ein Hybrid auf Level 1 zählt damit wie ein normaler Dino seiner Seltenheit auf Level ~40. Hybride haben seit 07.12.2026 die Seltenheit des selteneren Elternteils (auch Mythisch/Secret) und HP/Angriff/Verteidigung × 1,165 auf die Vorlage; ihr Kampfwert liegt beim ×1,56–1,85-fachen des stärkeren Elternteils. Der Wert wird pro Hybrid einmal gerechnet und gemerkt. Mechanik-Passive (Ausweichen, Rückschaden …) zählen wie bisher nicht mit, nur `StatBonus`. Alle Faktoren: `python -I tools/sim/audit.py`, Abschnitt 4, Spalte „Stärkewert-Faktor“.

Warum so: Alle Faktoren sind Faktoren auf die Kampfwerte. Damit ist der Wert **proportional zur echten Kampfstärke**. 500 gegen 501 heisst also wirklich 0,2 % Unterschied; der 501er gewinnt öfter, aber Kombos und Blocken entscheiden mit (Prompt). Die alte additive Formel (`Level × 1 + Seltenheitspunkte`) gab einem Gewöhnlich-Dino auf Level 290 denselben Wert wie einem Legendär-Dino auf Level 1, obwohl er im Duell etwa viermal (bei `perLevel` 0,02; heute 1,45-mal) so stark ist.

`LevelingService.getStats` wird bewusst **nicht** benutzt: Die Basiswerte einer Seltenheit sind nach Rollen verteilt (Panzer mit viel HP, Angreifer mit viel Angriff) und im Kampfwert gleich stark. Eine Formel aus den rohen Werten würde Panzer überbewerten. Der Fossil-Bonus fehlt in `Balance.strengthValue` und wird hier ergänzt (Hinweis aus `docs/systeme/Leveling.md`).

Beispiele (ein Dino, `perLevel` 0,005; nachgerechnet 07.12.2026, die alte Tabelle galt noch für 0,02):

| Dino | Stärke |
|---|---|
| Gewöhnlich, Level 1 | 100,0 |
| Gewöhnlich, Level 35 | 117,0 |
| Gewöhnlich-Hybrid Troodactyl, Level 1 | 119,0 |
| Gewöhnlich, Level 137 | 168,0 |
| Legendär, Level 1 | 168,3 |
| Episch-Hybrid Ichthyoraptor, Level 1 | 180,6 |
| Episch Gold, Level 100 | 224,8 |
| Gewöhnlich, Level 290 | 244,5 |
| Secret-Hybrid Rexatops, Level 1 | 263,6 |
| Legendär-Hybrid Dreadnokylus, Level 250 | 461,8 |
| Secret, Level 999 | 1'308,2 |
| Secret-Hybrid Rexatops Rainbow, Level 999, fossilisiert | 2'008,2 |

Team aus drei Gewöhnlich-Dinos auf Level 1: 300. Grösster möglicher Wert: etwa 6'050 (drei Secret-Hybride Rainbow, Level 999, fossilisiert).

Unbekannte Dino-IDs zählen 0 (ein solches Team besteht `BattleService.checkTeam` ohnehin nicht).

## 5. Suche (1v1)

Takt: jede Sekunde (`search.tickSeconds`). In jedem Takt:

1. **Prüfen:** Jeder Suchende ist noch da, Spielstand geladen, nicht im Kampf, kein Handel (`TradeService.isTrading` oder `Data.isTradeBusy`), Team gültig (`BattleService.checkTeam`). Sonst fliegt er mit Grund aus der Suche. Die Team-Stärke wird neu gerechnet (das Team kann sich während der Suche ändern).
2. **Gegner:** Die am längsten Wartenden zuerst. Zwei Spieler passen, wenn
   `|A − B| / max(A, B) <= Fenster`, Fenster = das **grössere** der beiden Suchfenster (wer länger wartet, nimmt mehr in Kauf). Vom Passenden der mit dem kleinsten Unterschied.
3. **Bot:** Wer `bot.waitSeconds` lang keinen Gegner hatte, bekommt einen Bot.

**Erster Kampf im Tutorial (Fehler-Runde C):** `join` fragt verzögert `TutorialService.getFirstBattleSettings(player)`
ab (in jedem Takt aufgefrischt, Feld `entry.firstBattle`). Ist es gesetzt (nur Schritt `Battle`, noch kein Kampf beendet):
mit `preferBot` keine Paarung mit echten Spielern (beide Seiten werden übersprungen), Bot schon nach `botWaitSeconds`
(5 s), Bot-Stärke × `strengthFactor` (0,85) ohne Streuung, Können fest `skill` (0,3). Werte in
`Config/Tutorial.luau` `firstBattle`, siehe `docs/systeme/Tutorial.md` Abschnitt 7.

Suchfenster `Fenster(t) = min(initialWindow + floor(t / expandIntervalSeconds) × expandPerStep, maxWindow)`:

| Wartezeit | 0–4 s | 5–9 s | 10–14 s | 15–19 s | ab 20 s | ab 25 s |
|---|---|---|---|---|---|---|
| Fenster | ±5 % | ±10 % | ±15 % | ±20 % | ±25 % (Maximum) | Bot |

Begründung: Laut Kampfmodell (`docs/balancing.md` 9) schlägt ein guter Spieler einen Gegner mit bis zu etwa 10 % stärkeren Werten; ab 15 % kaum noch. Bis 10 s bleibt die Suche deshalb sehr fair. Mehr als 25 % lässt sie nie zu, dann lieber ein gleich starker Bot.

Scheitert der Kampfstart, fliegt nur der Spieler aus der Suche, an dem es lag (`culprit` von `startBattle`), mit dessen Grund. Der andere sucht weiter.

## 6. Ersatz-Bot

Nur wenn nach `bot.waitSeconds` (25 s) kein Gegner gefunden wurde (Prompt: "Bots nur, wenn kein Gegner gefunden wird").

- **Stärke:** Ziel = Team-Stärke des Spielers × (1 ± zufällig bis `bot.strengthVariance` = 5 %).
- **Team** (`BotTeam.luau`): pro Platz ein zufälliger Dino derselben Seltenheit wie der Spieler-Dino an diesem Platz. Mit 30 % Chance (`rarityShiftChance`) eine Stufe höher oder tiefer, wenn das Level dafür zwischen 1 und 999 liegt. Hybrid an denselben Plätzen (`copyHybrids`), gleiche Variante (`copyVariants`), fossilisiert nur, wenn der Spieler-Dino es ist und das Level 999 erreicht. Das Level wird so gerechnet, dass die Stärke des Platzes passt; Rundungs- und Grenzfehler gleichen die nächsten Plätze aus. Keine Art doppelt.
- **Hybride (seit 07.12.2026):** Jeder Hybrid hat seinen eigenen Hybrid-Faktor (Abschnitt 4), das Level des Bot-Hybrids rechnet `Strength.levelFor` damit. Der Bot nimmt bevorzugt einen Hybriden, dessen nötiges Level zwischen 1 und 999 liegt (sonst landet er bei Level 1 über bzw. bei 999 unter dem Ziel). Bleibt ein Platz trotzdem mehr als `bot.maxSlotDeviation` (3 %) neben seinem Ziel, nimmt der Bot dort eine Stufe höher bzw. tiefer, wenn das genauer passt. Beispiel: zwei Dreadnokylus auf Level 990 (es gibt nur einen Legendär-Hybriden, ein normaler Legendär-Dino ist ~20 % schwächer und erreicht das Ziel auch auf 999 nicht) → der Bot bekommt dort einen Mythisch-Hybriden (sonst Mythisch-Dino) auf passendem Level. Das hilft auch Teams aus lauter Level-1-Dinos mit Streuung nach unten.
- **Können:** zufällig zwischen `skillMin` 0,35 und `skillMax` 0,7. Die Steuerung (`BattleService/Bot.luau`) macht daraus Fehler pro Kreis und verpasste Blocks (`mistakeChance`, `blockMissChance`, Werte bei Können 0,5). So spielt der Bot glaubwürdig mit gelegentlichen Fehlern.
- **Name:** aus `Config.Battle.botNames`, nie gleich wie ein Spieler auf dem Server.
- Modus `Ranked1v1` mit Belohnung (sonst kämen Spieler auf leeren Servern nicht weiter).
- Geht das Team nicht (sollte nicht vorkommen), schickt der Dienst die Bot-Beschreibung ohne `team`; dann baut BattleService das alte Ersatz-Team nach dem Gegner.

## 7. Spam- und Missbrauchsschutz

- **Rate-Limit** pro Spieler auf allen Remotes (`queue.rateLimits`); über `Battle.JoinQueue` gilt zusätzlich das Limit von BattleService.
- **Nie gleichzeitig Kampf und Suche:** Beitritt nur ausserhalb eines Kampfes. Beginnt ein Kampf auf anderem Weg, endet die Suche.
- **Nie gleichzeitig Handel und Suche:** Beitritt nur ohne offenen oder laufenden Handel. Wer während der Suche einen Handel beginnt, fliegt aus der Suche (`queue.dropWhenTrading`, Code `tradeStarted`).
- **Team gültig:** `BattleService.checkTeam` beim Beitritt und in jedem Takt.
- **Sperre nach Aufgeben/Verlassen:** `Config.Battle.forfeit.requeueCooldownSeconds` (20 s), für alle Modi (aus `BattleEnded`).
- **Abgesprochene Siege:** Endet ein Kampf zweier Spieler durch Aufgeben oder Verlassen (der Gegner bekommt die volle Belohnung), werden die beiden 120 s nicht wieder gegeneinander gelost (`search.rematchCooldownSeconds`). Ausgespielte Kämpfe sperren nichts.
- **Eingaben:** Modus muss ein String bis 40 Zeichen sein, alles andere wird abgelehnt. Fehler in Handlern landen im Log, der Client bekommt `internalError`.
- **Stärkewert versteckt:** nur im Server-Speicher, nie in einer Antwort, einem Ereignis oder einem Attribut.

## 8. Änderungen an BattleService (klein, kommentiert mit "Agent 24")

- `onJoinQueue`: ruft `MatchmakingService.join(player, "Ranked")`. Fehlt der Dienst: `queueDisabled`.
- `onLeaveQueue`: ruft `MatchmakingService.leave(player)`. Fehlt der Dienst: `notQueued`.
- `onGetState`: `searching` kommt nur aus `MatchmakingService.isSearching`.
- Fehler-Runde C (`docs/ABGLEICH.md` V4): Die alte Test-Warteschlange (`queue`, `processQueue`, `sendQueueState`,
  `Config.Battle.testQueue`) ist entfernt. Die Sperre nach Aufgeben setzt nur noch MatchmakingService. Das Bot-Können
  ohne Angabe fällt in BattleService auf `Config.Matchmaking.bot.skillMin/skillMax` zurück.

## 9. Offene Werte (alle in `Config/Matchmaking.luau`)

| Wert | Standard | Schlüssel |
|---|---|---|
| Fossil zählt im Stärkewert | ja | `strength.includeFossil` |
| Gewicht des Tempo-Bonus | 1/3 (Exponent) | `strength.speedExponent` |
| Suchfenster Start | ±5 % | `search.initialWindow` |
| Fenster-Wachstum | +5 % alle 5 s | `search.expandPerStep`, `search.expandIntervalSeconds` |
| Grösstes Fenster | ±25 % | `search.maxWindow` |
| Takt der Suche | 1 s | `search.tickSeconds` |
| Paar-Sperre nach Aufgeben | 120 s | `search.rematchCooldownSeconds` |
| Bot an/aus | an | `bot.enabled` |
| Bot nach | 25 s | `bot.waitSeconds` |
| Bot-Stärke | ±5 % | `bot.strengthVariance` |
| Bot-Fehler pro Kreis / verpasster Block (bei Können 0,5) | 15 % / 35 % | `bot.mistakeChance`, `bot.blockMissChance` (unverändert) |
| Bot-Können | 0,35–0,7 | `bot.skillMin`, `bot.skillMax` |
| Seltenheit verschieben | 30 % | `bot.rarityShiftChance` |
| Variante / Hybrid übernehmen | ja / ja | `bot.copyVariants`, `bot.copyHybrids` |
| Bot-Platz: Seltenheit wechseln ab Abweichung | 3 % | `bot.maxSlotDeviation` (neu 07.12.2026) |
| Hybrid-Faktor Ersatz | 1,2 | `Balance.HybridStrengthFactor` (Shared.Data; normal pro Hybrid gerechnet) |
| Modi mit Suche | nur `Ranked` | `queue.modes` |
| Rate-Limits | Join 1/s, Leave 2/s, Status 2/s | `queue.rateLimits` |
| Handel beendet die Suche | ja | `queue.dropWhenTrading` |

Entfernt aus der Config: die additive Formel (`weights`, `getDinoStrength`). Sie wurde nirgends benutzt. `OPEN_VALUES.md` (Agent 1) nennt noch die alten Gewichte.

## 10. Offene Punkte und Risiken

- **Nicht in Studio getestet.** Unsicher: Reihenfolge der Signale (`BattleStarted` läuft per `task.spawn` sofort im `startBattle`-Aufruf; falls nicht, nimmt `finishEntry` die Spieler trotzdem heraus).
- **Raid und Suche gleichzeitig:** Der Raid-Warteraum liegt in BattleService (lokal). Ein Spieler kann im Raid-Warteraum stehen und zugleich 1v1 suchen. Wer zuerst einen Kampf bekommt, verlässt das andere automatisch. Kein Wert-Problem, nur eine Anzeige-Frage für die Kampf-UI.
- **Raid für Einzelspieler:** Ohne zweiten Spieler gibt es keinen Raid. Bot-Mitspieler wären neu und stehen nicht im Prompt.
- **Bot erkennbar:** Bot-Einheiten haben in `Battle.Started` keine `userId` (BattleService). Ob Bots als solche gekennzeichnet werden sollen, entscheidet der Designer.
- **Kleine Server:** Mit wenigen Spielern findet die Suche oft niemanden im Fenster; dann kommt nach 25 s ein Bot. Das ist gewollt (fair statt schnell).
- **Win-Trading ohne Aufgeben** (ein Spieler lässt sich absichtlich besiegen) ist nicht zu verhindern; die Paar-Sperre trifft nur Aufgeben/Verlassen. Für das Sicherheits-Review (Agent 35).
- **Hybrid-Modelle** (Agenten 29–33) entstehen parallel; ein Bot kann einen Hybriden bekommen, dessen Modell noch fehlt (wie beim Spieler).
- **Ersatz-Team in BattleService** (`botFighterLike`, nur wenn `BotTeam.build` nil liefert): ersetzt einen Spieler-Hybriden durch einen normalen Dino gleicher Seltenheit auf gleichem Level. Seit 07.12.2026 ist dieser Platz damit ~17–23 % (Stärkewert) schwächer. Sollte nie vorkommen; nicht geändert (BattleService ist nicht Teil dieses Auftrags).
- **Hybrid-Faktor und Mechanik-Passive:** Der Faktor zählt nur `StatBonus`. Hybride mit Mechanik-Passiv (Ausweichen, Rückschaden, Erstschlag …) sind im Kampf etwas stärker, als der Stärkewert sagt (Vorlage von Agent 2: Mechanik-Passiv ≈ +5 % Kampfwert). Erst nach Kampftests in Studio nachstellen.

## 11. Studio-Test-Checkliste

1. Server starten: Ausgabe ohne `[Matchmaking]`-Warnung; `ReplicatedStorage.Remotes.Matchmaking` enthält `Join`, `Leave`, `GetStatus`, `Status`.
2. Ohne Team `Join()` aufrufen: `{ ok = false, code = "notEnoughDinos" / "teamIncomplete" }` mit deutschem Text.
3. Mit gültigem Team `Join()`: `{ ok = true, mode = "Ranked", since }`, Ereignis `Status { searching = true }` und `Battle.QueueState { searching = true }`.
4. Zweimal `Join()`: `alreadyQueued`. Schnell hintereinander: `rateLimited`.
5. `Leave()`: `Status { searching = false, code = "queueLeft" }`. Nochmals `Leave()`: `notQueued`.
6. `Join("Friendly")` → `friendlyViaInvite`, `Join("Raid")` → `raidViaLobby`, `Join(123)` → `invalidArgument`.
7. Zwei Testspieler (Studio "Local Server", 2 Spieler) mit gleich starken Teams: innerhalb 1–2 s Kampf, beide bekommen `Status { code = "matchFound", battleId }` und `Battle.Started`.
8. Zwei Spieler mit sehr verschiedenen Teams (z. B. Level 1 gegen Level 100): kein Kampf gegeneinander, nach 25 s bekommt jeder einen Bot.
9. Bot-Kampf: Bot-Team in `Battle.Started` hat 3 verschiedene Dinos, ähnliche Seltenheit und passende Level; im Server-Log mit `MatchmakingService.getStrength(player)` und `getTeamStrength` des Bot-Teams vergleichen (±5 %).
9a. Hybride (07.12.2026): In der Server-Konsole `require(game.ReplicatedStorage.Shared.Data).getCombatRating("Rexatops")` muss 20992,4967 ergeben (weitere Referenzwerte: `python -I tools/sim/audit.py`, Abschnitt 5), `getHybridStrengthFactor("Rexatops")` ≈ 1,2070. Team mit einem Hybriden (z. B. Rexatops Level 1): Stärke = Summe wie in Abschnitt 4 (Rexatops Level 1 = 263,6); der Bot bekommt dort einen Hybriden oder einen Dino auf passendem Level; Abweichung ±5 %. Keine Warnung `[Matchmaking] Hybrid-Faktor … nicht berechenbar` im Log.
10. Im Kampf aufgeben, sofort `Join()`: `queueCooldown` mit Restsekunden.
11. Zwei Spieler: einer gibt auf. Beide sofort (nach 20 s Sperre) wieder suchen: sie bekommen sich 120 s lang nicht als Gegner (nach 25 s je ein Bot).
12. Während der Suche einen Handel annehmen: `Status { code = "tradeStarted" }`. Mit offenem Handel `Join()`: `inTrade`.
13. Während der Suche einen Team-Dino verkaufen: Spieler fliegt mit dem Team-Fehler aus der Suche.
14. Während der 1v1-Suche einen Freundeskampf annehmen: Suche endet mit `battleStarted`.
15. Spieler verlässt das Spiel während der Suche: keine Fehler im Log.
16. Alte Remotes: `Battle.JoinQueue()` und `Battle.LeaveQueue()` verhalten sich wie `Matchmaking.Join("Ranked")` / `Leave()`; `Battle.GetState().searching` stimmt.
17. Kein Remote und kein Attribut enthält eine Zahl, die dem Stärkewert entspricht (Netzwerk-Log / Attribute des Players prüfen).
