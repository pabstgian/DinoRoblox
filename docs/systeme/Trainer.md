# Trainer, Bosse und Zeitalter-Fortschritt

Eier statt Packs (09.12.2026). Server: `src/server/Services/AgeService/init.luau` (Fortschritt, Attribute, Tor-Haken),
`src/server/Services/BattleService/init.luau` (Modus `Trainer`, Remote `Battle.StartTrainer`). Konfiguration:
`src/shared/Config/Trainers.luau` (Kämpfe), `src/shared/Config/Eggs.luau` (Eier, Freischalt-Regeln). Spielstand:
`profile.ageProgress`. Nichts davon ist in Studio getestet. Alle Zahlen sind **OFFEN** (Start-Vorschlag).

## 1. Ablauf

- 4 Zeitalter (`Eggs.ageOrder`: Trias, Jura, Kreide, Eiszeit). Jedes hat 3 Trainer (step 1–3) und 1 Boss
  (step 4 = `Eggs.BOSS_STEP`).
- Die Kämpfe kommen **nacheinander**. Kämpfen darf man nur gegen `Eggs.nextFight(profile.ageProgress, Zeitalter)`.
- Ein Sieg setzt `profile.ageProgress[Zeitalter] = step`. Das öffnet Eier (`Eggs.unlockStepBySlot`), der Boss
  öffnet das nächste Zeitalter (`Eggs.isAgeOpen`).
- Eine Niederlage ändert nichts. Man kann beliebig oft wieder antreten.
- Ein **Rebirth** leert `ageProgress` (alles wieder offen, nur das erste Trias-Ei offen) und versetzt den Spieler
  nach Trias. Die Trainer-Belohnungen gibt es dann wieder.
- Die Teams sind **fest**: dieselben Dinos, Level und dasselbe Können in jedem Durchgang (sie werden mit Rebirths
  nicht stärker; der Spieler wird stärker durch Traits und Rebirth-Glück).

## 2. Spielstand

`profile.ageProgress: { [Zeitalter]: number }`, Werte 0..4 (0 nichts, 1..3 Trainer besiegt, 4 Boss besiegt).
Fehlende Zeitalter gelten als 0. Standard `{}`.

- Bestehende Spielstände bekommen das Feld über das Auffüllen der Standardwerte (kein Schema-Sprung).
- `Migrations.sanitize` räumt auf: nur bekannte Zeitalter, ganze Zahlen 0..4, 0-Einträge weg, höchstens 16.
- Schreiben nur über `Data.recordAgeFight(player, age, step)` (prüft `step == aktuell + 1`, sonst `stale`) und
  `Data.resetAgeProgress(player)`. Beide melden `ProfileChanged(player, "ages")`.
- `Data.rebirth` leert `ageProgress` im selben Schritt (`ProfileOps.rebirth`) und meldet ebenfalls `"ages"`.
- Neue Spielstände starten mit `Eggs.startCoins` = 300 Münzen (`DataConfig.DefaultStartCoins`).

## 3. AgeService (Vertrag)

Mit Punkt aufrufen, keine Funktion wartet.

| Funktion | Rückgabe | Zweck |
|---|---|---|
| `AgeService.getProgress(player)` | `Progress?` | Kopie mit allen 4 Zeitaltern (fehlend = 0). nil, solange nicht geladen |
| `AgeService.recordFightWin(player, age, step)` | `(boolean, string?)` | Sieg speichern (nur wenn `step == Eggs.nextFight`). Codes: `notLoaded`, `unknownAge`, `notNext`, Data-Codes |
| `AgeService.resetRun(player)` | – | nach dem Rebirth: leeren (falls nötig), Attribute neu, `MapService.teleportToAge(player, "Trias")` |
| `AgeService.refresh(player)` | – | Attribute neu, danach `MapService.refreshAgeGate(player)` |
| `AgeService.getState(player)` | `table?` | wie Remote `Age.GetState` |

**MapService** darf fehlen oder aus sein (`Map.enabled = false`). Der AgeService ruft nur seine öffentlichen
Funktionen auf, immer nach Existenz-Prüfung und per `pcall`. Beim Start registriert er den Tor-Haken
`MapService.setAgeGate(fn(player, fromAge, toAge))`: offen, wenn `Eggs.isAgeOpen(progress, toAge)`, sonst Hinweis
`Trainers.texts.gateLocked` („Besiege zuerst {name}, den Boss von {age}.").

### 3.1 Spieler-Attribute

| Attribut | Setzt | Inhalt |
|---|---|---|
| `UnlockedEggs` | AgeService | `Eggs.encodeUnlocked(Eggs.unlockedIds(progress))`, z. B. `"Trias_1,Trias_2"` |
| `AgeProgress` | AgeService | `"Trias:2,Jura:0,Kreide:0,Eiszeit:0"` (immer alle 4, Reihenfolge `Eggs.ageOrder`) |
| `NextAgeOpen` | MapService | über den Tor-Haken und `refreshAgeGate` |

Neu gesetzt beim Laden, nach jeder Änderung (`ProfileChanged` „ages" oder „update") und nach `resetRun`.

### 3.2 Remotes (System `Age`)

| Name | Art | Inhalt |
|---|---|---|
| `GetState` | RemoteFunction, 4/s | `{ ok, progress, unlocked, ages = { { id, open, step, nextFight? } }, fights = { [Zeitalter] = { FightView } }, currentAge }` |
| `State` | RemoteEvent S→C | wie `GetState`, nach jeder Änderung. Nach einem Sieg zusätzlich `won = { age, step, id, kind, name, newEggs, newAge? }` |

`FightView = { step, id, kind, name, label, skill, level, team = { { dinoId, level, variant } }, reward = { coins, fossils },
done, available, locked }`. Einen Stärkewert schickt der Server nicht.

## 4. Kampf (BattleService)

Remote `Battle.StartTrainer(age, step, uids?)`. Prüfungen, Codes und Belohnung: `docs/systeme/Battle.md` 5.2.
Kurz:

- Prüft Zeitalter und Kampf, Spielstand geladen, nicht im Kampf, kein Handel, keine Ziehung (`DrawService.isDrawing`:
  Kauf oder Auto-Öffnen), Zeitalter offen, `step == Eggs.nextFight`, Team gültig.
- PvE gegen einen Bot mit dem festen Team und `skill` aus `Trainers.luau`.
- **Sieg:** zählt wie ein Bot-Sieg (Glück, Serie, Siege, XP, Tageslimit „bot"). Danach `AgeService.recordFightWin`
  und, nur wenn das klappt, die Trainer-Belohnung (`reward.coins`, `reward.fossils`), auch bei vollem Tageslimit.
- **Niederlage:** kein Fortschritt.
- `Ended.rewards.trainer = { age, step, id, kind, name, recorded, coins, fossils }`, `Ended.trainerId`,
  `Started.trainer = { age, step, id, kind, name }`.
- Ort: wie jeder Kampf. Nur mit `Map.arena.useForBattles = true` die Arena-Haken der Karte.

## 5. Format `Trainers.luau`

```lua
Trainers.fights = {
	Trias = {
		{ step = 1, id = "Trias_T1", kind = "Trainer", name = "Wanderin Mila",
			team = {
				{ dinoId = "Melanorosaurus", level = 1, variant = "None" },
				...
			},
			skill = 0.05, reward = { coins = 800, fossils = 0 } },
		...
	},
	...
}
```

- `step` 1..3 Trainer, 4 Boss. `id` = `"<Zeitalter>_T<step>"` oder `"<Zeitalter>_Boss"`. `kind` = `"Trainer"` oder `"Boss"`.
- `team`: genau 3 Dinos (`Battle.teamSize`), alle aus Eiern des eigenen Zeitalters (`Eggs.ageOf`). Ein Level je Kampf.
- `skill` 0..1: Können des Bots (`BattleService/Bot.luau`): verpasste Spezial-Kreise `0,3 × (1 − s)`,
  Perfekt-Anteil `(1 − verpasst) × (0,2 + 0,6 s)`, Block-Chance `1 − 0,7 × (1 − s)`.
- `reward`: Einmal-Belohnung pro Durchgang, zusätzlich zur normalen Sieg-Belohnung.
- Hilfen: `Trainers.get(age, step)`, `getById(id)`, `forAge(age)`, `label(fight)`, `fill(text, werte)`.
- Der AgeService prüft beim Start: 4 Kämpfe je Zeitalter, 3 Dinos, bekannte Arten, Art aus dem richtigen Zeitalter
  (sonst `warn`).

## 6. Kalibrierung

### 6.1 Modell

- **Kampfwert eines Dinos** = Kampfwert aus `Data.getCombatRating` (Basiswerte der Art) × Stärke-Bonus des Heim-Eis
  (`Eggs.statBonusOf`: 1 / 1,1 / 1,25) × `m³` mit `m = 1 + 0,005 × (Level − 1)`.
- **Team-Kampfwert** = Summe der 3 Dinos. Im Kampf kämpfen die Dinos nacheinander, der Schaden bleibt; darum
  entscheidet ungefähr die Summe.
- **Können-Faktor** `f(skill)` (aus dem Bot-Modell, Spieler mit mittlerem Können = 1,0):

| skill | 0 | 0,05 | 0,15 | 0,25 | 0,35 | 0,5 | 0,6 | 0,75 |
|---|---|---|---|---|---|---|---|---|
| f | 0,80 | 0,815 | 0,853 | 0,893 | 0,936 | 1,004 | 1,054 | ≈1,19 |

- **Effektiver Wert** = Team-Kampfwert × f(skill). Spalte „eff." unten.
- **Bezug:** 3 × Melanorosaurus Level 1 (schwächste Gewöhnliche aus `Trias_1`) = 3'237.
- **XP:** 120 je Sieg und Dino. Kumuliert bis Level 15 = 160, 25 = 320, 50 = 939, 70 = 1'702, 100 = 3'365,
  170 = 10'044, 305 = 36'125 Siege-XP.

### 6.2 Regeln

- Trias Trainer 1 = 0,82 × Bezug (drei Gewöhnliche auf Level 1 schaffen ihn gut). Tiefer geht nicht: Level 1 ist
  das Minimum, darum `skill` 0,05 und die schwächsten Gewöhnlichen.
- Danach jeder Kampf schwerer: Trainer ×1,2, Boss ×1,35–1,5, erster Trainer eines neuen Zeitalters ×1,1 über dem
  Boss davor.
- Trias steigt schneller (×3,05 / ×1,81 / ×1,77): dort wird der Spieler am schnellsten stärker (Glück nach
  wenigen Siegen am Deckel, erste Level, Selten-Chance).
- Die Level fallen innerhalb eines Zeitalters nie. Die Stärke steigt über die Seltenheit: Trainer 1 Selten/Episch/
  Legendär, dann Episch/Episch/Legendär, der Boss mit einem Mythischen als Aushängeschild. Neue Zeitalter beginnen
  wieder mit tieferen Seltenheiten und darum höheren Leveln.
- **Belohnung:** Münzen ≈ 2 × Preis des Münz-Eis, das der Sieg öffnet (Boss: ≈ 5 × Preis des ersten Eis im nächsten
  Zeitalter). Fossilien = Preis des Fossil-Eis, das der Sieg öffnet (Boss: Spezial-Ei).

### 6.3 Tabelle (Stand 09.12.2026)

Seltenheit: G Gewöhnlich, S Selten, E Episch, L Legendär, M Mythisch; Zahl = Ei-Platz im Zeitalter.
„Stärke (MM)" = versteckter Stärkewert wie im Matchmaking. „= 3 Gewöhnliche L" = Level, auf dem drei
Melanorosaurus gleich stark wären.

| Kampf | Name | Team (Seltenheit, Ei-Platz) | Level | Können | Kampfwert | eff. | × vorher | Stärke (MM) | = 3 Gewöhnliche L | Belohnung |
|---|---|---|---|---|---|---|---|---|---|---|
| Trias T1 | Wanderin Mila | Melanorosaurus (G1), Mussaurus (G2), Melanorosaurus (G1) | 1 | 0.05 | 3'274 | 2'670 | – | 300 | 1 | 800 M / 0 F |
| Trias T2 | Knochensucher Theo | Mussaurus (G2), Eudimorphodon (S1), Coelophysis (E2) | 15 | 0.15 | 9'535 | 8'133 | ×3,05 | 406 | 73 | 3'000 M / 20 F |
| Trias T3 | Fährtenleserin Jola | Eudimorphodon (S1), Coelophysis (E2), Liliensternus (L2) | 20 | 0.25 | 16'468 | 14'706 | ×1,81 | 490 | 132 | 10'000 M / 50 F |
| Trias Boss | Sandfürst Raskor | Herrerasaurus (L1), Ichthyosaurus (E5), Postosuchus (M4) | 25 | 0.35 | 27'857 | 26'061 | ×1,77 | 591 | 202 | 15'000 M / 250 F |
| Jura T1 | Farnläufer Nils | Monolophosaurus (S1), Sinraptor (E1), Ceratosaurus (L1) | 75 | 0.30 | 31'265 | 28'573 | ×1,10 | 614 | 214 | 20'000 M / 0 F |
| Jura T2 | Waldhüterin Brina | Yangchuanosaurus (E2), Plesiosaurus (E3), Brontosaurus (L2) | 85 | 0.35 | 37'443 | 35'029 | ×1,23 | 664 | 243 | 60'000 M / 60 F |
| Jura T3 | Kletterer Tamo | Mamenchisaurus (E4), Megalosaurus (E6), Supersaurus (L4) | 85 | 0.40 | 43'748 | 41'902 | ×1,20 | 688 | 271 | 160'000 M / 150 F |
| Jura Boss | Urwaldkönigin Selvara | Archaeopteryx (E5), Torvosaurus (L5), Allosaurus (M5) | 85 | 0.45 | 64'617 | 63'375 | ×1,51 | 780 | 340 | 250'000 M / 600 F |
| Kreide T1 | Klippenspringer Odo | Ouranosaurus (S1), Pachycephalosaurus (E1), Velociraptor (L1) | 165 | 0.45 | 70'752 | 69'392 | ×1,09 | 815 | 357 | 300'000 M / 0 F |
| Kreide T2 | Sumpfjägerin Wanja | Baryonyx (E2), Deinocheirus (E2), Therizinosaurus (L2) | 170 | 0.50 | 84'096 | 84'472 | ×1,22 | 854 | 394 | 800'000 M / 150 F |
| Kreide T3 | Hornreiter Ferro | Carnotaurus (E3), Kronosaurus (E5), Triceratops (L3) | 175 | 0.55 | 100'321 | 103'219 | ×1,22 | 906 | 435 | 2'000'000 M / 400 F |
| Kreide Boss | Kreidekaiser Dravon | Pteranodon (E6), Ankylosaurus (L4), Spinosaurus (M4) | 175 | 0.60 | 134'581 | 141'857 | ×1,37 | 997 | 506 | 2'500'000 M / 1'500 F |
| Eiszeit T1 | Schneeläuferin Kaja | Chalicotherium (S1), Megaloceros (E1), Direwolf (L1) | 265 | 0.60 | 150'322 | 158'450 | ×1,12 | 1'039 | 533 | 3'000'000 M / 0 F |
| Eiszeit T2 | Fellhändler Bjarn | Megalania (E2), Thylacoleo (E3), Gigantopithecus (L2) | 275 | 0.65 | 177'501 | 191'706 | ×1,21 | 1'109 | 581 | 8'000'000 M / 400 F |
| Eiszeit T3 | Gletscherwächterin Runa | WoollyRhino (E4), Cryolophosaurus (E5), Megatherium (L3) | 285 | 0.70 | 212'460 | 235'149 | ×1,23 | 1'173 | 636 | 20'000'000 M / 1'000 F |
| Eiszeit Boss | Frostherr Hrimor | Andrewsarchus (E5), DireBear (L4), Mammoth (M3) | 285 | 0.75 | 286'532 | 325'038 | ×1,38 | 1'290 | 731 | 25'000'000 M / 4'000 F |

### 6.4 Bezugs-Spieler

- Trias Trainer 2 ≈ 2 Eudimorphodon (Selten) + 1 Gewöhnlicher auf Level 20 (8'793, Verhältnis ≈ 0,92).
- Trias-Boss ≈ ein Team Legendär/Episch/Selten auf Level 50.
- Spätes Spiel: 3 Secret-Hybride mit Variante und Versteinerung schaffen den Eiszeit-Boss ab etwa Level 61;
  3 einfache Mythische brauchen etwa Level 239.
- Matchmaking-Stärke der Trainer: 300 (Trias T1) bis 1'290 (Eiszeit-Boss).

## 7. Offene Punkte

- Die Kalibrierung ist eine Rechnung, kein Test. Vor allem Trias T1–T3 und der erste Jura-Trainer müssen in Studio
  geprüft werden (STUDIO-TEST).
- Nach einem Rebirth hat der Spieler 0 Münzen (Welle E). Das erste Trias-Ei kostet Münzen; der Spieler verdient sie
  über Kämpfe (Trias T1 gibt 800). Prüfen, ob der Start nach dem Rebirth zu zäh ist.
- Sehr alte Spielstände ohne `coins` bekommen beim Auffüllen 300 Münzen (Standardwert).
- Während Auto-Öffnen ist kein Trainer-Kampf möglich (`trainerBusyDraw`). Der Client sollte „Auto-Öffnen stoppen"
  anbieten.

## 8. Studio-Test

1. Neuer Spielstand: 300 Münzen, `AgeProgress` = `Trias:0,Jura:0,Kreide:0,Eiszeit:0`, `UnlockedEggs` = erstes Trias-Ei.
2. `Battle.StartTrainer("Trias", 1)` mit 3 Gewöhnlichen auf Level 1: gut schaffbar. Sieg → `Trias:1`, neues Ei,
   +800 Münzen, `Age.State` mit `won`.
3. `StartTrainer("Trias", 3)` vor Trainer 2 → `trainerNotNext`. Jura vor dem Trias-Boss → `trainerAgeLocked`.
4. Niederlage → keine Änderung. Abbruch (Server fährt herunter) → keine Änderung.
5. Trias-Boss besiegt → Jura offen, Tor (Karte an) lässt durch; ohne Sieg Hinweis „Besiege zuerst Sandfürst Raskor …".
6. Mit `Map.enabled = false`: alles ausser Teleport und Tor funktioniert, keine Fehler im Log.
7. Rebirth → alles zurück, Teleport nach Trias, Trainer-Belohnungen wieder da.
8. Tageslimit für Bot-Kämpfe voll → Trainer-Sieg zählt trotzdem, Trainer-Belohnung kommt.
