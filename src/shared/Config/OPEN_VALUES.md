# Offene Werte (Standardwerte, vom Designer änderbar)

Alle Werte stehen zentral in `src/shared/Config/`. Hier die Liste dessen, was im Prompt offen war
oder von Agent 1 als Standard gesetzt wurde.

## Laut Prompt "offen" (Standardwert gesetzt)

| Wert | Standard | Datei |
|---|---|---|
| Seltenheits-Chancen | Rest / 1 zu 5 / 20 / 50 / 5'000 / 3 Mio. / 150 Mio. (fast-paced 07.12.2026, vorher 2 / 10 / 100 / 5'000 / 300'000 / 300 Mio. / 3 Mrd. vom 06.12.2026; docs/balancing.md 15) | `Rarities.luau` (`oneIn`) |
| Varianten-Chancen | Gold 10, Shiny (id Diamond) 30, Rainbow 100, Shadow 400, Neon 1'500, Galaxy 6'000 (Reihenfolge 09.12.2026; vorher Gold 10 / Diamond 30 / Shadow 100 / Neon 400 / Galaxy 1'500 / Rainbow 6'000) | `Variants.luau` (`oneIn`) |
| Fusionskosten | nach Seltenheit des selteneren Elternteils: Gewöhnlich 25, Ungewöhnlich 50, Selten 100, Episch 200, Legendär 400, Mythisch 1'000, Secret 2'500 (fast-paced 07.12.2026, vorher fest 250); Event-Faktor `Lab.costMultiplier` 1 | `Economy.luau` (`fusionCostByRarity`, `getFusionCost`), `Lab.luau` (`getCost`) |
| Name der Zweitwährung | "Fossilien" | `Economy.luau` (`currency`) |
| XP pro Kampf | 120 pro Sieg, 40 pro Niederlage (je Team-Dino) | `Economy.luau` (`xpPerWin`, `xpPerLoss`) |
| XP-Kurve bis Level 999 | `floor(10 + 0.12 × n^1.34)` pro Level, bis Level 100 3'365 XP, gesamt 544'597 XP (fast-paced 07.12.2026, vorher `floor(25 + 0.15 × n^1.3)`, 4'990 / 540'702 XP) | `Leveling.luau` (`xpCurve`) |
| Boss-Raid Spielerzahl | 2 bis 4 | `Battle.luau` (`bossRaid`) |
| Boss-Raid Belohnung | 10 Fossilien, 120 XP je Dino, 60 Pass-XP, zählt für Glück, nicht für Serie (Fehler-Runde 07.12.2026, vorher 150 XP / 100 Pass-XP; Raid schlug 1v1, docs/balancing.md 13.4) | `Battle.luau` (`bossRaid.rewards`) |
| Hybrid-Namen | wie im Prompt (vorläufig, `displayName` pro Hybrid änderbar) | `Hybrids.luau` |

## Von Agent 1 gesetzt (im Prompt nicht festgelegt)

| Wert | Standard | Datei |
|---|---|---|
| Basisglück | 1.0 | `Luck.luau` (`baseLuck`) |
| Glück pro Sieg | +50, Deckel 1'500 = `Luck.capFor(0)`; pro Rebirth +375 (`capPerRebirth` 0.25, Rebirth-System 07.12.2026, vorher 1 als Haken); Siegglück und Begleiter-Glück × Rebirth-Faktor F = 1 + 0,5·r (fast-paced 07.12.2026, vorher +1 / Deckel 5'000) | `Luck.luau` (`luckPerWin`, `maxEarnedLuck`, `capPerRebirth`, `capFor`) |
| Glückstrank-Faktor | ×2 (30 Min. laut Prompt) | `Luck.luau` (`potion`) |
| Begleiter-Glück pro Seltenheit | **ENTFÄLLT seit Welle A 08.12.2026** (Pets geben nur Münzen; alle 0, siehe Abschnitt „Welle A: Pets“). Vorher: Common 1, Uncommon 2, Rare 5, Epic 15, Legendary 40, Mythic 150, Secret 500 (additiv, × Varianten-Faktor); Summe gedeckelt durch `Companions.maxLuckBonus` = 1'000 (Fehler-Runde 07.12.2026, vorher 10; Slot-Gamepässe brachten kein Glück) | `Luck.luau` (`companionLuck`), `Companions.luau` |
| Glück-Formel | Chance = Basis × Glück^Exponent, Exponent Uncommon 0.5 / Rare 0.6 / Epic 0.7 / Legendary 1 / Mythic 1 / Secret 1; Deckel je Seltenheit 0.30 / 0.25 / 0.05 / 0.007 / 0.01 / 0.001; Sicherung Nicht-Common-Summe 0.9 (fast-paced 07.12.2026, vorher Exponent 0.72 / 0.8 / 0.7, Deckel Epic 0.10 / Legendary 0.02 / Mythic 0.001 / Secret 0.0001) | `Luck.luau` (`rarityExponent`, `rarityMaxProbability`, `maxNonCommonShare`) |
| Inventar-Startgrösse | 100 Plätze (Fehler-Runde 07.12.2026, vorher 50; beim Dauerziehen alle 1,8 Min. voll). Bestehende Profile wachsen beim nächsten Beitritt | `Draw.luau` (`inventory.startSlots`), Ersatzwert `Data/DataConfig.luau`, `Types/Profile.luau` |
| Inventar-Erweiterung (Gamepass) | +150 Plätze (Fehler-Runde 07.12.2026, vorher +100; Sammlung von 174 passt erst mit 250). Nur bei von Roblox bestätigtem Besitz | `Draw.luau` (`inventory.gamepassExtraSlots`) |
| Server-Toleranz Zieh-Cooldown | 0.15 s | `Draw.luau` |
| Raritätswerte (Bestenliste) | 1 / 3 / 10 / 35 / 120 / 500 / 2'500 | `Rarities.luau` (`rarityScore`) |
| Grössenschilder | Rare GROSS, Epic RIESIG, Legendary GIGANTISCH, Mythic TITANISCH, Secret KOLOSSAL | `Rarities.luau` (`sizeLabel`) |
| Modell-Skalierung je Seltenheit | 1.0 / 1.15 / 1.35 / 1.6 / 2.0 / 2.6 / 3.3 | `Rarities.luau` (`modelScale`) |
| Spezial-Ladezeit je Seltenheit | 5 / 5 / 5.5 / 6 / 6.5 / 7 / 8 s | `Rarities.luau` |
| Kombo-Kreise je Seltenheit | 3 / 3 / 4 / 4 / 5 / 6 / 7 (Lebensdauer 1.4 bis 0.8 s, Fenster-Faktor 1.0 bis 0.7) | `Rarities.luau` |
| Server-Ansage ab | Legendär, Mythisch, Secret | `Rarities.luau` (`serverAnnouncement`) |
| Zweitwährung pro Sieg | **Welle A 08.12.2026: 100 (Niederlage 30)**, siehe Abschnitt „Welle A: Münzen-Wirtschaft“. Vorher 2 (Niederlage 0) | `Economy.luau` |
| Verkaufspreise | **Seit Welle A 08.12.2026 in Münzen** (`Economy.coins.sellPrice`, siehe Abschnitt „Welle A: Münzen-Wirtschaft“). Vorher in Fossilien: Common 0, Uncommon 0, Rare 0 ("freigeben": Platz frei, keine Fossilien), Epic 40, Legendary 200, Mythic 1'200, Secret 8'000; Varianten-Faktor 2 bis 60; Hybrid ×2; Mindestpreis 0 (Fehler-Runde 07.12.2026, vorher 1 / 3 / 10 und Mindestpreis 1; Verkauf brachte 99 % der Fossilien) | `Economy.luau` (`sellPrice`, `getSellPrice`) |
| Pack-Preise (Zweitwährung) | Klein 250 (3 Karten, Glück ×100), Gross 1'200 (5, ×400), Mega 5'000 (10, ×1'000) (fast-paced 07.12.2026, vorher 600 / 2'500 / 10'000; Glück-Faktoren seit Fehler-Runde 07.12.2026, vorher ×1.5 / ×2.5 / ×4). Offen: Pack-Karten liegen meist an den Deckeln (docs/balancing.md 15.4) | `Economy.luau` (`packs`), Texte `Packs.luau` |
| Modellwachstum | bis +60 % bei Level 999, Kurve ^0.5, Deckel ×1.6 | `Leveling.luau` (`modelGrowth`) |
| Fossilisieren-Bonus | +10 % Kampfwerte, +5 % Modellgrösse, Level wird nicht zurückgesetzt | `Leveling.luau` (`fossilize`) |
| Robux-Preise Gamepasses | Luck2x 499, Inventar 199, VIP 299, Triple 399, Auto 299, Fast 249, Begleiter 5/10/20: 99/249/499 | `Monetization.luau` |
| Robux-Preise Dev-Products | Glückstrank 49; Fossilien 1'500 für 49, 8'000 für 249, 20'000 für 499; Saison-Pass Premium 499 | `Monetization.luau` |
| Alle Gamepass-/Product-IDs | `0` (Platzhalter, echte IDs eintragen) | `Monetization.luau` |
| Saison-Pass | 50 Stufen, 56 Tage, XP pro Stufe 100 + 4 × (n-1) = 9'900 gesamt, 50 XP/Sieg, 15 XP/Niederlage (Fehler-Runde 07.12.2026, vorher 100 + 10 × (n-1) = 17'250; Gelegenheitsspieler kam nur bis Stufe 38) | `SeasonPass.luau` |
| Saison-Pass Belohnungen | Gratis: kleine Fossilien-Beträge alle 5 Stufen, 1 Trank, 1 Trophäe; Premium: 75 Fossilien je Stufe plus Tränke, Packs, Mega-Pack | `SeasonPass.luau` |
| Kampf: Normalangriff-Abstand | 1.8 s | `Battle.luau` |
| Kampf: Block-Zeitfenster | 0.35 s vor bis 0.10 s nach Einschlag, Toleranz 0.15 s | `Battle.luau` (`block`) |
| Kombo-Bewertung | Perfekt ±0.12 s (100 % Schaden), Gut ±0.30 s (65 %), Verpasst (25 %) | `Battle.luau` (`ratings`) |
| Super-Leiste | 100 Punkte; Perfekt +10, Gut +5; Super = 2.5× Spezial; bleibt nach K.O. erhalten | `Battle.luau` (`super`) |
| Freundeskampf-Belohnungen | keine (Schutz gegen Win-Trading) | `Battle.luau` (`modes`) |
| Matchmaking-Gewichte | Level ×1.0; Seltenheit 10 bis 1'500; Variante 0 bis 600; Hybrid +100 | `Matchmaking.luau` (`weights`) |
| Hybrid-Faktor im Stärkewert | pro Hybrid (Kampfwert / Median der Seltenheit)^(1/3) = 1,170–1,226; Ersatz 1,2 (fast-paced 07.12.2026, vorher fest 1,04) | `Data/Balance.luau` (`hybridStrengthFactor`, `HybridStrengthFactor`) |
| Bot-Team: Abweichung pro Slot | höchstens 3 % (neu fast-paced 07.12.2026) | `Matchmaking.luau` (`bot.maxSlotDeviation`) |
| Suchfenster | ±10 %, alle 5 s +10 %, max. ±60 % | `Matchmaking.luau` (`search`) |
| Bot | nach 20 s Wartezeit, Stärke ±5 %, 15 % Fehler pro Kreis, 35 % verpasster Block | `Matchmaking.luau` (`bot`) |
| Zeitspannen der Portale (Anzeigetext) | Trias 252-201, Jura 201-145, Kreide 145-66 Mio. Jahre, Eiszeit „vor ca. 66 Mio. Jahren bis vor wenigen Jahrhunderten“ | `Portals.luau` (`eraText`) |

## Von Agent 16 gesetzt (Kampfsystem, im Prompt nicht festgelegt)

Alle in `Battle.luau`, ausser wo anders vermerkt.

| Wert | Standard | Schlüssel |
|---|---|---|
| Server-Takt, Vorlauf, Pause nach K.O. | 0.1 s, 3 s, 1.5 s | `tickSeconds`, `startCountdownSeconds`, `koSwapSeconds` |
| Längster Simulationsschritt nach einem Server-Ruckler | 0.3 s | `maxStepSeconds` |
| Schadens-Streuung, globaler Schadensfaktor | ±5 %, ×1.0 | `damageVariance`, `damageScale` |
| Raserei und hartes Zeitlimit | ab 150 s +2 % Schaden pro Sekunde, Ende nach 300 s (mehr Rest-HP gewinnt) | `enrage`, `maxDurationSeconds` |
| Kombo-Muster | Vorlauf 0.4 s, Abstand 0.45–0.7 s, Einschlag 0.8 s nach dem letzten Kreis | `combo` |
| Block: Abstand zwischen Eingaben, Sperre nach Drücken ohne Vorwarnung | 0.6 s, 2 s | `block.cooldownSeconds`, `block.whiffLockSeconds` |
| Super: Vorlauf, automatisches Auslösen | 1.8 s, aus (Spieler löst selbst aus) | `super.windupSeconds`, `super.autoFireSeconds` |
| Netzwerk: Rückdatierung einer Eingabe, Zukunfts-Toleranz | höchstens 0.4 s, 0.05 s | `netcode` |
| Anfragen pro Sekunde | Tipp 12, Block 4, Super 2, Lobby 2, Abfrage 3 | `rateLimits` |
| Makro-Schutz | 12 Tipps, Streuung unter 6 ms = auffällig, dann 300 s lang höchstens "Gut"; 5 unmögliche Meldungen pro Kampf | `antiCheat` |
| Aufgeben / Verlassen | Verlierer bekommt nur die Niederlage, 20 s Sperre für die Suche | `forfeit` |
| Sieg durch Verlassen des Gegners | `false` (Fehler-Runde 07.12.2026, vorher `true`; Win-Trading mit Zweitkonto, docs/systeme/Sicherheit.md S2): Sieg zählt, Belohnung nur nach `forfeitReward`. `true` = immer volle Belohnung | `forfeitGivesFullReward` |
| Bedingung für Belohnung nach Aufgabe/AFK des Gegners | Kampf mindestens 20 s UND Sieger hat mindestens 1 Schaden gemacht (neu 07.12.2026) | `forfeitReward.minSeconds`, `forfeitReward.minDamage` |
| "Kein Tippen" zählt wie Aufgabe | weniger als 1 angenommene Eingabe (Tipp, Block, Super), wenn der Kampf mindestens 20 s lief (neu 07.12.2026) | `afk.minInputs`, `afk.minBattleSeconds` |
| Tagesgrenzen für belohnte Kämpfe (UTC-Tag) | 5 gegen denselben Spieler, 80 gegen Bots, 30 Boss-Raids; danach zählt das Ergebnis ohne Belohnung (neu 07.12.2026, Zähler `profile.battle.daily`) | `dailyLimits` |
| Abbruch beim Herunterfahren des Servers | keine Wertung (kein Sieg, keine Niederlage, keine Belohnung) | im Code (`BattleService`) |
| Speichern nach einem Kampf mit Belohnung | ja (im Hintergrund) | `saveAfterBattle` |
| ~~Test-Warteschlange (Platzhalter bis Agent 24)~~ | entfernt in der Fehler-Runde C (V4); Suche und Bots: `Matchmaking.luau` (`bot.waitSeconds`, `bot.skillMin`, `bot.skillMax`) | – |
| Bot-Team (Platzhalter bis Agent 24) | je Spieler-Dino ein zufälliger Dino derselben Seltenheit, gleiche Variante, Level ±5 % | im Code, Streuung aus `Matchmaking.luau` (`bot.strengthVariance`) |
| Bot-Kampf | zählt wie ein 1v1 (volle Belohnung, höchstens `dailyLimits.botBattles` pro Tag) | `modes.Ranked1v1` |
| Freundeskampf | Einladung an jeden Spieler auf demselben Server (keine Prüfung der Roblox-Freundschaft), 30 s gültig; nach Ablehnen/Ablauf/Zurückziehen 30 s Sperre für dasselbe Ziel (bis 07.12.2026 Konstante im `BattleService`); Einstellung "Kampf-Einladungen annehmen" im Profil unter `battleInvites` (fehlt = an) | `friendInvite.timeoutSeconds`, `friendInvite.repeatBlockSeconds`, `friendInvite.settingKey` |
| Boss-Raid | ein Warteraum pro Server, 10 s Countdown ab 2 Spielern, zufälliger Boss, Trost-XP 30 je Dino bei Niederlage | `bossRaid` |
| Team-Auswahl | gesperrt im Kampf und während eines Handels; die Reihenfolge im Team ist die Reihenfolge im Kampf | im Code (`BattleService`, Remote `SetTeam`) |
| Texte für Spieler (Fehlermeldungen) | Deutsch, Schlüssel = Fehlercode | `messages` |

## Modell-Überarbeitung und Seltenheiten (07.12.2026, Designer-Feedback)

| Wert | Standard | Schlüssel |
|---|---|---|
| Grösse pro Dino (später änderbar, ohne Modell-Neubau) | alle 1.0, Grenzen 0.25–4 | `ModelSizes.luau` (`perDino`, `default`, `min`, `max`) |
| ~~Fantasy-Dinos (Namenszusatz, z.B. Meteor-Rex)~~ | entfernt; seit Fehler-Runde C auch `Data/FantasyDinos.luau` und `fantasyDinoIds` (Event-Dinos über `Config/Limited.luau`) | – |
| Secret (echte Dinos) | Shonisaurus, Brachiosaurus, TyrannosaurusRex | `Data/DinoStats.luau` (`rarity`) |
| Mythisch (echte Dinos) | Dimetrodon, Stegosaurus, Allosaurus, Spinosaurus, Giganotosaurus, Mosasaurus | `Data/DinoStats.luau` |
| Neu Legendär / Episch | Postosuchus, Torvosaurus, Liopleurodon, Carcharodontosaurus, Dreadnoughtus / Herrerasaurus | `Data/DinoStats.luau` |

Offen dazu:
- ~~Spezial-Effektwerte (Dauer, Prozent) der 15 hochgestuften Dinos sind **nicht** auf die neue Stufe umgerechnet (nur `power` und Grundwerte).~~ Erledigt von Agent 36 (Welle 4): 10 Parameter nachskaliert, `tools/sim/audit.py` meldet keine Abweichung mehr. Siehe unten.
- Shonisaurus hat als Secret 4110 HP (über dem alten Secret-Bereich 2580–3450), weil die Tank-Vorlage hochgerechnet wurde. Agent 36: Kampfwert im Modell innerhalb der Secret-Streuung (wenig Angriff, viel HP), kein Ausreisser. Trotzdem im Kampftest prüfen.
- ~~Hybride mit T. rex bleiben Legendär (Hybride nie Mythisch/Secret).~~ Seit fast-paced 07.12.2026: Hybrid-Seltenheit = seltenerer Elternteil, auch Mythisch/Secret (Abschnitt unten).
- Modell-Grössen: Dreadnoughtus (base 1.5), Spinosaurus (1.25), Quetzalcoatlus (1.6) sind im Rezept grösser gebaut. Feinabstimmung im Spiel über `ModelSizes.perDino`.

## Eiszeit-Portal (07.12.2026, Designer-Auftrag)

| Wert | Standard | Schlüssel |
|---|---|---|
| 4. Portal | `Eiszeit`, Anzeige „Eiszeit-Portal“, Zeitalter „Känozoikum“, 23 Tiere | `Portals.luau`, `Portals.order` |
| Kosten des Eiszeit-Portals | wie alle Portale: Ziehen gratis mit Cooldown, keine Freischaltung. Es gibt keine Preise pro Portal; Packs (`Economy.packs`) gelten für jedes Portal (Portalwahl) | `Draw.luau`, `Economy.luau` |
| Packs ohne Portalwahl / Gratis-Packs (Saison-Pass) | zufällig aus allen 4 Portalen, also auch Eiszeit | `Packs.luau` (`defaultPortals`) |
| Seltenheiten Eiszeit (Vorschlag Designer, so umgesetzt) | Secret Megalodon; Mythisch Titanoboa, Mammoth; Legendär Paraceratherium, Sabertooth, Basilosaurus; Episch Argentavis, DireBear, Megatherium, Gigantopithecus; Selten WoollyRhino, Megaloceros, Direwolf, Thylacoleo, Andrewsarchus; Ungewöhnlich Doedicurus, Daeodon, Megalania, Chalicotherium; Gewöhnlich Dodo, Castoroides, Procoptodon, Kairuku | `Data/DinoStats.luau` (`rarity`) |
| Beelzebufo | Kreide-Portal, Selten | `Portals.luau`, `Data/DinoStats.luau` |
| Rollen und Spezials der 24 Tiere | siehe `docs/balancing.md` 4a | `Data/DinoStats.luau` |
| Anzeigenamen | deutscher Name, wo der Designer einen genannt hat (Wollmammut, Kurznasenbär, Riesenfaultier, Wollnashorn, Riesenhirsch, Schreckenswolf, Beutellöwe, Riesengürteltier, Höllenschwein, Riesenbiber, Riesenkänguru, Riesenpinguin, Riesenfrosch), sonst wissenschaftlich | `Dinos.luau` (`displayName`) |
| Zeitalter-Tag | `Eiszeit` für alle 23 (auch Tiere, die vor der Eiszeit lebten); Beelzebufo `Kreide` | `Data/DinoStats.luau` (`tags`) |
| Daten-Gruppen (bodyPlan) | neu `Mammal` (16) und `Bird` (3); Megalodon/Basilosaurus `MarineReptile`; Titanoboa/Megalania/Beelzebufo `Other` | `Data/DinoStats.luau` (`bodyPlan`) |
| Modellgrösse | Standard 1.0 (keine Einträge) | `ModelSizes.luau` (`perDino`) |

Offen dazu:
- Bis die Modelle der 24 Tiere in `ModelData` liegen, baut `DinoBuilder` den Platzhalter (`fallbackId`, T. rex).
- Lexikon: Die Eiszeit-Kategorie steht nach Kreide, dadurch verschieben sich die Katalog-Indizes der Hybride. Der Spielstand speichert IDs, nicht Indizes; nur ein Client-Zwischenspeicher des Katalogs (`Catalog.FORMAT_VERSION`) müsste neu geholt werden.
- Megalodon hat Angriff 215, einen Punkt über dem bisherigen Secret-Bereich (Streuung), Kampfwert wie T. rex. Agent 36: geprüft, kein Ausreisser, bleibt.

## Balancing-Review und Simulation (Agent 36, Welle 4)

Begründungen und Zahlen: `docs/balancing.md` Abschnitt 13 (Review) und 14 (Fortschritts-Simulation).
Simulation neu erzeugen: `python -I tools/sim/progression.py --write-doc`. Kampfwerte prüfen: `python -I tools/sim/audit.py`.

Geändert:

| Wert | vorher | jetzt | Datei |
|---|---|---|---|
| Spezial-Parameter der hochgestuften Dinos (Formel je Seltenheitsstufe) | Shonisaurus/Brachiosaurus Stun 1.4 s, T. rex ArmorPierce 0.55, Dimetrodon Buff 0.29, Stegosaurus Bleed 6 s, Allosaurus ArmorPierce 0.55, Liopleurodon ArmorPierce 0.5, Carcharodontosaurus Bleed 5.5 s, Dreadnoughtus Buff 0.29, Herrerasaurus Bleed 5 s | 1.6 / 1.6 / 0.65 / 0.35 / 6.5 / 0.6 / 0.55 / 6 / 0.32 / 5.5 | `Data/DinoStats.luau` |
| Dreadnokylus (Hybrid aus Dreadnoughtus + Ankylosaurus) | Episch, HP 2400 / A 111 / V 142 / T 93, power 2.7, Shield 0.44 | Legendär, 2790 / 122 / 156 / 96, power 3.0, Shield 0.47 | `Data/HybridStats.luau` |

Offen (Designer-Entscheid, nur empfohlen, nicht geändert):

| Wert | jetzt | Empfehlung | Grund (Kurzform) |
|---|---|---|---|
| ~~Hybride mit Mythisch-/Secret-Elternteil~~ | erledigt fast-paced 07.12.2026 | Hybrid-Seltenheit = seltenerer Elternteil, ×1,165 auf HP/A/V | – |
| Verkaufspreis Episch (`Economy.sellPrice.Epic`) | 40 | etwa 10, oder bewusst so lassen | Episch-Doppelte bringen seit 07.12.2026 97 % der Fossilien (docs/balancing.md 13.4) |
| ~~Pack-Preise (`Economy.packs`)~~ | erledigt fast-paced 07.12.2026: 250 / 1'200 / 5'000 | – | – |

Umgesetzt in der Fehler-Runde Teil A (07.12.2026, Details und Gründe in `docs/balancing.md` 13.4):

| Wert | vorher | jetzt | Datei |
|---|---|---|---|
| Begleiter-Glück-Deckel | 10 | 1'000 | `Companions.luau` (`maxLuckBonus`) |
| Verkaufspreise Gewöhnlich / Ungewöhnlich / Selten, Mindestpreis | 1 / 3 / 10, Mindestpreis 1 | 0 / 0 / 0, Mindestpreis 0 | `Economy.luau` (`sellPrice`, `getSellPrice`) |
| Pack-Glück | ×1.5 / ×2.5 / ×4 | ×100 / ×400 / ×1'000 | `Economy.luau` (`packs`) |
| Kampfwert pro Level | 0.02 | 0.005 | `Data/Balance.luau` (`Level.perLevel`) |
| Saison-Pass XP-Zuwachs pro Stufe | 10 | 4 | `SeasonPass.luau` (`xpPerTier.growth`) |
| Boss-Raid XP je Dino / Pass-XP | 150 / 100 | 120 / 60 | `Battle.luau` (`bossRaid.rewards`) |
| Inventar Start / Gamepass | 50 / +100 | 100 / +150 | `Draw.luau` (`inventory`) |
| Lexikon-Plätze pro Hybrid | 7 (1218 gesamt) | 1 (918 gesamt) | `LexiconService/Catalog.luau` (Logik, kein Config-Wert) |
| Sieg durch Aufgabe | volle Belohnung | Belohnung nur nach 20 s und Schaden | `Battle.luau` (`forfeitGivesFullReward`, `forfeitReward`) |
| "Kein Tippen" | – | zählt wie Aufgabe | `Battle.luau` (`afk`) |
| Tagesgrenzen | – | 5 pro Gegner, 80 Bot, 30 Raid | `Battle.luau` (`dailyLimits`) |
| Einladungs-Sperre | 30 s (Konstante im Dienst) | 30 s | `Battle.luau` (`friendInvite.repeatBlockSeconds`) |
| Gegenprüfung nach Gamepass-Kauf | – | nach 3, 15, 60, 180 s | `Monetization.luau` (`ownershipCheck.purchaseVerifyDelays`) |
| Tutorial-Hinweis im Kampf (DisplayOrder) | 35 | 34 (Kampf-Ebenen jetzt 30 / 32 / 35) | `Tutorial.luau` (`ui.battleTipDisplayOrder`) |

Befunde im Logik-Code aus Welle 4 (Lexikon-Plätze der Hybride, Mindestpreis 1 in `Economy.getSellPrice`): behoben am 07.12.2026.

## Fast-paced (Designer-Entscheid 07.12.2026)

Begründungen, Ziel-Kurve und Simulation: `docs/balancing.md` Abschnitt 15 (Simulation in Abschnitt 14, Haupttyp
„Kurz, 30 Min./Tag"). Nichts in Studio getestet.

| Wert | vorher | jetzt | Datei |
|---|---|---|---|
| Seltenheits-Chancen Ungewöhnlich / Selten / Episch / Legendär / Mythisch / Secret | 10 / 100 / 5'000 / 300'000 / 300 Mio. / 3 Mrd. | 5 / 20 / 50 / 5'000 / 3 Mio. / 150 Mio. | `Rarities.luau` (`oneIn`) |
| Glück-Exponent Legendär / Mythisch / Secret | 0.72 / 0.8 / 0.7 | 1 / 1 / 1 | `Luck.luau` (`rarityExponent`) |
| Chancen-Deckel Episch / Legendär / Mythisch / Secret | 0.10 / 0.02 / 0.001 / 0.0001 | 0.05 / 0.007 / 0.01 / 0.001 | `Luck.luau` (`rarityMaxProbability`) |
| Glück pro Sieg | 1 | 50 | `Luck.luau` (`luckPerWin`) |
| Deckel erspieltes Glück (0 Rebirths) | 5'000 | 1'500, gelesen über `Luck.capFor(rebirths)` | `Luck.luau` (`maxEarnedLuck`, `capFor`) |
| Deckel-Zuwachs pro Rebirth | – | 0.25 × maxEarnedLuck = +375 (Rebirth-System 07.12.2026, vorher Haken 1; mit 0,25 sinken die Siege bis zum Deckel von 30 auf 20 (Grenzwert 15), mit 1 stiegen sie auf 40–60) | `Luck.luau` (`capPerRebirth`) |
| Varianten-Chancen | 25 / 100 / 400 / 1'500 / 6'000 / 25'000 | 10 / 30 / 100 / 400 / 1'500 / 6'000 | `Variants.luau` (`oneIn`) |
| XP-Kurve | base 25, growth 0.15, exponent 1.3 | base 10, growth 0.12, exponent 1.34 | `Leveling.luau` (`xpCurve`) |
| Pack-Preise Klein / Gross / Mega | 600 / 2'500 / 10'000 | 250 / 1'200 / 5'000 | `Economy.luau` (`packs`) |
| Fusionskosten | 250 (fest, `fusionCost`) | 25 / 50 / 100 / 200 / 400 / 1'000 / 2'500 nach dem selteneren Elternteil (`fusionCostByRarity`) | `Economy.luau`, `Lab.luau` (`getCost(rarityA, rarityB)`) |
| Spielzeit-Belohnungen (neu) | – | 3 Min. Seltener Dino, 5 Min. Glückstrank 30 Min., 10 Min. Epischer Dino, 15 Min. 100 Fossilien, 20 Min. 2× Glück 15 Min., 25 Min. 300 Fossilien, 30 Min. Legendärer Dino; AFK ab 300 s; Reset pro UTC-Tag; Briefkasten höchstens 50 | `PlaytimeRewards.luau` |
| Hybrid-Seltenheit | seltenerer Elternteil, höchstens Legendär | seltenerer Elternteil (auch Mythisch/Secret) | `Data/HybridStats.luau` |
| Hybrid-Werte | Vorlage | Vorlage × 1.165 auf HP/A/V (Faktor gegen stärkeren Elternteil ×1,56–1,85) | `Data/Balance.luau` (`HybridStatFactor`) |
| Hybrid-Faktor im Stärkewert | fest 1.04 | pro Hybrid 1,170–1,226, Ersatz 1.2 | `Data/Balance.luau` (`hybridStrengthFactor`, `HybridStrengthFactor`) |
| Bot-Team Abweichung pro Slot | – | 0.03 | `Matchmaking.luau` (`bot.maxSlotDeviation`) |

Unverändert: Verkaufspreise, Fossilien/XP pro Kampf, Serien-Glück, Trank, Begleiter, Pack-Glück-Faktoren.

Offen (Designer-Entscheid, Details `docs/balancing.md` 15.4):

| Wert | jetzt | Frage |
|---|---|---|
| Pack-Karten an den Deckeln | Klein ist pro Fossil am besten (83 / 240 / 500 pro Karte) | so lassen, mehr Karten im Mega-Pack oder eigener Pack-Deckel? |
| Server-Ansage Legendär (`Rarities.serverAnnouncement`) | an | bei ca. 8 Legendären pro Stunde und Spieler eventuell erst ab Mythisch |
| ~~Fossilien-Überschuss~~ | ~~Kurz Tag 90 rund 91'000 ohne Käufe~~ | Gelöst durch den Rebirth-Preis: Kurz Tag 90 rund 1'550 mit Rebirths (Abschnitt unten) |

## Rebirth und Welten (Designer-Entscheid 07.12.2026)

Begründungen und Simulation: `docs/balancing.md` Abschnitt 16, Regeln: `docs/systeme/Rebirth.md`. Nichts in Studio getestet.

**Überholt durch „Mega fast-paced“ (08.12.2026, Abschnitt am Ende):** Welten-Schwellen, Rebirth-Preis, Rebirth-Faktor,
Glück-Deckel, Bedingungen und Bestätigung. Die Tabelle hier zeigt den Stand vom 07.12.2026.

| Wert | Standard | Schlüssel |
|---|---|---|
| Welten-Reihenfolge | Trias, Jura, Kreide, Eiszeit (nacheinander; Start Trias) | `Worlds.luau` (`order`, `startWorld`) |
| Welten-Schwellen (Welten-Glück) | Jura 150, Kreide 550, Eiszeit 1'100. Sim Kurz: Jura nach 16 Min. (Tag 1), Kreide Tag 3, Eiszeit Tag 6 | `Worlds.luau` (`thresholds`) |
| Welten-Glück | permanent = (1 + Siegglück (gedeckelt) + Begleiter-Glück) × F (Shop-Ausbau 08.12.2026; vorher nur Begleiter × F); ohne Serie, Gamepass, Trank, Max-Glück, Server-Glück, Event | `Worlds.luau` (`countTemporaryBoosts` false), `Luck.compute(...).permanent` |
| Prüf-Intervall Freischaltung | 10 s (zusätzlich bei jeder Profil-Änderung, entprellt 0,2 s) | `Worlds.luau` (`checkIntervalSeconds`) |
| Rebirth-Bedingungen | Eiszeit offen, Siegglück am Deckel `Luck.capFor(r)`, Preis in Fossilien | `Rebirth.luau` (`requiredWorld`), `Luck.isCapReached` |
| Rebirth-Preis | 5'000 × (1 + 0,1·r), gerundet auf 500: 5'000 / 5'500 / 6'000 / … (r = bisherige Rebirths) | `Rebirth.luau` (`price`) |
| Rebirth-Faktor | F = 1 + 0,5·r: Tempo der Siege bis zum Deckel und (Shop-Ausbau 08.12.2026) Faktor im Produkt von `Luck.compute` | `Rebirth.luau` (`luckFactorPerRebirth`) |
| Glück-Deckel | 1'500 × (1 + 0,25·r) | `Luck.luau` (`capPerRebirth`) |
| Höchstzahl Rebirths | 999 | `Rebirth.luau` (`maxCount`), `Data/DataConfig.luau` (`MaxRebirths`) |
| Trophäen | `Rebirth_<n>` für 1–10, 15, 20, 25, 30, 40, 50, 75, 100, 150, 200, 250, 500, 999 (Stufe 1 „Wiedergeboren“) | `Rebirth.luau` (`trophyCounts`) |
| Bestätigung | Halten 2 s, Token 30 s gültig, Sperre nach Rebirth 5 s | `Rebirth.luau` (`confirm`) |
| Bestenliste | „Meiste Rebirths“ (`DinoLB_Rebirths_v1`) | `Leaderboards.luau` |

Offen dazu:
- Handel ist nicht nach Welten gesperrt: ein Spieler kann einen Eiszeit-Dino vor dem Öffnen der Eiszeit eintauschen.
- Bot-Gegner im Kampf nutzen weiter alle Welten.
- Die Bestenliste „Sammlung“ fällt nach einem Rebirth (Dinos weg); Lexikon bleibt.
- Secret in einem Kurz-Durchgang praktisch nie (Sim); erstes Secret insgesamt rund 33 Spielstunden.

## Shop-Ausbau mit Robux (Designer-Entscheid 07.12.2026, gebaut 08.12.2026)

Alle Preise sind **Platzhalter** (Roblox-übliche Stufen), alle IDs 0. Eintragen in `Monetization.luau`
(`local gamepasses` / `local products`, Felder `id` und `priceRobux`). Übersicht: `docs/systeme/Monetization.md` 11.1.

| Wert | Standard | Schlüssel |
|---|---|---|
| Glück-Stapelung | multiplikativ: Grundglück (Basis + Siege + Begleiter) × Serie × Rebirth × Pass × Gratis-Boost × Trank × Max-Glück × Server × Event; von derselben Art zählt die höchste Stufe | `Luck.luau` (`stacking.order`) |
| Deckel pro Faktor | Pass 3, Gratis-Boost 2, Trank 10, Max-Glück 2, Server 5, Event 10; Produkt-Deckel aus (0) | `Luck.luau` (`stacking.caps`, `stacking.maxBoostProduct`) |
| Glück-Pässe | 2× Glück ×2 (499 R$), 3× Glück ×3 (999 R$), höchster zählt | `Luck.luau` (`gamepassMultipliers`), `Monetization.luau` |
| Gratis-Boost "2× Glück" | eigener Faktor ×2, stapelt mit dem Pass | `Luck.luau` (`playtimeBoostMultiplier`) |
| Trank-Stufen | ×2 (`LuckPotion`), ×5 (`LuckPotionX5`), ×10 (`LuckPotionX10`); 15 Min. für 25 / 99 / 249 R$, ×2 30 Min. 49 R$ | `Luck.luau` (`potionTiers`), `Monetization.luau` (`grant.seconds`) |
| Max-Glück | Sieg-Glück = Deckel der Stufe, dazu ×2; 10 Min. für 399 R$ | `Luck.luau` (`maxLuck`), Produkt `MaxLuck10` |
| Server-Glück | ×2 (499 R$) / ×5 (1'999 R$), je 15 Min. für alle im Server; Kauf nur bis 60 Min. Restzeit, hart max. 120 Min. | `Monetization.luau` (`serverLuck`) |
| Meteor-Nuke | 4'999 R$; Abklingzeit 600 s pro Server ab Einschlag, Fall 3 s, Versteinerung 25 s, Käufer Max-Glück 600 s + Trophäe `MeteorNuke`, alle anderen ×2 für 300 s, Schlange max. 3, Einschlag LobbySpawn + (0, 0, 24) | `Monetization.luau` (`meteorNuke`), Studio-Test `studioTest.nukeCooldownSeconds` 30 |
| Fossilien-Pakete | 1'500 / 8'000 / 20'000 / 45'000 / 100'000 für 49 / 249 / 499 / 999 / 1'999 R$ | `Monetization.luau` (`currencyAmount`) |
| Doppelte Fossilien / XP | ×2 auf Kampf-Fossilien und Verkauf / Dino-XP aus Kämpfen; 349 / 299 R$ | `Monetization.luau` (`passEffects`) |
| Spielzeit-Belohnungen ×2 | jede Belohnung doppelt (2 Dinos, doppelte Zeit und Fossilien); 249 R$ | `Monetization.luau` (`passEffects.PlaytimeDouble`) |
| Rebirth −50 % | Fossilien-Preis × 0,5; 399 R$ | `Monetization.luau` (`passEffects.RebirthDiscount`) |
| Rebirth ohne Fossilien | nächster Rebirth kostet 0 Fossilien (Bedingungen bleiben), Vorrat höchstens 10; 299 R$ | `Monetization.luau` (`rebirthSkip.maxStock`) |
| Neue Gamepässe | wirken erst nach Roblox-Bestätigung | `needsConfirmation` |
| Anzeige | Reiter Gamepässe / Tränke & Boosts / Fossilien / Server (+ Packs), Boost-Leiste DisplayOrder 14, Banner 40 (6 s), Meteor 41, ruhig im Kampf | `Monetization.luau` (`ui`) |
| Sound-Plätze | `shopOpen`, `serverLuckAnnounce`, `meteorFall`, `meteorImpact`, `dinoPetrify`, `dinoRevive`, `boostStart`, `boostEnd` (leer) | `Sounds.luau` |

Offen dazu:
- Pack-Bündel nicht gebaut (Gratis-Pack wartet und darf nicht in `ProcessReceipt` laufen).
- Rebirth-Faktor F wirkt vor dem Deckel zweimal (Tempo in `getEarnedLuck` und Faktor im Produkt). Entscheid beim
  Umstellen von F (geplant 1,5^r).
- `PolicyService` (Länder ohne Paid Random Items) ist nicht eingebaut.

## Mega fast-paced (Designer-Vorgabe 08.12.2026)

Begründungen und Simulation: `docs/balancing.md` Abschnitt 17, Regeln: `docs/systeme/Rebirth.md`. Nichts in Studio
getestet. Werte alt -> neu:

| Wert | Alt | Neu | Wo |
|---|---|---|---|
| Rebirth-Faktor F | 1 + 0,5·r (auch Tempo der Siege, wirkte doppelt) | 1,25^r, wirkt genau einmal (Faktor im Produkt) | `Rebirth.luau` (`luckFactorPerRebirth` 0.25) |
| Glück-Deckel | 1'500 × (1 + 0,25·r) | 1'500 × min(1,2^r, 5): 1'500 / 1'800 / 2'160 … ab r = 9 7'500 | `Luck.luau` (`capPerRebirth` 0.2, `capMaxFactor` 5) |
| Glück pro Sieg | 50 × F | 250 (ohne F) | `Luck.luau` (`luckPerWin`) |
| Glück pro Zug | – | 10 pro Zug am Portal (Packs nicht, Triple Open zählt einmal) | `Luck.luau` (`luckPerDraw`) |
| Welten | 4 Welten, Schwellen 150 / 550 / 1'100 | 12 Etappen (4 × I/II/III), Schwelle = Anteil × Deckel(r) × F(r): Anteile 0 / 0,06 / 0,12 / 0,2 / 0,28 / 0,36 / 0,45 / 0,55 / 0,65 / 0,76 / 0,86 / 0,95 (r = 0: Trias II 90 … Eiszeit III 1'400) | `Worlds.luau` (`stages[].share`) |
| Etappen-Bonus | – | I ×1, II ×1,1, III ×1,25 (Kampfwert; Werte × Bonus^(1/3)) | `Worlds.luau` (`stageBonus`) |
| Rebirth-Bedingung Welt | Eiszeit offen | Eiszeit III offen | `Rebirth.luau` (`requiredWorld`) |
| Rebirth-Preis | 5'000 × (1 + 0,1·r) | 150 × (1 + 0,3·r) × 1,08^r, auf 10: 150 / 210 / 280 / 360 / 450 / 550 / 670 … r = 10: 1'300 | `Rebirth.luau` (`price`) |
| Bestätigung | Halten 2 s, Token 30 s | ein Druck (`holdSeconds` 0), Remote `Request`; Sperre 5 s, Rate-Limit 1/s | `Rebirth.luau` (`confirm`) |
| Secret-Deckel pro Karte | 0,001 (1 zu 1'000) | 0,00025 (1 zu 4'000) | `Luck.luau` (`rarityMaxProbability`) |
| Prüf-Intervall Etappen | 10 s | 5 s | `Worlds.luau` (`checkIntervalSeconds`) |
| Gratis-Dinos beim Rebirth | gingen verloren | kommen einmal zurück in den Briefkasten (höchstens 100 gemerkt) | `RebirthService`, `Data/DataConfig.luau` (`MaxRebirthGifts`) |

Ergebnis (Sim, Kurz 30 Min./Tag, ohne Käufe): Jura I nach 3 Min., Kreide I 6, Eiszeit I 9, Eiszeit III 12,
1. Rebirth 15 Min., Durchgänge 16 / 19 / 22 / 27 / 32 / 38 / 45 / 54 / 63 Min.; nach 1 Std. 3 Rebirths,
4 Legendär gezogen (+3 geschenkt), Mythisch zu ~51 %; erstes Secret nach ~7,8 Std. (Normal ~8,9, Hardcore ~9,3).

Offen dazu:
- Spielzeit-Belohnungen unverändert (3 / 5 / 10 / 15 / 20 / 25 / 30 Min.); die 100 Fossilien nach 15 Min. bezahlen den
  1. Rebirth. Vielspieler (Normal/Hardcore) bekommen sie nur in der ersten halben Stunde pro Tag, ihre Durchgänge 3–5
  hängen darum etwas am Preis (25–32 Min. statt 19–27).
- Durchgang 3 (Kurz 19 Min.) liegt knapp unter der Vorgabe 20–25 Min.; mit `capPerRebirth` 0.25 würde er 20 Min.,
  die späteren Abstände aber sprunghafter (+10 Min.).
- F wächst ohne Deckel (×86 nach 20 Rebirths); begrenzt wird über die Seltenheits-Deckel (`rarityMaxProbability`)
  und `maxTotalLuck`. Mythisch-Deckel (1 zu 100) blieb, er liegt über dem Legendär-Deckel (1 zu 143).
- Handel und Bot-Teams sind nicht nach Etappen gesperrt.


## Welle A: Pets (Designer-Entscheid 08.12.2026, Agent A2)

Die ausgerüsteten Dinos heissen „Pets“ (vorher Begleiter) und geben nur Münzen. Begründungen: `docs/balancing.md`
18.6–18.9, Regeln: `docs/systeme/Companions.md` 5 und 5a. Nichts in Studio getestet. Werte alt -> neu:

| Wert | Alt | Neu | Wo |
|---|---|---|---|
| Begleiter-Glück | Common 1 … Secret 500, × Variante, Deckel 1'000 | entfällt (alle 0, `compute` ignoriert es) | `Luck.luau` (`companionLuck`, `maxCompanionLuck` 0), `Companions.luau` (`maxLuckBonus` 0) |
| Pet-Münzen pro Sekunde (Level 1) | – | Gewöhnlich 0,5 / Ungewöhnlich 1 / Selten 2,5 / Episch 6 / Legendär 25 / Mythisch 250 / Secret 2'500 | `Economy.luau` (`coins.petIncome.baseByRarity`) |
| Level-Faktor | – | +2 % je Level, höchstens ×25 | `petIncome.perLevel`, `maxLevelFactor` |
| Varianten-Faktor | – | Gold 1,5 / Shiny (Diamond) 2 / Rainbow 3 / Shadow 5 / Neon 8 / Galaxy 12 | `petIncome.variantMultiplier` |
| Hybrid-Faktor | – | ×2 | `petIncome.hybridMultiplier` |
| Gutschrift | – | alle 5 s, höchstens 15 s auf einmal, Summe höchstens 10 Mio./s, nur nicht AFK | `petIncome.tickSeconds`, `maxElapsedSeconds`, `maxPerSecond` |
| Offline | – | ~~nichts (`offlineCap` 0)~~ Welle D (Designer-Entscheid 08.12.2026): Rate × min(Offline-Zeit, 1 Std.), Abschnitt „Welle D“ | `petIncome.offline*` |
| Pet-Plätze aus Rebirths | – | ab Rebirth 10 +1 (auch zum Pass dazu), höchstens 20 | `Companions.luau` (`rebirthBonusSlots`, `maxSlots`) |
| Anzeige | – | Schild „+X Münzen/s“ über eigenen Pets (bis 60 Studs), schwebende „+N“ (höchstens 6 pro Gutschrift, 1,4 s) | `Companions.luau` (`visual.income`) |
| Gamepass-Texte | „5/10/20 Begleiter-Slots“ | „5/10/20 Pet-Plätze“, „… Jedes Pet bringt dir Münzen pro Sekunde.“ | `Monetization.luau` |

Offen dazu:
- Pass 20 + Rebirth 10 bleibt 20 Plätze (`DataConfig.MaxCompanionSlots` = 20, A1). Für 21: Grenze in Data und
  `Companions.maxSlots` erhöhen.
- AFK-Erkennung hängt an `PlaytimeService` (`PlaytimeService.isAfk(player)`, von A1 ergänzt 08.12.2026). Ohne Dienst gilt der Spieler als aktiv.
- Verhältnis Pets zu Kampf-Münzen nach der Simulation von A1 nachstellen (Hebel: `baseByRarity`).

## Welle A: Münzen-Wirtschaft (Designer-Entscheid 08.12.2026, Agent A1)

Neue Hauptwährung „Münzen“; Fossilien bleiben für Labor, Rebirth und Sonderpacks. Begründungen und Simulation:
`docs/balancing.md` 18.1–18.5. Nichts in Studio getestet. Werte alt -> neu:

| Wert | Alt | Neu | Wo |
|---|---|---|---|
| Verkaufspreise | Fossilien: 0 / 0 / 0 / 40 / 200 / 1'200 / 8'000 | Münzen: Gewöhnlich 5 / Ungewöhnlich 20 / Selten 80 / Episch 300 / Legendär 2'500 / Mythisch 50'000 / Secret 1'000'000; Variante ×2 bis ×60 (wie vorher), Hybrid ×2 | `Economy.luau` (`coins.sellPrice`, `coins.variantMultiplier`, `coins.hybridMultiplier`, `getSellPrice`) |
| Münzen pro Kampf | – | Sieg 2'000 / Niederlage 500 / Raid gewonnen 5'000 / Raid verloren 1'000, mindestens 180 / 45 / 450 / 90 s Pet-Einkommen | `Economy.luau` (`coins.battleReward`, `coins.battlePetSeconds`, `getBattleCoins`) |
| Münzen-Event-Faktor | – | 1 (aus), wirkt auf Verkauf und Kampf; Kampf zusätzlich `eventRewardMultipliers.coins` | `Economy.luau` (`coins.eventMultiplier`), `Battle.luau` |
| Fossilien pro Kampf | 2 / 0 | 100 / 30 (ersetzen die Verkaufs-Fossilien) | `Economy.luau` (`currencyPerWin`, `currencyPerLoss`) |
| Glück pro Sieg | 250 | 1'000 | `Luck.luau` (`luckPerWin`) |
| Auto-Ziehen gratis | nur Gamepass | nach 60 Min. aktiver Spielzeit (über alle Tage) für immer, Profil-Flag `unlocks.AutoOpen`, bleibt beim Rebirth | `PlaytimeRewards.luau` (`milestones`) |
| Rebirth | Münzen gab es nicht | setzt Münzen auf 0, Fossilien bleiben | `Data/ProfileOps.luau` (`rebirth`), Texte `Rebirth.luau` |
| Münzen-Obergrenze | – | 1e15, Freischaltungen höchstens 32 | `Data/DataConfig.luau` (`MaxCoins`, `MaxUnlocks`) |

Ergebnis (Sim, Kurz 30 Min./Tag, ohne Käufe): Jura I nach 2 Min., Kreide I 4, Eiszeit I 6, Eiszeit III 8, Glück-Deckel
nach 8 Min.; 1. Rebirth 12 Min., Durchgänge 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44 Min.; Münzen pro Minute nach
1 Std. Kampf 2'233 / Verkauf 316 / Pets 5'955.

Offen dazu:
- Keine Münzen-Senke in Welle A (Packs für Münzen: Welle B, erledigt, Abschnitt „Welle B: Packs“).
- `luckPerWin` 1'000 öffnet Etappen in Sprüngen (ein Sieg = 2/3 des Deckels bei r = 0); Alternative 500–700.
- Gamepass „Doppelte Fossilien“ wirkt nur noch auf Kampf-Fossilien.
- Pet-Werte (A2) nicht geändert: die Kopplung `battlePetSeconds` hält Kampf-Münzen und Pets im Verhältnis.

## Welle B: Packs (Designer-Entscheid 08.12.2026, Agent B1)

Begründung und Sim `docs/balancing.md` 19, UI-Spec `docs/systeme/Draw.md` 6.

| Wert | Standard | Datei |
|---|---|---|
| Münzen-Packs Preis | Stufe 1–7: 7'500 / 40'000 / 150'000 / 500'000 / 2 Mio. / 4 Mio. / 12 Mio. Münzen (Stufe 6/7 Welle C, vorher 6 / 20 Mio.) | `Economy.luau` (`packs`, `priceCoins`) |
| Münzen-Packs Karten | 3 / 4 / 5 / 6 / 8 / 10 / 12 | `Economy.luau` (`cardCount`) |
| Münzen-Packs Glück | ×3 / 5 / 8 / 12 / 20 / 30 / 50 | `Economy.luau` (`luckMultiplier`) |
| Münzen-Packs Deckel | ×1 / 1 / 1,5 / 2 / 3 / 4 / 5 für Legendär, Mythisch, Secret | `Economy.luau` (`capMultiplier`, `packCapRarities`) |
| Münzen-Packs Pool | bis Trias III / Jura II / Kreide I / Kreide III / Eiszeit I / Eiszeit II / Eiszeit III (kumulativ ab Trias I) | `Economy.luau` (`maxStage`) |
| Etappen-Sperre für Münzen-Packs | aus: Packs sind die Abkürzung | `Packs.luau` (`requireStageUnlocked`) |
| Spezial-Packs (Fossilien) | 250 / 1'200 / 5'000, 3 / 5 / 10 Karten, Glück ×100 / 400 / 1'000 (unverändert), neu Deckel ×2 / 3 / 5; Etappe wählbar (nur offene) | `Economy.luau` |
| Kauf-Abstand | 1,5 s (unverändert) | `Packs.luau` (`purchaseCooldownSeconds`) |
| `stats.packsOpened` | +1 je geöffnetem Pack, auch geschenkte | `DrawService` (`performPackOpen`) |
| Sim-Kaufregel (nur Sim) | Ziel-Stufe = teuerste bis 25 % der Einnahmen des letzten Durchgangs, höchstens 6 Packs pro Min. | `tools/sim/progression.py` (`ASSUMPTIONS`) |

Offen dazu:
- Robux-Pack-Bündel nicht gebaut (`ProcessReceipt` darf nicht warten). Entwurf „Pack-Guthaben“ in balancing 19.5.
- ~~Meteor-Pack (Stufe 7) kommt für Kurz erst ab Durchgang 24 zur Halbzeit (ca. 31 Std. Spielzeit). Früher: Preis
  Stufe 6/7 senken (z. B. 4 Mio. / 12 Mio.).~~ Erledigt Welle C (C2): 4 Mio. / 12 Mio., Abschnitt unten.
- Bestenliste zählt auch geschenkte Packs (eine Zeile in `performPackOpen`, falls nur Käufe zählen sollen).

## Welle B: Bestenlisten und Wochen-Champion (Designer-Entscheid 08.12.2026, Agent B2)

Doku `docs/systeme/Leaderboards.md`. Alle Werte in `Config/Leaderboards.luau` (Halle: `Config/Lobby.luau`).

| Wert | Standard | Datei |
|---|---|---|
| Listen | 9: Wins, RarestDino, Coins, WinRate, Battles, Packs, Collection, Level, Rebirths (alle 4 alten behalten) | `Leaderboards.luau` (`list`) |
| "Seltenster Dino" | Seltenheit.order × 100 + Variante.order × 10 + Hybrid 5; Höchstwert je besessen (`stats.bestRarityScore`), bleibt nach Rebirth | `Leaderboards.luau` (`rarest`) |
| Siegquote | Promille, ab 50 Kämpfen (Woche: 50 in der Woche) | `Leaderboards.luau` (`winRate`) |
| "Meiste Münzen" | alle je verdienten Münzen (`stats.coinsEarned`), nicht der Kontostand | `Leaderboards.luau` (`statKeys`), `Data/ProfileOps.luau` |
| Wochen-Listen | ja, eigener OrderedDataStore je Liste und Woche (Montag 00:00 UTC), Allzeit-Listen bleiben für die Anzeige | `Leaderboards.luau` (`weekly`) |
| Gewinner | Top 3 je Liste, Gleichstand mit Platz 3 gewinnt auch (max. 10) | `weekly.rewardPlaces`, `maxWinners` |
| Belohnung | zufälliger Legendärer aus allen Welten, Variante Gold, Level 1, Abhol-Fach, Trophäe pro Gewinn | `weekly.reward`, `trophyPrefix` |
| Abschluss | 15 Min. nach Wochenende + 0–10 Min. Zufall, Lieferung bis 8 Wochen | `weekly.closeDelaySeconds`, `closeJitterSeconds`, `deliveryWeeks` |
| Schreiben | 300 s pro Slot (vorher 180), 10 pro 5-s-Takt (vorher 6), Merker ins Profil alle 30 s | `write.minIntervalSeconds`, `maxWritesPerTick`, `persistSeconds` |
| Plätze pro Liste | 50 (vorher 100), Wochen-Anzeige 10 | `topCount`, `weekly.displayCount` |
| Halle | 9 Tafeln in zwei Reihen (5 + 4), 10 × 12 Studs, Abstand 11, Breite 57; Name der Zone auf 40 Studs | `Lobby.luau` (`boards.perRow`, `compactSize`, `compactSpacing`, `rowGap`, Zone `labelHeight`) |

## Welle C: Balancing und Sicherheit (08.12.2026, Agent C2)

Begründung und Sim `docs/balancing.md` 20, Sicherheit `docs/systeme/Sicherheit.md` 4d.

| Wert | vorher | Standard (neu) | Datei |
|---|---|---|---|
| Secret-Deckel pro Karte | 0,00025 (1 zu 4'000) | 1 / 3000 (1 zu 3'000) | `Luck.luau` (`rarityMaxProbability`) |
| Vulkan-Pack (Stufe 6) | 6'000'000 Münzen | 4'000'000 Münzen | `Economy.luau` (`CoinPack6.priceCoins`) |
| Meteor-Pack (Stufe 7) | 20'000'000 Münzen | 12'000'000 Münzen | `Economy.luau` (`CoinPack7.priceCoins`) |
| Rebirth-Preis `linear` | 0,3 (150 / 210 / 280 / 360 / 450 ...) | 0,4 (150 / 230 / 310 / 420 / 530 ...) | `Rebirth.luau` (`price`) |
| "Meiste Kämpfe" zählt | alle Kämpfe (`battle.wins + battle.losses`) | nur belohnte Kämpfe (`stats.rewardedBattles`) | `Leaderboards.luau` (`battles.statKey`) |
| Siegquote zählt | alle Siege / alle Kämpfe | belohnte Siege / (belohnte Siege + alle Niederlagen) | `LeaderboardService/Scores.luau` |
| "Seltenster Dino", Wochen-Level | alle Dinos im Besitz | ohne getauschte Dinos (`dino.traded`) | `LeaderboardService/Scores.luau` (`ownedBest`) |

Offen dazu:
- ~~AFK-Makro für Pet-Münzen (Sicherheit S15): Entscheid fehlt.~~ Designer-Entscheid 08.12.2026: bleibt, wie es ist
  (keine 10-Min.-Aktivitätspflicht).
- Durchgang 2 (10 Min.) kürzer als Durchgang 1 (12 Min.), Grund Spielzeit-Belohnungen 15/25 Min. (balancing 20.4).
- Glück pro Sieg 1'000 bleibt offene Designer-Frage (nicht angefasst).

## Welle D: Rebirth-Traits und Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026, Agent D)

Regeln `docs/systeme/Traits.md`, Begründung und Simulation `docs/balancing.md` 21. Nichts in Studio getestet.
Werte vom Designer: Liste der Traits und ihre Werte pro Stapel. Vorschläge (offen, hier gesetzt):

| Wert | Standard (Vorschlag) | Datei |
|---|---|---|
| Karten pro Angebot | 3 | `Traits.luau` (`offerSize`) |
| Gewicht der Seltenheit pro Karte | Gewöhnlich 60 / Selten 25 / Episch 12 / Legendär 3 | `Traits.luau` (`tierWeights`) |
| Deckel pro Trait (`max`) | meist 3–5 Stapel: Fleisch-/Pflanzenfresser, Rudel, Hybrid-Kraft/-Ladung, Pets 25 %; Flieger, Wasser 30 %; Hybrid-Krit 12 Punkte; Gold 40 %, Shadow 25 %, Legendär 15 %, Mythisch 10 %, Secret 5 %; Pack 15 %; Heilung 15 %; Kombo 0,4 s; Block 0,2 s; Fossilien, XP 50 %; Fusion 30 % | `Traits.luau` (`list[i].max`) |
| Deckel pro Wirkung (alle Traits) | Kampfwert +50 %, Schaden +50 %, Krit +12 Punkte, Ladung +25 %, Heilung 15 %, Kombo +0,4 s, Block +0,2 s, Chance je Seltenheit/Variante +40 %, Pack 15 %, Pets +25 %, Fossilien +50 %, Fusion 30 %, XP +50 %, Lexikon +50 % | `Traits.luau` (`caps`) |
| Dino-Bonus (Wert offen beim Designer) | nach Seltenheit der Art 12 / 11 / 10 / 9 / 8 / 7 / 6 % auf die Werte der Rolle (Balanced: 3 Werte × 0,4), höchstens 3 Stapel, Art aus dem Lexikon ab 5 Arten | `Traits.luau` (`species`) |
| Gewicht Dino-Bonus | 2 (die anderen Gewöhnlichen 1) | `Traits.luau` (`list` „Species“, `species.weight`) |
| Sammler (Lexikon-Belohnungen) | nicht im Angebot (`offer = false`), es gibt noch keine Lexikon-Belohnungen | `Traits.luau` |
| Heilung nach K.O. | wenn ein GEGNERISCHER Dino K.O. geht, eigener Dino auf dem Feld | `Engine.luau` (`knockOut`) |
| Pflanzenfresser | alle Dinos ohne Tag `Fleischfresser` | `Traits.luau` (`filter.notTag`) |
| „Stärke“ (Hybrid-Kraft, Trias-Rudel) | HP, Angriff und Verteidigung | `Traits.luau` (`stats`) |
| Block-Fenster-Zugabe | 75 % vor, 25 % nach dem Aufprall | `Battle.luau` (`block.bonusShareBefore`) |
| Kombo-Fenster-Zugabe | auf die ganze Breite des Gut-Fensters, Kreis lebt um die halbe Zugabe länger | `Rules.luau` (`comboWindowBonus`) |
| Chancen-Traits | relativ, nach dem Glück-Deckel, auf Portal und alle Packs; Robux-Chancen-Anzeige zeigt sie | `Traits.luau`, `DrawService`, `MonetizationService/Odds` |
| Rebirth bei offener Wahl | gesperrt (`traitPending`) | `RebirthService` |
| Wahl-Fenster | erscheint 3,2 s nach dem Rebirth (nach dem Effekt), DisplayOrder 16, „Später“ möglich | `Traits.luau` (`ui`) |
| Pet-Offline: Höchstdauer | 3'600 s (Designer) | `Economy.luau` (`coins.petIncome.offlineMaxSeconds`) |
| Pet-Offline: Faktor, Deckel | 1 (volle Rate), kein Münzen-Deckel (`offlineCap` 0) | `petIncome.offlineFactor`, `offlineCap` |
| Pet-Offline: Stempel, Meldung | alle 60 s und beim Verlassen; Meldung 6 s nach dem Laden, ab 60 s Abwesenheit | `petIncome.offlineStampSeconds`, `offlineNoticeDelaySeconds`, `offlineNoticeMinSeconds` |

Offen dazu:
- Matchmaking und Bot-Stärke rechnen die Traits nicht ein.
- Pet-Offline: Kurz-Spieler bekommen am Tag 30 ca. 59 % ihrer Münzen offline (balancing 21.6). Hebel, falls zu viel:
  `offlineFactor` 0,5.

## Welle E: Regel-Umbau Rebirth, Pets, Spielzeit (Designer-Entscheide 08.12.2026, Agent E)

Alle Werte OFFEN, Standard aus der Simulation (`docs/balancing.md` 22). Doku: `docs/systeme/Rebirth.md` 0,
`docs/systeme/Companions.md` 5b, `docs/systeme/PlaytimeRewards.md` 0, `docs/systeme/Traits.md` 6a,
`docs/systeme/Inventory.md` (Mehr Platz).

| Wert | Standard (Vorschlag) | Datei |
|---|---|---|
| Start-Glück nach dem Rebirth | 10 % des neuen Deckels (`startShare` 0,1, höchstens 0,5, Rundung 10): 180 / 220 / 260 / 310 / 370 … 750 | `Rebirth.luau` (`luckBonus`) |
| Rebirth-Reset | Münzen 0, Level 1 / XP 0 für alle Dinos, Glück, Zonen, Serie; bleibt: Dinos, Fossilien, Traits, Rest | `ProfileOps.rebirth` |
| Überspringen (Glück auffüllen) | 99 R$, Produkt `RebirthFill`, ID 0; Guthaben höchstens 3 | `Monetization.luau` (`products`, `rebirthFill.maxStock`), `Rebirth.luau` (`luckFill`) |
| Kauf-Sperre für den Rebirth | 20 s nach dem Öffnen eines Produkt-Kauf-Fensters (Abbruch gibt sofort frei) | `Monetization.luau` (`purchaseBusySeconds`) |
| Pet-Profile | Schatzsucher 1,5/0,5 (Tank), Jäger 1,2/0,8 (Damage), Allrounder 1/1 (Balanced), Glücksbringer 0,6/1,4 (Speed); Hybride per Hash | `Companions.luau` (`petProfiles`, `petProfileByRole`, `petProfileHashList`) |
| Pet-Glück je Pet (%) | Gewöhnlich 0,5, Ungewöhnlich 1, Selten 2, Episch 4, Legendär 8, Mythisch 15, Secret 30; +1 %/Level (höchstens ×3); Varianten ×1,2 … ×3; Hybrid ×1,5 | `Companions.luau` (`petLuck`) |
| Deckel Pet-Glück | +100 % (Faktor ×2), zählt nicht für die Zonen | `Companions.luau` (`petLuck.maxPercent`), `Luck.luau` (`stacking.caps.pets`, `petLuckCountsForWorlds`) |
| „Beste ausrüsten“ | Gewicht Münzen 0,5 / Glück 0,5 (je Anteil am eigenen Bestand) | `Companions.luau` (`bestWeights`) |
| Spielzeit-Stufen (pro Sitzung) | 5 Münzen (2'500 oder 120 s Pet-Einkommen), 10 Trank 5 Min., 15 50 Fossilien, 20 Münzen (7'500 oder 300 s), 25 Trank 10 Min., 30 Auto Open 30 Min., 60 Sitzungs-Gamepass | `PlaytimeRewards.luau` (`rewards`) |
| Sitzung fortsetzen | Rejoin innerhalb 30 Min. setzt die Sitzung fort; Deckel 24 Std. | `PlaytimeRewards.luau` (`session`) |
| Sitzungs-Pass | Pool Luck2x, Luck3x, TripleOpen, AutoOpen, FastOpen, DoubleFossils, DoubleXp, RebirthDiscount; alle besessen: 500 Fossilien | `PlaytimeRewards.luau` (`sessionPass`) |
| Alle überspringen | 149 R$, Produkt `PlaytimeSkipAll`, ID 0; nichts offen beim Ankommen: 200 Fossilien | `Monetization.luau` (`playtimeSkipAll.refundFossils`) |
| Alter Meilenstein „Auto-Ziehen für immer nach 60 Min.“ | aus (`milestones = {}`), vergebene bleiben | `PlaytimeRewards.luau` |
| Mehr Platz | 10 Stufen à +25 Plätze, 40 / 80 / 150 / 250 / 400 / 600 / 900 / 1'300 / 1'800 / 2'500 Fossilien | `Draw.luau` (`inventory.slotUpgrade`) |
| Trait neu würfeln | 40 R$, Produkt `TraitReroll`, ID 0; Guthaben höchstens 5; Guthaben zuerst benutzen | `Monetization.luau` (`traitReroll.maxStock`), `Traits.luau` (`reroll`) |

Offen dazu:
- Sitzungs-Pass: Inventar-/Pet-Plätze, „Spielzeit ×2“ und VIP fehlen absichtlich im Pool (dauerhafte Wirkung bzw.
  wirkungslos nach 60 Min.). Designer prüfen.
- `resumeSeconds` 30 Min.: kürzer = Rejoin-Farm nach kürzerer Pause möglich; länger = wer nach 20 Min. Pause
  zurückkommt, setzt die alte Sitzung fort (erwünscht).
- Alter Meilenstein Auto-Ziehen: entfernt, weil die neue 30-Min.-Belohnung „Auto Open gratis“ ihn entwerten würde.
  Designer bestätigen.
