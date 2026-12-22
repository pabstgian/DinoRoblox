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
	vorigen auf. Das optionale Banner nutzt dieselbe Tafel wie die aktive PortalGuide-Anzeige.

	Nur Anzeige. Sounds: rebirthDone, worldUnlock (Config/Sounds.luau, SoundController).
	Im Kampf (Attribut InBattle) wartet der Welten-Effekt, bis der Kampf vorbei ist (die Meldung kommt sofort).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Rebirth = require(ConfigFolder:WaitForChild("Rebirth") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript) -- Rebirth-Bonus 10.12.2026: Faktor-Text
local UI = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Rebirth-Effekt: Dauer aus Rebirth.ui.effectSeconds (Standard 3). Tippen beendet ihn frühestens nach so vielen Sekunden.
	skipAfterSeconds = 0.8,
	sparks = 18,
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
	unlockedTitle = "New era open!",
	stageUnlockedTitle = "Now open!",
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
		gui.ScreenInsets = Enum.ScreenInsets.None
		gui.ClipToDeviceSafeArea = false
		rebirthGui = gui

		local group = Kit.new("CanvasGroup", {
			Name = "Group",
			Size = UDim2.fromScale(1, 1),
			GroupTransparency = 0,
		}, root)
		local dim = Kit.new("Frame", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
		}, group)
		Kit.new("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(28, 26, 58), Color3.fromRGB(6, 10, 26)),
			Rotation = 90,
		}, dim)
		tween(dim, 0.2, { BackgroundTransparency = 0.14 })

		-- Nur der Hintergrund reicht unter die Aussparungen. Die Bühne bleibt im
		-- sicheren Bereich. Relative Masse berücksichtigen die Skalierung der Wurzel.
		local stage = Kit.new("Frame", { Name = "Stage" }, group)
		local function placeStage()
			local screen = GuiService:GetInsetArea(Enum.ScreenInsets.None)
			local safe = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
			local offset = safe.Min - screen.Min
			local size = screen.Max - screen.Min
			if size.X > 0 and size.Y > 0 then
				stage.Position = UDim2.fromScale(offset.X / size.X, offset.Y / size.Y)
				stage.Size = UDim2.fromScale(safe.Width / size.X, safe.Height / size.Y)
			end
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeStage)
		placeStage()

		-- Ein warmer Lichtimpuls öffnet sich mit dem Titel. Unter der Schrift bleibt es dunkel.
		local halo = UI.fx.aura(stage, {
			color = SETTINGS.gold:Lerp(SETTINGS.orange, 0.55),
			strength = 0.42,
			stars = 4,
		})
		halo.Position = UDim2.fromScale(0.5, 0.395)
		halo.Size = UDim2.fromScale(0.36, 0.22)
		tween(halo, 0.6, { Size = UDim2.fromScale(0.94, 0.58) }, Enum.EasingStyle.Quart)

		-- Kleine Goldsplitter fliegen auf einer Ellipse auswärts. Die Bahn passt sich dem Bildschirm an.
		local rng = Random.new()
		for i = 1, SETTINGS.sparks do
			local angle = (i + rng:NextNumber(-0.3, 0.3)) * 2 * math.pi / SETTINGS.sparks
			local distance = rng:NextNumber(0.29, 0.46)
			local x, y = math.cos(angle) * distance, math.sin(angle) * distance * 0.81
			local size = rng:NextInteger(4, 9)
			local spark = Kit.new("Frame", {
				Name = "Spark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + x * 0.2, 0.4 + y * 0.2),
				Size = UDim2.fromOffset(size, size),
				Rotation = 45,
				BackgroundColor3 = SETTINGS.gold:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.65)),
				BackgroundTransparency = 0.1,
			}, stage)
			tween(spark, rng:NextNumber(0.9, 1.6), {
				Position = UDim2.fromScale(0.5 + x, 0.4 + y),
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
			})
		end

		-- Schrift
		local count = tonumber(payload.count)
		local titleText = if type(payload.title) == "string" and payload.title ~= ""
			then payload.title
			else Rebirth.fill(Rebirth.texts.doneTitle, { count = if count then tostring(count) else "" })
		local bodyText = if type(payload.body) == "string" and payload.body ~= ""
			then payload.body
			else Rebirth.fill(Rebirth.texts.doneBody, {
				luckFactor = Luck.formatMultiplier(Rebirth.getLuckFactor(count)),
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
		}, stage)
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
		}, stage)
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
				Text = `New trophy: {payload.trophyName}`,
				Font = Theme.font.bold,
				TextSize = 20,
				TextColor3 = SETTINGS.gold,
				TextTransparency = 1,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, stage)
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
	local function showWorld(payload)
		if worldGui then
			worldGui:Destroy()
			worldGui = nil
		end
		local gui, root = makeGui("WorldUnlockFx", Rebirth.ui.worldEffectDisplayOrder)
		worldGui = gui
		-- mega fast-paced 08.12.2026: Etappe II/III kleiner und kürzer (Freischaltung beim Laden = grosses Banner)
		local small = (tonumber(payload.stage) or 1) > 1 and payload.reason ~= "migration"
		local seconds = if small then SETTINGS.stageSeconds else SETTINGS.worldSeconds
		local width = if small then SETTINGS.stageWidth else SETTINGS.worldWidth
		local height = if small then SETTINGS.stageHeight else SETTINGS.worldHeight
		local titleSize = if small then 26 else 34
		local defaultTitle = if small then SETTINGS.stageUnlockedTitle else SETTINGS.unlockedTitle

		local banner = Kit.new("CanvasGroup", {
			Name = "Banner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, SETTINGS.worldY, -60),
			Size = UDim2.fromOffset(width, height),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
		}, root)
		local notice = UI.notice(banner, titleSize, if small then 16 else 18)
		notice.set(
			if type(payload.title) == "string" and payload.title ~= "" then payload.title else defaultTitle,
			if type(payload.body) == "string" then payload.body else "",
			"trophy", UI.Theme.families.blue
		)

		tween(banner, 0.35, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, SETTINGS.worldY) }, Enum.EasingStyle.Back)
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
