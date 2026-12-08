--!strict
--[[
	UI/WorldLock.luau – Welten-Sperre für die Anzeige im Client (Rebirth- und Welten-System, 07.12.2026).

	Liest nur die Spieler-Attribute, die der Server (RebirthService) setzt, kein Remote:
	    WorldsUnlocked  string, offene ETAPPEN "Trias_1,Trias_2,Jura_1" (Worlds.decode; alte Werte "Trias,Jura"
	                    versteht decode auch)
	    WorldLuck       number (Welten-Glück)
	    Rebirths        number (Schwellen skalieren mit dem Rebirth, mega fast-paced 08.12.2026)
	Der SERVER entscheidet (DrawService lehnt gesperrte Portale ab). Hier wird nur angezeigt.

	mega fast-paced 08.12.2026: Jede Welt hat 3 Etappen (I, II, III). Alle Funktionen nehmen eine Welt-ID ("Kreide",
	= deren Etappe I, also das Lobby-Portal) ODER eine Etappen-ID ("Kreide_2"). Schwellen und "Ab X Glück" kommen
	aus Worlds.getThreshold / Worlds.lockedText mit der Rebirth-Zahl des Spielers.

	Fehlt das Attribut WorldsUnlocked (alter Server, Spielstand lädt noch), gilt NICHTS als gesperrt: lieber ein
	Portal offen zeigen, das der Server dann ablehnt, als ein offenes Portal fälschlich sperren.

	    local WorldLock = require(Client.UI.WorldLock)
	    WorldLock.isLocked("Kreide")           -- true / false (Welt = Etappe I)
	    WorldLock.isLocked("Kreide_2")         -- Etappe II
	    WorldLock.lockedShort("Kreide")         -- "Ab 550 Glück"
	    WorldLock.lockedBadge("Kreide")         -- "🔒 550 🍀" (ganz kurz für Knöpfe, UI-Stil-Runde 08.12.2026)
	    WorldLock.lockedLong("Kreide")          -- "Gesperrt. Das Kreide-Portal öffnet sich ab 550 Glück. Du hast 320."
	    WorldLock.lockedNotice("Kreide")        -- "Das Kreide-Portal ist noch gesperrt. Es öffnet sich ab 550 Glück."
	    WorldLock.bestStage("Kreide")           -- höchste offene Etappe ("Kreide_2") oder nil
	    local off = WorldLock.onChanged(function() ... end)   -- WorldsUnlocked, WorldLuck oder Rebirths geändert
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
	rebirths = "Rebirths",
}

local localPlayer = Players.LocalPlayer

--- Rebirth-Zahl des Spielers (Attribut Rebirths, 0 solange es fehlt). Die Schwellen skalieren damit.
function WorldLock.rebirths(): number
	local value = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.rebirths) else nil
	if type(value) == "number" and value == value and value > 0 then
		return math.floor(value)
	end
	return 0
end

--- Offene Etappen laut Attribut (bereinigt, Etappen-IDs) oder nil, solange der Server nichts gesetzt hat.
function WorldLock.unlocked(): { string }?
	local raw = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.unlocked) else nil
	if type(raw) ~= "string" then
		return nil
	end
	return Worlds.decode(raw)
end

--- true, wenn das Portal (Welt = Etappe I) bzw. die Etappe laut Server gesperrt ist. Ohne Attribut oder mit
--- abgeschalteter Sperre: false.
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

--- Anzeigename des Portals ("Kreide-Portal") bzw. der Etappe ("Kreide II").
function WorldLock.portalName(portalId: string): string
	if Worlds.isStage(portalId) then
		return Worlds.stageName(portalId)
	end
	local def = (Portals :: any).get(portalId)
	return if def then def.displayName else portalId
end

--- Schwelle als Text ("550"), mit der Rebirth-Zahl des Spielers.
function WorldLock.thresholdText(portalId: string): string
	return Luck.formatInteger(Worlds.getThreshold(portalId, WorldLock.rebirths()))
end

--- "Ab 550 Glück", mit der Rebirth-Zahl des Spielers.
function WorldLock.lockedShort(portalId: string): string
	return Worlds.lockedText(portalId, WorldLock.rebirths())
end

--- Ganz kurz für Knöpfe und kleine Felder (UI-Stil-Runde 08.12.2026): "🔒 550 🍀" (Schwelle mit der Rebirth-Zahl
--- des Spielers). Den ganzen Satz liefern lockedShort / lockedLong.
function WorldLock.lockedBadge(portalId: string): string
	return `🔒 {WorldLock.thresholdText(portalId)} 🍀`
end

--- Höchste offene Etappe einer Welt ("Kreide_2"), nil = Welt gesperrt oder Attribut fehlt noch.
function WorldLock.bestStage(worldId: string): string?
	local list = WorldLock.unlocked()
	if list == nil and Worlds.enabled then
		return nil
	end
	return Worlds.bestStage(list, worldId)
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

--- Meldet sich an, wenn sich WorldsUnlocked, WorldLuck oder Rebirths ändern (Rebirths: Schwellen und
--- "Ab X Glück" neu, mega fast-paced 08.12.2026). Rückgabe: Abmelden.
function WorldLock.onChanged(callback: () -> ()): () -> ()
	if localPlayer == nil then
		return function() end
	end
	local a = localPlayer:GetAttributeChangedSignal(WorldLock.attributes.unlocked):Connect(callback)
	local b = localPlayer:GetAttributeChangedSignal(WorldLock.attributes.luck):Connect(callback)
	local c = localPlayer:GetAttributeChangedSignal(WorldLock.attributes.rebirths):Connect(callback)
	return function()
		a:Disconnect()
		b:Disconnect()
		c:Disconnect()
	end
end

return WorldLock
