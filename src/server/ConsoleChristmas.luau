--!strict
--[[
	ConsoleChristmas – Weihnachts-Tests im Admin-Panel (Taste M, Seite "Weihnachten"). 21.12.2026, Wunsch des Nutzers.
	Aufrufer: DevConsoleService, prüft vorher die Berechtigung. Gegebene Dinge stehen im echten Spielstand des Aufrufers;
	"clear" nimmt sie wieder weg. Es wird nichts verkauft und kein Robux ausgegeben.
]]
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent:WaitForChild("Services")
local Cfg = require(ReplicatedStorage.Shared.Config.Christmas) :: any
local Rides = require(ReplicatedStorage.Shared.Config.ChristmasRides) :: any

local ConsoleChristmas = {}

local function service(name: string): any
	return (require :: any)(Services:WaitForChild(name))
end

local function reply(ok: boolean, message: string, close: boolean?): any
	return { ok = ok, message = message, close = close == true }
end

function ConsoleChristmas.catalog(): any
	return { active = Cfg.isActive(), snow = Workspace:GetAttribute("XmasSnowTest") == true }
end

--- Gefährt geben und gleich aufsteigen. `travel` bringt den Spieler in die Drachenwelt.
local function ride(player: Player, id: string, travel: (Player) -> any): any
	local def = Rides.byId[id]
	if def == nil then
		return reply(false, "Dieses Gefährt gibt es nicht.")
	end
	if not service("ChristmasService").grantItem(player, id) then
		return reply(false, "Konnte nicht gegeben werden.")
	end
	player:SetAttribute("XmasRideTest", true)
	local world = Rides.worldOf(player)
	if def.world == "dino" and world ~= "dino" then
		return reply(false, "Gegeben. Dieser Schlitten fährt nur in den Dino-Lobbys: reise zuerst zurück.")
	elseif def.world == "dragon" and world ~= "dragon" then
		local result = travel(player)
		if not result.ok then
			return result
		end
	end
	-- nach dem Reisen steht die Figur nicht sofort bereit: ein paar Sekunden lang versuchen
	local items = service("ChristmasItemsService")
	task.spawn(function()
		task.wait(1.2)
		for _ = 1, 24 do
			if player.Parent == nil or player:GetAttribute(Rides.attribute) == id then
				return
			end
			items.mount(player, id)
			task.wait(0.5)
		end
	end)
	return reply(true, if def.fly then "Du sitzt gleich im Drachen-Schlitten. Leertaste = hoch, C = runter, V = absteigen."
		else `Du sitzt gleich auf. Taste {def.key.Name} = auf- und absteigen.`, true)
end

function ConsoleChristmas.run(player: Player, key: any, travel: (Player) -> any): any
	local Christmas = service("ChristmasService")
	if key == "ride:Sleigh" or key == "ride:Reindeer" or key == "ride:DragonSleigh" then
		return ride(player, string.sub(key, 6), travel)
	elseif key == "toggle" then
		local on = not Cfg.isActive()
		Christmas.setTestActive(on)
		return reply(true, if on then "Weihnachten ist an (für diesen Server)." else "Weihnachten ist aus (für diesen Server). Die Lobby räumt sich um.")
	elseif key == "snow" then
		local on = Workspace:GetAttribute("XmasSnowTest") ~= true
		Workspace:SetAttribute("XmasSnowTest", if on then true else nil)
		return reply(true, if on then "Es schneit jetzt dauernd." else "Schnee fällt wieder ab und zu.")
	elseif key == "clear" then
		service("ChristmasItemsService").dismount(player)
		player:SetAttribute("XmasRideTest", nil)
		return reply(Christmas.testReset(player, true), "Deine Weihnachts-Sachen sind zurückgesetzt. Dinos bleiben.")
	end
	if not Cfg.isActive() then
		return reply(false, "Das Event ist aus. Schalte es zuerst ein.")
	elseif key == "drops" then
		local ok = service("ChristmasDropService").test(player, 14)
		return reply(ok, if ok then "Santa fliegt gleich über die Lobby und wirft Geschenke ab." else "Geh zuerst auf den Platz einer Lobby.", ok)
	elseif key == "boss" or key == "dragonBoss" then
		local ok, message = service("ChristmasBossService").test(player, if key == "dragonBoss" then "dragon" else "dino")
		return reply(ok, message, ok)
	elseif key == "presents" then
		return reply(Christmas.addPresents(player, 5000, "console"), "5000 Geschenke gegeben.")
	elseif key == "eggs" then
		return reply(Christmas.addEggs(player, 3, "dino"), "3 Weihnachts-Eier gehen auf.", true)
	elseif key == "dragonEggs" then -- 22.12.2026: Ei der Drachenwelt, auch aus der Dino-Welt testbar
		return reply(Christmas.addEggs(player, 3, "dragon"), "3 Drachen-Weihnachtseier gehen auf. Die Drachen siehst du in der Drachenwelt.", true)
	elseif key == "daily" then
		return reply(Christmas.testReset(player, false), "Das nächste Tagesgeschenk liegt bereit.")
	elseif key == "items" then
		local ok = Christmas.grantItem(player, "Trail") and Christmas.grantItem(player, "Frame")
		local mon = service("MonetizationService")
		local Data = (require :: any)(script.Parent:WaitForChild("Data"))
		Data.update(player, function(profile: any)
			local shop = profile.extra.Shop
			if type(shop) ~= "table" then
				shop = {}
				profile.extra.Shop = shop
			end
			shop.frames = if type(shop.frames) == "table" then shop.frames else {}
			shop.frames.Christmas = true
		end)
		pcall(mon.chooseFrame, player, "Christmas")
		return reply(ok, "Dino-Spur und Weihnachts-Rahmen gegeben.")
	end
	return reply(false, "Unbekannte Aktion.")
end

return ConsoleChristmas
