# Gemeinsamer Kontext für alle Agenten (Dino-Kartenspiel, Roblox)

Projektordner: `C:\Users\Gamin\DinoKartenspiel`

- `docs/KI-Prompt_Dino-Spiel.md` – alle Designentscheidungen. Verbindlich. Keine Systeme dazuerfinden (kein Pity, kein Kartenfuser, keine Mutationen, keine Eier, keine Events).
- `docs/Agenten-Aufteilung_Dino-Spiel.md` – wer was baut (37 Aufgaben in 4 Wellen).
- `docs/rex_generator.py` – Generator der Rex-Vorlage (212 Teile, Forma-Format). Läuft mit `python -I docs/rex_generator.py` und schreibt `rex7.forma` ins aktuelle Verzeichnis. Forma-CLI ist installiert (`forma eval --scene --out x.glb x.forma`).

## Technik

- Roblox Studio, Code in Luau, Sync mit Rojo. Rojo 7.4.4 ist über Rokit installiert (`C:\Users\Gamin\.rokit\bin\rojo.exe`, Prüfung: `rojo build default.project.json -o <Datei>`). Sonst nichts herunterladen oder installieren, nur Dateien schreiben.
- Rojo-Zuordnung (`default.project.json`):
  - `src/shared` → `ReplicatedStorage.Shared` (ModuleScripts, Client und Server)
  - `src/server` → `ServerScriptService.Server`
  - `src/client` → `StarterPlayer.StarterPlayerScripts.Client`
- Dateiendung `.luau`. ModuleScripts `Name.luau`, Server-Skripte `Name.server.luau`, Client-Skripte `Name.client.luau`. Ein Ordner mit `init.luau` wird zum ModuleScript.
- `--!strict` wo sinnvoll. Bezeichner im Code auf Englisch, alle Texte für Spieler auf Deutsch.
- Server entscheidet alles, was Wert hat. Der Client zeigt nur an.
- Keine externen Pakete (kein Wally). Was gebraucht wird, selbst schreiben.

## Namensregeln (alle Agenten gleich!)

- Dino-ID = wissenschaftlicher Name in PascalCase ohne Leer- und Sonderzeichen: `Tyrannosaurus rex` → `TyrannosaurusRex`, `Velociraptor` → `Velociraptor`. Hybrid-ID = Hybridname: `Rexatops`.
- Portale: `Trias`, `Jura`, `Kreide`, `Eiszeit` (seit 07.12.2026: Känozoikum-Tiere, keine Dinosaurier, im Spiel wie Dinos behandelt).
- Seltenheits-IDs: `Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret` (Anzeige: Gewöhnlich, Ungewöhnlich, Selten, Episch, Legendär, Mythisch, Secret).
- Varianten-IDs: `None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow`.
- Farbrollen (11, wie beim Rex): `g` Hauptfarbe, `gl` Hell, `gd` Dunkel, `gdd` Sehr dunkel, `b` Bauch, `bd` Bauch dunkel, `p` Maul rosa, `pd` Maul dunkel, `w` Zähne/Krallen, `k` Pupille, `am` Auge.

## Ordner und Zuständigkeit (Welle 1)

| Agent | darf schreiben |
|---|---|
| 1 Projektgerüst + Konfig | `default.project.json`, `rokit.toml`, `README.md`, `.gitignore`, `src/shared/Config/**`, leere Ordner-Platzhalter, `src/server/Main.server.luau`, `src/client/Main.client.luau` |
| 2 Stats & Fakten | `src/shared/Data/**`, `docs/balancing.md` |
| 3 Bauteil-Bibliothek | `tools/modelgen/**`, `src/shared/ModelData/**`, `src/shared/Modules/DinoBuilder.luau`, `docs/modelle.md`, `build/**` |
| 4 Spielstand | `src/server/Data/**`, `src/shared/Types/Profile.luau`, `docs/speichern.md` |

Fremde Dateien nur lesen. Nichts committen.

## Offene Werte

Jeder Agent setzt für offene Punkte einen Standardwert, legt ihn in eine Konfig-Tabelle und listet ihn in seiner Rückmeldung auf.
