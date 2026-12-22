--!strict
--[[
	ModeSelectController – Startbildschirm und Ladebildschirm (20.12.2026, Wunsch des Nutzers).

	Ablauf: Der Ladebalken läuft sofort los, bis das Spiel bereit ist (Map, Figur, Controller, Bilder; höchstens
	SETTINGS.maxSeconds), dann geht der Bildschirm von selbst zu. "Überspringen" schliesst ihn sofort; der Rest lädt dann
	in der Lobby weiter. Ganz unten stehen die ganze Zeit "Handy" und "PC": ohne Klick gilt SETTINGS.defaultMode (Handy),
	ein Klick wechselt sofort und hält das Laden nicht auf. Der gewählte Knopf ist grün.
	Die Wahl geht an Shared/Modules/DeviceMode (Leistung und Grafik). Später wechseln: Einstellungen -> Anzeige ->
	Spiel-Modus. Client.Main startet dieses Modul als erstes und meldet seinen Fortschritt im Attribut "Loaded" (0..1)
	am Ordner Client. Für Spieltests: DeviceMode.set("pc") wechselt ohne Klick.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeviceMode = require(Shared:WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript)
local clientRoot = (script.Parent :: Instance).Parent :: Instance

local ModeSelectController = {}

local SETTINGS = {
	displayOrder = 5000, -- über Kampf, Ei-Show und Tutorial
	title = "Dinosaurs",
	defaultMode = "phone" :: DeviceMode.Mode, -- gilt, solange der Spieler nichts wählt
	button = Vector2.new(250, 78),
	gap = 24,
	loadingHeight = 68, -- Text und Ladebalken über den Knöpfen
	loadingGap = 22, -- Abstand zwischen Ladebalken und Knöpfen
	bottom = 0.07, -- Abstand der Knöpfe vom unteren Rand (Anteil der Höhe)
	minSeconds = 4, -- so lange bleibt der Ladebildschirm mindestens (Zeit für die Wahl Handy/PC)
	maxSeconds = 25, -- danach geht es auf jeden Fall los
	fadeSeconds = 0.35,
	skip = Vector2.new(250, 58), -- Knopf "Überspringen" über dem Ladebalken
	-- Action-Bilder im Hintergrund (rbxassetid://...), wechseln sich ab; Start ist zufällig.
	-- Noch nicht geladen: ruhiger dunkler Hintergrund. 20.12.2026 (Wunsch des Nutzers): der grüne Hintergrund mit
	-- laufendem T-Rex blitzte vor dem ersten Bild kurz auf und ist weg.
	pictures = {
		"rbxassetid://105772497008545", -- Arena
		"rbxassetid://127357086678974", -- Ozean
		"rbxassetid://116002776282591", -- Eis gegen Feuer
		"rbxassetid://95327293195252", -- Meteor
	} :: { string },
	pictureSeconds = 5, -- so lange steht ein Bild
	pictureFade = 0.8,
}

local CHOICES: { { mode: DeviceMode.Mode, text: string } } = {
	{ mode = "phone", text = "Phone" },
	{ mode = "pc", text = "PC" },
}

local started = false

--- Action-Bilder: zeigt reihum alle geladenen Bilder und blendet weich über. Läuft, bis der Startbildschirm weg ist.
local function runPictures(back: GuiObject)
	local count = #SETTINGS.pictures
	if count == 0 then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = "Pictures"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.ZIndex = 0
	holder.Parent = back
	local images: { ImageLabel } = {}
	-- Fläche im Format 16:9, die den Schirm ganz füllt. Auf breiten Schirmen (Handy) fällt vor allem unten etwas weg,
	-- wo die Knöpfe liegen.
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.AnchorPoint = Vector2.new(0.5, 0.1)
	canvas.Position = UDim2.fromScale(0.5, 0.1)
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BackgroundTransparency = 1
	canvas.ZIndex = 1
	canvas.Parent = holder
	for i, id in SETTINGS.pictures do
		local image = Instance.new("ImageLabel")
		image.Name = `Picture{i}`
		image.AnchorPoint = Vector2.new(0.5, 0.1)
		image.Position = UDim2.fromScale(0.5, 0.1)
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.ScaleType = Enum.ScaleType.Crop
		image.Image = id
		image.ImageTransparency = 1
		image.Parent = canvas
		images[i] = image
	end
	-- Bild füllt immer den ganzen Schirm: breiter als 16:9 zählt die Breite, sonst die Höhe
	local function cover()
		local size = holder.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local wide = size.X / size.Y / (16 / 9)
		canvas.Size = UDim2.fromScale(math.max(1, 1 / wide), math.max(1, wide))
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(cover)
	cover()
	-- Dunkler Verlauf oben und unten, damit Titel und Knöpfe lesbar bleiben
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.ZIndex = 10
	shade.Parent = holder
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.25, 1),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	gradient.Parent = shade

	task.spawn(function()
		local index = math.random(count)
		local current: ImageLabel? = nil
		-- IsLoaded bleibt bei unsichtbaren Bildern false, darum zählt die Meldung von PreloadAsync
		local loaded: { [ImageLabel]: boolean } = {}
		local fade = TweenInfo.new(SETTINGS.pictureFade)
		for i = 0, count - 1 do
			-- Startbild zuerst laden
			local image = images[(index - 1 + i) % count + 1]
			task.spawn(function()
				pcall(function()
					ContentProvider:PreloadAsync({ image }, function(_, status)
						if status == Enum.AssetFetchStatus.Success then
							loaded[image] = true
						end
					end)
				end)
			end)
		end
		while holder:IsDescendantOf(game) do
			-- Nächstes Bild, das schon da ist
			local nextImage: ImageLabel? = nil
			for i = 0, count - 1 do
				local k = (index - 1 + i) % count + 1
				if loaded[images[k]] and images[k] ~= current then
					nextImage = images[k]
					index = k % count + 1
					break
				end
			end
			if nextImage then
				-- Roblox lädt ein Bild erst, wenn es einen Hauch sichtbar ist: so lange bleibt das alte stehen
				nextImage.Size = UDim2.fromScale(1, 1)
				nextImage.ImageTransparency = 0.99
				local since = os.clock()
				while not nextImage.IsLoaded and os.clock() - since < 3 do
					task.wait()
				end
				if not nextImage.IsLoaded then
					nextImage.ImageTransparency = 1
					continue
				end
				local old = current
				current = nextImage
				nextImage.ZIndex = 2
				if old then
					old.ZIndex = 1
				end
				TweenService:Create(nextImage, fade, { ImageTransparency = 0 }):Play()
				-- Langsamer Zoom, damit das Bild lebt
				TweenService:Create(nextImage, TweenInfo.new(SETTINGS.pictureSeconds + SETTINGS.pictureFade, Enum.EasingStyle.Linear),
					{ Size = UDim2.fromScale(1.07, 1.07) }):Play()
				TweenService:Create(shade, fade, { BackgroundTransparency = 0 }):Play()
				task.wait(SETTINGS.pictureFade)
				if old then
					old.ImageTransparency = 1
				end
				task.wait(SETTINGS.pictureSeconds - SETTINGS.pictureFade)
			else
				task.wait(0.1)
			end
		end
	end)
end

--- Fortschritt 0..1 aus dem, was wirklich noch fehlt.
local function makeProgress(): () -> number
	local folderName = "MapNeu"
	pcall(function()
		folderName = (require :: any)(Shared.Config.Map).folderName
	end)
	local queueMax = 1
	return function(): number
		local done = 0
		if game:IsLoaded() then
			done += 0.2
		end
		if Workspace:FindFirstChild(folderName) then
			done += 0.15
		end
		local character = Players.LocalPlayer.Character
		if character and character:FindFirstChild("HumanoidRootPart") then
			done += 0.05
		end
		done += 0.35 * math.clamp(tonumber(clientRoot:GetAttribute("Loaded")) or 0, 0, 1)
		local queue = ContentProvider.RequestQueueSize
		queueMax = math.max(queueMax, queue)
		-- Ein kleiner Rest (nachgeladene Klänge) hält den Start nicht auf
		done += 0.25 * (if queue <= 8 then 1 else 1 - queue / queueMax)
		return done
	end
end

local function build()
	local Kit = (require :: any)((clientRoot :: any).UIStyle.Kit)
	local Theme = Kit.Theme
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "ModeSelect"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.DisplayOrder = SETTINGS.displayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- CanvasGroup: am Ende blendet alles zusammen aus
	local group = Instance.new("CanvasGroup")
	group.Name = "Group"
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.Parent = gui
	-- Fängt alle Eingaben ab, damit dahinter nichts ausgelöst wird
	local back = Kit.new("TextButton", {
		Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.colors.white, BackgroundTransparency = 0,
		Text = "", Selectable = false, Modal = true,
		gradient = { top = Theme.hex("#22303F"), bottom = Theme.hex("#0C1219") },
	}, group)
	back:SetAttribute("AutoClickSound", false)

	local title = Kit.text({
		text = SETTINGS.title, font = "title", size = 64, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.07), Size = UDim2.fromOffset(700, 78),
	}, back)
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title

	local bar = Kit.new("Frame", {
		Name = "Bottom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1 - SETTINGS.bottom),
		Size = UDim2.fromOffset(SETTINGS.button.X * 2 + SETTINGS.gap,
			SETTINGS.loadingHeight + SETTINGS.loadingGap + SETTINGS.button.Y),
	}, back)
	local scale = Instance.new("UIScale")
	scale.Parent = bar
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local wanted = Theme.computeScale(size, Kit.isTouch())
		scale.Scale = math.min(wanted, size.X * 0.92 / bar.Size.X.Offset)
		titleScale.Scale = math.min(wanted, size.X * 0.92 / 520)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local choices = Kit.new("Frame", {
		Name = "Choices", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, SETTINGS.button.Y),
	}, bar)
	local buttons: { [string]: any } = {}
	for i, choice in CHOICES do
		buttons[choice.mode] = Kit.button({
			parent = choices, name = choice.text, text = choice.text, color = "inactive",
			size = SETTINGS.button, textSize = 36,
			position = UDim2.fromOffset((i - 1) * (SETTINGS.button.X + SETTINGS.gap), 0),
			onClick = function()
				DeviceMode.set(choice.mode)
			end,
		})
	end
	local function paintChoice()
		local mode = DeviceMode.get()
		for id, button in buttons do
			button.setColor(if id == mode then "confirm" else "inactive")
		end
	end
	paintChoice()

	local loading = Kit.new("Frame", { Name = "Loading", Size = UDim2.new(1, 0, 0, SETTINGS.loadingHeight) }, bar)
	local label = Kit.text({ text = "Loading … 0%", size = 26, Size = UDim2.new(1, 0, 0, 34) }, loading)
	local track = Kit.new("Frame", {
		Name = "Track", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = Theme.colors.field, BackgroundTransparency = 0, corner = 15,
		stroke = { color = Theme.colors.outline, thickness = 3 },
	}, loading)
	local fill = Kit.new("Frame", {
		Name = "Fill", Size = UDim2.new(0, 30, 1, 0), BackgroundColor3 = Theme.colors.accent,
		BackgroundTransparency = 0, corner = 15,
	}, track)
	local skipped = false
	local skip = Kit.button({
		parent = loading, name = "Skip", text = "Skip", color = "info",
		size = SETTINGS.skip, textSize = 26,
		position = UDim2.new(0.5, -SETTINGS.skip.X / 2, 0, -SETTINGS.skip.Y - 14),
		onClick = function()
			skipped = true
		end,
	})

	gui.Parent = playerGui
	fit()
	runPictures(back)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = skip.button
	end
	local off = DeviceMode.onChosen(paintChoice)
	task.spawn(function()
		local begin = os.clock()
		local shown = 0
		local okProgress, progress = pcall(makeProgress)
		while not skipped do
			local dt = RunService.Heartbeat:Wait()
			local passed = os.clock() - begin
			local goal = if okProgress then progress() else 1
			if passed > SETTINGS.maxSeconds then
				goal = 1
			end
			goal = math.min(goal, passed / SETTINGS.minSeconds)
			-- Läuft nur vorwärts und füllt sich weich
			shown = math.max(shown, math.min(goal, shown + dt * 1.2))
			fill.Size = UDim2.new(shown, math.floor(30 * (1 - shown)), 1, 0)
			label.Text = `Loading … {math.floor(shown * 100 + 0.001)}%`
			if shown >= 0.999 then
				break
			end
		end
		off()
		-- 20.12.2026: Funnel "Loading Finished" (Server FunnelService)
		task.spawn(function()
			pcall(function()
				local Net = (require :: any)(Shared:WaitForChild("Net"))
				Net.event("Funnel", "Loaded"):FireServer()
			end)
		end)
		back.Modal = false
		back.Active = false
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		TweenService:Create(group, TweenInfo.new(SETTINGS.fadeSeconds), { GroupTransparency = 1 }):Play()
		task.wait(SETTINGS.fadeSeconds)
		gui:Destroy()
	end)
end

function ModeSelectController:Init()
	if started then
		return -- Client.Main ruft Init einmal vorab und einmal in der normalen Runde auf
	end
	started = true
	if DeviceMode.hasChosen() then
		return
	end
	-- Gilt ab sofort, damit schon das Laden im leichten Modus läuft; die Knöpfe unten wechseln jederzeit
	DeviceMode.set(SETTINGS.defaultMode)
	task.spawn(function()
		local ok, err = pcall(build)
		if not ok then
			-- Es gilt SETTINGS.defaultMode; das Spiel bleibt spielbar
			warn(`[ModeSelect] Startbildschirm konnte nicht gebaut werden: {err}`)
			local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
			local rest = gui and gui:FindFirstChild("ModeSelect")
			if rest then
				rest:Destroy()
			end
		end
	end)
end

return ModeSelectController
