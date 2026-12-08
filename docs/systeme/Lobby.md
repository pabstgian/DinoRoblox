# Lobby-Hub im Klotz-Stil (Agent 27, Welle 3)

Dateien:

| Datei | Inhalt |
|---|---|
| `src/shared/Config/Lobby.luau` | alle Werte (Grössen, Farben, Positionen, Texte). Nicht in `Config/init.luau` eingetragen: `require(ReplicatedStorage.Shared.Config.Lobby)` |
| `src/server/Services/LobbyService/init.luau` | Dienst: Bauablauf, Spawn, VIP-Zutritt, Wegweiser-Attribut, Remote `Lobby.Notice`, API |
| `.../LobbyService/Build.luau` | Bau-Helfer (Quader, Marker, Schilder, Prompt, Teilezähler) |
| `.../LobbyService/World.luau` | Boden, Platz mit Spawn, Wege, Vulkan, Felswand |
| `.../LobbyService/Zones.luau` | baut jede Zone als Model mit Attributen und `ProximityPrompt` |
| `.../LobbyService/PortalBuilder.luau` | die vier Zeitportale (Gestein, Farbe und Deko je Zeitalter) |
| `.../LobbyService/Stations.luau` | Kampf-Arena, DNA-Labor, Park-Tor, Handelsplatz, Shop, Lexikon-Ecke |
| `.../LobbyService/BoardHall.luau` | Halle mit drei Bestenlisten-Tafeln (nur Gerüst) |
| `.../LobbyService/VipBuilder.luau` | VIP-Lounge (Gold und Purpur), Gold-Rex-Statue |
| `.../LobbyService/Decor.luau` | Bäume, Felsen, Farne, Verteilung |
| `.../LobbyService/LightingSetup.luau` | Beleuchtung (Lighting, Atmosphere, Bloom, ColorCorrection) |
| `src/client/Controllers/LobbyController/init.luau` | `onZone`, Hervorhebung, Wegweiser, Hinweis-Toast, Portal-Animation |
| `src/client/Controllers/LobbyController/Boards.luau` | füllt die Bestenlisten-Tafeln aus den Daten des LeaderboardService |
| `src/client/Controllers/LobbyController/PortalLocks.luau` | gesperrte Portale sichtbar machen (Welten-System, 07.12.2026, Abschnitt 3a) |

Noch **nicht in Studio gelaufen** (kein Luau-Compiler verfügbar, nur `rojo build` und Durchlesen). Testliste: Abschnitt 9.

## 1. Lageplan

Mitte der Lobby = (0, 0, 0). Boden = Y 0. Der Spawn schaut nach Norden (-Z). Die zwölf Stationen stehen auf einem Ring
um den Platz, jede schaut zur Mitte. `angle` = Grad im Uhrzeigersinn von Norden, `radius` = Abstand von der Mitte.

```
                               Norden (-Z)

                         [ Vulkan (0, -175) ]
                         (Felsen, Lava, Rauch)

        Trias          Jura        Kreide          Eiszeit
     (-71,-71)      (-26,-97)    (26,-97)         (71,-71)
        \              |            |               /
  VIP-Lounge  \        |            |        /   Kampf-Arena
  (-104,-28)    \      |            |      /      (99,-26)
        ----------- +--------------------+ -----------
                    |   Platz  60 x 60   |
                    |   Spawn (0, 0)     |
        ----------- +--------------------+ -----------
  Lexikon     /        |            |        \   Bestenlisten
  (-97,26)  /          |            |          \  (104,28)
        /              |            |              \
      Shop          Handel        Park              Labor
    (-71,71)       (-26,97)      (26,97)           (71,71)

                               Süden (+Z)
```

Koordinaten sind (X, Z) in Studs. Von jedem Torbogen und jeder Station führt ein 8 Studs breiter Sandweg zum Platz.
Ein Felswand-Ring aus Blöcken (18 bis 40 Studs hoch) begrenzt die Bodenplatte (460 x 460 Studs). Deko steht ausserhalb
der Sperrzonen (Abstand zu Stationen 42, Wegen 7, Platz 42, Vulkan 66 Studs).

| Zone (`Zone`-Attribut) | Bauplan | Winkel | Radius | Inhalt |
|---|---|---|---|---|
| `Portal_Trias` | Portal | -45 | 100 | Orange-roter Sandstein, Kakteen und kahle Bäume, Fackeln |
| `Portal_Jura` | Portal | -15 | 100 | Moosgrüner Stein, Farne, Palmfarne |
| `Portal_Kreide` | Portal | 15 | 100 | Heller Kalkstein, blaues Portal |
| `Portal_Eiszeit` | Portal | 45 | 100 | Eisblau, Schnee, Kiefern |
| `Battle` | Kampf-Arena | 75 | 102 | Tor mit zwei Türmen, Banner, Sand-Ring mit Feuerschalen |
| `Leaderboards` | Bestenlisten | 105 | 108 | Halle mit drei Tafeln (Siege, Sammlung, Level) und Pokalen |
| `Lab` | DNA-Labor | 135 | 100 | Glaswand, DNA-Doppelhelix, Röhren, Tisch mit Kolben |
| `Park` | Dino-Park | 165 | 100 | Tor mit Zaun und Hecke (Weg in den eigenen Park) |
| `Trade` | Handelsplatz | 195 | 100 | Podest, Tisch mit zwei Hockern, blaue und orange Flagge, Pfeile |
| `Shop` | Shop | 225 | 100 | Marktstand mit Theke, Regalen, Packs, Münze |
| `Lexicon` | Lexikon-Ecke | 255 | 100 | Überdachte Ecke, Regale, Lesepult mit offenem Buch, Rippenbogen |
| `VipLounge` | VIP | 285 | 108 | Geschlossenes Gold-Purpur-Haus, Tor, Gold-Rex-Statue innen |

Mitte: Platz (Grundfläche 68, Innenfläche 60) mit vier farbigen Zeitalter-Feldern unter dem Spawn, vier Obelisken in den
Ecken und Bänken am Rand. Der Spawn (`LobbySpawn`, 14 x 0.3 x 14) liegt in der Mitte der Felder.

## 2. Zonen-Vertrag

Jede Station ist ein `Model` unter `Workspace.Lobby` mit:

| Attribut | Wert |
|---|---|
| `Zone` | Zonen-Name (Tabelle oben, Vertrag aus `docs/SCHNITTSTELLEN.md`) |
| `Kind` | Bauplan (`Portal`, `Battle`, `Lab`, `Park`, `Trade`, `Shop`, `Lexicon`, `Leaderboards`, `Vip`) |
| `DisplayName` | Anzeigename, Deutsch (bei Portalen aus `Config/Portals.luau`) |
| `ActionText` | Text am Prompt (zum Beispiel "Karten ziehen", "Kämpfen") |
| `AccentColor` | `Color3` (Farbe der Hervorhebung) |
| `PortalId` | nur Portale: `"Trias"`, `"Jura"`, `"Kreide"`, `"Eiszeit"` (gleiche Schlüssel wie `Config/Portals.luau`) |

Im Model liegen ein unsichtbares Teil `PromptAnchor` (= `PrimaryPart`) und daran die `ProximityPrompt` mit Namen
`ZonePrompt`. Das Model trägt den Tag `LobbyZone`. Über den Tag findet der Client Zonen auch bei Streaming.

Weitere Tags: `LobbySpawn` (Spawn-Teil, der ParkService findet ihn darüber), `LobbyBoard` (Tafel-Teil), `LobbySwirl`
(Portal-Kugel, Attribut `SwirlPhase`).

Prompt-Werte (Config `prompt`): Taste E, Gamepad X, Haltedauer 0, `MaxActivationDistance` 14, keine Sichtlinie nötig.

## 3. API für die UI-Controller (Client)

```lua
local LobbyController = require(script.Parent.LobbyController)

local disconnect = LobbyController.onZone("Lab", function(zoneName, zoneModel, info)
	LabUIController.open()
end)
```

| Funktion | Beschreibung |
|---|---|
| `LobbyController.onZone(zoneName, fn): () -> ()` | Meldet `fn(zoneName, zoneModel, info?)` für die Zone an. Rückgabe: Funktion zum Abmelden. Mehrere Handler pro Zone sind erlaubt. Fehler in einem Handler werden mit `warn` gemeldet und stören die anderen nicht. |
| `LobbyController.getNearZone(): string?` | Nächste Zone in Hinweis-Reichweite oder `nil` |
| `LobbyController.notify(text)` | Kurzer Hinweis oben am Bildschirm (Toast, 4.5 s) |
| `LobbyController.setGuide(zoneName?, label?)` | Wegweiser-Pfeil auf eine Zone setzen (Vorrang vor dem Attribut `LobbyGuide`); `nil` = zurück zum Attribut. Nutzt das Tutorial (Fehler-Runde B, `docs/systeme/Tutorial.md`). |

`onZone` wird aufgerufen, wenn der Spieler die `ZonePrompt` auslöst. Der Aufruf kommt nur für den eigenen Spieler.

**Ersatz-Aktionen** (wenn für eine Zone kein Handler angemeldet ist und der Controller im selben Ordner existiert):

| Zone | Ersatz |
|---|---|
| `Portal_*` | `DrawUIController.open(portalId)` |
| `Battle` | `BattleUIController.open()` |
| `Park` | `ParkController.visit(eigene UserId)` |
| alle anderen | Hinweis "Dieses Fenster ist noch nicht verfügbar." |

Empfohlene Zuordnung: `Lab` -> Labor-Fenster, `Trade` -> Handel, `Shop` -> Shop, `Lexicon` -> Lexikon, `Leaderboards` hat
keine eigene Oberfläche nötig (die Tafeln stehen in der Welt, ein Handler kann die Kamera oder einen Hinweis öffnen).

### VIP-Lounge: Sonderfall

Der Server entscheidet über den Zutritt (siehe Abschnitt 5). Das hat Folgen für `onZone("VipLounge", fn)`:

- Besitzer des Passes werden vom Server ins Haus versetzt. `fn` wird **nicht** aufgerufen.
- Wer den Pass **nicht** hat, bekommt vom Server einen Hinweis (Toast) und `fn` wird mit `info = { denied = true }`
  aufgerufen. Dort gehört das Pass-Angebot hin (Shop auf der Pass-Seite öffnen).
- Das Auslösen der Prompt allein ruft `fn` nie auf (sonst würde bei Besitzern gleichzeitig der Shop aufgehen).

### 3a. Gesperrte Portale (Welten-System, 07.12.2026)

Welten gehen mit dem Welten-Glück auf (Vertrag: `docs/systeme/Rebirth.md`, Werte: `Config/Worlds.luau`). Der Client zeigt
den Stand nur an, der Server sperrt das Ziehen (DrawService, Notice `portalLocked`). Quelle: Spieler-Attribute
`WorldsUnlocked` ("Trias,Jura") und `WorldLuck`, gelesen über `src/client/UI/WorldLock.luau`.

`LobbyController/PortalLocks.luau` (aufgerufen aus `registerZone`/`unregisterZone`, Start in `LobbyController.Start`):

- Für jedes gesperrte Portal liegt eine dunkle, lokale Scheibe vor der Portalfläche (Teil `Plane`), im Ordner
  `Workspace.LobbyPortalLocks` (nur auf dem Client, nicht kollidierbar). Licht der Portalfläche aus, Portal-Kugeln
  (`LobbySwirl`) unsichtbar.
- Darüber ein Schild (BillboardGui im `PlayerGui`, Adornee = Portalfläche): Schloss, "GESPERRT", "Ab 150 Glück"
  (`Worlds.lockedText`) und "Dein Welten-Glück: N".
- Ändert sich `WorldsUnlocked` (Server-Event `Rebirth.WorldUnlocked` setzt es), blendet der Schleier aus (1,2 s) und Licht
  und Kugeln kommen zurück. Alle 2 s prüft der Client nach, ob Teile nachgestreamt wurden.
- Fehlt das Attribut (alter Server, Laden), bleiben alle Portale offen dargestellt.
- Der Prompt am Portal bleibt aktiv: er öffnet die Zieh-UI, die dort die Sperre erklärt (`docs/systeme/DrawUI.md`).

Werte: `SETTINGS` oben in `PortalLocks.luau` (Schleier-Farbe/Durchsicht/Abstand, Schildgrösse 13 x 8, Sichtweite 240 Studs).

## 4. Remotes (System `Lobby`)

Über `Net.event("Lobby", Name)`. Es gibt nur einen.

| Name | Typ | Richtung | Daten |
|---|---|---|---|
| `Notice` | RemoteEvent | Server -> Client | `{ message: string, zone: string?, denied: boolean? }` |

`message` zeigt der Client als Toast. Ist `denied == true` und `zone` gesetzt, ruft er zusätzlich die `onZone`-Handler
der Zone mit `info = { denied = true }` auf. Es gibt keinen Remote vom Client zum Server: Das Auslösen der VIP-Prompt
läuft über `ProximityPromptService.PromptTriggered` auf dem Server.

Spieler-Attribut (Server -> Client, repliziert): `LobbyGuide` = `"Portal_Trias"` solange der Spieler keinen Dino besitzt,
sonst `nil`. Der Client zeigt dann Pfeil und Text zum Portal (Abstand 16 bis 600 Studs).

## 5. VIP-Lounge

- Gamepass-Schlüssel `"VipLounge"` (`Config/Lobby.luau`, `vip.passKey`; Definition in `Config/Monetization.luau`).
- Der Eingang ist ein festes goldenes Tor. Der Zutritt ist der Teleport: Der Server hört auf
  `ProximityPromptService.PromptTriggered` und prüft nur Prompts mit dem Attribut `LobbyAction`
  (`VipEnter`, `VipExit`) unterhalb von `Workspace.Lobby`.
- Ablauf bei `VipEnter`:
  1. Abstand Spieler zum Anker höchstens `MaxActivationDistance + serverDistanceSlack` (14 + 12 Studs), sonst ignoriert.
  2. Ratenbegrenzung `Net.rateLimit(player, "Lobby.Vip", 1)`.
  3. Im Kampf (`InBattle`) oder im Handel (`TradeService.isTrading`): Hinweis, kein Teleport.
  4. `MonetizationService.ownsPass(player, "VipLounge")` wahr: `PivotTo` zum Marker `VipInside`, Hinweis "Willkommen".
  5. Pässe noch nicht geladen (`isOwnershipLoaded` falsch) und weniger als 30 s seit Beitritt: Hinweis "Pässe werden geprüft".
  6. Sonst: Hinweis mit Pass-Angebot und `Notice.denied = true`.
- Drinnen gibt es einen zweiten Prompt (`VipExitPrompt`, Attribut `LobbyAction = "VipExit"`). Er versetzt zum Marker
  `VipOutside` vor dem Tor.
- Marker im Zonen-Model: `VipInside`, `VipOutside`, `VipExitAnchor` (unsichtbar, ohne Kollision).
- Innen: Gold-Rex-Statue auf Sockel (`DinoBuilder`, Variante `Gold`). Fehlt das Rex-Modell, bleibt die Lounge ohne Statue
  (pcall, kein Abbruch). Abschalten: `vip.statue.enabled = false`.
- Solange die Gamepass-ID in `Config/Monetization.luau` `0` ist, gilt der Pass nie als besessen. Zum Testen in Studio:
  `Monetization.studioTest.ownedPasses = { VipLounge = true }`.

## 6. Bestenlisten-Tafeln (Weg A)

Der Server baut nur das Gerüst, die Zahlen setzt jeder Client selbst. So braucht die Lobby keinen Server-Code, der Texte
pflegt, und kein Client löst einen DataStore-Zugriff aus (siehe `docs/systeme/Leaderboards.md`, Weg A).

- Drei Tafeln (Teil mit Tag `LobbyBoard`, Attribut `BoardId` = `"Wins"`, `"Collection"`, `"Level"`), 13 x 17 Studs, je
  eine `SurfaceGui` (`BoardGui`) mit 40 Pixeln pro Stud.
- Aufbau: `BoardGui > Root > Title, Header, Row1..Row10 (je Rank, Name, Value), Footer, Status`.
- Client (`Boards.luau`): `Net.func("Leaderboard", "GetBoards")` einmal beim Start (bis zu 8 Versuche, 3 s Wartezeit,
  wächst je Versuch, bis `ready` wahr ist). Danach nur noch `Net.event("Leaderboard", "Updated")` (ca. alle 5 Minuten).
- Anzeige: Rang `#1`.. (Gold, Silber, Bronze für die ersten drei), Name, Wert mit Hochkomma-Trennung (`12'345`).
  Eigener Eintrag grün. Fusszeile "Du: Platz 12 · 3'456" (oder "Du: 3'456", oder Hinweis zur Aktualisierung).
  `Status` zeigt "Lade Bestenliste ...", "Bestenlisten sind gerade nicht verfügbar." (Studio ohne API-Zugriff) oder
  "Noch keine Einträge.".

## 7. Server: Bauablauf und Leistung

`LobbyService:Init` baut die Lobby einmal (Schritte einzeln in `pcall`, ein Fehler stoppt nicht den Rest):
Beleuchtung, Boden, Platz und Spawn, Wege, Vulkan, Felswand, zwölf Zonen, Deko. Danach `Workspace.Lobby` (Ordner), Attribut
`PartCount`. Vorlage-Teile `Baseplate` und `SpawnLocation` werden vorher entfernt.

Leistung:

- Alles `Anchored`. `CanCollide` nur bei Flächen, auf denen man steht, und bei Wänden. Kleine Details und Deko ohne
  Kollision und ohne Schatten.
- Grosse Flächen sind einzelne Quader (Boden, Platz, Wege, Wände). Bäume, Felsen und Farne sind kleine Models aus 2 bis 5
  Quadern.
- Etwa 900 Teile insgesamt (das Log beim Start nennt die genaue Zahl: `[Lobby] gebaut: N Teile, 12 Zonen, M Deko-Stücke, X ms`).
- Zufallsverteilung deterministisch (`world.seed`): bei jedem Start dieselbe Lobby.
- Zonen sind Models, damit Streaming sie als Einheit behandeln kann.

Spieler: `Player.RespawnLocation = LobbySpawn`. Bereits anwesende Spieler werden beim Bau zum Spawn versetzt. Der
ParkService braucht keine Änderung: `Teleport.getLobbyCFrame` findet das Teil über den Tag `LobbySpawn`.

Öffentliche Funktionen (Server): `LobbyService.isBuilt()`, `.getLobby()`, `.getSpawn()`, `.getZone(zoneName)`.

## 8. Offene Werte (alle in `src/shared/Config/Lobby.luau`, Ausnahme siehe Tabelle)

| Wert | Standard | Bedeutung |
|---|---|---|
| `vip.statue.scale` | 0.9 | Grösse der Gold-Rex-Statue (Studio prüfen, Ziel ca. 12 Studs Länge) |
| `vip.statue.enabled`, `dinoId`, `variant`, `detail` | true, TyrannosaurusRex, Gold, low | Statue ein/aus und Modell |
| `prompt.maxActivationDistance` | 14 | Reichweite der Prompts (Studs) |
| `prompt.serverDistanceSlack` | 12 | Toleranz der Server-Abstandsprüfung für VIP |
| `client.hintDistance` | 26 | Ab hier leuchtet die Station auf |
| `client.highlight`, `client.toast`, `client.swirl` | siehe Datei | Hervorhebung, Hinweis-Dauer, Portal-Kugeln |
| `client.boardsRetries`, `boardsRetryDelay` | 8, 3 | Tafel-Anfrage beim Start |
| `OWNERSHIP_WAIT_SECONDS` | 30 | in `LobbyService/init.luau`: so lange gilt "Pässe werden geprüft" nach dem Beitritt |
| `decor.trees`, `rocks`, `ferns`, `grassPatches` | 56, 30, 40, 22 | Menge der Deko |
| `decor.*KeepOut` | 42 / 7 / 42 / 66 | Mindestabstand der Deko |
| `boards.rows` | 10 | Zeilen je Tafel (der Payload enthält bis zu `Leaderboards.topCount` = 100 Einträge, die Tafel zeigt die ersten 10) |
| `boards.pixelsPerStud`, `size`, `spacing` | 40, 13 x 17, 14 | Tafelgrösse und Textschärfe |
| `lighting.*` | `clockTime` 14.5, `brightness` 3, Atmosphere, Bloom, ColorCorrection | Tageslicht und Nachbearbeitung |
| `guide.zone`, `guide.hideDistance`, `guide.maxDistance` | `Portal_Trias`, 16, 600 | Wegweiser für neue Spieler |
| `zones[*]` (`angle`, `radius`, `front`, `labelHeight`, `color`) | siehe Datei | Lage jeder Station |
| `portalLook.*` | siehe Datei | Farben und Untertitel der vier Zeitalter |
| `volcano`, `rim`, `plaza`, `paths`, `world` | siehe Datei | Grössen von Vulkan, Felswand, Platz, Wegen, Boden |
| Pass-ID `VipLounge` | `0` (in `Config/Monetization.luau`, nicht von diesem Agent) | Echte ID eintragen, sonst ist die Lounge nie offen |

Nicht per Skript einstellbar: `Lighting.Technology`. Empfehlung: `ShadowMap` oder `Future` im Studio-Fenster setzen.

## 9. Studio-Testliste

Alle Punkte sind **ungeprüft**. Im Code sind unsichere Stellen mit `-- STUDIO-TEST:` markiert.

1. Rojo-Sync, Play. Ausgabe enthält `[Lobby] gebaut: ... Teile, 12 Zonen ...` und keine `Bauschritt ... fehlgeschlagen`.
2. Spawn: Spieler erscheint auf dem Platz, Blick nach Norden. Nach dem Tod erscheint er wieder dort
   (`RespawnLocation`). Die Vorlage-Teile `Baseplate` und `SpawnLocation` sind weg.
3. Rundgang: alle zwölf Stationen vorhanden, Namensschilder lesbar, nichts überlappt, Wege führen zu jeder Station,
   keine Deko mitten im Weg. Portale: je eigene Farbe und Zeitalter-Schild (Name, Zeitspanne aus `Config/Portals.luau`).
4. Beleuchtung: Himmel, Dunst und Farben passen, Vulkan im Norden sichtbar, Lava leuchtet, Rauch steigt auf.
5. Prompts: bei jeder Zone erscheint "E" mit dem Text aus `ActionText`. Die Hervorhebung (Highlight) setzt vor der
   Prompt ein, pulsiert und verschwindet beim Entfernen.
6. `onZone`: Handler anmelden (zum Beispiel mit einem Test-Skript) und jede Zone auslösen. Ohne Handler: Portal öffnet
   die Ziehung, Kampf-Arena den Kampf, Park den eigenen Park, Rest zeigt "noch nicht verfügbar".
7. Wegweiser: neues Konto (keine Dinos): `LobbyGuide`-Attribut gesetzt, Pfeil und Text führen zum Trias-Portal, Hinweis
   erscheint einmal. Nach der ersten Karte verschwindet der Pfeil.
8. Portal-Kugeln drehen sich (nur im Umkreis 220 Studs der Kamera).
9. Bestenlisten: Tafeln lesbar (Schriftgrösse, Zeilen), Status "Lade ..." wechselt zu Daten oder "nicht verfügbar"
   (Studio ohne API-Zugriff ist erwartet). Eigener Wert in der Fusszeile.
10. VIP ohne Pass: Prompt am Tor zeigt Hinweis, Shop-Angebot (falls `onZone("VipLounge")` angemeldet). Kein Teleport.
11. VIP mit Pass (`Monetization.studioTest.ownedPasses = { VipLounge = true }`): Teleport ins Haus, Gold-Rex-Statue
    sichtbar und nicht grösser als ca. 12 Studs, Ausgang-Prompt führt zurück vor das Tor. Direkt nach dem Beitritt
    (Pässe noch nicht geladen): Hinweis "Pässe werden geprüft".
12. VIP-Prompt im Kampf oder Handel: Hinweis "Im Kampf oder Handel geht das nicht."
13. Streaming (`Workspace.StreamingEnabled = true`): Zonen und Tafeln erscheinen beim Nähern (Tag-Signale), der VIP-
    Teleport lädt das Ziel zuerst (`RequestStreamAroundAsync`).
14. Handy (kleiner Bildschirm, wenig Leistung): Bildrate auf dem Platz, Textgrösse der Toasts und Schilder,
    Prompt per Tippen.
15. Zwei Spieler: gleiche Lobby, Hervorhebung und Wegweiser nur lokal, `Notice` nur an den Auslöser.
16. Welten (07.12.2026): neues Konto, nur Trias offen. Jura, Kreide und Eiszeit dunkel, Kugeln aus, Schild "Ab X Glück"
    vom Platz aus lesbar. Schleier deckt Fläche und Rückseite (`PlaneBack`) ab. Welt aufschalten (Glück erhöhen):
    Schleier blendet aus, Licht und Kugeln kommen zurück, ohne neu zu joinen. Zweiter Spieler sieht seinen eigenen Stand.

## 10. Bekannte Grenzen

- Bestenlisten zeigen in Studio ohne API-Zugriff nur "nicht verfügbar" (Verhalten des LeaderboardService).
- Ohne angemeldete `onZone`-Handler gibt es Ersatz-Aktionen nur für Portale, Kampf-Arena und Park.
- Die Lobby ist ein Ort für alle Spieler eines Servers. Es gibt keine Instanzen oder Räume pro Spieler.
- Der Client baut nur Hinweise (Highlight, Pfeil, Tafeltexte, Toast). Alles mit Wert (VIP-Zutritt, Pass-Prüfung) liegt
  auf dem Server.
