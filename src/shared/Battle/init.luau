--!strict
--[[
	Battle/init.luau – gemeinsame Kampfregeln und Ereignistypen (Agent 16).

	    local BattleShared = require(game:GetService("ReplicatedStorage").Shared.Battle)
	    local Rules = BattleShared.Rules     -- Zeit, Kreis-Fenster, Bewertungen, Block-Fenster
	    local Events = BattleShared.Events   -- Ereignistypen des Remotes "Battle.Events"

	Remotes und Nachrichten: docs/systeme/Battle.md.
]]

return {
	Rules = require(script.Rules),
	Events = require(script.Events),
}
