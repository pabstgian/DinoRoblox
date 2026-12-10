# Stil-Guide "Sonniges Urzeittal"

Kurzfassung für alle, die UI bauen. Die Werte stehen in `src/client/UIStyle/Theme.luau`. Diese Datei erklärt nur die Regeln.

## Grundregeln

- **Keine eigenen Farben, Schriften oder Masse.** Alles kommt aus `Theme`. Fehlt ein Wert, ergänze ihn in `Theme.luau` mit Kommentar.
- **Bauteile kommen aus dem Kit** (`src/client/UIStyle/Kit`). Baue keine eigenen Knöpfe oder Tafeln.
- Alle Masse sind **virtuelle Pixel**. Jedes ScreenGui-Band hat ein `UIScale` (`Kit.screen(band)`). PC-Referenz: 760 px Höhe. Handy-Referenz: 360 px Höhe.
- Texte auf Deutsch. Zahlen mit `Kit.abbreviate` (1,3K · 10K · 5,1M) oder `Kit.integer` (12'500).
- Fremde Spiele dienen nur als Vorlage für Aufbau, Proportionen und Farbwirkung. Übernimm keine Namen und keine Logos. Zeige Dinos statt fremder Figuren.

## Farben

| Zweck | Theme | Wert |
|---|---|---|
| Tafel | `colors.panelTop` / `panelBottom` | #5B3A29 → #3E2619 (Erd-Braun) |
| Feld (Suchfeld, Raster) | `colors.field` / `fieldStroke` | #2A1810 / #8C6242 |
| Kontur überall | `colors.outline` | #1A110B |
| Text / Nebentext | `colors.text` / `textDim` | Weiss / #F0D9B5 (Knochen-Beige) |
| Roter Punkt | `colors.badge` | #FF2D55 |

**Familien** (Farbe der Kopfleiste, siehe `Theme.menuFamily`):

| Familie | Farbe | Menüs |
|---|---|---|
| `collect` | Blatt-Grün | Inventar, Index, Fuser |
| `economy` | Bernstein | Store, Spielzeit |
| `social` | Lagune (türkis) | Handel |
| `progress` | Lava (orange-rot) | Rebirth, Traits, Kampf |

**Buttons** (`Theme.buttons`):

| Farbe | Wirkung | Verwendung |
|---|---|---|
| `confirm` | grün | Bestätigen, Kaufen, Abholen |
| `deny` | rot | Schliessen, Verkaufen, Ablehnen |
| `robux` | violett | Alles, was Robux kostet |
| `info` | blau | Zusatz, Info, Mehr Platz |
| `inactive` | grau | Gesperrt, Timer läuft |
| `amber` | gelb | Abgeholt, Hinweise |

**Seltenheiten** (`Theme.rarities`) mit Karteneffekt:

| Seltenheit | Farbe | Effekt |
|---|---|---|
| Gewöhnlich | #C4CAD3 | keiner |
| Ungewöhnlich | #5BE05B | keiner |
| Selten | #3FA9FF | fester Glanz |
| Episch | #B05CFF | Glanz-Sweep |
| Legendär | #FFB020 | Gold-Puls (Aura) |
| Mythisch | #FF3D6E | Aura und rote Funken |
| Secret | #0F0F14 | Regenbogenrand, Strahlen, Glitzer |

**Varianten** (`Theme.variants`) erscheinen als Abzeichen oben rechts und tönen das Bild. Die Kartenform bleibt gleich. Varianten: Gold ★, Diamant ◆, Schatten ☾, Neon ⚡, Galaxie ✦, Regenbogen ❖.

## Schrift, Kontur, Ecken

- Titel und Knöpfe: **LuckiestGuy**. Text und Zahlen: **FredokaOne**. Jeder Text bekommt eine dunkle Kontur (`Theme.textStrokeFor(size)`).
- Konturstärke: Tafel 4 px, Knopf und Karte 3 px, Feld 2 px.
- Ecken: Tafel 18 px, Knopf 12 px, Karte 12 px, Feld 10 px. Pillen sind rund (999).
- Textgrössen (`Theme.textSize`): 12, 14, 17, 22 (Knopf), 24, 34 (Titel), 48.

## Bauteile (Kit)

`local Kit = require(StarterPlayerScripts.Client.UIStyle.Kit)`

| Aufruf | Ergebnis |
|---|---|
| `Kit.panel{title, icon, family, size, info, footer}` | Tafel mit Kopfleiste: schräges Icon, Titel, Info rechts, roter X, Noppen. Fussknöpfe ragen halb heraus. Dazu `open()`/`close()` mit Abdunkeln und Blur. |
| `Kit.button{text, icon, color, size, pill, onClick}` | Bonbon-Knopf mit Lippe, Glanz, Hover-Sweep, Druck- und Federeffekt und Klickton. |
| `Kit.roundButton{icon, label, color}` | runder HUD-Knopf mit Beschriftung. Mit `setBadge(n)` erscheint ein roter Punkt. |
| `Kit.card{item}` | Dino-Karte mit Seltenheit, Aura, Varianten-Abzeichen, Level, Werten und Haken. |
| `Kit.grid{cell, makeCell}` | Raster, das Karten wiederverwendet (für 100+ Einträge). `Kit.scrollList` für Listen. |
| `Kit.tabs{items, vertical}` | Tabs. Der gewählte Tab ragt heraus. Möglich mit Fortschritt "3/12". |
| `Kit.progress`, `Kit.currency`, `Kit.search`, `Kit.slot` | Fortschrittsbalken, Währungspille, Suchfeld, leerer Platz |
| `Kit.confirm{title, text, loses, keeps, onYes}` | Fenster "Bist du sicher?" mit den Spalten "Verlierst du" und "Behältst du" |

Beispiele: `src/client/UIStyle/Demo/` (Inventar, Baukasten, HUD). In Studio öffnest du sie mit F6, F7 und F8 (`DevDemo.client.luau`).

## Bewegung (`Theme.anim`)

- Hover: +4 % in 0,12 s, dazu ein Glanz-Sweep in 0,35 s.
- Druck: 94 % in 0,07 s, danach federt der Knopf in 0,28 s zurück.
- Tafel öffnen: von 85 % auf 100 % mit Überschwingen in 0,32 s. Schliessen: auf 90 % in 0,16 s.
- Abdunkeln: Transparenz 0,45. Blur: Stärke 14.
- Alle Animationen laufen über einen gemeinsamen Takt (`Kit.fx.animate`). Unsichtbare Elemente pausieren.

## DisplayOrder-Bänder

| Band | DisplayOrder |
|---|---|
| HUD | 10 |
| Menüs | 16 |
| Bestätigungen | 19 |
| Ziehen | 20–29 |
| Kampf | 30–39 |
| Ansagen | 40–49 |
| Toasts | 100 |

Hole ScreenGuis immer über `Kit.screen("hud" | "menus" | "dialogs" | …)`.

## Handy

- Unter 900×470 virtuellen Pixeln gilt der Kompaktmodus (`Kit.isCompact()`): Kopfleiste und Karten werden kleiner, die Tafeln passen sich dem Bildschirm an (`Panel.fit`).
- Touch-Ziele sind mindestens 46 px gross.
- Unten links liegt auf dem Handy der Roblox-Joystick. Platziere dort nichts Wichtiges ohne Test.

## Vorschau ohne Studio

```
python -I -B tools/uiview/neu/neu.py --out <Ordner>     # PC und Handy, dazu Vergleichsbild mit der Referenz
```

`tools/uiview/neu` liest `Theme.luau` und `Demo/Data.luau` direkt. Ändere eine Farbe nur in `Theme.luau`. Die Vorschau zeigt sie danach automatisch. Bauteile im Kit musst du in `kit.py` von Hand nachziehen. Ohne die passenden TTF-Dateien ersetzt die Vorschau die Schriften (Showcard Gothic, Arial Rounded).
