--!strict
--[[
	UI/WorldLock.luau – Welten-Sperre für die Anzeige im Client (Rebirth- und Welten-System, 07.12.2026).

	Liest nur die Spieler-Attribute, die der Server (RebirthService) setzt, kein Remote:
	    WorldsUnlocked  string "Trias,Jura" (Worlds.decode)
	    WorldLuck       number (Welten-Glück)
	Der SERVER entscheidet (DrawService lehnt gesperrte Portale ab). Hier wird nur angezeigt.

	Fehlt das Attribut WorldsUnlocked (alter Server, Spielstand lädt noch), gilt NICHTS als gesperrt: lieber ein
	Portal offen zeigen, das der Server dann ablehnt, als ein offenes Portal fälschlich sperren.

	    local WorldLock = require(Client.UI.WorldLock)
	    WorldLock.isLocked("Kreide")           -- true / false
	    WorldLock.lockedShort("Kreide")         -- "Ab 550 Glück"
	    WorldLock.lockedLong("Kreide")          -- "Gesperrt. Das Kreide-Portal öffnet sich ab 550 Glück. Du hast 320."
	    WorldLock.lockedNotice("Kreide")        -- "Das Kreide-Portal ist noch gesperrt. Es öffnet sich ab 550 Glück."
	    local off = WorldLock.onChanged(function() ... end)   -- WorldsUnlocked oder WorldLuck geändert
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Worlds = require(ConfigFolder:WaitForChild("Worlds") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)
local Portals = require(ConfigFolder:WaitForChild("Portals") :: ModuleScript)

local WorldLock = {}

WorldLock.Worlds = Worlds

--- Spieler-Attribute (Vertrag mit dem RebirthService).
WorldLock.attributes = {
	unlocked = "WorldsUnlocked",
	luck = "WorldLuck",
}

local localPlayer = Players.LocalPlayer

--- Offene Welten laut Attribut (bereinigt) oder nil, solange der Server nichts gesetzt hat.
function WorldLock.unlocked(): { string }?
	local raw = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.unlocked) else nil
	if type(raw) ~= "string" then
		return nil
	end
	return Worlds.decode(raw)
end

--- true, wenn das Portal laut Server gesperrt ist. Ohne Attribut oder mit abgeschalteter Sperre: false.
function WorldLock.isLocked(portalId: string?): boolean
	if not Worlds.enabled or type(portalId) ~= "string" or not Worlds.isValid(portalId) then
		return false
	end
	local list = WorldLock.unlocked()
	if list == nil then
		return false
	end
	return not Worlds.isUnlocked(list, portalId)
end

--- Welten-Glück aus dem Attribut (nil, solange es fehlt).
function WorldLock.worldLuck(): number?
	local value = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.luck) else nil
	if type(value) == "number" and value == value then
		return value
	end
	return nil
end

--- Ganze Zahl mit Apostroph ("1'100"), wie überall im Spiel (Config/Luck.formatInteger).
function WorldLock.formatInteger(value: number): string
	return Luck.formatInteger(math.floor(value))
end

--- Anzeigename des Portals ("Kreide-Portal").
function WorldLock.portalName(portalId: string): string
	local def = (Portals :: any).get(portalId)
	return if def then def.displayName else portalId
end

--- Schwelle als Text ("550").
function WorldLock.thresholdText(portalId: string): string
	return Luck.formatInteger(Worlds.getThreshold(portalId))
end

--- "Ab 550 Glück".
function WorldLock.lockedShort(portalId: string): string
	return Worlds.lockedText(portalId)
end

--- "Gesperrt. Das Kreide-Portal öffnet sich ab 550 Glück. Du hast 320." (`have` optional, sonst Attribut).
function WorldLock.lockedLong(portalId: string, have: number?): string
	local luck = have or WorldLock.worldLuck()
	return Worlds.fill(Worlds.texts.lockedLong, {
		portal = WorldLock.portalName(portalId),
		luck = WorldLock.thresholdText(portalId),
		have = if luck ~= nil then Luck.formatInteger(math.floor(luck)) else "–",
	})
end

--- "Das Kreide-Portal ist noch gesperrt. Es öffnet sich ab 550 Glück."
function WorldLock.lockedNotice(portalId: string): string
	return Worlds.fill(Worlds.texts.lockedNotice, {
		portal = WorldLock.portalName(portalId),
		luck = WorldLock.thresholdText(portalId),
	})
end

--- Meldet sich an, wenn sich WorldsUnlocked oder WorldLuck ändern. Rückgabe: Abmelden.
function WorldLock.onChanged(callback: () -> ()): () -> ()
	if localPlayer == nil then
		return function() end
	end
	local a = localPlayer:GetAttributeChangedSignal(WorldLock.attributes.unlocked):Connect(callback)
	local b = localPlayer:GetAttributeChangedSignal(WorldLock.attributes.luck):Connect(callback)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

return WorldLock
