--!strict
--[[
	Companions.luau – Begleiter-Slots.

	Begleiter laufen dem Spieler in der Lobby nach und geben nur passiv Glück
	(Werte: Luck.companionLuck). Sie kämpfen nicht mit.

	Die Gamepass-Stufen sind GESAMTE Slot-Zahlen (nicht zusätzlich):
	wer die Stufe 10 hat, hat 10 Slots. Die höchste besessene Stufe zählt.
	gamepassKey verweist auf Monetization.gamepasses.
]]

local Companions = {}

Companions.freeSlots = 3

export type SlotTier = { slots: number, gamepassKey: string }

Companions.tiers = {
	{ slots = 5, gamepassKey = "CompanionSlots5" },
	{ slots = 10, gamepassKey = "CompanionSlots10" },
	{ slots = 20, gamepassKey = "CompanionSlots20" },
} :: { SlotTier }

--- Maximale Slot-Zahl. `ownedGamepassKeys` = Set der besessenen Gamepass-Keys.
function Companions.getMaxSlots(ownedGamepassKeys: { [string]: boolean }): number
	local slots = Companions.freeSlots
	for _, tier in Companions.tiers do
		if ownedGamepassKeys[tier.gamepassKey] and tier.slots > slots then
			slots = tier.slots
		end
	end
	return slots
end

return Companions
