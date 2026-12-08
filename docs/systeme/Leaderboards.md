# Bestenlisten (LeaderboardService)

Agent 23. Code: `src/server/Services/LeaderboardService/` (`init.luau`, `Scores.luau`, `Names.luau`), Konfiguration: `src/shared/Config/Leaderboards.luau` (nicht in `Config/init.luau` eingetragen, laden mit `require(ReplicatedStorage.Shared.Config.Leaderboards)`).

## Die vier Listen

| ID | Anzeige | Wert | Quelle im Profil | OrderedDataStore |
|---|---|---|---|---|
| `Wins` | Meiste Siege | belohnte Siege (Fehler-Runde C) | `stats.rewardedWins` (Ersatz: `battle.wins`) | `DinoLB_Wins_v1` |
| `Collection` | Seltenste Sammlung | Sammlungswert (Formel unten) | berechnet aus `dinos`, auch als `stats.rarityScore` gespeichert | `DinoLB_Collection_v1` |
| `Level` | Höchstes Dino-Level | höchstes je erreichtes Level | `stats.highestLevel` (pflegt der Daten-Dienst) | `DinoLB_Level_v1` |
| `Rebirths` | Meiste Rebirths | Anzahl Rebirths (neu 07.12.2026) | `rebirth.count` (Ersatz: `stats.rebirths`) | `DinoLB_Rebirths_v1` |

Nach einem Rebirth sind alle Dinos weg: Der Wert `Collection` fällt dann auf 0 (gewollt, Lexikon bleibt).
Die Lobby-Wand zeigt vier Tafeln; ihre Breite wächst mit der Anzahl (`BoardHall.luau`).

Schlüssel im Store = `tostring(UserId)`. Der Store-Name darf nach dem Start nicht geändert werden. Wer die Listen zurücksetzen will, erhöht bewusst das Suffix (`_v2`); der Dienst schreibt dann alle Werte von selbst neu (siehe "Was schon geschrieben ist").

**Meiste Siege (Fehler-Runde C):** Es zählen nur Siege, die eine Belohnung bekommen. `BattleService.grantRewards`
erhöht nach `Data.recordBattleResult` den Zähler `profile.stats[Leaderboards.wins.statKey]` (`rewardedWins`, über
`Data.incrementStat`), wenn der Sieg nicht `rewards.noReward` ist. Nicht gezählt: Tagesgrenzen (pro Gegner, Bot, Raid),
Aufgeben/Verlassen ohne Mindestdauer oder Schaden, Gegner hat nicht getippt (AFK), Freundeskämpfe (zählen gar nicht
in die Bilanz). `battle.wins` zählt weiter jeden Sieg (eigene Bilanz, Tutorial, Abzeichen).
Alter Spielstand ohne Zähler: Die Liste zeigt bis zum nächsten Sieg `battle.wins` (`Scores.winsValue`). Beim nächsten
Sieg setzt BattleService den Zähler einmal auf die bisherigen Siege (`battle.wins - 1`, ohne den gerade gezählten)
und zählt ab da nur belohnte. Alte unbelohnte Siege bleiben also drin (kein Rückrechnen möglich).

Gleichstand: Ein OrderedDataStore kann Gleichstände nicht auflösen; bei gleichem Wert ist die Reihenfolge Zufall. Das trifft vor allem Level 999 (Max-Level). Bei Bedarf später den Wert um einen zweiten Teil erweitern (z. B. `level * 1000 + Fossilien-Anzahl`).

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
2. **Die Summe ist nach oben begrenzt** (124 Dinos × 7 Varianten + 50 Hybride × 1 = 918 Kombinationen; Hybride haben nie eine Variante). Rechnerisch (Skript im Scratchpad, aus den Config-Dateien) ist der Maximalwert 572'962,5 Punkte (noch mit 7 Varianten je Hybrid gerechnet, also etwas zu hoch; die Anteile unten ändern sich dadurch kaum). Alle Gewöhnlich- und Ungewöhnlich-Dinos (die 100 normalen Dinos, alle 7 Varianten) zusammen machen **0,51 %** davon aus; Rare 1,3 %, Epic 7,7 %, Legendary 35,1 %, Mythic 19,2 %, Secret 36,0 %. Die Liste wird also von Legendär, Mythisch und Secret (und Rainbow/Galaxy-Varianten) entschieden.
3. **Eine seltene Variante schlägt Masse**: ein Rainbow-Common (10) ist so viel wert wie ein normaler Rare.
4. Hybride zählen mit ihrer Seltenheit (viele sind Legendär). Das belohnt das Labor, ist aber gewollt: Hybride sind Sammlungsziel. Wer das nicht will, setzt `collection.topN` (nur die N wertvollsten verschiedenen Karten, Standard 0 = alle).

Rundung: Summe auf eine ganze Zahl gerundet (OrderedDataStore speichert nur ganze Zahlen). Nicht-endliche oder negative Werte werden zu 0, Obergrenze `maxValue` = 1e15.

## Wie Werte entstehen und geschrieben werden

1. **Neu berechnen** (billig, aus dem Profil) bei `Data.ProfileChanged` mit `dinos`, `trade` oder `battle`, bei `BattleService.BattleEnded` (alle Spieler, die im Ergebnis stecken; falls der Dienst oder das Signal fehlt, nur Log) und beim Laden/Verlassen. Gerechnet wird höchstens alle 5 s pro Spieler (Takt).
2. `stats.rarityScore` wird per `Data.setStat` aktualisiert (Vorgabe aus `docs/speichern.md`).
3. **Nur bei Änderung schreiben:** Der Dienst merkt sich im Profil (`extra.Leaderboard[<storeName>] = zuletzt geschriebener Wert`), was schon in der Liste steht. Beim Beitritt gibt es daher **keinen** Schreibvorgang, wenn sich nichts geändert hat. Wer noch 0 hat, wird gar nicht geschrieben (steht nicht in der Liste).
4. **Gedrosselt:** pro Spieler und Liste höchstens ein Schreibvorgang alle 180 s, höchstens 6 pro 5-s-Takt, und nur wenn das Budget (`GetRequestBudgetForRequestType(SetIncrementSortedAsync)`) über der Reserve (8) liegt.
5. **Beim Verlassen** (`Data.ProfileReleasing`): Endwerte aus dem Profil, sofort schreiben ohne Mindestabstand, 3 Versuche (Pause 2 s, 4 s), wartet bis 10 s auf Budget. Reserve dafür nur 2.
6. **Beim Herunterfahren** (`BindToClose`): offene Werte schreiben, höchstens 12 s warten (Data braucht bis 25 s parallel; Roblox erlaubt 30 s).
7. Schreibfehler: Wert bleibt vorgemerkt, nächster Versuch nach 60 s. Warnungen im Log höchstens einmal pro Minute.

Was schon geschrieben ist: Ein Spieler, der den Server verlässt, schreibt den Endwert, aber das Profil ist dann schon freigegeben (kein `extra`-Update mehr). Beim nächsten Beitritt wird dieser Wert deshalb **einmal** erneut geschrieben, wenn er sich vom zuletzt im Profil bestätigten Wert unterscheidet. Das ist gewollt (lieber ein Schreibvorgang zu viel als eine verlorene Aktualisierung).

## Budget-Rechnung (50 Spieler pro Server)

Roblox-Grenzen je Server und Minute (laut Roblox-Doku zum Zeitpunkt des Schreibens, bitte vor dem Start in der aktuellen Doku prüfen):

| Anfrageart | Grenze | bei 50 Spielern |
|---|---|---|
| `SetIncrementSortedAsync` (Schreiben) | 30 + 5 × Spieler | **280 / min** |
| `GetSortedAsync` (Top-Liste lesen) | 5 + 2 × Spieler | **105 / min** |

(Die Profile des Daten-Dienstes laufen über `UpdateAsync`/`GetAsync`, ein getrenntes Budget. Es gibt keinen Konflikt.)

- **Schreiben, Dauerlast:** 50 Spieler × 4 Listen (seit 07.12.2026 mit Rebirths), jede höchstens alle 180 s = **67 / min** (24 % des Budgets; Rebirths ändern sich selten). Das ist der Worst Case, bei dem sich *jeder* Wert *ständig* ändert. Realistisch ändern sich Siege alle paar Minuten, Level selten, Sammlung bei jedem Ziehen (aber wegen der Drosselung nur alle 180 s).
- **Beitritts-Spitze:** 0 Schreibvorgänge bei unverändertem Stand (siehe oben); höchstens 4 pro Beitritt, wenn der Stand abweicht. Selbst 50 Beitritte in einer Minute (200) bleiben im Budget.
- **Herunterfahren:** höchstens 200 Schreibvorgänge in 12 s, wenn bei allen 50 Spielern alle 4 Werte noch offen sind (unter der Minutengrenze 280; STUDIO-TEST bei vollem Server). Das ist ein Ausnahmefall (in Wahrheit nur geänderte Werte) und liegt im angesammelten Budget (das Roblox-Budget füllt sich bis zur Minutengrenze auf).
- **Lesen:** 4 Listen alle 300 s (+ bis 30 s Zufall) = 0,8 / min, also unter 1 % des Budgets. Die Daten kommen aus dem Zwischenspeicher des Servers; Clients lösen **keinen** DataStore-Zugriff aus.
- **Namen:** `Players:GetNameFromUserIdAsync` hat kein DataStore-Budget, ist aber ein Web-Aufruf. Höchstens 150 neue Namen pro Lese-Runde, 0,2 s Pause dazwischen, Ergebnisse (auch Fehler, 10 Minuten) zwischengespeichert. Bis ein Name da ist, steht "Unbekannt".

## Fehlerverhalten

- **Studio ohne API-Zugriff** (`studioMode = "auto"`): Ein Probe-Lesezugriff schlägt fehl, der Dienst schaltet die Bestenlisten aus und schreibt **eine** Warnung ins Log. `GetBoards` liefert `enabled = false`, `reason = "..."` und leere Listen; die eigenen Werte (`me`) und `stats.rarityScore` werden weiter berechnet. `studioMode = "off"`: immer aus, `"on"`: immer versuchen.
- **Live-Ausfall des DataStores:** Schreiben bleibt vorgemerkt und wird wiederholt, Lesen behält die letzte Liste (`stale = true` im Payload) und versucht es nach 45 s, 90 s, ... bis zum normalen Intervall wieder. Das Spiel selbst läuft weiter; der Daten-Dienst ist unabhängig.
- Ein Fehler beim Berechnen eines Spielers betrifft nur diesen Spieler (pcall, Log).
- Kein `BattleService` / kein `BattleEnded` (Agent 16 noch nicht fertig): Siege werden trotzdem über `Data.ProfileChanged("battle")` erkannt (`recordBattleResult`). Der Dienst hängt sich nur zusätzlich an das Signal, falls es existiert.

## Manipulation

- Der Client kann nur `GetBoards` aufrufen. Es gibt keinen Parameter und keinen Schreibweg vom Client. Aufrufe sind auf 0,5/s begrenzt (Burst 1; bei Überschreitung `nil`).
- Alle Werte stammen aus dem Profil auf dem Server. Dort entscheiden Kampf, Ziehen, Leveln (`Data.recordBattleResult`, `addDino`, `setDinoProgress`). Der Dienst schreibt ausserdem nie einen Wert, der nicht endlich, nicht ganzzahlig oder grösser als `maxValue` ist.
- Rest-Risiko ausserhalb dieses Dienstes: Win-Trading unter Freunden. Der Freundeskampf gibt standardmässig keine Siege/Belohnung (Boss-Notizen, Agent 16); Handel verschiebt nur Besitz (Sammlungswert wandert, entsteht nicht neu).

## Remotes (System `Leaderboard`, `ReplicatedStorage.Remotes.Leaderboard`)

| Name | Art | Richtung | Parameter | Inhalt |
|---|---|---|---|---|
| `GetBoards` | RemoteFunction | Client fragt | keine | Payload (unten) oder `nil` bei zu vielen Anfragen |
| `Updated` | RemoteEvent | Server → alle Clients | Payload | nach jedem Lesen der Listen (alle ca. 5 Minuten, jeder Spieler mit seinem `me`) |

Payload:

```lua
{
	enabled = true,          -- false: Bestenlisten aus (Studio ohne API), dann `reason` = Text
	reason = nil,
	ready = true,            -- false, bis der Server die Listen zum ersten Mal gelesen hat
	stale = false,           -- true: letztes Lesen fehlgeschlagen, Daten sind älter als refreshSeconds
	updatedAt = 1765000000,  -- os.time() des letzten Lesens (0 = noch nie)
	refreshSeconds = 300,
	topCount = 100,
	order = { "Wins", "Collection", "Level" },
	boards = {
		Wins = {
			id = "Wins", displayName = "Meiste Siege", description = "...", unitLabel = "Siege",
			entries = { { rank = 1, userId = 123, name = "Spielername", value = 842 }, ... }, -- bis zu 100
		},
		Collection = { ... }, Level = { ... },
	},
	me = {                    -- nur in der Antwort/dem Ereignis für diesen Spieler
		Wins = { value = 17, rank = nil },   -- rank = nil: nicht in den Top 100
		Collection = { value = 2340, rank = 58 },
		Level = { value = 41, rank = nil },
	},
}
```

Grösse: höchstens 3 × 100 Einträge à ca. 40 Byte = ca. 12 KB pro Spieler und Runde, also ca. 600 KB pro 5 Minuten bei 50 Spielern (unkritisch).

`me.*.value` ist der live berechnete Wert (kann dem Listenwert vorauslaufen, weil nur alle 180 s geschrieben und alle 300 s gelesen wird). Die UI zeigt das als "Dein Wert".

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

Jede Tafel gehört zu einer Liste: z. B. per Attribut am Tafel-Part `BoardId = "Wins" | "Collection" | "Level"`. Die Reihenfolge und Texte (`displayName`, `description`, `unitLabel`) stehen im Payload.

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
| `LeaderboardService.getValues(player)` | zuletzt berechnete Werte `{ Wins, Collection, Level }` |
| `LeaderboardService.isEnabled()` | Bestenlisten aktiv? |
| `LeaderboardService.BoardsUpdated:Connect(fn(payload))` | nach jedem Lesen |

## Gesetzte Werte (alle in `Config/Leaderboards.luau`)

| Wert | Standard |
|---|---|
| Plätze pro Liste (`topCount`) | 100 |
| Lesen: Intervall / Zufall / erster Lesezeitpunkt / Pause zwischen Listen | 300 s / 0–30 s / 3 s / 2 s |
| Lesen: Wartezeit nach Fehler | 45 s, verdoppelt bis 300 s |
| Schreiben: Mindestabstand pro Spieler und Liste | 180 s |
| Schreiben: Takt / max. pro Takt | 5 s / 6 |
| Budget-Reserve normal / beim Verlassen | 8 / 2 |
| Schreiben: Wiederholung im Betrieb | nach 60 s |
| Verlassen: Versuche / Pause / max. Budget-Wartezeit | 3 / 2 s (verdoppelt) / 10 s |
| Herunterfahren: max. Wartezeit | 12 s |
| Namen: Zwischenspeicher / Pause / max. pro Runde / Fehler-Sperre | 1000 / 0,2 s / 150 / 600 s |
| Studio-Modus | `auto` |
| Varianten-Faktoren | 1 / 1,5 / 2 / 3 / 4 / 6 / 10 |
| `collection.topN` | 0 (alle verschiedenen Karten) |
| `wins.statKey` (Zähler "Meiste Siege") | `rewardedWins` |
| Obergrenze Wert | 1e15 |

## Unsicherheiten

- Die Roblox-Budgetgrenzen oben sind aus dem Gedächtnis der Doku übernommen; die Formel im Dienst nutzt aber nur `GetRequestBudgetForRequestType` (echter Wert zur Laufzeit), nicht die Zahlen.
- Das Ergebnis von `BattleService.BattleEnded` ist nicht bekannt (Agent 16 baut es gleichzeitig). Der Dienst sucht darin generisch nach `Player`-Instanzen (bis Tiefe 3) und verlässt sich im Kern auf `Data.ProfileChanged("battle")`.
- Die Formel und die Varianten-Faktoren sind ein Vorschlag (Designer bestätigen). Sie sind reine Konfiguration.
- Level-Liste und Gleichstand: siehe oben. `stats.highestLevel` ist ein Höchstwert "je erreicht"; ein Dino, der später verkauft wird, zählt weiter.
- Nichts davon wurde in Roblox Studio ausgeführt (kein Compiler vorhanden). Luau-Syntax und Typen sind von Hand geprüft.
