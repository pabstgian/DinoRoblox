# Zieh-UI (DrawUIController)

Agent 25, Welle 3. Client-Seite des Ziehens: Zieh-Shows der 7 Seltenheiten, Varianten-Effekte, Server-Ansagen,
Chancen-Anzeige, Auto-Open-Anzeige. Der Server (DrawService, `docs/systeme/Draw.md`) entscheidet alles mit Wert;
die UI sendet nur Anfragen und zeigt an, was zurückkommt.

**Eier statt Packs (09.12.2026):** Karten gibt es nur noch aus Eiern (28 Eier, `src/shared/Config/Eggs.luau`).
Das Portal-Fenster und das Gratis-Ziehen sind weg, es gibt keine Zonen `Portal_<id>` mehr für das Ziehen.
Gekauft wird im Eier-Reiter des Shops (`MenuController/EggShop.luau`, siehe `docs/systeme/Menus.md`) oder am
Ei-Prompt der neuen Lobby (LobbyAction `EggBuy`, öffnet denselben Dialog). Dieser Controller zeigt weiter die
Show jedes Ei-Kaufs (Ei-Name in der Leiste), Hinweise (`Draw.Notice`), Auto Open (an ein Ei gebunden) und die
Chancen-Anzeige für Gamepass-Käufe.

Ordner: `src/client/Controllers/DrawUIController/` (ModuleScript `DrawUIController` mit Kindern).

---

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `init.luau` | Controller: Remotes, Zustand, Kauf-Abstand, Eingabe, öffentliche Funktionen, Weiterleitung zum Eier-Shop |
| `Settings.luau` | alle offenen Werte (Zeiten, Grössen, Farben, Sounds, Grenzen) |
| `Gui.luau` | kleine UI-Hilfen: Instanzen, Knöpfe, Tweens, Maid, Signal, Sounds, Zeit-Text |
| `Fx.luau` | 2D-Effekte: Partikel, Strahlen, Lichtstrahlen, Blitze, Schockwellen, Wackeln, Meteor, Krater, Schriftzug |
| `CardView.luau` | Karte: Rückseite (Zeitalter), Vorderseite mit 3D-Dino im ViewportFrame, Werte, Umdrehen |
| `RarityShow.luau` | die 7 Seltenheits-Shows, Schnell-Aufdecken, dauerhafter Schein, Titel |
| `VariantFx.luau` | Varianten-Effekt obendrauf |
| `Reveal.luau` | Bühne: Warteschlange, Überspringen, Schnell-Modus, mehrere Karten, Leiste unten ("🥚 Ei-Name"), «Nochmal öffnen» |
| `Banners.luau` | Server-Ansagen (alle Spieler), Secret-Strahl in der Welt, Musik-Stopp |
| `Hud.luau` | Hinweise (Toasts) mit Knöpfen, Auto-Open-Anzeige |
| `OddsPanel.luau` | Chancen-Tabellen vor Gamepass-Käufen (`oddsRequired`) |
| `PortalWindow.luau` | **veraltet** (09.12.2026), wird nicht mehr geladen; kann gelöscht werden |

ScreenGuis in `PlayerGui` (alle `ResetOnSpawn = false`):

| Name | DisplayOrder | Inhalt |
|---|---|---|
| `DrawReveal` | 22 | Zieh-Show |
| `DrawOdds` | 24 | Chancen-Anzeige |
| `DrawAnnouncements` | 26 | Server-Ansagen |
| `DrawHud` | 28 | Hinweise, Auto-Open-Anzeige |

(`DrawPortal`, DisplayOrder 20, gibt es seit 09.12.2026 nicht mehr.)

Regel für alle ScreenGuis (Fehler-Runde 07.12.2026, vorher 20/40/50/60/65): Menüs 10–19, Zieh-UI 20–29,
Kampf-UI 30–39.

---

## 2. Remotes (nur über `Shared/Net.luau`)

Felder im Detail: `docs/systeme/Draw.md` (Abschnitt 2 und 6).

| System | Name | Art | Nutzung |
|---|---|---|---|
| Draw | `BuyPack` | Event C→S | `(eggId, count?)`: «Nochmal öffnen» nach einer Show (gleiches Ei, gleiche Anzahl). Den ersten Kauf sendet der Eier-Shop (MenuController) |
| Draw | `SetAutoOpen` | Event C→S | `(true, eggId)` / `(false)`: Auto Open an ein Ei gebunden (Schalter im Ei-Dialog, «Stopp» in der Auto-Anzeige) |
| Draw | `Result` | Event S→C | → Show (`Reveal.push`). `source` "Pack" / "Auto" / "PackReward", `eggId`, `eggName` (alte Felder `packId`, `packName`) |
| Draw | `Notice` | Event S→C | → Hinweis (Abschnitt 6). `tooFast` stellt den Kauf-Abstand nach |
| Draw | `AutoOpenState` | Event S→C | `{ enabled, eggId?, eggName?, reason?, message? }`, Stopp-Hinweis |
| Draw | `State` | Event S→C | Gamepässe, `cooldownSeconds` (Kauf-Abstand), `autoOpen`, `autoEgg`, freie Plätze |
| Draw | `LuckUpdate` | Event S→C | Signal `LuckChanged` |
| Draw | `Announcement` | Event S→alle | Banner |
| Draw | `GetLuck`, `GetState` | Function | Anfangszustand |
| Monetization | `RequestPurchase` | Function | Gamepässe (TripleOpen, FastOpen, AutoOpen), «Plätze kaufen» (InventorySlots). Antwort `oddsRequired` → Chancen zeigen, nach «Kaufen» erneut fragen |
| Inventory | `Update` | Event S→C | freie Plätze (Inventar-Warnung) |

`RequestDraw` und `GetOdds` sendet dieser Controller nicht mehr (der Server antwortet auf `RequestDraw` nur noch
mit `noFreeDraw`). `GetPacks` / `GetOdds` liest der Eier-Shop.

---

## 3. Öffentliche Funktionen

```lua
DrawUIController.open(id)            -- Zeitalter ("Jura") oder Ei-ID ("Jura_3"): öffnet den Eier-Reiter des Shops
                                     -- (Ei-ID: gleich mit dem Dialog dieses Eis). Gibt true zurück, wenn es klappte.
DrawUIController.close()             -- schliesst nur noch die Chancen-Anzeige
DrawUIController.isOpen(): boolean   -- immer false (kein eigenes Fenster mehr)
DrawUIController.showOdds(id)        -- Eier-Shop mit Chancen-Dialog des Eis bzw. des ersten Eis im Zeitalter
DrawUIController.getLuck(): any?     -- letzte Glück-Aufschlüsselung (Felder wie Draw.LuckUpdate)
DrawUIController.getState(): any     -- Gamepässe, autoOpen, autoEgg (Ei-ID), autoName, Kauf-Abstand
DrawUIController.setAutoOpen(on, eggId?)  -- Auto Open für dieses Ei an/aus (ohne Pass: Kauf-Fenster)
DrawUIController.purchase(key)       -- Gamepass kaufen (mit Chancen-Anzeige bei oddsRequired)
DrawUIController.LuckChanged:Connect(function(breakdown) ... end)
```

Öffnen in der Welt: Ei-Prompts der neuen Lobby hört der MenuController (`EggBuy`). Alte Lobby: LobbyController
ruft ohne Anmeldung `DrawUIController.open(PortalId)` auf, das öffnet den Eier-Reiter dieses Zeitalters. Im Kampf
(`InBattle`) öffnet sich nichts (Hinweis).

Interne Schnittstelle `ctrl` (von init.luau an die Teile): `requestDraw(eggId, count)`, `getDrawButtonState(eggId)`,
`getState`, `getLuck`, `isFastMode`, `setFastMode`, `hasFastOpen`, `setAutoOpen`, `purchase`, `buySlots`,
`openInventory`, `openEggShop`, `close`, `stopMusic`, `onCardRevealed`, `onRevealVisibleChanged`.

---

## 4. Eier statt Portal-Fenster (09.12.2026)

- Das Portal-Fenster (Glück-Liste, ZIEHEN-Knopf, Gamepass-Felder, "Letzte Züge", Sperr-Tafel) ist entfernt.
  Kauf, Chancen und Inhalt eines Eis zeigt der Eier-Reiter des Shops (Menus.md, Abschnitt "Eier").
- **Show eines Ei-Kaufs**: Leiste unten "🥚 Ei-Name" (`eggName`, sonst `Eggs.names`) und Glück. Nach der Show
  «Nochmal öffnen ×N» kauft dasselbe Ei mit derselben Anzahl (1 oder 3) nochmal; der Knopf zeigt den Kauf-Abstand
  und ist gesperrt, solange das Ei gesperrt ist. Belohnungs-Eier (`PackReward`) haben keinen «Nochmal»-Knopf.
- **Auto Open**: läuft für genau ein Ei (Schalter im Ei-Dialog). Die Auto-Anzeige unten links zeigt
  "🥚 Ei-Name" und «Stopp». Kleine Ergebnisse nur in der Anzeige, ab Episch die grosse Show.
- **Kauf-Abstand**: `Packs.purchaseCooldown(hasFastOpen)` bzw. `cooldownSeconds` vom Server (1,5 s, mit Fast
  Open 0,75 s). Nach dem Senden bleibt «Nochmal öffnen» gesperrt, bis `Result` oder `Notice` kommt (höchstens
  `pendingTimeoutSeconds`).
- Sperren und Fortschritt (Trainer, Boss) kommen aus den Spieler-Attributen `UnlockedEggs` und `AgeProgress`
  über `src/client/UI/WorldLock.luau` (Glücks-Schwellen und `WorldsUnlocked` gibt es nicht mehr).

---

## 5. Zieh-Shows (Prompt-Tabelle)

| Seltenheit | Show | Dauer (normal) |
|---|---|---|
| Gewöhnlich | Die Karte dreht sich (360°) und deckt sich auf | ~1 s |
| Ungewöhnlich | Grünes Leuchten, Funken, Wackeln | ~1,8 s |
| Selten | Blauer Strahl mit Sound, Funken nach oben, Blitz | ~2,6 s |
| Episch | Bildschirm wird dunkel, lila Blitze (4 + grosser Blitz), Donner | ~3,8 s |
| Legendär | Goldstrahl, Lichtstrahlen, Kamerawackeln, Zeitlupe (Partikel ×0,2), Brüllen, Goldregen | ~5,5 s |
| Mythisch | Himmel wird rot (auch lokaler Farbfilter), Meteor schlägt ein, Krater, der Dino steigt aus dem Krater | ~7,5 s |
| Secret | Musik stoppt, Stille, Regenbogen-Himmel und Regenbogenstrahl; ganzer Server: Banner + Strahl in der Welt + Musik-Stopp | ~9 s |

Ab Episch erscheint ein Schriftzug (EPISCH! / LEGENDÄR! / MYTHISCH! / SECRET!). Nach der Show bleibt ein
Schein hinter der Karte (je seltener, desto stärker).

### Varianten (obendrauf)

| Variante | Effekt |
|---|---|
| Gold | Gold-Funken, Gold-Rahmen mit Schimmer |
| Diamond | Funkel-Sterne, Glanz-Streifen über die Karte |
| Shadow | schwarzer Rauch hinter und vor der Karte, dunkler Rahmen |
| Neon | pulsierende Leuchtlinien an den Kartenkanten |
| Galaxy | Sternenfeld, Sternschnuppen, Nebel-Rahmen |
| Rainbow | Modell wechselt ständig die Farbe (`DinoBuilder.setHueShift`, 20 Hz), Regenbogen-Rahmen, bunte Funken |

Jede Variante: Schriftzug "<NAME>-VARIANTE!", Sound, Funkenstoss.

### Karte

`DinoBuilder.build(dinoId, { detail = "low", variant = …, animated = false })` im ViewportFrame (nur die Karte
in der Mitte dreht sich). Angezeigt: Name, Seltenheit (mit Grössen-Abzeichen), Variante, Zeitalter,
NEU / NEUE VARIANTE, Werte auf Level 1 aus `Config.Leveling.getStats` (HP, Angriff, Verteidigung, Tempo,
Level, Variante), Spezialfähigkeit, Fakt.

---

## 6. Verhalten

- **Überspringen**: Tippen/Klicken irgendwo, «Überspringen», Leertaste/Enter, Controller A/B. Die laufende Show
  bricht sofort ab, alles Vorübergehende wird aufgeräumt, die Karte liegt offen. Bei mehreren Karten deckt
  Überspringen alle restlichen auf.
- **Schnell-Modus** (Tempo `speed.fast`): mit Fast Open (abschaltbar), bei Auto Open und bei Stau (ab 2 wartenden
  Ergebnissen). Legendär und seltener nie kürzer als `speed.fastMinForEvent`.
- **Nach der Show**: «Weiter» oder «Nochmal öffnen» (nur Ei-Kauf, mit Balken für den Kauf-Abstand). Schnell-Modus bis Selten: geht nach
  1,2 s von selbst weiter. Ein neues Ergebnis ersetzt das alte nach 0,6 s.
- **Mehrere Karten** (Triple Open = 3 Eier): Raster, von häufig nach selten; ab Selten kommt die Karte für ihre
  Show in die Mitte und danach zurück.
- **Auto Open**: Ergebnisse unter Episch nur in der Auto-Anzeige unten links (mit «Stopp»); ab Episch die grosse
  Show (steht 4 s).
- **Hinweise** (`Draw.Notice`, Texte vom Server): `noFreeDraw` mit Knopf «🥚 Eier öffnen»; `inventoryFull` /
  `packFull` mit «Verkaufen» / «Plätze kaufen»; `eggLocked` mit Sound `portalLocked`; `noAutoPass` /
  `noTriplePass` mit Kauf-Knopf; `insufficientFunds`, `invalidEgg`, `notLoaded`, `failed` als einfacher Hinweis;
  `tooFast` stellt den Kauf-Abstand nach. Der Eier-Shop zeigt selbst keine Notice-Hinweise (keine doppelten).
- **Kampf** (`InBattle`): Show pausiert (wartende Ergebnisse kommen nach dem Kampf), Banner
  klein am linken Rand, Musik wird nicht angehalten.
- **Eigene Ansage**: Der Server schickt `Announcement` vor `Result`. Die eigene Ansage wird zurückgehalten, bis
  die eigene Show die Karte aufgedeckt hat (höchstens 30 s) – das Banner verrät die Überraschung nicht.
- **Musik-Stopp (Secret)**: angehalten werden laufende Loop-Sounds in `SoundService` (ausser `DrawUISounds`) und
  alle Sounds mit Tag oder Attribut `Music`; nach `secret.musicPauseSeconds` laufen sie weiter. Während der Stille
  ist das SoundService-Attribut `DrawSecretSilence = true` (lokal).
- **Secret-Strahl in der Welt**: lokale Neon-Teile im Ordner `Workspace.DrawSecretBeam` beim Spieler, der es
  gezogen hat (folgt ihm, 14 s).

---

## 7. Offene Werte (`Settings.luau`)

| Wert | Standard | Bedeutung |
|---|---|---|
| `sounds.*` | `""` (stumm) | **Asset-IDs fehlen**: flip, uncommon, rareBeam, epicThunder, legendaryRoar, legendaryChoir, mythicRumble, mythicImpact, secretRise, variant, variantRare, announce, announceSecret. Seit Fix 2 werden sie in `src/shared/Config/Sounds.luau` eingetragen (siehe docs/systeme/Sound.md), nicht mehr hier |
| `soundVolume` | 0,6 | Lautstärke aller Zieh-Sounds, aus `Config/Sounds.drawUIVolume` |
| `speed.normal / fast / fastMinForEvent` | 1 / 0,35 / 0,6 | Tempo-Faktoren der Shows |
| `fastModeDefault` | true | Schnell-Show bei Fast Open standardmässig an (nicht gespeichert) |
| `queueFastThreshold` | 2 | ab so vielen wartenden Ergebnissen schnell |
| `maxQueuedReveals` | 6 | höchstens so viele wartende Shows |
| `autoBigRevealFromOrder` | 4 (Episch) | Auto Open: ab dieser Seltenheit grosse Show |
| `hold.manual / fastLow / auto / pack` | nil / 1,2 / 4 / nil | Stehzeit nach der Show (nil = wartet auf Spieler) |
| `spotlightFromOrder` | 3 (Selten) | mehrere Karten: ab hier Show in der Mitte |
| `multiFlipGap`, `spotlightHoldSeconds`, `gridMaxPerRow` | 0,18 / 1,4 / 5 | Raster |
| `viewport.*` | FOV 35, 28°/s, … | 3D-Vorschau, Regenbogen 20 Hz |
| `cardAspect` | 0,68 | Karten-Seitenverhältnis |
| `pendingTimeoutSeconds` | 2,5 | Klick-Schutz ohne Server-Antwort |
| `autoPendingSeconds` | 1,5 | Auto-Open-Schalter gesperrt bis zur Antwort |
| `cooldownRetryMaxSeconds` | 0,5 | Klick kurz vor Cooldown-Ende merken |
| `banners.*` | 3 / 2 im Kampf, 6 s, 30 s | Banner-Grenzen, eigene Ansage zurückhalten |
| `secret.*` | Strahl 14 s, 600 hoch, Musik 12 s, nicht im Kampf, Tag `Music` | Secret-Effekte |
| `toast.*` | 3,5 s / 7 s mit Knöpfen, 3 gleichzeitig | Hinweise |
| `feedSize`, `oddsRefreshSeconds`, `windowSize`, `minScale`, `maxScale` | | nur noch vom veralteten Portal-Fenster genutzt |
| `portalColors`, `colors`, Schriften | | Aussehen; `useThemeColors = true` übernimmt die Farben aus `src/client/UI/Theme.luau` (Agent 28) |
| `displayOrder.*` | 20 / 22 / 24 / 26 / 28 (bis 07.12.2026: 20 / 40 / 50 / 60 / 65) | Ebenen |
| `lobbyControllerWaitSeconds`, `zonePrefix` | | veraltet (keine Portal-Zonen mehr) |

Spielwerte (Kauf-Abstand, Eier pro Kauf, Chancen, Glück, Preise) kommen vom Server bzw. aus
`Shared/Config` und stehen hier nicht.

---

## 8. Studio-Test-Checkliste

| # | Schritt | Erwartet |
|---|---|---|
| 1 | Play, Shop → Reiter "Eier" (oder Ei-Prompt in der Lobby) | 7 Eier des Zeitalters; Dialog mit Chancen, Inhalt, Preis |
| 2 | Ei kaufen ×1 | Show der gezogenen Seltenheit, Leiste "🥚 Ei-Name"; «Weiter» / «Nochmal öffnen» |
| 3 | «Nochmal öffnen» schnell 10× klicken | genau ein Kauf pro Kauf-Abstand, keine doppelten Shows, keine Fehler |
| 4 | Während der Show tippen | Show bricht ab, Karte offen, nichts hängt (Licht, Zeitlupe, Wackeln zurückgesetzt) |
| 5 | Studio-Test: Rarity über Server-Testfunktion erzwingen (Episch, Legendär, Mythisch, Secret) | jeweilige Show laut Tabelle; Secret: Musik stoppt, Strahl in der Welt, Banner bei allen Clients |
| 6 | Variante erzwingen (alle 6) | Effekt obendrauf; Rainbow: Modell wechselt Farbe |
| 7 | Studio-Test-Gamepässe TripleOpen/FastOpen | ×3 im Dialog: 3 Karten im Raster; Kauf-Abstand 0,75 s; Schnell-Show |
| 8 | AutoOpen im Ei-Dialog an, Shop schliessen | Auto-Anzeige unten links "🥚 Ei-Name" mit «Stopp»; kleine Ergebnisse nur dort, ab Episch Show |
| 9 | Inventar füllen | Hinweis mit «Verkaufen» / «Plätze kaufen»; Auto Open stoppt mit Hinweis |
| 10 | 2 Clients, einer zieht Legendär | anderer sieht Banner sofort; Ziehender erst nach seiner Show |
| 11 | Kampf starten, während eine Show läuft | Show pausiert, Banner klein links; nach dem Kampf geht es weiter |
| 12 | Alter Client-Weg: `Draw.RequestDraw` (z. B. Tastatur-Kürzel eines anderen Systems) | Hinweis `noFreeDraw` mit «🥚 Eier öffnen» |
| 13 | Gesperrtes Ei im Dialog | "🔒 Besiege Trainer N in …", Kaufen gesperrt; nach dem Sieg geht es ohne Neuladen auf |

### `STUDIO-TEST`-Stellen im Code

- `Settings.viewport.distanceFactor` – Dino passt in jeder Drehung in den Rahmen?
- `RarityShow` Mythisch: lokaler `ColorCorrectionEffect` "DrawUIMythicSky" in `Lighting` – überschreibt ein anderes
  System Lighting?
- `RarityShow` Mythisch: 2D-Krater als Kind des ViewportFrames liegt über dem 3D-Bild (Dino steigt "heraus").
- `Banners` Secret-Strahl: Höhe/Breite und Sichtbarkeit aus der Ferne.
- `CardView` Rainbow: Kosten von `setHueShift` bei 20 Hz auf dem Handy.
- `init.luau` Controller A: Reihenfolge GuiService-Auswahl vs. ContextActionService (kein doppeltes Auslösen).
- `Reveal` Leiste: langer Ei-Name plus Glück passt auf dem Handy in eine Zeile?

---

## 9. Hinweise für andere Agenten

- **Agent 27 (Lobby)**: Lobby-Musik bitte mit Tag oder Attribut `Music` versehen (oder als Loop-Sound in
  `SoundService`), damit Secret sie anhalten kann. Zonen `Portal_<id>` werden seit 09.12.2026 nicht mehr genutzt.
- **Agent 28 (Menüs)**: «Verkaufen» ruft `MenuController.open("Inventory")` (Ersatz: `openWindow`,
  `openInventory`); Eier öffnet `MenuController.open("Shop", { tab = "packs", age?, egg? })`. Farben kommen aus `UI/Theme`;
  `UI/Kit` wird nicht benutzt (eigene, kleine Hilfen in `Gui.luau`).
- **Agent 34 (Modelle)**: Legendär "Brüllen" ist ein Sound (`sounds.legendaryRoar`) plus Zoom; eine
  Kiefer-Animation am Modell wäre ein Plus (die Karte baut mit `animated = false`).
- **HUD**: `DrawUIController.LuckChanged` / `getLuck()` für eine Glücksanzeige ausserhalb des Fensters.
