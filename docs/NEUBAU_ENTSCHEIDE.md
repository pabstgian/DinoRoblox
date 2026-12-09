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
| Zeitalter | zurück nach Trias (Teleport zum Trias-Spawn, siehe "Map: Main Lobby mit Riesen-Arena") |
| Lexikon, Trophäen, Gamepässe, Käufe | bleiben |

- Ein Druck auf "Rebirth" öffnet zuerst die Bestätigung "BIST DU SICHER?". Sie listet, was verloren geht und was
  bleibt.
- Im Kampf, im Handel und während des Ziehens ist der Rebirth gesperrt.

## Map (überholt)
Der frühere Entscheid (4 Ebenen hintereinander mit je 3 Zonen I/II/III, Glückswand zwischen den Zeitaltern,
Glückssperren zwischen den Zonen) gilt nicht mehr. Er ist ersetzt durch den Abschnitt "Map: Main Lobby mit
Riesen-Arena" unten.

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
| 30 min | Triple Open 30 Minuten gratis (Entscheid Nutzer 09.12.2026, statt Auto Open) |
| 60 min (grosses Feld, "OP") | zufälliger Gamepass, den man noch nicht hat, bis zum Verlassen des Servers |

Die Zeit misst der Server.

## Standardwerte, die die Hauptsitzung gesetzt hat (änderbar)
- **Bestenlisten:** Alle 9 Listen bleiben. Der Auftrag nennt nur 3 Tafeln, das ist veraltet.
- **Agenten-Modelle:** wie im Auftrag (opus, sonnet, fable).
- **`/teamagent`:** Das Skill gibt es nicht. Die Hauptsitzung verteilt die Arbeit direkt an Agenten.
- **Altes UI und alte Map:** Sie werden nach `Alt/` kopiert, ausserhalb von Rojo. Das Spiel bleibt so lauffähig,
  bis die neuen Teile die alten ersetzen. Git hat die alte Fassung zusätzlich.
- **Alt-Snapshot (erledigt):** `Alt/` (lokal, gitignored) + git tag `alt-ui-map` auf b97f58c. Enthaelt src/client/UI, src/client/Controllers, LobbyService, Config/Lobby.luau, tools/uiview, tools/lobbyview.

## Map: Main Lobby mit Riesen-Arena (08.12.2026, ersetzt "Map")

Auftrag: `referenzen/Map-Lobby-Arena_Prompt.md`, Vorlage: `13_Main-Lobby-Arena.png`. Technik und Masse stehen in
`docs/systeme/Map.md`. Gebaut ist Stufe A (graue Klötze). `Map.enabled` bleibt `false`.

### Map-Polish 09.12.2026: Lobby grösser, 3×-Regel fällt weg (Entscheid des Nutzers)
- Die Regel "Arena mindestens 3× Platz-Fläche" **fällt weg**. Der Lobby-Platz wächst von 240 × 160 auf **320 × 210**.
  Die Arena bleibt 400 × 310. Das Verhältnis ist jetzt 1,83 (Referenzbild etwa 1,7). `tools/mapview` zeigt es weiter
  an, meldet es aber nicht mehr als Fehler.
- Die Glaswand bleibt die Vorderkante und bleibt 180 breit (Abschrägung der Vorder-Ecken 70 statt 30). Die Arena
  behält ihre Form und rückt 25 nach Süden (Mitte z 262).
- **Fusions-Maschine** steht in der Nordost-Ecke neben Tribüne und Eier-Shop, schräg zur Platz-Mitte gedreht. Die
  **Bestenlisten** stehen als Gegenstück in der Nordwest-Ecke. Die Handels-Ecke steht an der Südwest-Abschrägung.
- **Zeitalter-Portal neu** (nach Skizze des Nutzers): 3 gebogene Rippen laufen von einer Spitze (52 hoch) zum Boden,
  120° versetzt, auf einem runden Sockel. In der Mitte schwebt das Portal als leuchtende Kugel (Durchmesser 24). Die
  Verträge bleiben: `Plane` ist jetzt die Kugel, Kugeln `LobbySwirl`, `LockVisual`, `LockDim`, Prompt
  `LobbyAction = "AgeTravel"`, Zonen-Attribut `TargetAge`. Gesperrt: rote Energie-Hülle um die Kugel und ein niedriges
  Schild "Gesperrt", das die Kugel nicht verdeckt. Farben je Zeitalter aus dem Theme (`portal`, `portalGlow`).
- Keine neue Deko: Laternen, Pflanzkübel und Bänke sind nur neu verteilt. Das Park-Portal bleibt, wie es ist.

### Eier-Tribüne statt Eier-Shop, VIP-Loge entfällt (09.12.2026)
- Die **VIP-Loge der neuen Map entfällt**: keine Station `VipLounge`, kein Stations-Bau, keine VIP-Marker,
  `MapService/Vip.luau` ist gelöscht. Die VIP-Gamepass-Vorteile ausserhalb der Map und die alte Lobby bleiben.
- Statt der Eier-Shop-Tribüne steht eine grosse **Eier-Tribüne**: 4 Stufen wie in einem Amphitheater (unten Trias,
  dann Jura, Kreide, Eiszeit), nach oben breiter, zur Platz-Mitte gekrümmt, über 2 Treppen-Gänge begehbar. Sie wächst
  nach Norden (hinten 205 breit, oben 32 hoch). Fusion und Bestenlisten bleiben stehen, der Spawn steht davor.
- Je Stufe 7 Eier aus `Config/Eggs.luau` (4 Münzen, 2 Fossil, 1 Spezial in der Mitte), alle 28 ab Spielstart in
  jeder Zeitalter-Kopie sichtbar. Jedes Ei ist ein Platzhalter aus Roblox-Teilen: runde Scheibe mit Rand in der
  Ei-Zweitfarbe, Nest, Ei. Die Scheiben werden nach oben grösser (Durchmesser 9 / 10 / 11 / 12, Spezial × 1,2 mit
  Goldrahmen und Schild "SPECIAL"). Ein fertiges Modell je Ei ersetzt später das Model `EggDisplay_<EggId>`.
- Gesperrte Eier sind pro Spieler dunkel mit Schloss und "Locked". Das schaltet der Client nach dem Spieler-Attribut
  `UnlockedEggs` (`Eggs.isUnlocked`). Ohne das Attribut ist alles gesperrt.
- Kauf-Punkt je Ei (`EggBuyPrompt`, `LobbyAction = "EggBuy"`, `PackId = EggId`). Die Zone `Shop` bleibt; ihr Prompt
  steht am Fuss der Tribüne. Masse und Teile: `docs/systeme/Map.md`, Abschnitt "Stufe B: Lobby".

### Vier Zeitalter = vier Kopien eines Bauplans
- Trias, Jura, Kreide und Eiszeit sind je **dieselbe** Lobby mit Riesen-Arena und Kulisse: gleiche Stationen, gleiche
  Masse. Nur das Theme unterscheidet sich:
  - Trias rötlich-trocken
  - Jura sattgrün
  - Kreide warm-vulkanisch
  - Eiszeit weiss-blau
- Die Kopien liegen weit auseinander. Der Nullpunkt je Zeitalter ist ein Config-Wert (`Map.ages[i].origin`), heute
  4000 Studs Abstand in -Z.
- Ebenen, Gang und Zonen I/II/III gibt es nicht mehr. Das Spiel kennt in der Map nur noch 4 Orte statt 12 Etappen.

### Keine Glückswände, Portal mit Sperr-Haken
- Es gibt **keine Glückswände** und keine Glückssperren mehr. `Regions/LuckWalls.luau` ist gelöscht.
- Das Zeitalter-Portal in der Mitte der Lobby führt in die Lobby des nächsten Zeitalters. Ob ein Spieler darf,
  entscheidet allein die Spiellogik über einen Haken:
  `MapService.setAgeGate(function(player, fromAge, toAge) return ok, hinweis end)`.
- Ohne Haken ist das Portal gesperrt (`Map.agePortal.openWithoutGate = false`). Das Portal im letzten Zeitalter
  (Eiszeit) ist dauerhaft zu.
- Gesperrt ist sichtbar: Eine rote Barriere steht vor dem Strudel, dazu das Schild "Gesperrt" (Platzhalter). Wer es
  trotzdem versucht, bekommt einen Hinweis. Der Server versetzt ihn nicht.
- Freigaben setzt die Spiellogik und ruft danach `MapService.refreshAgeGate(player)`. Das Spieler-Attribut `NextAgeOpen`
  zeigt dem Client, ob das Portal offen ist (Stufe B blendet die Barriere pro Spieler aus).

### Rebirth = Teleport nach Trias
- Der Rebirth-Knopf setzt wie bisher zurück und ruft dann `MapService.teleportToAge(player, "Trias")`.
- Jedes Zeitalter hat einen eigenen Spawn:
  - Trias: `LobbySpawn`
  - die anderen: `AgeSpawn_<Zeitalter>`
  - alle tragen den Tag `AgeSpawn` und das Attribut `Age`
- Das Spieler-Attribut `Age` und `RespawnLocation` folgen dem Zeitalter. Wer stirbt, spawnt im aktuellen Zeitalter.

### Die 4 offenen Fragen aus dem Auftrag
1. **Zeitalter-Portal:** Es führt immer ins nächste Zeitalter, nie zurück. Zurück geht es nur mit dem Rebirth (nach
   Trias). Ein Rück-Portal oder eine Zeitalter-Wahl kann später dazukommen, ohne die Map zu ändern (`teleportToAge`).
2. **Kampfplätze:** Jeder Kampf läuft client-seitig in der Arena des Zeitalters, in dem der Spieler steht. Es gibt
   kein Schlangestehen, weil jeder seine eigene lokale Kopie sieht. In der Lobby läuft auf der Arena ein Haupt-Kampf
   zum Zuschauen. Vorschlag: der Kampf mit dem höchsten Einsatz auf dem Server.
   - Die Kämpfe ziehen in Stufe A **nicht** um. Sie laufen weiter bei (0, 900, 9000).
   - Die Arena ist nur als Ort (`Map.getArenaOrigin(Zeitalter)`, Marker `ArenaCenter`, `FighterA`, `FighterB`) und
     Schalter (`Map.arena.useForBattles = false`) vorbereitet.
3. **Zuschauen:** Man schaut nur durch die Glaswand und von den Bänken davor zu. Spieler betreten die Arena nie.
   Die Arena-Mauer ist 100 Studs hoch, also höher als ein Riesen-Dino mit 25 m. Der Arena-Boden liegt 40 Studs tiefer,
   damit man von den Bänken die Mitte sieht.
4. **Wiederholungen:** Sie starten am Kampf-Terminal vor der Glaswand (Zone `Battle`, BattleUI-Tab "Wiederholungen")
   und laufen client-seitig in derselben Arena ab. Andere Spieler sehen sie nicht.

### Vorschlag Arena-Typen
Es bleibt eine Arena, nur der Boden wechselt je Kampf. Die Daten stehen in `Map.arena.types` und werden in Stufe B
gebaut.
- **Land:** Sand, so wie gebaut.
- **Wasser:** Zwei flache Becken fluten.
- **Luft:** Felsinseln schweben, die Kamera steht höher.

### Spiellogik, die umgestellt werden muss (nicht in Stufe A)
Die Spiellogik zählt noch 12 Etappen (Trias_1 bis Eiszeit_3). Vorschlag: auf 4 Zeitalter umstellen. Je Zeitalter
gilt eine Glücks-Schwelle (die bisherige Schwelle von `<Zeitalter>_1`). Der Haken lautet dann:

```lua
MapService.setAgeGate(function(player, _from, toAge)
	local profile = Data.getProfile(player)
	return profile ~= nil and Worlds.isUnlocked(Worlds.unlockedInProfile(profile), toAge), nil
end)
```

Bis zur Umstellung reicht als Übergang die Schwelle der ersten alten Etappe:
`Worlds.isUnlocked(Worlds.unlockedInProfile(profile), toAge .. "_1")`. `RebirthService` setzt die Freischaltung (Zeile
408) und ruft danach `MapService.refreshAgeGate(player)`.

| Stelle | Heute | Umstellen auf |
|---|---|---|
| `Config/Worlds.luau` | 12 Etappen, `startStage = "Trias_1"`, `getThreshold(id, rebirths)` | 4 Zeitalter mit je einer Schwelle, `startStage = "Trias"` |
| `Config/Packs.luau` (`defaultPortals`, `getPoolStages`), `DrawService` | Zieh-Pools je Etappe | Pools je Zeitalter. Das Ei im Shop zieht aus dem Zeitalter des Spielers (`Age`) |
| `DrawUIController` | Zonen `Portal_<id>`, `open(portalId)` | Öffnen über die Eier (`PackId`) und das Zeitalter |
| `LobbyController` (init, `PortalLocks`), `UI/WorldLock.luau` | Attribut `WorldsUnlocked`, Schlösser an 12 Portalen | Barriere am Zeitalter-Portal über `NextAgeOpen` |
| `LobbyController` | kennt die Zone `AgePortal` nicht und zeigt den Hinweis "noch nicht verfügbar" | Zone `AgePortal` still lassen. Die Reise macht der Server (`LobbyAction = "AgeTravel"`) |
| `RebirthService` (Zeilen 408, 596, 642, 1078, 1170) | Zurück auf `Worlds.startStage` | dazu `MapService.teleportToAge(player, "Trias")` und `refreshAgeGate` |
| `PlaytimeService` Zeile 484 | `{ Worlds.startStage }` | Zeitalter-ID |
| `TutorialController`, `Config/Tutorial.luau` | Wegweiser zu den alten Zonen und Portalen | neue Stationen, Zeitalter-Portal |
| `MenuController` (`Windows/Rebirth.luau`, `Hud.luau`) | Anzeige "Zone" und Etappen-Name | Anzeige Zeitalter |
| `LobbyService`, `Config/Lobby.luau` | bauen die alte Lobby | abschalten, wenn die neue Map live geht |
| `Config/Portals.luau`, `Types/Profile.luau`, `Data/ProfileOps.luau` | Etappen-IDs im Profil | Zeitalter-IDs. Für alte Profile braucht es eine Migration `<Zeitalter>_n` zu `<Zeitalter>` |
| `ParkService`, Meteor (`MonetizationService/Boosts.luau`), `ShopFxController` | erwarten `LobbySpawn` | funktionieren (Trias). Der Rückweg aus dem Park sollte in das Zeitalter des Spielers führen (`MapService.getSpawn(MapService.getAgeOf(player))`) |

**Glückswände woanders?** Nur die Map hat sie gebaut. Ausserhalb der Map nutzt kein Code eine Glückswand. Die
**Schwellen** (`Worlds.getThreshold`) nutzen aber weiter `RebirthService`, `DrawService`, `UI/WorldLock.luau` und das
Rebirth-Fenster. Sie bleiben als Bedingung für das Portal.

## Eier statt Packs (Entscheide des Nutzers 09.12.2026)

Vorschlag mit Liste aller Dinos je Ei freigegeben. Daten: `src/shared/Config/Eggs.luau` (Quelle der Wahrheit).
Ersetzt die 10 Packs (7 Münzen-Packs, 3 Fossil-Packs) und das Gratis-Ziehen am Portal.

### Eier
- 4 Zeitalter × 7 Eier = 28 Eier auf der Eier-Tribüne. Ab Spielstart sind alle sichtbar, gesperrte zeigen "Locked".
- Je Zeitalter: Platz 1–4 Münzen-Eier, 5–6 Fossil-Eier, 7 Spezial-Ei (Fossilien, goldener Rahmen, Schild "SPECIAL").
- **1 Ei = 1 Dino.** Triple Open = 3 Eier auf einmal, Auto Open = dasselbe Ei immer wieder kaufen, Fast Open = kürzere
  Wartezeit.
- **Kein Gratis-Ziehen mehr.** Alle Eier kosten. Neue Spieler starten mit 300 Münzen (`Eggs.startCoins`). Jedes Ei
  zählt als Glücks-Zug.
- Dinos je Standard-Ei: Trias 3, Jura 4 (Jura_4: 5), Kreide 8, 9, 8, 9, 9, 6, Eiszeit 4, 4, 5, 5, 5, 5. Zusammen
  120 Arten, keine doppelt. Zuerst waren es 100 (Kreide je 5). Nachtrag 09.12.2026: Der Nutzer hat entschieden,
  auch die 20 übrigen Arten (Barosaurus und 19 aus der Kreide) in die Eier zu verteilen.
  Langweilige Dinos liegen in günstigen Eiern, krasse in teuren. Jedes Ei hat einen Top-Dino: Münzen-Ei 1–2
  Legendär, sonst Mythisch.
- Umzüge: Dilophosaurus, Dimorphodon, Ichthyosaurus, Scelidosaurus (frühes Jura) nach Trias. Edmontosaurus,
  Pachyrhinosaurus, Troodon, Yutyrannus, Cryolophosaurus, Elasmosaurus (Kälte-Funde) nach Eiszeit, weil die Eiszeit
  nur 23 eigene Tiere hat. Jede der 124 Arten liegt in einem Ei, `Eggs.retiredDinos` ist leer. Hybride gibt es nur
  aus der Fusion, nie aus Eiern.

### Seltenheiten
- In den Eiern ziehen Gewöhnlich, Selten, Episch, Legendär und Mythisch. Ungewöhnlich zieht nie mehr. Die ID bleibt
  wegen alter Spielstände und Hybride.
- **Secret gibt es nur im Spezial-Ei.** Die 4 Secret-Arten sind Shonisaurus, Brachiosaurus, T-Rex und Megalodon. Es
  gibt sie nur dort. Zusammen 124 Arten: 120 in den Standard-Eiern und 4 Secret.
- Jede Art hat die Seltenheit ihres Platzes im Ei (`Eggs.rarityPlan`). Die Werte passen sich der Seltenheit an.
- **Gilt auch für Dinos, die Spieler schon haben** (Entscheid des Nutzers 09.12.2026). Spielstände speichern nur Art
  und Variante, die Seltenheit kommt immer aus der Art. Damit ändern sich bei alten Dinos auch Verkaufspreis,
  Pet-Einkommen, Grösse und Kampfwerte (Beispiele: Coelophysis Ungewöhnlich → Episch, Daspletosaurus Ungewöhnlich →
  Legendär, Euoplocephalus Ungewöhnlich → Gewöhnlich). Keine Umwandlung der Spielstände nötig.
- Ziehen: Seltenheit mit eigenem Glück × Glück-Faktor des Eis. Fehlt sie im Ei, gilt die nächste darunter, sonst
  die nächste darüber. Fossil-Eier liefern so mindestens Selten, das Spezial-Ei mindestens Legendär.
- Spezial-Ei: Varianten öfter (Gold und Shiny ×3, Rainbow, Shadow, Neon und Galaxy ×5).

### Freischalten: Trainer und Boss
- Je Zeitalter 3 Trainer und 1 Boss (PvE in der Arena, feste Teams).
  - Ankunft im Zeitalter: Ei 1.
  - Trainer 1: Ei 2.
  - Trainer 2: Ei 3 und Fossil-Ei 5.
  - Trainer 3: Ei 4 und Fossil-Ei 6.
  - Boss: Spezial-Ei und Portal ins nächste Zeitalter.
- Der Boss ersetzt die Glücks-Schwellen am Portal (`MapService.setAgeGate`). Eier früherer Zeitalter bleiben kaufbar.
- Trainer gab es vorher nicht. Die Boss-Raids (Mehrspieler) bleiben unabhängig davon.

### Rebirth
- Trainer- und Boss-Siege und die Eier fallen beim Rebirth zurück. Jeder Durchgang startet neu in Trias.
- Trainer werden mit Rebirths **nicht** stärker.
- Rebirth ist in jedem Zeitalter möglich, schon in Trias. Die Bedingungen bleiben wie heute: Glück-Deckel und
  Fossilien-Preis. Einen Boss braucht es nicht.
