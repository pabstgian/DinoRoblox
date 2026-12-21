--!strict
--[[
	Config/SeaRelease – Schalter für die ganze Unterwasserwelt (21.12.2026, Wunsch des Nutzers): Sie ist nur in Roblox
	Studio zum Testen da. Im veröffentlichten Spiel ist nichts davon zu sehen und niemand kommt hinein.

	    released = false  Studio: alles da und für alle sofort offen (ohne Rebirths und Bosse).
	                      Echtes Spiel: Welt wird beim Serverstart entfernt (Server/SeaReleaseGuard), kein Reiseziel,
	                      kein Taucheranzug, kein Unterwasser-Licht.
	    released = true   überall da, mit den normalen Sperren (Services/TravelMenuService).

	Alles, was neu zur Unterwasserwelt gehört (Park, Eier, Dinos, Shop), fragt SeaRelease.available().

	Studio-Test "wie im echten Spiel": Workspace-Attribut SeeTestLive = true setzen, Testspiel starten, danach löschen.
	Das Attribut kann die Welt nur ausschalten, nie einschalten.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SeaRelease = {}

SeaRelease.released = false

--- Gibt es die Unterwasserwelt hier? (Server und Client)
function SeaRelease.available(): boolean
	if Workspace:GetAttribute("SeeTestLive") == true then
		return SeaRelease.released and not RunService:IsStudio()
	end
	return SeaRelease.released or RunService:IsStudio()
end

--- Ohne Sperren offen (solange nur im Studio getestet wird).
function SeaRelease.testing(): boolean
	return not SeaRelease.released and SeaRelease.available()
end

return SeaRelease
