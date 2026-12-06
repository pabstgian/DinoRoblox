# Übergabe: Stand des Dino-Kartenspiels

Stand: 06.12.2026, Projekt `C:\Users\G1an\DinoKartenspiel`. Diese Datei ist für eine neue Session gedacht. Lies zuerst `docs/AGENTEN_KONTEXT.md`, `docs/SCHNITTSTELLEN.md` und `docs/BOSS_NOTIZEN.md`.

## Vorgaben (vom Designer)

- Spielauftrag: `docs/KI-Prompt_Dino-Spiel.md`. Aufteilung: `docs/Agenten-Aufteilung_Dino-Spiel.md` (37 Agenten, 4 Wellen).
- Chancen bis in die Milliarden: Gewöhnlich Rest, Ungewöhnlich 1/10, Selten 1/100, Episch 1/5'000, Legendär 1/300'000, Mythisch 1/300 Mio., Secret 1/3 Mrd.
- Keine Tests in Studio vorerst. Welle 2 ist gestartet.
- Matchmaking (Agent 24) wird später gemacht.
- Keine Events, Dino-Rennen, Drachen, Mythen. Kein Pity, kein Kartenfuser.

## Git

Letzter Commit `ccb5603`. Seit dem Commit liegt viel unversioniert im Projekt. Vorschlag für die neue Session: erst committen (siehe unten), damit nichts verloren geht.

Commits bisher:
- `99b11c1` Grundlage (Prompt, Aufteilung, Rex-Generator)
- `c9b7a3a` Welle 1, Agent 1: Rojo-Gerüst und Konfig
- `c84a2e2` Agent 2: Stats, Spezialfähigkeiten, Fakten
- `ee95343` Agent 4: Spielstand und Handels-Journal
- `fdb7e64` Agent 3: Bauteil-Bibliothek, DinoBuilder
- `4b2dc53` Agenten 5–14: 111 Modelle
- `ccb5603` Chancen bis 3 Mrd., Net-Modul, Schnittstellen Welle 2

Nicht committet (Welle 2):
- `src/server/Services/` (alle 12 Ordner, siehe unten)
- `src/client/Controllers/CompanionController/`, `ParkController/`
- `src/shared/Battle/`, `Config/Lab.luau`, `Leaderboards.luau`, `Packs.luau`, `Park.luau`, `Trade.luau`
- `docs/systeme/` (10 Dokus)
- Änderungen an `Config/Luck.luau`, `Draw.luau`, `Variants.luau`, `Portals.luau`, `Leveling.luau`, `Monetization.luau`, `SeasonPass.luau`, `Companions.luau`, `OPEN_VALUES.md`

Commit-Befehl (PowerShell, im Projektordner):

```powershell
git add -A
git commit -m "Welle 2: Dienste 15, 17-23 und Kampf-Teilstand" -m "Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>"
```

## Welle 1: fertig (Agenten 1–14)

- **Agent 1** Rojo-Gerüst, `default.project.json`, Konfig-Tabellen (Rarities, Luck, Draw, Portals, Dinos, Hybrids, Economy, Leveling, Monetization, Companions, SeasonPass, Battle, Matchmaking). Offene Werte in `Config/OPEN_VALUES.md`.
- **Agent 2** Stats, Seltenheit, Spezialfähigkeit, Fakt für 100 Dinos und 100 Hybride, 11 Fantasy-Dinos (Mythisch/Secret). `src/shared/Data/`, `docs/balancing.md`.
- **Agent 3** Bauteil-Bibliothek `tools/modelgen/` (Python), `build.py`, `DinoBuilder.luau`, Doku `docs/modelle.md`. Vorschauen in `build/preview/`.
- **Agent 4** Spielstand-Dienst `src/server/Data/`: Sitzungssperre, Autosave, Handels-Journal, `processReceipt`. Doku `docs/speichern.md`.
- **Agenten 5–14** Alle 100 Dino-Modelle und 11 Fantasy-Modelle in `tools/modelgen/dinos|fantasy/`, generiert nach `src/shared/ModelData/`. Build: 111 Modelle, alle OK, 156–249 Teile.

Offene Punkte aus Welle 1: Fossil-Grössenbonus nicht im DinoBuilder. Psittacosaurus läuft zweibeinig mit Plan `Ceratopsian`. Mosasaurus, Shonisaurus, Acrocanthosaurus, Guanlong liegen nahe 250 Teilen.

## Welle 2: Stand pro Agent

| # | System | Stand | Hinweis |
|---|---|---|---|
| 15 | Ziehen, Glück, Verkaufen, Packs | fertig, ungetestet | `DrawService`, `InventoryService`. Varianten jetzt mit **einem** Wurf (vorher nacheinander). Begleiter-Glück-Deckel 10, Vorschlag 1'000. |
| 16 | Kampf | **unvollständig** (Agent gestoppt) | Siehe unten |
| 17 | Handel | fertig, ungetestet | `TradeService`. Ruft `BattleService.isInBattle` und `cancelTrade` auf. |
| 18 | DNA-Labor | fertig, ungetestet | `LabService`. Prüfskript: alle 100 Eltern-Paare gefunden. |
| 19 | Leveln, Fossilisieren | fertig, ungetestet | `LevelingService`. XP-Kurve geändert auf 25/0.15/1.3 (999 ≈ 282 Std.). |
| 20 | Robux, Saison-Pass, Chancen-Anzeige | fertig, ungetestet | `MonetizationService`, `SeasonPassService`. Trank-ID `"LuckPotion"`. |
| 21 | Begleiter | fertig, ungetestet | `CompanionService`, `CompanionController`. Liest Attribut `InBattle`. |
| 22 | Dino-Park | fertig, ungetestet | `ParkService`, `ParkController`. Client baut die Dinos. |
| 23 | Lexikon, Bestenlisten | fertig, ungetestet | `LexiconService`, `LeaderboardService` |

### Kampf (Agent 16): was fehlt

Vorhanden in `src/server/Services/BattleService/`: `Engine.luau` (54 KB), `Fighters.luau`, `Combo.luau`, `Bot.luau`, `Signal.luau`. Dazu `src/shared/Battle/` (`Events`, `Rules`, `init`).

Fehlt:
1. **`init.luau`** des Dienstes (Einstiegspunkt, Remotes, Warteschlange). Ohne diese Datei ist der Dienst für `Main.server.luau` nicht ladbar.
2. **Vertragsfunktionen** mit Punkt: `BattleService.isInBattle(player)` und `BattleService.startBattle(spec)`. Mehrere Dienste rufen sie schon auf (Labor, Leveln, Park, Handel).
3. **Attribut `InBattle`** am Spieler setzen und zurücksetzen. Der Begleiter-Controller liest es.
4. Aufruf `TradeService.cancelTrade(player)` beim Kampfstart.
5. Team-Prüfung beim Kampfstart (3 eigene Dinos, nicht im Handel).
6. Abgleich der Remote-Namen mit dem Client (Welle 3, Kampf-UI).

Zusätzlich offen: Matchmaking-Platzhalter (erster freier Gegner), Boss-Raid und Freundeskampf sind nach Auftrag vorgesehen, aber ob sie fertig sind, ist nicht geprüft.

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
6. **Freundeskampf** ohne Belohnung (Schutz gegen Win-Trading).
7. **Bestenlisten-Faktoren** für Varianten (1 / 1,5 / 2 / 3 / 4 / 6 / 10) als Vorschlag.
8. **Chancen-Anzeige** und Kauffenster (10 Minuten).
9. **Gamepass- und Produkt-IDs** sind Platzhalter `0`. Echte IDs braucht es aus Roblox.
10. **Saison 1** startet am 01.12.2026 um 00:00 UTC. Das Datum ist bereits vergangen, bitte prüfen.
11. **Matchmaking-Formel** (`Config/Matchmaking.luau`) passt nicht zur Level-Skalierung. Wird mit Agent 24 neu gemacht.

## Noch nicht begonnen

- **Welle 2 Rest:** Kampf fertigstellen (siehe oben).
- **Welle 3** (Agenten 24–34): Matchmaking (24, Opus), Zieh-UI (25, Opus), Kampf-UI (26, Opus), Lobby-Hub (27, Sonnet), Menüs (28, Sonnet), 100 Hybrid-Modelle in 5 Paketen (29–33, Sonnet), Animationen aller Körperbauten (34, Opus). Zusätzlich fehlt die Lobby, auf die der Park (Lobby-Spawn `LobbySpawn`) und die Bestenlisten-Tafeln warten.
- **Welle 4** (35–37): Sicherheits-Review (Fable), Balancing-Review (Opus), Abgleich mit Prompt und Designdokument (Sonnet).
- **Ergebnisprüfung** der Welle 2 (Vertragsnamen, Doppelpunkt/Punkt, Remote-Namen, Doppelbelegung von Gutschriften bei Begleiter- und Robux-Dienst, die beide Begleiter-Slots setzen).

## Technik und Test

- Nichts ist in Roblox Studio gelaufen. Rojo ist nicht installiert (`rokit.toml` nennt rojo 7.4.4, ungeprüft). Ein Luau-Compiler ist hier nicht vorhanden. Die Prüfungen waren Struktur-Checks und Python-Nachrechnungen.
- Test-Checklisten stehen in den Dokus unter `docs/systeme/*.md` (Abschnitt Studio-Test) und in `docs/speichern.md`.
- Auslastung: Das Wochenlimit war bei ca. 98 % (Stand 06.12.2026), Reset am 07.12.2026 um 09:00 UTC. Extra-Nutzung war aus. Deshalb wurde Agent 16 gestoppt.

## Wie weitermachen

1. Diese Datei lesen, dann committen (siehe oben).
2. Kampf-Dienst fertigstellen: `init.luau`, Vertragsfunktionen mit Punkt, `InBattle`, `cancelTrade`.
3. Designer-Entscheidungen 1–11 klären (siehe oben).
4. Welle 3 starten (Agenten 24–34), dann Welle 4.
