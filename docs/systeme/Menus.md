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
| `Lexicon` | `{ category = id? }` |
| `Park` | `{}` (Liste) oder `{ slot = slotKey, uid = uid? }` (Platz-Auswahl) |
| `Rebirth` | – (07.12.2026, Abschnitt 5a) |

Fenster werden erst beim ersten Öffnen gebaut (Ausnahme: `Trade` kurz nach dem Start, damit Handelsanfragen sofort erscheinen).
Scheitert der Bau eines Fensters, kommt eine Meldung "Dieses Fenster ist gerade nicht verfügbar", der Rest läuft weiter.

Andere Controller werden verzögert und in `pcall` aufgerufen (`DrawUIController.open/isOpen/close`, `BattleUIController.open/isOpen/close`,
`LobbyController.onZone`, `ParkController`, `CompanionController`). Fehlt einer, passiert nichts Schlimmes.

### Lobby-Zonen (`LobbyController.onZone`, mit Wiederholung angemeldet)

| Zone | Wirkung |
|---|---|
| `Lab` | DNA-Labor |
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

Aufbau seit der UI-Stil-Runde (08.12.2026, Roblox-Stil, `Hud.luau`; Bild `tools/uiview`, Bildschirm `hud`):

- **Oben Mitte, Pillen** (`Kit.statPill`, runder Icon-Kreis links): 🦴 Fossilien mit "+" (Tippen: Shop, Reiter Fossilien),
  🪙 **Münzen** (State `coins`, fehlt der Wert: 0) mit Marke "+X/s" (Münzen der Pets pro Sekunde, Spieler-Attribut
  `PetCoinsPerSecond` bzw. `companions.coinsPerSecond`; grau bei AFK, weg bei 0), 🍀 Glück (`Draw.GetLuck.totalText`),
  ♻️ Rebirth "N · ×F" (nur ab 1 Rebirth, Tippen: Rebirth-Fenster), 📦 Plätze (rot, wenn voll), 🧪 Trank-Restzeit (nur wenn aktiv).
- **Links, runde Menü-Knöpfe** (`Kit.iconButton`, 2 Spalten, 64 px, Handy 54): Inventar, Team, Shop, Labor, Lexikon,
  Rebirth, Optionen und ☰ "Mehr" (Auswahlfeld: Saison-Pass, Handel, Bestenlisten, Parks).
- **Unten Mitte:** grosse Knöpfe 🥚 **Eier** (Eier statt Packs 09.12.2026: Shop, Reiter Eier im aktuellen Zeitalter;
  vorher 🎲 Ziehen mit Portal-Auswahl) und 🥊 **Kampf** (`BattleUIController.open()`). Darüber die Fortschritts-Pille
  "⚔️ Kreide · Trainer 2/3" (`WorldLock.progressText`, Tooltip mit dem nächsten Kampf; Tippen:
  `BattleUIController.openTrainer(Zeitalter)`). Darüber leuchtet
  **"♻️ Rebirth bereit!"** (pulsierender Rand, `Kit.pulse`, `Kit.shine`), nur solange das Spieler-Attribut `RebirthReady` gilt;
  Tippen öffnet das Rebirth-Fenster (Rebirth mit einem Druck).
- **Rechts:** Spielzeit-Knopf (PlaytimeController, bis 0,42 der Höhe) und Boost-Pillen mit Restzeit (BoostHud, ab 0,45).
- Rote Punkte (Badges): Handel (Anfragen oder laufender Handel), Saison-Pass (abholbare Belohnungen), Inventar (voll), Rebirth (`canRebirth`).
Im Kampf (Spieler-Attribut `InBattle`, setzt der BattleService) verschwindet das HUD und alle Menüs schliessen.
Tastenkürzel am PC: `I` Inventar, `T` Team, `B` Shop, `L` Lexikon, `P` Saison-Pass, `M` Menü (nicht, solange ein Textfeld Fokus hat).

## 5. Fenster und benutzte Remotes

Alle Remotes sind in `docs/systeme/*.md` beschrieben. Der Client sendet nur Anfragen; Ergebnisse kommen vom Server.

| Fenster | Inhalt | Remotes |
|---|---|---|
| Inventar | Raster, Suche, Filter (Seltenheit, Varianten, Hybride, Favoriten), Sortierung, Dino-Details (HP, Angriff, Verteidigung, Tempo, Spezial, Level, Seltenheit, Variante), Verkaufen (mit Vorschau), "Mehrfach verkaufen" (Preis in Münzen), Fossilisieren, Pet, Team, Favorit, Sperren | `Inventory.GetInventory/Update/Notice/PreviewSell/Sell/SellFiltered/SetLocked/SetFavorite`, `Leveling.PrepareFossilize/ConfirmFossilize`, `Companion.Equip/Unequip`, `Battle.SetTeam` |
| Team | 3 Plätze (Reihenfolge = Kampf-Reihenfolge), Pfeile, X, Knopf "Vorschlag" (stärkstes Team); Reiter Begleiter mit freien Plätzen und Glück-Bonus | `Battle.GetState/SetTeam`, `Companion.GetState/Equip/Unequip/State` |
| Shop | Reiter Pässe, Begleiter-Plätze, Glück (Glückstrank, Glück x2), Fossilien (Zweitwährung), Eier (Abschnitt 5b). Chancen vor jedem Kauf | `Monetization.GetStatus/StatusChanged/RequestPurchase/GetOddsForPurchase/UsePotion/PurchaseResult`, `Draw.GetPacks/GetOdds/BuyPack/AutoOpenState/State` |
| Saison-Pass | Stufen mit Gratis- und Premium-Spur, XP-Balken, Abholen, Alle abholen, Premium kaufen | `SeasonPass.GetState/ClaimTier/ClaimAll/State/XpGained`, `Monetization.RequestPurchase` |
| Handel | Lobby (Spielerliste, Anfragen), Angebot, beide bestätigen, Countdown, Verlauf | `Trade.*` (siehe `Trade.md`; `revision` begleitet `SetReady` und `Confirm`) |
| DNA-Labor | 2 Eltern wählen, Vorschau (entsteht ein Hybrid? Kosten, Warnungen), Fusion, Enthüllungs-Animation beim ersten Mal | `Lab.GetInfo/Preview/Fuse/Fused` |
| Lexikon | Silhouetten für nicht Gefundene, Fortschritt, Kategorien, Filter, Detail mit 7 Varianten. Katalog-Format 3: Einträge mit `retired = true` nur, wenn gefunden (zurzeit gibt es keine) | `Lexicon.GetCatalog/GetCollection/NewEntry` |
| Bestenlisten | Siege, Sammlung, Level; eigener Wert und Rang | `Leaderboard.GetBoards/Updated` |
| Einstellungen | Ton (Regler Gesamt, Musik, Effekte), Menü-Grösse, 3D-Vorschau, Tooltips, Benachrichtigungen, Begleiter anzeigen, Siegesanimation, Kampf-Einladungen annehmen | `Battle.SetVictoryAnimation`, `Battle.SetInvitesEnabled` (Stand aus `Battle.GetState().invitesEnabled`; Rest nur lokal) |
| Park | Park-Liste mit Besuchen und Rückkehr; Platz-Auswahl zum Ausstellen | `ParkController` (`getParkList`, `visit`, `returnToLobby`, `place`, `remove`, Signale `SlotSelected`, `Results`, `LocationChanged`) |
| Rebirth | Stufe, Faktor jetzt/danach, Glück bis zum Deckel, Bedingungen, Zeitalter (Trainer 1–3, Boss), Verlust (rot, Dinos, Münzen, "Trainer, Boss und Eier fallen zurück, Start in Trias"), Bleibt, Bekommst, ein Druck | `Rebirth.GetState/State/Request` (Abschnitt 5a), Spieler-Attribut `AgeProgress` |

Globale Meldungen (auch ohne offenes Fenster): `Inventory.Notice` und `Monetization.PurchaseResult` immer; Level-Aufstieg (`Leveling.LevelUp`),
Lexikon (`Lexicon.NewEntry`) und Saison-Stufe (`SeasonPass.XpGained`) nur, wenn "Benachrichtigungen" an ist.

Eigenheiten:

- **Chancen vor dem Kauf (Roblox-Regel):** Angebote mit `showsOdds` zeigen zuerst die Chancen (`GetOddsForPurchase`). Der Server verlangt das ausserdem (`oddsRequired`); der Client fängt die Antwort ab. Der Client meldet nie "gekauft".
- **Fossilisieren** ist zweistufig: `PrepareFossilize` (Token) -> Dialog -> `ConfirmFossilize`.
- **Eier** (09.12.2026) werden über `Draw.BuyPack(eggId, count?)` gekauft (Münzen oder Fossilien, Preis vom Server); die Enthüllung gehört zum Zieh-UI (Abschnitt 5b).
- **Lexikon:** Nicht gefundene Einträge zeigen nur Silhouette, `???`, Nummer und Zeitalter (keine ID, Seltenheit, Werte oder Eltern). Die Masken kommen als `buffer` (Ersatz: Tabelle).
- **Einstellungen** gelten nur für die Sitzung (es gibt keinen Server-Speicher für Anzeige-Einstellungen). "Handelsanfragen annehmen" steht im Handelsfenster.
- **Ton (Fehler-Runde C):** Abschnitt "Ton" mit drei `Kit.slider` (0..1, Schritt 5 %): "Gesamt" `masterVolume`, "Musik" `musicVolume`, "Effekte" `sfxVolume`. Speichern über `State.setSetting`; der SoundController hört auf `State.on("settings")`, die Änderung wirkt sofort. Standardwerte aus `Config/Sounds.defaultVolume` (1 / 0,5 / 0,9), nicht aus `State.DEFAULT_SETTINGS`. Siehe `docs/systeme/Sound.md`.
- **Team-Vorschlag (Fehler-Runde C):** Knopf "Vorschlag" in der Team-Leiste setzt die stärksten Dinos, die nicht im Handel sind (`UI/TeamSuggest.luau`: Seltenheit absteigend, dann Level, dann uid). Gespeichert wird wie sonst über `Battle.SetTeam`; nach Erfolg kommt "Team gesetzt: deine stärksten Dinos.". Zu wenige Dinos: Hinweis statt Speichern; Team schon so: Info-Meldung. Der Tutorial-Schritt "Team" nutzt dasselbe Modul (`TeamSuggest.pick`). Das Modul liegt im ctx als `ctx.TeamSuggest`.

### 5a. Rebirth-Fenster (07.12.2026, `Windows/Rebirth.luau`)

Vertrag mit dem RebirthService: `docs/systeme/Rebirth.md`. Der Zustand liegt in `State` unter `"rebirth"` (`Rebirth.GetState`
beim Start mit Wiederholung, danach `Rebirth.State`), das Fenster zeichnet bei jeder Änderung neu.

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
| Enthüllung im Labor | 0,35 s Einblenden, 1,7 s Schütteln, 0,45 s Blitz, Tippen-Überspringen nach 0,9 s | `Windows/Lab.luau` `SETTINGS.reveal` |
| Verkaufs-Warnung ab Seltenheit | Stufe 4 (Epic) | `Actions.luau` `SELL_WARN_RARITY_ORDER` |
| Chancen-Dialog (Breite, Listenhöhe) | 540, 300 (Handy 200) | `Purchase.luau` `SETTINGS` |
| Menü-Grösse (Einstellung) | 80 % bis 130 %, Schritt 5 % | `Windows/Settings.luau` `SETTINGS` |
| Lautstärke-Regler: Schritt, Ersatz-Standard | 5 %, 1 / 0,5 / 0,9 | `Windows/Settings.luau` `SETTINGS.volumeStep/fallbackVolume` |
| Breite Knopf "Vorschlag" (Handy / PC) | 104 / 130 | `Windows/Team.luau` `SETTINGS.suggestWidthCompact/suggestWidth` |
| Teamgrösse für den Vorschlag (Ersatz) | 3 | `UI/TeamSuggest.luau` `defaultTeamSize` |
| Bestenlisten: Abfragen | frühestens alle 4 s, Wiederholung 3/6/12 s | `Windows/Leaderboards.luau` `SETTINGS` |
| Park-Liste: Abfragen | frühestens alle 2 s | `Windows/Park.luau` `SETTINGS` |
| Rebirth-Fenster: Grösse, Dialogbreite, Halte-Knopf, Token-Puffer, Rücklauf, Notausgang | 1000x640, 540, 66, 2 s, 2,5/s, 20 s | `Windows/Rebirth.luau` `SETTINGS` |
| Rebirth-/Welten-Effekt: Ringe, Strahlen, Funken, Banner-Dauer und -Grösse | 3 / 6 / 28, 3,8 s, 540x136 | `RebirthFx.luau` `SETTINGS` |

## 8. Offene Punkte und Risiken

- **Kein Studio-Test.** Alle Layouts (Pixelmasse, besonders Handy quer) sind nach Rechnung gebaut, nicht gesehen.
- Es gibt keinen Server-Speicher für Anzeige-Einstellungen; sie gelten nur pro Sitzung.
- Die aktuelle Siegesanimation liefert der Server nicht (`Battle.GetState` enthält sie nicht): die Einstellung zeigt erst nach dem Speichern einen Haken.
- `Lexicon.NewEntry`: Das Zieh-UI zeigt neue Einträge in seiner Enthüllung selbst; die Meldung des Menüs kann dann doppelt erscheinen (abschaltbar über "Benachrichtigungen"). Menü-Meldungen liegen seit der Fehler-Runde B über allen UIs (DisplayOrder 100) und sind auch während der Enthüllung sichtbar. STUDIO-TEST: verdecken sie dort wichtige Teile der Enthüllung?
- Das Format von `blocked` in `Inventory.PreviewSell` ist nicht dokumentiert; der Client nutzt nur `count`, `total`, `currencyName`.
- Die Form der abgeholten Listen im Saison-Zustand ist nicht festgelegt; `Util.hasClaimed` akzeptiert Listen und Tabellen.
- Der Dialog (`Kit.confirm`) wächst mit seinem Inhalt (kein Scrollen). Lange Listen müssen im `build` in einen ScrollingFrame (so im Handelsfenster).
- Trade, Lab, Lexikon, Park laden ihre Daten beim Öffnen; bei Tempolimit des Servers (`nil`) kann das Fenster kurz leer sein.

## 9. Testliste für Studio

1. Start: Output zeigt keine Fehler von `[Menü]` oder `[Kit]`; oben erscheinen die Pillen (Fossilien, Münzen, Glück, Plätze),
   links die runden Menü-Knöpfe in 2 Spalten, unten Eier und Kampf mit Fortschritts-Pille (Abschnitt 4).
2. Handy (Emulator 844x390) und PC (1920x1080): HUD, Fenster und Dialoge ohne Überlappung; Daumen-Knöpfe gross genug; Tooltip an Mausposition (PC) und bei langem Drücken (Handy).
3. Inventar: Suche, Filter, Sortierung; Dino antippen -> Details mit 3D-Vorschau (dreht sich); Verkaufen mit Dialog, Fossilisieren (Level 999), Favorit, Sperren, als Begleiter, ins Team. "Mehrfach verkaufen" zeigt Vorschau.
4. Team: 3 Plätze füllen, Pfeile und X, Reihenfolge nach Neuladen gleich; Handy-Layout (links Plätze, rechts Liste). Begleiter-Reiter: Ausrüsten/Ablegen, "Mehr Plätze" öffnet den Shop. Fehler-Runde C: "Vorschlag" setzt die drei stärksten Dinos; passt die Leiste mit dem neuen Knopf auf dem Handy?
5. Shop: jeder Reiter; Kauf eines Zufalls-Angebots zeigt zuerst die Chancen; Glückstrank trinken. Reiter Eier: Zeitalter
   wechseln, gesperrtes Ei zeigt den Trainer-Hinweis, Dialog mit Chancen und Inhalt (Kreide-Ei mit 9 Arten: Liste scrollt),
   «Öffnen» (Show), «×3» mit Triple Open, Auto Open an/aus; Spezial-Ei mit goldenem Rahmen und "SPECIAL". Ei-Prompt in der
   neuen Lobby öffnet den Dialog des richtigen Eis. Nach einem Trainer-Sieg: Toast "🥚 Neu offen", Ei ohne Neuladen offen.
6. Saison-Pass: Stufen scrollen, Belohnung abholen, "Alle abholen", Premium-Kauf, Badge am Menü-Knopf.
7. Handel mit zwei Spielern (Studio "Start Server mit 2 Spielern"): Anfrage, Angebot, beide bestätigen, Countdown, Abschluss mit Zusammenfassung, Verlauf.
8. Labor: Eltern wählen, Vorschau (Hybrid ja/nein, Kosten), Fusion; Enthüllung beim ersten Mal (Handy-Quer: nichts überlappt), "Neu im Lexikon".
9. Lexikon: Silhouetten, Fortschritt, Kategorien, Suche nur in Entdeckten, Detail; Masken-`buffer` kommt an (sonst Hinweis im Output).
10. Bestenlisten, Park (Liste, Besuchen, Zurück, Platz-Auswahl am Sockel), Einstellungen (Menü-Grösse, 3D aus, Begleiter ausblenden, Siegesanimation, Ton-Regler wirken sofort).
11. Lobby: jede Zone (Lab, Park, Trade, Shop, Leaderboards, Lexicon, VipLounge ohne Pass) öffnet das richtige Fenster.
12. Zieh-UI öffnen schliesst die Menüs (`MenuController.closeAll()`); Kampf starten: HUD weg, Menüs zu (`InBattle`-Attribut vorhanden?).
13. Leistung auf einem schwachen Handy: Inventar mit vielen Dinos blättern (Seiten, 3D-Aufbau ohne Ruckeln); sonst `Kit.Settings.use3D = false` oder kleinere `pageSizeTouch`.
14. Rebirth (07.12.2026): Menü -> Rebirth: Bedingungen, Zeitalter (T1–T3, Boss), roter Verlust-Block mit "Trainer, Boss und Eier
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
