--!strict
--[[
	SoundController – Musik und Effekt-Sounds auf dem Client. Doku: docs/systeme/Sound.md.
	Sound-IDs und Lautstärken: src/shared/Config/Sounds.luau (alle Plätze leer = stumm).

	VERTRAG (mit PUNKT aufrufen; andere Controller laden ihn verzögert und mit pcall)
	    SoundController.play(key, opts?)        Effekt aus Config/Sounds.list. opts = { volume = Faktor,
	                                            pitch = Faktor, parent = BasePart/Attachment (3D-Klang) }.
	                                            Rückgabe: Sound oder nil. Leerer Platz: still, kein Fehler.
	    SoundController.click()                 Knopf-Klick (UI/Kit)
	    SoundController.playMusic(key, opts?)   Musik wechseln, mit Überblendung. opts = { fade, fadeIn }
	    SoundController.stopMusic(opts?)        Musik ausblenden. opts = { fade = Sekunden }
	    SoundController.setVolume(kind, v)      kind = "master" | "music" | "sfx", v = 0..1
	    SoundController.getVolume(kind): number
	    SoundController.hasSound(key): boolean  true, wenn der Platz eine ID hat

	AUTOMATISCH
	    - Lobby-Musik ausserhalb des Kampfes, Kampf-Musik solange das Spieler-Attribut "InBattle" true ist
	      (setzt BattleService). Nach dem Kampf setzt die Lobby-Musik nach music.afterBattleDelaySeconds ein.
	    - Musik-Sounds tragen den CollectionService-Tag "Music": die Secret-Ansage der Zieh-UI
	      (DrawUIController/Banners.luau) hält sie damit kurz an. Während der Stille (SoundService-Attribut
	      DrawSecretSilence) startet keine neue Lobby-Musik.
	    - Lautstärke: MenuController/State settings.masterVolume / musicVolume / sfxVolume (0..1), sonst Standard
	      aus Config/Sounds.defaultVolume. Die Zieh-UI-Sounds (SoundService.DrawUISounds) hängen an der
	      Effekt-Gruppe. Regler im Einstellungsfenster (MenuController/Windows/Settings.luau), wirkt live.
	    - Klick-Sound für alle Knöpfe (Config/Sounds.autoClick, Fehler-Runde C): jeder GuiButton im PlayerGui
	      spielt bei Activated "click". Ausnahme: Attribut AutoClickSound = false (Kit spielt selbst; Kombo-Kreise,
	      Block, Super, Vollbild-Fänger) oder Attribut Disabled = true.

	Instanzen (nur lokal): SoundService.GameMusicGroup / GameSfxGroup (SoundGroup), SoundService.GameSounds
	(Ordner mit Music und Sfx).
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundController = {}

local localPlayer = Players.LocalPlayer

---------------------------------------------------------------------------
-- Konfiguration (fehlt sie, bleibt alles still)
---------------------------------------------------------------------------

local function loadConfig(): any
	local shared = ReplicatedStorage:WaitForChild("Shared", 15)
	local configFolder = shared and shared:WaitForChild("Config", 15)
	local module = configFolder and configFolder:WaitForChild("Sounds", 15)
	if module == nil or not module:IsA("ModuleScript") then
		warn("[Sound] Config/Sounds fehlt: alles bleibt still.")
		return nil
	end
	local ok, result = pcall(require, module :: ModuleScript)
	if not ok or type(result) ~= "table" or type(result.list) ~= "table" then
		warn(`[Sound] Config/Sounds konnte nicht geladen werden: {tostring(result)}`)
		return nil
	end
	return result
end

local Config: any = loadConfig()

local MUSIC: any = (Config and Config.music) or {}
local SFX: any = (Config and Config.sfx) or {}
local AUTO_CLICK: any = (Config and Config.autoClick) or {}
local AUTO_CLICK_ATTRIBUTE: string = AUTO_CLICK.attribute or "AutoClickSound"

local MUSIC_TAG: string = MUSIC.tag or "Music"
local BATTLE_ATTRIBUTE: string = MUSIC.battleAttribute or "InBattle"
local SILENCE_ATTRIBUTE = "DrawSecretSilence" -- setzt DrawUIController/Banners.luau
local DRAW_FOLDER_NAME = "DrawUISounds" -- legt DrawUIController/Gui.luau an

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local volumes: { [string]: number } = { master = 1, music = 0.5, sfx = 0.9 }
if Config and type(Config.defaultVolume) == "table" then
	for kind, value in Config.defaultVolume do
		if type(value) == "number" then
			volumes[kind] = math.clamp(value, 0, 1)
		end
	end
end

local musicGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil
local rootFolder: Folder? = nil
local musicFolder: Folder? = nil
local sfxFolder: Folder? = nil

local warnedKeys: { [string]: boolean } = {}
local lastPlayed: { [string]: number } = {}
local activeCount = 0
local cinematicDepth = 0

local currentMusic = {
	key = nil :: string?,
	sound = nil :: Sound?,
	--- Sound ist angelegt, wartet aber auf das Ende der Secret-Stille.
	waiting = false,
}
local battleToken = 0
local lastInBattle: boolean? = nil
local menuState: any = nil
local started = false

---------------------------------------------------------------------------
-- Instanzen
---------------------------------------------------------------------------

local function makeGroup(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing ~= nil and existing:IsA("SoundGroup") then
		return existing :: SoundGroup
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Parent = SoundService
	return group
end

local function makeFolder(name: string, parent: Instance): Folder
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Folder") then
		return existing :: Folder
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function applyVolumes()
	-- Keep the player's settings intact while a cutscene owns the local mix.
	local master = if cinematicDepth > 0 then 0 else (volumes.master or 1)
	if musicGroup ~= nil then
		musicGroup.Volume = master * (volumes.music or 0)
	end
	if sfxGroup ~= nil then
		sfxGroup.Volume = master * (volumes.sfx or 0)
	end
end

local function ensureInstances()
	if musicGroup == nil or musicGroup.Parent == nil then
		musicGroup = makeGroup("GameMusicGroup")
	end
	if sfxGroup == nil or sfxGroup.Parent == nil then
		sfxGroup = makeGroup("GameSfxGroup")
	end
	if rootFolder == nil or rootFolder.Parent == nil then
		rootFolder = makeFolder("GameSounds", SoundService)
	end
	local root = rootFolder :: Folder
	if musicFolder == nil or musicFolder.Parent ~= root then
		musicFolder = makeFolder("Music", root)
	end
	if sfxFolder == nil or sfxFolder.Parent ~= root then
		sfxFolder = makeFolder("Sfx", root)
	end
	applyVolumes()
end

--- Suppress both existing and newly requested game sounds. The cutscene has
--- its own audio output and reads the live master/SFX settings via getVolume.
function SoundController.beginCinematic(): () -> ()
	cinematicDepth += 1
	ensureInstances()
	local released = false
	return function()
		if not released then
			released = true
			cinematicDepth -= 1
			applyVolumes()
		end
	end
end

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

--- Eintrag aus Config/Sounds.list. Unbekannter Schlüssel: einmal warnen (Tippfehler im Code), dann still.
local function entryOf(key: string): any
	if Config == nil then
		return nil
	end
	local entry = Config.list[key]
	if entry == nil and not warnedKeys[key] then
		warnedKeys[key] = true
		warn(`[Sound] Unbekannter Sound-Platz "{key}" (src/shared/Config/Sounds.luau).`)
	end
	return entry
end

local function idOf(entry: any): string
	if entry == nil or Config == nil then
		return ""
	end
	return Config.normalizeId(entry.id)
end

local function inBattle(): boolean
	return localPlayer ~= nil and localPlayer:GetAttribute(BATTLE_ATTRIBUTE) == true
end

local function silenced(): boolean
	return SoundService:GetAttribute(SILENCE_ATTRIBUTE) == true
end

---------------------------------------------------------------------------
-- Effekte
---------------------------------------------------------------------------

export type PlayOptions = {
	volume: number?,
	pitch: number?,
	parent: Instance?,
}

--- Spielt einen Effekt. Leerer oder unbekannter Platz, Abklingzeit oder zu viele Sounds: nil, still.
function SoundController.play(key: string, opts: PlayOptions?): Sound?
	if cinematicDepth > 0 or type(key) ~= "string" then
		return nil
	end
	local entry = entryOf(key)
	local id = idOf(entry)
	if id == "" then
		return nil
	end
	local o: PlayOptions = opts or {}
	local now = os.clock()
	local cooldown = tonumber(entry.cooldown) or tonumber(SFX.defaultCooldown) or 0
	local last = lastPlayed[key]
	if cooldown > 0 and last ~= nil and now - last < cooldown then
		return nil
	end
	if activeCount >= (tonumber(SFX.maxActive) or 24) then
		return nil
	end
	lastPlayed[key] = now
	ensureInstances()

	local pitch = o.pitch or 1
	local variation = tonumber(entry.pitchVariation) or 0
	if variation > 0 then
		pitch *= 1 + (math.random() * 2 - 1) * variation
	end
	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = id
	sound.Volume = (tonumber(entry.volume) or 1) * (o.volume or 1)
	sound.PlaybackSpeed = pitch
	sound.SoundGroup = sfxGroup
	local highCut = tonumber(entry.highCut)
	if highCut ~= nil and highCut > 0 then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 0
		eq.MidGain = -highCut / 4
		eq.HighGain = -highCut
		eq.Parent = sound
	end
	local reverb = tonumber(entry.reverb)
	if reverb ~= nil and reverb > 0 then
		local hall = Instance.new("ReverbSoundEffect")
		hall.DecayTime = reverb
		hall.Density, hall.Diffusion = 1, 1
		hall.DryLevel, hall.WetLevel = 0, -3
		hall.Parent = sound
	end
	local parent = o.parent
	sound.Parent = if parent ~= nil and parent.Parent ~= nil then parent else sfxFolder

	activeCount += 1
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		activeCount -= 1
		sound:Destroy()
	end
	sound.Ended:Connect(finish)
	task.delay(tonumber(SFX.cleanupSeconds) or 20, finish)
	-- 11.12.2026: Platz mit maxSeconds wird nach so vielen Sekunden ausgeblendet (fadeSeconds) und beendet
	local maxSeconds = tonumber(entry.maxSeconds)
	if maxSeconds ~= nil and maxSeconds > 0 then
		local fade = math.max(tonumber(entry.fadeSeconds) or 0.5, 0)
		task.spawn(function()
			-- 22.12.2026: erst zählen, wenn der Ton wirklich läuft. Vorher war ein kurzer Ton (Geschenk) manchmal
			-- schon wieder weg, bevor er geladen war.
			local waited = 0
			while not done and sound.TimePosition <= 0 and waited < 5 do
				waited += task.wait()
			end
			task.wait(maxSeconds)
			if done then
				return
			end
			if fade > 0 then
				TweenService:Create(sound, TweenInfo.new(fade), { Volume = 0 }):Play()
				task.delay(fade, finish)
			else
				finish()
			end
		end)
	end
	sound:Play()
	return sound
end

--- Knopf-Klick (UI/Kit.button und Kit.new mit onClick).
function SoundController.click(): Sound?
	return SoundController.play("click")
end

--[[
	Klick-Haken (Fehler-Runde C): jeder GuiButton im PlayerGui klickt bei Activated, ohne dass die Kampf-UI,
	die Zieh-UI oder das Tutorial jeden Knopf einzeln anfassen. Das Attribut wird erst beim Klick gelesen
	(Knöpfe dürfen es auch nach dem Einhängen setzen). Schwache Tabelle: zerstörte Knöpfe fallen heraus.
]]
local hookedButtons: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hookButton(inst: Instance)
	if hookedButtons[inst] or not inst:IsA("GuiButton") then
		return
	end
	hookedButtons[inst] = true
	local button = inst :: GuiButton
	button.Activated:Connect(function()
		if button:GetAttribute(AUTO_CLICK_ATTRIBUTE) == false or button:GetAttribute("Disabled") == true then
			return
		end
		SoundController.click()
	end)
end

local function connectAutoClick()
	if AUTO_CLICK.enabled == false or localPlayer == nil then
		return
	end
	task.spawn(function()
		local playerGui = localPlayer:WaitForChild("PlayerGui", 30)
		if playerGui == nil then
			warn("[Sound] PlayerGui fehlt: kein Klick-Sound für Knöpfe ausserhalb von UI/Kit.")
			return
		end
		-- Erst verbinden, dann den Bestand durchgehen (hookedButtons verhindert doppelte Haken).
		playerGui.DescendantAdded:Connect(hookButton)
		for _, inst in playerGui:GetDescendants() do
			hookButton(inst)
		end
	end)
end

--- true, wenn der Platz eine ID hat (sonst ist er stumm).
function SoundController.hasSound(key: string): boolean
	if Config == nil or type(key) ~= "string" then
		return false
	end
	return idOf(Config.list[key]) ~= ""
end

---------------------------------------------------------------------------
-- Musik
---------------------------------------------------------------------------

export type MusicOptions = {
	--- Ausblenden der alten Musik (Sekunden).
	fade: number?,
	--- Einblenden der neuen Musik (Sekunden).
	fadeIn: number?,
}

local function fadeOutAndDestroy(sound: Sound, seconds: number)
	if seconds <= 0 or not sound.IsPlaying then
		sound:Destroy()
		return
	end
	local tween = TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = 0 })
	tween.Completed:Connect(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function startMusicSound(sound: Sound, fadeIn: number)
	if sound.Parent == nil then
		return
	end
	local target = tonumber(sound:GetAttribute("TargetVolume")) or 1
	if fadeIn > 0 then
		sound.Volume = 0
		sound:Play()
		TweenService:Create(sound, TweenInfo.new(fadeIn, Enum.EasingStyle.Linear), { Volume = target }):Play()
	else
		sound.Volume = target
		sound:Play()
	end
end

--- Wechselt die Musik (nil = Stille). Läuft derselbe Platz schon, passiert nichts.
function SoundController.playMusic(key: string?, opts: MusicOptions?)
	local o: MusicOptions = opts or {}
	local current = currentMusic.sound
	if key ~= nil and key == currentMusic.key and current ~= nil and current.Parent ~= nil then
		return
	end
	if current ~= nil then
		fadeOutAndDestroy(current, o.fade or tonumber(MUSIC.fadeOutSeconds) or 1)
	end
	currentMusic.key = key
	currentMusic.sound = nil
	currentMusic.waiting = false
	if key == nil then
		return
	end
	local entry = entryOf(key)
	local id = idOf(entry)
	if id == "" then
		return -- leerer Platz: Stille
	end
	ensureInstances()
	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = id
	sound.Looped = entry.looped ~= false
	sound.Volume = 0
	sound.SoundGroup = musicGroup
	sound:SetAttribute("TargetVolume", tonumber(entry.volume) or 1)
	sound:SetAttribute(MUSIC_TAG, true)
	CollectionService:AddTag(sound, MUSIC_TAG)
	sound.Parent = musicFolder
	currentMusic.sound = sound
	-- Secret-Stille der Zieh-UI: neue Musik erst danach (im Kampf hält die Zieh-UI nichts an).
	if MUSIC.waitForSecretSilence ~= false and silenced() and not inBattle() then
		currentMusic.waiting = true
		return
	end
	startMusicSound(sound, o.fadeIn or tonumber(MUSIC.fadeInSeconds) or 0)
end

--- Blendet die Musik aus. Die automatische Musik setzt beim nächsten Wechsel Lobby/Kampf wieder ein.
function SoundController.stopMusic(opts: MusicOptions?)
	SoundController.playMusic(nil, opts)
end

--- Schlüssel der laufenden Musik (oder nil).
function SoundController.getMusic(): string?
	return currentMusic.key
end

local function onSilenceChanged()
	if silenced() or not currentMusic.waiting then
		return
	end
	currentMusic.waiting = false
	local sound = currentMusic.sound
	if sound ~= nil and sound.Parent ~= nil and not sound.IsPlaying then
		startMusicSound(sound, tonumber(MUSIC.fadeInSeconds) or 0)
	end
end

--- Lobby / Kampf: reagiert nur auf echte Wechsel des Attributs InBattle.
local function onBattleChanged()
	local now = inBattle()
	if now == lastInBattle then
		return
	end
	local wasInBattle = lastInBattle
	lastInBattle = now
	battleToken += 1
	local token = battleToken
	if now then
		SoundController.playMusic(MUSIC.battleKey or "battleMusic")
		return
	end
	if wasInBattle == true then
		-- Kampf vorbei: Kampf-Musik aus, Sieg/Niederlage hören lassen, dann Lobby-Musik.
		if currentMusic.key == (MUSIC.battleKey or "battleMusic") then
			SoundController.stopMusic({ fade = tonumber(MUSIC.endOfBattleFadeSeconds) or 0.6 })
		end
		task.delay(tonumber(MUSIC.afterBattleDelaySeconds) or 0, function()
			if token == battleToken and not inBattle() then
				SoundController.playMusic(MUSIC.lobbyKey or "lobbyMusic")
			end
		end)
	else
		SoundController.playMusic(MUSIC.lobbyKey or "lobbyMusic")
	end
end

---------------------------------------------------------------------------
-- Lautstärke
---------------------------------------------------------------------------

local function settingKeyOf(kind: string): string?
	local keys = Config and Config.settingsKeys
	if type(keys) == "table" and type(keys[kind]) == "string" then
		return keys[kind]
	end
	return nil
end

--- Liest die Menü-Einstellungen (MenuController/State "settings"). Fehlende Schlüssel: Standard bleibt.
local function readSettings(settings: any)
	if type(settings) ~= "table" then
		return
	end
	for kind in volumes do
		local settingKey = settingKeyOf(kind)
		local value = if settingKey ~= nil then settings[settingKey] else nil
		if type(value) == "number" then
			volumes[kind] = math.clamp(value, 0, 1)
		end
	end
	applyVolumes()
end

--- kind = "master" | "music" | "sfx", value = 0..1. Schreibt auch in die Menü-Einstellungen (falls vorhanden).
function SoundController.setVolume(kind: string, value: number)
	if volumes[kind] == nil or type(value) ~= "number" then
		return
	end
	volumes[kind] = math.clamp(value, 0, 1)
	applyVolumes()
	local settingKey = settingKeyOf(kind)
	if menuState ~= nil and settingKey ~= nil and type(menuState.setSetting) == "function" then
		pcall(menuState.setSetting, settingKey, volumes[kind])
	end
end

function SoundController.getVolume(kind: string): number
	return volumes[kind] or 0
end

--- MenuController/State verzögert laden (gehört Agent 28; fehlt es, gelten die Standardwerte).
local function connectMenuState()
	task.spawn(function()
		for _ = 1, 20 do
			local menu = script.Parent:FindFirstChild("MenuController")
			local stateModule = menu and menu:FindFirstChild("State")
			if stateModule ~= nil and stateModule:IsA("ModuleScript") then
				local ok, state = pcall(require, stateModule :: ModuleScript)
				if ok and type(state) == "table" and type(state.get) == "function" then
					menuState = state
					readSettings(state.get("settings"))
					if type(state.on) == "function" then
						pcall(state.on, "settings", readSettings)
					end
					return
				end
			end
			task.wait(3)
		end
	end)
end

--- Zieh-UI-Sounds (DrawUIController/Gui.luau, Ordner SoundService.DrawUISounds) an die Effekt-Gruppe hängen.
-- STUDIO-TEST: Gui.playSound startet den Sound sofort; die Gruppe wird erst im ChildAdded-Ereignis gesetzt
-- (verzögerte Signale). Prüfen, dass Zieh-Sounds bei Effekt-Lautstärke 0 wirklich stumm sind.
local function adoptDrawFolder(folder: Instance)
	local function adopt(child: Instance)
		if child:IsA("Sound") and sfxGroup ~= nil then
			child.SoundGroup = sfxGroup
		end
	end
	for _, child in folder:GetChildren() do
		adopt(child)
	end
	folder.ChildAdded:Connect(adopt)
end

local function preloadAll()
	if Config == nil or Config.preload == false then
		return
	end
	local list: { Instance } = {}
	for _, entry in Config.list do
		local id = idOf(entry)
		if id ~= "" then
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(list, sound)
		end
	end
	if #list == 0 then
		return
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	for _, sound in list do
		sound:Destroy()
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function SoundController:Init()
	ensureInstances()
end

function SoundController:Start()
	if started then
		return
	end
	started = true
	ensureInstances()
	connectMenuState()
	-- STUDIO-TEST: Klick in Kampf-Lobby, Ergebnis-Fenster und Zieh-UI hörbar; Kombo-Kreise, Block und Super ohne
	-- Klick; Kit-Knöpfe klicken genau einmal (nicht doppelt).
	connectAutoClick()

	local drawFolder = SoundService:FindFirstChild(DRAW_FOLDER_NAME)
	if drawFolder ~= nil then
		adoptDrawFolder(drawFolder)
	end
	SoundService.ChildAdded:Connect(function(child: Instance)
		if child.Name == DRAW_FOLDER_NAME and child:IsA("Folder") then
			adoptDrawFolder(child)
		end
	end)
	SoundService:GetAttributeChangedSignal(SILENCE_ATTRIBUTE):Connect(onSilenceChanged)

	if localPlayer ~= nil then
		-- STUDIO-TEST: BattleService setzt "InBattle" beim Beitritt auf false; nil zählt wie false (Lobby).
		localPlayer:GetAttributeChangedSignal(BATTLE_ATTRIBUTE):Connect(onBattleChanged)
	end
	onBattleChanged()

	task.spawn(preloadAll)
end

return SoundController
