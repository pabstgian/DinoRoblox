--!strict
--[[
	FreeDino.luau – Gratis-Limited-Dino (10.12.2026).

	Jeder Spieler kann EINMAL einen Limited-Dino gratis abholen, sobald er `rebirthGoal` Rebirths gemacht ODER Welt
	`ageGoal` erreicht hat (Eggs.highestOpenAge). nil = diese Bedingung gibt es nicht.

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
--- Bedingung. 20.12.2026 Wunsch des Nutzers: nur 2 Rebirths, die Welt zählt nicht mehr (vorher Welt 5, die es noch
--- nicht gibt; davor Welt 4 oder 1 Rebirth). Wer das Ziel ändert, passt auch `requirement` und `notYet` an.
FreeDino.ageGoal = nil :: number?
FreeDino.rebirthGoal = 2 :: number?

FreeDino.texts = {
	title = "Free Dino",
	headline = "Your dino is waiting for you!",
	limited = "LIMITED",
	--- 22.12.2026 (Wunsch des Nutzers): er wächst mit wie die Weihnachts-Dinos und bleibt beim Rebirth (Config/Eggs.growAge)
	grow = "GROWS WITH YOU!",
	growSmall = "Stronger in every new world!",
	requirement = "Do 2 rebirths",
	worldProgress = "World {value}/{max}",
	rebirthProgress = "Rebirth {value}/{max}",
	claim = "CLAIM FREE",
	claimed = "Claimed",
	locked = "Still locked",
	hudButton = "FREE",
	done = "{name} is now yours!",
	notYet = "Do 2 rebirths first.",
	alreadyClaimed = "You already claimed this dino.",
	inventoryFull = "Your inventory is full. Make space first.",
	failed = "That didn't work. Try again in a moment.",
}

return FreeDino
