--!strict
--[[
	DrawUIController/Banners.luau – Server-Ansagen für seltene Züge (Agent 25).

	Draw.Announcement (Server -> alle) zeigt oben einen Fund mit Seltenheit und Dino.
	Die gemeinsame Warteschlange mit Shop-Ansagen hält den Platz im Spiel frei.
	Im Kampf bleibt der Hinweis klein am linken Rand.
	  - Secret: grosses Regenbogen-Banner, Regenbogenstrahl in der Welt beim Spieler, der es gezogen hat,
	    und die Musik stoppt kurz (für alle Spieler auf dem Server, jeder Client macht das lokal).
	  - Eigene Ansagen (userId = ich) werden zurückgehalten, bis die eigene Show die Karte aufgedeckt hat
	    (sonst würde das Banner die Überraschung verraten). Höchstens ownHoldMaxSeconds.

	Musik-Erkennung (für Agent 27 / Lobby-Musik): angehalten werden laufende Loop-Sounds in SoundService,
	alle Sounds mit CollectionService-Tag bzw. Attribut "Music" (Settings.secret.musicTag). Während der
	Stille ist SoundService-Attribut "DrawSecretSilence" = true (lokal).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

-- Nur das Darstellungsmodul laden, nicht den Shop-Controller selbst.
local Banner = require(script.Parent.Parent:WaitForChild("ShopFxController"):WaitForChild("Banner") :: ModuleScript)
local B = Settings.banners

local Banners = {}

local localPlayer = Players.LocalPlayer

local screen: ScreenGui? = nil
local held: { { entry: any } } = {}

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function inBattle(): boolean
	return localPlayer:GetAttribute("InBattle") == true
end

local function entryColor(entry: any): Color3
	if typeof(entry.color) == "Color3" then
		return entry.color
	end
	return Settings.colors.accent
end

---------------------------------------------------------------------------
-- Musik anhalten (Secret)
---------------------------------------------------------------------------

local pausedSounds: { [Sound]: boolean } = {}
local silenceUntil = 0
local silenceThread: thread? = nil

local function isMusic(sound: Sound): boolean
	if CollectionService:HasTag(sound, Settings.secret.musicTag) or sound:GetAttribute(Settings.secret.musicTag) == true then
		return true
	end
	-- Hintergrundmusik: Loop-Sound direkt in SoundService (nicht unsere eigenen Effekt-Sounds)
	return sound.Looped and sound:IsDescendantOf(SoundService) and not (sound.Parent and sound.Parent.Name == "DrawUISounds")
end

local function resumeMusic()
	for sound in pausedSounds do
		if sound.Parent ~= nil and not sound.IsPlaying then
			pcall(function()
				sound:Resume()
			end)
		end
	end
	table.clear(pausedSounds)
	SoundService:SetAttribute("DrawSecretSilence", nil)
	silenceThread = nil
end

--- Hält die Musik für `seconds` an (verlängert eine laufende Stille). Nur lokal.
function Banners.stopMusic(seconds: number?)
	if inBattle() and not Settings.secret.stopMusicInBattle then
		return
	end
	local duration = seconds or Settings.secret.musicPauseSeconds
	silenceUntil = math.max(silenceUntil, os.clock() + duration)
	SoundService:SetAttribute("DrawSecretSilence", true)
	local candidates: { Instance } = SoundService:GetDescendants()
	for _, tagged in CollectionService:GetTagged(Settings.secret.musicTag) do
		table.insert(candidates, tagged)
	end
	for _, inst in candidates do
		if inst:IsA("Sound") and inst.IsPlaying and isMusic(inst) then
			pausedSounds[inst] = true
			inst:Pause()
		end
	end
	if silenceThread == nil then
		silenceThread = task.spawn(function()
			while os.clock() < silenceUntil do
				task.wait(0.25)
			end
			resumeMusic()
		end)
	end
end

---------------------------------------------------------------------------
-- Regenbogenstrahl in der Welt (Secret)
---------------------------------------------------------------------------

local function rootPartOf(userId: number?): BasePart?
	if type(userId) ~= "number" then
		return nil
	end
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

--- Baut einen hohen Regenbogenstrahl beim Spieler (lokal, ohne Physik), folgt ihm, blendet aus.
local function worldBeam(userId: number?)
	local root = rootPartOf(userId)
	if root == nil then
		return
	end
	local S = Settings.secret
	local folder: Folder = Gui.new("Folder", { Name = "DrawSecretBeam", Parent = Workspace })
	local function makePart(size: Vector3, transparency: number): Part
		return Gui.new("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Size = size,
			Transparency = transparency,
			Parent = folder,
		})
	end
	-- STUDIO-TEST: Höhe/Breite des Strahls und Sichtbarkeit aus der Ferne prüfen
	local core = makePart(Vector3.new(S.beamHeight, S.beamWidth, S.beamWidth), 0.1)
	local outer = makePart(Vector3.new(S.beamHeight, S.beamWidth * 2.2, S.beamWidth * 2.2), 0.65)
	local rings: { Part } = {}
	for index = 1, 3 do
		local ring = makePart(Vector3.new(0.6, S.beamWidth * (2 + index * 1.5), S.beamWidth * (2 + index * 1.5)), 0.5)
		table.insert(rings, ring)
	end
	local light: PointLight = Gui.new("PointLight", { Range = 60, Brightness = 4, Parent = core })
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local age = os.clock() - started
		local currentRoot = rootPartOf(userId)
		local base = if currentRoot then currentRoot.Position - Vector3.new(0, 3, 0) else core.Position - Vector3.new(0, S.beamHeight / 2, 0)
		local upright = CFrame.Angles(0, 0, math.rad(90))
		local hue = (age * 0.4) % 1
		local fade = if age > S.beamSeconds - 2 then math.clamp((age - (S.beamSeconds - 2)) / 2, 0, 1) else 0
		core.CFrame = CFrame.new(base + Vector3.new(0, S.beamHeight / 2, 0)) * upright
		outer.CFrame = core.CFrame
		core.Color = Color3.fromHSV(hue, 0.6, 1)
		outer.Color = Color3.fromHSV((hue + 0.33) % 1, 0.8, 1)
		core.Transparency = 0.1 + 0.9 * fade
		outer.Transparency = 0.65 + 0.35 * fade
		light.Color = core.Color
		for index, ring in rings do
			local phase = ((age * 0.5 + index / 3) % 1)
			ring.CFrame = CFrame.new(base + Vector3.new(0, 1 + phase * 40, 0)) * upright
			ring.Color = Color3.fromHSV((hue + index * 0.2) % 1, 0.8, 1)
			ring.Transparency = math.clamp(0.3 + phase * 0.7 + fade, 0, 1)
		end
		if age >= S.beamSeconds then
			if connection then
				connection:Disconnect()
			end
			folder:Destroy()
		end
	end)
end

---------------------------------------------------------------------------
-- Banner
---------------------------------------------------------------------------

local function enqueue(entry: any)
	local secret = entry.secret == true or entry.rarity == "Secret"
	local heading = tostring(entry.rarityName or entry.rarity or "Dino")
	if entry.kind == "bundle" and entry.count then
		heading = `{entry.count}× {heading}`
	end
	local color = entryColor(entry)
	-- 19.12.2026: kurzer Text (die Seltenheit steht schon im Titel), damit die kleine Karte lesbar bleibt
	local detail = tostring(entry.text or "")
	if entry.kind == "single" and entry.displayName and entry.dinoName then
		local variant = if entry.variant ~= nil and entry.variant ~= "None" and entry.variantName then `{entry.variantName}-` else ""
		detail = `{entry.displayName}: {variant}{entry.dinoName}`
	end
	local icon = if secret then "eggRare" elseif entry.rarity == "Godly" then "team"
		elseif entry.rarity == "Mythic" then "eggHatch" else "eggGolden"
	Banner.draw({
		host = screen,
		title = heading,
		detail = detail,
		icon = icon,
		family = { top = Gui.lighten(color, 0.32), bottom = Gui.darken(color, 0.15) },
		rainbow = if secret then Gui.rainbowSequence() else nil,
		seconds = (tonumber(entry.displaySeconds) or B.defaultSeconds) + (if secret then 2 else 0),
		maxQueued = B.maxQueued,
		width = B.width,
		height = if secret then B.height * 1.2 else B.height,
		battleWidth = B.battleWidth,
		phoneScale = B.phoneScale,
		onShow = function()
			Gui.playSound(if secret then "announceSecret" else "announce", if secret then 1 else 0.6)
		end,
	})
end

--- Spezial-Effekte einer Ansage (Secret: Musik stoppt, Regenbogenstrahl in der Welt).
local function specialEffects(entry: any)
	if entry.stopMusic == true then
		Banners.stopMusic()
	end
	if entry.rainbowBeam == true then
		task.spawn(worldBeam, tonumber(entry.userId))
	end
end

local function release(index: number)
	local item = table.remove(held, index)
	if item then
		specialEffects(item.entry)
		enqueue(item.entry)
	end
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function Banners.init(parent: Instance, _controller: any)
	if screen and screen.Parent then
		return
	end
	screen = Gui.new("ScreenGui", {
		Name = "DrawAnnouncements",
		DisplayOrder = Settings.displayOrder.banners,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
end

--- Neue Ansage vom Server.
function Banners.handle(entry: any)
	if type(entry) ~= "table" then
		return
	end
	local own = entry.kind == "single" and tonumber(entry.userId) == localPlayer.UserId
	if own then
		-- Die Ansage kommt vor dem Ergebnis an: bis zur eigenen Show zurückhalten (Überraschung)
		local item = { entry = entry }
		table.insert(held, item)
		task.delay(B.ownHoldMaxSeconds, function()
			local index = table.find(held, item)
			if index then release(index) end
		end)
		return
	end
	specialEffects(entry)
	enqueue(entry)
end

--- Die eigene Show hat eine Karte aufgedeckt: passende zurückgehaltene Ansage freigeben.
function Banners.onCardRevealed(card: any)
	if type(card) ~= "table" then
		return
	end
	for index, item in held do
		local entry = item.entry
		if entry.dinoId == card.dinoId and entry.rarity == card.rarity then
			release(index)
			return
		end
	end
end

--- Eigene, zurückgehaltene Ansagen sofort freigeben (z. B. wenn die Show nicht läuft).
function Banners.releaseOwn()
	for index = #held, 1, -1 do
		release(index)
	end
end

return Banners
