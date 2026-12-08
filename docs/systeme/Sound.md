# Sound (SoundController, Config/Sounds)

Grundgerüst für Musik und Effekt-Sounds auf dem Client. Stand 07.12.2026: **alle Plätze sind leer**, das Spiel
ist also noch stumm, aber jeder Platz ist verdrahtet. Sobald eine ID eingetragen ist, klingt es an der richtigen
Stelle. Es gibt keinen Server-Teil (Sound ist reine Anzeige).

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Sounds.luau` | alle Sound-Plätze (IDs, Lautstärken, Musik-Werte). Nicht in `Config/init.luau`. |
| `src/client/Controllers/SoundController/init.luau` | spielt Effekte und Musik, Lobby/Kampf-Wechsel, Lautstärke |
| `src/client/Controllers/DrawUIController/Settings.luau` | liest die Zieh-Sounds aus `Config/Sounds` (keine eigenen IDs mehr) |

---

## 1. Wo der Designer die IDs einträgt

Nur in **`src/shared/Config/Sounds.luau`**, Tabelle `Sounds.list`. Jeder Platz hat ein Feld `id`:

```lua
lobbyMusic = { id = "rbxassetid://123456789", group = "music", volume = 0.5, looped = true },
click = { id = "rbxassetid://987654321", volume = 0.4, cooldown = 0.05 },
```

- Format: `"rbxassetid://123456789"` (Text). Eine reine Zahl (`123456789`) geht auch.
- Leer (`""`, `0` oder kein `id`) = stumm. Kein Fehler, keine Warnung.
- Nur Audio benutzen, das das Spiel abspielen darf (eigener Upload des Spiel-Besitzers bzw. der Gruppe oder
  freigegeben im Creator Store). Fremde private Audio-Assets spielt Roblox nicht ab.
- `volume` ist die Grundlautstärke des Platzes. Sie wird mit der Gruppe (Musik / Effekte) und der
  Spieler-Einstellung multipliziert.
- `cooldown` (Sekunden): derselbe Effekt spielt frühestens nach dieser Zeit wieder (z. B. Treffer im 2v2).
- `pitchVariation`: zufällige Tonhöhe ± Anteil, damit Wiederholungen nicht gleich klingen.
- Zieh-UI-Plätze: Lautstärke = Faktor im Zieh-Code × `Sounds.drawUIVolume` (0,6). `volume` gilt dort nicht.

Keine IDs erfinden: Platzhalter bleiben leer, bis echte, geprüfte Assets da sind.

---

## 2. Plätze

| Schlüssel | Gruppe | Wo er klingt (Datei) |
|---|---|---|
| `lobbyMusic` | Musik | ausserhalb des Kampfes (SoundController, Attribut `InBattle` false) |
| `battleMusic` | Musik | solange `InBattle` true ist (SoundController) |
| `click` | Effekt | jeder Knopf aus `UI/Kit` mit onClick (`Kit.button`, `Kit.new(..., { onClick })`) und seit Fehler-Runde C jeder andere `GuiButton` unter `PlayerGui` (zentraler Haken, siehe Abschnitt 3 "Klick automatisch") |
| `purchase` | Effekt | Kauf erfolgreich (`Monetization.PurchaseResult`, MenuController/init.luau) |
| `error` | Effekt | Kauf fehlgeschlagen, Inventar-Hinweis, Kauf-Anfrage abgelehnt (MenuController/init.luau, Purchase.luau) |
| `levelUp` | Effekt | Level-Aufstieg (`Leveling.LevelUp`), nur wenn Meldungen an sind (MenuController/init.luau) |
| `fossilize` | Effekt | Dino fossilisiert (MenuController/Actions.luau) |
| `sell` | Effekt | Dino verkauft (`Inventory.Notice` "sold"/"soldFree", MenuController/init.luau) |
| `rebirthOpen` | Effekt | Rebirth-Fenster öffnet (MenuController/Windows/Rebirth.luau), 07.12.2026 |
| `rebirthCharge` | Effekt | Halten in der Rebirth-Bestätigung beginnt, stoppt beim Loslassen (Windows/Rebirth.luau) |
| `rebirthDone` | Effekt | Rebirth-Effekt nach `Rebirth.Done` (MenuController/RebirthFx.luau) |
| `worldUnlock` | Effekt | Banner "Neue Welt offen!" nach `Rebirth.WorldUnlocked` (RebirthFx.luau) |
| `portalLocked` | Effekt | gesperrtes Portal: Zieh-UI öffnet, Tippen auf die Sperr-Tafel, Notice `portalLocked` (DrawUIController/init.luau) |
| `hit` | Effekt | normaler Treffer (BattleUIController/init.luau, Ereignis Hit) |
| `hitSpecial` | Effekt | Spezial-/Super-Einschlag (init.luau, Ereignis Hit) |
| `ko` | Effekt | Dino K.O. (init.luau) |
| `block` | Effekt | Block gelungen (Hud.luau `blockResult`) |
| `blockFail` | Effekt | Block zu früh / zu spät (Hud.luau) |
| `blockWarning` | Effekt | Vorwarnung "Blocken!" (Hud.luau `setBlockWarning`) |
| `comboPerfect`, `comboGood`, `comboMiss` | Effekt | Bewertung eines Kombo-Kreises (ComboView.luau `rating`) |
| `superReady` | Effekt | eigene Super-Leiste voll (init.luau, Ereignis Super) |
| `super` | Effekt | Super wird ausgelöst (init.luau, Ereignis ComboStart mit Super) |
| `victory`, `defeat` | Effekt | Kampfende, mit dem Banner (init.luau `onEnded`) |
| `reward` | Effekt | Ergebnisbildschirm mit Belohnung (Results.luau) |
| `flip`, `uncommon`, `rareBeam`, `epicThunder`, `legendaryRoar`, `legendaryChoir`, `mythicRumble`, `mythicImpact`, `secretRise`, `variant`, `variantRare`, `announce`, `announceSecret` | Effekt | Zieh-UI (`Gui.playSound(key)`, siehe docs/systeme/DrawUI.md) |

Neuer Platz: Zeile in `Sounds.list` ergänzen und im Code `SoundController.play("<schlüssel>")` aufrufen.
Ein Schlüssel, der in `Sounds.list` fehlt, warnt einmal (Tippfehler), danach bleibt er still.

---

## 3. SoundController (Client)

```lua
local SoundController = require(Controllers.SoundController)   -- andere Controller: verzögert und mit pcall
SoundController.play(key, opts?)        -- opts = { volume = Faktor, pitch = Faktor, parent = Teil für 3D-Klang }
SoundController.click()
SoundController.playMusic(key, opts?)   -- opts = { fade = Ausblenden alt, fadeIn = Einblenden neu } (Sekunden)
SoundController.stopMusic(opts?)
SoundController.setVolume(kind, v)      -- kind = "master" | "music" | "sfx", v = 0..1
SoundController.getVolume(kind)
SoundController.hasSound(key)
SoundController.getMusic()              -- Schlüssel der laufenden Musik oder nil
```

- **Musik automatisch:** Start in der Lobby: `lobbyMusic`. `InBattle` = true: `battleMusic`. Kampfende: die
  Kampf-Musik blendet beim Ergebnis aus (`endOfBattleFadeSeconds`), nach `afterBattleDelaySeconds` (3,5 s)
  setzt die Lobby-Musik wieder ein (Sieg/Niederlage bleibt hörbar). Überblenden mit `fadeIn/fadeOutSeconds`.
- **Secret-Ansage:** Musik-Sounds tragen den CollectionService-Tag und das Attribut `Music`. Die Zieh-UI
  (`DrawUIController/Banners.luau`) hält damit beim Secret die Musik `secret.musicPauseSeconds` lang an.
  Während der Stille (SoundService-Attribut `DrawSecretSilence`) startet keine neue Lobby-Musik; sie setzt danach ein.
  Im Kampf hält die Zieh-UI die Musik nicht an (`secret.stopMusicInBattle = false`).
- **Lautstärke:** zwei SoundGroups in SoundService (`GameMusicGroup`, `GameSfxGroup`), Volume = master × Gruppe.
  Werte aus `MenuController/State` → `State.get("settings")`: `masterVolume`, `musicVolume`, `sfxVolume` (0..1).
  Fehlt ein Schlüssel: `Sounds.defaultVolume` (Master 1, Musik 0,5, Effekte 0,9). Änderungen über
  `State.setSetting(...)` wirken sofort (`State.on("settings")`). `setVolume` schreibt ebenfalls dorthin.
  Die Zieh-UI-Sounds (Ordner `SoundService.DrawUISounds`) werden an die Effekt-Gruppe gehängt.
- **Effekte:** je Aufruf ein neuer Sound in `SoundService.GameSounds.Sfx`, nach `Ended` gelöscht (spätestens nach
  `sfx.cleanupSeconds`). Höchstens `sfx.maxActive` gleichzeitig. Beim Start werden alle Plätze mit ID vorgeladen.
- **Regler (Fehler-Runde C):** Das Einstellungsfenster (`MenuController/Windows/Settings.luau`, Abschnitt "Ton") hat
  drei `Kit.slider` 0..1: "Gesamt" (`masterVolume`), "Musik" (`musicVolume`), "Effekte" (`sfxVolume`). Schlüssel und
  Standardwerte kommen aus `Sounds.settingsKeys` / `Sounds.defaultVolume`. Jede Änderung geht über
  `State.setSetting(key, v)` und wirkt damit sofort (siehe "Lautstärke"). Beim Öffnen ziehen die Regler den
  aktuellen Wert nach.
- **Klick automatisch (Fehler-Runde C):** `Sounds.autoClick = { enabled = true, attribute = "AutoClickSound" }`.
  Der SoundController hängt sich an `PlayerGui.DescendantAdded` und an alle schon vorhandenen Knöpfe und spielt bei
  `GuiButton.Activated` den Platz `click`. Ausgenommen sind Knöpfe mit Attribut `AutoClickSound = false` oder
  `Disabled = true`. `UI/Kit` setzt `AutoClickSound = false` selbst, wo es den Klick schon spielt (`Kit.button`,
  `Kit.new` mit onClick). Ebenfalls ausgenommen (Spielknöpfe und Vollbild-Fänger mit eigenem Sound oder ohne
  Klick-Gefühl): Kombo-Kreis (`ComboView.luau`), Block, Super, Overlay ForfeitConfirm (`Hud.luau`), Overlay
  BattleLobby (`Lobby.luau`), Overlay Results (`Results.luau`), Hintergrund der Odds-Tafel (`OddsPanel.luau`),
  TapCatcher (`Reveal.luau`). Neuer Knopf ohne Klick: `button:SetAttribute("AutoClickSound", false)`.
- Einstellungen sind wie alle Menü-Einstellungen nur für die Sitzung (kein Server-Speicher, kein Settings-Remote;
  `ProfileOps.setSetting` prüft nur Format und Typ, eine Schlüssel-Whitelist gibt es nicht).

---

## 4. Offen

| Punkt | Wer |
|---|---|
| Asset-IDs für alle 42 Plätze (2 Musik, 8 Menü, 5 Rebirth/Welten, 14 Kampf, 13 Zieh-UI) | Designer (`Config/Sounds.luau`) |
| ~~Regler "Musik" und "Effekte"~~ erledigt (Fehler-Runde C, mit "Gesamt") | – |
| ~~Klick-Sound ausserhalb von `UI/Kit`~~ erledigt (Fehler-Runde C, `Sounds.autoClick`) | – |
| Lautstärke dauerhaft speichern (heute nur Sitzung) | später, braucht ein Settings-Remote |
| eigene Musik für Boss-Raid oder VIP-Lounge | bei Bedarf neuer Platz + `SoundController.playMusic(key)` |

### STUDIO-TEST

- Zieh-Sounds an der Effekt-Gruppe: Gruppe wird erst im `ChildAdded` gesetzt; bei Effekt-Lautstärke 0 prüfen, dass
  nichts kurz anklingt (`SoundController/init.luau`, `adoptDrawFolder`).
- Attribut `InBattle` beim Beitritt (nil oder false = Lobby-Musik).
- Secret-Ansage mit laufender Lobby-Musik: Musik stoppt, setzt nach 12 s wieder ein; Kampf in der Stille startet die
  Kampf-Musik sofort.
- Lautstärken in Studio abhören (Standardwerte sind geschätzt).
- Rebirth (07.12.2026): `rebirthCharge` sollte etwa `Rebirth.confirm.holdSeconds` (2 s) lang sein; er wird beim
  Loslassen gestoppt.
- Fehler-Runde C: Regler im Fenster Einstellungen ziehen, Musik/Effekte ändern sich sofort; auf dem Handy bedienbar.
- Fehler-Runde C, Klick automatisch: Kampf-UI und Zieh-UI geben einen Klick, Kit-Knöpfe nicht doppelt, Block/Super/
  Kombo-Kreis und Vollbild-Fänger bleiben ohne Klick. Knöpfe, die per `Activated` nichts tun (nur `MouseButton1Click`),
  klicken trotzdem.
