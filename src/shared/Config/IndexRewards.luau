--!strict
--[[
	IndexRewards.luau – Belohnung, wenn ALLE Dinos einer Seltenheit im Index (Lexikon) gefunden sind.
	13.12.2026, Idee #22 in docs/RETENTION_IDEEN.md (Wunsch des Nutzers).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local IndexRewards = require(game:GetService("ReplicatedStorage").Shared.Config.IndexRewards)

	Regeln (der Server entscheidet alles, Services/IndexRewardService):
	- Eine Stufe = ein Reiter im Index-Fenster: die Seltenheiten der Arten (Shared.Data.getRarity) und "Hybrids".
	- Vollständig = jeder zählende Eintrag der Stufe ist gefunden (irgendeine Variante reicht, wie die Zahl im
	  Reiter "12/15"). Arten ohne Ei (retired) zählen nicht mit.
	- Jede Stufe gibt es EINMAL pro Spieler (gemerkt in profile.extra.IndexRewards.claimed, bleibt beim Rebirth).
	- Abholen mit dem Knopf "Abholen" im Index-Fenster. Was nicht passt (Inventar voll), kommt ins Abhol-Fach
	  der Spielzeit-Belohnungen (PlaytimeService.grantRewards).

	Belohnungen (`rewards`) im Format von Config/PlaytimeRewards.luau, ohne `minutes`:
	- { kind = "Coins", amount, petSeconds? }   Münzen: amount oder petSeconds × Pet-Münzen/s (der grössere Wert)
	- { kind = "Currency", amount }             Fossilien
	- { kind = "Boost", passKey, seconds }      Gamepass auf Zeit (PlaytimeRewards.allowedBoostPasses)
	- { kind = "Potion", potionId?, seconds }   Glückstrank
	- { kind = "Dino", rarity, count?, variant?, best?, hybrid? }   zufällige Art (siehe Kommentar bei tiers)
	- { kind = "Perk", passKey, amount }        Gamepass für immer (Ersatz: amount Fossilien)
	`text` und `icon` (Name aus Config/UiIcons) sind nur für die Anzeige im Index-Fenster.
]]

export type Reward = {
	kind: string,
	amount: number?,
	petSeconds: number?,
	passKey: string?,
	potionId: string?,
	seconds: number?,
	rarity: string?,
	count: number?,
	variant: string?,
	hybrid: boolean?,
	best: boolean?,
	--- Anzeige im Index-Fenster
	text: string,
	icon: string?,
}

export type Tier = {
	--- Reiter-ID: Seltenheit ("Common" ... "Secret"), "Hybrids" oder "All" (alles zusammen)
	id: string,
	rewards: { Reward },
}

local IndexRewards = {}

--- An/aus (false: keine Anzeige, Abholen abgelehnt).
IndexRewards.enabled = true

--- 21.12.2026 (Wunsch des Nutzers: "Belohnungen viel höher"): Galaxy wird nie verschenkt. Common und Rare ohne Tränke.
--- Dino-Belohnungen (best = true) kommen aus dem höchsten offenen Zeitalter des Spielers. hybrid = true: Hybride aus
--- diesem Zeitalter, mindestens `rarity`, alle verschieden. "Perk" = Gamepass für immer; wer ihn schon hat, bekommt
--- stattdessen `amount` Fossilien. "All" = alle Dinos UND alle Hybride.
--- Münzen und Fossilien: dazu kommt der Rebirth-Bonus (wie bisher). Dauer in Sekunden.
local HOUR = 60 * 60
local DAY = 24 * HOUR

IndexRewards.tiers = {
	{
		id = "Common",
		rewards = {
			{ kind = "Coins", amount = 25e6, text = "+25M coins", icon = "coins" },
			{ kind = "Currency", amount = 2500, text = "+2,500 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Common", variant = "Neon", best = true, text = "1 Neon Common", icon = "dino" },
		},
	},
	{
		id = "Rare",
		rewards = {
			{ kind = "Coins", amount = 100e6, text = "+100M coins", icon = "coins" },
			{ kind = "Currency", amount = 7500, text = "+7,500 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Rare", variant = "Neon", best = true, text = "1 Neon Rare", icon = "dino" },
		},
	},
	{
		id = "Epic",
		rewards = {
			{ kind = "Coins", amount = 500e6, text = "+500M coins", icon = "coins" },
			{ kind = "Currency", amount = 20000, text = "+20,000 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Epic", variant = "Neon", best = true, text = "1 Neon Epic", icon = "dino" },
			{ kind = "Potion", potionId = "LuckPotionX5", seconds = HOUR, text = "Luck ×5: 1 h", icon = "luckPotion5" },
			{ kind = "Boost", passKey = "TripleOpen", seconds = DAY, text = "Triple Open: 24 h", icon = "boost" },
		},
	},
	{
		id = "Legendary",
		rewards = {
			{ kind = "Coins", amount = 2.5e9, text = "+2.5B coins", icon = "coins" },
			{ kind = "Currency", amount = 50000, text = "+50,000 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Legendary", variant = "Shadow", best = true, text = "1 Shadow Legendary", icon = "dino" },
			{ kind = "Potion", potionId = "LuckPotionX5", seconds = 3 * HOUR, text = "Luck ×5: 3 h", icon = "luckPotion5" },
			{ kind = "Boost", passKey = "AutoOpen", seconds = DAY, text = "Auto Open: 24 h", icon = "boost" },
		},
	},
	{
		id = "Mythic",
		rewards = {
			{ kind = "Coins", amount = 10e9, text = "+10B coins", icon = "coins" },
			{ kind = "Currency", amount = 100000, text = "+100,000 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Mythic", variant = "Rainbow", best = true, text = "1 Rainbow Mythic", icon = "dino" },
			{ kind = "Potion", potionId = "LuckPotionX10", seconds = HOUR, text = "Luck ×10: 1 h", icon = "luckPotion10" },
			{ kind = "Boost", passKey = "TripleOpen", seconds = 3 * DAY, text = "Triple Open: 3 days", icon = "boost" },
			{ kind = "Boost", passKey = "AutoOpen", seconds = 3 * DAY, text = "Auto Open: 3 days", icon = "boost" },
		},
	},
	{
		id = "Secret",
		rewards = {
			{ kind = "Coins", amount = 25e9, text = "+25B coins", icon = "coins" },
			{ kind = "Currency", amount = 150000, text = "+150,000 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Secret", variant = "Diamond", best = true, text = "1 Shiny Secret", icon = "dino" },
			{ kind = "Potion", potionId = "LuckPotionX10", seconds = 3 * HOUR, text = "Luck ×10: 3 h", icon = "luckPotion10" },
			{ kind = "Potion", potionId = "CoinPotion", seconds = DAY, text = "Money Potion: 24 h", icon = "coins" },
			{ kind = "Potion", potionId = "BonePotion", seconds = DAY, text = "Bone Potion: 24 h", icon = "currency" },
		},
	},
	{
		id = "Hybrids",
		rewards = {
			{ kind = "Coins", amount = 50e9, text = "+50B coins", icon = "coins" },
			{ kind = "Currency", amount = 200000, text = "+200,000 fossils", icon = "currency" },
			{ kind = "Dino", hybrid = true, rarity = "Legendary", variant = "Shadow", best = true, count = 3, text = "3 Shadow hybrids", icon = "dna" },
			{ kind = "Potion", potionId = "LuckPotionX10", seconds = 5 * HOUR, text = "Luck ×10: 5 h", icon = "luckPotion10" },
			{ kind = "Boost", passKey = "FastOpen", seconds = 7 * DAY, text = "Fast Open: 7 days", icon = "boost" },
		},
	},
	{
		id = "All",
		rewards = {
			{ kind = "Coins", amount = 75e9, text = "+75B coins", icon = "coins" },
			{ kind = "Currency", amount = 250000, text = "+250,000 fossils", icon = "currency" },
			{ kind = "Dino", rarity = "Secret", variant = "Shadow", best = true, text = "1 Shadow Secret", icon = "dino" },
			{ kind = "Perk", passKey = "TripleOpen", amount = 250000, text = "Triple Open: forever", icon = "boost" },
		},
	},
} :: { Tier }

--- Schneller Zugriff: byId["Rare"] = Tier
IndexRewards.byId = {} :: { [string]: Tier }
for _, tier in IndexRewards.tiers do
	IndexRewards.byId[tier.id] = tier
end

IndexRewards.texts = {
	claim = "Claim",
	claimed = "Claimed",
	locked = "Find all",
	rewardPrefix = "Reward:",
	label = "Index Reward",
	done = "Index reward claimed: {tier}!",
	notComplete = "You haven't found all of them yet.",
	alreadyClaimed = "You already claimed this reward.",
	failed = "That didn't work. Try again in a moment.",
}

return IndexRewards
