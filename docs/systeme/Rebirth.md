# Rebirth und Welten-Aufstieg

Designer-Entscheid 07.12.2026. Server: `src/server/Services/RebirthService/init.luau`. Konfiguration:
`src/shared/Config/Rebirth.luau`, `src/shared/Config/Worlds.luau`, `src/shared/Config/Luck.luau`.
Zahlen und Simulation: `docs/balancing.md` Abschnitt 16. Nichts davon ist in Studio getestet.

## 1. Regeln

**Welten.** Die Portale öffnen sich nacheinander: Trias, Jura, Kreide, Eiszeit (`Worlds.order`). Ein neuer Spieler
startet in Trias (`Worlds.startWorld`). Ein Portal öffnet sich, sobald das **Welten-Glück** seine Schwelle erreicht
(`Worlds.thresholds`: Jura 150, Kreide 550, Eiszeit 1'100). Welten-Glück = dauerhaftes Glück =
`1 + Glück aus Siegen + Begleiter-Glück`, beides mit Rebirth-Faktor (`Luck.compute(...).permanent`). Serie,
Gamepass „2× Glück", Glückstrank, Zeit-Boosts und Events zählen nicht (`Worlds.countTemporaryBoosts = false`).
Eine offene Welt bleibt offen bis zum nächsten Rebirth. Gesperrte Portale sind in der Lobby sichtbar gesperrt
und zeigen „Ab X Glück".

**Rebirth.** Ein Rebirth gilt für das ganze Konto. Möglich, wenn alle drei Bedingungen erfüllt sind:

1. Die letzte Welt (`Rebirth.requiredWorld` = Eiszeit) ist offen.
2. Das erspielte Glück hat den Deckel der aktuellen Stufe erreicht (`Luck.isCapReached(luckWins, r)`,
   Deckel `Luck.capFor(r)`, nötige Siege `Luck.winsForCap(r)`).
3. Der Preis in Fossilien ist bezahlbar (`Rebirth.getPrice(r)`: 5'000 / 5'500 / 6'000 ...).

| Wird zurückgesetzt | Bleibt |
|---|---|
| ALLE Dinos: Inventar, Team, Begleiter, Park. Kein Tresor, keine Ausnahme für gekaufte, Secret- oder geschützte Dinos | Lexikon (`profile.lexicon`, `extra.Lab.created`) |
| damit alle Level der Dinos | Fossilien minus Preis |
| Glücks-Siege (`battle.luckWins`) | Trophäen, Fossil-Trophäen |
| Welten (nur noch Trias) | Gamepässe, Tränke, Saison-Pass |
| Siegesserie (`battle.winStreak`) | Statistiken (`stats`, `battle.wins/losses/bestWinStreak`), Bestenlisten-Werte |
| Inventar-Favoriten (`extra.Inventory.favorites`, zeigen nur auf gelöschte Dinos) | Inventar- und Begleiterplätze, Einstellungen, Tutorial |
| | **Briefkasten** (`profile.mailbox`): wird NICHT angefasst. Dinos darin werden erst nach dem Rebirth abgeholt (Art aus den dann offenen Welten). |

**Belohnung: nur Glück.** Kein Stärke-Bonus, keine Sterne, kein Level-Maximum pro Stufe.

- Rebirth-Faktor `F = 1 + 0,5 × r` (`Rebirth.getLuckFactor`, `Luck.getRebirthMultiplier`). F wirkt dauerhaft auf
  das Glück aus Siegen (jeder Sieg zählt 50 × F) und auf das Begleiter-Glück. Basis und Zeit-Boni ohne Faktor.
  **Seit dem Shop-Ausbau 08.12.2026** (Designer: Glück stapelt multiplikativ): F ist ein Faktor im Produkt von
  `Luck.compute` (auf das ganze Grundglück, Begleiter ohne eigenen F) und bleibt das Tempo der Siege bis zum Deckel.
  Shop: Rebirth −50 % (Gamepass) und "Rebirth ohne Fossilien" (Produkt) senken nur den Preis; die Bedingungen bleiben.
- Höherer Deckel `Luck.capFor(r) = 1'500 × (1 + 0,25 × r)`.
- Trophäe pro Stufe (`Rebirth.trophyCounts`, ID `Rebirth_<n>`, über `Data.rebirth` im selben Schritt) und
  Bestenliste „Meiste Rebirths" (`Config/Leaderboards.luau`, `DinoLB_Rebirths_v1`).

Weil F (0,5 pro Rebirth) schneller wächst als der Deckel (0,25), braucht jeder Durchgang weniger Siege:
30 / 25 / 23 / 21 / 20 ... Begründung und Alternative: `docs/balancing.md` 16.1.

## 2. Ablauf auf dem Server

**Welten freischalten** (`checkWorlds` im RebirthService):

- beim Laden des Profils (`Data.ProfileLoaded`, Grund `"migration"`: bestehende Spielstände bekommen sofort alle
  Welten, deren Schwelle ihr Welten-Glück erreicht; ein Hinweis mit der Liste),
- bei `Data.ProfileChanged` ("battle", "companions", "dinos", "rebirth", "currency", "worlds", "trade", "update";
  entprellt 0,2 s),
- alle `Worlds.checkIntervalSeconds` (10 s) als Sicherheitsnetz.

Freigeschaltet wird mit `Data.unlockWorlds(player, ids)` (unteilbar). Danach Event `WorldUnlocked` und Attribute.

**Rebirth** (`RebirthService.rebirth`, vom Client über Prepare/Confirm):

1. `Prepare` prüft alle Bedingungen (`canRebirth`) und gibt ein Einmal-Token (`HttpService:GenerateGUID`, gilt
   `Rebirth.confirm.tokenSeconds` = 30 s).
2. Der Client zeigt die grosse Bestätigung (Halten 2 s, `Rebirth.confirm.holdSeconds`; bei 0 zweiter Klick) und
   schickt `Confirm(token)`.
3. Der Server verbraucht das Token sofort (zweiter Klick = `tokenInvalid`), prüft Sperre pro Spieler (`busy`) und
   Mindestabstand (`cooldownSeconds` 5 s).
4. **Ohne Warten** (unteilbar): alle Prüfungen nochmal (Kampf, Handel, Ziehung, Bedingungen), dann
   `Data.rebirth(player, spec)`. `spec` enthält `expectedCount` (Schutz gegen veraltete Bestätigung), Preis,
   `minLuckWins`, `requiredWorld`, `startWorld`, Trophäe und Statistik-Schlüssel.
5. `ProfileOps.rebirth` prüft zuerst ALLES (Zahl, Handel offen oder Dino mit `tradeId`, Siege, Welt, Fossilien) und
   ändert erst danach, nur mit Zuweisungen, die nicht scheitern können. Bei Fehler ist nichts geändert.
6. Danach: `Data.saveNow` im eigenen Thread, Matchmaking-Suche beenden, Event `Done`, Glück und Zieh-Zustand neu
   (`DrawService.refreshPlayer`), Zustand neu (`State`).

Abgelehnt wird während eines Kampfs (`BattleService.isInBattle`), eines Handels (`TradeService.isTrading`,
`Data.isTradeBusy`, auch vorbereitete Handel) und einer Ziehung (`DrawService.isDrawing`: Auto Open läuft oder
letzter Zug/Pack vor weniger als 2 s).

**Datenverlust-Schutz.** Ein Profil ist ein DataStore-Schlüssel, gespeichert mit einem UpdateAsync. Der Rebirth ist
ein einziger, nicht wartender Schritt im Profil im Speicher. Jedes Speichern schreibt also entweder den ganzen Stand
vor oder den ganzen Stand nach dem Rebirth, nie einen halben. Schlägt `saveNow` fehl, versuchen Autosave und das
Speichern beim Verlassen weiter (wie bei jeder anderen Änderung).

**Abbau der Anzeigen.** `Data.rebirth` meldet `ProfileChanged` für dinos, team, companions, park, battle, currency,
rebirth, worlds, stats, trophies. Darauf reagieren: CompanionService (Begleiter-Modelle, Attribut `Companions`),
ParkService (Park-Modelle), InventoryService (Inventar, Team), DrawService (Glück), LeaderboardService (Werte),
RebirthService (Zustand). Der LexiconService rechnet NICHT aus dem Inventar (liest nur `profile.lexicon`), das Lexikon
bleibt also vollständig.

## 3. Andere Systeme

| System | Verhalten seit 07.12.2026 |
|---|---|
| DrawService | Ziehen, Auto Open und Packs nur an offenen Portalen (Code `portalLocked`, Text `Draw.messages.portalLocked`). Prüfung vor dem Warten und im unteilbaren Teil. Pack ohne Portalwahl und `grantPack`: Zufallsportal nur aus offenen Welten. Glück-Aufschlüsselung mit `rebirths`, `rebirth` (F), `rebirthText`, `companionsRaw`, `permanent`, `capReached`; `earnedCap` = Deckel der Stufe. Neu `DrawService.isPortalUnlocked`, `DrawService.isDrawing`. |
| PlaytimeService | Belohnungs-Dinos (auch aus dem Briefkasten) nur Arten aus den offenen Welten des Spielers (`pickSpecies(player, rarity)`). |
| MonetizationService | Ersatzrechnung des Glücks mit `rebirths`. |
| LeaderboardService | Liste „Rebirths" (`Scores.rebirthsValue`). Nach einem Rebirth fällt „Seltenste Sammlung" (nur Karten im Besitz). |
| LobbyService / BoardHall | Halle wächst mit der Zahl der Tafeln (4 Tafeln = 58 Studs). STUDIO-TEST. |
| Tutorial | Nutzt Trias (`Config/Tutorial.luau`), immer offen. Keine Änderung. |
| Matchmaking / Bot-Teams | Keine Welten-Sperre: Bots bauen ihr Team aus allen Dinos (Stärke-Abgleich über den Kampfwert). |
| Handel | Keine Welten-Sperre: Dinos aus gesperrten Welten können ertauscht werden (Designer-Punkt, balancing.md 16.5). Rebirth ist während eines Handels gesperrt. |
| Limited-Dinos | Liste leer. Ein limitierter Dino in einem gesperrten Portal ist mitgesperrt. Portale ausserhalb von `Worlds.order` gelten als offen. |

## 4. Spielstand

Neue Felder in `src/shared/Types/Profile.luau` (Standardwert, `Util.reconcile` ergänzt sie, keine neue Version):

```lua
rebirth = { count = 0, lastAt = 0, spent = 0 },
worlds = { unlocked = { "Trias" } },
```

`Migrations.sanitize` klemmt `rebirth.*` (`DataConfig.MaxRebirths` = 999) und bereinigt `worlds.unlocked`
(nur bekannte IDs, keine Doppelten, Startwelt immer dabei, `Worlds.normalize`). Neue Daten-API:
`Data.rebirth(player, spec)` und `Data.unlockWorlds(player, ids)` (`docs/speichern.md`). Zusätzlich
`stats.rebirths` (Statistik) und `trophies.Rebirth_<n>`.

## 5. Netzwerk

System `"Rebirth"` (`Shared.Net`):

| Remote | Richtung | Inhalt |
|---|---|---|
| `State` | Server → Client | RebirthState (unten), wenn sich etwas ändert |
| `GetState` | Func | RebirthState |
| `Prepare` | Func | `{ ok, token?, expiresIn?, holdSeconds?, code?, message? }` |
| `Confirm` | Func(token) | `{ ok, code?, message?, count? }` |
| `Done` | Server → Client | `{ count, factor, factorText, cap, capText, trophyId?, trophyName?, title, body }` |
| `WorldUnlocked` | Server → Client | `{ portalId, name, threshold, thresholdText, reason = "luck" \| "migration", title, body, unlocked }` |

RebirthState: `loaded, enabled, count, maxCount, factor, factorText, nextFactor, nextFactorText, cap, capText,
nextCap, nextCapText, earned, earnedText, luckWins, winsForCap, worldLuck, worldLuckText, price, priceText, currency,
currencyText, currencyName, conditions[{ id = "world"|"cap"|"price", label, met, progress, text }], canRebirth,
blockedCode?, blockedText?, worlds[{ id, name, order, threshold, thresholdText, unlocked, lockedText }], nextWorld?,
nextWorldText, dinoCount, mailboxDinos, loses, keeps, gains, holdSeconds`.

Fehlercodes (Texte `Rebirth.messages`): disabled, notLoaded, worldLocked, capNotReached, insufficientFunds, inBattle,
inTrade, drawing, busy, tokenInvalid, tokenExpired, tooFast, maxReached, failed. Dazu aus `Data.rebirth`: stale.

Spieler-Attribute (für HUD und Lobby ohne Remote): `Rebirths`, `RebirthFactor`, `WorldsUnlocked` ("Trias,Jura",
`Worlds.decode`), `WorldLuck`.

Rate-Limits: GetState 4/s, Prepare 2/s, Confirm 1/s.

## 6. Client

Rebirth-Fenster (`MenuController/Windows/Rebirth.luau`), HUD-Marke, Effekte (`MenuController/RebirthFx.luau`,
DisplayOrder 18 bzw. 17), gesperrte Portale in der Lobby (`LobbyController/PortalLocks.luau`) und im Portal-Fenster,
Sound-Plätze `rebirthOpen`, `rebirthCharge`, `rebirthDone`, `worldUnlock`, `portalLocked` (`Config/Sounds.luau`).
Details: `docs/systeme/Menus.md` 5a, `docs/systeme/Lobby.md` 3a, `docs/systeme/DrawUI.md` 4a, `docs/systeme/Sound.md`.

## 7. In Studio testen

1. Neuer Spieler: nur Trias offen, Jura/Kreide/Eiszeit in der Lobby gesperrt mit „Ab X Glück". Ziehen an Jura wird
   abgelehnt (`portalLocked`), auch über einen manipulierten Client.
2. Siege bis 150 Welten-Glück: Jura geht auf (Toast, Effekt), Attribut `WorldsUnlocked`.
3. Bestehender Spielstand mit Siegen: beim ersten Laden gehen die erreichten Welten auf, ein Hinweis.
4. Rebirth-Fenster: Bedingungen, Preis, rote Verlust-Liste, Halten. Doppelklick und zweites Confirm mit demselben
   Token: nur ein Rebirth.
5. Rebirth während Kampf, Handel, Auto Open: abgelehnt mit Text.
6. Nach dem Rebirth: Inventar, Team, Begleiter-Modelle und Park leer; Lexikon voll; Fossilien minus Preis; nur Trias;
   Glück-Anzeige mit „Rebirth-Faktor ×1,5"; Trophäe; Bestenliste „Rebirths".
7. Sofort nach dem Rebirth Spiel verlassen und neu beitreten: Rebirth ist gespeichert.
8. Dinos im Briefkasten vor dem Rebirth: bleiben, lassen sich danach abholen (Arten nur aus Trias).
9. Bestenlisten-Halle mit 4 Tafeln: überdeckt keine Nachbarzone.
