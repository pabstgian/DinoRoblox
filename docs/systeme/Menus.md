# Menüs und gemeinsame UI-Bausteine (Agent 28, Welle 3)

Alles ist per Code gebaut (keine Studio-Assets), Spielertexte Deutsch, Namen im Code Englisch. Der Client zeigt nur an;
alles mit Wert (Preise, Besitz, Kosten, Rezepte, Team-Prüfung, Käufe) entscheidet der Server. Netzwerk läuft nur über
`Shared/Net.luau` (hier gekapselt in `MenuController/Remotes.luau`, jeder Zugriff in `pcall`).

**Noch nicht in Studio gelaufen** (es gibt keinen Luau-Compiler in dieser Umgebung). Unsichere Stellen sind im Code mit
`-- STUDIO-TEST:` markiert, die Testliste steht unten. Rojo-Build wurde geprüft.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/client/UI/Theme.luau` | Farben (Seltenheit aus `Config.Rarities`, Variante aus `Config.Variants`), Schrift, Abstände, Ecken, Grössen, Ebenen |
| `src/client/UI/Kit.luau` | Bausteine: Fenster, Knopf, Listen, Raster, Dino-Karte mit 3D-Vorschau, Tooltip, Toast, Dialog |
| `src/client/UI/TeamSuggest.luau` | Fehler-Runde C: "stärkstes Team" (gemeinsam für Team-Fenster und Tutorial), siehe Abschnitt 5 |
| `src/client/UI/WorldLock.luau` | Zeitalter-Fortschritt (Eier statt Packs 09.12.2026): liest die Spieler-Attribute `AgeProgress`, `UnlockedEggs`, `Age`; Texte "Kreide · Trainer 2/3", "Erst nach dem Jura-Boss", "Besiege Trainer 2 in Jura"; Trainer-Namen aus `Config/Trainers.luau` (verzögert). Genutzt von HUD, Shop/Eier, Rebirth, Zieh-UI, Lobby, Kampf-Lobby |
| `.../EggShop.luau` | Eier-Reiter des Shops (09.12.2026, Abschnitt 5b) |
| `src/client/Controllers/MenuController/init.luau` | Controller: Fenster-Verwaltung, `closeAll`, Lobby-Zonen, Meldungen |
| `.../Hud.luau` | HUD-Leiste (oben Währung/Glück/Plätze/Trank, unten Knöpfe), Tastenkürzel |
| `.../State.luau`, `Remotes.luau`, `Util.luau` | Gemeinsamer Zustand (Inventar, Team, Begleiter, Glück, Käufe, Saison, Einstellungen), sicherer Remote-Zugriff, Hilfen |
| `.../CardGrid.luau`, `DinoInfo.luau`, `DinoPanel.luau`, `Actions.luau`, `Purchase.luau` | Karten-Raster mit Wiederverwendung, Anzeige-Daten, Dino-Detail, Aktionen (Verkaufen u. a.), Kauf mit Chancen-Anzeige |
| `.../Windows/*.luau` | Inventory, Team (mit Begleitern), Shop, SeasonPass, Trade, Lab, Lexicon, Leaderboards, Settings, Park, Rebirth |
| `.../RebirthFx.luau` | Rebirth-Effekt (ScreenGui `RebirthFx`, DisplayOrder 18) und Banner "Neues Zeitalter offen!" (`WorldUnlockFx`, 17) |

Nicht Teil davon: Zieh-Oberfläche (DrawUIController, Agent 25) und Kampf-Oberfläche (BattleUIController, Agent 26).

## 2. Theme und Kit (für alle UI-Agenten)

```lua
local UI = script.Parent.Parent.UI            -- Pfad je nach Ort: StarterPlayerScripts.Client.UI
local Kit = require(UI.Kit)
local Theme = require(UI.Theme)
```

**Wichtigste Regel: alle Kit-Handles (Fenster, Raster, Tabs, Chips, Regler ...) sind Tabellen mit Funktionen ohne `self`.
Aufruf mit PUNKT: `win.open()`, nicht `win:open()`.** Instanzen von Roblox (`frame:Destroy()`) bleiben wie gewohnt mit Doppelpunkt.

### Theme (`UI/Theme.luau`)

| Teil | Inhalt |
|---|---|
| `Theme.colors` | `window, header, panel, panelDark, panelLight, stroke, text, textDim, textDark, accent, success, danger, warning, info, disabled, silhouette, silhouetteBg, slotEmpty, currency, luck, stat*` |
| `Theme.rarityColor(id)`, `rarityName(id)`, `rarityOrder(id)`, `rarityDark(id, amount?)`, `rarityStroke(id)`, `isRainbowRarity(id)` | Seltenheit (aus `Config.Rarities`; Secret läuft im Regenbogen) |
| `Theme.variantColor(id)`, `variantName(id)`, `variantTextColor(id)`, `isRainbowVariant(id)`, `rainbowColor(t, offset?)` | Varianten (Gold, Diamond, Shadow, Neon, Galaxy, Rainbow) |
| `Theme.statColor(stat)`, `Theme.statNames` | HP, Angriff, Verteidigung, Tempo, Spezial (deutsche Namen) |
| `Theme.kindColor(kind)` | Toast-Farbe: `"info"`, `"success"`, `"warning"`, `"error"` |
| `Theme.font`, `textSize`, `spacing`, `corner`, `sizes`, `anim` | Schrift, Grössen, Abstände, Ecken, Animationszeiten |
| `Theme.layers`, `Theme.displayOrder` | Ebenen im Menü-ScreenGui (`hud 1, windows 5, overlay 10, toasts 15, tooltip 20`), DisplayOrder **10** |

### Kit (`UI/Kit.luau`)

| Funktion | Zweck |
|---|---|
| `Kit.new(className, props, parent)` | Instanz bauen. Zusatz-Schlüssel: `corner`, `stroke`, `pad`, `list = {dir, gap, ha, va, wrap}`, `grid = {cell, gap, ha}`, `onClick`. Ohne `BackgroundColor3` ist der Hintergrund durchsichtig |
| `Kit.getGui()`, `Kit.getLayer(name)` | ScreenGui `DinoMenus` und seine Ebenen |
| `Kit.window({title, width, height, onOpen, onClose, closeOnDim, layer, name})` | Fenster mit Titel und X. Handle: `open, close, isOpen, setTitle, destroy, content, headerRight, frame` |
| `Kit.button({parent, text, onClick, style, width, height, size, textSize, layoutOrder, position, anchor, enabled, zIndex})` | Knopf (`primary, secondary, success, danger, info, ghost`); `Kit.setButton(btn, {text, enabled, style})` |
| `Kit.label`, `Kit.pill`, `Kit.header`, `Kit.statRow` | Text, kleine Marke, Überschrift, Zeile "Name ... Wert" |
| `Kit.scrollList`, `Kit.scrollGrid`, `Kit.pagedGrid` | Scroll-Liste, Scroll-Gitter, Gitter mit Seiten |
| `Kit.dinoCard({dino, onClick, small, silhouette, hiddenName, subtitle, showFlags, ...})` | Dino-Karte mit 3D-Vorschau (ViewportFrame über `DinoBuilder`), Seltenheits-Rahmen, Varianten-Marke. Handle: `update, setSelected, setDimmed, destroy` |
| `Kit.dinoViewport({parent, dinoId, variant, silhouette, spin, detail, fit, priority})` | Nur die 3D-Vorschau; Handle `setDino(dinoId, variant?, silhouette?)`, `setSpin`, `destroy` |
| `Kit.tabs`, `Kit.chip`, `Kit.toggle`, `Kit.slider`, `Kit.textBox`, `Kit.progress` | Reiter (`select, setBadge`), Filter-Marke, Schalter, Regler, Eingabefeld, Balken |
| `Kit.tooltip(guiObject, text \| function)` | Maus darüber (PC) oder langes Drücken (Handy) |
| `Kit.toast(text, kind?, seconds?)` | Benachrichtigung oben Mitte (höchstens `Kit.Settings.maxToasts` gleichzeitig) |
| `Kit.confirm({title, message \| lines, confirmText, cancelText, kind, onConfirm, onCancel, build, confirmEnabled})`, `Kit.alert` | Modaler Dialog; Handle `close, setConfirmEnabled, setMessage` |
| `Kit.rainbow(obj, prop)` | Regenbogen-Farbwechsel; gibt eine Funktion zurück, die ihn beendet |
| `Kit.fmt` | `int, large, luck, percent, oneIn, mult, duration, longDuration` (Zahlen nach `Config.Luck`) |
| `Kit.isMobile()`, `isCompact()`, `getViewport()`, `getScale()`, `onViewportChanged(fn)`, `refreshLayout()` | Geräte und Grösse |
| `Kit.closeAllWindows(except?)` | schliesst alle offenen Kit-Fenster |
| `Kit.Settings` | alle offenen Werte des Kits (siehe Abschnitt 8) |

**Virtuelle Pixel:** Das ganze Menü hängt an einem `UIScale` (Handy grösser als PC). Alle Masse sind virtuelle Pixel, bei der Bildschirmhöhe
`Kit.Settings.targetHeightPc` (760) bzw. `targetHeightTouch` (520) ist der Faktor 1. `Kit.isCompact()` ist true bei wenig Platz (Handy quer);
Fenster layouten dann kompakter.

**DisplayOrder:** Das Menü-ScreenGui `DinoMenus` hat DisplayOrder **10**. Regel für alle ScreenGuis in `src/client`
(geprüft 07.12.2026): Menüs 10–19 (`DinoMenus` 10, `LobbyNotice` 12, Playtime 13, Tutorial 15, `WorldUnlockFx` 17,
`RebirthFx` 18 aus `Config/Rebirth.luau` `ui`), Zieh-UI 20–29 (`DrawReveal` 22 … `DrawHud` 28; `DrawPortal` 20 entfällt seit 09.12.2026),
Kampf-UI 30–39 (`BattleLobbyUI` 30, `BattleViewUI` 32, `BattlePopupUI` 35). Sonst verdecken die Menüs sie. `IgnoreGuiInset` bleibt false (die Roblox-Leiste oben wird nie überdeckt).
Ausnahme Meldungen (Fehler-Runde B, 07.12.2026): `Kit.toast` liegt im eigenen ScreenGui `DinoToasts` mit DisplayOrder
**100** (`Theme.toastDisplayOrder`), also über Zieh- und Kampf-UI. Die Ebene `Kit.getLayer("toasts")` gehört zu diesem
ScreenGui; es skaliert mit demselben UIScale wie das Menü.

**Beispiel:**

```lua
local win = Kit.window({ title = "Test", width = 600, height = 400 })
Kit.button({ parent = win.content, text = "Los", style = "primary", onClick = function() Kit.toast("Hallo", "success") end })
win.open()
```

### 2a. Stil-Regeln (UI-Stil-Runde 08.12.2026, Roblox-Stil)

Designer: "UI sehr simpel, schön und robloxartig". Eigene Umsetzung im Stil von Roblox-Simulator-/RNG-Spielen, nichts kopiert.
Der Grundstil sitzt zentral in `Theme.luau` und `Kit.luau`; alle Fenster ziehen automatisch mit.

| Regel | Umsetzung |
|---|---|
| Farben | kräftiges Blau (`window`, `header` Titel-Band), gelber Haupt-Knopf `accent`, dunkler Rand `outline` (12,16,38). Neue Farben nur in Theme |
| Schrift | Titel und grosse Zahlen `Theme.font.title` (FredokaOne), Text `Theme.font.bold`/`regular` (GothamBold). Weisse Schrift mit dunklem Rand |
| Text-Rand | `Kit.new` gibt fetter, heller Schrift ab 15 px automatisch einen UIStroke "Contextual" (`Theme.textStroke`); mit Rahmen-UIStroke am selben Objekt den alten TextStroke. Abschalten: `textStroke = false` |
| Knöpfe | `Kit.button`: runde Ecken, Rand 3 (`Theme.strokeWidth.button`), Verlauf (`Theme.gradients.button`), FredokaOne, federt bei Hover/Drücken (`Kit.bounce`, UIScale "PressScale"; auf dem Handy nur Drücken). Mindestens 44 virtuelle px |
| Fenster | `Kit.window`: Titel-Band mit Icon (`icon`), grosses rotes X, Rand 4, Pop-in (UIScale 0,6 -> 1, Back) |
| Icons | `Config/UiIcons.luau`: `assetIds` (leer = Platzhalter für Bild-IDs) und `emoji` (Ersatz). `Theme.icon(name)`, `Theme.emoji(name)`, `Kit.icon` |
| Seltenheit | Farben aus `Config.Rarities`; Karten mit Seltenheits-Verlauf, dicker Rahmen; ab Legendär Glanz (`Theme.rarityGlow`, `Kit.shine`: drehender Lichtstreifen am Rahmen), Secret Regenbogen |
| Animation | `Kit.popIn`, `Kit.bounce`, `Kit.pulse` (z. B. "abholbar"), `Kit.confetti` (Konfetti + Funkeln, seltene Züge, Sieg) |
| HUD | links senkrechte Leiste mit runden Menü-Knöpfen (`Kit.iconButton`), oben Pillen (`Kit.statPill`: Fossilien, Münzen, Glück, Rebirth, Plätze), rechts Spielzeit (bis 42 % Höhe) und Boosts (ab 45 %), unten Mitte nur Eier und Kampf (plus Fortschritts-Pille) |
| Weniger Text | grosse Zahlen, kurze Beschriftungen, Erklärungen in Tooltips |
| Handy | alles über den Kit-UIScale; `IgnoreGuiInset` bleibt false (Roblox-Leiste und Safe-Area frei) |

Neue Kit-Funktionen: `Kit.icon`, `Kit.iconButton{icon, text, color, size, round, onClick}` (`setBadge`, `setText`),
`Kit.statPill{icon, text, color, width, plus, onPlus, onClick}` (`setText`, `setColor`, `setTextColor`, `setIcon`),
`Kit.bounce`, `Kit.popIn`, `Kit.pulse`, `Kit.shine`, `Kit.confetti`, `Kit.outline`, `Kit.gradient`, `Kit.topInset`;
neue `Kit.new`-Schlüssel `gradient`, `textStroke`; `Kit.button` mit `icon`, `round`, `font`; `Kit.window` mit `icon`, `color`;
`Kit.tabs`-Einträge mit `icon`; `Kit.label` mit `title`, `font`, `outline`. Zieh- und Kampf-UI übernehmen Farben und Schrift
über ihre `Settings.luau` (`THEME_MAP`) aus dem Theme.

**Bilder ohne Studio:** `tools/uiview/` zeichnet die Bildschirme aus dem Code nach (Python/Pillow, Lobby-Hintergrund aus
`tools/lobbyview`). Aufruf und Aufbau: Kopf von `tools/uiview/uiview.py`; je Bildschirm eine Beschreibung in
`tools/uiview/screens/`. Ändert sich ein Fenster-Layout im Luau-Code, die passende Beschreibung nachziehen.

## 3. MenuController (öffentliche Funktionen, alle mit Punkt)

| Funktion | Zweck |
|---|---|
| `MenuController.closeAll()` | schliesst alle Menü-Fenster. Das Zieh-UI soll das vor dem eigenen Öffnen rufen (verzögert, in `pcall`) |
| `MenuController.open(id, args?)` | öffnet ein Fenster, schliesst vorher die anderen sowie Zieh-Fenster und Kampf-Lobby. Im Kampf (`InBattle`) tut es nichts. Rückgabe `false`, wenn es nicht ging |
| `MenuController.close(id)`, `toggle(id)`, `isOpen(id?)` | schliessen, umschalten, Zustand (ohne `id`: irgendein Fenster) |
| `MenuController.setBadge(id, text?)` | roter Punkt am HUD-Knopf (`nil` entfernt) |
| `MenuController.setHudVisible(visible)` | HUD ein-/ausblenden (vom BattleUIController genutzt, falls vorhanden) |

Fenster-IDs und `args`:

| ID | `args` |
|---|---|
| `Inventory` | `{ select = uid? }` |
| `Team` | `{ tab = "team" \| "companions", pick = uid? }` (`"Companions"` ist ein Kürzel für den Begleiter-Reiter) |
| `Shop` | `{ tab = "passes" \| "slots" \| "luck" \| "currency" \| "packs" }`; Eier (09.12.2026): `tab = "packs"` (Kürzel `"eggs"`, `"eier"`), `age = "Jura"?` (Zeitalter-Reiter), `egg = "Jura_3"?` (öffnet gleich den Dialog dieses Eis), `odds = true?` |
| `SeasonPass`, `Trade`, `Lab`, `Settings` | – |
| `Leaderboards` | `{ board = id? }` |
| `Lexicon` | `{ category = id? }`; seit Phase 2 UI (09.12.2026) ist `id` ein Reiter: Seltenheit (`"Epic"` …) oder `"Hybrids"`; Zeitalter-IDs von früher werden ignoriert |
| `Park` | `{}` (Liste) oder `{ slot = slotKey, uid = uid? }` (Platz-Auswahl) |
| `Rebirth` | – (07.12.2026, Abschnitt 5a) |

Fenster werden erst beim ersten Öffnen gebaut (Ausnahme: `Trade` kurz nach dem Start, damit Handelsanfragen sofort erscheinen).
Scheitert der Bau eines Fensters, kommt eine Meldung "Dieses Fenster ist gerade nicht verfügbar", der Rest läuft weiter.

Andere Controller werden verzögert und in `pcall` aufgerufen (`DrawUIController.open/isOpen/close`, `BattleUIController.open/isOpen/close`,
`LobbyController.onZone`, `ParkController`, `CompanionController`). Fehlt einer, passiert nichts Schlimmes.

### Lobby-Zonen (`LobbyController.onZone`, mit Wiederholung angemeldet)

| Zone | Wirkung |
|---|---|
| `Lab` | Hybrid-Fuser (Fenster `Lab`, Abschnitt 5d) |
| `Park` | Park-Liste (statt des Ersatzes "eigenen Park besuchen") |
| `Trade` | Handel |
| `Shop` | Shop |
| `Leaderboards` | Bestenlisten |
| `Lexicon` | Lexikon |
| `VipLounge` | nur bei `info.denied` (kein Pass): Shop, Reiter Pässe. Besitzer werden vom Server hineingeschickt |

Die Kampf-Arena meldet der Kampf-Controller selbst an (ohne Handler gilt der Ersatz des LobbyControllers). Portale der alten
Lobby öffnen über den Ersatz `DrawUIController.open(PortalId)` den Eier-Reiter dieses Zeitalters (seit 09.12.2026).

**Ei-Prompts der neuen Lobby (09.12.2026):** `ProximityPromptService.PromptTriggered` mit Prompt-Attribut
`LobbyAction = "EggBuy"` und `PackId = <Ei-ID>` (MapService) öffnet `Shop` mit `{ tab = "packs", egg = PackId }`, also gleich den
Dialog dieses Eis (Chancen, Inhalt, Preis). Gekauft wird erst mit «Öffnen» im Dialog (Chancen immer vor dem Kauf). Der
LobbyController lässt Prompts mit `LobbyAction` liegen, darum hört der MenuController selbst (`init.luau`, `connectEggPrompts`).
Neu offene Eier (Attribut `UnlockedEggs` wächst) melden einen Toast "🥚 Neu offen: …" (`watchEggUnlocks`).
Am eigenen Park-Sockel löst `ParkController.SlotSelected(slotKey, uid?)` die Platz-Auswahl aus.

## 4. HUD

Neubau Phase 2 UI (09.12.2026, neuer Baukasten `UIStyle/Kit`, Band "hud" = DisplayOrder 10; `Hud.luau`, `BoostHud.luau`;
Bild: `tools/uiview/neu/screens_hud.py`, Bildschirm `hud`). Masse stehen in `SETTINGS` am Anfang der Dateien.

- **Glück** (Kleeblatt, Glückszahl aus State `luck.totalText`, Pille "SERIE ×F" aus `luck.streak`, bernstein ab ×1,01;
  Tooltip mit allen Faktoren), **Münzen** (State `coins`, Marke "+X/s" aus Spieler-Attribut `PetCoinsPerSecond`,
  schwebende "+N" bei Gutschrift) und **Fossilien**.
- **Runde Menü-Knöpfe** (`Kit.roundButton` mit Beschriftung und rotem Punkt): Store, Inventar, Team, Index, Handel,
  Rebirth, Belohnung (Spielzeit) und ☰ "Mehr" (Auswahlfeld: Saison-Pass, Fuser, Bestenlisten, Parks, Optionen).
  Der Knopf "Belohnung" zeigt "Abholen" (grün) und die Anzahl, sobald Spielzeit-Belohnungen bereit sind
  (`PlaytimeController.summary()`); ist alles abgeholt, steht dort "Fertig" (früher fälschlich "🌙 0:00").
- **Unten Mitte:** roter Knopf **"KÄMPFEN"** (`BattleUIController.open()`), darüber die Fortschritts-Pille
  "Kreide · Trainer 2/3" (`WorldLock.progressText`, Tooltip mit dem nächsten Kampf; Tippen:
  `BattleUIController.openTrainer(Zeitalter)`), darüber **"Rebirth bereit!"** (pulsiert, Glanz alle 2,2 s), nur solange
  das Spieler-Attribut `RebirthReady` gilt. Ein eigener Eier-Knopf entfällt (Eier über Store und Lobby-Zonen).
- **Lage PC:** Glück, darunter Münzen und Fossilien unten links; Menü-Knöpfe 2 Spalten links Mitte; Boosts oben Mitte.
- **Lage Handy/Tablet (Touch):** unten links bleibt ein Bereich für den Roblox-Joystick frei
  (`SETTINGS.joystickZone` = 250 × 165 virtuelle Pixel, STUDIO-TEST). Glück, Münzen und Fossilien stehen in einer Reihe
  oben links, die Menü-Knöpfe 4 × 2 darunter, Boosts oben rechts (höchstens 2 Pillen und "+N").
  Wechselt die Art (Handy gedreht, Fenstergrösse), baut sich das HUD neu auf.
- **Boost-Leiste** (`BoostHud.new`, Quelle `BoostInfo.activeAll()`): Glücks-Boost, Glückstrank, Server-Glück,
  Spielzeit-Boosts (`timeBoosts` aus dem Playtime-Zustand: Triple/Auto/Fast Open mit Restzeit) und der Sitzungs-Pass
  der 60-Minuten-Belohnung ("Sitzung"). Pille: farbiger Kreis mit Icon und Faktor, daneben die Restzeit; Tippen öffnet
  den Shop (Boosts). `BoostHud.makePill` bleibt für den Shop erhalten.
- Rote Punkte (Badges): Handel, Saison-Pass (über "Mehr"), Inventar (voll), Rebirth (`canRebirth`), Belohnung (Anzahl).
- Im Kampf (Spieler-Attribut `InBattle`) und solange ein Fenster des alten Kits (`DinoMenus`, auch DisplayOrder 10)
  offen ist, sind HUD und Boost-Leiste ausgeblendet.
- Tastenkürzel am PC: `I` Inventar, `T` Team, `B` Store, `L` Index, `P` Saison-Pass, `M` Mehr (nicht, solange ein
  Textfeld Fokus hat).

**Trait-Wahl nach Rebirth** (`TraitPick.luau`, Band "menus", Bild `traits`): abgedunkelter Hintergrund, gelber Titel
(`Traits.texts.pickTitle`), Untertitel "Belohnung für Rebirth N · gehört dir für immer", 3 Karten in der Farbe der
Trait-Seltenheit (LV-Abzeichen, Seltenheits-Pille, Bild mit Maskottchen-Platz `MascotSlot` = T-Rex-Vorschau im
ViewportFrame plus Trait-Icon als Requisite, Namens-Banner, Wirkung im dunklen Feld, "Hast du: …" bei Stufe 2+, 3 Sterne).
Tippen auf eine Karte: Karte wächst in die Mitte, die anderen fliegen weg, Glitzer, dann `RebirthService.ChooseTrait`.
X = "Später" (Hinweis bleibt). Reroll-Knopf mit Robux-Preis (`TraitReroll`, 40) bzw. "gratis ×N" bei gespeicherten
Rerolls; erst Chancen-Dialog (`oddsRequired`), dann Kauf. Während der Dialog offen ist, ist die Trait-Wahl versteckt.

**Spielzeit-Belohnungen** (`PlaytimeController`, Tafel 1060 × 600 im Band "menus", Bild `spielzeit`): 6 Felder
(5/10/15/20/25/30 Min. aus `Config/PlaytimeRewards`) in 3 × 2 und rechts ein grosses Regenbogen-Feld 60 Min.
(zufälliger Gamepass bis zum Verlassen des Servers, "OP"). Jedes Feld: Zeit, Icon, Menge, Name, Status-Knopf
(Abgeholt / Abholen / Countdown des nächsten Feldes, "⏸" bei AFK / Gesperrt); auf dem Handy ist das ganze Feld
Tippfläche. Kopfleiste: "Alle überspringen" mit Robux-Preis (`PlaytimeSkipAll`, 149; Chancen-Dialog über
`MenuController.showOdds(odds, onBuy)`). Fusszeile: Spielzeit der Sitzung, Faktor-Pille, Abhol-Fach, "Abholen (N)".
Der Server (`PlaytimeService`) liefert dazu `rewards[].big/amount/seconds/passKey` und `timeBoosts`.
Öffentlich: `PlaytimeController.open/close/toggle/isOpen/getState/summary/claim`.

## 5. Fenster und benutzte Remotes

Alle Remotes sind in `docs/systeme/*.md` beschrieben. Der Client sendet nur Anfragen; Ergebnisse kommen vom Server.

| Fenster | Inhalt | Remotes |
|---|---|---|
| Inventar | Phase 2 UI (09.12.2026, Abschnitt 5f): Kopf mit Rucksack und "belegt/Plätze", Suche, Sortierung (Seltenheit, Level, Zeitalter, Neueste), Filter-Klappe (Seltenheit, Zeitalter, Varianten, Hybride, Favoriten), virtuelles Raster (hunderte Dinos), Dino-Details (Werte, Spezial, Level, Seltenheit, Variante), Verkaufen (mit Vorschau), Fuss «Mehr Platz» / «Beste ausrüsten» / «Verkaufen» (mehrfach, Ersatz für `keepLeveled`), Fossilisieren, Pet, Team, Favorit, Sperren | `Inventory.GetInventory/Update/Notice/PreviewSell/Sell/BuySlots/SetLocked/SetFavorite`, `Leveling.PrepareFossilize/ConfirmFossilize`, `Companion.Equip/Unequip/EquipBest`, `Battle.SetTeam` (`SellFiltered` nutzt der Client nicht mehr) |
| Team | Phase 2 UI (09.12.2026, Abschnitt 5f): Reiter "Kampf-Team" / "Pets" in der Kopfleiste; 3 Plätze (Reihenfolge = Kampf-Reihenfolge, Nummer unten links), Pfeile, X, Knopf "Vorschlag" (stärkstes Team); Pets mit freien Plätzen und Glück-Bonus, «Beste ausrüsten», «Mehr Pets» (Shop) | `Battle.GetState/SetTeam`, `Companion.GetState/Equip/Unequip/EquipBest/State` |
| Shop (Store) | Phase 2 UI (09.12.2026, Abschnitt 5e): Tafel im neuen Stil, links Reiter "Angebote" / "Eier" und Kontostand, rechts breite Banner (Starter-Pack falls vorhanden, Server-Glück + Meteor, Glück & Boosts, Fossilien, Gamepässe, Saison-Pass Premium), Robux-Kauf mit einem Klick, "%"-Knopf für die Chancen. Eier: Abschnitt 5b | `Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult`, `Draw.GetPacks/GetOdds/BuyPack/AutoOpenState/State` |
| Saison-Pass | Phase 2 UI (09.12.2026): Tafel im neuen Stil, oben Saison, Stufe, Restzeit, XP-Balken, violetter Knopf "Premium" (Robux), grüner "Alle abholen" mit Zähler; Stufen-Spalten mit Gratis- und Premium-Feld (Goldrand), "Abholen" | `SeasonPass.GetState/ClaimTier/ClaimAll/State/XpGained`, `Monetization.RequestPurchase` |
| Handel | Phase 2 UI (09.12.2026, Abschnitt 5f): Lobby (Spielerliste mit Avatar, Anfragen, Verlauf); im Handel zwei Hälften (Avatar, Anzeigename, @Name, Inventar-Raster, Gewählte grün mit Haken), Tausch-Kreis in der Mitte, «Annehmen» / «Ablehnen», Prüf-Fenster mit beiden Seiten gross, Countdown | `Trade.*` (siehe `Trade.md`; `revision` begleitet `SetReady` und `Confirm`; neu `GetPartnerDinos`, nur lesen) |
| Hybrid-Fuser (Fenster `Lab`) | Phase 2 UI (09.12.2026, Abschnitt 5d): Bühne [Dino 1] + [Partner] = [Hybrid], Liste filtert nur passende Partner, Hybrid als Silhouette bis entdeckt, "Beide Dinos werden verbraucht", Fossilien-Preis, grüner Knopf "Kaufen", Fusions-Animation `FuseFx` | `Lab.GetInfo/Preview/Fuse/Fused` |
| Lexikon | Phase 2 UI (09.12.2026, Abschnitt 5c): Reiter je Seltenheit + "Hybride" rechts neben der Tafel, "47/174 gefunden" in der Kopfleiste, Fortschritt je Reiter, gefunden = Bild + Name, nicht gefunden = Silhouette mit "?" und Strahlen, Detail mit Varianten. Katalog-Format 3: Einträge mit `retired = true` nur, wenn gefunden (zurzeit gibt es keine) | `Lexicon.GetCatalog/GetCollection/NewEntry` |
| Bestenlisten | Siege, Sammlung, Level; eigener Wert und Rang | `Leaderboard.GetBoards/Updated` |
| Einstellungen | Ton (Regler Gesamt, Musik, Effekte), Menü-Grösse, 3D-Vorschau, Tooltips, Benachrichtigungen, Begleiter anzeigen, Siegesanimation, Kampf-Einladungen annehmen | `Battle.SetVictoryAnimation`, `Battle.SetInvitesEnabled` (Stand aus `Battle.GetState().invitesEnabled`; Rest nur lokal) |
| Park | Park-Liste mit Besuchen und Rückkehr; Platz-Auswahl zum Ausstellen | `ParkController` (`getParkList`, `visit`, `returnToLobby`, `place`, `remove`, Signale `SlotSelected`, `Results`, `LocationChanged`) |
| Rebirth | Phase 2 UI (09.12.2026): rote Kopfleiste, Vorher→Nachher-Zeilen (Glück-Faktor, Glück-Deckel, Münzen), Glück-Balken, Knopf "Rebirth" mit Preis-Pille, "Überspringen" (Robux), Bestätigung "BIST DU SICHER?" (`Kit.confirm`) | `Rebirth.GetState/State/Request/Skip` (Abschnitt 5a) |

Globale Meldungen (auch ohne offenes Fenster): `Inventory.Notice` und `Monetization.PurchaseResult` immer; Level-Aufstieg (`Leveling.LevelUp`),
Lexikon (`Lexicon.NewEntry`) und Saison-Stufe (`SeasonPass.XpGained`) nur, wenn "Benachrichtigungen" an ist.

Eigenheiten:

- **Chancen vor dem Kauf (Roblox-Regel):** Phase 2 UI (09.12.2026): Robux-Kauf mit **einem Klick**. Angebote mit `showsOdds` holen die Chancen still (`GetOddsForPurchase`, der Server merkt sich "gezeigt") und fragen dann sofort den Kauf an. Die Chancen bleiben über den runden "%"-Knopf jedes Banners sichtbar (`purchase.showOnly`). Antwortet der Server trotzdem `oddsRequired`, erscheint wie früher der Chancen-Dialog mit "Kaufen". `Purchase.luau` `SETTINGS.oneClick = false` stellt den alten Ablauf (zwei Klicks) wieder her. STUDIO-TEST: Roblox-Richtlinie (Chancen vor dem Kauf) mit Info-Knopf und stillem Holen klären. Der Chancen-Dialog (`purchase.showDialog`, `showOnly`) ist eine Tafel im Band "dialogs" (DisplayOrder 19) und liegt damit über allen Tafeln des neuen Stils (Fenster müssen vorher nicht mehr schliessen). Der Client meldet nie "gekauft".
- **Fossilisieren** ist zweistufig: `PrepareFossilize` (Token) -> Dialog -> `ConfirmFossilize`.
- **Eier** (09.12.2026) werden über `Draw.BuyPack(eggId, count?)` gekauft (Münzen oder Fossilien, Preis vom Server); die Enthüllung gehört zum Zieh-UI (Abschnitt 5b).
- **Lexikon:** Nicht gefundene Einträge zeigen nur Silhouette, `???`, Nummer und Zeitalter (keine ID, Werte oder Eltern). Die Masken kommen als `buffer` (Ersatz: Tabelle). Seit Phase 2 UI (09.12.2026) verraten die Seltenheits-Reiter die Seltenheit auch nicht gefundener Einträge (Wunsch des Neubau-Prompts).
- **Einstellungen** gelten nur für die Sitzung (es gibt keinen Server-Speicher für Anzeige-Einstellungen). "Handelsanfragen annehmen" steht im Handelsfenster.
- **Ton (Fehler-Runde C):** Abschnitt "Ton" mit drei `Kit.slider` (0..1, Schritt 5 %): "Gesamt" `masterVolume`, "Musik" `musicVolume`, "Effekte" `sfxVolume`. Speichern über `State.setSetting`; der SoundController hört auf `State.on("settings")`, die Änderung wirkt sofort. Standardwerte aus `Config/Sounds.defaultVolume` (1 / 0,5 / 0,9), nicht aus `State.DEFAULT_SETTINGS`. Siehe `docs/systeme/Sound.md`.
- **Team-Vorschlag (Fehler-Runde C):** Knopf "Vorschlag" in der Team-Leiste setzt die stärksten Dinos, die nicht im Handel sind (`UI/TeamSuggest.luau`: Seltenheit absteigend, dann Level, dann uid). Gespeichert wird wie sonst über `Battle.SetTeam`; nach Erfolg kommt "Team gesetzt: deine stärksten Dinos.". Zu wenige Dinos: Hinweis statt Speichern; Team schon so: Info-Meldung. Der Tutorial-Schritt "Team" nutzt dasselbe Modul (`TeamSuggest.pick`). Das Modul liegt im ctx als `ctx.TeamSuggest`.

### 5a. Rebirth-Fenster (07.12.2026, `Windows/Rebirth.luau`)

Vertrag mit dem RebirthService: `docs/systeme/Rebirth.md`. Der Zustand liegt in `State` unter `"rebirth"` (`Rebirth.GetState`
beim Start mit Wiederholung, danach `Rebirth.State`), das Fenster zeichnet bei jeder Änderung neu.

**Stand 09.12.2026 (Phase 2 UI, Referenz-Aufbau 06_Rebirth):** neue Tafel aus `UIStyle/Kit` (Familie `progress`, rot), Band
"menus". Kopfleiste "Rebirth" mit der Zahl der Rebirths rechts. Drei Vorher→Nachher-Zeilen aus `preview` (`factor` Glück-Faktor,
`cap` Glück-Deckel, `coins` Münzen; je eine Kachel vorher, ">" und eine Kachel nachher; nachher rot bei `change = "down"`,
grau bei `"same"`). Darunter der Status (`blockedText`, Trait offen, sonst "Rebirth setzt Münzen und Dino-Level zurück"),
der Glück-Balken (`progress`) und zwei Knöpfe: **Rebirth** (grün bei `canRebirth`, sonst grau mit Meldung beim Druck; Pille
`priceText`; bei offenem Trait "Trait wählen" -> `ctx.showTraitPick()`) und **Überspringen** (Robux, nur bei `skip.enabled`;
Pille "Gratis" bei Guthaben, sonst `R$ price`; `Rebirth.Skip`, bei `oddsRequired` zuerst der Chancen-Dialog). Druck auf Rebirth
öffnet `Kit.confirm` "BIST DU SICHER?" mit kurzen Listen (verlierst: Münzen, Dino-Level, erspieltes Glück, Zeitalter; behältst:
Dinos und Hybride, Fossilien, Traits und Lexikon, Käufe) -> "Ja, Rebirth" schickt `Rebirth.Request` und schliesst das Fenster,
damit `RebirthFx` und danach die Trait-Auswahl (HUD, aus `init.luau`) sichtbar sind. Der Chancen-Dialog liegt noch in der alten
Ebene (DinoMenus 10, unter den Tafeln 16); deshalb schliesst das Fenster vorher (STUDIO-TEST). Der Text unten (Prepare/Confirm,
Halten, Welten-Liste) ist älterer Stand.

**Stand 08.12.2026 (mega fast-paced + UI-Stil-Runde):** Rebirth geht mit **einem Druck** über `Rebirth.Request`
(Prepare/Confirm, Halten und Token entfallen; der Ablauf unten ist der alte Stand). Oben grosse Zahlen
(♻️ Rebirths, Faktor jetzt → danach, 🍀 Deckel danach) und Glück-Balken; Bedingungen als Haken-Liste mit Balken;
Welten als 4×3 Etappen-Felder (✔ / 🔒 Schwelle; seit 09.12.2026 Zeitalter mit T1–T3 und Boss, siehe unten); roter Block "Das verlierst du" mit "🦖 N Dinos weg" und
"🪙 X Münzen weg" (`coins`/`coinsText`, nur wenn > 0); ein Knopf "♻️ Rebirth jetzt (×F)". Im HUD leuchtet
"Rebirth bereit!" (Abschnitt 4).

- Oben: "Rebirths: N · Rebirth-Faktor ×F", Untertitel, "Nach dem Rebirth: Faktor … , Glück-Deckel …", Balken erspieltes Glück
  (`earnedText / capText`, `luckWins / winsForCap` Glücks-Siege).
- Links: **Bedingungen** (`conditions`: Haken, Text, Balken `progress`), Fossilien und Preis; **Zeitalter** (seit 09.12.2026:
  Fortschritt "⚔️ Kreide · Trainer 2/3", je Zeitalter 4 Felder T1 / T2 / T3 / Boss; vorher Welten mit Glücks-Schwellen).
- Rechts (Handy: zuerst): **Das verlierst du** (rot: `dinoCount` und `loses`), Briefkasten-Hinweis (`mailboxDinos > 0`),
  **Das bleibt** (`keeps`), **Das bekommst du** (`gains`). Fehlen Listen, gelten die Texte aus `Config/Rebirth.luau`.
- Unten: Status (`blockedText`, z. B. Kampf/Handel/Ziehung, oder "Alle Bedingungen erfüllt"), letzte Fehlermeldung (rot, 8 s),
  Knopf **Rebirth** (nur bei `canRebirth`).
- Ablauf: Knopf -> `Rebirth.Prepare` (Knopf gesperrt, "…") -> rote Bestätigung (`confirmWarning`, Dinos, Briefkasten, danach,
  Preis) -> **Halten** `holdSeconds` (Maus, Finger, Enter/Leertaste, Controller A; Balken im Knopf, Sound `rebirthCharge`, beim
  Loslassen läuft er zurück) bzw. bei `holdSeconds = 0` zweiter Klick -> `Rebirth.Confirm(token)`.
  Doppelklick-Schutz: nur eine Anfrage gleichzeitig (Notausgang nach 20 s), "Abbrechen" während der Antwort gesperrt.
  Token im Client älter als `tokenSeconds - 2 s` -> vor dem Confirm neu `Prepare`. Antwort `tokenExpired`/`tokenInvalid` ->
  Meldung im Dialog, nochmal halten. Andere Fehler -> Dialog zu, Meldung im Fenster und als Toast, Sound `error`.
  Keine Antwort (Remote-Fehler) -> nicht automatisch wiederholen, Hinweis "Prüf deinen Stand".
- Global (auch ohne offenes Fenster, `init.luau`): `Rebirth.Done` -> Vollbild-Effekt (`RebirthFx`, DisplayOrder 18,
  `Rebirth.ui.effectSeconds`, Tippen beendet ihn ab 0,8 s, Sound `rebirthDone`, Trophäe falls `trophyName`);
  `Rebirth.WorldUnlocked` -> Toast "title body" sofort, Banner "Neue Welt offen!" (`WorldUnlockFx`, DisplayOrder 17, Farbe des
  Portals aus `Config/Lobby.portalLook`, Sound `worldUnlock`); im Kampf wartet das Banner bis Kampfende.
- Eier statt Packs (09.12.2026): Die Welten-Liste (4 × 3 Etappen mit Glücks-Schwellen) ist ersetzt durch **Zeitalter**: 4 Zeilen
  (Trias, Jura, Kreide, Eiszeit) × 4 Felder T1 / T2 / T3 / Boss mit ✔ besiegt, ⚔ nächster Kampf, 🔒 (Attribut `AgeProgress`
  über `UI/WorldLock`). Im roten Verlust-Block steht "Trainer, Boss und Eier fallen zurück, Start in Trias". Das Banner nach
  `Rebirth.WorldUnlocked` heisst "Neues Zeitalter offen!" (Ersatz-Titel in `RebirthFx.luau` `SETTINGS`, nicht mehr aus `Config/Worlds`).

### 5b. Eier-Reiter im Shop (Eier statt Packs 09.12.2026, `EggShop.luau`)

Ersetzt den Pack-Reiter (Reiter-ID bleibt `packs`, Name "Eier", Symbol 🥚). Daten: `Draw.GetPacks` (Liste mit 28 Eiern,
`ages`, `tripleOpen`), `Draw.GetOdds(eggId)` (wenn Chancen fehlen), Spieler-Attribute `UnlockedEggs` / `AgeProgress` (über
`UI/WorldLock`). Namen, Preise, Inhalt und Chancen kommen zur Laufzeit vom Server bzw. aus `Config/Eggs.luau`, nichts ist fest
eingetragen. Fehlt die Server-Liste, zeigt der Reiter die Eier aus `Config/Eggs.luau` (ohne Chancen, Kaufen gesperrt).

- Oben: Zeitalter-Chips (gesperrte mit 🔒, Tooltip "Erst nach dem …-Boss"), Fortschritt "⚔️ Jura · Trainer 2/3" und Knopf
  "Trainer & Boss" (`BattleUIController.openTrainer(Zeitalter)`).
- Raster mit den 7 Eiern des Zeitalters: Art (Münzen / Fossil / SPECIAL), Ei-Symbol in der Ei-Farbe, Name, "🍀 ×N · X Arten",
  Preis mit Währung, "Dir fehlen …" bzw. "🔒 Besiege Trainer N in …" (Boss: "Besiege den Boss von …"). Spezial-Ei: goldener
  Rahmen und Schild "SPECIAL" (der Name selbst enthält kein "Special"). Läuft Auto Open für ein Ei, trägt es "🔁 AUTO".
- Tippen auf ein Ei öffnet den Dialog (immer, auch zum Kaufen): Zeitalter, Art, Preis und Kontostand; Chancen pro Ei (nur
  Seltenheiten mit p > 0, nie Ungewöhnlich; `Rarities.drawable`), Deckel-Hinweis, **Inhalt** nach Seltenheit gruppiert
  (bis 9 Arten je Ei, Liste scrollt), Varianten-Chancen. Knöpfe: «Öffnen · Preis» (×1), «×3» (nur mit Gamepass Triple Open,
  sonst Kauf-Angebot), Schalter **Auto Open** (bindet Auto Open an dieses Ei, ohne Pass: Kauf-Angebot; gesperrtes Ei: Hinweis).
  Gekauft wird nur mit sichtbaren Chancen.
- Hinweise zum Kauf (zu wenig Geld, gesperrt, Inventar voll) zeigt der DrawUIController (`Draw.Notice`), nicht der Shop.
- Neu laden: beim Öffnen, bei Änderung von `UnlockedEggs` / `AgeProgress` / `Age` (verzögert), Münzen und Fossilien nur neu
  gezeichnet. Werte in `EggShop.luau` `SETTINGS` (Kachel-Grössen, Dialog-Breite, Farben je Zeitalter).
- Phase 2 UI (09.12.2026, Agent STORE): Reiter im neuen Stil (`UIStyle/Kit`, `UIStyle/Screens/Store/Parts.luau`). Oben ein
  Feld mit den Zeitaltern als Bonbon-Knöpfe, Fortschritt und "Trainer & Boss"; Kacheln mit Band oben links, rundem "%"-Knopf,
  Ei-Kreis (Platzhalter bis echte Ei-Bilder), Preis-Knopf (grün = leistbar, grau = zu teuer, abgedunkelt = gesperrt). Das
  Ei-Fenster ist eine Tafel im Band "dialogs" (`Parts.sheet`): Chancen-Tabelle in Seltenheitsfarben, Inhalt als Dino-Karten
  (`Kit.card`), unten «Öffnen», «×3», «Auto». `EggShop.render(list, width)` bekommt jetzt die Listenbreite dazu.

### 5e. Store und Eier-Vorschau (Phase 2 UI 09.12.2026, Agent STORE)

Dateien: `Windows/Shop.luau`, `EggShop.luau`, `Purchase.luau`, `Windows/SeasonPass.luau`, `UIStyle/Screens/Store/Parts.luau`
(Bausteine: Banner, Pille, Abschnitt, Feld, Tafel im Band "dialogs", Chancen-Tabelle), `Controllers/EggPreviewController.luau`.

- **Store** (Referenz 03_Store, Neubau-Prompt Abschnitt 3): Familie "economy" (Bernstein-Kopf, Korb schräg über dem Rand).
  Links senkrechte Reiter "Angebote" und "Eier", darunter Glück, Münzen, Fossilien. Rechts eine Liste breiter Banner: Bilder
  links (mehrere mit "+"), Titel, Wirkung gross ("×1 → ×2 für alle", "×5 Glück", "1'500 Fossilien"), Beschreibung, grüner
  Knopf mit Robux-Preis, runder "%"-Knopf (nur Angebote mit Chancen). Zustände: "Besitzt du", "Freigeschaltet" (Auto Open aus
  der Spielzeit), "Wird bestätigt …", "Bald" (`available = false`), Countdown (Meteor-Abklingzeit). Über "Server-Glück" und
  "Glück & Boosts" je ein Feld mit Pillen (Server-Glück, Meteor, aktive Boosts, Trank-Vorrat mit "Trinken", Rebirth-Skips).
- Reihenfolge: Starter-Pack (Regenbogen, Schild "OP-WERT!"; erscheint nur, wenn der Server ein Angebot `Starter…` schickt;
  mehrere Bilder über das Feld `items = { { icon, amount } }`), Server-Glück, Glück & Boosts, Fossilien, Gamepässe,
  Saison-Pass Premium. Angebote mit anderen Reitern (`playtime`, `traits`, `rebirth`) bleiben ausserhalb des Stores.
- `ctx.open("Shop", { tab = ... })` bleibt gleich: `passes`/`boosts`/`currency`/`server`/`seasonPass` öffnen "Angebote" und
  scrollen zum Abschnitt; `packs`/`eggs`/`eier` öffnen "Eier".
- **Eier-Vorschau in der Welt** (`EggPreviewController`): erscheint, sobald der `ProximityPrompt` "EggBuyPrompt"
  (`LobbyAction = "EggBuy"`, `EggId`/`PackId`) sichtbar wird, und verschwindet beim Weggehen (`PromptHidden`, 0,15 s
  Verzögerung). Eigenes ScreenGui "EggPreview" (DisplayOrder 11, kein Abdunkeln, keine Unschärfe, rechts am Rand; PC
  senkrecht mittig, Handy oben rechts, unten Platz für den Sprung-Knopf). Inhalt: Ei-Name, Preis mit Währung, Band
  (Münzen-/Fossil-/Spezial-Ei), bei gesperrtem Ei roter Streifen "Gesperrt: …" (`WorldLock.eggLockText`), Raster aller
  Arten des Eis (`Config/Eggs` Pool, Seltenheit aus `Data/DinoStats`, nach Seltenheit sortiert, Secret nur im Spezial-Ei) als
  Dino-Karten mit Feld "Chance". Die Chancen bleiben vorerst leer ("?%"); **einzige Stelle für echte Werte:**
  `EggPreviewController.chanceOf(eggId, dinoId) -> number?` (0..1). Versteckt im Kampf, bei offenem Menü, Zieh- oder Kampf-UI.
  Ohne Ei-Models (Map `enabled = false`) gibt es keinen Prompt und damit nichts zu tun. Tippen auf eine Karte öffnet den
  Store beim Ei-Fenster dieses Eis.
- Bilder ohne Studio: `tools/uiview/neu/screens_store.py` (store, store_starter, eier, ei_fenster, saisonpass,
  vorschau_Kreide_2, vorschau_Kreide_7; PC und Handy).

### 5c. Lexikon (Phase 2 UI 09.12.2026, `Windows/Lexicon.luau`, `UIStyle/Screens/Rebirth/LexiconDetail.luau`)

- Tafel "Lexikon" (Familie `collect`, blau), rechts in der Kopfleiste "x/174 gefunden" (`progress.total.entriesFound/entries`).
- Rechts neben der Tafel senkrechte Reiter (`Kit.tabs`, vertical): je Seltenheit, die im Katalog vorkommt (Gewöhnlich, Selten,
  Episch, Legendär, Mythisch, Secret), plus "Hybride" (Farbe aus der Neon-Variante). PC: "gefunden/gesamt" klein im Reiter.
  Tafel und Reiter stehen zusammen mittig; die Tafelbreite wird beim Aufbau so begrenzt, dass beides auf den Bildschirm passt.
- Oben im Inhalt ein Balken in der Reiterfarbe ("Episch: 12/28 gefunden"), darunter `Kit.grid` mit `Kit.card`:
  gefunden = Bild + Name + Strahlen, nicht gefunden = dunkle Silhouette mit "?", "???" und Strahlen.
- Klick auf eine Karte: Detail-Tafel im Band "dialogs" (grosse Karte, Nummer, Seltenheit · Zeitalter, Werte auf Level 1,
  Spezial, Passiv, Eltern bei Hybriden, Fakt; Varianten als Chips, Klick färbt die Karte). Nicht gefunden: nur Zeitalter und
  Hinweis, wie man ihn findet.
- Daten wie bisher: `GetCatalog` einmal, `GetCollection` bei jedem Öffnen (Wiederholung 2,5 / 5 / 10 s), `NewEntry` setzt Bits.

### 5d. Hybrid-Fuser (Phase 2 UI 09.12.2026, `Windows/Lab.luau`, `UIStyle/Screens/Rebirth/FuseFx.luau`)

- Tafel "Hybrid-Fuser" (Familie `collect`, DNA-Icon). Links die Bühne [Dino 1] + [Partner] = [Hybrid]; leere Plätze sind
  `Kit.slot`, gefüllte `Kit.card` (Klick nimmt den Dino heraus). Der Hybrid erscheint nach `Lab.Preview`: Silhouette mit "?" und
  Name "???", solange `hybrid.discovered` falsch ist (neu im Server, Ersatz `not firstTime`), sonst Bild und Name.
- Darunter "Beide Dinos werden verbraucht" (Sperrgrund `blockers` in Rot, hohe Warnung in Bernstein), unten "Du hast …" und der
  grüne Knopf **Kaufen** mit dem Fossilien-Preis in der Pille (grau, solange `canFuse` fehlt; Druck nennt den Grund).
  Hohe Warnungen fragen vorher mit `Kit.confirm`; sonst geht `Lab.Fuse(uidA, uidB, previewKey)` sofort.
- Rechts die Liste: Schritt 1 alle eigenen Nicht-Hybride, die in einem Rezept vorkommen (mit Partner im Inventar zuerst);
  nach Dino 1 nur Partner, die mit ihm einen Hybriden ergeben (`Config.Hybrids.getHybridFor`, nur zum Filtern). Kein Partner:
  Hinweis "Kein passender Partner im Inventar. X passt zu N Arten, die du noch nicht hast …" (nur die Zahl, keine Namen:
  Rezepte zeigt erst die Vorschau, `Lab.md`).
- Nach der Fusion (`Lab.Fuse`-Antwort oder `Lab.Fused`, doppelt über `fusionNumber` gefiltert): `FuseFx.play` (Tafel abdunkeln,
  Eltern fliegen zusammen, Blitz, Hybrid-Karte mit Strahlen, "Neu im Lexikon!"; Tippen schliesst). **Haken für die grosse
  Animation:** `FuseFx.custom = function(opts) … opts.onDone() end`; Fehler darin fallen auf die einfache Fassung zurück.

### 5f. Inventar, Team, Handel (Phase 2 UI 09.12.2026, Agent INVENTAR)

Dateien: `Windows/Inventory.luau`, `Windows/Team.luau`, `Windows/Trade.luau`, `Actions.luau` (Dialoge) und neu
`UIStyle/Screens/Inventar/`: `DinoCards` (Karte), `DinoGrid` (virtuelles Raster), `Dialog` (Bestätigung im Band "dialogs"),
`DinoDetail` (Detail-Tafel). Bild-Nachbau: `tools/uiview/neu/screens_inventar.py`.

- **Karten (`DinoCards`):** Seltenheits-Hintergrund und -Rand, Aura bei Legendär/Mythisch/Secret, Level oben links,
  Varianten-Abzeichen oben rechts, Schaden/Leben, Name, Seltenheit; grüner Haken unten rechts = im Team oder Pet.
  Marken links: Favorit, Gesperrt, Fossil. Gewählt = grüner Schleier mit Haken, nicht möglich = dunkler Schleier.
  Die Karte wird in Grundgrösse gebaut und mit einem `UIScale` auf die Zellbreite gebracht.
- **Raster (`DinoGrid`):** nur die sichtbaren Reihen plus Reserve werden gebaut (Ring-Puffer); beim Scrollen bekommen die
  Karten neue Daten. 300 Dinos auf dem Handy: 21 Karten statt 300. Spalten aus Zielbreite (PC 172, Handy 100).
  Auf Touch-Geräten misst `DinoCards` nach dem Öffnen die Bildrate; unter `lowFps` zeigt das Raster keine 3D-Vorschau
  (Details zeigen sie weiter).
- **Inventar:** Kopf "Inventar" mit Rucksack, rechts "belegt/Plätze" (rot, wenn voll). PC: Suche, Sortier-Knopf (wechselt
  Seltenheit → Level → Zeitalter → Neueste), Filter-Knopf mit Zähler; Handy: dieselbe Leiste in der Kopfleiste, nur Symbole.
  Filter-Klappe: Seltenheit, Zeitalter, "Nur" (Varianten, Hybride, Favoriten), "Alle" setzt zurück. Fuss: «Mehr Platz»
  (blau, Preis in Fossilien in der Pille, "MAX" wenn voll ausgebaut, vorher Bestätigung, `Inventory.BuySlots`),
  «Beste ausrüsten» (`Companion.EquipBest`), «Verkaufen» (Mehrfach-Verkauf).
- **Mehrfach-Verkauf statt `keepLeveled`:** Seit dem Rebirth-Umbau fallen alle Dinos auf Level 1; "gelevelte behalten"
  schützte darum nichts mehr. Neu wählt man Seltenheiten und "Je Art den besten behalten" (Standard an): pro Art bleibt
  der beste (Variante, Fossil, Level, Favorit). Varianten, Hybride, Fossile, Team, Pets, Park, Favoriten und Gesperrte
  sind nie dabei. Der Client schickt die Liste an `Inventory.PreviewSell("uids", uids)` und verkauft mit
  `Inventory.Sell(uids)` (höchstens `maxSellPerRequest`); der Server prüft jede uid. Stimmt die Vorschau nicht mit der
  Liste überein, bleibt «Verkaufen» grau und die Liste wird neu geladen.
- **Team:** Reiter "Kampf-Team" / "Pets" in der Kopfleiste. PC: Plätze senkrecht links (⬆️ / X / ⬇️ daneben), Handy:
  waagrecht (⬅️ / X / ➡️ darunter). Nummer des Platzes unten links (oben links sitzt das Level). Leerer Platz "+ Dino
  wählen"; der gewählte Platz hat einen gelben Rand, dann Dino im Raster antippen. Pets-Reiter: Pillen für Plätze und
  Münzen/s, Pets zuerst im Raster, «Beste ausrüsten», «Mehr Pets» (Shop `slots`).
- **Handel:** Lobby: links Spieler im Server (Avatar, Anzeigename, @Name, «Anfragen»), rechts Anfragen (✔ / X, eigene mit
  "Zurück"), unten "Anfragen an/aus" und "Verlauf". Im Handel: zwei Hälften mit Avatar, Name, @Name, Status-Pille
  ("✔ Bereit · n/12") und Inventar-Raster. Eigene Seite: angebotene Dinos zuerst und grün mit Haken, nicht handelbare
  (Gesperrt, Pet, Park, Team je nach `Config/Trade`) dunkel; Antippen = `AddDino`/`RemoveDino`. Partner-Seite:
  `GetPartnerDinos` (nur lesen) plus seine angebotenen Dinos. Mitte: Tausch-Kreis "⇄". «Annehmen» = `SetReady(true)`
  (danach "Warte ...", Antippen nimmt es zurück); sind beide bereit, öffnet das Prüf-Fenster "Du gibst" / "Du bekommst"
  mit grossen Karten und Countdown, ab dann ist nichts mehr änderbar; «Bestätigen» = `Confirm(revision)`, «Zurück» =
  `SetReady(false)`. «Ablehnen» bricht ab (der Server überträgt dann nichts). Handelsanfrage als Dialog
  "HANDELSANFRAGE"; läuft sie ab, schliesst sie ohne Ablehnung.

## 6. Antworten auf Fehler

Fehlt ein Dienst oder antwortet er mit `nil` (zu viele Anfragen), zeigt das Fenster einen Hinweis und versucht es bei Bedarf erneut (Lexikon, Bestenlisten, Packs per Knopf).
`Remotes.luau` merkt sich fehlende Remotes für 45 s (der Client-`Net` würde sonst bis zu 30 s warten und mit einem Fehler abbrechen).

## 7. Offene Werte (Standard, am Anfang jeder Datei änderbar)

| Wert | Standard | Wo |
|---|---|---|
| Zielhöhe für den UIScale (PC / Handy) | 760 / 520 | `Kit.Settings.targetHeightPc/Touch` |
| Skalierungsgrenzen | 0,75–1,4 (PC), 0,8–1,4 (Handy) | `Kit.Settings.minScale*`, `maxScale` |
| Kompakt-Schwelle (Breite / Höhe) | 780 / 470 | `Kit.Settings.compactWidth/compactHeight` |
| 3D-Vorschau in Karten | an | `Kit.Settings.use3D` |
| Karten pro Seite (PC / Handy) | 24 / 12 | `Kit.Settings.pageSizePc/Touch` |
| 3D-Modelle pro Frame (PC / Handy), Zeitbudget | 2 / 1, 7 ms | `Kit.Settings.buildsPerFrame*`, `buildBudgetSeconds` |
| Kamera (Richtung, Blickwinkel, Abstand) | `(-0.75, 0.38, -1)`, 32, 0,85 | `Kit.Settings.cameraDirection/cameraFov/cameraFit` |
| Drehgeschwindigkeit der grossen Vorschau | 0,55 rad/s | `Kit.Settings.spinSpeed` |
| Meldungen: gleichzeitig / Dauer / Abstand oben | 4 / 3,5 s / 58 | `Kit.Settings.maxToasts/toastSeconds/toastTop` |
| Tooltip: Wartezeit PC / langes Drücken Handy | 0,35 s / 0,4 s | `Kit.Settings.tooltipDelay/tooltipTouchHold` |
| Wartezeit der Startabfragen | 6 Versuche, 4 s x Versuch | `State.luau` `SETTINGS` |
| Fenster vorab bauen | `Trade`, nach 2 s | `init.luau` `SETTINGS.preload` |
| Lobby-Zonen anmelden | 20 Versuche alle 3 s | `init.luau` `SETTINGS.zoneAttempts/zoneRetrySeconds` |
| Tastenkürzel | I, T, B, L, P, M | `Hud.luau` `SETTINGS.keys` |
| HUD-Grössen (UI-Stil-Runde) | Pillen 40 hoch (Handy 32), Menü-Knöpfe 64 (Handy 54) in 2 Spalten, Eier/Kampf 180x64 (Handy 150x54), Fortschritts-Pille 300 breit (Handy 250), "Rebirth bereit!" 260x52 (Handy 220x44) | `Hud.luau` `SETTINGS` |
| Stil: Text-Outline, Knopf-Federn, Glanz, Konfetti | an, an, an (0,35 Umdrehungen/s), 60 Teile 2,2 s | `Kit.Settings.textOutline/buttonBounce/shine/shineSpeed/confettiCount/confettiSeconds` |
| Stil: Pop-in, Hover/Press | 0,28 s ab 0,6; 1,06 / 0,93 | `Theme.anim.pop/popFrom/hoverScale/pressScale` |
| Icons (Emoji, Platz für Bild-IDs) | siehe Datei | `Config/UiIcons.luau` (`emoji`, `assetIds`) |
| Hybrid-Fuser: Tafel, Bühnenbreite, Karten (PC / Handy) | 900x540, 516 / 352, 140x174 / 88x110 | `Windows/Lab.luau` `SETTINGS` |
| Fusions-Animation: Abdunkeln, Flug, Blitz, Pop, Anzeige, Tippen ab | 0,2 s, 0,45 s, 0,28 s, 0,45 s, 2,6 s, 0,7 s | `UIStyle/Screens/Rebirth/FuseFx.luau` `Settings` |
| Lexikon: Tafel, Reiter (PC / Handy), Karten PC | 820x560, 176x46 / 160x32, 144x176 | `Windows/Lexicon.luau` `SETTINGS` |
| Verkaufs-Warnung ab Seltenheit | Stufe 4 (Epic) | `Actions.luau` `SELL_WARN_RARITY_ORDER` |
| Chancen-Dialog (Tafel im Band "dialogs"), Ein-Klick-Kauf | 580x460, `oneClick = true` | `Purchase.luau` `SETTINGS` |
| Store: Tafel, linke Spalte (PC / Handy) | 1040x660, 180 / 140 | `Windows/Shop.luau` `SETTINGS` |
| Store-Banner: Höhe, Kauf-Knopf, "%"-Knopf (PC / Handy) | 124 / 96, 168x58 / 128x46, 44 / 38 | `UIStyle/Screens/Store/Parts.luau` `SETTINGS` |
| Saison-Pass: Tafel, Spaltenbreite (PC / Handy) | 1040x600, 124 / 104 | `Windows/SeasonPass.luau` `SETTINGS` |
| Eier-Vorschau: Karten, Spalten, Abstände zum Rand (PC / Handy) | 100x124 / 62x76, 3 / 4–6, rechts 16 / 8 | `EggPreviewController.luau` `SETTINGS` |
| Menü-Grösse (Einstellung) | 80 % bis 130 %, Schritt 5 % | `Windows/Settings.luau` `SETTINGS` |
| Lautstärke-Regler: Schritt, Ersatz-Standard | 5 %, 1 / 0,5 / 0,9 | `Windows/Settings.luau` `SETTINGS.volumeStep/fallbackVolume` |
| Breite Knopf "Vorschlag" (Phase 2 UI) | 230 (Fuss-Knopf) | `Windows/Team.luau` `SETTINGS.suggestWidth` |
| Inventar (Phase 2 UI): Tafel, Kartenbreite (PC / Handy), Such-Wartezeit | 1000x640, 172 / 100, 0,2 s | `Windows/Inventory.luau` `SETTINGS` |
| Mehrfach-Verkauf: vorgewählte Seltenheiten, "Je Art den besten behalten", Vorschau-Wartezeit | Gewöhnlich + Ungewöhnlich, an, 0,3 s | `Windows/Inventory.luau` `SETTINGS.bulkDefaultRarities/bulkKeepBest/bulkPreviewDelay` |
| Team (Phase 2 UI): Tafel, Plätze-Spalte, Kartenbreite (PC / Handy) | 1000x640, 232, 150 / 92 | `Windows/Team.luau` `SETTINGS` |
| Handel (Phase 2 UI): Tafel, Kartenbreite (PC / Handy), Prüf-Fenster, Partner-Liste frühestens neu laden nach | 1240x660, 124 / 76, 940 breit, 1,5 s | `Windows/Trade.luau` `SETTINGS` |
| Schwaches Handy (Raster ohne 3D): Messung nach, Dauer, Grenze | 1,5 s, 2,5 s, 32 FPS | `UIStyle/Screens/Inventar/DinoCards.luau` `SETTINGS.perfDelay/perfSeconds/lowFps` |
| Partner-Inventar im Handel: höchstens | 300 Dinos | `TradeService` `PARTNER_VIEW_MAX` |
| Teamgrösse für den Vorschlag (Ersatz) | 3 | `UI/TeamSuggest.luau` `defaultTeamSize` |
| Bestenlisten: Abfragen | frühestens alle 4 s, Wiederholung 3/6/12 s | `Windows/Leaderboards.luau` `SETTINGS` |
| Park-Liste: Abfragen | frühestens alle 2 s | `Windows/Park.luau` `SETTINGS` |
| Rebirth-Fenster (Phase 2 UI): Grösse, Zeilenhöhe, Knopfbreite, Notausgang | 660x470, 58 (Handy 42), 230 (Handy 196), 20 s | `Windows/Rebirth.luau` `SETTINGS` |
| Rebirth-/Welten-Effekt: Ringe, Strahlen, Funken, Banner-Dauer und -Grösse | 3 / 6 / 28, 3,8 s, 540x136 | `RebirthFx.luau` `SETTINGS` |

## 8. Offene Punkte und Risiken

- **Kein Studio-Test.** Alle Layouts (Pixelmasse, besonders Handy quer) sind nach Rechnung gebaut, nicht gesehen.
- Es gibt keinen Server-Speicher für Anzeige-Einstellungen; sie gelten nur pro Sitzung.
- Die aktuelle Siegesanimation liefert der Server nicht (`Battle.GetState` enthält sie nicht): die Einstellung zeigt erst nach dem Speichern einen Haken.
- `Lexicon.NewEntry`: Das Zieh-UI zeigt neue Einträge in seiner Enthüllung selbst; die Meldung des Menüs kann dann doppelt erscheinen (abschaltbar über "Benachrichtigungen"). Menü-Meldungen liegen seit der Fehler-Runde B über allen UIs (DisplayOrder 100) und sind auch während der Enthüllung sichtbar. STUDIO-TEST: verdecken sie dort wichtige Teile der Enthüllung?
- Das Format von `blocked` in `Inventory.PreviewSell` ist nicht dokumentiert; der Client nutzt nur `count`, `total`, `currencyName`. Der Mehrfach-Verkauf (Phase 2 UI) ruft `PreviewSell("uids", uids)` und gibt «Verkaufen» nur frei, wenn `count` gleich der Anzahl gewählter uids ist (`Sell` ist alles oder nichts).
- Die Form der abgeholten Listen im Saison-Zustand ist nicht festgelegt; `Util.hasClaimed` akzeptiert Listen und Tabellen.
- Der Dialog (`Kit.confirm`) wächst mit seinem Inhalt (kein Scrollen). Lange Listen müssen im `build` in einen ScrollingFrame (so im Handelsfenster).
- Trade, Lab, Lexikon, Park laden ihre Daten beim Öffnen; bei Tempolimit des Servers (`nil`) kann das Fenster kurz leer sein.

## 9. Testliste für Studio

1. Start: Output zeigt keine Fehler von `[Menü]` oder `[Kit]`; oben erscheinen die Pillen (Fossilien, Münzen, Glück, Plätze),
   links die runden Menü-Knöpfe in 2 Spalten, unten Eier und Kampf mit Fortschritts-Pille (Abschnitt 4).
2. Handy (Emulator 844x390) und PC (1920x1080): HUD, Fenster und Dialoge ohne Überlappung; Daumen-Knöpfe gross genug; Tooltip an Mausposition (PC) und bei langem Drücken (Handy).
3. Inventar: Suche, Filter, Sortierung; Dino antippen -> Details mit 3D-Vorschau (dreht sich); Verkaufen mit Dialog, Fossilisieren (Level 999), Favorit, Sperren, als Begleiter, ins Team. Phase 2 UI: 300+ Dinos flüssig scrollen (PC und schwaches Handy, Output zeigt keine Fehler von `DinoGrid`); «Mehr Platz» kauft Plätze; «Verkaufen» (mehrfach): Vorschau stimmt, "Je Art den besten behalten" lässt je Art einen übrig, Favoriten/Varianten/Team bleiben.
4. Team: 3 Plätze füllen, Pfeile und X, Reihenfolge nach Neuladen gleich; Handy-Layout (Plätze waagrecht über dem Raster). Pets-Reiter: Ausrüsten/Ablegen, «Beste ausrüsten», «Mehr Pets» öffnet den Shop. "Vorschlag" setzt die drei stärksten Dinos. Phase 2 UI: Fenstergrösse während offen ändern (Plätze werden nur beim Bau gelegt).
5. Shop: beide Reiter; Robux-Kauf mit einem Klick öffnet direkt das Roblox-Kauffenster (kein `oddsRequired`-Dialog), "%"
   zeigt die Chancen über dem Store; `Shop` mit `tab = "server"` scrollt zum Abschnitt; Handy quer: Banner lesbar, nichts
   überlappt; Glückstrank trinken. Eier-Vorschau: an ein Ei-Model laufen -> Vorschau rechts, weggehen -> weg; gesperrtes Ei
   mit rotem Streifen; Handy: Sprung-Knopf frei, Kamera frei. Reiter Eier: Zeitalter
   wechseln, gesperrtes Ei zeigt den Trainer-Hinweis, Dialog mit Chancen und Inhalt (Kreide-Ei mit 9 Arten: Liste scrollt),
   «Öffnen» (Show), «×3» mit Triple Open, Auto Open an/aus; Spezial-Ei mit goldenem Rahmen und "SPECIAL". Ei-Prompt in der
   neuen Lobby öffnet den Dialog des richtigen Eis. Nach einem Trainer-Sieg: Toast "🥚 Neu offen", Ei ohne Neuladen offen.
6. Saison-Pass: Stufen scrollen (beim Öffnen steht die aktuelle Stufe links im Bild), Belohnung abholen, "Alle abholen"
   mit Zähler, Premium-Kauf (ein Klick), Badge am Menü-Knopf; Handy: Belohnungstext in den kleinen Feldern lesbar.
7. Handel mit zwei Spielern (Studio "Start Server mit 2 Spielern"): Anfrage, Angebot, beide bestätigen, Countdown, Abschluss mit Zusammenfassung, Verlauf. Phase 2 UI: Avatare laden (`rbxthumb`), Partner-Raster zeigt sein Inventar (`GetPartnerDinos`), angebotene Dinos grün mit Haken auf beiden Seiten, "⇄" wird dargestellt, Prüf-Fenster öffnet bei beiden bereit, Abbruch überträgt nichts.
8. Hybrid-Fuser (09.12.2026): Dino 1 wählen -> Liste zeigt nur passende Partner (oder den Hinweis); Partner wählen -> Vorschau
   (Silhouette bei neuem Hybrid, Preis in der Pille, "Kaufen" grün); Dino im Team -> Bestätigung; Fusion: Eltern fliegen
   zusammen, Hybrid-Karte, "Neu im Lexikon!", Tippen schliesst (Handy quer: nichts überlappt). Startpunkte der Eltern stimmen?
9. Lexikon (09.12.2026): Reiter rechts neben der Tafel (Handy quer: passt alles?), "x/174 gefunden", Balken je Reiter,
   Silhouetten mit "?" und Strahlen, Detail mit Varianten-Chips; Masken-`buffer` kommt an (sonst Hinweis im Output).
10. Bestenlisten, Park (Liste, Besuchen, Zurück, Platz-Auswahl am Sockel), Einstellungen (Menü-Grösse, 3D aus, Begleiter ausblenden, Siegesanimation, Ton-Regler wirken sofort).
11. Lobby: jede Zone (Lab, Park, Trade, Shop, Leaderboards, Lexicon, VipLounge ohne Pass) öffnet das richtige Fenster.
12. Zieh-UI öffnen schliesst die Menüs (`MenuController.closeAll()`); Kampf starten: HUD weg, Menüs zu (`InBattle`-Attribut vorhanden?).
13. Leistung auf einem schwachen Handy: Inventar mit vielen Dinos blättern (Seiten, 3D-Aufbau ohne Ruckeln); sonst `Kit.Settings.use3D = false` oder kleinere `pageSizeTouch`.
14. Rebirth (Phase 2 UI 09.12.2026): Vorher→Nachher-Zeilen lesbar (Handy quer), grauer Knopf nennt den Grund, "BIST DU
    SICHER?" -> "Ja, Rebirth" -> Fenster zu, `RebirthFx`, danach Trait-Auswahl; Überspringen mit Chancen-Dialog und Robux.
    Älterer Stand (07.12.2026): Menü -> Rebirth: Bedingungen, Zeitalter (T1–T3, Boss), roter Verlust-Block mit "Trainer, Boss und Eier
    fallen zurück", Briefkasten-Hinweis; Handy-Layout untereinander.
    Rebirth-Knopf nur bei erfüllten Bedingungen; Halten 2 s (Maus, Finger, Enter, Controller A), Loslassen setzt zurück;
    Doppelklick schickt nur ein Prepare. Token 30 s abwarten, dann halten: neues Prepare, Rebirth klappt. Effekt (18) über dem
    Menü, HUD zeigt "Rebirth 1 · ×1,5". Welt aufschalten: Toast + Banner (17), im Kampf erst danach.
15. UI-Stil-Runde (08.12.2026), Vergleich mit den uiview-Bildern (`tools/uiview/uiview.py`, Ausgabe `build/uiview`):
    - Fenster ploppen auf (Pop ab 0,6), Knöpfe federn bei Hover/Druck. Am Handy nur beim Druck, nie doppelt skaliert.
    - Rote X-Knöpfe sind gut erreichbar, Knöpfe mindestens 44 px.
    - Text-Outline ist lesbar, auch bei Fades (TextTransparency): kein Rand ohne Text.
    - Emoji erscheinen in FredokaOne und Gotham, nicht als Kästchen.
    - Legendär+-Karten haben einen Glanz am Rand und nur einen UIStroke.
    - Konfetti bei seltenen Zügen läuft flüssig auf einem schwachen Handy.
    - PC: Die rechte Spalte (Spielzeit, Boosts) und das Kampf-HUD rechts oben kollidieren nicht mit der Roblox-Spielerliste.
    - Handy quer: 6 Pillen oben passen neben die Roblox-Knöpfe. "Rebirth bereit!" leuchtet nur bei `RebirthReady`.
    - Münzen-Pille: zeigt `coins` und "+X/s" (Pets), grau bei AFK.
