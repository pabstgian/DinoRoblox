# Schnittstellen für Welle 2 (Agenten 15–23)

Neun Agenten bauen gleichzeitig die Server-Systeme. Damit sie zusammenpassen, gelten diese Verträge. Jeder Agent baut **seinen** Dienst genau mit den hier genannten Funktionen und ruft andere Dienste nur über diese Funktionen auf.

## Allgemein

- Dienste liegen in `src/server/Services/<Name>Service/init.luau` (Ordner = ModuleScript). `Main.server.luau` lädt alle Dienste alphabetisch, ruft `:Init()` und dann `:Start()` auf.
- **Andere Dienste nur verzögert laden** (innerhalb einer Funktion, nicht oben in der Datei), um Kreis-Abhängigkeiten zu vermeiden:
  ```lua
  local function Battle() return require(script.Parent.BattleService) end
  ```
- Spielstand nur über `require(ServerScriptService.Server.Data)` (API: `docs/speichern.md`). Nie die Tabelle aus `getProfile` direkt ändern. Fehlt eine API-Funktion: `Data.update(player, fn)` benutzen (synchron, kein yield) und es in der Rückmeldung melden. `src/server/Data/**` nicht ändern.
- Netzwerk nur über `ReplicatedStorage.Shared.Net` (`src/shared/Net.luau`): `Net.event(System, Name)`, `Net.func(System, Name)`, `Net.rateLimit(player, key, perSecond)`. System-Name = Dienstname ohne "Service".
- Jeder Dienst schickt dem Client Zustands-Updates selbst (z.B. `Net.event("Draw", "Result")`), damit die UI-Agenten der Welle 3 nur anzeigen müssen. Dokumentiere alle Remotes deines Dienstes (Name, Richtung, Parameter) in `docs/systeme/<System>.md`.
- Konfig: `src/shared/Config/**` lesen. Ändern nur die Dateien, die unten als "darf ändern" stehen. Neue Werte deines Systems in eine **neue** Datei `src/shared/Config/<System>.luau` und in `Config/init.luau` eintragen ist NICHT erlaubt (Konflikt) – stattdessen die neue Datei direkt per `require(Config.Parent.<System>)` bzw. `require(ReplicatedStorage.Shared.Config.<System>)` laden.
- Spieler-Texte auf Deutsch. Server entscheidet alles, was Wert hat.
- Events für später: wo Glück, Pools oder Belohnungen berechnet werden, einen Haken für Event-Multiplikatoren vorsehen (`Config/Luck.luau` → `EventMultipliers`).

## Verträge zwischen den Diensten

| Dienst (Agent) | Funktion | Zweck / wer ruft |
|---|---|---|
| `DrawService` (15) | `DrawService.getTotalLuck(player): number` | Gesamtglück für Anzeige (UI) |
| | `DrawService.getLuckBreakdown(player): {…}` | alle Boni einzeln (Basis, Siege, Serie, Begleiter, Gamepass, Trank, Event) |
| `BattleService` (16) | `BattleService.isInBattle(player): boolean` | Handel (17), Labor (18) sperren |
| | `BattleService.startBattle(spec): battleId` | Matchmaking (24, später): `spec = { mode = "Ranked"/"Friend"/"Raid", sides = { {player|bot}, … } }` |
| | `BattleService.BattleEnded` (Signal) | `(battleId, result)` – für Bestenlisten (23) |
| `TradeService` (17) | `TradeService.isTrading(player): boolean` | Labor (18), Kampf-Teamwahl (16) |
| `LabService` (18) | – | – |
| `LevelingService` (19) | `LevelingService.addXp(player, uid, amount): (newLevel, leveledUp)` | Kampf (16) nach jedem Kampf für die 3 Team-Dinos |
| | `LevelingService.getStats(dinoInstance): {hp, attack, defense, speed}` | Kampf (16), UI: Werte inkl. Level, Fossil, Variante, Hybrid |
| `MonetizationService` (20) | `MonetizationService.ownsPass(player, key): boolean` | key = Schlüssel aus `Config/Monetization.luau` (`"Luck2x"`, `"InventorySlots"`, `"VipLounge"`, `"TripleOpen"`, `"AutoOpen"`, `"FastOpen"`, `"CompanionSlots5/10/20"`, `"SeasonPassPremium"`) |
| | `MonetizationService.PassChanged` (Signal) | `(player, key)` nach Kauf im Spiel |
| | `MonetizationService.addSeasonXp(player, amount)` | Kampf (16) nach Sieg |
| `CompanionService` (21) | `CompanionService.getLuckBonus(player): number` | Ziehen (15) |
| | `CompanionService.getSlots(player): number` | UI |
| `ParkService` (22) | – | – |
| `LexiconService` (23) | (Lexikon trägt `Data.addDino` selbst ein) `LexiconService.getEntries(player)` | UI |
| `LeaderboardService` (23) | `LeaderboardService.onWin(player)` nicht nötig – hört auf `BattleService.BattleEnded` | – |

Wer eine Funktion eines anderen Dienstes aufruft, muss damit rechnen, dass sie zur Laufzeit fehlt (anderer Agent hat sie noch nicht fertig): Aufruf in `pcall` oder mit Prüfung `if Service.fn then`, mit sinnvollem Standard (z.B. Begleiter-Bonus 0, Gamepass false).

## Ordner und Zuständigkeit (Welle 2)

| Agent | darf schreiben | darf ändern (bestehend) |
|---|---|---|
| 15 Ziehen | `src/server/Services/DrawService/**`, `src/server/Services/InventoryService/**`, `src/shared/Config/Packs.luau` (neu), `docs/systeme/Draw.md`, `docs/systeme/Inventory.md` | `Config/Rarities.luau`, `Config/Luck.luau`, `Config/Draw.luau`, `Config/Variants.luau`, `Config/Portals.luau` |
| 16 Kampf | `src/server/Services/BattleService/**`, `src/shared/Battle/**` (z.B. gemeinsame Kombo-/Kampfregeln für Client-Anzeige), `docs/systeme/Battle.md` | `Config/Battle.luau` |
| 17 Handel | `src/server/Services/TradeService/**`, `src/shared/Config/Trade.luau` (neu), `docs/systeme/Trade.md` | – |
| 18 Labor | `src/server/Services/LabService/**`, `src/shared/Config/Lab.luau` (neu), `docs/systeme/Lab.md` | – |
| 19 Leveln | `src/server/Services/LevelingService/**`, `docs/systeme/Leveling.md` | `Config/Leveling.luau` |
| 20 Robux | `src/server/Services/MonetizationService/**`, `src/server/Services/SeasonPassService/**`, `docs/systeme/Monetization.md` | `Config/Monetization.luau`, `Config/SeasonPass.luau` |
| 21 Begleiter | `src/server/Services/CompanionService/**`, `src/client/Controllers/CompanionController/**`, `docs/systeme/Companions.md` | `Config/Companions.luau` |
| 22 Park | `src/server/Services/ParkService/**`, `src/shared/Config/Park.luau` (neu), `docs/systeme/Park.md` | – |
| 23 Lexikon/Bestenlisten | `src/server/Services/LexiconService/**`, `src/server/Services/LeaderboardService/**`, `src/shared/Config/Leaderboards.luau` (neu), `docs/systeme/Lexicon.md`, `docs/systeme/Leaderboards.md` | – |

Alles andere nur lesen. `Config/Economy.luau` lesen alle, ändert keiner – Änderungsvorschläge in die Rückmeldung.
Keine UI bauen (kommt in Welle 3), ausser Agent 21 (Begleiter laufen client-seitig) und Agent 22 (Park-Aufbau in der Welt).
Nichts installieren, nichts committen.
