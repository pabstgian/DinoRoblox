# Rebirth und Welten-Aufstieg

Designer-Entscheid 07.12.2026, umgebaut auf **mega fast-paced** (08.12.2026). Server:
`src/server/Services/RebirthService/init.luau`. Konfiguration: `src/shared/Config/Rebirth.luau`,
`src/shared/Config/Worlds.luau`, `src/shared/Config/Luck.luau`. Zahlen und Simulation: `docs/balancing.md`
Abschnitt 17 (vorher 16), Welle E: Abschnitt 22. Nichts davon ist in Studio getestet.

## 000. Neue Regeln (22.12.2026, Wunsch des Nutzers) – gilt vor allem anderen unten

- **Weg:** Level aller Dinos und Drachen (auf 1), Münzen und Dragon Scales (Startwert), Fossilien und Dragon Crystals (0),
  Rebirth-Punkte (0).
- **Bleibt:** alle Dinos und Drachen, Team, Pets, Park samt Ausbau, Trainer, Bosse, Zeitalter und Eier beider Welten,
  Lexikon, Traits, Tränke, Käufe. Kein Teleport, man macht beim gleichen Trainer weiter.
- **Bonus:** Glück +0,5 je Rebirth, Münzen +0,25 je Rebirth, Fossilien +0,15 je Rebirth, 1 von 3 Traits.
- **Punkte:** 2'500 / 5'000 / 8'000 / 12'000 / 17'000 / 23'000 / 30'000 / 38'000 / 47'000 / 57'000, danach +10'000
  (`Luck.capTable`).
- **Trainer und Bosse:** Kampfwert ×1,03 je Rebirth (`Trainers.rebirthScale`), steht absichtlich nirgends im Fenster.
- Ausstellungsstücke im Park (`dino.saved`) gibt es nicht mehr; alte werden beim Laden wieder normale Dinos.

## 00. Eier statt Packs (09.12.2026): Zeitalter statt Welten-Glück

Gilt vor allen anderen Abschnitten. Wo unten von Welten, Etappen oder Glücks-Schwellen die Rede ist, ist das
**veraltet**.

- **Zeitalter öffnen sich über Trainer und Bosse**, nicht mehr über Glück. Jedes Zeitalter hat 3 Trainer und
  1 Boss; der Boss öffnet das nächste Zeitalter. Fortschritt: `profile.ageProgress = { [Zeitalter] = 0..4 }`
  (AgeService, `docs/systeme/Trainer.md`). Logik: `src/shared/Config/Eggs.luau` (`isAgeOpen`, `nextFight`).
- **Rebirth-Bedingungen:** Glück-Deckel erreicht (Siege und Züge) und Fossilien-Preis bezahlbar. **Kein Zeitalter
  nötig** (`Rebirth.requiredWorld = ""`): ein Rebirth geht in jedem Zeitalter. Wird `requiredWorld` wieder gesetzt
  (z. B. `"Eiszeit"`), gilt „dieses Zeitalter ist offen" (`Eggs.isAgeOpen`); die Bedingung erscheint dann auch in
  `State.conditions` (`id = "world"`), sonst fehlt sie dort.
- **Beim Rebirth zurückgesetzt:** zusätzlich `profile.ageProgress = {}` (alle Trainer und Bosse wieder offen, nur
  das erste Trias-Ei offen), im selben unteilbaren Schritt wie der Rest (`ProfileOps.rebirth`). Danach ruft der
  RebirthService `AgeService.resetRun(player)`: Attribute `UnlockedEggs`, `AgeProgress`, `NextAgeOpen` neu und
  Teleport nach Trias (`MapService.teleportToAge`, nur wenn die Karte läuft).
- **Trainer-Belohnungen** gibt es pro Durchgang einmal, nach jedem Rebirth wieder.
- **Münzen** fallen weiter auf 0 (Welle E). Neue Spielstände starten mit `Eggs.startCoins` = 300 Münzen.
- **Vorschau** (`State.preview`, Zeile `zone`): höchstes offenes Zeitalter → „Trias".
- **Veraltete Teile, nur noch Hülle:** `Worlds.luau` (Wrapper auf Eggs, keine Schwellen), `profile.worlds`
  (wird nicht mehr nachgeführt), `checkWorlds` (setzt nur die Attribute), Remote `Rebirth.WorldUnlocked` (bleibt
  angelegt, wird nicht mehr gesendet). Attribut `WorldsUnlocked` = offene Zeitalter (`"Trias,Jura"`),
  `WorldLuck` = dauerhaftes Glück (nur Anzeige).
- Texte: `Rebirth.texts.conditionWorld = "Zeitalter offen"`, `worldLocked`, `skipDone`, Zeile in `loses`
  („Besiegte Trainer und Bosse …").

## 0. Welle E (08.12.2026): neue Rebirth-Regeln

Designer-Entscheid (NEUBAU_ENTSCHEIDE.md), ersetzt „alle Dinos weg". Wo die Abschnitte unten etwas anderes sagen,
gilt dieser Abschnitt.

| Wird zurückgesetzt | Bleibt |
|---|---|
| **Münzen** (auf 0) | **Fossilien** (minus Preis) |
| **Level aller Dinos und Hybride** (auf 1, XP 0; `RebirthResult.levelReset`) | **alle Dinos und Hybride**: Inventar, Team, Pets, Park, Favoriten, Sperren, Varianten, Versteinerung |
| Glücks-Siege und Glücks-Züge; das erspielte Glück beginnt mit dem **Start-Glück** | **Traits** (für immer) |
| Zonen (zurück auf Trias I) | Lexikon, Trophäen, Gamepässe, Käufe, Tränke, Saison-Pass, Statistiken, Plätze, Briefkasten |
| Siegesserie | |

- **Start-Glück** (`Rebirth.luckBonus`, `Luck.startLuckFor(r)`): `startShare × Luck.capFor(r)`, gerundet auf 10.
  Standard 10 % des neuen Deckels: nach Rebirth 1 = 180, 2 = 220, 3 = 260, 4 = 310, 5 = 370, ab 9 = 750. Es zählt
  wie Glück aus Siegen und Zügen (Deckel, Welten-Glück), Trias II ist dadurch sofort wieder offen. Begründung und
  Simulation: `docs/balancing.md` 22.
- **Keine Gratis-Dino-Rückgabe mehr** (Abschnitt 1a ist veraltet): die Dinos sind ja noch da.
  `RebirthResult.giftsReturned/giftsLost` sind immer 0, `rebirth.gifts` wird nur noch geleert.
- **Vorher → Nachher** als Daten im Zustand (`State.preview`, Abschnitt 5a).
- **Überspringen** (Robux): Produkt `RebirthFill` (99 R$, Platzhalter-ID 0, Remote `Skip`): füllt das erspielte
  Glück sofort bis zum Deckel (öffnet damit auch alle Zonen). Der Fossilien-Preis bleibt („Rebirth ohne Fossilien"
  ist weiter das Produkt `RebirthSkip`). Kommt der Kauf an, wenn das Glück schon am Deckel ist, wird er als Guthaben
  `extra.Shop.luckFills` gespeichert (höchstens `Monetization.rebirthFill.maxStock` = 3) und beim nächsten Druck
  gratis benutzt.
- **Trait-Angebot neu würfeln** (Robux, 40 R$, Produkt `TraitReroll`, Remote `RerollTraits`): `docs/systeme/Traits.md`.
- **Unteilbar und gesperrt** während Kampf, Handel (auch vorbereitet), Ziehung, Pack-Kauf (`DrawService.isDrawing`,
  seit Welle E ab dem Druck auf „Pack kaufen") und offenem Robux-Kauf-Fenster (`MonetizationService.isPurchasing`,
  höchstens `Monetization.purchaseBusySeconds` = 20 s, Code `buying`).
- Pets bleiben ausgerüstet, liefern aber auf Level 1 weniger Münzen und Glück (Vorschau-Zeilen `petCoins`,
  `petLuck`).

## 1. Regeln

**Welten und Etappen.** 4 Welten (Lobby-Portale Trias, Jura, Kreide, Eiszeit, `Worlds.order`) mit je 3 Etappen
I/II/III = 12 Etappen (`Worlds.stages`, IDs `Trias_1` … `Eiszeit_3`, Anzeige „Jura II"). Ein neuer Spieler und
jeder Rebirth starten in Trias I (`Worlds.startStage`). Die Etappen öffnen sich nacheinander, sobald das
**Welten-Glück** die Schwelle erreicht:

    Schwelle(Etappe, r) = share × Luck.capFor(r) × Rebirth-Faktor(r), auf 2 gültige Stellen gerundet

Ohne Rebirth (r = 0): Trias II 90, Trias III 180, Jura I 300, Jura II 420, Jura III 540, Kreide I 680,
Kreide II 830, Kreide III 980, Eiszeit I 1'100, Eiszeit II 1'300, Eiszeit III 1'400. Nach 1 Rebirth Eiszeit III
2'100, nach 3 Rebirths 4'800, nach 10 Rebirths 66'000 (man arbeitet sich in jedem Durchgang wieder durch).

Welten-Glück = dauerhaftes Glück = `(1 + erspieltes Glück + Begleiter-Glück) × F` (`Luck.compute(...).permanent`).
Erspieltes Glück = `Glücks-Siege × 250 + Glücks-Züge × 10`, gedeckelt mit `Luck.capFor(r)`. Serie, Gamepässe,
Glückstrank, Zeit-Boosts und Events zählen nicht (`Worlds.countTemporaryBoosts = false`). Eine offene Etappe bleibt
offen bis zum nächsten Rebirth. Eine Welt (Lobby-Portal) ist offen, wenn ihre Etappe I offen ist; gesperrte Portale
und Etappen zeigen „Ab X Glück" (mit der Rebirth-Zahl des Spielers).

Jede Etappe hat einen eigenen Zieh-Pool. Die Arten einer Welt sind je Seltenheit nach Kampfwert verteilt
(schwächste in I, stärkste in III); fehlt einer Etappe eine Seltenheit, leiht sie die Art(en) der nächstliegenden
Etappe derselben Welt. So bietet jede Etappe alle 7 Seltenheiten. Arten aus Etappe II sind ×1,1, aus III ×1,25 so
stark (Kampfwert). Regel, Prüfung und Begründung: `docs/balancing.md` 17.3.

**Rebirth.** Ein Rebirth gilt für das ganze Konto. Möglich, wenn alle drei Bedingungen erfüllt sind:

1. Die letzte Etappe (`Rebirth.requiredWorld` = `Eiszeit_3`) ist offen.
2. Das erspielte Glück (Siege UND Züge) hat den Deckel der Stufe erreicht (`Luck.isCapReached(luckWins, r, draws)`,
   Deckel `Luck.capFor(r)`).
3. Der Preis in Fossilien ist bezahlbar (`Rebirth.getPrice(r)`: 150 / 230 / 310 / 420 / 530 / 660 …; Welle C 08.12.2026 `linear` 0,4, vorher 150 / 210 / 280 …).

Vor Welle E (veraltet, siehe Abschnitt 0):

| Wird zurückgesetzt | Bleibt |
|---|---|
| ALLE Dinos: Inventar, Team, Begleiter, Park. Kein Tresor, keine Ausnahme für gekaufte, Secret- oder geschützte Dinos | Lexikon (`profile.lexicon`, `extra.Lab.created`) |
| damit alle Level der Dinos | Fossilien minus Preis |
| Glücks-Siege (`battle.luckWins`) und Glücks-Züge (`rebirth.draws`) | Trophäen, Fossil-Trophäen |
| Etappen (nur noch Trias I) | Gamepässe, Tränke, Saison-Pass |
| Siegesserie (`battle.winStreak`) | Statistiken (`stats`, `battle.wins/losses/bestWinStreak`), Bestenlisten-Werte |
| Inventar-Favoriten (`extra.Inventory.favorites`, zeigen nur auf gelöschte Dinos) | Inventar- und Begleiterplätze, Einstellungen, Tutorial |
| | **Briefkasten** (`profile.mailbox`): bleibt. Dinos darin werden nach dem Rebirth abgeholt (Art aus den dann offenen Etappen). |
| | **Gratis-Dinos aus der Spielzeit** (dieser Durchgang, noch im Besitz): kommen zurück in den Briefkasten (Abschnitt 1a). |
| | **Traits** (`rebirth.traits`, Welle D): bleiben für immer, jeder Rebirth bringt 1 aus 3 dazu (`docs/systeme/Traits.md`). |

**Belohnung: Glück und ein Trait.** Kein Stärke-Bonus aus dem Rebirth selbst, keine Sterne, kein Level-Maximum pro
Stufe. Neu (Welle D, Designer-Entscheid 08.12.2026): Jeder Rebirth bietet **1 Trait aus 3** zur Wahl, der für immer
bleibt und additiv stapelt (kleine Kampf-, Zieh- und Wirtschafts-Boni). Solange die Wahl offen ist, ist der nächste
Rebirth gesperrt (Code `traitPending`). Alles dazu: `docs/systeme/Traits.md`.

- Rebirth-Faktor `F = 1,25 ^ r` (`Rebirth.luckFactorPerRebirth` = 0,25, `Rebirth.getLuckFactor`,
  `Luck.getRebirthMultiplier`): prozentual gestapelt, ×1,25 / ×1,56 / ×1,95 / ×2,44 / ×3,05 … ×9,31 nach 10.
  **F wirkt genau einmal**, als Faktor im Produkt von `Luck.compute` (auf das ganze Grundglück). Vorher wirkte F
  zusätzlich als Tempo der Siege (250 × F pro Sieg), also vor dem Deckel doppelt; das ist weg.
  Shop: Rebirth −50 % (Gamepass) und „Rebirth ohne Fossilien" (Produkt) senken nur den Preis; die Bedingungen bleiben.
- Höherer Deckel, ebenfalls prozentual: `Luck.capFor(r) = 1'500 × min(1,2 ^ r, 5)` (`capPerRebirth` 0,2,
  `capMaxFactor` 5): 1'500 / 1'800 / 2'160 / 2'592 … ab Rebirth 9 fest 7'500.
- Trophäe pro Stufe (`Rebirth.trophyCounts`, ID `Rebirth_<n>`, über `Data.rebirth` im selben Schritt) und
  Bestenliste „Meiste Rebirths" (`Config/Leaderboards.luau`, `DinoLB_Rebirths_v1`).

Weil das Glück pro Spielminute (Züge und Siege, ohne F) gleich bleibt, der Deckel aber um 20 % pro Rebirth wächst,
wird jeder Durchgang etwas länger: 15 / 16 / 19 / 22 / 27 / 32 / 38 / 45 / 54 / 63 Min. (Kurz), danach bleibt er
bei ca. 63 Min. Begründung: `docs/balancing.md` 17.

## 1a. Gratis-Dinos und Briefkasten beim Rebirth (VERALTET seit Welle E)

Seit Welle E bleiben alle Dinos; PlaytimeService merkt keine Gratis-Dinos mehr, `ProfileOps.rebirth` legt nichts
in den Briefkasten und der RebirthService holt ihn nach dem Rebirth nicht mehr ab. Der Rest dieses Abschnitts
beschreibt den alten Stand.

- PlaytimeService merkt sich jeden ausgelieferten Gratis-Dino aus der Spielzeit (direkt oder aus dem Briefkasten)
  in `profile.rebirth.gifts` (UIDs, höchstens `DataConfig.MaxRebirthGifts` = 100).
- Beim Rebirth zählt `ProfileOps.rebirth` die davon noch vorhandenen Dinos je Seltenheit und legt sie als Einträge
  `{ kind = "Dino", rarity, count, returned = true }` in den Briefkasten (im selben unteilbaren Schritt).
  Verkaufte, fusionierte oder vertauschte Gratis-Dinos kommen nicht zurück (kein Doppelt-Gewinn).
- Direkt nach dem Rebirth holt RebirthService den Briefkasten ab (`PlaytimeService.claim(player, "mailbox")`):
  der Dino kommt neu (Art zufällig aus den offenen Etappen, also Trias I, Level 1).
- Zurückgekommene Dinos (`returned`) werden NICHT wieder gemerkt: ein Gratis-Dino überlebt genau EINEN Rebirth.
  Sonst würden sich die täglichen Gratis-Dinos über Wochen aufstapeln und den Rebirth aushebeln.
- Briefkasten voll (`PlaytimeRewards.mailboxMax` Einträge und kein gleichartiger `returned`-Eintrag): der Rest
  verfällt (sehr selten; `RebirthResult.giftsLost`, Log). Einträge, die schon im Briefkasten lagen, bleiben immer.
- Das Rebirth-Fenster zeigt vorher „N Gratis-Dino(s) aus der Spielzeit gehen zurück in den Briefkasten."
  (`Rebirth.texts.giftHint`, Feld `giftCount`).

## 2. Ablauf auf dem Server

**Etappen freischalten** (`checkWorlds` im RebirthService, Schwellen mit der Rebirth-Zahl):

- beim Laden des Profils (`Data.ProfileLoaded`, Grund `"migration"`: bestehende Spielstände bekommen sofort alle
  Etappen, deren Schwelle ihr Welten-Glück erreicht; ein Hinweis mit der Liste; alte Listen mit Welt-IDs werden zu
  Etappe I, `Worlds.normalize`),
- bei `Data.ProfileChanged` ("battle", "companions", "dinos", "rebirth" = auch jeder Zug, "currency", "worlds",
  "trade", "update"; entprellt 0,2 s),
- alle `Worlds.checkIntervalSeconds` (5 s) als Sicherheitsnetz.

Freigeschaltet wird mit `Data.unlockWorlds(player, ids)` (unteilbar). Danach Event `WorldUnlocked` („Neue Welt
offen!" für Etappe I, „Neue Etappe offen!" für II/III) und Attribute.

**Glücks-Züge.** Jeder Zug am Portal (manuell und Auto Open, nicht Packs; Triple Open zählt einmal) ruft
`Data.addLuckDraws(player, 1)` (`profile.rebirth.draws` + 1).

**Rebirth** (`RebirthService.rebirth`, vom Client über EIN Remote `Request`, mega fast-paced 08.12.2026):

1. Ein Druck im Fenster (oder auf „Rebirth bereit!" im HUD und dann im Fenster) schickt `Request`. Kein Halten,
   kein zweiter Dialog, kein Token mehr (`Rebirth.confirm.holdSeconds` = 0, Prepare/Confirm entfernt).
2. Schutz gegen Doppelklick und Spam: Rate-Limit 1/s, Sperre pro Spieler (`busy`), Mindestabstand nach einem
   Rebirth (`cooldownSeconds` 5 s, Code `tooFast`) und `expectedCount` im Profil-Schritt (Code `stale`). Der Client
   sperrt den Knopf bis zur Antwort.
3. **Ohne Warten** (unteilbar): alle Prüfungen nochmal (Kampf, Handel, Ziehung, Bedingungen), dann
   `Data.rebirth(player, spec)`. `spec` enthält `expectedCount`, Preis, `minEarnedLuck` (= `Luck.capFor(r)`),
   `luckPerWin`, `luckPerDraw`, `requiredWorld` (`Eiszeit_3`), `startWorld` (= `Worlds.startStage`), Trophäe,
   Statistik-Schlüssel, `rarityOf` und `mailboxMax` (Gratis-Dinos zurück); Welle D: `traitOffer` (vom Server
   gewürfeltes Angebot, `Traits.rollOffer`) und `requireTraitChosen`. Welle E: `startLuck`
   (Start-Glück der aktuellen Stufe, `Luck.startLuckFor(r)`, zählt bei der Deckel-Prüfung mit; das Start-Glück der
   neuen Stufe ergibt sich danach aus der neuen Rebirth-Zahl); `rarityOf` und `mailboxMax` fallen weg (werden
   ignoriert).
4. `ProfileOps.rebirth` prüft zuerst ALLES (Zahl, Handel offen oder Dino mit `tradeId`, erspieltes Glück, Etappe,
   Fossilien, kein offenes Trait-Angebot) und ändert erst danach, nur mit Zuweisungen, die nicht scheitern können.
   Bei Fehler ist nichts geändert. Das neue Trait-Angebot wird im selben Schritt gespeichert.
5. Danach: `Data.saveNow` im eigenen Thread, Matchmaking-Suche beenden, Event `Done`, Glück und Zieh-Zustand neu
   (`DrawService.refreshPlayer`), Zustand neu (`State`). Welle E: statt Briefkasten abholen sofort `checkWorlds`
   (Start-Glück öffnet Trias II) und `State` (verzögert, `task.defer`).

Abgelehnt wird während eines Kampfs (`BattleService.isInBattle`), eines Handels (`TradeService.isTrading`,
`Data.isTradeBusy`, auch vorbereitete Handel) und einer Ziehung (`DrawService.isDrawing`: Auto Open läuft oder
letzter Zug/Pack vor weniger als 2 s). Jede Sperre hat eine klare Meldung (`Rebirth.messages`; bei der Ziehung:
„Stopp Auto-Öffnen und warte 2 Sekunden …").

**Datenverlust-Schutz.** Ein Profil ist ein DataStore-Schlüssel, gespeichert mit einem UpdateAsync. Der Rebirth ist
ein einziger, nicht wartender Schritt im Profil im Speicher. Jedes Speichern schreibt also entweder den ganzen Stand
vor oder den ganzen Stand nach dem Rebirth, nie einen halben. Schlägt `saveNow` fehl, versuchen Autosave und das
Speichern beim Verlassen weiter (wie bei jeder anderen Änderung).

**Abbau der Anzeigen.** `Data.rebirth` meldet `ProfileChanged` für dinos, team, companions, park, battle, currency,
rebirth, worlds, stats, trophies, mailbox. Darauf reagieren: CompanionService (Begleiter-Modelle, Attribut `Companions`),
ParkService (Park-Modelle), InventoryService (Inventar, Team), DrawService (Glück), LeaderboardService (Werte),
RebirthService (Zustand). Der LexiconService rechnet NICHT aus dem Inventar (liest nur `profile.lexicon`), das Lexikon
bleibt also vollständig.

## 3. Andere Systeme

| System | Verhalten seit 07.12.2026 |
|---|---|
| DrawService (mega fast-paced 08.12.2026) | Ein Pool pro Etappe (Heim-Arten + geliehene, Limited mit Zusatz-Portal = Welt in allen 3 Etappen). `portalId` darf Etappe oder Welt sein; Welt = höchste offene Etappe (`resolvePortal`). Jeder Zug zählt als Glücks-Zug. `Result` mit `portal` (Welt), `stage`, `stageName`. Chancen mit `capped` / „1 zu N (Höchstwert)" und Etappen-Bonus-Text. Schwellen in Sperr-Meldungen mit Rebirth-Zahl. |
| DrawService (07.12.2026) | Ziehen, Auto Open und Packs nur an offenen Portalen (Code `portalLocked`, Text `Draw.messages.portalLocked`). Prüfung vor dem Warten und im unteilbaren Teil. Pack ohne Portalwahl und `grantPack`: Zufallsportal nur aus offenen Welten. Glück-Aufschlüsselung mit `rebirths`, `rebirth` (F), `rebirthText`, `companionsRaw`, `permanent`, `capReached`; `earnedCap` = Deckel der Stufe. Neu `DrawService.isPortalUnlocked`, `DrawService.isDrawing`. |
| PlaytimeService | Belohnungs-Dinos (auch aus dem Briefkasten) nur Arten aus den offenen Etappen des Spielers (`pickSpecies(player, rarity)`). Merkt Gratis-Dinos (`Data.addRebirthGifts`), `returned`-Einträge nicht. |
| MonetizationService | Ersatzrechnung des Glücks mit `rebirths` und `luckDraws`. |
| Kampf / Leveling / Matchmaking | Etappen-Bonus über `Shared.Data.getStageStatFactor` (Bonus^(1/3) auf HP/Angriff/Verteidigung): `Leveling.getStats`, `BattleService/Fighters` (Ersatzweg), `MatchmakingService/Strength`. `Data.getCombatRating` bleibt ohne Bonus. |
| LeaderboardService | Liste „Rebirths" (`Scores.rebirthsValue`). Nach einem Rebirth fällt „Seltenste Sammlung" (nur Karten im Besitz). |
| LobbyService / BoardHall | Halle wächst mit der Zahl der Tafeln (4 Tafeln = 58 Studs). STUDIO-TEST. |
| Tutorial | Nutzt Trias (`Config/Tutorial.luau`); Welt-ID = Trias I, immer offen. Keine Änderung. |
| Matchmaking / Bot-Teams | Keine Welten-Sperre: Bots bauen ihr Team aus allen Dinos (Stärke-Abgleich über den Kampfwert). |
| Handel | Keine Welten-Sperre: Dinos aus gesperrten Welten können ertauscht werden (Designer-Punkt, balancing.md 16.5). Rebirth ist während eines Handels gesperrt. |
| Limited-Dinos | Liste leer. Ein limitierter Dino in einem gesperrten Portal ist mitgesperrt. Portale ausserhalb von `Worlds.order` gelten als offen. |

## 4. Spielstand

Neue Felder in `src/shared/Types/Profile.luau` (Standardwert, `Util.reconcile` ergänzt sie, keine neue Version):

```lua
rebirth = { count = 0, lastAt = 0, spent = 0, draws = 0, gifts = {},  -- draws, gifts: mega fast-paced 08.12.2026
            traits = {}, pendingTraitOffer = {}, traitPicks = 0 },     -- Welle D 08.12.2026 (docs/systeme/Traits.md)
worlds = { unlocked = { "Trias" } }, -- wird zu { "Trias_1" } (Etappen-IDs)
```

`Migrations.sanitize` klemmt `rebirth.*` (`DataConfig.MaxRebirths` = 999, `draws` bis MaxSafeInteger, `gifts` nur
ID-Texte ohne Doppelte, höchstens `MaxRebirthGifts` = 100) und bereinigt `worlds.unlocked` (Welt-IDs werden Etappe I,
nur bekannte IDs, keine Doppelten, Start-Etappe immer dabei, `Worlds.normalize`). Briefkasten-Einträge behalten
`returned = true`. Daten-API: `Data.rebirth(player, spec)`, `Data.unlockWorlds(player, ids)`, neu
`Data.addLuckDraws(player, count)` und `Data.addRebirthGifts(player, uids)` (`docs/speichern.md`). Zusätzlich
`stats.rebirths` (Statistik) und `trophies.Rebirth_<n>`.

## 5. Netzwerk

System `"Rebirth"` (`Shared.Net`):

| Remote | Richtung | Inhalt |
|---|---|---|
| `State` | Server → Client | RebirthState (unten), wenn sich etwas ändert |
| `GetState` | Func | RebirthState |
| `Request` | Func | Rebirth sofort (ein Druck). `{ ok, count?, giftsReturned?, kept?, levelReset?, code?, message? }`. Ersetzt `Prepare`/`Confirm` (mega fast-paced 08.12.2026). Welle E: der Client zeigt VORHER das Bestätigungsfenster (`State.confirm`). |
| `Done` | Server → Client | `{ count, factor, factorText, cap, capText, trophyId?, trophyName?, title, body, traitPending }`, Welle E dazu `keptDinos, levelReset, startLuck, startLuckText` |
| `Skip` | Func | Welle E: „Überspringen" (Robux). Ohne Argument. Antwort `{ ok, code, message?, usedCredit?, odds? }` (Abschnitt 5a). |
| `RerollTraits` | Func | Welle E: Trait-Angebot neu würfeln. Antwort `{ ok, code, message?, usedCredit?, odds? }` (`docs/systeme/Traits.md` 6a). |
| `ChooseTrait` | Func | Welle D: `(index, expectedId?)` -> `{ ok, id?, stacks?, name?, tier?, text?, toast?, morePending?, code?, message? }` (`docs/systeme/Traits.md` 6) |
| `WorldUnlocked` | Server → Client | `{ portalId (Welt), stageId, stage, name (Etappe), worldName, threshold, thresholdText, reason = "luck" \| "migration", title, body, unlocked }` |

RebirthState: `loaded, enabled, count, maxCount, factor, factorText, nextFactor, nextFactorText, cap, capText,
nextCap, nextCapText, earned, earnedText, luckWins, winsForCap, luckDraws, drawsForCap, luckPerWin, luckPerDraw, ready,
worldLuck, worldLuckText, price, priceText, priceBase, priceNote?, rebirthSkips, currency, currencyText, currencyName,
conditions[{ id = "world"|"cap"|"price", label, met, progress, text }], canRebirth, blockedCode?, blockedText?,
worlds[12 Etappen: { id, name, world, worldName, stage, order, threshold, thresholdText, unlocked, lockedText }],
nextWorld?, nextWorldText, dinoCount, mailboxDinos, giftCount, giftHint?, loses, keeps, gains, holdSeconds (0),
buttonLabel`; Welle D: `traitsEnabled, traits[{ id, name, tier, tierName, icon, stacks, text, capped }], traitTotal,
traitOffer[{ index, id, name, tier, tierName, icon, text, stacks, ownedText? }], traitPending`.

Welle E dazu: `startLuck, startLuckText, nextStartLuck, nextStartLuckText, preview, progress, confirm, skip,
traitReroll, coins, coinsText`; `giftCount` ist immer 0 (Abschnitt 5a).

Fehlercodes (Texte `Rebirth.messages`): disabled, notLoaded, worldLocked, capNotReached, insufficientFunds, inBattle,
inTrade, drawing, busy, tooFast, maxReached, traitPending (Welle D), buying, skipNotNeeded, skipDisabled (Welle E),
failed (tokenInvalid/tokenExpired nur noch als Text für alte Clients).
Dazu aus `Data.rebirth`: stale.

Spieler-Attribute (für HUD und Lobby ohne Remote): `Rebirths`, `RebirthFactor`, `WorldsUnlocked` (Etappen-IDs
"Trias_1,Trias_2,Jura_1", `Worlds.decode` versteht auch alte Welt-IDs), `WorldLuck`, `RebirthReady` (Bedingungen
erfüllt; leuchtender HUD-Knopf „Rebirth bereit!").

Rate-Limits: GetState 4/s, Request 1/s, ChooseTrait 2/s, Skip 1/s, RerollTraits 1/s.

## 5a. UI-Spezifikation Welle E (für den Client-Neubau, Server fertig)

Der Server liefert alles als Daten und fertige Texte; der Client rechnet nichts nach.

**Rebirth-Fenster (Hauptansicht).**

- Fortschrittsbalken: `State.progress = { current, required, ratio (0..1), text }`, Text z. B. „Glück 1'230 / 1'800"
  (`Rebirth.texts.progressLabel`). Bedingungen wie bisher `State.conditions`.
- Vorher → Nachher: `State.preview` = Liste `{ id, label, before, after, beforeText, afterText, change }`,
  Reihenfolge = Anzeige. `change` = `"up"` (grün), `"down"` (rot), `"same"` (grau). IDs und Beschriftungen
  (`Rebirth.texts.preview`): `luckBase` „Glück-Basis", `factor` „Glück-Faktor", `startLuck` „Start-Glück", `cap`
  „Glück-Deckel", `coins` „Münzen", `fossils` „Fossilien", `zone` „Zone" (Text, z. B. „Eiszeit III" → „Trias I"),
  `dinoLevel` „Höchstes Dino-Level", `petCoins` „Pet-Münzen/s", `petLuck` „Pet-Glück", `traits` „Traits".
  Die Pet-Zeilen fehlen, wenn der CompanionService fehlt. Münzen und Pet-Werte stehen nicht in der Kennung der
  State-Nachricht: beim Öffnen des Fensters `GetState` aufrufen.
- Verlieren / Behalten / Bekommen: `State.loses`, `State.keeps`, `State.gains` (Listen fertiger Texte).
- Knopf „Rebirth": `State.buttonLabel` („Rebirth jetzt (×1,56)"), aktiv wenn `State.canRebirth`; sonst
  `State.blockedText`.
- Knopf „Überspringen" (Robux): sichtbar wenn `State.skip.enabled`, aktiv wenn `State.skip.available`.
  Beschriftung `skip.label` („Überspringen") und `skip.priceText` („99 R$"), Hinweis `skip.hint`. Hat der Spieler
  Guthaben (`skip.stored > 0`), statt Preis „gratis" zeigen (der Server benutzt das Guthaben zuerst).
  Druck → `Rebirth.Skip:InvokeServer()`. Antworten:
  - `{ ok = true, code = "filled", usedCredit = true, message }`: mit Guthaben aufgefüllt, Toast `message`.
  - `{ ok = false, code = "oddsRequired", odds, message }`: Chancen-Fenster mit `odds` zeigen (Roblox-Regel), dann
    nach „Weiter" `Skip` nochmal aufrufen (innerhalb `Monetization.oddsConfirmWindowSeconds`).
  - `{ ok = true, code = "prompted" | "simulated", message }`: Roblox-Kauf-Fenster ist offen. Die Wirkung kommt mit
    der Kauf-Gutschrift (neuer `State`, Toast aus `Monetization.texts`).
  - `{ ok = false, code, message }`: `skipNotNeeded`, `skipDisabled`, `maxReached`, `notLoaded`, `tooFast`,
    `notConfigured` (ID 0), `rebirthFillFull` … → `message` als Toast.

**Bestätigungsfenster** (vor `Request`, Pflicht): `State.confirm = { title „BIST DU SICHER?", warning, yes „Ja,
Rebirth", no „Abbrechen", losesTitle „Du verlierst", keepsTitle „Du behältst" }`, darunter `loses` und `keeps`.
„Ja" → `Rebirth.Request:InvokeServer()`.

**Nach dem Rebirth** (`Done`): Titel `title`, Text `body`, dazu „Start-Glück {startLuckText}" und „{levelReset}
Dinos auf Level 1". Danach Trait-Wahl (`traitPending`, `docs/systeme/Traits.md` 6a).

## 6. Client

Rebirth-Fenster (`MenuController/Windows/Rebirth.luau`: ein Druck, rote Verlust-Liste und Warnung bleiben sichtbar,
Gratis-Dino-Hinweis, 4 × 3 Etappen), HUD-Marke und leuchtender Knopf „Rebirth bereit!" (`MenuController/Hud.luau`,
Attribut `RebirthReady`), Effekte (`MenuController/RebirthFx.luau`, DisplayOrder 18 bzw. 17; kleineres Banner für
Etappe II/III), gesperrte Portale in der Lobby (`LobbyController/PortalLocks.luau`, `UI/WorldLock.luau`, Schwellen
mit Rebirth-Zahl) und Etappen-Wahl I/II/III im Portal-Fenster (`DrawUIController/PortalWindow.luau`, gesperrte
Etappen „Ab X Glück", Bonus-Text). Sound-Plätze `rebirthOpen`, `rebirthCharge`, `rebirthDone`, `worldUnlock`,
`portalLocked` (`Config/Sounds.luau`). Details: `docs/systeme/Menus.md` 5a, `docs/systeme/Lobby.md` 3a,
`docs/systeme/DrawUI.md` 4a, `docs/systeme/Sound.md`. Welle D: Trait-Wahl `MenuController/TraitPick.luau`
(DisplayOrder 16, 3 Karten in Seltenheitsfarbe, „Wählen“/„Später“), im Rebirth-Fenster Hinweis „Trait wählen“ und
Panel „Deine Traits“ (`docs/systeme/Traits.md`).

## 7. In Studio testen

Eier statt Packs (09.12.2026), zuerst:
- Rebirth mitten in Jura (Trias-Boss besiegt): geht, sobald Deckel und Preis erfüllt sind; danach `AgeProgress`
  = `Trias:0,Jura:0,Kreide:0,Eiszeit:0`, `UnlockedEggs` = nur das erste Trias-Ei, Teleport nach Trias (Karte an),
  Trainer-Belohnungen wieder abholbar.
- `State.conditions` hat nur Deckel und Preis (keine Zeile „Zeitalter offen").

1. Neuer Spieler: nur Trias I offen, Jura/Kreide/Eiszeit in der Lobby gesperrt mit „Ab X Glück". Ziehen an einer
   gesperrten Etappe wird abgelehnt (`portalLocked`), auch über einen manipulierten Client.
2. Ziehen und Siegen: Trias II nach ca. 1 Min., Jura I nach ca. 3 Min., Eiszeit III nach ca. 12 Min. (Toast,
   Effekt), Attribut `WorldsUnlocked`. Im Portal-Fenster lassen sich offene Etappen wählen.
3. Bestehender Spielstand mit Siegen: beim ersten Laden gehen die erreichten Etappen auf, ein Hinweis.
4. Rebirth-Fenster: Bedingungen, Preis, rote Verlust-Liste. EIN Druck löst den Rebirth aus. Doppelklick und
   Spam-Klicks: nur ein Rebirth (Rate-Limit, `busy`, 5 s Abstand).
5. Rebirth während Kampf, Handel, Auto Open: abgelehnt mit Text. HUD „Rebirth bereit!" leuchtet, sobald die
   Bedingungen erfüllt sind.
6. Nach dem Rebirth: Inventar, Team, Begleiter-Modelle und Park leer; Lexikon voll; Fossilien minus Preis; nur
   Trias I; Glück-Anzeige mit „Rebirth-Faktor ×1,25"; Trophäe; Bestenliste „Rebirths".
7. Sofort nach dem Rebirth Spiel verlassen und neu beitreten: Rebirth ist gespeichert.
8. Dinos im Briefkasten vor dem Rebirth: bleiben, lassen sich danach abholen (Arten nur aus Trias I).
9. Gratis-Dino (z. B. Selten nach 3 Min.) abholen, Rebirth: er kommt zurück (Trias-I-Art, Level 1); beim nächsten
   Rebirth ist er weg. Verkaufter Gratis-Dino kommt nicht zurück.
10. Bestenlisten-Halle mit 4 Tafeln: überdeckt keine Nachbarzone.
11. Welle D: Nach dem Rebirth erscheint die Trait-Wahl (3 Karten). „Später“: nächster Rebirth gesperrt, Fenster
    zeigt „Trait wählen“. Rejoin: dieselben Karten. Wählen: Trait im Panel „Deine Traits“, Rebirth wieder frei.
12. Welle E: Nach dem Rebirth sind alle Dinos noch da (Inventar, Team, Pets, Park), alle auf Level 1 mit XP 0;
    Münzen 0, Fossilien minus Preis; Trias I und sofort Trias II offen (Start-Glück); Glück-Anzeige zeigt das
    Start-Glück. Tests 6, 8 und 9 oben gelten nicht mehr.
13. Welle E: Pack kaufen und sofort Rebirth drücken → `drawing`; Robux-Kauf-Fenster offen und Rebirth drücken →
    `buying`.
14. Welle E: „Überspringen" im Studio (Produkt-ID 0, `studioTest.simulatePurchases`): Glück steht am Deckel, Zonen
    öffnen sich. Ein zweiter Kauf bei vollem Glück landet als Guthaben (`skip.stored`).
15. Welle E: Vorschau-Zeilen stimmen mit dem Stand nach dem Rebirth überein (Start-Glück, Faktor, Deckel, Zone,
    Münzen 0, Pet-Münzen/s auf Level 1).
