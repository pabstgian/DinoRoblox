# Neubau: Bestandsliste (Phase 0, 08.12.2026)

Quelle: Lese-Agent, geprüft von der Hauptsitzung. Gilt zusammen mit `docs/NEUBAU_ENTSCHEIDE.md` und
`docs/SCHNITTSTELLEN.md`.

## Gesamtbild
- Die Map entsteht ganz aus Code: `LobbyService:Init()` baut sie beim Serverstart. Es gibt keine
  .rbxm/.rbxl-Datei.
- `LobbyService` zerstört dabei `Workspace.Lobby`, die Baseplate und die SpawnLocation und überschreibt
  `Lighting`. Eine in Studio gebaute Map mit gleichem Namen geht deshalb verloren.
- Das UI ist reiner Code. `src/client/Main.client.luau` lädt **jedes** ModuleScript unter `Controllers/`
  (alphabetisch) und ruft dann `Init` und `Start` auf.
  - Folge: Ein Ordner "Alt" innerhalb von `src/client` würde doppelt laden. "Alt" gehört deshalb ausserhalb von
    Rojo.

## Verträge, die bleiben müssen
Controller-Namen werden per `FindFirstChild("XController")` verzögert geladen:

| Controller | lädt |
|---|---|
| LobbyController | Draw, Battle, Park |
| MenuController | Draw, Battle, Lobby, Park, Sound |
| TutorialController | Draw, Battle, Lobby, Menu |
| SoundController | `MenuController.State` |
| Kit | Sound |

APIs, die bleiben müssen:
- MenuController: `open`, `close`, `isOpen`, `closeAll`, `setBadge`
- LobbyController: `onZone`, `setGuide`, `notify`, `getNearZone`
- DrawUI: `open(portalId)`

Map-Verträge:
- **Spawn:** Teil `LobbySpawn` (Name und Tag). Ihn nutzen der Park-Rückweg, der Meteor (`MonetizationService/Boosts.luau`)
  und ShopFx.
- **Zonen:** Model mit den Attributen `Zone`, `DisplayName`, `ActionText`, `AccentColor`, `Kind`, `PortalId`.
  Dazu Tag `LobbyZone`, `PromptAnchor` und ProximityPrompt `ZonePrompt`.
  - Zonennamen: `Portal_<Id>`, `Battle`, `Lab`, `Park`, `Trade`, `Shop`, `Leaderboards`, `Lexicon`, `VipLounge`.
  - Tutorial und Menu nutzen diese Namen.
- **VIP:** Marker `VipInside`, `VipOutside`, `VipExitAnchor` und das Prompt-Attribut `LobbyAction` (VipEnter/VipExit).
- **Tafeln:** Tag `LobbyBoard`, Attribut `BoardId` und `BoardGui > Root > Title/Header/Row1..N(Rank,Name,Value)/Footer/Status`.
- **Portale:** Teil `Plane`, Tag `LobbySwirl`, Attribut `PortalId`. Die Etappen-Leiste kommt aus PortalLocks.
- **Freie Orte:**
  - Park bei (6000,0,0): 5 × 8 Parzellen, Abstand 250 × 200.
  - Kampf-Arena bei (0,900,9000).
  - Die lange Map darf nicht in diese Bereiche ragen.

Spieler-Attribute (der Server setzt sie, der Client liest sie):
- `InBattle`
- `Companions`
- `PetCoinsPerSecond`
- `Rebirths`
- `RebirthFactor`
- `RebirthReady`
- `WorldsUnlocked`
- `WorldLuck`
- `LobbyGuide`

Netz und Bildebenen:
- **Netz:** Remotes laufen über `shared/Net.luau` und liegen in `ReplicatedStorage.Remotes.<System>.<Name>`.
  - Der Client wartet bis zu 30 s auf ein Remote, dann bricht er mit `assert` ab.
  - Neues UI geht deshalb über `MenuController/Remotes` (pcall), nie blockierend im Aufbau.
- **DisplayOrder-Bänder:**

| Band | DisplayOrder |
|---|---|
| Menüs | 10–19 |
| Ziehen | 20–29 |
| Kampf | 30–39 |
| Ansagen | 40–49 |
| Toasts | 100 |

  Das Attribut `AutoClickSound=false` verhindert doppelte Klick-Sounds.

## Client-State
`MenuController/State.luau`:
- **Schlüssel:** `inventory`, `coins`, `coinsDelta`, `team`, `teamStatus`, `companions`, `luck` (mit
  `activeBoosts`), `monetization`, `season`, `rebirth`, `boosts`, `settings`.
- **API:** `State.on(key, fn)`, `get`, `set`, `getDino`, `getDinos`, `getCurrency`, `getCoins`, `refresh*`, `apply*`.

Die Remotes pro System stehen in `docs/SCHNITTSTELLEN.md`.

## Einordnung

| Bereich | Einordnung |
|---|---|
| `Main.client.luau`, `UI/TeamSuggest`, `UI/WorldLock` | bleibt |
| `MenuController/State`, `Remotes`, `Util`, `DinoInfo`, `BoostInfo` | bleibt (Datenschicht) |
| `UI/Theme.luau`, `UI/Kit.luau` (3217 Zeilen) | ersetzen durch neues Stil-System und neuen Baukasten |
| `MenuController/init.luau` | anpassen: Registry, Zonen und Badges bleiben; neue Fenster-IDs |
| `MenuController/Hud`, `BoostHud`, `CardGrid`, `DinoPanel`, `RebirthFx` | ersetzen; die Kartenwiederverwendung von CardGrid als Muster behalten |
| `MenuController/Actions`, `Purchase` | anpassen: Logik bleibt (Chancen-Pflicht vor dem Kauf), Dialoge neu |
| `MenuController/TraitPick` (Welle D) | anpassen: Optik nach Referenz 01, Reroll fehlt |
| `Windows/*` (11 Fenster) | ersetzen; Remote-Aufrufe 1:1 übernehmen. Bei Trade die revision-/Lock-Logik vorsichtig portieren |
| `DrawUIController/*` | anpassen: Logik in `init` und `Reveal` bleibt, die Optik wird neu |
| `BattleUIController/init`, `ComboView`, `Anim` | bleiben, nur die Optik angleichen (Tap-Timing ist heikel) |
| `BattleUIController/Lobby`, `Results`, `Hud`, `Arena` | ersetzen (Team-Auswahl, Suche, VS, Ergebnis, 6 Arenen, schräge Kamera, Avatare) |
| `LobbyController/init`, `Boards`, `PortalLocks` | anpassen: Verträge bleiben, Map-Bezug neu, Anzeige der Glückswand neu |
| `PlaytimeController` | UI ersetzen (Referenz 02) |
| `TutorialController` | anpassen (Zonennamen, `setGuide`) |
| `ShopFx`, `Growth`, `Companion`, `Park`, `Sound` Controller | bleiben, nur Farben und Fonts angleichen |
| `server/Services/LobbyService/*`, `Config/Lobby.luau` | ersetzen (Schlucht, Gang, 4 Ebenen × 3 Zonen, Glückswände); Verträge und die Logik für VIP, Spawn und Guide übernehmen |
| `Config/Worlds`, `Portals`, `ParkService`, `Config/Park` | bleibt |
| `BattleService/*`, `MatchmakingService/*`, `shared/Battle/*` | bleibt; neu sind Bot-Outfits und die Zuordnung der 6 Arenen zu Land/Wasser/Luft |
| `PlaytimeService`, `Config/PlaytimeRewards` | anpassen (Spielzeit pro Server, neue Tabelle) |
| `RebirthService` | anpassen (neue Reset-Regeln) |
| `Config/Rarities.luau` | anpassen: neue Seltenheitsfarben. Der Server-Announcer nutzt sie mit |

## Kampf heute
- **Spezial und Kreise:** Die Spezial-Ladung läuft automatisch voll, danach kommen Kreise ("Bubbles").
  - Kreise gibt es nur beim Ansetzen einer Spezial.
  - Die Bewertung ist Perfekt/Gut/Verpasst. Perfekt gibt +10 Super, Gut +5.
- **Super und Block:** Die volle Super-Leiste schaltet den SUPER-Knopf frei. Der Block hat ein Zeitfenster.
- **Avatare:** fehlen. `Started.units[i].userId` gibt es nur bei Spielern, Bots haben nur `name`.
- **Arena-Typ:** Der Server wählt Land, Wasser oder Luft (`Engine` `ArenaBonus`) und schickt ihn in
  `Started.arena`.
- **Heikle Stellen:**
  - Tap nur bei InputBegan mit `Rules.now()`.
  - Kreise in Reihenfolge.
  - Positionen kommen aus `Rules.getLayout`.
  - Block-Zeit mit `Rules.now()`.

## Fehlende Server-Teile für den Auftrag (keine reinen UI-Aufgaben)
- "Mehr Platz" gegen Fossilien (heute gibt es nur den Robux-Pass `InventorySlots`).
- "Beste ausrüsten" für Pets.
- Trait-Reroll mit Robux.
- "Alle überspringen" bei der Spielzeit.
- Spielzeit pro Server.
- Gamepass für die Serverdauer.
- Glückswände (physisch; der Server schiebt zurück).
- Bot-Avatare und Outfits.
- Dinos fallen beim Rebirth auf Level 1.
- Ein Filter der Fuser-Partner (geht auch clientseitig über `Config/Hybrids`).

Hinweis zu den Glückswänden: Sie ersetzen keine Server-Prüfung. DrawService prüft die Etappe, nicht die Nähe zum
Portal.

## Fonts
- Zentral in `UI/Theme.luau:87-93`: Gotham und FredokaOne.
- Eigene Fallbacks in `BattleUIController/Settings`, `DrawUIController/Settings` und `PortalLocks`.
- Gotham ist hart gesetzt in:
  - Client: `LobbyController`, `CoinFx`, `ParkController`
  - Server-Schilder: `BoardHall`, `Build`, `Stations`, `PortalBuilder`, `VipBuilder`, `PlotBuilder`
  - Modelle: `DinoBuilder`
- `Enum.Font.LuckiestGuy` wird nirgends gesetzt.

## Werkzeuge
Es sind Python-Nachbauten, sie führen kein Luau aus. Aufruf:
`"$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B …`
- **tools/uiview:**
  - Zeichnet ScreenGuis nach. `kit.py` ist ein Port von Kit.luau, `theme.py` liest Theme und Kit per Regex, und
    `screens/*.py` baut jedes Fenster von Hand nach.
  - Ohne echte TTFs: LuckiestGuy und FredokaOne werden zu Arial Rounded.
  - Das neue UI braucht einen neuen Port.
- **tools/lobbyview:** Software-Renderer. Er ist ein Python-Port von LobbyService, PortalLocks, Arena und Park.
  Die neue Map braucht einen neuen Port.
- **tools/modelgen:** Dino-Modelle und Vorschauen in `build/preview/<Id>.png`. Die Rex-Vorlage ist
  `docs/rex_generator.py`.
- **Prüfungen:** `rojo build` und `python -I tools/sim/check_requires.py`. Kein Studio, kein Luau-Compiler.
