# Sicherheit

Sicherheits-Review des ganzen Codes (Agent 35, Welle 4). Stand: alle Server-Dienste unter
`src/server/**`, `src/shared/Net.luau` und die Client-Skripte unter `src/client/**` gelesen.

Geprüft wurde nur am Quelltext. Es gab kein Studio und keinen Luau-Compiler. Alles, was erst im
laufenden Spiel sicher ist, steht in der Checkliste am Ende und ist im Code mit `-- STUDIO-TEST:`
markiert.

Kurzfassung:

- Die Grundarchitektur ist sauber. Der Server entscheidet alles, der Client schickt nur Wünsche.
  Im Handel, beim Verkaufen, im Labor, beim Fossilisieren, beim Ziehen und bei der Kauf-Abwicklung
  wurde kein Weg gefunden, Dinos oder Währung zu verdoppeln.
- Ein hoher Befund betrifft echtes Geld: Das Gamepass-Kauf-Ereignis wurde blind geglaubt (S1). Er ist
  nur teilweise behebbar, der Rest braucht einen Entscheid.
- Die grösste offene Baustelle ist das Erspielen von Glück durch abgesprochene Siege und
  Auto-Tipper (S2, S3, S4). Das sind Design- und Config-Fragen, keine Programmierfehler.
- Welle C (08.12.2026, Abschnitt 4d): Münzen, Verkauf, Packs, Fusion, Pets, Rebirth und Wochen-Champion ohne Weg zum
  Verdoppeln. Behoben: Wochen-Listen liessen sich mit getauschten Dinos (S13) und Aufgeben-Kämpfen (S14) füllen.
  AFK-Farmen der Pet-Münzen mit Makro (S15): Designer-Entscheid 08.12.2026, bleibt wie es ist (keine Aktivitätspflicht).
- Welle D (08.12.2026): Rebirth-Traits (Angebot nur vom Server, kein Neu-Würfeln, Deckel auf dem Server) und
  Pet-Offline-Einkommen (höchstens 1 Std., Stempel mit Server-Uhr, Lesen und Löschen in einem Schritt). Abschnitt 4e.

## 1. Bedrohungsliste

| Nr. | Bedrohung | Wo sie ansetzt | Schutz heute |
|---|---|---|---|
| B1 | Client schickt gefälschte Werte (Preis, Seltenheit, Glück, Level) | alle Remotes | Der Server rechnet alles selbst aus dem Spielstand. Kein Remote nimmt einen Wert vom Client an. |
| B2 | Falsche Typen, riesige Texte, NaN, Tabellen statt Zahlen | alle Remotes | Jeder Handler prüft Typ und Länge. Fehler laufen in `pcall` und beenden den Dienst nicht. |
| B3 | Remote-Spam | alle Remotes | `Net.rateLimit` in jedem Handler (Token-Eimer pro Spieler und Schlüssel). |
| B4 | Dinos oder Währung verdoppeln | Handel, Verkauf, Labor, Fossil, Packs | Atomare Operationen in `Data/ProfileOps.luau` (prüfen und ändern ohne Warten), Handel als Zwei-Phasen-Abschluss mit Journal. |
| B5 | Doppelte Gutschrift eines Robux-Kaufs | `ProcessReceipt` | Ein einziger Handler, `Data.processReceipt` schreibt jede `PurchaseId` genau einmal gut und speichert vor `PurchaseGranted`. |
| B6 | Gamepass ohne Kauf freischalten | `PromptGamePassPurchaseFinished` | Teilweise, siehe S1. |
| B7 | Zwei Server laden denselben Spielstand | Beitritt, Serverwechsel | Session-Lock über `UpdateAsync` mit Session-ID. Wer den Lock verliert, wird ohne Speichern gekickt. |
| B8 | Datenverlust beim Herunterfahren | `BindToClose` | Alle Profile werden parallel gespeichert und freigegeben (Zeitlimit 25 s). |
| B9 | Zwei Anfragen gleichzeitig (Race) | Handel + Verkauf, Handel + Labor, Kampf + Handel | Handler warten nicht zwischen Prüfen und Ändern. `dino.tradeId`, `Data.isTradeBusy`, `isTrading` und `isInBattle` sperren gegenseitig. |
| B10 | Glück oder Währung erschleichen | Kampf-Belohnungen | Schwach, siehe S2 bis S4. |
| B11 | Abgesprochene Siege mit Zweitkonto | Gegnersuche, Aufgeben | Schwach, siehe S2. |
| B12 | Auto-Tipper und Makros | Kampf-Eingaben | Schwach, siehe S3. |
| B13 | Teleport und Position fälschen | VIP-Lounge, Park, Portale | Der Server versetzt selbst und prüft den Besitz. Die Position des eigenen Charakters gehört aber immer dem Client, siehe S7 und S8. |
| B14 | Andere Spieler belästigen | Einladungen, Handelsanfragen | Handel hat eine Abschalt-Einstellung. Einladungen hatten nichts, siehe S6. |
| B15 | Versteckte Daten auslesen | Stärkewert, Gegner-Inventar | Der Stärkewert verlässt den Server nie. Clients bekommen nur Anzeige-Daten. |
| B16 | Bestenlisten fälschen | `OrderedDataStore` | Werte kommen nur aus dem Profil. Freundeskämpfe zählen nicht. Abhängig von S2 bis S4. |

## 2. Was geprüft wurde und in Ordnung ist

- **Net** (`src/shared/Net.luau`): Remotes legt nur der Server an. Der Client wartet darauf.
- **Spielstand** (`src/server/Data/**`): Session-Lock, Autosave, `BindToClose`, Migrationen und die
  Reparatur beim Laden sind solide. `Data.update` verlangt, dass der Aufrufer in der Funktion nicht
  wartet. Alle heutigen Aufrufer halten das ein.
- **Handel** (`TradeService`): Zustandsmaschine mit Revisionsnummern, Sperrfrist, letzter Prüfung
  direkt vor `Data.executeTrade`, erneuter Prüfung bei jeder Profil-Änderung und Abbruch beim
  Kampfbeginn. Der Abschluss ist über das Journal wiederholbar und zählt nie doppelt.
- **Verkaufen** (`InventoryService`): Besitz, Sperre, Favorit, Team, Begleiter, Park und Handel
  werden geprüft. Der Preis kommt vom Server. Entfernen und Gutschrift laufen in einem Schritt.
- **DNA-Labor** (`LabService`): Die Vorschau wird beim Fusionieren neu berechnet. Beide Dinos
  entfernen, Kosten abziehen und Hybrid hinzufügen ist ein Schritt.
- **Fossilisieren** (`LevelingService`): Vorbereiten und Bestätigen mit Einmal-Token, gesperrt im
  Kampf und im Handel. XP vergibt nur der Server (kein Remote).
- **Ziehen und Packs** (`DrawService`): Abklingzeit, Glück, Seltenheit und Variante bestimmt der
  Server. Pack-Kauf zieht die Währung und legt die Dinos in einem Schritt an.
- **Dev-Products** (`MonetizationService`, `ProcessReceipt`): korrekt und idempotent. Ist der
  Spieler weg oder das Profil nicht geladen, bleibt der Kauf offen und Roblox liefert ihn erneut.
- **Saison-Pass** (`SeasonPassService`): Stufe erreicht, Premium, schon abgeholt und Platz im
  Inventar werden vor der Vergabe geprüft.
- **Begleiter** (`CompanionService`): Der Spielstand ist die letzte Instanz. Slots werden als
  Zielwert gesetzt, nie aufaddiert.
- **Park** (`ParkService`): Platz-Schlüssel nur in der genauen Schreibweise `p1` bis `p60`. Das Ziel
  einer Reise bestimmt der Server. Besuche sind im Kampf und im Handel gesperrt.
- **Lobby** (`LobbyService`): VIP-Zutritt nur nach Besitz-Prüfung und Abstands-Prüfung auf dem
  Server.
- **Bestenlisten und Lexikon**: reine Lese-Remotes ohne Parameter.
- **Gegnersuche** (`MatchmakingService`): Der Stärkewert wird in jedem Takt neu berechnet. Ein
  Teamwechsel nach dem Beitritt zur Suche bringt nichts.
- **Client** (`src/client/**`): kein eigener Kauf-Dialog, keine eigenen Remotes, keine Entscheidung
  über Werte. Der Client bewegt nur eigene Anzeige-Modelle und die Kamera.

## 3. Befunde

Schwere: HOCH = echter Schaden (Geld, Fortschritt, Wirtschaft). MITTEL = spürbarer Vorteil.
NIEDRIG = Ärgernis oder kleine Lücke. INFO = Hinweis ohne Handlungsdruck.

### S1 (HOCH) Gamepass-Kauf-Ereignis wurde blind geglaubt

Ort: `src/server/Services/MonetizationService/init.luau`, `onGamePassPurchaseFinished`.

Der Code schaltete einen Gamepass frei, sobald `MarketplaceService.PromptGamePassPurchaseFinished`
mit `wasPurchased = true` ankam. Der Kommentar dazu behauptete, der Client könne das Ereignis nicht
auslösen. Das ist nicht gesichert: Im DevForum gibt es mehrere Berichte, dass Exploiter das Ereignis
fälschen können. Die Frage ist dort umstritten und Roblox hat sie nicht offiziell beantwortet.

Folgen einer Fälschung:

- Für die Sitzung: 2× Glück, Dreifach-Öffnen, Auto-Öffnen, Schnell-Öffnen, VIP-Lounge.
- Dauerhaft: zusätzliche Inventarplätze. `Data.setInventorySlots` verkleinert nie
  (`src/server/Data/ProfileOps.luau:487`). Begleiter-Slots werden beim nächsten Beitritt wieder
  verkleinert, sobald Roblox sicher "nicht besessen" meldet.

Status: teilweise behoben, Rest offen. Details in Abschnitt 4 und 5.

Fehler-Runde 07.12.2026: Die dauerhafte Wirkung (Inventar- und Begleiter-Plätze im Spielstand) gibt es
jetzt nur noch nach einer Bestätigung durch `UserOwnsGamePassAsync` (Beitritts-Abfrage oder
Gegenprüfung nach dem Kauf). Ein gefälschtes Ereignis nach einem echten Kauf-Fenster bringt damit
höchstens die Sitzungs-Wirkungen (2× Glück, Öffnen-Pässe, VIP-Lounge) bis zum Verlassen.

Heute sind alle Gamepass-IDs noch Platzhalter (0). Die Lücke wird erst scharf, wenn echte IDs
eingetragen sind.

### S2 (HOCH, Design) Abgesprochene Siege geben Glück, Währung und Bestenlisten-Punkte

Orte: `src/shared/Config/Battle.luau:126` (`forfeitGivesFullReward = true`),
`src/shared/Config/Matchmaking.luau:62` (`rematchCooldownSeconds = 120`),
`src/server/Services/BattleService/init.luau:629` (`grantRewards`),
`src/server/Services/MatchmakingService/init.luau:680` (`onBattleEnded`).

Zwei Wege, beide mit Hauptkonto und Zweitkonto auf demselben Server:

1. **Aufgeben.** Das Zweitkonto gibt sofort auf. Der Sieger bekommt die volle Belohnung: einen
   Glücks-Sieg (+1 Glück, bis 5'000), die Siegesserie (bis ×3), Währung, XP, Pass-XP und einen Sieg
   in der Bestenliste. Die Bremse ist die Paar-Sperre von 120 Sekunden und die Sperre von 20
   Sekunden für den Aufgebenden. Das ergibt rund 25 Siege pro Stunde ohne jeden Aufwand.
2. **Verlieren lassen.** Das Zweitkonto tippt einfach nicht. Ausgespielte Kämpfe sperren laut Config
   nichts. Es gibt keine Grenze pro Paar. Dieser Weg ist schneller als Weg 1.

Die Gegnersuche hilft dabei sogar: Die Team-Stärke zählt nur die drei Team-Dinos. Das Hauptkonto
stellt drei schwache Dinos ins Team und trifft so zuverlässig das schwache Zweitkonto.

Status: behoben in der Fehler-Runde 07.12.2026 (Werte offen, Designer-Entscheid 12):
`forfeitGivesFullReward = false` mit `forfeitReward` (20 s Kampf UND eigener Schaden), "Kein Tippen"
zählt wie Aufgeben (`afk`), höchstens 5 belohnte Kämpfe pro Tag gegen denselben Spieler
(`dailyLimits.perOpponent`). Nach AFK setzt die Gegnersuche auch die Paar-Sperre. Abschnitt 4b.

### S3 (MITTEL) Die Tipp-Zeit kommt vom Client, Auto-Tipper sind möglich

Orte: `src/server/Services/BattleService/init.luau:1309` (`onTap`), `Combo.luau`
(`effectiveTime`), `src/shared/Config/Battle.luau:314` (`maxBackdateSeconds = 0.4`) und `:335`
(`minStdDevSeconds = 0.006`).

Der Client meldet, wann er getippt hat. Der Server erlaubt das Zurückdatieren bis zu 0,4 Sekunden,
damit hoher Ping fair bleibt. Das ist für ehrliche Spieler richtig. Ein Skript kann damit aber jeden
Kreis im perfekten Fenster melden. Der Makro-Schutz erkennt nur Serien, die unmenschlich gleichmässig
sind (Standardabweichung unter 6 Millisekunden über 12 Tipps). Ein Skript mit etwas Zufall fällt
nicht auf.

Ganz verhindern lässt sich das auf dem Server nicht, weil ein Rhythmusspiel den Zeitpunkt vom
Client braucht. Man kann es nur teurer machen.

Status: offen. Vorschläge in Abschnitt 5.

### S4 (MITTEL, Design) Bot-Kämpfe und Raids geben volle Belohnung ohne Tagesgrenze

Orte: `src/shared/Config/Battle.luau:109` (`modes`), `:162` (`countsForLuck = true`),
`src/shared/Config/Matchmaking.luau:69` (`bot.waitSeconds = 25`).

Wer allein auf einem leeren Server spielt, bekommt nach 25 Sekunden einen Bot mit gleicher
Team-Stärke und dafür die volle Belohnung. Zusammen mit S3 lässt sich Glück ohne Zutun erspielen.
Das ist gewollt (Bots sind der Ersatz für fehlende Gegner), aber es gibt keine Grenze pro Tag.

Status: behoben in der Fehler-Runde 07.12.2026 (Werte offen): höchstens 80 belohnte Bot-Kämpfe und 30
belohnte Boss-Raids pro UTC-Tag (`Config.Battle.dailyLimits`). Der Zähler liegt im Profil
(`battle.daily`). Untätige Raid-Teilnehmer bekommen nichts (`afk`). Abschnitt 4b.

### S5 (NIEDRIG) `Net.rateLimit` sperrte bei kleinen Raten für immer

Ort: `src/shared/Net.luau`, `Net.rateLimit`.

Der Burst war `2 × perSecond`. Bei einer Rate unter 0,5 pro Sekunde lag er unter 1. Der Eimer konnte
dann nie ein ganzes Token halten und jede Anfrage wurde abgelehnt. Heute liegt keine Config darunter
(die kleinsten Werte sind genau 0,5). Der Fehler wäre beim ersten kleineren Wert aufgetreten.

Zusätzlich konnte eine späte Anfrage nach `PlayerRemoving` den Eimer eines gegangenen Spielers neu
anlegen. Er wurde dann nie aufgeräumt.

Status: behoben.

### S6 (NIEDRIG) Einladungs-Spam beim Freundeskampf

Ort: `src/server/Services/BattleService/init.luau`, `onInviteFriend` und `onCancelInvite`.

Einladen und Zurückziehen im Wechsel öffnete beim Ziel etwa zwei Einladungs-Fenster pro Sekunde.
Es gab nur das allgemeine Limit von 2 Anfragen pro Sekunde und keine Möglichkeit, Einladungen
abzuschalten.

Status: behoben. Spam-Sperre pro Paar (Agent 35), seit der Fehler-Runde 07.12.2026 als
`Config.Battle.friendInvite.repeatBlockSeconds` mit eigenem Text `inviteBlocked`, und die Einstellung
"Kampf-Einladungen annehmen" (`friendInvite.settingKey`, Schalter im Einstellungen-Fenster).

### S7 (NIEDRIG) Ziehen ohne Nähe zum Portal

Ort: `src/server/Services/DrawService/init.luau:1109` (`handleDrawRequest`).

Der Server prüft nicht, ob der Spieler am Portal steht. Ein Skript kann von überall ziehen, auch aus
dem Park oder der VIP-Lounge. Die Abklingzeit gilt trotzdem und Ziehen ist gratis. Der Vorteil ist
nur der gesparte Weg.

Status: offen, bewusst nicht geändert. Eine Abstands-Prüfung würde Auto-Öffnen und ehrliche Spieler
mit Lag treffen. Das ist ein Design-Entscheid.

### S8 (NIEDRIG) VIP-Lounge ist nur eine Wand

Ort: `src/server/Services/LobbyService/init.luau`, `VipBuilder.luau`.

Der Zutritt läuft über einen Server-Teleport mit Besitz-Prüfung. Die Position des eigenen Charakters
gehört in Roblox aber immer dem Client. Ein Exploiter kann sich also hineinsetzen. In der Lounge gibt
es heute nichts von Wert (nur Dekoration und den Ausgang).

Status: akzeptiert. Regel für später: Was in der Lounge einen Vorteil gibt, muss
`MonetizationService.ownsPass(player, "VipLounge")` selbst prüfen und darf sich nie auf die Position
verlassen.

### S9 (INFO) Reihenfolge von `BindToClose` ist nicht garantiert

Ort: `src/server/Services/BattleService/init.luau:70`.

Der Kampf-Dienst nimmt an, dass sein `BindToClose` vor dem des Spielstands läuft, damit laufende
Kämpfe ohne Wertung enden. Roblox garantiert die Reihenfolge nicht. Im schlechtesten Fall wird beim
Herunterfahren ein Kampf als "verlassen" gewertet oder eine Belohnung geht verloren. Nach der
Freigabe nimmt der Spielstand keine Änderungen mehr an. Ein Duplikat ist nicht möglich.

### S10 (INFO) Fortschritt kann bei einem DataStore-Ausfall verloren gehen

Ort: `src/server/Data/DataConfig.luau:108` (`LockStaleSeconds = 180`), `Sessions.luau`.

Verliert ein Server den Session-Lock, wird der Spieler ohne Speichern gekickt. Das ist richtig
(sonst überschreibt ein alter Stand einen neuen). Der Verlust ist höchstens die Zeit seit dem
letzten erfolgreichen Speichern. Nach einem Server-Absturz muss der Spieler bis zu 3 Minuten
warten, bis der alte Lock als abgelaufen gilt.

### S11 (INFO) Park-Reise wartet auf Streaming

Ort: `src/server/Services/ParkService/Teleport.luau:78`, `LobbyService/init.luau:280`.

Die Prüfung "im Kampf oder im Handel" läuft vor dem Warten auf `RequestStreamAroundAsync`. Beginnt
in dieser Zeit ein Kampf, wird der Charakter trotzdem versetzt. Der Kampf läuft in der Oberfläche,
ein Schaden entsteht nicht.

### S12 (INFO) Kauf-IDs sind Platzhalter

Alle Gamepass- und Produkt-IDs in `src/shared/Config/Monetization.luau` sind 0. Der ganze
Kauf-Weg ist deshalb noch nie gegen Roblox gelaufen. Vor dem Start gehört er einmal vollständig
getestet (Checkliste, Block D).

## 4. Was behoben wurde

Alle Änderungen sind im Code mit `-- Agent 35:` kommentiert.

| Befund | Datei:Zeile | Änderung |
|---|---|---|
| S5 | `src/shared/Net.luau:102` | Spieler ohne `Parent` bekommen keinen neuen Eimer mehr (Rückgabe `false`). |
| S5 | `src/shared/Net.luau:113` | Burst ist `math.max(1, perSecond * 2)`. Für alle heutigen Config-Werte ändert sich nichts. |
| S1 | `src/server/Services/MonetizationService/init.luau:21` | Kopf-Kommentar berichtigt. |
| S1 | `src/server/Services/MonetizationService/init.luau:73` | Neues Feld `promptedAt` im Zustand, Konstante `GAMEPASS_PROMPT_WINDOW_SECONDS = 900`. |
| S1 | `src/server/Services/MonetizationService/init.luau:487` | `onGamePassPurchaseFinished` neu: Typen prüfen, Platzhalter-ID ignorieren, "gekauft" nur nach einem Kauf-Fenster des Servers glauben (ein Fenster = eine Gutschrift). Ohne Fenster fragt der Server Roblox (`UserOwnsGamePassAsync`) und schreibt nur bei "besessen" gut. Warnungen und die Nachfrage sind gedrosselt. |
| S1 | `src/server/Services/MonetizationService/init.luau:863` | `onRequestPurchase` merkt sich, dass der Server das Fenster geöffnet hat. |
| S6 | `src/server/Services/BattleService/init.luau:134` | Neue Tabelle `inviteBlockedUntil`, Konstante `INVITE_REPEAT_BLOCK_SECONDS = 30`. |
| S6 | `src/server/Services/BattleService/init.luau:492` | `closeInvite` sperrt das Paar Einladender und Ziel für 30 Sekunden. |
| S6 | `src/server/Services/BattleService/init.luau:1554` | `onInviteFriend` lehnt während der Sperre mit `rateLimited` ab. |
| S6 | `src/server/Services/BattleService/init.luau:1703` | Aufräumen, wenn der Spieler geht. |

## 4b. Fehler-Runde 07.12.2026 (Teil A)

| Befund | Datei | Änderung |
|---|---|---|
| S1 | `src/server/Services/MonetizationService/init.luau` (`ownsConfirmed`, `markOwned`, `verifyPurchase`) | Neues Feld `confirmed` im Zustand. `markOwned(player, key, confirmed)`: Ein Kauf-Ereignis mit Server-Fenster schaltet nur vorläufig frei (Sitzung). `verifyPurchase` fragt Roblox danach nach 3, 15, 60 und 180 s (`Config.Monetization.ownershipCheck.purchaseVerifyDelays`). Inventar- und Begleiter-Plätze (`refreshEffects`, `CompanionService.computeMaxSlots` über `ownsPassConfirmed`) nur bei bestätigtem Besitz. Ein Ereignis setzt `checked` nicht mehr, die Beitritts-Abfrage wird also nicht übersprungen. |
| S2 | `src/shared/Config/Battle.luau` | `forfeitGivesFullReward` true → false. Neu: `forfeitReward = { minSeconds = 20, minDamage = 1 }`, `afk = { minInputs = 1, minBattleSeconds = 20 }`, `dailyLimits = { perOpponent = 5, botBattles = 80, raidBattles = 30 }`. Neue Texte `opponentLeftNoReward`, `afkLoss`, `opponentAfk`, `limitOpponent`, `limitBot`, `limitRaid`. |
| S2/S4 | `src/server/Services/BattleService/init.luau` (`grantRewards`, `claimDailyReward`, `forfeitWinRewarded`, `opponentOf`) | Vor der Vergabe: Sieg durch Aufgabe/AFK nur mit 20 s und Schaden; Tageszähler pro Gegner, Bot, Raid. Gesperrt: Ergebnis zählt (Siege/Niederlagen), aber keine Währung, XP, Pass-XP, kein Glücks-Sieg, Serie bleibt stehen. `Ended.rewards.noReward` und `message` sagen warum. |
| S2 | `BattleService` (`finishSession`, `onTap`/`onBlock`/`onSuper`) | Eingaben pro Teilnehmer zählen. Kein Tippen = aufgegeben (`afk`). Im 1v1 gewinnt dann der aktive Gegner. |
| S2 | `src/server/Services/MatchmakingService/init.luau` (`onBattleEnded`) | Paar-Sperre auch nach einem AFK-Kampf. |
| S4 | `src/shared/Types/Profile.luau`, `src/server/Data/Migrations.luau` | Neues Feld `battle.daily = { day, pairs, bot, raid }`. Keine neue Schema-Version: ein neues Feld mit Standardwert wird beim Laden ergänzt (Regel in `Types/Profile.luau`); `sanitize` räumt es auf. |
| S6 | `BattleService` (`invitesEnabled`, `onInviteFriend`, `onSetInvitesEnabled`, `onGetState`), `src/shared/Battle/Events.luau` | Sperrzeit aus `friendInvite.repeatBlockSeconds`, Text `inviteBlocked`. Neue RemoteFunction `Battle.SetInvitesEnabled(enabled)`, Einstellung `battleInvites` im Profil, `GetState().invitesEnabled`. Ziel mit "aus": `invitesDisabled`. |
| S6 | `src/client/Controllers/MenuController/Windows/Settings.luau` | Schalter "Kampf-Einladungen annehmen" (Abschnitt Kampf). |

Was sich für ehrliche Spieler ändert:

- Gamepass-Kauf über den Shop: Sitzungs-Wirkungen sofort. Inventar- und Begleiter-Plätze erst, wenn
  Roblox den Besitz bestätigt (STUDIO-TEST: ob das im selben Server klappt oder erst beim nächsten
  Beitritt, Checkliste D3).
- Gegner gibt nach wenigen Sekunden auf: Der Sieg zählt, bringt aber nichts. Nach 20 s und eigenem
  Schaden gibt es die volle Belohnung.
- Wer einen ganzen Kampf nicht tippt (mindestens 20 s), verliert ihn.
- Viel-Spieler: Ab dem 81. Bot-Kampf, dem 31. Raid oder dem 6. Kampf gegen denselben Spieler am selben
  UTC-Tag gibt es nichts mehr. Die Simulation (Hardcore 72 Kämpfe pro Tag) liegt darunter.

Was sich mit der ersten Runde (Agent 35) für ehrliche Spieler geändert hatte:

- Gamepass-Kauf über den Shop: nichts. Der Server öffnet das Fenster und erwartet das Ereignis.
- Freundeskampf: Wer abgelehnt wurde oder seine Einladung zurückzieht, kann denselben Spieler erst
  nach 30 Sekunden wieder einladen. Die Meldung ist der vorhandene Text `rateLimited`
  ("Nicht so schnell! Bitte warte einen Moment."). Nach einem angenommenen Kampf gibt es keine Sperre.

## 4c. Shop-Ausbau 08.12.2026 (Robux-Angebote) – Sicherheits-Checkliste

Neue Angebote: Gamepässe 3× Glück, Doppelte Fossilien, Doppelte XP, Spielzeit ×2, Rebirth −50 %;
Dev-Products Tränke ×2/×5/×10, Max-Glück, Rebirth-Skip, Fossilien bis 100'000, Server-Glück ×2/×5, Meteor-Nuke.
Beschreibung: `docs/systeme/Monetization.md` Abschnitt 11.

| Punkt | Umsetzung | Datei |
|---|---|---|
| Idempotenz | Jede Gutschrift ist eine `grant`-Funktion in `makeGrant` und läuft nur über `Data.processReceipt` (PurchaseId im Profil, Belohnung und Beleg unteilbar, `PurchaseGranted` erst nach dem Speichern). Server-Glück und Meteor ändern zusätzlich Speicher des Servers: das passiert im selben `grant`, also genau einmal pro PurchaseId und Server. | `MonetizationService/init.luau` (`makeGrant`, `processPurchase`) |
| grant wartet nie | Server-Glück/Meteor nur Tabellen-Änderungen; Ansagen, Timer und Glück-Aktualisierung über `task.defer`/`task.delay`. Meteor: erst `Boosts.canQueueNuke()` prüfen, dann Max-Glück, Trophäe, Einschlag (nichts halb gutgeschrieben). | `MonetizationService/Boosts.luau` |
| Server-Glück nicht per Remote auslösbar | Kein Remote schreibt etwas: `Boosts`, `Announcement`, `MeteorStrike` sind nur Server → Client; `GetBoosts` liest nur (`Net.rateLimit` 2/s). `RequestPurchase` öffnet nur das Roblox-Kauf-Fenster. | `Boosts.init` |
| Nuke-Abklingzeit serverseitig | `Boosts.checkNuke()` in `RequestPurchase` (Antwort `nukeCooldown`/`nukeBusy`) und noch einmal in der Gutschrift (`canQueueNuke`, Schlange höchstens 3). Die Abklingzeit zählt ab dem Einschlag (600 s). | `Boosts.luau` |
| Kein dauerhafter Schaden für andere | Der Meteor ändert keine Spielstände anderer Spieler. Versteinern ist reine Client-Optik (Tag `DinoModel`, `Petrified`-Attribut am Client). | `ShopFxController/Petrify.luau` |
| Server-Glück endlos stapeln | Höchste Stufe zählt, Zeit-Deckel `maxQueuedSeconds` (Kauf-Fenster) und `hardMaxSeconds` (Gutschrift), Faktor-Deckel `Luck.stacking.caps.server`. | `Config/Monetization.luau`, `Config/Luck.luau` |
| Neue Gamepässe | Wirkung nur mit von Roblox bestätigtem Besitz (`needsConfirmation` → `hasPassEffect` → `ownsPassConfirmed`). Ein gefälschtes Kauf-Ereignis (S1) gibt also kein 3× Glück und keine doppelten Fossilien. | `MonetizationService.hasPassEffect` |
| Rebirth-Skip | Guthaben im Profil (`extra.Shop.rebirthSkips`), Verbrauch im selben unteilbaren Schritt wie `Data.rebirth`. Bedingungen (Welt, Glück-Deckel) bleiben. | `RebirthService.rebirth` |
| Max-Glück und Welten | Max-Glück steckt nicht in `permanent`: kein Welten-Freischalten, keine Rebirth-Bedingung per Kauf. | `Luck.compute` |
| Chancen vor dem Kauf | Alle Angebote mit Zufallswirkung in `oddsEffects`, Server-Sperre `oddsRequired` wie bisher. | `Config/Monetization.luau` |

Studio-Checkliste (zusätzlich zu D1–D7):

- [ ] D8: Zwei Spieler kaufen gleichzeitig `MeteorNuke`. Genau ein Einschlag jetzt, der zweite nach der
      Abklingzeit; beide Käufer bekommen Max-Glück und Trophäe genau einmal.
- [ ] D9: `ServerLuck5x` viermal hintereinander kaufen. Ab 60 Min. Restzeit `serverLuckFull`; mehr als
      120 Min. nie.
- [ ] D10: Server mit offenem Server-Glück-Kauf neu starten (Speichern scheitert). Beim nächsten Beitritt
      genau eine Gutschrift (auf dem neuen Server).
- [ ] D11: Client feuert `Monetization.Boosts`/`Announcement`/`MeteorStrike` (geht nicht: RemoteEvents
      Server → Client haben keinen Server-Handler) und spammt `GetBoosts` (2/s, danach nil).
- [ ] D12: `Luck3x` mit gefälschtem Kauf-Ereignis (wie D5): kein ×3 ohne Bestätigung von Roblox.

## 4d. Welle C (Agent C2, 08.12.2026): Münzen, Pets, Packs, Bestenlisten

Geprüft am Quelltext (kein Studio): Münzen (`Data.addCoins`/`spendCoins`/`exchange`, `ProfileOps`), Verkauf
(`InventoryService`), Pack-Kauf (`DrawService.performPackOpen`), Fusion-Kosten (`LabService`), Pets
(`CompanionService`: Einkommen, AFK, Plätze), Rebirth (`RebirthService`, `ProfileOps.rebirth`), Handel, Wochen-Listen
und Wochen-Champion (`LeaderboardService`, `Weekly.luau`), Spielzeit und Auto-Ziehen (`PlaytimeService`, `DrawService`),
Rate-Limits aller Remotes.

### In Ordnung (kein Fund)

- **Münzen:** Nur ganze, endliche Beträge >= 0 (`readCoinAmount`, `Util.isInteger` mit Prüfung auf NaN und Unendlich).
  Ausgeben prüft das Guthaben im selben Schritt und wird nie negativ. Höchststand 1e15, `stats.coinsEarned` gedeckelt.
  Kein Remote nimmt einen Betrag vom Client an.
- **Verkauf:** uid-Liste ohne Doppelte (Client-Liste und `checkUidList`), Sperren (Handel, Schutz, Favorit, Team, Pet,
  Park), Preis vom Server, Entfernen und Gutschrift in einem `Data.exchange`. Doppelter Verkauf derselben uid ist nicht
  möglich (zweiter Aufruf: `notOwned`).
- **Pack-Kauf:** Rate-Limit 2/s, Kauf-Abstand 1,5 s wird im unteilbaren Abschnitt geprüft und gesetzt (zwei gleichzeitige
  Käufe laufen nacheinander, der zweite bekommt `tooFast`). Nach dem Warten (Glück) werden Welt-Sperre, Platz und
  Guthaben neu geprüft. Währung weg und Karten dazu in einem `Data.exchange`. Preis und Pool nur aus der Config.
  Erwartungswert beim Verkauf aller Karten höchstens 48 % des Preises (Stufe 1 bei vollem Glück, Secret-Deckel 1 zu 3'000), also keine
  Gelddruckmaschine (Rechnung in `docs/balancing.md` 20).
- **Fusion-Kosten:** neu berechnet nach dem Warten, Abzug und Hybrid in einem `Data.exchange`, Sperre `busy` pro Spieler.
- **Pets:** Einkommen nur vom Server (Profil, Server-Uhr), höchstens 15 s pro Gutschrift, Summe höchstens 10 Mio./s,
  nur wenn nicht AFK. Pets müssen eigene Dinos ohne Handels-Sperre sein, nie mehr als `companionSlots`. Plätze nur aus
  bestätigtem Gamepass-Besitz und der Rebirth-Zahl. Pets sind nicht handelbar (`Trade.blockCompanionDinos`).
- **Rebirth:** gesperrt bei Kampf, Handel (`isTrading`, `Data.isTradeBusy`), Ziehen und Auto-Ziehen (`isDrawing`,
  2 s nach jedem Zug/Pack). Rebirth mitten im Pack-Kauf: Das Pack prüft nach seinem Warten Guthaben und Welten neu; nach
  dem Rebirth sind die Münzen 0, der Kauf scheitert mit `insufficientFunds`. Nichts wird doppelt gutgeschrieben.
- **Wochen-Champion:** Zwei Server schliessen dieselbe Woche ab: `UpdateAsync` auf den Wochen-Schlüssel, der erste
  gewinnt, alle anderen übernehmen seinen Eintrag. Lieferung genau einmal: Merker `extra.WeeklyChampion.got` und
  Abhol-Fach-Eintrag in EINEM `Data.update`, die Sitzungssperre verhindert eine zweite Lieferung auf einem anderen
  Server. Merker werden erst gelöscht, wenn die Woche nicht mehr geliefert wird.
- **Spielzeit:** nur Server-Zeit (`os.time` für den Tag, `os.clock` für die Sekunden), höchstens 5 s pro Takt, Abholen
  unteilbar. Eine Uhr des Clients wird nirgends benutzt (Ausnahme bleibt die Tipp-Zeit im Kampf, S3).
- **Rate-Limits:** Alle Remotes mit Client-Eingang rufen `Net.rateLimit` auf (Draw, Inventory, Lab, Companion,
  Leveling, Lexicon, Leaderboard, Lobby, Matchmaking, Battle, Monetization, Park, Playtime, Rebirth, SeasonPass, Trade,
  Tutorial), auch die neuen `Draw.GetPacks` (4/s) und `Draw.BuyPack` (2/s).
- **Fremde IDs:** Jede uid wird im eigenen Profil gesucht (`notOwned`), Pack- und Etappen-IDs nur aus der Config.

### S13 (MITTEL) Seltene Dinos im Kreis tauschen füllt "Seltenster Dino" und "Höchstes Level" (Woche)

Exploit-Weg: Eine Gruppe (oder ein Spieler mit Zweitkonten) reicht einen Secret-Dino (oder einen Dino auf Level 999)
per Handel reihum. Jeder Empfänger hat ihn kurz im Besitz, der Wochen-Höchstwert ("peak") bleibt. Alle haben denselben
Wert, und bei Gleichstand gewinnen bis zu 10 Konten den Wochen-Champion (Gold-Legendär + Trophäe). Ehrliche Spieler
fallen aus den Plätzen. Allzeit-"Seltenster Dino" steigt ebenso dauerhaft.

Fix: Getauschte Dinos tragen `traded = true` (`ProfileOps.applyTrade`). `Scores.ownedBest` zählt sie nicht, also weder
für den Wochen-Höchstwert noch für `stats.bestRarityScore`. Gezogen, Pack, Fusion, Geschenk, Abhol-Fach zählen weiter.
Ein Hybrid aus getauschten Eltern zählt (neuer Dino, die Eltern sind verbraucht). Texte der Listen nennen die Regel.

### S14 (MITTEL) "Meiste Kämpfe" und "Beste Siegquote" mit Aufgeben-Kämpfen gefüllt

Exploit-Weg: Zwei Konten treffen sich und eines gibt sofort auf (oder tippt nicht). Der Sieg ist unbelohnt (S2), zählte
aber in `battle.wins`, und beide Kämpfe zählten für "Meiste Kämpfe". Ohne Aufwand: viele Kämpfe pro Stunde und eine
Siegquote von 1000 ‰ für das Hauptkonto. Beide Listen haben Wochen-Champions.

Fix: "Meiste Kämpfe" zählt nur belohnte Kämpfe, Sieg oder Niederlage (neuer Zähler `stats.rewardedBattles`,
`BattleService.countLeaderboardBattle`; alter Spielstand startet bei allen bisherigen Kämpfen). "Beste Siegquote" =
belohnte Siege / (belohnte Siege + ALLE Niederlagen): Aufgeben schützt die Quote nicht, ein geschenkter Sieg hebt sie
nicht. Rest: Echt ausgespielte Kämpfe gegen ein Zweitkonto bleiben möglich, aber nur 5 pro Paar und Tag
(`dailyLimits.perOpponent`) und mit 20 s und Schaden.

### S15 (MITTEL, Design) AFK-Farmen der Pet-Münzen mit Makro

Exploit-Weg: "Aktiv" heisst heute: Eingabe (`Playtime.Activity`, kommt vom Client) oder Bewegung der eigenen Figur (gehört
dem Client) in den letzten 5 Min. Ein einfaches Tasten-Makro (kein Exploit nötig) hält den Spieler über Nacht aktiv. Die
Pets verdienen dann ohne Grenze (Beispiel Kurz nach 10 Std.: ca. 3'300 Münzen/s, 8 Std. = ca. 94 Mio. Münzen = knapp 8
Meteor-Packs zu 12 Mio.), dazu steigt die Wochen-Liste "Meiste Münzen". Die Spielzeit-Belohnungen sind pro Tag begrenzt und nicht
betroffen.

**Designer-Entscheid 08.12.2026: wird nicht geändert.** Keine 10-Min.-Aktivitätspflicht; das Online-Einkommen bleibt,
wie es ist (Risiko bewusst getragen). Neu dazu: Offline-Einkommen der Pets, höchstens 1 Std. pro Abwesenheit (4e).
Die Vorschläge bleiben als Hebel, falls die Wochen-Liste "Meiste Münzen" oder die Pack-Käufe auffällig werden:
1. Pet-Einkommen nur, wenn in den letzten 10 Min. eine Spielhandlung lief (Kampf, Zug von Hand, Pack, Verkauf, Labor),
   Auto-Ziehen zählt nicht. Eine Zeile in `CompanionService.tickIncome` plus ein Zeitstempel in `PlaytimeService`.
2. Tagesdeckel: volle Rate für die ersten N Std. aktiver Zeit pro UTC-Tag, danach 25 %.
3. "Meiste Münzen" nur aus Kampf und Verkauf zählen (Pets ausnehmen).

### S16 (NIEDRIG, Design) Auto-Ziehen läuft auch AFK

Auto-Ziehen (gratis nach 60 Min.) prüft kein AFK, so gedacht ("auch wenn der Spieler nichts tut"). Es stoppt bei vollem
Inventar (100 Plätze, ohne Gamepass nach ca. 85 Zügen); es gibt kein Auto-Verkaufen. Ein AFK-Spieler bekommt so höchstens
eine Inventar-Füllung, ca. 850 Glück aus Zügen. Kein Handlungsbedarf, solange es kein Auto-Verkaufen gibt.

### S17 (NIEDRIG, Design) Gleichstand an der Spitze der Wochen-Listen

"Beste Siegquote" (1000 ‰ nach 50 ehrlichen Bot-Siegen) und "Höchstes Level" (Level 999 bei Altspielern, jede Woche
gleich) enden oft im Gleichstand. Mehr als 10 Gleichstände: Die 10 Gewinner bestimmt die Reihenfolge des
OrderedDataStores (Zufall). Vorschläge: Wochen-Level als Zuwachs ("delta" auf `stats.highestLevel`) statt Höchstwert;
`winRate.minBattlesWeekly` höher (z. B. 100) oder Gleichstand nach mehr Kämpfen auflösen (Wert × 10'000 + Kämpfe).

### S18 (INFO) Handel verschiebt Werte, schafft keine

Münzen sind nicht handelbar. Wer Dinos eines Zweitkontos bekommt und verkauft, erhöht "Meiste Münzen" um den
Verkaufswert; der Dino ist danach weg. Das ist Zusammenlegen, kein Verdoppeln. "Seltenste Sammlung" zählt den aktuellen
Besitz; wer die Karten weitergibt, verliert den Wert beim nächsten Schreiben (spätestens beim Verlassen und beim
Wochenwechsel). Kein Fix nötig.

### Änderungen (alle im Code mit "Sicherheit C2" kommentiert)

| Befund | Datei:Zeile | Änderung |
|---|---|---|
| S13 | `src/server/Data/ProfileOps.luau:1510–1513` | `applyTrade`: eingehende Dinos mit `traded = true`. |
| S13 | `src/shared/Types/Profile.luau:64–67` | Feld `traded: boolean?` (ohne neue Schema-Version). |
| S13 | `src/server/Data/Migrations.luau:128–131` | `sanitize`: `traded` nur `true` oder `nil`. |
| S13 | `src/server/Services/LeaderboardService/Scores.luau:192–203` | `ownedBest` überspringt getauschte Dinos. |
| S14 | `src/server/Services/BattleService/init.luau:713–740` | Neu `countLeaderboardBattle` (Zähler `stats.rewardedBattles`), Aufruf in `grantRewards` (Zeile 820–824). |
| S14 | `src/server/Services/LeaderboardService/Scores.luau:150–176, 237` | `battleCounts`: belohnte Siege, alle Niederlagen; neu `battlesValue`; `snapshot` nutzt beide. |
| S13/S14 | `src/shared/Config/Leaderboards.luau:66, 86, 96, 124, 177–186, 211` | Texte der Listen, neu `Leaderboards.battles.statKey`. |

Studio-Checkliste (zusätzlich):

- [ ] G1: Secret-Dino an ein Zweitkonto tauschen. "Seltenster Dino" (Allzeit und Woche) des Empfängers ändert sich
      nicht; Tausch zurück: auch beim ersten Besitzer zählt der Dino nicht mehr (er ist jetzt getauscht).
- [ ] G2: Spielstand mit `traded = "x"` laden: Feld ist danach `nil`.
- [ ] G3: Zwei Konten, eines gibt nach 2 s auf: "Meiste Kämpfe" bleibt bei beiden gleich, die Siegquote des Siegers
      ändert sich nicht, die des Aufgebenden sinkt.
- [ ] G4: Alter Spielstand ohne `rewardedBattles`: nach dem ersten Kampf steht der Zähler auf den bisherigen Kämpfen
      (+1, wenn belohnt).
- [ ] G5: Pack kaufen und im selben Moment `Rebirth.Request`: entweder Pack gekauft (Rebirth meldet `drawing`) oder
      Rebirth gemacht (Pack meldet `insufficientFunds`), nie beides halb.
- [ ] G6: Wochen-Abschluss mit zwei Servern (Studio: zwei lokale Server, `closeDelaySeconds` klein): genau ein Eintrag
      in `DinoLB_WeeklyWinners_v1`, jeder Gewinner bekommt genau einen Abhol-Fach-Eintrag.

## 4e. Welle D (08.12.2026): Rebirth-Traits und Pet-Offline-Einkommen

Geprüft am Quelltext (kein Studio).

**Rebirth-Traits** (`docs/systeme/Traits.md`):

- Angebot würfelt nur der Server (`Traits.rollOffer` mit eigenem `Random`, `RebirthService`) und speichert es im
  selben Profil-Schritt wie den Rebirth (`ProfileOps.rebirth`, Feld `traitOffer`). Kein Remote würfelt neu; Rejoin,
  Server-Wechsel und Absturz zeigen dasselbe Angebot (`rebirth.pendingTraitOffer`).
- `Rebirth.ChooseTrait(index, expectedId)`: Rate-Limit 2/s, pcall. Index ganzzahlig 1 … 5, ID höchstens 64 Zeichen.
  `ProfileOps.chooseTrait` prüft im unteilbaren Schritt: Angebot offen (`noOffer`), Index im Angebot
  (`invalidArgument`), ID = gesehene ID (`stale`), Stapel unter `Traits.maxStacks` (`capped`), höchstens
  `DataConfig.MaxTraits` Einträge (`limitReached`). Danach Stapel +1, `traitPicks` +1, Angebot leer. Ein zweiter
  Aufruf trifft kein Angebot mehr (`noOffer`): keine doppelte Wahl.
- Deckel pro Trait und pro Wirkung rechnet nur `Traits.getBonuses`; alle Dienste (Kampf, Ziehen, Packs, Pets,
  Fossilien, Fusion, XP) lesen nur daraus. Unbekannte IDs im Profil wirken nicht.
- Nächster Rebirth gesperrt, solange ein Angebot offen ist (`traitPending`, im Profil-Schritt geprüft).
- Pack-Rabatt: Anzeige und Kauf nutzen denselben Preis (`Traits.discounted`); der Kauf rechnet ihn auf dem Server neu.

**Pet-Offline-Einkommen** (Designer-Entscheid 08.12.2026, `docs/systeme/Companions.md` 5):

- Stempel `extra.Pets = { lastSeen, rate }` nur vom Server (`os.time()`, Rate aus dem Profil). Gutschrift höchstens
  `offlineMaxSeconds` (3'600 s) × Rate; Rate = kleinere von gespeicherter und aktueller (nichts über den Rebirth).
- `Data.takePetOfflineStamp` liest und löscht in einem Schritt, die Gutschrift folgt ohne Warten. Zweites Laden
  (Rejoin, anderer Server) findet keinen Stempel mehr; neu gestempelt wird erst nach dem Nehmen. Ein Absturz zählt
  höchstens die Zeit seit dem letzten Stempel (60 s) doppelt.
- Negative Zeit (Stempel aus der Zukunft, Uhr eines anderen Servers) gibt nichts. Der Client schickt nichts.
- Wer jede Stunde neu beitritt, bekommt nicht mehr als ein Spieler, der die ganze Zeit online ist.

Studio-Checkliste (zusätzlich):

- [ ] H1: Rebirth, „Später“, Spiel verlassen, neu beitreten: dieselben 3 Karten. Rebirth-Knopf meldet „Wähle zuerst
      deinen Trait“.
- [ ] H2: Konsole `ChooseTrait:InvokeServer(9)`, `(1, "XpBoost")` (nicht im Angebot), `(1.5)`: abgelehnt, Angebot
      bleibt. Zweimal schnell `(1, <ID>)`: nur ein Stapel.
- [ ] H3: Pets ausrüsten, verlassen, nach 2 Min. beitreten: Meldung mit Rate × 120. Sofort neu beitreten: keine
      zweite Gutschrift.
- [ ] H4: Pets ausrüsten, Rebirth, sofort verlassen und nach 1 Std. beitreten: 0 Münzen (keine Pets mehr).
      Welle E: die Pets bleiben, darum jetzt Münzen mit der Rate auf Level 1 (kleinere von gespeicherter und
      aktueller Rate).

## 4f. Welle E (08.12.2026): Regel-Umbau Rebirth, Pets, Spielzeit

Geprüft am Quelltext (kein Studio).

**Rebirth unteilbar und gesperrt.** `ProfileOps.rebirth` prüft zuerst alles und ändert dann nur mit Zuweisungen,
die nicht scheitern (Münzen 0, Level aller Dinos 1 / XP 0, Glück, Zonen, Serie, Trait-Angebot) in EINEM Schritt.
Der RebirthService lehnt vorher ab (und prüft im nicht wartenden Teil nochmal):

- Kampf (`BattleService.isInBattle`), Handel (`TradeService.isTrading`, `Data.isTradeBusy`, auch vorbereitet;
  zusätzlich `ProfileOps.rebirth`: Dino mit `tradeId`),
- Ziehung und **Pack-Kauf** (`DrawService.isDrawing`; neu: `markDrawActivity` schon beim Druck auf „Pack kaufen",
  vor allen Prüfungen),
- **offenes Robux-Kauf-Fenster** (`MonetizationService.isPurchasing`, Code `buying`, höchstens
  `Monetization.purchaseBusySeconds` = 20 s nach dem Öffnen; abgebrochen → sofort frei). So landet eine
  Kauf-Gutschrift nicht mitten im neuen Durchgang.

**Überspringen / Neu würfeln (Robux).** Wirkung nur aus der `ProcessReceipt`-Gutschrift (wartet nie). Vor dem
Kauf-Fenster prüft der Server (`blockedReason`): Glück schon am Deckel (`rebirthFillNotNeeded`), Guthaben voll
(`rebirthFillFull`, `traitRerollFull`). Kommt die Gutschrift trotzdem unpassend an, wird sie als Guthaben im Profil
gespeichert (`extra.Shop.luckFills` / `traitRerolls`), nie verloren. Das Remote schickt keine Werte, nur den Wunsch.

**Sitzungs-Pass (Spielzeit 60 Min.).** Nur Arbeitsspeicher (`MonetizationService` PlayerState `sessionPass`),
nie im Profil, nie im Abhol-Fach, nicht handelbar. Kein Duplikat: Stufe 60 steht in `playtime.claimed` der Sitzung,
die über Rejoin hinweg weiterläuft; `grantSessionPass` gibt höchstens einen Pass pro Spieler und Server
(`alreadyActive` → Ersatz-Fossilien) und erst, wenn der echte Gamepass-Besitz geladen ist (`notReady`, sonst würde
ein gekaufter Pass gewürfelt). Der Pass schaltet keine dauerhaften Wirkungen frei (keine Inventar-/Pet-Plätze im
Pool, `refreshEffects` zählt nur bestätigten Besitz über `ownsConfirmed`).

**Spielzeit pro Sitzung – kein Gewinn durch Rejoin.** Die Sitzung läuft weiter, solange `playtime.lastSeen`
höchstens `session.resumeSeconds` (30 Min.) alt ist; `lastSeen` stempelt der Server (`os.time()`; alle 30 s beim Zählen, AFK alle
10 Min., beim Verlassen). Wer neu beitritt, behält Sekunden und Haken; eine neue Sitzung gibt es erst nach 30 Min. Pause.
Uhren-Abweichung: `lastSeen` bis 120 s in der Zukunft gilt noch als dieselbe Sitzung, weiter weg als neue (ohne
Vorteil, weil die alte dann ins Abhol-Fach geht und die neue bei 0 beginnt). „Alle überspringen" erhöht nur die
Sekunden der laufenden Sitzung (Robux), nicht `playtime.total`.

**EquipBest.** Der Client schickt nur einen Modus (`nil`/`"balanced"`/`"coins"`/`"luck"`, sonst
`invalidArgument`). Der Server wählt nur aus `profile.dinos` des Spielers, ohne Dinos mit `tradeId`, und schreibt
über denselben Weg wie `Equip` (Besitz, Doppelte, Plätze geprüft). Fremde UIDs sind darum unmöglich. Rate-Limit
wie Equip (4/s).

**Mehr Platz (Fossilien).** `Inventory.BuySlots` ohne Argument; Stufe, Preis und Plätze bestimmt der Server
(`Draw.getSlotUpgrade`). `ProfileOps.buyInventorySlots` prüft Stufe (`stale` gegen Doppelklick), Deckel
`MaxInventorySlots` und Guthaben und bucht in einem Schritt. Rate-Limit 1/s.

**Pet-Glück.** Nur aus dem Profil (`CompanionService.getPetLuckPercent`), gedeckelt (100 %, Faktor ×2), zählt nicht
für die Zonen.

Studio-Checkliste (zusätzlich):

- [ ] W1: Pack kaufen und im selben Moment Rebirth drücken: `drawing`. Robux-Fenster offen + Rebirth: `buying`.
      Fenster abbrechen: Rebirth sofort möglich.
- [ ] W2: Handel vorbereiten, Rebirth: `inTrade`. Kampf: `inBattle`.
- [ ] W3: Spielzeit-Stufe 60 abholen, Remote `Claim(60)` doppelt feuern: ein Pass. Rejoin: Pass weg, Stufe
      abgeholt, kein neuer Pass.
- [ ] W4: Rejoin nach 1 Min.: Zähler läuft weiter, keine Stufe doppelt. Server wechseln: dito.
- [ ] W5: Konsole `Companion.EquipBest:InvokeServer("x")` → `invalidArgument`; `EquipBest()` mit einem Dino im
      Handel: dieser wird nicht ausgerüstet.
- [ ] W6: `Inventory.BuySlots` zehnmal schnell: höchstens eine Stufe pro Sekunde, Preis jeweils die nächste Stufe.

## 5. Was offen bleibt

### Zu S15: AFK-Farmen der Pet-Münzen (MITTEL, entschieden)

Siehe Abschnitt 4d. Designer-Entscheid 08.12.2026: keine Aktivitätspflicht, S15 bleibt, wie es ist. Die frühere
Empfehlung (Vorschlag 1, Spielhandlung in den letzten 10 Min.) ist damit verworfen; sie bleibt als Hebel notiert.

### Zu S1: Restrisiko beim Gamepass-Kauf (HOCH, braucht Entscheid)

Stand 07.12.2026: Ausweg 2 ist umgesetzt, aber anders als unten beschrieben: Die Plätze werden nicht
zurückgenommen, sondern erst nach einer Bestätigung durch Roblox vergeben. Offen bleiben die
Sitzungs-Wirkungen nach einer Fälschung mit Kauf-Fenster (bis zum Verlassen) und Ausweg 1 (D5).

Die Änderung von Agent 35 stoppt nur die einfache Fälschung ohne vorheriges Kauf-Fenster. Wer zuerst
`Monetization.RequestPurchase` schickt und danach das Ereignis fälscht, kommt weiter durch, falls
das Fälschen überhaupt funktioniert. Eine sichere Prüfung direkt nach dem Kauf gibt es nicht, weil
`UserOwnsGamePassAsync` Antworten zwischenspeichert und nach einem echten Kauf im Spiel noch "nicht
besessen" liefern kann.

Auswege, nach Aufwand sortiert:

1. **Im Studio und im Live-Test klären, ob die Fälschung funktioniert** (Checkliste D5). Wenn nicht,
   ist der Befund erledigt.
2. **Dauerhafte Wirkung zurücknehmen.** Inventarplätze beim Beitritt wieder verkleinern, wenn Roblox
   sicher "nicht besessen" meldet (wie heute schon bei Begleiter-Slots). Dann hält eine Fälschung
   nur eine Sitzung. Nötig: `Data.setInventorySlots` darf verkleinern. Zu klären: Was passiert mit
   Dinos über der Grenze (Vorschlag: sie bleiben, nur neues Ziehen ist gesperrt).
3. **Wertvolle Vorteile als Dev-Product verkaufen.** `ProcessReceipt` läuft nur auf dem Server und
   ist nicht fälschbar. Der Saison-Pass macht das schon so.
4. **Besitz über Open Cloud prüfen** (Inventar-API mit API-Schlüssel und `HttpService`). Sicher,
   aber aufwendig.

Nebenwirkung der Änderung, im Studio zu prüfen: Kommt ein echtes "gekauft" ohne Kauf-Fenster des
Servers (zum Beispiel später durch einen Kauf-Dialog im Client), wird der Pass erst nach der
Nachfrage bei Roblox aktiv, im schlechtesten Fall erst beim nächsten Beitritt. Kauf-Dialoge müssen
deshalb weiter über `Monetization.RequestPurchase` laufen.

### Zu S2: abgesprochene Siege (HOCH, Config und Design)

Stand 07.12.2026: Punkte 1, 2 (als "20 s UND Schaden des Siegers"), 3 (als Tagesgrenze pro Paar) und 4
sind umgesetzt, siehe Abschnitt 4b. Offen: Werte im Spiel prüfen; Siege ohne Belohnung zählen weiter
für die Bestenliste "Meiste Siege".

Zu ändern in `src/shared/Config/Battle.luau` und `src/shared/Config/Matchmaking.luau` (nicht mein
Bereich), dazu wenig Code in `BattleService` und `MatchmakingService`:

- `forfeitGivesFullReward = false` setzen. Der Sieg zählt dann noch, bringt aber keine Währung, keine
  XP und keine Pass-XP.
- Ein Sieg durch Aufgeben soll nur für Glück und Serie zählen, wenn der Kampf eine Mindestdauer
  hatte oder der Verlierer einen Mindestschaden gemacht hat.
- Die Paar-Sperre auch nach ausgespielten Kämpfen setzen, oder besser: pro Paar und Tag nur die
  ersten N Kämpfe belohnen.
- Einen Kampf, in dem der Verlierer nie getippt hat, wie Aufgeben behandeln.

### Zu S3 und S4: Auto-Tipper und Bot-Farmen (MITTEL, Config und Design)

- Den Makro-Schutz erweitern: neben der Streuung auch den Anteil perfekter Treffer über viele Kämpfe
  und die Streuung der gemeldeten Verzögerung (gemeldete Zeit gegen Ankunftszeit) auswerten.
- Verdächtige Konten nicht sperren, sondern nur die Belohnung kürzen (das macht `flaggedUntil` schon
  so).
- Belohnungen aus Bot-Kämpfen pro Tag begrenzen oder nach den ersten N Siegen abflachen lassen.
- `netcode.maxBackdateSeconds` im Betrieb beobachten und so klein wie möglich halten.

### Zu S6: Einladungen abschalten (NIEDRIG, UI und Config)

Stand 07.12.2026: umgesetzt, siehe Abschnitt 4b.

Der Handel hat `Trade.SetRequestsEnabled`. Für Freundeskampf-Einladungen fehlt das Gegenstück. Nötig
sind ein Schalter im Einstellungs-Fenster (`src/client/**`), ein Einstellungs-Schlüssel und eine
Prüfung in `onInviteFriend`. Die Sperrzeit von 30 Sekunden steht als Konstante im Dienst und sollte
in `Config/Battle.luau` (`friendInvite`) wandern.

### Weitere offene Punkte

- S7: Abstands-Prüfung beim Ziehen, falls der Weg zum Portal Teil des Spiels sein soll.
- S9: Die Annahme zur Reihenfolge von `BindToClose` im Studio prüfen (Checkliste C4).
- S12: Kauf-Weg mit echten IDs testen.

## 6. Studio-Test-Checkliste für Missbrauchsfälle

Aufbau: Studio, "Test" mit lokalem Server und 2 Spielern. Gefälschte Anfragen schickt man im
Client-Fenster über die Befehlsleiste. Die Remotes liegen unter `ReplicatedStorage.Remotes.<System>`.
Beispiel:

```lua
local R = game.ReplicatedStorage.Remotes
print(R.Lab.Fuse:InvokeServer("gibtsnicht", {}, 123))
```

Erwartet wird überall: saubere Ablehnung, kein Fehler im Server-Log, keine Änderung am Spielstand.

### A. Eingaben und Spam

- [ ] A1: Jedes Remote mit `nil`, einer Tabelle, `0/0` (NaN), `math.huge`, einem Text mit 100'000
      Zeichen und einer fremden `uid` aufrufen. Kein Server-Fehler, keine Wirkung.
- [ ] A2: Jedes Remote in einer Schleife 1'000-mal feuern. Der Server bleibt flüssig, die Antworten
      sind `rateLimited` oder bleiben aus.
- [ ] A3: `Park.GetState` 20-mal schnell aufrufen. Die erste Antwort kommt, danach `nil`, nach 2
      Sekunden wieder eine (Prüfung der Änderung an `Net.rateLimit`).
- [ ] A4: `Park.Place` mit `"p0"`, `"p61"`, `"p01"`, `"P1"` und einer Zahl. Alles wird abgelehnt.

### B. Duplikate und Race Conditions

- [ ] B1: Denselben Dino in den Handel legen und gleichzeitig `Inventory.Sell` schicken. Der Verkauf
      wird abgelehnt.
- [ ] B2: Im Handel beide bestätigen und im selben Moment `Lab.Fuse` mit einem angebotenen Dino
      schicken. Entweder Handel oder Fusion, nie beides. Die Dino-Zahl beider Spieler stimmt danach.
- [ ] B3: `Inventory.Sell` mit derselben `uid` zweimal in einer Liste und zweimal direkt
      hintereinander. Es gibt nur eine Gutschrift.
- [ ] B4: `Lab.Fuse` mit `uidA == uidB`. Ablehnung.
- [ ] B5: `Leveling.ConfirmFossilize` zweimal mit demselben Token. Nur das erste Mal wirkt.
- [ ] B6: `SeasonPass.ClaimTier` für dieselbe Stufe zweimal schnell hintereinander. Eine Belohnung.
- [ ] B7: `Draw.BuyPack` mit zu wenig Währung und mit vollem Inventar. Keine Währung weg, kein Dino.
- [ ] B8: Während des Handels verlässt ein Spieler das Spiel genau in der Ausführung. Nach dem
      erneuten Beitritt hat jeder Dino genau einen Besitzer.
- [ ] B9: Handel offen, dann Gegnersuche starten, und umgekehrt. Nie beides gleichzeitig.
- [ ] B10: Im Kampf `Battle.SetTeam`, `Lab.Fuse`, `Inventory.Sell` und `Leveling.PrepareFossilize`
      mit einem Team-Dino. Alles wird abgelehnt.

### C. Spielstand

- [ ] C1: Mit demselben Konto in zwei Studio-Servern beitreten (oder schnell den Server wechseln).
      Der zweite Server wartet auf den Lock. Kein Fortschritt geht verloren.
- [ ] C2: Dino ziehen, sofort den Server stoppen. Nach dem Neustart ist der Dino da.
- [ ] C3: DataStore-Fehler beim Laden erzwingen (zum Beispiel in `Data/MockDataStore.luau`). Der
      Spieler kommt nicht mit einem leeren Stand ins Spiel und nichts wird überschrieben.
- [ ] C4: Server stoppen, während ein Kampf läuft. Kein Spieler bekommt eine Niederlage oder einen
      Sieg (Befund S9). Das Server-Log prüfen.
- [ ] C5: Einen alten Spielstand (frühere Schema-Version) laden. Die Migration läuft, nichts fehlt.

### D. Käufe (erst mit echten IDs möglich)

- [ ] D1: Dev-Product kaufen. Genau eine Gutschrift. Danach neu beitreten: keine zweite Gutschrift.
- [ ] D2: Dev-Product kaufen und im Moment der Bestätigung das Spiel verlassen. Die Gutschrift kommt
      beim nächsten Beitritt, genau einmal.
- [ ] D3: Gamepass über den Shop kaufen. Er ist sofort aktiv. Im Server-Log steht
      `[Monetization] Gamepass "<Schlüssel>" im Spiel gekauft`. Beim Inventar-Pass: Kommen die
      Plätze nach spätestens 180 s (Gegenprüfung) oder erst beim nächsten Beitritt?
- [ ] D4: Kauf-Fenster öffnen und abbrechen. Meldung "Kauf abgebrochen.", kein Pass.
- [ ] D5: Die Fälschung nachstellen. Im Client-Fenster mit erhöhten Rechten (Studio-Befehlsleiste)
      `game:GetService("MarketplaceService"):SignalPromptGamePassPurchaseFinished(game.Players.LocalPlayer, <ID>, true)`
      aufrufen, einmal ohne vorheriges Kauf-Fenster und einmal direkt nach `RequestPurchase`.
      Erwartet ohne Fenster: Warnung im Server-Log, kein Pass. Mit Fenster: Das Ergebnis zeigt, ob das
      Restrisiko aus S1 echt ist. Hinweis: Das Studio sagt nicht sicher, was ein Exploit im
      Live-Spiel kann.
- [ ] D6: Gamepass ausserhalb des Spiels kaufen (Webseite), dann beitreten. Der Pass ist nach der
      Abfrage beim Beitritt aktiv.
- [ ] D7: `Monetization.RequestPurchase` mit unbekanntem Schlüssel, mit schon besessenem Pass und
      ohne vorherige Chancen-Anzeige bei einem Glücks-Angebot. Antworten `unknownKey`,
      `alreadyOwned`, `oddsRequired`.

### E. Kampf, Gegnersuche, Glück

- [ ] E1: `Battle.Tap` mit einer Zeit weit in der Zukunft und weit in der Vergangenheit. Der Treffer
      wird mit der gedeckelten Zeit bewertet, nie besser.
- [ ] E2: `Battle.Tap` für einen Kreis, der noch nicht dran ist, und zweimal für denselben Kreis.
      Keine doppelte Wertung.
- [ ] E3: `Battle.Tap` mit einer fremden oder alten `battleId`. Keine Wirkung.
- [ ] E4: Ein Skript, das jeden Kreis mit genau gleichem Abstand tippt. Der Makro-Schutz greift
      (Befund S3: mit etwas Zufall greift er nicht).
- [ ] E5: Zwei Konten, eines gibt sofort auf. Notieren, was der Sieger bekommt, und wie oft das pro
      Stunde geht (Befund S2).
- [ ] E6: Zwei Konten, eines tippt nie. Prüfen, ob sie sofort wieder gegeneinander gelost werden
      (Befund S2).
- [ ] E7: Freundeskampf gewinnen. Kein Glück, keine Währung, kein Sieg in der Bestenliste.
- [ ] E8: Einen Spieler einladen, zurückziehen, sofort wieder einladen. Die zweite Einladung wird 30
      Sekunden lang abgelehnt (Text `inviteBlocked`). Nach einem angenommenen Kampf geht die nächste
      Einladung sofort.
- [ ] E11: Beim Ziel "Kampf-Einladungen annehmen" ausschalten. Einladen wird mit `invitesDisabled`
      abgelehnt. Offene Einladung an das Ziel wird beim Ausschalten abgelehnt. Nach neuem Beitritt
      steht der Schalter weiter auf aus.
- [ ] E12: 1v1, ein Konto gibt nach 5 s auf: Sieger bekommt nichts, Meldung `opponentLeftNoReward`.
      Nach 25 s und Schaden: volle Belohnung.
- [ ] E13: 1v1, ein Konto tippt nie (mindestens 20 s). Es verliert auch dann, wenn seine Dinos
      gewinnen würden; der Gegner gewinnt. Im Raid bekommt ein untätiger Spieler nichts.
- [ ] E14: 6 Kämpfe gegen denselben Spieler am selben Tag: der 6. bringt nichts (`limitOpponent`).
      Nach Mitternacht UTC wieder Belohnung.
- [ ] E9: In der Suche das Team gegen drei schwache Dinos tauschen. Der Gegner passt zum neuen Team.
- [ ] E10: Im Client nach dem Stärkewert suchen (Attribute, Remote-Daten). Er taucht nirgends auf.

### F. Position und Teleport

- [ ] F1: Ohne VIP-Pass den VIP-Prompt auslösen, auch aus grosser Entfernung (in der Befehlsleiste
      `prompt:InputHoldBegin()` auf dem `ZonePrompt` der Zone `VipLounge`). Kein Teleport.
- [ ] F2: `Park.Visit` mit der eigenen UserId, einer fremden, einer nicht vorhandenen und einer
      Kommazahl. Nur offene Parks sind erreichbar.
- [ ] F3: `Park.Visit` im Kampf und im Handel. Ablehnung.
- [ ] F4: `Park.Visit` 10-mal schnell auf verschiedene Ziele. Der Charakter landet im letzten Ziel
      und fällt nicht durch den Boden.
- [ ] F5: `Draw.RequestDraw` weit weg vom Portal (Befund S7). Heute klappt das. Entscheiden, ob das
      so bleiben soll.
- [ ] F6: Der Park-Besitzer verlässt das Spiel, während ein Besucher da ist. Der Besucher steht
      danach in der Lobby.

## 7. Regeln für neuen Code

1. Ein Remote nimmt nie einen Wert an, den der Server selbst ausrechnen kann.
2. Jeder Handler prüft Typ, Länge und Bereich und ruft `Net.rateLimit` auf.
3. Zwischen "prüfen" und "ändern" wird nie gewartet. Alles, was beides braucht, läuft über eine
   Operation in `Data/ProfileOps.luau`.
4. Robux-Wirkungen kommen nur aus `ProcessReceipt` oder aus einer Besitz-Abfrage bei Roblox. Ein
   Ereignis, das der Client beeinflussen kann, ist kein Beweis.
5. Die Position eines Spielers ist kein Beweis. Was Wert hat, prüft Besitz oder Zustand.
6. Kauf-Dialoge öffnet nur der Server (`Monetization.RequestPurchase`).
7. Shop-Ausbau 08.12.2026: Wirkungen für ALLE im Server (Server-Glück, Meteor) entstehen nur in einer
   `ProcessReceipt`-Gutschrift. Grenzen (Abklingzeit, Deckel) prüft der Server vor dem Kauf-Fenster und in der
   Gutschrift. Neue Gamepässe wirken nur mit bestätigtem Besitz (`needsConfirmation`).
8. Welle C 08.12.2026: Was eine Bestenliste mit Belohnung füllt, zählt nur aus eigener Leistung: belohnte Kämpfe,
   selbst erhaltene Dinos (nicht `traded`). Ein Wert, den zwei Konten ohne Aufwand hin- und herschieben können, gehört
   nicht in eine Wochen-Liste.
