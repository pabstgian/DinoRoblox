# Abgleich gegen den KI-Prompt (Agent 37, Welle 4)

Stand: 07.12.2026. Geprüft wurde `docs/KI-Prompt_Dino-Spiel.md` Punkt für Punkt gegen `src/` und `docs/`. Es wurde kein Code geändert. Nichts wurde in Roblox Studio ausgeführt. Es gibt keinen Luau-Compiler. Alle Aussagen stammen aus Lesen, grep und kleinen Zählskripten. `rojo build default.project.json` läuft fehlerfrei. Was nur in Studio entschieden werden kann, ist mit **STUDIO-TEST** markiert.

## Ergebnis in einem Satz

Von 106 Zeilen sind 79 umgesetzt, 16 teilweise, 7 vom Designer bewusst geändert und 4 "zu viel". Nichts fehlt ganz. Die Verkabelung hat keinen harten Fehler, aber fünf lose Enden (Teil B). Die grössten Lücken sind kein Code-Mangel, sondern fehlende Eingaben und Tests: Roblox-IDs, Sounds, Studio-Test (Teil C, Nr. 1 bis 3).

## Lesehilfe

Stufen:

- **umgesetzt**: Der Code macht, was der Prompt verlangt.
- **teilweise**: Ein Teil ist da, ein Teil fehlt oder ist nicht verdrahtet.
- **fehlt**: Nichts davon im Code.
- **zu viel**: Im Code, aber im Prompt nicht verlangt.
- **Designer**: Der Designer hat den Prompt bewusst geändert (siehe `docs/STAND.md`, `docs/balancing.md`). Das ist kein Fehler.

Abkürzungen in der Spalte Fundstelle (alle Pfade unter `src/`, Zeilennummern vom 07.12.2026):

- `Cfg/` = `shared/Config/`
- `GData/` = `shared/Data/`
- `SData/` = `server/Data/`
- `Svc/` = `server/Services/`
- `Ctl/` = `client/Controllers/`
- `Menü/` = `client/Controllers/MenuController/`

## Teil A: Anforderung, Status, Fundstelle, Hinweis

### 1. Auftrag, Gefühl, Zielgruppe

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 1 | Kernablauf Ziehen, Leveln, Team, Kampf, Belohnung, bessere Karten | umgesetzt | `Svc/DrawService/init.luau:714-760`, `Svc/BattleService/init.luau:629-700`, `Cfg/Luck.luau:244` | Die Kette ist im Code geschlossen: Der Kampf schreibt Sieg, Serie, Währung, XP und Pass-XP gut. Nur gelesen, nicht gespielt. |
| 2 | Lobby verbindet alles (Portale, Kampf, Labor, Park, Handel, Bestenlisten, Shop, VIP) | umgesetzt | `Cfg/Lobby.luau:176-188` (12 Zonen), `Ctl/DrawUIController/init.luau:845-856`, `Ctl/BattleUIController/init.luau:1696`, `Menü/init.luau:414-440` | Alle 12 Zonen sind auf dem Server gebaut und im Client angemeldet. Vier statt drei Portale (Nr. 18). |
| 3 | Ziehen fühlt sich wie ein Glücksmoment an, Show wird mit der Seltenheit grösser | umgesetzt | `Ctl/DrawUIController/RarityShow.luau:94-471` | Sieben eigene Shows, siehe Nr. 19. |
| 4 | Kämpfe schnell, laut und lesbar; Können zählt | umgesetzt | `Svc/BattleService/Engine.luau:1564-1651`, `Cfg/Battle.luau:30-90` | Kombo, Block und Super laufen auf dem Server. Der "laute" Teil fehlt ohne Sound (Nr. 96). |
| 5 | Sammlung als Stolz: Park, Lexikon, Begleiter | umgesetzt | `Svc/ParkService/init.luau`, `Svc/LexiconService/init.luau`, `Svc/CompanionService/init.luau` | Alle drei Systeme vorhanden und verdrahtet. |
| 6 | Fortschritt immer sichtbar (Wachstum, Serien-Glück, Bestenlisten) | teilweise | `Cfg/Leveling.luau:64,226-236`, `Shared/Modules/DinoBuilder.luau:181-205` | Wachstum nach Level ja. Fossil-Grössenbonus und Live-Wachstum fehlen (V1, V3). |
| 7 | Touch, Maus und Controller gleich gut | teilweise | `Ctl/BattleUIController/init.luau:873-893`, `Ctl/BattleUIController/Settings.luau:93-98`, `Ctl/DrawUIController/init.luau:520-554,979` | Kampf und Zieh-UI haben Gamepad-Tasten und Auswahl. Die Menüs unter `Menü/` haben keine eigene Controller-Logik, nur die Roblox-Standardauswahl. STUDIO-TEST. |
| 8 | Texte auf Deutsch | umgesetzt | `Cfg/Lobby.luau:193`, `Cfg/Battle.luau:401`, `Cfg/Draw.luau:81` | Alle gefundenen Texte sind Deutsch (Schweizer Schreibweise ohne ß). |

### 2. Art Style und Modelle

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 9 | Blocky Low-Poly: Quader, wenige flache Farben, Muster als aufgesetzte Blöcke | umgesetzt | `shared/ModelData/Dinos/` (124 Dateien), `shared/ModelData/Hybrids/` (50), `shared/Modules/DinoBuilder.luau` | Modelle kommen aus `tools/modelgen`. Nicht in Studio angesehen. |
| 10 | Rex-Vorlage als Massstab: 150 bis 250 Teile, 11 Farbrollen, gleicher Bauplan | umgesetzt | `docs/modelle.md`, `docs/STAND.md` (Abschnitt Modell-Überarbeitung) | Einige Modelle liegen nahe 250 Teile. Die Teilezahlen wurden hier nicht nachgezählt. |
| 11 | Seltene Dinos übertrieben gross | umgesetzt | `Cfg/Rarities.luau:57-159`, `Cfg/ModelSizes.luau:20-34`, `shared/Modules/DinoBuilder.luau:181-205` | Faktor 1.0 bis 3.3 nach Seltenheit, zusätzlich pro Dino änderbar. |
| 12 | Grössenschild über dem Kopf mit Name, Seltenheit, Variante | teilweise | `Ctl/DrawUIController/CardView.luau:264-270`, `Ctl/ParkController/init.luau:179-180`, `Svc/DrawService/init.luau:657` | Schild nur auf der Karte und am Park-Sockel. Kein Schild über dem 3D-Modell bei Begleitern (`Ctl/CompanionController`), in der Arena oder in der Lobby. Im Kampf stehen Name, Seltenheit und Variante nur in der Leiste (`Ctl/BattleUIController/Hud.luau:645-668`). |
| 13 | Varianten ändern nur Farbe und Material | umgesetzt | `shared/Modules/DinoBuilder.luau:82-146,540-604` | Regenbogen: `setHueShift` in Karte, Arena, Begleiter, Park (`Ctl/BattleUIController/Arena.luau:1016`, `Ctl/CompanionController/init.luau:820`, `Ctl/ParkController/init.luau:520`). |
| 14 | Animationen: Laufen, Stehen, Angriff, Spezial, Treffer, K.O., Sieg; Teile getrennt | umgesetzt | `shared/Animations/Actions.luau`, `shared/Animations/Locomotion.luau`, `docs/systeme/Animations.md` | Prozedural (Gelenk-Formeln), keine Assets. Säugetiere laufen mit Dino-Plänen (`docs/STAND.md`, Runde 2). STUDIO-TEST. |
| 15 | Eigene Designs, nichts aus anderen Spielen nachbauen | Designer | `docs/STAND.md` (Abschnitt Eiszeit-Portal) | Der Designer erlaubte ARK als Inspiration und verzichtete auf Fantasy-Kreaturen. |

### 3. Karten ziehen, Seltenheiten, Varianten, Glück

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 16 | Gratis-Zug alle 3 Sekunden | umgesetzt | `Cfg/Draw.luau:12`, `Svc/DrawService/init.luau:714-760` | Der Server prüft den Cooldown mit 0,15 s Toleranz (`Cfg/Draw.luau:18`). |
| 17 | Pech gibt schlechte Karten, Glück nur durch Kämpfe, kein Pity | umgesetzt | `Cfg/Luck.luau:230-262`, `SData/ProfileOps.luau:673` | Glück stammt aus `battle.luckWins`. Kein Pity-Code gefunden. |
| 18 | Drei Zeitportale mit eigenem Pool | Designer | `Cfg/Portals.luau:3-9` | Vier Portale: 15 Trias, 31 Jura, 55 Kreide (mit Beelzebufo), 23 Eiszeit = 124 Tiere. |
| 19 | Sieben Seltenheiten, je eine Zieh-Animation | umgesetzt | `Ctl/DrawUIController/RarityShow.luau:94,106,134,165,194,268,374,465-471` | Gewöhnlich bis Secret je eine Funktion. Lila Blitze, Goldstrahl, Meteor, Regenbogenstrahl sind gebaut. |
| 20 | Chancen 1:2, 1:8, 1:40, 1:250, 1:2000, 1:25000, 1:500000 | Designer | `Cfg/Rarities.luau:53,70,87,104,121,138,155` | Jetzt (fast-paced 07.12.2026) Rest, 1:5, 1:20, 1:50, 1:5000, 1:3 Mio., 1:150 Mio. (vorher bis 1:3 Mrd.; `docs/balancing.md` 15). |
| 21 | Server-Ansage bei seltenen Zügen | umgesetzt | `Cfg/Rarities.luau:130,147,164`, `Svc/DrawService/Announcer.luau:171-207`, `Cfg/Draw.luau:57` | Ab Legendär. Secret geht sofort und ohne Warteschlange an alle. |
| 22 | Secret: Musik stoppt, ganzer Server sieht Regenbogenstrahl | teilweise | `Ctl/DrawUIController/RarityShow.luau:374`, `Ctl/DrawUIController/Banners.luau:88`, `Ctl/DrawUIController/Settings.luau:142-152` | Der Strahl ist gebaut. Das Projekt hat keine Musik, also gibt es nichts zu stoppen (Nr. 96). |
| 23 | Varianten mit festen Chancen 1:25 bis 1:25000 (fast-paced 07.12.2026: 1:10 bis 1:6000) | umgesetzt | `Cfg/Variants.luau:47,56,65,74,83,92,123` | Ein Wurf pro Karte. |
| 24 | Glück wirkt nie auf Varianten, Varianten nur durch Ziehen, kein Fuser | umgesetzt | `Cfg/Luck.luau:262`, `Cfg/Lab.luau:34,124` | Die Fusion setzt die Variante auf None. |
| 25 | Variante als Zusatzeffekt auf der Zieh-Animation | umgesetzt | `Ctl/DrawUIController/VariantFx.luau:294-316` | Gold, Diamond, Shadow, Neon, Galaxy, Rainbow. |
| 26 | Serien-Glück 3/5/10/20 Siege gleich x1,2 / x1,5 / x2 / x3, Niederlage setzt zurück | umgesetzt | `Cfg/Luck.luau:68-73`, `SData/ProfileOps.luau:673` | Boss-Raid-Siege zählen nicht für die Serie (`Cfg/Battle.luau:164`). |
| 27 | Begleiter geben passiv Glück | teilweise | `Cfg/Luck.luau:99-107`, `Svc/CompanionService/init.luau:199,242`, `Cfg/Companions.luau:50` | Der Deckel 10 wird schon von einem Epic-Begleiter erreicht. Die Slot-Gamepässe 5/10/20 bringen dann kein Glück (`docs/balancing.md:321`). Designer-Entscheid 2 offen. |
| 28 | Glückszahl, Serien-Multiplikator und Boni jederzeit sichtbar | umgesetzt | `Menü/Hud.luau:180-245`, `Ctl/DrawUIController/PortalWindow.luau:199-221`, `Svc/DrawService/init.luau:1178` | Gesamtglück oben im HUD, Aufschlüsselung im Portal-Fenster. |
| 29 | Triple Open, Auto Open, Fast Open | umgesetzt | `Cfg/Draw.luau:15,24,47`, `Svc/DrawService/init.luau:714-716,914-930,979` | Der Server prüft den Gamepass-Besitz. Die Gamepass-ID ist 0 (Teil C, Nr. 1). |
| 30 | 2x Glück (Gamepass) | umgesetzt | `Cfg/Luck.luau:80`, `Cfg/Monetization.luau:47-53` | Wirkt nur auf die Seltenheit. |
| 31 | Glückstrank, Einzelkauf, 30 Minuten | umgesetzt | `Cfg/Luck.luau:85-95`, `Cfg/Monetization.luau:177-183`, `Menü/Windows/Shop.luau` | Stapelt nicht, Kauf verlängert. Produkt-ID ist 0. |
| 32 | Chancen jedes Portals immer erreichbar, bei bezahlten Zufallsitems vor dem Kauf | umgesetzt | `Ctl/DrawUIController/OddsPanel.luau:82,261-340`, `Svc/MonetizationService/Odds.luau:51-117`, `Menü/Windows/Shop.luau:9-14` | Knopf "Chancen" im Portal-Fenster. Der Server antwortet mit `oddsRequired`, wenn der Client die Chancen nicht gesehen hat. |

### 4. Dinos und Karten

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 33 | 100 Dinos in drei Portalen | Designer | `Cfg/Portals.luau:3-9`, `GData/DinoStats.luau` | 124 Einträge in 4 Portalen. IDs in Config, Daten und ModelData stimmen überein (per Skript verglichen). |
| 34 | Seltenheiten sinnvoll verteilt, ikonische Dinos eher selten | Designer | `GData/DinoStats.luau`, `docs/balancing.md:79` | Mythisch und Secret sind echte Dinos. Jedes Portal hat jede Stufe. |
| 35 | Fantasy-Versionen für Mythisch und Secret (Meteor-Rex) | Designer | `GData/FantasyDinos.luau` (leer), `Cfg/Portals.luau` (`fantasyDinoIds` leer) | Der Designer hat entschieden, keine Fantasy-Dinos zu bauen. Reste im Code: V4 (entfernt in Fehler-Runde C). |
| 36 | Stats sichtbar: HP, Angriff, Verteidigung, Tempo, Spezial, Level, Seltenheit, Variante | umgesetzt | `Menü/DinoPanel.luau:6,394`, `Ctl/DrawUIController/CardView.luau:7` | Auch in Inventar und Handel (`Menü/Windows/Trade.luau:105`). |
| 37 | Stärkewert für das Matchmaking bleibt versteckt | umgesetzt | `Svc/MatchmakingService/Strength.luau:63-99`, `Svc/MatchmakingService/init.luau:260-285` | Das Status-Remote enthält keinen Stärkewert. Im Client kommt "strength" nur als Hybrid-Beschreibung (`Menü/Windows/Lab.luau:282`) und Effektstärke vor. |
| 38 | Karte: 3D-Vorschau, Name, Zeitalter, Seltenheit, Variante, Level, Stats, Spezial, echter Fakt | umgesetzt | `Ctl/DrawUIController/CardView.luau:5-7,122-127,233-279`, `GData/DinoStats.luau` (124 Fakten) | 3D-Vorschau im ViewportFrame. Jeder der 124 Einträge hat einen Fakt. |

### 5. Hybride (DNA-Labor)

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 39 | 2 Dinos zu einem Hybriden, sichtbare Mischung, in einem Bereich stärker | umgesetzt | `Svc/LabService/init.luau:107-196`, `GData/HybridStats.luau`, `shared/ModelData/Hybrids/` | Passive und Spezialfähigkeiten wirken in der Engine (`Svc/BattleService/Engine.luau:120-195`). Nicht einzeln für alle 50 geprüft. |
| 40 | 100 Hybride | Designer | `Cfg/Hybrids.luau:3,99` | Nur 50 Hybride (Auswahl der 50 auffälligsten). 14.12.2026: 100 Hybride (51–100 neu, andere Eltern als im Prompt). |
| 41 | Hybrid-Namen zentral änderbar | umgesetzt | `Cfg/Hybrids.luau:7-96` | Ein Eintrag pro Hybrid mit `displayName`. |
| 42 | Fusion verbraucht beide Eltern und kostet Zweitwährung | umgesetzt | `Svc/LabService/init.luau:160`, `Cfg/Economy.luau:35` | Kosten 250 Fossilien. Entscheid 3 offen: bei 2 pro Sieg sind das rund 125 Siege (`docs/STAND.md`). |
| 43 | Erste Fusion: Enthüllungs-Animation und Lexikon-Eintrag | umgesetzt | `Svc/LabService/init.luau:158,194-196`, `Menü/Windows/Lab.luau:370-398` | `firstTime` löst `playReveal` aus. |
| 44 | Nicht gelistete Kombination ergibt nichts, das Labor zeigt es vor dem Bestätigen | umgesetzt | `Svc/LabService/Evaluate.luau:316-330`, `Svc/LabService/init.luau:107-112` | Lab.Preview prüft ohne etwas zu verändern. |

### 6. Leveln und Prestige

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 45 | Dinos bekommen XP aus Kämpfen | umgesetzt | `Cfg/Economy.luau:27-28`, `Svc/BattleService/init.luau:629-700` | Alle Teamdinos bekommen XP, auch bei Niederlage (40). |
| 46 | Beim Level-Up wächst das Modell sichtbar | teilweise | `Cfg/Leveling.luau:226-236`, `Svc/LevelingService/init.luau:237-263`, `Menü/init.luau:359` | Das Modell ist beim nächsten Aufbau grösser. Der Client hört nicht auf `Leveling.XpGained`, also gibt es keine Live-Wachstums-Animation (V3). |
| 47 | Prestige Fossilisieren: Max-Level, Trophäe, dauerhafter Bonus | umgesetzt | `Cfg/Leveling.luau:74-92`, `Svc/LevelingService/init.luau:354-549`, `Menü/Actions.luau:99-120` | Zwei Schritte mit Bestätigung. +10 Prozent auf die Kampfwerte. Das sichtbare +5 Prozent Modell fehlt (V1). |
| 48 | Max-Level 999, XP-Kurve zentral | umgesetzt | `Cfg/Leveling.luau:49-58,107-160` | `xpForLevel` mit baseXp 25, growth 0.15, exponent 1.3. |

### 7. Kampfsystem

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 49 | 3 Dinos pro Spieler, einer auf dem Feld | umgesetzt | `Cfg/Battle.luau:19`, `Svc/BattleService/init.luau:879-910,1440-1480` | `checkTeam` und `SetTeam` prüfen genau 3, keine Doppelten, nicht im Handel. |
| 50 | Normale Angriffe laufen automatisch | umgesetzt | `Cfg/Battle.luau:25`, `Svc/BattleService/Engine.luau:1433` | Takt 1,8 s, Tempo verkürzt ihn. |
| 51 | Spezial lädt nach Seltenheit, etwa 5 Sekunden | umgesetzt | `Cfg/Rarities.luau:58,75,92,109` | 5 bis 6 s je Stufe. |
| 52 | Leuchtende Kreise der Reihe nach tippen, genauer gleich mehr Schaden | umgesetzt | `Svc/BattleService/Combo.luau:57-110`, `Cfg/Battle.luau:66-70`, `Ctl/BattleUIController/ComboView.luau:218`, `Svc/BattleService/Engine.luau:1564` | Perfekt 1,0 / Gut 0,65 / Verpasst 0,25. Der Server bewertet, der Client zeigt nur an. |
| 53 | Gelungene Kombos laden Super mit eigener Animation | umgesetzt | `Cfg/Battle.luau:73-90`, `Svc/BattleService/Engine.luau:1651`, `shared/Animations/Actions.luau` | Der Spieler löst die Super selbst aus (Remote "Super"), sobald die Leiste voll ist. |
| 54 | Nach K.O. kommt der nächste, ohne Dino verliert man | umgesetzt | `Cfg/Battle.luau:261`, `Svc/BattleService/Engine.luau` | Die Super-Leiste bleibt zwischen den Dinos erhalten (`Cfg/Battle.luau:73`). |
| 55 | Seltene Dinos: stärkere Spezial, längere und schwierigere Muster | umgesetzt | `Cfg/Rarities.luau:58-160` (`comboCircles`, `comboWindowScale`) | Mehr Kreise und kleinere Fenster bei höherer Seltenheit. |
| 56 | Blocken: 1 s Vorwarnung rot, richtig getimt 50 Prozent weniger Schaden | umgesetzt | `Cfg/Battle.luau:30-60`, `Svc/BattleService/Engine.luau:1607-1640`, `Ctl/BattleUIController/Hud.luau:488` | Schutz gegen Dauerdrücken (Sperre 2 s). |
| 57 | HP bleiben im Kampf, danach alle wieder voll, keine Verletzungen | umgesetzt | `Svc/BattleService/Fighters.luau`, `shared/Types/Profile.luau` | Kampfwerte werden pro Kampf neu berechnet. Kein Verletzungsfeld im Profil. |
| 58 | Kein Wechsel, kein Konter, keine Begleiter im Kampf | umgesetzt | `shared/Battle/Events.luau:70-130`, `Ctl/CompanionController/init.luau:9` | Kein Wechsel-Remote. Begleiter blenden sich bei `InBattle` aus. |
| 59 | Kreis-Muster zufällig | umgesetzt | `Svc/BattleService/Combo.luau:57-85`, `Cfg/Battle.luau:290-312` | Der Server würfelt Ort und Abstand mit seinem Zufallsgenerator. |
| 60 | Steuerung auf Handy, PC und Konsole gleich | umgesetzt | `Ctl/BattleUIController/init.luau:873-893`, `Ctl/BattleUIController/Settings.luau:93-98` | Tippen, Leertaste/F, Taste A. Block Q, R1, L1. Super R, Y. |
| 61 | Sechs Siegesanimationen, auswählbar | umgesetzt | `Cfg/Battle.luau:93-102`, `Ctl/BattleUIController/init.luau:809-816,1395`, `Menü/Windows/Settings.luau` | Auswahl über `Battle.SetVictoryAnimation`. |
| 62 | Lesbar: HP, Ladebalken, Super-Leiste, nächster Dino, Schadenszahlen, Kombo-Bewertung | umgesetzt | `Ctl/BattleUIController/Hud.luau:414,645-668,924-926`, `Ctl/BattleUIController/ComboView.luau:15-18` | STUDIO-TEST: Lesbarkeit auf kleinen Handys. |
| 63 | Kampf dauert etwa 1 bis 2 Minuten | teilweise | `Cfg/Battle.luau:22,271-277`, `docs/balancing.md` | Zielwert 60 bis 120 s, Raserei und Hartlimit 300 s. Nur als Rechnung belegt, nicht gespielt. |

### 8. Matchmaking und Modi

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 64 | Versteckter Stärkewert aus Level, Seltenheit, Variante, Hybrid | umgesetzt | `Svc/MatchmakingService/Strength.luau:63-99`, `Cfg/Matchmaking.luau:41-49` | Fossil-Bonus zählt mit. |
| 65 | Suche findet ähnlich starken Gegner | umgesetzt | `Cfg/Matchmaking.luau:51-64` | Fenster 5 Prozent, alle 5 s plus 5 Prozent, höchstens 25 Prozent. |
| 66 | 500 gegen 501: der 501er gewinnt öfter, nicht immer | umgesetzt | `Cfg/Battle.luau:264-267`, `Svc/BattleService/Engine.luau` | Können (Kombo, Block) entscheidet mit, dazu 5 Prozent Schadensstreuung. Nur als Modell belegt. |
| 67 | Bots nur ohne Gegner, ähnlich stark, glaubwürdig mit Fehlern | umgesetzt | `Cfg/Matchmaking.luau:66-90`, `Svc/BattleService/Bot.luau:38-57`, `Svc/MatchmakingService/BotTeam.luau` | Bot nach 25 s Suche, Fehlerquote 15 Prozent pro Kreis bei Können 0,5. |
| 68 | Modus 1v1 gegen Spieler | umgesetzt | `Cfg/Battle.luau:109-113`, `Svc/BattleService/init.luau:1479-1500` | Läuft über `MatchmakingService.join`. |
| 69 | Modus Freundeskampf | umgesetzt | `Cfg/Battle.luau:354-358`, `Cfg/Battle.luau:111` | Ohne Belohnung (Schutz gegen Win-Trading, Entscheid 6). |
| 70 | Modus Boss-Raid, mehrere Spieler gegen einen Boss | umgesetzt | `Cfg/Battle.luau:150-253`, `shared/Battle/Events.luau` (JoinRaid, LeaveRaid) | 2 bis 4 Spieler. Belohnungen sind Standardwerte. |

### 9. Belohnungen, Wirtschaft, Robux

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 71 | Siege bringen Glück, Zweitwährung, XP, Pass-Fortschritt | umgesetzt | `Svc/BattleService/init.luau:629-700`, `Cfg/Economy.luau:23-28`, `Cfg/SeasonPass.luau:93` | Währung 2, XP 120, Pass-XP 50 pro Sieg. |
| 72 | Zweitwährung: wenig pro Sieg, mit Robux kaufbar, kauft bessere Packs | umgesetzt | `Cfg/Economy.luau:23,89-113`, `Cfg/Monetization.luau:112-146` | Wirkt nicht wie gedacht: Verkaufen liefert 99 Prozent der Fossilien (`docs/balancing.md:318`). Entscheid 3/4 offen. |
| 73 | Saison-Pass: Gratis-Spur schwach, Premium stark | umgesetzt | `Cfg/SeasonPass.luau:103-139`, `Svc/SeasonPassService/init.luau`, `Cfg/Monetization.luau:140-146` | Premium-Produkt-ID ist 0. |
| 74 | Gamepasses: 2x Glück, mehr Inventar, VIP, Triple/Auto/Fast, Slots 5/10/20 | umgesetzt | `Cfg/Monetization.luau:47-103,213`, `Cfg/Companions.luau:29-34` | Alle `id = 0`. Ohne echte IDs ist nichts kaufbar (Teil C, Nr. 1). |
| 75 | VIP-Lounge | umgesetzt | `Svc/LobbyService/init.luau:13,94,311-315`, `Svc/LobbyService/VipBuilder.luau`, `Menü/init.luau:430-436` | Zugang nur mit Pass. Ohne Pass öffnet sich das Shop-Angebot. |

### 10. Begleiter, Park, Lexikon, Handel, Bestenlisten

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 76 | Begleiter laufen in der Lobby nach, 3 Slots gratis, 5/10/20 mit Robux | umgesetzt | `Cfg/Companions.luau:25-34`, `Svc/CompanionService/init.luau`, `Ctl/CompanionController/init.luau:191` | Attribut `Companions` vom Server, Client baut nur nach. |
| 77 | Dino-Park, eigener Park, Besuch bei anderen | umgesetzt | `Svc/ParkService/init.luau:631-640`, `Svc/ParkService/PlotBuilder.luau`, `Menü/Windows/Park.luau:109,177` | Park teleportiert zu `LobbySpawn` zurück (`Cfg/Park.luau:197-198`). |
| 78 | Lexikon: alle Dinos, Varianten, Hybride, Silhouette für Fehlendes | umgesetzt | `Svc/LexiconService/init.luau:262`, `Menü/Windows/Lexicon.luau:249,389,589`, `docs/systeme/Lexicon.md:42` | 174 Einträge (124 plus 50), je mit Varianten. Das Lexikon schrumpft nie. |
| 79 | Handel mit Bestätigungsfenster, nichts ändert sich kurz vor dem Bestätigen | umgesetzt | `Svc/TradeService/init.luau:254-263,340-366,1644-1647`, `SData/Trade.luau` | Phasen Locked (3 s) und Confirming. Zwei-Phasen-Commit mit Journal. |
| 80 | Bestenlisten: Siege, seltenste Sammlung, höchstes Level | umgesetzt | `Cfg/Leaderboards.luau:30,37,44`, `Svc/LeaderboardService/init.luau`, `Svc/LobbyService/BoardHall.luau`, `Ctl/LobbyController/Boards.luau` | Drei Tafeln in der Lobby, dazu ein Menü-Fenster. |

### 11. Nicht bauen und Erweiterbarkeit

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 81 | Kein Kartenfuser, keine Mutationen, kein Pity, keine Verletzungen, kein Graben, keine Eier | umgesetzt | grep über `src/` ohne Code-Treffer | Nur Kommentare erwähnen das Verbot. |
| 82 | Keine Events, Rennen, Drachen | umgesetzt | grep über `src/` | Es gibt nur die Haken (Nr. 83). |
| 83 | Events später leicht ergänzbar: limitierte Dinos und Glücks-Multiplikatoren | teilweise | `Cfg/Luck.luau:138-142`, `Svc/DrawService/init.luau:1064`, `Cfg/Battle.luau:382` | Glück-Multiplikator und Belohnungs-Multiplikator sind da. Ein Haken für zeitlich limitierte Dinos im Kartenpool fehlt. |

### 12. Technische Qualität

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 84 | Der Server entscheidet alles, der Client zeigt nur an | umgesetzt | `Svc/DrawService/init.luau`, `Svc/BattleService/Engine.luau`, `Svc/LabService/init.luau`, `Svc/TradeService/init.luau`, `docs/systeme/Sicherheit.md` | Rate-Limits über `Net.rateLimit`. Eine Lücke in der Tiefe: V2. |
| 85 | Speichern: Sammlung, Level, Glück, Serie, Währung, Pass, Park, Lexikon | umgesetzt | `shared/Types/Profile.luau:141-180`, `SData/Sessions.luau:626-690`, `Cfg/Draw.luau:32`, `Cfg/Battle.luau:287` | Autosave alle 60 s, Speichern beim Verlassen und bei BindToClose. Sofort speichern ab Episch und nach jedem Kampf. Gewöhnlich bis Selten warten bis zu 60 s auf den Autosave. |
| 86 | Alle Werte zentral in Konfigurationstabellen | umgesetzt | `Cfg/` (22 `.luau`-Dateien), `Cfg/OPEN_VALUES.md` | `Cfg/init.luau` führt Lab, Lobby, Leaderboards, Packs, Park, Trade nicht auf. Sie werden direkt geladen (so gewollt). Kleine Werte stehen noch in `SETTINGS`-Blöcken der Controller. |
| 87 | Flüssig auf schwachen Handys, viele Begleiter und Park-Dinos | teilweise | `Cfg/Companions.luau:58-107`, `Cfg/Park.luau:111-163`, `Ctl/BattleUIController/init.luau:1452` | Handy-Budgets sind gesetzt (Park, Begleiter, Arena-Qualität). Gemessen wurde nichts. STUDIO-TEST. |

### 13. Situationen, die sauber funktionieren müssen

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 88 | Neuer Spieler: zum ersten Portal führen, erste Karten, Team, fairer erster Kampf | teilweise | `Cfg/Lobby.luau:356-364`, `Ctl/LobbyController/init.luau:404-420`, `Menü/Windows/Team.luau` | Der Wegweiser-Pfeil führt zum Trias-Portal. Das Team baut der Spieler von Hand. Das Tutorial-Feld im Profil (`shared/Types/Profile.luau:172`, `SData/init.luau:595-606`) hat keinen Nutzer. |
| 89 | Weniger als 3 Dinos: kann nicht kämpfen, sieht warum | umgesetzt | `Svc/BattleService/init.luau:295`, `Menü/State.luau:176-193` | Code `notEnoughDinos` mit Text. |
| 90 | Inventar voll: Warnung, Dinos verkaufen oder Plätze kaufen | umgesetzt | `Ctl/DrawUIController/PortalWindow.luau:597-600`, `Svc/DrawService/init.luau:739-745`, `Svc/InventoryService/init.luau:131,214-279` | Warnung schon bei "fast voll". Verkaufen mit Vorschau und Filter. |
| 91 | Gegner verlässt den Kampf: der Rest gewinnt mit voller Belohnung | umgesetzt | `Cfg/Battle.luau:126`, `Svc/BattleService/init.luau:652-664,833-840` | Gegen Missbrauch: 120 s Wiederholungssperre (`Cfg/Matchmaking.luau:62`). |
| 92 | Verbindung bricht beim Ziehen ab, die Karte bleibt gespeichert | umgesetzt | `Svc/DrawService/init.luau:640,760`, `SData/Sessions.luau` | Die Karte ist vor der Antwort im Profil. Ab Episch wird sofort gespeichert. |
| 93 | Handel abgebrochen oder Spieler verlässt: nichts wird übertragen | umgesetzt | `Svc/TradeService/init.luau:1644-1647`, `Svc/BattleService/init.luau:977-979` | `PlayerRemoving` bricht ab. Kampfstart bricht Handel ab. |
| 94 | Auto Open stoppt bei vollem Inventar mit Hinweis | umgesetzt | `Cfg/Draw.luau:50-51`, `Svc/DrawService/init.luau:997-1005`, `Ctl/DrawUIController/init.luau:735` | Grund `autoStoppedFull`. |
| 95 | Server-Ansagen stapeln sich lesbar, überdecken den Kampf nicht | umgesetzt | `Ctl/DrawUIController/Banners.luau:6-8,283-309,392`, `Ctl/DrawUIController/Settings.luau:128` | Im Kampf klein am linken Rand, höchstens 2. |

### 14. Woran man ein exzellentes Ergebnis erkennt, Lieferung

| Nr | Anforderung | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 96 | Sounds: Blauer Strahl mit Sound, Brüllen, Musik stoppt | teilweise | `Ctl/DrawUIController/Settings.luau:105-121` | Alle 13 Sound-Plätze sind leere Texte. Im Kampf, in der Lobby und in den Menüs gibt es gar keinen Sound-Code. Der Designer muss Asset-IDs liefern. |
| 97 | Secret fühlt sich wie ein Server-Ereignis an | teilweise | `Svc/DrawService/Announcer.luau:207`, `Ctl/DrawUIController/RarityShow.luau:374`, `Ctl/DrawUIController/Banners.luau` | Alles Visuelle ist da. Ohne Musik und Sound fehlt die halbe Wirkung. |
| 98 | Jedes Modell sofort erkennbar, Rex-Detailtiefe | teilweise | `docs/STAND.md` (Modell-Überarbeitung, Runde 2) | 124 plus 50 Modelle gebaut. Offen laut STAND: Daspletosaurus und Staurikosaurus-Kopf rex-ähnlich, keine Säuger-Animation. Nichts in Studio gesehen. |
| 99 | Menüs klar, gross genug für Daumen, höchstens zwei Tipps zum Ziel | teilweise | `client/UI/Kit.luau`, `client/UI/Theme.luau`, `Menü/Hud.luau` | Aus dem Code nicht entscheidbar. STUDIO-TEST auf Handy. |
| 100 | Zahlen, Chancen, Boni ehrlich und überall gleich | umgesetzt | `Cfg/Rarities.luau`, `Cfg/Luck.luau`, `Svc/MonetizationService/Odds.luau:43-117` | Eine Quelle (Config), der Server baut die Anzeige. |
| 101 | Liste aller Standardwerte für offene Punkte | teilweise | `Cfg/OPEN_VALUES.md` (147 Zeilen, 6 Abschnitte) | Abschnitte nur für Agent 1, 16, Modelle, Eiszeit, Balancing. Die Werte der Agenten 15, 17 bis 28 stehen nur in den Config-Kopfkommentaren und `docs/systeme/`. Companion-Deckel-Zeile stimmt. |
| 102 | Liste der Stellen, die Modelle oder Animationen brauchen | teilweise | `docs/STAND.md`, `docs/modelle.md`, `docs/systeme/Animations.md` | Keine zentrale Liste. Die Angaben stehen verstreut je Runde. |

### 15. Im Code, aber nicht verlangt

| Nr | Was | Status | Fundstelle | Hinweis |
| --- | --- | --- | --- | --- |
| 103 | Test-Warteschlange mit Bot in BattleService | zu viel | `Svc/BattleService/init.luau:1180-1210,1479-1500`, `Cfg/Battle.luau:359-366` | Läuft nur, falls `MatchmakingService` fehlt. Toter Code im Normalfall. Siehe V4 (entfernt in Fehler-Runde C). |
| 104 | Fantasy-Dino-Pipeline | zu viel | `GData/FantasyDinos.luau`, `Cfg/Portals.luau` (`fantasyDinoIds`), `Svc/DrawService/init.luau:655`, `docs/systeme/Lexicon.md:15` | Leer seit dem Designer-Entscheid. Siehe V4 (entfernt in Fehler-Runde C). |
| 105 | Win-Trading-Schutz (Wiederholungssperre, Freundeskampf ohne Belohnung) | zu viel | `Cfg/Matchmaking.luau:62`, `Cfg/Battle.luau:111` | Begründet. Der Designer kennt es (Entscheid 6, 12). |
| 106 | Tutorial-Profilfeld mit Schritt und Flags | zu viel | `shared/Types/Profile.luau:125-128,172`, `SData/init.luau:595-606` | Kein Leser und kein Schreiber ausserhalb von Data. Siehe Nr. 88. |

## Teil B: Verkabelung

### Was geprüft wurde, ohne Befund

- **Remote-Namen:** Ein Zählskript sammelte alle `Net.event/func/unreliable`-Namen des Servers (73) und alle Client-Aufrufe über `Remotes.listen/invoke/fire` und `Net`. Jeder Client-Aufruf hat ein Gegenstück auf dem Server. Die Battle-Namen kommen aus `shared/Battle/Events.luau` (`System = "Battle"`). `Trade.GetState` wird über `bindFunction` an `Svc/TradeService/init.luau:1644` angelegt.
- **Parameter und Antworten:** Die Handler der Dienste Draw, Inventory, Companion, Lab, Leveling, Matchmaking, Monetization, SeasonPass, Trade, Park, Lexicon, Leaderboard wurden gegen die Aufrufer in `Menü/` und den UI-Controllern gelesen. Reihenfolge und Form stimmen.
- **Dienst zu Dienst:** `BattleService` ruft `Data.recordBattleResult`, `Data.addCurrency`, `LevelingService.addXp`, `MonetizationService.addSeasonXp`, `TradeService.cancelTrade`, `MatchmakingService.join`. Alle Funktionen existieren mit diesen Namen und Parametern. Aufrufe laufen über `getService`/`callService` mit `pcall`.
- **Zonen:** Alle 12 Zonen aus `Cfg/Lobby.luau:176-188` sind gebaut (`Svc/LobbyService/Zones.luau`) und beim `LobbyController.onZone` angemeldet. Portale: `Ctl/DrawUIController/init.luau:849-856` (aus `Config.Portals.order`). Kampf: `Ctl/BattleUIController/init.luau:1696`. Lab, Park, Trade, Shop, Leaderboards, Lexicon, VipLounge: `Menü/init.luau:414-440`. Beide Seiten wiederholen die Anmeldung, falls `LobbyController` noch fehlt.
- **DisplayOrder:** Menü 10 (`client/UI/Theme.luau:119`, `client/UI/Kit.luau:598`). Zieh-UI fest 20 (Fenster), dazu 40 (Enthüllung), 50 (Chancen), 60 (Banner), 65 (Hinweise) (`Ctl/DrawUIController/Settings.luau:21-27`). Kampf-UI 20 (Lobby), 30 (Kampf), 45 (Popup) (`Ctl/BattleUIController/Settings.luau:18-22`). Lobby-Meldung 60 (`Ctl/LobbyController/init.luau:113`). Das passt zur Vorgabe 10, 20, 30. Die Folge steht in V5.
- **Startreihenfolge:** `server/Main.server.luau:30-61` und `client/Main.client.luau:29-60` laden alle Module alphabetisch, rufen danach `:Init()` und dann `:Start()` (je in `task.spawn` und `pcall`). `Svc/BattleService` kommt alphabetisch zuerst und bindet `BindToClose` vor `SData` (`Svc/BattleService/init.luau:70`, `SData/Sessions.luau:690`). Das ist so gewollt, damit abgebrochene Kämpfe nicht als Aufgabe zählen. Die Annahme "Roblox ruft BindToClose in Bindereihenfolge auf" ist ungeprüft (STUDIO-TEST).
- **init-Module:** `default.project.json` bildet nur `src/shared`, `src/server` und `src/client` ab. Jeder Ordner mit `init.luau` wird dadurch zum ModuleScript, jeder Ordner ohne `init.luau` zum Ordner. Der Rojo-Build läuft fehlerfrei.
- **Daten-Abgleich:** Die 124 Dino-IDs und 50 Hybrid-IDs stimmen in `Cfg/Dinos.luau`, `Cfg/Portals.luau`, `GData/DinoStats.luau`, `GData/HybridStats.luau` und `shared/ModelData/` überein.
- **Park und Respawn:** `Svc/ParkService/Teleport.luau` findet `LobbySpawn` nach Tag oder Name (`Cfg/Park.luau:197-198`). `LobbyService` setzt `RespawnLocation` (`Svc/LobbyService/init.luau:231`).

### Verkabelungsfehler

Es gibt keinen harten Fehler (kein falscher Remote-Name, keine falsche Signatur). Diese fünf Stellen sind lose Enden.

**V1. Fossil-Grössenbonus nicht verdrahtet (mittel).**

- Server-Seite: `Cfg/Leveling.luau:226-236` kann `getLevelScale(level, fossilized)`. `Svc/LevelingService/init.luau:163-164,261-274,540-543` rechnet den Fossil-Bonus (+5 Prozent) in `modelScaleFrom/To` ein.
- Client-Seite: `shared/Modules/DinoBuilder.luau:181-205` ruft nur `getLevelScale(level)` ohne Fossil-Flag. Die Aufrufer `Ctl/CompanionController/init.luau:191`, `Ctl/ParkController/init.luau:172` und `Ctl/BattleUIController/Arena.luau:407` kennen das Fossil-Flag gar nicht.
- Folge: Ein fossilisierter Dino ist nie grösser. Das Fossilisieren-Fenster verspricht "ein um 5 Prozent grösseres Modell" (`Svc/LevelingService/init.luau:445`). Der Mangel ist in `Cfg/Leveling.luau:224-225` und `docs/STAND.md` vermerkt.

**V2. Dino-ID-Prüfer nie angeschlossen (niedrig).** **Erledigt in Fehler-Runde C:** `src/server/Main.server.luau` setzt `Data.setDinoIdValidator` vor dem Laden der Services (gültig: `DinoStats`, `HybridStats`).

- Anbieter: `SData/init.luau:154` (`Data.setDinoIdValidator`) und `SData/ProfileOps.luau:64`.
- Aufrufer: keiner in `src/`.
- Folge: Der Spielstand prüft nur das Format einer ID, nicht ob der Dino existiert. Heute erzeugen nur Server-Dienste IDs, darum kein Exploit. Ein Dienst-Fehler könnte aber eine unbekannte ID speichern. Vorschlag: Ein Dienst setzt bei `:Init()` einen Prüfer, der gegen `Data.getKind(id)` in `GData/init.luau:30` prüft (nicht umgesetzt, weil in diesem Auftrag kein Code geändert wird).

**V3. Zwei Level-Remotes ohne Client-Hörer (mittel).**

- Server: `Svc/LevelingService/init.luau:75,77` legt `Leveling.XpGained` und `Leveling.Fossilized` an. Gefeuert wird in `:237` (`xpGained`) und `:549` (`fossilized`).
- Client: `Menü/init.luau:359` hört nur auf `Leveling.LevelUp`. `Menü/init.luau:396` hört auf `SeasonPass.XpGained` (anderes System).
- Folge: Es gibt keine Live-Wachstums-Animation beim Level-Up und keine Fossil-Zeremonie, obwohl der Server die Daten (`modelScaleFrom`, `modelScaleTo`, Trophäe) sendet. Das Ergebnis von `ConfirmFossilize` kommt weiter über die Antwort des Aufrufs an.

**V4. Toter Code aus gestrichenen Entscheiden (niedrig).** **Erledigt in Fehler-Runde C:** Test-Warteschlange, `Companion.SetAll` und alle Fantasy-Reste (Code und `docs/systeme`) entfernt; Details in `docs/SCHNITTSTELLEN.md` (Fehler-Runde C).

- `Svc/BattleService/init.luau:1479-1500,1180-1210` mit `Cfg/Battle.luau:359-366` (Test-Warteschlange) läuft nur, wenn `MatchmakingService` fehlt.
- Fantasy-Dinos: `GData/FantasyDinos.luau` (leer), `Cfg/Portals.luau` (`fantasyDinoIds` leer), `Svc/DrawService/init.luau:655` (`isFantasy`), `Svc/LexiconService/Catalog.luau`.
- Auch `Companion.SetAll` (`Svc/CompanionService/init.luau`) hat keinen Client-Aufrufer (der Client nutzt `Companion.Equip`).
- Folge: Kein Fehler, aber Wartungslast und veraltete Texte (`docs/systeme/Lexicon.md:15`).

**V5. Menü-Meldungen liegen hinter Zieh- und Kampf-UI (mittel, STUDIO-TEST).**

- Menü-ScreenGui `DinoMenus` hat DisplayOrder 10 (`client/UI/Kit.luau:587-598`, `client/UI/Theme.luau:119`). Seine Toasts (`Kit.toast`, `client/UI/Kit.luau:1487`) nutzt `Menü/init.luau:359-396`: Level-Up, Kaufergebnis, Lexikon-Eintrag, Saison-Pass-Stufe.
- Zieh-Fenster 20 und Kampf-UI 30/45 liegen darüber (`Ctl/DrawUIController/Settings.luau:21-27`, `Ctl/BattleUIController/Settings.luau:18-22`).
- Folge: Wer im Zieh-Fenster einen Kauf macht oder nach dem Kampf Level-Ups bekommt, sieht die Meldung vermutlich erst nach dem Schliessen. Dazu liegen die Hinweise der Zieh-UI (65) und die Lobby-Meldung (60) über dem Kampf (30/45). Das Zieh-Fenster schliesst sich bei `InBattle` (`Ctl/DrawUIController/init.luau:1038-1048`). Ob die Hinweise der Zieh-UI und die Lobby-Meldung im Kampf stören, ist nicht geprüft (STUDIO-TEST). Vorschlag: Menü-Toasts in ein eigenes ScreenGui mit hoher Ordnung legen.

**Veraltete Doku (kein Code-Fehler):**

- `docs/STAND.md`: nennt Welle 3 "nicht begonnen" und `docs/systeme/Battle.md` als fehlend. Beides stimmt nicht mehr (alle Controller und die Datei existieren).
- `docs/systeme/Lexicon.md:5,15,71`, `docs/systeme/Leaderboards.md:26,38`: nennen noch Fantasy-Dinos. `docs/systeme/Leveling.md`: alte Summen.
- `docs/AGENTEN_KONTEXT.md:3` nennt den Projektordner `C:\Users\G1an\...`. Der echte Ordner ist `C:\Users\Gamin\DinoKartenspiel`.

## Teil C: Top 15 Lücken nach Wichtigkeit

1. **Alle Roblox-IDs sind Platzhalter 0.** Jeder Gamepass und jedes Produkt hat `id = 0` (`Cfg/Monetization.luau:47-146`, Entscheid 9 in `docs/STAND.md`). Ohne echte IDs kann nichts gekauft werden: keine Robux-Einnahmen, kein Saison-Pass-Premium, keine Slots. Der Designer muss die IDs liefern.
2. **Nichts ist in Studio gelaufen.** Es gibt keinen Luau-Compiler, alle Systeme sind "fertig, ungetestet". Ein einziger Laufzeitfehler beim Start kann ein ganzes System lahmlegen (die Dienste laden in `pcall`, Fehler werden nur gewarnt). Erster echter Test im Studio ist wichtiger als jede neue Funktion. Offene Prüfpunkte stehen als STUDIO-TEST in den Dateien und in diesem Dokument.
3. **Das Spiel ist stumm.** Alle 13 Sound-Plätze der Zieh-UI sind leer (`Ctl/DrawUIController/Settings.luau:105-121`). Im Kampf, in der Lobby und in den Menüs gibt es keinen Sound-Code, keine Musik. Der Prompt verlangt Sound (Blauer Strahl, Brüllen) und "Die Musik stoppt" beim Secret. Dafür braucht es Asset-IDs vom Designer.
4. **Begleiter-Glück-Deckel 10 macht die Slot-Gamepässe wertlos.** `Cfg/Companions.luau:50`: Schon ein Epic-Begleiter (15) erreicht den Deckel. Die Pässe für 5, 10 und 20 Slots (Prompt, Robux-Angebote) bringen dann kein Glück (`docs/balancing.md:321`). Empfehlung der Balancing-Review: 1'000. Entscheid 2 offen.
5. **Die Wirtschaft kippt.** Verkaufen liefert 99 Prozent der Fossilien, "pro Sieg sehr wenig" (Prompt) ist wirkungslos, Packs und Fossilien-Pakete sind fast nichts wert (`docs/balancing.md:318,322`). Fusion kostet 250 (`Cfg/Economy.luau:35`). Entscheide 3 und 4 offen. Davon hängt die Robux-Wirkung ab.
6. **Grössenschild über dem Kopf fehlt am 3D-Modell.** Nur Karte (`Ctl/DrawUIController/CardView.luau:264`) und Park-Sockel (`Ctl/ParkController/init.luau:179`). Der Prompt will es "über dem Kopf" der seltenen Dinos, auch in der Lobby als Begleiter und im Kampf.
7. **Neuer-Spieler-Weg ist halb.** Es gibt den Pfeil zum ersten Portal, aber kein automatisches oder vorgeschlagenes Team und keine Führung durch Team und ersten Kampf. Das Tutorial-Feld im Profil wird nirgends benutzt (`SData/init.luau:595-606`). Prompt: "wird geführt, stellt ein Team zusammen, fairer erster Kampf".
8. **Level-Wachstum und Fossil sind nicht sichtbar verdrahtet (V1, V3).** Der Prompt: "Fortschritt ist immer sichtbar", "Beim Level-Up wächst das Modell sichtbar". Der Server schickt die Daten, der Client hört nicht zu, und der Fossil-Bonus fehlt im `DinoBuilder`.
9. **Haken für zeitlich limitierte Dinos fehlt.** Der Prompt verlangt, Events mit limitierten Dinos später leicht zu ergänzen. Es gibt nur Glücks- und Belohnungs-Multiplikatoren (`Cfg/Luck.luau:138-142`, `Cfg/Battle.luau:382`), keinen Pool-Haken in `Cfg/Portals.luau` oder `Svc/DrawService`.
10. **Menü-Meldungen hinter Zieh- und Kampf-UI (V5).** Level-Ups und Kaufergebnisse bleiben unsichtbar, solange ein höheres Fenster offen ist.
11. **Controller-Bedienung der Menüs fehlt.** Kampf und Zieh-UI haben Gamepad-Tasten und Auswahl. Inventar, Team, Labor, Handel, Shop, Park, Lexikon nutzen nur die Roblox-Standardauswahl. Prompt: "Touch, Maus und Controller gleich gut". STUDIO-TEST mit Gamepad.
12. **Handy-Leistung ist ungemessen.** Park bis 60 Dinos auf dem Desktop (`Cfg/Park.luau:114`), Begleiter bis 30 gleichzeitig (`Cfg/Companions.luau:95`), 150 bis 250 Teile pro Dino, Regenbogen-Farbwechsel mit 20 Hz (`Ctl/DrawUIController/CardView.luau:622`). Die Werte sind Schätzungen. STUDIO-TEST auf einem schwachen Handy.
13. **Kleine Löcher in der Speicher-Tiefe.** Dino-ID-Prüfer nicht angeschlossen (V2). Gewöhnliche bis seltene Züge warten bis zu 60 s auf den Autosave (`SData/DataConfig.luau:94`, `Cfg/Draw.luau:32`). Beim Serverabsturz kann das eine Minute Züge kosten. Prompt: "Nach einem Absturz ... ist nichts verloren." Vorschlag: `saveNowFromRarity` auf "Common" setzen, wenn die DataStore-Last es erlaubt.
14. **Doku und Wertelisten hinken nach.** `docs/STAND.md` und mehrere `docs/systeme/*.md` sind veraltet (siehe Teil B). `Cfg/OPEN_VALUES.md` deckt nur 6 Abschnitte ab. Der Prompt verlangt am Ende "eine Liste aller Standardwerte" und "aller Stellen, die Modelle oder Animationen brauchen". Beides gibt es nur verstreut.
15. **Modelle und Animationen: Feinschliff offen.** Säugetiere laufen mit Dino-Plänen (Knöchelgang, Hüpfen, Aufrichten fehlen), Daspletosaurus und der Staurikosaurus-Kopf sind noch rex-ähnlich, Nothosaurus und Quetzalcoatlus haben Animationsfehler (`docs/STAND.md`). Nichts davon wurde in Studio gesehen. Prompt: "Jeder Dino sofort erkennbar, Detailtiefe des Rex".
