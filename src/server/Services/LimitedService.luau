--!strict
--[[
	LimitedService – Limited-Dinos aus dem Shop-Paket (18.12.2026, Auftrag des Nutzers).

	Die 5 Limited-Dinos (Config/Limited.luau, Einträge mit shop = true): Mechatyrann, Phantomraptor, Myzelosaurus,
	Bluetenhorn, Runenpanzer. Sie liegen in keinem Ei; man bekommt sie nur über diese Funktionen.

	Stärke: Ein Limited hat kein Heim-Zeitalter. Beim Erhalt wird er auf das höchste offene Zeitalter des Spielers
	skaliert und das fest gespeichert: DinoInstance.egg = "<Zeitalter>_7" (Spezial-Ei dieses Zeitalters). Damit rechnen
	Shared.Data.getDinoStatFactor (Kampf, Inventar, Team-Vorschlag) und MatchmakingService.Strength (Stärkewert)
	ihn wie einen Secret aus dem Spezial-Ei dieses Zeitalters. Basiswerte (Shared.Data.DinoStats, rarity "Secret",
	limited = true) sind so gewählt, dass der Kampfwert in Jura-Eiszeit 90 % eines Secrets desselben Zeitalters ist
	(Trias ~104 %, weil der Trias-Secret keinen Spieler-Bonus hat): er dominiert das aktuelle und das nächste
	Zeitalter, im übernächsten überholen ihn die besten Dinos.
	paid = true: bleibt beim Rebirth (Tresor, frei ab dem Zeitalter vor seinem, siehe Eggs.vaultAge), wie Robux-Eier.

	API (nur Server):
	  LimitedService.grantRandom(player, preferNew?) -> (ok, dinoId?, uidOrCode?)
	      Zufälliger Limited-Dino. preferNew (Standard true): zuerst Arten, die der Spieler noch nicht besitzt.
	      Erfolg: (true, dinoId, uid). Fehler: (false, nil, code) mit code "notLoaded" | "inventoryFull" | "failed".
	  LimitedService.grant(player, dinoId) -> (ok, dinoId?, uidOrCode?)   bestimmter Limited-Dino, gleiche Rückgabe.
	  LimitedService.ids() -> { string }                                   alle Limited-Dinos (sortiert)
	  LimitedService.eggFor(player) -> string?                             "<Zeitalter>_7", das er jetzt bekäme
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Limited: any = require(ConfigFolder:WaitForChild("Limited") :: ModuleScript)
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Dragons: any = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript)
local Data: any = require(script.Parent.Parent:WaitForChild("Data") :: ModuleScript)

local SPECIAL_SLOT = 7

local LimitedService = {}

local rng = Random.new()

function LimitedService.ids(): { string }
	return Limited.shopDinos()
end

--- Spezial-Ei des höchsten offenen Zeitalters (z. B. "Kreide_7") oder nil, wenn das Profil fehlt.
--- dragon (21.12.2026): höchste offene Drachen-Insel statt Dino-Zeitalter.
function LimitedService.eggFor(player: Player, dragon: boolean?): string?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	local progress = Dragons.progressOf(profile, dragon)
	local ok, age = pcall(Eggs.highestOpenAge, progress)
	if not ok or type(age) ~= "string" then
		age = Eggs.ageOrder[1]
	end
	local eggId = `{age}_{SPECIAL_SLOT}`
	if Eggs.byId[eggId] == nil then
		warn(`[LimitedService] Ei {eggId} fehlt in Config.Eggs`)
		return nil
	end
	return eggId
end

function LimitedService.grant(player: Player, dinoId: string): (boolean, string?, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
		return false, nil, "notLoaded"
	end
	if not Limited.isShopDino(dinoId) then
		return false, nil, "failed"
	end
	if Data.getProfile(player) == nil then
		return false, nil, "notLoaded"
	end
	if Data.getFreeSlots(player) <= 0 then
		return false, nil, "inventoryFull"
	end
	local egg = LimitedService.eggFor(player, Dragons.dinoOf(dinoId) ~= nil)
	if egg == nil then
		return false, nil, "failed"
	end
	local uid, err = Data.addDino(player, { dinoId = dinoId, egg = egg, paid = true })
	if uid == nil then
		warn(`[LimitedService] addDino {dinoId} für {player.Name} abgelehnt: {tostring(err)}`)
		return false, nil, if err == "inventoryFull" or err == "notLoaded" then err else "failed"
	end
	return true, dinoId, uid
end

--- dragon (21.12.2026): Paket aus dem Shop der Drachenwelt, gibt einen Limited-Drachen.
function LimitedService.grantRandom(player: Player, preferNew: boolean?, dragon: boolean?): (boolean, string?, string?)
	local ids = Limited.shopDinos()
	if dragon and Dragons.live then
		for index, id in ids do
			ids[index] = Dragons.idFor(id) or id
		end
	end
	if #ids == 0 then
		return false, nil, "failed"
	end
	local pool = ids
	if preferNew ~= false then
		local profile = Data.getProfile(player)
		local owned: { [string]: boolean } = {}
		if profile ~= nil and type(profile.dinos) == "table" then
			for _, dino in profile.dinos do
				owned[dino.dinoId] = true
			end
		end
		local fresh = {}
		for _, id in ids do
			if not owned[id] then
				table.insert(fresh, id)
			end
		end
		if #fresh > 0 then
			pool = fresh
		end
	end
	return LimitedService.grant(player, pool[rng:NextInteger(1, #pool)])
end

return LimitedService
