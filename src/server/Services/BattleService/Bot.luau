--!strict
--[[
	BattleService/Bot.luau – einfache Bot-Steuerung (Agent 16; Agent 24 verfeinert später).

	Ein Bot ist eine "automatische Steuerung" mit einem Profil aus Wahrscheinlichkeiten. Die
	Kampf-Engine würfelt damit pro Kreis eine Bewertung und pro Vorwarnung, ob geblockt wird.
	So spielt der Bot glaubwürdig und macht gelegentlich Fehler.

	    skill 0..1   0 = schwach, 0.5 = die Fehlerquoten aus Config.Matchmaking.bot, 1 = fast fehlerfrei

	Dieselbe Steuerung benutzt auch der Raid-Boss.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")

local Bot = {}

export type Profile = {
	--- Chance pro Kreis auf "Perfekt".
	perfect: number,
	--- Chance pro Kreis auf "Verpasst" (Rest = "Gut").
	missed: number,
	--- Chance, eine angekündigte Spezial zu blocken.
	block: number,
	--- Sekunden zwischen "Super bereit" und Auslösen.
	superDelayMin: number,
	superDelayMax: number,
}

--- Profil für ein Können von 0 bis 1.
function Bot.profile(skill: number): Profile
	local value = if type(skill) == "number" and skill == skill then math.clamp(skill, 0, 1) else 0.5
	local matchBot = Config.Matchmaking.bot
	local botConfig = Config.Battle.bot

	local missed = math.clamp(matchBot.mistakeChance * 2 * (1 - value), 0, 0.9)
	local perfectShare = math.clamp(botConfig.perfectBase + botConfig.perfectPerSkill * value, 0, 1)
	local block = math.clamp(1 - matchBot.blockMissChance * 2 * (1 - value), 0.05, 0.98)

	return {
		perfect = (1 - missed) * perfectShare,
		missed = missed,
		block = block,
		superDelayMin = botConfig.superDelayMin,
		superDelayMax = botConfig.superDelayMax,
	}
end

--- Steuerung für die Kampf-Engine.
function Bot.controller(skill: number, name: string?): { kind: string, name: string, skill: number, profile: Profile }
	local value = if type(skill) == "number" and skill == skill then math.clamp(skill, 0, 1) else 0.5
	return {
		kind = "bot",
		name = name or "Bot",
		skill = value,
		profile = Bot.profile(value),
	}
end

return Bot
