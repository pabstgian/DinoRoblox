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
	- { kind = "Dino", rarity, count? }         zufällige Art dieser Seltenheit aus den offenen Zeitaltern
	`text` und `icon` (Name aus Config/UiIcons) sind nur für die Anzeige im Index-Fenster.
	Alle Mengen OFFEN (Standardwerte, steigend nach Seltenheit).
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
	--- Anzeige im Index-Fenster
	text: string,
	icon: string?,
}

export type Tier = {
	--- Reiter-ID: Seltenheit ("Common" ... "Secret") oder "Hybrids"
	id: string,
	rewards: { Reward },
}

local IndexRewards = {}

--- An/aus (false: keine Anzeige, Abholen abgelehnt).
IndexRewards.enabled = true

IndexRewards.tiers = {
	{
		id = "Common",
		rewards = {
			{ kind = "Coins", amount = 5000, petSeconds = 300, text = "5'000+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 50, text = "50 Fossilien", icon = "currency" },
		},
	},
	{
		id = "Rare",
		rewards = {
			{ kind = "Coins", amount = 20000, petSeconds = 600, text = "20'000+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 100, text = "100 Fossilien", icon = "currency" },
		},
	},
	{
		id = "Epic",
		rewards = {
			{ kind = "Coins", amount = 75000, petSeconds = 1200, text = "75'000+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 250, text = "250 Fossilien", icon = "currency" },
			{ kind = "Boost", passKey = "TripleOpen", seconds = 30 * 60, text = "Triple Open 30 Min.", icon = "boost" },
		},
	},
	{
		id = "Legendary",
		rewards = {
			{ kind = "Coins", amount = 250000, petSeconds = 1800, text = "250'000+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 500, text = "500 Fossilien", icon = "currency" },
			{ kind = "Dino", rarity = "Legendary", count = 1, text = "1 Legendär-Dino", icon = "dino" },
		},
	},
	{
		id = "Mythic",
		rewards = {
			{ kind = "Coins", amount = 1000000, petSeconds = 3600, text = "1 Mio.+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 1000, text = "1'000 Fossilien", icon = "currency" },
			{ kind = "Dino", rarity = "Mythic", count = 1, text = "1 Mythisch-Dino", icon = "dino" },
		},
	},
	{
		id = "Secret",
		rewards = {
			{ kind = "Currency", amount = 2500, text = "2'500 Fossilien", icon = "currency" },
			{ kind = "Dino", rarity = "Mythic", count = 2, text = "2 Mythisch-Dinos", icon = "dino" },
			{ kind = "Boost", passKey = "AutoOpen", seconds = 60 * 60, text = "Auto Open 60 Min.", icon = "boost" },
		},
	},
	{
		id = "Hybrids",
		rewards = {
			{ kind = "Coins", amount = 500000, petSeconds = 3600, text = "500'000+ Münzen", icon = "coins" },
			{ kind = "Currency", amount = 1500, text = "1'500 Fossilien", icon = "currency" },
			{ kind = "Dino", rarity = "Legendary", count = 2, text = "2 Legendär-Dinos", icon = "dino" },
		},
	},
} :: { Tier }

--- Schneller Zugriff: byId["Rare"] = Tier
IndexRewards.byId = {} :: { [string]: Tier }
for _, tier in IndexRewards.tiers do
	IndexRewards.byId[tier.id] = tier
end

IndexRewards.texts = {
	claim = "Abholen",
	claimed = "Abgeholt",
	locked = "Alle finden",
	rewardPrefix = "Belohnung:",
	label = "Index-Belohnung",
	done = "Index-Belohnung abgeholt: {tier}!",
	notComplete = "Du hast noch nicht alle Dinos dieser Stufe gefunden.",
	alreadyClaimed = "Diese Belohnung hast du schon abgeholt.",
	failed = "Das hat nicht geklappt. Versuch es gleich noch einmal.",
}

return IndexRewards
