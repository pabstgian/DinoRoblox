# Rebirth-Traits

Designer-Entscheid 08.12.2026 (Welle D). Konfiguration und alle Wirkungen: `src/shared/Config/Traits.luau`.
Server: `src/server/Services/RebirthService/init.luau` (Angebot, Wahl), Profil-Schritte in
`src/server/Data/ProfileOps.luau`. Client: `src/client/Controllers/MenuController/TraitPick.luau` (Wahl-Fenster),
`Windows/Rebirth.luau` (Übersicht). Werte und Begründung: `docs/balancing.md` 21. Nichts davon ist in Studio getestet.

## 1. Regeln

- Bei jedem Rebirth würfelt der **Server** ein Angebot aus 3 verschiedenen Traits (`Traits.offerSize`). Pro Karte
  zuerst die Seltenheit (`Traits.tierWeights`: Gewöhnlich 60, Selten 25, Episch 12, Legendär 3), dann ein Trait
  dieser Seltenheit (Gewicht `weight`). Seltenheiten ohne Kandidaten fallen aus dem Wurf. Traits am Deckel und
  Traits mit `offer = false` kommen nicht ins Angebot.
- Der Spieler wählt **einen**. Der Trait bleibt für immer (überlebt jeden weiteren Rebirth, wie Lexikon und Fossilien).
- Gleiche Traits stapeln **additiv**: Wert = Stapel × `value`, höchstens `max` (Deckel pro Trait). Dazu gilt ein
  Deckel pro Wirkung über alle Traits zusammen (`Traits.caps`). Alle Deckel rechnet der Server (`Traits.getBonuses`).
- Ohne Wahl bleibt das Angebot offen („Später“). Der **nächste Rebirth ist gesperrt**, bis gewählt ist
  (Code `traitPending`, Meldung „Wähle zuerst deinen Trait (Rebirth-Fenster).“).
- Kein Neu-Würfeln: Das Angebot liegt im Profil (`rebirth.pendingTraitOffer`). Wer das Spiel verlässt und wieder
  beitritt, sieht dieselben 3 Karten.
- Nachholen: Hat ein Spieler mehr Rebirths als Wahlen (`rebirth.traitPicks` < `rebirth.count`, z. B. Rebirths vor
  Welle D), bekommt er nach jeder Wahl gleich das nächste Angebot, bis alles nachgeholt ist.
- Rebirth-Glück 1,25^r, Hybride (50), Eiszeit als 4. Welt und unbegrenzte Rebirths bleiben unverändert.

## 2. Liste (Designer, Werte 08.12.2026)

`value` pro Stapel, `max` = Deckel des Traits. Prozent als Anteil (0,05 = +5 %), Fenster in Sekunden.

| Seltenheit | ID | Name | Wirkung | Wert | Deckel | Bedingung |
|---|---|---|---|---|---|---|
| Gewöhnlich | `Species_<DinoId>` | Dino-Bonus | Werte der Rolle einer Art (Abschnitt 2a) | 2–12 % | 3 Stapel | nur diese Art |
| Gewöhnlich | `Carnivore` | Fleischfresser | Schaden | +5 % | 25 % | Tag `Fleischfresser` |
| Gewöhnlich | `Herbivore` | Pflanzenfresser | Verteidigung | +5 % | 25 % | ohne Tag `Fleischfresser` |
| Gewöhnlich | `Flyer` | Flieger | Tempo | +10 % | 30 % | Tag `Luft` |
| Gewöhnlich | `Aquatic` | Wasser-Dinos | HP | +10 % | 30 % | Tag `Wasser` |
| Gewöhnlich | `TriasTeam` | Trias-Rudel | HP, Angriff, Verteidigung | +5 % | 25 % | Tag `Trias`, ab 2 Trias-Dinos im Team |
| Gewöhnlich | `KreideTeam` | Kreide-Rudel | Schaden | +5 % | 25 % | Tag `Kreide`, ab 2 Kreide-Dinos im Team |
| Gewöhnlich | `Lexicon` | Sammler | Lexikon-Belohnungen | +10 % | 50 % | `offer = false` (es gibt noch keine Lexikon-Belohnungen) |
| Selten | `HybridPower` | Hybrid-Kraft | HP, Angriff, Verteidigung | +5 % | 25 % | Hybride |
| Selten | `HybridCrit` | Hybrid-Krit | Krit-Chance | +3 Punkte | 12 Punkte | Hybride |
| Selten | `HybridCharge` | Hybrid-Ladung | Spezialfähigkeit lädt schneller | +5 % | 25 % | Hybride |
| Episch | `LuckGold` | Goldgräber | Chance auf Gold (relativ) | +8 % | 40 % | Ziehen und Packs |
| Episch | `LuckShadow` | Schattenjäger | Chance auf Shadow (relativ) | +5 % | 25 % | Ziehen und Packs |
| Episch | `LuckLegendary` | Legenden-Spürsinn | Chance auf Legendär (relativ) | +3 % | 15 % | Ziehen und Packs |
| Episch | `LuckMythic` | Mythen-Spürsinn | Chance auf Mythisch (relativ) | +2 % | 10 % | Ziehen und Packs |
| Episch | `LuckSecret` | Geheimnis-Spürsinn | Chance auf Secret (relativ) | +1 % | 5 % | Ziehen und Packs |
| Episch | `PackDiscount` | Schnäppchen | alle Packs günstiger | 5 % | 15 % | Münzen- und Spezial-Packs |
| Episch | `PetCoins` | Pet-Fleiss | Münzen von Pets | +5 % | 25 % | auch Kampf-Münzen (`battlePetSeconds`) und offline |
| Episch | `KoHeal` | Zweiter Atem | Heilung nach gegnerischem K.O. | 5 % max. HP | 15 % | Dino auf dem Feld |
| Legendär | `ComboWindow` | Kombo-Meister | Kombo-Fenster (Gut, ganze Breite) | +0,2 s | 0,4 s | |
| Legendär | `FossilsPerWin` | Fossilien-Jäger | Fossilien pro Sieg | +10 % | 50 % | nur Siege |
| Legendär | `BlockWindow` | Block-Meister | Block-Fenster | +0,1 s | 0,2 s | |
| Legendär | `FusionDiscount` | Labor-Profi | Hybrid-Fusion günstiger | 10 % | 30 % | Fossilien-Kosten |
| Legendär | `XpBoost` | Trainer | XP aus Kämpfen | +10 % | 50 % | alle Dinos |

Wirkungs-Deckel über alle Traits (`Traits.caps`): je Kampfwert +50 %, Schaden +50 %, Krit +12 Punkte, Ladung +25 %,
Heilung 15 %, Kombo +0,4 s, Block +0,2 s, je Seltenheit/Variante +40 %, Pack-Rabatt 15 %, Pets +25 %,
Fossilien pro Sieg +50 %, Fusion 30 %, XP +50 %, Lexikon +50 %.

### 2a. Dino-Bonus (Species)

Ein Eintrag `Species` (Gewicht 2) in der Liste; im Angebot wird daraus eine Art: `Species_<DinoId>`.
Wert = `Traits.species.byRarity[Seltenheit der Art]` (Gewöhnlich 12 % … Secret 6 %) auf die Werte der Rolle
(`DinoStats.role`): Tank HP, Damage Angriff, Speed Tempo, Balanced HP + Angriff + Verteidigung mit Anteil 0,4.
Höchstens 3 Stapel pro Art. Die Art kommt aus dem Lexikon des Spielers (gefundene Arten), wenn es mindestens 5
sind; sonst aus allen normalen Dinos. Overrides pro Art: `Traits.species.overrides`.

## 3. Ablauf

1. Rebirth (`RebirthService.rebirth`): Der Server würfelt das Angebot (`Traits.rollOffer`, Zufall aus einem
   eigenen `Random`) und gibt es dem Profil-Schritt mit (`Data.rebirth(player, { traitOffer, requireTraitChosen })`).
   Der Schritt prüft „kein offenes Angebot“ (sonst `traitPending`) und speichert das neue Angebot im selben Schritt
   wie den Rebirth.
2. `Rebirth.Done` meldet `traitPending = true`. Der Client öffnet nach dem Rebirth-Effekt
   (`Traits.ui.delayAfterRebirthSeconds` = 3,2 s) das Wahl-Fenster (`TraitPick`, DisplayOrder 16). Läuft gerade ein
   Kampf, wartet es bis danach.
3. Der Spieler wählt: `Rebirth.ChooseTrait:InvokeServer(index, expectedId)`. Der Server prüft Index, ID und Deckel,
   `Data.chooseTrait` erhöht den Stapel, zählt `traitPicks` hoch und leert das Angebot (ein Schritt). Danach
   `DrawService.refreshPlayer` (Chancen, Pack-Preise) und ein neuer Rebirth-State.
4. „Später“ schliesst das Fenster. Das Rebirth-Fenster zeigt dann oben „Du hast einen Trait zur Wahl offen …“ mit
   dem Knopf „Trait wählen“; der Menü-Knopf „Rebirth“ trägt ein „!“.
5. Beim Laden (`onProfileLoaded`) sorgt `ensureTraitOffer` für ein gültiges Angebot: ungültige oder volle IDs
   (nur nach einer Config-Änderung) werden ersetzt, fehlende Wahlen nachgeholt.

## 4. Wirkungen (eine zentrale Stelle)

Alle Dienste lesen nur `Traits.getBonuses(profile.rebirth.traits)` bzw. `Traits.forProfile(profile)`:

| Wirkung | Wo | Was |
|---|---|---|
| Kampfwerte, Schaden, Krit, Ladung | `BattleService` (`checkTeam`: `spec.trait = Traits.fighterBonuses(...)`), `Engine.newFighter` / `applyPermanentBonuses` | pro Dino nach Bedingung (Tag, Hybrid, Art, Team) |
| Kombo-Fenster | `Engine.startCombo` mit `Rules.comboWindowBonus` | Gut-Fenster breiter, Kreis lebt länger (gleiches Tempo) |
| Block-Fenster | `Rules.blockWindow(impactAt, bonus)`, `Engine.block`; Client über `BlockWarning` Feld 5 | 75 % vor, 25 % nach dem Aufprall (`Battle.block.bonusShareBefore`) |
| Heilung nach K.O. | `Engine.knockOut` | eigener Dino auf dem Feld + Anteil max. HP |
| Seltenheit | `Traits.applyRarityChances` in `DrawService` (Portal und Packs), Robux-Chancen-Anzeige (`MonetizationService/Odds`) | relativ nach dem Glück-Deckel, Gewöhnlich = Rest |
| Variante | `Variants.pick(rand, Traits.variantMultipliers(b))` | relativ, Faktor höchstens 10 |
| Pack-Rabatt | `DrawService.buildPackList` / `performPackOpen` (`Traits.discounted`) | Anzeige und Kauf gleich |
| Pet-Münzen | `CompanionService.computeIncome` | × (1 + Wert), auch offline |
| Fossilien pro Sieg | `BattleService` Belohnung | nur bei Sieg |
| XP | `BattleService` Belohnung | alle Kämpfe |
| Fusion | `LabService/Evaluate` und `GetInfo` | Kosten gerundet |

## 5. Daten

`profile.rebirth` (Typ `RebirthRecord`, `src/shared/Types/Profile.luau`):

- `traits: { [TraitId]: number }`: Stapel je Trait. Unbekannte IDs bleiben erhalten, wirken aber nicht.
- `pendingTraitOffer: { TraitId }`: offenes Angebot (leer = keins).
- `traitPicks: number`: Anzahl gewählter Traits.

`Migrations` säubert alle drei (ID-Format, Stapel 1 … `DataConfig.MaxTraitStacks` 999, höchstens
`MaxTraits` 300 Einträge, Angebot ohne Doppelte, höchstens `MaxTraitOffer` 5).

Profil-Schritte (`ProfileOps`, über `Data.*`): `rebirth` (mit `traitOffer`, `requireTraitChosen`),
`chooseTrait(profile, index, expectedId, maxStacks)` (Fehler `noOffer`, `invalidArgument`, `stale`, `capped`,
`limitReached`), `setTraitOffer(profile, offer, replace)` (Fehler `offerOpen`, `unchanged`, `invalidArgument`).

## 6. Remotes und State

- `Rebirth.ChooseTrait` (RemoteFunction): `(index: number, expectedId: string?)` ->
  `{ ok = true, id, stacks, name, tier, text, toast, morePending }` oder `{ ok = false, code, message }`.
  Rate-Limit 2 pro Sekunde.
- State `rebirth` (`Rebirth.State`) neu: `traitsEnabled`, `traits` (Liste: id, name, tier, tierName, icon, stacks,
  text, capped; seltenste zuerst), `traitTotal`, `traitOffer` (Karten: index, id, name, tier, tierName, icon, text,
  stacks, ownedText), `traitPending`.
- `Rebirth.Done` neu: `traitPending`.

## 6a. Welle E 08.12.2026: Stufe und Neu würfeln

**Stufe (`level`).** Ein Trait hat eine Stufe = Zahl der Stapel. Nichts an der Wirkung ändert sich, nur die
Anzeige bekommt die Zahl:

- `State.traitOffer[i]`: `level` (Stufe NACH der Wahl = Stapel + 1), `currentLevel` (jetzt), `levelText`
  („Stufe 2 -> 3" mit `Traits.texts.levelUpText`, bzw. „Stufe 1" für einen neuen Trait).
- `State.traits[i]`: `level` (= Stapel), `levelText` („Stufe 3").
- `ChooseTrait`-Antwort: `level` (= Stapel nach der Wahl).

**Neu würfeln** (Robux, Produkt `TraitReroll`, 40 R$, Platzhalter-ID 0; `Traits.reroll`). Remote
`Rebirth.RerollTraits` (RemoteFunction, ohne Argument, 1/s):

- Ohne offenes Angebot: `{ ok = false, code = "noOffer" }`. `Traits.reroll.enabled = false`: `rerollDisabled`.
- Mit gespeichertem Guthaben (`extra.Shop.traitRerolls`, `Traits.reroll.useStored`): sofort neu gewürfelt,
  `{ ok = true, code = "rerolled", message = "Neue Auswahl!", usedCredit = true }`.
- Sonst `MonetizationService.requestPurchase(player, "TraitReroll")`: erster Druck `oddsRequired` mit `odds`
  (Chancen der Trait-Stufen, Roblox-Regel), zweiter Druck öffnet das Kauf-Fenster (`prompted`).
- Gutschrift (wartet nie): `RebirthService.rerollTraitOffer(player, false)` würfelt bis zu 3-mal, bis das Angebot
  anders ist, und speichert es im selben `Data.update`. Kein Angebot offen: Guthaben +1 (höchstens
  `Monetization.traitReroll.maxStock` = 5, darüber lehnt der Kauf vorher ab: `traitRerollFull`).
- State `traitReroll = { enabled, stored, storedText („Gespeichert: 2x Neu würfeln"), label „Neu würfeln", price,
  priceText „40 R$" }`.

**UI-Spezifikation (Trait-Wahl, Client-Neubau).** 3 Karten aus `traitOffer` (Seltenheitsfarbe `tier`, Name,
`text`, darunter `levelText`). Knopf je Karte „Wählen" → `ChooseTrait(index, id)`. Unter den Karten Knopf
`traitReroll.label` mit `priceText` (oder „gratis" + `storedText`, wenn `stored > 0`) → `RerollTraits`; bei
`oddsRequired` Chancen-Fenster, dann nochmal. Nach dem Neu-Würfeln kommt ein neuer `Rebirth.State` mit neuen
Karten. „Später" schliesst nur das Fenster.

## 7. Sicherheit

- Der Client schickt nur einen Index (1 … 3) und die ID, die er gesehen hat. Fremde IDs, falsche Indizes und
  veraltete Angebote lehnt der Server ab (`invalidChoice`). Neu würfeln nur über `RerollTraits` mit Robux-Kauf
  oder gespeichertem Guthaben (Welle E); das Würfeln selbst macht der Server (`Traits.rollOffer`).
- Das Angebot wird im selben Profil-Schritt wie der Rebirth gespeichert: Rejoin, Server-Wechsel oder Absturz
  ändern es nicht.
- Deckel (pro Trait und pro Wirkung) rechnet nur der Server; der Stapel wird nie über `Traits.maxStacks(id)` erhöht.
- `Traits.enabled = false` stoppt neue Angebote; gewählte Traits wirken weiter, Rebirth wartet nicht mehr.

## 8. Offen

- Matchmaking und Bot-Stärke kennen die Traits nicht (Kampf-Traits machen den Spieler etwas stärker als sein
  Stärkewert).
- Die „+X/s“-Zahlen einzelner Pets im Client zeigen den Pet-Münzen-Trait nicht; die Summe (Attribut) schon.
- `Lexicon` (Sammler) ist nicht im Angebot, bis es Lexikon-Belohnungen gibt.
- Studio-Tests: `STUDIO-TEST`-Marken in `RebirthService` (Später, Rejoin, Konsole), `TraitPick` (Handy),
  `Engine` (Kombo, Block, Heilung), `DrawService` (Pack-Rabatt).
