# Zieh-UI (DrawUIController)

Agent 25, Welle 3. Client-Seite des Ziehens: Portal-Fenster, Zieh-Shows der 7 Seltenheiten, Varianten-Effekte,
Server-Ansagen, Chancen-Anzeige. Der Server (DrawService, `docs/systeme/Draw.md`) entscheidet alles mit Wert;
die UI sendet nur Anfragen und zeigt an, was zurückkommt.

Ordner: `src/client/Controllers/DrawUIController/` (ModuleScript `DrawUIController` mit Kindern).

---

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `init.luau` | Controller: Remotes, Zustand, Klick-Schutz, Eingabe, Anmeldung bei der Lobby, öffentliche Funktionen |
| `Settings.luau` | alle offenen Werte (Zeiten, Grössen, Farben, Sounds, Grenzen) |
| `Gui.luau` | kleine UI-Hilfen: Instanzen, Knöpfe, Tweens, Maid, Signal, Sounds, Zeit-Text |
| `Fx.luau` | 2D-Effekte: Partikel, Strahlen, Lichtstrahlen, Blitze, Schockwellen, Wackeln, Meteor, Krater, Schriftzug |
| `CardView.luau` | Karte: Rückseite (Portal), Vorderseite mit 3D-Dino im ViewportFrame, Werte, Umdrehen |
| `RarityShow.luau` | die 7 Seltenheits-Shows, Schnell-Aufdecken, dauerhafter Schein, Titel |
| `VariantFx.luau` | Varianten-Effekt obendrauf |
| `Reveal.luau` | Bühne: Warteschlange, Überspringen, Schnell-Modus, mehrere Karten, Leiste unten |
| `Banners.luau` | Server-Ansagen (alle Spieler), Secret-Strahl in der Welt, Musik-Stopp |
| `Hud.luau` | Hinweise (Toasts) mit Knöpfen, Auto-Open-Anzeige |
| `OddsPanel.luau` | Chancen-Tabellen (Portal, vor Käufen) |
| `PortalWindow.luau` | das Portal-Fenster |

ScreenGuis in `PlayerGui` (alle `ResetOnSpawn = false`):

| Name | DisplayOrder | Inhalt |
|---|---|---|
| `DrawPortal` | 20 | Portal-Fenster |
| `DrawReveal` | 22 | Zieh-Show |
| `DrawOdds` | 24 | Chancen-Anzeige |
| `DrawAnnouncements` | 26 | Server-Ansagen |
| `DrawHud` | 28 | Hinweise, Auto-Open-Anzeige |

Regel für alle ScreenGuis (Fehler-Runde 07.12.2026, vorher 20/40/50/60/65): Menüs 10–19, Zieh-UI 20–29,
Kampf-UI 30–39.

---

## 2. Remotes (nur über `Shared/Net.luau`)

| System | Name | Art | Nutzung |
|---|---|---|---|
| Draw | `RequestDraw` | Event C→S | Ziehen-Knopf, "Nochmal ziehen", Enter / Controller X |
| Draw | `SetAutoOpen` | Event C→S | Auto-Open-Schalter (`true, portalId` / `false`) |
| Draw | `Result` | Event S→C | → Liste "Letzte Züge", Show (`Reveal.push`) |
| Draw | `Notice` | Event S→C | → Hinweis. `cooldown` still (Zeit nachstellen); `inventoryFull`/`partialDraw` mit Knöpfen «Verkaufen» / «Plätze kaufen»; `portalLocked` rot mit Sound `portalLocked`, Fenster neu (Abschnitt 4a) |
| Draw | `AutoOpenState` | Event S→C | Auto-Open-Zustand, Stopp-Hinweis |
| Draw | `State` | Event S→C | Gamepässe, Karten pro Zug, Cooldown, Auto Open, freie Plätze |
| Draw | `LuckUpdate` | Event S→C | Glück-Aufschlüsselung im Fenster, Signal `LuckChanged` |
| Draw | `Announcement` | Event S→alle | Banner |
| Draw | `GetOdds` | Function | Chancen (Fenster-Kurzfassung und Chancen-Anzeige), gecacht, bei Glücksänderung neu (gedrosselt) |
| Draw | `GetLuck`, `GetState` | Function | Anfangszustand |
| Monetization | `RequestPurchase` | Function | «Freischalten» (TripleOpen, FastOpen, AutoOpen), «Plätze kaufen» (InventorySlots). Antwort `oddsRequired` → Chancen zeigen, nach «Kaufen» erneut fragen |
| Inventory | `Update` | Event S→C | freie Plätze / Plätze (Inventar-Warnung) |

`BuyPack` wird hier nicht gesendet (Pack-Kauf gehört zum Shop). Pack-Ergebnisse (`source = "Pack"`/`"PackReward"`)
bekommen trotzdem die Show.

---

## 3. Öffentliche Funktionen

```lua
DrawUIController.open(portalId)      -- "Trias" | "Jura" | "Kreide" | "Eiszeit"; wechselt bei offenem Fenster das Portal
DrawUIController.close()
DrawUIController.isOpen(): boolean
DrawUIController.showOdds(portalId)  -- Chancen-Anzeige, auch ohne offenes Fenster (z. B. Shop, Lexikon)
DrawUIController.getLuck(): any?     -- letzte Glück-Aufschlüsselung (Felder wie Draw.LuckUpdate)
DrawUIController.LuckChanged:Connect(function(breakdown) ... end)
```

Öffnen in der Welt: beim Start meldet sich der Controller mit `LobbyController.onZone("Portal_<id>", fn)` an
(verzögert geladen, `pcall`). Ohne Anmeldung ruft LobbyController ohnehin `DrawUIController.open(PortalId)` auf.
Vor dem Öffnen: `MenuController.closeAll()` (verzögert, `pcall`). Im Kampf (`InBattle`) öffnet sich nichts.

Interne Schnittstelle `ctrl` (von init.luau an die Teile): `requestDraw`, `getDrawButtonState`, `getState`,
`getLuck`, `isFastMode`, `setFastMode`, `hasFastOpen`, `setAutoOpen`, `purchase`, `buySlots`, `openInventory`,
`openOdds`, `close`, `stopMusic`, `onCardRevealed`, `onRevealVisibleChanged`, `getLockInfo`, `onLockedClicked`
(Welten-Sperre, 07.12.2026).

---

## 4. Portal-Fenster

- Kopf: Portal-Name, Zeitalter, Knopf **Chancen** (Roblox-Regel: Chancen immer mit einem Tipp erreichbar), X.
- Links **Dein Glück**: Gesamtglück gross, darunter jede Quelle einzeln: Basis, Siege ("+N / Deckel", Deckel =
  `earnedCap` der aktuellen Rebirth-Stufe, " – Maximum" bei `capReached`), Begleiter, **Rebirth-Faktor ×1,5**
  ("auf Siege und Begleiter", nur ab 1 Rebirth, `rebirths`/`rebirthText`), Zusammen, Serie (×), 2× Glück,
  Glückstrank (mit Restzeit, Server-Zeit), Event (nur wenn ≠ 1),
  "Noch N Siege in Folge bis ×M", Hinweis "Glück wirkt nur auf die Seltenheit".
- Rechts: Chancen pro Karte mit eigenem Glück (7 Zeilen, "1 zu N · %"), grosser **ZIEHEN**-Knopf
  (Karten pro Zug, gratis, Cooldown als Balken und Restzeit), drei Gamepass-Felder, Inventar-Zeile,
  "Letzte Züge" (8 Karten, Variante als Farbstreifen).
- Gamepass-Felder:
  - **Triple Open**: aktiv → "3 Karten pro Zug", sonst "Freischalten · 399 Robux".
  - **Fast Open**: aktiv → Cooldown und Schalter **Schnell-Show AN/AUS** (nur lokal, Standard AN), sonst Kaufen.
  - **Auto Open**: aktiv → Schalter AN/AUS (bei laufendem Auto Open in einem anderen Portal: "hierher wechseln"),
    sonst Kaufen. Während Auto Open läuft, ist der Ziehen-Knopf gesperrt ("AUTO OPEN LÄUFT").
- Inventar-Zeile: "Inventar: N frei von M"; fast voll / voll in Farbe, dann Knöpfe «Verkaufen»
  (MenuController-Inventar) und «Plätze kaufen» (Gamepass InventorySlots).
- Skaliert mit UIScale auf jede Bildschirmgrösse (0,5–1,3).
- Tastatur / Controller: Enter oder X = Ziehen, B oder Rücktaste = Schliessen (bzw. Chancen schliessen),
  Y = Chancen. Beim Öffnen mit Controller ist der Ziehen-Knopf ausgewählt.

### 4a. Gesperrte Welt (07.12.2026)

Quelle: Spieler-Attribute `WorldsUnlocked`/`WorldLuck` über `src/client/UI/WorldLock.luau` (Vertrag
`docs/systeme/Rebirth.md`, Werte `Config/Worlds.luau`). Der Server prüft selbst (Notice `portalLocked`).

- Das Fenster öffnet auch für gesperrte Portale (Glück und Chancen bleiben sichtbar, Sound `portalLocked`).
- Über dem ZIEHEN-Bereich liegt eine rote Tafel mit Schloss, "GESPERRT", `Worlds.texts.lockedLong` ("Gesperrt. Das
  Jura-Portal öffnet sich ab 150 Glück. Du hast 90.") und `Worlds.texts.luckHint`. Tippen darauf: Hinweis
  `Draw.messages.portalLocked` ({portal}, {luck}; Ersatz: `WorldLock.lockedNotice`) rot plus Sound.
- Ziehen-Knopf: "GESPERRT", Untertitel "Ab X Glück", gesperrt. Enter/Controller X und Auto Open senden nichts,
  sondern zeigen denselben Hinweis.
- Geht die Welt auf (Attribut ändert sich), verschwindet die Tafel sofort.

Klick-Schutz: Nach dem Senden bleibt der Knopf gesperrt, bis `Result` oder `Notice` kommt
(höchstens `pendingTimeoutSeconds`, der Server antwortet bei Spam gar nicht). Ein Klick in den letzten
`cooldownRetryMaxSeconds` des Cooldowns wird gemerkt und genau einmal gesendet; meldet der Server
`cooldown` mit so wenig Restzeit, wird der Klick nachgeholt (höchstens 2-mal in Folge).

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
- **Nach der Show**: «Weiter» oder «Nochmal ziehen» (mit Cooldown-Balken). Schnell-Modus bis Selten: geht nach
  1,2 s von selbst weiter. Ein neues Ergebnis ersetzt das alte nach 0,6 s.
- **Mehrere Karten** (Triple Open, Packs): Raster, von häufig nach selten; ab Selten kommt die Karte für ihre
  Show in die Mitte und danach zurück.
- **Auto Open**: Ergebnisse unter Episch nur in "Letzte Züge" und in der Auto-Anzeige unten links (mit «Stopp»,
  solange das Fenster zu ist); ab Episch die grosse Show (steht 4 s).
- **Kampf** (`InBattle`): Fenster schliesst, Show pausiert (wartende Ergebnisse kommen nach dem Kampf), Banner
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
| `feedSize` | 8 | "Letzte Züge" |
| `oddsRefreshSeconds` | 2 | Chancen frühestens so oft neu laden |
| `windowSize`, `minScale`, `maxScale` | 760×560, 0,5, 1,3 | Fenstergrösse |
| `portalColors`, `colors`, Schriften | | Aussehen; `useThemeColors = true` übernimmt die Farben aus `src/client/UI/Theme.luau` (Agent 28) |
| `displayOrder.*` | 20 / 22 / 24 / 26 / 28 (bis 07.12.2026: 20 / 40 / 50 / 60 / 65) | Ebenen |
| `lobbyControllerWaitSeconds` | 10 | Warten auf LobbyController beim Start |

Spielwerte (Cooldown 3 s / 1 s, Karten pro Zug, Chancen, Glück, Preise) kommen vom Server bzw. aus
`Shared/Config` und stehen hier nicht.

---

## 8. Studio-Test-Checkliste

| # | Schritt | Erwartet |
|---|---|---|
| 1 | Play, zum Trias-Portal, Prompt auslösen | Fenster "Trias-Portal" öffnet, Glück und Chancen erscheinen nach < 1 s |
| 2 | «Chancen» | Tabelle: Basis, mit Glück, pro Dino, Dino-Liste (+), feste Varianten, Packs |
| 3 | ZIEHEN | Show der gezogenen Seltenheit, Karte mit 3D-Dino und Werten; «Weiter» / «Nochmal ziehen» |
| 4 | ZIEHEN schnell 10× hintereinander klicken | genau ein Zug pro Cooldown, keine doppelten Shows, keine Fehler |
| 5 | Während der Show tippen | Show bricht ab, Karte offen, nichts hängt (Licht, Zeitlupe, Wackeln zurückgesetzt) |
| 6 | Studio-Test: Rarity über Server-Testfunktion erzwingen (Episch, Legendär, Mythisch, Secret) | jeweilige Show laut Tabelle; Secret: Musik stoppt, Strahl in der Welt, Banner bei allen Clients |
| 7 | Variante erzwingen (alle 6) | Effekt obendrauf; Rainbow: Modell wechselt Farbe |
| 8 | Studio-Test-Gamepässe TripleOpen/FastOpen | 3 Karten im Raster (selten zuletzt in der Mitte); Cooldown 1 s; Schnell-Show umschaltbar |
| 9 | AutoOpen an, Fenster schliessen | Auto-Anzeige unten links mit «Stopp»; kleine Züge nur in der Liste, ab Episch Show |
| 10 | Inventar füllen | Hinweis mit «Verkaufen» / «Plätze kaufen»; Auto Open stoppt mit Hinweis |
| 11 | 2 Clients, einer zieht Legendär | anderer sieht Banner sofort; Ziehender erst nach seiner Show |
| 12 | Kampf starten, während eine Show läuft | Fenster zu, Show pausiert, Banner klein links; nach dem Kampf geht es weiter |
| 13 | Handy-Emulator (kleiner Bildschirm), Controller | Fenster passt, Knöpfe ≥ 44 px; Controller: X ziehen, B schliessen, Y Chancen, A überspringen |
| 14 | Glückstrank kaufen (Studio-Test) | Chancen-Anzeige vor dem Kauf; danach Trank-Zeile mit Restzeit, Chancen aktualisiert |
| 15 | Neues Konto, Jura-Portal öffnen (gesperrt) | rote Tafel "GESPERRT" deckt den Ziehen-Bereich ab (Lage prüfen), Knopf "GESPERRT"; Enter/X und Auto Open senden nichts; Tippen: roter Hinweis |
| 16 | Nach 1 Rebirth | Glück-Liste: Zeile "Rebirth-Faktor ×1,5" mit Unterzeile; Liste passt noch ins Feld; Siege "– Maximum" am Deckel |

### `STUDIO-TEST`-Stellen im Code

- `Settings.viewport.distanceFactor` – Dino passt in jeder Drehung in den Rahmen?
- `RarityShow` Mythisch: lokaler `ColorCorrectionEffect` "DrawUIMythicSky" in `Lighting` – überschreibt ein anderes
  System Lighting?
- `RarityShow` Mythisch: 2D-Krater als Kind des ViewportFrames liegt über dem 3D-Bild (Dino steigt "heraus").
- `Banners` Secret-Strahl: Höhe/Breite und Sichtbarkeit aus der Ferne.
- `CardView` Rainbow: Kosten von `setHueShift` bei 20 Hz auf dem Handy.
- `init.luau` Controller A: Reihenfolge GuiService-Auswahl vs. ContextActionService (kein doppeltes Auslösen).
- `PortalWindow` Sperr-Tafel: Lage über dem Ziehen-Bereich (x 332, y 254, Höhe 152), deckt sie Knopf und Gamepass-Felder richtig ab?
- `PortalWindow` Glück-Liste: Höhe mit zusätzlicher Rebirth-Zeile (34 px).

---

## 9. Hinweise für andere Agenten

- **Agent 27 (Lobby)**: Lobby-Musik bitte mit Tag oder Attribut `Music` versehen (oder als Loop-Sound in
  `SoundService`), damit Secret sie anhalten kann. Zonen-Namen `Portal_<id>` werden genutzt.
- **Agent 28 (Menüs)**: «Verkaufen» ruft `MenuController.open("Inventory")` (Ersatz: `openWindow`,
  `openInventory`); vor dem Öffnen des Portal-Fensters `MenuController.closeAll()`. Farben kommen aus `UI/Theme`;
  `UI/Kit` wird nicht benutzt (eigene, kleine Hilfen in `Gui.luau`).
- **Agent 34 (Modelle)**: Legendär "Brüllen" ist ein Sound (`sounds.legendaryRoar`) plus Zoom; eine
  Kiefer-Animation am Modell wäre ein Plus (die Karte baut mit `animated = false`).
- **HUD**: `DrawUIController.LuckChanged` / `getLuck()` für eine Glücksanzeige ausserhalb des Fensters.
