--!strict
--[[
	MenuController/DinoInfo.luau – Anzeige-Daten zu einem Dino (Agent 28).

	Liest nur aus den geteilten Modulen (Shared.Config, Shared.Data). Die Werte sind dieselben Funktionen, die der
	Server benutzt (Config.Leveling.getStats), die Anzeige kann also nicht abweichen. Entscheidungen trifft der Server.

	    local info = DinoInfo.get(dino)     -- dino: Inventar-Eintrag { dinoId, level, variant, fossilized, xp }
	    info.stats    { hp, attack, defense, speed }  (mit Level, Variante, Fossil)
	    info.special  { name, description, power, type }?
	    info.passive  { description }?   (nur Hybride)
	    info.fact     string?
	    info.kind     "Dino" | "Hybrid" | nil
	    info.xpNeeded XP bis zum nächsten Level (0 bei Maximum)
	    DinoInfo.statIcons            { hp = "❤️", attack = "⚔️", ... }  (UI-Stil 08.12.2026, Stat-Marken)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Leveling = require(ConfigFolder:WaitForChild("Leveling") :: ModuleScript)
local Data = require(Shared:WaitForChild("Data") :: ModuleScript)

local DinoInfo = {}

export type Info = {
	stats: { hp: number, attack: number, defense: number, speed: number }?,
	special: any?,
	passive: any?,
	fact: string?,
	kind: string?,
	xpNeeded: number,
	maxLevel: number,
	canFossilize: boolean,
}

--- Anzeige-Daten für einen Dino aus dem Inventar.
function DinoInfo.get(dino: any): Info
	local dinoId: string = dino.dinoId or ""
	local level: number = dino.level or 1
	local stats = nil
	local okStats, resultStats = pcall(function()
		return Leveling.getStats({
			dinoId = dinoId,
			level = level,
			variant = dino.variant or "None",
			fossilized = dino.fossilized == true,
			playerOwned = true,
			egg = dino.egg, -- 15.12.2026: Ei-Bonus auch in der Anzeige (wie im Kampf)
		})
	end)
	if okStats then
		stats = resultStats
	end
	local special = Data.getSpecial(dinoId)
	local passive = Data.getPassive(dinoId)
	return {
		stats = stats,
		special = special,
		passive = passive,
		fact = Data.getFact(dinoId),
		kind = if (require :: any)(ConfigFolder:WaitForChild("Dragons")).kindOf(dinoId) == "Hybrid" then "Hybrid" else Data.getKind(dinoId), -- 22.12.2026: Hybrid-Drachen
		xpNeeded = Leveling.xpForLevel(level),
		maxLevel = Leveling.maxLevel,
		canFossilize = dino.fossilized ~= true and level >= Leveling.fossilize.requiredLevel,
	}
end

--- Anzeigename der Spezial-Fähigkeit.
function DinoInfo.specialText(special: any?): string
	if special == nil then
		return "–"
	end
	return tostring(special.name or "?")
end

--- Anzeigename der Stat-Art ("hp" -> "HP").
DinoInfo.statOrder = { "hp", "attack", "defense", "speed" }

--- UI-Stil-Runde 08.12.2026 (nur Anzeige): Emoji je Stat-Art für kompakte Stat-Marken (DinoPanel.statChips).
DinoInfo.statIcons = {
	hp = "❤️",
	attack = "⚔️",
	defense = "🛡️",
	speed = "💨",
	special = "✨",
} :: { [string]: string }

--- Höchstlevel und Fossilisier-Level für Anzeigen.
function DinoInfo.maxLevel(): number
	return Leveling.maxLevel
end

function DinoInfo.fossilizeLevel(): number
	return Leveling.fossilize.requiredLevel
end

--- Deutsche Texte für `blockReason` aus dem Inventar-Schnappschuss.
DinoInfo.blockTexts = {
	inTrade = "is in a trade",
	vaultLocked = "is in the vault",
	locked = "is locked (protected)",
	favorite = "is a favorite",
	inTeam = "is in your battle team",
	companion = "is equipped as a pet",
	inPark = "is in your park",
	otherWorld = "belongs to the other world", -- 22.12.2026
	trading = "not possible right now, a trade is running",
} :: { [string]: string }

--- "Name ist gesperrt (Schutz)." für einen Dino und einen Grund-Code.
function DinoInfo.blockSentence(name: string, code: string?): string
	local reason = if code then DinoInfo.blockTexts[code] else nil
	if reason then
		return `{name} {reason}.`
	end
	return `{name} can't be sold right now.`
end

return DinoInfo
