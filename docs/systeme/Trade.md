# Handel (Agent 17)

Zwei Spieler im selben Server tauschen Dinos. Der Server entscheidet alles, der Client zeigt nur an.

| Datei | Inhalt |
|---|---|
| `src/server/Services/TradeService/init.luau` | Anfragen, Handelsfenster, Prüfungen, Remotes |
| `src/server/Services/TradeService/DinoView.luau` | Anzeige-Daten eines Dinos (Art, Seltenheit, Variante, Level, Fossil, Hybrid) |
| `src/shared/Config/Trade.luau` | alle Werte und alle Texte (Deutsch) |

**Stand:** geschrieben und von Hand gegen `Data/Trade.luau` gegengelesen, aber **nicht in Studio gelaufen**
(kein Luau-Compiler vorhanden). Testliste in Abschnitt 9.

---

## 1. Grundsätze

1. **Übertragen wird nur über `Data.executeTrade`** (Zwei-Phasen-Commit mit Journal, `docs/speichern.md`
   Abschnitt 6). Der Handelsdienst führt nur den Dialog davor. Er ändert selbst nie einen Dino und setzt
   keine Sperre im Spielstand.
2. **Das Angebot ist nur eine Merkliste von uids im Arbeitsspeicher.** Bis `executeTrade` läuft, ist im
   Spielstand nichts verändert. Deshalb gilt bei jedem Abbruch automatisch: nichts übertragen, nichts
   gesperrt, nichts aufzuräumen.
3. **Kein Remote-Handler wartet.** Jeder Aufruf ist dadurch unteilbar. Der einzige wartende Aufruf ist
   `Data.executeTrade`, und der läuft in einem eigenen Thread, nachdem der Zustand auf `Executing` steht.
4. **Zwischen der letzten Prüfung und `Data.executeTrade` liegt kein Warten.** `executeTrade` prüft
   Besitz, Schutz und Plätze selbst noch einmal und sperrt die Dinos im selben unteilbaren Schritt.
5. **Die Revision des Angebots ist über alle Handel hinweg eindeutig** (ein Zähler für den ganzen
   Server). «Bereit» und «Bestätigen» gelten nur für genau die Revision, die der Spieler gesehen hat.

### Getroffene Entscheidungen

| Frage | Entscheidung | Grund |
|---|---|---|
| Begleiter und Park-Dinos | **Können nicht angeboten werden** (Fehlertext sagt, was zuerst zu tun ist). Schalter: `blockCompanionDinos`, `blockParkDinos`. | Beide haben ein Modell in der Welt, das einem anderen Dienst gehört. Stilles Entfernen würde sich auf dessen Reaktion verlassen. Der Spielstand-Dienst entfernt sie beim Abschluss ohnehin, das bleibt als Sicherheitsnetz. |
| Dinos im Kampf-Team | **Dürfen angeboten werden.** Beim Abschluss verschwinden sie automatisch aus dem Team (macht der Spielstand-Dienst). Die UI bekommt `inTeam = true` und soll warnen. Schalter: `blockTeamDinos`. | Das Team sind reine Daten. Ein neuer Spieler mit genau 3 Dinos könnte sonst nichts handeln. |
| Spieler im Kampf | Kein Handel. Beginnt ein Kampf, wird der Handel abgebrochen. | `docs/speichern.md`, Restrisiko 9 (XP würden verfallen). |
| Geschenk (eine Seite leer) | Erlaubt, der Zustand meldet `isGift = true`. Schalter: `allowOneSidedTrades`. | `Data.executeTrade` erlaubt es. Abschaltbar, falls der Designer es nicht will. |
| Währung | Wird nicht gehandelt. | Vorgabe des Spielstand-Dienstes. |
| Handels-Protokoll | Die letzten 10 Handel pro Spieler in `profile.extra.Trade.history`, geschrieben mit `Data.update`. | Geht ohne Änderung an der Data-API. Nur Anzeige: Scheitert der Eintrag, gilt der Handel trotzdem. |
| Anfrage an jemanden, der mich schon gefragt hat | Gilt als Annahme. | Spart einen Klick, kein Sonderfall für die UI. |

---

## 2. Zustandsautomat

### Anfragen

Pro Spieler höchstens **eine** ausgehende Anfrage, höchstens 5 eingehende. Eine Anfrage verfällt nach 30 s.

| Ereignis | Wirkung |
|---|---|
| `SendRequest` gültig | Anfrage entsteht, Empfänger bekommt `RequestReceived` |
| Empfänger nimmt an (`RespondRequest … true`) | beide werden erneut geprüft, Handelsfenster öffnet sich (`Editing`), alle anderen Anfragen der beiden verfallen (`busy`) |
| Empfänger lehnt ab | Anfrage weg, Absender bekommt `RequestClosed` (`declined`), 60 s Sperre für dieses Paar |
| Absender zieht zurück (`CancelRequest`) | Anfrage weg (`cancelled`) |
| 30 s vorbei | Anfrage weg (`expired`) |
| einer verlässt das Spiel | Anfrage weg (`left`) |
| Annahme scheitert an der erneuten Prüfung | Anfrage weg (`failed`), kein Fenster |

### Handelsfenster

| Zustand | Bedeutung | hinzufügen / entfernen | «Bereit» | «Bestätigen» | Abbrechen |
|---|---|---|---|---|---|
| `Editing` | offen | ja | setzen und zurücknehmen | nein | ja |
| `Locked` | beide bereit, Sperrzeit (3 s) läuft | **nein** | nur zurücknehmen | **nein** | ja |
| `Confirming` | Sperrzeit vorbei, beide müssen bestätigen | **nein** | nur zurücknehmen | ja | ja |
| `Executing` | beide haben bestätigt, `Data.executeTrade` läuft | nein | nein | nein (weitere Klicks ohne Wirkung) | **nein** |
| `Closed` | beendet, Spieler sind frei | – | – | – | – |

| Von | Auslöser | Nach | Nebenwirkung |
|---|---|---|---|
| – | Anfrage angenommen | `Editing` | neue Revision |
| `Editing` | Dino hinzugefügt oder entfernt | `Editing` | neue Revision, **beide «Bereit» weg** |
| `Editing` | ein Spieler setzt «Bereit» (Revision muss stimmen) | `Editing` | – |
| `Editing` | zweiter Spieler setzt «Bereit» | `Locked` | Countdown startet |
| `Editing` | ein Spieler nimmt «Bereit» zurück | `Editing` | nur sein «Bereit» weg |
| `Locked` | Countdown abgelaufen, erneute Prüfung in Ordnung | `Confirming` | Frist zum Bestätigen: 30 s |
| `Locked`, `Confirming` | ein Spieler nimmt «Bereit» zurück | `Editing` | neue Revision, beide «Bereit» und Bestätigungen weg |
| `Confirming` | ein Spieler bestätigt (Revision muss stimmen) | `Confirming` | zweiter Klick desselben Spielers zählt nicht doppelt |
| `Confirming` | zweiter Spieler bestätigt | `Executing` | genau hier startet die Ausführung, genau einmal |
| `Confirming` | 30 s ohne zweite Bestätigung | `Editing` | neue Revision, beide «Bereit» weg |
| `Editing`, `Locked`, `Confirming` | Spielstand hat sich geändert (Dino verkauft, fusioniert, geschützt, Begleiter, Park, Level, Inventarplätze) | `Editing` | betroffene Dinos fliegen aus dem Angebot, neue Revision, beide «Bereit» weg, Hinweis an beide |
| `Editing`, `Locked`, `Confirming` | Abbrechen, Spieler geht, Kampf beginnt, 180 s keine Aktion, Server fährt herunter | `Closed` (`cancelled`) | nichts übertragen |
| `Executing` | letzte Prüfung scheitert an einem Dino oder an Plätzen | `Editing` | wie «Spielstand hat sich geändert», Hinweis `finalCheckFailed` |
| `Executing` | letzte Prüfung scheitert an einem Spieler (weg, Kampf, früherer Handel ungeklärt) | `Closed` (`cancelled`) | nichts übertragen |
| `Executing` | `executeTrade` liefert `true` | `Closed` (`completed`) | Protokoll-Eintrag bei beiden |
| `Executing` | `executeTrade` liefert `pending` oder `internalError` | `Closed` (`pending`) | Dinos bleiben gesperrt, bis der Spielstand-Dienst geklärt hat; danach `Notice` mit dem Ausgang |
| `Executing` | `executeTrade` liefert etwas anderes | `Closed` (`failed`) | nichts übertragen |

### Prüfungen

| Wann | Was |
|---|---|
| Anfrage senden / annehmen | nicht mit sich selbst, Ziel im selben Server, beide Spielstände geladen, keiner in einem Handel, keiner im Kampf (`BattleService.isInBattle`), keiner mit ungeklärtem Handel (`Data.isTradeBusy`), Ziel nimmt Anfragen an, Spam-Grenzen |
| Dino hinzufügen | uid ist Text bis 64 Zeichen, gehört dem Spieler, nicht doppelt, höchstens 12, nicht geschützt, nicht in einem anderen Handel, kein Begleiter, nicht im Park, Empfänger hat Platz |
| «Bereit» | Revision stimmt, nicht beide Seiten leer, beide haben Platz |
| Ende der Sperrzeit, «Bestätigen», jede Fenster-Aktion, alle 0,5 s, jede Änderung am Spielstand eines Handelnden | alles oben für beide Spieler und alle angebotenen Dinos (`revalidate`) |
| direkt vor `executeTrade` | **alles** noch einmal (`finalCheck`), ohne Warten bis in `executeTrade` hinein. Dort prüft der Spielstand-Dienst selbst ein weiteres Mal. |

Platzregel (dieselbe Rechnung wie im Spielstand-Dienst): `freie Plätze + eigene abgegebene Dinos >= erhaltene Dinos`.

---

## 3. Remotes (System `Trade`)

`Net.func("Trade", Name)` bzw. `Net.event("Trade", Name)`. Alle Remotes sind pro Spieler begrenzt
(`Net.rateLimit`, Werte in `Config/Trade.luau` → `rateLimits`).

### Client → Server (RemoteFunction)

Jede Funktion antwortet sofort mit `{ ok = true, … }` oder `{ ok = false, code = "<Fehlercode>", message = "<deutscher Text>" }`.
Der Fehlercode ist der Schlüssel in `Config.Trade.messages`.

| Name | Parameter | Zusatzfelder bei Erfolg | Zweck |
|---|---|---|---|
| `SendRequest` | `targetUserId: number` | `message`, `request` (oder `sessionId`, wenn der andere schon gefragt hatte) | Anfrage senden |
| `CancelRequest` | – | – | eigene Anfrage zurückziehen |
| `RespondRequest` | `fromUserId: number, accept: boolean` | `sessionId` bei Annahme | Anfrage beantworten |
| `AddDino` | `uid: string` | `revision` | Dino ins eigene Angebot |
| `RemoveDino` | `uid: string` | `revision` | Dino aus dem eigenen Angebot |
| `SetReady` | `ready: boolean, revision: number` | `revision` | «Bereit» setzen (`revision` aus dem letzten `SessionState`) oder zurücknehmen |
| `Confirm` | `revision: number` | – | endgültig bestätigen (nur in `Confirming`) |
| `Cancel` | – | – | Handel abbrechen |
| `SetRequestsEnabled` | `enabled: boolean` | `enabled` | Einstellung «Handelsanfragen annehmen» (`Data.setSetting(player, "tradeRequests", …)`) |
| `GetState` | – | `requestsEnabled`, `incoming`, `outgoing`, `session`, `maxPerSide`, `lockSeconds` | alles für den Aufbau der UI (z. B. nach dem Öffnen) |
| `GetHistory` | – | `history` | letzte Handel, neueste zuerst |
| `GetPartnerDinos` | – | `sessionId`, `dinos = { Dino }`, `total` | Phase 2 UI (09.12.2026): Inventar des Handelspartners für die rechte Hälfte. Nur lesen, nur im laufenden Handel, nur der eigene Partner. Enthält die Dinos, die der Partner anbieten dürfte (`dinoProblem == nil`), und die schon angebotenen; sortiert nach Seltenheit, dann Level; höchstens `PARTNER_VIEW_MAX` (300), `total` = Anzahl vor dem Kürzen. Fehler: `noSession`, `notLoaded`. Tempolimit: nicht in `rateLimits`, darum Standard 2/s |

### Server → Client (RemoteEvent)

| Name | Inhalt | Zweck |
|---|---|---|
| `RequestReceived` | Anfrage (siehe unten) | jemand möchte handeln |
| `RequestClosed` | `{ userId, direction = "incoming"/"outgoing", reason, message }` | Anfrage erledigt. `reason`: `accepted`, `declined`, `expired`, `cancelled`, `left`, `busy`, `failed`. `userId` = der andere Spieler. |
| `SessionState` | Fensterzustand (siehe unten) | nach **jeder** Änderung an beide. Die UI zeichnet einfach neu. |
| `SessionClosed` | `{ sessionId, result, code, message, given?, received? }` | Handel beendet. `result`: `completed`, `cancelled`, `failed`, `pending`. Bei `completed` enthalten `given`/`received` die Dino-Listen. |
| `Notice` | `{ code, message }` | Hinweis während des Handels (z. B. Dino wurde aus dem Angebot entfernt) oder Nachmeldung `pendingCompleted` / `pendingAborted` |

### Datenformen

Anfrage:

```lua
{ fromUserId, fromName, fromDisplayName, toUserId, toName, toDisplayName, expiresIn }  -- expiresIn in Sekunden
```

Fensterzustand (`you` ist immer der Empfänger der Nachricht):

```lua
{
    sessionId = "…", revision = 42,
    phase = "Editing" | "Locked" | "Confirming" | "Executing",
    maxPerSide = 12, lockSeconds = 3,
    lockEndsAt = 1765000000.5,   -- nur in "Locked": Ende als workspace:GetServerTimeNow()-Zeit
    lockRemaining = 2.9,          -- nur in "Locked": Sekunden beim Absenden
    confirmRemaining = 29.8,      -- nur in "Confirming"
    serverTime = 1764999997.6,
    isGift = false,               -- true: eine Seite gibt und bekommt nichts
    you     = { userId, name, displayName, ready, confirmed, count, hasSpace, freeSlots, dinos = { Dino, … } },
    partner = { userId, name, displayName, ready, confirmed, count, hasSpace, dinos = { Dino, … } },
}
```

Dino (vollständig, die UI muss nichts nachschlagen):

```lua
{
    uid, dinoId, name,                      -- name = Anzeigename der Art
    kind = "Dino" | "Hybrid",
    rarity = "Legendary", rarityName = "Legendär", rarityOrder = 5,
    variant = "Gold", variantName = "Gold",
    level = 37, fossilized = false, isHybrid = false,
    parents = { "TyrannosaurusRex", "Triceratops" }, parentNames = { … },   -- nur Hybride
    inTeam = false, isCompanion = false, inPark = false,
}
```

Farben stehen in `Config.Rarities.byId[rarity].color` und `Config.Variants.byId[variant].color`.
Den Countdown zeichnet die UI am besten aus `lockEndsAt - workspace:GetServerTimeNow()`.

Protokoll-Eintrag (`GetHistory`): `{ at (Unixzeit), partnerUserId, partnerName, given = { Dino }, received = { Dino } }` (Dinos ohne `uid`).

### Hinweise für die UI (Welle 3)

- «Bestätigen» erst in `Confirming` aktivieren. Vorher lehnt der Server mit `countdownRunning` oder `notReady` ab.
- Bei `SetReady(true, …)` und `Confirm(…)` immer die `revision` aus dem zuletzt empfangenen `SessionState` mitschicken.
- `isGift`, `inTeam` und `hasSpace = false` deutlich anzeigen.
- Nach `SessionClosed` mit `result = "pending"` das Fenster schliessen und den Text zeigen. Der Ausgang kommt später als `Notice`.
- Phase 2 UI (09.12.2026, `Windows/Trade.luau`): die rechte Hälfte zeigt `GetPartnerDinos` (beim Start des Handels; neu nur, wenn der
  Partner einen unbekannten Dino anbietet, frühestens alle 1,5 s) zusammen mit `partner.dinos` aus `SessionState`. «Annehmen» = `SetReady(true)`, das
  Prüf-Fenster («Bestätigen» = `Confirm`) öffnet in `Locked`/`Confirming`. Details: `Menus.md` Abschnitt 5f.

---

## 4. Funktionen für andere Dienste

```lua
TradeService.isTrading(player): boolean            -- Vertrag: true vom Öffnen des Fensters bis das Ergebnis feststeht
TradeService.isDinoInTrade(player, uid): boolean   -- freiwillig: liegt der Dino gerade in einem Angebot?
TradeService.cancelTrade(player): boolean          -- freiwillig: Handel abbrechen (z. B. bei Kampfbeginn)
```

Alle mit Punkt aufrufen, keine wartet. `BattleService.isInBattle(player)` wird mit Punkt aufgerufen;
fehlt der Dienst, gilt «nicht im Kampf» (Warnung im Log).

Niemand muss `isDinoInTrade` beachten: Verkauft, fusioniert oder schützt ein Spieler einen angebotenen
Dino, bemerkt der Handel das über `Data.ProfileChanged` sofort selbst. Sobald `executeTrade` läuft,
schützt der Spielstand-Dienst die Dinos (`tradeId`).

---

## 5. Fehlerfälle

«Vor `executeTrade`» heisst: Anfrage, `Editing`, `Locked` oder `Confirming`. In all diesen Zuständen
steht der Handel nur im Arbeitsspeicher.

| Fall | Was passiert | Warum nichts verloren oder doppelt ist |
|---|---|---|
| **Server-Absturz vor `executeTrade`** | Der Handel ist einfach weg. | Im Spielstand wurde noch nichts verändert und nichts gesperrt. |
| **Absturz in `executeTrade`, vor oder während des Vorbereitens** (Dinos gesperrt, Profile werden gespeichert) | Beim nächsten Laden findet der Spielstand-Dienst höchstens einen offenen Handel ohne Journal-Eintrag, trägt «aborted» ein und löst die Sperren. | Übertragen wurde nichts. Der «aborted»-Eintrag verhindert einen späteren Beschluss. |
| **Absturz nach dem Vorbereiten, vor dem Journal-Eintrag** | wie oben | wie oben |
| **Absturz nach dem Journal-Eintrag** (vor, während oder nach dem Ausführen in den Profilen) | Jedes Profil liest beim nächsten Laden «committed» und führt den Handel aus. | Die Entscheidung liegt in genau einem Datensatz. Das Ausführen wirkt pro Profil genau einmal. |
| **Absturz beim Aufräumen des Journals** | Ein kleiner Journal-Eintrag bleibt liegen. | harmlos (`docs/speichern.md`, Restrisiko 6) |
| **DataStore-Störung während `executeTrade`** | Ergebnis `pending`: Fenster schliesst mit «wird noch geprüft», Dinos bleiben gesperrt. Der Spielstand-Dienst klärt alle 30 s. Danach kommt `Notice` `pendingCompleted` oder `pendingAborted`. Bis dahin kann der Spieler keinen neuen Handel beginnen (`tradePending`). | Beide Seiten lesen dieselbe Journal-Entscheidung. |
| **Spieler verlässt das Spiel vor `executeTrade`** | `PlayerRemoving` und `Data.ProfileReleasing` brechen den Handel ab. Der andere bekommt `SessionClosed` (`cancelled`, `left`). | nichts verändert |
| **Spieler verlässt das Spiel während `executeTrade`** | Der Handelsdienst greift nicht ein. Der Spielstand-Dienst entscheidet: vor dem Journal-Eintrag `cancelled` (nichts übertragen), danach gilt der Handel für beide. Das Speichern beim Verlassen wartet auf den Handel. | ganz oder gar nicht |
| **Eine Seite bricht ab** | sofort `Closed`, beide bekommen `SessionClosed`. In `Executing` wird Abbrechen abgelehnt (`executing`). | nichts verändert |
| **Kampf beginnt** | Alle 0,5 s und bei jeder Aktion wird `BattleService.isInBattle` geprüft: Handel wird abgebrochen. Der Kampfdienst kann zusätzlich `TradeService.cancelTrade(player)` aufrufen. Direkt vor `executeTrade` wird es ohne Warten erneut geprüft. | nichts verändert. Während `executeTrade` meldet `isTrading` weiter `true`, der Kampfdienst sperrt dann die Teamwahl. |
| **Server fährt herunter** | `BindToClose`: alle Handel vor `executeTrade` werden abgebrochen, neue Anfragen abgelehnt. `executeTrade` selbst lehnt mit `shuttingDown` ab oder nimmt das Vorbereiten zurück. | Ein schon beschlossener Handel wird beim nächsten Laden ausgeführt. |
| **Verkaufen oder Fusionieren eines angebotenen Dinos vor `executeTrade`** | `Data.ProfileChanged` → der Dino fliegt aus dem Angebot, neue Revision, beide «Bereit» weg, Hinweis an beide. War es in `Locked`/`Confirming`, geht es zurück nach `Editing`. | Niemand kann einen Handel bestätigen, dessen Inhalt sich geändert hat. Und `executeTrade` würde mit `notOwned` ablehnen. |
| **Verkaufen oder Fusionieren während `executeTrade`** | Der Spielstand-Dienst lehnt mit `inTrade` ab (Dinos tragen `tradeId`). | Sperre und Prüfung sind derselbe unteilbare Schritt. |
| **Ziehen während des Handels, Inventar wird voll** | Die Platzprüfung kippt: neue Revision, beide «Bereit» weg, `hasSpace = false`. «Bereit» wird abgelehnt, bis Platz da ist. | Während `executeTrade` sind die Plätze für eingehende Dinos reserviert (`getFreeSlots` zieht sie ab). |
| **Dino wird während des Handels geschützt, als Begleiter gewählt oder in den Park gestellt** | wie Verkaufen: fliegt aus dem Angebot | – |
| **Dino levelt während des Handels** | neue Revision, beide «Bereit» weg (der Inhalt hat sich sichtbar geändert) | Beide bestätigen nur, was sie gesehen haben. |
| **Zwei gleichzeitige Handel** | Ein Spieler ist in höchstens einem Fenster. Anfragen an Handelnde werden abgelehnt (`targetTrading`), beim Annehmen wird erneut geprüft. Nehmen zwei gleichzeitig an, gewinnt der erste Aufruf (Handler warten nicht), der zweite bekommt einen Fehler. | Zusätzlich lehnt `executeTrade` ab, wenn ein Profil schon in einem Handel steckt (`busy`). |
| **Derselbe Dino in zwei Angeboten** | nicht möglich (ein Fenster pro Spieler, uid pro Seite nur einmal) | `executeTrade` prüft `duplicate` und `inTrade`. |
| **Doppelklick auf «Bestätigen»** | Der zweite Klick desselben Spielers zählt nicht. Nach dem Wechsel zu `Executing` antworten weitere Klicks mit Erfolg, ohne etwas zu tun. | `Executing` wird an genau einer Stelle betreten, bevor irgendetwas wartet. |
| **Lag: «Bereit» oder «Bestätigen» kommt an, nachdem sich das Angebot geändert hat** | abgelehnt mit `staleRevision` | Die Revision gehört zu genau einem Inhalt. |
| **Lag: «Bestätigen» aus einer verworfenen Runde oder einem früheren Handel** | abgelehnt. Jedes Verwerfen einer Sperrzeit oder Bestätigungsrunde gibt eine neue Revision, und Revisionen wiederholen sich auf dem Server nie. | – |
| **Änderung kurz vor dem Bestätigen (klassischer Betrug)** | In `Locked` und `Confirming` kann nichts geändert werden. Wer ändern will, muss «Bereit» zurücknehmen. Das setzt beide zurück und erzwingt eine neue Sperrzeit. | – |
| **Erfundene oder fremde uid** | `dinoNotOwned` | Besitz wird im Profil des Absenders geprüft. |
| **Remote-Spam** | `rateLimited`. Handler sind kurz und warten nicht. | – |
| **Anfragen-Spam** | 1 offene Anfrage pro Absender, 15 s Pause pro Ziel, 60 s nach Ablehnung, 6 pro Minute insgesamt, höchstens 5 offene pro Empfänger. Wer Anfragen abgeschaltet hat, bekommt keine. | – |
| **Fehler im Handelsdienst während des Ausführens** | abgefangen. Das Fenster schliesst mit «wird noch geprüft». Niemand bleibt in `Executing` hängen. | Der Spielstand-Dienst ist in jedem Fall in einem sicheren Zustand. |
| **Spieler tritt demselben Server sofort wieder bei** | neue `Player`-Instanz, neuer Zustand. Der alte Handel wurde beim Verlassen abgebrochen. | – |

---

## 6. Gesetzte Werte (`src/shared/Config/Trade.luau`)

| Wert | Standard |
|---|---|
| `maxDinosPerSide` | 12 (nie mehr als `DataConfig.TradeMaxDinosPerSide`) |
| `lockSeconds` (Sperrzeit) | 3 s |
| `confirmTimeoutSeconds` | 30 s |
| `sessionIdleSeconds` | 180 s |
| `allowOneSidedTrades` (Geschenk) | `true` |
| `blockCompanionDinos` / `blockParkDinos` / `blockTeamDinos` | `true` / `true` / `false` |
| `requestTimeoutSeconds` | 30 s |
| `requestCooldownSamePlayerSeconds` | 15 s |
| `declineCooldownSeconds` | 60 s |
| `maxRequestsPerMinute` | 6 |
| `maxIncomingRequests` | 5 |
| `settingKey` | `"tradeRequests"` (`false` = ablehnen) |
| `watchIntervalSeconds` | 0,5 s |
| `historyEnabled` / `historyMaxEntries` | `true` / 10 |
| `rateLimits` (pro Sekunde) | SendRequest 0,5 · CancelRequest 1 · RespondRequest 2 · AddDino 6 · RemoveDino 6 · SetReady 3 · Confirm 3 · Cancel 1 · SetRequestsEnabled 0,5 · GetState 1 · GetHistory 0,5 |

---

## 7. Benutzte Data-API

`getProfile`, `getDino`-artiges Lesen über `getProfile(...).dinos`, `isLoaded`, `getFreeSlots`,
`isTradeBusy`, `executeTrade`, `getSetting`, `setSetting`, `update` (nur `profile.extra.Trade.history`),
Signale `ProfileChanged` und `ProfileReleasing`, `Data.Config.TradeMaxDinosPerSide`.
Es fehlte keine Funktion. In `src/server/Data/**` wurde nichts geändert.

---

## 8. Restrisiken

1. **Nicht in Studio gelaufen.** Tippfehler und Typ-Warnungen sind möglich.
2. **`BattleService.isInBattle` darf nicht warten.** Wartet es doch, sind die Handler nicht mehr
   unteilbar. Der Handel bleibt trotzdem sicher (Zustand wird nach jeder Prüfung erneut gelesen,
   `executeTrade` prüft selbst), aber Fehlertexte könnten unpassend sein.
3. **Kampfbeginn wird höchstens 0,5 s verzögert bemerkt** (es gibt kein Signal dafür). Der Kampfdienst
   sollte beim Start `TradeService.isTrading` beachten oder `TradeService.cancelTrade` aufrufen.
4. **Team-Dino wird weggehandelt, während der Spieler in einer Warteschlange steht.** Das Team hat dann
   weniger als 3 Dinos. Matchmaking/Kampf müssen das Team beim Start ohnehin prüfen.
5. **Andere Dienste müssen auf `ProfileChanged(player, "trade")` reagieren** (Inventar-Anzeige,
   Team-Anzeige): Der Abschluss eines Handels meldet der Spielstand-Dienst nur mit diesem Bereich.
6. **Keine Abstandsprüfung.** Jeder Spieler im Server kann jeden anderen fragen.
7. **Protokoll ist nur Anzeige.** Verlässt ein Spieler das Spiel im Moment des Abschlusses, fehlt bei
   ihm der Eintrag. Der Handel selbst ist davon nicht betroffen.
8. **Nachmeldung nach `pending`** kommt nur, solange der Spieler auf diesem Server bleibt.

---

## 9. In Studio zu testen (lokaler Server mit 2 bis 3 Spielern)

| # | Test | Erwartet |
|---|---|---|
| 1 | Anfrage senden, annehmen | beide bekommen `SessionState` mit `phase = "Editing"` |
| 2 | Anfrage ablehnen, sofort erneut fragen | `requestCooldown` |
| 3 | A fragt B, B fragt A | Fenster öffnet sich direkt |
| 4 | `SetRequestsEnabled(false)`, dann von einem anderen fragen lassen | `targetDeclinesRequests`, kein `RequestReceived` |
| 5 | Dinos hinzufügen und entfernen, 13. Dino | Zustand bei beiden gleich, `tooMany` |
| 6 | geschützten Dino, Begleiter, Park-Dino, fremde uid hinzufügen | passende Fehlertexte |
| 7 | beide «Bereit» | `Locked`, nach 3 s `Confirming` |
| 8 | in `Locked` hinzufügen oder bestätigen | `lockedPhase`, `countdownRunning` |
| 9 | in `Confirming` «Bereit» zurücknehmen | `Editing`, beide «Bereit» weg, neue Revision |
| 10 | beide bestätigen | `SessionClosed` `completed`, Dinos gewechselt, aus dem Team entfernt, Lexikon ergänzt, Protokoll bei beiden |
| 11 | «Bestätigen» sehr schnell mehrfach auslösen | genau ein Handel |
| 12 | angebotenen Dino während `Confirming` verkaufen | zurück nach `Editing`, Dino weg, Hinweis an beide |
| 13 | Inventar des Empfängers füllen | `hasSpace = false`, «Bereit» abgelehnt |
| 14 | Abbrechen in jedem Zustand, Spieler verlässt in jedem Zustand | nichts übertragen, der andere bekommt `SessionClosed` |
| 15 | Spieler verlässt genau nach der zweiten Bestätigung | ganz oder gar nicht, nie halb |
| 16 | `MockFailureRate = 0.3` im Spielstand-Dienst, viele Handel | nie ein Dino doppelt oder weg, `pending` klärt sich, `Notice` kommt |
| 17 | 180 s nichts tun | Abbruch `timeout` |
| 18 | `SetReady(true, alteRevision)` | `staleRevision` |
| 19 | Server stoppen während eines offenen Fensters | Abbruch, nichts übertragen |
| 20 | Geschenk (eine Seite leer) | `isGift = true`, Handel klappt |
| 21 | `GetPartnerDinos` im Handel (Partner mit vielen Dinos, gesperrten, Pets, Park-Dinos) | Liste nach Seltenheit/Level, gesperrte/Pets/Park fehlen, angebotene sind dabei; ausserhalb eines Handels `noSession` |
