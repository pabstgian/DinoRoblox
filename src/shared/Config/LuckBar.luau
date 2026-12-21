--!strict
--[[
	Config/LuckBar.luau – Glücksbalken (Pity-Balken), 18.12.2026 (Wunsch des Nutzers).

	Regel (vom Nutzer gutgeheissen):
	- Jedes geöffnete Ei füllt den Balken (Punkte unten). Gekaufte, geschenkte, Pass- und Hybrid-Eier zählen gleich.
	- Ist der Balken voll, ist der NÄCHSTE Dino garantiert mindestens Mythisch. Danach steht er wieder auf 0.
	- Ein Dino, der ohnehin Mythisch oder besser ist (auch Secret), setzt den Balken ebenfalls auf 0.
	- Secret wird NIE garantiert (bleibt reines Glück).
	Server: ServerScriptService.Server.Services.LuckBarService. HUD: Client.Controllers.LuckBarController.

	19.12.2026 (Wunsch des Nutzers): voll schon bei 50 statt 300. Gespeicherte Stände über 50 gelten als voll.
	Vorher (18.12.2026, Entscheid des Nutzers: "300 Eier ist gut"): voll bei 300, 1 Punkt je Ei, Spezial-/Secret-Ei 3 Punkte.
	Grund: Mythisch kommt in den Eiern ab Platz 3 von selbst etwa alle 70–200 Eier. Bei 500 würde der Balken dort
	fast nie voll; bei 300 hilft er in den frühen Eiern (Platz 1–3) spürbar und ist später ein Sicherheitsnetz.
]]

local LuckBar = {
	--- Punkte bis "voll".
	max = 50,
	--- Punkte je geöffnetem Ei (Standard).
	pointsPerEgg = 1,
	--- Punkte je Ei nach Ei-Art (Config.Eggs egg.kind). Fehlt die Art, gilt pointsPerEgg.
	pointsByKind = {
		Special = 3,
		Secret = 3,
	} :: { [string]: number },
	--- Garantierte Mindest-Seltenheit, wenn der Balken voll ist.
	guaranteedRarity = "Mythic",
	--- Seltenheiten, die den Balken auf 0 setzen, wenn sie ohnehin kommen.
	resetRarities = { Mythic = true, Secret = true } :: { [string]: boolean },

	--- HUD-Texte
	texts = {
		label = "Luck",
		suffix = "Mythic guaranteed",
		full = "Next egg: Mythic guaranteed!",
		tooltip = "Luck bar: Every egg fills it. When it is full, your next dino is at least Mythic. Then it starts at 0 again.",
	},
}

return LuckBar
