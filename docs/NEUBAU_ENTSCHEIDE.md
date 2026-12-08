# Neubau UI, Map und Kampf: Grundlagen und Designer-Entscheide (08.12.2026)

Der Auftrag steht in `referenzen/UI-und-Map-Neubau_Prompt.md`. Der Ordner `referenzen/` ist lokal und per
`.gitignore` ausgeschlossen, weil er fremde Referenzbilder enthält. Er enthält:
- den Auftrag;
- `KI-Prompt_Dino-Spiel.md` mit den Spielregeln;
- `Dino-Liste_und_Traits.md`;
- unter `Referenzen/` die 12 Referenzbilder. Die `.webp`-Bilder liegen zusätzlich als `.png` daneben.

Wo der Auftrag einem früheren Entscheid widerspricht, gelten die Entscheide unten. Sie wurden am 08.12.2026 nach
dem Auftrag getroffen.

## Rebirth (ersetzt den Entscheid "alles weg, Tresor weg")

| Was | Beim Rebirth |
|---|---|
| Münzen | weg |
| Fossilien (Zweitwährung) | bleiben |
| Dinos und Hybride | bleiben, fallen aber auf Level 1 zurück |
| Glück | wird zurückgesetzt, aber mit Bonus |
| Rebirth-Glücksmultiplikator | bleibt und wächst |
| Traits | bleiben (1 aus 3 pro Rebirth, für immer, stapeln) |
| Ebenen und Zonen | zurück zur ersten Zone (Trias I) |
| Lexikon, Trophäen, Gamepässe, Käufe | bleiben |

- Ein Druck auf "Rebirth" öffnet zuerst die Bestätigung "BIST DU SICHER?". Sie listet, was verloren geht und was
  bleibt.
- Im Kampf, im Handel und während des Ziehens ist der Rebirth gesperrt.

## Map
- 4 Ebenen hintereinander: Trias, Jura, Kreide, Eiszeit. Jede Ebene hat 3 Zonen I/II/III. Das sind die bisherigen
  12 Etappen.
- Die grosse Glückswand steht zwischen den Zeitaltern. Zwischen den Zonen stehen kleinere Glückssperren.
- Die Schwellen kommen weiter aus der Config (`Worlds.stages`) und steigen mit dem Rebirth. Der Server prüft sie.

## Pets (Begleiter)
- Pets geben Münzen UND Glück. Das Verhältnis ist je nach Pet verschieden, zum Beispiel mehr Münzen und dafür
  weniger Glück.
- "Beste ausrüsten" wählt die insgesamt besten Pets.
- Offline-Einkommen: höchstens für die letzte 1 Std. (Entscheid vom 08.12.2026).

## Spielzeit-Belohnungen (Tabelle aus dem Auftrag)

| Zeit | Belohnung |
|---|---|
| 5 min | Münzen |
| 10 min | Glückstrank 5 Minuten |
| 15 min | Fossilien |
| 20 min | mehr Münzen |
| 25 min | Glückstrank 10 Minuten |
| 30 min | Auto Open 30 Minuten gratis |
| 60 min (grosses Feld, "OP") | zufälliger Gamepass, den man noch nicht hat, bis zum Verlassen des Servers |

Die Zeit misst der Server.

## Standardwerte, die die Hauptsitzung gesetzt hat (änderbar)
- **Bestenlisten:** Alle 9 Listen bleiben. Der Auftrag nennt nur 3 Tafeln, das ist veraltet.
- **Agenten-Modelle:** wie im Auftrag (opus, sonnet, fable).
- **`/teamagent`:** Das Skill gibt es nicht. Die Hauptsitzung verteilt die Arbeit direkt an Agenten.
- **Altes UI und alte Map:** Sie werden nach `Alt/` kopiert, ausserhalb von Rojo. Das Spiel bleibt so lauffähig,
  bis die neuen Teile die alten ersetzen. Git hat die alte Fassung zusätzlich.
- **Alt-Snapshot (erledigt):** `Alt/` (lokal, gitignored) + git tag `alt-ui-map` auf b97f58c. Enthaelt src/client/UI, src/client/Controllers, LobbyService, Config/Lobby.luau, tools/uiview, tools/lobbyview.
