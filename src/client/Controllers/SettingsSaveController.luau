--!nonstrict
--[[
	SettingsSaveController – holt die gespeicherten Einstellungen beim Beitritt und speichert jede Änderung (20.12.2026,
	Wunsch des Nutzers). Server: Services/PlayerSettingsService (dort stehen auch die erlaubten Werte).

	Quelle ist State "settings" (MenuController/State). Das Fenster Einstellungen setzt die Werte dort; dieses Modul sendet
	sie gesammelt nach SAVE_DELAY Sekunden. Menü-Grösse, 3D-Vorschau und Pets wirken sonst nur über das Fenster, darum
	wendet sie dieses Modul beim Laden selbst an.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local SAVE_DELAY = 1
local LOAD_ATTEMPTS = 15
local KEYS = {
	"masterVolume", "musicVolume", "sfxVolume", "menuScale", "preview3D", "notifications", "showOwnCompanions",
	"showOtherCompanions", "christmasOutfits",
}

local SettingsSaveController = {}

local function applyScale(scale)
	local OldKit = require(Client.UI.Kit)
	local s = OldKit.Settings
	-- Ausgangswerte merken: das Fenster Einstellungen rechnet ebenfalls von ihnen aus
	s.baseHeightPc = s.baseHeightPc or s.targetHeightPc
	s.baseHeightTouch = s.baseHeightTouch or s.targetHeightTouch
	s.targetHeightPc = s.baseHeightPc / scale
	s.targetHeightTouch = s.baseHeightTouch / scale
	OldKit.refreshLayout()
	require(Client.UIStyle.Kit.Base).setMenuScale(scale)
end

local function applyPreview(on)
	require(Client.UI.Kit).Settings.use3D = on
	require(Client.UIStyle.Kit).Settings.use3D = on
end

local function applyPets(State)
	local Companions = require(script.Parent.CompanionController)
	if Companions.setEnabled then
		Companions.setEnabled(State.getSetting("showOwnCompanions") ~= false)
	end
	if Companions.setShowOthers then
		Companions.setShowOthers(State.getSetting("showOtherCompanions") ~= false)
	end
end

function SettingsSaveController:Start()
	local State = require(script.Parent:WaitForChild("MenuController"):WaitForChild("State"))
	local get = Net.func("PlayerSettings", "Get")
	local save = Net.event("PlayerSettings", "Save")
	-- 21.12.2026: "Christmas outfits" wirkt sofort auf alle Dinos
	local Decor = require(ReplicatedStorage.Shared:WaitForChild("Modules"):WaitForChild("ChristmasDecor"))
	State.on("settings", function()
		Decor.setEnabled(State.getSetting("christmasOutfits") ~= false)
	end)

	-- Was der Spieler vor dem Laden schon geändert hat, bleibt
	local before = {}
	for _, key in KEYS do
		before[key] = State.getSetting(key)
	end
	local stored = nil
	for attempt = 1, LOAD_ATTEMPTS do
		local ok, result = pcall(function()
			return get:InvokeServer()
		end)
		if ok and type(result) == "table" then
			stored = result
			break
		end
		task.wait(math.min(attempt, 4))
	end
	if stored == nil then
		warn("[Einstellungen] Gespeicherte Einstellungen nicht erhalten, Änderungen werden nicht gespeichert.")
		return
	end

	local known = {}
	for _, key in KEYS do
		local value = stored[key]
		known[key] = value
		if value ~= nil and State.getSetting(key) == before[key] then
			State.setSetting(key, value)
			local ok, err = pcall(function()
				if key == "menuScale" then
					applyScale(value)
				elseif key == "preview3D" then
					applyPreview(value)
				end
			end)
			if not ok then
				warn(`[Einstellungen] {key}: {err}`)
			end
		end
	end
	if stored.showOwnCompanions == false or stored.showOtherCompanions == false then
		local ok, err = pcall(applyPets, State)
		if not ok then
			warn(`[Einstellungen] Pets: {err}`)
		end
	end
	-- Standard-Werte gelten als bekannt, damit nur echte Änderungen gesendet werden
	for _, key in KEYS do
		if known[key] == nil then
			known[key] = before[key]
		end
	end

	local waiting = false
	local function send()
		waiting = false
		local changes = {}
		for _, key in KEYS do
			local value = State.getSetting(key)
			if value ~= nil and value ~= known[key] then
				known[key] = value
				changes[key] = value
			end
		end
		if next(changes) ~= nil then
			save:FireServer(changes)
		end
	end
	local function queue()
		if not waiting then
			waiting = true
			task.delay(SAVE_DELAY, send)
		end
	end
	State.on("settings", queue)
	queue() -- falls schon vor dem Laden etwas geändert wurde
end

return SettingsSaveController
