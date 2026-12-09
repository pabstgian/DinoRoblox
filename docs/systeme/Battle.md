# Kampf: Server (BattleService, Agent 16) und Kampf-UI (BattleUIController, Agent 26)

| Teil | Dateien |
|---|---|
| Gemeinsame Regeln (Client + Server) | `src/shared/Battle/Rules.luau` (Zeit, Kreis-Fenster, Bewertungen, Block-Fenster), `src/shared/Battle/Events.luau` (Remote-Namen, Ereignistypen, Kopfkommentar = Feld-Referenz) |
| Server | `src/server/Services/BattleService/` mit `init.luau` (Remotes, Kampfstart, Belohnungen, Warteraum), `Engine.luau` (Simulation), `Combo.luau` (Muster, Netcode, Makro-Schutz), `Fighters.luau`, `Bot.luau`, `Signal.luau` |
| Werte und Texte | `src/shared/Config/Battle.luau` (Server und Regeln), Kombo-Werte je Seltenheit in `src/shared/Config/Rarities.luau` |
| Client | `src/client/Controllers/BattleUIController/` (siehe Abschnitt 7) |
| Gegnersuche 1v1 | `MatchmakingService` (Agent 24), siehe `docs/systeme/Matchmaking.md` |

**Stand:** von Hand gegengelesen, `rojo build` läuft, **nicht in Roblox Studio gelaufen** (kein Luau-Compiler). Stellen, die nur Studio klären kann, tragen im Code den Kommentar `-- STUDIO-TEST:`.

Grundsatz: **Der Server entscheidet alles mit Wert** (Bewertung jedes Kreises, Schaden, Block, Ergebnis, Belohnung). Der Client schickt nur Eingaben mit Zeitstempel und zeigt an, was der Server meldet.

## 1. Aufrufe für andere Dienste (Server)

Mit Punkt aufrufen. Keine Funktion wartet.

| Funktion | Zweck |
|---|---|
| `BattleService.isInBattle(player): boolean` | true vom Anlegen des Kampfes (auch im Countdown) bis zum Ende/Aufgeben/Verlassen. Zusätzlich Spieler-Attribut `InBattle`. |
| `BattleService.startBattle(spec): (battleId?, code?, message?, culprit?)` | `spec = { mode = "Ranked" \| "Friend" \| "Raid" (oder Schlüssel aus Config.Battle.modes), sides = { { Player \| Bot, … }, { … } }, bossId? }`. Bot = `{ bot = true, name?, skill = 0..1?, team = { { dinoId, level, variant?, fossilized? }, … }? }`. Raid: nur eine Seite mit Spielern, den Boss stellt der Dienst. |
| `BattleService.checkTeam(player): (ok, code?, message?)` | Team-Prüfung wie beim Kampfstart, ohne etwas zu ändern. |
| `BattleService.BattleStarted` (Signal) | `(battleId, { battleId, mode, players })` |
| `BattleService.BattleEnded` (Signal) | `(battleId, { battleId, mode, reason, winnerSide, duration, rewards, winners, losers, participants })` |

Kampfstart: Spieler da, nicht im Kampf, Spielstand geladen, kein Handel in Ausführung → Team genau `teamSize` (3) eigene, verschiedene Dinos, keiner in einem Handel → `TradeService.cancelTrade` → nochmals prüfen → Kampf anlegen, `InBattle = true`, Remote `Started`.

## 2. Remotes (System `Battle`, über `Shared.Net`)

Namen stehen in `Events.Remote` und `Events.RemoteFunction`:

```lua
local Net = require(ReplicatedStorage.Shared.Net)
local Events = require(ReplicatedStorage.Shared.Battle).Events
local tap = Net.event(Events.System, Events.Remote.Tap)
local getState = Net.func(Events.System, Events.RemoteFunction.GetState)
```

Jede RemoteFunction antwortet `{ ok = boolean, code = string?, message = string? (Deutsch), … }`. Alle Zeiten sind **Server-Zeit** (`workspace:GetServerTimeNow()`, im Code `Rules.now()`).

### 2.1 RemoteEvents Server → Client

| Name | Parameter | Inhalt |
|---|---|---|
| `Started` | `(info)` | `{ battleId, mode, arena, startAt, you (ref), yourSide, units = { { ref, side, slot, name, userId?, isYou, active, onField, enterAt, defeated, super, dinos } } }`. `dinos[i] = { id, variant, level, rarity, hybrid, fossil, special, maxHp, hp, alive, charge, boss? }` (`boss = { id, displayName, modelDinoId, modelScale }`). Erster Angriff frühestens bei `startAt`. |
| `Events` | `(battleId, list)` | höchstens eine Nachricht pro Takt (0,1 s) und Spieler; `list` = Ereignisse (Abschnitt 3) |
| `Ended` | `(result)` | `{ battleId, mode, reason (KO/Forfeit/Timeout/Aborted), winnerSide (0 = keiner), yourSide, won, forfeited, afk, duration, message?, victoryAnimation?, rewards = { granted, currency, xpPerDino, seasonXp, countsForLuck, winStreak, noReward? }, stats = { perfect, good, missed, blocks, blockFails, specialsTaken, damage } }`. `afk = true`: der Spieler hat nicht getippt, das zählt wie Aufgeben (`forfeited = true`). `rewards.noReward` = Textcode, warum es nichts gab (`opponentLeftNoReward`, `limitOpponent`, `limitBot`, `limitRaid`); der Text steht dann in `message`. |
| `QueueState` | `(state)` | `{ searching, since?, code?, message? }` – 1v1-Suche. Mit Matchmaking schickt Agent 24 denselben Zustand zusätzlich über `Matchmaking.Status`. |
| `Notice` | `(info)` | `{ code, message }` Hinweis ausserhalb einer Antwort |
| `InviteReceived` | `(info)` | `{ fromUserId, fromName, expiresAt }` Herausforderung zum Freundeskampf |
| `InviteClosed` | `(info)` | `{ fromUserId, toUserId, code, message }` abgelehnt, abgelaufen, zurückgezogen, Start fehlgeschlagen |
| `RaidLobby` | `(state)` | `{ joined, players = { { userId, name } }, minPlayers, maxPlayers, startsAt? }` |

### 2.2 RemoteEvents Client → Server (ohne Antwort; Ergebnis kommt in `Events`)

| Name | Parameter | Rate-Limit (pro s, Burst 2×) |
|---|---|---|
| `Tap` | `(battleId, patternId, circleIndex, tapTime)` | 12 |
| `Block` | `(battleId, pressTime)` | 4 |
| `Super` | `(battleId)` | 2 |
| `Forfeit` | `(battleId)` | 2 |
| `StartTrainer` | `(age, step, uids?)` Trainer-/Boss-Kampf eines Zeitalters (Eier statt Packs 09.12.2026, Abschnitt 5.2). Antwort nur als `Notice` (Fehler oder `trainerStarted`), danach `Started` | 2 (`rateLimits.lobby`) |

`StartTrainer` legt der BattleService selbst an (`Net.event("Battle", "StartTrainer")`), es steht nicht in
`Shared.Battle.Events`.

### 2.3 RemoteFunctions

| Name | Parameter | Antwort |
|---|---|---|
| `GetState` | – | `{ ok, inBattle, battle? (wie Started), searching (Matchmaking), inRaidLobby, team = { uid, … }, teamOk, teamCode?, teamMessage?, invitesEnabled }` |
| `SetTeam` | `(uids)` 0 bis 3 eigene uids, Reihenfolge = Kampf-Reihenfolge | `{ ok, team, message, teamOk, teamCode?, teamMessage? }` |
| `JoinQueue` / `LeaveQueue` | – | `{ ok, message?, since? }` – leitet auf MatchmakingService um. Ohne den Dienst: `queueDisabled` / `notQueued` (die Test-Warteschlange ist seit Fehler-Runde C entfernt, `docs/ABGLEICH.md` V4) |
| `InviteFriend` | `(targetUserId)` | `{ ok, message, expiresAt? }`. Fehler u. a. `invitesDisabled` (Ziel nimmt keine Herausforderungen an), `inviteBlocked` (dasselbe Ziel innerhalb von `friendInvite.repeatBlockSeconds` nach Ablehnen/Ablauf/Zurückziehen) |
| `RespondInvite` | `(fromUserId, accept)` | `{ ok, battleId? }` |
| `CancelInvite` | – | `{ ok }` |
| `JoinRaid` / `LeaveRaid` | – | `{ ok, message? }` |
| `SetVictoryAnimation` | `(animationId)` Id aus `Config.Battle.victoryAnimations` | `{ ok, message, victoryAnimation }` |
| `SetInvitesEnabled` | `(enabled: boolean)` | `{ ok, message, invitesEnabled }`. Speichert die Einstellung `profile.settings.battleInvites` (`Config.Battle.friendInvite.settingKey`, fehlt = an). Aus: offene Einladungen an den Spieler werden abgelehnt. Schalter im Einstellungen-Fenster (Abschnitt Kampf). |

Fehler-Codes und Texte: `Config.Battle.messages` (`Config.Battle.getMessage(code, …)`).

## 3. Ereignisse in `Battle.Events`

Jedes Ereignis ist ein Array, `e[1]` = Typ (`Events.Type`). **ref** = Seite × 10 + Platz (11 = Seite 1, erster Spieler; 21 = Seite 2 oder Boss), `Events.sideOf(ref)`, `Events.slotOf(ref)`.

| Typ | Nr. | Felder ab `e[2]` | Bedeutung |
|---|---|---|---|
| `Enter` | 1 | ref, dinoIndex, hp | Dino betritt das Feld |
| `Hit` | 2 | attackerRef, targetRef, amount, hpAfter, kind, flags | `kind` = `HitKind` (Normal 1, Special 2, Super 3, Dot 4, Reflect 5); `flags` = Summe aus `HitFlag` (Crit 1, Blocked 2, Dodged 4, Multi 8, Bonus 16, Shielded 32) |
| `Heal` | 3 | ref, dinoIndex, amount, hpAfter | auch Dinos auf der Bank |
| `Status` | 4 | ref, statusId, seconds, value | `seconds > 0` Dauer, `-1` dauerhaft, `0` entfernt; `Events.Status` (Stun 1 … TeamBuff 12) |
| `KO` | 5 | ref, dinoIndex, nextDinoIndex, enterAt | `nextDinoIndex = 0`: kein Dino mehr |
| `Charge` | 6 | ref, charge (0..1), ratePerSecond | zwischen zwei Meldungen: `charge + rate × Zeit` |
| `Super` | 7 | ref, value (0..100) | Super-Leiste |
| `ComboStart` | 8 | ref, isSuper, impactAt | setzt zur Spezial/Super an (`impactAt` nur bei Super, sonst 0) |
| `ComboCancel` | 9 | ref | angesetzte Spezial/Super verfällt |
| `Special` | 10 | attackerRef, comboPercent, isSuper | Einschlag; danach folgen die `Hit`-Ereignisse |
| `Left` | 11 | ref | Spieler hat verlassen/aufgegeben |
| `Enrage` | 12 | startsAt | Raserei beginnt |
| `Pattern` | 20 | patternId, impactAt, windowScale, lifetime, circles | **nur an den Spieler**; `circles = { x1, y1, hitAt1, … }` flach, x/y in Bildschirm-Anteilen |
| `Rating` | 21 | patternId, circleIndex, ratingIndex | **nur an den Spieler**; 1 Perfekt, 2 Gut, 3 Verpasst |
| `BlockWarning` | 22 | attackerRef, impactAt, isSuper | **nur an den angegriffenen Spieler** |
| `BlockResult` | 23 | success, code | `BlockCode`: Ok 1, TooEarly 2, TooLate 3, Whiff 4, Locked 5 |

## 4. Zeit, Kreise, Block, Super (Server-Modell)

**Kreise** (`Rules`, `Events.unpackCircles`):

- `hitWindow = 0,30 × windowScale` (Gut-Fenster). `windowScale` je Seltenheit (`Config.Rarities`, seltene Dinos = engere Fenster).
- Kreis erscheint bei `appearAt = hitAt − approach`, `approach = max(lifetime − hitWindow, 0,3)`; er verfällt bei `expireAt = hitAt + hitWindow`.
- Bewertung nach `|tapTime − hitAt|`: bis `0,12 × windowScale` **Perfekt** (Schaden 100 %, Super +10), bis `0,30 × windowScale` **Gut** (65 %, +5), sonst **Verpasst** (25 %, +0).
- Kreise werden der Reihe nach getippt. Wer Kreis 3 tippt, bevor Kreis 2 getippt ist, verpasst Kreis 2. Ein Tipp vor `appearAt` zählt als Verpasst und als Auffälligkeit (mehr als 5 pro Kampf: der Spieler gilt als auffällig).
- Nicht getippte Kreise markiert der Server nach `expireAt + netcode.maxBackdateSeconds` als Verpasst.
- Einschlag der Spezial `impactDelaySeconds` (0,8 s) nach dem idealen Zeitpunkt des letzten Kreises. `comboPercent` = Schaden nach Kombo-Faktor.

**Netcode** (`Combo.effectiveTime`): Der Client meldet die Server-Zeit des Drückens (`GetServerTimeNow()` beim Input). Der Server lässt sie gelten, wenn sie nicht nach der Ankunft liegt und höchstens `clamp(Ping + 0,15, 0,15, 0,4)` Sekunden davor. Spätere Zeiten werden auf die Ankunft gesetzt, ältere auf die früheste erlaubte Zeit. Mehr als 0,05 s in der Zukunft oder viel zu alt = auffällig. Makro-Schutz: unmenschlich gleichmässige Serien (Streuung < 6 ms über 10+ Tipps) → 5 Minuten höchstens "Gut".

**Block** (`Config.Battle.block`): Vorwarnung 1,0 s vor dem Einschlag (`BlockWarning`). Fenster `impactAt − 0,35` bis `impactAt + 0,10` (`Rules.blockWindow`). Erfolg = **50 %** weniger Schaden. Pro Vorwarnung zählt nur der erste Versuch; danach 0,6 s Pause. Drücken ohne Vorwarnung (`Whiff`) sperrt 2 s.

**Super**: Leiste 0..100, gehört dem Spieler (bleibt nach K.O.). Voll → der Spieler löst mit `Super` aus, Einschlag nach `windupSeconds` (1,8 s), Schaden × 2,5. Der Gegner bekommt eine Vorwarnung wie bei einer Spezial.

**Sonstiges**: Takt 0,1 s; Countdown 3 s; Wechsel nach K.O. 1,5 s; Raserei ab 150 s (+2 % Schaden pro Sekunde); Zeitlimit 300 s (Sieg nach verbleibendem HP-Anteil); Ladebalken-Abgleich alle 2 s.

## 5. Modi

| Modus | Schlüssel (`Config.Battle.modes`) | Start | Belohnung |
|---|---|---|---|
| 1v1 gegen Spieler | `Ranked1v1` (Alias `Ranked`) | `Matchmaking.Join("Ranked")` (Agent 24); Ersatz `Battle.JoinQueue` | ja |
| Freundeskampf | `Friendly` (Alias `Friend`) | `Battle.InviteFriend` → `RespondInvite` | **keine** (Designer-Entscheid 6) |
| Boss-Raid | `BossRaid` (Alias `Raid`) | `Battle.JoinRaid` (Warteraum 2–4 Spieler, Countdown 10 s ab 2 Spielern, bei 4 sofort) | ja (`bossRaid.rewards`) |
| Trainer-Kampf | `Trainer` (Alias `Trainers`) | `Battle.StartTrainer(age, step, uids?)` (Eier statt Packs 09.12.2026) | ja, wie ein Bot-Sieg, plus Trainer-Belohnung (Abschnitt 5.2) |

Im Raid stehen die Spieler auf Seite 1 (refs 11–14), der Boss auf Seite 2 (ref 21). Die Boss-Spezial trifft alle Spieler; jeder blockt selbst.

### 5.1 Wann ein Kampf belohnt wird (Fehler-Runde 07.12.2026, docs/systeme/Sicherheit.md S2/S4)

Werte in `Config.Battle`, Code in `BattleService.grantRewards` und `finishSession`.

- **Aufgabe/Verlassen** (`forfeitGivesFullReward = false`): Der Sieg zählt (Siege), bringt aber nur dann
  Währung, XP, Pass-XP und einen Glücks-Sieg, wenn der Kampf mindestens `forfeitReward.minSeconds` (20)
  lief UND der Sieger mindestens `forfeitReward.minDamage` (1) Schaden gemacht hat. Sonst: keine
  Belohnung, kein Glücks-Sieg, die Siegesserie bleibt stehen.
- **Kein Tippen** (`afk`): Wer bis Kampfende weniger als `afk.minInputs` (1) angenommene Eingaben hatte
  (Tipp mit Bewertung, Block, ausgelöste Super), gilt als aufgegeben, sofern der Kampf mindestens
  `afk.minBattleSeconds` (20) lief. Folge wie Aufgeben: Niederlage ohne Belohnung, Such-Sperre. Im 1v1
  gewinnt dann der Gegner, falls der getippt hat; für seinen Sieg gilt die Regel "Aufgabe" oben.
- **Tagesgrenzen** (`dailyLimits`, UTC-Tag): belohnte Kämpfe pro Tag gegen denselben echten Spieler
  (`perOpponent` 5), gegen Bots (`botBattles` 80) und Boss-Raids (`raidBattles` 30). Gezählt wird jeder
  belohnte Kampf (Sieg oder Niederlage). Danach zählt das Ergebnis, bringt aber nichts. Zähler im
  Profil: `profile.battle.daily = { day, pairs = { [userId als Text] = n }, bot, raid }`.
- **Bestenliste "Meiste Siege" (Fehler-Runde C):** `grantRewards` ruft nach `Data.recordBattleResult` bei
  jedem Sieg mit Bilanz `countLeaderboardWin(player, eligible)`. Nur belohnte Siege (kein `rewards.noReward`)
  erhöhen `profile.stats.rewardedWins` (Schlüssel aus `Config.Leaderboards.wins.statKey`). Fehlt der Zähler (alter
  Spielstand), wird er zuerst auf `battle.wins - 1` gesetzt. `battle.wins` zählt weiter alle Siege. Siehe
  `docs/systeme/Leaderboards.md`.

### 5.2 Trainer-Kampf (Eier statt Packs 09.12.2026)

Jedes Zeitalter hat 3 Trainer und 1 Boss (`src/shared/Config/Trainers.luau`, Kalibrierung und Ablauf:
`docs/systeme/Trainer.md`). Der Gegner ist ein Bot mit festem Team (3 Dinos, ein Level je Kampf) und festem
`skill`.

Server-Prüfungen bei `StartTrainer(age, step, uids?)` (in dieser Reihenfolge, jede Absage als `Notice`):

| Prüfung | Code |
|---|---|
| Rate-Limit | `rateLimited` |
| `age` kein Zeitalter oder `step` kein Kampf | `trainerUnknown` |
| Spielstand nicht geladen | `notLoaded` |
| schon im Kampf | `alreadyInBattle` |
| Handel offen (auch vorbereitet) | `trainerBusyTrade` |
| Ei-Kauf oder Auto-Öffnen läuft (`DrawService.isDrawing`) | `trainerBusyDraw` |
| Zeitalter gesperrt (Boss davor nicht besiegt) | `trainerAgeLocked` |
| alle 4 Kämpfe schon besiegt | `trainerAllDone` |
| `step ~= Eggs.nextFight(profile.ageProgress, age)` | `trainerNotNext` |
| `uids` angegeben, aber ungültig (wie `SetTeam`) | Codes von `SetTeam` |
| Team ungültig, Start fehlgeschlagen (`startBattle`) | Codes von `startBattle` |

Erfolg: `Notice` mit Code `trainerStarted`, danach `Started` mit Feld `trainer = { age, step, id, kind, name }`.

Ende:
- **Sieg:** die normale Bot-Sieg-Belohnung (Glück, Serie, Siege, XP, Fossilien und Münzen, Tageslimit „bot“).
  Danach `AgeService.recordFightWin(player, age, step)`. Nur wenn das klappt, gibt es die Trainer-Belohnung
  (`reward.coins` über `Data.addCoins(…, "trainer")`, `reward.fossils` über `Data.addCurrency`). Sie gilt auch, wenn
  das Tageslimit für Bot-Kämpfe erreicht ist. Weil der Fortschritt danach weiterzählt, gibt es sie nur einmal pro
  Durchgang (bis zum nächsten Rebirth).
- **Niederlage oder Abbruch:** kein Fortschritt, keine Trainer-Belohnung.
- `Ended` hat dann `trainerId` und `rewards.trainer = { age, step, id, kind, name, recorded, coins, fossils }`;
  `rewards.coins` und `rewards.currency` enthalten die Trainer-Belohnung schon. Meldung: `trainerWon`,
  `trainerBossWon`, `trainerFinalBossWon` (Boss der Eiszeit) oder `trainerLost`.
- **Ort:** wie jeder Kampf bisher. Nur wenn `Config/Map.luau` `arena.useForBattles = true` ist, ruft der Dienst die
  Arena-Haken der Karte (`MapService/Regions/Arena`: `setArenaType`, `setFightActive`) für das Zeitalter des Trainers.

## 6. Siegesanimationen

`Config.Battle.victoryAnimations`: RoarShockwave (Standard), StompDust, BoneFireworks, Meteor, CrownDrop, VictoryDance. Gespeichert pro Spieler mit `SetVictoryAnimation`; `Ended.victoryAnimation` sagt, welche die Siegerseite zeigt.

## 7. Client: BattleUIController (Agent 26)

### 7.1 Vertrag

```lua
BattleUIController.open(mode?)      -- Fenster "Kampf" (Kampf-Lobby). mode = "Ranked"/"Friend"/"Raid" oder Config-Schlüssel
BattleUIController.openTrainer(age?) -- Fenster "Kampf", Reiter Trainer (Zeitalter age, sonst das aktuelle)
BattleUIController.close()          -- schliesst die Kampf-Lobby (die Kampf-Ansicht bleibt bis Kampfende)
BattleUIController.isOpen()         -- true, solange Lobby oder Kampf-Ansicht sichtbar sind
BattleUIController.isInBattleView() -- true, solange die Kampf-Ansicht offen ist
```

Öffnen in der Welt: `LobbyController.onZone("Battle", fn)` (Agent 27), angemeldet in `:Start()`. Vor dem Öffnen eines Fensters: `MenuController.closeAll()` (Agent 28, verzögert mit pcall). Während der Kampf-Ansicht: `MenuController.setHudVisible(false)` (falls vorhanden).

Ein laufender Kampf öffnet die Kampf-Ansicht immer selbst (`Battle.Started`, beim Start des Skripts zusätzlich `GetState().battle`), auch wenn das Fenster zu war.

### 7.2 Dateien

| Datei | Inhalt |
|---|---|
| `init.luau` | Vertrag, Remotes, Zustand, Ereignis-Verteilung, Eingaben (ContextActionService), Einladungs-Popup, Hinweise, Spielerliste aus/an |
| `Lobby.luau` | Fenster "KAMPF" (UIStyle/Kit, Familie progress): Reiter Trainer / Rangkampf / Freunde / Boss-Raid, DEIN TEAM als 3 Karten (Platz antippen, dann Dino aus DEINE DINOS → `SetTeam`), "Beste wählen", Siegesanimation, Trainer-Liste mit Zeitalter-Knöpfen, Fuss-Knopf je Reiter (GEGNER SUCHEN / KÄMPFEN: Name / ZURÜCKZIEHEN / RAID BEITRETEN) |
| `Flow.luau` | Ladebildschirm "SUCHE GEGNER" (hüpfender Dino, Suchzeit, Leiste bis zum Bot-Gegner, Tipps) und VS-Bildschirm (Avatare, Namen, Teams als Karten, Arena-Name, Countdown 3-2-1 bis `startAt`, Trainer-/Boss-Titel, Boss in Lila) |
| `Portrait.luau` | kleines Dino-Bild (ViewportFrame, Seltenheitsfarbe, Level, K.O.-Kreuz) für Reserve und Fähigkeits-Leiste |
| `Arena.luau` | 3D-Arena im `workspace` (lokaler Ordner `BattleArena`), Dino-Modelle über `DinoBuilder`, Avatare hinter den Dinos (Spieler: Charakter-Kopie, Bots/Trainer: Klötzchen-Figur mit Outfit aus dem Namen, Boss mit Krone), Kamera schräg von hinten oben (eigener Dino vorne links, Gegner hinten rechts), Wackeln bei Treffern, Zoom bei Spezial/Super, Effekte (Treffer, Schockwelle, Staub, Feuerwerk, Meteor, Krone) |
| `Hud.luau` | Kit-HUD (Band "battle"): Spieler-Karten oben links/rechts mit Avatar und Unterzeile (Trainer n · Zeitalter, Boss · Zeitalter), RESERVE (2 Bilder, K.O. grau), Raid-Mitspieler mit HP, Zeit · Modus · Arena, Aufgeben, K.O.-Liste; Schilder über den Dinos (Level, Name, HP, Spezial-Ladung, Zustand); Fähigkeits-Leiste unten (aktiver Dino, SPEZIAL, SUPER) mit grossem rundem SUPER-Knopf; BLOCK unten rechts; Schadenszahlen, Banner, eigenes Aufgeben-Fenster |
| `ComboView.luau` | tippbare Kreise mit Annäherungsring im Bereich `Settings.kampf.comboArea` (PC/Handy getrennt), Bewertung vom Server als Blase PERFEKT! / GUT / VERPASST |
| `Results.luau` | Ergebnis-Fenster (Kit): SIEG! / NIEDERLAGE / ABGEBROCHEN, Modus · Grund · Dauer, BELOHNUNGEN als hochzählende Kacheln (Trainer-Bonus zuerst), Serie, Kampfwerte; NOCHMAL (Trainer: WEITER) / LOBBY / X |
| `Anim.luau` | `Shared.Animations` (Agent 34), verzögert mit pcall, sonst Ersatz-Bewegungen |
| `Settings.luau` | alle offenen Anzeige-Werte, Tasten, Farben, Texte |
| `Util.luau` | kleine UI-Helfer (bis `UI/Kit.luau` von Agent 28 übernommen wird) |

### 7.3 Ablauf

1. **Lobby:** `GetState` + `Inventory.GetInventory` (Team-Karten und Raster DEINE DINOS). Team-Platz antippen, dann einen Dino: `SetTeam(uids)` (steckt der Dino schon im Team, tauschen die Plätze); der Server prüft. "Beste wählen" schickt wie bisher die ersten drei Dinos des Inventars an `SetTeam`.
2. **Suche 1v1:** `Matchmaking.Join("Ranked")`; fehlt das Remote oder antwortet es mit einem Ausweich-Code (`Settings.matchmaking.fallbackCodes`), dann `Battle.JoinQueue`. Zustand über `Matchmaking.Status` (sonst `Battle.QueueState`). Während der Suche ist das Fenster versteckt und der Ladebildschirm (`Flow.search`) offen; ABBRECHEN = `Leave`. Die Leiste zählt bis zum Bot-Gegner (`Config.Matchmaking.bot.waitSeconds`). Raid über `JoinRaid`/`RaidLobby`, Freundeskampf über `InviteFriend` (Liste der Spieler im Server) und das Einladungs-Popup (`InviteReceived`). Trainer: `StartTrainer(age, step)` aus der Trainer-Liste oder dem Fuss-Knopf.
3. **Started:** Lobby zu, Arena + Avatare + HUD auf, Figuren-Steuerung aus, Tasten gebunden, Roblox-Spielerliste aus. Liegt `startAt` noch mehr als 0,8 s vorne, zeigt `Flow.vs` den VS-Bildschirm mit Countdown 3-2-1 und "LOS!" (die Schilder über den Dinos sind solange versteckt, das HUD zeigt keinen eigenen Countdown). `Started.trainer` (`{ age, step, id, kind, name }`) liefert Titel und Unterzeilen für Trainer- und Boss-Kämpfe.
4. **Events:** jedes Ereignis aktualisiert den Zustand (`units`), die Arena (Animation, Aufleuchten) und das HUD. `Charge` wird zwischen Meldungen mit `charge + rate × dt` weitergezählt (nur Anzeige).
5. **Ended:** Eingaben aus, Siegesanimation der Siegerseite, nach 3,4 s (Sieg) bzw. 2,4 s (sonst) der Ergebnisbildschirm (Schilder dann aus). "Nochmal" startet dieselbe Suche (nicht beim Freundeskampf); nach einem Trainer-Kampf heisst der Knopf WEITER und zeigt die Trainer-Liste. Beim Schliessen der Kampf-Ansicht kommt die Spielerliste zurück.

### 7.4 Eingaben und Netcode auf dem Client

- **Kreis:** Tippen/Klicken auf den Kreis (`InputBegan`, Maus oder Touch). Gesendet wird `Tap(battleId, patternId, circleIndex, Rules.now())` – die Server-Zeit **im Moment des Drückens**. Ein Tipp früher als `appearAt + 0,03 s` wird nicht gesendet (Schutz vor Auffälligkeiten durch Uhren-Abweichung). Tippt der Spieler einen späteren Kreis, verschwinden die früheren sofort (der Server wertet sie als Verpasst).
- **Tastatur/Gamepad:** Leertaste, F, Gamepad A = nächster offener Kreis; Q, R1/L1 = Block; R, Gamepad Y = Super (`Settings.keys`).
- **Block:** grosser runder Knopf unten rechts (Daumen) oder Taste. Bei `BlockWarning` leuchtet der Knopf, ein Ring läuft auf das Fenster zu (Farbe zeigt "jetzt"), der Rand des Bildschirms blinkt rot, der Angreifer leuchtet rot. Gesendet wird `Block(battleId, Rules.now())`. Ergebnis aus `BlockResult` (Geblockt −50 % / zu früh / zu spät / ohne Angriff / gesperrt).
- **Super:** grosser runder Knopf rechts an der Fähigkeits-Leiste unten Mitte, grau bis die Leiste voll ist, dann gelb mit Leuchtrand und Pulsieren. Gesendet wird `Super(battleId)`.
- **Aufgeben:** Knopf (weisse Fahne) neben der Kampfzeit oben, mit Rückfrage im eigenen Fenster (Kit.confirm läge unter dem Kampf-Band).
- Der Client wertet nichts selbst. Gold/Grün am Kreis zeigt nur, wann das Fenster offen ist; die Bewertung kommt mit `Rating`.

### 7.5 Animationen

`Shared.Animations.play(model, name, opts)` (Agent 34) für Idle, Attack, Special, Super (Ansatz), Hit, KO, Roar, Victory. Die Siegesanimation läuft als `play(model, "Victory", { style = id, onMarker })`; die Marker `Shockwave`, `Stomp`, `Firework`, `Meteor`, `Crown` lösen die Effekte der Arena aus. Fehlt das Modul oder gibt `play` nil zurück, bewegt die Arena das Wurzelteil (einfache Tweens: Ausfallschritt, Sprung, Zurückweichen, Umkippen, Versinken).

### 7.6 P2-UI Kampf (09.12.2026)

- **Stil:** alle Fenster und die HUD mit `UIStyle/Kit` (Band "battle", DisplayOrder 30). Die Welt-Ebene (Schilder, Zahlen, Kombo-Kreise) bleibt in `BattleViewUI` (DisplayOrder 32, IgnoreGuiInset) mit UIScale = `Kit.getScale()`. Masse, Farben und Texte: `Settings.kampf` (lobby, search, vs, hud, bubble, comboArea, results, avatar, texts, tips).
- **Kamera:** `Settings.arena.camera*`: Neigung 20°, seitlich 38° gedreht, Blickpunkt zum Gegner verschoben. Gerahmt wird nur der Streifen zwischen HUD oben und Fähigkeits-Leiste unten (`cameraTopReserve`/`cameraBottomReserve`, Handy unter 520 px Bildhöhe `...Compact`). Wackeln: `shakeHit` bei normalen Treffern, `shakeSpecial`/`shakeSuper`; Zoom: `zoomFovSpecial`/`zoomFovSuper`, `zoomSeconds`, `zoomPull`.
- **Kampf-Ort:** bleibt die alte Arena (`Settings.arena.origin`). `Settings.arenaOrigin(age)` nimmt `Map.getArenaOrigin(age)`, sobald `Map.arena.useForBattles = true` ist (dann ohne eigene Kulisse). Ein Umzug braucht nur diesen Konfig-Wert. Das Zeitalter kommt aus `Started.trainer.age`.
- **Spielerliste im Kampf:** die Roblox-Spielerliste deckte am PC die Gegner-Karte; sie ist während der Kampf-Ansicht aus (`StarterGui:SetCoreGuiEnabled(PlayerList, false)`, danach der alte Zustand). Teilnehmer zeigt die HUD selbst (Karten, Raid-Mitspieler links).
- **Kombo am Handy:** Kreise werden aus `Config.Battle.combo` (areaMin..areaMax) auf `Settings.kampf.comboArea.touch` (0,24–0,76 × 0,40–0,66) abgebildet: unter Zeit und K.O.-Liste, über Fähigkeits-Leiste, frei von Block-Knopf und Reserve. Nur Anzeige; der Server prüft beim Tippen nur die Zeit.
- **Nachbau ohne Studio:** `tools/uiview/neu/screens_kampf.py` (liest `Settings.kampf`, `Settings.texts`, `Settings.arena`, Trainers.luau). Aufruf: `python -I -B tools/uiview/neu/screens_kampf.py [--out Ordner] [--device pc|phone|both] [name ...]`.

## 8. Offene Werte

Server: alle in `src/shared/Config/Battle.luau` (Abschnitte oben). Client: alle in `src/client/Controllers/BattleUIController/Settings.luau`:

| Wert | Standard | Bedeutung |
|---|---|---|
| `displayOrder` | Lobby 30, Kampf 32, Popups 35 (bis 07.12.2026: 20/30/45; Regel: Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39) | Ebenen der ScreenGuis |
| `keys` | Tippen Space/F/ButtonA, Block Q/ButtonR1/ButtonL1, Super R/ButtonY | Tastatur und Gamepad |
| `disableCharacterControls` | true | Figur steht während des Kampfes still |
| `arena.origin` | (0, 900, 9000) | Ort der Kampf-Arena im workspace (weit weg von der Lobby) |
| `arena.scaleMin/Max`, `bossScaleMax` | 0,9 / 2,1 / 3,6 | Grenzen der Modellgrösse |
| `arena.detail` / `detailMobile` | "full" / "low" | Detailstufe für DinoBuilder |
| `arena.cameraFov`, `cameraPitchDeg`, `cameraMargin` | 42 / 14 / 1,3 | Kamera |
| `arena.shakeSpecial/Super` | 0,35 / 0,9 | Kamerawackeln |
| `combo.approachRingScale` | 2,7 | Startgrösse des Annäherungsrings |
| `combo.minTapAfterAppearSeconds` | 0,03 | Tipps davor werden nicht gesendet |
| `combo.hintPatterns` | 3 | so viele Muster lang steht der Hinweis "Tippe die Kreise …" |
| `hud.damageNumberSeconds`, `feedLines` | 0,95 / 4 | Schadenszahlen, Verlauf |
| `result.victorySequenceSeconds` / `defeatSequenceSeconds` | 3,4 / 2,4 | Zeit bis zum Ergebnisbildschirm |
| `matchmaking.*` | Join/Leave/GetStatus/Status, nur 1v1 | Anbindung an Agent 24 mit Ausweichen auf Battle-Remotes |
| `colors`, `texts` | – | Farben und alle deutschen Texte |

## 9. Offene Punkte und Risiken

- **Team-Auswahl:** `MenuController` (Agent 28) hatte beim Bau keine `init.luau`. Die UI versucht `MenuController.open("Team", { tab = "team" })`, danach `openTeam`/`openTeamSelection`; sonst steht ein Hinweis im Fenster.
- **Arena im workspace:** lokal erzeugt (nicht repliziert). Licht/Nebel der Lobby gelten auch dort; Streaming (`StreamingEnabled`) betrifft lokale Teile nicht. Position `arena.origin` muss frei sein.
- **Kamera:** `Scriptable` während des Kampfes; beim Schliessen zurück auf `Custom` mit dem Humanoid als Ziel. Andere Skripte, die die Kamera setzen, können stören.
- **Figuren-Steuerung:** abgeschaltet über `PlayerModule:GetControls():Disable()`; ohne Standard-PlayerModule passiert nichts.
- **Viele Kreise auf kleinen Bildschirmen:** Radius = `circleRadius × kürzere Bildschirmseite` (Server-Layout). Auf sehr kleinen Handys prüfen.
- **Ladeleiste** ist zwischen zwei `Charge`-Meldungen eine Schätzung (Stun/Slow können sie kurz falsch zeigen, bis die nächste Meldung kommt).

## 10. Studio-Test-Checkliste

1. Lobby: Station "Battle" auslösen → Fenster "Kampf" öffnet sich; X schliesst es; Reiter wechseln.
2. Team leer / zu klein → Grund vom Server steht da, Start-Knöpfe gesperrt; "Beste 3 wählen" setzt ein gültiges Team.
3. 1v1 suchen → Suchzeit läuft; "Abbrechen" beendet die Suche; nach Bot-Wartezeit startet ein Kampf.
4. Kampf-Ansicht: beide Dinos stehen sich gegenüber, Kamera zeigt beide, Countdown 3-2-1-Los.
5. HP-Leisten, Ladeleisten und Schadenszahlen passen zu den Treffern; Krit/Ausgewichen/Geblockt-Markierungen.
6. Kreise: erscheinen dort, wo der Server sie hinlegt; Tipp genau im Ring → "Perfekt"; zu spät → "Verpasst". Tastatur Leertaste und Gamepad A tippen den nächsten Kreis.
7. Block: gegnerische Spezial → Warnung (Knopf, Ring, roter Rand); richtig getimt → "Geblockt! −50 %"; zu früh/spät → passende Meldung; Drücken ohne Warnung → "gesperrt".
8. Super: Leiste voll → Knopf pulsiert, R/Y/Tippen löst aus, Banner "SUPER!", Einschlag nach 1,8 s.
9. K.O.: Dino fällt um und versinkt, nächster Dino kommt, Team-Punkte zeigen K.O.-Reihenfolge, Verlauf meldet K.O.
10. Ende: Siegesanimation (alle sechs Varianten in der Lobby wählen und testen), danach Ergebnisbildschirm mit Belohnungen; Freundeskampf zeigt "keine Belohnung" und keinen "Nochmal"-Knopf.
11. Aufgeben mit Rückfrage → Niederlage; Gegner sieht "hat den Kampf verlassen".
12. Freundeskampf mit zwei Testspielern: Herausforderung, Popup beim Ziel mit Restzeit, Annehmen/Ablehnen/Ablaufen.
13. Boss-Raid mit 2–4 Testspielern: Warteraum, Countdown, Boss gross auf der Gegenseite, Boss-Spezial trifft alle.
14. Handy (Touch, Hochformat und Querformat): alle Knöpfe erreichbar, Kreise gross genug, keine Überlappung mit der Roblox-Leiste.
15. Skripte neu laden während eines Kampfes (Spieler-Reset) → Kampf-Ansicht kommt über `GetState` zurück.
16. Trainer-Kampf (Eier statt Packs): Trias Trainer 1 starten → Kampf gegen „Wanderin Mila“; Sieg → Attribut
    `AgeProgress` zeigt `Trias:1`, Ei Trias 2 offen, Münzen +800. Trainer 3 vor Trainer 2 → `trainerNotNext`.
    Während Auto-Öffnen → `trainerBusyDraw`. Niederlage → kein Fortschritt. Tageslimit Bot voll → Trainer-Belohnung
    kommt trotzdem.
