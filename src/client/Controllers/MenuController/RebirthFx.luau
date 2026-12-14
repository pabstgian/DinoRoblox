--!nonstrict
--[[
	MenuController/RebirthFx.luau – Bildschirm-Effekte des Rebirth- und Welten-Systems (07.12.2026).

	Zwei eigene ScreenGuis (nicht im Menü-ScreenGui DinoMenus), Bänder siehe Config/Rebirth.luau `ui`:
	    "RebirthFx"      DisplayOrder Rebirth.ui.effectDisplayOrder (18)       Vollbild-Effekt nach Rebirth.Done
	    "WorldUnlockFx"  DisplayOrder Rebirth.ui.worldEffectDisplayOrder (17)  Banner "Neue Welt offen!"
	Beide liegen über den Menüs (10–16), unter Zieh-UI (20–29), Kampf-UI (30–39) und Toasts (100).

	    local fx = RebirthFx.new(ctx)
	    fx.rebirthDone(payload)      -- payload = Rebirth.Done { count, factorText, capText, title, body, trophyName? }
	    fx.worldUnlocked(payload)    -- payload = Rebirth.WorldUnlocked { portalId, title, body, ... }
	                                 -- mega fast-paced 08.12.2026: dazu stageId, stage (1..3), name, worldName;
	                                 -- Etappe II/III bekommt ein kleineres, kürzeres Banner (portalId = Welt)

	Eier statt Packs 09.12.2026: Etappen und Glücks-Schwellen entfallen; ein neues Zeitalter geht nach dem Boss des
	vorigen auf. Das Banner nimmt die Farbe aus payload.portalId bzw. payload.age (Lobby.portalLook) und die Ersatz-Titel
	aus SETTINGS (nicht mehr aus Config/Worlds).

	Nur Anzeige. Sounds: rebirthDone, worldUnlock (Config/Sounds.luau, SoundController).
	Im Kampf (Attribut InBattle) wartet der Welten-Effekt, bis der Kampf vorbei ist (die Meldung kommt sofort).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rebirth = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript) -- Rebirth-Bonus 10.12.2026: Faktor-Text
local LobbyConfig = require(ConfigFolder:WaitForChild("Lobby") :: ModuleScript)

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Rebirth-Effekt: Dauer aus Rebirth.ui.effectSeconds (Standard 3). Tippen beendet ihn frühestens nach so vielen Sekunden.
	skipAfterSeconds = 0.8,
	rings = 3,
	rays = 6,
	sparks = 28,
	--- Welten-Effekt: Dauer, Bannergrösse (virtuelle Pixel), Höhe auf dem Bildschirm (Anteil).
	worldSeconds = 3.8,
	worldWidth = 540,
	worldHeight = 136,
	worldY = 0.24,
	--- mega fast-paced 08.12.2026: Etappe II/III (payload.stage > 1) – kleineres, kürzeres Banner ohne Rand-Schein.
	-- STUDIO-TEST: kleines Etappen-Banner gut lesbar ("Neue Etappe offen!" + "Jura II ist offen: …"), stört es beim
	-- Ziehen nicht (geht im Minutentakt auf)?
	stageSeconds = 2.8,
	stageWidth = 420,
	stageHeight = 100,
	--- Eier statt Packs 09.12.2026: Ersatz-Titel, wenn der Server keinen schickt (früher Config/Worlds.texts).
	unlockedTitle = "Neues Zeitalter offen!",
	stageUnlockedTitle = "Neu offen!",
	--- Im Kampf höchstens so lange auf das Kampfende warten (Sekunden), sonst entfällt der Welten-Effekt.
	maxBattleWaitSeconds = 300,
	gold = Color3.fromRGB(255, 205, 80),
	orange = Color3.fromRGB(255, 130, 40),
}

local RebirthFx = {}

function RebirthFx.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local localPlayer = Players.LocalPlayer

	local handle = {}
	local rebirthGui: ScreenGui? = nil
	local worldGui: ScreenGui? = nil
	local rebirthToken = 0
	local worldQueue = {}
	local worldRunning = false

	local function playSound(key: string)
		local sound = ctx.getController("SoundController")
		if sound ~= nil and type(sound.play) == "function" then
			pcall(sound.play, key)
		end
	end

	local function inBattle(): boolean
		return localPlayer:GetAttribute("InBattle") == true
	end

	--- ScreenGui mit Wurzel, die wie das Menü skaliert (Kit.getScale).
	local function makeGui(name: string, order: number): (ScreenGui, Frame)
		local playerGui = localPlayer:WaitForChild("PlayerGui")
		local gui = Instance.new("ScreenGui")
		gui.Name = name
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.DisplayOrder = order
		gui.Parent = playerGui
		local scale = math.max(Kit.getScale(), 0.1)
		local root = Kit.new("Frame", {
			Name = "Root",
			Size = UDim2.fromScale(1 / scale, 1 / scale),
		}, gui)
		Kit.new("UIScale", { Scale = scale }, root)
		return gui, root
	end

	local function tween(inst: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
		local t = TweenService:Create(
			inst,
			TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
			props
		)
		t:Play()
		return t
	end

	---------------------------------------------------------------------------
	-- Rebirth (Vollbild)
	---------------------------------------------------------------------------
	function handle.rebirthDone(payload)
		if type(payload) ~= "table" then
			payload = {}
		end
		rebirthToken += 1
		local token = rebirthToken
		if rebirthGui then
			rebirthGui:Destroy()
			rebirthGui = nil
		end
		local seconds = math.max(tonumber(Rebirth.ui.effectSeconds) or 3, 1)
		local gui, root = makeGui("RebirthFx", Rebirth.ui.effectDisplayOrder)
		rebirthGui = gui

		local group = Kit.new("CanvasGroup", {
			Name = "Group",
			Size = UDim2.fromScale(1, 1),
			GroupTransparency = 0,
		}, root)
		local dim = Kit.new("Frame", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(8, 6, 14),
			BackgroundTransparency = 1,
		}, group)
		tween(dim, 0.2, { BackgroundTransparency = 0.25 })

		-- Strahlen (drehen langsam)
		for i = 1, SETTINGS.rays do
			local ray = Kit.new("Frame", {
				Name = "Ray",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(2200, 26),
				Rotation = (i - 1) * (180 / SETTINGS.rays),
				BackgroundColor3 = SETTINGS.gold,
				BackgroundTransparency = 0.55,
			}, group)
			Kit.new("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, ray)
			tween(ray, seconds, { Rotation = ray.Rotation + 50 }, Enum.EasingStyle.Linear)
		end

		-- Ringe (wachsen nacheinander)
		for i = 1, SETTINGS.rings do
			local ring = Kit.new("Frame", {
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(10, 10),
				corner = Theme.corner.round,
			}, group)
			local stroke = Kit.new("UIStroke", { Color = SETTINGS.gold, Thickness = 8, Transparency = 0 }, ring)
			task.delay((i - 1) * 0.28, function()
				if ring.Parent == nil then
					return
				end
				tween(ring, 1.3, { Size = UDim2.fromOffset(1500, 1500) }, Enum.EasingStyle.Quart)
				tween(stroke, 1.3, { Transparency = 1, Thickness = 2 })
			end)
		end

		-- Funken
		local rng = Random.new()
		for _ = 1, SETTINGS.sparks do
			local size = rng:NextInteger(6, 14)
			local spark = Kit.new("Frame", {
				Name = "Spark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(size, size),
				Rotation = rng:NextNumber(0, 90),
				BackgroundColor3 = SETTINGS.gold:Lerp(SETTINGS.orange, rng:NextNumber()),
				BackgroundTransparency = 0,
			}, group)
			local angle = rng:NextNumber(0, math.pi * 2)
			local distance = rng:NextNumber(260, 620)
			tween(spark, rng:NextNumber(0.9, 1.6), {
				Position = UDim2.new(0.5, math.cos(angle) * distance, 0.45, math.sin(angle) * distance),
				BackgroundTransparency = 1,
				Rotation = spark.Rotation + rng:NextNumber(90, 360),
			})
		end

		-- Blitz
		local flash = Kit.new("Frame", {
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.05,
		}, group)
		tween(flash, 0.6, { BackgroundTransparency = 1 })

		-- Schrift
		local count = tonumber(payload.count)
		local titleText = if type(payload.title) == "string" and payload.title ~= ""
			then payload.title
			else Rebirth.fill(Rebirth.texts.doneTitle, { count = if count then tostring(count) else "" })
		local bodyText = if type(payload.body) == "string" and payload.body ~= ""
			then payload.body
			else Rebirth.fill(Rebirth.texts.doneBody, {
				factor = payload.factorText or "",
				fossilFactor = if type(payload.fossilFactor) == "number" then Luck.formatMultiplier(payload.fossilFactor) else "",
				cap = payload.capText or "",
			})
		local title = Kit.new("TextLabel", {
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.4),
			Size = UDim2.new(0.9, 0, 0, 96),
			Text = titleText,
			Font = Theme.font.black,
			TextSize = 76,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, group)
		Kit.new("UITextSizeConstraint", { MaxTextSize = 76, MinTextSize = 28 }, title)
		Kit.new("UIGradient", {
			Color = ColorSequence.new(SETTINGS.gold, SETTINGS.orange),
			Rotation = 90,
		}, title)
		Kit.new("UIStroke", { Color = Color3.fromRGB(60, 24, 6), Thickness = 3 }, title)
		local pop = Kit.new("UIScale", { Scale = 0.3 }, title)
		tween(pop, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)

		local body = Kit.new("TextLabel", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.4, 60),
			Size = UDim2.new(0.8, 0, 0, 64),
			Text = bodyText,
			Font = Theme.font.bold,
			TextSize = 24,
			TextWrapped = true,
			TextColor3 = Theme.colors.text,
			TextTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, group)
		Kit.new("UIStroke", { Color = Color3.fromRGB(10, 8, 16), Thickness = 2 }, body)
		task.delay(0.35, function()
			if body.Parent then
				tween(body, 0.4, { TextTransparency = 0 })
			end
		end)
		if type(payload.trophyName) == "string" and payload.trophyName ~= "" then
			local trophy = Kit.new("TextLabel", {
				Name = "Trophy",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.4, 130),
				Size = UDim2.new(0.8, 0, 0, 30),
				Text = `Neue Trophäe: {payload.trophyName}`,
				Font = Theme.font.bold,
				TextSize = 20,
				TextColor3 = SETTINGS.gold,
				TextTransparency = 1,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, group)
			task.delay(0.7, function()
				if trophy.Parent then
					tween(trophy, 0.4, { TextTransparency = 0 })
				end
			end)
		end

		-- Tippen beendet den Effekt (nach kurzer Zeit)
		local startedAt = os.clock()
		local function finish(fast: boolean)
			if token ~= rebirthToken or gui.Parent == nil then
				return
			end
			local t = tween(group, if fast then 0.2 else 0.5, { GroupTransparency = 1 })
			t.Completed:Connect(function()
				if gui.Parent then
					gui:Destroy()
				end
				if rebirthGui == gui then
					rebirthGui = nil
				end
			end)
		end
		local catcher = Kit.new("TextButton", {
			Name = "Skip",
			Size = UDim2.fromScale(1, 1),
			Text = "",
			Active = true,
			ZIndex = 5,
		}, root)
		catcher:SetAttribute("AutoClickSound", false)
		catcher.Activated:Connect(function()
			if os.clock() - startedAt >= SETTINGS.skipAfterSeconds then
				finish(true)
			end
		end)

		playSound("rebirthDone")
		-- STUDIO-TEST: Dauer und Ausblenden (Rebirth.ui.effectSeconds) auf Handy und PC ansehen; CanvasGroup im Vollbild ok?
		task.delay(math.max(seconds - 0.5, 0.5), function()
			finish(false)
		end)
	end

	---------------------------------------------------------------------------
	-- Neue Welt (Banner)
	---------------------------------------------------------------------------
	local function portalColor(portalId: any): Color3
		local looks = LobbyConfig.portalLook
		local look = if type(looks) == "table" and type(portalId) == "string" then looks[portalId] else nil
		if type(look) == "table" and typeof(look.color) == "Color3" then
			return look.color
		end
		return Theme.colors.accent
	end

	local function showWorld(payload)
		if worldGui then
			worldGui:Destroy()
			worldGui = nil
		end
		local gui, root = makeGui("WorldUnlockFx", Rebirth.ui.worldEffectDisplayOrder)
		worldGui = gui
		-- portalId = Welt (auch bei Etappen, mega fast-paced 08.12.2026) -> Farbe des Lobby-Portals
		local color = portalColor(payload.portalId or payload.age or payload.ageId)
		-- mega fast-paced 08.12.2026: Etappe II/III kleiner und kürzer (Freischaltung beim Laden = grosses Banner)
		local small = (tonumber(payload.stage) or 1) > 1 and payload.reason ~= "migration"
		local seconds = if small then SETTINGS.stageSeconds else SETTINGS.worldSeconds
		local width = if small then SETTINGS.stageWidth else SETTINGS.worldWidth
		local height = if small then SETTINGS.stageHeight else SETTINGS.worldHeight
		local titleSize = if small then 26 else 34
		local defaultTitle = if small then SETTINGS.stageUnlockedTitle else SETTINGS.unlockedTitle

		-- Rand-Schein in der Portal-Farbe (oben und unten), nur bei einer neuen Welt
		for _, top in (if small then {} else { true, false }) do
			local edge = Kit.new("Frame", {
				Name = "Edge",
				AnchorPoint = Vector2.new(0, if top then 0 else 1),
				Position = UDim2.fromScale(0, if top then 0 else 1),
				Size = UDim2.new(1, 0, 0.22, 0),
				BackgroundColor3 = color,
				BackgroundTransparency = 1,
			}, root)
			Kit.new("UIGradient", {
				Rotation = if top then 90 else -90,
				Transparency = NumberSequence.new(0.35, 1),
			}, edge)
			tween(edge, 0.3, { BackgroundTransparency = 0 })
			task.delay(SETTINGS.worldSeconds - 0.6, function()
				if edge.Parent then
					tween(edge, 0.6, { BackgroundTransparency = 1 })
				end
			end)
		end

		local banner = Kit.new("CanvasGroup", {
			Name = "Banner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, SETTINGS.worldY, -60),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = Theme.colors.window:Lerp(color, 0.25),
			BackgroundTransparency = 0.02,
			GroupTransparency = 1,
			corner = Theme.corner.l,
		}, root)
		Kit.new("UIStroke", { Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
		Kit.new("UISizeConstraint", { MaxSize = Vector2.new(width, height) }, banner)
		local title = Kit.new("TextLabel", {
			Name = "Title",
			Position = UDim2.fromOffset(16, if small then 8 else 12),
			Size = UDim2.new(1, -32, 0, if small then 34 else 44),
			Text = if type(payload.title) == "string" and payload.title ~= "" then payload.title else defaultTitle,
			Font = Theme.font.black,
			TextSize = titleSize,
			TextScaled = true,
			TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, banner)
		Kit.new("UITextSizeConstraint", { MaxTextSize = titleSize, MinTextSize = 16 }, title)
		Kit.new("TextLabel", {
			Name = "Body",
			Position = UDim2.fromOffset(16, if small then 46 else 60),
			Size = UDim2.new(1, -32, 1, if small then -52 else -70),
			Text = if type(payload.body) == "string" then payload.body else "",
			Font = Theme.font.bold,
			TextSize = if small then 16 else 18,
			TextWrapped = true,
			TextColor3 = Theme.colors.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, banner)
		-- Glanz-Streifen läuft einmal über das Banner
		local shine = Kit.new("Frame", {
			Name = "Shine",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(-0.2, 0, 0.5, 0),
			Size = UDim2.new(0, 60, 2, 0),
			Rotation = 20,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.6,
			ZIndex = 3,
		}, banner)
		Kit.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, shine)

		tween(banner, 0.35, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, SETTINGS.worldY) }, Enum.EasingStyle.Back)
		task.delay(0.35, function()
			if shine.Parent then
				tween(shine, 0.9, { Position = UDim2.new(1.2, 0, 0.5, 0) }, Enum.EasingStyle.Sine)
			end
		end)
		playSound("worldUnlock")

		-- STUDIO-TEST: Lage des Banners (unter der HUD-Leiste und den Toasts?) auf Handy quer prüfen.
		task.wait(seconds - 0.5)
		if banner.Parent then
			tween(banner, 0.5, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, SETTINGS.worldY, -40) })
		end
		task.wait(0.6)
		if gui.Parent then
			gui:Destroy()
		end
		if worldGui == gui then
			worldGui = nil
		end
	end

	local function runWorldQueue()
		if worldRunning then
			return
		end
		worldRunning = true
		task.spawn(function()
			while #worldQueue > 0 do
				-- Im Kampf warten (die Meldung kam schon als Toast)
				local waited = 0
				while inBattle() and waited < SETTINGS.maxBattleWaitSeconds do
					task.wait(1)
					waited += 1
				end
				local payload = table.remove(worldQueue, 1)
				if not inBattle() then
					local ok, err = pcall(showWorld, payload)
					if not ok then
						warn(`[Menü] Welten-Effekt fehlgeschlagen: {err}`)
					end
				end
			end
			worldRunning = false
		end)
	end

	function handle.worldUnlocked(payload)
		if type(payload) ~= "table" then
			return
		end
		-- Mehrere Welten kurz nacheinander: höchstens drei Banner in der Schlange.
		if #worldQueue >= 3 then
			table.remove(worldQueue, 1)
		end
		table.insert(worldQueue, payload)
		runWorldQueue()
	end

	return handle
end

return RebirthFx
