# Offene Werte (Standardwerte, vom Designer änderbar)

Alle Werte stehen zentral in `src/shared/Config/`. Hier die Liste dessen, was im Prompt offen war
oder von Agent 1 als Standard gesetzt wurde.

## Laut Prompt "offen" (Standardwert gesetzt)

| Wert | Standard | Datei |
|---|---|---|
| Seltenheits-Chancen | 1 zu 2 / 10 / 100 / 5'000 / 300'000 / 300 Mio. / 3 Mrd. (vom Designer am 06.12.2026 festgelegt) | `Rarities.luau` (`oneIn`) |
| Varianten-Chancen | Gold 25, Diamond 100, Shadow 400, Neon 1'500, Galaxy 6'000, Rainbow 25'000 | `Variants.luau` (`oneIn`) |
| Fusionskosten | 250 Fossilien | `Economy.luau` (`fusionCost`) |
| Name der Zweitwährung | "Fossilien" | `Economy.luau` (`currency`) |
| XP pro Kampf | 120 pro Sieg, 40 pro Niederlage (je Team-Dino) | `Economy.luau` (`xpPerWin`, `xpPerLoss`) |
| XP-Kurve bis Level 999 | `floor(25 + 0.15 × n^1.3)` pro Level, gesamt 540'702 XP (Stand Welle 4, nachgerechnet von `tools/sim/progression.py`) | `Leveling.luau` (`xpCurve`) |
| Boss-Raid Spielerzahl | 2 bis 4 | `Battle.luau` (`bossRaid`) |
| Boss-Raid Belohnung | 10 Fossilien, 120 XP je Dino, 60 Pass-XP, zählt für Glück, nicht für Serie (Fehler-Runde 07.12.2026, vorher 150 XP / 100 Pass-XP; Raid schlug 1v1, docs/balancing.md 13.4) | `Battle.luau` (`bossRaid.rewards`) |
| Hybrid-Namen | wie im Prompt (vorläufig, `displayName` pro Hybrid änderbar) | `Hybrids.luau` |

## Von Agent 1 gesetzt (im Prompt nicht festgelegt)

| Wert | Standard | Datei |
|---|---|---|
| Basisglück | 1.0 | `Luck.luau` (`baseLuck`) |
| Glück pro Sieg | +1 (Deckel +5'000) | `Luck.luau` (`luckPerWin`, `maxEarnedLuck`) |
| Glückstrank-Faktor | ×2 (30 Min. laut Prompt) | `Luck.luau` (`potion`) |
| Begleiter-Glück pro Seltenheit | Common 1, Uncommon 2, Rare 5, Epic 15, Legendary 40, Mythic 150, Secret 500 (additiv, × Varianten-Faktor); Summe gedeckelt durch `Companions.maxLuckBonus` = 1'000 (Fehler-Runde 07.12.2026, vorher 10; Slot-Gamepässe brachten kein Glück) | `Luck.luau` (`companionLuck`), `Companions.luau` |
| Glück-Formel | Chance = Basis × Glück^Exponent, Exponent Uncommon 0.5 / Rare 0.6 / Epic 0.7 / Legendary 0.72 / Mythic 0.8 / Secret 0.7; Deckel je Seltenheit 0.30 / 0.25 / 0.10 / 0.02 / 0.001 / 0.0001; Sicherung Nicht-Common-Summe 0.9 | `Luck.luau` (`rarityExponent`, `rarityMaxProbability`, `maxNonCommonShare`) |
| Inventar-Startgrösse | 100 Plätze (Fehler-Runde 07.12.2026, vorher 50; beim Dauerziehen alle 1,8 Min. voll). Bestehende Profile wachsen beim nächsten Beitritt | `Draw.luau` (`inventory.startSlots`), Ersatzwert `Data/DataConfig.luau`, `Types/Profile.luau` |
| Inventar-Erweiterung (Gamepass) | +150 Plätze (Fehler-Runde 07.12.2026, vorher +100; Sammlung von 174 passt erst mit 250). Nur bei von Roblox bestätigtem Besitz | `Draw.luau` (`inventory.gamepassExtraSlots`) |
| Server-Toleranz Zieh-Cooldown | 0.15 s | `Draw.luau` |
| Raritätswerte (Bestenliste) | 1 / 3 / 10 / 35 / 120 / 500 / 2'500 | `Rarities.luau` (`rarityScore`) |
| Grössenschilder | Rare GROSS, Epic RIESIG, Legendary GIGANTISCH, Mythic TITANISCH, Secret KOLOSSAL | `Rarities.luau` (`sizeLabel`) |
| Modell-Skalierung je Seltenheit | 1.0 / 1.15 / 1.35 / 1.6 / 2.0 / 2.6 / 3.3 | `Rarities.luau` (`modelScale`) |
| Spezial-Ladezeit je Seltenheit | 5 / 5 / 5.5 / 6 / 6.5 / 7 / 8 s | `Rarities.luau` |
| Kombo-Kreise je Seltenheit | 3 / 3 / 4 / 4 / 5 / 6 / 7 (Lebensdauer 1.4 bis 0.8 s, Fenster-Faktor 1.0 bis 0.7) | `Rarities.luau` |
| Server-Ansage ab | Legendär, Mythisch, Secret | `Rarities.luau` (`serverAnnouncement`) |
| Zweitwährung pro Sieg | 2 (Niederlage 0) | `Economy.luau` |
| Verkaufspreise | Common 0, Uncommon 0, Rare 0 ("freigeben": Platz frei, keine Fossilien), Epic 40, Legendary 200, Mythic 1'200, Secret 8'000; Varianten-Faktor 2 bis 60; Hybrid ×2; Mindestpreis 0 (Fehler-Runde 07.12.2026, vorher 1 / 3 / 10 und Mindestpreis 1; Verkauf brachte 99 % der Fossilien) | `Economy.luau` (`sellPrice`, `getSellPrice`) |
| Pack-Preise (Zweitwährung) | Klein 600 (3 Karten, Glück ×100), Gross 2'500 (5, ×400), Mega 10'000 (10, ×1'000) (Fehler-Runde 07.12.2026, vorher ×1.5 / ×2.5 / ×4; Mega-Pack war 2 Min. Gratis-Ziehen wert). Preise unverändert, offen | `Economy.luau` (`packs`), Texte `Packs.luau` |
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
- Hybride mit T. rex bleiben Legendär (Hybride nie Mythisch/Secret).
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
| Hybride mit Mythisch-/Secret-Elternteil | 28 von 50, Hybrid höchstens Legendär | Hybrid-Seltenheit = seltenerer Elternteil, oder Elternteil durch häufigeren verwandten Dino ersetzen | praktisch unerreichbar und schwächer als der verbrauchte Elternteil |
| Verkaufspreis Episch (`Economy.sellPrice.Epic`) | 40 | etwa 10, oder bewusst so lassen | Episch-Doppelte bringen seit 07.12.2026 97 % der Fossilien (docs/balancing.md 13.4) |
| Pack-Preise (`Economy.packs`) | 600 / 2'500 / 10'000 | etwa durch 5 bis 10 teilen, nach dem Episch-Entscheid | Mega-Pack kostet einen Normalspieler 25 Std. Fossilien-Verdienst |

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
