--!strict
--[[
	AgeService – Zeitalter-Fortschritt je Durchgang: Trainer, Bosse, offene Eier (Eier statt Packs 09.12.2026).

	Daten: profile.ageProgress = { [Zeitalter] = 0..4 } (0 nichts, 1..3 Trainer besiegt, 4 Boss besiegt).
	Logik: Config/Eggs.luau (isAgeOpen, nextFight, unlockedIds). Kämpfe: Config/Trainers.luau. Doku:
	docs/systeme/Trainer.md.

	20.12.2026 Drachenwelt (Config/Dragons, nur mit live = true): eigener Fortschritt profile.extra.DragonProgress mit
	denselben Regeln. Attribute, GetState und State zeigen den Fortschritt des Orts, an dem der Spieler ist
	(InDrachenwelt); getProgress, getHighestAge und das Zeitalter-Portal meinen immer den Dino-Fortschritt.

	VERTRAG (mit Punkt aufrufen, keine Funktion wartet):
	  AgeService.getProgress(player): Eggs.Progress?
	      Kopie von profile.ageProgress mit allen 4 Zeitaltern (fehlend = 0). nil, solange nicht geladen.
	  AgeService.recordFightWin(player, age, step): (boolean, string?)
	      BattleService ruft es nach einem Trainer-/Boss-Sieg. Speichert nur, wenn step == Eggs.nextFight(progress,
	      age). Rückgabe true oder (false, Code: "notLoaded", "unknownAge", "notNext", Data-Code).
	  AgeService.resetRun(player)
	      RebirthService ruft es nach dem Rebirth. Leert ageProgress (Data.rebirth hat das im selben Schritt schon
	      getan, dann ändert sich nichts), setzt die Attribute neu und versetzt den Spieler nach Trias
	      (MapService.teleportToAge, nur wenn die Karte läuft).
	  AgeService.refresh(player)
	      Attribute UnlockedEggs und AgeProgress neu, danach MapService.refreshAgeGate (Attribut NextAgeOpen).
	  AgeService.getState(player): { [string]: any }?
	      Wie Remote Age.GetState.

	Spieler-Attribute (Server setzt, Client liest):
	  UnlockedEggs  Eggs.encodeUnlocked(Eggs.unlockedIds(progress)), z. B. "Trias_1,Trias_2"
	  AgeProgress   "Trias:2,Jura:0,Kreide:0,Eiszeit:0" (alle 4 Zeitalter, feste Reihenfolge Eggs.ageOrder)
	  NextAgeOpen   setzt MapService (über den Haken unten und refreshAgeGate)

	Remotes (System "Age", über Shared.Net):
	  GetState (RemoteFunction) -> { ok, progress = { [Zeitalter] = 0..4 }, unlocked = { Ei-IDs },
	      ages = { { id, open, step, nextFight? } }, fights = { [Zeitalter] = { FightView } }, currentAge }
	      FightView = { step, id, kind, name, label, skill, level, team = { { dinoId, level, variant } },
	                    reward = { coins, fossils }, done, available, locked }
	  State (RemoteEvent, Server -> Client) -> wie GetState, nach jeder Änderung; nach einem Sieg zusätzlich
	      won = { age, step, id, kind, name, newEggs = { Ei-IDs }, newAge = Zeitalter? }

	MapService (Karte, darf fehlen oder aus sein, Map.enabled = false): nur öffentliche Funktionen, immer per
	pcall und nach Existenz-Prüfung. Haken: MapService.setAgeGate(fn(player, fromAge, toAge)) ->
	Eggs.isAgeOpen(progress, toAge), sonst Hinweis "Besiege zuerst <Boss>, den Boss von <Zeitalter>."
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Config: any = require(ConfigFolder :: ModuleScript)
-- Nicht in Config/init.luau eingetragen (Ordnerregel): direkt laden.
local Eggs: any = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Trainers: any = require(ConfigFolder:WaitForChild("Trainers") :: ModuleScript)
local Dragons: any = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local GameData: any = require(Shared:WaitForChild("Data") :: ModuleScript)
local CreatureStats: any = require((Shared:WaitForChild("Data") :: Instance):WaitForChild("CreatureStats") :: ModuleScript)
-- Spielstand-Dienst. Startet sich beim ersten require selbst.
local Data: any = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data") :: ModuleScript)

local SYSTEM = "Age"
local ATTR_UNLOCKED = Eggs.ATTRIBUTE -- "UnlockedEggs"
local ATTR_PROGRESS = "AgeProgress"
local START_AGE: string = Eggs.ageOrder[1]

local AgeService = {}

local remotes: { [string]: any } = {}
--- Letzter gesendeter Attribut-Stand je Spieler (nur senden, wenn sich etwas ändert).
local lastSignature: { [Player]: string } = {}
--- Spieler, deren Wechsel in die Drachenwelt schon beobachtet wird (20.12.2026).
local watched: { [Player]: boolean } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- MapService verzögert laden (darf fehlen). nil, wenn er fehlt oder kaputt ist.
local function getMapService(): any
	local parent = script.Parent
	local instance = if parent then parent:FindFirstChild("MapService") else nil
	if instance == nil or not instance:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, instance)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

--- Ruft MapService[fnName](...) geschützt auf. Rückgabe: (true, Ergebnis) oder (false, nil).
local function callMap(fnName: string, ...: any): (boolean, any)
	local map = getMapService()
	if map == nil or type(map[fnName]) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(map[fnName], ...)
	if not ok then
		warn(`[AgeService] MapService.{fnName} fehlgeschlagen: {result}`)
		return false, nil
	end
	return true, result
end

local function isAge(age: any): boolean
	return type(age) == "string" and table.find(Eggs.ageOrder, age) ~= nil
end

--- Fortschritt aus einem Profil: alle 4 Zeitalter, ganze Zahlen 0..4 (neue Tabelle).
local function progressOf(profile: any, dragon: boolean?): { [string]: number }
	local raw = if type(profile) == "table" and type(profile.ageProgress) == "table" then profile.ageProgress else nil
	if dragon then
		raw = Dragons.savedProgress(profile)
	end
	local result: { [string]: number } = {}
	for _, age in Eggs.ageOrder do
		result[age] = Eggs.stepOf(raw, age)
	end
	return result
end

local function encodeProgress(progress: { [string]: number }): string
	local parts: { string } = {}
	for _, age in Eggs.ageOrder do
		table.insert(parts, `{age}:{progress[age] or 0}`)
	end
	return table.concat(parts, ",")
end

--- Boss-Name eines Zeitalters (für Hinweise), sonst die Zeitalter-ID.
local function bossName(age: string, dragon: boolean?): string
	local fight = Trainers.view(Trainers.get(age, Eggs.BOSS_STEP), dragon)
	return if fight then fight.name else age
end

--- Sichtbare Daten eines Kampfs (ohne Stärkewert: der Matchmaking-Wert geht nie an Clients).
local function fightView(fight: any, step: number, nextStep: number?, open: boolean, dragon: boolean): { [string]: any }
	local team: { any } = {}
	local level = 0
	for _, dino in fight.team do
		table.insert(team, { dinoId = dino.dinoId, level = dino.level, variant = dino.variant or "None" })
		level = math.max(level, tonumber(dino.level) or 0)
	end
	return {
		step = fight.step,
		id = fight.id,
		kind = fight.kind,
		name = fight.name,
		label = Trainers.label(fight),
		skill = fight.skill,
		level = level,
		team = team,
		reward = {
			coins = Trainers.rewardCoins(fight) * (if dragon then Dragons.trainerCoinFactor(fight.age) else 1),
			fossils = (fight.reward.fossils or 0) * (if dragon then Dragons.fossilFactor else 1),
		}, -- 13.12.2026: Münzen ×0,6
		done = step >= fight.step,
		available = open and nextStep == fight.step,
		locked = not open or (nextStep ~= nil and fight.step > nextStep),
	}
end

local function currentAgeOf(player: Player): string
	local ok, age = callMap("getAgeOf", player)
	if ok and isAge(age) then
		return age
	end
	return START_AGE
end

---------------------------------------------------------------------------
-- Zustand und Attribute
---------------------------------------------------------------------------

local function buildState(player: Player, progress: { [string]: number }): { [string]: any }
	local ages: { any } = {}
	local fights: { [string]: { any } } = {}
	local dragon = Dragons.isActive(player)
	for _, age in Eggs.ageOrder do
		local open = Eggs.isAgeOpen(progress, age)
		local nextStep = Eggs.nextFight(progress, age)
		table.insert(ages, { id = age, open = open, step = progress[age] or 0, nextFight = nextStep })
		local list: { any } = {}
		for _, fight in Trainers.forAge(age) do
			table.insert(list, fightView(Trainers.view(fight, dragon), progress[age] or 0, nextStep, open, dragon))
		end
		fights[age] = list
	end
	return {
		ok = true,
		progress = progress,
		unlocked = Eggs.unlockedIds(progress),
		ages = ages,
		fights = fights,
		currentAge = currentAgeOf(player),
	}
end

--- Setzt die Attribute. Rückgabe: true, wenn sich etwas geändert hat.
local function applyAttributes(player: Player, progress: { [string]: number }): boolean
	local unlocked = Eggs.encodeUnlocked(Eggs.unlockedIds(progress))
	local encoded = encodeProgress(progress)
	local signature = `{encoded}|{unlocked}`
	if lastSignature[player] == signature then
		return false
	end
	lastSignature[player] = signature
	pcall(function()
		player:SetAttribute(ATTR_UNLOCKED, unlocked)
		player:SetAttribute(ATTR_PROGRESS, encoded)
	end)
	return true
end

local function sendState(player: Player, progress: { [string]: number }, won: { [string]: any }?)
	local remote = remotes.State
	if remote == nil or player.Parent ~= Players then
		return
	end
	local state = buildState(player, progress)
	state.won = won
	remote:FireClient(player, state)
end

---------------------------------------------------------------------------
-- Vertrag
---------------------------------------------------------------------------

function AgeService.getProgress(player: Player): { [string]: number }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	return progressOf(profile)
end

--- Fortschritt für den Ort des Spielers (Drachenwelt oder Dino-Zeitalter), dragon erzwingt die Drachenwelt.
local function localProgress(player: Player, dragon: boolean?): { [string]: number }?
	local profile = Data.getProfile(player)
	if profile == nil then
		return nil
	end
	return progressOf(profile, if dragon == nil then Dragons.isActive(player) else dragon)
end

function AgeService.getState(player: Player): { [string]: any }?
	local progress = localProgress(player)
	if progress == nil then
		return nil
	end
	return buildState(player, progress)
end

function AgeService.refresh(player: Player)
	local progress = localProgress(player)
	if progress == nil then
		return
	end
	local changed = applyAttributes(player, progress)
	callMap("refreshAgeGate", player)
	if changed then
		sendState(player, progress, nil)
	end
end

--- dragon (20.12.2026): Sieg gegen einen Trainer der Drachenwelt (eigener Fortschritt).
function AgeService.recordFightWin(player: Player, age: string, step: number, dragon: boolean?): (boolean, string?)
	if not isAge(age) then
		return false, "unknownAge"
	end
	local isDragon = dragon == true
	local before = localProgress(player, isDragon)
	if before == nil then
		return false, "notLoaded"
	end
	if type(step) ~= "number" or step ~= Eggs.nextFight(before, age) then
		return false, "notNext"
	end
	local ok, err = Data.recordAgeFight(player, age, step, isDragon)
	if not ok then
		return false, err or "failed"
	end
	local after = localProgress(player, isDragon) or before
	-- Was der Sieg geöffnet hat (für die Meldung im Client).
	local newEggs: { string } = {}
	local wasOpen: { [string]: boolean } = {}
	for _, id in Eggs.unlockedIds(before) do
		wasOpen[id] = true
	end
	for _, id in Eggs.unlockedIds(after) do
		if not wasOpen[id] then
			table.insert(newEggs, id)
		end
	end
	local newAge: string? = nil
	for _, other in Eggs.ageOrder do
		if Eggs.isAgeOpen(after, other) and not Eggs.isAgeOpen(before, other) then
			newAge = other
		end
	end
	local fight = Trainers.view(Trainers.get(age, step), isDragon)
	if isDragon ~= Dragons.isActive(player) then
		-- während des Kampfs die Welt gewechselt: gespeichert ist der Sieg, angezeigt wird der Stand des jetzigen Orts
		AgeService.refresh(player)
		return true, nil
	end
	applyAttributes(player, after)
	callMap("refreshAgeGate", player)
	sendState(player, after, {
		age = age,
		step = step,
		id = if fight then fight.id else `{age}_{step}`,
		kind = if fight then fight.kind else (if step >= Eggs.BOSS_STEP then "Boss" else "Trainer"),
		name = if fight then fight.name else "",
		newEggs = newEggs,
		newAge = newAge,
	})
	return true, nil
end

--- 15.12.2026 (Wunsch des Nutzers): höchstes offenes Zeitalter des Spielers (ohne Spielstand: das erste).
function AgeService.getHighestAge(player: Player): string
	local profile = Data.getProfile(player)
	if profile == nil then
		return START_AGE
	end
	return Eggs.highestOpenAge(profile.ageProgress)
end

--- Stellt Heim-Zeitalter und Respawn auf das höchste offene Zeitalter. teleport = true versetzt auch die Figur
--- (Anmelden), false nur das Zeitalter setzen (Rückweg aus dem Park, den macht der ParkService).
function AgeService.moveToHighest(player: Player, teleport: boolean)
	local age = AgeService.getHighestAge(player)
	if teleport then
		if player:GetAttribute("Age") ~= age then
			callMap("teleportToAge", player, age)
		end
	else
		callMap("setAge", player, age)
	end
end

function AgeService.resetRun(player: Player)
	local _, err = Data.resetAgeProgress(player)
	if err ~= nil and err ~= "notLoaded" then
		warn(`[AgeService] Fortschritt von {player.Name} nicht zurückgesetzt: {err}`)
	end
	-- Immer neu setzen und senden (auch wenn Data.rebirth den Fortschritt schon geleert hat).
	lastSignature[player] = nil
	AgeService.refresh(player)
	-- Teleport nur, wenn die Karte läuft (MapService.teleportToAge liefert sonst false).
	callMap("teleportToAge", player, START_AGE)
end

---------------------------------------------------------------------------
-- Haken für das Zeitalter-Portal (MapService)
---------------------------------------------------------------------------

local function ageGate(player: Player, _fromAge: string, toAge: string): (boolean, string?)
	local profile = Data.getProfile(player)
	if profile == nil then
		return false, Trainers.texts.gateNotLoaded
	end
	if Eggs.isAgeOpen(profile.ageProgress, toAge) then
		return true, nil
	end
	local index = table.find(Eggs.ageOrder, toAge)
	local before = if index and index > 1 then Eggs.ageOrder[index - 1] else toAge
	return false, Trainers.fill(Trainers.texts.gateLocked, { name = bossName(before), age = before })
end

---------------------------------------------------------------------------
-- Prüfung der Trainer-Konfig (nur Warnungen; der Kampf prüft beim Start selbst)
---------------------------------------------------------------------------

local function validateTrainers()
	local teamSize = tonumber(Config.Battle and Config.Battle.teamSize) or 3
	for _, age in Eggs.ageOrder do
		local list = Trainers.forAge(age)
		if #list ~= Eggs.BOSS_STEP then
			warn(`[AgeService] Trainers.{age}: {#list} Kämpfe statt {Eggs.BOSS_STEP}`)
		end
		for _, fight in list do
			if #fight.team ~= teamSize then
				warn(`[AgeService] {fight.id}: {#fight.team} Dinos statt {teamSize}`)
			end
			for _, dino in fight.team do
				local creature = CreatureStats.get(dino.dinoId)
				if creature ~= nil then
					-- 12.12.2026: Kreatur (nur Gegner, in keinem Ei): Zeitalter steht in CreatureStats
					if creature.age ~= age then
						warn(`[AgeService] {fight.id}: Kreatur {dino.dinoId} gehört zu {creature.age}, nicht {age}`)
					elseif GameData.DinoStats[creature.statsFrom] == nil or GameData.DinoStats[creature.attackFrom] == nil then
						warn(`[AgeService] {fight.id}: Kreatur {dino.dinoId} verweist auf unbekannten Dino`)
					end
				elseif GameData.DinoStats[dino.dinoId] == nil then
					warn(`[AgeService] {fight.id}: unbekannter Dino {dino.dinoId}`)
				elseif Eggs.ageOf(dino.dinoId) ~= age then
					warn(`[AgeService] {fight.id}: {dino.dinoId} liegt in keinem Ei von {age} (Eggs.luau geändert?)`)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Remotes und Lebenszyklus
---------------------------------------------------------------------------

local function handleGetState(player: Player): { [string]: any }
	if not Net.rateLimit(player, "Age.GetState", 4) then
		return { ok = false, code = "tooFast" }
	end
	local state = AgeService.getState(player)
	if state == nil then
		return { ok = false, code = "notLoaded", message = Trainers.texts.gateNotLoaded }
	end
	return state
end

local function onProfileLoaded(player: Player)
	if player.Parent ~= Players then
		return
	end
	lastSignature[player] = nil
	if Dragons.live and not watched[player] then
		watched[player] = true
		player:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(function()
			AgeService.refresh(player)
		end)
	end
	AgeService.refresh(player)
	-- 15.12.2026: beim Anmelden ins höchste offene Zeitalter
	AgeService.moveToHighest(player, true)
end

function AgeService:Init()
	remotes.GetState = Net.func(SYSTEM, "GetState")
	remotes.State = Net.event(SYSTEM, "State")
end

function AgeService:Start()
	remotes.GetState.OnServerInvoke = handleGetState

	local ok, err = pcall(validateTrainers)
	if not ok then
		warn(`[AgeService] Trainer-Prüfung fehlgeschlagen: {err}`)
	end

	-- Haken setzen (MapService darf fehlen oder aus sein; dann gilt der Haken einfach nicht).
	callMap("setAgeGate", ageGate)

	Data.ProfileLoaded:Connect(function(player: Player)
		task.spawn(onProfileLoaded, player)
	end)
	Data.ProfileChanged:Connect(function(player: Player, what: string)
		-- "ages" = Trainer-Sieg, Zurücksetzen und Rebirth (Data.rebirth meldet "ages"), "update" = freie Änderung
		if what == "ages" or what == "update" then
			AgeService.refresh(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastSignature[player] = nil
		watched[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if Data.isLoaded(player) then
			task.spawn(onProfileLoaded, player)
		end
	end
end

return AgeService
