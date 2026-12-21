--!strict
--[[
	CodesService/List – alle Codes (20.12.2026). Gross- und Kleinschreibung und Leerzeichen sind beim Eingeben egal.

	Neuer Code: Zeile dazu, speichern, veröffentlichen, in die Beschreibung des Spiels schreiben. enabled = false: der Code
	geht (noch) nicht. Einen alten Code nicht umbenennen, sonst kann man ihn nochmal einlösen.
	rewards: Format wie Config/Group.rewards (PlaytimeService.grantRewards), text und icon nur für die Anzeige.
	stages = true (Video-Codes, 21.12.2026, Wunsch des Nutzers): keine festen rewards. Es zählt, der WIEVIELTE Video-Code
	es für den Spieler ist, nicht welcher: der erste gibt Stufe 1, der zweite Stufe 2 usw. (Tabelle `stages` unten;
	mehr Codes als Stufen: die letzte Stufe). eggs = Gratis-Eier aus dem höchsten offenen Münz-Ei des Spielers.
	Codes für erreichte BESUCHE sind erlaubt. Belohnungen für Likes oder Favoriten sind heikel (Config/Group).
]]
local LUCK = "LuckPotion"
local MONEY = "CoinPotion"
local BONE = "BonePotion"

local stages = {
	{
		rewards = {
			{ kind = "Potion", potionId = LUCK, seconds = 15 * 60, text = "2× Luck 15 min", icon = "luckPotion" },
			-- petSeconds = 10 Minuten eigenes Einkommen, mindestens amount (neue Spieler verdienen noch nichts)
			{ kind = "Coins", amount = 5000, petSeconds = 10 * 60, text = "Coins: 10 min", icon = "coins" },
		},
	},
	{
		rewards = {
			{ kind = "Potion", potionId = LUCK, seconds = 30 * 60, text = "2× Luck 30 min", icon = "luckPotion" },
			{ kind = "Potion", potionId = MONEY, seconds = 20 * 60, text = "Money Potion: 20 min", icon = "coins" },
		},
		eggs = 1,
		eggText = "1 free egg",
	},
	{
		rewards = {
			{ kind = "Potion", potionId = LUCK, seconds = 60 * 60, text = "2× Luck 60 min", icon = "luckPotion" },
			{ kind = "Potion", potionId = MONEY, seconds = 30 * 60, text = "Money Potion: 30 min", icon = "coins" },
			{ kind = "Potion", potionId = BONE, seconds = 30 * 60, text = "Bone Potion: 30 min", icon = "currency" },
		},
		eggs = 3,
		eggText = "3 free eggs",
	},
}

return {
	-- Video-Codes: DINO im Video "OUT NOW", GIGA im dritten Video. GALAXY steht nur in der Spielbeschreibung.
	{ code = "DINO", stages = stages },
	{ code = "GIGA", stages = stages },
	{ code = "GALAXY", stages = stages }, -- 21.12.2026
	{
		code = "RELEASE",
		rewards = {
			{ kind = "Coins", amount = 5000, petSeconds = 300, text = "5,000 coins", icon = "coins" },
			{ kind = "Currency", amount = 75, text = "75 fossils", icon = "currency" },
		},
	},
	{
		code = "LUCKY",
		rewards = {
			{ kind = "Potion", potionId = "LuckPotion", seconds = 15 * 60, text = "2× Luck 15 min", icon = "luckPotion" },
		},
	},
	{
		code = "TREX",
		rewards = {
			{ kind = "Dino", rarity = "Epic", count = 1, text = "1 Epic dino", icon = "egg" },
		},
	},
	-- 21.12.2026 Weihnachts-Event: gilt nur, solange das Event läuft (Config/Christmas). presents = Geschenke
	{
		code = "XMAS",
		christmas = true,
		presents = 300,
		presentsText = "300 presents",
		rewards = {
			{ kind = "Potion", potionId = LUCK, seconds = 30 * 60, text = "2× Luck 30 min", icon = "luckPotion" },
		},
	},
	-- Vorbereitet: bei 1'000 Besuchen enabled = false löschen, veröffentlichen und in die Beschreibung schreiben.
	{
		code = "1KVISITS",
		enabled = false,
		rewards = {
			{ kind = "Potion", potionId = "LuckPotion", seconds = 30 * 60, text = "2× Luck 30 min", icon = "luckPotion" },
			{ kind = "Currency", amount = 150, text = "150 fossils", icon = "currency" },
		},
	},
}
