--!strict
--[[
	Config/init.luau – bündelt alle Konfig-Module.

	Benutzung (Client und Server):

	    local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	    local oneIn = Config.Rarities.byId.Legendary.oneIn

	Alle Werte stehen in den einzelnen Modulen. Offene Werte: siehe OPEN_VALUES.md.
]]

return {
	Rarities = require(script.Rarities),
	Variants = require(script.Variants),
	Luck = require(script.Luck),
	Draw = require(script.Draw),
	Portals = require(script.Portals),
	Dinos = require(script.Dinos),
	Hybrids = require(script.Hybrids),
	Economy = require(script.Economy),
	Leveling = require(script.Leveling),
	Monetization = require(script.Monetization),
	Companions = require(script.Companions),
	SeasonPass = require(script.SeasonPass),
	Battle = require(script.Battle),
	Matchmaking = require(script.Matchmaking),
	ModelSizes = require(script.ModelSizes),
}
