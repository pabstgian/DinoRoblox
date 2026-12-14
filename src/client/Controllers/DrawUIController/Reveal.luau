--!strict
--[[
	DrawUIController/Reveal.luau – Bühne für das Aufdecken gezogener Karten (Agent 25).

	Jedes Draw.Result (Ei-Kauf, Auto Open, Geschenk) kommt hier in eine Warteschlange. Die Bühne zeigt:
	  - 1 Karte: Karte in der Mitte, Show ihrer Seltenheit (RarityShow), dann Varianten-Effekt (VariantFx).
	  - mehrere Karten (Triple Open, Packs): Karten verdeckt im Raster; gewöhnliche drehen sich am Platz,
	    ab Settings.spotlightFromOrder (Selten) kommt die Karte für ihre Show in die Mitte und danach zurück.
	    Reihenfolge: von häufig nach selten (das Beste zuletzt).

	Überspringen: Tippen/Klicken irgendwo, Knopf "Überspringen", Leertaste/Enter, Controller A/B.
	  Die laufende Show bricht ab (Thread wird beendet), alles Vorübergehende wird zurückgesetzt und die
	  Karte sofort offen gezeigt. Bei mehreren Karten deckt Überspringen alle restlichen auf.
	Schnell-Modus: kürzere Shows (Settings.speed.fast) – mit Gamepass Fast Open (abschaltbar), bei Auto Open
	  und wenn sich Ergebnisse stauen. Legendär und seltener laufen nie kürzer als Settings.speed.fastMinForEvent.

	Der Server ist die Quelle: Die Karten sind schon gespeichert, bevor das Ergebnis hier ankommt. Die Bühne
	zeigt nur an und schickt nie selbst etwas (ausser "Nochmal öffnen" über ctrl.requestDraw).

	Eier statt Packs 09.12.2026: Ein Ei-Kauf kommt als source "Pack" mit eggId (= packId) (Config/Eggs.luau). Die Leiste
	zeigt "🥚 Ei-Name" (result.eggName bzw. packName, sonst Eggs.displayName); "Nochmal öffnen" kauft dasselbe Ei mit derselben
	Anzahl nochmal (ctrl.requestDraw(eggId, count), Knopf-Zustand über ctrl.getDrawButtonState(eggId)). Gratis-Züge
	(source "Draw") gibt es nicht mehr.

	Ei-Kino 11.12.2026: Es erscheint keine Karte mehr. Jeder Dino schlüpft aus einem Ei (CardView dinoOnly, Ei in der Farbe des
	gekauften Eis) mit der Show seiner Seltenheit aus EggShow.luau; im Raster öffnen sich kleine Eier am Platz (EggShow.quick).
	Jede Show endet spätestens nach Settings.maxShowSeconds (10 s).

	Reveal.init(screenParent, ctrl)   einmal
	Reveal.push(result)               Ergebnis anzeigen (Auto Open unter Settings.autoBigRevealFromOrder:
	                                  nur Liste, Rückgabe false)
	Reveal.skip(), primaryAction(), secondaryAction(), isVisible(), setPaused(bool), closeAll()
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EggModel = require(ReplicatedStorage.Shared.Modules.EggModel)
local Eggs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript)

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)
local CardView = require(script.Parent:WaitForChild("CardView") :: ModuleScript)
local RarityShow = require(script.Parent:WaitForChild("RarityShow") :: ModuleScript)
local HatchLight = require(script.Parent:WaitForChild("HatchLight") :: ModuleScript)
local EggShow = require(script.Parent:WaitForChild("EggShow") :: ModuleScript)
local VariantFx = require(script.Parent:WaitForChild("VariantFx") :: ModuleScript)

local C = Settings.colors
local BASE_DIM = .56

local Reveal = {}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

type Job = {
	result: any,
	cards: { any },
	source: string,
	portal: string?,
	--- mega fast-paced 08.12.2026: Etappe des Zugs (Draw.Result.stage, z. B. "Jura_2"); "Nochmal ziehen" zieht dort.
	stage: string?,
	--- Eier statt Packs 09.12.2026: Ei-ID eines Ei-Kaufs (packId), nur dann gibt es "Nochmal öffnen".
	egg: string?,
	useFallback: boolean?,
	maxOrder: number,
}

type Slot = {
	view: any,
	holder: Frame,
	holderBack: Frame,
	holderFront: Frame,
	holderScale: UIScale,
	cell: Frame?,
	ctx: any,
}

local ctrl: any = nil
local ui: { [string]: any } = {}
local queue: { Job } = {}
local runner: thread? = nil
local paused = false
local visible = false
local closeRequested = false

local current: {
	job: Job?,
	slots: { Slot },
	phase: string, -- "idle" | "show" | "done"
	activeCtx: any,
	skipAll: boolean,
	holdSkip: boolean,
	advance: boolean,
} = {
	job = nil,
	slots = {},
	phase = "idle",
	activeCtx = nil,
	skipAll = false,
	holdSkip = false,
	advance = false,
}

local stepConnection: RBXScriptConnection? = nil

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:sub(1, 7) == "Gamepad"
end

--- Eier statt Packs 09.12.2026: Ei-ID eines Ergebnisses (eggId, sonst altes Feld packId), nur bekannte Eier.
local function eggIdOf(result: any): string?
	for _, field in { "eggId", "packId" } do
		local value = result[field]
		if type(value) == "string" and Eggs.get(value) ~= nil then
			return value
		end
	end
	return nil
end

local function orderOf(card: any): number
	return tonumber(card.rarityOrder) or 1
end

local function call(name: string, ...: any): any
	if ctrl and type(ctrl[name]) == "function" then
		local ok, result = pcall(ctrl[name], ...)
		if ok then
			return result
		end
		warn(`[DrawUI] ctrl.{name}: {result}`)
	end
	return nil
end

--- Wartet bis zu `seconds`, endet früher, wenn check() true liefert.
local function waitUntil(seconds: number, check: () -> boolean)
	local elapsed = 0
	while elapsed < seconds do
		if check() then
			return
		end
		elapsed += task.wait()
	end
end

local function clearChildren(frame: Instance)
	for _, child in frame:GetChildren() do
		child:Destroy()
	end
end

---------------------------------------------------------------------------
-- Aufbau der Bühne
---------------------------------------------------------------------------

local function layoutGrid()
	local grid: Frame = ui.grid
	local layout: UIGridLayout = ui.gridLayout
	local count = 0
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			count += 1
		end
	end
	if count == 0 then
		return
	end
	local abs = grid.AbsoluteSize
	local gap = math.clamp(abs.Y * 0.03, 6, 18)
	-- Welle C 08.12.2026: Spaltenzahl mit den grössten Karten wählen (bei Gleichstand die kleinere = gleichmässige
	-- Reihen, z. B. 8 Karten 4 + 4 statt 5 + 3) und fest setzen (FillDirectionMaxCells). Vorher füllte das
	-- UIGridLayout die Reihe, so weit der Platz reichte (8 Karten am PC: 7 + 1).
	local bestCols, bestW, bestH = 1, 10, 10
	for cols = 1, math.min(count, Settings.gridMaxPerRow) do
		local rows = math.ceil(count / cols)
		local cellH = (abs.Y - gap * (rows - 1)) / rows
		local cellW = cellH * Settings.hatchGridAspect
		if cellW * cols + gap * (cols - 1) > abs.X then
			cellW = (abs.X - gap * (cols - 1)) / cols
			cellH = cellW / Settings.hatchGridAspect
		end
		if cellH > bestH + 0.5 then
			bestCols, bestW, bestH = cols, cellW, cellH
		end
	end
	layout.FillDirectionMaxCells = bestCols
	layout.CellSize = UDim2.fromOffset(math.max(bestW, 10), math.max(bestH, 10))
	layout.CellPadding = UDim2.fromOffset(gap, gap)
end

-- Decoration stays inside the existing buttons. Keep focus, cooldown and purchase handlers intact.
local function candy(button: TextButton)
	local ink = Color3.fromHex("090810")
	Gui.stroke(button,ink,3)
	local studs = Gui.new("ImageLabel",{
		Name = "Studs", Size = UDim2.fromScale(1,1), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(68,68),
		Image = "rbxassetid://125433956941261", ImageTransparency = 1, -- 14.12.2026: Noppen aus (Wunsch des Nutzers), vorher .68
		ZIndex = 10, Parent = button,
	})
	Gui.corner(studs,Settings.corner.m)
	local rim = Gui.new("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(3,3),
		Size = UDim2.new(1,-6,1,-9), ZIndex = 11, Parent = button,
	})
	Gui.corner(rim,Settings.corner.m-2)
	Gui.stroke(rim,Color3.new(1,1,1),2,.55)
	local caption = Gui.label({
		Name = "Caption", AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.48), Size = UDim2.fromScale(.89,.7),
		Text = button.Text, TextScaled = true, TextWrapped = false, Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.new(1,1,1), TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 13, Parent = button,
	})
	caption.FontFace = Font.new("rbxasset://fonts/families/Nunito.json",Enum.FontWeight.Heavy)
	Gui.textSize(caption,26,10)
	Gui.outline(caption,3,ink)
	button.TextTransparency = 1
	button.TextStrokeTransparency = 1
	button:GetPropertyChangedSignal("Text"):Connect(function()
		caption.Text = button.Text
	end)
end

local function build(parent: Instance)
	local screen: ScreenGui = Gui.new("ScreenGui", {
		Name = "DrawReveal",
		DisplayOrder = Settings.displayOrder.reveal,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = parent,
	})
	ui.screen = screen
	local root: Frame = Gui.new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = screen })
	ui.root = root
	ui.bg = Gui.new("Frame", {
		Name = "Dim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.2, 1.2), -- grösser, damit Wackeln keine Ränder zeigt
		BackgroundColor3 = C.outline, -- dunkles Blau statt Schwarz (Theme)
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = root,
	})
	ui.sky = Gui.new("Frame", {
		Name = "Sky",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.2, 1.2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = root,
	})
	ui.fxBack = Gui.new("Frame", { Name = "FxBack", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = root })
	ui.grid = Gui.new("Frame", {
		Name = "Grid",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(0.92, 0.66),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = root,
	})
	ui.gridLayout = Gui.new("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Parent = ui.grid,
	})
	ui.grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutGrid)
	-- Grosse Karte in der Mitte (UI-Stil-Runde 08.12.2026): oben Platz für den Schriftzug (y 0.09),
	-- unten für die Leiste. Ei-Kino 11.12.2026: quadratische Bühne für Ei und Dino (Settings.hatchAspect).
	ui.spot = Gui.new("Frame", {
		Name = "Spotlight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(.96, 0.745),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = root,
	})
	Gui.new("UIAspectRatioConstraint", {
		AspectRatio = Settings.hatchAspect,
		DominantAxis = Enum.DominantAxis.Height,
		Parent = ui.spot,
	})
	ui.fxFront = Gui.new("Frame", { Name = "FxFront", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 7, Parent = root })
	ui.titleLayer = Gui.new("Frame", { Name = "Titles", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8, Parent = root })

	-- Tippen irgendwo = überspringen
	local tap: TextButton = Gui.new("TextButton", {
		Name = "TapCatcher",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ZIndex = 9,
		Parent = root,
	})
	-- Fehler-Runde C: kein allgemeiner Klick-Sound beim Überspringen (die Enthüllung hat eigene Sounds).
	tap:SetAttribute("AutoClickSound", false)
	tap.Activated:Connect(function()
		Reveal.tap()
	end)

	-- Leiste unten (Roblox-Stil: grosse Knöpfe mit Icon, Glück als Pille)
	local bar: Frame = Gui.new("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, .5),
		Position = UDim2.fromScale(.5,.926),
		Size = UDim2.new(0.96, 0, 0, 64),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = root,
	})
	ui.bar = bar
	Gui.new("UISizeConstraint", { MaxSize = Vector2.new(960, 64), Parent = bar })
	Gui.list(bar, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	ui.info = Gui.label({
		Name = "Info",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = "",
		TextColor3 = C.text,
		TextSize = 20,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Settings.fontTitle,
		BackgroundColor3 = C.panelDark,
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 10,
		Parent = bar,
	})
	Gui.round(ui.info)
	Gui.outline(ui.info, 2.5, Color3.new(0,0,0))
	Gui.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), Parent = ui.info })
	ui.info.FontFace = Font.new("rbxasset://fonts/families/Nunito.json",Enum.FontWeight.Heavy)
	ui.info.TextStrokeColor3 = C.outline
	ui.info.TextStrokeTransparency = 0.1
	ui.fastButton = Gui.button({
		Name = "Fast",
		LayoutOrder = 2,
		Size = UDim2.new(0, 132, 0, 52),
		BackgroundColor3 = C.locked,
		AutoButtonColor = false,
		TextSize = 20,
		ZIndex = 10,
		Parent = bar,
	}, function()
		call("setFastMode", not call("isFastMode"))
		Reveal.refreshBar()
	end)
	ui.skipButton = Gui.button({
		Name = "Skip",
		LayoutOrder = 3,
		Size = UDim2.new(0, 210, 0, 52),
		BackgroundColor3 = C.secondary,
		AutoButtonColor = false,
		Text = "Überspringen",
		ZIndex = 10,
		Parent = bar,
	}, function()
		Reveal.skip()
	end)
	ui.continueButton = Gui.button({
		Name = "Continue",
		LayoutOrder = 4,
		Size = UDim2.new(0, 170, 0, 56),
		BackgroundColor3 = C.info,
		AutoButtonColor = false,
		Text = "Weiter",
		TextSize = 22,
		ZIndex = 10,
		Parent = bar,
	}, function()
		Reveal.continue()
	end)
	local again = Gui.button({
		Name = "Again",
		LayoutOrder = 5,
		Size = UDim2.new(0, 250, 0, 56),
		AutoButtonColor = false,
		Text = "Nochmal öffnen",
		TextSize = 22,
		ZIndex = 10,
		ClipsDescendants = true,
		Parent = bar,
	}, function()
		Reveal.again()
	end)
	ui.againButton = again
	ui.againFill = Gui.new("Frame", {
		Name = "Cooldown",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = again,
	})
	Gui.corner(ui.againFill, Settings.corner.m)

	ui.skipButton.BackgroundColor3 = Color3.fromHex("FF4264")
	ui.continueButton.BackgroundColor3 = Color3.fromHex("27ADFF")
	for _, button in { ui.skipButton,ui.continueButton,ui.againButton,ui.fastButton } do
		candy(button)
	end
	ui.uiScale = Gui.new("UIScale", { Parent = bar })
	local function rescale()
		local abs = screen.AbsoluteSize
		local compact = abs.X < 780
		ui.info.Visible = ui.info.Text ~= "" and not compact
		ui.uiScale.Scale = math.clamp(math.min(abs.X / (if compact then 612 else 960), abs.Y / 510), .45, 1.3)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()
end

---------------------------------------------------------------------------
-- Leiste
---------------------------------------------------------------------------

function Reveal.refreshBar()
	if ui.bar == nil then
		return
	end
	local phase = current.phase
	local job = current.job
	local hasFast = call("hasFastOpen") == true
	local fastOn = call("isFastMode") == true
	ui.fastButton.Visible = hasFast
	ui.fastButton.Text = Gui.emoji("boost", "⚡") .. (if fastOn then " AN" else " AUS")
	ui.fastButton.BackgroundColor3 = if fastOn then C.good else C.locked
	ui.skipButton.Visible = phase == "show"
	ui.continueButton.Visible = phase == "done"
	-- Eier statt Packs 09.12.2026: nur nach einem eigenen Ei-Kauf (nicht Auto Open, nicht Geschenk)
	ui.againButton.Visible = phase == "done" and job ~= nil and job.source == "Pack" and job.egg ~= nil
	-- Weniger Text: Glück als Pille, Warnung nur bei fast vollem Inventar
	local info = ""
	local nearFull = false
	if job then
		local count = #job.cards
		local parts = {}
		-- Welle C 08.12.2026: bei Packs den Pack-Namen zeigen (Münzen-Packs kommen mit portal = nil, jede Karte
		-- trägt ihre Welt in card.portal; makeSlot/CardView nehmen dann die Welt der Karte für Rückseite und Rahmen).
		-- STUDIO-TEST: Enthüllung eines Münzen-Packs (portal = nil) mit Karten aus mehreren Welten ansehen.
		-- Eier statt Packs 09.12.2026: Ei-Name (auch bei Auto Open) mit 🥚
		local eggInfo = if job.egg then Eggs.get(job.egg) else nil
		if eggInfo ~= nil then
			local name = eggInfo.displayName
			for _, field in { "eggName", "packName" } do
				local value = job.result[field]
				if type(value) == "string" and value ~= "" then
					name = value
					break
				end
			end
			table.insert(parts, name)
		elseif (job.source == "Pack" or job.source == "PackReward") and type(job.result.packName) == "string" then
			table.insert(parts, Gui.emoji("pack", "🎴") .. " " .. job.result.packName)
		end
		if type(job.result.luckText) == "string" then
			table.insert(parts, Gui.emoji("luck", "🍀") .. " " .. job.result.luckText)
		end
		if type(job.result.wanted) == "number" and job.result.wanted > count and job.source ~= "Pack" and job.source ~= "PackReward" then
			table.insert(parts, Gui.emoji("inventory", "🎒") .. " Fast voll!")
			nearFull = true
		end
		info = table.concat(parts, "   ")
	end
	ui.info.Text = info
	ui.info.Visible = info ~= "" and ui.screen.AbsoluteSize.X >= 780
	ui.info.TextColor3 = if nearFull then C.warning else C.text
end

local function updateAgainButton()
	local button: TextButton = ui.againButton
	if not button.Visible then
		return
	end
	local job = current.job
	local state = if job then call("getDrawButtonState", job.egg) else nil
	if type(state) ~= "table" then
		return
	end
	local count = if job then #job.cards else 1
	local suffix = if count > 1 and state.enabled then ` ×{count}` else ""
	button.Text = (state.againLabel or "Nochmal öffnen") .. suffix
	button.BackgroundColor3 = if state.enabled then Color3.fromHex("58DF3F") else C.locked
	ui.againFill.Size = UDim2.fromScale(math.clamp(1 - (state.progress or 1), 0, 1), 1)
end

local function selectDefaultButton()
	if not usingGamepad() then
		return
	end
	if ui.againButton.Visible then
		GuiService.SelectedObject = ui.againButton
	elseif ui.continueButton.Visible then
		GuiService.SelectedObject = ui.continueButton
	elseif ui.skipButton.Visible then
		GuiService.SelectedObject = ui.skipButton
	end
end

---------------------------------------------------------------------------
-- Sichtbarkeit
---------------------------------------------------------------------------

-- The avatar is directly behind the hatch. Hide it on this client and restore
-- the original modifiers even when a reveal is skipped or interrupted.
local hiddenLayers: {Frame} = {}
local masked: {[BasePart]:number} = {}
local function maskCharacter()
	local character = game:GetService("Players").LocalPlayer.Character
	if not character then return end
	for _,v in character:GetDescendants() do
		if v:IsA("BasePart") then
			masked[v]=v.LocalTransparencyModifier
			v.LocalTransparencyModifier=1
		end
	end
end
local function setVisible(on: boolean)
	if visible == on then
		return
	end
	visible = on
	ui.screen.Enabled = on
	if on then
		maskCharacter()
		-- Keep the real park behind the hatch. Preserve the previous menu and scroll state.
		for _,name in {"UIStyle_hud","UIStyle_menus","DinoTutorial","EggPreview"} do
			local screen = ui.screen.Parent:FindFirstChild(name)
			local root = screen and screen:FindFirstChild("Root")
			if root and root:IsA("Frame") and root.Visible then
				root.Visible = false
				table.insert(hiddenLayers,root)
			end
		end
		ui.bg.BackgroundTransparency = 1
		Gui.tween(ui.bg, 0.25, { BackgroundTransparency = BASE_DIM })
		if stepConnection == nil then
			stepConnection = RunService.RenderStepped:Connect(function(dt: number)
				for _, slot in current.slots do
					slot.view:step(dt)
				end
				updateAgainButton()
			end)
		end
	else
		for _, layer in hiddenLayers do
			if layer.Parent then layer.Visible = true end
		end
		table.clear(hiddenLayers)
		for v,prior in masked do
			if v.Parent and v.LocalTransparencyModifier==1 then v.LocalTransparencyModifier=prior end
		end
		table.clear(masked)
		if stepConnection then
			stepConnection:Disconnect()
			stepConnection = nil
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(ui.screen) then
			GuiService.SelectedObject = nil
		end
	end
	call("onRevealVisibleChanged", on)
end

---------------------------------------------------------------------------
-- Karten
---------------------------------------------------------------------------

--- Ei-Kino: Farbe und Akzent des Eis, aus dem der Dino schlüpft (gekauftes Ei, sonst Standard in CardView).
local function eggColorsOf(eggId: string?): (Color3?, Color3?)
	local egg = if eggId then Eggs.get(eggId) else nil
	if type(egg) ~= "table" then
		return nil, nil
	end
	local colorValue = if typeof(egg.color) == "Color3" then egg.color else nil
	local accentValue = if typeof(egg.accent) == "Color3" then egg.accent else nil
	return colorValue, accentValue
end

local function makeSlot(card: any, portal: string?, eggId: string?): Slot
	local eggColor, eggAccent = eggColorsOf(eggId)
	local view = CardView.new(card, { portal = portal, fullDetail = current.job ~= nil and #current.job.cards == 1, dinoOnly = true, eggColor = eggColor, eggAccent = eggAccent })
	-- echtes Ei-Modell statt Ei-Bild (fehlt es, bleibt das Bild)
	local okOdds, errOdds = pcall(EggShow.attachOdds, view, eggId)
	if not okOdds then
		warn(`[DrawUI] Chance {tostring(eggId)}: {errOdds}`)
	end
	local okEgg, errEgg = pcall(EggShow.attachEgg, view, eggId, current.job and current.job.useFallback)
	if not okEgg then
		warn(`[DrawUI] Ei-Modell {tostring(eggId)}: {errEgg}`)
	end
	-- Widen only individual reveals. Multi-open cells must keep their own bounds.
	if current.job and #current.job.cards == 1 then
		view.viewport.Size = UDim2.fromScale(1.32, .63)
	end
	local holder: Frame = Gui.new("Frame", {
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	local holderBack: Frame = Gui.new("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = holder })
	view.frame.ZIndex = 2
	view.frame.Parent = holder
	local holderFront: Frame = Gui.new("Frame", { Name = "Front", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = holder })
	local holderScale: UIScale = Gui.new("UIScale", { Scale = 0, Parent = holder })
	return {
		view = view,
		holder = holder,
		holderBack = holderBack,
		holderFront = holderFront,
		holderScale = holderScale,
		cell = nil,
		ctx = nil,
	}
end

local function speedFor(job: Job, card: any): number
	local fast = call("isFastMode") == true or job.source == "Auto" or #queue >= Settings.queueFastThreshold
	if not fast then
		return Settings.speed.normal
	end
	local speed = Settings.speed.fast
	if orderOf(card) >= 5 then
		speed = math.max(speed, Settings.speed.fastMinForEvent)
	end
	return speed
end

--- speedCap (14.12.2026): Obergrenze für das Tempo, z. B. Kurzfassung einer grossen Show im Mehrfach-Öffnen
local function makeCtx(slot: Slot, job: Job, spotlight: boolean, speedCap: number?): any
	local maid = Gui.maid()
	-- Compress normal openings while preserving the fast/auto timing limits.
	local pace = if not spotlight then .88 elseif orderOf(slot.view.card) >= 5 then .66 else .58
	local speed = math.min(speedFor(job, slot.view.card), speedCap or 1, pace)
	local ctx: { [string]: any } = {
		root = ui.root,
		bg = ui.bg,
		sky = ui.sky,
		fxBack = ui.fxBack,
		fxFront = ui.fxFront,
		titleLayer = ui.titleLayer,
		holder = slot.holder,
		holderBack = slot.holderBack,
		holderFront = slot.holderFront,
		holderScale = slot.holderScale,
		view = slot.view,
		card = slot.view.card,
		eggColor = (eggColorsOf(job.egg)),
		speed = speed,
		spotlight = spotlight,
		maid = maid,
		skipped = false,
		finalized = false,
		titleShown = false,
		variantApplied = false,
	}
	ctx.wait = function(seconds: number)
		task.wait(seconds * speed)
	end
	ctx.tween = function(inst: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
		local tween = Gui.tween(inst, seconds * speed, props, style, direction)
		maid:give(tween)
		return tween
	end
	ctx.animate = function(seconds: number, fn: (number) -> ())
		RarityShow.animate(speed, seconds, fn)
	end
	ctx.setTimeScale = function(value: number)
		Fx.timeScale = value
	end
	maid:give(function()
		Fx.timeScale = 1
	end)
	ctx.stopMusic = function()
		call("stopMusic")
	end
	slot.ctx = ctx
	return ctx
end

--- Endzustand einer Karte (nach der Show oder beim Überspringen). Einmal pro Karte.
local function finalize(ctx: any)
	if ctx.finalized then
		return
	end
	ctx.finalized = true
	ctx.maid:clean()
	Fx.timeScale = 1
	ctx.view:finish()
	ctx.holder.Visible = true
	ctx.holderScale.Scale = 1
	ctx.view:setSpin(ctx.spotlight)
	if ctx.skipped then
		if not ctx.hatched then HatchLight.reveal(ctx) end
		local target = if orderOf(ctx.card) >= 4 then BASE_DIM - 0.1 else BASE_DIM
		Gui.tween(ui.bg, 0.25, { BackgroundTransparency = target })
	end
	RarityShow.title(ctx)
	HatchLight.aura(ctx)
	pcall(EggShow.backplate, ctx) -- heller Schein hinter dem Dino (Kontrast), auch nach Überspringen
	if ctx.view.dinoOnly then
		EggShow.variantFinish(ctx)
	else
		VariantFx.apply(ctx)
	end
	call("onCardRevealed", ctx.card)
end

--- Spielt eine Show (voll oder nur Aufdecken) und wartet, bis sie fertig ist oder übersprungen wird.
local function runShow(ctx: any, kind: string)
	current.activeCtx = ctx
	local done = false
	-- Ei-Kino 11.12.2026: Ei-Shows statt Karten-Shows (RarityShow liefert weiter Titel und Schein)
	local fn = if kind == "full" then EggShow.play else EggShow.quick
	local thread = task.spawn(function()
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn(`[DrawUI] Show {ctx.card.rarity}: {err}`)
		end
		done = true
	end)
	-- höchstens Settings.maxShowSeconds, dann wie Überspringen
	local deadline = os.clock() + (Settings.maxShowSeconds or 10)
	while not done and not ctx.skipped and not current.skipAll and os.clock() < deadline do
		task.wait()
	end
	if not done then
		ctx.skipped = true
		pcall(task.cancel, thread)
	end
	finalize(ctx)
	current.activeCtx = nil
end

local function popIn(slot: Slot, seconds: number)
	slot.holderScale.Scale = 0
	Gui.tween(slot.holderScale, seconds, { Scale = 1 }, Enum.EasingStyle.Back)
end

---------------------------------------------------------------------------
-- Ablauf eines Ergebnisses
---------------------------------------------------------------------------

local function holdSecondsFor(job: Job): number?
	if job.source == "Auto" then
		return Settings.hold.auto
	end
	if job.source == "Pack" or job.source == "PackReward" then
		return Settings.hold.pack
	end
	if call("isFastMode") == true and job.maxOrder <= 3 then
		return Settings.hold.fastLow
	end
	return Settings.hold.manual
end

local function dismiss()
	for _, slot in current.slots do
		Gui.tween(slot.holderScale, 0.15, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	if #current.slots > 0 then
		task.wait(0.15)
	end
	for _, slot in current.slots do
		if slot.ctx then
			slot.ctx.maid:clean()
		end
		slot.view:destroy()
		slot.holder:Destroy()
		if slot.cell then
			slot.cell:Destroy()
		end
	end
	table.clear(current.slots)
	clearChildren(ui.fxBack)
	clearChildren(ui.fxFront)
	clearChildren(ui.titleLayer)
	for _, child in ui.grid:GetChildren() do
		if not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end
	for _, child in ui.spot:GetChildren() do
		if not child:IsA("UIAspectRatioConstraint") then
			child:Destroy()
		end
	end
	clearChildren(ui.sky)
	ui.sky.BackgroundTransparency = 1
	ui.sky.BackgroundColor3 = Color3.new(1, 1, 1)
	ui.grid.Visible = true
	ui.bg.BackgroundTransparency = BASE_DIM
	Fx.timeScale = 1
	current.job = nil
	current.phase = "idle"
end

local function playSingle(job: Job)
	local slot = makeSlot(job.cards[1], job.portal, job.egg)
	table.insert(current.slots, slot)
	slot.holder.Parent = ui.spot
	popIn(slot, .22)
	task.wait(.10)
	local ctx = makeCtx(slot, job, true)
	runShow(ctx, "full")
end

local function moveToSpot(slot: Slot)
	slot.holder.Parent = ui.spot
	ui.grid.Visible = false
	slot.holderScale.Scale = 0.6
	Gui.tween(slot.holderScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function moveToCell(slot: Slot)
	if slot.cell then
		slot.holder.Parent = slot.cell
	end
	ui.grid.Visible = true
	-- Schein neu in Raster-Grösse
	clearChildren(slot.holderBack)
	if slot.ctx then
		slot.ctx.spotlight = false
		slot.view:setSpin(false)
		HatchLight.aura(slot.ctx)
	end
end

local function playMulti(job: Job)
	for index, card in job.cards do
		local slot = makeSlot(card, job.portal, job.egg)
		local cell: Frame = Gui.new("Frame", {
			Name = "Cell" .. index,
			LayoutOrder = index,
			BackgroundTransparency = 1,
			Parent = ui.grid,
		})
		slot.cell = cell
		slot.holder.Parent = cell
		table.insert(current.slots, slot)
	end
	layoutGrid()
	for index, slot in current.slots do
		task.delay((index - 1) * 0.05, popIn, slot, 0.25)
	end
	task.wait(0.3 + #current.slots * 0.05)

	-- Reihenfolge: häufig zuerst, das Seltenste zuletzt
	local order: { number } = {}
	for index in current.slots do
		table.insert(order, index)
	end
	table.sort(order, function(a: number, b: number): boolean
		local oa, ob = orderOf(current.slots[a].view.card), orderOf(current.slots[b].view.card)
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)

	-- 14.12.2026: nur das seltenste Ei (das letzte) bekommt die Show in voller Länge, andere grosse laufen als Kurzfassung
	local last = order[#order]
	for _, index in order do
		local slot = current.slots[index]
		if current.skipAll then
			break
		end
		local card = slot.view.card
		local big = orderOf(card) >= Settings.spotlightFromOrder
		if big then
			moveToSpot(slot)
			local ctx = makeCtx(slot, job, true, if index ~= last then Settings.multiShortSpeed or 0.45 else nil)
			runShow(ctx, "full")
			current.holdSkip = false
			waitUntil(Settings.spotlightHoldSeconds * (if ctx.speed < .58 then 0.6 else 1), function()
				return current.holdSkip or current.skipAll
			end)
			clearChildren(ui.titleLayer)
			moveToCell(slot)
		else
			local ctx = makeCtx(slot, job, false)
			runShow(ctx, "quick")
			task.wait(Settings.multiFlipGap * ctx.speed)
		end
	end

	-- Übersprungen: alle restlichen sofort aufdecken
	for _, slot in current.slots do
		if slot.ctx == nil then
			local ctx = makeCtx(slot, job, false)
			ctx.skipped = true
			finalize(ctx)
		elseif slot.holder.Parent == ui.spot then
			moveToCell(slot)
		end
	end
	clearChildren(ui.titleLayer)
	ui.grid.Visible = true
end

local function playJob(job: Job)
	current.job = job
	current.phase = "show"
	current.skipAll = false
	current.holdSkip = false
	current.advance = false
	closeRequested = false
	HatchLight.prepare(ui.fxBack, (eggColorsOf(job.egg)))
	setVisible(true)
	Reveal.refreshBar()
	selectDefaultButton()

	-- One choice for the whole batch, even if the meshes finish loading mid-show.
	if job.egg then
		local state = EggModel.preload(job.egg)
		local deadline = os.clock() + .18
		while state and not state.done and not current.skipAll and os.clock() < deadline do
			task.wait()
		end
		job.useFallback = not (state and state.ready)
	end

	if #job.cards == 1 then
		playSingle(job)
	else
		playMulti(job)
	end

	current.phase = "done"
	current.advance = false
	Reveal.refreshBar()
	selectDefaultButton()

	-- Stehen lassen: bis "Weiter"/"Nochmal", ein neues Ergebnis oder Zeit abgelaufen
	local hold = holdSecondsFor(job)
	local started = os.clock()
	while true do
		if current.advance or paused or closeRequested then
			break
		end
		if #queue > 0 and os.clock() - started > 0.6 then
			break
		end
		if hold ~= nil and os.clock() - started >= hold then
			break
		end
		task.wait()
	end
	dismiss()
end

local function runLoop()
	while #queue > 0 do
		if paused then
			setVisible(false)
			while paused do
				task.wait(0.5)
			end
		end
		local job = table.remove(queue, 1)
		if job then
			local ok, err = pcall(playJob, job)
			if not ok then
				warn(`[DrawUI] Anzeige des Zugs fehlgeschlagen: {err}`)
				pcall(dismiss)
			end
		end
	end
	setVisible(false)
	Reveal.refreshBar()
	runner = nil
end

local function ensureRunner()
	if runner == nil then
		runner = task.spawn(runLoop)
	end
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function Reveal.init(screenParent: Instance, controller: any)
	ctrl = controller
	EggShow.warm()
	build(screenParent)
end

--- Ergebnis anzeigen. Gibt true zurück, wenn es eine Show bekommt (sonst nur Liste/Hinweis).
function Reveal.push(result: any): boolean
	if type(result) ~= "table" or type(result.cards) ~= "table" or #result.cards == 0 then
		return false
	end
	local maxOrder = 1
	for _, card in result.cards do
		maxOrder = math.max(maxOrder, orderOf(card))
	end
	local source = tostring(result.source or "Draw")
	-- Auto Open: kleine Züge nur in der Liste, grosse bekommen die Show
	if source == "Auto" and maxOrder < Settings.autoBigRevealFromOrder then
		return false
	end
	local job: Job = {
		result = result,
		cards = result.cards,
		source = source,
		portal = if type(result.portal) == "string" then result.portal else nil,
		stage = if type(result.stage) == "string" then result.stage else nil,
		egg = eggIdOf(result),
		maxOrder = maxOrder,
	}
	if #queue >= Settings.maxQueuedReveals then
		-- Stau: den häufigsten wartenden Zug aus der Show nehmen (bleibt in der Liste)
		local lowest: number? = nil
		local lowestOrder = math.huge
		for index, waiting in queue do
			if waiting.maxOrder < lowestOrder then
				lowest, lowestOrder = index, waiting.maxOrder
			end
		end
		if lowest and lowestOrder <= maxOrder then
			table.remove(queue, lowest)
		else
			return false
		end
	end
	if job.egg then EggModel.preload(job.egg) end
	table.insert(queue, job)
	ensureRunner()
	return true
end

--- Tippen auf die Bühne: Show überspringen, im Raster die Mitte-Pause überspringen.
function Reveal.tap()
	if current.phase == "show" then
		Reveal.skip()
	elseif current.phase == "done" then
		current.advance = true
	end
end

--- Laufende Show überspringen (bei mehreren Karten: alle restlichen aufdecken).
function Reveal.skip()
	if current.phase ~= "show" then
		return
	end
	local ctx = current.activeCtx
	if ctx then
		ctx.skipped = true
	end
	-- Auch vor dem Start der Show (Aufspringen der Karte) und bei mehreren Karten: alles aufdecken
	current.skipAll = true
	current.holdSkip = true
end

--- "Weiter": fertiges Ergebnis schliessen.
function Reveal.continue()
	if current.phase == "done" then
		current.advance = true
	elseif current.phase == "show" then
		Reveal.skip()
	end
end

--- "Nochmal öffnen" (nur nach einem Ei-Kauf): dasselbe Ei mit derselben Anzahl. Das neue Ergebnis ersetzt das alte,
--- sobald es da ist. (Früher "Nochmal ziehen" nach einem Gratis-Zug am Portal.)
function Reveal.again()
	local job = current.job
	if current.phase ~= "done" or job == nil or job.egg == nil then
		return
	end
	call("requestDraw", job.egg, #job.cards)
end

--- Hauptaktion (Leertaste, Enter, Controller A): überspringen bzw. nochmal ziehen.
function Reveal.primaryAction()
	if current.phase == "show" then
		Reveal.skip()
	elseif current.phase == "done" then
		if ui.againButton.Visible then
			Reveal.again()
		else
			current.advance = true
		end
	end
end

--- Zweitaktion (Controller B, Rücktaste): überspringen bzw. schliessen.
function Reveal.secondaryAction()
	Reveal.continue()
end

function Reveal.isVisible(): boolean
	return visible
end

--- Pausiert die Bühne (z. B. im Kampf): laufende Show wird übersprungen und geschlossen, wartende
--- Ergebnisse kommen nach der Pause.
function Reveal.setPaused(on: boolean)
	paused = on
	if on then
		Reveal.skip()
		current.advance = true
	end
end

--- Wartende Shows verwerfen (die Karten sind trotzdem gespeichert).
function Reveal.clearQueue()
	table.clear(queue)
end

--- Alles schliessen (z. B. bevor das Inventar aufgeht): wartende Shows verwerfen, laufende Show
--- überspringen, Bühne ausblenden. Die Karten sind trotzdem gespeichert.
function Reveal.closeAll()
	table.clear(queue)
	if current.phase == "idle" then
		return
	end
	closeRequested = true
	Reveal.skip()
end

return Reveal
