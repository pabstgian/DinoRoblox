--!nonstrict
--[[
	ShopFxController – Effekte des Shop-Ausbaus 08.12.2026 (nur Anzeige, der Server entscheidet alles).

	- Server-Ansagen (Monetization.Announcement, an alle): grosses Banner, Warteschlange, nicht klickbar
	  -> Banner.luau (ScreenGui "ServerAnnouncements", DisplayOrder Config/Monetization ui.bannerDisplayOrder = 40,
	  Dauer ui.bannerSeconds). Sound Monetization.sounds.serverLuck ("serverLuckAnnounce").
	- Meteor-Nuke (Monetization.MeteorStrike, an alle): Meteor fällt `fallSeconds` lang auf `impactPosition`,
	  Einschlag mit Explosion/Partikeln/Licht/Krater, Kamera-Wackeln und kurzer Bildschirm-Blitz (ScreenGui "MeteorFx",
	  DisplayOrder ui.meteorDisplayOrder = 41) -> Meteor.luau. Danach alle Dino-Modelle im workspace bis `endsAt`
	  versteinert und umgefallen -> Petrify.luau. Kamera-Wackeln und Blitz NICHT, solange der Spieler kämpft
	  (ui.quietInBattle, Spieler-Attribut "InBattle").
	  Späte Beitritte: Monetization.GetBoosts().nuke.active beim Start und Monetization.Boosts (alle 30 s) zeigen den
	  Rest (Meteor weiter unten im Flug bzw. nur noch versteinert + Krater). Jeder Einschlag läuft nur einmal (id).
	- Sounds (SoundController, verzögert und in pcall): meteorFall, meteorImpact, dinoPetrify, dinoRevive.

	Öffentlich (mit PUNKT):
	    ShopFxController.playStrike(payload)   Meteor-Ablauf wie vom Server (z. B. Studio-Test in der Befehlszeile)
	    ShopFxController.showAnnouncement(payload)
	    ShopFxController.isPetrified(): boolean

	Remotes nur über Shared.Net (Net.event / Net.func); der Server legt sie an. Fehlen sie, bleibt alles still.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript)

local Banner = require(script:WaitForChild("Banner") :: ModuleScript)
local Meteor = require(script:WaitForChild("Meteor") :: ModuleScript)
local Petrify = require(script:WaitForChild("Petrify") :: ModuleScript)

local Monetization = (function()
	local ok, result = pcall(function()
		return require(Shared:WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[ShopFx] Config/Monetization nicht geladen: {result}`)
	return {}
end)()

local ShopFxController = {}

local SYSTEM = "Monetization"
local localPlayer = Players.LocalPlayer
local controllersFolder = script.Parent

local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
local sounds = if type(Monetization.sounds) == "table" then Monetization.sounds else {}
local nukeConfig = if type(Monetization.meteorNuke) == "table" then Monetization.meteorNuke else {}

--- Offene Werte (Standard, leicht änderbar; Werte aus Config/Monetization haben Vorrang).
local SETTINGS = {
	bannerDisplayOrder = 40,
	meteorDisplayOrder = 41,
	bannerSeconds = 6,
	fallSeconds = 3,
	knockdownSeconds = 25,
	--- Ton der Einschlag-Geräusche im Kampf (Faktor), damit der Kampf nicht übertönt wird.
	battleVolume = 0.5,
	--- Verzögerung des Versteinerungs-Sounds nach dem Einschlag (Sekunden).
	petrifySoundDelay = 0.3,
}

local seen: { [string]: boolean } = {}
local started = false

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local controllerCache: { [string]: any } = {}

--- Anderen Controller verzögert laden (nil, wenn er fehlt oder kaputt ist).
local function getController(name: string): any
	local cached = controllerCache[name]
	if cached ~= nil then
		return cached
	end
	local module = controllersFolder:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controller = pcall(require, module)
	if ok and type(controller) == "table" then
		controllerCache[name] = controller
		return controller
	end
	return nil
end

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

local function playSound(key: any, opts: { [string]: any }?)
	if type(key) ~= "string" or key == "" then
		return
	end
	local sound = getController("SoundController")
	if sound and type(sound.play) == "function" then
		pcall(sound.play, key, opts)
	end
end

--- Effekt-Sound, im Kampf leiser.
local function playFxSound(key: any)
	playSound(key, if inBattle() then { volume = SETTINGS.battleVolume } else nil)
end

--- true: kein Kamera-Wackeln und kein Bildschirm-Blitz (ui.quietInBattle, Spieler kämpft).
local function isQuiet(): boolean
	return uiConfig.quietInBattle ~= false and inBattle()
end

--- Remote über Shared.Net. Wartet beim ersten Mal bis zu 30 s: nur aus eigenem Thread aufrufen.
local function getRemote(kind: string, name: string): any
	local ok, remote = pcall(if kind == "func" then Net.func else Net.event, SYSTEM, name)
	if ok then
		return remote
	end
	warn(`[ShopFx] Remote {SYSTEM}.{name} fehlt: {tostring(remote)}`)
	return nil
end

--- Ersatz-Einschlagpunkt, falls der Server keinen schickt: LobbySpawn + meteorNuke.impactOffset.
local function fallbackImpact(): Vector3?
	local lobby = Workspace:FindFirstChild("Lobby")
	local spawnPart = if lobby then lobby:FindFirstChild("LobbySpawn", true) else nil
	if spawnPart == nil or not spawnPart:IsA("BasePart") then
		return nil
	end
	local offset = nukeConfig.impactOffset
	local vector = if type(offset) == "table"
		then Vector3.new(tonumber(offset[1]) or 0, tonumber(offset[2]) or 0, tonumber(offset[3]) or 0)
		else Vector3.zero
	return spawnPart.Position + vector
end

---------------------------------------------------------------------------
-- Meteor-Nuke
---------------------------------------------------------------------------
local function petrifyUntil(endsAt: number, animate: boolean)
	Petrify.start(endsAt, {
		animate = animate,
		onRevive = function()
			playSound(sounds.revive)
		end,
	})
	if Petrify.count() > 0 then
		task.delay(if animate then SETTINGS.petrifySoundDelay else 0, function()
			playSound(sounds.petrify)
		end)
	end
end

--- Ein Einschlag (MeteorStrike, Boosts.nuke.active oder GetBoosts). Läuft je id nur einmal.
local function handleStrike(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local fallSeconds = tonumber(payload.fallSeconds) or tonumber(nukeConfig.fallSeconds) or SETTINGS.fallSeconds
	local knockdownSeconds = tonumber(payload.knockdownSeconds)
		or tonumber(nukeConfig.knockdownSeconds)
		or SETTINGS.knockdownSeconds
	local impactAt = tonumber(payload.impactAt)
	if impactAt == nil then
		impactAt = (tonumber(payload.startedAt) or now) + fallSeconds
	end
	local endsAt = tonumber(payload.endsAt) or (impactAt + knockdownSeconds)
	local id = if payload.id ~= nil then tostring(payload.id) else `{impactAt}:{endsAt}`
	if seen[id] then
		return
	end
	seen[id] = true
	if endsAt <= now then
		return -- schon vorbei
	end

	local position = payload.impactPosition
	if typeof(position) ~= "Vector3" then
		position = fallbackImpact()
	end
	local impactIn = impactAt - now
	if position == nil then
		-- Ohne Ort kein Meteor; versteinert wird trotzdem (zum richtigen Zeitpunkt)
		task.delay(math.max(impactIn, 0), function()
			petrifyUntil(endsAt, true)
		end)
		return
	end

	if impactIn > -0.5 then
		-- Anflug (bei spätem Beitritt schon weiter unten), dann Einschlag
		playFxSound(sounds.meteorFall)
		Meteor.run({
			position = position,
			impactIn = math.max(impactIn, 0),
			fallSeconds = fallSeconds,
			endsAt = endsAt,
			quiet = isQuiet,
			onImpact = function()
				playFxSound(sounds.meteorImpact)
				petrifyUntil(endsAt, true)
			end,
		})
	else
		-- Später Beitritt nach dem Einschlag: nur Krater und versteinerte Dinos, ohne Wackeln/Blitz
		local ok, err = pcall(Meteor.crater, position, endsAt)
		if not ok then
			warn(`[ShopFx] Krater: {err}`)
		end
		petrifyUntil(endsAt, false)
	end
end

local function handleBoosts(boosts: any)
	if type(boosts) ~= "table" then
		return
	end
	local inner = if type(boosts.boosts) == "table" then boosts.boosts else boosts
	local nuke = inner.nuke
	if type(nuke) == "table" and type(nuke.active) == "table" then
		handleStrike(nuke.active)
	end
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

--- Meteor-Ablauf mit einem Server-ähnlichen payload (Studio-Test). Fehlende Zeiten: ab jetzt.
function ShopFxController.playStrike(payload: any)
	local p = if type(payload) == "table" then table.clone(payload) else {}
	if p.impactAt == nil and p.startedAt == nil then
		p.startedAt = Workspace:GetServerTimeNow()
	end
	if p.id == nil then
		p.id = `test:{os.clock()}`
	end
	handleStrike(p)
end

function ShopFxController.showAnnouncement(payload: any)
	Banner.push(payload)
end

function ShopFxController.isPetrified(): boolean
	return Petrify.isActive()
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------
function ShopFxController:Init() end

function ShopFxController:Start()
	if started then
		return
	end
	started = true

	Banner.init({
		displayOrder = tonumber(uiConfig.bannerDisplayOrder) or SETTINGS.bannerDisplayOrder,
		seconds = tonumber(uiConfig.bannerSeconds) or SETTINGS.bannerSeconds,
		onShow = function(_entry)
			playSound(sounds.serverLuck)
		end,
	})
	Meteor.init({
		displayOrder = tonumber(uiConfig.meteorDisplayOrder) or SETTINGS.meteorDisplayOrder,
	})

	-- Jedes Remote im eigenen Thread (Net wartet bis zu 30 s, fehlende Remotes blockieren die anderen nicht)
	task.spawn(function()
		local remote = getRemote("event", "Announcement")
		if remote then
			remote.OnClientEvent:Connect(function(payload)
				local ok, err = pcall(Banner.push, payload)
				if not ok then
					warn(`[ShopFx] Announcement: {err}`)
				end
			end)
		end
	end)
	task.spawn(function()
		local remote = getRemote("event", "MeteorStrike")
		if remote then
			remote.OnClientEvent:Connect(function(payload)
				local ok, err = pcall(handleStrike, payload)
				if not ok then
					warn(`[ShopFx] MeteorStrike: {err}`)
				end
			end)
		end
	end)
	task.spawn(function()
		local remote = getRemote("event", "Boosts")
		if remote then
			remote.OnClientEvent:Connect(function(payload)
				local ok, err = pcall(handleBoosts, payload)
				if not ok then
					warn(`[ShopFx] Boosts: {err}`)
				end
			end)
		end
	end)
	-- Später Beitritt: läuft gerade ein Meteor?
	task.spawn(function()
		local remote = getRemote("func", "GetBoosts")
		if remote == nil then
			return
		end
		local ok, response = pcall(function()
			return remote:InvokeServer()
		end)
		if ok then
			local handled, err = pcall(handleBoosts, response)
			if not handled then
				warn(`[ShopFx] GetBoosts: {err}`)
			end
		end
	end)

	-- Stirbt/respawnt die Figur, bleibt alles wie es ist (eigene ScreenGuis mit ResetOnSpawn = false).
end

return ShopFxController
