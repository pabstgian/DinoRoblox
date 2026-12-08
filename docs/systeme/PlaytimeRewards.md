# Spielzeit-Belohnungen (fast-paced, 07.12.2026)

Wer aktiv spielt, bekommt pro Tag nach 3, 5, 10, 15, 20, 25 und 30 Minuten je eine Belohnung.
Designer-Entscheid "fast-paced" vom 07.12.2026. Der Server zählt und entscheidet alles. Der Client zeigt nur an
und meldet Eingaben.

**Stand:** von Hand gegengelesen, `rojo build` läuft, **nicht in Roblox Studio gelaufen** (kein Luau-Compiler).
Unsichere Stellen sind im Code mit `-- STUDIO-TEST:` markiert. Testliste in Abschnitt 11.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/shared/Config/PlaytimeRewards.luau` | Belohnungen (`rewards`), Tageslänge, AFK-Zeit, Boost-Regeln, Abhol-Fach-Grösse, Intervalle, Leiste, Sounds, Texte. Nicht in `Config/init.luau`: `require(ReplicatedStorage.Shared.Config.PlaytimeRewards)`. Der Block `rewards` wird auch von `tools/sim/progression.py` gelesen: nur Tabellen-Literale |
| `src/server/Services/PlaytimeService/init.luau` | Server: zählen, AFK, Tageswechsel, Abholen, Abhol-Fach, Remotes |
| `src/client/Controllers/PlaytimeController/init.luau` | Client: Leiste, lokaler Countdown, Meldungen, Sounds, Eingaben melden |
| `src/shared/Types/Profile.luau` | Typen `Playtime`, `MailboxEntry`; Felder `playtime`, `mailbox` mit Standardwert |
| `src/server/Data/Migrations.luau` | `sanitize`: Block für `playtime` und `mailbox` (am Ende) |
| `src/server/Services/DrawService/init.luau` | Boost-Stellen (`hasPassOrBoost`, `refreshPlayer`), markiert mit "fast-paced 07.12.2026" |
| `src/server/Services/MonetizationService/init.luau`, `Odds.luau` | Chancen-Anzeige zählt den Boost "2× Glück" (`hasLuckBoost`, `luckBoostOnly`) |
| `src/shared/Config/Sounds.luau` | Plätze `playtimeReady`, `playtimeClaim` (leer = stumm) |

## 2. Regeln

- **Tag:** UTC-Tag `os.time() // dayLengthSeconds` (86400). Der Zähler setzt sich nur beim Wechsel des UTC-Tages
  zurück, nicht beim Neubeitritt. So bringt Rejoin nichts.
- **Stufen:** `PlaytimeRewards.rewards`, aufsteigend nach `minutes`. Eine Stufe ist "bereit", sobald die aktiven
  Sekunden des Tages `minutes * 60` erreichen. Sie bleibt bereit, bis sie abgeholt wird oder der Tag wechselt.
- **Abholen:** Knopf "Abholen" in der Leiste (`Claim("all")`): erst das Abhol-Fach, dann alle bereiten Stufen.
- **Ungültige Stufen** (unbekannte Seltenheit, fehlende Sekunden, Boost nicht erlaubt, doppelte Minuten) meldet der
  Server beim Start mit `warn` und lässt sie weg.
- `enabled = false`: kein Zählen, keine Stufen. Die Leiste erscheint nur noch, wenn das Abhol-Fach etwas enthält.

## 3. Belohnungsarten

| `kind` | Felder | Wirkung |
|---|---|---|
| `Dino` | `rarity` | zufällige Art dieser Seltenheit aus allen für den Spieler offenen Portalen (Welten, seit Rebirth 07.12.2026; `Config.Portals`, gefiltert mit `Config.Limited.isAvailable`, plus `Limited.extraPortals`). Gibt es keine Art dieser Seltenheit, nimmt der Server die nächst häufigere. Variante `None`, Level 1, über `Data.addDino` (Lexikon trägt der Spielstand selbst ein; Lexikon- und Bestenlisten-Dienst reagieren auf "dinos"). Zählt **nicht** als Zug (`totalDraws` bleibt) |
| `Potion` | `potionId`, `seconds` | `Data.addPotionTime`: sofort aktiv, verlängert einen laufenden Trank |
| `Currency` | `amount` | `Data.addCurrency` (Fossilien) |
| `Boost` | `passKey`, `seconds` | Gamepass auf Zeit, siehe Abschnitt 8. Nur `allowedBoostPasses` (`Luck2x`, `FastOpen`) |

## 4. Spielstand

Neue Felder mit Standardwert, ohne neue Schema-Version (`reconcile` ergänzt sie beim Laden). Änderungen nur über
`Data.update(player, fn)` (wartet nie, unteilbar).

| Feld | Inhalt |
|---|---|
| `playtime.day` | UTC-Tag des Zählers (0 = noch nie gespielt) |
| `playtime.seconds` | aktive Sekunden an diesem Tag (höchstens `dayLengthSeconds`) |
| `playtime.claimed` | abgeholte Stufen (Liste der `minutes`) |
| `mailbox` | Abhol-Fach: `{ kind, rarity?, count?, potionId?, passKey?, seconds?, amount? }`, höchstens `mailboxMax` (50) Einträge |

`Migrations.sanitize` klemmt `day`/`seconds` auf gültige Zahlen, räumt `claimed` auf (ganze Zahlen 1 bis 1440) und
entfernt unlesbare oder überzählige Abhol-Fach-Einträge.

## 5. Remotes (System `Playtime`, über `Shared.Net`)

| Remote | Richtung | Inhalt |
|---|---|---|
| `State` | Server → Client | Stand (siehe unten), dazu optional `newlyReady = { label }` (Stufen, die gerade bereit wurden) und `messages = { Text }` (Tageswechsel, Abhol-Fach, Auslieferung beim Beitritt) |
| `GetState` | Func, Client → Server | gibt den Stand zurück, mit gesammelten `messages` aus der Zeit, bevor der Client zuhörte. Gedrosselt (`getStateRatePerSecond`) |
| `Claim(what)` | Func, Client → Server | `what` = Minuten (Zahl), `"mailbox"` oder `"all"`. Antwort `{ ok, code, message?, granted = { Text }, state }`. Gedrosselt (`claimRatePerSecond`, sonst `code = "tooFast"`) |
| `Activity()` | Client → Server | "ich bin aktiv". Client höchstens alle `activityReportSeconds` (20 s), Server nimmt höchstens `activityRatePerSecond` (0,1/s) an |

**Stand** (`State`, `GetState`, `Claim.state`): `{ enabled, loaded, day, seconds, afk, afkSeconds, counting,
rewards = { { minutes, label, kind, status = "claimed" | "ready" | "locked" } }, total, readyCount, claimedCount,
nextMinutes?, nextLabel?, nextIn?, mailboxCount, dayEndsIn, serverTime }`. Vor dem Laden des Profils nur
`{ enabled, loaded = false, serverTime }`. `seconds` enthält die noch nicht geschriebenen Sekunden.

**Codes** von `Claim`: `ok`, `notLoaded`, `disabled`, `invalid`, `notReady`, `alreadyClaimed`, `nothing`,
`mailboxFull`, `inventoryFull`, `failed`, `tooFast`. `ok = true` mit anderem Code heisst: teilweise abgeholt.
Texte: `PlaytimeRewards.texts`.

Der Server schickt `State` bei jeder Änderung (AFK an/aus, Stufe bereit, Tageswechsel) und sonst alle
`stateSyncSeconds` (30 s). Der Countdown läuft dazwischen lokal.

## 6. Doppel-Abholung verhindern

- Prüfen und Vergeben laufen ohne Warten hintereinander (unteilbar): Tag prüfen (`ensureDay`), Sekunden
  schreiben, `claimed` prüfen, vergeben, abhaken.
- Abgehakt wird im Profil (`playtime.claimed`), nicht im Speicher. Ein zweiter Aufruf findet die Stufe abgehakt.
- `Claim` ist gedrosselt. Der Client schickt keine Werte, nur den Wunsch.
- Volles Inventar bei einer Dino-Stufe: Dino ins Abhol-Fach **und** abhaken in einem einzigen `Data.update`.

## 7. Tageswechsel

- Geprüft beim Beitritt, in jedem Takt (live über Mitternacht UTC) und vor jedem Abholen.
- Ablauf (`ensureDay`): gezählte Sekunden dem alten Tag gutschreiben, dann in **einem** `Data.update`: alle
  verdienten, nicht abgeholten Stufen des alten Tages ins Abhol-Fach, `day = heute`, `seconds = 0`,
  `claimed = {}`. Danach wird bald gespeichert.
- Nichts doppelt: das Update prüft selbst, ob der Tag schon gewechselt ist. Nichts verloren: alle Arten gehen
  ins Abhol-Fach (Dinos, Tränke, Boosts, Währung).
- Ein Profil-Tag in der Zukunft (andere Server-Uhr) wird nie zurückgesetzt.
- Meldungen: "Neuer Tag ..." und "Nicht abgeholte Belohnungen von gestern liegen im Abhol-Fach."

## 8. Zeit-Boost (Gamepass auf Zeit)

- Gespeichert als Trank-Eintrag `potions[boostPotionPrefix .. passKey]` (z. B. `potions.Boost_Luck2x`) mit
  `expiresAt`. Ein zweiter Boost verlängert die Zeit.
- Die lokale Funktion `hasPassOrBoost(player, key)` in DrawService ersetzt `ownsPass` überall, wo `Luck2x` oder `FastOpen` das Ziehen,
  das Glück oder `Draw.State` beeinflusst. Der Boost wird direkt aus dem Profil gelesen, nie aus dem
  30-s-Gamepass-Cache.
- **Stapeln (seit Shop-Ausbau 08.12.2026, Designer-Vorgabe multiplikativ):** "2× Glück" gratis ist ein eigener
  Faktor (`Luck.playtimeBoostMultiplier`) und multipliziert sich mit dem Glück-Pass (2× oder 3×). "Schnell ziehen"
  stapelt weiter nicht: mit Gamepass sagt die Meldung "Gamepass schon aktiv".
- **Gamepass "Spielzeit-Belohnungen ×2"** (`PlaytimeDouble`, nur bestätigter Besitz): jede Belohnung doppelt
  (2 Dinos, doppelte Trank-/Boost-Zeit, doppelte Fossilien). Passt nur ein Dino ins Inventar, kommt der zweite ins
  Abhol-Fach. `State.rewardMultiplier` zeigt den Faktor.
- Beginn: PlaytimeService ruft `DrawService.refreshPlayer(player)` (verzögert geladen, in pcall). Ablauf: die
  Glück-Prüfschleife von DrawService (`Draw.luckUpdateIntervalSeconds`, 2 s) merkt die Änderung und schickt
  `Draw.LuckUpdate` und `Draw.State` neu.
- `Draw.State` hat neu `fastOpenBoostExpiresAt` und `luck2xBoostExpiresAt`, die Glück-Aufschlüsselung
  `luckBoostActive` und `luckBoostExpiresAt` (Server-Unixzeit, 0 = keiner).
- Chancen-Anzeige (MonetizationService/Odds): der Boost zählt als `hasLuckGamepass`. Ohne echten Besitz
  (`luckBoostOnly`) steht ein eigener Hinweis da: ein Kauf ändert die Chancen erst nach dem Boost.

## 9. Abhol-Fach

- Nimmt auf: Dinos bei vollem Inventar, alle nicht abgeholten Stufen beim Tageswechsel.
- Gleichartige Einträge werden zusammengelegt (Dino je Seltenheit mit `count`, Trank je ID, Boost je Pass,
  Währung). Darum bleibt das Fach klein (heute höchstens ein Eintrag pro Art und Seltenheit).
- Ausgeliefert beim Beitritt (soweit Platz ist) und bei jedem Abholen. Dinos nur so viele, wie Plätze frei sind;
  der Rest bleibt liegen. Ein Eintrag, der nicht ausgeliefert werden kann, bleibt liegen.
- Die Leiste zeigt "Abhol-Fach: N" und den Knopf "Abholen", solange etwas darin liegt.

## 10. AFK und Zählen

- Gezählt wird jede Sekunde (`tickSeconds`), höchstens `maxTickSeconds` pro Takt (Server-Hänger).
- Aktiv ist, wer in den letzten `afkSeconds` (5 Min.) eine Eingabe gemeldet hat (`Activity`, `Claim`) oder dessen
  HumanoidRootPart sich bewegt hat (Server prüft alle `movementCheckSeconds` = 5 s, ab `movementMinStuds` = 2).
- AFK: der Zähler steht, die Leiste zeigt "Pausiert – beweg dich!".
- Gespeichert wird im Speicher gezählt und per `Data.update` geschrieben: alle `saveIntervalSeconds` (30 s), beim
  Abholen, beim Tageswechsel und beim Verlassen (`ProfileReleasing`, `PlayerRemoving`).

**Leiste:** eigenes ScreenGui `PlaytimeRewards`, DisplayOrder 13 (Menü-Band 10–19), links etwas über der Mitte
(`PlaytimeRewards.ui`). Sie zeigt die nächste Stufe mit Countdown, den Tagesfortschritt ("verdient / alle") und
"Abholen (N)". Ausgeblendet, solange ein Kit-Fenster, die Zieh-UI oder die Kampf-UI offen ist und im Kampf.
Meldungen über `Kit.toast`, Sounds `playtimeReady` und `playtimeClaim`.

## 11. Offene Punkte

- **Werte offen:** Stufen und Mengen in `rewards` (siehe `docs/balancing.md`), Intervalle und Leiste unter
  `rewards` sind Standardwerte.
- **Speichern alle 30 s** löst `ProfileChanged("update")` aus. Andere Dienste schicken darauf ihren ganzen Stand neu
  (Inventar, Park, Lobby-Wegweiser, Begleiter). Abhilfe: `saveIntervalSeconds` erhöhen oder eine schmale
  Data-API ohne "update"-Signal.
- **Abhol-Fach voll** (50 Einträge) beim Tageswechsel: die Stufe verfällt mit `warn`. Bei den heutigen Stufen
  praktisch unmöglich, weil Einträge zusammengelegt werden. Beim Abholen mit vollem Inventar und vollem Fach
  wird nichts abgehakt (`mailboxFull`): die Stufe bleibt abholbar.
- **AFK-Erkennung ist grob:** ein Exploiter kann `Activity` senden oder seine Figur bewegen. Mehr als die Stufen
  des Tages bekommt er so nicht.
- Belohnungs-Dinos zählen nicht als Zug (`stats.totalDraws`).
- Ein Boost im Abhol-Fach, dessen Pass nicht mehr in `allowedBoostPasses` steht, bleibt liegen (Warnung).
- Absturz des Servers: höchstens `saveIntervalSeconds` plus das Autosave-Intervall des Spielstands gehen verloren.

## 12. In Studio zu testen

1. Neuer Spieler: Leiste erscheint links, "Nächste: Seltener Dino in 3:00", Countdown läuft.
2. Nach 3 Min.: Meldung "Belohnung bereit", Sound, Knopf "Abholen (1)". Abholen: Dino im Inventar, Meldung, Knopf weg.
3. Zweimal schnell klicken und Remote doppelt feuern: nur eine Belohnung.
4. Rejoin: Zähler läuft weiter (nicht von 0).
5. 5 Min. ohne Eingabe und ohne Bewegung (`afkSeconds` zum Test auf 30): "Pausiert", Zähler steht. Eingabe: läuft weiter.
6. Inventar voll, Dino-Stufe abholen: "liegt im Abhol-Fach". Platz machen, "Abholen": Dino kommt.
7. Tageswechsel (`dayLengthSeconds` zum Test auf 300): bereite, nicht abgeholte Stufen liegen genau einmal im
   Abhol-Fach; Leiste beginnt neu; Rejoin liefert das Fach aus.
8. Boost "2× Glück" (Stufe 20 Min.): Glück-Anzeige und Chancen-Fenster zeigen 2×, Zieh-UI `hasLuck2x`.
   Nach Ablauf (zum Test `seconds = 60`): zurück innerhalb von 2 s. Mit gekauftem Gamepass: kein 4×.
9. Glückstrank-Stufe: Trank sofort aktiv, Glück-Anzeige aktualisiert.
10. Leiste auf Handy (kompakt) und PC: überdeckt weder HUD, Chat, Daumen-Stick, Auto-Open-Anzeige noch Tutorial.
    Verschwindet bei offenem Fenster, Zieh-UI, Kampf.
11. `enabled = false`: keine Leiste (ausser das Abhol-Fach ist nicht leer), kein Zählen.
