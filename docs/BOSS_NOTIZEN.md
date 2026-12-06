# Notizen des Teamleiters: Punkte für spätere Agenten

| Punkt | Quelle | Für Agent |
|---|---|---|
| Seltenheits-Chancen: Prompt-Werte (1/2, 1/8, …) ergeben nur ~65 %. Umgesetzt: alle Stufen ausser Common exakt 1/N, Common = Rest (~84,5 %). Alternative wäre Normalisierung. | Agent 1, `Config/Luck.luau` | 15, 36 |
| Fantasy-Dinos (Mythisch/Secret, 11 Stück) sind noch nicht in den Portal-Pools. Pool über `Data.getFantasyPool(portal, rarity)`. | Agent 2, `Data/FantasyDinos.luau` | 15 |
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
| Die Fantasy-Dinos brauchen Modelle (Basis-Dino + Zusatzblöcke) – im Paket des jeweiligen Basis-Dinos. | Agent 2 | 5–14 |
