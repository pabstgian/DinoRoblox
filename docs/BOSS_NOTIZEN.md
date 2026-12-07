# Notizen des Teamleiters: Punkte für spätere Agenten

| Punkt | Quelle | Für Agent |
|---|---|---|
| Seltenheits-Chancen: Prompt-Werte (1/2, 1/8, …) ergeben nur ~65 %. Umgesetzt: alle Stufen ausser Common exakt 1/N, Common = Rest (~84,5 %). Alternative wäre Normalisierung. | Agent 1, `Config/Luck.luau` | 15, 36 |
| ~~Fantasy-Dinos (Mythisch/Secret, 11 Stück) sind noch nicht in den Portal-Pools.~~ Erledigt: Fantasy-Dinos entfernt (07.12.2026), Code-Reste in Fehler-Runde C gelöscht (`docs/ABGLEICH.md` V4). | Agent 2 | 15 |
| Matchmaking-Formel in `Config/Matchmaking.luau` (additiv) passt nicht zur Level-Skalierung; besser `Data/Balance.luau` → `strengthValue`. | Agent 2 | 24, 36 |
| Empfohlene Schadensformel A²/(A+D); Kampfdauer-Modell beruht darauf. | Agent 2, `docs/balancing.md` | 16 |
| Freundeskampf gibt standardmässig keine Belohnung (Schutz gegen Win-Trading). | Agent 1 | 16, 24 |
| Varianten geben kleinen Wertebonus (2–12 %), auf 0 setzbar. Prompt sagt nur Optik – vom Designer bestätigen lassen. | Agent 2 | 36, Designer |
| Spielstand-API: `require(ServerScriptService.Server.Data)`, Referenz in `docs/speichern.md`. Daten nur über die API ändern, nie die Tabelle aus `getProfile` direkt. | Agent 4 | alle System-Agenten |
| Nach seltenen Zügen `task.spawn(Data.saveNow, player)` (nicht bei jedem Zug – Budget). | Agent 4 | 15 |
| Robux-Käufe über `Data.processReceipt(player, purchaseId, grant)` (idempotent). | Agent 4 | 20 |
| Handel über `Data.executeTrade`; Spieler im Kampf nicht handeln lassen. | Agent 4 | 17 |
| Der Data-Dienst startet erst beim ersten `require`; ein Service muss ihn früh laden. | Agent 4 | 15/16 bzw. wer zuerst startet |
| `getProfile` liefert die echte Tabelle – im Sicherheits-Review prüfen, ob irgendwo direkt geschrieben wird. | Agent 4 | 35 |
| Die Fantasy-Dinos brauchen Modelle (Basis-Dino + Zusatzblöcke) – im Paket des jeweiligen Basis-Dinos. | Agent 2 | 5–14 ✅ erledigt |
| Modell-Bibliothek: Merkmalsfunktionen (`spike`, `sail`, `back_plates`, `beam` …) haben keinen `material`-Parameter; Pakete setzen `part.material = "Neon"` nachträglich. | Pakete 5–14 | Hybride 29–33 |
| `wings()` ist eine flache Platte (kein Knick); `armor_plates`/`scutes` liegen auf Kasten-Segmenten teils im Körper; `feathers(region="legs")` schwebt; `leg()` kann keine Spreizbeine. Pakete haben das mit `extras` gelöst – Hybride müssen diese Extras aus den Eltern-Dateien mitnehmen. | Pakete 5–14 | 29–33, 34 |
| `from lib import *` exportiert `mmul`, `math` nicht; `--view front` zeigt die Seite, `--view right` die Front. | Pakete 5–14 | Bibliothek-Pflege |
| Mehrere Modelle liegen nahe 250 Teilen (Mosasaurus 245, Shonisaurus 248, Acrocanthosaurus 248, Guanlong 249 …). Hybride daraus müssen Details weglassen. | Pakete 5–14 | 29–33 |
| Psittacosaurus hat Bauplan `Ceratopsian`, läuft aber zweibeinig (Vorderbeine als kleine Ärmchen mit Front-Gelenken). | Agent 8 | 34 |
| Neon, Glass, Metal und die CornerWedge-Zahnspitzen sind nur in Forma-Vorschau gesehen, nicht in Studio. | Agent 3 | Studio-Test |
