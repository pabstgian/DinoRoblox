--!strict
--[[
	ConsoleTests – Testliste im Admin-Panel (Taste M, Seite "Testliste"). 22.12.2026, Wunsch des Nutzers: alles, was vor dem
	Release angeschaut werden muss, mit Knöpfen, die es bereitstellen. Seite beim Client: UI/ConsoleTestPage.
	Aufrufer: DevConsoleService, prüft vorher die Berechtigung (nur voller Zugriff). Gegebene Dinge und die Häkchen
	(profile.extra.TestMarks) stehen im Spielstand des Aufrufers.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = script.Parent
local Services = Server:WaitForChild("Services")
local ConfigFolder = ReplicatedStorage.Shared.Config
local Places = require(ConfigFolder.Travel) :: any
local Eggs = require(ConfigFolder.Eggs) :: any
local Dragons = require(ConfigFolder.Dragons) :: any
local Christmas = require(ConfigFolder.Christmas) :: any
local Machine = require(ConfigFolder.TimeMachine) :: any
local Data = require(Server:WaitForChild("Data")) :: any

local ConsoleTests = {}

export type Unlock = (player: Player, unlockMachine: boolean) -> any

local function service(name: string): any
	return (require :: any)(Services:WaitForChild(name))
end

local function reply(ok: boolean, message: string, close: boolean?): any
	return { ok = ok, message = message, close = close == true }
end

--- Häkchen der Testliste: { [id] = "ok" | "bad" }
function ConsoleTests.catalog(player: Player): any
	local profile = Data.getProfile(player)
	local marks = if profile and type(profile.extra) == "table" then profile.extra.TestMarks else nil
	return { marks = if type(marks) == "table" then table.clone(marks) else {} }
end

---------------------------------------------------------------------------
-- Reisen ohne Portal
---------------------------------------------------------------------------

--- Alle Zeitalter vor Welt `index` abgeschlossen, die weiteren von vorne.
local function setWorld(player: Player, index: number): boolean
	local ok = Data.update(player, function(profile: any)
		for i, age in Eggs.ageOrder do
			profile.ageProgress[age] = if i < index then Eggs.BOSS_STEP else nil
		end
		Christmas.growDinos(profile.dinos, Eggs.highestOpenAge(profile.ageProgress) .. "_7", Eggs.highestOpenAge(Dragons.savedProgress(profile)) .. "_7")
	end)
	if ok then
		service("AgeService").refresh(player)
		service("RebirthService").checkWorlds(player)
		service("TimeMachineService").refresh(player)
	end
	return ok
end

local function goAge(player: Player, age: string): boolean
	local MapTravel = (require :: any)(Services.MapService.Travel)
	player:SetAttribute(Machine.attributes.world, nil)
	player:SetAttribute("DrachenweltAge", nil)
	if not MapTravel.teleportToAge(player, age) then
		return false
	end
	service("SeaTravelService").left(player)
	return true
end

local function go(player: Player, id: string, unlock: Unlock): any
	local place = Places.byId[id]
	if place == nil then
		return reply(false, "Diesen Ort gibt es nicht.")
	elseif service("ParkService").isInPark(player) then
		return reply(false, "Geh zuerst aus dem Park zurück in die Lobby.")
	end
	local done = false
	if place.kind == "age" then
		local profile = Data.getProfile(player)
		if profile and not Eggs.isAgeOpen(profile.ageProgress, place.age) then
			setWorld(player, Eggs.ageIndex(place.age) or 1)
		end
		done = goAge(player, place.age)
	else
		local machine = service("TimeMachineService")
		if machine.getState(player) ~= "open" and player:GetAttribute(Machine.attributes.world) == nil then
			local opened = unlock(player, true)
			if not opened.ok then
				return opened
			end
		end
		if place.kind == "sea" then
			done = service("SeaTravelService").travel(player, place.age)
		else
			done = machine.travelToSky(player, place.age)
			if done then
				service("SeaTravelService").left(player)
			end
		end
	end
	return reply(done, if done then `Du bist jetzt hier: {place.name}.` else "Die Reise ging nicht. Versuche es gleich nochmal.", done)
end

---------------------------------------------------------------------------
-- Dinos
---------------------------------------------------------------------------

local function give(player: Player, specs: { any }): ({ string }?, string?)
	if Data.getFreeSlots(player) < #specs then
		return nil, `Du brauchst {#specs} freie Plätze im Inventar.`
	end
	local uids = Data.addDinos(player, specs)
	return uids, if uids then nil else "Dinos konnten nicht gegeben werden."
end

--- Aureon, Malgrath und Santa Rex ins Kampf-Team.
local function godlyTeam(player: Player): any
	local ops = (require :: any)(Server.Data.ProfileOps)
	Data.update(player, function(profile: any)
		return ops.grantMissingGodlies(profile, os.time(), {})
	end)
	local profile = Data.getProfile(player)
	local found: { [string]: string } = {}
	for uid, dino in (if profile then profile.dinos else {}) do
		if dino.tradeId == nil then
			found[dino.dinoId] = uid
		end
	end
	if found.SantaRex == nil then
		local uids = give(player, { { dinoId = "SantaRex", level = 1 } })
		if uids then
			found.SantaRex = uids[1]
		end
	end
	local team = {}
	for _, id in { "Aureon", "Malgrath", "SantaRex" } do
		if found[id] then
			table.insert(team, found[id])
		end
	end
	local ok = found.Aureon ~= nil and found.Malgrath ~= nil and Data.setTeam(player, team)
	return reply(ok == true, if ok then "Aureon, Malgrath und Santa Rex sind im Team. Starte jetzt einen Kampf."
		else "Team konnte nicht gesetzt werden.")
end

---------------------------------------------------------------------------

function ConsoleTests.run(player: Player, key: string, unlock: Unlock): any
	local id, mark = string.match(key, "^mark:(%w+):(%w+)$")
	if id and #id <= 24 and (mark == "ok" or mark == "bad" or mark == "none") then
		local ok = Data.update(player, function(profile: any)
			local marks = profile.extra.TestMarks
			if type(marks) ~= "table" then
				marks = {}
				profile.extra.TestMarks = marks
			end
			local count = 0
			for _ in marks do
				count += 1
			end
			if count < 80 or marks[id] ~= nil then
				marks[id] = if mark == "none" then nil else mark
			end
		end)
		return reply(ok, if mark == "ok" then "Abgehakt." elseif mark == "bad" then "Als Fehler gemerkt. Schreib mir kurz, was falsch war." else "Wieder offen.")
	end
	local place = string.match(key, "^go:(.+)$")
	if place then
		return go(player, place, unlock)
	end
	local world = tonumber(string.match(key, "^world:(%d)$") or "")
	if world then
		local age = Eggs.ageOrder[world]
		if age == nil then
			return reply(false, "Diese Welt gibt es nicht.")
		elseif service("ParkService").isInPark(player) then
			return reply(false, "Geh zuerst aus dem Park zurück in die Lobby.")
		end
		local ok = setWorld(player, world) and goAge(player, age)
		return reply(ok, `Du bist jetzt am Anfang von Welt {world}. Weihnachts-Dinos sind angepasst.`)
	elseif key == "clearMarks" then
		return reply(Data.update(player, function(profile: any)
			profile.extra.TestMarks = nil
		end), "Alle Häkchen gelöscht.")
	elseif key == "openAll" then
		if player:GetAttribute(Machine.attributes.world) == nil then
			local opened = unlock(player, true)
			if not opened.ok then
				return opened
			end
		end
		local ok = Data.update(player, function(profile: any)
			local progress = profile.extra.DragonProgress
			if type(progress) ~= "table" then
				progress = {}
				profile.extra.DragonProgress = progress
			end
			for _, age in Eggs.ageOrder do
				progress[age] = Eggs.BOSS_STEP
			end
			Christmas.growDinos(profile.dinos, Eggs.highestOpenAge(profile.ageProgress) .. "_7", Eggs.highestOpenAge(Dragons.savedProgress(profile)) .. "_7")
		end)
		service("AgeService").refresh(player)
		return reply(ok, "Alle Dino-, Drachen- und Wasserwelten sind offen.")
	elseif key == "money" then
		local stats = (require :: any)(Server.ConsoleStats)
		local coins, fossils = stats.set(player, "coins", 1e14), stats.set(player, "fossils", 1e9)
		return reply(coins.ok and fossils.ok, "Viel Geld gegeben (für die Welt, in der du gerade bist).")
	elseif key == "reward" or key == "login" then
		local ok = service("PlaytimeService").testReady(player, key == "login")
		return reply(ok, if ok then "Die Anzeige kommt oben auf den Bildschirm." else "Belohnungen sind gerade nicht bereit.", ok)
	elseif key == "codes" then
		return reply(Data.update(player, function(profile: any)
			profile.extra.Codes = nil
		end), "Alle Codes gehen wieder: DINO, GIGA, GALAXY, XMAS.")
	elseif key == "freeDino" then
		local ok = Data.update(player, function(profile: any)
			profile.extra.FreeDino = nil
			profile.rebirth.count = math.max(profile.rebirth.count, 2)
		end)
		service("RebirthService").checkWorlds(player)
		service("FreeDinoService").refresh(player)
		return reply(ok, "Gratis-Dino ist abholbar (Knopf FREE rechts).")
	elseif key == "rebirth" then
		if player:GetAttribute(Machine.attributes.world) ~= nil then
			return reply(false, "Geh zuerst zurück in die Dino-Welt.")
		end
		local stats = (require :: any)(Server.ConsoleStats)
		for _, row in stats.catalog(player) do
			if row.key == "draws" and row.target then
				stats.set(player, "draws", math.clamp(math.max(row.target, row.value), 0, row.max))
			end
		end
		local ok = stats.set(player, "fossils", 1e9).ok
		local can, code = service("RebirthService").canRebirth(player)
		return reply(ok and can, if can then "Rebirth ist bereit. Öffne jetzt das Rebirth-Fenster." else `Rebirth geht noch nicht: {code}`)
	elseif key == "xmasDinos" or key == "xmasDragons" then -- 22.12.2026: auch die 5 Weihnachts-Drachen
		local dragon = key == "xmasDragons"
		local specs = {}
		for _, entry in Christmas.eggFor(if dragon then "dragon" else "dino").dinos do
			table.insert(specs, { dinoId = entry.id, level = 1 })
		end
		local uids, err = give(player, specs)
		return reply(uids ~= nil, err or (if dragon then "Alle fünf Weihnachts-Drachen sind im Inventar (sichtbar in der Drachenwelt)." else "Alle fünf Weihnachts-Dinos sind im Inventar."))
	elseif key == "godlyTeam" then
		return godlyTeam(player)
	elseif key == "leviafrost" then
		local uids, err = give(player, { { dinoId = Dragons.idFor("Titanoboa"), egg = "Eiszeit_5", level = 1 } })
		return reply(uids ~= nil, err or "Leviafrost ist im Inventar. Stelle ihn im Drachen-Park auf.")
	end
	return reply(false, "Unbekannte Aktion.")
end

return ConsoleTests
