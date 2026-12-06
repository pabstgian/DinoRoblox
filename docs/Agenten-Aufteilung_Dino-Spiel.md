# Agenten-Aufteilung: Dino-Kartenspiel (für /teamagent)

Grundlage: `KI-Prompt_Dino-Spiel.md` (alle Entscheidungen zum Spiel) und die Rex-Vorlage (Generator-Skript im Tab "Rex-Vorlage" des Game-Design-Dokuments).

Annahmen:
- Das ganze Spiel laut KI-Prompt wird gebaut: Luau-Code für Roblox Studio (per Rojo synchronisiert) plus alle Modelle (Forma oder Blender).
- Nicht enthalten: Events, Dino-Rennen, Drachen und mythische Kreaturen (kommen später).
- Läuft lokal auf dem Computer mit Roblox Studio, damit Dateien bleiben und in Studio getestet werden kann.

Gleiche Welle = läuft gleichzeitig. Höhere Welle = startet erst, wenn die Vorgänger geprüft sind.

| # | Welle | Aufgabe | Agent | Modell | Effort | Warum | hängt ab von |
|---|---|---|---|---|---|---|---|
| 1 | 1 | Projektgerüst (Rojo) + zentrale Konfig-Tabellen: Seltenheiten, Varianten, Glück, Serien, Preise, Dino- und Hybrid-Listen | general-purpose | sonnet | high | bekanntes Muster | – |
| 2 | 1 | Stats, Seltenheit, Spezialfähigkeit und echter Fakt für 100 Dinos + 100 Hybride | general-purpose | opus | high | Balancing braucht Urteil | – |
| 3 | 1 | Rex-Generator → Bauteil-Bibliothek (Wirbelsäule, Köpfe, 2/4 Beine, Flügel, Flossen, Hörner, Platten, Segel) | general-purpose | opus | high | Design für 200 Modelle | – |
| 4 | 1 | Spielstand speichern (Profil, Inventar, Sitzungssperre, keine Datenverluste, kein Duplizieren) | general-purpose | fable | high | Datenverlust/Duping schwer zu finden | – |
| 5–14 | 2 | Dino-Modelle in 10 Paketen nach Körperbau: grosse Theropoden, Raptoren, Sauropoden, Ceratopsier, Panzer-Dinos, Ornithopoden, Flugsaurier, Meeresreptilien, Trias, Rest | general-purpose ×10 | sonnet | high | Muster steht durch Vorlage | 3 |
| 15 | 2 | Ziehsystem server-seitig: Portale, Seltenheit, feste Varianten, Glück, Serien-Glück, Triple/Auto/Fast Open | general-purpose | opus | high | Kern-Logik, muss fair sein | 1, 4 |
| 16 | 2 | Kampfsystem server-seitig: Auto-Battle, Spezial-Ladung, Super, Blocken 50 %, K.O.-Reihenfolge, HP | general-purpose | fable | high | Netzwerk-Timing + Schummelschutz | 1, 2, 4 |
| 17 | 2 | Handel mit Bestätigung, ohne Duplizieren | general-purpose | fable | high | klassische Exploit-Stelle | 4 |
| 18 | 2 | DNA-Labor: Fusion, Eltern werden verbraucht, Kosten in Zweitwährung | general-purpose | sonnet | high | klar umrissen | 1, 4 |
| 19 | 2 | Leveln bis 999, XP-Kurve, sichtbares Wachstum, Fossilisieren | general-purpose | sonnet | high | klar umrissen | 1, 4 |
| 20 | 2 | Robux: Gamepasses, Glückstrank, Begleiter-Slots 5/10/20, Zweitwährung, Saison-Pass, Chancen-Anzeige | general-purpose | opus | high | Kaufabwicklung muss sicher sein | 4 |
| 21 | 2 | Begleiter in der Lobby (3 gratis, folgen, passiver Glücksbonus) | general-purpose | sonnet | high | Standard-Pet-System | 1, 4 |
| 22 | 2 | Dino-Park/Museum + Besuchen | general-purpose | sonnet | high | bekanntes Muster | 4 |
| 23 | 2 | Lexikon + 3 Bestenlisten (Siege, seltenste Sammlung, höchstes Level) | general-purpose | sonnet | high | bekanntes Muster | 4 |
| 24 | 3 | Matchmaking (versteckter Stärkewert) + Bot-Gegner nur als Ersatz | general-purpose | opus | high | Fairness-Logik | 16 |
| 25 | 3 | Zieh-UI: 7 Seltenheits-Animationen, Varianten-Effekte, Server-Ansage | general-purpose | opus | high | Wow-Effekt, viel Feinschliff | 15 |
| 26 | 3 | Kampf-UI: Kreis-Kombos, Block-Timing, Leisten, Siegesanimationen | general-purpose | opus | high | Kern-Spielgefühl | 16 |
| 27 | 3 | Lobby-Hub im Klotz-Stil: Portale, Labor, Park, Handel, Shop, VIP-Lounge, Bestenlisten-Tafeln | general-purpose | sonnet | high | Aufbau nach Plan | 1 |
| 28 | 3 | Menüs: Inventar, Team-Auswahl, Shop, Saison-Pass, Handelsfenster, Labor | general-purpose | sonnet | high | Standard-UI | 15, 17, 18, 20 |
| 29–33 | 3 | 100 Hybrid-Modelle in 5 Paketen à 20, aus Teilen beider Eltern | general-purpose ×5 | sonnet | high | Kombinieren nach Muster | 3, 5–14 |
| 34 | 3 | Animationen pro Körperbau: Laufen, Stehen, Angriff, Spezial, Treffer, K.O., Sieg | general-purpose | opus | high | schwierig ausserhalb von Studio | 5–14 |
| 35 | 4 | Sicherheits-Review des ganzen Codes (Exploits, Duping, Datenverlust) | general-purpose | fable | high | tiefe Analyse über viele Dateien | alle |
| 36 | 4 | Balancing-Review (Chancen, Glück-Wirtschaft, Level-Kurve bis 999, Hybride) | general-purpose | opus | high | Urteil über das Gesamtsystem | alle |
| 37 | 4 | Abgleich gegen KI-Prompt und Game-Design-Dokument: fehlt etwas, ist etwas zu viel? | general-purpose | sonnet | high | Vergleichsarbeit | alle |

Summe: 37 Agenten (4 × Fable, 10 × Opus, 23 × Sonnet). Welle 2 hat 19 Agenten (Limit 20).

## Hinweise

- Kein Agent darf gleichzeitig mit einem anderen dieselben Dateien bearbeiten. Die Modell-Pakete und die System-Aufgaben arbeiten in getrennten Ordnern.
- Animationen (Aufgabe 34) sind ausserhalb von Roblox Studio unsicher und müssen eventuell in Studio nachgebaut werden.
- Offene Werte (Chancen, XP pro Kampf, Fusionskosten, Boss-Raid-Belohnungen, Name der Zweitwährung, Name des Spiels) setzen die Agenten als Standard und listen sie am Ende auf.
- Kosten: 37 Agenten verbrauchen viel Kontingent. Mit `--plan` lässt sich die Einteilung vorher nochmals anzeigen.

## Start (lokal, im Projektordner)

Beide Dateien in den Projektordner legen, dann in Claude Code:

```
/teamagent Baue das Spiel laut KI-Prompt_Dino-Spiel.md, nach der Einteilung in Agenten-Aufteilung_Dino-Spiel.md
```
