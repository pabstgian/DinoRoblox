# Spielstand speichern (Agent 4)

Der Spielstand-Dienst ist der **einzige** Weg, Spielerdaten zu lesen und zu ändern.
Alle anderen Server-Systeme (Ziehen, Kampf, Handel, Labor, Leveln, Robux, Begleiter, Park, Lexikon,
Bestenlisten) bauen darauf auf.

```lua
local Data = require(game:GetService("ServerScriptService").Server.Data)
```

Ziele: keine Datenverluste, kein Duplizieren von Dinos oder Währung, nie zwei Server gleichzeitig am
selben Spielstand.

**Stand:** Der Code ist geschrieben und von Hand gegengelesen, aber noch **nicht in Roblox Studio
gelaufen** (hier gibt es keinen Luau-Compiler). Die Testliste steht in Abschnitt 10.

---

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/shared/Types/Profile.luau` | Typen (`Profile`, `DinoInstance`, ...), `SCHEMA_VERSION`, `createDefault()` |
| `src/server/Data/init.luau` | Öffentliche API (das, was andere Systeme aufrufen). Startet den Dienst. |
| `src/server/Data/DataConfig.luau` | DataStore-Namen, Intervalle, Grenzen, Kick-Texte |
| `src/server/Data/Sessions.luau` | Laden, Sitzungssperre, Autosave, Speichern beim Verlassen, BindToClose |
| `src/server/Data/Trade.luau` | Handel über zwei Profile (Journal-Verfahren) |
| `src/server/Data/ProfileOps.luau` | Alle Änderungen am Profil als geprüfte Operationen ohne Wartezeit |
| `src/server/Data/Migrations.luau` | Schema-Migration, fehlende Felder ergänzen, Aufräumen nach dem Laden |
| `src/server/Data/Store.luau` | DataStore-Aufrufe mit Wiederholungen, Backoff, Budget-Prüfung; Wahl echter Store oder Mock |
| `src/server/Data/MockDataStore.luau` | Speicher im Arbeitsspeicher für Studio ohne API-Zugriff |
| `src/server/Data/Util.luau`, `Signal.luau` | Hilfsfunktionen, Signal |

**Start:** Der Dienst startet sich beim ersten `require()` selbst. `Main.server.luau` lädt nur den
Ordner `Services`. Sobald irgendein Service `Server.Data` lädt, läuft der Dienst. Spieler, die schon
vorher da waren, werden nachgeladen. Es ist kein eigener Aufruf nötig.

---

## 2. Was gespeichert wird

Ein DataStore-Schlüssel pro Spieler: Store `DinoProfiles_v1`, Schlüssel `Player_<UserId>`.

```
{
  meta = { lock = { jobId, sessionId, placeId, acquiredAt, lastSeen } | nil,
           lastSessionId, createdAt, saveCount, lastSaveAt, loadCount },
  data = <Profil>
}
```

Das Profil (`Types/Profile.luau`):

| Feld | Inhalt |
|---|---|
| `schemaVersion` | Version des Schemas (aktuell 1). Neue Felder mit Standardwert (`battle.daily`, `playtime`, `mailbox`) ergänzt `reconcile` beim Laden, ohne neue Version; `sanitize` räumt sie auf |
| `dinos` | Sammlung: `uid -> DinoInstance` (`uid`, `dinoId`, `variant`, `level`, `xp`, `fossilized`, `isHybrid`, `obtainedAt`, `locked?`, `tradeId?`, `traded?`) |
| `inventorySlots` | Anzahl Inventarplätze (schrumpft nie) |
| `team` | bis zu 3 uids |
| `companions`, `companionSlots` | Begleiter-uids und Anzahl Slots |
| `park.placements` | `Platz -> { uid, x?, z?, rotation? }` |
| `lexicon.dinos`, `lexicon.hybrids` | `ID -> { Variante -> true }` |
| `battle` | `wins`, `losses`, `winStreak`, `bestWinStreak`, `luckWins`, `daily = { day, pairs = { [UserId als Text] = Anzahl }, bot, raid }` (Tageszähler für belohnte Kämpfe, neu 07.12.2026; ohne neue Schema-Version, weil ein neues Feld mit Standardwert beim Laden ergänzt wird; `sanitize` räumt es auf; BattleService setzt ihn bei neuem UTC-Tag zurück) |
| `currency` | Zweitwährung (ganze Zahl, nie negativ) |
| `seasonPass` | `seasonId`, `xp`, `premium`, `claimedFree`, `claimedPremium` |
| `potions` | `Trank-ID -> { expiresAt (Server-Unixzeit), stock }` |
| `receipts` | verarbeitete `PurchaseId`s (die letzten 200) |
| `settings` | u. a. `victoryAnimation` |
| `tutorial` | `step`, `completed`, `flags` |
| `stats` | `highestLevel`, `rarityScore`, `totalDraws`, `fusions`, `tradesCompleted`, `fossilized`, eigene |
| `fossilTrophies`, `trophies` | Fossil-Trophäen und sonstige Trophäen |
| `pendingTrades` | vom Dienst verwaltet: vorbereitete, noch nicht abgeschlossene Handel |
| `playtime` | `{ day, seconds, claimed }`: Spielzeit-Belohnungen (neu 07.12.2026, fast-paced). `day` = UTC-Tag (`os.time() // 86400`, 0 = noch nie), `seconds` = aktive Sekunden an diesem Tag, `claimed` = abgeholte Stufen in Minuten. PlaytimeService setzt das Feld bei neuem UTC-Tag zurück. Doku `docs/systeme/PlaytimeRewards.md` |
| `mailbox` | Abhol-Fach: Liste `{ kind, rarity?, count?, potionId?, passKey?, seconds?, amount? }`, höchstens `PlaytimeRewards.mailboxMax` (50) Einträge. Hält Belohnungen, die nicht sofort ausgeliefert werden konnten (Inventar voll, Tageswechsel). Gleiche Einträge werden zusammengelegt |
| `rebirth` | `{ count, lastAt, spent }`: Anzahl Rebirths (0–999, `DataConfig.MaxRebirths`), Zeit des letzten Rebirths (Server-Unixzeit), insgesamt bezahlte Fossilien (neu 07.12.2026, ohne neue Schema-Version; `sanitize` klemmt die Werte). Doku `docs/systeme/Rebirth.md` |
| `worlds` | `{ unlocked = { Portal-ID, ... } }`: offene Welten, Start `{ "Trias" }` (neu 07.12.2026, ohne neue Schema-Version). `sanitize` entfernt unbekannte und doppelte IDs (höchstens `DataConfig.MaxWorlds` = 16) und setzt die Startwelt, falls sie fehlt. Bestehende Profile bekommen beim ersten Laden alle Welten, die ihr Glück schon erreicht (RebirthService, Grund `migration`) |
| `extra` | Reserve für spätere Systeme (ein Unterschlüssel pro System) |

Zwei Sperren pro Dino, die nichts miteinander zu tun haben:
- `locked = true`: vom **Spieler** gesetzter Schutz (Favorit). Nicht verkaufbar, nicht handelbar.
- `tradeId = "<Trade-ID>"`: vom **Dienst** gesetzt, solange der Dino in einem laufenden Handel steckt.
  Solange gesetzt, lässt sich der Dino nicht entfernen, nicht leveln und nicht neu ins Team setzen.

Herkunft (Sicherheit C2 08.12.2026): `traded = true` setzt `ProfileOps.applyTrade` bei jedem Dino, den ein Spieler über
den Handel bekommt. Getauschte Dinos zählen nicht für die Bestenlisten "Seltenster Dino" und das Wochen-Level
(`docs/systeme/Sicherheit.md` S13). Sonst keine Wirkung. Fehlt das Feld, ist der Dino selbst erhalten.

Die **uid** eines Dinos erzeugt immer der Server (32 Hex-Zeichen aus einer GUID). Sie bleibt beim
Handel gleich. Der Client kann keine uid erfinden.

---

## 3. Architektur in Kurzform

1. **Sitzungssperre im Datensatz.** Wer ein Profil lädt, schreibt im selben `UpdateAsync` seine
   Sperre (`jobId` + eindeutige `sessionId` + Zeitstempel) hinein. Lesen und Sperren ist ein einziger
   unteilbarer Schritt.
2. **Geschrieben wird nur mit eigener Sperre.** Jedes Speichern ist ein `UpdateAsync`, das zuerst
   prüft, ob die Sperre im Datensatz noch dieser Sitzung gehört. Wenn nicht: nichts schreiben,
   Sitzung beenden, Spieler kicken.
3. **Ein Schreibvorgang pro Sitzung gleichzeitig.** Autosave, `saveNow`, Handel und das letzte
   Speichern laufen nacheinander. Jeder schreibt eine Momentaufnahme. Ein älterer Stand kann nie
   einen neueren überschreiben.
4. **Eine Sitzung pro Spieler und Server.** Tritt ein Spieler demselben Server wieder bei, während
   seine alte Sitzung noch speichert, wartet das neue Laden darauf.
5. **Änderungen warten nie.** Alle Operationen in `ProfileOps` prüfen erst alles und ändern dann
   alles, ohne Wartezeit dazwischen. Dadurch sind sie unteilbar.
6. **Handel über ein Journal.** Ein einziger Schreibvorgang entscheidet für beide Spieler
   (Abschnitt 6).
7. **Im Zweifel kicken, nie raten.** Ein Profil wird nur benutzt, wenn das Laden sicher geklappt
   hat. Standarddaten werden nur geschrieben, wenn der DataStore sicher gemeldet hat, dass es noch
   keinen Datensatz gibt.

Die Funktionen innerhalb von `UpdateAsync` warten nie und setzen ihre Ergebnis-Variablen bei jedem
Aufruf neu, weil Roblox sie bei gleichzeitigen Schreibern mehrmals aufrufen kann.

---

## 4. Abläufe

### Beitritt

1. Sitzung im Zustand `loading` anlegen.
2. Warten, falls auf diesem Server noch eine alte Sitzung desselben Spielers speichert (höchstens 90 s).
3. `UpdateAsync` auf den Datensatz:
   - kein Datensatz: neues Standardprofil + Sperre schreiben
   - Datensatz unlesbar oder von neuerer Spielversion: nichts schreiben, Kick
   - fremde, frische Sperre: nichts schreiben, 6 s warten, erneut versuchen (höchstens 72 s, dann Kick mit Hinweis)
   - keine Sperre, verwaiste Sperre (älter als 180 s) oder Sperre dieses Servers: Sperre übernehmen
4. Migration, fehlende Felder ergänzen, aufräumen (`Migrations.prepare`). Scheitert das: Sperre
   lösen, Kick, nichts überschrieben.
5. Offene Handel über das Journal klären (Abschnitt 6).
6. Zustand `active`, Signal `ProfileLoaded`.

Ging der Spieler während des Ladens, wird der geladene Stand zurückgeschrieben und die Sperre gelöst.

### Laufender Betrieb

- Autosave alle 60 s pro Spieler. Jeder Autosave erneuert `lastSeen` der Sperre.
- `saveNow(player)` für wertvolle Momente (höchstens alle 10 s pro Spieler wirklich ein Schreibvorgang).
- Handel und Käufe speichern sofort und ohne diese Bremse.

### Verlassen

1. Signal `ProfileReleasing` (letzte Gelegenheit für Änderungen, ohne Wartezeit).
2. Zustand `releasing`: die API nimmt nichts mehr an.
3. Laufenden Handel und laufenden Schreibvorgang abwarten.
4. Letztes Speichern, das im selben Schritt die Sperre löst. Bei Fehlern Wiederholung bis 120 s.
5. Zustand `released`.

### Server fährt herunter (`BindToClose`)

Alle Sitzungen werden gleichzeitig freigegeben (je ein `UpdateAsync`). Zeitlimit 25 s (Roblox
erlaubt 30 s). Wiederholungen hören am Zeitlimit auf.

### Absturz

Nichts von oben läuft. Im DataStore liegt der Stand des letzten erfolgreichen Speicherns (höchstens
ein Autosave-Intervall alt, bei wertvollen Ereignissen dank `saveNow` aktueller) und die Sperre des
toten Servers. Die Sperre gilt nach 180 s ohne Erneuerung als verwaist und wird beim nächsten Laden
übernommen. Bis dahin wird der Spieler mit einem Hinweis gekickt («in ein bis drei Minuten erneut
beitreten»).

### Serverwechsel

Server A speichert und löst die Sperre beim Verlassen (normal unter 2 s). Server B sieht bis dahin
die frische Sperre von A, schreibt nichts und versucht es alle 6 s erneut. Sobald A fertig ist,
bekommt B den aktuellen Stand. B liest also nie einen Stand, den A noch überschreiben könnte.

---

## 5. Fehlerfälle

| Fall | Was passiert | Warum nichts verloren oder doppelt ist |
|---|---|---|
| **Server-Absturz mitten im Handel**, vor dem Journal-Eintrag | Beim nächsten Laden findet der Dienst den offenen Handel im Profil, aber keinen Journal-Eintrag. Er trägt selbst «aborted» ein und löst die Sperren der Dinos. | Vor dem Journal-Eintrag wurde nichts übertragen, die Dinos waren nur gesperrt. Der «aborted»-Eintrag verhindert, dass irgendwer den Handel später noch beschliesst. |
| **Server-Absturz mitten im Handel**, nach dem Journal-Eintrag | Beide Profile haben den offenen Handel schon gespeichert (das ist Bedingung für den Journal-Eintrag). Beim nächsten Laden liest jede Seite «committed» und führt den Handel aus. | Die Entscheidung liegt in genau einem Datensatz. Das Ausführen ist an den Eintrag `pendingTrades` gebunden und wirkt pro Profil genau einmal. |
| **Zwei Server gleichzeitig** (schneller Serverwechsel) | Der neue Server sieht die frische Sperre des alten, schreibt nichts und wartet. Nach der Freigabe lädt er den aktuellen Stand. Dauert es länger als 72 s: Kick mit Hinweis. | Lesen und Sperren ist ein unteilbarer Schritt. Der alte Server schreibt nur, solange die Sperre ihm gehört. |
| **Alter Server hängt** und hält die Sperre | Nach 180 s ohne Erneuerung übernimmt der neue Server. Meldet sich der alte später, schlägt sein Speichern fehl (Sperre gehört ihm nicht mehr), er schreibt nichts und kickt den Spieler. | Der alte Server kann den neueren Stand nicht überschreiben. Verloren ist höchstens, was der alte Server seit seinem letzten Speichern nicht mehr schreiben konnte. |
| **DataStore-Ausfall beim Laden** | 3 Aufrufe mit je 4 Versuchen (Backoff 1, 2, 4 s), dann Kick: «Spielstand konnte nicht geladen werden». | Es wird nie mit einem leeren Profil weitergespielt. Standarddaten entstehen nur, wenn der DataStore sicher «kein Datensatz» gemeldet hat. |
| **Datensatz unlesbar** oder falsche Datentypen | Kick, deutliche Warnung im Server-Log. | Nichts wird überschrieben. Der Datensatz kann über die Versionen des DataStores von Hand geprüft werden. |
| **DataStore-Ausfall beim Speichern** (Autosave) | Der Stand bleibt im Arbeitsspeicher, nächster Versuch nach 15 s. | Solange der Server läuft, ist nichts verloren. |
| **DataStore-Ausfall beim Verlassen** | Wiederholung bis 120 s. Tritt der Spieler in der Zeit demselben Server wieder bei, wartet er darauf. Scheitert alles: Warnung im Log. | Verloren ist dann der Fortschritt seit dem letzten erfolgreichen Speichern (Restrisiko, Abschnitt 9). Dupliziert wird nichts: Ein Handel war schon vor seiner Entscheidung in beiden Profilen gespeichert. |
| **Spieler verlässt während Autosave** | Das letzte Speichern wartet, bis der Autosave fertig ist, macht dann eine neue Momentaufnahme und löst die Sperre. | Schreibvorgänge einer Sitzung laufen nacheinander. Das letzte Speichern ist immer das letzte. |
| **Spieler verlässt, bevor das Laden fertig ist** | Das Laden merkt es an jedem Prüfpunkt, schreibt den geladenen Stand zurück und löst die Sperre. | Der Stand wurde nicht verändert. Die Sperre bleibt nicht hängen. |
| **Spieler tritt demselben Server sofort wieder bei** | Das neue Laden wartet auf die alte Sitzung. Jede Sitzung hat eine eigene `sessionId`. | Ein verspäteter Schreibvorgang der alten Sitzung passt nicht zur neuen Sperre und schreibt nichts. |
| **BindToClose mit vielen Spielern** | Alle Profile werden gleichzeitig gespeichert, je ein Schreibvorgang. Budget: 60 + 10 pro Spieler pro Minute, es reicht also für alle. | Jede Sitzung braucht genau einen Aufruf. Was am Zeitlimit nicht fertig ist, verhält sich wie ein Absturz. |
| **Doppelte ProcessReceipt-Aufrufe** | `processReceipt` schaut zuerst nach der `PurchaseId`. Ist sie verbucht, wird die Belohnung nicht nochmals vergeben. | Belohnung und Beleg werden im selben unteilbaren Schritt gesetzt und zusammen gespeichert. Entweder ist beides gespeichert oder keins. |
| **ProcessReceipt, aber Speichern scheitert** | Rückgabe `false`, also `NotProcessedYet`. Roblox ruft später erneut auf. | Stürzt der Server vorher ab, fehlen Belohnung und Beleg zusammen, und der nächste Aufruf vergibt genau einmal. Überlebt der Server, ist der Beleg da, und der nächste Aufruf speichert nur noch. |
| **Verbindung bricht beim Ziehen ab** | `addDino` hat die Karte schon im Profil auf dem Server. Das letzte Speichern schreibt sie. | Der Client ist am Speichern nicht beteiligt. Für sehr seltene Karten zusätzlich `saveNow`, das schützt auch vor einem Server-Absturz. |
| **Fehler von UpdateAsync, obwohl geschrieben wurde** | Jeder Aufrufer ist so gebaut, dass eine Wiederholung nichts doppelt macht (Sperre gehört schon dieser Sitzung, Freigabe schon erfolgt, Journal-Eintrag schon da). | Bei jeder Wiederholung wird zuerst der aktuelle Stand gelesen. |

---

## 6. Handel über zwei Profile

### Das Problem

DataStores können nicht zwei Schlüssel in einem Schritt ändern. Speichert man erst A und dann B und
stürzt der Server dazwischen ab, ist ein Dino doppelt oder weg.

### Das Verfahren: Vorbereiten, Journal-Eintrag, Ausführen

1. **Prüfen** (ohne Wartezeit): Beide Profile geladen, Dinos vorhanden, nicht geschützt, nicht in
   einem anderen Handel, genug freie Plätze auf beiden Seiten.
2. **Vorbereiten:** In beiden Profilen bekommen die abzugebenden Dinos `tradeId`, und es entsteht ein
   Eintrag `pendingTrades[tradeId]` (Partner, eigene uids, Anzahl erwarteter Dinos). Beide Profile
   werden sofort gespeichert. Scheitert eines, wird alles zurückgenommen. Übertragen ist noch nichts.
3. **Beschliessen:** Ein einziges `UpdateAsync` legt im Store `DinoTradeJournal_v1` den Eintrag
   `Trade_<tradeId>` an, mit `status = "committed"` und den vollständigen Dinos beider Seiten.
   **Dieser eine Schritt entscheidet.** Der Eintrag wird nur geschrieben, wenn noch keiner da ist
   (wer zuerst schreibt, gewinnt).
4. **Ausführen:** In beiden Profilen ohne Wartezeit: eigene Dinos weg (auch aus Team, Begleitern,
   Park), fremde dazu (gleiche uid, automatisch im Lexikon), `pendingTrades`-Eintrag weg. Beide
   Profile werden sofort gespeichert.
5. **Aufräumen:** Jede Seite vermerkt im Journal, dass ihr Abschluss gespeichert ist. Sind beide
   fertig, wird der Journal-Eintrag gelöscht.

**Nach einem Absturz:** Wer ein Profil mit `pendingTrades` lädt, fragt das Journal:
- `committed`: ausführen (Schritt 4)
- `aborted`: Sperren lösen
- kein Eintrag: selbst `aborted` eintragen, dann Sperren lösen

Der letzte Punkt ist wichtig: Ein alter, hängender Server kann den Handel danach nicht mehr
beschliessen, weil sein Schreibversuch den vorhandenen Eintrag findet. Beide Seiten lesen immer
dieselbe Entscheidung.

Ist das Journal gerade nicht erreichbar, bleiben die Dinos gesperrt (`executeTrade` liefert
`"pending"`). Ein Hintergrund-Prüfer versucht es alle 30 s erneut.

### Warum dieses Verfahren

- **Nur Besitz per uid prüfen** reicht nicht: Es erkennt ein Duplikat erst, wenn beide Profile
  nebeneinander liegen, und kann einen verlorenen Dino nicht zurückholen.
- **Journal ohne Vorbereitung** reicht nicht: Nach einem Absturz wüsste ein Profil nicht, dass es
  noch einen Handel nachholen muss. Man müsste bei jedem Laden zusätzlich einen Index lesen.
- **Mit Vorbereitung** steht der Hinweis im Profil selbst, das ohnehin geladen wird. Zusätzliche
  Anfragen fallen nur an, wenn wirklich ein Handel offen ist.
- Die Entscheidung liegt in **genau einem** Schreibvorgang. Es gibt keinen Zustand, in dem der
  Handel für A gilt und für B nicht.
- Weil beide Profile den vorbereiteten Stand gespeichert haben, **bevor** beschlossen wird, enthält
  jeder später geladene Stand den offenen Handel. Auch wenn ein Profil nach dem Beschluss nicht mehr
  gespeichert werden konnte, wird der Handel beim nächsten Laden nachgeholt.

### Regeln für das Handelssystem (Agent 17)

- Der ganze Dialog (Angebot, Bestätigen, Sperrfrist vor dem Bestätigen) ist Sache des
  Handelssystems. Erst wenn beide endgültig bestätigt haben, ruft es **einmal** `executeTrade` auf.
- `executeTrade` wartet (meist unter 2 s). Es prüft alles selbst noch einmal.
- Bricht eine Seite ab oder geht ein Spieler vor dem Aufruf: einfach nicht aufrufen. Nichts wird
  übertragen.
- Geht ein Spieler während des Aufrufs, bevor beschlossen ist: Ergebnis `"cancelled"`, nichts
  übertragen. Ist schon beschlossen, gilt der Handel für beide.
- Pro Seite höchstens 12 Dinos. Eine Seite darf leer sein (Geschenk). Wer das nicht will, prüft es
  vor dem Aufruf.
- Währung wird nicht gehandelt.

```lua
local ok, code, side = Data.executeTrade(playerA, uidsVonA, playerB, uidsVonB)
if ok then
	-- beiden den Erfolg anzeigen
elseif code == "pending" then
	-- DataStore-Störung: "Der Handel wird noch geprüft. Die Dinos bleiben so lange gesperrt."
else
	-- nichts wurde übertragen; code und side ("A"/"B") sagen warum
end
```

| Rückgabe | Bedeutung |
|---|---|
| `true, "committed"` | ausgeführt |
| `false, <Code>, "A"/"B"` | Prüfung gescheitert: `notOwned`, `inTrade`, `locked`, `duplicate`, `tooMany`, `inventoryFull`, `pendingLimit`, `invalidArgument` |
| `false, "notLoaded"` / `"busy"` / `"emptyTrade"` / `"shuttingDown"` | nicht gestartet |
| `false, "saveFailed"` / `"cancelled"` / `"aborted"` | nichts übertragen |
| `false, "pending"` | Entscheidung offen, Dinos gesperrt, klärt sich automatisch |
| `false, "internalError"` | unerwarteter Fehler, Dinos gesperrt, klärt sich automatisch |

---

## 7. API-Referenz

Alle Funktionen sind Felder von `Data`. Wenn nichts anderes steht, **wartet die Funktion nicht**
und liefert `(ok, fehlercode)`. Ohne geladenes Profil liefert jede ändernde Funktion
`false, "notLoaded"`.

Mehrere nicht wartende Aufrufe direkt hintereinander sind zusammen unteilbar. Zwischen ihnen kann
kein Autosave und kein anderer Code laufen. Muster: erst alles prüfen, dann alles ändern.

### Zustand, Lesen, Signale

| Funktion | Zweck |
|---|---|
| `isLoaded(player)` | `true`, wenn das Profil benutzbar ist |
| `getProfile(player)` | Profil zum **Lesen** oder `nil`. Nie ändern, nach jedem Warten neu holen. |
| `waitForProfile(player, timeout?)` | **wartet**, bis geladen. `nil`, wenn der Spieler geht oder das Laden scheitert. |
| `ProfileLoaded:Connect(fn(player, profile))` | Profil ist geladen |
| `ProfileReleasing:Connect(fn(player, profile))` | direkt vor dem letzten Speichern. Änderungen nur sofort, ohne Wartezeit. |
| `ProfileChanged:Connect(fn(player, what))` | nach jeder Änderung. `what` = Bereich (`"dinos"`, `"currency"`, `"team"`, ...). Gedacht für die Anzeige beim Client. |
| `setDinoIdValidator(fn(dinoId, isHybrid))` | Zusatzprüfung für Dino-IDs. Ohne sie wird nur das Format geprüft. |
| `isUsingMockStore()` | `true`, wenn Studio den Mock benutzt |
| `readProfileAsync(userId)` | **wartet.** Liest das gespeicherte Profil eines abwesenden Spielers, ohne Sperre, nur zum Lesen. |

```lua
Data.ProfileLoaded:Connect(function(player, profile)
	print(player.Name, "hat", Data.getDinoCount(player), "Dinos")
end)

-- In einem Remote-Handler:
local profile = Data.getProfile(player)
if not profile then
	return -- noch nicht geladen
end
```

### Dinos und Inventar

| Funktion | Zweck |
|---|---|
| `addDino(player, spec)` | ein Dino. Rückgabe `(uid, nil, istNeuImLexikon)` oder `(nil, code)`. |
| `addDinos(player, specs)` | mehrere, alle oder keinen. Rückgabe `(uids, nil, istNeu[])`. |
| `removeDino(player, uid, allowLocked?)` | entfernen. Rückgabe `(true, nil, dino)`. |
| `removeDinos(player, uids, allowLocked?)` | mehrere, alle oder keinen |
| `exchange(player, request)` | Dinos verbrauchen + Währung abziehen/gutschreiben + Dinos hinzufügen in einem Schritt |
| `hasDino`, `getDino`, `getDinoCount`, `getFreeSlots` | Lesen |
| `setDinoProgress(player, uid, level, xp)` | Level und XP setzen. Pflegt `stats.highestLevel`. |
| `setDinoLocked(player, uid, locked)` | Spieler-Schutz setzen oder lösen |
| `fossilizeDino(player, uid)` | Kennzeichen + Fossil-Trophäe. Braucht Max-Level, einmal pro Dino. |
| `setInventorySlots(player, n)`, `addInventorySlots(player, n)` | Plätze setzen oder erhöhen (schrumpft nie, höchstens 5'000) |

`spec = { dinoId, variant?, level?, xp?, isHybrid?, fossilized? }`. Die uid vergibt der Dienst.
`addDino` trägt den Dino automatisch ins Lexikon ein.

Fehlercodes: `inventoryFull`, `invalidDinoId`, `unknownDinoId`, `invalidVariant`, `invalidLevel`,
`invalidXp`, `notOwned`, `inTrade`, `locked`, `duplicate`, `tooMany`, `insufficientFunds`,
`invalidAmount`, `invalidArgument`.

```lua
-- Ziehen (Agent 15): Platz prüfen, hinzufügen, bei seltenen Karten sofort speichern
if Data.getFreeSlots(player) < cardCount then
	return "inventoryFull" -- vor dem Ziehen warnen, Auto Open stoppen
end
local uids, err, isNew = Data.addDinos(player, specs)
if not uids then
	return err
end
Data.incrementStat(player, "totalDraws", #uids)
if isRareDraw then
	task.spawn(Data.saveNow, player) -- wartet nicht auf den DataStore
end
```

```lua
-- Fusion (Agent 18): beide Eltern weg, Kosten weg, Hybrid dazu. Alles oder nichts.
local ok, err, newUids, isNew = Data.exchange(player, {
	remove = { parentUidA, parentUidB },
	spend = LabConfig.getCost(rarityA, rarityB), -- fast-paced 07.12.2026: nach Seltenheit (vorher Economy.fusionCost)
	add = { { dinoId = hybridId, isHybrid = true } },
})
if ok then
	Data.incrementStat(player, "fusions", 1)
	local firstTime = isNew[1] -- true: Enthüllungs-Animation zeigen
end
```

```lua
-- Verkauf: Dino weg, Währung dazu
local dino = Data.getDino(player, uid)
if dino then
	local price = Config.Economy.getSellPrice(rarityId, dino.variant, dino.isHybrid)
	local ok, err = Data.exchange(player, { remove = { uid }, earn = price })
end
```

```lua
-- Leveln (Agent 19): XP-Kurve rechnen, dann setzen
local dino = Data.getDino(player, uid)
if dino and not dino.tradeId then
	local level, xp = berechne(dino.level, dino.xp + gewonnen)
	Data.setDinoProgress(player, uid, level, xp)
end
```

### Zweitwährung

| Funktion | Zweck |
|---|---|
| `getCurrency(player)` | Kontostand |
| `addCurrency(player, amount)` | gutschreiben (ganze Zahl >= 0) |
| `spendCurrency(player, amount)` | abziehen. Zu wenig: `false, "insufficientFunds"`, nichts geändert. Wird nie negativ. |

### Team, Begleiter, Park, Lexikon

| Funktion | Zweck |
|---|---|
| `setTeam(player, uids)` | 0 bis 3 eigene uids, ohne Doppelte |
| `setCompanions(player, uids)` | höchstens `profile.companionSlots` |
| `setCompanionSlots(player, n)` | 0 bis 20, z. B. `Config.Companions.getMaxSlots(...)` |
| `setParkPlacement(player, slotKey, placement?)` | `placement = { uid, x?, z?, rotation? }`, `nil` räumt den Platz. Ein Dino steht auf höchstens einem Platz. Höchstens 60 Plätze. |
| `clearPark(player)` | alles räumen |
| `markLexicon(player, dinoId, variant, isHybrid)` | Rückgabe `(istNeu, code)`. Meist unnötig, `addDino` macht es selbst. |

Wird ein Dino entfernt (Verkauf, Fusion, Handel), verschwindet er automatisch aus Team, Begleitern
und Park. Ein Team kann weniger als 3 Dinos haben. Ob gekämpft werden darf, prüft das Kampfsystem
(`#profile.team == 3`).

### Kampf und Glück

| Funktion | Zweck |
|---|---|
| `recordBattleResult(player, won, options?)` | Siege/Niederlagen, Serie, Glücks-Siege in einem Schritt |

`options` (alle Standard `true`): `countsForRecord` (wins/losses), `countsForStreak` (Serie),
`countsForLuck` (`luckWins`). Das erspielte Glück rechnet das Glückssystem aus `battle.luckWins`
(`Config.Luck.luckPerWin`), die Serie steht in `battle.winStreak`.

```lua
-- Kampfende (Agent 16), alles ohne Wartezeit hintereinander = unteilbar
Data.recordBattleResult(winner, true)
Data.recordBattleResult(loser, false)
Data.addCurrency(winner, Config.Economy.currencyPerWin)
Data.addSeasonXp(winner, Config.SeasonPass.xpPerWin)

-- Boss-Raid: zählt fürs Glück, nicht für die Serie
Data.recordBattleResult(player, true, { countsForRecord = false, countsForStreak = false })
```

### Rebirth und Welten

| Funktion | Zweck |
|---|---|
| `rebirth(player, spec)` | Rebirth des ganzen Kontos in einem Schritt, wartet nie. `spec` = `ProfileOps.RebirthSpec` (`expectedCount`, `price`, `minLuckWins`, `requiredWorld?`, `startWorld`, `maxCount`, `trophyId?`, `statKey?`). Rückgabe `(ok, code, result)` mit `result = { count, price, removed, trophyNew }`. Codes: `notLoaded`, `inTrade`, `stale`, `maxReached`, `capNotReached`, `worldLocked`, `insufficientFunds`, `invalidArgument`. |
| `unlockWorlds(player, ids)` | Welten freischalten (IDs vom Aufrufer geprüft). Rückgabe `(neu, code)`. |

`rebirth` prüft zuerst alles (erwartete Anzahl, Höchstzahl, kein vorbereiteter Handel, kein Dino mit
`tradeId`, Glücks-Siege, Welt, Fossilien) und ändert erst danach. Bei einem Fehler bleibt das Profil
unverändert. Gelöscht werden ALLE Dinos (auch `locked`, Hybride, gekaufte), Team, Begleiter,
Park-Plätze, Favoriten unter `extra.Inventory`, `battle.luckWins`, `battle.winStreak` und die Welten
(nur noch `startWorld`). Es bleiben Lexikon, Trophäen, Fossil-Trophäen, Statistiken, Saison-Pass,
Tränke, Plätze, Kampf-Bilanz und der Briefkasten (`mailbox`). Weil das ganze Profil ein Schlüssel ist,
landet der Rebirth mit dem nächsten `UpdateAsync` vollständig oder gar nicht im DataStore. Der
RebirthService ruft danach sofort `saveNow` auf. `ProfileChanged` feuert für `dinos`, `team`,
`companions`, `park`, `battle`, `currency`, `rebirth`, `worlds`, `stats`, `trophies`.

### Saison-Pass und Tränke

| Funktion | Zweck |
|---|---|
| `startSeason(player, seasonId)` | andere Saison: Fortschritt zurücksetzen. Rückgabe `true`, wenn zurückgesetzt. |
| `addSeasonXp(player, amount)` | Pass-XP |
| `setSeasonPremium(player, premium)` | Premium-Spur |
| `claimSeasonTier(player, track, tier)` | Stufe als eingelöst markieren. `track` = `"free"` oder `"premium"`. Codes: `alreadyClaimed`, `notPremium`. Ob genug XP da sind, prüft der Aufrufer. |
| `addPotionTime(player, potionId, seconds)` | Wirkzeit verlängern. Rückgabe: Ablaufzeit (Server-Unixzeit). |
| `addPotionStock(player, potionId, count)` | Tränke in den Vorrat |
| `usePotionFromStock(player, potionId, seconds)` | einen aus dem Vorrat benutzen. Code `noStock`. |
| `getPotionExpiry(player, potionId)`, `isPotionActive(player, potionId)` | Lesen |

```lua
-- Stufe einlösen: erst markieren, bei true im selben Atemzug die Belohnung
if Data.claimSeasonTier(player, "premium", tier) then
	Data.addCurrency(player, reward.amount)
end
```

Tränke laufen nach Server-Zeit ab, auch wenn der Spieler nicht im Spiel ist.

### Robux-Käufe

| Funktion | Zweck |
|---|---|
| `processReceipt(player, purchaseId, grant)` | **wartet.** Vergibt genau einmal und speichert sofort. `true` = `PurchaseGranted`, `false` = `NotProcessedYet`. |
| `hasReceipt(player, purchaseId)`, `recordReceipt(player, purchaseId)` | Bausteine. Normalerweise nicht nötig. |

```lua
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local granted = Data.processReceipt(player, receiptInfo.PurchaseId, function()
		return Data.addCurrency(player, 1500) -- darf NICHT warten
	end)
	if granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
```

`grant` darf nicht warten und soll nur `Data`-Funktionen aufrufen. Gibt `grant` `false` zurück, gilt
der Kauf als nicht verarbeitet. Gamepasses gehören nicht hierher: Deren Besitz fragt Agent 20 bei
Roblox ab und setzt daraus z. B. `setInventorySlots` und `setCompanionSlots`.

### Einstellungen, Tutorial, Statistik, Trophäen

| Funktion | Zweck |
|---|---|
| `setSetting(player, key, value)`, `getSetting(player, key)` | Text bis 64 Zeichen, Zahl oder Wahrheitswert. `"victoryAnimation"` = gewählte Siegesanimation. |
| `setTutorialStep`, `setTutorialCompleted`, `setTutorialFlag` | Tutorial-Fortschritt |
| `setStat`, `incrementStat`, `setStatMax`, `getStat` | Zahlen für Bestenlisten. `highestLevel`, `tradesCompleted` und `fossilized` pflegt der Dienst selbst. `rarityScore` setzt Agent 23. |
| `grantTrophy(player, trophyId)` | permanente Trophäe. Rückgabe `(istNeu, code)`. |

Die Bestenlisten selbst (OrderedDataStores) gehören Agent 23. Der Dienst liefert nur die Zahlen im
Profil.

### Freie Änderung, Speichern, Handel

| Funktion | Zweck |
|---|---|
| `update(player, fn(profile))` | eigene Änderung, nur wenn keine gezielte Funktion passt (z. B. `profile.extra.<System>`). `fn` darf nicht warten. Rückgabe `(true, ...)` oder `(false, fehler)`. |
| `saveNow(player)` | **wartet.** Speichert jetzt. Höchstens alle 10 s pro Spieler ein Schreibvorgang. |
| `executeTrade(playerA, uidsA, playerB, uidsB)` | **wartet.** Siehe Abschnitt 6. |
| `isTradeBusy(player)` | `true`, solange ein Handel läuft oder ungeklärt ist |

Regeln für `update`: erst prüfen, dann ändern. Nur JSON-taugliche Werte (Listen ohne Lücken oder
Wörterbücher mit Text-Schlüsseln, keine Instanzen, kein Color3/Vector3). Dinos nie von Hand anlegen
oder löschen. `tradeId` und `pendingTrades` nie anfassen.

Nicht speicherbare Werte werden beim Speichern repariert oder weggelassen und im Log gemeldet,
damit ein einzelnes kaputtes Feld nie das ganze Profil blockiert.

---

## 8. Grenzen

### DataStore-Grösse und Inventar-Maximum

Ein Schlüssel fasst höchstens 4'194'304 Zeichen. Gemessen mit nachgebauten Profilen als JSON:

| Inventar | Grösse | Anteil an der Grenze |
|---|---|---|
| 0 Dinos, aber volles Lexikon, 200 Belege, voller Park, 100 Trophäen | ca. 44 KB | 1,0 % |
| 150 Dinos (Start 50 + Gamepass 100) | ca. 80 KB | 1,9 % |
| 1'000 Dinos | ca. 254 KB | 6,1 % |
| 5'000 Dinos, übliche Namen | ca. 1,07 MB | 25,6 % |
| 5'000 Dinos, längste Namen, alle gesperrt und im Handel, 2'000 Fossil-Trophäen | ca. 1,61 MB | 38,3 % |

Ein Dino braucht etwa 205 Zeichen, im schlimmsten Fall 275.

**Festgelegt:** `MaxInventorySlots = 5000`. Das Profil bleibt damit auch im schlimmsten Fall unter
40 % der Grenze. Rechnerisch gingen etwa 15'000 Dinos, aber dann werden Speichern und die
Übertragung an den Client träge. Ab 1'000 Dinos misst der Dienst bei jedem Speichern die echte
Grösse und warnt ab 3'000'000 Zeichen.

Der Startwert (50) und der Gamepass (+100) kommen aus `Shared.Config.Draw.inventory` und liegen weit
darunter.

### Anfrage-Budget

Roblox erlaubt pro Server etwa 60 + 10 × Spieler Schreibanfragen pro Minute.

| Vorgang | Anfragen |
|---|---|
| Laden | 1 (mehr, solange eine fremde Sperre wartet) |
| Autosave | 1 pro Spieler und Minute |
| `saveNow` | höchstens 6 pro Spieler und Minute |
| Handel | 7 insgesamt (2 Vorbereiten, 1 Journal, 2 Ausführen, 2 Aufräumen), dazu 1 Löschen |
| Kauf | 1 |
| Verlassen | 1 |

Vor jeder Anfrage prüft der Dienst das Budget (`GetRequestBudgetForRequestType`) und wartet
höchstens 10 s darauf.

### Weitere Grenzen (alle in `DataConfig.luau`)

Team 3, Begleiter-Slots bis 20, Park 60 Plätze, 12 Dinos pro Handelsseite, 4 ungeklärte Handel pro
Profil, 50 Dinos pro `addDinos`/`exchange`, 200 gemerkte Belege, Währung bis 10^15, 2'000
Fossil-Trophäen, 500 Trophäen, 999 Rebirths (`MaxRebirths`), 16 Welten (`MaxWorlds`).

---

## 9. Bekannte Restrisiken

1. **Noch nicht in Studio gelaufen.** Kein Compiler vorhanden. Tippfehler oder Typ-Warnungen sind
   möglich. Erst nach der Testliste (Abschnitt 10) als geprüft betrachten.
2. **Absturz zwischen zwei Speicherungen.** Verloren ist höchstens der Fortschritt seit dem letzten
   erfolgreichen Speichern (bis zu 60 s). Wertvolle Ereignisse mit `saveNow` absichern. Ein Handel
   ist davon nicht betroffen.
3. **Langer DataStore-Ausfall.** Kann ein Profil beim Verlassen 120 s lang nicht gespeichert werden,
   geht der Fortschritt seit dem letzten Speichern verloren. Dupliziert wird nichts.
4. **Wartezeit nach einem Server-Absturz.** Der Spieler kommt bis zu 3 Minuten nicht ins Spiel
   (Sperre des toten Servers). Ein kürzerer Wert für `LockStaleSeconds` verkürzt das, erhöht aber
   das Risiko, einem langsamen, noch lebenden Server die Sperre zu nehmen.
5. **Roblox liefert fälschlich «kein Datensatz».** Meldet der DataStore bei einer Störung für einen
   vorhandenen Spieler ohne Fehler `nil`, würde ein neues Profil angelegt. Das kann der Dienst nicht
   erkennen. Abhilfe von Hand über die Versionen des DataStores.
6. **Journal-Reste.** Kehrt ein Handelspartner nie zurück oder stürzt der Server genau beim
   Aufräumen ab, bleibt ein kleiner Journal-Eintrag liegen. Das schadet nicht, belegt aber Platz.
   Später kann ein Aufräum-Skript alte Einträge über `createdAt` löschen. Einträge mit
   `status = "committed"` dürfen erst gelöscht werden, wenn beide Seiten in `done` stehen.
7. **`update` und direkte Schreibzugriffe.** `getProfile` liefert die echte Tabelle. Wer sie ändert
   oder in `update` Dinos kopiert, umgeht alle Prüfungen. Das gehört in den Sicherheits-Review
   (Agent 35): Ausserhalb von `src/server/Data` darf nie in ein Profil geschrieben werden.
8. **Uhren der Server.** Die Sperre vergleicht `os.time()` verschiedener Server. Ein paar Sekunden
   Abweichung sind egal (Schwelle 180 s).
9. **Dino im Handel wird nicht gelevelt.** Zwischen Vorbereiten und Ausführen (1 bis 2 s) lehnt
   `setDinoProgress` mit `"inTrade"` ab. XP aus einem Kampf, der genau dann endet, verfallen für
   diesen Dino. Das Handelssystem sollte Spieler im Kampf nicht handeln lassen.
10. **Test-Spieler in Studio.** Mit echten DataStores in Studio entstehen Schlüssel für
    Test-Spieler mit negativen UserIds (`Player_-1`).
11. **Schreibsperre pro Schlüssel.** Falls Roblox Schreibvorgänge auf denselben Schlüssel innerhalb
    von 6 s drosselt, reiht es sie ein. Ein Handel dauert dann einige Sekunden länger. Die
    Sicherheit hängt nicht davon ab.

---

## 10. In Studio zu testen

Vorbereitung: Spiel veröffentlichen, unter Spieleinstellungen > Sicherheit den Studio-Zugriff auf
API-Dienste einschalten. Ohne das läuft der Mock (grosse Warnung im Log).

| # | Test | Erwartet |
|---|---|---|
| 1 | Start ohne API-Zugriff | Warnblock «MOCK-SPEICHER», Spiel läuft, `Data.isUsingMockStore()` ist `true` |
| 2 | Start mit API-Zugriff, beitreten, `addDino`, `addCurrency`, verlassen, neu beitreten | Daten sind wieder da, keine Fehler oder Typ-Warnungen im Log |
| 3 | Neuer Spieler | Standardprofil mit 100 Plätzen (`Draw.inventory.startSlots`, bis 07.12.2026: 50), 3 Begleiter-Slots, `victoryAnimation = "RoarShockwave"`, `battle.daily = { day = 0, pairs = {}, bot = 0, raid = 0 }` |
| 4 | `MockFailureRate = 0.3` | Laden, Autosave, Verlassen funktionieren trotz Fehlern, oder es wird sauber gekickt. Nie ein leeres Profil über einem vorhandenen. |
| 5 | 2 Spieler (lokaler Server), `executeTrade` | Dinos gewechselt, aus dem Team entfernt, Lexikon ergänzt, `pendingTrades` leer, Journal-Eintrag gelöscht |
| 6 | Wie 5, mit `MockFailureRate = 0.3`, viele Male | Nie ein Dino doppelt oder weg. Ergebnis `"pending"` klärt sich innerhalb von 30 bis 60 s. |
| 7 | Handel, während ein Spieler den Server verlässt | Entweder ganz ausgeführt oder gar nicht |
| 8 | Sperre von Hand: im Datensatz `meta.lock` mit fremder `jobId` und aktuellem `lastSeen` setzen, beitreten | Nach etwa 72 s Kick mit Hinweis. Mit `lastSeen` älter als 180 s: Laden klappt. |
| 9 | Offener Handel von Hand: Profil mit `pendingTrades` und gesperrtem Dino, ohne Journal-Eintrag | Beim Laden gelöst, Journal bekommt «aborted» |
| 10 | Wie 9, mit Journal-Eintrag «committed» | Beim Laden ausgeführt |
| 11 | `processReceipt` zweimal mit derselben `PurchaseId` | Belohnung genau einmal |
| 12 | Server stoppen mit mehreren Spielern | Log «n Profil(e) werden gespeichert», alle Sperren gelöst |
| 13 | Verlassen und sofort demselben Server wieder beitreten | Stand vom Verlassen, keine Warnung |
| 14 | `Data.update` mit `task.wait()` im callback | laute Warnung, Rückgabe `false, "callbackYielded"` |
| 15 | In `update` etwas nicht Speicherbares ablegen (z. B. `Vector3`) | Speichern klappt, Warnung nennt den Pfad |
| 16 | `schemaVersion` im Datensatz auf 99 setzen | Kick «ältere Spielversion», Datensatz unverändert |
| 17 | Echter Serverwechsel im veröffentlichten Spiel (Teleport oder neu beitreten) | Sofort der aktuelle Stand |
| 18 | Profil mit 5'000 Dinos füllen | Speicherdauer und gemessene Grösse prüfen |
| 19 | Rebirth mit vollem Profil, dann sofort Server stoppen | Nach neuem Beitritt: entweder Rebirth ganz (keine Dinos, `rebirth.count` +1, Preis abgezogen) oder gar nicht, nie halb |
| 20 | Altes Profil ohne `rebirth`/`worlds` laden | `rebirth.count = 0`, Welten nach erreichtem Glück offen (Meldung „migration“), keine Warnung |

Gezielt beobachten: Verhalten von `UpdateAsync` bei gleichzeitigen Schreibern, und ob Roblox
Schreibvorgänge auf denselben Schlüssel drosselt (betrifft die Dauer eines Handels).

---

## 11. Offene Werte (gesetzt in `DataConfig.luau`)

| Wert | Standard |
|---|---|
| DataStore-Namen | `DinoProfiles_v1`, `DinoTradeJournal_v1` (nach dem Start nie mehr ändern) |
| Autosave-Intervall | 60 s (+ bis 10 s Streuung) |
| `saveNow`-Mindestabstand | 10 s |
| Sperre gilt als verwaist nach | 180 s |
| Warten auf fremde Sperre beim Beitritt | alle 6 s, höchstens 72 s |
| Speichern beim Verlassen | bis 120 s |
| Zeitlimit BindToClose | 25 s |
| Wiederholungen pro DataStore-Aufruf | 4 (Backoff 1, 2, 4 s, höchstens 8 s) |
| Inventar-Obergrenze (technisch) | 5'000 |
| Dinos pro Handelsseite | 12 |
| Park-Plätze | 60 |
| Gemerkte Kauf-Belege | 200 |
| Studio-Modus | `"auto"` (Mock nur ohne API-Zugriff) |

Aus `Shared.Config` gelesen, mit Ersatzwert falls das Modul fehlt: Inventar-Startgrösse (50),
Begleiter-Slots (3), Max-Level (999), Level fürs Fossilisieren (999), Varianten-Liste,
Standard-Siegesanimation (`RoarShockwave`).

---

## 12. Schema ändern

- **Neues Feld mit Standardwert:** in `Profile.createDefault` eintragen. Es wird beim Laden
  automatisch ergänzt. Keine neue Version nötig.
- **Feld umbenennen oder Bedeutung ändern:** `SCHEMA_VERSION` erhöhen und in `Migrations.luau` einen
  Schritt `[alteVersion] = function(data) ... end` ergänzen. Alte Schritte nie löschen.
- Ein Server mit älterem Code lädt kein Profil mit neuerer Version (Kick, nichts überschrieben).
  Beim Veröffentlichen einer neuen Schema-Version deshalb alte Server neu starten lassen.
