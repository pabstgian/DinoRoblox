--!strict
--[[
	Config/IncomePotions.luau – Geld-Trank und Knochen-Trank (16.12.2026, Wunsch des Nutzers).

	Zeit-Tränke wie der Glückstrank: Solange einer wirkt, gibt es mehr Münzen bzw. mehr Knochen (profile.currency).
	Gespeichert wie alle Tränke in profile.potions[id].expiresAt (Data.addPotionTime). Erneutes Einsammeln
	verlängert die Zeit; der Trank stapelt sich NICHT mit sich selbst (der Bonus wirkt einmal, egal wie viel Zeit).
	Mit dem Rebirth-Bonus multipliziert er sich (Grundbetrag × Rebirth-Faktor × Trank-Faktor).

	Wo der Bonus wirkt (Entscheid 16.12.2026, Data.addCoins / Data.addCurrency mit einem Grund aus `reasons`):
	  Münzen:  Kampf, Raid, Trainer, Pet-Einkommen (online).
	  Knochen: Kampf, Raid, Trainer.
	Wo NICHT: Käufe mit Robux, Rückerstattungen, Verkäufe von Dinos, Saison-Pass, feste Belohnungen (Spielzeit,
	Login-Serie, Index, Bestenlisten-Preise, Meteor-Beute), Offline-Einkommen der Pets (lief zum grössten Teil
	ohne Trank) und Admin-Gutschriften. Grund: diese Beträge stehen vorher fest oder sind kein Verdienst.

	Anzeige: Boost-Leiste oben im HUD (DrawService schickt die Tränke in `activeBoosts`, BoostInfo.look liest
	icon/color von hier). icon = Name aus Config/UiIcons, color = Farb-Schlüssel der Boost-Leiste
	("luck" grün, "purple", "accent" gold, "info" blau).

	    local IncomePotions = require(game.ReplicatedStorage.Shared.Config.IncomePotions)
]]

export type Def = {
	key: string, -- "Coins" | "Bones"
	id: string, -- Trank-ID im Spielstand
	currency: string, -- "coins" | "bones"
	bonus: number, -- 0.2 = +20 %
	seconds: number, -- Wirkzeit pro Trank
	name: string,
	icon: string,
	color: string,
	reasons: { [string]: boolean },
}

local IncomePotions = {}

IncomePotions.list = {
	{
		key = "Coins",
		id = "CoinPotion",
		currency = "coins",
		bonus = 0.20, -- +20 % Münzen (Wunsch des Nutzers)
		seconds = 10 * 60,
		name = "Money Potion",
		icon = "coins",
		color = "accent",
		reasons = { battle = true, raid = true, trainer = true, pets = true },
	},
	{
		key = "Bones",
		id = "BonePotion",
		currency = "bones",
		bonus = 0.30, -- +30 % Knochen (Wunsch des Nutzers)
		seconds = 10 * 60,
		name = "Bone Potion",
		icon = "currency",
		color = "info",
		reasons = { battle = true, raid = true, trainer = true },
	},
} :: { Def }

IncomePotions.byId = {} :: { [string]: Def }
IncomePotions.byKey = {} :: { [string]: Def }
IncomePotions.byCurrency = {} :: { [string]: Def }
for _, def in IncomePotions.list do
	IncomePotions.byId[def.id] = def
	IncomePotions.byKey[def.key] = def
	IncomePotions.byCurrency[def.currency] = def
end

--- Faktor für eine Gutschrift: 1 + bonus, wenn der Trank für `currency` bis `expiresAt` (> now) wirkt und der Grund
--- zählt, sonst 1.
function IncomePotions.factor(currency: string, reason: string?, expiresAt: number?, now: number): number
	local def = IncomePotions.byCurrency[currency]
	if def == nil or type(reason) ~= "string" or def.reasons[reason] ~= true then
		return 1
	end
	if type(expiresAt) ~= "number" or expiresAt <= now then
		return 1
	end
	local bonus = def.bonus
	if type(bonus) ~= "number" or bonus ~= bonus or bonus <= 0 or bonus > 10 then
		return 1
	end
	return 1 + bonus
end

--- Faktor-Text für die Anzeige: 0.2 -> "+20 %".
function IncomePotions.bonusText(def: Def): string
	return `+{math.floor(def.bonus * 100 + 0.5)} %`
end

return IncomePotions
