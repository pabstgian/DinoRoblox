--!nonstrict
--[[
	SeasonPassButtonController: Kachel "Season Pass" rechts im HUD (22.12.2026, Wunsch des Nutzers: gleiche Kacheln wie
	links, UIStyle/HudTile; Platz und Sichtbarkeit regelt HudTile.dock). Tippen öffnet das Fenster Saison-Pass
	(MenuController.open("SeasonPass")). Der rote Punkt folgt MenuController.setBadge("SeasonPass", …).
	Etwas abzuholen: grüne Kachel "CLAIM!", das Ticket wackelt wie links das Geschenk "Reward".
]]
local Players = game:GetService("Players")

local Client = script.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI: any = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local HudTile: any = require(UIStyle:WaitForChild("HudTile") :: ModuleScript)
local Theme = UI.Theme

local SETTINGS = {
	text = "Season Pass",
	icon = "season",
	color = "season",
	claimText = "CLAIM!",
	claimColor = "confirm",
	claimStrength = 0.75,
	--- alle so viele Sekunden wackelt das Ticket und die Kachel glänzt, solange etwas abzuholen ist
	wiggleEvery = 2.6,
	wiggleTime = 0.6,
}

local SeasonPassButtonController = {}

local player = Players.LocalPlayer
local button: any = nil
local badge: any = nil
local stopWiggle: (() -> ())? = nil

local function battleOpen(): boolean
	return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true
end

--- Auffällig machen, solange etwas abzuholen ist.
local function setAttention(on: boolean)
	if button == nil or on == (stopWiggle ~= nil) then
		return
	end
	button.setCaption(if on then SETTINGS.claimText else SETTINGS.text, if on then Theme.colors.luck else nil)
	button.setAccent(if on then SETTINGS.claimColor else SETTINGS.color, if on then SETTINGS.claimStrength else nil)
	if stopWiggle then
		stopWiggle()
		stopWiggle = nil
		button.icon.Rotation = -5
	end
	if on then
		local last = -1
		stopWiggle = UI.fx.animate(button.icon, function(now)
			local phase, round = now % SETTINGS.wiggleEvery, now // SETTINGS.wiggleEvery
			local t = phase / SETTINGS.wiggleTime
			button.icon.Rotation = -5 + (if t < 1 then math.sin(t * math.pi * 5) * 10 * (1 - t) else 0)
			if round ~= last then
				last = round
				button.sweep()
			end
		end)
	end
end

local function updateBadge(count: number)
	if badge then
		badge.set(if count > 0 then tostring(count) else nil)
	end
	setAttention(count > 0)
end

local function menu(): any
	local ok, mc = pcall(function()
		return require(script.Parent:WaitForChild("MenuController") :: ModuleScript)
	end)
	return if ok then mc else nil
end

function SeasonPassButtonController:Start()
	local ok, err = pcall(function()
		local root = UI.screen("hud")
		local dock = HudTile.dock(root)
		button = HudTile.new(dock.frame, {
			name = "SeasonPassButton", label = SETTINGS.text, icon = SETTINGS.icon, color = SETTINGS.color,
		}, dock.metrics, nil, function()
			local mc = menu()
			if not battleOpen() and mc and type(mc.open) == "function" then
				mc.open("SeasonPass")
			end
		end)
		badge = UI.textBadge(button.button, dock.metrics.button)
		dock.add("SeasonPass", 1, button)
		dock.show("SeasonPass", true)
		-- roter Punkt wie im Menü "Mehr"
		local mc = menu()
		if mc and type(mc.setBadge) == "function" then
			local original = mc.setBadge
			mc.setBadge = function(id: string, text: string?, ...)
				if id == "SeasonPass" and button then
					local n = tonumber(text) or (if text ~= nil and text ~= "" then 1 else 0)
					updateBadge(n)
				end
				return original(id, text, ...)
			end
		end
	end)
	-- Stand beim Start (das erste "season"-Ereignis kann vor dem Knopf kommen)
	pcall(function()
		local State = require(script.Parent:WaitForChild("MenuController"):WaitForChild("State") :: ModuleScript)
		local function apply(season: any)
			if type(season) ~= "table" or button == nil then
				return
			end
			local claimable = season.claimable or {}
			local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0)
			updateBadge(count)
		end
		apply(State.get("season"))
		State.on("season", apply)
	end)
	if not ok then
		warn(`[SeasonPassButton] Knopf nicht gebaut: {err}`)
	end
end

return SeasonPassButtonController
