# Schnittstellen für Welle 2 (Agenten 15–23)

Neun Agenten bauen gleichzeitig die Server-Systeme. Damit sie zusammenpassen, gelten diese Verträge. Jeder Agent baut **seinen** Dienst genau mit den hier genannten Funktionen und ruft andere Dienste nur über diese Funktionen auf.

## Allgemein

- Dienste liegen in `src/server/Services/<Name>Service/init.luau` (Ordner = ModuleScript). `Main.server.luau` lädt alle Dienste alphabetisch, ruft `:Init()` und dann `:Start()` auf.
- **Andere Dienste nur verzögert laden** (innerhalb einer Funktion, nicht oben in der Datei), um Kreis-Abhängigkeiten zu vermeiden:
  ```lua
  local function Battle() return require(script.Parent.BattleService) end
  ```
- Spielstand nur über `require(ServerScriptService.Server.Data)` (API: `docs/speichern.md`). Nie die Tabelle aus `getProfile` direkt ändern. Fehlt eine API-Funktion: `Data.update(player, fn)` benutzen (synchron, kein yield) und es in der Rückmeldung melden. `src/server/Data/**` nicht ändern.
- Netzwerk nur über `ReplicatedStorage.Shared.Net` (`src/shared/Net.luau`): `Net.event(System, Name)`, `Net.func(System, Name)`, `Net.rateLimit(player, key, perSecond)`. System-Name = Dienstname ohne "Service".
- Jeder Dienst schickt dem Client Zustands-Updates selbst (z.B. `Net.event("Draw", "Result")`), damit die UI-Agenten der Welle 3 nur anzeigen müssen. Dokumentiere alle Remotes deines Dienstes (Name, Richtung, Parameter) in `docs/systeme/<System>.md`.
- Konfig: `src/shared/Config/**` lesen. Ändern nur die Dateien, die unten als "darf ändern" stehen. Neue Werte deines Systems in eine **neue** Datei `src/shared/Config/<System>.luau` und in `Config/init.luau` eintragen ist NICHT erlaubt (Konflikt) – stattdessen die neue Datei direkt per `require(Config.Parent.<System>)` bzw. `require(ReplicatedStorage.Shared.Config.<System>)` laden.
- Spieler-Texte auf Deutsch. Server entscheidet alles, was Wert hat.
- Events für später: wo Glück, Pools oder Belohnungen berechnet werden, einen Haken für Event-Multiplikatoren vorsehen (`Config/Luck.luau` → `EventMultipliers`).

## Verträge zwischen den Diensten

| Dienst (Agent) | Funktion | Zweck / wer ruft |
|---|---|---|
| `DrawService` (15) | `DrawService.getTotalLuck(player): number` | Gesamtglück für Anzeige (UI) |
| | `DrawService.getLuckBreakdown(player): {…}` | alle Boni einzeln (Basis, Siege, Serie, Begleiter, Gamepass, Trank, Event) |
| `BattleService` (16) | `BattleService.isInBattle(player): boolean` | Handel (17), Labor (18) sperren |
| | `BattleService.startBattle(spec): battleId` | Matchmaking (24, später): `spec = { mode = "Ranked"/"Friend"/"Raid", sides = { {player|bot}, … } }` |
| | `BattleService.BattleEnded` (Signal) | `(battleId, result)` – für Bestenlisten (23) |
| `TradeService` (17) | `TradeService.isTrading(player): boolean` | Labor (18), Kampf-Teamwahl (16) |
| `LabService` (18) | – | – |
| `LevelingService` (19) | `LevelingService.addXp(player, uid, amount): (newLevel, leveledUp)` | Kampf (16) nach jedem Kampf für die 3 Team-Dinos |
| | `LevelingService.getStats(dinoInstance): {hp, attack, defense, speed}` | Kampf (16), UI: Werte inkl. Level, Fossil, Variante, Hybrid |
| `MonetizationService` (20) | `MonetizationService.ownsPass(player, key): boolean` | key = Schlüssel aus `Config/Monetization.luau` (`"Luck2x"`, `"InventorySlots"`, `"VipLounge"`, `"TripleOpen"`, `"AutoOpen"`, `"FastOpen"`, `"CompanionSlots5/10/20"`, `"SeasonPassPremium"`) |
| | `MonetizationService.PassChanged` (Signal) | `(player, key)` nach Kauf im Spiel |
| | `MonetizationService.ownsPassConfirmed(player, key): boolean` | wie `ownsPass`, aber nur von Roblox bestätigter Besitz (`UserOwnsGamePassAsync`); für dauerhafte Plätze, z. B. Begleiter (21). Seit 07.12.2026 |
| | `MonetizationService.addSeasonXp(player, amount)` | Kampf (16) nach Sieg |
| `CompanionService` (21) | `CompanionService.getLuckBonus(player): number` | Ziehen (15) |
| | `CompanionService.getSlots(player): number` | UI |
| `ParkService` (22) | – | – |
| `LexiconService` (23) | (Lexikon trägt `Data.addDino` selbst ein) `LexiconService.getEntries(player)` | UI |
| `LeaderboardService` (23) | `LeaderboardService.onWin(player)` nicht nötig – hört auf `BattleService.BattleEnded` | – |

Wer eine Funktion eines anderen Dienstes aufruft, muss damit rechnen, dass sie zur Laufzeit fehlt (anderer Agent hat sie noch nicht fertig): Aufruf in `pcall` oder mit Prüfung `if Service.fn then`, mit sinnvollem Standard (z.B. Begleiter-Bonus 0, Gamepass false).

## Ordner und Zuständigkeit (Welle 2)

| Agent | darf schreiben | darf ändern (bestehend) |
|---|---|---|
| 15 Ziehen | `src/server/Services/DrawService/**`, `src/server/Services/InventoryService/**`, `src/shared/Config/Packs.luau` (neu), `docs/systeme/Draw.md`, `docs/systeme/Inventory.md` | `Config/Rarities.luau`, `Config/Luck.luau`, `Config/Draw.luau`, `Config/Variants.luau`, `Config/Portals.luau` |
| 16 Kampf | `src/server/Services/BattleService/**`, `src/shared/Battle/**` (z.B. gemeinsame Kombo-/Kampfregeln für Client-Anzeige), `docs/systeme/Battle.md` | `Config/Battle.luau` |
| 17 Handel | `src/server/Services/TradeService/**`, `src/shared/Config/Trade.luau` (neu), `docs/systeme/Trade.md` | – |
| 18 Labor | `src/server/Services/LabService/**`, `src/shared/Config/Lab.luau` (neu), `docs/systeme/Lab.md` | – |
| 19 Leveln | `src/server/Services/LevelingService/**`, `docs/systeme/Leveling.md` | `Config/Leveling.luau` |
| 20 Robux | `src/server/Services/MonetizationService/**`, `src/server/Services/SeasonPassService/**`, `docs/systeme/Monetization.md` | `Config/Monetization.luau`, `Config/SeasonPass.luau` |
| 21 Begleiter | `src/server/Services/CompanionService/**`, `src/client/Controllers/CompanionController/**`, `docs/systeme/Companions.md` | `Config/Companions.luau` |
| 22 Park | `src/server/Services/ParkService/**`, `src/shared/Config/Park.luau` (neu), `docs/systeme/Park.md` | – |
| 23 Lexikon/Bestenlisten | `src/server/Services/LexiconService/**`, `src/server/Services/LeaderboardService/**`, `src/shared/Config/Leaderboards.luau` (neu), `docs/systeme/Lexicon.md`, `docs/systeme/Leaderboards.md` | – |

Alles andere nur lesen. `Config/Economy.luau` lesen alle, ändert keiner – Änderungsvorschläge in die Rückmeldung.
Keine UI bauen (kommt in Welle 3), ausser Agent 21 (Begleiter laufen client-seitig) und Agent 22 (Park-Aufbau in der Welt).
Nichts installieren, nichts committen.

---

# Schnittstellen für Welle 3 (Agenten 24–34), Stand 07.12.2026

Elf Agenten bauen gleichzeitig: Matchmaking, die Client-Oberflächen, die Lobby, die Hybrid-Modelle und die Animationen.
Grundlage: alle Dienste der Welle 2 sind fertig (ungetestet). Ihre Remotes stehen in `docs/systeme/<System>.md`,
die Kampf-Remotes in `src/shared/Battle/Events.luau`. Es gibt 124 Tiere in 4 Portalen (Trias, Jura, Kreide, Eiszeit)
und 50 Hybride (`Config/Hybrids.luau`, Auswahl der 50 auffälligsten; seit 14.12.2026 100 Hybride). Fantasy-Dinos gibt es nicht mehr.

## Allgemein (Client)

- Client-Code liegt in `src/client/Controllers/<Name>Controller/init.luau` (Ordner = ModuleScript). `Main.client.luau`
  lädt alle Controller alphabetisch, ruft `:Init()` und dann `:Start()` auf. Andere Controller nur verzögert laden.
- Netzwerk nur über `ReplicatedStorage.Shared.Net` (`Net.event`, `Net.func`). Keine neuen Remotes auf dem Client anlegen.
- Der Client zeigt nur an. Alles, was Wert hat, entscheidet der Server.
- Gemeinsame UI-Bausteine: `src/client/UI/` (Ordner, kein Controller). `UI/Theme.luau` (Farben pro Seltenheit/Variante,
  Schrift, Abstände) und `UI/Kit.luau` (Fenster, Knopf, Liste, Karte, Tooltip, Benachrichtigung) gehören **Agent 28**.
  Andere UI-Agenten dürfen sie lesen und benutzen; solange sie fehlen, eigene private Helfer im eigenen Ordner bauen.
- **Fenster-Verwaltung:** Jeder UI-Controller hat `Controller.open(...)`, `Controller.close()`, `Controller.isOpen()`.
  Den Knopf in der Leiste (HUD) baut Agent 28 (`MenuController`) und ruft diese Funktionen verzögert auf. Nur ein
  Vollbild-Fenster gleichzeitig: wer öffnet, ruft vorher `MenuController.closeAll()` (pcall, falls noch nicht da).
- Dino-Modelle in der UI: `Shared.Modules.DinoBuilder.build(id, { detail = "low", animated = false, ... })` in einem
  `ViewportFrame`. Animationen über `Shared.Animations` (Agent 34, siehe unten), solange es fehlt: statisch.
- Alle Texte für Spieler auf Deutsch, Dino-Namen aus `Config.Dinos` (`displayName`), Hybrid-Namen aus `Config.Hybrids`.
- Für Studio unsichere Stellen (Grössen, Kamera, Partikel) mit Kommentar `-- STUDIO-TEST:` markieren.

## Verträge

| Wer (Agent) | Funktion / Datei | Zweck |
|---|---|---|
| `MatchmakingService` (24) | `MatchmakingService.join(player, mode)`, `.leave(player)`, Remotes in `docs/systeme/Matchmaking.md` | ersetzt die Test-Warteschlange in `BattleService` (seit Fehler-Runde C entfernt); startet Kämpfe über `BattleService.startBattle(spec)` |
| | `MatchmakingService.getStrength(player): number` | versteckter Stärkewert (nie an den Client senden) |
| `LobbyService` (27) | baut die Lobby-Welt per Code beim Serverstart; legt `workspace.Lobby` an mit Teilen `LobbySpawn` (SpawnLocation) und Interaktions-Zonen als `Model` mit Attribut `Zone` = `"Portal_Trias"`, `"Portal_Jura"`, `"Portal_Kreide"`, `"Portal_Eiszeit"`, `"Battle"`, `"Lab"`, `"Park"`, `"Trade"`, `"Shop"`, `"VipLounge"`, `"Leaderboards"`, `"Lexicon"` | Client: `ProximityPrompt` in jeder Zone mit Attribut `Zone`; die UI-Controller hören auf `ProximityPrompt.Triggered` mit ihrem Zonen-Namen (über `LobbyController.onZone(name, fn)`) |
| `LobbyController` (27) | `LobbyController.onZone(zoneName, fn)` | UI-Agenten melden sich an; Fallback: HUD-Knöpfe von Agent 28 |
| `DrawUIController` (25) | `.open(portalId)`, `.close()`, `.isOpen()` | Portal-Fenster + Zieh-Animationen (7 Seltenheiten + Varianten-Effekte + Server-Ansage) |
| `BattleUIController` (26) | `.open(mode?)`, `.close()`, `.isOpen()` | Kampf-Lobby (Modus, Team) und Kampf-Ansicht |
| `MenuController` (28) | `.closeAll()`, HUD-Leiste, Fenster: Inventar, Team-Auswahl, Shop/Robux, Saison-Pass, Handel, Labor, Lexikon, Bestenlisten, Einstellungen | Standard-Menüs |
| `Shared.Animations` (34) | `src/shared/Animations/init.luau`: `Animations.play(model, name, opts?)`, `Animations.stop(model, name?)`, `name` = `"Idle"`, `"Walk"`, `"Attack"`, `"Special"`, `"Super"`, `"Hit"`, `"KO"`, `"Victory"`, `"Roar"` | prozedurale Animationen per Motor6D-`Transform` je Bauplan (`BodyPlan`-Attribut am Modell); läuft auf dem Client |

Wer eine Funktion eines anderen Agenten aufruft, muss damit rechnen, dass sie zur Laufzeit fehlt: `pcall` oder
`if X.fn then`, mit sinnvollem Standard.

## Ordner und Zuständigkeit (Welle 3)

| Agent | darf schreiben | darf ändern (bestehend) |
|---|---|---|
| 24 Matchmaking | `src/server/Services/MatchmakingService/**`, `docs/systeme/Matchmaking.md` | `Config/Matchmaking.luau`, in `BattleService/init.luau` nur die Test-Warteschlange abschalten/umleiten (klein, kommentiert) |
| 25 Zieh-UI | `src/client/Controllers/DrawUIController/**`, `docs/systeme/DrawUI.md` | – |
| 26 Kampf-UI | `src/client/Controllers/BattleUIController/**`, `docs/systeme/Battle.md` (neu, fehlt bisher) | `src/shared/Battle/Events.luau` nur Kommentare |
| 27 Lobby | `src/server/Services/LobbyService/**`, `src/client/Controllers/LobbyController/**`, `src/shared/Config/Lobby.luau` (neu, direkt per require laden), `docs/systeme/Lobby.md` | `ParkService` nur die Stelle, die auf `LobbySpawn` wartet |
| 28 Menüs | `src/client/Controllers/MenuController/**`, `src/client/UI/**`, `docs/systeme/Menus.md` | – |
| 29–33 Hybrid-Modelle | `tools/modelgen/hybrids/<eigene Ids>.py`, `src/shared/ModelData/Hybrids/<eigene Ids>.luau` | – |
| 34 Animationen | `src/shared/Animations/**`, `docs/systeme/Animations.md` | `CompanionController/ProceduralAnim.luau` (auf `Shared.Animations` umstellen) |

Alles andere nur lesen. Nichts installieren, nichts committen. `tools/modelgen/lib/` nicht ändern.

---

# Ergänzungen der Fehler-Runde B (07.12.2026)

Lose Enden aus `docs/ABGLEICH.md` (V1, V3, V5, Grössenschild, limitierte Dinos, Tutorial, Sound). Alles ungetestet in Studio.

## Verträge

| Wer | Funktion / Datei | Zweck |
|---|---|---|
| `Shared.Modules.DinoBuilder` | `build(id, { ..., fossil?, nameplate?, ownerUserId?, uid? })` | `fossil = true`: Modell um `Config.Leveling.fossilize.modelScaleBonus` (+5 %) grösser. `nameplate = true`: Grössenschild über dem Kopf. Jedes Modell trägt den CollectionService-Tag `"DinoModel"` und die Attribute `DinoId`, `ModelId`, `Scale`, `Variant`, `Fossil`, dazu `Level`, `Rarity`, `OwnerUserId`, `Uid`, falls übergeben |
| | `scaleFor(level, rarity, dinoId, fossil?)` | Grössenfaktor inkl. Fossil-Bonus (über `Config.Leveling.getLevelScale(level, fossil)`) |
| | `tweenScale(model, scale, seconds?, onDone?)`, `setScale(model, scale)` | sanftes Wachsen (Level-Up, Fossil); `setScale` bricht ein laufendes Wachsen ab |
| | `setNameplate(model, on)`, `updateNameplate(model)`, `nameplateText(id, { rarity, variant, level, fossil })` | Grössenschild an/aus, Text neu aus den Attributen, gleicher Text für andere Schilder. Global aus: `DinoBuilder.Settings.nameplate.enabled = false` |
| `GrowthController` (Client) | hört auf `Leveling.XpGained` und `Leveling.Fossilized`; `playFossilFx(model)`, `playLevelFx(model)`, `growModel(model, level, fossil?)` | Live-Wachstum der eigenen Kampf-Modelle (Attribut `LiveGrowth`, Grenzen `ScaleMin`/`ScaleMax`), Fossil-Effekt und Meldung |
| `CompanionService` | Attribut `Companions` = `"DinoId,Variante,Level[,F];..."` | `,F` = fossilisiert (alte Leser nehmen nur 3 Felder) |
| `ParkService` | Eintrag in `PlotOpened`/`SlotChanged`/`GetState`: `{ d, v, l, f? }` | `f = true` = fossilisiert |
| `BattleUIController/Arena` | `Arena.new({ ..., yourRef })` | eigener Dino bekommt `OwnerUserId` und `LiveGrowth` |
| `UI/Kit` | `Kit.toast` im eigenen ScreenGui `DinoToasts`, `Theme.toastDisplayOrder = 100` | Meldungen liegen über allen UIs |
| `Config/Limited.luau` | `Limited.dinos[dinoId] = { availableFrom?, availableUntil?, portals? }`, `isAvailable(id, now)` | zeitlich limitierte Dinos; leer = ohne Wirkung. `DrawService` filtert den Pool nach `os.time()` |
| `SoundController` (Client) | `play(key, opts?)`, `click()`, `playMusic(key?, opts?)`, `stopMusic(opts?)`, `setVolume(kind, v)`, `getVolume(kind)`, `hasSound(key)` | IDs in `Config/Sounds.luau`; leere ID = stumm, ohne Fehler. Musik mit Tag `"Music"`. Doku `docs/systeme/Sound.md` |
| `TutorialService` | Remotes `Tutorial.GetState` (Func), `Tutorial.Advance(step)`, `Tutorial.Skip()`, `Tutorial.State` (Server → Client); `getState(player)`, `isActive(player)`, `getFirstBattleSettings(player)` | Neuer-Spieler-Weg, speichert über `Data.setTutorialStep/Completed/Flag`. Doku `docs/systeme/Tutorial.md` |
| `TutorialController` (Client) | `isActive()`, `getStep()` | geführter Ablauf ziehen, Team, erster Kampf |
| `LobbyController` | `setGuide(zoneName?, label?)` | Wegweiser-Pfeil von aussen setzen (nil = zurück zum Attribut `LobbyGuide`) |

## DisplayOrder-Regel (alle ScreenGuis in `src/client`)

Menüs 10–19 (`DinoMenus` 10, Lobby-Meldung 12, Spielzeit-Leiste `PlaytimeRewards` 13, Leiste "aktive Boosts"
`BoostHud` 14, Tutorial 15, Trait-Wahl `TraitPick` 16 (`Config/Traits.luau` `ui.displayOrder`, Welle D),
Welten-Effekt 17, Rebirth-Effekt 18; `Config/Rebirth.luau` `ui`), Zieh-UI 20–29,
Kampf-UI 30–39 (Lobby 30, Kampf 32, Kampf-Tipp des Tutorials 34, Popup 35),
**Ansagen 40–49** (Shop-Ausbau 08.12.2026: Server-Ansage-Banner 40, Meteor-Blitz/Staub 41; über der Kampf-UI,
damit eine Ansage für alle sichtbar ist, aber unter den Meldungen), Meldungen (`DinoToasts`) 100.
Werte: `UI/Theme.luau`, `DrawUIController/Settings.luau`, `BattleUIController/Settings.luau`, `Config/Tutorial.luau`,
`Config/PlaytimeRewards.luau` (`ui.displayOrder`), `Config/Rebirth.luau` (`ui.effectDisplayOrder`, `ui.worldEffectDisplayOrder`),
`Config/Monetization.luau` (`ui.boostHudDisplayOrder`, `ui.bannerDisplayOrder`, `ui.meteorDisplayOrder`).

---

# Ergänzungen der Fehler-Runde C (07.12.2026)

Regler, Team-Vorschlag, fairer erster Kampf, Bestenliste, Klick-Sound, toter Code (`docs/ABGLEICH.md` V2, V4).
Alles ungetestet in Studio.

## Verträge

| Wer | Funktion / Datei | Zweck |
|---|---|---|
| `UI/TeamSuggest` (Client, neu) | `pick(dinos, teamSize?) -> { uid }`, `isCandidate(dino)`, `stronger(a, b)`, `isSame(current, suggestion)`, `defaultTeamSize` | "stärkstes Team": Seltenheit (`rarityOrder`) absteigend, dann Level, dann uid; Dinos mit `inTrade` nicht. Gemeinsam für Team-Fenster (Knopf "Vorschlag", über `ctx.TeamSuggest`) und TutorialController |
| `Config/Sounds` | `Sounds.autoClick = { enabled, attribute = "AutoClickSound" }` | SoundController spielt `click` bei jedem `GuiButton.Activated` unter `PlayerGui`. Attribut `AutoClickSound = false` am Knopf schaltet das ab (Kit setzt es selbst, wo es den Klick schon spielt). Doku `docs/systeme/Sound.md` |
| `MenuController/Windows/Settings` | Abschnitt "Ton": `masterVolume`, `musicVolume`, `sfxVolume` über `State.setSetting` | Regler wirken sofort (SoundController hört auf `State.on("settings")`). Nur pro Sitzung; der Server hat keine Settings-Whitelist und kein Settings-Remote |
| `MatchmakingService` | fragt `TutorialService.getFirstBattleSettings(player)` beim `join` und in jedem Takt | erster Kampf im Tutorial: nur Bot (`preferBot`), nach 5 s, Stärke × 0,85, Können 0,3 (`Config/Tutorial.firstBattle`) |
| `TutorialService` | `getFirstBattleSettings(player)` | nil, sobald der Spieler einen Kampf beendet hat (Sitzung oder `battle.wins + battle.losses > 0`) |
| `Config/Leaderboards` | `Leaderboards.wins = { statKey = "rewardedWins" }` | "Meiste Siege" zählt nur belohnte Siege: `BattleService` erhöht `profile.stats.rewardedWins` (`Data.incrementStat`), `LeaderboardService/Scores.winsValue(profile)` liest ihn (Ersatz `battle.wins`) |
| `server/Main.server.luau` | `Data.setDinoIdValidator(fn)` vor dem Laden der Services | Spielstand lehnt unbekannte Dino-/Hybrid-IDs ab (`unknownDinoId`). Gültig: `Shared.Data.DinoStats`, `HybridStats` |

## Entfernt (toter Code, `docs/ABGLEICH.md` V4)

- `BattleService`: Test-Warteschlange (`queue`, `processQueue`, `sendQueueState`, `removeFromQueue`, `dropFromQueue`);
  `Battle.JoinQueue`/`LeaveQueue` leiten nur noch an MatchmakingService weiter. `Config.Battle.testQueue` entfernt.
- `CompanionService`: `setAll` und Remote `Companion.SetAll`.
- Fantasy-Dinos: `Shared/Data/FantasyDinos.luau` (gelöscht), `Data.FantasyDinos`, `Data.getFantasyPool`, Typ
  `FantasyDino`, `Portals.fantasyDinoIds`/`getFantasyDinoIds`, Lexikon-Kategorie `Fantasy`, Feld `isFantasy` in
  `Draw.Result`-Karten und `Inventory`-Einträgen, Art `"Fantasy"` in `TradeService/DinoView` und `DinoInfo`.

---

# Ergänzungen fast-paced (07.12.2026)

Spielzeit-Belohnungen (Designer-Entscheid "fast-paced"). Doku `docs/systeme/PlaytimeRewards.md`. Ungetestet in Studio.

## Verträge

| Wer | Funktion / Datei | Zweck |
|---|---|---|
| `PlaytimeService` (Server, neu) | `getState(player) -> State?`, `claim(player, what) -> Result`, `markActive(player)`, `getBoostExpiry(player, passKey) -> number`, `isBoostActive(player, passKey) -> boolean`, `flush(player)` | zählt aktive Spielzeit pro UTC-Tag, vergibt die Stufen aus `Config/PlaytimeRewards.rewards`, verwaltet das Abhol-Fach. Keine Funktion wartet. `what` = Minuten (Zahl), `"mailbox"` oder `"all"`. `markActive` dürfen andere Dienste rufen (z. B. bei Kampf-Aktionen) |
| | Remotes (System `Playtime`): `State` (Server → Client), `GetState` (Func), `Claim(what)` (Func), `Activity` (Client → Server) | Inhalt siehe `docs/systeme/PlaytimeRewards.md`. Der Client entscheidet keine Werte |
| `DrawService` | `refreshPlayer(player)` | schickt Glück (`Draw.LuckUpdate`) und Zieh-Zustand (`Draw.State`) sofort neu. PlaytimeService lädt DrawService verzögert und ruft es in pcall, wenn ein Boost oder Trank beginnt. Wartet nie |
| | Boost-Regel: `hasPassOrBoost(player, "Luck2x" \| "FastOpen")` | überall, wo der Gamepass das Ziehen, das Glück oder `Draw.State` beeinflusst. Ein aktiver Zeit-Boost wirkt wie der Gamepass. Er stapelt nicht mit ihm (beides = einmal 2×). Der Boost wird direkt aus dem Profil gelesen (`Data.getPotionExpiry`), nie aus dem 30-s-Gamepass-Cache. Beginn/Ablauf erkennt die Glück-Prüfschleife (`Draw.luckUpdateIntervalSeconds`) und schickt `Draw.State` neu |
| | `Draw.State`: neu `fastOpenBoostExpiresAt`, `luck2xBoostExpiresAt`; Glück-Aufschlüsselung: neu `luckBoostActive`, `luckBoostExpiresAt` | Server-Unixzeit, 0 = kein Boost. `hasFastOpen`/`hasLuck2x`/`hasLuckPass` sind true bei Gamepass ODER Boost |
| `MonetizationService` | Chancen-Anzeige (`buildOdds`, `getCurrentLuck`-Ersatz) | Boost "2× Glück" zählt als `hasLuckGamepass`. Neu `luckBoostOnly` (Boost ohne Besitz) für einen eigenen Hinweis in `Odds.luau` |
| Zeit-Boost im Profil | Trank-Eintrag `potions[boostPotionPrefix .. passKey]`, z. B. `potions.Boost_Luck2x` | nur Pässe aus `PlaytimeRewards.allowedBoostPasses` (`Luck2x`, `FastOpen`). Verlängern über `Data.addPotionTime` |
| Profil | `playtime = { day, seconds, claimed }`, `mailbox = { MailboxEntry }` | neue Felder mit Standardwert, ohne neue Schema-Version (`reconcile` ergänzt, `Migrations.sanitize` räumt auf). Änderungen nur über `Data.update`. Siehe `docs/speichern.md` |
| `PlaytimeController` (Client, neu) | `getState()`, `claim()` | Leiste am linken Rand, eigenes ScreenGui `PlaytimeRewards`, DisplayOrder 13 (`PlaytimeRewards.ui.displayOrder`) |
| `Config/Sounds` | `playtimeReady`, `playtimeClaim` | leer = stumm |
| `Config/Luck` | `Luck.capFor(rebirths?) -> number`, `Luck.getEarnedLuck(wins, rebirths?)`, `LuckInputs.rebirths?`, `Luck.capPerRebirth` | Deckel für erspieltes Glück immer über `capFor` lesen (`capFor(0)` = `maxEarnedLuck` = 1'500). Ein späteres Rebirth-System übergibt die Anzahl Rebirths |
| `Config/Economy` | `fusionCostByRarity`, `rarerRarity(a, b) -> string`, `getFusionCost(a, b) -> number` | ersetzt `Economy.fusionCost` (entfernt). Preis nach der Seltenheit des selteneren Elternteils |
| `Config/Lab` | `Lab.getCost(rarityA?, rarityB?) -> number`, `Lab.getCostTable()`, neue Texte `strengthStronger`, `strengthWeaker`, `strengthSameLevel` | `getCost()` ohne Argumente zählt wie Gewöhnlich |
| `LabService` | `Lab.GetInfo`: neu `costMin`, `costMax`, `costRows`, `costByRarity` (`cost` = günstigste); `Lab.Preview`: `cost` nach Seltenheit, neu `hybrid.comparison` | Stärke-Vergleich Eltern gegen Hybrid über `Data.getCombatRating` (Shared). Details `docs/systeme/Lab.md` |
| `Shared/Data` | `Data.getCombatRating(id, level?, variant?, fossilized?)`, `Data.getHybridStrengthFactor(id)` | Kampfwert wie `tools/sim/audit.py`; Hybrid-Faktor im Matchmaking-Stärkewert |

Werte und Begründungen (Chancen, Glück, XP, Packs, Fusion, Hybride): `docs/balancing.md` 15, `src/shared/Config/OPEN_VALUES.md`.

# Ergänzungen Rebirth (07.12.2026)

Rebirth für das ganze Konto und Welten-Aufstieg (Designer-Entscheid). Doku `docs/systeme/Rebirth.md`, Werte
`docs/balancing.md` 16. Ungetestet in Studio.

## Verträge

| Wer | Funktion / Datei | Zweck |
|---|---|---|
| `RebirthService` (Server, neu) | `canRebirth(player) -> (boolean, code?)`, `rebirth(player) -> (boolean, code?, result?)`, `getState(player)`, `isPortalUnlocked(player, portalId)`, `getUnlockedPortals(player)`, `getWorldLuck(player)`, `checkWorlds(player)` | entscheidet Rebirth und Welten. `canRebirth`, `isPortalUnlocked`, `getUnlockedPortals` warten nie. `rebirth` ohne Bestätigung nur für Server-Code (Admin/Test) |
| | Remotes (System `Rebirth`): `State` (S→C), `GetState` (Func), `Prepare` (Func → Token), `Confirm(token)` (Func), `Done` (S→C), `WorldUnlocked` (S→C) | Inhalt `docs/systeme/Rebirth.md` 5. Token einmalig, 30 s gültig |
| | Spieler-Attribute `Rebirths`, `RebirthFactor`, `WorldsUnlocked` ("Trias,Jura"), `WorldLuck` | für HUD und Lobby, nur Anzeige |
| `Data` | `Data.rebirth(player, spec) -> (ok, code?, result?)`, `Data.unlockWorlds(player, ids) -> (neu, code?)` | nur RebirthService. `Data.rebirth` ist unteilbar (ProfileOps prüft alles, dann ändert es); `ProfileChanged` für dinos, team, companions, park, battle, currency, rebirth, worlds, stats, trophies. Neue Bereiche `"rebirth"`, `"worlds"` |
| Profil | `rebirth = { count, lastAt, spent }`, `worlds = { unlocked = { string } }` | neue Felder mit Standardwert, ohne neue Schema-Version. Bestehende Profile: beim Laden öffnet RebirthService alle erreichten Welten |
| `DrawService` | `isPortalUnlocked(player, portalId) -> boolean`, `isDrawing(player) -> boolean` | Ziehen, Auto Open, Packs und `grantPack` nur an offenen Portalen (Code `portalLocked`, `Draw.messages.portalLocked` mit `{portal}`, `{luck}`). `isDrawing` = Auto Open an oder letzter Zug/Pack < 2 s |
| | Glück-Aufschlüsselung (`Draw.LuckUpdate`, `GetLuck`): neu `rebirths`, `rebirth` (Faktor), `rebirthText`, `companionsRaw`, `permanent` (Welten-Glück), `capReached` | `earnedCap` = `Luck.capFor(rebirths)`, `luckPerWin` mit Faktor, `companions` mit Faktor |
| `Config/Luck` | `Luck.getRebirthMultiplier(r)`, `Luck.winsForCap(r)`, `Luck.isCapReached(wins, r)`; `compute` liefert zusätzlich `rebirths`, `rebirth`, `earnedCap`, `companionsRaw`, `permanent` | Faktor F = 1 + 0,5 × r auf Siege und Begleiter, `capPerRebirth` 0,25. Wer Glück rechnet, übergibt `rebirths = profile.rebirth.count` |
| `Config/Rebirth` (neu) | `getLuckFactor(r)`, `getPrice(r)`, `trophyFor(r)`, `normalizeCount`, `fill`; Texte, Fehlermeldungen, `confirm`, `ui` | lädt Luck NICHT (Luck lädt Rebirth) |
| `Config/Worlds` (neu) | `order`, `startWorld`, `thresholds`, `isUnlocked`, `isUnlockedInProfile`, `unlockedInProfile`, `reachedBy`, `nextLocked`, `normalize`, `encode`/`decode`, `lockedText`, `fill` | Portale ausserhalb von `order` gelten als offen |
| `PlaytimeService` | Dino-Belohnungen | Art nur aus den offenen Welten des Spielers |
| `LeaderboardService` / `Config/Leaderboards` | Liste `Rebirths` (`DinoLB_Rebirths_v1`), `Scores.rebirthsValue(profile)` | `BoardId` um `"Rebirths"` erweitert; Tafeln und Menü lesen `Leaderboards.order` |
| Client | `MenuController/Windows/Rebirth.luau`, `MenuController/RebirthFx.luau`, `LobbyController/PortalLocks.luau`, `UI/WorldLock.luau` | DisplayOrder: Rebirth-Fenster in DinoMenus (10), Welten-Effekt 17, Rebirth-Effekt 18 |
| `Config/Sounds` | `rebirthOpen`, `rebirthCharge`, `rebirthDone`, `worldUnlock`, `portalLocked` | leer = stumm |

---

# Ergänzungen Shop-Ausbau (08.12.2026)

Viele Robux-Angebote (Designer-Entscheid 07.12.2026). Doku `docs/systeme/Monetization.md` Abschnitt 11, Werte
`Config/Monetization.luau` und `Config/Luck.luau`. Glück stapelt **multiplikativ** (Designer-Vorgabe).

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Luck` | `Luck.compute`: Grundglück (Basis + Siege + Begleiter) × Serie × Rebirth F × Glück-Pass × Gratis-Boost × Trank × Max-Glück × Server × Event. Neue Eingaben `gamepassMultiplier?`, `playtimeBoostActive?`, `potionMultiplier?`, `maxLuckActive?`, `serverMultiplier?`; neue Felder `playtimeBoost`, `maxLuck`, `maxLuckActive`, `server`, `boostProduct`, `boostCapped`, `earnedReal`. `companions` jetzt ohne F; `permanent` = Grundglück (ohne Max-Glück) × F | Reihenfolge und Deckel: `Luck.stacking` (`order`, `caps`, `maxBoostProduct` = 0 aus). Neu: `gamepassMultipliers`, `playtimeBoostMultiplier`, `potionTiers`, `maxLuck`, `capFactor`, `getGamepassMultiplier(owned)`, `getPotionTier(expiries, now)`, `getLuckPotionIds()`. Alte Eingaben (`hasLuckGamepass`, `potionActive`) gelten weiter |
| `MonetizationService` | `hasPassEffect(player, key)`, `getLuckPasses(player)`, `getRewardMultiplier(player, kind)` (`fossils`/`xp`/`playtime`/`rebirthPrice`), `getServerLuck(player) -> (Faktor, Quelle?, Ablauf)`, `getBoosts(player)`, `getRebirthSkips(player)`, `useRebirthSkip(player)`, `isLuckPassBoostActive(player)` | alle warten nie. Neue Pässe (`needsConfirmation`) wirken nur bei bestätigtem Besitz; `PassChanged` feuert auch, wenn die Bestätigung kommt |
| | Remotes (System `Monetization`): `Boosts` (S→C), `GetBoosts` (Func), `Announcement` (S→alle), `MeteorStrike` (S→alle); `status` erweitert (`pending`, `tab`, `order`, `grantKind`, `blockedCode`, `potions`, `maxLuck`, `rebirthSkips`, `boosts`); neue `RequestPurchase`-Codes `serverLuckFull`, `nukeCooldown`, `nukeBusy`, `rebirthSkipFull`; `odds.lines` | Inhalt `docs/systeme/Monetization.md` 6 und 11 |
| `MonetizationService/Boosts.luau` (neu) | Server-Glück, Nachglühen, Meteor-Schlange und -Abklingzeit | Zustand nur im Arbeitsspeicher; Gutschrift nur aus `ProcessReceipt` |
| `DrawService` | `getLuckInputs(player)`; Aufschlüsselung `Draw.LuckUpdate` mit `gamepassKey`, `playtimeBoost`, `potionId`, `maxLuck*`, `server*`, `boostProduct`, `boostCapped`, `earnedReal`, `order`, `activeBoosts` | `ownsPass` fragt `hasPassEffect`. Der Gratis-Boost "2× Glück" stapelt jetzt mit dem Pass (eigener Faktor) |
| `BattleService` | Kampf-Fossilien × `getRewardMultiplier("fossils")`, Dino-XP × `getRewardMultiplier("xp")` | nach den Event-Faktoren |
| `InventoryService` | `getSellPrice(dino, player?)`: mit `player` × `getRewardMultiplier("fossils")` | Verkauf, Inventar-Liste, Vorschau |
| `PlaytimeService` | Belohnungen × `getRewardMultiplier("playtime")` (Dinos mehrfach, Rest ins Abhol-Fach), `getOddsLines(player)`, `State.rewardMultiplier` | Chancen-Zeilen für den Kauf "Spielzeit ×2" |
| `RebirthService` | Preis mit Rebirth-Skip (0, Guthaben wird im selben Schritt verbraucht) oder Rabatt-Pass (× 0,5); `State.priceBase`, `priceNote`, `rebirthSkips` | `price`/`priceText` sind der echte Preis |
| Profil | `extra.Shop.rebirthSkips` (Zahl), Trank-Einträge `LuckPotionX5`, `LuckPotionX10`, `MaxLuck`, Trophäe `MeteorNuke` | keine neue Schema-Version |
| Client | `ShopFxController/` (Banner 40, Meteor 41, Versteinern; Tag `DinoModel`), `MenuController/BoostHud.luau` (14), `BoostInfo.luau`, Shop-Reiter | nur Anzeige; Meteor/Versteinern ändert nichts am Server |
| `Config/Sounds` | `shopOpen`, `serverLuckAnnounce`, `meteorFall`, `meteorImpact`, `dinoPetrify`, `dinoRevive`, `boostStart`, `boostEnd` | leer = stumm |

# Ergänzungen mega fast-paced (08.12.2026)

Designer-Vorgabe „mega fast-paced": erster Rebirth nach höchstens 15 Min., 12 Etappen (4 Welten × I/II/III),
Glück stapelt prozentual, Rebirth mit einem Druck. Doku `docs/systeme/Rebirth.md`, Zahlen `docs/balancing.md` 17.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Rebirth` | `getLuckFactor(r) = (1 + luckFactorPerRebirth) ^ r` (0,25); `requiredWorld = "Eiszeit_3"`; Preis 150 × (1 + 0,3 r) × 1,08^r; `confirm.holdSeconds = 0`, `confirm.tokenSeconds` entfernt; Texte `buttonReadyLabel`, `hudReadyLabel`, `giftHint` neu, `confirmLabel`/`confirmClickLabel` entfernt | Rebirth lädt Luck/Worlds weiterhin nicht |
| `Config/Luck` | `luckPerDraw` (10), `capMaxFactor` (5), `capFor(r) = maxEarnedLuck × min((1 + capPerRebirth)^r, capMaxFactor)`; `getEarnedLuck(wins, r, draws?)` OHNE F; `drawsForCap(r)`; `isCapReached(wins, r, draws?)`; Eingabe `luckDraws?` in `Luck.compute`; `formatOneIn(p, capped?)`, `cappedSuffix`, `cappedRarities(luck, extra?)`; Secret-Deckel 0,001 -> 0,00025 | F wirkt genau einmal (Faktor im Produkt) |
| `Config/Worlds` | Etappen: `startStage`, `stages`, `stageOrder`, `stageBonus`, `isStage`, `getStage`, `stageIndexOf`, `stagesOf`, `worldOf`, `toStage`, `stageName`, `getPool`, `getHomeStage(id, parents?)`, `getStageBonus`, `getStageStatFactor`, `roundThreshold`, `getThreshold(id, rebirths?)`, `reachedBy(luck, rebirths?)`, `bestStage(unlocked, world)`, `unlockedWorlds`, `lockedText(id, rebirths?)`; `Worlds.thresholds` entfernt | Welt-ID in Listen/Abfragen = Etappe I |
| `Shared.Data` | `getStageStatFactor(id)`: Bonus^(1/3) der Heim-Etappe (Hybride: höchste Eltern-Etappe), 1 bei Fehlern | `getCombatRating` unverändert (ohne Bonus) |
| `Config/Leveling` | `computeStats(base, level, fossil, variant, stageFactor?)`; `getStats` rechnet den Etappen-Faktor ein | Fighters (Ersatzweg) und Matchmaking-Stärke ebenso |
| `Data` (Server) | `addLuckDraws(player, count)`, `addRebirthGifts(player, uids)`; `RebirthSpec` mit `minEarnedLuck`, `luckPerWin`, `luckPerDraw`, `rarityOf?`, `mailboxMax?` (ersetzt `minLuckWins`); `RebirthResult.giftsReturned`, `giftsLost`; `Data.rebirth` meldet zusätzlich `mailbox` | `ProfileChanged "rebirth"` feuert bei jedem Zug |
| Profil | `rebirth.draws`, `rebirth.gifts`; `worlds.unlocked` mit Etappen-IDs; Briefkasten-Eintrag `returned?` | keine neue Schema-Version (reconcile) |
| `RebirthService` | Remote `Request` (Func) ersetzt `Prepare`/`Confirm`; State-Felder `luckDraws`, `drawsForCap`, `luckPerWin`, `luckPerDraw`, `ready`, `giftCount`, `giftHint`, `buttonLabel`; `worlds` = 12 Etappen; `WorldUnlocked` mit `stageId`, `stage`, `worldName`; Attribut `RebirthReady`; `WorldsUnlocked` = Etappen-IDs | Gratis-Dinos zurück in den Briefkasten, danach `PlaytimeService.claim(player, "mailbox")` |
| `DrawService` | Pools pro Etappe; `portalId` = Etappe oder Welt (höchste offene Etappe); `Result.stage`, `stageName`; Odds `stage*`, `capped`; Glücks-Zug pro Zug; `LuckUpdate.luckDraws`, `luckPerDraw`, `luckPerWin` ohne F | Packs zählen nicht als Glücks-Zug |
| `PlaytimeService` | Arten aus offenen Etappen; merkt Gratis-Dinos (`Data.addRebirthGifts`), `returned`-Einträge nicht; `returned`-Einträge eigener Schlüssel | Belohnungen unverändert |
| Client | Rebirth-Fenster ein Druck, HUD „Rebirth bereit!", Etappen-Tabs im Portal-Fenster, Lobby-Schilder mit Rebirth-Zahl | STUDIO-TEST-Marken in den Dateien |

# Ergänzungen Welle A: Pets (08.12.2026, Agent A2)

Designer-Entscheid 08.12.2026: Die ausgerüsteten Dinos heissen "Pets" (vorher "Begleiter"), geben nur Münzen, kein
Glück. Doku `docs/systeme/Companions.md` (Abschnitte 5 und 5a), Werte `docs/balancing.md` 18 (Pets). Die
gemeinsame Münzen-Schnittstelle (`Data.addCoins/spendCoins/getCoins`, Profilfeld `coins`, `Economy.coins`) beschreibt
A1 (Münzen-Wirtschaft). Ungetestet in Studio.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Economy` | `Economy.coins.petIncome = { baseByRarity, perLevel, maxLevelFactor, variantMultiplier, hybridMultiplier, tickSeconds, maxElapsedSeconds, maxPerSecond, offlineCap, offlineFactor, offlineMaxSeconds }` | gehört A2; Rest von `Economy.coins` gehört A1 |
| `Config/Companions` | `getPetIncome(rarity, variant, level, isHybrid) -> number`, `capPetIncome(total)`, `getPetIncomeConfig()`, `formatRate(perSecond)`, `rebirthBonusSlots`, `getRebirthBonusSlots(r)`, `getNextRebirthBonus(r)`, `getMaxSlots(owned, rebirths?)`, `maxSlots` (20), `visual.income` | `getMaxSlots` ohne `rebirths` = wie bisher. `Companions` lädt `Economy` |
| `CompanionService` | `getCoinsPerSecond(player)`, `isEarning(player)`; `getLuckBonus(player)` veraltet (immer 0) | warten nie |
| | Remote `Companion.Income` (S→Besitzer): `{ amount, seconds, perSecond, perPet, coins }` bzw. `{ amount, seconds, offline = true, coins }`; `Companion.State` neu `coinsPerSecond`, `petIncome`, `earning`, `tickSeconds`, `rebirthBonusSlots`, `nextBonusRebirths` (`luckBonus` = 0) | nur Anzeige |
| | Spieler-Attribut `PetCoinsPerSecond` (Zahl, 0 solange AFK) | HUD/UI |
| | Gutschrift alle `tickSeconds` über `Data.addCoins(player, n, "pets")` (Offline: `"petsOffline"`) | Zeit = Server-`os.clock`, Deckel `maxElapsedSeconds`, nur wenn nicht AFK |
| `PlaytimeService` (A1) | gewünscht: `PlaytimeService.isAfk(player): boolean` (wartet nie). Bis dahin liest CompanionService `getState(player).afk` | Ersatz: aktiv |
| `MonetizationService` | `refreshEffects`: `Companions.getMaxSlots(owned, profile.rebirth.count)` | sonst nähme ein Verkleinern den Rebirth-Platz weg |
| `MonetizationService/Odds` | Effekt `companions`: neue Notiz, Feld `petCoins = { {id, displayName, coinsPerSecond} }` ersetzt `companionLuck` | Pet-Plätze ändern die Chancen nicht |
| `Config/Luck` | `compute` ignoriert `companionLuck`/`companionRarityIds`; `companions` = `companionsRaw` = 0; `permanent` ohne Begleiter; `"companions"` nicht mehr in `stacking.order`; `companionLuck` alle 0, `maxCompanionLuck` = 0 | Felder bleiben für alte Leser |
| Profil | `extra.Pets = { lastSeen, rate }` nur bei `offlineCap > 0` (Standard: nichts) | über `Data.update`, ohne Schema-Version |
| Texte | "Begleiter" -> "Pets" in `Config/Monetization` (Pet-Plätze), `Draw.messages.companion`, `Lab` `isCompanion`, `Trade` `dinoIsCompanion`, `Rebirth.texts.loses/keeps`, `Worlds.luckHint` | Code-Namen bleiben |
| Client | `CompanionController/CoinFx.luau` (Schild "+X Münzen/s", schwebende "+N") | nur eigene Pets |

# Ergänzungen Welle A: Münzen-Wirtschaft (08.12.2026, Agent A1)

Designer-Entscheid 08.12.2026: neue Hauptwährung "Münzen" (Verkauf, Kämpfe, Pets; Rebirth setzt sie auf 0),
Fossilien bleiben Zweitwährung (Labor, Rebirth, Sonderpacks). Mehr Glück und Fossilien aus Kämpfen, Auto-Ziehen gratis
nach 60 Min. Spielzeit. Werte und Begründung: `docs/balancing.md` 18.1–18.5, `Config/OPEN_VALUES.md`. Ungetestet in
Studio. Münzen kommen nie vom Client.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| Profil | `coins: number` (ganze Zahl, Standard 0, höchstens `DataConfig.MaxCoins` 1e15); `unlocks: { [string]: boolean }` (dauerhafte Freischaltungen ohne Gamepass, z. B. `AutoOpen`, höchstens `MaxUnlocks` 32); `playtime.total` (aktive Sekunden über alle Tage) | ohne Schema-Version (reconcile), `Migrations.sanitize` klemmt; `total` >= `seconds` |
| `Data` (Server) | `getCoins(player): number`; `addCoins(player, amount, reason?) -> (neuer Stand, Fehlercode?)` (Bruchteile abgerundet); `spendCoins(player, amount, reason?) -> (ok, Fehlercode?)` (`insufficientCoins`); Signal `CoinsChanged(player, balance, delta, reason)`; `hasUnlock(player, key)`, `setUnlock(player, key, value) -> (ok, Fehlercode?, neu?)` | warten nie; `touch` "coins" bzw. "unlocks" |
| | `exchange` mit `earnCoins`, `spendCoins`, `reason` (eine Prüfung, alles oder nichts); `rebirth` setzt `coins` = 0, `RebirthResult.coinsLost`, feuert `CoinsChanged(.., 0, -coinsLost, "rebirth")` | `ProfileOps.addCoins/spendCoins/setUnlock` rein |
| `Config/Economy` | `Economy.coins = { id = "Coins", displayName = "Münzen", displayNameSingular, sellPrice, variantMultiplier, hybridMultiplier, battleReward, battlePetSeconds, eventMultiplier, petIncome (A2) }`; `getSellPrice(rarity, variant, isHybrid)` jetzt in Münzen; `getBattleCoins(kind, petCoinsPerSecond?)` = max(`battleReward[kind]`, `battlePetSeconds[kind]` × Rate), kind = `win`/`loss`/`raid`/`raidLoss` | alte Felder `sellPrice`/`variantSellMultiplier`/`hybridSellMultiplier` entfernt |
| `InventoryService` | Verkauf über `exchange { remove, earnCoins, reason = "sell" }`; Remote `Inventory.Coins` (S→C) `{ coins, delta, reason, coinsName }` beim Laden und bei jedem `CoinsChanged`; Schnappschuss `coins`, `coinsName`, `sellCurrency = "Coins"`; Verkaufs-Meldung `coinsTotal`; `PreviewSell` `currencyName`, `currencyId` | `getSellPrice` ohne Fossilien-Pass |
| `BattleService` | Münzen über `Data.addCoins(player, n, "battle"/"raid")`, nur belohnte Kämpfe; Pet-Rate über `CompanionService.getCoinsPerSecond`; Ergebnis `rewards.coins`, `rewards.luck` (`Luck.luckPerWin` bei Glücks-Sieg, sonst 0) | Event-Faktoren `Economy.coins.eventMultiplier`, `Battle.eventRewardMultipliers.coins` |
| `PlaytimeService` | `isAfk(player): boolean` (live, wartet nie; nicht geladen = AFK); `PlaytimeRewards.milestones` (`AutoOpen` nach 60 Min. `playtime.total`) setzt `unlocks.AutoOpen` von selbst; State `allTimeSeconds`, `milestones = { {id, minutes, label, unlock, status, remaining} }`, `nextMilestoneLabel`, `nextMilestoneIn` | Meldung `milestoneGot`/`autoOpenUnlocked` |
| `DrawService` | `ownsPass("AutoOpen")` gilt auch mit `unlocks.AutoOpen`; `Draw.State.autoOpenUnlocked` | kein echter Gamepass-Besitz |
| `RebirthService` | State `coins`, `coinsText` (nicht in der Signatur: kein Push pro Pet-Gutschrift); Texte `loses` + Münzen, `keeps` + Auto-Ziehen | |
| Client `MenuController/State` | Schlüssel `coins` (Zahl) und `coinsDelta` (`{ coins, delta, reason }`), `State.getCoins() -> (Zahl, Name)`, `State.applyCoins(payload)`; Quelle Remote `Inventory.Coins` und Inventar-Schnappschuss | Münzen-Pille im HUD: UI-Agent |
| `tools/sim` | `luau_values` liest `Economy.coins`; `progression.py` rechnet Münzen (Verkauf, Kampf, Pets), Kampf-Kopplung, Rebirth-Reset; Abschnitt "Münzen und Glück aus Kämpfen" | Begleiter-Texte -> Pets |

# Ergänzungen Welle B: Packs (08.12.2026, Agent B1)

Münzen-Packs Stufe 1–7 (erste Münzen-Senke, Pool je Stufe über mehrere Etappen, keine Etappen-Sperre) und 3
Spezial-Packs gegen Fossilien (Etappe wählbar). Werte und Begründung: `docs/balancing.md` 19, UI-Spec
`docs/systeme/Draw.md` 6, `Config/OPEN_VALUES.md`. Ungetestet in Studio.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Economy` | `PackDef` neu: `currency` (`"Coins"`/`"Fossils"`), `priceCoins` (Münzen-Packs), `priceCurrency` (Fossilien, 0 bei Münzen-Packs), `capMultiplier`, `tier?`, `maxStage?`; IDs `CoinPack1`…`CoinPack7`, `SmallPack`/`BigPack`/`MegaPack` (unverändert); `Economy.packCapRarities = { "Legendary", "Mythic", "Secret" }` | Saison-Pass rechnet über `priceCurrency`: nur Spezial-Packs vergeben |
| `Config/Packs` | `PackInfo` neu `currency`, `price` (in der Pack-Währung), `capMultiplier`, `tier`, `maxStage`; `hasTierPool(pack)`, `getPoolStages(pack)`, `getPoolIds(pack)`, `poolText(pack)`, `currencyName(pack)`, `tierName(pack)`, `getCaps(pack?)`, `rarityProbabilities(totalLuck, pack?) -> (probs, capped)`; `requireStageUnlocked` (false), `currencyNames`, `texts` | Client und Server |
| `DrawService` | Remote `Draw.GetPacks` (Function, 4/s): `portalId?` → Shop-Liste; `DrawService.getPacks(player, portalId?)`; `BuyPack(packId, portalId?)` (portalId nur Spezial-Packs); Kauf über `Data.exchange { add, spendCoins, reason = "pack" }` bzw. `{ add, spend }` | wartet (Glück), Kauf selbst unteilbar |
| | `Result`: `packName`, `packTier`, `packCurrency`; Münzen-Packs `portal = nil`, `stage = nil`; jede Karte `cards[i].portal` (Heim-Welt); Notice `insufficientFunds` mit `values.currency`, `values.currencyId`, `values.price` | Client-Reveal muss `portal = nil` vertragen |
| | `GetOdds(...).packs`: alle 10 Packs, Felder wie `GetPacks` ohne `canAfford`/`locked` | |
| Profil | `stats.packsOpened` (Standard 0) +1 je geöffnetem Pack (gekauft und geschenkt) | für die Bestenliste (B2); ohne Schema-Version (reconcile) |
| `MonetizationService/Odds` | `packList` nur Spezial-Packs (Fossilien), Felder `currency`, `capMultiplier`, `priceCurrency`; Chancen über `Packs.rarityProbabilities` (mit Pack-Deckel) | Robux-Pack-Bündel NICHT gebaut (balancing 19.5) |
| `tools/sim` | `luau_values` liest `packCapRarities`; `progression.py`: `Game.coin_packs`/`fossil_packs`/`pack_pool`, `pack_probabilities`, Annahmen `buy_packs`/`pack_target_share`/`pack_max_per_minute`; Abschnitt "Packs (Welle B)" | |
| Client (UI-Agent) | `Shop.luau` auf `Draw.GetPacks` umstellen, Münzen/Fossilien je Pack (`currency`), zwei Gruppen | `docs/systeme/Draw.md` 6 |

# Ergänzungen Welle B: Bestenlisten und Wochen-Champion (08.12.2026, Agent B2)

9 Bestenlisten (Allzeit + Woche), Wochen-Abschluss über alle Server, Belohnung "Wochen-Champion" (Legendär, Gold)
über das Abhol-Fach. Doku `docs/systeme/Leaderboards.md` (mit UI-Spezifikation), Werte `Config/OPEN_VALUES.md`.
Ungetestet in Studio.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Leaderboards` | `BoardId` neu: `"Wins" \| "RarestDino" \| "Coins" \| "WinRate" \| "Battles" \| "Packs" \| "Collection" \| "Level" \| "Rebirths"`; `BoardDef.weekly` (`"delta"`/`"peak"`/`"rate"`/`"current"`), `BoardDef.format` (`"number"`/`"rarity"`/`"permille"`); Blöcke `rarest`, `winRate`, `statKeys`, `weekly`; Helfer `weekOf(t)`, `weekStart(w)`, `weeklyStoreName(id, w)`, `weekLabel(w)`, `rarestScore(rarity, variant, isHybrid)`, `describeRarest(v)`, `formatPermille(v)`, `formatValue(id, v) -> string?` | Client und Server; `order` hat 9 Einträge |
| `LeaderboardService` | Payload neu: `boards[id].format`, `entries[i].display?`, `weekly = { enabled, week, label, endsAt, rewardPlaces, rewardText, boards, lastWinners? }`, `me[id].display?/weekValue/weekRank/weekDisplay?`; `topCount` 50; `LeaderboardService.getWeeklyValues(player)` | Remote-Namen unverändert (`Leaderboard.GetBoards`, `Leaderboard.Updated`) |
| `LeaderboardService/Weekly` | `Weekly.current()`, `Weekly.store(id, week)`, `Weekly.deliver(player)`, `Weekly.lastRecord()`, `Weekly.start(enabled, onRecord)`; DataStore `DinoLB_WeeklyWinners_v1` (Schlüssel `W<Woche>`), OrderedDataStores `DinoLBW1_<ID>_<Woche>` | nur innerhalb des Dienstes |
| `PlaytimeService` | `addMailboxEntry(profile, entry): boolean` (NUR im `Data.update`-Callback; Dino-Eintrag mit `variant?`, `champion?`), `notify(player, messages?)` (State + Meldungen); Abhol-Fach-Eintrag mit `champion`: eigener Eintrag, Art aus allen Welten, feste Variante, kein Rebirth-Gratis-Dino | Meldung beim Abholen "Wochen-Champion: Name (Legendär, Gold)" |
| Profil | `stats.coinsEarned` (Summe gutgeschriebener Münzen; `ProfileOps.addCoins` und `ProfileOps.exchange` mit `earnCoins` zählen mit), `stats.bestRarityScore` (`Data.setStatMax` durch LeaderboardService); `mailbox[i].variant?`, `mailbox[i].champion?` (Migrations behält beide); `extra.LeaderboardWeek` (Wochen-Eintrag), `extra.WeeklyChampion.got` (Merker `"<Woche>_<ID>" = Woche`) | ohne Schema-Version (reconcile/sanitize) |
| `Data.ProfileChanged` | LeaderboardService rechnet jetzt auch bei `"coins"` und `"stats"` neu (höchstens alle 5 s) | |
| Trophäen | `WeeklyChampion_<ID>_<Woche>` (eine pro Gewinn) | Grenze 500 pro Profil |
| `LobbyService/BoardHall` + `Config/Lobby` | 9 Tafeln in zwei Reihen (`boards.perRow` 5, `compactSize` 10×12, `compactSpacing` 11, `rowGap` 2.2), `accent` für die neuen IDs, Zone `Leaderboards.labelHeight` 40 | Tafel-Attribut `BoardId`, Tag `LobbyBoard` wie bisher |
| Client (UI-Agent) | Menü: Umschalter Allzeit/Woche, Wochen-Kopf (`label`, Countdown `endsAt`, `rewardText`), Vorwochen-Gewinner; Wert `entry.display or Zahl` (Menü und `LobbyController/Boards.luau`) | `docs/systeme/Leaderboards.md`, Abschnitt "UI-Spezifikation" |

# Ergänzungen Welle C: Sicherheit (08.12.2026, Agent C2)

Befunde und Begründung: `docs/systeme/Sicherheit.md` Abschnitt 4d (S13, S14). Ungetestet in Studio.

| Wer | Was | Hinweis |
|---|---|---|
| Profil | `dinos[uid].traded?: boolean` (nur `true` oder fehlt): Dino kam über den Handel (`ProfileOps.applyTrade`); `stats.rewardedBattles` (belohnte Kämpfe, `BattleService`) | ohne Schema-Version (`Migrations.sanitize` räumt `traded` auf) |
| `Config/Leaderboards` | `Leaderboards.battles = { statKey = "rewardedBattles" }`; Texte von `RarestDino`, `WinRate`, `Battles`, `Level` nennen die neuen Regeln | Client zeigt `description` unverändert an |
| `LeaderboardService/Scores` | `ownedBest` ohne getauschte Dinos (Woche "Seltenster Dino"/"Level", `stats.bestRarityScore`); `battleCounts` = (belohnte Siege, belohnte Siege + alle Niederlagen); neu `battlesValue(profile)` für "Meiste Kämpfe" | nur innerhalb des Dienstes |
| `BattleService` | `countLeaderboardBattle(player, rewarded)` nach jedem verbuchten Ergebnis (`countsForRecord`) | lokal, kein neuer Vertrag |

# Ergänzungen Welle D: Rebirth-Traits und Pet-Offline-Einkommen (08.12.2026)

Designer-Entscheid 08.12.2026. Doku `docs/systeme/Traits.md`, `docs/systeme/Companions.md` 5, Werte und Simulation
`docs/balancing.md` 21, Sicherheit `docs/systeme/Sicherheit.md` 4e. Ungetestet in Studio.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Config/Traits` (neu, NICHT in `Config/init`) | `enabled`, `offerSize` (3), `tierWeights`, `tierOrder`, `caps`, `list`, `species`, `ui`, `texts`, `messages`; `getBonuses(traits) -> Bonuses`, `forProfile(profile)`, `fighterBonuses(bonuses, spec, teamSpecs)`, `unitBonuses(bonuses)`, `applyRarityChances(probs, bonuses?)`, `variantMultipliers(bonuses?)`, `discounted(price, discount?)`, `rollOffer(rand, owned, lexicon)` (nur Server), `describe(id, value?)`, `formatValue`, `valueFor(id, stacks)`, `isCapped`, `maxStacks`, `isValidId`, `get`, `tierName`, `tierColor` | direkt laden: `require(Shared.Config.Traits)`. Einzige Stelle für Trait-Wirkungen |
| Profil | `rebirth.traits: {[id]: Stapel}`, `rebirth.pendingTraitOffer: {id}`, `rebirth.traitPicks`; `extra.Pets = { lastSeen, rate }` (Offline-Stempel) | ohne Schema-Version (Migrations säubert; `DataConfig.MaxTraits` 300, `MaxTraitStacks` 999, `MaxTraitOffer` 5) |
| `Data` | `rebirth(player, spec)` mit `spec.traitOffer`, `spec.requireTraitChosen` (Code `traitPending`); `chooseTrait(player, index, expectedId?, maxStacks)`; `setTraitOffer(player, offer, replace?)`; `setPetOfflineStamp(player, time, rate)`; `takePetOfflineStamp(player) -> (ok, code?, lastSeen?, rate?)` | ProfileChanged-Schlüssel neu `"traits"` (Wahl) und `"pets"` (Stempel) |
| `RebirthService` | `chooseTrait(player, index, expectedId?)`; Remote `Rebirth.ChooseTrait` (Func, 2/s); State neu `traitsEnabled`, `traits`, `traitTotal`, `traitOffer`, `traitPending`; `Done` neu `traitPending` | Rebirth gesperrt, solange ein Angebot offen ist |
| `BattleService` / `Engine` | `spec.trait` (pro Dino, `Traits.fighterBonuses`), Unit-Spec `traits` (`comboWindow`, `blockWindow`, `koHealPct`); Belohnung Fossilien × (1 + `fossilsPerWinPct`) bei Sieg, XP × (1 + `xpPct`) | |
| `Battle/Rules` | `blockWindow(impactAt, bonusSeconds?)` (Anteil vor dem Aufprall `Battle.block.bonusShareBefore` 0,75); neu `comboWindowBonus(windowScale, bonusSeconds) -> (windowScale, extraLifetime)` | Client und Server gleich |
| `Battle/Events` | `BlockWarning` Feld 5 = Block-Bonus in Sekunden (Trait), Client: `Hud` über `Rules.blockWindow` | ältere Clients ignorieren das Feld |
| `Config/Variants` | `getProbabilities(multipliers?)`, `pick(rand, multipliers?)` (Faktor höchstens 10) | ohne Argument wie bisher |
| `DrawService` | Seltenheit und Variante mit Trait-Boni (Portal und Packs); Pack-Liste `price` mit Rabatt, neu `priceBase`, `discountPct` | `canAfford` mit Rabatt-Preis |
| `MonetizationService/Odds` | `info.traitBonuses` für Seltenheits-, Pack- und Varianten-Chancen | Chancen-Anzeige zeigt die echten Chancen des Spielers |
| `LabService` | Fusionskosten mit `Traits.discounted(..., fusionDiscount)` (Evaluate und `GetInfo`) | |
| `CompanionService` | Einkommen × (1 + `petCoinsPct`); Offline-Gutschrift beim Laden; `Companion.Income` mit `offline = true`, `perSecond`, `message?` | Stempel beim Verlassen und alle 60 s |
| `Config/Economy` | `coins.petIncome`: `offlineEnabled` (true), `offlineFactor` (1), `offlineMaxSeconds` (3600), `offlineCap` (0 = kein Deckel), `offlineStampSeconds` (60), `offlineNoticeDelaySeconds` (6), `offlineNoticeMinSeconds` (60), `offlineText` | |
| Client | `MenuController/TraitPick.luau` (neu, DisplayOrder 16), `MenuController.showTraitPick()`, `Windows/Rebirth.luau` (Hinweis „Trait wählen“, Panel „Deine Traits“), Meldung „Willkommen zurück! …“ (MenuController) | uiview: `tools/uiview/screens/trait_pick.py`, `rebirth.py` |
| `tools/sim` | `luau_values` liest `Traits`; `progression.py`: Annahmen `traits` (`random`/`best`/`off`), `trait_priority`, CLI `--traits`; Pet-Offline beim Tagesstart; Abschnitt „Rebirth-Traits (Welle D)“ | |

# Ergänzungen Welle E: Regel-Umbau Rebirth, Pets, Spielzeit (08.12.2026, Agent E)

Designer-Entscheide NEUBAU_ENTSCHEIDE.md. Doku `docs/systeme/Rebirth.md` 0 und 5a, `docs/systeme/Companions.md` 5b,
`docs/systeme/PlaytimeRewards.md` 0, `docs/systeme/Traits.md` 6a, `docs/systeme/Inventory.md` (Mehr Platz),
Sicherheit `docs/systeme/Sicherheit.md` 4f, Werte und Simulation `docs/balancing.md` 22. Ungetestet in Studio.
Der Client ist NICHT angepasst (Neubau P1-UI): die UI-Spezifikationen stehen in den System-Dokus.

## Verträge

| Wer | Was | Hinweis |
|---|---|---|
| `Data` / `ProfileOps` | `rebirth(spec)`: Dinos bleiben, Level 1 / XP 0, Münzen 0; `spec.startLuck` (Start-Glück der aktuellen Stufe, zählt zum Deckel); `spec.rarityOf`/`mailboxMax` ignoriert; Ergebnis neu `kept`, `levelReset` (`removed`, `giftsReturned`, `giftsLost` = 0). Neu `addLuckWins(player, wins)` (touch "battle"), `buyInventorySlots(player, { expectedStep, price, slots }) -> (ok, err, step, slots)` (touch "currency", "inventory"; Codes `stale`, `limitReached`, `insufficientFunds`) | `Data.rebirth` meldet "mailbox" nicht mehr |
| Profil | `playtime.day` = Sitzungs-ID (os.time()), neu `playtime.lastSeen`; `extra.Shop.slotUpgrades`, `extra.Shop.luckFills`, `extra.Shop.traitRerolls` (Guthaben); Abhol-Fach-Art `"Coins"` (`amount`) | ohne Schema-Version (Migrations klemmt `lastSeen`) |
| `Config/Luck` | `startLuckFor(r)`, `petLuckCountsForWorlds` (false), `stacking.caps.pets` (2), Eingabe `petLuckPercent` in `compute`, Ausgabe `pets`, `petLuckPercent`; `getEarnedLuck`/`winsToFill` mit Start-Glück | |
| `Config/Rebirth` | `luckBonus = { enabled, startShare 0.1, maxShare 0.5, roundTo 10 }`, `luckFill = { enabled, productKey "RebirthFill" }`; Texte `confirm*`, `skip*`, `progressLabel`, `preview`, Meldungen `buying`, `skip*` | `Rebirth.fill` bleibt die Text-Funktion |
| `Config/Companions` | `petProfiles`, `petProfileByRole`, `petProfileOverrides`, `petProfileHashList`, `petLuck`, `bestWeights`, `texts`; `getPetProfileId`, `getPetValues`, `capPetLuck`, `formatLuckPercent` | |
| `Config/PlaytimeRewards` | neue `rewards` (pro Sitzung), Arten `Coins` (`amount`, `petSeconds`) und `SessionPass`, `big`; `session = { resumeSeconds, maxSeconds }`, `sessionPass = { pool, fallbackAmount }`, `skipAll = { enabled, productKey }`, `allowedBoostPasses` + `AutoOpen`, `milestones = {}` | `dayLengthSeconds` veraltet |
| `Config/Monetization` | Produkte `RebirthFill` (99), `PlaytimeSkipAll` (149), `TraitReroll` (40), alle ID 0; `oddsEffects` `rebirthFill`, `playtimeSkip`, `traitReroll`; `rebirthFill.maxStock` 3, `traitReroll.maxStock` 5, `playtimeSkipAll.refundFossils` 200, `purchaseBusySeconds` 20 | |
| `Config/Draw` | `inventory.slotUpgrade = { enabled, slotsPerStep 25, prices {40 … 2500} }`, `getSlotUpgrade(bought)`, `getBoughtSlots(bought)`, Texte `slots*` | |
| `Config/Traits` | `reroll = { enabled, productKey "TraitReroll", useStored }`, Texte `levelText`, `levelUpText`, `reroll*`, Meldungen `rerolled`, `rerollDisabled` | |
| `RebirthService` | `canFill(player) -> (bool, code)`, `fillLuck(player, useCredit?)`, `rerollTraitOffer(player, useCredit?)` (beide warten nie, Kauf-Gutschrift); Remotes `Rebirth.Skip`, `Rebirth.RerollTraits` (Func, 1/s); State neu `startLuck*`, `nextStartLuck*`, `preview`, `progress`, `confirm`, `skip`, `traitReroll`, `coins*`; `Done` neu `keptDinos`, `levelReset`, `startLuck*`; Sperre `buying` | `Rebirth.md` 5a |
| `MonetizationService` | `grantSessionPass(player, pool) -> (key?, code?)` (`alreadyActive`, `noneLeft`, `notReady`), `getSessionPass(player)`, `isPurchasing(player)`, `requestPurchase(player, key)` (öffentlich, gleiche Antwort wie das Remote); `ownsPass`/`hasPassEffect` kennen den Sitzungs-Pass; Status `sessionActive`, `sessionText`; Grants `rebirthFill`, `playtimeSkipAll`, `traitReroll` | Sitzungs-Pass nur im Arbeitsspeicher |
| `CompanionService` | `getPetLuckPercent(player)`, `getRebirthPreview(player)`; Remote `Companion.EquipBest(mode?)` → `(ok, code "done"/"same"/Fehler, text)`; State neu `luckPercent`, `luckText`, `luckMaxPercent`, `petLuck`, `petProfiles`, `equipBestLabel` | |
| `DrawService` | Pet-Glück in `buildBreakdown` (`Luck.compute.petLuckPercent`), Aufschlüsselung neu `pets`, `petsText`, `petLuckPercent` (auch in der Kennung); `ownsPass("AutoOpen")` auch mit aktivem `Boost_AutoOpen`; `Draw.State.autoOpenBoostExpiresAt`; Glück neu bei ProfileChanged "dinos"; Pack-Kauf markiert die Zieh-Aktivität sofort | |
| `PlaytimeService` | Sitzung statt Tag (`ensureSession` beim Laden), `canSkipAll(player)`, `skipAll(player)` (wartet nie); Remote `Playtime.SkipAll` (Func, 1/s); State neu `sessionId`, `resumeSeconds`, `title`, `allDoneText`, `skipAll`, `sessionPass`, je Stufe `big`, `statusText`, `remaining`; `dayEndsIn` entfällt | keine Gratis-Dinos mehr für den Rebirth |
| `InventoryService` | Remote `Inventory.BuySlots` (Func, 1/s) → `{ ok, code, message, slots?, slotUpgrade }`; Inventar-Schnappschuss neu `slotUpgrade = { enabled, bought, maxSteps, nextPrice?, nextSlots, boughtSlots, currency, currencyName, canAfford, maxed, title, buttonText }` | |
| `tools/sim` | `luau_values` liest Pet-Profile/-Glück, Start-Glück, Sitzungs-Pass, Glück-Deckel; `progression.py` Annahmen `keep_dinos`, `return_gifts` false, Tabellen „Welle E" (`--write-doc`) | |
