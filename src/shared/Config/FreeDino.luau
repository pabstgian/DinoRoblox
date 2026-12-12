--!strict
--[[
	FreeDino.luau – Gratis-Limited-Dino (10.12.2026).

	Jeder Spieler kann EINMAL einen Limited-Dino gratis abholen, sobald er Welt `ageGoal` erreicht hat
	(Eggs.highestOpenAge, Standard 4 = Eiszeit) ODER `rebirthGoal` Rebirths gemacht hat.

	Server: Services/FreeDinoService (Remotes FreeDino.GetState / Claim / State, merkt in profile.extra.FreeDino).
	Client: Controllers/FreeDinoController (Knopf rechts im HUD + Regenbogen-Fenster).
]]

local FreeDino = {}

--- Aus/ein (false: kein Knopf, Abholen abgelehnt).
FreeDino.enabled = true
--- Dino und Variante (Shared.Data / Config/Variants).
FreeDino.dinoId = "Giganotosaurus"
FreeDino.variant = "Shadow"
FreeDino.level = 1
--- Bedingungen (eine reicht): Welt-Nummer (1 Trias … 4 Eiszeit) oder Anzahl Rebirths.
FreeDino.ageGoal = 4
FreeDino.rebirthGoal = 1

FreeDino.texts = {
	title = "Gratis Dino",
	headline = "Dein Dino wartet auf dich!",
	limited = "LIMITED",
	requirement = "Erreiche Welt 4 (Eiszeit) oder mach 1 Rebirth",
	worldProgress = "Welt {value}/{max}",
	rebirthProgress = "Rebirth {value}/{max}",
	claim = "KOSTENLOS",
	claimed = "Abgeholt",
	locked = "Noch gesperrt",
	hudButton = "GRATIS",
	done = "{name} gehört jetzt dir!",
	notYet = "Erreiche zuerst Welt 4 oder mach 1 Rebirth.",
	alreadyClaimed = "Diesen Dino hast du schon abgeholt.",
	inventoryFull = "Dein Inventar ist voll. Mach zuerst Platz.",
	failed = "Das hat nicht geklappt. Versuch es gleich noch einmal.",
}

return FreeDino
