# Übergabe: Stand des Dino-Kartenspiels

Stand: 08.12.2026 (Mega fast-paced), Projekt `C:\Users\Gamin\DinoKartenspiel` (Repo `github.com/pabstgian/DinoRoblox`, öffentlich). Diese Datei ist für eine neue Session gedacht. Lies zuerst `docs/AGENTEN_KONTEXT.md`, `docs/SCHNITTSTELLEN.md` und `docs/BOSS_NOTIZEN.md`.

## Vorgaben (vom Designer)

- Spielauftrag: `docs/KI-Prompt_Dino-Spiel.md`. Aufteilung: `docs/Agenten-Aufteilung_Dino-Spiel.md` (37 Agenten, 4 Wellen).
- Chancen (fast-paced 07.12.2026, vorher bis 1/3 Mrd.): Gewöhnlich Rest, Ungewöhnlich 1/5, Selten 1/20, Episch 1/50, Legendär 1/5'000, Mythisch 1/3 Mio., Secret 1/150 Mio.; Glück +50 pro Sieg (Deckel 1'500 über `Luck.capFor`), Spielzeit-Belohnungen, billigere Packs und Fusionen, Hybride ×1,56–1,85 stärker als der stärkere Elternteil. Details `docs/balancing.md` 15.
- Keine Tests in Studio vorerst. Welle 2 ist gestartet.
- Matchmaking-Formel (Agent 24) wird später gemacht.
- Keine Events, Dino-Rennen, Drachen, Mythen. Kein Pity, kein Kartenfuser.

## Git

Repo `pabstgian/DinoRoblox`, Branch `main`. Letzter Push: `519332a` (Kampf-Dienst, Agent 16).

Commits bisher:
- `99b11c1` Grundlage (Prompt, Aufteilung, Rex-Generator)
- `c9b7a3a` Welle 1, Agent 1: Rojo-Gerüst und Konfig
- `c84a2e2` Agent 2: Stats, Spezialfähigkeiten, Fakten
- `ee95343` Agent 4: Spielstand und Handels-Journal
- `fdb7e64` Agent 3: Bauteil-Bibliothek, DinoBuilder
- `4b2dc53` Agenten 5–14: Modelle
- `ccb5603` Chancen bis 3 Mrd., Net-Modul, Schnittstellen Welle 2
- `786c030` Welle 2: Dienste 15, 17–23 und Kampf-Teilstand
- `519332a` Kampf-Dienst fertig (Agent 16)

Danach lokal committet (nicht gepusht): Modell-Überarbeitung nach Designer-Feedback, Fantasy-Dinos entfernt, Mythisch/Secret hochgestuft, `ModelSizes`. Siehe unten.

## Welle 1: fertig (Agenten 1–14)

- **Agent 1** Rojo-Gerüst, `default.project.json`, Konfig-Tabellen in `src/shared/Config/`. Offene Werte in `Config/OPEN_VALUES.md`.
- **Agent 2** Stats, Seltenheit, Spezialfähigkeit, Fakt für 100 Dinos und 100 Hybride (die 11 Fantasy-Dinos sind seit 07.12.2026 entfernt). `src/shared/Data/`, `docs/balancing.md`.
- **Agent 3** Bauteil-Bibliothek `tools/modelgen/` (Python), `DinoBuilder.luau`, Doku `docs/modelle.md`. Vorschauen in `build/preview/` (git-ignoriert, lokal erzeugen).
- **Agent 4** Spielstand-Dienst `src/server/Data/`: Sitzungssperre, Autosave, Handels-Journal, `processReceipt`. Doku `docs/speichern.md`.
- **Agenten 5–14** Alle Dino- und Fantasy-Modelle, generiert nach `src/shared/ModelData/`.

Offene Punkte aus Welle 1: ~~Fossil-Grössenbonus nicht im DinoBuilder~~ (erledigt in der Fehler-Runde B, siehe unten). Psittacosaurus läuft zweibeinig mit Plan `Ceratopsian`. Mosasaurus, Shonisaurus, Acrocanthosaurus, Guanlong liegen nahe 250 Teilen.

## Welle 2: Stand pro Agent

| # | System | Stand | Hinweis |
|---|---|---|---|
| 15 | Ziehen, Glück, Verkaufen, Packs | fertig, ungetestet | `DrawService`, `InventoryService`. Varianten mit **einem** Wurf. Begleiter-Glück-Deckel 1'000 (seit 07.12.2026, vorher 10). |
| 16 | Kampf | fertig, ungetestet (gepusht `519332a`) | `BattleService/init.luau` (neu), siehe unten |
| 17 | Handel | fertig, ungetestet | `TradeService`. Ruft `BattleService.isInBattle` und `cancelTrade` auf. |
| 18 | DNA-Labor | fertig, ungetestet | `LabService`. |
| 19 | Leveln, Fossilisieren | fertig, ungetestet | `LevelingService`. XP-Kurve 25/0.15/1.3. |
| 20 | Robux, Saison-Pass, Chancen-Anzeige | fertig, ungetestet | `MonetizationService`, `SeasonPassService`. Trank-ID `"LuckPotion"`. |
| 21 | Begleiter | fertig, ungetestet | `CompanionService`, `CompanionController`. Liest Attribut `InBattle`. |
| 22 | Dino-Park | fertig, ungetestet | `ParkService`, `ParkController`. |
| 23 | Lexikon, Bestenlisten | fertig, ungetestet | `LexiconService`, `LeaderboardService`. |

### Kampf (Agent 16): Stand

Neu: `src/server/Services/BattleService/init.luau` (Einstieg, Remotes, Warteschlange, Team-Prüfung, Vertrag).
Geändert: `Engine.luau` (Fix Block-Vorwarnung bei spätem Einschlag), `src/shared/Battle/Events.luau` (Remote-Namen und Doku), `src/shared/Config/Battle.luau`, `OPEN_VALUES.md` (Abschnitt „Von Agent 16 gesetzt“).

Erledigt:
- `BattleService:Init()` legt alle Remotes an, `:Start()` verbindet Handler und startet den Takt.
- Vertrag: `BattleService.isInBattle(player)`, `BattleService.startBattle(spec)`, `BattleService.checkTeam(player)`. Signale `BattleEnded` und `BattleStarted`.
- Attribut `InBattle`: `true` beim Start, `false` beim Ende (auch bei Abbruch oder Verlassen).
- `TradeService.cancelTrade(player)` beim Kampfstart, in `pcall`.
- Team-Prüfung: genau 3 Dinos, keine Doppelten, gehört dem Spieler, nicht im Handel.
- Remote-Namen fest in `Events.System`, `Events.Remote`, `Events.RemoteFunction`.

Offen:
- ~~Client-Seite der Kampf-UI~~: gebaut (Welle 3, Agent 26), nutzt die Remote-Konstanten. Laut Abgleich (Agent 37) stimmen alle Remote-Namen.
- ~~`docs/systeme/Battle.md` fehlt~~: existiert seit Welle 3.
- Herunterfahren: Abbruch ohne Wertung setzt voraus, dass BindToClose-Callbacks in Bindungsreihenfolge laufen. Ungeprüft.
- Win-Trading über Aufgeben oder Verlassen ist möglich (volle Belohnung laut Prompt). Für das Sicherheits-Review (Agent 35).
- Engine, beobachtet, nicht geändert: betäubter Dino feuert eine schon angesetzte Spezial noch ab. TeamBuff wirkt nur auf Angriff und Verteidigung. `windowScale` wird auf 2 Stellen gerundet.
- Bot-Team ist Platzhalter bis Agent 24.
- Matchmaking-Formel fehlt (Entscheidung 11).

## Modell-Überarbeitung (07.12.2026, Designer-Feedback)

Vorgabe: Jeder Dino muss sich von ähnlichen Dinos durch die **Form** unterscheiden, nicht nur durch die Farbe. Grösse später änderbar. ARK als Inspiration erlaubt.

Erledigt (8 Opus-Agenten, 52 Modelle neu, alle 100 bauen fehlerfrei, Vorlagen ok, `rojo build` ok):
- Grosse Theropoden: T. rex (prunkvoll, 242 Teile), Giganotosaurus, Carcharodontosaurus, Acrocanthosaurus (kein Spino-Segel mehr), Tarbosaurus, Gorgosaurus, Torvosaurus, Megalosaurus.
- Spinosaurier und Hornträger: Spinosaurus (grösser, massiger Rumpf, base 1.25), Suchomimus, Carnotaurus, Ceratosaurus, Cryolophosaurus, Monolophosaurus (0.85), Yangchuanosaurus.
- 12 Sauropoden: dicke Oberschenkel (`leg_shape`), Dreadnoughtus riesig (base 1.5), Saltasaurus und Melanorosaurus neu, Brachiosaurus-Füsse korrigiert.
- Deinocheirus neu, Therizinosaurus (breiter Hals/Kopf), Gallimimus (flinker), Herrerasaurus, Staurikosaurus, Troodon.
- Ankylosaurus, Scelidosaurus neu, Styracosaurus, Pachycephalosaurus, Desmatosuchus.
- Wasser: Deinosuchus (länger), Sarcosuchus (breite Schnauze), Mosasaurus, Liopleurodon, Kronosaurus, Plesiosaurus, Elasmosaurus, Ichthyosaurus, Shonisaurus, Nothosaurus.
- Flugsaurier: Pteranodon, Pterodactylus, Quetzalcoatlus (gross, base 1.6, vierbeinig), Tapejara.
- **Fantasy-Dinos entfernt** (Rezepte, Modelle, `TplMeteorRex`). Seit Fehler-Runde C auch im Code: `Data/FantasyDinos.luau` gelöscht, `fantasyDinoIds` und die Lexikon-Kategorie entfernt.
- **Mythisch/Secret = echte Dinos:** Secret T. rex, Brachiosaurus, Shonisaurus; Mythisch Dimetrodon, Stegosaurus, Allosaurus, Spinosaurus, Giganotosaurus, Mosasaurus (Details `docs/balancing.md` 4).
- **Grösse pro Dino:** `src/shared/Config/ModelSizes.luau` (`perDino`), wirkt über `DinoBuilder.scaleFor(level, rarity, dinoId)` in Ziehen, Begleiter, Park, Leveln.

Offen:
- Nichts in Studio angesehen. Vorschauen nur aus Forma-Render.
- Spezial-Effektwerte der 15 hochgestuften Dinos nicht umgerechnet; Shonisaurus 4110 HP (über Secret-Bereich).
- Animationen (Agent 34): Nothosaurus-Beine hängen an Flossen-Gelenken; Quetzalcoatlus hebt beim Flügelschlag im Stand die Hände; Monolophosaurus und Yangchuanosaurus haben nur 1 Hals-Gelenk.
- Nahe 250 Teilen: Suchomimus 249, Spinosaurus 248, Mosasaurus/Sarcosuchus 247, Vorlage TplRexatops 248.
- Noch Rex-ähnlich (nicht im Feedback): Daspletosaurus, Kopf von Staurikosaurus.
- Bibliotheks-Wünsche (lib/ nicht geändert): Oberschenkel-Form-Parameter, Sichelflosse, Richtung der Kragen-Stacheln, `tooth`/`mmul` exportieren.
- `tools/modelgen/tests/compare_rex.py` weicht jetzt vom neuen Rex ab (gewollt).

## Eiszeit-Portal (07.12.2026, Designer-Auftrag)

24 neue Tiere, keine Dinosaurier, im Spiel aber wie Dinos behandelt (Karten, Ziehen, Kampf, Lexikon, Begleiter, Park, Leveln). 23 davon im neuen 4. Portal `Eiszeit` („Eiszeit-Portal“, Zeitalter „Känozoikum“), Beelzebufo (Riesenfrosch, Selten) im Kreide-Portal. Damit 124 Dinos (15 / 31 / 55 / 23).
- Geändert: `Config/Portals.luau` (Portal, `order`), `Config/Dinos.luau` (`PortalId`, 24 Einträge, deutsche Anzeigenamen), `Config/Packs.luau` (`defaultPortals`), `Data/DinoStats.luau` (24 Einträge nach den Rollen-Vorlagen, Tag `Eiszeit`, neue Daten-Gruppen `Mammal`, `Bird`), Kommentare/Texte in Lexikon-Katalog, Chancen-Anzeige, Bestenliste, `Data/init.luau`.
- Ziehen, Lexikon, Chancen, Bot-Teams lesen die Portal- und Datenlisten und brauchen keine weitere Änderung. Es gibt keine Preise pro Portal.
- Werte, Fakten und Begründung: `docs/balancing.md` 4a. Offene Werte: `OPEN_VALUES.md` (Abschnitt Eiszeit-Portal).
- Offen: Modelle der 24 Tiere (andere Agenten, `tools/modelgen`, `ModelData`); bis dahin Platzhalter-Modell. `docs/systeme/Lexicon.md`, `Leaderboards.md`, `Leveling.md` nennen noch die alten Summen (211 Einträge). `rojo build` ok.

### Runde 2 der Modelle (07.12.2026)

Nachgeschärft (Designer: "noch mehr differenzierbar"): Kronosaurus, Liopleurodon; alle 15 Sauropoden/Prosauropoden; Suchomimus, Baryonyx; Yangchuanosaurus, Sinraptor, Allosaurus, Mapusaurus, Megalosaurus, Torvosaurus; Daspletosaurus, Albertosaurus, Gorgosaurus, Tarbosaurus, Staurikosaurus, Majungasaurus. 24 neue Modelle für die Eiszeit-Tiere (Säuger mit Plan `Ceratopsian`/`Sauropod`/`Armored`, Affe/Känguru/Faultier/Chalicotherium `Ornithopod`, Vögel `Avian`, Hai/Wal `MarineReptile`, Titanoboa `Other`). Alle 124 Modelle bauen, Vorlagen ok, `rojo build` ok.

Offen aus Runde 2:
- Keine eigene Säugetier-Animation: Säuger laufen mit Dino-Plänen. Knöchelgang (Gigantopithecus), Hüpfen (Procoptodon), Aufrichten (DireBear, Megatherium) brauchen eigene Animationen (Agent 34). Vorschlag: Plan `Mammal`.
- Animations-Hinweise: Barosaurus/Brachiosaurus Hals fast senkrecht (wenig nicken), Mamenchisaurus langer Hebel, Majungasaurus/Baryonyx kurze geknickte Beine, Torvosaurus/Staurikosaurus/Plateosaurus geänderte Arme, Titanoboa Gelenke prüfen.
- An der 250-Teile-Grenze: Gorgosaurus 250, Allosaurus/Torvosaurus 249, Suchomimus 246. Knapp über 150: Procoptodon 151, Dodo/Gigantopithecus 152.
- Bibliotheks-Wünsche: `leg_shape` in lib, Säuger-/Nagerkopf mit Ohren, Augen nach vorn, `paw`-Fuss, Gelenk `Hand`, runder Buckel-Baustein, schlanker Hautkamm, nach unten gebogene Theropoden-Schnauze.
- Fantasy-Kreaturen (Reaper King usw.): Designer hat entschieden, keine zu bauen (ARK-Kopien nicht möglich, eigene nicht gewünscht).

## Verträge (Auszug, mehr in `docs/SCHNITTSTELLEN.md`)

- Dienste rufen sich mit **Punkt** auf: `BattleService.isInBattle(player)`, `TradeService.isTrading(player)`, `MonetizationService.ownsPass(player, key)`, `CompanionService.getLuckBonus(player)`, `LevelingService.addXp(player, uid, amount)`, `LevelingService.getStats(dino)`. `Init` und `Start` mit Doppelpunkt.
- Netzwerk nur über `src/shared/Net.luau`.
- Spielstand nur über `require(ServerScriptService.Server.Data)`, nie die Tabelle direkt ändern.

## Offene Entscheidungen des Designers

1. **Varianten** mit einem Wurf (Agent 15) bestätigen. Außerdem: Bonus auf Kampfwerte je Variante (2–12 %), auf 0 setzbar.
2. **Begleiter-Glück-Deckel:** 10 (aktuell) oder 1'000 (Vorschlag)?
3. **Fusionskosten** 250 Fossilien gegenüber 2 Fossilien pro Sieg: ca. 125 Siege pro Hybrid. Passt das?
4. **Pack-Preise** (Economy) im Verhältnis zu den Erträgen sehr hoch.
5. **Hybrid-Level und Variante:** Level 1, Variante None (Vorschlag).
6. **Freundeskampf** ohne Belohnung (Schutz gegen Win-Trading). Umgesetzt laut Agent 16.
7. **Bestenlisten-Faktoren** für Varianten (1 / 1,5 / 2 / 3 / 4 / 6 / 10) als Vorschlag.
8. **Chancen-Anzeige** und Kauffenster (10 Minuten).
9. **Gamepass- und Produkt-IDs** sind Platzhalter `0`. Echte IDs braucht es aus Roblox.
10. **Saison 1** startet am 01.12.2026 um 00:00 UTC. Das Datum ist bereits vergangen, bitte prüfen.
11. **Matchmaking-Formel** (`Config/Matchmaking.luau`) passt nicht zur Level-Skalierung. Wird mit Agent 24 neu gemacht.
12. **Aufgeben** (Agent 16): Seit der Fehler-Runde 07.12.2026 `forfeitGivesFullReward = false`: Belohnung nur nach 20 s Kampf und eigenem Schaden, "Kein Tippen" zählt wie Aufgeben, Tagesgrenzen pro Gegner/Bot/Raid (`Config.Battle.forfeitReward`, `afk`, `dailyLimits`). Werte bestätigen oder ändern.

## Welle 3: fertig, ungetestet (Agenten 24–34)

| # | System | Dateien | Doku |
|---|---|---|---|
| 24 | Matchmaking, Bots, versteckter Stärkewert | `MatchmakingService` | `docs/systeme/Matchmaking.md` |
| 25 | Zieh-UI (7 Seltenheits-Shows, Varianten-Effekte, Ansagen, Chancen) | `DrawUIController` | `docs/systeme/DrawUI.md` |
| 26 | Kampf-UI (Kampf-Lobby, Arena, Kombo-Kreise, Block, Super, Ergebnis) | `BattleUIController` | `docs/systeme/Battle.md` |
| 27 | Lobby-Welt per Code, 12 Zonen, Wegweiser, Bestenlisten-Tafeln | `LobbyService`, `LobbyController`, `Config/Lobby.luau` | `docs/systeme/Lobby.md` |
| 28 | Menüs, HUD, UI-Bausteine | `MenuController`, `src/client/UI/Kit.luau`, `Theme.luau` | `docs/systeme/Menus.md` |
| 29–33 | Hybrid-Modelle | `tools/modelgen/hybrids/`, `ModelData/Hybrids/` | `docs/modelle.md` |
| 34 | Prozedurale Animationen | `src/shared/Animations/` | `docs/systeme/Animations.md` |

- Hybride: zuerst 100 gebaut, dann auf die **50 auffälligsten** gekürzt (`Config/Hybrids.luau`, `Data/HybridStats.luau`, Commit `091afac`). Damit 174 Lexikon-Einträge (124 + 50).
- **Hybride 51–100 (14.12.2026):** 50 neue Hybride aus den 77 Dinos, die vorher nie Elternteil waren (Config, Werte,
  Modelle in `tools/modelgen/hybrids/`, Bubble-Attacken in `Animations/AttackRecipes.luau`). Damit 100 Hybride und
  224 Lexikon-Einträge (968 Plätze). Prüfung der Angriffe: `tools/hybrids/check_attacks.py`.

## Fleischfresser-Archetypen und Hybride radikal neu (07.12.2026)

- Modell-Bibliothek: neue Archetypen für Fleischfresser (`docs/modelle.md` Abschnitt 14). Köpfe `tyrant`, `carcharo`, `abeli`, `spino`, `raptor`, `basal`, `megalo`, `synapsid`, `rauisuchian`, `monitor`, `bird` (`lib/heads_carn.py`), Rumpf-Profile (`spine_preset`), Bein- und Arm-Stile, `feather_coat`. Alte Rezepte eingefroren in `dinos/_v1` (Commit `c18be9b`).
- 30 Fleischfresser auf die Archetypen umgebaut, jeder mit eigenem Form-Unterschied (Commit `b79b083`).
- **Alle 50 Hybride radikal neu** in 5 Paketen: h1 Rex-Hybride, h2 Exoten-Rex, h3 Raptor- und Flieger-Hybride, h4 Wasser und Giganten, h5 Pflanzenfresser (Commits `b79b083`, `8e1b09c`, `58da8ac`, `11ddbca`). Die 50 nicht mehr genutzten Modelle und Rezepte sind entfernt (`0b7729f`).

## Welle 4: fertig (Agenten 35–37)

- **35 Sicherheits-Review:** `docs/systeme/Sicherheit.md`.
- **36 Balancing-Review mit Simulation:** `docs/balancing.md` Abschnitte 13 und 14, Simulation in `tools/sim/`.
- **37 Prompt-Abgleich:** `docs/ABGLEICH.md` (106 Zeilen, Verkabelung V1–V5, Top 15 Lücken).

## Fehler-Runden (07.12.2026, nach dem Abgleich)

Alle Änderungen sind im Code mit "Fehler-Runde" kommentiert. Nichts davon ist in Studio gelaufen.

**Teil A** (Balancing, Sicherheit, Logik, Animationen; anderer Agent): u. a. Begleiter-Glück-Deckel 1'000, Aufgeben ohne volle Belohnung (Entscheid 12), Begleiter-Plätze nur mit bestätigtem Gamepass, DisplayOrder-Regel (Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39), Daten- und Animationskorrekturen. Details in der Rückmeldung von Teil A und in `docs/balancing.md`, `docs/systeme/Sicherheit.md`.

**Teil B** (lose Enden aus dem Abgleich):
- **V1 Fossil-Grösse:** `DinoBuilder.scaleFor(level, rarity, dinoId, fossil)` und Option `fossil` (+5 % aus `Config.Leveling.fossilize.modelScaleBonus`). Durchgereicht in Begleiter (Attribut `Companions` mit `,F`), Park (`SlotChanged`-Eintrag `f`) und Arena (`fossil` aus der Kampf-Nachricht).
- **V3 Live-Wachstum:** neuer `GrowthController` hört auf `Leveling.XpGained` und `Leveling.Fossilized`. Begleiter und Park wachsen sanft (`DinoBuilder.tweenScale`), sobald der Server neue Level/Fossil-Daten schickt; der eigene Kampf-Dino wächst nach dem Kampf. Fossil: Partikel, Farbblitz, Meldung.
- **V5 Meldungen:** `Kit.toast` liegt im eigenen ScreenGui `DinoToasts` mit DisplayOrder 100 über allen UIs.
- **Grössenschild über dem Kopf:** DinoBuilder-Option `nameplate` (Name, Grössen-Label, Seltenheit, Variante, Level). An bei Begleitern und in der Arena, im Park am Sockel (gleicher Text). Abschaltbar.
- **Limitierte Dinos (Haken):** `Config/Limited.luau` (leer, ohne Wirkung). `DrawService` filtert den Pool nach Serverzeit.
- **Neuer-Spieler-Weg:** `TutorialService` + `TutorialController` + `Config/Tutorial.luau` (ziehen, Team, erster Kampf), Fortschritt im Profilfeld `tutorial`. Doku `docs/systeme/Tutorial.md`.
- **Sound-Grundgerüst:** `SoundController` + `Config/Sounds.luau` (35 benannte Plätze, alle leer, die 13 der Zieh-UI zusammengeführt). Doku `docs/systeme/Sound.md`. Asset-IDs liefert der Designer.

**Teil C** (Rückmeldungen aus Teil B, toter Code):
- **Ton-Regler** "Gesamt", "Musik", "Effekte" im Einstellungsfenster (`State.setSetting`, wirkt sofort). Nur pro Sitzung.
- **Team-Vorschlag** im Team-Fenster (Knopf "Vorschlag"), gleiche Regel wie das Tutorial über `src/client/UI/TeamSuggest.luau`.
- **Fairer erster Kampf:** MatchmakingService nutzt `TutorialService.getFirstBattleSettings` (nur Bot, nach 5 s, Stärke × 0,85, Können 0,3), nur beim allerersten Kampf im Tutorial.
- **Bestenliste "Meiste Siege"** zählt nur belohnte Siege (`profile.stats.rewardedWins`); Siege mit `rewards.noReward` zählen nicht.
- **Klick-Sound zentral:** SoundController hängt sich an alle `GuiButton` unter `PlayerGui` (`Config/Sounds.autoClick`, Ausnahme per Attribut `AutoClickSound = false`).
- **V2:** Dino-ID-Prüfer in `src/server/Main.server.luau`. **V4:** Test-Warteschlange, `Companion.SetAll`, Fantasy-Reste entfernt (`Data/FantasyDinos.luau` gelöscht).

## Rebirth und Welten (Designer-Entscheid 07.12.2026)

Ein Rebirth für das ganze Konto. Die Portale öffnen sich nacheinander über das Welten-Glück: Trias (Start), Jura ab 150, Kreide ab 550, Eiszeit ab 1'100. Gesperrte Portale stehen in der Lobby mit „Ab X Glück“. Rebirth-Bedingungen: Eiszeit offen, Siegglück am Deckel `Luck.capFor(r)`, Preis 5'000 × (1 + 0,1·r) Fossilien. Weg sind alle Dinos (ohne Tresor), Level, `luckWins`, Welten und Serie. Es bleiben Lexikon, Fossilien minus Preis, Trophäen, Gamepässe, Statistiken, Saison-Pass und Briefkasten. Belohnung: Glück-Faktor ×(1 + 0,5·r), Deckel 1'500 × (1 + 0,25·r), Bestenliste „Meiste Rebirths“, Trophäen pro Stufe.
- Regeln, Ablauf, Datenverlust-Schutz und Studio-Test: `docs/systeme/Rebirth.md`. Werte und Simulation: `docs/balancing.md` 16. Offene Werte: `OPEN_VALUES.md` (Abschnitt Rebirth und Welten). Vertrag: `docs/SCHNITTSTELLEN.md` (Ergänzungen Rebirth).
- Neu: `Config/Worlds.luau`, `Config/Rebirth.luau`, `RebirthService`, Client `Windows/Rebirth.luau`, `RebirthFx.luau`, `LobbyController/PortalLocks.luau`, `UI/WorldLock.luau`.
- Geändert: `Luck.luau` (Faktor, `capPerRebirth` 0,25), `ProfileOps.rebirth` / `unlockWorlds` (ein Profil, ein Speichervorgang: atomar), Profilfelder `rebirth` und `worlds` (ohne neue Schema-Version), DrawService und PlaytimeService (nur offene Welten), Bestenliste, Lobby-Bretterwand, Menü, HUD, Zieh-UI, Portal-Fenster.
- Simulation Kurz: Jura nach 16 Min., Kreide Tag 3, Eiszeit Tag 6, 1. Rebirth Tag 10, 2. Tag 19, 3. Tag 26, 5. Tag 40.
- Offen: Handel nicht nach Welten gesperrt, Bot-Gegner aus allen Welten, Bestenliste „Sammlung“ fällt nach Rebirth. Nichts in Studio getestet (`-- STUDIO-TEST:`-Stellen).

## Shop-Ausbau mit Robux (Designer-Entscheid 07.12.2026, gebaut 08.12.2026)

Viele Gamepässe und Direktkäufe, alle Preise und IDs in `Config/Monetization.luau` (IDs 0, Platzhalter-Preise
25–4'999 Robux). Doku: `docs/systeme/Monetization.md` Abschnitt 11, Sicherheit `docs/systeme/Sicherheit.md` 4c,
Vertrag `docs/SCHNITTSTELLEN.md` (Ergänzungen Shop-Ausbau).
- Neue Gamepässe: 3× Glück, Doppelte Fossilien, Doppelte XP, Spielzeit-Belohnungen ×2, Rebirth −50 % (wirken nur
  bei von Roblox bestätigtem Besitz). Umbenannt in der Anzeige: VIP, Auto-Ziehen, Schnell ziehen.
- Neue Produkte: Tränke ×2/×5/×10 (15 Min.), Max-Glück (10 Min.), Rebirth ohne Fossilien, Fossilien bis 100'000,
  Server-Glück ×2/×5 (15 Min., für alle im Server), Meteor-Nuke (Einschlag in der Lobby, Dinos 25 s versteinert
  nur als Optik, Käufer Max-Glück + Trophäe, alle anderen ×2 für 5 Min., Abklingzeit 10 Min. pro Server).
- **Glück stapelt multiplikativ** (Designer-Vorgabe): Grundglück (Basis + Siege + Begleiter) × Serie × Rebirth ×
  Pass × Gratis-Boost × Trank × Max-Glück × Server × Event (`Luck.stacking`). Der Gratis-Boost "2× Glück" stapelt
  jetzt mit dem Pass. Simulation neu geschrieben (`docs/balancing.md`, nur die Rebirth-Abschnitte ändern sich).
- Neu: `MonetizationService/Boosts.luau`, Client `ShopFxController/` (Banner, Meteor, Versteinern),
  `MenuController/BoostHud.luau`, `BoostInfo.luau`, neue Shop-Reiter. Neues DisplayOrder-Band "Ansagen" 40–49.
- Geändert: `Luck.compute`, DrawService (alle Faktoren, `activeBoosts`), BattleService (Fossilien/XP ×2),
  InventoryService (Verkauf ×2), PlaytimeService (×2, `getOddsLines`), RebirthService (Rabatt, Skip), Odds.
- Offen: Pack-Bündel (Gratis-Pack wartet, darf nicht in `ProcessReceipt`); ältere Pässe (2× Glück, Öffnen-Pässe,
  VIP) wirken weiter schon nach dem Kauf-Ereignis (Sitzung), nicht erst nach der Bestätigung; Rebirth-Faktor F
  wirkte vor dem Deckel doppelt (behoben mit mega fast-paced 08.12.2026: F nur noch im Produkt);
  Server-Glück endet mit dem Server; `PolicyService` (Länder ohne Paid Random Items) fehlt; Preise nur aus der
  Config, nicht live aus dem Creator Hub.

## Mega fast-paced (Designer-Vorgabe 08.12.2026)

Erster Rebirth nach höchstens 15 Min., danach Durchgänge 16 / 19 / 22 / 27 … bis ca. 63 Min. (Sim Kurz, ohne
Käufe). Doku: `docs/systeme/Rebirth.md`, Zahlen `docs/balancing.md` 17, Werte alt -> neu
`src/shared/Config/OPEN_VALUES.md` (Abschnitt „Mega fast-paced“), Vertrag `docs/SCHNITTSTELLEN.md`.
- **12 Etappen** (4 Welten × I/II/III, `Config/Worlds.luau`): Arten je Seltenheit nach Kampfwert verteilt
  (schwächste in I), fehlende Seltenheiten geliehen; Bonus II ×1,1 / III ×1,25 (Kampfwert, über
  `Shared.Data.getStageStatFactor` in Leveling, Fighters, Matchmaking). Schwellen = Anteil × Deckel × F, skalieren
  mit dem Rebirth. Portal-Fenster mit Etappen-Tabs, Lobby-Schilder „Ab X Glück“ mit Rebirth-Zahl.
- **Glück:** F = 1,25^r wirkt genau einmal (der doppelte F ist behoben); Deckel 1'500 × min(1,2^r, 5); erspieltes
  Glück aus Siegen (250) UND Zügen (10 pro Zug, `profile.rebirth.draws`). Secret-Deckel 1 zu 4'000 (Welle C: 1 zu 3'000).
- **Rebirth:** ein Druck (Remote `Request`, Prepare/Confirm entfernt), Bedingung Eiszeit III, Preis 150 ×
  (1 + 0,3·r) × 1,08^r. Gesperrt bei Kampf, Handel, Ziehung (klare Meldung). HUD-Knopf „Rebirth bereit!“
  (Attribut `RebirthReady`). Gratis-Dinos aus der Spielzeit kommen beim Rebirth einmal zurück in den Briefkasten.
- Simulation `tools/sim/progression.py`: Etappen, Glücks-Züge, Rebirth-Läufe in 1-Minuten-Schritten bis 12 Spielstunden,
  Tabellen Rebirth 1–10, Etappen-Öffnung, „Was hat man nach 15 Min. / 1 / 3 / 10 Std.“, Prüfung der Etappen-Aufteilung.
- Offen: alles ungetestet in Studio (STUDIO-TEST-Marken); Vielspieler-Durchgänge 3–5 hängen am Preis; parallel lief
  ein UI-Stil-Agent im Client (gemischte Diffs in DrawUI/Menu-Dateien vor dem Commit gemeinsam prüfen).

## Welle A: Pets (Designer-Entscheid 08.12.2026, Agent A2)

Die 3 ausgerüsteten Dinos heissen „Pets“ (vorher „Begleiter“; Code-Namen bleiben). Sie geben nur noch Münzen (neue
Hauptwährung, Münzen-Wirtschaft von A1), **kein Glück mehr**. Doku `docs/systeme/Companions.md` (5, 5a), Werte
`docs/balancing.md` 18.6–18.9, `OPEN_VALUES.md` (Abschnitt „Welle A: Pets“), Vertrag `docs/SCHNITTSTELLEN.md`.
- **Münzen/s** = Basis je Seltenheit (0,5 / 1 / 2,5 / 6 / 25 / 250 / 2'500) × Level (+2 %/Level) × Variante (bis ×12)
  × Hybrid ×2 (`Economy.coins.petIncome`, Formel `Companions.getPetIncome`). Gutschrift auf dem Server alle 5 s über
  `Data.addCoins(..., "pets")`, Server-Zeit, höchstens 15 s pro Gutschrift, nur wenn nicht AFK (PlaytimeService).
- **Offline: nichts** (`offlineCap` 0, Hebel eingebaut). Begründung: Vorgabe „aktive Spielzeit“, Münzen verfallen beim
  Rebirth, kein AFK-Farmen.
- **4. Platz ab Rebirth 10** (`Companions.rebirthBonusSlots`), auch zusätzlich zur Pass-Stufe, höchstens 20.
- **Gamepässe** „5/10/20 Pet-Plätze“: Texte neu, Wirkung Münzen; Chancen-Anzeige mit Hinweis und Münzen/s je Seltenheit.
- **Glück:** `Luck.compute` ohne Begleiter-Glück (Felder bleiben 0), Welten-Glück nur Basis + Siege + Züge,
  `CompanionService.getLuckBonus` = 0.
- **Client:** `CompanionController/CoinFx.luau`: „+X Münzen/s“ über eigenen Pets, „Pausiert“ bei AFK, schwebende „+N“.
- Offen: Studio-Test (Companions.md 8, Punkte 10 und 11); Team-Fenster und Zieh-UI zeigen noch Begleiter-Glück
  (UI-Agent); Pass 20 + Rebirth 10 bleibt 20. `PlaytimeService.isAfk` von A1 ergänzt.

## Welle A: Münzen-Wirtschaft (Designer-Entscheid 08.12.2026, Agent A1)

Neue Hauptwährung **Münzen** (Profilfeld `coins`, `Data.addCoins/spendCoins/getCoins`, Signal `Data.CoinsChanged`).
Fossilien bleiben Zweitwährung für Labor, Rebirth und Sonderpacks. Werte `docs/balancing.md` 18.1–18.5,
`OPEN_VALUES.md` (Abschnitt „Welle A: Münzen-Wirtschaft“), Vertrag `docs/SCHNITTSTELLEN.md`.
- **Verkauf in Münzen:** 5 / 20 / 80 / 300 / 2'500 / 50'000 / 1'000'000 je Seltenheit, Variante ×2 bis ×60, Hybrid ×2.
  Keine Fossilien mehr aus dem Verkauf.
- **Kämpfe:** Sieg 2'000 / Niederlage 500 / Raid 5'000 / Raid verloren 1'000 Münzen, mindestens 3 Min. (Sieg) bzw.
  45 s (Niederlage) Pet-Einkommen. Fossilien 100 / 30 (vorher 2 / 0), Glück pro Sieg 1'000 (vorher 250).
  Sim (Kurz): Eiszeit III nach 8 Min., 1. Rebirth nach 12 Min., Durchgänge 10–44 Min. bis Rebirth 10.
- **Rebirth** setzt Münzen auf 0, Fossilien bleiben (Texte im Rebirth-Fenster).
- **Auto-Ziehen gratis** nach 60 Min. aktiver Spielzeit über alle Tage (`playtime.total`): Profil-Flag
  `unlocks.AutoOpen`, kein Gamepass; wird von selbst gesetzt und bleibt beim Rebirth.
- **Client:** Remote `Inventory.Coins`, Client-State `coins` und `coinsDelta` (`MenuController/State`). Die Münzen-Pille
  im HUD baut der UI-Agent.
- `PlaytimeService.isAfk(player)` für das Pet-Einkommen (A2).
- Offen: Studio-Test (STUDIO-TEST-Marken in PlaytimeService); keine Münzen-Senke bis Welle B (Packs für Münzen; erledigt, siehe Welle B: Packs);
  Auto-Ziehen-Pass im Shop ausblenden, wenn freigeschaltet (`Draw.State.autoOpenUnlocked`); Verkaufspreis im Client noch
  mit Fossil-Zeichen; Gamepass „Doppelte Fossilien“ wirkt nur noch auf Kampf-Fossilien.

## UI-Stil-Runde (Designer-Vorgabe 08.12.2026: „sehr simpel, schön, robloxartig“)

Nur Darstellung, Funktionen und Remotes unverändert. Stil-Regeln: `docs/systeme/Menus.md` Abschnitt 2a.
- **Zentral:** `UI/Theme.luau` (kräftige Farben, FredokaOne für Titel und Zahlen, Gotham für Text, Text-Outline,
  Rarity-Rand, -Glow, -Verlauf, Animationswerte), `UI/Kit.luau` (runde Knöpfe mit dickem dunklem Rand, Verlauf und
  Federn; Fenster mit Titelband, grossem rotem X und Pop-in; neu `Kit.bounce/popIn/shine/pulse/icon/iconButton/statPill/
  confetti/topInset/outline/gradient`), `Config/UiIcons.luau` (Emoji je Symbol, leere Plätze für Bild-IDs).
- **Fenster:** Menüs (Shop, Labor, Inventar, Team, Lexikon, Einstellungen, Saison-Pass, Bestenlisten, Handel, Park,
  Rebirth), HUD neu (Pillen oben inkl. Münzen mit „+X/s“, runde Knöpfe links, Ziehen/Kampf unten, „Rebirth bereit!“
  leuchtet), Boost-HUD und Spielzeit rechts, Zieh-UI (Portal mit Etappen-Reitern, Enthüllung, Konfetti), Lobby-Schilder
  (PortalLocks), Kampf-HUD und Ergebnis.
- **Werkzeug `tools/uiview/`** (Python/Pillow, venv von modelgen): zeichnet die ScreenGuis aus dem nachgebauten Kit vor
  dem Lobby-Bild der Spawn-Kamera (lobbyview). Aufruf `"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B
  tools/uiview/uiview.py --list | <namen> --device pc|phone|both --out <ordner>`. Angenähert und im Bild beschriftet:
  Schrift-Ersatz (Arial Rounded statt FredokaOne, Segoe statt Gotham), Windows-Emoji, 3D-Vorschau als Forma-Bild,
  Animationen als Standbild, Roblox-Leiste und Spielerliste nachgemacht.
- **Nachgezogen für Welle A:** „Begleiter“ heisst in allen angezeigten Texten „Pets“; Team-Reiter Pets mit „+X Münzen/s“
  (statt Glück-Bonus), Portal-Fenster ohne Zeile „Begleiter“; HUD-Münzen-Pille (`coins`, schwebende „+N“ bei
  `coinsDelta`) mit Marke „+X/s“; Verkaufspreis mit 🪙; Shop zeigt Auto-Ziehen „Freigeschaltet“ bei
  `autoOpenUnlocked`; Text „Doppelte Fossilien“ (nur Kämpfe); Kampf-Ergebnis mit Münzen- und Glück-Kachel;
  Rebirth-Fenster mit „🪙 X Münzen weg“.
- Offen: alles ohne Studio-Test (STUDIO-TEST-Marken, Liste in Menus.md Abschnitt 9 Punkt 15). Am PC deckt die
  Roblox-Spielerliste rechts oben die Besitzer-Marke im Kampf-HUD des Gegners (Spielerliste im Kampf ausblenden oder
  Spalte tiefer setzen, offen).

## Welle B: Packs (Designer-Entscheid 08.12.2026, Agent B1)

Erste Münzen-Senke. Werte und Begründung `docs/balancing.md` 19, UI-Spec `docs/systeme/Draw.md` 6, Vertrag
`docs/SCHNITTSTELLEN.md` („Ergänzungen Welle B: Packs“), `OPEN_VALUES.md` („Welle B: Packs“).
- **7 Münzen-Packs** `CoinPack1`–`CoinPack7` (7'500 bis 12 Mio. Münzen, Stufe 6/7 seit Welle C 4 / 12 Mio., 3–12 Karten, Glück ×3–×50, Deckel ×1–×5).
  Pool hängt an der Stufe (Trias I bis Trias III … alle 12 Etappen), NICHT an den eigenen Etappen: Packs sind die
  Abkürzung, gebremst durch Preis und Münzen-Reset beim Rebirth. Hebel `Packs.requireStageUnlocked` (aus).
- **3 Spezial-Packs** gegen Fossilien (IDs wie bisher, 250 / 1'200 / 5'000), Etappe frei wählbar (nur offene),
  neu mit eigenem Deckel ×2 / ×3 / ×5 für Legendär, Mythisch, Secret (`capMultiplier`, löst balancing 15.4 Punkt 1).
- **Server:** Remote `Draw.GetPacks` (Shop-Liste), `BuyPack(packId, portalId?)`, Kauf unteilbar über
  `Data.exchange` (`spendCoins` bzw. `spend`). Profil `stats.packsOpened` für die Bestenliste (B2).
- **Sim** (Kurz, mit Rebirth): Stufe n+1 zur Halbzeit leistbar in Durchgang 1 / 4 / 8 / 10 / 13 / 18 / 24; kaufender
  Spieler öffnet 51 Packs in 1 Std., 190 in 10 Std.; Pet-Einkommen +4 % bis +18 %, keine Explosion.
- Offen: Client-Shop (UI-Agent, nach Draw.md 6); Robux-Pack-Bündel nicht gebaut (Entwurf „Pack-Guthaben“,
  balancing 19.5); Studio-Test (Reveal mit `portal = nil`); Saison-Pass darf nur Spezial-Packs vergeben.

## Welle B: Bestenlisten und Wochen-Champion (Designer-Entscheid 08.12.2026, Agent B2)

Doku `docs/systeme/Leaderboards.md` (Formeln, Wochen-Job, Budget, UI-Spezifikation, Studio-Test), Vertrag
`docs/SCHNITTSTELLEN.md` („Ergänzungen Welle B: Bestenlisten“), `OPEN_VALUES.md` („Welle B: Bestenlisten“).
- **9 Listen:** Meiste Siege, Seltenster Dino (neu), Meiste Münzen (neu, je verdient), Beste Siegquote (neu, Promille
  ab 50 Kämpfen), Meiste Kämpfe (neu), Meiste Packs (neu), Seltenste Sammlung, Höchstes Dino-Level, Meiste Rebirths.
  Die vier alten bleiben. "Seltenster Dino" = Seltenheit × 100 + Variante × 10 + Hybrid 5, Höchstwert je besessen
  (`stats.bestRarityScore`, überlebt den Rebirth).
- **Wochen-Listen:** eigener OrderedDataStore je Liste und Woche (Montag 00:00 UTC), Allzeit-Listen bleiben für die
  Anzeige. Wochenwert = Zuwachs, Wochen-Höchstwert oder Wochen-Quote (Eintrag `extra.LeaderboardWeek`).
- **Wochen-Champion:** 15–25 Min. nach Wochenende liest ein Server die Top 3 (+ Gleichstand) und schreibt sie per
  `UpdateAsync` in `DinoLB_WeeklyWinners_v1` (Wochen-Schlüssel = Sperre, erster Server gewinnt). Lieferung beim
  Beitritt oder sofort ins Abhol-Fach: zufälliger Legendärer aus allen Welten in Gold, Level 1, Trophäe pro Gewinn,
  Merker `extra.WeeklyChampion` (genau einmal).
- **Budget:** 18 Slots pro Spieler, Takt-Deckel 120 Schreibvorgänge/min (43 % bei 50 Spielern), 300 s pro Slot,
  Merker gesammelt alle 30 s ins Profil, `topCount` 50.
- **Lobby:** 9 Tafeln in zwei Reihen (5 + 4), Halle 57 Studs breit (vorher 58), ca. 35 hoch.
- Geändert: `LeaderboardService` (init, Scores, neu Weekly), `Config/Leaderboards`, `Config/Lobby` (Halle),
  `LobbyService/BoardHall`, `PlaytimeService` (Abhol-Fach-Einträge mit Variante/Champion, `addMailboxEntry`,
  `notify`), `Data/ProfileOps` (`stats.coinsEarned`), `Data/Migrations` (Abhol-Fach-Felder), `Types/Profile`.
- Offen: Client-Anzeige Allzeit/Woche und `display`-Texte (UI-Agent, Spezifikation in Leaderboards.md); Studio-Test
  (Wochen-Abschluss mit zwei Servern, Halle neben der Arena); ~~Rest-Risiko Handel beim "Seltensten Dino"~~ (behoben
  Welle C, Sicherheit S13).

## Welle C: Sicherheit und Balancing (08.12.2026, Agent C2)

Sicherheit `docs/systeme/Sicherheit.md` 4d (Befunde S13–S18, Studio-Checks G1–G6), Balancing `docs/balancing.md` 20,
Vertrag `docs/SCHNITTSTELLEN.md` („Ergänzungen Welle C: Sicherheit“), `OPEN_VALUES.md` („Welle C“). Ungetestet.
- **Review** von Münzen, Verkauf, Pack-Kauf, Fusion, Pets, Rebirth, Wochen-Champion, Spielzeit, Handel, Remotes:
  kein Weg zu doppelten Münzen oder Dinos (alles atomar über `Data.exchange`/`ProfileOps`, Rate-Limits da).
- **Behoben S13 (MITTEL):** getauschte Dinos bekommen `traded = true` (`ProfileOps.applyTrade`) und zählen nicht für
  „Seltenster Dino“ und das Wochen-Level. Vorher konnte eine Gruppe einen Secret reihum tauschen (Gleichstand = alle
  Wochen-Champion).
- **Behoben S14 (MITTEL):** „Meiste Kämpfe“ zählt nur belohnte Kämpfe (`stats.rewardedBattles`, BattleService),
  Siegquote = belohnte Siege / (belohnte Siege + alle Niederlagen). Vorher füllten zwei Konten mit Sofort-Aufgabe die
  Wochen-Listen.
- **S15 (MITTEL, Design):** Tasten-Makro hält Pets aktiv, Pet-Münzen über Nacht. Designer-Entscheid 08.12.2026:
  bleibt, wie es ist (keine 10-Min.-Aktivitätspflicht; dafür Offline-Einkommen 1 Std., Welle D). S16/S17 niedrig
  (Auto-Ziehen AFK, Gleichstände), S18 Info.
- **Balancing:** Secret-Deckel 1 zu 4'000 → 1 zu 3'000 (erstes Secret mit Rebirth Kurz 6,9 → 6,2 Std.), Packs
  Stufe 6/7 6 / 20 Mio. → 4 / 12 Mio. (erster Kauf Stufe 7: 37,4 → 20,8 Std.), Rebirth-Preis `linear` 0,3 → 0,4
  (Durchgänge Kurz 12 / 10 / 12 / 21 / 30 / 30 / 32 / 45 / 43 / 60 Min., Delle bei 5 weg). Erster Rebirth 12 Min.,
  nach 1 Std. 4 Rebirths, Mythisch 65 %, 104 von 124 Arten. Pack-Verkaufswert höchstens 48 % des Preises.
- Geändert: `Data/ProfileOps`, `Data/Migrations`, `Types/Profile`, `LeaderboardService/Scores`, `BattleService`,
  `Config/Leaderboards`, `Config/Luck`, `Config/Economy`, `Config/Rebirth`; Docs Sicherheit, Leaderboards,
  balancing, SCHNITTSTELLEN, speichern, OPEN_VALUES.
- Offen: Durchgang 2 kürzer als 1 (Spielzeit-Belohnungen 15/25 Min.); Glück pro Sieg 1'000 bleibt
  Designer-Frage; Studio-Checks G1–G6.

## Welle D: Rebirth-Traits und Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026, Agent D)

Doku `docs/systeme/Traits.md` (neu), `docs/systeme/Rebirth.md`, `docs/systeme/Companions.md` 5, Sicherheit
`docs/systeme/Sicherheit.md` 4e, Balancing `docs/balancing.md` 21, Vertrag `docs/SCHNITTSTELLEN.md` („Ergänzungen
Welle D“), `OPEN_VALUES.md` („Welle D“). Ungetestet in Studio.
- **Traits:** Bei jedem Rebirth 3 Karten (Gewöhnlich 60 / Selten 25 / Episch 12 / Legendär 3), 1 wählen, bleibt für
  immer, stapelt additiv bis zum Deckel. 24 Traits der Designer-Liste (Sammler nicht im Angebot, es gibt noch keine
  Lexikon-Belohnungen), Dino-Bonus pro Art nach Rolle und Seltenheit. Alle Wirkungen zentral in
  `Config/Traits.luau` (`Traits.getBonuses`): Kampf (Werte, Schaden, Krit, Ladung, Heilung nach K.O., Kombo- und
  Block-Fenster), Ziehen und Packs (Seltenheit, Gold/Shadow, Pack-Rabatt), Pets, Fossilien pro Sieg, Fusion, XP.
- **Ablauf:** Server würfelt beim Rebirth, speichert das Angebot im selben Profil-Schritt (kein Neu-Würfeln bei
  Rejoin), Remote `Rebirth.ChooseTrait(index, expectedId)`. „Später“ möglich, dann ist der nächste Rebirth gesperrt
  (`traitPending`). Alte Spielstände holen fehlende Wahlen nach (`traitPicks`).
- **Client:** Wahl-Fenster `MenuController/TraitPick.luau` (3 grosse Karten in Seltenheitsfarbe), im Rebirth-Fenster
  Hinweis „Trait wählen“ und Panel „Deine Traits“, „!“ am Rebirth-Knopf. uiview `trait_pick`, `rebirth`.
- **Pet-Offline-Einkommen:** beim Beitritt Pet-Rate × min(Offline-Zeit, 1 Std.) (`Economy.coins.petIncome`
  `offlineMaxSeconds` 3600), Meldung „Willkommen zurück! Deine Pets haben X Münzen verdient“. Server-Zeitstempel,
  Lesen und Löschen in einem Schritt, kleinere von gespeicherter und aktueller Rate (nichts über den Rebirth).
- **Simulation:** erster Rebirth 12 Min. (unverändert, der erste Trait kommt danach); nach 1 Std. 4 Traits, 86 %
  haben eine Episch-Karte gesehen. Traits verschieben die Kurve kaum (Rebirth 20 höchstens 1–2 % früher). Offline:
  Kurz-Spieler bekommen am Tag 30 ca. 59 % ihrer Münzen offline (Normal 26 %, Hardcore 11 %).
- Offen: Matchmaking/Bots kennen die Traits nicht; „+X/s“ einzelner Pets im Client ohne Trait; Studio-Tests
  (STUDIO-TEST-Marken, Sicherheit H1–H4).

## Welle E: Regel-Umbau Rebirth, Pets, Spielzeit (Designer-Entscheide NEUBAU_ENTSCHEIDE.md, 08.12.2026, Agent E)

Doku `docs/systeme/Rebirth.md` 0 und 5a, `docs/systeme/Companions.md` 5b, `docs/systeme/PlaytimeRewards.md` 0,
`docs/systeme/Traits.md` 6a, `docs/systeme/Inventory.md` (Mehr Platz), Sicherheit `docs/systeme/Sicherheit.md` 4f,
Balancing `docs/balancing.md` 22, Vertrag `docs/SCHNITTSTELLEN.md` („Ergänzungen Welle E“), `OPEN_VALUES.md`
(„Welle E“). Nur Server, Config, Sim und Doku; **der Client ist nicht angepasst** (Neubau P1-UI nach den
UI-Spezifikationen in den System-Dokus). Ungetestet in Studio, kein Commit.
- **Rebirth:** Münzen weg, Fossilien bleiben (minus Preis). Alle Dinos und Hybride bleiben (Team, Pets, Park,
  Favoriten), fallen auf Level 1 / XP 0. Glück zurück mit Start-Glück (10 % des neuen Deckels: 180, 220, 260 …).
  Traits bleiben, Zonen zurück auf Trias I. Vorher→Nachher als Daten (`State.preview`), Bestätigungsfenster-Texte,
  Fortschrittsbalken. „Überspringen“ (Robux 99, Produkt `RebirthFill`, ID 0) füllt das Glück bis zum Deckel.
  Gesperrt auch während Pack-Kauf und offenem Robux-Fenster.
- **Pets:** Münzen UND Glück je Pet-Profil (Schatzsucher/Jäger/Allrounder/Glücksbringer nach Rolle). Pet-Glück als
  Faktor in `Luck.compute`, höchstens +100 % (×2), nicht für die Zonen. Remote `Companion.EquipBest`.
- **Spielzeit:** pro Server-Sitzung (Rejoin innerhalb 30 Min. setzt fort, kein Gewinn durch Rejoin). 5 Min. Münzen,
  10 Trank 5 Min., 15 50 Fossilien, 20 mehr Münzen, 25 Trank 10 Min., 30 Auto Open 30 Min., 60 zufälliger Gamepass
  bis zum Verlassen (nur Arbeitsspeicher). „Alle überspringen“ (Robux 149, `PlaytimeSkipAll`). Alte UTC-Tag-Stände
  werden beim ersten Laden ins Abhol-Fach verrechnet.
- **Mehr Platz** für Fossilien (10 Stufen à +25, 40 … 2'500), **Trait neu würfeln** (Robux 40, `TraitReroll`),
  Trait-`level` in den Payloads.
- **Simulation:** 1. Rebirth nach 12 Min., Durchgänge 12 / 14 / 20–24 / 29–30 / 35–37 / 45–47 Min. (wachsend);
  nach 1 Std. 3 Rebirths, 103–104 von 124 Arten, Mythisch 44–52 %, Secret 1,2–1,4 %; Secret nach 3 Std. 13–17 %,
  nach 10 Std. 73–85 %.
- Offen: Client-Neubau, Produkt-IDs, Studio-Tests (Sicherheit W1–W6, Rebirth 12–15, Spielzeit 12–16),
  Werte in `OPEN_VALUES.md` („Welle E“).

## Welle C: Client-UI (08.12.2026, Agent C1)
- Shop-Reiter "Packs" aus `Draw.GetPacks`. Zwei Gruppen (Münzen-Packs Stufe 1–7, Fossil-Packs). Pro Pack Preis in der richtigen Währung, Karten, Glück × und Pool. Nicht leistbare Packs zeigen "Dir fehlen …", gesperrte "Erst ab {Etappe}". Fossil-Packs mit Etappenwahl. Kauf über `Draw.BuyPack` mit Notices. Nach dem Kauf lädt die Liste neu.
- Bestenlisten-Fenster mit Allzeit/Woche, Countdown bis `weekly.endsAt`, "Gewinner der Vorwoche", eigener Platzierung und `display`-Texten (Rückfall auf `value`). Lobby-Tafeln zeigen `display`; Seltenheits-Liste mit breiter Wert-Spalte.
- Pack-Enthüllung zeigt den Pack-Namen. Raster mit gleichmässigen Reihen (max. 6 pro Reihe, 8 Karten = 4 + 4). Münzen-Packs mit `portal = nil` zeigen die Welt pro Karte.
- Wochen-Champion-Meldung als goldener Toast (9 s).
- Etappen-Leiste I/II/III unten in jedem offenen Welt-Portal (PortalLocks, lokal): offen grün, gesperrt grau mit Schloss, beste Etappe mit Goldrand.
- Werkzeuge: uiview mit sieben neuen Ansichten; lobbyview kennt Etappen-Schwellen (`Worlds.stages`), Etappen-Leiste und Tafel-Halle in zwei Reihen.
- Offen (Studio): Scroll nach Neuladen der Packs, Lesbarkeit der Etappen-Leiste, Enthüllung mit `portal = nil`, breite Wert-Spalte auf 10-Studs-Tafel. BoardHall: Pokale verdecken aus Augenhöhe die Fusszeile der unteren Tafel-Reihe.

## Noch offen (Auswahl, Details in `docs/ABGLEICH.md` Teil C)

- **Studio-Test** von allem (erste Priorität). Danach Handy-Leistung messen.
- Roblox-IDs für Gamepässe, Produkte und Sounds (alle 0 bzw. leer).
- Lautstärke dauerhaft speichern (heute nur Sitzung, kein Settings-Remote).
- Designer-Entscheide oben (3, 4 Wirtschaft; 9 IDs; 10 Saisonstart).

## Technik und Test

- Nichts ist in Roblox Studio getestet. Rojo 7.4.4 ist über Rokit installiert (`C:\Users\Gamin\.rokit\bin\rojo.exe`, noch nicht im PATH). Das Rojo-Studio-Plugin ist installiert. Verbindung mit Studio ist möglich (`rojo serve`, dann Plugin „Connect“).
- `rojo build default.project.json -o <Datei>` und `python -I tools/sim/check_requires.py` laufen fehlerfrei (letzter Stand nach der Fehler-Runde C, 07.12.2026).
- Ein Luau-Compiler ist nicht vorhanden. Prüfungen waren Struktur-Checks, grep und Lesen.
- Test-Checklisten: `docs/systeme/*.md` (Abschnitt Studio-Test) und `docs/speichern.md`.
- Wochenlimit: Reset am 07.12.2026 um 09:00 UTC.
- **Regel:** Scripts nur in den Dateien ändern. Studio-Änderungen werden von Rojo nicht zurückgeschrieben und beim nächsten Sync überschrieben.

## Wie weitermachen

1. Diese Datei lesen. Prüfen: `git status`, `git log -1`.
2. Änderungen der Fehler-Runden A, B und C committen, falls der Designer zustimmt.
3. Erster Studio-Test: `rojo serve`, Plugin "Connect", Spiel starten, Ausgabe auf Fehler prüfen (alle Dienste laden in `pcall`, Fehler erscheinen nur als Warnung). Dann die STUDIO-TEST-Stellen und `docs/ABGLEICH.md` abarbeiten.
4. Designer-Entscheidungen klären (siehe oben), IDs eintragen (Gamepässe, Produkte, Sounds).
