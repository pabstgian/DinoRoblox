--!strict
--[[
	PlayerSettingsService – speichert die Menü-Einstellungen im Spielstand (20.12.2026, Wunsch des Nutzers).

	Lautstärke, Menü-Grösse, 3D-Vorschau, Benachrichtigungen, Pets anzeigen. Liegt in profile.settings unter "ui_<Name>"
	(Data.setSetting). Siegesanimation, Kampf-Einladungen und Handelsanfragen speichern ihre Dienste selbst. Der
	Spiel-Modus Handy/PC wird absichtlich nicht gespeichert: Ihn wählt man auf dem Ladebildschirm je Gerät.

	Remotes (System "PlayerSettings"), Client: Controllers/SettingsSaveController
	  Func  Get ()        -> { [Name] = Wert } oder nil (Spielstand noch nicht geladen)
	  Event Save          Client -> Server: { [Name] = Wert }, nur bekannte Namen und gültige Werte zählen
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local SYSTEM = "PlayerSettings"
local PREFIX = "ui_"

--- Zahl: { min, max }, Schalter: "boolean".
local RULES: { [string]: any } = {
	masterVolume = { 0, 1 },
	musicVolume = { 0, 1 },
	sfxVolume = { 0, 1 },
	menuScale = { 0.8, 1.3 },
	preview3D = "boolean",
	notifications = "boolean",
	showOwnCompanions = "boolean",
	showOtherCompanions = "boolean",
	christmasOutfits = "boolean",
}

local PlayerSettingsService = {}
local remotes: { [string]: any } = {}

local function clean(rule: any, value: any): any
	if rule == "boolean" then
		return if type(value) == "boolean" then value else nil
	end
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(value, rule[1], rule[2])
end

function PlayerSettingsService:Init()
	remotes.Get = Net.func(SYSTEM, "Get")
	remotes.Save = Net.event(SYSTEM, "Save")
end

function PlayerSettingsService:Start()
	remotes.Get.OnServerInvoke = function(player: Player)
		if not Net.rateLimit(player, "PlayerSettings.Get", 1) or not Data.isLoaded(player) then
			return nil
		end
		local result = {}
		for name, rule in RULES do
			result[name] = clean(rule, Data.getSetting(player, PREFIX .. name))
		end
		return result
	end
	remotes.Save.OnServerEvent:Connect(function(player: Player, values: any)
		if type(values) ~= "table" or not Net.rateLimit(player, "PlayerSettings.Save", 2) or not Data.isLoaded(player) then
			return
		end
		for name, rule in RULES do
			local value = clean(rule, values[name])
			if value ~= nil and Data.getSetting(player, PREFIX .. name) ~= value then
				local ok, err = Data.setSetting(player, PREFIX .. name, value)
				if not ok then
					warn(`[PlayerSettings] {name} für {player.Name} nicht gespeichert: {tostring(err)}`)
				end
			end
		end
	end)
end

return PlayerSettingsService
