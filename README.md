# DinoKartenspiel

Roblox-Sammelkartenspiel mit Dinos (Karten ziehen, leveln, Hybride, Kämpfe im Team aus 3 Dinos).
Code in Luau, Sync mit Rojo. Alle Spieltexte sind auf Deutsch. Design: `docs/KI-Prompt_Dino-Spiel.md`.

## Aufbau

| Ordner | Landet in Roblox Studio | Inhalt |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | ModuleScripts für Client und Server |
| `src/server` | `ServerScriptService.Server` | Server-Code, Einstieg `Main.server.luau` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | Client-Code, Einstieg `Main.client.luau` |

- `src/shared/Config/` – **alle** Spielwerte (Chancen, Glück, Preise, XP, Dino-/Hybrid-Listen).
  Andere Module lesen ihre Werte nur von hier: `require(ReplicatedStorage.Shared.Config)`.
  Offene Standardwerte stehen in `src/shared/Config/OPEN_VALUES.md`.
- `src/server/Services/` – ModuleScripts mit `:Init()` / `:Start()`, werden von `Main.server.luau` geladen.
- `src/client/Controllers/` – dasselbe für den Client (`Main.client.luau`).
- `docs/` – Design und Konventionen (`AGENTEN_KONTEXT.md` zuerst lesen).

Dateiendungen: `Name.luau` = ModuleScript, `Name.server.luau` = Script, `Name.client.luau` = LocalScript,
Ordner mit `init.luau` = ModuleScript mit Kindern.

## Mit Rojo in Roblox Studio syncen

1. Rojo einmalig installieren: Rokit (`rokit install` liest `rokit.toml`) oder direkt Rojo + das
   Rojo-Plugin für Studio.
2. Im Projektordner: `rojo serve`
3. In Roblox Studio ein leeres Place öffnen, im Plugin-Tab **Rojo** -> **Connect**.
4. Änderungen an den Dateien erscheinen live in Studio. Studio-Änderungen werden nicht zurückgeschrieben:
   Code nur in den Dateien ändern.

Eine Place-Datei bauen: `rojo build -o DinoKartenspiel.rbxlx`
