--!strict
--[[
	DrawUIController/Banners.luau – Server-Ansagen für seltene Züge (Agent 25).

	Draw.Announcement (Server -> alle) wird hier als Banner gezeigt:
	  - gestapelt oben in der Mitte, höchstens Settings.banners.maxVisible gleichzeitig, jede so lange wie
	    der Server sagt (displaySeconds, Standard 6 s); weitere warten (der Server bündelt Legendäre schon).
	  - im Kampf (Spieler-Attribut InBattle) klein am linken Rand, höchstens maxVisibleInBattle – nie über
	    dem Kampf.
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

local C = Settings.colors
local B = Settings.banners

local Banners = {}

local localPlayer = Players.LocalPlayer

local ui: { [string]: any } = {}
local pending: { any } = {}
local held: { { entry: any, at: number } } = {}
local visibleCount = 0
local ctrl: any = nil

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
	return C.accent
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

local pump: () -> ()

--- Icon der Ansage (links im Kreis).
local function bannerEmoji(entry: any, isSecret: boolean): string
	if isSecret then
		return "🌈"
	elseif entry.rarity == "Mythic" then
		return "☄️"
	elseif entry.rarity == "Legendary" then
		return Gui.emoji("star", "⭐")
	end
	return "✨"
end

--- Banner im Roblox-Stil (UI-Stil-Runde 08.12.2026): dunkle Fläche in Seltenheits-Ton, dicker Rand,
--- Icon-Kreis in Seltenheits-Farbe, Seltenheit gross (FredokaOne), Text mit dunklem Rand.
--- Legendär und Mythisch: Rahmen in Seltenheits-Farbe mit Glanz (Kit.shine); Secret: Regenbogen.
local function makeBanner(entry: any, compact: boolean): Frame
	local color = entryColor(entry)
	local isSecret = entry.secret == true or entry.rarity == "Secret"
	local isMythic = entry.rarity == "Mythic"
	local shiny = entry.rarity == "Legendary" or isMythic
	local width = if compact then B.battleWidth else B.width
	local height = if compact then B.battleHeight else (if isSecret then B.height * 1.5 else B.height)
	local frame: Frame = Gui.new("Frame", {
		Name = "Banner",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = if isSecret then Color3.new(1, 1, 1) else C.panelDark:Lerp(color, 0.3),
		BackgroundTransparency = if compact then 0.2 else 0.04,
		BorderSizePixel = 0,
		LayoutOrder = -math.floor(os.clock() * 100),
	})
	Gui.corner(frame, Settings.corner.m)
	local stroke = Gui.stroke(
		frame,
		if isSecret then Color3.new(1, 1, 1) elseif shiny then color else C.outline,
		if compact then Settings.strokeWidth.thin else Settings.strokeWidth.button,
		0
	)
	if isSecret then
		local gradient = Gui.gradient(frame, Gui.rainbowSequence(), 0)
		local strokeGradient = Gui.gradient(stroke, Gui.rainbowSequence(0.5), 0)
		local t = 0
		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function(dt: number)
			if frame.Parent == nil then
				if conn then
					conn:Disconnect()
				end
				return
			end
			t += dt
			gradient.Offset = Vector2.new(math.sin(t * 1.5) * 0.3, 0)
			strokeGradient.Rotation = (t * 120) % 360
		end)
	else
		Gui.gradient(frame, Gui.buttonGradient(), 90)
		local kit = Gui.Kit
		if shiny and kit and type(kit.shine) == "function" then
			-- Glanz läuft um den Rahmen; der Verlauf färbt ihn, darum Grundfarbe weiss
			if pcall(kit.shine, stroke, color) then
				stroke.Color = Color3.new(1, 1, 1)
			end
		end
		if isMythic then
			local t = 0
			local conn: RBXScriptConnection? = nil
			conn = RunService.RenderStepped:Connect(function(dt: number)
				if frame.Parent == nil then
					if conn then
						conn:Disconnect()
					end
					return
				end
				t += dt
				stroke.Transparency = 0.5 - 0.5 * math.sin(t * 6)
			end)
		end
	end
	-- Icon-Kreis links in Seltenheits-Farbe
	local iconSize = height - (if compact then 10 else 14)
	local inset = if compact then 6 else 10
	local circle: Frame = Gui.new("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, inset, 0.5, 0),
		Size = UDim2.fromOffset(iconSize, iconSize),
		BackgroundColor3 = if isSecret then Color3.new(1, 1, 1) else color,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Gui.round(circle)
	Gui.stroke(circle, C.outline, if compact then 1.5 else 2.5, 0)
	Gui.gradient(circle, if isSecret then Gui.rainbowSequence(0.25) else Gui.buttonGradient(), if isSecret then 45 else 90)
	local iconLabel = Gui.label({
		Name = "Emoji",
		Size = UDim2.fromScale(1, 1),
		Text = bannerEmoji(entry, isSecret),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		Parent = circle,
	})
	Gui.textSize(iconLabel, if compact then 20 else 34, 8)
	local textLeft = inset + iconSize + (if compact then 6 else 12)
	local rarityText = tostring(entry.rarityName or entry.rarity or "")
	local tag = Gui.label({
		Name = "Rarity",
		Position = UDim2.new(0, textLeft, 0, if compact then 2 else 4),
		Size = UDim2.new(1, -(textLeft + 10), 0.4, 0),
		Text = string.upper(rarityText) .. (if entry.kind == "bundle" then "  ·  " .. tostring(entry.count or "") .. "×" else ""),
		TextScaled = true,
		TextColor3 = if isSecret then Color3.new(1, 1, 1) else Gui.lighten(color, 0.2),
		Font = Settings.fontTitle,
		Parent = frame,
	})
	Gui.textSize(tag, if compact then 14 else 22, 8)
	Gui.outline(tag, if compact then 1.5 else 2.5)
	local text = Gui.label({
		Name = "Text",
		Position = UDim2.new(0, textLeft, 0.4, if compact then 2 else 4),
		Size = UDim2.new(1, -(textLeft + 10), 0.6, if compact then -4 else -8),
		Text = tostring(entry.text or ""),
		TextScaled = true,
		TextColor3 = C.text,
		Font = Settings.font,
		Parent = frame,
	})
	Gui.textSize(text, if compact then 14 else (if isSecret then 28 else 20), 8)
	Gui.outline(text, if compact then 1 else 1.5)
	return frame
end

local function showBanner(entry: any)
	local compact = inBattle()
	local parent: Frame = if compact then ui.battleList else ui.list
	local frame = makeBanner(entry, compact)
	local scale: UIScale = Gui.new("UIScale", { Scale = 0.6, Parent = frame })
	frame.Parent = parent
	Gui.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	visibleCount += 1
	if entry.secret == true then
		Gui.playSound("announceSecret", 1)
	else
		Gui.playSound("announce", 0.6)
	end
	local seconds = tonumber(entry.displaySeconds) or B.defaultSeconds
	if entry.secret == true then
		seconds += 3
	end
	task.delay(seconds, function()
		local tween = Gui.tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween.Completed:Wait()
		frame:Destroy()
		visibleCount = math.max(visibleCount - 1, 0)
		pump()
	end)
end

pump = function()
	local limit = if inBattle() then B.maxVisibleInBattle else B.maxVisible
	while visibleCount < limit and #pending > 0 do
		-- Secret zuerst, sonst in Ankunftsreihenfolge
		local pick = 1
		for index, entry in pending do
			if entry.secret == true then
				pick = index
				break
			end
		end
		local entry = table.remove(pending, pick)
		if entry then
			showBanner(entry)
		end
	end
end

local function enqueue(entry: any)
	table.insert(pending, entry)
	while #pending > B.maxQueued do
		-- älteste nicht-Secret-Ansage fällt weg
		local dropped = false
		for index, waiting in pending do
			if waiting.secret ~= true then
				table.remove(pending, index)
				dropped = true
				break
			end
		end
		if not dropped then
			table.remove(pending, 1)
		end
	end
	pump()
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

function Banners.init(parent: Instance, controller: any)
	ctrl = controller
	local screen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawAnnouncements",
		DisplayOrder = Settings.displayOrder.banners,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
	ui.screen = screen
	local list: Frame = Gui.new("Frame", {
		Name = "Top",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(B.width, (B.height * 1.5 + 8) * B.maxVisible),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Gui.list(list, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	ui.list = list
	local battleList: Frame = Gui.new("Frame", {
		Name = "Battle",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.42, 0),
		Size = UDim2.fromOffset(B.battleWidth, (B.battleHeight + 6) * B.maxVisibleInBattle),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Gui.list(battleList, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	ui.battleList = battleList

	-- Handy: Banner verkleinern
	local scaleTop: UIScale = Gui.new("UIScale", { Parent = list })
	local scaleBattle: UIScale = Gui.new("UIScale", { Parent = battleList })
	local function rescale()
		local abs = screen.AbsoluteSize
		local s = math.clamp(math.min(abs.X / (B.width + 40), abs.Y / 600), 0.55, 1)
		scaleTop.Scale = s
		scaleBattle.Scale = math.clamp(abs.Y / 600, 0.6, 1)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()

	-- zurückgehaltene eigene Ansagen spätestens nach ownHoldMaxSeconds zeigen
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for index = #held, 1, -1 do
				if now - held[index].at >= B.ownHoldMaxSeconds then
					release(index)
				end
			end
		end
	end)
	localPlayer:GetAttributeChangedSignal("InBattle"):Connect(function()
		pump()
	end)
end

--- Neue Ansage vom Server.
function Banners.handle(entry: any)
	if type(entry) ~= "table" then
		return
	end
	local own = entry.kind == "single" and tonumber(entry.userId) == localPlayer.UserId
	if own then
		-- Die Ansage kommt vor dem Ergebnis an: bis zur eigenen Show zurückhalten (Überraschung)
		table.insert(held, { entry = entry, at = os.clock() })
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
